extends SceneTree
## No cable at the dentist's or at the sawmill goes through a case, whichever two sockets it is put in and whatever stands on the
## shelf. Every pair that can be chosen is laid, and followed bit by bit through the real models.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/cable_round.gd [-- part=cupboard|reception|office|post|saw show=20]
##
## office, post and saw are at the sawmill. There the black cable and the fibre come out of the wall, and are laid to every socket as well.
##
## It looks at the pictures of things and asks nothing of the way cables are laid out.

const SCENE := "res://game/places/clinic.tscn"
const MILL := "res://game/places/sawmill.tscn"
## What can stand in the post box: its device.
const IN_THE_POST: PackedStringArray = ["m_half", "m_new", "m_r5"]
const ATTIC_UP := 0.049
const SHIFTS: Array[Vector3] = [Vector3.ZERO, Vector3(0, 0.0018, 0), Vector3(0, -0.0018, 0), Vector3(0.0018, 0, 0), Vector3(-0.0018, 0, 0), Vector3(0, 0, 0.0018), Vector3(0, 0, -0.0018)]
## What can stand on the shelf: [name, what is swapped for the newer model, what stands on top, how much higher the
## router from the attic is].
const SHELVES: Array[Array] = [
	["as it was found", [], [], 0.0],
	["both new ones on top", [], ["k_s24v", "k_r8"], 0.0],
	["both changed", ["k_switch", "k_router"], [], 0.0],
	["the attic's on top of ours", [], ["k_r5"], 0.0],
	["everything", [], ["k_s24v", "k_r8", "k_r5"], ATTIC_UP],
	["changed, and the attic's on top", ["k_switch", "k_router"], ["k_r5"], 0.007],
]
const FINE := Transform3D(Basis(Vector3(1000, 0, 0), Vector3(0, 1000, 0), Vector3(0, 0, 1000)), Vector3.ZERO)
const NEWER: Dictionary[String, String] = {"k_switch": "s24v", "k_router": "r8"}

