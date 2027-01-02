extends SceneTree
## Records what the packing room at Barometerboden sounds like, straight from the game's own mixer. Nothing is played on the speakers.
## measure_sounds.py --recording says what comes back in it.
##
##   godot --headless --audio-driver Dummy --path . --script res://tools/audio/record_clocks.gd -- out=C:/clocks.wav seconds=30 from=StandHelper clock=10.12
##
## More: walk (from the door along the wall to the table)  sheet (the printer works once)  speak (somebody talks in the middle of it)

var _args: Dictionary[String, String] = {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	_run.call_deferred()


func _run() -> void:
	var room := (load("res://game/places/barometerboden.tscn") as PackedScene).instantiate() as BarometerbodenRoom
	root.add_child(room)
	var bank := SoundBank.new()
	root.add_child(bank)
	var ears := Camera3D.new()
	root.add_child(ears)
	ears.global_transform = (room.get_node("Places/" + _args.get("from", "StandHelper")) as Node3D).global_transform.translated(Vector3(0, 1.62, 0))
	ears.make_current()
	var clock: PackedStringArray = _args.get("clock", "10.12").split(".")
	room.set_clock(int(clock[0]), int(clock[1]))
	var mix := ClockWallMix.new()
	room.add_child(mix)
	mix.setup(room, bank)
	await create_timer(1.5).timeout
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recorder)
	recorder.set_recording_active(true)
	var long: float = float(_args.get("seconds", "30"))
	if _args.has("walk"):
		var way: Tween = create_tween()
		way.tween_property(ears, "global_position", Vector3(-1.7, 1.62, 1.2), long * 0.4)
		way.tween_property(ears, "global_position", Vector3(-1.8, 1.62, -1.6), long * 0.5)
	if _args.has("sheet"):
		create_tween().tween_callback(room.print_sheet).set_delay(long * 0.4)
	if _args.has("speak"):
		create_tween().tween_callback(mix.hush.bind(long * 0.3)).set_delay(long * 0.4)
	await create_timer(long).timeout
	recorder.set_recording_active(false)
	var recording: AudioStreamWAV = recorder.get_recording()
	recording.save_to_wav(_args["out"])
	print("RECORDED %s %.1f s at %d Hz" % [_args["out"], recording.get_length(), recording.mix_rate])
	quit()
