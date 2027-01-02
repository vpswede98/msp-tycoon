class_name StreetNight
extends Node3D
## The street outside the bedroom, in the night the stadsnät moves its cable: a copy of what lies past the garage door, with a hole in it, a small digger that stands
## and runs, and two men. It lies under the garage together with the bedroom (see PhoneNightRoom), at the same x and z as the real one, so that the asphalt looks the
## same. The colours of the season come from the garage's own street. It shows what it is told and decides nothing.
##
##   show_hour(minutes, digging, mended)   what the hour is, whether they have come, and whether the light is back on the cable

const OUTSIDE := 1 << 5            ## its own layer: what lights the street does not light the bedroom, and the other way round
const HOLE := Vector3(2.60, -0.088, 17.70)
const HALF := Vector2(0.98, 0.645) ## half of what is cut out of the asphalt. The model of the hole lies over the edge
const DIGGER := Vector3(-0.42, -0.090, 17.78)
const DIGGER_TURNED := deg_to_rad(87.0)
const BARRIERS: Array[Vector3] = [Vector3(5.05, -0.10, 17.85), Vector3(-2.62, -0.10, 17.55)]
const MAN := Vector3(2.35, -1.10, 17.62)         ## his soles, on the bottom of the hole
const MATE := Vector3(1.22, -0.09, 16.62)        ## at the case, on this side of it
const MAN_AFTER := Vector3(3.62, -0.09, 16.58)   ## by the box with the flask
const MATE_AFTER := Vector3(1.05, -0.09, 16.75)
const STREET_LAMP := Vector3(8.7, 5.75, 21.8)
const FIBRE_BOX := Vector3(1.36, 0.10, 3.62)     ## the green light under the garage door, where the box hangs inside
const DOOR := Vector3(0.0, 0.0, 3.0)
const DOOR_PAINT := Color("5d6b62")    ## a grey green that has stood in the sun since the seventies

const SODIUM := Color("ff9d4a")
const ORANGE := Color("ff7a14")
const WORK_LIGHT := Color("ffe9c4")
const GREEN := Color("5dff6a")

const TURN_SECONDS := 3.2          ## once round
const BEAM_WIDE := deg_to_rad(17.0)
const TOWN := Vector3(0.0704, 0.0680, 0.0704)    ## the lamps of the town on the clouds: SeasonLight.NIGHT_TOWN as it is seen with NIGHT_EXPOSURE
const DAWN_LIGHT := Vector3(0.105, 0.150, 0.235)
const NIGHT_EDGE := Color("0a0f18")
const DAWN_EDGE := Color("56718c")
const NIGHT_TOP := Color("04060b")
const DAWN_TOP := Color("1f3350")
const DAWN_FROM := 4 * 60 + 20     ## the first grey, 21 March, sixty degrees north
const DAWN_AT := 5 * 60 + 5

const NEAR_DB := -7.0
const WATER_DB := -17.0

var man: StreetMan
var mate: StreetMan
var angle: float = 0.0             ## where the lamp on the roof points now, radians: 0 is toward the garage
var mended: bool = false
var digging: bool = false
var cup: Node3D
var _round_cup: Node3D             ## the hand that holds it, and the coffee, while the player has it
var _home_of_cup: Transform3D
var _own: Dictionary[String, ShaderMaterial] = {}
var _season: Array = []
var _sky: ProceduralSkyMaterial
var _dawn: float = -1.0
var _dawn_wanted: float = 0.0
var _beacon: Node3D
var _beam: SpotLight3D
var _beacon_glass: StandardMaterial3D
var _hole_light: SpotLight3D
var _hole_glow: OmniLight3D
var _hole_glass: StandardMaterial3D
var _head_lamp: SpotLight3D
var _green: OmniLight3D
var _green_glass: StandardMaterial3D
var _engine: AudioStreamPlayer3D
var _water: AudioStreamPlayer3D
var _digger: Node3D
var _hole: Node3D
var _fronts: Array[Node3D] = []    ## the house itself: not there while somebody looks out of it


## `season` is SeasonLight's materials for the outside, and may be empty.
static func make(season: Array, sky: ProceduralSkyMaterial) -> StreetNight:
	var out := StreetNight.new()
	out.name = "StreetNight"
	out._season = season
	out._sky = sky
	return out


