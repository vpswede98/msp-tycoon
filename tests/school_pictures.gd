extends SceneTree
## Pictures of the school's computer room from where a player stands. It only looks: no game, no save.
##   godot --audio-driver Dummy --path . --script res://tests/school_pictures.gd -- out=C:/pictures
## More, all optional:
##   size=1920x1080  preset=High  time=morning|evening  views=door,row  tag=_x  rate  nobody
##   day=299  the day of the story   clock=16:30   night=277  the day the night at the clinic was done, for the first snow
##   live=7  the real screen at that PC   open  the door
##   place=clinic  measures the clinic instead, to compare: with rate, view "clinic"

## name: [eyes, what is looked at]
const VIEWS: Dictionary[String, Array] = {
	"door": [Vector3(-3.05, 1.62, -2.75), Vector3(0.90, 0.75, 1.10)],
	"room": [Vector3(-3.85, 1.62, -0.95), Vector3(1.60, 0.72, 0.75)],
	"back": [Vector3(3.10, 1.62, -1.75), Vector3(-2.60, 0.80, 0.85)],
	"gap": [Vector3(0.42, 1.55, 0.95), Vector3(-0.85, 0.95, 2.30)],
	"pupil": [Vector3(0.95, 1.50, 1.05), Vector3(-0.45, 0.95, 2.25)],
	"pupilside": [Vector3(0.10, 1.35, 0.90), Vector3(0.12, 0.85, 2.40)],
	"rowa": [Vector3(-1.20, 1.60, -0.55), Vector3(-2.15, 0.80, 1.20)],
	"rowb": [Vector3(0.38, 1.60, -0.30), Vector3(-0.60, 0.78, 0.95)],
	"rowc": [Vector3(2.10, 1.60, -0.75), Vector3(1.10, 0.80, 0.75)],
	"behind": [Vector3(-1.20, 1.55, -0.75), Vector3(-0.72, 0.70, 0.75)],
	"bench": [Vector3(2.75, 1.60, -0.30), Vector3(4.20, 0.95, 1.40)],
	"pc": [Vector3(0.36, 1.30, 0.75), Vector3(-0.50, 0.88, 0.78)],
	"seven": [Vector3(2.02, 1.35, 0.35), Vector3(1.15, 0.90, 0.50)],
	"cabinet": [Vector3(3.35, 1.60, -1.55), Vector3(4.40, 1.45, -2.10)],
	"cabinetclose": [Vector3(3.72, 1.58, -2.02), Vector3(4.40, 1.50, -2.02)],
	"line": [Vector3(3.80, 1.58, -2.25), Vector3(4.50, 1.45, -2.55)],
	"rules": [Vector3(-1.35, 1.58, -2.20), Vector3(-1.35, 1.52, -3.30)],
	"map": [Vector3(2.60, 1.62, 1.20), Vector3(4.50, 1.85, 1.22)],
	"board": [Vector3(-1.10, 1.62, -0.35), Vector3(-4.50, 1.45, -0.20)],
	"desk": [Vector3(-2.55, 1.62, 0.55), Vector3(-3.45, 0.72, 1.45)],
	"window": [Vector3(1.90, 1.62, 0.90), Vector3(2.75, 1.45, 3.60)],
	"yard": [Vector3(-0.55, 1.62, 2.55), Vector3(-1.20, 1.20, 9.0)],
	"corridor": [Vector3(-3.10, 1.62, -1.75), Vector3(-3.12, 1.45, -5.60)],
	"agneta": [Vector3(-1.60, 1.60, -2.05), Vector3(-0.20, 1.22, -2.50)],
	"agnetacabinet": [Vector3(2.55, 1.60, -2.05), Vector3(3.80, 1.20, -1.30)],
	"dooropen": [Vector3(-2.10, 1.62, -1.70), Vector3(-3.60, 1.20, -4.20)],
	"floor": [Vector3(-1.20, 1.62, -1.60), Vector3(-1.45, 0.0, -0.10)],
	"moa": [Vector3(-0.75, 1.55, 1.05), Vector3(-1.45, 0.90, 2.20)],
	"faces": [Vector3(-3.0, 1.62, 1.9), Vector3(-1.3, 0.95, 2.05)],
	"sara": [Vector3(2.75, 1.55, 1.25), Vector3(1.75, 0.90, 2.10)],
	"josef": [Vector3(2.75, 1.55, -1.05), Vector3(1.75, 0.85, -0.25)],
	"erik": [Vector3(2.35, 1.55, 1.00), Vector3(3.45, 0.90, 1.90)],
	"teacher": [Vector3(-2.35, 1.60, -0.75), Vector3(-3.92, 1.15, 0.18)],
	"ceiling": [Vector3(-1.20, 1.55, -2.40), Vector3(0.60, 2.60, 0.60)],
}

