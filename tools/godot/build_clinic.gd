extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/clinic.tscn: Kvarnbackens Tandvård, spring 2008.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_clinic.gd
##
## This script is the source of the scene. Change a position here and run it again.
##
## A white room with one dark cupboard: what the patients see is wiped, straight and labelled.
## What the cables see is not. Ground floor of a block of flats from 1964, 2.50 m to the ceiling.
##
## In metres, floor at y = 0. North is -z, and the evening sun comes from the west, -x.
##   Waiting room and reception   x -2.30 .. 2.30   z  0.00 .. 3.80   (entrance in the south wall)
##   Passage                      x  0.80 .. 2.00   z -2.40 .. 0.00
##   Cupboard                     x  0.85 .. 1.95   z -3.40 .. -2.50  (straight ahead from the entrance)
##   Treatment room               x -2.30 .. 0.70   z -3.70 .. -0.10

const SCENE := "res://game/places/clinic.tscn"
const ENVIRONMENT := "res://game/places/clinic_environment.tres"
const RoomScript := preload("res://game/places/clinic_room.gd")
const NightScript := preload("res://game/places/clinic_night.gd")

const HIGH := 2.50
const WARM := Color("fff0de")   ## bulbs in opal glass
const COLD := Color("e6eef4")   ## the fitting that was changed in 2006
const TUBE := Color("e6ebe2")


func _init() -> void:
	_begin("Clinic")
	scene_root.set_script(RoomScript)

	for group: String in ["Room", "Outside", "Reception", "Waiting", "Passage", "Cupboard", "Treatment", "Lights", "Places", "Night"]:
		_group(group)
	_house()
	_outside()
	_reception()
	_waiting()
	_passage()
	_cupboard()
	_brought_along()
	_treatment()
	_sockets()
	_lights()
	_night()
	_environment()
	_places()
	_collision()
	scene_root.set_meta("cable_surfaces", _surfaces())
	# The reception desk: a cable from the counter comes down in front of it, and goes in under it to the hole.
	scene_root.set_meta("cable_holes", [[Rect2(-2.30, 1.13, 1.80, 0.86), Vector3(-1.74, 0.72, 1.715), Vector3(-1.17, 0.727, 1.50)]])
	# The socket behind the tank: straight down in the gap, and out past the end of the cupboard.
	scene_root.set_meta("cable_drops", {"behind the tank": [AABB(Vector3(2.16, 0.20, 1.04), Vector3(0.14, 0.18, 0.10)), Vector3(2.232, 0.20, 1.062), Vector3(2.236, 0.0, 0.965)]})
	_cases()
	scene_root.set_meta("cable_floors", [Rect2(-2.28, 0.02, 4.56, 4.4), Rect2(-2.28, -3.68, 2.98, 3.6), Rect2(0.86, -3.38, 1.4, 3.3)])
	for thing: String in ["Reception/FilingCabinet", "Reception/BirgittaChair", "Reception/RecMonitor", "Reception/RecPc", "Reception/Notebook", "Reception/CardMachine", "Reception/Sideboard",
			"Treatment/TreatMonitor", "Treatment/TreatPc", "Treatment/Trolley", "Treatment/XrayPc", "Treatment/XrayMonitor",
			"Reception/RecKeyboard", "Reception/RecMouse", "Treatment/TreatKeyboard", "Treatment/TreatMouse"]:
		if scene_root.has_node(thing):
			_goes_round(scene_root.get_node(thing) as Node3D)
		else:
			print("BUILD_CLINIC no ", thing)
	# On and under the reception desk: the end of it, the drawers and the front; the telephone, the tray and the mug.
	_goes_round(scene_root.get_node("Reception/Desk") as Node3D, [AABB(Vector3(0.878, 0, -0.41), Vector3(0.024, 1.07, 0.50)), AABB(Vector3(0.44, 0, -0.40), Vector3(0.40, 0.625, 0.52)), AABB(Vector3(-0.89, 0, 0.27), Vector3(1.78, 1.07, 0.09))])
	# The cupboard under the tank. The wall socket is in the gap behind it.
	_goes_round(scene_root.get_node("Waiting/Aquarium") as Node3D, [AABB(Vector3(-0.32, 0, -0.162), Vector3(0.64, 1.08, 0.324))])
	_goes_round(scene_root.get_node("Reception/DeskThings") as Node3D, [AABB(Vector3(0.535, 0.72, -0.145), Vector3(0.337, 0.11, 0.235)), AABB(Vector3(0.338, 0.72, 0.028), Vector3(0.084, 0.17, 0.084)), AABB(Vector3(-0.075, 1.105, 0.110), Vector3(0.375, 0.085, 0.265))])
	_quiet_small_things()

	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, SCENE)
	print("BUILD_CLINIC result=%d nodes=%d grey=%s" % [result, _count(scene_root), ",".join(_missing)])
	scene_root.free()
	quit(0 if result == OK else 1)


## Bounced light is worked out in cells of 8 cm. What is thinner than that only makes it blotchy.
func _quiet_small_things() -> void:
	for file_node: Node in [_in("Reception"), _in("Waiting"), _in("Passage"), _in("Cupboard"), _in("Treatment"), scene_root.get_node("Panel")]:
		for thing: Node in file_node.get_children():
			if ["Desk", "FilingCabinet", "Sideboard", "Worktop", "WallCabinets", "Shelf"].has(str(thing.name)):
				continue
			_quiet(thing)


# ---------------------------------------------------------------------------
# The house

