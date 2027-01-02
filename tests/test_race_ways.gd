extends "res://tests/case.gd"
## Where a cable goes over the gravel pit, as numbers: past what is in its way, down in the groove of a ramp, wound up from either end, and along the way
## somebody has walked with it. Nothing is drawn, and the ground is flat here.

const PLACES: Dictionary[String, Vector2] = {"caravan": Vector2(25.1, 4.5), "kiosk": Vector2(-17.3, 6.2), "finish": Vector2(1.6, -6.6), "sheet": Vector2(42.6, 12.6)}


class Ground extends Node3D:
	func height_at(_x: float, _z: float) -> float:
		return 0.0

	func from_track(_at: Vector3) -> float:
		return 99.0


class Field extends RaceWays:
	func foot(spot: String, lane: int) -> Vector2:
		return super(spot, lane) if spot == "hut" else PLACES[spot]

	func height(_at: Vector2) -> float:
		return 0.0

	func pipe(end: String) -> Vector3:
		return Vector3(2.75, 0, -4.8) if end == "west" else Vector3(11.25, 0, -4.8)

	func is_inside(at: Vector3) -> bool:
		return HUT.has_point(Vector2(at.x, at.z))


func _field() -> Field:
	var out := Field.new()
	out.room = Ground.new()
	out.ramps = [1.4]
	return out


func test_the_usual_ways_go_past_what_they_say() -> void:
	var ways: Field = _field()
	for from: String in ["hut", "kiosk", "finish"]:
		for past: String in [RaceRoads.PIPE, RaceRoads.RAMP, RaceRoads.ROUND, RaceRoads.OPEN]:
			var way: PackedVector2Array = ways.usual(from, "caravan", past)
			equal(ways.past_of(ways.in_the_groove(way), true), past, "from the %s, %s" % [from, past])
			equal([way[0], way[-1]], [ways.foot(from, 0), PLACES["caravan"]], "it begins and ends where it should, %s %s" % [from, past])
			var back: PackedVector2Array = ways.usual("caravan", from, past)
			back.reverse()
			equal(back, way, "and it is the same the other way, %s %s" % [from, past])
	ways.room.free()


func test_one_bit_in_the_open_is_enough() -> void:
	var ways: Field = _field()
	var over := PackedVector2Array([Vector2(-10, 0), Vector2(5.4, 1.4), Vector2(8.6, 1.4), Vector2(20, 2)])
	equal(ways.past_of(over, true), RaceRoads.RAMP, "over the ramp")
	over.append_array([Vector2(20, -2), Vector2(-3, -3), Vector2(-3, 20), Vector2(20, 20)])
	equal(ways.past_of(over, true), RaceRoads.OPEN, "over the ramp, and back in the open")
	equal(ways.past_of(PackedVector2Array([Vector2(-17, 6), Vector2(-3, 0)]), false), "", "on one side of it nothing is in the way")
	ways.room.free()


func test_a_cable_near_the_ramp_lies_in_its_groove() -> void:
	var ways: Field = _field()
	for z: float in [0.7, 1.4, 2.1]:
		var way: PackedVector2Array = ways.in_the_groove(PackedVector2Array([Vector2(0, z), Vector2(15, z)]))
		check(way.has(Vector2(5.4, 1.4)) and way.has(Vector2(8.6, 1.4)), "walked over at %.1f it lies in the groove: %s" % [z, way])
	equal(ways.in_the_groove(PackedVector2Array([Vector2(0, -3), Vector2(15, -3)])).size(), 2, "and far from it, it lies as it was walked")
	ways.room.free()


func test_what_is_left_is_as_long_as_it_should_be() -> void:
	var ways: Field = _field()
	var way := PackedVector2Array([Vector2(-20, 0), Vector2(-5, 0), Vector2(-5, -4), Vector2(1, -4)])
	for from_a: bool in [true, false]:
		for gone: float in [0.0, 0.4, 3.0, 15.0, 17.5, 24.0]:
			var left: PackedVector2Array = ways.rest_of(way, from_a, gone)
			check(absf(RaceWays.long_of(left) - (RaceWays.long_of(way) - gone)) < 0.01, "%.1f of it wound up from %s: %.2f left" % [gone, "a" if from_a else "b", RaceWays.long_of(left)])
			equal(left[-1 if from_a else 0], way[-1 if from_a else 0], "the other end has not moved")
	equal(RaceWays.long_of(ways.rest_of(way, true, 25.0)), 0.0, "all of it")
	ways.room.free()


## The part that nobody has come to yet does not stir while the rest is wound up.
func test_the_rest_lies_still() -> void:
	var ways: Field = _field()
	var way := PackedVector2Array([Vector2(-30, 0), Vector2(-10, 0), Vector2(0, -6)])
	var whole: PackedVector3Array = ways.laid(way)
	for gone: float in [2.0, 9.0, 16.0]:
		var rest: PackedVector3Array = ways.laid(ways.rest_of(way, true, gone), gone)
		for i: int in range(1, 12):
			check(rest[-i].distance_to(whole[-i]) < 0.02, "%d from its end with %.0f metres gone: %.3f" % [i, gone, rest[-i].distance_to(whole[-i])])
	ways.room.free()


