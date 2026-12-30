extends "res://tests/screen_test.gd"
## What the clinic and the premises sound like by themselves, in the real rooms: every sound has its
## files and its marker, nothing is the same twice in a row, each season and hour has its own, and the
## drill is never heard while somebody speaks.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/place_sounds_smoke.gd
##
## No game and no saved game. Exits with code 1 if a check fails.

const WINTER := 0
const THAW := 50
const SPRING := 80
## How many takes each sound must have, so that a repeat is not noticed. The rest have at least four.
const TAKES: Dictionary[String, int] = {
	"aquarium_bubbles": 10, "tooth_drill": 8, "suction": 6, "vinyl_shift": 8, "shop_bell": 6, "card_key": 8, "pane_steps_snow": 5, "pane_steps_dry": 5, "card_print": 5,
	"hood_tick": 6, "desk_trestle": 5, "desk_thing": 5, "desk_small": 5,
	"voice_eva": 7, "voice_birgitta": 7, "voice_zeb": 7, "voice_gittan": 7, "voice_eva_phone": 7, "voice_jocke_phone": 7, "voice_stellan_phone": 7, "voice_tomas_phone": 7, "pen_ring": 6, "voice_sawyer": 7, "voice_sawyer_phone": 7,
	"disk_alone": 8, "voice_marja": 7, "voice_marja_phone": 7,
}
const FOUR: Array[String] = [
	"compressor", "pane_car_snow", "pane_car_wet", "pane_car_dry", "vinyl_sit", "vinyl_stand", "cupboard_open", "cupboard_shut",
	"clinic_door_open", "clinic_door_shut", "glass_door_open", "glass_door_shut", "desk_leaf", "desk_nudge", "hood_bell", "paper_tear", "car_door", "car_start_asphalt", "car_start_asphalt_cold", "car_start_gravel", "car_start_gravel_cold", "car_arrive_asphalt", "car_arrive_gravel", "car_start_wet_cold", "car_start_snow_cold", "car_arrive_wet", "car_arrive_snow", "thunder_far",
	"disk_stop", "candle_light", "candle_down", "candle_counter", "gate_iron", "clinic_switch",
]

