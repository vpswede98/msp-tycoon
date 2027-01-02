extends "res://tests/walk_auction.gd"
## Race day with mouse and keyboard, in the gravel pit. Every metre of cable that is laid or rolled up here is walked with W held down: nobody is put down
## anywhere with a drum in the hand.
##
##   godot --path . --script res://tests/walk_race.gd -- <folder for pictures> 1920x1080 <part>
##
## told      April: the yellow lamp in the garage, the drums on the price list, and the start lamp in the office window
## ready     that morning: the garage, the map, the way there, and everybody who can be asked
## hut       the first cable: the drum up to the hut, its end in the router, down to the pipe, through it, and into the caravan
## finish    the second one, over the ramp and the plank
## kiosk     the third one, and what a drum says when it is empty
## plugs     the laptop, the timing box, the card machine and the computer in the horse box, and Micke is told
## heat      the first heat, from where they stand until they are back there
## waiting   the heats from beginning to the stop, by the rope where the card sends one, and how long that takes
## storm     the third heat, everything that stops, and the plug that has to be found
## pull      every plug in the kiosk's switch with empty hands: from in front of the table, from above and from a step away. Then the grey one comes out
## tables    cables with both ends at one place, which lie on the table there, the ditch without tracks, and the tag of what is in the caravan
## drums     a drum with too little left on it, the other one instead, and a talk with the drum in the hand
## open      a cable on the bare ground: it is driven over when they come out, and joined
## big       the break: the switch from the car, the second road, and one lamp that waits
## final     the final, the car that leaves the track, the other road, and the evening
## evening   all of it rolled up, Lasse's tin, and home
## wrong     what one does that does not work: a used port, the drum put down on the way, back along the cable, a plug that is dropped, the car before the
##           evening
## stands    somebody on the track, and a game that is left in the middle of a heat
## rate      pictures a second with everybody there and four cars driving, on each preset. No other part of it. Headed, and with nothing else running

const RACE := "res://tests/case_race.gd"
const TO_WEST: Array[Vector3] = [Vector3(18.5, 0, 1.0), Vector3(11.0, 0, -0.6), Vector3(0.5, 0, 0.2)]
const TO_HUT: Array[Vector3] = [Vector3(-8.0, 0, -1.2), Vector3(-25.2, 0, 1.0), Vector3(-37.0, 0, 10.8), Vector3(-48.0, 0, 19.4), Vector3(-49.5, 0, 20.5),
	Vector3(-52.6, 0, 21.4), Vector3(-54.25, 0, 22.3), Vector3(-54.25, 0, 24.9), Vector3(-54.28, 0, 26.9)]
const TO_VAN: Array[Vector3] = [Vector3(11.8, 0, -1.2), Vector3(18.0, 0, 1.4), Vector3(23.8, 0, 2.3), Vector3(26.0, 0, 3.2)]
const OVER_THE_RAMP: Array[Vector3] = [Vector3(23.8, 0, 2.3), Vector3(14.5, 0, 1.3), Vector3(9.4, 0, 1.4), Vector3(4.6, 0, 1.4)]
const BY_PIPE_WEST := Vector3(2.35, 0, -3.35)
const BY_PIPE_EAST := Vector3(11.3, 0, -3.3)
const BY_DRUMS := Vector3(21.3, 0, 3.8)
## Round Micke, who stands between the drums and the door of the caravan.
const TO_DOOR: Array[Vector3] = [Vector3(21.6, 0, 2.2), Vector3(23.8, 0, 2.3)]


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 2.0
	await wait(0.3)
	await stop_game()
	_case = (load(RACE) as GDScript).new()
	await call("_part_" + mode)
	print("WALK_RACE %s passed=%d failed=%d" % [mode, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func race() -> Dictionary:
	return firm()["race"]


func track() -> RacePlay:
	return play() as RacePlay


func at(stage: String) -> GameHost:
	return _case.call("race_at", stage) as GameHost


# ---------------------------------------------------------------------------
# On foot

## The ground is not flat, and nobody stands under it.
func look(from: Vector3, point: Vector3) -> void:
	if places().at != "track":
		await super(from, point)
		return
	from.y = track().floor_under(from)
	player.global_position = from
	player.velocity = Vector3.ZERO
	await turn_to(point)


func reach(spot: Interactable) -> bool:
	if places().at != "track":
		return await super(spot)
	for here: Vector3 in _free_by(spot):
		await look(here, _middle_of(spot))
		if game.call("_look_target") == spot and not prompt().is_empty():
			return true
	check("%s %s can be reached" % [spot.kind, spot.target], false, _sees())
	return false


func _middle_of(spot: Interactable) -> Vector3:
	return spot.along[0] if not spot.along.is_empty() else spot.global_position


## The places by it where somebody can stand with nothing in between, the nearest to the player first.
func _free_by(spot: Interactable) -> Array[Vector3]:
	var there: Vector3 = _middle_of(spot)
	var near: float = 0.45 if spot.kind == "person" else 0.0
	var free: Array[Vector3] = []
	for far: float in [0.6, 0.8, 1.05, 1.35, 1.7]:
		for turn: int in 16:
			var here: Vector3 = Vector3(there.x, 0, there.z) + Vector3.FORWARD.rotated(Vector3.UP, TAU * float(turn) / 16.0) * far
			here.y = track().floor_under(here)
			var eyes: Vector3 = here + Vector3(0, 1.62, 0)
			if _is_floor(here) and eyes.distance_to(there) < spot.reach and not _is_hidden(spot, here, near):
				free.append(here)
	free.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(player.global_position) < b.distance_to(player.global_position))
	return free


## The game's own rule: one reaches over a table and not through a wall. A person is looked at, so there nothing stands between.
func _is_hidden(spot: Interactable, here: Vector3, near: float) -> bool:
	if spot.kind == "person":
		return _is_in_the_way(here, _middle_of(spot), near)
	return track().is_behind_a_wall(spot, here + Vector3(0, 1.62, 0))


func turn_to(point: Vector3) -> void:
	for i: int in 4:
		var to: Vector3 = point - player.camera().global_position
		player.set("_yaw", atan2(-to.x, -to.z))
		player.set("_pitch", atan2(to.y, Vector2(to.x, to.z).length()))
		await physics_frame
		await physics_frame
		await process_frame


## W held down all the way.
func go(points: Array) -> void:
	var from: Vector3 = player.global_position
	var there: bool = await _steps(points)
	check("walks from %s to %s" % [_place_text(from), _place_text(points[-1])], there, str(player.global_position))


func _steps(points: Array) -> bool:
	var way: Array[Vector3] = []
	way.assign(points)
	var there: bool = await walk(way)
	key(KEY_W, false)
	return there


static func _place_text(at_place: Vector3) -> String:
	return "(%.1f, %.1f)" % [at_place.x, at_place.z]


## In the metres of the caravan, the kiosk, the horse box or the finish line.
func by(thing: String, x: float, z: float) -> Vector3:
	return (track().out.models[thing] as Node3D).global_transform * Vector3(x, 0, z)


func into_the_van() -> Array:
	return [by("caravan", -0.86, 2.2), by("caravan", -0.86, 1.2), by("caravan", -0.74, 0.25)]


func out_of_the_van() -> Array:
	return [by("caravan", -0.86, 0.3), by("caravan", -0.86, 1.2), by("caravan", -0.86, 2.4)]


## From where he stands, without a step, or with a few that he walks.
func click_from_here(kind: String, target: String, wanted: String, picture: String = "") -> void:
	var spot: Interactable = spot_of(kind, target)
	check("%s %s is there" % [kind, target], spot != null)
	if spot == null:
		return
	await turn_to(_middle_of(spot))
	if game.call("_look_target") != spot:
		for here: Vector3 in _free_by(spot).slice(0, 5):
			await _steps([here])
			await turn_to(_middle_of(spot))
			if game.call("_look_target") == spot:
				break
	check("%s %s: %s" % [kind, target, prompt()], game.call("_look_target") == spot and prompt().begins_with(wanted), _sees())
	if picture != "":
		await wait(0.3)
		await snap(picture)
	await click_world()
	await wait(0.5)


func right_click() -> void:
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.5)


