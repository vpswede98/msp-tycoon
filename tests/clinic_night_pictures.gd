extends SceneTree
## Pictures of the clinic on the night in November, from where the player stands: Marja-Leena in the dark passage, the
## lamps in the cupboard before and after the right plug is pulled, the candle, the lamps on, and the morning.
## It only looks: no game, no save.
##   godot --audio-driver Dummy --path . --script res://tests/clinic_night_pictures.gd -- out=C:/pictures
## Every picture is made at 1920x1080 and at 3440x1440. More, all optional: size=1920x1080 (only that one)
##   preset=High  views=start,cupboard  rate (pictures a second in the cupboard)
## It fails when a lamp still blinks a tenth of a second after the plug, when the cupboard's tube is lit by its door while the
## lamps are out, when the wall flickers too much, or when the day afterwards is not what it was.

const SIZES: PackedStringArray = ["1920x1080", "3440x1440"]
## In this order: each goes on from the one before. name: [eyes, what is looked at]
const VIEWS: Dictionary[String, Array] = {
	"day_before": [Vector3(1.50, 1.62, 3.02), Vector3(1.30, 1.35, 0.0)],
	"start": [Vector3(1.50, 1.62, 3.02), Vector3(1.30, 1.35, 0.0)],
	"passage": [Vector3(1.45, 1.62, 0.55), Vector3(1.10, 1.35, -2.3)],
	"her": [Vector3(1.20, 1.58, 0.35), Vector3(1.62, 1.22, -1.30)],
	"cupboard": [Vector3(1.38, 1.62, -2.30), Vector3(1.30, 1.42, -3.20)],
	"pull_1_before": [Vector3(1.30, 1.58, -2.62), Vector3(1.20, 1.40, -3.20)],
	"pull_2_wrong": [Vector3(1.30, 1.58, -2.62), Vector3(1.20, 1.40, -3.20)],
	"wall_before": [Vector3(1.45, 1.62, 0.55), Vector3(1.10, 1.35, -2.3)],
	"pull_3_right": [Vector3(1.30, 1.58, -2.62), Vector3(1.20, 1.40, -3.20)],
	"pull_4_after": [Vector3(1.30, 1.58, -2.62), Vector3(1.20, 1.40, -3.20)],
	"wall_after": [Vector3(1.45, 1.62, 0.55), Vector3(1.10, 1.35, -2.3)],
	"reception": [Vector3(-0.42, 1.62, 0.42), Vector3(-1.45, 0.85, 1.35)],
	"note": [Vector3(-1.30, 1.22, 0.98), Vector3(-1.375, 0.74, 1.33)],
	"candle": [Vector3(0.75, 1.45, 2.75), Vector3(-1.00, 1.15, 1.87)],
	"coffee": [Vector3(-0.10, 1.55, 1.55), Vector3(0.60, 0.95, 3.40)],
	"switch": [Vector3(1.25, 1.45, 3.10), Vector3(0.98, 1.10, 3.80)],
	"lamps_on": [Vector3(1.50, 1.62, 3.02), Vector3(1.30, 1.35, 0.0)],
	"her_lamps_on": [Vector3(1.20, 1.58, 0.35), Vector3(1.62, 1.22, -1.30)],
	"dawn": [Vector3(1.10, 1.62, 1.90), Vector3(-2.3, 1.10, 2.75)],
	"day_after": [Vector3(1.50, 1.62, 3.02), Vector3(1.30, 1.35, 0.0)],
}
const CABLES: Array[Array] = [
	["k_fibre/lan", "k_router/wan", "2f5d9a"], ["k_router/lan1", "k_switch/1", "c9a227"],
	["k_switch/4", "k_panel/c1", "8a8f93"], ["k_switch/5", "k_panel/c2", "8a8f93"], ["k_switch/9", "k_panel/c3", "2f5d9a"],
	["k_panel/r1", "k_treat/eth0", "8a8f93"], ["k_panel/r2", "k_xray/eth0", "9a9c98"], ["k_panel/r3", "k_desk/1", "8a8f93"],
	["k_desk/2", "k_rec/eth0", "8a8f93"], ["k_desk/3", "k_card/eth0", "3b3d3f"], ["k_desk/5", "k_air/lan1", "c9a227"],
]
const WRONG := "k_switch/5"   ## the X-ray machine: it has nothing to do with it
const RIGHT := "k_switch/9"   ## the reception
const FLICKER_MOST := 0.10

var _args: Dictionary[String, String] = {}
var _room: ClinicRoom
var _view: SubViewport
var _camera: Camera3D
var _devices: Dictionary[String, DeviceView] = {}
var _cables: Dictionary[String, CableView] = {}
var _her: MarjaView
var _her_on_chair: MarjaView
var _failed: int = 0
var _out: String = ""
var _tag: String = ""
var _day: Color = Color.BLACK


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	_run.call_deferred()


