# VULNER
## Penetration Testing · Final Project

### VULNER — Automated Network Penetration Scanner

| Field | Value |
|---|---|
| Project | VULNER — Automated Network Penetration Scanner |
| Course | ZX301 — Penetration Testing |
| Student | Itay Azulay · s19 |
| Unit | TMagen773645 |
| Lecturer | Ben Dalal |
| Simulator | Cyberium Simulator |
| Date | November 2026 |

> **LAB ENVIRONMENT ONLY · EDUCATIONAL**

---

## Compliance — Requirements Compliance Matrix

According to the submission instructions: *"Your project is checked by AI. Show every requirement in your PDF with a screenshot."*

The following table maps every official requirement to the screenshot that proves it and to the section of the report that demonstrates it.

| # | Official Requirement | Status | Evidence |
|---|---|---|---|
| 1.1 | Prompt the user for the network to scan | ✓ | Screenshot A · §3 |
| 1.2 | Prompt for the output folder name | ✓ | Screenshot A · §3 |
| 1.3 | Choice of Basic (TCP/UDP + version + passwords) / Full (+NSE + vuln) | ✓ | Screenshot A · §3 |
| 1.4 | Input validation | ✓ | Screenshot A · §3 |
| 2.1 | Search for weak passwords on login services | ✓ | Screenshot E · §5 |
| 2.2 | Built-in `password.lst` + option for a custom list | ✓ | Screenshot A · §5 |
| 2.3 | Check SSH, RDP, FTP, TELNET | ✓ | Screenshot E · §5 |
| 3.1 | Vulnerability mapping only in Full mode | ✓ | Screenshot E · §6 |
| 3.2 | Display vulnerabilities with NSE and Searchsploit | ✓ | Screenshots C, D, E · §6 |
| 4.1 | Display the current stage in the terminal during the run | ✓ | "STAGE N" · all screenshots |
| 4.2 | Display all findings at the end | ✓ | Screenshot E · §8 |
| 4.3 | Search inside the results | ✓ | Screenshot E · §8 |
| 4.4 | Save all results to a ZIP file | ✓ | Screenshot E · §8 |
| 5 | Creativity — at least one independent improvement | ✓ | Risk Score · §7 |
| Gen | Full automation, functions, lab network only | ✓ | Script structure |
| Com | Comments in the code + student name/code, class code and lecturer name | ✓ | Banner · Screenshot A |

**Screenshot legend:**
- **A** = banner + Stage 1 (input)
- **B** = full Nmap output
- **C** = vulners output
- **D** = vsftpd backdoor VULNERABLE
- **E** = Stages 3–7 (summary, search, ZIP)

---

## §1 Introduction

VULNER is a Bash script that performs an automated penetration test of a network and generates the report automatically, as the final project of the ZX301 course. The project — *"an automated network penetration scanner"* — implements everything the assignment requires, in an almost fully automated way: it asks the user for the network to scan, validates the input, scans the network, checks services, checks weak passwords, maps vulnerabilities, and reports and saves everything. All of this happens automatically after a single input stage, on the lab network only, and everything is organised into functions.

| Stage | Name | Description |
|---|---|---|
| 1 | **Setting User Input** | Network, output folder, scan mode, password-list choice |
| 2 | **Scanning Network** | Nmap TCP/UDP + version detection + NSE (Full mode) |
| 3 | **Weak Credentials** | Hydra against SSH, RDP, FTP, TELNET |
| 4 | **Mapping Vulnerabilities** | NSE + Searchsploit (Full mode only) |
| 5 | **Summary, Search, Save** | Summary, searching within the results, saving to ZIP |
| Bonus | **Risk Score (Creativity)** | Automatic risk score for each host |

## §2 Test Environment

The test was performed on an isolated lab network (VMware NAT), in accordance with the instruction *"Run Vulner only on the lab network"*.

| Role | Machine | IP Address | Open Ports |
|---|---|---|---|
| Attacker | Kali Linux 2026.1 | `192.168.35.138` | 21, 22 |
| Target | Metasploitable 2 | `192.168.35.128` | 11 ports |
| Gateway | VMware NAT | `192.168.35.1` | 135, 139, 445 |
| DNS | VMware DNS | `192.168.35.2` | 53 |

