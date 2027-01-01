extends RefCounted
## The places that tests/cable_clear.gd goes through: which scene, which part of it, in which states a player can see it, and
## between which sockets a cable can be laid there.

const MILL := "res://game/places/sawmill.tscn"
## The place a room belongs to, where they are not called the same.
const PLACE_OF: Dictionary[String, String] = {
	"saw": "mill", "hut": "mill", "post": "mill", "hall": "mill", "yard": "mill", "barn": "mill", "cupboard": "clinic", "treatment": "clinic", "bedroom": "garage",
}
const SCENES: Dictionary[String, String] = {
	"saw": MILL, "hut": MILL, "post": MILL, "hall": MILL, "yard": MILL, "barn": MILL, "clinic": "res://game/places/clinic.tscn", "cupboard": "res://game/places/clinic.tscn",
	"treatment": "res://game/places/clinic.tscn", "office": "res://game/places/office.tscn", "garage": "res://game/garage/garage.tscn", "bedroom": "res://game/places/bedroom.tscn", "school": "res://game/places/school.tscn",
	"roof": "res://game/places/roof.tscn", "sippbacken": "res://game/places/sippbacken.tscn", "barometerboden": "res://game/places/barometerboden.tscn",
	"finish": "res://game/places/track.tscn",
	"track": "res://game/places/track.tscn", "race_things": "res://game/places/race_things.tscn",
}
const REGIONS: Dictionary[String, AABB] = {
	"finish": AABB(Vector3(-1.2, -1.5, -22.0), Vector3(4.6, 4.2, 15.6)),
	"track": AABB(Vector3(-59.15, 3.2, 23.8), Vector3(6.32, 2.6, 4.35)),
	"saw": AABB(Vector3(34.7, -0.2, -49.45), Vector3(3.0, 3.2, 2.7)), "hut": AABB(Vector3(-1.75, -0.2, -3.05), Vector3(6.8, 2.7, 3.3)),
	"clinic": AABB(Vector3(-2.7, -0.2, -0.05), Vector3(5.4, 3.0, 4.6)), "cupboard": AABB(Vector3(0.80, -0.2, -3.75), Vector3(1.9, 3.0, 1.4)),
	"treatment": AABB(Vector3(-2.7, -0.2, -4.0), Vector3(3.49, 3.0, 3.9)),
	"post": AABB(Vector3(12.6, -0.8, -19.3), Vector3(1.5, 3.6, 2.4)), "barn": AABB(Vector3(14.0, -0.8, -22.2), Vector3(16.0, 6.0, 8.4)), "hall": AABB(Vector3(8.4, -1.0, -57.2), Vector3(26.3, 5.5, 10.6)),
}
## What stands round the yard, and is followed as a room of its own.
const YARD_HOUSES: Array[String] = ["hut", "saw", "post", "hall", "barn"]

var region := AABB()
var _lead: Node3D = null

## What can stand on the shelf at the dentist's: [name, what is swapped for the newer model, what stands on top, how much higher the
## router from the attic is].
const SHELVES: Array[Array] = [
	["as it was found", [], [], 0.0], ["both new ones on top", [], ["k_s24v", "k_r8"], 0.0], ["both changed", ["k_switch", "k_router"], [], 0.0],
	["the attic's on top of ours", [], ["k_r5"], 0.0], ["everything", [], ["k_s24v", "k_r8", "k_r5"], 0.049],
	["changed, and the attic's on top", ["k_switch", "k_router"], ["k_r5"], 0.007],
]

var _attic: float = 0.0
var _which: String = ""
var _room: Node3D
var _devices: Dictionary[String, DeviceView] = {}


func open(which: String, root: Node) -> Node3D:
	_which = which
	region = REGIONS.get(which, AABB())
	_room = (load(SCENES[which]) as PackedScene).instantiate() as Node3D
	if which == "garage":
		_room.set_script(null)
	root.add_child(_room)
	for node: Node in _room.find_children("*", "Node3D", true, false):
		if node is DeviceView:
			_devices[(node as DeviceView).device_id] = node as DeviceView
	return _room


func is_here(path: PackedVector3Array) -> bool:
	# The yard has the cables that go from one house to another. One that never leaves a house is followed with that house.
	if _which == "yard":
		return not YARD_HOUSES.any(func(house: String) -> bool: return _is_inside(path, REGIONS[house]))
	return not region.has_volume() or region.has_point(path[0]) or region.has_point(path[path.size() - 1])


## All of it, not only its ends: a cable that goes out and in again is still the yard's.
func _is_inside(path: PackedVector3Array, house: AABB) -> bool:
	return Array(path).all(func(at: Vector3) -> bool: return house.has_point(at))


