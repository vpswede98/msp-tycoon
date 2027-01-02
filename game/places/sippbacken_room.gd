class_name SippbackenRoom
extends Node3D
## Sippbacken as a place: its doors, its lamps, the low sun of January through the corridor's window, and what moves by itself.
## It shows what it is told and decides nothing.
##
## Built by tools/godot/build_sippbacken.gd. Its light is `environment`: put that on the camera that looks at it.

signal door_moved(which: String, open: bool)      ## when a door begins to move, for the sound
signal door_refused(which: String)                ## somebody pulled the handle of a locked one

## How far each door opens, in degrees, and how long it takes. All of them go into the room, away from the corridor.
const DOOR_OPEN: Dictionary[String, float] = {"lift_room": 96.0, "office": 92.0, "kitchen": 100.0, "medicine": 0.0, "entrance": 78.0, "day_left": 172.0, "day_right": 172.0, "E1": 104.0}
const DOOR_SECONDS: Dictionary[String, float] = {"lift_room": 0.9, "office": 0.8, "kitchen": 0.85, "entrance": 1.3}
const LOCKED: PackedStringArray = ["medicine"]
## These stand open from the start.
const STAND_OPEN: PackedStringArray = ["day_left", "day_right", "E1", "office"]
const WEEKDAYS: PackedStringArray = ["måndag", "tisdag", "onsdag", "torsdag", "fredag", "lördag", "söndag"]
const MONTHS: PackedStringArray = ["januari", "februari", "mars", "april", "maj", "juni", "juli", "augusti", "september", "oktober", "november", "december"]
## Whose name-day it is, by month and day. On other days that card is empty.
const NAMES: Dictionary[int, String] = {119: "Henrik har namnsdag", 128: "Karl och Karla har namnsdag"}
## The menu for weeks with an even number, and for the others. The spaces before a dish are such as a label does not take away.
const MENUS: PackedStringArray = [
	"Måndag\n   Köttbullar, potatis, lingon\nTisdag\n   Kalops, rödbetor\nOnsdag\n   Stekt strömming, mos\nTorsdag\n   Ärtsoppa, pannkaka\nFredag\n   Fisk i ugn, dillsås\nLördag\n   Gröt till den som vill,\n   annars pytt\nSöndag\n   Stekt kyckling, gelé",
	"Måndag\n   Korvgryta, ris\nTisdag\n   Kokt torsk, äggsås\nOnsdag\n   Pannbiff med lök\nTorsdag\n   Ärtsoppa, pannkaka\nFredag\n   Fiskgratäng\nLördag\n   Gröt till den som vill,\n   annars rester\nSöndag\n   Kalvstek, gräddsås",
]

## The sun, for a house at 60.6 north and 16.8 east. The corridor looks this many degrees from north, clockwise.
const NORTH := 60.6
const EAST := 16.8
const LOOKS := 147.0
const HIGH_SUN := Color("ffe0b0")
const LOW_SUN := Color("ff9a52")

## What each room gives back where bounced light is not worked out (Low).
const LOW_AMBIENT: Dictionary[String, Array] = {
	"CorridorReflections": [Color("e2cfa4"), 0.34], "HallReflections": [Color("dccda8"), 0.34], "OfficeReflections": [Color("dccaa2"), 0.32], "LiftRoomReflections": [Color("c9cfba"), 0.05],
	"StairReflections": [Color("d8cdb0"), 0.32], "KitchenReflections": [Color("e6cfa4"), 0.36], "DayReflections": [Color("c9cbc4"), 0.34], "RoomReflections": [Color("c6ccd0"), 0.40],
}
const SLIVER := 0.05          ## metres of a room that may be left out before anybody notices
const LOW_LIT := 0.26           ## the lift room with its lamp on
## Rooms that are not drawn while nobody can look in to them: what belongs to them.
const PARTS: Dictionary[String, Array] = {
	"kitchen": ["Kitchen", "Lights/KitchenLight", "Lights/HoodLight", "Lights/DayKitchen"],
	"office": ["Office", "Lights/OfficeLight", "Lights/DeskLight"],
	"lift_room": ["LiftRoom", "Lights/LiftRoomLight"],
	"day": ["DayRoom", "Medicine", "Lights/ReadingLight", "Lights/TvLight", "Lights/MedicineLight", "Lights/DayRoomA", "Lights/DayRoomC"],
	"stairs": ["StairHall", "Lights/StairLight", "Lights/DayStairs"],
	"room": ["RoomE1", "Lights/DayRoomE1"],
}