# ---------------------------------------------------------------------------
# Walking with it

func _trail(ways: Field, spot: String) -> RaceTrail:
	var out := RaceTrail.new()
	out.set("_ways", ways)
	out.spot = spot
	out.points = PackedVector2Array([ways.foot(spot, 0)])
	return out


## In steps of ten centimetres.
func _walks(trail: RaceTrail, points: Array) -> void:
	for i: int in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var steps: int = ceili(a.distance_to(b) / 0.1)
		for k: int in range(1, steps + 1):
			var at: Vector2 = a.lerp(b, float(k) / steps)
			trail.follow(Vector3(at.x, 0, at.y))


func test_out_of_the_hut_it_goes_round_the_corner() -> void:
	var ways: Field = _field()
	var trail: RaceTrail = _trail(ways, "hut")
	_walks(trail, [Vector2(-54.28, 26.9), Vector2(-54.25, 24.0)])
	equal(trail.points.size(), 1, "nothing is laid on the floor of the hut")
	_walks(trail, [Vector2(-54.25, 24.0), Vector2(-54.25, 22.3), Vector2(-52.6, 21.4), Vector2(-49.5, 20.9), Vector2(-36.0, 8.5)])
	for i: int in trail.points.size() - 1:
		for k: int in 21:
			var at: Vector2 = trail.points[i].lerp(trail.points[i + 1], k / 20.0)
			check(not RaceWays.HUT.has_point(at), "it does not go through the hut: %s in %s" % [at, trail.points])
	# The last bit is in the hand: what lies on the ground ends where they were less than a new point ago.
	var ends := Vector2(-36.0, 8.5)
	check(trail.points[-1].distance_to(ends) < RaceTrail.NEW_POINT, "and it follows: %s, and they stand at %s" % [trail.points[-1], ends])
	check(absf(trail.metres(ends) - (RaceWays.long_of(trail.points) + trail.points[-1].distance_to(ends))) < 0.01, "and the bit in the hand counts: %.1f metres" % trail.metres(ends))
	trail.free()
	ways.room.free()


func test_a_straight_walk_makes_few_points_and_the_right_length() -> void:
	var ways: Field = _field()
	var trail: RaceTrail = _trail(ways, "kiosk")
	_walks(trail, [Vector2(-17.3, 6.2), Vector2(-17.3, 2.0), Vector2(20.0, 2.0)])
	check(trail.points.size() < 8, "%d points: %s" % [trail.points.size(), trail.points])
	var walked: float = 4.2 + 37.3
	check(absf(trail.metres(Vector2(20.0, 2.0)) - walked) < 1.0, "%.1f metres walked, %.1f of cable" % [walked, trail.metres(Vector2(20.0, 2.0))])
	trail.free()
	ways.room.free()


## A hundred metres on a drum is enough for somebody who walks as people do, and not in a line drawn with a ruler. By the ramp there is more to spare.
func test_a_drum_is_enough_for_the_long_one() -> void:
	for way_over: Array in [["the ramp", [Vector2(-0.5, -1.0), Vector2(5.4, 1.4), Vector2(8.6, 1.4), Vector2(18.0, 1.4), Vector2(23.8, 2.3)], 94.0], ["the pipe", [Vector2(-0.5, -1.7), Vector2(2.35, -3.35)], 99.0]]:
		var ways: Field = _field()
		var trail: RaceTrail = _trail(ways, "hut")
		_sways(trail, [Vector2(-54.25, 24.0), Vector2(-54.25, 22.3), Vector2(-52.6, 21.4), Vector2(-49.5, 20.5), Vector2(-25.2, 1.0), Vector2(-8.0, -1.2)] + way_over[1])
		if way_over[0] == "the pipe":
			trail.go_through(Vector2(2.75, -4.8), Vector2(11.25, -4.8))
			_sways(trail, [Vector2(11.8, -4.2), Vector2(11.8, -1.2), Vector2(18.0, 1.4), Vector2(23.8, 2.3)])
		var metres: float = trail.metres(PLACES["caravan"])
		check(metres < way_over[2], "by %s: %.1f metres in %d points" % [way_over[0], metres, trail.points.size()])
		equal(ways.past_of(ways.in_the_groove(trail.points), true), RaceRoads.RAMP if way_over[0] == "the ramp" else RaceRoads.PIPE, "and it lies where it was laid")
		trail.free()
		ways.room.free()


