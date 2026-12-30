extends "res://tests/case_errands.gd"
## What fits in a day, and that every place that speaks of it says the same.


## Everything that can be asked in one call costs one call, and calling again that day costs nothing, however full it is.
func test_a_call_is_a_call() -> void:
	var h: GameHost = begun()
	go(h, "office")
	does(h, RingErrandCommand.new("clinic", _harmless(h)))
	equal(e(h)["left"], 3, "a call takes one of four")
	h._sim.firm.errands.used = h._sim.firm.errands.room()
	h._rest = {}
	reloaded(h)
	does(h, RingErrandCommand.new("clinic", "cable"))
	equal([e(h)["left"], h._sim.firm.errands.used, state_of(h, "clinic")], [0, 4, "done"], "the same person again the same day is free")
	refused(h.submit(RingErrandCommand.new("tomas", "number")), "DAY_FULL", "somebody else is not")


func _harmless(h: GameHost) -> String:
	return Errands.phone_lines(h._sim, "clinic").filter(func(line: String) -> bool: return line != "cable")[0]


## The player of 28 July: Tomas, and Birgitta with both questions. There is time to drive to Rolf after that.
func test_the_harmless_question_does_not_cost_the_drive() -> void:
	var h: GameHost = begun()
	go(h, "office")
	do_tomas(h)
	go(h, "office")
	does(h, RingErrandCommand.new("clinic", _harmless(h)))
	does(h, RingErrandCommand.new("clinic", "cable"))
	equal(e(h)["left"], 2, "two calls, and room for one drive")
	equal(e(h)["no_time"], [], "the map has nothing to say")
	go(h, "garage")
	equal(now(h), "errands_left", "there is more that can be done")
	do_mill(h)
	equal(state_of(h, "mill"), "done", "and it was")


## With room for a call and nobody left to call, it is the drive there is no time for. The step, the map and the refusal agree.
func test_no_time_to_drive_is_what_it_says() -> void:
	var h: GameHost = begun()
	go(h, "office")
	do_clinic(h, true)
	do_tomas(h)
	h._sim.firm.errands.used = 3
	h._rest = {}
	go(h, "office")
	go(h, "garage")
	equal([now(h), e(h)["left"]], ["errands_full", 1], "nobody is left to call")
	for key: String in ["say", "task"]:
		var line: String = SiteLines.step(h.get_state(), {}, "errands_full", key)
		check(line.contains("Grönåsens Såg") and not line.contains("{"), key + ": " + line)
	check((e(h)["no_time"] as Array).has("mill") and not (e(h)["no_time"] as Array).has("office"), "the map says it under the sawmill and not under our own office: %s" % [e(h)["no_time"]])
	refused(h.submit(GoCommand.new("mill")), "DAY_FULL", "and so does the click")


## Whoever has been called can be called again on a full day, and the line about the papers says so.
func test_the_line_about_the_papers_on_a_full_day() -> void:
	var h: GameHost = begun()
	go(h, "office")
	does(h, RingErrandCommand.new("clinic", _harmless(h)))
	h._sim.firm.errands.used = h._sim.firm.errands.room()
	h._rest = {}
	go(h, "garage")
	var line: String = SiteLines.step(h.get_state(), {}, "errands_left", "say")
	check(line.contains("Birgitta") and not line.contains("no time for them"), line)


## A save from the middle of such a day, from before calls were counted this way: what is used stays used, and nothing goes below zero.
func test_a_save_from_the_middle_of_the_day() -> void:
	var h: GameHost = begun()
	go(h, "office")
	does(h, RingErrandCommand.new("clinic", _harmless(h)))
	for used: int in [1, 3, 4, 7]:
		var save: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
		save["firm"]["errands"].erase("called")
		save["firm"]["errands"]["used"] = used
		var old: GameHost = host()
		check(old.load_save(save), "it loads with %d used" % used)
		equal([old._sim.firm.errands.used, old.get_state()["firm"]["errands"]["left"]], [used, maxi(0, 4 - used)], "what was used stays used")
