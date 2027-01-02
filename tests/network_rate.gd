extends "res://tests/screen_test.gd"
## How quick network mode is with sixty things on the sheet: at rest, while one is moved, and while a ping travels. It also says how long the host takes
## over one move, which is where a large sheet would be felt first. Nothing else may be running. Run it in a hidden window:
## walk.sh <tree> <name> network_rate [1920x1080]

const HOME := "user://test_network_rate"
const SECONDS := 4.0

var mode: NetworkMode


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	for arg: String in args:
		if arg.contains("x") and arg.get_slice("x", 0).is_valid_int():
			root.size = Vector2i(int(arg.get_slice("x", 0)), int(arg.get_slice("x", 1)))
	NetworkMode.prefs_path = HOME.path_join("mode.cfg")
	LabFile.home = HOME.path_join("sheets")
	LabFile.thrown = HOME.path_join("thrown")
	DirAccess.make_dir_recursive_absolute(HOME)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	NetworkMode.open(self)
	for i: int in 12:
		await process_frame
	mode = current_scene as NetworkMode
	var ends: Array[String] = _draw_sixty()
	var count: int = (mode.host.get_state()["lab"]["places"] as Dictionary).size()
	await create_timer(1.0).timeout
	print("network_rate %s, %d things, %d cables" % [root.size, count, (mode.host.get_state()["cables"] as Array).size()])
	print("at rest: ", await _rate(func(_i: int) -> void: pass))
	print("one is moved: ", await _rate(func(i: int) -> void: mode.host.submit(LabMoveCommand.new(ends[0], 300 + i % 200, 1500))))
	var before: int = Time.get_ticks_usec()
	for i: int in 50:
		mode.host.submit(LabMoveCommand.new(ends[0], 300 + i, 1500))
	print("the host and the screen take %.1f ms for one move" % ((Time.get_ticks_usec() - before) / 50000.0))
	before = Time.get_ticks_usec()
	var result: Dictionary = mode.host.submit(PingCommand.new(ends[0], "10.0.5.10"))["ping"]
	print("a ping through five routers: %s, %.1f ms" % [result["code"], (Time.get_ticks_usec() - before) / 1000.0])
	mode._set_up_try(ends[0], "10.0.5.10")
	mode.tries.send()
	mode.play()
	print("it travels: ", await _rate(func(_i: int) -> void: pass))
	var is_right: bool = count == 60 and result["code"] == "OK"
	print("network_rate passed=%d failed=%d" % [int(is_right), int(not is_right)])
	quit(0 if is_right else 1)


## Five routers in a row, with routes typed in, each with a switch behind it and ten computers on that. Returns the computers.
func _draw_sixty() -> Array[String]:
	var ends: Array[String] = []
	var routers: Array[String] = []
	mode.host.begin_step()
	for r: int in 5:
		routers.append(_put("r40", 500 + 520 * r, 400))
		var s: String = _put("s24", 500 + 520 * r, 800)
		mode.host.submit(ConnectCableCommand.new(routers[r] + "/port1", s + "/24"))
		mode.host.submit(SetRouterNetCommand.new(routers[r], 1, {"ip": "10.0.%d.1" % (r + 1), "mask": "255.255.255.0"}))
		for i: int in 10:
			var id: String = _put("pc", 330 + 520 * r + 90 * (i % 5), 1150 + 260 * (i / 5))
			mode.host.submit(SetPcAddressCommand.new(id, "10.0.%d.%d" % [r + 1, 10 + i], "255.255.255.0", "10.0.%d.1" % (r + 1), ""))
			mode.host.submit(ConnectCableCommand.new(id + "/eth0", "%s/%d" % [s, i + 1]))
			ends.append(id)
		if r > 0:
			mode.host.submit(ConnectCableCommand.new(routers[r - 1] + "/port3", routers[r] + "/port2"))
			mode.host.submit(SetRouterNetCommand.new(routers[r - 1], 3, {"ip": "10.9.%d.1" % r, "mask": "255.255.255.252"}))
			mode.host.submit(SetRouterNetCommand.new(routers[r], 2, {"ip": "10.9.%d.2" % r, "mask": "255.255.255.252"}))
	for r: int in 5:
		if r < 4:
			mode.host.submit(SetRouteCommand.new(routers[r], 0, "0.0.0.0", "0.0.0.0", "10.9.%d.2" % (r + 1), 1))
		if r > 0:
			mode.host.submit(SetRouteCommand.new(routers[r], 0, "10.0.0.0" if r == 4 else "10.0.1.0", "255.255.0.0" if r == 4 else "255.255.255.0", "10.9.%d.1" % r, 1))
	mode.host.end_step()
	return ends


func _put(model: String, x: int, y: int) -> String:
	return str(mode.host.submit(LabAddCommand.new(model, x, y))["device"])


## Frames in a second, and the slowest one, while `each` is done once a frame.
func _rate(each: Callable) -> String:
	var start: int = Time.get_ticks_usec()
	var last: int = start
	var slowest: int = 0
	var frames: int = 0
	while Time.get_ticks_usec() - start < SECONDS * 1e6:
		each.call(frames)
		await process_frame
		var now: int = Time.get_ticks_usec()
		slowest = maxi(slowest, now - last)
		last = now
		frames += 1
	return "%d frames a second, the slowest took %.1f ms" % [roundi(frames / ((last - start) / 1e6)), slowest / 1000.0]
