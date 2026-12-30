extends "res://tests/case_zeb.gd"
## What comes after what: the sawmill and its storm, the papers on the hooks, Zeb and his three calls, and then the school. And nobody is
## sent home from any place while the school or Zeb wants something somewhere else.

const THREE: PackedStringArray = ["florist", "driving", "bowling"]
const EVERYWHERE: PackedStringArray = ["garage", "clinic", "office", "mill", "school"]


class Asked extends "res://tests/story_school.gd":
	var states: Dictionary = {}

	func _act(step: String) -> void:
		states[step] = h.get_state()
		super(step)

	func _go_home() -> bool:
		states["home " + _step()] = h.get_state()
		return super()


## One of the three papers is done by hand, and the other two are left on the hooks.
func one_done(id: String = "clinic") -> GameHost:
	var h: GameHost = zeb_ready(true)
	until(h, func() -> bool: return firm(h).has("errands"))
	match id:
		"clinic":
			does(h, RingErrandCommand.new("clinic", "cable"))
		"mill":
			go(h, "mill")
			does(h, SetPcAddressCommand.new("m_saw", "192.168.0.20", "255.255.255.0", "192.168.0.1", "198.51.100.53"))
			go(h, "garage")
	equal(_open(h), 2 if id != "" else 3, "the others hang there")
	return h


func _open(h: GameHost) -> int:
	return h._sim.firm.errands.small_papers().filter(func(one: Dictionary) -> bool: return str(one["state"]) == Errands.OPEN).size()


func _has_mail(h: GameHost) -> bool:
	return firm(h).has("school") and str(s(h)["stage"]) != "none"


## So many days at most, or the first school day after the summer.
func _writes_within(h: GameHost, from: int, days: int, what: String) -> void:
	var today: int = int(firm(h)["day"])
	check(today - from <= days or today == SchoolWork.in_term(from + 1), "%s: %d days, %s" % [what, today - from, GameDate.of(today)["text"]])
	equal(SchoolWork.in_term(today), today, what + ": the school is not closed")


func test_when_the_school_is_open() -> void:
	for one: Array in [[[2008, 5, 23], [2008, 5, 23]], [[2008, 5, 26], [2008, 8, 27]], [[2008, 7, 26], [2008, 8, 27]], [[2008, 8, 26], [2008, 8, 27]], [[2008, 9, 8], [2008, 9, 8]],
			[[2008, 12, 8], [2009, 1, 12]], [[2009, 1, 2], [2009, 1, 12]], [[2009, 6, 30], [2009, 8, 27]]]:
		var from: int = GameDate.day_of(one[0][0], one[0][1], one[0][2])
		equal(SchoolWork.in_term(from), GameDate.day_of(one[1][0], one[1][1], one[1][2]), str(GameDate.of(from)["text"]))


func test_zeb_then_the_school() -> void:
	for deal: String in ["both", "pay"]:
		var h: GameHost = one_done()
		until(h, func() -> bool: return z(h).get("stage", "") == Zeb.ASKED)
		check(not _has_mail(h), "Agneta has not written yet")
		does(h, SettleZebCommand.new(deal))
		for id: String in THREE:
			until(h, func() -> bool: return bool(z(h)["rings"]))
			check(not _has_mail(h), "nor before he rings from " + id)
			does(h, AnswerZebCommand.new())
			solve(h, WAYS[id][0])
			does(h, HangUpZebCommand.new("done"))
		var last: int = int(firm(h)["day"])
		reloaded(h)
		until(h, func() -> bool: return _has_mail(h))
		_writes_within(h, last, 5, "she writes some days later")
		equal([z(h)["stage"], Guide.step(h.get_state())], [Zeb.WORKS, "go_school"], "while he works here")
		equal([staff(h)["can_hang"], staff(h)["letters"]], [false, {}], "and nobody else is looked for")
		go(h, "school")
		does(h, SayCommand.new("agneta", "daytime"))
		check((s(h)["lines"]).has("zeb") or (SchoolWork.lines(h._sim, "agneta") as Array).has("zeb"), "she can be asked about him")


