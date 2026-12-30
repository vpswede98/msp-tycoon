extends "res://tests/case.gd"
## A cable that lies on the floor goes round what stands there: never through it, never far round it, and the same way back.

const Follow := preload("res://tests/cable_follow.gd")
const Way := preload("res://game/cables/cable_way.gd")
const TALL := AABB(Vector3(-0.2, 0, -0.3), Vector3(0.4, 0.8, 0.6))


func _stand(boxes: Array[AABB]) -> void:
	Way.things.clear()
	for box: AABB in boxes:
		Way.things.append([Transform3D.IDENTITY, box, box.position.y, box.end.y])


func _on_the_floor(_x: float, _z: float) -> float:
	return 0.0


func _line(from: Vector3, to: Vector3) -> PackedVector2Array:
	var turns: PackedVector2Array = Way.between(from, to, _on_the_floor)
	return Way.even(Vector2(from.x, from.z), turns, Vector2(to.x, to.z), 120)


func _is_clear(line: PackedVector2Array, box: AABB) -> bool:
	for at: Vector2 in line:
		if Rect2(box.position.x, box.position.z, box.size.x, box.size.z).has_point(at):
			return false
	return true


func test_free_floor_is_straight() -> void:
	_stand([TALL])
	check(Way.between(Vector3(-1, 0, 1), Vector3(1, 0, 1), _on_the_floor).is_empty(), "nothing in the way: no turn")
	Way.things.clear()


func test_round_a_box_and_back() -> void:
	_stand([TALL])
	for to_z: float in [-0.25, 0.0, 0.1, 0.25]:
		var a := Vector3(-1, 0, 0.05)
		var b := Vector3(1, 0, to_z)
		var line: PackedVector2Array = _line(a, b)
		check(_is_clear(line, TALL), "round the box to z %.2f" % to_z)
		check(Way.length_of(Vector2(a.x, a.z), Way.between(a, b, _on_the_floor), Vector2(b.x, b.z)) < a.distance_to(b) + 0.45, "and not far round it")
		check(_is_clear(_line(b, a), TALL), "and back")
	Way.things.clear()


func test_a_socket_in_the_case_comes_out_first() -> void:
	_stand([TALL])
	var line: PackedVector2Array = _line(Vector3(0.19, 0, 0.0), Vector3(-1, 0, 0.0))
	var inside: int = 0
	for at: Vector2 in line:
		if at.x > -0.2 and at.x < 0.18 and absf(at.y) < 0.3:
			inside += 1
	equal(inside, 0, "from the back of a case to the other side of it, it does not go through the case")
	Way.things.clear()


func test_what_stands_on_a_table_is_not_in_the_way_on_the_floor() -> void:
	_stand([AABB(Vector3(-0.2, 0.75, -0.3), Vector3(0.4, 0.4, 0.6))])
	check(Way.between(Vector3(-1, 0, 0), Vector3(1, 0, 0), _on_the_floor).is_empty(), "under the table it goes straight on")
	Way.things.clear()


func test_closed_in_it_still_arrives() -> void:
	_stand([TALL])
	Way.floors.assign([Rect2(-1.1, -0.32, 2.2, 0.64)])
	var line: PackedVector2Array = _line(Vector3(-1, 0, 0), Vector3(1, 0, 0))
	check(line[0].is_equal_approx(Vector2(-1, 0)) and line[line.size() - 1].is_equal_approx(Vector2(1, 0)), "no way round: it goes straight")
	Way.floors.clear()
	Way.things.clear()


func test_only_an_open_cupboard_is_gone_through() -> void:
	# From the back of one box to a box that stands five centimetres in front of it.
	var a := Vector3(0, 0, -0.29)
	var b := Vector3(0, 0, 0.35)
	_stand([TALL])
	check(not Way.between(a, b, _on_the_floor).is_empty(), "a box that is shut is gone round, however near the other end is")
	Way.things[0].append(true)
	check(Way.between(a, b, _on_the_floor).is_empty(), "inside an open cupboard it goes straight out at the front")
	check(Way.between(b, a, _on_the_floor).is_empty(), "and in again")
	check(not Way.between(a, Vector3(0, 0, 0.60), _on_the_floor).is_empty(), "but not to what stands out in the room")
	Way.things.clear()


## The check itself: it sees things made of small triangles, and what a cable passes close over.
func test_the_check_sees_a_mouse() -> void:
	var mouse: Node3D = (load("res://assets/models/mouse.glb") as PackedScene).instantiate() as Node3D
	var mesh: Mesh = (mouse.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	var follow := Follow.new()
	follow.solids.append({"tri": null, "mesh": mesh, "to": Follow.FINE, "box": mesh.get_aabb().grow(0.002), "name": "Mouse", "holder": mouse, "holds": "", "model": "mouse"})
	var across: Callable = func(up: float) -> PackedVector3Array: return PackedVector3Array([Vector3(-0.2, up, 0.013), Vector3(0.2, up, 0.013)])
	check(not follow.through(across.call(0.020), 0.003).is_empty(), "through the middle of it")
	check(follow.through(across.call(0.050), 0.003).is_empty(), "over it is not through it")
	check(not follow.lies_on(across.call(0.050), 0.003).is_empty(), "but it is close over it")
	check(follow.lies_on(across.call(0.120), 0.003).is_empty(), "and high above it is neither")
	mouse.free()


## A lead that is drawn into a model is not in its own way, and what else the model is made of still is. Whichever way the model is turned.
func test_the_check_knows_a_lead_from_what_holds_it() -> void:
	for turn: float in [0.0, 90.0, 217.0]:
		var stands := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(1.5, 0.7, -2.0))
		var holder := Node3D.new()
		var path := PackedVector3Array()
		for i: int in 21:
			path.append(Vector3(-0.1 + 0.01 * float(i), 0.02 * sin(float(i) * 0.4), 0))
		var there: PackedVector3Array = stands * path
		var drawn: Mesh = CableRun.build_tube(path, 0.003, 8)
		var follow := Follow.new()
		follow.solids.append({"tri": null, "mesh": drawn, "to": Follow.FINE * stands.affine_inverse(), "box": stands * drawn.get_aabb().grow(0.002), "name": "Lead", "holder": holder, "holds": "", "model": "tank"})
		check(not follow.through(stands * PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0, 0.1, 0)]), 0.003).is_empty(), "%d: a drawn lead is seen as a thing when nobody says what it is" % turn)
		follow.baked[holder] = [["Lead", there, 0.003, ["", ""]]]
		check(follow.through(there, 0.003).is_empty(), "%d: it does not go through itself" % turn)
		var block := BoxMesh.new()
		block.size = Vector3(0.012, 0.012, 0.012)
		follow.solids.append({"tri": null, "mesh": block, "to": Follow.FINE * Transform3D(Basis.IDENTITY, -there[10]), "box": AABB(there[10], Vector3.ZERO).grow(0.010), "name": "Block", "holder": holder, "holds": "", "model": "tank"})
		check(follow.through(there, 0.003).has("Block"), "%d: but a small block of the same model in its way is told" % turn)
		holder.free()


func test_the_check_sees_ends_and_crossings() -> void:
	var follow := Follow.new()
	check(str(follow.end_at(Vector3(0, 1, 0), 0.003)[1]) != "", "an end in the air")
	var a := PackedVector3Array([Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0)])
	var b := PackedVector3Array([Vector3(0, 0, -0.2), Vector3(0, 0, 0.2)])
	check(Follow.cut_across(a, 0.003, b, 0.003) != "", "two that cut across each other")
