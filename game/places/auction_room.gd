class_name AuctionRoom
extends Node3D
## The rooms of Dygnsdata AB on the morning they are sold: the light of the day, the door to the yard, what has a red SÅLD
## on it, which things still stand here and where people stand. It shows what it is told and decides nothing.
##
## Built by tools/godot/build_auction.gd. Its light is `environment`: put that on the camera.
## The sky is one even grey. Nothing in here has a sun, and what comes in through the windows to the north is one wide
## soft light (Lights/Daylight), the same way all day.

signal door_moved(open: bool)
signal bay_moved(out: bool)
signal selling_changed(on: bool)

const LOTS: PackedStringArray = ["21", "22", "23", "24", "25"]
const DOOR_OPEN := 104.0
const DOOR_SECONDS := 1.15
const DOOR_WIDE := 0.825
const BAY := "Bay_2"             ## the one with the best grip, up on the right
const BAY_OUT := 0.112
const BAY_SECONDS := 0.55
const TURN_SECONDS := 0.9        ## for somebody to turn to the pallet
const YARD := -0.17              ## one step down
const STEP_FROM := 3.72          ## the threshold, and where the foot is on the ground outside
const STEP_TO := 4.04
## The people who may stand here. All their places are markers under Places.
const PEOPLE: PackedStringArray = ["StandAuctioneer", "StandClerk", "StandJacket", "StandHarbour", "StandPO", "StandJocke", "Crowd1", "Crowd2", "Crowd3",
	"Crowd4", "Crowd5", "Crowd6", "Crowd7", "Crowd8"]

## What people are drawn in while they are here: see let_in().
const PEOPLE_LAYER := 1 << 12

## An even grey sky: a little darker straight up, and lighter where the woods end.
const GREY_TOP := Color("8f99a2")
const GREY_EDGE := Color("b9bfc2")
const SPRING_TOP := Color("9aa9b8")
const SPRING_EDGE := Color("cfd6d9")
const DAYLIGHT := Color("dfe8ee")
const SNOW_GIVES := 0.24         ## how much more comes in when the street is white
const SKY_GIVES := 0.80          ## what the open sky gives the ground, as a share of how bright it looks
const YARD_THAW := 0.45
const LOW_AMBIENT: Dictionary[String, Array] = {"RoomReflections": [Color("bfc6c8"), 0.40], "ServerReflections": [Color("c2c5bf"), 0.24]}

## Its own light. The game looks through a copy of it, and gives that back here, so that both change together.
@export var environment: Environment:
	set(to):
		environment = to
		if _sky != null:
			environment.sky = environment.sky.duplicate(true) as Sky
			_sky = environment.sky.sky_material as ProceduralSkyMaterial
			_show_sky()
			_show_low()

var _sky: ProceduralSkyMaterial
var _outside: Array[ShaderMaterial] = []
var _bounce: StandardMaterial3D
var _day: int = 299                       # Saturday 22 November, until somebody has said something else
var _amount: float = 0.0                  # of the summer light: see SeasonLight.amount_for()
var _lies: Vector3 = Vector3.ONE          # what is on the ground: see SeasonLight.ground_for()
var _low: bool = false
var _door_is_open: bool = false
var _door_tween: Tween
var _bay_is_out: bool = false
var _bay_home: Vector3
var _is_selling: bool = false
var _people_tween: Tween
var _day_energy: float = 0.0
var _threshold_energy: float = 0.0


func _ready() -> void:
	show_all()


## Also for a room that is not in the tree, as in the tests.
func show_all() -> void:
	if _sky != null:
		return
	_find_outside()
	_day_energy = (get_node("Lights/Daylight") as Light3D).light_energy
	_threshold_energy = (get_node("Lights/ThresholdLight") as Light3D).light_energy
	_bay_home = _bay().position
	_turn_door(0.0)
	set_day(_day)


# ---------------------------------------------------------------------------
# What is sold

## The clerk's red word across the number on the sticker. `to` is whoever has it, or "" when it is nobody's yet.
func set_sold(lot: String, to: String) -> void:
	if not LOTS.has(lot):
		return
	(get_node("Lots/Lot%s/Sticker/Sold" % lot) as Node3D).visible = to != ""


func is_sold(lot: String) -> bool:
	return LOTS.has(lot) and (get_node("Lots/Lot%s/Sticker/Sold" % lot) as Node3D).visible


## Whether it still stands here. Somebody has carried it out when it does not.
func show_lot(lot: String, on: bool) -> void:
	if not LOTS.has(lot):
		return
	(get_node("Lots/Lot" + lot) as Node3D).visible = on
	var solid := get_node_or_null("Solid/Lot" + lot) as CollisionShape3D
	if solid != null:
		solid.set_deferred("disabled", not on)


