extends "res://tests/case.gd"
## The school's computer room: every socket, spot and standing place is there, nothing is used through a wall,
## and what is written stays on its paper. No rules are tested here: it has none.

const SCENE := "res://game/places/school.tscn"
const PLACES: Array[String] = [
	"Start", "SeatPupil", "StandAgneta", "StandAgnetaCabinet", "StandAgnetaWindow", "StandTeacher", "StandPupilA", "StandPupilB",
	"CameraDoor", "CameraRoom", "CameraBack", "CameraCabinet", "CameraRow", "RoomMiddle", "HoleBell", "Boiler",
]
const STANDING: Array[String] = ["Start", "StandAgneta", "StandAgnetaCabinet", "StandAgnetaWindow", "StandTeacher", "StandPupilA", "StandPupilB"]
const SPOTS: Array[String] = ["leave:school", "look:board", "look:cabinet", "look:s_fibre", "look:map", "look:rules", "look:turns", "switch:s_switch", "router5:s_box", "switch:s_s24v", "router5:s_r8", "router5:s_r5", "box:s24v", "box:r8", "box:r5"]
const INSIDE := AABB(Vector3(-4.501, -0.001, -3.301), Vector3(9.002, 2.852, 6.602))
## What is written: [the paper's node, half its width, how far down from its marker, the marker], and the labels on it.
const SHEETS: Dictionary[String, Array] = {
	"Sheet_Rules": [0.21, 0.62, ["RulesTitle", "RulesText", "RulesAdded"]],
	"Sheet_Turns": [0.1485, 0.42, ["TurnsTitle", "TurnsDays", "Turns6", "Turns11", "Turns14", "TurnsNote"]],
	"Sheet_Lunch": [0.105, 0.297, ["LunchTitle", "LunchText", "LunchPen"]],
	"Sheet_Lost": [0.105, 0.16, ["LostNote"]],
}


func _room() -> SchoolRoom:
	var room := (load(SCENE) as PackedScene).instantiate() as SchoolRoom
	room.show_all()
	return room


func _from_room(room: Node, node: Node3D) -> Transform3D:
	var all := Transform3D.IDENTITY
	var up: Node = node
	while up != room:
		if up is Node3D:
			all = (up as Node3D).transform * all
		up = up.get_parent()
	return all


func _devices(room: Node) -> Dictionary:
	var found: Dictionary = {}
	for node: Node in room.find_children("*", "Node3D", true, false):
		if node is DeviceView:
			found[(node as DeviceView).device_id] = node
	return found


func test_devices_and_their_ports() -> void:
	var room: SchoolRoom = _room()
	var devices: Dictionary = _devices(room)
	var wanted: Dictionary[String, int] = {"s_switch": 24, "s_box": 5, "s_fibre": 1, "s_panel": 37, "s_r5": 5, "s_r8": 5, "s_s24v": 24}
	for number: int in range(1, 17):
		wanted["s_pc%02d" % number] = 1
	equal(devices.size(), wanted.size(), "Every device is in the test")
	for id: String in wanted:
		check(devices.has(id), "There is a device called " + id)
		if not devices.has(id):
			continue
		var device: DeviceView = devices[id]
		equal(device.port_names.size(), wanted[id], "Sockets on " + id)
		for i: int in device.port_names.size():
			var port := device.find_child("Port_%02d" % (i + 1), true, false) as Node3D
			check(port != null, "%s has the socket for %s" % [id, device.port_names[i]])
			if port != null:
				check(INSIDE.has_point(_from_room(room, port).origin), "%s/%s is inside the room" % [id, device.port_names[i]])
	room.free()


## No two sockets lie so close that a hand cannot tell which it takes.
func test_no_socket_lies_in_another() -> void:
	var room: SchoolRoom = _room()
	var all: Array[Vector3] = []
	var names: Array[String] = []
	var devices: Dictionary = _devices(room)
	for id: String in devices:
		for port: String in (devices[id] as DeviceView).port_names:
			all.append(room.port_mouth(id + "/" + port).origin)
			names.append(id + "/" + port)
	for i: int in all.size():
		for j: int in i:
			check(all[i].distance_to(all[j]) > 0.012, "%s and %s are two sockets" % [names[i], names[j]])
	room.free()