func _house() -> void:
	var room: Node3D = _in("Room")
	var wall: Material = _material("ClinicWall", Color("d9d6cb"))
	var tiled: Material = _material("ClinicWallTreat", Color("d9d8d0"))
	var bare: Material = _material("CupboardWall", Color("a9a493"))
	var ceiling: Material = _material("ClinicCeiling", Color("dad7cd"))

	_span(room, "FloorFront", Vector3(-2.6, -0.2, -0.05), Vector3(2.4, 0, 4.1), _material("ClinicFloor", Color("9a978a")))
	_span(room, "FloorPassage", Vector3(0.75, -0.2, -2.45), Vector3(2.1, 0, -0.05), _material("ClinicFloor", Color("9a978a")))
	_span(room, "FloorTreatment", Vector3(-2.6, -0.2, -4.0), Vector3(0.75, 0, -0.05), _material("ClinicFloorTreat", Color("a9b0ac")))
	_span(room, "FloorCupboard", Vector3(0.75, -0.2, -3.5), Vector3(2.1, 0, -2.45), _material("CupboardFloor", Color("77756d")))
	_span(room, "Ceiling", Vector3(-2.6, HIGH, -4.0), Vector3(2.4, HIGH + 0.2, 4.1), ceiling)

	# West, the outside wall, round the two windows.
	_span(room, "WestWaitLow", Vector3(-2.6, 0, -0.05), Vector3(-2.3, 0.90, 3.8), wall)
	_span(room, "WestWaitHigh", Vector3(-2.6, 2.10, -0.05), Vector3(-2.3, HIGH, 3.8), wall)
	_span(room, "WestWaitA", Vector3(-2.6, 0.90, -0.05), Vector3(-2.3, 2.10, 2.20), wall)
	_span(room, "WestWaitB", Vector3(-2.6, 0.90, 3.60), Vector3(-2.3, 2.10, 3.8), wall)
	_span(room, "WestTreatLow", Vector3(-2.6, 0, -3.7), Vector3(-2.3, 1.00, -0.05), tiled)
	_span(room, "WestTreatHigh", Vector3(-2.6, 2.10, -3.7), Vector3(-2.3, HIGH, -0.05), tiled)
	_span(room, "WestTreatA", Vector3(-2.6, 1.00, -3.7), Vector3(-2.3, 2.10, -2.00), tiled)
	_span(room, "WestTreatB", Vector3(-2.6, 1.00, -0.80), Vector3(-2.3, 2.10, -0.05), tiled)
	# South, round the entrance.
	_span(room, "SouthA", Vector3(-2.6, 0, 3.8), Vector3(1.10, HIGH, 4.1), wall)
	_span(room, "SouthB", Vector3(2.00, 0, 3.8), Vector3(2.4, HIGH, 4.1), wall)
	_span(room, "SouthTop", Vector3(1.10, 2.10, 3.8), Vector3(2.00, HIGH, 4.1), wall)
	_span(room, "East", Vector3(2.3, 0, -0.1), Vector3(2.4, HIGH, 3.8), wall)
	# Between the waiting room and what is behind it.
	_span(room, "MiddleA", Vector3(-2.3, 0, -0.05), Vector3(0.80, HIGH, 0), wall)
	_span(room, "MiddleABack", Vector3(-2.3, 0, -0.1), Vector3(0.70, HIGH, -0.05), tiled)
	_span(room, "MiddleB", Vector3(2.00, 0, -0.1), Vector3(2.3, HIGH, 0), wall)
	_span(room, "MiddleTop", Vector3(0.80, 2.20, -0.1), Vector3(2.00, HIGH, 0), wall)
	# The passage: its left wall has the door to the treatment room, z -1.90 .. -1.00.
	_span(room, "PassageLeftA", Vector3(0.75, 0, -1.00), Vector3(0.80, HIGH, -0.05), wall)
	_span(room, "PassageLeftB", Vector3(0.75, 0, -2.50), Vector3(0.80, HIGH, -1.90), wall)
	_span(room, "PassageLeftTop", Vector3(0.75, 2.10, -1.90), Vector3(0.80, HIGH, -1.00), wall)
	_span(room, "TreatEastA", Vector3(0.70, 0, -1.00), Vector3(0.75, HIGH, -0.1), tiled)
	_span(room, "TreatEastB", Vector3(0.70, 0, -3.7), Vector3(0.75, HIGH, -1.90), tiled)
	_span(room, "TreatEastTop", Vector3(0.70, 2.10, -1.90), Vector3(0.75, HIGH, -1.00), tiled)
	_span(room, "TreatNorth", Vector3(-2.6, 0, -4.0), Vector3(0.85, HIGH, -3.7), tiled)
	_span(room, "PassageRight", Vector3(2.00, 0, -2.50), Vector3(2.1, HIGH, -0.1), wall)
	# The end of it, round the cupboard's door, x 1.05 .. 1.75.
	_span(room, "EndA", Vector3(0.80, 0, -2.45), Vector3(1.05, HIGH, -2.40), wall)
	_span(room, "EndB", Vector3(1.75, 0, -2.45), Vector3(2.00, HIGH, -2.40), wall)
	_span(room, "EndTop", Vector3(1.05, 2.00, -2.45), Vector3(1.75, HIGH, -2.40), wall)
	_span(room, "CupFrontA", Vector3(0.85, 0, -2.50), Vector3(1.05, HIGH, -2.45), bare)
	_span(room, "CupFrontB", Vector3(1.75, 0, -2.50), Vector3(1.95, HIGH, -2.45), bare)
	_span(room, "CupFrontTop", Vector3(1.05, 2.00, -2.50), Vector3(1.75, HIGH, -2.45), bare)
	_span(room, "CupLeft", Vector3(0.75, 0, -3.5), Vector3(0.85, HIGH, -2.45), bare)
	_span(room, "CupRight", Vector3(1.95, 0, -3.5), Vector3(2.1, HIGH, -2.45), bare)
	_span(room, "CupBack", Vector3(0.75, 0, -3.5), Vector3(2.1, HIGH, -3.4), bare)

	if ResourceLoader.exists(MODELS + "clinic_trim.glb"):
		_place(room, "clinic_trim", "Trim", Vector3.ZERO)
	_thing(room, "clinic_window_a", "WindowWaiting", Vector3(-2.3, 0.90, 2.90), 90.0, Vector3(1.4, 1.2, 0.06), Vector3(0, 0.6, -0.2))
	_thing(room, "clinic_window_b", "WindowTreatment", Vector3(-2.3, 1.00, -1.40), 90.0, Vector3(1.2, 1.1, 0.06), Vector3(0, 0.55, -0.2))
	_thing(room, "panel_radiator_a", "RadiatorWaiting", Vector3(-2.3, 0, 2.93), 90.0, Vector3(1.2, 0.5, 0.10), Vector3(0, 0.42, 0.09))
	_thing(room, "panel_radiator_b", "RadiatorTreatment", Vector3(-2.3, 0, -1.36), 90.0, Vector3(1.0, 0.5, 0.10), Vector3(0, 0.42, 0.09))

	# The doors turn round their own origins, which are at the hinges.
	var entrance: Node3D = _thing(room, "clinic_door_entrance", "EntranceDoor", Vector3(1.10, 0, 3.8), 180.0, Vector3(0.9, 2.1, 0.05), Vector3(-0.45, 1.05, -0.03))
	_spot(entrance, "UseEntrance", "leave", "clinic", Vector3(-0.45, 1.05, 0.03), 0.42, 1.9)
	# 0.12 is added all round it: to the edge of the leaf and the frame, and not out on the wall by the chairs.
	_wide_door(entrance.get_node("UseEntrance"), Vector2(0.36, 0.95))
	var treatment: Node3D = _thing(room, "clinic_door_treatment", "TreatmentDoor", Vector3(0.708, 0, -1.03), 0.0, Vector3(0.04, 2.06, 0.84), Vector3(0, 1.03, -0.42))
	_label(treatment, "SignText", "BEHANDLING", _marker(treatment, "Label_Sign", treatment), 0.0215, print_bold, Color("d9d2bf"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_spot(treatment, "UseDoor", "door", "treatment", Vector3(0, 1.10, -0.42), 0.38, 1.8)
	var cupboard: Node3D = _thing(room, "clinic_door_cupboard", "CupboardDoor", Vector3(1.735, 0, -2.405), 0.0, Vector3(0.67, 1.97, 0.03), Vector3(-0.335, 0.985, 0))
	_spot(cupboard, "UseDoor", "door", "cupboard", Vector3(-0.36, 1.10, 0), 0.32, 1.9)
	_wide_door(cupboard.get_node("UseDoor"), Vector2(0.31, 0.87))
	# On the inside of it: which socket is where, as it was in 1998.
	var list: Node3D = _thing(cupboard, "socket_list", "SocketList", Vector3(-0.345, 1.52, -0.0165), 180.0, Vector3(0.21, 0.297, 0.002), Vector3.ZERO, Vector3(0, 0, 1.2))
	_label(list, "ListText", "UTTAG  1998-08-20\n\n1  Behandling, bänken\n2  Behandling, stolen\n3  Kassan\n4  Kassan, bakom\n5  Barnhörnan", _marker(list, "Text_Top", list), 0.0115, mono_font, PRINT_DARK, 0.168)
	_hand(list, "ListNote", "nyckel hos Rolf", _marker(list, "Text_Top", list) * Transform3D(Basis.IDENTITY, Vector3(0.030, -0.205, 0)), 0.0130, PEN_BLUE, 4.0)
	# Read from inside only: the whole of the shut door comes after it, and it is not read through the door.
	(_spot(list, "ReadList", "paper", "socket_list", Vector3(0, 0, 0.01), 0.16, 1.8) as Interactable).faces_out = true


func _outside() -> void:
	var outside: Node3D = _in("Outside")
	if ResourceLoader.exists(MODELS + "clinic_hedge.glb"):
		var hedge: Node3D = _place(outside, "clinic_hedge", "Hedge", Vector3.ZERO)
		scene_root.set_editable_instance(hedge, true)
		for part: Node in hedge.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# What the windows get back from the ground.
	_box(outside, "Lawn", Vector3(12.0, 0.2, 20.0), Vector3(-8.7, -0.75, 0), _plain(Color("6c7358"), 0.9))
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 1.4
	sun.light_angular_distance = 0.9
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.6
	sun.shadow_blur = 0.7
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 12.0
	_add(outside, sun, "EveningSun")
	sun.look_at_from_position(Vector3(-8, 4.6, 4.6), Vector3(-2.3, 1.5, 2.9), Vector3.UP)


# ---------------------------------------------------------------------------
# Reception

func _reception() -> void:
	var here: Node3D = _in("Reception")
	var top: float = 0.72
	_thing(here, "reception_desk", "Desk", Vector3(-1.40, 0, 1.55), 0.0, Vector3(1.8, 1.10, 0.80))
	_thing(here, "clinic_sign", "Sign", Vector3(-0.86, 2.03, 0), 0.0, Vector3(2.3, 0.13, 0.02), Vector3(0, 0, 0.01))
	_thing(here, "filing_cabinet", "FilingCabinet", Vector3(-2.065, 0, 0.345), 1.0, Vector3(0.42, 1.30, 0.62))
	var drawers: Node3D = here.get_node("FilingCabinet") as Node3D
	var letters: Array[String] = ["A - F", "G - L", "M - S", "T - Ö"]
	for i: int in letters.size():
		_hand(drawers, "Card%d" % (i + 1), letters[i], _marker(drawers, "Label_%d" % (i + 1), drawers), 0.0165, PEN_BLUE if i != 2 else MARKER_BLACK, [1.0, -1.6, 0.4, 2.2][i])
	_thing(here, "clinic_plant", "Plant", Vector3(-2.135, 1.30, 0.175), 20.0, Vector3(0.28, 0.42, 0.28))
	_thing(here, "office_chair", "BirgittaChair", Vector3(-1.37, 0, 0.74), 8.0, Vector3(0.55, 0.95, 0.55))
	_thing(here, "sideboard", "Sideboard", Vector3(0.24, 0, 0.215), 0.0, Vector3(0.82, 0.86, 0.40))
	_thing(here, "coffee_maker", "CoffeeMaker", Vector3(0.44, 0.86, 0.20), -9.0, Vector3(0.17, 0.33, 0.24))
	var coffee: Node3D = here.get_node("CoffeeMaker") as Node3D
	var kettle: Transform3D = _downward(_put_plug(here, "power_plug_white", "CoffeePlug", Transform3D(Basis(Vector3.BACK, deg_to_rad(2.0)), Vector3(0.10, 1.02, 0.0100))))
	# Straight out of the back of it before it turns along the wall.
	_lead(here, "CoffeePower", _marker(coffee, "Cable_Out"), [Vector3(0.405, 0.8780, 0.0500), Vector3(0.391, 0.8715, 0.0440), Vector3(0.366, 0.8645, 0.042), Vector3(0.300, 0.8640, 0.034), Vector3(0.190, 0.8660, 0.026), Vector3(0.118, 0.905, 0.024)], kettle, 0.0030, LEAD_WHITE, 0.86, 0.010)
	_thing(here, "clinic_cups", "Cups", Vector3(0.08, 0.86, 0.22), 14.0, Vector3(0.30, 0.10, 0.18))
	_thing(here, "wall_clock", "Clock", Vector3(0.50, 1.985, 0), 0.0, Vector3(0.26, 0.26, 0.04), Vector3(0, 0, 0.02))

	# The reception's PC. It holds the journal and the bookings.
	var monitor: Node3D = _monitor(here, "monitor", "RecMonitor", "k_rec", Vector2i(1280, 1024), Vector3(-1.41, top, 1.60), 180.0 + 7.0)
	var tower: Node3D = _device(here, "pc_tower_b", "RecPc", "k_rec", PackedStringArray(["eth0"]), Vector3(-2.02, top, 1.50), 52.0, Vector3(0, 0.45, 0))
	var keyboard: Node3D = _place(here, "keyboard", "RecKeyboard", Vector3(-1.40, top, 1.335), 180.0 + 4.0)
	var mouse: Node3D = _place(here, "mouse", "RecMouse", Vector3(-1.10, top, 1.33), 180.0 - 9.0)
	var book: Node3D = _thing(here, "birgitta_notebook", "Notebook", Vector3(-0.715, top, 1.292), 180.0 + 9.0, Vector3(0.30, 0.012, 0.21))
	_spot(book, "ReadNotebook", "paper", "notebook", Vector3(0, 0.02, 0), 0.15, 1.8)
	_hand(book, "LeftPage", "tis   Lindkvist 8.15 (rädd!)\n        Åkesson 9.00\n        Hammar x 3\nons  Viktor ringa ang.\n        \"nätet\"", _marker(book, "Text_Left", book) * Transform3D(Basis.IDENTITY, Vector3(-0.004, -0.040, 0)), 0.0088, PEN_BLUE, 1.2)
	_hand(book, "RightPage", "kortmask. igen\n16.20   16.45   17.10\n\nfiskmat!\nkaffefilter", _marker(book, "Text_Right", book) * Transform3D(Basis.IDENTITY, Vector3(-0.010, -0.044, 0)), 0.0092, PEN_BLUE, -1.4)
	var things: Node3D = _thing(here, "desk_things", "DeskThings", Vector3(-1.40, 0, 1.55), 0.0, Vector3(0.1, 0.1, 0.1), Vector3(-0.2, 0.77, 0.14))
	_label(things, "CounterText", "Anmäl Dig här\näven om ingen\nser upp", _marker(things, "Label_Counter", things), 0.0135, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)

	# The card machine stands where its cord lets it, not where the customers stand.
	var card: Node3D = _device(here, "card_machine", "CardMachine", "k_card", PackedStringArray(["eth0"]), Vector3(-0.70, 1.105, 1.83), -9.0, Vector3(0, 0.11, 0))
	_spot(card, "UseCardMachine", "card", "k_card", Vector3(0, 0.05, -0.02), 0.10, 1.7)
	var display: Label3D = _label(card, "DisplayText", "NO CONTACT", _marker(card, "Display", card), 0.0062, mono_font, Color("1f2a1c"),
			0.060, HORIZONTAL_ALIGNMENT_CENTER, false)
	display.shaded = false
	var paper: Node3D = _place(card, "receipt", "Receipt", _marker(card, "Paper", card).origin)
	paper.visible = false

	# Under the desk, where nobody has been with a cloth: the small switch.
	var s8: Node3D = _device(here, "switch8", "DeskSwitch", "k_desk", _numbers(8), Vector3(-1.075, 0, 1.27), 180.0 - 9.0, Vector3(0, 0.05, 0))
	_dust(s8, Vector3(0, 0.0291, 0), Vector2(0.158, 0.097), 0.78, 1.0, 0.0, 3.0)
	# Only from behind the desk: the front of it goes down to the floor.
	_spot(s8, "LookSwitch8", "look", "k_desk", Vector3(0, 0.03, 0), 0.12, 2.1)
	(s8.get_node("LookSwitch8") as Interactable).faces_out = true

	# Viktor's box, on the filing cabinet, under the leaves of the plant.
	var w4: Node3D = _device(here, "router_w4", "Air", "k_air", PackedStringArray(ROUTER_PORTS), Vector3(-1.975, 1.30, 0.475), 31.0, Vector3(0, 0.09, 0))
	_spot(w4, "UseW4", "router5", "k_air", Vector3(0, 0.05, 0.01), 0.12, 1.8)
	_hand(w4, "TapeText", "VIKTORS. RÖR EJ", _marker(w4, "Label_Tape", w4), 0.0165, MARKER_BLACK, 0.8)
	var tape: Label3D = w4.get_node("TapeText") as Label3D
	tape.outline_size = 5   # a felt pen, not a ballpoint
	tape.outline_modulate = MARKER_BLACK

	# Power and the leads of the PC. The strip hangs under the worktop by one screw and a hope.
	var strip: Node3D = _place(here, "power_strip", "DeskStrip", Vector3(-1.98, 0.42, 1.865), 180.0, Vector3(0, 0, 4.0))
	_desk_leads(here, strip, monitor, tower, keyboard, mouse, card, s8, w4)


func _desk_leads(here: Node3D, strip: Node3D, monitor: Node3D, tower: Node3D, keyboard: Node3D, mouse: Node3D,
		card: Node3D, s8: Node3D, w4: Node3D) -> void:
	var top: float = 0.72
	var rear: Vector3 = tower.transform.basis * Vector3(0, 0, -1)
	var aside: Vector3 = tower.transform.basis * Vector3(1, 0, 0)      # past the plug of the screen, which sits right under the keyboard's
	var hole := Vector3(-1.74, top, 1.715)   # the hole in the worktop everything goes down through
	var video: Transform3D = _plug_at(here, monitor, "Cable_Vga", "VgaInScreen")
	var video_in: Transform3D = _plug_at(here, tower, "Cable_Vga", "VgaInPc")
	# Under the board behind the worktop, and out again past the computer.
	_lead(here, "VgaCable", video, [Vector3(-1.350, top + 0.045, 1.664), Vector3(-1.348, top + 0.014, 1.690), Vector3(-1.368, top + 0.0042, 1.722), Vector3(-1.480, top + 0.0042, 1.738), Vector3(-1.600, top + 0.0042, 1.752), Vector3(-1.720, top + 0.0042, 1.765), Vector3(-2.060, top + 0.0042, 1.740), Vector3(-2.200, top + 0.0042, 1.640),
			Vector3(-2.266, top + 0.006, 1.500), Vector3(-2.270, top + 0.030, 1.390), video_in.origin + rear * 0.030 + Vector3(0, -0.090, 0)], video_in, 0.0035, LEAD_BLACK, top)
	var keys: Transform3D = _backward(_marker(keyboard, "Cable_Out"))
	var keys_in: Transform3D = _plug_at(here, tower, "Cable_Kbd", "KeysInPc")
	_lead(here, "KeyboardCable", keys, [Vector3(-1.450, top + 0.003, 1.455), Vector3(-1.560, top + 0.003, 1.464), Vector3(-1.650, top + 0.003, 1.440), Vector3(-1.740, top + 0.003, 1.330), Vector3(-1.850, top + 0.003, 1.262), Vector3(-2.000, top + 0.003, 1.225), Vector3(-2.150, top + 0.005, 1.245),
			keys_in.origin + rear * 0.014 + aside * 0.027 + Vector3(0, -0.140, 0), keys_in.origin + rear * 0.016 + aside * 0.022 + Vector3(0, -0.030, 0)], keys_in, 0.0022, LEAD_BEIGE, top)
	var tail: Transform3D = _backward(_marker(mouse, "Cable_Out"))
	var tail_in: Transform3D = _plug_at(here, tower, "Cable_Mouse", "MouseInPc")
	_lead(here, "MouseCable", tail, [Vector3(-1.110, top + 0.003, 1.445), Vector3(-1.250, top + 0.003, 1.490), Vector3(-1.560, top + 0.003, 1.484), Vector3(-1.662, top + 0.003, 1.458), Vector3(-1.758, top + 0.003, 1.350), Vector3(-1.860, top + 0.003, 1.283), Vector3(-1.980, top + 0.003, 1.245), Vector3(-2.130, top + 0.005, 1.262),
			tail_in.origin + rear * 0.026 + Vector3(0, -0.140, 0)], tail_in, 0.0018, LEAD_BEIGE, top)
	var from: Array[Transform3D] = [_marker(strip, "Cable_1"), _downward(_marker(strip, "Cable_2"))]
	var pc_in: Transform3D = _plug_at(here, tower, "Cable_Power", "PowerInPc")
	_lead(here, "PcPowerCable", from[0], [Vector3(-1.862, 0.430, 1.752), hole + Vector3(-0.040, -0.090, 0), hole + Vector3(-0.030, -0.010, 0.004), hole + Vector3(-0.050, 0.0040, 0.030), Vector3(-1.880, top + 0.0040, 1.785), Vector3(-2.120, top + 0.0040, 1.752), Vector3(-2.240, top + 0.0040, 1.650),
			Vector3(-2.282, top + 0.006, 1.500), Vector3(-2.284, top + 0.080, 1.400), pc_in.origin + rear * 0.030 + Vector3(-0.004, -0.120, 0.004)], pc_in, 0.0034, LEAD_BLACK, top)
	var mon_in: Transform3D = _plug_at(here, monitor, "Cable_Power", "PowerInScreen")
	_lead(here, "MonitorPowerCable", from[1], [Vector3(-1.900, 0.300, 1.800), Vector3(-1.800, 0.420, 1.760), hole + Vector3(0.016, -0.070, 0.005), hole + Vector3(0.018, -0.004, 0.006), hole + Vector3(0.050, 0.0042, 0.008),
			Vector3(-1.540, top + 0.0040, 1.718), Vector3(-1.500, top + 0.0045, 1.716), Vector3(-1.478, top + 0.012, 1.690), Vector3(-1.468, top + 0.045, 1.662)], mon_in, 0.0032, LEAD_BLACK, top)
	_powered(here, strip, 5, "b", 3.0, [Vector3(-1.80, 0.20, 1.79), Vector3(-1.77, 0.012, 1.745), Vector3(-1.64, 0.004, 1.755)], _marker(s8, "Cable_Power").origin, LEAD_GREY, "SwitchPower")
	_powered(here, strip, 3, "a", -2.0, [Vector3(-2.0190, 0.318, 1.7985), Vector3(-2.0205, 0.250, 1.790), Vector3(-2.02, 0.12, 1.74), Vector3(-2.14, 0.006, 1.60), Vector3(-2.235, 0.004, 1.20), Vector3(-2.262, 0.005, 0.86),
			Vector3(-2.274, 0.04, 0.720), Vector3(-2.274, 0.13, 0.700), Vector3(-2.286, 0.24, 0.695), Vector3(-2.286, 0.80, 0.690), Vector3(-2.280, 1.27, 0.672), Vector3(-2.20, 1.306, 0.62), Vector3(-2.08, 1.304, 0.615)], _marker(w4, "Cable_Power").origin, LEAD_BLACK, "W4Power")
	var card_in: Vector3 = _marker(card, "Cable_Power").origin
	_powered(here, strip, 4, "a", 1.0, [Vector3(-2.0750, 0.326, 1.796), Vector3(-2.0560, 0.309, 1.784), Vector3(-2.0220, 0.306, 1.770), Vector3(-1.9750, 0.326, 1.764), Vector3(-1.8850, 0.395, 1.768),
			Vector3(-1.79, 0.46, 1.77), hole + Vector3(0.004, -0.05, -0.008), hole + Vector3(0.012, 0.014, 0.004), Vector3(-1.62, top + 0.004, 1.732), Vector3(-1.52, top + 0.004, 1.734), Vector3(-1.10, top + 0.004, 1.732), Vector3(-1.00, top + 0.004, 1.722), Vector3(-0.920, top + 0.0045, 1.705),
			Vector3(-0.890, top + 0.0070, 1.676), Vector3(-0.886, top + 0.030, 1.655), Vector3(-0.886, 0.82, 1.648), Vector3(-0.887, 0.92, 1.648), Vector3(-0.890, 1.075, 1.646), Vector3(-0.888, 1.113, 1.654), Vector3(-0.880, 1.1085, 1.690), Vector3(-0.800, 1.1080, 1.702),
			card_in + Vector3(-0.004, -0.004, -0.022)], card_in, LEAD_BLACK, "CardPower")



# ---------------------------------------------------------------------------
# The waiting room

func _waiting() -> void:
	var here: Node3D = _in("Waiting")
	# Two from 1984 and two from when the brown ones began to give.
	_thing(here, "waiting_chair_old", "ChairOld1", Vector3(-1.80, 0, 3.41), 180.0 + 3.0, Vector3(0.56, 0.80, 0.56))
	_thing(here, "waiting_chair_old_b", "ChairOld2", Vector3(-1.17, 0, 3.44), 180.0 - 2.0, Vector3(0.56, 0.80, 0.56))
	_thing(here, "magazine_table", "MagazineTable", Vector3(-0.60, 0, 3.47), 180.0 + 1.0, Vector3(0.46, 0.45, 0.46))
	_thing(here, "magazines", "Magazines", Vector3(-0.60, 0.455, 3.47), 180.0, Vector3(0.34, 0.03, 0.30))
	_thing(here, "waiting_chair_new", "ChairNew1", Vector3(-0.02, 0, 3.42), 180.0 - 4.0, Vector3(0.52, 0.82, 0.54))
	_thing(here, "waiting_chair_new_b", "ChairNew2", Vector3(0.62, 0, 3.45), 180.0 + 2.0, Vector3(0.52, 0.82, 0.54))
	var tank: Node3D = _thing(here, "aquarium", "Aquarium", Vector3(2.012, 0, 1.34), -90.0, Vector3(0.64, 1.14, 0.32))
	_inhabit(tank)
	# The lamp is inside. Its light goes out through the glass, and not through the cabinet.
	for clear: String in ["TankGlass", "Water", "TankLamp"]:
		(tank.find_child(clear, true, false) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_thing(scene_root.get_node("Room"), "clinic_life", "Life", Vector3.ZERO, 0.0, Vector3(0.01, 0.01, 0.01))
	_thing(here, "coat_hooks", "CoatHooks", Vector3(2.30, 1.62, 2.72), -90.0, Vector3(1.00, 0.12, 0.10), Vector3(0, 0, 0.05))
	_thing(here, "door_mat", "DoorMat", Vector3(1.53, 0, 3.36), 178.0, Vector3(0.80, 0.012, 0.60))
	var walls: Node3D = _thing(here, "wall_things", "WallThings", Vector3.ZERO, 0.0, Vector3(0.01, 0.01, 0.01))
	_label(walls, "FeesHead", "ATT VETA OM BETALNING", _marker(walls, "Label_Fees", walls), 0.0098, print_bold, PRINT_DARK, 0.178)
	_label(walls, "FeesText", "Undersökning  640 kr\nAkut besök  790 kr\nRöntgen, per bild  55 kr\n\nUteblivet besök  450 kr\nAvboka senast 24 timmar före, även när Du är förkyld.\n\nVi tar kort.",
			_marker(walls, "Label_Fees", walls) * Transform3D(Basis.IDENTITY, Vector3(0, -0.026, 0)), 0.0082, print_font, PRINT_DARK, 0.178)
	_hand(walls, "FeesNote", "när maskinen är på humör", _marker(walls, "Label_Fees", walls) * Transform3D(Basis.IDENTITY, Vector3(0.018, -0.158, 0.0004)), 0.0098, PEN_BLUE, 2.6)
	_label(walls, "PhoneText", "Stäng av mobiltelefonen.\nVi andra hör också.", _marker(walls, "Label_Cancel", walls), 0.0142, letter_font, PRINT_DARK, 0.180, HORIZONTAL_ALIGNMENT_CENTER)


## Fish and bubbles. clinic_room.gd moves them.
func _inhabit(tank: Node3D) -> void:
	var fish := Node3D.new()
	_add(tank, fish, "Fish")
	var kinds: Array[String] = ["tetra", "tetra", "tetra", "tetra", "tetra", "tetra", "gourami", "gourami", "catfish"]
	var sizes: Array[float] = [1.0, 0.88, 1.06, 0.94, 0.80, 1.02, 1.0, 0.82, 1.0]
	for i: int in kinds.size():
		var one: Node3D = _place(fish, "fish_" + kinds[i], "Fish%d" % (i + 1), Vector3(-0.2 + 0.05 * float(i), 0.92, 0))
		one.scale = Vector3.ONE * sizes[i]
		one.set_meta("kind", kinds[i])
	var air := Node3D.new()
	_add(tank, air, "Bubbles")
	var from: Vector3 = _marker(tank, "Bubbles", tank).origin
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.85, 0.95, 0.95, 0.45)
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.roughness = 0.1
	for i: int in 9:
		var ball := SphereMesh.new()
		ball.radius = [0.0016, 0.0011, 0.0021][i % 3]
		ball.height = ball.radius * 2.0
		ball.radial_segments = 8
		ball.rings = 4
		var bubble := MeshInstance3D.new()
		bubble.mesh = ball
		bubble.material_override = skin
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bubble.position = from
		bubble.set_meta("from", from)
		_add(air, bubble, "Bubble%d" % (i + 1))
	_hand(tank, "FoodText", "MATA EJ!  Birgitta", _marker(tank, "Label_Food", tank), 0.0148, PEN_BLUE, 0.6)


# ---------------------------------------------------------------------------
# The passage and the cupboard

func _passage() -> void:
	_thing(_in("Passage"), "shoe_covers", "ShoeCovers", Vector3(0.93, 0, -0.52), 90.0 - 6.0, Vector3(0.34, 0.42, 0.24))


func _cupboard() -> void:
	var here: Node3D = _in("Cupboard")
	var shelf: float = 1.35
	_thing(here, "cupboard_shelf", "Shelf", Vector3(1.40, shelf, -3.40), 0.0, Vector3(1.10, 0.022, 0.36), Vector3(0, -0.011, 0.18))
	var s24: Node3D = _device(here, "switch", "Switch", "k_switch", _numbers(24), Vector3(1.175, shelf, -3.185), 4.0, Vector3(-0.12, 0.06, 0))
	_dust(s24, Vector3(0, 0.0480, 0), Vector2(0.478, 0.196), 0.72, 0.0, 1.0, 9.0)
	_spot(s24, "LookSwitch", "look", "k_switch", Vector3(0.12, 0.03, 0), 0.10, 1.7)
	var r5: Node3D = _device(here, "router5", "Router", "k_router", PackedStringArray(ROUTER_PORTS), Vector3(1.665, shelf, -3.17), -7.0, Vector3(0, 0.07, 0))
	_dust(r5, Vector3(0, 0.0407, 0), Vector2(0.197, 0.137), 0.55, 0.0, 0.0, 12.0)
	_spot(r5, "UseRouter", "router5", "k_router", Vector3(0, 0.05, 0), 0.11, 1.8)
	_label(r5, "ModelLabel", "R5", _marker(r5, "Label_Model", r5) * Transform3D(Basis.IDENTITY, Vector3(-0.0058, 0.0034, 0)), 0.0058, print_bold, PRINT_DARK)
	var fibre: Node3D = _device(here, "fibre_box", "Fibre", "k_fibre", PackedStringArray(["lan"]), Vector3(1.735, 1.70, -3.40), 0.0, Vector3(-0.09, 0.07, 0.13))
	fibre.rotation_degrees = Vector3(0, 0, 1.1)
	_spot(fibre, "LookFibre", "look", "k_fibre", Vector3(0, 0.03, 0.04), 0.09, 1.8)

	# One screw let go in 2003. It has hung by the other since.
	var strip: Node3D = _place(here, "power_strip", "CupboardStrip", Vector3(1.60, 1.115, -3.40), 0.0, Vector3(0, 0, -5.5))
	var fibre_in: Vector3 = _marker(fibre, "Cable_Power").origin
	_powered(here, strip, 5, "b", 4.0, [Vector3(1.80, 1.02, -3.30), Vector3(1.898, 1.10, -3.30), Vector3(1.909, 1.28, -3.340), Vector3(1.909, 1.375, -3.342), Vector3(1.895, 1.50, -3.372), Vector3(1.72, 1.52, -3.375)], fibre_in, LEAD_GREY, "FibrePower")
	var r5_in: Vector3 = _marker(r5, "Cable_Power").origin
	_powered(here, strip, 1, "a", -3.0, [Vector3(1.49, 0.98, -3.26), Vector3(1.44, 1.06, -3.08), Vector3(1.475, 1.28, -3.005), Vector3(1.545, 1.40, -3.030)], r5_in, LEAD_BLACK, "RouterPower")
	var plug: Vector3 = _marker(strip, "Cable_2").origin
	# Up through the hole at the end of the shelf, and into the back of the switch.
	var inlet := Marker3D.new()
	inlet.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.170, 0.0252, -0.1055))
	_add(s24, inlet, "Cable_PowerIn")
	var s24_in: Transform3D = _put_plug(here, "iec_plug", "SwitchPlug", s24.transform * inlet.transform)
	_lead(here, "SwitchPower", _downward(_marker(strip, "Cable_2")), [plug + Vector3(-0.01, -0.05, 0.04), Vector3(1.52, 0.93, -3.27), Vector3(1.30, 0.90, -3.29), Vector3(1.05, 1.04, -3.31), Vector3(0.900, 1.28, -3.341), Vector3(0.900, 1.355, -3.343), Vector3(0.918, 1.374, -3.352)], s24_in, 0.0034, LEAD_BLACK)

	_thing(here, "mop_bucket", "Mop", Vector3(1.03, 0, -2.99), 25.0, Vector3(0.34, 1.30, 0.34))
	_thing(here, "vacuum_cleaner", "Vacuum", Vector3(1.60, 0, -3.02), -28.0, Vector3(0.38, 0.30, 0.52))
	var junk: Node3D = _thing(here, "cupboard_things", "CupboardThings", Vector3(1.40, 0, -3.40), 0.0, Vector3(0.1, 0.1, 0.1), Vector3(-0.4, 1.8, 0.05))
	_hand(junk, "BoxText", "JULPYNT\n+ gamla nycklar", _marker(junk, "Label_Box", junk), 0.030, MARKER_BLACK, 2.0)