## The same thing in the back of the car, with the others that have been carried there.
func set_loaded(lot: String, on: bool) -> void:
	if LOTS.has(lot):
		(get_node("Yard/Car/Loaded/Lot" + lot) as Node3D).visible = on


## Somebody pulls the handle of the second bay: there is nothing in it. It stays out.
func open_bay(at_once: bool = false) -> void:
	_move_bay(true, at_once)


func close_bay(at_once: bool = false) -> void:
	_move_bay(false, at_once)


func is_bay_open() -> bool:
	return _bay_is_out


func _bay() -> Node3D:
	return get_node("Lots/Lot24/Server").find_child(BAY, true, false) as Node3D


func _move_bay(out: bool, at_once: bool) -> void:
	if _bay_is_out == out:
		return
	_bay_is_out = out
	var to: Vector3 = _bay_home + Vector3(0, 0, BAY_OUT if out else 0.0)
	if at_once or not is_inside_tree():
		_bay().position = to
		return
	bay_moved.emit(out)
	# The catch gives first, and then it comes easily: there is no weight in it.
	var tween: Tween = create_tween()
	if out:
		tween.tween_property(_bay(), "position", _bay_home + Vector3(0, 0, 0.006), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.12)
	tween.tween_property(_bay(), "position", to, BAY_SECONDS).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------------------
# Where people stand

