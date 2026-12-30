class_name ChurchyardRoom
extends Node3D
## The churchyard on the morning after the night at the clinic: the first snow, forty minutes before the sun, and sixty
## candles that other people have put there. Marja-Leena puts two by Reijo's stone. The third is for one of the graves that
## nobody has been to, and which of them is the player's own choice.
##
## It shows what it is told and decides nothing but the order. Built by tools/godot/build_churchyard.gd. Its light is
## `environment`: put that on the camera that looks at it.

signal finished                    ## the third candle has stood for a while, and there is no more to do here
signal gate_moved(open: bool)      ## somebody has gone through and pushed the leaf, for the sound
signal candle_put(spot: String)    ## a candle has come down in the snow

const REIJO: PackedStringArray = ["reijo_1", "reijo_2"]                   ## where hers go
const OPEN: PackedStringArray = ["low", "iron", "number", "leaning"]      ## the graves without a light
const STONES: Dictionary[String, String] = {"low": "A4", "iron": "B3", "number": "C4", "leaning": "D5"}   ## what stands on each of them

const CandleModel := preload("res://assets/models/grave_candle.glb")
const FALL := 0.75
const DOWN_SECONDS := 0.9
const LIGHT_SECONDS := 0.5
const STAYS := 4.5
const FLAME_AT := 0.093
const GATE_PUSHED := 7.0           ## degrees further than it stood
const LOW_COLOUR := Color("8a9db8")
const LOW_AMBIENT := 0.34

## What the snow and the wood get from this sky, and the sky they fade into.
const SKY_LIGHT := Vector3(0.085, 0.105, 0.145)

@export var environment: Environment
@export var candles: Array[Transform3D] = []              ## those that burn already
@export var candles_left: PackedFloat32Array = PackedFloat32Array()   ## how much there is left of each
@export var body_mesh: Mesh
@export var flame_mesh: Mesh
@export var flame_material: ShaderMaterial

var _taken: PackedStringArray = PackedStringArray()
var _standing: PackedStringArray = PackedStringArray()
var _open_spots: Dictionary[String, Interactable] = {}
var _gate_moved: bool = false


func _ready() -> void:
	for spot: String in OPEN:
		_open_spots[spot] = get_node("Places/%s/UseGrave" % spot) as Interactable
		_open_spots[spot].answer_for([get_node("Churchyard/Stones").find_child(STONES[spot], true, false) as Node3D] as Array[Node3D])
	_show_outside()
	_fill("Bodies", body_mesh, null)
	_fill("Flames", flame_mesh, flame_material)
	_show_spots()


# ---------------------------------------------------------------------------
# What the game uses

## The graves that can get the third candle now. None until both of hers stand, and none afterwards.
func spots() -> PackedStringArray:
	for hers: String in REIJO:
		if not _standing.has(hers):
			return PackedStringArray()
	for spot: String in OPEN:
		if _taken.has(spot):
			return PackedStringArray()
	return OPEN


## Where a candle stands, as seen from this room.
func spot_at(spot: String) -> Transform3D:
	var marker: Node3D = get_node_or_null("Places/" + spot) as Node3D
	return marker.transform if marker != null else Transform3D.IDENTITY


## Right over the middle of the stone of a grave without a light: where its tag points.
func top_of(spot: String) -> Vector3:
	var stone: AABB = _open_spots[spot].rest_box
	return _open_spots[spot].global_transform * Vector3(stone.get_center().x, stone.end.y, stone.get_center().z)


