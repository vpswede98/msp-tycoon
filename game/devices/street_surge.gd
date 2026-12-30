class_name StreetSurge
extends Node3D
## What the generator does to the street when it feeds the wires backwards: an arc between the two wires at
## the pole in the corner of the garden. It strikes five times, lights up every house front and the wet road, and
## drops sparks. Beside it, on a ladder, is somebody who was mending the line (lineman.gd). strike() shows it
## once, with what becomes of him.
##
## The moments are those of the sound surge_arc_1 (tools/audio/make_surge_sounds.py).
##
## What is heard comes from where it happens. Everything out here goes through a bus of its own, "Street",
## which is dull and a little lower for as long as the listener is inside the garage.

## The wires at the pole: tools/blender/make_outside.py.
const WIRE_A := Vector3(-4.87, 7.02, 14.04)
const WIRE_B := Vector3(-3.93, 7.02, 14.04)
## What gives a shout back: where, how many seconds later, and how loud it is played. The gable next door, the brick
## house behind him, the wooden one the other way, and the wood at the end of the street. An echo reaches far
## (ECHO_REACH), so it comes out louder than its number: in the doorway each is 10 to 17 dB under the man himself.
const ECHOES: Array[Array] = [[Vector3(13.4, 2.5, 9.5), 0.085, -34.5], [Vector3(17.0, 2.5, 26.5), 0.14, -30.0],
		[Vector3(-22.0, 2.5, 29.0), 0.23, -31.0], [Vector3(4.0, 5.0, 58.0), 0.37, -29.5]]
const ECHO_REACH := 60.0
const HIS_REACH := 8.0
const YELL_DB := -7.5
const SCREAM_DB := -6.0
const BUS := "Street"
const OUTSIDE_FROM := 2.3       ## along the drive: inside the door, and well out of it
const OUTSIDE_TO := 4.0
const INSIDE_HZ := 1700.0
const OPEN_HZ := 20000.0
const INSIDE_DB := -3.0
const NO_ARC_ON := 1 << 19      ## what the light of the arc does not reach
## [when it strikes, how long it holds, how bright]
const STRIKES: Array[Vector3] = [Vector3(0.0, 0.14, 1.0), Vector3(0.26, 0.09, 0.6), Vector3(0.50, 0.62, 0.8), Vector3(1.24, 0.30, 0.6),
		Vector3(1.66, 0.84, 0.85)]
const HOLDS := 2.50             ## when the last one breaks. The generator has to last as long
const LASTS := 2.75
const LIGHT := Color("bcd2ff")
const ENERGY := 26.0
const KEY := 11.0
const EDGE := 5.0
## The mist in the air takes all of the first strike, and hardly any of the others: it keeps the light for a
## while, and somebody is to be seen against the sky.
const MIST_FIRST := 1.0
const MIST_LATER := 0.10
const FALLS := 0.045            ## seconds for the light to fall to a third when the arc breaks
const ARC_STEPS := 9
const ARC_WIDE := 0.035
const GLARE := 3.0              ## metres across

var _light: OmniLight3D
var _arc: MeshInstance3D
var _shape: ImmediateMesh
var _hot: StandardMaterial3D
var _glare: MeshInstance3D
var _glow: StandardMaterial3D
var _sparks: GPUParticles3D
var _arc_sound: AudioStreamPlayer3D
var _yell: AudioStreamPlayer3D
var _scream: AudioStreamPlayer3D
var _his: Array[AudioStreamPlayer3D] = []   ## everything that moves with him
var _landing: AudioStreamPlayer3D
var _ladder: AudioStreamPlayer3D
var _helmet: AudioStreamPlayer3D
var _grumble: AudioStreamPlayer3D
var _echoes: Array[AudioStreamPlayer3D] = []
var _shout: int = 0
var _man: Lineman
var _key: OmniLight3D           ## the arc on him, from our side of him
var _edge: OmniLight3D          ## and from the arc's
var _door: Node3D
var _door_layers: Dictionary[VisualInstance3D, int] = {}
var _dull: AudioEffectLowPassFilter
var _echo_due: Array[float] = []            ## seconds until each is heard, below 0 when it is not waiting
var _clock: float = -1.0
var _level: float = 0.0
var _drawn: int = -1
var _dice := RandomNumberGenerator.new()


