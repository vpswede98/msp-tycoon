extends RefCounted
## Follows a cable along its middle at its real thickness through everything that can be seen in a room, and says what
## it goes through, where it ends, and which other cable it cuts across. Used by tests/cable_clear.gd.
##
## It looks at the shapes that are drawn and asks nothing of the way cables are laid. A wall is passed at a hole that has
## been modelled, and nowhere else.

const STEP := 0.007
## How much of a cable's thickness has to be free. The rest is the lie of a round thing on a surface with bevels.
const FREE := 0.70
const SPOKES := 8
## How far from its end a cable is still in the thing it belongs to.
const MOUTH := 0.012
## How near over a thing a cable counts as lying on it: a low bow over a mouse looks as if it went through it. And how wide a thing is at most that nobody lays a cable on.
const ON := 0.035
const SMALL := 0.60
## The small things that a cable may lie on: paper and other flat things, the boxes it is plugged into, and what it goes through or hangs from. Everything else is something
## that somebody takes in the hand, and a cable goes round it.
const FLAT: PackedStringArray = ["mousepad", "micke_mail", "paper_sheet", "paper_sheet_flat", "letter", "price_list", "switch", "switch8", "switch_v", "router", "router5", "router_r8", "school_socket_box",
		"cable_grommet", "cable_grommet_top", "cable_gland", "cable_rosette", "wall_outlet", "power_strip", "extension_block", "power_adapter_a", "power_adapter_b", "sawmill_converter", "cable_gland_two",
		"sawmill_tin"]     # nailed to the wall under the hole that the fibre comes in by
## So far beside the middle of the cable it is looked too.
const BESIDE := 0.012
## What is made to hold a cable: a nail, a staple, tape. It touches it.
const HANGS: PackedStringArray = ["Nail", "Staple", "CoilNail", "Tape"]
## All the cables of a room drawn as one mesh by its script. Each of them is looked at by itself.
const DRAWN: PackedStringArray = ["Runs"]
## How near its end a cable needs what it ends in.
const NEAR := 0.0035
## Loose sawdust, which a cable lies in and not on.
const SOFT: PackedStringArray = ["sawmill_drifts", "sawmill_hall_drifts"]
## The same, laid by a room's script: dust on a shelf, and what came out of the hole in the wall.
const DUST: PackedStringArray = ["Dust", "Blown", "Heap", "Spill"]
## What sits on the end of a cable -> where it may sit: markers of what it is put in.
const PLUGS: Dictionary[String, Array] = {
	"vga_plug": ["Cable_Vga"], "ps2_plug_keyboard": ["Cable_Kbd"], "ps2_plug_mouse": ["Cable_Mouse"], "iec_plug": ["Cable_Power"],
	"printer_plug": ["Cable_Printer"], "rj45_plug": ["Port_"], "sawmill_fibre_plug": ["Port_"],
	"power_plug": ["Outlet_", "Socket_", "Mains"], "power_plug_white": ["Socket_", "Mains"], "power_plug_brown": ["Socket_", "Mains"], "power_adapter_a": ["Socket_", "Mains"], "power_adapter_b": ["Socket_", "Mains"],
}
## These have sockets that a plug goes in. A bare cable end there is not a connection.
const WITH_SOCKETS: PackedStringArray = ["pc_tower", "pc_tower_b", "pc_patched", "monitor", "crt_monitor", "xray_pc", "server", "router"]
const SOCKET_MARKS: PackedStringArray = ["Cable_Vga", "Cable_Kbd", "Cable_Mouse", "Cable_Power", "Cable_Printer"]
const HOLE := "Bore"          ## the marker in the middle of a modelled hole. Its +Z runs through it.
const HOLE_REACH := 0.012

## The shapes are asked in millimetres. Godot takes a triangle for one seen from its edge when its area times the length of the segment is
## small, and in metres that is every triangle of a mouse or of a bevel: a cable went through them and nothing was said.
const FINE := Transform3D(Basis(Vector3(1000, 0, 0), Vector3(0, 1000, 0), Vector3(0, 0, 1000)), Vector3.ZERO)

