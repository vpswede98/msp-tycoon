class_name SketchLines
extends RefCounted
## Finds a way for each line on a drawing, so that none goes through a word or a thing. It looks for the
## shortest way over a grid, keeps off the lines there are already, and then pulls the way straight the
## way somebody draws it who knows where it is going. Lines may cross, but not run on top of each other.

const CELL := 8.0
## How far a line keeps from what it goes round.
const CLEAR := 7.0
## The straight bit nearest a port.
const LEAD := 15.0
const BESIDE := 7.0
const CORNER := 9.0

var _grid := AStarGrid2D.new()
var _doors := PackedVector2Array()   # where cables come out, which has to stay open
var _used: Dictionary = {}       # Vector2i -> true, the cells a line goes through


func _init(size: Vector2) -> void:
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i((size / CELL).floor()))
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = Vector2(CELL, CELL) * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	# Not along the very edge of the paper.
	for x: int in _grid.region.size.x:
		for y: int in _grid.region.size.y:
			if x < 2 or y < 2 or x >= _grid.region.size.x - 3 or y >= _grid.region.size.y - 4:
				_grid.set_point_solid(Vector2i(x, y))


## Nothing may be drawn over this.
func keep_clear(rect: Rect2) -> void:
	var area: Rect2 = rect.grow(CLEAR)
	var last: Vector2i = _cell(area.end)
	var first: Vector2i = _cell(area.position)
	for x: int in range(first.x, last.x + 1):
		for y: int in range(first.y, last.y + 1):
			var at := Vector2i(x, y)
			if _grid.is_in_boundsv(at) and area.has_point(_grid.get_point_position(at)):
				_grid.set_point_solid(at)


## A cable is going to leave a thing here.
func keep_open(end: Dictionary) -> void:
	_doors.append((end["at"] as Vector2) + (end["out"] as Vector2) * LEAD)


## A wall. Lines cross it, but do not follow it.
func beside_wall(from: Vector2, to: Vector2) -> void:
	_mark(PackedVector2Array([from, to]))


## A free place of this size near one of the ends, straight out from it if that can be, or an empty rect.
func free_spot(ends: Array, size: Vector2) -> Rect2:
	var spot: Rect2 = _spot_near(ends, size, true)
	return spot if spot.size != Vector2.ZERO else _spot_near(ends, size, false)


func _spot_near(ends: Array, size: Vector2, doors_open: bool) -> Rect2:
	for far: float in [46.0, 60.0, 34.0, 78.0, 100.0]:
		for turn: float in [0.35, -0.35, 0.0, 0.8, -0.8]:
			for end: Dictionary in ends:
				var middle: Vector2 = (end["at"] as Vector2) + (end["out"] as Vector2).rotated(turn) * far
				var spot := Rect2(middle - size * 0.5, size)
				if _is_free(spot) and not (doors_open and _shuts_a_door(spot)):
					return spot
	return Rect2()


func _shuts_a_door(spot: Rect2) -> bool:
	for door: Vector2 in _doors:
		if spot.grow(CLEAR + 2.0).has_point(door):
			return true
	return false


func _is_free(rect: Rect2) -> bool:
	var last: Vector2i = _cell(rect.end)
	var first: Vector2i = _cell(rect.position)
	for x: int in range(first.x, last.x + 1):
		for y: int in range(first.y, last.y + 1):
			if not _grid.is_in_boundsv(Vector2i(x, y)) or _grid.is_point_solid(Vector2i(x, y)):
				return false
	return true


## The line from one of the ends in `a` to one of those in `b`, as points. Empty when there is no way.
## An end is {"at": where the port is, "out": which way a cable leaves it}.
## `reach` is how many half cells further out than usual the first free one may be.
func join(a: Array, b: Array, is_drawn: bool = true, reach: int = 4) -> PackedVector2Array:
	var best: Array[Vector2i] = []
	var best_ends: Array = []
	var least: float = INF
	for from: Dictionary in a:
		for to: Dictionary in b:
			var start: Vector2i = _way_out(from, reach)
			var goal: Vector2i = _way_out(to, reach)
			if start.x < 0 or goal.x < 0:
				continue
			var way: Array[Vector2i] = _grid.get_id_path(start, goal)
			var cost: float = _cost(way)
			if not way.is_empty() and cost < least:
				least = cost
				best = way
				best_ends = [from, to]
	if best.is_empty():
		return PackedVector2Array()
	var points := PackedVector2Array([best_ends[0]["at"]])
	points.append_array(_pulled(best))
	points.append(best_ends[1]["at"])
	if is_drawn:
		_mark(points)
	return _rounded(points)


## The first free cell straight out from a port, or (-1, -1).
func _way_out(end: Dictionary, reach: int = 4) -> Vector2i:
	for step: int in reach:
		var at: Vector2i = _cell((end["at"] as Vector2) + (end["out"] as Vector2) * (LEAD + CELL * 0.5 * float(step)))
		if _grid.is_in_boundsv(at) and not _grid.is_point_solid(at):
			return at
	return Vector2i(-1, -1)


func _cost(way: Array[Vector2i]) -> float:
	var sum: float = 0.0
	for i: int in range(1, way.size()):
		sum += Vector2(way[i] - way[i - 1]).length() * _grid.get_point_weight_scale(way[i])
	return sum


## Only the points where the way has to turn.
func _pulled(way: Array[Vector2i]) -> PackedVector2Array:
	var out := PackedVector2Array([_grid.get_point_position(way[0])])
	var at: int = 0
	while at < way.size() - 1:
		var next: int = at + 1
		for far: int in range(way.size() - 1, at + 1, -1):
			if _can_see(way[at], way[far]):
				next = far
				break
		out.append(_grid.get_point_position(way[next]))
		at = next
	return out


## A straight line between two cells goes over nothing, and does not follow another line.
func _can_see(a: Vector2i, b: Vector2i) -> bool:
	var from: Vector2 = _grid.get_point_position(a)
	var to: Vector2 = _grid.get_point_position(b)
	var steps: int = ceili(from.distance_to(to) / (CELL * 0.5))
	var beside: int = 0
	for i: int in steps + 1:
		var cell: Vector2i = _cell(from.lerp(to, float(i) / float(steps)))
		if _grid.is_point_solid(cell):
			return false
		if _used.has(cell):
			beside += 1
			if beside > 8:
				return false
	return true


func _mark(points: PackedVector2Array) -> void:
	for i: int in points.size() - 1:
		var steps: int = maxi(1, ceili(points[i].distance_to(points[i + 1]) / (CELL * 0.5)))
		for s: int in steps + 1:
			var middle: Vector2i = _cell(points[i].lerp(points[i + 1], float(s) / float(steps)))
			for x: int in range(-1, 2):
				for y: int in range(-1, 2):
					var cell: Vector2i = middle + Vector2i(x, y)
					if _grid.is_in_boundsv(cell):
						_used[cell] = true
						_grid.set_point_weight_scale(cell, BESIDE)


## The pencil does not stop at a turn.
func _rounded(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([points[0]])
	for i: int in range(1, points.size() - 1):
		var before: Vector2 = points[i].move_toward(points[i - 1], minf(CORNER, points[i].distance_to(points[i - 1]) * 0.45))
		var after: Vector2 = points[i].move_toward(points[i + 1], minf(CORNER, points[i].distance_to(points[i + 1]) * 0.45))
		for s: int in 5:
			var t: float = float(s) / 4.0
			out.append(before.lerp(points[i], t).lerp(points[i].lerp(after, t), t))
	out.append(points[-1])
	return out


func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / CELL).floor())
