extends SceneTree
## Pictures of the auction in Gävle from where a player stands. It only looks: no game, no save.
##   godot --audio-driver Dummy --path . --script res://tests/auction_pictures.gd -- out=C:/pictures
## More, all optional:
##   size=1920x1080  preset=High  day=299  views=start,west  tag=_x  rate
##   door (it stands open)   bay (one is pulled out)   sold=21,24   gone=21,25 (carried out, and in the car)
##   crowd=looking|selling   grey figures where people will stand, to see what they hide
##   set=Lights/Daylight:light_energy:7;env:tonemap_exposure:1.3   try a value without building the room again

## name: [eyes, what is looked at]
const VIEWS: Dictionary[String, Array] = {
	"start": [Vector3(3.66, 1.62, 2.96), Vector3(-1.6, 1.05, -1.9)],
	"back": [Vector3(-3.3, 1.62, -2.6), Vector3(2.2, 1.0, 2.6)],
	"bidder": [Vector3(0.36, 1.62, 1.52), Vector3(-0.55, 1.35, -2.6)],
	"west": [Vector3(-1.9, 1.62, -0.55), Vector3(-4.6, 1.15, -0.75)],
	"rota": [Vector3(-3.10, 1.62, -1.75), Vector3(-4.6, 1.45, -1.75)],
	"k24front": [Vector3(-3.42, 1.55, 0.72), Vector3(-4.08, 0.74, -0.16)],
	"k24back": [Vector3(-3.48, 1.50, -1.18), Vector3(-4.05, 0.74, -0.36)],
	"k24top": [Vector3(-3.80, 1.18, 0.02), Vector3(-4.06, 0.77, -0.22)],
	"prices": [Vector3(-3.55, 1.60, 0.72), Vector3(-4.6, 1.52, 0.66)],
	"letters": [Vector3(-3.05, 1.62, 1.35), Vector3(-4.3, 0.35, 1.62)],
	"entrance": [Vector3(-2.4, 1.62, 1.0), Vector3(-4.6, 1.35, 1.75)],
	"kitchen": [Vector3(-2.55, 1.62, 1.35), Vector3(-3.70, 1.05, 3.4)],
	"coffee": [Vector3(-3.45, 1.55, 2.35), Vector3(-3.72, 1.18, 3.2)],
	"south": [Vector3(-0.9, 1.62, 0.55), Vector3(-1.05, 0.75, 3.3)],
	"box": [Vector3(-2.20, 1.62, 2.15), Vector3(-2.24, 0.85, 3.05)],
	"clerk": [Vector3(1.55, 1.62, 0.65), Vector3(2.45, 0.75, 2.5)],
	"list": [Vector3(2.36, 1.62, 1.72), Vector3(2.40, 0.74, 2.32)],
	"east": [Vector3(1.55, 1.62, 0.2), Vector3(4.6, 0.95, 0.35)],
	"dishes": [Vector3(3.25, 1.60, 0.92), Vector3(4.25, 0.80, 0.95)],
	"sold7": [Vector3(2.75, 1.62, 1.60), Vector3(3.95, 0.62, 1.15)],
	"sold5": [Vector3(-3.35, 1.62, 1.85), Vector3(-4.20, 0.50, 0.55)],
	"doorway": [Vector3(3.05, 1.62, -2.30), Vector3(6.6, 1.15, -2.32)],
	"server": [Vector3(5.25, 1.55, -2.42), Vector3(6.55, 0.95, -2.36)],
	"serverroom": [Vector3(5.0, 1.62, -1.45), Vector3(6.9, 1.35, -2.9)],
	"ceiling": [Vector3(5.05, 1.62, -1.65), Vector3(6.3, 2.7, -2.15)],
	"phone": [Vector3(2.35, 1.60, -2.70), Vector3(2.60, 0.88, -3.48)],
	"window": [Vector3(0.6, 1.62, -1.75), Vector3(1.4, 1.42, -6.0)],
	"corner": [Vector3(-2.2, 1.62, -1.7), Vector3(-4.1, 0.95, -3.2)],
	"floor": [Vector3(0.4, 1.62, 1.1), Vector3(-1.6, 0.0, -0.4)],
	"yarddoor": [Vector3(2.9, 1.62, 1.0), Vector3(3.80, 1.1, 3.6)],
	"step": [Vector3(3.62, 1.62, 2.6), Vector3(2.6, 0.75, 6.4)],
	"yard": [Vector3(3.76, 1.45, 4.55), Vector3(-0.3, 0.45, 7.8)],
	"boot": [Vector3(1.40, 1.45, 4.85), Vector3(1.62, 0.55, 6.7)],
	"trailer": [Vector3(-1.0, 1.45, 4.95), Vector3(-2.55, 0.6, 7.2)],
	"house": [Vector3(0.6, 1.45, 11.2), Vector3(3.2, 1.35, 3.8)],
}

