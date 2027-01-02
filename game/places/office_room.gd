class_name OfficeRoom
extends Node3D
## The firm's first premises, that were a hairdresser's: what is on the window, where the desk stands, which
## lamps are lit and what the evening outside gives. It shows what it is told and decides nothing.
##
## The room is built by tools/godot/build_office.gd. Its light is `environment`: put that on the
## camera that looks at it. Everything here may be called before the room is in the tree.

signal paper_changed(on: bool)      ## for the sound of it being torn down
signal lights_changed(on: bool)     ## the switch by the door
signal desk_lamp_changed(on: bool)
signal desk_moved(place: String)
signal start_lamp_moved(where: String)

## Where the desk can stand, as in firm.office.desk. "" is no desk.
const DESK_PLACES: Dictionary[String, String] = {"window": "Window", "mirrors": "Mirrors", "sink": "Sink"}
## Where the start lamp can be, by the name it has in Places. "" is not here.
const LAMP_PLACES: Dictionary[String, String] = {"counter": "LampCounter", "window": "LampWindow"}
const LAMP_THINGS: PackedStringArray = ["StartLamp", "StartLampLead", "StartLampCoil", "LampHooks"]
const DESK_SIZE := Vector2(2.04, 0.80)
const DESK_TOP := 0.735
## As wide as she paints on the pane, and the largest letters she makes, in metres.
const SIGN_WIDE := 1.98
const SIGN_NAME_HIGH := 0.235
const SIGN_LINE_HIGH := 0.115
const LINE_LONGEST := 28
## Which way the window looks, in radians from south toward west: between the two. In the afternoon the sun stands
## high over the house across the square, and when it comes lower it has reached the gap to the right of that house,
## so that there is sun in here until it goes down.
const FACES := deg_to_rad(72.0)
## It is dark when the sun is this far under the edge, in degrees. In June it never gets there.
const DARK_AT := 7.5
## As much light as a clear winter day has, before the sun has gone.
const WINTER_DAY := 0.52
const SUN_LOW := Color("ff9250")    ## the sun on the edge, a hand's width over it, and high
const SUN_EVENING := Color("ffcf94")
const SUN_DAY := Color("ffe8c6")
## The sun lies on the square and the walls round it long before it comes in here, and they throw it on to all that
## stands in the shade: this much of it.
const THROWN := 2.1
const STREET_LAMP := 8.0            ## what the lamp over the pavement gives when it is lit
const DUSK_SKY := 0.20  ## what is left of the sky itself at blue dusk, seen from a lit room beside a dark street
## What the walls send back once no daylight comes in, as shares of what they do by day: the bounced light, the light
## that stands in for it at the far end, the flat one on Low, and the globes, which must not grow with the dark.
const NIGHT_BOUNCE := 0.30
const NIGHT_FILL := 0.10
const NIGHT_FLAT := 0.42
const NIGHT_GLOBE := 0.68
const HOOD_EDGE := 0.6               ## how the edge of the drying hood glows when it is warm
const PAPER_LOW := 0.77              ## the brown paper goes from here to here
const PAPER_HIGH := 2.36
const ROLLED_IN := 1.9               ## seconds, from the top to the sill
## How far out the paper for Gittan's daughter hangs: on the brown paper while that is up, held out of the way of the roll, and then on the glass.
const SIGN_ON_BROWN := 3.516
const SIGN_ASIDE := 3.490
const SIGN_ON_GLASS := 3.594
const SUN_MOVES := 2.5              ## seconds, when some time has gone

## What the walls give back where bounced light is not worked out (Low). High and Ultra do not use these.
const LOW_LAMP := Color("d8c4a4")
const LOW_DAY := Color("c3c4bd")
const LOW_PAPER := Color("c09a68")

@export var environment: Environment

var paper: bool = true
var mirrors: bool = true
var furniture: bool = false
var lights: bool = true
var globe_mended: bool = false
var desk_lamp: bool = false
var desk_place: String = ""
var second_place: String = ""       ## where the second table stands on its legs, by the same names
var _second_top: Array = []         ## what lies on it: see CableMath
var bicycle: bool = true
var to_let: bool = true
var hood: bool = false
var start_lamp_at: String = ""      ## "", "counter" or "window"

