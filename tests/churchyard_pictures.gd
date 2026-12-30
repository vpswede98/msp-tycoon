extends SceneTree
## Pictures of the churchyard on the first morning with snow, from where the player stands: from the gate, by Reijo's
## stone, and from the far end back. It puts the three candles there on the way, and looks at what the room says about them.
## It only looks: no game, no save.
##   godot --audio-driver Dummy --path . --script res://tests/churchyard_pictures.gd -- out=C:/pictures
## Every picture is made at 1920x1080 and at 3440x1440. More, all optional: size=1920x1080 (only that one)
##   preset=High  views=gate,reijo  third=iron (which grave gets the last candle)  rate

const SIZES: PackedStringArray = ["1920x1080", "3440x1440"]
## In this order. name: [eyes, what is looked at]
const VIEWS: Dictionary[String, Array] = {
	"gate": [Vector3(-0.35, 1.62, 1.70), Vector3(-0.05, 1.05, -6.0)],
	"gate_right": [Vector3(-0.35, 1.62, 1.70), Vector3(2.70, 1.00, -4.0)],
	"leaf": [Vector3(0.10, 1.62, 1.35), Vector3(-0.85, 0.60, -0.35)],
	"path": [Vector3(0.0, 1.62, -2.0), Vector3(-1.6, 0.75, -7.0)],
	"her": [Vector3(1.35, 1.60, -3.05), Vector3(2.85, 0.85, -4.25)],
	"reijo": [Vector3(2.05, 1.60, -3.75), Vector3(3.02, 0.12, -4.75)],
	"candle": [Vector3(2.25, 0.75, -4.05), Vector3(3.00, 0.08, -4.60)],
	"low": [Vector3(-1.10, 1.60, -1.45), Vector3(-1.85, 0.10, -2.55)],
	"iron": [Vector3(-2.90, 1.60, -3.45), Vector3(-3.95, 0.45, -4.70)],
	"number": [Vector3(-1.40, 1.60, -8.10), Vector3(-2.05, 0.25, -9.20)],
	"leaning": [Vector3(3.10, 1.60, -10.90), Vector3(4.20, 0.45, -12.10)],
	"back": [Vector3(0.85, 1.62, -12.0), Vector3(-0.20, 1.00, 0.0)],
	"third": [Vector3(-2.90, 1.60, -3.45), Vector3(-3.95, 0.45, -4.70)],
}

var _args: Dictionary[String, String] = {}
var _room: ChurchyardRoom
var _view: SubViewport
var _camera: Camera3D
var _her: MarjaView
var _failed: int = 0
var _out: String = ""
var _tag: String = ""
var _pushed: int = 0
var _stood: PackedStringArray = PackedStringArray()
var _finished: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	_run.call_deferred()


func _run() -> void:
	root.unfocusable = true
	root.position = Vector2i(-4000, -4000)
	_out = _args.get("out", "user://churchyard")
	DirAccess.make_dir_recursive_absolute(_out)
	var wanted: PackedStringArray = _args.get("views", ",".join(PackedStringArray(VIEWS.keys()))).split(",")
	for size: String in ([_args["size"]] if _args.has("size") else Array(SIZES)):
		_tag = "_" + size
		await _morning_at(size.split("x"), wanted)
	print("CHURCHYARD_PICTURES %s, %d wrong" % ["FAILED" if _failed > 0 else "OK", _failed])
	quit(1 if _failed > 0 else 0)


func _morning_at(size: PackedStringArray, wanted: PackedStringArray) -> void:
	_pushed = 0
	_finished = 0
	_stood.clear()
	_view = SubViewport.new()
	_view.size = Vector2i(int(size[0]), int(size[1]))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_room = (load("res://game/places/churchyard.tscn") as PackedScene).instantiate() as ChurchyardRoom
	_view.add_child(_room)
	_room.environment = _room.environment.duplicate() as Environment
	_room.gate_moved.connect(func(_open: bool) -> void: _pushed += 1)
	_room.candle_put.connect(func(spot: String) -> void: _stood.append(spot))
	_room.finished.connect(func() -> void: _finished += 1)
	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.near = 0.03
	_camera.far = maxf(Places.reach("churchyard"), 90.0)
	_camera.environment = _room.environment
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), _room.environment, _view)
	_her = MarjaView.new()
	_her.player = _camera
	_her.transform = (_room.get_node("Places/StandMarja") as Node3D).transform
	_her.set_lamps(true)
	_room.add_child(_her)
	_look("gate")
	await _frames(60)
	for view: String in VIEWS:
		_look(view)
		await _set_up(view)
		await _frames(24)
		if wanted.has(view):
			await RenderingServer.frame_post_draw
			_view.get_texture().get_image().save_png(_out.path_join(view + _tag + ".png"))
			if _args.has("rate"):
				await _rate(view)
	_view.queue_free()
	await _frames(3)


func _set_up(view: String) -> void:
	var third: String = _args.get("third", "iron")
	match view:
		"gate":
			_check(_room.spots().is_empty() and not _room.put_candle(third), "the third candle has to wait for hers")
		"her":
			_look_from(Vector3(-0.35, 1.62, 0.0), Vector3(-0.2, 1.4, -5.0))
			await _frames(3)
			_check(_pushed == 1, "the leaf is pushed once on the way in")
			_look(view)
			_check(_room.put_candle("reijo_1") and not _room.put_candle("reijo_1"), "one candle in one place")
			await create_timer(1.7).timeout
			_check(_room.spots().is_empty(), "one of hers is not enough")
			_check(_room.put_candle("reijo_2"), "her second")
			await create_timer(1.7).timeout
			_check(_stood == PackedStringArray(["reijo_1", "reijo_2"]) and _room.spots() == ChurchyardRoom.OPEN, "then four graves are open")
		"third":
			_check(_room.put_candle(third) and _room.spots().is_empty(), "the third, and then no more")
			await create_timer(1.7).timeout
			_check(_stood.has(third) and _finished == 0, "it is looked at for a while")
	if view == "third":
		_finish_check.call_deferred()
		await create_timer(4.2).timeout
		_check(_finished == 1, "and then it is over, once")


func _finish_check() -> void:
	for spot: String in ChurchyardRoom.OPEN:
		_check(not (_room.get_node("Places/%s/UseGrave" % spot) as Interactable).enabled, "nothing more to click at " + spot)


func _check(right: bool, what: String) -> void:
	print("  %s  %s" % ["ok   " if right else "WRONG", what])
	if not right:
		_failed += 1


func _rate(view: String) -> void:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(20)
	var start: int = Time.get_ticks_usec()
	var gpu: float = 0.0
	for i: int in 100:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	print("RATE %s%s  %.1f pictures a second, graphics card %.2f ms" % [view, _tag, 100.0e6 / float(Time.get_ticks_usec() - start), gpu / 100.0])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _look(view: String) -> void:
	_look_from(VIEWS[view][0] as Vector3, VIEWS[view][1] as Vector3)


func _look_from(from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to, Vector3.UP)
