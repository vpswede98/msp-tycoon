extends "res://tests/screen_test.gd"
## Measures how heavy the game is to draw, and takes the pictures that go with it: each place, by day
## and by night, on each graphics level.
##
##   godot --audio-driver Dummy --path . --script res://tests/performance.gd -- out=C:/pictures
## More, all optional:
##   places=garage_winter,night   see PLACES      levels=Low,High      size=3440x1440
##   sharp=1.0,0.67   3D size instead of the level's own      views=bench,ports
##   moving    the picture is taken while the player looks round   moving=ping: only a ping moves
##   still     pictures only, nothing is measured      frames=160      settle=70
##   what      lists what is drawn, by what it belongs to      memory   what the video memory goes to
##
## Draw calls, triangles and memory are exact whatever else the computer does. The times are the lowest
## quarter of many pictures, and rough while other programs use the graphics card.
## It uses a saved game and settings of its own.

const FOLDER := "user://performance"
## place: {view: [eyes, what is looked at]}
const PLACES: Dictionary = {
	"garage_winter": {
		"in": [Vector3(0.15, 1.62, 1.9), Vector3(-0.3, 1.05, -2.8)],
		"bench": [Vector3(-0.35, 1.62, -1.25), Vector3(-0.75, 0.98, -2.75)],
		"ports": [Vector3(-1.02, 1.30, -2.12), Vector3(-1.04, 0.98, -2.62)],
		"jocke": [Vector3(-0.45, 1.62, -0.35), Vector3(1.2, 0.95, -1.4)],
		"door": [Vector3(0.7, 1.62, -1.9), Vector3(-0.8, 1.0, 2.6)],
	},
	"garage_summer": {
		"in": [Vector3(0.15, 1.62, 1.9), Vector3(-0.3, 1.05, -2.8)],
		"window": [Vector3(-0.2, 1.62, -0.9), Vector3(-1.9, 1.45, -1.7)],
	},
	"night_dark": {
		"in": [Vector3(0.15, 1.62, 1.2), Vector3(-0.5, 1.1, -2.7)],
		"out": [Vector3(-0.35, 1.62, 2.35), Vector3(0.4, 1.0, 5.5)],
	},
	"night_lit": {
		"in": [Vector3(0.15, 1.62, 1.2), Vector3(-0.5, 1.1, -2.7)],
		"drive": [Vector3(0.6, 1.62, 6.2), Vector3(-0.2, 0.9, 9.4)],
		"back": [Vector3(0.6, 1.62, 7.0), Vector3(-0.2, 1.4, 2.0)],
	},
	"clinic": {
		"entrance": [Vector3(1.62, 1.62, 3.30), Vector3(0.55, 1.15, 0.0)],
		"window": [Vector3(1.10, 1.62, 1.90), Vector3(-2.3, 1.10, 2.75)],
		"cupboard": [Vector3(1.38, 1.62, -2.30), Vector3(1.40, 1.42, -3.40)],
		"treatment": [Vector3(0.62, 1.62, -1.32), Vector3(-1.05, 1.0, -2.55)],
		"aquarium": [Vector3(1.35, 1.25, 1.34), Vector3(2.04, 0.92, 1.34)],
	},
	"clinic_winter": {
		"entrance": [Vector3(1.62, 1.62, 3.30), Vector3(0.55, 1.15, 0.0)],
		"waiting": [Vector3(0.95, 1.62, 0.25), Vector3(-0.90, 0.95, 3.6)],
	},
	"office": {
		"door": [Vector3(1.40, 1.62, 3.05), Vector3(-0.55, 1.05, -2.6)],
		"window": [Vector3(0.10, 1.62, -0.60), Vector3(-0.35, 1.30, 3.4)],
		"desk": [Vector3(0.25, 1.62, 0.95), Vector3(-1.75, 0.80, 0.10)],
	},
	"office_late": {
		"door": [Vector3(1.40, 1.62, 3.05), Vector3(-0.55, 1.05, -2.6)],
		"window": [Vector3(0.10, 1.62, -0.60), Vector3(-0.35, 1.30, 3.4)],
	},
	"school": {
		"door": [Vector3(-3.05, 1.62, -2.75), Vector3(0.90, 0.75, 1.10)],
		"window": [Vector3(1.90, 1.62, 0.90), Vector3(2.75, 1.45, 3.60)],
	},
	"sawmill": {
		"yard": [Vector3(6.6, 1.07, -4.2), Vector3(20.0, 1.0, -40.0)],
		"hut": [Vector3(-3.2, 1.07, 3.4), Vector3(0.0, 0.9, 0.0)],
	},
	"auction": {
		"start": [Vector3(3.66, 1.62, 2.96), Vector3(-1.6, 1.05, -1.9)],
		"back": [Vector3(-3.3, 1.62, -2.6), Vector3(2.2, 1.0, 2.6)],
		"bidder": [Vector3(0.36, 1.62, 1.52), Vector3(-0.55, 1.35, -2.6)],
		"yard": [Vector3(3.76, 1.45, 4.55), Vector3(-0.3, 0.45, 7.8)],
	},
	"bedroom": {"ring": [], "ear": []},
}

