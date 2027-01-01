class_name RoofRoom
extends Node3D
## The roof of the house on Storgatan on a Saturday in January, from three in the afternoon until the blue is gone: a bridge
## along the ridge, a chimney that has not been lit since 1974, and the whole town. Here a radio dish is hung and turned until it
## finds the other one, 480 m away on the wall of the garage.
##
## It shows what it is told and decides nothing. Built by tools/godot/build_roof.gd. Its light is `environment`: put that on the
## camera that looks at it. x runs along the ridge, +z is over the street, the deck of the bridge is y 0.

signal light_changed(amount: float)
signal waved                       ## Jocke has blinked twice, and the light is as it was

## What the sky gives, by hour. Every colour is the light itself and no paint: 1 is what a white wall looks like by day.
##   up: the sun, in degrees. sun: its light. sky: on flat snow in the shade. glow: more, from the west. Then the sky from its top
##   to its edge. stars: 0 to 1.
const HOURS: Array[Dictionary] = [
	{"at": 0.0, "up": 4.0, "sun": Vector3(2.45, 1.52, 0.72), "sky": Vector3(0.330, 0.405, 0.530), "glow": Vector3(0.17, 0.11, 0.055), "top": Vector3(0.135, 0.245, 0.445),
		"middle": Vector3(0.330, 0.460, 0.620), "pale": Vector3(0.86, 0.83, 0.70), "warm": Vector3(1.42, 1.02, 0.60), "cold": Vector3(0.60, 0.655, 0.70), "belt": Vector3(0.05, 0.02, 0.01), "stars": 0.0, "moon": 0.42},
	{"at": 0.28, "up": 1.9, "sun": Vector3(2.30, 1.12, 0.40), "sky": Vector3(0.262, 0.318, 0.440), "glow": Vector3(0.20, 0.105, 0.045), "top": Vector3(0.100, 0.185, 0.355),
		"middle": Vector3(0.250, 0.360, 0.520), "pale": Vector3(0.80, 0.70, 0.52), "warm": Vector3(1.50, 0.86, 0.38), "cold": Vector3(0.44, 0.475, 0.545), "belt": Vector3(0.105, 0.050, 0.040), "stars": 0.0, "moon": 0.48},
	{"at": 0.48, "up": 0.1, "sun": Vector3(1.75, 0.62, 0.17), "sky": Vector3(0.178, 0.218, 0.322), "glow": Vector3(0.19, 0.085, 0.035), "top": Vector3(0.064, 0.124, 0.262),
		"middle": Vector3(0.160, 0.240, 0.375), "pale": Vector3(0.62, 0.47, 0.32), "warm": Vector3(1.38, 0.60, 0.21), "cold": Vector3(0.235, 0.280, 0.375), "belt": Vector3(0.130, 0.058, 0.052), "stars": 0.12, "moon": 0.55},
	{"at": 0.70, "up": -2.4, "sun": Vector3(1.0, 0.30, 0.07), "sky": Vector3(0.090, 0.122, 0.198), "glow": Vector3(0.105, 0.045, 0.020), "top": Vector3(0.030, 0.066, 0.158),
		"middle": Vector3(0.078, 0.130, 0.226), "pale": Vector3(0.32, 0.255, 0.215), "warm": Vector3(0.92, 0.355, 0.115), "cold": Vector3(0.102, 0.136, 0.212), "belt": Vector3(0.045, 0.019, 0.022), "stars": 0.5, "moon": 0.62},
	{"at": 1.0, "up": -5.8, "sun": Vector3(0.6, 0.15, 0.03), "sky": Vector3(0.036, 0.056, 0.104), "glow": Vector3(0.026, 0.011, 0.006), "top": Vector3(0.0105, 0.0265, 0.072),
		"middle": Vector3(0.027, 0.054, 0.112), "pale": Vector3(0.088, 0.088, 0.098), "warm": Vector3(0.34, 0.125, 0.045), "cold": Vector3(0.036, 0.056, 0.104), "belt": Vector3(0.0, 0.0, 0.0), "stars": 1.0, "moon": 0.72},
]
const LAMPS_FROM := 0.60           ## the street lamps, as in tools/blender/roof_town.py
const TURN_FIRST := 84.0           ## where the sun is, in degrees from the ridge toward the street
const TURN_LAST := 72.0
const SHADOWS_TO := 26.0
const BOLT_TURNS := 1.75
const BOLT_IN := 0.007             ## how far a bolt stands out while the dish can still be turned
const AIM_MOST := Vector2(60.0, 8.0)
const LOOP_STEPS := 7
const REACH := 1500.0              ## the eyes have to see this far: the wood behind the town is no nearer
const LINE := Vector3(0, 0.16, -0.032)
const LINE_FROM := -6.95
const LINE_TO := 4.10
const HOOK_SLACK := 0.42           ## the hook stays where it is until one has gone this far from it
const ROPE_LONG := 1.55
## Before they are drawn tight the two bands hang loose round the foot of the chimney, the lower one a little askew.
const LOOSE: Dictionary[String, Vector3] = {"Band1": Vector3(0.0, -0.30, 0.0), "Band2": Vector3(0.012, -0.36, -0.006)}
const LOOSE_TILT: Dictionary[String, Vector3] = {"Band1": Vector3(0.0, 0.0, 0.0), "Band2": Vector3(0.035, 0.0, -0.028)}
## The antenna leans on the front of the chimney, and its cable lies in a coil beyond it.
const LEANS := Transform3D(Basis(Vector3(0.995, 0, 0.0998), Vector3(-0.0195, 0.9808, 0.194), Vector3(-0.0979, -0.195, 0.976)), Vector3(-5.56, 0.0, -0.105))
const COIL_AT := Vector3(-6.62, 0.0, -0.36)
const COIL_ROUNDS := 9
const COIL_WIDE := 0.150
const BELT := Vector3(-0.30, -0.64, -0.40)   ## from the eyes, in their own frame: always just under the edge of the picture