func test_the_cables_that_are_in() -> void:
	var room: SchoolRoom = _room()
	var devices: Dictionary = _devices(room)
	var used: Dictionary = {}
	equal(room.net_cables().size(), 35, "Sixteen in the room, sixteen in the cabinet, the box three times")
	for cable: Array in room.net_cables():
		for i: int in 2:
			var parts: PackedStringArray = str(cable[i]).split("/")
			check(devices.has(parts[0]) and (devices[parts[0]] as DeviceView).port_names.has(parts[1]), "%s is a socket" % cable[i])
			check(not used.has(cable[i]), "%s holds one cable" % cable[i])
			used[cable[i]] = true
	for number: int in range(1, 17):
		check(used.has("s_pc%02d/eth0" % number), "PC %d has its cable" % number)
	var runs := room.get_node("NetCables/Runs") as MeshInstance3D
	check(INSIDE.encloses(runs.mesh.get_aabb()), "No cable is in a wall or a floor: %s" % runs.mesh.get_aabb())
	room.draw_net_cables([])
	equal(room.get_node("NetCables").get_child_count(), 0, "None are drawn when the game draws them")
	room.free()


## What the player can follow with their eyes is what the network does.
func test_the_cables_are_those_of_the_network() -> void:
	var room: SchoolRoom = _room()
	var ends := func(a: String, b: String) -> String: return a + " " + b if a < b else b + " " + a
	var drawn: Array[String] = []
	for cable: Array in room.net_cables():
		drawn.append(ends.call(str(cable[0]), str(cable[1])) as String)
	var said: Array[String] = []
	var facts: Dictionary = OutWork.read_file("res://data/sites.json")["school"]
	for cable: Array in facts["cables"]:
		var pair: String = ends.call(str(cable[0]), str(cable[1]))
		if not pair.contains("s_hall"):          # the staff room is never seen
			said.append(pair)
	drawn.sort()
	said.sort()
	equal(drawn, said, "The same cables")
	var devices: Dictionary = _devices(room)
	for device: Dictionary in facts["devices"]:
		if not devices.has(str(device["id"])):
			continue
		var ports: int = int(device.get("port_count", (device.get("ports", []) as Array).size()))
		if str(device["id"]) != "s_panel":
			equal((devices[str(device["id"])] as DeviceView).port_names.size(), ports, "Sockets on %s in the data" % device["id"])
	room.free()


func test_spots() -> void:
	var room: SchoolRoom = _room()
	var found: Dictionary = {}
	for node: Node in room.find_children("*", "Node3D", true, false):
		var spot := node as Interactable
		if spot != null:
			found["%s:%s" % [spot.kind, spot.target]] = spot
	var wanted: Array[String] = SPOTS.duplicate()
	for number: int in range(1, 17):
		wanted.append("pc:s_pc%02d" % number)
	for key: String in wanted:
		check(found.has(key), "There is something to click for " + key)
	equal(found.size(), wanted.size(), "And nothing that is not in the test: " + str(found.keys()))
	room.free()


## From the corridor and from the yard nothing in here is in reach, but for the door.
func test_nothing_is_used_through_a_wall() -> void:
	var room: SchoolRoom = _room()
	var walls: PackedStringArray = room.get_meta("walls")
	for wall: String in walls:
		check(room.has_node("Solid/" + wall), "The wall %s stops the player" % wall)
	for node: Node in room.find_children("*", "Node3D", true, false):
		var spot := node as Interactable
		if spot == null or spot.kind == "leave":
			continue
		var at: Vector3 = _from_room(room, spot).origin
		check(INSIDE.has_point(at), "%s %s is inside" % [spot.kind, spot.target])
		var outside := Vector3(at.x, 1.6, -3.80)
		if outside.distance_to(at) > spot.reach:
			continue
		var stopped: bool = false
		for wall: String in walls:
			var solid := room.get_node("Solid/" + wall) as CollisionShape3D
			var box := AABB((solid.shape as BoxShape3D).size * -0.5, (solid.shape as BoxShape3D).size)
			var back: Transform3D = solid.transform.affine_inverse()
			if box.intersects_segment(back * outside, back * at) != null:
				stopped = true
		check(stopped, "%s %s has a wall between it and the corridor" % [spot.kind, spot.target])
	room.free()


