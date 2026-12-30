extends "res://tests/screen_test.gd"
## What the garage sounds like by itself, in the real garage: the loops follow the power, no sound
## is the same twice in a row, each season has its own, and loading starts nothing twice.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/ambience_smoke.gd
##
## It uses a saved game of its own. Exits with code 1 if a check fails.

const FOLDER := "user://ambience_smoke"
const WINTER := 0
const THAW := 50
const SPRING := 80

var _checks: int = 0
var _failed: int = 0
var _game: GarageGame
var _heard: Array[Array] = []  ## [source, file, when]
var _time: float = 0.0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	GameSettings.path = FOLDER + "/settings.cfg"
	GarageGame.save_path = FOLDER + "/save.json"
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	for sound: String in RoomMix.LOOPS["room"]:
		var loop: AudioStreamWAV = RoomMix.looped(sound)
		_check(loop.get_length() > 30.0, "%s is longer than 30 s" % sound)
		_check(loop.format == AudioStreamWAV.FORMAT_16_BITS, "%s is not compressed, which would hiss" % sound)
		_check(loop.loop_end == loop.data.size() / 2 - 1, "%s turns at its last sample, without a click" % sound)
	for mix: String in RoomMix.LOOPS:
		RoomMix.use = mix
		await _load_garage("")
		_check_loops(mix)
		await _drop_garage()
	RoomMix.use = "lively"  # every source is there
	await _load_garage("")
	await _check_power()
	await _check_events()
	await _drop_garage()
	RoomMix.use = RoomMix.USE
	await _load_garage("res://tests/saves/v3_month.json")
	_check_nothing_twice()
	await _drop_garage()
	SaveFile.erase(GarageGame.save_path)
	print("AMBIENCE %d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func _load_garage(from: String) -> void:
	SaveFile.erase(GarageGame.save_path)
	if from != "":
		DirAccess.copy_absolute(from, GarageGame.save_path)
	_game = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(_game)
	for i: int in 4:
		await process_frame


func _drop_garage() -> void:
	_game.queue_free()
	for i: int in 3:
		await process_frame


func _ambience() -> RoomAmbience:
	return _game.get_node("RoomAmbience") as RoomAmbience


## How many players in the garage are playing this file now.
func _playing(sound: String) -> int:
	var count: int = 0
	for player: Node in _game.find_children("*", "AudioStreamPlayer3D", true, false) + _game.find_children("*", "AudioStreamPlayer", true, false):
		if not bool(player.get("playing")) or player.is_queued_for_deletion():
			continue
		var stream: AudioStreamWAV = player.get("stream") as AudioStreamWAV
		if stream != null and stream.loop_mode != AudioStreamWAV.LOOP_DISABLED and _name_of[stream.get_length()] == sound:
			count += 1
	return count


## A loop is a copy without a path. The lengths tell them apart.
var _name_of: Dictionary[float, String] = _lengths()


static func _lengths() -> Dictionary[float, String]:
	var found: Dictionary[float, String] = {}
	for sound: String in RoomMix.LOOPS["room"]:
		found[RoomMix.looped(sound).get_length()] = sound
	return found


func _check_loops(mix: String) -> void:
	for sound: String in RoomMix.LOOPS[mix]:
		if sound == "server_hum":
			continue
		var wanted: int = 1 if RoomMix.loop_db(sound) > RoomMix.OFF else 0
		_check(_playing(sound) == wanted, "%s: %s plays %d times" % [mix, sound, wanted])


func _check_power() -> void:
	var season: SeasonLight = _game.get_node("SeasonLight") as SeasonLight
	var server: Node = _game.get_node("Firm/Server")
	server.call("show_state", true, true, true)
	_check(_playing("server_hum") == 1 and _playing("tube_hum") == 1 and _playing("pc_hum") == 1, "with power the lamp, the PC and the server hum")
	season.set_power(false, PackedStringArray(), true)
	await process_frame
	_check(_playing("server_hum") + _playing("tube_hum") + _playing("pc_hum") == 0, "in a power cut nothing electric is heard")
	_check(_playing("outside_low") == 1, "the outside is still there")
	_listen()
	_pass(900.0)
	_check(_files("radiator").is_empty() and _files("disk").is_empty(), "a radiator without power does not tick, and no disk moves")
	_check(not _files("car").is_empty(), "cars go by in a power cut too")
	season.set_power(true, PackedStringArray(), true)
	season.set_power(true, PackedStringArray(), true)
	await process_frame
	_check(_playing("server_hum") == 1 and _playing("tube_hum") == 1 and _playing("pc_hum") == 1, "they start with the power, once each")
	season.set_tube(false)
	_check(_playing("tube_hum") == 0, "the lamp does not hum when it is off")
	season.set_tube(true, false)
	_check(_playing("tube_hum") == 1, "and hums when it is on")
	server.call("show_state", true, false, true)
	_check(_playing("server_hum") == 0, "the server is silent when it is switched off")
	server.call("show_state", true, true, true)
	_heard.clear()
	for i: int in 40:
		_pass(10.0)
		server.emit_signal("disks_worked")
	_check(_files("disk").size() > 5, "the disks are heard now and then")
	_check_uneven("disk")


func _listen() -> void:
	_heard.clear()
	if not _ambience().happened.is_connected(_on_happened):
		_ambience().happened.connect(_on_happened)


func _on_happened(source: String, stream: AudioStream) -> void:
	_heard.append([source, stream.resource_path.get_file(), _time])


func _pass(seconds: float) -> void:
	for i: int in int(seconds / 0.25):
		_time += 0.25
		_ambience().advance(0.25)
	for player: Node in _ambience().get_children():
		if (player as AudioStreamPlayer3D).stream.resource_path != "":
			player.queue_free()


func _files(source: String) -> Array:
	return _heard.filter(func(one: Array) -> bool: return one[0] == source).map(func(one: Array) -> String: return one[1])


func _check_uneven(source: String) -> void:
	# The rows of ticks hold two sounds, so each is looked at by itself.
	var last: Dictionary = {}
	var twice: bool = false
	for file: String in _files(source):
		var sound: String = file.rsplit("_", true, 1)[0]
		twice = twice or last.get(sound, "") == file
		last[sound] = file
	_check(not twice, "%s: never the same take twice in a row, of %d" % [source, _files(source).size()])
	if source == "disk":
		return
	var gaps: Dictionary = {}
	var times: Array = _heard.filter(func(one: Array) -> bool: return one[0] == source).map(func(one: Array) -> float: return one[2])
	for i: int in range(1, times.size()):
		gaps[snappedf(float(times[i]) - float(times[i - 1]), 0.25)] = true
	_check(gaps.size() >= mini(4, times.size() - 1), "%s: the pauses differ (%d kinds)" % [source, gaps.size()])


func _check_events() -> void:
	var ambience: RoomAmbience = _ambience()
	_listen()
	ambience.set_day(WINTER)
	_pass(3600.0)
	for source: String in ["radiator", "car", "wind"]:
		_check(_files(source).size() >= 5, "%s is heard in winter" % source)
		_check_uneven(source)
	_check(_files("drip").is_empty() and _files("bird").is_empty(), "nothing drips and no bird sings in winter")
	_check(_files("car").all(func(file: String) -> bool: return file.begins_with("car_snow")), "the cars drive on snow")
	_heard.clear()
	ambience.set_day(THAW)
	_pass(3600.0)
	_check_uneven("drip")
	_check(_files("drip").size() > 20, "the eaves drip in the thaw")
	_check(_files("car").all(func(file: String) -> bool: return file.begins_with("car_wet")), "the cars drive on a wet street")
	_heard.clear()
	ambience.set_day(SPRING)
	_pass(3600.0)
	_check_uneven("bird")
	_check(_files("bird").size() > 10 and _files("drip").is_empty(), "the blackbird sings in spring, and nothing drips")
	_check(_files("car").all(func(file: String) -> bool: return file.begins_with("car_dry")), "the cars drive on a dry street")
	var by_evening: int = _files("car").size()
	_heard.clear()
	ambience.set_night(true)
	_pass(3600.0)
	_check(_files("bird").is_empty() and _files("car").size() < by_evening, "at night no bird sings and few cars go by")
	ambience.set_night(false)
	_heard.clear()
	ambience.hush(60.0)
	_pass(59.0)
	_check(_heard.is_empty(), "nothing new begins while somebody speaks")
	await process_frame


func _check_nothing_twice() -> void:
	var ambience: RoomAmbience = _ambience()
	var before: int = ambience.loop_count()
	ambience.setup(_game, _game.get_node("SeasonLight"), _game.get_node("Sounds") as SoundBank)
	_game.call("_show_what_is_there", true)
	_check(ambience.loop_count() == before, "setting up again adds nothing")
	for sound: String in RoomMix.LOOPS["room"]:
		_check(_playing(sound) == (1 if RoomMix.loop_db(sound) > RoomMix.OFF else 0), "after loading: %s once, or not at all when it is off" % sound)
	_check(_game.find_children("*", "RoomAmbience", true, false).size() == 1, "one ambience")
