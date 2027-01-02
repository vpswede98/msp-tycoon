# Note checks

What was checked for the reality notes in `data/notes/`, where and when. This file is
the verification log for contributors and reviewers. Nothing in it is shown in the game,
and `data/notes/` holds no fields about checking. `tests/test_player_text.gd` fails if
that changes.

Rule: a command or claim that cannot be confirmed on the official page is left out of
the game and listed under "Left out" below.

## Checked on 2026-12-22

How: the pages themselves were opened, not search results. The Linux pages were
downloaded and read. The Cisco pages were read through a fetch tool that returns
passages from the page, so quotes are short. A raw download of cisco.com was not
possible. If that is not good enough, the Cisco rows need one more pass by hand.

### Linux (man7.org, kernel.org)

| Command | Note | Result | Page |
| --- | --- | --- | --- |
| `ip link show` | cable_snap | Confirmed | man8/ip-link.8.html |
| `ethtool eth0` | cable_snap | Confirmed: "prints current settings of the specified device". The claim that it shows speed, duplex and link was not on the page and was removed | man8/ethtool.8.html |
| `ping -c 4 192.168.1.20` | ping | Confirmed: `-c count`, summary at the end. "Keeps going until you stop it" is only implied and was removed | man8/ping.8.html |
| `ping -c 50 -O 192.168.1.20` | ping | Confirmed on 2026-12-24 (page of iputils 20250605): `-c count`; one second between packets unless `-i` says otherwise; a summary with packet loss when it is stopped with SIGINT, which is Ctrl+C; `-O` reports an outstanding reply before the next packet. Not on the page, and not claimed: that it runs until it is stopped without `-c`, that the loss is in per cent, what is printed for a missing reply without `-O` | man8/ping.8.html |
| `ping /n 50` (Windows) | ping | Confirmed on 2026-12-24 (page updated 2026-02-16): `/n <count>`, four when it is left out. The Microsoft page writes `/n` in the reality note; in the in-game PC prompt we also want `-n` accepted alongside `/n` and `-c` because Windows users type both (see Issue #1) | learn.microsoft.com, windows-server/administration/windows-commands/ping |
| `ip route show` | ping, router_ports | Confirmed: lists the routing table. "Including the default gateway" removed | man8/ip-route.8.html |
| `ip neigh show` | ping | Confirmed: neighbour table, also called the ARP table | man8/ip-neighbour.8.html |
| `ip address add 192.168.1.1/24 dev eth0` (and the two like it) | router_ports, static_address | Confirmed: form, prefix length | man8/ip-address.8.html |
| `ip link set eth0 up` | router_ports, static_address | Confirmed | man8/ip-link.8.html, man8/ip.8.html |
| `sysctl -w net.ipv4.ip_forward=1` | router_ports | Confirmed in two parts: `-w` and `variable=value` on the sysctl page; `ip_forward`, "Forward Packets between interfaces", default 0, under `/proc/sys/net/ipv4/` on kernel.org. The exact dotted key is not printed on either page; it follows from "parameters are those listed under /proc/sys/" | man8/sysctl.8.html, kernel.org networking/ip-sysctl.html |
| `ip route add default via 192.168.1.1 dev eth0` | static_address | Confirmed, word for word in the examples | man8/ip-route.8.html |
| `ip address show dev eth0` | static_address | Confirmed, word for word in the examples | man8/ip-address.8.html |

### Cisco (www.cisco.com)

| Command | Note | Result | Page |
| --- | --- | --- | --- |
| `show interfaces` | cable_snap | Confirmed: status, duplex, error counters. Speed in the output was not quoted; the note now says "use it to check" speed and duplex, which the Catalyst 2960-X reference says | ios-xml/ios/interface/command/ir-cr-book/ir-s4.html |
| `show ip interface brief` | cable_snap, ping, router_ports, static_address | Confirmed | E-Learning/.../cmdrefs/show_ip_interface.htm |
| `speed auto`, `duplex auto`, `mdix auto` | cable_snap | Confirmed, including "set speed and duplex to auto" for auto-MDIX | catalyst2960x/software/15-2_7_e/.../interface_and_hardware_commands.html |
| `ping 192.168.1.20` | ping | Confirmed: five by default, `!`, `.`, `U`, success rate | support/docs/.../12778-ping-traceroute.html |
| `show ip route` | ping, router_ports | Confirmed: routing table, `C - connected` | E-Learning/.../cmdrefs/show_ip_route.htm |
| `show ip arp` | ping | Confirmed: "ARP cache". Note wording changed from "neighbours" | ios-xml/ios/ipaddr/command/ipaddr-cr-book/ipaddr-r1.html |
| `enable`, `configure terminal` | router_ports, static_address | Confirmed | routers/ios/config/17-x/ip-addressing/.../m_config-ipv4-addr-0.html |
| `interface FastEthernet0/0`, `0/1` | router_ports, static_address | The form `interface type number` is confirmed. This exact port name was not read on a page | same |
| `ip address 192.168.1.1 255.255.255.0` | router_ports, static_address | Confirmed: `ip address ip-address mask` | same |
| `no shutdown` | router_ports, static_address | Confirmed: "Enables the interface". "Shut down by default" was only shown for one router family; the notes now say "on many Cisco routers" | same, and routers/access/1900/.../routconf.html |
| `ip route 0.0.0.0 0.0.0.0 10.0.0.254` | router_ports | Confirmed (form and example) | support/docs/ip/routing-information-protocol-rip/16448-default.html |
| `ip default-gateway 192.168.1.1` | static_address | Confirmed: global configuration, only when IP routing is disabled | ipaddr-cr-book/ipaddr-i1.html, 16448-default.html |

## Checked on 2026-12-22, second round (getting online)

For the notes `getting_online`, `public_private`, `nat` and `dns`. How: each page was
opened through a fetch tool that answers with passages quoted from the page, as in the
first round. No page was downloaded raw this time, the Linux ones included.

### Cisco (www.cisco.com)

| Command | Note | Result | Page |
| --- | --- | --- | --- |
| `ip address dhcp` | getting_online | Confirmed: interface configuration mode, "Acquires an IP address on an interface from DHCP" | td/docs/ios-xml/ios/ipaddr_dhcp/configuration/15-mt/dhcp-15-mt-book/config-dhcp-client.html |
| `configure terminal`, `interface FastEthernet0/1`, `ip address 203.0.113.58 255.255.255.0`, `ip route 0.0.0.0 0.0.0.0 203.0.113.1`, `show ip interface brief` | getting_online, public_private, nat | Forms confirmed in the first round (see above). Only the addresses are new. The exact port name was again not read on a page | first-round pages |
| `ip nat inside`, `ip nat outside` | nat | Confirmed: "Defines Ethernet 0 with an IP address and as a NAT inside interface", and the same for outside | support/docs/ip/network-address-translation-nat/13772-12.html |
| `access-list 7 permit 192.168.1.0 0.0.0.255` | nat | Form confirmed from `access-list 7 permit 10.10.10.0 0.0.0.31` ("permits packets with source addresses ranging from 10.10.10.0 through 10.10.10.31"). Our network and wildcard mask are our own arithmetic | same |
| `ip nat inside source list 7 interface FastEthernet0/1 overload` | nat | Confirmed as `ip nat inside source list 7 interface serial 0 overload`: "configures NAT to overload on the address that is assigned to the serial 0 interface". The page has it in running text, not in a listing. The port name is ours. "Keeps them apart by TCP or UDP port numbers" is on the page | same |
| `show ip nat translations` | nat | Confirmed: used "to verify that the translation does exist in the translation table". The columns are not explained on either page; the note only says it shows the table | 13772-12.html and support/docs/ip/network-address-translation-nat/8605-13.html |
| `ip name-server 198.51.100.53` | dns | Confirmed: `ip name-server server-address1 [server-address2 ... server-address6]`, "one or more hosts (up to six)" | td/docs/ios-xml/ios/ipaddr_dns/configuration/15-mt/dns-15-mt-book/dns-config-dns.html |
| `ip domain lookup` | dns | Confirmed with a space, not a hyphen: "Enables DNS-based address translation", "DNS is enabled by default. Use this command if DNS has been disabled" | same |

### Linux (man7.org, netfilter.org)

| Command | Note | Result | Page |
| --- | --- | --- | --- |
| `ip address add 203.0.113.58/24 dev eth0`, `ip route add default via 203.0.113.1 dev eth0`, `ip address show dev eth0` | getting_online, public_private | Forms confirmed in the first round. Only the addresses are new | first-round pages |
| `add table nat`, `add chain nat postrouting { type nat hook postrouting priority srcnat; }`, `add rule nat postrouting oif eth0 masquerade` | nat | Confirmed, word for word in the example of the NAT statements. "masquerade ... always uses the outgoing interface's IP address", "makes sense only in postrouting". The page prints the lines without the word `nft` in front, and so does the note | www.netfilter.org/projects/nftables/manpage.html |
| `nameserver 198.51.100.53` (a line in /etc/resolv.conf) | dns | Confirmed: "Internet address of a name server that the resolver should query", "Up to MAXNS (currently 3)" | man5/resolv.conf.5.html |
| `resolvectl query stadsnat.example` | dns | Confirmed as `resolvectl query www.0pointer.net`: "Resolve domain names, as well as IPv4 and IPv6 addresses", through the systemd-resolved service | man1/resolvectl.1.html |

### RFCs (www.rfc-editor.org)

| Claim | Note | Result | Page |
| --- | --- | --- | --- |
| The three private ranges | public_private | Confirmed: 10/8, 172.16/12, 192.168/16 with first and last address | rfc/rfc1918.html, section 3 |
| ISPs are expected to filter private addresses | public_private | Confirmed in two parts: routers of ISPs "are expected to be configured to reject (filter out) routing information about private networks", and "packets with private source or destination addresses should not be forwarded across such links". The RFC says "expected" and "should", so the note says "expected", not "always" | same |
| The game's public addresses are ranges set aside for examples | getting_online, public_private | Confirmed: 192.0.2.0/24, 198.51.100.0/24, 203.0.113.0/24 | rfc/rfc5737.html |
| `.example` is kept free for examples | public_private, dns | Confirmed: ".example is recommended for use in documentation or as examples" | rfc/rfc2606.html |

## Checked on 2026-12-22, third round (the first customer)

For the notes `dhcp`, `firewall`, `port_forward`, `vps`, `server_space` and `invoice`.
How: the Linux, QEMU, libvirt, dnsmasq, nftables and RFC pages were downloaded and read as
text. The Cisco, Netgear, TP-Link, SUSE, KVM, EU and riksdagen.se pages were read through
the fetch tool, which answers with passages from the page. Addresses, port names and
machine names in the commands are ours. "Form" means the parts are on the page but the
complete line is put together by us.

### Cisco (www.cisco.com)

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `ip dhcp excluded-address`, `ip dhcp pool`, `network`, `default-router`, `dns-server` | dhcp | Confirmed, syntax and examples. The router's own interface address "is automatically excluded" | td/docs/ios-xml/ios/ipaddr_dhcp/configuration/15-mt/dhcp-15-mt-book/config-dhcp-server.html |
| Pings an address twice before lending it; one-day lease | dhcp | Confirmed: "By default, the DHCP server pings a pool address twice", "The default is a one-day lease" | same |
| `show ip dhcp binding`, `show ip dhcp conflict` | dhcp | Confirmed | same |
| `access-list 102 permit tcp any host 203.0.113.58 eq 80` | firewall | Form confirmed from `access-list 102 permit tcp any host 172.18.1.2 eq 25` | td/docs/ios-xml/ios/sec_data_acl/configuration/15-sy/sec-data-acl-15-sy-book/sec-create-ip-apply.html |
| Stops at the first match; hidden "deny" at the end | firewall | Confirmed: "stops testing conditions after it encounters the first match", "implicit deny statement at the end" | same |
| `established` | firewall | Confirmed: TCP only, "if the TCP datagram has the ACK or RST bits set". The full line follows `permit tcp any any gt 1023 established` on the second page | same, and support/docs/ip/access-lists/26448-ACLsamples.html |
| `access-list 102 permit udp any eq domain any` | firewall | Confirmed, word for word. That it is the line for the answers is our reading | 26448-ACLsamples.html |
| `ip access-group 102 in` | firewall | Confirmed | sec-create-ip-apply.html |
| `show ip access-lists` with a packet count per line | firewall | Confirmed | support/docs/security/ios-firewall/23602-confaccesslists.html |
| A feature that opens for answers by itself (CBAC) | firewall | Confirmed: state information makes "temporary openings in the access lists". No command given | same |
| The incoming list is read before the address is translated, so it names the public address | firewall, port_forward | Confirmed: outside to inside, "check input access list" comes before "NAT outside to inside". That the list therefore names the public address follows from it | support/docs/ip/network-address-translation-nat/6209-5.html |
| `ip nat inside source static tcp inside-ip port outside-ip port` | port_forward | Confirmed: `static {tcp \| udp} local-ip local-port global-ip global-port`, and an example with 8080 and 80. Works in both directions | 15-sy/nat-15-sy-book/iadnat-addr-consv.html, 13772-12.html |
| Fixed lines are in `show ip nat translations` | port_forward | Confirmed in the sample output | 13772-12.html |
| `show mac address-table`, several addresses on one port | vps | Confirmed: the sample for one port lists two addresses | catalyst2960x/software/15-2_7_e/command_reference/b_1527_2960x_cr/system_management_commands.html |

### Linux and its projects

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `dhcp-range=first,last,12h` in /etc/dnsmasq.conf | dhcp | Form confirmed: option without the leading "--", netmask optional, lease time in hours | thekelleys.org.uk/dnsmasq/docs/dnsmasq-man.html |
| `dhcp-option=option:router,192.168.1.1`; own address as gateway and name server by default | dhcp | Confirmed (example with 192.168.4.4) | same |
| dnsmasq pings first and tries another address | dhcp | Confirmed, under `--no-ping` | same |
| The same address for one certain machine | dhcp | Confirmed, under `--dhcp-host` | same |
| `add table`, `add chain ... { type filter hook forward priority filter; policy drop; }` | firewall | Form confirmed: policy is accept or drop, forward is a hook, the examples use hook input | netfilter.org/projects/nftables/manpage.html |
| `ct state established,related accept` | firewall | Confirmed, word for word in an example | same |
| `iif eth1 accept`, `iif eth0 ip daddr 192.168.1.30 tcp dport 80 accept` | firewall | Form confirmed from several examples | same |
| `list ruleset` | firewall | Confirmed | same |
| The filter sees the packet after the address is changed | firewall, port_forward | Confirmed in parts: prerouting (dnat) is "invoked before the routing process", forward is for "packets forwarded to a different host". The conclusion is ours | same |
| `add chain nat prerouting { type nat hook prerouting priority dstnat; }` | port_forward | Confirmed, word for word | same |
| `tcp dport 80 dnat to 192.168.1.30` and with `:80` | port_forward | Form confirmed: `iif eth0 dnat to 192.168.1.120`, address and port as target, "If no address or no port is specified, the respective packet header field remains unchanged" | same |
| `ip link add br0 type bridge`, `ip link set eth0 master br0`, `ip link set br0 up` | vps | Form confirmed | man7.org man8/ip-link.8.html |
| `bridge link show` | vps | Confirmed: "list ports configuration for all bridges" | man7.org man8/bridge.8.html |
| `virt-install --name --memory --disk size=10 --network bridge=br0 --cdrom` and `--osinfo` | vps | Each option confirmed. Memory is in MiB, disk in GiB. The system "must be specified or detected" | manpages.debian.org bookworm virt-install(1) |
| A virtual network with NAT instead of a bridge; number of processors | vps | Confirmed, under `--network` and `--vcpus` | same |
| `virsh list --all`, `start`, `shutdown`, `dominfo` | vps, server_space | Confirmed. Shutdown "may take a variable length of time" | libvirt.org/manpages/virsh.html |
| `free -m`, the column "available"; `df -h` | server_space | Confirmed. `-m` is in mebibytes; the note says megabytes, as the game does | man7.org man1/free.1.html, df.1.html |
| `qemu-img info`; shrinking loses data unless the inside is shrunk first | server_space | Confirmed: "virtual size" and "disk size"; "Failure to do so will result in data loss" | qemu.org/docs/master/tools/qemu-img.html |
| A disk file is not fully allocated at first, and a full host gives the guest errors | server_space | Confirmed, under `sparse`: default yes; "avoid I/O errors in the guest should the host filesystem fill up" | virt-install(1) |
| Memory is taken at first use and can be overcommitted | server_space | Confirmed. That a stopped machine uses no memory follows from its memory belonging to a running process | linux-kvm.org/page/Memory |
| Overcommitting can make the server slow | server_space | Confirmed: "may affect the performance" | documentation.suse.com SLES 12 SP5, article-vt-best-practices |
| `/proc/mdstat`; a mirror writes everything to all disks | server_space | Confirmed: "Changes are written to all devices in parallel". That a deletion is therefore on both disks follows from it | man7.org man4/md.4.html |

### Other pages

| Claim | Note | Result | Page |
| --- | --- | --- | --- |
| Servers should ping an address first, the machine should look too and must turn a taken one down | dhcp | Confirmed: "SHOULD probe", "MUST send a DHCPDECLINE" | rfc-editor.org/rfc/rfc2131.txt, sections 2.2 and 3.1 |
| Many home routers have DHCP on from the start | dhcp | Confirmed for two makers: "By default, the router acts as a DHCP server" and "By default, the DHCP ... Server is enabled" | kb.netgear.com/24090, tp-link.com Archer AX72 user guide, chapter 14 |
| VAT is normally 25 per cent | invoice | Confirmed | riksdagen.se, SFS 2023:200, 9 kap. 2 § |
| What a full invoice holds, the series of numbers, the shorter invoice up to 4 000 kr | invoice | Confirmed. A summary of 24 to 28 §§ was read, not the full wording | same, 17 kap. |
| The firm collects VAT, takes off what it paid and pays the difference | invoice | Confirmed | europa.eu/youreurope, charging-deducting-vat |
| Books are kept to the end of the seventh year | invoice | Confirmed | riksdagen.se, SFS 1999:1078, 7 kap. 2 § |
| Interest after the due date | invoice | Confirmed | riksdagen.se, SFS 1975:635, 3 § |

These are today's laws, not those of the year the game is set in.

## Checked on 2026-12-22, fourth round (a firm)

For the notes `tcp_udp`, `second_address`, `dns_wrong` and `upgrade`. How: the Linux,
libvirt, nftables, BIND, Apache, nginx and RFC pages were downloaded and read as text. The
Cisco pages were read through the fetch tool, which answers with passages from the page.
Addresses, names, port numbers and disk names are ours. "Form" means the parts are on the
page but the complete line is put together by us.

### Cisco (www.cisco.com)

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `access-list 102 permit udp any host 203.0.113.58 eq 28500` | tcp_udp | Form confirmed: `{deny \| permit} udp source source-wildcard [operator [port]] destination destination-wildcard [operator [port]]`, and `permit udp any any eq domain` | support/docs/ip/access-lists/26448-ACLsamples.html |
| `access-list 102 permit tcp any host ... eq 80`, `permit tcp host 192.0.2.90 host ... eq 22` | second_address | Form confirmed: `permit tcp any host 192.168.1.100 eq ftp` and `permit tcp host 10.1.1.1 host 172.16.1.1` | same |
| `show ip access-lists` | tcp_udp | Confirmed in the third round | 23602-confaccesslists.html |
| `ip nat inside source static udp ...` | tcp_udp | Form confirmed: `static {tcp \| udp} local-ip local-port global-ip global-port`. No page read has a finished example with udp | 15-sy/nat-15-sy-book/iadnat-addr-consv.html |
| `ip nat inside source static tcp ...` with .58, .59 and 8080 to 80 | second_address | Form confirmed, same syntax line | same |
| The router starts to answer for an address that a NAT line names | second_address | Confirmed: "NAT installs an IP alias and an ARP entry, in which case the router can proxy-arp for these addresses", unless `no-alias` is used | support/docs/ip/network-address-translation-nat/26704-nat-faq-00.html |
| `show hosts` | dns_wrong | Confirmed: "the cached list of hostnames and addresses" | dns-15-mt-book/dns-config-dns.html |
| `clear host hembygden.example`, `clear host *` | dns_wrong | Form confirmed: `clear host [view view-name \| vrf vrf-name \| all] {hostname \| *}`, the part in brackets is optional | ios-xml/ios/ipaddr/command/ipaddr-cr-book/ipaddr-a1.html |
| `reload at 02:00`, `reload in 10`, `reload cancel` | upgrade | Confirmed. `at` needs the clock to be set. Without a date it is today, or tomorrow if the time has passed | E-Learning/.../cmdrefs/reload.htm, ios/fundamentals/command/reference/cf_book/cf_r1.html |
| `show reload` | upgrade | Confirmed: "To display information about a scheduled reload" | same |

### Linux and its projects

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `ss -l -t -n`, `ss -l -u -n` | tcp_udp | Each option confirmed; examples `ss -t -a`, `ss -u -a` | man7.org man8/ss.8.html |
| `... iif eth0 udp dport 28500 dnat to ...`, `... ip daddr ... udp dport 28500 accept` | tcp_udp | Form confirmed: `udp dport 9999`, and the tcp lines of the third round | netfilter.org/projects/nftables/manpage.html |
| `... iif eth0 ip daddr 203.0.113.59 tcp dport 80 dnat to ...`, with and without `:80` | second_address | Form confirmed: `ip daddr` and `ip saddr ... tcp dport` in one rule, dnat as in the third round | same |
| `ip address add 203.0.113.59/24 dev eth0` beside the first | second_address | Form confirmed: "add new protocol address". The page speaks of primary and secondary IPv4 addresses on a card | man7.org man8/ip-address.8.html |
| `nslookup name`, with a server as second argument | dns_wrong | Confirmed | bind9.readthedocs.io/en/latest/manpages.html |
| `dig name`, `dig @server name` | dns_wrong | Confirmed: `dig @server name type`, without a type it asks for an A record. "The default is to display the TTL" | same |
| `dig +trace name` | dns_wrong | Confirmed: "follows referrals from the root servers" | same |
| `resolvectl flush-caches` | dns_wrong | Confirmed | man7.org man1/resolvectl.1.html |
| `shutdown -P 23:00 "..."`, `shutdown -c` | upgrade | Confirmed: `shutdown [OPTIONS...] [TIME] [WALL...]`, the message goes to "all logged-in users" | man7.org man8/shutdown.8.html |
| `virsh autostart forum` | upgrade | Confirmed: "automatically started at each boot of the host" | libvirt.org/manpages/virsh.html |
| `rsync -av /srv/ /mnt/copy/` | upgrade | Form confirmed: `rsync -av /src/foo/ /dest/foo`. The slash means the contents of the directory | man7.org man1/rsync.1.html |
| `mdadm /dev/md0 --fail /dev/sdb --remove /dev/sdb`, `--add /dev/sdb` | upgrade | Form confirmed: `mdadm /dev/md0 --add /dev/sda1 --fail /dev/sdb1 --remove /dev/sdb1`. "If the array is degraded, it will immediately start to rebuild data" | man7.org man8/mdadm.8.html |
| `mdadm --grow /dev/md0 --size=max` | upgrade | Form confirmed: "can be set with --grow for RAID level 1/4/5/6/10", "The size can be given as max". An active bitmap must be removed first | same |
| `resize2fs /dev/md0` | upgrade | Confirmed: without a size it takes the size of the partition; ext2, ext3 and ext4 | man7.org man8/resize2fs.8.html |
| Two disks hold the same; the array carries on with one; it is filled from the working disk | upgrade | Confirmed, under RAID1 and RECOVERY. That a deletion is on both follows from it | man7.org man4/md.4.html |

### Web servers and RFCs

| Claim | Note | Result | Page |
| --- | --- | --- | --- |
| Many names on one address: "name-based virtual hosts" | second_address | Confirmed: "the server relies on the client to report the hostname as part of the HTTP headers", "many different hosts can share the same IP address" | httpd.apache.org/docs/2.4/vhosts/name-based.html, and nginx.org/en/docs/http/request_processing.html |
| A web server in front that passes requests on: "reverse proxy" | second_address | Confirmed: "it forwards each client request to one or more backend servers" | httpd.apache.org/docs/2.4/howto/reverse_proxy.html |
| The port is written after a colon in a link; http is 80 without it | second_address | Confirmed | rfc-editor.org/rfc/rfc3986.txt, section 3.2.3 |
| A name leads to an address and not to a port | second_address | Confirmed for the A record, "a 32 bit IP address". Other kinds of records can hold a port; the game does not have them | rfc-editor.org/rfc/rfc1034.txt, section 3.6 |
| UDP promises neither delivery nor order; TCP does | tcp_udp | Confirmed: "delivery and duplicate protection are not guaranteed"; "a reliable, in-order, byte-stream service"; the three-way handshake | rfc768.txt, rfc9293.txt |
| Silence says nothing about a UDP port | tcp_udp | Confirmed in part: a UDP scan with nc "will always report success irrespective of the target machine's state" | man.openbsd.org/nc.1 |
| Name servers use both UDP and TCP | tcp_udp | Confirmed: "MUST support both UDP and TCP transport" | rfc7766.txt |
| TTL: how long an answer may be kept, in seconds, set by the owner; lowered before a move and raised after | dns_wrong | Confirmed, almost word for word | rfc1034.txt, section 3.6 |
| "This name does not exist" can be remembered too | dns_wrong | Confirmed: "negative caching" | rfc2308.txt |

## Checked on 2026-12-22, fifth round (two networks)

For the notes `vlan`, `trunk`, `between_networks` and `subnet`. How: as in the fourth round.
The Linux, nftables, dnsmasq and RFC pages were read as text, the Cisco pages through the
fetch tool. Addresses, VLAN numbers, names and port names are ours. "Form" means the parts
are on the page but the complete line is put together by us.

### Cisco (www.cisco.com)

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `vlan 10`, `name Servers` | vlan | Form confirmed: `vlan 20`, `name test20`. Numbers 1 to 4094 | catalyst2960x/software/15-2_2_e/vlan/.../b_vlan_152ex_2960-x_cg_chapter_011.html, 15-2_7_e/command_reference/.../vlan_commands.html |
| `switchport mode access`, `switchport access vlan 10` | vlan | Confirmed (example with VLAN 2) | chapter_011.html |
| `show vlan brief` | vlan | Confirmed: "one line for each VLAN with the VLAN name, status, and its ports" | vlan_commands.html |
| VLAN 1 is the default and cannot be deleted; ports of a deleted VLAN become inactive | vlan | Confirmed | chapter_011.html |
| "Traffic between VLANs must be routed"; a VLAN often goes with one IP subnet; a switch can route between VLANs itself | vlan | Confirmed | same |
| `switchport mode trunk`, `switchport trunk allowed vlan`, `switchport trunk native vlan`, `show interfaces trunk` | trunk | Confirmed. The list without `add` replaces the old one: `[add \| remove \| except] vlan-atom [,vlan-atom...]`, with commas and no spaces (vlan_commands.html) | .../b_vlan_152ex_2960-x_cg_chapter_0100.html |
| Every VLAN is allowed on a trunk from the start; untagged traffic goes to the native VLAN; it must be the same at both ends; VLAN 1 unless changed | trunk | Confirmed | same |
| `switchport trunk encapsulation dot1q` on switches that also know ISL | trunk | Confirmed: the line is in the examples for switches with both kinds. The 2940 and 2950 "support only 802.1Q trunking", and there "do not use these switchport commands". That the line is needed because there are two kinds is our reading | 14976-50.html, support/docs/lan-switching/8021q/8758-43.html, support/docs/switches/catalyst-6000-series-switches/10599-88.html |
| With different native VLANs, untagged traffic lands in another VLAN at the other end | trunk | Confirmed: "The untagged traffic from the switch on the right will be treated as VLAN 10 on the switch on the left", and VLAN 1 on the way back | documentation.meraki.com (Cisco), Fundamentals of 802.1Q VLAN Tagging |
| Some switches write a warning about it in the log | trunk | Confirmed: `cdp log mismatch native` makes SYSLOG messages when the native VLANs differ | Catalyst-1200-and-1300-Switches/cli/C1200-cli/cdp-commands.html |
| With zones on a Cisco router, nothing passes between two zones until it is allowed | between_networks | Confirmed: "ZFW default policy between zones is deny all" | support/docs/security/ios-firewall/98628-zone-design-guide.html |
| `interface ...0/0.10`, `encapsulation dot1Q 10`, `ip address ...`, `encapsulation dot1Q 1 native` | trunk | Confirmed: `interface gigabitEthernet 1.10`, `encapsulation dot1Q 10`, `encapsulation dot1Q 1 native` | same |
| A tag is put in and taken off at the other end; the native VLAN has none; ISL is Cisco's own | trunk | Confirmed: "inserts a 4-byte tag into the original frame", "At the receiving end, the tag is removed" | support/docs/lan-switching/8021q/17056-741-4.html |
| `access-list 103 permit tcp net wildcard net wildcard established` | between_networks | Form confirmed: `permit tcp any 172.18.0.0 0.0.255.255 established` | 15-sy/sec-data-acl-15-sy-book/sec-create-ip-apply.html |
| `access-list 103 permit icmp net wildcard net wildcard echo-reply` | between_networks | Form confirmed: `permit icmp any any echo-reply` and the syntax line. It lets one side ping and not the other | support/docs/ip/access-lists/26448-ACLsamples.html |
| `access-list 103 deny ip net wildcard net wildcard` | between_networks | Form confirmed from `permit ip 192.168.10.0 0.0.0.255 192.168.200.0 0.0.0.255` and `deny ip 172.18.0.0 0.0.255.255 host ...` | 26448-ACLsamples.html, sec-create-ip-apply.html |
| `access-list 103 permit ip any any`, `ip access-group 103 in`, inbound is checked before routing | between_networks | Confirmed | 26448-ACLsamples.html, 23602-confaccesslists.html |
| What the mask marks; the prefix length counts its ones; all zeros and all ones cannot be given to a machine | subnet | Confirmed | support/docs/ip/routing-information-protocol-rip/13788-3.html |
| The longest prefix wins | subnet | Confirmed: "Longer prefixes are always preferred over shorter ones when forwarding a packet" | support/docs/ip/enhanced-interior-gateway-routing-protocol-eigrp/8651-21.html |
| `ip dhcp pool`, `network`, `default-router` for a second subnet; the pool follows the port where the question came in | subnet | Confirmed: pools "that contain the subnets configured on the receiving interface" | dhcp-15-mt-book/config-dhcp-server.html |

### Linux and its projects

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `ip link set br0 type bridge vlan_filtering 1` | vlan | Form confirmed: `ip link set DEVICE ... [ type ETYPE TYPE_ARGS ]`, with the arguments of `ip link add` | man7.org man8/ip-link.8.html |
| VLAN filtering is off from the start; every port starts in VLAN 1 | vlan | Confirmed: "disabled by default"; default PVID "The default value is 1" | docs.kernel.org/networking/bridge.html |
| `bridge vlan add dev eth2 vid 10 pvid untagged`, `bridge vlan del dev eth2 vid 1`, `bridge vlan show` | vlan, trunk | Form confirmed: `bridge vlan { add \| del } dev DEV vid VID`. pvid: "Any untagged frames will be assigned to this VLAN"; untagged: "untagged on egress" | man7.org man8/bridge.8.html |
| `ip link add link eth1 name eth1.10 type vlan id 10`, `ip link show type vlan` | trunk | Confirmed (example with eth0) | man7.org man8/ip-link.8.html |
| `... iif eth2 oif eth1 drop`, `... accept` | between_networks | Form confirmed: iif, oif, drop and accept, each from examples | netfilter.org/projects/nftables/manpage.html |
| `ct state established,related accept` | between_networks | Confirmed in the third round | same |
| A Linux router with forwarding on and no rules lets inside networks reach each other | between_networks | Confirmed in two parts: `ip_forward`, "Forward Packets between interfaces", and a chain's policy "accept (which is the default)". The conclusion is ours | docs.kernel.org/networking/ip-sysctl.html, netfilter.org/projects/nftables/manpage.html |
| `ip route get 192.168.10.30` | subnet | Confirmed: "gets a single route to a destination and prints its contents exactly as the kernel sees it". That the word via means a gateway follows from the other examples | man7.org man8/ip-route.8.html |
| dnsmasq can serve several networks with one `dhcp-range` line each | for the suggestion on dhcp | Confirmed: "This option may be repeated, with different addresses, to enable DHCP service to more than one network" | thekelleys.org.uk/dnsmasq/docs/dnsmasq-man.html |
| Spanning tree shuts one of two ways to prevent loops | vlan | Confirmed: "prevent loops and broadcast storms ... by identifying and disabling redundant links" | docs.kernel.org/networking/bridge.html |
| A machine compares both addresses under its own mask, and sends directly or to a gateway | subnet | Confirmed | rfc-editor.org/rfc/rfc1122.txt, section 3.3.1.1 |

## Checked on 2026-12-23, sixth round (the power cut)

For the note `backup_power`. How: the Linux and Network UPS Tools pages, ready.gov, NIST,
ENERGY STAR and the two university pages were downloaded and read as text. The PDFs from
OSHA and CPSC were opened and read as text. The Cisco pages were read through the fetch
tool, so quotes are short. The name `myups` is the example name on the upsc page.

### Cisco (www.cisco.com)

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `show version` | backup_power | Confirmed: "information about the currently loaded software along with hardware and device information"; uptime, "The amount of time the system has been up and running"; "the last recorded reason for a system reload" | ios-xml/ios/fundamentals/command/xe3se/3850/.../show-commands-xe-3se.html, ios/fundamentals/command/reference/cf_book/cf_s4.html |
| The reason PowerOn on Catalyst 9000 | backup_power | Confirmed: "The power supply or the inlet circuit was manually shut off and on", "can also be related to a long interruption of power" | support/docs/switches/catalyst-9300-switch/220656-troubleshoot-unexpected-reloads-on-catal.html |
| `show env power`, OK, No Input Power, two supplies (1A and 1B) | backup_power | Confirmed for the Catalyst 3850: "The power supply is present and power is good", "present but there is no input power". Other models use other commands, so the note names the model | catalyst3850/software/release/16-12/.../configuring_internal_power_supplies.html |

### Linux and its projects

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `upsc myups@localhost`, `upsc myups@localhost ups.status` | backup_power | Form confirmed: `upsc ups [variable]`, `upsname[@hostname[:port]]`; example `upsc myups@mybox:1234`, with battery.charge in the answer | networkupstools.org docs/man/upsc.html |
| OL, OB and LB | backup_power | Confirmed: "On line (mains is present)", "On battery (mains is not present)", "LB means low battery" | networkupstools.org developer guide, new-drivers.html, and user manual, Configuration_notes.html |
| upsmon shuts the server down when the UPS is on battery and the battery is low; the others first, the one with the cable last | backup_power | Confirmed: primary and secondary, "on battery and low battery" | docs/man/upsmon.html |
| Files can be damaged when the power goes | backup_power | Confirmed: "filesystem damage may result" | same |
| `uptime -s` | backup_power | Confirmed: "system up since, in yyyy-mm-dd HH:MM:SS format" | man7.org man1/uptime.1.html |
| `journalctl --list-boots` | backup_power | Confirmed: boot numbers and "the timestamps of the first and last message pertaining to the boot". That the last one shows about when the power went is our reading | man7.org man1/journalctl.1.html |
| Older starts need a log on the disk | backup_power | Confirmed: `Storage=`, volatile is kept "only in memory", persistent "preferably on disk" | man7.org man5/journald.conf.5.html |

### Other pages

| Claim | Note | Result | Page |
| --- | --- | --- | --- |
| What a UPS is, how long it lasts, generator or shutdown after it | backup_power | Confirmed: "a device with an internal battery ..."; "a few seconds to tens of minutes – just enough time for either emergency generators to come online, or for computing equipment to be shut down properly" | csrc.nist.gov/glossary/term/uninterruptible_power_supply, energystar.gov/products/reduce_energy_losses_uninterruptable_power_supply_ups_systems |
| Outdoors, far from doors, windows and vents; carbon monoxide cannot be seen or smelled; open doors and windows are not enough | backup_power | Confirmed | CPSC publication 5123 (cpsc.gov), OSHA fact sheet 3286 (osha.gov), ready.gov/power-outages |
| Never into a wall socket, "backfeeding", danger to those who mend the line | backup_power | Confirmed: "an electrocution risk to utility workers and neighbors" | CPSC 5123 |
| Current from a generator goes back out on the lines and its voltage rises there; it can kill who repairs them | backup_power | Confirmed, read on 2026-12-23: "the electrical current could reverse, go back through the circuit to the power grid, and then increase in voltage"; "the worker could be electrocuted" | archive.cdc.gov/www_cdc_gov/disasters/poweroutage/workersafety.html |
| A lead with two plugs must not be used; with one end in, the other is live | backup_power | Confirmed, read on 2026-12-23: "the opposite end has live electricity"; "stop using and dispose of these products immediately". That this goes for a strip with two cords too is our reading | cpsc.gov/Warnings/2022, the warning about male-to-male extension cords |
| A transfer switch, fitted by an electrician; it cuts the house off from the line | backup_power | Confirmed: "unless a qualified electrician has properly installed the generator with a transfer switch"; "disconnects the farm or home from the power line and connects to the generator" | OSHA 3286, ndsu.edu Standby Electric Generators |
| Cords for outdoor use, rated above the sum of what is plugged in; keep it dry; let it cool before fuel | backup_power | Confirmed | CPSC 5123, OSHA 3286 |
| A motor takes several times as much at the start; start the generator empty and add one thing at a time | backup_power | Confirmed: "Motors typically require four times the power to start as they do to run"; "start the generator without the appliances plugged in" | ndsu.edu Standby Electric Generators, blogs.ifas.ufl.edu/news/2005/07/11/portable-generators-know-watts-right-and-wrong. Universities, not authorities |

## Left out of the game

| What | Why |
| --- | --- |
| A Linux DHCP client command (getting_online) | No official page for one was found: `dhclient(8)` and `dhcpcd(8)` are not on man7.org. The note says a client program exists and gives no command |
| A Cisco command that shows the address the ISP handed out, such as `show dhcp lease` (getting_online) | Not on the DHCP client page, which only names debug commands |
| `nft` in front of the three nftables lines, and the nftables wiki as a page (nat) | The wiki answered with a robot check and could not be read. The netfilter.org manual prints the lines bare |
| `iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE` (nat) | The manual page describes the MASQUERADE target ("only valid in the nat table, in the POSTROUTING chain") but has no complete command line |
| `getent hosts name` as a lookup tool (dns) | The manual page has no example and does not say plainly what happens for a name |
| `nslookup`, `dig`, `host` on Linux (dns) | Not on man7.org or kernel.org; not looked for elsewhere |
| What the columns "Inside local" and "Inside global" mean (nat) | Shown in Cisco's sample output but not defined on the pages read |
| "NAT" as the answer RFC 1918 gives (public_private) | The RFC does not mention NAT, only "mediating gateways". The note does not tie the two together |
| "Linux commands take effect at once and are forgotten at the next restart. Every Linux system has its own way of making them permanent." (static_address) | True in practice, but not stated on the manual pages |
| "Linux ping keeps going until you stop it" and "prints one line per reply" (ping) | Only implied by the manual page |
| "ethtool shows speed, duplex and whether a link is detected" (cable_snap) | Not on the manual page |
| "On a real Cisco router the configuration is lost at restart" (router_ports) | Cisco says changes are stored across reboots once saved; the note now says that |
| The short form `ip nat inside source static tcp ... interface ...` for a router whose public address changes (port_forward) | The Cisco page prints it without the port's name, so the exact form is unclear |
| Reaching the garage's own public address from the inside (port_forward) | Not looked up. The note says nothing about it |
| That the server's own address should move from eth0 to the bridge (vps) | Not on the manual pages read |
| ISC Kea and ISC dhcpd (dhcp) | dhcpd's ping check was confirmed on its Debian manual page, but one server is enough for the note. No ping check was found on the Kea page |
| Red Hat's pages on overcommitting (server_space) | The site refused the fetch tool. KVM's own page and SUSE's guide were used |
| Skatteverket's pages on invoices (invoice) | The fetch tool could not open the site. The law itself was used |
| OpenWrt's page on DHCP (dhcp) | Answered with a robot check |
| `nc -u` as a way to test a UDP port (tcp_udp) | Confirmed on OpenBSD's page, but its answer says nothing for UDP, and Linux systems ship different versions |
| `lvextend` (upgrade) | The command is confirmed on man7.org, but it needs volume groups explained first. The note uses a mirror with a file system straight on it |
| `virsh setmaxmem` (upgrade) | Libvirt says the result differs between hypervisors |
| `ip address ... secondary` (second_address) | Confirmed, but Cisco describes it for a second network on the same port. A NAT line is enough here |
| Settings for virtual hosts and `proxy_pass` (second_address) | Confirmed on the Apache and nginx pages. The game has neither, so the note only explains the idea |
| "Many firms begin with no between all networks" and "as many routers do" (between_networks) | No official page says how many. The note now names Linux and Cisco's zones instead |
| That a Cisco router without access lists lets all its networks reach each other (between_networks) | Only an empty list is described: it "permits all traffic" |
| Cisco: that a router refuses two ports with overlapping networks (subnet) | Not on the pages read. The note says only that they must not overlap |
| Cisco: `show interfaces switchport` (vlan, trunk) | Confirmed, but `show vlan brief` and `show interfaces trunk` are enough |
| `switchport nonegotiate` and the names of the ways a port becomes a trunk by itself (trunk) | Not looked up. The note only says that some switches do it |
| Cisco: `interface vlan` with an address, routing in the switch (vlan) | Confirmed, but the game does not have it |
| A UPS takes over "at once", with no gap (backup_power) | No page read gives the time. The note says that its battery keeps the machines running |
| Servers and switches draw more as they start (backup_power) | Only confirmed for motors, so the note only says it about them |
| A distance in metres from the house (backup_power) | ready.gov says 20 feet, OSHA and CPSC give none. The note says far away |
| Swedish rules for generators and transfer switches (backup_power) | The page tried at Elsäkerhetsverket was not found. American authorities were used |
| `last reboot` (backup_power) | Confirmed on man7.org, but `uptime -s` and `journalctl --list-boots` are enough |

## Not checked line by line

The explaining paragraphs (autonegotiation, crossover cables, what ICMP is, what ARP
does) are general networking knowledge and were not each tied to a page. Only the
commands and what they do were.

## Links shown to players ("Read more")

Only pages that opened and are readable for a beginner: Cisco's ping and traceroute
article, Cisco's default gateway article, Cisco's old training page for
`show ip interface`, and the Linux manual pages for `ip`, `ip address` and `ping`.
The command references used for checking are not shown.

Second round: RFC 1918 (public_private), Cisco's NAT configuration article (nat) and the
Linux manual page for resolv.conf (dns). `getting_online` has no links.

Also not tied to a page in the second round: what a lease is, that some ISPs want a
login or a VLAN, that some fibre boxes are routers, that a real NAT table times out and
can fill up, that some programs break behind NAT, and the description of the DNS
hierarchy and caching.

Third round: Cisco's DHCP chapter and the dnsmasq manual page (dhcp), Cisco's ACL samples
and the nft manual page (firewall), Cisco's NAT article (port_forward), the virt-install
manual page (vps), the qemu-img manual page (server_space) and the EU's VAT guide (invoice).

Also not tied to a page in the third round: that a lease is renewed before it ends, that a
firewall forgets quiet connections, that virtual machines share the real processors, and
the advice on open ports, updates and passwords.

Fourth round: Apache's page on name-based virtual hosts (second_address) and the md manual
page (upgrade). `tcp_udp` and `dns_wrong` have no links.

Also not tied to a page in the fourth round: that games prefer UDP and build their own
checks, that SSH does not tell the server which name was asked for, that ISPs may offer
several addresses, how long a TTL usually is, where a name is changed, that many servers
let disks be changed while they run, that a copy should lie elsewhere and be tried, and
that server memory is picky and often fitted in pairs.

Fifth round: Cisco's article on a router and a switch with a trunk (trunk), Cisco's ACL
samples (between_networks) and Cisco's article on addresses and subnets (subnet). `vlan` has
no links.

Also not tied to a page in the fifth round: that a loop can bring a network to a standstill
in the words the notes use, and the advice on moving machines to new addresses.

The older notes were changed on 2026-12-22 for a router with several networks, one rule for
filter and forwarding, and an ISP that changes the address. No new commands. The advice in
`dhcp` on one dhcp-range line for each network is confirmed in the fifth round. That each
inside network needs its line in the NAT list and each inside port `ip nat inside` follows
from what those commands do, second round.

Sixth round: OSHA's fact sheet on generators and the user manual of Network UPS Tools
(backup_power).

## Checked on 2026-12-23, seventh round (chapter 2)

For the notes `dhcp_two`, `saved_settings`, `two_routers`, `guest_network`, `wall_sockets`,
`xray_pictures` and `remote_page`. How, in three ways:

- **Page:** downloaded and read as text on 2026-12-23, in the first or the second check. This goes for everything outside Cisco: the RFC,
  DICOM (also its "about" page), man7.org, tcpdump, OpenBSD, nftables, firewalld, hostapd, lldpd,
  WireGuard, Debian, CISA, TP-Link, Netgear, Google and Fluke pages.
- **Quotation:** Cisco's site refuses automated downloads (403), so no Cisco page was read whole. In a second
  check on 2026-12-23 the fetch tool was asked for exact quotations from each page, with prompt and mode. All
  Cisco rows below rest on such quotations, unless the row says something else. The tool can cut or
  choose, so this is weaker than reading the page.
- **Earlier round:** the row says so.

Addresses, port names, list numbers and user names are ours. "Form" means the parts are on the page
but the complete line is put together by us, and was compared with the syntax line or a sample of the same shape.

### Cisco (https://www.cisco.com/c/en/us/...)

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `ip dhcp snooping`, `ip dhcp snooping vlan 1`, `ip dhcp snooping trust` | dhcp_two | Confirmed. Off globally and per VLAN; "By default, the switch considers all interfaces untrusted"; DHCPOFFER and DHCPACK are dropped on an untrusted port | td/docs/switches/lan/catalyst2960x/software/15-2_5a_e/configuration_guide/b_1525ae_consolidated_2960x_cg/b_1525ae_consolidated_2960x_cg_chapter_0110111.html |
| `show ip dhcp snooping`, `show ip dhcp snooping binding` | dhcp_two | Confirmed: the configuration; the bindings with IP address, MAC address, interface and VLAN | same |
| "Set the trusted port first" | dhcp_two | Our conclusion from the defaults above | same |
| `interface`, `exit`, `end` around the snooping commands | dhcp_two, guest_network, wall_sockets | Quoted: `ip dhcp snooping` and `... vlan 10` at `Switch(config)#`, `ip dhcp snooping trust` at `Switch(config-if)#`, `exit` "Returns to global configuration mode", `end` "Returns to privileged EXEC mode". Port names on a 2960-X in a stack look like GigabitEthernet1/0/1 | same |
| Option 82 is added from the start; some equipment drops such questions; `no ip dhcp snooping information option` | dhcp_two | Quoted: "DHCP snooping information option", "Enabled" (first page); "Access switch inserts option 82 with relay IP as 0.0.0.0", "the CORE switch has no choice but to drop the DHCP discover packet", and the command as a configuration line. The second page is about Catalyst 9300 and 9600 | same, and support/docs/switches/catalyst-9600-series-switches/225929-dhcp-snooping-interactions-with-giaddr.html |
| `show running-config`, `show startup-config`, `copy running-config startup-config` | saved_settings | Confirmed. "The running configuration is stored in RAM", the startup one in NVRAM on most platforms. Cisco prefers the long form `copy system:running-config nvram:startup-config` | td/docs/routers/ios/config/17-x/syst-mgmt/b-system-management/m_cm-config-files-0.html |
| `traceroute 198.51.100.80` | two_routers | Form, quoted: `Router1#traceroute 172.16.34.4`, one line per hop, "The probe timed out" for `*` | support/docs/ios-nx-os-software/ios-software-releases-121-mainline/12778-ping-traceroute.html |
| `show ip interface brief`, `show ip nat translations`, `show ip access-lists` | two_routers, guest_network | Earlier rounds. Quoted again: `show ip nat translations` with its table, and "The show ip access-lists command provides a packet count that shows which ACL entry is hit" | support/docs/ip/network-address-translation-nat/13772-12.html, support/docs/security/ios-firewall/23602-confaccesslists.html |
| `access-list 104 permit ip any any`, `ip access-group 104 in` | guest_network, xray_pictures | Confirmed with list 102 | support/docs/ip/access-lists/26448-ACLsamples.html |
| `access-list 104 deny ip net wildcard net wildcard`, `deny ip any net wildcard` | guest_network, xray_pictures | Form. The syntax line was quoted: `access-list access-list-number ... {deny\|permit} protocol source source-wildcard destination destination-wildcard`, and "0.0.0.0/255.255.255.255 means any". Samples: `permit ip 10.1.1.0 0.0.0.255 172.16.1.0 0.0.0.255`, `deny ip any any` | 23602-confaccesslists.html |
| `access-list 105 permit tcp host ... host ... eq 104` | xray_pictures | Form. Quoted: `{deny\|permit} tcp source source-wildcard [operator [port]] destination destination-wildcard [operator [port]]`; samples `permit tcp host 10.1.1.1 host 172.16.1.1` and `permit tcp any host 192.168.1.100 eq ftp` | 23602-confaccesslists.html, 26448-ACLsamples.html |
| `description Wall 3, reception` | wall_sockets | Form confirmed: `description Connects to Marketing`, up to 240 characters | td/docs/switches/lan/catalyst2960x/software/15_2_6_e/configuration_guide/b_1526e_consolidated_2960x_cg/m_int_inter_cg.html |
| `show interfaces GigabitEthernet0/9 description` | wall_sockets | Form, quoted: `Device# show interfaces gigabitethernet1/0/2 description`, with status, protocol and description | td/docs/switches/lan/catalyst2960x/software/15-2_7_e/command_reference/b_1527_2960x_cr/interface_and_hardware_commands.html |
| `show mac address-table interface GigabitEthernet0/9` | wall_sockets | Confirmed with `gigabitethernet0/2`; the sample shows two addresses on one port. That this can mean a switch is our reading | td/docs/switches/lan/catalyst2960x/software/15-2_4_e/command_reference/b_1524e_consolidated_2960x_cr/b_1524e_consolidated_2960x_cr_chapter_01011.html |
| `lldp run`, `show lldp neighbors` | wall_sockets | Confirmed: "Enable LLDP globally on the switch", off by default. The table also has transmit and receive per port as disabled, so the note says that some switches need it per port | td/docs/switches/lan/catalyst2960/software/release/12-2_53_se/configuration/guide/2960scg/swlldp.html |
| `no ip http server`, `ip http secure-server`, `ip http access-class 10` | remote_page | Quoted, all in global configuration mode; the last as `ip http access-class 20`. "Before the HTTP server accepts a connection, it checks the access list". It "will only be applied to IPv4 traffic". Cisco advises to switch HTTP off when HTTPS is on | td/docs/ios-xml/ios/https/command/nm-https-cr-book/nm-https-cr-cl-sh.html |
| `line vty 0 4`, `transport input ssh` | remote_page | Confirmed, word for word | support/docs/ip/access-lists/13608-21.html |
| `access-list 10 permit host 192.0.2.90` | remote_page | Quoted as `access-list 1 permit host 192.168.10.1`. The note had the line without `host`, which was not seen in a sample | support/docs/ip/access-lists/26448-ACLsamples.html |
| `access-class 10 in`; the same on every vty | remote_page | Quoted: `access-class 12 in` under `line 1 5`, and "set identical restrictions on all the vtys" | td/docs/ios-xml/ios/sec_data_acl/configuration/15-mt/sec-data-acl-15-mt-book/sec-cntrl-acc-vtl.html |

### Linux and its projects

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `tcpdump -e -n -i eth0 port 67 or port 68` | dhcp_two | Form confirmed: `-e` prints MAC addresses, `-n` no names, `-i` interface, `port n` with `or` | https://www.tcpdump.org/manpages/tcpdump.1.html, https://www.tcpdump.org/manpages/pcap-filter.7.html, https://man7.org/linux/man-pages/man1/tcpdump.1.html |
| `ip address show`, `ip route show` | dhcp_two, two_routers | Confirmed in earlier rounds | see there |
| `sysctl -w ...`, `sysctl --system` | saved_settings | Confirmed: `--system` loads "settings from all system configuration files" | https://man7.org/linux/man-pages/man8/sysctl.8.html |
| A line in /etc/sysctl.d/90-router.conf | saved_settings | Form confirmed: "At boot, systemd-sysctl.service(8) reads configuration files from the above directories" | https://man7.org/linux/man-pages/man5/sysctl.d.5.html |
| `firewall-cmd --runtime-to-permanent`, `--reload` | saved_settings | Confirmed: "A firewalld reload will replace the runtime configuration by the permanent configuration" | https://firewalld.org/documentation/configuration/runtime-versus-permanent.html, https://firewalld.org/documentation/man-pages/firewall-cmd.html |
| `traceroute -n` | two_routers | Confirmed, and "*" when there is no answer in time | https://man7.org/linux/man-pages/man8/traceroute.8.html |
| `add rule filter forward iif eth2 oif eth0 accept`, `iif eth2 drop`, `ip saddr ... ip daddr ... tcp dport 104 accept` | guest_network, xray_pictures | Form confirmed: `filter input iif eth0 drop`, `iif`, `oif`, `ip saddr ... tcp dport ... accept`; `forward` as in the third round | https://www.netfilter.org/projects/nftables/manpage.html |
| `add rule filter forward ct state established,related accept` | guest_network, xray_pictures | Form confirmed: `ct state established,related accept`. Added, because a chain that stops everything else would stop the answers too | same |
| `ap_isolate=1` | guest_network | Confirmed: "Client isolation can be used to prevent low-level bridging of frames between associated stations in the BSS" | https://w1.fi/cgit/hostap/plain/hostapd/hostapd.conf |
| `ethtool -p eth0 10` | wall_sockets | Confirmed: "Typically this involves blinking one or more LEDs", time in seconds | https://man7.org/linux/man-pages/man8/ethtool.8.html |
| `lldpcli show neighbors` | wall_sockets | Confirmed | https://lldpd.github.io/usage.html |
| `echoscu -v 192.168.30.20 104` | xray_pictures | Form confirmed: `echoscu [options] peer port`, "used to verify basic DICOM connectivity". DCMTK's own site answered with a bot check, so Debian's copy of the manual page was read | https://manpages.debian.org/bookworm/dcmtk/echoscu.1.en.html |
| `ss -l -t -n` | xray_pictures | Confirmed | https://man7.org/linux/man-pages/man8/ss.8.html |
| `ssh -N -L 8443:192.168.1.10:443 anna@...` | remote_page | Form confirmed: `-L port:host:hostport`, `-N` "useful for just forwarding ports" | https://man.openbsd.org/ssh.1 |
| `wg genkey \| tee privatekey \| wg pubkey > publickey`, `umask 077`, `wg show` | remote_page | Confirmed, word for word | https://www.wireguard.com/quickstart/ |
| `wg-quick up wg0`, /etc/wireguard/wg0.conf | remote_page | Confirmed with `wgnet0` | https://man7.org/linux/man-pages/man8/wg-quick.8.html |

### Standards and other pages

| Claim | Note | Result | Page |
| --- | --- | --- | --- |
| Several servers may answer; the machine may wait and chooses one | dhcp_two | Confirmed, section 3.1: "The client may choose to wait for multiple responses. The client chooses one server" "based on the configuration parameters offered". The RFC does not say that the fastest wins | https://www.rfc-editor.org/rfc/rfc2131.txt |
| A machine may ask for the address it had | dhcp_two | Confirmed, section 3.2. A server SHOULD refuse an address from the wrong network, and MUST stay silent if the network is right but it has no record of the machine (4.3.2) | same |
| Ports 67 and 68 | dhcp_two | Confirmed, section 4.1 | same |
| A router as an access point: LAN port to LAN port, DHCP off, own free address on the main network | dhcp_two | Confirmed | https://www.tp-link.com/us/support/faq/1384/ |
| Double NAT: two private networks; trouble with online games and forwarding, and with programs that open ports (UPnP) | two_routers | Confirmed | https://support.google.com/googlehome/answer/6277579?hl=en, https://kb.netgear.com/30186/What-is-Double-NAT-and-why-is-it-bad |
| Mended with bridge mode or access point mode | two_routers | Confirmed | https://kb.netgear.com/30187/How-to-fix-issues-with-Double-NAT |
| The same network on both sides of a router gives no internet; change one | two_routers | Confirmed: "the two devices can conflict, preventing internet access" | https://www.tp-link.com/us/support/faq/1556/ |
| 100.64.0.0/10 is for providers' shared address translation | two_routers | Confirmed. First and last address are our arithmetic | https://www.rfc-editor.org/rfc/rfc6598.txt, sections 1 and 7 |
| Some games and calls fail behind a provider's NAT | two_routers | Confirmed in tests from 2013 | https://www.rfc-editor.org/rfc/rfc7021.txt |
| Guest network with a box for access to the local network; empty means no access | guest_network | Confirmed. TP-Link says what ticking the box allows; that empty means no is our reading there. Netgear: "this check box is cleared by default" | https://www.tp-link.com/us/user-guides/archer-ax20&ax1800_v1/chapter-6-guest-network, https://kb.netgear.com/31579/How-do-I-set-up-a-guest-network-on-my-Orbi-WiFi-System |
| 90 metres fixed, 100 metres in all | wall_sockets | Confirmed at a maker of cable testers. The TIA standard itself costs money and was not read | https://www.flukenetworks.com/blog/cabling-chronicles/channel-permanent-link-patch-cords-mptl-e2e-oh-my |
| Sender and probe; a tester that names the socket | wall_sockets | Confirmed | https://www.flukenetworks.com/blog/cabling-chronicles/best-cable-tracking |
| Each socket is labelled with where it ends, and there is a list | wall_sockets | Confirmed, same maker, about ANSI/TIA/EIA-606-A | https://www.flukenetworks.com/blog/cabling-chronicles/your-burden-proof-lies-documentation |
| DICOM ports 104 and 11112 | xray_pictures | Confirmed on the page itself, PS3.8 section 9.1.1: "port number 104 (decimal), if the operating system permits access to privileged ports", "otherwise it is recommended that they use the "registered" port number 11112". Ports "shall be configurable". IANA lists 104 as acr-nema and 11112 as dicom | https://dicom.nema.org/medical/dicom/current/output/html/part08.html, https://www.iana.org/assignments/service-names-port-numbers/service-names-port-numbers.csv |
| Port 2762 for DICOM over TLS | xray_pictures | Confirmed, PS3.15 | https://dicom.nema.org/medical/dicom/current/output/html/part15.html |
| Encryption is possible and not demanded | xray_pictures | Confirmed: "merely facilitates the use of encryption but does not mandate it" | https://www.dicomstandard.org/using/security |
| AE titles; unknown ones may be refused | xray_pictures | Confirmed, PS3.8 sections 7.1.1.3 and 7.1.1.4, and the reason "calling-AE-title not recognized" | part08.html |
| A kind of ping: C-ECHO | xray_pictures | Confirmed, PS3.7: "to verify end-to-end communications" | https://dicom.nema.org/medical/dicom/current/output/html/part07.html |
| Used in X-ray and in dentistry | xray_pictures | Confirmed | https://www.dicomstandard.org/about |
| American federal agencies must take settings pages off the internet or put a separate check in front; a separate network is recommended | remote_page | Confirmed ("CISA recommends an isolated management network"), BOD 23-02, 2023-06-13 | https://www.cisa.gov/news-events/directives/binding-operational-directive-23-02 |

### Left out

| What | Why |
| --- | --- |
| "The fastest answer wins" (dhcp_two) | Not in RFC 2131. The note says that a machine may wait and pick one |
| What Linux forgets when `ip address add` is used and the machine restarts (saved_settings) | Not said on the manual pages read. sysctl and firewalld are used as examples instead |
| Guest networks and access points in OpenWrt | The pages answered with a bot check and were not read |
| `ip http access-class ipv4 10`, the form on newer switches (remote_page) | The entry itself could not be quoted, only a search summary. The older form in the note is quoted from Cisco's page |
| `switchport protected` (guest_network) | Confirmed, but it is not needed here |
| Setting up SSH on a Cisco router (remote_page) | Not looked up. The note says that it must be done first |
| Sockets and colours, T568A and T568B, how a cable is fixed to a panel (wall_sockets) | Not looked up |

Not tied to a page: that a panel has no power, that many home boxes save by themselves, that a copy
of the settings should lie elsewhere, that guest networks often have a speed limit, that the
browser may warn about the name in a tunnel, and the advice on passwords and updates.

Links shown to players: Cisco's DHCP chapter and TP-Link's access point page (dhcp_two), Cisco's page on configuration
files and firewalld's short page (saved_settings), Google's double NAT page (two_routers),
TP-Link's guest network page and Cisco's ACL samples (guest_network), Fluke Networks on tracing
cables (wall_sockets), DICOM's "about" and security pages (xray_pictures), WireGuard's quick start
and CISA's directive (remote_page).

Also: `end` was added before `show ip access-lists` in `between_networks` and `firewall`, as in the new notes.

## Checked on 2026-12-23: cable length and lease times

For the note `cable_length`, written later the same day, and for one about lease times that is not written yet. The rules are in the engine (`sim/cable_length.gd`, `sim/leases.gd`).

### Cable length

| Claim | Note | Result | Page |
| --- | --- | --- | --- |
| Copper Ethernet at 10, 100 and 1000 Mbps goes 100 metres | cable length | Confirmed: "328 ft (100 m)" in every copper row of the table | cisco.com, support/docs/switches/catalyst-6500-series-switches/12027-53.html |
| Fibre goes further, and how far depends on the kind | cable length | Confirmed: 1000BASE-SX 220 to 550 m on multimode, LX/LH up to 10 km on single-mode | same |
| A link light does not prove that the cable is good | cable length | Confirmed: "A link light does not guarantee that the cable is fully functional." | same |
| A port on a poor cable can lose and regain its link again and again | cable length | Confirmed for a cable that works "at a marginal level": many packet errors, or "the port constantly flaps (loses and regains link)". The page says it of a cable under physical stress, not of one that is too long | same |
| A cable that is too long shows as late collisions | cable length | Confirmed, for half duplex | same, and docs/internetworking/troubleshooting/guide/tr1904.html |
| 100 metres is what the standard promises, not where every link dies | cable length | Confirmed: reliable "up to at least 100 meters", and no standard says what 1000BASE-T does beyond it. With a special thick cable 140 m worked on all the equipment they tried, and at 200 m not all of it got a link. A change of equipment or of its software can end it | panduit.com, white paper COAT9, Beyond the Standards |
| 90 metres in the wall, 100 in all | cable length | Confirmed earlier, see wall_sockets | flukenetworks.com |

The game's own figures, in `data/balance.json`: copper is sure to 100 m and has no link from 200 m. In between it is away
for a part of every ten minutes that grows with the length. The 200 rests on the Panduit test. The ten minutes and
the even growth are made up, so the note has to say so. Fibre is 550 m, the longest SX figure.

Left out: "a cable that is a little too long works at 100 Mbps and fails at a gigabit". Only blogs say it.

Added when the note was written, 2026-12-23:

| Claim | Result | Page |
| --- | --- | --- |
| `show interfaces counters errors` | Confirmed: named on the page as the way to see alignment errors, FCS errors and late collisions, which can mean a bad or damaged cable | cisco.com, 12027-53.html |
| `show interfaces status` | Confirmed: speed, duplex and port status | same |
| `ip monitor link` | Confirmed: `ip monitor [ all \| OBJECT-LIST ]`, link is one of the objects, and it "dumps state changes" | man7.org, man8/ip-monitor.8.html |
| Numbers that count the length are printed on the outside of a cable | Confirmed only for telephone cable: "sequentially numbered length markers" are required | law.cornell.edu, 7 CFR 1755.390 (n)(3) |
| The same for network cable, and that some count in feet | Search results only: resellers' data sheets, some with metres and some with every second foot. No page of a manufacturer was opened. The note says "Not every cable has numbers on it, and some count in feet" | none |
| Glass does not conduct, and lightning does not follow it | Confirmed for fibre without metal in it. Armoured fibre has metal and must be earthed | gomultilink.com, a maker of fibre fittings. Rolf's conversation, not the note |

Added with the storm, 2026-12-23:

| Claim | Result | Page |
| --- | --- | --- |
| Lightning close by can break equipment at the ends of copper that goes between buildings | Confirmed: wires that pass between buildings need special consideration, and the pulse in unshielded conductors can destroy electronic devices | cisco.com, lan/cisco9610/hardware/9610-preparing-for-install.html |
| It comes in through wires, pipes and the ground, and a surge can damage electronics well away from the strike | Confirmed | weather.gov/safety/lightning-indoors |
| Do not unplug anything during a thunderstorm | Confirmed | same |
| Some outdoor fibre has metal in it that must be earthed | Confirmed, see the row about glass above | gomultilink.com |

The claim that a switch sends everything out again, so that the 100 metres begin anew, was not looked up on a page.

### Lease times

| Claim | Note | Result | Page |
| --- | --- | --- | --- |
| `lease 30`, `lease {days [hours [minutes]] \| infinite}` | lease times | Confirmed, in DHCP pool configuration. One day when nothing is said | cisco.com, ios-xml/ios/ipaddr_dhcp/configuration/15-mt/.../config-dhcp-server.html |
| `show ip dhcp binding` | dhcp, lease times | Confirmed: shows the lease's expiration date and time | same |
| `show ip dhcp pool` | lease times | Confirmed: information about the address pools | same |
| `clear ip dhcp binding *` | lease times | Confirmed: deletes automatic bindings from the database | same |
| A full pool is cured with a larger one | lease times | Confirmed: "Verify that the address pool is not exhausted. If necessary, recreate the pool to create a larger pool of addresses." | same |
| `dhcp-range=...,12h`; 45m, 1h, 2d, 1w or infinite; one hour when nothing is said for IPv4; two minutes at the least | dhcp, lease times | Confirmed | thekelleys.org.uk/dnsmasq/docs/dnsmasq-man.html |
| The server keeps the address for its machine until the time is up, and tries to give the same one back | lease times | Confirmed: it "guarantees not to reallocate that address within the requested time" | RFC 2131, 2.2 |
| The machine asks to keep it when half the time has gone | lease times | Confirmed: T1 is 0.5 of the lease, T2 is 0.875 | RFC 2131, 4.4.5 |
| When the time is up without an answer, the machine must stop using it | lease times | Confirmed | RFC 2131 |

Where the game differs, for the note: a new time counts at once for leases that are out already, from when each was last
renewed. A real server keeps what it has promised, so old leases stay until their own time is up.

Read again on 2026-12-23 for the note `leases`, both pages through a fetch that quotes them:

| Claim | Note | Result | Page |
| --- | --- | --- | --- |
| `lease {days [hours [minutes]] \| infinite}`, so `lease 0 8` is eight hours; one day when nothing is said | leases | Confirmed | cisco.com, config-dhcp-server.html (15-mt) |
| `clear ip dhcp binding {address \| *}`: one address, or all automatic bindings | leases | Confirmed | same |
| `show ip dhcp binding [address]`, `show ip dhcp pool [name]` | leases | Confirmed | same |
| dnsmasq: 45m, 1h, 2d, 1w or infinite; one hour for IPv4 when left out; two minutes at the least | leases | Confirmed | thekelleys.org.uk/dnsmasq/docs/dnsmasq-man.html |

Left out: where dnsmasq keeps its list of leases. The part of the page that was read does not say.

### Helping somebody on the phone

Read on 2026-12-24 for the note `by_phone`, through a fetch that quotes the page.

| Claim | Result | Page |
| --- | --- | --- |
| Change one thing at a time, and look after each change | Confirmed: "devise a plan in which only one variable is manipulated", "Whenever you change a variable, be sure to gather results" | cisco.com, internetworking/troubleshooting/guide/tr1901.html. An old guide, still there |
| Ask those who are affected | Confirmed: "Ask questions of affected users, network administrators, managers, and other key people" | same |
| Have a drawing of the network | Confirmed: "Do you have an accurate physical and logical map of your internetwork?" | same |
| `show ip interface brief`, `show interfaces ... description`, `show mac address-table interface ...`, `show lldp neighbors`, `ip address show`, `ip route show` | Confirmed in earlier rounds | see `wall_sockets` and the first round |
| A ring of cables between switches can bring a network down | Confirmed: "leads to a network down situation in the affected L2 domain" | cisco.com, support/docs/lan-switching/spanning-tree-protocol/28943-170.html |
| Spanning tree shuts one of the ways | Confirmed: "The purpose of STP is to block redundant ports" | same |

Pay, for the figures in `data/zeb.json`: the full employer's contribution was 32.42 percent in 2008, confirmed (IFAU, and the government's bills on lagen.nu).
Holiday pay was 12 percent of the pay, confirmed (the vacation act as it stood before the bill 2009/10:4, quoted on lagen.nu).
Not confirmed: about 70 kr an hour for somebody who is sixteen, which only rests on forum posts from that time.