func _notes() -> void:
	print("        %s: %s   %s" % [step(), _card(), mark_texts()])


func _starts(h: GameHost, wanted: String) -> void:
	await _begin(h)
	await now_at(wanted)
	_notes()


## A look at something from somewhere, and a picture of it.
func _view(picture: String, from: Vector3, point: Vector3) -> void:
	await look(from, point)
	await wait(0.5)
	await snap(picture)


# ---------------------------------------------------------------------------
# Before the day

func _part_told() -> void:
	await _starts(at("told"), "race_order")
	await snap("garage")
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	await wait(0.5)
	var shop: Sheet = sheet("_shop_sheet")
	var button: Button = button_with(shop, "", "item", str(RaceDay.value("item")))
	check("the drums are on the list", button != null)
	await snap("price_list")
	if button != null:
		await mouse(centre_of(button))
		await wait(0.5)
	await snap("ordered")
	await esc_closes("_shop_sheet")
	check("they are ordered", step() != "race_order", step())
	await wait(1.0)
	_notes()
	if step() == "race_yellow":
		await _yellow_lamp()
	else:
		check("the yellow lamp is told", (firm()["seen"] as Dictionary).has(GuideRace.YELLOW), step())
	await drive("office", Vector3(0.0, 0, 2.2))
	await wait(1.5)
	_notes()
	if bool(race()["has_lamp"]):
		await now_at("race_lamp")
		await use_spot("race_lamp", "race_lamp", "start_lamp")
		check("it is taken down", str(race()["lamp"]) == RaceDay.TAKEN, str(race()["lamp"]))
		await wait(1.0)
		await snap("empty_nail")


func _yellow_lamp() -> void:
	var port: String = GuideRace.yellow_port(state())
	await _tag("yellow")
	var spot: Interactable = spot_of("port", port)
	check("the port is there: " + port, spot != null)
	if spot == null:
		return
	await reach(spot)
	await wait(0.3)
	await snap("yellow_lamp")
	check("it is looked at, and not pulled out", prompt().begins_with("Look at the yellow lamp"), prompt())
	var peer: String = _port(port)["peer"]
	await click_world()
	check("said once", await until(func() -> bool: return step() != "race_yellow"), step())
	check("the cable is still there", str(_port(port)["peer"]) == peer, str(_port(port)))


func _port(name: String) -> Dictionary:
	return device(name.get_slice("/", 0))["ports"][name.get_slice("/", 1)]


func _part_ready() -> void:
	await _starts(at("ready"), "race_go")
	await snap("that_morning")
	await drive("track", Vector3(0.0, 0, 2.2))
	check("in the gravel pit", places().at == "track", places().at)
	await now_at("race_meet")
	_notes()
	await snap("arrived")
	await _view("field", Vector3(24.0, 0, 9.0), Vector3(0.0, 1.0, -10.0))
	await _view("caravan", Vector3(25.0, 0, 0.6), Vector3(26.0, 1.2, 6.0))
	await _view("kiosk", Vector3(-13.6, 0, 0.2), Vector3(-18.0, 1.2, 4.0))
	await _view("finish", Vector3(5.4, 0, -3.2), Vector3(1.5, 1.2, -8.0))
	await _view("horse_box", Vector3(38.5, 0, 9.5), Vector3(44.0, 1.4, 14.0))
	await _view("cars", Vector3(8.0, 0, 16.5), Vector3(6.0, 0.6, 6.0))
	await _view("car", Vector3(31.5, 0, 14.5), Vector3(35.4, 0.8, 18.2))
	for who: String in ["micke", "jocke", "zeb", "rolf", "gittan", "bengan", "lasse"]:
		await _ask(who)
	check("and then it is about the first cable", step() == "race_hut", step())
	_notes()


## What he says, and the picture of him saying it.
func _ask(who: String) -> void:
	if not await reach(play().get("_talk_spots")[who] as Interactable):
		return
	await click_world()
	check("%s talks" % who, await until(func() -> bool: return talk().is_open, 3.0), _sees())
	if not talk().is_open:
		return
	await wait(0.6)
	await snap("talk_" + who)
	print("        %s: %s" % [who, await hear_out()])
	await end_talk()


# ---------------------------------------------------------------------------
# The cables

func _take_drum(which: int, from: Vector3) -> void:
	await look(from, _drum_at(which))
	await click_from_here(RaceDrums.DRUM, str(which), "Take the drum")
	check("it is in the hand", track().drums.carried == which, str(track().drums.carried))


func _drum_at(which: int) -> Vector3:
	return (track().drums.drums[which] as Node3D).global_position + Vector3(0, 0.25, 0)


## With the first one laid already.
func _with_the_first() -> GameHost:
	var h: GameHost = at("field")
	_case.call("lay", h, "t_router/lan1", "t_van/1", "pipe", 0)
	h.submit(ConnectCableCommand.new("t_laptop/eth0", "t_van/4"))
	return h


func _part_hut() -> void:
	await _starts(at("field"), "race_hut")
	await _tag("drum")
	var began: int = Time.get_ticks_msec()
	await _take_drum(0, Vector3(21.5, 0, 4.4))
	await wait(0.8)
	await snap("drum_in_hand")
	_notes()
	await go(TO_WEST + TO_HUT.slice(0, 5))
	await snap("to_the_hut")
	await go(TO_HUT.slice(5, 7))
	if not bool(track().room.call("is_door_open", "hut")):
		await click_from_here("door", "hut", "Open the door", "hut_door")
		await wait(1.3)
	await go(TO_HUT.slice(7))
	await _tag("The cable goes in here")
	await click_from_here("port", "t_router/lan1", "Plug in the end of the cable", "router")
	check("one end is in", track().drums.trails[0] != null)
	_notes()
	await wait(0.5)
	await snap("end_in_router")
	var down: Array = TO_HUT.duplicate()
	down.reverse()
	await go(down.slice(1, 5))
	await turn_to(Vector3(-52.7, 3.6, 27.4))
	await wait(0.4)
	await snap("out_of_the_hut")
	print("        left on the drum: %.1f" % track().drums.left(0))
	await go(down.slice(5) + [Vector3(-0.5, 0, -1.7), BY_PIPE_WEST])
	await click_from_here("look", "race_pipe_west", "Let the drum through", "pipe_west")
	check("it lies on the other side", track().drums.carried == -1)
	await wait(0.6)
	await snap("through")
	check("the card says to pick it up again", _card().contains("Pick up the drum again"), _card())
	await go([Vector3(4.6, 0, -2.2), Vector3(9.2, 0, -2.2), BY_PIPE_EAST])
	await turn_to(_drum_at(0))
	await wait(0.3)
	await snap("pipe_east")
	await click_from_here(RaceDrums.DRUM, "0", "Take the drum")
	await go(TO_VAN)
	print("        left on the drum: %.1f" % track().drums.left(0))
	await turn_to(Vector3(11.3, 0.0, -4.0))
	await wait(0.4)
	await snap("the_way_it_lies")
	await go(into_the_van())
	await click_from_here("port", "t_van/1", "Plug in the other end", "caravan_switch")
	check("the cable is laid", (race()["roads"] as Array).size() == 1, str(race()["roads"]))
	if not (race()["roads"] as Array).is_empty():
		var road: Dictionary = race()["roads"][0]
		check("through the pipe", str(road["past"]) == RaceRoads.PIPE, str(road["past"]))
		print("        %d metres, %d left, in %.0f seconds" % [int(road["metres"]), int(race()["drums"][0]), (Time.get_ticks_msec() - began) / 1000.0])
	await wait(0.8)
	await snap("both_ends_in")
	_notes()
	check("and the next is the laptop", step() == "race_laptop", step())
	await right_click()
	check("the drum is on the floor", track().drums.carried == -1)
	await snap("drum_down")


