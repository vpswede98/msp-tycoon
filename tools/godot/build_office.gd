extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/office.tscn: the firm's first premises, in Gittan's house, spring 2008.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_office.gd
##
## This script is the source of the scene. Change a position here and run it again.
##
## A room still dressed for another trade. It was a hairdresser's for 31 years, and closed a month ago.
## What they could not carry, or did not want, is where it was used.
##
## In metres, floor at y = 0. The street is +z, and the evening sun comes from there.
##   The room       x -2.10 .. 2.10   z -3.40 .. 3.40   2.90 high
##   The window     x -1.85 .. 0.55   y 0.72 .. 2.42    in the street wall
##   The door       x  0.95 .. 1.85
##   The places     along the left wall, at z 1.95, 0.80, -0.38 and -1.52
##
## The desk is one node, `Desk`. The room moves it between the three marks DeskWindow, DeskMirrors
## and DeskSink. What is on it and under it is in the desk's own metres: front +z, floor at y = 0.

const SCENE := "res://game/places/office.tscn"
const ENVIRONMENT := "res://game/places/office_environment.tres"
const RoomScript := preload("res://game/places/office_room.gd")
const WallCalendarScript := preload("res://game/devices/wall_calendar.gd")
const SketchPaperScript := preload("res://game/devices/sketch_paper.gd")
const StartLampScript := preload("res://game/devices/start_lamp_view.gd")

const HIGH := 2.90
const PLACES: Array[float] = [1.95, 0.80, -0.38, -1.52]
const GLOBE_X := -1.42
const WARM := Color("ffe9cf")   ## an ordinary bulb in opal glass
const DESK_TOP := 0.735
const HOOD_LAYER := 1 << 13   ## the bowl of the drying hood, for the light inside it
const STREET_LAYER := 1 << 14 ## what stands outside: the lamp over the pavement lights that and nothing in here
const SHADE_LAYER := 1 << 10  ## what only the sun is stopped by: the lamps in here light the paper too


func _init() -> void:
	_begin("Office")
	scene_root.set_script(RoomScript)
	for group: String in ["Room", "Outside", "Salon", "Mirrors", "Firm", "Desk", "Runs", "Papers", "Brought", "Lights", "Places", "LampPlaces"]:
		_group(group)
	_house()
	_outside()
	_salon()
	_mirrors()
	_counter()
	_places()
	_papers()
	_desk()
	_firm()
	_start_lamp()
	_carried_in()
	_lights()
	_hood_lead()
	for lamp: Node in scene_root.find_children("*", "Light3D", true, false):
		if not lamp is DirectionalLight3D:
			(lamp as Light3D).shadow_caster_mask = 0xFFFFFFFF & ~SHADE_LAYER
	_environment()
	_collision()
	scene_root.set_meta("cable_surfaces", _surfaces())
	scene_root.set_meta("cable_floors", [Rect2(-2.07, -3.37, 4.14, 6.93)])
	for thing: String in ["Desk/Pc", "Desk/Monitor", "Mirrors/Mirror1", "Mirrors/Mirror2", "Mirrors/Mirror3", "Mirrors/Towels", "Salon/HoodChair", "Salon/DryingHood", "Brought/ShopBox", "Brought/OldRouter",
			"Desk/Keyboard", "Desk/Mouse", "Desk/Mug", "Desk/Plugs", "Firm/Chair"]:
		if scene_root.has_node(thing):
			_goes_round(scene_root.get_node(thing) as Node3D)
		else:
			print("BUILD_OFFICE no ", thing)
	scene_root.set_meta("environment", scene_root.get("environment"))
	for group: String in ["Salon", "Mirrors", "Firm", "Desk", "Runs", "Papers", "Brought"]:
		for thing: Node in _in(group).get_children():
			if thing.name != &"Counter":
				_quiet(thing)

	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, SCENE)
	print("BUILD_OFFICE result=%d nodes=%d grey=%s" % [result, _count(scene_root), ",".join(_missing)])
	scene_root.free()
	quit(0 if result == OK else 1)


# ---------------------------------------------------------------------------
# The house

func _house() -> void:
	var room: Node3D = _in("Room")
	var paper: Material = _material("SalonWall", Color("c9b79c"))
	_span(room, "Floor", Vector3(-2.3, -0.2, -3.6), Vector3(2.3, 0, 3.42), _material("SalonFloor", Color("4c5a4c")))
	_span(room, "Ceiling", Vector3(-2.3, HIGH, -3.6), Vector3(2.3, HIGH + 0.2, 3.7), _material("SalonCeiling", Color("cfc8b6")))
	_span(room, "Left", Vector3(-2.3, 0, -3.6), Vector3(-2.1, HIGH, 3.7), paper)
	_span(room, "Right", Vector3(2.1, 0, -3.6), Vector3(2.3, HIGH, 3.7), paper)
	_span(room, "Back", Vector3(-2.1, 0, -3.6), Vector3(2.1, HIGH, -3.4), paper)
	# The street wall, round the window and the door.
	_span(room, "StreetLow", Vector3(-1.85, 0, 3.4), Vector3(0.55, 0.72, 3.7), paper)
	_span(room, "StreetHigh", Vector3(-1.85, 2.42, 3.4), Vector3(0.55, HIGH, 3.7), paper)
	_span(room, "StreetLeft", Vector3(-2.1, 0, 3.4), Vector3(-1.85, HIGH, 3.7), paper)
	_span(room, "StreetMiddle", Vector3(0.55, 0, 3.4), Vector3(0.94, HIGH, 3.7), paper)
	_span(room, "StreetRight", Vector3(1.86, 0, 3.4), Vector3(2.1, HIGH, 3.7), paper)
	_span(room, "OverDoor", Vector3(0.94, 2.42, 3.4), Vector3(1.86, HIGH, 3.7), paper)
	_place(room, "office_trim", "Trim", Vector3.ZERO)
	_place(room, "panel_radiator_a", "Radiator", Vector3(-0.70, 0, 3.4), 180.0)

	var window: Node3D = _place(room, "office_window", "Window", Vector3(-0.65, 0.72, 3.4), 180.0)
	_no_shadow(window, ["Pane"])
	var paper_up: Node3D = _place(room, "window_paper", "WindowPaper", Vector3.ZERO)
	_no_shadow(paper_up, ["Paper", "WindowPaper"])
	# What was written on it, for the street. From in here it is the wrong way round, and shows through.
	_hand(paper_up, "Farewell", "STÄNGT", _at(-0.40, 1.66, 3.5735, 0.0), 0.185, Color(0.10, 0.085, 0.07, 0.62), 1.4)
	_hand(paper_up, "Thanks", "TACK FÖR 31 ÅR", _at(-0.37, 1.42, 3.5735, 0.0), 0.098, Color(0.10, 0.085, 0.07, 0.55), 0.6)
	for text: String in ["Farewell", "Thanks"]:
		var pen: Label3D = paper_up.get_node(text) as Label3D
		pen.double_sided = true
		pen.no_depth_test = false
		pen.alpha_cut = Label3D.ALPHA_CUT_DISABLED
		pen.shaded = false
		pen.outline_size = 7
		pen.outline_modulate = pen.modulate
		pen.render_priority = 1
		pen.position.z = 3.5335  # in front of the creases
	# The sun lights the paper and stops there. This stands behind it and takes the shadow. It goes down into the sill: through a gap of
	# some centimetres the evening sun drew a strip of white dots on it.
	var shade: MeshInstance3D = _box(paper_up, "PaperShade", Vector3(2.32, 1.60, 0.004), Vector3(-0.64, 1.540, 3.520), _plain(Color("a67c4e")))
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shade.layers = SHADE_LAYER
	var take_down: Node3D = _spot(paper_up, "TakeDown", "paper", "window", Vector3(-0.65, 1.56, 3.53), 0.12, 2.3)
	take_down.set("half", Vector2(1.10, 0.74))
	take_down.set("priority", 3)
	_place(room, "window_paper_rests", "PaperRests", Vector3.ZERO)

	_sign(room, window)

	var door: Node3D = _place(room, "office_door", "Door", Vector3(0.95, 0, 3.4), 180.0)
	_no_shadow(door, ["Pane", "Glass"])
	_spot(room, "UseDoor", "leave", "office", Vector3(1.40, 1.05, 3.50), 0.42, 1.9)
	# 0.12 is added all round it: to the edge of the opening in the wall, 0.94 to 1.86, and not out on the wallpaper.
	_wide_door(room.get_node("UseDoor"), Vector2(0.34, 0.95))
	_place(room, "door_mat", "DoorMat", Vector3(1.37, 0, 3.02), 177.0)
	_spot(room, "UseLights", "light", "office", Vector3(2.08, 1.10, 3.12), 0.09, 1.7)


