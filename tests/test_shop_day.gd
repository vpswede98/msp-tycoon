extends "res://tests/case_shop_day.gd"
## The Wednesday at Barometerboden: the day itself, both roads for the files, what the clock costs, and what is asked at the end.


func clock(h: GameHost) -> String:
	return GameDate.time_text(h._sim.firm.clock)


func order(h: GameHost, id: String) -> Dictionary:
	for one: Dictionary in day(h)["orders"]:
		if str(one["id"]) == id:
			return one
	return {}


func said(h: GameHost, part: String) -> bool:
	return (day(h)["says"] as Array).any(func(one: Dictionary) -> bool: return str(one["text"]).contains(part))


func test_the_day_comes() -> void:
	var h: GameHost = shop()
	equal(firm(h)["date"]["text"], "Wednesday 28 January", "five working days after the envelopes")
	equal(clock(h), "09:45", "in the morning")
	equal(h._sim.place, "garage", "it begins where the car is")
	check(not faults(h).is_empty(), "nothing is moved yet")
	does(h, ShopDriveCommand.new("table"))
	equal([h._sim.place, clock(h)], ["barometerboden", "10:00"], "there at ten")
	check(said(h, "Mind the parcels"), "he says good morning")
	equal(day(h)["other"], "ours", "Malin takes the other end")
	refuses(h, EndDayCommand.new(), "SHOP_STILL_THERE")
	refuses(h, GoCommand.new("office"), "SHOP_STILL_THERE")


func test_a_whole_day_on_a_disk() -> void:
	var h: GameHost = shop()
	copied(h)
	check(int(day(h)["copy"]) > 0, "the files are at ours")
	check(h._sim.firm.clock <= GameDate.minutes_of("12:45"), "before one: %s" % clock(h))
	while h._sim.firm.clock < GameDate.minutes_of("13:00"):
		works(h, "wait", "you", "quarter")
	keeps(h, 60)
	works(h, "shut")
	works(h, "last")
	works(h, "open", "ours")
	name_all(h)
	equal(kr_lost(h), 0, "nobody wanted anything at one")
	works(h, "printer")
	works(h, "test", "you", "shop_clocks")
	equal(day(h)["seen_to"], "nobody", "there is no lamp, so nobody called")
	equal(faults(h), ["computer"], "one thing left")
	works(h, "wait", "you", "hour")
	works(h, "wait", "you", "hour")
	equal(order(h, "tomas")["where"], "old", "Tomas had looked in the morning, before it said an hour")
	works(h, "five")
	equal([day(h)["stage"], h._sim.place], ["waiting", "garage"], "home, and the old one is left on for those who still come")
	does(h, EndDayCommand.new())
	equal([day(h)["stage"], day(h)["nth"], firm(h)["date"]["text"]], ["today", 2, "Thursday 29 January"], "the next day")
	equal(kr_lost(h), 0, "nobody was lost in the night")
	equal([order(h, "micke")["where"], order(h, "ohman")["where"]], ["old", "new"], "Micke had looked at five to twelve, before it said an hour, and E. Öhman looked in the evening")
	does(h, ShopDriveCommand.new("table"))
	works(h, "last")
	works(h, "empty")
	works(h, "carry")
	works(h, "tall")
	equal(faults(h), [], "everything as he wants it")
	works(h, "five")
	equal(day(h)["stage"], "over", "done")
	equal(order(h, "rolf")["where"], "new", "Rolf has got his barometer")
	check(bool(order(h, "rolf")["paper"]), "and the bell rang")
	orders_are_right(h)
	var pad: Array = ShopEnd.pad(h._sim)
	check(pad.size() >= 1, "the pad: %s" % str(pad))


