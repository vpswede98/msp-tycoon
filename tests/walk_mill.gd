extends "res://tests/walk_clinic.gd"
## Plays the sawmill in the real rooms, with mouse and keyboard.
##
##   godot --path . --script res://tests/walk_mill.gd -- <folder for pictures> 1920x1080 half [save]
##
## half    Rolf in the door, out to the sawmill, the cable cut at the post and joined in his old switch, and shown to him
## fibre   the same, with a fibre set that is ordered from the garage, put up by hand from the office and over the yard
## glass_saw     the same, begun in the saw house: a converter there first, and the drum taken from there to the office
## glass_ground  the same, with the fibre left in the sand: it works, Rolf says what he thinks of it, and nobody has to climb more
## old     fibre, with the old cable left in by the office end until he says to pull it out
## drum    a new cable of the same length, which does not help
## try     everything that can be unplugged is unplugged and plugged in again, in every house, and nothing is used through a wall
## again   left in the middle and started again, with something in the hand and without
## storm_new    the evening after the thunder: the dead switch on the post, and a new one in its place
## storm_fibre  the same evening, and over to fibre instead
## storm_glass  it was fibre all along: Rolf only rings, and everything is lit out there
## storm_left   it was fibre, but the old cable was left in, so the switch in the office is dead
## words        both numbers are read: what Rolf is offered when one thinks again, the price list, and that nobody talks through the steel box
## evening      the bill to Rolf for the fibre is written, and nothing happens for nearly two weeks: the calendar has one way home
## yard         on foot from the car to the hut, the shed, the saw house and back, with the clock running, and what is carried
## edge         all the way round the yard, pushing at everything that stops one: there has to be something to see there
## hall         in through the big opening, round the saw, up the steps and out through the strips, and all of it back again
## old_save     a save made at the sawmill before it could be walked through (give it as the fourth argument)
## link         at the computer in the saw house for a while: the list, the lamps, the ping and the host say the same all the time
## turns        the link comes and goes while the player holds a plug, carries a box, talks, types, reads and walks: nothing notices
## barn         into the red shed: the lamp, the lists, the old cable, the bowl, and the cat until she has had enough
## barn_half    the same before the job is begun, and then the job as in half
## barn_pictures  nothing is tried: the shed from the door and close up, dry and on the evening after the thunder, and how fast it is
## saw_evening  Rolf has seen that it works: the saw is started, gives way when he is talked to, and runs out on the way to the car
## pictures     nothing is tried: the wood from the fence, all the way round, the houses from each other, and round the tractor
## rate         pictures a second from the places where most is seen at once, and the yard when it is dark, wet and white
## Between the houses everybody walks here, with W and the real body. Nobody is moved.
## The save it starts from is the evening Rolf stands in the door. Without one it is played there through the host first.

const DOOR_SAVE := "user://mill_door.json"
const TO_BOX := Vector3(3.85, 0, -2.10)
const TO_NEW_BOX := Vector3(3.05, 0, -1.65)
const AT_WALL := Vector3(4.05, 0, -2.45)
const AT_POST := Vector3(12.95, -0.55, -17.98)
const AT_CABINET := Vector3(36.62, 0, -47.66)
const BY_THE_DOOR := Vector3(-0.72, 0, -0.95)
const ON_FOOT: PackedStringArray = ["yard", "edge", "hall", "old_save", "link", "turns", "rate", "pictures", "barn", "barn_pictures", "marks", "saw_evening", "words", "evening", "barn_petting", "barn_cost", "barn_tools", "lean", "hall_rate"]
## The way through the yard: from the car, past the hut's door and corner, along the shed and past the tractor, to the saw house.
## Round the pole with the lamp, which stands in the straight line from the hut to the shed.
const WAY: Array[Vector3] = [Vector3(-0.9, 0, 5.2), Vector3(-0.8, 0, 2.4), Vector3(6.4, 0, 1.8), Vector3(6.9, 0, -4.4), Vector3(8.2, 0, -8.6), Vector3(12.3, 0, -13.6), AT_POST,
		Vector3(11.8, 0, -20.6), Vector3(15.5, 0, -24.2), Vector3(31.0, 0, -34.0), Vector3(33.6, 0, -43.4), Vector3(35.8, 0, -45.4)]
const PORCH := 1
const SHED_AT := 6


func _run() -> void:
	OutWork.forced = 1
	MillWork.forced = 1
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
	await wait(0.3)
	await stop_game()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if mode.begins_with("storm"):
		_ready_storm()
	elif mode.begins_with("glass"):
		_ready_glass()
	elif mode in ON_FOOT:
		_ready_out_there(args[3] if args.size() > 3 else "")
	else:
		_ready_mill(args[3] if args.size() > 3 else "")
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	if mode == "evening":
		check("in the garage", await until(func() -> bool: return places().is_garage() and not bool(game.get("_day_busy")), 20.0))
	elif mode in ON_FOOT or mode.begins_with("glass"):
		check("at the sawmill", await until(func() -> bool: return places().at == "mill" and not bool(game.get("_day_busy")), 20.0))
		await wait(0.5)
	elif not mode.begins_with("storm"):
		await _to_the_mill()
	if places().at == "mill" or mode.begins_with("storm") or mode == "evening":
		await call("_" + mode)
	print("WALK_MILL %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)

var _was_dark: bool = false


## Out there with the carton opened, and nothing else done: played through the host.
func _ready_glass() -> void:
	var case: RefCounted = (load("res://tests/test_mill_glass.gd") as GDScript).new()
	var h: GameHost = case.call("opened") as GameHost
	OutWork.forced = 1
	MillWork.forced = 1
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))


func _ready_mill(from: String) -> void:
	if from != "" and FileAccess.file_exists(from):
		var host := GameHost.new(7)
		check("the save loads", host.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(from)) as Dictionary)))
		check("the start can be saved", SaveFile.write(host.to_save(), SAVE))
		return
	var case: RefCounted = (load("res://tests/case_sawmill.gd") as GDScript).new()
	var h: GameHost = case.call("in_the_door") as GameHost
	OutWork.forced = 1
	MillWork.forced = 1
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	if from != "":
		SaveFile.write(h.to_save(), from)


## Rolf has paid, and the storm has been: played through the host.
func _ready_storm() -> void:
	var case: RefCounted = (load("res://tests/test_mill_storm.gd") as GDScript).new()
	var how: Callable = func(h: GameHost) -> void: case.call("glass", h, "office" if mode == "storm_left" else "")
	if mode in ["storm_new", "storm_fibre"]:
		how = Callable(case, "half")
	var h: GameHost = case.call("struck", how, ["half", "worse_lightning"] if mode in ["storm_new", "storm_fibre"] else ["fibre", "gain_lightning"]) as GameHost
	OutWork.forced = 1
	MillWork.forced = 1
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))


## As everywhere, but the ground here is lower than the floors.
func look(from: Vector3, point: Vector3) -> void:
	# What is asked from the height of the eyes is asked from the floor there.
	if from.y > 0.5:
		from.y = 0.0
	player.global_position = from
	player.velocity = Vector3.ZERO
	var last: Vector3 = Vector3.INF
	for i: int in 12:
		var eye: Vector3 = player.camera().global_position if i > 0 else from + Vector3(0, 1.62, 0)
		var to: Vector3 = point - eye
		player.set("_yaw", atan2(-to.x, -to.z))
		player.set("_pitch", atan2(to.y, Vector2(to.x, to.z).length()))
		await physics_frame
		await physics_frame
		await process_frame
		if i >= 2 and eye.distance_to(last) < 0.0005:
			break
		last = eye


## Without a window the clock runs three times as fast, and two clicks after another would be one double click.
func say(id: String) -> String:
	await hear_out()
	await wait(1.5)
	var said: String = await super(id)
	# He may go and look first, and it is dark meanwhile.
	_was_dark = talk().is_open and not talk().visible
	if _was_dark and DisplayServer.get_name() != "headless":
		await wait(1.5)
		await snap("dark_card")
	await until(func() -> bool: return not talk().is_open or (talk().visible and not bool(talk().get("_waits"))), 20.0)
	return said + await hear_out()


func mill() -> Dictionary:
	return state()["firm"]["mill"]


func card_text() -> String:
	return (game.get("_hud") as Hud).step_text()


func mill_play() -> MillPlay:
	return play() as MillPlay


func at_spot_now(spot: String) -> void:
	check("stands at the " + spot, await until(func() -> bool: return mill_play().spot == spot and not bool(game.get("_day_busy")), 12.0), mill_play().spot)
	await wait(0.3)


## Really walk to one of the places, from wherever the player is, through the door and over the yard.
func over_to(spot: String) -> void:
	var here: String = mill_play().spot
	if here == spot:
		return
	var from: int = {"office": PORCH, "shed": SHED_AT, "saw": WAY.size() - 1}.get(here, _nearest_on_the_way())
	var to: int = {"office": PORCH, "shed": SHED_AT, "saw": WAY.size() - 1, "yard": from, "car": 0}[spot]
	var points: Array[Vector3] = []
	if here == "office":
		if player.global_position.x > 3.3:
			points.append(Vector3(3.55, 0, -1.40))
		if player.global_position.x > 0.0:
			points.append_array([Vector3(minf(player.global_position.x, 2.9), 0, -1.0), Vector3(0.6, 0, -0.80), Vector3(-0.3, 0, -0.78)])
		points.append(Vector3(-0.80, 0, -1.35))
		check("to the hut's door", await walk(points))
		points.clear()
		await _through_the_door()
		points.append(Vector3(-0.80, 0, 0.30))
	elif here == "saw":
		points.append(Vector3(35.80, 0, -47.6))
	for i: int in range(from, to + signi(to - from), signi(to - from)) if from != to else [from]:
		points.append(WAY[i])
	if spot == "office":
		check("from the %s to the hut" % here, await walk(points))
		points.clear()
		await _through_the_door()
		points.append(Vector3(-0.80, 0, -0.95))
	elif spot == "saw":
		points.append(Vector3(35.85, 0, -47.7))
	check("on foot from the %s to the %s" % [here, spot], await walk(points), "stuck at " + str(player.global_position))
	if spot != "car":
		check("he is at the " + spot, mill_play().spot == spot, mill_play().spot)


func _nearest_on_the_way() -> int:
	var best: int = 0
	for i: int in WAY.size():
		if _flat(player.global_position - WAY[i]) < _flat(player.global_position - WAY[best]):
			best = i
	return best


func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()


## Opens the hut's door when it is shut, by looking at it and clicking.
func _through_the_door() -> void:
	if bool(play().room.call("is_door_open")):
		return
	_turn_to(spot_of("door", "entrance").global_position)
	await wait(0.15)
	check("prompt at the door: " + prompt(), prompt() == "Open the door", prompt())
	await click_world()
	await wait(1.6)
	check("it is open", bool(play().room.call("is_door_open")))


func _turn_to(point: Vector3) -> void:
	var to: Vector3 = point - player.camera().global_position
	player.set("_yaw", atan2(-to.x, -to.z))
	player.set("_pitch", atan2(to.y, Vector2(to.x, to.z).length()))


## With W, from where the player stands. False when something is in the way. Nobody is moved, and it never goes dark.
func walk(points: Array[Vector3]) -> bool:
	for point: Vector3 in points:
		key(KEY_W, true)
		var last: Vector3 = player.global_position
		var still: int = 0
		var near: bool = false
		var again: int = 0
		while still < 60:
			var to: Vector3 = point - player.global_position
			to.y = 0.0
			if to.length() < 0.15:
				near = true
				break
			player.set("_yaw", atan2(-to.x, -to.z))
			player.set("_pitch", 0.0)
			await physics_frame
			var gone: float = player.global_position.distance_to(last)
			seconds += Engine.time_scale / Engine.physics_ticks_per_second
			still = still + 1 if gone < 0.005 else 0
			if still == 30 and not Input.is_physical_key_pressed(KEY_W):
				# The window lost the focus, and the engine lets go of every key then. A wall still stops him: the key is down there.
				print("        the key was let go at %s, pressed again" % str(player.global_position))
				key(KEY_W, true)
			if still == 60 and again < 2:
				# The window lets go of every key when another one comes to the front. Press W once more, the same way:
				# who stands against something stands there still.
				again += 1
				still = 0
				print("        W once more at %s, on the way to %s, walks: %s, busy: %s" % [str(player.global_position), str(point), player.can_walk, bool(game.get("_day_busy"))])
				key(KEY_W, false)
				await wait(0.2)
				key(KEY_W, true)
			if gone > 0.4 or (places().at == "mill" and bool(game.get("_day_busy"))):
				jumps += 1
			last = player.global_position
		key(KEY_W, false)
		await wait(0.1)
		if not near:
			print("        stuck at %s on the way to %s" % [str(player.global_position), str(point)])
			for hit: int in player.get_slide_collision_count():
				print("        against ", (player.get_slide_collision(hit).get_collider() as Node).get_path())
			return false
	return true

var seconds: float = 0.0   ## walked, by the clock of the game
var jumps: int = 0         ## how often the player was somewhere else at once, or in the dark


func drive(to: String, from: Vector3) -> void:
	if places().at != "mill":
		await super(to, from)
		return
	await over_to("car")
	var stood: Vector3 = player.global_position
	# Whoever comes out of the hut points at the end of the car that is nearest, and not at its middle.
	await look(Vector3(-0.8, 0, 3.0), Vector3(-1.9, 0.1, 6.3))
	var seen: Interactable = game.call("_look_target") as Interactable
	check("the near end of the car, from the hut", seen != null and seen.kind == "leave", seen.kind if seen != null else "nothing")
	await _edge_of_the_roof()
	await super(to, stood)


## Somebody who stands close to the car looks over it, and has the edge of its roof in the middle of the picture. A player stood there
## and was told nothing. Asked from all round it, at points along the edge of what is the car.
func _edge_of_the_roof() -> void:
	var car: Node3D = (play().room as Node3D).find_child("Car", true, false) as Node3D
	var box := AABB()
	for node: Node in car.find_children("*", "MeshInstance3D", true, false):
		# The two turns are put together first: by way of the world the box round a car that stands askew is three times as wide as the car.
		var own: AABB = (car.global_transform.affine_inverse() * (node as MeshInstance3D).global_transform) * (node as MeshInstance3D).get_aabb()
		box = own if box.size == Vector3.ZERO else box.merge(own)
	var blind: PackedStringArray = []
	var asked: int = 0
	for side: float in [-1.0, 1.0]:
		for along: float in [0.15, 0.3, 0.5, 0.7, 0.85]:
			var x: float = box.get_center().x + side * (box.size.x * 0.5 - 0.22)
			var edge: Vector3 = car.global_transform * Vector3(x, box.end.y - 0.12, box.position.z + box.size.z * along)
			var stand: Vector3 = car.global_transform * Vector3(box.get_center().x + side * (box.size.x * 0.5 + 0.55), 0, box.position.z + box.size.z * along)
			await look(Vector3(stand.x, 0, stand.z), edge)
			asked += 1
			var there: Interactable = game.call("_look_target") as Interactable
			if there == null or there.kind != "leave":
				var eye: Transform3D = player.camera().global_transform
				var past: Vector3 = Geometry3D.get_closest_point_to_segment(edge, eye.origin, eye.origin - eye.basis.z * 5.0)
				blind.append("%s from %s: %s. The eye is at %s and looks %.3f m past it" % [edge, stand, there.kind if there != null else "nothing", eye.origin, past.distance_to(edge)])
	check("the edge of the car's roof is the car", blind.is_empty(), "%d of %d are not: %s" % [blind.size(), asked, blind])


## A door is a door wherever one points at it: an arm away, and with the nose on the glass.
func _doors() -> void:
	var middle := Vector3(-0.80, 1.05, 0.0)
	for away: float in [0.95, 0.36]:
		for point: Vector2 in [Vector2(0, 0.45), Vector2(-0.3, 0.7), Vector2(0.3, 0.1), Vector2(0.1, -0.6)]:
			await look(Vector3(middle.x, 0, middle.z - away), middle + Vector3(point.x, point.y, 0))
			var seen: Interactable = game.call("_look_target") as Interactable
			check("the hut's door from %.2f m, at %s" % [away, point], seen != null and seen.kind == "door", (seen.kind + " " + seen.target if seen != null else "nothing") + ", stands " + str(player.global_position))


## A click on what is a little too far away takes a step toward it.
func _a_step() -> void:
	var there: Vector3 = spot_of("look", "m_office").global_position
	await look(Vector3(2.35, 0, -1.55), there)
	check("it says so: " + prompt(), prompt() == "Step closer", prompt())
	var was: float = player.global_position.distance_to(there)
	await click_world()
	await wait(0.6)
	check("a step nearer", was - player.global_position.distance_to(there) > 0.2, "%.2f" % (was - player.global_position.distance_to(there)))


func _stand_for(port_id: String) -> Vector3:
	# The clinic's sockets are reached the way the clinic's own walk reaches them.
	if port_id.begins_with("k_"):
		return super(port_id)
	match port_id.get_slice("/", 0):
		"m_fibre", "m_fo":
			return AT_WALL
		"m_router", "m_office":
			return TO_BOX
		"m_pc":
			return Vector3(3.45, 0, -2.05)
		"m_saw":
			return AT_CABINET
		"m_fs":
			return Vector3(36.75, 0, -47.40)
	return AT_POST