func _show(paths: Array, on: bool = true) -> void:
	for path: String in paths:
		var node: Node = _room.get_node(path)
		if node is Node3D:
			(node as Node3D).visible = on


## The converters are screwed up where the player wants them: every wall of that house, from one end to the other and from low
## to high, where the game allows it.
func _wherever(side: String, node: String) -> Array[Array]:
	var out: Array[Array] = []
	var walls: Dictionary = MillGlass.facts_of()["walls"]
	for id: String in walls:
		var wall: Dictionary = walls[id]
		if str(wall["side"]) != side:
			continue
		for i: int in 8:
			for up: int in [int(wall["low"]), 1100, 1500, int(wall["high"])]:
				var along: int = roundi(lerpf(40.0, float(wall["long"]) - 40.0, float(i) / 7.0))
				if MillGlass.why_not_there(id, along, up) == "":
					out.append(["the box on %s at %d, %d high" % [id, along, up], _box_up.bind(node, wall, along, up)])
	return out


func _box_up(node: String, wall: Dictionary, along: int, up: int) -> void:
	_show([node])
	(_room.get_node(node) as Node3D).global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(wall["turn"]))),
			Vector3(int(wall["x"]) + int(wall["dx"]) * along, up, int(wall["z"]) + int(wall["dz"]) * along) * 0.001)
	_lead_to(_room.get_node(node) as Node3D, str(MillGlass.facts_of()["walls"].find_key(wall)), along, up)


## The converter's own power lead, as the game hangs it.
func _lead_to(box: Node3D, wall: String, along: int, up: int) -> void:
	if _lead != null:
		_lead.free()
	_lead = Node3D.new()
	_lead.name = "ConverterLead"
	_room.add_child(_lead)
	MillGlassPlay.hang_lead(_lead, box, MillGlass.facts_of()["sockets"][MillGlass.socket_for(wall, along, up)])


## [what it is called, what makes the room so]
func states() -> Array[Array]:
	match _which:
		"saw":
			return [["as it was", func() -> void: _show(["SawHouse/FibreSaw"], false)], ["with the fibre", func() -> void: _show(["SawHouse/FibreSaw"])]] + _wherever("saw", "SawHouse/FibreSaw")
		"hut":
			return [["as it was", func() -> void: _show(["Office/FibreOffice"], false)], ["with the fibre", func() -> void: _show(["Office/FibreOffice"])]] + _wherever("office", "Office/FibreOffice")
		"post":
			var out: Array[Array] = [["as it was", _at_the_post.bind("")]]
			for id: String in ["m_half", "m_new", "m_r5"]:
				out.append(["cut, with " + id, _at_the_post.bind(id)])
			return out
		"cupboard":
			var out: Array[Array] = []
			for shelf: Array in SHELVES:
				out.append([shelf[0], _on_the_shelf.bind(shelf)])
			return out
		"office":
			var out: Array[Array] = [["before the desk", func() -> void: _room.call("set_desk", ""); _room.call("set_furniture", false); _room.call("set_hood", false)]]
			for place: String in ["window", "mirrors", "sink"]:
				out.append(["desk at the " + place, _in_the_office.bind(place, "", false)])
			out.append(["desk at the window, R8, the hood on", _in_the_office.bind("window", "r8", true)])
			return out
		"garage":
			return [["the first evening", _in_the_garage.bind([], "", "")],
				["on line", _in_the_garage.bind(["Firm/FibreBox", "Firm/Router5", "Firm/Switch8"], "", "")],
				["the server on its tyres", _in_the_garage.bind(["Firm/FibreBox", "Firm/Router5", "Firm/Switch8", "Firm/Server", "Firm/ExtensionLead", "Firm/ExtensionLead/ServerCord", "Firm/Laptop"], "level", "")],
				["the server on its tyres, new boxes", _in_the_garage.bind(["Firm/FibreBox", "Firm/Router5", "Firm/Switch8", "Firm/Server", "Firm/ExtensionLead", "Firm/ExtensionLead/ServerCord", "Firm/Laptop"], "level", "new")],
				["the server on the shelf, new boxes", _in_the_garage.bind(["Firm/FibreBox", "Firm/Router5", "Firm/Switch8", "Firm/Server", "Firm/ExtensionLead", "Firm/ExtensionLead/ServerCordShelf", "Firm/WallShelf"], "shelf", "new")],
				["the night, the lead not in the generator", _in_the_night.bind(0)],
				["the night, the lead in the first outlet", _in_the_night.bind(1)],
				["the night, the lead in the second outlet", _in_the_night.bind(2)]]
		"school":
			return [["the lesson", func() -> void: _room.call("set_time", "morning")], ["the evening", func() -> void: _room.call("set_time", "evening")], ["new boxes", _new_at_the_school]]
		"roof":
			return [["the dish on its bands", _on_the_roof.bind(0.0, 0.0)], ["turned all the way out", _on_the_roof.bind(60.0, -8.0)], ["and all the way in", _on_the_roof.bind(-60.0, 8.0)]]
		"sippbacken":
			return [["the nineteenth", func() -> void: pass], ["the twenty-eighth, before anything is moved", func() -> void: _show(["LiftRoom/Later", "DayRoom/Later"])]]
		"barometerboden":
			return [["as it is", func() -> void: pass], ["the computer gone", func() -> void: _room.call("set_computer", false); _room.call("set_leaf", false, true)], ["the tall clock in place", func() -> void: _room.call("set_tall_clock", "in_place")]]
	return [["as it is", func() -> void: pass]]


