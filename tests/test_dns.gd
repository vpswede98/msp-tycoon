extends "res://tests/case.gd"
## Names: the question to the DNS server, and the ping that follows it.


func test_no_dns_server() -> void:
	var h: GameHost = host()
	online(h, "foretag", "fixed", "")
	var r: Dictionary = ping(h, "pc1", "stadsnat.example")
	equal(r["code"], "NO_DNS_SERVER", "nobody to ask")
	equal([r["name"], r["resolved"], r["target"]], ["stadsnat.example", "", "stadsnat.example"], "the name, and no address")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1"]), "nothing left the PC")
	equal((r["forward"] as Array)[0]["ok"], false, "and that hop failed")
	equal([r["fail_device"], r["fail_port"]], ["pc1", ""], "the PC is where it stopped")
	equal(r["times_ms"], [], "no reply times")
	check(str(r["check"]).contains("DNS server"), "the check says which field: " + str(r["check"]))
	texts_filled(r, "NO_DNS_SERVER")
	equal(firm(h)["seen"], {"no_dns": true}, "the game remembers that it was seen")
	equal(firm(h)["online"][3], false, "nothing ticked")
	equal(ping(h, "pc2", "stadsnat.example")["code"], "NO_DNS_SERVER", "the same from PC-2")


func test_no_dns_seen_only_from_pc1() -> void:
	var h: GameHost = host()
	online(h, "foretag", "fixed", "")
	ping(h, "pc2", "stadsnat.example")
	equal(firm(h)["seen"], {}, "only the player's own ping is remembered")


func test_ping_a_name() -> void:
	var h: GameHost = host()
	online(h)
	equal(device(h, "pc1")["dns"], "198.51.100.53", "the DNS server is in the state")
	var r: Dictionary = ping(h, "pc1", "stadsnat.example")
	equal(r["code"], "OK", "the name answers")
	equal([r["name"], r["resolved"], r["target"]], ["stadsnat.example", "198.51.100.10", "198.51.100.10"], "name and address")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router5", "fibre", "isp", "net:stadsnat"]), "the path is the ping's, to the address")
	equal((r["forward"] as Array).back()["key"], "arrive_ping", "and it is a ping that arrives")
	equal((r["times_ms"] as Array).size(), 4, "four replies")
	equal(r["internet"], true, "through the fibre")
	check(str(r["title"]).contains("198.51.100.10"), "the title has the address that answered")
	texts_filled(r, "OK by name")
	equal(firm(h)["online"], [true, true, true, true], "all four jobs")


func test_names_are_not_case_sensitive() -> void:
	var h: GameHost = host()
	online(h)
	equal(ping(h, "pc1", "Stadsnat.Example")["resolved"], "198.51.100.10", "capitals make no difference")
	equal(ping(h, "pc1", "www.stadsnat.example")["code"], "OK", "another name for the same host")


func test_name_not_found() -> void:
	var h: GameHost = host()
	online(h)
	var r: Dictionary = ping(h, "pc1", "stadsnatt.example")
	equal(r["code"], "NAME_NOT_FOUND", "a misspelt name")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router5", "fibre", "isp", "net:dns"]), "the question reached the name server")
	equal((r["forward"] as Array).back()["ok"], false, "which is where it stopped")
	check(str((r["forward"] as Array).back()["what"]).contains("stadsnatt.example"), "the hop names the name")
	equal(devices_in(r["back"]), PackedStringArray(["net:dns", "isp", "fibre", "router5", "switch", "pc1"]), "its answer came back")
	equal(r["fail_device"], "net:dns", "the name server said no")
	equal([r["resolved"], r["times_ms"]], ["", []], "no address, no ping")
	texts_filled(r, "NAME_NOT_FOUND")
	equal(firm(h)["online"][3], false, "nothing ticked")


func test_dns_no_answer_when_the_question_cannot_leave() -> void:
	var h: GameHost = host()
	online(h)
	unplug(h, "router5/wan")
	var r: Dictionary = ping(h, "pc1", "stadsnat.example")
	equal(r["code"], "DNS_NO_ANSWER", "the question never got out")
	equal(r["cause"], "NO_LINK", "because of the missing cable")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router5"]), "the trace of the question")
	equal([r["fail_device"], r["fail_port"]], ["router5", "router5/wan"], "where it stopped")
	check(str(r["text"]).contains("INTERNET"), "the text carries the reason: " + str(r["text"]))
	check(str(r["title"]).contains("198.51.100.53"), "the title names the server")
	texts_filled(r, "DNS_NO_ANSWER forward")


