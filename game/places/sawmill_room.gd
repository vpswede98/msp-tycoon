class_name SawmillRoom
extends Node3D
## The sawmill's office, the saw house's door and the post half way: the light outside by the
## calendar, the sawdust on everything, the door, and what the saw does to a hut beside it.
## It shows what it is told and decides nothing.
##
## Built by tools/godot/build_sawmill.gd. Its light is `environment`: put that on the camera.

signal strips_moved             ## somebody goes through the curtain of plastic strips, for the sound
signal door_moved(which: String, open: bool)  ## when the door begins to move, for the sound

const DOOR_OPEN := -96.0
const DOOR_STICKS := -3.0       ## it gives this much, and then it wants a shoulder
const DOOR_SECONDS := 1.05
const SOFT_WITHIN := 1.9        ## metres from the lamp in the entrance: this near its shadow has all its softness
const HARD_FROM := 3.4          ## and from here on none
const FAR_BLUR := 4.5
const DOOR_LAYER := 1 << 15     ## what the light of the sky at the entrance door reaches
const SHED_LAYER := 1 << 13     ## what stands in the red shed, for the daylight in there
const SHED_SKY := 3.4            ## how strong the sky is in the doorway
const SHED_GAPS := 1.25         ## and what comes back from the floor by the wall with the gaps
const SHED_AMBIENT := 0.62
## In November the eye has got used to the dark by the time one is there. Without this the shed is black, and the paths in the yard are not seen.
const DUSK_UNTIL := 0.30        ## of the summer light: from here on the evening needs no help
const DUSK_SKY := 1.6           ## how much more the last light of the sky gives when there is no sun at all
const GAPS_COLOUR := Color("ffdfb4")  ## of the sun on the floor, as tools/godot/build_sawmill.gd has it
const SHED_DUSK := 0.34         ## the least that is left in the shed of a summer evening's light
const SHED_DUSK_GAPS := 0.16    ## and of what comes in where the gaps are, from the snow
## The saw house is as dark in November, and what lies between its lamps is lost. In summer the light that bounces is enough.
const HALL_DUSK_UNTIL := 0.15
const HALL_DUSK := 0.16         ## less than what Low has by day, so that the lamps still make their pools of light
const HALL_PROBES: Array[String] = ["HallReflectionsWest", "HallReflectionsEast"]
const DOOR_SKY := 2.4            ## so that the leaf gets as much as the wall beside it, from where that light hangs
const FOG_INDOORS := 0.010
const FOG_OUTSIDE := 0.0012
## The haze of the evening. It belongs to the air and not to the things in it, so what is seen through a window or in
## at the big opening is as pale as the wall beside it. The yard is clear, and the far side of the wood is not.
const HAZE_FROM := 29.0
const HAZE_TO := 155.0
const HAZE_TO_WASHED := 230.0   ## after rain one sees further
const HAZE_CURVE := 1.05
const HAZE_MOST := 0.44
## What a room gets where it is too far off for bounced light to be worked out, instead of the open sky.
const FAR_ROOM := Color("a9987a")
const DUST_SHADER := "res://game/materials/shaders/sawmill_dust.gdshader"
## Nothing settles on these, or it is not seen: glass, lights, print, and the sawdust itself.
const NO_DUST: Array[String] = ["Pane", "Glow", "Curtain", "Drifts", "HallShell", "Calendar", "Leaf", "ShedShell", "OldMark", "Screen", "Led_", "Act_", "Grains"]
## How much lies in each room.
const DUST_AMOUNT: Dictionary[String, float] = {"Office": 0.84, "Room": 0.7, "Entrance": 0.75, "SawHouse": 1.0, "Hall": 0.85, "Shed": 0.30, "HalfWay": 0.35, "Line": 0.12, "Brought": 0.0, "Lights": 0.6}
## What each room gives back where bounced light is not worked out (Low).
const LOW_AMBIENT: Dictionary[String, Array] = {
	"OfficeReflections": [Color("d8c9a2"), 0.34], "EntranceReflections": [Color("cdb98f"), 0.22], "SawReflections": [Color("c2a878"), 0.24],
	"ShedReflections": [Color("a9987a"), 0.13],
	"HallReflectionsWest": [Color("a9987a"), 0.20], "HallReflectionsEast": [Color("a9987a"), 0.20],
}
const WET_SHADER := "res://game/materials/shaders/outside_wet.gdshader"
const SKY_SHADER := "res://game/materials/shaders/storm_sky.gdshader"
const NEIGHBOUR_LAMP := 2.6     ## behind the panes on the other side of the road
const SHED_ROLLS := 1.73         ## the shed's door, from where the last one left it until it meets the stop, metres
const SHED_GIVES := 0.06        ## so far it goes before the wheels have made up their mind
const SHED_SECONDS := 1.55
const SAG := 0.16               ## how much the lamps lose when the big motor takes hold

