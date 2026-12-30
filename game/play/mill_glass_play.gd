class_name MillGlassPlay
extends Node3D
## The fibre at the sawmill, put up by hand: a converter is held against the wall and screwed up, its lead goes in a socket,
## the drum is carried over the yard with the fibre running out behind, and three ladders are climbed to push the plugs in
## through the walls and lay the fibre in its hooks. It hangs in the room and belongs to MillPlay, which asks it first about
## everything whose kind begins with "glass_", and about ladders. What is so is the host's, in MillJob.glass; here is
## only what it looks like and what is in the player's hands.

const OFFICE := MillYard.OFFICE
const SAW := MillYard.SAW
const DRUM := "res://assets/models/sawmill_fibre_drum.glb"
const BOX := "res://assets/models/sawmill_converter.glb"
const ADAPTER := "res://assets/models/power_adapter_a.glb"
## As in tools/blender/make_sawmill_ladders.py. `out` is the side one stands on, `rung` metres between two rungs, `wide` over both rails, `highest` how far
## along it the feet get, and `sound` what it is made of.
const LADDERS: Dictionary[String, Dictionary] = {
	"hut": {"foot": Vector3(6.10, -0.57, -2.10), "top": Vector3(5.17, 2.92, -2.10), "out": Vector3(1, 0, 0), "rung": 0.2913, "first": 0.2475, "highest": 1.75, "wide": 0.42, "sound": "ladder_alu"},
	"shed": {"foot": Vector3(12.62, -0.60, -19.22), "top": Vector3(13.654, 4.45, -19.22), "out": Vector3(-1, 0, 0), "rung": 0.3124, "first": 0.281, "highest": 3.05, "wide": 0.48, "sound": "ladder_wood"},
	"sawhouse": {"foot": Vector3(37.00, -0.55, -46.56), "top": Vector3(37.00, 3.55, -46.56), "out": Vector3(0, 0, 1), "rung": 0.30, "first": 0.07, "highest": 2.20, "wide": 0.42, "sound": "ladder_iron"},
}
const HOOKS: Dictionary[String, Vector3] = {"hut": Vector3(5.105, 2.255, -2.52), "shed": Vector3(13.41, 4.305, -19.72), "sawhouse": Vector3(36.60, 3.005, -46.665)}
const HOLES: Dictionary[String, Vector3] = {"office": Vector3(5.088, 1.935, -2.525), "saw": Vector3(36.60, 2.44, -46.713)}
## Which way it is out from the wall at each of them.
const HOLE_OUT: Dictionary[String, Vector3] = {"office": Vector3(1, 0, 0), "saw": Vector3(0, 0, 1)}
const LADDER_BY: Dictionary[String, String] = {"office": "hut", "saw": "sawhouse"}
const ARM := 1.35                ## metres from the eye that somebody on a ladder reaches
const WALL_REACH := 2.3
const DRUM_HOLD := Vector3(0.0, -0.50, -0.50)
const DRUM_HIGHER := Vector3(0.0, 0.13, -0.03)  ## while somebody speaks, so that what he says does not hide it
const BOX_HOLD := Vector3(0.0, -0.40, -0.55)     ## the converter in the hands, from the eye
const LEVEL_TO := 0.12          ## radians one can look down before what is held comes along with the eyes
const ARMS_LONG := 0.80         ## metres in front of the eyes that the drum and the hands take up
const LAY := 0.25               ## metres between the points of the fibre on the ground
const SNAP := 400                ## millimetres a converter slides from where one points to where it can sit
const GLANCE := 0.7              ## seconds it takes to look at the hole or the hook
const LADDER_REACH := 3.2        ## metres to a ladder, also over the drum in the arms
const LOOK_AGAIN := 0.25         ## seconds between two looks at where the signs should be, while the drum is carried
const YELLOW := Color("c9a63a")
const THICK := 0.0034
const BEND := 0.070              ## metres: how wide it goes round over a hook
const CRUMB := 0.7               ## metres between the points that are remembered of where the drum has been
const STEPS := 420               ## points in the fibre while it is being lifted
const LIFT_SECONDS := 1.5
const GHOST_OK := Color(0.90, 0.88, 0.78, 0.62)
const GHOST_NO := Color(0.62, 0.20, 0.14, 0.50)

var _p: MillPlay
var _facts: Dictionary = {}
var _taken_out: bool = false                      # the converters that are not up yet are with the player, and not in the carton
var _box: Node3D                                  # one of them, as it is seen in the hands
var _stands: Vector3 = Vector3.INF                # where the drum has been put down indoors, before anything of it is in a wall
var _signs: String = ""                           # what the signs were chosen by
var _signs_clock: float = 0.0
var _glance: float = 0.0                          # seconds left of a look at the work
var _glanced_at := Vector3.INF
var _told_run: bool = false                       # he has said how the fibre goes over the yard
var _slid: Array = []                             # where was pointed, and where that is on the wall
var _told_left: Dictionary[String, bool] = {}     # the hooks he has said are empty
var _spots: Dictionary[String, Interactable] = {}
var _carton: Node3D
var _drum: Node3D
var _carried: Node3D                              # the drum in the player's arms
var _trail := PackedVector2Array()                # where it has been rolled out, from the first house, in x and z
var _last_out := Vector3(6.6, -0.55, -2.1)        # where the player last was out of doors
var _line: MeshInstance3D
var _shown := PackedVector3Array()
var _lift_from := PackedVector3Array()
var _lift_to := PackedVector3Array()
var _lift: float = 0.0
var _line_clock: float = 0.0
var _hung_before: int = -1
var _ghost: Node3D
var _ghost_look: StandardMaterial3D
var _aim: Dictionary = {}                         # where on which wall the player points: {"wall", "along", "up", "why", "at"}
var _aimed_at: int = -10                          # the frame in which the wall was last meant
var _leads: Dictionary[String, Node3D] = {}
var _lead_shows: Dictionary[String, String] = {}
var _on_ladder: String = ""
var _hands: LadderHands
var _nearer: float = 0.0                          # metres it is held in against the body
var _had_drum: bool = false                       # it was put down to climb, and is taken along again at the foot of the ladder
var _dark_cable: CableView                        # the cable in the hands, whose shadow is a row of steps in a room this dark
var _higher: float = 0.0                          # how much of DRUM_HIGHER it is held up
var _rolf_said: bool = false


func setup(play: MillPlay) -> void:
	_p = play
	name = "Glass"
	_facts = MillGlass.facts_of()


func _ready() -> void:
	_carton = _p.room.get_node("Brought/FibreCarton") as Node3D
	_drum = (load(DRUM) as PackedScene).instantiate() as Node3D
	add_child(_drum)
	InArms.light(_drum)
	_line = MeshInstance3D.new()
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var yellow := StandardMaterial3D.new()
	yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line.material_override = yellow
	add_child(_line)
	_make_ghost()
	_make_box()
	for id: String in LADDERS:
		var ladder: Dictionary = LADDERS[id]
		var made: Interactable = _spot("ladder", id, (ladder["foot"] as Vector3) + Vector3(0, 1.3, 0), 0.24, LADDER_REACH, 2)
		made.along = made.global_transform.affine_inverse() * PackedVector3Array([ladder["foot"], ladder["top"]])
		made.enabled = true  # whoever wants to climb may, at any time
		_spot("glass_hook", id, HOOKS[id], 0.07, ARM, 0)
	for side: String in MillGlass.SIDES:
		_spot("glass_hole", side, HOLES[side], 0.06, 2.4, 0)
		_spot("glass_lead", MillGlass.BOX_OF[side], Vector3.ZERO, 0.06, 1.9, 0)
		# The cord too, and not only what is at the end of it.
		_spots["glass_cord/" + MillGlass.BOX_OF[side]] = _p._spot("glass_lead", MillGlass.BOX_OF[side], Vector3.ZERO, 0.035, 1.9, 0)
	_spot("glass_wall", "wall", Vector3.ZERO, 0.12, WALL_REACH + 0.2, 4)
	_spot("glass_box", "set", (_carton.get_node_or_null("At") as Node3D).global_position if _carton.has_node("At") else _carton.global_position + Vector3(-0.08, 0.14, 0), 0.13, 2.3, 0)
	_spot("glass_drum", "drum", Vector3.ZERO, 0.20, 2.4, 0)
	_hands = LadderHands.new()
	add_child(_hands)
	_p._player.climbed.connect(_on_climbed)
	_p._player.got_off.connect(_on_got_off)


