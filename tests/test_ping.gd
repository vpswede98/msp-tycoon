extends "res://tests/case.gd"
## One test or more for every result code, with the path and the place it failed.


func _texts_are_filled(result: Dictionary, label: String) -> void:
	for key: String in ["title", "text"]:
		check(not str(result[key]).is_empty(), "%s: %s is empty" % [label, key])
	for key: String in ["title", "text", "check"]:
		check(not str(result[key]).contains("{"), "%s: %s has an unfilled placeholder: %s" % [label, key, str(result[key])])
	for hop: Variant in (result["forward"] as Array) + (result["back"] as Array):
		check(not str((hop as Dictionary)["what"]).contains("{"), label + ": hop text has a placeholder: " + str((hop as Dictionary)["what"]))
		check(not str((hop as Dictionary)["what"]).is_empty(), label + ": hop without a sentence")


func test_ok_through_the_switch() -> void:
	var h: GameHost = host()
	lan(h)
	var r: Dictionary = ping(h, "pc1", "192.168.1.20")
	equal(r["code"], "OK", "code")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "pc2"]), "forward path")
	equal(devices_in(r["back"]), PackedStringArray(["pc2", "switch", "pc1"]), "return path")
	equal(r["cables_forward"], [1, 2], "forward cables")
	equal(r["cables_back"], [2, 1], "return cables")
	equal((r["times_ms"] as Array).size(), 4, "four replies")
	var first: Dictionary = (r["forward"] as Array)[0]
	equal(first["out"], "eth0", "pc1 sends out of eth0")
	var middle: Dictionary = (r["forward"] as Array)[1]
	equal([middle["in"], middle["out"]], ["1", "2"], "switch in and out ports")
	equal(r["fail_device"], "", "no failing device")
	equal(r["from"], "pc1", "from")
	equal(r["target"], "192.168.1.20", "target")
	_texts_are_filled(r, "OK")


func test_ok_the_other_way() -> void:
	var h: GameHost = host()
	lan(h)
	var r: Dictionary = ping(h, "pc2", "192.168.1.10")
	equal(r["code"], "OK", "pc2 to pc1")
	equal(devices_in(r["forward"]), PackedStringArray(["pc2", "switch", "pc1"]), "forward path")


func test_ok_direct_cable_without_a_switch() -> void:
	var h: GameHost = host()
	cable(h, "pc1/eth0", "pc2/eth0")
	pc(h, "pc1", "192.168.1.10")
	pc(h, "pc2", "192.168.1.20")
	var r: Dictionary = ping(h, "pc1", "192.168.1.20")
	equal(r["code"], "OK", "two PCs on one cable")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "pc2"]), "no switch in the path")


func test_ok_router_port() -> void:
	var h: GameHost = host()
	lan(h)
	var r: Dictionary = ping(h, "pc1", "192.168.1.1")
	equal(r["code"], "OK", "router answers on its own port")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router"]), "path to the router")


func test_ok_own_address_needs_no_cable() -> void:
	var h: GameHost = host()
	pc(h, "pc1", "192.168.1.10")
	var r: Dictionary = ping(h, "pc1", "192.168.1.10")
	equal(r["code"], "OK", "a PC answers itself")
	equal(r["cables_forward"], [], "no cable was used")
	equal((r["times_ms"] as Array).size(), 4, "still four replies")


func test_ok_through_the_router() -> void:
	var h: GameHost = host()
	routed(h)
	var r: Dictionary = ping(h, "pc1", "10.0.0.20")
	equal(r["code"], "OK", "pc1 to pc2 across the router")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router", "pc2"]), "forward path")
	equal(devices_in(r["back"]), PackedStringArray(["pc2", "router", "switch", "pc1"]), "return path")
	var at_router: Dictionary = (r["forward"] as Array)[2]
	equal([at_router["in"], at_router["out"]], ["eth0", "eth1"], "router in and out ports")
	equal(r["cables_forward"], [1, 2, 3], "forward cables")
	_texts_are_filled(r, "OK routed")
	equal(ping(h, "pc2", "192.168.1.10")["code"], "OK", "and back the other way")
	equal(ping(h, "pc1", "10.0.0.1")["code"], "OK", "the router answers for its far port too")


func test_no_ip() -> void:
	var h: GameHost = host()
	cable(h, "pc1/eth0", "switch/1")
	var r: Dictionary = ping(h, "pc1", "192.168.1.20")
	equal(r["code"], "NO_IP", "code")
	equal(r["fail_device"], "pc1", "it fails at the sender")
	check(str(r["text"]).contains("PC-1"), "the text names the PC")
	_texts_are_filled(r, "NO_IP")