var _hood_tween: Tween
var _hood_run := PackedVector3Array()
var _hood_plug: Transform3D
var _hood_heat: float = 0.0
var _hood_pilot: StandardMaterial3D
var _hood_smoke: StandardMaterial3D
var _found: bool = false
var _low: bool = false
var _amount: float = -1.0
var _lies: Vector3 = Vector3.ZERO  # what is on the ground: see SeasonLight.ground_for()
var _late: float = 0.0
var _hour: float = -1.0      ## what the clock was last set to
var _by_day: bool = false
var _seen_hour: float = 19.0 ## what the light shows, which comes after it
var _day_tween: Tween
var _late_tween: Tween
var _hour_tween: Tween
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _outside: Array[ShaderMaterial] = []
var _lit_panes: ShaderMaterial
var _street_glass: StandardMaterial3D
var _paper_skin: ShaderMaterial
var _paper_part: float = 1.0        ## how much of the window it covers
var _paper_tween: Tween
var _paper_roll: MeshInstance3D     ## the part of it that has been rolled up
var _sign_paint: StandardMaterial3D
var _sign_gold: Color
var _globe_skins: Array[StandardMaterial3D] = []
var _globe_energy: float = 0.0
var _fill: OmniLight3D
var _fill_energy: float = 0.0
var _bounce: float = 0.0
var _night: float = 0.0      ## no light from outside: 0 by day, 1 when the lamps are alone
var _bulbs: Array[OmniLight3D] = []
var _bulb_energy: Array[float] = []
var _window_light: Light3D
var _door_light: SpotLight3D
var _street_light: OmniLight3D
var _probe: ReflectionProbe
var _surfaces: Array = []
var _day: int = 120   # the end of May, when the firm moves in


func _ready() -> void:
	_find()
	show_all()


## Everything the scripts change is found once, and gets a material of its own where needed.
func _find() -> void:
	if _found:
		return
	_found = true
	_sky = environment.sky.sky_material as ProceduralSkyMaterial
	_sun = get_node("Outside/EveningSun") as DirectionalLight3D
	_window_light = get_node("Lights/WindowLight") as Light3D
	_door_light = get_node("Lights/DoorLight") as SpotLight3D
	_fill = get_node("Lights/BackFill") as OmniLight3D
	_fill_energy = _fill.light_energy
	# The environment outlives the room: it must not be read back dimmed the next time somebody comes here.
	if not environment.has_meta("bounce"):
		environment.set_meta("bounce", environment.sdfgi_energy)
	_bounce = float(environment.get_meta("bounce"))
	_street_light = get_node("Lights/StreetLamp") as OmniLight3D
	_probe = get_node("Lights/RoomReflections") as ReflectionProbe
	_surfaces = (get_meta("cable_surfaces", []) as Array).duplicate(true)
	# The model keeps the card at its own hook in the middle of nowhere, so that it can turn. The hook on the pane is the marker.
	var card: Node3D = _open_card()
	card.position = (get_node("Room/Door").find_child("Card", true, false) as Node3D).position

	var ground: ShaderMaterial = null
	for part: Node in get_node("Outside").find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh.mesh == null or mesh.mesh.get_surface_count() == 0 or mesh.material_override != null:
			continue
		var was: Material = mesh.mesh.surface_get_material(0)
		if str(mesh.name) in ["GittanWindow", "SquareWindows"]:
			if _lit_panes == null:
				_lit_panes = was.duplicate() as ShaderMaterial
				_outside.append(_lit_panes)
			mesh.material_override = _lit_panes
		elif str(mesh.name) == "SquareLampGlass":
			_street_glass = StandardMaterial3D.new()
			_street_glass.albedo_color = Color("b9b4a4")
			_street_glass.emission_enabled = true
			_street_glass.emission = Color("ffc98a")
			mesh.material_override = _street_glass
		else:
			if ground == null:
				ground = was.duplicate() as ShaderMaterial
				_outside.append(ground)
			mesh.material_override = ground

	var sheet: MeshInstance3D = get_node("Room/WindowPaper").find_child("Paper", true, false) as MeshInstance3D
	_paper_skin = sheet.mesh.surface_get_material(0).duplicate() as ShaderMaterial
	sheet.material_override = _paper_skin
	_sign_paint = (get_node("Room/Sign/Name") as MeshInstance3D).material_override.duplicate() as StandardMaterial3D
	_sign_gold = _sign_paint.albedo_color
	_sign_paint.emission_enabled = true
	_sign_paint.emission = Color("e0b274")
	_sign_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	for part: String in ["Name", "Line", "Stroke"]:
		(get_node("Room/Sign/" + part) as MeshInstance3D).material_override = _sign_paint
	for entry: Array in [["Globe", "GlobeLight"], ["GlobeDead", "GlobeDeadLight"]]:
		var light: OmniLight3D = get_node("Lights/" + str(entry[1])) as OmniLight3D
		_bulbs.append(light)
		_bulb_energy.append(light.light_energy)
		var glass: MeshInstance3D = get_node("Lights/" + str(entry[0])).find_child("Globe", true, false) as MeshInstance3D
		var skin: StandardMaterial3D = glass.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		if _globe_skins.is_empty():
			_globe_energy = skin.emission_energy_multiplier
		skin.emission_enabled = true
		skin.emission = Color("ffe2bc")
		glass.set_surface_override_material(0, skin)
		_globe_skins.append(skin)


## Puts every part as the variables say.
func show_all() -> void:
	_find()
	if _amount < 0.0:
		_amount = _light_of(_day)
		_lies = SeasonLight.ground_for(_day)
	_show_paper()
	_show_mirrors()
	_show_desk()
	_show_furniture()
	_show_start_lamp()
	(get_node("Outside/Bicycle") as Node3D).visible = bicycle
	(get_node("Outside/ToLet") as Node3D).visible = to_let
	_show_lamps()
	_show_light()
	_look_again()


