class_name RoofGarage
extends GamePart
## The other end, that Jocke has hung up: a power box on the shelf beside the router, its cable up to the ceiling, and the antenna itself on the gable, for
## whoever stands in the drive. All of it follows from the state. The game asks for it before it draws the cables.

const BOX := Roofs.THEIRS
const BOX_AT := Transform3D(Basis.IDENTITY, Vector3(-0.446, 1.520, -2.884))
const GABLE := Vector3(-0.96, 2.700, 3.468)

var _view: DeviceView


func show() -> void:
	var box: Dictionary = (_state["devices"] as Dictionary).get(BOX, {})
	if not bool(box.get("present", false)):
		if _view != null:
			_view.visible = false
		return
	if _view == null:
		_make()
	_view.visible = true
	_view.set_link(AirLink.LAN, bool(box["ports"][AirLink.LAN]["link"]))
	_view.show_front("Led_Link", bool((_firm()["roofs"] as Dictionary)["holds"]))


func _make() -> void:
	var firm: Node3D = _game.get_node("Firm") as Node3D
	_view = DeviceView.new()
	_view.name = "RoofPower"
	_view.device_id = BOX
	_view.port_names = PackedStringArray([AirLink.LAN])
	_view.flag_offset = Vector3(0, 0.08, 0)
	_view.add_child((load("res://assets/models/radio_power.glb") as PackedScene).instantiate())
	_view.get_child(0).name = "Model"
	_view.transform = BOX_AT
	firm.add_child(_view)
	_devices[BOX] = _view
	var out: Vector3 = _at("Cable_Power")
	_run("Lead", [out, out + Vector3(0.010, -0.003, 0.012), Vector3(-0.405, 1.5235, -2.850), Vector3(-0.404, 1.5225, -2.800), Vector3(-0.408, 1.470, -2.792), Vector3(-0.430, 1.250, -2.880),
			Vector3(-0.425, 1.020, -2.972), Vector3(-0.420, 0.880, -2.985)], 0.0021)
	var plug: Node3D = (load(CableView.PLUG_SCENE) as PackedScene).instantiate() as Node3D
	_view.add_child(plug)
	plug.global_transform = (_view.find_child("Port_02", true, false) as Node3D).global_transform.orthonormalized() * Transform3D(Basis(Vector3(0, 0, 1), PI), Vector3(0, 0, -CableView.SEAT_DEPTH))
	var radio: Vector3 = firm.global_transform.affine_inverse() * (plug.find_child("Cable_Out", true, false) as Node3D).global_position
	# Past the end of the shelf above, and out through the ceiling where the light's pipe goes.
	_run("ToTheGable", [radio, radio + Vector3(0, 0, -0.010), Vector3(-0.440, 1.552, -2.990), Vector3(-0.400, 1.660, -2.9945), Vector3(-0.330, 1.800, -2.9945), Vector3(-0.322, 2.050, -2.9945), Vector3(-0.326, 2.420, -2.9945)], 0.0029)
	var dish: Node3D = (load("res://game/places/roof_dish_garage.tscn") as PackedScene).instantiate() as Node3D
	dish.name = "RoofDish"
	(_game.get_node("Outside/OutsideStreet") as Node3D).add_child(dish)
	dish.position = GABLE


func _at(marker: String) -> Vector3:
	return (_game.get_node("Firm") as Node3D).global_transform.affine_inverse() * (_view.find_child(marker, true, false) as Node3D).global_position


func _run(called: String, points: Array[Vector3], radius: float) -> void:
	var run := CableRun.new()
	run.name = called
	_view.add_child(run)
	run.global_transform = (_game.get_node("Firm") as Node3D).global_transform
	run.radius = radius
	run.colour = RoofThings.LEAD
	run.points = PackedVector3Array(points)