func _on_the_roof(side: float, up: float) -> void:
	_room.call("set_holder", 3, true)
	_room.call("set_cable", true)
	_room.call("set_aim", side, up)


func _at_the_post(id: String) -> void:
	_room.call("set_cut", id != "")
	_room.call("set_half_way", id)
	for each: String in ["m_half", "m_new", "m_r5"]:
		_devices[each].visible = each == id


func _new_at_the_school() -> void:
	for pair: Array in [["s_switch", "s24v"], ["s_box", "r8"]]:
		_devices[pair[0]].show_model(pair[1])
	for id: String in ["s_s24v", "s_r8", "s_r5"]:
		_devices[id].visible = true


func _on_the_shelf(shelf: Array) -> void:
	if _attic == 0.0:
		_attic = _devices["k_r5"].position.y
	for id: String in ["k_switch", "k_router"]:
		_devices[id].show_model({"k_switch": "s24v", "k_router": "r8"}[id] if (shelf[1] as Array).has(id) else "")
	for id: String in ["k_s24v", "k_r8", "k_r5"]:
		_devices[id].visible = (shelf[2] as Array).has(id)
	_devices["k_r5"].position.y = _attic + float(shelf[3])


func _in_the_office(place: String, router: String, hood: bool) -> void:
	_room.call("set_desk", place)
	_room.call("set_furniture", true)
	_room.call("set_router", router)
	_room.call("set_hood", hood)


const LATER: Array[String] = ["Firm/FibreBox", "Firm/Router5", "Firm/Switch8", "Firm/Server", "Firm/ExtensionLead", "Firm/ExtensionLead/ServerCord", "Firm/ExtensionLead/ServerCordShelf", "Firm/Laptop", "Firm/WallShelf", "Generator", "GeneratorLead"]


## The night without power, with everything the firm has, and the generator's lead as far as `outlet`.
func _in_the_night(outlet: int) -> void:
	_in_the_garage(["Firm/FibreBox", "Firm/Router5", "Firm/Switch8", "Firm/Server", "Firm/ExtensionLead", "Firm/ExtensionLead/ServerCordShelf", "Firm/WallShelf", "Generator", "GeneratorLead"], "shelf", "new")
	_show(["Room/GarageDoor", "Room/DoorBacking"], false)  # the door is up all that night
	for i: int in 3:
		_show(["GeneratorLead/End_%d" % i], i == outlet)


func _in_the_garage(there: Array, server: String, boxes: String) -> void:
	_show(LATER, false)
	_show(["Room/GarageDoor", "Room/DoorBacking"])
	_show(there)
	if server != "":
		var mark: String = "Firm/ServerLevel" if server == "level" else "Firm/WallShelf/ServerOnShelf"
		(_room.get_node("Firm/Server") as Node3D).global_transform = (_room.get_node(mark) as Node3D).global_transform
		_show(["Family/TyreStack"], server == "level")
	CableMath.drops.clear()
	if server == "shelf":
		_room.get_node("Firm/Server").call("_cable_goes_behind")
	_devices["switch"].show_model("s24v" if boxes == "new" else "")
	_devices["router5"].show_model("r8" if boxes == "new" else "")


func before_laying() -> void:
	pass


func _mouth(port: String) -> Transform3D:
	return _devices[port.get_slice("/", 0)].mouth(port.get_slice("/", 1))


func _case_of(port: String) -> Node:
	var model: Node = _devices[port.get_slice("/", 0)]
	for node: Node in model.find_children("Port_*", "Node3D", true, false):
		if (node as Node3D).global_position.distance_to(_mouth(port).origin) < 0.02:
			while node != null and not node.scene_file_path.ends_with(".glb"):
				node = node.get_parent()
			return node
	return model


func _ports(ids: Array) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids:
		if _devices[id].is_visible_in_tree():
			for port: String in _devices[id].port_names:
				if not port.begins_with("fibre"):
					out.append(id + "/" + port)
	return out