func test_over_the_line_in_the_night() -> void:
	var h: GameHost = shop()
	built(h)
	works(h, "go", "ours")
	until_free(h)
	works(h, "send", "ours")
	until_free(h)
	var started: int = day(h)["line"]
	check(started > 0, "it is on its way")
	stops(h, "open", "SHOP_NO_FILES")
	works(h, "five")
	equal(day(h)["stage"], "waiting", "thirteen hours are not over by five")
	does(h, EndDayCommand.new())
	equal(int(day(h)["copy"]), started, "what is at ours is from when it began")
	check(said(h, "come over the line"), "and it says so")
	works(h, "go", "ours")
	until_free(h)
	works(h, "last", "ours")
	until_free(h)
	works(h, "open")
	name_all(h)
	works(h, "printer", "ours")
	works(h, "carry", "ours")
	until_free(h)
	works(h, "test", "you", "shop_barometers")
	equal(faults(h), [], "all of it on the second day")
	works(h, "five")
	equal(day(h)["stage"], "over", "done")


func test_alone_with_sixten() -> void:
	var h: GameHost = shop("nobody")
	does(h, ShopDriveCommand.new("table"))
	stops(h, "machines", "SHOP_OTHER_END_OURS", "ours", "server")
	works(h, "out")
	equal(clock(h), "10:45", "the parcel first, and then half an hour")
	does(h, ShopDriveCommand.new("ours"))
	equal([day(h)["on_disk"]["at"], h._sim.place], ["ours", "garage"], "the disk came along")
	built(h)
	works(h, "in")
	works(h, "shut", "sixten")
	works(h, "last", "sixten")
	check(said(h, "Finished, full stop"), "he reads it out")
	works(h, "open")
	name_all(h)
	works(h, "printer", "sixten")
	stops(h, "carry", "SHOP_NO_WORK", "sixten")
	does(h, ShopDriveCommand.new("table"))
	works(h, "empty")
	works(h, "carry")
	does(h, ShopDriveCommand.new("ours"))
	works(h, "test", "you", "shop_clocks")
	equal(faults(h), [], "alone, and all of it in one day")
	works(h, "five")
	equal(day(h)["stage"], "over", "done")
	does(h, EndDayCommand.new())
	check(kr_lost(h) > 0, "some came to the old address in the night, and it was gone")


func test_at_four_somebody_goes_away() -> void:
	var h: GameHost = shop()
	copied(h)
	while h._sim.firm.clock < GameDate.minutes_of("16:00"):
		works(h, "wait", "you", "quarter")
	works(h, "shut")
	works(h, "last")
	equal(kr_lost(h), 890, "one order, one clock")
	equal([order(h, "birgitta")["where"], order(h, "birgitta")["why"]], ["lost", "shut"], "it was Birgitta")
	check(said(h, "Birgitta at the clinic telephoned") and said(h, "890"), "he says so")


func test_open_while_the_last_piece_is_sent() -> void:
	var h: GameHost = shop()
	copied(h)
	while h._sim.firm.clock < GameDate.minutes_of("16:00"):
		works(h, "wait", "you", "quarter")
	works(h, "last")
	check(bool(order(h, "birgitta")["twice"]), "in both places")
	check(faults(h).has("twice"), "and somebody has to go through them")
	works(h, "sort")
	check(not faults(h).has("twice"), "one of each again")
	equal(kr_lost(h), 0, "nothing was lost")


func _night(keep_first: bool, off: bool) -> GameHost:
	var h: GameHost = shop()
	if keep_first:
		keeps(h, 5)
	copied(h)
	works(h, "shut")
	works(h, "last")
	works(h, "open", "ours")
	name_all(h)
	if off:
		works(h, "off")
	works(h, "five")
	does(h, EndDayCommand.new())
	return h


func test_switched_off_at_once() -> void:
	var h: GameHost = _night(false, true)
	var lost: Array = ShopClock.lost_since(day(h), int(day(h)["first"]) * 1440 + 17 * 60).map(func(one: Dictionary) -> String: return str(one["id"]))
	equal(lost, ["micke", "norell", "wester"], "three in the night")
	equal(ShopClock.sum(ShopClock.lost_since(day(h), int(day(h)["first"]) * 1440 + 17 * 60)), 3410, "in kronor")


func test_left_on_or_made_shorter_first() -> void:
	var on: GameHost = _night(false, false)
	equal(["micke", "norell", "wester"].map(func(id: String) -> String: return str(order(on, id)["where"])), ["old", "old", "old"], "they came to the table")
	equal(kr_lost(on), 0, "nobody was lost")
	var short: GameHost = _night(true, true)
	equal(["micke", "norell", "wester", "ohman"].map(func(id: String) -> String: return str(order(short, id)["where"])), ["new", "lost", "new", "new"], "only one still remembered the evening before")


