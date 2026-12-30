extends RefCounted
## The way a cable takes along a floor or a table: round what stands there, never through it.
##
## What it goes round has its box, or several, in the meta META, in its own measures: a chair, a cabinet, the case of a computer.
## Seen from above it is a walk from corner to corner, the shortest there is.

const META := "cable_round"
## A cupboard without a door in front: what goes from one place in it to another stays in there.
const OPEN := "cable_open"
const PAST := 0.032          ## how far from a thing the cable turns its corner
const TOUCH := 0.012         ## nearer than this it is in the way
const CORNER := 0.030        ## how far from a corner the bend begins

## What stands in the room now: [from the room to the thing, its box, its lowest point, its highest, is it an open cupboard].
static var things: Array[Array] = []


static func things_in(room: Node) -> Array[Array]:
	var out: Array[Array] = []
	for node: Node in room.find_children("*", "Node3D", true, false):
		var thing := node as Node3D
		if not thing.has_meta(META) or not thing.is_visible_in_tree():
			continue
		var boxes: Variant = thing.get_meta(META)
		for box: AABB in (boxes if boxes is Array else [boxes]) as Array:
			var standing: AABB = thing.global_transform * box
			out.append([thing.global_transform.affine_inverse(), box, standing.position.y, standing.end.y, thing.has_meta(OPEN)])
	return out


## Where it turns between two points, seen from above. Nothing when it is free to go straight. `rest_at` tells how high a
## cable lies at a point: what stands on the table is not in the way of one on the floor.
static func between(from: Vector3, to: Vector3, rest_at: Callable) -> PackedVector2Array:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var near: Array[Array] = []
	for thing: Array in things:
		var middle: Vector3 = (thing[0] as Transform3D).affine_inverse() * (thing[1] as AABB).get_center()
		var rest: float = rest_at.call(middle.x, middle.z)
		if rest > float(thing[3]) - 0.004 or rest < float(thing[2]) - 0.060:
			continue
		# Inside a cupboard from one end to the other. A plug can stick out of its open front a little.
		if thing.size() > 4 and bool(thing[4]) and ((_is_in(thing, a) and _is_in(thing, b, 0.080)) or (_is_in(thing, a, 0.080) and _is_in(thing, b))):
			continue
		near.append(thing)
	if near.is_empty():
		return PackedVector2Array()
	# One that begins or ends at the thing itself, such as a computer on a trolley, comes out of it on the nearest side first.
	var from_out: Vector2 = _out_of(a, near)
	var to_out: Vector2 = _out_of(b, near)
	var ends := PackedVector2Array()
	if from_out != a:
		ends.append(from_out)
	if _free(from_out, to_out, near):
		if to_out != b:
			ends.append(to_out)
		return ends
	# Only what is really in the way is looked at: a class room has sixty things in it.
	var met: Array[Array] = []
	var way := PackedVector2Array()
	for time: int in 24:
		var line := PackedVector2Array([from_out])
		line.append_array(way)
		line.append(to_out)
		# Closed in, because a corner lies inside the thing beside it: then it goes round that one too.
		var is_shut: bool = way.is_empty() and not met.is_empty()
		var more: Array[Array] = near.filter(func(thing: Array) -> bool: return not met.any(func(old: Array) -> bool: return is_same(old, thing)) and (_blocks(thing, line) or (is_shut and _has_a_corner(thing, met))))
		if more.is_empty():
			break
		met.append_array(more)
		way = _shortest(_corners(from_out, to_out, met, near), met)
	ends.append_array(way)
	if to_out != b:
		ends.append(to_out)
	return ends


## Does a corner that a cable would turn at lie inside this one?
static func _has_a_corner(thing: Array, met: Array[Array]) -> bool:
	for other: Array in met:
		for spot: Vector2 in _round(other):
			if _is_in(thing, spot):
				return true
	return false


static func _blocks(thing: Array, line: PackedVector2Array) -> bool:
	var alone: Array[Array] = [thing]
	for i: int in line.size() - 1:
		if not _free(line[i], line[i + 1], alone):
			return true
	return false


## Where a cable can turn: the two ends, and a little outside every corner of these things that is not inside another.
static func _corners(from: Vector2, to: Vector2, met: Array[Array], near: Array[Array]) -> PackedVector2Array:
	var spots := PackedVector2Array([from, to])
	for thing: Array in met:
		for spot: Vector2 in _round(thing):
			if _allowed(spot) and not near.any(func(other: Array) -> bool: return _is_in(other, spot)):
				spots.append(spot)
	return spots


static func _round(thing: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var box: AABB = (thing[1] as AABB).grow(PAST)
	var back: Transform3D = (thing[0] as Transform3D).affine_inverse()
	for corner: Vector2 in [Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.position.z), Vector2(box.end.x, box.end.z), Vector2(box.position.x, box.end.z)]:
		var at: Vector3 = back * Vector3(corner.x, box.position.y, corner.y)
		out.append(Vector2(at.x, at.z))
	return out