func _spot(kind: String, target: String, at: Vector3, radius: float, reach: float, priority: int) -> Interactable:
	var made: Interactable = _p._spot(kind, target, at, radius, reach, priority)
	_spots[kind + "/" + target] = made
	return made


func _state() -> Dictionary:
	return _p._state


func _glass() -> Dictionary:
	return _p._mill()["glass"]


func _say(key: String, values: Dictionary = {}) -> String:
	return _p._say(key, values)


# ---------------------------------------------------------------------------
# What is so

## The converters are put where they hang, before any cable is laid to them.
func place_boxes() -> void:
	for side: String in MillGlass.SIDES:
		var box: Dictionary = _glass()["boxes"][MillGlass.BOX_OF[side]]
		if str(box["wall"]) != "":
			_p._devices[MillGlass.BOX_OF[side]].global_transform = on_wall(str(box["wall"]), int(box["along"]), int(box["up"]))


func on_wall(wall_id: String, along: int, up: int) -> Transform3D:
	var wall: Dictionary = _facts["walls"][wall_id]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(wall["turn"]))),
			Vector3(int(wall["x"]) + int(wall["dx"]) * along, up, int(wall["z"]) + int(wall["dz"]) * along) * 0.001)


func refresh() -> void:
	var glass: Dictionary = _glass()
	var is_open: bool = bool(glass["open"])
	var ends: Dictionary = glass["ends"]
	_taken_out = is_open and _taken_out and not MillGlass.without(_state(), "box").is_empty()
	if not is_open and _carried != null:
		_let_go_of_drum()
	place_boxes()
	_show_carton(is_open)
	_show_drum()
	for side: String in MillGlass.SIDES:
		_show_box(side)
	for id: String in HOOKS:
		_spots["glass_hook/" + id].enabled = is_open and not (glass["hung"] as Array).has(id)
	for side: String in MillGlass.SIDES:
		_spots["glass_hole/" + side].enabled = is_open and str(ends[side]) == ""
	if _trail.is_empty() and _first_side() != "":
		_trail = _usual_trail()
	var hung: int = (glass["hung"] as Array).size()
	var goes: PackedVector3Array = _fibre_way()
	if _hung_before >= 0 and hung > _hung_before and _shown.size() > 1:
		_lift_from = _even(_shown)
		_lift_to = _even(goes)
		_lift = LIFT_SECONDS
	elif _lift <= 0.0 or hung < _hung_before:
		_lift = 0.0
		_draw(goes)
	else:
		_lift_to = _even(goes)
	_hung_before = hung


func _show_carton(is_open: bool) -> void:
	_carton.visible = is_open and not (MillGlass.without(_state(), "box").is_empty() and str(_glass()["ends"]["office"]) != "" and str(_glass()["ends"]["saw"]) != "")
	var left: int = 0 if _taken_out else MillGlass.without(_state(), "box").size()
	for i: int in [1, 2]:
		(_carton.get_node("Box%d" % i) as Node3D).visible = i <= left
	_spots["glass_box/set"].enabled = is_open and left > 0


## The drum stands in the carton, in the yard, or is in the arms.
func _show_drum() -> void:
	var at: Array = _glass()["at"]
	var spot: Interactable = _spots["glass_drum/drum"]
	_drum.visible = bool(_glass()["open"])
	if _carried != null:
		spot.enabled = false
		return
	if _stands != Vector3.INF:
		_drum.global_transform = Transform3D(Basis(Vector3.UP, 0.7), _stands)
	elif at.is_empty():
		_drum.global_transform = _carton.global_transform * Transform3D(Basis.IDENTITY, (_carton.get_node("DrumAt") as Node3D).position)
	else:
		var feet := Vector3(int(at[0]) * 0.001, 0.0, int(at[1]) * 0.001)
		_drum.global_transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(feet.x, float(_p.room.call("floor_at", feet)), feet.z))
	spot.global_position = _drum.global_position + Vector3(0, 0.17, 0)
	# In the carton it is as small as it looks, so that the converters beside it can be clicked.
	var with_boxes: bool = _stands == Vector3.INF and at.is_empty() and _spots["glass_box/set"].enabled
	spot.radius = 0.11 if with_boxes else 0.20
	spot.enabled = _drum.visible and not (str(_glass()["ends"]["office"]) != "" and str(_glass()["ends"]["saw"]) != "")
	# What has been rolled out is not on it any more.
	var wound: Node3D = _drum.find_child("Wound", true, false) as Node3D
	if wound != null:
		var left: float = 1.0 - 0.22 * clampf(_long(_trail) / 60.0, 0.0, 1.0)
		wound.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, left, left)), Vector3(0, 0.150 * (1.0 - left), 0))


static func _long(points: PackedVector2Array) -> float:
	var out: float = 0.0
	for i: int in points.size() - 1:
		out += points[i].distance_to(points[i + 1])
	return out


# ---------------------------------------------------------------------------
# A converter on its wall, with its lamps and its power lead

func _show_box(side: String) -> void:
	var id: String = MillGlass.BOX_OF[side]
	var box: Dictionary = _glass()["boxes"][id]
	var view: DeviceView = _p._devices[id]
	var is_up: bool = str(box["wall"]) != ""
	var ends: Dictionary = _glass()["ends"]
	var is_lit: bool = str(ends["office"]).contains("/") and str(ends["saw"]).contains("/") and bool(_glass()["boxes"]["m_fo"]["power"]) and bool(_glass()["boxes"]["m_fs"]["power"])
	if is_up:
		view.set_powered(bool(box["power"]))
		view.show_front("Front_Fibre", is_lit)
	var spot: Interactable = _spots["glass_lead/" + id]
	var cord: Interactable = _spots["glass_cord/" + id]
	spot.enabled = is_up
	cord.enabled = is_up
	var now: String = str(box)
	if _lead_shows.get(id, "") == now:
		return
	_lead_shows[id] = now
	if _leads.has(id):
		_leads[id].queue_free()
		_leads.erase(id)
	if not is_up:
		return
	var holder := Node3D.new()
	add_child(holder)
	_leads[id] = holder
	var socket: Dictionary = {}
	if bool(box["power"]):
		socket = _facts["sockets"][MillGlass.socket_for(str(box["wall"]), int(box["along"]), int(box["up"]))]
	var plug: Transform3D = hang_lead(holder, view, socket)
	spot.global_position = plug.origin + view.global_basis.z.normalized() * 0.02
	var run: CableRun = holder.get_child(1) as CableRun
	cord.global_position = plug.origin
	cord.along = cord.global_transform.affine_inverse() * run.points
	spot.set_meta("seen", [holder.get_child(0)])     # the adapter, and not the converter it belongs to
	cord.set_meta("seen", [run])


## How far from the wall a lead hangs to clear the plugs that sit in the same strip.
const PAST_PLUGS := 0.082


