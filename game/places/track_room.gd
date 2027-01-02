class_name TrackRoom
extends Node3D
## The race track in the old gravel pit, Saturday 18 April 2009: fog at half past seven, sun by ten, long shadows when everybody else has gone.
##
##   room.light = "fog"                 at once
##   room.set_light("day", 90.0)        in so many seconds. "fog", "day" or "evening"
##   room.height_at(x, z)               how high the ground is there, for cables, wheels and feet
##   player.ground = Callable(room, "floor_at")
##   room.set_racing(true)              the rope is up over the way in, and nobody gets onto the track
##   room.break_rope()                  a car has gone through the rope in the third corner. break_rope(false) mends it
##   room.spot("CaravanSpot")           a named place, as a Marker3D. All of them are in Places
##
## It shows what it is told and decides nothing. Built by tools/godot/build_track.gd. Its light is `environment`: put that on the camera.

signal light_changed(which: String)              ## the light has come all the way
signal door_moved(which: String, open: bool)
signal racing_changed(racing: bool)

const LIGHTS: PackedStringArray = ["fog", "day", "evening"]
const DOOR_OPEN := 102.0
const DOOR_SECONDS := 1.1
const NOTHING_UNDER := -100.0
## What one can step up into, as the builder put it there: [the place, the thing's name, its model].
const STEPPED_INTO: Array[Array] = [["CaravanSpot", "RaceCaravan", "race_caravan"], ["HorseBoxSpot", "RaceHorsebox", "race_horsebox"]]

## What each light is made of. A colour is what the eye sees; how strong it is stands beside it.
## sun: from where (degrees from north by east, height), colour, energy.  sky: high, low.  ground: what the open sky gives, what comes from below.
const LOOKS: Dictionary[String, Dictionary] = {
	"fog": {
		"sun_east": 112.0, "sun_high": 22.0, "sun_colour": Color("ffe9cf"), "sun": 0.16, "sun_soft": 6.0, "sun_round": 0.0, "shine": Color(0.10, 0.095, 0.085),
		"sky_high": Color(0.50, 0.545, 0.585), "sky_low": Color(0.56, 0.585, 0.60), "cloud": 0.0,
		"sky_light": Color(0.50, 0.53, 0.56), "from_below": Color(0.20, 0.19, 0.17), "sheen": Color(0.50, 0.53, 0.55),
		"fog": 0.0300, "fog_colour": Color(0.545, 0.575, 0.595), "fog_sun": 0.12, "fog_sky": 1.0, "low_fog": 0.0,
		"wet": 1.0, "wind": 0.05, "through": 0.0, "exposure": 1.02, "ambient": 0.92, "low_ambient": Color(0.48, 0.515, 0.55), "hut": 0.42, "hut_lamp": 1.0,
	},
	"day": {
		"sun_east": 138.0, "sun_high": 35.0, "sun_colour": Color("fff0d8"), "sun": 2.15, "sun_soft": 0.5, "sun_round": 1.0, "shine": Color(1.0, 0.86, 0.66),
		"sky_high": Color(0.110, 0.235, 0.520), "sky_low": Color(0.52, 0.64, 0.76), "cloud": 0.55,
		"sky_light": Color(0.250, 0.315, 0.405), "from_below": Color(0.165, 0.135, 0.095), "sheen": Color(0.50, 0.60, 0.70),
		"fog": 0.0011, "fog_colour": Color(0.50, 0.60, 0.70), "fog_sun": 0.10, "fog_sky": 0.0, "low_fog": 0.0,
		"wet": 0.72, "wind": 0.45, "through": 0.35, "exposure": 1.10, "ambient": 0.80, "low_ambient": Color(0.30, 0.355, 0.43), "hut": 0.52, "hut_lamp": 0.55,
	},
	"evening": {
		"sun_east": 268.0, "sun_high": 10.0, "sun_colour": Color("ffb676"), "sun": 1.60, "sun_soft": 0.6, "sun_round": 0.9, "shine": Color(1.0, 0.60, 0.27),
		"sky_high": Color(0.085, 0.165, 0.350), "sky_low": Color(0.60, 0.50, 0.42), "cloud": 0.75,
		"sky_light": Color(0.150, 0.180, 0.250), "from_below": Color(0.105, 0.078, 0.052), "sheen": Color(0.56, 0.44, 0.34),
		"fog": 0.0024, "fog_colour": Color(0.50, 0.42, 0.37), "fog_sun": 0.35, "fog_sky": 0.0, "low_fog": 0.0,
		"wet": 0.50, "wind": 0.16, "through": 0.55, "exposure": 1.10, "ambient": 0.80, "low_ambient": Color(0.20, 0.215, 0.265), "hut": 0.30, "hut_lamp": 1.0,
	},
}

