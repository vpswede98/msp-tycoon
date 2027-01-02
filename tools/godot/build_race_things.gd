extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/race_things.tscn: a yard of gravel to look at the race day's things in, by themselves. It is not a place of
## the game, and no door leads to it. The place itself is made by tools/godot/build_track.gd.
##
##   godot --headless --path . --script res://tools/godot/build_race_things.gd
##
## Every thing that has cables has them here, laid through its own marks, so that one can see that they lead where they should.
## Looked at with tests/race_things_pictures.gd, gone over with tests/race_things_check.gd.

const SCENE := "res://game/places/race_things.tscn"
const OUTDOOR := 0.0030        ## the radius of what is on the drum
const INDOOR := 0.0026
const OUT_BLACK := Color("1f2022")

## [model, name, where, turned]
const THINGS: Array[Array] = [
	["race_caravan", "Caravan", Vector3(0, 0, -5.0), -4.0], ["race_kiosk", "Kiosk", Vector3(8.6, 0, -3.6), -24.0], ["race_horsebox", "Horsebox", Vector3(-7.6, 0, -3.8), 22.0],
	["race_finish_a", "FinishA", Vector3(-6.0, 0, 5.4), 90.0], ["race_finish_b", "FinishB", Vector3(6.6, 0, 5.4), -90.0], ["race_time_box", "TimeBox", Vector3(-7.7, 0, 4.7), 20.0],
	["race_drum", "Drum", Vector3(3.55, 0, -1.6), -34.0], ["race_plank", "Plank", Vector3(-3.0, 0, 1.0), 74.0], ["race_ramp", "Ramp", Vector3(2.4, 0, 8.0), 0.0], ["generator", "Generator", Vector3(4.6, 0, -6.6), 28.0],
]
const CAR_TURNS: Array[float] = [3.0, -4.0, 6.0, -2.0, 5.0, -7.0, 2.0, 9.0]


func _initialize() -> void:
	_begin("RaceThingsRoom")
	for group: String in ["Ground", "Things", "Devices", "Cables", "Cars", "Lights"]:
		_group(group)
	_ground()
	for entry: Array in THINGS:
		_place(_in("Things"), entry[0], entry[1], entry[2], entry[3])
	_caravan()
	_kiosk()
	_horse_box()
	_finish()
	_cars()
	_light()
	_solids()
	for thing: String in ["Caravan", "Horsebox", "Kiosk", "Bits"]:
		scene_root.set_editable_instance(_thing_at(thing), true)      # what is opened or moved inside them
	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, SCENE)
	print("BUILD_RACE_THINGS result=%d nodes=%d" % [result, _count(scene_root)])
	scene_root.free()
	quit(0 if result == OK else 1)


func _ground() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.021
	noise.fractal_octaves = 5
	var ramp := Gradient.new()
	ramp.set_color(0, Color("4d4539"))
	ramp.set_color(1, Color("938775"))
	var picture := NoiseTexture2D.new()
	picture.width = 512
	picture.height = 512
	picture.seamless = true
	picture.noise = noise
	picture.color_ramp = ramp
	var material := StandardMaterial3D.new()
	material.albedo_texture = picture
	material.roughness = 0.95
	material.uv1_scale = Vector3(38, 38, 1)
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = plane
	floor_mesh.material_override = material
	_add(_in("Ground"), floor_mesh, "Gravel")


func _thing_at(thing: String) -> Node3D:
	return _in("Things/" + thing)


## A thing on a mark of another: the marks look the way the front of what stands there does.
func _on(file: String, node_name: String, holder: Node3D, mark: String) -> Node3D:
	var node: Node3D = _place(_in("Devices"), file, node_name, Vector3.ZERO)
	node.transform = _marker(holder, mark)
	return node


## The place at a mark, from the thing's own metres to the yard's.
func _from(holder: Node3D, points: Array) -> Array:
	return points.map(func(at: Vector3) -> Vector3: return holder.transform * at)


func _seat(parent: Node, plug_name: String, device: Node3D, port: String) -> Transform3D:
	var seat: Transform3D = _marker(device, "Port_" + port)
	if _has(device, "Tab_" + port) and (seat.affine_inverse() * _marker(device, "Tab_" + port).origin).y < 0.0:
		seat.basis = seat.basis * Basis(Vector3.BACK, PI)
	return _put_plug(parent, "rj45_plug", plug_name, seat)


func _along(marks: Array, holder: Node3D) -> Array:
	return marks.map(func(mark: String) -> Vector3: return _marker(holder, mark).origin)


