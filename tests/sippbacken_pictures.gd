extends SceneTree
## Pictures of Sippbacken from where a player stands. It only looks: no game, no save. The window is outside the screens.
##   godot --audio-driver Dummy --path . --script res://tests/sippbacken_pictures.gd -- <folder> <size>
## More, all optional: preset=High  views=a,b  tag=x (put after the name)  clock=9.50 (hour.minutes)  day=19  rate (the cost of each view)
##   cost (what each effect takes of the graphics card, one switched off at a time)
##   open=kitchen,lift_room  shut=office  look=x,y,z,x,y,z,fov;... (from where to where, as own1, own2 ..)  bodies (the four people at their places)
##   flat=DayRoomA,HallLight (these lights without their shadow, to see what it gives and costs)
##   later (what comes on the twenty-eighth: the boxes and the hooks of every way)

## name: [eyes, what is looked at, field of view, doors that stand open]
const VIEWS: Dictionary[String, Array] = {
	"entrance": [Vector3(0.05, 1.62, 5.95), Vector3(0.10, 1.35, -3.0), 68.0, []],
	"corridor": [Vector3(0.18, 1.62, 1.30), Vector3(-0.05, 1.05, -8.0), 68.0, []],
	"halfway": [Vector3(0.30, 1.62, -6.60), Vector3(-0.20, 1.00, -14.0), 68.0, []],
	"back": [Vector3(0.10, 1.62, -13.0), Vector3(-0.05, 1.15, 0.0), 68.0, []],
	"hall": [Vector3(2.75, 1.62, 6.10), Vector3(-0.60, 1.10, 2.4), 68.0, []],
	"hall_east": [Vector3(-0.55, 1.62, 4.70), Vector3(3.9, 1.15, 3.2), 68.0, []],
	"stairs": [Vector3(3.70, 1.62, 3.10), Vector3(4.95, 1.15, 0.0), 68.0, []],
	"office": [Vector3(2.45, 1.62, 1.98), Vector3(1.95, 0.85, 0.2), 68.0, []],
	"lift_room": [Vector3(0.70, 1.62, -1.32), Vector3(2.9, 1.15, -1.45), 68.0, ["lift_room"]],
	"kitchen": [Vector3(-1.45, 1.62, 1.42), Vector3(-4.6, 1.0, 1.55), 68.0, ["kitchen"]],
	"day": [Vector3(-1.45, 1.62, 5.10), Vector3(-6.6, 0.95, 5.0), 68.0, []],
	"day_back": [Vector3(-6.70, 1.62, 6.20), Vector3(-1.4, 1.05, 5.4), 68.0, []],
	"medicine": [Vector3(-4.30, 1.62, 6.55), Vector3(-2.5, 1.10, 6.9), 68.0, []],
	"room": [Vector3(0.62, 1.62, -4.50), Vector3(4.6, 0.95, -4.1), 68.0, []],
}

var _args: Dictionary[String, String] = {}
var _room: SippbackenRoom
var _view: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	var plain: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		if parts.size() > 1 or arg in ["rate", "cost", "bodies", "later"]:
			_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
		else:
			plain.append(arg)
	_args["out"] = plain[0] if plain.size() > 0 else "user://sippbacken"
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
	_room = (load("res://game/places/sippbacken.tscn") as PackedScene).instantiate() as SippbackenRoom
	_view.add_child(_room)
	_camera = Camera3D.new()
	_camera.near = 0.03
	_camera.far = Places.reach(HomeDay.place())  # as the player's own
	_camera.environment = _room.environment
	_view.add_child(_camera)
	_camera.current = true
	var preset: String = _args.get("preset", "High")
	GraphicsPresets.apply(preset, _room.environment, _view)
	_room.set_day(GameDate.day_of(2009, 1, int(_args.get("day", "19"))))
	var clock: PackedStringArray = _args.get("clock", "9.50").split(".")
	_room.set_clock(int(clock[0]), int(clock[1]))
	for door: String in _args.get("open", "").split(",", false):
		_room.set_door(door, true, true)
	for door: String in _args.get("shut", "").split(",", false):
		_room.set_door(door, false, true)
	if _args.has("bodies"):
		_put_bodies()
	for light: String in _args.get("flat", "").split(",", false):
		(_room.get_node("Lights/" + light) as Light3D).shadow_enabled = false
	if _args.has("later"):
		for path: String in ["LiftRoom/Later", "DayRoom/Later"]:
			(_room.get_node(path) as Node3D).visible = true
		for hook: Node in _room.get_node("Ways").find_children("Hook*", "Node3D", true, false):
			(hook as Node3D).visible = true
	var views: PackedStringArray = _args.get("views", "" if _args.has("look") else ",".join(PackedStringArray(VIEWS.keys()))).split(",", false)
	for i: int in _args.get("look", "").split(";", false).size():
		views.append("own%d" % (i + 1))
	_set_up(views[0])
	await _frames(50)
	for view: String in views:
		_set_up(view)
		await _frames(34)
		if _args.has("rate"):
			await _rate(view)
		if _args.has("cost"):
			await _cost(view)
		await RenderingServer.frame_post_draw
		_view.get_texture().get_image().save_jpg(_args["out"].path_join("%s%s.jpg" % [view, _args.get("tag", "")]), 0.90)
	print("SIPPBACKEN_PICTURES OK %d" % views.size())
	quit(0)


