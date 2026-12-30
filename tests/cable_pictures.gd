extends SceneTree
## Pictures of the cables of a place: the back of every machine and every hole in a wall, from where somebody would look at it.
##
##   godot --audio-driver Dummy --path . --script res://tests/cable_pictures.gd -- room=saw out=C:/pictures [state=0] [views=user,back]
##       [lay=m_saw/eth0+YardSaw,m_fs/lan+m_saw/eth0] [size=3440x1440] [lamp=0.6]     lamp: a light at the eye, to see into a cupboard
##       at=x,y,z to=x,y,z    one picture from anywhere, called "free"
##
## `lay` names what is laid, as tests/cable_rooms.gd calls it. Without it the first cable of each place's own list is laid.

const Rooms := preload("res://tests/cable_rooms.gd")
const VIEWS: Dictionary[String, Dictionary] = {
	"saw": {
		"user": [Vector3(36.20, 1.42, -47.95), Vector3(37.02, 0.26, -48.03)], "back": [Vector3(36.35, 0.62, -48.10), Vector3(36.95, 0.30, -48.14)],
		"side": [Vector3(36.42, 0.75, -47.80), Vector3(37.20, 0.20, -47.95)], "sockets": [Vector3(36.62, 0.44, -48.26), Vector3(36.93, 0.36, -48.22)],
		"screen": [Vector3(36.25, 1.50, -47.30), Vector3(37.25, 1.02, -47.95)], "wall": [Vector3(36.35, 1.55, -47.70), Vector3(37.40, 1.35, -47.35)],
		"gate": [Vector3(36.55, 0.62, -47.18), Vector3(37.10, 0.16, -47.71)], "gland": [Vector3(36.95, 1.95, -47.62), Vector3(37.40, 2.33, -47.40)],
		"stand": [Vector3(35.95, 1.62, -47.60), Vector3(37.2, 0.75, -47.95)], "low": [Vector3(36.38, 0.95, -47.55), Vector3(37.02, 0.18, -47.95)],
	},
	"hut": {
		"pc": [Vector3(3.45, 1.55, -1.75), Vector3(2.90, 0.95, -2.50)], "pc_back": [Vector3(3.30, 1.25, -2.72), Vector3(2.75, 0.95, -2.68)], "pc_low": [Vector3(3.36, 0.98, -2.45), Vector3(2.75, 0.88, -2.72)],
		"behind": [Vector3(2.66, 1.62, -2.30), Vector3(2.62, 0.80, -2.78)], "strip": [Vector3(3.55, 1.45, -2.10), Vector3(3.25, 0.98, -2.80)], "scale": [Vector3(1.45, 1.35, -2.05), Vector3(1.55, 0.78, -2.72)],
		"box": [Vector3(4.05, 1.55, -1.95), Vector3(4.80, 1.38, -2.10)], "box_low": [Vector3(4.15, 0.95, -2.10), Vector3(4.80, 1.12, -2.15)], "fibre": [Vector3(4.20, 1.35, -2.75), Vector3(4.80, 1.15, -2.45)],
		"gland": [Vector3(4.35, 1.70, -2.35), Vector3(4.80, 1.93, -2.55)], "printer": [Vector3(2.75, 1.25, -0.85), Vector3(3.30, 0.72, -0.12)], "printer_side": [Vector3(4.15, 1.05, -0.55), Vector3(3.70, 0.50, -0.05)],
		"coffee": [Vector3(1.10, 1.45, -0.75), Vector3(1.35, 0.92, -0.05)], "under": [Vector3(1.95, 0.55, -1.35), Vector3(2.40, 0.25, -2.75)], "corner": [Vector3(0.75, 0.90, -1.95), Vector3(0.10, 0.05, -2.70)],
		"floor": [Vector3(0.95, 1.30, -1.10), Vector3(0.10, 0.02, -0.35)], "room": [Vector3(3.10, 1.62, -0.85), Vector3(4.60, 1.25, -2.40)],
	},
	"post": {
		"box": [Vector3(13.10, 1.10, -17.95), Vector3(13.95, 0.95, -18.0)], "low": [Vector3(13.25, 0.78, -17.60), Vector3(13.93, 0.86, -18.0)], "up": [Vector3(13.05, 1.35, -17.35), Vector3(14.0, 1.35, -17.75)],
		"stand": [Vector3(12.60, 1.07, -17.75), Vector3(14.0, 0.9, -18.0)], "left": [Vector3(13.30, 1.02, -18.70), Vector3(13.95, 0.95, -18.05)],
	},
	# The desk stands at the mirrors in state 2, at the window in state 1, at the sink in state 3.
	"office": {
		"room": [Vector3(0.55, 1.62, 1.60), Vector3(-2.0, 0.75, -0.30)], "pc_back": [Vector3(-1.72, 1.45, -1.20), Vector3(-1.95, 0.98, -0.60)], "pc_side": [Vector3(-1.30, 1.20, -1.15), Vector3(-1.85, 0.95, -0.62)],
		"behind": [Vector3(-1.95, 1.55, 0.45), Vector3(-2.0, 0.72, 0.0)], "strip": [Vector3(-1.05, 0.55, 0.55), Vector3(-1.90, 0.05, 0.05)], "boxes": [Vector3(1.05, 1.60, 1.35), Vector3(1.95, 1.02, 0.95)],
		"wall": [Vector3(1.35, 1.30, 0.60), Vector3(2.05, 1.05, 1.02)], "hood": [Vector3(1.05, 1.15, -0.95), Vector3(1.85, 0.55, -0.40)], "floor": [Vector3(0.90, 1.55, -0.55), Vector3(0.10, 0.0, 0.60)],
	},
	"clinic": {
		"desk": [Vector3(-1.30, 1.60, 0.70), Vector3(-1.75, 0.78, 1.55)], "pc_back": [Vector3(-1.72, 1.25, 1.86), Vector3(-2.05, 1.0, 1.55)], "pc_low": [Vector3(-1.62, 0.95, 1.30), Vector3(-1.90, 0.88, 1.66)],
		"under": [Vector3(-1.20, 0.62, 0.55), Vector3(-1.75, 0.20, 1.70)], "hole": [Vector3(-1.45, 1.05, 1.45), Vector3(-1.74, 0.72, 1.715)], "card": [Vector3(-1.10, 1.45, 1.30), Vector3(-0.75, 1.05, 1.70)],
		"air": [Vector3(-1.45, 1.55, 0.75), Vector3(-2.20, 1.45, 0.60)], "coffee": [Vector3(0.40, 1.25, 0.70), Vector3(0.25, 0.92, 0.05)], "tank": [Vector3(1.10, 1.10, 1.90), Vector3(2.05, 0.45, 1.15)],
	},
	"treatment": {
		"pc_back": [Vector3(0.05, 1.45, -2.75), Vector3(0.45, 1.0, -3.30)], "pc_side": [Vector3(0.62, 1.55, -2.65), Vector3(0.42, 0.85, -3.25)], "screen": [Vector3(0.30, 1.30, -3.35), Vector3(-0.10, 0.92, -3.55)],
		"trolley": [Vector3(-1.45, 1.25, -1.75), Vector3(-2.0, 0.55, -2.45)], "xray_back": [Vector3(-2.02, 1.00, -1.70), Vector3(-2.05, 0.45, -2.35)], "mains": [Vector3(-1.70, 0.55, -1.75), Vector3(-2.25, 0.20, -2.33)],
		"room": [Vector3(-0.60, 1.62, -1.20), Vector3(-0.60, 0.60, -3.40)],
	},
	"cupboard": {
		"shelf": [Vector3(1.35, 1.58, -2.52), Vector3(1.40, 1.42, -3.30)], "back": [Vector3(0.95, 1.85, -2.95), Vector3(1.30, 1.38, -3.32)], "strip": [Vector3(1.45, 1.15, -2.70), Vector3(1.55, 1.08, -3.38)],
		"holes": [Vector3(1.15, 1.05, -2.85), Vector3(0.90, 1.34, -3.34)], "right": [Vector3(1.55, 1.75, -2.80), Vector3(1.92, 1.40, -3.35)],
	},
	"garage": {
		"bench": [Vector3(-0.70, 1.62, -1.65), Vector3(-0.55, 1.0, -2.80)], "pc_back": [Vector3(-0.42, 1.35, -2.05), Vector3(-0.05, 1.08, -2.60)], "pc_low": [Vector3(-0.30, 1.05, -2.10), Vector3(-0.12, 0.98, -2.50)],
		"behind": [Vector3(-0.35, 1.45, -2.40), Vector3(-0.70, 0.95, -2.95)], "strip": [Vector3(-0.60, 1.35, -2.35), Vector3(-0.62, 1.10, -2.98)], "shelf": [Vector3(-0.95, 1.80, -2.35), Vector3(-0.60, 1.50, -2.95)],
		"pc2_back": [Vector3(0.75, 1.30, -1.05), Vector3(1.25, 0.90, -1.25)], "pc2_top": [Vector3(1.05, 1.55, -1.60), Vector3(1.30, 0.75, -1.35)], "tube": [Vector3(1.45, 1.55, -1.30), Vector3(1.75, 0.85, -1.75)],
		"table_block": [Vector3(1.15, 0.45, -1.30), Vector3(1.70, 0.05, -1.90)], "server": [Vector3(-1.05, 1.45, -0.20), Vector3(-1.72, 0.95, -0.60)], "candle": [Vector3(-1.20, 1.55, -1.50), Vector3(-1.80, 1.20, -2.05)],
	},
	"bedroom": {"lamp": [Vector3(0.55, 1.05, -0.75), Vector3(0.15, 0.35, -1.70)], "socket": [Vector3(0.75, 0.60, -1.05), Vector3(0.36, 0.22, -1.74)]},
	"school": {
		"behind_a": [Vector3(-2.95, 1.40, 2.35), Vector3(-2.35, 0.80, 2.42)], "behind_b": [Vector3(-2.85, 1.45, 0.70), Vector3(-2.25, 0.85, 0.95)], "over_b": [Vector3(-1.75, 1.60, 0.30), Vector3(-2.20, 0.80, 0.95)],
		"front_a": [Vector3(-1.10, 1.45, 1.95), Vector3(-2.00, 0.80, 2.40)], "old_desk": [Vector3(-1.45, 1.35, 0.55), Vector3(-0.60, 0.70, 0.50)], "old_front": [Vector3(0.30, 1.50, 0.40), Vector3(-0.45, 0.80, 0.10)],
		"single": [Vector3(-2.95, 1.10, -0.60), Vector3(-2.25, 0.45, -0.90)], "strips": [Vector3(-1.55, 0.85, 0.75), Vector3(-0.80, 0.03, 0.35)], "bench": [Vector3(3.10, 1.55, 0.45), Vector3(4.20, 0.80, 0.30)],
		"bench_behind": [Vector3(4.42, 1.45, 0.95), Vector3(4.30, 0.75, 0.20)], "bench_under": [Vector3(3.35, 0.60, 1.00), Vector3(4.42, 0.10, 0.80)], "cabinet": [Vector3(3.45, 1.50, -1.80), Vector3(4.30, 1.42, -2.05)],
		"cabinet_side": [Vector3(3.75, 1.35, -3.00), Vector3(4.46, 1.12, -2.55)], "switch_back": [Vector3(4.10, 1.75, -1.55), Vector3(4.42, 1.40, -1.85)], "wall_a": [Vector3(-1.75, 0.75, -2.55), Vector3(-2.30, 0.25, -3.27)],
	},
	"barn": {
		"table": [Vector3(15.40, 1.05, -17.20), Vector3(14.10, 0.80, -18.00)], "coil": [Vector3(14.80, 1.20, -17.35), Vector3(14.06, 1.00, -17.45)], "up": [Vector3(15.40, 1.30, -16.90), Vector3(14.06, 2.05, -16.40)],
		"hole": [Vector3(14.55, 2.00, -14.65), Vector3(14.05, 2.28, -14.32)], "post": [Vector3(14.60, 1.95, -15.75), Vector3(14.10, 2.08, -16.15)], "lamp": [Vector3(15.60, 1.10, -17.60), Vector3(14.70, 1.90, -18.40)],
	},
}

