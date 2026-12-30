extends "res://tests/case_firm.gd"
## After the bench jobs the friend walks the owner through getting the garage online.
## Every step is named from the real state, as in week one.


func _friend() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json")) as Dictionary


func _jocke(h: GameHost) -> void:
	var wanted: Dictionary = _friend()[Guide.pc2_plan(h.get_state())] as Dictionary
	if not Guide.pc2_matches(h.get_state(), wanted):
		pc(h, "pc2", wanted["ip"], wanted["mask"], wanted["gateway"])


## The bench as it stands when job 3 is ticked.
func _bench(h: GameHost) -> void:
	_jocke(h)
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	pc(h, "pc1", "192.168.1.10")
	ping(h, "pc1", "192.168.1.20")
	cable(h, "router/eth0", "switch/3")
	router(h, "eth0", "192.168.1.1")
	ping(h, "pc1", "192.168.1.1")
	unplug(h, "pc2/eth0")
	cable(h, "pc2/eth0", "router/eth1")
	_jocke(h)
	router(h, "eth1", "192.168.2.1")
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	equal(ping(h, "pc1", "192.168.2.20")["code"], "OK", "the bench works")


func _step(h: GameHost) -> String:
	return Guide.step(h.get_state())


func _seen(h: GameHost, key: String) -> void:
	check(bool(h.submit(NoteSeenCommand.new(key))["ok"]), "noting %s is accepted" % key)


