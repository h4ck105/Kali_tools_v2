#!/usr/bin/env bash

DARK_BLUE="\e[34m"
GREEN="\e[32m"
BOLD_GREEN="\e[1;32m"
RED="\e[31m"
YELLOW="\e[33m"
CYAN="\e[36m"
BOLD_CYAN="\e[1;36m"
WHITE="\e[37m"
RESET="\e[0m"

reset_screen() {
    echo ""
    echo -e "${YELLOW}Resetting...${RESET}"
    sleep 1
}

banner() {
    clear
    echo -e "${WHITE}============================================${RESET}"
    echo -e "${WHITE}              KALI TOOLS v2                 ${RESET}"
    echo -e "${YELLOW}         made by: ThePeopleWatcher          ${RESET}"
    echo -e "${CYAN}   Authorized Lab Recon & Host Defense      ${RESET}"
    echo -e "${WHITE}============================================${RESET}"
}

check_root() {
    if [ "$EUID" -ne 0 ]; then
        echo -e "${RED}[!] Root privileges required for this action.${RESET}"
        echo -e "${YELLOW}    Re-run with: sudo ./kali_tools_v1.sh${RESET}"
        return 1
    fi
    return 0
}

valid_ip() {
    local ip="$1"
    [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}(/[0-9]{1,2})?$ ]] || [[ "$ip" =~ ^[0-9a-fA-F:]+(/[0-9]{1,3})?$ ]]
}