func test_dns_no_answer_when_the_answer_cannot_come_back() -> void:
	var h: GameHost = host()
	online(h)
	h.submit(SetNatCommand.new("router5", false))
	var r: Dictionary = ping(h, "pc1", "stadsnat.example")
	equal(r["code"], "DNS_NO_ANSWER", "the answer never came")
	equal(r["cause"], "NO_NAT", "because the question went out with a private address")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router5", "fibre", "isp", "net:dns"]), "the question arrived")
	equal((r["forward"] as Array).back()["key"], "arrive_question", "as a question")
	equal(devices_in(r["back"]), PackedStringArray(["net:dns", "isp"]), "the answer stopped at the ISP")
	check(str(r["text"]).contains("private address"), "the text carries the reason: " + str(r["text"]))
	texts_filled(r, "DNS_NO_ANSWER back")
	equal(firm(h)["seen"], {}, "this is not the NO_NAT the player is asked to see")


func test_dns_no_answer_from_a_wrong_server_address() -> void:
	var h: GameHost = host()
	online(h, "foretag", "fixed", "198.51.100.35")
	var r: Dictionary = ping(h, "pc1", "stadsnat.example")
	equal(r["code"], "DNS_NO_ANSWER", "nothing has that address")
	equal(r["cause"], "HOST_UNREACHABLE", "cause")
	equal(r["fail_device"], "isp", "it stopped out on the internet")
	texts_filled(r, "DNS_NO_ANSWER wrong number")

	pc_dns(h, "pc1", "192.168.1.10", "192.168.1.1", "192.168.1.20")
	r = ping(h, "pc1", "stadsnat.example")
	equal(r["code"], "DNS_NO_ANSWER", "PC-2 is not a name server")
	equal(r["cause"], "NOT_A_NAME_SERVER", "cause")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "pc2"]), "the question reached PC-2")
	equal((r["forward"] as Array).back()["ok"], false, "which did not answer it")
	equal(r["back"], [], "so nothing came back")
	equal(r["fail_device"], "pc2", "where it stopped")
	check(str(r["text"]).contains("PC-2"), "the text names it: " + str(r["text"]))
	texts_filled(r, "DNS_NO_ANSWER not a name server")

	pc_dns(h, "pc1", "192.168.1.10", "192.168.1.1", "192.168.1.10")
	r = ping(h, "pc1", "stadsnat.example")
	equal([r["code"], r["cause"]], ["DNS_NO_ANSWER", "NOT_A_NAME_SERVER"], "nor is the PC itself")
	texts_filled(r, "DNS_NO_ANSWER own address")


## PC-1 asks the router, and the router has this name server typed in.
func _router_asks(h: GameHost, names: String = "198.51.100.53") -> void:
	online(h, "foretag", "fixed", "192.168.1.1")
	h._sim.dev("router5").dns = Ip.parse(names)


func test_a_router_asks_its_own_name_server() -> void:
	var h: GameHost = host()
	online(h, "foretag", "auto", "192.168.1.1")
	var r: Dictionary = h.submit(LookupCommand.new("pc1", "stadsnat.example"))["lookup"]
	equal([r["code"], r["resolved"], r["cause"]], ["OK", "198.51.100.10", ""], "the router passed the answer on")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router5", "router5", "router5", "fibre", "isp", "net:dns"]), "both questions")
	equal(hop_keys(r["forward"]), PackedStringArray(["send_direct", "switch", "arrive_question", "router_asks", "forward_default", "fibre_out", "isp_forward", "name_known"]), "the router's is a step of its own")
	var step: String = str((r["forward"] as Array)[3]["what"])
	check(step.contains("198.51.100.53") and step.contains("stadsnat.example"), "it says who is asked, and about what: " + step)
	equal(devices_in(r["back"]), PackedStringArray(["net:dns", "isp", "fibre", "router5", "router5", "switch", "pc1"]), "both answers")
	equal(r["cables_forward"], [cable_in(h, "pc1/eth0"), cable_in(h, "router5/lan1"), cable_in(h, "fibre/lan")], "the cables there")
	equal(r["cables_back"], [cable_in(h, "fibre/lan"), cable_in(h, "router5/lan1"), cable_in(h, "pc1/eth0")], "and back")
	equal(r["internet"], true, "the router's question left the garage")
	check(str(r["plain"]).contains("192.168.1.1 answered"), "to the PC it is the router that answered: " + str(r["plain"]))
	texts_filled(r, "a lookup through the router")
	equal(ping(h, "pc1", "stadsnat.example")["code"], "OK", "a ping by name")
	equal(connects(h, "pc1", "stadsnat.example", 80)["code"], "OK", "and a connection")
	var missing: Dictionary = ping(h, "pc1", "nobody.example")
	equal([missing["code"], missing["fail_device"]], ["NAME_NOT_FOUND", "net:dns"], "no such name")
	equal(devices_in(missing["back"]), PackedStringArray(["net:dns", "isp", "fibre", "router5", "router5", "switch", "pc1"]), "and the PC is told")
	texts_filled(missing, "an unknown name through the router")


