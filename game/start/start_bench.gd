class_name StartBench
extends Node3D
## The bench on the start screen. Everything that can be chosen on the page also lies here, and the thing that is pointed at comes a little closer.
## It decides nothing: it says what the mouse is over and what was clicked. The room itself is built by tools/godot/build_start_room.gd.

signal pointed(what: String)
signal chosen(what: String)

const EYE := Vector3(-0.13, 1.42, -1.06)
const LOOKS_AT := Vector3(-0.625, 1.205, -2.95)
const FOV := 54.0
const SWAY := Vector2(0.030, 0.014)      ## how far the head goes with the mouse, in metres
const SWAY_TIME := 0.9             ## seconds, about, until it is there
const TAPE := Color("d8c79a")
const LETTERS := 0.034             ## how high the name is on the one that lies here, in metres
const LETTERS_ON_THE_SHELF := 0.029
const NO_BOUNCE := 0.17            ## the flat light on Low, which has none that is thrown back. The level's own is for a room with the tubes lit

## What each thing is, how it comes when it is pointed at, and how far from the middle of it the mouse may be, in metres.
const THINGS: Dictionary[String, Array] = {
	"continue": ["Things/Latest", Vector3(0.012, 0.0, 0.058), 0.13],
	"list": ["Things/Shelf", Vector3(0.0, 0.0, 0.075), 0.17],
	"new": ["Things/Empty", Vector3(0.0, 0.0, 0.090), 0.09],
	"network": ["Things/Pad", Vector3(0.0, 0.016, 0.035), 0.14],
	"settings": ["Things/Radio", Vector3(-0.010, 0.0, 0.050), 0.12],
	"quit": ["Firm/ArmLamp", Vector3.ZERO, 0.12],
}
## Where the empty binder stands, by how many there are on the shelf before it: x, and how far it leans. Alone it stands by itself.
const EMPTY_AT: Array[Vector2] = [Vector2(-0.690, 0.0), Vector2(-0.558, 11.5), Vector2(-0.475, 11.5), Vector2(-0.392, 11.5)]
const HALF_A_BINDER := 0.039
const MUG_ON_IT := Vector3(-0.232, 0.0393, -0.035)      ## on the one that lies here, from where that lies. People put a mug on what is nearest
const EASE := 0.13                 ## seconds, about, until a thing is where it goes

var camera: Camera3D
var environment: Environment
var _homes: Dictionary[String, Vector3] = {}
var _offered: PackedStringArray = PackedStringArray()
var _at: String = ""
var _lamp: SpotLight3D
var _lamp_energy: float = 0.0
var _thrown_back: Light3D
var _thrown_energy: float = 0.0
var _bulb: Array[StandardMaterial3D] = []
var _bulb_energy: Array[float] = []
var _level: float = 0.0            ## how bright the lamp is, 0 to 1
var _is_lit: bool = false
var _sway := Vector2.ZERO
var _knob: Node3D
var _mug: Node3D
var _shelf: float = 0.0          ## how high up it is
var _mug_home := Vector3.ZERO
var _names: Dictionary[String, Label3D] = {}
var _bank: SoundBank
var _next_tick: float = 9.0
var _next_wind: float = 21.0
var _luck := RandomNumberGenerator.new()


func _ready() -> void:
	_luck.randomize()
	environment = (get_node("WorldEnvironment") as WorldEnvironment).environment
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.03
	camera.far = 130.0
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(camera)
	_look()
	camera.make_current()
	for what: String in THINGS:
		_homes[what] = _thing(what).position
	_lamp = get_node("Firm/ArmLampLight") as SpotLight3D
	_lamp_energy = _lamp.light_energy
	_thrown_back = get_node("Lights/LampThrownBack") as Light3D
	_thrown_energy = _thrown_back.light_energy
	_find_bulb()
	_shelf = _homes["new"].y
	_mug = get_node("Firm/Mug") as Node3D
	_mug_home = _mug.position
	_knob = get_node("Things/Radio").find_child("KnobRight", true, false) as Node3D
	for binder: String in ["Latest", "Shelf/Binder1", "Shelf/Binder2", "Shelf/Binder3"]:
		_names[binder] = _strip_of_tape(get_node("Things/" + binder) as Node3D, binder == "Latest")
	_show_lamp(0.0)
	_bank = SoundBank.new()
	add_child(_bank)
	_begin_sounds()


func _thing(what: String) -> Node3D:
	return get_node(str(THINGS[what][0])) as Node3D


