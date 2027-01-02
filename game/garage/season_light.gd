class_name SeasonLight
extends Node
## The light outside follows the calendar, and on purpose more than the real sky does.
## The game starts in the blue dark of a January afternoon. Every week there is more
## sun, and by early summer it is light whenever the owner comes out to the garage.
## From September it goes the other way: less light, dry grass, and then the first snow.
## How much light a day has (amount_for) and what lies on the ground (ground_for) are two
## things. In spring they follow each other. In autumn it gets dark long before it snows.
## Only what is outside changes. The lamp on the bench stays the warm place in the room.
##
## set_night() is the other time of day: twenty past two. Nothing comes in but a little of
## the street light, every lamp in the room is off, and what is left is the lights and
## screens of the devices. set_tube() is the switch on the wall. It works at any hour.

##
## set_power() is the power cut. Then the switch on the wall moves and nothing comes of it.
## The house has one circuit (the ceiling light) and the bench another (the power strip), so
## a generator can bring back some of the things and not the others.

signal tube_changed(on: bool)  ## when the tubes are really lit or out, for the sound
signal thing_powered(thing: String, on: bool)  ## one thing got its power back, or lost it
signal power_settled  ## the last thing of a set_power() has started

## Everything set_power() knows, in the order it comes back, with the wait before each.
const LAST_CANDLE_DAY := 3  # Thursday 31 January; day 0 is Monday the 28th
const POWER_ORDER: Dictionary[String, float] = {
	"street": 0.0, "tube": 0.15, "strip": 0.35, "radiator": 0.2, "fibre": 0.55, "router": 0.3, "router5": 0.45,
	"switch8": 0.25, "switch": 0.7, "server": 0.9, "pc1": 1.1, "pc2": 0.8,
}

## Days from the first evening until it is full daylight.
const DAYS_TO_SUMMER := 110.0

## The autumn, in days from the first of January. Everything before it is as the spring left it.
const LIGHT_FALLS := 244.0     # 1 September
const LIGHT_GONE := 330.0      # the last week of November
const GRASS_FADES := Vector2(262.0, 306.0)
const LATE_GRASS := 0.25       # what is left of the green in November, before it snows
const DEEP_WINTER := Vector2(335.0, 350.0)  # the first half of December: from thin snow to that of January
const FIRST_SNOW_MELT := 0.12  # one night's snow is thin
const FIRST_FROST := 0.35      # and there is no more than this on the pane before December
const SNOW_BY: Array[int] = [11, 22]  # month and day. It has come by then, whatever has happened

## From this much light the snow goes grey and the eaves begin to drip, and from the next it is gone.
const THAW_FROM := 0.30
const THAW_TO := 0.52

## The leaves, in days from the first of January.
const LEAVES_OPEN := 130.0   # 11 May
const LEAVES_OUT := 150.0    # the end of May
const LEAVES_TURN := 255.0   # the middle of September
const LEAVES_FALL := 272.0   # the last days of September
const LEAVES_GONE := 300.0   # the end of October

## How much light there is at ten on a winter morning: a grey sky, and no dusk left at its edge.
const MORNING := 0.62
## It is full day when the sun stands between these, in degrees over the edge, and dark when it is this far under it.
const DAY_AT := Vector2(2.0, 10.0)
const DARK_AT := Vector2(0.5, 7.5)
## The window looks west. Before the sun has come round this far it doesn't shine in, in radians from south toward west.
const SHINES_IN := Vector2(0.35, 0.75)
const SUN_MOVES := 2.5  ## seconds, when some time has gone
## Where the town lies, in degrees, and the days between which the clocks are an hour ahead in 2008.
const PLACE_NORTH := 60.6
const PLACE_EAST := 17.0
const SUMMER_TIME := Vector2(89.0, 299.0)

const DARK_TOP := Color("142743")
const DARK_HORIZON := Color("4a74a3")
const DARK_GROUND := Color("0c1420")
const DARK_SUN := Color("5f86b8")
const BRIGHT_TOP := Color("5f9add")
const BRIGHT_HORIZON := Color("c4dbed")
const BRIGHT_GROUND := Color("6d7f8f")
const BRIGHT_SUN := Color("fff1d6")
const SNOW := Color("c3cfdb")
const THAW := Color("8f9488")   # old snow with the gravel coming through
const STRAW := Color("7d7454")  # last summer's grass, when it has dried
const GRASS := Color("5d7742")
const NIGHT_GRASS := Color("34362d")
const DUSK_HORIZON := Color("d99a6c")  # the band of colour while the sun is near the edge

## What the open sky gives everything outside, as a share of how bright it looks. The rest of
## the garden's light is the sun and the street light.
const SKY_SHARE_DARK := 0.62
const SKY_SHARE_BRIGHT := 0.30
const NIGHT_GLIMMER := Vector3(0.0290, 0.0345, 0.0440)  ## it is never quite black under the sky
const LAMP_GLASS := Color("ff8a2a")                     ## a street lamp's glass while it burns
const NIGHT_TOWN := Vector3(0.0440, 0.0425, 0.0440)     ## the same while the town has power: its lamps on the clouds

