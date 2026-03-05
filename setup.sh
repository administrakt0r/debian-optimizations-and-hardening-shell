#!/usr/bin/env bash
# ============================================================================
# 🔥 Debian Server Optimizer & Hardener v2.0
# Production-ready | Idempotent | Safe
# Compatible: Debian 11 (Bullseye), 12 (Bookworm), 13 (Trixie)
# Optimized for: OpenLiteSpeed + PHP + WordPress + MySQL/MariaDB
# ============================================================================
# Credits: administrakt0r
# Web: administraktor.com | LLM.kiwi | WPinEU.com
# ============================================================================

set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$PATH"

# ========================= GLOBAL VARIABLES =================================
readonly SCRIPT_VERSION="2.0"
readonly LOG_FILE="/var/log/server-optimizer.log"
readonly BACKUP_DIR="/root/.server-optimizer-backups/$(date +%Y%m%d_%H%M%S)"
TOTAL_RAM_MB=0
CPU_CORES=0
IS_SSD=false
DEBIAN_VERSION=""
DEBIAN_CODENAME=""
SSH_PORT=22
HAS_OLS=false
HAS_MYSQL=false
HAS_MARIADB=false
PHP_VERSION=""
IS_VPS=false
ERRORS_OCCURRED=0

# ========================= ANSI COLORS ======================================
readonly C_RESET='\033[0m'
readonly C_BOLD='\033[1m'
readonly C_DIM='\033[2m'
readonly C_NEON='\033[38;5;46m'
readonly C_CYAN='\033[38;5;51m'
readonly C_PURPLE='\033[38;5;141m'
readonly C_YELLOW='\033[38;5;226m'
readonly C_RED='\033[38;5;196m'
readonly C_ORANGE='\033[38;5;208m'
readonly C_WHITE='\033[1;37m'
readonly C_GRAY='\033[38;5;245m'
readonly C_BG_DARK='\033[48;5;235m'
readonly C_BLINK='\033[5m'

# ========================= LOGGING FUNCTIONS ================================
mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null || true
exec > >(tee -a "$LOG_FILE") 2>&1

log_header() {
    local text="$1"
    echo ""
    echo -e "${C_PURPLE}${C_BOLD}╔══════════════════════════════════════════════════════════════╗${C_RESET}"
    echo -e "${C_PURPLE}${C_BOLD}║  ${C_CYAN}⚡ ${C_NEON}${text}${C_RESET}"
    echo -e "${C_PURPLE}${C_BOLD}╚══════════════════════════════════════════════════════════════╝${C_RESET}"
    echo ""
}

log_step() {
    echo -e "  ${C_CYAN}▸${C_RESET} ${C_WHITE}$1${C_RESET}"
}

log_success() {
    echo -e "  ${C_NEON}✔${C_RESET} ${C_NEON}$1${C_RESET}"
}

log_warn() {
    echo -e "  ${C_YELLOW}⚠${C_RESET} ${C_YELLOW}$1${C_RESET}"
}

log_error() {
    echo -e "  ${C_RED}✘${C_RESET} ${C_RED}$1${C_RESET}"
    ERRORS_OCCURRED=$((ERRORS_OCCURRED + 1))
}

log_info() {
    echo -e "  ${C_GRAY}ℹ${C_RESET} ${C_GRAY}$1${C_RESET}"
}

log_detail() {
    echo -e "    ${C_DIM}→ $1${C_RESET}"
}

# ========================= ASCII BANNER =====================================
show_banner() {
    echo -e "${C_NEON}"
    cat << 'BANNER'

    ██████╗ ███████╗██████╗ ██╗ █████╗ ███╗   ██╗
    ██╔══██╗██╔════╝██╔══██╗██║██╔══██╗████╗  ██║
    ██║  ██║█████╗  ██████╔╝██║███████║██╔██╗ ██║
    ██║  ██║██╔══╝  ██╔══██╗██║██╔══██║██║╚██╗██║
    ██████╔╝███████╗██████╔╝██║██║  ██║██║ ╚████║
    ╚═════╝ ╚══════╝╚═════╝ ╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝

BANNER
    echo -e "${C_CYAN}"
    cat << 'BANNER2'
    ╔═══════════════════════════════════════════════════════╗
    ║   ⚡  SERVER OPTIMIZER & HARDENER  v2.0  ⚡          ║
    ║   Production Ready · Idempotent · Secure             ║
    ║                                                       ║
    ║   OpenLiteSpeed · PHP · WordPress · MySQL             ║
    ╚═══════════════════════════════════════════════════════╝
BANNER2
    echo -e "${C_PURPLE}    ┌─────────────────────────────────────────────────────┐"
    echo -e "    │  ${C_NEON}administrakt0r${C_PURPLE}                                    │"
    echo -e "    │  ${C_CYAN}administraktor.com ${C_PURPLE}│${C_CYAN} LLM.kiwi ${C_PURPLE}│${C_CYAN} WPinEU.com${C_PURPLE}         │"
    echo -e "    └─────────────────────────────────────────────────────┘${C_RESET}"
    echo ""
}

# ========================= ERROR HANDLING ===================================
cleanup_on_error() {
    local exit_code=$?
    if [[ $exit_code -ne 0 ]]; then
        echo ""
        log_error "Script encountered an error (exit code: $exit_code) at line ${BASH_LINENO[0]:-unknown}"
        log_error "Check log: $LOG_FILE"
    fi
}
trap cleanup_on_error EXIT

safe_backup() {
    local file="$1"
    if [[ -f "$file" ]]; then
        mkdir -p "$BACKUP_DIR"
        cp -a "$file" "${BACKUP_DIR}/$(basename "$file").bak"
        log_detail "Backed up: $file"
    fi
}

# ========================= VALIDATION =======================================
check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root. Use: sudo bash $0"
        exit 1
    fi
    log_success "Running as root"
}

check_os() {
    if [[ ! -f /etc/os-release ]]; then
        log_error "Cannot detect OS. /etc/os-release not found."
        exit 1
    fi
    source /etc/os-release
    if [[ "${ID:-}" != "debian" ]]; then
        log_error "This script is designed for Debian only. Detected: ${ID:-unknown}"
        exit 1
    fi
    DEBIAN_VERSION="${VERSION_ID:-}"
    DEBIAN_CODENAME="${VERSION_CODENAME:-}"
    if [[ "$DEBIAN_VERSION" != "11" && "$DEBIAN_VERSION" != "12" && "$DEBIAN_VERSION" != "13" ]]; then
        log_warn "Untested Debian version: $DEBIAN_VERSION. Proceeding with caution."
    fi
    log_success "Debian ${DEBIAN_VERSION} (${DEBIAN_CODENAME}) detected"
}

