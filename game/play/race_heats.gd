class_name RaceHeats
extends Node3D
## The cars. They come out of where they stand, over the crossing and through the gap in the rope, line up, drive one round and go back. Three heats, and the
## final, where one of them leaves the track.
##
## What happens is the host's: this one asks for the next thing (NextHeatCommand) when what is seen has come that far, and does what the answer says. As soon as
## something no longer works the clock stands still, and so do they.

signal happened(events: Array)
signal stood_ready(heat: int)        ## they are on the line, and wait for the word
signal went(heat: int)
signal passed(car: int)
signal halfway(heat: int)            ## in one of the first two, when there is something to call out

## By number, 1 to 8: the winner first, then as they come in. See RaceCar.CARS for whose they are. Bengan is not in the third: he tidies by the kiosk then.
const DRIVE: Array[Array] = [[5, 3, 6, 7], [4, 2, 3, 6], [7, 8, 3, 5], [5, 4, 2, 7]]
const BEHIND: Array[Array] = [[0.0, 0.9, 1.7, 3.1], [0.0, 0.7, 2.6, 3.0], [0.0, 0.5, 1.2, 2.9], [0.0, 1.5, 2.3, 3.4]]
const LANES: Array[float] = [0.4, -2.2, 2.4, -0.9]
const BENGAN := 2
const ROUNDS: Array[int] = [1, 1, 1, 2]     ## the final is twice as long
const OUT_EVERY := 1.5            ## seconds between two that come out
const STARTS_BEFORE := 1.6        ## seconds before it comes out that somebody turns the key
const SLOW := 8.8                 ## metres a second between the cars that stand and the track
const HARD := 3.6
const GETS_GOING := 1.7
const LOOKS_ROUND := 1.5          ## seconds from when it works again until they drive round to the line
const TO_THE_LINE := 7.0          ## seconds that takes at least
const WORD_AFTER := 2.2           ## seconds on the line
const STORM_AT := 17.5
const LEAVES_AT := 297.0          ## metres into the round where one of them goes straight on in the final
const LEAVES_FOR := 4.6
const CROSSES := 0.4              ## in z: from here on they are over what lies in the way out
const HOLD_BACK := 5.2

enum Is { IDLE, OUT, READY, RACE, HALT, ROUND, BACK }

var cars: Dictionary[int, Node3D] = {}
var is_now: Is = Is.IDLE
var heat: int = 0
var time: float = 0.0
var ended: float = 0.0            ## the time that is shown when it is over
var _p: PlacePlay
var _room: Node3D
var _mix: Node3D
var _ways: Dictionary[int, Curve3D] = {}
var _gone: Dictionary[int, float] = {}
var _speed: Dictionary[int, float] = {}
var _waits: Dictionary[int, float] = {}
var _on_track: Dictionary[int, float] = {}   ## metres past the line
var _slip: Dictionary[int, float] = {}
var _asked: bool = false
var _early: bool = false
var _called: bool = false
var _off: float = -1.0            ## seconds since the one in the final left the track, or -1
var _waited: float = 0.0          ## how long it has worked again
var _is_out: bool = false        ## he has stopped out there on the grass


func setup(play: PlacePlay, room: Node3D, mix: Node3D) -> void:
	_p = play
	_room = room
	_mix = mix
	var kind: GDScript = load("res://game/places/race_car.gd")
	for number: int in range(1, 9):
		var car: Node3D = kind.new()
		car.set("number", number)
		car.name = "RaceCar%d" % number
		car.set("mud", 0.25)
		add_child(car)
		cars[number] = car
		mix.call("follow_car", car)
	_stand_as_it_is()


func _its() -> Dictionary:
	return _p._state["firm"]["race"]


# ---------------------------------------------------------------------------
# Where they are when the game is loaded

func _stand_as_it_is() -> void:
	var its: Dictionary = _its()
	_ways.clear()
	_on_track.clear()
	_off = -1.0
	_is_out = false
	is_now = Is.IDLE
	for number: int in cars:
		_park(number)
	match str(its["state"]):
		RaceDay.HEATS when int(its["beat"]) == 1:
			_put_on_the_line(1)
		RaceDay.STORM, RaceDay.MENDED:
			heat = 3
			for i: int in 4:
				var number: int = DRIVE[2][i]
				_on_track[number] = 236.0 - i * 9.0
				_at_track(number, 0.0)
				_awake(number, true)
			is_now = Is.HALT
			time = STORM_AT
		RaceDay.FINAL when int(its["beat"]) == 1:
			_put_on_the_line(4)
			_put_off_the_track()
	if str(its["state"]) == RaceDay.EVENING:
		_room.call("break_rope", true)
		for number: int in cars:
			cars[number].visible = number in [1, BENGAN]
			cars[number].process_mode = Node.PROCESS_MODE_INHERIT if cars[number].visible else Node.PROCESS_MODE_DISABLED