func _part_finish() -> void:
	var h: GameHost = _with_the_first()
	h.submit(ConnectCableCommand.new("t_times/eth0", "t_fin/2"))
	await _starts(h, "race_finish")
	await _take_drum(1, BY_DRUMS)
	await go(Array(TO_DOOR) + into_the_van())
	await _means_a_free_port("t_van", [by("caravan", -0.74, 0.25), by("caravan", -0.62, 0.62), by("caravan", -0.80, 0.50)], "van_from_above")
	await _stops_at_the_curtain()
	await click_from_here("port", "t_van/2", "Plug in the end of the cable", "from_the_caravan")
	_no_cable_through_a_wall()
	await go(out_of_the_van())
	await turn_to(by("caravan", 0.3, 1.0) + Vector3(0, 1.1, 0))
	await snap("out_through_the_window")
	await go(OVER_THE_RAMP)
	await turn_to(Vector3(7.0, 0.0, 1.4))
	await wait(0.4)
	await snap("over_the_ramp")
	await go([Vector3(0.5, 0, -0.4), Vector3(-2.6, 0, -2.4), Vector3(-2.6, 0, -4.8)])
	await snap("on_the_plank")
	await go([Vector3(-2.6, 0, -7.0), by("finish", -0.3, 1.0)])
	await _means_a_free_port("t_fin", [by("finish", 0.0, 0.75), by("finish", 0.75, 0.55), by("finish", -0.9, 0.4), by("finish", 0.3, -0.8)], "fin_from_above")
	await click_from_here("port", "t_fin/1", "Plug in the other end", "finish_switch")
	check("it is laid", (race()["roads"] as Array).size() == 2, str(race()["roads"]))
	print("        ", (race()["roads"] as Array)[-1])
	check("over the ramp", str((race()["roads"] as Array)[-1]["past"]) == RaceRoads.RAMP, str((race()["roads"] as Array)[-1]["past"]))
	await right_click()
	_notes()
	await _view("the_way_it_lies", Vector3(-6.0, 0, -0.6), Vector3(1.0, 0.0, -6.5))
	await _view("the_way_out", Vector3(4.2, 0, 4.6), Vector3(8.0, 0.0, -1.0))


## A cable in the hand, and the dot on the box or on the plug that sits in it: a free port is meant, from wherever somebody stands by it.
func _means_a_free_port(box: String, places_by: Array, picture: String) -> void:
	var view: DeviceView = game.get("_devices")[box]
	for i: int in places_by.size():
		var here: Vector3 = places_by[i]
		for what: String in ["the box", "its plug"]:
			await look(here, view.global_position + Vector3(0, 0.03, 0) if what == "the box" else _used_port(view).global_position)
			var meant := game.call("_look_target") as Interactable
			check("%s from place %d: a free port for %s" % [box, i + 1, what], meant != null and meant.kind == "port" and meant.target.begins_with(box) and int(game.call("_port_info", meant.target).get("cable_id", -1)) == -1 and prompt().begins_with("Plug in"), _sees())
			if track().ways.models["finish"].global_position.distance_to(player.global_position) < 3.0:
				var eye: Vector3 = track().ways.models["finish"].global_transform.affine_inverse() * player.camera().global_position
				check("the eyes are under the roof", eye.y < 1.95, str(eye))
		await snap("%s_%d" % [picture, i + 1])


## From every port in the caravan and at the finish line, in every lane: out by the window and not through the sheets beside it, and round the timing box and
## not through it.
func _no_cable_through_a_wall() -> void:
	var ways: RaceWays = track().ways
	var through: Array[String] = []
	var van: Transform3D = ways.models["caravan"].global_transform.affine_inverse()
	var wall: float = (van * ways.mark("caravan", "CableIn_1i")).z + 0.014
	for box: String in ["t_van", "t_laptop"]:
		for port: String in game.get("_devices")[box].port_names:
			for lane: int in RaceWays.LANES:
				for point: Vector3 in ways.down(game.call("_mouth", box + "/" + port), "caravan", lane):
					var at: Vector3 = van * point
					if at.z > wall - 0.004 and at.z < wall + 0.05 and (at.x < 0.5 or at.x > 1.42):
						through.append("%s/%s lane %d %s" % [box, port, lane, at])
						break
	check("no cable goes through the caravan's wall beside the window", through.is_empty(), str(through))
	through.clear()
	for lane: int in RaceWays.LANES:
		for point: Vector3 in ways.down(game.call("_mouth", "t_times/eth0"), "finish", lane):
			var at: Vector3 = ways.models["finish"].global_transform.affine_inverse() * point
			if RacePlay.TIMES_BOX.grow(-0.015).has_point(at):
				through.append("lane %d %s" % [lane, at])
				break
	check("no cable goes through the timing box", through.is_empty(), str(through))


func _used_port(view: DeviceView) -> Interactable:
	for port: String in view.port_names:
		if int(game.call("_port_info", view.device_id + "/" + port).get("cable_id", -1)) != -1:
			return view.get_node("Port_" + port) as Interactable
	return view.get_node("Port_" + view.port_names[0]) as Interactable


## The wall behind the door of the caravan has no floor on its other side.
func _stops_at_the_curtain() -> void:
	await turn_to(by("caravan", -1.9, -0.1) + Vector3(0, 1.6, 0))
	key(KEY_W, true)
	await wait(1.2)
	key(KEY_W, false)
	var at_x: float = (track().out.models["caravan"].global_transform.affine_inverse() * player.global_position).x
	check("nobody walks through the curtain in the caravan", at_x > -1.12, str(at_x))
	await snap("at_the_curtain")
	await go([by("caravan", -0.74, 0.25)])


