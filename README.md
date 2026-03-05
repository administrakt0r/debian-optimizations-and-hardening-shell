<p align="center">
  <img src="https://img.shields.io/badge/Debian-11%20|%2012%20|%2013-A81D33?style=for-the-badge&logo=debian&logoColor=white" alt="Debian 11 12 13" />
  <img src="https://img.shields.io/badge/Shell-Bash-4EAA25?style=for-the-badge&logo=gnubash&logoColor=white" alt="Bash" />
  <img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="MIT License" />
  <img src="https://img.shields.io/badge/OpenLiteSpeed-Ready-green?style=for-the-badge" alt="OpenLiteSpeed" />
  <img src="https://img.shields.io/badge/WordPress-Optimized-21759B?style=for-the-badge&logo=wordpress&logoColor=white" alt="WordPress Optimized" />
</p>

<h1 align="center">⚡ Debian Server Optimizer & Hardening Script</h1>

<p align="center">
  <strong>A production-ready, fully automated Bash script that optimizes and hardens Debian servers for OpenLiteSpeed + PHP + WordPress + MySQL/MariaDB workloads.</strong>
</p>

<p align="center">
  Non-interactive · Idempotent · Safe for production · Colorful hacker-style output
</p>

---

## 🚀 What It Does

One command. **17 modules.** Your Debian server goes from stock to battle-hardened and performance-tuned in minutes.

```bash
sudo bash setup.sh
```

This script automatically detects your system (RAM, CPU, SSD/HDD, Debian version, installed services) and applies **dynamic, hardware-aware optimizations** — no manual configuration needed.

---

## 📦 Modules Overview

| # | Module | Description |
|---|--------|-------------|
| 1 | **System Update & Packages** | Updates system, installs essential tools (`htop`, `iotop`, `ncdu`, `dnsutils`, `irqbalance`, etc.) |
| 2 | **UFW Firewall** | Deny incoming/forward, allow SSH (rate-limited), HTTP, HTTPS, QUIC, OLS WebAdmin, loopback |
| 3 | **Fail2Ban** | 8 jails: SSH, SSH-DDoS, WordPress, OLS WebAdmin, bad bots, PHP-CGI, port scan, recidive |
| 4 | **SSH Hardening** | Root login disabled, hardened crypto (ChaCha20, AES-GCM, Curve25519), modern MACs & KEX |
| 5 | **Kernel & Network** | BBR congestion control, `fq` qdisc, TCP fast open, SYN flood protection, IRQ balancing |
| 6 | **SSD Optimization** | TRIM timer, `mq-deadline`/`bfq` scheduler, `noatime`, `read_ahead_kb`, tmpfs `/tmp` |
| 7 | **OpenLiteSpeed** | Connection tuning, LSCache dir, WordPress plugin detection, Brotli check, systemd limits |
| 8 | **PHP Tuning** | OPcache, JIT (PHP 8+), FPM pool workers, session security, `expose_php=Off` |
| 9 | **MySQL/MariaDB** | Dynamic InnoDB buffer pool, `bind-address`, slow query log + logrotate, `skip_log_bin` |
| 10 | **phpMyAdmin** | Blowfish secret, scanner bot blocking, security headers, `setup/` removal, session hardening |
| 11 | **System Limits** | 1M file descriptors, 65k processes, systemd `DefaultLimitNOFILE` + `DefaultLimitNPROC` |
| 12 | **Security Hardening** | Core dump disable, cron/boot permissions, kernel modules blacklist, shared memory protection |
| 13 | **Unattended Upgrades** | Full policy: security-only, auto-clean, no auto-reboot, syslog enabled |
| 14 | **Log Management** | OLS logrotate, journald capped at 500MB, MySQL slow query log rotation |
| 15 | **NTP Time Sync** | `systemd-timesyncd` or `ntpd` with pool.ntp.org + Cloudflare/Google fallback |

---

## 🖥️ Supported Systems

- **Debian 11** (Bullseye)
- **Debian 12** (Bookworm)
- **Debian 13** (Trixie)
- VPS and Dedicated / Bare Metal servers
- SSD and HDD (auto-detected)

### Stack Support

- **OpenLiteSpeed** (auto-detected)
- **LSPHP / PHP-FPM** (auto-detected, all versions)
- **MySQL / MariaDB** (auto-detected, installs if missing)
- **phpMyAdmin** (auto-detected, installs if missing)
- **WordPress** (LSCache plugin detection)

