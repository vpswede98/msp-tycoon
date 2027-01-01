extends "res://tests/case_march.gd"
## The second Monday when nothing was done: each way of sending the number out, with and without a mistake in it, and what it leaves behind.


func _day(who: String = "malin", homes: int = 2) -> GameHost:
	var h: GameHost = begun(who, homes)
	until_march(h, "change")
	while str(march(h)["rings"]) != "":
		phones(h)
	return h


func _texts(reply: Dictionary) -> Array:
	return (reply["says"] as Array).map(func(one: Dictionary) -> String: return str(one["text"]))


func test_all_at_once() -> void:
	var h: GameHost = _day()
	var reply: Dictionary = roll(h, "all", [ONE, TWO, THREE])
	equal(clock(h), "12:31", "half an hour")
	equal(off(h), [], "all quiet")
	equal((reply["says"] as Array).size(), 3, "each says so")
	check(str(_texts(reply)[-1]).contains("15"), "and the last has counted the beeps: %s" % _texts(reply)[-1])
	equal(march(h)["paper"], [NEW], "the paper has it")
	equal(march(h)["needs_why"], true, "and wants to know why")


func test_all_at_once_with_a_figure_turned_round() -> void:
	var h: GameHost = _day()
	var reply: Dictionary = roll(h, "all", [ONE, TWO, THREE], [TURNED])
	equal(off(h), [ONE, TWO, THREE], "it beeps in all three")
	equal((reply["says"] as Array).size(), 3, "and all three say so")
	roll(h, "all", [ONE, TWO, THREE])
	equal(off(h), [], "typed again it is right")
	for site: String in [ONE, TWO, THREE]:
		equal(MarchPaper.lets_in(h._sim, site), [NEW], "and the wrong one is gone at %s" % site)


func test_one_first() -> void:
	var h: GameHost = _day()
	var reply: Dictionary = roll(h, "one_first", [TWO])
	equal(reply["says"], [], "nobody knows yet")
	equal(Guide.step(h.get_state()), "march_wait", "so one waits")
	refused(h.submit(RollOutCommand.new("rest", [], [], "")), "MARCH_NOT_NOW", "not before it has said how it went", "way")
	refused(h.submit(RollOutCommand.new("all", [ONE, TWO, THREE], [NEW], "")), "MARCH_ON_THE_WAY", "nor the other way")
	equal(march(h)["homes"][1]["trying"], true, "it is being tried")
	reply = roll(h, "wait")
	equal(clock(h), "12:46", "a quarter of an hour later")
	equal((reply["says"] as Array)[0]["site"], TWO, "it says yes")
	equal(off(h), [ONE, THREE], "the others beep")
	roll(h, "rest")
	equal(off(h), [], "and now they don't")


func test_one_first_with_a_mistake_hurts_one() -> void:
	var h: GameHost = _day()
	roll(h, "one_first", [THREE], [TURNED])
	check(str(_texts(roll(h, "wait"))[0]).contains("beeps"), "it says no")
	equal(MarchPaper.lets_in(h._sim, ONE), [OLD], "the others are as they were")
	roll(h, "one_first", [THREE])
	roll(h, "wait")
	roll(h, "rest")
	equal(off(h), [], "and then it is right")


func test_by_hand_leaves_the_paper() -> void:
	var h: GameHost = _day()
	roll(h, "hand", [ONE])
	equal(clock(h), "13:01", "an hour with the driving")
	roll(h, "hand", [TWO], [NEW], "zeb")
	refused(h.submit(RollOutCommand.new("hand", [THREE], [NEW], "zeb")), "MARCH_WHO", "he is on his way to another", "who")
	roll(h, "hand", [THREE], [NEW], "malin")
	roll(h, "wait")
	equal(clock(h), "14:01", "Malin drives")
	roll(h, "wait")
	equal(clock(h), "14:31", "and Zeb takes the bus")
	equal(off(h), [], "all quiet")
	equal(march(h)["paper"], [OLD], "the paper is as it was")
	does(h, SignFormCommand.new("player"))
	equal(Guide.step(h.get_state()), "march_tidy", "and somebody says so")


