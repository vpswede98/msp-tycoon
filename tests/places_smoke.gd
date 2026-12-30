extends "res://tests/screen_test.gd"
## Goes from the garage to another place and back. The place is a small one that is made here by script, a closed
## room without a lamp, so that it only says something about the change itself.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/places_smoke.gd
##   godot --audio-driver Dummy --path . --script res://tests/places_smoke.gd -- <folder for pictures>
##
## Without a window it cannot see the light, and says so. It uses a saved game of its own. Exits
## with code 1 if a check fails.

const FOLDER := "user://places_smoke"
const ROOM := FOLDER + "/dark_room.tscn"
const SAVE := "res://tests/saves/v3_month.json"
## Where the garage's bench stands, and nothing in the other room.
const AT_THE_BENCH := Vector3(-0.8, 0.5, -2.3)
const START := Vector3(0.6, 0.0, 0.8)
const SECONDS_ALLOWED := 1.0  ## for the change. What takes longer is only the black card's to hide

var _checks: int = 0
var _failed: int = 0
var _game: GarageGame
var _places: Places
var _pictures: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_pictures = args[0]
		DirAccess.make_dir_recursive_absolute(_pictures)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	GameSettings.path = FOLDER + "/settings.cfg"
	GarageGame.save_path = FOLDER + "/save.json"
	_run.call_deferred()


func _check(ok: bool, what: String, detail: String = "") -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("  %s  %s  %s" % ["ok  " if ok else "FAIL", what, "" if ok else detail])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _run() -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE), ProjectSettings.globalize_path(GarageGame.save_path))
	_game = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(_game)
	await _wait(3.0)
	_places = _game.get("_places") as Places
	_make_room()
	_check(_places.is_garage() and _places.get_child_count() == 0 and _places.scenes.keys() == [OutWork.CLINIC, OutWork.OFFICE, MillWork.MILL, SchoolDay.SITE, ChurchyardPlay.PLACE], "the clinic, the office, the sawmill, the school and the churchyard are the other places, and nobody is there", str(_places.scenes.keys()))
	_check(not await _places.go("dark"), "nobody goes to a place that is not there")
	_places.scenes["dark"] = ROOM
	await _there_and_back()
	await _changes_meanwhile()
	await _with_things_in_the_hands()
	await _not_in_the_night()
	if DisplayServer.get_name() == "headless":
		print("  --    the light was not looked at: there is no picture without a window")
	else:
		await _bounced_light()
	print("PLACES %d checks, %d failed" % [_checks, _failed])
	_game.queue_free()
	await process_frame
	await process_frame
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------------------
# The other place

func _make_room() -> void:
	var place := Node3D.new()
	place.name = "DarkRoom"
	var solid := StaticBody3D.new()
	solid.name = "Solid"
	place.add_child(solid)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.7, 0.7, 0.7)
	for wall: AABB in [AABB(Vector3(-2, -0.2, -2), Vector3(4, 0.2, 4)), AABB(Vector3(-2, 2.5, -2), Vector3(4, 0.2, 4)),
			AABB(Vector3(-2, -0.2, -2), Vector3(0.2, 2.9, 4)), AABB(Vector3(1.8, -0.2, -2), Vector3(0.2, 2.9, 4)),
			AABB(Vector3(-2, -0.2, -2), Vector3(4, 2.9, 0.2)), AABB(Vector3(-2, -0.2, 1.8), Vector3(4, 2.9, 0.2))]:
		var box := BoxMesh.new()
		box.size = wall.size
		box.material = grey
		var mesh := MeshInstance3D.new()
		mesh.mesh = box
		mesh.position = wall.get_center()
		place.add_child(mesh)
		var shape := BoxShape3D.new()
		shape.size = wall.size
		var part := CollisionShape3D.new()
		part.shape = shape
		part.position = wall.get_center()
		solid.add_child(part)
	var start := Marker3D.new()
	start.name = "Start"
	start.position = START
	place.add_child(start)
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK
	# The same grid as the garage's. With another one the engine begins afresh by itself.
	var garage: Environment = (_game.get_node("WorldEnvironment") as WorldEnvironment).environment
	for property: Dictionary in garage.get_property_list():
		if str(property["name"]).begins_with("sdfgi_"):
			air.set(str(property["name"]), garage.get(str(property["name"])))
	air.sdfgi_enabled = true
	air.ambient_light_energy = 0.0
	place.set_meta("environment", air)
	place.set_meta("cable_surfaces", [])
	for node: Node in place.find_children("*", "", true, false):
		node.owner = place
	var packed := PackedScene.new()
	packed.pack(place)
	_check(ResourceSaver.save(packed, ROOM) == OK, "the other place is made")
	place.free()


