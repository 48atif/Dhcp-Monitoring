# DHCP Project --- শুরু থেকে শেষ পর্যন্ত Command Guide

**Project:** Linux-Based DHCP Server Management and Automated System
Monitoring System\
**OS:** Fedora Linux 44\
**Project folder:** `/home/atif/Projects/dhcp-monitoring`

এই গাইডে project চালানো, প্রতিটি অংশ পরীক্ষা করা, output দেখা এবং
command-এর কারণ ব্যাখ্যা করা হয়েছে।

> **তোমার project ইতোমধ্যে configure করা এবং reboot test সফল হয়েছে।** তাই
> প্রতিদিন Section 2-এর command চালালেই হবে। Setup section reference
> হিসেবে রাখা হয়েছে; প্রতিদিন আবার setup বা package install করবে না।

## 1. Project network details

  বিষয়                      Value
  ------------------------- -----------------------------------
  Lab subnet                `192.168.10.0/24`
  DHCP server / bridge IP   `192.168.10.1`
  Subnet mask               `255.255.255.0`
  Dynamic IP pool           `192.168.10.100–192.168.10.200`
  Reserved client IP        `192.168.10.50`
  Reserved MAC              `5e:43:5e:24:22:fb`
  Lease time                600 seconds; maximum 7200 seconds
  Bridge                    `dhcp-br0`
  Client namespace          `dhcp-client1`
  Client interface          `eth0`

Fedora host-এর ভেতরে Linux bridge virtual switch-এর মতো কাজ করে। `veth`
pair virtual cable তৈরি করে এবং `dhcp-client1` namespace আলাদা client
network stack দেয়। Kea DHCP server bridge-এ listen করে।

## 2. প্রতিদিন project চালানো ও live demo

### Step 1 --- Project folder-এ যাও

``` bash
cd ~/Projects/dhcp-monitoring
```

**কেন:** Project-এর scripts, logs, backups এবং অন্যান্য file এই
directory-তে আছে।

### Step 2 --- Lab network service check

``` bash
sudo systemctl status dhcp-lab-network.service --no-pager
```

**কেন:** Bridge, namespace ও virtual link তৈরির service ঠিকমতো চালু হয়েছে
কি না দেখা হয়। `--no-pager` output সরাসরি terminal-এ দেখায়।

সংক্ষিপ্ত check:

``` bash
sudo systemctl is-active dhcp-lab-network.service
```

প্রত্যাশিত: `active`

### Step 3 --- DHCP server check

``` bash
sudo systemctl status kea-dhcp4.service --no-pager
sudo systemctl is-active kea-dhcp4.service
```

**কেন:** Kea DHCPv4 server চলছে কি না দেখা হয়। সংক্ষিপ্ত command-এ
`active` আসা উচিত।

### Step 4 --- Client service check

``` bash
sudo systemctl status dhcp-lab-client.service --no-pager
```

**কেন:** Namespace-এর client-এ DHCP client process চালু হয়েছে কি না দেখা
হয়।

### Step 5 --- Bridge ও namespace check

``` bash
sudo ip -br addr show dhcp-br0
sudo ip netns list
```

**কেন:** প্রথম command bridge-এর state ও IP সংক্ষেপে দেখায়; দ্বিতীয়টি
namespace-এর তালিকা দেখায়। `dhcp-br0`-এর IP `192.168.10.1/24` এবং
namespace তালিকায় `dhcp-client1` থাকা উচিত।

### Step 6 --- Client IP দেখো

``` bash
sudo ip netns exec dhcp-client1 ip -4 addr show eth0
```

**কেন:** `ip netns exec` namespace-এর ভেতরে command চালায়। `ip -4 addr`
IPv4 address দেখায়। প্রত্যাশিত reserved address: `192.168.10.50/24`।

### Step 7 --- Connectivity test

``` bash
sudo ip netns exec dhcp-client1 ping -c 4 192.168.10.1
```

**কেন:** Client থেকে server/bridge IP-তে চারটি ping পাঠায়। সফল হলে 4
packets received এবং 0% packet loss দেখা যাবে।

### Step 8 --- Monitoring script চালাও

``` bash
sudo ./scripts/dhcp_monitor.sh
```

**কেন:** Kea service, client IP, lease record, CPU, RAM ও disk usage
পরীক্ষা করে। Output terminal-এ দেখায় এবং log file-এ যোগ করে।

### Step 9 --- Monitoring log দেখো

``` bash
sudo tail -30 logs/dhcp_monitor.log
```

**কেন:** Log file-এর সর্বশেষ ৩০টি line দেখায়।

নতুন log live দেখতে:

``` bash
sudo tail -f logs/dhcp_monitor.log
```

বন্ধ করতে `Ctrl+C` চাপবে।

## 3. প্রথম setup-এ ব্যবহৃত command (reference)

> Project এখন কাজ করছে। প্রয়োজন ছাড়া এই setup command আবার চালানোর দরকার
> নেই।

### Package installation

``` bash
sudo dnf install -y kea tcpdump iproute iputils bind-utils cronie sysstat git tree procps-ng jq
```

**কেন:** Fedora-এর package manager `dnf` দিয়ে প্রয়োজনীয় tools install করা
হয়। `-y` confirmation স্বয়ংক্রিয়ভাবে yes করে। `kea` DHCP server, `tcpdump`
packet capture, `iproute` network/namespace management, `iputils` ping,
`cronie` scheduler, `sysstat` CPU statistics এবং `tree` folder structure
দেখায়।

### Project structure

``` bash
cd ~/Projects/dhcp-monitoring
tree -L 3
```

**কেন:** Project-এর folders ও files তিন level পর্যন্ত দেখায়।

### Kea configuration validate

``` bash
sudo kea-dhcp4 -t /etc/kea/kea-dhcp4.conf
```

**কেন:** Kea configuration file-এর syntax ও validity পরীক্ষা করে; config
পরিবর্তনের পরে service restart করার আগে এটি চালানো ভালো।

### Network setup script

``` bash
sudo ./scripts/setup_network.sh
```

**কেন:** Lab namespace, bridge, veth pair, bridge IP এবং client
interface প্রস্তুত করে। Network interface/namespace পরিবর্তনের জন্য root
permission লাগে।

পরীক্ষা:

``` bash
sudo ip -br addr show dhcp-br0
sudo ip netns list
sudo ip -n dhcp-client1 -br addr
```

### Services start করা

শুধু service বন্ধ থাকলে বা setup-এর পরে প্রয়োজন হলে:

``` bash
sudo systemctl start dhcp-lab-network.service
sudo systemctl start kea-dhcp4.service
sudo systemctl start dhcp-lab-client.service
sudo systemctl start crond.service
```

**কেন:** `start` service এখনই চালু করে।

Boot-এর সময় automatic start নিশ্চিত করতে:

``` bash
sudo systemctl enable dhcp-lab-network.service
sudo systemctl enable kea-dhcp4.service
sudo systemctl enable dhcp-lab-client.service
sudo systemctl enable crond.service
```

**কেন:** `enable` service-কে system boot-এর সঙ্গে যুক্ত করে; এটি `start`-এর
মতো তাৎক্ষণিকভাবে service চালায় না।

## 4. DHCP server ও lease পরীক্ষা

``` bash
sudo systemctl status kea-dhcp4 --no-pager
```

Kea service status দেখায়।

``` bash
sudo ip netns exec dhcp-client1 ip -4 -o addr show eth0
```

Client-এর IPv4 address এক লাইনে দেখায়।

``` bash
sudo head -20 /var/lib/kea/kea-leases4.csv
```

Kea-এর persistent lease database-এর প্রথম ২০টি line দেখায়।

``` bash
sudo tail -10 /var/lib/kea/kea-leases4.csv
```

Lease database-এর শেষ ১০টি line দেখায়।

**সতর্কতা:** Monitor script-এর lease count CSV file-এর নির্দিষ্ট state
filter এবং unique IP/MAC pair-এর ওপর নির্ভর করে। এটি সবসময় live connected
device-এর সংখ্যা নয়।

## 5. Monitoring ও Cron

Manual monitoring:

``` bash
sudo /home/atif/Projects/dhcp-monitoring/scripts/dhcp_monitor.sh
```

Root Cron schedule:

``` bash
sudo crontab -l
```

এই project-এর schedule:

``` cron
* * * * * /home/atif/Projects/dhcp-monitoring/scripts/dhcp_monitor.sh
```

**ব্যাখ্যা:** Cron-এর পাঁচটি `*` যথাক্রমে minute, hour, day of month, month
এবং day of week বোঝায়। ফলে script প্রতি মিনিটে চলে।

Cron service:

``` bash
sudo systemctl status crond --no-pager
```

Cron execution log:

``` bash
sudo grep -E 'CROND|dhcp_monitor' /var/log/cron | tail -20
```

**কেন:** Cron job-এর output (`CMDOUT`) এবং command শেষ হওয়ার record
(`CMDEND`) দেখা যায়।

System journal:

``` bash
sudo journalctl -u crond --since "10 minutes ago" --no-pager
```