func _part_kiosk() -> void:
	var h: GameHost = _with_the_first()
	_case.call("lay", h, "t_van/2", "t_fin/1", "pipe", 1)
	h.submit(ConnectCableCommand.new("t_times/eth0", "t_fin/2"))
	await _starts(h, "race_kiosk")
	await _take_drum(1, BY_DRUMS)
	await go(Array(TO_DOOR) + into_the_van())
	await click_from_here("port", "t_van/3", "Plug in the end of the cable")
	await go(out_of_the_van() + Array(OVER_THE_RAMP) + [Vector3(0.6, 0, 0.2), Vector3(-20.6, 0, 0.5), Vector3(-21.6, 0, 2.6), Vector3(-21.4, 0, 5.8)])
	print("        left on the drum: %.1f" % track().drums.left(1))
	await go([by("kiosk", 1.0, -1.8), by("kiosk", 0.95, -0.7)])
	await click_from_here("port", "t_kio/1", "Plug in the other end", "kiosk_switch")
	check("it is laid", (race()["roads"] as Array).size() == 3, str(race()["roads"]))
	await right_click()
	_notes()
	await _view("the_kiosk", Vector3(-12.5, 0, -0.8), Vector3(-19.0, 0.4, 5.2))


# ---------------------------------------------------------------------------
# What stands at each end

func _short(from: String, to: String, picture: String = "") -> void:
	await reach(spot_of("port", from))
	await wait(0.2)
	if picture != "":
		await snap(picture)
	await click_world()
	await wait(0.3)
	check("a cable from %s is in the hand" % from, game.get("_held") != null, _sees())
	await reach(spot_of("port", to))
	await wait(0.2)
	await click_world()
	await wait(0.5)
	check("%s to %s" % [from, to], str(_port(from)["peer"]) == to, str(_port(from)))


func _part_plugs() -> void:
	await _starts(at("laid"), "race_laptop")
	await _tag("In the caravan")
	await look(by("caravan", -0.74, 0.25), by("caravan", 0.66, 0.0) + Vector3(0, 1.2, 0))
	await wait(0.3)
	await _tag("Its network port")
	await _short("t_laptop/eth0", "t_van/4", "laptop")
	await now_at("race_times")
	await _short("t_times/eth0", "t_fin/2", "timing_box")
	await now_at("race_cards")
	player.global_position = by("kiosk", 0.95, -0.7)      # from inside, and not through the flap
	await _short("t_cards/eth0", "t_kio/2", "card_machine")
	await now_at("race_sheet")
	_notes()
	# This one is walked: twenty metres of ordinary cable.
	await reach(spot_of("port", "t_screen/eth0"))
	await snap("horse_box_inside")
	await click_world()
	await wait(0.3)
	await go([by("sheet", 1.5, -0.71), by("sheet", 2.6, -0.6), Vector3(36.0, 0, 5.6), Vector3(30.0, 0, 3.0)] + into_the_van())
	await click_from_here("port", "t_van/5", "", "screen_in_switch")
	check("all of it works", bool(race()["all"]), str(race().get("missing", "")))
	await now_at("race_start")
	_notes()
	await _view("ordinary_cable", Vector3(35.0, 0, 3.4), Vector3(30.0, 0.0, 4.0))
	await sit("t_laptop")
	await wait(1.0)
	await snap("mickes_laptop")
	await stand()
	await _view("the_sheet", Vector3(38.6, 0, 9.0), Vector3(43.4, 1.7, 13.4))
	await _tell_micke()


func _tell_micke() -> void:
	await reach(play().get("_talk_spots")["micke"] as Interactable)
	await click_world()
	check("he listens", await until(func() -> bool: return talk().is_open, 3.0))
	print("        micke: ", await hear_out())
	await snap("micke")
	print("        micke: ", await say("begin"))
	if talk().is_open:
		await end_talk()
	check("they begin", await until(func() -> bool: return str(race()["state"]) in [RaceDay.HEATS, RaceDay.FINAL], 6.0), str(race()["state"]))


# ---------------------------------------------------------------------------
# The race

func _is_heat(what: int, seconds: float) -> bool:
	return await until(func() -> bool: return track() != null and track().heats.is_now == what, seconds)


func _part_heat() -> void:
	await _starts(at("heats"), "race_heats")
	await look(Vector3(11.6, 0, 3.0), Vector3(7.0, 0.6, -1.0))
	var first: Node3D = track().heats.cars[int(RaceHeats.DRIVE[0][1])] as Node3D
	check("they come out", await until(func() -> bool: return first.global_position.z < 1.0, 25.0), str(first.global_position))
	await snap("they_come_out")
	await look(Vector3(-4.6, 0, -1.6), Vector3(3.0, 0.8, -14.0))
	check("they stand on the line", await _is_heat(RaceHeats.Is.READY, 40.0))
	await snap("on_the_line")
	check("and go", await _is_heat(RaceHeats.Is.RACE, 12.0))
	await wait(1.4)
	await snap("off")
	await look(Vector3(20.0, 0, -0.8), Vector3(40.0, 0.6, -24.0))
	await wait(12.0)
	await snap("in_the_corner")
	await _view("clock_on_the_sheet", Vector3(38.6, 0, 9.0), Vector3(43.4, 1.7, 13.4))
	await look(Vector3(-4.6, 0, -1.6), Vector3(1.0, 0.8, -14.0))
	check("somebody wins", await until(func() -> bool: return int(race()["beat"]) == 2, 90.0), str(race()["beat"]))
	await snap("over_the_line")
	await _is_said("is over", 6.0)
	await look(Vector3(38.6, 0, 9.0), Vector3(43.4, 1.7, 13.4))
	await wait(3.0)
	await snap("winner_on_the_sheet")
	check("they drive back", await until(func() -> bool: return track().heats.is_now in [RaceHeats.Is.BACK, RaceHeats.Is.IDLE, RaceHeats.Is.OUT], 30.0))
	await look(Vector3(11.6, 0, 3.0), Vector3(6.0, 0.6, -2.0))
	await wait(8.0)
	await snap("back_again")


func _part_waiting() -> void:
	await _starts(at("heats"), "race_heats")
	var began: int = Time.get_ticks_msec()
	await _view("where_is_it", by("caravan", -0.86, 3.0), RacePlay.CORNER)
	check("the corner is pointed out", mark_texts().has("The third corner"), str(mark_texts()))
	await go([Vector3(21.0, 0, 0.0), Vector3(17.2, 0, -5.8)])
	await look(Vector3(17.2, 0, -5.8), Vector3(20.0, 0.8, -15.0))
	await snap("by_the_rope")
	await _is_said("sonja ek is first", 70.0)
	await snap("halfway")
	check("everything stops", await until(func() -> bool: return str(race()["state"]) == RaceDay.STORM, 240.0), str(race()["state"]))
	print("        from the first key to the stop: %.0f s" % ((Time.get_ticks_msec() - began) / 1000.0))