## The curtain between the hall and the little room: a strip hangs aside for whoever stands in it, and slaps back.
const STRIP_REACH := 0.36       ## how far to each side of the body's middle strips are moved
const STRIP_DEPTH := 0.62       ## how far before and behind it
const STRIP_STIFF := 44.0
const STRIP_DAMPING := 2.6

@export var environment: Environment

var _door: Node3D
var _door_solid: CollisionShape3D
var _floors: Array = []
var _ground: Dictionary = {}
var _door_is_open: bool = false
var _door_tween: Tween
var _low: bool = false
var _amount: float = -1.0       # of the summer light, 0 to 1
var _lies: Vector3 = Vector3.ZERO  # what is on the ground: see SeasonLight.ground_for()
var _day: int = 0
var _day_tween: Tween
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _yard: Array[ShaderMaterial] = []
var _bounce: StandardMaterial3D
var _probes: Dictionary[String, ReflectionProbe] = {}
var _lamps: Dictionary[Light3D, float] = {}
var _glow: Array[StandardMaterial3D] = []
var _glow_energy: Array[float] = []
var _trickle: GPUParticles3D
var _sky_light := Vector3.ONE     # what the open sky gives, as the yard's materials have it
var _wet: float = 0.0           # how wet the yard is, 0 to 1
var _dry_shader: Shader
var _storm_sky: ShaderMaterial
var _neighbour: bool = true     # there is power on the other side of the road
var _shed_door: Node3D
var _shed_solid: CollisionShape3D
var _shed_door_at := Vector3.ZERO
var _shed_solid_at := Vector3.ZERO
var _shed_is_open: bool = false
var _shed_tween: Tween
var _shed_lamp: bool = false
var _shed_glow: StandardMaterial3D
var _shed_ambient: float = 1.0
var _load: float = 0.0
var _entrance: OmniLight3D
var _entrance_size: float = 0.0
var _entrance_blur: float = 1.0
var _load_wanted: float = 0.0


var _strips: Array[MeshInstance3D] = []
var _strip_x: PackedFloat32Array = []
var _strip_push: PackedFloat32Array = []
var _strip_speed: PackedFloat32Array = []
var _strip_z: float = 0.0
var _in_strips: float = 0.0     # which way whoever is in the curtain is going: 1 toward the hall, -1 out of it, 0 nobody
var _strips_still: bool = true


func _ready() -> void:
	_door = get_node("Room/EntranceDoor") as Node3D
	_door_solid = get_node("Solid/EntranceDoor") as CollisionShape3D
	_turn_door(0.0)
	_floors = get_meta("floors", []) as Array
	_ground = get_meta("ground", {}) as Dictionary
	for probe_name: String in LOW_AMBIENT:
		_probes[probe_name] = get_node("Lights/" + probe_name) as ReflectionProbe
	_trickle = get_node("Lights/Trickle") as GPUParticles3D
	_find_lamps()
	_find_outside()
	_find_strips()
	_find_hall()
	_find_shed()
	_lay_dust()
	if _amount < 0.0:
		set_day(110)


# ---------------------------------------------------------------------------
# The ground, and whether one is out in the open

## How high the feet are at this place: on a floor, a step, or the rutted ground.
func floor_at(feet: Vector3) -> float:
	var at := Vector2(feet.x, feet.z)
	for flat: Array in _floors:
		if (flat[0] as Rect2).has_point(at):
			return float(flat[1])
	if _ground.is_empty():
		return 0.0
	var wide: int = _ground["wide"]
	var heights: PackedFloat32Array = _ground["heights"]
	var on: Vector2 = (at - (_ground["from"] as Vector2)) / float(_ground["step"])
	on = on.clamp(Vector2.ZERO, Vector2(wide - 1.001, int(_ground["deep"]) - 1.001))
	var i: int = int(on.x)
	var j: int = int(on.y)
	var left: float = lerpf(heights[j * wide + i], heights[(j + 1) * wide + i], on.y - j)
	var right: float = lerpf(heights[j * wide + i + 1], heights[(j + 1) * wide + i + 1], on.y - j)
	return lerpf(left, right, on.x - i)