func _ready() -> void:
	for file: String in ["outside_street", "outside_yard", "garage_front"]:
		var part: Node3D = _model(file)
		_dress(part)
		if file == "garage_front":
			_fronts.append(part)
	var door: Node3D = _model("garage_door")
	door.position = DOOR
	door.rotation.y = PI
	_fronts.append(door)
	_build_front()
	_build_hole()
	_build_digger()
	_build_men()
	_build_lights()
	_engine = _voice("digger_idle", DIGGER + Vector3(0, 0.8, 0), 4.0)
	_water = _voice("melt_water", Vector3(-1.3, 0.0, 16.4), 3.0)
	_water.volume_db = WATER_DB
	_water.play()
	_show_sky(0.0)


## Whoever stands at the window does not see the house he stands in.
func show_house(on: bool) -> void:
	for part: Node3D in _fronts:
		part.visible = on
	_green.visible = on and mended


func show_hour(minutes: int, are_there: bool, is_mended: bool, at_once: bool) -> void:
	_dawn_wanted = smoothstep(float(DAWN_FROM), float(DAWN_AT), float(minutes))
	if at_once:
		_show_sky(_dawn_wanted)
	digging = are_there
	mended = is_mended
	_hole.visible = are_there
	_digger.visible = are_there
	_cut(are_there)
	man.visible = are_there
	mate.visible = are_there
	var is_on: bool = are_there and not is_mended
	_beam.visible = is_on
	_hole_light.visible = is_on
	_hole_glow.visible = is_on
	_head_lamp.visible = is_on
	_glows(_beacon_glass, ORANGE, 1.4 if is_on else 0.0)
	_glows(_hole_glass, WORK_LIGHT, 5.0 if is_on else 0.0)
	_glows(_green_glass, GREEN, 3.0 if is_mended else 0.0)
	_green.visible = is_mended and _fronts[0].visible
	if is_on != _engine.playing:
		if is_on:
			_engine.play()
		else:
			_engine.stop()
	man.works = is_on
	mate.works = is_on
	if at_once or not is_mended:
		_place_men(is_mended)
	if is_mended:
		man.take(StreetMan.TALKS if man.position.y < -0.5 else StreetMan.STANDS, at_once)
		mate.take(StreetMan.STANDS, at_once)


## While he is talked to he straightens his back. The other one goes on with what he does.
func talks(on: bool, who: Node3D) -> void:
	man.look_at_player(who if on else null)
	man.take((StreetMan.TALKS if on else StreetMan.IN_THE_HOLE) if man.position.y < -0.5 else StreetMan.STANDS)
	man.works = not on and not mended


## How far the morning has come, 0 to 1.
func dawn() -> float:
	return clampf(_dawn, 0.0, 1.0)


func beacon_position() -> Vector3:
	return _beacon.global_position


## Indoors the engine is heard through the wall, which is another sound, and the water not at all.
func heard_from_inside(on: bool) -> void:
	_engine.volume_db = -80.0 if on else NEAR_DB
	_water.volume_db = -80.0 if on else WATER_DB


## The player's own hand round the cup, and what is in it.
func hold_cup(on: bool) -> void:
	if _round_cup != null:
		_round_cup.queue_free()
		_round_cup = null
	if not on:
		return
	_round_cup = Node3D.new()
	cup.add_child(_round_cup)
	var hand: Node3D = (load("res://assets/models/own_hand_right.glb") as PackedScene).instantiate() as Node3D
	_round_cup.add_child(hand)
	hand.transform = Transform3D(Basis(Vector3.UP, -0.1), Vector3(0.039, 0.030, 0.020))
	for mesh: Node in hand.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers = OUTSIDE
	var coffee := MeshInstance3D.new()
	var round_one := CylinderMesh.new()
	round_one.top_radius = 0.0345
	round_one.bottom_radius = 0.0345
	round_one.height = 0.002
	coffee.mesh = round_one
	var black := StandardMaterial3D.new()
	black.albedo_color = Color("1c0f08")
	black.roughness = 0.12
	coffee.material_override = black
	coffee.layers = OUTSIDE
	coffee.position = Vector3(0, 0.052, 0)
	_round_cup.add_child(coffee)


## The cup goes home to the lid of the box.
func put_cup_back() -> void:
	hold_cup(false)
	cup.reparent(_hole, false)
	cup.transform = _home_of_cup