func _part_storm() -> void:
	var h: GameHost = at("heats")
	for _beat: int in 3:
		_case.call("next", h)
	await _starts(h, "race_heats")
	await look(by("caravan", -0.74, 0.25), _box(RaceDay.VAN))
	check("they stand on the line", await _is_heat(RaceHeats.Is.READY, 45.0))
	check("and go", await _is_heat(RaceHeats.Is.RACE, 12.0))
	check("everything stops", await until(func() -> bool: return str(race()["state"]) == RaceDay.STORM, 40.0), str(race()["state"]))
	await wait(0.4)
	await snap("lamps_1")
	await wait(0.13)
	await snap("lamps_2")
	await _is_said("stop, stop", 6.0)
	await now_at("race_storm")
	await wait(4.0)
	_notes()
	check("no tag gives it away", not Array(mark_texts()).any(func(text: String) -> bool: return text.contains("plug") or text.contains("cable")), str(mark_texts()))
	await look(Vector3(-4.6, 0, -1.6), Vector3(-20.0, 0.8, -14.0))
	await wait(1.0)
	await snap("they_stand_still")
	for who: String in ["zeb", "micke", "rolf", "gittan", "bengan"]:
		await _ask(who)
	var road: Dictionary = track().cables.road(int(race()["loose"]))
	print("        the one he plugged in: ", road)
	await _view("one_too_many", Vector3(-6.0, 0, -0.6), Vector3(-15.0, 0.0, 2.0))
	await reach(spot_of("port", str(road["b"])))
	await snap("the_plug")
	check("it says where the cable goes", prompt().begins_with("Pull the plug"), prompt())
	await click_world()
	check("it stops flashing", await until(func() -> bool: return str(race()["state"]) == RaceDay.MENDED, 4.0), str(race()["state"]))
	await wait(0.4)
	await snap("plug_in_hand")
	await right_click()
	await wait(0.6)
	await snap("plug_in_the_grass")
	_notes()
	await now_at("race_again")
	check("Jocke tells what it was", await until(func() -> bool: return _spoken().begins_with("There, the clock"), 12.0), _spoken())
	var told: float = float(game.get("_line_ends_at"))
	check("and nobody talks in the middle of it", not await until(func() -> bool: return not _spoken().begins_with("There, the clock"), told - float(game.call("_now")) - 1.0), _spoken())
	await snap("told_why")
	check("they line up again", await _is_heat(RaceHeats.Is.READY, 70.0))
	await snap("once_more")


func _part_pull() -> void:
	await _starts(at("storm"), "race_storm")
	await wait(1.0)
	var box: Vector3 = _box(RaceDay.KIOSK) + Vector3(0, 0.02, 0)
	var loose: Dictionary = track().cables.road(int(race()["loose"]))
	var places_by: Dictionary[String, Vector3] = {"in_front": by("kiosk", -0.85, 1.32), "in_front_right": by("kiosk", -0.45, 1.35), "above": by("kiosk", -1.0, 0.02), "a_step_away": by("kiosk", -0.9, 2.1), "a_step_inside": by("kiosk", -0.95, -0.75)}
	for place: String in places_by:
		await look(places_by[place], box)
		await wait(0.3)
		await snap(place)
		print("        %s, %.2f m: %s | %s" % [place, player.camera().global_position.distance_to(box), prompt(), _second_line()])
		check("%s: the box is a plug to pull, or a step is asked for: %s" % [place, prompt()], prompt().begins_with("Pull the plug") or prompt() == "Step closer", _sees())
		for port: String in ["t_kio/1", "t_kio/2", str(loose["b"])]:
			var spot: Interactable = spot_of("port", port)
			await turn_to(spot.global_position + spot.global_basis.z * 0.02)
			check("%s: %s is meant: %s" % [place, port, prompt()], prompt() == "Step closer" or prompt().begins_with("Pull the plug") and game.call("_look_target") == spot, _sees())
	# Nothing that lies behind the tent is named through its cloth.
	for low: float in [0.1, 0.35, 0.6, 0.8]:
		for across: float in [-1.3, -0.7, 0.0]:
			await look(by("kiosk", -0.5, 1.5), by("kiosk", across, 0.0) + Vector3(0, low, 0))
			check("no cable is seen through the cloth at %.1f, %.1f" % [across, low], not prompt().begins_with("The cable") and not prompt().begins_with("Pick up"), prompt())
	# And nothing is pulled out through the cloth beside the opening.
	for from: float in [-1.7, -2.1]:
		await look(by("kiosk", from, 1.5), box)
		check("not through the cloth from %.1f" % from, prompt() == "", _sees())
	await _view("grey", Vector3(-12.0, 0, 1.5), Vector3(-15.0, 0.0, 2.0))
	# From a step away one click goes up to it, and the next one pulls it.
	var spot: Interactable = spot_of("port", str(loose["b"]))
	await look(places_by["a_step_away"], spot.global_position)
	for _try: int in 3:
		if str(race()["state"]) != RaceDay.STORM:
			break
		await turn_to(spot.global_position)
		print("        %s | %s" % [prompt(), _second_line()])
		if prompt().begins_with("Pull the plug"):
			check("it says that it is not one of his own", _second_line().contains("grey") and _second_line().contains("finish line"), _second_line())
		await click_world()
		await wait(1.6)
	check("with empty hands from the front it comes out", str(race()["state"]) == RaceDay.MENDED, str(race()["state"]))
	await snap("out")


func _part_tables() -> void:
	var h: GameHost = _with_the_first()
	h.submit(DisconnectCableCommand.new(int(h.get_state()["devices"]["t_laptop"]["ports"]["eth0"]["cable_id"])))
	_case.call("lay", h, "t_van/3", "t_kio/1", "ramp", 1)
	_case.call("does", h, LayCableCommand.new("t_laptop/eth0", "t_van/4", "", 2, 0))
	_case.call("does", h, LayCableCommand.new("t_cards/eth0", "t_kio/2", "", 2, 0))
	_case.call("does", h, LayCableCommand.new("t_times/eth0", "t_fin/2", "", 2, 0))
	await _starts(h, "race_finish")
	await _view("laptop", by("caravan", -0.74, 0.25), by("caravan", 0.66, 0.1) + Vector3(0, 1.15, 0))
	await _view("laptop_back", by("caravan", -0.74, 0.75), by("caravan", 0.8, 0.0) + Vector3(0, 1.2, 0))
	await _view("cake", by("kiosk", -0.35, 1.45), by("kiosk", -0.6, 0.5) + Vector3(0, 0.9, 0))
	await _view("cake_inside", by("kiosk", -0.9, -0.5), by("kiosk", -0.6, 0.4) + Vector3(0, 0.9, 0))
	check("it is on the table", not track().ways.within_what(track().cables.seen_at(int((race()["roads"] as Array)[-2]["id"]), Vector2.ZERO)) == "")
	await _view("times_back", by("finish", 0.1, -0.95), by("finish", 0.0, 0.0) + Vector3(0, 0.85, 0))
	await _view("from_outside", by("caravan", -0.3, 4.2), by("caravan", -0.3, 1.0) + Vector3(0, 1.6, 0))
	await _view("ditch", Vector3(12.6, 0, -3.0), Vector3(13.0, -0.8, -4.6))
	await _view("ditch_west", BY_PIPE_WEST, Vector3(1.2, -0.8, -4.8))


func _second_line() -> String:
	return str((game.get("_hud").get("_tag") as Node).find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text if label.visible else ""))


