extends "res://tests/walk_care_fix.gd"
## A cable in the hand gives no light. Every dark room is looked at with empty hands, then with a plug in the hand, and then with the
## cable put away again: the walls are as dark each time, and the hand is no brighter than the room it is in.
##
##   godot --path . --script res://tests/walk_hand_dark.gd -- <folder for pictures> 1920x1080 <clinic|passage|garage|office>
##
## clinic    the treatment room and the reception on the night somebody calls
## passage   the passage that night, with one of the plugs of the switch
## garage    the night of the power cut, with every lamp out
## office    our own office late in the evening with its lamps out, and a box in the arms: there is no socket in there
##
## It needs a window: without one there is no light to measure.

const NIGHT_SAVE := "res://tests/saves/v5_night.json"
const SETTLES := 2.5            ## seconds until the bounced light has come to rest
const SAME := 1.10              ## so much brighter the room may be before somebody sees it
const DARK := 0.002             ## and so little that nobody does, whatever the share
const HAND_MOST := 0.30         ## the brightest the hand may be in a dark room, 0 to 1 on the screen
## Pieces of the picture, across and down. What is measured is the room: not the card and the words, and not where the hand is held.
const ACROSS := 16
const DOWN := 9
const PICTURES := 11
const HAND := Rect2(0.284, 0.24, 0.16, 0.11)     ## from the middle, in heights of the picture

var _empty: Dictionary[String, PackedFloat32Array] = {}


func _run() -> void:
	await wait(0.3)
	await stop_game()
	check("there is a window", DisplayServer.get_name() != "headless")
	if mode == "garage":
		check("the start can be saved", SaveFile.write(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(NIGHT_SAVE)) as Dictionary), SAVE))
	else:
		var story: RefCounted = (load("res://tests/case_care_c2.gd") as GDScript).new()
		var h: GameHost = story.call("at", "night") as GameHost
		if mode == "office":
			story.call("go", h, "office")
		else:
			story.call("called_out", h)
		check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.0)
	await call("_" + mode)
	print("WALK_HAND_DARK %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


# ---------------------------------------------------------------------------
# What is measured

func _light_of(colour: Color) -> float:
	var seen: Color = colour.srgb_to_linear()
	return seen.r * 0.2126 + seen.g * 0.7152 + seen.b * 0.0722


func _part(picture: Image, part: Rect2) -> float:
	var size := Vector2(picture.get_size())
	var sum: float = 0.0
	for x: int in 8:
		for y: int in 8:
			var at: Vector2 = (part.position + part.size * Vector2((float(x) + 0.5) / 8.0, (float(y) + 0.5) / 8.0)) * size
			sum += _light_of(picture.get_pixelv(Vector2i(at)))
	return sum / 64.0


## How bright each piece of the picture is, from the top left. Taken over more than a second: the lamps on the switch light up the passage as they blink.
func _pieces() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(ACROSS * DOWN)
	for _picture: int in PICTURES:
		await wait(0.13)
		await process_frame
		var picture: Image = root.get_texture().get_image()
		for y: int in DOWN:
			for x: int in ACROSS:
				out[y * ACROSS + x] += _part(picture, Rect2(float(x) / ACROSS, float(y) / DOWN, 1.0 / ACROSS, 1.0 / DOWN)) / PICTURES
	return out


## Whether a piece is the room, and not something that is written or held in front of it.
func _is_room(x: int, y: int) -> bool:
	var middle := Vector2((float(x) + 0.5) / ACROSS, (float(y) + 0.5) / DOWN)
	return not (middle.x < 0.24 and middle.y < 0.5) and middle.x < 0.52 and middle.y < 0.80


func _median(of: PackedFloat32Array) -> float:
	var sorted: PackedFloat32Array = of.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


func _view(from: Vector3, point: Vector3) -> void:
	await look(from, point)
	await wait(SETTLES)


## The view with nothing in the hands, to be compared with.
func _before(room: String, from: Vector3, point: Vector3) -> void:
	await _view(from, point)
	_empty[room] = await _pieces()
	await snap(room + "_empty")


func _after(room: String, from: Vector3, point: Vector3, held: bool) -> void:
	await _view(from, point)
	var now: PackedFloat32Array = await _pieces()
	await snap(room + ("_held" if held else "_away"))
	var was_room := PackedFloat32Array()
	var is_room := PackedFloat32Array()
	for y: int in DOWN:
		for x: int in ACROSS:
			if _is_room(x, y):
				was_room.append(_empty[room][y * ACROSS + x])
				is_room.append(now[y * ACROSS + x])
	var was: float = _median(was_room)
	var is_now: float = _median(is_room)
	check("%s is as dark %s" % [room, "with it in the hand" if held else "when it is put away"], is_now <= was * SAME + DARK, "%.4f, and it was %.4f" % [is_now, was])
	if held:
		check("the hands know that it is dark in %s" % room, InArms.dark > 0.5, "%.2f" % InArms.dark)
		var picture: Image = root.get_texture().get_image()
		var wide: float = float(picture.get_width()) / float(picture.get_height())
		var hand: float = _part(picture, Rect2(0.5 + HAND.position.x / wide, 0.5 + HAND.position.y, HAND.size.x / wide, HAND.size.y))
		check("the hand in %s is no lamp" % room, hand < HAND_MOST, "%.3f" % hand)
		print("        the room %.4f, before %.4f, the hand %.3f" % [is_now, was, hand])


# ---------------------------------------------------------------------------
# The rooms

func _clinic() -> void:
	check("no lamp is lit", not bool((play().room.get("night") as ClinicNight).has_room_lights()))
	var views: Dictionary[String, Array] = {
		"treatment": [Vector3(-0.35, 0, -2.45), Vector3(0.55, 1.15, -3.40)],
		"reception": [RECEPTION, Vector3(-1.60, 1.10, 1.60)],
	}
	await _all(views, "k_treat/eth0", Vector3(0.10, 0, -2.70))


func _passage() -> void:
	play().room.call("set_door", "cupboard", true, true)
	var views: Dictionary[String, Array] = {
		"passage": [Vector3(1.35, 0, 0.45), Vector3(1.05, 1.45, -2.60)],
		"cupboard": [CUPBOARD, Vector3(1.40, 1.30, -3.50)],
	}
	await _all(views, "k_switch/4", CUPBOARD)


func _all(views: Dictionary[String, Array], port_id: String, stands: Vector3) -> void:
	for room: String in views:
		await _before(room, views[room][0], views[room][1])
	await _take(port_id, stands)
	for room: String in views:
		await _after(room, views[room][0], views[room][1], true)
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.6)
	check("the cable is put away", game.get("_held") == null)
	for room: String in views:
		await _after(room, views[room][0], views[room][1], false)


