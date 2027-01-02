class_name CableMath
extends RefCounted
## How a cable hangs between two points, and what it rests on.

## Flat places a cable can lie on: [Rect2 in x and z, height]. Set by the room.
static var surfaces: Array[Array] = []
## Places where a cable goes straight down behind something before it goes anywhere else:
## {name: [AABB that the end is in, the gap it goes down through, where it meets the floor]}. Where the way out is
## narrower it is given point by point instead: [AABB, the points, which table it is, the number of the point that lies on
## what the table's sockets are in]. Two ends at one table meet up there and never go down to the floor.
static var drops: Dictionary[String, Array] = {}
## Desks with a hole for the cables: [Rect2 of the desk in x and z, the hole, a point on the desk in
## front of it]. A cable from the top to what stands under it goes through the hole. Set by the room.
static var holes: Array[Array] = []
## Rings and glands in the side of something: [the space behind it, the point just outside the hole, the point just inside it].
## A cable from anywhere else to what is in that space goes through the hole. Set by the room.
static var gates: Array[Array] = []
## Boxes that hang on a wall: [the box, which way its front looks, whether its front is open so that cables come out of it,
## the openings in its sides, and where its door hangs]. A cable that would go through one goes past in front of it, or round an open one and in from
## under its front. Set by the room.
static var fronts: Array[Array] = []
## Rooms that a fibre comes into: [the room, how high it is led along the walls or 0 where it only hangs from its hole, the boxes of
## what is on the walls and in front of them]. Set by the room in the meta "fibre_walls". Only fall() reads it.
static var fibre_walls: Array[Array] = []
## The cases of the devices a cable goes round: [from the room to the case, its box, the height of its lid, of its
## bottom]. Set by the room with set_cases(). A place without any has its cables as they always were.
static var cases: Array[Array] = []
## Goes up when the cases are other ones, so that every cable is laid again.
static var laid_out: int = 0
## Ways round things that have been found already, by where they begin and end.
static var _ways: Dictionary[String, PackedVector2Array] = {}
## The ways fibres have been led already, by where they begin and end.
static var _falls: Dictionary[String, PackedVector3Array] = {}

const Way := preload("res://game/cables/cable_way.gd")
const CASE_META := "cable_case"
const EDGE := 0.016           ## how far past the edge of a table it still lies level, so that it does not cut the edge
const IN_FRONT := 0.012       ## how far from the front of a box on the wall a cable goes past it
const CLEAR := 0.010          ## what is left free round a case
const STUB := 0.035           ## how far a cable goes straight out of its plug
const STUB_ROUND := 0.055     ## the same where it has to come round a case into a socket at the front
const FINE := 0.012            ## how close its points are there
const BEND := 0.020           ## how tightly a cable that comes from behind turns round into its plug
const BEND_REACH := 0.14      ## how far back such a turn holds it up


const ON_WALL := 0.025         ## how far from a wall a fibre is led along it
const OFF_WALL := 0.062        ## the same just above its plug, where something flat is on the wall
const BESIDE := 0.045          ## how far beside a thing it goes down
const HOLE_OUT := 0.010        ## how far in front of its wall the hole of a fibre is
const PLUG_OUT := 0.0602       ## how far in front of its wall a fibre comes out of the plug in a converter
const FIBRE_FREE := 0.0044     ## half the thickness of a fibre, and what is left free round it

## The cases that stand in a room now. A model that takes up room has its box in the meta CASE_META.
static func cases_in(room: Node) -> Array[Array]:
	var out: Array[Array] = []
	for node: Node in room.find_children("*", "Node3D", true, false):
		var model := node as Node3D
		if not model.has_meta(CASE_META) or not model.is_visible_in_tree():
			continue
		var box: AABB = model.get_meta(CASE_META)
		out.append([model.global_transform.affine_inverse(), box, model.global_position.y + box.end.y, model.global_position.y + box.position.y])
	return out


## What stands in the room and where its cables may lie. Called when a place is shown, and when something in it has moved.
static func look_round(room: Node) -> void:
	set_cases(cases_in(room))
	for key: String in drops.keys():
		if key.begins_with("room: "):
			drops.erase(key)
	var gaps: Dictionary = room.get_meta("cable_drops", {})
	for key: String in gaps:
		drops["room: " + key] = gaps[key]
	var on_walls: Array[Array] = []
	on_walls.assign(room.get_meta("cable_fronts", []) as Array)
	if on_walls != fronts:
		fronts = on_walls
		laid_out += 1
	var led: Array[Array] = []
	led.assign(room.get_meta("fibre_walls", []) as Array)
	if led != fibre_walls:
		fibre_walls = led
		_falls.clear()
		laid_out += 1
	var now: Array[Array] = Way.things_in(room)
	if now == Way.things:
		return
	Way.things.assign(now)
	Way.floors.assign(room.get_meta("cable_floors", []) as Array)
	_ways.clear()
	laid_out += 1


## Back to the garage, and into another game: what belongs to the place somebody was in last is gone. It is kept here and not in the scene, so it outlives the game.
static func in_garage(garage: Node) -> void:
	surfaces.assign(garage.get_meta("cable_surfaces", []) as Array)
	holes.clear()
	gates.clear()
	forget_things()


