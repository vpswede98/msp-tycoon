class_name SippPeople
extends ClinicPeople
## Those who are at Sippbacken on the Monday in January: Inger Stavling, who has eleven minutes, Yvonne, who has worked all night, Karl-Erik Ström in the armchair and
## Elsa Rönn in her door. Set `who` before it goes into the tree. Used like ClinicPeople, and faces +Z like everybody. Only Inger Stavling walks: see gait().

## The render layer only they are on, for what the walls throw back at those who stand: see "Characters" in docs/ART_DIRECTION.md.
const OWN_LAYER := 1 << 16
const LOOKS: Dictionary[Who, Vector2] = {Who.MANAGER: Vector2(0.30, 0.10), Who.NURSE: Vector2(0.12, 0.34), Who.ELECTRICIAN: Vector2(0.55, 0.05), Who.AUNT: Vector2(0.10, 0.02), Who.NEPHEW: Vector2(0.55, 0.05), Who.POLISHER: Vector2(0.0, 0.42)}
const TURN_AT := 1.05              ## further round than this they turn with their feet
const SITS: Array[Who] = [Who.ELECTRICIAN]

var _stands: float = 0.0           ## how they stand when nobody wants anything
var _turn: Tween


func _begin() -> void:
	_look_away = LOOKS[who]
	_stands = global_rotation.y
	if not SITS.has(who):
		light_up(self, _eyes.y)


## One weak cool light of their own, that nothing else receives.
static func light_up(somebody: Node3D, eyes: float) -> void:
	for node: Node in somebody.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers |= OWN_LAYER
	var light := OmniLight3D.new()
	light.name = "WallBounce"
	light.light_color = Color("b7c0c4")
	light.light_energy = 0.24
	light.light_specular = 0.0
	light.light_volumetric_fog_energy = 0.0
	light.light_indirect_energy = 0.0
	light.light_cull_mask = OWN_LAYER
	light.shadow_enabled = false
	light.omni_range = 2.4
	light.omni_attenuation = 0.8
	light.position = Vector3(0.5, eyes - 0.15, 1.35)
	somebody.add_child(light)


## Somebody behind them is worth a step round, and afterwards they stand as before. Whoever sits only turns the head.
func look_at_player(on: bool) -> void:
	super(on)
	if player == null or not is_inside_tree() or SITS.has(who) or (_gait != null and _gait.is_walking()):
		return
	var turn: float = wrapf(_stands - rotation.y, -PI, PI)
	if on:
		if _turn == null or not _turn.is_running():
			_stands = rotation.y
		var to: Vector3 = to_local(player.global_position)
		var angle: float = atan2(to.x, to.z)
		turn = angle - signf(angle) * 0.35 if absf(angle) > TURN_AT else 0.0
	if absf(turn) < 0.05:
		return
	if _turn != null:
		_turn.kill()
	_shift(0.010, 0.022)
	_turn = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn.tween_property(self, "rotation:y", rotation.y + turn, 0.40 + absf(turn) * 0.32)


