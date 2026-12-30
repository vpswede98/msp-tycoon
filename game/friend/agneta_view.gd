class_name AgnetaView
extends ClinicPeople
## Agneta Broman, caretaker. She stands with the ring of keys in one hand, and her fingers go through them
## one at a time while she thinks of the next thing: the boiler, the bicycles, and then this. Used like
## ClinicPeople.

## The render layer only she is on, for the light below.
const OWN_LAYER := 1 << 17

signal key_turned  ## one key has gone round the ring, for the sound

var _keys: Node3D
var _swing: JockeStandingView.Spring
var _swing_side: JockeStandingView.Spring
var _home: float = 0.0             # how she stands when nobody wants anything
var _step: Tween


func _init() -> void:
	who = Who.AGNETA


## For somebody behind her the head is not enough: she steps round, and goes back to how she stood afterwards.
func look_at_player(on: bool) -> void:
	super(on)
	if player == null or not is_inside_tree():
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
	_shift(0.012, 0.026)
	_step = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_step.tween_property(self, "rotation:y", rotation.y + turn, 0.40 + absf(turn) * 0.30)


func _begin() -> void:
	_home = rotation.y
	_look_away = Vector2(0.25, 0.06)
	_keys = _parts.get("Keys") as Node3D
	# The ring hangs loose: slower than a hand, and it goes on after the hand has stopped.
	_swing = _spring(1.9, 0.16)
	_swing_side = _spring(2.2, 0.20)
	# What walls and tables throw back at her, and nothing else receives it (see "Characters" in
	# docs/ART_DIRECTION.md).
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers |= OWN_LAYER
	var light := OmniLight3D.new()
	light.name = "WallBounce"
	light.light_color = Color("d9d2bd")
	light.light_energy = 0.55
	light.light_specular = 0.0
	light.light_volumetric_fog_energy = 0.0
	light.light_indirect_energy = 0.0
	light.light_cull_mask = OWN_LAYER
	light.shadow_enabled = false
	light.omni_range = 4.0
	light.omni_attenuation = 0.8
	light.position = Vector3(0.7, 1.05, 1.7)
	add_child(light)


func _act() -> void:
	var pick: float = _rng.randf()
	if pick < 0.46:
		_busy = _rng.randf_range(1.6, 4.6)
		_next_stroke = 0.25
		_look(null, Vector2(-0.24, 0.42) if _rng.randf() < 0.45 else Vector2(_rng.randf_range(-0.4, 0.5), 0.06))
		_next_act = _busy + _rng.randf_range(0.7, 2.2)
	elif pick < 0.64:
		_shift(0.012, 0.026)
		_next_act = _rng.randf_range(1.6, 4.0)
	elif pick < 0.82:
		# The lamps, the taps, the hinges: whatever in here is going to be the next job.
		_look(null, Vector2(_rng.randf_range(-0.9, 0.9), [-0.36, 0.30, 0.04][_rng.randi_range(0, 2)] as float))
		_next_act = _rng.randf_range(1.4, 3.6)
	else:
		_look(player, Vector2(0.0, 0.05))
		_next_act = _rng.randf_range(1.4, 3.2)


## One key at a time: up over the ring with the thumb, and it falls down on the others.
func _work(delta: float) -> void:
	_next_stroke -= delta
	if _busy <= 0.0 or _next_stroke > 0.0 or _talking:
		return
	_next_stroke = _rng.randf_range(0.38, 0.85)
	var right: Arm = _arms["R"]
	right.push(Vector3(0.0, _rng.randf_range(0.05, 0.10), 0.02))
	right.springs[3].push(_rng.randf_range(-0.7, 0.7))
	_swing.push(_rng.randf_range(0.8, 1.7) * (1.0 if _rng.randf() < 0.6 else -1.0))
	_swing_side.push(_rng.randf_range(-0.9, 0.9))
	key_turned.emit()


func _beat() -> void:
	var right: Arm = _arms["R"]
	var left: Arm = _arms["L"]
	var pick: float = _rng.randf()
	_next_beat = _rng.randf_range(0.8, 2.0)
	if left.springs[0].goal != left.wrist.x or right.springs[0].goal != right.wrist.x:
		_hands_back()
	elif pick < 0.34:
		# She points at it with the keys.
		right.go(right.wrist + Vector3(-0.05, _rng.randf_range(0.05, 0.13), 0.12), Vector3(0.0, 0.10, 1.0), Vector3(-1.0, 0.2, 0.0))
		_swing.push(2.2)
		_next_beat = _rng.randf_range(0.7, 1.4)
	elif pick < 0.62:
		left.go(left.wrist + Vector3(0.05, _rng.randf_range(0.04, 0.10), 0.09), Vector3(0.15, 0.25, 1.0), Vector3(0.55, -0.85, 0.1))
		_next_beat = _rng.randf_range(0.7, 1.5)
	elif pick < 0.85:
		_pitch.push(_rng.randf_range(0.6, 1.2))
	else:
		_tilt.goal = _rng.randf_range(-0.08, 0.08)


func _pose() -> void:
	super()
	if _keys == null:
		return
	# They hang straight down whatever the hand does, and swing.
	var hand: Transform3D = _parts["HandR"].transform
	var at: Vector3 = hand * (_rest["Keys"] - _rest["HandR"])
	_keys.transform = Transform3D(Basis(Vector3.RIGHT, _swing.value * 0.5) * Basis(Vector3.BACK, _swing_side.value * 0.4), at)