check_and_start_tor() {
    banner
    echo -e "${BOLD_CYAN}[ 1. TOR SERVICE CHECK & START ]${RESET}"
    echo ""

    if ! command -v tor >/dev/null 2>&1; then
        echo -e "${RED}Tor is not installed. Install with: sudo apt install tor${RESET}"
        read -r -p "Press Enter to return..."
        reset_screen
        return 1
    fi

    if pgrep -x "tor" >/dev/null 2>&1; then
        echo -e "${GREEN}[OK] Tor daemon is already running.${RESET}"
    else
        echo -e "${YELLOW}[!] Tor is not running. Starting tor service...${RESET}"
        if command -v service >/dev/null 2>&1; then
            sudo service tor start
        elif command -v systemctl >/dev/null 2>&1; then
            sudo systemctl start tor
        else
            tor --RunAsDaemon 1
        fi
        sleep 2
        if pgrep -x "tor" >/dev/null 2>&1; then
            echo -e "${GREEN}[OK] Tor started successfully.${RESET}"
        else
            echo -e "${RED}[X] Failed to start Tor. Check permissions or logs.${RESET}"
            read -r -p "Press Enter to return..."
            reset_screen
            return 1
        fi
    fi

    if command -v curl >/dev/null 2>&1; then
        echo -e "${DARK_BLUE}Checking Tor SOCKS5 exit IP...${RESET}"
        local tor_ip
        tor_ip=$(curl -s --socks5-hostname 127.0.0.1:9050 https://check.torproject.org/api/ip | grep -oE '"IP":"[^"]+"' | cut -d'"' -f4)
        if [ -n "$tor_ip" ]; then
            echo -e "${GREEN}Tor Exit IP:${RESET} $tor_ip"
        else
            echo -e "${YELLOW}Could not fetch exit IP right away (circuit may still be building).${RESET}"
        fi
    fi

    read -r -p "Press Enter to continue..."
    reset_screen
    return 0
}

run_nslookup() {
    banner
    echo -e "${BOLD_CYAN}[ 2. NSLOOKUP IP RESOLVER ]${RESET}"
    echo ""
    read -r -p "Enter website/domain (e.g. example.com): " domain

    if [ -z "$domain" ]; then
        echo -e "${RED}Domain cannot be empty!${RESET}"
        reset_screen
        return
    fi

    if ! command -v nslookup >/dev/null 2>&1; then
        echo -e "${RED}nslookup not found. Install dnsutils: sudo apt install dnsutils${RESET}"
        read -r -p "Press Enter to return..."
        reset_screen
        return
    fi

    echo ""
    echo -e "${DARK_BLUE}Resolving ${domain}...${RESET}"
    echo ""
    nslookup "$domain" | awk '/^Name:/{name=$2} /^Address: /{if ($2 !~ /^127\./) print "IPv4 / Resolved IP: " $2} /^Address [0-9]+:/{print "Resolved Address: " $3}'
    echo ""
    echo -e "${CYAN}--- Full nslookup output ---${RESET}"
    nslookup "$domain"
    read -r -p "Press Enter to return..."
    reset_screen
}

run_nmap_proxychains() {
    banner
    echo -e "${BOLD_CYAN}[ 3. NMAP (1-25) VIA PROXYCHAINS4 -QUIET ]${RESET}"
    echo ""

    if ! command -v proxychains4 >/dev/null 2>&1 || ! command -v nmap >/dev/null 2>&1; then
        echo -e "${RED}Ensure both proxychains4 and nmap are installed.${RESET}"
        read -r -p "Press Enter to return..."
        reset_screen
        return
    fi

    if ! pgrep -x "tor" >/dev/null 2>&1; then
        echo -e "${YELLOW}[!] Warning: Tor is not running. Start Option 1 first for Tor routing.${RESET}"
        echo ""
    fi

    read -r -p "Enter target IP or host: " target
    if [ -z "$target" ]; then
        echo -e "${RED}Target cannot be empty!${RESET}"
        reset_screen
        return
    fi

    echo ""
    echo -e "${GREEN} 1.${RESET} TCP Connect Top 1000 (-sT)                    ${GREEN}14.${RESET} HTTP Title & Headers (-p80,443 --script http-title,http-headers)"
    echo -e "${GREEN} 2.${RESET} Fast Top 100 TCP (-sT -F)                     ${GREEN}15.${RESET} SSL/TLS Cert Info (-p443 --script ssl-cert)"
    echo -e "${GREEN} 3.${RESET} Service/Version Scan (-sT -sV)                 ${GREEN}16.${RESET} SSH Algorithms/Banner (-p22 --script ssh2-enum-algos)"
    echo -e "${GREEN} 4.${RESET} Version Light (-sT -sV --version-light)      ${GREEN}17.${RESET} FTP Anonymous/Banner (-p21 --script ftp-anon,banner)"
    echo -e "${GREEN} 5.${RESET} Version Intense (-sT -sV --version-intensity 7)${GREEN}18.${RESET} SMB Shares/OS (-p445 --script smb-os-discovery)"
    echo -e "${GREEN} 6.${RESET} Default Safe NSE (-sT -sC)                   ${GREEN}19.${RESET} DNS Version/Scripts (-p53 --script dns-nsid)"
    echo -e "${GREEN} 7.${RESET} Combined Safe + Version (-sT -sC -sV)          ${GREEN}20.${RESET} MySQL Info (-p3306 --script mysql-info)"
    echo -e "${GREEN} 8.${RESET} Web Ports Only (-sT -p80,443,8080,8443)      ${GREEN}21.${RESET} Common Admin/DB Ports (-sT -p21,22,23,25,53,80,110,139,143,443,445,3306,3389,8080)"
    echo -e "${GREEN} 9.${RESET} Mail/Auth Ports (-sT -p25,110,143,465,587,993,995)${GREEN}22.${RESET} High Ports Scan (-sT -p8000-9000)"
    echo -e "${GREEN}10.${RESET} File/Remote Ports (-sT -p21,22,445,2049,3389,5900)${GREEN}23.${RESET} Full 65535 TCP (-sT -p- -T4)"
    echo -e "${GREEN}11.${RESET} Skip Host Discovery (-sT -Pn)                 ${GREEN}24.${RESET} Vuln NSE Category (-sT --script vuln)"
    echo -e "${GREEN}12.${RESET} Open Ports Only (--open -sT)                 ${GREEN}25.${RESET} Verbose Version + Open (-sT -sV --open -v)"
    echo -e "${GREEN}13.${RESET} Timing Polite T2 (-sT -T2 -F)"
    echo ""
    read -r -p "Select scan (1-25): " opt

    local nmap_args=""
    case "$opt" in
        1)  nmap_args="-sT" ;;
        2)  nmap_args="-sT -F" ;;
        3)  nmap_args="-sT -sV" ;;
        4)  nmap_args="-sT -sV --version-light" ;;
        5)  nmap_args="-sT -sV --version-intensity 7" ;;
        6)  nmap_args="-sT -sC" ;;
        7)  nmap_args="-sT -sC -sV" ;;
        8)  nmap_args="-sT -p 80,443,8080,8443 -sV" ;;
        9)  nmap_args="-sT -p 25,110,143,465,587,993,995 -sV" ;;
        10) nmap_args="-sT -p 21,22,445,2049,3389,5900 -sV" ;;
        11) nmap_args="-sT -Pn -F" ;;
        12) nmap_args="-sT --open" ;;
        13) nmap_args="-sT -T2 -F" ;;
        14) nmap_args="-sT -p 80,443 --script http-title,http-headers" ;;
        15) nmap_args="-sT -p 443 --script ssl-cert" ;;
        16) nmap_args="-sT -p 22 --script ssh2-enum-algos" ;;
        17) nmap_args="-sT -p 21 --script ftp-anon,banner" ;;
        18) nmap_args="-sT -p 445 --script smb-os-discovery" ;;
        19) nmap_args="-sT -p 53 --script dns-nsid" ;;
        20) nmap_args="-sT -p 3306 --script mysql-info" ;;
        21) nmap_args="-sT -p 21,22,23,25,53,80,110,139,143,443,445,3306,3389,8080" ;;
        22) nmap_args="-sT -p 8000-9000 -T4" ;;
        23) nmap_args="-sT -p- -T4" ;;
        24) nmap_args="-sT --script vuln" ;;
        25) nmap_args="-sT -sV --open -v" ;;
        *)
            echo -e "${RED}Invalid scan number (1-25)!${RESET}"
            reset_screen
            return
            ;;
    esac

    echo ""
    echo -e "${DARK_BLUE}Running proxychains4 -q nmap ${nmap_args} ${target}...${RESET}"
    echo ""
    # shellcheck disable=SC2086
    proxychains4 -q nmap $nmap_args "$target"
    read -r -p "Press Enter to return..."
    reset_screen
}

