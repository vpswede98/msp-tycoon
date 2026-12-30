extends "res://tests/case_firm.gd"
## The month's page: what counts, and the month that closes the chapter.


func _to_25th(h: GameHost) -> Dictionary:
	var reply: Dictionary = end_day(h)
	while int(firm(h)["date"]["day"]) != 25:
		reply = end_day(h)
	return reply


func test_the_first_months() -> void:
	var h: GameHost = at("micke")
	refused(h.submit(CloseChapterCommand.new()), "NOT_CLOSED", "far too early")
	var reply: Dictionary = _to_25th(h)
	var months: Array = firm(h)["months"]
	equal(reply["months"], months, "the reply has the month that was closed")
	equal([months.size(), months[0]["month"], months[0]["day"], months[0]["in"], months[0]["out"]], [1, "February", 28, 199, 495 + 180], "February")
	var sum: int = 0
	for line: Dictionary in months[0]["lines"]:
		sum += int(line["amount"])
	equal(sum, firm(h)["money"], "every line of the book is on the page")
	equal(months[0]["lines"][0]["kind"], "start", "the start is not income")
	check((months[0]["lines"] as Array).any(func(line: Dictionary) -> bool: return str(line["text"]).contains("Bergfors") and str(line["kind"]) == "once"), "nor is the server a monthly cost")
	equal(end_day(h)["months"], [], "nothing closes on the 26th")


func test_the_month_that_closes_it() -> void:
	var h: GameHost = at("moved")
	equal(firm(h)["chapter"], {"state": "open", "day": -1, "seen": false}, "open")
	var reply: Dictionary = _to_25th(h)
	var month: Dictionary = (firm(h)["months"] as Array)[-1]
	equal(types(reply).count("chapter_closed"), 1, "closed on the first 25th: %d in, %d out" % [month["in"], month["out"]])
	equal(firm(h)["chapter"], {"state": "closed", "day": int(firm(h)["day"]), "seen": false}, "in the state")
	does(h, CloseChapterCommand.new())
	equal(firm(h)["chapter"]["seen"], true, "seen")
	does(h, CloseChapterCommand.new())
	equal(types(end_day(h)), ["night_call"], "the power goes")
	through_the_night(h)
	equal(types(_to_25th(h)).count("chapter_closed"), 0, "only once")
	month = (firm(h)["months"] as Array)[-1]
	equal([month["in"], month["out"]], [1345, 735], "a whole month with all five")


func test_what_keeps_it_open() -> void:
	var tyres: GameHost = at("ingegerd")
	for month: int in 2:
		_to_25th(tyres)
	equal(firm(tyres)["chapter"]["state"], "open", "the server is still on the tyres")
	var trouble: GameHost = at("moved")
	does(trouble, SetMachinePowerCommand.new(machine_id(trouble, "ingegerd"), false))
	_to_25th(trouble)
	equal(firm(trouble)["chapter"]["state"], "open", "Ingegerd cannot get in")
	does(trouble, SetMachinePowerCommand.new(machine_id(trouble, "ingegerd"), true))
	_to_25th(trouble)
	equal(firm(trouble)["chapter"]["state"], "closed", "the next one does it")
	var red: GameHost = at("moved")
	for customer: String in ["micke", "gittan", "tomas"]:
		does(red, SetMachinePowerCommand.new(machine_id(red, customer), false))
	_to_25th(red)
	equal((firm(red)["months"] as Array)[-1]["in"] <= (firm(red)["months"] as Array)[-1]["out"], true, "a month in the red")
	equal(firm(red)["chapter"]["state"], "open", "does not close it")


func test_a_reset_and_a_replay() -> void:
	var h: GameHost = at("closed")
	does(h, ResetCommand.new())
	equal(h.get_state(), host().get_state(), "a reset takes all of it away")
	var first: GameHost = at("zeb")
	var from: Dictionary = first.to_save()
	until_asked(first, "tomas")
	serve(first, "tomas")
	until_paid(first, "tomas")
	until_asked(first, "ingegerd")
	serve(first, "ingegerd")
	until_paid(first, "ingegerd")
	move_server(first)
	var second: GameHost = host(77)
	check(second.load_save(from), "loads")
	for entry: Dictionary in first.get_log():
		var again: NetCommand = NetCommand.from_dict(JSON.parse_string(JSON.stringify(entry)) as Dictionary)
		check(bool(second.submit(again)["ok"]), "%s is accepted again" % entry["type"])
	equal(second.to_save(), first.to_save(), "the log gives the same game")
