class_name SchoolRoom
extends Node3D
## The computer room of the school: its two lights, its curtains and chairs, what the screens show, which
## cables are drawn, the lamps and the door. It shows what it is told and decides nothing.
##
## Built by tools/godot/build_school.gd. Its light is `environment`: put that on the camera.
##
## Nobody can afford sixteen live screens. All of them share five still pictures, and only the one somebody
## sits down at is made real: live_screen("s_pc07") before it is used, rest_screen("s_pc07") afterwards.

signal door_moved(open: bool)
signal lamps_changed(lit: bool)

const SHEET := preload("res://game/places/school_page.gd")
const PLUG := "res://assets/models/rj45_plug.glb"
const DOOR_OPEN := 98.0
const DOOR_SECONDS := 0.95
const LAMPS: Dictionary[String, Array] = {
	"window": ["LampA", "LampC", "LampE", "LightA", "LightC", "LightE"],
	"door": ["LampB", "LampD", "LampF", "LightB", "LightD", "LightF"],
}
## Who sits where in a lesson: computer -> [who, out from the table's edge, turned toward the one beside, aside when somebody else has to sit there].
## Along the table is to the right for whoever sits there. Numbers 6, 11 and 14 are free, and so is the way to every chair: those in the narrow
## rows are the ones farthest in, by the windows.
const PUPILS: Dictionary[int, Array] = {
	1: ["moa", 0.285, 0.0, -0.42], 2: ["linus", 0.300, 34.0, 0.44], 12: ["pupil", 0.275, 0.0, 0.42],
	10: ["sara", 0.275, 0.0, -0.42], 13: ["josef", 0.285, 0.0, 0.42], 16: ["erik", 0.300, 0.0, 0.44], 15: ["ali", 0.330, -38.0, -0.44],
}
const ASIDE_BACK := 0.14        ## and that far away from the table, or the knees go through its legs
const ASIDE_SECONDS := 0.5
## As bright as it gets out there while a day has this much of the summer light: until the middle of September.
const FULL_LIGHT := 0.95
const MORNING_DARK := 0.6       ## a morning lesson late in the year is grey, never as dark as the afternoon
const DARK_AT := 7.5            ## it is dark when the sun is this far under the edge, in degrees
const NIGHT_TOP := Color("0b1526")
const NIGHT_EDGE := Color("31475f")
const SNOW_NIGHT := 1.05        ## how much of the late dusk is left over snow when the sky has gone dark
const YARD_THAW := 0.30         ## nobody drives in the yard, so the first snow covers more of it than of a road
const SUN_MOVES := 2.5          ## seconds, when some time has gone
const LOW_LEFT := 0.62          ## of the flat light on Low, when no daylight comes in
const CLOTH_LAYER := 1 << 19    ## only the curtains are on it: see WindowLight in build_school.gd
## The one that buzzes. It gives in now and then, never for long and never evenly.
const BUZZING := "LampD"
const BUZZING_LIGHT := "LightD"
const LOW_AMBIENT: Dictionary[String, Dictionary] = {
	"morning": {"RoomReflections": [Color("cdbd9c"), 0.32], "CorridorReflections": [Color("cfc6a8"), 0.30]},
	"evening": {"RoomReflections": [Color("d3cfb8"), 0.42], "CorridorReflections": [Color("cfc6a8"), 0.26]},
}

## Its own light. The game looks through a copy of it, and gives that back here, so that both change together.
@export var environment: Environment:
	set(to):
		environment = to
		if _sky != null:
			environment.sky = environment.sky.duplicate(true) as Sky
			_sky = environment.sky.sky_material as ProceduralSkyMaterial
			_show_sky()
			_show_low()

var time: String = ""