@export var environment: Environment
@export var materials: Array[ShaderMaterial] = []        ## all that are lit by the same air
@export var cable_way: PackedVector3Array = PackedVector3Array()   ## where the cable lies, from under the dish to the attic
## The numbers of the room, as last told.
var amount: float = -1.0
var snow: bool = true
var holder: int = -1
var clamped: bool = false
var cable: bool = false
var side: float = 0.0
var up: float = 0.0

var _moon: bool = true
var _torch: float = 0.0
var _torch_shown: float = 0.0
var _blink: float = 1.0
var _swing: float = 0.0
var _hook: float = 1.6
var _hook_speed: float = 0.0
var _rope_on: bool = true
var _wave: Tween
var _bolts: Tween
var _parts: Tween
var _snow_parts: Array[Node3D] = []
var _leaning: Node3D               ## the antenna before it hangs
var _coil: CableRun                ## the cable before it is let down

@onready var _sun: DirectionalLight3D = $Light/Sun
@onready var _dish_side: Node3D = $Work/DishSide
@onready var _dish_up: Node3D = $Work/DishSide/DishUp
@onready var _loop: CableRun = $Work/TapeLoop
@onready var _far: Node3D = $Far/Torch
@onready var _hook_node: Node3D = $Rope/Hook
@onready var _rope: MeshInstance3D = $Rope/Rope
@onready var _side_rest: Vector3 = ($Work/DishSide/BoltSide as Node3D).position
@onready var _up_rest: Vector3 = ($Work/DishSide/DishUp/BoltUp as Node3D).position


func _ready() -> void:
	for node: Node in find_children("Snow*", "Node3D", true, false):
		_snow_parts.append(node as Node3D)
	_make_rope()
	_make_waiting()
	set_light(0.0)
	set_snow(true)
	set_holder(0)
	set_aim(0.0, 0.0)
	set_clamped(false)
	set_cable(false)
	set_torch(0.0)