func test_every_place_is_there() -> void:
	var room: SchoolRoom = _room()
	for place: String in PLACES:
		check(room.has_node("Places/" + place), "There is a place called " + place)
	equal(room.get_node("Places").get_child_count(), PLACES.size(), "Every place is in the test")
	for time: String in ["morning", "evening"]:
		room.set_time(time)
		for place: String in STANDING:
			var at: Vector3 = room.place_of(place).origin
			check(INSIDE.has_point(at), place + " is in the room")
			for node: Node in room.get_node("Solid").get_children():
				var solid := node as CollisionShape3D
				if solid.name == &"Floor" or str(solid.name) == place.trim_prefix("Stand"):
					continue
				var near: Vector3 = solid.transform.affine_inverse() * (at + Vector3(0, 0.5, 0))
				var apart: float
				if solid.shape is CylinderShape3D:
					apart = Vector2(near.x, near.z).length() - (solid.shape as CylinderShape3D).radius
				else:
					var size: Vector3 = (solid.shape as BoxShape3D).size
					if absf(near.y) > size.y / 2.0 + 0.5:
						continue
					apart = Vector2(maxf(absf(near.x) - size.x / 2.0, 0.0), maxf(absf(near.z) - size.z / 2.0, 0.0)).length()
				check(apart > 0.18, "%s is free of %s in the %s: %.2f" % [place, solid.name, time, apart])
	room.free()


## A player is 0.6 wide. From the door there is a way to every computer, to the cabinet and to the desk.
func test_there_is_a_way_to_everything() -> void:
	var room: SchoolRoom = _room()
	for time: String in ["morning", "evening"]:
		room.set_time(time)
		room.set_pupils(time == "morning")
		var free: Dictionary = {}
		for i: int in range(-44, 45):
			for j: int in range(-32, 33):
				if _is_free(room, Vector3(i * 0.1, 0.5, j * 0.1), 0.27):
					free[Vector2i(i, j)] = true
		var start: Vector3 = room.place_of("Start").origin
		var next: Array[Vector2i] = [Vector2i(roundi(start.x * 10.0), roundi(start.z * 10.0))]
		var been: Dictionary = {next[0]: true}
		while not next.is_empty():
			var here: Vector2i = next.pop_back()
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if free.has(here + way) and not been.has(here + way):
					been[here + way] = true
					next.append(here + way)
		for node: Node in room.find_children("*", "Node3D", true, false):
			var spot := node as Interactable
			if spot == null:
				continue
			var at: Transform3D = _from_room(room, spot)
			var reached: bool = false
			for cell: Vector2i in been:
				var eyes := Vector3(cell.x * 0.1, 1.62, cell.y * 0.1)
				if eyes.distance_to(at.origin) < spot.reach and (not spot.faces_out or at.basis.z.dot(eyes - at.origin) > 0.0):
					reached = true
					break
			check(reached, "%s %s can be reached in the %s" % [spot.kind, spot.target, time])
	room.free()


func _is_free(room: Node, at: Vector3, wide: float) -> bool:
	for node: Node in room.get_node("Solid").get_children():
		var solid := node as CollisionShape3D
		if solid.name == &"Floor" or solid.disabled:
			continue
		var near: Vector3 = solid.transform.affine_inverse() * at
		if solid.shape is CylinderShape3D:
			if Vector2(near.x, near.z).length() < (solid.shape as CylinderShape3D).radius + wide:
				return false
		else:
			var size: Vector3 = (solid.shape as BoxShape3D).size
			if absf(near.y) < size.y / 2.0 + 0.5 and Vector2(maxf(absf(near.x) - size.x / 2.0, 0.0), maxf(absf(near.z) - size.z / 2.0, 0.0)).length() < wide:
				return false
	return true


