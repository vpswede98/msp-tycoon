extends "res://tests/case.gd"
## Somebody of ours takes the papers on the hooks, and the player goes home when the calendar says so. What they come back with is told on an evening
## with something else in it. tests/saves/v10_papers.json is the evening the three papers came to a firm where Zeb works.

const LINES: Dictionary = {"care_school": ["range", "password"], "care_mill": ["update", "restart", "saw_off"]}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Care.forced = -1


func _begins() -> GameHost:
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v10_papers.json")) as Dictionary), "the save loads")
	h.submit(GoCommand.new("garage"))  # the router stands there
	return h


func _papers(h: GameHost) -> Array:
	return h._sim.firm.errands.open_papers().map(func(one: Dictionary) -> String: return str(one["id"]))


func _tomas(h: GameHost) -> void:
	for one: Dictionary in (device(h, "router5")["rules"] as Array).duplicate():
		if int(one["port"]) == int(CareTalk.values(h._sim)["old_port"]) and str(one["to_ip"]) == str(Guide.machine_of(h.get_state(), "tomas")["ip"]):
			var reply: Dictionary = h.submit(RemoveRuleCommand.new("router5", int(one["id"])))
			check(bool(reply["ok"]), "his old rule goes: " + str(reply))
	check(not _papers(h).has("care_tomas"), "Tomas is done: %s" % str(_papers(h)))


## Is there anything to do or to read, other than what somebody of ours says about work that is done?
func _is_empty(h: GameHost, reply: Dictionary) -> bool:
	var types: Array = (reply["events"] as Array).filter(func(one: Dictionary) -> bool: return int(one["day"]) == int(firm(h)["day"])).map(func(one: Dictionary) -> String: return str(one["type"]))
	return Guide.is_idle(Guide.step(h.get_state())) and GuideErrands.fitting(h.get_state()).is_empty() \
			and not types.any(func(type: String) -> bool: return DayCard.MAILS.has(type) or DayCard.NEW_MAIL.has(type) or type in ["care", "zeb_rings", "month_closed", "auction_told", "auction_morning"])


func _send_one(h: GameHost) -> String:
	for id: String in LINES:
		if _papers(h).has(id) and CareErrand.sent(h._sim, id).is_empty():
			var reply: Dictionary = h.submit(SendErrandCommand.new(id, LINES[id]))
			if bool(reply["ok"]):
				return id
	return ""


## Both are sent, together or one after the other, and the player goes home as the calendar says. No evening comes that is only for hearing about it.
func test_nobody_is_called_back_to_hear_that_it_is_done() -> void:
	for together: bool in [true, false]:
		var h: GameHost = _begins()
		_tomas(h)
		var told: Array = []
		for _evening: int in 8:
			while _send_one(h) != "" and together:
				pass
			var promised: Dictionary = (firm(h)["rest"] as Dictionary).duplicate()
			var reply: Dictionary = rest(h)
			var now: String = str(firm(h)["date"]["text"])
			for event: Dictionary in reply["events"]:
				if str(event["type"]) == "staff_errand":
					told.append(event["errand"])
					check(bool(event["done"]), "%s: he did all of it: %s" % [now, event["said"]])
					check(str(event["said"]) != "", "and says so")
			check(not _is_empty(h, reply), "%s: an evening with nothing in it but %s" % [now, str((reply["events"] as Array).map(func(one: Dictionary) -> String: return str(one["type"])))])
			if bool(promised["known"]):
				check(int(firm(h)["day"]) <= int(promised["day"]), "%s: not later than the calendar said" % now)
			if told.size() == 2:
				break
		equal(told.size(), 2, "both have been told, sent %s" % ("together" if together else "one after the other"))


## What he could not do is the player's again, and that is told the evening it is known.
func test_what_he_could_not_do_brings_the_player_back() -> void:
	var h: GameHost = _begins()
	_tomas(h)
	var day: int = int(h.submit(SendErrandCommand.new("care_school", ["range"]))["go_day"])
	for _evening: int in 4:
		var reply: Dictionary = rest(h)
		for event: Dictionary in reply["events"]:
			if str(event["type"]) == "staff_errand":
				equal([bool(event["done"]), bool(event["needs_player"]), int(firm(h)["day"])], [false, true, day], "the password is still to be set")
				return
	check(false, "he never went")


## The day he is out stands in the calendar all the same, and nobody is brought back for it.
func test_the_calendar_still_has_his_day() -> void:
	var h: GameHost = _begins()
	_tomas(h)
	var day: int = int(h.submit(SendErrandCommand.new("care_school", LINES["care_school"]))["go_day"])
	h.submit(SendErrandCommand.new("care_mill", LINES["care_mill"]))
	check((load("res://ui/sheets/calendar_sheet.gd") as GDScript).call("notes_of", firm(h)).has(day), "the school is in the calendar on %s" % GameDate.of(day)["text"])
	if h._sim.firm.auction.state == Auction.TOLD:
		h.submit(AnswerAuctionCommand.new(true))  # Jocke has asked about the auction the same evening
	var home: Dictionary = firm(h)["rest"]
	check(int(home["day"]) != day, "and it is no evening of its own: %s" % str(home))
