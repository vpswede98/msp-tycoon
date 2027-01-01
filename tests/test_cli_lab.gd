extends "res://tests/case_lab.gd"
## Routers and switches on a sheet, set up by typing. The first ones are networks as they are set in a course, typed in as they would be on real
## equipment, some of them wrong in one place. What each line goes by is in docs/NOTE_CHECKS.md.

const ALL := "Success rate is 100 percent (5/5)"
const NONE := "Success rate is 0 percent (0/5)"
const MODELS: PackedStringArray = ["r5", "r8", "r40", "m24", "k24"]


## Type these to a box, each followed by Enter. What came of the last one is given back. "%" before a line in `lines` says that it is to be refused.
func typed(h: LabHost, id: String, lines: Array) -> Array[String]:
	var session := CliLab.new()
	session.open(h.get_state(), id)
	var said: Array[String] = []
	for raw: String in lines:
		var line: String = raw.trim_prefix("%")
		var out: Dictionary = session.enter(line, h.get_state())
		said = []
		said.assign(out["lines"] as Array)
		if not (out["commands"] as Array).is_empty():
			said.append_array(session.answer(_carried_out(h, out["commands"]), h.get_state()))
		var is_refused: bool = said.any(func(text: String) -> bool: return text.begins_with("% "))
		equal(is_refused, raw.begins_with("%"), "%s: \"%s\" says %s" % [device(h, id)["name"], line, said])
		check(not "\n".join(said).contains("{"), "a gap after \"%s\": %s" % [line, said])
	return said


func _carried_out(h: LabHost, commands: Array) -> Array[Dictionary]:
	var replies: Array[Dictionary] = []
	h.begin_step()
	for command: NetCommand in commands:
		replies.append(h.submit(command))
		if not bool(replies[-1]["ok"]):
			break
	h.end_step()
	if not bool(replies[-1]["ok"]) and replies.size() > 1:
		h.drop_step()
	return replies


func conf(h: LabHost, id: String, lines: Array) -> Array[String]:
	return typed(h, id, ["enable", "configure terminal"] + lines)


func shows(h: LabHost, id: String, line: String) -> Array[String]:
	return typed(h, id, ["enable", line])


## The settings without what stands above them.
func settings(h: LabHost, id: String) -> Array[String]:
	return shows(h, id, "show running-config").slice(3)


## What one box prints as its settings sets a new one the same way.
func _typed_again(h: LabHost, id: String, model: String) -> void:
	var before: Array[String] = settings(h, id)
	var other: LabHost = lab()
	var fresh: String = put(other, model)
	conf(other, fresh, before)
	equal("\n".join(settings(other, fresh)), "\n".join(before), model + ": its settings typed into a new one")


func has_line(lines: Array[String], line: String, label: String) -> void:
	check(lines.has(line), "%s: \"%s\" is in\n%s" % [label, line, "\n".join(lines)])


# 1. Two VLANs on one cable to a router. The usual first exercise.
func _on_a_stick(h: LabHost, tag: int = 20) -> Dictionary:
	var r: String = put(h, "r40")
	var s: String = put(h, "s8v")
	for vlan: int in [10, 20]:
		does(h, SetVlanCommand.new(s, vlan, "V%d" % vlan))
	trunk(h, s, "1", 1, [10, 20])
	access(h, s, "2", 10)
	access(h, s, "3", 20)
	join(h, r + "/port1", s + "/1")
	conf(h, r, ["hostname R1", "interface g0/1.10", "encapsulation dot1Q 10", "ip address 10.0.10.1 255.255.255.0", "interface GigabitEthernet0/1.%d" % tag, "encapsulation dot1q %d" % tag,
			"ip address 10.0.20.1 255.255.255.0", "interface gi 0/1", "no shutdown", "end"])
	var a: String = at(h, "10.0.10.10", "10.0.10.1")
	var b: String = at(h, "10.0.20.10", "10.0.20.1")
	join(h, a + "/eth0", s + "/2")
	join(h, b + "/eth0", s + "/3")
	return {"r": r, "s": s, "a": a, "b": b}


func test_01_two_vlans_on_one_cable() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _on_a_stick(h)
	equal(str(device(h, n["r"])["name"]), "R1", "hostname is its name on the sheet")
	gives(h, n["a"], "10.0.20.10", "OK", "from one VLAN to the other")
	has_line(shows(h, n["r"], "ping 10.0.20.10"), "!!!!!", "the router reaches it too")
	has_line(shows(h, n["r"], "show ip interface brief"), "GigabitEthernet0/1.20  10.0.20.1       YES manual up                    up", "one line for each network")
	has_line(shows(h, n["r"], "sh ip route"), "C     10.0.10.0/24 is directly connected, GigabitEthernet0/1.10", "a network of its own")
	has_line(shows(h, n["r"], "sh ip route"), "L     10.0.10.1/32 is directly connected, GigabitEthernet0/1.10", "and its own address")
	_typed_again(h, n["r"], "r40")