var window_size := Vector2i(1920, 1080)
var _args: Dictionary[String, String] = {}
var _out: String = ""
var _game: GarageGame
var _bed: BedroomRoom
var _case: RefCounted  ## it switches the auction on for as long as it is kept


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	var size: PackedStringArray = _args.get("size", "1920x1080").split("x")
	window_size = Vector2i(int(size[0]), int(size[1]))
	DisplayServer.window_set_size(window_size)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_out = _args.get("out", FOLDER + "/pictures")
	DirAccess.make_dir_recursive_absolute(_out)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	# Runs beside each other do not share their files.
	GameSettings.path = FOLDER + "/settings_%d.cfg" % OS.get_process_id()
	GarageGame.save_path = FOLDER + "/save_%d.json" % OS.get_process_id()
	_run.call_deferred()


func _run() -> void:
	if not _args.has("still"):
		print("place         view       level   3D    card ms  drawing  screens  scripts  objects  draws  +shadow  triangles  +shadow  memory MB (textures, buffers)")
	for place: String in _args.get("places", ",".join(PackedStringArray(PLACES.keys()))).split(","):
		if not _args.has("memory"):
			await _open(place)
		for level: String in _args.get("levels", ",".join(GraphicsPresets.NAMES)).split(","):
			for sharp: String in _args.get("sharp", "").split(","):
				if _args.has("memory"):
					await _shut()
					await _open(place)
				await _show(place, level, sharp)
		if not _args.has("memory"):
			await _shut()
	for file: String in [GameSettings.path, GarageGame.save_path]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("PERFORMANCE_OK ", root.size)
	quit(0)


# ---------------------------------------------------------------------------
# The places

