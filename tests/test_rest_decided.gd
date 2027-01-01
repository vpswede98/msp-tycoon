extends "res://tests/case_care_c2.gd"
## The rest of the computers: what the card says, what the calendar does and what is still to be decided have to agree. "Wait for the others" may only be
## said when somebody or something takes care of every place that is left, and then going home leads to the day it has been done.

const PLACES: Dictionary = {"school": "rest_school", "mill": "rest_mill"}
const WAYS: PackedStringArray = ["nothing", "sent", "planned"]
const ALL_OF_IT: Array = ["update_rest", "restart_rest"]


func _send(h: GameHost, place: String, lines: Array = ALL_OF_IT) -> int:
	return int(does(h, SendErrandCommand.new(PLACES[place], lines))["go_day"])


## At our office with the list read, on the evening it hangs there.
func _with_the_list(who: String = "dragan") -> GameHost:
	var h: GameHost = at("rest", who)
	go(h, "office")
	does(h, NoteSeenCommand.new(GuideCareC2.list_key(h._sim.firm.day)))
	return h


## What the update has to say. Somebody else may need the player as well, and that goes first when there is only waiting left of this.
func _step(h: GameHost) -> String:
	return GuideCareC2.step(h.get_state())


func _agrees(h: GameHost, what: String) -> void:
	if care_of(h).is_done("rest"):
		return
	var waits: bool = _step(h) == "rest_sent"
	equal(waits, not Errands.keeps_us(h._sim.firm), "%s: the card (%s) waits when the papers do" % [what, _step(h)])


## Every way to deal with two places. What is left out is still to be decided, and the card says so.
func test_the_card_waits_only_when_all_is_decided() -> void:
	for school: String in WAYS:
		for mill: String in WAYS:
			var h: GameHost = _with_the_list()
			var what: String = "the school %s, the sawmill %s" % [school, mill]
			var planned: Array = []
			for one: Array in [["school", school], ["mill", mill]]:
				if one[1] == "sent":
					_send(h, one[0])
				elif one[1] == "planned":
					planned.append(one[0])
			if not planned.is_empty():
				does(h, PlanUpdatesCommand.new(planned, h._sim.firm.day + 1, "02:00"))
			_agrees(h, what)
			for _evening: int in 6:
				_next_day(h)
				_agrees(h, "%s, on %s" % [what, GameDate.of(h._sim.firm.day)["text"]])


## They did not get to all of it, and are to go somewhere else first. What was left there is decided about again, not waited for.
func test_what_somebody_left_is_not_waited_for() -> void:
	var h: GameHost = _with_the_list()
	var first: int = _send(h, "school", ["update_rest"])
	check(_send(h, "mill") > first, "one place a day")
	equal(_step(h), "rest_sent", "both are on their way")
	while h._sim.firm.day < first:
		_next_day(h)
	check(not UpdatePlan.left_at(h._sim, "school").is_empty(), "they still want a restart")
	go(h, "office")
	check(_step(h) != "rest_sent", "the school has to be decided about again")
	_agrees(h, "after the first place")


## Whoever does nothing but what the card says never comes back to an evening where it says the same thing and nothing has happened.
func test_no_evening_is_only_for_waiting() -> void:
	var h: GameHost = _with_the_list()
	_send(h, "school")
	_send(h, "mill")
	for _evening: int in 8:
		if _step(h) != "rest_sent":
			break
		var happened: Array = end_day(h).get("events", []).map(func(one: Dictionary) -> String: return str(one["type"]))
		check(happened.has("staff_errand") or happened.has("updates_ran"), "on %s somebody has been there: %s" % [GameDate.of(h._sim.firm.day)["text"], str(happened)])


## Who goes where stands in the calendar, before and after.
func test_the_calendar_has_their_days() -> void:
	var h: GameHost = _with_the_list()
	var day: int = _send(h, "school")
	for _i: int in 2:
		var notes: Dictionary = CalendarSheet.notes_of(h.get_state()["firm"])
		check(notes.has(day) and "Dragan to the school" in (notes[day] as PackedStringArray), "%d: %s" % [day, str(notes.get(day))])
		while h._sim.firm.day <= day:
			_next_day(h)
		# There are more computers than one day has room for, so he goes there again by himself, and the last day is the one that stands there.
		for one: Dictionary in h._sim.firm.errands.papers:
			if str(one["id"]) == "rest_school" and one.get("tells", null) is Dictionary:
				day = int(one["tells"]["day"])
