class_name BidHand
extends Node3D
## The player's own hand in the air, seen at the edge of the view: up from below, a little too far, held there until she has seen it, and down again
## slower than it came. It hangs under the camera, so it is where the player looks.

const HAND := "res://assets/models/own_hand_pet.glb"
const HELD := 0.72               ## seconds it stays up
const UP := 190.0                ## how hard it is lifted, and how it is braked
const UP_BRAKE := 17.5
const DOWN := 34.0
const DOWN_BRAKE := 11.0
const AWAY := 0.56               ## metres in front of the eyes
const SIDE := 0.66               ## of half the view, but on a wide screen no further out than an arm goes
const MOST_SIDE := 0.50
const LOW := -0.62
const HIGH := -0.085
const LAYER := 1 << 18           ## the light of what is in the arms: see InArms

var _hand: Node3D
var _light: OmniLight3D
var _on: float = 0.0
var _speed: float = 0.0
var _left: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	if _hand != null:
		return
	_hand = (load(HAND) as PackedScene).instantiate() as Node3D
	add_child(_hand)
	JoinedShadow.none(_hand)
	for node: Node in _hand.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(node as GeometryInstance3D).layers |= LAYER
	# What the grey windows give a sleeve that is held up in front of the face.
	_light = OmniLight3D.new()
	_light.light_cull_mask = LAYER
	_light.light_color = Color("dfe6ea")
	_light.light_energy = 0.30
	_light.light_specular = 0.2
	_light.omni_range = 1.6
	_light.position = Vector3(-0.35, 0.45, 0.15)
	add_child(_light)
	visible = false


## Up now. Once more while it is up already only holds it there.
func go_up() -> void:
	_left = HELD
	visible = true


func is_up() -> bool:
	return _left > 0.0


func process(delta: float, eye: Camera3D) -> void:
	if not visible or _hand == null:
		return
	delta = minf(delta, 0.04)
	_clock += delta
	var rises: bool = _left > 0.0
	_left -= delta
	_speed += ((1.0 if rises else 0.0) - _on) * (UP if rises else DOWN) * delta - _speed * (UP_BRAKE if rises else DOWN_BRAKE) * delta
	_on += _speed * delta
	if not rises and _on < 0.02:
		_on = 0.0
		_speed = 0.0
		visible = false
		return
	var view: Vector2 = eye.get_viewport().get_visible_rect().size
	var half: float = tan(deg_to_rad(eye.fov * 0.5)) * AWAY
	var x: float = minf(half * view.x / maxf(view.y, 1.0) * SIDE, MOST_SIDE)
	# The arm swings up from the elbow: further out and tilted while it is low, and never quite still at the top.
	var low: float = 1.0 - _on
	var at := Vector3(x + low * 0.10 + sin(_clock * 2.1) * 0.002, lerpf(LOW, HIGH, _on) + sin(_clock * 3.3) * 0.002, -AWAY - low * 0.05)
	var turn := Basis(Vector3.BACK, -0.10 - low * 0.55) * Basis(Vector3.UP, 0.24) * Basis(Vector3.RIGHT, PI / 2.0 - 0.10 - low * 0.5)
	_hand.transform = Transform3D(turn, at)