run_ping_suite() {
    banner
    echo -e "${BOLD_CYAN}[ 4. PING SCAN (1-10) - CAPPED AT 4 PACKETS ]${RESET}"
    echo ""
    read -r -p "Enter target IP or host: " target

    if [ -z "$target" ]; then
        echo -e "${RED}Target cannot be empty!${RESET}"
        reset_screen
        return
    fi

    echo ""
    echo -e "${GREEN} 1.${RESET} Standard 4-Packet Ping (-c 4)"
    echo -e "${GREEN} 2.${RESET} Fast Interval 0.2s, 4 Packets (-c 4 -i 0.2)"
    echo -e "${GREEN} 3.${RESET} Quiet Summary Only, 4 Packets (-c 4 -q)"
    echo -e "${GREEN} 4.${RESET} Small Payload (32 bytes), 4 Packets (-c 4 -s 32)"
    echo -e "${GREEN} 5.${RESET} Larger Payload (512 bytes), 4 Packets (-c 4 -s 512)"
    echo -e "${GREEN} 6.${RESET} Custom TTL (64), 4 Packets (-c 4 -t 64)"
    echo -e "${GREEN} 7.${RESET} Don't Fragment Flag (-c 4 -M do)"
    echo -e "${GREEN} 8.${RESET} Audible/Bell on Reply (-c 4 -a)"
    echo -e "${GREEN} 9.${RESET} Numeric Output Only (-c 4 -n)"
    echo -e "${GREEN}10.${RESET} Timeout 2s per Reply, 4 Packets (-c 4 -W 2)"
    echo ""
    read -r -p "Select ping mode (1-10): " p_opt

    local ping_args=""
    case "$p_opt" in
        1)  ping_args="-c 4" ;;
        2)  ping_args="-c 4 -i 0.2" ;;
        3)  ping_args="-c 4 -q" ;;
        4)  ping_args="-c 4 -s 32" ;;
        5)  ping_args="-c 4 -s 512" ;;
        6)  ping_args="-c 4 -t 64" ;;
        7)  ping_args="-c 4 -M do" ;;
        8)  ping_args="-c 4 -a" ;;
        9)  ping_args="-c 4 -n" ;;
        10) ping_args="-c 4 -W 2" ;;
        *)
            echo -e "${RED}Invalid ping mode (1-10)!${RESET}"
            reset_screen
            return
            ;;
    esac

    echo ""
    echo -e "${DARK_BLUE}Running ping ${ping_args} ${target}...${RESET}"
    echo ""
    # shellcheck disable=SC2086
    ping $ping_args "$target"
    read -r -p "Press Enter to return..."
    reset_screen
}