static var _tris: Dictionary[Mesh, TriangleMesh] = {}

var solids: Array[Dictionary] = []     ## {"tri", "to", "box", "name", "model", "node", "holds"}
var marks: Array[Dictionary] = []      ## {"at", "name", "model", "of"}
var holes: Array[Dictionary] = []      ## {"at", "way", "radius", "deep"}
var plugs: Array[Dictionary] = []      ## {"at", "file", "node"}
var baked: Dictionary[Node, Array] = {}  ## a model -> the cables that are part of it: [[name, points, radius, ends]]
var region := AABB()                   ## only what is in here, when it has a size


## Everything in the room that can be seen now.
func take_in(room: Node) -> void:
	solids.clear()
	marks.clear()
	holes.clear()
	plugs.clear()
	baked.clear()
	_take(room, "", null, "")


func _take(node: Node, model: String, holder: Node, held: String) -> void:
	var place := node as Node3D
	if place != null and not place.is_visible_in_tree():
		return
	if node is CableView or node is Label3D or node is Light3D:
		return
	if node.scene_file_path != "" and node.scene_file_path.ends_with(".glb"):
		model = node.scene_file_path.get_file().get_basename()
		holder = node
		if PLUGS.has(model):
			plugs.append({"at": place.global_transform, "file": model, "node": node})
	if holder != null and node.has_meta("extras"):
		var leads: Array[Array] = written_in(node)
		if not leads.is_empty():
			baked[holder] = baked.get(holder, []) + leads
	if node.has_meta("holds_cable") or node.name == &"Wire":    # the black cable over the yard is drawn in the yard's model
		held = str(node.name)
	var mesh := node as MeshInstance3D
	if mesh != null and mesh.mesh != null and not node is CableRun and not SOFT.has(model) and not DUST.has(str(mesh.name)) and not DRAWN.has(str(mesh.name)) and not Array(HANGS).any(func(each: String) -> bool: return str(mesh.name).begins_with(each)):
		var box: AABB = mesh.global_transform * mesh.mesh.get_aabb()
		if not region.has_volume() or region.intersects(box):
			solids.append({"tri": null, "mesh": mesh.mesh, "to": FINE * mesh.global_transform.affine_inverse(), "box": box.grow(0.002),
					"name": _called(mesh, model, holder), "holder": holder, "holds": held, "model": model})
	elif place != null and mesh == null:
		var mark: String = str(node.name)
		if mark.begins_with(HOLE):
			# Bore_RRR_DDD: how wide it is and how far it goes to each side, in tenths of a millimetre.
			holes.append({"at": place.global_position, "way": place.global_basis.z.normalized(), "radius": float(mark.get_slice("_", 1)) / 10000.0,
					"deep": float(mark.get_slice("_", 2)) / 10000.0})
		if mark.begins_with("Cable_") or mark.begins_with("Lead") or mark.begins_with("Port_") or mark.begins_with("Socket_") or mark.begins_with("Mains") or mark.begins_with("Outlet_") or mark == "Second_In" or mark.begins_with(HOLE):
			marks.append({"at": place.global_position, "name": mark, "model": model, "of": holder})
	for child: Node in node.get_children():
		_take(child, model, holder, held)


func _called(mesh: Node, model: String, holder: Node) -> String:
	var parent: String = str(holder.name) if holder != null else str(mesh.get_parent().name)
	if parent == "Model" or parent == "Office":
		parent = str(holder.get_parent().name) if holder != null else parent
	return "%s/%s" % [parent, mesh.name] if model != "" else str(mesh.name)


func _tri(solid: Dictionary) -> TriangleMesh:
	if solid["tri"] == null:
		var mesh: Mesh = solid["mesh"]
		if not _tris.has(mesh):
			var faces: PackedVector3Array = FINE * mesh.get_faces()
			var tri := TriangleMesh.new()
			_tris[mesh] = tri if not faces.is_empty() and tri.create_from_faces(faces) else null
		solid["tri"] = _tris[mesh]
	return solid["tri"]


