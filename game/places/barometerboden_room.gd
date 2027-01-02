class_name BarometerbodenRoom
extends Node3D
## The packing room at Barometerboden as a place: thirty clocks that go, a door, a printer with a bell on its lid, a computer that is
## carried away and what stands there afterwards. It shows what it is told and decides nothing.
##
## Built by tools/godot/build_barometerboden.gd. Its light is `environment`: put that on the camera that looks at it.
##
##   room.set_clock(10, 12)            what time it is. The clocks go on from there by themselves, a second in a second
##   room.stops_at = 10 * 3600         they do not go past this. INF for never
##   room.struck.connect(...)          which clock has begun to strike, what kind it is and how many
##   room.is_striking()                nobody talks meanwhile

signal door_moved(which: String, open: bool)              ## when the door begins to move, for the sound
signal bell_rang(which: String, hard: float)              ## "yard" over the door, "printer" on the lid. `hard` is 0 to 1
signal struck(clock: String, kind: String, count: int)    ## a clock has come to a full hour, and is going to strike that many times
signal stroke_fell(clock: Dictionary)                     ## one stroke of it, now. For the sound: see clocks()
signal striking_changed(any: bool)                        ## the first of them has begun, or the last of them is done. Nobody can talk in between
signal sheet_begins(number: int)                          ## the printer pulls in a sheet
signal sheet_came(number: int)                            ## it has let go of it, and the lid falls
signal leaf_moved(up: bool)
signal computer_changed                                   ## it is there or not, on or off

const DOOR_OPEN := 84.0
const DOOR_SECONDS := 1.0
const CLOCKS := "res://data/shop_clocks.json"
## How many degrees the pendulum of a kind goes to each side. One way takes one beat.
const SWING: Dictionary[String, float] = {"regulator": 1.9, "cuckoo": 9.0, "weights": 5.0, "drop": 6.5, "tall": 2.2}

## Seconds from one stroke to the next. Each kind has its own temper.
const STROKES: Dictionary[String, float] = {"regulator": 1.95, "cuckoo": 1.32, "weights": 1.05, "drop": 1.45, "mantel": 1.70, "tall": 2.55}
## What a kind was made in: kitchens had all sorts, and walnut is not one colour.
const TONES: Dictionary[String, Array] = {
	"enamel": [Color("e6dcc0"), Color("8fb3a0"), Color("d2a24a"), Color("a8483a"), Color("6f93ad")], "electric": [Color("d9d3c4"), Color("b5553c"), Color("8c9a4e"), Color("5c7c96")],
	"drop": [Color.WHITE, Color("c49a80"), Color("8a7266"), Color("e6c79c"), Color("a08a70")], "mantel": [Color.WHITE, Color("a98d78"), Color("e0bb92")],
	"regulator": [Color.WHITE, Color("b79a86")], "cuckoo": [Color.WHITE, Color("a4886c")], "weights": [Color.WHITE, Color("cbb08c")],
}
## What the barometers say in the morning and in the evening of the twenty-eighth: it is on its way down, and they all know it.
const GLASS_FROM := 752.5
const GLASS_TO := 746.0
const DAMP := 0.93                 ## and what the hygrometer has said since it was hung there, winter and summer
const LOPERS_IN := 0.50            ## how far the bars under the leaf go in
const SHEET_WAY := Vector3(0, 0.034, 0.217)

## The sun, for a house at 60.7 north and 17.1 east. It never comes over the roofs round the yard in January: only the light of the sky does.
const NORTH := 60.7
const EAST := 17.1
## What the room gives back where bounced light is not worked out (Low).
const LOW_DAY := Color("cdbf9f")
const LOW_LAMP := Color("d8a868")

@export var environment: Environment

var day_of_year: int = 28          ## of 2009
var seconds: float = 36000.0       ## of the day, by the wall clock of the telephone company
var stops_at: float = INF
var rate: float = 1.0              ## how fast the time goes for the clocks

