extends "res://tests/case_night.gd"
## The night the power is out: when it comes, what day it is, each command and what it is
## refused for, and what no power does to the network.


func test_the_values_fit_each_other() -> void:
	var facts := NightCall.new()
	var sum: Callable = func(things: Array) -> int: return things.reduce(func(all: int, thing: String) -> int: return all + facts.watts_of(thing), 0)
	for thing: String in ALL:
		check(facts.watts_of(thing) > 0 and facts.label(thing) != thing, thing)
	equal(facts.things().size(), ALL.size(), "nothing else has a plug")
	check(sum.call(["fibre", "router5", "router", "switch", "switch8", "server", "pc1"]) <= facts.capacity(), "all the customers can need fits, with PC-1")
	check(sum.call(["server", "radiator"]) > facts.capacity(), "the radiator and the server do not")


func test_the_phone_rings_the_same_night() -> void:
	var h: GameHost = evening()
	var before: Dictionary = h.to_save()
	equal([night(h)["state"], step(h)], ["none", "keep_on"], "nothing gives it away")
	check(not JSON.stringify(firm(h)["next"]).contains("night") and not str(firm(h)["rest"]).contains("night"), "not in the calendar either")
	for asked: int in [-1, 111, 140]:
		check(h.load_save(before), "from the evening")
		var reply: Dictionary = does(h, EndDayCommand.new(asked))
		equal([reply["day"], reply["days"], reply["events"], reply["months"]], [110, 0, [{"type": "night_call", "day": 110}], []], "asked for %d" % asked)
		equal([firm(h)["day"], firm(h)["clock"], night(h)["date"]["text"]], [110, 140, GameDate.of(111)["text"]], "02:20 the night after")
		equal(firm(h)["rest"], {"day": 111, "text": GameDate.of(111)["text"], "idle": false, "known": true, "waits": false, "why": "", "passes": false, "over": false, "hooks": [], "left": ""}, "the calendar leads to the next evening")
		equal(night(h)["plugs"].keys().size(), 9, "everything was plugged in")
		check(night(h)["plugs"].values().all(func(on: bool) -> bool: return on), "all of it")


func test_it_waits_for_what_is_not_finished() -> void:
	var cases: Dictionary = {
		"the page has not been read": func(d: Dictionary) -> void: d["firm"]["chapter"]["seen"] = false,
		"somebody is in trouble": func(d: Dictionary) -> void: d["firm"]["customers"]["zeb"]["trouble"] = {"code": "MACHINE_OFF", "day": 109},
		"somebody does not get in since today": func(d: Dictionary) -> void: d["server"]["machines"][2]["on"] = false,
		"somebody has asked for something": func(d: Dictionary) -> void: d["firm"]["customers"]["tomas"].merge({"want": "moved", "want_day": 109}, true),
		"somebody is being set up": func(d: Dictionary) -> void: d["firm"]["customers"]["ingegerd"]["state"] = "asked",
		"a box came today": func(d: Dictionary) -> void: d["firm"]["orders"][5].merge({"state": "arrived", "arrive_day": 110}, true),
		"the new switch and router are not done": func(d: Dictionary) -> void: d["firm"]["net"]["state"] = "fitted",
		"the server is stopped tonight": func(d: Dictionary) -> void:
			for order: Dictionary in d["firm"]["orders"]:
				if str(order["item"]) == "mem2":
					order.merge({"state": "arrived", "arrive_day": 60}, true)
			d["firm"]["stop"] = {"what": ["mem2"], "when": "tonight", "told": true},
		"somebody has written about the last stop": func(d: Dictionary) -> void: d["firm"]["stops"] = [{"back_at": -1, "day": 109, "late_told": [], "minded": ["tomas"], "minded_at": -1, "minutes": 30, "planned": 30, "told": false, "took": 30, "what": ["move"], "when": "tonight"}],
		"it has been": func(d: Dictionary) -> void: d["firm"]["night"]["state"] = "done",
	}
	for label: String in cases:
		var saved: Dictionary = evening().to_save()
		(cases[label] as Callable).call(saved)
		var h: GameHost = host()
		check(h.load_save(saved), label + ": loads")
		check(not types(end_day(h)).has("night_call"), label + ": it waits")
		equal(firm(h)["day"], 111, label + ": and the day passes as always")
	var mended: GameHost = evening()
	does(mended, SetMachinePowerCommand.new(machine_id(mended, "zeb"), false))
	equal(types(end_day(mended)), ["trouble"], "he writes")
	does(mended, SetMachinePowerCommand.new(machine_id(mended, "zeb"), true))
	ask(mended, "zeb")
	equal(types(rest(mended)), ["night_call"], "and once he gets in the phone rings")