func test_not_now_and_no_answer() -> void:
	var h: GameHost = one_done()
	until(h, func() -> bool: return z(h).get("stage", "") == Zeb.ASKED)
	var day: int = int(firm(h)["day"])
	var quiet: Dictionary = h.to_save()
	does(h, SettleZebCommand.new("not_now"))
	until(h, func() -> bool: return _has_mail(h))
	_writes_within(h, day, 5, "she writes all the same")
	equal(Guide.step(h.get_state()), "go_school", "and it is done alone")
	h = host()
	check(h.load_save(JSON.parse_string(JSON.stringify(quiet)) as Dictionary), "loads")
	until(h, func() -> bool: return _has_mail(h))
	_writes_within(h, day, 14, "his mail lies there, and hers comes")


## He comes once a month for a free server. Three months are too long to wait for the next customer.
func test_once_a_month() -> void:
	var h: GameHost = one_done()
	until(h, func() -> bool: return z(h).get("stage", "") == Zeb.ASKED)
	var day: int = int(firm(h)["day"])
	does(h, SettleZebCommand.new("free"))
	until(h, func() -> bool:
		if bool(z(h)["rings"]):
			does(h, AnswerZebCommand.new())
			solve(h, WAYS[str(call_of(h)["id"])][0])
			does(h, HangUpZebCommand.new("done"))
		return _has_mail(h))
	check(int(firm(h)["day"]) - day <= 50 and (z(h)["calls"] as Array).size() >= 1, "after %d days and %d calls" % [int(firm(h)["day"]) - day, (z(h)["calls"] as Array).size()])


## The calendar is right about every day of it.
func test_the_calendar_says_the_day() -> void:
	var h: GameHost = one_done()
	for turn: int in 25:
		if _has_mail(h):
			break
		if str(z(h).get("stage", "")) == Zeb.ASKED:
			does(h, SettleZebCommand.new("both"))
		if not z(h).is_empty():
			send_him(h)
		if not z(h).is_empty() and bool(z(h)["rings"]):
			does(h, AnswerZebCommand.new())
			solve(h, WAYS[str(call_of(h)["id"])][0])
			does(h, HangUpZebCommand.new("done"))
		var said: int = int(EndDayCommand.rest(h._sim, h.get_state())["day"])
		does(h, EndDayCommand.new())
		equal(int(firm(h)["day"]), said, "the evening it said, at " + Guide.step(h.get_state()))
	check(_has_mail(h), "it leads to the school")
	check((z(h)["calls"] as Array).size() >= THREE.size(), "after the third of his calls")


## Whichever paper is done, and when none is: Zeb writes, and then Agneta. A paper is never the step while one of them waits.
func test_the_other_papers_hold_up_nobody() -> void:
	for id: String in ["clinic", "mill", ""]:
		var h: GameHost = one_done(id)
		var day: int = int(firm(h)["day"])
		until(h, func() -> bool: return z(h).get("stage", "") == Zeb.ASKED)
		check(int(firm(h)["day"]) - day <= (3 if id != "" else 15), "%s: he writes after %d days" % [id, int(firm(h)["day"]) - day])
		check(_open(h) > 0, id + ": and papers hang there")
		for place: String in ["garage", "office"]:
			go(h, place)
			check(not Guide.step(h.get_state()).begins_with("errands"), "%s: he goes before them at the %s: %s" % [id, place, Guide.step(h.get_state())])
		go(h, "garage")
		does(h, SettleZebCommand.new("not_now"))
		until(h, func() -> bool: return _has_mail(h))
		check(_open(h) > 0, id + ": papers hang there when she writes")
		equal(Guide.step(h.get_state()), "go_school", id + ": and she goes before them")
		reloaded(h)
		does(h, GoCommand.new("school"))
		equal(Guide.step(h.get_state()), "school_look", id + ": the school can be done")


func test_nobody_is_sent_home_from_anywhere() -> void:
	var asker: RefCounted = (load("res://tests/test_nothing_waits.gd") as GDScript).new()
	var story := Asked.new()
	story.who = "alone"
	story.play_school(firm_ready())
	Errands.forced = 1
	MillWork.forced = 1
	OutWork.forced = 1
	Staff.forced = 0
	var asked: int = 0
	for step: String in story.states:
		asked += int(asker.call("_ask", story.states[step], step, EVERYWHERE))
	for wrong: String in asker.get("failures"):
		check(false, wrong)
	check(asked > 5 and story.states.size() > 10, "%d steps, asked %d times" % [story.states.size(), asked])