func _run() -> void:
	root.unfocusable = true
	root.position = Vector2i(-4000, -4000)
	_out = _args.get("out", "user://clinic_night")
	DirAccess.make_dir_recursive_absolute(_out)
	var wanted: PackedStringArray = _args.get("views", ",".join(PackedStringArray(VIEWS.keys()))).split(",")
	for size: String in ([_args["size"]] if _args.has("size") else Array(SIZES)):
		_tag = "_" + size
		await _night_at(size.split("x"), wanted)
	print("CLINIC_NIGHT_PICTURES %s, %d wrong" % ["FAILED" if _failed > 0 else "OK", _failed])
	quit(1 if _failed > 0 else 0)


func _night_at(size: PackedStringArray, wanted: PackedStringArray) -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(int(size[0]), int(size[1]))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_room = (load("res://game/places/clinic.tscn") as PackedScene).instantiate() as ClinicRoom
	_view.add_child(_room)
	# As in the game: the camera has a copy, and the room is given it afterwards.
	_room.environment = _room.environment.duplicate() as Environment
	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.near = 0.03
	_camera.far = Places.reach("clinic")
	_camera.environment = _room.environment
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), _room.environment, _view)
	_room.set_day(130)
	_plug_in()
	_her = _person(false, "StandMarjaPassage")
	_her_on_chair = _person(true, "SeatMarja")
	for screen: Node in get_nodes_in_group("monitor"):
		(screen as MonitorScreen).set_powered(false, true)
	_look("day_before")
	await _frames(50)
	for view: String in VIEWS:
		await _set_up(view)
		if wanted.has(view):
			await _picture(view)
	_view.queue_free()
	_devices.clear()
	_cables.clear()
	await _frames(3)


## What has happened by the time of each picture.
func _set_up(view: String) -> void:
	_look(view)
	var night: ClinicNight = _room.night
	match view:
		"start":
			night.set_night(true)
			night.set_busy(_traffic(["1", "4", "9"]))
			_room.ajar("cupboard", 28.0, 0.0)
			_her.show_person(true)
			await _frames(45)
		"her":
			_her.look_at_player(true)
			await _seconds(1.6)
		"cupboard":
			_room.set_door("cupboard", true, true)
			_check(not _room.is_cupboard_lit(), "the tube stays dark while the lamps are out")
			await _frames(20)
			if _args.has("rate"):
				await _rate()
		"pull_1_before", "wall_before":
			if view == "wall_before":
				_room.ajar("cupboard", 28.0, 0.0)
				await _flicker_on_wall()
			await _until_blinking()
		"pull_2_wrong":
			_pull(WRONG)
			night.set_busy(_traffic(["1", "4", "9"]))
			await _seconds(0.1)
			_check(night.is_busy(), "the wrong plug changes nothing for the others")
			await _until_blinking()
		"pull_3_right":
			_room.set_door("cupboard", true, true)
			await _until_blinking()
			_pull(RIGHT)
			night.set_busy({})
			await _seconds(0.1)
			_check(not night.is_busy() and _blinking() == 0, "a tenth of a second after the right plug no lamp blinks")
		"pull_4_after":
			await _seconds(2.9)
			_check(_blinking() == 0, "nor three seconds after it")
		"wall_after":
			_room.ajar("cupboard", 28.0, 0.0)
			await _frames(12)
		"reception":
			night.set_screen(true)
			for screen: Node in get_nodes_in_group("monitor"):
				if (screen as MonitorScreen).device_id == "k_rec":
					(screen as MonitorScreen).set_powered(true, true)
			await _frames(30)
		"candle":
			_her.show_person(false)
			_her_on_chair.show_person(true)
			night.set_bag(true)
			night.set_candle(true)
			await _seconds(1.5)
		"coffee":
			_her_on_chair.look_at_player(true)
			await _seconds(1.5)
		"lamps_on":
			_her_on_chair.show_person(false)
			_her.show_person(true)
			_her.set_lamps(true)
			night.set_bag(false)
			night.set_room_lights(true)
			_room.set_door("cupboard", true, true)
			_check(_room.is_cupboard_lit(), "with the lamps on the tube is on its door again")
			await _frames(60)
		"dawn":
			_her.show_person(false)
			night.set_candle(false)
			night.set_room_lights(false)
			night.set_night(true, 1.0)
			await _frames(60)
		"day_after":
			night.set_night(false)
			_room.set_door("cupboard", false, true)
			for key: String in [WRONG, RIGHT]:
				_put_back(key)
			await _frames(70)
	await _frames(6)


func _traffic(ports: Array) -> Dictionary:
	return {"k_switch": ports, "k_desk": ["1", "2"]} if ports.has("9") else {"k_switch": ports}