func _at_socket(port_id: String) -> void:
	# The clinic's sockets are reached the way the clinic's own walk reaches them.
	if port_id.begins_with("k_"):
		await super(port_id)
		return
	var parts: PackedStringArray = port_id.split("/")
	var at: Vector3 = (game.get("_devices") as Dictionary)[parts[0]].call("hand", parts[1]).origin
	if parts[0] == "m_pc":
		for node: Node in get_nodes_in_group("interactable"):
			if (node as Interactable).target == port_id and (node as Interactable).radius == 0.05:
				at = (node as Interactable).global_position
	await look(_stand_for(port_id), at)
	var seen: Interactable = game.call("_look_target") as Interactable
	check("at %s: %s" % [port_id, prompt()], seen != null and seen.kind == "port" and seen.target == port_id, "sees %s from %s" % [seen.kind + " " + seen.target if seen != null else "nothing", str(player.global_position)])
	await click_world()
	await wait(0.5)


func _plug(port_id: String) -> void:
	await _at_socket(port_id)
	check("it is plugged in", game.get("_held") == null, (game.get("_hud") as Hud).call("spoken_text"))


## The plug that hangs by itself here.
func _take_plug(line: String) -> void:
	var where: String = mill_play().spot
	await click_on("loose", "%s/%s" % [line, where], AT_POST if where == "shed" else (AT_WALL if where == "office" else Vector3(36.5, 0, -47.45)), "Take the plug")
	check("it is in the hand", game.get("_held") != null)


func joined(a: String, b: String) -> bool:
	return (state()["cables"] as Array).any(func(cable: Dictionary) -> bool: return [cable["a"], cable["b"]].has(a) and [cable["a"], cable["b"]].has(b))


# ---------------------------------------------------------------------------

func _to_the_mill() -> void:
	print("== Rolf in the door")
	await wait(2.0)
	# A save may have been made in the office, with Rolf there already.
	if places().at == "garage":
		await now_at("rolf_door")
		await drive("office", Vector3(-0.2, 0, 1.7))
	await now_at("rolf_first")
	await look(Vector3(1.05, 0, 2.55), Vector3(0.62, 1.15, 1.42))
	await snap("rolf_bag")
	await meet("rolf", Vector3(1.0, 0, 2.6))
	await snap("rolf_talks")
	await hear_out()
	await say("far")
	await say("look")
	await until(func() -> bool: return not talk().is_open)
	if talk().is_open:
		await end_talk()
	# Something else happens in the same moment, as when Jocke rings: that must not take him out of the light.
	play().call("_who_is_here")
	var dark: float = 0.0
	var by: float = Time.get_ticks_msec() + 9000.0
	while play().people.has("rolf") and Time.get_ticks_msec() < by:
		dark = game._day_card.modulate.a if game._day_card.visible else 0.0
		await process_frame
	check("nobody sees him vanish: it is dark when he goes", dark > 0.95, "%.2f" % dark)
	await wait(3.0)
	check("he has gone", not play().people.has("rolf"))
	await now_at("go_mill_out")
	check("the card says where to", card_text().contains("sawmill"), card_text())
	await drive("mill", Vector3(1.45, 0, 2.6))
	if places().at != "mill":
		return
	await at_spot_now("yard")
	await snap("yard")
	await now_at("mill_first")
	check("one mark", mark_texts().size() == 1, str(mark_texts()))
	await over_to("office")
	await snap("office_first")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	await snap("rolf_at_the_mill")
	await hear_out()
	await end_talk()
	await now_at("look_saw")
	await _a_step()
	if bool(play().room.call("is_door_open")):
		play().room.call("set_door", false, true)
		await wait(0.2)
	await _doors()
	await look(BY_THE_DOOR, Vector3(4.6, 1.4, -2.0))
	await snap("office_from_the_door")
	await over_to("yard")
	await snap("yard_from_the_office")
	await over_to("saw")
	await snap("saw_first")
	await sit("m_saw")
	await wait(2.5)
	await snap("saw_list")
	var seen_both: Array[bool] = [false, false]
	var until_then: int = Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < until_then:
		seen_both[int((game.get("_monitors") as Dictionary)["m_saw"].screen.has_order_list())] = true
		await wait(0.2)
	check("the list comes and goes", seen_both[0] and seen_both[1], str(seen_both))
	await until(func() -> bool: return not (game.get("_monitors") as Dictionary)["m_saw"].screen.has_order_list(), 40.0)
	await snap("saw_list_gone")
	await stand()
	await now_at("look_cable")
	await look(Vector3(35.75, 0, -47.1), Vector3(37.38, 1.75, -47.55))
	await snap("cable_from_the_saw_house_door")
	check("the tag is on the cable here", Array(mark_texts()).any(func(text: String) -> bool: return text.contains("number")), str(mark_texts()))
	for height: float in [2.27, 2.0, 1.8, 1.45, 1.2]:
		await look(Vector3(36.75, 0, -47.50), Vector3(37.38, height, -47.43))
		check("the cable answers %.2f m up" % height, prompt().contains("Read what"), prompt())
	await click_on("mark", "mark_saw", Vector3(36.75, 0, -47.50), "Read what")
	await snap("mark_152")
	await over_to("yard")
	await snap("yard_from_the_saw")
	await over_to("yard")
	await over_to("office")
	await look(Vector3(1.2, 0, -0.95), Vector3(4.79, 1.7, -2.5))
	await snap("cable_from_the_office_door")
	await click_on("mark", "mark_office", Vector3(4.15, 0, -2.50), "Read what")
	await snap("mark_012")
	await now_at("mill_choose")
	await over_to("yard")
	await over_to("shed")
	await snap("post")
	await click_on("mark", "mark_shed", AT_POST + Vector3(0.2, 0, 0.35), "Read what")
	await snap("mark_083")
	await tap(KEY_TAB)
	await wait(0.6)
	await snap("sketch")
	var words: Array = (mill_play().get("_sketch") as SketchSheet).words_on_it().map(func(word: Dictionary) -> String: return str(word["text"]))
	for wanted: String in ["office", "box on the shed wall", "saw house", "Rolf's PC (KONTOR), order list", "saw house PC (SAGHUS)", "cable says 012", "cable says 083", "cable says 152"]:
		check("the drawing has: " + wanted, words.has(wanted), str(words))
	check("no question is left on it", not words.has("?"), str(words))
	await tap(KEY_TAB)
	await wait(0.6)
	check("the key that took it out puts it away", not (mill_play().get("_sketch") as SketchSheet).is_open)
	await tap(KEY_TAB)
	await wait(0.6)
	var asked: int = int(game.get("_asked"))
	await tap(KEY_F1)
	await wait(0.6)
	check("F1 puts it away", not (mill_play().get("_sketch") as SketchSheet).is_open)
	check("and Jocke answers", int(game.get("_asked")) != asked or str((game.get("_hud") as Hud).call("spoken_text")) != "", str(game.get("_asked")))
	await over_to("office")


func _half() -> void:
	print("== fifty pings over the bad cable")
	await _count_over("ping_bad")
	var lost: Array = mill()["lost"]
	check("some came back and some did not", not lost.is_empty() and int(lost[0]) == 50 and int(lost[1]) >= 20 and int(lost[1]) <= 40, str(lost))
	check("the screen says the same as the host", printed("m_pc").contains("50 sent, %d received, %d%% lost." % [int(lost[1]), PcScreen.lost_percent(50, int(lost[1]))]), printed("m_pc").right(200))
	await stand()
	print("== stopped with Ctrl+C")
	await sit("m_pc")
	await console("m_pc", "ping -c 200 192.168.0.1")
	await wait(1.5)
	var stop := InputEventKey.new()
	stop.keycode = KEY_C
	stop.ctrl_pressed = true
	stop.pressed = true
	Input.parse_input_event(stop)
	await until(func() -> bool: return not _screen_of("m_pc").is_busy(), 3.0)
	check("it stopped, and has counted", printed("m_pc").contains("^C") and printed("m_pc").contains(" sent, ") and not printed("m_pc").contains("200 sent"), printed("m_pc").right(160))
	await snap("ping_stopped")
	await stand()
	print("== his old switch, in the post box")
	await click_on("box", "s8_rolf", Vector3(1.35, 0, -1.55), "Pick up")
	await snap("bag_in_the_arms")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("it is back on the desk", not play().has_hands_full())
	await click_on("box", "s8_rolf", Vector3(1.35, 0, -1.55), "Pick up")
	await over_to("yard")
	await over_to("shed")
	await snap("bag_at_the_post")
	await click_on("put", "post", AT_POST, "Put")
	await now_at("mill_cut")
	await snap("cut_here")
	await click_on("strap", "shed", AT_POST + Vector3(0, 0, 0.35), "Fastened to the wall")
	await snap("fastened")
	check("only the coil is cut", str(mill()["yard"]["copper"]) == "whole", str(mill()["yard"]))
	await _cut_it()
	await wait(0.6)
	await now_at("mill_join")
	await snap("cut")
	check("no notice stands over what Jocke says", not ((game.get("_hud") as Hud).get("_line") as Control).is_visible_in_tree(), "")
	check("he is told where", mark_texts().size() >= 1, str(mark_texts()))
	check("nobody says that it still goes past", not str((game.get("_hud") as Hud).call("spoken_text")).contains("straight past"), str((game.get("_hud") as Hud).call("spoken_text")))
	await _take_plug("to_office")
	await snap("plug_in_the_hand")
	check("ports are marked", mark_texts().size() == 1, str(mark_texts()))
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("it hangs again", game.get("_held") == null)
	await _take_plug("to_office")
	await _plug("m_half/1")
	await _take_plug("to_saw")
	await _plug("m_half/2")
	await snap("joined")
	check("both halves", joined("m_office/5", "m_half/1") and joined("m_half/2", "m_saw/eth0"))
	await _mended()


func _mended() -> void:
	check("it is mended", bool(mill()["mended"]), str(mill()))
	await now_at("see_list")
	if mill_play().spot != "saw":
		if mill_play().spot == "office":
			await over_to("yard")
		await over_to("saw")
	await sit("m_saw")
	await wait(12.0)
	check("the list stays", (game.get("_monitors") as Dictionary)["m_saw"].screen.has_order_list())
	await snap("saw_list_stays")
	await now_at("show_mill")
	await stand()
	await over_to("yard")
	await over_to("office")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	await hear_out()
	await snap("rolf_mended")
	if not (mill()["lost"] as Array).is_empty():
		await say("will_test")
		await end_talk()
		await now_at("count_mill")
		await _count_over("ping_good")
		check("all of them came back", mill()["counted"] == [50, 50] and printed("m_pc").contains("50 sent, 50 received, 0% lost."), str(mill()["counted"]))
		await stand()
		await now_at("show_mill")
		await meet("rolf", Vector3(3.00, 0, -0.95))
		await hear_out()
		await snap("rolf_asks_how_it_went")
		await say("count_both")
		await snap("rolf_and_the_number")
	await say("finished")
	check("it goes dark while he looks at the list", _was_dark)
	await say("too_long")
	await _what_was_done()
	await snap("rolf_and_the_bill")
	await until(func() -> bool: return not talk().is_open)
	if talk().is_open:
		await end_talk()
	await now_at("home_mill")
	await over_to("yard")
	await drive("garage", Vector3(5.6, -0.55, 4.8))
	await now_at("mill_invoice")


func _screen_of(id: String) -> PcScreen:
	return (game.get("_monitors") as Dictionary)[id].screen


## What stands in the command window there.
func printed(id: String) -> String:
	return (_screen_of(id).get("_output") as RichTextLabel).text


## Fifty from the office. While they are written the list, the lamps and the answers go together.
func _count_over(picture: String) -> void:
	await sit("m_pc")
	var began: int = Time.get_ticks_msec()
	await console("m_pc", "ping -c 50 192.168.0.20")
	await wait(4.0)
	await snap(picture + "_half_way")
	await until(func() -> bool: return not _screen_of("m_pc").is_busy(), 40.0)
	check("fifty are no wait", Time.get_ticks_msec() - began < 25000, "%d ms" % (Time.get_ticks_msec() - began))
	await wait(0.5)
	await snap(picture)


## Order it, sleep, and come back, through the host: the garage has tests of its own.
func _fetch(item: String) -> void:
	await over_to("yard")
	await drive("garage", Vector3(5.6, -0.55, 4.8))
	var host: GameHost = game.get("_host") as GameHost
	check(item + " is ordered", bool(host.submit(OrderItemCommand.new(item, "mill"))["ok"]))
	for i: int in 6:
		if step() == "go_mill_parts":
			break
		host.submit(EndDayCommand.new(-1))
		await wait(0.4)
	await now_at("go_mill_parts")
	await wait(1.0)
	await drive("mill", Vector3(-0.2, 0, 1.7))
	await at_spot_now("yard")
	await over_to("office")


func _fibre() -> void:
	print("== fibre")
	await _fetch("fibre_set")
	await now_at("mill_fibre_box")
	await look(Vector3(3.55, 0, -1.75), Vector3(4.12, 0.10, -2.56))
	await wait(0.3)
	await snap("fibre_set_there")
	await click_on("box", "fibre_set", Vector3(3.35, 0, -1.75), "Unpack")
	await now_at("mill_fibre_walls")
	await _by_hand(["office", "saw"], true)
	await over_to("yard")
	await over_to("office")
	await now_at("mill_fibre_join")
	await look(AT_WALL + Vector3(-0.15, 0, 0.1), Vector3(4.79, 1.48, -2.40))
	await snap("fibre_box_up")
	await _at_socket("m_fo/fibre")
	await snap("fibre_in")
	await _pull("m_office/5")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	await _lead("m_fo/lan", "m_office/5")
	await look(Vector3(3.95, 0, -2.2), Vector3(4.75, 1.40, -2.35))
	await snap("office_wired")
	await over_to("yard")
	await over_to("saw")
	await _at_socket("m_fs/fibre")
	check("the fibre is joined", joined("m_fo/fibre", "m_fs/fibre"))
	await _pull("m_saw/eth0")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	await _lead("m_fs/lan", "m_saw/eth0")
	await look(Vector3(36.05, 0, -47.65), Vector3(37.2, 1.10, -47.55))
	await snap("saw_wired")
	await _mended()


## Where one stands to screw a converter up, and what one looks at then.
const SCREW: Dictionary[String, Array] = {"office": [Vector3(3.75, 0, -2.25), Vector3(4.80, 1.545, -2.375)], "saw": [Vector3(36.55, 0, -47.50), Vector3(37.40, 1.545, -47.22)]}
const FOOT: Dictionary[String, Vector3] = {"hut": Vector3(7.05, -0.55, -2.10), "shed": Vector3(11.75, -0.55, -19.22), "sawhouse": Vector3(36.95, -0.55, -45.30)}
const LADDER_AT: Dictionary[String, String] = {"office": "hut", "saw": "sawhouse"}


func glass() -> MillGlassPlay:
	return mill_play().get("_glass") as MillGlassPlay


## The converters on the walls and the fibre over the yard, one house after the other. With `hang` it goes up in every hook on the way.
func _by_hand(houses: Array, hang: bool) -> void:
	print("== by hand, %s first" % houses[0])
	if not hang:
		await _drum_before_boxes()
	await click_on("glass_box", "set", Vector3(3.55, 0, -1.95), "Take the two MC1s")
	await snap("two_converters")
	if houses[0] == "office":
		await _screw("office")
	if hang:
		await click_on("glass_drum", "drum", Vector3(3.55, 0, -1.95), "Pick up the drum")
		check("the drum is in the arms", glass().is_carrying())
	else:
		await click_drum()
		await look(BY_THE_DOOR, Vector3(-1.40, 1.30, 0.10))
		await wait(0.5)
		await snap("drum_at_the_frame")
		await look(BY_THE_DOOR, Vector3(-0.72, 0.0, -0.40))
		await wait(0.5)
		await snap("drum_looking_down")
	await over_to("yard")
	await snap("drum_in_the_arms")
	if houses[0] == "saw":
		await over_to("saw")
		await _walk_out_with_drum()
	var way: Array[String] = ["hut", "shed", "sawhouse"]
	if houses[0] == "saw":
		way.reverse()
	for id: String in way:
		var side: String = str(LADDER_AT.find_key(id)) if LADDER_AT.values().has(id) else ""
		if side == "" and not hang:
			continue
		await _go_to_foot(id)
		await _up(id)
		await snap("up_%s" % id)
		if side != "":
			await click_on_from_ladder("glass_hole", side, "Push the fibre in")
			await wait(0.9)
		if hang:
			await click_on_from_ladder("glass_hook", id, "Hang the fibre")
			await wait(0.4)
			await snap("lifting_%s" % id)
			await wait(1.6)
			await snap("hung_%s" % id)
		await _down_again()
		if id != way[-1]:
			check("the drum comes along again", glass().is_carrying())
			if not hang:
				await walk([Vector3(6.9, 0, -4.4), Vector3(8.2, 0, -8.6), Vector3(12.3, 0, -13.6)] as Array[Vector3])
				await click_world(MOUSE_BUTTON_RIGHT)
				await wait(0.4)
				await look(Vector3(11.6, 0, -13.6), Vector3(10.6, -0.6, -11.6))
				await snap("fibre_on_the_ground")
				await click_drum()
			await click_drum()
		if side != "" and not bool(mill()["glass"]["boxes"][MillGlass.BOX_OF[side]]["power"]):
			if id == way[-1] or houses[0] == "saw":
				if glass().is_carrying():
					await click_world(MOUSE_BUTTON_RIGHT)
					await wait(0.4)
				await over_to(side)
				await _screw(side)
				await over_to("yard")
				if id != way[-1]:
					await click_drum()


