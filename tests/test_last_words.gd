extends "res://tests/case_care_c2.gd"
## A job is not over in silence: whoever it was done for says so, when they can know it. And what the cards, the sums and the router's page say about
## the three papers can be understood by somebody who reads it once.

const SCHOOL_BOX := "s_box"


func mails(h: GameHost, id: String) -> int:
	return (c(h)["mails"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == id).size()


func update_the_saw(h: GameHost) -> void:
	go(h, "mill")
	does(h, InstallUpdateCommand.new("m_saw"))
	does(h, RestartPcCommand.new("m_saw"))


func to_the_next_working_day(h: GameHost) -> Dictionary:
	go(h, "garage")
	var reply: Dictionary = end_day(h)
	while not GameDate.is_working_day(int(firm(h)["day"])):
		reply = end_day(h)
	return reply


# ---------------------------------------------------------------------------
# Rolf

func test_rolf_writes_when_the_saw_has_started() -> void:
	var h: GameHost = at(5)
	update_the_saw(h)
	equal(mails(h, "rolf_box_gone"), 0, "nobody has read the last order yet")
	var reply: Dictionary = to_the_next_working_day(h)
	equal(mails(h, "rolf_box_gone"), 1, "the next morning he writes")
	var events: Array = (reply["events"] as Array).filter(func(one: Dictionary) -> bool: return str(one["type"]) == "rolf_box_gone")
	check(events.size() == 1 and CareWork.card(events[0]).contains("Rolf"), "and the card says so: " + str(reply["events"]))
	check(CareLines.mails(h.get_state()).any(func(one: Dictionary) -> bool: return str(one.get("subject", "")) == "The yellow box" and str(one["lines"]).contains("dog") and not str(one["lines"]).contains("{")), "it can be read")
	h = reloaded(h)
	for _day: int in 6:
		end_day(h)
	equal(mails(h, "rolf_box_gone"), 1, "once")


func test_rolf_who_has_been_told_does_not_write() -> void:
	var h: GameHost = at(5)
	update_the_saw(h)
	say(h, "rolf", "yellow/you_done")
	for _day: int in 6:
		to_the_next_working_day(h)
	equal(mails(h, "rolf_box_gone"), 0, "he had his answer in the office")


func test_somebody_of_ours_has_told_him_already() -> void:
	var h: GameHost = at(5, "dragan")
	var first: int = int(does(h, SendErrandCommand.new("care_mill", CareErrand.LINES["care_mill"]))["go_day"])
	while int(firm(h)["day"]) < first + 4:
		end_day(h)
	equal([paper_state(h, "care_mill"), mails(h, "rolf_box_gone")], ["done", 0], "what they tell is enough")


# ---------------------------------------------------------------------------
# Agneta

func test_agneta_sees_that_it_works() -> void:
	var h: GameHost = at(5)
	go(h, "school")
	var was: Dictionary = c(h)["school"]
	var before: Dictionary = h.get_state()
	equal(CareLines.agneta_saw({}, before), [], "nothing when somebody comes in")
	does(h, SetDhcpCommand.new(SCHOOL_BOX, true, str(was["before_first"]), str(was["before_last"])))
	let_one_ask(h)
	equal(CareLines.agneta_saw(before, h.get_state()), [], "the box still opens with the password it came with")
	before = h.get_state()
	does(h, SetPasswordCommand.new(SCHOOL_BOX))
	var line: String = " ".join(PackedStringArray(CareLines.agneta_saw(before, h.get_state())))
	check(line.contains("maths") and not line.contains("{") and line.contains(str(c(h)["values"]["next_maths"])), "she says it by herself: " + line)
	does(h, NoteSeenCommand.new(CareTalk.SAW))
	equal(CareLines.agneta_saw(before, h.get_state()), [], "once")
	var now: Dictionary = CareLines.opening(h.get_state(), "agneta", "")
	check(not str(now["lines"]).contains("Good news or bad"), "she does not ask how it went: " + str(now))
	check(str(now["lines"]).contains("What happens"), "but what she wondered: " + str(now))
	var can: Array = c(h)["lines"]["agneta"]
	check(can.has("prison/own_password") and not can.has("prison/you_done"), "and that can be answered: " + str(can))
	say(h, "agneta", "prison/own_password")
	equal(CareLines.opening(h.get_state(), "agneta", "").get("topic", ""), "papers_after", "and then it is over")
	reloaded(h)


func test_agneta_who_was_told_before_it_was_finished() -> void:
	var h: GameHost = at(5)
	go(h, "school")
	var was: Dictionary = c(h)["school"]
	does(h, SetDhcpCommand.new(SCHOOL_BOX, true, str(was["before_first"]), str(was["before_last"])))
	let_one_ask(h)
	say(h, "agneta", "prison/you_done")
	say(h, "agneta", "prison/still_open")
	var before: Dictionary = h.get_state()
	does(h, SetPasswordCommand.new(SCHOOL_BOX))
	var line: String = " ".join(PackedStringArray(CareLines.agneta_saw(before, h.get_state())))
	check(line.contains("What happens") and not line.contains("front row"), "she only asks what she asked before: " + line)


# ---------------------------------------------------------------------------
# The same words for the same thing

func _all(value: Variant) -> Array:
	if value is String:
		return [value]
	var out: Array = []
	for one: Variant in (value as Dictionary).values() if value is Dictionary else value as Array if value is Array else []:
		out.append_array(_all(one))
	return out


func test_the_door_is_called_what_its_tag_says() -> void:
	var h: GameHost = at(5)
	var tags: Dictionary = {}
	for one: String in ["out", "garage_door", "car"]:
		tags[one] = str(_find(JSON.parse_string(FileAccess.get_file_as_string("res://data/place_prompts.json")), one))
	equal(tags, {"out": "the way out", "garage_door": "the garage door", "car": "your car"}, "the tags")
	var lines: Array = _all(GuideCare.file()) + _all(GuideCareC2.file()) + _all(GuideCareC3.file())
	for place: String in ["garage", "office", "clinic", "school", "mill"]:
		var state: Dictionary = h.get_state().duplicate(true)
		state["place"]["at"] = place
		var tag: String = {"garage": "the garage door", "mill": "your car"}.get(place, "the way out")
		for line: String in lines:
			var said: String = GuideCare.by_the_door_here(state, line)
			for other: String in ["the garage door", "the way out", "your car"]:
				check(other == tag or not said.contains("lick " + other), "%s, where the tag says %s: %s" % [place, tag, said])
		for step: String in ["papers_left", "papers"]:
			var where: String = str(GuideCare.texts(state, step)["where"])
			check(where.contains(tag) or not where.contains("lick"), "%s, %s: %s" % [place, step, where])
	update_the_saw(h)
	go(h, "garage")
	var home: Dictionary = h.get_state()
	check(str(GuideCare.texts(home, "papers_left")["where"]).contains("Click the garage door and pick the next place"), str(GuideCare.texts(home, "papers_left")["where"]))


func _find(value: Variant, key: String) -> Variant:
	if value is Dictionary:
		if (value as Dictionary).get(key, null) is String and (value as Dictionary).has("garage_door"):
			return value[key]
		for one: Variant in (value as Dictionary).values():
			var found: Variant = _find(one, key)
			if found != null:
				return found
	return null


# ---------------------------------------------------------------------------
# The sums

func test_the_month_says_what_each_sum_is_for() -> void:
	var h: GameHost = at(5)
	h._sim.firm.school.contract = "each"
	check(Staff.school_fee(h._sim.firm, int(firm(h)["day"]) + 40) > 0, "the school pays")
	go(h, "garage")
	var letters: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json"))
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/days.json"))
	var said: String = ""
	for _day: int in 40:
		var reply: Dictionary = end_day(h)
		if (reply["events"] as Array).any(func(one: Dictionary) -> bool: return str(one["type"]) == "school_paid"):
			# On the day the month is added up it is in that line's sum, and is not told twice.
			if (reply["events"] as Array).any(func(one: Dictionary) -> bool: return str(one["type"]) == "month_closed"):
				check(not "\n".join(PackedStringArray(DayCard.lines(h.get_state(), reply, words, letters))).contains("Fallåsskolan, looking after"), "it is in the sum of the month")
				reply = reply.duplicate(true)
				reply["events"] = (reply["events"] as Array).filter(func(one: Dictionary) -> bool: return str(one["type"]) != "month_closed")
			said = "\n".join(PackedStringArray(DayCard.lines(h.get_state(), reply, words, letters)))
			break
	check(said.contains("Fallåsskolan, looking after the computer room in "), "what it is for: " + said)
	check(not said.contains("Fallåsskolan has paid"), "and not only that they paid")
	var month: Dictionary = {"day": 5, "month": "November", "in": 5645, "out": 3298, "lines": [{"text": "", "amount": 6150, "kind": "once", "work": "job"}]}
	var state: Dictionary = {"firm": {"day": 5, "date": {"text": "Today"}, "months": [month]}, "place": {"at": "garage"}}
	var lines: Array[String] = DayCard.lines(state, {"ok": true, "days": 1, "events": [{"type": "month_closed", "day": 5}]}, words, letters)
	check(lines[-1].contains("Besides that") and lines[-1].replace("\u00a0", " ").contains("6 150") and not lines[-1].contains("not counted"), "what came beside it: " + lines[-1])


# ---------------------------------------------------------------------------
# The password

func test_a_password_is_typed_and_judged() -> void:
	for one: Array in [["", "password_short"], ["planka", "password_short"], ["        ", "password_short"], ["password", "password_known"], ["Password1", "password_known"], ["12345678", "password_known"],
			["aaaaaaaaa", "password_known"], ["Lösenord", "password_known"], ["admin2008", "password_known"], ["Planka 3 meter 90", ""], ["elljusspar", ""], ["passwordet i nyckelskåpet", ""]]:
		equal(Router5Sheet.password_fault(one[0]), one[1], "\"%s\"" % one[0])
	for key: String in ["password_new", "password_short", "password_known", "password_slip_school", "password_kept_school", "password_slip", "password_kept"]:
		check(str(LooseSheet.page_words("router").get(key, "")) != "", "there are words for " + key)
	check(not SetPasswordCommand.new(SCHOOL_BOX).to_dict().has("word"), "what was typed is not in what is sent and written down")