func _ready() -> void:
	_dice.seed = 220
	_light = OmniLight3D.new()
	_light.light_color = LIGHT
	_light.omni_range = 48.0
	_light.omni_attenuation = 0.75
	_light.shadow_enabled = true  # so that it comes into the garage through the door and nowhere else
	_light.shadow_blur = 0.4
	_light.shadow_normal_bias = 2.5  # no thin streaks along the folds of the door
	_light.light_specular = 1.0
	_light.light_indirect_energy = 0.0
	_light.light_cull_mask = 0xFFFFF & ~(NO_ARC_ON | Lineman.OWN_LAYER)
	_light.visible = false
	add_child(_light)
	_light.position = (WIRE_A + WIRE_B) * 0.5 + Vector3(0.25, -0.2, -0.40)

	_hot = StandardMaterial3D.new()
	_hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hot.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hot.albedo_color = Color("eef4ff")
	_hot.emission_enabled = true
	_hot.emission = Color("dfeaff")
	_hot.emission_energy_multiplier = 14.0
	_shape = ImmediateMesh.new()
	_arc = MeshInstance3D.new()
	_arc.mesh = _shape
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc.visible = false
	add_child(_arc)

	_glow = glow_material()
	var card := QuadMesh.new()
	card.size = Vector2.ONE * GLARE
	_glare = MeshInstance3D.new()
	_glare.mesh = card
	_glare.material_override = _glow
	_glare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glare.visible = false
	add_child(_glare)
	_glare.position = (WIRE_A + WIRE_B) * 0.5

	_sparks = _make_sparks()
	add_child(_sparks)
	_sparks.position = (WIRE_A + WIRE_B) * 0.5
	_man = Lineman.new()
	add_child(_man)
	_key = _his_light(Vector3(-1.6, 6.4, 9.0), 13.0)
	_edge = _his_light(_light.position + Vector3(0.0, 0.3, 0.6), 8.0)
	_make_bus()
	_arc_sound = _voice("surge_arc_1", 13.0, 1.5, _light.position)
	_yell = _voice("surge_yell_1", HIS_REACH, YELL_DB)
	_scream = _voice("surge_scream_1", HIS_REACH, SCREAM_DB)
	_grumble = _voice("surge_grumble_1", 7.0, -10.0)
	_his = [_yell, _scream, _grumble]
	_landing = _voice("surge_landing_1", 7.0, 2.0)
	_helmet = _voice("surge_helmet_1", 6.0, -8.0)
	_ladder = _voice("surge_ladder_1", 7.0, -6.0, Lineman.POLE + Vector3(-1.0, 1.5, 0))
	for i: int in ECHOES.size() * 2:  # the scream begins before the last of the yell is back
		var echo: AudioStreamPlayer3D = _voice("surge_yell_1", ECHO_REACH, 0.0, ECHOES[i % ECHOES.size()][0] as Vector3)
		echo.attenuation_filter_cutoff_hz = 2600.0
		echo.attenuation_filter_db = -30.0
		_echoes.append(echo)
		_echo_due.append(-1.0)
	_man.shouts.connect(_shout_out.bind(_yell))
	_man.screams.connect(_shout_out.bind(_scream))
	_man.grumbles.connect(func() -> void:
		_limit_the_noise(false)  # in the silence before it, where nobody hears it let go
		_grumble.play())
	_man.lands.connect(func() -> void:
		_landing.position = _man.hips()
		_landing.play()
		_helmet.position = _man.hips()
		_helmet.play())


## The raised garage door lies flat under the ceiling, and the arc only grazes it: in its folds that gives
## nothing but thin white lines. It throws its shadow all the same.
func keep_off(door: Node3D) -> void:
	_door = door


## Is somebody up at the pole tonight? Not after he has fallen off it, and then his ladder is on the verge.
func show_man(up: bool) -> void:
	_man.set_there(up, not up)


func strike() -> void:
	_clock = 0.0
	_drawn = -1
	_man.gets_it()
	_limit_the_noise(true)
	_arc_sound.play()
	_shade_the_door(true)


## What somebody who hears it turns to: the top of the pole first, and then him all the way down.
func worth_a_look() -> Vector3:
	var man: Vector3 = _man.hips()
	return Vector3(lerpf(Lineman.POLE.x, man.x, 0.6), 0.9 + man.y * 0.62, lerpf(Lineman.POLE.z, man.z, 0.5))


func is_striking() -> bool:
	return _clock >= 0.0


