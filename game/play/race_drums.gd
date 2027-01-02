class_name RaceDrums
extends Node3D
## The drums of cable at the race, and what the player does with one: takes it by the handle, puts its end in a port, walks, and puts the other end in
## where he comes to. The cable lies where he has gone. In the evening the same thing backwards: he goes along a cable and winds it up.
##
## What lies on the field is the host's (RaceRoads). A cable that has only its one end in is nobody's yet, and is here.

const MODEL := "res://assets/models/race_drum.glb"
const FIST := "res://assets/models/own_hand_drum.glb"
const DRUM := "race_drum"
const HOLD := Vector3(0.33, -0.82, -0.52)
const ASIDE := Vector3(0.50, -0.90, -0.50)     ## in front of a box with ports
const TURNED := -1.15
const TIPPED := 0.34
## By the drawbar of the caravan, as they were lifted out of the car.
const BY_THE_CARAVAN: Array[Vector3] = [Vector3(22.55, 0, 5.35), Vector3(22.15, 0, 4.72)]
const LOOKS: Array[float] = [28.0, 71.0]
const HANDLE_HIGH := 0.39
const ROLLS_NEAR := 2.6          ## metres: the end of the cable comes along as long as it is this close. The mouths of the pipe are down in the ditch, and he walks past on the bank
const ROLL_SPEED := 4.2
const STARTS_NEAR := 4.0

signal rolled(road: int)

var carried: int = -1
var drums: Array[Node3D] = []
var trails: Array[RaceTrail] = []
## The cable that is being wound up: {"road", "from_a", "gone", "line", "long"}, or {}.
var rolling: Dictionary = {}
var _p: PlacePlay
var _cables: RaceCables
var _fist: Node3D
var _labels: Array[Label3D] = []
var _said_low: bool = false
var _slides: float = 0.0
var _rest: MeshInstance3D
var _drawn_from: float = -1.0
var _told_metres: int = -1
var _aside: float = 0.0


func setup(play: PlacePlay, cables: RaceCables) -> void:
	_p = play
	_cables = cables
	_fist = (load(FIST) as PackedScene).instantiate() as Node3D
	_fist.top_level = true
	_fist.visible = false
	add_child(_fist)
	_rest = MeshInstance3D.new()
	_rest.top_level = true
	add_child(_rest)


func _its() -> Dictionary:
	return _p._state["firm"]["race"]


## As many as the day has.
func refresh() -> void:
	var count: int = (_its()["drums"] as Array).size()
	while drums.size() < count:
		var i: int = drums.size()
		var drum: Node3D = (load(MODEL) as PackedScene).instantiate() as Node3D
		drum.name = "Drum%d" % i
		add_child(drum)
		drum.global_transform = _cables.ways.room.call("stand_at", BY_THE_CARAVAN[i].x, BY_THE_CARAVAN[i].z, LOOKS[i], 0.2)
		var spot := Interactable.new()
		spot.kind = DRUM
		spot.target = str(i)
		spot.radius = 0.24
		spot.reach = 2.4
		drum.add_child(spot)
		spot.position = Vector3(0, 0.26, 0)
		drums.append(drum)
		trails.append(null)
		_labels.append(_label_on(drum))
	for i: int in drums.size():
		_show_left(i)


## What is left on it stands on its side, in what somebody has written with.
func _label_on(drum: Node3D) -> Label3D:
	var pen := Label3D.new()
	pen.font = PaperTheme.spaced_hand(true, 6)
	pen.font_size = 64
	pen.pixel_size = 0.070 / 64.0
	pen.outline_size = 0
	pen.modulate = Color("1d1c1a")
	pen.shaded = true
	pen.double_sided = false
	pen.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	drum.add_child(pen)
	var at := drum.find_child("Label", true, false) as Node3D
	pen.global_transform = at.global_transform.orthonormalized().translated_local(Vector3(0, 0, 0.0015))
	return pen


func full(_i: int) -> float:
	return float((RaceDay.value("one_drum") as Array)[0]) if drums.size() == 1 else 100.0


func _out(i: int) -> float:
	var out: float = 0.0
	for one: Dictionary in _cables.roads():
		if int(one["drum"]) == i:
			out += float(one["metres"])
	return out


## How many metres there are to walk with.
func left(i: int) -> float:
	return full(i) - _out(i) - (trails[i].metres(_flat(drums[i].global_position)) if trails[i] != null else 0.0)


func _show_left(i: int) -> void:
	var metres: float = clampf(left(i), 0.0, full(i))
	if not rolling.is_empty() and carried == i:
		metres = minf(full(i), metres + float(rolling["gone"]))
	_labels[i].text = "%d m" % floori(metres)
	_cables.ways._things.call("set_drum", drums[i], full(i) - metres, full(i))


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