## The paper that was not mended gives its old number to the next place, and it is said there where it came from.
func test_the_next_place_gets_the_old_number() -> void:
	var h: GameHost = _day()
	for site: String in [ONE, TWO, THREE]:
		roll(h, "hand", [site])
	until_march(h, "over", 1)
	_again(h)
	check(not Standard.works(h._sim, TWO), "the alarm centre doesn't get in")
	var tells: Array = h._sim.firm.standard.places[TWO]["tells"]
	check(tells.any(func(one: Dictionary) -> bool: return str(one["id"]) == "saw_alarm_moved" and str(one["values"]["value"]) == OLD), "and it is said that the paper has the old number: %s" % [tells])


func test_the_next_place_gets_the_new_number() -> void:
	var h: GameHost = _day()
	roll(h, "all", [ONE, TWO, THREE])
	until_march(h, "over", 1)
	_again(h)
	check(Standard.works(h._sim, TWO), "whoever is next gets it right")


## A home is set up from the beginning, with the paper as it is now.
func _again(h: GameHost) -> void:
	var sim: NetworkSim = h._sim
	MarchPaper.let_in(sim, TWO, [])
	sim.firm.standard.places[TWO] = Standard.blank()
	StandardRun.visit(sim, TWO)


func test_a_mistake_by_hand() -> void:
	var h: GameHost = _day()
	roll(h, "hand", [ONE], [TURNED])
	check(off(h).has(ONE), "it still beeps")
	roll(h, "hand", [ONE])
	check(not off(h).has(ONE), "and then it doesn't")


## What stops follows from the rules in each router, whoever put them there.
func test_a_rule_for_everybody_goes_on_working() -> void:
	var h: GameHost = begun()
	MarchPaper.let_in(h._sim, ONE, [])
	StandardRun._as_somebody(h._sim, ONE, func() -> void:
		StandardRun._act(h._sim, AddRuleCommand.new("ha_box", {"action": FirewallRule.ALLOW, "from": FirewallRule.ANY, "outside": 1, "proto": "tcp", "port": 5200, "to_ip": "192.168.10.50"})))
	until_march(h, "change")
	check(not off(h).has(ONE), "it is quiet there")
	check(not Standard.intruders(h._sim, ONE).is_empty(), "and anybody gets in")


func test_the_player_goes_there_and_sets_the_router() -> void:
	var h: GameHost = _day()
	does(h, UseStandardCommand.new(TWO, "self"))
	does(h, AddRuleCommand.new("hb_box", {"action": FirewallRule.ALLOW, "from": NEW, "outside": 1, "proto": "tcp", "port": 5200, "to_ip": "192.168.10.60"}))
	does(h, UseStandardCommand.new(TWO, "back"))
	equal(off(h), [ONE, THREE], "that counts as much")


func test_what_is_typed_is_not_corrected_and_not_anything() -> void:
	var h: GameHost = _day()
	for numbers: Array in [[], ["hello"], ["203.0.113"], [NEW, NEW], [NEW, OLD, TURNED], [7]]:
		refused(h.submit(RollOutCommand.new("all", [ONE, TWO, THREE], numbers, "")), "MARCH_NUMBER", "%s" % [numbers], "numbers")
	for sites: Array in [[], [ONE], ["clinic", ONE, TWO], [ONE, ONE, TWO]]:
		refused(h.submit(RollOutCommand.new("all", sites, [NEW], "")), "MARCH_PLACES", "%s" % [sites], "sites")


func test_a_night_costs_and_somebody_says_so() -> void:
	var h: GameHost = begun()
	until_march(h, "change")
	check(phones(h).contains("900"), "she says what it costs")
	var money: int = h._sim.firm.money
	does(h, EndDayCommand.new())
	equal(money - h._sim.firm.money, 2700, "three homes")
	go(h, "office")
	check(phones(h).contains("night"), "and she says that it was so")
	roll(h, "all", [ONE, TWO, THREE])
	equal(off(h), [], "it can still be put right")
	until_march(h, "over", 1)


func test_two_homes() -> void:
	var h: GameHost = before("nobody", 2, BEST, false)
	for _i: int in 10:
		if March.stage(h._sim.firm) == "change":
			break
		does(h, EndDayCommand.new())
	go(h, "office")
	roll(h, "all", [ONE, TWO])
	equal(off(h), [], "both quiet")
	until_march(h, "over", 1)
