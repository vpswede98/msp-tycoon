class_name SixtenView
extends ClinicPeople
## Sixten Lagerlund of Barometerboden, in his packing room. He packs without hurry, looks at the printer when it has said something, and keeps
## his hands still while the clocks strike. A watch on each wrist: he reads both, always the left one first.
##
##   var sixten := SixtenView.new()
##   sixten.sits = true                 # before it goes into the tree: on the stool, at Places/SeatSixten
##   room.get_node("Places/StandSixten").add_child(sixten)
##   sixten.watch(room)                 # he hears its clocks and its printer
##   sixten.set_doing("pack")           # "pack", "wait" or "read"
##
## "pack" is for the table: he stands 27 cm from its edge and it is 0.94 high. "read" is somebody who reads out loud from a screen or a
## sheet, one line at a time, with the full stops. Used like ClinicPeople in everything else. Standing, he walks: see gait().

signal hand_worked(sound: String)      ## something his hands did, for the sound: "paper", "string_pull", "string_snap", "wood_wool", "parcel_stamp", "stamp_pad"
signal watches_read

## What he does with a parcel, in order: [sound, seconds, from where to where each hand goes on the table, how often].
## The hands are [out from the middle, over the table, forward], for the left and the right one.
const PACKING: Array[Array] = [
	["wood_wool", 0.62, Vector3(0.10, 0.10, 0.31), Vector3(0.06, 0.13, 0.34), 5],
	["paper", 0.95, Vector3(0.17, 0.05, 0.28), Vector3(0.08, 0.10, 0.34), 4],
	["string_pull", 0.85, Vector3(0.05, 0.12, 0.33), Vector3(0.20, 0.17, 0.27), 3],
	["string_snap", 0.60, Vector3(0.04, 0.10, 0.33), Vector3(0.13, 0.14, 0.29), 1],
	["stamp_pad", 0.70, Vector3(0.16, 0.06, 0.24), Vector3(0.21, 0.09, 0.27), 1],
	["parcel_stamp", 0.60, Vector3(0.09, 0.13, 0.31), Vector3(0.05, 0.09, 0.33), 1],
]
const TABLE_TOP := 0.94
const OVER_IT := 0.115                 ## the wrist over the table with the hand flat on something low

var sits: bool = false

var _doing: String = "wait"
var _step_of: int = 0                  # where he is in a parcel
var _times: int = 0
var _flip: float = 1.0
var _still: bool = false               # the clocks strike
var _watch_side: String = ""
var _watch_left: float = 0.0
var _place: BarometerbodenRoom
var _stands: float = 0.0
var _turn: Tween


func _init() -> void:
	who = Who.SIXTEN


func _enter_tree() -> void:
	if sits:
		who = Who.SIXTEN_SITS


func _begin() -> void:
	_look_away = Vector2(0.0, 0.10)
	_stands = rotation.y
	SippPeople.light_up(self, _eyes.y)


## He hears what happens in this room.
func watch(room: BarometerbodenRoom) -> void:
	_place = room
	beside = room.get_node_or_null("Table/Printer") as Node3D
	room.striking_changed.connect(_on_striking)
	room.sheet_came.connect(func(_number: int) -> void: look_at_printer())


## "pack", "wait" or "read".
func set_doing(what: String) -> void:
	if what == _doing:
		return
	_doing = what
	_step_of = 0
	_times = 0
	_busy = 0.0
	_watch_side = ""
	_next_act = 0.3
	_lean.goal = 0.0
	if is_node_ready():
		_hands_back()


func doing() -> String:
	return _doing


## Something came out of it. He looks up, and goes on with what he had in his hands.
func look_at_printer() -> void:
	if _still or beside == null:
		return
	_look(beside, Vector2(0.4, 0.2))
	_pitch.push(-0.6)
	_next_act = _rng.randf_range(1.3, 2.2)


## Both watches, the left one first. About four seconds.
func read_watches() -> void:
	if _still or _talking:
		return
	_watch_side = "L"
	_watch_left = 1.9
	_next_act = 4.6
	_raise(_watch_side)


func _on_striking(any: bool) -> void:
	_still = any
	if any:
		# What he has in his hands is put down, and he waits. He does not look at them: he knows what they are.
		_watch_side = ""
		_busy = 0.0
		if sits or _doing != "pack":
			_hands_back()
		else:
			for side: String in SIDES:
				var arm: Arm = _arms[side]
				_put(arm, Vector3(0.13, OVER_IT - 0.02, 0.25))
		_lean.goal = 0.0
		_look(null, Vector2(_rng.randf_range(-0.25, 0.25), -0.05))
	else:
		_next_act = 0.7
		_pitch.push(0.5)


func look_at_player(on: bool) -> void:
	super(on)
	if player == null or not is_inside_tree() or sits or (_gait != null and _gait.is_walking()):
		return
	var turn: float = wrapf(_stands - rotation.y, -PI, PI)
	if on:
		if _turn == null or not _turn.is_running():
			_stands = rotation.y
		var to: Vector3 = to_local(player.global_position)
		var angle: float = atan2(to.x, to.z)
		turn = angle - signf(angle) * 0.40 if absf(angle) > 1.05 else 0.0
	if absf(turn) < 0.05:
		return
	if _turn != null:
		_turn.kill()
	_shift(0.008, 0.018)
	_turn = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn.tween_property(self, "rotation:y", rotation.y + turn, 0.50 + absf(turn) * 0.36)


# ---------------------------------------------------------------------------