var _args: Dictionary[String, String] = {}
var _view: SubViewport


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	root.unfocusable = true
	root.position = Vector2i(-4000, -4000)
	var which: String = _args.get("room", "saw")
	var size: PackedStringArray = _args.get("size", "3440x1440").split("x")
	_view = SubViewport.new()
	_view.size = Vector2i(int(size[0]), int(size[1]))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var rooms := Rooms.new()
	var room: Node3D = rooms.open(which, _view)
	var camera := Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.03
	camera.far = Places.reach(Rooms.PLACE_OF.get(which, which))  # as the player's own
	var env: Environment = room.get("environment") as Environment
	if env == null and room.find_child("WorldEnvironment", true, false) != null:
		env = (room.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	camera.environment = env
	_view.add_child(camera)
	camera.current = true
	if env != null:
		GraphicsPresets.apply(_args.get("preset", "High"), env, _view)
	if room.has_method("set_day"):
		room.call("set_day", int(_args.get("day", "130")))
	var lamp := OmniLight3D.new()
	lamp.light_energy = float(_args.get("lamp", "0"))
	lamp.omni_range = 3.0
	lamp.visible = lamp.light_energy > 0.0
	lamp.light_specular = 0.2
	camera.add_child(lamp)
	var state: Array = rooms.states()[int(_args.get("state", "0"))]
	if _args.has("called"):       # by its name, or what it begins with
		for one: Array in rooms.states():
			if str(one[0]).begins_with(_args["called"].replace("_at_", " at ").replace("+", " ")):
				state = one
	(state[1] as Callable).call()
	await process_frame
	CableMath.surfaces.assign(room.get_meta("cable_surfaces", []) as Array)
	CableMath.holes.assign(room.get_meta("cable_holes", []) as Array)
	CableMath.gates.assign(room.get_meta("cable_gates", []) as Array)
	CableMath.look_round(room)
	rooms.before_laying()
	var wanted: PackedStringArray = _args.get("lay", "").split(",", false)
	for way: Dictionary in rooms.ways():
		if not wanted.has("%s|%s" % [way["kind"], way["name"]]) and not wanted.has(str(way["name"])) and not wanted.has(str(way["kind"])):
			continue
		var cable := CableView.new()
		cable.colour = MillPlay.BLACK if int(way["bare"]) >= 0 else Color("8a8f93")
		if str(way.get("plug", "")).contains("fibre"):
			cable.colour = MillPlay.YELLOW
		cable.radius = way.get("radius", CableView.RADIUS)
		cable.use_plug(way.get("plug", CableView.PLUG_SCENE))
		_view.add_child(cable)
		for end: int in 2:
			if way["bare"] == end:
				cable.run_out_of(end, way["ends"][end])
			else:
				cable.seat(end, way["ends"][end], false)
	var out: String = _args.get("out", "user://cables")
	DirAccess.make_dir_recursive_absolute(out)
	var views: Dictionary = {"free": [_point("at"), _point("to")]} if _args.has("at") else (VIEWS[which] as Dictionary)
	var names: PackedStringArray = _args.get("views", ",".join(PackedStringArray(views.keys()))).split(",")
	var first: bool = true
	for view: String in names:
		var from: Vector3 = views[view][0]
		var to: Vector3 = views[view][1]
		camera.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3(0, 0, -1))
		for i: int in (60 if first else 18):
			await process_frame
		first = false
		await RenderingServer.frame_post_draw
		_view.get_texture().get_image().save_png(out.path_join("%s_%s%s.png" % [which, view, _args.get("tag", "")]))
	print("CABLE_PICTURES_OK ", names.size())
	quit(0)


func _point(key: String) -> Vector3:
	var p: PackedStringArray = _args.get(key, "0,0,0").split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