## Glass and thin paper let the light by. What is set inside a model is only kept when it may be edited.
func _no_shadow(thing: Node3D, parts: Array[String]) -> void:
	scene_root.set_editable_instance(thing, true)
	for part: String in parts:
		var mesh: GeometryInstance3D = thing.find_child(part, true, false) as GeometryInstance3D
		if mesh == null:
			push_error("No part %s in %s" % [part, thing.name])
			continue
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The firm's name on the outside of the glass, painted by hand. office_room.gd writes it and makes
## it fit. It reads from the street.
func _sign(room: Node3D, window: Node3D) -> void:
	var sign_at: Transform3D = _marker(window, "Sign")
	var painted := StandardMaterial3D.new()
	painted.albedo_color = Color("d9cda9")
	painted.roughness = 0.45
	painted.backlight_enabled = true
	painted.backlight = Color("6b5f45")
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis.IDENTITY, sign_at.origin)
	_add(room, holder, "Sign")
	for entry: Array in [["Name", 0.13, 700], ["Line", -0.13, 400]]:
		var text := TextMesh.new()
		text.font = _system_font(["Georgia", "Times New Roman"], int(entry[2]))
		text.font_size = 64
		text.depth = 0.0012
		text.curve_step = 1.5
		var instance := MeshInstance3D.new()
		instance.mesh = text
		instance.material_override = painted
		instance.position = Vector3(0, float(entry[1]), 0)
		instance.visible = false  # nothing is painted yet
		_add(holder, instance, entry[0] as String)
	# One stroke of the brush under the name. It is thicker where she pressed.
	var stroke := SurfaceTool.new()
	stroke.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in 41:
		var u: float = float(i) / 40.0
		var x: float = (u - 0.5) * 1.0
		var y: float = 0.012 * sin(u * 5.2 + 0.4) - 0.006 * u
		var thick: float = 0.0085 * pow(sin(PI * clampf(u * 0.97 + 0.015, 0.0, 1.0)), 0.45) * (1.0 + 0.35 * sin(u * 9.0 + 1.0))
		stroke.set_normal(Vector3(0, 0, 1))
		stroke.add_vertex(Vector3(x, y - thick, 0))
		stroke.set_normal(Vector3(0, 0, 1))
		stroke.add_vertex(Vector3(x, y + thick, 0))
	var line := MeshInstance3D.new()
	line.mesh = stroke.commit()
	var both: StandardMaterial3D = painted.duplicate() as StandardMaterial3D
	both.cull_mode = BaseMaterial3D.CULL_DISABLED
	line.material_override = both
	line.visible = false
	_add(holder, line, "Stroke")


func _outside() -> void:
	var outside: Node3D = _in("Outside")
	var square: Node3D = _place(outside, "outside_square", "Square", Vector3.ZERO)
	for part: Node in square.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh.layers |= STREET_LAYER
		if ["GittanWindow", "SquareWindows", "SquareLampGlass"].has(str(mesh.name)):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene_root.set_editable_instance(square, true)
	_label(square, "YarnText", "GARN & TRÅD", _at(2.955, 2.52, 7.10, -90.0), 0.30, letter_font, Color("3b2f26"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	# The card in her window, until somebody has said yes. It hangs inside the glass, on two threads.
	var card := Node3D.new()
	card.transform = _at(3.045, 1.86, 6.86, -90.0)
	_add(outside, card, "ToLet")
	card.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(-1.6))
	var board: MeshInstance3D = _box(card, "Card", Vector3(0.62, 0.30, 0.004), Vector3.ZERO, _plain(Color("d8cfb8"), 0.9, 0.25))
	board.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var words: Label3D = _hand(card, "CardText", "LOKAL\nUTHYRES", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.004)), 0.115, MARKER_BLACK, 1.0)
	words.shaded = false
	words.outline_size = 8
	words.outline_modulate = MARKER_BLACK

	var bicycle: Node3D = _place(outside, "bicycle", "Bicycle", Vector3(-0.02, -0.16, 4.12), 1.5, Vector3(-9.0, 0, 0))
	for part: Node in bicycle.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		(part as MeshInstance3D).layers |= STREET_LAYER
	scene_root.set_editable_instance(bicycle, true)

	# Under the glass of the lamp that hangs over the pavement.
	var lamp: OmniLight3D = _omni("StreetLamp", Vector3(-3.0, 4.45, 6.66), Color("ffb873"), 2.6, 12.0, false)
	lamp.light_cull_mask = STREET_LAYER
	lamp.light_specular = 0.0
	lamp.light_indirect_energy = 0.0
	lamp.light_volumetric_fog_energy = 0.0
	lamp.visible = false

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 1.4
	sun.light_angular_distance = 0.0  # a wide sun makes the edges grainy and thin things a twisted rope
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.33
	sun.directional_shadow_max_distance = 22.0
	_add(outside, sun, "EveningSun")


# ---------------------------------------------------------------------------
# What the hairdresser left

func _salon() -> void:
	var here: Node3D = _in("Salon")
	_place(here, "place_shelf", "PlaceShelf", Vector3(-2.1, 0.905, PLACES[3]), 90.0, Vector3(0, 0, -0.7))
	_place(here, "wash_sink", "Basin", Vector3(-1.20, 0, -3.4), 0.0)
	var shelf: Node3D = _place(here, "back_shelf", "BackShelf", Vector3(0.62, 1.83, -3.4), 0.0)
	_label_round(shelf, "TinText", "spolar, små", _marker(shelf, "Label_Tin", shelf), 0.1069, 0.0150, hand_font, PEN_BLUE)
	_place(here, "leftovers", "Leftovers", Vector3.ZERO)
	# On the nail where the poster of the haircut hung. It is smaller than the poster was.
	var calendar: Node3D = _place(here, "office_calendar", "WallCalendar", Vector3(-0.258, 1.962, -3.398), 0.0, Vector3(0, 0, -0.9))
	calendar.set_script(WallCalendarScript)
	calendar.set("own_words", true)
	_spot(calendar, "UseCalendar", "thing", "calendar", Vector3(0, -0.27, 0.01), 0.24, 2.6)
	_place(here, "broom", "Broom", Vector3(-1.82, 0, -3.10), 14.0)
	var hood: Node3D = _place(here, "drying_hood", "DryingHood", Vector3(1.66, 0, -0.74), -90.0 + 5.0)
	_no_shadow(hood, ["HoodVisor"])
	_spot(here, "LookHood", "look", "hood", Vector3(1.66, 1.50, -0.74), 0.20, 1.8)
	_spot(here, "PlugHood", "hood", "hood", Vector3(1.66, 1.50, -0.74), 0.21, 2.1)
	_place(here, "hood_chair", "HoodChair", Vector3(1.66, 0, -0.74), -90.0 + 8.0)
	_spot(here, "LookBasin", "look", "basin", Vector3(-1.20, 0.92, -3.06), 0.24, 1.8)
	_spot(here, "LookPlaces", "look", "ovals", Vector3(-2.08, 1.45, 0.21), 0.42, 2.4)

	var hooks: Node3D = _place(here, "hook_board", "Hooks", Vector3(2.1, 1.66, 2.36), -90.0, Vector3(0, 0, 0.5))
	_hand(hooks, "Four", "4", _marker(hooks, "Label_4", hooks), 0.026, PEN_BLUE, 4.0)
	_place(hooks, "cape", "Cape", _marker(hooks, "Hook_3", hooks).origin)
	_spot(hooks, "LookHooks", "look", "hooks", Vector3(0, 0, 0.04), 0.22, 1.8)
	_place(here, "price_board", "PriceBoard", Vector3(2.1, 1.78, 0.46 + 0.62), -90.0, Vector3(0, 0, -1.3))


