extends SceneTree
## Pictures of the roof on Storgatan, from the player's eyes: at three times of the light, at the chimney, down to the street,
## toward the garage, with snow and without. It only looks: no game, no save. The window is outside the screens and takes nothing.
##   godot --audio-driver Dummy --path . --script res://tests/roof_pictures.gd -- <folder> <size>
##   godot ... -- C:/pictures 1920x1080 preset=Low views=ridge_day,dish rate
## More, all optional: preset=High  views=a,b (all when left out)  tag=x (put after the name)  rate (time for each view)
##   check (what the room is told, and what it shows of it)  light=0.3 (another hour for all of them)
##   look=x,y,z,x,y,z,fov (from where to where, as the view "own")

## name: [eyes, what is looked at, field of view, light, state]. The state is what is not as it is at the start:
## holder, cable, clamped, torch, wet, aim [side, up].
const VIEWS: Dictionary[String, Array] = {
	"ridge_day": [Vector3(1.70, 1.62, -0.36), Vector3(-6.0, 0.55, 0.9), 68.0, 0.04, {}],
	"ridge_set": [Vector3(1.70, 1.62, -0.36), Vector3(-6.0, 0.70, 1.6), 68.0, 0.40, {"holder": 3, "cable": true}],
	"ridge_dusk": [Vector3(1.70, 1.62, -0.36), Vector3(-6.0, 0.55, 0.9), 68.0, 0.86, {"holder": 3, "cable": true, "torch": 1.0}],
	"sunset": [Vector3(-3.4, 1.62, -0.36), Vector3(-6.6, 1.15, 6.0), 68.0, 0.34, {}],
	"street": [Vector3(-2.0, 1.62, -0.30), Vector3(-4.6, -5.2, 9.0), 68.0, 0.20, {}],
	"street_dusk": [Vector3(-2.0, 1.62, -0.30), Vector3(-4.6, -4.6, 9.0), 68.0, 0.84, {}],
	"moon": [Vector3(-1.0, 1.62, -0.36), Vector3(-0.2, 1.75, -8.0), 68.0, 0.55, {}],
	"yard": [Vector3(-3.6, 1.62, -0.36), Vector3(-4.1, -2.6, -4.4), 68.0, 0.12, {}],
	"chimney": [Vector3(-4.85, 1.62, -0.36), Vector3(-5.80, 0.72, 0.30), 68.0, 0.10, {}],
	"bands": [Vector3(-5.35, 1.62, -0.38), Vector3(-6.10, 0.72, 0.02), 68.0, 0.16, {"holder": 2}],
	"dish": [Vector3(-5.55, 1.66, -0.42), Vector3(-6.36, 1.30, -0.10), 68.0, 0.36, {"holder": 3, "cable": true}],
	"sight": [Vector3.ZERO, Vector3.ZERO, 27.0, 0.72, {"holder": 3, "cable": true, "torch": 1.0}],
	"sight_off": [Vector3.ZERO, Vector3.ZERO, 68.0, 0.62, {"holder": 3, "cable": true, "torch": 1.0, "aim": [-17.0, 3.0]}],
	"garage": [Vector3(-5.62, 1.62, -0.38), Vector3.INF, 27.0, 0.84, {"torch": 1.0}],
	"hatch": [Vector3(2.35, 1.62, -0.33), Vector3(2.75, -0.75, -1.25), 68.0, 0.80, {"holder": 3, "cable": true}],
	"ladder": [Vector3(3.10, 1.62, -0.32), Vector3(3.75, -1.6, 2.6), 68.0, 0.06, {}],
	"aerial": [Vector3(-5.75, 1.62, -0.42), Vector3(-8.6, 1.35, -1.1), 44.0, 0.30, {}],
	"wet_ridge": [Vector3(1.70, 1.62, -0.36), Vector3(-6.0, 0.55, 0.9), 68.0, 0.30, {"holder": 3, "cable": true, "clamped": true, "wet": true}],
	"wet_street": [Vector3(-2.0, 1.62, -0.30), Vector3(-4.6, -4.6, 9.0), 68.0, 0.80, {"wet": true}],
	"garage_dish": [Vector3(-1.45, 2.12, -2.35), Vector3(-0.60, 2.40, -3.72), 34.0, 0.24, {"garage_dish": true}],
}

var _args: Dictionary[String, String] = {}
var _room: RoofRoom
var _view: SubViewport
var _other: Node3D
var _camera: Camera3D
var _failed: int = 0


