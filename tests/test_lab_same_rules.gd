extends "res://tests/case_lab.gd"
## Ordinary coursework, twenty networks. Each one that works stands beside one that is wrong in one place, and says what real equipment does
## and why. Where the answers were read is in docs/NOTE_CHECKS.md, under "The sheet in network mode".


# 1. One switch, two computers with the same mask. They ask each other directly.
func test_01_one_switch() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8")
	var a: String = at(h, "192.168.1.10")
	var b: String = at(h, "192.168.1.200")
	join(h, a + "/eth0", s + "/1")
	join(h, b + "/eth0", s + "/2")
	gives(h, a, "192.168.1.200", "OK", "same network")


# 2. The same, but one has the mask of half the network. The question gets there. The answer needs a gateway, and there is none.
func test_02_one_wrong_mask() -> void:
	var h: LabHost = lab()
	var a: String = at(h, "192.168.1.10")
	var b: String = at(h, "192.168.1.200", "", "255.255.255.128")
	join(h, a + "/eth0", b + "/eth0")
	gives(h, a, "192.168.1.200", "NO_RETURN_ROUTE", "it gets there and nothing comes back")
	gives(h, b, "192.168.1.10", "NO_GATEWAY", "the other way it never leaves")


# 3. Two networks on one switch and no router. A computer sends to a gateway for everything outside its own mask, and has none.
func test_03_two_networks_no_router() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8")
	var a: String = at(h, "192.168.1.10")
	var b: String = at(h, "192.168.2.10")
	join(h, a + "/eth0", s + "/1")
	join(h, b + "/eth0", s + "/2")
	gives(h, a, "192.168.2.10", "NO_GATEWAY", "a switch does not join two networks")


func _one_router(h: LabHost, far_gateway: String) -> String:
	var r: String = put(h, "r40")
	face(h, r, 1, "192.168.1.1")
	face(h, r, 2, "192.168.2.1")
	var a: String = at(h, "192.168.1.10", "192.168.1.1")
	var b: String = at(h, "192.168.2.10", far_gateway)
	join(h, a + "/eth0", r + "/port1")
	join(h, b + "/eth0", r + "/port2")
	return a


# 4. A router between. It knows both networks because it has an address on each.
func test_04_one_router() -> void:
	var h: LabHost = lab()
	gives(h, _one_router(h, "192.168.2.1"), "192.168.2.10", "OK", "connected networks need no route")


# 5. The far computer has no gateway. It gets the question and cannot answer.
func test_05_no_gateway_at_the_far_end() -> void:
	var h: LabHost = lab()
	gives(h, _one_router(h, ""), "192.168.2.10", "NO_RETURN_ROUTE", "the far end has nowhere to send the answer")


## 10.0.1.0 - R1 - R2 - R3 - 10.0.3.0. `back` is whether R3 knows the way home.
func _row(h: LabHost, back: bool) -> Array[String]:
	var r: Array[String] = [put(h, "r40"), put(h, "r40"), put(h, "r40")]
	face(h, r[0], 1, "10.0.1.1")
	face(h, r[0], 2, "10.0.12.1", M30)
	face(h, r[1], 1, "10.0.12.2", M30)
	face(h, r[1], 2, "10.0.23.1", M30)
	face(h, r[2], 1, "10.0.23.2", M30)
	face(h, r[2], 2, "10.0.3.1")
	join(h, r[0] + "/port2", r[1] + "/port1")
	join(h, r[1] + "/port2", r[2] + "/port1")
	route(h, r[0], "10.0.3.0", "10.0.12.2")
	route(h, r[1], "10.0.3.0", "10.0.23.2")
	route(h, r[1], "10.0.1.0", "10.0.12.1")
	if back:
		route(h, r[2], "10.0.1.0", "10.0.23.1")
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	var b: String = at(h, "10.0.3.10", "10.0.3.1")
	join(h, a + "/eth0", r[0] + "/port1")
	join(h, b + "/eth0", r[2] + "/port2")
	var out: Array[String] = [a, b]
	out.append_array(r)
	return out


# 6. Three routers in a row with routes in both directions.
func test_06_three_routers() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _row(h, true)
	gives(h, all[0], "10.0.3.10", "OK", "there and back")
	gives(h, all[0], "10.0.3.1", "OK", "a router answers for its far side as well")
	gives(h, all[0], "10.0.23.1", "NO_ROUTE", "but the cable between the other two is a network of its own, and nobody has told the first one of it")
	route(h, all[2], "10.0.23.0", "10.0.12.2", M30)
	gives(h, all[0], "10.0.23.1", "OK", "now it has been told")