func _open(place: String) -> void:
	if place == "bedroom":
		_bed = (load("res://game/places/bedroom.tscn") as PackedScene).instantiate() as BedroomRoom
		root.add_child(_bed)
		_bed.play(["hello? it's micke. were you asleep?"], "Micke", "02:20")
		await create_timer(4.6).timeout
		return
	var firm: RefCounted = (load("res://tests/case_night.gd") as GDScript).new()
	var host: GameHost = firm.call("woken" if place.begins_with("night") else "evening") as GameHost
	if place == "night_dark":
		firm.call("does", host, NightDoorCommand.new())
	elif place == "night_lit":
		firm.call("lit", host)
	elif place.begins_with("clinic") or place.begins_with("office") or place in ["school", "sawmill"]:
		host = (load("res://tests/case_site.gd") as GDScript).new().call("clinic", true) as GameHost
		host._sim.place = "garage"
	elif place == "auction":
		_case = (load("res://tests/case_auction.gd") as GDScript).new()
		host = _case.call("at", "looking") as GameHost
	SaveFile.write(host.to_save(), GarageGame.save_path)
	_game = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(_game)
	await create_timer(2.0).timeout
	(_game.get("_ui") as CanvasLayer).visible = false
	var season: SeasonLight = _game.get_node("SeasonLight") as SeasonLight
	var places: Places = _game.get("_places") as Places
	match place:
		"garage_winter":
			season.set_day(5)
		"garage_summer":
			season.set_day(110)
		"clinic", "clinic_winter":
			await places.show_place("clinic")
			var clinic: Node3D = places.current()
			clinic.call("set_day", 95 if place == "clinic" else 10)
			for door: String in ["cupboard", "treatment"]:
				clinic.call("set_door", door, true, true)
		"office", "office_late":
			places.scenes["bare"] = "res://game/places/office.tscn"
			await places.show_place("bare")
			var office: OfficeRoom = places.current() as OfficeRoom
			office.set_day(150)
			office.set_late(place == "office_late")
			office.set_paper(false)
			office.set_desk("window")
			office.set_furniture(true)
			office.set_globe_mended(true)
			office.set_lights(true)
			office.set_desk_lamp(true)
		"school", "sawmill":
			places.scenes["bare"] = "res://game/places/%s.tscn" % place
			await places.show_place("bare")
			# As when the player comes there: the room changes the light that is looked through, and one sees as far.
			var camera: Camera3D = (_game.get_node("Player") as Player).camera()
			places.current().set("environment", camera.environment)
			camera.far = Places.reach(SchoolDay.SITE if place == "school" else MillWork.MILL)
			if place == "school":
				var school: SchoolRoom = places.current() as SchoolRoom
				school.set_day(221)
				school.set_time("evening")
				school.set_clock(16, 30)
			else:
				var mill: SawmillRoom = places.current() as SawmillRoom
				mill.set_day(110)
				mill.set_open(1.0)
	var player: Player = _game.get_node("Player") as Player
	player.can_walk = false
	player.can_look = false
	player.set_physics_process(false)


func _shut() -> void:
	if _bed != null:
		_bed.stop()
		_bed.queue_free()
		_bed = null
	if _game != null:
		_game.queue_free()
		_game = null
	await _frames(6)


func _look(place: String, view: String) -> void:
	if place == "bedroom":
		if view == "ear" and _bed.phase < BedroomRoom.Phase.CALL:
			_bed.call("_answer") if _bed.has_method("_answer") else _click()
			await create_timer(4.5).timeout
		return
	var camera: Camera3D = (_game.get_node("Player") as Player).camera()
	camera.look_at_from_position(PLACES[place][view][0], PLACES[place][view][1], Vector3.UP)


func _click() -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = Vector2(root.size) * 0.5
		event.global_position = event.position
		Input.parse_input_event(event)


# ---------------------------------------------------------------------------
# Looking and measuring

func _show(place: String, level: String, sharp: String) -> void:
	GameSettings.choose_preset(level)
	if sharp != "":
		GameSettings.sharpness = float(sharp)
	if _game != null:
		_game.call("_on_graphics_changed", level)
	else:
		GraphicsPresets.apply(level, null, root)
	var views: PackedStringArray = PackedStringArray(PLACES[place].keys())
	if _args.has("views"):
		views = PackedStringArray(Array(_args["views"].split(",")).filter(func(view: String) -> bool: return PLACES[place].has(view)))
	for view: String in views:
		await _look(place, view)
		await _frames(int(_args.get("settle", "70")))
		if not _args.has("still"):
			await _measure(place, view, level)
		if _args.has("what"):
			await _what_is_drawn()
			await _what_moves(_game if _game != null else _bed as Node)
		if _args.has("moving"):
			await _move(place, view)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out.path_join("%s_%s_%s%s%s.png" % [place, view, level, "_" + sharp if sharp != "" else "", _args.get("tag", "")]))
	if _args.has("memory"):
		await _memory()


