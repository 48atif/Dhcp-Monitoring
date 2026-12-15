# DHCP Monitoring Project — Bash Scripts Line-by-Line Explanation

এই গাইডটি তোমার দেওয়া `scripts` ফোল্ডারের আসল code অনুসারে তৈরি। এখানে পাঁচটি মূল script-এর line-by-line ব্যাখ্যা, Bash syntax, script-গুলোর সম্পর্ক এবং viva প্রস্তুতি দেওয়া হয়েছে।

## Project overview

| Component | কাজ |
|---|---|
| `dhcp-br0` | Server-side Linux bridge |
| `192.168.10.1/24` | DHCP lab server IP |
| `dhcp-client1` | আলাদা network namespace-এ test client |
| `eth0` | Client namespace-এর interface |
| `kea-dhcp4` | DHCP server service |
| `5e:43:5e:24:22:fb` | Client-এর fixed MAC |
| `192.168.10.50` | MAC reservation-এর IP |
| `192.168.10.100–192.168.10.200` | Dynamic DHCP pool |

Project flow: `setup_network.sh` lab network বানায় → Kea DHCP client-কে IP দেয় → `dhcp_monitor.sh` status ও system resource monitor করে → backup/restore script configuration নিরাপদ রাখে → `traffic_monitor.sh` DHCP packet capture করে।

---

# 1. `setup_network.sh` — Lab network setup

**কাজ:** Namespace, bridge ও virtual Ethernet cable তৈরি করে server ও test client-কে isolated network-এ যুক্ত করা।

```bash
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
```

## প্রতিটি line-এর ব্যাখ্যা

| Line | ব্যাখ্যা |
|---:|---|
| 1 | `#!/bin/bash` হলো shebang। এটি operating system-কে বলে script-টি Bash দিয়ে চালাতে হবে। |
| 3 | `#` দিয়ে comment লেখা হয়। Bash comment execute করে না। |
| 5 | `set -e` দিলে কোনো unhandled command ব্যর্থ হলে script সাধারণত সেখানেই বন্ধ হয়। |
| 7 | `echo` terminal-এ শুরু হওয়ার message দেখায়। |
| 10 | `if` condition শুরু। `!` command-এর result উল্টে দেয়। Namespace না পাওয়া গেলে condition true হবে। |
| 10 | `ip netns list` existing network namespace দেখায়। Pipe `|` আগের command-এর output পরের command-এ পাঠায়। |
| 10 | `grep -Eq` namespace name খোঁজে। `-E` extended pattern, `-q` quiet mode। Pattern-এ whitespace/end check আছে, কারণ namespace list-এ নামের পরে `(id: 0)`-এর মতো তথ্য থাকতে পারে। |
| 11 | Namespace না থাকলে `ip netns add dhcp-client1` সেটি তৈরি করে। |
| 12 | `fi` দিয়ে `if` block শেষ হয়। |
| 15 | `ip link show dhcp-br0` bridge আছে কি না পরীক্ষা করে। `!` মানে না থাকলে পরের block চলবে। |
| 15 | `>/dev/null` standard output ফেলে দেয়; `2>&1` error output-ও একই জায়গায় পাঠায়। |
| 16 | `ip link add dhcp-br0 type bridge` Linux bridge তৈরি করে। |
| 17 | `fi` bridge তৈরির condition শেষ করে। |
| 20 | `ip addr replace ... dev dhcp-br0` bridge-এ `192.168.10.1/24` IP বসায়। `/24` হলো `255.255.255.0` subnet mask। `replace` আগে থেকে address থাকলে replace করে। |
| 21 | `ip link set dhcp-br0 up` bridge interface চালু করে। |
| 24 | `veth-server` আছে কি না পরীক্ষা করে; না থাকলে virtual cable তৈরি হবে। |
| 25 | `ip link add ... type veth peer name ...` দুই প্রান্তের veth pair বানায়। `veth-server` ও `veth-client` virtual cable-এর দুই মাথা। |
| 26 | `ip link set veth-server master dhcp-br0` server-side veth-কে bridge-এর member/port করে। |
| 27 | Server-side veth interface চালু করে। |
| 28 | Client-side veth-কে `dhcp-client1` namespace-এর ভেতরে সরায়। |
| 29 | `fi` veth তৈরির condition শেষ করে। |
| 33 | Namespace-এর ভেতরে `veth-client` আছে কি না পরীক্ষা করে। `ip netns exec` নির্দিষ্ট namespace-এ command চালায়। |
| 34 | `ip -n dhcp-client1 link set ... name eth0` client interface-এর নাম `veth-client` থেকে `eth0` করে। |
| 35 | Interface rename-এর `if` block শেষ করে। |
| 37 | Client-এর MAC address নির্দিষ্ট করে। Kea reservation-এ একই MAC থাকায় client reserved IP `192.168.10.50` পেতে পারে। |
| 39 | Namespace-এর loopback interface `lo` চালু করে। |
| 40 | Client-এর `eth0` interface চালু করে। |
| 42–44 | Setup সম্পন্ন হওয়ার message, server IP ও client interface দেখায়। |