func _set_up(view: String) -> void:
	var entry: Array = []
	if view.begins_with("own"):
		var n: PackedFloat64Array = _args["look"].split(";", false)[int(view.trim_prefix("own")) - 1].split_floats(",")
		entry = [Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6], []]
	else:
		entry = VIEWS[view]
	for door: String in ["kitchen", "lift_room"]:
		_room.set_door(door, (entry[3] as Array).has(door) or _args.get("open", "").contains(door), true)
	_camera.fov = float(entry[2])
	_camera.look_at_from_position(entry[0] as Vector3, entry[1] as Vector3, Vector3.UP)


## Who stands where. The game places them itself; here they are only in the picture.
func _put_bodies() -> void:
	for pair: Array in [["StandManagerHall", "sipp_manager"], ["StandNurseKitchen", "sipp_nurse"], ["SeatElectrician", "sipp_electrician"], ["StandAuntDoor", "sipp_aunt"]]:
		var body: Node3D = (load("res://assets/models/%s.glb" % pair[1]) as PackedScene).instantiate() as Node3D
		_room.get_node("Places/" + (pair[0] as String)).add_child(body)


func _rate(view: String) -> void:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(20)
	var start: int = Time.get_ticks_usec()
	var gpu: float = 0.0
	var cpu: float = 0.0
	for i: int in 120:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	print("RATE %s %s %s  %.1f pictures a second, graphics card %.2f ms, processor %.2f ms, %d triangles, %d draws" % [view, _args["size"], _args.get("preset", "High"), 120.0e6 / float(Time.get_ticks_usec() - start), gpu / 120.0, cpu / 120.0,
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])


## The same picture again and again, each time without one thing. What it is quicker by is what that thing costs.
func _cost(view: String) -> void:
	var env: Environment = _camera.environment
	var lights: Array[Node] = _room.find_children("*", "Light3D", true, false).filter(func(light: Node) -> bool: return (light as Light3D).visible)
	var areas: Array[Node] = lights.filter(func(light: Node) -> bool: return light.is_class("AreaLight3D"))
	var lamps: Array[Node] = lights.filter(func(light: Node) -> bool: return light is OmniLight3D)
	var probes: Array[Node] = _room.find_children("*", "ReflectionProbe", true, false)
	var all: float = await _card()
	var said: PackedStringArray = ["all %.2f" % all]
	for effect: String in ["volumetric_fog_enabled", "ssil_enabled", "ssao_enabled", "sdfgi_enabled", "glow_enabled"]:
		if not env.get(effect):
			continue
		env.set(effect, false)
		said.append("%s %.2f" % [effect.trim_suffix("_enabled"), all - await _card()])
		env.set(effect, true)
	for group: Array in [["daylight", areas], ["lamps", lamps], ["reflections", probes]]:
		for node: Node3D in group[1]:
			node.visible = false
		said.append("%s %.2f" % [group[0], all - await _card()])
		for node: Node3D in group[1]:
			node.visible = true
	var shadowed: Array[Node] = lights.filter(func(light: Node) -> bool: return (light as Light3D).shadow_enabled)
	for light: Light3D in shadowed:
		light.shadow_enabled = false
	said.append("shadows %.2f" % (all - await _card()))
	for light: Light3D in shadowed:
		light.shadow_enabled = true
	var sizes := PackedFloat32Array()
	for light: Light3D in shadowed:
		sizes.append(light.light_size if light is OmniLight3D else 0.0)
		if light is OmniLight3D:
			light.light_size = 0.0
	said.append("soft edges of the lamps %.2f" % (all - await _card()))
	for i: int in shadowed.size():
		if shadowed[i] is OmniLight3D:
			(shadowed[i] as OmniLight3D).light_size = sizes[i]
	# Which one it is.
	for light: Light3D in lights:
		light.visible = false
		var less: float = all - await _card()
		light.visible = true
		if less > 0.25:
			said.append("%s %.2f" % [light.name, less])
	for of: String in ["wall", "floor"]:
		var shader: Shader = load("res://game/materials/shaders/sippbacken_%s.gdshader" % of) as Shader
		var code: String = shader.code
		shader.code = "shader_type spatial; void fragment() { ALBEDO = vec3(0.5); ROUGHNESS = 0.6; }"
		said.append("%s %.2f" % [of, all - await _card()])
		shader.code = code
	var edges: Viewport.MSAA = _view.msaa_3d
	_view.msaa_3d = Viewport.MSAA_DISABLED
	said.append("msaa %.2f" % (all - await _card()))
	_view.msaa_3d = edges
	said.append("again %.2f" % await _card())
	print("COST %s %s %s ms: %s" % [view, _args["size"], _args.get("preset", "High"), ", ".join(said)])


## Milliseconds of the graphics card for one picture: the middle one of many, so that somebody else's window does not count.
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
