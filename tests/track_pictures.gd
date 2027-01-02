extends SceneTree
## Pictures of the race track from where a player stands. It only looks: no game, no save. The window is outside the screens.
##   godot --audio-driver Dummy --path . --script res://tests/track_pictures.gd -- <folder> <size>
## More, all optional: preset=High  views=a,b  light=fog,day,evening (each view in each light)  tag=x (put after the name)
##   rate (what each view costs)  cost (what each thing costs of the graphics card, one switched off at a time)
##   full (eight cars and twenty-seven people: what stands there on the day)  race (and the rope up, the cars out on the track)  torn  open (the hut's door)
##   look=x,y,z,x,y,z,fov;... (from where to where, as own1, own2 ..; a height under 0.01 is measured from the ground)

const VIEWS: Dictionary[String, Array] = {
	"road": [Vector3(30.5, 1.62, 20.4), Vector3(6.0, 1.0, -8.0), 72.0],
	"caravan": [Vector3(22.4, 1.62, 2.2), Vector3(6.0, 0.2, -14.0), 72.0],
	"corner": [Vector3(29.6, 1.62, -0.6), Vector3(41.0, -0.4, -24.0), 72.0],
	"finish": [Vector3(4.3, 1.62, -6.75), Vector3(-26.0, 0.6, -18.0), 72.0],
	"track": [Vector3(20.0, 1.62, -15.6), Vector3(-20.0, 0.8, -15.6), 72.0],
	"crossing": [Vector3(15.4, 1.62, 0.6), Vector3(6.0, -0.7, -5.2), 66.0],
	"pipe": [Vector3(13.6, 1.62, -2.4), Vector3(10.9, -0.7, -4.85), 58.0],
	"kiosk": [Vector3(-15.2, 1.62, -1.6), Vector3(-44.0, 2.6, 17.0), 72.0],
	"hut": [Vector3(-46.5, 1.62, 15.5), Vector3(-56.0, 4.1, 25.0), 66.0],
	"heap": [Vector3(-50.4, 1.62, 30.0), Vector3(-58.0, 4.0, 31.4), 66.0],
	"hut_over": [Vector3(-54.3, 1.62, 22.2), Vector3(10.0, 0.0, -20.0), 72.0],
	"inside": [Vector3(-53.75, 1.62, 24.45), Vector3(-56.6, 4.5, 27.6), 74.0],
	"router": [Vector3(-54.45, 1.62, 26.75), Vector3(-54.30, 4.70, 27.98), 62.0],
	"inside_back": [Vector3(-53.5, 1.62, 27.3), Vector3(-57.6, 4.3, 24.4), 74.0],
	"infield": [Vector3(2.0, 1.62, -30.0), Vector3(-30.0, 3.0, -76.0), 72.0],
	"wall": [Vector3(44.0, 1.62, -42.0), Vector3(70.0, 4.0, -60.0), 72.0],
	"ground": [Vector3(-36.0, 1.0, -13.2), Vector3(-46.0, -0.1, -18.2), 60.0],
}
## Seen from the things that stand there: [the place, from where, to where, how wide], in the thing's own metres.
const NEAR: Dictionary[String, Array] = {
	"caravan_door": ["CaravanSpot", Vector3(-1.7, 1.62, 4.2), Vector3(-0.3, 1.0, 0.5), 62.0],
	"caravan_in": ["CaravanSpot", Vector3(-1.0, 1.95, 0.45), Vector3(1.2, 1.1, -0.3), 78.0],
	"kiosk_front": ["KioskSpot", Vector3(0.6, 1.62, 3.4), Vector3(0, 1.0, 0), 62.0],
	"horsebox_back": ["HorseBoxSpot", Vector3(0.3, 1.62, 5.2), Vector3(0, 1.2, 1.0), 58.0],
	"horsebox_in": ["HorseBoxSpot", Vector3(0.55, 1.95, -0.60), Vector3(-0.2, 1.1, -1.2), 80.0],
	"time_box": ["BoxFinish", Vector3(0.9, 1.62, 1.7), Vector3(-0.15, 0.85, 0), 58.0],
	"time_back": ["BoxFinish", Vector3(0.35, 1.50, -1.35), Vector3(-0.25, 0.15, -0.25), 66.0],
	"eye_wires": ["BoxFinish", Vector3(0.2, 1.62, -0.75), Vector3(-1.6, 0.0, -1.9), 70.0],
	"far_eye": ["FinishB", Vector3(1.0, 1.62, 2.4), Vector3(0.25, 0.15, 0.1), 58.0],
}
const INSIDE: PackedStringArray = ["inside", "router", "inside_back"]