## The middle line of a cable that is drawn as a CableRun.
static func line_of(run: CableRun) -> PackedVector3Array:
	return run.global_transform * CableRun.smooth_path(run.points, CableRun.STEP)


## The cables that are part of a model, written down by its script: [[name, points, radius, what holds each end]].
static func written_in(node: Node) -> Array[Array]:
	var out: Array[Array] = []
	var extras: Variant = node.get_meta("extras", {})
	if not extras is Dictionary or not (extras as Dictionary).has("leads"):
		return out
	for lead: Dictionary in JSON.parse_string(str((extras as Dictionary)["leads"])):
		var part: Node3D = node.find_child(str(lead["part"]), true, false) as Node3D if str(lead.get("part", "")) != "" else null
		if part != null and not part.is_visible_in_tree():
			continue
		var points := PackedVector3Array()
		for at: Array in lead["path"]:
			points.append((node as Node3D).global_transform * Vector3(float(at[0]), float(at[2]), -float(at[1])))
		out.append([str(lead["name"]), points, float(lead["radius"]), lead["ends"]])
	return out


static func _even(path: PackedVector3Array, long: float = STEP) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in path.size() - 1:
		var pieces: int = maxi(1, ceili(path[i].distance_to(path[i + 1]) / long))
		for j: int in pieces:
			out.append(path[i].lerp(path[i + 1], float(j) / float(pieces)))
	out.append(path[path.size() - 1])
	return out


## Is there a hole here that somebody made for a cable? The end may lie a little inside the wall.
func is_at_a_hole(at: Vector3) -> bool:
	return holes.any(func(hole: Dictionary) -> bool: return (hole["at"] as Vector3).distance_to(at) < 0.045)


func _in_a_hole(at: Vector3, radius: float) -> bool:
	for hole: Dictionary in holes:
		var off: Vector3 = at - (hole["at"] as Vector3)
		var along: float = off.dot(hole["way"])
		if absf(along) <= float(hole["deep"]) and (off - (hole["way"] as Vector3) * along).length() + radius * FREE <= float(hole["radius"]) + 0.0005:
			return true
	return false


## Does the way from one point to the other meet this shape? Another cable that is part of it does not count: cut_across() looks at those.
func _meets(tri: TriangleMesh, from: Vector3, to: Vector3, into: Transform3D, others: Array) -> bool:
	var met: Dictionary = tri.intersect_segment(from, to)
	if met.is_empty():
		return false
	if others.is_empty():
		return true
	var at: Vector3 = into.affine_inverse() * (met["position"] as Vector3)
	var skin: Vector3 = (into.basis.inverse() * (met["normal"] as Vector3)).normalized()
	for lead: Array in others:
		var path: PackedVector3Array = lead[1]
		for i: int in path.size() - 1:
			# On its skin and looking straight out from its middle. What sits round a lead or across it is met elsewhere.
			var off: Vector3 = at - Geometry3D.get_closest_point_to_segment(at, path[i], path[i + 1])
			if off.length() > float(lead[2]) * 0.75 and off.length() < float(lead[2]) * 1.35 + 0.0005 and absf(skin.dot(off.normalized())) > 0.7:
				return false
	return true


