extends "res://tests/case_office.gd"
## The new office: the rent, the line, the desk, the computer that gets out, the way in to the server's page
## from there, the words on the window and the page of the month.


func allow_from_the_garage(h: GameHost) -> void:
	does(h, GoCommand.new("garage"))
	allow(h, 443, str(device(h, "server")["ports"]["eth0"]["ip"]), {"from": "any"})
	does(h, GoCommand.new("office"))


func _way_in(h: GameHost, from: String) -> void:
	does(h, GoCommand.new("garage"))
	allow(h, 443, str(device(h, "server")["ports"]["eth0"]["ip"]), {"from": from})
	does(h, GoCommand.new("office"))


func test_what_is_not_there_yet() -> void:
	var h: GameHost = offered()
	refused(h.submit(RentCommand.new()), "NOT_THERE", "from the garage")
	refused(h.submit(OrderFibreCommand.new("foretag", "office")), "NOT_OURS", "a line to a room that is hers", "site")
	does(h, GoCommand.new("office"))
	equal(Guide.step(h.get_state()), "rent", "there")
	refused(h.submit(SetDeskCommand.new("window")), "NOBODY", "no desk yet")
	refused(h.submit(SetSignCommand.new("Hello")), "NOT_THERE", "no paper yet")
	does(h, TalkCommand.new("gittan"))
	does(h, TalkCommand.new("gittan", "count"))
	equal(Guide.step(h.get_state()), "home_office", "she keeps it")
	does(h, GoCommand.new("garage"))
	equal(GuideSites._in_garage(h.get_state()), "rent_later", "and nobody nags")
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	refused(h.submit(RentCommand.new()), "ALREADY_SO", "once")
	reloaded(h)


func test_the_desk() -> void:
	var h: GameHost = offered("bas")
	refused(h.submit(SetDeskCommand.new("sink")), "ALREADY_SO", "it stays")
	equal([device(h, "o_pc")["present"], Guide.step(h.get_state())], [true, "office_wire_r5"], "with the computer on it")


## A typed-in address, without a name server in it, still finds the ISP by its name.
func test_a_fixed_address_and_names() -> void:
	var h: GameHost = wired("foretag")
	equal(Guide.step(h.get_state()), "office_online_fixed", "the numbers in the letter")
	does(h, SetInternetCommand.new("o_router", "fixed", "203.0.113.72", "255.255.255.0", "203.0.113.1"))
	equal(ping(h, "o_pc", "stadsnat.example")["code"], "OK", "by name")
	equal(firm(h)["office"]["state"], "online", "and that is noticed")


## It is finished when the PC gets out and somebody there has seen it, in either order.
func test_from_the_isp() -> void:
	var h: GameHost = wired("bas")
	equal(Guide.step(h.get_state()), "office_online", "no numbers")
	equal(ping(h, "o_pc", "stadsnat.example")["code"] != "OK", true, "too early")
	_from_the_isp(h)
	equal([firm(h)["office"]["state"], firm(h)["office"]["online"], Guide.step(h.get_state())], ["rented", true, "office_online_try"], "the router is right, and nobody has tried it")
	equal(Guide.targets(h.get_state()), {"kind": "pc", "device": "o_pc", "window": "console", "field": ""}, "the mark is at the PC")
	ping(h, "o_pc", "192.168.1.1")
	equal(firm(h)["office"]["state"], "rented", "the router in the same room says nothing about outside")
	reloaded(h)
	ping(h, "o_pc", "stadsnat.example")
	equal([firm(h)["office"]["state"], firm(h)["office"]["ip"] != ""], ["online", true], "online")
	reloaded(h)


## An answer from an address, before names work. They are put right after it.
func test_seen_before_the_rest_was_right() -> void:
	var h: GameHost = wired("bas")
	_from_the_isp(h)
	does(h, SetPcAddressCommand.new("o_pc", "192.168.1.60", "255.255.255.0", "192.168.1.1", "192.168.1.99"))
	equal(ping(h, "o_pc", "198.51.100.10")["code"], "OK", "by its number")
	equal([firm(h)["office"]["state"], firm(h)["office"]["online"], firm(h)["office"]["seen_out"]], ["rented", false, true], "names do not work yet")
	reloaded(h)
	does(h, SetPcAutoCommand.new("o_pc"))
	equal(firm(h)["office"]["state"], "online", "right now, and it has been seen")
	equal(ping(h, "o_pc", "stadsnat.example")["code"], "OK", "once more does no harm")
	equal(firm(h)["office"]["state"], "online", "and changes nothing")


