class_name RaceCables
extends Node3D
## The cables that lie over the gravel pit, as the host has them: each from its two plugs down to the ground and along where somebody walked. It draws them,
## gives every one of them something to click, shows where one has been driven over and where a plug lies loose, and puts the ramp over what needs it.

const PLUG := "res://assets/models/rj45_plug.glb"
const RAMP := "res://assets/models/race_ramp.glb"
const SHADER := "res://game/materials/shaders/race_cable.gdshader"
const ROAD := "race_road"
const CRUSHED := "race_crushed"
const LOOSE := "race_loose"
const OURS := Color("26272a")
## The one that Zeb laid over to the kiosk is his own, and can be told from the black ones.
const ZEBS := Color("a9aca6")
const PATCH := Color("5b7f9e")
const GAP := 0.10                ## metres that are missing where it was driven over
## The first ramp is Rolf's, and it is there from the morning.
const RAMP_AT := 1.4

var ways: RaceWays
var lines: Dictionary[int, PackedVector3Array] = {}    ## each cable as it is drawn, from "a" to "b"
var on_field: Dictionary[int, PackedVector2Array] = {} ## the part of it that lies on the ground
var lanes: Dictionary[int, Array] = {}
var walked: Dictionary[int, PackedVector2Array] = {}   ## where the ordinary cables between two places were laid, while this game runs
var begun: Dictionary[int, Array] = {}                 ## those that somebody stopped rolling up in the middle of: [from "a", metres]
var _p: PlacePlay
var _nodes: Dictionary[int, Node3D] = {}
var _was: Dictionary[int, String] = {}
var _ramps: Array[Node3D] = []


static func colour_of(one: Dictionary) -> Color:
	return PATCH if str(one["by"]) == "patch" else OURS if str(one["by"]) == RaceRoads.YOU else ZEBS


static func coat(colour: Color, mud: float, thick: float = RaceWays.RADIUS) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = load(SHADER) as Shader
	out.set_shader_parameter("colour", colour)
	out.set_shader_parameter("mud", mud)
	out.set_shader_parameter("radius", thick)
	return out


static func plug(_mouth: Transform3D = Transform3D.IDENTITY) -> Node3D:
	var out: Node3D = (load(PLUG) as PackedScene).instantiate() as Node3D
	out.top_level = true
	return out


## In the socket, as CableView seats it.
static func seat(mouth: Transform3D) -> Transform3D:
	return Transform3D(mouth.basis, mouth.origin - mouth.basis.z * CableView.SEAT_DEPTH)


func setup(play: PlacePlay, its_ways: RaceWays) -> void:
	_p = play
	ways = its_ways


func _mouth(port: String) -> Transform3D:
	return _p._game._mouth(port)


# ---------------------------------------------------------------------------
# What there is

## The ordinary cables from one place to another, such as from the caravan to the horse box: as a road, with a number below zero.
func _long_ones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cable: Dictionary in _p._state["cables"]:
		if is_long(cable) and RaceCables.road_of_cable(_p._state, int(cable["id"])).is_empty():
			var a: String = str(cable["a"])
			var b: String = str(cable["b"])
			var way: PackedVector2Array = walked.get(int(cable["id"]), PackedVector2Array())
			out.append({"id": -int(cable["id"]) - 1, "a": a, "b": b, "from": spot_of(a), "to": spot_of(b), "past": "", "by": "patch", "broken": false, "way": RaceWays.to_way(way), "metres": 0})
	return out


func spot_of(port: String) -> String:
	return str(_p._facts_of(port.get_slice("/", 0)).get("spot", ""))


## An ordinary cable whose ends are not at the same place.
func is_long(cable: Dictionary) -> bool:
	var from: String = spot_of(str(cable["a"]))
	return from != "" and spot_of(str(cable["b"])) != "" and from != spot_of(str(cable["b"]))