func _act() -> void:
	var pick: float = _rng.randf()
	match who:
		Who.MANAGER:
			if pick < 0.40:
				_look(null, Vector2(_rng.randf_range(0.25, 0.60), 0.44))     # the papers against her side
				_next_act = _rng.randf_range(1.4, 3.2)
			elif pick < 0.75:
				_look(null, Vector2(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.05, 0.10)))
				_next_act = _rng.randf_range(0.8, 1.9)
			else:
				_shift(0.010, 0.022)
				_next_act = _rng.randf_range(1.2, 2.6)
		Who.NURSE:
			if pick < 0.50:
				# Down over the mug, and she stays there.
				_lean.goal = _rng.randf_range(0.03, 0.07)
				_look(null, Vector2(_rng.randf_range(-0.05, 0.15), 0.46))
				_next_act = _rng.randf_range(3.0, 7.0)
			elif pick < 0.80:
				_lean.goal = 0.0
				_look(null, Vector2(_rng.randf_range(0.3, 0.9), -0.02))      # out of the window: is it light yet
				_next_act = _rng.randf_range(2.4, 5.5)
			else:
				_shift(0.008, 0.018)
				_shrug.push(0.10)
				_next_act = _rng.randf_range(2.5, 5.0)
		Who.ELECTRICIAN:
			if pick < 0.55:
				_look(null, Vector2(_rng.randf_range(0.35, 0.75), _rng.randf_range(0.0, 0.12)))    # the curling
				_next_act = _rng.randf_range(4.0, 9.0)
			elif pick < 0.85:
				_look(null, Vector2(_rng.randf_range(-0.7, 0.1), -0.24))     # up along the ceiling, where the cables go
				_next_act = _rng.randf_range(2.0, 4.5)
			else:
				_pitch.push(_rng.randf_range(0.4, 0.9))
				_next_act = _rng.randf_range(2.0, 4.0)
		Who.AUNT:
			if pick < 0.45:
				_look(player, Vector2(0.0, 0.0))
				_next_act = _rng.randf_range(2.0, 4.5)
			elif pick < 0.80:
				_look(null, Vector2(_rng.randf_range(-0.9, 0.9), 0.0))
				_next_act = _rng.randf_range(1.6, 3.4)
			else:
				_shift(0.006, 0.014)
				_next_act = _rng.randf_range(1.8, 3.6)
		Who.NEPHEW:
			if pick < 0.40:
				_look(null, Vector2(_rng.randf_range(0.5, 1.0), 0.02))       # out of the window, at the car
				_next_act = _rng.randf_range(2.5, 6.0)
			elif pick < 0.75:
				_look(null, Vector2(_rng.randf_range(-0.6, 0.2), _rng.randf_range(0.0, 0.18)))
				_next_act = _rng.randf_range(1.6, 3.8)
			else:
				_shift(0.012, 0.026)
				_next_act = _rng.randf_range(1.6, 3.4)
		Who.POLISHER:
			_look(null, Vector2(_rng.randf_range(-0.25, 0.25), _rng.randf_range(0.34, 0.48)))      # the floor in front of the machine
			_next_act = _rng.randf_range(1.2, 3.0)


func _beat() -> void:
	var pick: float = _rng.randf()
	_next_beat = _rng.randf_range(0.5, 1.2) if who == Who.MANAGER else _rng.randf_range(0.9, 2.2)
	var left: Arm = _arms["L"]
	match who:
		Who.MANAGER:
			var key: Arm = _arms["R"]
			_hands_back()
			if pick < 0.35:
				# The key points at whatever it is about.
				key.go(key.wrist + Vector3(-0.02, _rng.randf_range(0.02, 0.07), 0.06), key.fingers, key.back)
			else:
				_pitch.push(_rng.randf_range(0.6, 1.2))
		Who.NURSE:
			if pick < 0.6:
				_pitch.push(_rng.randf_range(0.3, 0.7))
			else:
				_tilt.goal = _rng.randf_range(-0.08, 0.08)
		Who.ELECTRICIAN:
			if left.springs[1].goal != left.wrist.y:
				_hands_back()
			elif pick < 0.55:
				# A finger up from the arm of the chair, and down again.
				left.go(left.wrist + Vector3(0.0, _rng.randf_range(0.04, 0.11), 0.03), Vector3(0.0, 0.35, 1.0), left.back)
			else:
				_pitch.push(_rng.randf_range(0.4, 0.9))
		Who.AUNT:
			if pick < 0.5:
				_tilt.goal = _rng.randf_range(-0.12, 0.12)
			else:
				_pitch.push(_rng.randf_range(0.3, 0.8))
		Who.NEPHEW:
			if pick < 0.6:
				_pitch.push(_rng.randf_range(0.3, 0.8))
			else:
				_tilt.goal = _rng.randf_range(-0.08, 0.08)
		Who.POLISHER:
			_pitch.push(_rng.randf_range(0.2, 0.5))