## What it goes through: {name of the thing: [where first, how many metres, where last]}. `own` are what its two ends are in, free near that end.
func through(path: PackedVector3Array, radius: float, own: Array = [null, null]) -> Dictionary:
	var out: Dictionary = {}
	var line: PackedVector3Array = _even(path)
	var whole := AABB(line[0], Vector3.ZERO)
	var gone := PackedFloat32Array([0.0])
	for i: int in range(1, line.size()):
		whole = whole.expand(line[i])
		gone.append(gone[i - 1] + line[i].distance_to(line[i - 1]))
	whole = whole.grow(radius)
	var near: Array[Dictionary] = []
	for solid: Dictionary in solids:
		if solid["holds"] == "" and whole.intersects(solid["box"]):
			near.append(solid)
	if near.is_empty():
		return out
	var length: float = gone[gone.size() - 1]
	var frame: Array[PackedVector3Array] = []
	var side: Vector3 = Vector3.UP
	for i: int in line.size():
		var way: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		side = side - way * side.dot(way)
		if side.length() < 0.05:
			side = way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.BACK)
		side = side.normalized()
		var other: Vector3 = way.cross(side)
		var spokes := PackedVector3Array()
		for s: int in SPOKES:
			var angle: float = TAU * float(s) / float(SPOKES)
			spokes.append(line[i] + (side * cos(angle) + other * sin(angle)) * radius * FREE)
		frame.append(spokes)
	var piece: float = STEP
	for solid: Dictionary in near:
		var to: Transform3D = solid["to"]
		var box: AABB = (solid["box"] as AABB).grow(radius)
		var tri: TriangleMesh = _tri(solid)
		if tri == null:
			continue
		var first := Vector3.INF
		var last := Vector3.INF
		var deep: float = 0.0
		for i: int in line.size():
			if not box.has_point(line[i]):
				continue
			if solid["holder"] != null and ((gone[i] < MOUTH and solid["holder"] == own[0]) or (length - gone[i] < MOUTH and solid["holder"] == own[1])):
				continue
			var at: Vector3 = to * line[i]
			var others: Array = baked.get(solid["holder"], [])
			var hit: bool = i + 1 < line.size() and _meets(tri, at, to * line[i + 1], to, others)
			if not hit:
				for s: int in SPOKES:
					if _meets(tri, at, to * frame[i][s], to, others):
						hit = true
						break
			# A step that begins just before a hole and ends in it goes in by the hole.
			if hit and not _in_a_hole(line[i], radius) and not (i + 1 < line.size() and _in_a_hole(line[i + 1], radius)):
				if first == Vector3.INF:
					first = line[i]
				last = line[i]
				deep += piece
		if first != Vector3.INF:
			var called: String = solid["name"]
			if out.has(called):
				out[called][1] += deep
				out[called][2] = last
			else:
				out[called] = [first, deep, last]
	return out


## The small things it lies on, or hangs less than ON over: {name: [where, the model]}. Not a table, a floor or a shelf. A cable does
## not go through what it lies on, so through() says nothing about it.
func lies_on(path: PackedVector3Array, radius: float, own: Array = [null, null]) -> Dictionary:
	var out: Dictionary = {}
	var line: PackedVector3Array = _even(path)
	var whole := AABB(line[0], Vector3.ZERO)
	for at: Vector3 in line:
		whole = whole.expand(at)
	whole = whole.grow(radius + ON)
	for solid: Dictionary in solids:
		var box: AABB = solid["box"]
		if solid["holds"] != "" or solid["holder"] == null or box.size.x > SMALL or box.size.z > SMALL or not whole.intersects(box) or (solid["holder"] in own):
			continue
		box = box.grow(BESIDE)
		for i: int in range(3, line.size() - 3):
			if not box.has_point(Vector3(line[i].x, clampf(line[i].y, box.position.y, box.end.y), line[i].z)) or line[i].y < box.position.y or line[i].y > box.end.y + radius + ON:
				continue
			var to: Transform3D = solid["to"]
			if FLAT.has(str(solid["model"])):
				break
			if _tri(solid) != null and [Vector3.ZERO, Vector3(BESIDE, 0, 0), Vector3(-BESIDE, 0, 0), Vector3(0, 0, BESIDE), Vector3(0, 0, -BESIDE)].any(func(off: Vector3) -> bool:
					return not _tri(solid).intersect_segment(to * (line[i] + off), to * (line[i] + off + Vector3.DOWN * (radius + ON))).is_empty()):
				out[solid["name"]] = [line[i], solid["model"]]
				break
	return out


## Whether it begins in the middle of the cable it goes on from. With a ray: a short segment does not see triangles as
## small as those of a thin cable.
func _begins_in(tri: TriangleMesh, out: Vector3, into: Vector3) -> bool:
	var hit: Dictionary = tri.intersect_ray(out, (into - out).normalized())
	return not hit.is_empty() and (hit["position"] as Vector3).distance_to(out) < out.distance_to(into)