## The drum first. The converters stay where they can be seen, and the drum comes down where one stands.
func _drum_before_boxes() -> void:
	await click_on("glass_drum", "drum", Vector3(3.55, 0, -1.95), "Pick up the drum")
	check("the converters are still in the carton", (glass().get("_carton") as Node3D).get_node("Box1").visible and spot_of("glass_box", "set").enabled)
	await look(Vector3(3.55, 0, -1.95), (glass().get("_carton") as Node3D).get_node("Box1").global_position)
	check("they can be taken with the drum in the arms: " + prompt(), prompt() == "Take the two MC1s", prompt())
	check("the card is about the drum", not mill_play().in_the_middle_of().is_empty())
	await walk([Vector3(2.4, 0, -1.6)] as Array[Vector3])
	await look(Vector3(2.4, 0, -1.6), Vector3(1.4, 0.6, -1.6))
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.5)
	var drum: Vector3 = (glass().get("_drum") as Node3D).global_position
	check("the drum stands where it was put down", not glass().is_carrying() and _flat(drum - player.global_position) < 0.9, str(drum))
	await snap("drum_put_down")
	check("the card says where the converters are", "carton" in mill_play().card_line(), mill_play().card_line())


func _walk_out_with_drum() -> void:
	check("it may be carried in, since nothing of it is in a wall yet", glass().is_carrying())
	await over_to("yard")


func click_drum() -> void:
	if glass().is_carrying():
		return  # taken along again at the foot of the ladder
	var at: Vector3 = spot_of("glass_drum", "drum").global_position
	var from: Vector3 = at + (player.global_position - at).normalized() * 0.9
	await click_on("glass_drum", "drum", Vector3(from.x, -0.55, from.z), "Pick up the drum")
	check("the drum is in the arms", glass().is_carrying())


func _screw(side: String) -> void:
	await look(SCREW[side][0], SCREW[side][1])
	check("a place for it: " + prompt(), prompt() == "Screw the MC1 to the wall here", prompt())
	await snap("ghost_" + side)
	await click_world()
	await wait(0.6)
	check("it is up", bool(device(MillGlass.BOX_OF[side])["present"]))
	check("it has no power by itself", not _view_of(MillGlass.BOX_OF[side]).is_powered())
	await snap("lead_hangs_" + side)
	if side == "office":
		# By the cord, where most people take hold of it.
		var cord: Interactable = glass().get("_spots")["glass_cord/" + MillGlass.BOX_OF[side]]
		await look(SCREW[side][0], cord.global_transform * cord.along[cord.along.size() / 3])
		check("the cord may be clicked: " + prompt(), prompt().begins_with("Put the power lead"), prompt())
		await click_world()
		await wait(0.4)
	else:
		await click_on("glass_lead", MillGlass.BOX_OF[side], SCREW[side][0], "Put the power lead")
	check("its lamp is lit", _view_of(MillGlass.BOX_OF[side]).is_powered())
	await wait(0.8)
	await snap("screwed_" + side)


## On foot over the yard, with whatever is carried.
func _go_to_foot(id: String) -> void:
	var to: int = {"hut": 3, "shed": SHED_AT, "sawhouse": WAY.size() - 1}[id]
	var from: int = _nearest_on_the_way()
	var points: Array[Vector3] = []
	for i: int in range(from, to + signi(to - from), signi(to - from)) if from != to else [from]:
		points.append(WAY[i])
	points.append(FOOT[id])
	check("to the ladder at the " + id, await walk(points), "stuck at " + str(player.global_position))


func _up(id: String) -> void:
	_turn_to((MillGlassPlay.LADDERS[id]["foot"] as Vector3) + Vector3(0, 1.4, 0))
	await wait(0.2)
	check("prompt at the ladder: " + prompt(), prompt() == "Climb the ladder", prompt())
	await click_world()
	await wait(0.7)
	check("on the ladder", player.is_climbing())
	check("the drum is on the ground", not glass().is_carrying())
	await snap("on_%s" % id)
	key(KEY_W, true)
	var was: float = -1.0
	while player.climbed_so_far() > was + 0.0001:
		was = player.climbed_so_far()
		await wait(0.25)
	key(KEY_W, false)
	await wait(0.9)
	var work: Vector3 = glass().call("_work_by_the_ladder")
	check("he looks at what he came up for", work == Vector3.INF or (work - player.camera().global_position).normalized().dot(-player.camera().global_basis.z) > 0.985)
	await snap("top_%s" % id)
	for turned: Vector2 in [Vector2(0, -1.3), Vector2(1.5, -0.4), Vector2(3.0, -0.7)] if id == "hut" else [Vector2(-1.2, -0.9)]:
		var was_yaw: float = player.get("_yaw")
		player.set("_yaw", was_yaw + turned.x)
		player.set("_pitch", turned.y)
		await wait(0.2)
		await snap("round_%s" % id)
		player.set("_yaw", was_yaw)
	check("as far up as one gets: %.2f" % player.climbed_so_far(), player.climbed_so_far() > 1.0)


## The coil in the box: looked at first, left as it is, and then cut on purpose.
func _cut_it() -> void:
	var page: NotePage = (game.get("_errands") as ErrandPlay).page
	for answer: String in ["Leave it as it is", "Cut the cable"]:
		await click_on("cut", "shed", AT_POST, "")
		await wait(0.4)
		check("what it means is on a paper first", page.is_open and str(mill()["yard"]["copper"]) == "whole", str(mill()["yard"]))
		await snap("asked_about_the_cable")
		for button: Node in page.find_children("*", "Button", true, false):
			if (button as Button).is_visible_in_tree() and (button as Button).text == answer:
				await mouse(centre_of(button as Control))
				break
		await wait(0.5)
	check("now it is cut", str(mill()["yard"]["copper"]) == "cut", str(mill()["yard"]))


func click_on_from_ladder(kind: String, target: String, wanted: String) -> void:
	var spot: Interactable = spot_of(kind, target)
	for i: int in 24:
		_turn_to(spot.global_position)
		await wait(0.1)
		if prompt().begins_with(wanted):
			break
		# It is further down.
		key(KEY_S, true)
		await wait(0.12)
		key(KEY_S, false)
	check("%s %s from the ladder: %s" % [kind, target, prompt()], prompt().begins_with(wanted), "eye %s, thing %s" % [player.camera().global_position, spot.global_position])
	await click_world()
	await wait(0.3)


func _down_again() -> void:
	key(KEY_S, true)
	check("down again", await until(func() -> bool: return not player.is_climbing(), 12.0))
	key(KEY_S, false)
	await wait(0.3)


func _glass_saw() -> void:
	await _in_the_office()
	await _by_hand(["saw", "office"], true)
	await _wire_it()
	await _mended()


func _in_the_office() -> void:
	if mill_play().spot != "office":
		await over_to("office")
	await now_at("mill_fibre_walls")


func _glass_ground() -> void:
	await _in_the_office()
	await _by_hand(["office", "saw"], false)
	await _wire_it()
	check("it works on the ground", bool(mill()["mended"]))
	await _see_it_stay()
	await now_at("mill_fibre_up")
	await snap("on_the_ground")
	await over_to("yard")
	await over_to("office")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	await say("finished")
	await snap("rolf_about_the_fibre")


## The plugs, from whichever house one is nearest, and the old cable out of the way.
func _wire_it() -> void:
	for spot: String in ["saw", "office"] if mill_play().spot == "saw" or player.global_position.z < -30.0 else ["office", "saw"]:
		if mill_play().spot != spot:
			if mill_play().spot != "yard":
				await over_to("yard")
			await over_to(spot)
		check("the card is about the plug alone", mill_play().card_line().begins_with("Take the plug"), mill_play().card_line())
		await _at_socket("m_fo/fibre" if spot == "office" else "m_fs/fibre")
		if spot == "saw":
			check("then the old cable", "black cable" in mill_play().card_line(), mill_play().card_line())
		await _pull("m_office/5" if spot == "office" else "m_saw/eth0")
		if spot == "saw":
			await wait(0.5)
			await snap("cable_in_the_hand")
		await click_world(MOUSE_BUTTON_RIGHT)
		await wait(0.4)
		await look(SCREW[spot][0], SCREW[spot][1] + Vector3(0, -0.10, 0))
		await wait(0.3)
		await snap("fibre_in_" + spot)
		check("then a new one, and where it is", "patch cables with you" in mill_play().card_line(), mill_play().card_line())
		if spot == "office":
			# From the switch, and by the box itself.
			await _at_socket("m_office/6")
			check("the card says where the other end goes", "LAN" in mill_play().held_words(), mill_play().held_words())
			await click_on("look", "m_fo", SCREW["office"][0], "Plug in")
			check("m_fo is joined", joined("m_fo/lan", "m_office/6"))
		else:
			await click_on("look", "m_fs", SCREW["saw"][0], "Plug in a new cable")
			check("an end is in the hand", game.get("_held") != null)
			await snap("new_cable_from_mc1")
			await _plug("m_saw/eth0")
			check("m_fs is joined", joined("m_fs/lan", "m_saw/eth0"))


## He asks what was done about it only when he has not agreed to it himself.
func _what_was_done() -> void:
	for line: String in ["did_fibre", "did_old", "did_new"]:
		if SiteTalk.says(state(), "rolf").has(line):
			await say(line)


func _old() -> void:
	print("== fibre, and the old cable still in the switch")
	await _fetch("fibre_set")
	await click_on("box", "fibre_set", Vector3(3.35, 0, -1.75), "Unpack")
	await _by_hand(["office", "saw"], true)
	await over_to("yard")
	await over_to("office")
	await _at_socket("m_fo/fibre")
	await _lead("m_fo/lan", "m_office/6")
	await over_to("yard")
	await over_to("saw")
	await _at_socket("m_fs/fibre")
	await _pull("m_saw/eth0")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("the host knows which end is in", [str(mill()["yard"]["office"]), str(mill()["yard"]["saw"])] == ["m_office/5", ""], str(mill()["yard"]))
	await _lead("m_fs/lan", "m_saw/eth0")
	check("lightning has a way in", bool(mill()["exposed"]))
	# He says so before Rolf is told. This one tells Rolf all the same.
	await _see_it_stay("mill_pull_old")
	await now_at("mill_pull_old")
	await over_to("yard")
	await over_to("office")
	await wait(0.6)
	check("the plug that is still in is marked", mark_texts().has("pull this one out"), str(mark_texts()))
	await meet("rolf", Vector3(3.00, 0, -0.95))
	await say("finished")
	check("it goes dark while he looks at the list", _was_dark)
	await say("too_long")
	await _what_was_done()
	await snap("rolf_and_the_bill")
	await until(func() -> bool: return not talk().is_open)
	if talk().is_open:
		await end_talk()
	await now_at("mill_pull_old")
	await snap("pull_the_old_one")
	await _pull("m_office/5")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("lightning has no way in", not bool(mill()["exposed"]), str(mill()["yard"]))
	await now_at("home_mill")
	print("== in again, over the yard and back, and out once more")
	await _take_plug("whole")
	await _plug("m_office/7")
	await over_to("yard")
	await over_to("office")
	check("it is still in", str(mill()["yard"]["office"]) == "m_office/7", str(mill()["yard"]))
	await now_at("mill_pull_old")
	await _pull("m_office/7")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	await now_at("home_mill")
	await over_to("yard")
	await drive("garage", Vector3(5.6, -0.55, 4.8))
	await now_at("mill_invoice")


func _drum() -> void:
	print("== one more of the same")
	await _fetch("drum")
	await now_at("mill_drum")
	await click_on("box", "drum", Vector3(3.45, 0, -1.60), "Unpack")
	await snap("new_cable")
	await now_at("mill_same_again")
	check("the same two ports", joined("m_office/5", "m_saw/eth0"))
	check("it did not help", not bool(mill()["mended"]))


## Whatever can be pulled out goes in again, with both hands and in both orders, and nothing is reached through a wall.
func _try() -> void:
	print("== out and in again")
	for pair: Array in [["m_fibre/lan", "m_router/wan"], ["m_router/lan1", "m_office/1"], ["m_office/2", "m_pc/eth0"]]:
		for end: int in 2:
			await _pull(pair[end])
			await _plug(pair[end])
			check("%s and %s again" % pair, joined(pair[0], pair[1]))
	await _pull("m_office/5")
	await snap("black_in_the_hand")
	await _plug("m_office/7")
	check("another port will do", joined("m_office/7", "m_saw/eth0"))
	await _pull("m_office/7")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.6)
	await look(AT_WALL, Vector3(4.75, 1.05, -2.40))
	await snap("black_hangs")
	await over_to("yard")
	await over_to("saw")
	await _pull("m_saw/eth0")
	await _plug("m_saw/eth0")
	check("nothing is joined by one end", not joined("m_office/7", "m_saw/eth0"))
	await _pull("m_saw/eth0")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.6)
	await look(Vector3(36.1, 0, -47.6), Vector3(36.9, 0.3, -47.7))
	await snap("saw_hangs")
	await _take_plug("whole")
	await _plug("m_saw/eth0")
	await over_to("yard")
	await over_to("office")
	await _take_plug("whole")
	await _plug("m_office/5")
	check("joined as it was", joined("m_office/5", "m_saw/eth0"))
	print("== cut first, and the box after")
	await over_to("yard")
	await over_to("shed")
	await _cut_it()
	await wait(0.5)
	await now_at("mill_box")
	check("the way to the bag is marked", (game.get("_steps").get("_now_marked") as Array).size() == 1 and "the office" in mark_texts(), str(mark_texts()))
	await over_to("office")
	await _pull("m_office/5")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	await click_on("box", "s8_rolf", Vector3(1.35, 0, -1.55), "Pick up")
	await over_to("yard")
	await over_to("shed")
	await click_on("put", "post", AT_POST, "Put")
	await click_on("take", "m_half", AT_POST, "Pull the power lead")
	check("it is out again", not bool(device("m_half")["present"]))
	await over_to("office")
	await click_on("box", "s8_rolf", Vector3(1.35, 0, -1.55), "Pick up")
	await over_to("yard")
	await over_to("shed")
	await click_on("put", "post", AT_POST, "Put")
	await _take_plug("to_saw")
	await _plug("m_half/3")
	await _take_plug("to_office")
	await _plug("m_half/4")
	check("the office end hangs, so this is no cable yet", not joined("m_half/4", "m_office/5"))
	check("the way to it is marked", (game.get("_steps").get("_now_marked") as Array).size() == 1 and "the office" in mark_texts(), str(mark_texts()))
	await over_to("office")
	await _take_plug("to_office")
	await _plug("m_office/5")
	check("now it is", joined("m_half/4", "m_office/5"))
	check("and the list gets there", bool(mill()["mended"]))
	print("== through the walls")
	var reached := PackedStringArray()
	# The first four stand out of doors, where the ladders are. The last three stand indoors, each behind the wall of one.
	for from: Array in [[Vector3(5.6, -0.55, -1.2), "yard"], [Vector3(2.0, -0.55, 1.75), "yard"], [Vector3(38.2, 0, -47.7), "saw"], [Vector3(36.6, 0, -46.3), "saw"],
			[Vector3(4.55, 0, -2.1), "office", true], [Vector3(37.0, 0, -47.4), "saw", true], [Vector3(14.9, 0, -19.2), "shed", true]]:
		var is_indoors: bool = from.size() == 3
		for node: Node in get_nodes_in_group("interactable"):
			var item := node as Interactable
			if play().room.is_ancestor_of(item) and not item.kind in ["door", "leave"] and item.is_visible_in_tree() and item.enabled and (item.kind == "ladder") == is_indoors:
				await look(from[0], item.global_position)
				var seen: Interactable = game.call("_look_target") as Interactable
				if seen == item:
					reached.append("%s %s from %s" % [item.kind, item.target, str(from[0])])
	check("nothing is used through a wall", reached.is_empty(), ", ".join(reached))


## The evening is left in the middle of the work, and the game is started again: nothing is lost and nothing is joined by itself.
func _again() -> void:
	print("== left in the middle")
	await click_on("box", "s8_rolf", Vector3(1.35, 0, -1.55), "Pick up")
	await _start_again()
	check("the bag is on the desk again", not play().has_hands_full() and not bool(device("m_half")["present"]))
	await _go_from_the_start("office")
	await click_on("box", "s8_rolf", Vector3(1.35, 0, -1.55), "Pick up")
	await over_to("yard")
	await over_to("shed")
	await click_on("put", "post", AT_POST, "Put")
	await _cut_it()
	await wait(0.5)
	await _take_plug("to_office")
	await _plug("m_half/2")
	await _take_plug("to_saw")
	print("== with a plug in the hand")
	await _start_again()
	check("one half is in", joined("m_office/5", "m_half/2"))
	check("the other one is not", not joined("m_half/1", "m_saw/eth0") and not joined("m_half/2", "m_saw/eth0"))
	await _go_from_the_start("shed")
	await snap("again_at_the_post")
	await now_at("mill_join")
	print("== over the yard with a plug in the hand")
	await _take_plug("to_saw")
	await over_to("office")
	check("nobody carries the end of it away", game.get("_held") == null)
	await over_to("yard")
	await over_to("shed")
	await _take_plug("to_saw")
	await _plug("m_half/1")
	check("both halves", joined("m_half/1", "m_saw/eth0"))
	print("== home in the middle, and back the same evening")
	await _pull("m_half/1")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	await over_to("office")
	await over_to("yard")
	await drive("garage", Vector3(5.6, -0.55, 4.8))
	await now_at("go_mill_again")
	await drive("mill", Vector3(-0.2, 0, 1.7))
	await at_spot_now("yard")
	await over_to("shed")
	await _take_plug("to_saw")
	await _plug("m_half/8")
	await _mended()