func test_walks_through_getting_online() -> void:
	var h: GameHost = host()
	_bench(h)
	equal(_step(h), "request", "first the request")
	_seen(h, "micke_mail")
	equal(_step(h), "order_fibre", "then the fibre order")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "leaflet"}, "at the leaflet")
	h.submit(OrderFibreCommand.new("foretag"))
	equal(_step(h), "router_full", "and the router the same evening")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "pricelist"}, "from the price list")
	var order: Dictionary = h.submit(OrderItemCommand.new("r5"))
	equal(_step(h), "wait_fibre", "then waiting")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "calendar"}, "at the calendar")
	rest(h)
	equal(firm(h)["fibre"]["state"], "installed", "one time home, and both are here")
	equal(_step(h), "place_router", "then carrying it in")
	equal(Guide.targets(h.get_state()), {"kind": "carry", "order": int(order["order_id"])}, "the box of that order")
	h.submit(PlaceDeviceCommand.new(int(order["order_id"])))
	equal(_step(h), "cable_wan", "then the internet port")
	equal(Guide.targets(h.get_state()), {"kind": "cable", "from": ["fibre/lan"], "to": ["router5/wan"], "to_group": false, "pull": false}, "fibre box to INTERNET")
	cable(h, "fibre/lan", "router5/wan")
	equal(_step(h), "cable_lan", "then the switch")
	var lan_move: Dictionary = Guide.targets(h.get_state())
	equal(lan_move["from"], ["router/eth0"], "the old router's plug is the one to pull")
	equal(lan_move["to"], ["router5/lan1"], "into port 1")
	check(bool(lan_move["pull"]), "it is a pull")
	unplug(h, "router/eth0")
	equal(Guide.targets(h.get_state())["from"], ["router5/lan1"], "with the cable out, start at port 1")
	cable(h, "switch/3", "router5/lan1")
	equal(_step(h), "cable_pc2_back", "then his cable goes back")
	var back: Dictionary = Guide.targets(h.get_state())
	equal(back["from"], ["router/eth1"], "pull it out of the old router")
	check(bool(back["pull"]) and bool(back["to_group"]), "into any free switch port")
	unplug(h, "pc2/eth0")
	cable(h, "pc2/eth0", "switch/2")
	equal(Guide.pc2_plan(h.get_state()), "pc2_on_switch", "his PC goes back to the bench network")
	_jocke(h)
	equal(_step(h), "router_inside", "then the inside address")
	equal(Guide.targets(h.get_state()), {"kind": "router5", "field": "lan"}, "on the new router")
	h.submit(SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"))
	equal(_step(h), "router_internet", "then the internet side")
	internet(h, "203.0.113.58")
	equal(_step(h), "ping_gateway", "his gateway was already 192.168.1.1, so straight to the ping")
	equal(ping(h, "pc1", "203.0.113.1")["code"], "OK", "the ISP answers")
	equal(_step(h), "nat_off", "then NAT off")
	equal(Guide.targets(h.get_state()), {"kind": "router5", "field": "nat"}, "the switch on the router")
	h.submit(SetNatCommand.new("router5", false))
	equal(Guide.targets(h.get_state())["kind"], "pc", "then the ping from the PC")
	equal(ping(h, "pc1", "203.0.113.1")["code"], "NO_NAT", "without it nothing comes back")
	equal(_step(h), "nat_on", "then NAT on again")
	equal(Guide.targets(h.get_state()), {"kind": "router5", "field": "nat"}, "the switch again")
	h.submit(SetNatCommand.new("router5", true))
	equal(_step(h), "nat_on", "still that step until the far ping")
	equal(ping(h, "pc1", "198.51.100.10")["code"], "OK", "the far host answers")
	_seen(h, "ping_out")
	equal(_step(h), "ping_name", "then a name")
	equal(ping(h, "pc1", "stadsnat.example")["code"], "NO_DNS_SERVER", "nobody to ask")
	equal(_step(h), "set_dns", "then the name server")
	equal(Guide.targets(h.get_state()), {"kind": "pc", "device": "pc1", "window": "settings", "field": "dns"}, "the DNS field")
	pc_dns(h, "pc1", "192.168.1.10", "192.168.1.1", "198.51.100.53")
	equal(_step(h), "ping_name_again", "then the name again")
	equal(ping(h, "pc1", "stadsnat.example")["code"], "OK", "the name answers")
	equal(_step(h), "online_done", "online")
	equal(Guide.reply_day(h.get_state()), -1, "Micke has no answer yet")
	_seen(h, Guide.REPLY_KEY + str(int(firm(h)["day"])))
	equal(_step(h), "read_ad", "and the next job is the advert")
	equal(Guide.reply_day(h.get_state()), int(firm(h)["day"]), "on the day it was sent")
	equal(firm(h)["online"], [true, true, true, true], "all four jobs ticked")


func _says(h: GameHost, key: String = "say") -> String:
	return FriendLines.new(h.get_state(), _friend(), _data("isp"), _data("letters")).step(_step(h), key)


## No evening is only an order: the router is ordered with the fibre and waits for it inside the door.
func test_both_are_ordered_the_same_evening() -> void:
	var h: GameHost = host()
	_bench(h)
	_seen(h, "micke_mail")
	does(h, OrderFibreCommand.new("foretag"))
	check(_says(h).contains("can't share it between several machines") and _says(h).contains("Monday 11 February"), "why, and by when: " + _says(h))
	does(h, OrderItemCommand.new("r5"))
	equal(firm(h)["rest"], {"day": 14, "text": "Monday 11 February", "idle": true, "known": true, "waits": false, "why": "fibre installation", "passes": true, "over": false, "hooks": [], "soon": 1, "soon_text": "Tuesday 29 January"}, "the calendar leads to the installer")
	check(_says(h).contains("the router tomorrow") and _says(h).contains("Monday 11 February"), "both dates: " + _says(h))
	var reply: Dictionary = rest(h)
	equal(types(reply), ["arrived", "fibre_installed"], "the box came first and was left there")
	equal(reply["days"], 14, "without an evening of its own")
	check(_says(h).contains("The grey box on the wall"), "he says what the installer left: " + _says(h))


func test_the_router_is_ordered_late_or_wrong_or_sent_back() -> void:
	var h: GameHost = host()
	_bench(h)
	_seen(h, "micke_mail")
	# Bought before the fibre: nothing more is asked for.
	does(h, OrderItemCommand.new("r5g"))
	equal(_step(h), "order_fibre", "the fibre is still missing")
	does(h, OrderFibreCommand.new("villa"))
	equal(_step(h), "wait_fibre", "and now both are ordered")
	end_day(h)
	equal(_step(h), "wait_fibre", "the box can stay where it is")
	check(_says(h).contains("The router is here"), "he has seen it: " + _says(h))
	does(h, ReturnItemCommand.new(int((firm(h)["orders"] as Array)[0]["id"])))
	equal(_step(h), "router_full", "sent back, so another one is needed")
	does(h, OrderItemCommand.new("s8"))
	equal(_step(h), "bought_switch", "a switch is not a router, whether the fibre is in or not")
	days_until(h, 14)
	equal(_step(h), "bought_switch", "still not")
	does(h, ReturnItemCommand.new(int((firm(h)["orders"] as Array)[1]["id"])))
	check(_step(h) == "router_full" and _says(h).contains("The installer's been"), "nothing was ordered: " + _says(h))
	does(h, OrderItemCommand.new("r5"))
	equal(_step(h), "wait_router", "then he waits for it")
	rest(h)
	equal(_step(h), "place_router", "and here it is")
	check(_says(h).contains("Your parcel's here"), "he has told about the installer already: " + _says(h))


func test_the_detours() -> void:
	var h: GameHost = host()
	_bench(h)
	_seen(h, "micke_mail")
	fibre(h, "villa")
	# A port freed on the old router, and the fibre put there.
	unplug(h, "pc2/eth0")
	cable(h, "fibre/lan", "router/eth1")
	equal(_step(h), "fibre_in_old_router", "the fibre in the old router")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "pricelist"}, "points at the price list")
	unplug(h, "fibre/lan")
	cable(h, "fibre/lan", "switch/9")
	equal(_step(h), "fibre_in_switch", "the fibre in the big switch")
	unplug(h, "fibre/lan")
	var switch_order: int = buy(h, "s8")
	equal(_step(h), "bought_switch", "a switch is not a router")
	check(bool(h.submit(ReturnItemCommand.new(switch_order))["ok"]), "it goes back")
	equal(_step(h), "router_full", "and the step is the old one again")
	buy(h, "r5")
	cable(h, "fibre/lan", "router5/wan")
	cable(h, "router5/lan1", "switch/10")
	cable(h, "pc2/eth0", "switch/2")
	_jocke(h)
	h.submit(SetInternetCommand.new("router5", "auto"))
	equal(_step(h), "old_router_left", "the old router still has the address the new one is about to get")
	equal(Guide.targets(h.get_state())["from"], ["router/eth0"], "so its plug is pulled")
	unplug(h, "router/eth0")
	equal(_step(h), "router_still_factory", "internet side set while the inside is still 192.168.0.1")


