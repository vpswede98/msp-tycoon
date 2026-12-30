extends SceneTree
## Pictures of the sawmill from where a player stands. It only looks: no game, no save.
##   godot --audio-driver Dummy --path . --script res://tests/sawmill_pictures.gd -- out=C:/pictures
## More, all optional:
##   size=1920x1080  preset=High  day=130  views=pc,tractor  tag=_x
##   wet   just after the thunder
##   time  measures how long the graphics card takes for each view, the lowest quarter of many pictures
##   sun=shadow_bias:0.02,light_angular_distance:0.3,atlas:8192   the sun's shadow with other numbers, to compare
##   carry=Bag     what lies in Brought under that name is in the arms. With open=1 it is in the yard's light
##   air=1  the air as it is out of doors in the game, 0 as indoors (without it: as indoors)
##   wait=60  how many pictures it stands still before each: bounced light takes its time after a jump
##   through   somebody is in the middle of the curtain of strips
##   at=x,y,z to=x,y,z   one picture from anywhere, called "free"
##   rate  no pictures: how long the graphics card and the processor take for each view, in ms (the middle one and the
##         best of 150). Somebody else may be using the card, so the best is what it costs

const VIEWS: Dictionary[String, Array] = {
	"pc": [Vector3(3.45, 1.55, -1.45), Vector3(2.90, 0.98, -2.45)],
	"pc_near": [Vector3(3.22, 1.22, -1.88), Vector3(2.93, 0.92, -2.35)],
	"desk": [Vector3(1.60, 1.62, -0.75), Vector3(2.30, 0.90, -2.45)],
	"stack_near": [Vector3(3.4, 1.07, -14.6), Vector3(1.0, 0.45, -17.0)],
	"stack_end": [Vector3(6.1, 1.07, -16.6), Vector3(4.5, 0.55, -17.2)],
	"stack_two": [Vector3(1.0, 1.07, -14.0), Vector3(-1.6, 0.4, -16.2)],
	"stack_far": [Vector3(3.0, 1.07, -5.0), Vector3(0.0, 0.3, -17.0)],
	"new_wood": [Vector3(5.6, 1.07, -24.0), Vector3(2.0, 0.0, -26.4)],
	"grain": [Vector3(6.0, 0.35, -16.7), Vector3(5.35, -0.02, -17.1)],
	"tarp": [Vector3(-5.6, 1.07, -23.4), Vector3(-9.0, 0.3, -25.5)],
	"yard": [Vector3(6.0, 1.07, -6.0), Vector3(6.0, 0.4, -26.0)],
	"logs": [Vector3(-3.4, 1.07, -31.0), Vector3(-4.2, 0.0, -34.0)],
	"logs_near": [Vector3(-4.1, 1.07, -32.1), Vector3(-4.9, 0.1, -33.2)],
	"logs_back": [Vector3(-6.0, 1.07, -39.2), Vector3(-4.6, 0.0, -35.5)],
	"heap": [Vector3(21.0, 1.07, -36.0), Vector3(25.5, 0.8, -42.0)],
	"heap_near": [Vector3(22.2, 1.07, -38.2), Vector3(25.0, 0.2, -40.8)],
	"saw_mouth": [Vector3(13.4, 1.07, -41.0), Vector3(16.6, 0.4, -46.0)],
	"saw_back": [Vector3(42.0, 1.07, -52.0), Vector3(37.6, 1.4, -53.0)],
	"shed": [Vector3(11.4, 1.07, -15.6), Vector3(14.0, 0.9, -18.4)],
	"shed_corner": [Vector3(11.0, 1.07, -11.4), Vector3(14.6, 1.6, -14.4)],
	"shed_back": [Vector3(28.6, 1.07, -12.0), Vector3(26.0, 1.0, -16.5)],
	"hut": [Vector3(-3.2, 1.07, 3.4), Vector3(0.0, 0.9, 0.0)],
	"hut_near": [Vector3(6.0, 1.07, -4.2), Vector3(4.4, 0.4, -3.0)],
	"wood_pile": [Vector3(8.6, 1.07, 9.6), Vector3(8.3, 0.0, 7.4)],
	"near_tarp": [Vector3(5.95, 1.07, -16.5), Vector3(5.2, 0.55, -17.0)],
	"near_boards": [Vector3(-0.6, 0.75, -14.6), Vector3(-1.1, 0.35, -15.2)],
	"near_logs": [Vector3(-4.0, 0.75, -32.0), Vector3(-4.3, 0.3, -32.7)],
	"near_firewood": [Vector3(8.3, 0.6, 8.45), Vector3(8.35, 0.2, 7.75)],
	"near_tractor_right": [Vector3(9.35, 1.07, -27.0), Vector3(10.9, 0.55, -28.0)],
	"near_tractor_left": [Vector3(12.55, 1.07, -28.7), Vector3(11.0, 0.55, -27.9)],
	"near_tractor_back": [Vector3(12.3, 1.07, -25.3), Vector3(11.6, 0.40, -26.5)],
	"near_tractor_grab": [Vector3(9.35, 1.07, -30.9), Vector3(10.1, -0.10, -29.4)],
	"five_tarp": [Vector3(8.6, 1.07, -13.0), Vector3(4.0, 0.45, -16.9)],
	"five_boards": [Vector3(0.6, 1.07, -10.6), Vector3(-2.6, 0.45, -15.4)],
	"five_logs": [Vector3(-2.2, 1.07, -28.0), Vector3(-4.4, 0.0, -33.6)],
	"five_firewood": [Vector3(6.2, 1.07, 12.4), Vector3(8.3, 0.1, 7.6)],
	"five_tractor_front": [Vector3(8.0, 1.07, -33.4), Vector3(10.7, 0.40, -28.3)],
	"five_tractor_back": [Vector3(13.7, 1.07, -22.7), Vector3(11.3, 0.45, -27.2)],
	"five_tractor_right": [Vector3(6.6, 1.07, -24.9), Vector3(10.8, 0.40, -28.0)],
	"five_tractor_left": [Vector3(15.6, 1.07, -29.9), Vector3(10.9, 0.40, -27.9)],
	"level": [Vector3(8.6, 1.07, 9.6), Vector3(8.6, 1.07, 0.0)],
	"hall_from_yard": [Vector3(19.6, 1.07, -37.5), Vector3(17.6, 0.6, -49.0)],
	"hall_mouth": [Vector3(18.7, 1.07, -45.2), Vector3(18.2, 0.2, -50.4)],
	"hall_in": [Vector3(18.6, 1.12, -47.6), Vector3(24.5, 0.6, -52.5)],
	"hall_blade": [Vector3(19.3, 1.12, -48.3), Vector3(18.2, 0.2, -50.3)],
	"hall_desk": [Vector3(20.6, 1.12, -49.1), Vector3(20.8, 0.8, -47.0)],
	"hall_east": [Vector3(23.4, 1.12, -48.6), Vector3(35.0, 0.6, -50.2)],
	"hall_curtain": [Vector3(35.9, 1.62, -50.0), Vector3(25.0, 0.6, -52.0)],
	"hall_back": [Vector3(33.6, 1.12, -54.0), Vector3(20.0, 0.8, -53.4)],
	"hall_behind_saw": [Vector3(20.8, 1.12, -53.6), Vector3(16.0, 0.2, -50.6)],
	"hall_west": [Vector3(14.2, 1.12, -53.6), Vector3(9.0, 0.6, -49.4)],
	"hall_from_west": [Vector3(9.8, 1.12, -51.8), Vector3(24.0, 0.7, -51.6)],
	"hall_to_front": [Vector3(27.0, 1.12, -54.4), Vector3(26.0, 0.9, -47.0)],
	"hall_up": [Vector3(28.0, 1.12, -53.8), Vector3(19.0, 4.6, -51.0)],
	"front_room": [Vector3(35.85, 1.62, -47.5), Vector3(36.0, 1.0, -49.4)],
	"front_room_in": [Vector3(35.6, 1.12, -44.2), Vector3(36.0, 1.0, -48.4)],
	"rate_start": [Vector3(5.6, 1.07, 4.8), Vector3(9, 0.7, -12)],
	"rate_over_the_yard": [Vector3(6.6, 1.07, -4.2), Vector3(20, 1, -40)],
	"rate_shed": [Vector3(12.95, 1.07, -17.98), Vector3(20, 1.0, -46)],
	"rate_back": [Vector3(31, 1.07, -34), Vector3(0, 1, 0)],
	"rate_to_the_saw": [Vector3(24.0, 1.07, -33.0), Vector3(19.0, 1.0, -47.0)],
	"user_yard": [Vector3(5.9, 1.07, 1.6), Vector3(13.1, 1.7, -27.0), 24.0],
	"user_hitch": [Vector3(13.1, 1.07, -23.9), Vector3(11.9, 0.0, -26.1), 40.0],
	"hitch_low": [Vector3(12.75, 0.15, -24.6), Vector3(11.9, -0.02, -26.1), 50.0],
	"hitch_right": [Vector3(11.0, 0.3, -24.5), Vector3(11.9, 0.0, -26.0), 45.0],
	"hitch_left": [Vector3(13.5, 0.3, -25.3), Vector3(11.9, 0.0, -26.0), 45.0],
	"tractor_under": [Vector3(9.3, -0.1, -26.9), Vector3(11.3, 0.1, -27.5)],
	"tractor_under_b": [Vector3(13.2, -0.1, -28.1), Vector3(11.1, 0.2, -27.4)],
	"loader_front": [Vector3(9.0, 0.4, -31.2), Vector3(10.4, 0.2, -28.9)],
	"loader_side": [Vector3(12.3, 0.9, -30.4), Vector3(10.7, 0.4, -28.6)],
	"steps_yard": [Vector3(-0.8, 1.45, 1.0), Vector3(12.0, 1.0, -40.0)],
	"steps_saw": [Vector3(5.9, 1.07, 1.6), Vector3(18.0, 1.2, -47.0)],
	"shed_to_saw": [Vector3(12.6, 1.07, -13.0), Vector3(18.0, 1.0, -47.0)],
	"stacks_to_saw": [Vector3(-7.0, 1.07, -20.0), Vector3(17.0, 1.0, -47.0)],
	"at_the_mouth": [Vector3(18.5, 1.07, -44.6), Vector3(18.8, 0.9, -51.0)],
	"mouth_out": [Vector3(18.5, 1.12, -48.0), Vector3(11.0, 0.8, -20.0)],
	"hut_window": [Vector3(2.1, 1.62, -1.4), Vector3(9.0, 1.0, -30.0)],
	"tractor": [Vector3(9.0, 1.07, -24.6), Vector3(11.0, 0.45, -27.6)],
	"tractor_front": [Vector3(8.0, 1.07, -29.6), Vector3(10.8, 0.4, -27.8)],
	"tractor_side": [Vector3(14.2, 1.07, -30.2), Vector3(11.4, 0.4, -27.4)],
	"tractor_back": [Vector3(13.6, 1.07, -24.8), Vector3(11.3, 0.5, -27.2)],
	"tractor_near": [Vector3(10.0, 1.07, -26.3), Vector3(11.0, 0.7, -27.6)],
	"tractor_wheel": [Vector3(9.4, 0.9, -28.0), Vector3(10.2, -0.35, -28.3)],
	"tractor_seat": [Vector3(12.9, 1.07, -26.9), Vector3(11.5, 0.75, -27.0)],
	"tractor_face": [Vector3(9.3, 1.07, -28.6), Vector3(10.6, 0.55, -28.6)],
	"tractor_far": [Vector3(7.0, 1.07, -13.0), Vector3(10.6, 0.4, -27.0)],
	"car1": [Vector3(-1.05, 1.07, 5.35), Vector3(-2.3, 0.25, 7.0)],
	"car1_side": [Vector3(-0.55, 1.07, 8.0), Vector3(-2.4, 0.2, 7.7)],
	"car3": [Vector3(0.9, 1.07, 4.6), Vector3(-2.7, 0.1, 7.7)],
	"car3_back": [Vector3(-6.6, 1.07, 11.2), Vector3(-3.3, 0.1, 8.9)],
	"car20": [Vector3(8.0, 1.07, -8.0), Vector3(-2.7, 0.1, 7.7)],
	"hut1": [Vector3(0.9, 1.07, 1.5), Vector3(0.1, 0.8, 0.2)],
	"hut_steps": [Vector3(-2.3, 1.07, 3.0), Vector3(-0.8, -0.2, 0.6)],
	"hut3": [Vector3(3.6, 1.07, 3.6), Vector3(0.6, 0.6, 0.2)],
	"hut3_window": [Vector3(4.2, 1.07, -6.6), Vector3(2.1, 0.9, -3.0)],
	"hut20": [Vector3(7.0, 1.07, -20.0), Vector3(1.6, 0.7, -3.0)],
	"heap1": [Vector3(21.6, 1.07, -39.0), Vector3(24.4, -0.1, -40.6)],
	"heap3": [Vector3(20.4, 1.07, -37.2), Vector3(25.4, 0.7, -41.2)],
	"heap_side": [Vector3(31.6, 1.07, -43.6), Vector3(25.4, 1.2, -42.0)],
	"heap_pipe": [Vector3(20.6, 1.07, -43.6), Vector3(25.0, 2.4, -44.4)],
	"heap20": [Vector3(14.0, 1.07, -25.0), Vector3(24.8, 1.0, -43.0)],
	"tractor_ground": [Vector3(9.0, 0.6, -25.4), Vector3(10.6, -0.5, -27.4)],
	"tractor_shade": [Vector3(13.4, 1.07, -24.0), Vector3(11.4, -0.4, -26.4)],
	"box_shade": [Vector3(12.5, 1.07, -17.3), Vector3(14.0, 1.1, -18.1)],
	"logs1": [Vector3(-2.6, 1.07, -31.6), Vector3(-4.6, 0.0, -34.0)],
	"logs3": [Vector3(0.6, 1.07, -33.6), Vector3(-2.6, -0.1, -36.4)],
	"logs20": [Vector3(4.0, 1.07, -18.6), Vector3(-1.6, 0.0, -37.0)],
	"log_table": [Vector3(12.4, 1.07, -42.6), Vector3(16.0, 0.1, -44.6)],
	"trees": [Vector3(-9.0, 1.07, -31.0), Vector3(-30.0, 3.0, -34.0)],
	"trees_shade": [Vector3(0.0, 1.07, -36.0), Vector3(-9.0, 1.4, -60.0)],
	"trees_east": [Vector3(20.0, 1.07, -28.0), Vector3(50.0, 3.0, -26.0)],
	"ground1": [Vector3(4.0, 1.07, -8.0), Vector3(3.2, -0.5, -10.0)],
	"ground3": [Vector3(6.4, 1.07, -9.0), Vector3(2.0, -0.5, -13.5)],
	"saw_door": [Vector3(33.6, 1.07, -44.2), Vector3(36.0, 0.8, -46.8)],
	"saw_door1": [Vector3(35.9, 1.07, -45.2), Vector3(36.4, 0.8, -46.8)],
	"pegs": [Vector3(-0.55, 1.62, -0.75), Vector3(-1.40, 1.30, -1.75)],
	"fuses": [Vector3(-0.95, 1.62, -1.55), Vector3(-0.12, 1.55, -2.12)],
	"air": [Vector3(-0.80, 1.62, -1.35), Vector3(-0.75, 1.35, -2.80)],
	"wall_box": [Vector3(3.75, 1.62, -1.80), Vector3(4.75, 1.25, -2.30)],
}

