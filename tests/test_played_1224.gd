extends "res://tests/case_sawmill.gd"
## What a player pointed out at the sawmill, asked in words that the release they played also understands: it could be copied into
## that version as it is, and failed there on every one. The full tests are test_mill_fault.gd and test_mill_count.gd.

const PINGS: Array = [["m_pc", "192.168.0.20"], ["m_pc", "192.168.0.1"], ["m_pc", "198.51.100.10"], ["m_saw", "192.168.0.10"], ["m_saw", "192.168.0.1"], ["m_saw", "198.51.100.10"]]
const ASKS: PackedStringArray = ["mill_no_internet", "mill_join_lost", "mill_broken", "storm_left", "storm_look"]


func _line(h: GameHost, key: String) -> String:
	return SiteLines.step(h.get_state(), {}, Guide.step(h.get_state()), key)


func _all_pings(h: GameHost) -> void:
	for way: Array in PINGS:
		does(h, PingCommand.new(way[0], way[1]))


func test_point_8_loose_plugs_are_named() -> void:
	var h: GameHost = struck(half, ["half", "worse_lightning"])
	pick_up(h)
	does(h, GoCommand.new("mill"))
	does(h, TalkCommand.new("rolf"))
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0")))
	does(h, DisconnectCableCommand.new(cable_in(h, "m_office/5")))
	does(h, UnplaceDeviceCommand.new(order_of(h, "s8_rolf")))
	check(_line(h, "say").contains("loose"), "he says: %s [%s]" % [_line(h, "say"), Guide.step(h.get_state())])
	_all_pings(h)
	check(_line(h, "say").contains("loose"), "after six pings he says: %s [%s]" % [_line(h, "say"), Guide.step(h.get_state())])


func test_point_9_a_known_cause_is_not_asked_for() -> void:
	for wrong: Array in [["m_saw", "192.168.5.20", "192.168.5.1"], ["m_saw", "192.168.0.10", "192.168.0.1"], ["m_pc", "192.168.7.7", "192.168.7.1"]]:
		var h: GameHost = shown_round()
		half(h)
		does(h, SetPcAddressCommand.new(wrong[0], wrong[1], "255.255.255.0", wrong[2], ""))
		_all_pings(h)
		check(not ASKS.has(Guide.step(h.get_state())), "%s: six pings from both houses, and the step is still %s: %s" % [wrong, Guide.step(h.get_state()), _line(h, "where")])


func test_point_9_the_storm_seen_from_the_saw_house() -> void:
	var h: GameHost = struck(half, ["half", "worse_lightning"])
	pick_up(h)
	does(h, GoCommand.new("mill"))
	does(h, TalkCommand.new("rolf"))
	_all_pings(h)
	check(not ASKS.has(Guide.step(h.get_state())), "the step is still %s: %s" % [Guide.step(h.get_state()), _line(h, "where")])


func test_point_6_no_clock_on_the_card() -> void:
	for words: String in ["walks", "walks_short"]:
		check(not SiteTalk.words("rolf/mill/" + words).contains("{time}"), SiteTalk.words("rolf/mill/" + words))


func test_point_6_rolf_asks_for_a_test() -> void:
	var h: GameHost = shown_round()
	half(h)
	see_it_stay(h)
	does(h, TalkCommand.new("rolf"))
	var ids: Array = PlaceTalk.choices(h.get_state(), "rolf").map(func(choice: Dictionary) -> String: return str(choice["id"]))
	check(ids.has("will_test"), "what can be answered: %s" % [ids])


## Asked through call, so that a version without it still compiles.
func test_point_6_ping_takes_a_count() -> void:
	var screen: GDScript = load("res://ui/pc_screen/pc_screen.gd") as GDScript
	var known: bool = screen.get_script_method_list().any(func(one: Dictionary) -> bool: return str(one["name"]) == "read_ping")
	check(known and screen.call("read_ping", PackedStringArray(["ping", "-c", "50", "1.2.3.4"])) == {"target": "1.2.3.4", "count": 50}, "ping -c is not known")


## The set is opened by one click, and nothing of it goes up on a wall by itself.
func test_point_10_the_fibre_box_installs_nothing() -> void:
	var h: GameHost = shown_round()
	fetch(h, "fibre_set")
	does(h, PlaceDeviceCommand.new(order_of(h, "fibre_set")))
	for id: String in ["m_fo", "m_fs"]:
		check(not h._sim.is_present(id), "%s is up after one click" % id)
