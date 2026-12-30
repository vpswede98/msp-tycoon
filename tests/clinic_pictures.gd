extends SceneTree
## Pictures of the clinic from where a player stands, with the cables of the first evening in.
## It only looks: no game, no save.
##   godot --audio-driver Dummy --path . --script res://tests/clinic_pictures.gd -- out=C:/pictures
## More, all optional: size=1920x1080  preset=High  day=95  views=entrance,desk  shut  rate  live
##   shelf=both new|changed|attic|everything   what stands in the cupboard, each with its own cables
##   people  Birgitta at her desk, looking at whoever takes the picture.
##   shut  leaves the doors shut.  rate  measures pictures a second.  live  takes no time to settle.

const RoomScript := preload("res://game/places/clinic_room.gd")
## name: [eyes, what is looked at]
const VIEWS: Dictionary[String, Array] = {
	"entrance": [Vector3(1.62, 1.62, 3.30), Vector3(0.55, 1.15, 0.0)],
	"start": [Vector3(1.50, 1.62, 3.02), Vector3(1.30, 1.35, 0.0)],
	"waiting": [Vector3(0.95, 1.62, 0.25), Vector3(-0.90, 0.95, 3.6)],
	"window": [Vector3(1.10, 1.62, 1.90), Vector3(-2.3, 1.10, 2.75)],
	"birgitta": [Vector3(-0.05, 1.62, 2.55), Vector3(-1.30, 1.10, 0.95)],
	"glasses": [Vector3(-0.75, 1.50, 1.75), Vector3(-1.37, 1.15, 0.85)],
	"strip": [Vector3(-0.55, 1.55, 2.60), Vector3(-2.3, 1.12, 2.90)],
	"aquarium": [Vector3(0.55, 1.45, 1.75), Vector3(2.1, 0.85, 1.36)],
	"tank": [Vector3(1.28, 1.10, 1.42), Vector3(2.05, 0.95, 1.34)],
	"desk": [Vector3(-0.62, 1.62, 2.72), Vector3(-1.45, 0.98, 1.0)],
	"behind": [Vector3(-0.42, 1.62, 0.42), Vector3(-1.95, 0.78, 1.25)],
	"cabinet": [Vector3(-1.30, 1.62, 0.98), Vector3(-2.02, 1.32, 0.40)],
	"w4": [Vector3(-1.72, 1.52, 0.85), Vector3(-1.98, 1.33, 0.46)],
	"under": [Vector3(-1.12, 0.80, 0.62), Vector3(-1.72, 0.10, 1.62)],
	"s8": [Vector3(-1.40, 0.62, 1.20), Vector3(-1.53, 0.02, 1.60)],
	"card": [Vector3(-0.62, 1.55, 2.22), Vector3(-0.70, 1.13, 1.80)],
	"socket4": [Vector3(-1.25, 0.95, 0.72), Vector3(-1.66, 0.30, 0.02)],
	"socket5": [Vector3(1.75, 1.25, 0.45), Vector3(2.27, 0.32, 1.09)],
	"passage": [Vector3(1.52, 1.62, 0.55), Vector3(1.40, 1.25, -2.4)],
	"cupboard": [Vector3(1.38, 1.62, -2.30), Vector3(1.40, 1.42, -3.40)],
	"shelf": [Vector3(1.32, 1.55, -2.62), Vector3(1.34, 1.44, -3.30)],
	"front": [Vector3(1.42, 1.46, -2.52), Vector3(1.42, 1.42, -3.10)],
	"side": [Vector3(1.90, 1.60, -2.70), Vector3(1.50, 1.42, -3.15)],
	"left": [Vector3(0.98, 1.58, -2.72), Vector3(1.30, 1.42, -3.15)],
	"low": [Vector3(1.40, 1.55, -2.10), Vector3(1.38, 0.45, -3.10)],
	"list": [Vector3(1.22, 1.58, -2.02), Vector3(1.76, 1.48, -2.02)],
	"treatment": [Vector3(0.62, 1.62, -1.32), Vector3(-1.05, 1.0, -2.55)],
	"worktop": [Vector3(-0.28, 1.62, -2.35), Vector3(0.02, 1.05, -3.60)],
	"treatpc": [Vector3(0.40, 1.50, -2.60), Vector3(0.40, 1.08, -3.50)],
	"xray": [Vector3(-1.30, 1.45, -3.00), Vector3(-1.95, 0.72, -2.64)],
	"xrayback": [Vector3(-1.72, 1.35, -1.78), Vector3(-2.02, 0.50, -2.60)],
	"head": [Vector3(-0.85, 1.62, -2.62), Vector3(0.55, 1.50, -2.40)],
	"chair": [Vector3(-0.10, 1.62, -3.00), Vector3(-1.05, 0.70, -1.30)],
	"ceiling": [Vector3(-1.02, 0.95, -2.18), Vector3(-1.00, 2.5, -2.00)],
	"door": [Vector3(0.30, 1.62, 1.10), Vector3(1.60, 1.15, 3.80)],
	"back": [Vector3(1.40, 1.62, -2.05), Vector3(0.90, 1.10, 2.5)],
}
## The cables of the first evening. [from, to, colour]
const CABLES: Array[Array] = [
	["k_fibre/lan", "k_router/wan", "2f5d9a"], ["k_router/lan1", "k_switch/1", "c9a227"],
	["k_switch/4", "k_panel/c1", "8a8f93"], ["k_switch/5", "k_panel/c2", "8a8f93"], ["k_switch/9", "k_panel/c3", "2f5d9a"],
	["k_panel/r1", "k_treat/eth0", "8a8f93"], ["k_panel/r2", "k_xray/eth0", "9a9c98"], ["k_panel/r3", "k_desk/1", "8a8f93"],
	["k_desk/2", "k_rec/eth0", "8a8f93"], ["k_desk/3", "k_card/eth0", "3b3d3f"], ["k_desk/5", "k_air/lan1", "c9a227"],
]
## What else can stand on the shelf: [the newer model in the same place, what stands on top, the attic's router is
## this much higher, the cables].
const SHELVES: Dictionary[String, Array] = {
	"both new": [{}, ["k_s24v", "k_r8"], 0.0, [["k_fibre/lan", "k_r8/wan", "2f5d9a"], ["k_r8/lan1", "k_s24v/24", "c9a227"], ["k_s24v/21", "k_panel/c3", "2f5d9a"],
		["k_switch/4", "k_panel/c1", "8a8f93"], ["k_switch/5", "k_panel/c2", "8a8f93"], ["k_switch/12", "k_panel/c4", "c9a227"], ["k_r8/lan2", "k_s24v/23", "8a8f93"], ["k_router/lan1", "k_switch/1", "c9a227"]]],
	"changed": [{"k_switch": "s24v", "k_router": "r8"}, [], 0.0, [["k_fibre/lan", "k_router/wan", "2f5d9a"], ["k_router/lan1", "k_switch/1", "c9a227"], ["k_router/lan2", "k_switch/23", "2f5d9a"],
		["k_switch/4", "k_panel/c1", "8a8f93"], ["k_switch/5", "k_panel/c2", "8a8f93"], ["k_switch/21", "k_panel/c3", "2f5d9a"], ["k_switch/13", "k_panel/c4", "c9a227"], ["k_switch/10", "k_panel/c5", "8a8f93"]]],
	"attic": [{}, ["k_r5"], 0.0, [["k_fibre/lan", "k_router/wan", "2f5d9a"], ["k_router/lan1", "k_switch/1", "c9a227"], ["k_r5/wan", "k_router/lan3", "8a8f93"], ["k_r5/lan2", "k_panel/c3", "2f5d9a"],
		["k_switch/4", "k_panel/c1", "8a8f93"], ["k_switch/5", "k_panel/c2", "8a8f93"]]],
	"everything": [{}, ["k_s24v", "k_r8", "k_r5"], 0.049, [["k_fibre/lan", "k_router/wan", "2f5d9a"], ["k_r8/wan", "k_router/lan2", "8a8f93"], ["k_r5/wan", "k_r8/lan3", "8a8f93"], ["k_r8/lan1", "k_s24v/2", "c9a227"],
		["k_panel/c1", "k_switch/24", "8a8f93"], ["k_panel/c5", "k_switch/2", "2f5d9a"], ["k_panel/c3", "k_r5/lan1", "8a8f93"]]],
}