func _process(delta: float) -> void:
	if absf(_dawn_wanted - _dawn) > 0.001:
		_show_sky(move_toward(_dawn, _dawn_wanted, delta / 9.0))
	if not _beam.visible:
		return
	# An old motor: it turns a little faster on the way down of every turn than on the way up.
	angle = fposmod(angle + delta * TAU / TURN_SECONDS * (1.0 + 0.10 * sin(angle)), TAU)
	_beam.rotation = Vector3(deg_to_rad(4.0), angle, 0)
	# The glass is brightest when the lamp behind it looks this way.
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye != null:
		var to: Vector3 = eye.global_position - _beacon.global_position
		var off: float = angle_difference(angle, atan2(-to.x, -to.z))
		_glows(_beacon_glass, ORANGE, 1.2 + 9.0 * exp(-pow(off / 0.42, 2.0)))


# ---------------------------------------------------------------------------
# Building it

func _model(file: String) -> Node3D:
	var out: Node3D = (load("res://assets/models/%s.glb" % file) as PackedScene).instantiate() as Node3D
	add_child(out)
	for mesh: Node in out.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers = OUTSIDE
	return out


## The blocks beside the garage door, and the door as it is seen when it is shut. Up there the room has the blocks, and nobody sees the outside of the door.
func _build_front() -> void:
	var blocks: Material = load("res://game/materials/WallBlock.tres") as Material
	for wall: Array in [[Vector3(0.8, 2.4, 0.2), Vector3(-1.6, 1.2, 3.1)], [Vector3(0.8, 2.4, 0.2), Vector3(1.6, 1.2, 3.1)], [Vector3(2.4, 0.4, 0.2), Vector3(0, 2.2, 3.1)], [Vector3(0.2, 2.4, 6.2), Vector3(-1.9, 1.2, -0.1)]]:
		_front_box(wall[0], wall[1], blocks)
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var x: float = -1.2
	while x < 1.2 - 0.01:
		var wide: float = minf(rng.randf_range(0.112, 0.131), 1.2 - x)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = DOOR_PAINT.darkened(rng.randf_range(0.0, 0.16))
		paint.roughness = 0.86
		_front_box(Vector3(wide - 0.006, 1.965, 0.02), Vector3(x + wide / 2.0, 1.003, 3.072 + rng.randf_range(0.0, 0.003)), paint)
		x += wide
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("15110e")
	_front_box(Vector3(2.4, 1.98, 0.008), Vector3(0, 1.0, 3.056), dark)      # what is seen between the boards
	var loft := MeshInstance3D.new()
	var gable := PrismMesh.new()
	gable.size = Vector3(4.0, 1.14, 0.03)
	loft.mesh = gable
	loft.material_override = dark
	loft.layers = OUTSIDE
	loft.position = Vector3(0, 2.93, 3.17)
	add_child(loft)
	_fronts.append(loft)
	var zinc := StandardMaterial3D.new()
	zinc.albedo_color = Color("8b8d88")
	zinc.metallic = 0.7
	zinc.roughness = 0.5
	_front_box(Vector3(0.10, 0.17, 0.006), Vector3(0, 0.98, 3.087), zinc)
	_front_box(Vector3(0.024, 0.13, 0.03), Vector3(0.004, 0.97, 3.104), zinc)


