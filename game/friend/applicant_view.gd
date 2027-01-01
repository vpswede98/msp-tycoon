class_name ApplicantView
extends ClinicPeople
## Malin, Kent-Ove, Dragan or Marita, who come in about the note in the window. Set `who` before it goes into the tree. Each stands as they are:
## Malin cannot keep still and reads her telephone, Kent-Ove looks where the cables go, Dragan stands straight and holds his papers,
## and Marita looks at whoever she talks to, and then at what ought to be put away. On a chair in January they are the same people.

const ON_A_CHAIR: Dictionary[Who, Who] = {Who.MALIN_SITS: Who.MALIN, Who.KENT_OVE_SITS: Who.KENT_OVE, Who.DRAGAN_SITS: Who.DRAGAN, Who.MARITA_SITS: Who.MARITA}


const REACH := 0.97               ## of a whole arm
const PALM := 0.075               ## metres from the wrist to what is held

var _holds: Vector3 = Vector3.INF ## where in the room the free hand holds something, as near as it comes


func sits_near() -> bool:
	return ON_A_CHAIR.has(who)


## The free hand goes up, or out, to this place in the room and stays there. INF lets go.
func hold_at(at: Vector3) -> void:
	if at == Vector3.INF and _holds != Vector3.INF:
		_hands_back()
	_holds = at


## Where the hand is that holds it.
func held_at() -> Vector3:
	var hand: Node3D = _parts["HandL"]
	return hand.global_transform * (_arms["L"].fingers * PALM)


func _work(delta: float) -> void:
	super(delta)
	if _holds == Vector3.INF:
		return
	var left: Arm = _arms["L"]
	var at: Vector3 = (_parts["HandL"].get_parent() as Node3D).global_transform.affine_inverse() * _holds
	var long: float = (left.elbow - left.shoulder).length() + (left.wrist - left.elbow).length()
	var way: Vector3 = (at - left.shoulder).normalized()
	var wrist: Vector3 = left.shoulder + way * minf(at.distance_to(left.shoulder) - PALM, long * REACH)
	left.go(wrist, way, Vector3(0.75, 0.1, -0.6))


func _begin() -> void:
	_look_away = {Who.MALIN: Vector2(-0.20, 0.42), Who.KENT_OVE: Vector2(0.45, -0.16), Who.DRAGAN: Vector2(0.10, 0.0), Who.MARITA: Vector2(-0.35, 0.18)}[_whose()]


## Which of the four it is, standing or not.
func _whose() -> Who:
	return ON_A_CHAIR.get(who, who)


func _act() -> void:
	var pick: float = _rng.randf()
	match _whose():
		Who.MALIN:
			if pick < 0.45:
				_look(null, Vector2(-0.24, 0.46))          # the telephone
				_next_act = _rng.randf_range(0.8, 2.2)
			elif pick < 0.75:
				_shift(0.016, 0.034)
				_next_act = _rng.randf_range(0.7, 2.0)
			else:
				_look(null, Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.15, 0.2)))
				_next_act = _rng.randf_range(0.8, 1.8)
		Who.KENT_OVE:
			if pick < 0.6:
				# Up along the wall and down again, as if he were pulling one.
				_look(null, Vector2(_rng.randf_range(-0.8, 0.8), -0.30 if pick < 0.3 else 0.34))
				_next_act = _rng.randf_range(2.6, 5.5)
			else:
				_shift(0.010, 0.020)
				_next_act = _rng.randf_range(3.0, 6.0)
		Who.DRAGAN:
			if pick < 0.5:
				_look(player, Vector2(0.0, 0.02))
				_next_act = _rng.randf_range(2.0, 4.0)
			elif pick < 0.8:
				_look(null, Vector2(_rng.randf_range(-0.6, 0.6), 0.04))
				_next_act = _rng.randf_range(1.6, 3.4)
			else:
				_lean.goal = _rng.randf_range(-0.03, 0.01)
				_next_act = _rng.randf_range(2.0, 4.0)
		Who.MARITA:
			if pick < 0.55:
				_look(player, Vector2(0.0, -0.02))
				_next_act = _rng.randf_range(1.6, 3.2)
			elif pick < 0.85:
				# Down at the desk, where somebody has left something.
				_look(null, Vector2(_rng.randf_range(-0.7, -0.2), 0.26))
				_next_act = _rng.randf_range(0.7, 1.5)
			else:
				_shift(0.012, 0.022)
				_next_act = _rng.randf_range(1.8, 3.2)


func _beat() -> void:
	var left: Arm = _arms["L"]
	var pick: float = _rng.randf()
	_next_beat = _rng.randf_range(0.5, 1.2) if _whose() == Who.MALIN else _rng.randf_range(0.9, 2.2)
	if _whose() != Who.DRAGAN and left.springs[0].goal != left.wrist.x:
		_hands_back()
	elif pick < 0.4 and _whose() != Who.DRAGAN:
		# The papers and the bag stay where they are. The free hand talks.
		left.go(left.wrist + Vector3(0.05, _rng.randf_range(0.05, 0.14), 0.10), Vector3(0.10, 0.25, 1.0), Vector3(0.75, -0.6, 0.1))
	elif pick < 0.75:
		_pitch.push(_rng.randf_range(0.5, 1.1))
	else:
		_tilt.goal = _rng.randf_range(-0.08, 0.08)
