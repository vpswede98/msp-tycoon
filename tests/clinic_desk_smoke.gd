extends SceneTree
## Birgitta's desk, and the two computers in the treatment room: her computer answers from everywhere it is seen, and takes no click from anything else there.
## No game and no save, only the room.
##   godot --headless --audio-driver Dummy --path . --script res://tests/clinic_desk_smoke.gd

const BESIDE := Vector3(-0.06, 1.62, 1.58)
## Where somebody can stand by it: beside the end of the counter, behind it, and where the customers are.
const EYES: Array[Vector3] = [BESIDE, Vector3(-0.06, 0.95, 1.58), Vector3(-0.10, 1.62, 1.05), Vector3(-0.42, 1.62, 0.70), Vector3(-0.85, 1.62, 0.55),
	Vector3(-0.85, 0.95, 0.60), Vector3(-0.20, 1.62, 2.25), Vector3(-0.80, 1.62, 2.35), Vector3(-1.40, 1.62, 2.35), Vector3(-1.90, 1.62, 2.35), Vector3(-1.40, 0.95, 2.35)]


var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await test_the_computer_answers_from_beside_the_desk()
	await test_nothing_else_on_the_desk_is_harder_to_hit()
	await test_the_computers_in_the_treatment_room()
	await test_the_screen_is_not_the_socket_behind_it()
	print("CLINIC_DESK failed=%d" % _failed)
	quit(1 if _failed > 0 else 0)


func check(right: bool, what: String) -> void:
	print(("ok    " if right else "FAIL  ") + what)
	_failed += 0 if right else 1


