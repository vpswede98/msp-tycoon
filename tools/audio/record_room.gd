extends SceneTree
## Records what the garage sounds like by itself, as it is heard from the chair at PC-1, straight
## from the game's own mixer. Nothing is played on the speakers.
##
##   godot --headless --audio-driver Dummy --path . --script res://tools/audio/record_room.gd -- <out.wav> <quiet|room|lively> [seconds] [day] [what]
##
## The pauses in the game are minutes long, so here each thing is told when to happen: see CUES.
## Day 56 is late March: the street is wet, the eaves drip and the blackbird has come, so all of it
## is heard at once. With `what` ("loops", "radiator", "car", ...) only that is recorded.

const CUES: Dictionary[String, Array] = {
	"quiet": [[2.0, "radiator"], [15.0, "car"], [31.0, "bird"]],
	"room": [[1.5, "radiator"], [8.0, "drip"], [14.0, "car"], [25.0, "wind"], [31.0, "bird"]],
	"lively": [[1.0, "radiator"], [3.0, "bird"], [5.0, "car"], [12.0, "drip"], [17.0, "wind"], [25.0, "car"], [30.0, "bird"]],
}
const FOLDER := "user://record_room"
const ALONE_EVERY := 12.0

var game: GarageGame


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	RoomMix.use = args[1]
	DirAccess.make_dir_recursive_absolute(FOLDER)
	GameSettings.path = FOLDER + "/settings.cfg"
	GarageGame.save_path = FOLDER + "/%s.json" % args[0].get_file().get_basename()
	DirAccess.remove_absolute(GarageGame.save_path)
	game = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(game)
	_record.call_deferred(args[0], args[1], float(args[2]) if args.size() > 2 else 40.0,
			int(args[3]) if args.size() > 3 else 56, args[4] if args.size() > 4 else "")


func _record(out: String, mix: String, seconds: float, day: int, what: String) -> void:
	await create_timer(0.5).timeout
	# Nobody talks or types.
	game.set("_line_ready_at", INF)
	(game.get("_friend") as FriendView).key_struck.disconnect(Callable(game, "_on_friend_key"))
	(game.get("_devices")["server"] as Node).call("show_state", true, what in ["", "loops", "disk"], true)
	var monitor: MonitorScreen = game.get("_monitors")["pc1"] as MonitorScreen
	(game.get("_player") as Player).lean_to(monitor.sit_view(0.8, 0.0), 40.0, 0.01)
	var ambience: RoomAmbience = game.get("_ambience") as RoomAmbience
	ambience.set_day(day)
	var waits: Dictionary = ambience.get("_wait")
	for source: String in waits:
		waits[source] = INF if what != "" or source != "disk" else 2.0
	if not what in ["", "loops"]:
		for player: AudioStreamPlayer3D in (ambience.get("_loops") as Dictionary).values():
			player.stop()
	await create_timer(0.5).timeout
	var cues: Array = CUES[mix].duplicate() if what == "" else []
	if not what in ["", "loops"]:
		for i: int in int(seconds / ALONE_EVERY):
			cues.append([0.5 + ALONE_EVERY * float(i), what])
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recorder)
	recorder.set_recording_active(true)
	var from: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < int(seconds * 1000.0) + 200:
		if not cues.is_empty() and Time.get_ticks_msec() - from > float(cues[0][0]) * 1000.0:
			ambience.let_happen(str(cues.pop_front()[1]))
		await process_frame
	recorder.set_recording_active(false)
	var recording: AudioStreamWAV = recorder.get_recording()
	recording.save_to_wav(out)
	print("RECORDED %s %.1f s at %d Hz" % [out, recording.get_length(), recording.mix_rate])
	quit()
