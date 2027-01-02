extends "res://tests/case.gd"
## The firm's first premises as a room: that it shows each state it is told, and that every place the
## game asks for is there, free to stand on and turned the right way. No rules are tested here: it has none.

const SCENE := "res://game/places/office.tscn"
const PLACES: Array[String] = [
	"PlayerStart", "StandGittan", "StandGittanHooks", "StandJocke", "StandJockeDesk", "StandJockeMirrors", "StandJockeSink", "StandMicke", "SeatMicke",
	"DeskWindow", "DeskMirrors", "DeskSink", "SeatWindow", "SeatMirrors", "SeatSink",
	"CameraWindow", "CameraMirrors", "CameraSink", "CameraRoom", "CameraSign", "CameraHood", "CameraGittanWindow",
	"FibreSpot", "RouterSpot", "SocketWindow", "SocketMirrors", "SocketSink", "SocketCounter", "SocketHood",
	"CableCounter", "CableWindow", "CableMirrors", "CableSink", "Boxes",
]
const INSIDE := AABB(Vector3(-2.101, -0.001, -3.401), Vector3(4.202, 2.902, 6.802))


func _room() -> OfficeRoom:
	var room := (load(SCENE) as PackedScene).instantiate() as OfficeRoom
	room.show_all()
	return room


func _seen(room: Node, path: String) -> bool:
	return (room.get_node(path) as Node3D).visible


func _blocked(room: Node, solid: String) -> bool:
	return not (room.get_node("Solid/" + solid) as CollisionShape3D).disabled


func test_as_it_was_left() -> void:
	var room: OfficeRoom = _room()
	check(_seen(room, "Room/WindowPaper") and not _seen(room, "Room/PaperRests"), "The paper is up when nobody has said anything")
	check(_seen(room, "Mirrors") and _blocked(room, "Mirrors"), "The mirrors stand there")
	check(not _seen(room, "Desk") and not _blocked(room, "Desk"), "There is no desk, and nothing to walk into where it will be")
	check(not _seen(room, "Firm/Router") and not _seen(room, "Firm/Box1"), "Nothing of the firm's is there")
	check(_seen(room, "Firm/Chair"), "The chair was left")
	check(not room.has_sign(), "Nothing is painted on the glass")
	check(_seen(room, "Outside/ToLet"), "The card hangs in Gittan's window")
	check(_seen(room, "Lights/GlobeLight") and not _seen(room, "Lights/GlobeDeadLight"), "One globe is lit, one is dead")
	room.free()


func test_every_place_is_there() -> void:
	var room: OfficeRoom = _room()
	for place: String in PLACES:
		check(room.has_node("Places/" + place), "There is a place called " + place)
		var at: Transform3D = room.place_of(place)
		check(INSIDE.has_point(at.origin), "%s is inside the room, not at %s" % [place, at.origin])
		check(absf(at.basis.y.y - 1.0) < 0.001, place + " stands upright")
	equal(room.get_node("Places").get_child_count(), PLACES.size(), "Every place is in the test")
	# What is on a wall points into the room.
	for place: String in ["SocketWindow", "SocketMirrors", "SocketSink", "SocketCounter", "SocketHood", "FibreSpot"]:
		var at: Transform3D = room.place_of(place)
		check(at.basis.z.dot(Vector3(-at.origin.x, 0, -at.origin.z)) > 0.0, place + " points into the room")
	room.free()


