extends "res://tests/case.gd"
## The X-ray arm in the treatment room is folded in along the wall. Whoever stands at the desk has it neither in the eye nor in front of the plug.

const WALL := 0.70              ## the wall it hangs on, across the room
const DEEPEST := 0.17           ## metres it may reach out from there
const EYES := 1.62
## Where somebody stands to get at the back of the computer: from the door side, straight in front, and from the other side along the desk.
const STANDS: Array[Vector2] = [Vector2(0.33, -2.45), Vector2(0.10, -2.40), Vector2(0.33, -2.75), Vector2(0.05, -2.85), Vector2(-0.25, -2.80)]

var _corners := PackedVector3Array()     ## the triangles of the arm, in the room, three by three
var _socket := Vector3.ZERO
var _solids: Array[AABB] = []


## The room is not in the game's world here, so its places are added up.
func _in_the_room(thing: Node3D) -> Transform3D:
	var at: Transform3D = thing.transform
	var over: Node = thing.get_parent()
	while over is Node3D:
		at = (over as Node3D).transform * at
		over = over.get_parent()
	return at


func _measure() -> void:
	if not _corners.is_empty():
		return
	var place: Node3D = (load("res://game/places/clinic.tscn") as PackedScene).instantiate() as Node3D
	for part: Node in place.get_node("Treatment/XrayHead").find_children("*", "MeshInstance3D", true, false):
		for corner: Vector3 in (part as MeshInstance3D).mesh.get_faces():
			_corners.append(_in_the_room(part as Node3D) * corner)
	_socket = _in_the_room(place.get_node("Treatment/TreatPc").find_child("Port_01", true, false) as Node3D).origin
	for shape: Node in place.get_node("Solid").find_children("*", "CollisionShape3D", true, false):
		var box := (shape as CollisionShape3D).shape as BoxShape3D
		if box != null:
			_solids.append(_in_the_room(shape as Node3D) * AABB(-box.size * 0.5, box.size))
	place.free()


func test_it_is_folded_in() -> void:
	_measure()
	var out: float = 0.0
	var low := Vector3.INF
	var high := -Vector3.INF
	for corner: Vector3 in _corners:
		out = maxf(out, WALL - corner.x)
		low = low.min(corner)
		high = high.max(corner)
	check(out < DEEPEST, "it reaches %.2f m out from the wall" % out)
	check(high.z < -1.97, "it ends before the door: %.2f" % high.z)
	check(low.z > -2.83, "and does not hang over the apron on its hook: %.2f" % low.z)
	check(high.y < 2.05, "it is folded, and not up under the ceiling: %.2f" % high.y)


## A head is a ball of 12 cm round the eyes, wherever the solid things in the room let the player stand.
func test_no_head_goes_into_it() -> void:
	_measure()
	var places: int = 0
	for x: int in 12:
		for z: int in 14:
			var at := Vector3(-0.30 + 0.08 * x, EYES, -3.10 + 0.10 * z)
			var body := AABB(Vector3(at.x - 0.24, 0.05, at.z - 0.24), Vector3(0.48, 1.65, 0.48))
			if _solids.any(func(one: AABB) -> bool: return one.intersects(body)):
				continue
			places += 1
			for i: int in range(0, _corners.size(), 3):
				if _corners[i].distance_to(at) < 0.12:
					check(false, "somebody standing at %.2f, %.2f has it in the face" % [at.x, at.z])
					break
	check(places > 20, "there is room to stand in: %d places" % places)


func test_the_plug_is_seen_past_it() -> void:
	_measure()
	for stand: Vector2 in STANDS:
		for eyes: float in [EYES, 1.10]:
			var from := Vector3(stand.x, eyes, stand.y)
			var is_hidden: bool = false
			for i: int in range(0, _corners.size(), 3):
				# A finger wide round the line, or the plug could be seen and still not be taken.
				for aside: Vector3 in [Vector3.ZERO, Vector3(0.02, 0, 0), Vector3(-0.02, 0, 0), Vector3(0, 0.02, 0)] as Array[Vector3]:
					if Geometry3D.segment_intersects_triangle(from, _socket + aside, _corners[i], _corners[i + 1], _corners[i + 2]) != null:
						is_hidden = true
						break
				if is_hidden:
					break
			check(not is_hidden, "from %.2f, %.2f at %.2f m nothing hides the socket" % [stand.x, stand.y, eyes])


## Between the arm and Eva's stool there is room for whoever goes on to the X-ray computer.
func test_there_is_room_to_pass_the_stool() -> void:
	_measure()
	var stool: float = -INF
	var arm: float = INF
	for one: AABB in _solids:
		# What stands beside the way at the height of somebody, on either side of it.
		if one.position.z < -1.95 and one.end.z > -2.10 and one.position.y < 1.7 and one.end.y > 0.05:
			if one.end.x < 0.2:
				stool = maxf(stool, one.end.x)
			else:
				arm = minf(arm, one.position.x)
	check(arm - stool > 0.68, "%.2f m, and somebody is 0.48 wide" % (arm - stool))