func _part_drums() -> void:
	var h: GameHost = _with_the_first()
	await _starts(h, "race_finish")
	var left: float = track().drums.left(0)
	print("        left: %.1f and %.1f" % [left, track().drums.left(1)])
	await _take_drum(0, Vector3(21.5, 0, 4.4))
	await wait(0.6)
	_notes()
	check("the card says that it isn't enough", _card().contains("Take the other drum"), _card())
	await snap("not_enough")
	await look(Vector3(21.3, 0, 3.8), _drum_at(1))
	check("the other one can be taken: " + prompt(), prompt().begins_with("Take this drum instead"), _sees())
	await snap("instead")
	await click_world()
	await wait(0.8)
	check("and is", track().drums.carried == 1, str(track().drums.carried))
	_notes()
	check("the card goes on", not _card().contains("other drum"), _card())
	for who: String in ["micke", "rolf"]:
		if await reach(play().get("_talk_spots")[who] as Interactable):
			await click_world()
			check("%s talks to somebody with a drum" % who, await until(func() -> bool: return talk().is_open, 3.0), _sees())
			await end_talk()
			await wait(0.4)
	check("it is still in the hand", track().drums.carried == 1, str(track().drums.carried))
	await look(by("caravan", -0.74, 0.25), _box(RaceDay.VAN))
	await wait(0.9)
	await snap("drum_by_the_switch")
	await right_click()
	check("and can be put down", track().drums.carried == -1, str(track().drums.carried))
	await stop_game()
	await _starts(at("works"), "race_start")
	await _take_drum(1, Vector3(21.5, 0, 4.4))
	await wait(0.5)
	_notes()
	check("the card still says where Micke is", _card().contains("Micke stands"), _card())


func _box(id: String) -> Vector3:
	return (track().get("_devices")[id] as Node3D).global_position


func _part_open() -> void:
	var h: GameHost = at("field")
	_case.call("lay", h, "t_router/lan1", "t_van/1", "pipe", 0)
	_case.call("lay", h, "t_van/2", "t_fin/1", "open", 1)
	_case.call("lay", h, "t_van/3", "t_kio/1", "ramp", 1)
	_case.call("short_ones", h)
	h.submit(StartRaceCommand.new())
	await _begin(h)
	await look(Vector3(11.6, 0, 1.6), Vector3(7.0, 0.1, -1.6))
	await snap("on_the_bare_ground")
	check("it is driven over", await until(func() -> bool: return GuideRace.broken_road(race()) >= 0, 40.0), str(race()["roads"]))
	await wait(0.4)
	await snap("driven_over")
	await _is_said("drove over", 8.0)
	await now_at("race_mend")
	_notes()
	await _tag("Driven over here")
	var id: int = GuideRace.broken_road(race())
	await reach(spot_of(RaceCables.CRUSHED, str(id)))
	await wait(0.3)
	await snap("the_torn_end")
	await click_world()
	await wait(1.2)
	await snap("on_one_knee")
	check("it is joined", await until(func() -> bool: return GuideRace.broken_road(race()) < 0, 5.0), str(race()["roads"]))
	check("and he can walk again", await until(func() -> bool: return player.can_walk, 2.0))
	await wait(0.8)
	await snap("joined")
	_notes()


func _part_big() -> void:
	await _starts(at("break"), "race_both")
	await _tag("The switch in the car")
	await use_spot("race_big", "race_big", "in_the_boot")
	check("it is in the hands", track().has_hands_full())
	await wait(0.6)
	await snap("in_the_hands")
	print("        ", _card())
	await go([Vector3(30.4, 0, 14.8), Vector3(22.0, 0, 11.4), Vector3(20.8, 0, 4.4)] + Array(TO_DOOR) + into_the_van())
	await click_from_here("race_big_goes", "race_big_goes", "Put it where", "goes_here")
	check("it is in its place", bool(race()["big_in"]))
	await wait(1.5)
	await snap("in_its_place")
	await now_at("race_spare")
	_notes()
	await _plug_the_loose_one("back_in")
	check("one of them waits", not (race()["waits"] as Array).is_empty(), str(race()["waits"]))
	await _view("one_lamp_waits", by("caravan", -0.74, 0.25), _box(RaceDay.BIG))
	await now_at("race_final")
	_notes()
	await _tell_micke()


## The cable that lies there with a plug out: the one that leads somewhere, or else the second way.
func _lying() -> Dictionary:
	var plug: Dictionary = GuideRace.loose_plug(race())
	return plug if not plug.is_empty() else GuideRace.second_way(race())


## The plug that lies in the grass, into a free port beside it.
func _plug_the_loose_one(picture: String) -> void:
	var plug: Dictionary = _lying()
	check("a plug lies loose", not plug.is_empty(), str(race()["roads"]))
	if plug.is_empty():
		return
	await use_spot(RaceCables.LOOSE, "%d/%s" % [int(plug["road"]), plug["end"]], "loose_plug")
	check("the plug is in the hand", game.get("_held") != null)
	match str(plug["spot"]):
		"kiosk":
			if player.global_position.x > by("kiosk", 0.0, 0.0).x:
				await go([Vector3(-15.8, 0, 7.4), Vector3(-18.4, 0, 7.3)])       # round the peg of its rope
			await go([by("kiosk", 1.0, -2.2), by("kiosk", 0.95, -0.7)])
		"caravan":
			await go(into_the_van())
	await click_from_here("port", _free_port(str(track().call("_box_at", str(plug["spot"])))), "Plug in the other end", picture)


func _free_port(box: String) -> String:
	for port: String in device(box)["ports"]:
		var one: Dictionary = device(box)["ports"][port]
		if str(one["peer"]) == "" and int(one.get("cable_id", -1)) == -1:
			return box + "/" + port
	return ""


func _part_final() -> void:
	await _begin(at("final"))
	_notes()
	await look(Vector3(24.0, 0, 0.6), Vector3(16.0, 0.6, -10.0))
	check("they stand on the line", await _is_heat(RaceHeats.Is.READY, 45.0))
	check("one leaves the track", await until(func() -> bool: return float(track().heats.get("_off")) >= 0.0, 60.0))
	for i: int in 7:
		await snap("over_%d" % (i + 1))
		await wait(0.55)
	await until(func() -> bool: return int(race()["beat"]) == 1, 6.0)
	await wait(1.0)
	await snap("where_he_stopped")
	_notes()
	print("        said: ", _spoken())
	if not bool(race()["all"]):
		await now_at("race_stopped")
		await _plug_the_loose_one("the_other_road")
		check("it works again", bool(race()["all"]), str(race().get("missing", "")))
	await look(Vector3(-4.6, 0, -1.6), Vector3(1.0, 0.8, -14.0))
	check("somebody wins", await until(func() -> bool: return str(race()["state"]) == RaceDay.EVENING, 150.0), str(race()["state"]))
	await _is_said("that was the final", 8.0)
	check("the evening comes", await until(func() -> bool: return bool(track().get("_is_dusk")) and not bool(game.get("_day_busy")), 30.0))
	await now_at("race_roll")
	await wait(1.0)
	await snap("evening")
	_notes()