func test_no_link_at_the_sender() -> void:
	var h: GameHost = host()
	pc(h, "pc1", "192.168.1.10")
	var r: Dictionary = ping(h, "pc1", "192.168.1.20")
	equal(r["code"], "NO_LINK", "code")
	equal(r["fail_device"], "pc1", "failing device")
	equal(r["fail_port"], "pc1/eth0", "failing port")
	_texts_are_filled(r, "NO_LINK")


func test_no_link_at_the_router() -> void:
	var h: GameHost = host()
	routed(h)
	h.submit(DisconnectCableCommand.new(3))
	var r: Dictionary = ping(h, "pc1", "10.0.0.20")
	equal(r["code"], "NO_LINK", "code")
	equal(r["fail_device"], "router", "failing device")
	equal(r["fail_port"], "router/eth1", "the empty port is named")
	check(str(r["text"]).contains("ETH 1"), "the text uses the label printed on the router")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router"]), "the path up to where it stopped")
	check(not bool(((r["forward"] as Array)[2] as Dictionary)["ok"]), "the last hop is marked as failed")


func test_no_gateway() -> void:
	var h: GameHost = host()
	lan(h)
	var r: Dictionary = ping(h, "pc1", "10.0.2.5")
	equal(r["code"], "NO_GATEWAY", "code")
	equal(r["fail_device"], "pc1", "it fails at the sender")
	check(str(r["text"]).contains("10.0.2.5") and str(r["text"]).contains("default gateway"), "the text says why")
	_texts_are_filled(r, "NO_GATEWAY")


func test_gateway_unreachable() -> void:
	var h: GameHost = host()
	lan(h)
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.254")
	var r: Dictionary = ping(h, "pc1", "10.0.2.5")
	equal(r["code"], "GATEWAY_UNREACHABLE", "code")
	equal(r["fail_device"], "pc1", "failing device")
	check(str(r["text"]).contains("192.168.1.254"), "the text names the gateway")
	_texts_are_filled(r, "GATEWAY_UNREACHABLE")


func test_gateway_that_is_not_a_router() -> void:
	var h: GameHost = host()
	lan(h)
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.20")
	var r: Dictionary = ping(h, "pc1", "10.0.2.5")
	equal(r["code"], "GATEWAY_UNREACHABLE", "a PC does not forward")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "pc2"]), "the packet got as far as PC-2")
	_texts_are_filled(r, "gateway is a PC")


func test_host_unreachable() -> void:
	var h: GameHost = host()
	lan(h)
	var r: Dictionary = ping(h, "pc1", "192.168.1.99")
	equal(r["code"], "HOST_UNREACHABLE", "code")
	equal(r["fail_device"], "pc1", "the last device that looked")
	_texts_are_filled(r, "HOST_UNREACHABLE")


func test_host_unreachable_when_the_target_is_unplugged() -> void:
	var h: GameHost = host()
	lan(h)
	h.submit(DisconnectCableCommand.new(2))
	var r: Dictionary = ping(h, "pc1", "192.168.1.20")
	equal(r["code"], "HOST_UNREACHABLE", "an unplugged PC cannot answer")


func test_host_unreachable_behind_the_router() -> void:
	var h: GameHost = host()
	routed(h)
	var r: Dictionary = ping(h, "pc1", "10.0.0.99")
	equal(r["code"], "HOST_UNREACHABLE", "code")
	equal(r["fail_device"], "router", "the router was the last to look")
	equal(r["fail_port"], "router/eth1", "it looked out of ETH 1")
	_texts_are_filled(r, "HOST_UNREACHABLE routed")


func test_duplicate_ip_of_the_target() -> void:
	var h: GameHost = host()
	lan(h)
	router(h, "eth0", "192.168.1.20")
	var r: Dictionary = ping(h, "pc1", "192.168.1.20")
	equal(r["code"], "DUPLICATE_IP", "code")
	var dup: Array = r["dup_devices"] as Array
	check(dup.has("pc2") and dup.has("router") and dup.size() == 2, "both owners are listed: " + str(dup))
	check(str(r["text"]).contains("PC-2") and str(r["text"]).contains("the router"), "the text names both")
	equal(r["check"], "Give one of them an address nobody else has.", "neither is on a server")
	_texts_are_filled(r, "DUPLICATE_IP target")