func test_a_box_nobody_needs_does_not_keep_it_away() -> void:
	var saved: Dictionary = evening().to_save()
	saved["firm"]["orders"][5].merge({"state": "arrived", "arrive_day": 100}, true)
	saved["devices"]["switch8"]["present"] = false
	var h: GameHost = host()
	check(h.load_save(saved), "loads")
	equal(types(rest(h)), ["night_call"], "it has been there for ten days")
	check(not (night(h)["plugs"] as Dictionary).has("switch8"), "what is in a box has no plug")


## The same evenings with and without the night: money, bills and mails are the same.
func test_nothing_is_lost_or_counted_twice() -> void:
	var from: Dictionary = evening().to_save()
	var bill: int = 110
	while int(GameDate.of(bill)["day"]) != 25:
		bill += 1
	# So that the bill day, a delivery and a payment all fall on the day after the night.
	from["day"] = bill - 1
	from["firm"]["day"] = bill - 1
	from["firm"]["orders"][5].merge({"state": "ordered", "arrive_day": bill}, true)
	from["devices"]["switch8"]["present"] = false
	var plain_save: Dictionary = from.duplicate(true)
	plain_save["firm"]["night"]["state"] = "done"
	var plain: GameHost = host()
	var h: GameHost = host()
	check(plain.load_save(plain_save) and h.load_save(from), "both load")
	var usual: Dictionary = end_day(plain)
	var money: int = int(firm(h)["money"])
	equal([types(end_day(h)), firm(h)["money"], (firm(h)["months"] as Array).size()], [["night_call"], money, (from["firm"]["months"] as Array).size()], "nothing has happened yet")
	lit(h)
	does(h, NightCallMickeCommand.new())
	var reply: Dictionary = does(h, EndDayCommand.new(bill + 20))
	equal([reply["day"], reply["days"], reply["events"][0]], [bill, 1, {"type": "night_over", "day": bill}], "one evening on")
	equal((reply["events"] as Array).slice(1), usual["events"], "and then what always happens that day")
	equal(reply["months"], usual["months"], "with the month")
	check(types(reply).count("bill") == 1 and types(reply).count("paid") == 5 and types(reply).has("arrived"), "bills, payments and the box, once: %s" % [types(reply)])
	for key: String in ["day", "clock", "money", "loan", "book", "orders", "customers", "months", "next", "rest"]:
		equal(firm(h)[key], firm(plain)[key], "the same " + key)
	equal(h.get_state()["devices"], plain.get_state()["devices"], "and every device as it was")
	equal(types(end_day(h)).has("night_call"), false, "it happens once")