var _args: Dictionary[String, String] = {}
var _room: SawmillRoom
var _view: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	_run.call_deferred()


func _run() -> void:
	root.unfocusable = true
	root.position = Vector2i(-4000, -4000)
	var size: PackedStringArray = _args.get("size", "1920x1080").split("x")
	_view = SubViewport.new()
	_view.size = Vector2i(int(size[0]), int(size[1]))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_room = (load("res://game/places/sawmill.tscn") as PackedScene).instantiate() as SawmillRoom
	_view.add_child(_room)
	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.near = 0.03
	_camera.far = Places.reach("mill")  # as the player's own
	_camera.environment = _room.environment
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), _room.environment, _view)
	_room.set_day(int(_args.get("day", "130")))
	if _args.has("wet"):
		_room.set_weather(1.0, true)
	if _args.has("air"):
		_room.set_open(float(_args["air"]))
	for pair: String in _args.get("sun", "").split(",", false):
		var key: String = pair.get_slice(":", 0)
		if key == "atlas":
			RenderingServer.directional_shadow_atlas_set_size(int(pair.get_slice(":", 1)), true)
		else:
			_room.get_node("Outside/EveningSun").set(key, float(pair.get_slice(":", 1)))
	if _args.has("through"):  # somebody is on the way through the strips
		for k: int in 40:
			_room.call("brush", Vector3(35.9, 0, -48.65 - 0.018 * k), 0.016)
	var out: String = _args.get("out", "user://sawmill")
	DirAccess.make_dir_recursive_absolute(out)
	var wanted: PackedStringArray = _args.get("views", "free" if _args.has("at") else ",".join(PackedStringArray(VIEWS.keys()))).split(",")
	_look(wanted[0])
	await _frames(60)
	if _args.has("rate"):
		await _rate(wanted)
		quit(0)
		return
	for view: String in wanted:
		_look(view)
		await _frames(int(_args.get("wait", "16")))
		await RenderingServer.frame_post_draw
		_view.get_texture().get_image().save_png(out.path_join(view + _args.get("tag", "") + ".png"))
		if _args.has("time"):
			await _measure(view)
	print("SAWMILL_PICTURES_OK ", wanted.size())
	quit(0)


