class_name RaceWays
extends RefCounted
## Where a cable goes in the gravel pit: out of a port through the marks of what the box stands in, down on the ground, and over the field the way
## somebody walked with it. It knows the ground, the pipe, the ramp and the plank, and says how a cable gets past where the cars come out.
##
## A way over the field is points on the ground, x and z in metres. RaceRoads keeps it as decimetres.

const RADIUS := 0.0055
const STEP := 0.34
## The cars come out along this line, from the gap in the rope down to where they stand.
const GATE_X := 7.0
const RAMP_LONG := 1.6
const RAMP_WIDE := 0.95
## South of this nobody drives: the last of the cars stands well inside of it.
const ROUND_Z := 17.5
## How far from the middle of the track somebody still stands on it.
const ON_THE_TRACK := 4.6
## Inside these nobody lays anything on the floor: the cable goes out through the hole in the wall or the window.
const HUT := Rect2(-58.6, 23.4, 5.75, 4.8)
## Outside its door. The cable comes out of the hole in the wall round the corner, and is not laid on the step.
const HUT_STEP := Rect2(-58.6, 20.6, 6.2, 2.8)
const HUT_CORNER := Vector2(-52.45, 23.0)
const INSIDE: Dictionary[String, Rect2] = {"caravan": Rect2(-2.2, -1.1, 4.4, 2.2), "kiosk": Rect2(-1.6, -1.2, 3.2, 1.9), "sheet": Rect2(-1.1, -1.8, 2.2, 3.4)}
## Where they come down on the ground, in the metres of what the box stands in, and how far beside each other.
const FEET: Dictionary[String, Array] = {
	"caravan": [Vector2(0.55, 1.62), Vector2(0.07, 0.03)], "kiosk": [Vector2(-1.42, -1.75), Vector2(-0.09, 0.02)], "sheet": [Vector2(1.35, -1.02), Vector2(0.03, -0.07)], "finish": [Vector2(0.66, 0.62), Vector2(0.04, 0.08)],
}
## The way a cable goes on the tables, in the metres of each: behind the laptop, along the back edge of Lasse's table, and round the end of the timing box.
const BEHIND_THE_LAPTOP: Array[Vector3] = [Vector3(0.70, 1.189, -0.29), Vector3(0.90, 1.184, -0.27), Vector3(0.97, 1.184, -0.05), Vector3(0.92, 1.186, 0.15), Vector3(0.80, 1.165, 0.52)]
const TO_THE_BOARD: Array[Vector3] = [Vector3(0.38, 1.25, 0.74), Vector3(-0.10, 1.43, 0.80), Vector3(-0.36, 1.43, 0.72)]
const BEHIND_THE_CAKE: Array[Vector3] = [Vector3(-0.24, 0.922, 0.35), Vector3(-0.33, 0.900, 0.252), Vector3(-0.80, 0.866, 0.248), Vector3(-1.22, 0.874, 0.252)]
const UP_TO_THE_SWITCH: Array[Vector3] = [Vector3(-1.14, 0.922, 0.33)]
const ROUND_THE_TIMES: Array[Vector3] = [Vector3(0.0, 0.818, -0.185), Vector3(0.075, 0.816, -0.10), Vector3(0.085, 0.816, 0.10), Vector3(0.20, 0.816, 0.20)]
const KIOSK_SWITCH := -0.8        ## what is further in than this, in x, is not the switch
const HUT_FOOT := Vector2(-52.2, 27.2)
const LANES := 4

var room: Node3D
var models: Dictionary[String, Node3D] = {}    ## what stands at each place, and "plank"
var ramps: Array[float] = []                   ## where across the cars' way each ramp lies: the first one is Rolf's
var _things: GDScript = load("res://game/places/race_things.gd")


func mark(thing: String, mark_name: String) -> Vector3:
	return (models[thing].find_child(mark_name, true, false) as Node3D).global_position


func height(at: Vector2) -> float:
	var ground: float = float(room.call("height_at", at.x, at.y))
	return float(_things.call("floor_over", [[models["plank"], "race_plank"]], Vector3(at.x, 0.0, at.y), ground))


