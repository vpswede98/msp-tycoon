class_name LastLog
extends Node
## The big saw across the yard, once, in an evening when it should have stopped at four: the list gets through, so
## somebody starts it for what has to be on the lorry in the morning. The motor takes hold and the lamps sink in the hut, which hangs on
## the same fuse box. Whoever stays indoors hears a log go through. When the player is out in the yard it is
## switched off, and runs out on the way to the car. Nobody can come near it while it turns, and it is never heard under a voice.
##
##   var saw := LastLog.begin(room, bank); saw.follow(open, out_in_the_yard, metres_to_the_hall); saw.hush()

signal switched_off

const NEAREST := 27.0           ## metres to the house with the saw. Nearer than this it is switched off: it takes nine seconds to stand still
const SOUNDS: PackedStringArray = ["saw_start", "saw_work", "saw_free", "saw_stop"]
const LOGS := 1                 ## for somebody who stays indoors
const BLADE := Vector3(18.35, 1.4, -50.25)
const REACH := 45.0             ## metres: as strong as in the file at the hut's end of the yard
const INDOORS := -15.0
const OUTDOORS := -1.0
const JOIN := 0.5               ## see JOIN and TAIL in tools/audio/make_sawmill_sounds.py
const TAKES_HOLD := 0.10        ## the contactor, in every take of the start
## Seconds into each take when the motor is let loose, and when the wood is in the blade. tests/last_log_smoke.gd holds them against the files.
const CHANGES: Dictionary[String, float] = {"saw_start_1": 3.40, "saw_start_2": 3.45, "saw_start_3": 3.70}
const BITES: Dictionary[String, Vector2] = {
	"saw_work_1": Vector2(1.48, 7.55), "saw_work_2": Vector2(0.82, 9.28), "saw_work_3": Vector2(1.13, 8.18), "saw_work_4": Vector2(0.70, 6.08),
	"saw_work_5": Vector2(1.12, 6.01), "saw_work_6": Vector2(1.52, 7.93), "saw_work_7": Vector2(0.91, 8.34), "saw_work_8": Vector2(1.26, 5.99),
}

var sound: String = ""          ## which it is now: "saw_start", "saw_work", "saw_free", "saw_stop", or "" when it stands still

var _room: Node3D
var _bank: SoundBank
var _player: AudioStreamPlayer3D
var _take: String = ""
var _at: float = 0.0            ## seconds into the take
var _long: float = 0.0
var _logs: int = 0
var _open: float = 0.0
var _outside: bool = false
var _too_near: bool = false


static func begin(room: Node3D, bank: SoundBank) -> LastLog:
	var made := LastLog.new()
	made.name = "LastLog"
	made._room = room
	made._bank = bank
	room.add_child(made)
	made._go_on("saw_start")
	return made


func follow(open: float, outside: bool, metres: float) -> void:
	_open = open
	_outside = outside
	_too_near = metres < NEAREST


## Somebody talks. It is not heard any more, and the lamps come back.
func hush() -> void:
	if is_queued_for_deletion():
		return
	sound = ""
	_let_go(_player, 0.35)
	_room.call("set_saw", 0.0)
	queue_free()


## The strain on the motor: most when it takes hold, some with wood in the blade.
static func load_at(take: String, at: float) -> float:
	if CHANGES.has(take):
		var change: float = CHANGES[take]
		if at < TAKES_HOLD:
			return 0.0
		if at < change:
			return lerpf(1.0, 0.25, (at - TAKES_HOLD) / (change - TAKES_HOLD))
		return clampf(lerpf(0.75, 0.10, (at - change) / 1.3), 0.10, 0.75)
	if BITES.has(take):
		return 0.55 if at > BITES[take].x and at < BITES[take].y else 0.10
	return 0.0 if take.begins_with("saw_stop") else 0.10


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if sound == "":
		return
	_at += delta
	_room.call("set_saw", load_at(_take, _at))
	if _player != null:
		_player.volume_db = lerpf(INDOORS, OUTDOORS, _open)
	if sound == "saw_stop":
		if _at >= _long:
			sound = ""
			queue_free()
	elif _too_near:
		_let_go(_player, JOIN)
		_go_on("saw_stop")
	elif _at >= _long + PlaceMix.SAW_JOIN:
		if _outside or _logs >= LOGS:
			_go_on("saw_stop")
		elif sound == "saw_work":
			_go_on("saw_free")
		else:
			_logs += 1
			_go_on("saw_work")


func _go_on(next: String) -> void:
	sound = next
	_at = 0.0
	var stream: AudioStream = _bank.take(next)
	_take = stream.resource_path.get_file().get_basename()
	_long = stream.get_length()
	_player = AudioStreamPlayer3D.new()
	_player.stream = stream
	_player.volume_db = lerpf(INDOORS, OUTDOORS, _open)
	_player.unit_size = REACH
	_player.max_db = 0.0
	_player.attenuation_filter_cutoff_hz = 20500.0     # the wall is in the files already
	add_child(_player)
	_player.global_position = _room.to_global(BLADE)
	_player.finished.connect(_player.queue_free)
	_player.play()
	if next == "saw_stop":
		switched_off.emit()


## `player` goes on in the room while it fades, so that this one can be gone.
func _let_go(player: AudioStreamPlayer3D, seconds: float) -> void:
	if not is_instance_valid(player):
		return
	player.reparent(_room)
	var fade: Tween = player.create_tween()
	fade.tween_property(player, "volume_db", -60.0, seconds)
	fade.tween_callback(player.queue_free)
