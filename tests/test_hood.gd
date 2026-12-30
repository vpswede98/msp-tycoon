extends "res://tests/case_office.gd"
## The drying hood: the plug, what it uses, the row for it on the 25th, and Gittan who hears it.


func _hood(h: GameHost) -> Dictionary:
	return firm(h)["office"]["hood"]


## Jocke has gone back to the garage, so nobody pulls the plug at night.
func _alone_there() -> GameHost:
	var h: GameHost = wired("foretag")
	does(h, SetInternetCommand.new("o_router", "fixed", "203.0.113.72", "255.255.255.0", "203.0.113.1"))
	ping(h, "o_pc", "stadsnat.example")
	does(h, GoCommand.new("garage"))
	does(h, GoCommand.new("office"))
	return h


func test_whose_and_where() -> void:
	var h: GameHost = offered()
	refused(h.submit(PlugHoodCommand.new(true)), "NOT_THERE", "from the garage")
	does(h, GoCommand.new("office"))
	refused(h.submit(PlugHoodCommand.new(true)), "NOT_OURS", "Gittan's room still")
	does(h, RentCommand.new())
	refused(h.submit(PlugHoodCommand.new(false)), "ALREADY_SO", "it is out")
	does(h, PlugHoodCommand.new(true))
	refused(h.submit(PlugHoodCommand.new(true)), "ALREADY_SO", "it is in")
	equal(_hood(h)["on"], true, "on")
	reloaded(h)
	does(h, PlugHoodCommand.new(false))
	equal([_hood(h)["on"], _hood(h)["cost"]], [false, 0], "a minute costs nothing")


## A month round the clock is about 700 kronor, on a row of its own.
func test_a_month() -> void:
	var h: GameHost = _alone_there()
	while int(firm(h)["date"]["day"]) != 25:
		h.submit(EndDayCommand.new(int(firm(h)["day"]) + 1))
	if str(h.get_state()["place"]["at"]) != "office":
		does(h, GoCommand.new("office"))
	does(h, PlugHoodCommand.new(true))
	var from: int = int(firm(h)["day"])
	var told: int = 0
	while int(firm(h)["day"]) == from or int(firm(h)["date"]["day"]) != 25:
		var reply: Dictionary = h.submit(EndDayCommand.new(int(firm(h)["day"]) + 1))
		check(bool(reply["ok"]), str(reply))
		told += (reply["events"] as Array).filter(func(event: Dictionary) -> bool: return str(event["type"]) == "asked_gittan").size()
	var rows: Array = (firm(h)["months"][-1]["lines"] as Array).filter(func(line: Dictionary) -> bool: return str(line["text"]).contains("drying hood"))
	equal(rows.size(), 1, "one row for it")
	var days: int = int(firm(h)["day"]) - from
	var hours: int = int(str(rows[0]["text"]).get_slice(": ", 1))
	check(absi(hours - days * 24) <= 3, "%d hours for %d days" % [hours, days])
	equal([rows[0]["amount"], rows[0]["kind"]], [-roundi(hours * 0.96), "out"], "at 800 watts")
	equal((firm(h)["clinic"]["mails"] as Array).filter(func(mail: Dictionary) -> bool: return str(mail["id"]) == "gittan_hood").size(), 1, "Gittan writes once")
	check(int(_hood(h)["hours"]) == 0 and bool(_hood(h)["on"]), "and it goes on with a new month")
	reloaded(h)


func test_the_evening_after() -> void:
	var h: GameHost = _alone_there()
	does(h, PlugHoodCommand.new(true))
	var reply: Dictionary = h.submit(EndDayCommand.new())
	equal(reply["days"], 1, "somebody has written")
	check((firm(h)["clinic"]["mails"] as Array).any(func(mail: Dictionary) -> bool: return str(mail["id"]) == "gittan_hood"), "Gittan")
	check(int(_hood(h)["hours"]) >= 22 and int(_hood(h)["hours"]) <= 25, "a day and a night: %d" % int(_hood(h)["hours"]))


## A save from before the plug.
func test_an_older_save() -> void:
	var h: GameHost = offered("foretag")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	(saved["firm"]["office"] as Dictionary).erase("hood")
	var again := GameHost.new(1)
	check(again.load_save(saved), "it loads")
	equal(again.get_state()["firm"]["office"]["hood"], {"on": false, "hours": 0, "cost": 0, "told": false}, "with the plug out")
	saved["firm"]["office"]["hood"] = {"on": "yes"}
	check(not GameHost.new(1).load_save(saved), "a broken one does not")