func on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, height(at) + RADIUS, at.y)


## Where the cable of that lane reaches the ground.
func foot(spot: String, lane: int) -> Vector2:
	if spot == "hut":
		return HUT_FOOT + Vector2(0.0, -0.12) * lane
	var its: Array = FEET[spot]
	var at: Vector2 = (its[0] as Vector2) + (its[1] as Vector2) * lane
	var there: Vector3 = models[spot].global_transform * Vector3(at.x, 0.0, at.y)
	return Vector2(there.x, there.z)


## From the mouth of a port to the ground outside.
func down(port: Transform3D, spot: String, lane: int) -> PackedVector3Array:
	var out: Vector3 = port.basis.z.normalized()
	var way := PackedVector3Array([port.origin + out * 0.030, port.origin + out * 0.055])
	match spot:
		"hut":
			way.append_array([Vector3(-54.02 - 0.03 * lane, 4.44, 27.80), Vector3(-53.70, 3.98, 27.74), room.call("spot", "HutHoleIn").global_position, room.call("spot", "HutHoleOut").global_position, Vector3(-52.80, 3.58, 27.50)])
			way.append(on_ground(Vector2(-52.72, 27.42)) + Vector3(0, 0.02, 0))
		"caravan":
			var n: int = lane % LANES + 1
			var sill: Vector3 = mark("caravan", "CableIn_%di" % n)
			var inwards: Vector3 = (sill - mark("caravan", "CableIn_%d" % n)).normalized()
			var box: Vector3 = models["caravan"].global_transform.affine_inverse() * port.origin
			if box.x > 0.3:
				# From the laptop: behind its screen, over the end of the table and to the window.
				way.append_array(_seen_from("caravan", BEHIND_THE_LAPTOP))
			else:
				# A little way from the wall, or the bend at the window takes it out through the sheets beside it.
				var rail: Vector3 = mark("caravan", "CableRail_%d" % n) + inwards * 0.028
				way.append_array([rail, rail.lerp(sill, 0.4) + inwards * 0.005, rail.lerp(sill, 0.8) + inwards * 0.025])
			way.append_array([sill + inwards * 0.012, mark("caravan", "CableIn_%d" % n)])
			for high: Vector3 in [Vector3(0.545 + 0.055 * lane, 1.10, 1.062), Vector3(0.545 + 0.055 * lane, 0.45, 1.075), Vector3(0.55 + 0.06 * lane, 0.03, 1.20)]:
				way.append(models["caravan"].global_transform * high)
		"kiosk":
			var up: Vector3 = mark("kiosk", "CableUp_2") + Vector3(0, 0.012 * lane, 0)
			var low: Vector3 = mark("kiosk", "CableUp_1")
			if (models["kiosk"].global_transform.affine_inverse() * port.origin).x > KIOSK_SWITCH:
				way.append_array(_seen_from("kiosk", BEHIND_THE_CAKE))
			way.append_array([up + Vector3(0, 0.055, 0), up, low + Vector3(0, 0.10, 0), low.lerp(mark("kiosk", "CableIn"), 0.4), mark("kiosk", "CableIn")])
		"sheet":
			way.append(mark("sheet", "CableIn"))
			for low: Vector3 in [Vector3(0.905, 0.40, -0.98), Vector3(0.93, 0.08, -1.00)]:
				way.append(models["sheet"].global_transform * low)
		"finish":
			if out.dot(models["finish"].global_basis.z) < 0.0:
				# The timing box has its port at the back. The cable goes round the end of it.
				way.append_array(_seen_from("finish", ROUND_THE_TIMES))
			for low: Vector3 in [Vector3(0.40 + 0.02 * lane, 0.815, 0.245), Vector3(0.42 + 0.02 * lane, 0.70, 0.285), Vector3(0.44 + 0.02 * lane, 0.05, 0.30)]:
				way.append(models["finish"].global_transform * low)
	way.append(on_ground(foot(spot, lane)))
	var path: PackedVector3Array = CableRun.smooth_path(way, 0.05)
	if spot != "hut":      # its floor is lower than the grass outside
		for i: int in path.size():
			path[i].y = maxf(path[i].y, on_ground(Vector2(path[i].x, path[i].z)).y)
	return path