func _mirrors() -> void:
	# Faces to the wall, as you put a thing you are going to fetch. The label tells the size, and is from the glazier.
	var here: Node3D = _in("Mirrors")
	_place(here, "mirror_towels", "Towels", Vector3(1.875, 0, -1.95), -90.0)
	_place(here, "mirror_back_a", "Mirror1", Vector3(1.895, 0.026, -1.56), -90.0 + 1.5, Vector3(-10.0, 0, 0))
	_place(here, "mirror_back_c", "Mirror2", Vector3(1.905, 0.034, -2.40), -90.0 - 2.0, Vector3(-10.5, 0, 0))
	_place(here, "mirror_back_b", "Mirror3", Vector3(1.838, 0.034, -2.06), -90.0 + 2.5, Vector3(-11.5, 0, 0))
	_hand(here.get_node("Mirror3") as Node3D, "Whose", "Gun-Britts\nhämtas", _marker(here.get_node("Mirror3") as Node3D, "Label", here.get_node("Mirror3")) * Transform3D(Basis(Vector3(0, 0, 1), PI), Vector3(0, -0.29, 0.001)), 0.040, Color("d8d2c2"), 5.0)
	_spot(here, "LookMirrors", "look", "mirrors", Vector3(1.88, 0.50, -1.98), 0.36, 1.9)


## Where they paid. The line comes in here, because the card machine did.
func _counter() -> void:
	var here: Node3D = _in("Salon")
	_place(here, "salon_counter", "Counter", Vector3(1.850, 0, 1.10), -90.0)
	_spot(here, "LookTill", "look", "till", Vector3(1.83, 0.96, 1.34), 0.12, 1.7)
	var fibre: Node3D = _device(here, "fibre_box", "Fibre", "o_fibre", PackedStringArray(["lan"]), Vector3(2.1, 1.34, 0.66), -90.0, Vector3(-0.09, 0.07, 0.13))
	_spot(fibre, "LookFibre", "look", "o_fibre", Vector3(0, 0.03, 0.04), 0.09, 1.8)
	_plugged(here, "FibrePower", "b", Vector3(2.0898, 1.130, 0.978), 2.0,
			[Vector3(2.06, 1.00, 0.95), Vector3(2.07, 0.975, 0.80), Vector3(2.075, 1.06, 0.62)], _marker(fibre, "Cable_Power").origin, LEAD_GREY)


## Something plugged into the wall, with its lead.
func _plugged(parent: Node3D, lead_name: String, variant: String, socket: Vector3, lean: float, via: Array[Vector3], to: Vector3, colour: Color) -> void:
	var adapter: Node3D = _place(parent, "power_adapter_" + variant, lead_name + "Adapter", socket, -90.0, Vector3(0, 0, lean))
	var out: Vector3 = _marker(adapter, "Cable_Out").origin
	var points: Array[Vector3] = [out, out + Vector3(0, -0.02, 0)]
	points.append_array(via)
	points.append(to)
	_cable(parent, lead_name, points, 0.0019, colour)


# ---------------------------------------------------------------------------
# The firm