func _note(h: GameHost, step: String) -> String:
	return "\n".join(FriendLines.new(h.get_state(), _friend(), _data("isp"), _data("letters")).note(step))


func _data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


func test_the_note_while_getting_online() -> void:
	var h: GameHost = host()
	_bench(h)
	_seen(h, "micke_mail")
	equal(_note(h, "order_fibre"), "", "nothing to type")
	online(h, "foretag", "fixed", "")
	check(_note(h, "router_internet").contains("203.0.113.58") and _note(h, "router_internet").contains("203.0.113.1"), "the letter's numbers")
	equal(_note(h, "ping_name"), "ping stadsnat.example", "and they are gone when they are typed in")
	var auto: GameHost = host()
	_bench(auto)
	online(auto, "villa", "auto", "")
	equal(_note(auto, "router_internet"), "", "no numbers on a plan without them")


## The state as it is when the bench and the fibre are long done.
func _past_week_one(h: GameHost) -> Dictionary:
	var state: Dictionary = h.get_state().duplicate(true)
	state["jobs"] = [true, true, true]
	state["firm"]["online"] = [true, true, true, true]
	state["firm"]["seen"][Guide.REPLY_KEY + "1"] = true
	return state


func _later_step(h: GameHost) -> String:
	return Guide.step(_past_week_one(h))


func test_the_way_in_is_one_step() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	does(h, SetFirmNameCommand.new("Garaget"))
	equal(_later_step(h), "open_door", "nothing leads in")
	equal(Guide.targets(_past_week_one(h)), {"kind": "router5", "field": "rules"}, "at the list")
	allow(h, 22)
	equal(_later_step(h), "open_door", "the web page is still missing")
	allow(h, 80)
	equal(_later_step(h), "ask_micke", "both")
	var block: int = int(does(h, AddRuleCommand.new("router5", {"action": "block", "port": 80}))["rule_id"])
	equal(_later_step(h), "ask_micke", "a block below changes nothing")
	does(h, MoveRuleCommand.new("router5", block, -1))
	equal(_later_step(h), "open_door", "above it does")