var _clocks: Array[Dictionary] = []
var _door: Node3D
var _shut: Transform3D
var _open: bool = false
var _angle: float = 0.0
var _door_move: Tween
var _low: bool = false
var _bright: float = 1.0
var _sky: ProceduralSkyMaterial
var _outside: Array[ShaderMaterial] = []
var _probe: ReflectionProbe
var _window: Light3D
var _doorway: Light3D
var _shop: StandardMaterial3D
var _window_energy: float = 0.0
var _doorway_energy: float = 0.0
var _bells: Dictionary[String, Dictionary] = {}
var _sheet_move: Tween
var _sheets: int = 0
var _paper_lies: Vector3
var _lid: Node3D
var _fan: Node3D
var _lopers: Node3D
var _computer_on: bool = true
var _strikes_left: int = 0
var _tall: String = "behind"
var _shown: float = -1.0           # when the slow hands were last put right
var _birds: Dictionary[String, Dictionary] = {}
var _leaf_move: Tween


func _ready() -> void:
	_door = get_node("Doors/yard") as Node3D
	_shut = _door.transform
	_probe = get_node("Lights/Reflections") as ReflectionProbe
	_window = get_node("Lights/DayWindow") as Light3D
	_doorway = get_node("Lights/DayDoor") as Light3D
	_window_energy = _window.light_energy
	_doorway_energy = _doorway.light_energy
	_find_outside()
	_find_clocks()
	_find_bells()
	_find_moving()
	_turn(0.0)
	set_clock(10, 0)
	set_tall_clock("behind")
	take_sheet()


# ---------------------------------------------------------------------------
# The time, and the light that goes with it

func set_day(day: int) -> void:
	day_of_year = day
	_show_light()


## What time it is. No clock strikes because of it.
func set_clock(at_hour: int, minute: int, second: float = 0.0) -> void:
	seconds = float(at_hour) * 3600.0 + float(minute) * 60.0 + second
	for clock: Dictionary in _clocks:
		clock["hours"] = floorf(_own_time(clock) / 3600.0)
		clock["left"] = 0
	if _strikes_left > 0:
		_strikes_left = 0
		striking_changed.emit(false)
	_show_light()
	_show_hands(true)
	_show_glasses()


func _show_light() -> void:
	var hour: float = seconds / 3600.0
	var turn: float = TAU * (float(day_of_year) - 81.0) / 365.0
	var late: float = (9.87 * sin(2.0 * turn) - 7.53 * cos(turn) - 1.5 * sin(turn)) / 60.0
	var from_noon: float = deg_to_rad((hour + (EAST - 15.0) / 15.0 + late - 12.0) * 15.0)
	var tilt: float = deg_to_rad(-23.44) * cos(TAU * (float(day_of_year) + 10.0) / 365.0)
	var north: float = deg_to_rad(NORTH)
	var up: float = asin(sin(north) * sin(tilt) + cos(north) * cos(tilt) * cos(from_noon))
	_bright = smoothstep(-0.16, 0.10, up)
	var blue: float = 1.0 - smoothstep(-0.02, 0.13, up)
	_sky.sky_top_color = Color("16253f").lerp(Color("8fa6bd"), _bright)
	_sky.sky_horizon_color = Color("3d5478").lerp(Color("d9dcda"), _bright)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = Color("3b4c66").lerp(Color("b4c0ca"), _bright)
	environment.background_energy_multiplier = lerpf(0.30, 1.35, _bright)
	var colour: Color = Color("d3deea").lerp(Color("7fa3dc"), blue)
	_window.light_color = colour
	_doorway.light_color = colour
	_window.light_energy = _window_energy * lerpf(0.035, 1.0, _bright)
	_doorway.light_energy = _doorway_energy * lerpf(0.035, 1.0, _bright) * smoothstep(0.0, 60.0, _angle)
	_doorway.visible = _angle > 1.0
	var energy: float = environment.background_energy_multiplier
	var edge: Color = _sky.sky_horizon_color.srgb_to_linear()
	var top: Color = _sky.sky_top_color.srgb_to_linear()
	var low := Vector3(edge.r, edge.g, edge.b) * energy
	for material: ShaderMaterial in _outside:
		material.set_shader_parameter("sky_light", low * 0.40 + Vector3(top.r, top.g, top.b) * energy * 0.45)
		material.set_shader_parameter("haze", low)
	if _shop != null:
		_shop.emission_energy_multiplier = lerpf(0.03, 0.55, _bright)
	_show_low()
	look_again()


