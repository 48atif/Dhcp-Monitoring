#!/bin/bash

# DHCP Network Traffic Monitoring

set -e

PROJECT_DIR="/home/atif/Projects/dhcp-monitoring"
LOG_DIR="$PROJECT_DIR/logs"

TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
CAPTURE_FILE="$LOG_DIR/dhcp-traffic-$TIMESTAMP.pcap"

mkdir -p "$LOG_DIR"

echo "Starting DHCP Traffic Monitoring..."
echo "Interface: dhcp-br0"
echo "Capture file: $CAPTURE_FILE"
echo "Capturing DHCP packets for 30 seconds..."

timeout 30 tcpdump -i dhcp-br0 -nn -w "$CAPTURE_FILE" \
'udp port 67 or udp port 68' || true

echo ""
echo "Traffic capture completed!"
echo "Saved file: $CAPTURE_FILE"

ls -lh "$CAPTURE_FILE"