## While a customer is set up the note says the next thing to type: the machine, the rule, the name.
func test_the_note_follows_the_work() -> void:
	var h: GameHost = at("micke")
	equal(_note(h, "first_done"), "", "nothing to type once Micke has paid")
	until_asked(h, "gittan")
	second_address(h)
	var note: String = _note(h, "gittan_work")
	check(note.contains("128 MB, 10 GB") and note.contains("gateway  192.168.1.1") and not note.contains(SECOND), "the machine first: " + note)
	var free: String = note.get_slice("\n", note.get_slice_count("\n") - 2)
	for raw: Variant in device(h, "server")["machines"] as Array:
		check(free != str((raw as Dictionary)["ip"]), "the address on the note is nobody's: " + free)
	equal(_note(h, "gittan_invoice"), "", "and nothing for the invoice")
	equal(_note(at("closed"), "keep_on"), "", "nor when all is done")
	# With the servers in their own network, a new machine belongs there.
	var apart: GameHost = at("apart")
	until_asked(apart, "tomas")
	var gateway: String = str(device(apart, "server")["gateway"])
	check(gateway != "" and _note(apart, "tomas_work").contains("gateway  " + gateway), "the servers' own network: " + _note(apart, "tomas_work"))


func test_what_jocke_sees_from_his_chair() -> void:
	var h: GameHost = at("micke")
	until_asked(h, "gittan")
	second_address(h)
	equal(Guide.hint(h.get_state(), "gittan"), "machine", "no machine")
	var id: String = machine_for(h, "gittan")
	equal(Guide.hint(h.get_state(), "gittan"), "door", "no rule for her")
	allow(h, 80, HOME["gittan"])
	equal(Guide.hint(h.get_state(), "gittan"), "door", "a rule below Micke's is never reached")
	allow(h, 80, HOME["gittan"], {"outside": 2})
	equal(Guide.hint(h.get_state(), "gittan"), "name", "right, and nobody has told her which address")
	answer(h, "gittan")
	does(h, PointNameCommand.new("gittan", FIRST))
	equal(Guide.hint(h.get_state(), "gittan"), "name", "the wrong one of our two")
	does(h, PointNameCommand.new("gittan", SECOND))
	equal(Guide.hint(h.get_state(), "gittan"), "ask", "all right")
	does(h, SetMachinePowerCommand.new(id, false))
	equal(Guide.hint(h.get_state(), "gittan"), "off", "stopped")
	var private: GameHost = at("tomas")
	var his: int = int(rule_for(private, "tomas", 22)["id"])
	equal(Guide.hint(private.get_state(), "tomas"), "ask", "only he gets in")
	does(private, ChangeRuleCommand.new("router5", his, rule(22, HOME["tomas"], {"outside": 2})))
	equal(Guide.hint(private.get_state(), "tomas"), "door", "a rule for anyone will not do")
	var leaflet: GameHost = at("tomas")
	until_asked(leaflet, "ingegerd")
	parts_in(leaflet)
	machine_for(leaflet, "ingegerd")
	var line: int = allow(leaflet, 8080, HOME["ingegerd"])
	equal(Guide.hint(leaflet.get_state(), "ingegerd"), "door", "8080 all the way to the machine")
	does(leaflet, ChangeRuleCommand.new("router5", line, rule(8080, HOME["ingegerd"], {"to_port": 80})))
	equal(Guide.hint(leaflet.get_state(), "ingegerd"), "name", "her name leads somewhere else")


func test_every_hint_has_a_line() -> void:
	var hints: Dictionary = _friend()["hints"]
	for hint: String in FriendLines.PARTS:
		check(str(hints.get(hint, "")) != "", "a line for " + hint)
	for key: String in hints:
		check(FriendLines.PARTS.has(key) or FriendLines.PARTS.has(key.trim_prefix(key.get_slice("_", 0) + "_")), "no line that is never said: " + key)