**মূল ধারণা:** Network namespace হলো আলাদা Linux network environment; bridge হলো Layer-2 সংযোগ; veth pair হলো virtual cable-এর দুই প্রান্ত। Fixed MAC address DHCP reservation-এর সঙ্গে client-কে match করায়।

**সীমাবদ্ধতা:** Script-এ কিছু existence check আছে, কিন্তু সব partial-failure অবস্থা সামলানোর পূর্ণ ব্যবস্থা নেই। যেমন veth pair-এর এক প্রান্ত আগে থেকেই থাকলে পুনরায় setup-এ অতিরিক্ত recovery logic লাগতে পারে।

---

# 2. `dhcp_monitor.sh` — DHCP ও system monitoring

**কাজ:** Kea service, client IP, lease count, disk, CPU ও RAM monitor করে। Output terminal-এ দেখায় এবং log file-এ append করে। DHCP service বন্ধ থাকলে restart করার চেষ্টা করে।

```bash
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
```

## প্রতিটি line-এর ব্যাখ্যা

| Line | ব্যাখ্যা |
|---:|---|
| 1 | Bash interpreter নির্ধারণ করে। |
| 2 | Log directory-এর path `LOG_DIR` variable-এ রাখে। |
| 3 | Log file-এর path তৈরি করে; `$LOG_DIR` variable expand হয়। |
| 5 | `mkdir -p` directory না থাকলে তৈরি করে; থাকলেও error দেয় না। |
| 7 | `exec` পরের output redirect করে। `>(...)` process substitution; `tee -a` output screen-এ দেখায় এবং log file-এর শেষে যোগ করে। `2>&1` error output-ও একই পথে পাঠায়। |
| 9 | Comment। |
| 11–13 | Report-এর title ও separator দেখায়। |
| 15–16 | Blank line এবং প্রথম section-এর heading দেখায়। |
| 18 | `systemctl is-active --quiet kea-dhcp4` Kea service active কি না পরীক্ষা করে। `--quiet` text না দেখিয়ে exit status দেয়। |
| 19 | Service active হলে running message দেখায়। |
| 20 | `else` মানে service active না হলে বিকল্প block চলবে। |
| 21–22 | Alert এবং automatic recovery চেষ্টা করার message দেখায়। |
| 24 | `systemctl restart kea-dhcp4` service restart করে; সফল হলে `then` block চলে। |
| 25 | `sleep 3` তিন সেকেন্ড অপেক্ষা করে। |
| 27 | Restart-এর পর service active হয়েছে কি না আবার পরীক্ষা করে। |
| 28–29 | Service active হলে recovery success দেখায়। |
| 30–33 | Restart command সফল হলেও service active না হলে failure message দেখায়। |
| 34 | ভেতরের `if` block শেষ করে। |
| 35–37 | Restart command ব্যর্থ হলে restart failure দেখায়। |
| 38 | বাইরের service-status `if` block শেষ করে। |
| 40–41 | Client IP section-এর heading দেখায়। |
| 43 | `$(...)` command substitution; command-এর output `CLIENT_IP` variable-এ রাখে। `ip netns exec` client namespace-এ command চালায়। `ip -4` শুধু IPv4, `-o` one-line output, `addr show eth0` interface address দেখায়। `2>/dev/null` error লুকায়। Pipe-এর `awk '{print $4}'` চতুর্থ field নেয়। |
| 45 | `[ -n "$CLIENT_IP" ]` পরীক্ষা করে variable-এর string খালি নয় কি না। |
| 46 | পাওয়া client IP দেখায়। |
| 47–49 | IP না থাকলে message দেখায় এবং `if` শেষ করে। |
| 51–52 | Lease count section-এর heading। |
| 54 | Kea lease CSV file-এর path variable-এ রাখে। |
| 56 | `[ -f "$LEASE_FILE" ]` পরীক্ষা করে file আছে কি না। |
| 57 | `awk -F,` comma-কে CSV field separator ধরে। `NR > 1` header বাদ দেয়; `$10 == 0` দশ নম্বর field 0 এমন row বেছে নেয়; `$1 != ""` প্রথম field খালি নয় নিশ্চিত করে; `{print $1 "," $2}` প্রথম দুই field print করে। Pipe-এর `sort -u` duplicate বাদ দেয় এবং `wc -l` unique line গুনে। সব ফল `LEASE_COUNT`-এ যায়। |
| 58 | Lease count দেখায়। |
| 59–61 | Lease database না থাকলে warning দেখায়। |
| 63–64 | Disk usage section-এর heading। |
| 66 | `df -h /` root filesystem-এর human-readable disk তথ্য দেয়। `awk` দ্বিতীয় row (`NR==2`) থেকে পঞ্চম field (`$5`) অর্থাৎ সাধারণত usage percentage দেখায়। |
| 68–69 | CPU section-এর heading। |
| 71 | `mpstat 1 1` এক সেকেন্ডের interval-এ একবার CPU statistics নেয়। `awk` Average row এবং `all` CPU row বেছে নিয়ে `$NF` অর্থাৎ শেষ field (idle %) নেয়। |
| 72 | `awk -v idle=...` idle value নেয় এবং `100-idle` হিসাব করে CPU usage বের করে। `%.2f` দুই decimal place format করে। |
| 74 | CPU usage percentage দেখায়। |
| 76–77 | RAM section-এর heading। |
| 79 | `free -h` RAM usage human-readable format-এ দেখায়। |
| 79–81 | `awk '/Mem:/ {...}'` Mem row বেছে নেয়; `$3` used RAM এবং `$2` total RAM। `printf` দিয়ে দেখায়। |
| 83–84 | দ্বিতীয় disk section-এর heading। |
| 86–88 | `df -h /` output-এর দ্বিতীয় row থেকে `$3` used space ও `$2` total size দেখায়। |
| 90–93 | Report-এর closing separator এবং completion message দেখায়। |