## Whoever stands somewhere has 20 cm free on each side, whatever is in the room.
func test_nobody_stands_in_a_thing() -> void:
	var room: OfficeRoom = _room()
	room.set_furniture(true)
	for desk: String in ["", "window", "mirrors", "sink"]:
		room.set_desk(desk)
		for place: String in ["PlayerStart", "StandGittan", "StandGittanHooks", "StandJocke", "StandMicke"] + ([] if desk == "" else [{"window": "StandJockeDesk", "mirrors": "StandJockeMirrors", "sink": "StandJockeSink"}[desk]]):
			var at: Vector3 = room.place_of(place).origin
			for node: Node in room.get_node("Solid").get_children():
				var solid := node as CollisionShape3D
				if solid.disabled or solid.name == &"Floor":
					continue
				var size: Vector3 = (solid.shape as BoxShape3D).size
				var near: Vector3 = solid.transform.affine_inverse() * (at + Vector3(0, 0.5, 0))
				var apart := Vector2(maxf(absf(near.x) - size.x / 2.0, 0.0), maxf(absf(near.z) - size.z / 2.0, 0.0))
				check(absf(near.y) > size.y / 2.0 or apart.length() > 0.2, "%s is free of %s with the desk at '%s'" % [place, solid.name, desk])
	room.free()


func test_paper() -> void:
	var room: OfficeRoom = _room()
	var said: Array = []
	room.paper_changed.connect(func(on: bool) -> void: said.append(on))
	room.set_paper(false)
	room.set_paper(false)
	check(not _seen(room, "Room/WindowPaper") and _seen(room, "Room/PaperRests"), "Tape and a roll are left of it")
	equal(said, [false], "It is torn down once, however often it is said")
	var open: float = (room.get_node("Lights/WindowLight") as Light3D).light_energy
	room.set_paper(true)
	check(open > (room.get_node("Lights/WindowLight") as Light3D).light_energy, "More light comes in without it")
	check(_seen(room, "Room/WindowPaper") and not _seen(room, "Room/PaperRests"), "It can go up again")
	room.free()


func test_any_sign_fits_the_glass() -> void:
	var room: OfficeRoom = _room()
	for text: String in ["Nät", "Verkstan Nät & Data", "WWWWWWWWWWWWWWWWWWWWWWWWWWWW", "i", "Ångström, Öberg & Co AB i Sandviken", "%s {0} \\n \"x\"", "日本 Пётр", "\ttab\nrow"]:
		room.set_sign(text, text)
		check(room.has_sign(), "Something is painted for '%s'" % text)
		for part: String in ["Name", "Line"]:
			var row := room.get_node("Room/Sign/" + part) as MeshInstance3D
			var wide: float = row.mesh.get_aabb().size.x
			check(wide > 0.001 and wide <= OfficeRoom.SIGN_WIDE + 0.001, "'%s' as %s is %.2f m wide" % [text, part, wide])
			check(not (row.mesh as TextMesh).text.contains("\n"), "'%s' stays on one row" % text)
	room.set_sign("Firman", "1234567890123456789012345678901234567890")
	equal(room.sign_text(true).length(), OfficeRoom.LINE_LONGEST, "The line is never longer than she has been told")
	room.set_sign("Firman", "   ")
	equal([room.sign_text(), room.sign_text(true)], ["Firman", ""], "A line of spaces is no line")
	check(not _seen(room, "Room/Sign/Line") and _seen(room, "Room/Sign/Stroke"), "The name stands alone with its stroke")
	room.set_sign("", "")
	check(not room.has_sign(), "It can be scraped off")
	check(not _seen(room, "Room/Sign/Stroke"), "And the stroke with it")
	room.free()


func test_sign_reads_from_the_street() -> void:
	var room: OfficeRoom = _room()
	var sign_node := room.get_node("Room/Sign") as Node3D
	check(sign_node.transform.basis.z.z > 0.99 and sign_node.position.z > 3.6, "The letters are on the outside and face the street")
	room.free()