static func _out_of(end: Vector2, near: Array[Array]) -> Vector2:
	for thing: Array in near:
		if not _is_in(thing, end):
			continue
		var at: Vector3 = (thing[0] as Transform3D) * Vector3(end.x, float(thing[2]), end.y)
		var box: AABB = (thing[1] as AABB).grow(PAST)
		var back: Transform3D = (thing[0] as Transform3D).affine_inverse()
		var best := end
		var far: float = INF
		for side: Vector3 in [Vector3(box.position.x, at.y, at.z), Vector3(box.end.x, at.y, at.z), Vector3(at.x, at.y, box.position.z), Vector3(at.x, at.y, box.end.z)]:
			var there: Vector3 = back * side
			var spot := Vector2(there.x, there.z)
			if spot.distance_to(end) < far and _allowed(spot) and not near.any(func(other: Array) -> bool: return _is_in(other, spot)):
				far = spot.distance_to(end)
				best = spot
		return best
	return end


## Where the floor ends: no cable turns a corner behind a wall. Set by the room, together with the rest.
static var floors: Array[Rect2] = []


static func _allowed(spot: Vector2) -> bool:
	return floors.is_empty() or floors.any(func(floor_here: Rect2) -> bool: return floor_here.has_point(spot))


static func _is_in(thing: Array, spot: Vector2, near: float = TOUCH) -> bool:
	var at: Vector3 = (thing[0] as Transform3D) * Vector3(spot.x, float(thing[2]), spot.y)
	var box: AABB = thing[1]
	return at.x > box.position.x - near and at.x < box.end.x + near and at.z > box.position.z - near and at.z < box.end.z + near


static func _free(a: Vector2, b: Vector2, near: Array[Array]) -> bool:
	for thing: Array in near:
		var to: Transform3D = thing[0]
		var box: AABB = thing[1]
		var from: Vector3 = to * Vector3(a.x, float(thing[2]), a.y)
		var way: Vector3 = to * Vector3(b.x, float(thing[2]), b.y) - from
		var enter: float = 0.0
		var leave: float = 1.0
		for axis: int in [0, 2]:
			var low: float = box.position[axis] - TOUCH - from[axis]
			var high: float = box.end[axis] + TOUCH - from[axis]
			if absf(way[axis]) < 0.00001:
				if low > 0.0 or high < 0.0:
					enter = 2.0
				continue
			enter = maxf(enter, minf(low / way[axis], high / way[axis]))
			leave = minf(leave, maxf(low / way[axis], high / way[axis]))
		if enter < leave:
			return false
	return true


static func _shortest(spots: PackedVector2Array, near: Array[Array]) -> PackedVector2Array:
	var far := PackedFloat32Array()
	var before := PackedInt32Array()
	var done := PackedByteArray()
	far.resize(spots.size())
	far.fill(INF)
	before.resize(spots.size())
	before.fill(-1)
	done.resize(spots.size())
	far[0] = 0.0
	while true:
		var here: int = -1
		for i: int in spots.size():
			if done[i] == 0 and far[i] < INF and (here < 0 or far[i] + spots[i].distance_to(spots[1]) < far[here] + spots[here].distance_to(spots[1])):
				here = i
		if here < 0:
			return PackedVector2Array()     # closed in: it goes straight, as before
		if here == 1:
			break
		done[here] = 1
		for i: int in spots.size():
			var there: float = far[here] + spots[here].distance_to(spots[i])
			if done[i] == 0 and there < far[i] and _free(spots[here], spots[i], near):
				far[i] = there
				before[i] = here
	var way := PackedVector2Array()
	var at: int = before[1]
	while at > 0:
		way.append(spots[at])
		at = before[at]
	way.reverse()
	return way


## The same way with its corners rounded, and `count` + 1 points at even distances along it.
static func even(from: Vector2, turns: PackedVector2Array, to: Vector2, count: int) -> PackedVector2Array:
	var line := PackedVector2Array([from])
	for i: int in turns.size():
		var last: Vector2 = turns[i - 1] if i > 0 else from
		var next: Vector2 = turns[i + 1] if i + 1 < turns.size() else to
		var enter: Vector2 = turns[i].move_toward(last, minf(CORNER, turns[i].distance_to(last) * 0.45))
		var leave: Vector2 = turns[i].move_toward(next, minf(CORNER, turns[i].distance_to(next) * 0.45))
		for j: int in 6:
			var t: float = float(j) / 5.0
			line.append(enter.lerp(turns[i], t).lerp(turns[i].lerp(leave, t), t))
	line.append(to)
	var gone := PackedFloat32Array([0.0])
	for i: int in range(1, line.size()):
		gone.append(gone[i - 1] + line[i].distance_to(line[i - 1]))
	var out := PackedVector2Array()
	var at: int = 0
	for i: int in count + 1:
		var along: float = gone[gone.size() - 1] * float(i) / float(count)
		while at < line.size() - 2 and gone[at + 1] < along:
			at += 1
		var piece: float = gone[at + 1] - gone[at]
		out.append(line[at].lerp(line[at + 1], clampf((along - gone[at]) / piece, 0.0, 1.0) if piece > 0.0 else 0.0))
	return out


static func length_of(from: Vector2, turns: PackedVector2Array, to: Vector2) -> float:
	var out: float = 0.0
	var last: Vector2 = from
	for turn: Vector2 in turns:
		out += last.distance_to(turn)
		last = turn
	return out + last.distance_to(to)