# ---------------------------------------------------------------------------
# In the hand

func take(i: int) -> void:
	carried = i
	_p._player.carrying = true
	_p._sounds.play("cable_take", -4.0)
	_fist.visible = true
	_told_metres = -1
	_spot(i).enabled = false
	_p._game._steps._refresh_guide()


func _spot(i: int) -> Interactable:
	for child: Node in drums[i].get_children():
		if child is Interactable:
			return child as Interactable
	return null


## Down on the ground here. The cable that is out stays out, with the drum at its end.
func put_down(at: Vector3 = Vector3.INF, is_quiet: bool = false) -> void:
	var i: int = carried
	if i == -1:
		return
	if not rolling.is_empty():
		_stop_rolling()
	carried = -1
	_fist.visible = false
	_p._player.carrying = false
	var there: Vector3 = at if at != Vector3.INF else _in_front()
	var turn: float = rad_to_deg(_p._player.rotation.y) + 24.0
	drums[i].global_transform = _cables.ways.room.call("stand_at", there.x, there.z, turn, 0.2)
	drums[i].global_position.y = float(_p.call("floor_under", there))
	_spot(i).enabled = true
	if trails[i] != null:
		trails[i].follow(drums[i].global_position)
		trails[i].show_to(_leaves(i))
	if not is_quiet:
		_p._sounds.play_at("cable_drop", drums[i].global_position, -4.0)
	_p._game._steps._refresh_guide()


## The drum in the hand has its cable out behind it, or winds one up.
func is_trailing() -> bool:
	return carried != -1 and (trails[carried] != null or not rolling.is_empty())


func _in_front() -> Vector3:
	var player: Player = _p._player
	var from: Vector3 = player.global_position + Vector3(0, 0.3, 0)
	var way: Vector3 = -player.global_basis.z
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 0.85, player.collision_mask, [player.get_rid()]))
	return player.global_position + way * (0.58 if hit.is_empty() else maxf(0.0, from.distance_to(hit["position"]) - 0.25))


## Where the cable leaves the drum.
func _leaves(i: int) -> Vector3:
	return (drums[i].find_child("Cable_Out", true, false) as Node3D).global_position


func process(delta: float) -> void:
	if carried == -1:
		return
	var camera: Camera3D = _p._player.camera()
	_aside = move_toward(_aside, 1.0 if rolling.is_empty() and bool(_p.call("is_at_a_box")) else 0.0, delta * 3.5)
	var level := Basis(Vector3.UP, camera.global_basis.get_euler().y)
	var sway: float = sin(Time.get_ticks_msec() * 0.0042) * 0.016 * clampf(_p._player.velocity.length(), 0.0, 1.5)
	var hand := Transform3D(level * Basis(Vector3.UP, TURNED) * Basis(Vector3.BACK, TIPPED + sway), camera.global_position + level * HOLD.lerp(ASIDE, smoothstep(0.0, 1.0, _aside)))
	var drum: Node3D = drums[carried]
	drum.global_transform = drum.global_transform.interpolate_with(hand, clampf(delta * 13.0, 0.0, 1.0))
	_fist.global_transform = Transform3D(level, drum.global_transform * Vector3(0, HANDLE_HIGH, 0))
	if not rolling.is_empty():
		_wind_up(delta)
		return
	var trail: RaceTrail = trails[carried]
	if trail == null:
		return
	var before: float = trail.metres(_flat(drum.global_position))
	trail.follow(_p._player.global_position)
	trail.show_to(_leaves(carried))
	var now: float = trail.metres(_flat(drum.global_position))
	_cables.ways._things.call("turn_drum", drum, now - before, full(carried) - left(carried), full(carried))
	_slides += absf(now - before)
	if _slides > 2.6:
		_slides = 0.0
		_p._sounds.play_at("drum_turn", drum.global_position, -16.0)
	_show_left(carried)
	var metres: int = floori(left(carried))
	if metres <= 0:
		_p._hud.say(_p.call("say", "drum_empty"), 7.0)
		put_down()
	elif metres < 10 and not _said_low:
		_said_low = true
		_p._hud.say(_p.call("say", "drum_low"), 5.0)
	@warning_ignore("integer_division")
	if metres / 5 != _told_metres:
		_told_metres = metres / 5
		_p._game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# In the ports