### How long a lease lasts, in the older note

Read on 2026-12-25, for `left_out` in the note `dhcp`. It said that a lease in the game lasts as long as the cable and the settings do. That has only been so without a time since the school was built.

| Claim | Result | Page |
| --- | --- | --- |
| A real lease nearly always has an end time | Confirmed for what is set from the start: one hour in dnsmasq, "If not given, the default lease time is one hour for IPv4". Cisco: one day, see "Lease times" above, not read again | thekelleys.org.uk/dnsmasq/docs/dnsmasq-man.html |
| The machine asks to keep it before the time is up | Confirmed in an earlier round (RFC 2131, 4.4.5), not read again | see "Lease times" above |
| A server keeps what it has promised, so an old lease keeps its old time (Jocke at the school) | Confirmed: it "guarantees not to reallocate that address within the requested time" | RFC 2131, 2.2 |
| A server can always give one machine the same address | Confirmed: "allows a machine with a particular hardware address to be always allocated the same hostname, IP address and lease time" | dnsmasq-man.html |

### How a fibre may be bent

Read on 2026-12-24 for `left_out` in the note `cable_length`, when the fibre at the sawmill began to be put up by hand.

| Claim | Result | Page |
| --- | --- | --- |
| Ten times the diameter of the cable is the smallest radius once it is up | Confirmed: "When not under tension (after installation), the minimum recommended long term bend radius is 10 times the cable diameter" | thefoa.org, tech/ref/install/bend_radius.html |
| Too sharp a bend breaks it or makes it lose light | Confirmed: "broken fibers, fibers with higher loss due to stress and cable structural damage" | same |

