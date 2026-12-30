extends "res://tests/walk_mill.gd"
## Up and down the ladders at the sawmill, many times over, at low and uneven frame rates. Every physics tick on the way
## down is looked at: S is held, so he goes down, and as fast as at a good frame rate.
## godot --path . --script res://tests/walk_ladder.gd -- <pictures> 1280x720 glass_ladder <goes for each frame rate> [frame rates] [ladders]

const GOES := 6
## The most physics seconds that the way down may take, from the top of the highest one.
const DOWN_MOST := 8.0
## Ticks until he goes at full speed. The parts of a step are compared one tick apart, so a quarter off is still right.
const SETS_OFF := 25
const RATES: Array[String] = ["60", "20", "12", "8", "uneven", "stalls"]

var _frames_as: String = ""
var _watching: bool = false
var _way_down: Array[Dictionary] = []
var _uneven := RandomNumberGenerator.new()
var _lost_focus: int = 0
var _least: Dictionary = {}


func _glass_ladder() -> void:
	physics_frame.connect(_on_tick)
	process_frame.connect(_on_frame)
	root.focus_exited.connect(func() -> void: _lost_focus += 1)
	Engine.time_scale = 1.0
	_uneven.seed = 5
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var goes: int = int(args[3]) if args.size() > 3 else GOES
	await over_to("office")
	await click_on("glass_drum", "drum", Vector3(3.55, 0, -1.95), "Pick up the drum")
	await over_to("yard")
	var done: int = 0
	var rates: PackedStringArray = args[4].split(",") if args.size() > 4 else PackedStringArray(RATES)
	var ladders: PackedStringArray = args[5].split(",") if args.size() > 5 else PackedStringArray(["sawhouse", "hut", "shed"])
	await _another_window()
	for rate: String in rates:
		_frames_as = rate
		Engine.max_fps = int(rate) if rate.is_valid_int() else 0
		_least = {"ticks": 0, "real": 0.0, "slowest": INF, "held_still": 0, "touches": {}, "floor": 0, "fps": 0.0}
		for go: int in goes:
			for id: String in ladders:
				for side: float in [-1.0, 1.0]:
					await _up_and_down(id, side, go)
					done += 1
		print("LADDER %-7s down in at most %.2f s of ticks, %.2f s by the clock; slowest tick %.2f of what it should be; held still %d; on floor %d; touches %s; %d frames a second at the least" % [
				rate, _least["ticks"] / 60.0, _least["real"], _least["slowest"], _least["held_still"], _least["floor"], _least["touches"].keys(), _least["fps"]])
	Engine.max_fps = 0
	physics_frame.disconnect(_on_tick)
	process_frame.disconnect(_on_frame)
	check("%d times up and down, the window lost its focus %d times and its keys %d times" % [done, _lost_focus, let_go_for_us], done > 0)


## A window that loses the focus lets go of every key, whoever holds it. Here the key is let go behind the test's back:
## he stops for a moment, and goes on down.
func _another_window() -> void:
	var ladder: Dictionary = MillGlassPlay.LADDERS["sawhouse"]
	player.global_position = (ladder["foot"] as Vector3) + (ladder["out"] as Vector3) * 1.1
	await physics_frame
	await _onto("sawhouse", "with another window")
	player.set("_climbed", float(ladder["highest"]) - 0.02)
	key(KEY_S, true)
	await wait(1.0)
	var let_go := InputEventKey.new()
	let_go.keycode = KEY_S
	let_go.physical_keycode = KEY_S
	Input.parse_input_event(let_go)
	check("he goes on down when the window has lost its keys", await until(func() -> bool: return not player.is_climbing(), 12.0), "climbed %.2f" % player.climbed_so_far())
	key(KEY_S, false)
	await wait(0.2)