func _desk() -> void:
	var desk: Node3D = _in("Desk")
	desk.transform = (_in("Places").get_node("DeskMirrors") as Node3D).transform
	var t: float = DESK_TOP
	var door: Node3D = _place(desk, "door_desk", "Top", Vector3.ZERO)
	var hole: Vector3 = _marker(door, "Hole", desk).origin
	var tower: Node3D = _device(desk, "pc_patched", "Pc", "o_pc", PackedStringArray(["eth0"]), Vector3(0.80, t, -0.115), -14.0, Vector3(0, 0.45, 0))
	_hand(tower, "TapeText", "fyra i en. rör inte sidan", _marker(tower, "Label_Tape", tower), 0.0088, PEN_BLUE, 0.8)
	var monitor: Node3D = _monitor(desk, "monitor", "Monitor", "o_pc", Vector2i(1280, 1024), Vector3(0.06, t, -0.13), -3.0)
	var keyboard: Node3D = _place(desk, "keyboard", "Keyboard", Vector3(0.03, t, 0.195), 2.0)
	var mouse: Node3D = _place(desk, "mouse", "Mouse", Vector3(0.36, t, 0.185), -11.0)
	# The arm lamp is Jocke's old one, screwed to the edge at the back.
	var lamp: Node3D = _place(desk, "arm_lamp", "Lamp", Vector3(-0.62, t, -0.352), 24.0)
	_spot(lamp, "UseLamp", "light", "desk_lamp", Vector3(0, 0.30, 0), 0.14, 1.9)
	var strip: Node3D = _place(desk, "power_strip", "Strip", Vector3(0.21, 0.001, -0.20), 0.0, Vector3(-90.0, 0, 0))
	strip.rotation_degrees = Vector3(-90.0, 0, 7.0)
	_place(desk, "mug", "Mug", Vector3(-0.33, t, 0.235), 130.0)
	# Turned on its side, because the room was drawn that way. What is on it is the player's own drawing.
	var board: Node3D = _place(desk, "clipboard", "Clipboard", Vector3(-0.72, t, 0.13), 97.0)
	var drawing: Node3D = SketchPaperScript.new() as Node3D
	drawing.transform = _marker(board, "Paper_Centre", board) * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0.0, 0.0012, 0.006))
	_add(board, drawing, "Drawing")
	_spot(board, "UseDrawing", "thing", "drawing", Vector3(0, 0.02, 0), 0.15, 1.9)
	_place(desk, "jar_lid_plugs", "Plugs", Vector3(-0.44, t, -0.23), 40.0)

	# Behind everything toward the back edge, side by side, and the power through the hole the handle had.
	var behind: Vector3 = tower.transform.basis * Vector3(0, 0, -1)
	var aside: Vector3 = tower.transform.basis * Vector3(1, 0, 0)      # past the plug of the screen, which sits right under the keyboard's
	var video: Transform3D = _plug_at(desk, monitor, "Cable_Vga", "VgaInScreen")
	var video_in: Transform3D = _plug_at(desk, tower, "Cable_Vga", "VgaInPc")
	_lead(desk, "VgaCable", video, [Vector3(-0.002, t + 0.060, -0.238), Vector3(0.060, t + 0.006, -0.270), Vector3(0.170, t + 0.0038, -0.296), Vector3(0.400, t + 0.0038, -0.338), Vector3(0.600, t + 0.0038, -0.372), Vector3(0.735, t + 0.016, -0.386),
			video_in.origin + behind * 0.022 + Vector3(-0.012, -0.090, 0)], video_in, 0.0035, LEAD_BLACK, t)
	var keys: Transform3D = _backward(_marker(keyboard, "Cable_Out", desk))
	var keys_in: Transform3D = _plug_at(desk, tower, "Cable_Kbd", "KeysInPc")
	_lead(desk, "KeyboardCable", keys, [Vector3(0.120, t + 0.003, 0.060), Vector3(0.260, t + 0.003, 0.000), Vector3(0.430, t + 0.003, -0.090), Vector3(0.545, t + 0.003, -0.250), Vector3(0.625, t + 0.003, -0.352), Vector3(0.760, t + 0.012, -0.377),
			keys_in.origin + behind * 0.014 + aside * 0.027 + Vector3(0, -0.140, 0), keys_in.origin + behind * 0.016 + aside * 0.022 + Vector3(0, -0.030, 0)], keys_in, 0.0022, LEAD_BEIGE, t)
	var tail: Transform3D = _backward(_marker(mouse, "Cable_Out", desk))
	var tail_in: Transform3D = _plug_at(desk, tower, "Cable_Mouse", "MouseInPc")
	_lead(desk, "MouseCable", tail, [Vector3(0.390, t + 0.003, 0.080), Vector3(0.480, t + 0.003, -0.030), Vector3(0.560, t + 0.003, -0.200), Vector3(0.638, t + 0.003, -0.338), Vector3(0.770, t + 0.012, -0.370),
			tail_in.origin + behind * 0.020 + Vector3(-0.006, -0.110, 0)], tail_in, 0.0018, LEAD_BEIGE, t)
	var first: Transform3D = _marker(strip, "Cable_1", desk)
	var second: Transform3D = _downward(_marker(strip, "Cable_2", desk))
	var pc_in: Transform3D = _plug_at(desk, tower, "Cable_Power", "PowerInPc")
	_lead(desk, "PcPower", first, [Vector3(0.062, 0.160, -0.230), Vector3(0.050, 0.420, -0.310), hole + Vector3(-0.0050, -0.080, 0), hole + Vector3(-0.0050, 0.0, 0), hole + Vector3(-0.002, 0.0130, -0.002), hole + Vector3(0.045, 0.0100, -0.010),
			Vector3(0.170, t + 0.0062, -0.361), Vector3(0.300, t + 0.0038, -0.376), Vector3(0.520, t + 0.0038, -0.386), Vector3(0.660, t + 0.060, -0.392), pc_in.origin + behind * 0.028 + Vector3(-0.030, -0.110, 0)], pc_in, 0.0034, LEAD_BLACK, t)
	var mon_in: Transform3D = _plug_at(desk, monitor, "Cable_Power", "PowerInScreen")
	_lead(desk, "MonitorPower", second, [Vector3(0.125, 0.050, -0.090), Vector3(0.095, 0.180, -0.110), Vector3(0.050, 0.450, -0.270), hole + Vector3(0.0045, -0.080, 0), hole + Vector3(0.0045, 0.0, 0), hole + Vector3(0.0065, 0.0160, 0.010),
			hole + Vector3(0.020, 0.0110, 0.040), Vector3(0.090, t + 0.030, -0.265)], mon_in, 0.0032, LEAD_BLACK, t)
	# Over the back edge, down, and along the floor to the same strip.
	var lamp_out: Vector3 = _marker(lamp, "Cable_Out", desk).origin
	var seat: Transform3D = _marker(strip, "Socket_4", desk)
	seat.basis = seat.basis * Basis(Vector3.BACK, PI + 0.06)
	var lamp_in: Transform3D = _downward(_put_plug(desk, "power_plug", "LampPlug", seat))
	_lead(desk, "LampLead", Transform3D(Basis.IDENTITY, lamp_out + Vector3(0, 0.0030, 0)), [lamp_out + Vector3(0.001, 0.0045, -0.008), Vector3(lamp_out.x + 0.003, t + 0.0072, -0.392), Vector3(lamp_out.x + 0.006, t + 0.0072, -0.4050), Vector3(lamp_out.x + 0.007, t + 0.0050, -0.4105), Vector3(lamp_out.x + 0.008, t, -0.4125), Vector3(lamp_out.x + 0.008, t - 0.016, -0.4125), Vector3(-0.600, 0.400, -0.4095), Vector3(-0.530, 0.150, -0.396), Vector3(-0.330, 0.036, -0.374),
			# It lies over the lead that comes from the wall.
			Vector3(-0.149, 0.017, -0.355), Vector3(0.020, 0.006, -0.345), Vector3(0.180, 0.006, -0.335), Vector3(0.262, 0.012, -0.310)], lamp_in, 0.0028, LEAD_BLACK, 0.0, 0.0)
	var bulb := OmniLight3D.new()
	bulb.position = _marker(lamp, "Light", desk).origin
	bulb.light_color = Color("ffd6a0")
	bulb.light_energy = 0.75
	bulb.omni_range = 2.6
	bulb.omni_attenuation = 1.2
	bulb.light_size = 0.0  # with a size its soft shadow is drawn as a grid of dots, and they stood in lines on the wall by the computer
	bulb.light_specular = 0.35
	bulb.shadow_enabled = true
	bulb.shadow_bias = 0.02  # a mug is ten centimetres high, and its shadow begins at its foot
	bulb.shadow_normal_bias = 0.4
	bulb.shadow_blur = 1.4
	_add(desk, bulb, "DeskLight")

	# One lead from the strip to the nearest socket, for each of the three places. Room coordinates.
	var runs: Node3D = _in("Runs")
	var into: Vector3 = _marker(strip, "Cable_In", desk).origin
	# [place, points on the way, the socket, which way is out of the wall]
	var ways: Array[Array] = [
		["Window", [Vector3(-0.660, 0.005, 3.120), Vector3(-0.800, 0.005, 3.200), Vector3(-1.250, 0.005, 3.232), Vector3(-1.600, 0.005, 3.170), Vector3(-1.86, 0.005, 3.04), Vector3(-2.02, 0.06, 2.90)], Vector3(-2.0898, 0.215, 2.86), 90.0],
		["Mirrors", [Vector3(-2.03, 0.005, 0.32), Vector3(-2.066, 0.30, 0.37), Vector3(-2.066, 0.80, 0.375)], Vector3(-2.0898, 0.990, PLACES[1] - 0.41 + 0.037), 90.0],
		["Sink", [Vector3(0.52, 0.005, -3.335), Vector3(0.28, 0.02, -3.355), Vector3(0.17, 0.50, -3.381), Vector3(0.155, 0.83, -3.381)], Vector3(0.157, 0.975, -3.3898), 0.0],
	]
	for way: Array in ways:
		var at: Transform3D = (_in("Places").get_node("Desk" + (way[0] as String)) as Node3D).transform
		var plug: Node3D = _place(runs, "power_plug", "Plug" + (way[0] as String), way[2] as Vector3, float(way[3]))
		var end: Vector3 = _marker(plug, "Cable_Out").origin if _has(plug, "Cable_Out") else (way[2] as Vector3)
		var points: Array[Vector3] = [at * into, at * (into + Vector3(-0.08, -0.008, -0.01))]
		for via: Vector3 in way[1] as Array:
			points.append(via)
		points.append_array([end + Vector3(0, -0.05, 0) + Basis(Vector3.UP, deg_to_rad(float(way[3]))) * Vector3(0, 0, 0.012), end])
		_cable(runs, "Run" + (way[0] as String), points, 0.0036, LEAD_WHITE if way[0] != "Sink" else LEAD_BLACK)