# 2. Wrong: the router has tag 30 where the switch has VLAN 20.
func test_02_the_wrong_tag() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _on_a_stick(h, 30)
	check(str(pinged(h, n["a"], "10.0.20.10")["code"]) != "OK", "nobody in VLAN 20 is reached")
	var said: Array[String] = shows(h, n["r"], "ping 10.0.20.10")
	has_line(said, ".....", "and the router hears nothing")
	has_line(said, NONE, "none of five")
	gives(h, n["a"], "10.0.10.1", "OK", "VLAN 10 is as it should be")
	conf(h, n["r"], ["no interface g0/1.30", "interface g0/1.20", "%ip address 10.0.20.1 255.255.255.0", "encapsulation dot1Q 20", "ip address 10.0.20.1 255.255.255.0"])
	gives(h, n["a"], "10.0.20.10", "OK", "with the right one")


# 3. Two offices with a router each, and a route in both. Without the one back, the router itself gets an answer where the computer behind it gets none.
func _two_offices(h: LabHost, back: bool = true) -> Dictionary:
	var r1: String = put(h, "r40")
	var r2: String = put(h, "r40")
	join(h, r1 + "/port2", r2 + "/port2")
	conf(h, r1, ["hostname R1", "int g0/1", "ip add 192.168.1.1 255.255.255.0", "no shut", "exit", "int g0/2", "ip add 10.1.1.1 255.255.255.252", "no shut", "exit",
			"ip route 192.168.2.0 255.255.255.0 10.1.1.2"])
	conf(h, r2, ["hostname R2", "int g0/1", "ip add 192.168.2.1 255.255.255.0", "int g0/2", "ip add 10.1.1.2 255.255.255.252"] + (["ip route 192.168.1.0 255.255.255.0 10.1.1.1"] if back else []))
	var a: String = at(h, "192.168.1.10", "192.168.1.1")
	var b: String = at(h, "192.168.2.10", "192.168.2.1")
	join(h, a + "/eth0", r1 + "/port1")
	join(h, b + "/eth0", r2 + "/port1")
	return {"r1": r1, "r2": r2, "a": a, "b": b}


func test_03_routes_typed_in() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _two_offices(h)
	gives(h, n["a"], "192.168.2.10", "OK", "from one office to the other")
	has_line(shows(h, n["r1"], "show ip route"), "S     192.168.2.0/24 [1/0] via 10.1.1.2", "a way that was typed in")
	has_line(shows(h, n["r1"], "show ip route"), "Gateway of last resort is not set", "there is none for everything else")
	equal(shows(h, n["r1"], "traceroute 192.168.2.10"), ["Tracing the route to 192.168.2.10", "  1 10.1.1.2", "  2 192.168.2.10"], "the way there")
	_typed_again(h, n["r1"], "r40")
	conf(h, n["r1"], ["ip route 10.9.9.0 255.255.255.0 10.1.1.2"])
	var said: Array[String] = shows(h, n["r1"], "ping 10.9.9.9")
	has_line(said, "U.U.U", "R2 knows no way there, and says so")
	has_line(said, "10.1.1.2 says that it can't get it any further.", "which one it was")
	conf(h, n["r1"], ["%no ip route 10.8.8.0 255.255.255.0", "no ip route 10.9.9.0 255.255.255.0", "ip route 0.0.0.0 0.0.0.0 10.1.1.2 200"])
	has_line(shows(h, n["r1"], "show ip route"), "S*    0.0.0.0/0 [200/0] via 10.1.1.2", "with a distance")
	has_line(shows(h, n["r1"], "show ip route"), "Gateway of last resort is 10.1.1.2 to network 0.0.0.0", "and now there is one for everything else")


func test_04_no_way_back() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _two_offices(h, false)
	gives(h, n["a"], "192.168.2.10", "NO_RETURN_ROUTE", "the answer finds no way back to the computer")
	has_line(shows(h, n["r1"], "ping 192.168.2.10"), ALL, "but to the router, which asks from the address on the cable between them")
	conf(h, n["r2"], ["ip route 192.168.1.0 255.255.255.0 10.1.1.1"])
	gives(h, n["a"], "192.168.2.10", "OK", "with a route back")