const NIGHT_TOP := Color("04060b")
const NIGHT_HORIZON := Color("0a0f18")
const NIGHT_GROUND := Color("030405")
const NIGHT_STREET := 0.13       ## how much of the street light is left at that hour
const NIGHT_AMBIENT := 0.02      ## Low, where the ambient light is a flat colour
const NIGHT_FILL := 0.022        ## so that the door end is dark and not a hole
const NIGHT_FILL_AT := Vector3(-0.2, 1.9, 1.2)
## The same nearer the garage door, on a night when somebody has to find it. Without power in the street there is none of it.
const DOOR_FILL := 0.055
const DOOR_FILL_AT := Vector3(-0.2, 1.7, 1.9)
const DOOR_FILL_REACH := 2.6
const NIGHT_LEDS := 0.4
const NIGHT_EXPOSURE := 1.6     ## eyes that have been in the dark for a while
const NIGHT_SCREENS := 0.32      ## what it seems to give, once the eyes have opened for it
const NIGHT_SCREEN_REACH := 3.0  ## in the dark it is seen further into the room
const NIGHT_SCREEN_SIZE := 0.16  ## a screen is wide: its shadows have no edge
## A cold tube does not come on at once. For each of the two: [seconds after the switch, how
## bright]. tube_start in tools/audio/make_sounds.py ticks at the same moments.
const TUBE_START: Array[Array] = [
	[[0.12, 0.45], [0.17, 0.0], [0.66, 0.6], [0.72, 0.0], [1.28, 0.35], [1.36, 0.75], [2.6, 1.0]],
	[[0.31, 0.35], [0.36, 0.0], [1.02, 0.5], [1.08, 0.0], [1.74, 0.3], [1.82, 0.7], [3.2, 1.0]],
]
const TUBE_START_SECONDS := 3.2

const STRIP_UNLIT := Color("431208")

var _sky: ProceduralSkyMaterial
var _environment: Environment
var _sun: DirectionalLight3D
var _street: Array[Light3D] = []
var _street_energy: Array[float] = []
var _head: MeshInstance3D
var _flicker: bool = false
var _sag: float = 1.0
var _sag_clock: float = 0.0
var _ground: StandardMaterial3D
var _lies: Vector3 = Vector3.ZERO  # what is on it: see ground_for()
var _sill_snow: Node3D
var _heaps: Node3D
var _outside: Array[ShaderMaterial] = []  # the garden and the street
var _kitchen: ShaderMaterial              # the neighbour's lit windows
var _kitchen_lamp: float = 0.0
var _glass: ShaderMaterial
var _candles: Array[Node3D] = []
var _day: int = 0
var _morning: bool = false  ## a day that begins at ten, and not when the others have gone home
var _amount: float = 0.0
var _hour: float = -1.0       ## what the clock was last set to, and what the light shows, which comes after it
var _seen_hour: float = -1.0
var _hour_tween: Tween
var _tween: Tween
var _night: float = 0.0
var _up_late: bool = false  ## night outside, but somebody is awake in here and at the house
var _night_tween: Tween
var _tube_on: bool = true   # the switch on the wall
var _tube_lit: bool = true  # and what comes of it: they are lit, or on their way
var _dead: Dictionary[String, bool] = {}  # things without power
var _power_tween: Tween
var _waiting: PackedStringArray = PackedStringArray()
var _room: Node
var _wall_switch: Node
var _screen_of: Dictionary[Light3D, float] = {}  # how bright the screen behind this light is
var _strip_glow: Array[StandardMaterial3D] = []
var _strip_colour: Color
var _key_glow: Dictionary[String, Array] = {}  # the num lock lamps, by the PC they belong to
var _heater_glow: Array[StandardMaterial3D] = []
var _tubes: Array[float] = [1.0, 1.0]  # how bright each of the two is now
var _tube_time: float = INF            # seconds since the switch, while they start
var _tube_lights: Array[Light3D] = []  # the first belongs to the first tube, and so on
var _lamps: Array[Light3D] = []        # every other lamp in the room: out at night
var _stand_ins: Array[Light3D] = []    # what the tubes throw back, where a light stands in for it
var _screens: Array[OmniLight3D] = []
var _energy: Dictionary[Light3D, float] = {}
var _reach: Dictionary[Light3D, float] = {}
var _shadowed: Dictionary[Light3D, bool] = {}
var _size: Dictionary[Light3D, float] = {}
var _tube_glow: Array[StandardMaterial3D] = []
var _lamp_glow: Array[StandardMaterial3D] = []
var _glow_energy: Dictionary[StandardMaterial3D, float] = {}
var _probe: ReflectionProbe
var _fill: OmniLight3D  # what eyes used to the dark make out where no light reaches
var _door_fill: OmniLight3D
var _exposure: float = 1.0
var _ambient: float = 0.0
var _still: bool = false   # nobody is in the garage to see it
var _missed: bool = false  # and something has changed in the meantime
var _leds: float = 1.0     # how strongly the lights on the devices shine in here
var _dark: float = 0.0     # and how dark it is for whoever stands here: 1 at night with the tubes out

## The day of the story it snowed for the first time: the one after the night at the clinic. -1 before that night is over.
## Every room and every sound asks here, so it is never winter in one place and autumn in the next.
static var first_snow: int = -1