func test_a_router_that_cannot_reach_its_name_server() -> void:
	var h: GameHost = host()
	_router_asks(h)
	equal(ping(h, "pc1", "stadsnat.example")["code"], "OK", "it works to begin with")
	unplug(h, "router5/wan")
	var r: Dictionary = ping(h, "pc1", "stadsnat.example")
	equal([r["code"], r["cause"]], ["DNS_NO_ANSWER", "NO_LINK"], "the router's question never got out")
	equal([r["fail_device"], r["fail_port"]], ["router5", "router5/wan"], "where it stopped")
	equal(hop_keys(r["forward"]), PackedStringArray(["send_direct", "switch", "arrive_question", "router_asks", "NO_LINK"]), "the trace stops there")
	equal([r["back"], r["cables_back"]], [[], []], "and the PC gets no answer")
	check(str(r["text"]).contains("INTERNET"), "the text carries the reason: " + str(r["text"]))
	check(str(r["plain"]).contains("Tallnet R5") and str(r["plain"]).contains("198.51.100.53"), "who asked whom: " + str(r["plain"]))
	texts_filled(r, "the router cannot ask")


func test_a_router_that_gets_no_answer_back() -> void:
	var h: GameHost = host()
	_router_asks(h)
	internet(h, "203.0.113.59")
	var r: Dictionary = ping(h, "pc1", "stadsnat.example")
	equal([r["code"], r["cause"], r["fail_device"]], ["DNS_NO_ANSWER", "NO_RETURN_ROUTE", "isp"], "the ISP sends nothing to that address")
	equal((r["forward"] as Array).back()["device"], "net:dns", "the router's question arrived")
	equal(devices_in(r["back"]), PackedStringArray(["net:dns", "isp"]), "its answer stopped at the ISP")
	check(str(r["text"]).contains("203.0.113.59"), "the text carries the reason: " + str(r["text"]))
	texts_filled(r, "no answer to the router")


func test_a_router_without_a_name_server_to_ask() -> void:
	var h: GameHost = host()
	online(h, "foretag", "fixed", "192.168.1.1")
	var r: Dictionary = ping(h, "pc1", "stadsnat.example")
	equal([r["code"], r["cause"], r["fail_device"]], ["DNS_NO_ANSWER", "NOT_A_NAME_SERVER", "router5"], "it knows of none")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router5"]), "so it asks nobody")
	equal(r["back"], [], "and says nothing")
	texts_filled(r, "a router without a name server")
	# One that is told to ask a PC gets no further than there.
	h._sim.dev("router5").dns = Ip.parse("192.168.1.20")
	r = ping(h, "pc1", "stadsnat.example")
	equal([r["code"], r["cause"], r["fail_device"]], ["DNS_NO_ANSWER", "NOT_A_NAME_SERVER", "pc2"], "PC-2 is not a name server")
	check(str(r["text"]).contains("192.168.1.20"), "the text has PC-2's address: " + str(r["text"]))
	equal(r["back"], [], "no answer")
	texts_filled(r, "a router that asks a PC")


func test_a_router_that_is_to_ask_itself() -> void:
	var h: GameHost = host()
	_router_asks(h, "192.168.1.1")
	var own: Dictionary = ping(h, "pc1", "stadsnat.example")
	equal([own["code"], own["cause"], own["fail_device"]], ["DNS_NO_ANSWER", "NAME_SERVERS_IN_A_CIRCLE", "router5"], "a router that is to ask itself")
	equal([(own["forward"] as Array).back()["key"], (own["forward"] as Array).back()["ok"]], ["name_servers_in_a_circle", false], "the trace stops there")
	texts_filled(own, "a router that asks itself")


