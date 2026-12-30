class_name PupilView
extends ClinicPeople
## Somebody of twelve at a computer, in the light from the gap in the curtains: cheek in one hand, the mouse
## in the other. Put the node on the floor under the seat of the chair. Nobody they need to talk to is here,
## but they turn round when somebody does. Used like ClinicPeople.

## Nearer than this somebody who comes is looked up at, metres.
const NEAR := 1.75

var _bored: float = 0.0
var _asked: bool = false            # the game wants them to look at the player
var _noticed: float = 0.0           # seconds left of looking up at somebody who has come near
var _came: bool = false


func _init() -> void:
	who = Who.PUPIL


func _begin() -> void:
	_look_away = Vector2(0.02, 0.16)


func look_at_player(on: bool) -> void:
	_asked = on
	super(on or _noticed > 0.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var near: bool = player != null and is_instance_valid(player) and Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() < (NEAR + (0.35 if _came else 0.0))
	if near and not _came:
		_noticed = _rng.randf_range(1.8, 3.4)
	_came = near
	_noticed = maxf(_noticed - delta, 0.0)
	if _to_player != (_asked or _noticed > 0.0):
		super.look_at_player(_asked or _noticed > 0.0)
	super(delta)


func _is_looking_up() -> bool:
	return _to_player or _talking


func _act() -> void:
	var pick: float = _rng.randf()
	if pick < 0.42:
		_look(null, Vector2(_rng.randf_range(-0.08, 0.10), _rng.randf_range(0.12, 0.22)))
		_next_act = _rng.randf_range(2.0, 5.0)
	elif pick < 0.60:
		_look(null, Vector2(_rng.randf_range(0.45, 0.75), 0.10))       # what is on the next screen
		_next_act = _rng.randf_range(1.0, 2.4)
	elif pick < 0.74:
		_look(null, Vector2(-0.70, -0.06))                               # and out through the gap
		_next_act = _rng.randf_range(1.2, 3.4)
	elif pick < 0.90:
		_roll.goal = _rng.randf_range(-0.03, 0.05)
		_lean.goal = _rng.randf_range(-0.02, 0.05)
		_next_act = _rng.randf_range(1.6, 4.0)
	else:
		_shrug.push(0.5)                                                # a sigh, all the way down
		_pitch.push(0.6)
		_next_act = _rng.randf_range(1.8, 3.0)


## Small moves with the mouse, and then none at all for a while. The page is not coming.
func _work(delta: float) -> void:
	_next_stroke -= delta
	if _next_stroke > 0.0:
		return
	_bored += _rng.randf_range(0.04, 0.14)
	_next_stroke = _rng.randf_range(0.12, 0.45)
	if _bored > 1.0:
		_bored = 0.0
		_next_stroke = _rng.randf_range(1.6, 4.5)
	var right: Arm = _arms["R"]
	right.go(right.wrist + Vector3(_rng.randf_range(-0.022, 0.022), 0.0, _rng.randf_range(-0.014, 0.016)), right.fingers, right.back)


func _beat() -> void:
	_next_beat = _rng.randf_range(0.7, 1.9)
	if _rng.randf() < 0.5:
		_shrug.push(_rng.randf_range(0.3, 0.7))
	else:
		_pitch.push(_rng.randf_range(-0.8, 0.8))