func _caravan() -> void:
	var here: Node3D = _in("Cables")
	var van: Node3D = _thing_at("Caravan")
	var small: Node3D = _on("switch8", "SwitchCaravan", van, "SwitchSpot")
	var laptop: Node3D = _on("laptop", "Laptop", van, "LaptopSpot")
	_on("extension_block", "BlockCaravan", van, "PowerSpot")
	# Three come in by the window that is ajar: from the hut, the finish line and the kiosk. The fourth is Micke's own.
	var ends: Array[Array] = [
		[Vector3(0.50, 0.004, 1.30), Vector3(0.2, 0.004, 2.2), Vector3(-2.6, 0.004, 2.7), Vector3(-6.0, 0.004, 1.2)],
		[Vector3(0.62, 0.004, 1.24), Vector3(0.7, 0.004, 2.6), Vector3(-1.4, 0.004, 4.6), Vector3(-3.4, 0.004, 5.4)],
		[Vector3(0.74, 0.004, 1.32), Vector3(1.6, 0.004, 2.0), Vector3(2.8, 0.004, 2.5), Vector3(3.6, 0.004, 3.1)]]
	for k: int in 3:
		var n: int = k + 1
		var a: Transform3D = _seat(here, "PlugRoad%d" % n, small, "0%d" % n)
		var way: Array = _over_the_board(van, small, a, k)
		way.append_array(_along(["CableIn_%di" % n, "CableIn_%d" % n], van))
		way.append_array(_from(van, [Vector3(0.545 + 0.055 * k, 1.10, 1.062), Vector3(0.545 + 0.055 * k, 0.45, 1.075)] + ends[k].slice(0, -1)))
		var last: Vector3 = van.transform * (ends[k][-1] as Vector3)
		_lead(here, "Road%d" % n, a, way, Transform3D(Basis.IDENTITY, last), OUTDOOR, OUT_BLACK, 0.0, 0.020)
	var port: Transform3D = _seat(here, "PlugLaptop", laptop, "01")
	var from: Transform3D = _seat(here, "PlugLaptopSwitch", small, "04")
	var over: Array = _over_the_board(van, small, from, 3)
	over.append_array(_from(van, [Vector3(0.70, 1.215, 0.960), Vector3(0.90, 1.165, 0.62), Vector3(0.93, 1.187, 0.16), Vector3(0.935, 1.1795, 0.02), Vector3(0.93, 1.1795, -0.20), Vector3(0.80, 1.183, -0.30)]))
	_lead(here, "LaptopLead", from, over, port, INDOOR, Color("4f6b45"), 0.0, 0.020)


## From the small switch over the board, which it stands across, to the window's wall.
func _over_the_board(van: Node3D, small: Node3D, from: Transform3D, lane: int) -> Array:
	var out: Vector3 = small.transform.basis.z
	var side: Vector3 = van.transform.basis.z
	var first: Vector3 = from.origin + out * (0.036 + 0.007 * (3 - lane)) - Vector3(0, 0.003, 0)
	var rail: Vector3 = _marker(van, "CableRail_%d" % (lane + 1)).origin
	var on: Vector3 = van.transform.basis.x
	return [first, first.lerp(rail, 0.45) + side * 0.02 + Vector3(0, 0.004, 0), rail, rail + on * 0.10 - Vector3(0, 0.022, 0), rail + on * 0.36 - Vector3(0, 0.100, 0)]


func _kiosk() -> void:
	var here: Node3D = _in("Cables")
	var tent: Node3D = _thing_at("Kiosk")
	var small: Node3D = _on("switch8", "SwitchKiosk", tent, "SwitchSpot")
	var card: Node3D = _on("card_machine", "CardMachine", tent, "CardSpot")
	_on("extension_block", "BlockKiosk", tent, "PowerSpot")
	_on_table("race_megaphone", "Megaphone", Vector3(3.2, 0.12, -2.1))
	var a: Transform3D = _seat(here, "PlugKiosk", small, "01")
	var up: Array = _along(["CableUp_2", "CableUp_1", "CableIn"], tent)
	_lead(here, "KioskRoad", a, [a.origin + a.basis.z * 0.05, up[0] + Vector3(0, 0.082, 0) + tent.transform.basis.x * 0.03, up[0], up[1] + Vector3(0, 0.10, 0), up[1] + tent.transform.basis * Vector3(0.03, 0, -0.14), up[1].lerp(up[2], 0.5), up[2],
			tent.transform * Vector3(-1.4, 0.004, -1.7), tent.transform * Vector3(-2.6, 0.004, -1.9)], Transform3D(Basis.IDENTITY, tent.transform * Vector3(-3.8, 0.004, -1.2)), OUTDOOR, OUT_BLACK, 0.0, 0.020)
	var b: Transform3D = _seat(here, "PlugCard", card, "01")
	var c: Transform3D = _seat(here, "PlugCardSwitch", small, "03")
	_lead(here, "CardLead", b, _from(tent, [Vector3(-0.24, 0.920, 0.785), Vector3(-0.60, 0.919, 0.80), Vector3(-1.10, 0.919, 0.78), Vector3(-1.245, 0.919, 0.68), Vector3(-1.250, 0.919, 0.50), Vector3(-1.185, 0.919, 0.445)]), c, INDOOR, Color("b9b2a0"), 0.9165, 0.020)


