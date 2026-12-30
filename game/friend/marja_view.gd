class_name MarjaView
extends ClinicPeople
## Marja-Leena Koskela, who cleans at the clinic in the evenings. She has been up since five and does not move more than
## she has to: a slow look at the wall, at the cupboard, at whoever comes. Used like ClinicPeople:
##   MarjaView.new()        stands, with the keys of eleven houses in her right hand
##   MarjaView.new(true)    sits, on a seat 0.45 high, with the keys in her lap

## The render layer only she is on, for the light below.
const OWN_LAYER := 1 << 16
const IN_THE_DARK := 0.10
const LAMPS_ON := 0.45
const BEHIND := 0.55       ## of that, on her back: the coat is nearly black without it

var _keys: Node3D
var _swing: JockeStandingView.Spring
var _swing_side: JockeStandingView.Spring
var _home: float = 0.0             # how she stands when nobody wants anything
var _step: Tween
var _light: OmniLight3D
var _behind: OmniLight3D
var _energy: float = IN_THE_DARK


func _init(sits: bool = false) -> void:
	who = Who.MARJA_SITS if sits else Who.MARJA


func is_sitting() -> bool:
	return who == Who.MARJA_SITS


## The ceiling lamps are on, or not: how much the walls throw back at her.
func set_lamps(on: bool) -> void:
	_energy = LAMPS_ON if on else IN_THE_DARK
	if _light != null:
		_light.light_energy = _energy
		_behind.light_energy = _energy * BEHIND


## For somebody behind her she turns round, slowly, and back afterwards. On the chair it is only her head.
func look_at_player(on: bool) -> void:
	super(on)
	if is_sitting() or player == null or not is_inside_tree():
		return
	var turn: float = wrapf(_home - rotation.y, -PI, PI)
	if on:
		var to: Vector3 = to_local(player.global_position)
		var angle: float = atan2(to.x, to.z)
		turn = angle - signf(angle) * 0.45 if absf(angle) > 1.1 else 0.0
	if absf(turn) < 0.05:
		return
	if _step != null:
		_step.kill()
	_shift(0.010, 0.020)
	_swing.push(1.0)
	_step = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_step.tween_property(self, "rotation:y", rotation.y + turn, 0.60 + absf(turn) * 0.42)


func _begin() -> void:
	_home = rotation.y
	_look_away = Vector2(0.10, 0.08)
	_next_act = _rng.randf_range(3.0, 6.0)
	_keys = _parts.get("Keys") as Node3D
	_swing = _spring(1.8, 0.14)
	_swing_side = _spring(2.1, 0.18)
	# What the walls throw back at her, and nothing else receives it (see "Characters" in docs/ART_DIRECTION.md).
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers |= OWN_LAYER
	_light = OmniLight3D.new()
	_light.name = "WallBounce"
	_light.light_color = Color("8fa0b0")
	_light.light_energy = _energy
	_light.light_specular = 0.0
	_light.light_volumetric_fog_energy = 0.0
	_light.light_indirect_energy = 0.0
	_light.light_cull_mask = OWN_LAYER
	_light.shadow_enabled = false
	_light.omni_range = 4.0
	_light.omni_attenuation = 0.8
	_light.position = Vector3(0.7, 1.10, 1.6)
	add_child(_light)
	_behind = _light.duplicate() as OmniLight3D
	_behind.name = "WallBehind"
	_behind.light_energy = _energy * BEHIND
	_behind.position = Vector3(-0.8, 1.30, -1.5)
	add_child(_behind)


func _act() -> void:
	var pick: float = _rng.randf()
	_next_act = _rng.randf_range(5.0, 11.0)
	if pick < 0.40:
		# The wall where the light moves, or the door it comes from.
		_look(beside, Vector2(_rng.randf_range(0.30, 0.75), _rng.randf_range(-0.04, 0.06)))
	elif pick < 0.62:
		_look(null, Vector2(_rng.randf_range(-0.12, 0.12), _rng.randf_range(0.10, 0.26)))
	elif pick < 0.82:
		_look(player, Vector2(0.0, 0.04))
	elif is_sitting():
		_lean.goal = _rng.randf_range(-0.03, 0.05)
	else:
		_shift(0.008, 0.018)
		_swing.push(_rng.randf_range(0.4, 0.9))
		_swing_side.push(_rng.randf_range(-0.6, 0.6))


## While she talks: a nod, and now and then the free hand. The other one has the keys.
func _beat() -> void:
	var left: Arm = _arms["L"]
	var pick: float = _rng.randf()
	_next_beat = _rng.randf_range(1.0, 2.6)
	if left.springs[0].goal != left.wrist.x:
		_hands_back()
	elif pick < 0.50:
		_pitch.push(_rng.randf_range(0.4, 0.8))
	elif pick < 0.74:
		left.go(left.wrist + Vector3(0.03, _rng.randf_range(0.03, 0.07), 0.05), Vector3(0.10, 0.10, 1.0), Vector3(0.70, -0.70, 0.1))
		_next_beat = _rng.randf_range(0.9, 1.6)
	else:
		_tilt.goal = _rng.randf_range(-0.05, 0.05)


func _pose() -> void:
	super()
	if _keys == null:
		return
	var hand: Transform3D = _parts["HandR"].transform
	var from_hand: Vector3 = _rest["Keys"] - _rest["HandR"]
	if is_sitting():
		# They lie in her hand.
		_keys.transform = Transform3D(hand.basis, hand * from_hand)
		return
	# They hang straight down whatever the hand does, and swing.
	_keys.transform = Transform3D(Basis(Vector3.RIGHT, _swing.value * 0.5) * Basis(Vector3.BACK, _swing_side.value * 0.4), hand * from_hand)