## The player goes home without having tried it. It is still there to be done.
func test_nobody_tried_it() -> void:
	var h: GameHost = wired("bas")
	_from_the_isp(h)
	does(h, GoCommand.new("garage"))
	equal(GuideSites._in_garage(h.get_state()), "back_to_office", "it waits")
	end_day(h)
	does(h, GoCommand.new("office"))
	equal([SiteTalk.present(h.get_state()).has("jocke"), Guide.step(h.get_state())], [true, "office_online_try"], "and so does he")
	ping(h, "o_pc", "stadsnat.example")
	equal(firm(h)["office"]["state"], "online", "online")


## Our own server's page is outside too.
func test_seen_by_the_servers_page() -> void:
	var h: GameHost = wired("bas")
	allow_from_the_garage(h)
	_from_the_isp(h)
	equal(firm(h)["office"]["state"], "rented", "nobody has looked")
	equal(connects(h, "o_pc", "203.0.113.58", 443)["code"], "OK", "the page opens")
	equal([firm(h)["office"]["state"] in ["online", "reaches"], firm(h)["office"]["reached"]], [true, true], "and that counts")


## A save from before this was kept.
func test_a_save_without_it() -> void:
	var step := OfficeStep.new()
	step.state = OfficeStep.ONLINE
	var old: Dictionary = step.to_save()
	old.erase("seen_out")
	var now := OfficeStep.new()
	equal([now.load_save(old), now.state, now.seen_out], [true, "online", false], "as it was")


func test_gittan_asks_about_counting() -> void:
	var h: GameHost = offered()
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("gittan"))
	does(h, NoteSeenCommand.new("paper_gittan"))
	equal(SiteTalk.topic(h.get_state(), "gittan"), "back_read", "who has only read the paper")
	does(h, TalkCommand.new("gittan", "count"))
	equal(SiteTalk.topic(h.get_state(), "gittan"), "back_undecided", "who said it")


func test_the_way_in() -> void:
	var h: GameHost = wired("foretag")
	does(h, SetInternetCommand.new("o_router", "fixed", "203.0.113.72", "255.255.255.0", "203.0.113.1"))
	ping(h, "o_pc", "stadsnat.example")
	equal([Guide.step(h.get_state()), firm(h)["office"]["open_to"]], ["waits_elsewhere", ""], "online, and that is enough here: Micke has written meanwhile")
	var shut: Dictionary = h.submit(CreateMachineCommand.new("later", 128, 5, "barkbat", "192.168.1.60", "255.255.255.0", "192.168.1.1", "", 0, "o_pc"))
	check(not bool(shut["ok"]), "nothing is made from here")
	refused(h.submit(CreateMachineCommand.new("later", 128, 5, "barkbat", "192.168.1.60", "255.255.255.0", "192.168.1.1")), "NOT_THERE", "nor from the garage's own PC")
	equal(connects(h, "o_pc", "203.0.113.58", 443)["code"] != "OK", true, "the page does not open")
	equal(Guide.step(h.get_state()), "office_server", "whoever tries it is helped at once")
	_way_in(h, "203.0.113.99")
	equal([firm(h)["office"]["open_to"], Guide.step(h.get_state())], ["", "office_server_stopped"], "a rule for somebody else")
	var card: String = SiteLines.step(h.get_state(), {}, "office_server_stopped", "where")
	connects(h, "o_pc", "203.0.113.58", 443)
	var known: String = str(firm(h)["known"]["title"])
	check(known != "" and SiteLines.step(h.get_state(), {}, "office_server_stopped", "where").contains("203.0.113.99"), "after a try the card says what stops it, and not to look for it: " + SiteLines.step(h.get_state(), {}, "office_server_stopped", "where"))
	check(card != "" and not SiteLines.step(h.get_state(), {}, "office_server_stopped", "say").contains("Press Why"), "and so does Jocke")
	does(h, GoCommand.new("garage"))
	var rules: Array = device(h, "router5")["rules"]
	does(h, RemoveRuleCommand.new("router5", int(rules[-1]["id"])))
	does(h, GoCommand.new("office"))
	_way_in(h, "203.0.113.72")
	equal([firm(h)["office"]["open_to"], Guide.step(h.get_state())], ["us", "office_server_there"], "only for us")
	equal(connects(h, "o_pc", "203.0.113.58", 443)["code"], "OK", "it opens")
	equal(firm(h)["office"]["reached"], true, "and that is kept")
	var id: String = machine_id(h, "zeb")
	does(h, SetMachinePowerCommand.new(id, false, "o_pc"))
	does(h, SetMachinePowerCommand.new(id, true, "o_pc"))
	refused(h.submit(SetMachinePowerCommand.new(id, false, "k_treat")), "NOT_THERE", "not from the dentist's")
	reloaded(h)