run_extra_kali_tools() {
    banner
    echo -e "${BOLD_CYAN}[ 5. KALI OSINT, WEB & AUTH LAB TOOLS ]${RESET}"
    echo -e "${YELLOW}Authorized lab targets only.${RESET}"
    echo ""
    echo -e "${GREEN} 1.${RESET} Metasploit Framework (msfconsole)"
    echo -e "${GREEN} 2.${RESET} Web Tech Fingerprint (whatweb)"
    echo -e "${GREEN} 3.${RESET} Directory/File Enumeration (gobuster dir)"
    echo -e "${GREEN} 4.${RESET} Web Server Config Scan (nikto)"
    echo -e "${GREEN} 5.${RESET} Domain Registration Lookup (whois)"
    echo -e "${GREEN} 6.${RESET} OSINT Subdomain/Email Gatherer (theHarvester)"
    echo -e "${GREEN} 7.${RESET} WordPress Security Scanner (wpscan)"
    echo -e "${GREEN} 8.${RESET} SQL Injection Lab Audit (sqlmap --batch)"
    echo -e "${GREEN} 9.${RESET} Login Credential Audit (hydra)"
    echo -e "${GREEN}10.${RESET} Web Proxy Suite GUI (burpsuite)"
    echo -e "${GREEN}11.${RESET} Back to Main Menu"
    echo ""
    read -r -p "Select tool (1-11): " t_opt

    case "$t_opt" in
        1)
            if command -v msfconsole >/dev/null 2>&1; then
                msfconsole
            else
                echo -e "${RED}msfconsole not installed.${RESET}"
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        2)
            read -r -p "Enter target URL (e.g. http://10.10.10.10): " url
            if [ -n "$url" ] && command -v whatweb >/dev/null 2>&1; then
                whatweb "$url"
            else
                echo -e "${RED}Missing URL or whatweb not installed.${RESET}"
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        3)
            read -r -p "Enter target URL (e.g. http://10.10.10.10): " url
            read -r -p "Wordlist path (default /usr/share/wordlists/dirb/common.txt): " wl
            wl="${wl:-/usr/share/wordlists/dirb/common.txt}"
            if [ -n "$url" ] && [ -f "$wl" ] && command -v gobuster >/dev/null 2>&1; then
                gobuster dir -u "$url" -w "$wl"
            else
                echo -e "${RED}Check URL, wordlist path, or gobuster installation.${RESET}"
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        4)
            read -r -p "Enter target host/URL: " host
            if [ -n "$host" ] && command -v nikto >/dev/null 2>&1; then
                nikto -h "$host"
            else
                echo -e "${RED}Missing host or nikto not installed.${RESET}"
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        5)
            read -r -p "Enter domain or IP: " target
            if [ -n "$target" ] && command -v whois >/dev/null 2>&1; then
                whois "$target"
            else
                echo -e "${RED}Missing target or whois not installed.${RESET}"
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        6)
            if ! command -v theHarvester >/dev/null 2>&1; then
                echo -e "${RED}theHarvester not installed (sudo apt install theharvester).${RESET}"
            else
                read -r -p "Enter domain (e.g. example.com): " dom
                if [ -n "$dom" ]; then
                    theHarvester -d "$dom" -b crtsh,dnsdumpster,hackertarget
                fi
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        7)
            if ! command -v wpscan >/dev/null 2>&1; then
                echo -e "${RED}wpscan not installed (sudo apt install wpscan).${RESET}"
            else
                read -r -p "Enter WordPress lab URL (e.g. http://10.10.10.10): " wp_url
                if [ -n "$wp_url" ]; then
                    wpscan --url "$wp_url" --enumerate vp,vt,u
                fi
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        8)
            if ! command -v sqlmap >/dev/null 2>&1; then
                echo -e "${RED}sqlmap not installed (sudo apt install sqlmap).${RESET}"
            else
                read -r -p "Enter authorized lab URL with parameter (e.g. http://10.10.10.10/item.php?id=1): " sq_url
                if [ -n "$sq_url" ]; then
                    sqlmap -u "$sq_url" --batch --level=1 --risk=1
                fi
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        9)
            if ! command -v hydra >/dev/null 2>&1; then
                echo -e "${RED}hydra not installed (sudo apt install hydra).${RESET}"
            else
                read -r -p "Enter authorized lab IP/host: " h_target
                read -r -p "Service (e.g. ssh, ftp, http-get): " h_svc
                read -r -p "Username to audit: " h_user
                read -r -p "Password wordlist (default /usr/share/wordlists/rockyou.txt): " h_wl
                h_wl="${h_wl:-/usr/share/wordlists/rockyou.txt}"
                if [ -n "$h_target" ] && [ -n "$h_svc" ] && [ -n "$h_user" ] && [ -f "$h_wl" ]; then
                    hydra -l "$h_user" -P "$h_wl" -t 4 "$h_target" "$h_svc"
                else
                    echo -e "${RED}Missing parameter or wordlist file not found.${RESET}"
                fi
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        10)
            if command -v burpsuite >/dev/null 2>&1; then
                echo -e "${DARK_BLUE}Launching Burp Suite in background...${RESET}"
                burpsuite >/dev/null 2>&1 &
            else
                echo -e "${RED}burpsuite not installed (requires desktop GUI).${RESET}"
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        11)
            reset_screen
            ;;
        *)
            echo -e "${RED}Invalid selection!${RESET}"
            reset_screen
            ;;
    esac
}

