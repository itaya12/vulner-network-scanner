# VULNER — Automated Network Penetration Testing & Vulnerability Scanner

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![Language](https://img.shields.io/badge/language-Bash-4EAA25)
![Focus](https://img.shields.io/badge/focus-Penetration%20Testing-blue)
![Lab only](https://img.shields.io/badge/use-Authorized%20Lab%20Only-red)

**Author:** Itay Azulay (GitHub: [`itaya12`](https://github.com/itaya12))
**Course:** ZX301 — Penetration Testing · **Unit:** TMagen773645 · **Student Code:** s19 · **Date:** November 2026

---

## Overview

**VULNER** is a Bash script that performs an automated penetration test of a network and generates a report automatically, developed as the final project of the ZX301 course. The project implements every requirement of the assignment in an almost fully automated way: it asks the user for the network to scan, validates the input, scans the network, checks services, tests for weak passwords, maps vulnerabilities, and reports and saves all results. Everything runs automatically after a single input stage, on the lab network only, and the code is organised into functions.

> The full English translation of the final project report is in **[REPORT.md](REPORT.md)**.

## Pipeline

| Stage | Name | Description |
|---|---|---|
| 1 | **Setting User Input** | Network, output folder, scan mode and password-list choice, with input validation |
| 2 | **Scanning Network** | Nmap TCP/UDP + service/version detection + NSE (Full mode) |
| 3 | **Weak Credentials** | Hydra against SSH, RDP, FTP and TELNET |
| 4 | **Mapping Vulnerabilities** | NSE + Searchsploit (Full mode only) |
| 5 | **Summary, Search, Save** | Summary of findings, search within the results, save to ZIP |
| Bonus | **Risk Score (Creativity)** | Automatic risk score for each host |

Two scan modes are offered:

- **Basic** — TCP/UDP scan + service versions + weak-password checks.
- **Full** — everything in Basic, plus NSE vulnerability scripts and Searchsploit mapping.

## Lab Environment

The test was performed on an isolated lab network (VMware NAT), in line with the instruction *"Run Vulner only on the lab network"*.

| Role | Machine | IP Address | Open Ports |
|---|---|---|---|
| Attacker | Kali Linux 2026.1 | `192.168.35.138` | 21, 22 |
| Target | Metasploitable 2 | `192.168.35.128` | 11 ports |
| Gateway | VMware NAT | `192.168.35.1` | 135, 139, 445 |
| DNS | VMware DNS | `192.168.35.2` | 53 |

**Tools:** Nmap 7.98 (port and service scanning + NSE vuln scripts), Hydra (brute force against login services SSH/RDP/FTP/TELNET), Searchsploit (ExploitDB lookup by service version).

## Execution at a Glance

| Addresses scanned | Live hosts | Open ports on target | Critical RCE confirmed |
|---|---|---|---|
| 256 | 4 | 11 | 1 |

## Key Findings

| # | Finding | Port | CVE | CVSS | Severity |
|---|---|---|---|---|---|
| 1 | vsftpd 2.3.4 backdoor — RCE, confirmed `uid=0(root)` | 21 | CVE-2011-2523 | 10.0 | **CRITICAL** |
| 2 | Public exploits for vsftpd 2.3.4 (vulners) | 21 | multiple | 10.0 | **HIGH** |
| 3 | Outdated OpenSSH 4.7p1 (2007) | 22 | multiple | – | **HIGH** |
| 4 | Anonymous FTP enabled (code 230) | 21 | – | 5.3 | **MEDIUM** |
| 5 | Weak FTP password (`ftp:123456`) | 21 | – | 5.0 | **MEDIUM** |
| 6 | Outdated services: Apache 2.2.8, MySQL 5.0.51a, BIND 9.4.2, VNC 3.3, Samba 3.x | 80, 3306, 53, 5900, 445 | multiple | – | **MEDIUM** |

Totals: **1 critical** (confirmed RCE), **2 high**, **3 medium**, **1 weak password found**.

## Custom Risk Score

The creativity requirement asked for *"at least one improvement that they personally thought of ... intentional and explained"*. VULNER adds an automatic risk score calculated for each host and labelled by the severity of its findings.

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

## Security Recommendations

1. **Replace vsftpd 2.3.4 immediately** — this version contains the backdoor that allowed remote root (`uid=0`). Update to vsftpd 3.0.5 or later.
2. **Disable Anonymous FTP** — set `anonymous_enable=NO` in `/etc/vsftpd.conf`.
3. **Enforce a strong password policy** — replace the password `123456` with a password of 12+ characters.
4. **Update all outdated services** — OpenSSH, Apache, MySQL, BIND, Samba, VNC — all of which have publicly known exploits.
5. **Implement segmentation and a firewall** — allow only the required ports and block internet access to internal services.
6. **Harden login services** — disable Telnet (unencrypted) in favour of SSH, and limit login attempts (fail2ban).

## Output Files

| File | Size | Contents |
|---|---|---|
| `nmap_nse.txt` | 159K | Full NSE vuln output |
| `nmap_scan.txt` | 2.8K | TCP scan results |
| `vulnerabilities.txt` | 78K | Searchsploit results |
| `weak_credentials.txt` | 237B | Weak passwords found |
| `risk_scores.txt` | 362B | Risk score per host |

All results are archived into a timestamped ZIP, e.g. `output_20261122_060621.zip`.

## Repository Contents

```
vulner-network-scanner/
├── README.md   # Project overview (this file)
├── vulner.sh   # Automated scanner script (lab use only)
├── REPORT.md   # Full English translation of the final project report
├── LICENSE     # MIT License
└── .gitignore
```

## Disclaimer

> **Authorized lab environments and educational use only.**

VULNER was built as coursework and was run only on an isolated lab network against intentionally vulnerable training machines. Scanning, credential testing or exploiting systems without explicit authorization is illegal. Use these techniques only on systems you own or are explicitly permitted to test.

## License

Released under the [MIT License](LICENSE). Copyright (c) 2026 Itay Azulay.