func test_the_desk_in_three_places() -> void:
	var room: OfficeRoom = _room()
	var moved: Array = []
	room.desk_moved.connect(func(place: String) -> void: moved.append(place))
	var without: int = (room.get_meta("cable_surfaces") as Array).size()
	for place: String in OfficeRoom.DESK_PLACES:
		room.set_desk(place)
		var part: String = OfficeRoom.DESK_PLACES[place]
		var desk := room.get_node("Desk") as Node3D
		check(desk.visible and _blocked(room, "Desk"), "The desk stands at " + place)
		check(desk.transform.is_equal_approx(room.place_of("Desk" + part)), "It is at its mark: " + place)
		for other: String in OfficeRoom.DESK_PLACES.values():
			equal(_seen(room, "Runs/Run" + other), other == part, "Only the lead for %s is drawn, asked about %s" % [part, other])
		# The corners of the top are inside the walls, and the player's camera and seat are in front of it.
		for x: float in [-1.02, 1.02]:
			for z: float in [-0.40, 0.40]:
				check(INSIDE.has_point(desk.transform * Vector3(x, 0.7, z)), "The desk is not in a wall at " + place)
		for before: String in ["Seat", "Camera"]:
			check((desk.transform.affine_inverse() * room.place_of(before + part).origin).z > 0.40, "%s%s is in front of the desk" % [before, part])
		var chair := room.get_node("Firm/Chair") as Node3D
		check(chair.position.distance_to(desk.position) < 1.1, "The chair follows it to " + place)
		var tops: Array = room.get_meta("cable_surfaces") as Array
		equal(tops.size(), without + 1, "A cable can lie on the desk at " + place)
		check(((tops[-1] as Array)[0] as Rect2).has_point(Vector2(desk.position.x, desk.position.z)), "And where the desk is, at " + place)
	room.set_desk("nowhere")
	equal(room.desk_place, "", "A place that does not exist is no desk")
	equal((room.get_meta("cable_surfaces") as Array).size(), without, "And nothing to lay a cable on")
	equal(moved, ["window", "mirrors", "sink", ""], "It says each move once")
	room.free()


func test_furniture_mirrors_and_what_is_outside() -> void:
	var room: OfficeRoom = _room()
	room.set_mirrors(false)
	check(not _seen(room, "Mirrors") and not _blocked(room, "Mirrors"), "Fetched mirrors are not walked into")
	room.set_furniture(true)
	check(_seen(room, "Firm/Router") and _seen(room, "Firm/Coils") and _blocked(room, "Boxes"), "The firm's things are in")
	room.set_furniture(false)
	check(not _seen(room, "Firm/Router") and not _blocked(room, "Boxes") and _seen(room, "Firm/Chair"), "And out again, but not the chair")
	room.set_bicycle(false)
	room.set_to_let(false)
	check(not _seen(room, "Outside/Bicycle") and not _seen(room, "Outside/ToLet"), "The bicycle and the card are gone")
	room.set_open(true)
	check(absf((room.get_node("Room/Door").find_child("OpenCard", true, false) as Node3D).rotation.y) > 3.0, "The card on the door is turned")
	# Without the card only its hook is seen, a clear disc in the middle of the pane.
	var card: Node3D = room.get_node("Room/Door").find_child("OpenCard", true, false) as Node3D
	var hook: Node3D = room.get_node("Room/Door").find_child("Card", true, false) as Node3D
	check(card.get_parent() == hook.get_parent() and card.position.is_equal_approx(hook.position) and card.position.y > 1.4, "and hangs on its hook on the pane: %s" % card.position)
	room.free()


func test_lamps() -> void:
	var room: OfficeRoom = _room()
	var said: Array = []
	room.lights_changed.connect(func(on: bool) -> void: said.append(on))
	room.set_globe_mended(true)
	check(_seen(room, "Lights/GlobeDeadLight"), "A new bulb, and it is lit")
	room.set_lights(false)
	room.set_lights(false)
	check(not _seen(room, "Lights/GlobeLight") and not _seen(room, "Lights/GlobeDeadLight"), "The switch takes both")
	equal(said, [false], "It clicks once")
	room.set_desk_lamp(true)
	check(_seen(room, "Desk/DeskLight"), "The desk lamp does not hang on the switch")
	room.free()