## The power lead of a converter with its adapter, in `holder`: to this socket, or hanging loose without one. Gives back where the
## adapter is. tests/cable_rooms.gd hangs it up from every place on the walls.
static func hang_lead(holder: Node3D, view: Node3D, socket: Dictionary) -> Transform3D:
	var out: Vector3 = view.global_basis.z.normalized()
	var side := Vector3(absf(out.z), 0, absf(out.x))
	var wall: float = view.global_position.dot(out)
	# A point in front of this wall: so far along it, so high, and so far out from it.
	var put: Callable = func(along: float, up: float, off_wall: float) -> Vector3: return side * along + Vector3(0, up, 0) + out * (wall + off_wall)
	var from: Vector3 = (view.find_child("Cable_Power", true, false) as Node3D).global_position
	var here: float = from.dot(side)
	var points := PackedVector3Array([from])
	var plug := Transform3D(Basis(Vector3.UP, view.global_rotation.y), from + Vector3(0, -0.40, 0) + out * 0.012)
	if not socket.is_empty():
		var at: Vector3 = Vector3(int(socket["seat"][0]), int(socket["seat"][1]), int(socket["seat"][2])) * 0.001
		plug = Transform3D(Basis(Vector3.UP, deg_to_rad(float(socket["turn"]))), at)
		var off: Vector3 = plug.basis.z
		var is_same_wall: bool = off.dot(out) > 0.5
		var there: float = at.dot(side)
		var low: float = minf(from.y - 0.08, at.y - float(socket["under"]) * 0.001)
		# Clear of what is nailed to the wall just under it, such as the frame of the window.
		var free: float = float(socket["free"]) * 0.001
		var past_sockets: bool = is_same_wall and from.y > at.y and absf(there - here) < 0.35
		points.append(from + Vector3(0, -0.010, 0))
		points.append(put.call(here, from.y - 0.030, PAST_PLUGS if past_sockets and from.y < at.y + 0.13 else free))
		for front: Array in CableMath.fronts:
			# Over the box with the switch in it: along to its edge and down beside it.
			var box: AABB = front[0]
			if from.y > box.end.y and low < box.position.y and box.grow(0.03).has_point(Vector3(from.x, box.get_center().y, from.z)):
				points.append(put.call(here, box.end.y + 0.06, free))
				var middle: float = box.get_center().dot(side)
				here = middle + (1.0 if there >= middle else -1.0) * (box.size.dot(side) * 0.5 + 0.030)
				points.append(put.call(here, box.end.y, free))
		past_sockets = is_same_wall and from.y > at.y and absf(there - here) < 0.35
		if past_sockets:
			if points[points.size() - 1].y > at.y + 0.13:
				points.append(put.call(here, at.y + 0.10, PAST_PLUGS))
			points.append(put.call(here, low + 0.03, PAST_PLUGS))
		else:
			points.append(put.call(here, low + 0.03, free))
		if is_same_wall:
			if absf(there - here) > 0.30:
				points.append(put.call(here + signf(there - here) * 0.12, low, free))
		else:
			# Round the corner of the room, along the one wall and then the other.
			var corner := Vector3(at.x, low, from.z) if absf(out.z) > 0.5 else Vector3(from.x, low, at.z)
			if (from - corner).dot(off) > 0.12:
				points.append(corner + out * 0.024 + off * 0.040)
			points.append(corner + out * 0.032 + off * 0.012)
			if (at - corner).dot(out) > 0.12:
				points.append(corner + off * (free - 0.036) + out * 0.060)
		points.append(Vector3(at.x, low, at.z) + off * (free - 0.036))
	else:
		points.append(from + Vector3(0, -0.035, 0))
		points.append(from + Vector3(0, -0.20, 0) + out * 0.004)
	# Not into the wall beside it, where a corner is close.
	for room: Rect2 in CableMath.Way.floors:
		if room.grow(0.02).has_point(Vector2(from.x, from.z)):
			for i: int in range(1, points.size()):
				points[i].x = clampf(points[i].x, room.position.x + 0.004, room.end.x - 0.004)
				points[i].z = clampf(points[i].z, room.position.y + 0.004, room.end.y - 0.004)
	var adapter: Node3D = (load(ADAPTER) as PackedScene).instantiate() as Node3D
	holder.add_child(adapter)
	adapter.global_transform = plug
	var tail: Node3D = adapter.find_child("Cable_Out", true, false) as Node3D
	var end: Vector3 = tail.global_position if tail != null else plug.origin
	if not socket.is_empty():
		points.append(end + Vector3(0, -0.03, 0))
	points.append(end)
	var run := CableRun.new()
	run.points = _bent(points)
	run.radius = 0.0017
	run.colour = Color("1b1b1c")
	holder.add_child(run)
	return plug


