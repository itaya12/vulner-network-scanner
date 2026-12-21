#!/usr/bin/env bash
# =============================================================================
# VULNER - Automated Network Penetration Testing & Vulnerability Scanner
# Course : ZX301 - Penetration Testing
# Author : Itay Azulay (s19) | GitHub: itaya12
# Unit   : TMagen773645      | Lecturer: Ben Dalal
#
# Stages:
#   1  Getting User Input      - network, output folder, scan mode, password list
#   2  Scanning Network        - Nmap TCP/UDP + service/version detection
#   3  Weak Credentials        - Hydra against SSH, RDP, FTP, TELNET
#   4  Mapping Vulnerabilities - NSE vuln scripts + Searchsploit (Full mode)
#   B  Risk Score (Bonus)      - automatic risk score per host
#   5  Final Summary           - display all findings
#   6  Search inside Results   - free-text search
#   7  Save Results            - archive everything into a ZIP
#
# AUTHORIZED LAB USE ONLY. Run this script only on isolated lab networks
# (for example VMware NAT) and only against systems you own or are explicitly
# authorized to test.
# =============================================================================

set -u

# ------------------------------- Global state --------------------------------
NETWORK=""
OUT_NAME="output"
OUTDIR=""
MODE="basic"            # basic | full
PASS_FILE=""
TMP_PASS=""

HOSTS=()                # live hosts
declare -A OPEN_PORTS   # host -> number of open ports
declare -A NSE_VULNS    # host -> number of NSE vulnerability hits
declare -A WEAK_COUNT   # host -> number of weak credentials found
declare -A RISK_SCORE   # host -> risk score
declare -A RISK_LEVEL   # host -> risk level

# Built-in list of common weak passwords used in lab assessments.
BUILTIN_PASSWORDS=(123456 password 12345678 qwerty abc123 111111 12345
  admin root toor letmein welcome monkey dragon master login passw0rd
  msfadmin user)

# Login services checked in Stage 3: service -> TCP port.
declare -A LOGIN_PORTS=([ftp]=21 [ssh]=22 [telnet]=23 [rdp]=3389)

# -------------------------------- Helpers ------------------------------------

stage() {
  echo
  echo "==============================================================="
  echo " STAGE $1 - $2"
  echo "==============================================================="
}

need_tool() {
  command -v "$1" >/dev/null 2>&1
}

# Returns 0 if the argument is a number between 0 and 255.
valid_octet() {
  [[ "$1" =~ ^[0-9]{1,3}$ ]] && [ "$1" -ge 0 ] && [ "$1" -le 255 ]
}