## The night is over, or another game was started.
func stop() -> void:
	_clock = -1.0
	_echo_due.fill(-1.0)
	_limit_the_noise(false)
	_dark()
	_man.set_there(false)
	_sparks.emitting = false
	for player: AudioStreamPlayer3D in _his + _echoes + [_arc_sound, _landing, _helmet, _ladder]:
		player.stop()


## A soft round light that always faces whoever looks.
static func glow_material(small: bool = false) -> StandardMaterial3D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.03, 0.10, 0.30, 0.60, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.92, 0.96, 1, 0.85), Color(0.7, 0.82, 1, 0.22), Color(0.55, 0.7, 1, 0.055), Color(0.5, 0.65, 1, 0.012), Color(0.5, 0.65, 1, 0)])
	if small:  # alone in the dark, where every step in it would be seen
		fade.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		fade.offsets = PackedFloat32Array([0.0, 0.05, 0.12, 0.25, 0.45, 0.70, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.17), Color(1, 1, 1, 0.045), Color(1, 1, 1, 0.010), Color(1, 1, 1, 0.0015), Color(1, 1, 1, 0)])
	var round_glow := GradientTexture2D.new()
	round_glow.gradient = fade
	round_glow.fill = GradientTexture2D.FILL_RADIAL
	round_glow.fill_from = Vector2(0.5, 0.5)
	round_glow.fill_to = Vector2(1.0, 0.5)
	round_glow.width = 256
	round_glow.height = 256
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.albedo_texture = round_glow
	glow.disable_receive_shadows = true
	return glow


## The sound from him, and then once from every wall that hears it.
func _shout_out(voice: AudioStreamPlayer3D) -> void:
	voice.play()
	_shout += 1
	var from: int = (_shout % 2) * ECHOES.size()
	for i: int in ECHOES.size():
		var echo: AudioStreamPlayer3D = _echoes[from + i]
		echo.stream = voice.stream
		echo.volume_db = float(ECHOES[i][2])
		_echo_due[from + i] = float(ECHOES[i][1])


func _make_bus() -> void:
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_send(bus, "Master")
		AudioServer.add_bus_effect(bus, AudioEffectLowPassFilter.new())
	_dull = AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	_dull.db = AudioEffectFilter.FILTER_6DB
	# It is there from the start and only switched on when it is needed: a new effect on a bus makes the
	# others on it begin again.
	var has_one: bool = false
	for i: int in AudioServer.get_bus_effect_count(0):
		has_one = has_one or AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter
	if not has_one:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, limiter, 0)
	_limit_the_noise(false)
	_hear_from_here()


## Through the open door of a garage comes the low half of it.
func _hear_from_here() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var out: float = 1.0 if camera == null else smoothstep(OUTSIDE_FROM, OUTSIDE_TO, camera.global_position.z)
	_dull.cutoff_hz = INSIDE_HZ * pow(OPEN_HZ / INSIDE_HZ, out)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), lerpf(INSIDE_DB, 0.0, out))


## The engine at full load, the arc and a man who shouts are more than there is room for, all at once.
func _limit_the_noise(yes: bool) -> void:
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			AudioServer.set_bus_effect_enabled(0, i, yes)


func _exit_tree() -> void:
	_limit_the_noise(false)


