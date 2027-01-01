extends SceneTree
## How long it takes from the engine's own start until the start screen can be used, as a player has it: nothing of the game is read before.
## With 30 playthroughs in a folder of its own.
##
##   godot --audio-driver Dummy --path . --script res://tests/start_time.gd -- 1920x1080 <a save, which is only read>

var home: String = "user://start_time_%d" % OS.get_process_id()


func _initialize() -> void:
	root.unfocusable = true
	root.position = Vector2i(-6000, -4000)
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	root.size = Vector2i(int(args[0].get_slice("x", 0)), int(args[0].get_slice("x", 1)))
	Playthroughs.keep_in(home)
	GameSettings.path = home + "/settings.cfg"
	DirAccess.make_dir_recursive_absolute(home)
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1])) as Dictionary
	for i: int in 30:
		Playthroughs.put_down(save, "Number %d" % (i + 1))
	var from: int = Time.get_ticks_msec()
	change_scene_to_file("res://game/start/start_screen.tscn")
	var longest: int = 0
	var last: int = from
	while true:
		await process_frame
		longest = maxi(longest, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
		if current_scene != null and current_scene.get("_page") != null and (current_scene.get("_page") as Control).visible:
			break
	print("START_TIME with 30 saves: the page after %d ms, the longest picture %d ms" % [Time.get_ticks_msec() - from, longest])
	from = Time.get_ticks_msec()
	last = from
	longest = 0
	while Time.get_ticks_msec() - from < 3000:
		await process_frame
		longest = maxi(longest, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
	print("START_TIME while the garage is read behind it: the longest picture %d ms" % longest)
	while ResourceLoader.load_threaded_get_status(SceneChange.GARAGE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await process_frame
	current_scene.queue_free()
	await create_timer(0.3).timeout
	_empty(home)
	quit()


func _empty(from: String) -> void:
	if not from.begins_with("user://start_time_"):
		return
	for name: String in DirAccess.get_directories_at(from):
		_empty(from.path_join(name))
	for name: String in DirAccess.get_files_at(from):
		DirAccess.remove_absolute(from.path_join(name))
	DirAccess.remove_absolute(from)