func _initialize() -> void:
	var plain: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		if parts.size() > 1 or arg in ["rate", "check"]:
			_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
		else:
			plain.append(arg)
	_args["out"] = plain[0] if plain.size() > 0 else "user://roof"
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
	_room = (load("res://game/places/roof.tscn") as PackedScene).instantiate() as RoofRoom
	_view.add_child(_room)
	_camera = Camera3D.new()
	_camera.near = 0.03
	_camera.far = maxf(Places.reach("roof"), RoofRoom.REACH)  # as the player's own
	_camera.environment = _room.environment
	_view.add_child(_camera)
	_camera.current = true
	var preset: String = _args.get("preset", "High")
	GraphicsPresets.apply(preset, _room.environment, _view)
	if _args.has("check"):
		await _check_all()
	var tag: String = _args.get("tag", "")
	for view: String in _args.get("views", "own" if _args.has("look") else ",".join(PackedStringArray(VIEWS.keys()))).split(",", false):
		_set_up(_own() if view == "own" else VIEWS[view])
		await _frames(26 if preset == "Low" else 14)
		if _args.has("rate"):
			await _rate(view)
		await RenderingServer.frame_post_draw
		_view.get_texture().get_image().save_jpg(_args["out"].path_join("%s%s.jpg" % [view, tag]), 0.90)
	print("ROOF_PICTURES %s, %d wrong" % ["FAILED" if _failed > 0 else "OK", _failed])
	quit(1 if _failed > 0 else 0)


func _own() -> Array:
	var n: PackedFloat64Array = _args["look"].split_floats(",")
	return [Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6], 0.3, {"holder": 3, "cable": true, "torch": 1.0}]


func _set_up(view: Array) -> void:
	var state: Dictionary = view[4]
	_room.set_snow(not state.has("wet"))
	_room.set_light(float(_args.get("light", view[3])))
	_room.set_holder(int(state.get("holder", 0)), true)
	_room.set_cable(state.has("cable"))
	_room.set_clamped(state.has("clamped"), true)
	_hang_the_other(state.has("garage_dish"))
	var aim: Array = state.get("aim", [0.0, 0.0])
	_room.set_aim(float(aim[0]), float(aim[1]))
	_room.set_torch(float(state.get("torch", 0.0)))
	_camera.fov = float(view[2])
	if view[0] == Vector3.ZERO:
		var eye: Node3D = _room.get_node("Work/DishSide/DishUp/Sight") as Node3D
		var from: Vector3 = eye.global_position
		_room.set_aim(0.0, 0.0)
		from = eye.global_position if aim == [0.0, 0.0] else from
		_room.set_aim(float(aim[0]), float(aim[1]))
		_camera.look_at_from_position(from, _garage(), Vector3.UP)
	else:
		_camera.look_at_from_position(view[0] as Vector3, _garage() if view[1] == Vector3.INF else view[1] as Vector3, Vector3.UP)


## The garage's dish, on a piece of wall that is only there for the picture.
func _hang_the_other(on: bool) -> void:
	if _other != null:
		_other.free()
		_other = null
	if not on:
		return
	_other = (load("res://game/places/roof_dish_garage.tscn") as PackedScene).instantiate() as Node3D
	_other.position = Vector3(-0.60, 2.50, -3.80)
	_room.add_child(_other)
	var wall := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = Vector3(3.2, 2.6, 0.04)
	wall.mesh = board
	wall.position = Vector3(0, 0, -0.262)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("3a3d3c")
	paint.roughness = 0.95
	wall.material_override = paint
	_other.add_child(wall)


func _garage() -> Vector3:
	return (_room.get_node("Places/LookGarage") as Node3D).global_position


# ---------------------------------------------------------------------------
# What it is told, and what it shows