## Looks round and has a ping run along the bench meanwhile. The picture is taken in the middle of it, to see
## whether anything leaves a trail.
func _move(place: String, view: String) -> void:
	var camera: Camera3D = (_game.get_node("Player") as Player).camera()
	var runner := PacketRunner.new()
	_game.add_child(runner)
	var from: Vector3 = PLACES[place][view][1]
	runner.run([PackedVector3Array([from + Vector3(-0.5, 0.05, 0.1), from + Vector3(0.5, 0.05, 0.1)])], false, false, 0.7)
	if _args["moving"] == "ping":
		await create_timer(0.38).timeout
		return
	for i: int in 24:
		camera.rotate_y(deg_to_rad(0.6))
		await process_frame


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _measure(place: String, view: String, level: String) -> void:
	var viewport: RID = root.get_viewport_rid()
	# The computers' screens are pictures of their own, drawn before the room.
	var screens: Array[RID] = []
	for screen: Node in root.find_children("*", "SubViewport", true, false):
		screens.append((screen as SubViewport).get_viewport_rid())
	for each: RID in [viewport] + screens:
		RenderingServer.viewport_set_measure_render_time(each, true)
	await _frames(4)
	var on_screens: Array[float] = []
	var scripts: Array[float] = []
	var card: Array[float] = []
	var drawing: Array[float] = []
	for i: int in int(_args.get("frames", "160")):
		await process_frame
		card.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		drawing.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu())
		on_screens.append(screens.reduce(func(sum: float, each: RID) -> float: return sum + RenderingServer.viewport_get_measured_render_time_cpu(each), 0.0))
		scripts.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	for each: RID in [viewport] + screens:
		RenderingServer.viewport_set_measure_render_time(each, false)
	var seen: Callable = func(what: int, kind: int) -> int:
		return RenderingServer.viewport_get_render_info(viewport, kind, what)
	print("%-13s %-10s %-7s %.2f  %7.2f  %7.2f  %7.2f  %7.2f  %7d  %5d  %7d  %9d  %7d  %6d (%d, %d)" % [place, view, level, root.scaling_3d_scale, _low(card), _low(drawing), _low(on_screens), _low(scripts),
			seen.call(RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE),
			seen.call(RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE),
			seen.call(RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW),
			seen.call(RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE),
			seen.call(RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW),
			_mb(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED), _mb(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED), _mb(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)])


static func _mb(what: RenderingServer.RenderingInfo) -> int:
	return roundi(float(RenderingServer.get_rendering_info(what)) / 1048576.0)


## The mean of the lowest quarter: what it takes when nothing else is in the way.
static func _low(times: Array[float]) -> float:
	times.sort()
	var some: Array[float] = times.slice(0, maxi(1, times.size() / 4))
	return some.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0) / float(some.size())