## Nothing stands anywhere: for a place without any of this.
static func forget_things() -> void:
	set_cases([])
	fronts = []
	fibre_walls = []
	_falls.clear()
	Way.things.clear()
	Way.floors.clear()
	_ways.clear()


static func set_cases(now: Array[Array]) -> void:
	if now == cases:
		return
	cases.assign(now)
	laid_out += 1


## The height of the lid over which this point is, or 0. Nothing goes in under a case, only past one that
## stands far above.
static func _lid_at(x: float, z: float, from_y: float) -> float:
	var best: float = 0.0
	for case: Array in cases:
		if float(case[2]) <= best or float(case[3]) > from_y + 0.10:
			continue
		var at: Vector3 = (case[0] as Transform3D) * Vector3(x, 0, z)
		var box: AABB = case[1]
		if at.x > box.position.x - CLEAR and at.x < box.end.x + CLEAR and at.z > box.position.z - CLEAR and at.z < box.end.z + CLEAR:
			best = case[2]
	return best


static func _goes_over_a_case(from: Vector3, to: Vector3) -> bool:
	if cases.is_empty():
		return false
	var flat: float = Vector2(to.x - from.x, to.z - from.z).length()
	var count: int = clampi(ceili(flat / FINE), 1, 300)
	for i: int in count + 1:
		var p: Vector3 = from.lerp(to, float(i) / float(count))
		if _lid_at(p.x, p.z, maxf(from.y, to.y)) > 0.0:
			return true
	return false


## `beneath` is a desk the cable goes under, so that its top is no place to lie on.
static func height_under(x: float, z: float, from_y: float, beneath: Rect2 = Rect2(), over_lids: bool = true) -> float:
	var best: float = 0.0
	for surface: Array in surfaces:
		var rect: Rect2 = surface[0]
		if beneath.has_area() and beneath.has_point(rect.get_center()):
			continue
		var y: float = surface[1]
		if y <= from_y + 0.03 and y > best and rect.grow(EDGE).has_point(Vector2(x, z)):
			best = y
	return maxf(best, _lid_at(x, z, from_y)) if over_lids and not cases.is_empty() else best


## Points for a cable draped from a to b. It drops from each end to whatever is under
## it (bench, table or floor), lies there, and climbs to the other end. Where a bench or
## a table ends it rounds the edge and falls in a curve. `out_a` and `out_b` are the
## directions the cable leaves each end, so it does not bend sharply at the boot. `length`
## only matters by how much longer it is than the straight line: the extra lifts or lowers
## the middle a little, which is what lets a cable swing and settle.
static func hang(a: Vector3, out_a: Vector3, b: Vector3, out_b: Vector3, length: float, radius: float) -> PackedVector3Array:
	var points: PackedVector3Array = _hang(a, out_a, b, out_b, length, radius)
	for front: Array in fronts:
		if _is_cut_by(points, front, radius):
			points = _round_the_box(a, out_a, b, out_b, length, radius, front) if front[2] else _past_the_front(points, front, radius)
	return points


## A stiff, light cable from the hole at `b` to a plug in a converter on a wall. It falls straight down and comes up into the plug in
## a wide bow. Where something is in the way, or the room has it led along its walls, it is led there and goes down beside the converter.
static func fall(plug: Vector3, out_plug: Vector3, b: Vector3, out_b: Vector3) -> PackedVector3Array:
	for room: Array in fibre_walls:
		if not (room[0] as AABB).grow(0.05).has_point(b):
			continue
		var key: String = "%.4v %.3v %.4v %.3v" % [plug, out_plug, b, out_b]
		if not _falls.has(key):
			if _falls.size() > 60:
				_falls.clear()
			_falls[key] = _led_along(plug, out_plug, b, out_b, room)
		return _falls[key].duplicate()
	return _straight_down(plug, out_plug, b, out_b)


static func _straight_down(plug: Vector3, out_plug: Vector3, b: Vector3, out_b: Vector3) -> PackedVector3Array:
	# Out of the plug the way that points, and then it hangs down from there.
	var a: Vector3 = plug + out_plug * 0.030 + Vector3.DOWN * 0.030
	var from: Vector3 = b + Vector3(out_b.x, 0, out_b.z).normalized() * 0.014
	var top: float = minf(a.y, b.y - 0.03)
	var points := PackedVector3Array([b, from])
	# Close together at first. With one long piece after the short one the curve swings up out of the hole before it falls.
	var piece: float = 0.012
	var y: float = from.y - piece
	while y > top + 0.02:
		points.append(Vector3(from.x, y, from.z))
		piece *= 1.8
		y -= minf(piece, 0.25)
	from.y = top
	points.append(from)
	points.append_array(_bow(from, a))
	points.append_array([plug + out_plug * 0.018, plug])
	points.reverse()
	return points