# 7. The last one has no route home. Its far side answers its neighbours, and nobody further away.
func test_07_no_route_home() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _row(h, false)
	var result: Dictionary = gives(h, all[0], "10.0.3.10", "NO_RETURN_ROUTE", "the answer is dropped")
	equal(LabCheck.where(result), all[4], "at the third router")
	gives(h, all[1], "10.0.1.10", "NO_ROUTE", "from there it does not even leave")


## Two routers, each with a default route to the other, or only one of them.
func _default_routes(h: LabHost, both: bool) -> String:
	var r1: String = put(h, "r40")
	var r2: String = put(h, "r40")
	face(h, r1, 1, "10.0.1.1")
	face(h, r1, 2, "10.0.12.1", M30)
	face(h, r2, 1, "10.0.12.2", M30)
	face(h, r2, 2, "10.0.2.1")
	join(h, r1 + "/port2", r2 + "/port1")
	route(h, r1, "0.0.0.0", "10.0.12.2", "0.0.0.0")
	route(h, r2, "0.0.0.0" if both else "10.0.1.0", "10.0.12.1", "0.0.0.0" if both else M)
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	var b: String = at(h, "10.0.2.10", "10.0.2.1")
	join(h, a + "/eth0", r1 + "/port1")
	join(h, b + "/eth0", r2 + "/port2")
	return a


# 8. A default route at the edge, and a route back.
func test_08_a_default_route() -> void:
	var h: LabHost = lab()
	var a: String = _default_routes(h, false)
	gives(h, a, "10.0.2.10", "OK", "everything it doesn't know goes to the other")
	gives(h, a, "10.0.9.9", "NO_ROUTE", "and the other says that it knows no such network")


# 9. Both have a default route to each other. What neither knows goes back and forth until its time is up.
func test_09_two_default_routes_at_each_other() -> void:
	var h: LabHost = lab()
	var a: String = _default_routes(h, true)
	gives(h, a, "10.0.2.10", "OK", "what one of them has still works")
	var result: Dictionary = gives(h, a, "10.0.9.9", "HOST_UNREACHABLE", "round and round")
	equal(str((result["forward"] as Array)[-1]["key"]), "too_many_hops", "until it is dropped")


## A router with two VLANs on one port. `carried` is what the trunk lets through besides VLAN 1.
func _on_a_stick(h: LabHost, carried: Array) -> String:
	var r: String = put(h, "r8")
	var s: String = put(h, "s8v")
	for vlan: int in [10, 20]:
		does(h, SetVlanCommand.new(s, vlan, ""))
		net(h, r, "10.0.%d.1" % vlan, "lan1", vlan)
	trunk(h, s, "8", 1, carried)
	access(h, s, "1", 10)
	access(h, s, "2", 20)
	var a: String = at(h, "10.0.10.10", "10.0.10.1")
	var b: String = at(h, "10.0.20.10", "10.0.20.1")
	join(h, a + "/eth0", s + "/1")
	join(h, b + "/eth0", s + "/2")
	join(h, s + "/8", r + "/lan1")
	return a


# 10. Router on a stick: out on the trunk with one tag, and back with the other.
func test_10_router_on_a_stick() -> void:
	var h: LabHost = lab()
	gives(h, _on_a_stick(h, [10, 20]), "10.0.20.10", "OK", "through the router and back on the same cable")


# 11. The trunk only lets VLAN 10 through. The router answers on its own side, and nothing gets to the other.
func test_11_a_vlan_missing_on_the_trunk() -> void:
	var h: LabHost = lab()
	var a: String = _on_a_stick(h, [10])
	gives(h, a, "10.0.10.1", "OK", "its gateway is there")
	gives(h, a, "10.0.20.10", "VLAN_MISMATCH", "the trunk throws VLAN 20 away")


## Two switches with a trunk between them, and a computer in VLAN 10 on each and one in VLAN 1.
func _two_switches(h: LabHost, native_there: int) -> Array[String]:
	var s: Array[String] = [put(h, "s8v"), put(h, "s8v")]
	var out: Array[String] = []
	for i: int in 2:
		for vlan: int in [10, 99]:
			does(h, SetVlanCommand.new(s[i], vlan, ""))
		trunk(h, s[i], "8", 1 if i == 0 else native_there, [1, 10] if i == 1 and native_there != 1 else [10])
		access(h, s[i], "1", 10)
		for pair: Array in [["1", "10.0.10.%d"], ["2", "10.0.1.%d"]]:
			out.append(at(h, pair[1] % (10 + i)))
			join(h, out[-1] + "/eth0", s[i] + "/" + pair[0])
	join(h, s[0] + "/8", s[1] + "/8")
	return out


