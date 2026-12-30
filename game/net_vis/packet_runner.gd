class_name PacketRunner
extends Node3D
## Draws a ping as a small light that travels along the cables. It is only a picture of
## a result the simulation has already decided.

signal arrived

const HOP_PAUSE := 0.05       # seconds spent inside a device
const REQUEST := Color("dff5e2")
const REPLY := Color("f2c46b")
const STOPPED := Color("d9412b")

var _bead: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.0065
	sphere.height = 0.013
	sphere.radial_segments = 10
	sphere.rings = 5
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.emission_enabled = true
	_material.emission_energy_multiplier = 4.0
	_bead = MeshInstance3D.new()
	_bead.mesh = sphere
	_bead.material_override = _material
	_bead.top_level = true
	_bead.visible = false
	add_child(_bead)


## Run along each path in turn. `stops_here` ends the run with the stopped colour.
func run(paths: Array[PackedVector3Array], reply: bool, stops_here: bool, seconds: float) -> void:
	var colour: Color = REPLY if reply else REQUEST
	_material.albedo_color = colour
	_material.emission = colour
	_bead.scale = Vector3.ONE
	_bead.visible = not paths.is_empty()
	var lengths: Array[float] = []
	var total: float = 0.0
	for points: PackedVector3Array in paths:
		var length: float = 0.0
		for i: int in points.size() - 1:
			length += points[i].distance_to(points[i + 1])
		lengths.append(length)
		total += length
	var travel: float = maxf(seconds - HOP_PAUSE * float(paths.size()), 0.1)
	var tween: Tween = create_tween()
	if paths.is_empty():
		tween.tween_interval(0.01)
	for index: int in paths.size():
		tween.tween_method(_place.bind(paths[index], lengths[index]), 0.0, 1.0,
				maxf(travel * lengths[index] / maxf(total, 0.001), 0.04)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_interval(HOP_PAUSE)
	if stops_here and not paths.is_empty():
		tween.tween_callback(_turn_red)
		tween.tween_property(_bead, "scale", Vector3.ONE * 2.2, 0.12)
		tween.tween_property(_bead, "scale", Vector3.ONE * 0.01, 0.35)
	tween.tween_callback(_finish)


func _turn_red() -> void:
	_material.albedo_color = STOPPED
	_material.emission = STOPPED


func _finish() -> void:
	_bead.visible = false
	arrived.emit()
	queue_free()


func _place(t: float, points: PackedVector3Array, length: float) -> void:
	var want: float = t * length
	var walked: float = 0.0
	for i: int in points.size() - 1:
		var piece: float = points[i].distance_to(points[i + 1])
		if walked + piece >= want or i == points.size() - 2:
			var local: float = clampf((want - walked) / maxf(piece, 0.00001), 0.0, 1.0)
			_bead.global_position = points[i].lerp(points[i + 1], local)
			return
		walked += piece