var _checks: int = 0
var _failed: int = 0
var _bank: SoundBank
var _room: Node3D
var _mix: PlaceMix
var _heard: Array[Array] = []  ## [source, file, when, how long]
var _time: float = 0.0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	_bank = SoundBank.new()
	root.add_child(_bank)
	_check_files()
	await _enter("clinic")
	_check_markers()
	await _check_clinic_loops()
	await _check_drill()
	_check_clinic_seasons()
	await _check_disks()
	await _check_doors()
	await _leave()
	await _enter("office")
	_check_markers()
	_check_office()
	_check_hood()
	await _check_office_hands()
	await _leave()
	await _enter("mill")
	_check_markers()
	_check_saw()
	await _leave()
	await _enter("churchyard")
	_check_markers()
	_check_churchyard()
	await _leave()
	await _check_drive()
	_bank.queue_free()
	await create_timer(0.3).timeout  # the mixer lets go of what was sounding
	print("PLACE_SOUNDS %d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func _enter(place: String) -> void:
	print(place)
	_room = (load("res://game/places/%s.tscn" % ("sawmill" if place == "mill" else place)) as PackedScene).instantiate() as Node3D
	root.add_child(_room)
	await process_frame
	_mix = PlaceMix.new()
	_room.add_child(_mix)
	_mix.set_process(false)  # time passes when the test says so
	_mix.setup(place, _room, _bank)
	_mix.happened.connect(func(source: String, stream: AudioStream) -> void: _heard.append([source, stream.resource_path.get_file(), _time, stream.get_length()]))
	_heard.clear()


func _leave() -> void:
	_room.queue_free()
	for i: int in 3:
		await process_frame


func _check_files() -> void:
	print("files")
	var wanted: Dictionary[String, int] = TAKES.duplicate()
	for sound: String in FOUR:
		wanted[sound] = 4
	for sound: String in wanted:
		var count: int = 0
		while ResourceLoader.exists("%s%s_%d.wav" % [SoundBank.FOLDER, sound, count + 1]):
			count += 1
		_check(count >= wanted[sound] and count <= 11, "%s has %d takes, and the sound bank finds them all" % [sound, count])
	var pump: AudioStreamWAV = RoomMix.looped("aquarium_pump")
	_check(pump.get_length() > 30.0, "aquarium_pump is longer than 30 s")
	_check(pump.format == AudioStreamWAV.FORMAT_16_BITS, "aquarium_pump is not compressed, which would hiss")
	_check(pump.loop_end == pump.data.size() / 2 - 1, "aquarium_pump turns at its last sample, without a click")
	for sound: String in PlaceMix.DISKS:
		var loop: AudioStreamWAV = RoomMix.looped(sound)
		_check(loop.get_length() > 30.0 and loop.format == AudioStreamWAV.FORMAT_16_BITS, sound + " is longer than 30 s and not compressed")
		_check(loop.loop_end == loop.data.size() / 2 - 1, sound + " turns at its last sample")
	for who: String in PlaceMix.VOICES:
		for sound: String in PlaceMix.VOICES[who]:
			_check(sound == "" or ResourceLoader.exists("%s%s_1.wav" % [SoundBank.FOLDER, sound]), "%s speaks with %s" % [who, sound])


func _check_markers() -> void:
	var place: String = str(_mix.get("_place"))
	for table: Dictionary in [PlaceMix.LOOPS[place], PlaceMix.EVENTS[place], PlaceMix.HANDS[place]]:
		for sound: String in table:
			var path: String = str(table[sound][0])
			_check(path == "" or _room.has_node(path), "%s comes from %s, which is there" % [sound, path])
	for source: String in PlaceMix.EVENTS[place]:
		_check(PlaceMix.PAUSE[place].has(source), source + " has a pause")


func _pass(seconds: float, step: float = 0.25) -> void:
	for i: int in int(seconds / step):
		_time += step
		_mix.advance(step)
	for player: AudioStreamPlayer3D in _players():
		if player.stream.resource_path != "":
			player.queue_free()


func _players() -> Array:
	return _mix.get_children().filter(func(one: Node) -> bool: return one is AudioStreamPlayer3D and not one.is_queued_for_deletion())


func _files(source: String) -> Array:
	return _heard.filter(func(one: Array) -> bool: return one[0] == source).map(func(one: Array) -> String: return one[1])


func _all(source: String, beginning: String) -> bool:
	return not _files(source).is_empty() and _files(source).all(func(file: String) -> bool: return file.begins_with(beginning))


func _check_uneven(source: String) -> void:
	var last: Dictionary = {}
	var twice: bool = false
	for file: String in _files(source):
		var sound: String = file.rsplit("_", true, 1)[0]
		twice = twice or last.get(sound, "") == file
		last[sound] = file
	_check(not twice, "%s: never the same take twice in a row, of %d" % [source, _files(source).size()])
	var gaps: Dictionary = {}
	var times: Array = _heard.filter(func(one: Array) -> bool: return one[0] == source).map(func(one: Array) -> float: return one[2])
	for i: int in range(1, times.size()):
		gaps[snappedf(float(times[i]) - float(times[i - 1]), 0.25)] = true
	_check(gaps.size() >= mini(4, times.size() - 1), "%s: the pauses differ (%d kinds)" % [source, gaps.size()])


# ---------------------------------------------------------------------------

## One day at the sawmill: the blade turns from the moment it is started until it is switched off.
func _check_saw() -> void:
	for source: String in PlaceMix.SAWS:
		_mix.set_hour(9.0)
		_heard.clear()
		for i: int in 20 * 60 * 60:
			_time += 1.0 / 60.0
			_mix.advance(1.0 / 60.0)
			if i % 600 == 0:
				for player: AudioStreamPlayer3D in _players():
					if player.stream.resource_path != "" and player.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
						player.queue_free()
		var runs: Array = _heard.filter(func(one: Array) -> bool: return one[0] == source)
		var late: float = 0.0
		var stops: int = 0
		for i: int in range(1, runs.size()):
			if str(runs[i][1]).begins_with("saw_start"):
				continue
			late = maxf(late, float(runs[i][2]) - float(runs[i - 1][2]) - float(runs[i - 1][3]) - PlaceMix.SAW_JOIN)
			stops += int(str(runs[i][1]).begins_with("saw_stop"))
		_check(stops >= 3 and late < 0.05, "%s: %d times on and off, and the next take is never late (%.3f s)" % [source, stops, late])
		_check(_players().filter(func(one: AudioStreamPlayer3D) -> bool: return one.stream.resource_path.contains("/saw_") and one.pitch_scale != 1.0).is_empty(), source + ": the blade keeps its pitch from log to log")
		# Four o'clock comes while it runs.
		while (_mix.get("_row") as Dictionary).get(source, []).size() < 3:
			_mix.advance(0.05)
		_mix.set_hour(16.1)
		_heard.clear()
		_pass(120.0, 0.05)
		_check(_files(source).size() == 1 and _all(source, "saw_stop"), "%s: at four it is switched off and runs out: %s" % [source, _files(source)])


func _check_clinic_loops() -> void:
	_check(_mix.is_looping("aquarium_pump") and _mix.is_looping("outside_low"), "the pump and the outside go on")
	_check(not _mix.is_looping("tube_hum"), "the tube in the cupboard is dark and silent")
	_room.call("set_door", "cupboard", true, true)
	_check(_mix.is_looping("tube_hum"), "it hums when the door is open and it is lit")
	_room.call("set_door", "cupboard", false, true)
	_check(not _mix.is_looping("tube_hum"), "and stops with the door")
	var before: int = _mix.loop_count()
	_mix.setup("clinic", _room, _bank)
	_check(_mix.loop_count() == before, "setting up again adds nothing")
	_mix.set_here(false)
	await process_frame
	_heard.clear()
	_pass(600.0)
	_check(_mix.loop_count() == 0 and _heard.is_empty() and _players().is_empty(), "nothing is heard of a place one is not in")
	_mix.set_here(true)
	_check(_mix.loop_count() == before, "and it is all back when one returns")


func _check_drill() -> void:
	_mix.set_day(WINTER)
	_heard.clear()
	_pass(1800.0)
	_check(_files("drill").is_empty() and _files("compressor").is_empty(), "nobody drills without a patient, and the cellar is quiet")
	_mix.set_treating(true)
	_heard.clear()
	_pass(3600.0)
	_check_uneven("drill")
	_check_uneven("compressor")
	var drills: Array = _heard.filter(func(one: Array) -> bool: return str(one[1]).begins_with("tooth_drill"))
	var sounding: float = drills.reduce(func(sum: float, one: Array) -> float: return sum + float(one[3]), 0.0)
	_check(drills.size() > 20 and sounding / 3600.0 < 0.08, "the drill is short and rare: %d times, %.1f %% of the hour" % [drills.size(), sounding / 36.0])
	_check(_files("drill").any(func(file: String) -> bool: return file.begins_with("suction")), "the hose is heard between")
	_check(_files("compressor").size() >= 4, "the compressor has to fill up now and then")
	# Whatever it is in the middle of, it stops for a line, and nothing of it is heard until the line has ended.
	var caught: int = 0
	var broken: int = 0
	for i: int in 40:
		_mix.let_happen("drill")
		_mix.advance(0.05)
		caught += int(_mix.is_drilling())
		_heard.clear()
		_mix.hush(8.0)
		broken += int(_mix.is_drilling())
		for step: int in 79:
			_mix.advance(0.1)
			broken += int(_mix.is_drilling())
		broken += _files("drill").size()
	_check(caught == 40 and broken == 0, "it stops at once when somebody speaks and is silent for as long (%d of 40)" % caught)
	await create_timer(0.25).timeout
	_check(_drill_players() == 0, "what was sounding is gone after a quarter of a second")
	_mix.let_happen("drill")
	_mix.advance(0.05)
	_mix.say("birgitta", Vector3(-1.2, 1.2, 0.8))
	_check(not _mix.is_drilling(), "a syllable alone stops it too, if nobody has said that a line begins")
	_heard.clear()
	_mix.hush(60.0)
	_pass(59.0)
	_check(_heard.all(func(one: Array) -> bool: return one[0] == "bubbles"), "nothing new begins while somebody speaks, except the water")
	_check(_files("bubbles").size() > 10, "the water goes on")
	_mix.let_happen("drill")
	_mix.advance(0.05)
	_room.call("set_door", "treatment", true)
	_check(not _mix.is_drilling(), "it stops when the door opens")
	_heard.clear()
	_pass(900.0)
	_check(_files("drill").is_empty(), "and is not heard with the door open")
	_room.call("set_door", "treatment", false, true)
	_mix.set_treating(false)


func _drill_players() -> int:
	return _players().filter(func(one: AudioStreamPlayer3D) -> bool: return one.stream.resource_path.get_file().begins_with("tooth_drill") or one.stream.resource_path.get_file().begins_with("suction")).size()


func _check_clinic_seasons() -> void:
	_mix.set_day(WINTER)
	_heard.clear()
	_pass(3600.0)
	for source: String in ["bubbles", "radiator", "car"]:
		_check_uneven(source)
	_check(_all("car", "car_snow") and _files("bird").is_empty() and _files("drip").is_empty(), "in winter: snow on the street, no bird, no drip")
	_mix.set_day(THAW)
	_heard.clear()
	_pass(3600.0)
	_check(_all("car", "car_wet") and _files("drip").size() > 20, "in the thaw: a wet street and the eaves")
	_check_uneven("drip")
	_mix.set_day(SPRING)
	_heard.clear()
	_pass(3600.0)
	_check(_all("car", "car_dry") and _files("bird").size() > 10 and _files("drip").is_empty(), "in spring: a dry street and the blackbird")
	_check_uneven("bird")


## The drying hood is heard for as long as it runs: the hum goes on, and its clock ticks and rings.
func _check_hood() -> void:
	_check(RoomMix.looped("hood_run").format == AudioStreamWAV.FORMAT_16_BITS, "hood_run is not compressed")
	_check(not _mix.is_looping("hood_run"), "the hood is silent when its plug hangs loose")
	_heard.clear()
	_pass(600.0)
	_check(_files("hood_tick").is_empty() and _files("hood_bell").is_empty(), "and its clock too")
	_mix.set_hood(true)
	_heard.clear()
	_pass(600.0)
	_check(_mix.is_looping("hood_run"), "plugged in it hums")
	_check(_files("hood_tick").size() > 400 and _files("hood_bell").size() in range(6, 17), "it ticks, and rings about once a minute (%d)" % _files("hood_bell").size())
	_check_uneven("hood_bell")
	_mix.set_here(false)
	_check(_mix.loop_count() == 0, "not in another place")
	_mix.set_here(true)
	_check(_mix.is_looping("hood_run"), "and it is still on when one is back")
	_mix.set_hood(false)
	_check(not _mix.is_looping("hood_run"), "pulled out it stops")


## How many the sound bank is playing now, of a sound.
func _bank_plays(sound: String) -> int:
	return _bank.get_children().filter(func(one: Node) -> bool: return not one is CarTrip and not one.is_queued_for_deletion() and (one.get("stream") as AudioStream).resource_path.get_file().begins_with(sound + "_")).size()


func _quiet_bank() -> void:
	for player: Node in _bank.get_children():
		player.queue_free()


## The night: the heads are heard until the right plug is out, then nothing new, then the same disk by itself.
func _check_disks() -> void:
	_check(PlaceMix.DISKS.count("disk_net") == 1 and not _mix.is_looping("disk_net") and not _mix.is_looping("night_fan"), "on an ordinary evening no disk is heard")
	_mix.set_hour(21.9)
	_mix.set_disks({"k_rec": "net", "k_treat": "net"})
	_check(_mix.is_looping("disk_net") and _mix.is_looping("disk_net_far") and _mix.is_looping("night_fan"), "both work over the network")
	_heard.clear()
	_pass(1800.0)
	_check(_heard.all(func(one: Array) -> bool: return one[0] == "bubbles"), "nothing but the water is heard beside them")
	var cut: AudioStreamPlayer3D = (_mix.get("_loops") as Dictionary)["disk_net"]
	_mix.set_disks({"k_rec": "own", "k_treat": "own"})
	_check(not _mix.is_looping("disk_net") and not _mix.is_looping("disk_net_far") and _mix.is_looping("night_fan"), "the plug stops the heads and not the fan")
	_heard.clear()
	for i: int in 15:
		_mix.advance(0.1)
	_check(_heard.all(func(one: Array) -> bool: return one[0] == "bubbles"), "nothing new for a second and a half")
	await create_timer(0.2).timeout
	_check(not is_instance_valid(cut), "and what was cut is gone")
	_heard.clear()
	_pass(120.0)
	_check(_files("disk_alone").size() > 20, "then it works by itself (%d)" % _files("disk_alone").size())
	_check_uneven("disk_alone")
	_quiet_bank()
	_mix.set_disks({"k_rec": "", "k_treat": "own"})
	_check(_bank_plays("disk_stop") == 1 and not _mix.is_looping("night_fan"), "without power it runs out, once, and the fan with it")
	_heard.clear()
	_pass(60.0)
	_check(_files("disk_alone").is_empty(), "and is not heard again")
	_quiet_bank()
	_mix.set_disks({})
	_check(_bank_plays("disk_stop") == 0, "the end of the night makes no sound")
	_mix.set_snow(true)
	_check(_mix.road() == "snow", "the first snow lies on the street")
	_mix.set_snow(false)
	_mix.set_hour(18.0)


func _check_churchyard() -> void:
	_mix.set_day(SPRING)
	_mix.set_hour(7.0)
	_heard.clear()
	_pass(3600.0)
	_check(_all("car", "car_snow") and _heard.all(func(one: Array) -> bool: return one[0] == "car"), "a car on snow now and then, and nothing else")
	_quiet_bank()
	_room.emit_signal("gate_moved", true)
	_check(_bank_plays("gate_iron") == 1, "the gate is heard")
	_room.emit_signal("candle_put", "low")
	_check(_bank_plays("candle_down") == 1, "and a candle in the snow")


func _check_doors() -> void:
	_quiet_bank()  # what the drill's checks left sounding
	for which: String in ["cupboard", "treatment"]:
		var sound: String = "cupboard" if which == "cupboard" else "clinic_door"
		_room.call("set_door", which, true)
		_check(_bank_plays(sound + "_open") == 1, "the door is heard once when it opens: " + which)
		_room.call("set_door", which, true)
		_check(_bank_plays(sound + "_open") == 1, "and not again when it is open already")
		_room.call("set_door", which, false)
		_check(_bank_plays(sound + "_shut") == 1, "and when it shuts")
	for sound: String in ["card_key", "card_print", "clinic_switch"]:
		_mix.play(sound)
		_check(_bank_plays(sound) == 1, sound + " is heard")
	_mix.set_sitting("SeatZeb", true)
	_check(_bank_plays("vinyl_sit") == 0, "Zeb sits on cloth")
	for who: String in ["eva", "birgitta", "zeb", "gittan", "marja"]:
		_mix.say(who, Vector3.ONE)
		_check(_bank_plays("voice_" + who) == 1, who + " says something with a voice of their own")
	_mix.say("eva", Vector3.ZERO, true)
	_check(_bank_plays("voice_eva_phone") == 1, "Eva on the phone sounds like a phone")
	await create_timer(0.1).timeout


func _check_office() -> void:
	_mix.set_day(WINTER)
	_mix.set_hour(17.5)
	_heard.clear()
	_pass(7200.0)
	for source: String in ["bell", "car", "walker", "radiator"]:
		_check_uneven(source)
	_check(_all("car", "pane_car_snow") and _all("walker", "pane_steps_snow"), "in winter they drive and walk on snow")
	_check(_files("bell").size() >= 6, "Gittan has customers")
	_check(_files("bird").is_empty() and _files("drip").is_empty() and _files("shift").is_empty(), "no bird, no drip, and nobody shifts on an empty chair")
	var cars: int = _files("car").size()
	_mix.set_hour(22.0)
	_heard.clear()
	_pass(7200.0)
	_check(_files("bell").is_empty(), "her door is locked in the evening")
	_check(_files("car").size() < cars / 2, "fewer cars late: %d, %d before" % [_files("car").size(), cars])
	_mix.set_day(SPRING)
	_heard.clear()
	_pass(3600.0)
	_check(_files("bird").is_empty(), "no bird at ten in the evening")
	_mix.set_hour(18.0)
	_heard.clear()
	_pass(3600.0)
	_check(_all("car", "pane_car_dry") and _all("walker", "pane_steps_dry") and not _files("bird").is_empty(), "in spring a dry square and the blackbird")
	_mix.set_day(THAW)
	_heard.clear()
	_pass(3600.0)
	_check(_all("car", "pane_car_wet") and not _files("drip").is_empty(), "in the thaw a wet square and the eaves")


func _check_office_hands() -> void:
	_mix.set_sitting("SeatMicke", true)
	_check(_bank_plays("vinyl_sit") == 1, "Micke sits down under the hood")
	_heard.clear()
	_pass(1800.0)
	_check_uneven("shift")
	_check(_files("shift").size() > 10, "and does not sit still")
	_mix.set_sitting("SeatMicke", false)
	_check(_bank_plays("vinyl_stand") == 1, "he gets up")
	_heard.clear()
	_pass(600.0)
	_check(_files("shift").is_empty(), "and the chair says nothing more")
	_room.call("set_paper", false)
	_check(_bank_plays("paper_tear") == 1, "the paper is torn down")
	_room.call("set_paper", true)
	_check(_bank_plays("paper_tear") == 1, "and putting it up does not tear it")
	for sound: String in ["glass_door_open", "glass_door_shut"]:
		_mix.play(sound)
		_check(_bank_plays(sound) == 1, sound + " is heard")
	await process_frame


func _check_drive() -> void:
	var trip: CarTrip = CarTrip.begin(_bank, "clinic", "mill", 20)
	_check(_bank_plays("car_door") == 1, "the door first")
	await create_timer(1.2).timeout
	var on_the_way: Array = trip.get_children().filter(func(one: Node) -> bool: return bool(one.get("playing")) and (one.get("stream") as AudioStream).resource_path != "")
	_check(on_the_way.size() == 1 and str((on_the_way[0].get("stream") as AudioStream).resource_path).contains("car_start_snow_cold_"), "then the starter, and it is winter")
