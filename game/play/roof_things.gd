class_name RoofThings
extends GamePart
## What the antenna on the roof has to do with our office: what Datorhallen has sent for it, the box with the new router, the rope on the wall by the door,
## and the power box on the counter with its cable up along the wall. OfficePlay asks here, as it asks AuctionThings. Everything is worked out from the
## state, and it changes nothing but by commands.

const KIND := "roof"
const ROPE := "roof_rope"
const DISHES := "roof_dishes"
const BOXES := "roof_boxes"
const R8 := "r8"
const BOX := Roofs.OURS
## By the door, between it and the window, as high as a hand reaches.
const ROPE_AT := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(0.735, 1.640, 3.3995))
## On the counter between the router and its end, with the network socket out towards the room.
const BOX_AT := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(1.835, 0.9410, 0.598))
const GROMMET := Vector3(2.052, 0.9412, 0.690)
## From the Saturday on the antennas are not on our floor any more.
const UP_THERE: PackedStringArray = [Roofs.READY, Roofs.UP, Roofs.AIMED, Roofs.LIT, Roofs.OVER]
const CABLE := Color("20211f")
const LEAD := Color("17181a")

var _play: OfficePlay
var _rope: Node3D
var _view: DeviceView
var _cable: CableRun
var _bought: Node3D                      ## what came from the shop, on the floor until it goes up
var _parts: Array[String] = []
var _r8: Node3D                          ## its box, while it is not put in


func _init(game: GarageGame, play: OfficePlay) -> void:
	super(game)
	_play = play


static func say(key: String, values: Dictionary = {}) -> String:
	return RoofPlay.say("office." + key, values)


func its() -> Dictionary:
	return _firm().get("roofs", {}) as Dictionary


## The Saturday itself, which begins while there is light.
static func is_that_day(firm: Dictionary) -> bool:
	var roofs: Dictionary = firm.get("roofs", {})
	return str(roofs.get("state", "")) in UP_THERE and int(roofs["day"]) == int(firm["day"])


## And before the sun has gone, as the garage sees it.
static func is_light(firm: Dictionary) -> bool:
	return is_that_day(firm) and SeasonLight.sun_at(int(firm["day"]), float(firm["clock"]) / 60.0).y > -2.0


## From the Saturday on.
func _is_up_there() -> bool:
	return str(its().get("state", "")) in UP_THERE


func enter() -> void:
	leave()
	change()


func leave() -> void:
	_rope = null
	_view = null
	_cable = null
	_bought = null
	_r8 = null
	_parts.clear()


func change() -> void:
	if its().is_empty() or _play.room == null:
		return
	(_play.room as OfficeRoom).set_by_day(is_that_day(_firm()))
	if _is_up_there() and _rope == null:
		_hang_rope()
		_put_power_box()
	if _view != null:
		var box: Dictionary = (_state["devices"] as Dictionary).get(BOX, {})
		_view.visible = not box.is_empty() and bool(box["present"])
		_view.set_link(AirLink.LAN, _view.visible and bool(box["ports"][AirLink.LAN]["link"]))
		_view.show_front("Led_Link", bool(its()["holds"]) and _view.visible)
		_cable.visible = _view.visible and bool(its()["cable_down"])
	_show_bought()
	_show_r8()


# ---------------------------------------------------------------------------
# What is where

func _thing(model: String, parent: Node3D, called: String, at: Transform3D) -> Node3D:
	var thing: Node3D = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate() as Node3D
	thing.name = called
	parent.add_child(thing)
	thing.transform = at
	return thing


func _spot(parent: Node3D, spot_name: String, kind: String, target: String, at: Vector3, radius: float, reach: float = 2.1) -> Interactable:
	var spot := Interactable.new()
	spot.name = spot_name
	spot.kind = kind
	spot.target = target
	spot.radius = radius
	spot.reach = reach
	parent.add_child(spot)
	spot.position = at
	return spot


func _hang_rope() -> void:
	_rope = _thing("roof_rope", _play.room, "RoofRope", ROPE_AT)
	_spot(_rope, "UseRope", KIND, ROPE, Vector3(0, -0.20, 0.05), 0.20, 2.2)