## Nobody sits at the three the guide sends the player to. Everybody who sits somewhere can make room, to a place that is free.
func test_the_class_makes_room() -> void:
	var room: SchoolRoom = _room()
	room.set_pupils(true)
	for free: int in [6, 11, 14]:
		check(not SchoolRoom.PUPILS.has(free), "Number %d is free" % free)
	check(SchoolRoom.PUPILS.size() <= 8, "Half of the computers are free")
	for number: int in SchoolRoom.PUPILS:
		var chair := room.get_node("Chairs/Chair%02d" % number) as Node3D
		var solid := room.get_node("Solid/Pupil%02d" % number) as CollisionShape3D
		check(not solid.disabled, "Whoever sits at %d is not walked through" % number)
		var was: Transform3D = chair.transform
		var sitter := Node3D.new()
		room.add_child(sitter)
		room.set_aside(number, true, sitter)
		check(room.is_aside(number) and chair.position.distance_to(was.origin) > 0.4, "%d moves" % number)
		check(sitter.transform.is_equal_approx(chair.transform) and Vector2(solid.position.x, solid.position.z).distance_to(Vector2(chair.position.x, chair.position.z)) < 0.01, "The one on the chair goes with it")
		solid.disabled = true
		var wheels := room.get_node_or_null("Solid/Chair%02d" % number) as CollisionShape3D
		if wheels != null:
			wheels.disabled = true
		check(_is_free(room, chair.position + Vector3(0, 0.5, 0), 0.17), "Nothing stands where %d goes" % number)
		for bag: Node in room.get_node("Morning").get_children():
			if str(bag.name).begins_with("Bag"):
				check(Vector2((bag as Node3D).position.x - chair.position.x, (bag as Node3D).position.z - chair.position.z).length() > 0.30, "%s is not under the chair of %d" % [bag.name, number])
		for other: Node in room.get_node("Chairs").get_children():
			check(other == chair or (other as Node3D).position.distance_to(chair.position) > 0.34, "%s has room beside %d" % [other.name, number])
		solid.disabled = false
		if wheels != null:
			wheels.disabled = false
		room.set_aside(number, false, sitter)
		check(chair.transform.is_equal_approx(was), "And %d comes back" % number)
	room.free()


## The list on the wall and what the class says about it are the same list.
func test_the_list_on_the_wall() -> void:
	var words: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/place_prompts.json")) as Dictionary)["school"]
	var days: PackedStringArray = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]
	var lines: Array = words["pages"]["turns"]["lines"]
	for number: String in words["turns"]:
		var row: String = "Number %s:   " % number
		for day: int in 5:
			row += "%s%s %s" % [", " if day > 0 else "", days[day], words["turns"][number][day]]
		check(lines.has(row), "On the wall: " + row)
	for who: String in words["class"]:
		var about: Dictionary = words["class"][who]
		for state: String in ["works", "without", "mended"]:
			check((about[state] as Array).size() > 0, "%s has something to say when it is %s" % [who, state])
		check(not (words["turns"]["6"] as Array).has("Tove"), "Tove never talks about herself as somebody else")


func test_morning_and_evening() -> void:
	var room: SchoolRoom = _room()
	equal(room.time, "morning", "It is morning when nobody has said anything")
	check((room.get_node("Morning") as Node3D).visible and room.lamps_lit("door") and not room.lamps_lit("window"), "The pupils' things are there, and half the lamps are on")
	equal([room.page_of(6), room.page_of(11), room.page_of(14)], ["none", "none", "none"], "The three on the list of turns have no network")
	var chair := room.get_node("Chairs/Chair15") as Node3D
	var was: Vector3 = chair.position
	room.set_time("evening")
	check(not (room.get_node("Morning") as Node3D).visible and room.lamps_lit("door") and room.lamps_lit("window"), "They have gone home, and the lamps are on")
	check(chair.position.distance_to(was) > 0.05, "The chairs have been moved")
	check((room.get_node("Solid/Chair15") as Node3D).position.distance_to(chair.position + Vector3(0, 0.4, 0)) < 0.001, "And what one walks into has moved with them")
	equal(room.page_of(6), "off", "The screens are off")
	room.set_time("noon")
	equal(room.time, "evening", "A time that does not exist changes nothing")
	room.set_clock(16, 25)
	var hands: Array = ["HourHand", "MinuteHand"].map(func(hand: String) -> float: return fposmod(rad_to_deg(-(room.get_node("Room/Clock").find_child(hand, true, false) as Node3D).rotation.z), 360.0))
	check(absf(float(hands[0]) - 132.5) < 0.1 and absf(float(hands[1]) - 150.0) < 0.1, "The clock over the board shows what the computers show: %s" % [hands])
	room.free()