## 0 in the hut or the saw house, 1 out in the yard. The dust that hangs in the air is thickest indoors.
func set_open(open: float) -> void:
	environment.volumetric_fog_density = lerpf(FOG_INDOORS, FOG_OUTSIDE, open)


# ---------------------------------------------------------------------------
# The door. It hangs a little, and the bottom rubs: it goes a hand's breadth, stops, and then gives.
# It is only in the way when it is shut. While it moves, whoever stands behind it has to step back by himself.

func set_door(open: bool, at_once: bool = false) -> void:
	if _door_is_open == open and not at_once:
		return
	_door_is_open = open
	if _door_tween != null:
		_door_tween.kill()
	_door_solid.set_deferred("disabled", true)
	if at_once or not is_inside_tree():
		_turn_door(DOOR_OPEN if open else 0.0)
		_door_solid.set_deferred("disabled", open)
		return
	door_moved.emit("entrance", open)
	_door_tween = create_tween()
	if open:
		_door_tween.tween_method(_turn_door, _door_angle(), DOOR_STICKS, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_door_tween.tween_interval(0.20)
		_door_tween.tween_method(_turn_door, DOOR_STICKS, DOOR_OPEN, DOOR_SECONDS).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	else:
		_door_tween.tween_method(_turn_door, _door_angle(), DOOR_STICKS, DOOR_SECONDS * 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_door_tween.tween_method(_turn_door, DOOR_STICKS, 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_door_tween.tween_callback(func() -> void: _door_solid.disabled = false)


func is_door_open() -> bool:
	return _door_is_open


## Somebody here would have the door in the face when it swings, or stand where it shuts. It opens inward: whoever stands
## outside is only in the way of a door that is to be shut.
func is_in_the_doors_way(feet: Vector3) -> bool:
	var from: Vector3 = feet - _door.global_position
	if not _door_is_open and from.z > 0.0:
		return false
	return absf(from.x - 0.435) < 0.75 and from.z > -1.12 and from.z < 0.46


func _door_angle() -> float:
	return -_door.rotation_degrees.y


func _turn_door(angle: float) -> void:
	_door.rotation_degrees.y = -angle
	_door_solid.transform = _door.transform * Transform3D(Basis.IDENTITY, Vector3(0.435, 1.0, 0.075))


# ---------------------------------------------------------------------------
# The curtain of strips, and the hall behind it

func _find_strips() -> void:
	var curtain: Node3D = get_node("SawHouse/StripCurtain") as Node3D
	_strip_z = curtain.global_position.z
	for node: Node in curtain.find_children("Curtain*", "MeshInstance3D", true, false):
		var strip := node as MeshInstance3D
		_strips.append(strip)
		_strip_x.append((strip.global_transform * strip.get_aabb().get_center()).x)
		_strip_push.append(0.0)
		_strip_speed.append(0.0)
		strip.set_instance_shader_parameter("middle", strip.get_aabb().get_center().x)
		strip.extra_cull_margin = 1.0
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Where the player's feet are, every frame. The strips give way to the body, and hang on to it a little.
func brush(feet: Vector3, delta: float) -> void:
	var away: float = feet.z - _strip_z
	var is_in: bool = absf(away) < STRIP_DEPTH and absf(feet.x - 35.95) < 1.0
	if not is_in:
		_in_strips = 0.0
		if _strips_still:
			return
	elif _in_strips == 0.0:
		_in_strips = 1.0 if away > 0.0 else -1.0
	var moving: bool = false
	for i: int in _strips.size():
		var beside: float = absf(feet.x - _strip_x[i])
		var held: bool = false
		if is_in and beside < STRIP_REACH:
			# The body's front pushes the strip before it, until it slips off to the side behind the back.
			var front: float = -away * _in_strips + 0.30
			if front > 0.0 and front < STRIP_DEPTH + 0.24:
				var wanted: float = minf(front * 1.75, 1.15) * _in_strips * (1.0 - 0.45 * beside / STRIP_REACH)
				if wanted * _in_strips > _strip_push[i] * _in_strips:
					if _strip_push[i] * _in_strips < 0.04 and wanted * _in_strips >= 0.04 and _strips_still:
						strips_moved.emit()
						_strips_still = false
					_strip_push[i] = move_toward(_strip_push[i], wanted, delta * 6.0)
					_strip_speed[i] = 0.0
					held = true
		if not held:
			_strip_speed[i] += (-STRIP_STIFF * _strip_push[i] - STRIP_DAMPING * _strip_speed[i]) * delta
			_strip_push[i] += _strip_speed[i] * delta
		if absf(_strip_push[i]) > 0.003 or absf(_strip_speed[i]) > 0.02:
			moving = true
		else:
			_strip_push[i] = 0.0
			_strip_speed[i] = 0.0
		_strips[i].set_instance_shader_parameter("push", _strip_push[i])
		_strips[i].set_instance_shader_parameter("aside", 0.18 * absf(_strip_push[i]) * signf(_strip_x[i] - feet.x))
	if not moving:
		_strips_still = true


## Its beams and boards take part in the bounced light. What stands in there does not.
func _find_hall() -> void:
	for node: Node in get_node("Hall").find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var is_house: bool = mesh.get_parent().name == "HallShell" or mesh.name.begins_with("SawmillHallShell")
		if not is_house:
			mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if mesh.name.contains("Pane") or mesh.name.contains("Drifts"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------------------
# The shed. Its door is never quite shut, because of the cat. It hangs outside in a rail, and rolls the way one shoves something heavy: it gives
# a little, thinks, rolls, hits the stop and comes back a finger's breadth.

func _find_shed() -> void:
	_shed_door = get_node("Shed/Door") as Node3D
	_shed_solid = get_node("Solid/ShedDoor") as CollisionShape3D
	_shed_door_at = _shed_door.position
	_shed_solid_at = _shed_solid.position
	for node: Node in get_node("Shed").find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.layers |= SHED_LAYER
		if mesh.get_parent().name != "ShedShell" and not mesh.name.begins_with("SawmillShedShell"):
			mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if mesh.name.contains("Glass"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_shed_lamp(false, true)


func set_shed_door(open: bool, at_once: bool = false) -> void:
	if _shed_is_open == open and not at_once:
		return
	_shed_is_open = open
	if _shed_tween != null:
		_shed_tween.kill()
	var to: float = SHED_ROLLS if open else 0.0
	if at_once or not is_inside_tree():
		_roll_shed_door(to)
		return
	door_moved.emit("shed", open)
	var from: float = _shed_door.position.x - _shed_door_at.x
	var way: float = signf(to - from)
	_shed_tween = create_tween()
	_shed_tween.tween_method(_roll_shed_door, from, from + way * SHED_GIVES, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shed_tween.tween_interval(0.18 if open else 0.04)
	_shed_tween.tween_method(_roll_shed_door, from + way * SHED_GIVES, to, SHED_SECONDS if open else SHED_SECONDS - 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT if open else Tween.EASE_IN)
	_shed_tween.tween_method(_roll_shed_door, to, to - way * 0.022, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shed_tween.tween_method(_roll_shed_door, to - way * 0.022, to, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func is_shed_door_open() -> bool:
	return _shed_is_open


## Somebody stands where it rolls now: in the doorway when it is pulled to, by the wall beside it when it is pushed aside.
func is_in_the_shed_doors_way(feet: Vector3) -> bool:
	if feet.z < -14.42 or feet.z > -13.52:
		return false
	var left: float = _shed_door_at.x if _shed_is_open else _shed_door_at.x + 2.80
	return feet.x > left - 0.36 and feet.x < left + SHED_ROLLS + 0.36


func _roll_shed_door(along: float) -> void:
	_shed_door.position.x = _shed_door_at.x + along
	_shed_solid.position.x = _shed_solid_at.x + along


## The one lamp in there. Nobody writes down whether it was left on.
func set_shed_lamp(on: bool, at_once: bool = false) -> void:
	_shed_lamp = on
	_show_lamps()
	var knob: Node3D = get_node("Shed/LampSwitch").find_child("Knob", true, false) as Node3D
	var to: float = 90.0 if on else 0.0
	if at_once:
		knob.rotation_degrees.z = to
		return
	create_tween().tween_property(knob, "rotation_degrees:z", to, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.06)


func is_shed_lamp_on() -> bool:
	return _shed_lamp


# ---------------------------------------------------------------------------
# What the player's work changes

## What the weighbridge shows, for example "18 460 kg".
func set_scale_display(text: String) -> void:
	(get_node("Office/Scale/ScaleText") as Label3D).text = text


## The cable over the yard at the post: whole, or cut with an end from each house.
func set_cut(cut: bool) -> void:
	(get_node("Line/Cut") as Node3D).visible = cut
	(get_node("HalfWay/PostBox/CutHere") as Interactable).enabled = not cut
	var loop: Node3D = find_child("PostLoop", true, false) as Node3D
	if loop != null:
		loop.visible = not cut


## The lead of the box that stands in the post box, "" when none does. Its own lead, because it goes with it.
func set_half_way(id: String) -> void:
	for pair: Array in [["m_half", "HalfSwitch"], ["m_new", "NewSwitch"], ["m_r5", "HalfRouter"]]:
		(get_node("HalfWay/%sPower" % str(pair[1])) as Node3D).visible = pair[0] == id


## How hard the saw works, 0 to 1. The hut has the same fuse box as the saw: the lamps sink when the
## motor takes hold, and it runs out of the hole in the wall.
func set_saw(load: float) -> void:
	_load_wanted = clampf(load, 0.0, 1.0)
	_trickle.emitting = _load_wanted > 0.45


# ---------------------------------------------------------------------------
# Lamps

func _find_lamps() -> void:
	_entrance = get_node("Lights/EntranceLight") as OmniLight3D
	_entrance_size = _entrance.light_size
	_entrance_blur = _entrance.shadow_blur
	for lamp_name: String in ["OfficeLight", "OfficeLightB", "EntranceLight", "SawLight", "HallLightSaw", "HallLightStacks", "HallLightEdger", "HallLightFiles", "HallLightSteps", "ShedLight"]:
		var light: Light3D = get_node("Lights/" + lamp_name) as Light3D
		_lamps[light] = light.light_energy
	for node: Node in get_node("Lights").find_children("*Glow*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var material: StandardMaterial3D = mesh.get_active_material(0).duplicate() as StandardMaterial3D
		mesh.material_override = material
		_glow.append(material)
		_glow_energy.append(material.emission_energy_multiplier)
		if mesh.name.contains("Bulb"):
			_shed_glow = material


func _show_lamps() -> void:
	var left: float = 1.0 - SAG * _load
	for light: Light3D in _lamps:
		light.light_energy = _lamps[light] * left
	for i: int in _glow.size():
		_glow[i].emission_energy_multiplier = _glow_energy[i] * left
	(get_node("Lights/ShedLight") as Light3D).visible = _shed_lamp
	(get_node("Lights/ShedLampBack") as Light3D).visible = _shed_lamp
	if _shed_glow != null and not _shed_lamp:
		_shed_glow.emission_energy_multiplier = 0.0


# ---------------------------------------------------------------------------
# Sawdust: one thin layer drawn over everything that looks up. New things that are carried in have
# none, and that is right.

func _lay_dust() -> void:
	if not ResourceLoader.exists(DUST_SHADER):
		return
	for group: String in DUST_AMOUNT:
		var top: Node = get_node_or_null(group)
		if top == null:
			continue
		var layer := ShaderMaterial.new()
		layer.shader = load(DUST_SHADER) as Shader
		layer.set_shader_parameter("amount", DUST_AMOUNT[group])
		var hands: PackedVector4Array = get_meta("hands", PackedVector4Array())
		layer.set_shader_parameter("hands", hands)
		layer.set_shader_parameter("hands_clean", get_meta("hands_clean", PackedFloat32Array()))
		layer.set_shader_parameter("hand_count", hands.size())
		for node: Node in top.find_children("*", "MeshInstance3D", true, false):
			if group == "Room" and node.get_parent() == top:
				continue  # walls, floor and ceiling have their own
			if not _stays_clean(node, top):
				(node as MeshInstance3D).material_overlay = layer


func _stays_clean(node: Node, top: Node) -> bool:
	var up: Node = node
	while up != null and up != top:
		for word: String in NO_DUST:
			if str(up.name).contains(word):
				return true
		up = up.get_parent()
	return false


# ---------------------------------------------------------------------------
# Outside, by the calendar

func _find_outside() -> void:
	_sky = environment.sky.sky_material as ProceduralSkyMaterial
	_sun = get_node("Outside/EveningSun") as DirectionalLight3D
	var ground: MeshInstance3D = get_node("Outside/Bounce") as MeshInstance3D
	_bounce = ground.material_override.duplicate() as StandardMaterial3D
	ground.material_override = _bounce
	var parts: Array[Node] = []
	for model: String in ["Outside/Yard", "Outside/Fence", "Outside/Ladders", "Shed/Door/Leaf"]:
		if has_node(model):
			parts.append_array(get_node(model).find_children("*", "MeshInstance3D", true, false))
	var own: Dictionary[Material, ShaderMaterial] = {}
	for part: Node in parts:
		var mesh := part as MeshInstance3D
		var from: Material = mesh.get_active_material(0)
		if not (from is ShaderMaterial):
			continue
		if not own.has(from):
			own[from] = from.duplicate() as ShaderMaterial
			_yard.append(own[from])
		mesh.material_override = own[from]
	for part: Node in find_child("EntranceDoor", true, false).find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).layers |= DOOR_LAYER
	# The tractor and the car have many colours, and the same light on all of them.
	for thing: String in ["Tractor", "Car"]:
		var body: Node = get_node_or_null("Outside/" + thing)
		if body == null:
			continue
		for part: Node in [body] + body.find_children("*", "MeshInstance3D", true, false):
			var mesh := part as MeshInstance3D
			if mesh == null:
				continue
			for surface: int in mesh.mesh.get_surface_count():
				var paint: ShaderMaterial = mesh.mesh.surface_get_material(surface).duplicate() as ShaderMaterial
				mesh.set_surface_override_material(surface, paint)
				_yard.append(paint)


## The weather of the evening. `wet` is 1 when the thunder has just gone by and 0 on a dry day. `neighbour` is whether
## anything is lit in the house on the other side of the road.
func set_weather(wet: float, neighbour: bool) -> void:
	if is_equal_approx(wet, _wet) and neighbour == _neighbour:
		return
	_wet = wet
	_neighbour = neighbour
	var is_wet: bool = wet > 0.0
	if is_wet and _storm_sky == null:
		_storm_sky = ShaderMaterial.new()
		_storm_sky.shader = load(SKY_SHADER) as Shader
		_storm_sky.set_shader_parameter("flicker", 0.0)
	environment.sky.sky_material = _storm_sky if is_wet else _sky
	for material: ShaderMaterial in _yard:
		if material.shader.resource_path.ends_with("/outside.gdshader") and is_wet:
			_dry_shader = material.shader
			material.shader = load(WET_SHADER) as Shader
		elif material.shader.resource_path == WET_SHADER and not is_wet:
			material.shader = _dry_shader
	for drops: Node in get_node("Outside/Eaves").get_children():
		(drops as GPUParticles3D).emitting = is_wet
		(drops as GPUParticles3D).visible = is_wet
		(drops as GPUParticles3D).amount_ratio = clampf(wet, 0.15, 1.0)
	(get_node("Shed/ShedWet") as Node3D).visible = is_wet
	_show_day(_amount)
	_look_again()


## What the open sky gives, for what is carried through the yard.
func sky_light() -> Vector3:
	return _sky_light


func is_wet() -> bool:
	return _wet > 0.0


## Light in the clouds that have gone away. What is heard of it comes long after, and is not from here.
func flicker() -> void:
	if _storm_sky == null or not is_inside_tree():
		return
	var light: Tween = create_tween()
	for step: Array in [[0.55, 0.05], [0.10, 0.09], [0.38, 0.04], [0.0, 0.32]]:
		light.tween_property(_storm_sky, "shader_parameter/flicker", step[0] as float, step[1] as float)


## The light outside as it is in the evening of this day of the story, as in the garage.
func set_day(day: int, seconds: float = 0.0) -> void:
	_day = day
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


func _show_day(amount: float) -> void:
	_amount = amount
	if _sky == null:
		return
	var glow: float = clampf(1.0 - absf(amount - 0.3) / 0.3, 0.0, 1.0)
	var horizon: Color = SeasonLight.DARK_HORIZON.lerp(SeasonLight.BRIGHT_HORIZON, amount).lerp(SeasonLight.DUSK_HORIZON, glow * 0.45)
	_sky.sky_top_color = SeasonLight.DARK_TOP.lerp(SeasonLight.BRIGHT_TOP, amount)
	if _wet > 0.0:
		# There is cloud over most of it, so the light is greyer, and the air has been washed.
		horizon = _greyed(horizon, 0.62, 0.80)
		_sky.sky_top_color = _greyed(_sky.sky_top_color, 0.55, 0.66)
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon
	_sky.ground_bottom_color = SeasonLight.DARK_GROUND.lerp(SeasonLight.BRIGHT_GROUND, amount)
	environment.background_energy_multiplier = lerpf(1.0, 2.6, amount) * (1.0 - 0.22 * ceilf(_wet))
	# Nothing grows in the yard: under the snow it is bark and wheel tracks.
	_bounce.albedo_color = SeasonLight.SNOW.lerp(Color("7d6c50"), _lies.x)
	_sun.light_color = SeasonLight.DARK_SUN.lerp(Color("ffd9a6"), clampf(amount * 1.6, 0.0, 1.0))
	# After rain it comes in under the edge of the clouds: less of it, and yellower.
	_sun.light_energy = lerpf(0.05, 2.9, amount * amount) * (1.0 - 0.30 * ceilf(_wet))
	var evening: SpotLight3D = get_node_or_null("Lights/HallEvening") as SpotLight3D
	if evening != null:
		evening.light_color = _sun.light_color
		evening.light_energy = _sun.light_energy * 5.0
		evening.visible = _sun.light_energy > 0.25
	_sun.look_at_from_position(Vector3.ZERO, Vector3(lerpf(0.55, 0.24, amount), -lerpf(0.16, 0.42, amount), 1.0), Vector3.UP)
	var edge: Vector3 = SeasonLight._seen(horizon) * environment.background_energy_multiplier
	var above: Vector3 = SeasonLight._seen(_sky.sky_top_color) * environment.background_energy_multiplier
	# The sand gives back as much as the sky, so what is in the shade is not as blue as in the garden.
	var from_sky: Vector3 = (edge * 0.6 + above * 0.4) * lerpf(0.62, 0.42, amount)
	from_sky = from_sky.lerp(Vector3(1.10, 1.0, 0.84) * from_sky.dot(Vector3(0.3, 0.55, 0.15)), 0.55)
	from_sky *= lerpf(1.0, DUSK_SKY, _dusk(amount))
	_sky_light = from_sky
	_show_shed_day(from_sky, amount)
	var at_door := get_node_or_null("Outside/SkyAtDoor") as OmniLight3D
	if at_door != null:
		at_door.light_energy = maxf(from_sky.x, maxf(from_sky.y, from_sky.z)) * DOOR_SKY
		at_door.light_color = Color(from_sky.x, from_sky.y, from_sky.z) / maxf(maxf(from_sky.x, maxf(from_sky.y, from_sky.z)), 0.001)
	_show_haze(edge)
	var drop: Material = ((get_node("Outside/Eaves").get_child(0) as GPUParticles3D).draw_pass_1 as QuadMesh).material
	(drop as StandardMaterial3D).albedo_color = Color(from_sky.x, from_sky.y, from_sky.z, 0.30 / 0.9).linear_to_srgb() * Color(1, 1, 1, 0.9)
	for material: ShaderMaterial in _yard:
		# Under the cloud the light comes from everywhere, so the walls and the wood that the sun has left are not black.
		material.set_shader_parameter("sky_light", from_sky * (1.0 + 0.45 * ceilf(_wet)))
		material.set_shader_parameter("lift", 0.020)
		material.set_shader_parameter("haze", edge)
		material.set_shader_parameter("bounce", 0.9 * amount * (1.0 - 0.6 * _wet))
		material.set_shader_parameter("melt", _lies.y)
		material.set_shader_parameter("snow_colour", SeasonLight.SNOW.lerp(SeasonLight.THAW, _lies.x * 0.7))
		material.set_shader_parameter("green", _lies.z)
		material.set_shader_parameter("leaves", SeasonLight.leaves_for(_day))
		material.set_shader_parameter("autumn", SeasonLight.autumn_for(_day))
		material.set_shader_parameter("lamp", NEIGHBOUR_LAMP if _neighbour else 0.0)
		material.set_shader_parameter("wet", _wet)
		material.set_shader_parameter("haze_most", 0.0)  # the air has it here
		_paint_clouds(material, horizon, environment.background_energy_multiplier)
	if _storm_sky != null:
		_paint_clouds(_storm_sky, horizon, 1.0)
		_storm_sky.set_shader_parameter("below", SeasonLight._seen(_sky.ground_bottom_color))


## 1 when there is no sun at all, 0 when the evening is light enough by itself.
static func _dusk(amount: float) -> float:
	return 1.0 - smoothstep(0.0, DUSK_UNTIL, amount)


func _show_shed_day(from_sky: Vector3, amount: float) -> void:
	var strong: float = maxf(from_sky.x, maxf(from_sky.y, from_sky.z))
	var colour := Color(from_sky.x, from_sky.y, from_sky.z) / maxf(strong, 0.001)
	var sky: SpotLight3D = get_node("Lights/ShedSky") as SpotLight3D
	sky.light_energy = strong * SHED_SKY
	sky.light_color = colour
	for side: String in ["West", "East"]:
		var gaps := get_node("Lights/ShedGaps" + side) as OmniLight3D
		gaps.light_energy = SHED_GAPS * maxf(_sun.light_energy / 2.9, SHED_DUSK_GAPS * _dusk(amount))
		gaps.light_color = GAPS_COLOUR.lerp(colour, 0.6 * _dusk(amount))
	_shed_ambient = clampf(maxf(0.10 + 0.9 * amount, SHED_DUSK), 0.0, 1.0) * (1.0 - 0.25 * ceilf(_wet))
	_show_low()


func _show_haze(colour: Vector3) -> void:
	var strong: float = maxf(maxf(colour.x, colour.y), maxf(colour.z, 0.001))
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = HAZE_FROM
	environment.fog_depth_end = HAZE_TO_WASHED if _wet > 0.0 else HAZE_TO
	environment.fog_depth_curve = HAZE_CURVE
	environment.fog_density = HAZE_MOST
	environment.fog_light_color = Color(colour.x / strong, colour.y / strong, colour.z / strong).linear_to_srgb()
	environment.fog_light_energy = strong
	environment.fog_sun_scatter = 0.0
	environment.fog_sky_affect = 0.0
	environment.fog_aerial_perspective = 1.0  # as light as the sky behind it: under the thunder the far wood is dark


static func _greyed(colour: Color, how_far: float, dimmed: float) -> Color:
	var light: float = colour.get_luminance()
	return Color(colour.lerp(Color(light, light, light * 1.03), how_far) * dimmed, 1.0)


func _paint_clouds(material: ShaderMaterial, horizon: Color, scale_by: float) -> void:
	material.set_shader_parameter("sky_top", SeasonLight._seen(_sky.sky_top_color))
	material.set_shader_parameter("sky_edge", SeasonLight._seen(horizon))
	material.set_shader_parameter("haze_scale", scale_by)


## The picture in shiny things is taken once. It is taken again when the light has changed.
func _look_again() -> void:
	for probe_name: String in _probes:
		var probe: ReflectionProbe = _probes[probe_name]
		probe.max_distance = 0.01 if probe.max_distance == 0.0 else 0.0


# ---------------------------------------------------------------------------
# Without bounced light: each room gives its own flat light

func _show_low() -> void:
	if not _low:  # Low has its own, and leaves it behind
		environment.ambient_light_color = FAR_ROOM
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if _low else Environment.REFLECTION_SOURCE_SKY
	for probe_name: String in _probes:
		var probe: ReflectionProbe = _probes[probe_name]
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR if _low else ReflectionProbe.AMBIENT_DISABLED
		probe.ambient_color = LOW_AMBIENT[probe_name][0] as Color
		probe.ambient_color_energy = float(LOW_AMBIENT[probe_name][1])
	# So little sun gets into the shed that the bounced light finds nothing to work with. It has its own on every preset.
	var dusk: float = HALL_DUSK * (1.0 - smoothstep(0.0, HALL_DUSK_UNTIL, _amount)) if _amount >= 0.0 else 0.0
	if not _low and dusk > 0.0:
		for probe_name: String in HALL_PROBES:
			_probes[probe_name].ambient_mode = ReflectionProbe.AMBIENT_COLOR
			_probes[probe_name].ambient_color_energy = dusk
	var shed: ReflectionProbe = _probes["ShedReflections"]
	shed.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	shed.ambient_color_energy = SHED_AMBIENT * _shed_ambient * (1.25 if _low else 1.0)


## The lamp in the entrance throws a broad, soft shadow, and that softness is worked out for the whole picture, at the
## desk too, where none of it is seen. It grows less with every step away and costs nothing once it is gone.
func _show_entrance_lamp() -> void:
	var eyes: Camera3D = get_viewport().get_camera_3d()
	var away: float = 0.0 if eyes == null else eyes.global_position.distance_to(_entrance.global_position)
	var hard: float = smoothstep(SOFT_WITHIN, HARD_FROM, away)
	_entrance.light_size = _entrance_size * (1.0 - hard)
	_entrance.shadow_blur = lerpf(_entrance_blur, FAR_BLUR, hard)  # the cheap kind of soft, so that no edge gets sharp


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_show_entrance_lamp()
	var low: bool = environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR
	if low != _low:
		_low = low
		_show_low()
	if not is_equal_approx(_load, _load_wanted):
		# It takes hold at once and lets go slowly.
		_load = move_toward(_load, _load_wanted, delta * (6.0 if _load_wanted > _load else 1.2))
		_show_lamps()