# ---------------------------------------------------------------------------
# The window

## Brown paper on the pane, or gone. When it is gone some of the tape stays, and the roll in the corner.
## Not `at_once` it is rolled up from the top.
func set_paper(on: bool, at_once: bool = true) -> void:
	_find()
	var changed: bool = on != paper
	paper = on
	if changed or at_once:
		if _paper_tween != null:
			_paper_tween.kill()
			_paper_tween = null
		if changed and not on and not at_once and is_inside_tree():
			_paper_tween = create_tween()
			_paper_tween.tween_method(_roll_paper, 1.0, 0.0, ROLLED_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_paper_tween.tween_callback(set_paper.bind(false))
		else:
			_roll_paper(1.0 if on else 0.0)
			_show_paper()
			_look_again()
	if changed:
		paper_changed.emit(on)


## Down from the top: what is left of it still hangs, and what has come off is a roll that gets thicker on the way.
func _roll_paper(part: float) -> void:
	_paper_part = part
	_hang_the_sign_paper(part)
	var up: Node3D = get_node("Room/WindowPaper") as Node3D
	var high: float = lerpf(PAPER_LOW, PAPER_HIGH, part)
	var rolling: bool = part > 0.0 and part < 1.0
	_paper_skin.set_shader_parameter("rolled_down_to", high if rolling else 100.0)
	if rolling and _paper_roll == null:
		_paper_roll = MeshInstance3D.new()
		_paper_roll.name = "Roll"
		var tube := CylinderMesh.new()
		tube.height = 2.24
		tube.radial_segments = 20
		tube.rings = 1
		_paper_roll.mesh = tube
		_paper_roll.material_override = _material_in(get_node("Room/PaperRests"), "KraftPaper")
		up.add_child(_paper_roll)
	if _paper_roll != null:
		_paper_roll.visible = rolling
		var thick: float = 0.014 + 0.016 * sqrt(1.0 - part)
		(_paper_roll.mesh as CylinderMesh).top_radius = thick
		(_paper_roll.mesh as CylinderMesh).bottom_radius = thick * 0.94
		_paper_roll.position = Vector3(-0.65, high, 3.562 - thick)
		# Two hands do not go down at the same pace.
		_paper_roll.rotation_degrees = Vector3(0, 0, 90.0 + 1.6 * sin(part * 11.0))
	# The tape let go first, and the writing goes with the paper it is on.
	for mesh: Node in up.find_children("*", "MeshInstance3D", true, false):
		if mesh.name == &"WindowPaper":
			(mesh as MeshInstance3D).transparency = 1.0 if rolling else 0.0  # the paper hangs under it in the tree, and stays
	(up.get_node("Farewell") as Label3D).visible = high > 1.72
	(up.get_node("Thanks") as Label3D).visible = high > 1.46
	(up.get_node("PaperShade") as MeshInstance3D).visible = not rolling
	_show_light()


func _material_in(top: Node, wanted: String) -> Material:
	for node: Node in top.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			if mesh.surface_get_material(i).resource_name == wanted:
				return mesh.surface_get_material(i)
	return null


## `part` is how much of the brown paper is up. The roll is at the height of this one when half of it is.
func _hang_the_sign_paper(part: float) -> void:
	var sheet := get_node_or_null("Papers/SignPaper") as Node3D
	if sheet == null:
		return
	if part > 0.5:
		sheet.position.z = lerpf(SIGN_ASIDE, SIGN_ON_BROWN, smoothstep(0.75, 1.0, part))
	else:
		sheet.position.z = lerpf(SIGN_ON_GLASS, SIGN_ASIDE, smoothstep(0.0, 0.2, part))


func _show_paper() -> void:
	_hang_the_sign_paper(1.0 if paper else 0.0)
	(get_node("Room/WindowPaper") as Node3D).visible = paper
	(get_node("Room/PaperRests") as Node3D).visible = not paper


## The name of the firm and a line of the player's own, painted on the glass. Both may be empty, and
## both may hold anything that can be typed: letters that do not fit are made narrower together, never cut.
func set_sign(firm_name: String, line: String = "") -> void:
	var name_text: String = _one_line(firm_name)
	var line_text: String = _one_line(line).left(LINE_LONGEST)
	var name_wide: float = _paint(get_node("Room/Sign/Name") as MeshInstance3D, name_text, SIGN_NAME_HIGH)
	var line_wide: float = _paint(get_node("Room/Sign/Line") as MeshInstance3D, line_text, SIGN_LINE_HIGH)
	var stroke: Node3D = get_node("Room/Sign/Stroke") as Node3D
	stroke.visible = name_text != ""
	stroke.scale.x = clampf(maxf(name_wide * 0.72, line_wide * 0.55), 0.25, 1.55)
	# A name alone stands in the middle. With a line under it both make room.
	(get_node("Room/Sign/Name") as Node3D).position.y = 0.135 if line_text != "" else 0.06
	stroke.position.y = -0.035 if line_text != "" else -0.115
	_look_again()


func has_sign() -> bool:
	return sign_text() != "" or sign_text(true) != ""


## What stands there now: the name, or with `line` the line under it.
func sign_text(line: bool = false) -> String:
	var part: MeshInstance3D = get_node("Room/Sign/Line" if line else "Room/Sign/Name") as MeshInstance3D
	return (part.mesh as TextMesh).text if part.visible else ""


static func _one_line(text: String) -> String:
	var plain: String = ""
	for i: int in text.length():
		plain += " " if text.unicode_at(i) < 32 else text[i]
	return plain.strip_edges()


## Paint one row. Gives how wide it became.
func _paint(row: MeshInstance3D, text: String, high: float) -> float:
	row.visible = text != ""
	if text == "":
		return 0.0
	var mesh: TextMesh = row.mesh as TextMesh
	if not row.has_meta("own"):
		mesh = mesh.duplicate() as TextMesh
		row.mesh = mesh
		row.set_meta("own", true)
	mesh.text = text
	mesh.pixel_size = high / float(mesh.font_size)
	var wide: float = mesh.get_aabb().size.x
	if wide > SIGN_WIDE:
		mesh.pixel_size *= SIGN_WIDE / wide
		wide = SIGN_WIDE
	return wide


## The card in Gittan's window that says the premises are to let.
func set_to_let(on: bool) -> void:
	to_let = on
	(get_node("Outside/ToLet") as Node3D).visible = on


## The card on the door. The street sees "open" when the room sees the other side.
func set_open(on: bool) -> void:
	_open_card().rotation.y = PI if on else 0.0


func _open_card() -> Node3D:
	return get_node("Room/Door").find_child("OpenCard", true, false) as Node3D


# ---------------------------------------------------------------------------
# What stands in the room

## The three mirrors with their faces to the wall, or fetched.
func set_mirrors(standing: bool) -> void:
	_find()
	mirrors = standing
	_show_mirrors()
	_look_again()


func _show_mirrors() -> void:
	(get_node("Mirrors") as Node3D).visible = mirrors
	_solid("Mirrors", mirrors)


## The desk with the PC, as in firm.office.desk: "window", "mirrors", "sink", or "" for none.
func set_desk(place: String) -> void:
	_find()
	var wanted: String = place if DESK_PLACES.has(place) else ""
	var changed: bool = wanted != desk_place
	desk_place = wanted
	_show_desk()
	_look_again()
	if changed:
		desk_moved.emit(wanted)


## A second table on its legs, or "" when there is none. It has the socket in the wall that a desk there would have had.
func set_second_desk(place: String, footprint: Rect2, high: float) -> void:
	if place == second_place:
		return
	second_place = place
	_second_top = [footprint, high]
	_show_desk()
	_look_again()


func _show_desk() -> void:
	var desk: Node3D = get_node("Desk") as Node3D
	desk.visible = desk_place != ""
	for place: String in DESK_PLACES:
		for kind: String in ["Plug", "Run"]:
			(get_node("Runs/" + kind + DESK_PLACES[place]) as Node3D).visible = place in [desk_place, second_place] and place != ""
	if desk_place != "":
		desk.transform = place_of("Desk" + DESK_PLACES[desk_place])
	_solid("Desk", desk_place != "")
	var solid: CollisionShape3D = get_node("Solid/Desk") as CollisionShape3D
	solid.transform = desk.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.375, 0))
	_show_chair()
	var now: Array = _surfaces.duplicate(true)
	if desk_place != "":
		var turned: bool = desk_place == "mirrors"
		var size := Vector2(DESK_SIZE.y, DESK_SIZE.x) if turned else DESK_SIZE
		now.append([Rect2(desk.position.x - size.x / 2.0, desk.position.z - size.y / 2.0, size.x, size.y), DESK_TOP])
	if second_place != "":
		now.append(_second_top)
	set_meta("cable_surfaces", now)