## A thin lead through these points with its corners rounded. It never swings out past them, so it stays clear of the wall.
static func _bent(stops: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in stops.size() - 1:
		var pieces: int = maxi(1, ceili(stops[i].distance_to(stops[i + 1]) / 0.010))
		for k: int in pieces:
			out.append(stops[i].lerp(stops[i + 1], float(k) / float(pieces)))
	out.append(stops[stops.size() - 1])
	for time: int in 10:
		var last: Vector3 = out[0]
		for i: int in range(1, out.size() - 1):
			var here: Vector3 = out[i]
			out[i] = (last + here * 2.0 + out[i + 1]) * 0.25
			last = here
	return out


func _make_ghost() -> void:
	_ghost = (load(BOX) as PackedScene).instantiate() as Node3D
	_ghost_look = StandardMaterial3D.new()
	_ghost_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_look.albedo_color = GHOST_OK
	for part: Node in _ghost.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_override = _ghost_look
		(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	add_child(_ghost)


## What has been taken out of the carton is held between the hands, in the house where one is needed.
func _make_box() -> void:
	_box = Node3D.new()
	add_child(_box)
	# It leans toward the eyes, and the arms do not lean with it.
	var seen: Node3D = (load(BOX) as PackedScene).instantiate() as Node3D
	seen.rotation.x = -0.6
	_box.add_child(seen)
	InArms.take(_box)
	_box.visible = false


func _hold_box() -> void:
	var is_held: bool = _box_for_here() != "" and _p._game._mode == GarageGame.Mode.WALK and _p._in_hand == ""
	var camera: Camera3D = _p._player.camera()
	var level: Basis = _arms_by(camera)
	if is_held:
		_box.global_transform = Transform3D(level, camera.global_position + level * BOX_HOLD)
	_box.visible = is_held


## Which house the player is in and has a converter for, or "".
func _box_for_here() -> String:
	if not _taken_out or _carried != null or _p._game._held != null or _p._held != null or _on_ladder != "":
		return ""
	return _p.spot if MillGlass.without(_state(), "box").has(_p.spot) else ""


## The point on a wall of this house that is looked at.
func _point_at_the_wall() -> void:
	var spot: Interactable = _spots["glass_wall/wall"]
	var side: String = _box_for_here()
	_aim = {}
	if side != "":
		var camera: Camera3D = _p._player.camera()
		var from: Vector3 = camera.global_position
		var way: Vector3 = -camera.global_basis.z
		var nearest: float = WALL_REACH
		for id: String in _facts["walls"]:
			var wall: Dictionary = _facts["walls"][id]
			if str(wall["side"]) != side:
				continue
			var out: Vector3 = Basis(Vector3.UP, deg_to_rad(float(wall["turn"]))) * Vector3(0, 0, 1)
			var corner: Vector3 = Vector3(int(wall["x"]), 0, int(wall["z"])) * 0.001
			var toward: float = -way.dot(out)
			if toward < 0.05:
				continue
			var far: float = (from - corner).dot(out) / toward
			var hit: Vector3 = from + way * far
			var along: float = (hit - corner).dot(Vector3(int(wall["dx"]), 0, int(wall["dz"])))
			if far < 0.1 or far >= nearest or along < 0.0 or along > int(wall["long"]) * 0.001:
				continue
			nearest = far
			_aim = {"wall": id, "along": roundi(along * 1000.0), "up": roundi(hit.y * 1000.0) - 47, "at": hit}
	if not _aim.is_empty():
		_aim["why"] = MillGlass.why_not_there(_aim["wall"], _aim["along"], _aim["up"])
		if str(_aim["why"]) != "":
			_slide()
	spot.enabled = not _aim.is_empty() and str(_aim["why"]) != "GLASS_NO_WALL"
	if spot.enabled:
		spot.global_position = _aim["at"]
		_ghost.global_transform = on_wall(_aim["wall"], _aim["along"], _aim["up"])
		_ghost_look.albedo_color = GHOST_OK if str(_aim["why"]) == "" else GHOST_NO
	_ghost.visible = spot.enabled and Engine.get_process_frames() - _aimed_at <= 2
	if side != "" and (not _ghost.visible or str(_aim["why"]) != "") and _p._in_hand == "":
		# Where there is room for one is seen from across the room, and not only by whoever points there.
		var usual: Dictionary = _facts["usual"][side]
		_ghost.global_transform = on_wall(usual["wall"], int(usual["along"]), int(usual["up"]))
		_ghost_look.albedo_color = GHOST_OK
		_ghost.visible = true


## Beside something that is in the way it goes to the nearest place where there is room.
func _slide() -> void:
	var asked: Array = [_aim["wall"], int(_aim["along"]) / 10, int(_aim["up"]) / 10]
	if _slid.is_empty() or _slid[0] != asked:
		_slid = [asked, MillGlass.nearest_place(_aim["wall"], _aim["along"], _aim["up"], SNAP)]
	var place: Vector2i = _slid[1]
	if place.x < 0:
		return
	_aim["along"] = place.x
	_aim["up"] = place.y
	_aim["why"] = ""


# ---------------------------------------------------------------------------
# The fibre outdoors

func _first_side() -> String:
	# The end that was brought in first is the one the trail begins at.
	var ends: Dictionary = _glass()["ends"]
	if not _trail.is_empty():
		var from: Vector2 = _trail[0]
		var office: Vector2 = _flat(HOLES[OFFICE])
		var near: String = OFFICE if from.distance_to(office) < from.distance_to(_flat(HOLES[SAW])) else SAW
		if str(ends[near]) != "":
			return near
	return OFFICE if str(ends[OFFICE]) != "" else SAW if str(ends[SAW]) != "" else ""


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## Where it lies when nobody has seen it being laid: the way one walks, as far as the drum.
func _usual_trail() -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Array in _facts["way"]:
		out.append(Vector2(int(point[0]), int(point[1])) * 0.001)
	if _first_side() == SAW:
		out.reverse()
	var at: Array = _glass()["at"]
	if at.size() == 2:
		var drum := Vector2(int(at[0]), int(at[1])) * 0.001
		var last: int = _nearest(out, drum)
		out = out.slice(0, maxi(last, 0) + 1)
		out.append(drum)
	return out


static func _nearest(points: PackedVector2Array, to: Vector2) -> int:
	var best: int = 0
	for i: int in points.size():
		if points[i].distance_squared_to(to) < points[best].distance_squared_to(to):
			best = i
	return best


## It runs out behind whoever carries the drum, and is wound in again when he goes back the same way.
func _roll_out(at: Vector2) -> void:
	if _trail.is_empty():
		return
	for i: int in _trail.size() - 3:
		if _trail[i + 1].distance_to(at) < CRUMB * 0.8:
			_trail = _trail.slice(0, i + 2)
			break
	if _trail[-1].distance_to(at) > CRUMB:
		_trail.append(at)


## A place on the ground. `astray` is how far it lies beside the way, and `far` how much of the fibre lies before it.
func _ground(at: Vector2, astray: float = 0.0, far: float = 0.0) -> Vector3:
	var feet := Vector3(at.x, 0.0, at.y)
	feet.x += astray * (0.09 * sin(far * 1.9) + 0.06 * sin(far * 0.8))
	feet.z += astray * 0.09 * cos(far * 1.5)
	feet.y = float(_p.room.call("floor_at", feet)) + 0.010
	return feet


## All of it that is out of doors: from the first house, up in its hooks or down in the sand, to the other house or the drum.
func _fibre_way() -> PackedVector3Array:
	var out := PackedVector3Array()
	var first: String = _first_side()
	if first == "":
		return out
	var other: String = SAW if first == OFFICE else OFFICE
	var is_laid: bool = str(_glass()["ends"][other]) != ""
	var hooks: Array = HOOKS.keys()
	if first == SAW:
		hooks.reverse()
	# What it goes through, and whether it hangs free from there to the next.
	var stops: Array[Dictionary] = [{"at": HOLES[first], "away": HOLE_OUT[first], "hook": false, "free": true}]
	for id: String in hooks:
		if (_glass()["hung"] as Array).has(id):
			stops.append({"at": HOOKS[id], "away": LADDERS[id]["out"], "hook": true, "free": true})
		else:
			stops[-1]["free"] = false
	if is_laid:
		stops.append({"at": HOLES[other], "away": HOLE_OUT[other], "hook": false, "free": false})
	else:
		stops[-1]["free"] = false
	out.append(stops[0]["at"])
	for i: int in stops.size():
		var stop: Dictionary = stops[i]
		var over: Vector3 = _over(stops, i)
		if i > 0:
			var before: Dictionary = stops[i - 1]
			var low: bool = not bool(before["free"])
			var from: Vector3 = out[-1]
			var into := PackedVector3Array([stop["at"]])
			if bool(stop["hook"]):
				into = _round(stop["at"], -over, from, low or not bool(before["hook"]))
				into.reverse()
			if low:
				_down(out, before["away"], bool(before["hook"]))
				_along_the_ground(out, _flat(before["at"]), _flat(stop["at"]))
				var up := PackedVector3Array([into[0]])
				_down(up, stop["away"], bool(stop["hook"]))
				up.reverse()
				out.append_array(up)
			elif bool(before["hook"]) and bool(stop["hook"]):
				_span(out, from, into[0])
			elif bool(stop["hook"]):
				_loop(out, from, before["away"], into[0])
			else:
				var back := PackedVector3Array([into[0]])
				_loop(back, into[0], stop["away"], from)
				back.reverse()
				out.append_array(back)
			out.append_array(into)
		if bool(stop["hook"]):
			var next: Dictionary = stops[i + 1] if i + 1 < stops.size() else {}
			out.append_array(_round(stop["at"], over, next.get("at", stop["at"]), not bool(stop["free"]) or not bool(next.get("hook", false))))
	if not is_laid:
		var drum: Vector3 = (_carried if _carried != null else _drum).global_position + Vector3(0, 0.05, 0)
		_down(out, stops[-1]["away"], bool(stops[-1]["hook"]))
		_along_the_ground(out, _flat(stops[-1]["at"]), _flat(drum))
		out.append(drum)
	return out


## Which way it goes over a hook, seen from above: on toward the next one, or along the wall when it hangs straight down on both sides.
func _over(stops: Array[Dictionary], i: int) -> Vector3:
	var way := Vector3.ZERO
	for k: int in [i - 1, i]:
		if k >= 0 and k + 1 < stops.size() and bool(stops[k]["free"]) and bool(stops[k]["hook"]) and bool(stops[k + 1]["hook"]):
			var there: Vector3 = (stops[k + 1]["at"] as Vector3) - (stops[k]["at"] as Vector3)
			way += Vector3(there.x, 0, there.z).normalized()
	if way.length() > 0.1:
		return way.normalized()
	return (stops[i]["away"] as Vector3).cross(Vector3.UP).normalized()


## One side of the bend over a hook. Glass is never bent sharply: it goes round in a wide curve until it points where it is going.
static func _round(top: Vector3, side: Vector3, to: Vector3, is_down: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	for step: int in range(1, 10):
		var turned: float = deg_to_rad(step * 10.0)
		var at: Vector3 = top + side * BEND * sin(turned) + Vector3(0, BEND * (cos(turned) - 1.0), 0)
		if not is_down:
			var rest: Vector3 = to - at
			if atan2(-rest.y, rest.dot(side)) + 0.07 < turned:
				break
		out.append(at)
	if out.is_empty():
		out.append(top + side * 0.012)
	return out


## Out of the wall, down a little so that the rain drips off there, and up to the hook.
static func _loop(out: PackedVector3Array, from: Vector3, away: Vector3, to: Vector3) -> void:
	var low: Vector3 = to + (to - from) * Vector3(1, 0, 1) * 0.4 + away * 0.05
	_curve(out, from, from + away * 0.17 + Vector3(0, -0.05, 0), Vector3(low.x, from.y - 0.24, low.z), to)


static func _curve(out: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for i: int in range(1, 19):
		out.append(a.bezier_interpolate(b, c, d, i / 18.0))


## Between two hooks, with its own weight in the middle.
func _span(out: PackedVector3Array, a: Vector3, b: Vector3) -> void:
	var far: float = a.distance_to(b)
	var n: int = clampi(ceili(far / 0.6), 4, 60)
	var sag: float = far * 0.018
	for i: int in range(1, n):
		var t: float = float(i) / n
		out.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))


## From where the line has come to, down to the ground and out from the wall.
func _down(out: PackedVector3Array, away: Vector3, is_hanging: bool) -> void:
	var from: Vector3 = out[-1]
	var foot: Vector3 = _ground(_flat(from + away * 0.62))
	var high: float = from.y - foot.y
	_curve(out, from, from + Vector3(0, -high * 0.72, 0) + away * 0.05 if is_hanging else from + away * 0.20 + Vector3(0, -0.03, 0), foot - away * 0.46, foot)


func _along_the_ground(out: PackedVector3Array, from: Vector2, to: Vector2) -> void:
	var a: int = _nearest(_trail, from)
	var b: int = _nearest(_trail, to)
	if b <= a + 1:
		return
	# A fibre off a drum does not lie straight, but it has no corners either: the way walked is rounded, and then it wanders a little.
	var way: PackedVector2Array = _trail.slice(a + 1, b + 1)
	var laid := PackedVector2Array([way[0]])
	for i: int in way.size() - 1:
		var n: int = maxi(1, ceili(way[i].distance_to(way[i + 1]) / LAY))
		for k: int in n:
			laid.append(way[i].lerp(way[i + 1], float(k + 1) / n))
	for time: int in 8:
		var was: Vector2 = laid[0]
		for i: int in range(1, laid.size() - 1):
			var here: Vector2 = laid[i]
			laid[i] = (was + here * 2.0 + laid[i + 1]) * 0.25
			was = here
	for i: int in laid.size() - 1:
		out.append(_ground(laid[i], minf(minf(i, laid.size() - 1 - i) * 0.15, 1.0), i * LAY))


## The same line in as many points as every other one, so that one can become the other.
static func _even(line: PackedVector3Array) -> PackedVector3Array:
	if line.size() < 2:
		return line
	var gone := PackedFloat32Array([0.0])
	for i: int in line.size() - 1:
		gone.append(gone[-1] + line[i].distance_to(line[i + 1]))
	var out := PackedVector3Array()
	var k: int = 0
	for i: int in STEPS:
		var want: float = gone[-1] * float(i) / (STEPS - 1)
		while k < line.size() - 2 and gone[k + 1] < want:
			k += 1
		out.append(line[k].lerp(line[k + 1], clampf((want - gone[k]) / maxf(gone[k + 1] - gone[k], 0.0001), 0.0, 1.0)))
	return out


func _draw(line: PackedVector3Array) -> void:
	var clean := PackedVector3Array()
	for point: Vector3 in line:
		if clean.is_empty() or clean[-1].distance_to(point) > 0.004:
			clean.append(point)
	_shown = clean
	_line.visible = clean.size() > 1
	if _line.visible:
		_line.mesh = CableRun.build_tube(clean, THICK, 4)
		var sky: Vector3 = _p.room.call("sky_light")
		# Yellow is the last colour one sees in the dusk: it fades slower than what is around it.
		var strong: float = clampf(pow(maxf(sky.x, maxf(sky.y, sky.z)), 0.6), 0.14, 1.0)
		(_line.material_override as StandardMaterial3D).albedo_color = Color(YELLOW.r * strong, YELLOW.g * strong, YELLOW.b * strong)


# ---------------------------------------------------------------------------
# Every frame

func tick(delta: float) -> void:
	_point_at_the_wall()
	_hold_box()
	_follow_with_signs(delta)
	_no_shadow_of_held()
	if _carried == null and _drum.visible:
		InArms.of(_drum).set_sky(_p.room.call("sky_light"), 0.0 if _p.spot in [OFFICE, SAW] and _stands != Vector3.INF or (_glass()["at"] as Array).is_empty() else 1.0)
	if not _p.spot in [OFFICE, SAW]:
		_last_out = _p._player.global_position
	if _carried != null:
		_hold(delta)
	if _lift > 0.0:
		_lift = maxf(0.0, _lift - delta)
		var t: float = 1.0 - _lift / LIFT_SECONDS
		# Up over where it is going to hang, and down again: twice, and less each time.
		var part: float = 1.0 - exp(-5.0 * t) * cos(9.0 * t) if t < 1.0 else 1.0
		var line := PackedVector3Array()
		for i: int in STEPS:
			line.append(_lift_from[i].lerp(_lift_to[i], part))
		_draw(line if _lift > 0.0 else _fibre_way())
	if _on_ladder != "":
		_look_at_the_work(delta)
		_hands.work_at = _work_by_the_ladder()
		_hands.follow(_p._player.climbed_so_far(), delta, _p.room.call("sky_light"), _p._player.camera())


## Near the top he turns to what he came up for, once for each thing. The mouse goes before it, as always.
func _look_at_the_work(delta: float) -> void:
	if _glance > 0.0:
		_glance -= delta
		if _glance <= 0.0:
			_p._player.turn_back(0.0)
	var work: Vector3 = _work_by_the_ladder()
	if work == Vector3.INF or work == _glanced_at or _p._player.climbed_so_far() < float(LADDERS[_on_ladder]["highest"]) - 0.30:
		return
	_glanced_at = work
	_glance = GLANCE + 0.1
	_p._player.turn_head(func() -> Vector3: return work, GLANCE)


func _work_by_the_ladder() -> Vector3:
	if _hole_by(_on_ladder) != "":
		return HOLES[_hole_by(_on_ladder)]
	return HOOKS[_on_ladder] if _can_hang(_on_ladder) else Vector3.INF


func _no_shadow_of_held() -> void:
	if _p._game._held == _dark_cable:
		return
	if is_instance_valid(_dark_cable):
		_dark_cable.throw_shadow(true)
	_dark_cable = _p._game._held
	if _dark_cable != null:
		_dark_cable.throw_shadow(false)


## Whoever carries the drum walks from one place to the next, and nothing else happens that would move the signs.
func _follow_with_signs(delta: float) -> void:
	_signs_clock -= delta
	if _signs_clock > 0.0 or (_carried == null and _on_ladder == ""):
		return
	_signs_clock = LOOK_AGAIN
	var now: String = str([_p.spot, _on_ladder, _is_by_the_shed(), MillGlass.step(_state())])
	if now != _signs:
		_signs = now
		_p._game._steps._refresh_guide()


func _is_by_the_shed() -> bool:
	return _spots["glass_hook/shed"].enabled and _flat(_p._player.global_position if _carried != null else _drum.global_position).distance_to(_flat(HOOKS["shed"])) < 11.0


func is_carrying() -> bool:
	return _carried != null


func _hold(delta: float) -> void:
	if _first_side() != "" and _p.spot in [OFFICE, SAW]:
		_set_down(_last_out)
		_p._hud.say(_say("glass_drum_stays"), 5.0)
		return
	var camera: Camera3D = _p._player.camera()
	var level: Basis = _arms_by(camera)
	_higher = lerpf(_higher, 1.0 if _p._hud.spoken_text() != "" else 0.0, clampf(delta * 5.0, 0.0, 1.0))
	_nearer = lerpf(_nearer, _too_close(level), clampf(delta * 9.0, 0.0, 1.0))
	var wanted := Transform3D(level, camera.global_position + level * (DRUM_HOLD + DRUM_HIGHER * _higher + Vector3(0, -0.35, 0.65) * _nearer))
	InArms.of(_carried).set_sky(_p.room.call("sky_light"), _p._open)
	_carried.global_transform = wanted if _carried.global_position.distance_to(wanted.origin) > 3.0 else _carried.global_transform.interpolate_with(wanted, clampf(delta * 14.0, 0.0, 1.0))
	if _first_side() == "":
		return
	_roll_out(_flat(_p._player.global_position))
	_line_clock -= delta
	if _line_clock <= 0.0 and _lift <= 0.0:
		_line_clock = 0.05
		_draw(_fibre_way())


## Level while one looks ahead. Whoever looks down sees it as before, and not his own arms from above.
func _arms_by(camera: Camera3D) -> Basis:
	var turned: Vector3 = camera.global_basis.get_euler()
	return Basis(Vector3.UP, turned.y) * Basis(Vector3.RIGHT, minf(0.0, turned.x + LEVEL_TO))


## How much of the arms' length there is no room for: in a doorway the drum is held in against the body.
func _too_close(level: Basis) -> float:
	var player: Player = _p._player
	var ahead: Vector3 = (-level.z * Vector3(1, 0, 1)).normalized()
	var from: Vector3 = player.camera().global_position + Vector3(0, -0.45, 0)
	var most: float = 0.0
	for side: float in [-0.30, 0.0, 0.30]:
		var start: Vector3 = from + ahead.cross(Vector3.UP) * side
		var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + ahead * ARMS_LONG, player.collision_mask, [player.get_rid()]))
		if not hit.is_empty():
			most = maxf(most, ARMS_LONG - start.distance_to(hit["position"]))
	return minf(most, 0.55)


