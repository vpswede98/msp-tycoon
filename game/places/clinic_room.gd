class_name ClinicRoom
extends Node3D
## Kvarnbackens Tandvård as a place: its doors, its lamps, the light outside by the calendar,
## and what moves by itself. It shows what it is told and decides nothing.
##
## The room is built by tools/godot/build_clinic.gd. Its light is `environment`: put that on the
## camera that looks at it.

signal door_moved(which: String, open: bool)  ## when a door begins to move, for the sound
signal cupboard_lamp_changed(on: bool)  ## when the tube in the cupboard is really lit or out

## How far each door opens, in degrees, and how long it takes. The cupboard's sticks at first.
const DOOR_OPEN: Dictionary[String, float] = {"cupboard": 97.0, "treatment": 94.0}
const DOOR_SECONDS: Dictionary[String, float] = {"cupboard": 0.75, "treatment": 0.95}

## The tube in the cupboard is switched by its door, and starts the way old tubes do:
## [seconds after the door began to move, how bright].
const LAMP_START: Array[Array] = [[0.30, 0.0], [0.34, 0.55], [0.40, 0.0], [0.78, 0.7], [0.84, 0.1], [1.05, 0.8], [1.12, 0.45], [1.30, 1.0]]
const LAMP_SECONDS := 1.30
## The shadows of the fish are drawn for whoever stands this close to the glass, in metres. With every
## stroke of a fin each lamp in the house draws all its shadows again.
const FISH_SHADOWS := 1.8

## What each room gives back where bounced light is not worked out (Low). High and Ultra do not
## use these: there the lamps and the walls do it.
const LOW_AMBIENT: Dictionary[String, Array] = {
	"WaitingReflections": [Color("e4dccb"), 0.40], "PassageReflections": [Color("d8cfbd"), 0.27],
	"TreatmentReflections": [Color("dcdcd2"), 0.40], "CupboardReflections": [Color("c9cfba"), 0.24],
}
const HEDGE_BY_DAY := 2.4        ## what the hedge outside gets from sunlit ground and walls in high summer
const LOW_CUPBOARD_DARK := 0.035

@export var environment: Environment

## The night in November, when somebody has it on: see clinic_night.gd.
var night: ClinicNight
var lamps_out: bool = false     ## the ceiling lamps are out, and the cupboard's tube does not follow its door
var held_day: bool = false      ## the night has the light outside: the calendar waits
var low_level: float = 1.0      ## share of each room's own flat light on Low

var _doors: Dictionary[String, Node3D] = {}
var _open: Dictionary[String, bool] = {"cupboard": false, "treatment": false}
var _door_tweens: Dictionary[String, Tween] = {}
var _lamp: float = 0.0            # how bright the cupboard's tube is
var _lamp_time: float = INF       # seconds since it was switched on, while it starts
var _lamp_light: OmniLight3D
var _lamp_energy: float = 0.0
var _lamp_glow: StandardMaterial3D
var _lamp_glow_energy: float = 0.0
var _probes: Dictionary[String, ReflectionProbe] = {}
var _low: bool = false
var _amount: float = -1.0         # of the summer light, 0 to 1
var _lies: Vector3 = Vector3.ZERO  # what is on the ground: see SeasonLight.ground_for()
var _day: int = 95                # the last one that was asked for, also while the night has the light
var _day_tween: Tween
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _hedge: ShaderMaterial
var _lawn: StandardMaterial3D
var _fish: Array[Node3D] = []
var _speed: PackedVector3Array = PackedVector3Array()
var _beat: PackedFloat32Array = PackedFloat32Array()
var _fish_shadows: Array[JoinedShadow] = []
var _bubbles: Array[Node3D] = []
var _water := AABB()
var _time: float = 40.0


