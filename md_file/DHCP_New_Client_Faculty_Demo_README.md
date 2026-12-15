# DHCP Project — Live Faculty Demo Guide
## Create a New DHCP Client and Monitor It (Fedora Linux)

This guide explains how to create a second DHCP client in the existing DHCP lab, obtain an IP address from the Kea DHCP server, test connectivity, and demonstrate monitoring.

> Run these commands on the Fedora host where the DHCP project is configured. Use `sudo` where shown. Do not change your Wi-Fi interface, Docker network, or host network settings.

## 1. Lab details

| Component | Configuration |
|---|---|
| DHCP server software | Kea DHCPv4 |
| Linux bridge | `dhcp-br0` |
| Server IP | `192.168.10.1/24` |
| DHCP subnet | `192.168.10.0/24` |
| Dynamic pool | `192.168.10.100–192.168.10.200` |
| Existing client | `dhcp-client1` |
| New demo client | `dhcp-client2` |
| New client MAC | `5e:43:5e:24:22:fc` |
| Existing reserved client IP | `192.168.10.50` |

The new client uses a different MAC address, so it should receive a dynamic address from the configured pool. The exact address depends on the leases currently in use.

## 2. Check the existing DHCP server

```bash
sudo systemctl is-active kea-dhcp4
sudo ip -br addr show dhcp-br0
sudo ip netns list
```

Kea should report `active`, the bridge should show `192.168.10.1/24`, and `dhcp-client1` should be listed.

## 3. Create the new client namespace

```bash
sudo ip netns add dhcp-client2
```

A network namespace provides an isolated network environment for the new client.

## 4. Create a virtual Ethernet cable

```bash
sudo ip link add veth-server2 type veth peer name veth-client2
sudo ip link set veth-server2 master dhcp-br0
sudo ip link set veth-server2 up
sudo ip link set veth-client2 netns dhcp-client2
```

## 5. Configure the new client interface

```bash
sudo ip -n dhcp-client2 link set veth-client2 name eth0
sudo ip -n dhcp-client2 link set eth0 address 5e:43:5e:24:22:fc
sudo ip -n dhcp-client2 link set lo up
sudo ip -n dhcp-client2 link set eth0 up
```

## 6. Request an IP address from Kea

```bash
sudo ip netns exec dhcp-client2 dhclient -v eth0
```

Look for `DHCPDISCOVER`, `DHCPOFFER`, `DHCPREQUEST`, and `DHCPACK`, followed by a `bound to ...` message.

Check the assigned address:

```bash
sudo ip netns exec dhcp-client2 ip -4 addr show eth0
```

The client should receive an available address from `192.168.10.100–192.168.10.200`. Do not assume it will always receive `.100`.

## 7. Test connectivity to the DHCP server

```bash
sudo ip netns exec dhcp-client2 ping -c 4 192.168.10.1
```

Successful communication should show replies and ideally `0% packet loss`.

## 8. Show both clients

```bash
for client in dhcp-client1 dhcp-client2; do
    echo "===== $client ====="
    sudo ip netns exec "$client" ip -4 -o addr show eth0
done
```

**Monitoring-script limitation:** The current `scripts/dhcp_monitor.sh` reports the IP address of `dhcp-client1` only. It does not automatically display `dhcp-client2`. Use the command above to demonstrate both client IPs, and use the monitoring script for the other system metrics.

## 9. Run the project monitoring script

```bash
sudo ~/Projects/dhcp-monitoring/scripts/dhcp_monitor.sh
```

The current script checks Kea service status and attempts a restart if stopped, reports the IP of `dhcp-client1`, counts lease records using the current script's logic, and displays CPU, RAM, and disk usage. It appends output to `logs/dhcp_monitor.log`.

Show the lease database:

```bash
sudo cat /var/lib/kea/kea-leases4.csv
```

Show the monitoring log:

```bash
tail -n 30 ~/Projects/dhcp-monitoring/logs/dhcp_monitor.log
```

## 10. Demonstrate DHCP traffic (optional)

In Terminal 1:

```bash
sudo tcpdump -ni dhcp-br0 'udp port 67 or udp port 68'
```

In Terminal 2, renew the new client's DHCP lease:

```bash
sudo ip netns exec dhcp-client2 dhclient -v -r eth0
sudo ip netns exec dhcp-client2 dhclient -v eth0
```

Terminal 1 should show DHCP request/reply traffic. Stop `tcpdump` with `Ctrl+C`.

## 11. Cleanup after the demonstration

Remove only the temporary second client:

```bash
sudo ip netns del dhcp-client2
```

Verify that the original lab remains:

```bash
sudo ip netns list
sudo ip -br addr show dhcp-br0
sudo systemctl is-active kea-dhcp4
```

Deleting `dhcp-client2` removes its namespace and its virtual interfaces. It should not remove `dhcp-client1`, the bridge, or the Kea server.

## 12. Suggested faculty explanation

> First, I verify that the Kea DHCP server and the lab bridge are running. Then I create a new Linux network namespace named `dhcp-client2`. I create a virtual Ethernet pair and connect one end to the `dhcp-br0` bridge, while moving the other end into the new namespace. After configuring the client interface and its MAC address, I run the DHCP client. Kea receives the request and assigns an available IP address from the configured pool. I verify the assigned address and ping the server. Finally, I run our monitoring script, inspect the lease database, and optionally capture DHCP request/reply packets with tcpdump.

## 13. Troubleshooting

### `dhcp-client2` already exists

Check:

```bash
sudo ip netns list
```

If it is a leftover temporary demo client and you want to recreate it, remove it first:

```bash
sudo ip netns del dhcp-client2
```

Then repeat the creation steps.

### The virtual interface name already exists

Check:

```bash
ip link show veth-server2
ip netns list
```

If cleaning up a failed partial setup, inspect the interfaces first. Delete only the temporary demo interface if it exists:

```bash
sudo ip link del veth-server2
```

Then repeat the virtual Ethernet setup. Do not delete `dhcp-br0` or the original client's interfaces.

### The client does not receive an IP address

```bash
sudo systemctl is-active kea-dhcp4
sudo ip -br addr show dhcp-br0
sudo ip netns exec dhcp-client2 ip link show eth0
sudo journalctl -u kea-dhcp4 -n 30 --no-pager
```

Confirm that the client interface is up, connected to the bridge through the veth pair, and that Kea is active.

### The monitoring script says no IP for `dhcp-client2`

This is expected with the current script: it reports `dhcp-client1` only. Display the second client's address with:

```bash
sudo ip netns exec dhcp-client2 ip -4 -o addr show eth0
```

---

**Demo reminder:** Practice the commands before the faculty demonstration. The dynamic IP may vary depending on available leases. Never promise a specific dynamic address unless you have verified it.
