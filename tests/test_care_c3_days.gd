extends "res://tests/case_care_c3.gd"
## The days of the two evenings after the Monday, the plug that made room for something else, and both ways it can end.

## The Monday done, the lamp, the end of the week, and the morning they call when no lamp shows the clinic.
## The lamp comes on the Monday itself when that has room for it. This is the day it comes at the latest: together with the petrol station when that is near.
const ROWS: Array = [["2008-11-03", "2008-11-18", "2008-11-28", "2008-12-01"], ["2008-11-10", "2008-11-18", "2008-11-28", "2008-12-01"], ["2008-11-17", "2008-11-18", "2008-11-28", "2008-12-01"],
		["2008-11-24", "2008-11-25", "2008-12-05", "2008-12-08"], ["2008-12-01", "2008-12-02", "2008-12-12", "2008-12-15"],
		["2008-12-08", "2008-12-09", "2008-12-19", "2008-12-22"], ["2008-12-15", "2008-12-16", "2009-01-02", "2009-01-05"]]
const EXAM := "2008-12-09"
const FORM := "2008-12-19"


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Zeb.autumn_forced = -1
		ZebAlone.forced = -1
		ZebSame.forced = -1
		ZebAway.forced = -1


func _date(day: int) -> String:
	var date: Dictionary = GameDate.of(day)
	return "%d-%02d-%02d" % [date["year"], date["month"], date["day"]]


## A firm where Zeb works and has been to everybody but Kent Berg, on the evening the Monday was done.
func _with_zeb(monday: int) -> GameHost:
	var h: GameHost = at("monday")
	Zeb.forced = 1
	Zeb.autumn_forced = 1
	ZebDays.forced = 1
	ZebAlone.forced = 1
	ZebSame.forced = 1
	ZebAway.forced = 1
	var firm_now: Firm = h._sim.firm
	firm_now.day = monday
	firm_now.care.day = monday
	firm_now.care.done[Care.MONDAY] = monday
	firm_now.zeb.stage = Zeb.WORKS
	firm_now.zeb.call = {}
	firm_now.zeb.boy = {}
	firm_now.zeb.form = {}
	firm_now.zeb.done = Zeb.order().filter(func(id: String) -> bool: return id != ZebSame.ID).map(func(id: String) -> Dictionary: return {"id": id, "day": GameDate.day_of(2008, 10, 1)})
	firm_now.zeb.ring_day = ZebSame.fitting_day(firm_now, monday + 1)
	firm_now.lines[ZebAway._customer()] = {"state": "active", "ip": "203.0.113.92"}
	return h


func test_every_row_of_the_calendar() -> void:
	for row: Array in ROWS:
		var firm_now: Firm = _with_zeb(Zeb.day_named(row[0]))._sim.firm
		var mack: int = firm_now.zeb.ring_day
		var lamp: int = Care.next_day(firm_now)
		equal(_date(lamp), row[1], "the Monday done %s: the lamp" % row[0])
		firm_now.day = lamp
		firm_now.care.stage = Care.LAMP
		firm_now.care.day = lamp
		firm_now.care.lamp = Care.blank_lamp()
		firm_now.care.done[Care.LAMP] = lamp
		if mack < lamp:
			firm_now.zeb.done.append({"id": ZebSame.ID, "day": mack})
			firm_now.zeb.ring_day = -1
		if lamp > Zeb.day_named(EXAM):
			firm_now.zeb.boy = {"state": ZebAway.DONE, "day": Zeb.day_named(EXAM)}
		if lamp > Zeb.day_named(FORM):
			firm_now.zeb.form = {"state": ZebAway.DONE, "day": Zeb.day_named(FORM)}
		equal(_date(Care.next_day(firm_now)), row[3], "the Monday done %s, and no lamp shows the clinic" % row[0])
		equal(Care.waiting(firm_now)[0]["text"], Care.NEW_WEEK, "what the calendar calls it")
		firm_now.care.lamp["sees"] = true
		var watched: int = Care.next_day(firm_now)
		equal(_date(watched), row[2], "the Monday done %s: the end of the week" % row[0])
		check(watched - lamp >= 7, "the Monday done %s: the lamp hangs there for a week first" % row[0])


