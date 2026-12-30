extends "res://tests/case_zeb.gd"
## A box from Zeb's bag stands in the room where the cable is that it is put on. His cables are two metres, so nothing goes from one room to
## another but what is in the wall. Whatever works with that counts.


## A save is read as it is. What was drawn in the wrong room is put right then, so it is not the same afterwards.
func read_again(h: GameHost) -> GameHost:
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads")
	return again


func room_in(h: GameHost, thing: String) -> String:
	for one: Dictionary in call_of(h)["drawing"]["things"]:
		if str(one["id"]) == thing:
			return str(one["room"])
	return ""


## Every line that he has plugged in is inside one room.
func stays_inside(h: GameHost, what: String) -> void:
	var id: String = str(call_of(h)["id"])
	for line: Dictionary in call_of(h)["drawing"]["lines"]:
		if str(line["known"]) == "told":
			var rooms: Array = [line["a"], line["b"]].map(func(end: String) -> String: return room_in(h, ZebCall.thing_at(id, end)))
			equal(rooms[0], rooms[1], "%s: %s to %s" % [what, line["a"], line["b"]])


## The bowling hall, with everything on the drawing.
func hall() -> GameHost:
	var h: GameHost = on_phone("bowling")
	look_around(h)
	return h


func test_a_box_stands_where_its_cable_is() -> void:
	for one: Array in [["bowling", "s8", "b_desk", "desk"], ["bowling", "s8", "b_lanes", "desk"], ["bowling", "s8", "b_kiosk", "kiosk"], ["bowling", "s8", "b_card", "kiosk"], ["bowling", "r5", "b_desk", "desk"], ["bowling", "r5", "b_kiosk", "kiosk"],
			["two", "s8", "bun_shop", "bakery"], ["two", "r5", "bun_old", "bakery"]]:
		var h: GameHost = on_phone(one[0])
		if one[0] == "two":
			tell(h, ["pack", one[1], ""])
			tell(h, ["go", one[3], ""])
		look_around(h)
		tell(h, ["box", one[1], one[2]])
		equal(room_in(h, str(Zeb.info(one[0])["brings"][one[1]])), one[3], str(one))
		stays_inside(h, str(one))


## The switch at the shoe counter. The card machine can't get there without the wall, and through the wall it works.
func test_the_switch_at_the_shoe_counter() -> void:
	var h: GameHost = hall()
	tell(h, ["box", "s8", "b_desk"])
	equal(str(call_of(h)["hint"]["key"]), "free_far", "Jocke sees that it stands in the other room")
	var says: String = str(does(h, SuggestZebCommand.new("cable", "b_card", "b_s8/5", true))["text"])
	check(says.contains("two metres"), "six lanes are too far: " + says)
	check(not bool(call_of(h)["works"]), "and nothing has come of it")
	tell(h, ["cable", "b_card", "b_wall/k2"])
	equal(str(call_of(h)["hint"]["key"]), "far_end_box", "the free holes are in the switch")
	tell(h, ["cable", "b_wall/s2", "b_s8/4"])
	check(bool(call_of(h)["works"]), "the second cable in the wall ends in the switch, and it works")
	stays_inside(h, "at the shoe counter")
	check(not told_all(h).contains("dont need it"), "the switch is needed")


func told_all(h: GameHost) -> String:
	return "\n".join(PackedStringArray((call_of(h)["said"] as Array).map(func(one: Dictionary) -> String: return str(one["text"]))))


## The switch is in, but it is the camera's hole that is used.
func test_a_switch_that_does_nothing_is_not_praised() -> void:
	var h: GameHost = hall()
	tell(h, ["box", "s8", "b_desk"])
	for one: Array in WAYS["bowling"][0]:
		tell(h, one)
	check(bool(call_of(h)["works"]), "it works")
	check(told_all(h).contains("dont need it") and not told_all(h).contains("every month"), "and he says that the switch does nothing: " + told_all(h).right(200))
	h = hall()
	for one: Array in WAYS["bowling"][1]:
		tell(h, one)
	check(told_all(h).contains("every month"), "in the kiosk it is what makes it work")


## It can be moved to the other room, and then it is bare.
func test_it_can_be_moved() -> void:
	var h: GameHost = hall()
	tell(h, ["box", "s8", "b_desk"])
	tell(h, ["stand", "b_s8", "kiosk"])
	equal(room_in(h, "b_s8"), "kiosk", "it stands there now")
	stays_inside(h, "moved")