func _spot(mark: String) -> Transform3D:
	return (_room.call("spot", mark) as Node3D).global_transform


func _park(number: int) -> void:
	cars[number].global_transform = _spot("Depot%d" % number)
	cars[number].call("jump")
	_awake(number, false)


func _awake(number: int, on: bool) -> void:
	cars[number].set("running", on)
	cars[number].set("driven", on)


func _put_on_the_line(number: int) -> void:
	heat = number
	for i: int in 4:
		var car: int = DRIVE[heat - 1][i]
		cars[car].global_transform = _spot("Car%d" % (i + 1))
		cars[car].call("jump")
		_awake(car, true)
	is_now = Is.READY
	time = 0.0
	_room.call("set_racing", true)


## Where he ended up, on his wheels, with the rope behind him.
func _put_off_the_track() -> void:
	var way: Curve3D = (_room.get_node("RunawayPath") as Path3D).curve
	_place_on(BENGAN, way, way.get_baked_length(), 0.0)
	cars[BENGAN].call("jump")
	cars[BENGAN].set("mud", 1.0)
	_awake(BENGAN, false)
	_room.call("break_rope", true)


func where_he_stopped() -> Vector2:
	var way: Curve3D = (_room.get_node("RunawayPath") as Path3D).curve
	var end: Vector3 = way.get_point_position(way.point_count - 1)
	return Vector2(end.x, end.z)


## Somebody sits in it: from when they come out until it stands where it stood. Whoever goes off in the final stays by his car.
func is_in_it(car: int) -> bool:
	if str(_its()["state"]) == RaceDay.FINAL and car == BENGAN and has_left_the_track():
		return true
	return is_now != Is.IDLE and heat > 0 and (DRIVE[heat - 1] as Array).has(car)


func has_left_the_track() -> bool:
	return _is_out or str(_its()["state"]) == RaceDay.FINAL and int(_its()["beat"]) == 1 or str(_its()["state"]) == RaceDay.EVENING


# ---------------------------------------------------------------------------
# As it goes

func process(delta: float) -> void:
	if _is_out and str(_its()["state"]) == RaceDay.FINAL and int(_its()["beat"]) == 0 and bool(_its()["all"]):
		_ask()
	var its: Dictionary = _its()
	var goes: bool = str(its["state"]) in [RaceDay.HEATS, RaceDay.MENDED, RaceDay.FINAL]
	match is_now:
		Is.IDLE:
			if goes:
				_come_out({RaceDay.HEATS: maxi(1, int(its["beat"])), RaceDay.MENDED: 3, RaceDay.FINAL: 4}[str(its["state"])])
		Is.OUT:
			_come(delta)
		Is.READY:
			time = time + delta if bool(its["all"]) and goes and not _is_somebody_on_the_track() else 0.0
			if time > WORD_AFTER:
				if str(its["state"]) == RaceDay.HEATS and int(its["beat"]) == 0:
					_ask()  # nothing worked when they came out over it, so nobody has asked yet
					time = 0.0
				else:
					_go()
		Is.RACE:
			_race(delta, its)
		Is.HALT:
			for number: int in _on_track:
				_speed[number] = move_toward(_speed.get(number, 0.0), 0.0, 6.5 * delta)
				_on_track[number] += _speed[number] * delta
				_at_track(number, delta)
			# They wait for Jocke too. Whoever has just mended it hears what it was before the next one is called out.
			_waited = _waited + delta if bool(its["all"]) and goes else 0.0
			if _waited > LOOKS_ROUND and not bool(_p.call("is_explaining", TO_THE_LINE)):
				_waited = 0.0
				is_now = Is.ROUND
		Is.ROUND:
			_drive_round(delta)
		Is.BACK:
			_come(delta)
	if _off >= 0.0:
		_leave_the_track(delta)