## The door is past where the cable goes up. Whoever has enough to get there has enough to plug it in.
func test_the_steps_in_by_the_door_cost_no_cable() -> void:
	var ways: Field = _field()
	var trail: RaceTrail = _trail(ways, "hut")
	_walks(trail, [Vector2(-8.0, 2.3), Vector2(23.8, 2.3), Vector2(26.0, 3.2)])
	var there: float = trail.metres(Vector2(26.0, 3.2))
	for at: Vector2 in [Vector2(26.8, 3.9), Vector2(26.7, 4.6), Vector2(26.4, 5.4)]:
		trail.follow(Vector3(at.x, 0, at.y))
		check(trail.metres(at) <= there + 1.2, "%.1f metres at %s, and %.1f outside" % [trail.metres(at), at, there])
	check(trail.metres(Vector2(32.0, 8.0)) > there + 6.0, "and whoever goes on past it lays more")
	trail.free()
	ways.room.free()


## As _walks(), half a metre to the left and to the right now and then.
func _sways(trail: RaceTrail, points: Array) -> void:
	var gone: float = 0.0
	for i: int in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var long: float = a.distance_to(b)
		for k: int in range(1, ceili(long / 0.1) + 1):
			var t: float = minf(k * 0.1 / long, 1.0)
			var aside: float = 0.5 * sin((gone + t * long) * 0.45) * minf(1.0, minf(t, 1.0 - t) * long * 0.5)
			var at: Vector2 = a.lerp(b, t) + (b - a).normalized().orthogonal() * aside
			trail.follow(Vector3(at.x, 0, at.y))
		gone += long


## Whoever walks round something has it round there, and not through it.
func test_a_long_curve_is_not_cut() -> void:
	var ways: Field = _field()
	var trail: RaceTrail = _trail(ways, "kiosk")
	var curve: Array = [PLACES["kiosk"]]
	for k: int in 25:
		curve.append(Vector2(-30, 10) + Vector2(0, -8).rotated(k * PI / 24.0 * -1.0))
	_walks(trail, curve)
	for i: int in trail.points.size() - 1:
		for k: int in 11:
			var at: Vector2 = trail.points[i].lerp(trail.points[i + 1], k / 10.0)
			check(i == 0 or at.distance_to(Vector2(-30, 10)) > 7.0, "%s is far inside of where they went" % at)
	trail.free()
	ways.room.free()


## Whoever walks back along it has it on the drum again, and not twice on the ground.
func test_back_the_same_way_winds_it_in() -> void:
	var ways: Field = _field()
	var trail: RaceTrail = _trail(ways, "caravan")
	_walks(trail, [Vector2(25.1, 4.5), Vector2(23.8, 2.3), Vector2(16.0, 1.2), Vector2(4.0, 1.4)])
	var most: float = trail.metres(Vector2(4.0, 1.4))
	_walks(trail, [Vector2(4.0, 1.4), Vector2(16.0, 1.2), Vector2(23.0, 2.2)])
	var least: float = trail.metres(Vector2(23.0, 2.2))
	check(most > 20.0 and least < 5.0, "%.1f metres out, and %.1f when he is back" % [most, least])
	trail.free()
	ways.room.free()


## Nobody walks back in their own footsteps. Half a metre beside them, on either side, it is wound in all the same, and no bit of it is laid again.
func test_back_beside_it_winds_it_in_too() -> void:
	for aside: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
		var ways: Field = _field()
		var trail: RaceTrail = _trail(ways, "kiosk")
		_walks(trail, [Vector2(-17.3, 6.2), Vector2(-17.3, 2.0), Vector2(-10.0, 0.5), Vector2(4.0, 2.0)])
		var most: float = trail.metres(Vector2(4.0, 2.0))
		var before: float = most
		for to: Vector2 in [Vector2(-9.0, 0.6 + aside), Vector2(-16.0, 1.7 + aside)]:
			_walks(trail, [Vector2(4.0, 2.0), Vector2(4.0, 2.0 + aside), to] if to.x > -10.0 else [Vector2(-9.0, 0.6 + aside), to])
			var now: float = trail.metres(to)
			check(now < before - 5.0, "%.1f to the side: %.1f metres, and then %.1f at %s: %s" % [aside, before, now, to, trail.points])
			before = now
		check(most > 20.0 and before < 7.0, "%.1f to the side: %.1f metres out, and %.1f when he is back: %s" % [aside, most, before, trail.points])
		trail.free()
		ways.room.free()


func test_through_the_pipe_and_back_out() -> void:
	var ways: Field = _field()
	var trail: RaceTrail = _trail(ways, "kiosk")
	_walks(trail, [Vector2(-17.3, 6.2), Vector2(-17.3, 0.0), Vector2(2.35, -3.35)])
	var before: PackedVector2Array = trail.points.duplicate()
	var west := Vector2(2.75, -4.8)
	var east := Vector2(11.25, -4.8)
	trail.go_through(west, east)
	equal(ways.past_of(trail.points, true), RaceRoads.PIPE, "it is in the pipe")
	trail.go_through(east, west)
	equal(trail.points, before + PackedVector2Array([west]), "and out again")
	trail.go_through(west, east)
	_walks(trail, [east, Vector2(13.0, -3.0), Vector2(23.0, 2.2)])
	equal(ways.past_of(trail.points, true), RaceRoads.PIPE, "and still when it is taken on from there: %s" % trail.points)
	trail.free()
	ways.room.free()