func test_duplicate_ip_of_the_sender() -> void:
	var h: GameHost = host()
	lan(h)
	pc(h, "pc2", "192.168.1.10")
	var r: Dictionary = ping(h, "pc1", "192.168.1.1")
	equal(r["code"], "DUPLICATE_IP", "code")
	var dup: Array = r["dup_devices"] as Array
	check(dup.has("pc1") and dup.has("pc2"), "sender and its twin are listed: " + str(dup))
	_texts_are_filled(r, "DUPLICATE_IP sender")


func test_same_address_on_separate_networks_is_not_a_duplicate() -> void:
	var h: GameHost = host()
	pc(h, "pc1", "192.168.1.10")
	pc(h, "pc2", "192.168.1.10")
	cable(h, "pc1/eth0", "switch/1")
	equal(ping(h, "pc1", "192.168.1.10")["code"], "OK", "no cable between them, no clash")


func test_no_route() -> void:
	var h: GameHost = host()
	lan(h)
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	var r: Dictionary = ping(h, "pc1", "8.8.4.4")
	equal(r["code"], "NO_ROUTE", "code")
	equal(r["fail_device"], "router", "it fails at the router")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router"]), "the path reached the router")
	_texts_are_filled(r, "NO_ROUTE")


func test_no_return_route_without_a_gateway_on_the_target() -> void:
	var h: GameHost = host()
	routed(h)
	pc(h, "pc2", "10.0.0.20", "255.255.255.0", "")
	var r: Dictionary = ping(h, "pc1", "10.0.0.20")
	equal(r["code"], "NO_RETURN_ROUTE", "code")
	equal(r["fail_device"], "pc2", "the target could not answer")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router", "pc2"]), "the request arrived")
	check(not (r["back"] as Array).is_empty(), "the return path shows where the reply stopped")
	check(str(r["text"]).contains("PC-2") and str(r["text"]).contains("default gateway"), "the text gives the reason: " + str(r["text"]))
	_texts_are_filled(r, "NO_RETURN_ROUTE")


func test_no_return_route_with_a_wrong_mask_on_the_target() -> void:
	var h: GameHost = host()
	lan(h)
	# PC-2 thinks its network is only .16 to .31, so .10 looks far away, and it has no gateway.
	pc(h, "pc2", "192.168.1.20", "255.255.255.240")
	var r: Dictionary = ping(h, "pc1", "192.168.1.20")
	equal(r["code"], "NO_RETURN_ROUTE", "code")
	equal(r["fail_device"], "pc2", "failing device")
	_texts_are_filled(r, "NO_RETURN_ROUTE mask")


func test_no_return_route_with_a_wrong_gateway_on_the_target() -> void:
	var h: GameHost = host()
	routed(h)
	pc(h, "pc2", "10.0.0.20", "255.255.255.0", "10.0.0.77")
	var r: Dictionary = ping(h, "pc1", "10.0.0.20")
	equal(r["code"], "NO_RETURN_ROUTE", "code")
	check(str(r["text"]).contains("10.0.0.77"), "the text names the gateway that did not answer")
	_texts_are_filled(r, "NO_RETURN_ROUTE gateway")


func test_longest_prefix_wins_on_the_router() -> void:
	var h: GameHost = host()
	# Overlap is refused by the command, so the engine rule is checked on the sim directly.
	var sim := NetworkSim.new(1)
	sim.set_router_port("router/eth0", Ip.parse("10.0.0.1"), Ip.parse("255.0.0.0"))
	sim.set_router_port("router/eth1", Ip.parse("10.1.1.1"), Ip.parse("255.255.255.0"))
	sim.set_pc_address("pc1", Ip.parse("10.200.0.10"), Ip.parse("255.0.0.0"), Ip.parse("10.0.0.1"))
	sim.set_pc_address("pc2", Ip.parse("10.1.1.20"), Ip.parse("255.255.255.0"), Ip.parse("10.1.1.1"))
	sim.connect_cable("pc1/eth0", "router/eth0")
	sim.connect_cable("pc2/eth0", "router/eth1")
	# PC-1 thinks 10.1.1.20 is local (/8) and finds nobody: the more specific network is behind the router.
	equal(sim.ping("pc1", Ip.parse("10.1.1.20"))["code"], "HOST_UNREACHABLE", "pc1 looks locally and finds nothing")
	# PC-2 sends to its gateway; the router must pick ETH 0 for 10.200.0.10 and ETH 1 for 10.1.1.x.
	var r: Dictionary = sim.ping("pc2", Ip.parse("10.200.0.10"))
	equal(devices_in(r["forward"]), PackedStringArray(["pc2", "router", "pc1"]), "request goes out of the /8 port")
	equal(r["code"], "NO_RETURN_ROUTE", "the reply from pc1 looks locally for 10.1.1.20 and fails")
	check(h != null, "host fixture unused here")