### Monitoring script-এর বিশেষ বিষয়

- `tee -a` output-কে screen ও `logs/dhcp_monitor.log`—দুই জায়গায় রাখে।
- Automatic recovery service restart করার চেষ্টা করে; সব ধরনের failure ঠিক হবে এমন নিশ্চয়তা নয়।
- Lease count logic Kea CSV-এর দশ নম্বর field-কে `0` ধরে filter করছে। CSV schema/version বদলালে logic যাচাই করতে হবে। Viva-তে এটিকে universal rule না বলে “আমাদের ব্যবহৃত lease CSV format অনুযায়ী এই field filter করছি” বলবে।
- `[4] Disk Usage` percentage দেখায়; `[7] Disk Usage` used/total size দেখায়। তাই দুই section আলাদা তথ্য দেয়।

---

# 3. `backup_config.sh` — Configuration backup

**কাজ:** `/etc/kea/kea-dhcp4.conf`-এর timestamp-সহ copy `backups` directory-তে রাখে।

```bash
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
```

## প্রতিটি line-এর ব্যাখ্যা

| Line | ব্যাখ্যা |
|---:|---|
| 1 | Bash দিয়ে script চালায়। |
| 3 | Comment; script-এর উদ্দেশ্য জানায়। |
| 5 | কোনো unhandled command failure হলে script থামায়। |
| 7 | Project root path variable-এ রাখে। |
| 8 | Project-এর `backups` folder-এর path তৈরি করে। |
| 9 | Original Kea config file-এর path রাখে। |
| 11 | `date` দিয়ে timestamp তৈরি করে: বছর-মাস-দিন_ঘণ্টা-মিনিট-সেকেন্ড। |
| 12 | Timestamp যুক্ত backup filename তৈরি করে। |
| 14 | Backup directory না থাকলে তৈরি করে। |
| 16 | Backup শুরু হওয়ার message দেখায়। |
| 18 | `if` দিয়ে config file আছে কি না পরীক্ষা করে। `-f` regular file check; `!` result উল্টে দেয়। |
| 19 | Config file না থাকলে error message দেখায়। |
| 20 | `exit 1` non-zero failure status দিয়ে script বন্ধ করে। |
| 21 | `fi` condition শেষ করে। |
| 23 | `cp` original config backup path-এ copy করে। |
| 25–26 | Backup success এবং destination path দেখায়। |
| 28 | Backup file check করার message। |
| 29 | `ls -lh` file-এর size, permissions, owner ইত্যাদি human-readableভাবে দেখায়। |

