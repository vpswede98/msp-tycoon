class_name ClinicNight
extends Node3D
## The clinic on a night in November: the lamps out, a street lamp through the blinds, the light in the tank, and the
## switch in the cupboard, that has a lot to do for a house where everybody has gone home.
##
## It is the node `Night` in the clinic, with the things that are only there then. It shows what it is told:
##   night.set_night(true)                        the lamps are out and it is November
##   night.set_busy({"k_switch": ["1", "4"]})     these ports work. {} and they are quiet, in the same frame
##   night.set_room_lights(true)                  somebody has found the switch by the entrance
##   night.set_night(true, 1.0)                   the morning after: grey, and it has snowed
##   night.set_night(false)                       an ordinary day, as if nothing had happened
## The sound of it is PlaceMix.set_disks(). What belongs together is called in the same frame.

const LEDS := 0.4                ## what the lamps on the devices give, for eyes that have been in the dark
const EXPOSURE := 1.8
const EXPOSURE_DAWN := 1.25
const LOW_DARK := 0.12           ## share of the flat light on Low
const LOW_AMBIENT := 0.02
const TANK := Vector2(0.25, 4.5) ## the light in the tank when it is alone: energy and reach

const GLOW_DEVICES: PackedStringArray = ["k_switch", "k_s24v"]
const GLOW := 0.055              ## what the lamps in the cupboard throw on the walls when they work
const STRIPE := 6.0             ## how much stronger it is in the gap of the door, for whoever stands in the passage
const GAP := 28.0                ## degrees the door stands open for all of it
const GLOW_IDLE := 0.010
## How long a port waits between two blinks, by how much it has to do: 1 a little, 3 all it can take.
const PAUSES: Array[Vector2] = [Vector2.ZERO, Vector2(0.50, 2.0), Vector2(0.12, 0.45), Vector2(0.05, 0.17)]
const BLINK := Vector2(0.03, 0.09)
const QUIET := 4.0               ## seconds after which one port at a time says that it is still there
const STILL_THERE := Vector2(2.0, 7.0)

## What little finds its way into the passage, the treatment room and the reception, so that doorways, the floor and the chair can be made out. The lamps on
## the switch are still what one sees first. Energy and reach.
const PASSAGE_DARK := Vector2(0.042, 2.8)
const NIGHT_BLUE := Color("8fa3c4")
const DIM: Array[Array] = [[Vector3(-1.75, 1.55, -1.90), 0.075, 3.4], [Vector3(0.45, 1.25, -1.45), 0.040, 2.2],
		[Vector3(-1.20, 1.75, 0.80), 0.034, 2.4], [Vector3(-0.25, 1.70, -2.55), 0.050, 1.9],
		[Vector3(1.42, 1.72, -2.78), 0.045, 1.2]]    ## inside the blinds, inside the door, over the desk
## in the reception, over the worktop in the treatment room, where the computer and the cables behind it have to be found, and in the cupboard in
## front of the shelf, so that sockets and plugs can be told apart. It is weaker there than what the lamps on the switch throw on the walls

const CANDLE := 0.16
const STREET := Color("ff8a2a")
const MORNING := Color("8fa9c4")
const BAG_FLOOR := Vector4(2.10, 0.0, 0.20, 80.0)      ## x, y, z, yaw
const BAG_CHAIR := Vector4(-0.02, 0.455, 3.44, 170.0)   ## on the chair beside hers
const ROCKER_TILT := 3.0

var _room: ClinicRoom
var _on: bool = false
var _dawn: float = 0.0
var _lit: bool = false           # the ceiling lamps
var _busy: Dictionary[String, float] = {}     # "device/port": seconds to its next blink
var _level: Dictionary[String, int] = {}      # the same: 1 to 3
var _devices: Dictionary[String, DeviceView] = {}
var _glow_wait: float = 0.0
var _quiet: float = 0.0
var _next_sign: float = 0.0
var _candle_on: bool = false
var _candle_level: float = 0.0
var _time: float = 0.0
var _forgetting: bool = false
var _rng := RandomNumberGenerator.new()