## The hood's lead when somebody has plugged it in, its plug at the socket behind it, and the light in it.
func _hood_lead() -> void:
	var here: Node3D = _in("Runs")
	var hood: Node3D = _in("Salon").get_node("DryingHood") as Node3D
	var from: Vector3 = _marker(hood, "Lead").origin
	var plug: Node3D = _place(here, "power_plug", "HoodPlug", Vector3(2.0898, 0.215, -0.52), -90.0)
	var end: Vector3 = _marker(plug, "Cable_Out").origin if _has(plug, "Cable_Out") else plug.position
	_cable(here, "HoodRun", [from, from + Vector3(0.02, -0.18, 0.02), from + Vector3(0.05, -0.62, 0.01), Vector3(1.98, 0.34, -0.40), Vector3(1.985, 0.11, -0.46), end + Vector3(-0.012, -0.05, 0), end], 0.0038, LEAD_BLACK)
	_spot(here, "PullHood", "hood", "plug", Vector3(1.95, 0.27, -0.45), 0.17, 2.0)
	# The wires are up in the bowl, and what they give comes out where the bowl is open: down. The bowl itself has
	# a light of its own, that nothing else is lit by.
	for part: String in ["HoodTop", "HoodVisor"]:
		var bowl := hood.find_child(part, true, false) as MeshInstance3D
		bowl.layers |= HOOD_LAYER
	scene_root.set_editable_instance(hood, true)
	var up_there: Vector3 = _marker(hood, "Glow").origin
	var glow := SpotLight3D.new()
	glow.light_color = Color("ff9a55")
	glow.light_energy = 0.9
	glow.spot_range = 1.05
	glow.spot_angle = 52.0
	glow.spot_angle_attenuation = 0.8
	glow.light_specular = 0.1
	glow.light_indirect_energy = 0.3
	glow.shadow_enabled = false
	_add(_in("Lights"), glow, "HoodGlow")
	glow.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-90.0)), up_there)
	var bowl_glow: OmniLight3D = _omni("HoodBowlGlow", up_there + Vector3(0, -0.03, 0), Color("ff8a45"), 0.30, 0.30, false)
	bowl_glow.light_cull_mask = HOOD_LAYER
	bowl_glow.light_specular = 0.0
	bowl_glow.light_indirect_energy = 0.0
	for light: Light3D in [glow, bowl_glow] as Array[Light3D]:
		light.visible = false
	for thing: String in ["HoodPlug", "HoodRun"]:
		(here.get_node(thing) as Node3D).visible = false


## What is there to be read or written on. office_play.gd shows each when it has come.
func _papers() -> void:
	var here: Node3D = _in("Papers")
	var words: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/site_mails.json")) as Dictionary)["letters"]
	var flat := Basis(Vector3.RIGHT, deg_to_rad(-90.0))

	# Gittan's terms lie on the counter, turned to whoever comes in from the door.
	var terms: Node3D = _place(here, "paper_sheet_flat", "Terms", Vector3(1.838, 0.9412, 1.02), -76.0)
	_spot(terms, "ReadTerms", "thing", "terms", Vector3(0, 0.02, 0), 0.13, 1.9)
	var lines: Array = words["gittan_terms"]["lines"]
	_label(terms, "Heading", str(words["gittan_terms"]["heading"]), Transform3D(flat, Vector3(0, 0.0030, -0.125)), 0.0076, hand_font, PEN_BLUE, 0.170)
	_label(terms, "Text", "\n".join(PackedStringArray(lines.slice(0, 6))), Transform3D(flat, Vector3(0, 0.0030, -0.098)), 0.0071, hand_font, PEN_BLUE, 0.170)
	_label(terms, "Name", str(lines[6]), Transform3D(flat, Vector3(-0.010, 0.0030, 0.100)), 0.0100, hand_font, PEN_BLUE)

	# What we have reckoned ourselves about it sticks out under the page: office_play.gd writes the figures.
	var slip := Node3D.new()
	slip.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(2.6)), Vector3(0.006, 0, 0.172))
	_add(terms, slip, "Slip")
	_box(slip, "Paper", Vector3(0.196, 0.0006, 0.106), Vector3(0, 0.0006, 0), _plain(PaperLooks.SLIP, 0.9))
	_label(slip, "Rows", "", Transform3D(flat, Vector3(-0.088, 0.0014, -0.024)), 0.0044, _system_font(["Lucida Console", "Consolas"], 400), PRINT_DARK)
	_label(slip, "Sums", "", Transform3D(flat, Vector3(0.088, 0.0014, -0.024)), 0.0044, _system_font(["Lucida Console", "Consolas"], 400), PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
	slip.visible = false

	# The letter comes through the door and lies where it fell, half on the mat. Once it has been read it is taped
	# up by the fibre box, where its numbers are needed.
	var envelope: Node3D = _place(here, "isp_envelope", "IspEnvelope", Vector3(1.330, 0.0135, 2.760), 24.0)
	_spot(envelope, "OpenIsp", "thing", "letter_isp_new", Vector3(0, 0.03, 0), 0.19, 2.6)
	_label(envelope, "Address", str(words["isp_office"]["envelope"]), _marker(envelope, "Text_Address", envelope), 0.0062, print_font, PRINT_DARK)
	envelope.visible = false
	var letter: Node3D = _place(here, "isp_letter", "IspLetter", Vector3(2.0985, 1.45, 1.665), -90.0, Vector3(0, 0, 1.8))
	_spot(letter, "ReadIsp", "thing", "letter_isp", Vector3(0, 0, 0.02), 0.16, 2.0)
	var body: Transform3D = _marker(letter, "Text_Body", letter)
	var side := Transform3D(Basis.IDENTITY, Vector3(-0.086, 0, 0))
	var printed: Dictionary = words["isp_office"]["printed"]
	_label(letter, "Title", str(printed["title"]), body * side, 0.0058, print_bold, PRINT_DARK)
	_label(letter, "Body", str(printed["body"]), body * Transform3D(Basis.IDENTITY, Vector3(0, -0.0085, 0)), 0.0042, print_font, PRINT_DARK, 0.172)
	_label(letter, "Values", "", _marker(letter, "Text_Values", letter) * side, 0.0040, _system_font(["Lucida Console", "Consolas"], 400), PRINT_DARK)
	_label(letter, "Foot", str(printed["foot"]), _marker(letter, "Text_Foot", letter), 0.0042, print_font, PRINT_DARK, 0.172)
	letter.visible = false

	# The drawings of the networks we look after, on the long wall by the desk. What hangs where: data/wall.json.
	var wall: Node3D = PaperWall.new()
	wall.set("which", "office")
	wall.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(-2.0990, 0, 0))
	_add(here, wall, "Wall")

	# The paper for Gittan's daughter, taped to the brown paper, and to the pane when that is down: OfficeRoom moves it. A large sheet, so that it reads from the desk.
	var sign_paper := Node3D.new()
	sign_paper.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)).rotated(Vector3(0, 0, 1), deg_to_rad(2.2)).scaled(Vector3.ONE * 1.6), Vector3(0.30, 1.42, 3.516))
	_add(here, sign_paper, "SignPaper")
	_place(sign_paper, "paper_sheet", "Sheet", Vector3.ZERO)
	_spot(sign_paper, "WriteSign", "thing", "sign", Vector3(0, 0.02, 0), 0.26, 2.4)
	_label(sign_paper, "Firm", "", Transform3D(flat, Vector3(0, 0.0090, -0.120)), 0.036, hand_font, MARKER_BLACK, 0.180, HORIZONTAL_ALIGNMENT_CENTER)
	_label(sign_paper, "Ask", str((JSON.parse_string(FileAccess.get_file_as_string("res://data/place_pages.json")) as Dictionary)["sign"]["ask"]),
			Transform3D(flat, Vector3(0, 0.0045, -0.064)), 0.025, hand_font, PEN_BLUE, 0.185, HORIZONTAL_ALIGNMENT_CENTER)
	_label(sign_paper, "Line", "", Transform3D(flat, Vector3(0, 0.0045, 0.044)), 0.028, hand_font, PEN_RED, 0.185, HORIZONTAL_ALIGNMENT_CENTER)
	for at: float in [-0.085, 0.085]:
		_box(sign_paper, "Tape%d" % (1 if at < 0.0 else 2), Vector3(0.036, 0.0008, 0.018), Vector3(at, 0.0010, -0.146), _plain(Color("cdbb8a"), 0.55))

	# Where the desk can stand, taped on the floor: four corners for each.
	for place: String in ["Window", "Mirrors", "Sink"]:
		var spot := Node3D.new()
		spot.transform = (_in("Places").get_node("Desk" + place) as Node3D).transform
		_add(here, spot, "Tape" + place)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				# The wall is behind it, so the back ones are shorter.
				var long: float = 0.24 if z > 0.0 else 0.15
				var tape: Material = _plain(Color("d9c892"), 0.6)
				_box(spot, "Along%d%d" % [int(x) + 1, int(z) + 1], Vector3(long, 0.0012, 0.026), Vector3(x * (1.02 - long / 2.0), 0.0012, z * 0.387), tape)
				_box(spot, "Across%d%d" % [int(x) + 1, int(z) + 1], Vector3(0.026, 0.0012, long * 0.8), Vector3(x * 1.007, 0.0016, z * (0.40 - long * 0.4)), tape)
		_spot(spot, "PutDesk", "desk", place.to_lower(), Vector3(0, 0.05, 0.10), 0.62, 5.5)