func _take_drum() -> void:
	_carried = _drum
	InArms.take(_carried)
	_p._player.carrying = true
	_stands = Vector3.INF
	_signs = ""
	_p._sounds.play("cable_take", -4.0)
	if not _taken_out and MillGlass.without(_state(), "box").size() == 2:
		_p._hud.say(_say("glass_boxes_stay"), 5.0)
	# How it goes over the yard is said before the first ladder, also to whoever runs the fibre before anything else.
	if _first_side() == "" and not _told_run and _p._game._guide_step == "mill_fibre_walls":
		_told_run = true
		_p._game._talk._friend_say(SiteLines.step(_state(), _p._game._isp, "mill_fibre_run", "say"), 0.3)
	refresh()
	_p._game._steps._refresh_guide()


func _let_go_of_drum() -> void:
	InArms.light(_carried)
	_carried = null
	_p._player.carrying = false


## On the ground at this place. Indoors nothing of it is in a wall yet, so it only stands there, and the host knows of no change.
func _set_down(at: Vector3) -> void:
	_let_go_of_drum()
	_p._game._talk._friend_check.call_deferred()  # he kept quiet while it was carried
	if _first_side() == "" and _p.spot in [OFFICE, SAW]:
		_stands = Vector3(at.x, float(_p.room.call("floor_at", at)), at.z)
		_p._sounds.play_at("cable_drop", at, -6.0)
		refresh()
		return
	_roll_out(_flat(at))
	var reply: Dictionary = _p._host.submit(LayFibreCommand.new(roundi(at.x * 1000.0), roundi(at.z * 1000.0)))
	if not bool(reply["ok"]):
		_p._hud.say(str(reply["text"]), 5.0)
	_p._sounds.play_at("cable_drop", at, -2.0)
	refresh()