var _lights: Dictionary[String, Light3D] = {}
var _glasses: Array[StandardMaterial3D] = []
var _glass_energy: PackedFloat32Array = PackedFloat32Array()
var _tank_glass: StandardMaterial3D
var _tank_glass_energy: float = 0.0
var _pane: StandardMaterial3D    # the frosted glass in the entrance, that has the light of the stairs by day
var _pane_energy: float = 0.0
var _pane_colour: Color
var _tank_by_day := Vector2.ZERO
var _passage_by_day := Vector2.ZERO
var _passage_colour: Color
var _dim: Array[OmniLight3D] = []
var _rocker: Node3D
var _spots: Array[Interactable] = []


func _ready() -> void:
	_rng.seed = 20081121
	visible = false
	set_process(false)


# ---------------------------------------------------------------------------
# What the game uses

## November, a little before ten, and nobody has a lamp on. `dawn` goes from 0 to 1 the morning after. It can be called again
## with another dawn: only the light outside is changed then.
func set_night(on: bool, dawn: float = 0.0) -> void:
	_find()
	var entering: bool = on and not _on
	var leaving: bool = _on and not on
	if not on and not leaving:
		return
	_on = on
	var before: float = _dawn
	_dawn = clampf(dawn, 0.0, 1.0) if on else 0.0
	if entering:
		_room.held_day = true
		_room.show_clock(21, 55)
		_candle_on = false
		_candle_level = 0.0
		set_busy({})
		_quiet = 0.0
		_lit = true   # so that putting them out is a change
	visible = on
	_rocker.visible = on
	for spot: Interactable in _spots:
		spot.enabled = on
	if entering:
		(get_node("Candle") as Node3D).visible = false
		set_bag(false)
		set_screen(false)
	for light_name: String in ["StreetLight", "SwitchGlow", "StripeGlow", "CandleLight"]:
		_lights[light_name].visible = on and (light_name != "CandleLight" or _candle_on)
	_lights["EveningSun"].visible = not on
	var tank: OmniLight3D = _lights["AquariumLight"] as OmniLight3D
	tank.light_energy = TANK.x if on else _tank_by_day.x
	tank.omni_range = TANK.y if on else _tank_by_day.y
	_tank_glass.emission_energy_multiplier = _tank_glass_energy * (0.5 if on else 1.0)
	if not on:
		_pane.emission_energy_multiplier = _pane_energy
		_pane.albedo_color = _pane_colour
	set_process(on)
	if on:
		_show_outside()
		if entering:
			set_room_lights(false)
		else:
			_show_eyes()
			if absf(_dawn - before) > 0.2 or (_dawn != before and (_dawn == 0.0 or _dawn == 1.0)):
				_room.look_again()
		return
	_lights["RecScreenLight"].visible = false
	_busy.clear()
	_level.clear()
	set_room_lights(true)
	_room.held_day = false
	_room.show_clock(17, 20)
	_room.give_back_day()


func is_night() -> bool:
	return _on


## The switch by the entrance has all three ceiling lamps. The tube in the cupboard is on its door again when they are on.
func set_room_lights(on: bool) -> void:
	_find()
	if _lit == on and _room.lamps_out != on:
		return
	_lit = on
	_room.lamps_out = not on
	for light_name: String in ["WaitingLight", "ReceptionLight", "TreatmentLight", "UnderDeskFill"]:
		_lights[light_name].visible = on
	var passage: OmniLight3D = _lights["PassageFill"] as OmniLight3D
	passage.light_energy = _passage_by_day.x if on else PASSAGE_DARK.x
	passage.omni_range = _passage_by_day.y if on else PASSAGE_DARK.y
	passage.light_color = _passage_colour if on else NIGHT_BLUE
	for light: OmniLight3D in _dim:
		light.visible = not on
	for i: int in _glasses.size():
		_glasses[i].emission_energy_multiplier = _glass_energy[i] if on else 0.0
	_rocker.rotation_degrees.x = -ROCKER_TILT if on else ROCKER_TILT
	_room.low_level = 1.0 if on else LOW_DARK
	DeviceView.set_light_level(1.0 if on else LEDS)
	InArms.dark = 0.0 if on else 1.0
	_show_eyes()
	_room.follow_lamp(on)
	_room.look_again()
	_forget_bounced_light()