static func road_of_cable(state: Dictionary, cable_id: int) -> Dictionary:
	for road: Dictionary in state["firm"]["race"]["roads"]:
		if int(road["cable"]) == cable_id:
			return road
	return {}


func roads() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_p._state["firm"]["race"]["roads"])
	return out


func road(id: int) -> Dictionary:
	for one: Dictionary in roads() + _long_ones():
		if int(one["id"]) == id:
			return one
	return {}


## The road with a plug in this port, and which end it is: {"road", "end"}, or {}.
func plug_in(port: String) -> Dictionary:
	for one: Dictionary in roads():
		for end: String in ["a", "b"]:
			if str(one[end]) == port:
				return {"road": one, "end": end}
	return {}


## The first lane at a place that no cable has.
func free_lane(spot: String) -> int:
	var taken: Array[int] = []
	for id: int in lanes:
		var one: Dictionary = road(id)
		if one.is_empty():
			continue
		for i: int in 2:
			if str(one[["from", "to"][i]]) == spot:
				taken.append(int(lanes[id][i]))
	for lane: int in 12:
		if not taken.has(lane):
			return lane
	return 0


# ---------------------------------------------------------------------------
# Drawing them

func refresh(in_hand: Dictionary = {}, hidden: int = -99999) -> void:
	var all: Array[Dictionary] = roads() + _long_ones()
	var ids: Array = all.map(func(one: Dictionary) -> int: return int(one["id"]))
	for id: int in lanes.keys():
		if not ids.has(id):
			lanes.erase(id)
			_forget(id)
	for one: Dictionary in all:
		if not lanes.has(int(one["id"])):
			lanes[int(one["id"])] = [-1, -1]
			lanes[int(one["id"])] = [free_lane(str(one["from"])), free_lane(str(one["to"]))]
	_put_ramps(all)
	for one: Dictionary in all:
		var id: int = int(one["id"])
		var held: String = str(in_hand.get("end", "")) if int(in_hand.get("road", -99999)) == id else ""
		var now: String = str([one["a"], one["b"], one["past"], one["way"], one["broken"], lanes[id], ways.ramps, held, begun.get(id, []), hidden == id, _p.call("is_rolling_up")])
		if _was.get(id, "") == now:
			continue
		_forget(id)
		_was[id] = now
		_draw(one, held)
		_nodes[id].visible = hidden != id


func _forget(id: int) -> void:
	if _nodes.has(id):
		_nodes[id].queue_free()
	_nodes.erase(id)
	_was.erase(id)
	lines.erase(id)
	on_field.erase(id)


func _put_ramps(all: Array[Dictionary]) -> void:
	ways.ramps = [RAMP_AT]
	for one: Dictionary in all:
		if str(one["past"]) != RaceRoads.RAMP:
			continue
		var at: Vector2 = ways.crushed_at(ways.way_of(one, [0, 0]), RaceRoads.RAMP, Vector2.ZERO)
		if ways.ramp_near(at.y) == -1:
			ways.ramps.append(at.y)
	while _ramps.size() < ways.ramps.size():
		var ramp: Node3D = (load(RAMP) as PackedScene).instantiate() as Node3D
		add_child(ramp)
		_ramps.append(ramp)
	for i: int in _ramps.size():
		_ramps[i].visible = i < ways.ramps.size()
		if _ramps[i].visible:
			_ramps[i].global_transform = ways.room.call("stand_at", RaceWays.GATE_X, ways.ramps[i], [0.0, 3.0, -4.0][i % 3], 0.8)


## [node, model] for each thing here that one can step up on.
func floors() -> Array:
	return _ramps.filter(func(ramp: Node3D) -> bool: return ramp.visible).map(func(ramp: Node3D) -> Array: return [ramp, "race_ramp"])


