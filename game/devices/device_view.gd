class_name DeviceView
extends Node3D
## The picture of one network device: where its ports are, and its lights.
## It shows what the simulation says. It never decides anything.

const LINK_GREEN := Color("4fe06a")
const ACTIVITY_AMBER := Color("f2a93b")
const BLINK_HZ := 11.0
const LIT_ENERGY := 3.5
## A light 4 mm wide is one dot on the screen from where the player stands. What spills on the
## panel round it, this wide, is what is seen from there.
const SPILL := 0.016
const SPILL_ENERGY := 1.0
const LINKS_AFTER := 1.7  ## seconds from the power to the first link
## Newer boxes that can stand in this one's place, hidden beside it from the start. Their
## ports are where the old one has them, so cables stay in. The old one is the child "Model".
const NEWER: Dictionary[String, String] = {"s24v": "ModelV", "r8": "ModelR8"}
## Lights that are simply on while the device runs.
const STEADY: Array[String] = ["Led_Power", "Led_Sys", "Led_Mode"]

@export var device_id: String = ""
## Port names in the order of the model's markers: Port_01 is port_names[0].
@export var port_names: PackedStringArray = PackedStringArray()
## Where a marker for this device stands, relative to this node.
@export var flag_offset: Vector3 = Vector3(0, 0.1, 0)
@export var display_name: String = ""

static var _lit_green: StandardMaterial3D
static var _lit_amber: StandardMaterial3D
static var _spill_green: StandardMaterial3D
static var _spill_amber: StandardMaterial3D
static var _spill_mesh: QuadMesh

var _markers: Dictionary[String, Node3D] = {}
var _link_leds: Dictionary[String, MeshInstance3D] = {}
var _act_leds: Dictionary[String, MeshInstance3D] = {}
var _tab_up: Dictionary[String, bool] = {}
var _flash_left: Dictionary[String, float] = {}
var _clock: float = 0.0
var _model: String = ""
var _mains: bool = true
var _plugged_in: bool = true
var _powered: bool = true
var _links: Dictionary[String, bool] = {}  # what the lights say, also while there is no power
var _waits: Dictionary[String, bool] = {}  # ports that the switch has shut, since another one leads to the same place
var _storm: Dictionary[String, bool] = {}  # ports with something on them that goes round and round
var _waking: Tween
var _case: AABB