func _seen_from(thing: String, points: Array[Vector3]) -> PackedVector3Array:
	return models[thing].global_transform * PackedVector3Array(points)


## From one port to another at the same place: over the table and not out on the grass.
func within(a: Transform3D, b: Transform3D, spot: String) -> PackedVector3Array:
	var halves: Array[PackedVector3Array] = []
	for port: Transform3D in [a, b]:
		var out: Vector3 = port.basis.z.normalized()
		var half := PackedVector3Array([port.origin + out * 0.030, port.origin + out * 0.055])
		var own: Vector3 = models[spot].global_transform.affine_inverse() * port.origin if models.has(spot) else Vector3.ZERO
		if spot == "caravan" and own.x > 0.3:
			half.append_array(_seen_from(spot, BEHIND_THE_LAPTOP + TO_THE_BOARD))
		elif spot == "kiosk" and own.x > KIOSK_SWITCH:
			half.append_array(_seen_from(spot, BEHIND_THE_CAKE.slice(0, 3) + UP_TO_THE_SWITCH))
		elif spot == "finish" and out.dot(models[spot].global_basis.z) < 0.0:
			half.append_array(_seen_from(spot, ROUND_THE_TIMES))
		halves.append(half)
	halves[1].reverse()
	return CableRun.smooth_path(halves[0] + halves[1], 0.03)


## The caravan, the kiosk or the horse box that this is in, or "".
func within_what(at: Vector3) -> String:
	for thing: String in INSIDE:
		var own: Vector3 = models[thing].global_transform.affine_inverse() * at
		if INSIDE[thing].has_point(Vector2(own.x, own.z)):
			return thing
	return ""


## True where the way of a cable is through a wall, and not along the floor and out by the door.
func is_inside(at: Vector3) -> bool:
	if HUT.has_point(Vector2(at.x, at.z)):
		return true
	for thing: String in INSIDE:
		var own: Vector3 = models[thing].global_transform.affine_inverse() * at
		if INSIDE[thing].has_point(Vector2(own.x, own.z)):
			return true
	return false


func is_by_the_door(at: Vector3) -> bool:
	return HUT_STEP.has_point(Vector2(at.x, at.z))


# ---------------------------------------------------------------------------
# The pipe, the ramp and the rest

func pipe(end: String) -> Vector3:
	return (room.call("spot", "PipeWest" if end == "west" else "PipeEast") as Node3D).global_position


func _is_through(a: Vector2, b: Vector2) -> bool:
	var west: Vector3 = pipe("west")
	var east: Vector3 = pipe("east")
	for pair: Array in [[a, b], [b, a]]:
		if (pair[0] as Vector2).distance_to(Vector2(west.x, west.z)) < 0.3 and (pair[1] as Vector2).distance_to(Vector2(east.x, east.z)) < 0.3:
			return true
	return false


## Where it goes over the cars' way, in z, or NAN when this bit of it does not.
func _over_at(a: Vector2, b: Vector2) -> float:
	if (a.x < GATE_X) == (b.x < GATE_X) or _is_through(a, b):
		return NAN
	return lerpf(a.y, b.y, (GATE_X - a.x) / (b.x - a.x))


func ramp_near(z: float) -> int:
	for i: int in ramps.size():
		if absf(ramps[i] - z) < RAMP_WIDE:
			return i
	return -1