## Called when the level or the sharpness was changed, and once in the beginning.
func apply_graphics() -> void:
	GraphicsPresets.apply(GameSettings.graphics_preset, environment, get_viewport(), GameSettings.sharpness)
	LampShadows.apply(self)
	if environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR:
		environment.ambient_light_energy = NO_BOUNCE


# ---------------------------------------------------------------------------
# What lies here

## What can be chosen now, and the names on the backs: the latest first.
func show_things(offered: PackedStringArray, names: PackedStringArray) -> void:
	_offered = offered
	(get_node("Things/Pad") as Node3D).visible = offered.has("network")
	var latest: Node3D = get_node("Things/Latest") as Node3D
	latest.visible = offered.has("continue")
	var left: PackedStringArray = names.duplicate()
	if latest.visible and not left.is_empty():
		_write(_names["Latest"], left[0], 15, LETTERS)
		left.remove_at(0)
	var empty: Vector2 = EMPTY_AT[mini(left.size(), 3)]
	# It stands on its lower corner when it leans.
	_homes["new"] = Vector3(empty.x, _shelf + HALF_A_BINDER * sin(deg_to_rad(empty.y)), _homes["new"].z)
	_thing("new").position = _homes["new"]
	_thing("new").rotation_degrees.z = empty.y
	for i: int in 3:
		var binder: String = "Shelf/Binder%d" % (i + 1)
		(get_node("Things/" + binder) as Node3D).visible = i < left.size()
		if i < left.size():
			_write(_names[binder], left[i], 13, LETTERS_ON_THE_SHELF)


## The page of the calendar on the wall. The days before `day` are crossed out, and none with 0.
func show_month(year: int, month: int, day: int) -> void:
	for node: Node in find_children("*", "Node3D", true, false):
		if node is WallCalendar:
			(node as WallCalendar).show_month(year, month, day)


## A long name is written smaller, and one that is longer still stops where the tape does.
func _write(label: Label3D, text: String, most: int, letters: float) -> void:
	var smaller: float = clampf(float(most) / float(maxi(text.length(), 1)), 0.68, 1.0)
	var room_for: int = floori(float(most) / smaller)
	label.text = text if text.length() <= room_for else text.left(room_for - 1).strip_edges() + "\u2026"
	label.pixel_size = letters * smaller / float(label.font_size)


## A strip of masking tape along the back, with the name on it.
func _strip_of_tape(binder: Node3D, is_large: bool) -> Label3D:
	var at: Node3D = binder.find_child("Tape", true, false) as Node3D
	var long: float = 0.222 if is_large else 0.206
	var middle: float = -0.006 if is_large else 0.0
	var strip := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(long, 0.046 if is_large else 0.038)
	var tape := StandardMaterial3D.new()
	tape.albedo_color = TAPE
	tape.roughness = 0.85
	mesh.material = tape
	strip.mesh = mesh
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Up the back. The one that lies down is turned with its upper end to the left, and there it reads the right way.
	var turn: float = -90.0 if is_large else 90.0
	strip.rotation_degrees = Vector3(0, 0, turn + _luck.randf_range(-1.1, 1.1))
	strip.position = Vector3(0.0, middle, 0.0004)
	at.add_child(strip)
	var label := Label3D.new()
	label.font = PaperTheme.spaced_hand(true, 10)
	label.font_size = 96
	label.modulate = PaperTheme.MARKER_BLACK
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.position = Vector3(0, 0, 0.0005)
	strip.add_child(label)
	return label


# ---------------------------------------------------------------------------
# The mouse

## Shows which one is meant. The page and the bench always agree.
func point_at(what: String) -> void:
	if what == _at:
		return
	_at = what
	match what:
		"continue", "list", "new":
			_bank.play_at("paper", _thing(what).global_position, -22.0, 0.8)
		"network":
			_bank.play_at("paper", _thing(what).global_position, -20.0)
		"settings":
			_bank.play_at("wall_switch", _thing(what).global_position, -27.0, 1.5)


## What lies under this point of the window, "" for nothing.
func thing_at(point: Vector2) -> String:
	var best: String = ""
	var nearest: float = INF
	for what: String in THINGS:
		if not _offered.has(what):
			continue
		var middle: Vector3 = _middle_of(what)
		if camera.is_position_behind(middle):
			continue
		var on_screen: Vector2 = camera.unproject_position(middle)
		var reach: float = camera.unproject_position(middle + camera.global_basis.x * float(THINGS[what][2])).distance_to(on_screen)
		var away: float = point.distance_to(on_screen) / reach
		if away < 1.0 and away < nearest:
			nearest = away
			best = what
	return best