func test_the_evening_and_the_calendar_agree() -> void:
	var h: GameHost = _with_zeb(Zeb.day_named("2008-12-01"))
	var firm_now: Firm = h._sim.firm
	var lamp: int = Care.next_day(firm_now)
	for day: int in range(firm_now.day + 1, lamp + 1):
		firm_now.day = day
		if day > Zeb.day_named(EXAM):
			# Every morning goes through ZebAway.new_day(), so by now Lars-Åke has called on the day of the exam.
			firm_now.zeb.boy = {"state": ZebAway.DONE, "day": Zeb.day_named(EXAM)}
		equal(Care.is_day_for(firm_now, Care.LAMP), day == lamp, "%s" % _date(day))


## His exam has been told two weeks ahead, and the lamp can be left alone for as long as anybody likes.
func test_the_lamp_does_not_hold_lars_ake_back() -> void:
	var h: GameHost = _with_zeb(Zeb.day_named("2008-11-24"))
	var firm_now: Firm = h._sim.firm
	firm_now.zeb.ring_day = -1
	firm_now.day = Zeb.day_named(EXAM)
	firm_now.care.stage = Care.LAMP
	firm_now.care.lamp = Care.blank_lamp()
	equal([ZebAway._is_taken(h._sim), Zeb.is_held_back(h._sim)], [false, true], "he calls, and Zeb's ordinary calls wait")
	equal(ZebAway.dated_days(firm_now)[0], firm_now.day, "that day is spoken for")
	firm_now.day -= 1
	check(ZebAway.waiting(firm_now).any(func(one: Dictionary) -> bool: return int(one["day"]) == Zeb.day_named(EXAM)), "and the calendar keeps it")
	firm_now.day += 1
	firm_now.care.stage = Care.WATCHED
	check(ZebAway._is_taken(h._sim), "the last evening comes first, as the others do")


func test_something_is_on_its_way_while_it_is_open() -> void:
	for evening: String in ["lamp", "watched"]:
		var firm_now: Firm = at(evening)._sim.firm
		equal(Care.waiting(firm_now)[0], {"day": firm_now.day + 1, "text": Care.LAMP_WAITS, "told": true}, evening)


# ---------------------------------------------------------------------------
# A lamp turns red

## Say what there is to say until whoever answers has no more.
func _talk(h: GameHost, lines: Callable, command: Callable) -> void:
	for _turn: int in 12:
		var left: Array = lines.call()
		if left.is_empty():
			break
		for line: String in left:
			if bool(does(h, command.call(line)).get("ends", false)):
				return
	check(false, "the call never ends")


func call_clinic(h: GameHost) -> void:
	_talk(h, func() -> Array: return CareTalk.clinic_lines(h._sim), func(line: String) -> NetCommand: return CallClinicCommand.new(line))


func _state(h: GameHost, id: int) -> String:
	return str((c(h)["watches"] as Array).filter(func(one: Dictionary) -> bool: return int(one["id"]) == id)[0]["state"])


func test_the_lamp_turns_red() -> void:
	var h: GameHost = at("watched")
	equal(GameDate.weekday_of(h._sim.firm.day), 4, "on a Friday")
	check(Care.has_plug_out(h._sim.firm) and not h._sim.has_power(str(care_of(h).lamp["off"])), "the plug is out")
	equal([_state(h, 1), c(h)["lamp"]["seen"]["1"]], ["no", "ok"], "it is red, and was green before")
	for secret: String in ["off", "off_day", "off_at"]:
		check(not (c(h)["lamp"] as Dictionary).has(secret), "nobody is told of " + secret)
	refused(h.submit(CallClinicCommand.new("")), "NOT_NOW", "from the garage")
	refused(h.submit(HangLampCommand.new()), "NOT_NOW", "nor is the lamp here")
	reloaded(h)
	go(h, "office")
	refused(h.submit(HangLampCommand.new()), "ALREADY", "it hangs")
	refused(h.submit(CallClinicCommand.new("nonsense")), "UNKNOWN_LINE", "what nobody says", "line")
	equal(c(h)["lamp"]["rings_out"], true, "there is somebody to call")
	does(h, CallClinicCommand.new(""))
	check(Care.has_plug_out(h._sim.firm), "to call is not to have talked")