var _args: Dictionary[String, String] = {}
var _room: TrackRoom
var _view: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	var plain: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		if parts.size() > 1 or arg in ["rate", "cost", "full", "race", "torn", "open"]:
			_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
		else:
			plain.append(arg)
	_args["out"] = plain[0] if plain.size() > 0 else "user://track"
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
	var began: int = Time.get_ticks_msec()
	var scene: PackedScene = load("res://game/places/track.tscn") as PackedScene
	var loaded: int = Time.get_ticks_msec()
	_room = scene.instantiate() as TrackRoom
	_view.add_child(_room)
	print("TRACK loaded in %d ms, made in %d ms" % [loaded - began, Time.get_ticks_msec() - loaded])
	_camera = Camera3D.new()
	_camera.near = 0.03
	_camera.far = Places.reach(RaceDay.SITE)  # as the player's own
	_camera.environment = _room.environment
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), _room.environment, _view)
	_room.set_door("hut", _args.has("open"), true)
	_room.set_racing(_args.has("race"))
	_room.break_rope(_args.has("torn"))
	if _args.has("full") or _args.has("race"):
		_fill()
	var views: PackedStringArray = _args.get("views", "" if _args.has("look") else ",".join(PackedStringArray(VIEWS.keys() + NEAR.keys()))).split(",", false)
	for i: int in _args.get("look", "").split(";", false).size():
		views.append("own%d" % (i + 1))
	var lights: PackedStringArray = _args.get("light", "day").split(",")
	var first: bool = true
	for light: String in lights:
		_room.light = light
		for view: String in views:
			_set_up(view)
			await _frames(40 if first else 16)
			first = false
			if _args.has("rate"):
				await _rate(view + " " + light)
			if _args.has("cost"):
				await _cost(view + " " + light)
			await RenderingServer.frame_post_draw
			var picture: Image = _view.get_texture().get_image()
			picture.save_jpg(_args["out"].path_join("%s_%s%s.jpg" % [view, light, _args.get("tag", "")]), 0.90)
	print("TRACK_PICTURES OK %d" % (views.size() * lights.size()))
	quit(0)


func _set_up(view: String) -> void:
	var entry: Array = []
	var from := Vector3.ZERO
	if view.begins_with("own"):
		var n: PackedFloat64Array = _args["look"].split(";", false)[int(view.trim_prefix("own")) - 1].split_floats(",")
		entry = [Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6]]
	elif NEAR.has(view):
		var place: Transform3D = _room.spot(NEAR[view][0] as String).global_transform
		_camera.fov = float(NEAR[view][3])
		_camera.look_at_from_position(place * (NEAR[view][1] as Vector3), place * (NEAR[view][2] as Vector3), Vector3.UP)
		return
	else:
		entry = VIEWS[view]
	from = entry[0] as Vector3
	# The eyes are so far over the ground that one stands on.
	from.y += _room.floor_at(from)
	_camera.fov = float(entry[2])
	_camera.look_at_from_position(from, entry[1] as Vector3, Vector3.UP)
	if view in INSIDE:
		_room.set_door("hut", view == "inside_back" or _args.has("open"), true)


## Who stands there on the day. The things are in the scene, and in a race the cars go to where they would be.
func _fill() -> void:
	for i: int in 27:
		var who: String = ("Crowd%02d" % (i + 1)) if i < 20 else (["Micke", "Jocke", "Rolf", "Lasse", "Bengan", "Zeb", "Gittan"] as Array)[i - 20]
		var body: Node3D = (load("res://assets/models/auction_crowd_%d.glb" % (i % 8 + 1)) as PackedScene).instantiate() as Node3D
		_room.spot(who).add_child(body)
	if not _args.has("race"):
		return
	for i: int in 8:
		var place: Marker3D = _room.spot("Car%d" % (i + 1))
		place.global_transform = _room.track_at(_room.round_length() - 70.0 - 9.0 * i, [0.6, -1.2, 1.4, 0.0, -1.8, 1.0, -0.6, 1.8][i])
		(place.get_node("Model") as RaceCar).jump()


func _rate(view: String) -> void:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(16)
	var start: int = Time.get_ticks_usec()
	var gpu := PackedFloat32Array()
	var cpu: float = 0.0
	for i: int in 90:
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	var rate: float = 90.0e6 / float(Time.get_ticks_usec() - start)
	gpu.sort()
	var seen: Array[int] = []
	for of: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		seen.append(RenderingServer.viewport_get_render_info(viewport, of, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
		seen.append(RenderingServer.viewport_get_render_info(viewport, of, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	print("RATE %s %s %s  %.1f pictures a second, graphics card %.2f ms (middle), %.2f at its best, processor %.2f ms, %d triangles in %d draws, shadows %d in %d" % [view, _args["size"], _args.get("preset", "High"), rate, gpu[45], gpu[9], cpu / 90.0, seen[0], seen[1], seen[2], seen[3]])


## The same picture again and again, each time without one thing. What it is quicker by is what that thing costs.
func _cost(view: String) -> void:
	var env: Environment = _camera.environment
	var all: float = await _card()
	var said: PackedStringArray = ["all %.2f" % all]
	for effect: String in ["ssil_enabled", "ssao_enabled", "glow_enabled", "fog_enabled"]:
		if not env.get(effect):
			continue
		env.set(effect, false)
		said.append("%s %.2f" % [effect.trim_suffix("_enabled"), all - await _card()])
		env.set(effect, true)
	var sun := _room.get_node("Lights/Sun") as DirectionalLight3D
	if sun.shadow_enabled:
		sun.shadow_enabled = false
		said.append("sun's shadows %.2f" % (all - await _card()))
		sun.shadow_enabled = true
	for path: String in ["Ground", "Water", "Woods", "Small", "Fence", "Hut", "Places", "Wires", "Lights/HutAir"]:
		var node := _room.get_node(path) as Node3D
		node.visible = false
		said.append("%s %.2f" % [path.get_file(), all - await _card()])
		node.visible = true
	said.append("again %.2f" % await _card())
	print("COST %s %s %s ms: %s" % [view, _args["size"], _args.get("preset", "High"), ", ".join(said)])


## Milliseconds of the graphics card for one picture: the quicker ones of many, so that somebody else's window does not count.
func _card() -> float:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(10)
	var times := PackedFloat32Array()
	for i: int in 30:
		await process_frame
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	times.sort()
	return times[9]


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
