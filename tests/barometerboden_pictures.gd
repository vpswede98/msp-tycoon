extends SceneTree
## Pictures of the packing room at Barometerboden from where a player stands. It only looks: no game, no save. The window is outside
## the screens.
##   godot --audio-driver Dummy --path . --script res://tests/barometerboden_pictures.gd -- <folder> <size>
## More, all optional: preset=High  views=a,b  tag=x (put after the name)  clock=10.12  rate (the cost of each view)
##   sits (on the stool instead)  watches (he reads them)  doing=pack  at=StandSixtenEnd
##   cost (what each effect takes of the graphics card, one switched off at a time)  open (the door)  bodies (Sixten at his place)
##   gone (no computer, the leaf down)  tall (and the tall clock in its place)  sheet (the printer at work)
##   look=x,y,z,x,y,z,fov;... (from where to where, as own1, own2 ..)  play=6 (that many pictures of one view, half a second apart)

const VIEWS: Dictionary[String, Array] = {
	"enter": [Vector3(0.60, 1.62, 2.05), Vector3(-0.45, 1.25, -2.4), 72.0],
	"middle": [Vector3(0.65, 1.62, 0.55), Vector3(-0.95, 1.45, -2.6), 72.0],
	"north": [Vector3(0.10, 1.62, -0.55), Vector3(-0.55, 1.75, -2.6), 72.0],
	"west": [Vector3(0.95, 1.62, -0.30), Vector3(-2.4, 1.45, 0.05), 72.0],
	"south": [Vector3(0.25, 1.62, -1.60), Vector3(-0.75, 1.45, 2.3), 72.0],
	"shelves": [Vector3(-0.15, 1.62, 0.55), Vector3(2.2, 1.30, -0.9), 72.0],
	"table": [Vector3(0.12, 1.62, -0.85), Vector3(-1.05, 0.98, -1.15), 60.0],
	"printer": [Vector3(-0.30, 1.62, -0.10), Vector3(-1.02, 1.05, -0.62), 45.0],
	"computer": [Vector3(0.12, 1.50, -1.55), Vector3(-0.85, 0.42, -2.35), 58.0],
	"computer_front": [Vector3(-1.95, 1.55, -1.30), Vector3(-1.15, 0.50, -2.35), 58.0],
	"yard": [Vector3(0.62, 1.62, 1.35), Vector3(0.70, 1.20, 6.0), 68.0],
}

var _args: Dictionary[String, String] = {}
var _room: BarometerbodenRoom
var _view: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	var plain: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		if parts.size() > 1 or arg in ["rate", "cost", "bodies", "sits", "watches", "gone", "tall", "open", "sheet"]:
			_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
		else:
			plain.append(arg)
	_args["out"] = plain[0] if plain.size() > 0 else "user://barometerboden"
	_args["size"] = plain[1] if plain.size() > 1 else "1920x1080"
	root.unfocusable = true
	root.position = Vector2i(-4000, -4000)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_args["out"])
	var size: PackedStringArray = _args["size"].split("x")
	_view = SubViewport.new()
	_view.size = Vector2i(int(size[0]), int(size[1]))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_room = (load("res://game/places/barometerboden.tscn") as PackedScene).instantiate() as BarometerbodenRoom
	_view.add_child(_room)
	_camera = Camera3D.new()
	_camera.near = 0.03
	_camera.far = Places.reach(ShopDay.SITE)  # as the player's own
	_camera.environment = _room.environment
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), _room.environment, _view)
	var clock: PackedStringArray = _args.get("clock", "10.12").split(".")
	_room.set_clock(int(clock[0]), int(clock[1]))
	_room.set_door("yard", _args.has("open"), true)
	if _args.has("gone") or _args.has("tall"):
		_room.set_computer(false)
		_room.set_leaf(false, true)
	if _args.has("tall"):
		_room.set_tall_clock("in_place")
	if _args.has("bodies") or _args.has("sits"):
		_put_sixten()
	var views: PackedStringArray = _args.get("views", "" if _args.has("look") else ",".join(PackedStringArray(VIEWS.keys()))).split(",", false)
	for i: int in _args.get("look", "").split(";", false).size():
		views.append("own%d" % (i + 1))
	_set_up(views[0])
	await _frames(50)
	for view: String in views:
		if view == "yard":
			_room.set_door("yard", true, true)
		_set_up(view)
		if _args.has("sheet"):
			_room.print_sheet()
		await _frames(34)
		if _args.has("rate"):
			await _rate(view)
		if _args.has("cost"):
			await _cost(view)
		for i: int in maxi(1, int(_args.get("play", "1"))):
			if i > 0:
				await create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			_view.get_texture().get_image().save_jpg(_args["out"].path_join("%s%s%s.jpg" % [view, _args.get("tag", ""), "" if i == 0 else "_%d" % i]), 0.90)
		if view == "yard" and not _args.has("open"):
			_room.set_door("yard", false, true)
	print("BAROMETERBODEN_PICTURES OK %d" % views.size())
	quit(0)