The figures from cisco.com and corning.com were only seen in a list of search results, not on the pages, and are not used.

### An address that was typed in, or asked for

Read on 2026-12-25 for the note `typed_or_handed`.

| Claim | Result | Page |
| --- | --- | --- |
| `ip address dhcp`, on the port | Confirmed: "Acquires an IP address on an interface from DHCP." | cisco.com, ios-xml/ios/ipaddr_dhcp/configuration/15-mt, config-dhcp-client.html |
| `ip address 192.168.1.10 255.255.255.0` | Confirmed in an earlier round, not read again | see `static_address` |
| `DHCP=yes`, and no asking when the line is missing | Confirmed: "Enables DHCPv4 and/or DHCPv6 client support", "Defaults to "no"" | man7.org, systemd.network(5) |
| `Address=` with the length after a slash, `Gateway=`, `DNS=`, files in /etc/systemd/network | Confirmed, also in examples 1 and 2 | same |
| One file for each wireless network (`left_out`) | Confirmed: `SSID=` under [Match] is "matching the SSID of the currently connected wireless LAN", and the first file that matches is used | man7.org, systemd.network(5) |
| `networkctl reload` sets up the ports whose file has changed | Confirmed: "all interfaces that matched the file are reconfigured" | man7.org, networkctl(1) |
| `networkctl status` | Confirmed: it shows the link, the addresses and DNS | same |

