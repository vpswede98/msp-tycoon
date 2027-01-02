class_name RaceSet
extends RefCounted
## What was driven out to the gravel pit that morning, put where it stands: the caravan, the kiosk, the horse box, the two poles at the finish line and what
## stands in them, with a socket on each. The room only knows the places.
##
## It is made before the rest of the game looks round in the room, so the devices are found there like those of any other place.

const MODELS := "res://assets/models/"
const S8_PORTS: PackedStringArray = ["1", "2", "3", "4", "5", "6", "7", "8"]
const ONE_PORT: PackedStringArray = ["eth0"]
## Which of the solid boxes in RaceThings.SOLIDS are walls, by number from 1. The others are furniture.
const WALLS: Dictionary[String, Array] = {"caravan": [1, 2, 3, 4, 5, 9], "kiosk": [1, 2, 3], "sheet": [1, 2, 4, 5]}
## The bench and the table stand between the aisle and the laptop, so its socket is reached for over them.
const OVER_THE_TABLE := 1.9
## What stands at each place in the room: [the place, the model].
const STANDS: Dictionary[String, Array] = {
	"caravan": ["CaravanSpot", "race_caravan"], "kiosk": ["KioskSpot", "race_kiosk"], "sheet": ["HorseBoxSpot", "race_horsebox"],
	"finish": ["BoxFinish", "race_time_box"], "pole_a": ["FinishA", "race_finish_a"], "pole_b": ["FinishB", "race_finish_b"],
}
## Over the ditch, on the way from the caravan to the finish line and clear of the cars.
const PLANK_AT := Vector2(-2.6, -4.85)
const BANKS: Array[float] = [-6.60, -3.10]       ## in z, where its two ends rest
const LEAD := Color("1c1c1e")
## The two long leads from Jocke's generator, one from each outlet: [over the grass, where it goes in, in the model's own metres].
const LONG_LEADS: Array[Array] = [
	["caravan", [Vector2(33.86, 15.24), Vector2(33.42, 15.36), Vector2(32.75, 15.02), Vector2(31.05, 13.95), Vector2(29.45, 11.30), Vector2(28.75, 8.70)], [Vector3(-1.70, 0.0, -1.14), Vector3(-1.69, 0.30, -1.08), Vector3(-1.68, 0.43, -0.96)]],
	["sheet", [Vector2(34.16, 15.06), Vector2(34.62, 15.13), Vector2(35.70, 14.85), Vector2(38.10, 14.55), Vector2(41.10, 15.50)], [Vector3(1.30, 0.0, -0.50), Vector3(1.10, 0.38, -0.52), Vector3(0.98, 0.475, -0.52), Vector3(0.70, 0.462, -0.46)]],
]
const LONG_LEAD := Color("b8501e")
const LONG_LEAD_THICK := 0.0055
## Jocke's car, by the way in, with its back to the field.
const CAR_AT := Vector2(35.4, 18.2)
const CAR_TURN := 205.0
## Under a roof there is no open sky: the size and the middle of the air in there, and how much of the hut's light it has. The caravan has windows.
const SHADE: Dictionary[String, Array] = {"caravan": [Vector3(4.20, 2.20, 1.96), Vector3(0, 1.25, 0), 1.15], "sheet": [Vector3(1.80, 2.10, 2.90), Vector3(0, 1.20, 0.04), 0.8]}

var room: Node3D
var models: Dictionary[String, Node3D] = {}
var car: Node3D
var solid: CollisionObject3D
var _shades: Dictionary[String, ReflectionProbe] = {}


func set_out(in_room: Node3D) -> void:
	room = in_room
	solid = room.get_node("Solid") as CollisionObject3D
	_name_the_router()
	for thing: String in STANDS:
		models[thing] = _stand(STANDS[thing][0], STANDS[thing][1])
	for i: int in range(1, 9):
		(room.call("spot", "Car%d" % i) as Node3D).get_node("Model").free()
	_lay_the_plank()
	_open_up()
	_bring_the_car()
	_put_in_the_boxes()
	_shade_inside()
	_run_the_long_leads()