func _come_out(number: int) -> void:
	heat = number
	is_now = Is.OUT
	_asked = false
	time = 0.0
	for i: int in 4:
		var car: int = DRIVE[heat - 1][i]
		cars[car].set("driven", true)
		var from: Transform3D = cars[car].global_transform
		var to: Transform3D = _spot("Car%d" % (i + 1))
		var nose: Vector3 = from.basis.z
		var way: Array[Vector2] = [_flat(from.origin), _flat(from.origin + nose * 2.5), Vector2(7.0, 1.2), Vector2(7.0, -5.0), Vector2(7.8, -9.2), Vector2(12.5, -11.6), Vector2(20.0, -11.7), Vector2(25.6, -12.6), Vector2(27.6, -15.2), Vector2(25.0, -17.6), Vector2(19.5, -16.4)]
		if to.origin.x < 16.0:
			way.append(Vector2(to.origin.x + 6.5, -15.3))
		way.append_array([_flat(to.origin - to.basis.z * 1.8), _flat(to.origin)])
		_send(car, way, i * OUT_EVERY + 0.6)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _send(car: int, way: Array[Vector2], waits: float) -> void:
	var curve := Curve3D.new()
	curve.bake_interval = 0.2
	for i: int in way.size():
		var before: Vector2 = way[maxi(i - 1, 0)]
		var after: Vector2 = way[mini(i + 1, way.size() - 1)]
		var along: Vector2 = (after - before).normalized()
		var least: float = minf(way[i].distance_to(before) if i > 0 else INF, way[i].distance_to(after) if i < way.size() - 1 else INF) * 0.38
		var hand := Vector3(along.x, 0, along.y) * least
		curve.add_point(Vector3(way[i].x, 0, way[i].y), -hand, hand)
	_ways[car] = curve
	_gone[car] = 0.0
	_speed[car] = 0.0
	_waits[car] = waits


func _come(delta: float) -> void:
	var order: Array = _ways.keys()
	for i: int in order.size():
		var car: int = order[i]
		_waits[car] -= delta
		if is_now == Is.OUT and not bool(cars[car].get("running")) and _waits[car] < STARTS_BEFORE:
			_waits[car] = maxf(_waits[car], float(cars[car].call("start_engine")) + 0.3)
		if _waits[car] > 0.0:
			continue
		var way: Curve3D = _ways[car]
		var long: float = way.get_baked_length()
		var ahead: Vector3 = _heading(way, _gone[car])
		var turns: float = ahead.angle_to(_heading(way, minf(_gone[car] + 3.5, long)))
		var most: float = minf(SLOW * (1.35 if is_now == Is.BACK else 1.0) / (1.0 + 0.95 * turns), sqrt(2.0 * HARD * maxf(long - _gone[car], 0.0)) + 0.15)
		if _is_in_front(car, order.slice(0, i)):
			most = 0.0
		_speed[car] = move_toward(_speed[car], most, (HARD if most > _speed[car] else 9.0) * delta)
		_gone[car] = minf(_gone[car] + _speed[car] * delta, long)
		_place_on(car, way, _gone[car], 0.0)
		if is_now == Is.OUT and not _asked and _its()["state"] == RaceDay.HEATS and int(_its()["beat"]) == 0 and cars[car].global_position.z < CROSSES:
			_asked = true
			_ask()
		if _gone[car] >= long - 0.02:
			_ways.erase(car)
			if is_now == Is.BACK:
				_awake(car, false)
	if not _ways.is_empty():
		return
	if is_now == Is.BACK:
		is_now = Is.IDLE
		return
	is_now = Is.READY
	time = 0.0
	_room.call("set_racing", true)
	stood_ready.emit(heat)


static func _heading(way: Curve3D, at: float) -> Vector3:
	var a: float = clampf(at, 0.05, way.get_baked_length() - 0.05)
	return (way.sample_baked(a + 0.05) - way.sample_baked(a - 0.05)).normalized()


func _place_on(car: int, way: Curve3D, at: float, roll: float) -> void:
	var here: Vector3 = way.sample_baked(at)
	var ahead: Vector3 = _heading(way, at)
	var stands: Transform3D = _room.call("stand_at", here.x, here.z, rad_to_deg(atan2(ahead.x, ahead.z)), 0.9)
	if roll != 0.0:
		var middle := Vector3(0, 0.72, 0)
		var over := Basis(Vector3.BACK, roll)
		stands = stands * Transform3D(over, middle - over * middle + Vector3(0, 0.95 * absf(sin(roll * 0.5)), 0))
	cars[car].global_transform = stands