var _low: bool = false
var _door_is_open: bool = false
var _door_tween: Tween
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _bounce: StandardMaterial3D
var _yard: Array[ShaderMaterial] = []
var _leaves: ShaderMaterial
var _leaf_mesh: MeshInstance3D
var _day: int = 221                  # 5 September, until somebody has said something else
var _amount: float = 1.0             # of the summer light: see SeasonLight.amount_for()
var _lies: Vector3 = Vector3.ONE     # what is on the ground: see SeasonLight.ground_for()
var _hour: float = -1.0              # what the clock was last set to
var _seen_hour: float = 10.0         # what the light shows, which comes after it
var _day_tween: Tween
var _hour_tween: Tween
var _cloth: ShaderMaterial
var _pages: Dictionary[String, StandardMaterial3D] = {}
var _shown: Dictionary[int, String] = {}
var _live: Dictionary[String, MonitorScreen] = {}
var _cables: Node3D
var _aside: Dictionary[int, bool] = {}
var _lit: Dictionary[String, bool] = {}
var _glow: Dictionary[Material, StandardMaterial3D] = {}
var _tired: StandardMaterial3D
var _tired_energy: float = 0.0
var _tired_light: float = 0.0
var _next_blink: float = 3.0
var _blink: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	show_all()


## Also for a room that is not in the tree, as in the tests.
func show_all() -> void:
	if _sky != null:
		return
	_rng.seed = 200504
	_find_outside()
	_find_tired_lamp()
	_turn_door(0.0)
	draw_net_cables(net_cables())
	if _hour < 0.0:
		set_clock(10, 2)
	if time == "":
		set_time("morning")


# ---------------------------------------------------------------------------
# Two times of the day

## "morning": a weekday at ten, the curtains drawn, only the lamps by the door on, pupils' things about. "evening": after the last lesson,
## the curtains open, the lamps on and the chairs pushed in.
func set_time(to: String) -> void:
	if to != "morning" and to != "evening":
		return
	time = to
	var morning: bool = to == "morning"
	(get_node("Morning") as Node3D).visible = morning
	(get_node("Room/CurtainsDrawn") as Node3D).visible = morning
	(get_node("Room/CurtainsOpen") as Node3D).visible = not morning
	for chair: Node in get_node("Chairs").get_children():
		(chair as Node3D).transform = chair.get_meta(to) as Transform3D
		var solid := get_node_or_null("Solid/" + str(chair.name)) as CollisionShape3D
		if solid != null:
			solid.position = (chair as Node3D).position + Vector3(0, 0.4, 0)
	set_lamps("window", not morning)
	set_lamps("door", true)
	for screen: Node in _screens():
		var number: int = str(screen.name).trim_prefix("Screen").to_int()
		set_page(number, str(screen.get_meta("page")) if morning else "off")
	_show_sky()
	_show_low()
	_look_again()


## The clock over the board goes with the ones on the screens, and the light outside with it.
func set_clock(hour: int, minute: int) -> void:
	var clock := get_node("Room/Clock") as Node3D
	(clock.find_child("HourHand", true, false) as Node3D).rotation.z = -TAU * (float(hour % 12) + float(minute) / 60.0) / 12.0
	(clock.find_child("MinuteHand", true, false) as Node3D).rotation.z = -TAU * float(minute) / 60.0
	var was: float = _hour
	_hour = float(hour) + float(minute) / 60.0
	if is_equal_approx(was, _hour):
		return
	if _hour_tween != null:
		_hour_tween.kill()
	if was < 0.0 or absf(_hour - was) > 3.0 or not is_inside_tree():
		_show_hour(_hour)
		_look_again()
		return
	_hour_tween = create_tween()
	_hour_tween.tween_method(_show_hour, _seen_hour, _hour, SUN_MOVES).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hour_tween.tween_callback(_look_again)


## The class is here, and nobody is walked through. The views are put in by the game: see seat_of().
func set_pupils(here: bool) -> void:
	for number: int in PUPILS:
		(get_node("Solid/Pupil%02d" % number) as CollisionShape3D).disabled = not here
	(get_node("Solid/Teacher") as CollisionShape3D).disabled = not here
	_aside.clear()


