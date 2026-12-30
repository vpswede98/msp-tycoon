extends "res://tests/case_sawmill.gd"
## The fibre at the sawmill put up by hand: what goes where, in every order, and what is refused.


## The evening of the first job, with the box open and nothing done.
func opened() -> GameHost:
	var h: GameHost = shown_round()
	fetch(h, "fibre_set")
	does(h, PlaceDeviceCommand.new(order_of(h, "fibre_set")))
	return h


func says_no(h: GameHost, command: NetCommand, code: String, what: String) -> void:
	refused(h.submit(command), code, what)


func test_the_box_is_only_opened() -> void:
	var h: GameHost = shown_round()
	fetch(h, "fibre_set")
	says_no(h, WallBoxCommand.new("office_east", 425, 1500), "NOT_THERE", "nothing is unpacked")
	does(h, PlaceDeviceCommand.new(order_of(h, "fibre_set")))
	check(not h._sim.is_present("m_fo") and not h._sim.is_present("m_fs"), "nothing is on a wall by itself")
	step(h, "mill_fibre_walls")
	does(h, UnplaceDeviceCommand.new(order_of(h, "fibre_set")))
	step(h, "mill_fibre_box")
	equal(mill(h)["glass"], MillGlass.fresh(), "packed again")


func test_where_a_box_can_sit() -> void:
	var h: GameHost = opened()
	for wrong: Array in [["office_east", 250, 1500, "GLASS_IN_THE_WAY"], ["office_east", 10, 1500, "GLASS_NO_WALL"], ["saw_west", 1900, 1500, "GLASS_NO_SOCKET"], ["roof", 0, 0, "GLASS_NO_WALL"]]:
		says_no(h, WallBoxCommand.new(wrong[0], wrong[1], wrong[2]), wrong[3], str(wrong))
	does(h, WallBoxCommand.new("office_north", 900, 1500))
	says_no(h, WallBoxCommand.new("office_east", 425, 1500), "GLASS_ONE_HERE", "a second one in the office")
	does(h, WallBoxCommand.new("saw_front", 300, 1400))
	does(h, WallBoxCommand.new("", 0, 0, "m_fs"))
	does(h, WallBoxCommand.new("saw_east", 1650, 1500))
	for side: String in MillGlass.SIDES:
		var usual: Dictionary = MillGlass.facts_of()["usual"][side]
		equal(MillGlass.why_not_there(usual["wall"], usual["along"], usual["up"]), "", "the usual place, " + side)


## Beside something in the way it goes to the nearest place that will do, and never to one that will not.
func test_it_slides_to_where_there_is_room() -> void:
	for wall: String in MillGlass.facts_of()["walls"]:
		var long: int = int(MillGlass.facts_of()["walls"][wall]["long"])
		for along: int in range(0, long, 70):
			for up: int in range(200, 2200, 130):
				var place: Vector2i = MillGlass.nearest_place(wall, along, up, 400)
				if place.x < 0:
					continue
				equal(MillGlass.why_not_there(wall, place.x, place.y), "", "%s at %d, %d" % [wall, along, up])
				if MillGlass.why_not_there(wall, along, up) == "":
					equal(place, Vector2i(along, up), "it stays where there is room")
	for pipe: Array in [["saw_east", 1929, 1500], ["saw_east", 1530, 1500], ["office_south", 279, 900]]:
		equal(MillGlass.why_not_there(pipe[0], pipe[1], pipe[2]), "GLASS_IN_THE_WAY", "on top of a pipe: %s" % [pipe])
	check(MillGlass.nearest_place("office_east", 510, 1500, 400).x > 0, "by the edge of the cabinet")


## One thing at a time, and first what is in the house one stands in.
func test_what_is_plugged_in_next() -> void:
	var h: GameHost = opened()
	for side: String in MillGlass.SIDES:
		wall_box(h, side)
		bring_in(h, side)
	equal(MillGlass.next_plug(h.get_state(), "saw"), {"do": "fibre", "side": "saw"}, "the plug by the wall")
	does(h, FibreEndCommand.new("saw", "m_fs/fibre"))
	equal(MillGlass.next_plug(h.get_state(), "saw"), {"do": "black", "side": "saw"}, "the only socket of the computer is taken")
	equal(MillGlass.next_plug(h.get_state(), "office"), {"do": "fibre", "side": "office"}, "whoever is in the office begins there")
	_do_part(h, "old")
	equal(MillGlass.next_plug(h.get_state(), "saw"), {"do": "lan", "side": "saw"}, "and then the new one")
	does(h, ConnectCableCommand.new("m_fs/lan", "m_saw/eth0"))
	equal(MillGlass.next_plug(h.get_state(), "saw"), {"do": "fibre", "side": "office"}, "the other house")
	does(h, FibreEndCommand.new("office", "m_fo/fibre"))
	does(h, ConnectCableCommand.new("m_fo/lan", "m_office/6"))


