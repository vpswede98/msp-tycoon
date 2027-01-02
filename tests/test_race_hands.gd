extends "res://tests/case_race.gd"
## What somebody does by hand on race day: which plug an empty hand means, which drum reaches, and what a cable is called. What is seen of it is in
## tests/walk_race.gd, parts "pull" and "drums".


## The eight holes of the small switch, in its own metres, with plugs in them.
func _holes() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in 8:
		out.append(Vector3(-0.034 + 0.0143 * i, 0.014, 0.068))
	return out


func test_an_empty_hand_means_the_nearest_plug_from_every_side() -> void:
	var holes: PackedVector3Array = _holes()
	for eye: Vector3 in [Vector3(0.05, 0.7, 0.6), Vector3(-0.1, 0.8, -0.8), Vector3(0.0, 1.0, 0.05), Vector3(0.9, 0.6, -0.6)]:
		for i: int in holes.size():
			equal(RacePlay.nearest_to_the_dot(holes, eye, (holes[i] - eye).normalized()), i, "plug %d seen from %s" % [i + 1, eye])
		# The dot on the lid of the box, and not on any of them, still means one.
		check(RacePlay.nearest_to_the_dot(holes, eye, (Vector3(0.0, 0.029, -0.03) - eye).normalized()) != -1, "the lid from %s" % eye)
	equal(RacePlay.nearest_to_the_dot(PackedVector3Array(), Vector3.ZERO, Vector3.FORWARD), -1, "a box without plugs means none")


func test_a_hand_goes_in_over_the_table_and_not_through_the_cloth() -> void:
	var switch_at := Vector3(-1.13, 0.93, 0.56)
	check(not RacePlay.is_through_the_cloth(switch_at, Vector3(-0.85, 1.62, 1.32)), "from in front of the table")
	check(not RacePlay.is_through_the_cloth(switch_at, Vector3(-0.9, 1.62, 2.1)), "from a step away")
	check(not RacePlay.is_through_the_cloth(switch_at, Vector3(-1.0, 1.62, 0.0)), "from inside")
	check(RacePlay.is_through_the_cloth(switch_at, Vector3(-1.7, 1.62, 1.5)), "from beside the opening")
	check(not RacePlay.is_through_the_cloth(Vector3(18, 0.9, -12), Vector3(-0.9, 1.62, 2.1)), "a box at the finish line is not in the kiosk")


func test_the_other_drum_is_told_when_this_one_does_not_reach() -> void:
	equal(RacePlay.better_drum([8.0, 100.0], 0, 30.0), 1, "eight metres are not thirty")
	equal(RacePlay.better_drum([40.0, 100.0], 0, 30.0), -1, "forty are enough")
	equal(RacePlay.better_drum([8.0, 5.0], 0, 30.0), -1, "the other one has even less")
	equal(RacePlay.better_drum([8.0], 0, 30.0), -1, "there is no other one")
	equal(RacePlay.better_drum([8.0, 100.0], -1, INF), 1, "with nothing in the hand it is the fullest")


func test_every_box_has_a_name_that_a_cable_can_go_to() -> void:
	var things: Dictionary = RaceDay.words()["things"]
	for device: Dictionary in OutWork.read_file(RaceDay.SITES_PATH)[RaceDay.SITE]["devices"]:
		check(things.has(device["id"]), "%s has a name" % device["id"])
	check(things[RaceDay.KIOSK] != things[RaceDay.CARDS], "a cable inside the kiosk does not go from the kiosk to the kiosk")


func test_the_loop_can_be_told_from_the_others() -> void:
	var h: GameHost = race_at("storm")
	var loose: Dictionary = RaceRoads.of(h._sim, int(race(h)["loose"]))
	for road: Dictionary in race(h)["roads"]:
		var is_his: bool = int(road["id"]) == int(loose["id"])
		equal(str(road["by"]) == RaceRoads.YOU, not is_his, "who laid number %d" % road["id"])
		equal(RaceCables.colour_of(road) == RaceCables.OURS, not is_his, "its colour")
	check(RaceCables.ZEBS.get_luminance() > RaceCables.OURS.get_luminance() + 0.3, "grey is not taken for black")


func test_one_metre_is_not_metres() -> void:
	equal(RaceErrand.metres(1), "1 metre", "one")
	equal(RaceErrand.metres(0), "0 metres", "none")
	equal(RaceErrand.metres(8), "8 metres", "eight")