## The floor under the chair somebody sits on.
func seat_of(number: int) -> Transform3D:
	return (get_node("Chairs/Chair%02d" % number) as Node3D).get_meta("morning") as Transform3D


## Whoever sits there pushes the chair to the side and back a little, or comes back to the computer.
func set_aside(number: int, on: bool, sitter: Node3D) -> void:
	if _aside.get(number, false) == on:
		return
	_aside[number] = on
	var chair := get_node("Chairs/Chair%02d" % number) as Node3D
	var from: Transform3D = chair.transform
	var to: Transform3D = seat_of(number)
	if on:
		to.origin += chair.get_meta("aside") as Vector3
	var solid := get_node("Solid/Pupil%02d" % number) as CollisionShape3D
	var wheels := get_node_or_null("Solid/Chair%02d" % number) as CollisionShape3D
	var move := func(part: float) -> void:
		var now: Transform3D = from.interpolate_with(to, part)
		chair.transform = now
		if is_instance_valid(sitter):
			sitter.transform = now
		solid.position = now.origin + Vector3(0, 0.6, 0)
		if wheels != null:
			wheels.position = now.origin + Vector3(0, 0.4, 0)
	if not is_inside_tree():
		move.call(1.0)
		return
	var tween: Tween = create_tween()
	tween.tween_method(move, 0.0, 1.0, ASIDE_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func is_aside(number: int) -> bool:
	return _aside.get(number, false)


## Which day of the story it is outside: how much light there is, what lies on the yard and how far the leaves have come. It may be
## asked for before or after the time and the clock, and looks the same.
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
	_show_sky()
	_show_low()


func _show_hour(hour: float) -> void:
	_seen_hour = hour
	_show_sky()
	_show_low()


## How far the sun has gone down, 0 to 1. 1 is when nothing of the day is left.
func _lateness() -> float:
	return smoothstep(0.5, DARK_AT, -SeasonLight.sun_at(_day, _seen_hour).y)


## How much of the bright day is gone, 0 to 1: with the year, and in the evening with the sun as well.
func _darkness() -> float:
	var of_year: float = 1.0 - minf(_amount / FULL_LIGHT, 1.0)
	return maxf(of_year * (MORNING_DARK if time != "evening" else 1.0), _lateness())


func _show_sky() -> void:
	if _sky == null or time == "":
		return
	var morning: bool = time != "evening"
	var dark: float = _darkness()
	var late: float = _lateness()
	# In the evening the sun is behind the wing, and the sky does the work.
	var bright_edge: Color = Color("cfdbe0") if morning else Color("e6c9a6")
	var bright_strength: float = 2.1 if morning else 0.85
	var strength: float = lerpf(bright_strength, 1.0, dark)
	_sky.sky_top_color = (Color("4f7fae") if morning else Color("6a86a4")).lerp(SeasonLight.DARK_TOP.lerp(NIGHT_TOP, late), dark)
	_sky.sky_horizon_color = bright_edge.lerp(SeasonLight.DARK_HORIZON.lerp(NIGHT_EDGE, late), dark)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = (Color("8d8a7c") if morning else Color("6c665c")).lerp(SeasonLight.DARK_GROUND, dark)
	environment.background_energy_multiplier = strength
	environment.tonemap_exposure = 1.36 if morning else 1.12
	_sun.light_color = (Color("fff0d8") if morning else Color("ffb877")).lerp(SeasonLight.DARK_SUN, dark * (0.35 if morning else 1.0))
	_sun.light_energy = lerpf(5.0 if morning else 0.55, 0.05, dark)
	_sun.visible = late < 1.0
	var way := Vector3(0.19, lerpf(-0.60, -0.20, dark), -1.0) if morning else Vector3(0.95, -0.17, -0.60)
	_sun.look_at_from_position(Vector3.ZERO, way, Vector3.UP)
	_bounce.albedo_color = SeasonLight.SNOW.lerp(Color("9a9484") if morning else Color("6e6a60"), _lies.x)
	for i: int in 3:
		var pane := get_node("Lights/WindowLight%d" % (i + 1)) as OmniLight3D
		pane.light_color = (Color("ecdcc0") if morning else Color("b9c4d2")).lerp(SeasonLight.DARK_HORIZON, dark * 0.7)
		# The gap is in the middle one: more comes in there, and most of it is not yellow.
		pane.light_energy = lerpf((0.95 if i == 1 else 0.70) if morning else 0.35, 0.04, dark)
	_cloth.set_shader_parameter("lit", lerpf(0.60, 0.06, dark) if morning else 0.0)
	var edge := Vector3(bright_edge.r, bright_edge.g, bright_edge.b) * bright_strength
	var dark_edge: Vector3 = SeasonLight._seen(_sky.sky_horizon_color) * strength
	var dark_above: Vector3 = SeasonLight._seen(_sky.sky_top_color) * strength
	var from_sky: Vector3 = (edge * (0.36 if morning else 1.05)).lerp((dark_edge * 0.6 + dark_above * 0.4) * SeasonLight.SKY_SHARE_DARK, dark)
	# Snow gives back what little light there is, here as at the sawmill the same evening. Without it the yard may be nearly black.
	var snow: float = 1.0 - _lies.x
	var lit: Vector3 = (SeasonLight._seen(SeasonLight.DARK_HORIZON) * 0.6 + SeasonLight._seen(SeasonLight.DARK_TOP) * 0.4) * SeasonLight.SKY_SHARE_DARK
	# Not as blue as the sky: the town's lamps lie on the clouds. The sawmill's yard is mixed the same way.
	lit = lit.lerp(Vector3(1.10, 1.0, 0.84) * lit.dot(Vector3(0.3, 0.55, 0.15)), 0.55)
	from_sky = from_sky.lerp(from_sky.max(lit * SNOW_NIGHT), snow)
	var haze: Vector3 = (edge * (0.62 if morning else 0.55)).lerp(dark_edge, dark)
	var leaves: float = SeasonLight.leaves_for(_day)
	var autumn: float = SeasonLight.autumn_for(_day)
	_leaf_mesh.visible = leaves > 0.0
	for material: ShaderMaterial in _yard:
		# The green shines through living leaves. Those that have turned have a colour of their own.
		material.set_shader_parameter("sky_light", from_sky * (Vector3(0.85, 1.25, 0.60).lerp(Vector3.ONE, autumn) if material == _leaves else Vector3.ONE))
		material.set_shader_parameter("haze", haze)
		material.set_shader_parameter("melt", lerpf(_lies.y * YARD_THAW, _lies.y, _lies.x))
		material.set_shader_parameter("snow_colour", SeasonLight.SNOW.lerp(SeasonLight.THAW, _lies.x * 0.7))
		material.set_shader_parameter("green", _lies.z)
		material.set_shader_parameter("leaves", leaves)
		material.set_shader_parameter("autumn", autumn)


func _find_outside() -> void:
	environment = environment.duplicate(true) as Environment      # _sky is not set yet, so nothing else happens
	_sky = environment.sky.sky_material as ProceduralSkyMaterial
	_sun = get_node("Outside/Sun") as DirectionalLight3D
	var ground := get_node("Outside/Bounce") as MeshInstance3D
	_bounce = ground.material_override.duplicate() as StandardMaterial3D
	ground.material_override = _bounce
	for curtain: Node in get_node("Room").find_children("Curtain?", "Node3D", true, false):
		for mesh: MeshInstance3D in curtain.find_children("*", "MeshInstance3D", true, false):
			if _cloth == null:
				_cloth = mesh.get_active_material(0).duplicate() as ShaderMaterial
			mesh.material_override = _cloth
			mesh.layers = CLOTH_LAYER
	var own: Dictionary[Material, ShaderMaterial] = {}
	for part: Node in get_node("Outside/Yard").find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		var from: Material = mesh.mesh.surface_get_material(0)
		if mesh.get_surface_override_material(0) != null:
			from = mesh.get_surface_override_material(0)
		if not (from is ShaderMaterial):
			continue
		if part.name == &"Leaves":
			_leaves = from.duplicate() as ShaderMaterial      # leaves let the light through, and are greener for it
			_yard.append(_leaves)
			_leaf_mesh = mesh
			mesh.material_override = _leaves
			continue
		if not own.has(from):
			own[from] = from.duplicate() as ShaderMaterial
			_yard.append(own[from])
		mesh.material_override = own[from]


# ---------------------------------------------------------------------------
# Lamps

func _find_tired_lamp() -> void:
	for part: String in ["GlowA", "GlowB"]:
		for lamp: Node in get_node("Lights").get_children():
			var tube := lamp.find_child(part, true, false) as MeshInstance3D
			if tube == null:
				continue
			var from: Material = tube.mesh.surface_get_material(0)
			tube.set_meta("lit", from)
	var old := get_node("Lights/" + BUZZING).find_child("GlowB", true, false) as MeshInstance3D
	_tired = (old.get_meta("lit") as StandardMaterial3D).duplicate() as StandardMaterial3D
	old.set_meta("lit", _tired)
	_tired_energy = _tired.emission_energy_multiplier
	_tired_light = (get_node("Lights/" + BUZZING_LIGHT) as Light3D).light_energy


## `row` is "window" or "door": the two switches by the door.
func set_lamps(row: String, on: bool) -> void:
	var was: bool = _lit.get(row, not on)
	_lit[row] = on
	for part: String in LAMPS[row]:
		var node := get_node("Lights/" + part) as Node3D
		if node is Light3D:
			node.visible = on
			continue
		for tube_name: String in ["GlowA", "GlowB"]:
			var tube := node.find_child(tube_name, true, false) as MeshInstance3D
			tube.material_override = tube.get_meta("lit") as Material if on else _cold(tube.get_meta("lit") as Material)
	if was != on and is_inside_tree():
		lamps_changed.emit(on)


func lamps_lit(row: String) -> bool:
	return _lit.get(row, false)


func _cold(lit: Material) -> StandardMaterial3D:
	if not _glow.has(lit):
		var glass := lit.duplicate() as StandardMaterial3D
		glass.emission_enabled = false
		glass.albedo_color = Color("c9c8bf")
		_glow[lit] = glass
	return _glow[lit]


# ---------------------------------------------------------------------------
# Screens

func _screens() -> Array[Node]:
	return get_node("Computers").get_children().filter(func(node: Node) -> bool: return node.has_meta("page"))


func _glass_of(number: int) -> MeshInstance3D:
	var id: String = "s_pc%02d" % number
	var top: Node = _live[id] if _live.has(id) else get_node("Computers/Screen%02d" % number)
	return top.find_child("Screen", true, false) as MeshInstance3D


## One of "words", "web", "login", "desktop", "none" (no network) and "off".
func set_page(number: int, page: String) -> void:
	_shown[number] = page
	if not _live.has("s_pc%02d" % number):
		_glass_of(number).material_override = _page(page)
	var led := get_node("Computers/Pc%02d" % number).find_child("Led_Power", true, false) as MeshInstance3D
	if led != null:
		led.material_override = _led(page != "off")


func page_of(number: int) -> String:
	return _shown.get(number, "")


func _led(on: bool) -> StandardMaterial3D:
	var key: String = "led on" if on else "led off"
	if not _pages.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("2c4a30")
		material.emission_enabled = on
		material.emission = Color("4fe06a")
		material.emission_energy_multiplier = 1.6
		_pages[key] = material
	return _pages[key]


## Each picture is drawn once, and then it is only a picture.
func _page(page: String) -> StandardMaterial3D:
	if _pages.has(page):
		return _pages[page]
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.02, 0.02, 0.025)
	material.roughness = 0.24
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_pages[page] = material
	if page == "off":
		return material
	var view := SubViewport.new()
	view.name = "Page_" + page
	view.size = SHEET.SIZE
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet: Control = SHEET.new()
	sheet.set("page", page)
	view.add_child(sheet)
	add_child(view)
	material.emission_enabled = true
	material.emission_texture = view.get_texture()
	material.emission_energy_multiplier = 1.25
	return material