func test_refusals() -> void:
	var h: GameHost = evening()
	for command: NetCommand in [NightLookCommand.new("pc1"), NightDoorCommand.new(), RollGeneratorCommand.new(), GeneratorLeadCommand.new(1),
			StartGeneratorCommand.new(), StopGeneratorCommand.new(), PlugCommand.new("pc1", false), NightCallMickeCommand.new(), WallPlugCommand.new(false)]:
		refused(h.submit(command), "NOT_NIGHT", command.type_name() + " in the evening")
	h = woken()
	var before: Dictionary = h.get_state()
	refused(h.submit(NightLookCommand.new("trailer")), "UNKNOWN_THING", "to look at", "thing")
	refused(h.submit(RollGeneratorCommand.new()), "DOOR_SHUT", "through a shut door")
	refused(h.submit(StartGeneratorCommand.new()), "ON_TRAILER", "nobody has seen it")
	refused(h.submit(PlugCommand.new("lamp", false)), "UNKNOWN_THING", "a lamp", "thing")
	refused(h.submit(PlugCommand.new("pc1", true)), "ALREADY_SO", "in already", "thing")
	refused(h.submit(NightCallMickeCommand.new()), "NOT_WORKING", "too early")
	refused(h.submit(EndDayCommand.new()), "NOT_WORKING", "home")
	equal(h.get_state(), before, "nothing has changed")
	equal(does(h, NightLookCommand.new("light_switch"))["powered"], false, "no light")
	does(h, NightLookCommand.new("light_switch"))
	does(h, NightDoorCommand.new())
	refused(h.submit(NightDoorCommand.new()), "ALREADY_OPEN", "twice")
	for command: NetCommand in [GeneratorLeadCommand.new(1), StartGeneratorCommand.new(), StopGeneratorCommand.new()]:
		refused(h.submit(command), "ON_TRAILER", command.type_name())
	does(h, RollGeneratorCommand.new())
	refused(h.submit(RollGeneratorCommand.new()), "ALREADY_ROLLED", "twice")
	refused(h.submit(StopGeneratorCommand.new()), "ALREADY_SO", "it does not run")
	refused(h.submit(GeneratorLeadCommand.new(0)), "ALREADY_SO", "it is not in", "outlet")
	refused(h.submit(GeneratorLeadCommand.new(3)), "BAD_OUTLET", "two outlets", "outlet")
	refused(h.submit(GeneratorLeadCommand.new(-1)), "BAD_OUTLET", "two outlets", "outlet")
	does(h, GeneratorLeadCommand.new(1))
	refused(h.submit(GeneratorLeadCommand.new(1)), "ALREADY_SO", "in there", "outlet")
	plug(h, "radiator", false)
	refused(h.submit(PlugCommand.new("radiator", false)), "ALREADY_SO", "out already", "thing")
	plug(h, "pc2", false)
	refused(h.submit(WallPlugCommand.new(true)), "ALREADY_SO", "it is in the wall before he has thought of it")
	does(h, StartGeneratorCommand.new())
	refused(h.submit(WallPlugCommand.new(true)), "ALREADY_SO", "it is in the wall")
	does(h, WallPlugCommand.new(false))
	refused(h.submit(WallPlugCommand.new(false)), "ALREADY_SO", "it is out")
	does(h, StartGeneratorCommand.new())
	refused(h.submit(StartGeneratorCommand.new()), "ALREADY_SO", "it runs")
	refused(h.submit(EndDayCommand.new()), "NOT_TOLD", "Micke does not know")
	plug(h, "server", false)
	refused(h.submit(EndDayCommand.new()), "NOT_WORKING", "nobody gets in")
	refused(h.submit(NightCallMickeCommand.new()), "NOT_WORKING", "nor is Micke phoned")
	plug(h, "server", true)
	does(h, NightCallMickeCommand.new())
	refused(h.submit(NightCallMickeCommand.new()), "ALREADY_TOLD", "twice")
	equal(does(h, NightLookCommand.new("light_switch"))["powered"], false, "the ceiling light is on the house's own circuit")
	equal(does(h, NightLookCommand.new("switch"))["powered"], true, "the switch is not")


