extends "res://tests/walk_night_wall.gd"
## Records the moment the generator feeds the street, from the game's own mixer: at the generator, where the
## player stands, in the doorway, and at the bench inside. Nothing is played on the speakers. Two files for each place: all of
## it, and only what comes from the street (the bus "Street"). measure_surge.py says how loud everything is.
##
##   godot --path . --audio-driver Dummy --script res://tools/audio/record_surge.gd -- <folder> 1280x720 sound

const SECONDS := 9.5


func _run() -> void:
	await wait(0.3)
	await stop_game()
	var host := GameHost.new(1)
	host.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(START_SAVE)) as Dictionary))
	for command: NetCommand in [EndDayCommand.new(), NightDoorCommand.new(), RollGeneratorCommand.new(), PlugCommand.new("radiator", false), PlugCommand.new("pc2", false), GeneratorLeadCommand.new(1)]:
		host.submit(command)
	var ready_to_start: Dictionary = host.to_save()
	for place: String in ["generator", "doorway", "bench"]:
		await _begin_from(ready_to_start)
		await _record(place)
	print("RECORD_SURGE failed=%d" % failed)
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func _record(place: String) -> void:
	var all := AudioEffectRecord.new()
	var street := AudioEffectRecord.new()
	var bus: int = AudioServer.get_bus_index(StreetSurge.BUS)
	AudioServer.add_bus_effect(0, all)
	AudioServer.add_bus_effect(bus, street)
	await to_the_cord()
	await click_world()
	await wait(2.5)  # two of the three pulls
	if place == "bench":  # at the generator the head turns by itself
		await look(Vector3(0.2, 0, -1.3), Vector3(0.5, 1.2, 10.0))
	elif place == "doorway":
		await look(Vector3(-0.35, 0, 2.55), Vector3(-4.94, 5.0, 14.1))
	all.set_recording_active(true)
	street.set_recording_active(true)
	var from: int = Time.get_ticks_msec()
	check("it strikes", await until(func() -> bool: return surge().is_striking(), 12.0))
	var struck: float = float(Time.get_ticks_msec() - from) / 1000.0
	await wait(SECONDS)
	all.set_recording_active(false)
	street.set_recording_active(false)
	all.get_recording().save_to_wav(shots.path_join("%s_all.wav" % place))
	street.get_recording().save_to_wav(shots.path_join("%s_street.wav" % place))
	print("RECORDED %s struck=%.2f" % [place, struck])
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