func test_the_light_follows_the_calendar() -> void:
	var room: OfficeRoom = _room()
	var sun := room.get_node("Outside/EveningSun") as DirectionalLight3D
	room.set_day(1)
	check(not sun.visible, "No evening sun in January")
	var leaves := room.get_node("Outside/Square").find_child("Leaves", true, false) as Node3D
	check(not leaves.visible, "And no leaves")
	var last: float = 0.0
	for day: int in [100, 130, 170]:
		room.set_day(day)
		check(sun.visible and sun.light_energy >= last, "More sun on day %d" % day)
		last = sun.light_energy
	check(leaves.visible, "Leaves in summer")
	check((sun.transform.basis * Vector3(0, 0, -1)).z < -0.5, "It shines in from the street")
	room.set_late(true)
	check(not sun.visible, "It goes down")
	room.free()


## Days 122 and 149 are 29 May and 25 June. The evening is as long as it is there.
func test_the_sun_follows_the_clock() -> void:
	for entry: Array in [[122, 21.5, 22.0], [149, 22.0, 22.4], [258, 17.6, 18.2]]:
		var day: int = entry[0]
		check(SeasonLight.sun_at(day, float(entry[1])).y > -0.8 and SeasonLight.sun_at(day, float(entry[2])).y < -0.3, "The sun goes down on day %d" % day)
	check(SeasonLight.sun_at(149, 13.0).y > 52.0 and absf(SeasonLight.sun_at(149, 12.95).x) < 0.06, "It is highest at one, in the south")
	var room: OfficeRoom = _room()
	var sun := room.get_node("Outside/EveningSun") as DirectionalLight3D
	room.set_day(122)
	var ways: Array[Vector3] = []
	var warm: float = 0.0
	for hour: int in [16, 18, 20, 21]:
		room.set_clock(hour, 10)
		ways.append(-sun.basis.z)
		check(sun.visible and room._late == 0.0 and ways[-1].z < -0.4 and ways[-1].y < 0.0, "Daylight, and sun through the window at %d" % hour)
		check(sun.light_color.r / sun.light_color.b > warm, "Warmer at %d than before" % hour)
		warm = sun.light_color.r / sun.light_color.b
		if ways.size() > 1:
			check(ways[-1].y > ways[-2].y and ways[-1].x > ways[-2].x, "Lower and further to the right at %d" % hour)
	room.set_clock(22, 20)
	check(not sun.visible and room._late < 0.4, "After sunset, and still light outside")
	room.set_clock(20, 10)
	var may: Vector3 = sun.basis.z
	room.set_day(149)
	check(sun.basis.z.y > may.y, "Higher at the same hour in June")
	room.set_day(258)
	check(not sun.visible and room._late > 0.9, "And dark at that hour in October")
	room.free()


## A winter morning is day, also when it is no Saturday.
func test_a_winter_morning_is_light() -> void:
	var room: OfficeRoom = _room()
	room.set_day(368)
	var seen: Array[float] = []
	for hour: Array in [[10, 15], [16, 30]]:
		room.set_clock(hour[0], hour[1])
		seen.append((room._outside[0].get_shader_parameter("sky_light") as Vector3).y)
	check(seen[0] > seen[1] * 2.5, "30 January: %s" % [seen])
	room.free()


## The street is seen through the pane at the same hours: day, evening sun, dusk with the lamp lit, and night.
func test_the_street_follows_the_clock() -> void:
	var room: OfficeRoom = _room()
	var lamp := room.get_node("Lights/StreetLamp") as OmniLight3D
	room.set_day(122)
	var last: float = INF
	var above: Array[float] = []
	var blue: Array[float] = []
	for entry: Array in [[16, 10, false], [19, 30, false], [21, 0, false], [22, 30, true], [23, 30, true]]:
		room.set_clock(int(entry[0]), int(entry[1]))
		var light: Vector3 = room._outside[0].get_shader_parameter("sky_light")
		check(light.y < last * 0.97, "Darker outside at %d:%02d than before" % [entry[0], entry[1]])
		last = light.y
		blue.append(light.z / light.x)
		above.append((room._sky.sky_top_color.srgb_to_linear() * room.environment.background_energy_multiplier).get_luminance())
		equal(lamp.visible, bool(entry[2]), "The street lamp at %d:%02d" % [entry[0], entry[1]])
	check(blue[0] < 1.25 and blue[2] < 1.25 and blue[3] > 1.4, "Blue comes when the sun has gone, not before: %s" % str(blue))
	check(above[3] < above[2] * 0.16, "No daylight is left in the sky over the dark street: %s" % str(above))
	check(lamp.light_cull_mask & 1 == 0, "It lights the street and nothing in the room")
	room.set_day(258)
	room.set_clock(17, 0)
	check(not lamp.visible, "Out in the afternoon in October")
	room.set_clock(19, 30)
	check(lamp.visible, "And lit in the evening there")
	room.free()