func _check_all() -> void:
	var shown := func(path: String) -> bool: return (_room.get_node(path) as Node3D).is_visible_in_tree()
	var band := func(which: String) -> bool: return (_room.get_node("Work/Holder").find_child(which, true, false) as Node3D).visible
	for part: int in 4:
		_room.set_holder(part)
		_check(band.call("Band1") == (part >= 1) and band.call("Band2") == (part >= 2) and shown.call("Work/DishSide") == (part == 3), "holder %d" % part)
	await create_timer(0.9).timeout
	var dish: Node3D = _room.get_node("Work/DishSide") as Node3D
	var up: Node3D = _room.get_node("Work/DishSide/DishUp") as Node3D
	var off := func() -> float: return rad_to_deg(up.global_basis.z.angle_to(_garage() - dish.global_position))
	_check(off.call() < 0.02, "0, 0 looks straight at the garage: %.3f off" % off.call())
	_room.set_aim(12.0, 0.0)
	_check(absf(off.call() - 12.0) < 0.1 and up.global_basis.z.cross(_garage() - dish.global_position).y > 0.0, "12 to the right")
	_room.set_aim(0.0, 5.0)
	_check(absf(off.call() - 5.0) < 0.1 and up.global_basis.z.y > 0.05, "5 up")
	_room.set_aim(500.0, -90.0)
	_check(_room.side == 60.0 and _room.up == -8.0, "no farther than it can go")
	_room.set_aim(0.0, 0.0)
	_room.set_cable(true)
	_check(shown.call("Work/Cable") and shown.call("Work/TapeLoop") and (_room.get_node("Work/TapeLoop") as CableRun).points.size() == 3 + RoofRoom.LOOP_STEPS, "the cable lies there")
	_room.set_holder(2)
	_check(not shown.call("Work/Cable") and not shown.call("Work/TapeLoop"), "no cable without a dish")
	_room.set_holder(3)
	var bolt: Node3D = _room.get_node("Work/DishSide/BoltSide") as Node3D
	var out: float = bolt.position.z
	_room.set_clamped(true)
	_room.set_clamped(true)
	_room.set_clamped(false)
	_room.set_clamped(true)
	await create_timer(3.4).timeout
	_check(bolt.position.z > out + 0.005, "the bolts are in")
	for amount: float in [0.0, 0.2, 0.5, 0.75, 1.0, 7.0, -2.0]:
		_room.set_light(amount)
	_check(_room.amount == 0.0, "the light keeps to its ends")
	_room.set_snow(false)
	var left: int = _room.find_children("Snow*", "Node3D", true, false).filter(func(node: Node) -> bool: return (node as Node3D).visible).size()
	_check(left == 0, "no snow left")
	_room.set_snow(true)
	_room.set_torch(1.0)
	await _frames(20)
	_check(shown.call("Far/Torch"), "the torch is lit")
	var count: Array[int] = [0, 0]
	_room.waved.connect(func() -> void: count[1] += 1)
	_room.wave()
	var was: bool = true
	var start: int = Time.get_ticks_msec()
	while count[1] == 0 and Time.get_ticks_msec() - start < 6000:
		await process_frame
		var now: bool = shown.call("Far/Torch")
		count[0] += 1 if was and not now else 0
		was = now
	_check(count == [2, 1], "it blinks twice, and says so once")
	_room.set_torch(0.0)
	await _frames(30)
	_check(not shown.call("Far/Torch"), "and is out")
	# Whoever walks: nowhere through, nowhere over the edge.
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.24
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.86
	body.add_child(shape)
	_room.add_child(body)
	var low := Vector3.INF
	var high := -Vector3.INF
	var steps := RandomNumberGenerator.new()
	steps.seed = 7
	body.position = (_room.get_node("Places/StandPlayer") as Node3D).position + Vector3(0, 0.02, 0)
	for turn: int in 60:
		var way: float = steps.randf() * TAU if turn > 12 else [0.0, PI, PI * 0.5, PI * 1.5][turn % 4]
		body.velocity = Vector3(cos(way) * 5.0, 4.0 if turn % 3 == 0 else 0.0, sin(way) * 5.0)
		for i: int in 40:
			await physics_frame
			body.velocity.y -= 0.18
			body.move_and_slide()
			low = low.min(body.position)
			high = high.max(body.position)
			if i % 8 == 0 and steps.randf() < 0.2:
				break
		if turn % 20 == 19:
			await process_frame
	_check(low.y > -0.05, "nobody falls: lowest %.2f" % low.y)
	_check(low.x > -6.0 and high.x < 4.4 and low.z > -0.66 and high.z < 0.02, "and nobody gets off the bridge: x %.2f..%.2f z %.2f..%.2f" % [low.x, high.x, low.z, high.z])
	for stand: String in ["StandPlayer", "StandChimney", "StandHatch"]:
		body.position = (_room.get_node("Places/" + stand) as Node3D).position + Vector3(0, 0.03, 0)
		await physics_frame
		_check(not body.test_move(body.global_transform, Vector3(0, 0.01, 0)), "one can stand at " + stand)
	body.queue_free()
	for spot: String in ["UseHatch", "UseBand1", "UseBand2", "UseDish", "UseBolts", "UseCable"]:
		var use: Interactable = _room.get_node("Interactables/" + spot) as Interactable
		var from: Vector3 = (_room.get_node("Places/" + ("StandHatch" if spot == "UseHatch" else "StandChimney")) as Node3D).global_position + Vector3(0, 1.62, 0)
		_check(from.distance_to(use.global_position) < use.reach, "%s is in reach: %.2f" % [spot, from.distance_to(use.global_position)])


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
	var cpu: float = 0.0
	for i: int in 120:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	print("RATE %s %s %s  %.1f pictures a second, graphics card %.2f ms, processor %.2f ms, %d triangles, %d draws" % [view, _args["size"], _args.get("preset", "High"), 120.0e6 / float(Time.get_ticks_usec() - start), gpu / 120.0, cpu / 120.0,
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