## Round from the lower end of what hangs down, `from`, to `a` under the plug. Without `from` itself.
static func _bow(from: Vector3, a: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array()
	var to := Vector3(a.x, from.y, a.z)
	var deep: float = clampf(from.distance_to(to) * 0.45, 0.05, 0.13)
	for i: int in range(1, 11):
		var turn: float = PI * i / 10.0
		points.append(from.lerp(to, 0.5 - 0.5 * cos(turn)) + Vector3.DOWN * deep * sin(turn))
	if a.y - from.y > 0.02:
		points.append(a)
	return points


## The first way that is free of everything on the walls, shortest first. When none is, the one that touches least.
static func _led_along(plug: Vector3, out_plug: Vector3, b: Vector3, out_b: Vector3, room: Array) -> PackedVector3Array:
	var wall_out: Vector3 = Vector3(out_b.x, 0, out_b.z).normalized()
	var plug_wall: Vector3 = Vector3(out_plug.x, 0, out_plug.z).normalized()
	var right: Vector3 = Vector3.UP.cross(plug_wall)
	# The converter is in the way too: its corners, from the plug.
	var case := AABB(plug - plug_wall * PLUG_OUT - right * 0.019 + Vector3.DOWN * 0.011, Vector3.ZERO)
	case = case.expand(plug - plug_wall * 0.0342 + right * 0.051 + Vector3.UP * 0.070)
	var on_walls: Array = room[2]
	var boxes: Array[AABB] = [case]
	for box: AABB in on_walls:
		boxes.append(box)
	var best: PackedVector3Array = _straight_down(plug, out_plug, b, out_b)
	var least: int = _touches(best, boxes)
	var facing: float = wall_out.dot(plug_wall)
	if facing < -0.5:
		return best       # on the wall across the room
	# It is measured along the walls from under the hole. At `corner` it goes on along the other wall, when the plug is on that.
	var is_one_wall: bool = facing > 0.5
	var start: Vector3 = b - wall_out * HOLE_OUT
	var along: Vector3 = Vector3.UP.cross(wall_out) if is_one_wall else -plug_wall
	if is_one_wall and (plug - b).dot(along) < 0.0:
		along = -along
	var corner: float = INF if is_one_wall else (plug - plug_wall * PLUG_OUT - b).dot(along)
	var far: float = (plug - b).dot(along) if is_one_wall else corner + (plug - start).dot(wall_out)
	var run: float = room[1]
	if far < 0.35 or run == 0.0:
		if least == 0:
			return best
	else:
		least = 1000000
	if run == 0.0:
		run = b.y - 0.045
	var on_plug_wall: Vector3 = along if is_one_wall else wall_out
	var turn: Vector3 = start if is_one_wall else start + along * corner
	var at: Callable = func(gone: float, off: float, y: float) -> Vector3:
		var spot: Vector3 = start + along * gone + wall_out * off if gone < corner else turn + plug_wall * off + wall_out * (gone - corner)
		return Vector3(spot.x, y, spot.z)
	var a: Vector3 = plug + out_plug * 0.030 + Vector3.DOWN * 0.030
	var top: float = minf(a.y, run)
	var comes_from_right: bool = right.dot(on_plug_wall) < 0.0
	var near: float = far - (0.066 if comes_from_right else 0.035)
	var past: float = far + (0.035 if comes_from_right else 0.066)
	# [where it goes down, where it comes to the plug, how high over its lower end it goes from the one to the other, how far off the wall there]
	var tries: Array[Array] = []
	for off: float in [ON_WALL, OFF_WALL]:
		tries.append([near, near, 0.0, off])
		tries.append([past, past, 0.0, off])
	for down: float in _beside(on_walls, start, along, wall_out, turn, plug_wall, corner, far):
		for higher: float in [0.06, 0.0]:
			for off: float in [ON_WALL, OFF_WALL]:
				tries.append([down, near if down < far else past, higher, off])
	for each: Array in tries:
		var down: float = each[0]
		var to: float = each[1]
		var off: float = each[3]
		var points := PackedVector3Array([b, b + wall_out * 0.020])
		var is_long: bool = absf(down) > 0.25
		if is_long:
			# Out over the black cable that comes in beside it, and then in to the wall.
			points.append_array([at.call(0.03, 0.036, run + 0.012), at.call(0.05, 0.040, run), at.call(0.12, 0.040, run), at.call(0.19, ON_WALL, run)])
		else:
			points.append(at.call(0.0, ON_WALL, b.y - 0.02))
			if top < run - 0.1:
				points.append(at.call(0.0, ON_WALL, run))
		if down >= corner:
			points.append(_in_the_corner(turn, wall_out, plug_wall, run))
		points.append(at.call(down, ON_WALL, run if is_long or top < run - 0.1 else top))
		if down != to:
			var low: float = maxf(top + float(each[2]), 0.1)
			points.append(at.call(down, ON_WALL, low))
			if (down < corner) != (to < corner):
				points.append(_in_the_corner(turn, wall_out, plug_wall, low))
			points.append(at.call(to, ON_WALL, low))
		var last: float = points[points.size() - 1].y
		if off > ON_WALL and last - top > 0.16:
			points.append(at.call(to, off, top + 0.15))
		if last - top > 0.005:
			points.append(at.call(to, off, top))
		points = _bent(points)
		points.append_array(_bow(points[points.size() - 1], a))
		points.append_array([plug + out_plug * 0.018, plug])
		var touched: int = _touches(points, boxes)
		if touched < least:
			points.reverse()
			best = points
			least = touched
		if touched == 0:
			break
	return best


static func _in_the_corner(corner: Vector3, one_out: Vector3, other_out: Vector3, y: float) -> Vector3:
	var spot: Vector3 = corner + (one_out + other_out) * ON_WALL
	return Vector3(spot.x, y, spot.z)


## The places beside what is on the walls where a fibre can go down, measured along the walls. Of ways that are as long as each other,
## the one that stays up longest comes first.
static func _beside(boxes: Array, start: Vector3, along: Vector3, wall_out: Vector3, turn: Vector3, plug_wall: Vector3, corner: float, far: float) -> PackedFloat32Array:
	var walls: Array[Array] = [[start, along, wall_out, 0.0]]
	if corner != INF:
		walls.append([turn, wall_out, plug_wall, corner])
	var out: Array[float] = []
	for box: AABB in boxes:
		for wall: Array in walls:
			var from: Vector3 = box.position - (wall[0] as Vector3)
			var to: Vector3 = box.end - (wall[0] as Vector3)
			var way: Vector3 = wall[1]
			if minf(from.dot(wall[2]), to.dot(wall[2])) > 0.05:
				continue
			for down: float in [minf(from.dot(way), to.dot(way)) - BESIDE + float(wall[3]), maxf(from.dot(way), to.dot(way)) + BESIDE + float(wall[3])]:
				if corner == INF or (down > corner + 0.03 if float(wall[3]) > 0.0 else down > 0.02 and down < corner - 0.03):
					out.append(down)
	out.sort_custom(func(one: float, other: float) -> bool: return absf(one) + 1.01 * absf(far - one) < absf(other) + 1.01 * absf(far - other))
	return PackedFloat32Array(out)


## The same way with its corners rounded. It never swings out past them. What goes through the hole, and the end over the bow, stay.
static func _bent(stops: PackedVector3Array) -> PackedVector3Array:
	var line := PackedVector3Array()
	for i: int in stops.size() - 1:
		var pieces: int = maxi(1, ceili(stops[i].distance_to(stops[i + 1]) / 0.016))
		for k: int in pieces:
			line.append(stops[i].lerp(stops[i + 1], float(k) / float(pieces)))
	line.append(stops[stops.size() - 1])
	var gone := PackedFloat32Array([0.0])
	for i: int in line.size() - 1:
		gone.append(gone[i] + line[i].distance_to(line[i + 1]))
	var length: float = gone[gone.size() - 1]
	for time: int in 8:
		var before: PackedVector3Array = line.duplicate()
		for i: int in range(1, line.size() - 1):
			if gone[i] > 0.0205 and length - gone[i] > 0.030:
				line[i] = (before[i - 1] + before[i] * 2.0 + before[i + 1]) * 0.25
	return line


## In how many places the cable, as it is drawn, is in one of these boxes. Its hole and its plug do not count.
static func _touches(points: PackedVector3Array, boxes: Array[AABB]) -> int:
	var line: PackedVector3Array = CableRun.smooth_path(points, 0.008)
	var whole := AABB(line[0], Vector3.ZERO)
	for spot: Vector3 in line:
		whole = whole.expand(spot)
	var near: Array[AABB] = []
	for box: AABB in boxes:
		if box.grow(FIBRE_FREE).intersects(whole):
			near.append(box.grow(FIBRE_FREE))
	var count: int = 0
	for spot: Vector3 in line:
		if spot.distance_to(line[0]) < 0.033 or spot.distance_to(line[line.size() - 1]) < 0.033:
			continue
		for box: AABB in near:
			if box.has_point(spot):
				count += 1
	return count


## Does it go through the sides, the top or the bottom of this box on the wall? Out of an open front is no harm.
static func _is_cut_by(points: PackedVector3Array, front: Array, radius: float) -> bool:
	var box: AABB = (front[0] as AABB).grow(radius + 0.002)
	var last: Vector3 = points[points.size() - 1]
	if not front[2] and (box.has_point(points[0]) or box.has_point(last)):
		return false
	var out: Vector3 = front[1]
	var core: AABB = box.grow(-0.012)
	core = core.expand(core.get_center() + out * 0.5)
	core = core.expand(core.get_center() - out * 0.5)
	for i: int in points.size() - 1:
		var pieces: int = maxi(1, ceili(points[i].distance_to(points[i + 1]) / 0.008))
		for k: int in pieces:
			var at: Vector3 = points[i].lerp(points[i + 1], float(k) / float(pieces))
			if at.distance_to(points[0]) <= STUB or at.distance_to(last) <= STUB:
				continue
			if front.size() > 4 and (front[4] as AABB).has_point(at):
				return true
			if box.has_point(at) and not core.has_point(at) and not (front.size() > 3 and (front[3] as Array).any(func(gap: AABB) -> bool: return gap.has_point(at))):
				return true
	return false


## Between what is in or near an open box on the wall and anything else: out of its front, or down beside it, and on from there.
static func _round_the_box(a: Vector3, out_a: Vector3, b: Vector3, out_b: Vector3, length: float, radius: float, front: Array) -> PackedVector3Array:
	var from: PackedVector3Array = _to_below(a, out_a, b, radius, front)
	var to: PackedVector3Array = _to_below(b, out_b, a, radius, front)
	if from.size() > 1 and to.size() > 1:
		to.reverse()
		from.append_array(to)
		return _eased(from)
	if from.size() < 2 and to.size() < 2:
		return _hang(a, out_a, b, out_b, length, radius)
	var is_first: bool = from.size() > 1
	var line: PackedVector3Array = from if is_first else to
	# Out into the room before it goes on, clear of the box and its door.
	var ahead: Vector3 = front[1]
	var face: float = maxf((front[0] as AABB).position.dot(ahead), (front[0] as AABB).end.dot(ahead)) + 0.03
	var low: Vector3 = line[line.size() - 1]
	if low.dot(ahead) < face - 0.02:
		low += ahead * (face - low.dot(ahead))
		line.append(low)
	var far: Vector3 = b if is_first else a
	# The floor of the box itself is no place to lie on: it goes by under it.
	var box: AABB = (front[0] as AABB).grow(0.02)
	var rest: PackedVector3Array = _drape(low, Vector3.DOWN, far, out_b if is_first else out_a, low.distance_to(far) * 1.16 + 0.10, radius,
			Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	line = _eased(line)
	line.append_array(rest.slice(1))
	if not is_first:
		line.reverse()
	return line


## From an end in the box, or on the wall beside, over or under it, to just below it. Only the end when it is somewhere else.
static func _to_below(end: Vector3, out: Vector3, other: Vector3, radius: float, front: Array) -> PackedVector3Array:
	var box: AABB = front[0]
	var ahead: Vector3 = front[1]
	var side := Vector3(absf(ahead.z), 0, absf(ahead.x))
	var face: float = maxf(box.position.dot(ahead), box.end.dot(ahead)) + radius + IN_FRONT
	var middle: float = box.get_center().dot(side)
	var half: float = box.size.dot(side) * 0.5
	var low: float = box.position.y - 0.055
	# The plugs stand out of its front a little.
	var within: AABB = box.merge(AABB(box.position + ahead * 0.05, box.size))
	var points := PackedVector3Array([end])
	var off: float = end.dot(side) - middle
	if within.has_point(end):
		points.append(end + out * STUB)
		points.append(end + ahead * (face - end.dot(ahead)) + Vector3(0, -0.02, 0))
		points.append(end + ahead * (face - end.dot(ahead)) + Vector3(0, low - end.y, 0))
		return points
	if end.dot(ahead) > face or absf(off) > half + 0.80:
		return points
	points.append(end + out * STUB)
	if end.y < low + 0.06:
		# Under it: out from the wall, past the sockets there.
		points.append(end + out * STUB + ahead * (face - end.dot(ahead)) + Vector3(0, 0.02, 0))
		if within.has_point(other):
			points.append(Vector3(points[2].x, low - 0.02, points[2].z) + side * (clampf(off, -half, half) - off))
		return points
	var beside: float = off
	if absf(off) < half + 0.030:
		# Over it, or close beside it: along to the nearer edge, on the side the cable is going to.
		var way: float = signf(other.dot(side) - middle) if not within.has_point(other) else signf(off)
		beside = (way if way != 0.0 else 1.0) * (half + 0.040)
	var wall: Vector3 = end + ahead * 0.010
	if end.y > box.end.y and beside != off:
		points.append(Vector3(wall.x, box.end.y + 0.060, wall.z))
		points.append(Vector3(wall.x, box.end.y + 0.030, wall.z) + side * (beside - off))
	else:
		points.append(Vector3(wall.x, minf(end.y - 0.06, box.end.y), wall.z) + side * (beside - off))
	points.append(Vector3(wall.x, low, wall.z) + ahead * 0.022 + side * (beside - off))
	return points


## The same cable held out in front of the box where it would go through it.
static func _past_the_front(points: PackedVector3Array, front: Array, radius: float) -> PackedVector3Array:
	var box: AABB = (front[0] as AABB).grow(radius + IN_FRONT)
	var out: Vector3 = front[1]
	var face: float = maxf(box.position.dot(out), box.end.dot(out))
	var line := PackedVector3Array()
	for i: int in points.size() - 1:
		var pieces: int = maxi(1, ceili(points[i].distance_to(points[i + 1]) / 0.012))
		for k: int in pieces:
			line.append(points[i].lerp(points[i + 1], float(k) / float(pieces)))
	line.append(points[points.size() - 1])
	var last: int = line.size() - 1
	var gone := PackedFloat32Array([0.0])
	for i: int in last:
		gone.append(gone[i] + line[i].distance_to(line[i + 1]))
	# The plugs stay where they are, and what is beside the box begins to come out a hand before it.
	var push := PackedFloat32Array()
	push.resize(line.size())
	for i: int in line.size():
		var free: float = minf(gone[i], gone[last] - gone[i])
		if free > STUB * 0.6 and box.has_point(line[i]):
			push[i] = face - line[i].dot(out)
	var eased: PackedFloat32Array = push.duplicate()
	for i: int in line.size():
		if push[i] <= 0.0:
			continue
		for way: int in [-1, 1]:
			var j: int = i + way
			while j > 0 and j < last and absf(gone[j] - gone[i]) < 0.12:
				if minf(gone[j], gone[last] - gone[j]) > STUB * 0.6:
					eased[j] = maxf(eased[j], push[i] * (1.0 - smoothstep(0.0, 1.0, absf(gone[j] - gone[i]) / 0.12)))
				j += way
	for i: int in line.size():
		line[i] += out * eased[i]
	for time: int in 6:
		for i: int in range(1, last):
			if minf(gone[i], gone[last] - gone[i]) <= STUB * 0.6:
				continue
			var to: Vector3 = (line[i - 1] + line[i] * 2.0 + line[i + 1]) * 0.25
			if box.has_point(to):
				to += out * (face - to.dot(out))
			line[i] = to
	return line


static func _hang(a: Vector3, out_a: Vector3, b: Vector3, out_b: Vector3, length: float, radius: float) -> PackedVector3Array:
	for gate: Array in gates:
		var is_in: bool = (gate[0] as AABB).has_point(a)
		if is_in == (gate[0] as AABB).has_point(b):
			continue
		if is_in:
			var turned: PackedVector3Array = _by_the_gate(b, out_b, a, out_a, length, radius, gate)
			turned.reverse()
			return turned
		return _by_the_gate(a, out_a, b, out_b, length, radius, gate)
	for hole: Array in holes:
		var below_a: bool = _is_below(a, hole)
		if below_a == _is_below(b, hole):
			continue
		if below_a:
			var turned: PackedVector3Array = _by_the_hole(b, out_b, a, out_a, length, radius, hole)
			turned.reverse()
			return turned
		return _by_the_hole(a, out_a, b, out_b, length, radius, hole)
	var over: PackedVector3Array = _along_the_top(a, b)
	if not over.is_empty():
		return over
	# From a computer to the socket beside it there is no need for the floor.
	var beside: bool = a.distance_to(b) < 0.5 and (_narrow(a).is_empty() != _narrow(b).is_empty() or (not _narrow(a).is_empty() and int(_narrow(a)[3]) < 0 and int(_narrow(b)[3]) < 0))
	var before: PackedVector3Array = PackedVector3Array() if beside else _down_behind(a, out_a, radius)
	var after: PackedVector3Array = PackedVector3Array() if beside else _down_behind(b, out_b, radius)
	if before.is_empty() and after.is_empty():
		return _drape(a, out_a, b, out_b, length, radius)
	var from: Vector3 = a if before.is_empty() else before[before.size() - 1]
	var to: Vector3 = b if after.is_empty() else after[after.size() - 1]
	var along: Vector3 = ((to - from) * Vector3(1, 0, 1)).normalized()
	var middle: PackedVector3Array = _drape(from, out_a if before.is_empty() else along, to, out_b if after.is_empty() else -along,
			length, radius)
	var points: PackedVector3Array = before
	if not before.is_empty():
		middle.remove_at(0)
	if not after.is_empty():
		middle.remove_at(middle.size() - 1)
	points.append_array(middle)
	after.reverse()
	points.append_array(after)
	return points


## From outside to what is inside: to the hole, straight through it, and on.
static func _by_the_gate(from: Vector3, out_from: Vector3, to: Vector3, out_to: Vector3, length: float, radius: float, gate: Array) -> PackedVector3Array:
	var outer: Vector3 = gate[1]
	var inner: Vector3 = gate[2]
	var way: Vector3 = (inner - outer).normalized()
	var loose: float = (length - 0.10) / maxf(from.distance_to(to), 0.01)
	# A fourth number is how far out it comes straight, past what sits on the side beside the hole.
	var before: Vector3 = outer - way * (float(gate[3]) if gate.size() > 3 else 0.0)
	var points: PackedVector3Array = _drape(from, out_from, before, -way, from.distance_to(before) * loose + 0.10, radius, Rect2(), true)
	if gate.size() > 3:
		for i: int in 3:
			points.append(before.lerp(outer, float(i + 1) / 3.0))
	points.append(outer.lerp(inner, 0.5))
	points.append_array(_drape(inner, way, to, out_to, inner.distance_to(to) * loose + 0.10, radius, Rect2(), true))
	return points


static func _is_below(end: Vector3, hole: Array) -> bool:
	return end.y < (hole[1] as Vector3).y - 0.05 and (hole[0] as Rect2).has_point(Vector2(end.x, end.z))


## From something else to what stands under a desk: through the hole if it comes from the top of
## that desk, and in under it if it comes from anywhere else.
static func _by_the_hole(from: Vector3, out_from: Vector3, to: Vector3, out_to: Vector3, length: float, radius: float, hole: Array) -> PackedVector3Array:
	var desk: Rect2 = hole[0]
	var down: Vector3 = hole[1]
	if from.y < down.y - 0.05 or not desk.has_point(Vector2(from.x, from.z)):
		return _drape(from, out_from, to, out_to, length, radius, desk)
	var loose: float = (length - 0.10) / maxf(from.distance_to(to), 0.01)
	var stops: PackedVector3Array = [from]
	if from.y > down.y + 0.25:
		stops.append((hole[2] as Vector3) + Vector3(0, radius, 0))
	stops.append(down + Vector3(0, radius, 0))
	var points := PackedVector3Array([from])
	for i: int in stops.size() - 1:
		var along: Vector3 = ((stops[i + 1] - stops[i]) * Vector3(1, 0, 1)).normalized()
		var part: PackedVector3Array = _drape(stops[i], out_from if i == 0 else along, stops[i + 1], -along,
				stops[i].distance_to(stops[i + 1]) * loose + 0.10, radius, Rect2(), i > 0 or stops.size() == 2)
		points.append_array(part.slice(1))
	var under: Vector3 = down + Vector3(0, -0.05, 0)
	points.append_array(_drape(under, Vector3.DOWN, to, out_to, under.distance_to(to) * loose + 0.10, radius, desk, true))
	return points


## Between two ends at the same table: up out of the one gap, along the top and down into the other. Else nothing.
static func _along_the_top(a: Vector3, b: Vector3) -> PackedVector3Array:
	var from: Array = _narrow(a)
	var to: Array = _narrow(b)
	if from.is_empty() or to.is_empty() or from[2] != to[2] or int(from[3]) < 0:
		return PackedVector3Array()
	var stops := PackedVector3Array([a])
	stops.append_array((from[1] as PackedVector3Array).slice(0, int(from[3]) + 1))
	var down: PackedVector3Array = (to[1] as PackedVector3Array).slice(0, int(to[3]) + 1)
	down.reverse()
	stops.append_array(down)
	stops.append(b)
	return _eased(stops)


## The way out that is given point by point for this end, or nothing.
static func _narrow(end: Vector3) -> Array:
	var best: Array = []
	for key: String in drops:
		var region: AABB = drops[key][0]
		if drops[key][1] is PackedVector3Array and region.has_point(end) and (best.is_empty() or region.get_center().distance_to(end) < (best[0] as AABB).get_center().distance_to(end)):
			best = drops[key]
	return best


## The way down from an end that is in one of the `drops`, or nothing.
static func _down_behind(end: Vector3, out: Vector3, radius: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var narrow: Array = _narrow(end)
	if not narrow.is_empty():
		points.append(end)
		points.append_array(narrow[1] as PackedVector3Array)
		return _eased(points)
	for key: String in drops:
		var region: AABB = drops[key][0]
		if drops[key][1] is PackedVector3Array or not region.has_point(end):
			continue
		var gap: Vector3 = drops[key][1]
		var foot: Vector3 = drops[key][2]
		points.append(end)
		points.append(end + out * 0.010 + Vector3(0, -0.010, 0))
		points.append(gap + Vector3(0, 0.05, 0))
		points.append(gap + Vector3(0, -0.10, 0))
		points.append(Vector3(lerpf(gap.x, foot.x, 0.2), lerpf(gap.y, foot.y, 0.55), lerpf(gap.z, foot.z, 0.35)))
		points.append(Vector3(lerpf(gap.x, foot.x, 0.55), foot.y + 0.10, lerpf(gap.z, foot.z, 0.75)))
		points.append(Vector3(foot.x, foot.y + radius + 0.002, foot.z))
		return _eased(points)
	return points


## A curve through these points that never sinks lower than the two points it goes between.
static func _eased(stops: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([stops[0]])
	var last: int = stops.size() - 1
	for i: int in last:
		var b: Vector3 = stops[i]
		var c: Vector3 = stops[i + 1]
		var a: Vector3 = stops[i - 1] if i > 0 else b + (b - c)
		var d: Vector3 = stops[i + 2] if i + 2 <= last else c + (c - b)
		var to_c: float = sqrt(maxf(b.distance_to(c), 0.0001))
		var pieces: int = maxi(1, ceili(b.distance_to(c) / 0.02))
		for k: int in range(1, pieces + 1):
			var at: Vector3 = b.cubic_interpolate_in_time(c, a, d, float(k) / float(pieces), to_c, -sqrt(maxf(a.distance_to(b), 0.0001)), to_c + sqrt(maxf(c.distance_to(d), 0.0001)))
			at.y = maxf(at.y, minf(b.y, c.y))
			out.append(at)
	out[out.size() - 1] = stops[last]
	return out


## Does what it lies on end somewhere on the way?
static func _comes_past_an_edge(start: Vector3, turning: PackedVector2Array, finish: Vector3, top: float, beneath: Rect2) -> bool:
	var line := PackedVector2Array([Vector2(start.x, start.z)])
	line.append_array(turning)
	line.append(Vector2(finish.x, finish.z))
	var first: float = height_under(start.x, start.z, top, beneath)
	for i: int in line.size() - 1:
		var pieces: int = maxi(1, ceili(line[i].distance_to(line[i + 1]) / 0.05))
		for j: int in pieces:
			var at: Vector2 = line[i].lerp(line[i + 1], float(j + 1) / float(pieces))
			if absf(height_under(at.x, at.y, top, beneath) - first) > 0.02:
				return true
	return false


## Where a cable between these two points turns, to come past what stands between them.
static func _turns(start: Vector3, finish: Vector3, beneath: Rect2) -> PackedVector2Array:
	if Way.things.is_empty() or Vector2(finish.x - start.x, finish.z - start.z).length() < 0.05:
		return PackedVector2Array()
	var key: String = "%.2v %.2v %s" % [start, finish, beneath.position]
	if not _ways.has(key):
		if _ways.size() > 400:
			_ways.clear()
		var top: float = maxf(start.y, finish.y)
		_ways[key] = Way.between(start, finish, func(x: float, z: float) -> float: return height_under(x, z, top, beneath, false))
	return _ways[key]


## How much of a fall is left, 1 at the edge to 0 where it has landed. It leaves the
## edge level, falls steeply and lands level.
static func _fall(along: float, drop: float) -> float:
	var reach: float = 0.10 + 0.30 * drop
	if along >= reach:
		return 0.0
	var t: float = along / reach
	return (1.0 - t * t) * (1.0 - t * t)


## How high a cable is that turns round into a plug at the height `level`, this far back from where it turns.
static func _turn(back: float, level: float, rest: float) -> float:
	if back < BEND:
		return level + BEND + sqrt(BEND * BEND - (BEND - back) * (BEND - back))
	if back > BEND + BEND_REACH:
		return rest
	var t: float = (back - BEND) / BEND_REACH
	return rest + maxf(level + 2.0 * BEND - rest, 0.0) * (1.0 - t * t) * (1.0 - t * t)


static func _drape(a: Vector3, out_a: Vector3, b: Vector3, out_b: Vector3, length: float, radius: float, beneath: Rect2 = Rect2(), tight: bool = false) -> PackedVector3Array:
	var turning: PackedVector2Array = _turns(a + out_a * STUB, b + out_b * STUB, beneath)
	var round_a_case: bool = turning.is_empty() and _goes_over_a_case(a + out_a * STUB, b + out_b * STUB)
	var stub: float = STUB_ROUND if round_a_case else STUB
	var start: Vector3 = a + out_a * stub
	var finish: Vector3 = b + out_b * stub
	# One that comes from behind the socket goes past it and turns back in, in a bend with some room in it.
	var ahead: Vector3 = ((finish - start) * Vector3(1, 0, 1)).normalized()
	var turns: Array[bool] = [round_a_case and ahead.dot(out_a) < -0.3, round_a_case and ahead.dot(out_b) > 0.3]
	var levels: Array[float] = [start.y, finish.y]
	if turns[0]:
		start.y += BEND
	if turns[1]:
		finish.y += BEND
	var flat: float = Way.length_of(Vector2(start.x, start.z), turning, Vector2(finish.x, finish.z))
	var loose: float = (length - 0.10) / maxf(a.distance_to(b), 0.01) - 1.0
	var top: float = maxf(start.y, finish.y)
	var fine: bool = round_a_case or _comes_past_an_edge(start, turning, finish, top, beneath)
	var count: int = clampi(int(flat / (FINE if fine else 0.03)), 8, 480 if fine else (240 if not turning.is_empty() else 120))
	# One that falls almost straight down needs its points close too, or its curve swings lower than the table it lands on.
	count = maxi(count, mini(int(absf(finish.y - start.y) / 0.02), 60))
	var step: float = flat / float(count)
	var plan: PackedVector2Array = Way.even(Vector2(start.x, start.z), turning, Vector2(finish.x, finish.z), count)
	var rest := PackedFloat32Array()
	for i: int in count + 1:
		rest.append(height_under(plan[i].x, plan[i].y, top, beneath) + radius)
	# It is held up at both ends, and at every edge where what it lies on ends.
	var held: Array[Vector2] = [Vector2(0.0, start.y), Vector2(flat, finish.y)]
	for i: int in count + 1:
		if (i > 0 and rest[i] - rest[i - 1] > 0.02) or (i < count and rest[i] - rest[i + 1] > 0.02):
			held.append(Vector2(step * float(i), rest[i]))
	var heights := PackedFloat32Array()
	for i: int in count + 1:
		var y: float = rest[i]
		for hold: Vector2 in held:
			var drop: float = hold.y - rest[i]
			if drop > 0.0:
				y = maxf(y, rest[i] + drop * _fall(absf(step * float(i) - hold.x), drop))
		for end: int in 2:
			if turns[end]:
				var back: float = step * float(i if end == 0 else count - i)
				y = maxf(y, _turn(back, levels[end], rest[i]))
		if i > 0 and i < count:
			# What lies under a board or runs through a ring has no room to swing up in.
			y = maxf(y - (maxf(loose - 0.16, 0.0) if tight else loose - 0.16) * 0.6 * sin(float(i) / float(count) * PI), rest[i])
		heights.append(y)
	heights[0] = start.y
	heights[count] = finish.y
	# A cable is stiff: it does not fold where two falls meet or where it lands.
	for turn: int in 6:
		var last: float = heights[0]
		for i: int in range(1, count):
			var here: float = heights[i]
			heights[i] = maxf((last + 2.0 * here + heights[i + 1]) * 0.25, rest[i])
			last = here
	var points := PackedVector3Array()
	points.append(a)
	if turns[0]:
		points.append(a + out_a * (stub - BEND))
	for i: int in count + 1:
		points.append(Vector3(plan[i].x, heights[i], plan[i].y))
	# A cable hanging almost straight down never hangs straight: it keeps the bend
	# of the coil it came from.
	var fall: float = absf(finish.y - start.y)
	if fall > 0.2 and flat < fall * 0.6 and not round_a_case:
		var side: Vector3 = Vector3(out_a.x + out_b.x, 0, out_a.z + out_b.z)
		side = side.normalized() if side.length() > 0.01 else Vector3(0, 0, 1)
		var swing: Vector3 = side.rotated(Vector3.UP, 0.9) * minf(0.035 + 0.05 * fall, 0.09)
		for i: int in range(1, points.size() - 1):
			var t: float = float(i - 1) / float(maxi(points.size() - 3, 1))
			points[i] += swing * sin(t * PI) + side * 0.02 * sin(t * TAU)
	if turns[1]:
		points.append(b + out_b * (stub - BEND))
	points.append(b)
	return points
