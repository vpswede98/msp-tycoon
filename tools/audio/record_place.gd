extends SceneTree
## Records what a place sounds like by itself, straight from the game's own mixer and at its own pace.
## Nothing is played on the speakers. measure_sounds.py --recording says what comes back in it.
##
##   godot --headless --audio-driver Dummy --path . --script res://tools/audio/record_place.gd -- out=C:/room.wav place=clinic seconds=600 day=95
##
## More: hour=17.5  patient (Eva has one)  from=CameraReception (a marker under Places)  only=drill
## (that source alone, every eight seconds)  sit=SeatMicke
## place=garage records the garage in the same way, to compare with: it has a saved game of its own.

const FOLDER := "user://record_place"
const ALONE_EVERY := 8.0

var _args: Dictionary[String, String] = {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	_run.call_deferred()


func _run() -> void:
	var place: String = _args.get("place", "clinic")
	var day: int = int(_args.get("day", "95"))
	var only: String = _args.get("only", "")
	var mix: PlaceMix = null
	if place == "garage":
		await _garage(day)
	else:
		var room: Node3D = (load("res://game/places/%s.tscn" % place) as PackedScene).instantiate() as Node3D
		root.add_child(room)
		var bank := SoundBank.new()
		root.add_child(bank)
		var ears := Camera3D.new()
		root.add_child(ears)
		ears.global_transform = (room.get_node("Places/" + _args.get("from", "CameraReception" if place == "clinic" else "CameraRoom")) as Node3D).global_transform
		ears.make_current()
		mix = PlaceMix.new()
		room.add_child(mix)
		mix.setup(place, room, bank)
		mix.set_day(day)
		mix.set_hour(float(_args.get("hour", "17.5")))
		mix.set_treating(_args.has("patient"))
		if _args.has("sit"):
			mix.set_sitting(_args["sit"], true, false)
		if only != "":
			var waits: Dictionary = mix.get("_wait")
			for source: String in waits:
				waits[source] = INF
			for loop: AudioStreamPlayer3D in (mix.get("_loops") as Dictionary).values():
				loop.stop()
			mix.set("_worked", 1)  # the compressor has something to do
	await create_timer(0.5).timeout
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recorder)
	recorder.set_recording_active(true)
	var from: int = Time.get_ticks_msec()
	var last: int = -1
	while Time.get_ticks_msec() - from < int(float(_args.get("seconds", "600")) * 1000.0):
		var turn: int = int(float(Time.get_ticks_msec() - from) / 1000.0 / ALONE_EVERY)
		if only != "" and turn != last:
			last = turn
			mix.let_happen(only)
		await process_frame
	recorder.set_recording_active(false)
	var recording: AudioStreamWAV = recorder.get_recording()
	recording.save_to_wav(_args["out"])
	print("RECORDED %s %.1f s at %d Hz" % [_args["out"], recording.get_length(), recording.mix_rate])
	quit()


## The garage with nobody talking or typing, seen from the chair at PC-1.
func _garage(day: int) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	GameSettings.path = FOLDER + "/settings.cfg"
	GarageGame.save_path = FOLDER + "/save_%d.json" % OS.get_process_id()
	var game: GarageGame = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(game)
	await create_timer(0.5).timeout
	game.set("_line_ready_at", INF)
	(game.get("_friend") as FriendView).key_struck.disconnect(Callable(game, "_on_friend_key"))
	(game.get("_devices")["server"] as Node).call("show_state", true, true, true)
	(game.get("_player") as Player).lean_to((game.get("_monitors")["pc1"] as MonitorScreen).sit_view(0.8, 0.0), 40.0, 0.01)
	(game.get("_ambience") as RoomAmbience).set_day(day)
