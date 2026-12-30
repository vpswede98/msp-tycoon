extends "res://tests/walk_care_lamp.gd"
## Plays the evening the new server comes, with mouse and keyboard, and looks at what two people who only saw the screen could not find.
##
##   godot --path . --script res://tests/walk_second_server.gd -- <folder for pictures> 1920x1080 second
##
## second   the box by the door, the way to its place with the place in sight, the two ports in its back, and a cable in each
## door     the card on the office door in the evening, from the desk and on the way out
## waits    the same evening with invoices waiting: the card says where the server stands and that it can wait

const PLACE := "server2"


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
	await wait(0.3)
	await stop_game()
	var story: RefCounted = (load("res://tests/case_care_c3.gd") as GDScript).new()
	var h: GameHost = story.call("at", "lamp") as GameHost
	if mode != "door":
		story.call("finish_lamp", h)
		story.call("go", h, "garage")
		if mode == "second":
			for one: Dictionary in (h.get_state()["firm"]["care"]["due"] as Array).duplicate():
				h.submit(InvoiceCareCommand.new(str(one["kind"])))
		var ordered: Dictionary = h.submit(OrderItemCommand.new("g240"))
		check("it is ordered", bool(ordered["ok"]), str(ordered))
		for _day: int in 6:
			if str(h._sim.firm.order_info(int(ordered.get("order_id", -1))).get("state", "")) == "arrived":
				break
			h.submit(EndDayCommand.new(h._sim.firm.day + 1))
	else:
		story.call("go", h, "office")
	print("        starts on ", h.get_state()["firm"]["date"]["text"], ", step ", Guide.step(h.get_state()))
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.0)
	if mode != "door":
		await _read_all()
	await call("_" + mode)
	print("WALK_SECOND_SERVER %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


## What has come in the mail is opened first, through the host: the evening is about something else.
func _read_all() -> void:
	var h: GameHost = game.get("_host") as GameHost
	var letters: Dictionary = OutWork.read_file("res://data/letters.json")
	for mail: Dictionary in FirmMail.mails(state(), letters, {}) + SiteMail.mails(state()):
		if bool(mail["unread"]):
			h.submit(NoteSeenCommand.new("mail_" + str(mail["id"])))
	await wait(0.6)


func _in_view(at: Vector3) -> bool:
	var camera: Camera3D = player.camera()
	return not camera.is_position_behind(at) and root.get_visible_rect().has_point(camera.unproject_position(at))


func _the_box() -> Interactable:
	return (game.find_child("ServerBox", true, false) as Node3D).get_node("PickUp") as Interactable


func server2() -> Server2View:
	return (game.get("_devices") as Dictionary)[PLACE] as Server2View


# ---------------------------------------------------------------------------

func _second() -> void:
	await now_at("lamp_server")
	check("the tag has no number", mark_texts() == PackedStringArray(["pick this up"]), str(mark_texts()))
	check("nobody carries it to the bench", not card_text().contains("bench"), card_text())
	var spot: Interactable = _the_box()
	await look(spot.global_position + Vector3(-0.3, 0, -1.0), spot.global_position)
	await wait(0.4)
	await snap("by_the_door")
	await click_world()
	await wait(0.6)
	check("it is in the arms", game.get("_carry") != null)
	# From where the player stands with it, in the middle of the floor, on the way.
	var place: Interactable = (game.get("_place_spots") as Dictionary)[PLACE]
	check("one tag, without a number", mark_texts() == PackedStringArray(["put it down here"]), str(mark_texts()))
	for one: Array in [["across", Vector3(1.45, 0, 0.55)], ["near", Vector3(0.95, 0, 0.15)]]:
		var from: Vector3 = place.global_position + one[1]
		await look(from, place.global_position + Vector3(0, 0.35, 0))
		await wait(0.8)
		check("%s: the place on the floor is in sight" % one[0], _in_view(place.global_position))
		# Right in front of it the load is over it, as it is over the feet of whoever carries it. There the prompt says that this is the place.
		check("%s: and not behind what is carried, or the prompt says so" % one[0], prompt() == "Put the server down here" if one[0] == "near" else not _is_behind_the_load(place.global_position), prompt())
		await snap("carried_" + str(one[0]))
	await look(place.global_position + Vector3(1.5, 0, 1.0), (game.get("_monitors") as Dictionary)["pc1"].global_position)
	await wait(0.6)
	check("the prompt is about a server", not prompt().contains("box"), prompt())
	await snap("carried_prompt")
	await look(place.global_position + Vector3(0.95, 0, 0.15), place.global_position)
	await wait(0.4)
	await click_world()
	await wait(1.5)
	check("it stands there", game.get("_carry") == null and bool(device(PLACE).get("present", false)))
	await _its_floor()
	await _its_back()


func _waits() -> void:
	check("the step is what came today", step() == "box_here", step())
	check("the card says where it goes", card_text().contains("yellow tag on the floor") and not card_text().contains("bench"), card_text())
	check("the tag has no number", mark_texts() == PackedStringArray(["what you ordered"]), str(mark_texts()))
	var spot: Interactable = _the_box()
	await look(spot.global_position + Vector3(-0.3, 0, -1.0), spot.global_position)
	await wait(0.5)
	await snap("it_can_wait")


## The load is drawn between the eyes and that place.
func _is_behind_the_load(at: Vector3) -> bool:
	var load: Node3D = game.get("_carry") as Node3D
	var eye: Vector3 = player.camera().global_position
	for part: Node in load.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		var is_drawn: bool = mesh.is_visible_in_tree() and mesh.mesh != null and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if is_drawn and not InArms.of(load).is_ancestor_of(mesh):
			var into: Transform3D = mesh.global_transform.affine_inverse()
			if mesh.get_aabb().intersects_segment(into * eye, into * at) != null:
				print("        in the way: ", mesh.get_path())
				return true
	return false


func _its_floor() -> void:
	var server: Server2View = server2()
	var front: Vector3 = server.global_transform * Vector3(0.1, 0, 1.15)
	await look(front, server.global_transform * Vector3(0, -0.02, 0.66))
	await wait(0.3)
	check("the floor in front of it is nothing", not prompt().contains("G240"), prompt())
	await snap("the_floor")
	await look(front, server.global_transform * Vector3(0, 0.25, 0.30))
	await wait(0.3)
	check("its front is the server", prompt().contains("G240"), prompt())


## From behind, as somebody comes there who has read the card and no more: the dot is somewhere on the back, and not on a socket.
func _its_back() -> void:
	await now_at("lamp_server")
	check("the tag says where they are", mark_texts() == PackedStringArray(["port 1 and port 2, at the back"]), str(mark_texts()))
	var server: Server2View = server2()
	await look(server.global_transform * Vector3(1.0, 0, 1.0), server.global_transform * Vector3(0, 0.30, 0))
	await wait(0.6)
	await snap("tag_from_the_front")
	var behind: Vector3 = server.global_transform * Vector3(0.25, 0, -0.80)
	for low: bool in [false, true]:
		if low:
			await tap(KEY_C)
			await wait(0.8)
		for one: Array in [["low", Vector3(0.04, 0.10, -0.30)], ["middle", Vector3(0.0, 0.25, -0.30)], ["high", Vector3(-0.03, 0.38, -0.30)]]:
			await look(behind, server.global_transform * (one[1] as Vector3))
			await wait(0.3)
			var what: String = "%s, %s on the back" % ["crouching" if low else "standing", one[0]]
			check(what + " says which port a click takes", prompt().contains("port 1") or prompt().contains("port 2"), prompt())
			check(what + " says where they are", _under_the_prompt().contains("side by side"), _under_the_prompt())
			await snap("back_%s_%s" % ["crouch" if low else "stand", one[0]])
	await tap(KEY_C)
	await wait(0.8)
	await look(behind, server.global_transform * Vector3(0.0, 0.25, -0.30))
	await wait(0.3)
	var picked: String = (game.call("_look_target") as Interactable).target
	await click_world()
	await wait(0.6)
	check("a click on the back is a cable in that port", str(game.get("_held_fixed_port")) == picked, "%s, %s" % [game.get("_held_fixed_port"), picked])
	await snap("cable_in_the_hand")
	var free: String = ""
	for name_of: String in (state()["devices"]["switch"]["ports"] as Dictionary):
		if int(port("switch", name_of).get("cable_id", -1)) == -1 and free == "":
			free = "switch/" + name_of
	await look_at_port(free, 0.6)
	await wait(0.3)
	await click_world()
	await wait(1.0)
	check("and it goes in the switch", bool(port(PLACE, picked.get_slice("/", 1))["link"]) or int(port(PLACE, picked.get_slice("/", 1)).get("cable_id", -1)) != -1)
	await look(behind, server.global_transform * Vector3(0.0, 0.25, -0.30))
	await wait(0.4)
	await snap("one_cable_in")
	check("then the back means the other port", (game.call("_look_target") as Interactable).target != picked, (game.call("_look_target") as Interactable).target)


func _under_the_prompt() -> String:
	var hud: Hud = game.get("_hud") as Hud
	for label: Node in (hud.get("_tag") as Control).find_children("*", "Label", true, false):
		if (label as Label).is_visible_in_tree() and label != hud.get("_tag_label"):
			return (label as Label).text
	return ""


# ---------------------------------------------------------------------------

func _door() -> void:
	var room: OfficeRoom = our_office().room as OfficeRoom
	var card: Node3D = room.get_node("Room/Door").find_child("OpenCard", true, false) as Node3D
	var out: Vector3 = Vector3(room.get_node("Room/Door").global_position.x, 0, room.get_node("Room/Door").global_position.z)
	var inside: Vector3 = (Vector3(0, 0, 0) - out).normalized()
	for far: float in [1.1, 2.4]:
		await look(out + inside * far, card.global_position)
		await wait(0.8)
		check("the card is in the pane", card.is_visible_in_tree() and _in_view(card.global_position))
		await snap("door_%d" % int(far * 10))
	(room as OfficeRoom).set_open(true)
	await look(out + inside * 1.1, card.global_position)
	await wait(0.4)
	await snap("door_open")
