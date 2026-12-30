extends "res://tests/case_care_c2.gd"
## The days from the three papers to the Monday after the night: when each evening comes, what is billed, and that nothing of it begins while it is off.


func test_the_evenings_come_in_order() -> void:
	var last: int = -1
	for evening: String in LATER:
		var h: GameHost = at(evening)
		equal(care_of(h).stage, evening, "it has come")
		check(h._sim.firm.day > last, evening + " comes after the one before it")
		check(not GameDate.is_holiday(h._sim.firm.day), evening + " is no holiday")
		last = h._sim.firm.day
		reloaded(h)


func test_the_weekdays() -> void:
	check(GameDate.weekday_of(at("fix")._sim.firm.day) <= 3, "the update from Monday to Thursday")
	var h: GameHost = at("night")
	equal(GameDate.weekday_of(h._sim.firm.day), 4, "the night on a Friday")
	check(h._sim.firm.day >= GameDate.day_of(2008, 10, 31), "and not before 31 October")
	equal(GameDate.weekday_of(at("monday")._sim.firm.day), 0, "the clinic opens on a Monday")


## A screen player came home to an evening with nothing in it, looked for what to do, and only then went home to the call.
func test_no_empty_evening_before_the_call() -> void:
	var h: GameHost = at("rest")
	finish_rest(h)
	go(h, "garage")
	# No invoice lies there to be written, so there is nothing at all to do on that Friday.
	for due: Dictionary in (c(h)["due"] as Array).duplicate():
		does(h, InvoiceCareCommand.new(str(due["kind"])))
	var out: Dictionary = {}
	for _day: int in 12:
		out = does(h, EndDayCommand.new())  # the way home on the calendar, to the next evening with something in it
		if not night(h).is_empty():
			break
		var state: Dictionary = h.get_state()
		check(not Guide.is_idle(Guide.step(state)) or not GuideErrands.fitting(state).is_empty(), "%s has something in it: %s" % [firm(h)["date"]["text"], Guide.step(state)])
		if Care.next_stage(h._sim.firm) == "monday":
			break
	equal(str(night(h).get("state", "")), NightGuest.RANG, "somebody calls")
	equal([str((out["events"] as Array)[-1]["type"]), GameDate.weekday_of(h._sim.firm.day)], ["night_phone", 4], "on the Friday, last of all that happened")
	check(int(out["days"]) > 0, "and the way there is one step: %s" % str(out["days"]))
	equal(Guide.step(h.get_state()), "night_phone", "the phone comes first")
	reloaded(h)


func test_nothing_comes_while_it_is_off() -> void:
	var h: GameHost = at(5)
	finish_papers(h)
	Care.forced_c2 = 0
	equal([Care.next_stage(h._sim.firm), Care.next_day(h._sim.firm)], ["", -1], "there is no next evening")
	for _day: int in 12:
		end_day(h)
	equal([c(h)["stage"], c(h)["updates"], c(h)["night"], c(h)["goer"]], ["papers", [], {}, {}], "nothing of it shows")
	# The save goes on by itself when it is switched on.
	h = reloaded(h)
	Care.forced_c2 = 1
	come_to(h, "fix")


func test_no_month_is_empty() -> void:
	for evening: String in LATER.slice(0, 3):
		var h: GameHost = at(evening)
		var next: Dictionary = h._sim.firm.needed()
		check(int(next.get("day", -1)) > h._sim.firm.day and int(next["day"]) <= h._sim.firm.day + 31, "after %s: %s" % [evening, str(next)])


func test_the_papers_hang_from_the_evening_they_come() -> void:
	var h: GameHost = at("rest")
	equal([paper_state(h, "rest_mill"), paper_state(h, "rest_school")], ["open", "open"], "both")
	finish_rest(h)
	var owed: Array = (firm(h)["errands"]["owed"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]).begins_with("rest_"))
	equal(owed.map(func(one: Dictionary) -> int: return int(one["amount"])), [600, 1800], "what they pay, once each")


func test_the_bill_for_the_night() -> void:
	for one: Array in [["visit", 7425], ["month", 0]]:
		var h: GameHost = at("monday")
		h._sim.firm.clinic.contract = one[0]
		Care.look(h._sim)
		var due: Array = (c(h)["due"] as Array).filter(func(what: Dictionary) -> bool: return str(what["kind"]) == "night")
		equal(due.map(func(what: Dictionary) -> int: return int(what["amount"])), [int(one[1])] if int(one[1]) > 0 else [], "with a contract by the %s" % one[0])
		if int(one[1]) > 0:
			go(h, "garage")
			equal(does(h, InvoiceCareCommand.new("night"))["amount"], one[1], "it is sent")
			refused(h.submit(InvoiceCareCommand.new("night")), "NOTHING_TO_INVOICE", "twice", "kind")
			reloaded(h)


func test_eva_ends_the_monday() -> void:
	for answer: String in ["mail", "anybody", "reach"]:
		var h: GameHost = at("monday")
		if str(h.get_state()["place"]["at"]) != "clinic":
			go(h, "clinic")
		check(not care_of(h).is_done("monday"), "before she has asked")
		say(h, "eva", "monday/" + answer)
		check(care_of(h).is_done("monday"), "after " + answer)


## The player does nothing more than to stop it, goes home, and is not needed before Monday.
func test_the_others_do_the_rest() -> void:
	var h: GameHost = at("monday")
	equal([night(h)["records"], ill(h), night(h)["off"]], [NightGuest.BACK, [], []], "the records are back and everything is on")
	check(NightGuest.is_clinic_working(h._sim), "and it works: %s" % str(OutWork.works(h._sim)))
	var after: Dictionary = c(h)["night"]
	equal(after["state"], "", "the night is not on any more")
	check(str(after["outcome"]) in ["friday", "days", "old"], "and it is known what is left: " + str(after["outcome"]))


## They say good morning and the first patients have not come, so it is morning on the clock too: also the day after, when nobody went on the Monday.
func test_the_monday_is_a_morning() -> void:
	var h: GameHost = at("monday")
	var evening: int = h._sim.firm.evening()
	equal(int(firm(h)["clock"]), 420, "seven at home")
	equal(GuideCare.variants(h.get_state(), "care_go"), ["morning"] as Array[String], "and nobody says this evening")
	check(not str(GuideCare.texts(h.get_state(), "care_go")["say"]).contains("evening"), "not in what is said either")
	reloaded(h)
	end_day(h)
	equal(int(firm(h)["clock"]), 420, "the Tuesday begins as early, for whoever has not been there")
	go(h, "clinic")
	equal(int(firm(h)["clock"]), 435, "a quarter past seven at the clinic")
	go(h, "garage")
	check(int(firm(h)["clock"]) < 720, "back before anybody has been answered it is still morning")
	go(h, "clinic")
	say(h, "eva", "monday/mail")
	check(int(firm(h)["clock"]) < 720, "and it is while they talk")
	go(h, "garage")
	check(int(firm(h)["clock"]) >= evening, "after a day at work it is evening")
	end_day(h)
	equal(int(firm(h)["clock"]), evening, "and the next day is like any other")


## Birgitta tells what is left of the records. Nobody asks her then to do without the network.
func test_nobody_asks_for_a_pause_on_the_monday() -> void:
	var h: GameHost = at("monday")
	go(h, "clinic")
	var asks: Callable = func() -> bool: return PlaceTalk.choices(h.get_state(), "birgitta").any(func(one: Dictionary) -> bool: return str(one["id"]) == "pause")
	check(not asks.call(), "not while she tells")
	say(h, "eva", "monday/mail")
	check(asks.call(), "afterwards it can be asked as always")
