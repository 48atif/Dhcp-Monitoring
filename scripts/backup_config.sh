#!/bin/bash

# DHCP Configuration Backup Script

set -e

PROJECT_DIR="/home/atif/Projects/dhcp-monitoring"
BACKUP_DIR="$PROJECT_DIR/backups"
CONFIG_FILE="/etc/kea/kea-dhcp4.conf"

TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
BACKUP_FILE="$BACKUP_DIR/kea-dhcp4-$TIMESTAMP.conf"

mkdir -p "$BACKUP_DIR"

echo "Starting DHCP Configuration Backup..."

if [ ! -f "$CONFIG_FILE" ]; then
    echo "ERROR: DHCP configuration file not found!"
    exit 1
fi

cp "$CONFIG_FILE" "$BACKUP_FILE"

echo "Backup completed successfully!"
echo "Backup location: $BACKUP_FILE"

echo "Checking backup file..."
ls -lh "$BACKUP_FILE"