# 12. The same VLAN on two switches is one network. Another VLAN hears nothing of it.
func test_12_a_trunk_between_two_switches() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _two_switches(h, 1)
	gives(h, all[0], "10.0.10.11", "OK", "VLAN 10 with a tag")
	gives(h, all[1], "10.0.1.11", "OK", "the native one without")
	does(h, SetPcAddressCommand.new(all[3], "10.0.10.20", M))
	gives(h, all[0], "10.0.10.20", "VLAN_MISMATCH", "right number and wrong VLAN")


# 13. The two ends call different VLANs native. What has a tag still works. What has none ends up in another VLAN.
func test_13_two_native_vlans() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _two_switches(h, 99)
	gives(h, all[0], "10.0.10.11", "OK", "a tag says which VLAN it is")
	gives(h, all[1], "10.0.1.11", "VLAN_MISMATCH", "without one, each end goes by its own")


# 14. A router hands out addresses on its network, and a computer that asks for one gets mask and gateway as well.
func test_14_dhcp() -> void:
	var h: LabHost = lab()
	var r: String = put(h, "r40")
	face(h, r, 1, "10.0.1.1")
	face(h, r, 2, "10.0.2.1")
	does(h, SetDhcpCommand.new(r, true, "10.0.1.100", "10.0.1.120", 1))
	var a: String = put(h, "pc")
	var b: String = at(h, "10.0.2.10", "10.0.2.1")
	join(h, a + "/eth0", r + "/port1")
	join(h, b + "/eth0", r + "/port2")
	equal([device(h, a)["ports"]["eth0"]["ip"], device(h, a)["gateway"]], ["10.0.1.100", "10.0.1.1"], "what it was given")
	gives(h, a, "10.0.2.10", "OK", "enough to get through the router")


# 15. The one that hands them out is on the other side of a router. The question goes to everybody on its own network and no further.
func test_15_dhcp_behind_a_router() -> void:
	var h: LabHost = lab()
	var near: String = put(h, "r40")
	var far: String = put(h, "r40")
	face(h, near, 1, "10.0.1.1")
	face(h, near, 2, "10.0.12.1", M30)
	face(h, far, 1, "10.0.12.2", M30)
	face(h, far, 2, "10.0.2.1")
	does(h, SetDhcpCommand.new(far, true, "10.0.2.100", "10.0.2.120", 2))
	join(h, near + "/port2", far + "/port1")
	var a: String = put(h, "pc")
	join(h, a + "/eth0", near + "/port1")
	gives(h, a, "10.0.2.1", "NO_LEASE", "nobody passes the question on")


func _home(h: LabHost) -> Array[String]:
	var cloud: String = put(h, "internet")
	var r: String = put(h, "r5")
	join(h, cloud + "/lan", r + "/wan")
	does(h, SetInternetCommand.new(r, "auto"))
	var a: String = at(h, "192.168.0.10", "192.168.0.1")
	join(h, a + "/eth0", r + "/lan1")
	return [cloud, r, a]


# 16. Out through address translation. The router puts its own public address on what it sends.
func test_16_nat() -> void:
	var h: LabHost = lab()
	gives(h, _home(h)[2], "198.51.100.53", "OK", "the answer comes to the router, which knows whose it is")


# 17. The same with translation off. A private address cannot be answered over the internet.
func test_17_nat_off() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _home(h)
	does(h, SetNatCommand.new(all[1], false))
	gives(h, all[2], "198.51.100.53", "NO_NAT", "nobody out there knows 192.168.0.10")


# 18. A web server inside, first without a rule and then with one. From outside only the rule's port is open.
func test_18_a_port_let_in() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _home(h)
	var web: String = serving(h, "192.168.0.20", "192.168.0.1", ["web"])
	join(h, web + "/eth0", all[1] + "/lan2")
	var try_it: Callable = func(port: int) -> String:
		return str((does(h, ConnectCommand.new(all[0], "203.0.113.10", port)).get("connect", {}) as Dictionary).get("code", ""))
	equal(try_it.call(80), "BLOCKED_BY_FIREWALL", "nothing is let in by itself")
	does(h, AddRuleCommand.new(all[1], {"action": "allow", "from": "any", "outside": 1, "proto": "tcp", "port": 80, "to_ip": "192.168.0.20", "to_port": 80}))
	equal(try_it.call(80), "OK", "let in and passed on")
	equal(try_it.call(22), "BLOCKED_BY_FIREWALL", "no other port")


