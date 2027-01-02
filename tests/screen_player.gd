extends "res://tests/play_through.gd"
## Lets somebody play the game who only sees pictures of it and only has a mouse and a
## keyboard. Orders are read from <folder>/do_<n>.txt, one a line. When they are done the
## screen is saved as <folder>/see_<n>.png. It tells nothing about the game that is not on
## the screen.
##
##   godot --path . --script res://tests/screen_player.gd -- <folder> 1920x1080 <a name for this run> <a save to start from, or "new">
##
## Orders:  turn <right> <down>   degrees, when walking (left and up are negative)
##          walk <w|a|s|d> <seconds>
##          click                 on what the dot in the middle points at, when walking
##          click <x> <y>         in the picture's pixels, when there is a pointer
##          rightclick [x y]      double <x> <y>      wheel <x> <y> <notches, down is positive>
##          hold <seconds> [x y]  keeps the mouse button down on what the dot points at, or on a place in the picture
##          drag <x> <y> <x> <y>  takes hold in the first place and lets go in the second
##          type <text>           key <Enter|Escape|Tab|Backspace|Space|F1|Up|Down|Left|Right|Delete|Home|End|C>
##          clear                 empties the field that is being typed in
##          wait <seconds>        quit
##
## The game's own save is copied to <folder>/save_now.json after every order, so that somebody else can go on from there.

const MAX_SECONDS := 9000.0


func _run() -> void:
	Engine.max_fps = 20  # several of these games run side by side
	await wait(0.3)
	var from: String = OS.get_cmdline_user_args()[3]
	if from != "new":
		await stop_game()
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(from))
		if not raw is Dictionary or SaveFile.write(raw as Dictionary, SAVE) == false:
			push_error("no such save: " + from)
			quit(1)
			return
		await start_game()
	player = game.get_node("Player") as Player
	await wait(3.0)
	await _picture(0)
	var turn_number: int = 1
	var end: int = Time.get_ticks_msec() + int(MAX_SECONDS * 1000.0)
	while Time.get_ticks_msec() < end:
		var path: String = shots.path_join("do_%d.txt" % turn_number)
		if not FileAccess.file_exists(path):
			await wait(0.1)
			continue
		await wait(0.05)
		for line: String in FileAccess.get_file_as_string(path).split("\n", false):
			if line.strip_edges() == "quit":
				await stop_game()
				_keep_save()
				clean_up()
				quit(0)
				return
			await _do(line.strip_edges())
		await wait(0.5)
		await _picture(turn_number)
		_keep_save()
		turn_number += 1
	await stop_game()
	clean_up()
	quit(0)


func _keep_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE), shots.path_join("save_now.json"))


func _picture(number: int) -> void:
	await shot("part_%d" % number)
	# Whole before it has its name, so nobody reads half of it.
	DirAccess.rename_absolute(shots.path_join("part_%d.png" % number), shots.path_join("see_%d.png" % number))


func _do(line: String) -> void:
	var words: PackedStringArray = line.split(" ", false)
	if words.is_empty():
		return
	var at := Vector2.ZERO
	if words.size() >= 3 and words[0] in ["click", "rightclick", "double", "wheel"]:
		at = Vector2(float(words[1]), float(words[2])) / root.get_final_transform().get_scale()
	match words[0]:
		"turn":
			await _turn(float(words[1]), float(words[2]))
		"walk":
			var code: Key = OS.find_keycode_from_string(words[1].to_upper())
			key(code, true)
			await wait(clampf(float(words[2]), 0.05, 4.0))
			key(code, false)
			await wait(0.25)
		"click", "rightclick", "double":
			var button: MouseButton = MOUSE_BUTTON_RIGHT if words[0] == "rightclick" else MOUSE_BUTTON_LEFT
			if at == Vector2.ZERO:
				at = root.get_visible_rect().size * 0.5
			await mouse(at, button)
			if words[0] == "double":
				await mouse(at, button)
			await wait(0.3)
		"hold":
			var where: Vector2 = root.get_visible_rect().size * 0.5
			if words.size() >= 4:
				where = Vector2(float(words[2]), float(words[3])) / root.get_final_transform().get_scale()
			await _pull(where, where, clampf(float(words[1]), 0.1, 15.0))
		"drag":
			var scale: Vector2 = root.get_final_transform().get_scale()
			await _pull(Vector2(float(words[1]), float(words[2])) / scale, Vector2(float(words[3]), float(words[4])) / scale, 0.7)
		"wheel":
			for notch: int in absi(int(words[3])):
				await mouse(at, MOUSE_BUTTON_WHEEL_DOWN if int(words[3]) > 0 else MOUSE_BUTTON_WHEEL_UP)
		"type":
			for letter: String in line.substr(5):
				key(OS.find_keycode_from_string(letter.to_upper()), true, letter.unicode_at(0))
				await process_frame
				key(OS.find_keycode_from_string(letter.to_upper()), false)
				await process_frame
		"clear":
			await tap(KEY_A, 0, true)
			await tap(KEY_BACKSPACE)
		"key":
			await tap(OS.find_keycode_from_string(words[1]), 32 if words[1] == "Space" else 0)
			await wait(0.3)
		"wait":
			await wait(clampf(float(words[1]), 0.0, 20.0))


## The button goes down in the first place, the mouse moves to the second in as long as it takes, and the button goes up.
func _pull(from: Vector2, to: Vector2, seconds: float) -> void:
	var out: Transform2D = root.get_final_transform()
	var last: Vector2 = out * from
	_moves(last, Vector2.ZERO, 0)
	await process_frame
	_presses(last, true)
	var begun: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() < begun + int(seconds * 1000.0):
		await process_frame
		var at: Vector2 = out * from.lerp(to, clampf(float(Time.get_ticks_msec() - begun) / (seconds * 1000.0), 0.0, 1.0))
		if at != last:
			_moves(at, at - last, MOUSE_BUTTON_MASK_LEFT)
		last = at
	_presses(out * to, false)
	await process_frame
	await wait(0.3)


func _moves(at: Vector2, by: Vector2, held: int) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	motion.relative = by
	motion.button_mask = held
	Input.parse_input_event(motion)


func _presses(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)


## The head turns the way it does for a mouse, in steps, so it also stops where a mouse would.
func _turn(right: float, down: float) -> void:
	# In bed, and in the street that night, the room turns the head itself, by the mouse as a player's hand would.
	for room: Node in root.find_children("*", "Node3D", true, false):
		if (room is PhoneNightRoom or room is BedroomRoom) and room.is_processing_input():
			var per_degree: float = deg_to_rad(1.0) / (0.0022 * float(room.get("sensitivity")))
			for i: int in 6:
				var motion := InputEventMouseMotion.new()
				motion.relative = Vector2(right, down) * per_degree / 6.0
				Input.parse_input_event(motion)
				await process_frame
			return
	var before := Vector2(float(player.get("_yaw")), float(player.get("_pitch")))
	if not player.can_look:
		return
	for i: int in 6:
		player.set("_yaw", before.x - deg_to_rad(right) * float(i + 1) / 6.0)
		player.set("_pitch", clampf(before.y - deg_to_rad(down) * float(i + 1) / 6.0, deg_to_rad(-85.0), deg_to_rad(85.0)))
		await process_frame