**কেন backup?** Configuration edit-এ ভুল হলে আগের working config ফিরিয়ে আনার সুযোগ থাকে। Timestamp একাধিক backup-কে আলাদা নামে রাখে।

---

# 4. `restore_config.sh` — Configuration restore

**কাজ:** সবচেয়ে নতুন backup খুঁজে, Kea দিয়ে validate করে, current config-এর safety copy রেখে backup restore করে এবং Kea restart করে।

```bash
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
```

## প্রতিটি line-এর ব্যাখ্যা

| Line | ব্যাখ্যা |
|---:|---|
| 1 | Bash interpreter নির্ধারণ করে। |
| 3 | Comment; recovery script-এর কাজ বলে। |
| 5 | Unhandled command failure হলে script থামায়। |
| 7 | Backup directory-এর path রাখে। |
| 8 | Live Kea config-এর path রাখে। |
| 10 | Recovery শুরু হওয়ার message দেখায়। |
| 12 | Comment; latest backup খোঁজার ধাপ। |
| 13 | `$(...)` command output `LATEST_BACKUP`-এ রাখে। `ls -t` newest modified file আগে দেখায়; `kea-dhcp4-*.conf` matching backup বেছে নেয়; `2>/dev/null` error লুকায়; `head -n 1` প্রথম (নতুনতম) path নেয়। |
| 15 | `-z` string খালি কি না দেখে; backup না পেলে true। |
| 16–17 | Backup না থাকলে error দেখিয়ে `exit 1` করে। |
| 18 | `fi` backup check শেষ করে। |
| 20 | কোন backup বেছে নেওয়া হয়েছে তা দেখায়। |
| 22 | Comment; validation ধাপ। |
| 23 | Validation message দেখায়। |
| 25 | `kea-dhcp4 -t` backup config test করে। `!` মানে validation ব্যর্থ হলে `then` block চলবে। |
| 26–27 | Invalid backup হলে error দেখিয়ে restore বন্ধ করে। |
| 28 | Validation `if` শেষ করে। |
| 30 | Comment; current config-এর safety copy রাখার কথা বলে। |
| 31 | Filename-এর জন্য timestamp তৈরি করে। |
| 32 | Restore-এর আগে বর্তমান live config backup folder-এ copy করে। |
| 34 | Comment; restore ধাপ। |
| 35 | Latest backup-কে মূল config path-এ copy করে। |
| 37 | Restore success message। |
| 39 | Comment; DHCP service restart হবে। |
| 40 | `systemctl restart kea-dhcp4` নতুন config নিয়ে service restart করে। |
| 42 | Service startup-এর জন্য ৩ সেকেন্ড অপেক্ষা করে। |
| 44 | Restart-এর পর service active কি না পরীক্ষা করে। |
| 45 | Active হলে recovery success দেখায়। |
| 46–48 | Active না হলে failure দেখায় এবং non-zero status-এ বন্ধ হয়। |
| 49 | শেষ `if` block শেষ করে। |