Not confirmed, and not in the note: the same choice with `nmcli`. The page with its examples did not show it.

### Asking for an address again

Read on 2026-12-25 for the note `ask_again`, through a fetch that quotes the pages.

| Claim | Result | Page |
| --- | --- | --- |
| `ipconfig /renew` renews the DHCP configuration, only on computers that get their address by themselves | Confirmed: "Renews DHCP configuration for all adapters ...", "available only on computers with adapters that are configured to obtain an IP address automatically" | learn.microsoft.com, windows-server/administration/windows-commands/ipconfig |
| A Windows computer (2000, XP, Server 2003) without a DHCP server gives itself an address in 169.254.0.0 to 169.254.255.255 with the mask 255.255.0.0 | Confirmed | learn.microsoft.com, windows-server/troubleshoot/how-to-use-automatic-tcpip-addressing-without-a-dh |
| It goes on asking by itself | Confirmed, with two figures: every three minutes in two of the page's examples and every five in the third; "every five minutes" in the reference for programmers. The note says "every few minutes" | same, and win32/api/iptypes/ns-iptypes-ip_per_adapter_info_w2ksp1 |
| `renew dhcp <port>` on Cisco renews the lease, and fails when the port was never given one | Confirmed: "Interface does not have a DHCP originated address" | cisco.com, ios/12_2sb/12_2sba/feature/guide/sbahcprr.html |
| `dhclient -r` gives back the address and stops the program; the port may be named last | Confirmed | manpages.debian.org, bookworm, dhclient(8) |