func _draw(one: Dictionary, held: String) -> void:
	var id: int = int(one["id"])
	var its_lanes: Array[int] = []
	its_lanes.assign(lanes[id])
	var is_patch: bool = str(one["by"]) == "patch"
	var points: PackedVector2Array = ways.way_of(one, its_lanes)
	on_field[id] = points
	var node := Node3D.new()
	node.name = "Road%d" % id
	add_child(node)
	_nodes[id] = node
	var line := PackedVector3Array()
	# The end that somebody has begun to roll up from is on the drum.
	var cut: Array = begun.get(id, [])
	var on_drum: String = "" if cut.is_empty() else "a" if bool(cut[0]) else "b"
	if str(one["a"]) != "" and on_drum != "a" and not (is_within_one(one) and cut.is_empty()):
		line.append_array(ways.down(_mouth(str(one["a"])), str(one["from"]), its_lanes[0]))
	var is_within: bool = is_within_one(one) and cut.is_empty()
	if is_within:
		line = ways.within(_mouth(str(one["a"])), _mouth(str(one["b"])), str(one["from"]))
	else:
		line.append_array(ways.laid(points) if cut.is_empty() else ways.laid(ways.rest_of(points, cut[0], cut[1]), float(cut[1]) if on_drum == "a" else 0.0))
	if str(one["b"]) != "" and on_drum != "b" and not is_within:
		var other: PackedVector3Array = ways.down(_mouth(str(one["b"])), str(one["to"]), its_lanes[1])
		other.reverse()
		line.append_array(other)
	lines[id] = line
	var thick: float = CableView.RADIUS if is_patch else RaceWays.RADIUS
	var skin: ShaderMaterial = coat(colour_of(one), 0.05 if is_patch else 0.45 if str(one["by"]) == RaceRoads.YOU else 0.12, thick)
	if bool(one["broken"]):
		_draw_broken(node, one, points, line, skin, thick)
	else:
		_tube(node, line, skin, thick)
	for end: String in ["a", "b"]:
		if end == on_drum:
			continue
		if str(one[end]) != "":
			var in_it: Node3D = plug()
			node.add_child(in_it)
			in_it.global_transform = seat(_mouth(str(one[end])))
		elif held != end:
			_lay_plug(node, one, end, points, skin, thick)
	if is_patch:
		return
	var spot := Interactable.new()
	spot.kind = ROAD
	spot.target = str(id)
	spot.radius = 0.13
	spot.reach = 2.6
	spot.priority = 3
	node.add_child(spot)
	var along := PackedVector3Array()
	# What goes up to a port is a part of the box it goes to. Only what lies on the field is pointed at as a cable.
	var lies: PackedVector3Array = line.slice(4, maxi(6, line.size() - 4)) if is_within else ways.laid(points)
	for i: int in range(0, lies.size(), 3):
		along.append(lies[i])
	along.append(lies[-1])
	spot.along = along


## Both plugs sit in things at the same place. Then it never goes out on the grass.
static func is_within_one(one: Dictionary) -> bool:
	return str(one["from"]) == str(one["to"]) and str(one["a"]) != "" and str(one["b"]) != "" and not bool(one["broken"])


## Where one of its ends is seen: on the grass, or on the table it lies on.
func seen_at(id: int, at: Vector2) -> Vector3:
	if is_within_one(road(id)) and lines.has(id):
		@warning_ignore("integer_division")
		return lines[id][lines[id].size() / 2]
	return ways.on_ground(at)


## The first bit of it, from the plug at that end on.
func from_plug(id: int, end: String) -> PackedVector3Array:
	var line: PackedVector3Array = lines.get(id, PackedVector3Array())
	var out := PackedVector3Array()
	var gone: float = 0.0
	for i: int in line.size():
		out.append(line[i if end == "a" else line.size() - 1 - i])
		gone += out[-1].distance_to(out[-2]) if out.size() > 1 else 0.0
		if gone > Interactable.CABLE_LONG:
			break
	return out


func _tube(node: Node3D, line: PackedVector3Array, skin: Material, thick: float) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = CableRun.build_tube(line, thick, 5)
	out.material_override = skin
	node.add_child(out)
	return out