## What the firm has carried in besides the desk: cables on hook 2, the key on hook 1, two boxes, a thermos
## and the router. The router is shown with it, because it stands there from the same evening.
func set_furniture(in_place: bool) -> void:
	_find()
	furniture = in_place
	_show_furniture()
	_look_again()


func _show_furniture() -> void:
	for thing: Node in get_node("Firm").get_children():
		if thing.name != &"Chair" and not LAMP_THINGS.has(str(thing.name)):
			(thing as Node3D).visible = furniture
	_solid("Boxes", furniture)


## The start lamp: "counter" as it was put down, "window" on its hooks, or "" when it is not here. It is simply so. When it
## is hung by hand, start_lamp().set_hanging(true, false) after this lets it be heard and swing.
func set_start_lamp(where: String) -> void:
	_find()
	var wanted: String = where if LAMP_PLACES.has(where) else ""
	var changed: bool = wanted != start_lamp_at
	start_lamp_at = wanted
	_show_start_lamp()
	if not changed:
		return
	if is_node_ready():
		start_lamp().set_hanging(wanted == "window", true)
	_look_again()
	start_lamp_moved.emit(wanted)


func start_lamp() -> StartLampView:
	return get_node("Firm/StartLamp") as StartLampView


## Where it goes, in the world: for the hands that carry it. `where` is "counter" or "window".
func start_lamp_place(where: String) -> Transform3D:
	return global_transform * (get_node("LampPlaces/" + LAMP_PLACES[where]) as Node3D).transform