## The router that has come: the attic's R5 as it is, or a box from the shop. It stands by the door until it is
## carried to the counter.
func _carried_in() -> void:
	var here: Node3D = _in("Brought")
	var mark: Transform3D = (_in("Places").get_node("Boxes") as Node3D).transform
	var old: Node3D = _place(here, "router5", "OldRouter", mark.origin, rad_to_deg(mark.basis.get_euler().y))
	_label(old, "ModelLabel", "R5", _marker(old, "Label_Model", old) * Transform3D(Basis.IDENTITY, Vector3(-0.0058, 0.0034, 0)), 0.0058, print_bold, PRINT_DARK)
	_spot(old, "PickUp", "box", "r5_attic", Vector3(0, 0.05, 0), 0.19, 2.6)
	var shop_box: Node3D = _place(here, "shop_box_router", "ShopBox", mark.origin, rad_to_deg(mark.basis.get_euler().y))
	_label(shop_box, "ModelLabel", "R5", _marker(shop_box, "Label_Model", shop_box) * Transform3D(Basis.IDENTITY, Vector3(-0.006, 0.0058, 0)), 0.0098, print_bold, PRINT_DARK)
	_spot(shop_box, "PickUp", "box", "r5", Vector3(0, 0.11, 0), 0.21, 2.6)
	_spot(here, "PutRouter", "put", "o_router", (_in("Places").get_node("RouterSpot") as Node3D).position + Vector3(0, 0.05, 0), 0.20, 1.9)


func _firm() -> void:
	var here: Node3D = _in("Firm")
	var hooks: Node3D = _in("Salon").get_node("Hooks") as Node3D
	var coils: Node3D = _place(here, "firm_coils", "Coils", Vector3.ZERO)
	coils.transform = hooks.transform
	_hand(coils, "KeyText", "enda\nnyckeln", _marker(coils, "Label_Key", coils), 0.0085, PEN_RED, 0.0)
	# What came in the car: one box not unpacked, and one that has been stood on.
	var box: Node3D = _place(here, "moving_box", "Box1", Vector3(-1.78, 0, -2.42), 78.0)
	_hand(box, "BoxText", "KABLAR\nblandat", _marker(box, "Label_Side", box), 0.052, MARKER_BLACK, -2.0)
	_place(here, "cable_box", "Box2", Vector3(-1.76, 0.34, -2.35), 101.0)
	_place(here, "thermos", "Thermos", Vector3(1.99, 0.94, 1.545), 25.0)

	# The router stands on the counter, on the paler square. The attic's R5, or an R8: DeviceView.show_model().
	var router: Node3D = _device(here, "router5", "Router", "o_router", PackedStringArray(ROUTER_PORTS), Vector3(1.895, 0.9410, 0.80), -90.0 - 9.0, Vector3(0, 0.07, 0))
	_place(router, "router_r8", "ModelR8", Vector3.ZERO)
	(router.get_node("ModelR8") as Node3D).visible = false
	_spot(router, "UseRouter", "router5", "o_router", Vector3(0, 0.05, 0), 0.11, 1.8)
	_label(router, "ModelLabel", "R5", _marker(router, "Label_Model", router) * Transform3D(Basis.IDENTITY, Vector3(-0.0058, 0.0034, 0)), 0.0058, print_bold, PRINT_DARK)
	router.get_node("Model").set_meta("cable_case", CASES["router5"])
	router.get_node("ModelR8").set_meta("cable_case", CASES["router_r8"])
	var power: Vector3 = _marker(router, "Cable_Power").origin
	_plugged(here, "RouterPower", "a", Vector3(2.0898, 1.130, 1.052), -3.0,
			[Vector3(2.05, 0.985, 1.06), Vector3(2.03, 0.9485, 1.00), Vector3(1.90, 0.9478, 0.955), Vector3(1.79, 0.9478, 0.90), power + Vector3(-0.045, -0.006, 0.012)], power, LEAD_BLACK)

	# Barbro's computer. It stands here only while she waits for it, so the game shows it: see OfficePlay._show_room().
	var hers: Vector3 = Vector3(1.815, 0.9410, 1.275)
	var visitor: Node3D = _device(here, "barbro_laptop", "BarbroPc", "b_pc", PackedStringArray(["eth0"]), hers, -90.0 + 7.0, Vector3(0, 0.30, 0))
	var lid: Node3D = _monitor(here, "barbro_laptop_lid", "BarbroLid", "b_pc", Vector2i(1280, 960), hers, -90.0 + 7.0)
	visitor.visible = false
	lid.visible = false

	# The chair that was left. It is the desk's now, or stands where it stood.
	_place(here, "salon_chair", "Chair", Vector3(-1.34, 0, PLACES[3]), 74.0)