var _args: Dictionary[String, String] = {}
var _room: Node3D
var _view: SubViewport
var _camera: Camera3D
var _devices: Dictionary[String, DeviceView] = {}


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
	_room = (load("res://game/places/clinic.tscn") as PackedScene).instantiate() as Node3D
	_view.add_child(_room)
	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.near = 0.03
	_camera.far = Places.reach("clinic")  # as the player's own
	var env: Environment = _room.get("environment") as Environment
	_camera.environment = env
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), env, _view)
	if _room.has_method("set_day"):
		_room.call("set_day", int(_args.get("day", "95")))
	if not _args.has("shut"):
		_room.call("set_door", "cupboard", true, true)
		_room.call("set_door", "treatment", true, true)
	_plug_in()
	if _args.has("people"):
		var her := ClinicPeople.new()
		her.who = ClinicPeople.Who.BIRGITTA
		_room.add_child(her)
		her.global_transform = (_room.get_node("Places/SeatBirgitta") as Node3D).global_transform
		her.global_position.y = 0.0
		her.player = _camera
		her.look_at_player(true)
	var out: String = _args.get("out", "user://clinic")
	DirAccess.make_dir_recursive_absolute(out)
	var wanted: PackedStringArray = _args.get("views", ",".join(PackedStringArray(VIEWS.keys()))).split(",")
	_look(wanted[0])
	if not _args.has("live"):
		await _frames(70)
	for view: String in wanted:
		_look(view)
		await _frames(26)
		await RenderingServer.frame_post_draw
		if _args.has("rate"):
			await _rate(view)
			continue
		_view.get_texture().get_image().save_png(out.path_join(view + _args.get("tag", "") + ".png"))
	print("CLINIC_PICTURES_OK ", wanted.size())
	quit(0)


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
	var from: Vector3 = VIEWS[view][0]
	var to: Vector3 = VIEWS[view][1]
	_camera.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3(0, 0, -1))