func test_open_to_everybody() -> void:
	var h: GameHost = wired("bas")
	_online(h)
	_way_in(h, "any")
	equal(firm(h)["office"]["open_to"], "everybody", "it says so")


## Without a fixed address the office gets another one after three weeks, and the rule is for somebody else.
func test_the_office_gets_another_address() -> void:
	var h: GameHost = wired("bas")
	_online(h)
	var was: String = str(firm(h)["office"]["ip"])
	_way_in(h, was)
	connects(h, "o_pc", "203.0.113.58", 443)
	does(h, GoCommand.new("garage"))
	var happened: Array = []
	for day: int in 22:
		happened.append_array(types(end_day(h)))
	check(happened.has("office_ip_changed"), "it has changed")
	var now: String = str(firm(h)["office"]["ip"])
	check(now != was and now != "", "to %s" % now)
	equal([firm(h)["office"]["open_to"], GuideSites._server_step(h.get_state(), false)], ["", "office_server_moved"], "and he sees why")
	reloaded(h)
	var rules: Array = device(h, "router5")["rules"]
	var mine: Dictionary = (rules[int(GuideSites.server_rule(h.get_state())["no"]) - 1] as Dictionary).duplicate(true)
	mine["from"] = now
	does(h, ChangeRuleCommand.new("router5", int(mine["id"]), mine))
	equal(firm(h)["office"]["open_to"], "us", "put right")


func test_a_router_that_was_bought() -> void:
	var h: GameHost = offered("", ["r5_attic"])
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	does(h, GoCommand.new("garage"))
	does(h, OrderFibreCommand.new("bas", "office"))
	end_day(h)
	does(h, GoCommand.new("office"))
	does(h, SetDeskCommand.new("sink"))
	equal(Guide.step(h.get_state()), "office_wire_buy", "there is none")
	refused(h.submit(OrderItemCommand.new("r8", "office")), "NO_USE", "more than it needs", "item")
	does(h, OrderItemCommand.new("r5g", "office"))
	refused(h.submit(OrderItemCommand.new("r5g", "office")), "ALREADY_OWNED", "one is enough", "item")
	equal(GuideSites._wiring(h.get_state()), "wait_office_router", "tomorrow")
	equal(Guide.step(h.get_state()), "waits_elsewhere", "and until then there is something in the garage")
	check(types(end_day(h)).has("office_router"), "it is inside the door")
	does(h, NoteSeenCommand.new("read_eva_contract_month"))
	equal(GuideSites._in_garage(h.get_state()), "back_to_office", "over there")


func test_the_window() -> void:
	var h: GameHost = wired("bas")
	_online(h)
	does(h, GoCommand.new("garage"))
	end_day(h)
	equal(GuideSites._in_garage(h.get_state()), "sign", "Gittan has written")
	does(h, GoCommand.new("office"))
	equal(Guide.step(h.get_state()), "office_server", "the server first, at the desk there")
	refused(h.submit(SetSignCommand.new("  ")), "BAD_SIGN", "nothing", "text")
	refused(h.submit(SetSignCommand.new("-- & --")), "BAD_SIGN", "no word", "text")
	refused(h.submit(SetSignCommand.new("Networks, servers and all the rest")), "BAD_SIGN", "too long", "text")
	refused(h.submit(SetSignCommand.new("Servers / networks")), "BAD_SIGN", "a letter she has not got", "text")
	does(h, SetSignCommand.new("Nät & servrar"))
	does(h, SetSignCommand.new("Servrar åt alla"))
	equal(firm(h)["office"]["sign"], "Servrar åt alla", "it can be changed the same evening")
	does(h, GoCommand.new("garage"))
	check(types(end_day(h)).has("sign_up"), "it is painted")
	does(h, GoCommand.new("office"))
	refused(h.submit(SetSignCommand.new("No")), "ALREADY_SO", "and stays")
	OutWork.forced = -1


