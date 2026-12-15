# Linux-Based DHCP Server Management and Automated System Monitoring System

> **Project Type:** Operating Systems Lab Project\
> **Platform:** Fedora Linux 44\
> **DHCP Server:** Kea DHCPv4\
> **Automation:** Bash Shell Scripts + systemd + Cron\
> **Lab Network:** `192.168.10.0/24`\
> **Team Size:** 3 Members

------------------------------------------------------------------------

## 1. Project Overview --- প্রজেক্ট পরিচিতি

এই project-এর মূল উদ্দেশ্য হলো Linux environment-এ একটি DHCP Server তৈরি
করা, network-এর client-কে automatic IP address দেওয়া, নির্দিষ্ট MAC
Address-এর জন্য নির্দিষ্ট IP reserve করা এবং পুরো DHCP system-কে
automatedভাবে monitor ও manage করা।

DHCP-এর পূর্ণরূপ **Dynamic Host Configuration Protocol**। কোনো device
network-এ যুক্ত হলে DHCP Server তাকে IP Address, Subnet Mask এবং Default
Gateway-এর মতো network configuration দিতে পারে। ফলে প্রতিটি client
computer-এ manually IP configure করতে হয় না।

এই project-এ আমরা Fedora Linux 44 ব্যবহার করেছি। আলাদা Virtual Machine বা
VirtualBox ব্যবহার না করে Linux-এর:

-   **Network Namespace** --- আলাদা/isolated network environment তৈরি
    করতে
-   **Linux Bridge** --- virtual network switch হিসেবে কাজ করতে
-   **Virtual Ethernet (veth) pair** --- server ও client namespace-এর
    মধ্যে virtual cable হিসেবে কাজ করতে
-   **Kea DHCPv4** --- DHCP Server হিসেবে কাজ করতে

ব্যবহার করেছি।

এর পাশাপাশি Bash script দিয়ে monitoring, automatic service recovery,
backup, restore এবং DHCP traffic capture implement করেছি।

### Project-এর প্রধান লক্ষ্য

1.  Linux-এ DHCP Server install ও configure করা।
2.  একটি isolated virtual network তৈরি করা।
3.  Client-কে automatic IP address দেওয়া।
4.  MAC Address অনুযায়ী fixed/reserved IP দেওয়া।
5.  DHCP service, client IP, lease, CPU, RAM ও disk monitor করা।
6.  DHCP service বন্ধ হলে automatic restart চেষ্টা করা।
7.  Cron দিয়ে নির্দিষ্ট সময় পরপর monitoring চালানো।
8.  DHCP configuration backup ও restore করা।
9.  DHCP request/reply packet capture করে network traffic বিশ্লেষণ করা।
10. Reboot-এর পরেও lab network ও DHCP service চালু থাকে কি না যাচাই করা।

------------------------------------------------------------------------

## 2. Project Architecture --- কীভাবে পুরো system কাজ করে

### Network Design

  Component               Configuration
  ----------------------- -----------------------------------
  Host Operating System   Fedora Linux 44
  DHCP Software           Kea DHCPv4
  Linux Bridge            `dhcp-br0`
  DHCP Server IP          `192.168.10.1`
  Network                 `192.168.10.0/24`
  Subnet Mask             `255.255.255.0`
  DHCP Dynamic Pool       `192.168.10.100 - 192.168.10.200`
  Reserved Client IP      `192.168.10.50`
  Reserved Client MAC     `5e:43:5e:24:22:fb`
  Default Lease Time      `600 seconds`
  Maximum Lease Time      `7200 seconds`
  Client Namespace        `dhcp-client1`
  Client Interface        `eth0`

### Architecture Diagram

``` text
                 Fedora Linux 44 Host
        ---------------------------------------
        |                                     |
        |          Kea DHCPv4 Server          |
        |             192.168.10.1            |
        |                  |                  |
        |             dhcp-br0                |
        |            Linux Bridge             |
        |                  |                  |
        |             veth-server             |
        |                  |                  |
        |           Virtual Ethernet         |
        |                  |                  |
        |             veth-client             |
        |                  |                  |
        |       Network Namespace             |
        |          dhcp-client1               |
        |                  |                  |
        |              eth0                   |
        |                  |                  |
        |       DHCP Client (dhclient)        |
        |                  |                  |
        |        Reserved IP: .50             |
        ---------------------------------------

        Monitoring:
        dhcp_monitor.sh -> Log File -> Cron

        Management:
        backup_config.sh / restore_config.sh

        Traffic Analysis:
        traffic_monitor.sh -> PCAP File
```