func test_the_plugs() -> void:
	var h: GameHost = opened()
	says_no(h, FibreEndCommand.new("saw", "in"), "GLASS_DRUM_AWAY", "the drum is in the box")
	wall_box(h, "office")
	says_no(h, FibreEndCommand.new("office", "m_fo/fibre"), "GLASS_NOT_IN", "nothing has come in")
	says_no(h, ConnectCableCommand.new("m_fo/fibre", "m_fs/fibre"), "UNKNOWN_PORT", "from box to box, with none in the saw house")
	bring_in(h, "office")
	says_no(h, LayFibreCommand.new(0, 0, "sawhouse"), "GLASS_NOT_BY_HOOK", "the drum is by the hut")
	does(h, LayFibreCommand.new(0, 0, "hut"))
	does(h, FibreEndCommand.new("office", "m_fo/fibre"))
	says_no(h, WallBoxCommand.new("", 0, 0, "m_fo"), "HAS_CABLE", "with the plug in")
	bring_in(h, "saw")
	says_no(h, LayFibreCommand.new(0, 0), "GLASS_LAID", "both ends are in")
	wall_box(h, "saw")
	does(h, FibreEndCommand.new("saw", "m_fs/fibre"))
	check(MillGlass.cable(h._sim) >= 0, "a cable")
	does(h, FibreEndCommand.new("office", "in"))
	equal([MillGlass.cable(h._sim), mill(h)["glass"]["ends"]], [-1, {"office": "in", "saw": "m_fs/fibre"}], "one plug out, the other stays")


## Every order of the five parts gets there, the advice always leads on, and every stage can be saved.
func test_every_order() -> void:
	var start: Dictionary = opened().to_save()
	var orders: Array = []
	_orders([], ["box_office", "box_saw", "in_office", "in_saw", "cables"], orders)
	for order: Array in orders:
		if order.find("cables") < maxi(order.find("box_office"), order.find("box_saw")):
			continue
		var h: GameHost = host()
		check(h.load_save(start), "loads")
		for part: String in order:
			_do_part(h, part)
			check(MillGlass.fits(h._sim), "%s after %s" % [order, part])
		_finish(h, str(order))


func _orders(done: Array, left: Array, out: Array) -> void:
	if left.is_empty():
		out.append(done)
	for part: String in left:
		_orders(done + [part], left.filter(func(other: String) -> bool: return other != part), out)


func _do_part(h: GameHost, part: String) -> void:
	match part:
		"box_office", "box_saw":
			wall_box(h, part.trim_prefix("box_"))
		"in_office", "in_saw":
			bring_in(h, part.trim_prefix("in_"))
		"old":
			does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0"), "m_saw/eth0"))
			does(h, YardPlugCommand.new("office", ""))
		"cables":
			if h._sim.port_in_use("m_saw/eth0"):
				_do_part(h, "old")
			join(h, "m_office/6", "m_fo/lan")
			join(h, "m_fs/lan", "m_saw/eth0")


## The rest is done as Jocke says it.
func _finish(h: GameHost, label: String) -> void:
	for side: String in MillGlass.SIDES:
		if not str(mill(h)["glass"]["ends"][side]).contains("/"):
			does(h, FibreEndCommand.new(side, MillGlass.BOX_OF[side] + "/fibre"))
	check(bool(mill(h)["mended"]), label + ": works")
	does(h, LookCommand.new("m_saw"))
	step(h, "mill_fibre_up", label)
	for hook: String in MillGlass.hooks():
		does(h, LayFibreCommand.new(0, 0, hook))
	step(h, "show_mill", label)


## It works on the ground, he can be told, and he has it up in the morning.
func test_left_on_the_ground() -> void:
	var h: GameHost = opened()
	for part: String in ["box_saw", "in_saw", "in_office", "box_office", "old", "cables"]:
		_do_part(h, part)
	for side: String in MillGlass.SIDES:
		does(h, FibreEndCommand.new(side, MillGlass.BOX_OF[side] + "/fibre"))
	does(h, LookCommand.new("m_saw"))
	does(h, ShowWorkCommand.new("mill"))
	check(MillTalk.more(h.get_state(), "say/did_fibre").has("rolf/mill/low_fibre"), "he says what he thinks of it")
	step(h, "home_mill")
	does(h, GoCommand.new("garage"))
	rest(h)
	equal((mill(h)["glass"]["hung"] as Array).size(), 3, "on the hooks")


func test_no_power_is_said() -> void:
	var h: GameHost = shown_round()
	glass(h)
	check(bool(mill(h)["mended"]), "works")
	does(h, BoxLeadCommand.new("m_fs", false))
	var way: Dictionary = MillWork.trace(h._sim, MillWork.ORDERS)
	equal([way["code"], way["fail_device"]], ["NO_POWER", "m_fs"], "the lamp is out")
	check(str(way["check"]).contains("lead"), str(way["check"]))
	step(h, "mill_fibre_power")
	does(h, BoxLeadCommand.new("m_fs"))
	check(MillWork.off(h._sim).is_empty(), "and in again")