func has_room_lights() -> bool:
	return _lit


## One of her candles on the counter. It is put there with this, and stays there when it has gone out.
func set_candle(on: bool) -> void:
	_find()
	_candle_on = on
	var candle: Node3D = get_node("Candle") as Node3D
	candle.visible = candle.visible or on
	(candle.find_child("Flame", true, false) as Node3D).visible = on
	_lights["CandleLight"].visible = on
	if not on:
		_candle_level = 0.0
	_show_candle()
	_room.look_again()


## Which ports have traffic. {"k_switch": ["1", "4"]}, or port by port with how much, 0 to 3: {"k_switch/1": 3}. A port
## without a device is one of the switch in the cupboard. What is not in it stops now: no lamp has its last blink left over.
func set_busy(ports: Dictionary) -> void:
	_find()
	var wanted: Dictionary[String, int] = {}
	for key: Variant in ports:
		var what: Variant = ports[key]
		if what is Array or what is PackedStringArray:
			for port: Variant in what:
				wanted["%s/%s" % [key, port]] = 3
		else:
			wanted[str(key) if str(key).contains("/") else "k_switch/%s" % key] = clampi(int(what), 0, 3)
	for key: String in _busy.keys():
		if wanted.get(key, 0) == 0:
			_busy.erase(key)
			_level.erase(key)
			_put_out(key)
	for key: String in wanted:
		if wanted[key] == 0:
			continue
		_level[key] = wanted[key]
		if not _busy.has(key):
			_busy[key] = _rng.randf_range(0.0, PAUSES[wanted[key]].y)
	if _busy.is_empty():
		_quiet = 0.0
		_next_sign = QUIET + _rng.randf_range(0.0, 2.0)
	if _on and not _is_glowing():
		_rest_glow()


func is_busy() -> bool:
	return not _busy.is_empty()


## The screen in the reception is awake, and the wall behind it gets some of it.
func set_screen(on: bool) -> void:
	_find()
	_lights["RecScreenLight"].visible = on and _on


## Her bag: on the floor of the passage, or on the chair beside her.
func set_bag(beside_chair: bool) -> void:
	var to: Vector4 = BAG_CHAIR if beside_chair else BAG_FLOOR
	(get_node("Bag") as Node3D).transform = Transform3D(Basis(Vector3.UP, deg_to_rad(to.w)), Vector3(to.x, to.y, to.z))


## What the clock on the wall shows while the night has it: the story's own clock still stands at the evening.
func set_hour(hour: int, minute: int) -> void:
	_find()
	_room.show_clock(hour, minute)


# ---------------------------------------------------------------------------

