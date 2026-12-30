extends "res://tests/case_sawmill.gd"
## When the saw may be heard in an evening. What it does then is in last_log_smoke.gd.


func test_when_it_may_run() -> void:
	var h: GameHost = shown_round()
	check(not MillGuide.saw_may_run(h.get_state()), "not while the list comes and goes")
	half(h)
	check(not MillGuide.saw_may_run(h.get_state()), "nor before Rolf has seen that it works")
	works(h, "half")
	does(h, ShowWorkCommand.new("mill"))
	check(MillGuide.saw_may_run(h.get_state()), "he has seen it")
	var before: Dictionary = firm(h).duplicate(true)
	does(h, LookCommand.new(MillWork.LAST_LOG))
	check(not MillGuide.saw_may_run(h.get_state()), "once")
	equal([firm(h)["clock"], firm(h)["money"]], [before["clock"], before["money"]], "and it costs nothing")
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "the save loads")
	check(not MillGuide.saw_may_run(again.get_state()), "nor after the game was saved and loaded")


func test_when_the_storm_has_been() -> void:
	var h: GameHost = struck(half, ["half", "worse_lightning"])
	check(not MillGuide.saw_may_run(h.get_state()), "not while something is broken")