func _act() -> void:
	if _still:
		_next_act = 0.5
		return
	var pick: float = _rng.randf()
	match _doing:
		"pack":
			if sits:
				_idle(pick)
				return
			if pick < 0.80 or _times > 0:
				_busy = float(PACKING[_step_of][1]) * float(int(PACKING[_step_of][4]) - _times) + 0.4
				_next_stroke = 0.15
				_lean.goal = 0.07
				_look(null, Vector2(_rng.randf_range(-0.06, 0.06), 0.56))
				_next_act = _busy + _rng.randf_range(0.2, 0.9)
			elif pick < 0.92:
				# He looks at what he has done.
				_hands_back()
				_lean.goal = 0.0
				_look(null, Vector2(_rng.randf_range(-0.3, 0.3), 0.40))
				_next_act = _rng.randf_range(1.0, 2.2)
			else:
				_hands_back()
				read_watches()
		"read":
			_look(null, Vector2(_rng.randf_range(-0.05, 0.05), _rng.randf_range(0.16, 0.24)))
			_next_act = _rng.randf_range(1.6, 3.4)
		_:
			_idle(pick)


func _idle(pick: float) -> void:
	if pick < 0.34:
		_look(null, Vector2(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.22, 0.02)))     # along the walls: does any of them stand still
		_next_act = _rng.randf_range(2.0, 4.6)
	elif pick < 0.56:
		_look(beside, Vector2(0.4, 0.2))
		_next_act = _rng.randf_range(1.4, 3.0)
	elif pick < 0.76:
		_shift(0.006, 0.014)
		_next_act = _rng.randf_range(2.2, 4.8)
	elif pick < 0.90:
		read_watches()
	else:
		_shrug.push(0.10)
		_look(null, Vector2(0.0, 0.05))
		_next_act = _rng.randf_range(2.4, 5.0)


func _work(delta: float) -> void:
	_next_stroke -= delta
	for side: String in SIDES:
		# Whoever holds a wrist up before his chest has the elbow out from the body, not behind it.
		var own: Arm = _arms[side]
		var way: Vector3 = own.bend
		if side == _watch_side:
			way = Vector3(own.out, -0.40, 0.05).normalized()
		elif _doing == "pack" and not sits:
			way = (own.bend + Vector3(own.out * 0.60, 0.0, 0.0)).normalized()  # over the table: else the sleeve goes into his side
		own.bend_now = own.bend_now.lerp(way, 1.0 - exp(-5.0 * delta)).normalized()
	if _watch_side != "":
		_watch_left -= delta
		if _watch_left <= 0.0:
			_arms[_watch_side].rest()
			if _watch_side == "L":
				_watch_side = "R"
				_watch_left = 1.7
				_raise("R")
			else:
				_watch_side = ""
				_look(null, Vector2(0.0, 0.0))
				watches_read.emit()
		return
	if _doing != "pack" or sits or _still or _talking or _busy <= 0.0 or _next_stroke > 0.0:
		return
	var step: Array = PACKING[_step_of]
	_next_stroke = float(step[1]) * _rng.randf_range(0.85, 1.2)
	_flip = -_flip
	# The hands do not do the same thing: one holds, and the other works.
	var from: Vector3 = step[2]
	var to: Vector3 = step[3]
	var loose := Vector3(_rng.randf_range(-0.015, 0.015), _rng.randf_range(0.0, 0.014), _rng.randf_range(-0.012, 0.012))
	_put(_arms["R"], (to if _flip > 0.0 else from) + loose)
	_put(_arms["L"], from.lerp(to, 0.25 if _flip > 0.0 else 0.65) + loose * 0.5)
	_twist.push(0.10 * _flip)
	if _flip > 0.0 or int(step[4]) == 1:
		hand_worked.emit(step[0])
	_times += 1
	if _times >= int(step[4]):
		_times = 0
		_step_of = (_step_of + 1) % PACKING.size()
		_busy = minf(_busy, 0.35)


## A hand on the table: [out, over it, forward], flat and a little inward.
func _put(arm: Arm, at: Vector3) -> void:
	arm.go(Vector3(arm.out * at.x, TABLE_TOP + at.y, at.z), Vector3(-arm.out * 0.45, -0.42, 1.0), Vector3(arm.out * 0.35, 1.0, 0.35))


## The wrist comes up before him, with the back of the hand to his face.
func _raise(side: String) -> void:
	var arm: Arm = _arms[side]
	var chest: float = _rest["Head"].y - 0.27
	arm.go(Vector3(arm.out * 0.075, chest, 0.30), Vector3(-arm.out * 1.0, 0.12, 0.18), Vector3(0.0, 0.72, -0.70))
	_look(null, Vector2(arm.out * 0.16, 0.50))


func _beat() -> void:
	# He speaks as he packs: nothing extra. A nod where the full stop is, and now and then an open hand.
	_next_beat = _rng.randf_range(1.0, 2.4)
	var pick: float = _rng.randf()
	var left: Arm = _arms["L"]
	if left.springs[1].goal != left.wrist.y:
		_hands_back()
	elif pick < 0.55:
		_pitch.push(_rng.randf_range(0.35, 0.8))
	elif pick < 0.80:
		left.go(left.wrist + Vector3(0.07, _rng.randf_range(0.02, 0.06), 0.06), Vector3(-0.1, 0.10, 1.0), Vector3(0.75, -0.65, 0.1))
		_next_beat = _rng.randf_range(0.8, 1.4)
	else:
		_tilt.goal = _rng.randf_range(-0.06, 0.06)


func say_started() -> void:
	_watch_side = ""
	super()
