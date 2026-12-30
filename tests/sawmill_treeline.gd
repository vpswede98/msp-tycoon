extends SceneTree
## Does any of the wood vanish while somebody walks over the yard or turns round? Every place is drawn twice: as the
## player's own camera draws it, and with nothing left out for being far away. What differs has been taken from the player.
## Then each picture is held against the one before it: a slow walk changes a little all the time, and never much at once.
##   godot --audio-driver Dummy --path . --script res://tests/sawmill_treeline.gd -- preset=High day=130
## More, all optional: wet=1   far=80  another reach than the game's   out=C:/pictures  keeps the worst one

const SIZE := Vector2i(1720, 720)
## Round the ladder at the end of the hut, which stands at x 5.1 to 6.0, and on through the yard.
const WALK: Array[Vector3] = [Vector3(5.6, 1.07, 4.8), Vector3(6.9, 1.07, -2.1), Vector3(6.0, 1.07, -14.0), Vector3(8.0, 1.07, -30.0), Vector3(16.6, 1.07, -40.0), Vector3(18.4, 1.07, -45.6)]
const TURNS: Array[Vector3] = [Vector3(5.6, 1.07, 4.8), Vector3(8.0, 1.07, -30.0), Vector3(29.0, 1.07, -36.0)]
const STEP := 0.10        ## metres between two pictures on the walk
const TURN := 0.5         ## degrees between two pictures when turning
const FAILS_AT := 4       ## so many spots of three by three pixels may differ: a glint, never a branch

var _args: Dictionary[String, String] = {}
var _view: SubViewport
var _camera: Camera3D
var _failed: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	root.unfocusable = true
	root.position = Vector2i(-4000, -4000)
	_view = SubViewport.new()
	_view.size = SIZE
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var room: SawmillRoom = (load("res://game/places/sawmill.tscn") as PackedScene).instantiate() as SawmillRoom
	_view.add_child(room)
	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.near = 0.03
	_camera.environment = room.environment
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), room.environment, _view)
	# What is thrown a little differently in every picture would hide what is looked for.
	_view.use_taa = false
	_view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	_view.scaling_3d_scale = 1.0
	_view.msaa_3d = Viewport.MSAA_4X
	room.environment.volumetric_fog_enabled = false
	room.set_day(int(_args.get("day", "130")))
	if _args.has("wet"):
		room.set_weather(1.0, true)
	room.set_open(1.0)
	for drops: Node in room.get_node("Outside/Eaves").get_children():
		(drops as Node3D).queue_free()  # what drips is never the same twice
	var reach: float = float(_args.get("far", str(Places.reach("mill"))))
	_camera.look_at_from_position(WALK[0], WALK[1])
	await _frames(90)

	var places: Array[Transform3D] = []
	for k: int in WALK.size() - 1:
		var steps: int = int(WALK[k].distance_to(WALK[k + 1]) / STEP)
		for i: int in steps:
			var at: Vector3 = WALK[k].lerp(WALK[k + 1], float(i) / steps)
			places.append(Transform3D(Basis.IDENTITY, at).looking_at(at + (Vector3(18, 2.4, -56) - at).normalized()))
	await _all("walk", places, reach, 6)
	for at: Vector3 in TURNS:
		places.clear()
		for i: int in int(360.0 / TURN):
			places.append(Transform3D(Basis.from_euler(Vector3(0.10, deg_to_rad(-TURN * i), 0)), at))
		await _all("turn at %s" % at, places, reach, 12)
	print("SAWMILL_TREELINE_%s" % ("OK" if _failed == 0 else "FAILED %d" % _failed))
	quit(mini(_failed, 1))


func _all(what: String, places: Array[Transform3D], reach: float, every: int) -> void:
	var before: Image = null
	var jumps: Array[float] = []
	var worst: int = 0
	var worst_at: int = -1
	for i: int in places.size():
		_camera.global_transform = places[i]
		_camera.far = reach
		_view.mesh_lod_threshold = 1.0
		await _frames(2)
		var seen: Image = await _picture()
		if before != null:
			jumps.append(_jump(before, seen))
		before = seen
		if _args.has("out") and what == "walk" and i % 89 == 0:
			seen.save_png("%s/walk_%s%s_%03d.png" % [_args["out"], _args.get("preset", "High"), "_wet" if _args.has("wet") else "", i])
		if i % every == 0:
			_camera.far = 2000.0
			_view.mesh_lod_threshold = 0.0
			await _frames(2)
			var all: Image = await _picture()
			var gone: int = _differs(seen, all)
			if gone > worst:
				worst = gone
				worst_at = i
				if _args.has("out"):
					var name: String = "%s/treeline_%s" % [_args["out"], what.validate_filename().replace(" ", "_").replace(",", "")]
					seen.save_png(name + "_seen.png")
					all.save_png(name + "_all.png")
	var most: float = 0.0
	var most_at: int = -1
	for i: int in range(3, jumps.size() - 3):
		var near: Array = [jumps[i - 3], jumps[i - 2], jumps[i - 1], jumps[i + 1], jumps[i + 2], jumps[i + 3]]
		near.sort()
		var by: float = jumps[i] / maxf((near[2] + near[3]) * 0.5, 0.0005)
		if by > most:
			most = by
			most_at = i
	var bad: bool = worst > FAILS_AT or most > 2.0
	_failed += int(bad)
	print("%s %-34s gone at most %d spots (picture %d), greatest jump %.2f times its neighbours (picture %d of %d)" % ["FAIL" if bad else "ok  ", what, worst, worst_at, most, most_at, places.size()])


## How much changed between two pictures: the mean of the difference, seen at a quarter of the size.
func _jump(a: Image, b: Image) -> float:
	var one: PackedByteArray = _small(a)
	var two: PackedByteArray = _small(b)
	var sum: int = 0
	for i: int in range(0, one.size(), 1):
		sum += absi(one[i] - two[i])
	return float(sum) / one.size() / 255.0


func _small(from: Image) -> PackedByteArray:
	var small: Image = from.duplicate() as Image
	small.convert(Image.FORMAT_L8)
	small.resize(SIZE.x / 8, SIZE.y / 8, Image.INTERPOLATE_BILINEAR)
	return small.get_data()


func _differs(a: Image, b: Image) -> int:
	var one: Image = a.duplicate() as Image
	var two: Image = b.duplicate() as Image
	one.convert(Image.FORMAT_L8)
	two.convert(Image.FORMAT_L8)
	var p: PackedByteArray = one.get_data()
	var q: PackedByteArray = two.get_data()
	var count: int = 0
	for y: int in range(1, SIZE.y - 1, 3):
		for x: int in range(1, SIZE.x - 1, 3):
			var i: int = y * SIZE.x + x
			# Whole spots only: the edge of a branch may fall one pixel to the side.
			if absi(p[i] - q[i]) > 14 and absi(p[i - 1] - q[i - 1]) > 14 and absi(p[i + 1] - q[i + 1]) > 14 \
					and absi(p[i - SIZE.x] - q[i - SIZE.x]) > 14 and absi(p[i + SIZE.x] - q[i + SIZE.x]) > 14:
				count += 1
	return count


func _picture() -> Image:
	await RenderingServer.frame_post_draw
	return _view.get_texture().get_image()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