func put_back() -> bool:
	if _carried == null:
		return false
	var player: Player = _p._player
	_set_down(_in_front(player))
	_p._hud.say(_say("glass_drum_down"), 3.0)
	_p._game._steps._refresh_guide()
	return true


## Half a metre in front of the feet, or as far as there is room.
func _in_front(player: Player) -> Vector3:
	var from: Vector3 = player.global_position + Vector3(0, 0.25, 0)
	var way: Vector3 = -player.global_basis.z
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 0.80, player.collision_mask, [player.get_rid()]))
	var far: float = 0.55 if hit.is_empty() else maxf(0.0, from.distance_to(hit["position"]) - 0.25)
	return player.global_position + way * far


## Everything is let go of when the player leaves.
func leave() -> void:
	if _carried != null:
		_let_go_of_drum()
	if _on_ladder != "":
		_p._player.stop_climbing()
	if _p._player.climbed.is_connected(_on_climbed):
		_p._player.climbed.disconnect(_on_climbed)
		_p._player.got_off.disconnect(_on_got_off)


# ---------------------------------------------------------------------------
# Ladders

func _climb(id: String) -> void:
	var ladder: Dictionary = LADDERS[id]
	var out: Vector3 = ladder["out"]
	_had_drum = _carried != null
	if _carried != null:
		# Both hands are needed. It is put down beside the foot of the ladder.
		_set_down((ladder["foot"] as Vector3) + out * 0.75 + out.cross(Vector3.UP) * (0.75 if id != "sawhouse" else -0.75))
	_on_ladder = id
	_glanced_at = Vector3.INF
	_spots["ladder/" + id].enabled = false
	_p._player.climb_on(ladder["foot"], ladder["top"], out, float(ladder["rung"]), float(ladder["highest"]), float(ladder["first"]))
	_hands.hold(ladder["foot"], ladder["top"], out, float(ladder["rung"]), float(ladder["first"]))
	_hands.light_up(_p.room.get_node("Outside/Ladders"), true)
	_p._hud.say(_say("ladder_how"), 4.0)
	_p._sounds.play_at(str(ladder["sound"]), ladder["foot"], -3.0)
	_p._game._steps._refresh_guide()
	if id == "hut" and not _rolf_said and _p.people.has("rolf") and _p.people["rolf"].global_position.distance_to(ladder["foot"]) < 5.0:
		_rolf_said = true
		_p.say_aloud("rolf", _say("ladder_rolf"))


func _on_climbed(_rung: int) -> void:
	if _on_ladder != "":
		_p._sounds.play_at(str(LADDERS[_on_ladder]["sound"]), _p._player.global_position + Vector3(0, 0.2, 0), -5.0)


