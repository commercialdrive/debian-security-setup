#!/bin/bash
# Security Setup Script for Debian 12
# Run as root: sudo bash setup.sh

# Exit on error
set -e

# Create directories
mkdir -p ~/security_setup/{configs,scripts,dashboard}
mkdir -p /var/log/{aide,clamav,maldetect,rkhunter,fail2ban,zeek}
mkdir -p /var/quarantine/{clean,suspicious}

# Install dependencies
echo "[*] Installing dependencies..."
apt update
apt install -y curl wget git cron ufw unattended-upgrades \
    aide rkhunter clamav clamav-daemon clamav-freshclam \
    maldetect fail2ban zeek auditd prometheus-node-exporter \
    grafana prometheus

# Enable UFW
echo "[*] Configuring firewall..."
ufw default deny incoming
ufw default allow outgoing
ufw allow from 192.168.0.0/24 comment "Local network"
ufw --force enable

# Enable automatic updates
echo "[*] Enabling automatic security updates..."
apt install -y unattended-upgrades
dpkg-reconfigure -plow unattended-upgrades

# --- AIDE ---
echo "[*] Configuring AIDE..."
cp ~/security_setup/configs/aide.conf /etc/aide/aide.conf
aideinit
cp /var/lib/aide/aide.db.new /var/lib/aide/aide.db
systemctl enable --now aide

# --- RKHunter ---
echo "[*] Configuring RKHunter..."
cp ~/security_setup/configs/rkhunter.conf /etc/rkhunter.conf
rkhunter --update
rkhunter --propupd
systemctl enable --now rkhunter

# --- ClamAV ---
echo "[*] Configuring ClamAV..."
cp ~/security_setup/configs/clamav.conf /etc/clamav/freshclam.conf
cp ~/security_setup/configs/clamav.conf /etc/clamav/clamd.conf
freshclam
systemctl enable --now clamav-freshclam
systemctl enable --now clamav-daemon

# --- Maldet ---
echo "[*] Configuring Maldet..."
wget http://www.rfxn.com/downloads/maldetect-current.tar.gz -O /tmp/maldetect.tar.gz
tar -xzf /tmp/maldetect.tar.gz -C /tmp
cd /tmp/maldetect-*
./install.sh
cp ~/security_setup/configs/maldet.conf /usr/local/maldetect/conf.maldet
maldet -u
systemctl enable --now maldet

# --- Falco ---
echo "[*] Configuring Falco..."
curl -s https://falco.org/repo/falcosecurity-3672BA09.asc | apt-key add -
echo "deb https://download.falco.org/repo/falcosecurity/deb stable main" | tee -a /etc/apt/sources.list.d/falco.list
apt update
apt install -y falco
cp ~/security_setup/configs/falco_rules.yaml /etc/falco/falco_rules.yaml
systemctl enable --now falco

# --- Auditd ---
echo "[*] Configuring Auditd..."
cp ~/security_setup/configs/auditd.rules /etc/audit/rules.d/audit.rules
systemctl enable --now auditd

# --- Fail2Ban ---
echo "[*] Configuring Fail2Ban..."
cp ~/security_setup/configs/fail2ban_jail.local /etc/fail2ban/jail.local
systemctl enable --now fail2ban

# --- Zeek ---
echo "[*] Configuring Zeek..."
cp ~/security_setup/configs/zeek.local /etc/zeek/local.zeek
systemctl enable --now zeek

# --- Node Exporter (for Prometheus) ---
echo "[*] Configuring Node Exporter..."
cp ~/security_setup/dashboard/node_exporter.service /etc/systemd/system/node_exporter.service
systemctl daemon-reload
systemctl enable --now node_exporter

# --- Prometheus ---
echo "[*] Configuring Prometheus..."
cp ~/security_setup/dashboard/prometheus.yml /etc/prometheus/prometheus.yml
systemctl enable --now prometheus
systemctl restart prometheus

# --- Grafana ---
echo "[*] Configuring Grafana..."
cp ~/security_setup/dashboard/grafana.ini /etc/grafana/grafana.ini
systemctl enable --now grafana-server
systemctl restart grafana-server

# --- Security Scan Script ---
echo "[*] Installing security scan script..."
cp ~/security_setup/scripts/security_scan.sh /usr/local/bin/security_scan.sh
chmod +x /usr/local/bin/security_scan.sh

# --- Dashboard Setup Script ---
echo "[*] Installing dashboard setup script..."
cp ~/security_setup/scripts/dashboard_setup.sh /usr/local/bin/dashboard_setup.sh
chmod +x /usr/local/bin/dashboard_setup.sh

# --- Cron Jobs ---
echo "[*] Setting up cron jobs..."
(crontab -l 2>/dev/null; echo "
# Daily AIDE check
0 3 * * * /usr/bin/aide --check | mail -s \"AIDE Report\" your@email.com

# Daily RKHunter update and scan
0 4 * * * /usr/bin/rkhunter --cronjob --update --quiet

# Weekly ClamAV scan
0 6 * * 0 /usr/bin/clamscan -r --quiet --log=/var/log/clamav/scan-\$(date +\%Y\%m\%d).log /home

# Weekly Maldet scan
0 7 * * 0 /usr/local/maldetect/maldet -a /home

# Weekly chkrootkit scan
0 5 * * 0 /usr/sbin/chkrootkit -q

# Weekly full security scan
0 3 * * 0 /usr/local/bin/security_scan.sh

# Daily log cleanup
0 2 * * * find /var/log/{aide,clamav,maldetect,rkhunter} -name \"*.log\" -mtime +7 -delete
") | crontab -

echo "[*] Setup complete!"
echo "[*] Access Grafana dashboard at: http://$(hostname -I | awk '{print $1}'):3000"
echo "[*] Default Grafana credentials: admin/admin (change on first login)"
echo "[*] Run '/usr/local/bin/dashboard_setup.sh' to configure Grafana dashboards."