# ---------------------------------------------------------------------------
# What is so in the garage

## Everything about the garage that going away could have changed.
func _garage() -> Dictionary:
	var out: Dictionary = {}
	for node: Node in _game.find_children("*", "", true, false):
		if _places.is_ancestor_of(node) or node == _places or (_game.get("_ui") as Node).is_ancestor_of(node) or node is AudioStreamPlayer \
				or node.get_parent() == _game.get("_sounds") or node.get_parent() is DeviceView or node.get_parent() is RoomAmbience or (_game.get("_marks") as Node).is_ancestor_of(node):
			continue  # the lamps on the devices blink, a sound ends, and the yellow tags are made anew
		var path: String = str(_game.get_path_to(node))
		var known: Array = [node.process_mode, node.get_groups()]
		if node is Node3D:
			known.append((node as Node3D).visible)
		if node is CollisionShape3D:
			known.append((node as CollisionShape3D).disabled)
		if node is Light3D:
			known.append_array([(node as Light3D).light_energy, (node as Light3D).light_color])
		if node is Interactable:
			known.append((node as Interactable).enabled)
		out[path] = known
	var world: Environment = (_game.get_node("WorldEnvironment") as WorldEnvironment).environment
	for property: Dictionary in world.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_STORAGE:
			out["world " + str(property["name"])] = world.get(str(property["name"]))
	var camera: Camera3D = _player().camera()
	out["camera"] = [camera.environment, camera.fov, camera.top_level]
	out["cable surfaces"] = str(CableMath.surfaces)
	out["player"] = [_player().global_position.snappedf(0.001), snappedf(_player().rotation.y, 0.001), _player().can_walk, _player().can_look, _player().carrying]
	for field: String in ["_held", "_carry", "_puck_held", "_mode", "_seated_at", "_open_sheet", "_day_busy", "_lifting", "_guide_step"]:
		out[field] = str(_game.get(field))
	out["night"] = (_game.get("_night") as NightScene).is_on()
	out["marks"] = (_game.get("_marks") as Node3D).visible
	out["solid"] = _is_solid(AT_THE_BENCH)
	return out


func _differences(before: Dictionary, after: Dictionary) -> String:
	var out := PackedStringArray()
	for key: String in before:
		if not after.has(key):
			out.append(key + " is gone")
		elif before[key] != after[key]:
			out.append("%s: %s, now %s" % [key, str(before[key]), str(after[key])])
	for key: String in after:
		if not before.has(key):
			out.append(key + " is new")
	return "%d: %s" % [out.size(), "; ".join(out.slice(0, 6))] if not out.is_empty() else ""


func _player() -> Player:
	return _game.get("_player") as Player


func _is_solid(where: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.15
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, where)
	query.exclude = [_player().get_rid()]
	return not _game.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _seen_of_the_garage() -> PackedStringArray:
	var out := PackedStringArray()
	for node: Node in _game.find_children("*", "VisualInstance3D", true, false):
		if not _places.is_ancestor_of(node) and not _player().is_ancestor_of(node) and (node as Node3D).is_visible_in_tree():
			out.append(str(_game.get_path_to(node)))
	return out


