class_name TrailerView
extends Node3D
## Jocke's trailer, the one the generator comes on. It shows what it is told and decides nothing.
## The model's tailgate is toward +Z and its drawbar toward -Z. The generator is not a part of it:
## it is put at `Load`, which is already turned the right way.
##
## set_loaded(true)    shut, the straps over the generator, the planks lying beside it.
## set_loaded(false)   the straps off, the tailgate down and the planks out: it can be rolled down
##                     from RampTop to RampFoot. `opened` is sent when the planks lie there.

signal opened

const GATE_DOWN := deg_to_rad(176.0)
const GATE_SECONDS := 0.62
const PLANK_SECONDS := 0.85

var _gate: Node3D
var _planks: Array[Node3D] = []
var _straps: Node3D
var _loose: Node3D
var _gate_rest: Transform3D
var _hinge: Vector3
var _lies: Array[Transform3D] = []      # the planks beside the generator
var _out: Array[Transform3D] = []       # and as a ramp
var _loaded: bool = true
var _tween: Tween


func _ready() -> void:
	_gate = _find("Tailgate")
	_straps = _find("Straps")
	_loose = _find("StrapsLoose")
	_gate_rest = _gate.transform
	_hinge = _find("Tailgate_Pivot").position
	for n: int in [1, 2]:
		var plank: Node3D = _find("Plank_%d" % n)
		_planks.append(plank)
		_lies.append(plank.transform)
		var end: Vector3 = _find("Plank_Pivot_%d" % n).position
		_out.append(_find("Ramp_%d" % n).transform * Transform3D(Basis.IDENTITY, -end) * plank.transform)
	_show_all(true)
	visible = false


func _find(part: String) -> Node3D:
	return find_child(part, true, false) as Node3D


## Where the generator stands on it, and where it comes down. In the world.
func load_place() -> Transform3D:
	return _find("Load").global_transform


func ramp_top() -> Vector3:
	return _find("RampTop").global_position


func ramp_foot() -> Vector3:
	return _find("RampFoot").global_position


## On the drive, or not there at all.
func put_out(there: bool) -> void:
	if there == visible:
		return
	visible = there
	if not there:
		_stop()
		_loaded = true
		_show_all(true)


func is_loaded() -> bool:
	return _loaded


func set_loaded(on: bool, at_once: bool = false) -> void:
	if on == _loaded and not at_once:
		return
	_stop()
	_loaded = on
	if on or at_once or not is_inside_tree():
		_show_all(on)
		if not on:
			opened.emit()
		return
	_straps.visible = false
	_loose.visible = true
	_tween = create_tween()
	# It falls by itself, hits the frame, and comes up a little.
	_tween.tween_method(_turn_gate, 0.0, 1.0, GATE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_method(_turn_gate, 1.0, 0.94, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_turn_gate, 0.94, 1.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for i: int in 2:
		_tween.tween_method(_carry_plank.bind(i), 0.0, 1.0, PLANK_SECONDS + 0.12 * float(i)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(opened.emit)


func _stop() -> void:
	if _tween != null:
		_tween.kill()
	_tween = null


func _show_all(loaded: bool) -> void:
	_straps.visible = loaded
	_loose.visible = not loaded
	_turn_gate(0.0 if loaded else 1.0)
	for i: int in 2:
		_planks[i].transform = _lies[i] if loaded else _out[i]


func _turn_gate(down: float) -> void:
	_gate.transform = Transform3D(Basis(Vector3.RIGHT, GATE_DOWN * down), _hinge) * Transform3D(Basis.IDENTITY, -_hinge) * _gate_rest


## Up over the wheels of the generator, back, and down on the edge.
func _carry_plank(part: float, i: int) -> void:
	var at: Transform3D = _lies[i].interpolate_with(_out[i], part)
	at.origin.y += sin(part * PI) * 0.34
	_planks[i].transform = at