## A call from a game where the switch was always drawn in the kiosk: at the shoe counter's computer, and with a cable to the card machine.
func test_a_call_from_before() -> void:
	var h: GameHost = hall()
	tell(h, ["box", "s8", "b_desk"])
	h._sim._join("b_s8/5", "b_card/eth0")
	h._sim._settle()
	var told: Dictionary = h._sim.firm.zeb.call["told"]
	told.erase("stands:b_s8")
	for end: Array in [["b_s8/5", "b_card/eth0"], ["b_card/eth0", "b_s8/5"]]:
		told["cable:" + end[0]] = end[1]
	h = read_again(h)
	equal(room_in(h, "b_s8"), "desk", "it stands where most of its cables are")
	stays_inside(h, "loaded")
	equal([h._sim.peer_of("b_card/eth0"), bool(call_of(h)["works"])], ["", false], "and the one that went under the lanes is out")
	check(told_all(h).contains("one room to the other"), "he says so: " + told_all(h).right(200))
	var said: int = (call_of(h)["said"] as Array).size()
	h = read_again(h)
	equal((call_of(h)["said"] as Array).size(), said, "once")
	tell(h, ["cable", "b_card", "b_wall/k2"])
	tell(h, ["cable", "b_wall/s2", "b_s8"])
	check(bool(call_of(h)["works"]), "and it can be finished")
	# One that stood right is left as it was.
	h = hall()
	tell(h, ["box", "s8", "b_kiosk"])
	h._sim.firm.zeb.call["told"].erase("stands:b_s8")
	said = (call_of(h)["said"] as Array).size()
	h = read_again(h)
	equal([room_in(h, "b_s8"), (call_of(h)["said"] as Array).size()], ["kiosk", said], "in the kiosk nothing has changed")


## Whatever is said to him, in any order, no cable goes from one room to another.
func test_nothing_goes_through_a_wall() -> void:
	var rolls := RandomNumberGenerator.new()
	for id: String in ["bowling", "sewing", "two"]:
		for turn: int in 4:
			rolls.seed = 100 * turn + 7
			var h: GameHost = on_phone(id)
			if id != "sewing":
				look_around(h)
			for step: int in 25:
				if call_of(h).is_empty():
					break  # it was late, so he went home
				var can: Array = (call_of(h)["can_suggest"] as Array).filter(func(one: Dictionary) -> bool: return str(one["kind"]) in ["cable", "box", "take_out", "stand", "take_back", "pack", "go"])
				if can.is_empty():
					break
				var kinds: Array = []
				for one: Dictionary in can:
					if not kinds.has(one["kind"]):
						kinds.append(one["kind"])
				var kind: String = str(kinds[rolls.randi() % kinds.size()])
				can = can.filter(func(one: Dictionary) -> bool: return str(one["kind"]) == kind)
				var one: Dictionary = can[rolls.randi() % can.size()]
				var to: Array = one["to"]
				h.submit(SuggestZebCommand.new(kind, str(one["from"]), "" if to.is_empty() else str(to[rolls.randi() % to.size()]), true))
			if call_of(h).is_empty():
				until(h, func() -> bool: return bool(z(h)["rings"]))
				does(h, AnswerZebCommand.new())
			stays_inside(h, "%s %d" % [id, turn])


## Wherever a thing can stand, all of it is inside the frame of that room.
func test_things_are_inside_their_room() -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/zeb_calls.json"))
	var tried: int = 0
	for id: String in file["calls"]:
		var frames: Dictionary = {}
		for room: Dictionary in (file["calls"][id] as Dictionary).get("rooms", []):
			frames[room["id"]] = _rect(room["box"])
		for thing: String in file["calls"][id].get("things", {}):
			var places: Dictionary = file["calls"][id]["things"][thing].get("at_in", {})
			for room: String in places:
				if room == "":
					continue  # in no room yet
				tried += 1
				check((frames[room] as Rect2).encloses(_rect(places[room]["box"])), "%s: %s hangs out of %s" % [id, thing, room])
	check(tried >= 4, "only %d places were looked at" % tried)


func _rect(of: Array) -> Rect2:
	return Rect2(of[0], of[1], of[2], of[3])