## What the player may bring for the second job: the boxes on the floor inside the cupboard, and where each thing
## stands when it is put next to what is there. clinic_play.gd shows them.
func _brought_along() -> void:
	var here: Node3D = _in("Cupboard")
	var shelf: float = 1.35
	# In the place of the old one: the same ports, in the same places.
	var switch_v: Node3D = _place(here.get_node("Switch"), "switch_v", "ModelV", Vector3.ZERO)
	switch_v.visible = false
	var r8: Node3D = _place(here.get_node("Router"), "router_r8", "ModelR8", Vector3.ZERO)
	r8.visible = false
	# Next to it is on top of it: the shelf is full.
	var second_switch: Node3D = _device(here, "switch_v", "SwitchV", "k_s24v", _numbers(24), Vector3(1.160, shelf + 0.049, -3.180), 2.0, Vector3(-0.12, 0.06, 0))
	_spot(second_switch, "UseSwitchV", "switch", "k_s24v", Vector3(0.0, 0.03, 0), 0.10, 1.7)
	var second_router: Node3D = _device(here, "router_r8", "RouterR8", "k_r8", PackedStringArray(ROUTER_PORTS), Vector3(1.690, shelf + 0.041, -3.175), -3.0, Vector3(0, 0.07, 0))
	_spot(second_router, "UseRouterR8", "router5", "k_r8", Vector3(0, 0.05, 0), 0.10, 1.8)
	var attic: Node3D = _device(here, "router5", "RouterAttic", "k_r5", PackedStringArray(ROUTER_PORTS), Vector3(1.655, shelf + 0.041, -3.165), 5.0, Vector3(0, 0.07, 0))
	_spot(attic, "UseRouterAttic", "router5", "k_r5", Vector3(0, 0.05, 0), 0.10, 1.8)
	_label(attic, "ModelLabel", "R5", _marker(attic, "Label_Model", attic) * Transform3D(Basis.IDENTITY, Vector3(-0.0058, 0.0034, 0)), 0.0058, print_bold, PRINT_DARK)
	for thing: Node3D in [second_switch, second_router, attic]:
		thing.visible = false
	# [name, file, item, where, yaw, height of the box, what is written on it]
	var boxes: Array[Array] = [
		["BoxSwitch", "net_box_switch", "s24v", Vector3(1.40, 0, -2.66), 3.0, 0.106, "2231"],
		["BoxRouter", "net_box_router", "r8", Vector3(1.33, 0.106, -2.67), -11.0, 0.136, "2231"],
		["OldRouter", "router5", "r5_attic", Vector3(1.38, 0, -2.66), 24.0, 0.05, ""],
	]
	for entry: Array in boxes:
		var box: Node3D = _place(here, entry[1] as String, entry[0] as String, entry[3] as Vector3, entry[4] as float)
		_spot(box, "OpenBox", "box", entry[2] as String, Vector3(0, entry[5] as float, 0), 0.20, 2.2)
		if entry[6] != "":
			_hand(box, "OrderText", entry[6] as String, _marker(box, "Label_Order", box), 0.0110, MARKER_BLACK, 4.0)
		box.visible = false