func _start_again() -> void:
	await wait(0.6)
	# What happens when the window is closed, without the window.
	game.call("_save")
	await stop_game()
	await start_game()
	await wait(2.0)


## Wherever the game puts the player when it is started at the sawmill.
func _go_from_the_start(to: String) -> void:
	await until(func() -> bool: return places().at == "mill" and mill_play() != null, 10.0)
	check("still at the sawmill", places().at == "mill", places().at)
	if mill_play().spot != "yard" and mill_play().spot != to:
		await over_to("yard")
	if mill_play().spot != to:
		await over_to(to)


# ---------------------------------------------------------------------------
# After the thunder

## The phone on the bench, and what he says.
func _he_rings(answer: String, next: String) -> void:
	print("== Rolf rings")
	await wait(2.0)
	await now_at("phone_rolf")
	var phone: Node3D = game.get_node("Mobile") as Node3D
	check("the phone is there", phone.is_visible_in_tree())
	check("it rings", await until(func() -> bool: return play_phone_rings(), 15.0))
	var from: Vector3 = phone.global_position + Vector3(0, 0, 0.75)
	from.y = 0.0
	if mode == "storm_new":
		# He rings off, and is rung back.
		check("he rings off", await until(func() -> bool: return not play_phone_rings(), 90.0))
		await snap("he_rang_off")
		await click_on("phone", spot_under(phone).target, from, "Call back")
	else:
		await click_on("phone", spot_under(phone).target, from, "Answer")
	check("Rolf talks", await until(func() -> bool: return talk().is_open))
	check("it is Rolf", (talk().get("_name") as Label).text == "Rolf Westin", (talk().get("_name") as Label).text)
	print("        Rolf: ", await hear_out())
	await snap("phone_rolf")
	print("        Rolf: ", await say(answer))
	await until(func() -> bool: return not talk().is_open, 3.0)
	if talk().is_open:
		await end_talk()
	if next != "":
		await now_at(next)


## Out there, in, and he has said what he knows.
func _out_after_it() -> void:
	await wait(1.0)
	await drive("mill", Vector3(-0.2, 0, 1.7))
	await at_spot_now("yard")
	await wait(1.5)
	check("the weather is said once", line_text().contains("sawdust"), line_text())
	check("the yard is wet", bool(play().room.call("is_wet")))
	var cat: Node3D = play().room.get_node("Cat") as Node3D
	check("the cat is on the table under the lamp, and not on the sack where it drips", cat.position.x < 15.0 and bool(play().room.call("is_shed_lamp_on")) and (play().room.get_node("Shed/ShedWet") as Node3D).visible, str(cat.position))
	await snap("wet_yard")
	await look(Vector3(5.6, -0.55, 4.8), Vector3(-4.5, 1.4, 28.0))
	await snap("neighbour")
	await now_at("storm_first")
	await over_to("office")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	print("        Rolf: ", await hear_out())
	await snap("rolf_after_it")
	await end_talk()
	await now_at("storm_look")


func line_text() -> String:
	return ((game.get("_hud") as Hud).get("_line_label") as Label).text


func _view_of(id: String) -> DeviceView:
	return (game.get("_devices") as Dictionary)[id] as DeviceView


func _look_at_dead(id: String, from: Vector3) -> void:
	check(id + " has no lamp lit", not _view_of(id).is_powered())
	check(id + " is burnt", (mill_play().get("_burnt") as Dictionary).has(id))
	await snap("dead_" + id)
	await click_on("look" if id != "m_router" else "router5", id, from, "Look at")
	check("it is said to be dead", line_text().contains("is dead"), line_text())
	await snap("dead_said_" + id)
	# Close to, as somebody who leans in sees it.
	var camera: Camera3D = player.camera()
	var wide: float = camera.fov
	await look(from, (mill_play().get("_burnt") as Dictionary)[id].global_position)
	camera.fov = 16.0
	await wait(0.2)
	await snap("soot_" + id)
	camera.fov = wide


func _choose_storm(id: String) -> void:
	if mill_play().spot != "office":
		if mill_play().spot == "saw":
			await over_to("yard")
		await over_to("office")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	print("        Rolf: ", await say(id))
	await end_talk()


## Sits down in the saw house until the list has stayed for a while.
func _see_it_stay(step: String = "see_list") -> void:
	await now_at(step)
	if mill_play().spot == "office":
		await over_to("yard")
	if mill_play().spot != "saw":
		await over_to("saw")
	await sit("m_saw")
	check("it is seen to stay", await until(func() -> bool: return (mill()["looked"] as Array).has("list_stays"), 40.0))
	await wait(1.0)
	await snap("seen_to_stay")
	await stand()


## He looks, says it is right, and the player goes home and writes the invoice when there is one.
func _it_is_right(bill: bool) -> void:
	check("it is mended", bool(mill()["mended"]), str(mill()))
	await _see_it_stay()
	await now_at("storm_show")
	if mill_play().spot != "office":
		if mill_play().spot == "saw":
			await over_to("yard")
		await over_to("office")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	var clock: int = int(state()["firm"]["clock"])
	var row_ids: Array = (talk().get("_rows") as Node).get_children().map(func(row: Node) -> String: return str(row.get_meta("id", "")))
	print("        Rolf: ", await say(str(row_ids[0])))
	check("a quarter of an hour has gone", int(state()["firm"]["clock"]) - clock >= 15, str(int(state()["firm"]["clock"]) - clock))
	check("the page is back", talk().visible and talk().is_open)
	await snap("rolf_after_a_quarter")
	for i: int in 4:
		await hear_out()
		var open: Array = (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return not (row as Button).disabled)
		if not talk().is_open or open.is_empty():
			break
		print("        Rolf: ", await say(str((open[0] as Node).get_meta("id"))))
	if talk().is_open:
		await end_talk()
	await now_at("home_storm")
	await over_to("yard")
	await drive("garage", Vector3(5.6, -0.55, 4.8))
	if not bill:
		check("nothing to pay", str(mill()["storm"]) == "over", str(mill()["storm"]))
		return
	await now_at("storm_invoice")
	var host: GameHost = game.get("_host") as GameHost
	check("the invoice", bool(host.submit(InvoiceMillCommand.new())["ok"]))
	await now_at("wait_mill_paid")


func _the_dead_one_on_the_post() -> void:
	await _he_rings("storm_come", "go_mill_storm")
	await _out_after_it()
	await over_to("yard")
	await over_to("shed")
	await _look_at_dead("m_half", AT_POST)
	await now_at("storm_mend")


func _storm_new() -> void:
	await _the_dead_one_on_the_post()
	await _choose_storm("storm_new")
	await now_at("home_mill_order")
	await _fetch("s8")
	await now_at("storm_swap")
	check("one mark", mark_texts().size() == 1, str(mark_texts()))
	await click_on("box", "s8", TO_NEW_BOX, "Pick up")
	await snap("new_one_in_the_arms")
	await over_to("yard")
	await over_to("shed")
	await click_on("put", "post", AT_POST, "Put")
	check("the new one is there", bool(state()["devices"]["m_new"]["present"]) and not bool(state()["devices"]["m_half"]["present"]))
	check("both halves are in it", joined("m_office/5", "m_new/1") and joined("m_new/2", "m_saw/eth0"), str(state()["cables"]))
	check("its lamps are lit", _view_of("m_new").is_powered())
	await wait(1.0)
	await snap("swapped")
	await _it_is_right(true)


func _storm_fibre() -> void:
	await _the_dead_one_on_the_post()
	await _choose_storm("storm_fibre")
	await _fetch("fibre_set")
	await now_at("mill_fibre_box")
	await click_on("box", "fibre_set", Vector3(3.35, 0, -1.75), "Unpack")
	await now_at("mill_fibre_walls")
	await _by_hand(["saw", "office"], true)
	await over_to("office")
	await now_at("mill_fibre_join")
	await _at_socket("m_fo/fibre")
	await _pull("m_office/5")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("the host knows that it is out", str(mill()["yard"]["office"]) == "", str(mill()["yard"]))
	await _lead("m_fo/lan", "m_office/6")
	await over_to("yard")
	await over_to("saw")
	await _at_socket("m_fs/fibre")
	await _pull("m_saw/eth0")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	await _lead("m_fs/lan", "m_saw/eth0")
	check("lightning has no way in", not bool(mill()["exposed"]), str(mill()["yard"]))
	await _it_is_right(true)


func _storm_glass() -> void:
	await _he_rings("glass_yes", "")
	await wait(1.0)
	await drive("mill", Vector3(-0.2, 0, 1.7))
	await at_spot_now("yard")
	check("the yard is wet", bool(play().room.call("is_wet")))
	await wait(1.0)
	await look(Vector3(5.6, -0.55, 4.8), Vector3(-4.5, 1.4, 28.0))
	await snap("neighbour_is_dark")
	await over_to("office")
	for id: String in ["m_router", "m_office", "m_fibre", "m_fo"]:
		check(id + " is lit", _view_of(id).is_powered())
	check("nothing is burnt", (mill_play().get("_burnt") as Dictionary).is_empty())
	await look(Vector3(3.95, 0, -2.2), Vector3(4.75, 1.40, -2.35))
	await snap("office_all_lit")
	await over_to("yard")
	await over_to("saw")
	await sit("m_saw")
	await wait(1.0)
	check("the list is there", (game.get("_monitors") as Dictionary)["m_saw"].screen.has_order_list())
	await snap("list_is_there")
	await stand()


func _storm_left() -> void:
	await _he_rings("storm_come_unpaid", "go_mill_storm")
	await _out_after_it()
	await look(TO_BOX, (_view_of("m_office") as Node3D).global_position)
	await _look_at_dead("m_office", TO_BOX)
	await now_at("storm_pull")
	await _pull("m_office/5")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("the host knows that it is out", str(mill()["yard"]["office"]) == "", str(mill()["yard"]))
	await snap("soot_without_the_plug")
	await now_at("storm_swap")
	await click_on("box", "s8_rolf", Vector3(1.35, 0, -1.55), "Pick up")
	await click_on("look", "m_office", TO_BOX, "Put")
	check("nothing is burnt", (mill_play().get("_burnt") as Dictionary).is_empty())
	check("its lamps are lit", _view_of("m_office").is_powered())
	await wait(1.0)
	await snap("swapped_in_the_office")
	await _it_is_right(false)


# ---------------------------------------------------------------------------
# On foot

func _ready_out_there(from: String) -> void:
	if from != "":
		_ready_mill(from)
		return
	var case: RefCounted = (load("res://tests/case_sawmill.gd") as GDScript).new()
	var h: GameHost = case.call("shown_round") as GameHost
	if mode == "words":
		case.call("see_it_go", h)
		for mark: String in ["mark_office", "mark_saw"]:
			h.submit(LookCommand.new(mark))
	if mode == "evening":
		case.call("glass", h)
		h.submit(LookCommand.new("m_saw"))
		h.submit(ShowWorkCommand.new("mill"))
		h.submit(GoCommand.new("garage"))
	if mode == "saw_evening":
		case.call("half", h)
		case.call("works", h, "half")
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))


## What is on the screen and on the boxes, against what the host says. "" when they agree.
func _disagree() -> String:
	var now: bool = bool(mill()["list_now"])
	var lamps: Array = []
	for port: String in ["m_saw/eth0", "m_office/5"]:
		var view: DeviceView = (game.get("_devices") as Dictionary)[port.get_slice("/", 0)]
		lamps.append((view.get("_links") as Dictionary).get(port.get_slice("/", 1), false))
	var shown: bool = (game.get("_monitors") as Dictionary)["m_saw"].screen.has_order_list()
	return "" if shown == now and lamps == [now, now] else "host %s, list %s, lamps %s" % [now, shown, lamps]


func _link() -> void:
	player.global_position = AT_CABINET
	await wait(0.5)
	await sit("m_saw")
	var wrong: PackedStringArray = []
	var both: Dictionary = {}
	var until_then: int = Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < until_then:
		both[bool(mill()["list_now"])] = true
		if _disagree() != "":
			wrong.append(_disagree())
		await wait(0.2)
	check("a minute at the screen: they agree", wrong.is_empty(), str(wrong))
	check("and both are seen", both.size() == 2)
	for turn: int in 6:
		var wanted: bool = turn % 2 == 1
		check("the list is " + ("there" if wanted else "gone"), await until(func() -> bool: return (game.get("_monitors") as Dictionary)["m_saw"].screen.has_order_list() == wanted, 40.0))
		for again: int in 2:
			var before: int = console_text("m_saw").length()
			await console("m_saw", "ping 192.168.0.10")
			await wait(0.1)
			var now: bool = bool(mill()["list_now"])
			var held: bool = true
			var screen: PcScreen = (game.get("_monitors") as Dictionary)["m_saw"].screen
			while screen.is_busy():
				held = held and bool(mill()["list_now"]) == now and _disagree() == ""
				await process_frame
			var said: String = console_text("m_saw").substr(before)
			check("ping %d.%d says the same as the list beside it" % [turn, again], held and said.contains("4 received") == now and (last_code() == "OK") == now, "list %s, held %s: %s" % [now, held, said])
			if turn < 2 and again == 0:
				await snap("link_" + ("there" if now else "gone"))
	await stand()


## Everything the player has in front of him or in his hands.
func _as_it_is() -> Dictionary:
	var seen: Interactable = game.call("_look_target") as Interactable
	var sheet_now: Object = game.get("_open_sheet")
	var hud := game.get("_hud") as Hud
	var held: Object = game.get("_held")
	var out: Dictionary = {
		"holds": held.get_instance_id() if held != null else 0, "from": str(game.get("_held_fixed_port")),
		"carries": str(mill_play().get("_held_item")), "in hand": str(mill_play().get("_in_hand")),
		"looks at": seen.kind + " " + seen.target if seen != null else "", "prompt": prompt(), "tags": str(mark_texts()),
		"sheet": sheet_now.get_instance_id() if sheet_now != null else 0, "jocke": line_text(), "strip": str(hud.call("spoken_text")), "card": card_text(),
		"mode": int(game.get("_mode")), "door": bool(play().room.call("is_door_open")),
		"stands": player.global_position.snappedf(0.01), "head": player.camera().global_rotation.snappedf(0.01),
		"talks": talk() != null and talk().is_open,
	}
	if out["talks"]:
		out["words"] = (talk().get("_said") as Label).text if talk().get("_said") is Label else str(talk().get("_said").get("text"))
		out["choices"] = str((talk().get("_rows") as Node).get_children().map(func(row: Node) -> int: return row.get_instance_id()))
	for node: Node in root.find_children("*", "CableView", true, false):
		var tube := node.get("_tube") as MeshInstance3D
		if tube != null and tube.mesh != null and tube.is_visible_in_tree():
			var box: AABB = tube.global_transform * tube.get_aabb()
			out["cable %d %s %s" % [node.get_instance_id(), node.get("port_a"), node.get("port_b")]] = "%s %s" % [box.position.snappedf(0.02), box.size.snappedf(0.02)]
	var focus: Control = (game.get("_monitors") as Dictionary)["m_saw"].screen.get_viewport().gui_get_focus_owner()
	out["writes"] = str(focus.get("text")) if focus is LineEdit else ""
	return out


## The state of the next turn arrives now. `by_itself`: the room sends it, as it does when the seconds are over.
func _turn_now(by_itself: bool) -> bool:
	var before: int = int(mill()["turn"])
	if by_itself:
		mill_play().set("_turn_until", 0.0)
	else:
		(game.get("_host") as GameHost).submit(LineTurnCommand.new())
	return await until(func() -> bool: return int(mill()["turn"]) != before, 3.0)


func _nothing_notices(what: String, by_itself: bool = true) -> void:
	await wait(3.0)
	for again: int in 2:
		var before: Dictionary = _as_it_is()
		var was: bool = bool(mill()["list_now"])
		check("%s: the link turns" % what, await _turn_now(by_itself) and bool(mill()["list_now"]) != was)
		var other: Dictionary[String, String] = {}
		var began: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() < began + 1500:
			var now: Dictionary = _as_it_is()
			for name_of: String in now.keys() + before.keys():
				# What was said before goes away by itself after a while.
				if name_of in ["strip", "jocke"] and str(now[name_of]) == "":
					continue
				if str(now.get(name_of, "gone")) != str(before.get(name_of, "gone")) and not other.has(name_of):
					other[name_of] = "%s -> %s" % [before.get(name_of, "gone"), now.get(name_of, "gone")]
			await process_frame
		check("%s: nothing notices" % what, other.is_empty(), str(other))