# Accepts a single IPv4 address, a CIDR range or a last-octet dash range.
validate_network() {
  local target="$1" ip_part a b c d
  if [[ "$target" =~ ^([0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3})/([0-9]{1,2})$ ]]; then
    ip_part="${BASH_REMATCH[1]}"
    [ "${BASH_REMATCH[2]}" -le 32 ] || return 1
  elif [[ "$target" =~ ^([0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3})-[0-9]{1,3}$ ]]; then
    ip_part="${BASH_REMATCH[1]}"
    valid_octet "${target##*-}" || return 1
  elif [[ "$target" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
    ip_part="$target"
  else
    return 1
  fi
  IFS='.' read -r a b c d <<< "$ip_part"
  valid_octet "$a" && valid_octet "$b" && valid_octet "$c" && valid_octet "$d"
}

# Lab-scope guard: only private (RFC 1918) or loopback IPv4 targets are allowed.
is_lab_network() {
  local ip="$1" a b
  IFS='.' read -r a b _ _ <<< "$ip"
  [ "$a" -eq 10 ] && return 0
  [ "$a" -eq 172 ] && [ "$b" -ge 16 ] && [ "$b" -le 31 ] && return 0
  [ "$a" -eq 192 ] && [ "$b" -eq 168 ] && return 0
  [ "$a" -eq 127 ] && return 0
  return 1
}

# Output folder names: letters, digits, dot, dash, underscore only.
validate_dirname() {
  [[ "$1" =~ ^[A-Za-z0-9._-]+$ ]] && [[ "$1" != "." ]] && [[ "$1" != ".." ]]
}

cleanup() {
  [ -n "$TMP_PASS" ] && [ -f "$TMP_PASS" ] && rm -f "$TMP_PASS"
}
trap cleanup EXIT

# ------------------------ STAGE 1: Getting User Input ------------------------
stage1_input() {
  stage 1 "Getting User Input"

  # 1.1 + 1.4 - ask for the network and validate it.
  while true; do
    read -rp "[?] Enter network to scan (e.g. 192.168.35.0/24): " NETWORK || { echo; echo "[!] No input received. Exiting."; exit 1; }
    if ! validate_network "$NETWORK"; then
      echo "[!] Invalid network. Examples: 192.168.35.0/24 | 192.168.35.1-50 | 192.168.35.10"
      continue
    fi
    local base="${NETWORK%%/*}"; base="${base%-*}"
    if ! is_lab_network "$base"; then
      echo "[!] Only private lab networks (10/8, 172.16/12, 192.168/16) are allowed."
      continue
    fi
    break
  done

  # 1.2 - ask for the output folder name.
  local name
  while true; do
    read -rp "[?] Enter output directory name [output]: " name || { echo; echo "[!] No input received. Exiting."; exit 1; }
    name="${name:-output}"
    if validate_dirname "$name"; then OUT_NAME="$name"; break; fi
    echo "[!] Invalid name. Use letters, digits, '.', '-' or '_'."
  done
  OUTDIR="${OUT_NAME}_$(date +%Y%m%d_%H%M%S)"
  mkdir -p "$OUTDIR"
  echo "[*] Output directory: $OUTDIR"

  # 1.3 - choose the scan mode.
  local choice
  echo
  echo "Choose scan mode"
  echo "  1) Basic - TCP/UDP scan + service version + weak passwords"
  echo "  2) Full  - Basic + NSE + Searchsploit"
  while true; do
    read -rp "[?] Scan mode [1/2]: " choice || { echo; echo "[!] No input received. Exiting."; exit 1; }
    case "$choice" in
      1) MODE="basic"; break ;;
      2) MODE="full";  break ;;
      *) echo "[!] Please enter 1 or 2." ;;
    esac
  done
  echo "[*] Mode: $MODE"

  # 2.2 - choose the built-in or a custom password list.
  echo
  echo "Password list options"
  echo "  1) Built-in password list"
  echo "  2) Custom password list"
  while true; do
    read -rp "[?] Password list [1/2]: " choice || { echo; echo "[!] No input received. Exiting."; exit 1; }
    case "$choice" in
      1)
        TMP_PASS="$(mktemp)"
        printf '%s\n' "${BUILTIN_PASSWORDS[@]}" > "$TMP_PASS"
        PASS_FILE="$TMP_PASS"; break ;;
      2)
        read -rp "[?] Path to custom password list: " name || name=""
        if [ -f "$name" ] && [ -r "$name" ]; then PASS_FILE="$name"; break; fi
        echo "[!] File not found. Falling back to the built-in list."
        TMP_PASS="$(mktemp)"
        printf '%s\n' "${BUILTIN_PASSWORDS[@]}" > "$TMP_PASS"
        PASS_FILE="$TMP_PASS"; break ;;
      *) echo "[!] Please enter 1 or 2." ;;
    esac
  done
  echo "[*] Password list: $PASS_FILE ($(wc -l < "$PASS_FILE") entries)"
}