## The same way with the cable down in the groove where it goes over a ramp.
func in_the_groove(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in points.size():
		out.append(points[i])
		if i == points.size() - 1:
			break
		var z: float = _over_at(points[i], points[i + 1])
		if is_nan(z) or ramp_near(z) == -1:
			continue
		var side: float = signf(points[i + 1].x - points[i].x)
		var ramp: float = ramps[ramp_near(z)]
		for x: float in [-RAMP_LONG, RAMP_LONG]:
			var at := Vector2(GATE_X + x * side, ramp)
			if (at.x - points[i].x) * side > 0.05 and (points[i + 1].x - at.x) * side > 0.05 or absf(at.y - z) > 0.02:
				out.append(at)
	return out


## How it gets past what is in its way, as RaceRoads has it. One bit in the open is enough for a car.
func past_of(points: PackedVector2Array, is_across: bool) -> String:
	var found: String = ""
	for i: int in points.size() - 1:
		if _is_through(points[i], points[i + 1]):
			found = RaceRoads.PIPE if found != RaceRoads.OPEN else found
			continue
		var z: float = _over_at(points[i], points[i + 1])
		if not is_nan(z):
			if ramp_near(z) != -1:
				found = RaceRoads.RAMP if found in ["", RaceRoads.ROUND, RaceRoads.PLANK] else found
			elif z >= ROUND_Z:
				found = RaceRoads.ROUND if found in ["", RaceRoads.PLANK] else found
			else:
				found = RaceRoads.OPEN
		elif _is_on_plank(points[i].lerp(points[i + 1], 0.5)) and found == "":
			found = RaceRoads.PLANK
		if float(room.call("from_track", Vector3(points[i + 1].x, 0, points[i + 1].y))) < ON_THE_TRACK:
			found = RaceRoads.OPEN
	return "" if found == RaceRoads.ROUND and not is_across else found


func _is_on_plank(at: Vector2) -> bool:
	return height(at) > float(room.call("height_at", at.x, at.y)) + 0.05


static func long_of(points: PackedVector2Array) -> float:
	var out: float = 0.0
	for i: int in points.size() - 1:
		out += points[i].distance_to(points[i + 1])
	return out


## The way there is when nobody has walked it: Bengan's cable, and those of a game that was made before the ways were kept.
func usual(from: String, to: String, past: String) -> PackedVector2Array:
	var order: Array[String] = ["hut", "kiosk", "finish", "caravan", "sheet"]
	if order.find(from) > order.find(to):
		var back: PackedVector2Array = usual(to, from, past)
		back.reverse()
		return back
	var out := PackedVector2Array([foot(from, 0)])
	var is_over: bool = to in ["caravan", "sheet"] and not from in ["caravan", "sheet"]
	if from == "hut":
		out.append(Vector2(-49.0, 21.5))
	# In front of the kiosk, as people walk, and not behind it.
	if is_over and past != RaceRoads.ROUND and from != "finish":
		out.append_array([Vector2(-34.0, 7.0), Vector2(-23.0, -0.2)] if from == "hut" else [Vector2(-21.5, 5.5), Vector2(-21.2, 1.0)])
		out.append(Vector2(-1.0, -0.9))
	if is_over:
		match past:
			RaceRoads.PIPE:
				for end: String in ["west", "east"]:
					out.append(Vector2(pipe(end).x, pipe(end).z))
				out.append_array([Vector2(13.5, -3.9), Vector2(15.5, -0.8)])
			RaceRoads.RAMP:
				out.append_array([Vector2(GATE_X - RAMP_LONG, ramps[0]), Vector2(GATE_X + RAMP_LONG, ramps[0])])
			RaceRoads.ROUND:
				out.append_array([Vector2(-1.0, 18.6), Vector2(19.5, 18.6), Vector2(21.4, 8.0)])
			_:
				out.append_array([Vector2(3.4, -2.2), Vector2(10.6, -1.0)])
	elif to == "finish":
		var x: float = models["plank"].global_position.x - 0.10
		out.append_array([Vector2(x, -2.6), Vector2(x, -7.1)])
	elif from == "caravan":
		out.append_array([Vector2(31.0, 3.6), Vector2(40.0, 9.4)])
	if to in ["caravan", "sheet"] and not from in ["caravan", "sheet"]:
		out.append(Vector2(23.0, 2.2))
	out.append(foot(to, 0))
	return out


# ---------------------------------------------------------------------------
# The cable itself

## What lies there when so many metres have been wound up from one end. What goes through the pipe lies there until all of it is out.
func rest_of(points: PackedVector2Array, from_a: bool, metres: float) -> PackedVector2Array:
	var way: PackedVector2Array = points.duplicate()
	if not from_a:
		way.reverse()
	var gone: float = metres
	while way.size() > 1 and gone > 0.0:
		var long: float = way[0].distance_to(way[1])
		if gone >= long - 0.001:
			gone -= long
			way.remove_at(0)
			continue
		if not _is_through(way[0], way[1]):
			way[0] = way[0].move_toward(way[1], gone)
		break
	if not from_a:
		way.reverse()
	return way


## On the ground along these points, never as straight as with a ruler.
## `begins` is how many metres of it are gone before the first of them, so that what is left lies still while the rest is wound up.
func laid(points: PackedVector2Array, begins: float = 0.0) -> PackedVector3Array:
	var flat := PackedVector2Array()
	var through: Array[int] = []
	var gone: float = begins
	for i: int in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var long: float = a.distance_to(b)
		if _is_through(a, b):
			through.append(flat.size())
			flat.append(a)
			gone += long
			continue
		var aside: Vector2 = (b - a).orthogonal().normalized()
		var pieces: int = maxi(1, ceili(long / STEP))
		for k: int in pieces:
			var t: float = float(k) / pieces
			var at: float = gone + t * long
			flat.append(a.lerp(b, t) + aside * (sin(at * 1.7) * 0.03 + sin(at * 0.61 + 1.3) * 0.07) * smoothstep(0.0, 1.2, minf(t, 1.0 - t) * long))
		gone += long
	flat.append(points[-1])
	# A cable has no corners.
	for _again: int in 2:
		var was: PackedVector2Array = flat.duplicate()
		for i: int in range(1, flat.size() - 1):
			if not through.has(i) and not through.has(i - 1):
				flat[i] = (was[i - 1] + was[i] * 2.0 + was[i + 1]) * 0.25
	var out := PackedVector3Array()
	for i: int in flat.size():
		if through.has(i):
			out.append(_mouth_of(flat[i]))
			out.append(_mouth_of(flat[i + 1]))
		elif not through.has(i - 1):
			out.append(on_ground(flat[i]))
	return out


func _mouth_of(at: Vector2) -> Vector3:
	var end: Vector3 = pipe("west" if at.x < GATE_X else "east")
	return end + Vector3(0, -0.16, 0)


static func to_way(points: PackedVector2Array) -> Array:
	var out: Array = []
	for at: Vector2 in points:
		out.append_array([roundi(at.x * 10.0), roundi(at.y * 10.0)])
	return out


func way_of(road: Dictionary, lanes: Array[int]) -> PackedVector2Array:
	var way: Array = road["way"]
	var out := PackedVector2Array()
	if way.size() < 4:
		out = usual(str(road["from"]), str(road["to"]), str(road["past"]))
	else:
		for i: int in range(0, way.size(), 2):
			out.append(Vector2(float(way[i]), float(way[i + 1])) / 10.0)
	out[0] = foot(str(road["from"]), lanes[0])
	out[out.size() - 1] = foot(str(road["to"]), lanes[1])
	return in_the_groove(out)


## Where a car went over it: in the way out, or else nearest to `other`, where the one in the final stopped.
func crushed_at(points: PackedVector2Array, past: String, other: Vector2) -> Vector2:
	if past in [RaceRoads.OPEN, RaceRoads.RAMP]:
		for i: int in points.size() - 1:
			var z: float = _over_at(points[i], points[i + 1])
			if not is_nan(z):
				return Vector2(GATE_X, z)
	var best: Vector2 = points[0]
	for i: int in points.size() - 1:
		if _is_through(points[i], points[i + 1]):
			continue
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(other, points[i], points[i + 1])
		if near.distance_to(other) < best.distance_to(other):
			best = near
	return best
