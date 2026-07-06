#!/bin/bash
# Dashboard Setup Script for Grafana
# Run as root: sudo /usr/local/bin/dashboard_setup.sh

# Wait for Grafana to start
sleep 10

# Install Grafana CLI
grafana-cli plugins install grafana-clock-panel
grafana-cli plugins install grafana-simple-json-datasource
grafana-cli plugins install agenty-flowcharting-panel
grafana-cli plugins install grafana-worldmap-panel

# Restart Grafana
systemctl restart grafana-server
sleep 5

# Get Grafana API key (replace with your own or use default admin/admin)
GRAFANA_URL="http://localhost:3000"
GRAFANA_USER="admin"
GRAFANA_PASS="admin"

# Create API key (manually log in and create one, or use default credentials)
API_KEY=$(curl -s -X POST -H "Content-Type: application/json" \
  -d '{"name":"security_dashboard", "role": "Admin"}' \
  "$GRAFANA_URL/api/auth/keys" \
  -u "$GRAFANA_USER:$GRAFANA_PASS" | jq -r '.key')

# Import Prometheus as a data source
curl -s -X POST -H "Content-Type: application/json" \
  -H "Authorization: Bearer $API_KEY" \
  -d '{
    "name": "Prometheus",
    "type": "prometheus",
    "url": "http://localhost:9090",
    "access": "proxy",
    "basicAuth": false
  }' \
  "$GRAFANA_URL/api/datasources" > /dev/null

# Import Node Exporter dashboard
curl -s -X POST -H "Content-Type: application/json" \
  -H "Authorization: Bearer $API_KEY" \
  -d '{
    "dashboard": {
      "title": "Node Exporter Full",
      "url": "https://grafana.com/grafana/dashboards/1860"
    },
    "folderId": 0,
    "overwrite": true
  }' \
  "$GRAFANA_URL/api/dashboards/import" > /dev/null

# Create a custom security dashboard
SECURITY_DASHBOARD='{
  "dashboard": {
    "title": "Security Monitoring",
    "panels": [
      {
        "title": "System Load",
        "type": "graph",
        "targets": [
          {
            "expr": "node_load1",
            "legendFormat": "Load 1m"
          },
          {
            "expr": "node_load5",
            "legendFormat": "Load 5m"
          },
          {
            "expr": "node_load15",
            "legendFormat": "Load 15m"
          }
        ]
      },
      {
        "title": "CPU Usage",
        "type": "graph",
        "targets": [
          {
            "expr": "100 - (avg by(instance) (rate(node_cpu_seconds_total{mode=\"idle\"}[1m])) * 100)",
            "legendFormat": "CPU Usage"
          }
        ]
      },
      {
        "title": "Memory Usage",
        "type": "graph",
        "targets": [
          {
            "expr": "node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes",
            "legendFormat": "Used Memory"
          }
        ]
      },
      {
        "title": "Disk Usage",
        "type": "graph",
        "targets": [
          {
            "expr": "node_filesystem_avail_bytes{mountpoint=\"/\"}",
            "legendFormat": "Available"
          },
          {
            "expr": "node_filesystem_size_bytes{mountpoint=\"/\"} - node_filesystem_avail_bytes{mountpoint=\"/\"}",
            "legendFormat": "Used"
          }
        ]
      },
      {
        "title": "Network Traffic",
        "type": "graph",
        "targets": [
          {
            "expr": "rate(node_network_receive_bytes_total[1m])",
            "legendFormat": "Receive"
          },
          {
            "expr": "rate(node_network_transmit_bytes_total[1m])",
            "legendFormat": "Transmit"
          }
        ]
      },
      {
        "title": "Fail2Ban Bans",
        "type": "graph",
        "targets": [
          {
            "expr": "node_exporter_fail2ban_bans_total",
            "legendFormat": "Total Bans"
          }
        ]
      },
      {
        "title": "ClamAV Scans",
        "type": "graph",
        "targets": [
          {
            "expr": "node_exporter_clamav_scans_total",
            "legendFormat": "Scans"
          }
        ]
      },
      {
        "title": "Falco Alerts",
        "type": "graph",
        "targets": [
          {
            "expr": "node_exporter_falco_alerts_total",
            "legendFormat": "Alerts"
          }
        ]
      }
    ],
    "templating": {
      "list": [
        {
          "name": "instance",
          "query": "label_values(node_uname_info, instance)"
        }
      ]
    }
  },
  "folderId": 0,
  "overwrite": true
}'

curl -s -X POST -H "Content-Type: application/json" \
  -H "Authorization: Bearer $API_KEY" \
  -d "$SECURITY_DASHBOARD" \
  "$GRAFANA_URL/api/dashboards/import" > /dev/null

# Create a custom Prometheus rule for security alerts
cat > /etc/prometheus/security_rules.yml <<EOF
groups:
- name: security_alerts
  rules:
  - alert: HighCPUUsage
    expr: 100 - (avg by(instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100) > 90
    for: 5m
    labels:
      severity: critical
    annotations:
      summary: "High CPU usage on {{ \$labels.instance }}"
      description: "CPU usage is {{ \$value }}%"

  - alert: HighMemoryUsage
    expr: (node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes) / node_memory_MemTotal_bytes * 100 > 90
    for: 5m
    labels:
      severity: critical
    annotations:
      summary: "High memory usage on {{ \$labels.instance }}"
      description: "Memory usage is {{ \$value }}%"

  - alert: DiskSpaceLow
    expr: node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"} * 100 < 10
    for: 5m
    labels:
      severity: warning
    annotations:
      summary: "Low disk space on {{ \$labels.instance }}"
      description: "Disk space is {{ \$value }}% available"

  - alert: Fail2BanBans
    expr: increase(node_exporter_fail2ban_bans_total[5m]) > 0
    labels:
      severity: warning
    annotations:
      summary: "Fail2Ban banned IPs on {{ \$labels.instance }}"
      description: "{{ \$value }} new bans in the last 5 minutes"

  - alert: ClamAVDetectedVirus
    expr: increase(node_exporter_clamav_viruses_total[5m]) > 0
    labels:
      severity: critical
    annotations:
      summary: "ClamAV detected viruses on {{ \$labels.instance }}"
      description: "{{ \$value }} viruses detected in the last 5 minutes"
EOF

# Restart Prometheus
systemctl restart prometheus

echo "[*] Dashboard setup complete!"
echo "[*] Access Grafana at: http://$(hostname -I | awk '{print $1}'):3000"
echo "[*] Default credentials: admin/admin"