func _turns() -> void:
	print("== nothing has been touched yet")
	await over_to("saw")
	await _nothing_notices("in the saw house, as he came")
	await over_to("office")
	await _nothing_notices("in the office, as he came")
	print("== by itself, and not too often")
	var turns: int = int(mill()["turn"])
	var began: int = Time.get_ticks_msec()
	check("it turns by itself", await until(func() -> bool: return int(mill()["turn"]) != turns, 90.0))
	print("        after %.0f s" % (float(Time.get_ticks_msec() - began) / 1000.0))
	print("== looking at things")
	await look(TO_BOX, spot_of("look", "m_office").global_position)
	await _nothing_notices("looking at the switch")
	await look(Vector3(4.15, 0, -2.50), Vector3(4.79, 1.7, -2.655))
	await _nothing_notices("looking at the cable")
	print("== with a plug in the hand")
	await _pull("m_router/wan")
	await look(TO_BOX, (game.get("_devices") as Dictionary)["m_office"].call("hand", "6").origin)
	await _nothing_notices("a plug over a free port")
	await snap("turns_plug")
	await _plug("m_router/wan")
	check("and it goes in", joined("m_fibre/lan", "m_router/wan"))
	print("== with a box in the arms")
	await click_on("box", "s8_rolf", Vector3(1.35, 0, -1.55), "Pick up")
	await look(BY_THE_DOOR, Vector3(4.6, 1.2, -2.0))
	await _nothing_notices("a box in the arms")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("it is back on the desk", not play().has_hands_full())
	print("== with Rolf")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	await hear_out()
	await _nothing_notices("Rolf has said it", false)
	await end_talk()
	await wait(0.6)
	await click_on("person", "rolf", Vector3(3.00, 0, -0.95))
	await until(func() -> bool: return talk().is_open)
	var last: int = 0
	var turned: bool = false
	var back: bool = false
	for i: int in 200:
		var letters: int = talk().get("_said").get("visible_characters")
		if letters < 0:
			break
		back = back or letters < last
		last = letters
		if i == 5:
			turned = await _turn_now(false)
		await process_frame
	check("in the middle of a sentence: he goes on", talk().is_open and not back, "turned %s, %d letters" % [turned, last])
	await hear_out()
	await end_talk()
	print("== with the drawing open")
	await tap(KEY_TAB)
	await wait(0.8)
	var began_with: int = int(mill()["turn"])
	mill_play().set("_turn_until", 0.0)
	await wait(1.0)
	check("time stands still behind a page", int(mill()["turn"]) == began_with)
	await _nothing_notices("the drawing is open", false)
	await tap(KEY_ESCAPE)
	await wait(0.8)
	print("== at the computer")
	await sit("m_pc")
	var screen: PcScreen = (game.get("_monitors") as Dictionary)["m_pc"].screen
	await screen_click("m_pc", centre_of(screen.get("_output") as Control))
	await type("ping 192.168.0.")
	await _nothing_notices("half a command written")
	var typed: Control = screen.get_viewport().gui_get_focus_owner()
	check("the words are there still", typed is LineEdit and (typed as LineEdit).text == "ping 192.168.0.", str(typed))
	await stand()
	print("== half way through a door")
	for wanted: bool in [not bool(play().room.call("is_door_open")), bool(play().room.call("is_door_open"))]:
		await look(Vector3(-0.80, 0, -1.45), spot_of("door", "entrance").global_position)
		await click_world()
		await wait(0.25)
		check("the link turns while the door moves", await _turn_now(true))
		await wait(1.6)
		check("the door is %s" % ("open" if wanted else "shut"), bool(play().room.call("is_door_open")) == wanted)
	await _through_the_door()
	jumps = 0
	_restless = true
	_turn_all_the_time()
	check("out through the door", await walk([Vector3(-0.80, 0, -0.95), Vector3(-0.80, 0, 0.30), WAY[PORCH]] as Array[Vector3]))
	await over_to("shed")
	await over_to("saw")
	_restless = false
	check("and all the way to the saw house without a jump", jumps == 0, str(jumps))
	await wait(0.6)
	await look(Vector3(36.75, 0, -47.50), Vector3(37.38, 1.8, -47.43))
	await _nothing_notices("looking at the cable in the saw house")
	await sit("m_saw")
	await wait(1.0)
	check("the list and the lamps agree", _disagree() == "", _disagree())
	await stand()

var _restless: bool = false


func _turn_all_the_time() -> void:
	while _restless:
		mill_play().set("_turn_until", 0.0)
		await wait(0.7)


func _yard() -> void:
	print("== from the car")
	await snap("walk_1_start")
	var began: Vector3 = player.global_position
	check("on the ground", absf(player.global_position.y + 0.55) < 0.15, str(player.global_position))
	var furthest: float = 0.0
	for part: Node in mill_play().room.get_node("Outside/Yard").find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (part as MeshInstance3D).global_transform * (part as MeshInstance3D).get_aabb()
		for from: Vector3 in [Vector3(-12, 1.07, 11), Vector3(33, 1.07, 11), Vector3(-9, 1.07, -45), Vector3(40, 1.07, -45)]:
			for corner: int in 8:
				furthest = maxf(furthest, from.distance_to(box.get_endpoint(corner)))
	check("all of the wood is seen from every corner", player.camera().far > furthest, "sees %.0f m, furthest %.0f m" % [player.camera().far, furthest])
	await over_to("car")
	await _through_yard("office", 0.0)
	await wait(0.4)
	check("up on the hut's floor", absf(player.global_position.y) < 0.02, str(player.global_position.y))
	await look(Vector3(-0.72, 0, -1.6), Vector3(-0.70, 1.0, 6.0))
	await snap("walk_2_out_through_the_door")
	print("== the door shuts behind him, and he is not in its way")
	await walk([Vector3(-0.80, 0, -1.45)] as Array[Vector3])
	_turn_to(spot_of("door", "entrance").global_position)
	await wait(0.15)
	check("prompt: " + prompt(), prompt() == "Shut the door", prompt())
	await click_world()
	await wait(1.6)
	check("it is shut", not bool(play().room.call("is_door_open")))
	check("a shut door is solid", not await walk([Vector3(-0.80, 0, 1.2)] as Array[Vector3]))
	print("== with his nose on it")
	await _through_the_door()
	check("he has not been squeezed", player.global_position.z < -0.3, str(player.global_position))
	print("== the same from outside: he stands where he stands when it opens")
	if bool(play().room.call("is_door_open")):
		await walk([Vector3(-0.80, 0, 1.6)] as Array[Vector3])
		play().room.call("set_door", false)
		await wait(1.6)
	await walk([Vector3(-0.80, 0, 0.0)] as Array[Vector3])
	var stood: Vector3 = player.global_position
	check("outside, close to the door", stood.z > 0.2 and stood.z < 0.6, str(stood))
	check("the eyes are not between the jambs", player.camera().global_position.z > 0.30, str(player.camera().global_position))
	_turn_to(spot_of("door", "entrance").global_position)
	await wait(0.15)
	check("prompt: " + prompt(), prompt() == "Open the door", prompt())
	await click_world()
	await wait(1.8)
	check("it is open", bool(play().room.call("is_door_open")))
	check("and he has not moved", player.global_position.distance_to(stood) < 0.05, "%s, then %s" % [stood, player.global_position])
	print("== to the shed and the saw house")
	await _through_yard("shed", 0.0)
	await snap("walk_3_shed")
	await _through_yard("saw", 0.0)
	await snap("walk_4_saw")
	print("== between the sawdust and the planks, there and back")
	await walk([Vector3(35.80, 0, -47.6), Vector3(35.8, 0, -45.4), Vector3(33.6, 0, -43.4)] as Array[Vector3])
	check("from the saw house past the end of the planks", await walk([Vector3(29.6, 0, -42.2), Vector3(28.55, 0, -41.2), Vector3(28.45, 0, -35.0)] as Array[Vector3]), str(player.global_position))
	await look(Vector3(28.0, 0, -34.2), Vector3(29.0, 0.3, -42.0))
	await snap("walk_4b_between")
	check("and back again", await walk([Vector3(28.45, 0, -35.0), Vector3(28.55, 0, -41.2), Vector3(29.6, 0, -42.2), Vector3(33.6, 0, -43.4), Vector3(35.8, 0, -45.4)] as Array[Vector3]), str(player.global_position))
	await _through_yard("office", 25.0)
	print("== all the way from the hut to the saw house")
	await _through_yard("saw", 25.0)
	await look(Vector3(35.8, 0, -47.9), Vector3(20, 1.0, -20))
	await snap("walk_5_from_the_saw_house")
	for i: int in WAY.size():
		await look(WAY[i], WAY[maxi(i - 1, 0)] + Vector3(0.01, 1.0, 0) if i > 0 else Vector3(-0.8, 1.0, 0))
		await snap("walk_back_%02d" % i)
	print("== with a cable in the hand")
	await over_to("office")
	await _pull("m_office/2")
	await over_to("yard")
	check("it does not come along outside, and is told why", game.get("_held") == null and line_text().contains("few metres"), line_text())
	await snap("cable_too_short")
	await over_to("office")
	if not joined("m_office/2", "m_pc/eth0"):
		await _lead("m_office/2", "m_pc/eth0")
	await _pull("m_office/5")
	await over_to("yard")
	check("nor does the black one", game.get("_held") == null and line_text().contains("fastened"), line_text())
	await snap("black_cable_stays")
	await over_to("office")
	await _take_plug("whole")
	await _plug("m_office/5")
	check("it is joined again", joined("m_office/5", "m_saw/eth0"))
	print("== with the switch in the arms")
	await click_on("box", "s8_rolf", Vector3(1.35, 0, -1.55), "Pick up")
	await over_to("shed")
	check("it came along", play().has_hands_full())
	await click_on("put", "post", AT_POST, "Put")
	check("it is on the shed", bool(device("m_half")["present"]))
	check("nobody was moved, and it never went dark", jumps == 0, str(jumps))
	print("== home, and here again")
	await drive("garage", began)


func _through_yard(to: String, at_most: float) -> void:
	seconds = 0.0
	var from: String = mill_play().spot
	await over_to(to)
	print("        from the %s to the %s: %.1f s of walking" % [from, to, seconds])
	if at_most > 0.0:
		check("not more than %d s" % int(at_most), seconds <= at_most, "%.1f" % seconds)


func _old_save() -> void:
	check("out in the yard, on the ground", mill_play().spot == "yard" and absf(player.global_position.y + 0.55) < 0.15, "%s %s" % [mill_play().spot, player.global_position])
	await snap("old_save")
	await over_to("office")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	await hear_out()
	await end_talk()
	await over_to("saw")


## Every wall one can walk into has something to see where it is. First along the fence, and then everywhere.
## From the car's side of the yard into the hall, past the desk, along the edger, behind the saw and round the end of the
## track, back to the front, up the two steps and out through the strips.
const ROUND_THE_SAW: Array[Vector3] = [Vector3(18.4, 0, -41.5), Vector3(18.45, 0, -45.6), Vector3(18.5, 0, -47.6), Vector3(19.0, 0, -48.4), Vector3(22.8, 0, -48.6), Vector3(27.0, 0, -48.85),
		Vector3(31.6, 0, -49.6), Vector3(32.2, 0, -53.4), Vector3(27.0, 0, -53.4), Vector3(23.9, 0, -53.7), Vector3(17.2, 0, -54.4), Vector3(15.6, 0, -53.2), Vector3(11.0, 0, -52.6),
		Vector3(10.6, 0, -49.6), Vector3(12.6, 0, -48.6), Vector3(12.5, 0, -50.0), Vector3(10.6, 0, -49.8), Vector3(11.0, 0, -52.6), Vector3(15.6, 0, -53.2), Vector3(17.2, 0, -54.4),
		Vector3(23.9, 0, -53.7), Vector3(32.2, 0, -53.4), Vector3(35.9, 0, -52.4), Vector3(35.95, 0, -50.0), Vector3(35.95, 0, -48.4), Vector3(35.8, 0, -45.4)]


func _hall() -> void:
	var room: Node3D = play().room
	var pushed: Array[int] = [0]
	room.connect("strips_moved", func() -> void: pushed[0] += 1)
	var lowest: Array[float] = [9.0]
	var bent: Array[float] = [0.0]
	var watch := func() -> void:
		lowest[0] = minf(lowest[0], player.global_position.y)
		for push: float in room.get("_strip_push") as PackedFloat32Array:
			bent[0] = maxf(bent[0], absf(push))
	physics_frame.connect(watch)
	var date: Dictionary = firm()["date"]
	var page: WallCalendar = room.find_child("HallCalendar", true, false) as WallCalendar
	check("the calendar on the hall's wall is at the month of the visit, %d-%02d" % [page.year, page.month], page.year == int(date["year"]) and page.month == int(date["month"]), str(date))
	jumps = 0
	seconds = 0.0
	print("== over the yard to the big opening, round the saw, and out through the strips")
	check("to the opening", await walk([Vector3(6.4, 0, 1.8), Vector3(6.6, 0, -4.2), Vector3(12.3, 0, -13.6), AT_POST, Vector3(11.8, 0, -20.6), Vector3(12.8, 0, -22.7), Vector3(15.5, 0, -24.2), Vector3(18.0, 0, -36.0)] as Array[Vector3]))
	seconds = 0.0
	check("round the saw and out", await walk(ROUND_THE_SAW))
	print("        %.0f seconds" % seconds)
	check("and is out in the yard", player.global_position.z > -46.0 and mill_play().spot == MillPlay.YARD, str(player.global_position))
	check("the strips swung out of the way, %.2f m, and made a sound %d times" % [bent[0], pushed[0]], bent[0] > 0.3 and pushed[0] > 0)
	print("== and the same way back")
	var back: Array[Vector3] = ROUND_THE_SAW.duplicate()
	back.reverse()
	check("in through the strips, round, and out where the logs go in", await walk(back))
	check("nothing threw anybody about", jumps == 0, str(jumps))
	check("nobody fell through anything: never lower than %.2f" % lowest[0], lowest[0] > -0.75)
	await wait(2.0)
	bent[0] = 0.0
	await wait(0.3)
	check("the strips hang still again", bent[0] < 0.01, str(bent[0]))
	print("== pushing at everything in there")
	var stuck := PackedStringArray()
	for i: int in ROUND_THE_SAW.size() - 1:
		var at: Vector3 = ROUND_THE_SAW[i]
		if at.z > -47.2:
			continue
		for turn: int in 8:
			player.global_position = Vector3(at.x, float(room.call("floor_at", at)), at.z)
			player.set("_yaw", TAU * turn / 8.0)
			await physics_frame
			key(KEY_W, true)
			for f: int in 70:
				await physics_frame
			key(KEY_W, false)
			# Whatever corner one has pushed into, one can turn round and leave it.
			var there: Vector3 = player.global_position
			player.set("_yaw", TAU * turn / 8.0 + PI)
			key(KEY_W, true)
			# On a loaded computer the key arrives some frames late. Who is stuck is still there after 90.
			for f: int in 90:
				await physics_frame
				if player.global_position.distance_to(there) >= 0.3:
					break
			key(KEY_W, false)
			if player.global_position.distance_to(there) < 0.3 or player.global_position.y < -0.75 or not Rect2(8.6, -57.0, 28.8, 45.0).has_point(Vector2(there.x, there.z)):
				stuck.append("%s %s" % [there, player.global_position])
	check("no corner holds on to anybody, and nobody gets through a wall", stuck.is_empty(), ", ".join(stuck))
	physics_frame.disconnect(watch)


func _edge() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/sawmill_yard.json")) as Dictionary
	var line: Array = (plan["fence_west"] as Array) + (plan["fence"] as Array)
	play().room.call("set_shed_door", true, true)
	var seen := _what_is_seen()
	var fence := PackedVector2Array()
	for point: Array in line:
		fence.append(Vector2(float(point[0]), float(point[1])))
	print("== pushing at the fence, all the way round")
	var held: int = 0
	var got_out := PackedStringArray()
	for i: int in fence.size() - 1:
		var along: Vector2 = (fence[i + 1] - fence[i]).normalized()
		var out := Vector2(along.y, -along.x)
		if Geometry2D.is_point_in_polygon((fence[i] + fence[i + 1]) * 0.5 + out * 0.5, fence):
			out = -out
		var steps: int = maxi(int(fence[i].distance_to(fence[i + 1]) / 3.0), 1)
		for k: int in steps:
			var at: Vector2 = fence[i].lerp(fence[i + 1], (k + 0.5) / steps) - out * 0.9
			player.global_position = Vector3(at.x, -0.55, at.y)
			player.set("_yaw", atan2(-out.x, -out.y))
			player.set("_pitch", 0.0)
			await physics_frame
			key(KEY_W, true)
			for f: int in 50:
				await physics_frame
			key(KEY_W, false)
			var now := Vector2(player.global_position.x, player.global_position.z)
			if Geometry2D.is_point_in_polygon(now, fence):
				held += 1
			else:
				got_out.append(str(now))
	check("nobody gets through the fence, tried at %d places" % held, got_out.is_empty() and held > 40, ", ".join(got_out))
	print("== everything that stops one can be seen")
	var body := CapsuleShape3D.new()
	body.radius = 0.25
	body.height = 1.7
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var hits: int = 0
	var unseen: Dictionary[String, String] = {}
	var reached: Dictionary[Vector2i, bool] = {}
	var edge: Array[Vector2i] = [Vector2i(12, 9)]
	reached[edge[0]] = true
	var came: Dictionary[Vector2i, Vector2i] = {}
	var left := PackedStringArray()
	const CELL := 0.5
	while not edge.is_empty():
		var cell: Vector2i = edge.pop_back()
		var at := Vector3(cell.x * CELL, 0, cell.y * CELL)
		at.y = float(play().room.call("floor_at", at))
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if reached.has(cell + way):
				continue
			# Out in the wood there is nothing that stops anybody, and it would go on for ever.
			if not Rect2(-20.0, -62.0, 68.0, 82.0).has_point(Vector2(at.x, at.z)):
				if left.size() < 1:
					var steps := PackedStringArray()
					var back: Vector2i = cell
					while came.has(back) and (back.y < -86 or steps.size() < 3) and steps.size() < 40:
						steps.append("%.1f %.1f" % [back.x * CELL, back.y * CELL])
						back = came[back]
					left.append(" < ".join(steps))
				continue
			var step := Vector3(way.x, 0, way.y) * CELL
			var ask := PhysicsShapeQueryParameters3D.new()
			ask.shape = body
			ask.transform.origin = at + Vector3(0, 0.86, 0)
			ask.motion = step
			ask.exclude = [player.get_rid()]
			var free: PackedFloat32Array = space.cast_motion(ask)
			if free[0] >= 1.0:
				reached[cell + way] = true
				came[cell + way] = cell
				edge.append(cell + way)
				continue
			hits += 1
			ask.transform.origin += step * free[1]
			ask.motion = Vector3.ZERO
			ask.margin = 0.03
			var what: Dictionary = space.get_rest_info(ask)
			if what.is_empty():
				continue
			var there: Vector3 = what["point"]
			if not _is_seen_at(seen, at + step * free[0], Vector3(there.x, 0, there.z)):
				var solid := instance_from_id(int(what["collider_id"])) as CollisionObject3D
				unseen[str((solid.shape_owner_get_owner(solid.shape_find_owner(int(what["shape"]))) as Node).name)] = str(there)
	check("and nobody gets out of the place by any other way", left.is_empty(), "\n".join(left))
	check("there is a place to walk: %d m2" % int(reached.size() * CELL * CELL), reached.size() * CELL * CELL > 1200.0)
	check("%d times something was in the way, and it could be seen" % hits, hits > 100 and unseen.is_empty(), str(unseen))
	for place: Array in [["the shed's box", Vector2i(26, -36)], ["in front of the saw house", Vector2i(71, -90)], ["the car", Vector2i(-1, 11)], ["behind the hut", Vector2i(4, -10)], ["behind the stacks", Vector2i(-10, -40)],
			["behind the saw", Vector2i(36, -108)], ["the filing bench", Vector2i(20, -100)], ["the landing behind the strips", Vector2i(72, -99)],
			["the old table in the shed", Vector2i(31, -35)], ["the workbench", Vector2i(37, -41)]]:  # the stall is walked into in the way "barn": the corner there is finer than these steps
		check("one gets to %s" % place[0], reached.has(place[1] as Vector2i))
	check("and not out", not reached.has(Vector2i(0, 30)) and not reached.has(Vector2i(90, -40)))