## Its lead goes down through a hole in the counter, and the cable to the antenna up along the wall and through the ceiling.
func _put_power_box() -> void:
	_view = DeviceView.new()
	_view.name = "RoofPower"
	_view.device_id = BOX
	_view.port_names = PackedStringArray([AirLink.LAN])
	_view.flag_offset = Vector3(0, 0.08, 0)
	_view.add_child((load("res://assets/models/radio_power.glb") as PackedScene).instantiate())
	_view.get_child(0).name = "Model"
	_view.transform = BOX_AT
	_play.room.add_child(_view)
	_play.add_device(_view)
	_thing("cable_grommet_top", _view, "Hole", _view.transform.affine_inverse() * Transform3D(Basis.IDENTITY, GROMMET))
	var to_room: Transform3D = _play.room.global_transform.affine_inverse()
	var out: Vector3 = to_room * (_view.find_child("Cable_Power", true, false) as Node3D).global_position
	_run(_view, "Lead", [out, out + Vector3(0.002, -0.002, 0.020), Vector3(1.930, 0.9440, 0.668), Vector3(2.010, 0.9445, 0.676), Vector3(2.044, 0.9480, 0.688), GROMMET + Vector3(0, -0.012, 0)], 0.0021, LEAD)
	var plug: Node3D = _thing("rj45_plug", _view, "RadioPlug", Transform3D.IDENTITY)
	plug.global_transform = (_view.find_child("Port_02", true, false) as Node3D).global_transform.orthonormalized() * Transform3D(Basis(Vector3(0, 0, 1), PI), Vector3(0, 0, -CableView.SEAT_DEPTH))
	var radio: Vector3 = to_room * (plug.find_child("Cable_Out", true, false) as Node3D).global_position
	_cable = _run(_view, "ToTheRoof", [radio, radio + Vector3(0.030, 0.0, 0.0), radio + Vector3(0.085, -0.004, -0.010), Vector3(2.052, 0.9560, 0.560), Vector3(2.088, 0.990, 0.548), Vector3(2.0945, 1.090, 0.545),
			Vector3(2.0945, 1.500, 0.541), Vector3(2.0945, 2.050, 0.546), Vector3(2.0945, 2.500, 0.543), Vector3(2.0945, 2.920, 0.545)], 0.0029, CABLE)


## Points in the room's own metres, whatever it hangs under.
func _run(parent: Node3D, called: String, points: Array[Vector3], radius: float, colour: Color) -> CableRun:
	var run := CableRun.new()
	run.name = called
	parent.add_child(run)
	run.global_transform = _play.room.global_transform
	run.radius = radius
	run.colour = colour
	run.points = PackedVector3Array(points)
	return run


## What came from Datorhallen, where the things from Gävle would have stood. On the Saturday it is on its way up, or in Jocke's car.
func _show_bought() -> void:
	var parts: Array[String] = []
	if str(its()["state"]) == Roofs.ORDERED:
		for part: String in [Roofs.DISHES, Roofs.BOXES]:
			var lot: String = str(Roofs.value("parts")[part]["lot"])
			if not (its()["needs"] as Array).has(part) and not (its()["coming"] as Array).has(part) and not ((_firm().get("auction", {}) as Dictionary).get("owns", []) as Array).has(lot):
				parts.append(part)
	if parts != _parts:
		if _bought != null:
			_bought.queue_free()
			_bought = null
		_parts = parts
		if not parts.is_empty():
			_bought = Node3D.new()
			_bought.name = "FromDatorhallen"
			_play.room.add_child(_bought)
		if parts.has(Roofs.DISHES):
			_thing("radio_dish", _bought, "Dish", Transform3D(Basis.from_euler(Vector3(deg_to_rad(-10.0), deg_to_rad(3.0), 0)), Vector3(-0.51, 0.166, 0.090)))
			_thing("radio_dish", _bought, "Dish2", Transform3D(Basis.from_euler(Vector3(deg_to_rad(-13.0), deg_to_rad(-6.0), deg_to_rad(-0.8))), Vector3(-0.15, 0.166, 0.110)))
			_spot(_bought, "UseDishes", KIND, DISHES, Vector3(-0.33, 0.18, 0.12), 0.26)
		if parts.has(Roofs.BOXES):
			_thing("radio_power", _bought, "Power", Transform3D(Basis(Vector3.UP, deg_to_rad(12.0)), Vector3(0.10, 0.0, 0.150)))
			_thing("radio_power", _bought, "Power2", Transform3D(Basis(Vector3.UP, deg_to_rad(-31.0)), Vector3(0.19, 0.0, 0.175)))
			_spot(_bought, "UseBoxes", KIND, BOXES, Vector3(0.145, 0.03, 0.16), 0.13)
	if _bought != null:
		_bought.transform = AuctionThings.BY_THE_LEFT if str(_play.office()["desk"]) == "sink" else AuctionThings.BY_THE_BACK


## The R8 has a box of its own, and stands where the first router stood once.
func _show_r8() -> void:
	var waits: bool = str(_play._brought().get("item", "")) == R8
	if waits and _r8 == null:
		_r8 = _thing("net_box_router", _play.room.get_node("Brought"), "BoxR8", (_play.room.get_node("Places/Boxes") as Node3D).transform)
		_spot(_r8, "PickUp", "box", R8, Vector3(0, 0.12, 0), 0.21, 2.6)
	if _r8 != null:
		_r8.visible = waits


# ---------------------------------------------------------------------------
# What can be clicked

func prompt(target: Interactable, free_hands: String) -> Array:
	if target.kind != KIND:
		return []
	return [RoofPlay.say("up") if target.target == ROPE else say(target.target), free_hands == "", free_hands]


func use(target: Interactable) -> bool:
	if target.kind != KIND:
		return false
	if target.target == ROPE:
		(_game._places.plays[Roofs.SITE] as RoofPlay).climb_up()
	else:
		_hud.say(say(target.target + "_say"), 6.0)
	return true


func mark(target: Dictionary) -> Dictionary:
	if _rope == null or str(target["kind"]) != "thing" or str(target["thing"]) != ROPE:
		return {}
	return {"text": RoofPlay.say("marks." + ROPE), "at": _rope.global_position + Vector3(0, 0.10, 0), "around": _game._steps._around(_rope), "kind": KIND, "targets": [ROPE]}