## The room calls it by the name of the artist's box. The game has it by the name it has in the network.
func _name_the_router() -> void:
	var router := room.get_node("Net/Router") as DeviceView
	router.device_id = RaceDay.ROUTER
	for node: Node in router.get_children():
		var spot := node as Interactable
		if spot != null and spot.kind == "port":
			spot.target = RaceDay.ROUTER + "/" + spot.target.get_slice("/", 1)
	_spot(router, "router5", RaceDay.ROUTER, Vector3(0, 0.02, 0.02), 0.09, 1.7, 3)


func _model(file: String) -> Node3D:
	return (load(MODELS + file + ".glb") as PackedScene).instantiate() as Node3D


func _stand(place: String, file: String) -> Node3D:
	var at: Node3D = room.call("spot", place)
	at.get_node("Model").free()
	var thing: Node3D = _model(file)
	thing.name = file.to_pascal_case()
	at.add_child(thing)
	RaceThings.add_solids(solid, thing, file)
	return thing


func _lay_the_plank() -> void:
	var plank: Node3D = _model("race_plank")
	plank.name = "Plank"
	room.add_child(plank)
	var ends: Array = BANKS.map(func(z: float) -> float: return float(room.call("height_at", PLANK_AT.x, z)))
	plank.global_position = Vector3(PLANK_AT.x, (ends[0] + ends[1]) * 0.5 + 0.01, PLANK_AT.y)
	plank.rotation.x = atan2(ends[0] - ends[1], BANKS[1] - BANKS[0])
	models["plank"] = plank


func _open_up() -> void:
	RaceThings.set_open(models["caravan"], "Door", 1.0, solid)
	RaceThings.set_open(models["caravan"], "Window", 1.0)
	RaceThings.set_open(models["sheet"], "DoorSide", 1.0, solid)
	RaceThings.set_open(models["kiosk"], "Hatch", 1.0)
	RaceThings.set_open(models["kiosk"], "TinLid", 1.0)
	# Nobody reaches a socket through the side of the caravan, the back of the kiosk or the sheet on the horse box.
	var walls: PackedStringArray = room.get_meta("walls", PackedStringArray())
	for thing: String in WALLS:
		for i: int in WALLS[thing]:
			walls.append("%s_%d" % [models[thing].name, i])
	room.set_meta("walls", walls)


func _shade_inside() -> void:
	for thing: String in SHADE:
		var air := ReflectionProbe.new()
		air.name = "Air"
		air.size = SHADE[thing][0]
		air.interior = true
		air.box_projection = true
		air.update_mode = ReflectionProbe.UPDATE_ONCE
		air.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		air.ambient_color = Color(0.80, 0.78, 0.72)
		air.max_distance = 20.0
		models[thing].add_child(air)
		air.position = SHADE[thing][1]
		_shades[thing] = air


## The same light outside as the room has now.
func show_shade(light: String) -> void:
	for thing: String in _shades:
		_shades[thing].ambient_color_energy = float(TrackRoom.LOOKS[light]["hut"]) * float(SHADE[thing][2])


func _bring_the_car() -> void:
	car = _model("sawmill_car_open")
	car.name = "JockesCar"
	room.add_child(car)
	car.global_transform = room.call("stand_at", CAR_AT.x, CAR_AT.y, CAR_TURN, 1.2)
	var box := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8, 1.6, 4.8)
	box.shape = shape
	solid.add_child(box)
	box.global_transform = car.global_transform.translated_local(Vector3(0, 0.8, 0))
	box.name = "JockesCarBody"
	_spot(car, "leave", "race_home", Vector3(-0.92, 0.95, 0.2), 0.5, 2.2, 3)