## Which of the three it is, or is on its way to. Setting it changes it at once.
@export_enum("fog", "day", "evening") var light: String = "fog":
	set(which):
		set_light(which)
	get:
		return _light

@export var environment: Environment
## Made by the builder, as its metas: "plan" {"trees", "small", "kinds", "bits", "underfoot", "floors", "pipe"}, "heights" (an Image), "from" and "step".
@export var ground_data: Resource

var plan: Dictionary = {}
var heights_from: Vector2 = Vector2.ZERO
var heights_step: float = 0.25

var _light: String = "fog"
var _now: Dictionary = {}
var _way: Tween
var _high: PackedFloat32Array
var _wide: int = 0
var _deep: int = 0
var _of_the_place: Array[ShaderMaterial] = []        # what takes its light from here, one copy of each for this room
var _sky: ShaderMaterial
var _sun: DirectionalLight3D
var _hut_lamp: Light3D
var _hut_air: ReflectionProbe
var _airs: Array = []                                # the air in the caravan and the horse box, until somebody takes them away
var _hut_day: Array[Light3D] = []                    # what comes in through the hut's windows and door
var _hut_day_full: Array[float] = []
var _hut_lamp_full: float = 0.0
var _angle: float = 0.0
var _door_move: Tween
var _open: bool = false
var _racing: bool = false
var _broken: bool = false
var _path: Curve3D


func _ready() -> void:
	_read_heights()
	_path = (get_node("TrackPath") as Path3D).curve
	_sun = get_node("Lights/Sun") as DirectionalLight3D
	_hut_lamp = get_node_or_null("Lights/HutLamp") as Light3D
	_hut_air = get_node_or_null("Lights/HutAir") as ReflectionProbe
	if _hut_lamp != null:
		_hut_lamp_full = _hut_lamp.light_energy
	for node: Node in get_node("Lights").get_children():
		if str(node.name).begins_with("HutDay"):
			_hut_day.append(node as Light3D)
			_hut_day_full.append((node as Light3D).light_energy)
	for entry: Array in STEPPED_INTO:
		var air: Node = get_node_or_null("Places/%s/Model/Air" % entry[0])
		if air != null:
			_airs.append(air)
	_sky = environment.sky.sky_material as ShaderMaterial
	_own_materials()
	_plant()
	_show_rope()
	_show(LOOKS[_light])


# ---------------------------------------------------------------------------
# The light