func _up_and_down(id: String, side: float, go: int) -> void:
	var ladder: Dictionary = MillGlassPlay.LADDERS[id]
	var foot: Vector3 = ladder["foot"]
	var out: Vector3 = ladder["out"]
	var label: String = "%s %s, go %d from side %d" % [_frames_as, id, go, int(side)]
	var stand: Vector3 = foot + out * 1.1 + out.cross(Vector3.UP) * side * 0.55
	player.global_position = stand
	player.velocity = Vector3.ZERO
	await physics_frame
	if go % 2 == 0 and not glass().is_carrying() and spot_of("glass_drum", "drum").enabled:
		glass().call("_take_drum")
	await _onto(id, label)
	# Up a bit, off, and on again: every other time.
	if go == 1:
		key(KEY_W, true)
		await until(func() -> bool: return player.climbed_so_far() > 0.9, 30.0)
		key(KEY_W, false)
		await _all_the_way_down(label + ", from half way")
		player.global_position = stand
		await _onto(id, label + " again")
	if go > 1:
		# The way up is known by now. It is the way down that is looked at.
		player.set("_climbed", float(ladder["highest"]) - 0.02)
	key(KEY_W, true)
	var up: bool = await until(func() -> bool: return player.climbed_so_far() >= float(ladder["highest"]) - 0.001, 60.0)
	key(KEY_W, false)
	_only_faults(up, "to the top: " + label)
	await _all_the_way_down(label)


func _onto(id: String, label: String) -> void:
	_turn_to((MillGlassPlay.LADDERS[id]["foot"] as Vector3) + Vector3(0, 1.4, 0))
	await until(func() -> bool: return prompt() == "Climb the ladder", 10.0)
	await click_world()
	_only_faults(await until(func() -> bool: return player.is_climbing(), 10.0), "on it: " + label)
	await until(func() -> bool: return float(player.get("_getting_on")) <= 0.0, 10.0)


func _all_the_way_down(label: String) -> void:
	_way_down.clear()
	var from: int = Time.get_ticks_msec()
	key(KEY_S, true)
	# The key is there from the next frame on.
	await process_frame
	await physics_frame
	_watching = true
	var off: bool = await until(func() -> bool: return not player.is_climbing(), 60.0)
	_watching = false
	key(KEY_S, false)
	var real: float = (Time.get_ticks_msec() - from) * 0.001
	var still: Array = _way_down.filter(func(tick: Dictionary) -> bool: return tick["moved"] >= 0.0 and tick["n"] > SETS_OFF)
	var slowest: float = INF
	for tick: Dictionary in _way_down:
		if int(tick["n"]) > SETS_OFF:
			slowest = minf(slowest, float(tick["part"]))
	_least["ticks"] = maxi(_least["ticks"], _way_down.size())
	_least["real"] = maxf(_least["real"], real)
	_least["slowest"] = minf(_least["slowest"], slowest)
	_least["held_still"] += still.size()
	_least["fps"] = Engine.get_frames_per_second() if float(_least["fps"]) == 0.0 else minf(_least["fps"], Engine.get_frames_per_second())
	_only_faults(off and still.is_empty() and _way_down.size() < DOWN_MOST * 60.0 and slowest > 0.75, "down: " + label,
			"%d ticks, %.2f s, slowest %.2f, first of %d still: %s" % [_way_down.size(), real, slowest, still.size(), str(still[0]) if not still.is_empty() else ""])
	await wait(0.1)


func _only_faults(is_right: bool, what: String, more: String = "") -> void:
	if is_right:
		passed += 1
	else:
		check(what, false, more)


## Uneven: every frame takes as long as it likes. Stalls: good, and then nothing for up to a second and a half.
func _on_frame() -> void:
	match _frames_as:
		"uneven":
			OS.delay_msec(_uneven.randi_range(5, 260))
		"stalls":
			if _uneven.randf() < 0.03:
				OS.delay_msec(_uneven.randi_range(400, 1500))


var _was_at: float = 0.0

func _on_tick() -> void:
	var now: float = player.climbed_so_far()
	if _watching and player.is_climbing():
		var rung: float = (player.get("_ladder") as Dictionary)["rung"]
		var should: float = 0.62 * (0.45 + 0.85 * absf(sin(_was_at / rung * PI))) / 60.0
		var shape := PhysicsShapeQueryParameters3D.new()
		shape.shape = player.get("_capsule")
		shape.transform = (player.get("_body") as Node3D).global_transform
		shape.collision_mask = player.collision_mask
		shape.exclude = [player.get_rid()]
		for hit: Dictionary in player.get_world_3d().direct_space_state.intersect_shape(shape, 4):
			_least["touches"][str((hit["collider"] as Node).name)] = true
		_least["floor"] += 1 if player.is_on_floor() else 0
		_way_down.append({"n": _way_down.size(), "at": player.global_position, "climbed": now, "moved": now - _was_at, "part": (_was_at - now) / should,
				"speed": player.get("_climb_speed"), "key": Input.is_physical_key_pressed(KEY_S), "can_walk": player.can_walk, "away": player.get("_away"), "frame": Engine.get_process_frames()})
	_was_at = now