## Pressed flat where the wheels went, and off in the middle of it.
func _draw_broken(node: Node3D, one: Dictionary, points: PackedVector2Array, line: PackedVector3Array, skin: Material, thick: float) -> void:
	var at: Vector3 = crushed_place(one, points)
	var near: int = 0
	for i: int in line.size():
		if line[i].distance_to(at) < line[near].distance_to(at):
			near = i
	near = clampi(near, 2, line.size() - 3)
	var out: Vector3 = (line[near + 1] - line[near - 1]).normalized()
	var aside := Vector3(-out.z, 0, out.x)
	for side: float in [-1.0, 1.0]:
		var half: PackedVector3Array = line.slice(0, near) if side < 0.0 else line.slice(near + 1)
		var end: Vector3 = line[near] + out * GAP * side + aside * 0.05 * side + Vector3(0, 0.035, 0)
		if side < 0.0:
			half.append(end)
		else:
			half.insert(0, end)
		_tube(node, half, skin, thick)
		# Four pairs of copper, bright where they tore.
		for k: int in 4:
			var wire := MeshInstance3D.new()
			var from: Vector3 = end
			var to: Vector3 = end - out * side * (0.018 + 0.006 * k) + aside * (k - 1.5) * 0.008 + Vector3(0, 0.006 * (k % 2), 0)
			wire.mesh = CableRun.build_tube(PackedVector3Array([from, from.lerp(to, 0.5), to]), 0.0012, 4)
			var copper := StandardMaterial3D.new()
			copper.albedo_color = [Color("c4703a"), Color("2f6a3c"), Color("c98a2b"), Color("35548c")][k]
			copper.roughness = 0.45
			wire.material_override = copper
			node.add_child(wire)
	var spot := Interactable.new()
	spot.kind = CRUSHED
	spot.target = str(int(one["id"]))
	spot.radius = 0.35
	spot.reach = 2.6
	node.add_child(spot)
	spot.global_position = at + Vector3(0, 0.05, 0)


## Where it was driven over.
func crushed_place(one: Dictionary, points: PackedVector2Array = PackedVector2Array()) -> Vector3:
	var way: PackedVector2Array = points if not points.is_empty() else on_field[int(one["id"])]
	var stopped: Vector2 = _p.call("where_he_stopped")
	return ways.on_ground(ways.crushed_at(way, str(one["past"]), stopped))


## A plug that is out lies in the grass by what it was in.
func _lay_plug(node: Node3D, one: Dictionary, end: String, points: PackedVector2Array, skin: Material, thick: float) -> void:
	var place: Transform3D = loose_place(points, end)
	var lies: Node3D = plug()
	node.add_child(lies)
	lies.global_transform = place
	var foot: Vector3 = ways.on_ground(points[0] if end == "a" else points[-1])
	_tube(node, PackedVector3Array([foot, foot.lerp(place.origin, 0.5) + place.basis.x * 0.03, place.origin + place.basis.z * 0.05, place.origin + place.basis.z * 0.03]), skin, thick)
	var spot := Interactable.new()
	spot.kind = LOOSE
	spot.target = "%d/%s" % [int(one["id"]), end]
	spot.radius = 0.14
	spot.reach = 2.4
	spot.priority = 0
	node.add_child(spot)
	spot.global_position = place.origin + Vector3(0, 0.03, 0)


func loose_place(points: PackedVector2Array, end: String) -> Transform3D:
	var foot: Vector2 = points[0] if end == "a" else points[-1]
	var next: Vector2 = points[1] if end == "a" else points[-2]
	var away: Vector2 = (next - foot).normalized().rotated(1.1)
	var at: Vector3 = ways.on_ground(foot + away * 0.34)
	return Transform3D(Basis(Vector3.UP, atan2(-away.x, -away.y)), at + Vector3(0, 0.004, 0))
