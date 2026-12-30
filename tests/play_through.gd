extends "res://tests/screen_test.gd"
## Plays the game from the first cable to a garage that is online, with simulated mouse
## and keyboard input, in a real window, and uses every control on the way. Then it loads
## the saved game, starts over, breaks a save and plays a second time with little money.
## Saves screenshots. The saved game it writes is its own file, never the player's.
##
##   godot --path . --script res://tests/play_through.gd -- <folder for screenshots> [1920x1080] [online|late|server|customer]
##
## "server" plays from the advert to Micke's laptop, and "customer" from his machine to the
## paid invoice. Both do what comes before through the host, and can run side by side.
## "online" does the first week through the host and plays from Micke's mail. "late" also
## gets the garage online through the host and plays what comes after.
##
## Exits with code 1 if a check fails. It turns the view by setting the player's angles
## (aiming a mouse by hand is the one thing it cannot copy); every click, key and typed
## letter goes through Input as a real event.

var game: GarageGame
var player: Player
var shots: String = "user://play_through"
var failed: int = 0
var passed: int = 0
var fps_lines: PackedStringArray = PackedStringArray()
var window_size := Vector2i(1920, 1080)
var shot_number: int = 29
var mode: String = ""
var _aim_checker: Node   ## tests/aim_check.gd, when AIM_CHECK is set

## Its own folder, so that a broken save set aside by the game lands here too.
## Named after the mode and the process, so two runs side by side never share it, not even the same part of two builds.
var SAVE_DIR: String = "user://play_through_save"
var SAVE: String = SAVE_DIR + "/save.json"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		shots = args[0]
	DirAccess.make_dir_recursive_absolute(shots)
	if args.size() > 1:
		window_size = Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	DisplayServer.window_set_size(window_size)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if args.size() > 2:
		mode = args[2]
		SAVE_DIR += "_" + mode
	SAVE_DIR += "_%d" % OS.get_process_id()
	SAVE = SAVE_DIR + "/save.json"
	GameSettings.path = "user://play_through_settings%s_%d.cfg" % [mode, OS.get_process_id()]
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	GarageGame.save_path = SAVE
	var scene: PackedScene = load("res://game/garage/garage.tscn") as PackedScene
	game = scene.instantiate() as GarageGame
	if game == null:
		print("PLAY_THROUGH could not load the garage scene")
		quit(1)
		return
	root.add_child(game)
	_run.call_deferred()


# ---------------------------------------------------------------------------
# Helpers