var _args: Dictionary[String, String] = {}
var _room: AuctionRoom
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
	_room = (load("res://game/places/auction.tscn") as PackedScene).instantiate() as AuctionRoom
	_view.add_child(_room)
	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.near = 0.03
	_camera.far = Places.reach(Auction.SITE)
	_camera.environment = _room.environment
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), _room.environment, _view)
	_dress()
	var out: String = _args.get("out", "user://auction")
	DirAccess.make_dir_recursive_absolute(out)
	var wanted: PackedStringArray = _args.get("views", ",".join(PackedStringArray(VIEWS.keys()))).split(",")
	_look(wanted[0])
	await _frames(70)
	for view: String in wanted:
		_look(view)
		await _frames(26)
		await RenderingServer.frame_post_draw
		if _args.has("rate"):
			await _rate(view + _args.get("tag", ""))
			continue
		_view.get_texture().get_image().save_png(out.path_join(view + _args.get("tag", "") + ".png"))
	print("AUCTION_PICTURES_OK ", wanted.size())
	quit(0)


func _dress() -> void:
	_room.set_day(int(_args.get("day", "299")))
	_room.set_door(_args.has("door"), true)
	if _args.has("bay"):
		_room.open_bay(true)
	for lot: String in _args.get("sold", "").split(",", false):
		_room.set_sold(lot, "you")
	for lot: String in _args.get("gone", "").split(",", false):
		_room.show_lot(lot, false)
		_room.set_loaded(lot, true)
	for one: String in _args.get("set", "").split(";", false):
		var parts: PackedStringArray = one.split(":")
		var on: Object = _room.environment if parts[0] == "env" else _room.get_node(parts[0])
		on.set(parts[1], str_to_var(parts[2]))
	if not _args.has("crowd"):
		return
	_room.set_selling(_args["crowd"] == "selling", true)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("5d6063")
	for who: String in AuctionRoom.PEOPLE + PackedStringArray(["YardJocke", "YardJacket"]):
		var body := MeshInstance3D.new()
		var shape := CapsuleMesh.new()
		shape.radius = 0.20
		shape.height = 1.74
		body.mesh = shape
		body.material_override = grey
		body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		body.position = _room.place_of(who).origin + Vector3(0, 0.87, 0)
		_room.add_child(body)
		var nose := MeshInstance3D.new()
		var tip := BoxMesh.new()
		tip.size = Vector3(0.05, 0.05, 0.16)
		nose.mesh = tip
		nose.material_override = grey
		body.add_child(nose)
		nose.position = _room.place_of(who).basis * Vector3(0, 0.66, 0.24)
		nose.basis = _room.place_of(who).basis
		_room.let_in(body)


func _rate(view: String) -> void:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(20)
	var start: int = Time.get_ticks_usec()
	var gpu: float = 0.0
	for i: int in 150:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	print("RATE %s  %.1f pictures a second, graphics card %.2f ms, %d triangles in %d calls" % [view, 150.0e6 / float(Time.get_ticks_usec() - start), gpu / 150.0,
		_view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		_view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _look(view: String) -> void:
	_camera.look_at_from_position(VIEWS[view][0] as Vector3, VIEWS[view][1] as Vector3, Vector3.UP)