## `room` is the garage scene. Call once before the first set_day().
func setup(room: Node) -> void:
	var world: WorldEnvironment = room.find_child("WorldEnvironment", true, false) as WorldEnvironment
	_environment = world.environment
	_sky = _environment.sky.sky_material as ProceduralSkyMaterial
	_sun = room.find_child("DuskLight", true, false) as DirectionalLight3D
	for light_name: String in ["StreetLight", "StreetLightPool", "StreetLampLight"]:
		var light: Light3D = room.find_child(light_name, true, false) as Light3D
		if light != null:
			_street.append(light)
			_street_energy.append(light.light_energy)
	_head = room.find_child("StreetLightHead", true, false) as MeshInstance3D
	# The snow outside is one material: its own copy here, so the saved scene keeps winter.
	var snow: MeshInstance3D = room.find_child("Snow", true, false) as MeshInstance3D
	if snow != null and snow.material_override is StandardMaterial3D:
		_ground = snow.material_override.duplicate() as StandardMaterial3D
		for snowy: String in ["Snow", "SnowOnSill"]:
			var mesh: MeshInstance3D = room.find_child(snowy, true, false) as MeshInstance3D
			if mesh != null:
				mesh.material_override = _ground
	_sill_snow = room.find_child("SnowOnSill", true, false) as Node3D
	_heaps = room.find_child("StreetHeaps", true, false) as Node3D
	_find_outside(room.get_node_or_null("Outside"))
	for candle_name: String in ["AdventCandlestick", "CandlestickLight", "CandleCord"]:
		var candle: Node3D = room.find_child(candle_name, true, false) as Node3D
		if candle != null:
			_candles.append(candle)
	var window: Node = room.find_child("Window", true, false)
	var pane: MeshInstance3D = window.find_child("Glass", true, false) as MeshInstance3D if window != null else null
	if pane != null and pane.get_active_material(0) is ShaderMaterial:
		_glass = pane.get_active_material(0).duplicate() as ShaderMaterial
		pane.material_override = _glass
	_find_lamps(room)


## What the garden and the street are made of now, for a copy of them somewhere else.
func outside_materials() -> Array:
	return _outside


## The graphics level was changed: some lamps throw a shadow only on the higher ones.
func show_level() -> void:
	_show(_amount)


## Everything in the room that gives light, sorted by what turns it off.
func _find_lamps(room: Node) -> void:
	_room = room
	_wall_switch = room.find_child("WallSwitch", true, false)
	_exposure = _environment.tonemap_exposure
	_fill = OmniLight3D.new()
	_fill.name = "NightFill"
	_fill.light_color = DARK_SUN
	_fill.light_specular = 0.0
	_fill.light_indirect_energy = 0.0
	_fill.light_volumetric_fog_energy = 0.0
	_fill.omni_range = 5.0
	_fill.omni_attenuation = 0.6
	_fill.position = NIGHT_FILL_AT
	_fill.visible = false
	add_child(_fill)
	_door_fill = _fill.duplicate() as OmniLight3D
	_door_fill.name = "DoorFill"
	_door_fill.omni_range = DOOR_FILL_REACH
	_door_fill.position = DOOR_FILL_AT
	add_child(_door_fill)
	_probe = room.find_child("RoomReflections", true, false) as ReflectionProbe
	_tube_lights = _lights_named(room, ["TubeLight1", "TubeLight2"])
	_lamps = _lights_named(room, ["ArmLampLight", "HandLampLight", "CandlestickLight", "DoorLampLight"])
	_stand_ins = _lights_named(room, ["ByTheDoorLight", "AlongTheWallLight", "ByTheDrawingsLight"])
	var visitor: Node = room.find_child("Micke", true, false)
	if visitor != null:
		for light: Node in visitor.find_children("*", "Light3D", true, false):
			_stand_ins.append(light as Light3D)
			_energy[light as Light3D] = (light as Light3D).light_energy
	for light: Light3D in _lights_named(room, ["ScreenLight", "TubeScreenLight"]):
		_screens.append(light as OmniLight3D)
		_reach[light] = (light as OmniLight3D).omni_range
		_shadowed[light] = bool(light.get_meta(LampShadows.WANTED, light.shadow_enabled))
		_screen_of[light] = 1.0
		var monitor: Node = room.find_child("Pc1Monitor" if light.name == &"ScreenLight" else "Pc2Monitor", true, false)
		if monitor != null:
			monitor.connect("lit_changed", _on_screen_lit.bind(light))
		_size[light] = light.light_size
	for tube: String in ["Tube_A", "Tube_B"]:
		_tube_glow.append_array(_glow_of(room.find_child(tube, true, false)))
	for lamp: String in ["ArmLamp", "HandLamp", "AdventCandlestick", "DoorLamp"]:
		_lamp_glow.append_array(_glow_of(room.find_child(lamp, true, false)))
	# The bulb is inside the globe, which must not shade the room.
	var globe: Node = room.find_child("DoorLamp", true, false)
	if globe != null:
		JoinedShadow.none(globe)
	_strip_glow = _glow_of(room.find_child("PowerStrip", true, false))
	_strip_colour = _strip_glow[0].albedo_color
	_heater_glow = _glow_of(room.find_child("Radiator", true, false))
	_key_glow["pc1"] = _glow_of(room.find_child("Pc1Keyboard", true, false))
	_key_glow["pc2"] = _glow_of(room.find_child("Pc2Keyboard", true, false))