func check(what: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
		print("  ok    ", what)
	else:
		failed += 1
		print("  FAIL  ", what, "  ", detail)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(file_name: String) -> void:
	_nothing_odd(file_name)
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(shots.path_join(file_name + ".png"))


## Wherever a picture is taken, what stands on the screen is read as well: a port called 5150.0, or a {word} that nobody filled in. SP55 saw the first
## one, and no test of the words had, because they ask the rules and not the screen.
func _nothing_odd(file_name: String) -> void:
	var odd := RegEx.create_from_string("(?<![\\d.])\\d+\\.0(?![\\d.])|\\{[a-z_]+\\}")
	for kind: String in ["Label", "RichTextLabel", "Button", "LineEdit"]:
		for one: Node in root.find_children("*", kind, true, false):
			var found: RegExMatch = odd.search(str(one.get("text"))) if (one as Control).is_visible_in_tree() else null
			if found != null:
				check("nothing odd on the screen at " + file_name, false, "\"%s\" in \"%s\"" % [found.get_string(), str(one.get("text")).left(200)])


## The keys to walk with that a test holds now, and the frame each was pressed in.
var _held_down: Dictionary[Key, int] = {}
var let_go_for_us: int = 0


## A window that loses the focus lets go of every key, and any other window that opens can take it. The test has not let
## go, so a key to walk with is pressed again.
func _keep_held() -> void:
	for code: Key in _held_down:
		if Engine.get_process_frames() - _held_down[code] > 3 and not Input.is_physical_key_pressed(code):
			let_go_for_us += 1
			key(code, true)


func key(code: Key, down: bool, unicode: int = 0, ctrl: bool = false) -> void:
	if code in [KEY_W, KEY_A, KEY_S, KEY_D]:
		if not process_frame.is_connected(_keep_held):
			process_frame.connect(_keep_held)
		if down:
			_held_down[code] = Engine.get_process_frames()
		else:
			_held_down.erase(code)
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.unicode = unicode
	event.ctrl_pressed = ctrl
	Input.parse_input_event(event)


func tap(code: Key, unicode: int = 0, ctrl: bool = false) -> void:
	key(code, true, unicode, ctrl)
	await process_frame
	key(code, false, 0, ctrl)
	await process_frame


func type(text: String) -> void:
	for i: int in text.length():
		var code: int = text.unicode_at(i)
		await tap(KEY_NONE if code != 32 else KEY_SPACE, code)


## `where` is in the game's own coordinates; the window may be larger and stretched.
func mouse(where: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var at: Vector2 = root.get_final_transform() * where
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	await process_frame
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)
		await process_frame
	await process_frame


func click_world(button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await mouse(root.get_visible_rect().size * 0.5, button)


## Stand at `from` and look at `point`.
func look(from: Vector3, point: Vector3) -> void:
	player.global_position = Vector3(from.x, 0, from.z)
	player.velocity = Vector3.ZERO
	var last: Vector3 = Vector3.INF
	for i: int in 12:
		var eye: Vector3 = player.camera().global_position if i > 0 else player.global_position + Vector3(0, 1.62, 0)
		var to: Vector3 = point - eye
		player.set("_yaw", atan2(-to.x, -to.z))
		player.set("_pitch", atan2(to.y, Vector2(to.x, to.z).length()))
		await physics_frame
		await physics_frame
		await process_frame
		# The body may be pushed out of something, and the eyes take a moment to settle.
		if i >= 2 and eye.distance_to(last) < 0.0005:
			break
		last = eye
	await process_frame
	await process_frame


func look_at_port(port_id: String, distance: float = 0.75) -> void:
	var parts: PackedStringArray = port_id.split("/")
	var mouth: Transform3D = (game.get("_devices") as Dictionary)[parts[0]].call("hand", parts[1])
	var out: Vector3 = mouth.basis.z
	out.y = 0
	if out.length() < 0.3:
		# A socket that faces the floor: stand in the room in front of it.
		out = Vector3(0, 0, 1)
	await look(mouth.origin + out.normalized() * distance, mouth.origin)


func prompt() -> String:
	var hud: Hud = game.get("_hud") as Hud
	var tag: Control = hud.get("_tag") as Control
	return (hud.get("_tag_label") as Label).text if tag.visible else ""


func said() -> String:
	return (game.get("_hud") as Hud).spoken_text()


func state() -> Dictionary:
	return game.get("_state") as Dictionary


func port(device: String, port_name: String) -> Dictionary:
	return state()["devices"][device]["ports"][port_name]


## The middle of a control on screen, also when its sheet is scaled or tilted.
func centre_of(control: Control) -> Vector2:
	return control.get_global_transform() * (control.size * 0.5)


func find_button(under: Node, text: String) -> Button:
	for node: Node in under.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and button.text.strip_edges() == text:
			return button
	return null


func press(under: Node, text: String) -> bool:
	var button: Button = find_button(under, text)
	if button == null:
		check("button '%s' is there" % text, false)
		return false
	await mouse(centre_of(button))
	return true


func sheet(name_in_game: String) -> Sheet:
	return game.get(name_in_game) as Sheet


## Click a point on a PC's screen, given in the screen's own pixels.
func screen_click(device: String, pixel: Vector2) -> void:
	var monitor: MonitorScreen = (game.get("_monitors") as Dictionary)[device]
	var camera: Camera3D = player.camera()
	var a: Vector2 = camera.unproject_position(monitor.get("_top_left"))
	var ux: Vector2 = camera.unproject_position(monitor.get("_top_right")) - a
	var vy: Vector2 = camera.unproject_position(monitor.get("_bottom_left")) - a
	var size: Vector2 = Vector2(monitor.screen_pixels)
	await mouse(a + ux * (pixel.x / size.x) + vy * (pixel.y / size.y))


func screen_press(device: String, text: String) -> void:
	var monitor: MonitorScreen = (game.get("_monitors") as Dictionary)[device]
	var button: Button = find_button(monitor.screen, text)
	if button == null:
		check("screen button '%s' is there" % text, false)
		return
	await screen_click(device, centre_of(button))


func screen_field(device: String, field: String, text: String) -> void:
	var monitor: MonitorScreen = (game.get("_monitors") as Dictionary)[device]
	var edit: LineEdit = (monitor.screen.get("_fields") as Dictionary)[field]
	await screen_click(device, centre_of(edit))
	await tap(KEY_A, 0, true)
	await tap(KEY_DELETE)
	await type(text)


func console(device: String, text: String) -> void:
	var monitor: MonitorScreen = (game.get("_monitors") as Dictionary)[device]
	# A player clicks somewhere in the black window, not on the one line that takes text.
	var output: Control = monitor.screen.get("_output") as Control
	await screen_click(device, centre_of(output))
	await type(text)
	await tap(KEY_ENTER)


func console_text(device: String) -> String:
	var monitor: MonitorScreen = (game.get("_monitors") as Dictionary)[device]
	return "\n".join(monitor.screen.get("_lines") as PackedStringArray)


func status_text(device: String) -> String:
	var monitor: MonitorScreen = (game.get("_monitors") as Dictionary)[device]
	return (monitor.screen.get("_status") as Label).text


func sit(device: String) -> void:
	var monitor: MonitorScreen = (game.get("_monitors") as Dictionary)[device]
	var view: Transform3D = monitor.sit_view()
	await look(view.origin + view.basis.z * 0.75, monitor.centre())
	await process_frame
	var seen: Interactable = game.call("_look_target") as Interactable
	check("prompt offers to sit at " + device, prompt().begins_with("Sit down"),
			"[%s] target=%s at %s" % [prompt(), seen.kind + " " + seen.target if seen != null else "none", str(player.global_position)])
	await click_world()
	await wait(0.8)
	check("seated at " + device, game.get("_seated_at") == device)


func stand() -> void:
	await tap(KEY_ESCAPE)
	await wait(0.7)
	# A computer that is busy with other things takes longer to lean back.
	var up: bool = await until(func() -> bool: return game.get("_seated_at") == "" and not player.is_away(), 3.0)
	check("standing again", up)


func set_pc(device: String, ip: String, mask: String, gateway: String) -> void:
	await screen_field(device, "ip", ip)
	await screen_field(device, "mask", mask)
	await screen_field(device, "gateway", gateway)
	await screen_press(device, "Apply")
	await process_frame


func cable(from_port: String, to_port: String) -> void:
	await look_at_port(from_port)
	var first: String = prompt()
	await click_world()
	await wait(0.3)
	if str(game.get("_held_fixed_port")) != from_port:
		print("        cable: first end not taken at %s. prompt=[%s] sheet=%s mode=%d mouse=%d" % [from_port, first,
				str(game.get("_open_sheet")), int(game.get("_mode")), int(Pointer.is_held())])
	await look_at_port(to_port)
	var second: String = prompt()
	await click_world()
	await wait(0.5)
	if game.get("_held") != null:
		print("        cable: second end not plugged at %s. prompt=[%s]" % [to_port, second])


func mark_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	var marks: Node3D = game.get("_marks") as Node3D
	if not marks.visible:
		return texts
	for node: Node in marks.find_children("*", "Label3D", true, false):
		if not node.is_queued_for_deletion():
			texts.append((node as Label3D).text)
	return texts


func has_label(under: Node, part: String) -> bool:
	for node: Node in under.find_children("*", "Label", true, false):
		if (node as Label).is_visible_in_tree() and (node as Label).text.contains(part):
			return true
	return false


func measure(label: String) -> void:
	await wait(1.0)
	var frames: int = Engine.get_frames_drawn()
	var start: int = Time.get_ticks_usec()
	await wait(2.0)
	var fps: float = float(Engine.get_frames_drawn() - frames) / (float(Time.get_ticks_usec() - start) / 1000000.0)
	fps_lines.append("%s: %.0f FPS at %dx%d" % [label, fps, root.size.x, root.size.y])


# ---------------------------------------------------------------------------
# The play-through

func _run() -> void:
	await wait(1.5)
	player = game.get_node("Player") as Player
	print("== the note before the game")
	check("a new game opens with the owner's note", sheet("_paper_sheet").is_open and has_label(sheet("_paper_sheet"), "The firm is registered"))
	await shot("00_intro")
	await press(sheet("_paper_sheet"), "Turn the light on")
	await wait(2.0)
	check("the light goes on", not (game.get("_day_card") as Control).visible and not sheet("_paper_sheet").is_open)
	if mode in ["server", "customer"]:
		await _bench_fast()
		await _online_fast()
		_host().submit(NoteSeenCommand.new(Guide.REPLY_KEY + str(int(firm()["day"]))))
		await wait(0.5)
		if mode == "customer":
			await _server_fast()
			await _play_customer()
		else:
			await _play_server()
		print("PLAY_THROUGH passed=%d failed=%d" % [passed, failed])
		await stop_game()
		DirAccess.remove_absolute(GameSettings.path)
		clean_up()
		quit(1 if failed > 0 else 0)
		return
	if mode == "":
		await _play_bench()
		await _measure_presets()
	else:
		await _bench_fast()
	if mode == "late":
		await _online_fast()
	else:
		await _play_online()
	await _play_after_online()
	await _play_menu()
	await _play_save_and_load()
	await _play_start_over()
	await _play_broken_save()
	await _play_loan()

	print("")
	for line: String in fps_lines:
		print(line)
	print("PLAY_THROUGH passed=%d failed=%d" % [passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func _measure_presets() -> void:
	print("== frame rate, from the door looking at the bench")
	for preset: String in ["Low", "Medium", "High", "Ultra"]:
		game.call("_on_graphics_changed", preset)
		player.global_position = Vector3(0.45, 0, 1.6)
		player.set("_yaw", 0.12)
		player.set("_pitch", -0.12)
		await measure(preset)
		await shot("28b_preset_" + preset.to_lower())
	game.call("_on_graphics_changed", GameSettings.graphics_preset)


func _play_bench() -> void:
	var hud: Hud = game.get("_hud") as Hud
	print("== start")
	check("window is %dx%d" % [window_size.x, window_size.y], absi(root.size.x - window_size.x) < 40 and absi(root.size.y - window_size.y) < 60, str(root.size))
	check("mouse is captured", Pointer.is_held())
	await shot("01_start")

	await wait(2.0)
	check("Jocke starts with the first cable", said().contains("one cable from your PC"), said())
	await shot("01b_jocke_intro")
	check("the step card names both ends", hud.step_text().contains("PC-1") and hud.step_text().contains("switch"), hud.step_text())
	check("the room marks the start and the group of free ports",
			mark_texts().has("1  start here") and mark_texts().has("2  then any free port"), str(mark_texts()))
	await read_look("jocke")
	await read_look("step")
	await read_look("marks")
	check("the keys are listed for the first minute", (hud.get("_note") as Control).visible)
	# Miss his line on purpose: look away until it has gone.
	await wait(15.0)
	check("his line has gone", said() == "", said())
	check("the step is still on screen", hud.step_text().contains("PC-1") and hud.step_text().contains("switch"), hud.step_text())
	await shot("01c_line_missed")
	await tap(KEY_F1)
	await wait(0.4)
	check("F1 makes him say it again", said() != "", said())

	print("== walking")
	var before: Vector3 = player.global_position
	key(KEY_W, true)
	await wait(1.0)
	key(KEY_W, false)
	await wait(0.4)
	check("W walks forward", player.global_position.z < before.z - 0.8, str(player.global_position))
	before = player.global_position
	key(KEY_S, true)
	await wait(0.5)
	key(KEY_S, false)
	key(KEY_A, true)
	await wait(0.5)
	key(KEY_A, false)
	key(KEY_D, true)
	await wait(0.25)
	key(KEY_D, false)
	await wait(0.4)
	check("S walks back", player.global_position.z > before.z + 0.2)
	check("A then D move sideways", player.global_position.x < before.x - 0.1)
	var yaw_before: float = player.get("_yaw")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(120, -40)
	Input.parse_input_event(motion)
	await process_frame
	await process_frame
	check("mouse turns the view", absf(float(player.get("_yaw")) - yaw_before) > 0.1)
	# Walls stop the player.
	player.global_position = Vector3(1.0, 0, 2.0)
	player.set("_yaw", -PI * 0.5)
	key(KEY_W, true)
	await wait(1.6)
	key(KEY_W, false)
	await wait(0.3)
	check("the wall stops the player", player.global_position.x < 1.7, str(player.global_position))

	print("== job list")
	var clipboard: Node3D = game.get_node("Firm/Clipboard") as Node3D
	await look(clipboard.global_position + Vector3(0.25, 0, 0.75), clipboard.global_position)
	check("prompt: read the job list", prompt() == "Read the job list", prompt())
	await shot("02_clipboard")
	await click_world()
	await wait(0.5)
	check("job sheet opens", sheet("_jobs_sheet").is_open)
	check("mouse is free on a sheet", not Pointer.is_held())
	await shot("03_jobs_sheet")
	key(KEY_W, true)
	var held_at: Vector3 = player.global_position
	await wait(0.4)
	key(KEY_W, false)
	check("cannot walk while reading", player.global_position.distance_to(held_at) < 0.01)
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("Esc closes the sheet", not sheet("_jobs_sheet").is_open)
	check("Esc did not also open the menu", not sheet("_pause").is_open)
	check("mouse is captured again", Pointer.is_held())
	await click_world()
	await wait(0.4)
	await press(sheet("_jobs_sheet"), "Close")
	await wait(0.4)
	var close_button: Button = find_button(sheet("_jobs_sheet"), "Close")
	check("Close button closes the sheet", not sheet("_jobs_sheet").is_open, "aim=%s rect=%s mouse_mode=%d" % [
			centre_of(close_button) if close_button != null else Vector2.ZERO, close_button.get_global_rect() if close_button != null else Rect2(), int(Pointer.is_held())])

	print("== cables")
	await look_at_port("pc1/eth0")
	check("prompt names PC-1's port", prompt().begins_with("Plug in a new cable"), prompt())
	await shot("04_pc1_port")
	await click_world()
	await wait(0.4)
	check("holding a cable", game.get("_held") != null)
	await process_frame
	check("with a cable in hand only the other end is marked", mark_texts() == PackedStringArray(["any free port here"]), str(mark_texts()))
	check("no cable in the sim yet", (state()["cables"] as Array).is_empty())
	await shot("05_holding")
	await click_world()
	await wait(0.3)
	check("clicking the same port puts the cable away", game.get("_held") == null)
	await click_world()
	await wait(0.3)
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.3)
	check("right click puts the cable away", game.get("_held") == null)
	await click_world()
	await wait(0.3)
	await tap(KEY_ESCAPE)
	await wait(0.3)
	check("Esc puts the cable away, no menu", game.get("_held") == null and not sheet("_pause").is_open)
	await cable("pc1/eth0", "switch/1")
	check("PC-1 is linked to switch port 1", port("pc1", "eth0")["link"] and port("switch", "1")["link"])
	await wait(0.8)
	check("Jocke asks for his own cable", said().contains("Now mine"), said())
	await shot("06_first_cable")
	# A port in use refuses a second plug.
	await look_at_port("pc2/eth0")
	await click_world()
	await wait(0.3)
	await look_at_port("switch/1")
	check("prompt says in use", prompt().begins_with("In use"), prompt())
	await click_world()
	await wait(0.3)
	check("an in-use port refuses the plug", game.get("_held") != null and (state()["cables"] as Array).size() == 1)
	await look_at_port("switch/2")
	await click_world()
	await wait(0.5)
	check("PC-2 is linked to switch port 2", port("pc2", "eth0")["link"] and port("switch", "2")["link"])
	await wait(0.8)
	check("Jocke gives his address", said().contains("192.168.1.20"), said())
	check("Jocke's PC has his address", port("pc2", "eth0")["ip"] == "192.168.1.20")
	check("the note has the numbers he gave", hud.facts_text().contains("192.168.1.20") and hud.facts_text().contains("255.255.255.0"), hud.facts_text())
	check("the room marks the monitor", mark_texts().has("sit down here"), str(mark_texts()))
	check("the keys note has left", not (hud.get("_note") as Control).visible)

	print("== crouch")
	player.global_position = Vector3(0.2, 0, 0.6)
	await wait(0.3)
	var eye: float = player.camera().global_position.y
	key(KEY_CTRL, true)
	await wait(1.0)
	check("Left Ctrl crouches", player.camera().global_position.y < eye - 0.5 and player.is_crouching(), str(player.camera().global_position.y))
	await look_at_port("pc1/eth0", 0.6)
	await shot("07a_crouched")
	key(KEY_CTRL, false)
	await wait(1.0)
	check("letting go stands up", absf(player.camera().global_position.y - eye) < 0.04, str(player.camera().global_position.y))
	await tap(KEY_C)
	await wait(1.0)
	check("C crouches and stays", player.is_crouching())
	await tap(KEY_C)
	await wait(1.0)
	check("C again stands up", not player.is_crouching() and absf(player.camera().global_position.y - eye) < 0.04)
	# Ask him, from across the room.
	var jocke: Node3D = game.get_node("Firm/Jocke") as Node3D
	await look(Vector3(0.2, 0, -0.6), jocke.global_position + Vector3(0, 0.95, 0))
	check("prompt: ask Jocke", prompt() == "Ask Jocke what is next", prompt())
	await click_world()
	await wait(0.4)
	check("asked, he says it another way", said().contains("anything except 20"), said())
	await shot("07b_ask_jocke")
	await look(Vector3(1.0, 0, -0.75), jocke.global_position + Vector3(0.25, 0.85, 0))
	await shot("07c_jocke_side")
	await look(Vector3(0.15, 0, -2.3), jocke.global_position + Vector3(0.1, 0.95, 0))
	await shot("07d_jocke_other_side")
	await look(Vector3(0.2, 0, -0.6), jocke.global_position + Vector3(0, 0.95, 0))
	for i: int in 5:
		await click_world()
	await wait(0.3)
	check("asking five times fast still gives one line", said().contains("anything except 20"), said())
	# His screen is his.
	var monitor2: MonitorScreen = (game.get("_monitors") as Dictionary)["pc2"]
	await look(Vector3(0.9, 0, -0.9), monitor2.centre())
	check("PC-2's screen is not offered", not prompt().begins_with("Sit down"), prompt())
	# Sitting down while holding a cable is refused.
	await look_at_port("switch/9")
	await click_world()
	await wait(0.3)
	var monitor1: MonitorScreen = (game.get("_monitors") as Dictionary)["pc1"]
	var view1: Transform3D = monitor1.sit_view()
	await look(view1.origin + view1.basis.z * 0.35, monitor1.centre())
	await click_world()
	await wait(0.4)
	check("cannot sit down holding a cable", game.get("_seated_at") == "")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.3)
	# Repeated fast clicks on a port.
	await look_at_port("switch/12")
	for i: int in 6:
		await click_world()
	await wait(0.4)
	check("six fast clicks leave nothing behind", game.get("_held") == null and (state()["cables"] as Array).size() == 2
			and game.get_node("Cables").get_child_count() == 2, str(game.get_node("Cables").get_child_count()))
	await shot("07_two_cables")

	print("== PC-1 screen")
	await sit("pc1")
	await shot("08_seated")
	var input1: LineEdit = monitor1.screen.get("_input") as LineEdit
	var fields1: Dictionary = monitor1.screen.get("_fields") as Dictionary
	check("sitting down puts the cursor where the step is", (fields1["ip"] as LineEdit).has_focus())
	var screen_left: float = player.camera().unproject_position(monitor1.get("_top_left")).x
	var sticky: Control = hud.get("_sticky") as Control
	var card: Control = hud.get("_card") as Control
	check("the note stays beside the screen", sticky.visible and sticky.get_global_rect().end.x < screen_left,
			"%s vs %.0f" % [sticky.get_global_rect(), screen_left])
	check("the step card stays beside the screen", card.visible and card.get_global_rect().end.x < screen_left,
			"%s vs %.0f" % [card.get_global_rect(), screen_left])
	await screen_click("pc1", centre_of(monitor1.screen.get("_output") as Control))
	check("a click in the black window puts the cursor there", input1.has_focus())
	await tap(KEY_F1)
	await wait(0.4)
	check("F1 works at the screen and types nothing", said().contains("anything except 20") and input1.text == "", said())
	await console("pc1", "help")
	check("help lists ping", console_text("pc1").contains("ping <address>"))
	await console("pc1", "ipconfig")
	check("ipconfig shows not set and link", console_text("pc1").contains("not set") and console_text("pc1").contains(": link"))
	await console("pc1", "dir")
	check("unknown command is explained", console_text("pc1").contains("'dir' is not a command here"))
	await console("pc1", "ping")
	check("ping with no target is explained", console_text("pc1").contains("Use it like this"))
	await console("pc1", "ping pc2")
	await wait(0.3)
	check("ping to a name is explained", console_text("pc1").split("\n").size() > 0 and not console_text("pc1").ends_with("ping pc2"))
	await shot("09_console_errors")
	await console("pc1", "cls")
	check("cls clears", console_text("pc1").strip_edges() == "")
	await tap(KEY_UP)
	await tap(KEY_UP)
	check("up arrow recalls history", input1.text == "ping pc2", input1.text)
	await tap(KEY_DOWN)
	await tap(KEY_DOWN)
	check("down arrow returns to an empty line", input1.text == "", input1.text)
	# Tab moves between the fields.
	await screen_click("pc1", centre_of(fields1["ip"] as LineEdit))
	await tap(KEY_TAB)
	check("Tab moves to the mask field", (fields1["mask"] as LineEdit).has_focus())
	await tap(KEY_TAB)
	check("Tab moves on to the gateway field", (fields1["gateway"] as LineEdit).has_focus())
	# Wrong input in Network settings.
	await set_pc("pc1", "192.168.1.999", "255.255.255.0", "")
	check("a bad address is refused with a sentence", status_text("pc1").begins_with("Not set."), status_text("pc1"))
	check("the address is not applied", port("pc1", "eth0")["ip"] == "")
	await shot("10_bad_address")
	await set_pc("pc1", "192.168.1.10", "255.0.255.0", "")
	check("a bad mask is refused", status_text("pc1").begins_with("Not set."), status_text("pc1"))
	await set_pc("pc1", "192.168.1.10", "255.255.255.0", "192.168.5.1")
	check("a gateway off the network is refused", status_text("pc1").begins_with("Not set."), status_text("pc1"))
	await screen_press("pc1", "Revert")
	var ip_field: LineEdit = (monitor1.screen.get("_fields") as Dictionary)["ip"]
	check("Revert puts back what the PC uses", ip_field.text == "" and status_text("pc1") == "")
	await screen_field("pc1", "ip", "19a2.x16b8")
	check("letters cannot be typed in an address", ip_field.text == "192.168", ip_field.text)
	# The wrong network is accepted, and explained at once.
	await set_pc("pc1", "192.168.0.10", "255.255.255.0", "")
	await wait(1.5)
	check("an address on another network is accepted", port("pc1", "eth0")["ip"] == "192.168.0.10")
	check("the screen says which network that is", status_text("pc1").contains("192.168.0.0 to 192.168.0.255"), status_text("pc1"))
	check("Jocke says the networks differ", said().contains("192.168.0") and said().contains("192.168.1"), said())
	check("the step card says what to change", hud.step_text().contains("another network"), hud.step_text())
	check("the note puts the two addresses side by side", hud.facts_text().contains("192.168.0.10") and hud.facts_text().contains("192.168.1.20"), hud.facts_text())
	await shot("11a_wrong_network")
	await set_pc("pc1", "192.168.1.10", "255.255.255.0", "")
	check("PC-1 has 192.168.1.10", port("pc1", "eth0")["ip"] == "192.168.1.10", status_text("pc1"))
	for i: int in 3:
		await screen_press("pc1", "Apply")
	check("Apply again changes nothing", port("pc1", "eth0")["ip"] == "192.168.1.10" and status_text("pc1").begins_with("OK"))
	await shot("11_address_set")
	# A ping that fails: nothing has this address.
	await console("pc1", "ping 192.168.1.99")
	await wait(1.6)
	check("the failed ping says so", console_text("pc1").contains("0 received"), console_text("pc1"))
	check("Jocke comments on the failure", said().contains("Nobody home"), said())
	await shot("12_ping_failed")
	await screen_press("pc1", "Why? Show the trace")
	await wait(0.8)
	check("Why? opens the trace sheet", sheet("_trace_sheet").is_open)
	check("the trace starts with the plain sentence", has_label(sheet("_trace_sheet"), str((game.get("_last_ping") as Dictionary)["plain"])))
	await shot("13_trace_sheet")
	await press(sheet("_trace_sheet"), "Reality note")
	await wait(0.5)
	check("the trace's note opens", sheet("_note_sheet").is_open and not sheet("_trace_sheet").visible)
	await shot("14_note_ping")
	await back_from_note("_trace_sheet")
	var show: Button = find_button(sheet("_trace_sheet"), "Show in the room")
	if show != null:
		await mouse(centre_of(show))
		await wait(1.2)
		check("Show in the room stands up and plants a marker", game.get("_seated_at") == "" and (game.get("_flags") as Array).size() > 0)
		await shot("15_marker_in_room")
	else:
		print("  note  this failure has no place to show in the room")
		await tap(KEY_ESCAPE)
		await wait(0.4)
		await stand()
	# Notes from the PC windows.
	await sit("pc1")
	var notes: Array[Node] = monitor1.screen.find_children("*", "Button", true, false).filter(
			func(node: Node) -> bool: return (node as Button).text == "Reality note")
	await screen_click("pc1", centre_of((notes[0] as Button)))
	await wait(0.5)
	check("Network settings note opens", sheet("_note_sheet").is_open)
	await shot("16_note_static")
	await press(sheet("_note_sheet"), "Close")
	await wait(0.4)
	await screen_press("pc1", "Stand up")
	await wait(0.7)
	check("the Stand up button works", game.get("_seated_at") == "")

	print("== a duplicate address, then job 1")
	await sit("pc1")
	await set_pc("pc1", "192.168.1.20", "255.255.255.0", "")
	check("PC-1 can take Jocke's address", port("pc1", "eth0")["ip"] == "192.168.1.20", status_text("pc1"))
	await console("pc1", "ping 192.168.1.30")
	await wait(1.8)
	await shot("18_duplicate")
	check("a duplicate address is named", (game.get("_last_ping") as Dictionary)["code"] == "DUPLICATE_IP", str((game.get("_last_ping") as Dictionary)["code"]))
	check("Jocke wants his address back", said().contains("that one's mine"), said())
	await set_pc("pc1", "192.168.1.10", "255.255.255.0", "")
	await console("pc1", "ping 192.168.1.20")
	await wait(0.6)
	check("the prompt waits during a ping", not input1.editable)
	await wait(0.7)
	await stand()
	await wait(0.2)
	await shot("19_packets")
	await wait(3.2)
	check("job 1 is ticked", (game.get("_jobs_done") as Array)[0])
	check("Jocke moves on to the router", said().contains("router on the shelf"), said())
	var trace: Node3D = game.get_node("Firm/TracePaper") as Node3D
	await look(trace.global_position + Vector3(0.1, 0, 0.7), trace.global_position)
	check("the trace paper is on the bench", trace.visible and prompt() == "Read the last trace", prompt())
	await shot("20_trace_paper")
	await click_world()
	await wait(0.5)
	check("the paper opens the last trace", sheet("_trace_sheet").is_open)
	await shot("21_trace_ok")
	await tap(KEY_ESCAPE)
	await wait(0.4)

	print("== router and job 2")
	await cable("router/eth0", "switch/3")
	check("router ETH 0 is linked", port("router", "eth0")["link"])
	var router: Node3D = (game.get("_devices") as Dictionary)["router"] as Node3D
	await look(router.global_position + Vector3(0.1, 0, 0.8), router.global_position + Vector3(0, 0.05, 0))
	check("prompt: router settings", prompt() == "Router settings", prompt())
	await shot("22_router")
	await click_world()
	await wait(0.5)
	check("router sheet opens", sheet("_router_sheet").is_open)
	var paper: Control = sheet("_router_sheet").get("_paper") as Control
	check("the note stays beside the router sheet", sticky.is_visible_in_tree() and not sticky.get_global_rect().intersects(paper.get_global_rect()),
			"%s vs %s" % [sticky.get_global_rect(), paper.get_global_rect()])
	check("the note has the router's number", hud.facts_text().contains("192.168.1.1"), hud.facts_text())
	var edits: Array[Node] = sheet("_router_sheet").find_children("*", "LineEdit", true, false)
	check("router sheet has four fields", edits.size() == 4, str(edits.size()))
	await mouse(centre_of((edits[0] as LineEdit)))
	await type("192.168.1.10")
	await mouse(centre_of((edits[1] as LineEdit)))
	await type("255.255.255.0")
	await press(sheet("_router_sheet"), "Apply")
	await wait(0.3)
	await shot("23_router_set")
	check("router takes an address (even PC-1's)", port("router", "eth0")["ip"] == "192.168.1.10")
	await mouse(centre_of((edits[0] as LineEdit)))
	await tap(KEY_A, 0, true)
	await type("192.168.1.1")
	await mouse(centre_of((edits[2] as LineEdit)))
	await type("192.168.1.200")
	await mouse(centre_of((edits[3] as LineEdit)))
	await type("255.255.255.0")
	await press(sheet("_router_sheet"), "Apply")
	await wait(0.3)
	check("ETH 0 is 192.168.1.1", port("router", "eth0")["ip"] == "192.168.1.1")
	check("ETH 1 on the same network is refused", port("router", "eth1")["ip"] == "")
	await shot("24_router_same_network")
	await press(sheet("_router_sheet"), "Revert")
	await wait(0.2)
	check("Revert clears the refused row", (edits[2] as LineEdit).text == "", (edits[2] as LineEdit).text)
	await press(sheet("_router_sheet"), "Reality note")
	await wait(0.5)
	check("router note opens", sheet("_note_sheet").is_open)
	await shot("25_note_router")
	await back_from_note("_router_sheet")
	await tap(KEY_ESCAPE)
	await wait(0.4)
	await sit("pc1")
	await console("pc1", "ping 192.168.1.1")
	await wait(4.3)
	check("job 2 is ticked", (game.get("_jobs_done") as Array)[1], console_text("pc1"))
	# Job 3 without gateways first: the failure must be traceable.
	await stand()

	print("== second network and job 3")
	await look_at_port("switch/2")
	check("prompt: pull the plug", prompt().begins_with("Pull the plug"), prompt())
	await click_world()
	await wait(0.4)
	check("pulling the plug drops the link", not port("pc2", "eth0")["link"] and game.get("_held") != null)
	await shot("26_pulled")
	await look_at_port("router/eth1")
	await click_world()
	await wait(0.5)
	check("PC-2 is on router ETH 1", port("router", "eth1")["link"] and port("pc2", "eth0")["link"])
	await look(router.global_position + Vector3(0.1, 0, 0.8), router.global_position + Vector3(0, 0.05, 0))
	await click_world()
	await wait(0.5)
	edits = sheet("_router_sheet").find_children("*", "LineEdit", true, false)
	check("Jocke moved his PC to the new network", port("pc2", "eth0")["ip"] == "192.168.2.20"
			and str(state()["devices"]["pc2"]["gateway"]) == "192.168.2.1")
	await mouse(centre_of((edits[2] as LineEdit)))
	await type("192.168.2.5")
	await mouse(centre_of((edits[3] as LineEdit)))
	await type("255.255.255.0")
	await tap(KEY_ENTER)
	await wait(0.3)
	check("Enter applies ETH 1", port("router", "eth1")["ip"] == "192.168.2.5")
	await tap(KEY_ESCAPE)
	await wait(0.4)
	await sit("pc1")
	await console("pc1", "ping 192.168.2.20")
	await wait(1.6)
	check("no gateway is named", (game.get("_last_ping") as Dictionary)["code"] == "NO_GATEWAY", str((game.get("_last_ping") as Dictionary)["code"]))
	await set_pc("pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	await console("pc1", "ping 192.168.2.20")
	await wait(1.6)
	check("no return route is named", (game.get("_last_ping") as Dictionary)["code"] == "NO_RETURN_ROUTE", str((game.get("_last_ping") as Dictionary)["code"]))
	check("Jocke points at the far end", said().contains("far end's gateway"), said())
	await screen_press("pc1", "Why? Show the trace")
	await wait(0.5)
	await shot("27_trace_no_return")
	await tap(KEY_ESCAPE)
	await wait(0.4)
	await stand()
	await look(router.global_position + Vector3(0.1, 0, 0.8), router.global_position + Vector3(0, 0.05, 0))
	await click_world()
	await wait(0.5)
	edits = sheet("_router_sheet").find_children("*", "LineEdit", true, false)
	await mouse(centre_of((edits[2] as LineEdit)))
	await tap(KEY_A, 0, true)
	await type("192.168.2.1")
	await press(sheet("_router_sheet"), "Apply")
	await wait(0.3)
	check("ETH 1 is corrected", port("router", "eth1")["ip"] == "192.168.2.1")
	await tap(KEY_ESCAPE)
	await wait(0.4)
	await sit("pc1")
	await console("pc1", "ping 192.168.2.20")
	await wait(1.2)
	await stand()
	player.global_position = Vector3(0.3, 0, -0.9)
	player.set("_yaw", 0.25)
	player.set("_pitch", -0.3)
	await wait(0.3)
	await shot("28_packets_through_router")
	await wait(3.2)
	check("job 3 is ticked", (game.get("_jobs_done") as Array)[2])


# ---------------------------------------------------------------------------
# More helpers, for the stage where the garage gets online

func firm() -> Dictionary:
	return state()["firm"] as Dictionary


func device(id: String) -> Dictionary:
	return state()["devices"][id] as Dictionary


func step() -> String:
	return str(game.get("_guide_step"))


func line_text() -> String:
	var hud: Hud = game.get("_hud") as Hud
	var line: Control = hud.get("_line") as Control
	return (hud.get("_line_label") as Label).text if line.visible else ""


## Numbered on from the pictures of the first week.
func snap(file_name: String) -> void:
	await shot("%02d_%s" % [shot_number, file_name])
	shot_number += 1


func until(condition: Callable, seconds: float = 6.0) -> bool:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if bool(condition.call()):
			return true
		await process_frame
	return bool(condition.call())


## The slip that explains one of the papers on the screen comes up, holds everything else, and
## goes away with the space bar.
func read_look(which: String, seconds: float = 14.0) -> void:
	var slip: FirstLook = game.get("_first_look") as FirstLook
	var came: bool = await until(func() -> bool: return slip.is_open and str(slip.get_meta("which")) == which, seconds)
	check("the slip about '%s' comes up" % which, came)
	if not came:
		return
	await wait(0.7)
	await snap("look_" + which)
	var was: Vector3 = player.global_position
	key(KEY_W, true)
	await wait(0.3)
	key(KEY_W, false)
	check("nobody walks while it is up", player.global_position.distance_to(was) < 0.01 and slip.is_open)
	await tap(KEY_SPACE)
	await wait(0.2)
	check("the space bar takes it away", not slip.is_open and (firm()["seen"] as Dictionary).has("look_" + which))


## The guide reaches a step and Jocke says its line.
func expect_step(wanted: String, line_part: String) -> void:
	var reached: bool = await until(func() -> bool: return step() == wanted, 6.0)
	check("the step is " + wanted, reached, step())
	# He finishes his sentence first, and the longest takes a while.
	var heard: bool = await until(func() -> bool: return said().contains(line_part), 18.0)
	check("Jocke's line for " + wanted, heard, "[%s]" % said())


func expect_said(what: String, line_part: String, seconds: float = 9.0) -> void:
	var heard: bool = await until(func() -> bool: return said().contains(line_part), seconds)
	check(what, heard, "[%s]" % said())


func spot_under(node: Node) -> Interactable:
	for child: Node in node.find_children("*", "Node3D", true, false):
		if child is Interactable and (child as Interactable).kind != "port":
			return child as Interactable
	return null


## Stand `from` away from a thing in the room and look at the point that is clicked.
func aim(node_name: String, from: Vector3) -> void:
	var node: Node3D = game.find_child(node_name, true, false) as Node3D
	var spot: Interactable = spot_under(node)
	var at: Vector3 = spot.global_position if spot != null else node.global_position
	await look(at + from, at)
	await process_frame
	await process_frame


func use_thing(node_name: String, from: Vector3, wanted_prompt: String, sheet_name: String) -> void:
	await aim(node_name, from)
	check("prompt: " + wanted_prompt, prompt() == wanted_prompt, "[%s] from %s" % [prompt(), str(player.global_position)])
	await click_world()
	await wait(0.5)
	check("the click opens " + sheet_name, sheet(sheet_name).is_open)


## A note that was opened from a page lies on top of it, and closing it leads back there.
func back_from_note(under: String) -> void:
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("Esc closes the note and leads back to " + under, not sheet("_note_sheet").is_open and sheet(under).is_open and sheet(under).visible
			and game.get("_open_sheet") == sheet(under) and not Pointer.is_held())


func esc_closes(sheet_name: String) -> void:
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("Esc closes " + sheet_name + " and nothing else opens", not sheet(sheet_name).is_open and not sheet("_pause").is_open
			and (Pointer.is_held() or str(game.get("_seated_at")) != ""))


func fill(edit: LineEdit, text: String) -> void:
	await mouse(centre_of(edit))
	await tap(KEY_A, 0, true)
	await tap(KEY_DELETE)
	await type(text)


func button_starting(under: Node, start: String) -> Button:
	for node: Node in under.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and button.text.strip_edges().begins_with(start):
			return button
	return null


func button_with(under: Node, text: String, meta: String, value: String) -> Button:
	for node: Node in under.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and button.has_meta(meta) and str(button.get_meta(meta)) == value \
				and (text == "" or button.text.strip_edges() == text):
			return button
	return null


func orders_of(item: String, order_state: String = "") -> Array:
	var found: Array = []
	for raw: Variant in firm()["orders"] as Array:
		var order: Dictionary = raw as Dictionary
		if str(order["item"]) == item and (order_state == "" or str(order["state"]) == order_state):
			found.append(order)
	return found


func ping_done(device_id: String = "pc1") -> void:
	var monitor: MonitorScreen = (game.get("_monitors") as Dictionary)[device_id]
	var input: LineEdit = monitor.screen.get("_input") as LineEdit
	await wait(0.4)
	await until(func() -> bool: return input.editable, 10.0)
	await wait(0.3)


func last_code() -> String:
	return str((game.get("_last_ping") as Dictionary).get("code", ""))


const CALENDAR_FROM := Vector3(0.9, 0, 0.55)
const BENCH_FROM := Vector3(0.1, 0, 0.75)


## Open the calendar and press one of its two buttons. Checks the card between two
## evenings and returns what it said.
func go_home(button_start: String, picture: String, clicks: int = 1) -> String:
	if not sheet("_calendar_sheet").is_open:
		await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	var button: Button = button_starting(sheet("_calendar_sheet"), button_start)
	if button == null:
		check("calendar button '%s' is there" % button_start, false)
		return ""
	var at: Vector2 = centre_of(button)
	for i: int in clicks:
		await mouse(at)
	var card: Control = game.get("_day_card") as Control
	var label: Label = game.get("_day_label") as Label
	await until(func() -> bool: return label.text != "", 4.0)
	var hud: Hud = game.get("_hud") as Hud
	check("nobody talks before the evening begins", hud.spoken_text() == "", hud.spoken_text())
	var text: String = label.text
	var start: Transform3D = game.get("_start_place") as Transform3D
	check("the card between two evenings is up", card.visible and text != "" and not sheet("_calendar_sheet").is_open, text)
	check("the player is back at the start place", player.global_position.distance_to(start.origin) < 0.05, str(player.global_position))
	key(KEY_W, true)
	await wait(0.5)
	key(KEY_W, false)
	check("no walking while the card is up", player.global_position.distance_to(start.origin) < 0.05, str(player.global_position))
	await click_world()
	await tap(KEY_ESCAPE)
	check("no clicking and no menu while the card is up", game.get("_open_sheet") == null and not sheet("_pause").is_open)
	if picture != "":
		await snap(picture)
	await until(func() -> bool: return not bool(game.get("_day_busy")), 20.0)
	await wait(0.2)
	check("the evening starts: the card is gone and the player can move", not card.visible and player.can_walk and player.can_look
			and Pointer.is_held())
	return text


func carry_box(box_name: String, device_id: String, place_from: Vector3) -> void:
	await aim(box_name, Vector3(0.05, 0, -0.9))
	check("prompt: pick up the box", prompt() == ("Pick up the server" if device_id == "server" else "Pick up the box from Datorhallen"), "[%s]" % prompt())
	await click_world()
	await wait(0.4)
	check("carrying " + box_name, game.get("_carry") == game.find_child(box_name, true, false) and player.carrying)
	var spot: Interactable = (game.get("_place_spots") as Dictionary)[device_id]
	await look(spot.global_position + place_from, spot.global_position)
	await wait(0.3)


func start_game() -> void:
	var scene: PackedScene = load("res://game/garage/garage.tscn") as PackedScene
	game = scene.instantiate() as GarageGame
	root.add_child(game)
	await wait(1.5)
	player = game.get_node("Player") as Player
	if OS.has_environment("AIM_CHECK"):
		if _aim_checker == null:
			_aim_checker = (load("res://tests/aim_check.gd") as GDScript).new() as Node
			_aim_checker.set("play_test", self)
			root.add_child(_aim_checker)
		_aim_checker.set("game", game)


func stop_game() -> void:
	game.queue_free()
	for i: int in 4:
		await process_frame
	game = null


func clean_up() -> void:
	for path: String in [SAVE, SAVE + ".tmp", SAVE + ".tmp2", SAVE + ".old", SAVE_DIR.path_join("save_broken.json")]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(SAVE_DIR)


# ---------------------------------------------------------------------------
# The first week through the host, for a run that starts later

func _bench_fast() -> void:
	var h: GameHost = game.get("_host") as GameHost
	h.submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	h.submit(ConnectCableCommand.new("pc2/eth0", "switch/2"))
	await wait(0.3)
	h.submit(SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0", ""))
	h.submit(PingCommand.new("pc1", "192.168.1.20"))
	h.submit(ConnectCableCommand.new("router/eth0", "switch/3"))
	h.submit(SetRouterPortCommand.new("eth0", "192.168.1.1", "255.255.255.0"))
	h.submit(PingCommand.new("pc1", "192.168.1.1"))
	h.submit(DisconnectCableCommand.new(int(port("pc2", "eth0")["cable_id"])))
	h.submit(ConnectCableCommand.new("pc2/eth0", "router/eth1"))
	await wait(0.3)
	h.submit(SetRouterPortCommand.new("eth1", "192.168.2.1", "255.255.255.0"))
	h.submit(SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1"))
	h.submit(PingCommand.new("pc1", "192.168.2.20"))
	await wait(0.5)
	check("the bench jobs are done", (state()["jobs"] as Array)[2])


func _online_fast() -> void:
	var h: GameHost = game.get("_host") as GameHost
	h.submit(NoteSeenCommand.new("micke_mail"))
	h.submit(OrderFibreCommand.new("villa"))
	h.submit(EndDayCommand.new(int(firm()["next"]["day"])))
	var order: Dictionary = h.submit(OrderItemCommand.new("r5"))
	h.submit(EndDayCommand.new(-1))
	h.submit(PlaceDeviceCommand.new(int(order["order_id"])))
	h.submit(ConnectCableCommand.new("fibre/lan", "router5/wan"))
	h.submit(DisconnectCableCommand.new(int(port("router", "eth0")["cable_id"])))
	h.submit(ConnectCableCommand.new("switch/3", "router5/lan1"))
	h.submit(DisconnectCableCommand.new(int(port("pc2", "eth0")["cable_id"])))
	h.submit(ConnectCableCommand.new("pc2/eth0", "switch/2"))
	await wait(0.3)
	h.submit(StoreDeviceCommand.new("router"))
	h.submit(SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"))
	h.submit(SetInternetCommand.new("router5", "auto"))
	h.submit(PingCommand.new("pc1", "203.0.113.1"))
	h.submit(SetNatCommand.new("router5", false))
	h.submit(PingCommand.new("pc1", "203.0.113.1"))
	h.submit(SetNatCommand.new("router5", true))
	h.submit(PingCommand.new("pc1", "198.51.100.10"))
	h.submit(NoteSeenCommand.new("ping_out"))
	h.submit(PingCommand.new("pc1", "stadsnat.example"))
	h.submit(SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1", "198.51.100.53"))
	h.submit(PingCommand.new("pc1", "stadsnat.example"))
	await wait(1.0)
	check("the garage is online", firm()["online"] == [true, true, true, true], str(firm()["online"]))


# ---------------------------------------------------------------------------
# Getting online, played

func _play_online() -> void:
	var hud: Hud = game.get("_hud") as Hud
	var h: GameHost = game.get("_host") as GameHost
	var devices: Dictionary = game.get("_devices") as Dictionary
	var clipboard: Node3D = game.get_node("Firm/Clipboard") as Node3D

	print("== the request")
	await expect_step("request", "Micke, a mate of mine")
	check("the step card says to read the mail", hud.step_text().contains("Read Micke's mail"), hud.step_text())
	check("the room marks the printed mail", mark_texts().has("read this"), str(mark_texts()))
	check("the game has saved by itself, in the test's own file", FileAccess.file_exists(SAVE))
	await look(clipboard.global_position + Vector3(0.25, 0, 0.75), clipboard.global_position)
	check("the clipboard in the room has turned to its second page", (game.get("_clipboard_heading") as Label3D).text.contains("2")
			and (game.get("_job_labels") as Array)[0].text.contains("Fibre in the garage"), (game.get("_clipboard_heading") as Label3D).text)
	await snap("clipboard_page_2")
	var jobs_prompt: String = "[%s] mouse=%d focus=%s" % [prompt(), int(Pointer.is_held()), str(DisplayServer.window_is_focused())]
	await click_world()
	await wait(0.5)
	var jobs_sheet: Sheet = sheet("_jobs_sheet")
	check("the job sheet opens on the new page", jobs_sheet.is_open and int(jobs_sheet.call("current_page")) == 1
			and has_label(jobs_sheet, "Fibre in the garage") and has_label(jobs_sheet, "Page 2 of 2"), jobs_prompt)
	await snap("jobs_page_2")
	await press(jobs_sheet, "Back to page 1")
	await wait(0.5)
	check("the corner turns back to the first week", int(jobs_sheet.call("current_page")) == 0 and has_label(jobs_sheet, "PC-2 answers PC-1"))
	await snap("jobs_page_1_done")
	await press(jobs_sheet, "On to page 2")
	await wait(0.5)
	check("and forward again", int(jobs_sheet.call("current_page")) == 1)
	await esc_closes("_jobs_sheet")

	await use_thing("MickeMail", BENCH_FROM, "Read the printed mail", "_paper_sheet")
	check("the mail is Micke's", has_label(sheet("_paper_sheet"), "tja jocke") and has_label(sheet("_paper_sheet"), "/micke"))
	var paper_back: Control = sheet("_paper_sheet").get("_paper") as Control
	check("the mail fits on the screen", paper_back.get_global_rect().size.y <= root.get_visible_rect().size.y, str(paper_back.get_global_rect()))
	await snap("micke_mail")
	await esc_closes("_paper_sheet")
	await expect_step("order_fibre", "Internet first")
	await use_thing("MickeMail", BENCH_FROM, "Read the printed mail", "_paper_sheet")
	await press(sheet("_paper_sheet"), "Close")
	await wait(0.4)
	check("the mail can be read again, and Close closes it", not sheet("_paper_sheet").is_open and step() == "order_fibre")

	print("== the leaflet")
	check("the room marks the leaflet", mark_texts().has("the leaflet"), str(mark_texts()))
	GameSettings.guidance = false
	game.call("_refresh_guide")
	await process_frame
	check("with guidance off the leaflet has no mark", mark_texts().is_empty(), str(mark_texts()))
	GameSettings.guidance = true
	game.call("_refresh_guide")
	var isp: Sheet = sheet("_isp_sheet")
	await use_thing("Leaflet", BENCH_FROM, "Read the leaflet from Gästrike Stadsnät", "_isp_sheet")
	check("the leaflet lists the three plans", has_label(isp, "Bas") and has_label(isp, "Villa") and has_label(isp, "Företag"))
	check("the leaflet fits on the screen", (isp.get("_paper") as Control).get_global_rect().size.y <= root.get_visible_rect().size.y,
			str((isp.get("_paper") as Control).get_global_rect()))
	await snap("leaflet")
	await press(isp, "Post the slip")
	await wait(0.3)
	check("posting with nothing ticked is refused with a sentence", has_label(isp, "No box is ticked") and str(firm()["fibre"]["state"]) == "none")
	await snap("leaflet_nothing_ticked")
	await esc_closes("_isp_sheet")
	await use_thing("Leaflet", BENCH_FROM, "Read the leaflet from Gästrike Stadsnät", "_isp_sheet")
	var villa: Button = button_with(isp, "", "plan", "villa")
	check("the slip has a box for Villa", villa != null)
	await mouse(centre_of(villa))
	check("the box is ticked", villa.button_pressed)
	var post: Button = find_button(isp, "Post the slip")
	var post_at: Vector2 = centre_of(post)
	for i: int in 3:
		await mouse(post_at)
	await wait(0.5)
	check("the fibre is ordered once, with Villa", str(firm()["fibre"]["state"]) == "ordered" and str(firm()["fibre"]["plan"]) == "villa", str(firm()["fibre"]))
	check("nothing is paid before the installer comes", int(firm()["money"]) == 8000 and (firm()["book"] as Array).size() == 1, str(firm()["book"]))
	check("the leaflet is posted, and nobody knows the day yet", has_label(isp, "Posted.") and not has_label(isp, "11 February") and find_button(isp, "Post the slip") == null)
	await snap("leaflet_posted")
	await esc_closes("_isp_sheet")
	await expect_step("router_full", "they're coming on Monday 11 February")
	await expect_said("Jocke remarks on a plan without its own address", "the address isn't yours", 30.0)
	await snap("jocke_plan_not_fixed")

	print("== the calendar")
	# The router can be ordered the same evening. This player goes home without it.
	check("the room marks the price list the same evening", mark_texts().has("the price list"), str(mark_texts()))
	var calendar: Sheet = sheet("_calendar_sheet")
	await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	check("the calendar names the waiting day", button_starting(calendar, "Go home until Monday 11 February") != null
			and has_label(calendar, "Today is Monday 28 January"))
	await snap("calendar")
	await esc_closes("_calendar_sheet")
	check("Esc on the calendar ends no day", int(firm()["day"]) == 0)
	var card_text: String = await go_home("Only until tomorrow", "day_card", 3)
	check("going home once is one day, however often it is clicked", int(firm()["day"]) == 1 and card_text.begins_with("Tuesday 29 January"), "%d %s" % [int(firm()["day"]), card_text])
	check("the fibre box is not there yet", not (devices["fibre"] as Node3D).visible and not (game.find_child("IspLetter", true, false) as Node3D).visible)
	card_text = await go_home("Go home until Monday 11 February", "day_card_installer")
	check("the skip lands on the installation day", int(firm()["day"]) == 14 and card_text.begins_with("Monday 11 February")
			and card_text.contains("installer"), "%d %s" % [int(firm()["day"]), card_text])
	check("the fibre is in and the first job is ticked", str(firm()["fibre"]["state"]) == "installed" and bool(firm()["online"][0]))
	check("the fibre box and the letter are on the wall", (devices["fibre"] as Node3D).visible and (game.find_child("IspLetter", true, false) as Node3D).visible)
	await expect_step("router_full", "The installer's been")
	check("the room marks the price list", mark_texts().has("the price list"), str(mark_texts()))
	await snap("installed_from_the_door")
	var fibre_view: Node3D = devices["fibre"] as Node3D
	await look(fibre_view.global_position + Vector3(-0.25, 0, 1.0), fibre_view.global_position + Vector3(0.12, -0.05, 0))
	await snap("fibre_box_and_letter")

	print("== the cash book and the letter")
	var cash: Sheet = sheet("_cashbook_sheet")
	await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_cashbook_sheet")
	check("the cash book has the connection fee", has_label(cash, "connection fee") and has_label(cash, PaperTheme.number(995))
			and has_label(cash, PaperTheme.number(7005)) and int(firm()["money"]) == 7005, str(firm()["book"]))
	await snap("cash_book")
	await esc_closes("_cashbook_sheet")
	await use_thing("IspLetter", Vector3(-0.1, 0, 0.9), "Read the letter from Gästrike Stadsnät", "_paper_sheet")
	check("the letter is the one for a plan without fixed numbers", has_label(sheet("_paper_sheet"), "GÄSTRIKE STADSNÄT")
			and has_label(sheet("_paper_sheet"), "automatically") and not has_label(sheet("_paper_sheet"), "IP address:")
			and has_label(sheet("_paper_sheet"), "Villa"))
	var typed: Node3D = (game.find_child("IspLetter", true, false) as Node3D).get_node_or_null("Values") as Node3D
	check("the letter on the wall has no typed numbers either", typed != null and not typed.visible)
	await snap("letter_auto")
	await esc_closes("_paper_sheet")

	print("== the old router is full")
	await look_at_port("fibre/lan")
	check("prompt names the fibre box", prompt() == "Plug in a new cable: the fibre box", "[%s] from %s" % [prompt(), str(player.global_position)])
	await snap("fibre_port")
	await click_world()
	await wait(0.4)
	check("a cable starts at the fibre box", str(game.get("_held_fixed_port")) == "fibre/lan")
	await look_at_port("router/eth0")
	check("the old router's port says in use", prompt().begins_with("In use"), prompt())
	await click_world()
	await wait(0.4)
	check("the full router refuses the fibre cable", str(game.get("_held_fixed_port")) == "fibre/lan")
	await click_world(MOUSE_BUTTON_RIGHT)

	print("== the price list")
	var shop: Sheet = sheet("_shop_sheet")
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	check("the price list has the three things", has_label(shop, "Tallnet R5") and has_label(shop, "Tallnet R5G") and has_label(shop, "Tallnet S8"))
	check("the price list fits on the screen", (shop.get("_paper") as Control).get_global_rect().size.y <= root.get_visible_rect().size.y,
			str((shop.get("_paper") as Control).get_global_rect()))
	await snap("price_list")
	await esc_closes("_shop_sheet")
	check("Esc on the price list orders nothing", (firm()["orders"] as Array).is_empty())
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	var phone: Button = button_with(shop, "Phone it in", "item", "r5")
	var phone_at: Vector2 = centre_of(phone)
	for i: int in 3:
		await mouse(phone_at)
	await wait(0.4)
	check("three clicks order one router", (firm()["orders"] as Array).size() == 1 and orders_of("r5", "ordered").size() == 1
			and int(firm()["money"]) == 7005 - 695, "%s %d" % [str(firm()["orders"]), int(firm()["money"])])
	check("the other router has no order button, and the list says why", button_with(shop, "Phone it in", "item", "r5g") == null
			and has_label(shop, "the Tallnet R5 is ordered"))
	var second: Dictionary = h.submit(OrderItemCommand.new("r5g"))
	check("the host refuses a second router with a sentence", not bool(second["ok"]) and str(second.get("text", "")).contains("already have a Tallnet R5"), str(second))
	await wait(0.5)
	await mouse(centre_of(button_with(shop, "Phone it in", "item", "s8")))
	await wait(0.4)
	check("the switch is ordered too", orders_of("s8", "ordered").size() == 1 and int(firm()["money"]) == 7005 - 695 - 249)
	await snap("price_list_ordered")
	await esc_closes("_shop_sheet")
	await expect_step("wait_router", "Ordered. Datorhallen")
	await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	check("with the delivery tomorrow there is one way home", button_starting(calendar, "Only until tomorrow") == null)
	card_text = await go_home("Go home", "day_card_boxes")
	check("the boxes come the next day", int(firm()["day"]) == 15 and card_text.contains("box from Datorhallen"), card_text)
	var router_box: Node3D = game.find_child("ShopBoxRouter", true, false) as Node3D
	var switch_box: Node3D = game.find_child("ShopBoxSwitch", true, false) as Node3D
	check("both boxes stand inside the door", router_box.visible and switch_box.visible)
	await expect_step("place_router", "Your parcel's here")
	check("the room marks the box", mark_texts().has("1  pick this up"), str(mark_texts()))
	await look(Vector3(0.3, 0, 1.1), router_box.global_position + Vector3(0.2, 0.1, 0))
	await snap("boxes_by_the_door")

	print("== the switch goes back")
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	var send_back: Button = button_with(shop, "Send it back", "item", "s8")
	check("the switch can be sent back", send_back != null)
	if send_back != null:
		var back_at: Vector2 = centre_of(send_back)
		for i: int in 2:
			await mouse(back_at)
		await wait(0.4)
	check("it is returned once and the money is back", orders_of("s8", "returned").size() == 1 and int(firm()["money"]) == 7005 - 695,
			"%s %d" % [str(firm()["orders"]), int(firm()["money"])])
	check("the list says it went back", has_label(shop, "sent back"))
	await snap("price_list_returned")
	await esc_closes("_shop_sheet")
	check("the switch's box is gone", not switch_box.visible and router_box.visible)

	print("== carrying the box")
	var homes: Dictionary = game.get("_box_homes") as Dictionary
	var home: Transform3D = homes["ShopBoxRouter"] as Transform3D
	await aim("ShopBoxRouter", Vector3(0.05, 0, -0.9))
	check("prompt: pick up the box", prompt() == "Pick up the box from Datorhallen", "[%s] from %s" % [prompt(), str(player.global_position)])
	await snap("box_prompt")
	await click_world()
	await wait(0.5)
	check("the box is in the player's arms", game.get("_carry") == router_box and player.carrying
			and router_box.global_position.distance_to(player.camera().global_position) < 0.9, str(router_box.global_position))
	check("the room marks where it goes", mark_texts() == PackedStringArray(["2  unpack it here"]), str(mark_texts()))
	var eye: float = player.camera().global_position.y
	key(KEY_CTRL, true)
	await wait(0.8)
	check("no crouching with both hands full (Left Ctrl)", not player.is_crouching() and absf(player.camera().global_position.y - eye) < 0.05)
	key(KEY_CTRL, false)
	await tap(KEY_C)
	await wait(0.8)
	check("no crouching with both hands full (C)", not player.is_crouching() and absf(player.camera().global_position.y - eye) < 0.05)
	await look(clipboard.global_position + Vector3(0.25, 0, 0.75), clipboard.global_position)
	check("the clipboard says the hands are full", prompt() == "Read the job list", prompt())
	await click_world()
	await wait(0.4)
	check("nothing else can be used while carrying", not sheet("_jobs_sheet").is_open and line_text().contains("Put the box down first"), line_text())
	await look(Vector3(0.2, 0, -0.9), (devices["router"] as Node3D).global_position)
	await wait(0.3)
	await snap("carrying")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("right click puts the box back by the door", game.get("_carry") == null and not player.carrying
			and router_box.global_position.distance_to(home.origin) < 0.01 and line_text().contains("back by the door"), line_text())
	key(KEY_CTRL, true)
	await wait(0.9)
	check("crouching works again with empty hands", player.is_crouching())
	key(KEY_CTRL, false)
	await wait(0.9)
	await aim("ShopBoxRouter", Vector3(0.05, 0, -0.9))
	await click_world()
	await wait(0.4)
	check("picked up again", game.get("_carry") == router_box)
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("Esc puts the box down, no menu", game.get("_carry") == null and not sheet("_pause").is_open)
	await carry_box("ShopBoxRouter", "router5", Vector3(0.15, 0, 0.95))
	check("prompt: unpack here", prompt() == "Unpack the box here", "[%s] from %s" % [prompt(), str(player.global_position)])
	await snap("unpack_here")
	await click_world()
	await wait(0.8)
	check("the new router stands on the shelf", bool(device("router5")["present"]) and (devices["router5"] as Node3D).visible
			and game.get("_carry") == null and not player.carrying and orders_of("r5", "placed").size() == 1, str(firm()["orders"]))
	check("the empty box is gone", not router_box.visible)
	check("a line says where everything went", line_text().contains("Tallnet R5 is on the shelf"), line_text())
	await snap("router5_on_the_shelf")
	await expect_step("cable_wan", "Fibre box to the new router")

	print("== three cables")
	check("the room marks the fibre box and INTERNET", mark_texts().has("1  start here") and mark_texts().has("2  then here"), str(mark_texts()))
	await look_at_port("router5/wan")
	check("prompt names the INTERNET port", prompt() == "Plug in a new cable: Tallnet R5, INTERNET", "[%s]" % prompt())
	await snap("router5_ports")
	await cable("fibre/lan", "router5/wan")
	check("the fibre box is in INTERNET", bool(device("router5")["ports"]["wan"]["link"]) and str(device("router5")["ports"]["wan"]["peer"]) == "fibre/lan")
	await expect_step("cable_lan", "The switch moves over")
	check("the room marks the plug to pull", mark_texts().has("1  pull this plug"), str(mark_texts()))
	await look_at_port("router/eth0")
	check("prompt: pull the old router's plug", prompt().begins_with("Pull the plug"), prompt())
	await click_world()
	await wait(0.4)
	check("the cable from the switch is in hand", str(game.get("_held_fixed_port")) == "switch/3", str(game.get("_held_fixed_port")))
	await look_at_port("router5/lan1")
	check("prompt names LAN 1", prompt() == "Plug in: Tallnet R5, LAN 1", "[%s]" % prompt())
	await click_world()
	await wait(0.6)
	check("the switch is in LAN 1 and the second job is ticked", bool(device("router5")["ports"]["lan1"]["link"]) and bool(firm()["online"][1]))
	await expect_step("cable_pc2_back", "Me too")
	await look_at_port("router/eth1")
	await click_world()
	await wait(0.4)
	check("Jocke's cable is in hand", str(game.get("_held_fixed_port")) == "pc2/eth0", str(game.get("_held_fixed_port")))
	await look_at_port("switch/2")
	await click_world()
	await wait(0.8)
	check("PC-2 is back on the switch with its bench address", str(port("pc2", "eth0")["peer"]) == "switch/2"
			and str(port("pc2", "eth0")["ip"]) == "192.168.1.20" and str(device("pc2")["gateway"]) == "192.168.1.1", str(device("pc2")))
	await expect_step("router_inside", "192.168.0.1")
	await snap("cables_moved")

	print("== the old router goes away")
	var old_router: Node3D = devices["router"] as Node3D
	await look(old_router.global_position + Vector3(0.1, 0, 0.8), old_router.global_position + Vector3(0, 0.05, 0))
	var seen_router: Interactable = game.call("_look_target") as Interactable
	check("prompt: put the old router away", prompt() == "Put the old router away on the top shelf", "[%s] target=%s eye=%s router=%s" % [prompt(),
			seen_router.kind + " " + seen_router.target + " " + str(seen_router.global_position) if seen_router != null else "none",
			str(player.camera().global_position), str(old_router.global_position)])
	await click_world()
	await wait(1.0)
	var shelf: Node3D = game.find_child("OldRouterShelf", true, false) as Node3D
	check("the old router is on the top shelf", bool(device("router")["stored"]) and old_router.global_position.distance_to(shelf.global_position) < 0.01
			and not sheet("_router_sheet").is_open, str(old_router.global_position))
	await look(Vector3(-0.5, 0, -1.7), shelf.global_position)
	check("on the shelf it is not offered any more", prompt() == "", "[%s]" % prompt())
	await snap("old_router_on_the_top_shelf")

	print("== the new router's sheet")
	check("the room marks the new router", mark_texts().has("click the new router"), str(mark_texts()))
	var r5: Sheet = sheet("_router5_sheet")
	await use_thing("Router5", Vector3(0.1, 0, 0.85), "Tallnet R5 settings", "_router5_sheet")
	var tabs: TabBar = r5.find_children("*", "TabBar", true, false)[0] as TabBar
	var lan: Dictionary = r5.get("_lan") as Dictionary
	var wan: Dictionary = r5.get("_wan") as Dictionary
	var lan_ip: LineEdit = (lan["ip"] as Dictionary)["edit"] as LineEdit
	check("it opens on Inside with the factory address", tabs.current_tab == 0 and lan_ip.text == "192.168.0.1")
	var sticky: Control = hud.get("_sticky") as Control
	var r5_paper: Control = r5.get("_paper") as Control
	check("the note stays beside the new router's sheet", not sticky.is_visible_in_tree() or not sticky.get_global_rect().intersects(r5_paper.get_global_rect()),
			"%s vs %s" % [sticky.get_global_rect(), r5_paper.get_global_rect()])
	await snap("router5_sheet")
	await esc_closes("_router5_sheet")
	await use_thing("Router5", Vector3(0.1, 0, 0.85), "Tallnet R5 settings", "_router5_sheet")
	await fill(lan_ip, "192.168.1.999")
	await press(r5, "Apply")
	await wait(0.3)
	check("a wrong inside address is refused with a sentence", str(device("router5")["lan"]["ip"]) == "192.168.0.1"
			and has_label(r5, "is not an IP address") and has_label(r5, "Not set"))
	await snap("router5_bad_address")
	await fill(lan_ip, "192.168.1.1")
	await tap(KEY_ENTER)
	await wait(0.4)
	check("Enter sets the inside address", str(device("router5")["lan"]["ip"]) == "192.168.1.1", str(device("router5")["lan"]))
	await expect_step("router_internet", "nothing to type")
	check("the page does not turn by itself", tabs.current_tab == 0)
	await mouse(tabs.get_global_transform() * tabs.get_tab_rect(1).get_center())
	await wait(0.3)
	check("a click on Internet turns it", tabs.current_tab == 1)
	var ticks: Array[Node] = r5.find_children("*", "CheckBox", true, false)
	var auto_box: CheckBox = ticks[0] as CheckBox
	var fixed_box: CheckBox = ticks[1] as CheckBox
	var nat_box: CheckBox = ticks[2] as CheckBox
	await press(r5, "Apply")
	await wait(0.2)
	check("Apply with nothing chosen says so", has_label(r5, "Choose one of the two first") and str(device("router5")["wan"]["mode"]) == "none")
	await mouse(centre_of(fixed_box))
	await wait(0.3)
	await fill((wan["ip"] as Dictionary)["edit"] as LineEdit, "203.0.113.58")
	await fill((wan["mask"] as Dictionary)["edit"] as LineEdit, "255.255.255.0")
	await fill((wan["gateway"] as Dictionary)["edit"] as LineEdit, "203.0.114.1")
	await press(r5, "Apply")
	await wait(0.3)
	check("a gateway off the network is refused with a sentence", str(device("router5")["wan"]["mode"]) == "none"
			and has_label(r5, "is not on the internet side's network"), str(device("router5")["wan"]))
	await snap("router5_bad_gateway")
	await mouse(centre_of(auto_box))
	await wait(0.2)
	await press(r5, "Apply")
	await wait(0.5)
	check("from the ISP: the router gets 203.0.113.100", str(device("router5")["wan"]["mode"]) == "auto"
			and str(device("router5")["wan"]["ip"]) == "203.0.113.100" and has_label(r5, "The ISP handed it out"), str(device("router5")["wan"]))
	await snap("router5_internet_auto")
	await esc_closes("_router5_sheet")
	await expect_step("ping_gateway", "203.0.113.1")
	check("the room marks the monitor again", mark_texts().has("sit down here"), str(mark_texts()))

	print("== ping the ISP, NAT off, NAT on")
	var monitor1: MonitorScreen = (game.get("_monitors") as Dictionary)["pc1"]
	await sit("pc1")
	await console("pc1", "ping 203.0.113.1")
	await ping_done()
	check("the ISP's gateway answers and the third job is ticked", last_code() == "OK" and bool((game.get("_last_ping") as Dictionary).get("internet", false))
			and bool(firm()["online"][2]), console_text("pc1"))
	await snap("ping_isp")
	await expect_step("nat_off", "It answered, and you don't know why")
	var why: Button = find_button(monitor1.screen, "Show the trace")
	check("the trace is offered after a ping that worked", why != null)
	if why != null:
		await screen_press("pc1", "Show the trace")
		await wait(0.7)
		check("the trace of the working ping opens", sheet("_trace_sheet").is_open)
		check("the trace fits on the screen", (sheet("_trace_sheet").get("_paper") as Control).get_global_rect().size.y <= root.get_visible_rect().size.y,
				str((sheet("_trace_sheet").get("_paper") as Control).get_global_rect()))
		await snap("trace_nat")
		await esc_closes("_trace_sheet")
	await stand()
	check("the room marks the new router for NAT", mark_texts().has("click the new router"), str(mark_texts()))
	await use_thing("Router5", Vector3(0.1, 0, 0.85), "Tallnet R5 settings", "_router5_sheet")
	check("it opens on Internet, where the NAT switch is", tabs.current_tab == 1 and nat_box.is_visible_in_tree() and nat_box.button_pressed)
	await mouse(centre_of(nat_box))
	await wait(0.4)
	check("NAT is off, in words too", not bool(device("router5")["nat"]) and nat_box.text.ends_with("off"), nat_box.text)
	await snap("router5_nat_off")
	await esc_closes("_router5_sheet")
	await sit("pc1")
	await console("pc1", "ping 203.0.113.1")
	await ping_done()
	check("without NAT the ping fails with NO_NAT", last_code() == "NO_NAT" and (firm()["seen"] as Dictionary).has("no_nat"), last_code())
	await expect_step("nat_on", "what it looks like without")
	await snap("ping_no_nat")
	await screen_press("pc1", "Why? Show the trace")
	await wait(0.7)
	check("Why opens the trace with the NAT failure", sheet("_trace_sheet").is_open
			and has_label(sheet("_trace_sheet"), str((game.get("_last_ping") as Dictionary)["plain"])), str((game.get("_last_ping") as Dictionary)["plain"]))
	await snap("trace_no_nat")
	var show: Button = find_button(sheet("_trace_sheet"), "Show in the room")
	if show != null:
		await mouse(centre_of(show))
		await wait(1.2)
		check("Show in the room marks the way out", str(game.get("_seated_at")) == "" and (game.get("_flags") as Array).size() > 0)
		await look(Vector3(0.3, 0, -1.6), fibre_view.global_position)
		await snap("no_nat_marker")
	else:
		print("  note  the NO_NAT trace has no place to show in the room")
		await esc_closes("_trace_sheet")
		await stand()
	await use_thing("Router5", Vector3(0.1, 0, 0.85), "Tallnet R5 settings", "_router5_sheet")
	await mouse(centre_of(nat_box))
	await wait(0.4)
	check("NAT is on again", bool(device("router5")["nat"]) and nat_box.text.ends_with("on"), nat_box.text)
	await esc_closes("_router5_sheet")
	check("the step stays until the far ping", step() == "nat_on")
	await sit("pc1")
	await console("pc1", "ping 198.51.100.10")
	await ping_done()
	check("a host out on the internet answers", last_code() == "OK" and (firm()["seen"] as Dictionary).has("ping_out"), last_code())
	await expect_step("ping_name", "Nobody remembers")

	print("== names")
	var fields: Dictionary = monitor1.screen.get("_fields") as Dictionary
	check("the DNS field is there and empty", fields.has("dns") and (fields["dns"] as LineEdit).is_visible_in_tree() and (fields["dns"] as LineEdit).text == "")
	await console("pc1", "ping stadsnat.example")
	await ping_done()
	check("a name fails with no name server", last_code() == "NO_DNS_SERVER", last_code())
	await expect_step("set_dns", "can't read")
	fields = monitor1.screen.get("_fields") as Dictionary
	check("the DNS field is still there", fields.has("dns") and (fields["dns"] as LineEdit).is_visible_in_tree())
	await snap("ping_name_no_dns")
	await screen_field("pc1", "dns", "198.51.100.x")
	await screen_press("pc1", "Apply")
	await wait(0.3)
	check("half an address for the name server is refused", str(device("pc1").get("dns", "")) == "" and status_text("pc1").begins_with("Not set."), status_text("pc1"))
	await screen_field("pc1", "dns", "198.51.100.53")
	await screen_press("pc1", "Apply")
	await wait(0.4)
	check("PC-1 has the name server", str(device("pc1").get("dns", "")) == "198.51.100.53", status_text("pc1"))
	await expect_step("ping_name_again", "Now ask again")
	await console("pc1", "help")
	check("help lists nslookup", console_text("pc1").contains("nslookup <name>"), console_text("pc1"))
	await console("pc1", "ipconfig")
	check("ipconfig shows the name server", console_text("pc1").contains("198.51.100.53"), console_text("pc1"))
	await console("pc1", "nslookup stadsnat.example")
	await ping_done()
	check("nslookup gives the number", console_text("pc1").contains("198.51.100.10"), console_text("pc1"))
	await console("pc1", "nslookup garaget.example")
	await ping_done()
	check("nslookup for an unknown name says so", last_code() == "NAME_NOT_FOUND", last_code())
	await snap("nslookup")
	await console("pc1", "ping stadsnat.example")
	await ping_done()
	check("the name answers and the fourth job is ticked", last_code() == "OK" and firm()["online"] == [true, true, true, true], str(firm()["online"]))
	await expect_step("online_done", "The garage is online")
	await snap("ping_by_name")
	check("Jocke's PC asks the same name server", str(device("pc2").get("dns", "")) == "198.51.100.53", str(device("pc2")))
	await stand()


# ---------------------------------------------------------------------------
# What is there once the garage is online

func _play_after_online() -> void:
	var hud: Hud = game.get("_hud") as Hud
	var devices: Dictionary = game.get("_devices") as Dictionary
	var clipboard: Node3D = game.get_node("Firm/Clipboard") as Node3D
	var monitor1: MonitorScreen = (game.get("_monitors") as Dictionary)["pc1"]

	print("== the clipboard and the mail window")
	await look(clipboard.global_position + Vector3(0.25, 0, 0.75), clipboard.global_position)
	var ticked: int = 0
	for tick: Variant in game.get("_job_ticks") as Array:
		if (tick as Label3D).text == "V":
			ticked += 1
	check("the clipboard in the room has four ticks", ticked == 4, str(ticked))
	await snap("clipboard_four_ticks")
	await click_world()
	await wait(0.5)
	var jobs_sheet: Sheet = sheet("_jobs_sheet")
	check("the job sheet shows page 2 with its four jobs", jobs_sheet.is_open and int(jobs_sheet.call("current_page")) == 1
			and has_label(jobs_sheet, "The internet answers a name") and (game.get("_online_done") as Array) == [true, true, true, true])
	await snap("jobs_online_done")
	await esc_closes("_jobs_sheet")
	await sit("pc1")
	var windows: Dictionary = monitor1.screen.get("_windows") as Dictionary
	check("the PC has a Mail window", windows.has("mail") and (windows["mail"] as Control).is_visible_in_tree())
	if windows.has("mail"):
		var rows: Control = monitor1.screen.get("_mail_rows") as Control
		var subject: Label = monitor1.screen.get("_mail_subject") as Label
		var body: RichTextLabel = monitor1.screen.get("_mail_body") as RichTextLabel
		if rows.get_child_count() > 0:
			await screen_click("pc1", centre_of(rows.get_child(0) as Control))
		await wait(0.3)
		check("Micke's mail can be read", subject.text == "any news?" and body.text.contains("/micke") and body.is_visible_in_tree(), subject.text)
		var window_rect: Rect2 = (windows["mail"] as Control).get_global_rect()
		check("the mail ends inside its window, or scrolls there", body.get_global_rect().end.y <= window_rect.end.y + 1.0
				and (body.get_content_height() <= int(body.size.y) + 2 or body.scroll_active), "%s in %s, text %d high" % [body.get_global_rect(), window_rect, body.get_content_height()])
	await snap("mail_window")
	await screen_press("pc1", "Reply")
	await snap("mail_reply")
	await screen_press("pc1", "Cancel")
	check("Cancel sends nothing", Guide.reply_day(state()) < 0)
	await screen_press("pc1", "Reply")
	await screen_press("pc1", "Send")
	await wait(0.4)
	check("Micke has his answer", Guide.step(state()) == "read_ad" and (monitor1.screen.get("_mails") as Array).size() == 2)
	await snap("mail_answered")
	await console("pc1", "ping 198.51.100.10")
	await ping_done()
	check("the command prompt still works beside the mail", last_code() == "OK")
	await stand()

	print("== a switch after all")
	var shop: Sheet = sheet("_shop_sheet")
	var before: int = int(firm()["money"])
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	var phone: Button = button_with(shop, "Phone it in", "item", "s8")
	check("a returned switch can be ordered again", phone != null)
	if phone != null:
		await mouse(centre_of(phone))
		await wait(0.4)
	await esc_closes("_shop_sheet")
	check("it is ordered", orders_of("s8", "ordered").size() == 1 and int(firm()["money"]) == before - 249)
	var card_text: String = await go_home("Go home", "")
	check("its box comes the next day", card_text.contains("box from Datorhallen") and (game.find_child("ShopBoxSwitch", true, false) as Node3D).visible, card_text)
	await carry_box("ShopBoxSwitch", "switch8", Vector3(0.1, 0, 0.85))
	check("prompt: unpack the switch", prompt() == "Unpack the box here", "[%s] from %s" % [prompt(), str(player.global_position)])
	await snap("unpack_switch")
	await click_world()
	await wait(0.8)
	check("the small switch stands on the bench", bool(device("switch8")["present"]) and (devices["switch8"] as Node3D).visible
			and line_text().contains("Tallnet S8 is on the bench"), line_text())
	await look_at_port("switch8/1")
	check("its ports can be used", prompt() == "Plug in a new cable: Tallnet S8, port 1", "[%s]" % prompt())
	await snap("switch8_on_the_bench")

	print("== another plan")
	var isp: Sheet = sheet("_isp_sheet")
	before = int(firm()["money"])
	await use_thing("Leaflet", BENCH_FROM, "Read the leaflet from Gästrike Stadsnät", "_isp_sheet")
	check("the leaflet says which plan is in", has_label(isp, "In since") and has_label(isp, "Change plan"))
	await snap("leaflet_installed")
	await press(isp, "Phone and change")
	await wait(0.3)
	check("changing with nothing ticked is refused with a sentence", has_label(isp, "No box is ticked") and str(firm()["fibre"]["next_plan"]) == "")
	var foretag: Button = button_with(isp, "", "plan", "foretag")
	check("the slip has a box for Företag and none for the plan in use", foretag != null and button_with(isp, "", "plan", "villa") == null)
	await mouse(centre_of(foretag))
	var change: Button = find_button(isp, "Phone and change")
	var change_at: Vector2 = centre_of(change)
	for i: int in 3:
		await mouse(change_at)
	await wait(0.5)
	check("the change is asked for once and paid once", str(firm()["fibre"]["next_plan"]) == "foretag" and int(firm()["money"]) == before - 200,
			"%s %d" % [str(firm()["fibre"]), int(firm()["money"])])
	check("the leaflet says it starts tomorrow", has_label(isp, "Företag from tomorrow"))
	await snap("leaflet_change")
	await esc_closes("_isp_sheet")
	await expect_said("Jocke says when the change counts", "Changed, on paper")
	card_text = await go_home("Go home", "day_card_plan")
	check("the new plan is in use the next day", card_text.contains("new plan") and str(firm()["fibre"]["plan"]) == "foretag" and bool(firm()["fibre"]["fixed"]),
			"%s %s" % [card_text, str(firm()["fibre"])])
	var typed: Node3D = (game.find_child("IspLetter", true, false) as Node3D).get_node_or_null("Values") as Node3D
	check("the letter on the wall now has its typed numbers", typed != null and typed.visible)
	await use_thing("IspLetter", Vector3(-0.1, 0, 0.9), "Read the letter from Gästrike Stadsnät", "_paper_sheet")
	check("the letter gives the fixed numbers", has_label(sheet("_paper_sheet"), "IP address:") and has_label(sheet("_paper_sheet"), "203.0.113.58")
			and has_label(sheet("_paper_sheet"), "198.51.100.53") and has_label(sheet("_paper_sheet"), "Företag"))
	check("the letter fits on the screen", (sheet("_paper_sheet").get("_paper") as Control).get_global_rect().size.y <= root.get_visible_rect().size.y)
	await snap("letter_fixed")
	await esc_closes("_paper_sheet")
	await aim("IspLetter", Vector3(-0.1, 0, 0.55))
	await snap("letter_on_the_wall")
	var r5: Sheet = sheet("_router5_sheet")
	await use_thing("Router5", Vector3(0.1, 0, 0.85), "Tallnet R5 settings", "_router5_sheet")
	var tabs: TabBar = r5.find_children("*", "TabBar", true, false)[0] as TabBar
	var tab_rect: Rect2 = tabs.get_tab_rect(1)
	await mouse(tabs.get_global_transform() * tab_rect.get_center())
	await wait(0.3)
	check("a click on the Internet tab turns the page", tabs.current_tab == 1)
	var wan: Dictionary = r5.get("_wan") as Dictionary
	var ticks: Array[Node] = r5.find_children("*", "CheckBox", true, false)
	await mouse(centre_of(ticks[1] as CheckBox))
	await wait(0.3)
	await fill((wan["ip"] as Dictionary)["edit"] as LineEdit, "203.0.113.58")
	await fill((wan["mask"] as Dictionary)["edit"] as LineEdit, "255.255.255.0")
	await fill((wan["gateway"] as Dictionary)["edit"] as LineEdit, "203.0.113.1")
	await tap(KEY_ENTER)
	await wait(0.5)
	check("the fixed address from the letter is set", str(device("router5")["wan"]["mode"]) == "fixed" and str(device("router5")["wan"]["ip"]) == "203.0.113.58"
			and str(device("router5")["wan"]["gateway"]) == "203.0.113.1" and has_label(r5, "You typed it in yourself"), str(device("router5")["wan"]))
	await snap("router5_internet_fixed")
	await press(r5, "Reality note")
	await wait(0.5)
	check("the Internet page's note opens", sheet("_note_sheet").is_open and not r5.visible)
	await snap("note_getting_online")
	await back_from_note("_router5_sheet")
	await esc_closes("_router5_sheet")
	await sit("pc1")
	await console("pc1", "ping stadsnat.example")
	await ping_done()
	check("the name still answers through the fixed address", last_code() == "OK", last_code())
	await stand()
	var cash: Sheet = sheet("_cashbook_sheet")
	await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_cashbook_sheet")
	check("the cash book has every payment", has_label(cash, "connection fee") and has_label(cash, "Tallnet R5") and has_label(cash, "returned")
			and has_label(cash, "change of plan") and (firm()["book"] as Array).size() >= 7, str((firm()["book"] as Array).size()))
	check("the cash book fits on the screen", (cash.get("_paper") as Control).get_global_rect().size.y <= root.get_visible_rect().size.y)
	await snap("cash_book_later")
	await esc_closes("_cashbook_sheet")
	check("nothing was lent in this play", int(firm()["loan"]) == 0)
	check("the step card says the garage is online", hud.step_text().contains("The garage is online"), hud.step_text())

	print("== frame rate with everything of the stage in the room")
	game.call("_on_graphics_changed", "High")
	player.global_position = Vector3(0.45, 0, 1.6)
	player.set("_yaw", 0.12)
	player.set("_pitch", -0.12)
	await measure("High, fibre box, both new devices, boxes and seven cables")
	await snap("everything_from_the_door")
	game.call("_on_graphics_changed", GameSettings.graphics_preset)


func _play_menu() -> void:
	print("== menu")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	check("Esc opens the menu", sheet("_pause").is_open)
	await snap("menu")
	var world: WorldEnvironment = game.get_node("WorldEnvironment") as WorldEnvironment
	for preset: String in ["Low", "Medium", "High", "Ultra"]:
		await press(sheet("_pause"), preset)
		await wait(0.3)
		check("preset %s is stored" % preset, GameSettings.graphics_preset.to_lower() == preset.to_lower(), GameSettings.graphics_preset)
		print("        sdfgi=%s ssao=%s ssil=%s fog=%s msaa=%d scale=%.2f" % [world.environment.sdfgi_enabled,
				world.environment.ssao_enabled, world.environment.ssil_enabled, world.environment.volumetric_fog_enabled,
				root.msaa_3d, root.scaling_3d_scale])
	await press(sheet("_pause"), "High")
	var sliders: Array[Node] = sheet("_pause").find_children("*", "HSlider", true, false)
	check("menu has two sliders", sliders.size() == 2, str(sliders.size()))
	for node: Node in sliders:
		var slider := node as HSlider
		var was: float = slider.value
		await mouse(slider.get_global_transform() * Vector2(slider.size.x * 0.25, slider.size.y * 0.5))
		check("slider moves when clicked", not is_equal_approx(slider.value, was), str(slider.value))
	check("sensitivity reaches the player", is_equal_approx(player.sensitivity, GameSettings.mouse_sensitivity))
	check("volume reaches the sound bus", absf(db_to_linear(AudioServer.get_bus_volume_db(0)) - GameSettings.volume) < 0.02)
	var full: CheckBox = null
	var guide_box: CheckBox = null
	for node: Node in sheet("_pause").find_children("*", "CheckBox", true, false):
		if (node as CheckBox).text.begins_with("Fullscreen"):
			full = node as CheckBox
		elif (node as CheckBox).text.begins_with("Show where"):
			guide_box = node as CheckBox
	check("the menu lists the controls", has_label(sheet("_pause"), "crouch") or has_label(sheet("_pause"), "Crouch"))
	await mouse(centre_of(guide_box))
	await wait(0.3)
	check("Show where to click turns off", not GameSettings.guidance and guide_box.text.ends_with("off"), guide_box.text)
	await mouse(centre_of(guide_box))
	await wait(0.3)
	check("and on again", GameSettings.guidance)
	await mouse(centre_of(full))
	await wait(0.8)
	check("fullscreen turns on", GameSettings.fullscreen and DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED)
	await wait(1.5)
	await mouse(centre_of(full))
	await wait(0.8)
	check("fullscreen turns off", not GameSettings.fullscreen and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED,
			"setting=%s box=%s mode=%d aim=%s window=%s" % [GameSettings.fullscreen, full.button_pressed, DisplayServer.window_get_mode(), centre_of(full), root.size])
	DisplayServer.window_set_size(window_size)
	await wait(0.4)
	# Save now.
	SaveFile.erase(SAVE)
	var save_button: Button = find_button(sheet("_pause"), "Save now")
	check("the menu has Save now", save_button != null)
	if save_button != null:
		var save_at: Vector2 = centre_of(save_button)
		for i: int in 3:
			await mouse(save_at)
		await wait(0.3)
		check("Save now writes the game and says when", FileAccess.file_exists(SAVE) and has_label(sheet("_pause"), "Last saved at")
				and has_label(sheet("_pause"), str(firm()["date"]["text"])))
	check("the menu fits on the screen", (sheet("_pause").get("_paper") as Control).get_global_rect().size.y <= root.get_visible_rect().size.y,
			str((sheet("_pause").get("_paper") as Control).get_global_rect()))
	await snap("menu_saved")
	await press(sheet("_pause"), "Resume")
	await wait(0.4)
	check("Resume closes the menu", not sheet("_pause").is_open and Pointer.is_held())


## The room as a list of things that must be the same after loading.
func room_picture() -> Dictionary:
	var devices: Dictionary = game.get("_devices") as Dictionary
	var seen: Dictionary = {}
	for name_in_room: String in ["FibreBox", "IspLetter", "Router5", "Switch8", "ShopBoxRouter", "ShopBoxSwitch"]:
		var node: Node3D = game.find_child(name_in_room, true, false) as Node3D
		seen[name_in_room] = node.visible
	var typed: Node3D = (game.find_child("IspLetter", true, false) as Node3D).get_node_or_null("Values") as Node3D
	seen["letter numbers"] = typed != null and typed.visible
	seen["old router at"] = str(((devices["router"] as Node3D).global_position).snappedf(0.001))
	seen["router box at"] = str((game.find_child("ShopBoxRouter", true, false) as Node3D).global_transform.origin.snappedf(0.001))
	seen["router box turn"] = snappedf((game.find_child("ShopBoxRouter", true, false) as Node3D).global_rotation.y, 0.01)
	var ends: PackedStringArray = PackedStringArray()
	for raw: Variant in (game.get("_cables") as Dictionary).values():
		var view: CableView = raw as CableView
		var pair: PackedStringArray = PackedStringArray([view.port_a, view.port_b])
		pair.sort()
		ends.append("-".join(pair))
	ends.sort()
	seen["cables drawn"] = ", ".join(ends)
	seen["cable nodes"] = game.get_node("Cables").get_child_count()
	seen["clipboard"] = (game.get("_clipboard_heading") as Label3D).text
	var ticked: int = 0
	for tick: Variant in game.get("_job_ticks") as Array:
		if (tick as Label3D).text == "V":
			ticked += 1
	seen["ticks"] = ticked
	seen["step"] = Guide.step(state())
	var model: Label3D = (devices["router5"] as Node3D).get_node_or_null("ModelLabel") as Label3D
	seen["model on the router"] = model.text if model != null else "no label"
	var windows: Dictionary = ((game.get("_monitors") as Dictionary)["pc1"] as MonitorScreen).screen.get("_windows") as Dictionary
	seen["mail window"] = windows.has("mail") and (windows["mail"] as Control).visible
	return seen


func _play_save_and_load() -> void:
	print("== save and load")
	var state_before: String = JSON.stringify(state(), "", true)
	var room_before: Dictionary = room_picture()
	var day_before: int = int(firm()["day"])
	var money_before: int = int(firm()["money"])
	await stop_game()
	check("the save is on disk when the game is gone", FileAccess.file_exists(SAVE))
	await start_game()
	await wait(1.0)
	var state_after: String = JSON.stringify(state(), "", true)
	check("the loaded game has the same day and money", int(firm()["day"]) == day_before and int(firm()["money"]) == money_before,
			"%d %d" % [int(firm()["day"]), int(firm()["money"])])
	if state_after != state_before:
		var a: Dictionary = JSON.parse_string(state_before) as Dictionary
		var b: Dictionary = JSON.parse_string(state_after) as Dictionary
		for key: String in a:
			if JSON.stringify(a[key], "", true) != JSON.stringify(b.get(key), "", true):
				if a[key] is Dictionary:
					for inner: String in a[key] as Dictionary:
						if JSON.stringify(a[key][inner], "", true) != JSON.stringify((b[key] as Dictionary).get(inner), "", true):
							print("        differs: %s/%s\n          was %s\n          is  %s" % [key, inner, JSON.stringify(a[key][inner]), JSON.stringify((b[key] as Dictionary).get(inner))])
				else:
					print("        differs: %s\n          was %s\n          is  %s" % [key, JSON.stringify(a[key]), JSON.stringify(b.get(key))])
	check("the loaded game has the same state, to the last value", state_after == state_before)
	var room_after: Dictionary = room_picture()
	for key: String in room_before:
		check("after loading, the same: " + key, str(room_after[key]) == str(room_before[key]), "was %s, is %s" % [str(room_before[key]), str(room_after[key])])
	check("no sentence about a broken save", line_text() == "", line_text())
	await expect_said("Jocke says where things stand", "The garage is online")
	var shelf: Node3D = game.find_child("OldRouterShelf", true, false) as Node3D
	await look(Vector3(-0.5, 0, -1.7), shelf.global_position)
	await snap("loaded_shelves")
	player.global_position = Vector3(0.45, 0, 1.6)
	player.set("_yaw", 0.12)
	player.set("_pitch", -0.12)
	await wait(0.3)
	await snap("loaded_from_the_door")
	await sit("pc1")
	await console("pc1", "ping stadsnat.example")
	await ping_done()
	check("the loaded network still answers by name", last_code() == "OK", last_code())
	await stand()
	await use_thing("Router5", Vector3(0.1, 0, 0.85), "Tallnet R5 settings", "_router5_sheet")
	await esc_closes("_router5_sheet")


func _play_start_over() -> void:
	print("== start over")
	var hud: Hud = game.get("_hud") as Hud
	var devices: Dictionary = game.get("_devices") as Dictionary
	var clipboard: Node3D = game.get_node("Firm/Clipboard") as Node3D
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await press(sheet("_pause"), "Start over")
	await wait(0.3)
	await snap("start_over_question")
	check("Start over asks first, and says the save goes too", not (state()["cables"] as Array).is_empty() and has_label(sheet("_pause"), "saved game is thrown away"))
	await tap(KEY_ESCAPE)
	await wait(0.3)
	check("Esc backs out of the question, menu stays", sheet("_pause").is_open and not (state()["cables"] as Array).is_empty())
	await press(sheet("_pause"), "Start over")
	await wait(0.3)
	await press(sheet("_pause"), "Keep it")
	await wait(0.3)
	check("Keep it changes nothing", sheet("_pause").is_open and not (state()["cables"] as Array).is_empty() and FileAccess.file_exists(SAVE))
	await press(sheet("_pause"), "Start over")
	await wait(0.3)
	var confirm: Button = find_button(sheet("_pause"), "Start over")
	if confirm == null:
		check("found the confirm button", false)
		return
	await mouse(centre_of(confirm))
	await wait(0.8)
	check("Start over clears cables", (state()["cables"] as Array).is_empty() and game.get_node("Cables").get_child_count() == 0)
	check("Start over clears addresses", port("pc1", "eth0")["ip"] == "" and port("router", "eth0")["ip"] == "" and str(device("pc1").get("dns", "")) == "")
	check("Start over unticks the jobs", not (game.get("_jobs_done") as Array)[0] and firm()["online"] == [false, false, false, false])
	check("Start over closes the menu", not sheet("_pause").is_open)
	check("Start over erases the save", not FileAccess.file_exists(SAVE))
	check("it is the first evening with the first money", int(firm()["day"]) == 0 and int(firm()["money"]) == 8000 and int(firm()["loan"]) == 0
			and (firm()["orders"] as Array).is_empty() and str(firm()["fibre"]["state"]) == "none")
	await wait(1.0)
	for name_in_room: String in ["FibreBox", "IspLetter", "Router5", "Switch8", "ShopBoxRouter", "ShopBoxSwitch"]:
		check("Start over takes away " + name_in_room, not (game.find_child(name_in_room, true, false) as Node3D).visible)
	var home: Transform3D = game.get("_router_home") as Transform3D
	check("the old router is back on the bench shelf", (devices["router"] as Node3D).global_position.distance_to(home.origin) < 0.01
			and not bool(device("router").get("stored", false)), str((devices["router"] as Node3D).global_position))
	var screen: PcScreen = ((game.get("_monitors") as Dictionary)["pc1"] as MonitorScreen).screen
	var windows: Dictionary = screen.get("_windows") as Dictionary
	var fields: Dictionary = screen.get("_fields") as Dictionary
	check("the PC has lost its Mail window and DNS field", (not windows.has("mail") or not (windows["mail"] as Control).visible)
			and (not fields.has("dns") or not (fields["dns"] as LineEdit).visible))
	check("Jocke remarks on it", said().contains("From the top"), said())
	check("Jocke's PC has its address again", port("pc2", "eth0")["ip"] == "192.168.1.20")
	check("the first step is back, with its marks", hud.step_text().contains("PC-1") and mark_texts().has("1  start here"), str(mark_texts()))
	check("the clipboard is on its first page with no ticks", (game.get("_clipboard_heading") as Label3D).text == "Att göra / To do"
			and (game.get("_job_ticks") as Array)[0].text == "")
	GameSettings.guidance = false
	game.call("_refresh_guide")
	await process_frame
	check("with guidance off the room has no marks", mark_texts().is_empty())
	GameSettings.guidance = true
	game.call("_refresh_guide")
	await look(clipboard.global_position + Vector3(0.25, 0, 0.75), clipboard.global_position)
	await snap("after_start_over")
	player.global_position = Vector3(0.45, 0, 1.6)
	player.set("_yaw", 0.12)
	player.set("_pitch", -0.12)
	await wait(0.3)
	await snap("after_start_over_from_the_door")
	await look_at_port("router/eth0")
	var seen_now: Interactable = game.call("_look_target") as Interactable
	check("the old router's ports work again", prompt().begins_with("Plug in a new cable"), "[%s] target=%s from %s router at %s" % [prompt(),
			seen_now.kind + " " + seen_now.target if seen_now != null else "none", str(player.global_position), str((devices["router"] as Node3D).global_position)])
	await look_at_port("pc1/eth0")
	await cable("pc1/eth0", "switch/1")
	await wait(0.8)
	check("after the first step the game saves again", FileAccess.file_exists(SAVE))


func _play_broken_save() -> void:
	print("== a save that cannot be read")
	await stop_game()
	var file: FileAccess = FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string("{\"version\": 1, \"devices\": {\"pc1\": ")
	file.close()
	await start_game()
	check("a broken save gives a sentence", line_text().contains("could not be read") and line_text().contains("save_broken.json"), "[%s]" % line_text())
	check("and a fresh start", int(firm()["day"]) == 0 and (state()["cables"] as Array).is_empty() and int(firm()["money"]) == 8000)
	check("the broken file is set aside, beside the save", FileAccess.file_exists(SAVE_DIR.path_join("save_broken.json")) and not FileAccess.file_exists(SAVE))
	await snap("broken_save")
	await expect_said("Jocke starts from the first cable", "one cable from your PC")
	# A save that reads as JSON but is not a game.
	await stop_game()
	file = FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string("{\"version\": 1, \"devices\": 4}")
	file.close()
	await start_game()
	check("a save that is not a game gives a sentence and a fresh start", line_text() != "" and int(firm()["day"]) == 0, "[%s]" % line_text())
	print("        sentence: ", line_text())
	await stop_game()
	file = FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string("{\"version\": 99}")
	file.close()
	await start_game()
	check("a save from a newer game says so", line_text().contains("newer version"), "[%s]" % line_text())


## A second play that begins with almost no money in the account.
func _play_loan() -> void:
	print("== a second play, short of money")
	await stop_game()
	var h := GameHost.new(2008)
	h.submit(SetPcAddressCommand.new("pc2", "192.168.1.20", "255.255.255.0", ""))
	h.submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	h.submit(ConnectCableCommand.new("pc2/eth0", "switch/2"))
	h.submit(SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0", ""))
	h.submit(PingCommand.new("pc1", "192.168.1.20"))
	h.submit(ConnectCableCommand.new("router/eth0", "switch/3"))
	h.submit(SetRouterPortCommand.new("eth0", "192.168.1.1", "255.255.255.0"))
	h.submit(PingCommand.new("pc1", "192.168.1.1"))
	h.submit(DisconnectCableCommand.new(int(h.get_state()["devices"]["pc2"]["ports"]["eth0"]["cable_id"])))
	h.submit(ConnectCableCommand.new("pc2/eth0", "router/eth1"))
	h.submit(SetPcAddressCommand.new("pc2", "192.168.2.20", "255.255.255.0", "192.168.2.1"))
	h.submit(SetRouterPortCommand.new("eth1", "192.168.2.1", "255.255.255.0"))
	h.submit(SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1"))
	h.submit(PingCommand.new("pc1", "192.168.2.20"))
	h.submit(NoteSeenCommand.new("micke_mail"))
	h.submit(OrderFibreCommand.new("foretag"))
	h.submit(EndDayCommand.new(int(h.get_state()["firm"]["next"]["day"])))
	var data: Dictionary = h.to_save()
	(data["firm"] as Dictionary)["money"] = 300
	check("the short save is written", SaveFile.write(data, SAVE))
	await start_game()
	await wait(0.6)
	var devices: Dictionary = game.get("_devices") as Dictionary
	check("the second play starts on the installation day with 300 kr", int(firm()["day"]) == 14 and int(firm()["money"]) == 300
			and (devices["fibre"] as Node3D).visible and game.get_node("Cables").get_child_count() == 3 and line_text() == "",
			"%d %d [%s]" % [int(firm()["day"]), int(firm()["money"]), line_text()])
	await expect_said("Jocke picks up at the fibre box", "He's been")
	var typed: Node3D = (game.find_child("IspLetter", true, false) as Node3D).get_node_or_null("Values") as Node3D
	check("with Företag the letter has its numbers from the first day", typed != null and typed.visible)
	var shop: Sheet = sheet("_shop_sheet")
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	check("the list notes what is in the account", has_label(shop, "In the account: " + PaperTheme.kr(300)))
	await mouse(centre_of(button_with(shop, "Phone it in", "item", "s8")))
	await wait(0.4)
	check("the switch is bought with what is there", int(firm()["money"]) == 51 and int(firm()["loan"]) == 0)
	await esc_closes("_shop_sheet")
	await expect_step("bought_switch", "That's a switch")
	check("the room marks the price list again", mark_texts().has("the price list"), str(mark_texts()))
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	var dear: Button = button_with(shop, "Phone it in", "item", "r5g")
	var dear_at: Vector2 = centre_of(dear)
	for i: int in 3:
		await mouse(dear_at)
	await wait(0.4)
	check("the dearer router is bought once, on a loan in steps of 500", orders_of("r5g").size() == 1 and int(firm()["loan"]) == 1500
			and int(firm()["money"]) == 51 + 1500 - 1195, "loan %d money %d" % [int(firm()["loan"]), int(firm()["money"])])
	check("the list notes what is owed", has_label(shop, "Owed to Jocke: " + PaperTheme.kr(1500)))
	await snap("price_list_loan")
	await esc_closes("_shop_sheet")
	await expect_step("wait_router", "Ordered. Datorhallen")
	await expect_said("Jocke says he lent the money", "You're short. I've put in 1\u00a0500 kr", 30.0)
	await snap("jocke_loan")
	var cash: Sheet = sheet("_cashbook_sheet")
	await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_cashbook_sheet")
	check("the cash book has the loan and what is owed", has_label(cash, "Lent by Jocke") and str(cash.call("owed_text")) == PaperTheme.kr(1500), str(cash.call("owed_text")))
	await snap("cash_book_loan")
	await esc_closes("_cashbook_sheet")
	var card_text: String = await go_home("Go home", "")
	check("both boxes come", card_text.contains("box from Datorhallen"), card_text)
	var router_box: Node3D = game.find_child("ShopBoxRouter", true, false) as Node3D
	check("the router's box says R5G", (router_box.get_node_or_null("ModelLabel") as Label3D).text == "R5G")
	await carry_box("ShopBoxRouter", "router5", Vector3(0.15, 0, 0.95))
	await click_world()
	await wait(0.8)
	check("the dearer router is named on the shelf", str(device("router5")["name"]) == "Tallnet R5G" and line_text().contains("Tallnet R5G is on the shelf")
			and ((devices["router5"] as Node3D).get_node_or_null("ModelLabel") as Label3D).text == "R5G", line_text())
	await aim("Router5", Vector3(0.1, 0, 0.85))
	check("and in its prompt", prompt() == "Tallnet R5G settings", prompt())
	await snap("router5g")
	# Pay day: the 25th.
	var guard: int = 0
	while int(firm()["date"]["day"]) != 25 and guard < 20:
		guard += 1
		var next: Dictionary = firm().get("next", {}) as Dictionary
		if next.is_empty() or int(next.get("day", -1)) <= int(firm()["day"]) + 1:
			card_text = await go_home("Go home", "")
		else:
			card_text = await go_home("Go home", "")
	check("pay day comes on the 25th with the month's bill", int(firm()["date"]["day"]) == 25 and card_text.contains("Pay day"), "%s | %s" % [str(firm()["date"]["text"]), card_text])
	print("        pay day card: ", card_text.replace("\n", " | "))
	print("        money %d, loan %d" % [int(firm()["money"]), int(firm()["loan"])])
	check("the fibre bill is in the book", int(firm()["loan"]) >= 1500 and (firm()["book"] as Array).size() >= 6, str(firm()["book"]))
	await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_cashbook_sheet")
	await snap("cash_book_pay_day")
	await esc_closes("_cashbook_sheet")


# ---------------------------------------------------------------------------
# The server and the first customer

func _host() -> GameHost:
	return game.get("_host") as GameHost


## Everything up to Micke's laptop having an address, through the host.
func _server_fast() -> void:
	var h: GameHost = _host()
	var order: Dictionary = h.submit(BuyServerCommand.new())
	h.submit(EndDayCommand.new(-1))
	h.submit(PlaceDeviceCommand.new(int(order["order_id"])))
	h.submit(LevelServerCommand.new())
	h.submit(SetPowerCommand.new(true))
	h.submit(ConnectCableCommand.new("server/eth0", "switch/10"))
	h.submit(SetServerAddressCommand.new("192.168.1.5", "255.255.255.0", "192.168.1.1"))
	h.submit(PingCommand.new("pc1", "192.168.1.5"))
	h.submit(EndDayCommand.new(-1))
	h.submit(NoteSeenCommand.new("micke_talked"))
	h.submit(SetFirmNameCommand.new("Cheap IT"))
	h.submit(ConnectCableCommand.new("laptop/eth0", "switch/11"))
	h.submit(SetDhcpCommand.new("router5", true, "192.168.1.100", "192.168.1.150"))
	await wait(1.0)
	check("ready for Micke's machine", step() == "make_machine", step())


func edit_of(group: Dictionary, field: String) -> LineEdit:
	return (group[field] as Dictionary)["edit"] as LineEdit


func open_tab(at: int) -> void:
	var tabs: TabBar = sheet("_router5_sheet").get("_tabs") as TabBar
	var rect: Rect2 = tabs.get_tab_rect(at)
	await mouse(tabs.get_global_transform() * rect.get_center())
	await wait(0.2)


func use_router5() -> void:
	await aim("Router5", Vector3(0.1, 0, 0.8))
	await click_world()
	await wait(0.5)
	check("the router's sheet opens", sheet("_router5_sheet").is_open, prompt())


func screen_edit(edit: LineEdit, text: String) -> void:
	await screen_click("pc1", centre_of(edit))
	await tap(KEY_A, 0, true)
	await tap(KEY_DELETE)
	await type(text)


func _play_server() -> void:
	print("== the advert")
	await expect_step("read_ad", "is closing")
	check("the room marks the advert", mark_texts() == PackedStringArray(["the advert"]), str(mark_texts()))
	await use_thing("Advert", BENCH_FROM, "Read the page from the newspaper", "_advert_sheet")
	await snap("advert")
	var call: PhoneCall = sheet("_advert_sheet").get("_call") as PhoneCall
	call.pace = 0.1
	await press(sheet("_advert_sheet"), "Call about the server")
	await wait(3.5)
	check("ringing buys nothing", orders_of("t140").is_empty())
	await press(sheet("_advert_sheet"), "Hang up")
	await wait(0.3)
	check("hanging up buys nothing", orders_of("t140").is_empty() and not call.is_on())
	await press(sheet("_advert_sheet"), "Call about the server")
	await wait(4.0)
	await snap("birgit")
	await press(sheet("_advert_sheet"), "\u201cI'll take it, for 1\u00a0800\u00a0kr.\u201d")
	await wait(3.0)
	check("the server is bought once", orders_of("t140").size() == 1)
	await esc_closes("_advert_sheet")
	await expect_step("wait_server", "tomorrow")
	check("the call is over", not call.is_on())
	var card: String = await go_home("Go home", "server_day")
	check("the card says something heavy came", card.contains("heavy"), card)

	print("== onto the tyres")
	await expect_step("place_server", "blanket")
	await snap("server_by_the_door")
	await carry_box("ServerBox", "server", Vector3(0.75, 0, 0.1))
	await snap("carrying_the_server")
	check("prompt: put it down", prompt() == "Put the server down here", prompt())
	await click_world()
	await wait(0.8)
	check("the server is on the tyres", bool(device("server")["present"]))
	await expect_step("level_server", "puck")
	await look(Vector3(-0.5, 0, 0.2), (game.find_child("Server", true, false) as Node3D).global_position + Vector3(0, 0.2, 0))
	await snap("server_leans")
	await aim("Server", Vector3(0.7, 0, 0.5))
	await click_world()
	await wait(0.4)
	check("the server's sheet opens", sheet("_server_sheet").is_open)
	var power: Control = sheet("_server_sheet").get("_power") as Control
	await mouse(centre_of(power))
	await wait(0.4)
	check("it does not start while it leans", not bool(device("server")["power"]))
	await snap("server_refuses")
	await esc_closes("_server_sheet")
	await aim("Puck", Vector3(0.1, 0, 0.6))
	check("prompt: the puck", prompt() == "Take the hockey puck", prompt())
	await click_world()
	await wait(0.4)
	check("taking it does not level anything", not bool(device("server")["level"]) and bool(game.get("_puck_held")))
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.2)
	check("right click puts it back", not bool(game.get("_puck_held")))
	await aim("Puck", Vector3(0.1, 0, 0.6))
	await click_world()
	var corner: Vector3 = (game.get("_puck_spot") as Node3D).global_position
	await look(corner + Vector3(0.8, 0, 0.5), corner)
	await wait(0.3)
	check("prompt: the corner", prompt() == "Push the puck in under the low corner", prompt())
	await snap("puck_in_hand")
	await click_world()
	await wait(2.2)
	check("it is level", bool(device("server")["level"]))
	await look(Vector3(-0.5, 0, 0.2), (game.find_child("Server", true, false) as Node3D).global_position + Vector3(0, 0.2, 0))
	await snap("server_level")

	print("== power, cable, address")
	await expect_step("power_server", "Level enough")
	await aim("Server", Vector3(0.7, 0, 0.5))
	await click_world()
	await wait(0.5)
	await mouse(centre_of(power))
	await wait(0.5)
	check("it is on", bool(device("server")["power"]))
	await wait(3.0)
	check("nobody talks while it starts", (sheet("_server_sheet").get("_boot") as Label).visible)
	await snap("server_counts")
	await wait(4.6)
	await snap("server_starts")
	await wait(2.0)
	check("then its screen is there", (sheet("_server_sheet").get("_screen") as Control).visible)
	await esc_closes("_server_sheet")
	await expect_step("cable_server", "It runs")
	await cable("server/eth0", "switch/10")
	check("the server has a link", bool(port("server", "eth0")["link"]))
	await look(Vector3(0.4, 0, 0.6), Vector3(-1.2, 0.7, -1.0))
	await snap("server_cabled")
	await expect_step("server_address", "192.168.1.5")
	await aim("Server", Vector3(0.7, 0, 0.5))
	await click_world()
	await wait(0.5)
	var fields: Dictionary = sheet("_server_sheet").get("_fields") as Dictionary
	for pair: Array in [["ip", "192.168.1.5"], ["mask", "255.255.255.0"], ["gateway", "192.168.1.1"]]:
		await fill(edit_of(fields, pair[0]), pair[1])
	await press(sheet("_server_sheet"), "Apply")
	await wait(0.4)
	check("the server has its address", str(port("server", "eth0")["ip"]) == "192.168.1.5")
	check("its own screen shows the address", edit_of(fields, "ip").text == "192.168.1.5" and edit_of(fields, "mask").text == "255.255.255.0")
	await snap("server_screen")
	await esc_closes("_server_sheet")
	await expect_step("ping_server", "ping 192.168.1.5")
	await sit("pc1")
	await console("pc1", "ping 192.168.1.5")
	await ping_done()
	check("the server answers and the job is ticked", last_code() == "OK" and bool(firm()["first"][0]), last_code())
	await stand()

	print("== Micke")
	await expect_step("wait_micke", "told Micke")
	card = await go_home("Go home", "micke_day")
	check("the card says Micke is here", card.contains("Micke"), card)
	check("Micke stands in the garage", (game.get_node("Firm/Micke") as Node3D).visible)
	await look(Vector3(0.1, 0, 2.0), (game.get_node("Firm/Micke") as Node3D).global_position + Vector3(0, 1.2, 0))
	await wait(0.5)
	await snap("micke_from_the_door")
	await aim("Micke", Vector3(-0.8, 0, -0.75))
	check("prompt: talk to Micke", prompt() == "Talk to Micke", prompt())
	await click_world()
	await wait(1.0)
	check("Micke speaks in his own voice", said().begins_with("tja") and str(game.get("_voice")) == "voice_high", said())
	await snap("micke_talks")
	for i: int in 4:
		await click_world()
		await wait(0.5)
		if i == 2:
			await snap("micke_about_lasse")
	check("he has said what he wants", str(firm()["customers"]["micke"]["state"]) == "talked", said())
	var named: bool = await until(func() -> bool: return step() == "name_firm", 4.0)
	check("the step is name_firm", named, step())
	await click_world()
	await wait(0.6)
	check("the form opens", sheet("_name_sheet").is_open)
	await press(sheet("_name_sheet"), "Suggest a name")
	await wait(0.2)
	var boxes: LineEdit = sheet("_name_sheet").get("_boxes") as LineEdit
	check("two words are drawn", boxes.text.contains(" "), boxes.text)
	await snap("firm_name")
	await press(sheet("_name_sheet"), "Write it in")
	await wait(0.6)
	check("the firm has a name", str(firm()["name"]) == boxes.text.strip_edges() and not sheet("_name_sheet").is_open, str(firm()["name"]))

	print("== his laptop")
	await until(func() -> bool: return step() == "cable_laptop", 4.0)
	await cable("laptop/eth0", "switch/11")
	check("the laptop has a link and no address", bool(port("laptop", "eth0")["link"]) and str(port("laptop", "eth0")["ip"]) == "")
	await snap("laptop_cabled")
	await until(func() -> bool: return step() == "dhcp_on", 4.0)
	await use_router5()
	var router: Sheet = sheet("_router5_sheet")
	await mouse(centre_of(router.get("_dhcp_box") as Control))
	var dhcp: Dictionary = router.get("_dhcp") as Dictionary
	await fill(edit_of(dhcp, "first"), "192.168.1.5")
	await fill(edit_of(dhcp, "last"), "192.168.1.20")
	await tap(KEY_ENTER)
	await wait(0.5)
	check("a range over the server's address is caught", step() == "dhcp_overlap" and not bool(firm()["first"][1]), step())
	await snap("dhcp")
	await fill(edit_of(dhcp, "first"), "192.168.1.100")
	await fill(edit_of(dhcp, "last"), "192.168.1.150")
	await tap(KEY_ENTER)
	await wait(0.5)
	check("the laptop got the first address and the job is ticked", str(port("laptop", "eth0")["ip"]) == "192.168.1.100" and bool(firm()["first"][1]))
	await esc_closes("_router5_sheet")
	await expect_step("make_machine", "Now his machine")


func _play_customer() -> void:
	print("== Micke's machine")
	await sit("pc1")
	var monitor: MonitorScreen = (game.get("_monitors") as Dictionary)["pc1"]
	var tasks: Dictionary = monitor.screen.get("_tasks") as Dictionary
	check("sitting down brings the Server window up", str(monitor.screen.get("_active")) == "server")
	var window: Control = monitor.screen.get("_server") as Control
	await screen_edit(window.get("_address") as LineEdit, "192.168.1.99")
	await screen_press("pc1", "Connect")
	await wait(0.6)
	check("a wrong address gives no page", str(window.get("_connected_ip")) == "" and last_code() != "OK", last_code())
	await screen_edit(window.get("_address") as LineEdit, "192.168.1.5")
	await screen_press("pc1", "Connect")
	await wait(0.6)
	check("the server's page opens", str(window.get("_connected_ip")) == "192.168.1.5", last_code())
	await screen_press("pc1", "New machine")
	await wait(0.3)
	var edits: Dictionary = window.get("_edits") as Dictionary
	for pair: Array in [["name", "vrangbo"], ["ip", "192.168.1.30"], ["mask", "255.255.255.0"], ["gateway", "192.168.1.1"]]:
		await screen_edit(edits[pair[0]] as LineEdit, pair[1])
	var sliders: Dictionary = window.get("_sliders") as Dictionary
	var steps: Dictionary = window.get("_slider_steps") as Dictionary
	for pair: Array in [["memory", 256.0], ["disk", 10.0]]:
		var slider: HSlider = sliders[pair[0]]
		var presses: int = 0
		while not is_equal_approx(slider.value, pair[1]) and presses < 60:
			var button: Button = (steps[pair[0]] as Array)[1 if slider.value < float(pair[1]) else 0] as Button
			await screen_click("pc1", centre_of(button))
			presses += 1
		check("%s is set to %d" % [pair[0], int(pair[1])], is_equal_approx(slider.value, pair[1]), str(slider.value))
	await snap("new_machine")
	await screen_press("pc1", "Make it")
	await wait(0.5)
	check("the machine is made and off", (device("server")["machines"] as Array).size() == 1 and step() == "start_machine", step())
	await screen_press("pc1", "Start")
	await wait(0.5)
	check("it runs", bool(device("server")["machines"][0]["on"]))
	await snap("machine_runs")
	await stand()

	print("== Micke logs in, and goes home")
	await until(func() -> bool: return step() == "micke_inside", 4.0)
	await aim("Micke", Vector3(-0.8, 0, -0.75))
	check("prompt: ask him to log in", prompt() == "Ask Micke to log in", prompt())
	await click_world()
	await wait(1.2)
	check("he is in from the inside", bool(firm()["first"][2]) and said().begins_with("i'm in"), said())
	await until(func() -> bool: return step() == "micke_home", 4.0)
	var card: String = await go_home("Go home", "micke_leaves")
	check("the card says he went home", card.contains("gone home"), card)
	check("he and the laptop are gone", not (game.get_node("Firm/Micke") as Node3D).visible and not bool(device("laptop")["present"]))

	print("== from outside")
	await expect_step("open_door", "He's at home")
	await sit("pc1")
	if str(monitor.screen.get("_active")) != "mail":
		await screen_click("pc1", centre_of(tasks["mail"] as Control))
	await wait(0.3)
	await screen_press("pc1", "Ask Micke to try")
	await wait(1.0)
	check("the firewall stops him", last_code() == "BLOCKED_BY_FIREWALL", last_code())
	await snap("micke_blocked")
	await screen_press("pc1", "Why?")
	await wait(0.6)
	check("Why? opens the trace", sheet("_trace_sheet").is_open)
	await snap("trace_from_outside")
	await esc_closes("_trace_sheet")
	await stand()
	await use_router5()
	await open_tab(2)
	var router: Sheet = sheet("_router5_sheet")
	for text: String in ["22", "80"]:
		if text == "80":
			# The second is a copy of the first with another port.
			var first: int = int((device("router5")["rules"] as Array)[0]["id"])
			await mouse(centre_of(router.call("row_button", first, "Copy") as Control))
			await wait(0.3)
			await snap("rule_copied")
		await fill(edit_of(router.get("_rule"), "port"), text)
		if text == "22":
			await fill(edit_of(router.get("_rule"), "to_ip"), "192.168.1.30")
		await mouse(centre_of(router.get("_rule_go") as Control))
		await wait(0.6)
	var rules: Array = device("router5")["rules"]
	check("two rules lead to his machine", rules.size() == 2 and rules.all(func(rule: Dictionary) -> bool: return str(rule["to_ip"]) == "192.168.1.30"), str(rules))
	await snap("from_outside")
	await esc_closes("_router5_sheet")
	await expect_step("ask_micke", "front door")
	await sit("pc1")
	if str(monitor.screen.get("_active")) != "mail":
		await screen_click("pc1", centre_of(tasks["mail"] as Control))
	await wait(0.3)
	await screen_press("pc1", "Ask Micke to try")
	await wait(1.0)
	check("he is in from home", last_code() == "OK" and bool(firm()["first"][3]), last_code())
	check("his mail has come", (monitor.screen.get("_mails") as Array).size() == 4, str((monitor.screen.get("_mails") as Array).size()))
	await snap("it_works")
	await stand()

	print("== invoice number 1")
	await expect_step("write_invoice", "That's a customer")
	await use_thing("InvoicePad", BENCH_FROM, "Fill in a blank invoice", "_invoice_sheet")
	await snap("invoice")
	await press(sheet("_invoice_sheet"), "Post it")
	await wait(0.5)
	check("the invoice is sent once", (firm()["invoices"] as Array).size() == 1)
	await esc_closes("_invoice_sheet")
	await expect_step("wait_payment", "Posted")
	var before: int = int(firm()["money"])
	card = await go_home("Go home", "paid")
	check("he paid", card.contains("199") and int(firm()["money"]) == before + 199, card)
	await expect_step("first_done", "199 kronor")
	await use_thing("InvoiceCopy", Vector3(0.1, 0, 0.7), "Stamp the copy of invoice 1", "_invoice_sheet")
	await press(sheet("_invoice_sheet"), "Stamp it")
	await wait(0.6)
	check("the copy is stamped, and only once", (firm()["seen"] as Dictionary).has("stamped_1") and not (sheet("_invoice_sheet").get("_stamp_it") as Button).visible)
	await snap("invoice_paid")
	await esc_closes("_invoice_sheet")
	await snap("the_end_of_it")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) as Dictionary
	check("the save is the new kind and holds the customer", int(saved["version"]) == 6 and JSON.stringify(saved).contains("vrangbo"))