## Makes one screen real, for whoever sits down at it. The others stay pictures.
func live_screen(id: String) -> MonitorScreen:
	if _live.has(id):
		return _live[id]
	var number: int = id.trim_prefix("s_pc").to_int()
	var holder := get_node_or_null("Computers/Screen%02d" % number) as Node3D
	if holder == null:
		return null
	var monitor := MonitorScreen.new()
	monitor.name = "Live" + holder.name
	monitor.device_id = id
	monitor.screen_pixels = Vector2i(1280, 1024) if holder.get_meta("flat") else Vector2i(1024, 768)
	monitor.transform = holder.transform
	var model: Node = holder.get_node("Model")
	holder.remove_child(model)
	model.owner = null
	monitor.add_child(model)
	get_node("Computers").add_child(monitor)
	(holder.get_node("UsePc%02d" % number) as Interactable).enabled = false
	_live[id] = monitor
	return monitor


func rest_screen(id: String) -> void:
	var monitor: MonitorScreen = _live.get(id)
	if monitor == null:
		return
	_live.erase(id)
	var number: int = id.trim_prefix("s_pc").to_int()
	var holder: Node = get_node("Computers/Screen%02d" % number)
	var model: Node = monitor.get_node("Model")
	monitor.remove_child(model)
	holder.add_child(model)
	(holder.get_node("UsePc%02d" % number) as Interactable).enabled = true
	monitor.queue_free()
	set_page(number, _shown.get(number, "off"))