## What this end is in, or null, and what is wrong with it: [holder, words].
func end_at(at: Vector3, radius: float) -> Array:
	var best: Dictionary = {}
	for mark: Dictionary in marks:
		if (mark["at"] as Vector3).distance_to(at) < NEAR + (radius if str(mark["name"]).begins_with(HOLE) else 0.0) and (best.is_empty() or str(mark["name"]).begins_with(HOLE)):
			best = mark
	if not best.is_empty():
		if WITH_SOCKETS.has(str(best["model"])) and SOCKET_MARKS.has(str(best["name"])):
			return [best["of"], "has no plug on it at %s of %s" % [best["name"], best["model"]]]
		if str(best["name"]).begins_with("Socket_") or str(best["name"]).begins_with("Port_"):
			return [best["of"], "has no plug on it at %s of %s" % [best["name"], best["model"]]]
		return [best["of"], ""]
	var touched: String = ""
	for solid: Dictionary in solids:
		if not (solid["box"] as AABB).grow(radius * 1.6).has_point(at) or _tri(solid) == null:
			continue
		var to: Transform3D = solid["to"]
		for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			if not _tri(solid).intersect_segment(to * at, to * (at + way * radius * 1.6)).is_empty():
				if solid["holds"] != "":
					return [null, ""]
				touched = solid["name"]
			elif solid["holds"] != "" and _begins_in(_tri(solid), to * (at + way * radius * 1.6), to * at):
				return [null, ""]
	return [null, "ends on %s, where there is no socket, at %.3v" % [touched, at] if touched != "" else "ends in the air at %.3v" % at]


## A plug that is not in what it belongs in.
func loose_plugs() -> PackedStringArray:
	var out := PackedStringArray()
	for plug: Dictionary in plugs:
		var at: Transform3D = plug["at"]
		if region.has_volume() and not region.has_point(at.origin):
			continue
		if (plug["node"] as Node).has_meta("hangs"):
			continue
		var sits: bool = false
		for mark: Dictionary in marks:
			if mark["of"] == plug["node"] or (mark["at"] as Vector3).distance_to(at.origin) > 0.014:
				continue
			for kind: String in PLUGS[plug["file"]]:
				sits = sits or str(mark["name"]).begins_with(kind)
		if not sits:
			out.append("%s (%s) sits in nothing at %.3v" % [(plug["node"] as Node).name, plug["file"], at.origin])
	return out


## Where two cables go straight through each other, or "".
static func cut_across(one: PackedVector3Array, ra: float, other: PackedVector3Array, rb: float) -> String:
	# Only pieces that begin near each other are compared, so no piece may be long.
	var a: PackedVector3Array = _even(one, 0.03)
	var b: PackedVector3Array = _even(other, 0.03)
	var apart: float = (ra + rb) * FREE
	var box_a := AABB(a[0], Vector3.ZERO)
	for p: Vector3 in a:
		box_a = box_a.expand(p)
	var box_b := AABB(b[0], Vector3.ZERO)
	for p: Vector3 in b:
		box_b = box_b.expand(p)
	box_a = box_a.grow(apart)
	if not box_a.intersects(box_b):
		return ""
	box_b = box_b.grow(apart)
	for i: int in a.size() - 1:
		if not box_b.has_point(a[i]) and not box_b.has_point(a[i + 1]):
			continue
		for j: int in b.size() - 1:
			if absf(b[j].x - a[i].x) > 0.04 or absf(b[j].y - a[i].y) > 0.04 or absf(b[j].z - a[i].z) > 0.04:
				continue
			var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a[i], a[i + 1], b[j], b[j + 1])
			if near[0].distance_to(near[1]) < apart:
				var angle: float = rad_to_deg((a[i + 1] - a[i]).angle_to(b[j + 1] - b[j]))
				# Two pieces of one cable meet at their ends, and may turn there.
				if minf(near[0].distance_to(a[0]), near[0].distance_to(a[a.size() - 1])) < 0.015 and minf(near[0].distance_to(b[0]), near[0].distance_to(b[b.size() - 1])) < 0.015:
					continue
				if angle > 35.0 and angle < 145.0:
					return "%.3v" % near[0]
	return ""
