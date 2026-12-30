extends "res://tests/case_sawmill.gd"
## What is done at the sawmill, in every order, what happens when it is left half done, and the bill that follows.
## No month is empty on the way. The evenings before it are in test_mill_story.gd.


## The four things of the short way, in every order that can be done. The advice leads on each time, and at the end it works.
func test_every_order_of_the_short_way() -> void:
	var base: Dictionary = {}
	var acts: Dictionary = {
		"box": func(h: GameHost) -> Dictionary: return h.submit(PlaceDeviceCommand.new(order_of(h, "s8_rolf"))),
		"cut": func(h: GameHost) -> Dictionary: return h.submit(CutCableCommand.new(cable_in(h, "m_saw/eth0"))),
		"near": func(h: GameHost) -> Dictionary: return h.submit(ConnectCableCommand.new("m_office/5", "m_half/1")),
		"far": func(h: GameHost) -> Dictionary: return h.submit(ConnectCableCommand.new("m_half/2", "m_saw/eth0")),
	}
	base = shown_round().to_save()
	var played: int = 0
	for order: Array in _orders_of(acts.keys()):
		var h: GameHost = host()
		check(h.load_save(base.duplicate(true)), "loads")
		var possible: bool = true
		for act: String in order:
			var reply: Dictionary = (acts[act] as Callable).call(h)
			if not bool(reply["ok"]):
				possible = false
				check(str(reply["text"]).length() > 20, "it says why")
				break
			h = reloaded(h)
			check(Guide.step(h.get_state()) in ["look_saw", "mill_box", "mill_join", "see_list"], "%s after %s of %s" % [Guide.step(h.get_state()), act, order])
		if possible:
			played += 1
			works(h, ", ".join(PackedStringArray(order)))
	equal(played, 4, "orders that can be done")


func _orders_of(items: Array) -> Array:
	if items.size() < 2:
		return [items]
	var out: Array = []
	for item: Variant in items:
		for rest_of: Array in _orders_of(items.filter(func(other: Variant) -> bool: return other != item)):
			out.append([item] + rest_of)
	return out


func test_left_half_done() -> void:
	var h: GameHost = shown_round()
	cut(h)
	unplug(h, "m_pc/eth0")
	step(h, "mill_loose")
	equal(SiteTalk.topic(h.get_state(), "rolf"), "mill/no_internet", "he says so")
	does(h, GoCommand.new("garage"))
	var reply: Dictionary = rest(h)
	check(types(reply).has("mill_off_internet"), "he rings the next day")
	step(h, "go_mill_again")
	does(h, GoCommand.new("mill"))
	join(h, "m_pc/eth0", "m_office/2")
	put_up(h, "s8_rolf")
	halves(h, "m_half/1", "m_half/2")
	equal(mill(h)["off_day"], -1, "and it is over")
	# Nobody tells him, and he finds out by himself.
	does(h, GoCommand.new("garage"))
	rest(h)
	equal(mill(h)["state"], "mended", "he saw it in the morning")
	step(h, "mill_invoice")


func test_broken_after_he_was_shown() -> void:
	var h: GameHost = shown_round()
	put_up(h, "s8_rolf")
	cut(h)
	halves(h, "m_half/1", "m_half/2")
	does(h, ShowWorkCommand.new("mill"))
	equal(SiteTalk.says(h.get_state(), "rolf"), ["too_long", "works_now"], "he asks what it was")
	does(h, TalkCommand.new("rolf", "works_now"))
	equal(SiteTalk.says(h.get_state(), "rolf"), ["too_long"], "he does not give up")
	equal(SiteTalk.topic(h.get_state(), "rolf"), "mill/what_was_it", "nor when he is left and spoken to again")
	does(h, TalkCommand.new("rolf", "too_long"))
	equal(SiteTalk.says(h.get_state(), "rolf"), ["did_old"], "and then what was done about it")
	equal(PlaceTalk.lines(h.get_state(), "rolf", "say/too_long").size(), 2, "which he asks")
	check(not MillTalk.has_asked_for_bill(h.get_state()), "nothing about money yet")
	does(h, TalkCommand.new("rolf", "did_old"))
	check(PlaceTalk.lines(h.get_state(), "rolf", "say/did_old")[-1].contains("Send me the bill"), "the bill comes by itself")
	check(MillTalk.has_asked_for_bill(h.get_state()), "and he remembers it")
	equal(SiteTalk.says(h.get_state(), "rolf"), [], "once")
	unplug(h, "m_half/2")
	step(h, "mill_join")
	does(h, GoCommand.new("garage"))
	does(h, InvoiceMillCommand.new())
	rest(h)
	step(h, "go_mill_broken")
	for day: int in 14:
		end_day(h, int(firm(h)["day"]) + 1)
	equal(mill(h)["state"], "mended", "he does not pay for what does not work")
	does(h, GoCommand.new("mill"))
	join(h, "m_half/2", "m_saw/eth0")
	does(h, GoCommand.new("garage"))
	rest(h)
	equal(mill(h)["state"], "paid", "and does when it works")