# ---------------------------------------------------------------------------
# The treatment room

func _treatment() -> void:
	var here: Node3D = _in("Treatment")
	var top: float = 0.90
	_thing(here, "treatment_worktop", "Worktop", Vector3(-0.80, 0, -3.70), 0.0, Vector3(3.0, 0.90, 0.60), Vector3(0, 0.45, 0.30))
	var cabinets: Node3D = _thing(here, "wall_cabinets", "WallCabinets", Vector3(-1.38, 1.42, -3.70), 0.0, Vector3(1.80, 0.64, 0.32), Vector3(0, 0.32, 0.16))
	var kept: Array[String] = ["avtryck", "muggar", "bedövning", "övrigt"]
	for i: int in kept.size():
		_hand(cabinets, "Tape%d" % (i + 1), kept[i], _marker(cabinets, "Label_%d" % (i + 1), cabinets), 0.0135, PEN_BLUE if i < 3 else MARKER_BLACK, [0.5, 1.0, -0.8, 1.4][i])
	_thing(here, "worktop_things", "WorktopThings", Vector3(-0.80, top, -3.70), 0.0, Vector3(0.6, 0.2, 0.2), Vector3(-0.2, 0.1, 0.25))
	_thing(here, "dental_chair", "Chair", Vector3(-0.95, 0, -1.46), 7.0, Vector3(0.62, 1.0, 1.85))
	_thing(here, "dental_unit", "Unit", Vector3(-0.95, 0, -1.46), 7.0, Vector3(0.4, 1.0, 0.5), Vector3(-0.62, 0.5, -0.2))
	_thing(here, "doctor_stool", "EvaStool", Vector3(-0.22, 0, -2.03), -72.0, Vector3(0.45, 0.60, 0.45))
	_thing(here, "xray_head", "XrayHead", Vector3(0.70, 1.52, -2.52), -90.0, Vector3(0.57, 0.76, 0.16), Vector3(0.18, 0.10, 0.08))
	var chart: Node3D = _thing(here, "ceiling_chart", "CeilingChart", Vector3(-1.00, HIGH, -2.08), 9.0, Vector3(0.98, 0.004, 0.68), Vector3(0, -0.002, 0))
	_hand(chart, "ChartNote", "hit i juli", _marker(chart, "Label_Ring", chart), 0.026, PEN_BLUE, 5.0)
	_thing(here, "treatment_things", "TreatmentThings", Vector3.ZERO, 0.0, Vector3(0.01, 0.01, 0.01))

	var monitor: Node3D = _monitor(here, "monitor", "TreatMonitor", "k_treat", Vector2i(1280, 1024), Vector3(-0.09, top, -3.47), -8.0)
	var tower: Node3D = _device(here, "pc_tower", "TreatPc", "k_treat", PackedStringArray(["eth0"]), Vector3(0.47, top, -3.42), 205.0, Vector3(0, 0.45, 0))
	var keyboard: Node3D = _place(here, "keyboard", "TreatKeyboard", Vector3(-0.13, top, -3.225), 5.0)
	var mouse: Node3D = _place(here, "mouse", "TreatMouse", Vector3(0.165, top, -3.21), -12.0)
	var strip: Node3D = _place(here, "power_strip", "WorktopStrip", Vector3(-0.16, 1.045, -3.70), 0.0)

	# The X-ray computer, on its trolley, with its tube monitor on top.
	var trolley: Node3D = _thing(here, "steel_trolley", "Trolley", Vector3(-1.93, 0, -2.66), 118.0, Vector3(0.50, 0.86, 0.52))
	var deck: Transform3D = trolley.transform
	var xray: Node3D = _device(here, "xray_pc", "XrayPc", "k_xray", PackedStringArray(["eth0"]), deck * Vector3(-0.09, 0.232, 0.01), 118.0 + 3.0, Vector3(0, 0.45, 0))
	_spot(xray, "ReadAddress", "look", "k_xray", _marker(xray, "Label_Address", xray).origin + Vector3(0.04, -0.03, 0.01), 0.09, 1.7)
	_label(xray, "AddressText", "IP    192.168.1.20\nMASK  255.255.255.0", _marker(xray, "Label_Address", xray), 0.0070, mono_font, PRINT_DARK)
	var xray_screen: Node3D = _monitor(here, "crt_monitor", "XrayMonitor", "k_xray", Vector2i(1280, 960), deck * Vector3(0.0, 0.842, 0.02), 118.0 - 5.0)
	xray_screen.set("border", Vector4(26, 22, 26, 44))
	var xray_keys: Node3D = null
	if _has(trolley, "Keyboard"):
		xray_keys = _place(here, "keyboard", "XrayKeyboard", Vector3.ZERO)
		xray_keys.transform = _marker(trolley, "Keyboard")
	_treatment_leads(here, strip, monitor, tower, keyboard, mouse, trolley, xray, xray_screen, xray_keys)