# ---------------------------------------------------------------------------
# Network cables

## What is in what when nobody has touched it: [one end, the other, colour], as "s_pc07/eth0".
func net_cables() -> Array:
	return get_meta("net_cables", []) as Array


## Draws these cables as one mesh with all their plugs. A cable the player holds or moves is left out of the
## list and drawn by the game. An empty list draws none.
func draw_net_cables(list: Array) -> void:
	if _cables != null:
		_cables.free()
	_cables = Node3D.new()
	_cables.name = "NetCables"
	add_child(_cables)
	if list.is_empty():
		return
	var before: Array[Array] = CableMath.surfaces
	CableMath.surfaces = []
	CableMath.surfaces.assign(get_meta("cable_surfaces", []) as Array)
	var plug: Mesh = null
	var scene: Node = (load(PLUG) as PackedScene).instantiate()
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		plug = (node as MeshInstance3D).mesh
	var out: Vector3 = (scene.find_child("Cable_Out", true, false) as Node3D).position
	scene.free()
	var plugs := MultiMesh.new()
	plugs.transform_format = MultiMesh.TRANSFORM_3D
	plugs.mesh = plug
	plugs.instance_count = list.size() * 2
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var number: int = 0
	for entry: Array in list:
		var ends: Array[Transform3D] = []
		for i: int in 2:
			var mouth: Transform3D = port_mouth(str(entry[i]))
			mouth.origin -= mouth.basis.z * CableView.SEAT_DEPTH
			ends.append(mouth)
			plugs.set_instance_transform(number, mouth)
			number += 1
		var a: Vector3 = ends[0] * out
		var b: Vector3 = ends[1] * out
		var points: PackedVector3Array = CableMath.hang(a, ends[0].basis.z, b, ends[1].basis.z, a.distance_to(b) * 1.16 + 0.10, CableView.RADIUS)
		surface.set_color(Color(str(entry[2])))
		var tube: ArrayMesh = CableRun.build_tube(CableRun.smooth_path(points, 0.03), CableView.RADIUS, 5)
		_append(surface, tube, Color(str(entry[2])))
	CableMath.surfaces = before
	var mesh := MeshInstance3D.new()
	mesh.name = "Runs"
	mesh.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.55
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_cables.add_child(mesh)
	var ends_node := MultiMeshInstance3D.new()
	ends_node.name = "Plugs"
	ends_node.multimesh = plugs
	ends_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ends_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_cables.add_child(ends_node)