# 5. OSPF between them. Wrong at first: R2 does not count the cable between them in.
func test_05_ospf_with_a_line_missing() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _two_offices(h, false)
	conf(h, n["r1"], ["no ip route 192.168.2.0 255.255.255.0", "router ospf 1", "router-id 1.1.1.1", "network 192.168.1.0 0.0.0.255 area 0", "network 10.1.1.0 0.0.0.3 area 0", "passive-interface g0/1"])
	conf(h, n["r2"], ["router ospf 7", "router-id 2.2.2.2", "network 192.168.2.0 0.0.0.255 area 0"])
	equal(shows(h, n["r1"], "show ip ospf neighbor"), ["No neighbour."], "nobody says hello back")
	gives(h, n["a"], "192.168.2.10", "NO_ROUTE", "so it has not heard of the other office")
	conf(h, n["r2"], ["router ospf 7", "network 10.1.1.0 0.0.0.3 area 0"])
	var near: Array[String] = shows(h, n["r1"], "show ip ospf neighbor")
	equal(near.size(), 2, "one neighbour: " + "\n".join(near))
	check(near[-1].begins_with("2.2.2.2           1   FULL/DR") and near[-1].ends_with("10.1.1.2        GigabitEthernet0/2"), "and which: " + near[-1])
	has_line(shows(h, n["r1"], "show ip route"), "O     192.168.2.0/24 [110/2] via 10.1.1.2, GigabitEthernet0/2", "what it has heard")
	gives(h, n["a"], "192.168.2.10", "OK", "another process number does not matter")
	conf(h, n["r1"], ["interface g0/2", "ip ospf cost 10", "exit", "%router ospf 2"])
	has_line(shows(h, n["r1"], "show ip route"), "O     192.168.2.0/24 [110/11] via 10.1.1.2, GigabitEthernet0/2", "with a cost")
	_typed_again(h, n["r1"], "r40")
	conf(h, n["r1"], ["no router ospf 1"])
	equal(shows(h, n["r1"], "show ip ospf neighbor"), ["OSPF is not running."], "off again")


# 6. Addresses from the router. Wrong at first: nobody has said which gateway goes with them.
func test_06_addresses_from_the_router() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _two_offices(h)
	var s: String = put(h, "s8")
	does(h, DisconnectCableCommand.new(cable_in(h, n["r1"] + "/port1")))
	join(h, n["r1"] + "/port1", s + "/1")
	conf(h, n["r1"], ["ip dhcp excluded-address 192.168.1.1 192.168.1.20", "ip dhcp pool OFFICE", "network 192.168.1.0 255.255.255.0", "dns-server 192.168.2.10"])
	var c: String = put(h, "pc")
	join(h, c + "/eth0", s + "/2")
	equal(str(device(h, c)["ports"]["eth0"]["ip"]), "192.168.1.21", "the first one after those it never gives")
	gives(h, c, "192.168.1.1", "OK", "the router is on its own network")
	check(str(pinged(h, c, "192.168.2.10")["code"]) != "OK", "without a gateway it gets no further")
	conf(h, n["r1"], ["ip dhcp pool OFFICE", "default-router 192.168.1.1"])
	does(h, RenewAddressCommand.new(c))
	gives(h, c, "192.168.2.10", "OK", "with one it does")
	equal(str(device(h, c)["dns"]), "192.168.2.10", "and it was told of a name server")
	equal(shows(h, n["r1"], "show ip dhcp binding")[1], "192.168.1.21     " + str(device(h, c)["name"]), "who has which")
	_typed_again(h, n["r1"], "r40")
	conf(h, n["r1"], ["no ip dhcp excluded-address 192.168.1.1 192.168.1.20", "%no ip dhcp excluded-address 192.168.1.1", "no ip dhcp pool office", "%no ip dhcp pool office"])
	equal(device(h, n["r1"])["gives"], [], "nothing is left")
	equal(device(h, n["r1"])["spared"], [], "of either")