func _treatment_leads(here: Node3D, strip: Node3D, monitor: Node3D, tower: Node3D, keyboard: Node3D, mouse: Node3D,
		trolley: Node3D, xray: Node3D, xray_screen: Node3D, xray_keys: Node3D) -> void:
	var top: float = 0.90
	var rear: Vector3 = tower.transform.basis * Vector3(0, 0, -1)
	var aside: Vector3 = tower.transform.basis * Vector3(1, 0, 0)
	var video: Transform3D = _plug_at(here, monitor, "Cable_Vga", "VgaInScreen")
	var video_in: Transform3D = _plug_at(here, tower, "Cable_Vga", "VgaInPc")
	_lead(here, "VgaCable", video, [Vector3(-0.140, top + 0.060, -3.550), Vector3(-0.060, top + 0.045, -3.585), Vector3(0.080, top + 0.0040, -3.630), Vector3(0.220, top + 0.0040, -3.600), Vector3(0.310, top + 0.0040, -3.400), Vector3(0.380, top + 0.0040, -3.225), Vector3(0.450, top + 0.007, -3.150), Vector3(0.503, top + 0.020, -3.122),
			video_in.origin + rear * 0.030 + Vector3(-0.006, -0.090, 0)], video_in, 0.0035, LEAD_BLACK, top)
	var keys: Transform3D = _backward(_marker(keyboard, "Cable_Out"))
	var keys_in: Transform3D = _plug_at(here, tower, "Cable_Kbd", "KeysInPc")
	_lead(here, "KeyboardCable", keys, [Vector3(-0.070, top + 0.003, -3.350), Vector3(0.080, top + 0.003, -3.385), Vector3(0.230, top + 0.003, -3.325), Vector3(0.330, top + 0.003, -3.212), Vector3(0.420, top + 0.003, -3.142),
			keys_in.origin + rear * 0.010 + aside * 0.027 + Vector3(0, -0.140, 0), keys_in.origin + rear * 0.016 + aside * 0.022 + Vector3(0, -0.030, 0)], keys_in, 0.0022, LEAD_BEIGE, top)
	var tail: Transform3D = _backward(_marker(mouse, "Cable_Out"))
	var tail_in: Transform3D = _plug_at(here, tower, "Cable_Mouse", "MouseInPc")
	_lead(here, "MouseCable", tail, [Vector3(0.186, top + 0.003, -3.278), Vector3(0.252, top + 0.003, -3.215), Vector3(0.340, top + 0.003, -3.165), Vector3(0.435, top + 0.003, -3.112), Vector3(0.510, top + 0.003, -3.096),
			tail_in.origin + rear * 0.028 + Vector3(0, -0.140, 0)], tail_in, 0.0018, LEAD_BEIGE, top)
	var from: Array[Transform3D] = [_marker(strip, "Cable_1"), _downward(_marker(strip, "Cable_2"))]
	var mon_in: Transform3D = _plug_at(here, monitor, "Cable_Power", "PowerInScreen")
	_lead(here, "MonitorPowerCable", from[0], [Vector3(-0.300, 0.990, -3.600), Vector3(-0.270, top + 0.010, -3.590), Vector3(-0.200, top + 0.0040, -3.575), Vector3(-0.100, top + 0.012, -3.572), Vector3(-0.048, top + 0.034, -3.560)], mon_in, 0.0032, LEAD_BLACK, top)
	var pc_in: Transform3D = _plug_at(here, tower, "Cable_Power", "PowerInPc")
	_lead(here, "PcPowerCable", from[1], [Vector3(-0.246, 0.945, -3.660), Vector3(-0.180, top + 0.0040, -3.660), Vector3(0.060, top + 0.0040, -3.665), Vector3(0.280, top + 0.0040, -3.670), Vector3(0.500, top + 0.0040, -3.674), Vector3(0.620, top + 0.0040, -3.610), Vector3(0.672, top + 0.0040, -3.420), Vector3(0.686, top + 0.0040, -3.260), Vector3(0.676, top + 0.030, -3.165),
			pc_in.origin + rear * 0.028 + Vector3(0.012, -0.110, 0)], pc_in, 0.0034, LEAD_BLACK, top)

	var xray_rear: Vector3 = xray.transform.basis * Vector3(0, 0, -1)
	var side: Vector3 = xray.transform.basis * Vector3(1, 0, 0)
	var scan: Transform3D = _plug_at(here, xray_screen, "Cable_Vga", "VgaInXrayScreen")
	var scan_in: Transform3D = _plug_at(here, xray, "Cable_Vga", "VgaInXray")
	_lead(here, "XrayVga", scan, [scan.origin + xray_rear * 0.030 + Vector3(0, -0.060, 0), scan.origin.lerp(scan_in.origin, 0.5) + xray_rear * 0.035, scan_in.origin + xray_rear * 0.035 + Vector3(0, 0.060, 0)], scan_in, 0.0035, LEAD_BLACK)
	if xray_keys != null:
		var out: Transform3D = _backward(_marker(xray_keys, "Cable_Out"))
		var into: Transform3D = _plug_at(here, xray, "Cable_Kbd", "KeysInXray")
		_lead(here, "XrayKeyboardCable", out, [out.origin + xray_rear * 0.060 + Vector3(0, -0.008, 0), out.origin + xray_rear * 0.096 + side * 0.04 + Vector3(0, -0.120, 0), into.origin + xray_rear * 0.040 + side * 0.012 + Vector3(0, 0.060, 0)], into, 0.0022, LEAD_BEIGE)
	# One lead for the whole trolley, to the socket under the window.
	var power: Transform3D = _plug_at(here, xray, "Cable_Power", "PowerInXray")
	_lead(here, "XrayPower", power, [power.origin + xray_rear * 0.05 + Vector3(0, -0.22, 0), Vector3(-2.02, 0.006, -2.24), Vector3(-2.13, 0.006, -2.14), Vector3(-2.25, 0.080, -2.300)],
			_downward(Transform3D(Basis.IDENTITY, _marker(_in("Room").get_node("Trim") as Node3D, "Lead_Trolley").origin)), 0.0036, LEAD_BLACK)