## The crowd turns to the pallet, or goes back to looking at things. The markers themselves move, and with them whoever is put under one.
## Without `at_once` each of them turns in their own time, and then only the turn is slow: nobody glides over the floor.
func set_selling(on: bool, at_once: bool = false) -> void:
	if _is_selling == on:
		return
	_is_selling = on
	if _people_tween != null:
		_people_tween.kill()
	_people_tween = null
	for i: int in PEOPLE.size():
		var mark := get_node("Places/" + PEOPLE[i]) as Node3D
		var to: Transform3D = mark.get_meta("selling" if on else "looking") as Transform3D
		var from: Basis = mark.basis
		mark.transform = to
		if at_once or not is_inside_tree() or from.is_equal_approx(to.basis):
			continue
		if _people_tween == null:
			_people_tween = create_tween().set_parallel()
		mark.basis = from
		_people_tween.tween_method(func(part: float) -> void: mark.basis = from.slerp(to.basis, part), 0.0, 1.0, TURN_SECONDS + 0.13 * float(i % 4)) \
				.set_delay(0.11 * float((i * 5) % 7)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_place_bodies()
	selling_changed.emit(on)


func is_selling() -> bool:
	return _is_selling


## Whoever stands in here goes through this once, with everything they wear and hold. The daylight comes from a window seven
## metres wide: the shadow of somebody half a metre from it is as wide as the wall behind, and breaks up into a weave on it.
## So the window draws no shadows of people, and none of the player. The tubes do.
func let_in(person: Node3D) -> void:
	var parts: Array[Node] = person.find_children("*", "GeometryInstance3D", true, false)
	parts.append(person)
	for part: Node in parts:
		if part is GeometryInstance3D:
			var shape := part as GeometryInstance3D
			shape.layers = (shape.layers & ~1) | PEOPLE_LAYER


## Nobody is walked through while they are here.
func set_people(here: bool) -> void:
	for who: String in PEOPLE:
		(get_node("Solid/Body" + who) as CollisionShape3D).set_deferred("disabled", not here)


func _place_bodies() -> void:
	for who: String in PEOPLE:
		var feet: Vector3 = (get_node("Places/" + who) as Node3D).position
		(get_node("Solid/Body" + who) as Node3D).position = Vector3(feet.x, 0.85, feet.z)


func place_of(place: String) -> Transform3D:
	return (get_node("Places/" + place) as Node3D).transform


## How high the feet are here: on the floor, on the step, or on the ground outside.
func floor_at(feet: Vector3) -> float:
	return lerpf(0.0, YARD, clampf((feet.z - STEP_FROM) / (STEP_TO - STEP_FROM), 0.0, 1.0))


func is_outside(feet: Vector3) -> bool:
	return feet.z > STEP_FROM


# ---------------------------------------------------------------------------
# The door to the yard. It is of steel, heavy, and opens outward.

func set_door(open: bool, at_once: bool = false) -> void:
	if _door_is_open == open and not at_once:
		return
	_door_is_open = open
	if _door_tween != null:
		_door_tween.kill()
	if at_once or not is_inside_tree():
		_turn_door(DOOR_OPEN if open else 0.0)
		return
	door_moved.emit(open)
	_door_tween = create_tween()
	_door_tween.tween_method(_turn_door, _door_angle(), DOOR_OPEN if open else 0.0, DOOR_SECONDS) \
			.set_trans(Tween.TRANS_QUART if open else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)


func is_door_open() -> bool:
	return _door_is_open


func _door_angle() -> float:
	return (get_node("YardDoor/Leaf") as Node3D).rotation_degrees.y


func _turn_door(angle: float) -> void:
	var door := get_node("YardDoor") as Node3D
	var leaf := get_node("YardDoor/Leaf") as Node3D
	leaf.rotation_degrees.y = angle
	(get_node("Solid/YardDoor") as CollisionShape3D).transform = door.transform * leaf.transform * Transform3D(Basis.IDENTITY, Vector3(DOOR_WIDE * 0.5, 1.0, 0))
	var light := get_node("Lights/ThresholdLight") as Light3D
	light.light_energy = _threshold_energy * smoothstep(4.0, 80.0, angle)
	light.visible = angle > 4.0


# ---------------------------------------------------------------------------
# The day outside

## Which day of the story it is: how much light there is and what lies on the ground.
func set_day(day: int) -> void:
	_day = day
	_amount = SeasonLight.amount_for(day)
	_lies = SeasonLight.ground_for(day)
	_show_sky()
	_show_low()
	_look_again()


func _show_sky() -> void:
	if _sky == null:
		return
	var spring: float = smoothstep(0.05, 0.7, _amount)
	var snow: float = 1.0 - _lies.x
	_sky.sky_top_color = GREY_TOP.lerp(SPRING_TOP, spring)
	_sky.sky_horizon_color = GREY_EDGE.lerp(SPRING_EDGE, spring)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = Color("4b4a46").lerp(Color("aab2b8"), snow)
	var strength: float = lerpf(1.0, 1.35, spring)
	environment.background_energy_multiplier = strength
	_bounce.albedo_color = Color("5c5a55").lerp(SeasonLight.SNOW, snow)
	var daylight := get_node("Lights/Daylight") as Light3D
	daylight.light_color = DAYLIGHT
	daylight.light_energy = _day_energy * strength * (1.0 + SNOW_GIVES * snow)
	(get_node("Lights/YardLight") as Light3D).light_energy = lerpf(0.42, 0.62, spring) * (1.0 + 0.2 * snow)
	var edge: Vector3 = SeasonLight._seen(_sky.sky_horizon_color) * strength
	var above: Vector3 = SeasonLight._seen(_sky.sky_top_color) * strength
	var from_sky: Vector3 = (edge * 0.5 + above * 0.5) * SKY_GIVES * (1.0 + 0.10 * snow)
	for material: ShaderMaterial in _outside:
		material.set_shader_parameter("sky_light", from_sky)
		material.set_shader_parameter("haze", edge)
		material.set_shader_parameter("melt", lerpf(_lies.y * YARD_THAW, _lies.y, _lies.x))
		material.set_shader_parameter("snow_colour", SeasonLight.SNOW.lerp(SeasonLight.THAW, _lies.x * 0.7))
		material.set_shader_parameter("green", _lies.z)
		material.set_shader_parameter("leaves", SeasonLight.leaves_for(_day))
		material.set_shader_parameter("autumn", SeasonLight.autumn_for(_day))
		material.set_shader_parameter("wet", 1.0 if SeasonLight.road_for(_day) != "dry" else 0.6)


func _find_outside() -> void:
	environment = environment.duplicate(true) as Environment      # _sky is not set yet, so nothing else happens
	_sky = environment.sky.sky_material as ProceduralSkyMaterial
	var ground := get_node("Yard/Bounce") as MeshInstance3D
	_bounce = ground.material_override.duplicate() as StandardMaterial3D
	ground.material_override = _bounce
	var own: Dictionary[Material, ShaderMaterial] = {}
	for top: String in ["Yard/Ground", "Street"]:
		for part: Node in get_node(top).find_children("*", "MeshInstance3D", true, false):
			var mesh := part as MeshInstance3D
			var from := mesh.get_active_material(0) as ShaderMaterial
			if from == null:
				continue
			if not own.has(from):
				own[from] = from.duplicate() as ShaderMaterial
				_outside.append(own[from])
			mesh.material_override = own[from]


# ---------------------------------------------------------------------------

## The picture in shiny things is taken once. It is taken again when the light has changed.
func _look_again() -> void:
	for probe_name: String in LOW_AMBIENT:
		var probe := get_node("Lights/" + probe_name) as ReflectionProbe
		probe.max_distance = 0.01 if probe.max_distance == 0.0 else 0.0


## Without bounced light each room gives its own flat light.
func _show_low() -> void:
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if _low else Environment.REFLECTION_SOURCE_SKY
	for probe_name: String in LOW_AMBIENT:
		var probe := get_node("Lights/" + probe_name) as ReflectionProbe
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR if _low else ReflectionProbe.AMBIENT_DISABLED
		probe.ambient_color = LOW_AMBIENT[probe_name][0] as Color
		probe.ambient_color_energy = float(LOW_AMBIENT[probe_name][1])


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var low: bool = environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR
	if low != _low:
		_low = low
		_show_low()