func _what_is_seen() -> TriangleMesh:
	var faces := PackedVector3Array()
	for group: String in ["Outside/Yard", "Outside/Fence", "Outside/Ladders", "Outside/Tractor", "Outside/Car", "Room", "HalfWay", "SawHouse", "Hall", "Shed", "Office", "Entrance"]:
		var top: Node = play().room.get_node(group)
		for node: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh != null and mesh.mesh != null:
				faces.append_array(mesh.global_transform * mesh.mesh.get_faces())
	var out := TriangleMesh.new()
	out.create_from_faces(faces)
	return out


## From the body toward where it was stopped, at the height of the shins, the knees, the hips and the chest, and a little to the sides.
func _is_seen_at(seen: TriangleMesh, body: Vector3, there: Vector3) -> bool:
	var way := Vector3(there.x - body.x, 0, there.z - body.z).normalized()
	for up: float in [0.08, 0.12, 0.15, 0.18, 0.21, 0.3, 0.5, 0.7, 0.9, 1.1, 1.3, 1.55]:
		for turn: float in [0.0, -0.35, 0.35, -0.7, 0.7]:
			var ray: Vector3 = way.rotated(Vector3.UP, turn)
			var hit: Dictionary = seen.intersect_ray(Vector3(body.x, body.y + up, body.z), ray)
			if not hit.is_empty() and _flat((hit["position"] as Vector3) - body) < 0.75:
				return true
	return false


func _rate() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	play().room.call("set_door", true, true)
	for preset: String in ["High", "Low"]:
		GameSettings.choose_preset(preset)
		game.call("_on_graphics_changed", preset)
		await wait(1.0)
		await _measure(preset)
	await _other_light()


## What the pipes, sockets and leads in the hall cost: measured with them, without them, and with them again.
func _hall_rate() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	GameSettings.choose_preset("High")
	game.call("_on_graphics_changed", "High")
	await wait(1.0)
	var all: Node3D = play().room.find_child("HallElectric", true, false) as Node3D
	print("RATE window %s" % root.size)
	for view: Array in [["saw", Vector3(22.4, 0, -48.3), Vector3(19.0, 0.6, -50.2)], ["along", Vector3(35.95, 0, -50.4), Vector3(12.0, 1.4, -51.0)], ["back", Vector3(10.6, 0, -52.6), Vector3(36.0, 1.4, -49.0)],
			["switch", Vector3(21.9, 0, -48.6), Vector3(21.6, 1.1, -47.0)], ["calendar", Vector3(20.7, 0, -48.5), Vector3(20.74, 1.75, -47.0)]]:
		await look(view[1], view[2])
		await wait(0.8)
		var said := PackedStringArray()
		for i: int in 6:
			all.visible = i % 2 == 0
			await wait(0.3)
			var first: int = Engine.get_frames_drawn()
			var began: int = Time.get_ticks_usec()
			await wait(1.5)
			said.append("%s %.1f" % ["with" if all.visible else "without", float(Engine.get_frames_drawn() - first) / (float(Time.get_ticks_usec() - began) / 1e6)])
		all.visible = true
		print("RATE High %s  %s" % [view[0], ", ".join(said)])
		await snap("hall_" + str(view[0]))


func _measure(preset: String) -> void:
	for view: Array in [["start", Vector3(5.6, 0, 4.8), Vector3(9, 0.7, -12)], ["door", Vector3(-0.8, 0, 2.6), Vector3(-0.8, 1, -2)], ["office", Vector3(3.0, 0, -0.95), Vector3(0, 1.0, -1.2)],
			["over_the_yard", Vector3(6.6, 0, -4.2), Vector3(20, 1, -40)], ["shed", AT_POST, Vector3(20, 1.0, -46)], ["back", Vector3(31, 0, -34), Vector3(0, 1, 0)], ["saw", Vector3(35.85, 0, -47.8), Vector3(20, 1, -20)]]:
		await look(view[1], view[2])
		await wait(0.8)
		var first: int = Engine.get_frames_drawn()
		var began: int = Time.get_ticks_usec()
		await wait(1.5)
		var took: float = float(Time.get_ticks_usec() - began) / 1e6
		print("RATE %s %s %.0f" % [preset, view[0], float(Engine.get_frames_drawn() - first) / took])
	for id: String in ["hut", "shed", "sawhouse"]:
		var ladder: Dictionary = MillGlassPlay.LADDERS[id]
		await look(FOOT[id], ladder["foot"])
		glass().call("_climb", id)
		player.set("_climbed", float(ladder["highest"]))
		for turned: float in [0.0, 1.2, -1.2]:
			player.set("_yaw", atan2((ladder["out"] as Vector3).x, (ladder["out"] as Vector3).z) + turned)
			player.set("_pitch", -0.15)
			await wait(0.8)
			var first: int = Engine.get_frames_drawn()
			var began: int = Time.get_ticks_usec()
			await wait(1.5)
			print("RATE %s ladder_%s_%.1f %.0f" % [preset, id, turned, float(Engine.get_frames_drawn() - first) / (float(Time.get_ticks_usec() - began) / 1e6)])
		player.stop_climbing()
		await wait(0.3)


func _other_light() -> void:
	for light: Array in [["dark", 10, 0.0], ["wet", 150, 1.0]]:
		play().room.call("set_day", light[1])
		play().room.call("set_weather", light[2], light[2] == 0.0)
		await wait(0.6)
		await look(Vector3(5.6, 0, 4.8), Vector3(9, 0.7, -12))
		await snap(str(light[0]) + "_start")
		await look(Vector3(12.6, 0, -14.5), Vector3(20, 1, -46))
		await snap(str(light[0]) + "_shed")
		await look(Vector3(33.6, 0, -43.4), Vector3(35.9, 1.0, -47.0))
		await snap(str(light[0]) + "_saw")


const SHED_STEP := Vector3(17.8, 0, -13.0)
const AT_TABLE := Vector3(15.25, 0, -17.55)


func _barn_half() -> void:
	await over_to("yard")
	await _barn()
	await over_to("office")
	await _half()


func _barn() -> void:
	var room: Node3D = play().room
	var looked_before: Array = (mill()["looked"] as Array).duplicate()
	var card: String = card_text()
	print("== the door")
	check("on foot to the shed", await walk([WAY[5], Vector3(17.7, 0, -12.6)] as Array[Vector3]))
	check("ajar", not bool(room.call("is_shed_door_open")))
	await walk([Vector3(17.7, 0, -15.0)] as Array[Vector3])
	check("whoever walks into it pushes it aside", bool(room.call("is_shed_door_open")), str(player.global_position))
	await walk([Vector3(17.7, 0, -12.7)] as Array[Vector3])
	room.call("set_shed_door", false, true)
	_turn_to(Vector3(17.9, 0.7, -13.93))
	await wait(0.2)
	await snap("door_ajar")
	check("prompt: " + prompt(), prompt() == "Push the door aside", prompt())
	await click_world()
	await wait(0.9)
	await snap("door_rolling")
	await wait(1.6)
	check("it is open", bool(room.call("is_shed_door_open")))
	await snap("door_open")
	check("one walks in", await walk([Vector3(17.6, 0, -15.6)] as Array[Vector3]), str(player.global_position))
	check("on the floor in there", absf(player.global_position.y + 0.5) < 0.03, str(player.global_position.y))
	check("for the job it is the yard", mill_play().spot == "yard", mill_play().spot)
	print("== pull it to, from inside, and open it again")
	var in_the_way: bool = bool(room.call("is_in_the_shed_doors_way", player.global_position))
	check("not in its way", not in_the_way)
	await look(Vector3(18.0, -0.5, -15.2), Vector3(19.0, 0.6, -13.93))
	check("prompt: " + prompt(), prompt() == "Pull the door shut", prompt())
	await click_world()
	await wait(2.4)
	check("it is to", not bool(room.call("is_shed_door_open")))
	await look(Vector3(18.0, -0.5, -15.2), Vector3(18.0, 0.6, -13.93))
	await snap("from_inside_shut")
	check("prompt: " + prompt(), prompt() == "Push the door aside", prompt())
	await click_world()
	await wait(2.4)
	check("open again", bool(room.call("is_shed_door_open")))
	player.global_position = Vector3(17.8, -0.5, -14.0)
	await wait(0.2)
	_turn_to(Vector3(18.9, 0.6, -13.93))
	await wait(0.2)
	await click_world()
	await wait(0.4)
	check("it does not roll over him", bool(room.call("is_shed_door_open")) and line_text().contains("in the way"), line_text())
	print("== what the computer left")
	check("over to the table", await walk([Vector3(17.6, 0, -16.2), Vector3(15.6, 0, -17.3), AT_TABLE] as Array[Vector3]), str(player.global_position))
	await click_on("shed_lamp", "shed", AT_TABLE, "Turn the lamp o")
	await click_on("look", "old_lists", Vector3(15.0, -0.5, -19.7), "Read the lists")
	check("he is told what they are: " + line_text(), line_text().contains("16 May"), line_text())
	await snap("lists")
	await click_on("old_cable", "old_cable", AT_TABLE, "Read what is printed")
	check("it says " + line_text(), line_text().contains("it says 80 m."), line_text())
	await snap("old_cable")
	check("nothing outside is clicked through the wall", not await _picked_from(AT_TABLE, ["mark", "strap", "cut", "port", "put", "take"]))
	print("== the cat")
	await click_on("look", "cat_bowl", Vector3(16.9, -0.5, -15.6), "Look at the bowl")
	check("her name", line_text().contains("Flisan"), line_text())
	var cat: BarnCat = room.get_node("Cat") as BarnCat
	var out: Vector3 = Vector3(1.3, 0, 0) if cat.position.x < 16.0 else Vector3(-0.6, 0, 1.1)
	await look(Vector3(cat.position.x + out.x, -0.5, cat.position.z + out.z), cat.over("PetBack"))
	check("prompt: " + prompt(), prompt() == "Pet Flisan", prompt())
	check("what was read is gone", not (game.get("_hud").get("_line") as Control).visible, line_text())
	await wait(1.0)
	await snap("cat_looks")
	var times: int = 0
	while cat.lets() and times < 12:
		await click_world()
		times += 1
		await wait(0.55)
		if times <= 2:
			await snap("cat_stroke_%da" % times)
		await wait(0.55)
		if times <= 2:
			await snap("cat_stroke_%db" % times)
		await until(func() -> bool: return not cat.is_stroking(), 6.0)
		await wait(0.2)
	check("after %d she has had enough" % times, times >= 5 and times <= 8 and not cat.lets())
	await wait(1.0)
	_turn_to(cat.over("PetBack"))
	await wait(0.3)
	check("prompt: " + prompt(), prompt() == "She has had enough for now", prompt())
	await snap("cat_enough")
	await wait(1.0)
	check("he is up again", not player.is_crouching())
	print("== the stall")
	check("into it", await walk([Vector3(22.4, 0, -18.4), Vector3(25.1, 0, -18.6), Vector3(25.1, 0, -19.7), Vector3(24.3, 0, -20.4)] as Array[Vector3]), str(player.global_position))
	check("and back", await walk([Vector3(25.1, 0, -19.7), Vector3(25.1, 0, -18.6), Vector3(22.4, 0, -18.4), Vector3(18.0, 0, -16.6)] as Array[Vector3]), str(player.global_position))
	print("== out")
	check("the job knows nothing of it", card_text() == card, card_text())
	for what: String in mill()["looked"]:
		check("noted: " + what, looked_before.has(what) or what in ["old_cable", "old_lists", "cat_bowl"], what)
	player.global_position = Vector3(18.3, -0.5, -16.0)
	check("out through the door", await walk([Vector3(17.75, 0, -15.0), Vector3(17.75, 0, -12.6), WAY[5]] as Array[Vector3]), str(player.global_position))
	check("nobody was moved, and it never went dark", places().at == "mill")


func _picked_from(from: Vector3, kinds: Array) -> bool:
	for spot: Node in get_nodes_in_group("interactable"):
		var it := spot as Interactable
		if kinds.has(it.kind) and it.is_visible_in_tree() and it.enabled and it.global_position.distance_to(Vector3(14, 1, -18)) < 2.5:
			await look(from, it.global_position)
			var seen: Interactable = game.call("_look_target") as Interactable
			if seen != null and kinds.has(seen.kind):
				print("        through the wall: %s %s" % [seen.kind, seen.target])
				return true
	return false


func _barn_pictures() -> void:
	var room: Node3D = play().room
	var cat: BarnCat = room.get_node("Cat") as BarnCat
	for view: Array in [["yard", Vector3(9.5, 0, -6.5), Vector3(18, 0.8, -14)]]:
		await look(view[1], view[2])
		await wait(0.5)
		await snap(str(view[0]))
	room.call("set_shed_door", true, true)
	for turn: String in ["dry", "lamp", "wet"]:
		if turn == "lamp":
			room.call("set_shed_lamp", true, true)
		if turn == "wet":
			room.call("set_weather", 1.0, false)
			cat.lie("table", game.get("_sounds") as SoundBank)
		for view: Array in [["threshold", Vector3(17.8, -0.5, -12.6), Vector3(18.0, 0.3, -18.0)], ["in_west", Vector3(18.0, -0.5, -15.2), Vector3(14.4, 0.4, -18.6)], ["in_back", Vector3(17.3, -0.5, -16.0), Vector3(19.4, 0.5, -21.8)],
				["in_east", Vector3(17.2, -0.5, -17.0), Vector3(24.5, 0.3, -18.4)], ["from_stall", Vector3(24.6, -0.5, -18.2), Vector3(16.0, 0.4, -16.5)],
				["table", Vector3(15.65, -0.5, -18.2), Vector3(14.2, 0.55, -18.5)], ["wall", Vector3(15.2, -0.5, -17.75), Vector3(14.05, 0.85, -17.8)], ["lists", Vector3(14.95, -0.5, -19.65), Vector3(14.06, 0.72, -19.02)], ["cable", Vector3(14.98, -0.5, -17.5), Vector3(14.06, 0.68, -17.98)],
				["moped", Vector3(20.6, -0.5, -16.4), Vector3(21.5, 0.0, -14.9)], ["bench", Vector3(18.7, -0.5, -20.2), Vector3(18.7, 0.7, -21.9)], ["stall", Vector3(22.4, -0.5, -17.9), Vector3(24.0, 0.3, -20.0)], ["bowl", Vector3(16.9, -0.5, -15.5), Vector3(16.12, -0.45, -15.98)],
				["corner", Vector3(24.0, -0.5, -17.0), Vector3(25.8, 0.2, -15.8)], ["roof", Vector3(16.8, -0.5, -18.0), Vector3(22.5, 2.6, -18.4)], ["cat", Vector3(cat.position.x + (1.2 if turn == "wet" else -0.5), -0.5, cat.position.z + (0.2 if turn == "wet" else 1.0)), cat.position + Vector3(0, 0.1, 0)]]:
			if turn == "lamp" and not str(view[0]) in ["in_west", "table", "wall", "lists", "cable"]:
				continue
			if turn == "wet" and not str(view[0]) in ["threshold", "in_west", "in_back", "table", "cat"]:
				continue
			await look(view[1], view[2])
			await wait(0.9 if view[0] != "cat" else 2.0)
			await snap("%s_%s" % [turn, view[0]])
	# Close to: her side, her face, and what is written over the table.
	room.call("set_weather", 0.0, false)
	cat.lie("sack", game.get("_sounds") as SoundBank)
	var wide: float = player.camera().fov
	for view: Array in [["face", Vector3(cat.position.x - 1.3, -0.5, cat.position.z + 0.9), cat.position + Vector3(0, 0.12, 0), 16.0], ["side", Vector3(cat.position.x + 0.9, -0.5, cat.position.z + 1.3), cat.position + Vector3(0, 0.12, 0), 16.0],
			["written", Vector3(14.98, -0.5, -17.7), Vector3(14.06, 0.66, -18.0), 24.0], ["listed", Vector3(14.95, -0.5, -19.3), Vector3(14.06, 0.76, -19.02), 24.0]]:
		await look(view[1], view[2])
		player.camera().fov = float(view[3])
		await wait(2.0)
		await snap("close_" + str(view[0]))
	player.camera().fov = wide
	# From where one bends down to her: sun, rain and dark, on High and on Low.
	player.toggle_crouch()
	for preset: String in ["High", "Low"]:
		GameSettings.choose_preset(preset)
		game.call("_on_graphics_changed", preset)
		for evening: Array in [["dry", int(state()["firm"]["day"]), 0.0, "sack"], ["saddle", int(state()["firm"]["day"]), 0.0, "saddle"], ["storm", int(state()["firm"]["day"]), 1.0, "table"], ["dark", 5, 0.0, "table"]]:
			room.call("set_weather", evening[2], false)
			room.call("set_day", evening[1])
			room.call("set_shed_lamp", evening[3] == "table", true)
			cat.lie(evening[3], game.get("_sounds") as SoundBank)
			var side: Vector3 = {"sack": Vector3(-0.55, 0, 0.75), "saddle": Vector3(0.1, 0, -0.9), "table": Vector3(0.95, 0, 0.15)}[evening[3]]
			await look(Vector3(cat.position.x + side.x, -0.5, cat.position.z + side.z), cat.over("PetBack"))
			await wait(2.0)
			await snap("bend_%s_%s" % [preset, evening[0]])
	player.toggle_crouch()
	room.call("set_day", int(state()["firm"]["day"]))
	GameSettings.choose_preset("High")
	game.call("_on_graphics_changed", "High")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for view: Array in [["threshold", Vector3(17.8, -0.5, -12.6), Vector3(18.0, 0.3, -18.0)], ["west", Vector3(18.0, -0.5, -15.2), Vector3(14.4, 0.4, -18.6)], ["east", Vector3(17.2, -0.5, -17.0), Vector3(24.5, 0.3, -18.4)], ["out", Vector3(18.0, -0.5, -18.5), Vector3(17.8, 0.6, -10)], ["yard_for_comparison", Vector3(5.6, 0, 4.8), Vector3(9, 0.7, -12)]]:
		await look(view[1], view[2])
		await wait(0.8)
		var first: int = Engine.get_frames_drawn()
		var began: int = Time.get_ticks_usec()
		await wait(1.5)
		print("SHED_MS %s %.2f" % [view[0], float(Time.get_ticks_usec() - began) / 1000.0 / float(Engine.get_frames_drawn() - first)])