### Tools

| Tool | Use |
|---|---|
| Nmap 7.98 | Port and service scanning + NSE vuln scripts |
| Hydra | Brute force against login services (SSH/RDP/FTP/TELNET) |
| Searchsploit | Search for ExploitDB exploits by service version |

## §3 Stage 1 — Getting User Input
*Requirements 1.1–1.4, 2.2, Comments*

**STAGE 1 · Getting User Input** — 4 questions + output folder selection

| Requirement | Value Entered |
|---|---|
| 1.1 Network to scan | `192.168.35.0/24` |
| 1.2 Output folder | `output` |
| 1.3 Scan mode | 2 (Full) = Basic + NSE + Searchsploit |
| 2.2 Password list | 1 (built-in) / 2 (custom) |

The banner displays the student identification as required (*"write the student's name and code, the class code, and the lecturer's name"*): **Itay Azulay · s19 · TMagen773645 · ZX301 · Ben Dalal**. The "Choose scan mode" prompt implements requirement 1.3, and the "Password list options" prompt implements requirement 2.2.

> **Screenshot A — Stage 1: User Input + Banner**

**What it proves:** the banner with the student identification (Comments requirement) + the 4 input questions (requirements 1.1–1.4) + the choice between Basic/Full, which starts a *"TCP/UDP scan +"* service version detection + weak passwords (1.3) + the choice between the built-in and a custom password list (2.2). Input validation succeeded — a valid IP address was entered (1.4).

## §4 Stage 2 — Network Scanning
*Requirement 1.3 (Scan)*

**STAGE 2 · Scanning Network** — Nmap TCP/UDP + service and version detection, and NSE for a Full-mode scan

For efficiency, the scan was performed in two phases: first a quick TCP scan (top-ports 20 ...) to find the live hosts, then service scanning, and in Full mode NSE only on those hosts. Out of 256 addresses, 4 live hosts were found.

| Addresses Scanned | Live Hosts Found | Open Ports on the Target | Critical Remote RCE |
|---|---|---|---|
| **256** | **4** | **11** | **1** |

### Services on the Target (`192.168.35.128`)

