extends Node3D
## The garage door: an up-and-over leaf. The foot swings out over the drive while the head
## runs in along the short tracks under the ceiling. It is shut until somebody opens it.
## The wall behind it (`backing`) is only there while it is shut, and what can be seen past it
## (`view`) only while it is not.

signal moved(open: float)  ## 0 shut, 1 up: for what is heard through it

const HEAD := 1.975                  ## what it turns about, from the floor
const RUN := 0.66                    ## how far the head runs in
const FULL := deg_to_rad(84.0)

@export var backing: NodePath
@export var view: NodePath

var _leaf: Node3D
var _open: float = 0.0
var _tween: Tween


func _ready() -> void:
	_leaf = find_child("Leaf", true, false) as Node3D


func is_open() -> bool:
	return _open > 0.5


## Right down: nothing can be seen under it.
func is_shut() -> bool:
	return _open <= 0.0


## Up or down. A heavy leaf on springs: slow to leave the floor, quick in the middle, and it
## lands with a bounce of its springs.
func set_open(open: bool, seconds: float = 0.0) -> void:
	if _tween != null:
		_tween.kill()
	var wanted: float = 1.0 if open else 0.0
	if seconds <= 0.0 or not is_inside_tree():
		_show(wanted)
		return
	_tween = create_tween()
	_tween.tween_method(_show, _open, wanted, seconds * 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var short: float = 0.982 if open else 0.006
	_tween.tween_method(_show, wanted, short, seconds * 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_show, short, wanted, seconds * 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _show(open: float) -> void:
	_open = open
	var angle: float = FULL * open
	_leaf.transform = Transform3D(Basis(Vector3.RIGHT, angle), Vector3(0, HEAD, RUN * sin(angle))) \
			* Transform3D(Basis.IDENTITY, Vector3(0, -HEAD, 0))
	var wall: Node3D = get_node_or_null(backing) as Node3D
	if wall != null:
		wall.visible = open <= 0.0
	var past: Node3D = get_node_or_null(view) as Node3D
	if past != null:
		past.visible = open > 0.0
	moved.emit(open)