## The box itself in its own metres, without the leads that go into it.
func case_box() -> AABB:
	if not _case.has_volume():
		for part: Node in find_children("*", "MeshInstance3D", true, false):
			var mesh := part as MeshInstance3D
			if mesh.mesh == null or mesh is CableRun or not mesh.is_visible_in_tree() or mesh.name == &"Spill":
				continue
			var here: AABB = (global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
			_case = here if not _case.has_volume() else _case.merge(here)
	return _case


func _ready() -> void:
	if _lit_green == null:
		_lit_green = _lit(LINK_GREEN)
		_lit_amber = _lit(ACTIVITY_AMBER)
		_spill_green = _spill(LINK_GREEN)
		_spill_amber = _spill(ACTIVITY_AMBER)
		_spill_mesh = QuadMesh.new()
		_spill_mesh.size = Vector2(SPILL, SPILL)
	for i: int in port_names.size():
		var port_name: String = port_names[i]
		var marker: Node3D = find_child("Port_%02d" % (i + 1), true, false) as Node3D
		if marker == null:
			push_error("%s: the model has no marker Port_%02d" % [device_id, i + 1])
			continue
		_markers[port_name] = marker
		_find_lights(self, i)
		var tab: Node3D = find_child("Tab_%02d" % (i + 1), true, false) as Node3D
		if tab != null:
			_tab_up[port_name] = (marker.global_transform.affine_inverse() * tab.global_position).y > 0.0
		var spot := Interactable.new()
		spot.kind = "port"
		spot.target = device_id + "/" + port_name
		# A lone socket has no neighbour to be taken for, so the aim need not be that good.
		spot.radius = 0.0105 if port_names.size() > 1 else 0.035
		spot.reach = 1.5
		spot.priority = 0
		spot.faces_out = true
		spot.name = "Port_" + port_name
		add_child(spot)
		spot.global_transform = marker.global_transform.orthonormalized()
	_light_steady(self)


func _process(delta: float) -> void:
	if not _storm.is_empty() and _powered and not _is_waking():
		# By the same clock for every box in the room, so that all of them flash at once.
		var together: bool = fmod(Time.get_ticks_msec() / 1000.0 * BLINK_HZ, 1.0) < 0.5
		for port_name: String in _storm:
			_light(_act_leds.get(port_name), _lit_amber if together else null)
			_light(_link_leds.get(port_name), _lit_green if together else null)
	if _flash_left.is_empty():
		return
	_clock += delta
	var on: bool = fmod(_clock * BLINK_HZ, 1.0) < 0.5
	for port_name: String in _flash_left.keys():
		_flash_left[port_name] -= delta
		var act: MeshInstance3D = _act_leds.get(port_name)
		if _storm.has(port_name):
			_flash_left.erase(port_name)
		elif _flash_left[port_name] <= 0.0:
			_flash_left.erase(port_name)
			_light(act, null)
		else:
			_light(act, _lit_amber if on else null)


## Show one of the boxes that can stand here: "s24v" or "r8", and anything else ("s24",
## "r5", "r5g") for the first one. Ports, cables and what can be clicked stay as they are.
## The lights go over to the new box as they were. Calling it again changes nothing.
func show_model(which: String) -> void:
	var wanted: String = which if NEWER.has(which) and has_node(NEWER[which]) else ""
	if wanted == _model:
		return
	_model = wanted
	var shown: String = NEWER.get(wanted, "Model")
	for box: String in ["Model"] + NEWER.values():
		var node: Node3D = get_node_or_null(box) as Node3D
		if node != null:
			node.visible = box == shown
	# "R5" or "R5G", which the game writes on the first router's type label.
	var printed: Node3D = get_node_or_null("ModelLabel") as Node3D
	if printed != null:
		printed.visible = wanted == ""
	var root: Node = get_node(shown)
	for i: int in port_names.size():
		var port_name: String = port_names[i]
		var was: MeshInstance3D = _link_leds.get(port_name)
		var act: MeshInstance3D = _act_leds.get(port_name)
		var on: bool = _links.get(port_name, false)
		_light(was, null)
		_light(act, null)
		_find_lights(root, i)
		set_link(port_name, on)
	_light_steady(root)


## Which box stands here: "s24v", "r8", or "" for the first one.
func shown_model() -> String:
	return _model


func _find_lights(root: Node, i: int) -> void:
	var led: MeshInstance3D = root.find_child("Led_%02d" % (i + 1), true, false) as MeshInstance3D
	var act: MeshInstance3D = root.find_child("Act_%02d" % (i + 1), true, false) as MeshInstance3D
	if led != null:
		_link_leds[port_names[i]] = led
	if act != null:
		_act_leds[port_names[i]] = act
	for lamp: MeshInstance3D in [led, act]:
		if lamp != null and _markers.has(port_names[i]):
			lamp.set_meta("out", (lamp.global_transform.affine_inverse() * _markers[port_names[i]].global_transform).basis.orthonormalized())


func _light_steady(root: Node) -> void:
	for light: String in STEADY:
		var led: MeshInstance3D = root.find_child(light, true, false) as MeshInstance3D
		if led != null:
			led.material_override = _lit_green if _powered else null


## A lamp on the front that is neither for power nor for a socket of its own, such as the one for light on a converter.
func show_front(light: String, on: bool) -> void:
	var led := find_child(light, true, false) as MeshInstance3D
	if led != null:
		led.material_override = _lit_green if on and _powered else null


## The same socket under the name that the rules have for it.
func rename_port(was: String, now: String) -> void:
	if was == now or not _markers.has(was):
		return
	port_names[port_names.find(was)] = now
	for by_name: Dictionary in [_markers, _link_leds, _act_leds, _tab_up, _links]:
		if by_name.has(was):
			by_name[now] = by_name[was]
			by_name.erase(was)
	var spot := get_node("Port_" + was) as Interactable
	spot.target = device_id + "/" + now
	spot.name = "Port_" + now


## A cable is fixed in this socket and ends somewhere else: that end is what is plugged into. `at` is the mouth there, and null is the socket itself again.
func lead_out(port_name: String, at: Node3D) -> void:
	if not _led_out.has(port_name):
		if at == null:
			return
		_led_out[port_name] = _markers[port_name]
	_markers[port_name] = at if at != null else _led_out[port_name]
	(get_node("Port_" + port_name) as Interactable).global_transform = _markers[port_name].global_transform.orthonormalized()
	if at == null:
		_led_out.erase(port_name)


var _led_out: Dictionary[String, Node3D] = {}


func has_port(port_name: String) -> bool:
	return _markers.has(port_name)


## The mouth of a socket in world space. +Z points out of the socket, +Y is the latch side.
func mouth(port_name: String) -> Transform3D:
	var xform: Transform3D = _markers[port_name].global_transform.orthonormalized()
	if not _tab_up.get(port_name, true):
		xform.basis = xform.basis * Basis(Vector3(0, 0, 1), PI)
	return xform


## Where a hand gets at the socket. It is the mouth, unless something is in the way of it.
func hand(port_name: String) -> Transform3D:
	return mouth(port_name)


func set_link(port_name: String, on: bool) -> void:
	_links[port_name] = on
	_light(_link_leds.get(port_name), (_lit_amber if _waits.has(port_name) else _lit_green) if on and _powered and not _is_waking() else null)


## The same from the port's entry in the state. A port that the switch has shut to break a ring has a steady amber lamp in place of the green one. One
## that something goes round and round on flashes, together with all the others.
func show_port(port_name: String, port: Dictionary) -> void:
	if bool(port.get("waits", false)):
		_waits[port_name] = true
	else:
		_waits.erase(port_name)
	if bool(port.get("storm", false)):
		_storm[port_name] = true
	elif _storm.erase(port_name):
		_light(_act_leds.get(port_name), null)
	set_link(port_name, bool(port.get("lit", port.get("link", false))))


## Light one small lamp in this colour, or put it out with null.
func _light(led: MeshInstance3D, lit: StandardMaterial3D) -> void:
	if led == null or led.material_override == lit:
		return
	led.material_override = lit
	var spill: MeshInstance3D = led.get_node_or_null("Spill") as MeshInstance3D
	if spill == null:
		if lit == null:
			return
		spill = MeshInstance3D.new()
		spill.name = "Spill"
		spill.mesh = _spill_mesh
		spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spill.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		led.add_child(spill)
		# Flat on the panel, just clear of the lamp itself.
		var out: Basis = led.get_meta("out", Basis.IDENTITY)
		spill.transform = Transform3D(out, led.mesh.get_aabb().get_center() + out.z * 0.0013)
	spill.material_override = _spill_amber if lit == _lit_amber else _spill_green
	spill.visible = lit != null


## Without power every light on it is out, whatever the network says. When the power comes
## back its own light is first, and the links follow when it has started.
func set_powered(on: bool, at_once: bool = false) -> void:
	_mains = on
	_switch_power(_mains and _plugged_in, at_once)


## Put away on a shelf, it has no lead. The power coming back does not light it either.
func set_plugged_in(plugged_in: bool) -> void:
	_plugged_in = plugged_in
	_switch_power(_mains and _plugged_in, true)


func _switch_power(on: bool, at_once: bool) -> void:
	if on == _powered:
		return
	_powered = on
	if _waking != null:
		_waking.kill()
	_waking = null
	_flash_left.clear()
	for act: MeshInstance3D in _act_leds.values():
		_light(act, null)
	# The first box and the newer one beside it, whichever of them is shown.
	_light_steady(self)
	for newer: String in NEWER.values():
		if has_node(newer):
			_light_steady(get_node(newer))
	if on and not at_once and not _links.is_empty() and is_inside_tree():
		_waking = create_tween()
		_waking.tween_interval(LINKS_AFTER)
		_waking.tween_callback(_wake)
	_show_links()


func is_powered() -> bool:
	return _powered


func _is_waking() -> bool:
	return _waking != null


func _wake() -> void:
	_waking = null
	_show_links()


func _show_links() -> void:
	for port_name: String in _links:
		set_link(port_name, _links[port_name])


## Blink the activity light, because traffic really passed through this port.
func flash(port_name: String, seconds: float) -> void:
	if _act_leds.has(port_name) and _powered:
		_flash_left[port_name] = maxf(seconds, _flash_left.get(port_name, 0.0))


func flag_position() -> Vector3:
	return global_transform * flag_offset


## How strongly every device light shines. In a dark room the same lamp would only be a white
## dot, so the night turns this down until its colour is seen. 1.0 is the evening.
static func set_light_level(level: float) -> void:
	for material: StandardMaterial3D in [_lit_green, _lit_amber]:
		if material != null:
			material.emission_energy_multiplier = LIT_ENERGY * level
	for material: StandardMaterial3D in [_spill_green, _spill_amber]:
		if material != null:
			material.albedo_color.a = SPILL_ENERGY * level


## Light on the panel round a small lamp: added to what is there, and gone at its edge.
static func _spill(colour: Color) -> StandardMaterial3D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.22, 0.5, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 32
	texture.height = 32
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_texture = texture
	material.albedo_color = Color(colour, SPILL_ENERGY)
	material.disable_receive_shadows = true
	material.disable_fog = true
	return material


static func _lit(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.emission_enabled = true
	material.emission = colour
	material.emission_energy_multiplier = LIT_ENERGY
	return material