run_traffic_and_wireless() {
    banner
    echo -e "${BOLD_CYAN}[ 6. PACKET ANALYSIS & WIRELESS (KALI ROOT) ]${RESET}"
    echo ""
    echo -e "${GREEN}1.${RESET} Wireshark Packet Analyzer GUI (wireshark)"
    echo -e "${GREEN}2.${RESET} Wifite Wireless Auditor [ROOT REQUIRED] (wifite)"
    echo -e "${GREEN}3.${RESET} Back to Main Menu"
    echo ""
    read -r -p "Select option (1-3): " w_opt

    case "$w_opt" in
        1)
            if command -v wireshark >/dev/null 2>&1; then
                echo -e "${DARK_BLUE}Launching Wireshark...${RESET}"
                wireshark >/dev/null 2>&1 &
            else
                echo -e "${RED}wireshark not installed (sudo apt install wireshark).${RESET}"
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        2)
            if check_root; then
                if command -v wifite >/dev/null 2>&1; then
                    echo -e "${YELLOW}[*] Starting wifite on your owned/authorized wireless lab...${RESET}"
                    wifite
                else
                    echo -e "${RED}wifite not installed (sudo apt install wifite).${RESET}"
                fi
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        3)
            reset_screen
            ;;
        *)
            echo -e "${RED}Invalid selection!${RESET}"
            reset_screen
            ;;
    esac
}