## A port has been clicked with the drum in the hand.
func plug_in(port: String) -> void:
	var spot: String = _cables.spot_of(port)
	var trail: RaceTrail = trails[carried]
	var mouth: Transform3D = _p._game._mouth(port)
	if trail != null and trail.port == port:
		_forget_trail(carried)
		_p._sounds.play_at("plug_out", mouth.origin)
		_p._hud.say(_p.call("say", "drum_back"), 3.0)
		_p._game._steps._refresh_guide()
		return
	if int(_p._game._port_info(port).get("cable_id", -1)) != -1 or not _cables.plug_in(port).is_empty() or trails.any(func(one: RaceTrail) -> bool: return one != null and one.port == port):
		_p._hud.say(_p.call("say", "in_use"), 4.0)
		return
	if trail == null:
		trail = RaceTrail.new()
		add_child(trail)
		trail.begin(_cables.ways, port, mouth, spot, _cables.free_lane(spot), RaceCables.OURS)
		trails[carried] = trail
		_said_low = false
		_p._sounds.play_at("plug_in", mouth.origin)
		_p._game._steps._refresh_guide()
		return
	var way: PackedVector2Array = trail.way_to(spot, _cables.free_lane(spot))
	var is_across: bool = (trail.spot in ["caravan", "sheet"]) != (spot in ["caravan", "sheet"])
	var past: String = _cables.ways.past_of(way, is_across)
	var metres: int = mini(maxi(1, ceili(RaceWays.long_of(way))), floori(full(carried) - _out(carried)))
	var reply: Dictionary = _p._host.submit(LayCableCommand.new(trail.port, port, past, metres, carried, RaceWays.to_way(way)))
	if not bool(reply["ok"]):
		_p._hud.say(str(reply["text"]), 6.0)
		return
	_forget_trail(carried)
	_p._sounds.play_at("plug_in", mouth.origin)
	_p._hud.say(_p.call("say", "laid_open" if past == RaceRoads.OPEN and is_across else "laid", {"metres": RaceErrand.metres(metres), "left": RaceErrand.metres(int(reply["left"]))}), 6.0 if past == RaceRoads.OPEN else 4.0)
	_show_left(carried)


func _forget_trail(i: int) -> void:
	trails[i].queue_free()
	trails[i] = null
	_show_left(i)


## The drum is let through the pipe, and lies at the other end of it with the cable behind it.
func through_pipe(from: String) -> bool:
	if carried == -1 or trails[carried] == null:
		return false
	var other: String = "east" if from == "west" else "west"
	var here: Vector3 = _cables.ways.pipe(from)
	var there: Vector3 = _cables.ways.pipe(other)
	var i: int = carried
	if left(i) < here.distance_to(there) + 1.0:
		_p._hud.say(_p.call("say", "pipe_short"), 5.0)
		return true
	trails[i].go_through(_flat(here), _flat(there))
	_p._sounds.play_at("cable_slide", here, -3.0)
	var out: Vector3 = there + Vector3(-0.9 if other == "west" else 0.9, 0, 0.55)
	put_down(out, true)
	_p._sounds.play_at("cable_drop", out, -2.0)
	_p._hud.say(_p.call("say", "pipe_done"), 5.0)
	return true


# ---------------------------------------------------------------------------
# Winding it up

## The end of a cable that the player stands by and could begin at: true for "a", false for "b", or null when both are too far off.
func end_by(id: int, feet: Vector3) -> Variant:
	var way: PackedVector2Array = _cables.on_field[id]
	var at: Vector2 = _flat(feet)
	if _cables.begun.has(id):
		var gone: Array = _cables.begun[id]
		return gone[0] if _point_at(_way_from(id, gone[0]), gone[1]).distance_to(at) < STARTS_NEAR else null
	if way[0].distance_to(at) < STARTS_NEAR and way[0].distance_to(at) <= way[-1].distance_to(at):
		return true
	return false if way[-1].distance_to(at) < STARTS_NEAR else null


## Where on the ground one can begin with it.
func ends_of(id: int) -> Array[Vector2]:
	if _cables.begun.has(id):
		var gone: Array = _cables.begun[id]
		return [_point_at(_way_from(id, gone[0]), gone[1])]
	var way: PackedVector2Array = _cables.on_field[id]
	return [way[0], way[-1]]


func _way_from(id: int, from_a: bool) -> PackedVector2Array:
	var way: PackedVector2Array = _cables.on_field[id].duplicate()
	if not from_a:
		way.reverse()
	return way


static func _point_at(way: PackedVector2Array, metres: float) -> Vector2:
	var gone: float = metres
	for i: int in way.size() - 1:
		var long: float = way[i].distance_to(way[i + 1])
		if gone <= long:
			return way[i].lerp(way[i + 1], gone / maxf(long, 0.001))
		gone -= long
	return way[-1]