169.254 is not shown in the game: a computer without an address stands without one, and the note says what is different.
That a computer asks when its cable is plugged in is confirmed for the Windows of today ("These events trigger the DHCP client to take an action, such as
attempting to renew a DHCP lease": learn.microsoft.com, powershell/module/nettcpip/set-netipv4protocol). For Windows XP it was only seen in search results.

## Checked on 2026-12-23: chapter 2 stage (c), notes 1 to 4

For `way_back`, `router_log`, `access_list` and `copies`. The pages were opened through a fetch tool that returns passages, not
read whole in a browser. "Form" means that the page shows the same command with other values.

### Commands

| Command | Note | Result | Page |
| --- | --- | --- | --- |
| `ip route 0.0.0.0 0.0.0.0 a.b.c.d` | way_back | Form confirmed, `ip routing` must be on | cisco.com, support/docs/ip/routing-information-protocol-rip/16448-default.html |
| `ip default-gateway a.b.c.d` | way_back | Form confirmed: "must only be used when ip routing is disabled". The page says it of a router. That it goes for a switch that does not route is our reading | same |
| `show ip route` | way_back | Confirmed: "Gateway of last resort is ..." and "is not set" | same |
| `ip route show`, `ip route get ADDRESS`, `ip route add default via 192.168.1.1 dev eth0` | way_back | Confirmed: get "prints its contents exactly as the kernel sees it" | man7.org, man8/ip-route.8.html |
| `tcpdump -n -i eth0 'host ...'` | way_back | Confirmed in parts: `tcpdump -n 'host 192.0.2.1'` is an example, `-i` picks the card | tcpdump.org/manpages/tcpdump.1.html |
| `log` at the end of a list line | router_log, access_list | Confirmed: first packet at once, later ones counted and reported every five minutes, costs processor time | sec.cloudapps.cisco.com, access_control_list_logging.html |
| `access-list 102 deny ip any any log` | router_log | Confirmed in parts: an explicit deny is recommended, "Only packets denied by explicit deny statements are counted", `log` is said to go on the deny line | cisco.com, 15-sy/sec-data-acl-15-sy-book/sec-create-ip-apply.html |
| `service timestamps log datetime localtime show-timezone` | router_log | Confirmed, word for word. A star when the clock is not set, UTC when nothing else is said | cisco.com, E-Learning/.../cmdrefs/service_timestamps.htm |
| `logging buffered 16384`, `logging host`, `show logging` | router_log | Forms confirmed. "newer messages overwrite older messages after the buffer is full", the oldest is shown first | cisco.com, td/docs/routers/access/wireless/software/guide/SysMsgLogging.html |
| `ntp server a.b.c.d` | router_log | Form confirmed | cisco.com, 15-mt/bsm-15-mt-book/bsm-time-calendar-set.html |
| `insert rule`, `add rule`, `delete rule ... handle N`, `nft -a`, `list chain` | router_log, access_list | Confirmed. `nft -a list ruleset` and `nft delete rule inet filter input handle 5` are examples. `nft -a list chain ...` is put together from two forms | netfilter.org/projects/nftables/manpage.html |
| `log prefix "..."` | router_log | Form confirmed: `log [prefix quoted_string]`. "This is a non-terminating statement, so the rule evaluation continues" | same |
| `ct state new` | router_log | Confirmed in an example: `ct state new tcp dport 22 ...` | same |
| Input chain for the machine itself, forward chain for others | router_log | Confirmed | same |
| `journalctl -k`, `-g`, `-f` | router_log | Confirmed. `-k` implies this start only | man7.org, man1/journalctl.1.html |
| `timedatectl` | router_log | Confirmed | man7.org, man1/timedatectl.1.html |
| `ip access-list extended NAME`, `ip access-group NAME in` | access_list | Confirmed | cisco.com, support/docs/security/ios-firewall/23602-confaccesslists.html |
| Line numbers first on the line, 10, 20, 30 | access_list | Form confirmed: `15 permit 10.5.5.5 0.0.0.255`, first 10 and then steps of 10 | cisco.com, 15-sy/sec-data-acl-15-sy-book/sec-refine-ip-al.html |
| `permit tcp host A host B established` | access_list | Form confirmed from the numbered list. `established` looks at ACK or RST | cisco.com, 26448-ACLsamples.html |
| `copy system:running-config tftp://...` | copies | Form confirmed. Copying back into the running one is a mix of the two | cisco.com, 17-x/syst-mgmt/b-system-management/m_cm-config-files-0.html |
| `archive`, `path`, `maximum 14`, `time-period`, `archive config`, `show archive`, `configure replace flash:... list` | copies | Confirmed. 1 to 14, 10 when nothing is said, the oldest is deleted. `list` shows the command lines applied | cisco.com, 17-x/.../m_cm-config-rollback-0.html |
| `rsync -a --delete --dry-run` | copies | Confirmed: "This option can be dangerous if used incorrectly" | man7.org, man1/rsync.1.html |
| `restic init`, `backup`, `snapshots`, `forget --keep-daily N --prune`, `restore latest --target` | copies | Forms confirmed, also `-r sftp:user@host:/path`. "Losing your password means that your data is irrecoverably lost." Restore writes over what is in the target folder, so the note uses an empty one | restic.readthedocs.io, 030, 040, 045, 050 and 060 |

### Claims

| Claim | Note | Result | Page |
| --- | --- | --- | --- |
| A machine sends straight to its own network and everything else to a gateway | way_back | Confirmed | RFC 1122, 3.3.1.1 |
| A machine can have several gateways | way_back | Confirmed: "MUST support multiple default gateways" | RFC 1122, 3.3.1.2 |
| The simple screen programs on 5900: weak password protection, no encryption | way_back | Confirmed: "cryptographically weak and is not intended for use on untrusted networks", "no protection against observation" | RFC 6143, 2, 7.2.2 and 9 |
| Log lines that are sent can be lost without anybody being told | router_log | Confirmed: no acknowledgment, "some messages may be lost" | RFC 5424, 8.5 |
| Small routers kept a short list with address and port | router_log | Confirmed for one brand: "a temporary log of the Source IP Addresses and Destination Port Numbers for the incoming Internet traffic" | manualsdir.com, manual for a WTR54GS, page 42. The maker's own pages refused the tool |
| The most common guess is a password equal to the user name | router_log | Confirmed: nearly 49 per cent of 103,831 tries | Owens and Matthews, LEET 2008, people.clarkson.edu |
| TFTP has no login | copies | Confirmed | RFC 1350, security considerations |
| Three copies, two kinds of storage, one elsewhere | copies | Confirmed | US-CERT, Data Backup Options, 2012, read in a copy at yorkcounty.gov |
| Keep a copy that is not connected, try it, programs that lock files look for copies | copies | Confirmed. The last part was read in a search result from the same page | cisa.gov/stopransomware/ransomware-guide |
| Records about patients are protected by law | copies | Confirmed, see below | lagen.nu/2008:355 |

### Left out

| What | Why |
| --- | --- |
| That a Cisco router writes port 0 when a line names no port, as `deny ip any any log` does | Only users say it in Cisco's community. If it is so, that line shows who and not on what. The note does not promise the port |
| That the lines in a router's memory are lost when it restarts | Not on the page that was read |
| `write-memory` under `archive` | Not on the page that was read |
| That a router can swap the visitor's address for its own, so that no gateway is needed | Not looked up as a cure for this |
| The nftables wiki | It answered with a bot check. The manual page was used |

## Checked on 2026-12-24: chapter 2 stage (c), the note `updates`

Opened through a fetch tool that returns passages, not read whole in a browser.

| Command or claim | Result | Page |
| --- | --- | --- |
| `show version`, `copy tftp: flash:`, `no boot system`, `boot system flash:FILE`, `write memory`, `reload` | Confirmed, in this order. The copy asks for address and file name, reload asks first, show version is looked at again after it. The settings are to be backed up before | cisco.com, support/docs/routers/3800-series-integrated-services-routers/49044-sw-upgrade-proc-ram.html |
| `configure terminal`, `end` around the two boot lines | From the earlier rounds. The page only says that it is in configuration mode | same |
| `apt-get update`, `upgrade`, `-s` | Confirmed: "resynchronize the package index files", "under no circumstances are currently installed packages removed", simulation only | manpages.debian.org, bookworm/apt/apt-get.8 |
| `/run/reboot-required`, `/run/reboot-required.pkgs` | Confirmed, and no promise that anybody restarts | debian.org, debian-policy/ch-opersys.html, 9.12 |
| `unattended-upgrade --dry-run -d` | Confirmed: "Just simulate installing updates", extra debug output into the log | manpages.debian.org, bookworm/unattended-upgrades/unattended-upgrade.8 |
| Finding, installing and then checking that it is there | Confirmed: "identifying, prioritizing, acquiring, installing, and verifying the installation of patches" | csrc.nist.gov, SP 800-40 rev. 4, abstract |
| A list of what one looks after, trying one computer first | Ordinary advice, not looked up word for word | |

Left out: that Debian installs updates by itself from the start, and what each kind of computer did in 2008. Not looked up.

## Checked on 2026-12-24: chapter 2 stage (c), the note `router_page`

Opened through a fetch tool that returns passages, not read whole in a browser.

| Command or claim | Result | Page |
| --- | --- | --- |
| `enable secret`, `username NAME secret`, `no ip http server` | Confirmed: "The enable secret command must be used, rather than the older enable password command" | cisco.com, support/docs/ip/access-lists/13608-21.html |
| `control-plane host`, `management-interface GigabitEthernet 0/1 allow ssh https` | Confirmed word for word | same |
| After it no other port takes such traffic, protocols not listed are refused, one can lock oneself out, Cisco Express Forwarding needed, `show management-interface` | Confirmed. "Disabled by default". That any network will do before that is our reading: the page says what changes, not what was | cisco.com, td/docs/ios/security/configuration/guide/sec_mgmt_plane_prot.html |
| `end` | From the earlier rounds. This page writes Ctrl+Z | |
| `ListenAddress`, all addresses without it | Confirmed: "The default is to listen on all local addresses" | man7.org, man5/sshd_config.5 |
| `listen ADDRESS:PORT;` | Form confirmed: `listen 127.0.0.1:8000;` | nginx.org, ngx_http_core_module |
| `passwd` asks for the old one first | Confirmed | man7.org, man1/passwd.1 |
| `ss -l -t -n` | From the earlier rounds | man7.org, man8/ss.8 |
| Passwords from the factory are the same within a line of products and stand in the instructions | Confirmed: "typically identical (shared) among all systems from a vendor or within product lines", "can be found in product documentation" | cisa.gov, alerts/2013/06/24/risks-default-passwords-internet |

## Checked on 2026-12-26: `change_in_use`, `pc_firewall`, `locked_files`

Cisco, netplan, `ss` and Microsoft's pages on today's firewall were opened through a fetch tool that returns passages. The other pages were downloaded and searched for the passage. None was read whole in a browser.

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `configure replace FILE time MINUTES` | change_in_use | Form confirmed: `configure replace nvram:startup-config time 120`. It asks before it goes on, and is "automatically reversed" without a confirm | cisco.com, 17-x/syst-mgmt/b-system-management/m_cm-config-rollback-confirmed-change.html and m_cm-config-rollback-0.html |
| `configure confirm`, `configure revert now` | change_in_use | Confirmed, both outside the settings mode. "Triggers the rollback immediately" | same |
| Saved versions must be set up first | change_in_use | Confirmed: "You must configure a configuration archive before performing this procedure". The second page asks for it only for `archive config` | same |
| In IOS in 2008 | change_in_use | The feature table lists 12.2(33)SRC, 12.2(33)SB, 12.2(33)SXI and 12.4(20)T. The dates were not looked up | same |
| `archive config`, `show archive`, `configure replace flash:NAME-1 list` | change_in_use | From the round for `copies` | m_cm-config-rollback-0.html |
| `show ip dhcp binding` | change_in_use | From the earlier rounds | see `dhcp` |
| `netplan try`, `--timeout` | change_in_use | Confirmed: "automatically rolls it back if the user does not confirm", "Defaults to 120 seconds", and one should "verify if the network configuration has in fact been reverted" | netplan.readthedocs.io/en/stable/netplan-try/ |
| `dhclient -r eth0`, `dhclient eth0` | change_in_use | From `ask_again`. `-r` read again: "Release the current lease and stop the running DHCP client" | manpages.debian.org, bookworm/isc-dhcp-client/dhclient.8 |
| `ip address show` | change_in_use | From the earlier rounds | |
| Order, a real try, a way back, photo, labels, one thing at a time | change_in_use | Ordinary advice, not looked up word for word | |
| `access-list 10 permit 192.168.1.0 0.0.0.255`, `line vty 0 4`, `access-class 10 in`, `show ip access-lists` | pc_firewall | From `nat`, `remote_page` and `firewall` | see those |
| `ufw allow proto tcp from ADDRESS to any port N` | pc_firewall | Form confirmed: `ufw deny proto tcp from 2001:db8::/32 to any port 25`, `ufw allow proto tcp from any to any port 22` | manpages.debian.org, bookworm/ufw/ufw.8, and manpages.ubuntu.com, noble |
| `ufw enable`, `status verbose`, `status numbered`, `delete NUM` | pc_firewall | Confirmed: "enables firewall on boot", "it may drop existing connections (eg ssh)", `ufw delete 3` | same |
| `ss -l -t -n` | pc_firewall | Confirmed again | man7.org, man8/ss.8 |
| XP Service Pack 2: firewall on for all network connections, no answer to ping | pc_firewall | Confirmed: "enabled by default on all network connections", "does not allow incoming ICMP Echo messages". The year is from the round of 2026-12-23 | learn.microsoft.com, bb457029 |
| An answer to ping in ufw | pc_firewall | It lets echo-request in for IPv4. So the note says "many", not "all" | manpages.ubuntu.com, ufw.8 |
| Do not switch it off, let in what is needed | pc_firewall | Confirmed: "Microsoft recommends that you don't disable Windows Firewall" | learn.microsoft.com, windows-firewall/configure-with-command-line and /rules |
| Rules for one program, different rules at the office and on a train | pc_firewall | The first is seen in Microsoft's `program=` examples. The second is general knowledge, not looked up | same |
| `interface`, `shutdown`, `no shutdown`, `show interfaces` | locked_files | Confirmed: "to disable an interface", "To see if an interface is disabled, use the show interfaces privileged EXEC command" | cisco.com, catalyst2960, 12-2_55_se/command/reference/2960_cr/cli3.html |
| `show mac address-table interface` | locked_files | From `wall_sockets` | see that |
| `ip link set eth0 down` | locked_files | Confirmed: "change the state of the device to UP or DOWN" | man7.org, man8/ip-link.8 |
| `find ... -type f -mmin -60 -ls` | locked_files | Each part confirmed: "-n for less than n", "modified less than, more than or exactly n minutes ago". The whole line is ours | man7.org, man1/find.1 |
| `restic snapshots`, `restore ID --target` | locked_files | Confirmed: `restore 79766175 --target /tmp/restore`. The number in the note is that example's | restic.readthedocs.io, 045 and 050 |
| Off the network first, at the switch if there are several, power off only if that cannot be done, memory is lost | locked_files | Confirmed | cisa.gov/stopransomware/ive-been-hit-ransomware |
| Clean ones can get it again | locked_files | Confirmed: "Take care not to re-infect clean systems during recovery" | same |
| The copies may be hit too | locked_files | Confirmed | cert.se/tema/ransomware |
| Do not pay, no guarantee | locked_files | Confirmed by the Swedish police, CERT-SE, the NCSC and No More Ransom | polisen.se (dataintrång), cert.se, ncsc.gov.uk, nomoreransom.org |
| Can take weeks. Most kinds cannot be opened, tools for some | locked_files | Confirmed: "it can take several weeks", "typically have no way of being decrypted by anyone other than the attacker" | ncsc.gov.uk, mitigating-malware-and-ransomware-attacks |
| Report early, before logs are gone. Data protection too | locked_files | Confirmed. CERT-SE names the Swedish authority, IMY. This is advice of today, not of 2008 | polisen.se, cert.se |
| New passwords, find the way in | locked_files | Confirmed: "Reset credentials where required"; identify what was "involved in the initial breach". Doing it from a clean computer is ordinary advice | ncsc.gov.uk, disruptive-cyber-attacks/recovering; cisa.gov |

### Left out

| What | Why |
| --- | --- |
| `configure terminal revert timer` | Not in that form on the pages that were read |
| `show archive config differences` | Only named in passing, without how it is written |
| `netsh advfirewall` with `dir=in` and `localport` | Only other forms were seen on the page. It is also not for XP |
| `restic diff` with two numbers | Only the word was seen in a list, no example |
| Putting files back from a disk that may only be read (`mount -o ro`) | The system "may still write to the device", and how restic takes it was not looked up |
| Keeping locked files because a tool may come later | No page that was read says so |
| The 72 hours for telling the authority | The page of the authority was not opened |

## Facts for the story, checked on 2026-12-23

Not for a note. For the plan of chapter 2 stage (c).

| Question | Result | Page |
| --- | --- | --- |
| Remote service of X-ray equipment then | First modems straight to the machine, and by 2007 more and more VPN between the maker and the hospital. Written about hospitals in the United States. A bare opening to 5900 is not described anywhere, so Corvane is a careless small firm and not the rule | 24x7mag.com, Setting Up Remote Support, 2007-07-14 |
| Port for such a remote desktop | TCP 5900 for VNC | RFC 6143, 2 |
| Were open doors tried all the time in 2008 | Yes. A small firm, a home on DSL and a campus got 298 attacks and 103,831 tries on SSH in about 11 weeks | LEET 2008, as above. Also isc.sans.edu/diary/4408, 2008-05-12 |
| On which ports | Q4 2008: 445, 80, 139, 22, 135, 1433, 8000, 5900, 7212, 25, in that order | infoq.com, 2009-04, from Akamai's report. The report itself was not opened |
| VNC | Used for break-ins in May 2006, more searching on 5901 in July 2007 | isc.sans.edu/diary/1341 and /3093 |
| An update on a Thursday | Yes: MS08-067, Thursday 23 October 2008. File sharing, ports 139 and 445, nobody has to click or log in on XP. Restart needed. Can be taken off again | learn.microsoft.com, ms08-067 |
| Did that update switch the firewall on | **No sign of it.** Service Pack 2 for XP did (2004), and the October update is listed only for SP2 and SP3 | learn.microsoft.com, bb457029 |
| Did that firewall answer ping | Not by itself. It does when file sharing or port 445 is let in | learn.microsoft.com, bb457029 and bb490616 |
| Did it spread by itself in October | Not seen in the first four weeks. The worm Conficker came on about 21 November and did not lock files | caida.org/archive/ms08-067. The date from search results only |
| Files locked for money in 2008 | Yes: Gpcode.ak, detected 4 June 2008, RSA 1024 bits, a text file asking for money. How it spread was not known. No report of a Swedish firm, or of one that spread between computers, was found | securelist.com, 2008-06-05; Wikipedia, Gpcode |
| Mails with a false invoice and a file | Yes, several rounds from July to December 2008. None for just October | Search results only: SANS diary 5051, SonicWALL, eWeek |
| The law on patient records, from 1 July 2008 | Patient records must be kept (3 kap. 1 §), at least ten years after the last entry (3 kap. 17 §, the same in the version of 2010), and handled so that nobody without the right gets at them (1 kap. 2 §). Dental care is included. Until then three years was the rule | lagen.nu/2008:355 and /1985:562 |
| Did the law ask for copies, or for a report when records were lost | Copies yes, a report not found. See "The law on patient records in autumn 2008" below | Checked on 2026-12-26 |
| A copy on a loose disk changed now and then, one at home | Common advice later. Nothing from 2008 was found that says how common it was | Search results only |
| 31 October 2008 a Friday, All Saints' Day the day after | Yes. The law puts it on the Saturday between 31 October and 6 November | Calendar worked out. Search result for lag 1989:253 |
| `uppdatering.example` | The ending is set aside for examples | RFC 2606 |
| The firm's telephone number, 070-174 06 41 | From the numbers that the Swedish Post and Telecom Authority has set aside for books and films. The mobile ones are 070-1740605 to 070-1740699 | pts.se, "Telefonnummer till böcker och filmer", 2026-12-23. **Read as a search result only:** the page itself answered with a bot check. dstny.se gives the same series. Somebody should open the page once |
| The other telephone numbers in the game: 070-174 06 xx, and 08-465 004 xx for the town fibre and the card machine | From the same numbers. The mobile ones are 070-1740605 to 070-1740699, those in Stockholm 08-46500400 to 08-46500499. There are three more series, for 031, 040 and 0980, and none for Gävle and Sandviken (026) | en.wikipedia.org, "Fictitious telephone number", which names two pages of the authority's from 4 September 2020; dstny.se gives the mobile series and says that there are four for fixed telephones. 2026-12-28. The authority's own page was not reached |

### The law on patient records in autumn 2008

Checked on 2026-12-26. It settles what was open on 2026-12-23.

| Question | Result | Page |
| --- | --- | --- |
| Did SOSFS 2008:14 cover dentists | Yes. 1 kap. 1 § names the Dental Care Act (1985:125). In force from 1 July 2008 | maffian.se/Lagar/sosfl2008_14.pdf, a copy of the Board of Health and Welfare's own page, printed 30 March 2014 with changes up to SOSFS 2013:7 |
| Did it ask for copies | Yes, where records are kept in a computer: routines that say how often copies are made, how long they are kept, and how often putting back is tried (2 kap. 16 §). Kept safely and well apart from the originals (17 §). No mark of a later change on either | same |
| Did it say how often, or for how long | No. The clinic decides | same |
| A duty to report lost records | None found in the Patient Data Act or the Personal Data Act (1998:204). The rules on reporting harm to patients were not looked up | riksdagen.se, 2008:355; lagen.nu/1998:204 |
| Weak point | A private copy of the text. The printed one from 2008 was not opened | |

## Checked on 2026-12-26: `static_in_pool`

The Cisco pages were opened through a fetch tool that returns passages. The other pages were downloaded and searched for the passage. None was read whole in a browser.

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `ip dhcp excluded-address LOW HIGH` and with one address | static_in_pool | Confirmed: "to exclude a single IP address or a range of IP addresses". No example with one address on the page | cisco.com, ios-xml/ios/ipaddr/command/ipaddr-cr-book/ipaddr-i1.html |
| `show ip dhcp binding` | static_in_pool | Confirmed: "Displays a list of all bindings" | cisco.com, 15-mt/dhcp-15-mt-book/config-dhcp-server.html |
| `show ip dhcp conflict`, and what happens to the address | static_in_pool | Confirmed: found by ping and gratuitous ARP; "removed from the pool" until an administrator resolves it | cisco.com, ipaddr-cr-book/ipaddr-r1.html and config-dhcp-server.html |
| Cisco pings twice before lending | static_in_pool | Confirmed | config-dhcp-server.html |
| `dhcp-range=LOW,HIGH,12h` | static_in_pool | Form confirmed | thekelleys.org.uk/dnsmasq/docs/dnsmasq-man.html |
| `dhcp-host=MAC,ADDRESS`, may lie outside the range | static_in_pool | Confirmed: "not constrained to be in the range", same subnet needed | same |
| dnsmasq pings before lending | static_in_pool | Confirmed: "By default", ICMP echo request | same |
| `ip neigh show` | static_in_pool | From the earlier rounds | man7.org, man8/ip-neighbour.8.html |
| Server should probe before lending, the machine should probe too | static_in_pool | Confirmed: SHOULD, not MUST | datatracker.ietf.org/doc/html/rfc2131, 2.2 and 3.1 |
| A switched-off machine is not found | static_in_pool | Our conclusion: it cannot answer. Not a sentence in the RFC | |

### Left out

| What | Why |
| --- | --- |
| `ip dhcp pool` with `host` and `client-identifier` or `hardware-address` | Confirmed, but which one is right depends on what the printer sends |
| `clear ip dhcp conflict` | Not seen word for word |
| That a sleeping printer does not answer | Not found, and may be wrong |

### Facts for Zeb's autumn

| Question | Result | Page |
| --- | --- | --- |
| Hours for a 16-year-old who has finished compulsory school, 2008 | 8 a day, 40 a week, free 22-06 or 23-07, 12 hours' night rest, 36 hours' weekly rest, 30 minutes' break after 4.5 hours | AFS 1996:1, 8 and 11 §§ (copy at regionvasterbotten.se, changes to 2000-12-15); repeal in AFS 2012:3, av.se |
| Practice weeks | APU, at least 15 weeks, on the vocational programmes. Not APL | SFS 1992:394 to 2007:305, 5 kap. 15 §, lagen.nu |

## Checked on 2026-12-26: `same_numbers` and `outside_in`

How: the pages were read through a fetch tool that returns passages, so quotes are short.

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `ip address del 192.168.1.1/24 dev eth0` | same_numbers | Form confirmed: "ip address del IFADDR dev IFNAME", the device is required. The page's example writes `delete` | man7.org, man8/ip-address.8.html |
| Private ranges 10/8, 172.16/12, 192.168/16; unique only inside the one that uses them; joining networks may need renumbering | same_numbers | Confirmed, quoted | datatracker.ietf.org/doc/html/rfc1918 |
| `ip address add`, `show ip interface brief`, DHCP pool lines, `ip nat inside source static tcp`, dnsmasq `dhcp-range` | same_numbers | Earlier rounds | |
| `show interfaces` | outside_in | Confirmed: `show interfaces [type number] [first] [last] [accounting]` | cisco.com, ios-xml/ios/interface/command/ir-cr-book/ir-s4.html |
| "up, line protocol is up"; "up, line protocol is down"; "down, line protocol is down"; "administratively down" | outside_in | Confirmed for serial lines: proper condition, no keepalives from the far router, no carrier signal, `shutdown` | cisco.com, internetworking/troubleshooting/guide/tr1915.html |
| `ip link show dev eth0`, `NO-CARRIER` | outside_in | Confirmed: "administratively up, but no physical link is detected" | docs.kernel.org, networking/diagnostic/twisted_pair_layer1_diagnostics.html; man7.org, man8/ip-link.8.html |
| `tracert /d ADDRESS` | outside_in | Confirmed: "/d" stops looking up names. The page never writes `-d` | learn.microsoft.com, windows-commands/tracert |
| `traceroute`, `traceroute -n`, `ping`, `ping -c 4`, `show ip interface brief` | outside_in | Earlier rounds | |

### Left out

| What | Why |
| --- | --- |
| Cisco refuses two ports with overlapping networks | No official page that was read says so |
| `state UP` / `state DOWN` in the output of `ip link show` | Not seen in a sample |
| "Down/down" as the Ethernet way of saying "no cable" | Only the page about serial lines was read, so the note says "no signal" |
| That routers often do not answer ping, as a claim about routers | Not looked up. The note says that some machines are set not to answer (`pc_firewall`) and that some routers do not answer a trace (`two_routers`) |

`configure terminal` and `exit` in same_numbers are from the earlier rounds.

## Checked on 2026-12-27: `watching` and `own_network`

How: the Linux, net-snmp, netcat, RFC, Nagios and OpenBSD pages and the two plugin source files were downloaded and searched for the passage. The Cisco pages were read through a fetch tool that returns passages. None was read whole in a browser.

| Command or claim | Note | Result | Page |
| --- | --- | --- | --- |
| `ping -c 1 -W 2 ADDRESS` | watching | Confirmed: `-c count`; `-W timeout` is "Time to wait for a response, in seconds", and only counts when nothing answers (iputils 20250605) | https://man7.org/linux/man-pages/man8/ping.8.html |
| `nc -zv ADDRESS PORT` | watching | Confirmed: `-z` "Only scan for listening daemons, without sending any data", `-v` "more verbose output"; example `nc -zv host.example.com 20-30`, with "succeeded!" and "Connection refused" | https://manpages.debian.org/bookworm/netcat-openbsd/nc.1.en.html and https://man.openbsd.org/nc.1 |
| `snmpget -v 2c -c WORD HOST sysUpTime.0` | watching | Confirmed: `-v 1 \| 2c \| 3`, `-c community` for v1 and v2c; example `snmpget -c public -v 1 localhost sysUpTime.0` | http://www.net-snmp.org/docs/man/snmpcmd.html and snmpget.html |
| `snmpwalk -v 2c -c WORD HOST system` | watching | Confirmed: example `snmpwalk -Os -c public -v 1 zeus system` | http://www.net-snmp.org/docs/man/snmpwalk.html |
| `sysUpTime` is the uptime of the SNMP service | watching | From the standard meaning (time since the management part was last started). **Not read on a page in this round** | none |
| `check_ping -H HOST -w MS,PL% -c MS,PL%` | watching | Confirmed in the program's own help text: usage line; threshold is round trip in ms and packet loss in percent. The project's web manual did not answer | https://github.com/monitoring-plugins/monitoring-plugins (plugins/check_ping.c) |
| `check_tcp -H HOST -p PORT` | watching | Confirmed in the usage line | https://github.com/monitoring-plugins/monitoring-plugins (plugins/check_tcp.c) |
| `ip sla 1`, `icmp-echo ADDRESS`, `frequency SECONDS`, `ip sla schedule 1 life forever start-time now` | watching | Confirmed, with example lines. No default for `frequency` on the page, so none is claimed. No responder needed on the target | https://www.cisco.com/c/en/us/td/docs/routers/ios/config/17-x/ip-addressing/b-ip-addressing/m_sla_icmp_echo.html |
| `tcp-connect ADDRESS PORT control disable` | watching | Confirmed. The page's example: target not a Cisco device and a well-known port, so no control message is needed | https://www.cisco.com/c/en/us/td/docs/routers/ios/config/17-x/ip-addressing/b-ip-addressing/m_sla_tcp_conn.html |
| `show ip sla statistics` | watching | Confirmed: "display the current operational status and statistics"; syntax `show ip sla statistics [operation-number] [details]` (page dated 2007-09-07) | https://www.cisco.com/c/en/us/td/docs/ios/ipsla/command/reference/sla_book/sla_04.html |
| `snmp-server community WORD ro` | watching | Confirmed: syntax `[ro \| rw]`, example with `ro`. The page writes it in small letters | https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/snmp/configuration/xe-17-x/snmp-xe-17-book/nm-snmp-cfg-snmp-support.html |
| `snmp-server host ADDRESS version 2c WORD` | watching | Confirmed: syntax and examples | https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/snmp/configuration/xe-17-x/snmp-xe-17-book/nm-snmp-cfg-snmp-support.html |
| `snmp-server enable traps snmp linkup linkdown` | watching | Confirmed in this word order | https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/snmp/configuration/xe-17-x/snmp-xe-17-book/nm-snmp-cfg-snmp-support.html |
| Versions 1 and 2c send the word in plain text | watching | Confirmed: "trivial authentication based on plain-text community strings", 8.2 | https://www.rfc-editor.org/rfc/rfc3410.txt |
| A real watcher checks again before it raises the alarm | watching | Confirmed: soft and hard states, `max_check_attempts` | https://assets.nagios.com/downloads/nagioscore/docs/nagioscore/4/en/statetypes.html |
| A router answers for its own address whatever is behind it; the watcher cannot report its own death | watching | Our conclusion, not quoted from a page | none |
| Management plane; in band or out of band | own_network | Confirmed: "The management plane consists of functions that achieve the management goals of the network"; "accessed in-band or out-of-band on a physical or logical management interface" | https://www.cisco.com/c/en/us/support/docs/ip/access-lists/13608-21.html |
| Keep management apart from user traffic | own_network | Confirmed: "Use out-of-band management to separate network administration traffic from normal user traffic." | https://sec.cloudapps.cisco.com/security/center/resources/IOS_XE_hardening |
| `control-plane host`, `management-interface GigabitEthernet 0/1 allow ssh https`, `show management-interface` | own_network | From the earlier round (confirmed word for word there). Not opened again | https://www.cisco.com/c/en/us/td/docs/ios/security/configuration/guide/sec_mgmt_plane_prot.html |
| `[Match] Name=`, `[Network] Address=`, files in /etc/systemd/network | own_network | Confirmed, example 1 | https://man7.org/linux/man-pages/man5/systemd.network.5.html |
| `ip address add .../24 dev eth1`, `ip address show dev eth1` | own_network | Form confirmed | https://man7.org/linux/man-pages/man8/ip-address.8.html |
| `ip link set eth1 up`, `ss -l -t -n` | own_network | Earlier rounds (`ss` options read again) | man7.org, man8/ip-link.8 and ss.8 |
| `ListenAddress` in sshd_config, and every address by default | own_network | Confirmed: "The default is to listen on all local addresses" | https://man.openbsd.org/sshd_config |
| Two ports are not joined unless somebody joins them; breaking out of a machine | own_network | Our conclusion / the game's model, not quoted from a page | none |

### Left out

| What | Why |
| --- | --- |
| `snmp-server group NAME v3 priv` | Confirmed (IOS XE hardening guide), but useless without a `snmp-server user` line, and that one was only seen in an IOS example with MD5. The note says only that version 3 can do better |
| `snmp-server community ... RO` in capitals | The page writes `ro` |
| The default of `frequency` | Not on the page |
| That many routers do not answer ping from the internet | Not looked up. The note says that some machines are set not to answer (`pc_firewall`) |
| "Every minute or so" | No page read gives an interval. The note says "at intervals" |
| A loopback interface as the management interface | Cisco advises it, but the game has none |

## Name search, 2026-12-27

| Name | Result |
| --- | --- |
| Bergfors G240 | No server or computer product found. Searched as the exact phrase, as a server maker "Bergfors", and as a "G240" tower server. A joinery, Bergfors Snickerifabrik AB in Skillingaryd, exists and makes nothing of the kind. This is a web search, not a trade mark search |
| Kvarnbackens Tandvård | No clinic of that name found |

## Checked on 2026-12-28: `old_pulls_new` and `beside_the_old`

| What | Note | Result | Page |
| --- | --- | --- | --- |
| `test cable-diagnostics tdr interface ...`, `show cable-diagnostics tdr interface ...` | old_pulls_new | Confirmed: "to run the Time Domain Reflector (TDR) feature on an interface"; "to display the Time Domain Reflector (TDR) results"; "supported only on 10/100 and 10/100/1000 copper Ethernet ports" | https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960/software/release/12-2_55_se/command/reference/2960_cr/cli3.html and cli2.html |
| `show interfaces counters errors` | old_pulls_new | From an earlier round | cisco.com, 12027-53.html |
| `ethtool --cable-test eth0` | old_pulls_new | Confirmed: "Perform a cable test and report the results"; "depends on the capabilities of the network interface"; "the approximate distance to the fault may be reported" | https://man7.org/linux/man-pages/man8/ethtool.8.html |
| Not more than about 11 kilos of pull, no sharp corners | old_pulls_new | Confirmed: "pulling tension must be less than 25 pounds"; "must not be pulled around sharp corners or kinked" | https://www.thefoa.org/tech/ref/premises/install.html |
| A hole in a fire wall is sealed again | old_pulls_new | Confirmed: "Penetrations of firewalls always require firestopping" | same |
| Pulling the new cable with the old one, two people, a string left in the pipe | old_pulls_new | Ordinary practice, not quoted from a page | none |
| `show mac address-table interface ...`, `show interfaces status`, `show interfaces ... description` | beside_the_old | From earlier rounds | see `wall_sockets` |
| `ping`, once a second, a summary after Ctrl and C; `ip neigh show` | beside_the_old | From earlier rounds | man7.org, man8/ping.8 and ip-neighbour.8 |
| Many switches wait half a minute before a port lets anything through | beside_the_old | Confirmed as a sum: listening and learning take one forward delay each, and "Forward-delay time: 15 seconds" is the default | https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960/software/release/12-2_55_se/configuration/guide/scg_2960/swstp.html |
| Two cables between two switches make a ring | beside_the_old | From an earlier round | cisco.com, 28943-170.html |

### Left out

| What | Why |
| --- | --- |
| Port Fast, which takes the half minute away | Confirmed on the page, but it needs a warning of its own |

## Checked on 2026-12-28: the command line (`data/cli.json` and the note `command_line`)

Three ways, and the row says which:

- **Page:** opened and read as text on 2026-12-28. This goes for Cisco Press, man7.org, Debian and docs.kernel.org.
- **Reader:** quoted from the page on cisco.com by the lead's page reader on 2026-12-28 (`notes/cli_page_checks.md` outside the repository). Base:
  td/docs/switches/lan/catalyst2960/software/release/12-2_55_se/configuration/guide/scg_2960/. "Summary" is weaker: it was not seen word for word.
- **Search:** only text that the search tool gave from the page. The page was not opened. These have to be opened before a release, or taken out.

Port names, VLAN numbers and names are ours.

### Cisco

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| Prompts `>`, `#`, `(config)#`, `(config-if)#`, `(config-vlan)#`; `disable` | Reader | Confirmed, table 1-1 | swcli.html |
| `(config-if-range)#` | Page | Confirmed | ciscopress.com, article 3004580, seqNum 4 |
| `?` after letters and after a blank, Tab, words shortened until they are the only one | Reader | Confirmed: `di?` lists `dir disable disconnect` | swcli.html |
| `% Ambiguous command: "..."`, `% Incomplete command.`, `% Invalid input detected at '^' marker.` | Reader | Confirmed. That the mark stands under the first letter that does not fit follows from "marks the point of the error". No picture of it was seen | swcli.html |
| `conf t`, `interface fa0/6`, `show interface trunk` as short forms | Page | Confirmed, word for word in the examples | ciscopress.com, article 3089357, seqNum 5 and 7 |
| `Enter configuration commands, one per line.  End with CNTL/Z.` | Page | Confirmed, example 4-38 | article 3089357, seqNum 7 |
| `hostname L2Switch2`, and the prompt changes at once | Page, Reader | Confirmed on a Catalyst 2960 | article 3004580, seqNum 4; swadmin.html |
| `vlan 10`, `name Sales`, and a new `vlan 30` without going back first | Page | Confirmed: "you do not have to exit back to global configuration mode to execute this command" | article 3004580, seqNum 4 |
| A new VLAN is made when one leaves its mode | Page | Confirmed: "you must exit from VLAN sub-configuration mode to create the VLAN". The game makes it at once, and the note says so | article 3089357, seqNum 7 |
| `no vlan 10` | Page, Reader | Confirmed | article 3089357, seqNum 7; swvlan.html |
| `interface range fastethernet 0/2 - 4`, with and without a blank after the type | Page, Reader | Confirmed | article 3004580, seqNum 4; swint.html |
| `interface range` needs the blank before the hyphen: `0/1-4` "is not a valid range" | Search | The Reader has the form with the blank. Since the second round the game takes both | swint.html |
| `interface range fastethernet0/1 - 3 , fastethernet0/7 - 8` | Search | A comma between several, each with its type | swint.html |
| `switchport mode access`, then `switchport access vlan 10`; `switchport mode trunk` | Page | Confirmed, in this order | article 3089357, seqNum 5 |
| `switchport access vlan 30` makes a VLAN that is not there | Reader | Confirmed: "the new VLAN is created". What the switch prints was not found, so the line is ours | swvlan.html |
| `switchport trunk allowed vlan` with `add` and `remove`, commas and hyphens; `switchport trunk native vlan` | Earlier round | See the fifth round | |
| `do show vlan brief` at `(config)#` and `(config-vlan)#`, `do show interface trunk` at `(config-if)#` | Page | Confirmed, word for word | article 3089357, seqNum 7 |
| `do configure terminal` is refused | Search | "cannot use the do command to execute the configure terminal command" | ios-xml/ios/fundamentals/command/cf_command_ref/D_through_E.html |
| `do copy running-config startup-config` works | Search | The same page has it as an example, and elsewhere says that `do` cannot run copy. Not settled | same |
| The columns of `show vlan brief`, `default`, `VLAN0010` for one without a name, `active`, four ports in a row | Page | Confirmed, examples 4-24 to 4-28 | article 3089357, seqNum 7 |
| Trunks are not among the ports in `show vlan brief` | Page | In example 4-24 the trunk Fa0/1 is missing. That this is the reason follows from example 4-29 | same |
| The columns of `show interfaces trunk`; a trunk without a link is missing from it | Page | Confirmed, examples 4-29 to 4-31. The fourth list, about spanning tree, is left out, and the note says so | same |
| `show interfaces status`: Port, Status, Vlan | Reader | Headings and `notconnect` as a summary. Name, Duplex, Speed and Type are left out, since the game has nothing to put there. `connected` was only seen through search, and the word trunk in the column Vlan is ours | 2960_cr/cli2.html |
| `show running-config`: `Building configuration...`, `Current configuration : 96 bytes`, `!`, `hostname`, a blank before what belongs to a port, `end` | Page | Confirmed, examples 4-30 and 1-11 | article 3089357, seqNum 7; article 2832408, seqNum 5 |
| `show running-config interface fa0/5` | Page | Confirmed, example 4-30 | article 3089357, seqNum 7 |
| `copy running-config startup-config`, `write memory`, `reload` | Page, earlier rounds | Confirmed. What they print is ours, but for the next row | article 2832408, seqNum 5 |
| `Proceed with reload? [confirm]` | Reader | Confirmed, word for word | cf_command_ref/R_through_setup.html |
| `spanning-tree vlan 1` turns spanning tree on in one VLAN, and `no spanning-tree vlan 1` turns it off, in `(config)#` | Page | Confirmed: "Use the no spanning-tree vlan *vlan-id* global configuration command to disable spanning tree on a specific VLAN, and use the spanning-tree vlan *vlan-id* global configuration command to enable spanning tree on the desired VLAN." | cisco.com, scg_2960/swstp.html |
| It is on from the start in every VLAN, and the number is 1 to 4094 | Page | Confirmed: "Spanning tree is enabled by default on VLAN 1 and on all newly created VLANs" | same |
| It keeps a ring of cables from stopping the network | Page | Confirmed: "Disable spanning tree only if you are sure there are no loops in the network topology." | same |
| Where `no spanning-tree vlan 1` stands in `show running-config`: after the name, before VLANs and ports, one line for each VLAN | Not confirmed | No page read shows a whole configuration with the line in it. The place is as we know it from such switches. A real one can write several VLANs in one line. Nothing about the place is said in the note | |
| VLANs in a file of their own, `vlan.dat`, that is erased apart from the startup configuration | Page | Confirmed: "It may also be necessary to erase any VLAN information by using the command delete flash:vlan.dat" | article 2832408, seqNum 5 |

### Linux

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| `screen /dev/ttyUSB0 9600` | Page | Form confirmed: a tty as the first parameter "is directly connected to this device", then the speed, "usually 300, 1200, 9600 or 19200" | manpages.debian.org, bookworm, screen(1) |
| `/dev/ttyUSB0` for an adapter from USB | Page | Confirmed | docs.kernel.org/usb/usb-serial.html |
| Tab completes, the arrow up fetches the line before | Page | Confirmed: `complete (TAB)`, and `previous-history`, which "may also be bound to the up arrow key on some keyboards" | man7.org, bash(1) |
| `man hostnamectl` | Page | Form confirmed: "Each page argument given to man is normally the name of a program" | man7.org, man(1) |
| `hostnamectl hostname NAME` | Page | Confirmed: "changes the system hostname to NAME" | man7.org, hostnamectl(1) |

### Left out

| What | Why |
| --- | --- |
| `Destination filename [startup-config]?` and `Building configuration... [OK]` after a copy | Read on a page (ciscopress.com, article 2756479, seqNum 4, example 1-1), but for a router. The K24 prints a plain line of its own, as the lead decided |
| `<cr>` in the list after `?` | Not seen on a page. The game writes Enter |
| That the lines for a trunk may be typed before the port is one | Not looked up. The game wants the mode first, and the note says so about the game only |
| `all`, `none` and `except` for the list of a trunk, `no switchport access vlan`, `description` | The game's switch lacks them and says so |

### The second round, 2026-12-28 (`docs/CONSOLE_BUILD.md`, section 3)

cisco.com refuses to be read by a program, so nothing was opened there. "Search" is as above: text that the search tool gave from the page, here from copies of Cisco's guides that manualslib.com, manualowl.com and manualsonline.com keep. **Those rows have to be opened by a person before a release.**

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| A VLAN that is deleted leaves its ports in it, inactive, until they get another one or it is made again | Search | "When you delete a VLAN, any LAN ports assigned to that VLAN become inactive. They remain associated with the VLAN (and thus inactive) until you assign them to a new VLAN" | 2960 guide: manualslib.com/manual/1392129, p. 61; manualowl.com, 322905, p. 247 |
| Such a port is missing from `show vlan brief`, and is `inactive` in `show interfaces status` | Search | Only from users | community.cisco.com, threads 3910125 and 468182 |
| `enable secret` with 1 to 25 characters, capital letters count, blanks are allowed and those in front are ignored | Search | Confirmed. It also says that a password should not begin with a number. The game takes one that does | 2960 guide: manualowl.com, 322905, p. 139; manualsonline.com, 2960_12, p. 132 |
| `no enable secret` takes it away | Search | "To remove a password, use the no version of the commands: no enable secret or no enable password" | 2960 guide |
| It is shown as `enable secret 5 $1$...`, in both sets of settings | Search | Confirmed. The game makes a real one of that kind (MD5, with salt): `openssl passwd -1` gives the same letters | 2960 guide |
| `enable` asks each time one comes from `>` | Search | Follows from "to enter privileged EXEC mode a password must be given" | 2960 guide |
| `shutdown` and `no shutdown` on a port and on a range, and `shutdown` in the running configuration | Search, earlier round | Confirmed | 2960 guide; 2960_cr/cli3.html |
| The lamp of a port that is shut is out | Search | "Off: no link, or port was administratively shut down" | 2960 hardware guide: manualslib.com/manual/28070, p. 26 |
| `disabled` in `show interfaces status` | Search | Only from users | community.cisco.com, 4590441; itexamanswers.net |
| `name test vlan`: the mark under the second word | Page | Confirmed, with `% Invalid input detected at '^' marker.` | puck.nether.net/pipermail/cisco-nsp/2010-June/071187.html |
| VLAN 1 can't be renamed or removed | Search | Only from users for the name, so what the switch says is ours | community.cisco.com, threads 3094824 and 995992 |
| `write memory` is `copy running-config startup-config` | Search | Confirmed | Cisco IOS 12.2 reference |
| `write` and `wr` alone save | Search | Only from users. Taken in because the lead asked for it | |
| `interface range` without a blank before the hyphen | Search | Needed before 12.2(18)SXE and not after it (7600 guide). The 2950 and 2960 references want it. The game takes both, and the note says that many switches want it | manualslib.com/manual/441991, p. 86 |
| `show version` says "Switch uptime is 39 minutes" | Page | Confirmed. The game's line is its own: "Garaget has been on for 39 minutes." | study-ccna.com/show-version-command |
| `show mac address-table` | Left out | The engine has no MAC addresses, so there is nothing true to show | |

## `static_routes`, 2026-12-28

How it was checked is marked as in the section before: **Page** is opened and read, **Search** is only what the search tool gave from the page, and has to be opened before a release or taken out. All pages that were tried on cisco.com
(`ip_route.htm`, 15986, 118263, 221891, `ipaddr-i1`, 8651-21) answered 403 to a program that day, and nothing was done to get round it. **Earlier** was read on cisco.com in an earlier round (`notes/cli_page_checks.md` outside the repository).

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| `ip route NETWORK MASK NEXT-HOP` | Page | Confirmed: `ip route network mask { next-hop-ip \| exit-intf }` | ciscopress.com, article 2756479, seqNum 6 |
| `ip route 0.0.0.0 0.0.0.0 NEXT-HOP` | Page | Confirmed on the same page | same |
| A number last on the line is the distance | Earlier | `ip route PREFIX MASK ADDRESS [distance]`, "Static routes have a default administrative distance of 1" | cisco.com, ip_route.htm |
| `no ip route PREFIX MASK` | Earlier | Confirmed without a next hop. With one it is not, so the note has it without | same |
| `show ip route`, S for static and C for connected, "Gateway of last resort" | Page | Confirmed, examples 1-14, 1-17 and 1-22 | ciscopress.com, article 2756479, seqNum 6 |
| A connected network counts as 0 and a static route as 1. The lowest is chosen | Page | Confirmed, table 1-4: "the router chooses the route with the lowest AD" | article 2756479, seqNum 5 |
| Without a way that fits the packet goes to the gateway of last resort, and without that it is dropped | Page | Confirmed | same |
| Two equally good ways share what is sent, with static routes too | Page | Confirmed: "Equal cost load balancing can be configured to use both dynamic routing protocols and static routes" | same |
| Routers that tell each other find a new way by themselves | Page | Confirmed: "it also determines a new best path if the initial path becomes unusable" | article 2756479, seqNum 6 |
| A static route is there while the port it goes out through is active | Page | Confirmed: "Added when a route is manually configured and the exit interface is active" | same |
| A default route from DHCP counts as 254 | Page | Confirmed, 28 December 2026: "the default route is installed with the administrative distance 254 (floating static route)", and `show ip route 0.0.0.0` there prints "distance 254" | https://blog.ipspace.net/2007/06/dhcp-response-sets-default-route/ |
| A floating static route has a higher distance than the one it backs up, and waits | Page | Confirmed, 28 December 2026. The word: the same page as the row above. That the higher one waits: "A lower-preference group is promoted when the higher-preference group becomes unreachable." That a static route counts as 1: article 2756479 | https://docs.frrouting.org/en/latest/static.html ; https://www.ciscopress.com/articles/article.asp?p=2756479&seqNum=5 |
| The longest mask is chosen before the distance | Page | Confirmed, 28 December 2026. RFC 1812, 5.2.4.3: the rules "MUST be (conceptually) applied to the FIB in the order that they are presented", with Longest Match before Best Metric and Vendor Policy | https://www.rfc-editor.org/rfc/rfc1812 |
| `ip route add PREFIX via ADDRESS`, `metric NUMBER` | Page | Confirmed: "routes with lower values are preferred" | man7.org, ip-route(8) |
| `ip route del` takes the same arguments as `add` | Page | Confirmed | same |
| `ip route show`, `ip route get ADDRESS` | Page | Confirmed | same |
| An address that was lent is kept until its time has run out, also when nobody answers | Page | Confirmed: it tries to renew first, and only when "the lease expires" must it stop using it | rfc-editor.org, RFC 2131, 4.4.5 |
| A router can try an address again and again, and take a route away when nobody answers | Page | Confirmed: "whenever the track object's state is down, the static route is removed from the routing table" | blog.ipspace.net, Not-So-Very-Static Routes |

Left out: that 255 means never, `ip route ... track` with its name, and what `show ip route` prints for a floating route. None of them was read on a page.

## `radio_link`, 2026-12-28

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| `iw dev wlan0 link` | Page | Confirmed: "To determine if you are connected to an AP or not and if you are the last TX rate used you can use the command below", and its output has `signal: -57 dBm` and `tx bitrate` | wireless.docs.kernel.org, en/users/documentation/iw.html |
| `iw dev wlan0 station dump` | Page | Confirmed for `wlan1`: "station statistic information such as the amount of tx/rx bytes, the last TX bitrate". The output has `signal` | same |
| Ten steps are ten times the power | Page | Confirmed: "An increase in level of 10 dB is equivalent to a ten-fold increase in power" | en.wikipedia.org, DBm |
| A little is sent beside the way it looks, with weaker tops there | Page | Confirmed: "lobes (local maxima) of the far field radiation pattern of an antenna [...] that are not the main lobe" | en.wikipedia.org, Side lobe |
| It needs room around the straight line | Page | Confirmed: "should ideally be 80% clear of obstacles, but must be at least 60% clear" of the first zone. The note has no number | en.wikipedia.org, Fresnel zone |
| There are rules for how strongly one may send, and they differ | Page | Confirmed: the table has other limits for the EU than for the US on 5 GHz | en.wikipedia.org, DBm |
| `dot11 ... antenna-alignment` and `show dot11 antenna-alignment` on a Cisco access point | Search | Not in the note. Both pages that were tried on cisco.com answered 403 to a program and one gave no answer, so the note has no part about Cisco. Somebody with a browser can add it | cisco.com |

## `name_memory` and `car_or_line`, 2026-12-30

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| TTL is how long an answer may be remembered before one asks again | Page | Confirmed: "the time interval that the resource record may be cached before the source of the information should again be consulted" | rfc-editor.org, RFC 1035, 3.2.1 |
| It is made shorter before a change | Page | Confirmed: "If a change can be anticipated, the TTL can be reduced prior to the change to minimize inconsistency during the change" | rfc-editor.org, RFC 1034, 3.6 |
| `dig +noall +answer NAME` shows only the answer, with the TTL | Page | Confirmed: the manual has `dig +noall +answer example.com` as an example | bind9.readthedocs.io, manual pages, dig |
| `resolvectl flush-caches` | Page | Confirmed: "Flushes all DNS resource record caches the service maintains locally" | man7.org, resolvectl(1) |
| `show hosts`, `clear host NAME` | Earlier | See the note `dns_wrong` in this file | cisco.com |
| 6 GB over 1 Mbit/s is 48,000 seconds | Counted | 6,000,000,000 bytes, 8 bits each, over 1,000,000 bits a second: 13 hours 20 minutes, the 800 minutes in `data/shop_day.json` | |
| `rsync` sends only what is different when it is run again | Page | Confirmed: "reduces the amount of data sent over the network by sending only the differences between the source files and the existing files in the destination" | man7.org, rsync(1) |
| `rsync -a`, `--partial`, the `/` at the end of the source | Page | Confirmed: "archive mode", "keep partially transferred files", and "copy the contents of this directory" | same |
| `du -s`, `-h` | Page | Confirmed: "summarize", "human-readable" | man7.org, du(1) |

The part about Cisco in `car_or_line`, 2027-01-01:

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| `show interfaces`: BW is in kilobits per second | Page | Confirmed: "Bandwidth of the interface in kilobits per second." | cisco.com, IOS Interface and Hardware Component Command Reference, ir-s4.html |
| txload and rxload are parts of 255, and 255/255 is full | Page | Confirmed: "as a fraction of 255 (255/255 is completely saturated), calculated as an exponential average over 5 minutes". Read in the tables for Fast Ethernet and Gigabit Ethernet ports | same |
| The 5 minute rates are in bits per second | Page | Confirmed: "Average number of bits and packets transmitted per second in the last 5 minutes." It is a weighted average, to be used as an approximation | same |
| `bandwidth` does not change the speed of the line | Page | Confirmed: "you cannot adjust the actual bandwidth of an interface using this command" | same book, ir-a1.html |

## The sheet in network mode, 2026-12-30

What real equipment does with the twenty-one networks in `tests/test_lab_same_rules.gd`, and what the note `sheet_limits` and the lines in
`data/lab_says.json` say. The numbers are those of the tests. RFC pages are `https://www.rfc-editor.org/rfc/rfcN.txt`. Pages on cisco.com answered
403 to a program, so where one of those is named only the search result was read.

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| 1, 2, 3: a computer asks everybody on its own network for the one it wants to reach, and sends what is for other networks to a gateway | Page | Confirmed: the request is "to be broadcast to all stations" | rfc826, rfc1122 (3.3.1) |
| 3, 5: with no gateway there is nowhere to send what is for another network | Page | Follows from the same: the host has to pick a gateway from its list when the destination is not on a connected network | rfc1122 (3.3.1) |
| A computer that is no router drops what is not for itself (`GATEWAY_HOST`) | Page | Confirmed: "A host MUST silently discard an incoming datagram that is not destined for the host" | rfc1122 |
| 4, 6: a router knows its own networks, and others when it has a route | Page | Confirmed, and see `static_routes` above | rfc1812 |
| 7, 8: with no route the message is dropped, and the sender is told | Page | Confirmed: when "the set of routes is empty (i.e., no routes were found), the packet MUST be discarded and an appropriate ICMP error generated" | rfc1812 |
| 9: two routers that point at each other pass it back and forth until its time is up | Page | Confirmed: "If the TTL is reduced to zero (or less), the packet MUST be discarded" | rfc1812 |
| 10, 11, 12: tags, trunks and a VLAN that is not let through | Earlier | See the rows for `trunk` and `between_networks` | |
| 13: with different native VLANs, what has no tag ends up in another VLAN | Earlier | See the rows for `trunk` | |
| 13: a Cisco switch with PVST+ notices and stops both VLANs on that port | Search | Two results say the same: "both VLANs are blocked on the port where this BPDU is received". The note only says that some switches notice and stop them | cisco.com, 24063 |
| 14: an address by DHCP comes with mask and gateway | Page | Confirmed | rfc2131 |
| 15: the question for an address stays on its own network unless a router passes it on for that purpose | Page | Confirmed: "The client broadcasts a DHCPDISCOVER message on its local physical subnet", "BOOTP relay agents may pass the message on", and "Limited broadcasts MUST NOT be forwarded" | rfc2131, rfc1812 |
| 16, 18: what comes from outside goes to the router itself unless a port is led on | Page | Confirmed: inbound sessions "are assumed to be directed to the NAT router as the end node, unless the target service port is statically mapped to a different node" | rfc3022 |
| 17: a private address does not travel on the internet | Page | Confirmed: "packets with private source or destination addresses should not be forwarded across such links" | rfc1918 |
| 19: the longest mask goes before the distance, and a route is gone with its port | Page | Confirmed: "Longest Match" comes before the metric in 5.2.4.3. For the spare route see `static_routes` above | rfc1812 |
| 20: a ring without spanning tree is a storm that leaves no room for anything else | Page | Confirmed: "each switch may flood broadcasts endlessly", "all available bandwidth is consumed" | ciscopress.com, article 2832407 |
| 20: with spanning tree one of the ways in the ring waits | Page | Confirmed: it works by "intentionally blocking redundant paths" | ciscopress.com, article 2832407; docs.kernel.org, networking/bridge |
| 20: whether a switch without spanning tree passes its messages on depends on the make | Page | A bridge that follows the standard must not ("are not forwarded by 802.1D-conformant MAC bridges"), and Linux does not unless it is told to | en.wikipedia.org, Multicast_address; docs.kernel.org, networking/bridge |
| The same: some makes do pass them on | Search | Users report it for two unmanaged switches of one make, and people in two other forums say the same. No maker's page was found, so the sheet says that it does not know | community.netgear.com, community.hpe.com, community.cisco.com |
| 21: a name server that does not have a name says so | Page | Confirmed: "authoritative name error" | rfc1034 |
| Two computers with the same address: what happens is not certain (`DUPLICATE_IP`) | Page | Confirmed: "problems ensue for one or both hosts" | rfc5227 |
| Some routers answer for addresses behind them, and then a mask that is too wide is not noticed (proxy ARP) | Page | Confirmed as a way of working | rfc1027; en.wikipedia.org, Proxy_ARP |
| The same: a Cisco router does so unless it is told not to | Search | "On Cisco IOS, Proxy ARP is enabled by default on ARP-capable interfaces". The note says "some routers" and names no make | cisco.com, 13718-5 |
| A computer that is given no address may take one that begins with 169.254 by itself, and no router passes that on | Page | Confirmed: "A router MUST NOT forward a packet with an IPv4 Link-Local source or destination address" | rfc3927 |
| A port with ordinary spanning tree waits about 30 seconds before it lets anything through | Page | Confirmed: "after a delay of about 30 seconds while it goes through the listening and learning states" | en.wikipedia.org, Spanning_Tree_Protocol |
| Cables between two of the same kind once had to be crossed, and newer ports sort it out | Page | Confirmed | en.wikipedia.org, Medium-dependent_interface |
| Some routers send what is for their own public address from inside round to the server (hairpinning) | Page | It is asked for: "A NAT MUST support \"Hairpinning\"", so there are routers that do. The note says "some" | rfc4787, REQ-9 |
| A mask of 255.255.255.254 can be used between two routers | Page | Confirmed. The sheet refuses it, and the note says so | rfc3021 |

## The second round of the sheet: DHCP from a server, 2026-12-30

What real equipment does with the networks in `tests/test_lab_dhcp.gd`. The numbers are those of the tests. RFC pages are
`https://www.rfc-editor.org/rfc/rfcN.txt`.

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| 1, 2: the server chooses the range by the network the question came from, or by the address of the router that passed it on | Page | Confirmed: "selected based on the subnet from which the message was received (if 'giaddr' is 0) or on the address of the relay agent that forwarded the message ('giaddr' when not 0)" | rfc2131, 4.3.1 |
| 1: an address that somebody on the network uses already is not taken | Page | Confirmed: the client "SHOULD perform a final check on the parameters", and when it is in use it "MUST send a DHCPDECLINE message to the server" | rfc2131, 3.1 |
| 3: no router passes the question on unless it is told to | Page | Confirmed: there must be a setting for it, and it "MUST be disabled by default" | rfc1542, 4.1.1 |
| 4, 6: the answer goes to the address of the router that passed the question on, so the server needs a way there | Page | Confirmed: with giaddr set, the server sends its answers to the relay agent whose address is in it | rfc2131, 4.1; rfc1542, 5.4 |
| 5: a server without a range for that network gives nothing | Page | Follows from how the address is chosen, in the first row | rfc2131, 4.3.1 |
| Questions go to UDP port 67 | Page | Confirmed | rfc2131, 4.1 |
| 8: which address a computer takes by itself, and that it is usually the same each time | Page | Confirmed: chosen at random between 169.254.1.0 and 169.254.254.255, from something of its own such as its MAC address | rfc3927, 2.1 |
| 8: two that have done so reach each other on the same cables, and no router passes it on | Page | Confirmed: such an address is asked for directly on the same link, and a router "MUST NOT forward" it | rfc3927, 2.6.2 and 2.7 |
| 8: one with an ordinary address and one with 169.254 on the same cables | Page | The RFC lets the one with 169.254 ask for everybody on the cable, but does not say what every system does with the answer. The sheet says that it does not know | rfc3927, 2.6.2 |
| `ip helper-address` is what a Cisco router calls it (line `check_no_relay`) | Search | Confirmed by the search result: the relay agent "is provided via the ip helper-address interface configuration command", it puts "the IP address of the interface containing the ip helper-address command" in giaddr, and is on "only when the ip helper-address command is configured" | cisco.com, dhcp-relay-agent (15-sy) |
| With two servers on one network the computer takes the offer it chooses, and nobody decides which | Page | Confirmed: the client may collect several offers and "chooses one server". Which comes first is not said. The nearest wins on the sheet, and the note says so | rfc2131, 3.1 |

## `spanning_tree`, 2026-12-30

Read on ciscopress.com, article 2832407, seqNum 4 to 6 (Cisco Networking Academy, Scaling Networks v6), docs.kernel.org and man7.org.

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| What is sent to everybody goes out through every port but the one it came in by, and nothing ends it in a ring | Page | Confirmed: frames have no time to live, so they go round until a link is broken or a port is shut | article 2832407, seqNum 4 |
| A broadcast storm leaves no room for anything else | Page | Confirmed: "so many broadcast frames caught in a Layer 2 loop that all available bandwidth is consumed" | same |
| The first switch is the one with the lowest bridge ID: a priority, then its hardware address. That may be a switch nobody would have chosen | Page | Confirmed: "the switch chosen to be root bridge might not be the most powerful or the most optimal switch" | seqNum 5 |
| The ports that would close a ring are shut, and one of them opens when the other way is lost | Page | Confirmed: alternate ports "normally remain in the blocking state to logically break the loop topology" | same |
| Each VLAN has a tree of its own, and a port can be shut in one and open in another | Page | Confirmed, PVST+ | same |
| A ring counts in its own VLAN, and the others on the same cables suffer too | Page | The first half is confirmed for links and switches that do not have that VLAN. The second follows from the bandwidth and the load on the switches in seqNum 4 | seqNum 4 and 6 |
| About half a minute before a port opens, and less than a second with the newer kind | Page | Confirmed: 15 seconds of listening and 15 of learning. The newer: "sometimes in as little as a few hundred milliseconds" | seqNum 5 |
| A fast cable counts as shorter than a slow one | Page | Confirmed, table 3-1: 1 Gbps is 4 and 100 Mbps is 19 | seqNum 4 |
| `show spanning-tree vlan 10`, with `FWD` and `BLK` | Page | Confirmed. The real table is `Interface Role Sts Cost Prio.Nbr Type`. The game shows the first and the third, and the note says so | seqNum 6 |
| `spanning-tree vlan 10 root primary` | Page | Confirmed: "use the spanning-tree vlan vlan-id root primary command in global configuration mode" | same |
| `spanning-tree vlan 10`, `no spanning-tree vlan 10`, on from the start, off only without a ring | Earlier round | See `command_line`, the lines about spanning tree | |
| A port can be told that it only has a computer on it, and be shut if a switch turns up there | Page | Confirmed: PortFast and BPDU guard. No line for it in the note | seqNum 6 |
| `ip link set dev br0 type bridge stp_state 1`, and 0 for off | Page | Confirmed: "turn spanning tree protocol on (STP_STATE > 0) or off (STP_STATE == 0)" | man7.org, ip-link(8) |
| A Linux bridge has it off from the start | Page | Confirmed: "The default value is 0 (disabled)", under IFLA_BR_STP_STATE | docs.kernel.org, networking/bridge.html |
| `bridge link show` | Page | Confirmed: "list ports configuration for all bridges" | man7.org, bridge(8) |

Left out: the word for a shut port in the column `Role`, that the lamp of a shut port is a steady amber on a Cisco switch (only seen through search, and
trunks are said to differ), and two cables used as one. cisco.com answered 403 to a program for both pages tried, `scg_2960/swstp.html` and the one about
high CPU, so nothing here rests on them.

## Network mode: what a computer writes, and a lease nobody answers for, 2026-12-31

Read on rfc-editor.org, learn.microsoft.com (the page about `ping`, the one about troubleshooting TCP/IP, `Win32_PingStatus`, and Questions 730200) and in the
Linux source, `net/ipv4/route.c`. The lines are those of `ping` on Windows. Not shown: size, time and TTL after a reply.

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| A computer goes on with the address it was lent when whoever lent it does not answer | Page | Confirmed: with neither a DHCPACK nor a DHCPNAK the client "MAY choose to use the previously allocated network address and configuration parameters for the remainder of the unexpired lease" | rfc2131, 3.2 |
| It asks again when it starts and when its cable has been out | Page | Confirmed: it "SHOULD use DHCP to reacquire or verify its IP address and network parameters whenever the local network parameters may have changed; e.g., at system boot time or after a disconnection from the local network" | rfc2131, 3.7 |
| It asks when half of the time is out | Page | Confirmed: T1 defaults to half the duration of the lease | rfc2131, 4.4.5 |
| `Reply from 10.0.0.2` | Page | Confirmed: `Reply from 192.168.239.132: bytes=32 time=101ms TTL=124` | ping |
| `Request timed out.` when nothing comes back | Page | Confirmed: no echo reply within the time | ping |
| `Destination host unreachable.` from its own address when nobody answers for the address on its own network | Page | Confirmed: the ARP requests get no answer | troubleshooting TCP/IP |
| The same from a router that finds nobody on the last network | Page | Confirmed: host unreachable, code 1, when a host on a connected network does not answer ARP | rfc1812, 5.2.7.1 |
| `Destination net unreachable.` from a router without a way | Page | Confirmed for the rule, code 0, and for Linux (`ICMP_NET_UNREACH`). Some makes send code 1 instead, and the sheet's note says so | rfc1812, 5.2.7.1; route.c, `ip_error` |
| `TTL expired in transit.` | Search and page | The status exists on the page (11013). The words were only seen through search | `Win32_PingStatus` |
| `PING: transmit failed. General failure.` without a gateway, an address or light | Page | Confirmed in part: "General Failure" when there is no interface that can handle the request. The whole line was read on a blog, sid-500.com, about a missing gateway | troubleshooting TCP/IP |
| `Ping request could not find host xyz.local. Please check the name and try again.` | Page | Confirmed, quoted there | Questions 730200 |
| An ordinary computer drops what is for somebody else and says nothing | Page | Confirmed: it "MUST silently discard" it | rfc1122, 3.2.1.3 |
| A computer begins with a TTL of 128 | Memory | Used only to say which of two routers throws it away in the end. No number is shown | |

Nothing is written where it is not known: two with the same address, a ring, and an ordinary address against one that begins with 169.254.

## Network mode: switches with addresses, 2026-12-31

For the notes `switch_address` and `routing_switch`, and for the rules in `sim/lab/lab_vlan_ip.gd`. Read raw on ciscopress.com (Cisco's own publisher), man7.org
and docs.kernel.org. cisco.com answers 403 to programs, so what is said of its pages was only seen through search.

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| `interface vlan 10` with `ip address` and `no shutdown` | Page | Confirmed: the checklist for VLAN interfaces, example 17-6 | ciscopress.com, article 2990405, part 3 |
| An address in a VLAN is only in use when the VLAN is on the switch and a port that carries it has a light | Page | Confirmed: "The VLAN must be defined on the local switch", "The switch must have at least one up/up interface using the VLAN", an access port or a trunk that allows it and is forwarding | the same |
| `ip routing`, and that some models have it off from the start | Page | Confirmed: "some models of Cisco switches default to enable Layer 3 switching, and some do not" | the same |
| `no switchport` and an address on the port itself | Page | Confirmed: "make the port stop acting like a switch port and instead act like a router port" | ciscopress.com, article 2990405, part 4 |
| `ip default-gateway 192.168.10.1` on a switch that does not route | Page | Confirmed, typed in global configuration | ciscopress.com, article 3004580, part 4 |
| `ip default-gateway` is not used once `ip routing` is on | Search | Cisco's own text about it: "when ip routing is disabled" | 16448-default.html |
| `ip route`, `show ip route`, `show ip interface brief` | Earlier | Confirmed in the first round | |
| An interface in a VLAN can be told to stay up (`no autostate`) | Search | Seen on networklessons.com. The note names no command | |
| `bridge vlan add dev br0 vid 10 self` | Page | Confirmed: "Required if the device is the bridge device" | man7.org, bridge(8) |
| `ip link add link br0 name br0.10 type vlan id 10`, `ip address add`, `ip link set ... up`, `ip route add default via` | Earlier | Forms confirmed for `trunk` and `getting_online` | |
| `sysctl -w net.ipv4.ip_forward=1` | Page | Confirmed: "Forward Packets between interfaces" | docs.kernel.org, networking/ip-sysctl.html |
| A network whose port has lost its light is gone from the table, and the next best route is used | Partly | For a VLAN it follows from the first rows. That a router's own port does the same is from memory: a connected route needs an interface that is up | |

Not shown: lists of what may pass between VLANs, several addresses on a switch that does not route, and `no autostate`.

## Network mode: OSPF in one area, 2026-12-31

For the note `ospf` and the rules in `sim/lab/lab_ospf.gd`. The RFC was read as text from rfc-editor.org, FRRouting's page and ciscopress.com raw. cisco.com answers
403 to programs, so its pages were only seen through search.

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| Two are neighbours only with the same area, on the same network | Page | Confirmed: the Area ID has to "match the Area ID of the receiving interface", and the sender has to "be on the same network as the receiving interface" | RFC 2328, 8.2 |
| The same mask, hello and dead | Page | Confirmed: "Any mismatch causes processing to stop and the packet to be dropped" | RFC 2328, 10.5 |
| Two neighbours with the same router ID do not become neighbours | Page | Seen in a trace: "%OSPF-4-DUP_RTRID_NBR", and that each has to have its own | networklessons.com, troubleshooting-ospf-neighbor-adjacency |
| Two with the same router ID that are not side by side | Search | Only that it is reported as a fault, and that the way of finding it is to look several times. So the sheet says that it does not know | cisco.com, 23862 |
| The router ID is the one typed in, else the highest address on a loopback, else the highest on an interface in use | Page | Confirmed. There are no loopbacks on the sheet | ciscopress.com, 3197438 part 3, 3203554 part 3 |
| `router ospf 1`, `router-id`, `network 10.1.13.0 0.0.0.255 area 0`, and that the process number need not match | Page | Confirmed. IOS puts 0 where the wildcard has 255 | ciscopress.com, 3197438 part 3 |
| `ip ospf hello-interval`, `ip ospf dead-interval` | Page | Confirmed | ciscopress.com, 3203554 part 3 |
| Hello 10, dead four times that | Page and search | 10 and 40 on FRRouting's page. "The default is four times the hello interval" in Cisco's | docs.frrouting.org, ospfd; cisco.com |
| What is added up is the cost of the side that sends, and the last network costs what its router asks for | Page | Confirmed: `[110/2]` one router away and `[110/3]` two away, all with cost 1 | ciscopress.com, 3197438 part 3, example 22-6; RFC 2328, 16.1 |
| 110 is what a learned way counts as | Page | Confirmed | the same |
| Cost 1 from 100 Mbit and up | Search | Confirmed: reference 100 Mbit, rounded to 1 | cisco.com, configuring OSPF |
| `ip ospf cost` | Page and search | Confirmed | docs.frrouting.org, ospfd; cisco.com |
| `passive-interface`: no hello, and the network is still told of | Search and page | No hello: Cisco's guides. Still told of: "do advertise the interface as a stub link" | cisco.com; docs.frrouting.org, `ip ospf passive` |
| `default-information originate`, with and without `always`, and `O*E2 0.0.0.0/0 [110/1]` | Search | Confirmed: without `always` only while there is a default route | cisco.com, 47868 and 13692 |
| The nearest of several that tell of it | Page | Confirmed: equal type 2 costs "are compared by looking at the distance to the forwarding addresses" | RFC 2328, 16.4 |
| `FULL/DR`, `FULL/BDR`, `FULL/DROTHER`, `2WAY/DROTHER`, and what each means | Page | Confirmed | ciscopress.com, 3197438 part 3 |
| The highest router ID is DR when all begin at once with the same priority | Page | Confirmed. One that is DR already stays so | RFC 2328, 9.4 |
| Two ways that cost the same are both kept | Page | Confirmed: the list of next hops. How a router shares what it sends between them is not said on the sheet | RFC 2328, 16.1 |
| `ospf router-id`, `network ... area`, `ip ospf passive`, `show ip ospf neighbor`, `show ip ospf route` in FRRouting | Page | Confirmed | docs.frrouting.org, ospfd |

Not shown: several areas, priorities, passwords, routes put in from elsewhere, point-to-point links, and how many equal ways a router keeps.

## Network mode: routers that are typed to, 2026-12-31

For the note `typed_router`, `data/cli_lab.json` and what `sim/cli/cli_lab_show.gd` prints. ciscopress.com, docs.frrouting.org and man7.org were read raw. cisco.com answers 403 to
programs, so its pages were only seen through search.

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| `interface vlan 10`, `ip address`, `no shutdown`, `ip routing`, `no switchport` | Page | Confirmed | ciscopress.com, 2990405 parts 3 and 4, 3004580 part 4, 3089357 part 6 |
| `show ip interface brief`: "Vlan10 10.1.10.1 YES manual up down", "unassigned YES manual" | Page | The columns are confirmed. A port without an address says "unset" here | ciscopress.com, 2990405 part 3 |
| `show ip route`: "C 10.1.10.0/24 is directly connected, Vlan10", "L 10.1.10.1/32", "O ... [110/2] via", "Gateway of last resort is not set" | Page | Confirmed. The heads "is variably subnetted" and how old a route is are left out | ciscopress.com, 2990405 part 3, 3089357 part 6, 3197438 part 3 |
| `S*    0.0.0.0/0 [1/0] via`, and the brackets are distance and metric | Search | Confirmed | cisco.com, 15986; community.cisco.com |
| "Gateway of last resort is {address} to network 0.0.0.0" | From memory | No page was found that has the whole line | |
| `ip route prefix mask address distance`, and a high one waits until the other is gone | Search | Confirmed | cisco.com, 118263 |
| A default route that came with DHCP has distance 254 | Search | Confirmed: "the default AD for a DHCP-learned default route is 254" | cisco.com, 221891 |
| A subinterface with a dot and a number, `encapsulation dot1Q` before the address, `no shutdown` on the port itself | Search | Confirmed | networklessons.com, router on a stick; ciscopress.com, 1574301 |
| `ip dhcp excluded-address`, `ip dhcp pool`, `network`, `default-router`, `dns-server`, `show ip dhcp binding`, and that the router's own address is never given | Search | Confirmed | cisco.com, 226237, DHCP server guide 12.4T; wikiversity.org, CCENT Network Services |
| `ip helper-address` | Search | Confirmed | cisco.com, DHCP relay agent guide 12.4T |
| `ip default-gateway` is for a switch that does not route | Search | Confirmed, by users of the 2960 | community.cisco.com |
| Ping: `!` an answer, `.` none in time, `U` told that it can't be reached, and `U.U.U` with "Success rate is 0 percent (0/5)" | Search | Confirmed, with that very example. The dots between are explained by a limit on how often a router says so | cisco.com, 12778 |
| Traceroute: the first question goes to UDP port 33434, `*` is none in time | Search | Confirmed. Here it says `*  *  *` once and stops, and the reason stands in words | cisco.com, 22826 and 12778 |
| The router asks from the address of the side it sends out through | Page | Confirmed: the source "MUST be one of the IP addresses associated with the physical interface over which the ICMP message is transmitted" | RFC 1812, 4.3.2.4 |
| Each router on the way answers from the side the question came in on | From memory | The RFC wants the side the answer goes out on. Cisco's routers are known to give the side the question came in on. The two only differ when the way back is another one | RFC 1812, 4.3.2.4, for the first half |
| `vtysh`, `configure terminal`, `interface eth0`, `ip address 10.0.0.1/8` in FRRouting | Page | Confirmed | docs.frrouting.org, vtysh and basic |
| `ip address show dev eth0` | Page | Confirmed | man7.org, ip-address(8) |

Not shown: `shutdown` on a router, `ip name-server`, loopbacks, passwords and lines, and several OSPF at once.

## Network mode: access lists and address translation, 2026-12-31

For the note `sheet_lists`, `sim/lab/lab_acl.gd`, `sim/lab/lab_acl_words.gd` and the lines about them in `data/cli_lab.json`. networkacademy.io and courses.cs.ut.ee were read raw.
cisco.com answers 403 to programs, so its pages were only seen through search, or in an earlier round where that is said.

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| Read from the top, the first line that fits decides, and what fits none is refused | Search and page | Confirmed | cisco.com, 23602; networkacademy.io, standard and extended numbered lists |
| `ip access-list extended 100`, the prompt `(config-ext-nacl)#`, a new line gets the last number and 10 more | Page | Confirmed | networkacademy.io, lab implementing extended numbered lists |
| `ip access-group 100 in`, `ip access-group 101 out` | Page | Confirmed | the same |
| "Extended IP access list 100", "10 deny tcp any any range 22 telnet", "20 permit ip any any" | Page | Confirmed. Ports with a name are shown with it, and 22 stays a number | the same |
| A ping from a computer that a list for what comes in refuses shows `U.U.U` on a router | Page | Confirmed | the same |
| "10 permit 192.168.1.0, wildcard bits 0.0.0.255" in a standard list | Search | The form is confirmed, on a switch of another series | cisco.com, ME 3400 guide |
| A line in a standard list for one address is shown without `host` | Page | Confirmed | networkacademy.io, standard numbered lists |
| Numbers 1 to 99 are standard, 100 to 199 extended | From earlier rounds and memory | The samples keep to it. No page with the whole sentence was read this time | |
| A name that no list has, and a list with nothing in it, let everything through | Search | Confirmed | cisco.com, IP Named Access Control Lists |
| `established` fits TCP with ACK or RST | Earlier round | Confirmed | see `firewall` |
| What the router sends itself is not looked at by a list for what goes out | Search | Confirmed by several users. No page of Cisco's was found that says so | community.cisco.com |
| In from outside: list, then translation, then route. Out: route, then translation, then list | Search | Confirmed | cisco.com, the NAT FAQ; community.cisco.com; and an earlier round, see `firewall` |
| A list for what comes in stops a question for an address, and `permit udp any eq bootpc any eq bootps` lets it in | Search | Confirmed by users | community.cisco.com |
| OSPF needs `permit ospf any any` | Search | Confirmed by users | community.cisco.com |
| `ip nat inside source list 7 interface serial 0 overload`, `ip nat inside source static tcp IP PORT IP PORT`, and `... interface gi0/0 5353` | Search and page | Confirmed | cisco.com, 13772; courses.cs.ut.ee, port forwarding |
| Traceroute writes `!A` where a list stops it | Search | Confirmed by users | community.cisco.com |
| The line before the `!A`, when the list is for what goes out | Our own reading | The router first lets one question run out like any other, and only the next one comes to the list. So it stands there twice | |
| `ip daddr ... tcp dport 80 accept`, `iif`, `oif`, `drop` in nft | Earlier rounds | Confirmed | see `firewall` and `between_networks` |

Not shown: what a Windows computer writes when a list has refused its ping. No page was found that says which of its lines it is, so the sheet gives no such line. `gt`, `lt`, `neq`, `log`,
`remark`, lists with times, and an address translated one to one are left out.

## Network mode: spanning tree and cables that count as one, 2026-12-31

For the note `sheet_tree`, `sim/lab/lab_tree.gd`, `sim/lab/lab_bundle.gd` and the lines about them in `data/cli_lab.json`. The course pages are those of the Networking Academy (CCNA 3, modules 2
and 3) as they stand at cisco.tu-sofia.bg. cisco.com answers 403 to programs, so nothing there was read.

| Command or claim | How | Result | Page |
| --- | --- | --- | --- |
| The lowest bridge ID is the root. It is the priority, 32768 from the start, with the VLAN added, and then the hardware address | Page | Confirmed | ciscopress.com, 2832407, parts 4 and 5; course page 2.1.2.6 |
| Priority goes from 0 to 61440 in steps of 4096 | Page | Confirmed | ciscopress.com, 2832407, part 6 |
| `spanning-tree vlan 10 root primary` takes 24576, or 4096 less than the lowest there is. `root secondary` takes 28672 | Page | Confirmed. That it is refused when another one has 0 is our own reading | the same |
| `spanning-tree vlan 10 priority 4096`, which is also what stands in the settings | Page | Confirmed | the same |
| How `show spanning-tree` is laid out: Root ID, Bridge ID, "sys-id-ext", Role, Sts, Cost, `Desg FWD 19 128.5 P2p` | Page | Confirmed. The addresses, times and port numbers are left out here, and the note says so | the same |
| A way costs 2 at 10 Gbit/s, 4 at 1 Gbit/s, 19 at 100 Mbit/s and 100 at 10 Mbit/s, added up along the way | Page | Confirmed | course page 2.1.2.4 |
| Between equal ways: the bridge ID of the sender, then the port of the sender, then the switch's own port | Source code | Confirmed | Linux, net/bridge/br_stp.c, br_should_become_root_port |
| Each VLAN has a tree of its own | Page | Confirmed, for PVST+ | ciscopress.com, 2832407, part 5 |
| Two cables of 100 Mbit/s that count as one cost 12, beside 19 for one | Page | Confirmed: `Po1 Root FWD 12 128.64 P2p` | Cisco Networking Academy, "Lab - Implement EtherChannel" (2020), read as a PDF at edu-cisco.org |
| Two cables of 1 Gbit/s that count as one cost 3, and 4 when one of them is lost | Search | Confirmed by the search result, in a guide from Cisco. The page itself answers 403 to programs | cisco.com, Campus 3.0 Virtual Switching System Design Guide, chapter 3 |
| What more than two cables cost | Search | Not confirmed. Users give numbers that contradict each other (2 or 3 for 4 Gbit/s), and no official page was found. The sheet gives no number, tries every cost from 1 up to that of two, and says that it doesn't know where that decides which port waits. That more cables never cost more than two is our own reading of the rows above | community.cisco.com, 2401310; cisco.com, document 221588, for the cost following the number of cables |
| A port channel comes after the ordinary ports when two ways are equal | Page | Confirmed: it is port 64 where the ordinary ones are 1 and 2 (`128.64`, `128.1`) | the same lab, "Lab - Implement EtherChannel" |
| LACP: active asks, passive answers, and passive with passive makes no group | Page | Confirmed | course page 3.1.2.3; docs.kernel.org, bonding, lacp_active |
| All ports: the same speed, and the same VLANs or the same trunk. What is set on the port channel goes for its ports | Page | Confirmed | course pages 3.2.1.1 and 3.2.2.2 |
| `channel-group 1 mode active`, `interface port-channel 1`, at most eight ports in use | Page | Confirmed | course pages 3.2.1.2 and 3.2.1.3; ciscopress.com, 2990405, part 4 |
| `show etherchannel summary`: P, I, s, D, S and U. The number may be another at the other end | Page | Confirmed | ciscopress.com, 2990405, part 4; course page 3.2.2.1 |
| A port that gets no answer in LACP works alone, on a Catalyst 2960 with IOS 15.0(2) | Page | Confirmed: `Po1(SD) LACP Fa0/1(I) Fa0/2(I)`, where I is stand-alone, with one end active and no LACP at the other. The sheet does the same | Cisco Networking Academy, "Lab - Troubleshooting EtherChannel" (3.2.2.4), read at sites.radford.edu |
| On a Catalyst 9300 such a port is suspended | Search | Confirmed by the search result: "ports in the port channel are moved to suspended state". The same guide says both that working alone is off and that it is on from the start, so the note only says what is done with the port. The command is `port-channel standalone-disable`. It is not in the game | cisco.com, Catalyst 9300 Layer 2 guide, IOS XE 17.12 |
| Linux: with nobody answering, one card of the bond is used | Page | Confirmed (`lacp_strict` off, as from the start). Not in the game, since no Linux computer is in a group there | docs.kernel.org, bonding |
| `ip link set dev br0 type bridge priority 4096` | Page | Confirmed | man7.org, ip-link(8) |
| `modprobe bonding mode=802.3ad miimon=100`, `ip link set eth0 master bond0`, `/proc/net/bonding/bond0` | Page | Confirmed | docs.kernel.org, bonding |

Not shown: the costs and the numbers of single ports, `portfast`, BPDU guard, `mode on`, PAgP, how the cables in a group share the traffic, and ports with addresses in a group. The highest
number of a group is 24 on the sheet. It differs between models, and no page was read for it.

## Zeb's weeks at a workplace, 2026-12-30

No reality note. It is what the form and the people say in March 2009.

| Claim | How | Result | Page |
| --- | --- | --- | --- |
| Somebody at the workplace looks after the pupil, and is named | Page | Confirmed for today: a supervisor is needed for every pupil at a workplace | skolverket.se, Organisera arbetsplatsförlagt lärande (apl); av.se, Praktik för minderåriga |
| The pupil is not employed by the company, and the school answers for the weeks | Page | Confirmed for today. The game says nothing of pay for them | skolverket.se, same page |
| Which rules held in 2009 | Page | AFS 2012:3 replaced AFS 1996:1 in 2013, so the rules of today are not those of 2009. The game therefore names no law and no authority | av.se, AFS 2012:3 |

Left out: how many hours a pupil may be there in a day in 2009, that the form has to be signed every week, and what it is called. No page was found that says so for that year. The form has hours on it that the school and the firm have agreed on, and is the school's own.
