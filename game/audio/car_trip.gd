class_name CarTrip
extends Node
## One trip with the player's own car, as it is heard from the driver's seat: the door, the starter and away
## at one end, and rolling in, switched off and the hand brake at the other. The black card lies over most of it.
##
##   var trip := CarTrip.begin(sounds, "garage", "mill", day)   # while the place is still seen
##   await trip.arrive()        # when the next place stands there. It comes back when the car is left
##   trip.break_off()           # nobody goes anywhere after all
##
## It hangs in the sound bank, so the places may come and go meanwhile. The files are made by
## tools/audio/make_car_sounds.py and are equally loud.

## How loud the whole car is. The starter against the engine, and what kind of car it is, are two values at the
## top of tools/audio/make_car_sounds.py.
const CAR_DB := -4.0
const DOOR_DB := -5.0
const DOOR_AGAIN_DB := -7.0
const DOOR := 0.48          ## from the door until the key is in
const OVERLAP := 0.55       ## the way there fades out under the arrival. The files fade by themselves
const GONE := 0.35          ## how fast it all goes quiet when nobody goes
const ROAD := "car_road"    ## only when the next place takes longer than the start does
## Where there is gravel under the snow. The other places have asphalt.
const GRAVEL: Array[String] = ["mill", "track"]
## Below about five degrees the starter has to work longer. Days of the year, 0 is the first of January.
const COLD_UNTIL := 95.0
const COLD_FROM := 300.0

var start_sound: String = ""
var arrival_sound: String = ""

var _bank: SoundBank
var _player: AudioStreamPlayer
var _road: AudioStreamPlayer
var _fades_at: float = 0.0  ## when the start begins to fade


static func begin(bank: SoundBank, from: String, to: String, day: int) -> CarTrip:
	var trip := CarTrip.new()
	trip._bank = bank
	trip.start_sound = "car_start_%s%s" % [ground(from, day), "_cold" if is_cold(day) else ""]
	trip.arrival_sound = "car_arrive_" + ground(to, day)
	bank.add_child(trip)
	trip._start()
	return trip


## What the car stands on, as the picture outside shows it: "snow", "wet", "gravel" or "asphalt".
static func ground(place: String, day: int) -> String:
	var road: String = SeasonLight.road_for(day)
	if road == "snow":
		return "snow"
	if GRAVEL.has(place):
		return "gravel"
	return "wet" if road == "wet" else "asphalt"


static func is_cold(day: int) -> bool:
	if SeasonLight.road_for(day) != "dry":
		return true
	var in_year: float = SeasonLight._day_of_year(day)
	return in_year < COLD_UNTIL or in_year > COLD_FROM


func _start() -> void:
	_bank.play("car_door", DOOR_DB)
	_player = _voice(_bank.take(start_sound))
	var fades: float = _player.stream.get_length() - OVERLAP
	_road = _voice(_road_after(fades))
	_fades_at = _now() + DOOR + fades
	var wait: Tween = create_tween()
	wait.tween_interval(DOOR)
	wait.tween_callback(_player.play)
	wait.tween_callback(_road.play)


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _voice(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = CAR_DB
	add_child(player)
	return player


## The road, silent for as long as the start is heard, and then round and round. In one piece, because the game may
## stand still for a second while the next place is put up, and nobody could begin a sound then.
static func _road_after(silent: float) -> AudioStreamWAV:
	var lap: AudioStreamWAV = load(SoundBank.FOLDER + ROAD + ".wav") as AudioStreamWAV
	var wait: int = int(silent * lap.mix_rate)
	var rise: int = int(OVERLAP * lap.mix_rate)
	var first: PackedByteArray = lap.data.slice(0, rise * 2)
	for i: int in rise:
		first.encode_s16(i * 2, int(float(first.decode_s16(i * 2)) * float(i) / float(rise)))
	var data := PackedByteArray()
	data.resize(wait * 2)
	data.append_array(first)
	data.append_array(lap.data.slice(rise * 2))
	data.append_array(lap.data.slice(0, rise * 2))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = lap.mix_rate
	out.data = data
	out.loop_mode = AudioStreamWAV.LOOP_FORWARD
	out.loop_begin = wait + rise
	out.loop_end = data.size() / 2 - 1
	return out


## The start is over and the next place is not ready.
func is_on_the_road() -> bool:
	return _road != null and _road.playing and _now() > _fades_at


## Waits until the start has been heard, comes in, and says when the car is left. The door shuts behind the
## player just before that, so the light comes up on it.
func arrive() -> void:
	while _now() < _fades_at:
		await get_tree().process_frame
	_quiet(_road, OVERLAP)
	_player = _voice(_bank.take(arrival_sound))
	_player.play()
	await get_tree().create_timer(_player.stream.get_length()).timeout
	_bank.play("car_door", DOOR_AGAIN_DB)
	queue_free()


func break_off() -> void:
	_quiet(_road, GONE)
	_quiet(_player, GONE).tween_callback(queue_free)


func _quiet(player: AudioStreamPlayer, seconds: float) -> Tween:
	var fade: Tween = create_tween()
	fade.tween_method(func(level: float) -> void: player.volume_db = linear_to_db(level), db_to_linear(player.volume_db), 0.0001, seconds)
	fade.tween_callback(player.stop)
	return fade
