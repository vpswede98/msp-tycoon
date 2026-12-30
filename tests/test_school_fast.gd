extends "res://tests/case_school.gd"
## What the school costs in time, and that it does not show until it is there.


func test_it_is_quick() -> void:
	var h: GameHost = school()
	found(h)
	# The quickest of five: what else the computer does at the same time is not what this asks about.
	var one: int = 1000000
	for turn: int in 5:
		h._sim._school_found = {}
		var began: int = Time.get_ticks_usec()
		found(h)
		one = mini(one, (Time.get_ticks_usec() - began) / 1000)
	check(one < 400, "worked out in %d ms" % one)
	var from: int = Time.get_ticks_usec()
	for turn: int in 5:
		found(h)
	check((Time.get_ticks_usec() - from) / 5000 < 5, "and kept until something is changed")
	print("     the school is worked out in %d ms" % one)


func test_nothing_of_it_shows_before() -> void:
	var h: GameHost = host()
	var state: Dictionary = h.get_state()
	check(not (state["firm"] as Dictionary).has("school"), "not in the state")
	check(not (h.to_save()["firm"] as Dictionary).has("school"), "not in the save")
	check(not state["devices"].has("s_box"), "no box")
	equal(h._sim.device_name("v_01"), "MAJLIS-DATOR", "a machine that comes and goes has a name")
	equal(h._sim.device_name("v_99"), "v_99", "and nobody else has one")