**কেন:** গত ১০ মিনিটে Cron service-এর journal messages দেখায়।

## 6. Configuration backup ও restore

Backup তৈরি:

``` bash
sudo ./scripts/backup_config.sh
```

**কেন:** `/etc/kea/kea-dhcp4.conf`-এর timestamp-সহ copy `backups/`
folder-এ রাখে।

Backup list:

``` bash
ls -lh backups/
```

**কেন:** Backup file-এর নাম, size এবং সময় দেখায়।

Restore:

``` bash
sudo ./scripts/restore_config.sh
```

**কেন:** সর্বশেষ backup নির্বাচন করে, `kea-dhcp4 -t` দিয়ে validate করে,
বর্তমান config-এর safety copy রাখে, backup restore করে এবং Kea
restart/check করে।

> Restore করলে বর্তমান configuration পরিবর্তিত হয়। প্রয়োজন ছাড়া চালাবে না।

## 7. DHCP packet capture

Capture script:

``` bash
sudo ./scripts/traffic_monitor.sh
```

**কেন:** `dhcp-br0` interface-এ DHCP UDP port 67/68 traffic capture করে
এবং timestamp-সহ `.pcap` file `logs/` folder-এ রাখে। Capture চলার সময়
অন্য terminal থেকে DHCP client request/renew করলে packet ধরা যায়।

Capture files:

``` bash
ls -lh logs/*.pcap
```

একটি নির্দিষ্ট file পড়তে:

``` bash
sudo tcpdump -nn -r logs/ACTUAL_FILENAME.pcap
```

`ACTUAL_FILENAME.pcap`-এর জায়গায় `ls` output-এ পাওয়া আসল filename বসাবে।
`-r` capture file পড়ে এবং `-nn` numeric IP/port দেখায়।

## 8. সব script-এর syntax check

``` bash
cd ~/Projects/dhcp-monitoring

for file in scripts/*.sh; do
    echo "Checking: $file"
    bash -n "$file" && echo "SYNTAX OK" || echo "SYNTAX ERROR"
    echo "-------------------------"
done
```

**কেন:** `bash -n` script execute না করে shell syntax পরীক্ষা করে।
`SYNTAX OK` মানে syntax error পাওয়া যায়নি; runtime behavior সঠিক হওয়ার
পূর্ণ নিশ্চয়তা নয়।

Project-এর পাঁচটি script: 1. `backup_config.sh` 2. `dhcp_monitor.sh` 3.
`restore_config.sh` 4. `setup_network.sh` 5. `traffic_monitor.sh`

তোমার সর্বশেষ test-এ পাঁচটিই `SYNTAX OK` দেখিয়েছে।

## 9. Troubleshooting

Kea service status:

``` bash
sudo systemctl status kea-dhcp4 --no-pager
```

প্রয়োজনে restart:

``` bash
sudo systemctl restart kea-dhcp4
```

**কেন:** Kea service restart করে। Restart-এর পরে আবার active কি না
দেখবে:

``` bash
sudo systemctl is-active kea-dhcp4
```

Kea-এর সাম্প্রতিক log:

``` bash
sudo journalctl -u kea-dhcp4 -n 50 --no-pager
```

**কেন:** Kea-এর শেষ ৫০টি journal entry দেখায়; startup/configuration
error খুঁজতে কাজে লাগে।

Namespace check:

``` bash
sudo ip netns list
```

প্রয়োজনে lab services পুনরায় চালু:

``` bash
sudo systemctl restart dhcp-lab-network.service
sudo systemctl restart kea-dhcp4.service
sudo systemctl restart dhcp-lab-client.service
```

এরপর bridge, client IP এবং ping আবার পরীক্ষা করবে। Restart করলে lab
connection সাময়িকভাবে বিচ্ছিন্ন হতে পারে। Host Wi-Fi interface
`wlp0s20f3`, Docker বা SELinux পরিবর্তন করার প্রয়োজন নেই।

## 10. Faculty-এর সামনে demo sequence

এই ক্রমে command চালাবে:

**1. Project structure**

``` bash
cd ~/Projects/dhcp-monitoring
tree -L 3
```

বলবে: "এখানে scripts, logs, backups এবং documentation আলাদা folder-এ
রাখা হয়েছে।"

**2. Network architecture**

``` bash
sudo ip -br addr show dhcp-br0
sudo ip netns list
sudo ip -n dhcp-client1 -br addr
```

বলবে: "Fedora host-এর মধ্যে Linux bridge, veth pair এবং network namespace
দিয়ে isolated DHCP client network তৈরি করেছি; VM ব্যবহার করিনি।"

**3. DHCP server**