# 7. A small router with the internet on one side: an address from the provider, and then one that is typed in.
func test_07_out_on_the_internet() -> void:
	var h: LabHost = lab()
	var cloud: String = put(h, "internet")
	var r: String = put(h, "r8")
	join(h, cloud + "/lan", r + "/wan")
	conf(h, r, ["interface g0/0", "ip address dhcp"])
	var a: String = at(h, "192.168.0.10", "192.168.0.1")
	join(h, a + "/eth0", r + "/lan1")
	gives(h, a, "198.51.100.53", "OK", "out and back")
	has_line(shows(h, r, "ping 198.51.100.53"), ALL, "the router as well")
	var given: Dictionary = device(h, r)["wan"]
	has_line(shows(h, r, "show ip route"), "S*    0.0.0.0/0 [254/0] via " + str(given["gateway"]), "a way out from the provider counts as 254")
	has_line(settings(h, r), " ip address dhcp", "and that is how it is set")
	var public: Dictionary = device(h, cloud)["public"]
	conf(h, r, ["interface g0/0", "ip address %s %s" % [public["ip"], public["mask"]]])
	check(str(pinged(h, a, "198.51.100.53")["code"]) != "OK", "an address, and no way out")
	has_line(shows(h, r, "show ip route"), "Gateway of last resort is not set", "which the table says")
	conf(h, r, ["ip route 0.0.0.0 0.0.0.0 " + str(public["gateway"])])
	gives(h, a, "198.51.100.53", "OK", "with a route for everything else")
	equal(str(device(h, r)["wan"]["gateway"]), str(public["gateway"]), "its page shows the same")
	conf(h, r, ["interface g0/2", "ip address 192.168.5.1 255.255.255.0", "interface g0/1.20", "encapsulation dot1Q 20", "ip address 192.168.20.1 255.255.255.0", "interface vlan 1", "ip address 192.168.7.1 255.255.255.0"])
	var nets: Array = (device(h, r)["nets"] as Array).map(func(net: Dictionary) -> Array: return [net["ip"], net["port"], net["tag"]])
	equal(nets, [["192.168.7.1", "", 0], ["192.168.5.1", "lan2", 0], ["192.168.20.1", "lan1", 20]], "its networks, as its page has them")
	conf(h, r, ["interface vlan 1", "%no ip address", "%interface g0/7", "%interface vlan 2"])


# 8. A switch that routes: two VLANs, a port of its own to a router, and what cannot be typed in the wrong order.
func test_08_a_switch_that_routes() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "m24")
	conf(h, s, ["hostname Core", "vlan 10", "name Office", "vlan 20", "interface range g0/1 - 4", "switchport mode access", "switchport access vlan 10", "interface g0/5", "switchport access vlan 20",
			"interface vlan 10", "ip address 10.0.10.1 255.255.255.0", "no shutdown", "interface vlan 20", "ip address 10.0.20.1 255.255.255.0", "ip routing",
			"interface g0/24", "%ip address 10.0.0.2 255.255.255.252", "no switchport", "ip address 10.0.0.2 255.255.255.252", "%switchport access vlan 10", "exit", "ip route 0.0.0.0 0.0.0.0 10.0.0.1"])
	var r: String = put(h, "r40")
	conf(h, r, ["int g0/1", "ip address 10.0.0.1 255.255.255.252", "int g0/2", "ip address 10.0.99.1 255.255.255.0", "ip route 10.0.0.0 255.255.0.0 10.0.0.2"])
	join(h, s + "/24", r + "/port1")
	var a: String = at(h, "10.0.10.10", "10.0.10.1")
	var b: String = at(h, "10.0.20.10", "10.0.20.1")
	var c: String = at(h, "10.0.99.10", "10.0.99.1")
	join(h, a + "/eth0", s + "/2")
	join(h, b + "/eth0", s + "/5")
	join(h, c + "/eth0", r + "/port2")
	gives(h, a, "10.0.20.10", "OK", "from one VLAN to the other")
	gives(h, a, "10.0.99.10", "OK", "and out through the port of its own")
	has_line(shows(h, s, "ping 10.0.99.10"), ALL, "the switch asks from its own port")
	has_line(shows(h, s, "show ip interface brief"), "Vlan10                 10.0.10.1       YES manual up                    up", "an address in a VLAN")
	has_line(shows(h, s, "show interfaces status"), "Gi0/24    connected    routed", "a port in no VLAN")
	_typed_again(h, s, "m24")
	conf(h, s, ["interface g0/24", "switchport"])
	check(str(pinged(h, a, "10.0.99.10")["code"]) != "OK", "back among the VLANs its address is gone")


# 9. The switch that is only set by typing gets an address, and the way to other networks.
func test_09_an_address_for_the_switch_itself() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "k24")
	conf(h, s, ["%ip default-gateway 10.0.1.1", "interface vlan 1", "ip address 10.0.1.2 255.255.255.0", "no shutdown", "exit", "ip default-gateway 10.0.1.1"])
	equal(device(h, s)["own"], {"vlan": 1, "ip": "10.0.1.2", "mask": M, "gateway": "10.0.1.1"}, "what is set")
	var r: String = put(h, "r40")
	conf(h, r, ["int g0/1", "ip add 10.0.1.1 255.255.255.0", "int g0/2", "ip add 10.0.2.1 255.255.255.0"])
	var a: String = at(h, "10.0.2.10", "10.0.2.1")
	join(h, r + "/port1", s + "/1")
	join(h, a + "/eth0", r + "/port2")
	gives(h, a, "10.0.1.2", "OK", "reached from another network")
	has_line(settings(h, s), "ip default-gateway 10.0.1.1", "in its settings")
	conf(h, s, ["no ip default-gateway"])
	check(str(pinged(h, a, "10.0.1.2")["code"]) != "OK", "without it the answer does not come back")
	conf(h, s, ["%ip route 0.0.0.0 0.0.0.0 10.0.1.1", "interface fa0/1", "%ip address 10.0.1.3 255.255.255.0"])