## Goes over to a light in so many seconds. With none it is there at once.
func set_light(which: String, seconds: float = 0.0) -> void:
	if not LIGHTS.has(which):
		push_warning("There is no light called " + which)
		return
	_light = which
	if _way != null:
		_way.kill()
		_way = null
	if not is_node_ready():
		return
	if seconds <= 0.0:
		_show(LOOKS[which])
		light_changed.emit(which)
		return
	var from: Dictionary = _now.duplicate()
	_way = create_tween()
	_way.tween_method(func(t: float) -> void: _show(_between(from, LOOKS[which], t)), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_way.tween_callback(func() -> void:
		_way = null
		light_changed.emit(which))


func is_light_moving() -> bool:
	return _way != null


func _between(from: Dictionary, to: Dictionary, t: float) -> Dictionary:
	var out: Dictionary = {}
	for key: String in to:
		if from[key] is Color:
			out[key] = (from[key] as Color).lerp(to[key] as Color, t)
		elif key == "fog" and float(from[key]) > 0.0:
			# Fog thins by halves: from thick to thin takes as long as from thin to gone.
			out[key] = float(from[key]) * pow(float(to[key]) / float(from[key]), t)
		else:
			out[key] = lerpf(float(from[key]), float(to[key]), t)
	return out


func _show(look: Dictionary) -> void:
	_now = look
	var east: float = deg_to_rad(float(look["sun_east"]))
	var high: float = deg_to_rad(float(look["sun_high"]))
	var way := Vector3(sin(east) * cos(high), sin(high), -cos(east) * cos(high))
	_sun.look_at_from_position(way * 50.0, Vector3.ZERO, Vector3.UP)
	_sun.light_color = look["sun_colour"]
	_sun.light_energy = look["sun"]
	_sun.light_angular_distance = look["sun_soft"]
	# In fog nothing throws a shadow that anybody could see.
	_sun.shadow_enabled = float(look["sun"]) > 0.3
	_sun.shadow_opacity = smoothstep(0.3, 0.7, float(look["sun"]))
	for material: ShaderMaterial in _of_the_place + ([_sky] as Array[ShaderMaterial]):
		material.set_shader_parameter("sky_light", _vector(look["sky_light"]))
		material.set_shader_parameter("from_below", _vector(look["from_below"]))
		material.set_shader_parameter("sheen", _vector(look["sheen"]))
		material.set_shader_parameter("wet", look["wet"])
		material.set_shader_parameter("wind", look["wind"])
		material.set_shader_parameter("through", look["through"])
		material.set_shader_parameter("sky_high", _vector(look["sky_high"]))
		material.set_shader_parameter("sky_low", _vector(look["sky_low"]))
		material.set_shader_parameter("sun_way", way)
		material.set_shader_parameter("sun_shine", _vector(look["shine"]))
		material.set_shader_parameter("sun_round", look["sun_round"])
		material.set_shader_parameter("cloud", look["cloud"])
		material.set_shader_parameter("wood", _vector(look["sky_light"]) * Vector3(0.075, 0.085, 0.060))
		material.set_shader_parameter("light", (look["sky_light"] as Color).g + float(look["sun"]) * 0.55 * sin(high))
	environment.fog_density = look["fog"]
	environment.fog_light_color = look["fog_colour"]
	environment.fog_sun_scatter = look["fog_sun"]
	environment.fog_sky_affect = look["fog_sky"]
	environment.tonemap_exposure = look["exposure"]
	if _hut_air != null:
		_hut_air.ambient_color_energy = look["hut"]
	for air: Variant in _airs:
		if is_instance_valid(air):
			(air as ReflectionProbe).ambient_color_energy = float(look["hut"]) * float((air as ReflectionProbe).get_meta("share"))
	if _hut_lamp != null:
		_hut_lamp.light_energy = _hut_lamp_full * float(look["hut_lamp"])
	for i: int in _hut_day.size():
		_hut_day[i].light_color = (look["sky_light"] as Color).lerp(Color("fff4e2"), 0.80)
		_hut_day[i].light_energy = _hut_day_full[i] * (look["sky_light"] as Color).g * 2.0


static func _vector(colour: Color) -> Vector3:
	return Vector3(colour.r, colour.g, colour.b)


func _process(_delta: float) -> void:
	# The levels of graphics are made for rooms. Outdoors the open sky gives what bounced light gives indoors, and the fog is the place's own.
	if environment.sdfgi_enabled:
		environment.sdfgi_enabled = false
	if environment.volumetric_fog_enabled:
		environment.volumetric_fog_enabled = false
	if _now.is_empty():
		return
	if environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR:
		environment.ambient_light_color = _now["low_ambient"]
		environment.ambient_light_energy = 1.0
	else:
		environment.ambient_light_energy = _now["ambient"]


# ---------------------------------------------------------------------------
# The ground

## How high the ground is at a place in the room, without what stands on it.
func height_at(x: float, z: float) -> float:
	if _high.is_empty():
		_read_heights()
	var i: float = clampf((x - heights_from.x) / heights_step, 0.0, _wide - 1.001)
	var j: float = clampf((z - heights_from.y) / heights_step, 0.0, _deep - 1.001)
	var a: int = int(j) * _wide + int(i)
	var u: float = i - int(i)
	var v: float = j - int(j)
	return lerpf(lerpf(_high[a], _high[a + 1], u), lerpf(_high[a + _wide], _high[a + _wide + 1], u), v)


## Which way the ground looks there.
func normal_at(x: float, z: float, reach: float = 0.3) -> Vector3:
	return Vector3(height_at(x - reach, z) - height_at(x + reach, z), 2.0 * reach, height_at(x, z - reach) - height_at(x, z + reach)).normalized()


## The same with the floors one steps up on, for whoever walks: player.ground. The hut and its step, the caravan, the horse box and its ramp.
func floor_at(feet: Vector3) -> float:
	var floors: Array = plan.get("floors", [])
	for entry: Array in floors:
		if (entry[0] as Rect2).has_point(Vector2(feet.x, feet.z)):
			return float(entry[1])
	var ground: float = height_at(feet.x, feet.z)
	return RaceThings.floor_over(_stepped_into(), feet, ground) if is_inside_tree() else ground


## [node, model] for each thing with a floor that still stands where the builder put it.
func _stepped_into() -> Array:
	var out: Array = []
	for entry: Array in STEPPED_INTO:
		var thing := get_node_or_null("Places/%s/Model/%s" % [entry[0], entry[1]]) as Node3D
		if thing != null:
			out.append([thing, entry[2]])
	return out


## What is under a foot there: "gravel", "mud", "straw", "wood" (the forest's floor), "puddle", "snow" or "floor" (in the hut).
func underfoot_at(x: float, z: float) -> String:
	var floors: Array = plan.get("floors", [])
	for entry: Array in floors:
		if (entry[0] as Rect2).has_point(Vector2(x, z)):
			return "floor"
	var map: Dictionary = plan["underfoot"]
	var rows: PackedStringArray = map["rows"]
	var j: int = clampi(floori(z - float((map["from"] as Array)[1])), 0, rows.size() - 1)
	var i: int = clampi(floori(x - float((map["from"] as Array)[0])), 0, rows[j].length() - 1)
	match rows[j][i]:
		"m": return "mud"
		"s": return "straw"
		"w": return "wood"
		"p": return "puddle"
		"o": return "snow"
	return "gravel"


## Where something that stands on the ground stands, turned so many degrees, leaning as the ground does.
func stand_at(x: float, z: float, turn: float, reach: float = 0.8) -> Transform3D:
	var up: Vector3 = normal_at(x, z, reach)
	var ahead: Vector3 = Basis(Vector3.UP, deg_to_rad(turn)).z
	var side: Vector3 = up.cross(ahead).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), Vector3(x, height_at(x, z), z))