func test_the_plug_goes_back() -> void:
	for is_kept: bool in [true, false]:
		var h: GameHost = at("watched")
		var id: String = str(care_of(h).lamp["off"])
		var box: NetworkSim.SimDevice = h._sim.dev(id)
		if is_kept:
			Sites.keep_settings(box)
		else:
			box.kept = {}
		var before: Dictionary = Sites.settings(box).duplicate(true)
		var fresh: Dictionary = Sites.after_restart(h._sim, box).duplicate(true)
		go(h, "office")
		call_clinic(h)
		check(not Care.has_plug_out(h._sim.firm) and h._sim.has_power(id), "it is in again")
		equal(Sites.settings(box), before if is_kept else fresh, "what it remembers, saved %s" % is_kept)
		if is_kept:
			equal(_state(h, 1), "ok", "the lamp is green")
		check(care_of(h).is_done("watched") and bool(c(h)["lamp"]["called"]), "the evening is over either way")
		equal([box.started_day, c(h)["lamp"]["rings_out"]], [h._sim.firm.day, false], "it knows when it started, and nobody is called twice")
		reloaded(h)


## Eva pays for the month whatever somebody needed the socket for.
func test_eva_pays_all_the_same() -> void:
	for is_seen: bool in [true, false]:
		var h: GameHost = at("watched") if is_seen else _silent_friday()
		check(not ClinicOutage.off(h._sim).is_empty(), "it is off")
		equal(ClinicOutage.unpaid(h._sim), [], "and nobody is blamed")
		h._sim.firm.clinic.contract = "month"
		h._sim.firm.day = GameDate.day_of(2008, 11, 24)
		var events: Array = h._sim.firm.advance_day(false, ClinicOutage.unpaid(h._sim)).map(func(one: Dictionary) -> String: return str(one["type"]))
		check(not events.has("clinic_not_paid"), "on the 25th: %s" % str(events))


# ---------------------------------------------------------------------------
# No lamp shows it

## The lamp asks about something of our own, and the Friday has come and gone by without a word.
func _silent_friday() -> GameHost:
	var h: GameHost = at("lamp")
	watch(h, 1, str(device(h, "server")["gateway"]), "ours")
	hang(h)
	check(care_of(h).is_done("lamp"), "a lamp is green, so it is done")
	go(h, "garage")
	for _day: int in 30:
		if Care.has_plug_out(h._sim.firm):
			break
		var out: Dictionary = end_day(h)
		check(not (out.get("events", []) as Array).any(func(one: Dictionary) -> bool: return str(one["type"]) == "care"), "nobody is stopped for it")
	equal([GameDate.weekday_of(h._sim.firm.day), care_of(h).stage, _state(h, 1)], [4, "lamp", "ok"], "a Friday like any other")
	return h


func test_a_watch_set_on_that_very_evening() -> void:
	var h: GameHost = _silent_friday()
	reloaded(h)
	watch(h, 2, "10.9.9.9", "inside")
	equal(care_of(h).stage, "lamp", "one that would be red anyway says nothing")
	watch(h, 3, clinic_ip(h), "clinic")
	equal([care_of(h).stage, _state(h, 3)], ["watched", "no"], "it turns red at once, and the evening begins")
	check(CareTalk.is_lamp_day(care_of(h).day), "as one that a lamp has seen")
	go(h, "office")
	call_clinic(h)
	equal([care_of(h).is_done("watched"), _state(h, 3)], [true, "ok"], "and ends in the same way")


func test_birgitta_calls_when_they_open() -> void:
	var h: GameHost = _silent_friday()
	var monday: int = Care.next_day(h._sim.firm)
	equal(GameDate.weekday_of(monday), 0, "they open on the Monday")
	var stopped: bool = false
	while h._sim.firm.day < monday:
		reloaded(h)
		stopped = (end_day(h).get("events", []) as Array).any(func(one: Dictionary) -> bool: return str(one.get("evening", "")) == "watched")
	check(stopped, "the player is told")
	equal([care_of(h).stage, h._sim.firm.clock, c(h)["rings"]], ["watched", GameDate.minutes_of("07:00"), true], "the phone rings at seven")
	check(not h._sim.firm.clinic.mails.any(func(one: Dictionary) -> bool: return str(one["id"]) == ClinicOutage.MAIL and int(one["day"]) == monday), "and she does not write as well")
	_talk(h, func() -> Array: return CareTalk.phone_lines(h._sim), func(line: String) -> NetCommand: return AnswerPhoneCommand.new(line))
	check(care_of(h).is_done("watched") and not Care.has_plug_out(h._sim.firm), "she has found the plug")
	go(h, "office")
	check(h._sim.firm.clock >= h._sim.firm.evening(), "after that comes a day at work")
	reloaded(h)