@export var environment: Environment

var day_of_year: int = 19
var hour: float = 9.8            ## what the clocks say

var _doors: Dictionary[String, Node3D] = {}
var _open: Dictionary[String, bool] = {}
var _angle: Dictionary[String, float] = {}
var _tweens: Dictionary[String, Tween] = {}
var _probes: Dictionary[String, ReflectionProbe] = {}
var _low: bool = false
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _floor: Array[ShaderMaterial] = []
var _outside: Array[ShaderMaterial] = []
var _shown: Dictionary[String, bool] = {}
var _daylight: Dictionary[Light3D, float] = {}
var _tv: ShaderMaterial
var _tv_light: OmniLight3D
var _tv_energy: float = 0.0
var _tv_at: float = 0.0
var _bird: Node3D
var _perches: Array[Transform3D] = []
var _bird_waits: float = 4.0
var _bird_move: Tween
var _on_perch: int = 0
var _keyboard_move: Tween


func _ready() -> void:
	for door: Node in get_node("Doors").get_children():
		var which: String = str(door.name)
		_doors[which] = door as Node3D
		door.set_meta("shut", (door as Node3D).transform)
		_open[which] = STAND_OPEN.has(which)
		_turn(DOOR_OPEN.get(which, 0.0) if _open[which] else 0.0, which)
	for probe_name: String in LOW_AMBIENT:
		_probes[probe_name] = get_node("Lights/" + probe_name) as ReflectionProbe
	for light: Node in get_node("Lights").get_children():
		if light is AreaLight3D:
			_daylight[light as Light3D] = (light as Light3D).light_energy
	_find_outside()
	_find_company()
	set_clock(9, 50)


# ---------------------------------------------------------------------------
# The doors

func has_door(which: String) -> bool:
	return DOOR_OPEN.has(which)


func is_door_open(which: String) -> bool:
	return _open.get(which, false)