## Its lead belongs to where it is, and lets go when it is lifted. The hooks answer only while somebody has it in the arms.
func set_start_lamp_carried(on: bool) -> void:
	(get_node("Firm/LampHooks") as Interactable).enabled = on
	(get_node("Firm/StartLamp/LampPickUp") as Interactable).enabled = not on and start_lamp_at == "counter"
	for lead: String in ["StartLampLead", "StartLampCoil"]:
		(get_node("Firm/" + lead) as Node3D).visible = not on and start_lamp_at == ("window" if lead == "StartLampLead" else "counter")


func _show_start_lamp() -> void:
	var lamp: Node3D = get_node("Firm/StartLamp") as Node3D
	lamp.visible = start_lamp_at != ""
	if start_lamp_at != "":
		lamp.transform = (get_node("LampPlaces/" + LAMP_PLACES[start_lamp_at]) as Node3D).transform
	set_start_lamp_carried(false)


## "r8", or anything else for the attic's R5.
func set_router(which: String) -> void:
	(get_node("Firm/Router") as DeviceView).show_model(which)


## The chair stands at the last place, turned half away. With a desk in the room it is the desk's.
func _show_chair() -> void:
	var chair: Node3D = get_node("Firm/Chair") as Node3D
	if desk_place == "":
		chair.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(74.0)), Vector3(-1.34, 0, -1.52))
	else:
		chair.transform = chair_at_desk()
	(get_node("Solid/Chair") as CollisionShape3D).position = chair.position + Vector3(0, 0.45, 0)


## The bicycle under the window. Somebody's, sometimes.
func set_bicycle(there: bool) -> void:
	bicycle = there
	(get_node("Outside/Bicycle") as Node3D).visible = there


## Whether anybody can walk into it. While it is being put together there is only floor.
func set_desk_solid(on: bool) -> void:
	_solid("Desk", on and desk_place != "")
	(get_node("Solid/Chair") as CollisionShape3D).disabled = not on


## Where the chair stands when somebody has rolled it up to the desk.
func chair_at_desk() -> Transform3D:
	var seat: Transform3D = place_of("Seat" + DESK_PLACES[desk_place])
	return Transform3D(seat.basis, Vector3(seat.origin.x, 0, seat.origin.z))


func _solid(solid_name: String, on: bool) -> void:
	(get_node("Solid/" + solid_name) as CollisionShape3D).disabled = not on


## Where a named place is, in the room's own metres. See _places() in tools/godot/build_office.gd.
func place_of(place_name: String) -> Transform3D:
	var mark: Node3D = get_node_or_null("Places/" + place_name) as Node3D
	if mark == null:
		push_error("The office has no place called " + place_name)
		return Transform3D.IDENTITY
	return mark.transform


# ---------------------------------------------------------------------------
# Lamps

## The switch by the door: the globes over the places. One of them is dead until it is mended.
func set_lights(on: bool) -> void:
	_find()
	var changed: bool = on != lights
	lights = on
	_show_lamps()
	_show_light()
	_look_again()
	if changed:
		lights_changed.emit(on)


func set_globe_mended(on: bool) -> void:
	_find()
	globe_mended = on
	_show_lamps()
	_show_light()
	_look_again()


func set_desk_lamp(on: bool) -> void:
	_find()
	var changed: bool = on != desk_lamp
	desk_lamp = on
	_show_lamps()
	_look_again()
	if changed:
		desk_lamp_changed.emit(on)


func _show_lamps() -> void:
	var lit: Array[bool] = [lights, lights and globe_mended]
	for i: int in 2:
		_bulbs[i].visible = lit[i]
		_bulbs[i].light_energy = _bulb_energy[i] * lerpf(1.0, NIGHT_GLOBE, _night)
		_globe_skins[i].emission_energy_multiplier = _globe_energy if lit[i] else 0.0
	_fill.visible = lights
	_fill.light_energy = _fill_energy * lerpf(1.0, NIGHT_FILL, _night)
	(get_node("Desk/DeskLight") as OmniLight3D).visible = desk_lamp
	InArms.dark = 0.0 if lights else _night


## What is carried is lit as on any evening everywhere else.
func _exit_tree() -> void:
	InArms.dark = 0.0


# ---------------------------------------------------------------------------
# The drying hood