func _middle_of(what: String) -> Vector3:
	match what:
		"continue":
			return _thing(what).to_global(Vector3(0, 0.16, 0.14))
		"list":
			return Vector3(-0.617, 1.68, -2.70)
		"new":
			return _thing(what).to_global(Vector3(0, 0.16, 0.14))
		"settings":
			return _thing(what).to_global(Vector3(0, 0.075, 0.04))
		"quit":
			return _lamp.global_position
	return _thing(what).global_position


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var what: String = thing_at((event as InputEventMouseMotion).position)
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if what != "" else Input.CURSOR_ARROW)
		if what != "":
			pointed.emit(what)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var what: String = thing_at((event as InputEventMouseButton).position)
		if what != "":
			get_viewport().set_input_as_handled()
			chosen.emit(what)


func _process(delta: float) -> void:
	var share: float = 1.0 - exp(-delta / EASE)
	for what: String in _homes:
		if what == "quit":
			continue
		var thing: Node3D = _thing(what)
		thing.position = thing.position.lerp(_homes[what] + (THINGS[what][1] as Vector3 if what == _at else Vector3.ZERO), share)
	_mug.position = _thing("continue").position + MUG_ON_IT if _thing("continue").visible else _mug_home
	if _knob != null:
		_knob.position.z = lerpf(_knob.position.z, 0.004 if _at == "settings" else 0.0, share)
	# Whoever thinks of leaving has a hand on the lamp already: it goes down a little.
	var wanted: float = 0.0 if not _is_lit else 0.72 if _at == "quit" else 1.0
	_show_lamp(lerpf(_level, wanted, 1.0 - exp(-delta / (0.05 if not _is_lit else 0.12))))
	var size: Vector2 = get_viewport().get_visible_rect().size
	var mouse: Vector2 = (get_viewport().get_mouse_position() / size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
	_sway = _sway.lerp(mouse, 1.0 - exp(-delta / SWAY_TIME))
	_look()
	_sounds(delta)


func _look() -> void:
	camera.look_at_from_position(EYE + Vector3(_sway.x * SWAY.x, -_sway.y * SWAY.y, 0), LOOKS_AT + Vector3(_sway.x * SWAY.x * 0.4, -_sway.y * SWAY.y * 0.4, 0))


# ---------------------------------------------------------------------------
# The lamp and the sounds

func set_lamp(on: bool) -> void:
	if on == _is_lit:
		return
	_is_lit = on
	_bank.play_at("bed_lamp_click", _lamp.global_position, -8.0)


func _find_bulb() -> void:
	var model: Node = get_node("Firm/ArmLamp")
	for part: Node in [model] + model.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh == null:
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var material: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D
			if material != null and material.emission_enabled:
				var own: StandardMaterial3D = material.duplicate() as StandardMaterial3D
				mesh.set_surface_override_material(surface, own)
				_bulb.append(own)
				_bulb_energy.append(own.emission_energy_multiplier)


func _show_lamp(level: float) -> void:
	_level = level
	_lamp.light_energy = _lamp_energy * level
	_lamp.visible = level > 0.002
	_thrown_back.light_energy = _thrown_energy * level
	for i: int in _bulb.size():
		_bulb[i].emission_energy_multiplier = _bulb_energy[i] * level


func _begin_sounds() -> void:
	var outside: AudioStreamPlayer3D = RoomMix.voice("outside_low", RoomMix.looped("outside_low"), RoomMix.loop_db("outside_low") + 6.0)
	outside.position = Vector3(-1.95, 1.5, -1.6)
	add_child(outside)
	outside.play()


## The radiator ticks, and now and then there is some wind at the window. Each comes from where it is.
func _sounds(delta: float) -> void:
	_next_tick -= delta
	_next_wind -= delta
	if _next_tick <= 0.0:
		_next_tick = _luck.randf_range(1.2, 3.5) if _luck.randf() < 0.5 else _luck.randf_range(25.0, 70.0)
		_bank.play_at("radiator_click", (get_node("Family/Radiator") as Node3D).global_position, RoomMix.event_db("radiator"))
	if _next_wind <= 0.0:
		_next_wind = _luck.randf_range(35.0, 95.0)
		_bank.play_at("wind_gust", Vector3(-1.95, 1.5, -1.6), RoomMix.event_db("wind"))


func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
