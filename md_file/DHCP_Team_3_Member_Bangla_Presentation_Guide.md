# DHCP Project: ৩ জন Team Member-এর কাজের ভাগ ও Faculty Presentation Guide

## প্রকল্পের নাম
**Linux-Based DHCP Server Management and Automated System Monitoring System**

এই গাইডে তিনজন সদস্যের দায়িত্ব, Faculty-কে কীভাবে বুঝাবে, কোন command দেখাবে এবং presentation-এর sequence দেওয়া হয়েছে।

## ১. Project-এর মূল ধারণা

আমরা Fedora Linux host-এ Kea DHCPv4 server তৈরি করেছি। `dhcp-br0` Linux bridge এবং Linux network namespace ব্যবহার করে আলাদা DHCP client তৈরি করেছি। Kea client-দের IP address দেয়। Bash script DHCP service, client IP, lease database, CPU, RAM ও disk usage monitor করে। Cron নির্দিষ্ট সময় পরপর monitoring চালায়। Backup ও restore script configuration নিরাপদ রাখে।

| বিষয় | Configuration |
|---|---|
| DHCP Server | Kea DHCPv4 |
| Bridge | `dhcp-br0` |
| Server IP | `192.168.10.1/24` |
| Subnet | `192.168.10.0/24` |
| Dynamic pool | `192.168.10.100–192.168.10.200` |
| Reserved client IP | `192.168.10.50` |
| Reserved MAC | `5e:43:5e:24:22:fb` |
| Default lease | 600 seconds |
| Maximum lease | 7200 seconds |

**মনে রাখবে:** Project Fedora host-এ Linux network namespace দিয়ে করা হয়েছে; VirtualBox/VM ব্যবহার করা হয়নি।

---

# ২. তিনজনের মধ্যে কাজের ভাগ

## Member 1 — Atif Bin Sadik Mahdi (ID: 241-15-079)
### Part 1: DHCP Server ও Network Infrastructure

**দায়িত্ব**
- Fedora-তে প্রয়োজনীয় environment ও package প্রস্তুত করা।
- Kea DHCPv4 server install/configure করা।
- `dhcp-br0` bridge তৈরি ও configure করা।
- DHCP subnet, dynamic IP pool ও lease time নির্ধারণ করা।
- MAC address reservation configure করা।
- Kea service চালু, enable ও status check করা।
- Network setup script এবং systemd network service ব্যাখ্যা করা।

**Faculty-কে বলবে:**

“স্যার/ম্যাডাম, আমার দায়িত্ব ছিল DHCP Server এবং network infrastructure তৈরি করা। আমরা Fedora Linux-এ Kea DHCPv4 ব্যবহার করেছি। `dhcp-br0` নামে একটি Linux bridge তৈরি করে `192.168.10.1/24` IP দিয়েছি। Kea configuration-এ `192.168.10.0/24` subnet এবং `192.168.10.100` থেকে `192.168.10.200` পর্যন্ত dynamic pool নির্ধারণ করেছি। একটি নির্দিষ্ট MAC address-এর জন্য `192.168.10.50` IP reservation করেছি। ফলে ওই MAC-এর client নির্দিষ্ট IP পায়, আর অন্য client available pool থেকে IP পায়।”

**Faculty-র সামনে command দেখাবে:**

```bash
sudo systemctl status kea-dhcp4 --no-pager
sudo ip -br addr show dhcp-br0
sudo kea-dhcp4 -t /etc/kea/kea-dhcp4.conf
sudo cat /etc/kea/kea-dhcp4.conf
```

**Expected result:** Kea `active (running)`, bridge-এ `192.168.10.1/24`, configuration test successful।

**সম্ভাব্য প্রশ্ন**
- **DHCP কী?** DHCP client-কে স্বয়ংক্রিয়ভাবে IP address ও network configuration দেয়।
- **Kea কী?** Kea হলো DHCP server software; এটি client-এর request অনুযায়ী IP assign করে।
- **Bridge কী?** Linux bridge virtual switch-এর মতো কাজ করে এবং lab interfaces-কে একই network-এ যুক্ত করে।
- **MAC reservation কেন?** নির্দিষ্ট MAC address-কে নির্দিষ্ট IP দেওয়ার জন্য।

---

## Member 2 — Maliha Chowdhury (ID: 241-15-096)
### Part 2: DHCP Client Management ও Network Testing

**দায়িত্ব**
- Linux network namespace দিয়ে isolated client তৈরি করা।
- Virtual Ethernet pair তৈরি করা।
- Client interface namespace-এ স্থানান্তর ও configure করা।
- DHCP client দিয়ে server থেকে IP নেওয়া।
- Client-server ping test করা।
- tcpdump দিয়ে DHCP traffic capture করা।
- Faculty চাইলে নতুন client তৈরি করে দেখানো।

**Faculty-কে বলবে:**