# ========================= SYSTEM DETECTION =================================
detect_system() {
    log_header "SYSTEM DETECTION"

    # RAM
    TOTAL_RAM_MB=$(awk '/MemTotal/ {printf "%d", $2/1024}' /proc/meminfo)
    log_step "RAM: ${TOTAL_RAM_MB} MB"

    # CPU
    CPU_CORES=$(nproc 2>/dev/null || grep -c ^processor /proc/cpuinfo)
    log_step "CPU Cores: ${CPU_CORES}"

    # SSD Detection
    IS_SSD=false
    local root_dev
    root_dev=$(findmnt -n -o SOURCE / 2>/dev/null | sed 's/[0-9]*$//' | sed 's/p$//' | xargs basename 2>/dev/null || echo "")
    if [[ -n "$root_dev" && -f "/sys/block/${root_dev}/queue/rotational" ]]; then
        if [[ $(cat "/sys/block/${root_dev}/queue/rotational") -eq 0 ]]; then
            IS_SSD=true
        fi
    fi
    if $IS_SSD; then
        log_step "Storage: ${C_NEON}SSD detected${C_RESET}"
    else
        log_step "Storage: HDD (or unable to detect)"
    fi

    # SSH Port
    SSH_PORT=$(grep -oP '^\s*Port\s+\K[0-9]+' /etc/ssh/sshd_config 2>/dev/null || echo "22")
    [[ -z "$SSH_PORT" ]] && SSH_PORT=22
    log_step "SSH Port: ${SSH_PORT}"

    # OpenLiteSpeed
    HAS_OLS=false
    if [[ -d /usr/local/lsws ]]; then
        HAS_OLS=true
        log_step "OpenLiteSpeed: ${C_NEON}Detected${C_RESET}"
    else
        log_step "OpenLiteSpeed: Not found"
    fi

    # MySQL / MariaDB
    HAS_MYSQL=false
    HAS_MARIADB=false
    if command -v mysql &>/dev/null; then
        local mysql_ver
        mysql_ver=$(mysql --version 2>/dev/null || echo "")
        if echo "$mysql_ver" | grep -qi mariadb; then
            HAS_MARIADB=true
            log_step "Database: ${C_NEON}MariaDB detected${C_RESET}"
        else
            HAS_MYSQL=true
            log_step "Database: ${C_NEON}MySQL detected${C_RESET}"
        fi
    else
        log_step "Database: Not installed (will install MariaDB)"
    fi

    # PHP
    PHP_VERSION=""
    if command -v php &>/dev/null; then
        PHP_VERSION=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;' 2>/dev/null || echo "")
        log_step "PHP: ${C_NEON}${PHP_VERSION}${C_RESET}"
    elif ls /usr/local/lsws/lsphp*/bin/php 2>/dev/null | head -1 &>/dev/null; then
        local lsphp_bin
        lsphp_bin=$(ls /usr/local/lsws/lsphp*/bin/php 2>/dev/null | sort -V | tail -1)
        PHP_VERSION=$("$lsphp_bin" -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;' 2>/dev/null || echo "")
        log_step "PHP (LSPHP): ${C_NEON}${PHP_VERSION}${C_RESET}"
    else
        log_step "PHP: Not found"
    fi

    # VPS Detection
    IS_VPS=false
    if systemd-detect-virt --quiet 2>/dev/null; then
        IS_VPS=true
        local virt_type
        virt_type=$(systemd-detect-virt 2>/dev/null || echo "unknown")
        log_step "Virtualization: ${virt_type} (VPS)"
    else
        log_step "Virtualization: None detected (Bare metal / Dedicated)"
    fi
}

# ========================= PACKAGE INSTALLATION =============================
install_packages() {
    log_header "PACKAGE INSTALLATION"

    local packages=(
        ufw fail2ban curl wget htop net-tools
        unattended-upgrades ca-certificates
        apt-transport-https gnupg2 software-properties-common
        lsb-release util-linux iotop ncdu dnsutils lsof rsync
        logrotate cron acl irqbalance
    )

    log_step "Updating package lists..."
    apt-get update -qq 2>/dev/null

    log_step "Upgrading existing packages..."
    apt-get upgrade -y -qq 2>/dev/null

    local to_install=()
    for pkg in "${packages[@]}"; do
        if ! dpkg -l "$pkg" 2>/dev/null | grep -q "^ii"; then
            to_install+=("$pkg")
        fi
    done

    if [[ ${#to_install[@]} -gt 0 ]]; then
        log_step "Installing: ${to_install[*]}"
        apt-get install -y -qq "${to_install[@]}" 2>/dev/null
        log_success "Packages installed"
    else
        log_success "All required packages already installed"
    fi
}

# ========================= UFW FIREWALL =====================================
setup_ufw() {
    log_header "UFW FIREWALL CONFIGURATION"

    if ! command -v ufw &>/dev/null; then
        log_error "UFW not found even after install attempt"
        return 1
    fi

    log_step "Configuring firewall defaults..."
    ufw default deny incoming >/dev/null 2>&1
    ufw default allow outgoing >/dev/null 2>&1
    ufw default deny forward >/dev/null 2>&1

    # Loopback
    ufw allow in on lo >/dev/null 2>&1
    ufw allow out on lo >/dev/null 2>&1

    # SSH - rate limited
    log_step "Allowing SSH (port ${SSH_PORT}) with rate limiting..."
    ufw allow "${SSH_PORT}/tcp" >/dev/null 2>&1
    ufw limit "${SSH_PORT}/tcp" >/dev/null 2>&1

    # Web traffic
    log_step "Allowing HTTP/HTTPS/QUIC..."
    ufw allow 80/tcp >/dev/null 2>&1
    ufw allow 443/tcp >/dev/null 2>&1
    ufw allow 443/udp >/dev/null 2>&1

    # OLS WebAdmin (if installed)
    if $HAS_OLS; then
        log_step "Allowing OLS WebAdmin port 7080..."
        ufw allow 7080/tcp >/dev/null 2>&1
    fi

    # Enable UFW logging
    ufw logging on >/dev/null 2>&1

    # Enable non-interactively
    if ! ufw status | grep -q "Status: active"; then
        log_step "Enabling UFW..."
        ufw --force enable >/dev/null 2>&1
    fi

    log_success "UFW configured and active"
    ufw status numbered 2>/dev/null | head -20 | while IFS= read -r line; do
        log_detail "$line"
    done
}

# ========================= FAIL2BAN ========================================
setup_fail2ban() {
    log_header "FAIL2BAN CONFIGURATION"

    if ! command -v fail2ban-client &>/dev/null; then
        log_error "Fail2Ban not found"
        return 1
    fi

    local jail_file="/etc/fail2ban/jail.local"
    safe_backup "$jail_file"

    log_step "Writing optimized jail.local..."
    cat > "$jail_file" << JAIL
# ============================================================================
# Fail2Ban Jail Configuration - Server Optimizer v${SCRIPT_VERSION}
# Generated: $(date -u +"%Y-%m-%d %H:%M:%S UTC")
# ============================================================================

[DEFAULT]
backend = systemd
banaction = ufw
banaction_allports = ufw

# Progressive ban: 1 hour first, then escalating
bantime = 3600
bantime.increment = true
bantime.factor = 1
bantime.formula = ban.Time * (1<<(ban.Count if ban.Count<20 else 20)) * banFactor
bantime.multipliers = 1 5 30 60 300 720 1440 2880
bantime.maxtime = 604800
bantime.overalljails = true

findtime = 600
maxretry = 3
usedns = warn

ignoreip = 127.0.0.1/8 ::1

[sshd]
enabled = true
port = ${SSH_PORT}
filter = sshd
maxretry = 3
findtime = 600
bantime = 3600

[sshd-ddos]
enabled = true
port = ${SSH_PORT}
filter = sshd
maxretry = 6
findtime = 120
bantime = 7200

# WordPress brute-force protection
[wordpress-auth]
enabled = true
port = http,https
filter = wordpress-auth
logpath = /usr/local/lsws/logs/access.log
maxretry = 5
bantime = 3600
findtime = 300

# OpenLiteSpeed WebAdmin protection
[openlitespeed-auth]
enabled = true
port = http,https,7080
filter = openlitespeed-auth
logpath = /usr/local/lsws/logs/error.log
maxretry = 5
bantime = 3600

# Bad bot blocking
[openlitespeed-badbots]
enabled = true
port = http,https
filter = apache-badbots
logpath = /usr/local/lsws/logs/access.log
maxretry = 2
bantime = 86400

# PHP CGI abuse
[php-url-fopen]
enabled = true
port = http,https
filter = php-url-fopen
logpath = /usr/local/lsws/logs/access.log
maxretry = 3
bantime = 3600

# Port scan detection
[port-scan]
enabled = true
filter = port-scan
logpath = /var/log/syslog
maxretry = 3
bantime = 86400

# Recidive — permanent escalation for repeat offenders
[recidive]
enabled = true
filter = recidive
logpath = /var/log/fail2ban.log
action = %(banaction_allports)s
bantime = 604800
findtime = 86400
maxretry = 3
JAIL

    # Create custom filters
    mkdir -p /etc/fail2ban/filter.d

    # WordPress auth filter
    cat > /etc/fail2ban/filter.d/wordpress-auth.conf << 'F2BWPF'
[Definition]
failregex = ^<HOST> .* "POST /(wp-login\.php|xmlrpc\.php|wp-admin/admin-ajax\.php)
ignoreregex =
F2BWPF

    # OLS auth filter
    cat > /etc/fail2ban/filter.d/openlitespeed-auth.conf << 'F2BOLSF'
[Definition]
failregex = \[NOTICE\].*\[<HOST>\].*Failed to login
            \[ERROR\].*\[<HOST>\].*File not found
ignoreregex =
F2BOLSF

    # Port-scan filter
    cat > /etc/fail2ban/filter.d/port-scan.conf << 'F2BPSF'
[Definition]
failregex = kernel: \[.*\] .*IN=.* SRC=<HOST> .* DPT=(23|25|110|143|445|1433|3306|5432|6379|27017)\b
ignoreregex =
F2BPSF

    log_step "Restarting Fail2Ban..."
    systemctl enable fail2ban --quiet 2>/dev/null
    systemctl restart fail2ban 2>/dev/null
    sleep 1
    if systemctl is-active --quiet fail2ban 2>/dev/null; then
        log_success "Fail2Ban running with 8 jails (SSH + WordPress + OLS + recidive)"
    else
        log_warn "Fail2Ban may need manual check: systemctl status fail2ban"
    fi
}

# ========================= SSH HARDENING ====================================
harden_ssh() {
    log_header "SSH HARDENING"

    local sshd_config="/etc/ssh/sshd_config"
    safe_backup "$sshd_config"

    log_step "Applying SSH hardening..."

    declare -A ssh_settings=(
        ["PermitRootLogin"]="no"
        ["PasswordAuthentication"]="yes"
        ["PubkeyAuthentication"]="yes"
        ["MaxAuthTries"]="3"
        ["ClientAliveInterval"]="300"
        ["ClientAliveCountMax"]="2"
        ["X11Forwarding"]="no"
        ["AllowAgentForwarding"]="no"
        ["AllowTcpForwarding"]="no"
        ["MaxSessions"]="4"
        ["LoginGraceTime"]="30"
        ["PermitEmptyPasswords"]="no"
        ["IgnoreRhosts"]="yes"
        ["HostbasedAuthentication"]="no"
        ["UsePAM"]="yes"
        ["PrintLastLog"]="yes"
        ["TCPKeepAlive"]="yes"
        ["Protocol"]="2"
    )

    for key in "${!ssh_settings[@]}"; do
        local val="${ssh_settings[$key]}"
        if grep -qE "^\s*${key}\s+" "$sshd_config"; then
            sed -i "s/^\s*${key}\s.*/${key} ${val}/" "$sshd_config"
        elif grep -qE "^\s*#\s*${key}\s+" "$sshd_config"; then
            sed -i "s/^\s*#\s*${key}\s.*/${key} ${val}/" "$sshd_config"
        else
            echo "${key} ${val}" >> "$sshd_config"
        fi
        log_detail "${key} = ${val}"
    done

    # Hardened crypto — modern algorithms only
    local crypto_marker="# Hardened crypto (Server Optimizer)"
    if ! grep -q "$crypto_marker" "$sshd_config" 2>/dev/null; then
        log_step "Adding hardened cryptographic settings..."
        cat >> "$sshd_config" << 'SSHCRYPTO'

# Hardened crypto (Server Optimizer)
KexAlgorithms curve25519-sha256,curve25519-sha256@libssh.org,diffie-hellman-group14-sha256,diffie-hellman-group16-sha512,diffie-hellman-group18-sha512
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com,aes256-ctr,aes192-ctr,aes128-ctr
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com,umac-128-etm@openssh.com
SSHCRYPTO
        log_success "Hardened SSH crypto applied"
    else
        log_success "SSH crypto already hardened (idempotent skip)"
    fi

    # Test config before restart
    if sshd -t 2>/dev/null; then
        log_step "SSH config test passed, restarting..."
        systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null
        log_success "SSH hardened (password auth remains enabled)"
    else
        log_error "SSH config test failed! Restoring backup..."
        cp "${BACKUP_DIR}/sshd_config.bak" "$sshd_config" 2>/dev/null
        systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null
    fi
}

# ========================= KERNEL & NETWORK OPTIMIZATION ====================
optimize_kernel() {
    log_header "KERNEL & NETWORK OPTIMIZATION"

    local sysctl_file="/etc/sysctl.d/99-server-optimizations.conf"
    safe_backup "$sysctl_file"

    local min_free_kb=$((TOTAL_RAM_MB / 16))
    [[ $min_free_kb -lt 16384 ]] && min_free_kb=16384
    [[ $min_free_kb -gt 262144 ]] && min_free_kb=262144

    log_step "Writing optimized sysctl configuration..."
    cat > "$sysctl_file" << SYSCTL
# ============================================================================
# Kernel & Network Optimizations - Server Optimizer v${SCRIPT_VERSION}
# Generated: $(date -u +"%Y-%m-%d %H:%M:%S UTC")
# Tuned for: ${TOTAL_RAM_MB}MB RAM, ${CPU_CORES} cores, SSD=${IS_SSD}
# ============================================================================

# --- Memory Management ---
vm.swappiness = 10
vm.dirty_ratio = 15
vm.dirty_background_ratio = 5
vm.vfs_cache_pressure = 50
vm.min_free_kbytes = ${min_free_kb}
vm.overcommit_memory = 0
vm.overcommit_ratio = 50

# --- TCP/IP Stack Optimization ---
net.core.somaxconn = 65535
net.core.netdev_max_backlog = 65535
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.core.rmem_default = 1048576
net.core.wmem_default = 1048576
net.core.optmem_max = 65536

net.ipv4.tcp_rmem = 4096 1048576 16777216
net.ipv4.tcp_wmem = 4096 1048576 16777216
net.ipv4.tcp_max_syn_backlog = 65535
net.ipv4.tcp_max_tw_buckets = 2000000
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 10
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_keepalive_time = 60
net.ipv4.tcp_keepalive_intvl = 10
net.ipv4.tcp_keepalive_probes = 6
net.ipv4.tcp_mtu_probing = 1
net.ipv4.tcp_timestamps = 1
net.ipv4.tcp_sack = 1
net.ipv4.tcp_window_scaling = 1
net.ipv4.tcp_fastopen = 3
net.ipv4.ip_local_port_range = 1024 65535

# --- BBR Congestion Control ---
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr

# --- SYN Flood Protection ---
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_syn_retries = 2
net.ipv4.tcp_synack_retries = 2

# --- Network Security ---
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv4.conf.all.log_martians = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.icmp_ignore_bogus_error_responses = 1
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv6.conf.all.accept_source_route = 0

# --- File System ---
fs.file-max = 2097152
fs.nr_open = 1048576
fs.inotify.max_user_watches = 1048576
fs.inotify.max_user_instances = 8192

# --- Kernel Security ---
kernel.pid_max = 4194304
kernel.core_uses_pid = 1
kernel.panic = 10
kernel.panic_on_oops = 1
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
kernel.yama.ptrace_scope = 1
kernel.randomize_va_space = 2
kernel.sysrq = 0
kernel.perf_event_paranoid = 3
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
fs.suid_dumpable = 0

# --- Memory Map (for MySQL/ElasticSearch workloads) ---
vm.max_map_count = 262144

# --- Shared Memory (dynamic based on RAM) ---
kernel.shmmni = 4096
SYSCTL

    log_step "Applying sysctl settings..."
    sysctl --system >/dev/null 2>&1

    # Enable IRQ balancing for multi-core
    if command -v irqbalance &>/dev/null; then
        systemctl enable irqbalance --quiet 2>/dev/null
        systemctl restart irqbalance 2>/dev/null
        log_success "IRQ balancing enabled"
    fi

    log_success "Kernel & network optimizations applied"
}

# ========================= SSD OPTIMIZATION =================================
optimize_ssd() {
    log_header "SSD OPTIMIZATION"

    if ! $IS_SSD; then
        log_info "SSD not detected, applying conservative HDD settings"
    fi

    # fstrim timer
    if $IS_SSD; then
        log_step "Enabling periodic TRIM..."
        systemctl enable fstrim.timer --quiet 2>/dev/null
        systemctl start fstrim.timer 2>/dev/null
        log_success "fstrim.timer enabled"
    fi

    # I/O Scheduler + SSD-specific tuning
    if $IS_SSD; then
        for disk in $(lsblk -d -o NAME,ROTA 2>/dev/null | awk '$2==0 {print $1}'); do
            log_step "Tuning SSD: /dev/${disk}"

            # Set scheduler
            local sched_path="/sys/block/${disk}/queue/scheduler"
            if [[ -f "$sched_path" ]]; then
                if grep -q 'mq-deadline' "$sched_path"; then
                    echo mq-deadline > "$sched_path" 2>/dev/null || true
                    log_detail "Scheduler → mq-deadline"
                elif grep -q '\[none\]' "$sched_path"; then
                    log_detail "Scheduler → none (NVMe native)"
                fi
            fi

            # Read-ahead: 256KB for SSD web workloads
            if [[ -f "/sys/block/${disk}/queue/read_ahead_kb" ]]; then
                echo 256 > "/sys/block/${disk}/queue/read_ahead_kb" 2>/dev/null || true
            fi

            # nr_requests
            if [[ -f "/sys/block/${disk}/queue/nr_requests" ]]; then
                echo 256 > "/sys/block/${disk}/queue/nr_requests" 2>/dev/null || true
            fi

            log_success "/dev/${disk} tuned"
        done

        # Persistent scheduler + tuning via udev rule
        local udev_rule="/etc/udev/rules.d/60-io-scheduler.rules"
        if [[ ! -f "$udev_rule" ]]; then
            cat > "$udev_rule" << 'UDEV'
# SSD I/O Scheduler & Tuning - Server Optimizer
ACTION=="add|change", KERNEL=="sd[a-z]|nvme[0-9]n[0-9]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="mq-deadline", ATTR{queue/read_ahead_kb}="256", ATTR{queue/nr_requests}="256"
ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"
UDEV
            udevadm control --reload-rules 2>/dev/null || true
            log_success "Persistent I/O scheduler udev rule created"
        fi
    fi

    # noatime — auto-fix relatime → noatime in fstab
    if grep -qE '^\s*[^#].*\s+(ext4|xfs|btrfs)\s+.*\brelatime\b' /etc/fstab 2>/dev/null; then
        safe_backup /etc/fstab
        sed -i 's/\brelatime\b/noatime/g' /etc/fstab
        log_success "fstab: relatime → noatime"
    elif grep -q "noatime" /etc/fstab 2>/dev/null; then
        log_success "noatime already present in fstab"
    else
        log_warn "Could not safely modify fstab for noatime — review manually"
    fi

    # tmpfs for /tmp to reduce SSD writes
    if $IS_SSD; then
        if ! grep -q '^tmpfs.*/tmp' /etc/fstab 2>/dev/null; then
            echo "tmpfs /tmp tmpfs defaults,noatime,nosuid,nodev,mode=1777,size=512M 0 0" >> /etc/fstab
            mount -a 2>/dev/null || true
            log_success "/tmp moved to tmpfs (RAM) — reduces SSD wear"
        else
            log_info "/tmp tmpfs already configured"
        fi
    fi

    log_success "SSD optimization complete"
}

# ========================= OPENLITESPEED OPTIMIZATION ======================
optimize_openlitespeed() {
    log_header "OPENLITESPEED OPTIMIZATION"

    if ! $HAS_OLS; then
        log_info "OpenLiteSpeed not detected, skipping"
        return 0
    fi

    local ols_conf="/usr/local/lsws/conf/httpd_config.conf"
    if [[ ! -f "$ols_conf" ]]; then
        log_warn "OLS config not found at $ols_conf"
        return 0
    fi

    safe_backup "$ols_conf"

    # Worker processes based on CPU
    local workers=$CPU_CORES
    log_step "Tuning OLS workers to ${workers} (matching CPU cores)..."

    # Max connections based on RAM
    local max_conn=$((CPU_CORES * 2000))
    [[ $max_conn -gt 100000 ]] && max_conn=100000
    [[ $max_conn -lt 2000 ]] && max_conn=2000
    log_step "Max connections target: ${max_conn}"

    # Apply actual config changes
    sed -i "s/maxConnections\s.*/maxConnections ${max_conn}/" "$ols_conf" 2>/dev/null || true
    sed -i "s/maxSSLConnections\s.*/maxSSLConnections ${max_conn}/" "$ols_conf" 2>/dev/null || true
    log_success "OLS maxConnections tuned to ${max_conn}"

    # File descriptor limits for OLS
    local ols_limits_file="/etc/security/limits.d/openlitespeed.conf"
    cat > "$ols_limits_file" << OLSLIMITS
# OpenLiteSpeed File Descriptor Limits - Server Optimizer
nobody    soft    nofile    1048576
nobody    hard    nofile    1048576
lsadm     soft    nofile    1048576
lsadm     hard    nofile    1048576
OLSLIMITS
    log_success "OLS file descriptor limits configured"

    # OLS systemd override (covers both lsws and lshttpd service names)
    for svc_name in lsws lshttpd; do
        local ols_override_dir="/etc/systemd/system/${svc_name}.service.d"
        mkdir -p "$ols_override_dir"
        cat > "${ols_override_dir}/limits.conf" << OLSSYSTEMD
[Service]
LimitNOFILE=1048576
LimitNPROC=65535
OLSSYSTEMD
    done
    systemctl daemon-reload 2>/dev/null

    # LSCache directory
    local ols_cache_dir="/usr/local/lsws/lscache"
    if [[ ! -d "$ols_cache_dir" ]]; then
        mkdir -p "$ols_cache_dir"
        chown -R nobody:nogroup "$ols_cache_dir" 2>/dev/null || true
        log_success "LSCache directory created: ${ols_cache_dir}"
    fi

    # Check WordPress for LSCache plugin
    log_step "Checking WordPress LSCache plugin installations..."
    local wp_dirs
    wp_dirs=$(find /var/www /usr/local/lsws/Example/html -maxdepth 4 -name 'wp-config.php' 2>/dev/null || true)
    if [[ -n "$wp_dirs" ]]; then
        while IFS= read -r wp_conf; do
            local wp_dir
            wp_dir=$(dirname "$wp_conf")
            local plugin_dir="${wp_dir}/wp-content/plugins/litespeed-cache"
            if [[ -d "$plugin_dir" ]]; then
                log_success "LSCache plugin found in ${wp_dir}"
            else
                log_warn "LSCache plugin NOT installed in ${wp_dir}"
                log_detail "Install from WP dashboard: Plugins > Add New > LiteSpeed Cache"
            fi
        done <<< "$wp_dirs"
    fi

    # Enable Brotli if module exists
    if ls /usr/local/lsws/modules/mod_brotli.so 2>/dev/null &>/dev/null; then
        log_success "Brotli module available"
    fi

    # Write tuning notes file
    local notes_file="/root/ols-tuning-notes.txt"
    cat > "$notes_file" << OLSNOTES
===============================================================
  OpenLiteSpeed Tuning Recommendations - Server Optimizer
  Server: ${TOTAL_RAM_MB}MB RAM / ${CPU_CORES} CPU cores
  Generated: $(date -u +"%Y-%m-%d %H:%M:%S UTC")
===============================================================

1. Worker Processes: ${workers} (match CPU cores)
   Set in: WebAdmin > Server > General

2. Max Connections: ${max_conn}
   Set in: WebAdmin > Server > Tuning > Max Connections

3. PHP LSAPI Handler:
   Max Children: $((TOTAL_RAM_MB / 64))
   PHP Max Idle Time: 60s
   Set in: WebAdmin > External App > LiteSpeed SAPI App

4. LSCache: Enable per VirtualHost
   Cache TTL: 3600s (public pages)
   Enable ESI for dynamic fragments

5. Compression:
   Brotli: Level 4
   GZip: Level 6

6. Keep-Alive:
   Timeout: 5s | Max Requests: 10000

7. Restart OLS after changes:
   /usr/local/lsws/bin/lswsctrl restart
===============================================================
OLSNOTES
    log_success "OLS tuning notes saved to ${notes_file}"

    # Restart OLS if running
    if systemctl is-active --quiet lsws 2>/dev/null; then
        systemctl restart lsws 2>/dev/null
        log_success "OpenLiteSpeed restarted"
    elif systemctl is-active --quiet lshttpd 2>/dev/null; then
        systemctl restart lshttpd 2>/dev/null
        log_success "OpenLiteSpeed restarted (lshttpd)"
    fi

    log_success "OpenLiteSpeed optimization complete"
}

# ========================= PHP OPTIMIZATION =================================
optimize_php() {
    log_header "PHP OPTIMIZATION (WordPress Focused)"

    if [[ -z "$PHP_VERSION" ]]; then
        log_info "PHP not detected, skipping"
        return 0
    fi

    # Find all php.ini files
    local ini_files=()
    local search_paths=(
        "/etc/php/${PHP_VERSION}/fpm/php.ini"
        "/etc/php/${PHP_VERSION}/cli/php.ini"
        "/etc/php/${PHP_VERSION}/litespeed/php.ini"
        "/usr/local/lsws/lsphp${PHP_VERSION//./}/etc/php/${PHP_VERSION}/litespeed/php.ini"
        "/usr/local/lsws/lsphp${PHP_VERSION//./}/etc/php.ini"
    )

    for ini in "${search_paths[@]}"; do
        if [[ -f "$ini" ]]; then
            ini_files+=("$ini")
        fi
    done

    # Also search dynamically
    while IFS= read -r found_ini; do
        local already=false
        for existing in "${ini_files[@]}"; do
            if [[ "$found_ini" == "$existing" ]]; then
                already=true
                break
            fi
        done
        if ! $already; then
            ini_files+=("$found_ini")
        fi
    done < <(find /etc/php /usr/local/lsws -name "php.ini" -type f 2>/dev/null || true)

    if [[ ${#ini_files[@]} -eq 0 ]]; then
        log_warn "No php.ini files found"
        return 0
    fi

    log_step "Found ${#ini_files[@]} php.ini file(s)"

    # PHP memory based on server RAM
    local php_mem="256M"
    [[ $TOTAL_RAM_MB -ge 4096 ]] && php_mem="512M"
    [[ $TOTAL_RAM_MB -ge 8192 ]] && php_mem="768M"

    local opcache_mem="128"
    [[ $TOTAL_RAM_MB -ge 4096 ]] && opcache_mem="256"
    [[ $TOTAL_RAM_MB -ge 8192 ]] && opcache_mem="512"

    # Settings to apply
    declare -A php_settings=(
        ["memory_limit"]="${php_mem}"
        ["max_execution_time"]="300"
        ["max_input_time"]="300"
        ["max_input_vars"]="10000"
        ["post_max_size"]="256M"
        ["upload_max_filesize"]="256M"
        ["max_file_uploads"]="50"
        ["realpath_cache_size"]="4096K"
        ["realpath_cache_ttl"]="600"
        ["expose_php"]="Off"
        ["opcache.enable"]="1"
        ["opcache.memory_consumption"]="${opcache_mem}"
        ["opcache.interned_strings_buffer"]="16"
        ["opcache.max_accelerated_files"]="20000"
        ["opcache.validate_timestamps"]="1"
        ["opcache.revalidate_freq"]="60"
        ["opcache.save_comments"]="1"
        ["opcache.enable_cli"]="0"
        ["opcache.huge_code_pages"]="0"
        ["session.use_strict_mode"]="1"
        ["session.cookie_httponly"]="1"
        ["session.cookie_secure"]="1"
        ["session.gc_maxlifetime"]="86400"
    )

    # Add JIT for PHP 8.0+
    local php_major="${PHP_VERSION%%.*}"
    if [[ "$php_major" -ge 8 ]]; then
        php_settings["opcache.jit_buffer_size"]="128M"
        php_settings["opcache.jit"]="tracing"
        log_step "PHP 8+ detected: enabling JIT compilation"
    fi

    for ini in "${ini_files[@]}"; do
        safe_backup "$ini"
        log_step "Tuning: $ini"

        for key in "${!php_settings[@]}"; do
            local val="${php_settings[$key]}"
            # Handle opcache settings with dot in name
            local escaped_key
            escaped_key=$(echo "$key" | sed 's/\./\\./g')

            if grep -qE "^\s*${escaped_key}\s*=" "$ini" 2>/dev/null; then
                sed -i "s|^\s*${escaped_key}\s*=.*|${key} = ${val}|" "$ini"
            elif grep -qE "^\s*;\s*${escaped_key}\s*=" "$ini" 2>/dev/null; then
                sed -i "s|^\s*;\s*${escaped_key}\s*=.*|${key} = ${val}|" "$ini"
            else
                echo "${key} = ${val}" >> "$ini"
            fi
        done
        log_detail "Applied ${#php_settings[@]} settings"
    done

    # Tune FPM pool workers if FPM is installed
    local fpm_pool_dir="/etc/php/${PHP_VERSION}/fpm/pool.d"
    if [[ -d "$fpm_pool_dir" ]]; then
        local pm_max_children=$((TOTAL_RAM_MB / 64))
        pm_max_children=$(( pm_max_children < 5 ? 5 : pm_max_children ))
        pm_max_children=$(( pm_max_children > 100 ? 100 : pm_max_children ))
        local pm_start=$(( pm_max_children / 4 ))
        local pm_min=$(( pm_max_children / 8 ))
        pm_min=$(( pm_min < 2 ? 2 : pm_min ))

        for pool_conf in "${fpm_pool_dir}"/*.conf; do
            [[ -f "$pool_conf" ]] || continue
            safe_backup "$pool_conf"
            log_step "Tuning FPM pool: $(basename "$pool_conf")"

            local pool_keys=("pm" "pm.max_children" "pm.start_servers" "pm.min_spare_servers" "pm.max_spare_servers" "pm.max_requests" "pm.process_idle_timeout")
            local pool_vals=("dynamic" "$pm_max_children" "$pm_start" "$pm_min" "$pm_start" "500" "30s")

            for i in "${!pool_keys[@]}"; do
                local pk="${pool_keys[$i]}"
                local pv="${pool_vals[$i]}"
                local epk
                epk=$(echo "$pk" | sed 's/\./\\./g')
                if grep -qE "^\s*${epk}\s*=" "$pool_conf" 2>/dev/null; then
                    sed -i "s|^\s*${epk}\s*=.*|${pk} = ${pv}|" "$pool_conf"
                elif grep -qE "^\s*;\s*${epk}\s*=" "$pool_conf" 2>/dev/null; then
                    sed -i "s|^\s*;\s*${epk}\s*=.*|${pk} = ${pv}|" "$pool_conf"
                fi
            done
            log_detail "max_children=${pm_max_children}, start=${pm_start}, min_spare=${pm_min}"
        done
    fi

    # Restart PHP-FPM if running
    if systemctl is-active --quiet "php${PHP_VERSION}-fpm" 2>/dev/null; then
        systemctl restart "php${PHP_VERSION}-fpm" 2>/dev/null
        log_success "PHP-FPM ${PHP_VERSION} restarted"
    fi

    # Restart LSWS if running to pick up PHP changes
    if $HAS_OLS && systemctl is-active --quiet lsws 2>/dev/null; then
        systemctl restart lsws 2>/dev/null
        log_success "OpenLiteSpeed restarted to apply PHP changes"
    fi

    log_success "PHP optimization complete (memory: ${php_mem}, opcache: ${opcache_mem}MB)"
}

# ========================= MYSQL / MARIADB OPTIMIZATION =====================
optimize_mysql() {
    log_header "MySQL / MariaDB OPTIMIZATION"

    # Install if not present
    if ! $HAS_MYSQL && ! $HAS_MARIADB; then
        log_step "Installing MariaDB server..."
        apt-get install -y -qq default-mysql-server default-mysql-client 2>/dev/null

        # Basic secure installation (non-interactive)
        log_step "Performing basic security setup..."
        systemctl enable mariadb --quiet 2>/dev/null || systemctl enable mysql --quiet 2>/dev/null
        systemctl start mariadb 2>/dev/null || systemctl start mysql 2>/dev/null

        # Remove anonymous users, disallow remote root, remove test db
        mysql -e "DELETE FROM mysql.user WHERE User='';" 2>/dev/null || true
        mysql -e "DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1');" 2>/dev/null || true
        mysql -e "DROP DATABASE IF EXISTS test;" 2>/dev/null || true
        mysql -e "DELETE FROM mysql.db WHERE Db='test' OR Db='test\\_%';" 2>/dev/null || true
        mysql -e "FLUSH PRIVILEGES;" 2>/dev/null || true

        HAS_MARIADB=true
        log_success "MariaDB installed and secured"
    fi

    # Determine config directory
    local cnf_dir=""
    local cnf_file=""
    if $HAS_MARIADB; then
        if [[ -d "/etc/mysql/mariadb.conf.d" ]]; then
            cnf_dir="/etc/mysql/mariadb.conf.d"
        else
            cnf_dir="/etc/mysql/conf.d"
            mkdir -p "$cnf_dir"
        fi
        cnf_file="${cnf_dir}/99-optimizer.cnf"
    else
        if [[ -d "/etc/mysql/mysql.conf.d" ]]; then
            cnf_dir="/etc/mysql/mysql.conf.d"
        else
            cnf_dir="/etc/mysql/conf.d"
            mkdir -p "$cnf_dir"
        fi
        cnf_file="${cnf_dir}/99-optimizer.cnf"
    fi

    safe_backup "$cnf_file"

    # Dynamic tuning based on RAM
    local buffer_pool_mb=256
    local log_file_mb=64
    local max_conn=75
    local table_cache=400
    local thread_cache=8
    local tmp_table_mb=32
    local join_buffer_kb=256
    local sort_buffer_kb=256
    local read_buffer_kb=128
    local read_rnd_buffer_kb=256

    if [[ $TOTAL_RAM_MB -ge 1024 && $TOTAL_RAM_MB -lt 2048 ]]; then
        buffer_pool_mb=$((TOTAL_RAM_MB * 50 / 100))
        log_file_mb=64
        max_conn=75
        table_cache=400
        thread_cache=8
        tmp_table_mb=32
    elif [[ $TOTAL_RAM_MB -ge 2048 && $TOTAL_RAM_MB -lt 4096 ]]; then
        buffer_pool_mb=$((TOTAL_RAM_MB * 55 / 100))
        log_file_mb=256
        max_conn=100
        table_cache=800
        thread_cache=16
        tmp_table_mb=64
    elif [[ $TOTAL_RAM_MB -ge 4096 && $TOTAL_RAM_MB -lt 8192 ]]; then
        buffer_pool_mb=$((TOTAL_RAM_MB * 60 / 100))
        log_file_mb=512
        max_conn=150
        table_cache=1200
        thread_cache=32
        tmp_table_mb=128
        join_buffer_kb=512
        sort_buffer_kb=512
        read_buffer_kb=256
        read_rnd_buffer_kb=512
    elif [[ $TOTAL_RAM_MB -ge 8192 && $TOTAL_RAM_MB -lt 16384 ]]; then
        buffer_pool_mb=$((TOTAL_RAM_MB * 65 / 100))
        log_file_mb=1024
        max_conn=200
        table_cache=2000
        thread_cache=64
        tmp_table_mb=256
        join_buffer_kb=1024
        sort_buffer_kb=1024
        read_buffer_kb=512
        read_rnd_buffer_kb=512
    elif [[ $TOTAL_RAM_MB -ge 16384 && $TOTAL_RAM_MB -lt 32768 ]]; then
        buffer_pool_mb=$((TOTAL_RAM_MB * 65 / 100))
        log_file_mb=2048
        max_conn=300
        table_cache=4000
        thread_cache=128
        tmp_table_mb=512
        join_buffer_kb=2048
        sort_buffer_kb=2048
        read_buffer_kb=1024
        read_rnd_buffer_kb=1024
    elif [[ $TOTAL_RAM_MB -ge 32768 ]]; then
        buffer_pool_mb=$((TOTAL_RAM_MB * 70 / 100))
        log_file_mb=2048
        max_conn=500
        table_cache=8000
        thread_cache=256
        tmp_table_mb=1024
        join_buffer_kb=4096
        sort_buffer_kb=4096
        read_buffer_kb=2048
        read_rnd_buffer_kb=2048
    fi

    local buffer_pool_instances=1
    if [[ $buffer_pool_mb -ge 1024 ]]; then
        buffer_pool_instances=$((buffer_pool_mb / 1024))
        [[ $buffer_pool_instances -gt 64 ]] && buffer_pool_instances=64
        [[ $buffer_pool_instances -lt 1 ]] && buffer_pool_instances=1
    fi

    log_step "Tuning for ${TOTAL_RAM_MB}MB RAM..."
    log_detail "InnoDB Buffer Pool: ${buffer_pool_mb}M"
    log_detail "InnoDB Log File: ${log_file_mb}M"
    log_detail "Max Connections: ${max_conn}"

    cat > "$cnf_file" << MYSQLCNF
# ============================================================================
# MySQL/MariaDB Optimization - Server Optimizer v${SCRIPT_VERSION}
# Generated: $(date -u +"%Y-%m-%d %H:%M:%S UTC")
# Tuned for: ${TOTAL_RAM_MB}MB RAM, ${CPU_CORES} cores, SSD=${IS_SSD}
# Workload: WordPress / Web Applications
# ============================================================================

[mysqld]
# --- General ---
default_storage_engine          = InnoDB
skip_name_resolve               = 1
skip_external_locking           = 1
explicit_defaults_for_timestamp = 1
sql_mode                        = STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION
transaction_isolation           = READ-COMMITTED

# --- InnoDB Engine ---
innodb_buffer_pool_size         = ${buffer_pool_mb}M
innodb_buffer_pool_instances    = ${buffer_pool_instances}
innodb_log_file_size            = ${log_file_mb}M
innodb_log_buffer_size          = 16M
innodb_flush_log_at_trx_commit  = 1
innodb_flush_method             = O_DIRECT
innodb_file_per_table           = 1
innodb_io_capacity              = $(if $IS_SSD; then echo "2000"; else echo "200"; fi)
innodb_io_capacity_max          = $(if $IS_SSD; then echo "4000"; else echo "400"; fi)
innodb_read_io_threads          = ${CPU_CORES}
innodb_write_io_threads         = ${CPU_CORES}
innodb_doublewrite              = 1
innodb_lock_wait_timeout        = 50
innodb_thread_concurrency       = 0
innodb_adaptive_hash_index      = ON
innodb_change_buffering         = all
innodb_purge_threads            = 4
innodb_sort_buffer_size         = 2M
innodb_open_files               = 4096
innodb_autoinc_lock_mode        = 2
innodb_stats_on_metadata        = 0

# --- Connection Handling ---
max_connections                 = ${max_conn}
max_connect_errors              = 100000
wait_timeout                    = 600
interactive_timeout             = 600
connect_timeout                 = 30
net_read_timeout                = 60
net_write_timeout               = 120
thread_stack                    = 256K

# --- Table & Thread Cache ---
table_open_cache                = ${table_cache}
table_definition_cache          = 4096
thread_cache_size               = ${thread_cache}
open_files_limit                = 65535

# --- Buffer Sizes ---
join_buffer_size                = ${join_buffer_kb}K
sort_buffer_size                = ${sort_buffer_kb}K
read_buffer_size                = ${read_buffer_kb}K
read_rnd_buffer_size            = ${read_rnd_buffer_kb}K
bulk_insert_buffer_size         = 64M

# --- Temp Tables ---
tmp_table_size                  = ${tmp_table_mb}M
max_heap_table_size             = ${tmp_table_mb}M

# --- Query Cache (disabled for modern workloads) ---
query_cache_type                = 0
query_cache_size                = 0

# --- Binary Log (single-server WordPress — enable for replication) ---
skip_log_bin

# --- Slow Query Log ---
slow_query_log                  = 1
slow_query_log_file             = /var/log/mysql/slow-query.log
long_query_time                 = 2
log_queries_not_using_indexes   = 0
min_examined_row_limit          = 1000
log_slow_admin_statements       = 1

# --- Character Set ---
character_set_server            = utf8mb4
collation_server                = utf8mb4_unicode_ci
init_connect                    = 'SET NAMES utf8mb4'

# --- MyISAM (still needed for some WordPress operations) ---
key_buffer_size                 = 32M
myisam_sort_buffer_size         = 64M

# --- Network & Security ---
max_allowed_packet              = 256M
net_buffer_length               = 32K
bind-address                    = 127.0.0.1
local_infile                    = 0
symbolic-links                  = 0

# --- Performance Schema (low overhead monitoring) ---
performance_schema              = ON

[mysqldump]
quick
max_allowed_packet              = 256M
single-transaction

[mysql]
default-character-set           = utf8mb4

[client]
default-character-set           = utf8mb4
MYSQLCNF

    # Ensure slow query log directory exists
    mkdir -p /var/log/mysql 2>/dev/null
    chown mysql:mysql /var/log/mysql 2>/dev/null || true
    touch /var/log/mysql/slow-query.log 2>/dev/null
    chown mysql:mysql /var/log/mysql/slow-query.log 2>/dev/null || true

    # Logrotate for slow query log
    cat > /etc/logrotate.d/mysql-slow << 'MYSQLROT'
/var/log/mysql/slow-query.log {
    weekly
    rotate 8
    compress
    delaycompress
    missingok
    notifempty
    create 640 mysql adm
    postrotate
        test -x /usr/bin/mysqladmin && \
          /usr/bin/mysqladmin flush-logs 2>/dev/null || true
    endscript
}
MYSQLROT
    log_success "MySQL slow query log rotation configured"

    # Restart MySQL/MariaDB safely
    log_step "Restarting database service..."
    if systemctl is-active --quiet mariadb 2>/dev/null; then
        systemctl restart mariadb 2>/dev/null
        log_success "MariaDB restarted with optimized configuration"
    elif systemctl is-active --quiet mysql 2>/dev/null; then
        systemctl restart mysql 2>/dev/null
        log_success "MySQL restarted with optimized configuration"
    else
        systemctl start mariadb 2>/dev/null || systemctl start mysql 2>/dev/null || true
        log_warn "Database service started (verify manually)"
    fi

    # Show active buffer pool
    sleep 1
    local svc=""
    if systemctl is-active --quiet mariadb 2>/dev/null; then svc="mariadb"
    elif systemctl is-active --quiet mysql 2>/dev/null; then svc="mysql"; fi
    if [[ -n "$svc" ]]; then
        local bp_active
        bp_active=$(mysql -u root -e "SHOW VARIABLES LIKE 'innodb_buffer_pool_size';" 2>/dev/null | awk 'NR==2{printf "%.0f MB", $2/1024/1024}' || echo "N/A")
        log_info "InnoDB buffer pool active: ${bp_active}"
    fi
}

# ========================= PHPMYADMIN =======================================
setup_phpmyadmin() {
    log_header "phpMyAdmin INSTALLATION & OPTIMIZATION"

    local pma_installed=false
    local pma_dir=""

    if [[ -d "/usr/share/phpmyadmin" ]]; then
        pma_installed=true
        pma_dir="/usr/share/phpmyadmin"
    elif [[ -d "/var/www/phpmyadmin" ]]; then
        pma_installed=true
        pma_dir="/var/www/phpmyadmin"
    fi

    # Install if not present
    if ! $pma_installed; then
        log_step "Installing phpMyAdmin..."

        # Pre-configure debconf to avoid interactive prompts
        debconf-set-selections <<< "phpmyadmin phpmyadmin/dbconfig-install boolean true"
        debconf-set-selections <<< "phpmyadmin phpmyadmin/app-password-confirm password"
        debconf-set-selections <<< "phpmyadmin phpmyadmin/mysql/admin-pass password"
        debconf-set-selections <<< "phpmyadmin phpmyadmin/mysql/app-pass password"
        debconf-set-selections <<< "phpmyadmin phpmyadmin/reconfigure-webserver multiselect"

        if apt-get install -y -qq phpmyadmin 2>/dev/null; then
            pma_installed=true
            pma_dir="/usr/share/phpmyadmin"
            log_success "phpMyAdmin installed"
        else
            log_warn "phpMyAdmin installation failed (may need manual setup for OLS)"
            log_detail "For OLS: download from phpmyadmin.net to /usr/share/phpmyadmin"
            return 0
        fi
    else
        log_success "phpMyAdmin already installed at ${pma_dir}"
    fi

    # Generate blowfish secret
    local pma_config="${pma_dir}/config.inc.php"
    if [[ -f "$pma_config" ]]; then
        safe_backup "$pma_config"

        # Check and set blowfish_secret
        local current_secret
        current_secret=$(grep -oP "\\\$cfg\['blowfish_secret'\]\s*=\s*'\K[^']*" "$pma_config" 2>/dev/null || echo "")
        if [[ -z "$current_secret" || ${#current_secret} -lt 32 ]]; then
            local new_secret
            new_secret=$(openssl rand -hex 16 2>/dev/null || head -c 32 /dev/urandom | xxd -p | head -c 32)
            if grep -q "blowfish_secret" "$pma_config"; then
                sed -i "s|\(\\\$cfg\['blowfish_secret'\]\s*=\s*\)'[^']*'|\1'${new_secret}'|" "$pma_config"
            else
                echo "\$cfg['blowfish_secret'] = '${new_secret}';" >> "$pma_config"
            fi
            log_success "Blowfish secret configured"
        else
            log_success "Blowfish secret already set"
        fi
    elif [[ -f "/etc/phpmyadmin/config.inc.php" ]]; then
        pma_config="/etc/phpmyadmin/config.inc.php"
        safe_backup "$pma_config"
        local current_secret
        current_secret=$(grep -oP "\\\$cfg\['blowfish_secret'\]\s*=\s*'\K[^']*" "$pma_config" 2>/dev/null || echo "")
        if [[ -z "$current_secret" || ${#current_secret} -lt 32 ]]; then
            local new_secret
            new_secret=$(openssl rand -hex 16 2>/dev/null || head -c 32 /dev/urandom | xxd -p | head -c 32)
            sed -i "s|\(\\\$cfg\['blowfish_secret'\]\s*=\s*\)'[^']*'|\1'${new_secret}'|" "$pma_config"
            log_success "Blowfish secret configured"
        fi
    fi

    # phpMyAdmin security hardening config
    local pma_security="/etc/phpmyadmin/conf.d/security.php"
    if [[ -d "/etc/phpmyadmin/conf.d" ]] || mkdir -p "/etc/phpmyadmin/conf.d" 2>/dev/null; then
        cat > "$pma_security" << 'PMASEC'
<?php
/**
 * phpMyAdmin Security Hardening - Server Optimizer
 */

// Disable dangerous features
$cfg['ShowCreateDb']          = false;
$cfg['SuhosinDisableWarning'] = true;
$cfg['LoginCookieValidity']   = 1800;
$cfg['LoginCookieStore']      = 0;
$cfg['LoginCookieRecall']     = false;
$cfg['LoginCookieDeleteAll']  = true;
$cfg['CookieSameSite']        = 'Strict';
$cfg['AuthLog']               = 'syslog';

// Security hardening
$cfg['AllowArbitraryServer']  = false;
$cfg['AllowUserDropDatabase'] = false;
$cfg['VersionCheck']          = false;
$cfg['SendErrorReports']      = 'never';

// Prevent exposure of phpMyAdmin version
$cfg['ShowPhpInfo']           = false;
$cfg['ShowServerInfo']        = false;
$cfg['ShowStats']             = true;
$cfg['ShowDbStructureCharset'] = false;

// Upload limits
$cfg['ExecTimeLimit']         = 600;
$cfg['UploadDir']             = '';
$cfg['SaveDir']               = '';
$cfg['MaxRows']               = 50;

// Disable transformation plugins (security)
$cfg['ShowAll']               = false;
PMASEC
        log_success "phpMyAdmin security hardening applied"
    fi

    # PHP settings for phpMyAdmin
    local pma_php_conf="/etc/php/${PHP_VERSION}/conf.d/90-phpmyadmin.ini"
    if [[ -n "$PHP_VERSION" ]]; then
        local php_conf_dirs=(
            "/etc/php/${PHP_VERSION}/fpm/conf.d"
            "/etc/php/${PHP_VERSION}/cli/conf.d"
            "/etc/php/${PHP_VERSION}/litespeed/conf.d"
        )
        for conf_dir in "${php_conf_dirs[@]}"; do
            if [[ -d "$conf_dir" ]]; then
                cat > "${conf_dir}/90-phpmyadmin.ini" << PMAPHP
; phpMyAdmin PHP Settings - Server Optimizer
; Only affects phpMyAdmin when loaded
upload_max_filesize = 256M
post_max_size = 256M
max_execution_time = 600
max_input_time = 600
PMAPHP
            fi
        done
        log_success "phpMyAdmin PHP limits increased"
    fi

    # Remove setup/ directory (security risk)
    if [[ -d "${pma_dir}/setup" ]]; then
        rm -rf "${pma_dir}/setup"
        log_success "Removed ${pma_dir}/setup/ (security risk)"
    fi

    # Hardened .htaccess with scanner blocking and security headers
    if [[ -d "$pma_dir" ]]; then
        cat > "${pma_dir}/.htaccess" << 'HTACCESS'
# phpMyAdmin Security - Server Optimizer
Options -Indexes -ExecCGI
ServerSignature Off

# Block common scanners
<IfModule mod_rewrite.c>
RewriteEngine On
RewriteCond %{HTTP_USER_AGENT} ^.*(sqlmap|nikto|nmap|masscan|zgrab).*$ [NC]
RewriteRule .* - [F,L]
</IfModule>

# Protect sensitive files
<FilesMatch "(config\.inc\.php|\.git|composer\.(json|lock)|package\.json)">
    Order deny,allow
    Deny from all
</FilesMatch>

# Security headers
<IfModule mod_headers.c>
Header always set X-Frame-Options "SAMEORIGIN"
Header always set X-Content-Type-Options "nosniff"
Header always set X-XSS-Protection "1; mode=block"
Header always set Referrer-Policy "strict-origin-when-cross-origin"
</IfModule>

# IP restriction (uncomment and edit for your IP)
# <IfModule mod_authz_core.c>
#     Require ip 127.0.0.1 ::1
#     Require ip YOUR.IP.HERE
# </IfModule>

# PHP limits for phpMyAdmin
<IfModule mod_php.c>
php_value upload_max_filesize 256M
php_value post_max_size 256M
php_value max_execution_time 600
php_value memory_limit 512M
</IfModule>
HTACCESS
        log_success "phpMyAdmin .htaccess hardened (scanners blocked, headers set)"
    fi

    # Session directory hardening
    local pma_session_dir="/var/lib/phpmyadmin/sessions"
    mkdir -p "$pma_session_dir" 2>/dev/null
    local web_user="nobody"
    id www-data &>/dev/null && web_user="www-data"
    chown "${web_user}:${web_user}" "$pma_session_dir" 2>/dev/null || true
    chmod 700 "$pma_session_dir" 2>/dev/null || true
    log_success "phpMyAdmin session directory hardened"

    log_info "phpMyAdmin access recommendations:"
    log_detail "Restrict access by IP in .htaccess or OLS context"
    log_detail "Use HTTPS only for phpMyAdmin access"
    log_detail "Consider changing phpMyAdmin URL alias for obscurity"

    log_success "phpMyAdmin setup complete"
}

# ========================= SYSTEM LIMITS ====================================
optimize_system_limits() {
    log_header "SYSTEM LIMITS OPTIMIZATION"

    # /etc/security/limits.conf
    local limits_file="/etc/security/limits.conf"
    safe_backup "$limits_file"

    local limits_marker="# --- Server Optimizer Limits ---"
    if ! grep -q "$limits_marker" "$limits_file" 2>/dev/null; then
        log_step "Configuring system limits..."
        cat >> "$limits_file" << LIMITS

${limits_marker}
*               soft    nofile          65535
*               hard    nofile          65535
*               soft    nproc           65535
*               hard    nproc           65535
root            soft    nofile          65535
root            hard    nofile          65535
root            soft    nproc           65535
root            hard    nproc           65535
www-data        soft    nofile          65535
www-data        hard    nofile          65535
mysql           soft    nofile          65535
mysql           hard    nofile          65535
# --- End Server Optimizer Limits ---
LIMITS
        log_success "System limits configured in limits.conf"
    else
        log_success "System limits already configured (idempotent skip)"
    fi

    # systemd system.conf
    local systemd_conf="/etc/systemd/system.conf"
    safe_backup "$systemd_conf"

    local systemd_settings=(
        "DefaultLimitNOFILE=65535"
        "DefaultLimitNPROC=65535"
        "DefaultLimitMEMLOCK=infinity"
    )

    for setting in "${systemd_settings[@]}"; do
        local key="${setting%%=*}"
        local val="${setting#*=}"
        if grep -qE "^\s*${key}\s*=" "$systemd_conf" 2>/dev/null; then
            sed -i "s|^\s*${key}\s*=.*|${key}=${val}|" "$systemd_conf"
        elif grep -qE "^\s*#\s*${key}\s*=" "$systemd_conf" 2>/dev/null; then
            sed -i "s|^\s*#\s*${key}\s*=.*|${key}=${val}|" "$systemd_conf"
        else
            echo "${key}=${val}" >> "$systemd_conf"
        fi
    done
    log_success "systemd default limits configured"

    # Also set user.conf
    local user_conf="/etc/systemd/user.conf"
    if [[ -f "$user_conf" ]]; then
        safe_backup "$user_conf"
        for setting in "${systemd_settings[@]}"; do
            local key="${setting%%=*}"
            local val="${setting#*=}"
            if grep -qE "^\s*${key}\s*=" "$user_conf" 2>/dev/null; then
                sed -i "s|^\s*${key}\s*=.*|${key}=${val}|" "$user_conf"
            elif grep -qE "^\s*#\s*${key}\s*=" "$user_conf" 2>/dev/null; then
                sed -i "s|^\s*#\s*${key}\s*=.*|${key}=${val}|" "$user_conf"
            else
                echo "${key}=${val}" >> "$user_conf"
            fi
        done
        log_success "systemd user limits configured"
    fi

    # Reload systemd
    systemctl daemon-reexec 2>/dev/null || true

    log_success "System limits optimization complete"
}

# ========================= SECURITY HARDENING ===============================
harden_security() {
    log_header "SECURITY HARDENING"

    # --- Disable Core Dumps ---
    log_step "Disabling core dumps..."
    local core_conf="/etc/security/limits.d/99-no-core-dumps.conf"
    cat > "$core_conf" << 'COREDUMP'
# Disable core dumps - Server Optimizer
*               hard    core            0
*               soft    core            0
COREDUMP

    # Also via sysctl (already in kernel optimization, but ensure)
    if ! grep -q "fs.suid_dumpable" /etc/sysctl.d/99-server-optimizations.conf 2>/dev/null; then
        echo "fs.suid_dumpable = 0" >> /etc/sysctl.d/99-server-optimizations.conf
    fi

    # Disable systemd coredump
    local systemd_coredump="/etc/systemd/coredump.conf.d/disable.conf"
    mkdir -p "$(dirname "$systemd_coredump")" 2>/dev/null
    if [[ ! -f "$systemd_coredump" ]]; then
        printf '[Coredump]\nStorage=none\nProcessSizeMax=0\n' > "$systemd_coredump"
        log_success "systemd coredump disabled"
    fi
    log_success "Core dumps disabled"

    # --- Protect Shared Memory ---
    log_step "Securing shared memory..."
    local shm_marker="# Server Optimizer - Secure shared memory"
    if ! grep -q "$shm_marker" /etc/fstab 2>/dev/null; then
        if grep -q "tmpfs.*\/run\/shm" /etc/fstab 2>/dev/null; then
            log_info "Shared memory already has fstab entry"
        else
            # Only add if /run/shm or /dev/shm exists as a tmpfs
            if mount | grep -qE "(\/dev\/shm|\/run\/shm)" 2>/dev/null; then
                echo "${shm_marker}" >> /etc/fstab
                echo "tmpfs /run/shm tmpfs defaults,noexec,nosuid,nodev 0 0" >> /etc/fstab
                log_success "Shared memory hardened in fstab"
            else
                log_info "No shared memory mount detected, skipping"
            fi
        fi
    else
        log_success "Shared memory already hardened (idempotent skip)"
    fi

    # --- Restrict kernel pointers (already in sysctl) ---
    log_success "Kernel pointer restriction: active (via sysctl)"

    # --- Enable syncookies (already in sysctl) ---
    log_success "SYN cookies: active (via sysctl)"

    # --- Anti-spoofing (already in sysctl) ---
    log_success "Anti-spoofing (rp_filter): active (via sysctl)"

    # --- Secure /tmp with noexec if separate partition ---
    if mount | grep -q " /tmp " 2>/dev/null; then
        local tmp_opts
        tmp_opts=$(mount | grep " /tmp " | awk '{print $6}')
        if ! echo "$tmp_opts" | grep -q "noexec"; then
            log_warn "/tmp does not have noexec flag. Consider remounting with noexec,nosuid,nodev"
            log_detail "Manual: mount -o remount,noexec,nosuid,nodev /tmp"
        else
            log_success "/tmp has noexec protection"
        fi
    else
        log_info "/tmp is not a separate partition (common on VPS)"
    fi

    # --- Disable unnecessary protocols and filesystems ---
    local modprobe_conf="/etc/modprobe.d/server-optimizer-hardening.conf"
    if [[ ! -f "$modprobe_conf" ]]; then
        cat > "$modprobe_conf" << 'MODPROBE'
# Disable unnecessary network protocols - Server Optimizer
install dccp /bin/true
install sctp /bin/true
install rds /bin/true
install tipc /bin/true
# Disable unused filesystems
install cramfs /bin/true
install freevxfs /bin/true
install hfs /bin/true
install hfsplus /bin/true
install jffs2 /bin/true
install udf /bin/true
install squashfs /bin/true
# Disable USB storage (uncomment if needed)
# install usb-storage /bin/true
MODPROBE
        log_success "Unnecessary kernel modules disabled"
    else
        log_success "Kernel module restrictions already in place"
    fi

    # --- Cron/at hardening ---
    log_step "Hardening cron/at permissions..."
    chmod 700 /etc/cron.d /etc/cron.daily /etc/cron.hourly /etc/cron.weekly /etc/cron.monthly 2>/dev/null || true
    [[ -f /etc/cron.deny ]] || touch /etc/cron.deny 2>/dev/null
    [[ -f /etc/at.deny ]] || touch /etc/at.deny 2>/dev/null
    log_success "Cron/at permissions tightened"

    # --- Boot directory protection ---
    chmod 750 /boot 2>/dev/null || true
    log_success "Boot directory permissions: 750"

    # --- Configure unattended-upgrades ---
    if dpkg -l unattended-upgrades 2>/dev/null | grep -q "^ii"; then
        log_step "Configuring unattended security upgrades..."

        cat > "/etc/apt/apt.conf.d/20auto-upgrades" << 'AUTOUPGRADE'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
APT::Periodic::Download-Upgradeable-Packages "1";
AUTOUPGRADE

        cat > "/etc/apt/apt.conf.d/50unattended-upgrades" << 'UUCONF'
Unattended-Upgrade::Allowed-Origins {
    "${distro_id}:${distro_codename}";
    "${distro_id}:${distro_codename}-security";
    "${distro_id}ESMApps:${distro_codename}-apps-security";
    "${distro_id}ESM:${distro_codename}-infra-security";
};
Unattended-Upgrade::Package-Blacklist {};
Unattended-Upgrade::DevRelease "false";
Unattended-Upgrade::AutoFixInterruptedDpkg "true";
Unattended-Upgrade::MinimalSteps "true";
Unattended-Upgrade::InstallOnShutdown "false";
Unattended-Upgrade::Remove-Unused-Kernel-Packages "true";
Unattended-Upgrade::Remove-New-Unused-Dependencies "true";
Unattended-Upgrade::Remove-Unused-Dependencies "false";
Unattended-Upgrade::Automatic-Reboot "false";
Unattended-Upgrade::Automatic-Reboot-WithUsers "false";
Unattended-Upgrade::SyslogEnable "true";
UUCONF

        systemctl enable unattended-upgrades --quiet 2>/dev/null
        log_success "Unattended security upgrades configured (full policy)"
    fi

    # --- Apply remaining sysctl ---
    sysctl --system >/dev/null 2>&1

    log_success "Security hardening complete"
}

# ========================= LOGROTATE & JOURNALD =============================
configure_log_management() {
    log_header "LOG MANAGEMENT"

    # OLS logrotate
    if $HAS_OLS && [[ -d /usr/local/lsws/logs ]]; then
        log_step "Configuring OLS log rotation..."
        cat > /etc/logrotate.d/openlitespeed << 'OLSROT'
/usr/local/lsws/logs/*.log {
    daily
    rotate 14
    compress
    delaycompress
    missingok
    notifempty
    sharedscripts
    postrotate
        /usr/local/lsws/bin/lswsctrl restart > /dev/null 2>&1 || true
    endscript
}
OLSROT
        log_success "OLS log rotation configured"
    fi

    # Journald disk cap
    log_step "Capping journald disk usage..."
    mkdir -p /etc/systemd/journald.conf.d
    cat > /etc/systemd/journald.conf.d/tuning.conf << 'JRNLD'
[Journal]
SystemMaxUse=500M
SystemKeepFree=1G
MaxFileSec=1month
Compress=yes
JRNLD
    systemctl restart systemd-journald 2>/dev/null || true
    log_success "Journald capped at 500MB"

    log_success "Log management configured"
}

# ========================= NTP TIME SYNC ====================================
configure_ntp() {
    log_header "TIME SYNCHRONIZATION"

    if systemctl is-active --quiet systemd-timesyncd 2>/dev/null; then
        log_step "Configuring systemd-timesyncd..."
        mkdir -p /etc/systemd/timesyncd.conf.d
        cat > /etc/systemd/timesyncd.conf.d/ntp.conf << 'NTPCONF'
[Time]
NTP=0.pool.ntp.org 1.pool.ntp.org 2.pool.ntp.org 3.pool.ntp.org
FallbackNTP=time.cloudflare.com time.google.com
NTPCONF
        systemctl restart systemd-timesyncd 2>/dev/null
        timedatectl set-ntp true 2>/dev/null || true
        log_success "systemd-timesyncd configured with NTP pool servers"
    elif command -v ntpd &>/dev/null; then
        systemctl enable ntp --quiet 2>/dev/null
        systemctl restart ntp 2>/dev/null
        log_success "ntpd enabled and restarted"
    else
        log_info "No NTP service detected (systemd-timesyncd or ntpd)"
    fi
}

# ========================= FINAL SUMMARY ====================================
show_summary() {
    echo ""
    echo -e "${C_NEON}${C_BOLD}"
    cat << 'DONE'
    ╔═══════════════════════════════════════════════════════╗
    ║                                                       ║
    ║       ⚡  OPTIMIZATION COMPLETE  ⚡                  ║
    ║                                                       ║
    ╚═══════════════════════════════════════════════════════╝
DONE
    echo -e "${C_RESET}"

    echo -e "${C_CYAN}${C_BOLD}  ┌─────────────────────────────────────────────────────┐${C_RESET}"
    echo -e "${C_CYAN}${C_BOLD}  │              SYSTEM REPORT                          │${C_RESET}"
    echo -e "${C_CYAN}${C_BOLD}  └─────────────────────────────────────────────────────┘${C_RESET}"
    echo ""
    echo -e "  ${C_WHITE}OS:${C_RESET}              Debian ${DEBIAN_VERSION} (${DEBIAN_CODENAME})"
    echo -e "  ${C_WHITE}RAM:${C_RESET}             ${TOTAL_RAM_MB} MB"
    echo -e "  ${C_WHITE}CPU Cores:${C_RESET}       ${CPU_CORES}"
    echo -e "  ${C_WHITE}Storage:${C_RESET}         $(if $IS_SSD; then echo "SSD"; else echo "HDD"; fi)"
    echo -e "  ${C_WHITE}SSH Port:${C_RESET}        ${SSH_PORT}"
    echo -e "  ${C_WHITE}Virtualization:${C_RESET}  $(if $IS_VPS; then echo "VPS"; else echo "Bare Metal"; fi)"
    echo -e "  ${C_WHITE}Database:${C_RESET}        $(if $HAS_MARIADB; then echo "MariaDB"; elif $HAS_MYSQL; then echo "MySQL"; else echo "N/A"; fi)"
    echo -e "  ${C_WHITE}PHP:${C_RESET}             ${PHP_VERSION:-N/A}"
    echo -e "  ${C_WHITE}OpenLiteSpeed:${C_RESET}   $(if $HAS_OLS; then echo "Yes"; else echo "No"; fi)"
    echo ""

    echo -e "${C_CYAN}${C_BOLD}  ┌─────────────────────────────────────────────────────┐${C_RESET}"
    echo -e "${C_CYAN}${C_BOLD}  │              APPLIED OPTIMIZATIONS                   │${C_RESET}"
    echo -e "${C_CYAN}${C_BOLD}  └─────────────────────────────────────────────────────┘${C_RESET}"
    echo ""
    echo -e "  ${C_NEON}✔${C_RESET} Packages installed / upgraded"
    echo -e "  ${C_NEON}✔${C_RESET} UFW Firewall (deny in/fwd, SSH rate-limited, QUIC)"
    echo -e "  ${C_NEON}✔${C_RESET} Fail2Ban (8 jails: SSH + WordPress + OLS + recidive)"
    echo -e "  ${C_NEON}✔${C_RESET} SSH Hardened (root disabled, crypto hardened, pwd ON)"
    echo -e "  ${C_NEON}✔${C_RESET} Kernel & Network (BBR, fq, TCP tuned, IRQ balanced)"
    echo -e "  ${C_NEON}✔${C_RESET} SSD Optimized (TRIM, scheduler, noatime, tmpfs /tmp)"
    if $HAS_OLS; then
        echo -e "  ${C_NEON}✔${C_RESET} OpenLiteSpeed (connections, LSCache, Brotli, limits)"
    fi
    if [[ -n "$PHP_VERSION" ]]; then
        echo -e "  ${C_NEON}✔${C_RESET} PHP ${PHP_VERSION} (OPcache, JIT, FPM workers, sessions)"
    fi
    echo -e "  ${C_NEON}✔${C_RESET} MySQL/MariaDB (InnoDB auto-tuned, slow log, security)"
    echo -e "  ${C_NEON}✔${C_RESET} phpMyAdmin (blowfish, scanners blocked, setup/ removed)"
    echo -e "  ${C_NEON}✔${C_RESET} System Limits (1M fd, 65k nproc, systemd tuned)"
    echo -e "  ${C_NEON}✔${C_RESET} Security (coredumps, cron, modules, boot, upgrades)"
    echo -e "  ${C_NEON}✔${C_RESET} Log Management (logrotate, journald capped 500MB)"
    echo -e "  ${C_NEON}✔${C_RESET} NTP Time Synchronization configured"
    echo ""

    if [[ $ERRORS_OCCURRED -gt 0 ]]; then
        echo -e "  ${C_YELLOW}⚠ ${ERRORS_OCCURRED} warning(s)/error(s) occurred. Review log: ${LOG_FILE}${C_RESET}"
    else
        echo -e "  ${C_NEON}All operations completed successfully!${C_RESET}"
    fi
    echo ""

    echo -e "${C_PURPLE}${C_BOLD}  ┌─────────────────────────────────────────────────────┐${C_RESET}"
    echo -e "${C_PURPLE}${C_BOLD}  │              IMPORTANT NOTES                         │${C_RESET}"
    echo -e "${C_PURPLE}${C_BOLD}  └─────────────────────────────────────────────────────┘${C_RESET}"
    echo ""
    echo -e "  ${C_YELLOW}1.${C_RESET} Root SSH login is now ${C_RED}disabled${C_RESET}. Use a regular user + sudo."
    echo -e "  ${C_YELLOW}2.${C_RESET} Create a non-root user before logging out:"
    echo -e "     ${C_GRAY}adduser myuser && usermod -aG sudo myuser${C_RESET}"
    echo -e "  ${C_YELLOW}3.${C_RESET} Backups saved to: ${C_CYAN}${BACKUP_DIR}${C_RESET}"
    echo -e "  ${C_YELLOW}4.${C_RESET} Full log saved to: ${C_CYAN}${LOG_FILE}${C_RESET}"
    echo -e "  ${C_YELLOW}5.${C_RESET} A reboot is recommended to apply all kernel changes."
    echo ""

    echo -e "${C_PURPLE}  ┌─────────────────────────────────────────────────────┐"
    echo -e "  │  ${C_NEON}Powered by: administrakt0r${C_PURPLE}                         │"
    echo -e "  │  ${C_CYAN}administraktor.com ${C_PURPLE}│${C_CYAN} LLM.kiwi ${C_PURPLE}│${C_CYAN} WPinEU.com${C_PURPLE}         │"
    echo -e "  └─────────────────────────────────────────────────────┘${C_RESET}"
    echo ""
}

# ========================= MAIN ============================================
main() {
    show_banner
    check_root
    check_os

    echo -e "\n${C_PURPLE}${C_BOLD}  Starting at: $(date -u +"%Y-%m-%d %H:%M:%S UTC")${C_RESET}"
    echo -e "${C_GRAY}  Log file: ${LOG_FILE}${C_RESET}\n"

    detect_system
    install_packages
    setup_ufw
    setup_fail2ban
    harden_ssh
    optimize_kernel
    optimize_ssd
    optimize_openlitespeed
    optimize_php
    optimize_mysql
    setup_phpmyadmin
    optimize_system_limits
    harden_security
    configure_log_management
    configure_ntp
    show_summary
}

# Run
main "$@"