---

## 📋 Requirements

- **Root access** (`sudo bash setup.sh`)
- **Debian 11, 12, or 13** (the script validates this)
- Internet connection (for package installation)

---

## ⚡ Quick Start

```bash
# Download
wget https://raw.githubusercontent.com/administrakt0r/debian-optimizations-and-hardening-shell/main/setup.sh

# Make executable
chmod +x setup.sh

# Run as root
sudo bash setup.sh
```

Or clone the repository:

```bash
git clone https://github.com/administrakt0r/debian-optimizations-and-hardening-shell.git
cd debian-optimizations-and-hardening-shell
sudo bash setup.sh
```

---

## 🔒 Security Features

### Firewall (UFW)
- Default deny incoming & forwarding
- SSH rate-limiting prevents brute force
- HTTP/HTTPS/QUIC allowed
- OLS WebAdmin port (7080) if detected
- UFW logging enabled

### Fail2Ban — 8 Active Jails
- **SSH** — 3 attempts → progressive ban (1h → 1 week)
- **SSH DDoS** — rapid connection flood detection
- **WordPress** — `wp-login.php` / `xmlrpc.php` brute force
- **OLS WebAdmin** — failed login protection
- **Bad Bots** — automated scanner blocking
- **PHP-CGI** — URL fopen abuse detection
- **Port Scan** — common attack port detection
- **Recidive** — repeat offenders get 7-day ban

### SSH Hardening
- Root login **disabled**
- Password authentication **kept enabled** (as requested)
- Modern crypto only: `curve25519-sha256`, `chacha20-poly1305`, `aes256-gcm`
- `MaxAuthTries 3`, `LoginGraceTime 30s`
- X11, TCP, Agent forwarding disabled

### Kernel Security
- `kernel.kptr_restrict = 2` — hide kernel pointers
- `kernel.dmesg_restrict = 1` — restrict dmesg
- `kernel.randomize_va_space = 2` — full ASLR
- `kernel.sysrq = 0` — disable magic SysRq
- `fs.suid_dumpable = 0` — no SUID core dumps
- Anti-spoofing (`rp_filter`), SYN cookies, martian logging

### Additional Hardening
- Core dumps disabled (limits.conf + systemd coredump)
- Shared memory: `noexec,nosuid,nodev`
- Boot directory: `chmod 750`
- Cron/at permissions tightened
- Blacklisted modules: `dccp`, `sctp`, `rds`, `tipc`, `cramfs`, `squashfs`, `hfs`, `udf`
- Automatic security updates (unattended-upgrades)

---

## ⚙️ Performance Tuning

### Network (BBR + TCP)
- **TCP BBR** congestion control with `fq` qdisc
- TCP Fast Open enabled (client + server)
- Optimized buffer sizes (`rmem`, `wmem`, `somaxconn`)
- SYN backlog increased to 8192
- `tcp_tw_reuse`, `tcp_slow_start_after_idle=0`

### SSD/Disk
- Periodic TRIM via `fstrim.timer`
- `mq-deadline` scheduler for SSD, `bfq` for HDD
- `read_ahead_kb=256`, `nr_requests=256`
- `noatime` auto-applied in fstab
- `/tmp` on tmpfs (reduces SSD wear)
- Persistent tuning via udev rules

### MySQL/MariaDB (Dynamic)
| RAM | Buffer Pool | Max Conn | Log File |
|-----|------------|----------|----------|
| < 2GB | 50% RAM | 75 | 64M |
| 2–4GB | 55% RAM | 100 | 256M |
| 4–8GB | 60% RAM | 150 | 512M |
| 8–16GB | 65% RAM | 200 | 1G |
| 16–32GB | 65% RAM | 300 | 2G |
| 32GB+ | 70% RAM | 500 | 4G |

- `bind-address = 127.0.0.1` (security)
- `local_infile = 0` (prevent file injection)
- Slow query log + logrotate
- `transaction_isolation = READ-COMMITTED` (WordPress-optimal)
- `skip_log_bin` for single-server setups

### PHP (WordPress-Optimized)
- OPcache: dynamic memory (128–512MB based on RAM)
- **JIT compilation** enabled for PHP 8+
- FPM pool workers auto-scaled to RAM
- Session security: `cookie_httponly`, `cookie_secure`, `use_strict_mode`
- `expose_php = Off`
- `max_input_vars = 10000`, `upload_max_filesize = 256M`