func _append(surface: SurfaceTool, tube: ArrayMesh, colour: Color) -> void:
	var arrays: Array = tube.surface_get_arrays(0)
	var vertices := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
		surface.set_color(colour)
		surface.set_normal(normals[index])
		surface.add_vertex(vertices[index])


## The mouth of a socket such as "s_panel/r7", seen from the room.
func port_mouth(port: String) -> Transform3D:
	var parts: PackedStringArray = port.split("/")
	for node: Node in find_children("*", "Node3D", true, false):
		var device := node as DeviceView
		if device == null or device.device_id != parts[0]:
			continue
		var mark := device.find_child("Port_%02d" % (device.port_names.find(parts[1]) + 1), true, false) as Node3D
		return _from_here(mark) if mark != null else Transform3D.IDENTITY
	push_error("SchoolRoom: there is no socket called " + port)
	return Transform3D.IDENTITY


func _from_here(node: Node3D) -> Transform3D:
	var all: Transform3D = Transform3D.IDENTITY
	var up: Node = node
	while up != null and up != self:
		if up is Node3D:
			all = (up as Node3D).transform * all
		up = up.get_parent()
	return all.orthonormalized()


# ---------------------------------------------------------------------------
# The door, and places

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
	_door_tween.tween_method(_turn_door, (get_node("Room/Door") as Node3D).rotation_degrees.y, DOOR_OPEN if open else 0.0, DOOR_SECONDS if open else DOOR_SECONDS * 0.8) \
			.set_trans(Tween.TRANS_QUART if open else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)


