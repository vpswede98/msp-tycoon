class_name SoundBank
extends Node
## Plays the recorded takes in assets/sounds/. A sound called "plug_in" has files
## plug_in_1.wav, plug_in_2.wav and so on. The same take never plays twice in a row.
## What the garage sounds like by itself is in room_ambience.gd.

const FOLDER := "res://assets/sounds/"

var _takes: Dictionary[String, Array] = {}
var _last: Dictionary[String, int] = {}
var _rng := RandomNumberGenerator.new()
var _loops: Dictionary[String, AudioStreamPlayer] = {}
var _fades: Dictionary[AudioStreamPlayer, Tween] = {}

const SILENT_DB := -60.0


func _ready() -> void:
	_rng.randomize()


func _load(sound: String) -> Array:
	if not _takes.has(sound):
		var found: Array = []
		for i: int in range(1, 12):
			var path: String = "%s%s_%d.wav" % [FOLDER, sound, i]
			if not ResourceLoader.exists(path):
				break
			found.append(load(path))
		if found.is_empty() and ResourceLoader.exists(FOLDER + sound + ".wav"):
			found.append(load(FOLDER + sound + ".wav"))  # there is only one of it, so it has no number
		if found.is_empty():
			push_error("SoundBank: no takes for " + sound)
		_takes[sound] = found
	return _takes[sound]


func _pick(sound: String) -> AudioStream:
	var takes: Array = _load(sound)
	if takes.is_empty():
		return null
	var index: int = _rng.randi_range(0, takes.size() - 1)
	if takes.size() > 1 and index == _last.get(sound, -1):
		index = (index + 1) % takes.size()
	_last[sound] = index
	return takes[index] as AudioStream


## Read all the takes of these now, while nothing is seen, and not when the first of them is to be heard.
func have_ready(sounds: PackedStringArray) -> void:
	for sound: String in sounds:
		_load(sound)


## The next take of a sound, for somebody who plays it himself.
func take(sound: String) -> AudioStream:
	return _pick(sound)


## Play at a place in the room.
func play_at(sound: String, where: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = _pick(sound)
	if stream == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db + _rng.randf_range(-1.5, 0.0)
	player.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	player.unit_size = 2.5
	player.max_distance = 14.0
	add_child(player)
	player.global_position = where
	player.finished.connect(player.queue_free)
	player.play()


## Play in the player's own hands or head: no position.
func play(sound: String, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _pick(sound)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db + _rng.randf_range(-1.5, 0.0)
	player.pitch_scale = _rng.randf_range(0.96, 1.04)
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


## A sound that goes round until stop_loop(): phone_ring. It is in
## the head, not at a place. Starting it twice changes nothing but how loud it is.
func start_loop(sound: String, volume_db: float = 0.0, seconds: float = 0.0) -> void:
	var player: AudioStreamPlayer = _loops.get(sound)
	if player == null:
		var path: String = FOLDER + sound + ".wav"
		if not ResourceLoader.exists(path):
			push_error("SoundBank: %s.wav is missing" % sound)
			return
		var stream: AudioStreamWAV = (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * float(stream.mix_rate)) - 1  # the last sample played, not the one after it
		player = AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = SILENT_DB
		add_child(player)
		_loops[sound] = player
		player.play()
	_fade(player, volume_db, seconds, false)


func stop_loop(sound: String, seconds: float = 0.0) -> void:
	var player: AudioStreamPlayer = _loops.get(sound)
	if player == null:
		return
	_loops.erase(sound)
	_fade(player, SILENT_DB, seconds, true)


func _fade(player: AudioStreamPlayer, to_db: float, seconds: float, then_free: bool) -> void:
	var before: Tween = _fades.get(player)
	if before != null:
		before.kill()
	_fades.erase(player)
	if seconds <= 0.0 or not is_inside_tree():
		player.volume_db = to_db
		if then_free:
			player.queue_free()
		return
	var fade: Tween = create_tween()
	_fades[player] = fade
	fade.tween_method(func(level: float) -> void: player.volume_db = linear_to_db(level),
			db_to_linear(player.volume_db), db_to_linear(to_db), seconds)
	fade.tween_callback(func() -> void: _fades.erase(player))
	if then_free:
		fade.tween_callback(player.queue_free)