# ---------------------------------------------------------------------------
# The wall sockets: one device, with an end in the cupboard and an end in each place

func _sockets() -> void:
	var panel := Node3D.new()
	panel.set_script(DeviceViewScript)
	panel.set("device_id", "k_panel")
	panel.set("port_names", PackedStringArray(["c1", "c2", "c3", "c4", "c5", "r1", "r2", "r3", "r4", "r5"]))
	panel.set("flag_offset", Vector3(1.17, 1.70, -3.28))
	_add(scene_root, panel, "Panel")
	panel.add_to_group("device", true)
	var board: Node3D = _place(panel, "wall_panel", "CupboardEnd", Vector3(1.175, 1.60, -3.40), 0.0, Vector3(0, 0, -0.8))
	_hand(board, "StripText", "1     2     3     4     5", _marker(board, "Label_Strip", board), 0.0090, PEN_BLUE, 0.4)
	_place(panel, "wall_socket_1", "Socket1", Vector3(0.235, 1.13, -3.70), 0.0)
	_place(panel, "wall_socket_2", "Socket2", Vector3(-2.30, 0.30, -2.20), 90.0)
	_place(panel, "wall_socket_3", "Socket3", Vector3(-2.30, 0.30, 1.42), 90.0)
	_place(panel, "wall_socket_4", "Socket4", Vector3(-1.63, 0.30, 0), 0.0)
	_place(panel, "wall_socket_5", "Socket5", Vector3(2.30, 0.30, 1.085), -90.0)