func _find_outside() -> void:
	environment = environment.duplicate(true) as Environment
	_sky = environment.sky.sky_material as ProceduralSkyMaterial
	var far := get_node("House/ShopWindow") as MeshInstance3D
	_shop = far.material_override.duplicate() as StandardMaterial3D
	far.material_override = _shop
	var own: Dictionary[Material, ShaderMaterial] = {}
	for part: Node in get_node("Outside").find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		var from := mesh.get_active_material(0) as ShaderMaterial
		if from == null:
			continue
		if not own.has(from):
			own[from] = from.duplicate() as ShaderMaterial
			_outside.append(own[from])
		mesh.material_override = own[from]


## The picture in shiny things is taken once. It is taken again when the light has changed.
func look_again() -> void:
	if _probe != null:
		_probe.max_distance = 0.01 if _probe.max_distance == 0.0 else 0.0


func _show_low() -> void:
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if _low else Environment.REFLECTION_SOURCE_SKY
	_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR if _low else ReflectionProbe.AMBIENT_DISABLED
	_probe.ambient_color = LOW_LAMP.lerp(LOW_DAY, _bright)
	_probe.ambient_color_energy = lerpf(0.13, 0.27, _bright)


# ---------------------------------------------------------------------------
# The clocks

func _find_clocks() -> void:
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLOCKS))
	var beats: Dictionary = told["beat"]
	for entry: Dictionary in told["clocks"]:
		var id: String = entry["id"]
		var node := get_node_or_null(("TallClock/" if id == "Clock_31" else "Clocks/") + id) as Node3D
		if node == null:
			continue
		node.set_meta("wrong", float(entry["wrong"]))
		var kind: String = entry["kind"]
		var n: int = _clocks.size()
		_clocks.append({
			"id": id, "kind": kind, "node": node, "wrong": float(entry["wrong"]) * 60.0, "strikes": entry.has("strike"), "pitch": float(entry.get("strike", 1.0)),
			"beat": float(beats[kind]), "phase": fmod(float(n) * 0.618034, 1.0), "hours": 0.0, "left": 0, "next": 0.0,
			"hour": node.find_child("HourHand", true, false), "minute": node.find_child("MinuteHand", true, false),
			"second": node.find_child("SecondHand", true, false), "pendulum": node.find_child("Pendulum", true, false),
		})


		_dress(node, kind, n)


## No two of a kind have had the same life.
func _dress(node: Node3D, kind: String, n: int) -> void:
	var tones: Array = TONES.get(kind, [])
	var tone: Color = tones[int(node.get_meta("tone", 0)) % tones.size()] if not tones.is_empty() else Color.WHITE
	var plain := Vector3(tone.r, tone.g, tone.b)
	for part: Node in node.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).set_instance_shader_parameter("tint", plain)
		(part as MeshInstance3D).set_instance_shader_parameter("age", 0.15 + 0.60 * fmod(float(n) * 0.754878, 1.0))


## All that is known of a clock: id, kind, node, wrong (seconds), strikes, pitch, beat (seconds), phase (of its beat, 0 to 1),
## left (how many strokes are to come).
func clocks() -> Array[Dictionary]:
	return _clocks


func _own_time(clock: Dictionary) -> float:
	return seconds + float(clock["wrong"])


func _show_hands(all: bool = false) -> void:
	# A minute hand goes a tenth of a degree in a second. Four times a second is enough for it.
	var slow: bool = all or absf(seconds - _shown) > 0.25
	if slow:
		_shown = seconds
	for clock: Dictionary in _clocks:
		var time: float = _own_time(clock)
		if not slow and clock["second"] == null:
			continue
		if slow and clock["hour"] != null:
			(clock["hour"] as Node3D).rotation.z = -TAU * fmod(time / 43200.0, 1.0)
		if slow and clock["minute"] != null:
			(clock["minute"] as Node3D).rotation.z = -TAU * fmod(time / 3600.0, 1.0)
		if clock["second"] != null:
			# The electric one sweeps. The others go a step at each beat.
			var beat: float = clock["beat"]
			var at: float = fmod(time, 60.0) if beat <= 0.0 else floorf(fmod(time, 60.0) / beat) * beat
			(clock["second"] as Node3D).rotation.z = -TAU * at / 60.0


## A pendulum is slowest at its ends. The tick falls as it passes the middle: `phase` is the same as that of the sound.
func _swing(now: float) -> void:
	for clock: Dictionary in _clocks:
		if clock["pendulum"] != null and (clock["node"] as Node3D).visible:
			var beat: float = clock["beat"]
			(clock["pendulum"] as Node3D).rotation.z = deg_to_rad(SWING[clock["kind"]]) * sin(PI * (now / beat + float(clock["phase"])))