## The corridor is painted yellow. Where one of its walls lies level with the classroom's, the yellow shows through on the inside.
func test_the_corridor_does_not_show_through() -> void:
	var room: SchoolRoom = _room()
	var inside: AABB = _wall(room.get_node("Room/DoorWallB"))
	for piece: Node in room.get_node("Corridor").find_children("Corridor*", "MeshInstance3D", false, false):
		check(_wall(piece).end.z < inside.end.z - 0.01, "%s ends at %.3f, and the classroom's wall at %.3f" % [piece.name, _wall(piece).end.z, inside.end.z])
	room.free()


func _wall(piece: Node) -> AABB:
	return (piece as MeshInstance3D).transform * (piece as MeshInstance3D).get_aabb()


## Sixteen screens cost as much as five.
func test_what_is_shared() -> void:
	var room: SchoolRoom = _room()
	var views: int = room.find_children("Page_*", "SubViewport", false, false).size()
	equal(views, 5, "Five still pictures")
	for node: Node in room.find_children("Page_*", "SubViewport", false, false):
		check((node as SubViewport).render_target_update_mode != SubViewport.UPDATE_ALWAYS, "Drawn once")
	var meshes: Dictionary = {}
	for number: int in range(1, 17):
		for node: Node in room.get_node("Computers/Pc%02d" % number).find_children("*", "MeshInstance3D", true, false):
			meshes[(node as MeshInstance3D).mesh] = true
	check(meshes.size() <= 8, "Two kinds of PC, not sixteen: %d meshes" % meshes.size())
	var shadows: int = 0
	for node: Node in room.find_children("*", "Light3D", true, false):
		shadows += 1 if (node as Light3D).shadow_enabled else 0
	check(shadows <= 3, "The sun and two lamps throw shadows, not %d" % shadows)
	room.free()


func test_what_is_written_stays_on_its_paper() -> void:
	var room: SchoolRoom = _room()
	var board := room.get_node("Things/Papers") as Node3D
	for sheet: String in SHEETS:
		var top: Transform3D = _from_room(board, board.find_child(sheet, true, false) as Node3D)
		for label_name: String in SHEETS[sheet][2]:
			var label := board.get_node(label_name) as Label3D
			var column: float = label.width if label.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
			var size: Vector2 = label.font.get_multiline_string_size(label.text, label.horizontal_alignment, column, label.font_size) * label.pixel_size
			var left: float = 0.0
			match label.horizontal_alignment:
				HORIZONTAL_ALIGNMENT_CENTER: left = -size.x * 0.5
				HORIZONTAL_ALIGNMENT_RIGHT: left = -size.x
			if column > 0.0 and label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT:
				left = 0.0
			var high: float = 0.0 if label.vertical_alignment == VERTICAL_ALIGNMENT_TOP else (size.y * 0.5 if label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER else size.y)
			for corner: Vector2 in [Vector2(left, high), Vector2(left + size.x, high), Vector2(left, high - size.y), Vector2(left + size.x, high - size.y)]:
				var offset: Vector2 = label.offset * label.pixel_size
				var on: Vector3 = top.affine_inverse() * (_from_room(board, label) * Vector3(corner.x + offset.x, corner.y + offset.y, 0))
				check(absf(on.x) <= float(SHEETS[sheet][0]) - 0.003, "%s goes over the side: %.3f of %.3f" % [label_name, on.x, SHEETS[sheet][0]])
				check(on.y <= 0.0 and on.y >= -float(SHEETS[sheet][1]) + 0.003, "%s goes over the end: %.3f of %.3f" % [label_name, on.y, SHEETS[sheet][1]])
	room.free()