func test_the_shelf_list_is_only_for_him() -> void:
	var h: GameHost = shop()
	built(h)
	check(not faults(h).has("list") and not faults(h).has("list_open"), "from the packing room and from nowhere else: %s" % str(faults(h)))
	var gate: NetworkSim.SimDevice = IspLines._gate(h._sim)
	var list: String = Ip.to_text(h._sim.port_address(ShopDay.machine_of(h._sim, "shop_list").id + "/eth0"))
	does(h, AddRuleCommand.new(gate.id, {"outside": 1, "proto": "tcp", "port": 9443, "to_ip": list, "to_port": 443}))
	check(faults(h).has("list_open"), "a door for everybody is a fault")


func test_kept_apart() -> void:
	var h: GameHost = shop("nobody")
	for owner: String in ShopDay.OWNERS:
		does(h, CreateMachineCommand.new(owner.replace("_", " "), 128, 6, "tjader", "192.168.10.%d" % (31 + ShopDay.OWNERS.find(owner)), "255.255.255.0", "192.168.10.1", owner))
		does(h, SetMachinePowerCommand.new(ShopDay.machine_of(h._sim, owner).id, true))
	check(faults(h).has("apart"), "on the same network as the others: %s" % str(faults(h)))
	equal(ShopHands.ways(h._sim), "ways", "they can be reached all the same")
	for h2: GameHost in [shop("nobody"), shop("malin")]:
		built(h2)
		check(not faults(h2).has("apart") and not faults(h2).has("apart_pc") and not faults(h2).has("others"), "a VLAN of their own: %s" % str(faults(h2)))


func test_on_the_old_address_both_want_the_same_port() -> void:
	var h: GameHost = shop("nobody")
	ShopHands.machines(h._sim, "server")
	ShopHands._in_garage(h._sim, func() -> void: ShopHands._own_net(h._sim, ShopDay.machine_of(h._sim, "shop_clocks")))
	var gate: NetworkSim.SimDevice = IspLines._gate(h._sim)
	var first: Dictionary = does(h, AddRuleCommand.new(gate.id, {"outside": 1, "proto": "tcp", "port": 443, "to_ip": "192.168.90.11"}))
	var second: Dictionary = does(h, AddRuleCommand.new(gate.id, {"outside": 1, "proto": "tcp", "port": 443, "to_ip": "192.168.90.12"}))
	check(str(second) != str(first).replace(str(first["rule_id"]), str(second["rule_id"])), "the page says that the second one is never reached: %s" % str(second))


func test_somebody_notices() -> void:
	var h: GameHost = shop()
	copied(h)
	works(h, "last")
	works(h, "open", "ours")
	name_all(h)
	Care.forced = 1
	Care.forced_c2 = 1
	Care.forced_c3 = 1
	h._sim.firm.care.began = 1
	Care.open_net(h._sim)      # who is out there once it has begun: see Care.begin()
	h._sim.firm.care.stage = Care.LAMP
	h._sim.firm.care.lamp = Care.blank_lamp()
	h._sim.firm.care.lamp["hangs"] = true
	equal(ShopHands.lamps(h._sim), "lamps", "a lamp each")
	equal(ShopDay.watched(h._sim).size() >= 2, true, "both shops are watched")
	works(h, "test", "you", "shop_clocks")
	equal(day(h)["seen_to"], "lamp", "Malin saw it")
	check((day(h)["says"] as Array).any(func(one: Dictionary) -> bool: return str(one["who"]) == "malin" and str(one["text"]).begins_with("hi, it's malin at ")), "and says so in her own way")
	check(said(h, "Or it hasn't happened yet"), "by three clocks")
	check(ShopDay.machine_of(h._sim, "shop_clocks").on, "and it is started again")
	check(not faults(h).has("apart") and not faults(h).has("apart_pc"), "a lamp may ask at the port that everybody has: %s" % str(faults(h)))
	Care.forced = -1
	Care.forced_c2 = -1
	Care.forced_c3 = -1