## What stands in the picture, by the thing it belongs to: parts, surfaces, triangles, and how much of it
## throws a shadow. A part outside the picture still throws one.
func _what_is_drawn() -> void:
	var camera: Camera3D = root.get_camera_3d()
	var planes: Array[Plane] = camera.get_frustum()
	var home: Node = _game if _game != null else _bed as Node
	var things: Dictionary[String, Array] = {}
	for node: Node in home.find_children("*", "GeometryInstance3D", true, false):
		var part := node as GeometryInstance3D
		if not part.is_visible_in_tree():
			continue
		var surfaces: int = 1
		var triangles: int = 0
		if part is MeshInstance3D and (part as MeshInstance3D).mesh != null:
			var mesh: Mesh = (part as MeshInstance3D).mesh
			surfaces = mesh.get_surface_count()
			for surface: int in surfaces:
				var arrays: Array = mesh.surface_get_arrays(surface)
				triangles += ((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if arrays[Mesh.ARRAY_INDEX] != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		var box: AABB = part.global_transform * part.get_aabb()
		var inside: bool = true
		for plane: Plane in planes:
			if plane.is_point_over(box.get_support(-plane.normal)):
				inside = false
		var path: PackedStringArray = str(home.get_path_to(part)).split("/")
		var owner_name: String = "/".join(path.slice(0, 2 if path[0] != "Places" else 4))
		if not things.has(owner_name):
			things[owner_name] = [0, 0, 0, 0, 0]
		var sum: Array = things[owner_name]
		if inside:
			sum[0] += 1
			sum[1] += surfaces
			sum[2] += triangles
		if part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			sum[3] += 1
			sum[4] += surfaces
	var names: Array = things.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return things[a][1] + things[a][4] > things[b][1] + things[b][4])
	print("  parts surfaces triangles | parts surfaces that throw a shadow")
	for owner_name: String in names:
		print("  %5d %5d %8d | %5d %5d  %s" % (things[owner_name] + [owner_name]))
	for light: Node in home.find_children("*", "Light3D", true, false):
		var lamp := light as Light3D
		if not lamp.is_visible_in_tree():
			continue
		var its_own: int = 0
		if lamp.shadow_enabled:
			var all: int = await _shadow_draws()
			lamp.shadow_enabled = false
			its_own = all - await _shadow_draws()
			lamp.shadow_enabled = true
		print("  lamp %-18s energy %.2f  range %.1f  %s, %d draws for its shadow" % [lamp.name, lamp.light_energy, lamp.get_param(Light3D.PARAM_RANGE), lamp.get_class(), its_own])


## A lamp's shadow is kept from picture to picture until something moves within its reach. So one fish that
## throws a shadow has five lamps draw the whole room again, every time.
func _what_moves(home: Node) -> void:
	var before: Dictionary[Node3D, Array] = {}
	var moved: Dictionary[String, int] = {}
	for turn: int in 40:
		await process_frame
		for thing: Node in home.find_children("*", "GeometryInstance3D", true, false):
			var visual := thing as Node3D
			if visual is Light3D or (visual is GeometryInstance3D and (visual as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF):
				continue
			var now: Array = [visual.global_transform, visual.is_visible_in_tree()]
			if before.has(visual) and before[visual] != now:
				var name_of: String = str(home.get_path_to(visual))
				moved[name_of] = int(moved.get(name_of, 0)) + 1
			before[visual] = now
		for thing: Node in home.find_children("*", "Node3D", true, false):
			if thing.has_method("is_used") and bool(thing.call("is_used")) and (thing as Node3D).is_visible_in_tree():
				var drawn: Array = [thing.get("_was")]
				if before.has(thing as Node3D) and before[thing as Node3D] != drawn:
					var name_of: String = str(home.get_path_to(thing))
					moved[name_of] = int(moved.get(name_of, 0)) + 1
				before[thing as Node3D] = drawn
	for name_of: String in moved:
		print("  moves %2d times in 39: %s" % [moved[name_of], name_of])


func _shadow_draws() -> int:
	await _frames(4)
	return RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)


## What the video memory goes to: one thing at a time is taken away.
func _memory() -> void:
	var env: Environment = root.get_camera_3d().environment
	if env == null:
		env = root.get_camera_3d().get_world_3d().environment
	print("  with everything %d MB" % _mb(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	var steps: Dictionary[String, Callable] = {
		"bounced light": func() -> void: env.sdfgi_enabled = false,
		"fog": func() -> void: env.volumetric_fog_enabled = false,
		"ssil": func() -> void: env.ssil_enabled = false,
		"ssao": func() -> void: env.ssao_enabled = false,
		"glow": func() -> void: env.glow_enabled = false,
		"msaa": func() -> void: root.msaa_3d = Viewport.MSAA_DISABLED,
		"lamp shadows": func() -> void: root.positional_shadow_atlas_size = 0,
		"sun shadow": func() -> void: RenderingServer.directional_shadow_atlas_set_size(256, true),
		"sky": func() -> void: env.sky = null,
		"3D at a tenth": func() -> void:
			root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			root.scaling_3d_scale = 0.25,
		"3D": func() -> void: root.disable_3d = true,
		"other viewports": func() -> void:
			for view: Node in root.find_children("*", "SubViewport", true, false):
				print("    viewport %s %s" % [view.get_path(), (view as SubViewport).size])
				(view as SubViewport).size = Vector2i(2, 2),
		"the game": func() -> void: await _shut(),
	}
	var was: int = _mb(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	for step: String in steps:
		await steps[step].call()
		await _frames(8)
		var now: int = _mb(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		print("  %5d MB  %s   (now %d: textures %d, buffers %d)" % [was - now, step, now, _mb(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED), _mb(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)])
		was = now
	print("  %5d MB  left" % was)