## What lies on the ground on its side, or on a crate.
func _on_table(file: String, node_name: String, at: Vector3) -> void:
	_place(_in("Devices"), file, node_name, at, 40.0, Vector3(0, 0, 84))


func _horse_box() -> void:
	var here: Node3D = _in("Cables")
	var box: Node3D = _thing_at("Horsebox")
	var pc: Node3D = _on("school_pc_a", "SheetPc", box, "ComputerSpot")
	_on("extension_block", "BlockHorsebox", box, "PowerSpot")
	var port: String = "01" if _has(pc, "Port_01") else ""
	if port == "":
		push_error("No socket on the computer in the horse box")
		return
	var a: Transform3D = _seat(here, "PlugSheet", pc, port)
	var out: Array = _along(["CableIn"], box)
	_lead(here, "SheetRoad", a, [a.origin + a.basis.z * 0.05 - Vector3(0, 0.02, 0)] + _from(box, [Vector3(0.72, 0.470, -1.00)]) + out + _from(box, [Vector3(0.905, 0.40, -0.98), Vector3(0.93, 0.08, -1.00), Vector3(1.15, 0.004, -1.0), Vector3(2.4, 0.004, 0.3)]),
			Transform3D(Basis.IDENTITY, box.transform * Vector3(4.4, 0.004, 0.9)), OUTDOOR, OUT_BLACK, 0.0, 0.020)