# 19. Two ways to the same place. The longest mask wins, and one with a higher distance waits until the other is gone.
func test_19_longest_mask_and_a_spare() -> void:
	var h: LabHost = lab()
	var r: Array[String] = [put(h, "r40"), put(h, "r40"), put(h, "r40")]
	face(h, r[0], 1, "10.0.1.1")
	for i: int in [1, 2]:
		face(h, r[0], i + 1, "10.0.%d0.1" % i, M30)
		face(h, r[i], 1, "10.0.%d0.2" % i, M30)
		join(h, "%s/port%d" % [r[0], i + 1], r[i] + "/port1")
		route(h, r[i], "10.0.1.0", "10.0.%d0.1" % i)
		face(h, r[i], 2, "10.5.5.%d" % i)
	var s: String = put(h, "s8")
	join(h, r[1] + "/port2", s + "/1")
	join(h, r[2] + "/port2", s + "/2")
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	var b: String = at(h, "10.5.5.10", "10.5.5.1")
	join(h, a + "/eth0", r[0] + "/port1")
	join(h, b + "/eth0", s + "/3")
	var by: Callable = func() -> Array:
		return (gives(h, a, "10.5.5.10", "OK", "it gets there")["forward"] as Array).map(func(hop: Dictionary) -> String: return hop["device"])
	route(h, r[0], "10.5.0.0", "10.0.10.2", "255.255.0.0")
	check(by.call().has(r[1]), "the only way")
	route(h, r[0], "10.5.5.0", "10.0.20.2", M, 200)
	check(by.call().has(r[2]), "a longer mask goes before a lower distance")
	route(h, r[0], "10.5.5.0", "10.0.10.2", M, 5)
	check(by.call().has(r[1]), "among equal masks the lowest distance")
	does(h, DisconnectCableCommand.new(int(device(h, r[0])["ports"]["port2"]["cable_id"])))
	gives(h, a, "10.5.5.10", "NO_RETURN_ROUTE", "the spare takes over, but the answer still goes to the router that was cut off")
	does(h, SetPcAddressCommand.new(b, "10.5.5.10", M, "10.5.5.2"))
	check(by.call().has(r[2]), "with the other as its gateway it gets home as well")


# 20. Two cables between two switches. Without spanning tree it is a storm. With it, one of the cables waits.
func test_20_a_ring() -> void:
	for model: String in ["s8", "s8v", "mixed"]:
		var h: LabHost = lab()
		var s1: String = put(h, "s8v" if model == "mixed" else model)
		var s2: String = put(h, "s8" if model == "mixed" else model)
		var a: String = at(h, "10.0.0.1")
		var b: String = at(h, "10.0.0.2")
		join(h, a + "/eth0", s1 + "/1")
		join(h, b + "/eth0", s2 + "/1")
		join(h, s1 + "/7", s2 + "/7")
		gives(h, a, "10.0.0.2", "OK", model + ": one cable")
		join(h, s1 + "/8", s2 + "/8")
		gives(h, a, "10.0.0.2", {"s8": "LOOP", "s8v": "OK", "mixed": "NOT_KNOWN"}[model], model + ": two cables")
		if model != "s8v":
			does(h, LabRemoveCommand.new(s2))
			continue
		for switch_id: String in [s1, s2]:
			does(h, SetSpanningTreeCommand.new(switch_id, 1, false))
		gives(h, a, "10.0.0.2", "LOOP", "turned off on both")


# And a name server of one's own: it knows what has been written down on it. A computer that is asked and is none says nothing.
func test_21_a_name_server() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8")
	var d: String = serving(h, "10.0.0.53", "", ["names"], {"shop.example": "10.0.0.80"})
	var w: String = serving(h, "10.0.0.80", "", ["web"])
	var a: String = at(h, "10.0.0.10", "", M, "10.0.0.53")
	for i: int in 3:
		join(h, [d, w, a][i] + "/eth0", "%s/%d" % [s, i + 1])
	var ask: Callable = func(name: String) -> String: return str((does(h, LookupCommand.new(a, name)).get("lookup", {}) as Dictionary).get("code", ""))
	equal(ask.call("shop.example"), "OK", "written down there")
	equal(ask.call("other.example"), "NAME_NOT_FOUND", "and not that one")
	does(h, SetPcAddressCommand.new(a, "10.0.0.10", M, "", "10.0.0.80"))
	equal(ask.call("shop.example"), "DNS_NO_ANSWER", "the web server is no name server")