var _args: Dictionary[String, String] = {}
var _room: Node3D
var _devices: Dictionary[String, DeviceView] = {}
var _cable: CableView
var _shapes: Dictionary[Mesh, TriangleMesh] = {}
var _failed: int = 0
var _laid: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	var at_the_mill: bool = _args.get("part", "") in ["office", "post", "saw"]
	_room = (load(MILL if at_the_mill else SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(_room)
	await process_frame
	CableMath.surfaces.assign(_room.get_meta("cable_surfaces", []) as Array)
	CableMath.holes.assign(_room.get_meta("cable_holes", []) as Array)
	CableMath.gates.assign(_room.get_meta("cable_gates", []) as Array)
	for node: Node in get_nodes_in_group("device"):
		_devices[(node as DeviceView).device_id] = node as DeviceView
	_cable = CableView.new()
	root.add_child(_cable)
	_cable.set_process(false)
	if _args.get("part", "cupboard") == "cupboard":
		var attic: float = _devices["k_r5"].position.y
		for shelf: Array in SHELVES:
			for id: String in NEWER:
				_devices[id].show_model(NEWER[id] if (shelf[1] as Array).has(id) else "")
			for id: String in ["k_s24v", "k_r8", "k_r5"]:
				_devices[id].visible = (shelf[2] as Array).has(id)
			_devices["k_r5"].position.y = attic + float(shelf[3])
			var sockets: Array[String] = _sockets(["k_switch", "k_router", "k_fibre"] + (shelf[2] as Array))
			for port: String in ["c1", "c2", "c3", "c4", "c5"]:
				sockets.append("k_panel/" + port)
			_every_pair("the shelf, " + str(shelf[0]), sockets, _models(["k_switch", "k_router", "k_fibre", "k_panel", "k_s24v", "k_r8", "k_r5"]))
	if _args.get("part", "reception") == "reception":
		var here: Array[String] = _sockets(["k_desk", "k_air", "k_rec", "k_card"])
		here.append_array(["k_panel/r3", "k_panel/r4", "k_panel/r5"] as Array[String])
		_every_pair("the reception", here, _models(["k_desk", "k_air"]))
	match _args.get("part", ""):
		"office":
			for with_fibre: bool in [false, true]:
				_devices["m_fo"].visible = with_fibre
				var here: Array[String] = _sockets(["m_router", "m_office", "m_fibre"])
				if with_fibre:
					here.append("m_fo/lan")
					_from_the_wall("the fibre in the office", "FibreOffice", ["m_fo/fibre"] as Array[String], _models(["m_fo", "m_router", "m_office", "m_fibre"]) + _of("Office/WallBox"), true)
				var things: Array[MeshInstance3D] = _models(["m_router", "m_office", "m_fibre", "m_fo"]) + _of("Office/WallBox")
				_every_pair("the sawmill's office", here + (["m_pc/eth0"] as Array[String]), things)
				_from_the_wall("the black cable in the office", "YardOffice", here + (["m_pc/eth0"] as Array[String]), things)
		"post":
			for id: String in IN_THE_POST:
				_devices[id].visible = true
				_every_pair("the post box with " + id, _sockets([id]), _models([id]))
				for half: String in ["YardShedOffice", "YardShedSaw"]:
					_from_the_wall("the half %s to %s" % [half, id], half, _sockets([id]), _models([id]))
				_devices[id].visible = false
		"saw":
			_devices["m_fs"].visible = true
			_every_pair("the saw house", ["m_fs/lan", "m_saw/eth0"] as Array[String], _models(["m_fs", "m_saw"]))
			_from_the_wall("the black cable in the saw house", "YardSaw", ["m_fs/lan", "m_saw/eth0"] as Array[String], _models(["m_fs", "m_saw"]))
			_from_the_wall("the fibre in the saw house", "FibreSaw", ["m_fs/fibre"] as Array[String], _models(["m_fs", "m_saw"]), true)
	print("CABLE_ROUND laid=%d failed=%d" % [_laid, _failed])
	quit(1 if _failed > 0 or _laid == 0 else 0)


func _sockets(ids: Array) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids:
		for port: String in _devices[id].port_names:
			out.append(id + "/" + port)
	return out


## The shapes of something else in the room.
func _of(path: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	out.assign(_room.get_node(path).find_children("*", "MeshInstance3D", true, false))
	return out


## The shapes that are seen of these devices.
func _models(ids: Array) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for id: String in ids:
		for node: Node in _devices[id].find_children("*", "MeshInstance3D", true, false):
			var part := node as MeshInstance3D
			var box: AABB = part.mesh.get_aabb() if part.mesh != null else AABB()
			# Lamps and labels lie on the case.
			if part.is_visible_in_tree() and box.get_longest_axis_size() > 0.05 and part.mesh is ArrayMesh:
				out.append(part)
	return out


func _every_pair(where: String, sockets: Array[String], models: Array[MeshInstance3D]) -> void:
	# The way cables are laid may know nothing of cases.
	var math: GDScript = load("res://game/cables/cable_math.gd") as GDScript
	if math.get_script_method_list().any(func(method: Dictionary) -> bool: return str(method["name"]) == "set_cases"):
		math.call("set_cases", math.call("cases_in", _room))
	if math.get_script_method_list().any(func(method: Dictionary) -> bool: return str(method["name"]) == "look_round"):
		math.call("look_round", _room)
	var through: Dictionary[String, PackedStringArray] = {}
	var bad: int = 0
	var laid: int = 0
	for i: int in sockets.size():
		for j: int in range(i + 1, sockets.size()):
			laid += 1
			var hit: String = _goes_through(sockets[i], sockets[j], models)
			if hit != "":
				bad += 1
				var key: String = "%s to %s, through %s" % [sockets[i].get_slice("/", 0), sockets[j].get_slice("/", 0), hit]
				if not through.has(key):
					through[key] = PackedStringArray()
				through[key].append("%s-%s" % [sockets[i].get_slice("/", 1), sockets[j].get_slice("/", 1)])
	print("%s  %s: %d cables, %d go through something" % ["ok  " if bad == 0 else "FAIL", where, laid, bad])
	for key: String in through:
		print("        %s: %d  (%s)" % [key, through[key].size(), ", ".join(through[key].slice(0, int(_args.get("show", "6"))))])
	_failed += bad
	_laid += laid


## A cable that comes out of the wall at a marker of the room, to each of these sockets.
func _from_the_wall(where: String, marker: String, sockets: Array[String], models: Array[MeshInstance3D], is_fibre: bool = false) -> void:
	CableMath.look_round(_room)
	_cable.use_plug(MillPlay.FIBRE_PLUG if is_fibre else CableView.PLUG_SCENE)
	_cable.radius = MillPlay.FIBRE_RADIUS if is_fibre else MillPlay.YARD_RADIUS
	var bad := PackedStringArray()
	for port: String in sockets:
		_cable.seat(0, _devices[port.get_slice("/", 0)].mouth(port.get_slice("/", 1)), false)
		_cable.run_out_of(1, (_room.get_node("Places/" + marker) as Node3D).global_transform)
		var hit: String = _follow(models)
		if hit != "":
			bad.append("%s, through %s" % [port, hit])
	print("%s  %s: %d cables, %d go through something  %s" % ["ok  " if bad.is_empty() else "FAIL", where, sockets.size(), bad.size(), "; ".join(bad)])
	_failed += bad.size()
	_laid += sockets.size()
	_cable.use_plug(CableView.PLUG_SCENE)
	_cable.radius = CableView.RADIUS


func _goes_through(a: String, b: String, models: Array[MeshInstance3D]) -> String:
	_cable.seat(0, _devices[a.get_slice("/", 0)].mouth(a.get_slice("/", 1)), false)
	_cable.seat(1, _devices[b.get_slice("/", 0)].mouth(b.get_slice("/", 1)), false)
	return _follow(models)


func _follow(models: Array[MeshInstance3D]) -> String:
	# Hanging still, and as it is the moment it is let go.
	for slack: float in [0.16, 0.02]:
		_cable.set("_slack", slack)
		_cable.set("_slack_goal", slack)
		_cable.set("_slack_speed", 0.0)
		_cable.set("_dirty", true)
		_cable._process(0.0)
		var path: PackedVector3Array = CableRun.smooth_path(_cable.path(), 0.02)
		for model: MeshInstance3D in models:
			if not _shapes.has(model.mesh):
				# In millimetres, because small triangles are not hit in metres: see tests/cable_follow.gd.
				_shapes[model.mesh] = TriangleMesh.new()
				_shapes[model.mesh].create_from_faces(FINE * model.mesh.get_faces())
			var inside: Transform3D = model.global_transform.affine_inverse()
			var box: AABB = model.mesh.get_aabb().grow(0.003)
			for i: int in path.size() - 1:
				if not box.intersects_segment(inside * path[i], inside * path[i + 1]):
					continue
				for shift: Vector3 in SHIFTS:
					if not _shapes[model.mesh].intersect_segment(FINE * inside * (path[i] + shift), FINE * inside * (path[i + 1] + shift)).is_empty():
						return "%s at %.3v" % [model.name, path[i]] if _args.has("at") else str(model.name)
	return ""