func _set_up(view: String) -> void:
	var entry: Array = []
	if view.begins_with("own"):
		var n: PackedFloat64Array = _args["look"].split(";", false)[int(view.trim_prefix("own")) - 1].split_floats(",")
		entry = [Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6]]
	else:
		entry = VIEWS[view]
	_camera.fov = float(entry[2])
	_camera.look_at_from_position(entry[0] as Vector3, entry[1] as Vector3, Vector3.UP)


## Where he stands. The game places him itself; here he is only in the picture.
func _put_sixten() -> void:
	var body := SixtenView.new()
	body.sits = _args.has("sits")
	_room.get_node("Places/" + ("SeatSixten" if body.sits else _args.get("at", "StandSixten"))).add_child(body)
	body.player = _camera
	body.watch(_room)
	body.set_doing(_args.get("doing", "wait" if body.sits else "pack"))
	if _args.has("watches"):
		body.read_watches()


func _rate(view: String) -> void:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(20)
	var start: int = Time.get_ticks_usec()
	var gpu := PackedFloat32Array()
	var cpu: float = 0.0
	for i: int in 120:
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	var rate: float = 120.0e6 / float(Time.get_ticks_usec() - start)
	gpu.sort()
	print("RATE %s %s %s  %.1f pictures a second, graphics card %.2f ms (middle), %.2f at its best, processor %.2f ms, %d triangles, %d draws" % [view, _args["size"], _args.get("preset", "High"), rate, gpu[60], gpu[12], cpu / 120.0,
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])


## The same picture again and again, each time without one thing. What it is quicker by is what that thing costs.
func _cost(view: String) -> void:
	var env: Environment = _camera.environment
	var all: float = await _card()
	var said: PackedStringArray = ["all %.2f" % all]
	for effect: String in ["ssil_enabled", "ssao_enabled", "sdfgi_enabled", "glow_enabled"]:
		if not env.get(effect):
			continue
		env.set(effect, false)
		said.append("%s %.2f" % [effect.trim_suffix("_enabled"), all - await _card()])
		env.set(effect, true)
	for path: String in ["Lights/DayWindow", "Lights/TableLight", "Lights/TableBack", "Lights/Reflections", "Clocks", "Barometers", "Shelves", "Table", "Things", "Outside"]:
		var node := _room.get_node(path) as Node3D
		if not node.visible:
			continue
		node.visible = false
		said.append("%s %.2f" % [path.get_file(), all - await _card()])
		node.visible = true
	for of: String in ["wall", "floor", "things", "dial"]:
		var shader: Shader = load("res://game/materials/shaders/barometerboden_%s.gdshader" % of) as Shader
		var code: String = shader.code
		shader.code = "shader_type spatial; void fragment() { ALBEDO = vec3(0.5); ROUGHNESS = 0.6; }"
		said.append("%s %.2f" % [of, all - await _card()])
		shader.code = code
	said.append("again %.2f" % await _card())
	print("COST %s %s %s ms: %s" % [view, _args["size"], _args.get("preset", "High"), ", ".join(said)])


## Milliseconds of the graphics card for one picture: the quicker ones of many, so that somebody else's window does not count.
func _card() -> float:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(14)
	var times := PackedFloat32Array()
	for i: int in 40:
		await process_frame
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	times.sort()
	return times[12]


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