## Two routers at the clinic, one behind the other. K-REC is inside the inner one, and K-TREAT between the two.
func _one_behind_the_other() -> GameHost:
	var h: GameHost = host()
	h._sim.put_in_place("clinic")
	h._sim.place = "clinic"
	unplug(h, "k_air/lan1")
	unplug(h, "k_air/wan")
	unplug(h, "k_rec/eth0")
	does(h, ConnectCableCommand.new("k_desk/5", "k_air/wan"))
	does(h, ConnectCableCommand.new("k_rec/eth0", "k_air/lan1"))
	does(h, SetInternetCommand.new("k_air", "fixed", "192.168.1.200", "255.255.255.0", "192.168.1.1"))
	h._sim.dev("k_air").dns = Ip.parse("192.168.1.1")
	check(bool(pc_dns(h, "k_rec", "192.168.0.60", "192.168.0.1", "192.168.0.1")["ok"]), "the PC inside asks the inner one")
	return h


func test_a_router_asks_the_router_outside_it() -> void:
	var h: GameHost = _one_behind_the_other()
	var r: Dictionary = h._sim.lookup("k_rec", "stadsnat.example")
	equal(r["code"], "OK", "the inner one asks the outer one, which asks the name server")
	equal(hop_keys(r["forward"]).count("router_asks"), 2, "each is a step")
	check(bool(pc_dns(h, "k_rec", "192.168.0.60", "192.168.0.1", "192.168.1.200")["ok"]), "the inner one's other address")
	equal(ping(h, "k_rec", "stadsnat.example")["code"], "OK", "from the inside that works as well")


## A router answers questions about names for those inside it, and for nobody on its INTERNET port.
func test_a_router_answers_no_names_from_outside() -> void:
	var h: GameHost = _one_behind_the_other()
	check(bool(pc_dns(h, "k_treat", "192.168.1.60", "192.168.1.1", "192.168.1.200")["ok"]), "a PC outside the inner one asks it")
	var r: Dictionary = ping(h, "k_treat", "stadsnat.example")
	equal([r["code"], r["cause"], r["fail_device"]], ["DNS_NO_ANSWER", "NAMES_ONLY_INSIDE", "k_air"], "it is not for those outside")
	equal(hop_keys(r["forward"]).count("router_asks"), 0, "so it asks nobody")
	equal([(r["forward"] as Array).back()["key"], (r["forward"] as Array).back()["ok"]], ["names_only_inside", false], "the trace stops there")
	equal([r["back"], r["cables_back"]], [[], []], "and nobody answers")
	check(str(r["text"]).contains("INTERNET"), "the text says which side it came from: " + str(r["text"]))
	texts_filled(r, "a question from outside")
	equal(ping(h, "k_treat", "192.168.1.200")["code"], "OK", "a ping to the same address is still answered")

	# The same when it is the outer router that asks the inner one.
	h._sim.dev("k_router").dns = Ip.parse("192.168.1.200")
	r = ping(h, "k_rec", "stadsnat.example")
	equal([r["code"], r["cause"], r["fail_device"]], ["DNS_NO_ANSWER", "NAMES_ONLY_INSIDE", "k_air"], "the question comes back from outside")
	equal(hop_keys(r["forward"]).count("router_asks"), 2, "each has asked once")
	equal(r["back"], [], "and nobody answers")
	texts_filled(r, "a router that asks the one inside it")


func test_dns_field_is_checked() -> void:
	var h: GameHost = host()
	refused(pc_dns(h, "pc1", "192.168.1.10", "", "dns.example"), "BAD_DNS", "a name as DNS server", "dns")
	refused(pc_dns(h, "pc1", "192.168.1.10", "", "198.51.100"), "BAD_DNS", "half an address", "dns")
	refused(pc_dns(h, "pc1", "192.168.1.10", "", "0.0.0.0"), "BAD_DNS", "all zeros", "dns")
	refused(pc_dns(h, "pc1", "", "", "198.51.100.53", ""), "BAD_ADDRESS", "a DNS server without an address", "ip")
	equal(device(h, "pc1")["ports"]["eth0"]["ip"], "", "nothing refused was kept")
	check(bool(pc_dns(h, "pc1", "192.168.1.10", "", "198.51.100.53")["ok"]), "a DNS server without a gateway is accepted")
	equal(device(h, "pc1")["dns"], "198.51.100.53", "kept")
	check(bool(pc(h, "pc1", "192.168.1.10")["ok"]), "leaving it out is accepted")
	equal(device(h, "pc1")["dns"], "", "and clears it")
	equal(device(h, "pc2")["dns"], "", "PC-2 starts without one")