func is_door_open() -> bool:
	return _door_is_open


## It opens into the room, against the chalkboard's wall.
func _turn_door(angle: float) -> void:
	var door := get_node("Room/Door") as Node3D
	door.rotation_degrees.y = -angle
	(get_node("Solid/Door") as CollisionShape3D).transform = door.transform * Transform3D(Basis.IDENTITY, Vector3(0.443, 1.0, 0))


func place_of(place: String) -> Transform3D:
	return (get_node("Places/" + place) as Node3D).transform


# ---------------------------------------------------------------------------

## The picture in shiny things is taken once. It is taken again when the light has changed.
func _look_again() -> void:
	for probe_name: String in LOW_AMBIENT["morning"]:
		var probe := get_node("Lights/" + probe_name) as ReflectionProbe
		probe.max_distance = 0.01 if probe.max_distance == 0.0 else 0.0


## Without bounced light each room gives its own flat light.
func _show_low() -> void:
	if time == "":
		return
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if _low else Environment.REFLECTION_SOURCE_SKY
	for probe_name: String in LOW_AMBIENT[time]:
		var probe := get_node("Lights/" + probe_name) as ReflectionProbe
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR if _low else ReflectionProbe.AMBIENT_DISABLED
		probe.ambient_color = LOW_AMBIENT[time][probe_name][0] as Color
		# No day comes in to the corridor.
		var share: float = lerpf(1.0, LOW_LEFT, _darkness()) if probe_name == "RoomReflections" else 1.0
		probe.ambient_color_energy = float(LOW_AMBIENT[time][probe_name][1]) * share


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var low: bool = environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR
	if low != _low:
		_low = low
		_show_low()
	if not lamps_lit("door"):
		return
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = _rng.randf_range(0.04, 0.11)
		# Two or three close together, and then it holds for a good while.
		_next_blink = _rng.randf_range(0.10, 0.30) if _rng.randf() < 0.55 else _rng.randf_range(6.0, 21.0)
	_blink = maxf(_blink - delta, 0.0)
	var level: float = 0.45 if _blink > 0.0 else 1.0
	_tired.emission_energy_multiplier = _tired_energy * level
	(get_node("Lights/" + BUZZING_LIGHT) as Light3D).light_energy = _tired_light * (0.5 + 0.5 * level)