### Architecture সহজভাবে

1.  Fedora host-এর মধ্যে `dhcp-br0` নামে একটি Linux Bridge তৈরি করা
    হয়েছে।
2.  Bridge-টি virtual switch-এর মতো কাজ করে।
3.  `veth-server` ও `veth-client` একটি virtual Ethernet pair।
4.  `veth-server` bridge-এর সঙ্গে যুক্ত।
5.  অন্য প্রান্ত `veth-client`-কে `dhcp-client1` namespace-এর ভিতরে রাখা
    হয়েছে এবং client interface-এর নাম `eth0` করা হয়েছে।
6.  Kea DHCP Server `dhcp-br0` interface-এ DHCP request শোনে।
7.  Client `dhclient` দিয়ে DHCP request পাঠায়।
8.  Kea configured pool অথবা MAC reservation অনুযায়ী IP address দেয়।

**মনে রাখবে:** `dhcp-br0` এবং `dhcp-client1` হলো lab-এর internal virtual
network। এটি তোমার Wi-Fi interface বা home/office router-এর DHCP
configuration পরিবর্তন করার জন্য তৈরি করা হয়নি।

------------------------------------------------------------------------

## 3. DHCP কীভাবে IP Address দেয়?

DHCP-এর সাধারণ চারটি ধাপকে **DORA** বলা হয়।

  ধাপ   Packet     অর্থ
  ----- ---------- ------------------------------------------------
  1     Discover   Client DHCP Server খুঁজে broadcast request পাঠায়
  2     Offer      Server একটি IP offer করে
  3     Request    Client offered IP নিতে request করে
  4     ACK        Server IP assignment নিশ্চিত করে

### এই project-এর test output

``` text
Listening on LPF/eth0/5e:43:5e:24:22:fb
DHCPOFFER of 192.168.10.50 from 192.168.10.1
DHCPACK of 192.168.10.50 from 192.168.10.1
bound to 192.168.10.50
```

এর অর্থ:

-   `Listening on LPF/eth0` --- client `eth0` interface-এ DHCP
    response-এর জন্য অপেক্ষা করছে।
-   `DHCPOFFER` --- server `192.168.10.50` offer করেছে।
-   `DHCPACK` --- server ওই IP assignment নিশ্চিত করেছে।
-   `bound to` --- client IP address গ্রহণ করেছে।

### Dynamic IP Pool ও Reservation

Dynamic pool হলো এমন IP range যেখান থেকে সাধারণ client-দের IP দেওয়া হয়।

এই project-এ:

``` text
192.168.10.100 - 192.168.10.200
```

কিন্তু নির্দিষ্ট MAC Address-এর জন্য:

``` text
MAC: 5e:43:5e:24:22:fb
IP : 192.168.10.50
```

reserve করা হয়েছে। তাই ওই MAC Address-এর client DHCP request করলে
reserved IP `192.168.10.50` পায়। Reserved IP dynamic pool-এর বাইরে রাখা
হয়েছে।

------------------------------------------------------------------------

## 4. Kea DHCP Server Configuration

মূল configuration file:

``` text
/etc/kea/kea-dhcp4.conf
```

এই project-এ গুরুত্বপূর্ণ configuration:

``` json
{
  "Dhcp4": {
    "interfaces-config": {
      "interfaces": [ "dhcp-br0" ]
    },
    "lease-database": {
      "type": "memfile",
      "persist": true,
      "name": "/var/lib/kea/kea-leases4.csv"
    },
    "valid-lifetime": 600,
    "max-valid-lifetime": 7200,
    "subnet4": [
      {
        "id": 1,
        "subnet": "192.168.10.0/24",
        "pools": [
          { "pool": "192.168.10.100 - 192.168.10.200" }
        ],
        "reservations": [
          {
            "hw-address": "5e:43:5e:24:22:fb",
            "ip-address": "192.168.10.50"
          }
        ],
        "option-data": [
          { "name": "subnet-mask", "data": "255.255.255.0" },
          { "name": "routers", "data": "192.168.10.1" }
        ]
      }
    ],
    "loggers": [
      {
        "name": "kea-dhcp4",
        "output_options": [
          { "output": "/var/log/kea/kea-dhcp4.log" }
        ],
        "severity": "INFO"
      }
    ]
  }
}
```

### Configuration-এর ব্যাখ্যা

-   `interfaces`: Kea কোন interface-এ DHCP request শুনবে।
-   `lease-database`: DHCP lease কোথায় save হবে।
-   `persist: true`: lease database persistent রাখবে।
-   `valid-lifetime: 600`: default lease lifetime 600 seconds।
-   `max-valid-lifetime: 7200`: maximum lease lifetime 7200 seconds।
-   `subnet`: lab network।
-   `pools`: dynamic IP range।
-   `reservations`: MAC address-এর সঙ্গে fixed IP mapping।
-   `subnet-mask`: client-এর subnet mask।
-   `routers`: client-কে দেওয়া router/default gateway option।

**Configuration দেখার command:**

``` bash
sudo cat /etc/kea/kea-dhcp4.conf
```

**Configuration syntax validate:**

``` bash
sudo kea-dhcp4 -t /etc/kea/kea-dhcp4.conf
```

**DHCP service status:**

``` bash
sudo systemctl status kea-dhcp4 --no-pager
```

**Service restart:**

``` bash
sudo systemctl restart kea-dhcp4
```

**Lease database দেখো:**

``` bash
sudo cat /var/lib/kea/kea-leases4.csv
```

------------------------------------------------------------------------

## 5. Project Folder Structure

``` text
dhcp-monitoring/
├── backups/
│   ├── kea-before-restore-*.conf
│   ├── kea-dhcp4-*.conf
│   └── kea-dhcp4.conf.original
├── client/
├── config/
├── docs/
│   └── environment.txt
├── logs/
│   ├── dhcp_monitor.log
│   └── dhcp-traffic-*.pcap
├── scripts/
│   ├── backup_config.sh
│   ├── dhcp_monitor.sh
│   ├── dhcp_monitor.sh.save
│   ├── restore_config.sh
│   ├── setup_network.sh
│   └── traffic_monitor.sh
└── server/
```

### Folder-এর কাজ

  Folder/File            কাজ
  ---------------------- ----------------------------------------------
  `server/`              Server-related project files রাখার directory
  `client/`              Client-related project files রাখার directory
  `config/`              Project configuration রাখার directory
  `scripts/`             Automation ও management scripts
  `logs/`                Monitoring log ও packet capture
  `backups/`             Kea configuration backup
  `docs/`                Environment ও project documentation
  `setup_network.sh`     Bridge, namespace ও virtual cable setup
  `dhcp_monitor.sh`      DHCP ও system monitoring
  `backup_config.sh`     Configuration backup
  `restore_config.sh`    Backup থেকে configuration restore
  `traffic_monitor.sh`   DHCP packet capture

`dhcp_monitor.sh.save` একটি অতিরিক্ত save file। এটি active monitoring
script নয়; active script হলো `dhcp_monitor.sh`।

------------------------------------------------------------------------

## 6. Project Scripts --- প্রতিটি Script-এর কাজ

### 6.1 `setup_network.sh`

Path:

``` text
scripts/setup_network.sh
```

কাজ:

-   `dhcp-client1` namespace না থাকলে তৈরি করে।
-   `dhcp-br0` bridge না থাকলে তৈরি করে।
-   Bridge-এ `192.168.10.1/24` assign করে।
-   `veth-server` ও `veth-client` virtual cable তৈরি করে।
-   Client end-কে namespace-এ move করে।
-   Client interface-কে `eth0` নাম দেয়।
-   Client MAC address fixed করে।
-   Interface ও loopback up করে।

Run:

``` bash
sudo /home/atif/Projects/dhcp-monitoring/scripts/setup_network.sh
```

Network check:

``` bash
ip -br addr show dhcp-br0
```

Namespace check:

``` bash
sudo ip netns list
```

Client interface check:

``` bash
sudo ip netns exec dhcp-client1 ip -br addr
```

### 6.2 `dhcp_monitor.sh`

Path:

``` text
scripts/dhcp_monitor.sh
```

এটি project-এর automated monitoring script।

এটি:

1.  Kea DHCP service running কি না দেখে।
2.  Service বন্ধ থাকলে restart করার চেষ্টা করে।
3.  DHCP client-এর IP address দেখায়।
4.  Kea lease database থেকে state `0`-এর unique IP/MAC entry গুনে।
5.  Disk usage percentage দেখায়।
6.  `mpstat` দিয়ে CPU usage হিসাব করে।
7.  `free -h` দিয়ে RAM usage দেখায়।
8.  Disk-এর used ও total size দেখায়।
9.  Output terminal-এ দেখায় এবং log file-এ append করে।

Run:

``` bash
sudo /home/atif/Projects/dhcp-monitoring/scripts/dhcp_monitor.sh
```

Log দেখো:

``` bash
sudo tail -30 ~/Projects/dhcp-monitoring/logs/dhcp_monitor.log
```

পুরো log দেখতে:

``` bash
sudo less ~/Projects/dhcp-monitoring/logs/dhcp_monitor.log
```

### Monitoring output কী বোঝায়?

Project test-এ পাওয়া একটি output:

``` text
[1] DHCP Service Status
STATUS: RUNNING

[2] DHCP Client IP Address
Client IP: 192.168.10.50/24

[3] Active DHCP Lease Count
Lease Count: 3

[4] Disk Usage
Disk Usage: 22%

[5] CPU Usage
CPU Usage: 4.33%

[6] RAM Usage
RAM Used: 3.7Gi / 15Gi

[7] Disk Usage
Disk Used: 103G / 475G
```

ব্যাখ্যা:

-   `STATUS: RUNNING`: Kea service active।
-   `Client IP`: namespace-এর client interface-এ পাওয়া IP।
-   `Lease Count: 3`: script-এর filter অনুযায়ী lease database-এ state `0`
    থাকা unique IP/MAC entry-এর সংখ্যা। এটি বাস্তব সময়ে connected physical
    client-এর নিশ্চিত সংখ্যা নয়।
-   `Disk Usage: 22%`: root filesystem-এর ব্যবহৃত শতাংশ।
-   `CPU Usage`: `mpstat`-এর idle percentage থেকে `100 - idle` করে হিসাব
    করা।
-   `RAM Used`: system-এর ব্যবহৃত ও total RAM।
-   `Disk Used`: root filesystem-এর used ও total storage।

**Note:** আগের script-এ disk usage দুইবার দেখানো হয়েছে---একবার
percentage, আরেকবার used/total size। Documentation-এ দুটো output ব্যাখ্যা
করা হয়েছে; চাইলে পরে script clean করে একটি combined disk section করা
যাবে।

### 6.3 `backup_config.sh`

Path:

``` text
scripts/backup_config.sh
```

কাজ:

-   বর্তমান `/etc/kea/kea-dhcp4.conf`-এর backup তৈরি করে।
-   Backup `backups/` folder-এ timestamp-সহ save করে।
-   ভুল configuration edit বা file নষ্ট হলে আগের configuration ফেরত আনার
    সুযোগ দেয়।

Run:

``` bash
sudo /home/atif/Projects/dhcp-monitoring/scripts/backup_config.sh
```

Backup list:

``` bash
ls -lh ~/Projects/dhcp-monitoring/backups/
```

### 6.4 `restore_config.sh`

Path:

``` text
scripts/restore_config.sh
```

কাজ:

-   সর্বশেষ backup খুঁজে বের করে।
-   `kea-dhcp4 -t` দিয়ে backup configuration validate করে।
-   বর্তমান configuration-এর আরেকটি safety backup রাখে।
-   Backup configuration restore করে।
-   Kea service restart করে।
-   Service active হয়েছে কি না check করে।

