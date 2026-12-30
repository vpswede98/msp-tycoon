class_name ClassmateView
extends PupilView
## Six more in the class. Each has something of their own to do: Moa has stopped, Linus tells her things, Sara writes, Josef lies on his arms, Erik
## looks at another page, and Ali tells Erik what to write. Set `named` before the node enters the tree. Used like ClinicPeople.

const WHO: Dictionary[String, Who] = {"moa": Who.MOA, "linus": Who.LINUS, "sara": Who.SARA, "josef": Who.JOSEF, "erik": Who.ERIK, "ali": Who.ALI}
## Where the one they talk to is, from where they sit themselves: to their left, and down.
const FRIEND: Dictionary[Who, Vector2] = {Who.LINUS: Vector2(0.62, -0.06), Who.ALI: Vector2(-0.55, 0.02), Who.MOA: Vector2(-0.95, 0.10), Who.ERIK: Vector2(0.85, -0.02)}
const SCREEN: Dictionary[Who, Vector2] = {Who.LINUS: Vector2(-0.58, 0.06), Who.ALI: Vector2(0.62, 0.10)}

var named: String = "moa":
	set(to):
		named = to
		who = WHO[to]


func _begin() -> void:
	_look_away = FRIEND.get(who, Vector2(0.0, 0.10)) if who in [Who.LINUS, Who.ALI] else SCREEN.get(who, Vector2(0.0, 0.14))


func _act() -> void:
	var pick: float = _rng.randf()
	match who:
		Who.LINUS, Who.ALI:
			if pick < 0.55:
				_look(null, FRIEND[who])
				_tell()
				_next_act = _rng.randf_range(1.6, 4.0)
			elif pick < 0.80:
				_look(null, SCREEN[who])
				_next_act = _rng.randf_range(1.2, 3.0)
			else:
				_roll.goal = _rng.randf_range(-0.05, 0.05)
				_lean.goal = _rng.randf_range(-0.03, 0.05)
				_next_act = _rng.randf_range(1.0, 2.4)
		Who.MOA, Who.ERIK:
			if pick < 0.34:
				_look(null, FRIEND[who])                       # yes, one hears
				_next_act = _rng.randf_range(0.9, 2.2)
			elif pick < 0.80:
				_look(null, Vector2(_rng.randf_range(-0.10, 0.10), _rng.randf_range(0.08, 0.20)))
				_next_act = _rng.randf_range(2.6, 6.5)
			else:
				_shrug.push(0.5)
				_pitch.push(0.5)
				_next_act = _rng.randf_range(2.0, 4.0)
		Who.SARA:
			_look(null, Vector2(_rng.randf_range(-0.05, 0.05), 0.34 if pick < 0.35 else 0.08))      # the keys, and the page
			_next_act = _rng.randf_range(1.4, 4.2)
		Who.JOSEF:
			if pick < 0.7:
				_look(null, Vector2(_rng.randf_range(-0.22, 0.22), _rng.randf_range(0.10, 0.30)))
			else:
				_shrug.push(0.4)
			_next_act = _rng.randf_range(4.0, 10.0)


## One hand says it too.
func _tell() -> void:
	var arm: Arm = _arms[SIDES[_rng.randi_range(0, 1)]]
	_hands_back()
	arm.go(arm.wrist + Vector3(arm.out * _rng.randf_range(0.0, 0.05), _rng.randf_range(0.10, 0.20), _rng.randf_range(0.0, 0.05)), Vector3(-arm.out * 0.1, 0.55, 1.0), Vector3(arm.out * 0.8, -0.6, 0.2))
	_busy = _rng.randf_range(0.7, 1.6)


func _work(delta: float) -> void:
	match who:
		Who.LINUS, Who.ALI:
			if _busy > 0.0 and _busy <= delta * 1.5:
				_hands_back()
		Who.SARA:
			_next_stroke -= delta
			if _next_stroke <= 0.0 and not _is_looking_up():
				_next_stroke = _rng.randf_range(0.10, 0.30) if _rng.randf() > 0.09 else _rng.randf_range(0.8, 2.6)
				var typing: Arm = _arms["L" if _rng.randf() < 0.5 else "R"]
				typing.go(typing.wrist + Vector3(_rng.randf_range(-0.020, 0.020), 0.0, _rng.randf_range(-0.012, 0.012)), typing.fingers, typing.back)
				typing.push(Vector3(0, 0.14, 0))
		Who.ERIK:
			super(delta)