## Is any clock striking? Then nobody talks.
func is_striking() -> bool:
	return _strikes_left > 0


## The strokes that are due, each clock at its own pace.
func _strike(delta: float) -> void:
	var before: bool = _strikes_left > 0
	for clock: Dictionary in _clocks:
		if int(clock["left"]) <= 0:
			continue
		clock["next"] = float(clock["next"]) - delta
		if float(clock["next"]) > 0.0:
			continue
		clock["left"] = int(clock["left"]) - 1
		_strikes_left -= 1
		clock["next"] = float(STROKES[clock["kind"]]) / clampf(float(clock["pitch"]), 0.92, 1.08)
		if _birds.has(clock["id"]):
			_birds[clock["id"]]["bows"] = 0.55
			_birds[clock["id"]]["stays"] = 1.6
		stroke_fell.emit(clock)
	if before and _strikes_left <= 0:
		_strikes_left = 0
		striking_changed.emit(false)


func _begin_to_strike(clock: Dictionary, count: int) -> void:
	if _strikes_left <= 0:
		striking_changed.emit(true)
	_strikes_left += count - int(clock["left"])
	clock["left"] = count
	clock["next"] = 0.45
	if _birds.has(clock["id"]):
		_birds[clock["id"]]["stays"] = 2.0
	struck.emit(clock["id"], clock["kind"], count)


## The shutter flies open and the bird comes out. It bows at each call, and the shutter slaps shut behind it.
func _move_birds(delta: float) -> void:
	for id: String in _birds:
		var bird: Dictionary = _birds[id]
		bird["stays"] = maxf(float(bird["stays"]) - delta, 0.0)
		bird["bows"] = maxf(float(bird["bows"]) - delta, 0.0)
		var out: float = move_toward(float(bird["out"]), 1.0 if float(bird["stays"]) > 0.0 else 0.0, delta * (5.5 if float(bird["stays"]) > 0.0 else 8.0))
		if out == 0.0 and float(bird["out"]) == 0.0:
			continue
		bird["out"] = out
		(bird["door"] as Node3D).rotation.y = -deg_to_rad(112.0) * smoothstep(0.0, 0.7, out)
		var body := bird["body"] as Node3D
		body.position = (bird["home"] as Vector3) + Vector3(0, 0, 0.034 * smoothstep(0.3, 1.0, out))
		body.rotation.x = deg_to_rad(24.0) * sin(PI * float(bird["bows"]) / 0.55)


# ---------------------------------------------------------------------------
# The barometers

func _show_glasses() -> void:
	var part: float = clampf((seconds / 3600.0 - 8.0) / 10.0, 0.0, 1.0)
	var says: float = lerpf(GLASS_FROM, GLASS_TO, part)
	for glass: Node in get_node("Barometers").get_children():
		var needle := glass.find_child("Needle", true, false) as Node3D
		if needle == null:
			continue
		if glass.name.begins_with("Hygro"):
			needle.rotation.z = -TAU * (DAMP * 0.75 + 0.125 - 0.5)
			continue
		# They agree within the breadth of a line. He put the brass hands where it stood last night.
		var own: float = says + 0.35 * sin(float(glass.get_index()) * 2.4)
		needle.rotation.z = -TAU * ((own - 720.0) / 70.0 * 0.875 + 0.0625 - 0.5)
		var was := glass.find_child("SetHand", true, false) as Node3D
		if was != null:
			was.rotation.z = -TAU * ((757.0 + 0.3 * cos(float(glass.get_index()) * 1.7) - 720.0) / 70.0 * 0.875 + 0.0625 - 0.5)


# ---------------------------------------------------------------------------
# The door

func is_door_open(_which: String = "yard") -> bool:
	return _open