Run:

``` bash
sudo /home/atif/Projects/dhcp-monitoring/scripts/restore_config.sh
```

Backup restore করার আগে নিশ্চিত হও যে সঠিক backup file আছে।

### 6.5 `traffic_monitor.sh`

Path:

``` text
scripts/traffic_monitor.sh
```

কাজ:

-   `dhcp-br0` interface-এ DHCP traffic capture করে।
-   UDP port 67 ও 68 filter ব্যবহার করে।
-   30 seconds capture করে timestamp-সহ `.pcap` file save করে।

Run:

``` bash
sudo /home/atif/Projects/dhcp-monitoring/scripts/traffic_monitor.sh
```

Capture file list:

``` bash
ls -lh ~/Projects/dhcp-monitoring/logs/*.pcap
```

একটি নির্দিষ্ট capture file terminal-এ পড়তে:

``` bash
sudo tcpdump -nn -r ~/Projects/dhcp-monitoring/logs/FILE_NAME.pcap
```

`FILE_NAME.pcap`-এর জায়গায় `ls` output থেকে সঠিক filename বসাতে হবে।

Capture-এর সময় client থেকে DHCP request পাঠালে Discover/Request এবং
server-এর Offer/ACK response দেখা যায়।

------------------------------------------------------------------------

## 7. Cron Automation --- প্রতি মিনিটে Monitoring

Cron হলো Linux-এর job scheduler। এটি নির্দিষ্ট সময় অনুযায়ী command বা
script execute করে।

এই project-এ root user's crontab-এ নিচের entry configure করা হয়েছে:

``` cron
* * * * * /home/atif/Projects/dhcp-monitoring/scripts/dhcp_monitor.sh
```

এর অর্থ প্রতি মিনিটে monitoring script execute হবে।

Root crontab দেখতে:

``` bash
sudo crontab -l
```

Cron service status:

``` bash
sudo systemctl status crond --no-pager
```

Cron service চালু করতে:

``` bash
sudo systemctl enable --now crond
```

Cron execution log দেখতে:

``` bash
sudo grep -E 'CROND|dhcp_monitor' /var/log/cron | tail -20
```

Project test-এ পাওয়া execution evidence:

``` text
CROND[6306]: (root) CMDEND (/home/atif/Projects/dhcp-monitoring/scripts/dhcp_monitor.sh)
```

এটি দেখায় Cron job command execute করে শেষ করেছে। `CMDOUT` line-গুলো
script-এর output log-এ পাঠানো হয়েছে।

------------------------------------------------------------------------

## 8. Automatic Startup After Reboot

Project-এর network setup ও Kea DHCP service systemd service dependency
দিয়ে configure করা হয়েছে।

গুরুত্বপূর্ণ service:

``` text
dhcp-lab-network.service
kea-dhcp4.service
dhcp-lab-client.service
crond.service
```

Service enabled কি না:

``` bash
sudo systemctl is-enabled dhcp-lab-network.service kea-dhcp4.service dhcp-lab-client.service
```

Service status:

``` bash
sudo systemctl is-active dhcp-lab-network.service kea-dhcp4.service dhcp-lab-client.service crond
```

Reboot test-এর পরে project-এ যাচাই করা হয়েছে:

``` bash
sudo ip -br addr show dhcp-br0
sudo systemctl status kea-dhcp4 --no-pager
sudo ip netns list
sudo ip netns exec dhcp-client1 ip -4 addr show eth0
sudo ip netns exec dhcp-client1 ping -c 4 192.168.10.1
```

Test evidence:

-   `dhcp-br0` UP এবং `192.168.10.1/24` ছিল।
-   `kea-dhcp4` active (running) ছিল।
-   `dhcp-client1` namespace পাওয়া গেছে।
-   Client `eth0`-তে `192.168.10.50/24` ছিল।
-   Server IP `192.168.10.1`-এ ping-এর 4টি packet-ই সফল হয়েছিল।

এটি reboot-এর পর network ও DHCP configuration পুনরায় চালু হওয়ার প্রমাণ।

------------------------------------------------------------------------

## 9. Testing & Verification --- Faculty-এর সামনে কী দেখাবে

