extends "res://tests/case.gd"
## The rooms of Dygnsdata AB as a place: that everything the play asks for is there, that it shows each state it is told, and that
## whoever walks about in it comes near enough to everything that can be looked at. No rules are tested here: it has none.

const SCENE := "res://game/places/auction.tscn"
const SPOTS: Dictionary[String, String] = {
	"Lots/Lot21/Look_front": "21/front", "Lots/Lot21/Look_back": "21/back", "Lots/Lot21/Look_top": "21/top", "Lots/Lot22/Look_dishes": "22/dishes",
	"Lots/Lot22/Look_cables": "22/cables", "Lots/Lot23/Look_box": "23/box", "Lots/Lot24/Look_front": "24/front", "Lots/Lot24/Look_bay": "24/bay",
	"Lots/Lot25/Look_machine": "25/machine", "Walls/Rota": "wall/rota", "Walls/Prices": "wall/prices", "Walls/Letters": "wall/letters", "Walls/Phone": "wall/phone",
	"Table/UseTable": "clerk", "YardDoor/UseDoor": "yard", "Yard/Car/UseBoot": "auction",
}
const STEP := 0.08       ## between two places a foot is tried
const BODY := 0.26       ## the player, a little wider than they are
const EYES := 1.62


func _room() -> AuctionRoom:
	var room := (load(SCENE) as PackedScene).instantiate() as AuctionRoom
	room.show_all()
	return room


func _where(room: Node, node: Node) -> Transform3D:
	var all := Transform3D.IDENTITY
	var up: Node = node
	while up != room:
		if up is Node3D:
			all = (up as Node3D).transform * all
		up = up.get_parent()
	return all


func test_everything_is_there() -> void:
	var room: AuctionRoom = _room()
	check(room.has_node("Start") and room.has_node("Pallet") and room.has_meta("environment") and room.has_meta("walls"), "The place has what every place has")
	for spot: String in SPOTS:
		check(room.has_node(spot) and str((room.get_node(spot) as Interactable).target) == SPOTS[spot], "%s is there and is %s" % [spot, SPOTS[spot]])
	for who: String in AuctionRoom.PEOPLE + PackedStringArray(["YardJocke", "YardJacket", "Bidder"]):
		check(room.has_node("Places/" + who), "There is a place for " + who)
	for wall: String in room.get_meta("walls") as PackedStringArray:
		check(room.has_node("Solid/" + wall), "The wall %s is solid" % wall)
	check(room.has_node("Solid/YardDoor"), "The door is solid")
	room.free()


func test_numbers_and_things() -> void:
	var room: AuctionRoom = _room()
	for lot: String in AuctionRoom.LOTS:
		check(not room.is_sold(lot) and not (room.get_node("Yard/Car/Loaded/Lot" + lot) as Node3D).visible, "Nobody has bought %s yet" % lot)
	room.set_sold("21", "you")
	check(room.is_sold("21") and not room.is_sold("22"), "Only what is sold has the red word")
	room.show_lot("21", false)
	room.set_loaded("21", true)
	check(not (room.get_node("Lots/Lot21") as Node3D).visible and (room.get_node("Yard/Car/Loaded/Lot21") as Node3D).visible, "It has been carried to the car")
	room.set_sold("7", "you")
	room.show_lot("7", false)
	room.set_sold("21", "")
	check(not room.is_sold("21"), "The word can go away again")
	var bay := room.get_node("Lots/Lot24/Server").find_child(AuctionRoom.BAY, true, false) as Node3D
	var home: float = bay.position.z
	room.open_bay()
	room.open_bay()
	check(room.is_bay_open() and is_equal_approx(bay.position.z, home + AuctionRoom.BAY_OUT), "The bay is out, and only once")
	room.free()


func test_door_and_step() -> void:
	var room: AuctionRoom = _room()
	var leaf := room.get_node("YardDoor/Leaf") as Node3D
	room.set_door(true)
	check(room.is_door_open() and (_where(room, leaf) * Vector3(0.8, 1.0, 0)).z > 4.2, "The door swings out into the yard")
	room.set_door(false)
	check(absf((_where(room, leaf) * Vector3(0.8, 1.0, 0)).z - 3.715) < 0.01, "It shuts in its frame")
	equal(room.floor_at(Vector3(0, 0, 0)), 0.0, "The floor is the floor")
	equal(room.floor_at(Vector3(3.7, 0, 6.0)), AuctionRoom.YARD, "The yard is one step down")
	room.free()


## The crowd stands about, and then in front of the pallet with their faces to it.
func test_the_crowd_turns() -> void:
	var room: AuctionRoom = _room()
	var pallet: Vector3 = (room.get_node("Pallet") as Node3D).position
	room.set_selling(true)
	for number: int in range(1, 9):
		var at: Transform3D = room.place_of("Crowd%d" % number)
		var way: Vector3 = (pallet - at.origin) * Vector3(1, 0, 1)
		check(at.basis.z.dot(way.normalized()) > 0.97, "Crowd%d looks at the pallet" % number)
	room.set_selling(false)
	check(room.place_of("Crowd1").is_equal_approx(room.get_node("Places/Crowd1").get_meta("looking") as Transform3D), "They go back to what they looked at")
	room.free()