func test_nobody_goes_there() -> void:
	var h: GameHost = shop()
	does(h, EndDayCommand.new())
	equal([day(h)["stage"], day(h)["nth"], day(h)["missed"]], ["today", 1, 1], "he expects us the next day instead")
	equal(day(h)["orders"], [], "and the day begins from the beginning")
	does(h, ShopDriveCommand.new("table"))
	works(h, "wait", "you", "hour")
	equal((day(h)["orders"] as Array).size(), 1, "somebody buys something at 10:25")


## Nobody drives there at all. The second time Jocke goes there by himself: the work is done as on any other second day, it is paid, and nobody is asked again.
func test_nobody_goes_there_on_either_day() -> void:
	for who: String in ["malin", "nobody"]:
		var h: GameHost = shop(who)
		var events: Array = does(h, EndDayCommand.new())["events"]
		equal([day(h)["stage"], day(h)["missed"]], ["today", 1], who + ": he expects us the next day")
		var last: int = h._sim.firm.day
		events.append_array(does(h, EndDayCommand.new())["events"])
		equal([day(h)["stage"], day(h)["missed"]], ["over", 2], who + ": and never a third")
		equal(faults(h).filter(func(id: String) -> bool: return id != "notice"), [], who + ": Jocke has done all of it")
		equal(order(h, "rolf").get("where", ""), "new", who + ": and Rolf has bought his barometer")
		orders_are_right(h, who)
		check(not Guide.step(h.get_state()).begins_with("shop_"), who + ": nobody is brought back for what is over: " + Guide.step(h.get_state()))
		# Past two bill days: it is paid on the first of them.
		for _evening: int in 60:
			if h._sim.firm.day > GameDate.day_of(2009, 3, 25):
				break
			events.append_array(does(h, EndDayCommand.new())["events"])
		var told: Array = events.filter(func(event: Dictionary) -> bool: return str(event["type"]) == "shop_jocke")
		equal(told.map(func(event: Dictionary) -> Array: return [event["day"], event["amount"]]), [[last + 1, 4800]], who + ": it is told once, the day after")
		equal(events.filter(func(event: Dictionary) -> bool: return str(event["type"]) == "shop_paid").map(func(event: Dictionary) -> int: return int(event["amount"])), [4800], who + ": and paid once")
		equal(events.filter(func(event: Dictionary) -> bool: return str(event["type"]) == "shop_again").size(), 1, who + ": we were asked once more")


## Until 1 January 2027 he asked for ever, so a save can hold any number of days nobody came.
func test_a_save_from_when_he_asked_for_ever() -> void:
	for missed: int in [1, 3, 5]:
		for stage: String in ["today", "waiting"]:
			var h: GameHost = shop()
			day(h)["missed"] = missed
			if stage == "waiting":
				day(h).merge({"stage": stage, "day": h._sim.firm.day + 1}, true)
				ShopDay.lay_out(h._sim)  # as ShopEnd.close() leaves it: until he expects us again the place is not on the map
			h = reloaded(h)
			for _day: int in 3:
				if ShopDay.is_over(h._sim.firm):
					break
				does(h, EndDayCommand.new())
			equal(day(h)["stage"], "over", "%d days, %s: it comes to an end" % [missed, stage])
			reloaded(h)


func test_nothing_is_done_and_jocke_does_it() -> void:
	for who: String in ["malin", "nobody"]:
		var h: GameHost = shop(who)
		does(h, ShopDriveCommand.new("table"))
		works(h, "five")
		does(h, EndDayCommand.new())
		equal([day(h)["stage"], day(h)["nth"]], ["today", 2], "the second day")
		does(h, EndDayCommand.new())
		equal(day(h)["stage"], "over", "it never takes three")
		equal(faults(h).filter(func(id: String) -> bool: return id != "notice"), [], "Jocke has done it: %s" % who)
		equal(order(h, "rolf")["where"], "new", "and Rolf has bought his barometer")
		orders_are_right(h, who)