নিচের demonstration sequence অনুসরণ করলে project সহজে বোঝানো যাবে।

### Test 1: Network Bridge

``` bash
ip -br addr show dhcp-br0
```

Expected:

``` text
dhcp-br0 UP 192.168.10.1/24
```

### Test 2: Namespace

``` bash
sudo ip netns list
```

Expected:

``` text
dhcp-client1
```

### Test 3: DHCP Server

``` bash
sudo systemctl is-active kea-dhcp4
```

Expected:

``` text
active
```

### Test 4: Client IP

``` bash
sudo ip netns exec dhcp-client1 ip -4 addr show eth0
```

Expected address:

``` text
192.168.10.50/24
```

### Test 5: Client-to-Server Connectivity

``` bash
sudo ip netns exec dhcp-client1 ping -c 4 192.168.10.1
```

Project test-এ 4 packets transmitted, 4 received, 0% packet loss পাওয়া
গেছে।

### Test 6: Monitoring

``` bash
sudo ~/Projects/dhcp-monitoring/scripts/dhcp_monitor.sh
```

Expected sections: DHCP service, client IP, lease count, disk, CPU ও
RAM।

### Test 7: Cron

``` bash
sudo crontab -l
sudo grep -E 'CROND|dhcp_monitor' /var/log/cron | tail -20
```

প্রতি মিনিটে job execution evidence দেখাও।

### Test 8: DHCP Traffic Capture

``` bash
sudo ~/Projects/dhcp-monitoring/scripts/traffic_monitor.sh
```

তারপর capture file list ও packet read command দিয়ে DHCP request/reply
দেখাও।

### Test 9: Backup & Restore

``` bash
ls -lh ~/Projects/dhcp-monitoring/backups/
sudo ~/Projects/dhcp-monitoring/scripts/backup_config.sh
sudo ~/Projects/dhcp-monitoring/scripts/restore_config.sh
```

আগের test-এ restore script সফলভাবে configuration restore ও service
restart করেছে।

------------------------------------------------------------------------

## 10. Team Work Distribution --- ৩ জনের সমান দায়িত্ব

তিনজন সদস্যের contribution-কে তিনটি core module-এ ভাগ করা হয়েছে। প্রত্যেক
সদস্য নিজের module-এর design, implementation, testing এবং presentation-এ
সমান দায়িত্ব পালন করবে।

### Member 1 --- Network Infrastructure & DHCP Server Management

**Responsibilities:**

-   Fedora Linux environment ও প্রয়োজনীয় package setup।
-   Linux Bridge তৈরি ও configure।
-   Network Namespace তৈরি।
-   veth pair configure করা।
-   Kea DHCPv4 install ও configure।
-   DHCP subnet, pool, lease time, gateway option configure।
-   DHCP server service ও boot dependency setup।
-   Network ও server-side testing।

**Faculty-কে কী বুঝাবে:**

"আমাদের project-এর foundation হলো isolated Linux network। আমরা Linux
Bridge-কে virtual switch হিসেবে ব্যবহার করেছি এবং Network Namespace-এর
মধ্যে client তৈরি করেছি। Kea DHCP Server bridge interface-এ listen করে
এবং configured subnet ও pool অনুযায়ী client-কে IP দেয়।"

### Member 2 --- DHCP Client, IP Reservation & Traffic Analysis

**Responsibilities:**

-   Namespace-এর client interface configure।
-   DHCP client দিয়ে automatic IP acquisition।
-   MAC-based reservation implement ও verify।
-   DHCP DORA process explain।
-   Client-to-server ping test।
-   `tcpdump` দিয়ে DHCP packet capture।
-   Reboot-এর পর client IP ও connectivity verify।

**Faculty-কে কী বুঝাবে:**

"আমরা client-এর MAC Address নির্দিষ্ট করে `192.168.10.50` IP reserve
করেছি। Client DHCP request পাঠালে Kea server MAC match করে reserved IP
দেয়। এরপর আমরা ping এবং tcpdump দিয়ে communication ও DHCP packet
exchange verify করেছি।"

### Member 3 --- Monitoring, Automation, Backup & Recovery