# 10. The windows and the black one show the same: what is set in one is there in the other.
func test_10_the_windows_show_the_same() -> void:
	var h: LabHost = lab()
	var r: String = put(h, "r40", "R1")
	face(h, r, 1, "10.0.1.1")
	var ten: int = net(h, r, "10.0.10.1", "port1", 10)
	route(h, r, "10.0.9.0", "10.0.1.9", M, 5)
	does(h, LabRelayCommand.new(r, ten, "10.0.1.5"))
	does(h, SetDhcpCommand.new(r, true, "10.0.1.100", "10.0.1.150", 1))
	var lines: Array[String] = settings(h, r)
	for line: String in ["hostname R1", "interface GigabitEthernet0/1", " ip address 10.0.1.1 255.255.255.0", "interface GigabitEthernet0/1.10", " encapsulation dot1Q 10", " ip helper-address 10.0.1.5",
			"ip route 10.0.9.0 255.255.255.0 10.0.1.9 5", "ip dhcp excluded-address 10.0.1.1 10.0.1.99", "ip dhcp excluded-address 10.0.1.151 10.0.1.254", " network 10.0.1.0 255.255.255.0"]:
		has_line(lines, line, "from the windows")
	_typed_again(h, r, "r40")
	equal(shows(h, r, "show running-config interface g0/1.10").slice(4), ["interface GigabitEthernet0/1.10", " encapsulation dot1Q 10", " ip address 10.0.10.1 255.255.255.0", " ip helper-address 10.0.1.5", "end"] as Array[String], "one of them")


# 11. A list that is typed in, one line put between two others, and what the router prints of it.
func test_11_an_access_list() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _two_offices(h)
	conf(h, n["r1"], ["access-list 101 deny icmp 192.168.1.0 0.0.0.255 host 192.168.2.10", "access-list 101 permit ip any any", "int g0/1", "ip access-group 101 in"])
	equal(shows(h, n["r1"], "show access-lists"), ["Extended IP access list 101", "    10 deny icmp 192.168.1.0 0.0.0.255 host 192.168.2.10", "    20 permit ip any any"] as Array[String], "what is in it")
	gives(h, n["a"], "192.168.2.10", LabAcl.CODE, "it is stopped")
	has_line(settings(h, n["r1"]), " ip access-group 101 in", "at the port")
	has_line(settings(h, n["r1"]), "access-list 101 permit ip any any", "and in the settings")
	_typed_again(h, n["r1"], "r40")
	conf(h, n["r1"], ["ip access-list extended 101", "5 permit icmp host 192.168.1.10 any echo", "%permit icmp any", "%permit icmp any any log", "%no 7", "%no permit tcp any any"])
	gives(h, n["a"], "192.168.2.10", "OK", "with one before it")
	has_line(settings(h, n["r1"]), " 5 permit icmp host 192.168.1.10 any echo", "with its number")
	_typed_again(h, n["r1"], "r40")
	conf(h, n["r1"], ["ip access-list extended 101", "no 5", "exit", "%ip access-list standard 101", "%ip access-list extended 20", "access-list 3 permit 192.168.1.0 255.255.255.0", "no access-list 3", "%no access-list 3",
			"int g0/1", "%no ip access-group 102 in", "no ip access-group 101 in"])
	gives(h, n["a"], "192.168.2.10", "OK", "nothing stands there any more")
	conf(h, n["r2"], ["access-list 1 deny 10.1.1.1", "access-list 1 permit any", "int g0/2", "ip access-group 1 in"])
	var said: Array[String] = shows(h, n["r1"], "ping 192.168.2.10")
	has_line(said, "U.U.U", "the other router says no")
	has_line(said, NONE, "each time")
	equal(shows(h, n["r1"], "traceroute 192.168.2.10").slice(0, 2), ["Tracing the route to 192.168.2.10", "  1 10.1.1.2 !A"] as Array[String], "and a trace shows who")
	equal(shows(h, n["r2"], "show ip access-lists 1"), ["Standard IP access list 1", "    10 deny 10.1.1.1", "    20 permit any"] as Array[String], "one that looks at the sender")
	conf(h, n["r2"], ["int g0/2", "no ip access-group 1 in", "int g0/1", "ip access-group 1 out"])
	equal(shows(h, n["r1"], "traceroute 192.168.2.10").slice(0, 3), ["Tracing the route to 192.168.2.10", "  1 10.1.1.2", "  2 10.1.1.2 !A"] as Array[String], "on the way out it is one step later")


