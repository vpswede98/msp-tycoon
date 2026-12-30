extends "res://tests/case_errands.gd"
## A save made at any point of the school loads again as it was, also while somebody rings from there.


## Plays like the story, and saves and loads after everything that is done.
class Saver extends "res://tests/story_school.gd":
	var points: Dictionary = {}
	var _last: String = ""

	func does(at: GameHost, command: NetCommand) -> Dictionary:
		var reply: Dictionary = super(at, command)
		# The papers on the hooks have tests of their own: here it is from Agneta's first mail on.
		if at == h and str((firm(h).get("school", {}) as Dictionary).get("stage", "none")) != "none":
			_try(command.type_name())
		return reply

	func _try(after: String) -> void:
		var saved: String = JSON.stringify(h.to_save())
		if saved == _last:
			return
		_last = saved
		var point: String = "%s, after %s, at %s" % [firm(h)["school"]["stage"], after, GuideErrands.step(h.get_state())]
		points[point] = true
		var again := GameHost.new(1)
		if not again.load_save(JSON.parse_string(saved) as Dictionary):
			check(false, "the save is refused: " + point)
			return
		equal(JSON.stringify(again.to_save()), saved, "the same comes back: " + point)
		equal(GuideErrands.step(again.get_state()), GuideErrands.step(h.get_state()), "the same step: " + point)
		if who == "alone":
			return
		# The same save in the game as it is, where nobody can be hired.
		Staff.forced = 0
		var without := GameHost.new(1)
		check(without.load_save(JSON.parse_string(saved) as Dictionary), "without the note in the window it is refused: " + point)
		equal([without._sim.others(), without.get_state()["firm"]["staff"]["hired"], without.get_state()["firm"]["school"]["at_work"]], [{}, "", false], "nobody is left: " + point)
		Staff.forced = 1


func _plays_as(who: String, paper: Array, way: Array) -> Dictionary:
	var story := Saver.new()
	story.who = who
	story.lines_on_paper = paper
	story.way_on_paper = way
	story.play_school(firm_ready())
	check(story.failures.is_empty(), "\n        ".join(story.failures))
	print("        %s: %d points" % [who, story.points.size()])
	return story.points


func test_alone() -> void:
	var points: Dictionary = _plays_as("alone", [], [])
	for stage: String in ["mail", "daytime", "planned", "over"]:
		check(points.keys().any(func(point: String) -> bool: return point.begins_with(stage + ",")), "one in %s: %s" % [stage, points.keys()])


func test_with_somebody_who_rings() -> void:
	var points: Dictionary = _plays_as("kent_ove", ["try_all"], ["", ""])
	for stage: String in ["mail", "daytime", "note", "ready", "planned", "rings", "over"]:
		check(points.keys().any(func(point: String) -> bool: return point.begins_with(stage + ",")), "one in %s: %s" % [stage, points.keys()])


## The time in the box was set on an earlier evening, and it did not help. The day has been until its evening before the clock is put back to when
## somebody rings, or to the morning of the day at the school. So an address can be renewed later the same day than the clock says.
func _set_before(h: GameHost, minutes: int) -> void:
	(h._sim.dev("s_box").nets[0] as RouterNet).lend_for(minutes, h._sim.now())


func test_in_the_call_with_a_time_in_the_box() -> void:
	for minutes: int in [120, 480, 1440]:
		var h: GameHost = with("kent_ove")
		_set_before(h, minutes)
		sent(h, ["try_all"], "", "")
		equal(s(h)["stage"], "rings", "he rings at ten")
		for turn: int in 3:
			var at: String = "%d minutes, call %d, %s at %d" % [minutes, turn + 1, s(h)["stage"], int(firm(h)["clock"])]
			check(host().load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), at + ": it loads")
			if str(s(h)["stage"]) != "rings":
				break
			does(h, AnswerStaffCommand.new((staff(h)["answers"] as Array)[0], "time", str(minutes)))


func test_a_school_day_with_a_time_in_the_box() -> void:
	for minutes: int in [120, 480, 1440]:
		var h: GameHost = daytime()
		_set_before(h, minutes)
		does(h, SayCommand.new("agneta", "come"))
		home_until(h, func() -> bool: return int(firm(h)["day"]) == int(s(h)["go_day"]))
		check(int(firm(h)["clock"]) < 720, "in the morning")
		check(host().load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "%d minutes: the morning of that day loads" % minutes)


## The player's day at the school, while the box is changed again and again, and when the car has gone home.
func test_in_the_lesson() -> void:
	var h: GameHost = daytime()
	does(h, SayCommand.new("agneta", "come"))
	home_until(h, func() -> bool: return int(firm(h)["day"]) == int(s(h)["go_day"]))
	go(h, "school")
	for minutes: int in [2, 480, 11520, 1440]:
		does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, minutes))
		h._sim.firm.clock += 30
		check(host().load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "%d minutes" % minutes)
	go(h, "garage")
	check(host().load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "at home again")
	rest(h)
	check(host().load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "the next day")