## The start lamp that Micke comes with. On the counter it lies on its back with its lead coiled beside it. In the window it
## hangs over the sign, to the left as seen from in here, and in front of the brown paper where that is still up.
## office_room.gd puts it in the one place or the other: set_start_lamp().
func _start_lamp() -> void:
	var here: Node3D = _in("Firm")
	var places: Node3D = _in("LampPlaces")
	var lamp := Node3D.new()
	lamp.set_script(StartLampScript)
	lamp.transform = (places.get_node("LampWindow") as Node3D).transform
	_add(here, lamp, "StartLamp")
	_place(lamp, "start_lamp", "Model", Vector3.ZERO)
	var pick: Node3D = _spot(lamp, "LampPickUp", "lamp", "start_lamp", Vector3(0, 0.12, 0.02), 0.17, 1.9)
	pick.set("enabled", false)
	lamp.visible = false

	# A hook for a curtain at each end was there already: she had a lace one over the glass. They are bent by hand, one
	# along the wall and one out from it.
	var brass: Material = _material("HookBrass", Color("8d7440"))
	for side: String in ["L", "R"]:
		var at: Vector3 = lamp.transform * _marker(lamp, "Hook_" + side, lamp).origin
		var eye := Node3D.new()
		eye.position = at
		_add(_in("Room"), eye, "LampHook" + side)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.0052
		ring.outer_radius = 0.0084
		ring.rings = 20
		ring.ring_segments = 8
		var bent := MeshInstance3D.new()
		bent.mesh = ring
		bent.material_override = brass
		# The chain hangs in the lowest part of the ring.
		bent.position = Vector3(0, 0.0068, 0)
		bent.rotation_degrees = Vector3(90.0, 0, 0) if side == "L" else Vector3(0, 0, 90.0)
		_add(eye, bent, "Ring")
		var from_wall: float = 3.3870 - at.z
		var long: float = from_wall if side == "L" else from_wall - 0.0068
		var shank := CylinderMesh.new()
		shank.top_radius = 0.0016
		shank.bottom_radius = 0.0016
		shank.height = long
		shank.radial_segments = 8
		shank.rings = 1
		var screw := MeshInstance3D.new()
		screw.mesh = shank
		screw.material_override = brass
		screw.position = Vector3(0, 0.0136 if side == "L" else 0.0068, from_wall - long / 2.0)
		screw.rotation_degrees = Vector3(90.0, 0, 0)
		_add(eye, screw, "Screw")
	var hooks: Node3D = _spot(here, "LampHooks", "put", "start_lamp", lamp.transform * Vector3(0, 0.20, 0.02), 0.30, 2.2)
	hooks.set("enabled", false)

	# In the window: a bow under the plate, up beside it, along the top of the frame with staples, down the corner and
	# along the wall to the first place's socket.
	var lead := Node3D.new()
	_add(here, lead, "StartLampLead")
	var out: Vector3 = lamp.transform * _marker(lamp, "Cable_Out", lamp).origin
	var adapter: Node3D = _place(lead, "power_adapter_b", "Adapter", Vector3(-2.0898, 0.985, 1.587), 90.0, Vector3(0, 0, -3.0))
	var into: Vector3 = _marker(adapter, "Cable_Out").origin
	_add_run(lead, "Cable", _bent([out, out + Vector3(-0.001, -0.024, 0.001), Vector3(0.050, 2.047, 3.372), Vector3(-0.060, 2.034, 3.374), Vector3(-0.170, 2.046, 3.375), Vector3(-0.246, 2.130, 3.378), Vector3(-0.268, 2.300, 3.3815),
			Vector3(-0.290, 2.440, 3.3828), Vector3(-0.350, 2.464, 3.3828), Vector3(-0.750, 2.466, 3.3828), Vector3(-1.250, 2.461, 3.3828), Vector3(-1.700, 2.465, 3.3828), Vector3(-1.900, 2.462, 3.3828), Vector3(-1.938, 2.453, 3.3825), Vector3(-1.962, 2.405, 3.3900), Vector3(-1.968, 2.330, 3.3945),
			Vector3(-1.968, 2.000, 3.3950), Vector3(-1.972, 1.500, 3.3950), Vector3(-1.976, 1.130, 3.3950), Vector3(-1.998, 1.076, 3.3950), Vector3(-2.060, 1.066, 3.3930), Vector3(-2.0920, 1.064, 3.3600), Vector3(-2.0965, 1.062, 3.300),
			Vector3(-2.0965, 1.066, 2.800), Vector3(-2.0965, 1.060, 2.200), Vector3(-2.0965, 1.058, 1.760), Vector3(-2.0955, 1.030, 1.680), Vector3(-2.090, 0.930, 1.650), into + Vector3(0.004, -0.050, 0.014), into + Vector3(0, -0.014, 0), into], 0.0022, 0.0), 0.0022, LEAD_BLACK)
	var staple: Material = _plain(Color("8f9290"), 0.45)
	for entry: Array in [["1", Vector3(-0.350, 2.464, 3.3828), 0], ["2", Vector3(-0.830, 2.4655, 3.3828), 0], ["3", Vector3(-1.330, 2.4615, 3.3828), 0], ["4", Vector3(-1.840, 2.4635, 3.3828), 0],
			["5", Vector3(-1.968, 1.960, 3.3950), 1], ["6", Vector3(-1.973, 1.420, 3.3950), 1], ["7", Vector3(-2.0965, 1.0630, 3.140), 2], ["8", Vector3(-2.0965, 1.0625, 2.480), 2], ["9", Vector3(-2.0965, 1.0580, 1.830), 2]]:
		_box(lead, "Staple" + (entry[0] as String), [Vector3(0.0022, 0.0080, 0.0056), Vector3(0.0080, 0.0022, 0.0056), Vector3(0.0056, 0.0080, 0.0022)][int(entry[2])], entry[1] as Vector3, staple)
	lead.visible = false

	# On the counter: out on its lower side, round behind it, and the rest in a ring round its own plug.
	var coil := Node3D.new()
	_add(here, coil, "StartLampCoil")
	var lying: Transform3D = (places.get_node("LampCounter") as Node3D).transform
	var gland: Vector3 = lying * _marker(lamp, "Cable_Out", lamp).origin
	var ring_at := Vector3(1.950, 0.9410, 1.330)
	var turned := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)).rotated(Vector3.UP, 0.35)
	turned = Basis(turned.x, turned.y * -1.0, turned.z * -1.0)      # on its back, the lead's end toward the ring
	var brick: Node3D = _place(coil, "power_adapter_b", "Adapter", Vector3.ZERO)
	brick.set_meta("hangs", true)      # it is in no socket
	brick.transform = Transform3D(turned, ring_at + Vector3(0.004, 0.0004, 0.004))
	var end: Vector3 = _marker(brick, "Cable_Out").origin
	var way: Array[Vector3] = [gland, gland + Vector3(-0.022, -0.006, 0.004), Vector3(1.634, 0.9590, 1.386), Vector3(1.660, 0.9565, 1.412), Vector3(1.735, 0.9565, 1.418), Vector3(1.800, 0.9560, 1.412), Vector3(1.840, 0.9445, 1.408)]
	var turns: float = 3.75
	var steps: int = 60
	for step: int in steps + 1:
		var part: float = float(step) / float(steps)
		var angle: float = deg_to_rad(148.0) - TAU * turns * part
		var wide: float = 0.071 - 0.010 * part + 0.0035 * sin(part * 17.0)
		way.append(ring_at + Vector3(cos(angle) * wide, 0.0028 + 0.0046 * turns * part, sin(angle) * wide * 0.94))
	var inner: Vector3 = way[way.size() - 1]
	way.append(inner.lerp(end, 0.55) + Vector3(0, 0.006, 0))
	way.append(end)
	_add_run(coil, "Cable", _bent(way, 0.0022, 0.9410), 0.0022, LEAD_BLACK)
	coil.visible = false

	# The telephone on the desk, for whoever is to be called from here. The telephone itself is laid there by the game.
	var phone: Node3D = _spot(_in("Desk"), "DeskPhone", "phone", "", Vector3(0.62, DESK_TOP + 0.021, 0.255), 0.17, 2.1)
	phone.set("priority", 0)
	phone.set("enabled", false)


# ---------------------------------------------------------------------------
# Light

func _lights() -> void:
	var lights: Node3D = _in("Lights")
	# Two of four are left. The one by the second place works.
	var lit: Node3D = _place(lights, "globe_lamp", "Globe", Vector3(GLOBE_X, HIGH, PLACES[1]), 20.0)
	_no_shadow(lit, ["Globe", "GlobeLamp"])
	var dead: Node3D = _place(lights, "globe_lamp_dead", "GlobeDead", Vector3(GLOBE_X + 0.03, HIGH, PLACES[3]), 0.0)
	_no_shadow(dead, ["Globe", "GlobeLamp"])
	var bulb: OmniLight3D = _omni("GlobeLight", _marker(lit, "Light").origin, WARM, 1.5, 9.0, true, 0.10)
	bulb.shadow_bias = 0.05
	var second: OmniLight3D = _omni("GlobeDeadLight", _marker(dead, "Light").origin, WARM, 1.35, 8.5, true, 0.10)
	second.visible = false

	# What the walls send to the far end, where the dead one should have been.
	var fill: OmniLight3D = _omni("BackFill", Vector3(0.1, 1.75, -2.0), Color("ead9bd"), 0.36, 3.6, false)
	fill.light_specular = 0.0
	fill.light_indirect_energy = 0.0
	# What the sky sends in. Through the window it is wide and soft, through the door it is a strip.
	# Not much wider than this: at 86 degrees the desk drew its shadow on the wall with teeth.
	for entry: Array in [["WindowLight", Vector3(-0.65, 1.62, 3.50), Vector3(-0.35, 0.65, -1.2), 74.0, 7.5], ["DoorLight", Vector3(1.40, 1.45, 3.50), Vector3(1.05, 0.1, 0.6), 50.0, 5.0]]:
		var spot := SpotLight3D.new()
		spot.spot_angle = float(entry[3])
		spot.spot_range = float(entry[4])
		spot.spot_angle_attenuation = 0.5 if entry[0] == "WindowLight" else 0.7
		spot.spot_attenuation = 0.9
		spot.light_specular = 0.0
		spot.shadow_enabled = entry[0] == "WindowLight"
		spot.shadow_blur = 3.0
		spot.shadow_bias = 0.08
		spot.shadow_normal_bias = 2.0
		_add(lights, spot, entry[0] as String)
		spot.look_at_from_position(entry[1] as Vector3, entry[2] as Vector3, Vector3.UP)

	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, 1.45, 0)
	probe.size = Vector3(4.46, 3.16, 7.06)
	probe.origin_offset = Vector3(0.15, 0.15, 0.4)
	probe.box_projection = true
	probe.blend_distance = 0.06
	probe.interior = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_add(lights, probe, "RoomReflections")