func set_door(which: String, open: bool, at_once: bool = false) -> void:
	if which != "yard" or (_open == open and not at_once):
		return
	_open = open
	if _door_move != null:
		_door_move.kill()
	var wanted: float = DOOR_OPEN if open else 0.0
	if at_once or not is_inside_tree():
		_turn(wanted)
		_show_light()
		return
	door_moved.emit(which, open)
	_door_move = create_tween()
	_door_move.tween_method(_turn, _angle, wanted, DOOR_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_door_move.tween_callback(_show_light)


func _turn(angle: float) -> void:
	# The edge of the door takes the spring of the bell with it, the first bit of the way.
	if _bells.has("yard") and (_angle < 11.0) != (angle < 11.0):
		ring("yard", 1.0)
	_angle = angle
	_door.transform = _shut * Transform3D(Basis(Vector3.UP, deg_to_rad(-angle)), Vector3.ZERO)
	_doorway.light_energy = _doorway_energy * lerpf(0.035, 1.0, _bright) * smoothstep(0.0, 60.0, angle)
	_doorway.visible = angle > 1.0
	var solid := get_node_or_null("Solid/Door_yard") as CollisionShape3D
	if solid != null:
		solid.transform = _door.transform * Transform3D(Basis.IDENTITY, Vector3(-0.45, 1.02, 0))


# ---------------------------------------------------------------------------
# Bells that hang in something: they swing out, and come to rest

func _find_bells() -> void:
	for entry: Array in [["yard", "Doors/DoorBell", "Spring", 34.0, 3.1, 0.9], ["printer", "Table/Printer", "Bell", 40.0, 2.7, 1.5]]:
		var part := get_node(entry[1] as String).find_child(entry[2] as String, true, false) as Node3D
		if part != null:
			_bells[entry[0]] = {"part": part, "wide": deg_to_rad(entry[3] as float), "often": entry[4] as float, "dies": entry[5] as float, "hard": 0.0, "since": INF, "rest": part.rotation}


func _find_moving() -> void:
	var printer: Node = get_node("Table/Printer")
	_lid = printer.find_child("Lid", true, false) as Node3D
	var paper := printer.find_child("Paper", true, false) as Node3D
	if paper != null:
		_paper_lies = paper.position
	_fan = get_node("Computer/Tower").find_child("Fan", true, false) as Node3D
	_lopers = get_node("Table/Table").find_child("Lopers", true, false) as Node3D
	for clock: Dictionary in _clocks:
		var door := (clock["node"] as Node).find_child("CuckooDoor", true, false) as Node3D
		var body := (clock["node"] as Node).find_child("Cuckoo", true, false) as Node3D
		if door != null and body != null:
			_birds[clock["id"]] = {"door": door, "body": body, "home": body.position, "out": 0.0, "stays": 0.0, "bows": 0.0}


func ring(which: String, hard: float = 1.0) -> void:
	if not _bells.has(which):
		return
	_bells[which]["hard"] = clampf(hard, 0.0, 1.0)
	_bells[which]["since"] = 0.0
	bell_rang.emit(which, hard)


func _swing_bells(delta: float) -> void:
	for which: String in _bells:
		var bell: Dictionary = _bells[which]
		# The one on the lid hangs straight down, however the lid is held.
		var against: float = -_lid.rotation.x if which == "printer" and _lid != null else 0.0
		if float(bell["since"]) > 6.0:
			if against != 0.0:
				(bell["part"] as Node3D).rotation = (bell["rest"] as Vector3) + Vector3(against, 0, 0)
			continue
		bell["since"] = float(bell["since"]) + delta
		var since: float = bell["since"]
		var away: float = float(bell["wide"]) * float(bell["hard"]) * exp(-since * float(bell["dies"])) * sin(TAU * float(bell["often"]) * since)
		(bell["part"] as Node3D).rotation = (bell["rest"] as Vector3) + Vector3(away + against, 0, away * 0.35)


# ---------------------------------------------------------------------------
# The printer

## A sheet comes: it lifts the lid from under, the bell on the lid rings, and the sheet lies on the others. About three seconds.
func print_sheet() -> void:
	var paper := get_node("Table/Printer").find_child("Paper", true, false) as Node3D
	if _lid == null or paper == null:
		return
	if _sheet_move != null:
		_sheet_move.kill()
	_sheets += 1
	var number: int = _sheets
	paper.visible = true
	var come := func(part: float) -> void:
		paper.position = _paper_lies + SHEET_WAY * (part - 1.0)
		_lid.rotation.x = -deg_to_rad(23.0) * smoothstep(0.02, 0.30, part) * (1.0 - smoothstep(0.93, 1.0, part))
	come.call(0.0)
	sheet_begins.emit(number)
	_sheet_move = create_tween()
	_sheet_move.tween_method(come, 0.0, 0.14, 0.45).set_trans(Tween.TRANS_SINE)
	_sheet_move.tween_callback(ring.bind("printer", 1.0))
	_sheet_move.tween_method(come, 0.14, 0.92, 1.9)
	_sheet_move.tween_method(come, 0.92, 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sheet_move.tween_callback(func() -> void:
		ring("printer", 0.45)
		_show_finds()
		sheet_came.emit(number))


func take_sheet() -> void:
	var paper := get_node("Table/Printer").find_child("Paper", true, false) as Node3D
	if paper != null:
		paper.visible = false
	_show_finds()


# ---------------------------------------------------------------------------
# When the computer goes

## The computer, its screen, its keyboard and its leads. What it leaves is a clean square on the floor.
func set_computer(here: bool) -> void:
	(get_node("Computer") as Node3D).visible = here
	(get_node("Table/CleanSquare") as Node3D).visible = not here
	computer_changed.emit()
	_show_finds()
	look_again()


## Does it run? Then its fan is seen and heard. The picture on the screen is the play's.
func set_computer_on(on: bool) -> void:
	_computer_on = on
	computer_changed.emit()


func is_computer_heard() -> bool:
	return _computer_on and (get_node("Computer") as Node3D).visible


## The last half metre of the table hangs on hinges. It goes down when nothing stands under it.
func set_leaf(up: bool, at_once: bool = false) -> void:
	var leaf := get_node("Table/Leaf") as Node3D
	var wanted: float = 0.0 if up else -PI * 0.5
	if _leaf_move != null:
		_leaf_move.kill()
	var solid := get_node_or_null("Solid/TableEnd") as CollisionShape3D
	if solid != null:
		solid.disabled = not up
	var bars: float = 0.0 if up else LOPERS_IN
	if at_once or not is_inside_tree():
		leaf.rotation.x = wanted
		if _lopers != null:
			_lopers.position.z = bars
		return
	leaf_moved.emit(up)
	_leaf_move = create_tween()
	if up:
		_leaf_move.tween_property(leaf, "rotation:x", wanted, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	# The two bars it lies on go in under the table first.
	if _lopers != null:
		_leaf_move.tween_property(_lopers, "position:z", bars, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not up:
		_leaf_move.tween_property(leaf, "rotation:x", wanted, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Where the tall clock is: "behind" the door under its cloth, "carried" (then the play shows it), or "in_place" on the clean square, going.
func set_tall_clock(where: String) -> void:
	(get_node("TallClock/Behind") as Node3D).visible = where == "behind"
	(get_node("TallClock/Clock_31") as Node3D).visible = where == "in_place"
	for entry: Array in [["TallClockBehind", "behind"]]:
		var solid := get_node_or_null("Solid/" + (entry[0] as String)) as CollisionShape3D
		if solid != null:
			solid.disabled = where != entry[1]
	_tall = where
	_show_finds()


## What is not there cannot be pointed at.
func _show_finds() -> void:
	var here: bool = (get_node("Computer") as Node3D).visible
	var paper := get_node("Table/Printer").find_child("Paper", true, false) as Node3D
	var there: Dictionary[String, bool] = {
		"LookGap": _tall != "in_place", "LookCleanSquare": not here and _tall != "in_place", "LookTallCloth": _tall == "behind", "LookTallClock": _tall == "in_place",
		"TowerButton": here, "UnderTable": here, "ReadPrinterSheet": paper != null and paper.visible,
	}
	for which: String in there:
		var spot := get_node_or_null("Places/Finds/" + which) as Node3D
		if spot != null:
			spot.visible = there[which]


# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var low: bool = environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR
	if low != _low:
		_low = low
		_show_low()
	var before: float = seconds
	seconds = maxf(seconds, minf(seconds + delta * rate, stops_at))
	for clock: Dictionary in _clocks:
		var hours: float = floorf(_own_time(clock) / 3600.0)
		if hours != float(clock["hours"]):
			clock["hours"] = hours
			if bool(clock["strikes"]) and (clock["node"] as Node3D).visible:
				_begin_to_strike(clock, (int(hours) + 11) % 12 + 1)
	if floorf(before / 60.0) != floorf(seconds / 60.0):
		_show_glasses()
	_strike(delta)
	_move_birds(delta)
	if _fan != null and is_computer_heard():
		_fan.rotation.z = wrapf(_fan.rotation.z - delta * 41.0, -PI, PI)
	_show_hands()
	_swing(Time.get_ticks_msec() / 1000.0)
	_swing_bells(delta)