func test_the_trip_and_the_way_back() -> void:
	var h: GameHost = woken()
	does(h, NightDoorCommand.new())
	does(h, RollGeneratorCommand.new())
	does(h, GeneratorLeadCommand.new(1))
	var reply: Dictionary = does(h, StartGeneratorCommand.new())
	equal([reply["tripped"], reply["watts"], reply["capacity"]], [true, 1721, 650], "with everything in")
	equal([night(h)["running"], night(h)["tripped"], step(h), device(h, "switch")["powered"]], [false, true, "night_plugs", false], "it stopped")
	plug(h, "radiator", false)
	equal([night(h)["watts"], step(h)], [721, "night_plugs"], "still too much")
	plug(h, "pc2", false)
	equal(step(h), "night_start", "now it fits, and has to be started again")
	equal(does(h, StartGeneratorCommand.new())["surge"], true, "and now it feeds the street as well")
	equal(step(h), "night_wall", "the plug in the wall")
	does(h, WallPlugCommand.new(false))
	equal(does(h, StartGeneratorCommand.new())["tripped"], false, "it runs")
	equal([night(h)["tripped"], step(h)], [false, "night_tell"], "and everybody is in")
	equal(plug(h, "radiator", true)["tripped"], true, "too much while it runs")
	equal(cut_off(h).size(), 5, "everybody is out again")
	plug(h, "radiator", false)
	does(h, StartGeneratorCommand.new())
	does(h, GeneratorLeadCommand.new(0))
	equal([night(h)["running"], step(h)], [true, "night_lead"], "it runs with nothing on it")
	plug(h, "radiator", true)
	equal(step(h), "night_plugs", "nobody is told to put a lead in that will stop it")
	equal(does(h, GeneratorLeadCommand.new(2))["tripped"], true, "the lead can be too much as well")
	equal(does(h, StartGeneratorCommand.new())["tripped"], true, "and again, and nothing breaks")


func test_no_power_in_the_network() -> void:
	var h: GameHost = woken()
	for id: String in ALL:
		if id != "radiator":
			equal(device(h, id)["powered"], false, id + " is dark")
			for port: String in device(h, id)["ports"]:
				equal(device(h, id)["ports"][port]["lit"], false, "%s/%s has no light" % [id, port])
	for line: Dictionary in night(h)["cut_off"]:
		equal([line["code"], line["fail_device"]], ["NO_POWER", "fibre"], "%s comes as far as the fibre box" % line["customer"])
		check(not str(line["text"]).contains("{") and str(line["text"]).to_lower().contains("the fibre box has no power"), str(line["text"]))
	lit(h)
	equal([night(h)["cut_off"], device(h, "switch")["ports"]["9"]["lit"], device(h, "pc2")["powered"], device(h, "switch")["ports"]["19"]["lit"]], [[], true, false, false], "a light needs power at both ends")
	for pair: Array in [["router5", "NO_POWER"], ["switch", "NO_POWER"], ["server", "NO_POWER"]]:
		plug(h, pair[0], false)
		equal([night(h)["cut_off"][0]["code"], night(h)["cut_off"][0]["fail_device"], night(h)["needed"], step(h)], [pair[1], pair[0], [pair[0]], "night_needed"], "without " + pair[0])
		check(str(night(h)["cut_off"][0]["text"]).contains("power strip"), "and it says where: " + str(night(h)["cut_off"][0]["text"]))
		plug(h, pair[0], true)
	var there: Dictionary = ping(h, "pc1", str(device(h, "server")["ports"]["eth0"]["ip"]))
	equal(there["code"], "OK", "the server answers")
	plug(h, "server", false)
	for target: String in [there["target"], str(device(h, "server")["machines"][0]["ip"])]:
		fails(ping(h, "pc1", target), "NO_POWER", "a ping to " + target)
	fails(connects(h, "pc1", str(device(h, "server")["ports"]["eth0"]["ip"]), 80), "NO_POWER", "a connection")
	refused(h.submit(SetMachinePowerCommand.new("vm1", false)), "SERVER_UNREACHABLE", "the Server window")
	plug(h, "server", true)
	plug(h, "fibre", false)
	fails(ping(h, "pc1", "198.51.100.10"), "NO_POWER", "out on the internet")
	plug(h, "fibre", true)
	equal(ping(h, "pc1", "198.51.100.10")["code"], "OK", "and with it in")
	equal(device(h, "router5")["wan"]["ip"], "203.0.113.58", "the address on the internet is kept all night")


