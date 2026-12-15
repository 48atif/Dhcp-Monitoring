#!/bin/bash
LOG_DIR="/home/atif/Projects/dhcp-monitoring/logs"
LOG_FILE="$LOG_DIR/dhcp_monitor.log"

mkdir -p "$LOG_DIR"

exec > >(tee -a "$LOG_FILE") 2>&1

# DHCP Server Monitoring System

echo "======================================"
echo "       DHCP SERVER MONITOR"
echo "======================================"

echo ""
echo "[1] DHCP Service Status"

if systemctl is-active --quiet kea-dhcp4; then
    echo "STATUS: RUNNING"
else
    echo "ALERT: DHCP SERVICE IS STOPPED!"
    echo "ACTION: Attempting automatic recovery..."

    if systemctl restart kea-dhcp4; then
        sleep 3

        if systemctl is-active --quiet kea-dhcp4; then
            echo "RECOVERY: SUCCESS"
            echo "STATUS: DHCP SERVICE RUNNING AGAIN"
        else
            echo "RECOVERY: FAILED"
            echo "ERROR: DHCP service could not start."
        fi
    else
        echo "RECOVERY: FAILED"
        echo "ERROR: Restart command failed."
    fi
fi

echo ""
echo "[2] DHCP Client IP Address"

CLIENT_IP=$(ip netns exec dhcp-client1 ip -4 -o addr show eth0 2>/dev/null | awk '{print $4}')

if [ -n "$CLIENT_IP" ]; then
    echo "Client IP: $CLIENT_IP"
else
    echo "No DHCP IP assigned"
fi

echo ""
echo "[3] Active DHCP Lease Count"

LEASE_FILE="/var/lib/kea/kea-leases4.csv"

if [ -f "$LEASE_FILE" ]; then
    LEASE_COUNT=$(awk -F, 'NR > 1 && $10 == 0 && $1 != "" {print $1 "," $2}' "$LEASE_FILE" | sort -u | wc -l)
    echo "Lease Count: $LEASE_COUNT"
else
    echo "Lease database not found"
fi

echo ""
echo "[4] Disk Usage"

df -h / | awk 'NR==2 {print "Disk Usage: " $5}'

echo ""
echo "[5] CPU Usage"

CPU_IDLE=$(mpstat 1 1 | awk '/Average:/ && $2 == "all" {print $NF}')
CPU_USAGE=$(awk -v idle="$CPU_IDLE" 'BEGIN {printf "%.2f", 100-idle}')

echo "CPU Usage: $CPU_USAGE%"

echo ""
echo "[6] RAM Usage"

free -h | awk '/Mem:/ {
    printf "RAM Used: %s / %s\n", $3, $2
}'

echo ""
echo "[7] Disk Usage"

df -h / | awk 'NR==2 {
    print "Disk Used: " $3 " / " $2
}'

echo ""
echo "======================================"
echo "       MONITORING COMPLETED"
echo "======================================"