func _ready() -> void:
	night = get_node_or_null("Night") as ClinicNight
	set_handset(false)
	_doors = {"cupboard": get_node("Room/CupboardDoor") as Node3D, "treatment": get_node("Room/TreatmentDoor") as Node3D}
	for which: String in _doors:
		_turn_door(0.0, which)
	for probe_name: String in LOW_AMBIENT:
		_probes[probe_name] = get_node("Lights/" + probe_name) as ReflectionProbe
	_lamp_light = get_node("Lights/CupboardLight") as OmniLight3D
	_lamp_energy = _lamp_light.light_energy
	var tube: MeshInstance3D = find_child("CupboardTube", true, false) as MeshInstance3D
	_lamp_glow = (tube.get_active_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	_lamp_glow_energy = _lamp_glow.emission_energy_multiplier
	tube.material_override = _lamp_glow
	_show_lamp(0.0)
	_find_outside()
	_find_fish()
	set_clock(17, 20)
	if _amount < 0.0:
		set_day(95)


## Open or shut "cupboard" or "treatment".
func set_door(which: String, open: bool, at_once: bool = false) -> void:
	if not _doors.has(which) or (_open[which] == open and not at_once):
		return
	_open[which] = open
	if _door_tweens.has(which):
		_door_tweens[which].kill()
	var wanted: float = DOOR_OPEN[which] if open else 0.0
	if which == "cupboard":
		_switch_lamp(open, not at_once and is_inside_tree())
	if at_once or not is_inside_tree():
		_turn_door(wanted, which)
		return
	door_moved.emit(which, open)
	var tween: Tween = create_tween()
	_door_tweens[which] = tween
	tween.tween_method(_turn_door.bind(which), _doors[which].rotation_degrees.y, wanted, DOOR_SECONDS[which]).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_look_again)


