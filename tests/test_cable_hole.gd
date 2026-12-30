extends "res://tests/case.gd"
## A cable from the top of the reception desk to the switch under it goes through the hole, and
## nowhere else through the desk.

const DESK := Rect2(-2.30, 1.13, 1.80, 0.86)
const HOLE := Vector3(-1.74, 0.72, 1.715)
const UNDER := Vector3(-1.075, 0.03, 1.22)


func _through(points: PackedVector3Array) -> Array[float]:
	var out: Array[float] = []
	for i: int in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		if (a.y - 0.70) * (b.y - 0.70) < 0.0 and DESK.has_point(Vector2(a.x, a.z)):
			out.append(Vector2(a.x - HOLE.x, a.z - HOLE.z).length())
	return out


func test_only_through_the_hole() -> void:
	var before: Array[Array] = CableMath.surfaces.duplicate()
	CableMath.surfaces.assign([[Rect2(-2.30, 1.13, 1.80, 0.74), 0.72], [Rect2(-2.30, 1.66, 1.82, 0.34), 1.105], [Rect2(-2.28, 0.02, 0.45, 0.66), 1.30]])
	CableMath.holes.assign([[DESK, HOLE, Vector3(-1.05, 0.72, 1.60)]])
	for from: Vector3 in [Vector3(-1.95, 0.76, 1.44), Vector3(-0.72, 1.12, 1.72)]:
		for turned: bool in [false, true]:
			var points: PackedVector3Array = CableMath.hang(UNDER, Vector3.FORWARD, from, Vector3.FORWARD, 1.6, 0.003) if turned \
					else CableMath.hang(from, Vector3.FORWARD, UNDER, Vector3.FORWARD, 1.6, 0.003)
			var crossed: Array[float] = _through(points)
			check(crossed.size() == 1 and crossed[0] < 0.05, "from %s it goes through the hole once, got %s" % [from, crossed])
	var cabinet: PackedVector3Array = CableMath.hang(Vector3(-1.95, 1.33, 0.60), Vector3.BACK, UNDER, Vector3.FORWARD, 1.8, 0.003)
	check(_through(cabinet).is_empty(), "from the cabinet it goes in under the desk")
	CableMath.holes.clear()
	CableMath.surfaces.assign(before)