func test_what_is_in_the_way() -> void:
	var h: GameHost = shop()
	stops(h, "out", "SHOP_OTHER_END_TABLE")
	stops(h, "open", "SHOP_NO_MACHINES")
	stops(h, "five", "SHOP_NOT_BEGUN")
	stops(h, "wait", "SHOP_NOBODY_WORKS", "you", "them")
	does(h, ShopDriveCommand.new("table"))
	stops(h, "carry", "SHOP_ONLY_COPY")
	stops(h, "off", "SHOP_ONLY_COPY")
	stops(h, "in", "SHOP_NO_WORK", "ours")
	stops(h, "machines", "SHOP_NO_SERVER", "ours", "server2")
	stops(h, "dance", "SHOP_NO_WORK")
	works(h, "machines", "ours", "server")
	stops(h, "ways", "SHOP_BUSY", "ours")
	refuses(h, ShopDriveCommand.new("ours"), "SHOP_BUSY")
	until_free(h)
	does(h, ShopDriveCommand.new("ours"))
	refuses(h, ShopDriveCommand.new("table"), "SHOP_ONE_CHANGE")
	refuses(h, ShopNameCommand.new("shop_clocks", "192.0.2.1"), "SHOP_NAME_NOT_OURS")
	refuses(h, ShopNameCommand.new("shop_clocks", "", 7), "SHOP_KEPT_FOR")
	refuses(h, ShopNameCommand.new("shop_list", ""), "UNKNOWN_CUSTOMER")


## A call that only tells how it went is no reason to come back: it is read on the next day that has something to do. See the rules in internal/PACING_PLAN.md.
func test_only_work_brings_anybody_back() -> void:
	var h: GameHost = shop()
	check(SiteTalk.where_is_jocke(h.get_state()) == SiteTalk.AT_WORK, "it is a Wednesday, and Jocke is at his own job")
	check(ShopDay.is_awaited(h._sim.firm), "March waits for this day to be over")
	copied(h)
	works(h, "shut")
	works(h, "last")
	works(h, "open", "ours")
	name_all(h)
	works(h, "printer")
	works(h, "test", "you", "shop_clocks")
	works(h, "carry")
	works(h, "five")
	check(not ShopDay.is_awaited(h._sim.firm), "and March can come")
	equal(day(h)["stage"], "over", "all of it in one day, with names that others remember until tomorrow: %s" % str(faults(h)))
	var last_day: int = h._sim.firm.day
	var scrap: int = day(h)["scrap"]
	var told: PackedStringArray = []
	while h._sim.firm.day <= scrap and h._sim.firm.day < last_day + 40:
		var reply: Dictionary = does(h, EndDayCommand.new())
		check(h._sim.firm.day != last_day + 1 and h._sim.firm.day != scrap, "nobody comes back for a call: day %d after %d" % [h._sim.firm.day, last_day])
		for line: String in DayCard.lines(h.get_state(), reply, OutWork.read_file("res://data/days.json"), OutWork.read_file("res://data/letters.json")):
			check(not line.contains("{"), "nothing is left to fill in: %s" % line)
			told.append(line)
	var all: String = "\n".join(told)
	check(all.contains("Three people found no shop"), "how many found nothing is told: %s" % all)
	check(all.contains("The scrap man has called"), "and so is the scrap man")


func test_money_and_what_is_left_behind() -> void:
	var h: GameHost = _night(true, false)
	does(h, ShopDriveCommand.new("table"))
	works(h, "carry")
	works(h, "five")
	var paid: int = 0
	var scrap: int = 0
	for _day: int in 45:
		for event: Dictionary in does(h, EndDayCommand.new())["events"]:
			paid += int(event["amount"]) if str(event["type"]) == "shop_paid" else 0
			scrap += 1 if str(event["type"]) == "shop_scrap" else 0
	equal(paid, 4800, "paid once, with the month")
	equal(scrap, 1, "and the computer that was carried out as it was is met again, once")