## Leave a door standing this far open, without what else opening it does. `is_door_open` stays as it was, so a click on
## it afterwards opens it the whole way. 0 shuts it.
func ajar(which: String, degrees: float, seconds: float = 0.9) -> void:
	if not _doors.has(which):
		return
	if _door_tweens.has(which):
		_door_tweens[which].kill()
	if seconds <= 0.0 or not is_inside_tree():
		_turn_door(degrees, which)
		return
	var tween: Tween = create_tween()
	_door_tweens[which] = tween
	tween.tween_method(_turn_door.bind(which), _doors[which].rotation_degrees.y, degrees, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func is_door_open(which: String) -> bool:
	return _open.get(which, false)


func _turn_door(angle: float, which: String) -> void:
	var door: Node3D = _doors[which]
	door.rotation_degrees.y = angle
	var solid: CollisionShape3D = get_node("Solid/TreatmentDoor" if which == "treatment" else "Solid/CupboardDoor") as CollisionShape3D
	var middle := Vector3(0, 1.0, -0.42) if which == "treatment" else Vector3(-0.335, 1.0, 0)
	solid.transform = door.transform * Transform3D(Basis.IDENTITY, middle)


# ---------------------------------------------------------------------------
# The card machine

## What stands on its display. Four short lines at most.
func set_card_display(text: String) -> void:
	(get_node("Reception/CardMachine/DisplayText") as Label3D).text = text


## The strip of paper that comes out when it has worked.
func show_receipt(on: bool) -> void:
	(get_node("Reception/CardMachine/Receipt") as Node3D).visible = on


## The clock on the wall. It is right, give or take: Birgitta winds it by the radio.
func set_clock(hour: int, minute: int) -> void:
	if not held_day:
		show_clock(hour, minute)


## The same, also in the night, when the clock is clinic_night.gd's.
func show_clock(hour: int, minute: int) -> void:
	var clock: Node = get_node("Reception/Clock")
	(clock.find_child("HourHand", true, false) as Node3D).rotation.z = -TAU * (float(hour % 12) + float(minute) / 60.0) / 12.0
	(clock.find_child("MinuteHand", true, false) as Node3D).rotation.z = -TAU * float(minute) / 60.0
	(clock.find_child("SecondHand", true, false) as Node3D).rotation.z = -TAU * 0.62


# ---------------------------------------------------------------------------
# The lamp in the cupboard

func _switch_lamp(on: bool, starting: bool) -> void:
	on = on and not lamps_out
	_lamp_time = 0.0 if on and starting else INF
	if _lamp_time == INF:
		var changed: bool = on != (_lamp > 0.001)
		_show_lamp(1.0 if on else 0.0)
		_look_again()
		if changed:
			cupboard_lamp_changed.emit(on)


func _show_lamp(bright: float) -> void:
	_lamp = bright
	_lamp_light.visible = bright > 0.001
	_lamp_light.light_energy = _lamp_energy * bright
	_lamp_glow.emission_energy_multiplier = _lamp_glow_energy * bright
	_show_low()


func _start_lamp(delta: float) -> void:
	_lamp_time += delta
	var bright: float = 0.0
	for step: Array in LAMP_START:
		if _lamp_time >= float(step[0]):
			bright = float(step[1])
	if not is_equal_approx(bright, _lamp):
		_show_lamp(bright)
	if _lamp_time >= LAMP_SECONDS:
		_lamp_time = INF
		cupboard_lamp_changed.emit(true)
		_look_again()


## After lamps_out has changed: the tube is as its door and the switch want it.
func follow_lamp(starting: bool = false) -> void:
	_switch_lamp(_open["cupboard"], starting and is_inside_tree())
	_show_low()


## Whether the tube in the cupboard gives any light.
func is_cupboard_lit() -> bool:
	return _lamp > 0.001


## The light has changed much: shiny things look at once, and again when the bounced light has settled.
func look_again() -> void:
	_look_again()
	if is_inside_tree():
		get_tree().create_timer(0.7).timeout.connect(_look_again)


## The picture in shiny things is taken once. It is taken again when the light has changed.
func _look_again() -> void:
	for probe_name: String in _probes:
		var probe: ReflectionProbe = _probes[probe_name]
		# Only a change makes the renderer look again.
		probe.max_distance = 0.01 if probe.max_distance == 0.0 else 0.0


# ---------------------------------------------------------------------------
# Without bounced light

## The presets set the environment and know nothing of the rooms. Each room gives its own flat
## light here, so that the cupboard stays dark while the waiting room is not.
func _show_low() -> void:
	for probe_name: String in _probes:
		var probe: ReflectionProbe = _probes[probe_name]
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR if _low else ReflectionProbe.AMBIENT_DISABLED
		probe.ambient_color = LOW_AMBIENT[probe_name][0] as Color
		var energy: float = float(LOW_AMBIENT[probe_name][1])
		probe.ambient_color_energy = (lerpf(LOW_CUPBOARD_DARK, energy, _lamp) if probe_name == "CupboardReflections" else energy) * low_level


# ---------------------------------------------------------------------------
# Outside, by the calendar

func _find_outside() -> void:
	_sky = environment.sky.sky_material as ProceduralSkyMaterial
	_sun = get_node("Outside/EveningSun") as DirectionalLight3D
	var lawn: MeshInstance3D = get_node("Outside/Lawn") as MeshInstance3D
	_lawn = lawn.material_override.duplicate() as StandardMaterial3D
	lawn.material_override = _lawn
	for part: Node in get_node("Outside/Hedge").find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if _hedge == null:
			_hedge = mesh.get_active_material(0).duplicate() as ShaderMaterial
		mesh.material_override = _hedge


## The light outside as it is in the evening of this day of the story. The same calendar as in the
## garage: SeasonLight knows how much of the summer a day has.
func set_day(day: int, seconds: float = 0.0) -> void:
	_day = day
	if held_day:
		return
	var wanted: float = SeasonLight.amount_for(day)
	var lies: Vector3 = SeasonLight.ground_for(day)
	if _day_tween != null:
		_day_tween.kill()
	if seconds <= 0.0 or not is_inside_tree():
		_lies = lies
		_show_day(wanted)
		_look_again()
		return
	_day_tween = create_tween()
	_day_tween.tween_property(self, "_lies", lies, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_day_tween.parallel().tween_method(_show_day, _amount, wanted, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_day_tween.tween_callback(_look_again)


## The night is over: the light outside is the calendar's again.
func give_back_day() -> void:
	held_day = false
	set_day(_day)


## What clinic_night.gd shows instead. `edge` and `above` are the sky, `on_hedge` what the hedge gets of it, `snow` how much of
## it has snowed: 0 is a bare November night, 1 the first morning with snow. What the calendar has already is not taken away.
func show_sky(above: Color, edge: Color, below: Color, on_hedge: Vector3, snow: float) -> void:
	if _day_tween != null:
		_day_tween.kill()
	_sky.sky_top_color = above
	_sky.sky_horizon_color = edge
	_sky.ground_horizon_color = edge
	_sky.ground_bottom_color = below
	environment.background_energy_multiplier = 1.0
	snow = maxf(snow, 1.0 if SeasonLight.snow_lies(_day) else 0.0)
	_lawn.albedo_color = SeasonLight.NIGHT_GRASS.lerp(SeasonLight.SNOW, snow)
	if _hedge != null:
		_hedge.set_shader_parameter("sky_light", on_hedge)
		_hedge.set_shader_parameter("haze", SeasonLight._seen(edge))
		_hedge.set_shader_parameter("melt", 1.0 - snow)
		_hedge.set_shader_parameter("snow_colour", SeasonLight.SNOW)
		_hedge.set_shader_parameter("green", 0.0)


func _show_day(amount: float) -> void:
	_amount = amount
	if _sky == null:
		return
	var glow: float = clampf(1.0 - absf(amount - 0.3) / 0.3, 0.0, 1.0)
	var horizon: Color = SeasonLight.DARK_HORIZON.lerp(SeasonLight.BRIGHT_HORIZON, amount).lerp(SeasonLight.DUSK_HORIZON, glow * 0.45)
	_sky.sky_top_color = SeasonLight.DARK_TOP.lerp(SeasonLight.BRIGHT_TOP, amount)
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon
	_sky.ground_bottom_color = SeasonLight.DARK_GROUND.lerp(SeasonLight.BRIGHT_GROUND, amount)
	environment.background_energy_multiplier = lerpf(1.0, 2.6, amount)
	_lawn.albedo_color = SeasonLight.lawn_for(_day, _lies)
	# From the west and low: it comes between the slats and lies in stripes on the floor.
	_sun.light_color = SeasonLight.DARK_SUN.lerp(Color("ffd9a6"), clampf(amount * 1.6, 0.0, 1.0))
	_sun.light_energy = lerpf(0.05, 2.4, amount * amount)
	_sun.look_at_from_position(Vector3(-8.0, 1.5 + lerpf(1.3, 3.0, amount), lerpf(1.2, 4.9, amount)), Vector3(-2.3, 1.5, 2.9), Vector3.UP)
	if _hedge != null:
		var edge: Vector3 = SeasonLight._seen(horizon) * environment.background_energy_multiplier
		var above: Vector3 = SeasonLight._seen(_sky.sky_top_color) * environment.background_energy_multiplier
		# In here the sky is seen past the blinds. By day the pavement and the wall behind throw the sun back into the
		# hedge as well, or it would stand there as a black strip.
		var thrown: Vector3 = Vector3(1.0, 0.94, 0.80) * HEDGE_BY_DAY * amount * amount
		_hedge.set_shader_parameter("sky_light", (edge * 0.6 + above * 0.4) * lerpf(0.62, 0.30, amount) + thrown)
		_hedge.set_shader_parameter("haze", edge)
		_hedge.set_shader_parameter("melt", _lies.y)
		_hedge.set_shader_parameter("snow_colour", SeasonLight.SNOW.lerp(SeasonLight.THAW, _lies.x * 0.7))
		_hedge.set_shader_parameter("green", _lies.z)


# ---------------------------------------------------------------------------
# The aquarium. Six that keep together, two that take their time, and one that lies on the bottom.

func _find_fish() -> void:
	var tank: Node3D = get_node("Waiting/Aquarium") as Node3D
	var low: Vector3 = _inside(tank, tank.find_child("Fish_Low", true, false) as Node3D)
	var high: Vector3 = _inside(tank, tank.find_child("Fish_High", true, false) as Node3D)
	_water = AABB(low, Vector3.ZERO).expand(high)
	for node: Node in tank.get_node("Fish").get_children():
		_fish.append(node as Node3D)
		for part: Node in node.find_children("*", "Node3D", true, false):
			if part is JoinedShadow:
				_fish_shadows.append(part as JoinedShadow)
		_speed.append(Vector3.ZERO)
		_beat.append(float(_fish.size()) * 1.7)
	for node: Node in tank.get_node("Bubbles").get_children():
		_bubbles.append(node as Node3D)
	for i: int in _fish.size():
		_fish[i].position = _where(i, _time)


static func _inside(top: Node3D, node: Node3D) -> Vector3:
	var at: Vector3 = Vector3.ZERO
	var up: Node3D = node
	while up != null and up != top:
		at = up.transform * at
		up = up.get_parent() as Node3D
	return at


## Where fish i is on its way to at a time. Its own clock runs unevenly: it hangs still, then goes.
func _where(i: int, time: float) -> Vector3:
	var kind: String = str(_fish[i].get_meta("kind", "tetra"))
	var n: float = float(i)
	var pace: float = {"tetra": 0.34, "gourami": 0.16, "catfish": 0.07}[kind]
	var at: Vector3
	if kind == "tetra":
		var t: float = time * pace + 0.55 * sin(time * 0.31) + 0.25 * sin(time * 0.83)
		at = Vector3(0.5 + 0.36 * sin(t) + 0.10 * sin(t * 2.3 + 1.0), 0.55 + 0.20 * sin(t * 0.7 + 2.0), 0.45 + 0.28 * sin(t * 1.3 + 0.6))
		at += Vector3(0.115 * sin(n * 2.4) + 0.03 * sin(time * 0.6 + n * 1.9), 0.15 * cos(n * 1.7) + 0.05 * sin(time * 0.45 + n), 0.20 * sin(n * 3.9 + 1.0))
	else:
		var t2: float = time * pace + 0.9 * sin(time * 0.13 + n) + n * 2.1
		at = Vector3(0.5 + 0.44 * sin(t2), 0.62 + 0.30 * sin(t2 * 0.63 + n), 0.5 + 0.40 * sin(t2 * 1.4 + n * 0.8))
		if kind == "catfish":
			at.y = 0.02 + 0.55 * pow(maxf(0.0, sin(time * 0.061)), 24.0)  # up for air, now and then
	return _water.position + _water.size * at.clamp(Vector3.ZERO, Vector3.ONE)


func _swim(delta: float) -> void:
	for i: int in _fish.size():
		var fish: Node3D = _fish[i]
		var towards: Vector3 = _where(i, _time) - fish.position
		_speed[i] = _speed[i].lerp((towards * 1.6).limit_length(0.13), 1.0 - exp(-3.0 * delta))
		fish.position = (fish.position + _speed[i] * delta).clamp(_water.position, _water.end)
		var fast: float = _speed[i].length()
		_beat[i] += delta * (5.0 + 190.0 * fast)
		var flat := Vector2(_speed[i].x, _speed[i].z)
		var heading: float = float(fish.get_meta("heading", 0.0))
		if flat.length() > 0.006:
			heading = lerp_angle(heading, atan2(flat.x, flat.y), 1.0 - exp(-4.0 * delta))
			fish.set_meta("heading", heading)
		var sway: float = sin(_beat[i]) * (0.05 + minf(fast, 0.10) * 1.7)
		fish.rotation = Vector3(-clampf(_speed[i].y * 5.0, -0.45, 0.45), heading + sway, 0.0)


func _rise() -> void:
	for i: int in _bubbles.size():
		var age: float = fposmod(_time * (0.62 + 0.07 * float(i % 3)) + float(i) * 0.377, 1.0)
		var bubble: Node3D = _bubbles[i]
		var from: Vector3 = bubble.get_meta("from") as Vector3
		bubble.position = from + Vector3(0.007 * sin(_time * 9.0 + float(i) * 2.0) * age - 0.030 * age, 0.145 * age, 0.006 * cos(_time * 7.0 + float(i)))
		bubble.scale = Vector3.ONE * (0.6 + 0.6 * age)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var eyes: Camera3D = get_viewport().get_camera_3d()
	var close: bool = eyes != null and LampShadows.level >= 2 and eyes.global_position.distance_to((get_node("Waiting/Aquarium") as Node3D).global_position + Vector3.UP * 0.9) < FISH_SHADOWS
	for shadow: JoinedShadow in _fish_shadows:
		shadow.visible = close
	var low: bool = environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR
	if low != _low:
		_low = low
		# In the cracks between two rooms there would be sky in every shiny thing.
		environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if low else Environment.REFLECTION_SOURCE_SKY
		_show_low()
	if _lamp_time != INF:
		_start_lamp(delta)
	var step: float = minf(delta, 0.1)
	_time += step
	_swim(step)
	_rise()


## The receiver of the telephone on the reception desk: on its hook, or lying beside it with somebody at the other end.
func set_handset(is_off: bool) -> void:
	var things: Node = get_node("Reception/DeskThings")
	(things.find_child("HandsetOn", true, false) as Node3D).visible = not is_off
	(things.find_child("HandsetOff", true, false) as Node3D).visible = is_off
