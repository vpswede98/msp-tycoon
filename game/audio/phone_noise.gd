class_name PhoneNoise
extends Node
## What is heard in the telephone besides whoever talks: "saw" for the saw at the sawmill, "ring" when nobody picks up and "busy" when
## somebody else is on the line. It goes on until stop().

const BUS := "Telephone"
const SAW_DB := -17.0
const TONE_DB := -14.0
const JOIN := 0.5                 ## the takes of the saw begin and end this softly, see last_log.gd
const RING_EVERY := 4.0
const BUSY_ON := 0.25
const GONE := 0.06

var _bank: SoundBank
var _what: String = ""
var _next: float = 0.0


static func begin(owner_node: Node, bank: SoundBank, what: String) -> PhoneNoise:
	var made := PhoneNoise.new()
	made._bank = bank
	made._what = what
	owner_node.add_child(made)
	return made


func _ready() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	# A telephone carries neither the lowest nor the highest of it.
	AudioServer.add_bus()
	var bus: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, BUS)
	AudioServer.set_bus_send(bus, "Master")
	var low := AudioEffectHighPassFilter.new()
	low.cutoff_hz = 300.0
	AudioServer.add_bus_effect(bus, low)
	var high := AudioEffectLowPassFilter.new()
	high.cutoff_hz = 3200.0
	AudioServer.add_bus_effect(bus, high)


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	match _what:
		"saw":
			_next = _play("saw_work", SAW_DB) - JOIN
		"ring":
			_play("phone_tone", TONE_DB)
			_next = RING_EVERY
		_:
			_play("phone_tone", TONE_DB, BUSY_ON)
			_next = BUSY_ON * 2.0


## Returns how long it is. With `seconds` it is cut off after that.
func _play(sound: String, volume_db: float, seconds: float = 0.0) -> float:
	var player := AudioStreamPlayer.new()
	player.stream = _bank.take(sound)
	player.volume_db = volume_db
	player.bus = BUS
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	if seconds > 0.0:
		var cut: Tween = player.create_tween()
		cut.tween_interval(seconds - GONE)
		cut.tween_property(player, "volume_db", SoundBank.SILENT_DB, GONE)
		cut.tween_callback(player.queue_free)
	return player.stream.get_length()


## The telephone is put down.
func stop() -> void:
	set_process(false)
	for player: Node in get_children():
		create_tween().tween_property(player, "volume_db", SoundBank.SILENT_DB, GONE)
	get_tree().create_timer(GONE + 0.05).timeout.connect(queue_free)