## Whatever is bought and in whatever order, the evenings lead to the new router and never name a
## mail before there is a Mail on the PC.
func test_every_order_of_buying_leads_on() -> void:
	for first: String in ["fibre", "r5", "r5g", "s8"]:
		for second: String in ["fibre", "r5", "s8", ""]:
			for wait_between: bool in [false, true]:
				if first != second and not (first == "r5g" and second == "r5"):
					_buys(first, second, wait_between)


func _buys(first: String, second: String, wait_between: bool) -> void:
	var label: String = "%s, %s%s" % [first, second, ", next evening" if wait_between else ""]
	var h: GameHost = host()
	_bench(h)
	_seen(h, "micke_mail")
	_order(h, first)
	if wait_between:
		end_day(h)
	if second != "":
		_order(h, second)
	for i: int in 12:
		var step: String = _step(h)
		equal(FirmMail.inbox(h.get_state(), _data("papers"), _data("letters"), {}, "").size(), 0, "%s: no mail to read at %s" % [label, step])
		match step:
			"order_fibre":
				_order(h, "fibre")
			"router_full", "bought_switch":
				_order(h, "r5")
			"wait_fibre", "wait_router":
				rest(h)
			"place_router":
				return
			_:
				check(false, "%s: led to %s" % [label, step])
				return
	check(false, label + ": in a circle at " + _step(h))


func _order(h: GameHost, what: String) -> void:
	does(h, OrderFibreCommand.new("foretag") if what == "fibre" else OrderItemCommand.new(what))


func _up_to_the_ping(h: GameHost) -> void:
	_bench(h)
	_seen(h, "micke_mail")
	fibre(h)
	buy(h)
	cable(h, "fibre/lan", "router5/wan")
	unplug(h, "router/eth0")
	cable(h, "switch/3", "router5/lan1")
	unplug(h, "pc2/eth0")
	cable(h, "pc2/eth0", "switch/2")
	_jocke(h)


## NAT off before anything was sent: he does not speak of a ping that never was, and one walk to
## the router is enough.
func test_nat_off_before_the_first_ping() -> void:
	var h: GameHost = host()
	_up_to_the_ping(h)
	h.submit(SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"))
	internet(h, "203.0.113.58")
	h.submit(SetNatCommand.new("router5", false))
	equal(_step(h), "nat_off", "see what happens without it")
	check(_says(h).contains("You've switched NAT off") and not _says(h).contains("It answered"), _says(h))
	equal(ping(h, "pc1", "203.0.113.1")["code"], "NO_NAT", "it fails")
	equal(_step(h), "nat_on", "and on again at once")
	h.submit(SetNatCommand.new("router5", true))
	ping(h, "pc1", "198.51.100.10")
	_seen(h, "ping_out")
	equal(_step(h), "ping_name", "seen with and without, so on to the name")


## Far ping first, then NAT off: only the switch is left to do.
func test_what_was_pinged_already_counts() -> void:
	var h: GameHost = host()
	_up_to_the_ping(h)
	h.submit(SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"))
	internet(h, "203.0.113.58")
	ping(h, "pc1", "198.51.100.10")
	_seen(h, "ping_out")
	equal(_step(h), "nat_off", "out, so now without")
	h.submit(SetNatCommand.new("router5", false))
	ping(h, "pc1", "203.0.113.1")
	check(_says(h).contains("You've already pinged the internet"), _says(h))
	h.submit(SetNatCommand.new("router5", true))
	equal(_step(h), "ping_name", "nothing is done twice")


func test_the_router_has_the_pcs_address() -> void:
	var h: GameHost = host()
	_up_to_the_ping(h)
	h.submit(SetRouterLanCommand.new("router5", "192.168.1.10", "255.255.255.0"))
	check(_says(h).contains("both 192.168.1.10") and _says(h, "task").contains("same address"), _says(h))


func test_the_fibre_in_the_wrong_socket() -> void:
	var h: GameHost = host()
	_bench(h)
	_seen(h, "micke_mail")
	fibre(h)
	buy(h)
	cable(h, "fibre/lan", "router5/lan2")
	equal(_step(h), "cable_wan", "it belongs in INTERNET")
	check(_says(h).contains("is in LAN 2") and _says(h, "where").contains("LAN 2"), _says(h))
	unplug(h, "fibre/lan")
	check(not _says(h).contains("LAN 2"), "out again: " + _says(h))