func test_nobody_stands_in_a_thing() -> void:
	var room: AuctionRoom = _room()
	for selling: bool in [false, true]:
		room.set_selling(selling)
		var all: PackedStringArray = AuctionRoom.PEOPLE + PackedStringArray(["YardJocke", "YardJacket", "Bidder"])
		for who: String in all:
			var at: Vector3 = room.place_of(who).origin
			if who != "StandAuctioneer":
				equal(_met(room, Vector2(at.x, at.z), 0.20, false), "", "%s stands free, selling: %s" % [who, selling])
			for other: String in all:
				if other > who:
					check(at.distance_to(room.place_of(other).origin) > 0.55, "%s and %s have room, selling: %s" % [who, other, selling])
	room.free()


## From where the player comes in, with everybody there and the door open: some place on the floor is near enough to each thing, and
## one can walk to it.
func test_everything_can_be_reached() -> void:
	var room: AuctionRoom = _room()
	room.set_door(true)
	for selling: bool in [false, true]:
		room.set_selling(selling)
		var start: Vector3 = (room.get_node("Start") as Node3D).position
		var first := Vector2i(roundi(start.x / STEP), roundi(start.z / STEP))
		var been: Dictionary[Vector2i, bool] = {first: true}
		var next: Array[Vector2i] = [first]
		while not next.is_empty():
			var here: Vector2i = next.pop_back()
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
				var to: Vector2i = here + way
				if not been.has(to):
					been[to] = _met(room, Vector2(to) * STEP, BODY, true) == ""
					if been[to]:
						next.append(to)
		for spot: String in SPOTS:
			var thing := room.get_node(spot) as Interactable
			var at: Transform3D = _where(room, thing)
			var found: bool = false
			for cell: Vector2i in been:
				if not been[cell]:
					continue
				var feet := Vector3(cell.x * STEP, 0, cell.y * STEP)
				var eyes: Vector3 = feet + Vector3(0, room.floor_at(feet) + EYES, 0)
				if eyes.distance_to(at.origin) < thing.reach - 0.10 and (not thing.faces_out or at.basis.z.dot(eyes - at.origin) > 0.35):
					found = true
					break
			check(found, "One can walk to %s, selling: %s" % [spot, selling])
	room.free()


## The solid thing a round body meets here, or "".
func _met(room: AuctionRoom, at: Vector2, body: float, with_people: bool) -> String:
	for node: Node in room.get_node("Solid").get_children():
		var solid := node as CollisionShape3D
		var who: bool = str(solid.name).begins_with("Body")
		if ["Floor", "YardGround", "Step"].has(str(solid.name)) or (who and not with_people):
			continue
		if who:
			if Vector2(solid.position.x, solid.position.z).distance_to(at) < body + (solid.shape as CylinderShape3D).radius:
				return str(solid.name)
			continue
		var size: Vector3 = (solid.shape as BoxShape3D).size
		var near: Vector3 = solid.transform.affine_inverse() * Vector3(at.x, solid.position.y, at.y)
		if Vector2(maxf(absf(near.x) - size.x * 0.5, 0.0), maxf(absf(near.z) - size.z * 0.5, 0.0)).length() < body:
			return str(solid.name)
	return ""


func test_the_window_draws_no_shadow_of_people() -> void:
	var room: AuctionRoom = _room()
	var person := Node3D.new()
	var body := MeshInstance3D.new()
	var hat := MeshInstance3D.new()
	hat.layers = 1 | (1 << 17)
	person.add_child(body)
	body.add_child(hat)
	room.add_child(person)
	room.let_in(person)
	var day := room.get_node("Lights/Daylight") as Light3D
	check((day.shadow_caster_mask & body.layers) == 0, "The window leaves out who stands here")
	check((day.light_cull_mask & body.layers) != 0, "And still lights them")
	check((hat.layers & (1 << 17)) != 0 and (hat.layers & 1) == 0, "A layer for their own lamp is kept")
	check((day.shadow_caster_mask & OwnShadow.LAYER) == 0, "Nor does it draw the player")
	check((day.shadow_caster_mask & 1) != 0, "It draws the shadows of things")
	check(((room.get_node("Lights/TubeD") as Light3D).shadow_caster_mask & AuctionRoom.PEOPLE_LAYER) != 0, "The tubes draw people")
	room.free()


func test_the_bidder_sees_the_auctioneer() -> void:
	var room: AuctionRoom = _room()
	room.set_selling(true, true)
	var from: Vector3 = room.place_of("Bidder").origin
	var to: Vector3 = room.place_of("StandAuctioneer").origin
	var way := Vector2(to.x - from.x, to.z - from.z)
	for who: String in AuctionRoom.PEOPLE:
		if who == "StandAuctioneer":
			continue
		var at: Vector3 = room.place_of(who).origin
		var there := Vector2(at.x - from.x, at.z - from.z)
		var along: float = there.dot(way.normalized())
		if along > 0.0 and along < way.length():
			check(absf(there.cross(way.normalized())) > 0.40, "%s does not stand in front of the auctioneer" % who)
	room.free()