## When no daylight is left the lamps are alone, and what they do not reach is dark. It comes back the next day, also
## for a room that is opened anew.
func test_the_room_darkens_with_the_street() -> void:
	var by_day: float = 0.0
	for time: int in 2:
		var room: OfficeRoom = _room()
		room.set_day(122)
		room.set_clock(21, 0)
		var fill: float = (room.get_node("Lights/BackFill") as Light3D).light_energy
		var globe: float = (room.get_node("Lights/GlobeLight") as Light3D).light_energy
		if time == 0:
			by_day = room.environment.sdfgi_energy
		check(absf(room.environment.sdfgi_energy - by_day) < 0.001, "The walls give back the same as the first time")
		room.set_clock(22, 30)
		check((room.get_node("Lights/BackFill") as Light3D).light_energy < fill * 0.6 and room.environment.sdfgi_energy < by_day * 0.8, "Darker at half past ten")
		check((room.get_node("Lights/GlobeLight") as Light3D).light_energy > globe * 0.7, "And the lamp carries it")
		room.free()


func test_the_hood_shows_that_it_is_on() -> void:
	var room: OfficeRoom = _room()
	var edge := room.get_node("Salon/DryingHood").find_child("HoodVisor", true, false) as MeshInstance3D
	room.set_hood(true)
	check((edge.material_override as StandardMaterial3D).emission_energy_multiplier > 0.2, "Its edge glows")
	room.set_hood(false)
	equal((edge.material_override as StandardMaterial3D).emission_energy_multiplier, 0.0, "And goes out")
	room.free()


func test_devices_and_their_ports() -> void:
	var room: OfficeRoom = _room()
	for entry: Array in [["Salon/Fibre", "o_fibre", 1], ["Firm/Router", "o_router", 5], ["Desk/Pc", "o_pc", 1]]:
		var device := room.get_node(str(entry[0])) as DeviceView
		equal(device.device_id, str(entry[1]), "The device at " + str(entry[0]))
		equal(device.port_names.size(), int(entry[2]), "Its ports")
		for i: int in device.port_names.size():
			check(device.find_child("Port_%02d" % (i + 1), true, false) != null, "%s has the socket for %s" % [entry[1], device.port_names[i]])
	equal((room.get_node("Desk/Monitor") as MonitorScreen).device_id, "o_pc", "The monitor belongs to the PC")
	room.free()


## What is written on a paper stays on it, and is not hidden by its bend.
func test_the_writing_stays_on_the_paper() -> void:
	var room: Node3D = (load("res://game/places/office.tscn") as PackedScene).instantiate() as Node3D
	for name_in_room: String in ["Heading", "Text", "Name"]:
		var label: Label3D = room.get_node("Papers/Terms/" + name_in_room) as Label3D
		var column: float = label.width if label.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
		var size: Vector2 = label.font.get_multiline_string_size(label.text, label.horizontal_alignment, column, label.font_size) * label.pixel_size
		check(size.x > 0.01, name_in_room + " is measured")
		var at: Vector3 = label.position
		check(at.x >= -0.101 and at.x + size.x <= 0.103, "%s goes over the side: from %.3f, %.3f wide" % [name_in_room, at.x, size.x])
		check(at.z >= -0.1445 and at.z + size.y <= 0.1445, "%s goes over the end: from %.3f, %.3f high" % [name_in_room, at.z, size.y])
		check(at.y >= 0.0025, name_in_room + " lies clear of the bend")
	room.free()