func _front_box(size: Vector3, at: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.material_override = material
	part.layers = OUTSIDE
	part.position = at
	add_child(part)
	_fronts.append(part)


## The street has the same time of year as the one up there, in materials of its own: here it gets light in the morning.
func _dress(part: Node3D) -> void:
	for node: Node in part.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var from: ShaderMaterial = mesh.get_active_material(0) as ShaderMaterial
		if from == null or from.shader == null:
			if mesh.name in [&"StreetLightHead", &"StreetLampGlass"]:
				mesh.material_override = _glass(SODIUM, 6.0)
			continue
		var path: String = from.shader.resource_path
		if not _own.has(path):
			var of_season: ShaderMaterial = from
			for one: Variant in _season:
				if one is ShaderMaterial and (one as ShaderMaterial).shader != null and (one as ShaderMaterial).shader.resource_path == path:
					of_season = one as ShaderMaterial
			_own[path] = of_season.duplicate() as ShaderMaterial
			if _season.is_empty():
				_own[path].set_shader_parameter("melt", 0.75)
				_own[path].set_shader_parameter("snow_colour", Color("a5a89a"))
			if path.ends_with("outside_lit.gdshader"):
				_own[path].set_shader_parameter("lamp", 0.0)  # the neighbour sleeps
		mesh.material_override = _own[path]
		if mesh.name == &"DriveSurface":
			var asphalt: ShaderMaterial = _own[path].duplicate() as ShaderMaterial
			asphalt.shader = load("res://game/materials/shaders/drive_asphalt_pit.gdshader") as Shader
			_own["asphalt"] = asphalt
			mesh.material_override = asphalt


func _cut(open: bool) -> void:
	_own["asphalt"].set_shader_parameter("pit", Vector4(HOLE.x, HOLE.z, HALF.x, HALF.y) if open else Vector4.ZERO)


func _build_hole() -> void:
	_hole = _model("street_hole")
	_hole.position = HOLE
	_hole.rotation.y = PI          # what came up lies on the far side
	for i: int in 2:
		var barrier: Node3D = _hole.find_child(["BarrierA", "BarrierB"][i], true, false) as Node3D
		barrier.position = _hole.transform.affine_inverse() * BARRIERS[i]
	_hole_glass = _glass(WORK_LIGHT, 5.0)
	(_hole.find_child("HoleLampGlass", true, false) as MeshInstance3D).material_override = _hole_glass
	cup = _hole.find_child("CupSteel", true, false) as Node3D
	cup.reparent(_hole, true)
	_home_of_cup = cup.transform


func _build_digger() -> void:
	_digger = _model("mini_digger")
	_digger.position = DIGGER
	_digger.rotation.y = DIGGER_TURNED
	_beacon = _digger.find_child("Beacon", true, false) as Node3D
	var glass := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.045
	shape.bottom_radius = 0.054
	shape.height = 0.115
	shape.radial_segments = 14
	glass.mesh = shape
	glass.layers = OUTSIDE
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_glass = _glass(ORANGE, 1.4)
	_beacon_glass.albedo_color = Color("b4500c")
	glass.material_override = _beacon_glass
	_beacon.add_child(glass)


func _build_men() -> void:
	man = StreetMan.make("street_man", OUTSIDE, 0.0)
	mate = StreetMan.make("street_mate", OUTSIDE, 21.0)
	add_child(man)
	add_child(mate)
	_place_men(false)


func _place_men(after: bool) -> void:
	# Their faces are toward +Z in the models. The one in the hole stands turned to the garage, the other one has his back to it.
	man.position = MAN_AFTER if after else MAN
	man.rotation.y = deg_to_rad(-150.0 if after else 158.0)
	mate.position = MATE_AFTER if after else MATE
	mate.rotation.y = deg_to_rad(140.0 if after else 12.0)
	man.take(StreetMan.STANDS if after else StreetMan.IN_THE_HOLE, true)
	mate.take(StreetMan.STANDS if after else StreetMan.KNEELS, true)


func _build_lights() -> void:
	var lamp := OmniLight3D.new()
	lamp.name = "StreetNightLamp"
	lamp.light_color = SODIUM
	lamp.light_energy = 7.0            # the garage's own at night comes to 5.6 here (27 * NIGHT_STREET * NIGHT_EXPOSURE), and that was over snow
	lamp.omni_range = 36.0
	lamp.omni_attenuation = 0.6
	lamp.light_specular = 0.0
	lamp.light_cull_mask = OUTSIDE
	lamp.position = STREET_LAMP
	add_child(lamp)

	# What the turning lamp throws on the houses, the hedge and the heaps. The bedroom has a light of its own for it, with shadows.
	_beam = SpotLight3D.new()
	_beam.name = "BeaconOnStreet"
	_beam.light_color = ORANGE
	_beam.light_energy = 5.5
	_beam.light_specular = 0.0
	_beam.spot_range = 34.0
	_beam.spot_attenuation = 0.75
	_beam.spot_angle = rad_to_deg(BEAM_WIDE)
	_beam.spot_angle_attenuation = 0.5
	_beam.light_cull_mask = OUTSIDE
	_beam.top_level = true
	_beacon.add_child(_beam)
	_beam.global_position = _beacon.global_position

	var from: Node3D = _hole.find_child("HoleLamp", true, false) as Node3D
	_hole_light = SpotLight3D.new()
	_hole_light.name = "HoleLampLight"
	_hole_light.light_color = WORK_LIGHT
	_hole_light.light_energy = 3.4
	_hole_light.light_specular = 0.2
	_hole_light.spot_range = 5.0
	_hole_light.spot_angle = 58.0
	_hole_light.spot_angle_attenuation = 0.8
	_hole_light.light_cull_mask = OUTSIDE
	_hole_light.shadow_caster_mask = OUTSIDE
	_hole_light.shadow_enabled = true
	_hole_light.shadow_bias = 0.02
	add_child(_hole_light)
	_hole_light.global_position = from.global_position
	_hole_light.look_at(to_global(HOLE + Vector3(-0.15, -0.72, 0.12)), Vector3.UP)
	# What the walls of the hole give back: it lights his face from below, and a ring of the street.
	_hole_glow = OmniLight3D.new()
	_hole_glow.name = "HoleGlow"
	_hole_glow.light_color = Color("e8b984")
	_hole_glow.light_energy = 0.75
	_hole_glow.omni_range = 4.2
	_hole_glow.omni_attenuation = 1.2
	_hole_glow.light_specular = 0.0
	_hole_glow.light_cull_mask = OUTSIDE
	_hole_glow.position = HOLE + Vector3(0.10, 0.25, -0.35)
	add_child(_hole_glow)

	# The one with the fibre has his light on his forehead, and it shines on his hands.
	_head_lamp = SpotLight3D.new()
	_head_lamp.name = "MateLamp"
	_head_lamp.light_color = Color("d8e6ff")
	_head_lamp.light_energy = 1.1
	_head_lamp.spot_range = 3.0
	_head_lamp.spot_angle = 26.0
	_head_lamp.light_cull_mask = OUTSIDE
	mate.lamp().add_child(_head_lamp)
	_head_lamp.rotation = Vector3(deg_to_rad(-24.0), PI, 0)

	# The gap under the garage door is dark while the box in there has no light to answer.
	_green = OmniLight3D.new()
	_green.name = "FibreBoxGreen"
	_green.light_color = GREEN
	_green.light_energy = 0.35
	_green.omni_range = 1.3
	_green.light_cull_mask = OUTSIDE
	_green.position = FIBRE_BOX
	add_child(_green)
	var gap := MeshInstance3D.new()
	var strip := BoxMesh.new()
	strip.size = Vector3(0.34, 0.012, 0.01)
	gap.mesh = strip
	gap.layers = OUTSIDE
	gap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_green_glass = _glass(GREEN, 0.0)
	_green_glass.albedo_color = Color("0c100c")
	gap.material_override = _green_glass
	add_child(gap)
	gap.position = Vector3(FIBRE_BOX.x - 0.45, -0.006, 3.07)
	_fronts.append(gap)


static func _glass(colour: Color, strong: float) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = colour
	out.roughness = 0.4
	out.emission_enabled = true
	out.emission = colour
	out.emission_energy_multiplier = strong
	return out


static func _glows(glass: StandardMaterial3D, colour: Color, strong: float) -> void:
	glass.emission = colour
	glass.emission_energy_multiplier = strong


## A sound that has no end, for whoever plays it.
static func round_and_round(sound: String) -> AudioStreamWAV:
	var stream: AudioStreamWAV = (load("%s%s.wav" % [SoundBank.FOLDER, sound]) as AudioStreamWAV).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * float(stream.mix_rate)) - 1
	return stream


func _voice(sound: String, at: Vector3, near: float) -> AudioStreamPlayer3D:
	var out := AudioStreamPlayer3D.new()
	out.stream = round_and_round(sound)
	out.unit_size = near
	out.max_distance = 60.0
	out.volume_db = NEAR_DB
	out.position = at
	add_child(out)
	return out


## 0 is the middle of the night, 1 the grey before the sun.
func _show_sky(dawn: float) -> void:
	_dawn = dawn
	var edge: Color = NIGHT_EDGE.lerp(DAWN_EDGE, dawn)
	if _sky != null:
		_sky.sky_top_color = NIGHT_TOP.lerp(DAWN_TOP, dawn)
		_sky.sky_horizon_color = edge
		_sky.ground_horizon_color = edge
		_sky.ground_bottom_color = edge.darkened(0.6)
	var linear: Color = edge.srgb_to_linear()
	for material: ShaderMaterial in _own.values():
		material.set_shader_parameter("sky_light", TOWN.lerp(DAWN_LIGHT, dawn))
		material.set_shader_parameter("haze", Vector3(linear.r, linear.g, linear.b))