func _plug_in() -> void:
	CableMath.surfaces.assign(_room.get_meta("cable_surfaces", []) as Array)
	CableMath.holes.assign(_room.get_meta("cable_holes", []) as Array)
	for node: Node in get_nodes_in_group("device"):
		var device := node as DeviceView
		_devices[device.device_id] = device
	var cables: Array = CABLES
	if _args.has("shelf"):
		var shelf: Array = SHELVES[_args["shelf"]]
		for id: String in shelf[0]:
			_devices[id].show_model(shelf[0][id] as String)
		for id: String in ["k_s24v", "k_r8", "k_r5"]:
			_devices[id].visible = (shelf[1] as Array).has(id)
		_devices["k_r5"].position.y += float(shelf[2])
		cables = (shelf[3] as Array).duplicate()
		for entry: Array in CABLES:
			if str(entry[0]).begins_with("k_desk") or str(entry[0]).begins_with("k_panel/r"):
				cables.append(entry)
	CableMath.look_round(_room)
	for entry: Array in cables:
		var cable := CableView.new()
		cable.colour = Color(entry[2] as String)
		_view.add_child(cable)
		for end: int in 2:
			var port: PackedStringArray = (entry[end] as String).split("/")
			var device: DeviceView = _devices[port[0]]
			cable.seat(end, device.mouth(port[1]), false)
			device.set_link(port[1], true)