run_defense_system() {
    banner
    echo -e "${BOLD_CYAN}[ 7. LOCAL HOST DEFENSE & IP PROTECTION ]${RESET}"
    echo -e "${YELLOW}Protects THIS machine using UFW/iptables firewall rules.${RESET}"
    echo ""
    echo -e "${GREEN}1.${RESET} Enable Baseline Host Defense (Default Deny Incoming + Drop Invalid)"
    echo -e "${GREEN}2.${RESET} Protect IP: Restrict SSH/Admin Access Only to Trusted IP"
    echo -e "${GREEN}3.${RESET} Block Threat IP: Drop All Incoming Traffic From an Attacking IP"
    echo -e "${GREEN}4.${RESET} Remove IP Rule (Unblock / Delete Rule for an IP)"
    echo -e "${GREEN}5.${RESET} View Active Firewall Status & Rules"
    echo -e "${GREEN}6.${RESET} Back to Main Menu"
    echo ""
    read -r -p "Select defense option (1-6): " d_opt

    case "$d_opt" in
        1)
            if check_root; then
                if command -v ufw >/dev/null 2>&1; then
                    ufw default deny incoming
                    ufw default allow outgoing
                    ufw --force enable
                    echo -e "${GREEN}[OK] UFW baseline defense enabled (incoming blocked, outgoing allowed).${RESET}"
                elif command -v iptables >/dev/null 2>&1; then
                    iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
                    iptables -A INPUT -m conntrack --ctstate INVALID -j DROP
                    iptables -A INPUT -i lo -j ACCEPT
                    echo -e "${GREEN}[OK] iptables stateful & invalid-packet protection applied.${RESET}"
                else
                    echo -e "${RED}Neither ufw nor iptables found. Install with: sudo apt install ufw${RESET}"
                fi
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        2)
            if check_root; then
                read -r -p "Enter your trusted IP to protect/allowlist (e.g. 192.168.1.50): " trust_ip
                if ! valid_ip "$trust_ip"; then
                    echo -e "${RED}[!] Invalid IP format.${RESET}"
                elif command -v ufw >/dev/null 2>&1; then
                    ufw default deny incoming
                    ufw allow from "$trust_ip" to any port 22 proto tcp
                    ufw --force enable
                    echo -e "${GREEN}[OK] SSH (port 22) locked exclusively to trusted IP: ${trust_ip}${RESET}"
                elif command -v iptables >/dev/null 2>&1; then
                    iptables -I INPUT -p tcp --dport 22 -s "$trust_ip" -j ACCEPT
                    iptables -A INPUT -p tcp --dport 22 -j DROP
                    echo -e "${GREEN}[OK] SSH (port 22) locked exclusively to trusted IP: ${trust_ip}${RESET}"
                else
                    echo -e "${RED}Install ufw first: sudo apt install ufw${RESET}"
                fi
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        3)
            if check_root; then
                read -r -p "Enter suspicious/attacking IP to block from this machine: " bad_ip
                if ! valid_ip "$bad_ip"; then
                    echo -e "${RED}[!] Invalid IP format.${RESET}"
                elif command -v ufw >/dev/null 2>&1; then
                    ufw insert 1 deny from "$bad_ip" to any
                    ufw --force enable
                    echo -e "${GREEN}[OK] Blocked all incoming traffic from ${bad_ip}.${RESET}"
                elif command -v iptables >/dev/null 2>&1; then
                    iptables -I INPUT -s "$bad_ip" -j DROP
                    echo -e "${GREEN}[OK] Dropped all incoming packets from ${bad_ip}.${RESET}"
                else
                    echo -e "${RED}Install ufw first: sudo apt install ufw${RESET}"
                fi
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        4)
            if check_root; then
                read -r -p "Enter IP to remove rules for: " clean_ip
                if ! valid_ip "$clean_ip"; then
                    echo -e "${RED}[!] Invalid IP format.${RESET}"
                elif command -v ufw >/dev/null 2>&1; then
                    ufw delete deny from "$clean_ip" to any 2>/dev/null
                    ufw delete allow from "$clean_ip" to any port 22 proto tcp 2>/dev/null
                    echo -e "${GREEN}[OK] Removed UFW rules matching ${clean_ip}.${RESET}"
                elif command -v iptables >/dev/null 2>&1; then
                    iptables -D INPUT -s "$clean_ip" -j DROP 2>/dev/null
                    echo -e "${GREEN}[OK] Removed iptables drop rule for ${clean_ip}.${RESET}"
                fi
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        5)
            if check_root; then
                if command -v ufw >/dev/null 2>&1; then
                    ufw status verbose
                elif command -v iptables >/dev/null 2>&1; then
                    iptables -L INPUT -v -n
                fi
            fi
            read -r -p "Press Enter to return..."
            reset_screen
            ;;
        6)
            reset_screen
            ;;
        *)
            echo -e "${RED}Invalid selection!${RESET}"
            reset_screen
            ;;
    esac
}

while true; do
    banner
    echo -e "${DARK_BLUE}1.${RESET} Tor Check & Start (Run Before Scanning)"
    echo -e "${DARK_BLUE}2.${RESET} nslookup (Domain -> IP)"
    echo -e "${DARK_BLUE}3.${RESET} Nmap Scan (1-25) via proxychains4 (Quiet)"
    echo -e "${DARK_BLUE}4.${RESET} Ping Scan (1-10) - 4 Packets Only"
    echo -e "${DARK_BLUE}5.${RESET} Kali Lab Tools (Metasploit, Web, SQLMap, Hydra, Burp, Harvester)"
    echo -e "${DARK_BLUE}6.${RESET} Traffic & Wireless (Wireshark & Wifite [Root])"
    echo -e "${DARK_BLUE}7.${RESET} Local Defense System & IP Firewall Protection [Root]"
    echo -e "${DARK_BLUE}8.${RESET} Exit"
    echo ""
    read -r -p "Select an option: " main_choice

    case "$main_choice" in
        1) check_and_start_tor ;;
        2) run_nslookup ;;
        3) run_nmap_proxychains ;;
        4) run_ping_suite ;;
        5) run_extra_kali_tools ;;
        6) run_traffic_and_wireless ;;
        7) run_defense_system ;;
        8)
            echo -e "${GREEN}Exiting KALI TOOLS v1.1...${RESET}"
            sleep 1
            exit 0
            ;;
        *)
            echo -e "${RED}Invalid Option!${RESET}"
            reset_screen
            ;;
    esac
done