## What is outside is lit by its own shader. Its materials are copied, so that the saved ones
## keep January.
func _find_outside(outside: Node) -> void:
	if outside == null:
		return
	var copies: Dictionary[Material, ShaderMaterial] = {}
	for part: Node in outside.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		var from: ShaderMaterial = mesh.get_active_material(0) as ShaderMaterial
		if from == null or from.shader == null:
			continue
		if not copies.has(from):
			copies[from] = from.duplicate() as ShaderMaterial
			_outside.append(copies[from])
		mesh.material_override = copies[from]
		if mesh.name == &"NeighbourWindow":
			_kitchen = copies[from]
			# Without a screen to draw on there are no shaders, and nothing to read.
			var lamp: Variant = RenderingServer.shader_get_parameter_default(_kitchen.shader.get_rid(), "lamp")
			_kitchen_lamp = float(lamp) if lamp != null else 0.0


func _lights_named(room: Node, names: Array[String]) -> Array[Light3D]:
	var found: Array[Light3D] = []
	for light_name: String in names:
		var light: Light3D = room.find_child(light_name, true, false) as Light3D
		if light != null:
			found.append(light)
			_energy[light] = light.light_energy
	return found


## The glowing materials of a lamp. Each lamp gets its own copy, so that one can go out.
func _glow_of(lamp: Node) -> Array[StandardMaterial3D]:
	var found: Array[StandardMaterial3D] = []
	if lamp == null:
		return found
	for part: Node in [lamp] + lamp.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = part as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var material: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D
			if material == null or not material.emission_enabled:
				continue
			var own: StandardMaterial3D = material.duplicate() as StandardMaterial3D
			mesh.set_surface_override_material(surface, own)
			_glow_energy[own] = own.emission_energy_multiplier
			found.append(own)
	return found


## Takes the first snow from the story. `firm` is the firm in the state. The morning Marja-Leena sees it is the one after
## the evening the night is done, however many evenings it took. Without that night it is forgotten again, so another
## game does not get this one's snow.
static func follow(firm: Dictionary) -> void:
	var done: Dictionary = (firm.get("care", {}) as Dictionary).get("done", {})
	first_snow = int(done[Care.NIGHT]) + 1 if done.has(Care.NIGHT) else -1


