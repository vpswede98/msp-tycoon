extends "res://tests/case_care_c2.gd"
## The rest of the computers: the plan that runs by itself, and the papers that somebody of ours takes.


func state_of(h: GameHost, id: String) -> String:
	for one: Dictionary in c(h)["updates"]:
		if str(one["device"]) == id:
			return str(one["state"])
	return ""


func day_of(h: GameHost, id: String) -> int:
	for one: Dictionary in c(h)["updates"]:
		if str(one["device"]) == id:
			return int(one["day"])
	return -1


func plan(h: GameHost, places: Array, at_hour: String, day: int = -1) -> void:
	does(h, PlanUpdatesCommand.new(places, day if day >= 0 else int(firm(h)["day"]) + 1, at_hour))


## Until the plan has run. Returns the event.
func ran(h: GameHost) -> Dictionary:
	var sites: Array = (c(h)["plan"]["sites"] as Array).duplicate()
	for _day: int in 6:
		for event: Dictionary in end_day(h)["events"]:
			if str(event["type"]) == "updates_ran":
				equal(bool(event["needs_player"]), sites.any(func(place: String) -> bool: return not UpdatePlan.left_at(h._sim, place).is_empty()), "the player is called back when something is left to do, and only then")
				return event
	check(false, "it never ran")
	return {}


func test_what_cannot_be_planned() -> void:
	var h: GameHost = at("rest")
	var day: int = int(firm(h)["day"])
	for one: Array in [[[], day + 1, "02:00", "BAD_VALUE", "sites"], [["clinic"], day + 1, "02:00", "BAD_VALUE", "sites"], [["mill", "mill"], day + 1, "02:00", "BAD_VALUE", "sites"],
			[["mill"], day, "02:00", "BAD_DAY", "day"], [["mill"], day + 31, "02:00", "BAD_DAY", "day"], [["mill"], day + 1, "03:00", "BAD_VALUE", "at"]]:
		refused(h.submit(PlanUpdatesCommand.new(one[0], one[1], one[2])), one[3], str(one), one[4])
	equal(c(h)["plan"], {}, "nothing is planned")


func test_a_plan_does_the_sawmill() -> void:
	var h: GameHost = at("rest")
	equal([state_of(h, "m_pc"), state_of(h, "m_saw"), state_of(h, "pc1")], ["none", "older", "not_checked"], "before: the saw house has October's, and not this one")
	plan(h, ["mill", "ours"], "02:00")
	h = reloaded(h)
	ran(h)
	equal([state_of(h, "m_pc"), state_of(h, "m_saw"), state_of(h, "pc1")], ["done", "done", "done"], "after")
	equal([c(h)["plan"], paper_state(h, "rest_mill")], [{}, "done"], "Rolf's paper is done")
	check(not MillWork.off(h._sim).is_empty(), "and the saw house gets no orders")
	reloaded(h)


func test_the_computer_room_is_off_at_night() -> void:
	var h: GameHost = at("rest")
	plan(h, ["school"], "02:00")
	ran(h)
	equal(state_of(h, "s_pc01"), "off", "nobody had left them on")
	equal(paper_state(h, "rest_school"), "open", "so there is more to do")
	refused(h.submit(PlanUpdatesCommand.new(["mill"], int(firm(h)["day"]), "02:00")), "BAD_DAY", "today", "day")
	reloaded(h)


## Those that were off and those that got it were tried on one and the same day, and the list says so.
func test_the_list_has_the_day_it_was_tried() -> void:
	for hour: String in ["02:00", "17:00"]:
		var h: GameHost = at("rest")
		go(h, "mill")
		unplug(h, "m_router/wan")
		go(h, "garage")
		var day: int = int(firm(h)["day"]) + 1
		plan(h, ["mill", "school", "ours"], hour, day)
		ran(h)
		equal([state_of(h, "s_pc01"), state_of(h, "m_pc"), state_of(h, "pc1")], ["off", "no_way_out", "done"], "how it went at " + hour)
		equal([day_of(h, "s_pc01"), day_of(h, "m_pc"), day_of(h, "pc1")], [day, day, day], "all on the day it was planned for, at " + hour)


func test_agneta_leaves_them_on() -> void:
	var h: GameHost = at("rest")
	go(h, "school")
	say(h, "agneta", "rest/leave_on")
	go(h, "garage")
	plan(h, ["school"], "02:00")
	ran(h)
	equal([state_of(h, "s_pc01"), state_of(h, "s_pc16"), state_of(h, "s_office")], ["done", "done", "done"], "all of them")
	equal(paper_state(h, "rest_school"), "done", "and the paper is done")