func _his_light(at: Vector3, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = LIGHT
	light.omni_range = reach
	light.omni_attenuation = 0.6
	light.light_cull_mask = Lineman.OWN_LAYER
	light.light_volumetric_fog_energy = 0.0
	light.light_indirect_energy = 0.0
	light.visible = false
	add_child(light)
	light.position = at
	return light


func _shade_the_door(yes: bool) -> void:
	if yes and _door != null and _door_layers.is_empty():
		for part: Node in _door.find_children("*", "VisualInstance3D", true, false):
			if part is GeometryInstance3D:
				_door_layers[part as VisualInstance3D] = (part as VisualInstance3D).layers
				(part as VisualInstance3D).layers = NO_ARC_ON
	elif not yes:
		for part: VisualInstance3D in _door_layers:
			if is_instance_valid(part):
				part.layers = _door_layers[part]
		_door_layers.clear()


func _process(delta: float) -> void:
	if not _man.visible:
		return
	_hear_from_here()
	for voice: AudioStreamPlayer3D in _his:
		voice.global_position = _man.mouth()
	for i: int in _echoes.size():
		if _echo_due[i] >= 0.0:
			_echo_due[i] -= delta
			if _echo_due[i] < 0.0:
				_echoes[i].play()
	if _clock < 0.0:
		return
	var before: float = _clock
	_clock += delta
	if before < Lineman.LADDER_GOES_AT and _clock >= Lineman.LADDER_GOES_AT:
		_ladder.play()
	var burns: int = -1
	for i: int in STRIKES.size():
		if _clock >= STRIKES[i].x and _clock < STRIKES[i].x + STRIKES[i].y:
			burns = i
	if burns >= 0:
		# It is never still: a hundred times a second it goes out and comes back, a little elsewhere.
		_level = STRIKES[burns].z * _dice.randf_range(0.72, 1.0)
		_draw_arc()
		if burns != _drawn:
			_drawn = burns
			_light.light_volumetric_fog_energy = MIST_FIRST if burns == 0 else MIST_LATER
			_sparks.amount_ratio = STRIKES[burns].z
			if burns in [0, 2, 4]:
				_sparks.restart()
	else:
		_level *= exp(-delta / FALLS)
	_arc.visible = burns >= 0
	_light.visible = _level > 0.004
	_light.light_energy = ENERGY * _level
	for light: OmniLight3D in [_key, _edge]:
		light.visible = _light.visible
	_key.light_energy = KEY * _level
	_edge.light_energy = EDGE * _level
	_glare.visible = _level > 0.01
	_glow.albedo_color = Color(1, 1, 1) * ((1.5 if _drawn == 0 else 0.7) * _level)
	if _clock > LASTS:
		_clock = -1.0
		_dark()


func _dark() -> void:
	_level = 0.0
	_arc.visible = false
	_light.visible = false
	_key.visible = false
	_edge.visible = false
	_glare.visible = false
	_shade_the_door(false)


## A crooked line from wire to wire, blown up a little by its own heat, as wide as it is seen from the drive.
func _draw_arc() -> void:
	_shape.clear_surfaces()
	_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _hot)
	for i: int in ARC_STEPS + 1:
		var t: float = float(i) / float(ARC_STEPS)
		var hangs: float = sin(t * PI)
		var at: Vector3 = WIRE_A.lerp(WIRE_B, t) + Vector3(_dice.randf_range(-0.05, 0.05), _dice.randf_range(-0.14, 0.14) + 0.20, _dice.randf_range(-0.14, 0.14)) * hangs
		_shape.surface_add_vertex(at + Vector3(0.0, ARC_WIDE, 0.0) * 0.5)
		_shape.surface_add_vertex(at + Vector3(0.0, -ARC_WIDE, 0.0) * 0.5)
	_shape.surface_end()


func _make_sparks() -> GPUParticles3D:
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = 0.18
	way.direction = Vector3(-0.2, 0.4, -0.3)
	way.spread = 80.0
	way.initial_velocity_min = 1.2
	way.initial_velocity_max = 5.5
	way.gravity = Vector3(-0.5, -8.5, 0.0)
	way.damping_min = 0.4
	way.damping_max = 1.4
	way.scale_min = 0.5
	way.scale_max = 1.3
	var cools := Gradient.new()
	cools.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	cools.colors = PackedColorArray([Color(1, 0.97, 0.9), Color(1, 0.78, 0.42), Color(1, 0.42, 0.12), Color(0.35, 0.06, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = cools
	way.color_ramp = ramp
	var out := GPUParticles3D.new()
	out.process_material = way
	out.amount = 90
	out.lifetime = 1.5
	out.randomness = 0.5
	out.one_shot = true
	out.explosiveness = 0.85
	out.emitting = false
	out.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	out.visibility_aabb = AABB(Vector3(-8, -9, -8), Vector3(16, 14, 16))
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var speck := BoxMesh.new()
	speck.size = Vector3(0.008, 0.085, 0.008)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.vertex_color_use_as_albedo = true
	hot.albedo_color = Color(3.2, 3.2, 3.2)
	speck.material = hot
	out.draw_pass_1 = speck
	return out


func _voice(sound: String, reach: float, more_db: float, at: Vector3 = Vector3.ZERO) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = load("res://assets/sounds/%s.wav" % sound) as AudioStream
	player.unit_size = reach
	player.volume_db = more_db
	player.max_db = 6.0
	player.bus = BUS
	player.attenuation_filter_cutoff_hz = 6500.0  # the air
	player.attenuation_filter_db = -9.0
	add_child(player)
	player.position = at
	return player