## The answer has to come back too, and another way round is as good as the first.
func test_both_ways_and_round_about() -> void:
	var h: GameHost = host()
	online(h)
	_first_customer(h)
	buy(h, "s8")
	unplug(h, "pc2/eth0")
	cable(h, "switch/20", "switch8/1")
	cable(h, "switch8/2", "pc2/eth0")
	cable(h, "switch8/3", "router/eth1")
	router(h, "eth1", "192.168.1.77")
	router(h, "eth0", "10.0.0.1")
	h._sim.firm.begin_night(h._sim.plugged_things(), {})
	var out: NightCall = h._sim.firm.night_call
	out.rolled = true
	out.running = true
	out.outlet = 1
	equal(ping(h, "pc2", "192.168.1.10")["code"], "OK", "through both switches")
	out.plugs["switch8"] = false
	var stopped: Dictionary = ping(h, "pc1", "192.168.1.20")
	fails(stopped, "NO_POWER", "the small switch is dark")
	equal([stopped["fail_device"], devices_in(stopped["forward"]), (stopped["cables_forward"] as Array).size()], ["switch8", PackedStringArray(["pc1", "switch", "switch8"]), 2], "that is where it stops")
	cable(h, "switch/21", "switch8/4")
	out.plugs["switch8"] = true
	equal(ping(h, "pc1", "192.168.1.20")["code"], "LOOP", "two cables between two small switches: it goes round, with power or without")
	unplug(h, "switch/21")
	equal(ping(h, "pc1", "192.168.1.20")["code"], "OK", "one cable between them")
	# There by the router, and back another way: PC-2 has a wide mask and answers straight.
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	out.plugs["pc2"] = false
	var dark: Dictionary = ping(h, "pc1", "192.168.1.20")
	equal([dark["code"], dark["fail_device"]], ["NO_POWER", "pc2"], "a PC without power does not answer")
	pc(h, "pc1", "192.168.1.20", "255.255.255.0", "192.168.1.1")
	equal(ping(h, "pc1", "192.168.1.1")["code"], "OK", "its address is free as long as it is dark")


func test_an_answer_that_is_lost_in_the_dark() -> void:
	var h: GameHost = host()
	routed(h)
	# PC-2 answers by a second router's way: its own gateway is the old router, which is dark.
	h._sim.firm.begin_night(["router", "pc1", "pc2", "switch"], {})
	var out: NightCall = h._sim.firm.night_call
	out.rolled = true
	out.running = true
	out.outlet = 1
	equal(ping(h, "pc1", "10.0.0.20")["code"], "OK", "there and back")
	out.plugs["router"] = false
	var stopped: Dictionary = ping(h, "pc1", "10.0.0.20")
	fails(stopped, "NO_POWER", "the router is dark")
	equal(stopped["fail_device"], "router", "it is named")
	fails(ping(h, "pc2", "192.168.1.10"), "NO_POWER", "and from the other side")