# ------------------------ STAGE 2: Scanning Network --------------------------
stage2_scan() {
  stage 2 "Scanning Network"
  if ! need_tool nmap; then
    echo "[!] nmap is required. Install it with: sudo apt-get install -y nmap"
    exit 1
  fi

  # Phase 1: quick TCP discovery (top ports) to find live hosts.
  echo "[*] Phase 1 - quick TCP discovery..."
  nmap -n -T4 --top-ports 20 -oG "$OUTDIR/discovery.gnmap" "$NETWORK" > /dev/null 2>&1
  mapfile -t HOSTS < <(awk '/Status: Up/{print $2}' "$OUTDIR/discovery.gnmap")
  if [ "${#HOSTS[@]}" -eq 0 ]; then
    echo "[!] No live hosts found in $NETWORK."
    return 0
  fi
  echo "[+] Live hosts found: ${#HOSTS[@]}"
  printf '    - %s\n' "${HOSTS[@]}"

  # Phase 2: TCP/UDP scan with service and version detection on live hosts only.
  echo "[*] Phase 2 - TCP/UDP scan with service version detection..."
  local sudo_cmd=""
  [ "$EUID" -ne 0 ] && need_tool sudo && sudo_cmd="sudo"
  $sudo_cmd nmap -n -sS -sU -sV --top-ports 100 -oN "$OUTDIR/nmap_scan.txt" \
    -oG "$OUTDIR/nmap_scan.gnmap" "${HOSTS[@]}" > /dev/null 2>&1 \
    || nmap -n -sT -sV --top-ports 100 -oN "$OUTDIR/nmap_scan.txt" \
         -oG "$OUTDIR/nmap_scan.gnmap" "${HOSTS[@]}" > /dev/null 2>&1

  # Count open ports per host.
  local host
  for host in "${HOSTS[@]}"; do
    OPEN_PORTS[$host]=$(awk -v h="$host" '
      $2 == h && /Ports:/ {
        n = split($0, parts, "Ports: ")
        m = split(parts[2], ports, ", ")
        c = 0
        for (i = 1; i <= m; i++) if (ports[i] ~ /\/open\//) c++
        print c
      }' "$OUTDIR/nmap_scan.gnmap" | head -n1)
    OPEN_PORTS[$host]="${OPEN_PORTS[$host]:-0}"
    echo "    $host : ${OPEN_PORTS[$host]} open port(s)"
  done
  echo "[+] Scan results saved to $OUTDIR/nmap_scan.txt"
}

# Returns 0 if the given host has the TCP port open.
port_open() {
  local host="$1" port="$2"
  awk -v h="$host" -v p="$port/open/tcp" '$2 == h && index($0, p) {found=1} END {exit !found}' \
    "$OUTDIR/nmap_scan.gnmap" 2>/dev/null
}

# ------------------------ STAGE 3: Weak Credentials --------------------------
stage3_credentials() {
  stage 3 "Weak Credentials"
  : > "$OUTDIR/weak_credentials.txt"
  if ! need_tool hydra; then
    echo "[!] hydra not installed - weak credential checks skipped."
    return 0
  fi

  local host svc port result
  for host in "${HOSTS[@]}"; do
    for svc in ftp ssh telnet rdp; do
      port="${LOGIN_PORTS[$svc]}"
      if ! port_open "$host" "$port"; then
        continue
      fi
      echo "[*] Testing $svc on $host:$port ..."
      result="$(hydra -L <(printf 'admin\nroot\nuser\nftp\nmsfadmin\nkali\n') \
                 -P "$PASS_FILE" -t 4 -f -I "$svc://$host" 2>/dev/null \
                 | grep -E 'login:' || true)"
      if [ -n "$result" ]; then
        echo "$result" | tee -a "$OUTDIR/weak_credentials.txt"
        WEAK_COUNT[$host]=$(( ${WEAK_COUNT[$host]:-0} + $(echo "$result" | wc -l) ))
      else
        echo "    [-] No weak credentials found for $svc on $host"
      fi
    done
  done
  echo "[+] Weak credentials saved to $OUTDIR/weak_credentials.txt"
}

# --------------------- STAGE 4: Mapping Vulnerabilities ----------------------
stage4_mapping() {
  stage 4 "Mapping Vulnerabilities (Full Mode)"
  : > "$OUTDIR/nmap_nse.txt"
  : > "$OUTDIR/vulnerabilities.txt"

  if [ "$MODE" != "full" ]; then
    echo "[*] Basic mode selected - vulnerability mapping skipped (requirement 3.1)."
    return 0
  fi
  if [ "${#HOSTS[@]}" -eq 0 ]; then
    echo "[!] No hosts to map."
    return 0
  fi

  # NSE vulnerability scripts (detection only).
  echo "[*] Running NSE vuln scripts on live hosts..."
  nmap -n -sV --script vuln -oN "$OUTDIR/nmap_nse.txt" "${HOSTS[@]}" > /dev/null 2>&1

  local host
  for host in "${HOSTS[@]}"; do
    NSE_VULNS[$host]=$(awk -v h="$host" '
      /^Nmap scan report for/ { cur = $NF }
      cur == h && /VULNERABLE/ { c++ }
      END { print c + 0 }' "$OUTDIR/nmap_nse.txt")
    echo "    $host : ${NSE_VULNS[$host]} NSE vulnerability hit(s)"
  done
  grep -E "VULNERABLE|CVE-" "$OUTDIR/nmap_nse.txt" | sed 's/^[[:space:]]*//' | sort -u \
    | head -n 30 || true

  # Searchsploit: look up public exploits for each detected service version.
  if need_tool searchsploit; then
    echo "[*] Searching ExploitDB with Searchsploit..."
    {
      echo "Searchsploit results - $(date)"
      echo "---------------------------------------------------------------"
    } >> "$OUTDIR/vulnerabilities.txt"
    # Product/version strings from the -sV output, e.g. "vsftpd 2.3.4".
    local query
    while IFS= read -r query; do
      [ -z "$query" ] && continue
      {
        echo
        echo "### $query"
        searchsploit --disable-colour "$query" 2>/dev/null || searchsploit "$query" 2>/dev/null
      } >> "$OUTDIR/vulnerabilities.txt"
    done < <(awk '$2 ~ /open/ { for (i = 4; i <= NF; i++) printf "%s ", $i; print "" }' \
               "$OUTDIR/nmap_scan.txt" \
             | sed -E 's/\(.*//' | awk 'NF >= 2 {print $1, $2}' | sort -u)
    echo "[+] Searchsploit results saved to $OUTDIR/vulnerabilities.txt"
  else
    echo "[!] searchsploit not installed - ExploitDB lookup skipped."
  fi
}

# --------------------- BONUS: Risk Score per Host ----------------------------
# Weights: +1 per open port, +3 per NSE vulnerability, +5 per weak password.
risk_level() {
  local s="$1"
  if   [ "$s" -ge 15 ]; then echo "CRITICAL"
  elif [ "$s" -ge 10 ]; then echo "HIGH"
  elif [ "$s" -ge 5 ];  then echo "MEDIUM"
  else echo "LOW"; fi
}

bonus_risk_score() {
  stage "BONUS" "Risk Score Per Host (Creative Feature)"
  local host score
  {
    printf '%-16s %-8s %-10s %-8s %-6s %-9s\n' "HOST" "PORTS" "NSE VULN" "WEAK PW" "SCORE" "LEVEL"
    for host in "${HOSTS[@]}"; do
      score=$(( ${OPEN_PORTS[$host]:-0} * 1 + ${NSE_VULNS[$host]:-0} * 3 + ${WEAK_COUNT[$host]:-0} * 5 ))
      RISK_SCORE[$host]=$score
      RISK_LEVEL[$host]="$(risk_level "$score")"
      printf '%-16s %-8s %-10s %-8s %-6s %-9s\n' "$host" "${OPEN_PORTS[$host]:-0}" \
        "${NSE_VULNS[$host]:-0}" "${WEAK_COUNT[$host]:-0}" "$score" "${RISK_LEVEL[$host]}"
    done
  } | tee "$OUTDIR/risk_scores.txt"
}

# ------------------------ STAGE 5: Final Summary -----------------------------
stage5_summary() {
  stage 5 "Final Summary"
  {
    echo "VULNER - Final Summary"
    echo "Student: Itay Azulay (s19) | Unit: TMagen773645 | Course: ZX301"
    echo "Generated: $(date)"
    echo "Network: $NETWORK | Mode: $MODE"
    echo "---------------------------------------------------------------"
    echo "Live hosts: ${#HOSTS[@]}"
    echo
    echo "Open ports and services:"
    grep -E "^[0-9]+/(tcp|udp)[[:space:]]+open" "$OUTDIR/nmap_scan.txt" 2>/dev/null || echo "  (none)"
    echo
    echo "Weak credentials found:"
    if [ -s "$OUTDIR/weak_credentials.txt" ]; then cat "$OUTDIR/weak_credentials.txt"; else echo "  (none)"; fi
    echo
    echo "Vulnerabilities (NSE):"
    if [ "$MODE" = "full" ]; then
      grep -E "VULNERABLE" "$OUTDIR/nmap_nse.txt" 2>/dev/null | sed 's/^[[:space:]]*//' | sort -u || echo "  (none)"
    else
      echo "  (skipped in Basic mode)"
    fi
    echo
    echo "Risk scores:"
    cat "$OUTDIR/risk_scores.txt" 2>/dev/null
  } | tee "$OUTDIR/summary.txt"
}

# --------------------- STAGE 6: Search inside Results ------------------------
stage6_search() {
  stage 6 "Search inside Results"
  local term
  while true; do
    read -rp "[?] Search keyword (or press Enter to skip): " term || break
    [ -z "$term" ] && break
    echo "[*] Matches for: $term"
    grep -rniF -- "$term" "$OUTDIR" 2>/dev/null | head -n 40 || true
    local n
    n="$(grep -rhiF -- "$term" "$OUTDIR" 2>/dev/null | wc -l)"
    echo "[*] $n matching line(s)."
  done
}

# ------------------------ STAGE 7: Save Results ------------------------------
stage7_zip() {
  stage 7 "Save Results"
  if need_tool zip; then
    zip -qr "${OUTDIR}.zip" "$OUTDIR" && echo "[+] All results saved to ${OUTDIR}.zip"
  else
    tar -czf "${OUTDIR}.tar.gz" "$OUTDIR" && echo "[+] zip not found - saved ${OUTDIR}.tar.gz"
  fi
}

# ---------------------------------- main -------------------------------------
main() {
  echo "==============================================================="
  echo " VULNER - Automated Network Penetration Testing Scanner (ZX301)"
  echo " Student: Itay Azulay (s19) | Unit: TMagen773645 | Lecturer: Ben Dalal"
  echo " AUTHORIZED LAB USE ONLY"
  echo "==============================================================="

  stage1_input
  stage2_scan
  stage3_credentials
  stage4_mapping
  bonus_risk_score
  stage5_summary
  stage6_search
  stage7_zip
  echo
  echo "[*] VULNER scan complete. Stay ethical."
}

main "$@"