## The first 25th is free, and the month after that is paid for.
func test_the_rent() -> void:
	var h: GameHost = offered("bas")
	does(h, GoCommand.new("garage"))
	var paid: Array = []
	while int(firm(h)["day"]) < 89 + 62:
		for event: Dictionary in end_day(h)["events"]:
			if str(event["type"]) in ["rent", "rent_free"]:
				paid.append([event["type"], event.get("amount", 0)])
	equal(paid, [["rent_free", 0], ["rent", 1600]], "then 1 600")
	equal(firm(h)["office"]["page"], "month", "the page waits to be read")
	does(h, ReadPageCommand.new())
	refused(h.submit(ReadPageCommand.new()), "NO_PAGE", "once")
	OutWork.forced = -1


## Put in its place, and sent back again: the game that is saved then can be opened. So can one that was saved
## before that was so.
func test_a_router_that_was_put_up_can_go_back() -> void:
	var h: GameHost = offered("bas")
	# As if it had been bought for the office, and not carried there from the garage.
	var id: int = int(GuideSites._orders(h.get_state(), "office", "arrived")[0]["id"])
	h._sim.firm._order(id).merge({"item": "r5", "name": "Tallnet R5", "price": 695, "return_until": h._sim.firm.day + 14}, true)
	does(h, PlaceDeviceCommand.new(id))
	var stood_as: String = str(h._sim.firm.order_info(id)["device"])
	check(stood_as != "", "it stands there as something")
	does(h, GoCommand.new("garage"))
	does(h, ReturnItemCommand.new(id))
	check(not bool(device(h, stood_as).get("present", false)), "it no longer stands there")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	check(host().load_save(saved), "the game loads after it was sent back")
	for order: Dictionary in saved["firm"]["orders"]:
		if int(order["id"]) == id:
			order["device"] = stood_as
	var again: GameHost = host()
	check(again.load_save(saved), "and so does an older save, which still says what it was")
	equal(str(again._sim.firm.order_info(id).get("device", "")), "", "it is nothing any more")


## A rule of the player's own, at our other address and another port: that is where he sends them, and not in a circle.
func test_the_advice_follows_the_rule_that_was_made() -> void:
	var h: GameHost = wired("bas")
	_online(h)
	does(h, GoCommand.new("garage"))
	allow(h, 443, str(device(h, "server")["ports"]["eth0"]["ip"]), {"outside": 2, "port": 8443, "to_port": 443})
	equal(firm(h)["office"]["door"]["port"], 8443, "a way in")
	for at: String in ["garage", "office"]:
		if at == "office":
			does(h, GoCommand.new("office"))
		var step: String = GuideSites._server_step(h.get_state(), at == "office")
		equal(step, "office_server_there" if at == "office" else "office_server_try", "try it")
		var entry: Dictionary = OutWork.read_file("res://data/site_steps.json")["steps"][step]
		for key: String in ["say", "ask", "where"]:
			var said: String = str(entry[key]).format(GuideSites.values(h.get_state(), step))
			check(said.contains("203.0.113.59") and said.contains("8443") and not said.contains("203.0.113.58"), said)
	equal(connects(h, "o_pc", "203.0.113.59", 8443)["code"], "OK", "and it opens")


## Eva's letter lies on the bench. Nobody is told that nothing waits, and nobody is taken from the server half way.
func test_the_letter_waits_its_turn() -> void:
	var h: GameHost = wired("bas")
	_online(h)
	h._sim.firm._seen.erase("read_eva_contract_month")
	h._sim.firm.clinic.letters.append({"id": "eva_contract_month", "day": h._sim.firm.day})
	check(GuideSites.unread_letter(h.get_state()) != "", "it is not read")
	does(h, GoCommand.new("garage"))
	equal(GuideSites._in_garage(h.get_state()), "read_contract", "it is what waits, and the evening is not over")
	does(h, GoCommand.new("office"))
	connects(h, "o_pc", "203.0.113.58", 443)
	does(h, GoCommand.new("garage"))
	equal(GuideSites._in_garage(h.get_state()), "office_server_here", "the server first")
