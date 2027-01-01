class_name RoomPaths
extends RefCounted
## Where one can walk in a place, for those who are not the player: the free floor in squares, and the shortest way over it. It is found out once, a few rows at a
## time, from what is solid in the room. Doors that can be opened count as open.

const CELL := 0.20
const ROUND := 0.25                ## metres round somebody
const TALL := 1.6
const ROWS_A_TIME := 10
const LOOK_ROUND := 7              ## squares, from a place that is not free
const KEEPS_OFF := 0.50            ## metres round somebody who stands in the way

var is_ready: bool = false
var _grid := AStarGrid2D.new()
var _from := Vector2.ZERO


## `floor_area` is from x and z to x and z. `doors` are the names of the shapes that somebody can open.
func find(solid: CollisionObject3D, floor_area: Rect2, doors: PackedStringArray) -> void:
	_from = floor_area.position
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i((floor_area.size / CELL).ceil()))
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var shape := CapsuleShape3D.new()
	shape.radius = ROUND
	shape.height = TALL
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	for row: int in _grid.region.size.y:
		if row % ROWS_A_TIME == 0:
			await solid.get_tree().physics_frame
			if not is_instance_valid(solid) or not solid.is_inside_tree():
				return
		var space: PhysicsDirectSpaceState3D = solid.get_world_3d().direct_space_state
		for column: int in _grid.region.size.x:
			var cell := Vector2i(column, row)
			ask.transform = Transform3D(Basis.IDENTITY, place_of(cell) + Vector3(0, TALL * 0.5 + 0.12, 0))
			_grid.set_point_solid(cell, _is_taken(space.intersect_shape(ask, 8), solid, doors))
	is_ready = true


static func _is_taken(hits: Array[Dictionary], solid: CollisionObject3D, doors: PackedStringArray) -> bool:
	for hit: Dictionary in hits:
		if hit["collider"] != solid:
			continue
		var part := solid.shape_owner_get_owner(solid.shape_find_owner(int(hit["shape"]))) as Node
		if part == null or not doors.has(str(part.name)):
			return true
	return false


func place_of(cell: Vector2i) -> Vector3:
	return Vector3(_from.x + (float(cell.x) + 0.5) * CELL, 0.0, _from.y + (float(cell.y) + 0.5) * CELL)


func _cell_at(at: Vector3) -> Vector2i:
	return Vector2i(floori((at.x - _from.x) / CELL), floori((at.z - _from.y) / CELL))


func _is_free(cell: Vector2i) -> bool:
	return _grid.region.has_point(cell) and not _grid.is_point_solid(cell)


## The free floor nearest to this place, or INF. `least` is how far off it has to be at least.
func nearest(at: Vector3, least: float = 0.0) -> Vector3:
	var cell: Vector2i = _nearest_cell(at, least)
	return place_of(cell) if cell.x >= 0 else Vector3.INF


func _nearest_cell(at: Vector3, least: float = 0.0) -> Vector2i:
	var middle: Vector2i = _cell_at(at)
	var best := Vector2i(-1, -1)
	var best_far: float = INF
	for x: int in range(-LOOK_ROUND, LOOK_ROUND + 1):
		for y: int in range(-LOOK_ROUND, LOOK_ROUND + 1):
			var cell: Vector2i = middle + Vector2i(x, y)
			if not _is_free(cell):
				continue
			var far: float = Vector2(place_of(cell).x - at.x, place_of(cell).z - at.z).length()
			if far >= least and far < best_far:
				best = cell
				best_far = far
	return best


## The way there on the floor, without the first point, or [] when there is none. `round_these` are people to keep off.
func way(from: Vector3, to: Vector3, round_these: Array[Vector3] = []) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not is_ready:
		return out
	var shut: Array[Vector2i] = []
	for at: Vector3 in round_these:
		var reach: int = ceili(KEEPS_OFF / CELL)
		for x: int in range(-reach, reach + 1):
			for y: int in range(-reach, reach + 1):
				var cell: Vector2i = _cell_at(at) + Vector2i(x, y)
				if _is_free(cell) and Vector2(x, y).length() * CELL <= KEEPS_OFF:
					_grid.set_point_solid(cell, true)
					shut.append(cell)
	var start: Vector2i = _nearest_cell(from)
	var end: Vector2i = _nearest_cell(to)
	var cells: Array[Vector2i] = []
	if start.x >= 0 and end.x >= 0:
		cells = _grid.get_id_path(start, end)
	var at: int = 0
	while at < cells.size() - 1:
		# As far as there is nothing between: nobody walks along squares.
		var next: int = at + 1
		while next + 1 < cells.size() and _is_clear(cells[at], cells[next + 1]):
			next += 1
		out.append(place_of(cells[next]))
		at = next
	for cell: Vector2i in shut:
		_grid.set_point_solid(cell, false)
	return out


func _is_clear(from: Vector2i, to: Vector2i) -> bool:
	var steps: int = maxi(absi(to.x - from.x), absi(to.y - from.y)) * 3
	for i: int in steps + 1:
		var at: Vector2 = Vector2(from).lerp(Vector2(to), float(i) / float(maxi(steps, 1)))
		for off: Vector2 in [Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, -0.3)] as Array[Vector2]:
			if not _is_free(Vector2i((at + off).round())):
				return false
	return true
