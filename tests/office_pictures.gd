extends SceneTree
## Pictures of the firm's premises from where a player stands. It only looks: no game, no save.
##   godot --audio-driver Dummy --path . --script res://tests/office_pictures.gd -- out=C:/pictures
## More, all optional:
##   size=1920x1080  preset=High  day=150  late  views=door,window  tag=_x  rate
##   as=salon   dressed as it was left, with the paper up (this is what you get without it)
##   as=office  the paper down, the sign, the desk, the firm's things; the mirrors fetched
##   clock=19:30 (or several, 16:10,21:00: all of them in one run)   people=gittan,micke   hood   turn=1.0 (Gittan's head, in radians)
##   desk=window|mirrors|sink  paper=on|off  mirrors=on|off  dark  lamp  mended  nobike  name=...  line=...

## name: [eyes, what is looked at]
const VIEWS: Dictionary[String, Array] = {
	"door": [Vector3(1.40, 1.62, 3.05), Vector3(-0.55, 1.05, -2.6)],
	"places": [Vector3(1.05, 1.62, 1.75), Vector3(-2.1, 1.15, 0.10)],
	"oval": [Vector3(-0.95, 1.62, 0.55), Vector3(-2.1, 1.25, 0.72)],
	"window": [Vector3(0.10, 1.62, -0.60), Vector3(-0.35, 1.30, 3.4)],
	"sign": [Vector3(-0.55, 1.62, 1.10), Vector3(-0.62, 1.52, 3.5)],
	"street": [Vector3(1.32, 1.62, 2.45), Vector3(1.52, 1.35, 4.2)],
	"gittan": [Vector3(1.02, 1.62, 2.75), Vector3(2.35, 1.40, 5.6)],
	"counter": [Vector3(0.45, 1.62, 1.70), Vector3(2.1, 1.12, 0.85)],
	"till": [Vector3(1.32, 1.55, 1.05), Vector3(1.90, 0.94, 1.02)],
	"terms": [Vector3(1.50, 1.42, 1.05), Vector3(1.76, 0.94, 1.03)],
	"letter": [Vector3(0.75, 1.62, 1.60), Vector3(2.1, 1.35, 1.60)],
	"hooks": [Vector3(0.85, 1.62, 2.05), Vector3(2.1, 1.40, 2.45)],
	"hood": [Vector3(-0.35, 1.62, -0.05), Vector3(1.70, 0.90, -0.85)],
	"mirrors": [Vector3(0.45, 1.55, -1.25), Vector3(1.95, 0.42, -2.05)],
	"basin": [Vector3(-0.45, 1.62, -1.70), Vector3(-1.25, 0.95, -3.35)],
	"back": [Vector3(0.10, 1.62, -0.60), Vector3(0.30, 1.35, -3.4)],
	"floor": [Vector3(-0.20, 1.62, 1.55), Vector3(-1.05, 0.0, 0.75)],
	"globe": [Vector3(-0.50, 1.62, -0.20), Vector3(-1.40, 2.45, -1.55)],
	"desk": [Vector3(0.25, 1.62, 0.95), Vector3(-1.75, 0.80, 0.10)],
	"deskback": [Vector3(-0.75, 1.62, 1.55), Vector3(-1.95, 0.75, 0.55)],
	"deskwindow": [Vector3(0.65, 1.62, 1.35), Vector3(-0.85, 0.85, 3.0)],
	"wallpc": [Vector3(0.10, 1.62, 0.35), Vector3(-1.00, 1.05, 3.3)],
	"wallnear": [Vector3(-0.70, 1.62, 1.30), Vector3(-2.05, 0.95, 2.75)],
	"lampshade": [Vector3(0.10, 1.62, 1.55), Vector3(-1.05, 0.90, 3.0)],
	"plait": [Vector3(1.05, 1.62, -0.25), Vector3(0.35, 1.25, 2.2)],
	"plaitfront": [Vector3(1.20, 1.55, 1.35), Vector3(0.72, 1.32, 0.62)],
	"micke": [Vector3(0.10, 1.62, 0.25), Vector3(1.75, 0.95, -0.85)],
	"mickeleft": [Vector3(0.75, 1.45, -1.55), Vector3(1.62, 0.95, -0.72)],
	"mickearm": [Vector3(0.95, 1.35, 0.20), Vector3(1.52, 0.72, -0.45)],
	"mickenear": [Vector3(0.70, 1.55, -0.10), Vector3(1.66, 1.10, -0.76)],
	"hoodunder": [Vector3(0.95, 1.30, -0.35), Vector3(1.66, 1.48, -0.74)],
	"hoodstand": [Vector3(0.75, 1.62, 0.10), Vector3(2.1, 1.20, -0.80)],
	"desksink": [Vector3(0.05, 1.62, -1.35), Vector3(1.00, 0.80, -3.1)],
}