var _args: Dictionary[String, String] = {}
var _room: Node3D
var _view: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	_run.call_deferred()


func _run() -> void:
	var size: PackedStringArray = _args.get("size", "1920x1080").split("x")
	_view = SubViewport.new()
	_view.size = Vector2i(int(size[0]), int(size[1]))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var clinic: bool = _args.get("place", "school") == "clinic"
	_room = (load("res://game/places/%s.tscn" % ("clinic" if clinic else "school")) as PackedScene).instantiate() as Node3D
	_view.add_child(_room)
	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.near = 0.03
	_camera.far = Places.reach("clinic" if clinic else "school")  # as the player's own
	var light: Environment = _room.get("environment") as Environment if _room.get("environment") != null else _room.get_meta("environment") as Environment
	_camera.environment = light
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), light, _view)
	if clinic:
		await _frames(90)
		var start := _room.find_child("Start", true, false) as Node3D
		if start == null:
			start = _room.find_child("Start", true, false) as Node3D
		_camera.global_transform = start.global_transform
		_camera.position.y = 1.62
		await _rate("clinic")
		quit(0)
		return
	(_room as SchoolRoom).set_time(_args.get("time", "morning"))
	SeasonLight.follow({"care": {"done": {"night": int(_args["night"])} if _args.has("night") else {}}})
	var clock: PackedStringArray = _args.get("clock", "10:02" if _args.get("time", "morning") == "morning" else "16:30").split(":")
	(_room as SchoolRoom).set_clock(int(clock[0]), int(clock[1]))
	(_room as SchoolRoom).set_day(int(_args.get("day", "221")))
	if not _args.has("nobody"):
		_people()
	if _args.has("live"):
		# The real screen in, out and in again, as when somebody sits down, gets up and sits down.
		var id: String = "s_pc%02d" % int(_args["live"])
		(_room as SchoolRoom).live_screen(id)
		await _frames(4)
		(_room as SchoolRoom).rest_screen(id)
		await _frames(4)
		var monitor: MonitorScreen = (_room as SchoolRoom).live_screen(id)
		print("LIVE %s %s, picture %.2f wide to 1 high" % [id, monitor.screen.host_name, monitor.screen_aspect()])
	if _args.has("open"):
		(_room as SchoolRoom).set_door(true, true)
	var out: String = _args.get("out", "user://school")
	DirAccess.make_dir_recursive_absolute(out)
	var wanted: PackedStringArray = _args.get("views", ",".join(PackedStringArray(VIEWS.keys()))).split(",")
	_look(wanted[0])
	await _frames(80)
	for view: String in wanted:
		_look(view)
		await _frames(26)
		await RenderingServer.frame_post_draw
		if _args.has("rate"):
			await _rate(view)
			continue
		_view.get_texture().get_image().save_png(out.path_join(view + _args.get("tag", "") + ".png"))
	print("SCHOOL_PICTURES_OK ", wanted.size())
	quit(0)


func _people() -> void:
	var agneta := AgnetaView.new()
	agneta.transform = (_room as SchoolRoom).place_of("StandAgneta" if not _args.has("cabinet") else "StandAgnetaCabinet")
	agneta.player = _camera
	_room.add_child(agneta)
	if _args.get("time", "morning") == "morning":
		for number: int in SchoolRoom.PUPILS:
			if _args.has("one") and number != 12:       # as it was before the class came, to compare
				continue
			var called: String = str(SchoolRoom.PUPILS[number][0])
			var pupil: PupilView = PupilView.new()
			if called != "pupil":
				pupil = ClassmateView.new()
				(pupil as ClassmateView).named = called
			pupil.transform = (_room as SchoolRoom).seat_of(number)
			pupil.player = _camera
			_room.add_child(pupil)
			if _args.get("aside", "").split(",").has(str(number)):
				(_room as SchoolRoom).set_aside(number, true, pupil)
		if _args.has("one"):
			return
		var teacher := TeacherView.new()
		teacher.transform = (_room as SchoolRoom).place_of("StandTeacher")
		teacher.player = _camera
		_room.add_child(teacher)


func _rate(view: String) -> void:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(20)
	var start: int = Time.get_ticks_usec()
	var gpu: float = 0.0
	var cpu: float = 0.0
	for i: int in 150:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	print("RATE %s  %.1f pictures a second, graphics card %.2f ms, processor %.2f ms, %d draws, %d triangles" % [view, 150.0e6 / float(Time.get_ticks_usec() - start), gpu / 150.0, cpu / 150.0,
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _look(view: String) -> void:
	_camera.look_at_from_position(VIEWS[view][0] as Vector3, VIEWS[view][1] as Vector3, Vector3.UP)