func _open() -> Node3D:
	var room := (load("res://game/places/clinic.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await process_frame
	return room


func _spots(room: Node3D) -> Array[Interactable]:
	var out: Array[Interactable] = []
	for node: Node in room.find_children("*", "Node3D", true, false):
		if node is Interactable:
			out.append(node as Interactable)
	return out


func _meant(spots: Array[Interactable], eye: Vector3, way: Vector3) -> Interactable:
	var best: Interactable = null
	var least: float = INF
	for spot: Interactable in spots:
		var score: float = spot.pick_score(eye, way)
		if score >= 0.0 and score < least:
			least = score
			best = spot
	return best


func _aims() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for x: int in 38:
		for z: int in 17:
			for y: float in [0.05, 0.40, 0.73, 0.85, 1.00, 1.15]:
				out.append(Vector3(-2.25 + x * 0.05, y, 1.15 + z * 0.05))
	return out


func test_the_computer_answers_from_beside_the_desk() -> void:
	var room: Node3D = await _open()
	ClinicPlay.computer_answers(room)
	var spots: Array[Interactable] = _spots(room)
	var screen: Node3D = room.get_node("Reception/RecMonitor") as Node3D
	var hit: int = 0
	for i: int in 25:
		var at: Vector3 = screen.global_transform * Vector3(-0.16 + 0.08 * (i % 5), 0.16 + 0.055 * (i / 5), 0.0)
		var meant: Interactable = _meant(spots, BESIDE, BESIDE.direction_to(at))
		if meant != null and meant.kind == "pc" and meant.target == "k_rec":
			hit += 1
	check(hit >= 20, "From beside the desk the screen's casing means the computer: %d of 25" % hit)
	var low: Vector3 = Vector3(-1.40, 0.80, 1.60)
	var customer := Vector3(-1.40, 0.95, 2.45)
	check(_meant(spots, customer, customer.direction_to(low)) == null, "And not through the front of the counter")
	room.free()


func test_nothing_else_on_the_desk_is_harder_to_hit() -> void:
	var room: Node3D = await _open()
	var spots: Array[Interactable] = _spots(room)
	var before: Array[Interactable] = []
	var aims: Array[Vector3] = _aims()
	# And everything on it from right in front, its sockets too.
	var eyes: Array[Vector3] = EYES.duplicate()
	for spot: Interactable in spots:
		if room.get_node("Reception").is_ancestor_of(spot):
			aims.append(spot.global_position)
			eyes.append(spot.global_transform * Vector3(0.02, 0.10, 0.55))
	for eye: Vector3 in eyes:
		for at: Vector3 in aims:
			before.append(_meant(spots, eye, eye.direction_to(at)))
	ClinicPlay.computer_answers(room)
	var i: int = 0
	var taken: int = 0
	var more: int = 0
	var held: Dictionary[String, int] = {}
	for eye: Vector3 in eyes:
		for at: Vector3 in aims:
			var now: Interactable = _meant(spots, eye, eye.direction_to(at))
			if before[i] != null:
				held[before[i].kind + " " + before[i].target] = 1
				taken += 1 if now != before[i] else 0
			elif now != null:
				more += 1
			i += 1
	for thing: String in ["card k_card", "paper notebook", "look k_desk", "port k_card/eth0", "port k_rec/eth0"]:
		check(held.has(thing), "The desk was searched well enough to find %s" % thing)
	check(taken == 0, "Of %d looks that meant something before, %d mean something else now" % [before.size() - before.count(null), taken])
	check(more > 100, "And the computer answers in more places: %d" % more)
	room.free()


## The case of each computer in there means that computer, and everything that meant something before still does: the plugs at its back, the address on
## the X-ray computer and the power buttons of the night.
func test_the_computers_in_the_treatment_room() -> void:
	var room: Node3D = await _open()
	var spots: Array[Interactable] = _spots(room)
	for id: String in ["k_treat", "k_xray"]:
		var view: DeviceView = room.get_node(str(ClinicPlay.COMPUTERS[id][1][2])) as DeviceView
		var box: AABB = view.case_box()
		# As ClinicPlay and LampsPlay put them there.
		var edge := Interactable.new()
		edge.kind = "port"
		edge.target = id + "/eth0"
		edge.radius = ClinicPlay.BACK_EDGE_ROUND
		edge.reach = 2.1
		edge.priority = 0
		edge.faces_out = true
		view.add_child(edge)
		edge.transform = ClinicPlay.back_edge(ClinicPlay.ROUND_THE_SIDE[id])
		var half: float = (ClinicPlay.PLUGS_HIGH.y - ClinicPlay.PLUGS_HIGH.x) * 0.5
		edge.along = PackedVector3Array([Vector3(0, -half, 0), Vector3(0, half, 0)])
		var power := Interactable.new()
		power.kind = "pc_power"
		power.target = id
		power.radius = 0.06
		power.reach = 2.1
		power.priority = 0
		view.add_child(power)
		power.position = Vector3(box.get_center().x, box.end.y - 0.05, box.end.z)
		spots.append_array([edge, power])
	(room.get_node("Treatment/TreatMonitor/UseScreen") as Interactable).reach = ClinicPlay.TREATMENT_REACH
	var aims: Array[Vector3] = []
	var eyes: Array[Vector3] = [Vector3(0.10, 1.62, -2.75), Vector3(0.10, 1.62, -2.10), Vector3(0.35, 1.62, -1.80), Vector3(-0.30, 1.62, -2.60), Vector3(-1.10, 1.62, -2.70), Vector3(-1.20, 1.20, -2.40)]
	for id: String in ["k_treat", "k_xray"]:
		var view: DeviceView = room.get_node(str(ClinicPlay.COMPUTERS[id][1][2])) as DeviceView
		var box: AABB = view.case_box().grow(0.06)
		for x: int in 6:
			for y: int in 8:
				for z: int in 8:
					aims.append(view.global_transform * (box.position + box.size * Vector3(x / 5.0, y / 7.0, z / 7.0)))
	for spot: Interactable in spots:
		if room.get_node("Treatment").is_ancestor_of(spot):
			aims.append(spot.global_position)
	var before: Array[Interactable] = []
	for eye: Vector3 in eyes:
		for at: Vector3 in aims:
			before.append(_meant(spots, eye, eye.direction_to(at)))
	ClinicPlay.computer_answers(room)
	var i: int = 0
	var taken: int = 0
	var more: Dictionary[String, int] = {"k_treat": 0, "k_xray": 0}
	var held: Dictionary[String, int] = {}
	for eye: Vector3 in eyes:
		for at: Vector3 in aims:
			var now: Interactable = _meant(spots, eye, eye.direction_to(at))
			if before[i] != null:
				held[before[i].kind + " " + before[i].target] = 1
				taken += 1 if now != before[i] else 0
			elif now != null and now.kind == "pc" and more.has(now.target):
				more[now.target] += 1
			i += 1
	for thing: String in ["port k_treat/eth0", "pc_power k_treat", "look k_xray", "pc_power k_xray"]:
		check(held.has(thing), "The treatment room was searched well enough to find %s" % thing)
	check(taken == 0, "Of %d looks that meant something before, %d mean something else now" % [before.size() - before.count(null), taken])
	for id: String in more:
		check(more[id] > 20, "And the case of %s answers: %d" % [id, more[id]])
	room.free()


## With a cable in the hand a look at the screen or the keyboard offered the socket on the back of the computer behind them. GarageGame asks
## stands_before() first. The plugs at the back are still met from where they are seen.
func test_the_screen_is_not_the_socket_behind_it() -> void:
	var room: Node3D = await _open()
	ClinicPlay.computer_answers(room)
	var screen: Interactable = room.get_node("Reception/RecMonitor/UseScreen") as Interactable
	var tower: DeviceView = room.get_node("Reception/RecPc") as DeviceView
	check(screen.has_part(tower), "The computer belongs to its screen")
	var case_middle: Vector3 = tower.global_transform * tower.case_box().get_center()
	for path: String in ["Reception/RecMonitor", "Reception/RecKeyboard"]:
		var at: Vector3 = (room.get_node(path) as Node3D).global_position + Vector3(0, 0.25 if path.ends_with("Monitor") else 0.01, 0)
		for eye: Vector3 in [BESIDE, Vector3(-0.42, 1.62, 0.70), Vector3(-0.20, 1.62, 2.25)] as Array[Vector3]:
			check(screen.stands_before(tower, eye, eye.direction_to(at), 9.0), "%s from %s is met before the computer" % [path, eye])
	var customer := Vector3(-1.40, 0.95, 2.45)
	check(screen.stands_before(tower, customer, customer.direction_to(Vector3(-1.90, 0.80, 1.60)), 9.0), "And so is the front of the counter")
	var plug: Vector3 = tower.global_transform * Vector3(ClinicPlay.BACK_EDGE.x, 0.32, ClinicPlay.BACK_EDGE.y)
	for eye: Vector3 in [BESIDE, Vector3(-0.42, 1.62, 0.70), Vector3(-0.85, 1.62, 0.55)] as Array[Vector3]:
		check(not screen.stands_before(tower, eye, eye.direction_to(plug), eye.distance_to(plug)), "The plugs are free to reach from %s" % eye)
	var side := Vector3(-0.85, 1.62, 0.55)
	check(not screen.stands_before(tower, side, side.direction_to(case_middle), side.distance_to(case_middle) - 0.25), "And so is the side of the case")
	room.free()
