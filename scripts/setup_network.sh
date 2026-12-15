#!/bin/bash

# DHCP Lab Network Setup

set -e

echo "Starting DHCP Lab Network Setup..."

# Create client namespace if missing
if ! ip netns list | grep -Eq "^dhcp-client1([[:space:]]|$)"; then
    ip netns add dhcp-client1
fi

# Create bridge if missing
if ! ip link show dhcp-br0 >/dev/null 2>&1; then
    ip link add dhcp-br0 type bridge
fi

# Assign server IP
ip addr replace 192.168.10.1/24 dev dhcp-br0
ip link set dhcp-br0 up

# Create virtual cable if missing
if ! ip link show veth-server >/dev/null 2>&1; then
    ip link add veth-server type veth peer name veth-client
    ip link set veth-server master dhcp-br0
    ip link set veth-server up
    ip link set veth-client netns dhcp-client1
fi

# Configure client interface

if ip netns exec dhcp-client1 ip link show veth-client >/dev/null 2>&1; then
    ip -n dhcp-client1 link set veth-client name eth0
fi

ip -n dhcp-client1 link set eth0 address 5e:43:5e:24:22:fb

ip -n dhcp-client1 link set lo up
ip -n dhcp-client1 link set eth0 up

echo "DHCP Lab Network Setup Completed!"
echo "Server IP: 192.168.10.1"
echo "Client interface: eth0"