func test_ping_targets() -> void:
	var h: GameHost = host()
	for bad: String in ["192.168.1.300", "192.168.1", "1.2.3.4.5", "stadsnat", "a..example", ".example", "-a.example", "a-.example",
			"stads nat.example", "stadsnat.example/", "stadsnät.example", ""]:
		refused(h.submit(PingCommand.new("pc1", bad)), "BAD_ADDRESS", "ping '%s'" % bad, "target")
	pc(h, "pc1", "192.168.1.10")
	for good: String in ["stadsnat.example", "a.b", "my-host.example", "host1.example", "4chan.example"]:
		check(bool(h.submit(PingCommand.new("pc1", good))["ok"]), "ping '%s' is accepted" % good)


func test_lookup() -> void:
	var h: GameHost = host()
	online(h)
	var seen: Array[String] = []
	h.lookup_done.connect(func(result: Dictionary) -> void: seen.append(str(result["code"])))
	var reply: Dictionary = h.submit(LookupCommand.new("pc1", "stadsnat.example"))
	check(bool(reply["ok"]), "the lookup is accepted")
	check(not reply.has("ping"), "it is not a ping")
	var r: Dictionary = reply["lookup"] as Dictionary
	equal(r["code"], "OK", "the name server answered")
	equal([r["name"], r["resolved"], r["target"]], ["stadsnat.example", "198.51.100.10", "stadsnat.example"], "name and address")
	equal(devices_in(r["forward"]), PackedStringArray(["pc1", "switch", "router5", "fibre", "isp", "net:dns"]), "the question's path")
	equal(devices_in(r["back"]), PackedStringArray(["net:dns", "isp", "fibre", "router5", "switch", "pc1"]), "the answer's path")
	equal((r["forward"] as Array).back()["key"], "name_known", "the name server's hop says what it answered")
	check(str((r["forward"] as Array).back()["what"]).contains("198.51.100.10"), "with the address")
	equal(hop_of(r["forward"], "net:dns")["name"], "Stadsnät's name server", "the name server has a readable name")
	equal(r["times_ms"], [], "a lookup has no reply times")
	equal(r["title"], "stadsnat.example is 198.51.100.10", "the title is the answer")
	texts_filled(r, "lookup")
	equal(r.keys(), ping(h, "pc1", "203.0.113.1").keys(), "the same shape as a ping result")
	equal(seen, ["OK"] as Array[String], "the host tells whoever listens")
	equal(firm(h)["online"][3], false, "looking a name up is not pinging it")


func test_lookup_failures() -> void:
	var h: GameHost = host()
	online(h, "foretag", "fixed", "")
	var none: Dictionary = h.submit(LookupCommand.new("pc1", "stadsnat.example"))["lookup"]
	equal(none["code"], "NO_DNS_SERVER", "no server set")
	equal(firm(h)["seen"], {}, "a lookup is not the ping the player is asked to try")
	pc_dns(h, "pc1", "192.168.1.10", "192.168.1.1", "198.51.100.53")
	var missing: Dictionary = h.submit(LookupCommand.new("pc1", "nobody.example"))["lookup"]
	equal(missing["code"], "NAME_NOT_FOUND", "an unknown name")
	texts_filled(missing, "lookup NAME_NOT_FOUND")
	h.submit(SetNatCommand.new("router5", false))
	var silent: Dictionary = h.submit(LookupCommand.new("pc1", "stadsnat.example"))["lookup"]
	equal([silent["code"], silent["cause"]], ["DNS_NO_ANSWER", "NO_NAT"], "no answer")
	texts_filled(silent, "lookup DNS_NO_ANSWER")


func test_lookup_refusals() -> void:
	var h: GameHost = host()
	refused(h.submit(LookupCommand.new("router", "stadsnat.example")), "NOT_A_PC", "a lookup from the router")
	refused(h.submit(LookupCommand.new("pc7", "stadsnat.example")), "UNKNOWN_DEVICE", "a lookup from nowhere")
	refused(h.submit(LookupCommand.new("pc1", "198.51.100.10")), "BAD_NAME", "an address is not a name", "name")
	refused(h.submit(LookupCommand.new("pc1", "stadsnat")), "BAD_NAME", "a name without a dot", "name")
	refused(h.submit(LookupCommand.new("pc1", "")), "BAD_NAME", "nothing", "name")


func test_a_lookup_does_not_disturb_the_ping_times() -> void:
	var plain: GameHost = host(5)
	online(plain)
	var with_lookup: GameHost = host(5)
	online(with_lookup)
	with_lookup.submit(LookupCommand.new("pc1", "stadsnat.example"))
	with_lookup.submit(LookupCommand.new("pc1", "nobody.example"))
	equal(ping(with_lookup, "pc1", "198.51.100.10")["times_ms"], ping(plain, "pc1", "198.51.100.10")["times_ms"], "the same times with and without lookups before")