## Open or shut one of DOOR_OPEN. A locked one only says that somebody has tried.
func set_door(which: String, open: bool, at_once: bool = false) -> void:
	if LOCKED.has(which):
		door_refused.emit(which)
		return
	if not _doors.has(which) or not DOOR_OPEN.has(which) or (_open[which] == open and not at_once):
		return
	_open[which] = open
	if _tweens.has(which):
		_tweens[which].kill()
	var wanted: float = DOOR_OPEN[which] if open else 0.0
	if at_once or not is_inside_tree():
		_turn(wanted, which)
		return
	door_moved.emit(which, open)
	var tween: Tween = create_tween()
	_tweens[which] = tween
	tween.tween_method(_turn.bind(which), float(_angle.get(which, 0.0)), wanted, DOOR_SECONDS.get(which, 0.9)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(look_again)


func _turn(angle: float, which: String) -> void:
	var door: Node3D = _doors[which]
	_angle[which] = angle
	var way: float = 1.0 if door.get_meta("hand") == "L" else -1.0
	door.transform = (door.get_meta("shut") as Transform3D) * Transform3D(Basis(Vector3.UP, deg_to_rad(angle * way)), Vector3.ZERO)
	var solid := get_node_or_null("Solid/Door_" + which) as CollisionShape3D
	if solid != null:
		solid.transform = door.transform * Transform3D(Basis.IDENTITY, Vector3(way * float(door.get_meta("wide")) * 0.5, 1.03, -0.02))


# ---------------------------------------------------------------------------
# The day

## `day` is counted as the game counts its days: see GameDate.
func set_day(day: int) -> void:
	var date: Dictionary = GameDate.of(day)
	day_of_year = day - GameDate.day_of(int(date["year"]), 1, 1) + 1
	_turn_cards(day, date)
	set_clock(int(hour), int(round(fmod(hour, 1.0) * 60.0)))


## What the clocks say, and with it where the sun stands.
func set_clock(at_hour: int, minute: int) -> void:
	hour = float(at_hour) + float(minute) / 60.0
	var turn: float = TAU * (float(day_of_year) - 81.0) / 365.0
	var late: float = (9.87 * sin(2.0 * turn) - 7.53 * cos(turn) - 1.5 * sin(turn)) / 60.0
	var from_noon: float = deg_to_rad((hour + (EAST - 15.0) / 15.0 + late - 12.0) * 15.0)
	var tilt: float = deg_to_rad(-23.44) * cos(TAU * (float(day_of_year) + 10.0) / 365.0)
	var north: float = deg_to_rad(NORTH)
	var up: float = asin(sin(north) * sin(tilt) + cos(north) * cos(tilt) * cos(from_noon))
	var round_it: float = acos(clampf((sin(tilt) - sin(up) * sin(north)) / (cos(up) * cos(north)), -1.0, 1.0))
	round_it = round_it if from_noon < 0.0 else TAU - round_it
	_show_sun(up, round_it - deg_to_rad(LOOKS))
	for path: String in ["Hall/Clock", "Kitchen/Clock"]:
		_turn_hands(get_node(path))
	_show_low()
	look_again()


## `aside` is how far to the right of the corridor's own line it stands, for whoever looks out of the window at its end.
func _show_sun(up: float, aside: float) -> void:
	var to_sun := Vector3(sin(aside) * cos(up), sin(up), -cos(aside) * cos(up))
	var high: float = clampf(rad_to_deg(up) / 8.0, 0.0, 1.0)
	_sun.look_at_from_position(to_sun * 30.0, Vector3.ZERO, Vector3.UP)
	_sun.light_color = LOW_SUN.lerp(HIGH_SUN, high)
	_sun.light_energy = 5.2 * smoothstep(0.0, 0.055, up)
	_sun.visible = up > 0.004
	var bright: float = smoothstep(-0.09, 0.07, up)
	_sky.sky_top_color = Color("1a2c49").lerp(Color("6f97c4"), bright)
	_sky.sky_horizon_color = Color("4d6284").lerp(Color("e9d9c0"), bright)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = Color("4a5a70").lerp(Color("aebccb"), bright)
	environment.background_energy_multiplier = lerpf(0.35, 1.5, bright)
	for light: Light3D in _daylight:
		light.light_energy = _daylight[light] * lerpf(0.05, 1.0, bright)
	# What the floor of the corridor shows of the window: the sky by the horizon, and the snow under it.
	var seen: Color = _sky.sky_horizon_color.srgb_to_linear()
	var glow: Vector3 = Vector3(seen.r, seen.g, seen.b) * lerpf(0.35, 2.1, bright)
	for material: ShaderMaterial in _floor:
		material.set_shader_parameter("window_light", glow)
	var edge: Vector3 = Vector3(seen.r, seen.g, seen.b) * environment.background_energy_multiplier
	var top: Color = _sky.sky_top_color.srgb_to_linear()
	var above: Vector3 = Vector3(top.r, top.g, top.b) * environment.background_energy_multiplier
	for material: ShaderMaterial in _outside:
		material.set_shader_parameter("sky_light", edge * 0.35 + above * 0.45)
		material.set_shader_parameter("haze", edge)


func _find_outside() -> void:
	environment = environment.duplicate(true) as Environment
	_sky = environment.sky.sky_material as ProceduralSkyMaterial
	_sun = get_node("Outside/Sun") as DirectionalLight3D
	var own: Dictionary[Material, ShaderMaterial] = {}
	for part: Node in get_node("House").get_children():
		var mesh := part as MeshInstance3D
		if mesh == null or not str(mesh.name).begins_with("Floor"):
			continue
		var from := mesh.material_override as ShaderMaterial
		if not own.has(from):
			own[from] = from.duplicate() as ShaderMaterial
			_floor.append(own[from])
		mesh.material_override = own[from]
	for part: Node in get_node("Outside").find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		var from := mesh.get_active_material(0) as ShaderMaterial
		if from == null:
			continue
		if not own.has(from):
			own[from] = from.duplicate() as ShaderMaterial
			_outside.append(own[from])
		mesh.material_override = own[from]


## Everything on the walls that has a date: the board in the day room, the menu in the hall, which is changed on Mondays, the music on the Thursday of the
## same week, and the list of who works when.
func _turn_cards(day: int, date: Dictionary) -> void:
	var month: int = int(date["month"])
	_say("DayRoom/Calendar/Day", WEEKDAYS[int(date["weekday"])].to_upper())
	_say("DayRoom/Calendar/Number", str(date["day"]))
	_say("DayRoom/Calendar/Month", MONTHS[month - 1].to_upper())
	_say("DayRoom/Calendar/Name", NAMES.get(month * 100 + int(date["day"]), ""))
	var week: int = SpringPrice.week_of(day)
	_say("Hall/Board/MenuHead", "MATSEDEL  V. %d" % week)
	_say("Hall/Board/Menu", MENUS[week % 2].replace("\n   ", "\n\u00a0\u00a0\u00a0"))
	var thursday: Dictionary = GameDate.of(day - int(date["weekday"]) + 3)
	var music := get_node("Hall/Board/Music") as Label3D
	var lines: PackedStringArray = music.text.split("\n")
	lines[1] = "torsdag %d %s" % [int(thursday["day"]), MONTHS[int(thursday["month"]) - 1]]
	music.text = "\n".join(lines)
	_say("Office/Schedule/Word", "BEMANNING  V. %d–%d" % [week, SpringPrice.week_of(day + 7)])


func _say(path: String, words: String) -> void:
	(get_node(path) as Label3D).text = words


func _turn_hands(clock: Node) -> void:
	for hand: Array in [["HourHand", hour / 12.0], ["MinuteHand", fmod(hour, 1.0)]]:
		var node := clock.find_child(hand[0] as String, true, false) as Node3D
		if node != null:
			node.rotation.z = -TAU * float(hand[1])


# ---------------------------------------------------------------------------
# What moves by itself, and what is lifted

func _find_company() -> void:
	_tv = (get_node("DayRoom/Tv").find_child("Screen", true, false) as MeshInstance3D).material_override as ShaderMaterial
	_tv_light = get_node("Lights/TvLight") as OmniLight3D
	_tv_energy = _tv_light.light_energy
	var cage := get_node("DayRoom/Cage") as Node3D
	_bird = cage.get_node("Bird") as Node3D
	for perch: String in ["Perch_A", "Perch_B"]:
		var at := cage.find_child(perch, true, false) as Node3D
		_perches.append(Transform3D(Basis(Vector3.UP, deg_to_rad(-30.0 if perch == "Perch_A" else 150.0)), at.position))


## The keyboard in the office turns up on its far edge. Under it is the note.
func lift_keyboard(up: bool, at_once: bool = false) -> void:
	var lid := get_node("Office/KeyboardLid") as Node3D
	var wanted: float = deg_to_rad(-62.0 if up else 0.0)
	if _keyboard_move != null:
		_keyboard_move.kill()
	if at_once:
		lid.rotation.x = wanted
		return
	_keyboard_move = create_tween()
	_keyboard_move.tween_property(lid, "rotation:x", wanted, 0.42 if up else 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if up else Tween.EASE_IN)


## The television: its picture, and what it throws on the armchair. The shot from above is bright, the one from behind is half dark.
func _show_tv(delta: float) -> void:
	_tv_at += delta
	_tv.set_shader_parameter("at", _tv_at)
	var above: bool = fmod(_tv_at, 12.0) < 7.0
	_tv_light.light_energy = _tv_energy * ((1.0 if above else 0.55) + 0.05 * sin(_tv_at * 2.3) + 0.03 * sin(_tv_at * 7.1))


## The budgerigar sits still, looks another way, and now and then changes perch.
func _keep_bird(delta: float) -> void:
	_bird_waits -= delta
	if _bird_waits > 0.0:
		return
	_bird_waits = randf_range(1.4, 6.5)
	if _bird_move != null:
		_bird_move.kill()
	_bird_move = create_tween()
	if randf() < 0.28:
		_on_perch = 1 - _on_perch
		var from: Vector3 = _bird.position
		var to: Vector3 = _perches[_on_perch].origin
		var hop := func(part: float) -> void:
			_bird.position = from.lerp(to, part) + Vector3(0, 0.045 * sin(PI * part), 0)
		_bird_move.tween_method(hop, 0.0, 1.0, 0.26)
		_bird_move.parallel().tween_property(_bird, "rotation:y", _perches[_on_perch].basis.get_euler().y, 0.26)
		return
	var turned: float = _perches[_on_perch].basis.get_euler().y + randf_range(-0.7, 0.7)
	_bird_move.tween_property(_bird, "rotation:y", turned, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_bird_move.parallel().tween_property(_bird, "rotation:x", randf_range(-0.10, 0.12), 0.14)


# ---------------------------------------------------------------------------
# What is drawn

## The picture in shiny things is taken once. It is taken again when the light has changed.
func look_again() -> void:
	for probe_name: String in _probes:
		var probe: ReflectionProbe = _probes[probe_name]
		probe.max_distance = 0.01 if probe.max_distance == 0.0 else 0.0


## Without bounced light each room gives its own flat light.
func _show_low() -> void:
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if _low else Environment.REFLECTION_SOURCE_SKY
	for probe_name: String in _probes:
		var probe: ReflectionProbe = _probes[probe_name]
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR if _low else ReflectionProbe.AMBIENT_DISABLED
		probe.ambient_color = LOW_AMBIENT[probe_name][0] as Color
		var energy: float = float(LOW_AMBIENT[probe_name][1])
		if probe_name == "LiftRoomReflections" and _shown.get("lift_room", false):
			energy = LOW_LIT
		probe.ambient_color_energy = energy


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var low: bool = environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR
	if low != _low:
		_low = low
		_show_low()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		_see(to_local(camera.global_position))
	if _shown.get("day", true):
		_show_tv(delta)
		_keep_bird(delta)


## A room behind a shut door is not drawn, nor is one that lies round a corner from here. The numbers are the openings in the walls, as
## build_sippbacken.gd makes them. tests/sippbacken_walk.gd looks from everywhere one can stand whether a room is missing.
func _see(eye: Vector3) -> void:
	var in_day: bool = eye.x < -1.15 and eye.z > 3.05
	var in_kitchen: bool = eye.x < -1.15 and eye.z <= 3.05
	var in_office: bool = eye.x > 1.25 and eye.x < 3.25 and eye.z > -0.1 and eye.z < 2.0
	var in_lift_room: bool = eye.x > 1.15 and eye.x < 3.25 and eye.z > -2.35 and eye.z <= -0.1
	var in_stairs: bool = eye.x >= 3.25 and eye.z > -0.1
	var in_room: bool = eye.x > 1.15 and eye.z <= -2.35
	var in_middle: bool = absf(eye.x) <= 1.25          # the corridor, and on through the hall to the front door
	var south: bool = eye.z > 0.0                      # of the old concrete
	_show("lift_room", in_lift_room or _is_ajar("lift_room"))
	# Through its door, or from the day room through the hatch.
	_show("kitchen", in_kitchen or in_day or eye.z > 3.0 or (_is_ajar("kitchen") and (south or (in_middle and _depth(eye.x + 1.15, eye.z, 0.97, 3.0) > SLIVER))))
	# Through the pane, or from the day room over the hall and in at its door.
	_show("office", in_office or (south and not in_day) or (in_middle and _depth(1.15 - eye.x, eye.z, 0.62, 2.05) > SLIVER)
			or (in_day and eye.z > 3.9 - (eye.x + 1.15) * (0.44 if _is_ajar("office") else 1.0)))
	_show("day", in_day or in_kitchen or (south and eye.x > -1.15) or (in_lift_room and _is_ajar("lift_room")) or (in_middle and _depth(eye.x + 1.15, eye.z, 3.95, 8.1) > SLIVER))
	# Past the corner of the office, or through its pane and out at its door.
	if in_office or (in_kitchen and eye.x < -1.25):
		_show("stairs", _is_ajar("office" if in_office else "kitchen"))
	else:
		_show("stairs", in_stairs or eye.z > 2.0 - maxf(1.2 - eye.x, 0.0) * 0.72 or (in_middle and eye.z > -2.4 and _is_ajar("office")))
	var past: bool = in_middle and _depth(1.15 - eye.x, eye.z, -4.02 if eye.z > -4.5 else -5.02, -5.26 if eye.z > -4.5 else -2.40) > SLIVER
	past = past or (in_day and eye.z > 3.9 - (eye.x + 1.15) * 3.4) or (in_kitchen and _is_ajar("kitchen") and eye.z > 0.9 - (eye.x + 1.15) * 2.1)
	_show("room", in_room or (_is_ajar("E1") and past))


func _is_ajar(which: String) -> bool:
	return float(_angle[which]) > 0.4


## How far in behind an opening one sees along a wall: `off` is how far out from that wall one stands, `near` the edge of the opening on
## one's own side, and `end` where the room behind it ends.
func _depth(off: float, along: float, near: float, end: float) -> float:
	var left: float = (near - along) * signf(end - near)
	return off * absf(end - near) / left if left > 0.01 else INF


func _show(which: String, on: bool) -> void:
	if _shown.get(which, null) == on:
		return
	_shown[which] = on
	for path: String in PARTS[which]:
		(get_node(path) as Node3D).visible = on
	if which == "lift_room":
		_show_low()       # its lamp goes with it