# 12. Address translation, as it is set in a course: a list of who, and a port that leads in.
func test_12_address_translation() -> void:
	var h: LabHost = lab()
	var cloud: String = put(h, "internet")
	var r: String = put(h, "r8")
	join(h, cloud + "/lan", r + "/wan")
	conf(h, r, ["interface g0/0", "ip address dhcp", "ip nat outside", "%ip nat inside", "interface vlan 1", "ip nat inside", "exit", "%ip nat inside source list 7 interface g0/0 overload",
			"access-list 7 permit 192.168.0.0 0.0.0.255", "ip nat inside source list 7 interface g0/0 overload", "%ip nat inside source list 7 interface g0/1 overload"])
	var a: String = at(h, "192.168.0.10", "192.168.0.1")
	join(h, a + "/eth0", r + "/lan1")
	var d: String = serving(h, "192.168.0.20", "192.168.0.1", ["web"])
	join(h, d + "/eth0", r + "/lan2")
	gives(h, a, "198.51.100.53", "OK", "out and back")
	var outside: String = str(device(h, r)["wan"]["ip"])
	conf(h, r, ["ip nat inside source static tcp 192.168.0.20 80 interface g0/0 8080", "%ip nat inside source static tcp 192.168.0.20 80 192.0.2.77 8080"])
	equal(str(connects(h, cloud, outside, 8080)["code"]), "OK", "a visitor on another port gets in")
	var lines: Array[String] = settings(h, r)
	for line: String in ["access-list 7 permit 192.168.0.0 0.0.0.255", "ip nat inside source list 7 interface GigabitEthernet0/0 overload", "ip nat inside source static tcp 192.168.0.20 80 interface GigabitEthernet0/0 8080",
			" ip nat outside", " ip nat inside"]:
		has_line(lines, line, "in the settings")
	conf(h, r, ["%no access-list 7", "no ip nat inside source list 7 interface g0/0 overload", "no access-list 7", "no ip nat inside source static tcp 192.168.0.20 80 %s 8080" % outside])
	equal([device(h, r)["nat"], device(h, r)["rules"]], [false, []], "off, and the port is shut")
	check(str(pinged(h, a, "198.51.100.53")["code"]) != "OK", "nobody gets out now")


# 13. Which switch is the root, typed on the one that is not the oldest.
func test_13_the_root_of_the_tree() -> void:
	var h: LabHost = lab()
	var one: String = put(h, "m24", "One")
	var two: String = put(h, "m24", "Two")
	join(h, one + "/1", two + "/1")
	join(h, one + "/2", two + "/2")
	has_line(shows(h, one, "show spanning-tree vlan 1"), "             This bridge is the root", "the oldest, as it comes")
	has_line(shows(h, two, "show spanning-tree vlan 1"), "Gi0/2               Altn BLK 4         P2p", "and the other one has the spare")
	conf(h, two, ["spanning-tree vlan 1 root primary"])
	var said: Array[String] = shows(h, one, "show spanning-tree vlan 1")
	for line: String in ["VLAN0001", "  Root ID    Priority    24577", "             Cost        4", "             Port        Gi0/1", "  Bridge ID  Priority    32769  (priority 32768 sys-id-ext 1)",
			"Gi0/1               Root FWD 4         P2p", "Gi0/2               Altn BLK 4         P2p", "The root is Two."]:
		has_line(said, line, "seen from One")
	said = shows(h, two, "show spanning-tree vlan 1")
	for line: String in ["             This bridge is the root", "  Bridge ID  Priority    24577  (priority 24576 sys-id-ext 1)", "Gi0/2               Desg FWD 4         P2p"]:
		has_line(said, line, "seen from Two")
	has_line(settings(h, two), "spanning-tree vlan 1 priority 24576", "the number stands in the settings")
	_typed_again(h, two, "m24")
	conf(h, one, ["vlan 20", "exit", "spanning-tree vlan 20 priority 4096", "span vlan 1 root sec", "%spanning-tree vlan 1 priority 1000", "%spanning-tree vlan 1 priority", "%spanning-tree vlan 1 priority 65536"])
	equal(device(h, one)["tree_first"], {"1": 28672, "20": 4096}, "one number for each VLAN")
	has_line(shows(h, one, "show spanning-tree vlan 20"), "Nothing answers at the other end of any port in VLAN 20.", "no port with a light carries it yet")
	conf(h, one, ["interface g0/1", "switchport mode trunk"])
	for line: String in ["VLAN0001", "VLAN0020"]:
		has_line(shows(h, one, "show spanning-tree"), line, "all of them after each other")
	conf(h, one, ["no spanning-tree vlan 1 priority", "no spanning-tree vlan 20 priority"])
	check(not device(h, one).has("tree_first"), "as from the start")
	conf(h, two, ["spanning-tree vlan 1 priority 0"])
	conf(h, one, ["%spanning-tree vlan 1 root primary"])