## Puts a candle there and lights it. False when nobody can put one there: unknown, taken, or not yet.
func put_candle(spot: String) -> bool:
	if _taken.has(spot) or not (REIJO.has(spot) or spots().has(spot)):
		return false
	_taken.append(spot)
	_show_spots()
	var candle: Node3D = CandleModel.instantiate() as Node3D
	candle.name = "Candle_" + spot
	var stands: Transform3D = spot_at(spot)
	add_child(candle)
	candle.transform = stands.translated(Vector3(0, FALL, 0))
	for part: String in ["Body", "Wax", "Lid", "Flame"]:
		(candle.find_child(part, true, false) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The same flame as all the others have, instead of the model's own.
	(candle.find_child("Flame", true, false) as Node3D).visible = false
	var burning := MeshInstance3D.new()
	burning.mesh = flame_mesh
	var own: ShaderMaterial = flame_material.duplicate() as ShaderMaterial
	own.set_shader_parameter("phase", float(_taken.size()) * 1.7)
	burning.material_override = own
	burning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burning.visible = false
	candle.add_child(burning)
	var last: bool = OPEN.has(spot)
	var light := OmniLight3D.new()
	light.light_color = Color("ffb56b")
	light.omni_range = 3.0 if last else 2.2
	light.omni_attenuation = 1.2
	light.light_size = 0.02
	light.light_indirect_energy = 0.0
	light.light_energy = 0.0
	light.shadow_enabled = last
	# The one with shadows is a little higher: from the flame itself every ripple in the snow would throw one.
	light.position = Vector3(0, FLAME_AT + (0.17 if last else 0.02), 0)
	candle.add_child(light)
	var full: float = 0.42 if last else 0.22
	var way: Tween = create_tween()
	# Down with a steady hand, and slower the nearer the snow is.
	way.tween_property(candle, "transform", stands, DOWN_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	way.tween_callback(_stands.bind(spot, burning))
	way.tween_method(func(level: float) -> void:
		own.set_shader_parameter("level", level)
		light.light_energy = full * level, 0.0, 1.0, LIGHT_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if last:
		way.tween_interval(STAYS - LIGHT_SECONDS)
		way.tween_callback(finished.emit)
	return true


# ---------------------------------------------------------------------------

func _stands(spot: String, burning: Node3D) -> void:
	burning.visible = true
	_standing.append(spot)
	candle_put.emit(spot)
	_show_spots()


func _show_spots() -> void:
	var free: PackedStringArray = spots()
	for spot: String in _open_spots:
		_open_spots[spot].enabled = free.has(spot)


## All that stand there already are drawn as one. They are filled in here: a scene that is built without a screen keeps none of it.
func _fill(group: String, mesh: Mesh, material: Material) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = candles.size()
	for i: int in candles.size():
		many.set_instance_transform(i, candles[i])
		many.set_instance_custom_data(i, Color(candles_left[i], 0, 0, 0))
	var drawn: MultiMeshInstance3D = get_node("Candles/" + group) as MultiMeshInstance3D
	drawn.multimesh = many
	drawn.material_override = material


## The material of what is outdoors is the garage's as well: this morning has its own copy.
func _show_outside() -> void:
	var sky: ProceduralSkyMaterial = environment.sky.sky_material as ProceduralSkyMaterial
	var own: ShaderMaterial
	for node: Node in get_node("Churchyard").find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var material: ShaderMaterial = part.get_active_material(0) as ShaderMaterial
		if material == null or not material.resource_path.ends_with("/Outside.tres"):
			continue
		if own == null:
			own = material.duplicate() as ShaderMaterial
			own.set_shader_parameter("sky_light", SKY_LIGHT)
			own.set_shader_parameter("haze", SeasonLight._seen(sky.sky_horizon_color))
			own.set_shader_parameter("melt", 0.0)
			own.set_shader_parameter("green", 0.0)
			own.set_shader_parameter("snow_colour", SeasonLight.SNOW)
		part.material_override = own


func _process(_delta: float) -> void:
	# Low gives everything the flat light of a room, and does so again whenever the settings are changed.
	if environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and environment.ambient_light_energy != LOW_AMBIENT:
		environment.ambient_light_color = LOW_COLOUR
		environment.ambient_light_energy = LOW_AMBIENT
	if _gate_moved or not is_visible_in_tree():
		return
	var eyes: Camera3D = get_viewport().get_camera_3d()
	if eyes == null:
		return
	var at: Vector3 = to_local(eyes.global_position)
	if absf(at.x) < 1.1 and at.z < 0.45 and at.z > -0.8:
		_push_gate()


## Whoever goes through has a hand on it. The snow on it goes with it.
func _push_gate() -> void:
	_gate_moved = true
	gate_moved.emit(true)
	for part_name: String in ["LeafL", "LeafL_Snow"]:
		var part: Node3D = get_node("Churchyard/Gate").find_child(part_name, true, false) as Node3D
		var way: Tween = create_tween()
		way.tween_property(part, "rotation:y", part.rotation.y + deg_to_rad(GATE_PUSHED), 1.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