## The office is locked, so nobody who does the school by hand gets to the last computer without Agneta.
func test_the_office_is_updated_by_agneta() -> void:
	var h: GameHost = at("rest")
	go(h, "school")
	refused(h.submit(CareSayCommand.new("agneta", "rest/office")), "UNKNOWN_LINE", "not while there is more to do in the room", "line")
	for id: String in UpdatePlan.at_place(h._sim, "school"):
		if id != CareTalk.SCHOOL_OFFICE:
			patch_up(h, id)
	settled(h)
	equal([UpdatePlan.left_at(h._sim, "school"), paper_state(h, "rest_school")], [["s_office"], "open"], "one is left")
	equal([GuideCare.step(h.get_state()), GuideCare.targets(h.get_state(), "rest_here")], ["rest_here", {"kind": "person", "who": "agneta"}], "and the card says who has the key")
	check(CareLines.choices(h.get_state(), "agneta").any(func(one: Dictionary) -> bool: return str(one["id"]) == "rest/office"), "she can be asked")
	say(h, "agneta", "rest/office")
	equal([state_of(h, "s_office"), paper_state(h, "rest_school")], ["done", "done"], "she did it")
	equal(Array(CareTalk.lines(h._sim, "agneta")), [], "and there is nothing more to ask")
	reloaded(h)


func test_without_the_internet() -> void:
	var h: GameHost = at("rest")
	go(h, "mill")
	unplug(h, "m_router/wan")
	go(h, "garage")
	plan(h, ["mill"], "02:00")
	ran(h)
	equal([state_of(h, "m_pc"), device(h, "m_pc")["patch"]], ["no_way_out", 0], "it could not be fetched")


# ---------------------------------------------------------------------------
# Zeb with a paper

## Zeb works for us and has been through the summer's calls.
func with_zeb(deal: String = "both", evening: Variant = "rest") -> GameHost:
	var h: GameHost = at(evening)
	Zeb.forced = 1
	ZebDays.forced = 1
	var zeb: Zeb = h._sim.firm.zeb
	zeb.stage = Zeb.WORKS
	zeb.deal = deal
	zeb.ring_day = -1
	zeb.done = Zeb.summer().map(func(id: String) -> Dictionary: return {"id": id, "day": 1, "halves": 1, "billed": 1, "amount": 1, "parts": 0, "told": {}, "tries": 0, "blind": false})
	return h


## A name that is missing leaves a sentence without its first word: "is taking care of it". Found by a player, in the autumn's papers.
func test_the_card_says_who_has_the_paper() -> void:
	var h: GameHost = with_zeb("both", 5)
	does(h, SendErrandCommand.new("care_school", ["range", "password"]))
	for id: String in ["care_mill", "care_tomas"]:
		h._sim.firm.errands.paper(id)["state"] = Errands.DONE
	Care.look(h._sim)
	h._rest = {}
	for place: String in ["garage", "office"]:
		go(h, place)
		var texts: Dictionary = GuideCare.texts(h.get_state(), "papers_sent")
		check(str(texts["task"]).begins_with("Zeb "), "the card names him: " + str(texts["task"]))
		for key: String in ["say", "ask", "where"]:
			check(str(texts[key]).contains("Zeb"), "%s names him: %s" % [key, texts[key]])
			_is_whole(str(texts[key]), key)


func _is_whole(text: String, label: String) -> void:
	check(not text.contains("  "), "%s: a word is missing: %s" % [label, text])
	for sentence: String in text.split(". ", false):
		check(sentence.left(1) != sentence.left(1).to_lower() or sentence.left(1).to_upper() == sentence.left(1), "%s: a sentence without its first word: %s" % [label, sentence])


func told(h: GameHost, errand: String) -> Array:
	return ((h._sim.firm.errands.paper(errand).get("tells", {}) as Dictionary).get("said", []) as Array).map(func(one: Dictionary) -> String: return str(one["id"]))


## Only the errands, and not the rest of a day: how Zeb's own calls come is another test's.
func send(h: GameHost, errand: String, lines: Array) -> Dictionary:
	var day: int = int(does(h, SendErrandCommand.new(errand, lines))["go_day"])
	h._sim.firm.day = day
	var clock: int = h._sim.firm.clock
	var events: Array[Dictionary] = CareErrand.new_day(h._sim)
	equal(events.size(), 1, "he goes")
	equal(h._sim.firm.clock, clock, "the evening is the player's own")
	check(not h._sim.people.has("zeb"), "and he has gone home")
	equal(h._sim.who, NetworkSim.PLAYER, "the player is the player")
	if events.is_empty():
		return {}
	check(str(events[0]["said"]) != "" and not str(events[0]["said"]).contains("{"), "he tells: %s" % events[0]["said"])
	return events[0]