## Every command is sorted, and those that need a screen or a page say so in the dark.
func test_other_commands_in_the_dark() -> void:
	for type: String in NetCommand.TYPES:
		var lists: int = [NightRules.ON_PC1, NightRules.ON_ROUTER, NightRules.ON_SERVER, NightRules.ASLEEP, NightRules.LATER, NightRules.WORKS].filter(func(list: PackedStringArray) -> bool: return list.has(type)).size()
		equal(lists + int(NightRules.PAGE_OF.has(type)), 1, type + " is in one list")
		if NightRules.PAGE_OF.has(type):
			check((load(NetCommand.TYPES[type]).new() as NetCommand).to_dict().has(NightRules.PAGE_OF[type]), type + " names whose page it is")
	var h: GameHost = woken()
	var before: Dictionary = h.get_state()
	for command: NetCommand in [PingCommand.new("pc1", "192.168.1.1"), LookupCommand.new("pc1", "stadsnat.example"), ConnectCommand.new("pc1", "192.168.1.1", 80, "tcp"),
			SetPcAddressCommand.new("pc2", "192.168.1.20", "255.255.255.0"), SetNatCommand.new("router5", false), SetVlanCommand.new("switch", 77, "x"),
			SetPortVlanCommand.new("switch", "1", "access", 1), SetRouterPortCommand.new("eth0", "10.0.0.1", "255.0.0.0"), SetPowerCommand.new(false),
			SetServerAddressCommand.new("192.168.10.5", "255.255.255.0", ""), AskCustomerCommand.new("zeb"), PointNameCommand.new("zeb"), SetMachinePowerCommand.new("vm1", false)]:
		refused(h.submit(command), "NO_POWER", command.type_name() + " in the dark")
	refused(h.submit(OrderItemCommand.new("s8")), "NIGHT", "the shop")
	refused(h.submit(PlanStopCommand.new(["move"], "now", true)), "NIGHT", "a stop")
	refused(h.submit(StoreDeviceCommand.new("router")), "NIGHT", "tidying up")
	equal(h.get_state(), before, "nothing has changed")
	unplug(h, "pc2/eth0")
	does(h, ConnectCableCommand.new("pc2/eth0", "switch/19"))
	lit(h)
	refused(h.submit(SetPcAddressCommand.new("pc2", "192.168.1.20", "255.255.255.0")), "NO_POWER", "PC-2 has its plug out")
	does(h, SetNatCommand.new("router5", true))
	equal(ask(h, "zeb")[-1]["code"], "OK", "PC-1 has a screen again")
	for turn: int in 80:
		does(h, NightLookCommand.new("pc1"))
	for turn: int in 40:
		does(h, SetNatCommand.new("router5", true))
		does(h, GeneratorLeadCommand.new(2 if turn % 2 == 0 else 1))
	equal(firm(h)["clock"], 330, "it does not get later than half past five")


func test_a_plug_put_back_is_still_known_after_a_load() -> void:
	var h: GameHost = woken()
	for command: NetCommand in [NightDoorCommand.new(), RollGeneratorCommand.new(), PlugCommand.new("radiator", false),
			PlugCommand.new("pc2", false), WallPlugCommand.new(false), GeneratorLeadCommand.new(1), StartGeneratorCommand.new(),
			StopGeneratorCommand.new()]:
		does(h, command)
	equal(night(h).get("put_it_back", false), false, "pulled, and nothing put back")
	does(h, WallPlugCommand.new(true))
	equal(night(h).get("put_it_back", false), true, "back in")
	h = again(h, "put back while it stood still")
	equal(night(h).get("put_it_back", false), true, "and a save keeps it")
	var old: Dictionary = h.to_save()
	(old["firm"]["night"] as Dictionary).erase("put_it_back")
	var before: GameHost = host()
	check(before.load_save(old), "a save without it loads")
	equal(night(before).get("put_it_back", false), false, "and there nothing was put back")
	for change: Dictionary in [{"put_it_back": 1}, {"put_it_back": null}, {"wall": false, "pulled": true}]:
		var broken: Dictionary = h.to_save().duplicate(true)
		(broken["firm"]["night"] as Dictionary).merge(change, true)
		check(not host().load_save(broken), "%s is not taken" % change)
	does(h, WallPlugCommand.new(false))
	equal(night(h).get("put_it_back", false), false, "out again")


func test_a_reset_and_a_replay() -> void:
	var h: GameHost = evening()
	var from: Dictionary = h.to_save()
	rest(h)
	lit(h)
	does(h, NightCallMickeCommand.new())
	rest(h)
	var second: GameHost = host(3)
	check(second.load_save(from), "loads")
	for entry: Dictionary in h.get_log():
		check(bool(second.submit(NetCommand.from_dict(JSON.parse_string(JSON.stringify(entry)) as Dictionary))["ok"]), str(entry["type"]))
	equal(second.to_save(), h.to_save(), "the log gives the same game")
	equal(NetCommand.from_dict({"type": "plug", "thing": "pc1"}), null, "half a command is none")
	h = woken()
	does(h, ResetCommand.new())
	equal(h.get_state(), host().get_state(), "a reset takes the night away")