func _environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_curve = 0.12
	sky_material.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.2
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 0.5
	env.ssao_intensity = 2.0
	env.ssil_enabled = true
	env.sdfgi_enabled = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.08
	env.sdfgi_use_occlusion = false
	env.sdfgi_read_sky_light = false
	env.sdfgi_energy = 1.6
	env.sdfgi_bounce_feedback = 0.5
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_albedo = Color("d9d0c0")
	env.volumetric_fog_length = 16.0
	env.volumetric_fog_ambient_inject = 0.0
	ResourceSaver.save(env, ENVIRONMENT)
	scene_root.set("environment", load(ENVIRONMENT))


# ---------------------------------------------------------------------------
# Where people are, where things go, and what stops the player

## People and the player. A marker's +Z is the way the person faces, as with models. For the
## player's own places it is -Z, as with cameras. Desk*, Seat* and Camera* come in threes, one for each
## place of the desk. Socket* and Cable* are on the wall or the floor: +Z is out from it.
func _places() -> void:
	var places: Node3D = _in("Places")
	var marks: Dictionary[String, Transform3D] = {
		"PlayerStart": _at(1.36, 0, 2.62, 12.0),
		"StandGittan": _at(0.72, 0, 0.62, 28.0),
		"StandGittanHooks": _at(1.42, 0, 2.10, 60.0),
		"StandJocke": _at(0.42, 0, 1.36, 38.0),
		"StandJockeDesk": _at(-1.45, 0, 0.22, 22.0),
		"StandJockeMirrors": _at(-1.35, 0, 2.25, 172.0),
		"StandJockeSink": _at(-1.45, 0, -1.55, 110.0),
		"StandMicke": _at(0.62, 0, 1.42, 32.0),
		"SeatMicke": _at(1.66, 0.44, -0.74, -82.0),
		"DeskWindow": _at(-0.72, 0, 2.84, 180.0 + 1.0),
		"DeskMirrors": _at(-1.655, 0, 0.16, 90.0 - 1.0),
		"DeskSink": _at(0.93, 0, -2.955, -0.8),
		"SeatWindow": _at(-0.70, 0.47, 2.16, 8.0),
		"SeatMirrors": _at(-0.98, 0.47, 0.12, -84.0),
		"SeatSink": _at(0.90, 0.47, -2.26, 172.0),
		"CameraWindow": _at(-0.76, 1.42, 2.02, 180.0),
		"CameraMirrors": _at(-0.82, 1.42, 0.10, 90.0),
		"CameraSink": _at(0.96, 1.42, -2.12, 0.0),
		"CameraRoom": _at(1.36, 1.62, 2.62, 12.0),
		"CameraSign": _at(-0.55, 1.62, 0.90, 180.0),
		"CameraHood": _at(0.05, 1.55, -0.55, -86.0),
		"CameraGittanWindow": _at(1.02, 1.62, 2.75, 201.0),
		"FibreSpot": _at(2.1, 1.34, 0.66, -90.0),
		"RouterSpot": _at(1.895, 0.941, 0.80, -99.0),
		"SocketWindow": _at(-2.1, 0.215, 2.86, 90.0),
		"SocketMirrors": _at(-2.1, 0.990, PLACES[1] - 0.41, 90.0),
		"SocketSink": _at(0.12, 0.975, -3.4, 0.0),
		"SocketCounter": _at(2.1, 1.130, 1.015, -90.0),
		"SocketHood": _at(2.1, 0.215, -0.52, -90.0),
		"CableCounter": _at(1.60, 0.955, 0.60, -90.0),   # where a cable leaves the counter
		"CableWindow": _at(0.45, 0.004, 3.20, 180.0),    # and where it comes up to the desk
		"CableMirrors": _at(-1.98, 0.004, 1.24, 90.0),
		"CableSink": _at(1.98, 0.004, -2.62, -90.0),
		"Boxes": _at(1.02, 0, 1.62, -30.0),
	}
	for mark: String in marks:
		var node := Marker3D.new()
		node.transform = marks[mark]
		_add(places, node, mark)
	# The start lamp's two places. They are not among the others, where everything stands upright.
	var hangs: Dictionary[String, Transform3D] = {
		# On its back, the lower edge toward whoever stands before the counter. The relay box is on the ribbed mat, so one
		# end is lower. In the window one hook is a little higher than the other.
		"LampCounter": Transform3D(Basis(Vector3.UP, deg_to_rad(3.0)) * Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)) * Basis(Vector3.UP, deg_to_rad(-6.2)), Vector3(1.622, 1.0072, 1.335)),
		"LampWindow": Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, deg_to_rad(0.7)), Vector3(0.100, 2.066, 3.350)),
	}
	for mark: String in hangs:
		var node := Marker3D.new()
		node.transform = hangs[mark]
		_add(_in("LampPlaces"), node, mark)
	# Where the game puts the player down.
	var start := Marker3D.new()
	start.transform = marks["PlayerStart"]
	_add(scene_root, start, "Start")


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	var boxes: Array[Array] = [
		["Floor", Vector3(-2.3, -0.2, -3.6), Vector3(2.3, 0, 3.7)],
		["Left", Vector3(-2.3, 0, -3.6), Vector3(-2.1, 2.9, 3.7)],
		["Right", Vector3(2.1, 0, -3.6), Vector3(2.3, 2.9, 3.7)],
		["Back", Vector3(-2.3, 0, -3.6), Vector3(2.3, 2.9, -3.4)],
		["Street", Vector3(-2.3, 0, 3.4), Vector3(2.3, 2.9, 3.7)],
		["Radiator", Vector3(-1.40, 0, 3.27), Vector3(0.0, 0.8, 3.4)],
		["Counter", Vector3(1.60, 0, 0.52), Vector3(2.1, 1.0, 1.68)],
		["Hood", Vector3(1.33, 0, -1.10), Vector3(2.1, 1.7, -0.20)],
		["Basin", Vector3(-1.47, 0, -3.4), Vector3(-0.93, 1.0, -2.76)],
		["Broom", Vector3(-2.1, 0, -3.4), Vector3(-1.56, 1.2, -3.0)],
		["Mirrors", Vector3(1.78, 0, -2.72), Vector3(2.1, 0.95, -1.27)],
		["Boxes", Vector3(-2.1, 0, -2.72), Vector3(-1.58, 0.7, -2.08)],
		["Chair", Vector3(-0.24, 0, -0.24), Vector3(0.24, 0.9, 0.24)],
		["Desk", Vector3(-1.02, 0, -0.40), Vector3(1.02, 0.75, 0.40)],
	]
	for entry: Array in boxes:
		var low: Vector3 = entry[1] as Vector3
		var high: Vector3 = entry[2] as Vector3
		_solid(solid, entry[0] as String, high - low, (low + high) * 0.5, 0.0)


## Flat places a hanging cable can come to rest on: [area in x and z, height]. The desk is added by the room.
func _surfaces() -> Array:
	return [
		# Past the edge of the counter, so that a cable goes over it and not through it.
		[Rect2(1.555, 0.475, 0.54, 1.25), 0.94],
		[Rect2(1.555, 0.475, 0.09, 1.25), 0.9430],     # the metal edge stands up a little
		[Rect2(1.635, 1.220, 0.17, 0.20), 0.953],  # the ribbed mat for the coins
		[Rect2(-1.85, 3.36, 2.40, 0.22), 0.745],
	]