**গুরুত্বপূর্ণ:** Restore চালাতে root permission লাগে। Script ধরে নেয় live config file আছে। Restore-এর আগে current config-এর safety copy তৈরি করা হয়, যাতে সমস্যা হলে সেটি কাজে লাগে।

---

# 5. `traffic_monitor.sh` — DHCP packet capture

**কাজ:** `dhcp-br0` interface-এ ৩০ সেকেন্ড DHCP traffic capture করে timestamp-সহ `.pcap` file-এ রাখে।

```bash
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
```

## প্রতিটি line-এর ব্যাখ্যা

| Line | ব্যাখ্যা |
|---:|---|
| 1 | Bash interpreter নির্ধারণ করে। |
| 3 | Comment; traffic monitoring-এর উদ্দেশ্য বলে। |
| 5 | Unhandled command failure হলে script থামায়। |
| 7 | Project root path variable-এ রাখে। |
| 8 | Logs directory-এর path তৈরি করে। |
| 10 | Timestamp তৈরি করে। |
| 11 | Timestamp-সহ `.pcap` output path তৈরি করে। |
| 13 | Logs directory না থাকলে তৈরি করে। |
| 15–18 | Capture শুরু, interface, output path ও ৩০ সেকেন্ড duration-এর message দেখায়। |
| 20 | `timeout 30` tcpdump-কে সর্বোচ্চ ৩০ সেকেন্ড চালায়। `\` command-কে পরের line-এ continue করে। |
| 20 | `tcpdump -i dhcp-br0` নির্দিষ্ট bridge interface-এ packet capture করে। |
| 20 | `-nn` address/port resolve না করে numeric রাখে। |
| 20 | `-w "$CAPTURE_FILE"` packet-গুলো pcap file-এ লেখে। |
| 21 | Filter `'udp port 67 or udp port 68'` DHCPv4 server/client-এর UDP port traffic বেছে নেয়। |
| 21 | `|| true` আগের command non-zero হলেও পরের command চলতে দেয়। তবে এতে capture সফল হয়েছে প্রমাণ হয় না; file তৈরি হয়েছে কি না check করতে হবে। |
| 23 | Blank line দেখায়। |
| 24–25 | Capture শেষ এবং save location জানায়। |
| 27 | `ls -lh` capture file-এর size ও details দেখায়। |

**DHCP DORA:** Discover → Offer → Request → ACK। Client server খোঁজে, server IP offer করে, client request পাঠায়, server allocation confirm করে। DHCPv4-এ সাধারণত server UDP port 67 এবং client UDP port 68 ব্যবহার করে। `.pcap` file Wireshark বা tcpdump দিয়ে বিশ্লেষণ করা যায়।

---

# 6. `dhcp_monitor.sh.save` — পুরোনো copy

তোমার দেওয়া output অনুযায়ী `.save` file-এ monitoring script-এর সংক্ষিপ্ত/পুরোনো version আছে। এতে log, Kea service check/restart, client IP, lease count এবং disk percentage section আছে। বর্তমান `dhcp_monitor.sh`-এর CPU, RAM এবং used/total disk size section `.save` version-এ নেই। Main script হিসেবে `dhcp_monitor.sh` ব্যবহার করবে।

---

# 7. Bash syntax ও command cheat sheet

| Syntax / command | অর্থ |
|---|---|
| `#!/bin/bash` | Bash interpreter |
| `#` | Comment |
| `NAME="value"` | Variable assignment |
| `$NAME` | Variable-এর value |
| `$(command)` | Command substitution |
| `if ...; then` | Condition true হলে block |
| `else` | Condition false হলে block |
| `fi` | if block শেষ |
| `!` | Result উল্টে দেয় |
| `[ -f file ]` | Regular file আছে কি না |
| `[ -n "$x" ]` | String খালি নয় কি না |
| `[ -z "$x" ]` | String খালি কি না |
| `|` | Pipe |
| `>` | Standard output redirect |
| `2>` | Standard error redirect |
| `2>&1` | Error output-কে standard output-এর পথে পাঠায় |
| `&&` | আগের command সফল হলে পরেরটি |
| `||` | আগের command ব্যর্থ হলে পরেরটি |
| `mkdir -p` | Directory না থাকলে তৈরি |
| `cp` | File copy |
| `ls -lh` | Human-readable file details |
| `awk` | Text/column processing |
| `grep` | Pattern খোঁজা |
| `sort -u` | Sort ও duplicate বাদ |
| `wc -l` | Line count |
| `systemctl` | systemd service management |
| `ip netns` | Network namespace management |
| `tcpdump` | Packet capture |
| `date` | Date/time |
| `sleep 3` | ৩ সেকেন্ড অপেক্ষা |
| `exit 1` | Failure status দিয়ে script বন্ধ |
| `set -e` | Unhandled failure-এ script থামানো |