func _take(port_id: String, stands: Vector3) -> void:
	await look(stands, (game.get("_devices") as Dictionary)[port_id.get_slice("/", 0)].call("hand", port_id.get_slice("/", 1)).origin)
	await click_world()
	await wait(0.5)
	check("a plug is in the hand", game.get("_held") != null, prompt())


func _garage() -> void:
	var season: Node = game.get("_season")
	season.call("set_power", false, PackedStringArray(), true)
	season.call("set_night", true)
	await wait(1.0)
	var views: Dictionary[String, Array] = {"garage": [Vector3(0.2, 0, 0.9), Vector3(-0.9, 1.2, -2.4)], "door": [Vector3(0.2, 0, -0.8), Vector3(-0.6, 1.2, 3.0)]}
	for room: String in views:
		await _before(room, views[room][0], views[room][1])
	await look_at_port("pc1/eth0")
	await click_world()
	await wait(0.5)
	check("a plug is in the hand", game.get("_held") != null, prompt())
	for room: String in views:
		await _after(room, views[room][0], views[room][1], true)


func _office() -> void:
	var room: Node3D = play().room
	room.call("set_late", true)
	room.call("set_lights", false)
	await wait(1.0)
	var from := Vector3(0.4, 0, 0.9)
	var to := Vector3(-1.2, 1.2, -1.8)
	await _before("office", from, to)
	var box := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(0.40, 0.22, 0.30)
	box.mesh = shape
	player.camera().add_child(box)
	box.position = Vector3(0.0, -0.39, -0.54)
	InArms.take(box)
	await _after("office", from, to, true)
	InArms.let_go(box)
	box.queue_free()
	await _after("office", from, to, false)
