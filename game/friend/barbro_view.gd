class_name BarbroView
extends ClinicPeople
## Barbro at the counter, a hand on the grip of her trolley. She looks more at the room than at the computer: she sat here every Friday
## for thirty years. Used like ClinicPeople.

const TROLLEY := "res://assets/models/barbro_trolley.glb"

## What she glances at while it is being seen to: her computer on the counter, or empty.
var computer: Node3D


func _init() -> void:
	who = Who.BARBRO


func _begin() -> void:
	_look_away = Vector2(-0.25, 0.08)
	var trolley: Node3D = (load(TROLLEY) as PackedScene).instantiate() as Node3D
	trolley.name = "Trolley"
	# Its grip lies in her left hand, and it stands a little aslant from her.
	trolley.transform = Transform3D(Basis(Vector3.UP, 0.20), Vector3(0.351, 0.0, 0.372))
	add_child(trolley)


## The left hand stays where it is: it holds the trolley, and the trolley holds her.
func _act() -> void:
	var pick: float = _rng.randf()
	if pick < 0.26:
		_shift(0.007, 0.018)
		_next_act = _rng.randf_range(3.0, 7.0)
	elif pick < 0.58:
		# the mirrors, the hood she used to sit under, the lamp that is new
		_look(null, Vector2([-0.9, -0.45, 0.35, 0.8][_rng.randi_range(0, 3)] as float, _rng.randf_range(-0.22, 0.10)))
		_next_act = _rng.randf_range(2.4, 5.5)
	elif pick < 0.80:
		_look(computer if computer != null else player, Vector2(0.0, 0.20))
		_next_act = _rng.randf_range(2.0, 4.5)
	else:
		_look(player, Vector2(0.0, 0.0))
		_next_act = _rng.randf_range(1.6, 3.6)


func _beat() -> void:
	var right: Arm = _arms["R"]
	var pick: float = _rng.randf()
	_next_beat = _rng.randf_range(1.1, 2.6)
	if right.springs[0].goal != right.wrist.x:
		right.rest()
	elif pick < 0.34:
		# a small wave of the hand towards whatever it was
		right.go(Vector3(-0.190, 1.020 + _rng.randf_range(-0.02, 0.04), 0.300), Vector3(0.10, 0.25, 1.0), Vector3(-0.30, 1.0, -0.2))
		right.push(Vector3(-0.2, 0.2, 0.3))
		_next_beat = _rng.randf_range(0.8, 1.6)
	elif pick < 0.72:
		_pitch.push(_rng.randf_range(0.5, 1.0))
	else:
		_tilt.goal = _rng.randf_range(-0.09, 0.09)
