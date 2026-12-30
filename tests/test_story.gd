extends "res://tests/case.gd"
## The chapter, played by somebody who follows the guide. No evening may begin with nothing to
## do, no mail may come out of order or from later tonight, no text may have a gap in it, and
## no button may be there that the host refuses.


func _played(plan: String, told: bool, note: String) -> RefCounted:
	var story: RefCounted = (load("res://tests/story.gd") as GDScript).new()
	story.set("plan", plan)
	story.call("play", host(2008), told, note)
	_judge(story, plan)
	return story


func _judge(story: RefCounted, label: String) -> void:
	for problem: String in (story.get("problems") as PackedStringArray) + (story.get("failures") as PackedStringArray):
		check(false, label + ": " + problem)
	equal(story.call("idle_evenings"), [], label + ": evenings that begin with nothing to do")
	equal(firm(story.get("h") as GameHost)["chapter"]["seen"], true, label + ": the chapter is closed")


func _mails(story: RefCounted) -> Array:
	return FirmMail.mails((story.get("h") as GameHost).get_state(), story.get("_letters") as Dictionary, {}).map(
			func(mail: Dictionary) -> String: return str(mail["id"]))


func test_the_way_jocke_says() -> void:
	var story: RefCounted = _played("foretag", true, "Copy, March")
	var h: GameHost = story.get("h")
	equal((firm(h)["invoices"] as Array)[3]["noted"], "yes", "Tomas has his word")
	equal((firm(h)["stops"] as Array).map(func(stop: Dictionary) -> Array: return stop["minded"]), [[], [], []], "nobody minded")
	check((story.get("evenings") as Array).size() <= 20, "no more evenings than there is something to do in: %d" % (story.get("evenings") as Array).size())


func test_the_cheap_plan_and_nobody_told() -> void:
	var story: RefCounted = _played("villa", false, "")
	var h: GameHost = story.get("h")
	equal((firm(h)["invoices"] as Array)[3]["noted"], "no", "Tomas's wife has to ask")
	check(_mails(story).any(func(id: String) -> bool: return id.begins_with("tomas_minded")), "and his copy did not run: " + str(_mails(story)))


## A game that was played: version 3, day 68, everything done but the month.
func test_a_game_that_was_stuck_on_the_25th() -> void:
	var h: GameHost = host()
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v3_month.json")) as Dictionary
	check(h.load_save(old), "it loads")
	var story: RefCounted = (load("res://tests/story.gd") as GDScript).new()
	equal([firm(h)["clock"], firm(h)["customers"]["tomas"]["answered_day"], firm(h)["customers"]["tomas"]["answered_at"]], [970, 49, -1], "whoever is set up has been answered")
	equal(Guide.step(h.get_state()), "month_wait", "where it was stuck")
	equal(firm(h)["rest"]["idle"], true, "nothing to do that evening")
	var before: int = int(firm(h)["day"])
	var reply: Dictionary = rest(h)
	equal([reply["day"], Guide.step(h.get_state())], [before + 1, "net_read"], "the next evening Zeb has written")
	story.call("play", h)
	_judge(story, "carried on")
	check(not _mails(story).has("tomas_note"), "Tomas could not have had his word then, so nobody writes about it")