func _heard_of_the_garage() -> PackedStringArray:
	var out := PackedStringArray()
	for node: Node in _game.find_children("*", "AudioStreamPlayer3D", true, false):
		var voice := node as AudioStreamPlayer3D
		if voice.playing and not voice.stream_paused and node.get_parent() != _game.get("_sounds"):
			out.append(str(_game.get_path_to(node)))
	return out


func _quiet() -> void:
	# Nothing of its own happens in the garage while it is compared.
	_game.set("_line_ready_at", INF)
	await _wait(0.3)
	await physics_frame


# ---------------------------------------------------------------------------
# The runs

func _there_and_back() -> void:
	print("== there and back")
	await _quiet()
	var ambience: RoomAmbience = _game.get("_ambience") as RoomAmbience
	var before: Dictionary = _garage()
	_check(before["solid"], "the bench is solid")
	var began: int = Time.get_ticks_msec()
	var done: bool = await _places.go("dark", "")
	print("  --    the whole way there %.2f s, of it load %.3f s and swap %.3f s" % [float(Time.get_ticks_msec() - began) / 1000.0, float(_places.took["load"]), float(_places.took["swap"])])
	_check(done and _places.at == "dark" and _places.get_child_count() == 1, "the player is in the other place, and it is the only one")
	_check(float(_places.took["load"]) + float(_places.took["swap"]) < SECONDS_ALLOWED, "the change takes less than a second", str(_places.took))
	await physics_frame
	await physics_frame
	_check(_seen_of_the_garage().is_empty(), "nothing of the garage is seen", str(_seen_of_the_garage().slice(0, 5)))
	_check(_heard_of_the_garage().is_empty(), "or heard", str(_heard_of_the_garage()))
	_check(not _is_solid(AT_THE_BENCH), "nobody walks into its bench")
	_check(_is_solid(Vector3(1.9, 1, 0)), "the wall in here is solid")
	_check(_player().global_position.distance_to(START) < 0.01 and _player().can_walk, "he stands where one comes in and can walk", str(_player().global_position))
	_check(_player().camera().environment != null, "the place has its own air")
	_check(_game.call("_look_target", 3.0) == null, "nothing in the garage can be clicked")
	var clocks: String = str(ambience.get("_wait"))
	var hum: Dictionary = _loop_places(ambience)
	await _wait(1.0)
	_check(ambience.is_paused() and str(ambience.get("_wait")) == clocks, "no time passes for its sounds")
	_check(_loop_places(ambience) == hum, "and they stay where they were")
	_check(not await _places.go("dark"), "nobody goes where he is already")
	_places.go(Places.GARAGE)
	_check(not await _places.go(Places.GARAGE), "a second click is not a second journey")
	while bool(_game.get("_day_busy")):
		await process_frame
	await _quiet()
	print("  --    back: swap %.3f s" % float(_places.took["swap"]))
	_check(_places.is_garage() and _places.get_child_count() == 0, "he is back, and the other place is gone")
	var wrong: String = _differences(before, _garage())
	_check(wrong == "", "everything in the garage is as before", wrong)
	clocks = str(ambience.get("_wait"))
	await _wait(0.5)
	_check(not ambience.is_paused() and str(ambience.get("_wait")) != clocks, "its sounds go on")
	_check(ambience.loop_count() > 0 and _heard_of_the_garage().size() >= ambience.loop_count(), "and are heard", str(_heard_of_the_garage()))


func _loop_places(ambience: RoomAmbience) -> Dictionary:
	var out: Dictionary = {}
	var loops: Dictionary = ambience.get("_loops")
	for sound: String in loops:
		out[sound] = (loops[sound] as AudioStreamPlayer3D).get_playback_position()
	return out