## He pets her wherever she lies, from where one comes to her, and the head goes down to her and up again.
func _barn_petting() -> void:
	var room: Node3D = play().room
	var cat: BarnCat = room.get_node("Cat") as BarnCat
	room.call("set_shed_door", true, true)
	for place: Array in [["sack", Vector3(-0.75, 0, 0.95)], ["saddle", Vector3(0.1, 0, -1.15)], ["table", Vector3(1.15, 0, 0.15)]]:
		cat.lie(place[0], game.get("_sounds") as SoundBank)
		room.call("set_shed_lamp", place[0] == "table", true)
		var side: Vector3 = place[1]
		await look(Vector3(cat.position.x + side.x, -0.5, cat.position.z + side.z), cat.over("PetBack"))
		await wait(1.0)
		await snap("pet_%s_0_before" % place[0])
		var eyes: Vector3 = player.camera().global_position
		play().call("_stroke_the_cat")
		for k: int in 4:
			await wait(0.55)
			await snap("pet_%s_%d" % [place[0], k + 1])
			print("PET %s %d: eyes %.2f m from her, bent %.2f m, %.2f m above the floor" % [place[0], k + 1, player.camera().global_position.distance_to(cat.over("PetBack")), player.bent(), player.camera().global_position.y - player.global_position.y])
		var near: float = player.camera().global_position.distance_to(cat.over("PetBack"))
		check("%s: close to her: %.2f m" % [place[0], near], near < 0.95 and near > 0.4)
		check("%s: and lower" % place[0], player.camera().global_position.y < eyes.y - 0.15)
		await wait(8.0)
		check("%s: he straightens up by himself: %.2f m" % [place[0], player.bent()], player.bent() < 0.05)
		if player.crouch_amount() > 0.5:
			player.toggle_crouch()
		await wait(0.8)
	# The old blades on the wall behind the bench, from as near as one gets.
	var wide: float = player.camera().fov
	for view: Array in [["all", Vector3(18.45, -0.5, -20.55), Vector3(18.45, 1.22, -21.9), wide], ["7", Vector3(18.05, -0.5, -20.6), Vector3(18.02, 1.26, -21.9), 30.0], ["12", Vector3(18.6, -0.5, -20.6), Vector3(18.61, 1.09, -21.9), 26.0], ["4", Vector3(18.9, -0.5, -20.6), Vector3(18.93, 1.42, -21.9), 22.0]]:
		await look(view[1], view[2])
		player.camera().fov = float(view[3])
		await wait(1.2)
		await snap("blade_" + str(view[0]))
	player.camera().fov = wide


## What stands and hangs in the shed, from the door, from where one walks past it, and from as near as one gets.
func _barn_tools() -> void:
	var room: Node3D = play().room
	room.call("set_shed_door", true, true)
	(room.get_node("Cat") as BarnCat).lie("sack", game.get("_sounds") as SoundBank)
	var wide: float = player.camera().fov
	for view: Array in [["door", Vector3(17.8, -0.5, -13.4), Vector3(18.0, 0.2, -18.0), wide], ["back", Vector3(17.0, -0.5, -17.0), Vector3(17.6, 0.4, -21.8), wide], ["corner", Vector3(15.7, -0.5, -20.0), Vector3(14.75, 0.15, -21.7), wide],
			["blade", Vector3(15.1, -0.5, -20.4), Vector3(14.95, -0.32, -21.55), 42.0], ["grip", Vector3(15.1, -0.5, -20.9), Vector3(14.93, 0.72, -21.9), 34.0], ["sticks", Vector3(15.0, -0.5, -20.5), Vector3(14.25, 0.9, -21.75), 50.0],
			["block", Vector3(16.9, -0.5, -20.1), Vector3(16.95, -0.05, -21.5), 50.0], ["saw", Vector3(17.05, -0.5, -20.75), Vector3(16.95, 0.02, -21.5), 36.0], ["axe", Vector3(17.5, -0.5, -20.6), Vector3(17.55, 1.36, -21.9), 34.0],
			["tin", Vector3(15.0, -0.5, -18.75), Vector3(14.14, 1.11, -19.16), 14.0], ["tin_aslant", Vector3(14.55, -0.5, -20.2), Vector3(14.14, 1.11, -19.18), 14.0], ["bowl", Vector3(16.9, -0.5, -15.5), Vector3(16.12, -0.47, -15.98), 12.0],
			["stall", Vector3(25.05, -0.5, -18.7), Vector3(24.7, -0.2, -21.3), wide], ["hay", Vector3(25.05, -0.5, -19.75), Vector3(24.5, -0.3, -21.2), 60.0], ["hay_down", Vector3(25.0, -0.5, -20.4), Vector3(24.6, -0.42, -21.0), 50.0], ["manger", Vector3(25.05, -0.5, -20.3), Vector3(25.66, 0.4, -21.0), 60.0],
			["loft", Vector3(18.2, -0.5, -17.6), Vector3(23.6, 2.6, -19.2), 50.0], ["under", Vector3(22.6, -0.5, -18.0), Vector3(23.6, 2.36, -19.0), 60.0], ["east", Vector3(20.0, -0.5, -17.4), Vector3(25.0, 0.2, -18.5), wide], ["west", Vector3(18.4, -0.5, -17.0), Vector3(14.4, 0.4, -18.6), wide]]:
		await look(view[1], view[2])
		player.camera().fov = float(view[3])
		await wait(1.2)
		await snap(str(view[0]))
	player.camera().fov = wide


## The yellow tags of the yard, from all over it: one that points at something hidden keeps the plain name of the place.
func _marks() -> void:
	var tags: GuideMarks = game.get("_marks") as GuideMarks
	var camera: Camera3D = player.camera()
	var goals: Dictionary = {"the saw house": {"kind": "device", "device": MillWork.SAW_PC}, "the office": {"kind": "person"}, "your car": {"kind": "map"}}
	var shed := AABB(Vector3(14.1, -0.5, -21.9), Vector3(11.8, 4.0, 7.8))
	var looked: int = 0
	var hidden: int = 0
	var wrong: PackedStringArray = []
	for x: int in range(-10, 34, 4):
		for z: int in range(-44, 14, 5):
			var from := Vector3(x, -0.5, z)
			if from.x > -2.5 and from.x < 5.8 and from.z > -3.8 and from.z < 1.0 or shed.grow(0.6).has_point(from + Vector3.UP):
				continue
			for what: String in goals:
				player.global_position = from
				await process_frame
				var marks: Array[Dictionary] = play().call("marks_for", goals[what])
				if marks.is_empty() or not (marks[0] as Dictionary).has("past"):
					continue
				var tip: Vector3 = marks[0]["at"]
				camera.look_at(tip)
				await process_frame
				tags.visible = true
				tags.show_marks(marks)
				camera.look_at(tip)
				tags.call("_place")
				looked += 1
				var shown: Node3D = (tags.get("_marks") as Array)[0].call("get_node", str(((tags.get("_marks") as Array)[0] as Node3D).get_meta("shown")))
				var says: String = (shown.find_children("*", "Label3D", true, false) as Array)[0].text
				if shed.intersects_segment(camera.global_position, tip) != null:
					hidden += 1
					if says != what:
						wrong.append("%s from %s says %s" % [what, from, says])
	check("the tags were looked at from all over the yard: %d, and %d of them were behind the shed" % [looked, hidden], looked > 150 and hidden > 20)
	check("each of those says just where it is to: %s" % str(wrong.slice(0, 5)), wrong.is_empty())
	# The ladders and the drum of the fibre, from both houses and from right in front of each.
	var spots: Dictionary = glass().get("_spots")
	for id: String in ["hut", "shed", "sawhouse"]:
		var ladder: Interactable = spots["ladder/" + id]
		var out: Vector3 = MillGlassPlay.LADDERS[id]["out"]
		for from: Array in [["in front of it", ladder.global_position + out * 2.0], ["the office's steps", Vector3(-0.8, 0, 3.2)], ["the saw house's steps", Vector3(35.8, 0, -44.2)]]:
			player.global_position = Vector3((from[1] as Vector3).x, -0.5, (from[1] as Vector3).z)
			await wait(0.3)
			var marks: Array[Dictionary] = play().call("_say_where", glass().call("_tag", "mark_ladder", ladder))
			camera.look_at(marks[0]["at"])
			tags.show_marks([])
			tags.show_marks(marks)
			camera.look_at(marks[0]["at"])
			tags.call("_place")
			var holder: Node3D = (tags.get("_marks") as Array)[0]
			var says: String = (holder.get_node(str(holder.get_meta("shown"))).find_children("*", "Label3D", true, false) as Array)[0].text
			print("MARK ladder %s from %s: %s" % [id, from[0], says])
			check("the ladder at %s from %s: %s" % [id, from[0], says], says == "climb here" if from[0] == "in front of it" else says == "climb here" or says == "the ladder")
	# As the player sees it: from the car, from the corners, and from inside.
	for view: Array in [["car", Vector3(-1.5, -0.5, 6.0), 0], ["office_corner", Vector3(6.0, -0.5, 2.5), 0], ["before_the_shed", Vector3(17.5, -0.5, -10.0), 0], ["at_the_door", Vector3(17.8, -0.5, -13.0), 0], ["past_it", Vector3(11.5, -0.5, -24.0), 0], ["by_the_pole", Vector3(28.0, -0.5, -29.0), 0],
			["home_from_saw", Vector3(35.6, -0.5, -44.0), 2], ["home_by_the_fence", Vector3(31.0, -0.5, -35.0), 2], ["office_from_saw", Vector3(33.0, -0.5, -40.0), 1], ["in_the_shed", Vector3(18.0, -0.5, -17.0), 0]]:
		var goal: Dictionary = goals[["the saw house", "the office", "your car"][int(view[2])]]
		if view[0] == "in_the_shed":
			play().room.call("set_shed_door", true, true)
		player.global_position = view[1]
		await wait(0.4)
		var marks: Array[Dictionary] = play().call("marks_for", goal)
		var tip: Vector3 = (marks[0]["at"] as Vector3) + (Vector3(-5.0, 0.0, 3.0) if view[0] in ["car", "office_corner"] else Vector3.ZERO)
		await look(view[1], tip)
		tags.show_marks(marks)
		await wait(0.5)
		tags.show_marks(marks)
		await process_frame
		await snap("marks_" + str(view[0]))
		var holder: Node3D = (tags.get("_marks") as Array)[0]
		var shown: Node3D = holder.get_node(str(holder.get_meta("shown")))
		print("MARK %s: %s at %s" % [view[0], (shown.find_children("*", "Label3D", true, false) as Array)[0].text, tags.on_screen(camera)])


func _walks(seconds: float) -> void:
	key(KEY_W, true)
	await wait(seconds)
	key(KEY_W, false)
	await wait(0.3)


## Straight into the shed's door on foot, nothing clicked: it gives. And past it, along the wall, it is left alone.
func _lean() -> void:
	var room: Node3D = play().room
	for from: Array in [["the middle of it", Vector3(18.2, -0.5, -11.8), Vector3(18.2, 1.0, -18.0)], ["its edge by the gap", Vector3(17.0, -0.5, -11.8), Vector3(17.0, 1.0, -18.0)], ["its far end", Vector3(19.4, -0.5, -11.8), Vector3(19.3, 1.0, -18.0)], ["slantwise", Vector3(15.6, -0.5, -12.0), Vector3(19.6, 1.0, -16.0)], ["the inside", Vector3(18.0, -0.5, -16.5), Vector3(18.0, 1.0, -10.0)]]:
		room.call("set_shed_door", false, true)
		await look(from[1], from[2])
		await wait(0.3)
		await _walks(5.0)
		check("walked into %s: it is open" % from[0], bool(room.call("is_shed_door_open")), str(player.global_position))
		var through: bool = player.global_position.z < -14.3 if from[0] != "the inside" else player.global_position.z > -13.6
		check("and one is through: %s" % from[0], through or from[0] in ["slantwise", "its far end"], str(player.global_position))
	room.call("set_shed_door", false, true)
	await look(Vector3(21.5, -0.5, -13.1), Vector3(10.0, 1.0, -13.1))
	await _walks(3.5)
	check("along the wall it is left alone", not bool(room.call("is_shed_door_open")), str(player.global_position))
	await look(Vector3(18.6, -0.5, -13.1), Vector3(19.6, 2.6, -14.4))
	await wait(0.4)
	check("close to it one is told: " + prompt(), prompt() == "Push the door aside", prompt())
	await snap("lean_prompt")
	await look(Vector3(18.6, -0.5, -13.1), Vector3(18.0, 1.0, -4.0))
	await wait(0.4)
	check("with the back to it one is not", prompt() != "Push the door aside", prompt())
	for view: Array in [["path_shed", Vector3(12.2, -0.5, -18.0), Vector3(26.0, 0.2, -36.0)], ["path_past", Vector3(17.0, -0.5, -27.5), Vector3(35.8, 0.4, -46.0)], ["path_planks", Vector3(27.5, -0.5, -32.0), Vector3(35.8, 0.6, -46.8)], ["path_office", Vector3(2.0, -0.5, 4.5), Vector3(12.0, 0.0, -14.0)]]:
		await look(view[1], view[2])
		await wait(0.5)
		await snap(str(view[0]))