func _find() -> void:
	if _room != null:
		return
	_room = get_parent() as ClinicRoom
	for light: Node in _room.get_node("Lights").get_children():
		if light is Light3D:
			_lights[light.name] = light as Light3D
	_lights["EveningSun"] = _room.get_node("Outside/EveningSun") as Light3D
	var tank: OmniLight3D = _lights["AquariumLight"] as OmniLight3D
	_tank_by_day = Vector2(tank.light_energy, tank.omni_range)
	var passage: OmniLight3D = _lights["PassageFill"] as OmniLight3D
	_passage_by_day = Vector2(passage.light_energy, passage.omni_range)
	_passage_colour = passage.light_color
	for one: Array in DIM:
		var light := OmniLight3D.new()
		light.light_color = NIGHT_BLUE
		light.light_energy = one[1]
		light.omni_range = one[2]
		light.light_specular = 0.0
		light.light_indirect_energy = 0.0
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		light.position = one[0]      # this node stands at the origin of the clinic
		_dim.append(light)
	for lamp: String in ["LampWaiting", "LampReception", "LampTreatment"]:
		_glasses.append(_own_material(_room.get_node("Lights/" + lamp).find_child("LampGlass", true, false) as MeshInstance3D))
		_glass_energy.append(_glasses[-1].emission_energy_multiplier)
	_tank_glass = _own_material(_room.get_node("Waiting/Aquarium").find_child("TankLamp", true, false) as MeshInstance3D)
	_tank_glass_energy = _tank_glass.emission_energy_multiplier
	_pane = _own_material(_room.get_node("Room/EntranceDoor").find_child("Pane", true, false) as MeshInstance3D)
	_pane_energy = _pane.emission_energy_multiplier
	_pane_colour = _pane.albedo_color
	_rocker = _room.get_node("Room/LightSwitch/Rocker") as Node3D
	for node: Node in _room.find_children("*", "Node3D", true, false):
		if node is DeviceView:
			_devices[(node as DeviceView).device_id] = node as DeviceView
	for path: String in ["Night/Note/ReadNote", "Room/LightSwitch/UseLight"]:
		_spots.append(_room.get_node(path) as Interactable)
	# The light of the candle comes from the middle of its flame.
	for part: String in ["Flame", "Wax", "Body"]:
		(get_node("Candle").find_child(part, true, false) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The same material is on other things: this one gets its own.
static func _own_material(part: MeshInstance3D) -> StandardMaterial3D:
	var own: StandardMaterial3D = part.get_active_material(0).duplicate() as StandardMaterial3D
	part.material_override = own
	return own


func _show_outside() -> void:
	var above: Color = SeasonLight.NIGHT_TOP.lerp(SeasonLight.DARK_TOP, _dawn)
	var edge: Color = SeasonLight.NIGHT_HORIZON.lerp(SeasonLight.DARK_HORIZON, _dawn)
	var below: Color = SeasonLight.NIGHT_GROUND.lerp(SeasonLight.DARK_GROUND, _dawn)
	var seen: Vector3 = (SeasonLight._seen(edge) * 0.6 + SeasonLight._seen(above) * 0.4) * 0.62
	_room.show_sky(above, edge, below, SeasonLight.NIGHT_TOWN.lerp(seen, _dawn), smoothstep(0.3, 0.5, _dawn))
	_pane.emission_energy_multiplier = _pane_energy * lerpf(0.04, 0.35, _dawn)
	_pane.albedo_color = Color(_pane_colour * lerpf(0.35, 0.8, _dawn), _pane_colour.a)
	# The street lamp goes out in the morning, and then it is the sky that comes in between the slats.
	_lights["StreetLight"].light_color = STREET.lerp(MORNING, smoothstep(0.4, 0.8, _dawn))


## The player's own copy of the environment has taken the room's place since the room was made, and may be changed again:
## it is asked for every time.
func _show_eyes() -> void:
	var dark: float = lerpf(EXPOSURE, EXPOSURE_DAWN, _dawn)
	_room.environment.tonemap_exposure = dark if _on and not _lit else 1.0


## The lamps' own glass is in the bounced light, and that does not notice when they go out. It starts again.
func _forget_bounced_light() -> void:
	var env: Environment = _room.environment
	if _forgetting or not env.sdfgi_enabled or not is_inside_tree():
		return
	_forgetting = true
	env.sdfgi_enabled = false
	await get_tree().process_frame
	await get_tree().process_frame
	_remember(env)


func _remember(env: Environment) -> void:
	if _forgetting:
		_forgetting = false
		# Low has none, and may have been chosen in the meantime.
		env.sdfgi_enabled = env.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR


func _process(delta: float) -> void:
	_time += delta
	_flicker(delta)
	_burn(delta)
	# What comes out through the gap of the cupboard's door follows what is on the walls in there.
	var gap: float = clampf(absf((_room.get_node("Room/CupboardDoor") as Node3D).rotation_degrees.y) / GAP, 0.0, 1.0)
	_lights["StripeGlow"].light_energy = _lights["SwitchGlow"].light_energy * STRIPE * gap
	_lights["StripeGlow"].light_color = _lights["SwitchGlow"].light_color
	# Low gives everything a flat light, and does so again whenever the settings are changed.
	var env: Environment = _room.environment
	if not _lit and env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and env.ambient_light_energy != LOW_AMBIENT:
		env.ambient_light_energy = LOW_AMBIENT


# ---------------------------------------------------------------------------
# The lamps on the switch

## Each port by itself, with pauses that never repeat. One long blink for all would make them beat in time.
func _flicker(delta: float) -> void:
	var most: int = 0
	for key: String in _busy:
		var at: PackedStringArray = key.split("/")
		if GLOW_DEVICES.has(at[0]) and _is_linked(key):
			most = maxi(most, _level[key])
		_busy[key] -= delta
		if _busy[key] <= 0.0:
			_blink(key, _rng.randf_range(BLINK.x, BLINK.y))
			_busy[key] = _rng.randf_range(PAUSES[_level[key]].x, PAUSES[_level[key]].y)
	for id: String in _devices:
		# A device lets all its lamps go on and off together, on one clock. Held at its start, each has its own blink.
		if is_busy() or _quiet > 0.0:
			_devices[id].set("_clock", -delta)
	if most > 0:
		_glow_wait -= delta
		if _glow_wait <= 0.0:
			_glow_wait = _rng.randf_range(0.04, 0.12) * (1.0 if most == 3 else 2.5)
			var glow: Light3D = _lights["SwitchGlow"]
			glow.light_energy = GLOW * _rng.randf_range(0.45, 1.0)
			glow.light_color = glow_colour(_rng.randf_range(0.35, 0.9))
	else:
		_rest_glow()
	if is_busy():
		return
	_quiet += delta
	if _quiet >= _next_sign:
		_next_sign = _quiet + _rng.randf_range(STILL_THERE.x, STILL_THERE.y)
		var linked: PackedStringArray = PackedStringArray()
		for port: String in _links("k_switch"):
			if _is_linked("k_switch/" + port):
				linked.append("k_switch/" + port)
		if not linked.is_empty():
			_blink(linked[_rng.randi_range(0, linked.size() - 1)], 0.06)


## Between the lamps for the link and those for the traffic, and paler than either: it comes back from a painted wall.
static func glow_colour(amber: float) -> Color:
	return DeviceView.LINK_GREEN.lerp(DeviceView.ACTIVITY_AMBER, amber).lerp(Color(0.82, 0.80, 0.70), 0.45)


func _is_glowing() -> bool:
	for key: String in _busy:
		if GLOW_DEVICES.has(key.get_slice("/", 0)) and _is_linked(key):
			return true
	return false


func _rest_glow() -> void:
	_lights["SwitchGlow"].light_energy = GLOW_IDLE
	_lights["SwitchGlow"].light_color = glow_colour(0.0)


## A port without a cable that reaches anything has no lamp to blink with.
func _blink(key: String, seconds: float) -> void:
	if _is_linked(key):
		_devices[key.get_slice("/", 0)].flash(key.get_slice("/", 1), seconds)


func _put_out(key: String) -> void:
	var device: DeviceView = _devices.get(key.get_slice("/", 0))
	if device == null:
		return
	var left: Dictionary = device.get("_flash_left")
	var port: String = key.get_slice("/", 1)
	if left.has(port):
		left[port] = 0.0


func _links(id: String) -> Dictionary:
	return _devices[id].get("_links") if _devices.has(id) else {}


func _is_linked(key: String) -> bool:
	return bool(_links(key.get_slice("/", 0)).get(key.get_slice("/", 1), false))


# ---------------------------------------------------------------------------
# The candle

func _burn(delta: float) -> void:
	if _candle_on:
		_candle_level = minf(_candle_level + delta / 0.6, 1.0)
		_show_candle()


## It stands indoors, in a pot: slow, and never much.
func _show_candle() -> void:
	var wave: float = 0.5 * sin(_time * 1.9) + 0.3 * sin(_time * 3.7 + 1.3) + 0.2 * sin(_time * 7.9 + 0.4)
	_lights["CandleLight"].light_energy = CANDLE * _candle_level * (1.0 + 0.08 * wave)
	(get_node("Candle").find_child("Flame", true, false) as Node3D).scale = Vector3(1.0, 1.0 + 0.10 * wave, 1.0) * maxf(_candle_level, 0.05)


## The lamps on the devices are the same everywhere, at home as well.
func _exit_tree() -> void:
	if _room == null:
		return
	DeviceView.set_light_level(1.0)
	InArms.dark = 0.0
	_room.environment.tonemap_exposure = 1.0
	_remember(_room.environment)