## Somebody stands in front of it, or one that went before it does.
func _is_in_front(car: int, before: Array) -> bool:
	var own: Transform3D = cars[car].global_transform
	var there: Array = before.map(func(number: int) -> Vector3: return cars[number].global_position)
	if _p._player.global_position.distance_to(own.origin) < 6.5:
		there.append(own.origin + (_p._player.global_position - own.origin) * 1.25)
	return there.any(func(at: Vector3) -> bool:
		var to: Vector3 = at - own.origin
		return to.length() < HOLD_BACK + 1.0 and absf(to.dot(own.basis.x)) < 1.5 and to.dot(own.basis.z) > 0.5)


func _is_somebody_on_the_track() -> bool:
	return float(_room.call("from_track", _p._player.global_position)) < 5.4


func _go() -> void:
	is_now = Is.RACE
	time = 0.0
	ended = 0.0
	_early = false
	_called = false
	_asked = false
	_on_track.clear()
	var starts: Dictionary[int, float] = {}
	for i: int in 4:
		var car: int = DRIVE[heat - 1][i]
		if heat == 4 and car == BENGAN and has_left_the_track():
			continue
		starts[car] = -cars[car].global_position.x
		_on_track[car] = starts[car]
	set_meta("starts", starts)
	_mix.call("set_race", true)
	went.emit(heat)


func _winner_time() -> float:
	var text: String = str((RaceDay.words()["heats"] as Array)[heat - 1]["time"])
	return float(text.get_slice(":", 0)) * 60.0 + float(text.get_slice(":", 1))


## How far one of them has come at a time: away from the line, and round at its own speed, now a little better and now a little worse, and over the line when
## it should be.
func _metres(i: int, start: float, at: float) -> float:
	var whole: float = float(_room.call("round_length")) * ROUNDS[heat - 1]
	var takes: float = _winner_time() + float(BEHIND[heat - 1][i])
	var fast: float = (whole - start) / (takes - GETS_GOING * (1.0 - exp(-takes / GETS_GOING)))
	return start + fast * (at - GETS_GOING * (1.0 - exp(-at / GETS_GOING))) + sin(PI * clampf(at / takes, 0.0, 1.0) * (2.0 + i)) * 3.4 * float([1, -1][i % 2])


func _race(delta: float, its: Dictionary) -> void:
	if ended == 0.0 and not bool(its["all"]) and not (_off >= 0.0 and int(its["beat"]) == 0):
		is_now = Is.HALT
		_mix.call("set_race", false)
		return
	time += delta
	var starts: Dictionary = get_meta("starts")
	var last: bool = true
	for i: int in 4:
		var car: int = DRIVE[heat - 1][i]
		if not _on_track.has(car):
			continue
		var was: float = _on_track[car]
		_on_track[car] = _metres(i, starts[car], time)
		_speed[car] = (_on_track[car] - was) / maxf(delta, 0.001)
		_at_track(car, delta)
		if heat == 4 and car == BENGAN and _on_track[car] >= LEAVES_AT:
			_on_track.erase(car)
			_off = 0.0
			continue
		var end: float = float(_room.call("round_length")) * ROUNDS[heat - 1]
		if i == 0 and heat < 3 and not _called and _on_track[car] > end * 0.5:
			_called = true
			halfway.emit(heat)
		if was < end and _on_track[car] >= end:
			passed.emit(car)
			if i == 0:
				_first_is_in()
		last = last and _on_track[car] >= end + 7.0
	if heat == 3 and str(its["state"]) == RaceDay.HEATS and not _asked and time >= STORM_AT:
		_asked = true
		_early = true
		_ask()
	if last:
		_go_back()


func _first_is_in() -> void:
	ended = _winner_time()
	if not _early:
		_ask()
	elif str(_its()["state"]) == RaceDay.BREAK:
		happened.emit([{"type": "race_heat", "no": 3, "winner": str((RaceDay.words()["heats"] as Array)[2]["winner"])}])


func _ask() -> void:
	var reply: Dictionary = _p._host.submit(NextHeatCommand.new())
	if bool(reply["ok"]):
		var events: Array = reply["events"]
		if _early:
			events = events.filter(func(event: Dictionary) -> bool: return str(event["type"]) != "race_heat")
		happened.emit(events)