func _on_got_off() -> void:
	var was_on: String = _on_ladder
	if _on_ladder != "":
		_spots["ladder/" + _on_ladder].enabled = true
	_on_ladder = ""
	if _glance > 0.0:
		_glance = 0.0
		_p._player.turn_back(0.0)
	_signs = ""
	_hands.let_go()
	_hands.light_up(_p.room.get_node("Outside/Ladders"), false)
	_p._sounds.play(_p.step_sound(), -2.0)
	# Down again, and on to the next ladder with it: there is nothing to choose, so there is nothing to click.
	if _had_drum and _spots["glass_drum/drum"].enabled and _p._in_hand == "" and _p._game._held == null:
		_take_drum()
	_had_drum = false
	_p._game._steps._refresh_guide()
	_p._game._talk._friend_check.call_deferred()
	if was_on != "" and _can_hang(was_on) and not _told_left.has(was_on):
		_told_left[was_on] = true
		_p._game._talk._friend_remark(_say("glass_hook_left_" + was_on))


## The fibre gets as far as this hook, and is not in it.
func _can_hang(id: String) -> bool:
	return _spots["glass_hook/" + id].enabled and MillGlass.gets_to(_glass(), id)


## The hole beside this ladder, when the drum is by it and nothing has come in there: "office", "saw" or "".
func _hole_by(id: String) -> String:
	var side: String = str(LADDER_BY.find_key(id)) if LADDER_BY.values().has(id) else ""
	if side == "" or not _spots["glass_hole/" + side].enabled or (_glass()["at"] as Array).size() != 2:
		return ""
	var hole: Array = _facts["holes"][side]
	var there := Vector2(int(hole[0]), int(hole[1])) * 0.001
	return side if _flat(_drum.global_position).distance_to(there) * 1000.0 <= float(_facts["by_the_hole"]) else ""


# ---------------------------------------------------------------------------
# What the card says, and he on the phone, while something is in the hands

## The same three as in PlacePlay.in_the_middle_of(), or {}.
func in_the_middle_of() -> Dictionary:
	var words: String = ""
	var task: String = "glass_task_run"
	if _on_ladder != "" and _hole_by(_on_ladder) != "":
		words = "card_hole_" + _on_ladder
	elif _on_ladder != "" and _can_hang(_on_ladder):
		words = "card_hook_" + _on_ladder
		task = "glass_task_hang"
	elif _carried != null:
		words = "card_drum_first" if _first_side() == "" else "card_drum_" + _side_left()
	return {} if words == "" else {"task": _say(task), "where": _say(words), "say": _say(words)}


## The house where nothing has come in yet, when it has in the other one.
func _side_left() -> String:
	return SAW if _first_side() == OFFICE else OFFICE


## Where the converters are that are not up yet, or "" when the step is about something else.
func card_line() -> String:
	if _p._game._guide_step == "mill_fibre_join":
		var next: Dictionary = MillGlass.next_plug(_state(), _p.spot)
		return "" if next.is_empty() else _say("card_%s_%s" % [next["do"], next["side"]])
	var left: Array = MillGlass.without(_state(), "box")
	if left.is_empty() or not bool(_glass()["open"]) or _p._game._guide_step != "mill_fibre_walls":
		return ""
	var where: String = "with" if _taken_out else "carton"
	return _say("card_boxes_" + where) if left.size() == 2 else _say("card_box_%s_%s" % [where, left[0]])


func has_told(step: String) -> bool:
	return step == "mill_fibre_run" and _told_run


## With one end of a new cable in a converter, or in what a converter has to be joined to: where the other end goes.
func held_words() -> String:
	var goes: Array = _goes_to(_p._game._held_fixed_port)
	return "" if goes.is_empty() else _say("card_held_" + str(goes[0]))


## [the words for it, the sockets the other end of this cable fits in], or [].
func _goes_to(held: String) -> Array:
	var from: String = held.get_slice("/", 0)
	if from == "m_fo":
		return ["switch", Guide.free_ports(_state(), "m_office", NetworkSim.WAN).filter(func(port: String) -> bool: return _p._line_in(port) == "")]
	if from == "m_fs":
		return ["pc", ["m_saw/eth0"]]
	for side: String in MillGlass.SIDES:
		var id: String = MillGlass.BOX_OF[side]
		if from == ("m_office" if side == OFFICE else "m_saw") and _is_free(id, "lan"):
			return ["mc1", [id + "/lan"]]
	return []


func _is_free(id: String, port: String) -> bool:
	var box: Dictionary = _state()["devices"][id]
	return bool(box["present"]) and str(box["ports"][port]["peer"]) == "" and not _p._is_used(id + "/" + port) and _p._line_in(id + "/" + port) == ""


## The plug or the cable in the hand goes in something here, whatever the step is about.
func has_place_for_it() -> bool:
	if _p._in_hand == MillPlay.FIBRE:
		return MillGlass.BOX_OF.has(_p.spot) and _is_free(MillGlass.BOX_OF[_p.spot], "fibre")
	return _p._in_hand == "" and _p._game._held != null and held_words() != ""


func _tag_ports(words: String, ports: Array) -> Dictionary:
	var steps: StepView = _p._game._steps
	return {"text": _say(words), "mouths": steps._mouths(ports), "around": steps._around_port(ports), "kind": "port", "targets": ports, "free": ports.size() > 1}


## One thing at a time: the plug, the old cable, or the new one with both its ends.
func _marks_to_join() -> Array[Dictionary]:
	if _p._in_hand != "":
		var here: Array[Dictionary] = []
		if has_place_for_it():
			here.append(_tag_ports("mark_glass_plug", [MillGlass.BOX_OF[_p.spot] + "/fibre"]))
		return here
	if _p._game._held != null:
		var goes: Array = _goes_to(_p._game._held_fixed_port)
		if goes.is_empty() or (goes[1] as Array).is_empty():
			return []
		var one: Array[Dictionary] = [_tag_ports("mark_port" if (goes[1] as Array).size() > 1 else "mark_glass_other", goes[1])]
		return one
	var next: Dictionary = MillGlass.next_plug(_state(), _p.spot)
	if next.is_empty():
		return []
	var side: String = next["side"]
	if _p.spot != side:
		return _p._way(side)
	match str(next["do"]):
		"fibre":
			return _tag("mark_plug", _p._plug_spots["%s/%s" % [MillPlay.FIBRE, side]])
		"black":
			return _p._marks_for_black(_state()["firm"]["mill"].get("black_in", []))
	var lan: Array[Dictionary] = [_tag_ports("mark_glass_lan", [MillGlass.BOX_OF[side] + "/lan"])]
	return lan


# ---------------------------------------------------------------------------
# Looking and clicking

func prompt(target: Interactable, free_hands: String) -> Array:
	if _carried != null and not target.kind in ["ladder", "glass_box"]:
		return [_say("glass_carry"), false, _say("glass_carry_how")]
	match target.kind:
		"ladder":
			return [] if _on_ladder != "" else [_say("ladder_up"), _p._game._held == null, "" if _p._game._held == null else _say("ladder_free")]
		"glass_wall":
			_aimed_at = Engine.get_process_frames()
			var why: String = str(_aim.get("why", ""))
			return [_say("glass_screw"), why == "", "" if why == "" else _error(why)]
		"glass_box":
			return [_say("glass_take_boxes" if MillGlass.without(_state(), "box").size() == 2 else "glass_take_box"), free_hands == "" or _carried != null, free_hands]
		"glass_drum":
			return [_say("glass_take_drum"), free_hands == "" and _on_ladder == "", free_hands]
		"glass_lead":
			var is_in: bool = bool(_glass()["boxes"][target.target]["power"])
			return [_say("glass_lead_out" if is_in else "glass_lead_in"), free_hands == "", free_hands]
		"glass_hole":
			if _on_ladder == "":
				return [_say("glass_hole"), false, _say("glass_too_high")]
			return [_say("glass_hole"), true, ""]
		"glass_hook":
			return [_say("glass_hook"), _on_ladder != "", "" if _on_ladder != "" else _say("glass_too_high")]
	return []