## What he is told is what hangs there, for each way of doing it.
func test_what_was_done_about_it() -> void:
	for way: String in ["s8_rolf", "s8", "r5", "fibre_set"]:
		var h: GameHost = shown_round()
		if way != "s8_rolf":
			fetch(h, way)
		put_up(h, way)
		if way == "fibre_set":
			unplug(h, "m_saw/eth0")
			for pair: Array in [["m_fo/fibre", "m_fs/fibre"], ["m_office/6", "m_fo/lan"], ["m_fs/lan", "m_saw/eth0"]]:
				join(h, pair[0], pair[1])
		else:
			cut(h)
			var box: String = {"s8_rolf": "m_half/", "s8": "m_new/", "r5": "m_r5/lan"}[way]
			halves(h, box + "1", box + "2")
			if way == "r5":
				does(h, SetRouterLanCommand.new("m_r5", "192.168.0.2", "255.255.255.0"))
		check(bool(mill(h)["mended"]), way + " works")
		does(h, ShowWorkCommand.new("mill"))
		var said: String = {"s8_rolf": "did_old", "fibre_set": "did_fibre"}.get(way, "did_new")
		does(h, TalkCommand.new("rolf", "too_long"))
		equal(SiteTalk.says(h.get_state(), "rolf"), [said], way)
		for choice: Dictionary in PlaceTalk.choices(h.get_state(), "rolf"):
			check(not str(choice["text"]).contains("{") and str(choice["text"]).contains("router") == (way == "r5"), "%s: %s" % [way, choice["text"]])
		does(h, TalkCommand.new("rolf", said))
		var last: String = PlaceTalk.lines(h.get_state(), "rolf", "say/" + said)[-1]
		equal(last.contains("the parts"), way != "s8_rolf", way + ", the bill: " + last)
		if way == "fibre_set":
			check(str((SiteTalk.at("rolf/say/did_fibre") as Dictionary)["you"]).contains("{yard}"), "as long as the numbers say")


func _from_rolf(h: GameHost) -> Array:
	return SiteMail.mails(h.get_state()).filter(func(mail: Dictionary) -> bool: return str(mail["from"]) == "Rolf Westin")


func test_his_mail_and_the_money() -> void:
	var h: GameHost = shown_round()
	put_up(h, "s8_rolf")
	cut(h)
	halves(h, "m_half/1", "m_half/2")
	does(h, ShowWorkCommand.new("mill"))
	does(h, GoCommand.new("garage"))
	step(h, "mill_invoice")
	var sent: Dictionary = does(h, InvoiceMillCommand.new())
	step(h, "wait_mill_paid")
	equal(firm(h)["rest"]["known"], true, "the calendar knows the day")
	reloaded(h)
	var months: int = (firm(h)["months"] as Array).size()
	while str(mill(h)["state"]) != "paid":
		equal(_from_rolf(h), [], "he does not write before he has paid")
		rest(h)
	equal(int(firm(h)["day"]), int(sent["due_day"]), "on the day")
	equal(_from_rolf(h).size(), 1, "one mail, the day he pays")
	check((firm(h)["months"] as Array).size() <= months + 1, "no empty month on the way")


## The postman comes the next working day, and the ten days count from there. A weekend moves it to the Monday.
func test_ten_days_after_the_bill_comes() -> void:
	var h: GameHost = shown_round()
	put_up(h, "s8_rolf")
	cut(h)
	halves(h, "m_half/1", "m_half/2")
	does(h, ShowWorkCommand.new("mill"))
	does(h, GoCommand.new("garage"))
	for weekday: int in 7:
		var one: GameHost = reloaded(h)
		one._sim.firm.day += weekday
		var today: int = one._sim.firm.day
		var due_day: int = int(does(one, InvoiceMillCommand.new())["due_day"])
		var comes: int = today + 1
		while not GameDate.is_working_day(comes):
			comes += 1
		check(due_day >= comes + 10 and due_day <= comes + 14 and GameDate.is_working_day(due_day), "posted on a %s" % GameDate.of(today)["weekday_name"])


## Nobody told him, so he found out himself, and he writes to say so.
func test_he_finds_out_by_himself() -> void:
	var h: GameHost = shown_round()
	put_up(h, "s8_rolf")
	cut(h)
	halves(h, "m_half/1", "m_half/2")
	does(h, GoCommand.new("garage"))
	check(types(rest(h)).has("asked_rolf"), "he writes the next day")
	equal([mill(h)["state"], _from_rolf(h).size()], ["mended", 1], "one mail")
	step(h, "mill_invoice")