var _args: Dictionary[String, String] = {}
var _room: OfficeRoom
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
	_room = (load("res://game/places/office.tscn") as PackedScene).instantiate() as OfficeRoom
	_view.add_child(_room)
	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.near = 0.03
	_camera.far = Places.reach("office")  # as the player's own
	_camera.environment = _room.environment
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), _room.environment, _view)
	_dress()
	var out: String = _args.get("out", "user://office")
	DirAccess.make_dir_recursive_absolute(out)
	var wanted: PackedStringArray = _args.get("views", ",".join(PackedStringArray(VIEWS.keys()))).split(",")
	_look(wanted[0])
	await _frames(70)
	var hours: PackedStringArray = _args.get("clock", "").split(",")
	for hour: String in hours:
		if hours.size() > 1:
			_at(hour)
			await _frames(60)
		await _take(wanted, out, _args.get("tag", "") + ("_" + hour.replace(":", "") if hours.size() > 1 else ""))
	print("OFFICE_PICTURES_OK ", wanted.size() * hours.size())
	quit(0)


## The light of an hour at once, whatever it was before.
func _at(hour: String) -> void:
	var parts: PackedStringArray = hour.split(":")
	_room._hour = -1.0
	_room.set_clock(int(parts[0]), int(parts[1]))


func _take(wanted: PackedStringArray, out: String, tag: String) -> void:
	for view: String in wanted:
		_look(view)
		await _frames(26)
		await RenderingServer.frame_post_draw
		if _args.has("rate"):
			await _rate(view + tag)
			continue
		_view.get_texture().get_image().save_png(out.path_join(view + tag + ".png"))


func _dress() -> void:
	var office: bool = _args.get("as", "salon") == "office"
	_room.set_day(int(_args.get("day", "150")))
	_room.set_late(_args.has("late"))
	if _args.has("clock"):
		_at(_args["clock"].get_slice(",", 0))
	_room.set_paper(_args.get("paper", "off" if office else "on") == "on")
	_room.set_mirrors(_args.get("mirrors", "off" if office else "on") == "on")
	_room.set_to_let(not office)
	_room.set_open(office)
	_room.set_furniture(office)
	_room.set_desk(_args.get("desk", "mirrors" if office else ""))
	_room.set_lights(not _args.has("dark"))
	_room.set_globe_mended(_args.has("mended"))
	_room.set_desk_lamp(_args.has("lamp"))
	_room.set_bicycle(not _args.has("nobike"))
	if office or _args.has("name"):
		_room.set_sign(_args.get("name", "Verkstan Nät & Data"), _args.get("line", "Vi kommer när det är mörkt"))
	_room.set_hood(_args.has("hood"))
	for who: String in _args.get("people", "").split(",", false):
		_bring(who)


## Whoever is in the room, where the game puts them.
func _bring(who: String) -> void:
	if who == "gittan":
		var her := GittanView.new()
		her.transform = _room.place_of("StandGittan")
		_room.add_child(her)
		if _args.has("turn"):
			var there := Node3D.new()
			var turn: float = float(_args["turn"])
			_room.add_child(there)
			there.position = her.transform * Vector3(sin(turn) * 1.2, 1.6, cos(turn) * 1.2)
			her.player = there
			her.look_at_player(true)
	elif who == "micke":
		var him := VisitorSeatedView.new()
		him.add_child((load("res://assets/models/micke.glb") as PackedScene).instantiate())
		var seat: Transform3D = _room.place_of("SeatMicke")
		seat.origin.y = 0.0
		him.transform = seat
		him.listener = _camera
		_room.add_child(him)
		him.set_blown(_args.has("hood"), true)


func _rate(view: String) -> void:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(20)
	var start: int = Time.get_ticks_usec()
	var gpu: float = 0.0
	for i: int in 150:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	print("RATE %s  %.1f pictures a second, graphics card %.2f ms" % [view, 150.0e6 / float(Time.get_ticks_usec() - start), gpu / 150.0])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _look(view: String) -> void:
	_camera.look_at_from_position(VIEWS[view][0] as Vector3, VIEWS[view][1] as Vector3, Vector3.UP)