## Its plug is in the wall, or hangs where the hairdresser tied it up. `at_once` for a room that is only shown.
func set_hood(on: bool, at_once: bool = true) -> void:
	_find()
	var changed: bool = on != hood
	hood = on
	if _hood_tween != null:
		_hood_tween.kill()
	var plug: Node3D = get_node("Runs/HoodPlug") as Node3D
	var run: CableRun = get_node("Runs/HoodRun") as CableRun
	if _hood_run.is_empty():
		_hood_run = run.points
		_hood_plug = plug.transform
	run.points = _hood_run
	plug.transform = _hood_plug
	_show_hood_lead(on)
	if at_once or not changed or not is_inside_tree():
		_show_hood_heat(1.0 if on else 0.0)
		return
	# Out of the elastic and over to the socket, or back.
	_show_hood_lead(true)
	_hood_tween = create_tween()
	_hood_tween.tween_method(_reach_socket, 0.0 if on else 1.0, 1.0 if on else 0.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
	_hood_tween.tween_callback(_show_hood_lead.bind(on))
	_hood_tween.tween_method(_show_hood_heat, _hood_heat, 1.0 if on else 0.0, 1.6 if on else 0.7)


func _show_hood_lead(plugged: bool) -> void:
	(get_node("Runs/HoodPlug") as Node3D).visible = plugged
	(get_node("Runs/HoodRun") as Node3D).visible = plugged
	(get_node("Salon/DryingHood").find_child("HoodLead", true, false) as Node3D).visible = not plugged
	(get_node("Runs/PullHood") as Node3D).position = Vector3(1.99, 0.25, -0.50) if plugged else Vector3(1.86, 0.36, -0.38)


## Where the plug is while the hand has it: 0 where it hung, 1 in the wall.
func _reach_socket(part: float) -> void:
	var hung := Vector3(1.87, 0.33, -0.37)
	var off: Vector3 = (hung - _hood_plug.origin) * (1.0 - part) + Vector3(-0.10, 0.03, 0) * sin(part * PI)
	(get_node("Runs/HoodPlug") as Node3D).transform = Transform3D(Basis(Vector3.BACK, (1.0 - part) * 1.1) * _hood_plug.basis, _hood_plug.origin + off)
	var points: PackedVector3Array = _hood_run.duplicate()
	for i: int in points.size():
		points[i] += off * smoothstep(0.35, 1.0, float(i) / float(points.size() - 1))
	(get_node("Runs/HoodRun") as CableRun).points = points


## The lamp on its side, and the glow of the wires up in the bowl.
func _show_hood_heat(heat: float) -> void:
	_hood_heat = heat
	for entry: Array in [["HoodGlow", 1.5], ["HoodBowlGlow", 0.50]]:
		var glow: Light3D = get_node("Lights/" + str(entry[0])) as Light3D
		glow.visible = heat > 0.0
		glow.light_energy = float(entry[1]) * heat
	if _hood_pilot == null:
		var pilot: MeshInstance3D = get_node("Salon/DryingHood").find_child("HoodPilot", true, false) as MeshInstance3D
		_hood_pilot = StandardMaterial3D.new()
		_hood_pilot.albedo_color = Color("6e2018")
		_hood_pilot.roughness = 0.3
		_hood_pilot.emission_enabled = true
		_hood_pilot.emission = Color("ff4a26")
		pilot.material_override = _hood_pilot
	_hood_pilot.emission_energy_multiplier = 4.5 * heat
	# The smoked edge has the wires behind it, and is seen from the door.
	if _hood_smoke == null:
		var smoke: MeshInstance3D = get_node("Salon/DryingHood").find_child("HoodVisor", true, false) as MeshInstance3D
		_hood_smoke = smoke.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		_hood_smoke.emission_enabled = true
		_hood_smoke.emission = Color("ff7a35")
		smoke.material_override = _hood_smoke
	_hood_smoke.emission_energy_multiplier = HOOD_EDGE * heat


# ---------------------------------------------------------------------------
# Outside, by the calendar and the hour

## The evening of this day of the story, by the same calendar as the garage (SeasonLight).
func set_day(day: int, seconds: float = 0.0) -> void:
	_day = day
	_find()
	if _hour >= 0.0:
		_late = _darkness()
	var wanted: float = _light_of(day)
	var lies: Vector3 = SeasonLight.ground_for(day)
	if _day_tween != null:
		_day_tween.kill()
	if seconds <= 0.0 or not is_inside_tree():
		_lies = lies
		_show_amount(wanted)
		_look_again()
		return
	_day_tween = create_tween()
	_day_tween.tween_property(self, "_lies", lies, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_day_tween.parallel().tween_method(_show_amount, _amount, wanted, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_day_tween.tween_callback(_look_again)


## Whether anybody is here by day in winter. The calendar only knows its evenings.
func set_by_day(on: bool) -> void:
	if on == _by_day:
		return
	_by_day = on
	_find()
	_show_amount(_light_of(_day))
	_look_again()


func _light_of(day: int) -> float:
	return maxf(SeasonLight.amount_for(day), WINTER_DAY) if _by_day else SeasonLight.amount_for(day)


## The hour of the evening. The sun goes on over the square, and the street lamp comes on some time after it has gone.
func set_clock(hour: int, minute: int) -> void:
	_find()
	var was: float = _hour
	_hour = float(hour) + float(minute) / 60.0
	if is_equal_approx(was, _hour):
		return
	if _hour_tween != null:
		_hour_tween.kill()
	if was < 0.0 or absf(_hour - was) > 3.0 or not is_inside_tree():
		_show_hour(_hour)
		return
	_hour_tween = create_tween()
	_hour_tween.tween_method(_show_hour, _seen_hour, _hour, SUN_MOVES).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hour_tween.tween_callback(_look_again)


func _show_hour(hour: float) -> void:
	_seen_hour = hour
	_late = _darkness()
	_show_light()


## How dark this hour of this day is, 0 to 1.
func _darkness() -> float:
	return smoothstep(0.5, DARK_AT, -SeasonLight.sun_at(_day, _seen_hour).y)


## After the sun has gone: the street lamp and lit windows. Gittan's is always lit.
func set_late(on: bool, seconds: float = 0.0) -> void:
	_find()
	var wanted: float = 1.0 if on else 0.0
	if _late_tween != null:
		_late_tween.kill()
	if seconds <= 0.0 or not is_inside_tree():
		_show_late(wanted)
		_look_again()
		return
	_late_tween = create_tween()
	_late_tween.tween_method(_show_late, _late, wanted, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_late_tween.tween_callback(_look_again)


func _show_amount(amount: float) -> void:
	_amount = amount
	_show_light()


func _show_late(late: float) -> void:
	_late = late
	_show_light()


## Everything that comes from outside. The light follows three things: how far the summer has come, where the sun
## stands, and how dark it is after it has gone. What lies on the ground is asked for by itself.
func _show_light() -> void:
	if not _found or _amount < 0.0:
		return
	# In winter it is day for a few hours, also when the calendar only knows its evenings.
	var amount: float = _amount if _hour < 0.0 else maxf(_amount, WINTER_DAY * SeasonLight.daylight_at(_day, _seen_hour))
	var day: float = 1.0 - _late
	var glow: float = clampf(1.0 - absf(amount - 0.3) / 0.3, 0.0, 1.0)
	var horizon: Color = SeasonLight.DARK_HORIZON.lerp(SeasonLight.BRIGHT_HORIZON, amount).lerp(SeasonLight.DUSK_HORIZON, glow * 0.45)
	var top: Color = SeasonLight.DARK_TOP.lerp(SeasonLight.BRIGHT_TOP, amount)
	# The sky over there is warm while the sun is close to the edge.
	var sun_at: Vector2 = SeasonLight.sun_at(_day, _seen_hour)
	var low_sun: float = 1.0 - smoothstep(-1.0, 13.0, sun_at.y)
	horizon = horizon.lerp(SeasonLight.DUSK_HORIZON, low_sun * 0.55 * amount)
	# After sunset there is still a band of light in the north, more of it in June.
	horizon = horizon.lerp(Color("31475f").lerp(Color("6f86a0"), amount), _late)
	top = top.lerp(Color("8f9bb0"), low_sun * 0.55 * amount * day)
	top = top.lerp(Color("0b1526").lerp(Color("25395a"), amount), _late)
	_sky.sky_top_color = top
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon
	_sky.ground_bottom_color = SeasonLight.DARK_GROUND.lerp(SeasonLight.BRIGHT_GROUND, amount * day)
	# When it has gone the sky fades faster than it changes colour.
	var dusk: float = maxf(_late, 1.0 - smoothstep(-5.0, 2.0, sun_at.y))
	var strength: float = lerpf(lerpf(1.0, 2.4, amount), 0.9, dusk) * (1.0 - 0.25 * low_sun * (1.0 - dusk))
	# One looks at the sky itself with eyes that have the lamps in here to go by.
	environment.background_energy_multiplier = strength * lerpf(1.0, DUSK_SKY, dusk * amount)

	# The sun comes in over the low houses across the square.
	var sunny: float = amount * amount * day * smoothstep(-0.8, 10.0, sun_at.y)
	_sun.visible = sunny > 0.004
	var warm: Color = SUN_LOW.lerp(SUN_EVENING, smoothstep(0.0, 14.0, sun_at.y)).lerp(SUN_DAY, smoothstep(14.0, 34.0, sun_at.y))
	_sun.light_color = SeasonLight.DARK_SUN.lerp(warm, clampf(amount * 1.6, 0.0, 1.0))
	_sun.light_energy = 2.7 * sunny
	var up: float = deg_to_rad(maxf(sun_at.y, 0.5))
	var aside: float = sun_at.x - FACES
	_sun.transform = Transform3D(Basis.looking_at(Vector3(sin(aside) * cos(up), -sin(up), -cos(aside) * cos(up))), Vector3(-6, 4, 9))

	var edge: Vector3 = SeasonLight._seen(horizon) * strength
	var above: Vector3 = SeasonLight._seen(top) * strength
	var from_sky: Vector3 = (edge * 0.6 + above * 0.4) * lerpf(0.62, 0.78, amount)
	var lying: float = amount * day * smoothstep(-0.8, 20.0, sun_at.y)
	from_sky += SeasonLight._seen(warm.lerp(Color.WHITE, 0.25 * smoothstep(4.0, 20.0, sun_at.y))) * THROWN * lying
	# The whole west is lit while it goes down, and that reaches what the sun does not. It goes soon after it.
	from_sky += SeasonLight._seen(SeasonLight.DUSK_HORIZON) * 1.7 * low_sun * (1.0 - dusk) * (1.0 - dusk) * amount
	from_sky *= Vector3(1.0, 1.0, 1.0).lerp(Vector3(1.08, 0.98, 0.70), low_sun * (1.0 - dusk) * amount)
	from_sky *= Vector3(1.0, 1.0, 1.0).lerp(Vector3(0.62, 0.86, 1.25), dusk * amount)
	for material: ShaderMaterial in _outside:
		material.set_shader_parameter("sky_light", from_sky)
		material.set_shader_parameter("haze", edge)
		material.set_shader_parameter("melt", _lies.y)
		material.set_shader_parameter("snow_colour", SeasonLight.SNOW.lerp(SeasonLight.THAW, _lies.x * 0.7))
		material.set_shader_parameter("green", _lies.z)
		material.set_shader_parameter("leaves", SeasonLight.leaves_for(_day))
		material.set_shader_parameter("autumn", SeasonLight.autumn_for(_day))
	var dark: float = clampf(maxf(_late, 1.0 - (amount - 0.22) / 0.12), 0.0, 1.0)
	_lit_panes.set_shader_parameter("lamp", lerpf(1.3, 2.2, dark))
	# It has an eye of its own for the dark, and is lit or not.
	var lit: float = maxf(smoothstep(0.18, 0.30, _late), smoothstep(0.35, 0.6, dark))
	_street_glass.emission_energy_multiplier = 5.0 * lit
	_street_light.visible = lit > 0.0
	_street_light.light_energy = STREET_LAMP * lit
	_sign_paint.albedo_color = _sign_gold.lerp(Color("1c120b"), 0.96 * smoothstep(0.1, 0.6, lying))  # against the light
	_sign_paint.emission_energy_multiplier = 0.10 * dark  # the street lamp is behind the letters
	var leaves: Node3D = get_node("Outside/Square").find_child("Leaves", true, false) as Node3D
	leaves.visible = SeasonLight.leaves_for(_day) > 0.0

	# What the sky gives through the pane. Through the paper it is less, and brown.
	var sky_colour := Color(edge.x, edge.y, edge.z)
	var most: float = maxf(maxf(sky_colour.r, sky_colour.g), maxf(sky_colour.b, 0.001))
	var hue := Color(sky_colour.r / most, sky_colour.g / most, sky_colour.b / most)
	hue = hue.lerp(Color("cfd3cc"), 0.45)  # what comes in has been on stone and plaster first
	var street := Color("ffb873")
	_paper_skin.set_shader_parameter("through", edge * 0.42 + Vector3(street.r, street.g, street.b) * 0.055 * dark)
	_paper_skin.set_shader_parameter("sun_through", 0.34)
	_window_light.light_color = hue.lerp(Color("d59a58"), 0.80 * _paper_part)
	_window_light.light_energy = most * lerpf(1.15, 0.45, _paper_part) + sunny * lerpf(0.35, 0.75, _paper_part)
	_door_light.light_color = hue
	_door_light.light_energy = most * 0.45
	_night = dusk
	environment.sdfgi_energy = _bounce * lerpf(1.0, NIGHT_BOUNCE, _night)
	_show_lamps()
	_show_low(most, sunny)


## The presets set the environment and know nothing of the room. Low has no bounced light, so the room
## gives a flat one here: of the lamps, of the window, and of the paper when it is up.
func _show_low(sky_strength: float, sunny: float) -> void:
	_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR if _low else ReflectionProbe.AMBIENT_DISABLED
	var from_lamps: float = (0.22 if lights else 0.0) + (0.12 if lights and globe_mended else 0.0) + (0.03 if desk_lamp else 0.0)
	from_lamps *= lerpf(1.0, NIGHT_FLAT, _night)
	var from_window: float = minf(sky_strength * (0.05 if paper else 0.17) + sunny * (0.05 if paper else 0.12), 0.34)
	var total: float = from_lamps + from_window + 0.012
	_probe.ambient_color = LOW_LAMP.lerp(LOW_PAPER if paper else LOW_DAY, from_window / total)
	_probe.ambient_color_energy = total


## The picture in shiny things is taken once. It is taken again when something has changed.
func _look_again() -> void:
	if _probe != null:
		_probe.max_distance = 0.01 if _probe.max_distance == 0.0 else 0.0


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var low: bool = environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR
	if low != _low:
		_low = low
		environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if low else Environment.REFLECTION_SOURCE_SKY
		_show_light()