“স্যার/ম্যাডাম, আমার দায়িত্ব ছিল DHCP client তৈরি এবং network communication test করা। আমরা VirtualBox ব্যবহার না করে Linux network namespace ব্যবহার করেছি। Namespace-এ client তৈরি করে veth pair-এর এক পাশ bridge-এ এবং অন্য পাশ client namespace-এ যুক্ত করেছি। এরপর client থেকে DHCP request পাঠিয়েছি। Kea server request গ্রহণ করে IP address assign করেছে। শেষে ping এবং tcpdump দিয়ে communication verify করেছি।”

**Existing client দেখাবে:**

```bash
sudo ip netns list
sudo ip netns exec dhcp-client1 ip -4 addr show eth0
sudo ip netns exec dhcp-client1 ping -c 4 192.168.10.1
```

**DHCP traffic দেখাবে:**

```bash
sudo tcpdump -ni dhcp-br0 'udp port 67 or udp port 68'
```

অন্য Terminal-এ:

```bash
sudo ip netns exec dhcp-client1 dhclient -v -r eth0
sudo ip netns exec dhcp-client1 dhclient -v eth0
```

**Faculty নতুন client তৈরি করতে বললে — `dhcp-client2`:**

```bash
sudo ip netns add dhcp-client2
sudo ip link add veth-server2 type veth peer name veth-client2
sudo ip link set veth-server2 master dhcp-br0
sudo ip link set veth-server2 up
sudo ip link set veth-client2 netns dhcp-client2
```

Interface configure:

```bash
sudo ip -n dhcp-client2 link set veth-client2 name eth0
sudo ip -n dhcp-client2 link set eth0 address 5e:43:5e:24:22:fc
sudo ip -n dhcp-client2 link set lo up
sudo ip -n dhcp-client2 link set eth0 up
```

DHCP IP request এবং verify:

```bash
sudo ip netns exec dhcp-client2 dhclient -v eth0
sudo ip netns exec dhcp-client2 ip -4 addr show eth0
sudo ip netns exec dhcp-client2 ping -c 4 192.168.10.1
```

Client pool থেকে available IP পাবে। `.100` সবসময় পাওয়া যাবে এমন নিশ্চয়তা নেই।

**সম্ভাব্য প্রশ্ন**
- **Network namespace কী?** Linux-এ আলাদা isolated network environment।
- **veth pair কী?** Virtual Ethernet cable-এর মতো; এক পাশের packet অন্য পাশে যায়।
- **DORA কী?** Discover, Offer, Request, Acknowledge—DHCP IP allocation-এর চার ধাপ।
- **tcpdump কেন?** DHCP request/reply packet capture করে communication যাচাই করতে।

---

## Member 3 — Rojine Rahman Rimi (ID: 241-15-273)
### Part 3: Automated Monitoring, Recovery ও Backup/Restore

**দায়িত্ব**
- Bash monitoring script তৈরি ও ব্যাখ্যা করা।
- Kea service status পরীক্ষা করা।
- Client IP ও lease database দেখা।
- CPU, RAM ও disk usage monitor করা।
- DHCP service বন্ধ হলে automatic restart test করা।
- Cron দিয়ে নিয়মিত monitoring চালানো।
- Configuration backup ও restore script তৈরি/পরীক্ষা করা।
- Monitoring log দেখানো।

**Faculty-কে বলবে:**

“স্যার/ম্যাডাম, আমার দায়িত্ব ছিল system monitoring এবং backup/recovery automation। Bash script দিয়ে Kea DHCP service running কি না পরীক্ষা করা হয়। Service বন্ধ থাকলে script restart করার চেষ্টা করে। Script client IP, DHCP lease database, CPU, RAM এবং disk usage-ও monitor করে। Cron ব্যবহার করে প্রতি এক মিনিটে monitoring script চালানো হয় এবং output log file-এ রাখা হয়। এছাড়া configuration backup ও restore করার জন্য আলাদা script রয়েছে।”

**Monitoring চালাবে:**

```bash
sudo ~/Projects/dhcp-monitoring/scripts/dhcp_monitor.sh
```

Log ও Cron দেখাবে:

```bash
tail -n 30 ~/Projects/dhcp-monitoring/logs/dhcp_monitor.log
sudo crontab -l
sudo systemctl status crond --no-pager
```

Lease database:

```bash
sudo cat /var/lib/kea/kea-leases4.csv
```

Backup ও restore:

```bash
sudo ~/Projects/dhcp-monitoring/scripts/backup_config.sh
ls -lh ~/Projects/dhcp-monitoring/backups/
sudo ~/Projects/dhcp-monitoring/scripts/restore_config.sh
```

**সম্ভাব্য প্রশ্ন**
- **Monitoring কেন?** Server ও host system ঠিকভাবে চলছে কি না পর্যবেক্ষণ করতে।
- **Cron কী?** নির্দিষ্ট সময় অনুযায়ী command/script চালানোর Linux scheduler।
- **Automatic recovery কীভাবে?** Script service inactive পেলে restart করে এবং আবার status check করে।
- **Backup কেন?** Configuration নষ্ট বা ভুল হলে valid পুরোনো configuration ফিরিয়ে আনতে।
- **Log file কী?** Monitoring-এর output ও ঘটনার record সংরক্ষণ করে।

---

# ৩. Faculty presentation-এর sequence