func test_how_it_is() -> void:
	var h: GameHost = shop()
	equal(ShopDay.how_it_is(h._sim), {}, "nothing yet")
	built(h)
	works(h, "nightly", "you", "server")
	var its: Dictionary = ShopDay.how_it_is(h._sim)
	equal(its.keys(), Array(ShopDay.OWNERS), "the three")
	var clocks: Dictionary = its["shop_clocks"]
	equal([clocks["memory"], clocks["disk"], clocks["server"], clocks["vlan"], clocks["ip"], clocks["watched"], clocks["copied"]], [128, 6, "server", 90, "192.168.90.11", false, "same"], "how the first is made")
	equal((its["shop_list"]["doors"] as Array).size(), 1, "one door for the list")
	equal(str(its["shop_list"]["doors"][0]["from"]), OLD, "and only for him")
	check(not ShopDay.is_over(h._sim.firm), "and it is not over")


func test_off_is_as_before() -> void:
	var h: GameHost = on("over")
	check(not its(h).has("shop_day"), "nothing of it when the shop was told to wait")
	check(not h.to_save()["firm"]["spring"].has("shop_day"), "nor in the save")
	refuses(h, ShopDriveCommand.new("table"), "SHOP_NOT_TODAY")
	refuses(h, ShopWorkCommand.new("open", "", "you"), "SHOP_NOT_TODAY")


## An id is the same thing everywhere in the game, so the packing room's things must not be called what somebody else's are.
func test_nothing_has_somebody_elses_id() -> void:
	var others: String = ""
	for file: String in ["sites", "zeb_sites", "home_net"]:
		others += FileAccess.get_file_as_string("res://data/%s.json" % file)
	var h: GameHost = shop()
	var ids: Array = h._sim._devices.keys().filter(func(id: String) -> bool: return id.begins_with("bb_"))
	check(ids.size() >= 4, "the packing room is there: %s" % str(ids))
	for id: String in ids:
		check(not others.contains("\"%s\"" % id), "%s is only used here" % id)


## The guide has a whole sentence for every fault, at both ends of the telephone, with somebody along and without.
func test_the_guide_always_has_something_to_say() -> void:
	for who: String in ["malin", "nobody"]:
		var h: GameHost = shop(who)
		for end: String in ["ours", "table"]:
			if end == "table":
				does(h, ShopDriveCommand.new("table"))
			var state: Dictionary = h.get_state()
			var seen: Dictionary = {}
			for _fault: int in 24:
				var step: String = GuideShop.step(state)
				check(step != "", "a step %s %s" % [who, end])
				var said: Dictionary = GuideShop.values(state)
				check(str(said["shop_how"]).length() > 10 and not said.values().any(func(text: String) -> bool: return text.contains("{")), "%s %s %s: %s" % [who, end, step, said["shop_how"]])
				var left: Array = state["firm"]["spring"]["shop_day"]["faults"]
				if left.is_empty():
					break
				seen[left.pop_front()["id"]] = true
			check(seen.size() >= 4, "more than one fault was seen: %s" % str(seen.keys()))


## What is left there is said the same evening, with the day we are expected again. Then the card names both ways to do it.
func test_what_is_left_is_said_the_same_evening() -> void:
	var isp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/isp.json")) as Dictionary
	for touched: bool in [false, true]:
		var h: GameHost = shop()
		if touched:
			copied(h)
			keeps(h, 60)
			works(h, "wait", "you", "quarter")
			works(h, "open", "ours")
			name_all(h)
		else:
			does(h, ShopDriveCommand.new("table"))
		works(h, "five")
		equal(day(h)["stage"], "waiting", "there is more to do")
		var said: String = SiteLines.step(h.get_state(), isp, "quiet_garage", "say")
		check(said.contains("Sixten Lagerlund expects you tomorrow at ten") and not said.contains("{"), said)
		equal(said.contains("orders"), touched, said)
		same(reloaded(h).get_state(), h.get_state(), "saved that evening")
		var reply: Dictionary = does(h, EndDayCommand.new())
		check(GuideSpring.meanwhile(h.get_state()) == "", "and not the day after")
		var card: String = "\n".join(DayCard.lines(h.get_state(), reply, JSON.parse_string(FileAccess.get_file_as_string("res://data/days.json")) as Dictionary, JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json")) as Dictionary))
		check(card.contains("expecting you at ten") and card.contains("You can also call him"), card)
		var where: String = SiteLines.step(h.get_state(), isp, Guide.step(h.get_state()), "where")
		if touched:
			check(where.contains("phone") and where.contains("drive"), where)