**Responsibilities:**

-   Bash monitoring script তৈরি।
-   DHCP service health check।
-   Service বন্ধ হলে automatic restart attempt।
-   Client IP ও lease database monitoring।
-   CPU, RAM ও disk usage monitoring।
-   Log file generation।
-   Cron-based scheduled execution।
-   Configuration backup ও restore।
-   Monitoring এবং recovery testing।

**Faculty-কে কী বুঝাবে:**

"আমরা Bash script দিয়ে DHCP server ও system resources monitor করেছি।
Cron প্রতি মিনিটে script execute করে। DHCP service বন্ধ পাওয়া গেলে script
restart করার চেষ্টা করে। পাশাপাশি configuration backup ও restore এবং
monitoring log implement করেছি।"

### Team Presentation Rule

-   প্রত্যেক সদস্য নিজের module-এর architecture, code ও test output ব্যাখ্যা
    করবে।
-   অন্য দুই সদস্যও পুরো project-এর overall flow জানবে।
-   একজনের কাজকে অন্যজনের কাজ হিসেবে উপস্থাপন করবে না।
-   সবাই project-এর end-to-end DORA process ও architecture বুঝে রাখবে।

------------------------------------------------------------------------

## 11. Faculty-এর সম্ভাব্য প্রশ্ন ও সহজ উত্তর

**Q1. DHCP কী?**

DHCP হলো Dynamic Host Configuration Protocol। এটি network client-কে
automatic IP configuration দেয়।

**Q2. Kea DHCP কেন ব্যবহার করেছেন?**

Kea হলো DHCP server software। আমরা Kea DHCPv4 ব্যবহার করে subnet, pool,
lease time এবং MAC-based reservation configure করেছি।

**Q3. Network Namespace কী?**

Linux Network Namespace আলাদা network environment তৈরি করে। এই project-এ
এটি দিয়ে host-এর ভিতরেই isolated client তৈরি করেছি।

**Q4. Linux Bridge কেন ব্যবহার করেছেন?**

Bridge virtual switch-এর মতো কাজ করে। এটি server-side virtual interface
এবং client-এর veth connection যুক্ত করে।

**Q5. veth pair কী?**

এটি এক জোড়া virtual Ethernet interface। এক প্রান্তে packet পাঠালে অন্য
প্রান্তে পাওয়া যায়। এখানে এটি bridge ও client namespace-এর মধ্যে virtual
cable হিসেবে কাজ করে।

**Q6. DORA কী?**

Discover, Offer, Request, Acknowledge---DHCP address allocation-এর চারটি
ধাপ।

**Q7. MAC reservation কেন?**

একটি নির্দিষ্ট MAC Address-এর client-কে বারবার একই reserved IP দেওয়ার জন্য।

**Q8. Cron কী?**

Cron হলো Linux job scheduler। এটি নির্দিষ্ট schedule অনুযায়ী script চালায়।
আমাদের project-এ প্রতি মিনিটে monitoring script চালায়।

**Q9. DHCP service বন্ধ হলে কী হবে?**

Monitoring script service active কি না check করে। বন্ধ পেলে restart করার
চেষ্টা করে এবং success বা failure log করে।

**Q10. Backup ও Restore কেন দরকার?**

Configuration ভুল হলে বা নষ্ট হলে আগের working configuration ফিরিয়ে আনার
জন্য।

**Q11. tcpdump কেন ব্যবহার করেছেন?**

DHCP request ও response packet capture এবং network communication verify
করার জন্য।

**Q12. VirtualBox ব্যবহার করেননি কেন?**

আমরা Fedora Linux-এর native Network Namespace, Bridge ও veth ব্যবহার করে
isolated lab তৈরি করেছি। এতে আলাদা VM ছাড়াই একই host-এর ভিতরে
client-server network test করা যায়।

**Q13. এই project-এর limitation কী?**

বর্তমান implementation একটি isolated lab এবং configured client নিয়ে
পরীক্ষা করা হয়েছে। এটি production network-এর পূর্ণ security, multi-client
load, high availability বা internet routing implementation নয়। Lease
count script-এর CSV state filter-এর ভিত্তিতে হিসাব করা হয়।

