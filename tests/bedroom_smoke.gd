extends "res://tests/screen_test.gd"
## Plays the bedroom by itself with a mouse, in a real window.
##
##   godot --path . --script res://tests/bedroom_smoke.gd -- <pictures> 1920x1080 [High] [look|straight|wild|idle|all]

const LINES: Array = ["hello? it's micke. were you asleep?", "the forum's down. everything's down. nobody in the club can read a thing.",
		"i put the summer tyres up for sale tonight. who's going to see them now?",
		"you have to go out to the garage. now. please. i'll stay awake."]
const MICKE := "Micke"

var window_size := Vector2i(1920, 1080)
var shots: String = ""
var bed: BedroomRoom
var passed: int = 0
var failed: int = 0
var answer: Array = []
var began: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	shots = args[0]
	DirAccess.make_dir_recursive_absolute(shots)
	window_size = Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	DisplayServer.window_set_size(window_size)
	GraphicsPresets.apply(args[2] if args.size() > 2 else "High", null, root)
	_run.call_deferred(args[3] if args.size() > 3 else "all")


func check(what: String, ok: bool, detail: String = "") -> void:
	passed += 1 if ok else 0
	failed += 0 if ok else 1
	print("  ok    " if ok else "  FAIL  ", what, "" if ok else "  " + detail)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func snap(file_name: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(shots.path_join(file_name + ".png"))


func until(condition: Callable, seconds: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if bool(condition.call()):
			return true
		await process_frame
	return bool(condition.call())


func is_in(which: BedroomRoom.Phase) -> Callable:
	return func() -> bool: return bed.phase == which


func button(which: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.pressed = down
	event.position = Vector2(root.size) * 0.5
	event.global_position = event.position
	Input.parse_input_event(event)
	await process_frame


func click(which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await button(which, true)
	await button(which, false)


func move(by: Vector2, steps: int = 12) -> void:
	for i: int in steps:
		var event := InputEventMouseMotion.new()
		event.position = Vector2(root.size) * 0.5
		event.global_position = event.position
		event.relative = by / float(steps)
		Input.parse_input_event(event)
		await process_frame


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func prompt() -> String:
	var tag: Control = bed.hud().get("_tag") as Control
	return (bed.hud().get("_tag_label") as Label).text if tag.visible else ""


func start() -> void:
	bed = (load("res://game/places/bedroom.tscn") as PackedScene).instantiate() as BedroomRoom
	bed.position = Vector3(0, -60, 0)
	root.add_child(bed)
	answer = []
	began = Time.get_ticks_msec()
	_play()


func _play() -> void:
	answer.append(await bed.play(LINES, MICKE, "02:20"))


func seconds() -> float:
	return float(Time.get_ticks_msec() - began) / 1000.0


func over(name: String, longest: float) -> void:
	check(name + ": it comes to its end", await until(func() -> bool: return not answer.is_empty(), longest) and bool(answer[0]))
	print("        %s took %.1f s" % [name, seconds()])
	bed.queue_free()
	await process_frame
	await process_frame


func _run(what: String) -> void:
	await wait(0.3)
	if what in ["straight", "all"]:
		await _straight()
	if what in ["look", "all"]:
		await _look_around()
	if what in ["wild", "all"]:
		await _wild()
	if what in ["idle", "all"]:
		await _idle()
	print("BEDROOM_SMOKE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


## Somebody who does what the screen says and reads what is written.
func _straight() -> void:
	print("== straight through")
	start()
	await until(is_in(BedroomRoom.Phase.WAKING), 5.0)
	await wait(0.8)
	await snap("01_eyes_half_open")
	await until(is_in(BedroomRoom.Phase.RINGING), 5.0)
	await wait(0.4)
	await snap("02_first_ring")
	await wait(0.95)
	await snap("03_between_two_rings")
	await wait(1.1)
	check("the dot is on the phone by itself", prompt() == "Answer the phone", prompt())
	await snap("04_it_rings")
	await click()
	check("the click takes it", bed.phase == BedroomRoom.Phase.RISING)
	for i: int in 6:
		await wait(0.24)
		await snap("05_rising_%d" % i)
	await until(is_in(BedroomRoom.Phase.READING), 5.0)
	await wait(0.7)
	await snap("06_who_is_it")
	await until(is_in(BedroomRoom.Phase.CALL), 5.0)
	for i: int in LINES.size():
		check("line %d is Micke's own" % i, await until(func() -> bool: return bed.hud().spoken_text() == str(LINES[i]), 20.0), bed.hud().spoken_text())
		await until(func() -> bool: return not bed.hud().is_writing(), 20.0)
		await wait(0.3)
		await snap("07_line_%d" % i)
	await until(is_in(BedroomRoom.Phase.TIME), 20.0)
	await wait(0.8)
	await snap("08_the_time")
	await wait(1.25)
	await snap("09_light_out")
	await over("straight", 20.0)


func _look_around() -> void:
	print("== looking round first")
	start()
	await until(is_in(BedroomRoom.Phase.RINGING), 8.0)
	await wait(1.5)
	for way: Array in [["ceiling", Vector2(120, -420)], ["wall_behind", Vector2(380, 300)], ["lamp", Vector2(-230, 60)], ["down_the_bed", Vector2(-1600, -20)],
			["window", Vector2(780, -60)], ["far_left", Vector2(-3000, 0)], ["far_right", Vector2(5000, 0)], ["down", Vector2(-1400, 1500)]]:
		await move(way[1])
		await until(func() -> bool: return fmod(float(bed.get("_clock")), 2.0) > 0.3 and fmod(float(bed.get("_clock")), 2.0) < 0.6, 4.0)
		await snap("10_look_" + str(way[0]))
	await _turn_to("Things/UseLamp")
	check("prompt: the lamp", prompt() == "Turn on the lamp", prompt())
	await snap("11_lamp")
	await click()
	check("the lamp answers nothing", bed.phase == BedroomRoom.Phase.RINGING)
	await button(MOUSE_BUTTON_RIGHT, true)
	await wait(0.7)
	check("the right button looks closer here as well", absf(bed.camera().fov - Player.CLOSE_FOV) < 0.6, str(bed.camera().fov))
	await button(MOUSE_BUTTON_RIGHT, false)
	await wait(0.7)
	check("and back", is_equal_approx(bed.camera().fov, Player.FOV))
	var asked: Array = []
	bed.pause_wanted.connect(func() -> void: asked.append(1))
	await key(KEY_ESCAPE)
	check("Escape asks for the pause", asked.size() == 1)
	bed.hold(true)
	var stood: float = float(bed.get("_clock"))
	await wait(1.0)
	await click()
	check("held, nothing goes on", is_equal_approx(stood, float(bed.get("_clock"))) and bed.phase == BedroomRoom.Phase.RINGING)
	bed.hold(false)
	await wait(0.3)
	check("and then it does", float(bed.get("_clock")) > stood)
	await _turn_to("Phone/UsePhone")
	check("prompt: the phone", prompt() == "Answer the phone", prompt())
	await click()
	await until(is_in(BedroomRoom.Phase.CALL), 8.0)
	for way: Array in [["table", Vector2(-520, 160)], ["ahead", Vector2(520, -40)], ["door", Vector2(560, 0)], ["bed", Vector2(300, 200)], ["feet", Vector2(-700, 400)]]:
		await move(way[1])
		await snap("12_sitting_" + str(way[0]))
	await over("looking round", 60.0)


func _turn_to(path: String) -> void:
	for i: int in 40:
		var to: Vector3 = bed.camera().global_transform.affine_inverse() * (bed.get_node(path) as Node3D).global_position
		var off := Vector2(atan2(to.x, -to.z), -atan2(to.y, Vector2(to.x, to.z).length()))
		if off.length() < 0.01:
			break
		await move(off.rotated(0.17) / 0.0022 * 0.6, 1)
	await process_frame


func _wild() -> void:
	print("== clicking wildly")
	start()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	while answer.is_empty() and seconds() < 90.0:
		await click(MOUSE_BUTTON_RIGHT if rng.randf() < 0.2 else MOUSE_BUTTON_LEFT)
		if rng.randf() < 0.3:
			await move(Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60)), 2)
		await key([KEY_SPACE, KEY_ENTER, KEY_E, KEY_W, KEY_TAB, KEY_F1][rng.randi_range(0, 5)])
	await over("wild", 1.0)
	start()
	await wait(4.0)
	bed.stop()
	check("stopped half way it says so", not answer.is_empty() and not bool(answer[0]))
	bed.queue_free()
	await process_frame


func _idle() -> void:
	print("== nothing at all for a minute")
	start()
	await wait(64.0)
	check("it still rings", bed.phase == BedroomRoom.Phase.RINGING and prompt() == "Answer the phone", prompt())
	await click()
	await over("idle", 60.0)