func _spot(on: Node3D, kind: String, target: String, at: Vector3, radius: float, reach: float, priority: int = 1) -> Interactable:
	var spot := Interactable.new()
	spot.name = "Use" + kind.to_pascal_case()
	spot.kind = kind
	spot.target = target
	spot.radius = radius
	spot.reach = reach
	spot.priority = priority
	on.add_child(spot)
	spot.position = at
	return spot


# ---------------------------------------------------------------------------
# What has a socket

func mark(thing: String, mark_name: String) -> Node3D:
	return models[thing].find_child(mark_name, true, false) as Node3D


func _device(id: String, file: String, ports: PackedStringArray, on: Node3D, flag: float, turn: float = 0.0) -> DeviceView:
	var view := DeviceView.new()
	view.name = id.to_pascal_case()
	view.device_id = id
	view.port_names = ports
	view.flag_offset = Vector3(0, flag, 0)
	var body: Node3D = _model(file)
	body.name = "Model"
	view.add_child(body)
	view.rotation_degrees.y = turn
	on.add_child(view)
	view.add_to_group("device")
	return view


func _put_in_the_boxes() -> void:
	var on_the_shelf: Node3D = mark("caravan", "SwitchSpot")
	_device(RaceDay.VAN, "switch8", S8_PORTS, on_the_shelf, 0.12)
	var laptop: DeviceView = _device(RaceDay.LAPTOP, "barbro_laptop", ONE_PORT, mark("caravan", "LaptopSpot"), 0.30)
	(laptop.get_node("Port_eth0") as Interactable).reach = OVER_THE_TABLE
	_lead(laptop, "caravan")
	var lid := MonitorScreen.new()
	lid.name = "MickesLid"
	lid.device_id = RaceDay.LAPTOP
	lid.screen_pixels = Vector2i(1280, 960)
	var glass: Node3D = _model("barbro_laptop_lid")
	glass.name = "Model"
	lid.add_child(glass)
	mark("caravan", "LaptopSpot").add_child(lid)
	_device(RaceDay.FINISH, "switch8", S8_PORTS, mark("finish", "SwitchSpot"), 0.12)
	_device(RaceDay.KIOSK, "switch8", S8_PORTS, mark("kiosk", "SwitchSpot"), 0.12)
	_lead(_device(RaceDay.CARDS, "card_machine", ONE_PORT, mark("kiosk", "CardSpot"), 0.16), "kiosk")
	_lead(_device(RaceDay.SCREEN, "school_pc_a", ONE_PORT, mark("sheet", "ComputerSpot"), 0.45), "sheet")
	_make_a_device_of_the_time_box()
	for thing: String in ["caravan", "kiosk", "sheet"]:
		var block: Node3D = _model("extension_block")
		mark(thing, "PowerSpot").add_child(block)


## It is one thing with its socket in the back, and stands there already.
func _make_a_device_of_the_time_box() -> void:
	var box: Node3D = models["finish"]
	var place: Node3D = box.get_parent() as Node3D
	var view := DeviceView.new()
	view.name = "TTimes"
	view.device_id = RaceDay.TIMES
	view.port_names = ONE_PORT
	view.flag_offset = Vector3(-0.3, 1.25, 0)
	place.remove_child(box)
	view.add_child(box)
	place.add_child(view)
	view.add_to_group("device")


## The big one is one of two boxes, and nobody knows which before the break. It takes the place of the small one.
func put_in_the_big_one(kind: String) -> DeviceView:
	var numbers := PackedStringArray()
	for i: int in range(1, 25):
		numbers.append(str(i))
	var view: DeviceView = _device(RaceDay.BIG, big_file(kind), numbers, mark("caravan", "SwitchSpot"), 0.13)
	if kind != RaceDay.K24:
		_spot(view, "switch", RaceDay.BIG, Vector3(0, 0.03, 0.02), 0.10, 1.6, 3)
	return view