## How much of the summer light a day has, 0 to 1. It rises slowly at first, and falls from September.
## It says nothing about what lies on the ground.
static func amount_for(day: int) -> float:
	var in_year: float = _day_of_year(day)
	if in_year >= LIGHT_FALLS:
		return 1.0 - smoothstep(LIGHT_FALLS, LIGHT_GONE, in_year)
	var t: float = clampf((in_year - 27.0) / DAYS_TO_SUMMER, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## From the middle of September to the end of the year.
static func is_late(day: int) -> bool:
	return _day_of_year(day) >= LEAVES_TURN


## True from the first snow to the end of the year. The snow of January and its thaw are in ground_for().
static func snow_lies(day: int) -> bool:
	if not is_late(day):
		return false
	var year: int = int(GameDate.of(day)["year"])
	var from: int = GameDate.day_of(year, SNOW_BY[0], SNOW_BY[1])
	if first_snow >= 0 and is_late(first_snow) and int(GameDate.of(first_snow)["year"]) == year:
		from = mini(from, first_snow)
	return day >= from


## What is on the ground: x is how grey the snow is, y how much of it has gone (0 none, 1 all but the heaps), z how green
## the grass is. In spring the light decides it.
static func ground_for(day: int) -> Vector3:
	if not is_late(day):
		var amount: float = amount_for(day)
		return Vector3(smoothstep(0.3, 0.5, amount), smoothstep(0.20, 0.62, amount), smoothstep(0.45, 0.7, amount))
	var in_year: float = _day_of_year(day)
	if snow_lies(day):
		return Vector3(0.0, FIRST_SNOW_MELT * (1.0 - smoothstep(DEEP_WINTER.x, DEEP_WINTER.y, in_year)), 0.0)
	return Vector3(1.0, 1.0, lerpf(1.0, LATE_GRASS, smoothstep(GRASS_FADES.x, GRASS_FADES.y, in_year)))


## The colour of a lawn seen from afar, with `ground` as ground_for() gives it.
static func lawn_for(day: int, ground: Vector3) -> Color:
	return SNOW.lerp(STRAW if is_late(day) else THAW, ground.x).lerp(GRASS, ground.z)


## What the cars drive on: "snow", "wet" or "dry". Only the thaw makes it wet.
static func road_for(day: int) -> String:
	if is_late(day):
		return "snow" if snow_lies(day) else "dry"
	var amount: float = amount_for(day)
	return "snow" if amount < THAW_FROM else ("wet" if amount < THAW_TO else "dry")


## The eaves drip in spring, never in October.
static func is_thawing(day: int) -> bool:
	return road_for(day) == "wet"


## How much frost there is on the pane, 0 to 1.
static func frost_for(day: int) -> float:
	return _frost(day, amount_for(day))


static func _frost(day: int, amount: float) -> float:
	var most: float = lerpf(FIRST_FROST, 1.0, smoothstep(DEEP_WINTER.x, DEEP_WINTER.y, _day_of_year(day))) if is_late(day) else 1.0
	return minf(1.0 - smoothstep(0.12, 0.38, amount), most)


## Ploughed heaps by the drive take a winter to make: none from the summer until December.
static func has_heaps(day: int) -> bool:
	var in_year: float = _day_of_year(day)
	return in_year < LIGHT_FALLS or in_year >= DEEP_WINTER.x


## How many of the leaves are out, 0 to 1. The birches and the apple trees of Gästrikland open in the middle of May,
## and in October they let go. Not the same as the light: that comes back long before the leaves do.
static func leaves_for(day: int) -> float:
	var in_year: float = _day_of_year(day)
	return smoothstep(LEAVES_OPEN, LEAVES_OUT, in_year) * (1.0 - smoothstep(LEAVES_FALL, LEAVES_GONE, in_year))


## How far the leaves have turned, 0 to 1.
static func autumn_for(day: int) -> float:
	return smoothstep(LEAVES_TURN, LEAVES_GONE - 8.0, _day_of_year(day)) if _day_of_year(day) < LEAVES_GONE else 0.0


## 0 is the first of January. Day 0 of the game is 28 January 2008.
static func _day_of_year(day: int) -> float:
	return fposmod(float(day) + 27.0, 365.25)


## Where the sun stands over Gästrikland on this day of the game, at this hour of the clock on the wall: its way
## round in radians from south toward west, and its height over the edge in degrees. Summer time is counted in.
static func sun_at(day: int, hour: float) -> Vector2:
	var date: float = _day_of_year(day)
	var tilt: float = deg_to_rad(-23.44) * cos(TAU * (date + 10.5) / 365.25)
	var round_sun: float = TAU * (date - 80.0) / 365.25
	var minutes: float = 9.87 * sin(2.0 * round_sun) - 7.53 * cos(round_sun) - 1.5 * sin(round_sun)
	var ahead: float = (2.0 if date >= SUMMER_TIME.x and date < SUMMER_TIME.y else 1.0) - PLACE_EAST / 15.0
	var turn: float = TAU * (hour - ahead + minutes / 60.0 - 12.0) / 24.0
	var north: float = deg_to_rad(PLACE_NORTH)
	var height: float = asin(sin(north) * sin(tilt) + cos(north) * cos(tilt) * cos(turn))
	return Vector2(atan2(sin(turn), cos(turn) * sin(north) - tan(tilt) * cos(north)), rad_to_deg(height))


## How much of a day there is outside at this hour, and how much of it has gone again after sunset. Both 0 to 1.
static func daylight_at(day: int, hour: float) -> float:
	return smoothstep(DAY_AT.x, DAY_AT.y, sun_at(day, hour).y)


static func darkness_at(day: int, hour: float) -> float:
	return smoothstep(DARK_AT.x, DARK_AT.y, -sun_at(day, hour).y)


func set_day(day: int, seconds: float = 0.0) -> void:
	_day = day
	var wanted: float = _light_of(day)
	var lies: Vector3 = ground_for(day)
	if _tween != null:
		_tween.kill()
	if seconds <= 0.0 or not is_inside_tree():
		_lies = lies
		_show(wanted)
		return
	_tween = create_tween()
	_tween.tween_property(self, "_lies", lies, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_method(_show, _amount, wanted, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Ten in the morning, or back to the evening: the sky is grey, the street light is out, and the sun is on the other side of the house.
func set_morning(on: bool) -> void:
	if on == _morning:
		return
	_morning = on
	if _tween != null:
		_tween.kill()
	_show(_light_of(_day))


## The clock on the wall. Some work has been done, and the light has gone on meanwhile. Another evening is there at once.
func set_clock(minutes: int) -> void:
	var hour: float = minutes / 60.0
	var was: float = _hour
	if is_equal_approx(was, hour):
		return
	_hour = hour
	if _hour_tween != null:
		_hour_tween.kill()
	if was < 0.0 or hour < was or hour - was > 3.0 or _still or not is_inside_tree():
		_show_hour(hour)
		_look_again()
		return
	_hour_tween = create_tween()
	_hour_tween.tween_method(_show_hour, _seen_hour, hour, SUN_MOVES).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hour_tween.tween_callback(_look_again)


func _show_hour(hour: float) -> void:
	_seen_hour = hour
	_show(_amount)


## What `amount` of the year's light is at this hour: day while the sun is up, and after it the blue dusk of a January afternoon.
func _by_the_clock(amount: float) -> float:
	if _seen_hour < 0.0 or _morning:
		return amount
	return maxf(amount, MORNING * daylight_at(_day, _seen_hour)) * (1.0 - darkness_at(_day, _seen_hour))


func _light_of(day: int) -> float:
	return maxf(amount_for(day), MORNING) if _morning else amount_for(day)


## Twenty past two in the night, or back to the evening. Going into the night puts the
## tubes out, and coming back lights them. With `seconds` it goes slowly.
func set_night(on: bool, seconds: float = 0.0) -> void:
	set_tube(not on, false)
	if _night_tween != null:
		_night_tween.kill()
	if seconds <= 0.0 or not is_inside_tree():
		_show_night(1.0 if on else 0.0)
		_look_again()
		_forget_bounced_light()
		return
	_night_tween = create_tween()
	_night_tween.tween_method(_show_night, _night, 1.0 if on else 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_night_tween.tween_callback(_look_again)


## Eleven in the evening with work to do: dark outside, and every lamp in here lit.
func set_late(on: bool) -> void:
	if on == _up_late:
		return
	_up_late = on
	set_night(on)
	set_tube(true, false)


## The player is somewhere else. Nothing moves in here, and what is changed meanwhile shows when he
## is back. The lights on devices are the same everywhere: elsewhere they shine as in the evening.
func set_still(on: bool) -> void:
	if on == _still:
		return
	_still = on
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	DeviceView.set_light_level(1.0 if on else _leds)
	InArms.dark = 0.0 if on else _dark
	if on:
		_fill.visible = false
		_door_fill.visible = false
		return
	_fill.visible = _fill.light_energy > 0.00001
	_door_fill.visible = _door_fill.light_energy > 0.00001
	if _missed:
		_missed = false
		_show(_amount)
	_look_again()


func is_night() -> bool:
	return _night > 0.5


## The ceiling light. With `starting` it comes on the way old tubes do in the cold.
## Without power only the switch remembers it, and they come on when the power does.
func set_tube(on: bool, starting: bool = true) -> void:
	_tube_on = on
	_light_tubes(starting)


func _light_tubes(starting: bool) -> void:
	var on: bool = _tube_on and has_power("tube")
	if on == _tube_lit and (_tube_time == INF or starting):
		return
	_tube_lit = on
	_tube_time = 0.0 if on and starting and is_inside_tree() else INF
	if _tube_time == INF:
		_tubes.fill(1.0 if on else 0.0)
		_show(_amount)
		_look_again()
		tube_changed.emit(on)


## Whether there is light from the ceiling. The switch can be on without it.
func is_tube_on() -> bool:
	return _tube_lit


func is_switch_on() -> bool:
	return _tube_on


## Cut the power or give it back, to everything or only to `what` (names from POWER_ORDER).
## It is lost all at once. It comes back one thing after the other, unless `at_once`.
func set_power(on: bool, what: PackedStringArray = PackedStringArray(), at_once: bool = false) -> void:
	if _power_tween != null:
		# Whatever was still waiting for its turn has it now.
		_power_tween.kill()
		_power_tween = null
		for thing: String in _waiting:
			_set_thing(thing, true, true)
		_waiting.clear()
	var things: PackedStringArray = PackedStringArray()
	for thing: String in POWER_ORDER:
		if what.is_empty() or what.has(thing):
			things.append(thing)
	if not on or at_once or not is_inside_tree():
		for thing: String in things:
			_set_thing(thing, on, true)
		_look_again()
		power_settled.emit()
		return
	_power_tween = create_tween()
	for thing: String in things:
		if has_power(thing):
			continue
		_waiting.append(thing)
		_power_tween.tween_interval(maxf(POWER_ORDER[thing], 0.01))
		_power_tween.tween_callback(_next_thing.bind(thing))
	_power_tween.tween_interval(2.0)
	_power_tween.tween_callback(_all_started)


## The generator is asked for more than it has: everything on it sags and flickers.
func set_flicker(on: bool) -> void:
	_flicker = on
	_sag = 1.0
	_show(_amount)


func has_power(thing: String) -> bool:
	return not _dead.has(thing)


func _next_thing(thing: String) -> void:
	_waiting.erase(thing)
	_set_thing(thing, true, false)


func _all_started() -> void:
	_power_tween = null
	_look_again()
	power_settled.emit()


func _set_thing(thing: String, on: bool, at_once: bool) -> void:
	if on == has_power(thing):
		return
	if on:
		_dead.erase(thing)
	else:
		_dead[thing] = true
	match thing:
		"tube":
			if _wall_switch != null:
				_wall_switch.call("set_powered", on)
			_light_tubes(not at_once)
		"street", "strip", "radiator":
			pass
		_:
			for node: Node in get_tree().get_nodes_in_group("device") + get_tree().get_nodes_in_group("monitor"):
				if str(node.get("device_id")) == thing and _room.is_ancestor_of(node):
					node.call("set_powered", on, at_once)
	_show(_amount)
	thing_powered.emit(thing, on)


func _on_screen_lit(level: float, light: Light3D) -> void:
	_screen_of[light] = level
	_show(_amount)


func _process(delta: float) -> void:
	# A change of the graphics setting puts the light of the evening back.
	if _night > 0.0 and _environment != null and absf(_environment.ambient_light_energy - _ambient) > 0.0001:
		_show(_amount)
	if _flicker:
		_sag_clock -= delta
		if _sag_clock <= 0.0:
			_sag_clock = randf_range(0.03, 0.11)
			_sag = randf_range(0.18, 0.80)
			_show_lamps()
	if _tube_time == INF:
		return
	_tube_time += delta
	for i: int in _tubes.size():
		_tubes[i] = _starting(TUBE_START[i], _tube_time)
	_show(_amount)
	if _tube_time >= TUBE_START_SECONDS:
		_tube_time = INF
		_look_again()
		tube_changed.emit(true)


## It jumps from one level to the next until it is lit, and then warms up slowly.
static func _starting(steps: Array, time: float) -> float:
	var level: float = 0.0
	for i: int in steps.size():
		if time < float(steps[i][0]):
			if i == steps.size() - 1:
				var from: float = float(steps[i - 1][0])
				return lerpf(level, float(steps[i][1]), (time - from) / (float(steps[i][0]) - from))
			return level
		level = float(steps[i][1])
	return level


## What shines in this room is mirrored in it: the reflections are taken again.
func _look_again() -> void:
	if _probe == null:
		return
	_probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE


## Bounced light fades over several seconds, so the evening would still hang on the walls.
## Only for a change at once, behind a black picture: it is gone for two frames.
func _forget_bounced_light() -> void:
	if not _environment.sdfgi_enabled or not is_inside_tree():
		return
	_environment.sdfgi_enabled = false
	await get_tree().process_frame
	await get_tree().process_frame
	# Low has none, and may have been chosen in the meantime.
	_environment.sdfgi_enabled = _environment.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR


func _show_night(night: float) -> void:
	_night = night
	_show(_amount)


## The lamps in the room, by night and by the switch.
func _show_lamps() -> void:
	var asleep: float = 0.0 if _up_late else _night
	var lit: float = (_tubes[0] + _tubes[1]) * 0.5
	for i: int in _tube_lights.size():
		_set_light(_tube_lights[i], _tubes[i])
	for light: Light3D in _stand_ins:
		_set_light(light, lit)
	for light: Light3D in _lamps:
		_set_light(light, 1.0 - asleep)
	for i: int in _tube_glow.size():
		_set_glow(_tube_glow[i], _tubes[i])
	for glow: StandardMaterial3D in _lamp_glow:
		_set_glow(glow, 1.0 - asleep)
	if _kitchen != null:
		# They are asleep over there too.
		_kitchen.set_shader_parameter("lamp", _kitchen_lamp * (1.0 - asleep))
	for glow: StandardMaterial3D in _strip_glow:
		_set_glow(glow, _sag if has_power("strip") else 0.0)
		# Without power it is a dull red window, also in the light of a torch.
		glow.albedo_color = _strip_colour if has_power("strip") else STRIP_UNLIT
	for glow: StandardMaterial3D in _heater_glow:
		_set_glow(glow, 1.0 if has_power("radiator") else 0.0)
	for pc: String in _key_glow:
		for glow: StandardMaterial3D in _key_glow[pc]:
			_set_glow(glow, lerpf(1.0, NIGHT_LEDS, _night * (1.0 - lit)) if has_power(pc) else 0.0)
	# In the dark a screen reaches further, and then it needs shadows as well.
	var dark: float = _night * (1.0 - lit)
	for light: OmniLight3D in _screens:
		light.light_energy = _energy[light] * lerpf(1.0, NIGHT_SCREENS, dark) * _screen_of[light] * _sag
		light.visible = _screen_of[light] > 0.001
		light.shadow_enabled = dark > 0.01 or (_shadowed[light] and LampShadows.allowed(light))
		light.omni_range = LampShadows.reach(light, lerpf(_reach[light], maxf(_reach[light], NIGHT_SCREEN_REACH), dark))
		light.light_size = lerpf(_size[light], NIGHT_SCREEN_SIZE, dark)
		light.shadow_blur = lerpf(1.0, 3.0, dark)
	_fill.light_energy = NIGHT_FILL * dark * (1.0 if has_power("street") else 0.4)
	_fill.visible = dark > 0.001
	_door_fill.light_energy = DOOR_FILL * dark * (1.0 if has_power("street") else 0.0)
	_door_fill.visible = _door_fill.light_energy > 0.00001
	_leds = lerpf(1.0, NIGHT_LEDS, dark)
	DeviceView.set_light_level(_leds)
	_dark = dark
	InArms.dark = dark
	_environment.tonemap_exposure = _exposure * lerpf(1.0, NIGHT_EXPOSURE, dark)


func _set_light(light: Light3D, level: float) -> void:
	light.light_energy = _energy[light] * level
	# A lamp that is only hidden because it is not in the room yet stays the room's business.
	if light in _lamps and light.name == &"CandlestickLight":
		return
	light.visible = level > 0.001


func _set_glow(glow: StandardMaterial3D, level: float) -> void:
	glow.emission_energy_multiplier = _glow_energy[glow] * level


func _show(amount: float) -> void:
	_amount = amount
	if _still:
		_missed = true
		return
	if _sky == null:
		return
	# What grows and melts goes by the calendar. The light goes by the clock as well.
	var in_year: float = minf(amount, amount_for(_day))
	amount = _by_the_clock(amount)
	# The horizon warms first, as it does when the sun is close under the edge.
	var glow: float = clampf(1.0 - absf(amount - 0.3) / 0.3, 0.0, 1.0)
	var horizon: Color = DARK_HORIZON.lerp(BRIGHT_HORIZON, amount).lerp(DUSK_HORIZON, glow * 0.45)
	_sky.sky_top_color = DARK_TOP.lerp(BRIGHT_TOP, amount)
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon
	_sky.ground_bottom_color = DARK_GROUND.lerp(BRIGHT_GROUND, amount)
	# A summer sky is far brighter than a lit room. The room's share of it is held down
	# so the lamp on the bench is still the warm place.
	_environment.background_energy_multiplier = lerpf(1.5, 3.0, amount)
	_ambient = lerpf(0.2, 0.16, amount)
	# Without bounced light nothing stops the sky from shining in every floor and shelf indoors.
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED \
			if _environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR else Environment.REFLECTION_SOURCE_SKY
	# The snow goes grey, then it is gone. The frost on the pane leaves before the snow.
	if _ground != null:
		_ground.albedo_color = lawn_for(_day, _lies)
		# Nobody sees green in the dark.
		_ground.albedo_color = _ground.albedo_color.lerp(NIGHT_GRASS, _night * _lies.z)
	if _sill_snow != null:
		_sill_snow.visible = _lies.y < 0.5 if is_late(_day) else in_year < 0.4
	# It should have come down on the thirteenth, and does when January is over.
	for candle: Node3D in _candles:
		candle.visible = _day <= LAST_CANDLE_DAY
	if _glass != null:
		_glass.set_shader_parameter("amount", _frost(_day, in_year))
	if _sun != null:
		_sun.light_color = DARK_SUN.lerp(BRIGHT_SUN, clampf(amount * 1.6, 0.0, 1.0))
		_sun.light_energy = lerpf(0.32, 2.2, amount * amount)
		if _seen_hour >= 0.0:
			_sun.light_energy *= smoothstep(SHINES_IN.x, SHINES_IN.y, sun_at(_day, _seen_hour).x)
		# It climbs from just over the roofs in the west, and this far north it never gets high.
		var height: float = lerpf(2.7, 5.0, amount)
		_sun.look_at_from_position(Vector3(-8.0, 1.4 + height, lerpf(0.5, -3.4, amount)), Vector3(-1.8, 1.4, -1.4), Vector3.UP)
	# The street light goes out once it is no longer needed.
	var lamp: float = lerpf(clampf(1.0 - (amount - 0.22) / 0.12, 0.0, 1.0), NIGHT_STREET, _night) * (1.0 if has_power("street") else 0.0)
	for i: int in _street.size():
		_street[i].light_energy = _street_energy[i] * lamp
		_street[i].visible = lamp > 0.01
	if _head != null:
		var material: StandardMaterial3D = _head.get_active_material(0) as StandardMaterial3D
		if material != null:
			# Without power it is only grey glass.
			material.emission_energy_multiplier = 6.0 * lamp + (0.05 if has_power("street") else 0.0)
			material.albedo_color = Color("4a4843").lerp(LAMP_GLASS, clampf(lamp, 0.0, 1.0))
	if _night > 0.0:
		_sky.sky_top_color = _sky.sky_top_color.lerp(NIGHT_TOP, _night)
		_sky.sky_horizon_color = _sky.sky_horizon_color.lerp(NIGHT_HORIZON, _night)
		_sky.ground_horizon_color = _sky.sky_horizon_color
		_sky.ground_bottom_color = _sky.ground_bottom_color.lerp(NIGHT_GROUND, _night)
		_environment.background_energy_multiplier = lerpf(_environment.background_energy_multiplier, 1.0, _night)
		var lit: float = (_tubes[0] + _tubes[1]) * 0.5
		# From a lit room the window is a black pane.
		_environment.background_energy_multiplier *= lerpf(1.0, 0.3, _night * lit)
		# Without bounced light (Low) this stands in for what the tubes throw back.
		if _environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR:
			_ambient = lerpf(_ambient, lerpf(NIGHT_AMBIENT, _ambient, lit), _night)
	if _sun != null:
		_sun.light_energy *= 1.0 - _night
		_sun.visible = _night < 0.999 and not _morning
	_environment.ambient_light_energy = _ambient
	_show_outside(amount, in_year)
	_show_lamps()


func _show_outside(amount: float, in_year: float) -> void:
	# The heaps by the drive last longest. They sink into the lawn, and by the middle of May they
	# are gone.
	var sunk: float = smoothstep(0.62, 0.90, in_year) if has_heaps(_day) else 1.0
	if _heaps != null:
		_heaps.position.y = -0.70 * sunk
		_heaps.visible = sunk < 0.99
	var energy: float = _environment.background_energy_multiplier
	var edge: Vector3 = _seen(_sky.sky_horizon_color) * energy
	var above: Vector3 = _seen(_sky.sky_top_color) * energy
	var light: Vector3 = (edge * 0.6 + above * 0.4) * lerpf(SKY_SHARE_DARK, SKY_SHARE_BRIGHT, amount)
	# In a lit room the eyes are not open for the dark. This gives back most of what that takes,
	# so that the garden and the street can still be read.
	var lit: float = (_tubes[0] + _tubes[1]) * 0.5
	light += (NIGHT_TOWN if has_power("street") else NIGHT_GLIMMER) * _night * lerpf(1.0, NIGHT_EXPOSURE, lit)
	for material: ShaderMaterial in _outside:
		material.set_shader_parameter("sky_light", light)
		material.set_shader_parameter("haze", edge)
		material.set_shader_parameter("melt", _lies.y)
		material.set_shader_parameter("snow_colour", SNOW.lerp(THAW, _lies.x * 0.7))
		material.set_shader_parameter("green", _lies.z)
		material.set_shader_parameter("leaves", leaves_for(_day))
		material.set_shader_parameter("autumn", autumn_for(_day))


static func _seen(colour: Color) -> Vector3:
	var linear: Color = colour.srgb_to_linear()
	return Vector3(linear.r, linear.g, linear.b)