# 14. Two cables as one, with the VLANs set for both at once.
func test_14_two_cables_as_one() -> void:
	var h: LabHost = lab()
	var one: String = put(h, "m24", "One")
	var two: String = put(h, "m24", "Two")
	join(h, one + "/1", two + "/1")
	join(h, one + "/2", two + "/2")
	equal(shows(h, one, "show etherchannel summary"), ["No port is in a group."] as Array[String], "none yet")
	conf(h, one, ["vlan 10", "interface range g0/1 - 2", "channel-group 1 mode active", "interface port-channel 1", "switchport mode trunk", "switchport trunk allowed vlan 1,10"])
	conf(h, two, ["vlan 10", "int range g0/1 - 2", "chan 3 mode pas", "int po3", "switchport mode trunk", "switchport trunk allowed vlan 1,10"])
	has_line(shows(h, one, "show etherchannel summary"), "1      Po1(SU)         LACP      Gi0/1(P)    Gi0/2(P)", "both are in it")
	var said: Array[String] = shows(h, two, "show spanning-tree vlan 10")
	has_line(said, "Po3                 Root FWD 3         P2p", "one port, and it costs less")
	check(not "\n".join(said).contains("BLK"), "nothing waits")
	var ports: Dictionary = device(h, one)["ports"]
	equal([ports["1"]["mode"], ports["2"]["mode"], ports["1"]["allowed"], ports["2"]["allowed"]], ["trunk", "trunk", [10], [10]], "what is typed for the group goes for both ports")
	var lines: Array[String] = settings(h, one)
	for line: String in ["interface Port-channel1", " switchport mode trunk", " channel-group 1 mode active"]:
		has_line(lines, line, "in the settings")
	_typed_again(h, one, "m24")
	_typed_again(h, two, "m24")
	conf(h, two, ["int g0/2", "switchport trunk allowed vlan 1"])
	has_line(shows(h, two, "show etherchannel summary"), "3      Po3(SU)         LACP      Gi0/1(P)    Gi0/2(s)", "one is set otherwise")
	conf(h, two, ["int g0/2", "no channel-group", "%channel-group 25 mode active", "%channel-group 3 mode on", "%channel-group 3", "exit", "%no interface port-channel 9", "interface port-channel 9", "exit", "no interface port-channel 3"])
	check(not device(h, two).has("bundles"), "no group is left")
	has_line(shows(h, one, "show etherchannel summary"), "1      Po1(SD)         LACP      Gi0/1(I)    Gi0/2(I)", "so the other end works alone")
	conf(h, two, ["int g0/5", "no switchport", "%channel-group 1 mode active"])
	conf(h, put(h, "r40"), ["%interface port-channel 1", "%spanning-tree vlan 1 priority 4096"])


## What more than two cables cost has no number, and that is said under the table.
func test_a_cost_that_is_not_known() -> void:
	var h: LabHost = lab()
	var one: String = put(h, "m24", "One")
	var two: String = put(h, "m24", "Two")
	for port: int in [1, 2, 3]:
		join(h, "%s/%d" % [one, port], "%s/%d" % [two, port])
	for id: String in [one, two]:
		conf(h, id, ["interface range g0/1 - 3", "channel-group 1 mode active"])
	var said: Array[String] = shows(h, two, "show spanning-tree vlan 1")
	for line: String in ["             Cost        -", "Po1                 Root FWD -         P2p"]:
		has_line(said, line, "a line instead of a number")
	check(" ".join(said).contains("more than two cables") and not " ".join(said).contains("may be wrong"), "and why, but nothing is in doubt: %s" % [said])


## The one that forgets: a group and a number that nobody saved are gone after a restart.
func test_a_group_that_nobody_saved() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "k24")
	conf(h, s, ["interface range fa0/1 - 2", "channel-group 2 mode active", "end", "copy running-config startup-config"])
	check(not bool(device(h, s)["unsaved"]), "saved")
	conf(h, s, ["spanning-tree vlan 1 priority 4096", "interface fa0/3", "channel-group 2 mode active"])
	check(bool(device(h, s)["unsaved"]), "not saved")
	var kept: Array[String] = shows(h, s, "show startup-config")
	check(kept.has(" channel-group 2 mode active") and not kept.has("spanning-tree vlan 1 priority 4096"), "what it would start with: %s" % ["\n".join(kept)])
	typed(h, s, ["enable", "reload", ""])
	equal([(device(h, s)["bundles"] as Dictionary).keys(), device(h, s).has("tree_first")], [["1", "2"], false], "only what was saved")


