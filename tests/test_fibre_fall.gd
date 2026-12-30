extends "res://tests/case.gd"
## The fibre from the hole in the wall to a converter: it goes round what is on the walls, stays by them in the hut, and only
## hangs where nothing is in its way.

const MILL := "res://game/places/sawmill.tscn"
const RADIUS := 0.0014
## Measured on the models: the fibre company's box with its pipe, and the box with the switch in it.
const FIBRE_BOX := AABB(Vector3(4.759, 0.934, -2.663), Vector3(0.041, 0.531, 0.166))
const SWITCH_BOX := AABB(Vector3(4.600, 1.300, -2.300), Vector3(0.200, 0.420, 0.480))
## side -> [the hole, the way out of it, the inside of the room]
const HOUSES: Dictionary[String, Array] = {
	"office": [Vector3(4.790, 1.945, -2.5255), Vector3(-0.9928768, -0.11914522, 0.0), AABB(Vector3(-0.05, 0, -2.80), Vector3(4.85, 2.32, 2.80))],
	"saw": [Vector3(36.60, 2.45, -47.010), Vector3(0.0, -0.11914522, -0.9928768), AABB(Vector3(35.0, 0, -49.20), Vector3(2.40, 2.60, 2.20))],
}


## What the room says of its walls, from the scene the game loads.
func _enter_the_mill() -> void:
	CableMath.forget_things()
	var state: SceneState = (load(MILL) as PackedScene).get_state()
	for i: int in state.get_node_property_count(0):
		if str(state.get_node_property_name(0, i)) == "metadata/fibre_walls":
			var walls: Array[Array] = []
			walls.assign(state.get_node_property_value(0, i) as Array)
			# By name, so that this file also runs on a release from before the walls were known.
			(load("res://game/cables/cable_math.gd") as GDScript).set("fibre_walls", walls)


## Where the cable leaves the plug in a converter that hangs there, and which way: [Vector3, Vector3].
func _plug_at(wall: Dictionary, along: int, up: int) -> Array[Vector3]:
	var box := Transform3D(Basis(Vector3.UP, deg_to_rad(float(wall["turn"]))),
			Vector3(int(wall["x"]) + int(wall["dx"]) * along, up, int(wall["z"]) + int(wall["dz"]) * along) * 0.001)
	return [box * Vector3(-0.016, 0.024, 0.0602), box.basis.z]


func _way_to(side: String, wall_id: String, along: int, up: int) -> PackedVector3Array:
	var plug: Array[Vector3] = _plug_at(MillGlass.facts_of()["walls"][wall_id], along, up)
	return CableRun.smooth_path(CableMath.fall(plug[0], plug[1], HOUSES[side][0], HOUSES[side][1]), 0.006)


func _touches(path: PackedVector3Array, box: AABB) -> bool:
	return Array(path).any(func(at: Vector3) -> bool: return box.grow(RADIUS).has_point(at))


## The places tests/cable_rooms.gd puts a converter in.
func _places(side: String) -> Array[Array]:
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
					out.append([id, along, up])
	return out


func test_with_nothing_in_the_way_it_only_falls() -> void:
	CableMath.forget_things()
	var b := Vector3(0, 2.0, 0.01)
	var plug := Vector3(0.5, 1.2, 0.06)
	var path: PackedVector3Array = CableMath.fall(plug, Vector3.BACK, b, Vector3.BACK)
	equal(path[0], plug, "it begins at the plug")
	equal(path[path.size() - 1], b, "it ends at the hole")
	var lowest: float = INF
	for at: Vector3 in path:
		lowest = minf(lowest, at.y)
	check(absf(lowest - (1.17 - 0.13)) < 0.001, "the bow is as deep as it always was, got %.4f" % lowest)
	for at: Vector3 in path:
		if at.y > 1.18 and at.distance_to(plug) > 0.05:
			check(absf(at.x) < 0.002, "it falls straight under the hole, got %.3v" % at)


func test_it_never_swings_up_out_of_its_hole() -> void:
	for side: String in HOUSES:
		_enter_the_mill()
		for place: Array in _places(side):
			var hole: Vector3 = HOUSES[side][0]
			for at: Vector3 in _way_to(side, place[0], place[1], place[2]):
				if at.distance_to(hole) < 0.05 and at.y > hole.y + 0.002:
					check(false, "%s: %.0f mm over the hole at %.3v" % [place, (at.y - hole.y) * 1000.0, at])
					break
	CableMath.forget_things()


func test_from_every_place_in_the_hut_it_goes_round_the_boxes() -> void:
	_enter_the_mill()
	check(_places("office").size() > 40, "the converter can hang in many places")
	for place: Array in _places("office"):
		var path: PackedVector3Array = _way_to("office", place[0], place[1], place[2])
		check(not _touches(path, FIBRE_BOX), "%s: through the fibre company's box" % [place])
		check(not _touches(path, SWITCH_BOX), "%s: through the box with the switch" % [place])
	CableMath.forget_things()


func test_under_the_switch_it_goes_down_beside_the_box() -> void:
	_enter_the_mill()
	for along: int in [560, 666, 760, 874]:
		equal(MillGlass.why_not_there("office_east", along, 300), "", "a converter can hang under the box at %d" % along)
		var path: PackedVector3Array = _way_to("office", "office_east", along, 300)
		check(not _touches(path, SWITCH_BOX) and not _touches(path, FIBRE_BOX), "it goes past the boxes to %d" % along)
	CableMath.forget_things()


func test_no_point_is_in_a_wall_and_in_the_hut_none_is_far_from_one() -> void:
	_enter_the_mill()
	for side: String in HOUSES:
		var room: AABB = HOUSES[side][2]
		for place: Array in _places(side):
			for at: Vector3 in _way_to(side, place[0], place[1], place[2]):
				var free: float = minf(minf(at.x - room.position.x, room.end.x - at.x), minf(at.z - room.position.z, room.end.z - at.z))
				if free < RADIUS:
					check(false, "%s %s: in the wall at %.3v" % [side, place, at])
					break
				if side == "office" and free > 0.10:
					check(false, "%s: hangs %.2f m out in the room at %.3v" % [place, free, at])
					break
	CableMath.forget_things()


func test_the_same_way_every_time() -> void:
	_enter_the_mill()
	var once: PackedVector3Array = _way_to("office", "office_south", 40, 1100)
	var other: PackedVector3Array = _way_to("office", "office_east", 666, 300)
	equal(_way_to("office", "office_south", 40, 1100), once, "asked again it is the same")
	check(once != other, "another place has another way")
	CableMath.forget_things()