## Something stops working while one of them is on his way out over the grass. He is out of the race all the same, and the others start again without him.
func _part_off() -> void:
	var host_here: GameHost = at("final")
	await _begin(host_here)
	await look(Vector3(-4.6, 0, -1.6), Vector3(1.0, 0.8, -14.0))
	var heats: RaceHeats = track().heats
	check("one leaves the track", await until(func() -> bool: return float(heats.get("_off")) >= 0.0, 90.0))
	var laptop: int = int(_port("t_laptop/eth0")["cable_id"])
	(game.get("_host") as GameHost).submit(DisconnectCableCommand.new(laptop))
	check("the laptop is out", not bool(race()["all"]))
	check("he stops", await until(func() -> bool: return float(heats.get("_off")) < 0.0, 20.0))
	await wait(1.0)
	equal_text("they wait, and nobody has counted it yet", [heats.is_now, int(race()["beat"])], [RaceHeats.Is.HALT, 0])
	var there: Vector3 = heats.cars[RaceHeats.BENGAN].global_position
	(game.get("_host") as GameHost).submit(ConnectCableCommand.new("t_laptop/eth0", "t_van/4"))
	check("now it counts", await until(func() -> bool: return int(race()["beat"]) == 1, 5.0), str(race()["beat"]))
	if not bool(race()["all"]):
		await _plug_the_loose_one("after_the_laptop")
	check("the others start again", await until(func() -> bool: return heats.is_now == RaceHeats.Is.RACE and float(heats.time) < 3.0, 90.0), str(heats.is_now))
	await wait(3.0)
	check("without him", not (heats.get("_on_track") as Dictionary).has(RaceHeats.BENGAN) and heats.cars[RaceHeats.BENGAN].global_position.distance_to(there) < 0.5, str(heats.get("_on_track")))
	await look(Vector3(0.0, 0, -3.0), heats.cars[RaceHeats.BENGAN].global_position + Vector3(0, 0.6, 0))
	await snap("without_him")


func equal_text(what: String, got: Variant, wanted: Variant) -> void:
	check(what, got == wanted, "%s and not %s" % [str(got), str(wanted)])


# ---------------------------------------------------------------------------
# The evening

func _part_evening() -> void:
	await _starts(at("evening"), "race_roll")
	await snap("evening")
	await reach(spot_of("port", "t_fin/2"))
	check("nobody is asked to pull a plug out", not prompt().contains("Pull") and not prompt().contains("Plug in"), prompt())
	await snap("a_port_in_the_evening")
	await click_world()
	check("and it stays in", str(_port("t_fin/2")["peer"]) != "", str(_port("t_fin/2")))
	await _view("the_field", Vector3(-2.0, 0, 4.0), Vector3(20.0, 0.6, -6.0))
	var began: int = Time.get_ticks_msec()
	for turn: int in 6:
		if (race()["roads"] as Array).is_empty():
			break
		await _roll_up(turn)
	check("all of it is rolled up", (race()["roads"] as Array).is_empty(), str(race()["roads"]))
	print("        rolled up in %.0f seconds" % ((Time.get_ticks_msec() - began) / 1000.0))
	if track().drums.carried != -1:
		await right_click()
	await now_at("race_pay")
	_notes()
	var money: int = int(firm()["money"])
	await _ask("lasse")
	check("he pays", bool(race()["paid"]) and int(firm()["money"]) > money, str(firm()["money"]))
	await now_at("race_home")
	_notes()
	await use_spot("leave", "race_home", "the_car")
	check("the map is open", places().outing.map.is_open)
	await _click_map("garage")
	check("home", await until(func() -> bool: return places().at != "track" and not bool(game.get("_day_busy")), 40.0), places().at)
	await wait(2.5)
	await snap("home")
	_notes()


## One cable: from its end nearest to the player, and along it on foot. Only the way over to the end is a jump, with nothing on the drum yet.
func _roll_up(turn: int) -> void:
	var id: int = -1
	var end := Vector2.ZERO
	var least: float = INF
	var here := Vector2(player.global_position.x, player.global_position.z)
	for road: Dictionary in race()["roads"]:
		for one: Vector2 in track().drums.ends_of(int(road["id"])):
			if one.distance_to(here) < least:
				least = one.distance_to(here)
				id = int(road["id"])
				end = one
	check("one of them has an end", id >= 0, str(race()["roads"]))
	if id < 0:
		return
	var way: PackedVector2Array = (track().cables.on_field[id] as PackedVector2Array).duplicate()
	if way[-1].distance_to(end) < way[0].distance_to(end):
		way.reverse()
	var next: Vector2 = way[0].move_toward(way[1], 1.0)
	var aside: Vector2 = (next - way[0]).orthogonal().normalized() * 0.9
	for side: Vector2 in [aside, -aside, (next - way[0]) * 0.9]:
		var stands := Vector3(way[0].x + side.x, 0, way[0].y + side.y)
		stands.y = track().floor_under(stands)
		if _is_floor(stands) and not track().ways.is_inside(stands):
			await look(stands, track().ways.on_ground(next))
			break
	check("the prompt: " + prompt(), prompt().begins_with("Roll up the cable"), _sees())
	if turn == 0:
		await snap("an_end")
	await click_world()
	await wait(0.4)
	check("it is on the drum", not track().drums.rolling.is_empty(), _sees())
	for i: int in range(1, way.size()):
		if track().drums.rolling.is_empty():
			break
		if track().ways._is_through(way[i - 1], way[i]):
			await _round_the_pipe(way[i].x > 7.0)
			continue
		var point := Vector3(way[i].x, 0, way[i].y)
		if i + 1 < way.size() and track().ways._is_through(way[i], way[i + 1]):
			point.z = -3.5     # the end of the pipe is down in the ditch, and he stands over it
		await _steps([point])
		if turn < 2 and i == 1 and way.size() > 2:
			await turn_to(track().ways.on_ground(way[2]))
			await snap("rolling_%d" % turn)
			_notes()
	check("cable %d is rolled up" % id, await until(func() -> bool: return track().cables.road(id).is_empty(), 6.0), str(track().drums.rolling))


## It comes out of the pipe by itself. He goes round to where it goes on.
func _round_the_pipe(to_east: bool) -> void:
	var drums: RaceDrums = track().drums
	var is_out: Callable = func() -> bool: return drums.rolling.is_empty() or not bool(drums.call("_is_in_pipe", drums.rolling["way"], drums.rolling["gone"]))
	check("it comes out of the pipe", await until(is_out, 8.0), str(drums.rolling))
	await go([Vector3(3.6 if to_east else 10.4, 0, -2.4), Vector3(10.4 if to_east else 3.6, 0, -2.4)])


# ---------------------------------------------------------------------------
# What does not work

func _part_wrong() -> void:
	await _starts(_with_the_first(), "race_finish")
	await use_spot("leave", "race_home")
	check("nobody goes home yet", places().at == "track" and not talk().is_open, places().at)
	await _take_drum(1, BY_DRUMS)
	await go(Array(TO_DOOR) + into_the_van())
	await click_from_here("port", "t_van/1", "", "used_port")
	check("a used port takes nothing", track().drums.trails[1] == null)
	await click_from_here("port", "t_van/2", "Plug in the end of the cable")
	await click_from_here("port", "t_van/2", "Pull the end out again")
	check("and out again", track().drums.trails[1] == null)
	await click_from_here("port", "t_van/2", "Plug in the end of the cable")
	var full: float = track().drums.left(1)
	await go(out_of_the_van() + [Vector3(23.8, 0, 2.3), Vector3(16.0, 0, 1.2)])
	var far: float = full - track().drums.left(1)
	check("it runs out as he walks", far > 6.0, "%.1f" % far)
	await right_click()
	check("it stands on the ground, with its cable", track().drums.carried == -1 and track().drums.trails[1] != null)
	await go([Vector3(14.8, 0, 0.4)])
	await turn_to(_drum_at(1))
	await wait(0.3)
	await snap("put_down")
	await click_from_here(RaceDrums.DRUM, "1", "Take the drum")
	await go([Vector3(22.6, 0, 1.9)])
	check("whoever walks back has more on the drum", full - track().drums.left(1) < far - 3.0, "%.1f and before %.1f" % [full - track().drums.left(1), far])
	await go([Vector3(16.0, 0, 1.2)])
	await right_click()
	# The plug of the first cable, out of the switch and dropped again.
	await reach(spot_of("port", "t_van/1"))
	await click_world()
	check("the plug is in the hand", game.get("_held") != null)
	await go(out_of_the_van() + [Vector3(23.0, 0, 1.6), Vector3(17.0, 0, 1.6)])
	check("it reaches no further", game.get("_held") == null)
	var plug: Dictionary = _lying()
	check("and lies by the caravan", not plug.is_empty() and str(plug["spot"]) == "caravan", str(plug))
	_notes()


