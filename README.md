# KALI TOOLS v2

![KALI TOOLS v1 terminal menu](Screenshot_20261214_112508_Termux.jpg)

An upgraded multi-functional Kali Linux toolkit for authorized lab reconnaissance, web/OSINT auditing, Tor routing, and local host firewall protection.

## What's New in v2
- **Expanded Lab Tools (Option 5):** Added `theHarvester`, `wpscan`, `sqlmap`, `hydra`, and `burpsuite` alongside `msfconsole`, `whatweb`, `gobuster`, `nikto`, and `whois`.
- **Traffic & Wireless Auditing (Option 6):** Added `wireshark` and root-checked `wifite` support.
- **Local Host Defense & IP Protection (Option 7):** Added UFW/`iptables` baseline host hardening, trusted-IP SSH allowlisting, and malicious-IP blocking.

## Installation & Usage

```bash
git clone [https://github.com/h4ck105/Kali_tools_v2.git](https://github.com/h4ck105/Kali_tools_v2.git)
cd Kali_tools_v2
chmod +x kali_tools_v2.sh
./kali_tools_v2.sh
```

## Notes
- Run with `sudo ./kali_tools_v2.sh` when using root-required modules (`wifite` and UFW/`iptables` firewall rules).
- Ensure required tools (`nmap`, `tor`, `proxychains4`, `dnsutils`, `ufw`, etc.) are installed on your Kali system.
- Use strictly on networks, wireless setups, and targets you own or have explicit written authorization to test.