## On the track, with the tail out where it bends.
func _at_track(car: int, delta: float) -> void:
	var i: int = maxi(0, (DRIVE[heat - 1] as Array).find(car))
	var at: float = _on_track[car]
	var right: float = LANES[i] + sin(at * 0.021 + i * 2.1) * 1.1
	var here: Transform3D = _room.call("track_at", at, right)
	var on: Transform3D = _room.call("track_at", at + 5.0, right)
	var bend: float = here.basis.z.signed_angle_to(on.basis.z, Vector3.UP)
	_slip[car] = lerpf(_slip.get(car, 0.0), clampf(bend * 1.15, -0.42, 0.42) * clampf(_speed.get(car, 0.0) / 14.0, 0.0, 1.0), clampf(delta * 5.0, 0.0, 1.0))
	cars[car].global_transform = here * Transform3D(Basis(Vector3.UP, _slip[car]), Vector3.ZERO)
	cars[car].set("mud", minf(1.0, float(cars[car].get("mud")) + delta * 0.006 * clampf(_speed.get(car, 0.0) / 12.0, 0.0, 1.0)))


## They stopped where they were, and go round to the line for another try.
func _drive_round(delta: float) -> void:
	var there: bool = true
	var whole: float = _room.call("round_length")
	for i: int in 4:
		var car: int = DRIVE[heat - 1][i]
		if not _on_track.has(car):
			continue
		var line: float = -_spot("Car%d" % (i + 1)).origin.x
		var left: float = fposmod(line - _on_track[car], whole)
		if left < 0.15 or left > whole - 0.6:
			_speed[car] = 0.0
			continue
		there = false
		var most: float = minf(13.0, sqrt(2.0 * 4.0 * left) + 0.2)
		for other: int in _on_track:
			var ahead: float = fposmod(_on_track[other] - _on_track[car], whole)
			if other != car and ahead > 0.01 and ahead < 7.5 and absf(LANES[(DRIVE[heat - 1] as Array).find(other)] - LANES[i]) < 1.9:
				most = minf(most, _speed.get(other, 0.0) * 0.9 + (0.6 if left < 30.0 else 0.0))
		_speed[car] = move_toward(_speed.get(car, 0.0), most, 5.0 * delta)
		_on_track[car] += minf(_speed[car] * delta, left)
		_at_track(car, delta)
	if there:
		is_now = Is.READY
		time = 0.0
		stood_ready.emit(heat)


func _go_back() -> void:
	is_now = Is.BACK
	_mix.call("set_race", false)
	_room.call("set_racing", false)
	var i: int = 0
	_ways.clear()
	for car: int in _on_track:
		var here: Transform3D = cars[car].global_transform
		var home: Transform3D = _spot("Depot%d" % car)
		var from: Vector2 = _flat(here.origin)
		var turn: float = from.x - 13.0 - i * 1.5
		_send(car, [from, from + Vector2(-6.0, 0.4), Vector2(turn, -17.4), Vector2(turn - 3.2, -15.0), Vector2(turn - 0.4, -12.4), Vector2(turn + 7.0, -11.6), Vector2(1.5, -11.4), Vector2(6.4, -8.6), Vector2(7.0, -4.0),
				Vector2(7.0, 0.6), _flat(home.origin - home.basis.z * 3.4), _flat(home.origin)] as Array[Vector2], 0.0)
		_speed[car] = 9.0
		i += 1
	_on_track.clear()


# ---------------------------------------------------------------------------
# The one that leaves the track

func _leave_the_track(delta: float) -> void:
	_off += delta
	var way: Curve3D = (_room.get_node("RunawayPath") as Path3D).curve
	var long: float = way.get_baked_length()
	var t: float = clampf(_off / LEAVES_FOR, 0.0, 1.0)
	var gone: float = clampf(15.0 * LEAVES_FOR * (t - 2.0 * t * t + t * t * t) + long * (3.0 * t * t - 2.0 * t * t * t), 0.0, long)
	var over: float = smoothstep(0.70, 0.97, gone / long) * TAU
	_place_on(BENGAN, way, gone, over if over < TAU - 0.01 else 0.0)
	if not bool(_room.call("is_rope_broken")) and gone > long * 0.62:
		_room.call("break_rope", true)
		cars[BENGAN].call("bang", 1.0)
	if t < 1.0:
		return
	_off = -1.0
	_is_out = true      # when something has been unplugged meanwhile this counts from when it works again, and he does not start once more
	cars[BENGAN].set("mud", 1.0)
	_awake(BENGAN, false)
	_ask()


# ---------------------------------------------------------------------------

func clock_text() -> String:
	var at: float = ended if ended > 0.0 else time if is_now in [Is.RACE, Is.HALT] else 0.0
	return "%d:%04.1f" % [floori(at / 60.0), fmod(at, 60.0)]


func is_driving() -> bool:
	return is_now == Is.RACE