# ---------------------------------------------------------------------------
# The hour

## 0 the sun a little over the roofs, 0.48 it goes down, 1 the last blue. The windows and the street lamps come on by themselves on the way.
func set_light(new_amount: float) -> void:
	new_amount = clampf(new_amount, 0.0, 1.0)
	if is_equal_approx(new_amount, amount):
		return
	amount = new_amount
	_show_light()
	light_changed.emit(amount)


## Off: on another evening, or behind clouds. In January 2009 it was up, and full.
func set_moon(on: bool) -> void:
	_moon = on
	_show_light()


## Without snow it is a later month after rain: the same roofs, dark and wet, under a grey sky.
func set_snow(on: bool) -> void:
	snow = on
	for part: Node3D in _snow_parts:
		part.visible = on
	_show_light()


func _hour(key: String) -> Variant:
	for i: int in range(1, HOURS.size()):
		if amount <= float(HOURS[i]["at"]):
			var from: Dictionary = HOURS[i - 1]
			var to: Dictionary = HOURS[i]
			var t: float = inverse_lerp(float(from["at"]), float(to["at"]), amount)
			if from[key] is Vector3:
				# In steps the eye takes as even: light goes by halves.
				var a: Vector3 = from[key] as Vector3
				var b: Vector3 = to[key] as Vector3
				return Vector3(_between(a.x, b.x, t), _between(a.y, b.y, t), _between(a.z, b.z, t))
			return lerpf(float(from[key]), float(to[key]), t)
	return HOURS[-1][key]


static func _between(a: float, b: float, t: float) -> float:
	return exp(lerpf(log(a + 0.002), log(b + 0.002), t)) - 0.002


func _show_light() -> void:
	if amount < 0.0:
		return
	var cloud: float = 0.0 if snow else 1.0
	var high: float = float(_hour("up"))
	var turn: float = deg_to_rad(lerpf(TURN_FIRST, TURN_LAST, clampf(amount / 0.6, 0.0, 1.0)))
	var sun_way := Vector3(-cos(turn) * cos(deg_to_rad(high)), sin(deg_to_rad(high)), sin(turn) * cos(deg_to_rad(high)))
	var sun_light: Vector3 = _hour("sun")
	var says: Dictionary[String, Variant] = {
		"sun_way": sun_way, "sun_up": high, "sun_light": sun_light, "sky_light": _under(_hour("sky") as Vector3, _lid()), "glow_light": _under(_hour("glow") as Vector3, 0.15),
		"top": _under(_hour("top") as Vector3, 1.15), "middle": _under(_hour("middle") as Vector3, 0.85), "pale": _under(_hour("pale") as Vector3, 0.42),
		"edge_warm": _under(_hour("warm") as Vector3, 0.42), "edge_cold": _under(_hour("cold") as Vector3, 0.80), "belt": (_hour("belt") as Vector3) * (1.0 - cloud),
		"cloud": cloud, "snow_on": 1.0 - cloud, "lamps_on": smoothstep(LAMPS_FROM + 0.01, LAMPS_FROM + 0.12, amount), "amount": amount,
	}
	# The moon comes up where the sun does not go down.
	var moon_turn: float = deg_to_rad(lerpf(-108.0, -90.0, amount))
	var moon_up: float = deg_to_rad(lerpf(1.6, 10.5, amount))
	var moon_way := Vector3(-cos(moon_turn) * cos(moon_up), sin(moon_up), sin(moon_turn) * cos(moon_up))
	var moon_there: float = 1.0 if _moon and snow else 0.0
	says["moon_way"] = moon_way
	says["moon_right"] = moon_way.cross(Vector3.UP).normalized()
	says["moon_light"] = Vector3(1.0, 0.90, 0.74).lerp(Vector3(0.97, 0.96, 0.90), amount) * float(_hour("moon")) * moon_there
	var star_turn: float = deg_to_rad(lerpf(118.0, 104.0, amount))
	var star_up: float = deg_to_rad(lerpf(33.0, 27.0, amount))
	says["star_way"] = Vector3(-cos(star_turn) * cos(star_up), sin(star_up), sin(star_turn) * cos(star_up))
	says["star_light"] = float(_hour("stars")) * (1.0 - cloud)
	says["far_wood"] = (says["sky_light"] as Vector3) * 0.12
	var sky: ShaderMaterial = environment.sky.sky_material as ShaderMaterial
	for material: ShaderMaterial in materials + ([sky] as Array[ShaderMaterial]):
		for key: String in says:
			material.set_shader_parameter(key, says[key])
	var strongest: float = maxf(sun_light.x, 0.01)
	_sun.light_color = Color(1.0, sun_light.y / strongest, sun_light.z / strongest).linear_to_srgb()
	_sun.light_energy = strongest * smoothstep(0.45, 1.35, high)
	_sun.visible = high > 0.45 and snow
	_sun.look_at_from_position(sun_way * 10.0, Vector3.ZERO, Vector3.UP)
	_flat_light()