**Q14. Project-এর মূল achievement কী?**

আমরা Linux-এ DHCP server configure করে automatic IP allocation, MAC
reservation, reboot persistence, monitoring, scheduled automation,
backup/restore এবং packet capture demonstrate করেছি।

------------------------------------------------------------------------

## 12. Important Commands --- Quick Reference

  ------------------------------------------------------------------------------------------------------
  কাজ                                 Command
  ----------------------------------- ------------------------------------------------------------------
  Project directory                   `cd ~/Projects/dhcp-monitoring`

  Folder structure                    `tree -L 3`

  Bridge status                       `ip -br addr show dhcp-br0`

  Namespace list                      `sudo ip netns list`

  Client IP                           `sudo ip netns exec dhcp-client1 ip -4 addr show eth0`

  DHCP service                        `sudo systemctl status kea-dhcp4 --no-pager`

  DHCP config                         `sudo cat /etc/kea/kea-dhcp4.conf`

  Lease database                      `sudo cat /var/lib/kea/kea-leases4.csv`

  Run monitor                         `sudo ~/Projects/dhcp-monitoring/scripts/dhcp_monitor.sh`

  Monitor log                         `sudo tail -30 ~/Projects/dhcp-monitoring/logs/dhcp_monitor.log`

  Cron schedule                       `sudo crontab -l`

  Cron execution log                  `sudo grep -E 'CROND\|dhcp_monitor' /var/log/cron \| tail -20`

  Backup list                         `ls -lh ~/Projects/dhcp-monitoring/backups/`

  PCAP list                           `ls -lh ~/Projects/dhcp-monitoring/logs/*.pcap`

  Script syntax check                 `bash -n scripts/dhcp_monitor.sh`
  ------------------------------------------------------------------------------------------------------

------------------------------------------------------------------------

## 13. Project Conclusion --- উপসংহার

এই project-এ আমরা Fedora Linux 44 environment-এ Kea DHCPv4 ব্যবহার করে
একটি isolated DHCP server-client network তৈরি করেছি। Linux Bridge,
Network Namespace এবং veth pair দিয়ে virtual network তৈরি করে client-এর
automatic IP allocation ও MAC-based reservation test করেছি।

পরবর্তীতে Bash script, systemd এবং Cron ব্যবহার করে DHCP service
monitoring, automatic restart attempt, system resource monitoring, log
generation, configuration backup ও restore implement করেছি। `tcpdump`
দিয়ে DHCP traffic capture করেছি এবং reboot-এর পর network, DHCP service ও
client connectivity পুনরায় verify করেছি।

এই project-এর মাধ্যমে Linux networking, DHCP protocol, shell scripting,
systemd service management, Cron automation, network troubleshooting এবং
system monitoring সম্পর্কে practical experience অর্জন করা হয়েছে।

**Final project outcome:** একটি functional Linux-based DHCP lab with
automated monitoring and configuration management.

------------------------------------------------------------------------

## 14. Final Demonstration Flow --- Faculty-এর সামনে ক্রমানুসারে

1.  Project overview ও architecture diagram explain করো।
2.  `tree -L 3` দিয়ে folder structure দেখাও।
3.  `ip -br addr show dhcp-br0` দিয়ে bridge দেখাও।
4.  `ip netns list` দিয়ে client namespace দেখাও।
5.  Kea service active দেখাও।
6.  Client IP `192.168.10.50` দেখাও।
7.  Ping test দেখাও।
8.  Monitoring script run করে output explain করো।
9.  Cron schedule ও execution log দেখাও।
10. Backup ও restore script explain করো।
11. PCAP capture থেকে DHCP request/reply দেখাও।
12. Reboot persistence test-এর recorded output explain করো।
13. তিনজন সদস্য নিজ নিজ module-এর contribution উপস্থাপন করবে।

**Presentation tip:** শুধু command run করলেই হবে না---প্রতিটি command কেন
চালাচ্ছ, output-এর অর্থ কী, এবং project-এর কোন module-এর সঙ্গে এটি সম্পর্কিত,
সেটিও faculty-কে বুঝিয়ে বলবে।