func _picture(view: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = _view.get_texture().get_image()
	image.save_png(_out.path_join(view + _tag + ".png"))
	if view == "day_before":
		_day = _mean(image, Rect2(0.0, 0.0, 1.0, 1.0))
	elif view == "day_after" and _day != Color.BLACK:
		var now: Color = _mean(image, Rect2(0.0, 0.0, 1.0, 1.0))
		_check(absf(now.get_luminance() - _day.get_luminance()) < 0.012, "the day afterwards is the day before (%.3f, %.3f)" % [now.get_luminance(), _day.get_luminance()])


func _check(right: bool, what: String) -> void:
	print("  %s  %s" % ["ok   " if right else "WRONG", what])
	if not right:
		_failed += 1


## How many lamps for traffic are lit now, on all devices.
func _blinking() -> int:
	var count: int = 0
	for id: String in _devices:
		for port: String in _devices[id].get("_flash_left"):
			if float((_devices[id].get("_flash_left") as Dictionary)[port]) > 0.0:
				count += 1
	return count


func _until_blinking() -> void:
	for i: int in 200:
		await process_frame
		if (_devices["k_switch"].get("_flash_left") as Dictionary).size() >= 2:
			return


## The two ends of what the lamps throw on the wall of the passage, as the screen shows them.
func _flicker_on_wall() -> void:
	var glow: OmniLight3D = _room.get_node("Lights/SwitchGlow") as OmniLight3D
	var seen: Array[PackedFloat32Array] = []
	var stripe: SpotLight3D = _room.get_node("Lights/StripeGlow") as SpotLight3D
	_room.night.set_process(false)
	for entry: Array in [[0.45, 0.35], [1.0, 0.9]]:
		glow.light_energy = ClinicNight.GLOW * float(entry[0])
		glow.light_color = ClinicNight.glow_colour(float(entry[1]))
		stripe.light_energy = glow.light_energy * ClinicNight.STRIPE
		stripe.light_color = glow.light_color
		await _frames(10)
		await RenderingServer.frame_post_draw
		var image: Image = _view.get_texture().get_image()
		var parts := PackedFloat32Array()
		for i: int in 6:
			for j: int in 6:
				parts.append(_mean(image, Rect2(0.25 + 0.05 * i, 0.15 + 0.10 * j, 0.05, 0.10)).srgb_to_linear().get_luminance())
		seen.append(parts)
	_room.night.set_process(true)
	var most: float = 0.0
	for i: int in seen[0].size():
		most = maxf(most, absf(seen[1][i] - seen[0][i]))
	_check(most <= FLICKER_MOST and most > 0.004, "the wall flickers, and not more than it may: %.4f" % most)


func _mean(image: Image, part: Rect2) -> Color:
	var piece: Image = image.get_region(Rect2i(Vector2i(part.position * Vector2(image.get_size())), Vector2i(part.size * Vector2(image.get_size()))))
	piece.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	return piece.get_pixel(0, 0)


func _rate() -> void:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(20)
	var start: int = Time.get_ticks_usec()
	var gpu: float = 0.0
	for i: int in 150:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	print("RATE cupboard%s  %.1f pictures a second, graphics card %.2f ms" % [_tag, 150.0e6 / float(Time.get_ticks_usec() - start), gpu / 150.0])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _seconds(count: float) -> void:
	await create_timer(count).timeout


func _look(view: String) -> void:
	_camera.look_at_from_position(VIEWS[view][0] as Vector3, VIEWS[view][1] as Vector3, Vector3.UP)


func _person(sits: bool, place: String) -> MarjaView:
	var her := MarjaView.new(sits)
	her.player = _camera
	her.transform = (_room.get_node("Places/" + place) as Node3D).transform
	her.position.y = 0.0
	_room.add_child(her)
	her.show_person(false)
	return her


func _plug_in() -> void:
	CableMath.surfaces.assign(_room.get_meta("cable_surfaces", []) as Array)
	CableMath.holes.assign(_room.get_meta("cable_holes", []) as Array)
	for node: Node in _room.find_children("*", "Node3D", true, false):
		if node is DeviceView:
			_devices[(node as DeviceView).device_id] = node as DeviceView
	CableMath.look_round(_room)
	for entry: Array in CABLES:
		_connect(entry)


func _connect(entry: Array) -> void:
	var cable := CableView.new()
	cable.colour = Color(entry[2] as String)
	_view.add_child(cable)
	for end: int in 2:
		var port: PackedStringArray = (entry[end] as String).split("/")
		var device: DeviceView = _devices[port[0]]
		cable.seat(end, device.mouth(port[1]), false)
		device.set_link(port[1], true)
		_cables[entry[end] as String] = cable


func _pull(key: String) -> void:
	if not _cables.has(key):
		return
	_cables[key].queue_free()
	for entry: Array in CABLES:
		if entry[0] == key or entry[1] == key:
			for end: int in 2:
				_cables.erase(entry[end] as String)
				var port: PackedStringArray = (entry[end] as String).split("/")
				_devices[port[0]].set_link(port[1], false)


func _put_back(key: String) -> void:
	for entry: Array in CABLES:
		if (entry[0] == key or entry[1] == key) and not _cables.has(key):
			_connect(entry)