# ---------------------------------------------------------------------------
# Light



func _lights() -> void:
	var lights: Node3D = _in("Lights")
	_thing(lights, "ceiling_lamp_old", "LampWaiting", Vector3(0.45, HIGH, 2.42), 12.0, Vector3(0.36, 0.13, 0.36), Vector3(0, -0.065, 0))
	_thing(lights, "ceiling_lamp_new", "LampReception", Vector3(-1.12, HIGH, 1.12), 0.0, Vector3(0.38, 0.10, 0.38), Vector3(0, -0.05, 0))
	_thing(lights, "ceiling_lamp_old", "LampTreatment", Vector3(-0.42, HIGH, -1.12), 75.0, Vector3(0.36, 0.13, 0.36), Vector3(0, -0.065, 0))
	_omni("WaitingLight", Vector3(0.45, 2.16, 2.42), WARM, 1.05, 7.0, true)
	_omni("ReceptionLight", Vector3(-1.12, 2.18, 1.12), COLD, 0.85, 6.0, true)
	_omni("TreatmentLight", Vector3(-0.42, 2.16, -1.12), WARM, 1.15, 6.5, true)
	_thing(lights, "cupboard_lamp", "LampCupboard", Vector3(1.40, 2.28, -2.50), 180.0, Vector3(0.62, 0.07, 0.08), Vector3(0, 0, 0.04))
	var tube: OmniLight3D = _omni("CupboardLight", Vector3(1.40, 2.22, -2.64), TUBE, 0.55, 2.8, true, 0.10)
	tube.visible = false
	# What the walls send in where no lamp reaches: the passage, and the floor under the desk.
	for entry: Array in [["PassageFill", Vector3(1.40, 1.55, -1.15), 0.16, 2.2], ["UnderDeskFill", Vector3(-1.45, 0.52, 1.18), 0.10, 1.3]]:
		var fill: OmniLight3D = _omni(entry[0] as String, entry[1] as Vector3, Color("efe4d2"), float(entry[2]), float(entry[3]), false)
		fill.light_specular = 0.0
		fill.light_indirect_energy = 0.0
	var tank: OmniLight3D = _omni("AquariumLight", Vector3(1.98, 1.03, 1.34), Color("cfe6e4"), 0.55, 1.9, true, 0.05)
	tank.light_specular = 0.2

	for entry: Array in [["WaitingReflections", Vector3(-0.13, 1.25, 1.9), Vector3(4.86, 2.5, 3.8), Vector3(0.73, 0.2, 0.3)],
			["CupboardReflections", Vector3(1.40, 1.25, -2.97), Vector3(1.12, 2.5, 0.96), Vector3(0, 0.3, 0.3)],
			["PassageReflections", Vector3(1.4, 1.25, -1.2), Vector3(1.2, 2.5, 2.4), Vector3.ZERO],
			["TreatmentReflections", Vector3(-0.93, 1.25, -1.9), Vector3(3.26, 2.5, 3.6), Vector3(0.33, 0.2, 0.6)]]:
		var probe := ReflectionProbe.new()
		probe.position = entry[1] as Vector3
		# A hand past the walls: at the edge of its box a probe fades out, and what is behind is sky.
		probe.size = (entry[2] as Vector3) + Vector3(0.26, 0.26, 0.26)
		probe.origin_offset = entry[3] as Vector3
		probe.box_projection = true
		probe.blend_distance = 0.06
		probe.interior = true
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		_add(lights, probe, entry[0] as String)


# ---------------------------------------------------------------------------
# The night in November. All of it is hidden until clinic_night.gd shows it.

func _night() -> void:
	var night: Node3D = _in("Night")
	night.set_script(NightScript)
	_thing(night, "marja_bag", "Bag", Vector3(2.10, 0, 0.20), 80.0, Vector3(0.34, 0.30, 0.18))
	_thing(night, "grave_candle", "Candle", Vector3(-1.00, 1.105, 1.87), 12.0, Vector3(0.06, 0.13, 0.06))
	var note: Node3D = _thing(night, "keyboard_note", "Note", Vector3(-1.375, 0.7475, 1.325), 184.0 + 5.0, Vector3(0.148, 0.001, 0.105))
	_on_the_note(note, "It is busy with something\nand will not switch off.\nPlease leave it.  B.")
	# Its +Z points to whoever sits there: from the waiting room the desk is in the way.
	var read: Interactable = _spot(note, "ReadNote", "paper", "night_note", Vector3(0, 0.01, 0), 0.075, 1.6) as Interactable
	read.faces_out = true
	read.enabled = false
	for thing: Node in night.get_children():
		_quiet(thing)

	# The switch to the left of the entrance is part of the woodwork. Its rocker is a thin one on top, and moves.
	var by_the_door := Node3D.new()
	by_the_door.transform = _at(0.96, 1.05, 3.80, 180.0)
	_add(_in("Room"), by_the_door, "LightSwitch")
	var rocker: MeshInstance3D = _box(by_the_door, "Rocker", Vector3(0.0572, 0.0572, 0.004), Vector3(0, 0, 0.0142), _material("KeyLight", Color("d6d2c4")))
	rocker.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	rocker.visible = false
	(_spot(by_the_door, "UseLight", "light", "clinic", Vector3(0, 0, 0.02), 0.13, 1.9) as Interactable).enabled = false

	# A street lamp, in between the slats and across the floor.
	var street := SpotLight3D.new()
	street.light_color = Color("ff8a2a")
	street.light_energy = 1.6
	street.spot_range = 16.0
	street.spot_angle = 14.0
	street.spot_attenuation = 0.6
	street.shadow_enabled = true
	street.shadow_blur = 0.8
	_add(_in("Lights"), street, "StreetLight")
	street.look_at_from_position(Vector3(-9.0, 4.2, 5.2), Vector3(-2.3, 1.5, 2.9), Vector3.UP)
	var glow: OmniLight3D = _omni("SwitchGlow", Vector3(1.30, 1.40, -3.00), Color("7fd06a"), 0.10, 3.4, true, 0.05)
	var candle: OmniLight3D = _omni("CandleLight", Vector3(-1.00, 1.20, 1.87), Color("ffb56b"), 0.22, 3.4, true, 0.02)
	var screen: OmniLight3D = _omni("RecScreenLight", Vector3(-1.39, 1.02, 1.42), Color("c9d6e6"), 0.10, 2.4, true, 0.16)
	screen.light_specular = 0.2
	# These two are never still. The bounced light is slow, and would smear them.
	glow.light_indirect_energy = 0.0
	candle.light_indirect_energy = 0.0
	# And what of it comes out past the leaf that stands ajar: up the left wall of the passage and over the treatment door.
	var stripe := SpotLight3D.new()
	stripe.light_energy = 0.0
	stripe.spot_range = 3.4
	stripe.spot_angle = 34.0
	stripe.spot_angle_attenuation = 0.7
	stripe.light_specular = 0.1
	stripe.light_indirect_energy = 0.0
	stripe.shadow_enabled = true
	stripe.shadow_blur = 1.6
	_add(_in("Lights"), stripe, "StripeGlow")
	stripe.look_at_from_position(Vector3(1.09, 1.45, -2.44), Vector3(0.80, 1.30, -1.30), Vector3.UP)
	for light: Light3D in [street, glow, candle, screen, stripe]:
		light.visible = false


## A ballpoint on a sheet that has been folded. The words follow the paper: the heights are those of keyboard_note() in
## tools/blender/make_care_night_things.py.
func _on_the_note(note: Node3D, text: String) -> void:
	var words := TextMesh.new()
	words.text = text
	words.font = hand_font
	words.font_size = 64
	words.pixel_size = 0.0085 / 64.0
	words.depth = 0.0
	words.curve_step = 2.0
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var arrays: Array = words.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var box: AABB = words.get_aabb()
	var wide: float = 0.148
	var high: float = 0.105
	for i: int in points.size():
		var x: float = points[i].x - box.position.x - 0.062
		var y: float = points[i].y - box.end.y + 0.036
		var fold: float = 0.0100 * exp(-absf(x) / 0.034) * (1.0 + 0.25 * y / high)
		var belly: float = 0.0010 * sin(3.1 * (x / wide + 0.5) + 0.6) * sin(2.6 * (y / high + 0.5) + 0.3)
		var curl: float = maxf(0.0, x - y * 1.15 - 0.094) / 0.045
		points[i] = Vector3(x, 0.0014 + fold + maxf(0.0, belly) + 0.018 * pow(curl, 1.7), -y)
		normals[i] = Vector3.UP
	var bent: Array = []
	bent.resize(Mesh.ARRAY_MAX)
	bent[Mesh.ARRAY_VERTEX] = points
	bent[Mesh.ARRAY_NORMAL] = normals
	bent[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bent)
	mesh.surface_set_material(0, _plain(PEN_BLUE, 0.85))
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(note, made, "NoteText")