func test_zeb_is_the_one_who_goes() -> void:
	var h: GameHost = with_zeb()
	equal(CareErrand.goer(h._sim), {"who": "zeb", "kind": "zeb", "called": "Zeb"}, "he goes")
	Care.forced_c2 = 0
	equal(CareErrand.goer(h._sim), {}, "not while it is off")
	refused(h.submit(SendErrandCommand.new("rest_mill", ["update_rest"])), "NOBODY", "and nobody else works here")


func test_zeb_at_the_sawmill() -> void:
	var all: Array = ["update_rest", "restart_rest", "let_in", "saw_off", "try_after"]
	# [the lines, what he tells, whether the paper is done, whether the orders come]
	for one: Array in [[all, ["rest_let_in", "rest_done", "rest_tried"], true, true],
			[["update_rest", "restart_rest", "saw_off", "try_after"], ["rest_done", "rest_tried_fails"], true, false],
			[["update_rest", "restart_rest", "let_in"], ["rest_let_in", "mill_saw_on", "rest_done", "rest_not_tried"], false, true],
			[["update_rest", "saw_off"], ["rest_no_restart", "rest_not_tried"], false, true]]:
		var h: GameHost = with_zeb()
		send(h, "rest_mill", one[0])
		equal(told(h, "rest_mill"), one[1], "with %s" % str(one[0]))
		equal(h._sim.firm.errands.paper("rest_mill")["state"] == Errands.DONE, one[2], "the paper with %s" % str(one[0]))
		equal(MillWork.off(h._sim).is_empty(), one[3], "the orders with %s: %s" % [str(one[0]), str(MillWork.off(h._sim))])


func test_zeb_at_the_school_goes_home_in_time() -> void:
	var h: GameHost = with_zeb()
	var event: Dictionary = send(h, "rest_school", ["update_rest", "restart_rest", "try_after"])
	var left: int = UpdatePlan.left_at(h._sim, "school").size()
	equal(told(h, "rest_school").has("rest_left"), left > 0, "he says so when he did not get through them: %d left" % left)
	check(int(event["at"]) <= GameDate.minutes_of("20:30") + 5, "he is not there at night: %s" % GameDate.time_text(int(event["at"])))
	equal(h._sim.firm.zeb.papers.size(), 1, "it is written down for the 25th")
	check(h._sim.firm.zeb.owed.is_empty(), "and nobody pays for it twice")


func test_one_paper_a_month_for_his_server_alone() -> void:
	var h: GameHost = with_zeb("free")
	var first: int = int(does(h, SendErrandCommand.new("rest_mill", ["update_rest"]))["go_day"])
	var second: int = CareErrand.go_day(h._sim, "rest_school")
	check(second > first and [GameDate.of(first)["month"], GameDate.of(first)["year"]] != [GameDate.of(second)["month"], GameDate.of(second)["year"]], "the next one is another month: %d and %d" % [first, second])
	var facts: Dictionary = CareErrand.goer_facts(h._sim)
	check(facts.has("day") and str(facts.get("why", "")) != "", "and it says when, and why: %s" % str(facts))


func test_he_said_no() -> void:
	var h: GameHost = at("rest")
	equal(CareErrand.goer_facts(h._sim), {}, "nobody goes")
	refused(h.submit(SendErrandCommand.new("rest_mill", ["update_rest"])), "NOBODY", "nobody to send")
	plan(h, ["mill"], "02:00")
	ran(h)
	equal(paper_state(h, "rest_mill"), "done", "the plan does it all the same")


## The office sent everybody to the garage, also those who had just come from there, and there they were told to go to the clinic.
func test_the_office_knows_what_was_said_in_the_garage() -> void:
	var h: GameHost = at(Care.FIX)
	equal(Guide.step(h.get_state()), "fix_go", "the evening begins in the garage")
	go(h, "office")
	var there: Dictionary = h.get_state()
	equal(Guide.step(there), "waits_elsewhere", "nothing to do in the office")
	equal(GuideSites.targets(there, "waits_elsewhere"), {"kind": "map", "place": "clinic"}, "the map shows the clinic")
	for part: String in ["where", "ask", "say"]:
		var line: String = SiteLines.step(there, {}, "waits_elsewhere", part)
		check(line.contains("clinic") and not line.contains("garage") and not line.contains("{"), "%s: %s" % [part, line])
	# Who begins the evening in the office has not heard it yet.
	there["firm"]["clinic"]["trips"] = (there["firm"]["clinic"]["trips"] as Array).filter(func(trip: Dictionary) -> bool: return int(trip["day"]) != int(there["firm"]["day"]))
	equal(GuideSites.targets(there, "waits_elsewhere"), {"kind": "map", "place": "garage"}, "then it is the garage first")
	check(SiteLines.step(there, {}, "waits_elsewhere", "where").contains("something to show you in the garage"), SiteLines.step(there, {}, "waits_elsewhere", "where"))