func _error(code: String) -> String:
	return str((OutWork.read_file("res://data/command_errors.json") as Dictionary).get(code, ""))


func use(target: Interactable) -> void:
	if _carried != null and not target.kind in ["ladder", "glass_box"]:
		_p._hud.nudge_prompt()
		return
	match target.kind:
		"ladder":
			if _on_ladder == "" and _p._game._held == null:
				_climb(target.target)
			else:
				_p._hud.nudge_prompt()
		"glass_wall":
			_screw_up()
		"glass_box":
			_taken_out = true
			_p._sounds.play("paper", -4.0)
			_p._hud.say(_say("glass_taken", {"boxes": _say("glass_two" if MillGlass.without(_state(), "box").size() == 2 else "glass_one")}), 6.0)
			refresh()
			_p._game._steps._refresh_guide()
		"glass_drum":
			_take_drum()
		"glass_lead":
			var id: String = target.target
			var was_in: bool = bool(_glass()["boxes"][id]["power"])
			if _done(BoxLeadCommand.new(id, not was_in)):
				_p._sounds.play_at("plug_strip_out" if was_in else "plug_in", target.global_position)
				_p._hud.say(_say("glass_lead_is_out" if was_in else "glass_lead_is_in"), 4.0)
		"glass_hole":
			if _on_ladder == "":
				_p._hud.nudge_prompt()
				return
			var is_first: bool = _first_side() == ""
			if is_first:
				_trail = PackedVector2Array([_flat(HOLES[target.target] + HOLE_OUT[target.target] * 0.3), _flat(_drum.global_position)])
			if _done(FibreEndCommand.new(target.target, MillGlass.IN)):
				_hands.reach(target.global_position)
				_p._sounds.play_at("plug_in", target.global_position, -4.0)
				_p._hud.say(_say("glass_in_hang" if _can_hang(_on_ladder) else "glass_in_first" if is_first else "glass_in_second"), 6.0)
			elif is_first:
				_trail.clear()
		"glass_hook":
			if _on_ladder == "":
				_p._hud.nudge_prompt()
			elif _done(LayFibreCommand.new(0, 0, target.target)):
				_hands.reach(target.global_position)
				_p._sounds.play_at("cable_take", target.global_position, -3.0)
				if MillGlass.is_low(_state()) or not MillGlass.step(_state()) == "":
					_p._hud.say(_say("glass_hung"), 3.0)


func _done(command: NetCommand) -> bool:
	var reply: Dictionary = _p._host.submit(command)
	if not bool(reply["ok"]):
		_p._hud.say(str(reply["text"]), 6.0)
	_p._game._steps._refresh_guide()
	return bool(reply["ok"])


func _screw_up() -> void:
	if _aim.is_empty() or str(_aim["why"]) != "":
		_p._hud.nudge_prompt()
		return
	var at: Vector3 = _aim["at"]
	if _done(WallBoxCommand.new(_aim["wall"], _aim["along"], _aim["up"])):
		_p._sounds.play_at("screw", at, -3.0)
		_p._hud.say(_say("glass_up"), 4.0)


# ---------------------------------------------------------------------------
# The yellow tags

func is_on_ladder() -> bool:
	return _on_ladder != ""


func marks(step: String) -> Array[Dictionary]:
	if _on_ladder != "":
		var there: Array[Dictionary] = []
		if _hole_by(_on_ladder) != "":
			there = _tag("mark_glass_hole", _spots["glass_hole/" + _hole_by(_on_ladder)])
		elif _can_hang(_on_ladder):
			there = _tag("mark_glass_hook", _spots["glass_hook/" + _on_ladder])
		if not there.is_empty():
			there[0]["stays"] = true
			return there
	if _carried != null:
		var run: Array[Dictionary] = _marks_to_run()
		if _p.spot == OFFICE and not _taken_out and _spots["glass_box/set"].enabled:
			# They go in the pockets, and then nobody has to walk back for them.
			run.append_array(_tag("mark_glass_box", _spots["glass_box/set"]))
		return run
	match step:
		"mill_fibre_walls":
			if not _taken_out:
				return _tag("mark_glass_box", _spots["glass_box/set"]) if _p.spot == OFFICE else _p._way(OFFICE)
			var sides: Array = MillGlass.without(_state(), "box")
			if not sides.has(_p.spot):
				var on: Array[Dictionary] = _p._way(str(sides[0]))
				# The drum goes the same way, and nobody has to walk there twice.
				if _p.spot == OFFICE and _first_side() == "" and _stands == Vector3.INF and (_glass()["at"] as Array).is_empty():
					on.append_array(_tag("mark_glass_drum", _spots["glass_drum/drum"]))
				return on
			var usual: Dictionary = _facts["usual"][_p.spot]
			return [{"text": _say("mark_glass_wall"), "at": on_wall(usual["wall"], int(usual["along"]), int(usual["up"])).origin + Vector3(0, 0.10, 0)}]
		"mill_fibre_power":
			var dark: String = str(MillGlass.without(_state(), "power")[0]) if not MillGlass.without(_state(), "power").has(_p.spot) else _p.spot
			return _tag("mark_glass_lead", _spots["glass_lead/" + MillGlass.BOX_OF[dark]]) if _p.spot == dark else _p._way(dark)
		"mill_fibre_run":
			return _marks_to_run()
		"mill_fibre_join":
			return _marks_to_join()
		"mill_fibre_up":
			return _marks_to_hang()
	return []


func _marks_to_run() -> Array[Dictionary]:
	var first: String = _first_side()
	var to: String = OFFICE if first in ["", SAW] else SAW
	# Whoever has taken it to the saw house already begins there.
	var at: Vector3 = _p._player.global_position if _carried != null else _drum.global_position
	if first == "" and _flat(at).distance_to(_flat(HOLES[SAW])) < _flat(at).distance_to(_flat(HOLES[OFFICE])):
		to = SAW
	var is_near: bool = _flat(at).distance_to(_flat(HOLES[to])) * 1000.0 < float(_facts["by_the_hole"])
	if _carried == null and not is_near:
		if (_glass()["at"] as Array).is_empty() and _p.spot != OFFICE:
			return _p._way(OFFICE)
		return _tag("mark_glass_drum", _spots["glass_drum/drum"]) if (_glass()["at"] as Array).is_empty() or _stands != Vector3.INF or not _p.spot in [OFFICE, SAW] else _p._way(MillPlay.YARD)
	if _p.spot in [OFFICE, SAW]:
		return _p._way(MillPlay.YARD)
	var out: Array[Dictionary] = _tag("mark_ladder", _spots["ladder/" + LADDER_BY[to]])
	if first == "" and _carried != null:
		# Either house will do to begin with.
		out.append_array(_tag("mark_ladder", _spots["ladder/" + LADDER_BY[OFFICE if to == SAW else SAW]]))
	elif first != "" and _is_by_the_shed():
		out = _tag("mark_ladder", _spots["ladder/shed"])
	return out


func _marks_to_hang() -> Array[Dictionary]:
	if _p.spot in [OFFICE, SAW]:
		return _p._way(MillPlay.YARD)
	var out: Array[Dictionary] = []
	for id: String in HOOKS:
		if _spots["glass_hook/" + id].enabled and id != _on_ladder:
			out.append_array(_tag("mark_ladder", _spots["ladder/" + id]))
	return out


func _tag(words: String, at: Interactable) -> Array[Dictionary]:
	return [{"text": _say(words), "at": at.global_position + Vector3(0, 0.03 if words == "mark_plug" else 0.12, 0), "kind": at.kind, "targets": [at.target]}]
