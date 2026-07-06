#!/bin/bash
# Automated Security Scan Script
# Run as root: sudo /usr/local/bin/security_scan.sh

LOG_DIR="/var/log/security_scans"
mkdir -p "$LOG_DIR"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
LOG_FILE="$LOG_DIR/security_scan_$TIMESTAMP.log"

# Redirect all output to log file
exec > >(tee -a "$LOG_FILE") 2>&1

echo "=== Security Scan Started at $(date) ==="

# Update all tools
echo "[*] Updating tools..."
apt update -y >> "$LOG_FILE" 2>&1
freshclam >> "$LOG_FILE" 2>&1
maldet -u >> "$LOG_FILE" 2>&1
rkhunter --update >> "$LOG_FILE" 2>&1

# Run AIDE
echo "[*] Running AIDE..."
aide --check >> "$LOG_FILE" 2>&1

# Run RKHunter
echo "[*] Running RKHunter..."
rkhunter --cronjob --check --sk >> "$LOG_FILE" 2>&1

# Run ClamAV
echo "[*] Running ClamAV..."
clamscan -r --log="$LOG_DIR/clamav_$TIMESTAMP.log" /home >> "$LOG_FILE" 2>&1

# Run Maldet
echo "[*] Running Maldet..."
maldet -a /home >> "$LOG_FILE" 2>&1

# Run chkrootkit
echo "[*] Running chkrootkit..."
chkrootkit -q >> "$LOG_FILE" 2>&1

# Check Fail2Ban
echo "[*] Checking Fail2Ban..."
fail2ban-client status >> "$LOG_FILE" 2>&1

# Check Auditd
echo "[*] Checking Auditd logs..."
ausearch -m USER_LOGIN -ts today >> "$LOG_FILE" 2>&1
ausearch -k kernel_modules -ts today >> "$LOG_FILE" 2>&1

# Check Zeek
echo "[*] Checking Zeek logs..."
tail -n 20 /var/log/zeek/*.log >> "$LOG_FILE" 2>&1

# Check Falco
echo "[*] Checking Falco logs..."
tail -n 20 /var/log/falco/*.log >> "$LOG_FILE" 2>&1

# Clean up old logs
find "$LOG_DIR" -name "*.log" -mtime +7 -delete

echo "=== Security Scan Completed at $(date) ==="
echo "Log saved to: $LOG_FILE"