---

# 8. Script-গুলোর সম্পর্ক

```text
System boot
   |
   v
dhcp-lab-network.service
   |
   v
setup_network.sh
   +-- dhcp-client1 namespace
   +-- dhcp-br0 bridge
   +-- veth pair
   +-- client eth0 + fixed MAC
   |
   v
kea-dhcp4 service
   |
   v
Client receives reserved IP 192.168.10.50
   |
   +-- dhcp_monitor.sh
   |     +-- Service status/recovery
   |     +-- Client IP and lease count
   |     +-- CPU/RAM/Disk
   |     +-- Log file
   |
   +-- backup_config.sh --> Save config backup
   |
   +-- restore_config.sh --> Validate and restore backup
   |
   +-- traffic_monitor.sh --> Capture DHCP packets
```

`setup_network.sh` network তৈরি করে; Kea DHCP service client-কে IP assign করে। অন্য script-গুলো management, monitoring, backup/restore ও packet analysis-এর কাজ করে।

---

# 9. Faculty viva — প্রশ্ন ও উত্তর

**Q1. Project-এর main purpose কী?**  
উত্তর: Fedora Linux-এ isolated DHCP lab তৈরি করে Kea DHCP server configure করা, client-কে automatic IP দেওয়া, service ও resource monitor করা, config backup/restore এবং DHCP traffic capture করা।

**Q2. DHCP কী?**  
উত্তর: Dynamic Host Configuration Protocol। এটি client-কে automatic IP address, subnet mask ও gateway-এর মতো network configuration দেয়।

**Q3. Kea কী?**  
উত্তর: Kea হলো DHCP server software; এই project-এ Kea DHCPv4 service client-কে IP দেয়।

**Q4. Network namespace কেন?**  
উত্তর: VM ছাড়াই আলাদা Linux network environment তৈরি করতে। এতে host-এর Wi-Fi network না বদলে isolated client simulate করা যায়।

**Q5. Bridge কী?**  
উত্তর: Layer-2 device, যা একাধিক network interface-কে একই network-এ যুক্ত করে। এখানে `dhcp-br0` bridge ব্যবহৃত হয়েছে।

**Q6. Veth pair কী?**  
উত্তর: Connected virtual Ethernet interface-এর জোড়া। এক প্রান্তে পাঠানো packet অন্য প্রান্তে যায়।

**Q7. MAC reservation কেন?**  
উত্তর: নির্দিষ্ট MAC address-এর client-কে নির্দিষ্ট IP দেওয়ার জন্য। আমাদের MAC `5e:43:5e:24:22:fb`-এর reserved IP `192.168.10.50`।

**Q8. `set -e` কী করে?**  
উত্তর: Unhandled command failure হলে script থামায়।

**Q9. `tee -a` কেন?**  
উত্তর: Output terminal-এ দেখায় এবং log file-এর শেষে append করে।

**Q10. `systemctl is-active` কী?**  
উত্তর: systemd service active কি না পরীক্ষা করে; `--quiet` শুধু exit status দেয়।

**Q11. Automatic recovery কীভাবে?**  
উত্তর: Kea inactive হলে monitoring script restart করে, ৩ সেকেন্ড অপেক্ষা করে আবার status পরীক্ষা করে।