## Every plug that sits in something at the sawmill comes out at once, in every stage of the work.
func test_every_plug_comes_out() -> void:
	var stages: Array = [[], ["box_office"], ["box_saw"], ["box_saw", "in_saw"], ["box_office", "in_office", "in_saw", "box_saw"]]
	var start: Dictionary = opened().to_save()
	for stage: Array in stages:
		var h: GameHost = host()
		check(h.load_save(start), "loads")
		for part: String in stage:
			_do_part(h, part)
		var here: Dictionary = h.to_save()
		var devices: Dictionary = h.get_state()["devices"]
		var used: Array[String] = []
		for id: String in devices:
			if h._sim.site_of(id) == "mill" and bool(devices[id].get("present", true)):
				for port_name: String in devices[id]["ports"]:
					if h._sim.port_in_use(id + "/" + port_name):
						used.append(id + "/" + port_name)
		check(used.size() > 4, "plugs that sit in something: %s" % [used])
		for port: String in used:
			check(h.load_save(here), "loads")
			var reply: Dictionary = h.submit(DisconnectCableCommand.new(cable_in(h, port), port))
			check(bool(reply["ok"]), "%s after %s: %s" % [port, stage, reply])
			if port == "m_saw/eth0" and stage.has("box_saw"):
				reply = h.submit(YardPlugCommand.new("saw", "m_fs/lan"))
				check(bool(reply["ok"]), "the old plug in the new MC1 after %s: %s" % [stage, reply])


## Saves from before it was done by hand have everything up.
func test_an_older_save() -> void:
	var h: GameHost = shown_round()
	glass(h)
	var old: Dictionary = h.to_save()
	old["version"] = 7
	(old["firm"]["mill"] as Dictionary).erase("glass")
	check(h.load_save(old), "loads")
	check(bool(mill(h)["mended"]) and MillWork.off(h._sim).is_empty(), "works")
	equal((mill(h)["glass"]["hung"] as Array).size(), 3, "on the hooks")


## Behind the cupboard's open door there is no room for one, and he is told why. One that was put there before that was so, and one where
## a socket has come since, stay where they are, and the job can be done.
## Puts the converters of a save somewhere else, wherever in it they are written down.
func _put_boxes(it: Variant, boxes: Dictionary) -> void:
	if it is Dictionary:
		if (it as Dictionary).get("boxes", null) is Dictionary and (it["boxes"] as Dictionary).has("m_fs"):
			for id: String in boxes:
				for key: String in ["wall", "along", "up"]:
					it["boxes"][id][key] = boxes[id][key]
		for key: Variant in it:
			_put_boxes(it[key], boxes)
	elif it is Array:
		for part: Variant in it:
			_put_boxes(part, boxes)


func test_behind_the_open_door() -> void:
	var h: GameHost = opened()
	says_no(h, WallBoxCommand.new("saw_east", 570, 1100), "GLASS_BY_THE_DOOR", "behind the door")
	check(str((OutWork.read_file("res://data/command_errors.json") as Dictionary).get("GLASS_BY_THE_DOOR", "")).contains("door"), "it says so")
	says_no(h, WallBoxCommand.new("office_east", 1100, 1000), "GLASS_IN_THE_WAY", "over the socket")
	h = host()
	var old: Dictionary = SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v5_mill_box_by_door.json")) as Dictionary)
	check(h.load_save(old.duplicate(true)), "the old game loads")
	var now: Dictionary = mill(h)["glass"]["boxes"]
	equal([now["m_fs"]["wall"], now["m_fs"]["along"], now["m_fs"]["up"]], ["saw_east", 1617, 1100], "the one behind the door hangs on the other side of the cupboard")
	for id: String in now:
		equal(MillGlass.why_not_there(now[id]["wall"], now[id]["along"], now[id]["up"]), "", id + " hangs where one can be hung")
	equal(now["m_fo"]["wall"], "office_east", "the one over the socket stays on its wall")
	# Nothing else is changed by it: the same game with the boxes there from the beginning loads to the same.
	var other: GameHost = host()
	var moved: Dictionary = old.duplicate(true)
	_put_boxes(moved, now)
	check(moved != old, "the boxes are found in the save")
	check(other.load_save(moved), "the same game with them there from the beginning")
	equal(JSON.stringify(h.to_save()), JSON.stringify(other.to_save()), "and nothing else is changed")
	does(h, BoxLeadCommand.new("m_fs"))
	_do_part(h, "in_office")
	_do_part(h, "cables")
	check(h.load_save(h.to_save()), "and loads again")
	_finish(h, "from behind the door")