func test_times_are_small_and_grow_with_the_router() -> void:
	var h: GameHost = host()
	routed(h)
	var times: Array = ping(h, "pc1", "10.0.0.20")["times_ms"] as Array
	for value: Variant in times:
		check(int(value) >= 1 and int(value) <= 20, "a bench reply takes a few milliseconds, got %s" % str(value))


func _plain(result: Dictionary, code: String, seen: Dictionary) -> void:
	equal(result["code"], code, "the case gives " + code)
	var plain: String = str(result.get("plain", ""))
	check(plain != "", code + " has a plain sentence")
	check(not plain.contains("{") and not plain.contains("}"), "nothing left to fill in: " + plain)
	check(not plain.contains("!"), "no exclamation mark: " + plain)
	check(not plain.contains("  "), "no gap where a value was empty: " + plain)
	seen[code] = true


func test_every_code_has_a_plain_sentence() -> void:
	var seen: Dictionary = {}
	var h: GameHost = host()
	_plain(ping(h, "pc1", "192.168.1.20"), "NO_IP", seen)
	pc(h, "pc1", "192.168.1.10")
	_plain(ping(h, "pc1", "192.168.1.20"), "NO_LINK", seen)
	lan(h)
	_plain(ping(h, "pc1", "192.168.1.20"), "OK", seen)
	_plain(ping(h, "pc1", "192.168.1.99"), "HOST_UNREACHABLE", seen)
	_plain(ping(h, "pc1", "10.0.0.20"), "NO_GATEWAY", seen)
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.9")
	_plain(ping(h, "pc1", "10.0.0.20"), "GATEWAY_UNREACHABLE", seen)
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	_plain(ping(h, "pc1", "10.0.0.20"), "NO_ROUTE", seen)
	pc(h, "pc1", "192.168.1.20")
	_plain(ping(h, "pc1", "192.168.1.1"), "DUPLICATE_IP", seen)
	var far: GameHost = host()
	routed(far)
	pc(far, "pc2", "10.0.0.20", "255.255.255.0", "")
	_plain(ping(far, "pc1", "10.0.0.20"), "NO_RETURN_ROUTE", seen)
	var net: GameHost = host()
	online(net, "foretag", "fixed", "")
	_plain(ping(net, "pc1", "stadsnat.example"), "NO_DNS_SERVER", seen)
	pc_dns(net, "pc1", "192.168.1.10", "192.168.1.1", "198.51.100.53")
	_plain(ping(net, "pc1", "nobody.example"), "NAME_NOT_FOUND", seen)
	net.submit(SetNatCommand.new("router5", false))
	_plain(ping(net, "pc1", "203.0.113.1"), "NO_NAT", seen)
	_plain(ping(net, "pc1", "stadsnat.example"), "DNS_NO_ANSWER", seen)
	var codes: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/result_codes.json")) as Dictionary)["codes"]
	# What only a server, a lease or a visit from outside can run into is in test_outside.gd,
	# what only the later customers can in test_customers_c.gd and test_only_from.gd.
	for code: String in ["NO_LEASE", "MACHINE_OFF", "PORT_CLOSED", "BLOCKED_BY_FIREWALL",
			"VLAN_MISMATCH", "BLOCKED_BETWEEN_NETWORKS",  # test_vlan.gd
			"PORT_SHUT",  # test_console_ports.gd
			"NO_POWER",  # test_night.gd
			"BLOCKED_BY_THE_COMPUTER",  # test_c2_ground.gd
			"LINK_COMES_AND_GOES", "CABLE_TOO_LONG",  # test_cable_length.gd
			"SAME_ON_BOTH_SIDES",  # test_site_rules.gd
			"LOOP",  # test_rings.gd
			"MACHINE_TOO_SMALL", "NAME_POINTS_ELSEWHERE", "WRONG_MACHINE", "OPEN_TO_STRANGERS"]:
		seen[code] = true
	for code: String in codes:
		check(seen.has(code), "a plain sentence was checked for " + code)
		check(str((codes[code] as Dictionary).get("plain", "")) != "", code + " has plain text in the data")