func _measure(view: String) -> void:
	RenderingServer.viewport_set_measure_render_time(_view.get_viewport_rid(), true)
	await _frames(10)
	var taken: Array[float] = []
	for i: int in int(_args.get("frames", "160")):
		await process_frame
		taken.append(RenderingServer.viewport_get_measured_render_time_gpu(_view.get_viewport_rid()))
	taken.sort()
	var lowest: Array[float] = taken.slice(0, taken.size() / 4)
	var sum: float = 0.0
	for ms: float in lowest:
		sum += ms
	print("TIME %-16s %6.2f ms" % [view, sum / float(lowest.size())])


func _rate(wanted: PackedStringArray) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var it: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(it, true)
	for view: String in wanted:
		_look(view)
		await _frames(90)
		var card := PackedFloat32Array()
		var processor := PackedFloat32Array()
		for i: int in 150:
			await process_frame
			card.append(RenderingServer.viewport_get_measured_render_time_gpu(it))
			processor.append(RenderingServer.viewport_get_measured_render_time_cpu(it))
		card.sort()
		processor.sort()
		print("RATE %s card %.2f best %.2f  processor %.2f  drawn %d" % [view, card[75], card[4], processor[75], RenderingServer.viewport_get_render_info(it, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _carry() -> void:
	if not _args.has("carry"):
		return
	var thing: Node3D = _room.get_node("Brought/" + _args["carry"]) as Node3D
	var is_bag: bool = _args["carry"] == "Bag"
	thing.visible = true
	if InArms.of(thing) == null:
		InArms.take(thing, is_bag)
	InArms.of(thing).set_sky(_room.sky_light(), float(_args.get("open", "1")))
	var level := Basis(Vector3.UP, _camera.global_basis.get_euler().y)
	thing.global_transform = Transform3D(level, _camera.global_position + level * (MillPlay.BAG_OFFSET if is_bag else MillPlay.HOLD_OFFSET))


func _look(view: String) -> void:
	_turn_to(view)
	_carry()


func _turn_to(view: String) -> void:
	if view == "free":
		_camera.fov = float(_args.get("fov", "68"))
		_camera.look_at_from_position(_point("at"), _point("to"), Vector3.UP)
		return
	_camera.fov = float(VIEWS[view][2]) if VIEWS[view].size() > 2 else 68.0  # the third is for somebody who looks closer
	_camera.look_at_from_position(VIEWS[view][0] as Vector3, VIEWS[view][1] as Vector3, Vector3.UP)


func _point(key: String) -> Vector3:
	var p: PackedStringArray = _args.get(key, "0,0,0").split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
