#!/bin/bash

# DHCP Configuration Recovery Script

set -e

BACKUP_DIR="/home/atif/Projects/dhcp-monitoring/backups"
CONFIG_FILE="/etc/kea/kea-dhcp4.conf"

echo "Starting DHCP Configuration Recovery..."

# Find latest backup
LATEST_BACKUP=$(ls -t "$BACKUP_DIR"/kea-dhcp4-*.conf 2>/dev/null | head -n 1)

if [ -z "$LATEST_BACKUP" ]; then
    echo "ERROR: No backup file found!"
    exit 1
fi

echo "Latest backup: $LATEST_BACKUP"

# Validate backup configuration
echo "Validating backup configuration..."

if ! kea-dhcp4 -t "$LATEST_BACKUP"; then
    echo "ERROR: Backup configuration is invalid!"
    exit 1
fi

# Save current configuration before restoring
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
cp "$CONFIG_FILE" "$BACKUP_DIR/kea-before-restore-$TIMESTAMP.conf"

# Restore backup
cp "$LATEST_BACKUP" "$CONFIG_FILE"

echo "Configuration restored successfully!"

# Restart DHCP service
systemctl restart kea-dhcp4

sleep 3

if systemctl is-active --quiet kea-dhcp4; then
    echo "RECOVERY SUCCESS: DHCP service is running!"
else
    echo "RECOVERY FAILED: DHCP service is not running!"
    exit 1
fi