func _read_heights() -> void:
	if ground_data == null or not _high.is_empty():
		return
	plan = ground_data.get_meta("plan")
	heights_from = ground_data.get_meta("from")
	heights_step = ground_data.get_meta("step")
	var full: Image = (ground_data.get_meta("heights") as Image).duplicate() as Image
	_wide = full.get_width()
	_deep = full.get_height()
	full.convert(Image.FORMAT_RF)
	_high = full.get_data().to_float32_array()


# ---------------------------------------------------------------------------
# The track

## How long one round is, in metres.
func round_length() -> float:
	return _path.get_baked_length()


## A car's place so many metres past the finish line and so far to the right of the middle. Its +Z is the way it drives, and it lies as the ground does.
func track_at(metres: float, right: float = 0.0) -> Transform3D:
	var at: float = fposmod(metres, round_length())
	var here: Vector3 = _path.sample_baked(at, true)
	var ahead: Vector3 = _path.sample_baked(fposmod(at + 0.8, round_length()), true) - _path.sample_baked(fposmod(at - 0.8, round_length()), true)
	ahead.y = 0.0
	ahead = ahead.normalized()
	here += ahead.cross(Vector3.UP) * right
	return stand_at(here.x, here.z, rad_to_deg(atan2(ahead.x, ahead.z)), 0.9)