## Lasse and Bengan from the front, the side and behind, and everybody from ten metres. By a camera of its own, since nobody gets round Lasse.
func _part_looks() -> void:
	await _begin(at("laid"))
	var eye := Camera3D.new()
	game.add_child(eye)
	eye.fov = 60.0
	eye.environment = player.camera().environment
	eye.attributes = player.camera().attributes
	eye.current = true
	(game.get("_hud") as Control).visible = false
	for who: String in ["lasse", "bengan"]:
		var body: Node3D = play().people[who]
		for view: Array in [["front", 0.0, 2.0, 1.25], ["side", 75.0, 2.0, 1.25], ["behind", 180.0, 2.0, 1.25], ["face", 20.0, 1.0, 1.62], ["hands", -35.0, 1.1, 1.05]]:
			var middle: Vector3 = body.global_position + Vector3(0, float(view[3]), 0)
			var far_off: float = minf(float(view[2]), 0.85) if who == "lasse" else float(view[2]) * 0.7      # there is no more room in the kiosk
			eye.global_position = middle + (body.global_basis.z.rotated(Vector3.UP, deg_to_rad(view[1])) * far_off) + Vector3(0, 0.12, 0)
			eye.look_at(middle)
			await wait(0.5)
			await snap("%s_%s" % [who, view[0]])
	for who: String in ["bengan", "rolf", "jocke", "micke"]:
		var far: Node3D = play().people[who]
		eye.global_position = far.global_position + far.global_basis.z * 10.0 + Vector3(0, 1.7, 0)
		eye.look_at(far.global_position + Vector3(0, 1.0, 0))
		await wait(0.3)
		await snap("far_" + who)
	for view: Array in [["generator", Vector3(35.0, 1.3, 16.2), Vector3(33.6, 0.3, 14.7)], ["leads", Vector3(36.5, 2.2, 19.5), Vector3(33.5, 0.0, 11.0)], ["lead_to_the_van", Vector3(30.4, 1.6, 9.2), Vector3(27.8, 0.4, 6.7)],
			["lead_to_the_horse_box", Vector3(41.0, 1.7, 17.4), Vector3(43.8, 0.4, 15.0)]]:
		eye.global_position = view[1] + Vector3(0, track().ways.height(Vector2(view[1].x, view[1].z)), 0)
		eye.look_at(view[2] + Vector3(0, track().ways.height(Vector2(view[2].x, view[2].z)), 0))
		await wait(0.3)
		await snap(view[0])
	eye.queue_free()
	check("looked at", true)


func _part_stands() -> void:
	await _begin(at("heats"))
	check("they stand on the line", await _is_heat(RaceHeats.Is.READY, 45.0))
	await look(Vector3(-2.0, 0, -14.0), Vector3(6.0, 0.8, -14.0))
	await wait(5.0)
	check("nobody drives at somebody", track().heats.is_now == RaceHeats.Is.READY, str(track().heats.is_now))
	await snap("on_the_track")
	await look(Vector3(-2.0, 0, -2.6), Vector3(6.0, 0.8, -14.0))
	check("and then they do", await _is_heat(RaceHeats.Is.RACE, 10.0))
	# The game is left in the middle of a heat, and loaded.
	await wait(4.0)
	await stop_game()
	await start_game()
	player = game.get_node("Player") as Player
	check("it goes on", await until(func() -> bool: return places().at == "track" and track().heats.is_now == RaceHeats.Is.RACE, 60.0), places().at)
	await snap("after_loading")


# ---------------------------------------------------------------------------
# How fast it is

## Where one stands and what one sees from there while they drive.
const RATE_VIEWS: Dictionary = {
	"line": [Vector3(-4.6, 0, -1.6), Vector3(3.0, 0.8, -14.0)],
	"rope": [Vector3(26.6, 0, 0.6), Vector3(40.0, 0.6, -24.0)],
	"kiosk": [Vector3(-13.0, 0, -0.4), Vector3(30.0, 0.8, -4.0)],
	"slope": [Vector3(-49.5, 0, 20.5), Vector3(12.0, 0.4, -6.0)],
	"screen": [Vector3(38.6, 0, 9.0), Vector3(43.4, 1.7, 13.4)],
}


func _part_rate() -> void:
	if DisplayServer.get_name() == "headless":
		check("there is a card to measure", false)
		return
	var was: String = GameSettings.graphics_preset
	for level: String in GraphicsPresets.NAMES:
		await stop_game()
		GameSettings.choose_preset(level)
		await _begin(at("heats"))      # the first two heats again each time: after them there is nobody driving
		game.call("_on_graphics_changed", level)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # the settings put it back
		Engine.max_fps = 0
		for view: String in RATE_VIEWS:
			await _measure_rate(level, view, RATE_VIEWS[view][0], RATE_VIEWS[view][1])
		await look(by("caravan", -0.74, 0.25), _box(RaceDay.VAN))
		await _measure_driving(level, "caravan")
	GameSettings.choose_preset(was)


func _measure_rate(level: String, view: String, from: Vector3, point: Vector3) -> void:
	await look(from, point)
	await _measure_driving(level, view)


## Only while they drive: a heat that is over is waited out first. The middle of 120 pictures, and the slowest of them.
func _measure_driving(level: String, view: String) -> void:
	check("%s %s: they drive" % [level, view], await until(func() -> bool: return track().heats.is_driving(), 70.0), str(track().heats.is_now))
	for _settle: int in 40:
		await process_frame
	var viewport: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	for _first: int in 4:
		await process_frame
	var took: Array[float] = []
	var card: Array[float] = []
	var slow: PackedStringArray = []      # when a picture took twice as long as it should, and how much of that was the game's own work
	var begun: int = Time.get_ticks_msec()
	var last: int = Time.get_ticks_usec()
	for _picture: int in 120:
		await process_frame
		var now: int = Time.get_ticks_usec()
		took.append((now - last) / 1000.0)
		last = now
		if took[-1] > 15.0:
			slow.append("%d: %.1f, process %.1f, physics %.1f" % [Time.get_ticks_msec() - begun, took[-1], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
		card.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	RenderingServer.viewport_set_measure_render_time(viewport, false)
	took.sort()
	card.sort()
	print("RATE %s %s %s  %.0f pictures a second, slowest %.1f ms, graphics card %.2f ms, %d draws, %d triangles, %s" % [root.size, level, view, 1000.0 / took[60], took[-1], card[60],
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), "driving" if track().heats.is_driving() else "NOT DRIVING ANY MORE"])
	print("SLOW ", " / ".join(slow))
	await snap("rate_%s_%s" % [level, view])