**Q12. Backup-এ timestamp কেন?**  
উত্তর: একাধিক backup-এর filename আলাদা রাখার জন্য।

**Q13. Restore-এর আগে validation কেন?**  
উত্তর: Backup config syntactically valid কি না পরীক্ষা করে invalid config restore এড়াতে।

**Q14. Restore-এর আগে current config copy কেন?**  
উত্তর: Restore-এর পর সমস্যা হলে আগের configuration ফেরত পাওয়ার জন্য safety copy।

**Q15. tcpdump কেন?**  
উত্তর: DHCP packet capture ও network troubleshooting-এর জন্য।

**Q16. DHCPv4 port কী?**  
উত্তর: Server সাধারণত UDP 67 এবং client UDP 68 ব্যবহার করে।

**Q17. DORA কী?**  
উত্তর: Discover, Offer, Request, Acknowledgement—DHCP address assignment-এর চারটি ধাপ।

**Q18. PCAP কী?**  
উত্তর: Packet capture file format; Wireshark বা tcpdump দিয়ে বিশ্লেষণ করা যায়।

**Q19. Cron কেন?**  
উত্তর: নির্দিষ্ট schedule অনুযায়ী monitoring script automatic run করানোর জন্য। এই project-এ root crontab-এ প্রতি মিনিটে monitor script চালানোর entry আছে।

**Q20. VM ছাড়া project কীভাবে করেছ?**  
উত্তর: Linux network namespace, bridge এবং veth pair দিয়ে Fedora host-এর ভেতরে isolated lab network তৈরি করেছি।

---

# 10. Demo sequence

Project root-এ যাও:

```bash
cd ~/Projects/dhcp-monitoring
```

তারপর demo-তে এই ক্রমে দেখাতে পারো:

1. `sudo ip netns list` — client namespace।
2. `sudo ip -br addr show dhcp-br0` — bridge ও server IP।
3. `sudo ip netns exec dhcp-client1 ip -4 addr show eth0` — client IP।
4. `sudo ip netns exec dhcp-client1 ping -c 4 192.168.10.1` — connectivity।
5. `sudo systemctl status kea-dhcp4 --no-pager` — Kea service।
6. `sudo bash scripts/dhcp_monitor.sh` — monitoring report।
7. `tail -n 20 logs/dhcp_monitor.log` — log।
8. `sudo bash scripts/backup_config.sh` — config backup।
9. `ls -lh backups/` — backup files।
10. `sudo bash scripts/restore_config.sh` — restore (আগে backup আছে নিশ্চিত করবে)।
11. `sudo bash scripts/traffic_monitor.sh` — ৩০ সেকেন্ড capture।
12. `ls -lh logs/*.pcap` — packet capture file।

---

# 11. গুরুত্বপূর্ণ সতর্কতা

1. CPU monitoring-এর `mpstat` command `sysstat` package থেকে আসে।
2. Lease count-এর awk logic Kea CSV-এর নির্দিষ্ট column order-এর ওপর নির্ভর করে; format বদলালে logic যাচাই করতে হবে।
3. `traffic_monitor.sh`-এর `|| true` tcpdump error হলেও script চালিয়ে যেতে পারে। তাই `.pcap` file তৈরি ও size check করবে।
4. Backup/restore এবং service restart-এর জন্য root permission প্রয়োজন।
5. `dhcp_monitor.sh.save` পুরোনো copy; main version হলো `dhcp_monitor.sh`।
6. Lab subnet `192.168.10.0/24` isolated রাখা হয়েছে; host Wi-Fi interface বা default route পরিবর্তন করার দরকার নেই।

**শেষ কথা:** পাঁচটি মূল script-এর উদ্দেশ্য মনে রাখবে—Network Setup, Monitoring, Backup, Restore এবং Traffic Capture। Viva-তে শুধু command মুখস্থ না করে প্রতিটি command কেন ব্যবহার হয়েছে এবং কী output আশা করো, সেটি নিজের ভাষায় ব্যাখ্যা করবে।