## What each thing in the shed costs: everything on, one thing off, everything on again, in the same run.
func _barn_cost() -> void:
	var room: Node3D = play().room
	room.call("set_shed_door", true, true)
	room.call("set_shed_lamp", true, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var viewport: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var lights: Node = room.find_child("ShedSky", true, false).get_parent()
	var things: Array = []
	for light: Node in lights.get_children():
		if light is Light3D and str(light.name).begins_with("Shed"):
			things.append([str(light.name), light, "visible", false])
			if (light as Light3D).shadow_enabled:
				things.append([str(light.name) + " shadow", light, "shadow_enabled", false])
		elif light is ReflectionProbe or light is GPUParticles3D or light is FogVolume:
			things.append([str(light.name), light, "visible", false])
	for sun: Node in room.find_children("*", "DirectionalLight3D", true, false):
		things.append([str(sun.name) + " shadow", sun, "shadow_enabled", false])
	for part: Node in room.find_children("Shed*", "Node3D", true, false):
		if not part is Light3D and not part is ReflectionProbe:
			things.append([str(part.name), part, "visible", false])
	things.append(["Cat", room.get_node("Cat"), "visible", false])
	var environment: Environment = root.world_3d.environment if root.world_3d.environment != null else (room.find_children("*", "WorldEnvironment", true, false) + game.find_children("*", "WorldEnvironment", true, false))[0].environment
	for effect: String in ["ssao_enabled", "ssil_enabled", "sdfgi_enabled", "volumetric_fog_enabled", "glow_enabled", "ssr_enabled"]:
		if bool(environment.get(effect)):
			things.append([effect, environment, effect, false])
	for view: Array in [["west", Vector3(18.0, -0.5, -15.2), Vector3(14.4, 0.4, -18.6)], ["east", Vector3(17.2, -0.5, -17.0), Vector3(24.5, 0.3, -18.4)]]:
		await look(view[1], view[2])
		await wait(1.5)
		for thing: Array in things:
			var before: Vector3 = await _cost(viewport)
			var was: Variant = (thing[1] as Object).get(thing[2])
			(thing[1] as Object).set(thing[2], thing[3])
			await wait(0.25)
			var off: Vector3 = await _cost(viewport)
			(thing[1] as Object).set(thing[2], was)
			await wait(0.25)
			var again: Vector3 = await _cost(viewport)
			var on: Vector3 = (before + again) * 0.5
			print("COST %s | %s | on %.2f ms, card %.2f, processor %.2f | saves %.2f ms, card %.2f, processor %.2f | the two with it on differ by %.2f" % [view[0], thing[0], on.x, on.y, on.z, on.x - off.x, on.y - off.y, on.z - off.z, absf(before.y - again.y)])


## The middle one of many frames: the whole frame, the graphics card and the processor's part of the drawing, in milliseconds.
func _cost(viewport: RID) -> Vector3:
	var all: Array = [[], [], []]
	var last: int = Time.get_ticks_usec()
	for k: int in 60:
		await process_frame
		var now: int = Time.get_ticks_usec()
		all[0].append((now - last) / 1000.0)
		last = now
		all[1].append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		all[2].append(RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu())
	for part: Array in all:
		part.sort()
	return Vector3(all[0][30], all[1][30], all[2][30])


func _pictures() -> void:
	play().room.call("set_door", true, true)
	for view: Array in [["from_the_hut", BY_THE_DOOR, Vector3(-0.8, 0.9, 6.0)], ["on_the_steps", Vector3(-0.8, 0, 1.0), Vector3(9, 0.8, -8)], ["middle_to_saw", Vector3(11.0, 0, -15.0), Vector3(33, 1.0, -46)],
			["middle_to_hut", Vector3(9.0, 0, -21.0), Vector3(2, 1.0, 0)], ["saw_house", Vector3(31.0, 0, -36.0), Vector3(35.8, 1.0, -47.0)], ["from_the_saw_house", Vector3(35.8, 0, -48.2), Vector3(35.0, 0.9, -40.0)],
			["tractor", Vector3(14.6, 0, -23.6), Vector3(11.2, 0.6, -27.4)], ["between_stacks", Vector3(-0.4, 0, -20.0), Vector3(-4.0, 0.4, -26.0)]]:
		await look(view[1], view[2])
		await wait(0.6)
		await snap(str(view[0]))
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/sawmill_yard.json")) as Dictionary
	var fence := PackedVector2Array()
	for point: Array in (plan["fence_west"] as Array) + (plan["fence"] as Array):
		fence.append(Vector2(float(point[0]), float(point[1])))
	var gone: float = 0.0
	for i: int in fence.size() - 1:
		gone += fence[i].distance_to(fence[i + 1])
		if gone < 12.0:
			continue
		gone = 0.0
		var along: Vector2 = (fence[i + 1] - fence[i]).normalized()
		var out := Vector2(along.y, -along.x)
		var middle: Vector2 = (fence[i] + fence[i + 1]) * 0.5
		if Geometry2D.is_point_in_polygon(middle + out * 0.5, fence):
			out = -out
		var at: Vector2 = middle - out * 0.6
		var far: Vector2 = middle + out * 12.0
		await look(Vector3(at.x, 0, at.y), Vector3(far.x, 1.6, far.y))
		await wait(0.4)
		await snap("fence_%d_%d" % [int(at.x), int(at.y)])


func _the_saw() -> LastLog:
	var there: LastLog = mill_play().get("_last_log") as LastLog if is_instance_valid(mill_play().get("_last_log")) else null
	return there if there != null and not there.is_queued_for_deletion() else null


func _saw_evening() -> void:
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recorder)
	recorder.set_recording_active(true)
	var began: int = Time.get_ticks_msec()
	var mark: Callable = func(what: String) -> void: print("SAW %.2f %s" % [float(Time.get_ticks_msec() - began) / 1000.0, what])
	var lamp: Light3D = play().room.get_node("Lights/OfficeLight") as Light3D
	var full: float = lamp.light_energy
	var watched: Dictionary = {"together": 0, "least": full, "frames": [], "quiet": [], "was": "", "said": ""}
	var last: Array[int] = [Time.get_ticks_usec()]
	var picture: Callable = func(called: String) -> void:
		await snap(called)
		last[0] = 0      # what a picture for the test takes is not the game's
	var watch: Callable = func() -> void:
		if places().at != "mill":
			return
		var saw: LastLog = _the_saw()
		var now: int = Time.get_ticks_usec()
		if last[0] > 0:
			(watched["frames"] if saw != null else watched["quiet"]).append(float(now - last[0]) / 1000.0)
			if saw != null and now - last[0] > 40000:
				mark.call("a picture took %d ms" % ((now - last[0]) / 1000))
		last[0] = now
		if saw != null and saw.sound != "" and (talk().is_open or str(mill_play().get("_speaking")) != "" or (game.get("_hud") as Hud).is_writing()):
			watched["together"] += 1
		watched["least"] = minf(watched["least"], lamp.light_energy)
		if (game.get("_hud") as Hud).is_writing() and watched["said"] != (game.get("_hud") as Hud).spoken_text():
			watched["said"] = (game.get("_hud") as Hud).spoken_text()
			mark.call("said: " + str(watched["said"]))
		var sound: String = saw.sound if saw != null else ""
		if sound != watched["was"]:
			watched["was"] = sound
			mark.call("sound " + sound)
	process_frame.connect(watch)
	await over_to("office")
	await look(Vector3(3.00, 0, -0.95), Vector3(0, 1.0, -1.2))
	mark.call("quiet_in")
	await wait(2.0)
	await meet("rolf", Vector3(3.00, 0, -0.95))
	await say("finished")
	await say("too_long")
	await _what_was_done()
	await hear_out()
	if talk().is_open:
		await end_talk()
	mark.call("the talk is over")
	check("the saw is started, and Jocke waits", await until(func() -> bool: return _the_saw() != null, 3.0))
	await wait(0.4)
	check("and the lamps in the hut sink", float(watched["least"]) < full * 0.9, "%.3f of %.3f" % [watched["least"], full])
	await picture.call("saw_lamps_low")
	mark.call("he is talked to")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	check("it is quiet while he talks", _the_saw() == null)
	await picture.call("saw_he_talks")
	await wait(1.5)
	check("and the lamps are back", lamp.light_energy > full * 0.99, "%.3f of %.3f" % [lamp.light_energy, full])
	await hear_out()
	if talk().is_open:
		await end_talk()
	mark.call("he is left")
	check("it is started again", await until(func() -> bool: return _the_saw() != null, 12.0))
	await over_to("yard")
	mark.call("out")
	await picture.call("saw_from_the_yard")
	check("it is switched off when the player is out", await until(func() -> bool: return _the_saw() != null and _the_saw().sound == "saw_stop", 15.0))
	mark.call("switched_off")
	await over_to("car")
	mark.call("by_the_car")
	check("it stands still", await until(func() -> bool: return _the_saw() == null, 15.0))
	mark.call("quiet_out")
	check("and Jocke has not forgotten what he had to say", await until(func() -> bool: return watched["said"] != "", 8.0))
	var asked: int = Time.get_ticks_usec()
	(game.get("_host") as GameHost).submit(LookCommand.new(MillWork.LAST_LOG))
	mark.call("to write it down takes %.1f ms" % (float(Time.get_ticks_usec() - asked) / 1000.0))
	await wait(2.0)
	await over_to("office")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	await hear_out()
	if talk().is_open:
		await end_talk()
	check("that it was heard is written down", (mill()["looked"] as Array).has(MillWork.LAST_LOG))
	await wait(5.0)
	check("and it is not started another time", _the_saw() == null)
	# The picture in which he is clicked is drawn before anybody can have let go of the saw.
	check("nobody ever talked while it ran", int(watched["together"]) <= 1, str(watched["together"]))
	process_frame.disconnect(watch)
	recorder.set_recording_active(false)
	recorder.get_recording().save_to_wav(shots.path_join("saw_evening.wav"))
	for part: String in ["quiet", "frames"]:
		var times: Array = watched[part]
		times.sort()
		print("SAW %s: %d pictures, middle %.1f ms, 99 of 100 under %.1f ms, longest %.1f ms" % [part, times.size(), times[times.size() / 2], times[times.size() * 99 / 100], times[-1]])


func _ids_now() -> Array:
	return (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return not (row as Button).disabled).map(func(row: Node) -> String: return str(row.get_meta("id", "")))


func _words() -> void:
	print("== nobody is talked to through the steel box")
	if mill_play().spot != "office":
		await over_to("office")
	await now_at("mill_choose")
	var rolf: Vector3 = play().people["rolf"].call("click_spot").global_position
	for from: Vector3 in [Vector3(4.05, 0, -2.45), Vector3(4.15, 0, -2.50), Vector3(4.55, 0, -2.10), Vector3(4.60, 0, -2.30)]:
		await look(from, rolf)
		print("        from %s: [%s]" % [str(from), prompt()])
		if from.x > 4.5:
			check("from %s the steel door is before him" % str(from), not prompt().begins_with("Talk to"), prompt())
		await snap("past_the_steel_box")
	await look(Vector3(4.05, 0, -2.45), Vector3(4.375, 1.51, -1.73))
	await snap("steel_box_door")
	check("the door is not Rolf", not prompt().begins_with("Talk to"), prompt())
	print("== a switch that works, and one in the arms at the car")
	await click_on("look", "m_office", TO_BOX, "Look at")
	print("        ", line_text())
	check("its lights are spoken of", line_text().contains("lights on it are lit"), line_text())
	await snap("a_working_switch")
	await click_on("box", "s8_rolf", Vector3(1.35, 0, -1.55), "Pick up")
	await over_to("yard")
	await look(Vector3(-0.8, 0, 3.0), Vector3(-1.9, 0.1, 6.3))
	await wait(0.4)
	var why: String = ((game.get("_hud") as Hud).get("_tag_extra") as Label).text
	print("        [%s] %s" % [prompt(), why])
	check("the car says why not", why.begins_with("Not with"), why)
	await snap("car_with_the_switch")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("and then one can drive", prompt() == "Get in the car", prompt())
	await over_to("office")
	print("== fibre, and thinking again twice")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	await hear_out()
	await snap("rolf_three_ways")
	check("all three", ["half", "fibre", "copper"].all(func(way: String) -> bool: return _ids_now().has(way)), str(_ids_now()))
	print("        Rolf: ", await say("fibre"))
	await snap("rolf_asks_back")
	await _left_unanswered("fibre", "I still don't know what I get for it")
	print("        Rolf: ", await say("other_way"))
	check("the other ways are there", ["half", "fibre", "copper"].all(func(way: String) -> bool: return _ids_now().has(way)), str(_ids_now()))
	await say("half")
	await _left_unanswered("half", "what the catch is")
	await say("other_way")
	await say("fibre")
	print("        Rolf: ", await say("gain_lightning"))
	if talk().is_open:
		await end_talk()
	await now_at("home_mill_order")
	await snap("told_fibre")
	for way: Array in [["half", "worse_box", "mill_box"], ["copper", "", "home_mill_order"], ["fibre", "gain_length", "home_mill_order"]]:
		await meet("rolf", Vector3(3.00, 0, -0.95))
		await hear_out()
		check("only one can think again", _ids_now() == ["other_way"], str(_ids_now()))
		await snap("rolf_after_yes")
		print("        Rolf: ", await say("other_way"))
		check("all three are back", ["half", "fibre", "copper"].all(func(one: String) -> bool: return _ids_now().has(one)), str(_ids_now()))
		await snap("rolf_all_back")
		await say(way[0])
		if way[1] != "":
			await say(way[1])
		if talk().is_open:
			await end_talk()
		await now_at(way[2])
		if way[2] == "home_mill_order":
			# Without asking: he says it himself, also when only what is to be ordered has changed.
			var thing: String = "fibre" if way[0] == "fibre" else "cable"
			check("Jocke says %s by himself" % thing, await until(func() -> bool: return str((game.get("_hud") as Hud).call("spoken_text")).contains(thing), 8.0), str((game.get("_hud") as Hud).call("spoken_text")))
		await tap(KEY_F1)
		await wait(0.6)
		var spoken: String = str((game.get("_hud") as Hud).call("spoken_text"))
		print("        F1: ", spoken)
		check("F1 does not send him to Rolf", spoken != "" and not spoken.contains("Tell Rolf"), spoken)
		await snap("f1_after_" + str(way[0]))
	print("== the price list")
	await over_to("yard")
	await drive("garage", Vector3(5.6, -0.55, 4.8))
	await now_at("mill_order")
	await wait(1.0)
	await look(Vector3(-0.35, 0, -1.55), Vector3(-1.1, 0.95, -2.6))
	await snap("the_list_on_the_bench")
	var list: Node3D = game.find_child("ReadPriceList", true, false) as Node3D
	await look(Vector3(-1.0, 0, -1.75), list.global_position)
	check("the price list from where one stands", prompt().contains("price list"), prompt())
	await snap("the_list_close_to")
	await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_cashbook_sheet")
	await esc_closes("_cashbook_sheet")
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	await wait(0.6)
	var shop: Sheet = sheet("_shop_sheet")
	check("it opens on the sawmill", str(shop.get("_site")) == "mill", str(shop.get("_site")))
	await snap("price_list")
	var phone: Button = button_with(shop, "Phone it in", "item", "fibre_set")
	check("the fibre set can be ordered", phone != null)
	if phone == null:
		return
	await mouse(centre_of(phone))
	await wait(0.8)
	await snap("ordered")
	check("it goes to the sawmill", (state()["firm"]["orders"] as Array).any(func(order: Dictionary) -> bool: return str(order["item"]) == "fibre_set" and str(order["site"]) == "mill"))
	await esc_closes("_shop_sheet")
	await now_at("wait_mill_parts")
	await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	await wait(0.6)
	await snap("calendar_while_waiting")
	await esc_closes("_calendar_sheet")


func _evening() -> void:
	await now_at("mill_invoice")
	await wait(3.0)
	print("        Jocke: ", (game.get("_hud") as Hud).call("spoken_text"))
	await use_thing("InvoicePad", BENCH_FROM, "Fill in a blank invoice", "_invoice_sheet")
	await wait(0.6)
	await snap("the_invoice")
	await mouse(centre_of(sheet("_invoice_sheet").get("_post") as Button))
	await wait(1.5)
	await esc_closes("_invoice_sheet")
	await now_at("wait_mill_paid")
	await wait(1.0)
	# An unread mail is a reason to stay, so they are read first.
	var host: GameHost = game.get("_host") as GameHost
	for mail: Dictionary in game._mail._inbox():
		host.submit(NoteSeenCommand.new("mail_" + str(mail["id"])))
	await wait(0.5)
	check("no mail is left", not game._mail._has_unread())
	await snap("the_step")
	await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	await wait(0.6)
	await snap("one_way_home")
	var calendar: Sheet = sheet("_calendar_sheet")
	check("no second way", button_starting(calendar, "Only until tomorrow") == null)
	var home: Button = button_starting(calendar, "Go home until")
	check("one way: " + (home.text if home != null else ""), home != null)
	if home == null:
		return
	var from: int = int(state()["firm"]["day"])
	await mouse(centre_of(home))
	check("it goes there", await until(func() -> bool: return int(state()["firm"]["day"]) > from + 1 and not bool(game.get("_day_busy")), 30.0), "%d to %d" % [from, int(state()["firm"]["day"])])
	await wait(1.0)
	await snap("the_day_it_happens")
	print("        %s, step %s" % [GameDate.of(int(state()["firm"]["day"]))["text"], step()])
	check("something happens that day", step() != "wait_mill_paid", step())


## The player walks away from his question. He asks it again, and another way can be chosen.
func _left_unanswered(way: String, words: String) -> void:
	await end_talk()
	await now_at("mill_answer")
	var hud: Hud = game.get("_hud") as Hud
	# In full the first time, and the short one after that.
	check("Jocke says by himself that Rolf waits", await until(func() -> bool: return str(hud.call("spoken_text")).contains("said yes yet" if way == "fibre" else "Rolf wants an answer"), 10.0), str(hud.call("spoken_text")))
	check("and the card", (hud.get("_card_where") as Label).text.contains("Rolf is in the office"), (hud.get("_card_where") as Label).text)
	await wait(4.0)
	await snap("waits_for_an_answer_" + way)
	if way == "fibre":
		await over_to("yard")
		await drive("garage", Vector3(5.6, -0.55, 4.8))
		await now_at("go_mill_answer")
		await wait(6.0)
		print("        Jocke: ", str(hud.call("spoken_text")))
		await snap("waits_for_an_answer_from_home")
		await drive("mill", Vector3(-0.2, 0, 1.7))
		await at_spot_now("yard")
		await over_to("office")
		await now_at("mill_answer")
	await meet("rolf", Vector3(3.00, 0, -0.95))
	await wait(3.0)
	var told: String = " ".join(PlaceTalk.lines(state(), "rolf", MillTalk.topic(state())))
	print("        Rolf again: ", told)
	check("he asks again about the " + way, told.contains(words), told)
	await snap("asks_again_" + way)
	await hear_out()
	check("and one can think again", _ids_now().has("other_way"), str(_ids_now()))
	await snap("asks_again_%s_lines" % way)