| Port | Service | Version |
|---|---|---|
| 21 | ftp | vsftpd 2.3.4 |
| 22 | ssh | OpenSSH 4.7p1 Debian 8ubuntu1 |
| 23 | telnet | Linux telnetd |
| 25 | smtp | Postfix smtpd |
| 53 | domain | ISC BIND 9.4.2 |
| 80 | http | Apache httpd 2.2.8 ((Ubuntu) DAV/2) |
| 111 | rpcbind | (RPC #100000) 2 |
| 139 | netbios-ssn | Samba smbd 3.X - 4.X |
| 445 | netbios-ssn | Samba smbd 3.X - 4.X |
| 3306 | mysql | MySQL 5.0.51a-3ubuntu5 |
| 5900 | vnc | VNC protocol 3.3 |

> **Screenshot B — Stage 2: Nmap Service/Version Results**

**What it proves:** the full Nmap output for all 4 hosts found (1.3). On the target, 11 open ports were seen, out of 256 addresses. At the start of the run: NSE (*Full mode: running NSE vuln scripts on the ... addresses (5 hosts up)*), scanning live hosts only, + SMB check on `192.168.35.1`.

## §5 Stage 3 — Weak Passwords
*Requirements 2.1, 2.3*

**STAGE 3 · Weak Credentials** — Hydra on the login services with a password list

The script runs Hydra against the login services — **SSH, RDP, FTP, TELNET** — as a whole (requirement 2.3). RDP (port 3389) is not included in the results because no RDP service is open in the lab, but the tool is ready to check any port that is open.

**Finding — weak FTP password (requirement 2.1):**
```
[FTP] 192.168.35.128   login: ftp   password: 123456
```

| Service | Host | Result |
|---|---|---|
| FTP | `192.168.35.128` | **Found: ftp:123456** |
| SSH | `192.168.35.128` | Not found |
| TELNET | `192.168.35.128` | Not found |
| FTP / SSH | `192.168.35.138` | Not found |

### Manual Verification of the Finding

```
$ ftp 192.168.35.128
Name: ftp
Password: 123456
230 Login successful.
```

> **Note:** `msfadmin:msfadmin` (the default credential of Metasploitable) is not in the list of 20 common passwords — extending the list with `rockyou.txt` would reveal it. However, the vsftpd restrictions (§6) prevent root from logging in without a password at all.

## §6 Stage 4 — Vulnerability Mapping
*Requirements 3.1, 3.2*

**STAGE 4 · Mapping Vulnerabilities (Full Mode)** — NSE + Searchsploit, run only in Full mode (3.1)

### vsftpd 2.3.4 Backdoor — CVE-2011-2523 — CVSS 10.0 · CRITICAL
The `ftp-vsftpd-backdoor` NSE script returned `State: VULNERABLE (Exploitable)`. The backdoor was confirmed by running the command `id`, which returned `uid=0(root) gid=0(root)`. This is the central finding of the project.

### Anonymous FTP Enabled · MEDIUM
The `ftp-anon` NSE script found: *Anonymous FTP login allowed (FTP code 230)* — anyone can log in to FTP without a password.

### Services with Publicly Known Exploits · HIGH
`vulners` found known exploits for the versions of the services — vsftpd 2.3.4 (Metasploit modules, EDB-ID 49757, 17491) and OpenSSH 4.7p1 (2007), with CVSS scores up to 10.0.

> **Screenshot C — NSE: vsftpd vulners (ExploitDB / Metasploit)**

**What it proves:** the NSE vulners output lists the public exploits for vsftpd 2.3.4, including EDB-ID 49757 and EDB-... with CVSS 10.0. `ftp-anon: Anonymous FTP login allowed` was also detected. Metasploitable backdoor, exploit ID 17491.

> **Screenshot D — NSE: vsftpd backdoor VULNERABLE (Exploitable)**

**What it proves:** the central finding — `ftp-vsftpd-backdoor: VULNERABLE · State: VULNERABLE (Exploitable)`, NSE, CVE-2011-2523. Exploit results: `Shell command: id` → `uid=0(root) gid=0(root)`. It did not only detect the vulnerability; it also confirmed exploitation and obtained root.

### Searchsploit — Mapping Public Exploits (3.2)

| Service | Version | EDB-ID / Category |
|---|---|---|
| vsftpd | 2.3.4 | 49757, 17491 (Backdoor RCE) |
| OpenSSH | 4.7p1 | User enum / auth |
| ISC BIND | 9.4.2 | DoS |
| Apache httpd | 2.2.8 | DAV / DoS |
| MySQL | 5.0.51a | Auth / Priv-esc |
| VNC | 3.3 | Auth bypass |

## §7 Bonus — Risk Score
*Requirement 5 (Creativity)*

**STAGE BONUS · Risk Score Per Host (Creative Feature)** — automatic risk score for each host

The creativity requirement states: *"at least one improvement that they personally thought of ... intentional and explained"*.

An automatic risk score was added. It is calculated for each host and labelled by colour according to the severity of the findings.

| Component | Weight |
|---|---|
| Open port | +1 per port |
| NSE vulnerability | +3 |
| Weak password | +5 |

| Host | Description | Score | Level |
|---|---|---|---|
| `192.168.35.1` | VMware Gateway | 18 | **CRITICAL** |
| `192.168.35.2` | VMware DNS | 13 | **HIGH** |
| `192.168.35.128` | Metasploitable (target) | 18 | **CRITICAL** |
| `192.168.35.138` | Kali (attacker) | 5 | **MEDIUM** |

## §8 Stages 5–7 — Summary, Search and Saving
*Requirements 4.1–4.4*

| Requirement | Implementation |
|---|---|
| 4.1 Display the stage | Every stage prints `STAGE: N [*]` ... during the run |
| 4.2 Display the findings | `STAGE 5 — Final Summary`: hosts, ports, findings, 0 findings |
| 4.3 Search the results | `STAGE 6 — Search inside Results` (free-text search) |
| 4.4 Save to ZIP | `STAGE 7 — Save Results` → `output_20261122_060621.zip` |

### Output Files Produced

| File | Size | Contents |
|---|---|---|
| `nmap_nse.txt` | 159K | Full NSE vuln output |
| `nmap_scan.txt` | 2.8K | TCP scan results |
| `vulnerabilities.txt` | 78K | Searchsploit results |
| `weak_credentials.txt` | 237B | Weak passwords found |
| `risk_scores.txt` | 362B | Risk score |

> **Screenshot E — Stages 3–7: Summary, Search, ZIP**

**What it proves:** the screenshot of the end of the run shows the weak-password check (2.1/2.3), `STAGE 4 Mapping` (3.1/3.2), `STAGE BONUS Risk Score` (creativity), `STAGE 5 Final Summary` (4.2), `STAGE 6 Search` (4.3), Searchsploit on the services, and `STAGE 7 Save to ZIP` (4.4). The STAGE headers at the start of the run also prove requirement 4.1.

## §9 Findings Summary

| # | Finding | Port | CVE | CVSS | Severity |
|---|---|---|---|---|---|
| 1 | vsftpd 2.3.4 Backdoor — RCE, confirmed `uid=0(root)` | 21 | CVE-2011-2523 | 10.0 | **CRITICAL** |
| 2 | Public exploits for vsftpd 2.3.4 (vulners) | 21 | multiple | 10.0 | **HIGH** |
| 3 | Outdated OpenSSH 4.7p1 (2007) | 22 | multiple | – | **HIGH** |
| 4 | Anonymous FTP enabled (code 230) | 21 | – | 5.3 | **MEDIUM** |
| 5 | Weak FTP password (`ftp:123456`) | 21 | – | 5.0 | **MEDIUM** |
| 6 | Outdated services: Apache 2.2.8, MySQL 5.0.51a, BIND 9.4.2, VNC 3.3, Samba 3.x | 80, 3306, 53, 5900, 445 | multiple | – | **MEDIUM** |

| 1 Critical (confirmed RCE) | 2 High | 3 Medium | 1 Password Found |
|---|---|---|---|

## §10 Security Recommendations

1. **Replace vsftpd 2.3.4 immediately** — the version containing the backdoor that allowed remote root (`uid=0`). Update to vsftpd 3.0.5 or later.
2. **Disable Anonymous FTP** — in the configuration file `/etc/vsftpd.conf`, set `anonymous_enable=NO`.
3. **Enforce a strong password policy** — replace the password `123456` with a password of 12+ characters.
4. **Update all outdated services** — OpenSSH, Apache, MySQL, BIND, Samba, VNC — all of which have publicly known exploits.
5. **Implement segmentation and a firewall** — allow only the required ports, and block internet access to internal services.
6. **Harden login services** — disable Telnet (unencrypted) in favour of SSH, and limit login attempts (fail2ban).

## §11 Conclusions

VULNER met all of the project requirements: receiving input, network scanning, password checking, vulnerability mapping, documentation and saving — everything is automated except for the initial input, the script is function-based, and it ran only on the lab network. The full scan of 256 addresses was completed within minutes and exposed a confirmed critical RCE vulnerability.

**Understanding — why the approach worked:**

- **Two-phase scanning** (fast TCP → NSE on live hosts only) prevented timeouts and shortened the runtime several times over.
- **Practical verification** — NSE did not only report on vsftpd; it also exploited it and returned `uid=0(root)`, and the password that was found was verified manually with `ftp`.
- **Risk score** — gives immediate prioritisation: **CRITICAL (18)** marks where to start.
- **Accuracy of evidence** — every finding in the report is backed by a matching screenshot, in accordance with the submission requirement.

---

*End of Report — VULNER · ZX301 //*
*November 2026 · Itay Azulay · s19 · TMagen773645 · Ben Dalal · Cyberium Simulator*