## Each place has its own light. It is a resource beside the scene, because it goes on the
## player's camera and not in the tree: the garage's own world is still there.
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
	env.volumetric_fog_density = 0.002
	env.volumetric_fog_albedo = Color("d9d4c8")
	env.volumetric_fog_length = 16.0
	env.volumetric_fog_ambient_inject = 0.0
	ResourceSaver.save(env, ENVIRONMENT)
	scene_root.set("environment", load(ENVIRONMENT))
	scene_root.set_meta("environment", load(ENVIRONMENT))


# ---------------------------------------------------------------------------
# Where people are, and what stops them

## People and the player. A marker's +Z is the way the person faces, as with models. For the
## player's own places it is -Z, as with cameras.
func _places() -> void:
	var places: Node3D = _in("Places")
	var marks: Dictionary[String, Transform3D] = {
		"PlayerStart": _at(1.50, 0, 3.02, 8.0),
		"SeatBirgitta": _at(-1.37, 0.47, 0.76, 8.0),
		"StandBirgitta": _at(-0.22, 0, 1.30, 20.0),
		"SeatZeb": _at(-0.02, 0.45, 3.40, 176.0),
		"SeatOther": _at(-1.17, 0.44, 3.42, 178.0),
		"SeatEva": _at(-0.22, 0.56, -2.03, -72.0),
		# Clear of the door: the leaf sweeps 0.84 from (0.71, -1.03) and comes to rest along z -1.0.
		"StandEvaTreatment": _at(-1.50, 0, -0.80, 107.0),  # beyond the chair: seen from the passage past the leaf, and out of the way
		"StandEvaReception": _at(0.20, 0, 1.55, 40.0),
		# The night: in the corner by the mouth of the passage and out of everybody's way, looking over the counter, and on the chair to the right.
		"StandMarjaPassage": _at(2.00, 0, 0.55, -12.0),
		"StandMarjaReception": _at(0.62, 0, 1.22, -99.0),
		"SeatMarja": _at(0.62, 0.45, 3.43, 184.0),
		"CameraNightStart": _at(1.50, 1.62, 3.02, 8.0),
		"CameraEntrance": _at(1.50, 1.62, 3.02, 8.0),
		"CameraReception": _at(-0.55, 1.62, 0.55, 105.0),
		"CameraUnderDesk": _at(-1.35, 0.95, 0.80, 200.0),
		"CameraCupboard": _at(1.38, 1.62, -2.36, 0.0),
		"CameraTreatment": _at(0.62, 1.62, -1.32, 54.0),
		"CameraXray": _at(-1.35, 1.10, -2.95, 115.0),
		"DeskHole": _at(-1.74, 0.72, 1.715),  # where every cable to and from the desk goes through
		"Boxes": _at(1.62, 0, -2.10, -8.0),
	}
	for mark: String in marks:
		var node := Marker3D.new()
		node.transform = marks[mark]
		_add(places, node, mark)
	# Where the game puts whoever comes in.
	var start := Marker3D.new()
	start.transform = marks["PlayerStart"]
	_add(scene_root, start, "Start")


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	# [name, lowest corner, highest corner]
	var boxes: Array[Array] = [
		["Floor", Vector3(-2.6, -0.2, -4.0), Vector3(2.4, 0, 4.1)],
		["West", Vector3(-2.6, 0, -4.0), Vector3(-2.3, 2.5, 4.1)],
		["South", Vector3(-2.6, 0, 3.8), Vector3(2.4, 2.5, 4.1)],
		["East", Vector3(2.3, 0, -0.1), Vector3(2.5, 2.5, 4.1)],
		["MiddleA", Vector3(-2.3, 0, -0.1), Vector3(0.80, 2.5, 0)],
		["MiddleB", Vector3(2.0, 0, -0.1), Vector3(2.4, 2.5, 0)],
		["PassageLeftA", Vector3(0.70, 0, -1.03), Vector3(0.80, 2.5, 0)],
		["PassageLeftB", Vector3(0.70, 0, -3.7), Vector3(0.85, 2.5, -1.87)],
		["PassageRight", Vector3(1.95, 0, -3.5), Vector3(2.1, 2.5, 0)],
		["CupboardFrontA", Vector3(0.80, 0, -2.5), Vector3(1.05, 2.5, -2.4)],
		["CupboardFrontB", Vector3(1.75, 0, -2.5), Vector3(2.0, 2.5, -2.4)],
		["CupboardThings", Vector3(0.85, 0, -3.5), Vector3(1.95, 1.4, -2.74)],
		["North", Vector3(-2.6, 0, -4.0), Vector3(0.85, 2.5, -3.7)],
		["Desk", Vector3(-2.3, 0, 1.17), Vector3(-0.50, 1.1, 1.99)],
		["FilingCabinet", Vector3(-2.3, 0, 0), Vector3(-1.85, 1.6, 0.66)],
		["Sideboard", Vector3(-0.18, 0, 0), Vector3(0.66, 1.2, 0.42)],
		["Chairs", Vector3(-2.12, 0, 3.14), Vector3(0.90, 0.85, 3.8)],
		["RadiatorWaiting", Vector3(-2.3, 0, 2.30), Vector3(-2.16, 0.8, 3.55)],
		["Aquarium", Vector3(1.87, 0, 1.01), Vector3(2.22, 1.2, 1.67)],
		["ShoeCovers", Vector3(0.80, 0, -0.70), Vector3(1.06, 0.45, -0.34)],
		["Worktop", Vector3(-2.3, 0, -3.7), Vector3(0.70, 1.2, -3.09)],
		["Trolley", Vector3(-2.26, 0, -2.99), Vector3(-1.62, 1.3, -2.36)],
		# Keeps the eyes a hand from the arm. Any thicker, and nobody gets past Eva's stool to the X-ray computer: see tests/reach_clinic.gd.
		["XrayArm", Vector3(0.66, 1.1, -2.64), Vector3(0.70, 2.0, -2.03)],
	]
	for entry: Array in boxes:
		var low: Vector3 = entry[1] as Vector3
		var high: Vector3 = entry[2] as Vector3
		_solid(solid, entry[0] as String, high - low, (low + high) * 0.5, 0.0)
	_solid(solid, "BirgittaChair", Vector3(0.44, 0.9, 0.44), Vector3(-1.37, 0.45, 0.74), 8.0)
	_solid(solid, "TreatmentChair", Vector3(0.60, 1.0, 1.72), Vector3(-0.95, 0.5, -1.46), 7.0)
	_solid(solid, "Unit", Vector3(0.40, 1.1, 0.50), Vector3(-1.545, 0.55, -1.42), 7.0)
	_solid(solid, "EvaStool", Vector3(0.36, 0.6, 0.36), Vector3(-0.22, 0.3, -2.03), 0.0)
	# The doors: clinic_room.gd moves these with the leaves.
	_solid(solid, "TreatmentDoor", Vector3(0.05, 2.0, 0.87), Vector3.ZERO, 0.0)
	_solid(solid, "CupboardDoor", Vector3(0.71, 2.0, 0.05), Vector3.ZERO, 0.0)
	# Nothing is clicked through these.
	scene_root.set_meta("walls", PackedStringArray(["West", "South", "East", "MiddleA", "MiddleB", "PassageLeftA", "PassageLeftB", "PassageRight", "CupboardFrontA", "CupboardFrontB", "North",
			"TreatmentDoor", "CupboardDoor"]))



## Every device a cable can go to where there is more than one of them.
func _cases() -> void:
	for pair: Array in [["Cupboard/Switch/Model", "switch"], ["Cupboard/Switch/ModelV", "switch_v"], ["Cupboard/SwitchV/Model", "switch_v"],
			["Cupboard/Router/Model", "router5"], ["Cupboard/Router/ModelR8", "router_r8"], ["Cupboard/RouterR8/Model", "router_r8"], ["Cupboard/RouterAttic/Model", "router5"],
			["Reception/Air/Model", "router_w4"], ["Reception/DeskSwitch/Model", "switch8"]]:
		scene_root.get_node(pair[0] as String).set_meta("cable_case", CASES[pair[1] as String])


## Flat places a hanging cable can come to rest on: [area in x and z, height]. The devices are in _cases().
func _surfaces() -> Array:
	return [
		[Rect2(-2.30, 1.13, 1.80, 0.74), 0.72],
		[Rect2(-2.30, 1.66, 1.82, 0.34), 1.105],
		[Rect2(-2.28, 0.02, 0.45, 0.66), 1.30],
		[Rect2(0.85, -3.40, 1.10, 0.39), 1.35],
		[Rect2(-2.30, -3.70, 3.00, 0.64), 0.90],
		[Rect2(1.87, 1.01, 0.34, 0.66), 0.72],
	]