static func big_file(kind: String) -> String:
	return "k24" if kind == RaceDay.K24 else "switch_v"


## The mains lead: down from the back of it, along what it stands on and into the block.
func _lead(view: DeviceView, thing: String) -> void:
	var from: Node3D = view.find_child("Cable_Power", true, false) as Node3D
	if from == null:
		return
	var to: Vector3 = mark(thing, "PowerSpot").global_position + Vector3(0, 0.05, 0)
	var a: Vector3 = from.global_position
	var line := MeshInstance3D.new()
	line.top_level = true
	line.mesh = CableRun.build_tube(CableRun.smooth_path(PackedVector3Array([a, a + from.global_basis.z.normalized() * 0.05, a.lerp(to, 0.35) + Vector3.DOWN * 0.05, Vector3(to.x, lerpf(a.y, to.y, 0.6), to.z), to]), 0.04), 0.0032, 5)
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = LEAD
	rubber.roughness = 0.7
	line.material_override = rubber
	room.add_child(line)


## The caravan and the big screen run on the generator. The clock has a car battery of its own.
func _run_the_long_leads() -> void:
	var generator: Node3D = (room.call("spot", "Generator") as Node3D).get_node("Model/Generator") as Node3D
	for i: int in LONG_LEADS.size():
		var hinge: Vector3 = (generator.find_child("Flap_Pivot_%d" % (i + 1), true, false) as Node3D).position
		(generator.find_child("Flap_%d" % (i + 1), true, false) as Node3D).transform = Transform3D(Basis.IDENTITY, hinge) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-104.0)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hinge)
		var plug: Node3D = _model("power_plug")
		(generator.find_child("Outlet_%d" % (i + 1), true, false) as Node3D).add_child(plug)
		var out_of: Node3D = plug.find_child("Cable_Out", true, false) as Node3D
		var from: Vector3 = out_of.global_position
		var thing: Node3D = models[LONG_LEADS[i][0]]
		var ends: Array = (LONG_LEADS[i][2] as Array).map(func(at: Vector3) -> Vector3: return thing.global_transform * at)
		# Straight down by its own weight, round on the grass, and up again at the other end.
		var low: Vector3 = _on_grass(from + generator.global_basis.z * 0.05)
		var bend := PackedVector3Array([from, from.lerp(low, 0.45) + generator.global_basis.z * 0.035, low + Vector3.UP * 0.03])
		for at: Vector2 in LONG_LEADS[i][1]:
			bend.append(_on_grass(Vector3(at.x, 0, at.y)))
		bend.append(_on_grass(ends[0]))
		bend.append_array(PackedVector3Array(ends.slice(1)))
		var path := CableRun.smooth_path(bend, 0.12)
		for j: int in path.size():
			path[j].y = maxf(path[j].y, _on_grass(path[j]).y)
			if j > 12 and path[j].distance_to(ends[0]) > 0.35 and path[j].y - _on_grass(path[j]).y < 0.30:
				path[j].y = _on_grass(path[j]).y
		var line := MeshInstance3D.new()
		line.name = "LongLead%d" % (i + 1)
		line.top_level = true
		line.mesh = CableRun.build_tube(path, LONG_LEAD_THICK, 6)
		line.material_override = RaceCables.coat(LONG_LEAD, 0.3, LONG_LEAD_THICK)
		room.add_child(line)


func _on_grass(at: Vector3) -> Vector3:
	return Vector3(at.x, float(room.call("height_at", at.x, at.z)) + LONG_LEAD_THICK, at.z)


## The start lamp from our window, on the pole where it hung for thirty years.
func hang_the_lamp() -> StartLampView:
	var lamp := StartLampView.new()
	lamp.name = "StartLamp"
	var body: Node3D = _model("start_lamp")
	body.name = "Model"
	lamp.add_child(body)
	mark("pole_a", "LampHang").add_child(lamp)
	lamp.set_hanging(true, true)
	return lamp
