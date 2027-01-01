extends "res://tests/screen_player.gd"
## The same as screen_player.gd, but the game begins where it begins for everybody: at the start screen. From there the player goes wherever they like, network
## mode too. Everything that is saved lies in a folder of this run.
##
##   godot --path . --script res://tests/start_player.gd -- <folder> 1920x1080 <a name for this run> <a save that is there from before, or "new">
##
## Orders as there, and:   key <Ctrl+Z|Ctrl+Y|Ctrl+C|Ctrl+V ...>      turn and walk only where there is somebody who walks
##
## What was saved is left in <folder>/kept.

const START := "res://game/start/start_screen.tscn"

var home: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	shots = args[0]
	DirAccess.make_dir_recursive_absolute(shots)
	window_size = Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	DisplayServer.window_set_size(window_size)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	mode = args[2]
	home = shots.path_join("kept")
	DirAccess.make_dir_recursive_absolute(home)
	Playthroughs.keep_in(home)
	LabFile.home = home.path_join("sheets")
	LabFile.thrown = home.path_join("sheets_thrown_away")
	NetworkMode.prefs_path = home.path_join("network_mode.cfg")
	GameSettings.path = home.path_join("settings.cfg")
	if args[3] != "new" and not FileAccess.file_exists(Playthroughs.old_save):
		DirAccess.copy_absolute(args[3], ProjectSettings.globalize_path(Playthroughs.old_save))
	_run.call_deferred()


func _run() -> void:
	Engine.max_fps = 20
	change_scene_to_file(START)
	await wait(4.0)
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
				quit(0)
				return
			await _one(line.strip_edges())
		await wait(0.5)
		await _picture(turn_number)
		turn_number += 1
	quit(0)


func _one(line: String) -> void:
	var words: PackedStringArray = line.split(" ", false)
	player = current_scene.get_node_or_null("Player") as Player if current_scene != null else null
	if words.size() == 2 and words[0] == "key" and words[1].begins_with("Ctrl+"):
		await tap(OS.find_keycode_from_string(words[1].substr(5)), 0, true)
		await wait(0.3)
	elif words.size() > 0 and words[0] == "turn" and player == null:
		return
	else:
		await _do(line)
