extends "res://tests/case_office.gd"
## The evening that comes before the one the calendar named, and what Micke gets when nobody wakes him.


func _card(h: GameHost, reply: Dictionary) -> Array[String]:
	var letters: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json"))
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/days.json"))
	return DayCard.lines(h.get_state(), reply, words, letters)


func _mail_ids(h: GameHost) -> Array:
	return (firm(h)["clinic"]["mails"] as Array).map(func(mail: Dictionary) -> String: return str(mail["id"]))


## The hood is left on, the calendar says 25 June, and Gittan writes the next day.
func test_gittan_writes_before_the_day_named() -> void:
	var h: GameHost = window_painted()
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("gittan"))
	h._sim.firm.customers.of("tomas")["wish_day"] = -1  # his move is over in this story, so every day that is waited for is known
	h.submit(SetLightCommand.new(true))
	var until: Dictionary = firm(h)["rest"]
	check(int(until["day"]) > int(firm(h)["day"]) + 1 and bool(until["known"]), "the button names a later day: " + str(until))
	does(h, PlugHoodCommand.new(true))
	var reply: Dictionary = does(h, EndDayCommand.new())
	equal(int(reply["days"]), 1, "the next evening")
	var lines: Array[String] = _card(h, reply)
	check(lines[1].contains(str(until["text"])) and lines[1].contains("Gittan has written"), "the day that was named, and why it is not that day: " + str(lines))
	equal(lines.filter(func(line: String) -> bool: return line.contains("Gittan")).size(), 1, "said once: " + str(lines))
	# In the office, where the calendar is, the mail is on the PC at the desk.
	var state: Dictionary = h.get_state()
	equal(place_of(h), "office", "the evening begins there")
	var step: String = Guide.step(state)
	check(Guide.is_idle(step), step)
	for key: String in ["say", "ask", "where", "task"]:
		check(SiteLines.with_mail(state, step, key, SiteLines.step(state, {}, step, key), "Gittan").contains("mail from Gittan"), "%s names the mail" % key)
	check(SiteLines.with_mail(state, step, "where", SiteLines.step(state, {}, step, "where"), "Gittan").begins_with("There is a mail"), "and it comes before going home")
	reply = does(h, EndDayCommand.new())
	if not reply.has("promised"):
		check(not "\n".join(_card(h, reply)).contains("You were going to"), "who comes on the day named hears nothing of it: " + str(_card(h, reply)))
	OutWork.forced = -1


## Whoever goes home from the office and wakes in the garage is told that first.
func test_where_the_evening_begins() -> void:
	var h: GameHost = window_painted()
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("gittan"))
	for i: int in 20:
		if place_of(h) != "office":
			does(h, GoCommand.new("office"))
		var reply: Dictionary = does(h, EndDayCommand.new())
		if place_of(h) == "garage":
			check(_card(h, reply).slice(1, 3).any(func(line: String) -> bool: return line.contains("You start in the garage today")), "near the top: " + str(_card(h, reply)))
			OutWork.forced = -1
			return
	check(false, "the month's page calls to the garage")


func _seated() -> GameHost:
	var h: GameHost = micke_comes()
	_reach_server(h)
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("micke"))
	does(h, TalkCommand.new("micke"))
	does(h, TalkCommand.new("micke"))
	return h


func test_nobody_wakes_him() -> void:
	for hood: bool in [true, false]:
		var h: GameHost = _seated()
		if hood:
			does(h, PlugHoodCommand.new(true))
		check(SiteLines.step(h.get_state(), {}, "stage_end", "where").contains("woken"), "the card says what he asked for")
		var reply: Dictionary = does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
		equal(_mail_ids(h).has("micke_hood"), hood, "he slept warm")
		equal(_mail_ids(h).has("micke_chair"), not hood, "he slept cold")
		equal([_mail_ids(h).has("gittan_hood_micke"), _mail_ids(h).has("gittan_hood")], [hood, false], "she writes about what she saw")
		check("\n".join(_card(h, reply)).contains("Micke"), "the card says that he has written: " + str(_card(h, reply)))
		for mail: Dictionary in SiteMail.mails(h.get_state()):
			if str(mail["id"]).begins_with("micke_"):
				check(str(mail["from"]) == "Micke Sandin" and bool(mail["unread"]), str(mail))
		reloaded(h)
		end_day(h)
		equal(_mail_ids(h).filter(func(id: String) -> bool: return id.begins_with("micke_")).size(), 1, "once")
	OutWork.forced = -1


func test_he_is_woken() -> void:
	var h: GameHost = _seated()
	does(h, PlugHoodCommand.new(true))
	does(h, TalkCommand.new("micke", "wake"))
	check(not SiteTalk.present(h.get_state()).has("micke"), "he goes home")
	refused(h.submit(TalkCommand.new("micke", "wake")), "NOBODY", "nobody to wake", "who")
	equal(Guide.step(h.get_state()), "stage_end", "and that was the evening")
	for key: String in ["ask", "task", "where"]:
		var line: String = SiteLines.step(h.get_state(), {}, "stage_end", key)
		check(line != "" and not line.contains("sitting") and not line.contains("woken"), line)
	reloaded(h)
	does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
	equal([_mail_ids(h).has("micke_hood"), _mail_ids(h).has("micke_chair"), _mail_ids(h).has("gittan_hood")], [false, false, true], "he has nothing to write about, and Gittan has")
	OutWork.forced = -1