## The later month: the same amount of light with most of the colour gone.
func _under(colour: Vector3, bright: float) -> Vector3:
	if snow:
		return colour
	var grey: float = colour.dot(Vector3(0.25, 0.55, 0.20))
	return colour.lerp(Vector3(grey * 0.96, grey, grey * 1.05), 0.72) * bright


## A lid of cloud takes some of the day, and in the evening it gives the light of the town back.
func _lid() -> float:
	return lerpf(0.80, 1.65, smoothstep(0.50, 0.95, amount))


## What is not lit by the air's own shaders, such as the dish, gets the same light laid on evenly. The presets would give it something else.
func _flat_light() -> void:
	var sky_light: Vector3 = _under(_hour("sky") as Vector3, _lid()) + _under(_hour("glow") as Vector3, 0.15) * 0.5
	var strongest: float = maxf(sky_light.z, 0.001)
	environment.sdfgi_enabled = false
	environment.volumetric_fog_enabled = false
	environment.ssil_enabled = false
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(sky_light.x / strongest, sky_light.y / strongest, 1.0).linear_to_srgb()
	environment.ambient_light_energy = strongest


# ---------------------------------------------------------------------------
# The work

## 0 nothing, 1 the upper band with the pipe, 2 the lower band as well, 3 the dish hangs on it. `at_once`: as it was left, without the hands.
func set_holder(part: int, at_once: bool = false) -> void:
	part = clampi(part, 0, 3)
	var before: int = holder
	holder = part
	var pieces: Array[Node3D] = [_piece("Band1"), _piece("Band2"), _dish_side]
	if _parts != null:
		_parts.kill()
	for i: int in pieces.size():
		var is_on: bool = part > i
		pieces[i].visible = is_on or i < 2
		pieces[i].position = _rest(pieces[i])
		if i < 2:
			_hang_loose(pieces[i], 0.0 if is_on else 1.0)
	_leaning.visible = part < 3
	if part == before + 1 and not at_once and before >= 0 and is_inside_tree():
		_parts = create_tween()
		if part == 3:
			# It is held a little in front of its place, and goes in slower the nearer it gets.
			_dish_side.position = _rest(_dish_side) + Vector3(0.02, 0.17, -0.10)
			_parts.tween_property(_dish_side, "position", _rest(_dish_side) + Vector3(0, 0.006, 0), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_parts.tween_property(_dish_side, "position", _rest(_dish_side), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		else:
			# Lifted to its height, and then drawn tight a little at a time.
			var band: Node3D = pieces[part - 1]
			_hang_loose(band, 1.0)
			_parts.tween_method(_lift_band.bind(band), 1.0, 0.03, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			for k: int in 3:
				_parts.tween_interval(0.13)
				_parts.tween_method(_lift_band.bind(band), 0.03 - 0.01 * float(k), 0.02 - 0.01 * float(k), 0.10)
	_show_cable()


func _lift_band(loose: float, band: Node3D) -> void:
	_hang_loose(band, loose)


## 1 round the foot of the chimney, 0 where it sits.
func _hang_loose(band: Node3D, loose: float) -> void:
	band.position = _rest(band) + LOOSE[str(band.name)] * loose
	band.rotation = LOOSE_TILT[str(band.name)] * loose


## Where a band is now, for the hand that lifts it.
func band_height(number: int) -> float:
	return (0.94 if number == 1 else 0.60) + (0.0 if holder >= number else LOOSE["Band%d" % number].y)


## The antenna is in somebody's hands, and leans there no more.
func set_lifted(on: bool) -> void:
	_leaning.visible = holder < 3 and not on


## What lies on the roof before it is used. Jocke has carried it up.
func _make_waiting() -> void:
	_leaning = Node3D.new()
	_leaning.name = "Leaning"
	$Work.add_child(_leaning)
	var copy: Node3D = $Work/DishSide/DishUp/Dish.duplicate() as Node3D
	_leaning.add_child(copy)
	var box: AABB = _box_of(copy)
	copy.basis = Basis(Vector3.UP, PI)          # its face to the brick, so that nobody treads on it
	copy.position = Vector3(0, -box.position.y, 0)
	_leaning.transform = LEANS
	_coil = CableRun.new()
	_coil.name = "Coil"
	var way := PackedVector3Array()
	for i: int in COIL_ROUNDS * 10 + 1:
		var turn: float = TAU * float(i) / 10.0
		var round_no: float = float(i) / 10.0
		var wide: float = COIL_WIDE + 0.013 * sin(round_no * 2.3) - 0.006 * fmod(round_no, 3.0)
		way.append(Vector3(cos(turn) * wide, 0.004 + 0.0055 * floorf(round_no / 1.6) + 0.003 * sin(turn * 0.5 + round_no), sin(turn) * wide * 0.93))
	way.append(Vector3(COIL_WIDE + 0.09, 0.006, 0.05))
	way.append(Vector3(COIL_WIDE + 0.17, 0.004, 0.02))
	$Work.add_child(_coil)
	_coil.radius = 0.0031
	_coil.colour = Color("141516")
	_coil.points = way
	_coil.position = COIL_AT


static func _box_of(top: Node3D) -> AABB:
	var out := AABB()
	for node: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece == null or piece.mesh == null:
			continue
		var here := Transform3D.IDENTITY
		var up_there: Node = piece
		while up_there != top:
			here = (up_there as Node3D).transform * here
			up_there = up_there.get_parent()
		var box: AABB = here * piece.get_aabb()
		out = out.merge(box) if out.has_volume() else box
	return out


## Which way it looks. 0, 0 is straight at the other one. Plus is to the right and up, in degrees.
func set_aim(new_side: float, new_up: float) -> void:
	side = clampf(new_side, -AIM_MOST.x, AIM_MOST.x)
	up = clampf(new_up, -AIM_MOST.y, AIM_MOST.y)
	_dish_side.rotation.y = float(_dish_side.get_meta("yaw")) - deg_to_rad(side)
	_dish_up.rotation.x = float(_dish_up.get_meta("pitch")) - deg_to_rad(up)
	_show_loop()


## The two bolts go in, one after the other.
func set_clamped(on: bool, at_once: bool = false) -> void:
	var changed: bool = clamped != on
	clamped = on
	if _bolts != null:
		_bolts.kill()
	var from: float = 0.0 if on else 1.0
	var to: float = 1.0 if on else 0.0
	if at_once or not changed or holder < 3:
		_turn_bolt(to, true)
		_turn_bolt(to, false)
		return
	_bolts = create_tween()
	for first: bool in [true, false]:
		# A quarter of a turn at a time, as far as a wrist goes.
		for k: int in 7:
			_bolts.tween_method(_turn_bolt.bind(first), lerpf(from, to, float(k) / 7.0), lerpf(from, to, float(k + 1) / 7.0), 0.15 + 0.02 * float(k)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## The cable from the dish down through the hatch.
func set_cable(on: bool) -> void:
	cable = on
	_show_cable()


func _piece(piece_name: String) -> Node3D:
	return $Work/Holder.find_child(piece_name, true, false) as Node3D


func _rest(piece: Node3D) -> Vector3:
	if not piece.has_meta("rest"):
		piece.set_meta("rest", piece.position)
	return piece.get_meta("rest") as Vector3


func _turn_bolt(level: float, first: bool) -> void:
	var bolt: Node3D = ($Work/DishSide/BoltSide if first else $Work/DishSide/DishUp/BoltUp) as Node3D
	var way: Vector3 = Vector3.FORWARD if first else Vector3.RIGHT
	bolt.position = (_side_rest if first else _up_rest) + way * BOLT_IN * (1.0 - level)
	bolt.basis = Basis(way, -TAU * BOLT_TURNS * level)


func _show_cable() -> void:
	var there: bool = cable and holder == 3
	($Work/Cable as Node3D).visible = there
	_loop.visible = there
	($Work/DishSide/DishUp/TapePlug as Node3D).visible = there
	_coil.visible = not there
	_show_loop()


## The piece between the dish and the pipe has room to spare, so that the dish can be turned with the cable in it.
func _show_loop() -> void:
	if not _loop.visible or cable_way.size() < 2:
		return
	var out: Node3D = $Work/DishSide/DishUp/TapePlug.find_child("Cable_Out", true, false) as Node3D
	var here: Transform3D = global_transform.affine_inverse() * out.global_transform
	var start: Vector3 = here.origin
	var down: Vector3 = here.basis.z.normalized()
	var end: Vector3 = cable_way[0]
	# It goes round the pipe on the side where one stands, away from the chimney, and never through it.
	var pole := Vector3(_dish_side.position.x, 0, _dish_side.position.z)
	var first: Vector3 = start + down * 0.040
	var from := Vector2(first.x - pole.x, first.z - pole.z)
	var to := Vector2(end.x - pole.x, end.z - pole.z)
	var turn: float = fposmod(to.angle() - from.angle() + PI / 3.0, TAU) - PI / 3.0
	var low: float = minf(first.y, end.y) - 0.085
	var path := PackedVector3Array([start - down * 0.002, first])
	for i: int in LOOP_STEPS:
		var t: float = float(i + 1) / float(LOOP_STEPS + 1)
		var way: float = from.angle() + turn * t + 0.35 * sin(PI * t)
		var far: float = lerpf(from.length(), to.length(), t) + 0.050 * sin(PI * t)
		var high: float = lerpf(first.y, low, sin(PI * 0.5 * t / 0.58)) if t < 0.58 else lerpf(end.y, low, cos(PI * 0.5 * (t - 0.58) / 0.42))
		path.append(Vector3(pole.x + cos(way) * far, high, pole.z + sin(way) * far))
	path.append(end)
	_loop.points = path


# ---------------------------------------------------------------------------
# The other end

## How strong Jocke's torch is, 0 to 1. It is lit and put out as fast as a torch is.
func set_torch(level: float) -> void:
	_torch = clampf(level, 0.0, 1.0)


## He lifts it, blinks twice, and holds it still again.
func wave() -> void:
	if _wave != null:
		_wave.kill()
	_wave = create_tween()
	_wave.tween_property(self, "_swing", 1.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for k: int in 2:
		_wave.tween_property(self, "_blink", 0.0, 0.05)
		_wave.tween_interval(0.26 if k == 0 else 0.22)
		_wave.tween_property(self, "_blink", 1.8, 0.05)
		_wave.tween_interval(0.42)
	_wave.tween_property(self, "_blink", 1.0, 0.35)
	_wave.parallel().tween_property(self, "_swing", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_wave.tween_callback(waved.emit)


# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if environment.sdfgi_enabled or environment.volumetric_fog_enabled or environment.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR:
		_flat_light()   # the settings were changed
	if not is_visible_in_tree():
		return
	_show_torch(delta)
	_show_rope(delta)


func _show_torch(delta: float) -> void:
	_torch_shown = move_toward(_torch_shown, _torch, delta * 9.0)
	var now: float = float(Time.get_ticks_msec()) * 0.001
	# Somebody stands on a stepladder and holds it. That is never quite still.
	var held: float = 0.90 + 0.10 * sin(now * 1.7) * sin(now * 0.63 + 1.0)
	var level: float = _torch_shown * _blink * held
	_far.visible = level > 0.002
	_far.position = (_far.get_meta("rest") as Vector3) + Vector3(0, 0.55, 0) * _swing + Vector3(0.05 * sin(now * 1.1), 0.04 * sin(now * 1.9 + 2.0), 0.05 * sin(now * 0.8))
	((_far as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("level", level)


## The rope hangs from the belt of whoever looks to the hook on the line. The hook comes along when it is pulled.
func set_rope(on: bool) -> void:
	_rope_on = on


func _make_rope() -> void:
	var path := PackedVector3Array()
	for i: int in 41:
		path.append(Vector3(0, 0, float(i) / 40.0))
	_rope.mesh = CableRun.build_tube(path, 1.0, 8)
	_rope.custom_aabb = AABB(Vector3(-9, -2, -4), Vector3(18, 5, 8))


func _show_rope(delta: float) -> void:
	var eyes: Camera3D = get_viewport().get_camera_3d()
	var at: Vector3 = to_local(eyes.global_position) if eyes != null else Vector3(0, 99, 0)
	var there: bool = _rope_on and at.y > 0.5 and at.y < 2.4 and at.x > -7.4 and at.x < 4.7 and at.z > -0.9 and at.z < 0.3
	_rope.visible = there
	if not there:
		_hook_speed = 0.0
		return
	var pull: float = at.x - _hook
	var wanted: float = 0.0
	if absf(pull) > HOOK_SLACK:
		wanted = (pull - signf(pull) * HOOK_SLACK) * 9.0
	if absf(pull) > 2.0:           # whoever looks has been put somewhere else
		_hook = at.x - signf(pull) * HOOK_SLACK
		wanted = 0.0
		_hook_speed = 0.0
	_hook_speed = lerpf(_hook_speed, wanted, 1.0 - exp(-delta * 14.0))
	_hook = clampf(_hook + _hook_speed * delta, LINE_FROM, LINE_TO)
	var belt: Vector3 = to_local(eyes.global_transform.orthonormalized() * BELT)
	belt.y = maxf(belt.y, 0.25)
	var on_line := Vector3(_hook, LINE.y, LINE.z)
	var lean: float = atan2(belt.z - LINE.z, 0.9) + sin(float(Time.get_ticks_msec()) * 0.004) * 0.05 * clampf(absf(_hook_speed), 0.0, 1.0)
	_hook_node.transform = Transform3D(Basis(Vector3.RIGHT, -lean * 0.6), on_line)
	var ring: Vector3 = _hook_node.transform * Vector3(0, -0.090, -0.004)
	var far: float = belt.distance_to(ring)
	# A rope of this length between two points this far apart hangs this deep, near enough.
	var deep: float = sqrt(maxf(ROPE_LONG * ROPE_LONG - far * far, 0.004)) * 0.42
	var material: ShaderMaterial = _rope.material_override as ShaderMaterial
	material.set_shader_parameter("from", belt)
	material.set_shader_parameter("to", ring)
	# It lies on the bridge instead of going through it.
	material.set_shader_parameter("sag", minf(deep, maxf((belt.y + ring.y) * 0.5 - 0.02, 0.05)))