func _finish() -> void:
	var here: Node3D = _in("Cables")
	var bench: Node3D = _thing_at("TimeBox")
	var small: Node3D = _on("switch8", "SwitchFinish", bench, "SwitchSpot")
	var lamp: Node3D = _on("start_lamp", "StartLamp", _thing_at("FinishA"), "LampHang")
	lamp.set_meta("hangs", true)
	var a: Transform3D = _seat(here, "PlugBox", bench, "01")
	var b: Transform3D = _seat(here, "PlugBoxSwitch", small, "01")
	_lead(here, "BoxLead", a, _from(bench, [Vector3(-0.335, 0.812, -0.222), Vector3(-0.02, 0.806, -0.215), Vector3(0.12, 0.806, -0.02), Vector3(0.18, 0.806, 0.12)]), b, INDOOR, Color("4f6b45"), 0.803, 0.020)
	# The eye's own wire, from the foot of the pole up the back of the bench.
	var sensor: Transform3D = _marker(bench, "Cable_Sensor")
	var pole: Vector3 = _marker(_thing_at("FinishA"), "LeadOut").origin
	_lead(here, "EyeLead", sensor, _from(bench, [Vector3(-0.262, 0.815, -0.262), Vector3(-0.262, 0.60, -0.285), Vector3(-0.255, 0.06, -0.31), Vector3(-0.14, 0.004, -0.22), Vector3(-0.10, 0.004, 0.10), Vector3(0.05, 0.004, 0.50), Vector3(0.75, 0.004, 0.80)]), Transform3D(Basis.IDENTITY, pole), 0.0026, OUT_BLACK, 0.0, 0.0)
	# The road to the caravan ends here, and is what lies along the plank and through the ramp.
	var c: Transform3D = _seat(here, "PlugFinishRoad", small, "02")
	_lead(here, "FinishRoad", c, _from(bench, [Vector3(0.34, 0.8065, 0.10), Vector3(0.44, 0.8065, 0.06), Vector3(0.535, 0.808, 0.02), Vector3(0.560, 0.70, 0.01), Vector3(0.565, 0.10, 0.0), Vector3(0.60, 0.004, -0.08), Vector3(0.70, 0.004, -0.6)]) + [Vector3(-6.4, 0.004, 2.9)], Transform3D(Basis.IDENTITY, Vector3(-5.6, 0.004, 1.9)), OUTDOOR, OUT_BLACK, 0.0, 0.020)
	var plank: Node3D = _thing_at("Plank")
	var on: Array = _along(["Cable_A", "Cable_B"], plank)
	var way: Vector3 = plank.transform.basis.z
	_lead(here, "PlankRoad", Transform3D(Basis.IDENTITY, on[0] + way * 1.2 - Vector3(0, on[0].y - 0.004, 0)), [on[0] + way * 0.45 - Vector3(0, on[0].y - 0.006, 0), on[0] + way * 0.10 - Vector3(0, 0.022, 0), on[0], (on[0] as Vector3).lerp(on[1], 0.5), on[1], on[1] - way * 0.10 - Vector3(0, 0.022, 0), on[1] - way * 0.45 - Vector3(0, on[1].y - 0.006, 0)],
			Transform3D(Basis.IDENTITY, on[1] - way * 1.2 - Vector3(0, on[1].y - 0.004, 0)), OUTDOOR, OUT_BLACK, 0.0, 0.0)
	var under: Array = _along(["Cable_A", "Cable_C", "Cable_B"], _thing_at("Ramp"))
	_lead(here, "RampRoad", Transform3D(Basis.IDENTITY, under[0] + Vector3(-1.6, -0.002, -0.7)), under, Transform3D(Basis.IDENTITY, under[2] + Vector3(1.6, -0.002, 0.5)), OUTDOOR, OUT_BLACK, 0.0, 0.0)
	var drum: Node3D = _thing_at("Drum")
	var leaves: Transform3D = _marker(drum, "Cable_Out")
	_lead(here, "DrumRoad", Transform3D(Basis.IDENTITY, leaves.origin), [leaves.origin + drum.transform.basis * Vector3(0.01, -0.048, 0.20), leaves.origin + drum.transform.basis * Vector3(0.20, -0.051, 1.1)], Transform3D(Basis.IDENTITY, leaves.origin + drum.transform.basis * Vector3(-0.2, -0.051, 2.2)), OUTDOOR, OUT_BLACK, 0.0, 0.0)


func _cars() -> void:
	for k: int in 8:
		var car := RaceCar.new()
		car.number = k + 1
		car.mud = [0.35, 0.55, 0.25, 0.62, 0.30, 0.42, 0.50, 0.28][k]
		car.driven = k % 3 != 1
		# As they were parked: nobody has measured.
		car.position = Vector3(-9.3 + 2.62 * k + 0.12 * sin(k * 2.3), 0, 13.6 + 0.35 * sin(k * 1.7))
		car.rotation_degrees.y = 180.0 + CAR_TURNS[k]
		_add(_in("Cars"), car, "Car%d" % (k + 1))
	var bits: Node3D = _place(_in("Things"), "race_bits", "Bits", Vector3(2.3, 0, -1.9), 12.0)
	(bits.find_child("Can", true, false) as Node3D).position = Vector3(1.9, 0, -4.1)
	(bits.find_child("Chair", true, false) as Node3D).position = Vector3(-0.9, 0, 0.3)
	(bits.find_child("Chair", true, false) as Node3D).rotation_degrees.y = 24.0


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff0d8")
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	_add(_in("Lights"), sun, "Sun")
	sun.look_at_from_position(Vector3(-5, 6, 7), Vector3.ZERO, Vector3.UP)


func _solids() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	for entry: Array in THINGS:
		if entry[0] == "generator":
			_solid(solid, "Generator", Vector3(1.05, 0.9, 0.64), (_thing_at("Generator").transform * Vector3(-0.1, 0.45, 0)), entry[3])
			continue
		for box: CollisionShape3D in RaceThings.add_solids(solid, _thing_at(entry[1]), entry[0], _thing_at(entry[1]).transform):
			box.owner = scene_root
	for door: String in ["Door", "DoorSide"]:
		for box: Node in solid.get_children():
			if str(box.name).ends_with("_" + door):
				(box as CollisionShape3D).disabled = true
	RaceThings.set_open(_thing_at("Caravan"), "Door", 1.0)
	RaceThings.set_open(_thing_at("Horsebox"), "DoorSide", 1.0)
	RaceThings.set_open(_thing_at("Caravan"), "Window", 1.0)
	RaceThings.set_open(_thing_at("Kiosk"), "TinLid", 0.9)
