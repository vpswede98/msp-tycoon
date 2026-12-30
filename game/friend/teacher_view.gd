class_name TeacherView
extends ClinicPeople
## The class's teacher. She stands by the board with the list of whose turn it is, and counts heads. Used like ClinicPeople.


func _init() -> void:
	who = Who.TEACHER


func _begin() -> void:
	_look_away = Vector2(0.10, 0.12)


func _act() -> void:
	var pick: float = _rng.randf()
	if pick < 0.40:
		_look(null, Vector2(_rng.randf_range(-0.55, 0.65), _rng.randf_range(0.08, 0.22)))      # along the rows
		_next_act = _rng.randf_range(1.6, 4.2)
	elif pick < 0.62:
		_look(null, Vector2(0.10, 0.62))                                                       # the list
		_next_act = _rng.randf_range(1.8, 4.0)
	elif pick < 0.84:
		_shift(0.010, 0.026)
		_next_act = _rng.randf_range(1.8, 5.0)
	else:
		_shrug.push(0.25)
		_next_act = _rng.randf_range(1.4, 3.0)


func _beat() -> void:
	_next_beat = _rng.randf_range(0.7, 1.8)
	var pencil: Arm = _arms["R"]
	if _rng.randf() < 0.5:
		# The pencil points at whoever it is about.
		pencil.go(pencil.wrist + Vector3(-0.03, _rng.randf_range(0.05, 0.12), _rng.randf_range(0.03, 0.08)), Vector3(0.1, 0.25, 1.0), Vector3(-0.8, 0.5, 0.2))
	else:
		_hands_back()
		_pitch.push(_rng.randf_range(0.4, 0.9))