``` bash
sudo systemctl status kea-dhcp4 --no-pager
```

বলবে: "Kea DHCPv4 server lab bridge interface-এ listen করে এবং client-কে
configured subnet থেকে IP দেয়।"

**4. Client IP reservation**

``` bash
sudo ip netns exec dhcp-client1 ip -4 addr show eth0
```

বলবে: "Client MAC address reservation-এর সঙ্গে match করায় reserved IP
`192.168.10.50` পেয়েছে।"

**5. Connectivity**

``` bash
sudo ip netns exec dhcp-client1 ping -c 4 192.168.10.1
```

বলবে: "Client ও server-এর মধ্যে connectivity পরীক্ষা করেছি।"

**6. Monitoring**

``` bash
sudo ./scripts/dhcp_monitor.sh
```

বলবে: "Script DHCP service, client IP, lease records, CPU, RAM ও disk
monitor করে এবং service বন্ধ পেলে restart করার চেষ্টা করে।"

**7. Log ও Cron**

``` bash
sudo tail -20 logs/dhcp_monitor.log
sudo crontab -l
sudo grep -E 'CROND|dhcp_monitor' /var/log/cron | tail -10
```

বলবে: "Cron প্রতি মিনিটে monitoring script চালায় এবং output log-এ সংরক্ষণ
করা হয়।"

**8. Backup ও packet capture evidence**

``` bash
ls -lh backups/
ls -lh logs/*.pcap
```

বলবে: "Configuration backup রাখা হয়েছে এবং DHCP packet capture করে
request/reply বিশ্লেষণ করা হয়েছে।"

## 11. Development-এ যাচাই করা ফলাফল

তোমার দেওয়া terminal output অনুযায়ী: - Kea DHCP service
`active (running)` ছিল। - `dhcp-br0` bridge `UP`, IP `192.168.10.1/24`
ছিল। - `dhcp-client1` namespace reboot-এর পরও ছিল। - Client reserved IP
`192.168.10.50/24` পেয়েছিল। - Client-to-server ping-এ ৪টি packet-এর ৪টিই
received হয়েছিল; packet loss ০%। - DHCP client output-এ server-এর
DHCPOFFER ও DHCPACK দেখা গিয়েছিল। - Monitoring output log file-এ append
হয়েছে। - Cron log-এ `CMDOUT` এবং `CMDEND` দেখা গিয়েছিল। - পাঁচটি Bash
script syntax check-এ `SYNTAX OK` দেখিয়েছে। - Backup/restore test সফল
হয়েছিল। - DHCP traffic capture-এ request ও reply packet পাওয়া গিয়েছিল। -
Reboot-এর পর bridge, Kea service, namespace, client IP ও ping আবার কাজ
করেছে।

এই ফলাফলগুলো development-এর সময় দেখা output-এর সারাংশ। Faculty demo-তে
সম্ভব হলে command আবার চালিয়ে live output দেখাবে।

## 12. Quick command reference

  ---------------------------------------------------------------------------------------------------
  কাজ                                 Command
  ----------------------------------- ---------------------------------------------------------------
  Project folder                      `cd ~/Projects/dhcp-monitoring`

  Folder structure                    `tree -L 3`

  Bridge                              `sudo ip -br addr show dhcp-br0`

  Namespace                           `sudo ip netns list`

  Kea status                          `sudo systemctl status kea-dhcp4 --no-pager`

  Client IP                           `sudo ip netns exec dhcp-client1 ip -4 addr show eth0`

  Ping                                `sudo ip netns exec dhcp-client1 ping -c 4 192.168.10.1`

  Monitoring                          `sudo ./scripts/dhcp_monitor.sh`

  Monitoring log                      `sudo tail -30 logs/dhcp_monitor.log`

  Cron schedule                       `sudo crontab -l`

  Cron log                            `sudo grep -E 'CROND|dhcp_monitor' /var/log/cron \| tail -20`

  Backup list                         `ls -lh backups/`

  PCAP list                           `ls -lh logs/*.pcap`
  ---------------------------------------------------------------------------------------------------

## 13. শেষ কথা

-   প্রতিদিন চালানোর জন্য Section 2 অনুসরণ করবে।
-   Faculty demonstration-এর জন্য Section 10 অনুসরণ করবে।
-   Backup/restore এবং service restart command প্রয়োজন ছাড়া চালাবে না।
-   Network namespace, interface বা root-owned lease database access-এর
    জন্য `sudo` প্রয়োজন।
-   Fedora host-এর Wi-Fi, Docker এবং SELinux setting পরিবর্তন করার দরকার
    নেই।
