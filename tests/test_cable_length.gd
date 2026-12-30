extends "res://tests/case_mill.gd"
## A cable that is too long: when the link is there and when it is not, what is said about it, and the two
## ways out of it.


func test_a_cable_of_a_hundred_metres_always_works() -> void:
	var h: GameHost = mill(100)
	cable(h, "m_pc/eth0", "m_saw/eth0")
	for turn: int in 20:
		at_turn(h, turn)
		equal(try_it(h)["code"], "OK", "turn %d" % turn)
	equal((h.get_state()["cables"] as Array)[-1]["length"], 100, "the length can be seen")


func test_a_longer_one_comes_and_goes_in_turns() -> void:
	var h: GameHost = mill()
	cable(h, "m_pc/eth0", "m_saw/eth0")
	var seen: String = ""
	for turn: int in 20:
		at_turn(h, turn)
		var result: Dictionary = try_it(h)
		seen += "1" if str(result["code"]) == "OK" else "0"
		if str(result["code"]) != "OK":
			fails(result, "LINK_COMES_AND_GOES", "turn %d" % turn)
			texts_filled(result, "turn %d" % turn)
			equal(result["fail_device"], "m_pc", "it stops at the end it was sent from")
			for words: String in ["140 metres", "office PC", "Saw PC"]:
				check(str(result["plain"]).contains(words), "it says " + words)
		equal(try_it(h)["plain"], result["plain"], "asked again in the same turn it is the same")
	equal(seen, "11111100001111110000", "six turns with a link and four without")


func test_the_longer_the_cable_the_less_link() -> void:
	var before: int = 11
	for metres: int in [101, 120, 150, 199]:
		var h: GameHost = mill(metres)
		cable(h, "m_pc/eth0", "m_saw/eth0")
		var up: int = 0
		for turn: int in 10:
			at_turn(h, turn)
			up += int(str(try_it(h)["code"]) == "OK")
		check(up < before and up > 0, "%d metres: %d of 10" % [metres, up])
		before = up


func test_far_too_long_is_never_a_link() -> void:
	var h: GameHost = mill(200)
	cable(h, "m_pc/eth0", "m_saw/eth0")
	for turn: int in 10:
		at_turn(h, turn)
		fails(try_it(h), "CABLE_TOO_LONG", "turn %d" % turn)
	texts_filled(try_it(h), "never a link")
	check(not NightPower._is_lit(h._sim, "m_pc/eth0"), "and no light")


func test_the_light_goes_with_the_link() -> void:
	var h: GameHost = mill()
	cable(h, "m_pc/eth0", "m_saw/eth0")
	for turn: int in 10:
		at_turn(h, turn)
		equal(NightPower._is_lit(h._sim, "m_saw/eth0"), str(try_it(h)["code"]) == "OK", "turn %d" % turn)


func test_a_switch_on_the_way_begins_a_new_cable() -> void:
	var h: GameHost = mill()
	cable(h, "m_pc/eth0", "m_shed/1")
	cable(h, "m_shed/2", "m_saw/eth0")
	for turn: int in 10:
		at_turn(h, turn)
		equal(try_it(h)["code"], "OK", "turn %d" % turn)


func test_a_switch_in_the_wrong_place_does_not_help() -> void:
	var h: GameHost = mill(140, 20)
	cable(h, "m_pc/eth0", "m_shed/1")
	cable(h, "m_shed/2", "m_saw/eth0")
	at_turn(h, 9)
	var result: Dictionary = try_it(h)
	fails(result, "LINK_COMES_AND_GOES", "120 metres are left")
	equal(result["fail_device"], "m_shed", "it got as far as the switch")
	equal(devices_in(result["forward"] as Array), PackedStringArray(["m_pc", "m_shed"]), "and the way shows it")
	equal((result["cables_forward"] as Array).size(), 1, "over one cable")


func test_a_wall_socket_does_not_begin_a_new_cable() -> void:
	var h: GameHost = mill(120)
	cable(h, "m_pc/eth0", "m_wall/c1")
	cable(h, "m_wall/r1", "m_saw/eth0")
	at_turn(h, 9)
	var result: Dictionary = try_it(h)
	fails(result, "LINK_COMES_AND_GOES", "20 and 100 metres are one cable")
	check(str(result["plain"]).contains("120 metres"), "both are counted")
	equal(result["fail_device"], "m_pc", "it never got out of the office")


func test_fibre_goes_the_whole_way() -> void:
	var h: GameHost = mill()
	cable(h, "m_pc/eth0", "m_office/1")
	cable(h, "m_saw/eth0", "m_sawsw/1")
	refused(h.submit(ConnectCableCommand.new("m_office/8", "m_sawsw/2")), "WRONG_PLUG", "fibre at one end only")
	cable(h, "m_office/8", "m_sawsw/8")
	for turn: int in 10:
		at_turn(h, turn)
		equal(try_it(h)["code"], "OK", "turn %d" % turn)
	var far: GameHost = mill(551)
	cable(far, "m_office/8", "m_sawsw/8")
	cable(far, "m_pc/eth0", "m_office/1")
	cable(far, "m_saw/eth0", "m_sawsw/1")
	fails(try_it(far), "CABLE_TOO_LONG", "fibre has an end as well")
	check(str(try_it(far)["plain"]).contains("551 metres"), "and it says how long it is")


func test_twins_only_clash_while_there_is_a_link() -> void:
	var h: GameHost = mill()
	cable(h, "m_office/1", "m_pc/eth0")
	cable(h, "m_office/2", "m_twin/eth0")
	cable(h, "m_office/3", "m_saw/eth0")
	at_turn(h, 0)
	fails(try_it(h), "DUPLICATE_IP", "both are there")
	at_turn(h, 9)
	fails(try_it(h), "LINK_COMES_AND_GOES", "only one is there")


func test_it_is_saved_and_nothing_new_is_in_the_save() -> void:
	var h: GameHost = mill()
	cable(h, "m_pc/eth0", "m_saw/eth0")
	var saved: Dictionary = h.to_save()
	for one: Dictionary in saved["cables"] as Array:
		equal(one.keys(), ["id", "a", "b"], "a cable is saved as before")
	var again: GameHost = host(7)
	_build(again, FAR, 70)
	check(again._sim.load_save(SaveFile.migrate(JSON.parse_string(JSON.stringify(saved)) as Dictionary)), "it loads")
	same(again.get_state(), h.get_state(), "the state")
	for turn: int in 10:
		at_turn(h, turn)
		at_turn(again, turn)
		equal(try_it(again)["code"], try_it(h)["code"], "the same after loading, turn %d" % turn)


## Only the sawmill has a yard to cross. Nowhere else does a length get in the way.
func test_only_the_sawmill_has_distances() -> void:
	var h: GameHost = clinic(true)
	for site: String in h._sim._sites:
		equal((h._sim._sites[site] as Dictionary).has("distances"), site == MillWork.MILL, site + " has distances")
	check((h.get_state()["cables"] as Array).all(func(one: Dictionary) -> bool: return not one.has("length")), "and no cable shows a length")