| ক্রম | সদস্য | Presentation |
|---|---|---|
| ১ | Atif | Project introduction, Kea server, bridge, subnet, pool, reservation |
| ২ | Maliha | Namespace, veth pair, client IP allocation, ping, DHCP packet |
| ৩ | Rojine | Monitoring, lease database, CPU/RAM/disk, Cron, logs, backup/restore |

**Presentation শুরুতে বলবে:**

“আসসালামু আলাইকুম স্যার/ম্যাডাম। আমাদের project-এর নাম Linux-Based DHCP Server Management and Automated System Monitoring System। এই project-এর উদ্দেশ্য Linux environment-এ DHCP server configure করা, client-দের automatic IP address দেওয়া এবং server ও system resource monitor করা। আমরা Fedora Linux host-এ Kea DHCPv4, Linux network namespace, virtual Ethernet bridge এবং Bash automation ব্যবহার করেছি। এখন আমরা project-টি তিনটি অংশে দেখাব।”

**Atif থেকে Maliha-কে handover:**

“আমাদের DHCP server এবং lab network configuration দেখানো শেষ। এখন Maliha দেখাবে কীভাবে Linux namespace দিয়ে client তৈরি করে DHCP server থেকে IP address নেওয়া হয়।”

**Maliha থেকে Rojine-কে handover:**

“নতুন client IP পেয়েছে এবং server-এর সঙ্গে connectivity test সফল হয়েছে। এখন Rojine দেখাবে monitoring, automatic recovery, scheduled execution এবং backup/restore।”

**শেষে বলবে:**

“এই ছিল আমাদের project demonstration। আমরা DHCP server configuration, client IP allocation, network connectivity এবং automated monitoring পরীক্ষা করেছি। ধন্যবাদ স্যার/ম্যাডাম।”

---

# ৪. Live demo-র সংক্ষিপ্ত command list

### Atif

```bash
sudo systemctl is-active kea-dhcp4
sudo ip -br addr show dhcp-br0
sudo kea-dhcp4 -t /etc/kea/kea-dhcp4.conf
```

### Maliha

```bash
sudo ip netns list
sudo ip netns exec dhcp-client1 ip -4 addr show eth0
sudo ip netns exec dhcp-client1 ping -c 4 192.168.10.1
```

Faculty নতুন client চাইলে উপরের Part 2-এর `dhcp-client2` commands চালাবে।

### Rojine

```bash
sudo ~/Projects/dhcp-monitoring/scripts/dhcp_monitor.sh
sudo crontab -l
tail -n 30 ~/Projects/dhcp-monitoring/logs/dhcp_monitor.log
ls -lh ~/Projects/dhcp-monitoring/backups/
```

---

# ৫. নতুন Client monitoring নিয়ে গুরুত্বপূর্ণ কথা

বর্তমান `dhcp_monitor.sh` script শুধু `dhcp-client1`-এর IP report করে। তাই `dhcp-client2` তৈরি করলেই monitoring script-এর output-এ দ্বিতীয় client-এর IP নিজে থেকে আসবে না।

দুই client-এর IP একসঙ্গে দেখাতে:

```bash
for client in dhcp-client1 dhcp-client2; do
    echo "===== $client ====="
    sudo ip netns exec "$client" ip -4 -o addr show eth0
done
```

Faculty-কে সত্যি কথাটি বলবে: বর্তমান script প্রথম client-এর IP report করে; দ্বিতীয় client-এর IP আলাদা command দিয়ে verify করেছি।

---

# ৬. Demo শেষে temporary client cleanup

শুধু দ্বিতীয় client সরাতে:

```bash
sudo ip netns del dhcp-client2
```

Verify:

```bash
sudo ip netns list
sudo ip -br addr show dhcp-br0
sudo systemctl is-active kea-dhcp4
```

এতে original `dhcp-client1`, bridge এবং Kea server সরবে না।

---

# ৭. Presentation-এর আগে checklist

- [ ] Kea DHCP service active।
- [ ] `dhcp-br0`-তে `192.168.10.1/24` আছে।
- [ ] Existing `dhcp-client1` IP পেয়েছে।
- [ ] Client থেকে server-এ ping সফল।
- [ ] Monitoring script `sudo` দিয়ে চলে।
- [ ] Monitoring log তৈরি হচ্ছে।
- [ ] Cron job configured এবং `crond` active।
- [ ] Backup directory-তে backup file আছে।
- [ ] `dhcp-client2` তৈরির command practice করা হয়েছে।
- [ ] Demo শেষে temporary client cleanup command জানা আছে।

## শেষ পরামর্শ

1. শুধু মুখস্থ করবে না—নিজের অংশের প্রতিটি command কী করে বুঝবে।
2. Faculty যে অংশের প্রশ্ন করবেন, সেই সদস্য আগে উত্তর দেবে।
3. অন্য সদস্য আটকে গেলে সহযোগিতা করবে; তিনজনেরই পুরো project-এর basic flow জানা জরুরি।
4. Dynamic DHCP IP সবসময় একই হবে না; actual output দেখাবে, নির্দিষ্ট IP মুখস্থ করে বলবে না।
