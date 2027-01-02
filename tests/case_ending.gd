extends "res://tests/case_zeb.gd"
## Base for the tests of the end of the story. "This is as far as the story goes for now" is said on one evening, when nothing more is on its way, however somebody got there: never with
## something left to do, and never after an evening with nothing in it. The month is added up on that evening, with the last that was earned.

const Days := preload("res://tests/story_days.gd")


func _play(h: GameHost, deal: String, to_agneta: String = "care", puts_off: String = "", player: Days = Days.new()) -> Days:
	player.puts_off = puts_off
	player.deal = deal
	player.who = "alone"
	player.to_agneta = to_agneta
	player.only_to_the_end = true
	# The story of the clinic is off here (see story_days.gd), and Zeb goes out with papers only after it has begun.
	ZebDays.forced = 0
	# These games end before January 2009, when the letters come and Jocke calls from the roof. The ones that go on into it are in tests/spring_player.gd.
	SpringJob.forced = 0
	Roofs.forced = 0
	player.play_days(h)
	OutWork.forced = 1
	MillWork.forced = 1
	Errands.forced = 1
	Zeb.forced = 1
	Staff.forced = 0
	Care.forced = 0
	return player


func _ends_once(player: Days, what: String) -> void:
	var h: GameHost = player.h
	equal(Array(player.problems).filter(func(line: String) -> bool: return line.contains("stuck")), [], what + ": the way leads on")
	var told: Array = player.homes.filter(func(one: Dictionary) -> bool: return bool(one["ending"]))
	equal([told.size(), told.size() > 0 and told[-1] == player.homes[-1]], [1, true], what + ": told once, and not before")
	var last: Dictionary = h.get_state()
	check(bool(firm(h)["rest"]["over"]), what + ": it is over")
	equal(int((firm(h)["months"] as Array)[-1]["day"]), int(firm(h)["day"]), what + ": on the evening the month is added up")
	equal([h._sim.firm.is_at_the_end(), open_papers(last)], [true, []], what + ": nothing is left")
	for one: Dictionary in player.homes:
		if bool(one["empty"]) and not bool(one["ending"]):
			check(one["comes"].has("month_closed"), "%s: %s has nothing in it" % [what, GameDate.of(one["to"])["text"]])
	_stays_quiet(h, what)


func _stays_quiet(h: GameHost, what: String) -> void:
	h = reloaded(h)
	for evening: int in 40:
		does(h, EndDayCommand.new())
		var at: String = "%s, %s" % [what, firm(h)["date"]["text"]]
		equal([bool(firm(h)["rest"]["over"]), Days.tells_the_ending(h.get_state()), Guide.is_idle(now(h))], [true, false, true], at)
	Care.forced = -1
	ZebDays.forced = -1
	SpringJob.forced = -1
	Roofs.forced = -1


func open_papers(state: Dictionary) -> Array:
	return (state["firm"]["errands"]["papers"] as Array).filter(func(one: Dictionary) -> bool: return str(one["state"]) == "open").map(func(one: Dictionary) -> String: return str(one["id"]))