func roll_up(id: int) -> void:
	var from_a: Variant = end_by(id, _p._player.global_position)
	if from_a == null:
		_p._hud.say(_p.call("say", "roll_at_end"), 4.0)
		return
	var its: Dictionary = _cables.road(id)
	if carried == -1:
		# It goes back on the drum it came from. Zeb has the other one under his arm.
		var i: int = clampi(int(its["drum"]), 0, drums.size() - 1)
		if trails[i] != null:
			i = (i + 1) % drums.size()
		take(i)
	if trails[carried] != null:
		_p._hud.say(_p.call("say", "drum_has_end"), 4.0)
		return
	var way: PackedVector2Array = _way_from(id, from_a)
	rolling = {"road": id, "from_a": from_a, "gone": float((_cables.begun.get(id, [from_a, 0.0]) as Array)[1]), "way": way, "long": RaceWays.long_of(way)}
	_drawn_from = -1.0
	_p._sounds.play("cable_take", -4.0)
	_cables.refresh({}, id)
	_p._game._steps._refresh_guide()


func _wind_up(delta: float) -> void:
	var way: PackedVector2Array = rolling["way"]
	var at: Vector2 = _flat(_p._player.global_position)
	var gone: float = rolling["gone"]
	var long: float = rolling["long"]
	var most: float = gone + ROLL_SPEED * delta
	while gone < most and gone < long:
		var tip: Vector2 = _point_at(way, gone)
		# What lies in the pipe is pulled out of it by whoever stands at the end.
		if tip.distance_to(at) > ROLLS_NEAR and not _is_in_pipe(way, gone):
			break
		gone += 0.05
	var wound: float = gone - float(rolling["gone"])
	rolling["gone"] = gone
	if wound > 0.0:
		_cables.ways._things.call("turn_drum", drums[carried], -wound, full(carried) - gone, full(carried))
		_slides += wound
		_show_left(carried)
		if _slides > 2.0:
			_slides = 0.0
			_p._sounds.play_at("drum_turn", drums[carried].global_position, -10.0)
	_draw_rest(gone)
	if gone >= long - 0.05:
		_end_of_it()


func _is_in_pipe(way: PackedVector2Array, metres: float) -> bool:
	for i: int in way.size() - 1:
		var long: float = way[i].distance_to(way[i + 1])
		if metres <= long:
			return metres > 0.15 and _cables.ways._is_through(way[i], way[i + 1])
		metres -= long
	return false


## What still lies there, from the drum in the hand on.
func _draw_rest(gone: float) -> void:
	_rest.visible = true
	var hand: Vector3 = _leaves(carried)
	if absf(gone - _drawn_from) < 0.12 and _rest.get_meta("hand", Vector3.INF).distance_to(hand) < 0.05:
		return
	_drawn_from = gone
	_rest.set_meta("hand", hand)
	var from_a: bool = rolling["from_a"]
	var rest: PackedVector2Array = _cables.ways.rest_of(_cables.on_field[int(rolling["road"])], from_a, gone)
	if rest.size() < 2:
		_rest.visible = false
		return
	var line: PackedVector3Array = _cables.ways.laid(rest, gone if from_a else 0.0)
	if not from_a:
		line.reverse()
	var ground: Vector3 = line[0]
	for k: int in range(1, 6):
		var t: float = k / 5.0
		line.insert(0, Vector3(lerpf(ground.x, hand.x, t), lerpf(ground.y, hand.y, t * t), lerpf(ground.z, hand.z, t)))
	_rest.mesh = CableRun.build_tube(line, RaceWays.RADIUS, 5)
	_rest.material_override = RaceCables.coat(RaceCables.colour_of(_cables.road(int(rolling["road"]))), 0.5)


func _end_of_it() -> void:
	var id: int = rolling["road"]
	rolling = {}
	_cables.begun.erase(id)
	_rest.visible = false
	var reply: Dictionary = _p._host.submit(RollUpCommand.new(id))
	if not bool(reply["ok"]):
		_p._hud.say(str(reply["text"]), 5.0)
		_cables.refresh()
		return
	_p._sounds.play_at("plug_out", drums[carried].global_position, -4.0)
	_p._hud.say(_p.call("say", "rolled", {"metres": RaceErrand.metres(int(reply["metres"]))}), 3.0)
	_show_left(carried)
	rolled.emit(id)


func _stop_rolling() -> void:
	_cables.begun[rolling["road"]] = [rolling["from_a"], rolling["gone"]]
	rolling = {}
	_rest.visible = false
	_cables.refresh()


func leave() -> void:
	if carried != -1:
		_p._player.carrying = false
	carried = -1
