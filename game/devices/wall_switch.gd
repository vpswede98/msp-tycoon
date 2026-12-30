extends Node3D
## The switch for the ceiling light, beside the garage door. It is in the room from the
## start, but hidden and not clickable until put_up() is called. A neon lamp in the rocker
## is lit while the light is off, so that it can be found in the dark.
## It shows what it is told. The light itself is SeasonLight.set_tube().

const TILT := deg_to_rad(5.0)
const THROW_SECONDS := 0.07  ## a rocker holds, then goes over all at once

var _rocker: Array[MeshInstance3D] = []
var _rest: Array[Transform3D] = []
var _pivot: Vector3
var _neon: MeshInstance3D
var _neon_dark: StandardMaterial3D
var _angle: float = 0.0
var _tween: Tween
var _on: bool = true
var _powered: bool = true


func _ready() -> void:
	_pivot = (find_child("Pivot", true, false) as Node3D).position
	for part: String in ["Rocker", "Neon"]:
		var mesh: MeshInstance3D = find_child(part, true, false) as MeshInstance3D
		_rocker.append(mesh)
		_rest.append(mesh.transform)
	_neon = _rocker[1]
	_neon_dark = StandardMaterial3D.new()
	_neon_dark.albedo_color = Color("7a3b22")
	_neon_dark.roughness = 0.3
	show_on(true, true)


## From now on it is there and can be used. `on` is how the light is now.
func put_up(on: bool = true) -> void:
	visible = true
	show_on(on, true)
	(get_node("UseLight") as Node3D).set("enabled", true)


func take_down() -> void:
	visible = false
	(get_node("UseLight") as Node3D).set("enabled", false)


func show_on(on: bool, at_once: bool = false) -> void:
	_on = on
	_show_neon()
	if _tween != null:
		_tween.kill()
	var wanted: float = -TILT if on else TILT
	if at_once or not is_inside_tree():
		_turn(wanted)
		return
	_tween = create_tween()
	_tween.tween_method(_turn, _angle, wanted, THROW_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)


## Without power the rocker goes over as usual, and nothing else happens: no neon either.
func set_powered(on: bool) -> void:
	_powered = on
	_show_neon()


func _show_neon() -> void:
	var lit: bool = _powered and not _on
	_neon.material_override = null if lit else _neon_dark
	(get_node("NeonLight") as Light3D).visible = lit


func _turn(angle: float) -> void:
	_angle = angle
	var turn := Transform3D(Basis.IDENTITY, _pivot) * Transform3D(Basis(Vector3.RIGHT, angle), Vector3.ZERO) \
			* Transform3D(Basis.IDENTITY, -_pivot)
	for i: int in _rocker.size():
		_rocker[i].transform = turn * _rest[i]
