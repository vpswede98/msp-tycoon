class_name RaceTrail
extends Node3D
## A cable that somebody is walking with: from a port, out on the ground, and along where they have gone. Whoever turns round and comes back along it winds
## it in again. It lies taut, so a few steps to the side cost nothing.

const NEW_POINT := 0.60          ## metres walked before it is noted where
const TAUT := 0.60               ## a walk that stays nearer than this to the straight way is no bend: the cable is dragged straight behind the drum
const AT_THE_GATE := 0.14        ## where the cars come out it lies where it was laid: on the ramp, or beside it
const LONGEST := 25.0
const AT_A_FOOT := 2.6          ## this near to where a cable goes up it counts only as far as there
const BACK := 1.1                ## how close to the cable somebody who walks back along it is
const PAST_A_BEND := 0.30        ## so near a bend the bit after it is wound in
const RISES := 1.1               ## metres before the hands that it leaves the ground

var port: String = ""
var spot: String = ""
var points := PackedVector2Array()
var radius: float = RaceWays.RADIUS

var _ways: RaceWays
var _down := PackedVector3Array()
var _lies: MeshInstance3D
var _hangs: MeshInstance3D
var _plug: Node3D
var _drawn := PackedVector2Array()
var _is_inside: bool = true
var _passed := PackedVector2Array()    ## where they have gone since the last bend
var _winds: bool = false               ## they are on their way back along it


func begin(ways: RaceWays, port_id: String, mouth: Transform3D, spot_id: String, lane: int, colour: Color) -> void:
	_ways = ways
	port = port_id
	spot = spot_id
	points = PackedVector2Array([ways.foot(spot, lane)])
	_down = ways.down(mouth, spot, lane)
	_lies = MeshInstance3D.new()
	_hangs = MeshInstance3D.new()
	for part: MeshInstance3D in [_lies, _hangs]:
		part.material_override = RaceCables.coat(colour, 0.12, radius)
		part.top_level = true
		add_child(part)
	_plug = RaceCables.plug(mouth)
	add_child(_plug)
	_plug.global_transform = RaceCables.seat(mouth)


## How far it is to there, along the ground. Whoever goes in by the door to plug it in walks past where it goes up, and that bit is not laid.
func metres(to: Vector2) -> float:
	if points.size() == 1 and _is_inside:
		return 0.0
	var out: float = RaceWays.long_of(points) + points[-1].distance_to(to)
	for there: String in RaceWays.FEET:
		if there != spot and _ways.foot(there, 0).distance_to(to) < AT_A_FOOT:
			out = minf(out, RaceWays.long_of(way_to(there, 0)))
	return out


## The one who holds it stands there now.
func follow(feet: Vector3) -> void:
	_is_inside = _ways.is_inside(feet)
	if _is_inside:
		return
	if _ways.is_by_the_door(feet):
		if spot == "hut" and points.size() == 1:
			points.append(RaceWays.HUT_CORNER)
		return
	var at := Vector2(feet.x, feet.z)
	var last: int = points.size() - 1
	var tip: Vector2 = points[last]
	var is_bent: bool = last > 0 and not _ways._is_through(points[last - 1], tip)
	# Along the last bit of it, or along the one before when the last is no more than the steps it takes to turn round.
	for bend: int in [last, last - 1]:
		if bend < 1 or _ways._is_through(points[bend - 1], points[bend]) or points[bend].distance_to(tip) >= BACK + PAST_A_BEND:
			break
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, points[bend - 1], points[bend])
		if near.distance_to(points[bend]) > 0.25 and near.distance_to(at) < BACK:
			points.resize(bend + 1)
			points[bend] = near
			_passed.clear()
			_winds = true
			if bend > 1 and near.distance_to(points[bend - 1]) < PAST_A_BEND:
				points.remove_at(bend)
			return
	# It lies a bit to the side of where they went. Whoever winds it in and walks beside it has not turned round again.
	if at.distance_to(tip) < (BACK + PAST_A_BEND if _winds else NEW_POINT):
		return
	_winds = false
	if is_bent and tip != RaceWays.HUT_CORNER and points[last - 1].distance_to(at) < LONGEST:
		_passed.append(tip)
		if _is_nearly_straight(points[last - 1], at):
			points[last] = at
			return
	_passed.clear()
	points.append(at)


func _is_nearly_straight(from: Vector2, to: Vector2) -> bool:
	var most: float = AT_THE_GATE if (from.x < RaceWays.GATE_X) != (to.x < RaceWays.GATE_X) else TAUT
	for at: Vector2 in _passed:
		if Geometry2D.get_closest_point_to_segment(at, from, to).distance_to(at) > most:
			return false
	return true


## Through the pipe from one end to the other. Back again takes it out of there.
func go_through(from: Vector2, to: Vector2) -> void:
	_passed.clear()
	_winds = false
	if points.size() > 2 and _ways._is_through(points[-2], points[-1]) and points[-1].distance_to(from) < 0.3:
		points.remove_at(points.size() - 1)
		return
	if points[-1].distance_to(from) > 0.3:
		points.append(from)
	points.append(to)


## The way it lies when its other end goes in there: with the last bit to the foot of what stands there.
func way_to(spot_id: String, lane: int) -> PackedVector2Array:
	var out: PackedVector2Array = points.duplicate()
	var end: Vector2 = _ways.foot(spot_id, lane)
	# Whoever stands at the switch has walked past where the cable goes in.
	while out.size() > 1 and out[-1].distance_to(end) < 2.6 and not _ways._is_through(out[-2], out[-1]):
		out.remove_at(out.size() - 1)
	if spot_id == "hut" and out[-1].x < RaceWays.HUT_CORNER.x:
		out.append(RaceWays.HUT_CORNER)
	out.append(end)
	return _ways.in_the_groove(out)


## Drawn to where it leaves the drum, or the hand.
func show_to(hand: Vector3) -> void:
	var way := PackedVector3Array()
	if _is_inside and points.size() == 1 and hand.distance_to(_down[0]) < 6.0:
		_lies.visible = false
		var middle: Vector3 = _down[0].lerp(hand, 0.5) + Vector3.DOWN * minf(0.5, _down[0].distance_to(hand) * 0.25)
		way = CableRun.smooth_path(PackedVector3Array([_down[0], _down[0].lerp(middle, 0.5) + Vector3.DOWN * 0.06, middle, hand]), 0.06)
	else:
		_lies.visible = true
		if _drawn != points:
			_drawn = points.duplicate()
			var whole: PackedVector3Array = _down.duplicate()
			if points.size() > 1:
				whole.append_array(_ways.laid(_ways.in_the_groove(points)))
			_lies.mesh = CableRun.build_tube(whole, radius, 5)
		var from: Vector3 = _ways.on_ground(points[-1])
		var flat := Vector2(hand.x - from.x, hand.z - from.z)
		way.append(from)
		var lies: float = maxf(0.0, flat.length() - RISES)
		for k: int in range(1, ceili(lies / RaceWays.STEP) + 1):
			way.append(_ways.on_ground(Vector2(from.x, from.z) + flat.normalized() * minf(k * RaceWays.STEP, lies)))
		var leaves: Vector3 = way[-1]
		for k: int in range(1, 7):
			var t: float = k / 6.0
			var at: Vector3 = leaves.lerp(hand, t)
			at.y = lerpf(leaves.y, hand.y, t * t)
			way.append(at)
	_hangs.mesh = CableRun.build_tube(way, radius, 5) if way.size() > 1 and way[0].distance_to(way[-1]) > 0.02 else null
