extends "res://tests/case_sawmill.gd"
## What can be read in the red shed at the sawmill: it is noted, and nothing else comes of it.

const LEFT_THERE: Array[String] = ["old_lists", "old_cable", "cat_bowl"]


func _all_of_it(h: GameHost) -> void:
	for what: String in LEFT_THERE:
		does(h, LookCommand.new(what))


func test_the_old_cable_has_its_own_number() -> void:
	var h: GameHost = shown_round()
	equal(does(h, LookCommand.new("old_cable")).get("metres"), 80, "the end of the old cable")
	check(not does(h, LookCommand.new("old_lists")).has("metres"), "a list has no length")
	equal(does(h, LookCommand.new("mark_saw")).get("metres"), 152, "the black one is as it was")


func test_the_numbers_are_true_together() -> void:
	var facts: Dictionary = shown_round()._sim.site_info("mill")
	var old: int = facts["in_the_shed"]["old_cable"]
	var to_shed: int = facts["distances"]["office"]["shed"]
	check(old > to_shed and old < to_shed + 15, "it is the way to the shed and a little inside it: %d" % old)
	check(old < 100 and int(facts["distances"]["office"]["saw"]) > 100, "one of them is made for its length, the other is not")


func test_nothing_of_it_is_needed_or_changes_the_job() -> void:
	var h: GameHost = shown_round()
	var step_before: String = Guide.step(h.get_state())
	var marks: Array = MillGuide.marks_read(h.get_state())
	var talk: Array = MillTalk.says(h.get_state())
	var time: int = int(h.get_state()["firm"]["clock"])
	_all_of_it(h)
	equal(Guide.step(h.get_state()), step_before, "the step")
	equal(MillGuide.marks_read(h.get_state()), marks, "the marks of the black cable")
	equal(MillTalk.says(h.get_state()), talk, "what one can ask Rolf")
	equal(int(h.get_state()["firm"]["clock"]), time, "it takes no time")


func test_it_is_read_there_and_nowhere_else() -> void:
	var h: GameHost = in_the_door()
	for what: String in LEFT_THERE:
		check(not bool(h.submit(LookCommand.new(what))["ok"]), what + " from the garage")


func test_it_is_kept_in_the_save_and_noted_once() -> void:
	var h: GameHost = shown_round()
	_all_of_it(h)
	_all_of_it(h)
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads")
	for what: String in LEFT_THERE:
		equal((mill(again)["looked"] as Array).count(what), 1, what)


## Mended with his old switch, and he is told that the cable was too long. What he says to it.
func _told(read: Array[String]) -> Array:
	var h: GameHost = shown_round()
	for what: String in read:
		does(h, LookCommand.new(what))
	put_up(h, "s8_rolf")
	cut(h)
	halves(h, "m_half/1", "m_half/2")
	does(h, ShowWorkCommand.new("mill"))
	does(h, TalkCommand.new("rolf", "too_long"))
	var said: Array = Array(PlaceTalk.lines(h.get_state(), "rolf", "say/too_long"))
	equal(SiteTalk.says(h.get_state(), "rolf"), ["did_old"], "what can be said next is the same")
	does(h, TalkCommand.new("rolf", "did_old"))
	var after: Array = Array(PlaceTalk.lines(h.get_state(), "rolf", "say/did_old"))
	check(not after.any(func(line: String) -> bool: return line.contains("red shed")), "he says it once")
	return said


func test_he_says_one_thing_more_to_whoever_read_the_old_cable() -> void:
	var without: Array = _told([])
	var cable: String = SiteTalk.words("rolf/mill/stayed")
	var cat: String = SiteTalk.words("rolf/mill/stayed_cat")
	equal(_told(["old_lists", "cat_bowl"]), without, "nothing for somebody who has not read the cable")
	equal(_told(["old_cable"]), [without[0], cable, without[1]], "one line, and no cat the player does not know of")
	equal(_told(["old_cable", "cat_bowl"]), [without[0], cat, without[1]], "with the cat")