## How far from the middle of the track a place is. Under 5 metres somebody is on it.
func from_track(at: Vector3) -> float:
	var flat: Vector3 = _path.get_closest_point(at)
	return Vector2(flat.x - at.x, flat.z - at.z).length()


## While they race there is a rope over the way in. Before and after anybody may walk on the track.
func set_racing(racing: bool) -> void:
	if _racing == racing:
		return
	_racing = racing
	if is_node_ready():
		_show_rope()
	racing_changed.emit(racing)


func is_racing() -> bool:
	return _racing


## In the final a car goes through the rope between the third corner and the way in. After that one can walk there.
func break_rope(broken: bool = true) -> void:
	_broken = broken
	if is_node_ready():
		_show_rope()


func is_rope_broken() -> bool:
	return _broken


func _show_rope() -> void:
	var fence: Node3D = get_node("Fence") as Node3D
	for entry: Array in [["GateRope", _racing], ["GateRopeDown", not _racing], ["RopeCorner", not _broken], ["RopeTorn", _broken]]:
		(fence.find_child(entry[0] as String, true, false) as Node3D).visible = entry[1]
	(get_node("Solid/Gate") as CollisionShape3D).set_deferred("disabled", not _racing)
	(get_node("Solid/CornerRope") as CollisionShape3D).set_deferred("disabled", _broken)


## A named place: where something of artist 2 stands, somebody stands, or a cable goes. See tools/godot/build_track.gd.
func spot(which: String) -> Marker3D:
	return get_node_or_null("Places/" + which) as Marker3D


# ---------------------------------------------------------------------------
# The hut's door

func is_door_open(which: String = "hut") -> bool:
	return which == "hut" and _open


