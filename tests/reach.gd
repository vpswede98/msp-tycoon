extends "res://tests/performance.gd"
## Is anything cut off for being far away? The game itself is opened, each place is shown in it, and the player's own
## camera looks round from where one can stand near a window or outside. Every direction is drawn twice, as the player
## gets it and with a camera that sees everything. What is only in the second picture has been taken from the player.
##   godot --audio-driver Dummy --path . --script res://tests/reach.gd
## More, all optional: places=office,school   far=80  another reach than the game's   levels=High   out=C:/pictures

## place: [the name it has in Places, where one stands]
const STANDS: Dictionary = {
	"garage_winter": ["garage", [Vector3(-1.45, 1.62, -1.7), Vector3(0.6, 1.62, 2.3), Vector3(0.6, 1.62, 7.0), Vector3(-0.2, 1.62, 9.4)]],
	"garage_summer": ["garage", [Vector3(-1.45, 1.62, -1.7), Vector3(0.6, 1.62, 7.0), Vector3(-0.2, 1.62, 9.4)]],
	"night_lit": ["garage", [Vector3(0.6, 1.62, 6.2), Vector3(-0.2, 1.62, 9.4)]],
	"clinic": ["clinic", [Vector3(-1.6, 1.62, 2.7), Vector3(1.5, 1.62, 3.3)]],
	"office": ["office", [Vector3(-0.4, 1.62, 2.7), Vector3(1.4, 1.62, 3.05)]],
	"office_late": ["office", [Vector3(-0.4, 1.62, 2.7), Vector3(1.4, 1.62, 3.05)]],
	"school": ["school", [Vector3(-2.6, 1.62, 2.9), Vector3(0.0, 1.62, 2.9), Vector3(2.75, 1.62, 2.9)]],
	"school_evening": ["school", [Vector3(-2.6, 1.62, 2.9), Vector3(2.75, 1.62, 2.9)]],
	"mill": ["mill", [Vector3(3.2, 1.62, -1.9), Vector3(5.6, 1.07, 4.8), Vector3(8.0, 1.07, -30.0)]],
}
const TURN := 15.0
const FAILS_AT := 4       ## so many spots of three by three pixels may differ: a glint, never a roof


func _run() -> void:
	window_size = Vector2i(1720, 720)
	root.size = window_size
	var bad: int = 0
	for place: String in _args.get("places", ",".join(PackedStringArray(STANDS.keys()))).split(","):
		await _open(place)
		var called: String = STANDS[place][0]
		var places: Places = _game.get("_places") as Places
		if called != Places.GARAGE and places.at != called:
			places.plays.erase(called)  # only the place, whoever works there today
			await places.show_place(called)
		if place.begins_with("school"):
			(places.current() as SchoolRoom).set_time("evening" if place == "school_evening" else "morning")
		elif place == "mill":
			(places.current() as SawmillRoom).set_day(130)
		for level: String in _args.get("levels", "High").split(","):
			bad += await _look_round(place, level)
		Engine.time_scale = 1.0
		await _shut()
	for file: String in [GameSettings.path, GarageGame.save_path]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("REACH_%s" % ("OK" if bad == 0 else "FAILED %d" % bad))
	quit(mini(bad, 1))


func _look_round(place: String, level: String) -> int:
	GameSettings.choose_preset(level)
	_game.call("_on_graphics_changed", level)
	var player: Player = _game.get_node("Player") as Player
	player.can_walk = false
	player.can_look = false
	player.set_physics_process(false)
	var camera: Camera3D = player.camera()
	var reach: float = float(_args["far"]) if _args.has("far") else camera.far
	# What is thrown a little differently in every picture would hide what is looked for.
	root.use_taa = false
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X
	# Without light: bounced light goes on settling after every turn, and haze hides less on another day.
	root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	await _frames(30)
	Engine.time_scale = 0.0
	var worst: int = 0
	var where: String = ""
	for at: Vector3 in STANDS[place][1]:
		for i: int in int(360.0 / TURN):
			camera.global_transform = Transform3D(Basis.from_euler(Vector3(0.06, deg_to_rad(TURN * i), 0)), at)
			var seen: Image = await _seen_between(camera, 0.03, reach)
			var all: Image = await _seen_between(camera, 0.03, 2000.0)
			var gone: int = _differs(seen, all)
			if gone > FAILS_AT:
				# Two things in the very same plane take turns when the reach changes. That is not it: something has
				# to stand out there, in the same spot.
				var beyond: Image = await _seen_between(camera, reach, 2000.0)
				var sky: Image = await _seen_between(camera, 1999.0, 2000.0)
				gone = _differs(seen, all, beyond, sky)
			if gone > worst:
				worst = gone
				where = "from %s, %d degrees" % [at, int(TURN * i)]
				if _args.has("out"):
					seen.save_png("%s/reach_%s_seen.png" % [_out, place])
					all.save_png("%s/reach_%s_all.png" % [_out, place])
	camera.near = 0.03
	camera.far = reach
	root.debug_draw = Viewport.DEBUG_DRAW_DISABLED
	print("%s %-15s %-6s sees %3.0f m, gone at most %d spots %s" % ["FAIL" if worst > FAILS_AT else "ok  ", place, level, reach, worst, where])
	return int(worst > FAILS_AT)


func _seen_between(camera: Camera3D, from: float, to: float) -> Image:
	camera.near = from
	camera.far = to
	await _frames(3)
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	picture.convert(Image.FORMAT_L8)
	return picture


## How many spots differ between the first two. With two more, only where those differ as well.
func _differs(a: Image, b: Image, c: Image = null, d: Image = null) -> int:
	var wide: int = a.get_width()
	var p: PackedByteArray = a.get_data()
	var q: PackedByteArray = b.get_data()
	var far_off: PackedByteArray = c.get_data() if c != null else PackedByteArray()
	var nothing: PackedByteArray = d.get_data() if d != null else PackedByteArray()
	var count: int = 0
	for y: int in range(1, a.get_height() - 1, 3):
		for x: int in range(1, wide - 1, 3):
			var i: int = y * wide + x
			# Whole spots only: an edge may fall one pixel to the side.
			if absi(p[i] - q[i]) > 6 and absi(p[i - 1] - q[i - 1]) > 6 and absi(p[i + 1] - q[i + 1]) > 6 \
					and absi(p[i - wide] - q[i - wide]) > 6 and absi(p[i + wide] - q[i + wide]) > 6 \
					and (c == null or far_off[i] != nothing[i]):
				count += 1
	return count