func _pair(a: String, b: String) -> Dictionary:
	return {"name": "%s-%s" % [a, b], "kind": "%s to %s" % [a.get_slice("/", 0), b.get_slice("/", 0)], "ends": [_mouth(a), _mouth(b)], "in": [_case_of(a), _case_of(b)], "bare": -1}


func _pairs(ports: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in ports.size():
		for j: int in range(i + 1, ports.size()):
			out.append(_pair(ports[i], ports[j]))
	return out


func _some(ids: Array, more: Array[String]) -> Array[String]:
	var out: Array[String] = _ports(ids)
	out.append_array(more)
	return out


## Out of the wall at a marker, to each of these sockets and to where its plug hangs loose.
func _from(mark: String, loose: String, ports: Array[String], is_glass: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var from: Transform3D = (_room.get_node("Places/" + mark) as Node3D).global_transform
	var how: Dictionary = {"bare": 1, "falls": is_glass, "radius": MillPlay.FIBRE_RADIUS if is_glass else MillPlay.YARD_RADIUS, "plug": MillPlay.FIBRE_PLUG if is_glass else CableView.PLUG_SCENE}
	for port: String in ports:
		var way: Dictionary = {"name": port, "kind": "%s to %s" % [mark, port.get_slice("/", 0)], "ends": [_mouth(port), from], "in": [_case_of(port), null]}
		way.merge(how)
		out.append(way)
	var hangs: Dictionary = {"name": "loose", "kind": mark + " with its plug loose", "ends": [(_room.get_node("Places/" + loose) as Node3D).global_transform, from], "in": [null, null]}
	hangs.merge(how)
	out.append(hangs)
	return out


## Every way a cable can go in the state the room is in now.
func ways() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match _which:
		"saw":
			var here: Array[String] = _ports(["m_fs", "m_saw"])
			out = _pairs(here) + _from("YardSaw", "LooseSaw", here)
			if _devices["m_fs"].is_visible_in_tree():
				out += _from("FibreSaw", "LooseFibreSaw", ["m_fs/fibre"], true)
		"hut":
			var here: Array[String] = _ports(["m_router", "m_office", "m_fibre", "m_fo", "m_pc"])
			out = _pairs(here) + _from("YardOffice", "LooseOffice", here)
			if _devices["m_fo"].is_visible_in_tree():
				out += _from("FibreOffice", "LooseFibreOffice", ["m_fo/fibre"], true)
		"post":
			var here: Array[String] = _ports(["m_half", "m_new", "m_r5"])
			out = _pairs(here)
			if not here.is_empty():
				out += _from("YardShedOffice", "LooseShedOffice", here) + _from("YardShedSaw", "LooseShedSaw", here)
		"cupboard":
			out = _pairs(_some(["k_switch", "k_router", "k_fibre", "k_s24v", "k_r8", "k_r5"], ["k_panel/c1", "k_panel/c2", "k_panel/c3", "k_panel/c4", "k_panel/c5"]))
		"clinic":
			out = _pairs(_some(["k_desk", "k_air", "k_rec", "k_card"], ["k_panel/r3", "k_panel/r4", "k_panel/r5"]))
		"treatment":
			out = _pairs(_some(["k_treat", "k_xray"], ["k_panel/r1", "k_panel/r2"]))
		"office":
			out = _pairs(_ports(["o_fibre", "o_router", "o_pc"]))
		"track":
			for port: String in _ports(["race_box"]):
				if not port.ends_with("wan"):
					out.append({"name": port, "kind": "the hole to the shelf", "ends": [_mouth(port), (_room.get_node("Places/HutHoleIn") as Node3D).global_transform], "in": [_case_of(port), null], "bare": 1, "radius": MillPlay.YARD_RADIUS, "plug": CableView.PLUG_SCENE})
		"school":
			var boxes: Array[String] = _ports(["s_switch", "s_box", "s_fibre", "s_s24v", "s_r8", "s_r5"])
			for port: String in _devices["s_panel"].port_names:
				if port.begins_with("c"):
					for other: String in boxes:
						out.append(_pair(port if "/" in port else "s_panel/" + port, other))
			for i: int in boxes.size():
				for j: int in range(i + 1, boxes.size()):
					if boxes[i].get_slice("/", 0) != boxes[j].get_slice("/", 0) and not boxes[j].begins_with("s_s24v"):
						out.append(_pair(boxes[i], boxes[j]))
			for id: String in _devices:
				if id.begins_with("s_pc"):
					for port: String in _devices["s_panel"].port_names:
						if port.begins_with("r") and _mouth(id + "/eth0").origin.distance_to(_mouth("s_panel/" + port).origin) < 3.0:
							out.append(_pair(id + "/eth0", "s_panel/" + port))
		"garage":
			out = _pairs(_ports(["pc1", "pc2", "switch", "router", "fibre", "router5", "switch8", "server", "laptop"]))
	return out