## The calendar and the power do not wait for the player.
func _changes_meanwhile() -> void:
	print("== something changes in the meantime")
	await _quiet()
	var season: Node = _game.get("_season") as Node
	var day: int = int((_game.get("_state") as Dictionary)["firm"]["day"])
	_game.call("_on_graphics_changed", "Low")
	_game.call("_on_graphics_changed", GameSettings.graphics_preset)
	season.call("set_day", day)
	var before: Dictionary = _garage()
	season.call("set_day", 100)
	var summer: Dictionary = _garage()
	season.call("set_day", day)
	_check(_differences(before, _garage()) == "", "the season can be put back", _differences(before, _garage()))
	await _places.go("dark")
	season.call("set_day", 100)
	season.call("set_power", false, PackedStringArray(["tube"]), true)
	season.call("set_power", true, PackedStringArray(["tube"]), true)
	_game.call("_on_graphics_changed", "Low")
	_check(not _player().camera().environment.sdfgi_enabled, "the graphics setting reaches the place")
	_game.call("_on_graphics_changed", GameSettings.graphics_preset)
	_check(_seen_of_the_garage().is_empty(), "the garage is still not seen", str(_seen_of_the_garage().slice(0, 5)))
	await _places.go(Places.GARAGE)
	await _quiet()
	var wrong: String = _differences(summer, _garage())
	_check(wrong == "", "back in the garage it is summer", wrong)
	season.call("set_day", day)


func _with_things_in_the_hands() -> void:
	print("== with a cable in the hand, and from the chair")
	await _quiet()
	var cables: int = (_game.get("_cables") as Dictionary).size()
	var free: String = ""
	for port: String in ["switch/7", "switch/8", "switch8/7", "switch8/8", "switch/6"]:
		if free == "" and int((_game.call("_port_info", port) as Dictionary).get("cable_id", -1)) == -1:
			free = port
	(_game.get("_hands") as Hands)._click_port(free)
	_check(_game.get("_held") != null, "a cable is in the hand", free)
	await _places.go("dark")
	_check(_game.get("_held") == null, "it was put away before he went")
	await _places.go(Places.GARAGE)
	_check((_game.get("_cables") as Dictionary).size() == cables, "and every other cable is where it was")
	(_game.get("_pc") as PcSeat)._sit_down("pc1")
	await _wait(0.8)
	await _places.go("dark")
	_check(str(_game.get("_seated_at")) == "" and not _player().is_away(), "he got up from the chair first")
	_check(_player().global_position.distance_to(START) < 0.01, "and stands in the other place")
	await _places.go(Places.GARAGE)
	_check(_player().can_walk and not _player().is_away(), "back in the garage he stands and can walk")


func _not_in_the_night() -> void:
	print("== in the night without power")
	var night: NightScene = _game.get("_night") as NightScene
	night.set("_on", true)
	_check(not await _places.go("dark") and _places.is_garage(), "nobody leaves")
	night.set("_on", false)


## How bright the picture is, 0 to 1.
func _brightness(file: String = "") -> float:
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	if file != "" and _pictures != "":
		picture.save_png(_pictures.path_join(file + ".png"))
	picture.convert(Image.FORMAT_RGBF)
	picture.resize(32, 18, Image.INTERPOLATE_BILINEAR)
	var sum: float = 0.0
	for y: int in 18:
		for x: int in 32:
			sum += picture.get_pixel(x, y).get_luminance()
	return sum / (32.0 * 18.0)


## In a closed room without a lamp every bit of light is what the last room left behind.
func _bounced_light() -> void:
	print("== the light")
	(_game.get("_ui") as CanvasLayer).visible = false
	# In plain view and at the same place, so that the garage's light would be right here.
	await _wait(3.0)
	var garage: float = await _brightness("1_garage")
	await _places.show_place("dark")
	for i: int in 3:
		await process_frame
	var at_once: float = await _brightness("2_dark_at_once")
	await _wait(6.0)
	var later: float = await _brightness("3_dark_later")
	print("  --    garage %.4f, the dark room at once %.4f, after six seconds %.4f" % [garage, at_once, later])
	_check(garage > 0.05, "there is light in the garage")
	_check(at_once < later + 0.01, "the dark room does not remember it")
	await _places.show_place(Places.GARAGE)
	await _wait(6.0)
	var back: float = await _brightness("4_garage_again")
	_check(absf(back - garage) < garage * 0.08, "the garage is as bright as before", "%.4f and %.4f" % [garage, back])