func test_the_question_mark_in_a_list() -> void:
	var h: LabHost = lab()
	var id: String = put(h, "r40")
	var session := CliLab.new()
	session.open(h.get_state(), id)
	session.enter("enable", h.get_state())
	session.enter("configure terminal", h.get_state())
	for pair: Array in [["access-list 101 permit ", "tcp"], ["access-list 101 permit tcp ", "host"], ["access-list 101 permit tcp any any ", "established"], ["access-list 101 permit tcp any any e", "eq"],
			["access-list 101 permit tcp any any eq ", "www"], ["access-list 1 permit ", "any"], ["access-list 101 permit ip any any ", "Enter"], ["access-list 101 permit tcp 10.0.0.0 ", "A.B.C.D"]]:
		var lines: Array[String] = session.help(pair[0], h.get_state())
		check("\n".join(lines).contains(pair[1]), "? after \"%s\" has %s: %s" % [pair[0], pair[1], lines])
		for line: String in lines:
			check(not line.contains("{") and line.length() <= CliHelp.WIDTH, "\"%s\"" % line)
	check(not "\n".join(session.help("access-list 1 permit ", h.get_state())).contains("tcp"), "a list that only looks at the sender has no tcp")
	equal(session.complete("access-list 101 permit tcp any any est", h.get_state()), "access-list 101 permit tcp any any established ", "Tab")
	equal(session.complete("access-list 101 permit tcp any any e", h.get_state()), "access-list 101 permit tcp any any e", "two words begin like that")


func test_a_refused_line_changes_nothing() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _two_offices(h)
	var before: String = JSON.stringify(h.sheet().to_save())
	conf(h, n["r1"], ["int g0/3", "%ip address 10.1.1.2 255.255.255.252", "%ip address 192.168.1.255 255.255.255.0", "%ip address 192.168.1.1", "%ip adress 192.168.1.1 255.255.255.0", "%shutdown",
			"%description To the office", "exit", "%ip route 1.2.3.0 255.255.255.0 172.16.0.1", "%ip nat inside", "%interface serial0/0/0", "%hostname", "%ip dhcp excluded-address 10.0.0.9 10.0.0.1"])
	equal(JSON.stringify(h.sheet().to_save()), before, "nothing has changed")
	equal(typed(h, n["r1"], ["%configure terminal"]).size() > 0, true, "enable comes first")


func test_every_model_answers_the_question_mark() -> void:
	for model: String in MODELS:
		var words := CliLabWords.new(model)
		var texts: Dictionary = words.data["words"]
		var says: Dictionary = words.data["says"]
		check(says.has("invalid") and says.has("sending"), model + ": it can speak")
		for entry: Dictionary in words.data["commands"]:
			if str(entry["line"]) == "do <line>":
				continue
			for mode: String in entry["modes"]:
				var parts: PackedStringArray = str(entry["line"]).split(" ")
				for depth: int in range(1, parts.size() + 1):
					var path: String = " ".join(parts.slice(0, depth))
					check(texts.has(path) or texts.has(mode + "|" + path), "%s: nothing is said of \"%s\" in %s" % [model, path, mode])
		var h: LabHost = lab()
		var id: String = put(h, model)
		var session := CliLab.new()
		session.open(h.get_state(), id)
		session.enter("enable", h.get_state())
		session.enter("configure terminal", h.get_state())
		for place: String in ["", "interface vlan 1", "interface %s0/1" % words.data["port"]["word"], "interface g0/1.10", "interface port-channel 1", "router ospf 1", "ip dhcp pool A", "ip access-list standard A", "ip access-list extended B"]:
			if place != "":
				var out: Dictionary = session.enter(place, h.get_state())
				if not (out["commands"] as Array).is_empty():
					session.answer(_carried_out(h, out["commands"]), h.get_state())
			var lines: Array[String] = session.help("", h.get_state())
			check(lines.size() > 3 and not "\n".join(lines).contains("{"), "%s: ? after \"%s\": %s" % [model, place, "\n".join(lines)])
			for line: String in lines:
				check(line.length() <= CliHelp.WIDTH, "%s: too long: %s" % [model, line])


## What has been typed is on the sheet, so it is in its file and can be taken back.
func test_it_is_kept_and_can_be_taken_back() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _two_offices(h)
	conf(h, n["r1"], ["ip dhcp excluded-address 192.168.1.1 192.168.1.9", "ip dhcp pool OFFICE", "network 192.168.1.0 255.255.255.0", "int g0/1", "no ip address"])
	var other: LabHost = lab()
	check(other.load_save(JSON.parse_string(JSON.stringify(h.sheet().to_save()))), "it can be saved and read")
	equal("\n".join(settings(other, n["r1"])), "\n".join(settings(h, n["r1"])), "and is the same")
	h.undo()
	has_line(settings(h, n["r1"]), " ip address 192.168.1.1 255.255.255.0", "the last line is taken back")