### OpenLiteSpeed
- Max connections auto-scaled to CPU cores
- File descriptor limits: 1,048,576
- LSCache directory created
- WordPress LSCache plugin detection
- Tuning notes written to `/root/ols-tuning-notes.txt`

---

## 📁 Files & Backups

| Path | Description |
|------|-------------|
| `/var/log/server-optimizer.log` | Full execution log |
| `/root/.server-optimizer-backups/<timestamp>/` | All original configs before modification |
| `/root/ols-tuning-notes.txt` | OLS WebAdmin tuning recommendations |
| `/etc/sysctl.d/99-server-optimizations.conf` | Kernel parameters |
| `/etc/fail2ban/jail.local` | Fail2Ban jail configuration |
| `/etc/fail2ban/filter.d/wordpress-auth.conf` | WordPress brute-force filter |
| `/etc/fail2ban/filter.d/openlitespeed-auth.conf` | OLS auth filter |
| `/etc/fail2ban/filter.d/port-scan.conf` | Port scan detection filter |

---

## 🔄 Idempotent & Safe

This script is designed to be **run multiple times safely**:

- ✅ Checks for existing configurations before writing
- ✅ Creates timestamped backups before every modification
- ✅ Uses markers to prevent duplicate entries
- ✅ Tests SSH config before restarting (`sshd -t`)
- ✅ Validates Debian version before proceeding
- ✅ Non-interactive — no prompts, no user input required

---

## ⚠️ Important Notes

1. **Root SSH login is disabled** after running. Create a non-root user first:
   ```bash
   adduser myuser && usermod -aG sudo myuser
   ```
2. **Password authentication remains enabled** — you can still log in with passwords.
3. **A reboot is recommended** after running to apply all kernel and fstab changes.
4. Review the log at `/var/log/server-optimizer.log` for any warnings.
5. OLS WebAdmin changes require manual action via the web panel (port 7080).

---

## 🛠️ Customization

The script uses modular functions — you can comment out any module in the `main()` function:

```bash
main() {
    show_banner
    check_root
    check_os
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
```

---

## 🏷️ Keywords

`debian server hardening` · `debian optimization script` · `debian 12 bookworm security` · `debian 13 trixie hardening` · `openlitespeed optimization` · `wordpress server tuning` · `mysql mariadb performance tuning` · `php opcache jit` · `fail2ban wordpress` · `ufw firewall debian` · `ssh hardening script` · `linux server security` · `vps optimization` · `dedicated server hardening` · `bbr congestion control` · `ssd optimization linux` · `innodb buffer pool tuning` · `bash automation script` · `server security automation` · `debian production server`

---

## 🌐 Related Projects

<table>
  <tr>
    <td align="center">
      <a href="https://LLM.kiwi">
        <strong>🥝 LLM.kiwi</strong>
      </a>
      <br />
      AI-powered tools and LLM resources.<br />
      Explore large language model applications, comparisons, and tutorials.
    </td>
    <td align="center">
      <a href="https://WPinEU.com">
        <strong>🇪🇺 WPinEU.com</strong>
      </a>
      <br />
      European WordPress hosting & optimization.<br />
      GDPR-compliant WordPress hosting with OpenLiteSpeed & LSCache.
    </td>
    <td align="center">
      <a href="https://administraktor.com">
        <strong>🔧 administraktor.com</strong>
      </a>
      <br />
      Server administration, DevOps, and Linux tutorials.<br />
      Guides for Debian, OpenLiteSpeed, WordPress, and security hardening.
    </td>
  </tr>
</table>

---

## 📄 License

This project is open source and available under the [MIT License](LICENSE).

---

## 🤝 Contributing

Contributions are welcome! Please:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/improvement`)
3. Commit your changes (`git commit -am 'Add new feature'`)
4. Push to the branch (`git push origin feature/improvement`)
5. Open a Pull Request

---

## ⭐ Support

If this script helped you, please **star the repository** and share it!

- 🐛 **Found a bug?** [Open an issue](../../issues)
- 💡 **Have a suggestion?** [Start a discussion](../../discussions)
- 🔗 **Share it** with fellow sysadmins

---

<p align="center">
  <strong>Made with ⚡ by <a href="https://administraktor.com">administrakt0r</a></strong>
  <br />
  <a href="https://LLM.kiwi">LLM.kiwi</a> · <a href="https://WPinEU.com">WPinEU.com</a> · <a href="https://administraktor.com">administraktor.com</a>
</p>