func set_door(which: String, open: bool, at_once: bool = false) -> void:
	if which != "hut" or (_open == open and not at_once):
		return
	_open = open
	if _door_move != null:
		_door_move.kill()
	var wanted: float = DOOR_OPEN if open else 0.0
	if at_once or not is_inside_tree():
		_turn(wanted)
		return
	door_moved.emit(which, open)
	_door_move = create_tween()
	_door_move.tween_method(_turn, _angle, wanted, DOOR_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _turn(angle: float) -> void:
	_angle = angle
	var leaf: Node3D = get_node_or_null("Doors/hut") as Node3D
	if leaf == null:
		return
	var shut: Transform3D = leaf.get_meta("shut")
	leaf.transform = shut * Transform3D(Basis(Vector3.UP, deg_to_rad(angle)), Vector3.ZERO)
	var solid: CollisionShape3D = get_node_or_null("Solid/Door_hut") as CollisionShape3D
	if solid != null:
		solid.transform = leaf.transform * (leaf.get_meta("middle") as Transform3D)


# ---------------------------------------------------------------------------
# What there are many of

## What takes its light from here gets one copy for this room, so that nothing of it stays in the files that the garage uses too.
func _own_materials() -> void:
	var copies: Dictionary[Material, ShaderMaterial] = {}
	var pipe: Array = plan.get("pipe", [])
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface: int in part.mesh.get_surface_count() if part.mesh != null else 0:
			var material: ShaderMaterial = part.get_active_material(surface) as ShaderMaterial
			if material == null or not material.resource_path.get_file().begins_with("Track") or material.resource_path.get_file() in ["TrackHut.tres", "TrackHutDoor.tres", "TrackPane.tres"]:
				continue
			part.set_surface_override_material(surface, _copy_of(material, copies))
	for kind: String in ["TrackWood", "TrackTyre"]:
		_copy_of(load("res://game/materials/%s.tres" % kind) as ShaderMaterial, copies)
	for material: Material in copies:
		var own: ShaderMaterial = copies[material]
		_of_the_place.append(own)
		if material.resource_path.ends_with("TrackDitch.tres") and pipe.size() == 2:
			own.set_shader_parameter("pipe_a", pipe[0])
			own.set_shader_parameter("pipe_b", pipe[1])
	set_meta("own_wood", copies[load("res://game/materials/TrackWood.tres") as Material])
	set_meta("own_tyre", copies[load("res://game/materials/TrackTyre.tres") as Material])


func _copy_of(material: ShaderMaterial, copies: Dictionary[Material, ShaderMaterial]) -> ShaderMaterial:
	if not copies.has(material):
		copies[material] = material.duplicate() as ShaderMaterial
	return copies[material]


## Trees and small things, in squares, so that what is behind one is not drawn. They are filled in here: a scene that is built without a screen keeps none of it.
func _plant() -> void:
	var shapes: Dictionary[String, Mesh] = {}
	for file: String in ["track_woods", "track_bits"]:
		var model: Node = (load("res://assets/models/%s.glb" % file) as PackedScene).instantiate()
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			shapes[str(node.name)] = (node as MeshInstance3D).mesh
		model.free()
	var woods: Node3D = get_node("Woods") as Node3D
	_scatter(woods, plan["trees"], plan["kinds"], shapes, 46.0, 0.0)
	_scatter(get_node("Small") as Node3D, plan["small"], plan["bits"], shapes, 23.0, 44.0)
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = shapes["Far"]
	far.material_override = get_meta("own_wood")
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	woods.add_child(far)


func _scatter(parent: Node3D, rows: Array, kinds: Array, shapes: Dictionary[String, Mesh], square: float, straws_until: float) -> void:
	var heaps: Dictionary[String, Array] = {}
	for row: Array in rows:
		var key: String = "%s_%d_%d" % [kinds[int(row[0])], floori(float(row[1]) / square), floori(float(row[3]) / square)]
		if not heaps.has(key):
			heaps[key] = []
		heaps[key].append(row)
	for key: String in heaps:
		var kind: String = key.get_slice("_", 0)
		var here: Array = heaps[key]
		var middle := Vector3.ZERO
		for row: Array in here:
			middle += Vector3(float(row[1]), float(row[2]), float(row[3])) / here.size()
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = shapes[kind]
		many.instance_count = here.size()
		for i: int in here.size():
			var row: Array = here[i]
			var turn := Basis(Vector3.UP, deg_to_rad(float(row[4])))
			if row.size() > 7:
				turn = turn * Basis(Vector3.RIGHT, deg_to_rad(float(row[7])))
			many.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * float(row[5])), Vector3(float(row[1]), float(row[2]), float(row[3])) - middle))
			many.set_instance_custom_data(i, Color(float(row[6]), 0, 0, 0))
		var drawn := MultiMeshInstance3D.new()
		drawn.name = key
		drawn.multimesh = many
		drawn.position = middle
		drawn.material_override = get_meta("own_tyre") if kind.begins_with("Tyre") else get_meta("own_wood")
		if kind.begins_with("Straw") or kind == "Heather":
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			drawn.visibility_range_end = straws_until
			drawn.visibility_range_end_margin = 4.0
		elif kind.begins_with("Far") or (kind.begins_with("Stone") and middle.z < -20.0):
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(drawn)
