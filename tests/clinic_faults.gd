extends "res://tests/walk_clinic.gd"
## Pictures of the room as the player sees it: -- <folder> <size> look <save made at the clinic>

func _run() -> void:
	OutWork.forced = 1
	await wait(0.2)
	await stop_game()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var host := GameHost.new(7)
	host.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(args[3])) as Dictionary))
	# A save from before the wireless box was wired to the wall gets the two cables it lacks.
	for pair: Array in [["k_switch/10", "k_panel/c4"], ["k_panel/r4", "k_air/wan"]]:
		host.submit(ConnectCableCommand.new(pair[0], pair[1]))
	SaveFile.write(host.to_save(), SAVE)
	await start_game()
	await until(func() -> bool: return places().at == "clinic" and play() != null, 15.0)
	await wait(2.0)
	player = game.get_node("Player") as Player
	print("cables ", (game.get("_state") as Dictionary)["cables"].map(func(c: Dictionary) -> String: return c["a"] + "-" + c["b"]))
	var w4: Vector3 = (play().get("_devices") as Dictionary)["k_air"].global_position
	await look(Vector3(-1.15, 0, 0.55), w4)
	await snap("w4_behind_desk")
	await look(Vector3(-1.45, 0, 0.45), w4)
	await snap("w4_close")
	await look(Vector3(-0.6, 0, 0.5), Vector3(-1.5, 0.7, 0.9))
	await snap("w4_run")
	await look(Vector3(-0.85, 0, 0.55), Vector3(-1.75, 0.6, 0.4))
	await snap("w4_wall")
	await look(Vector3(-1.0, 0, 0.45), Vector3(-1.63, 0.35, 0.1))
	await snap("w4_socket4")
	play().room.call("set_door", "cupboard", true, true)
	await wait(1.6)
	await look(Vector3(1.38, 0, -2.36), Vector3(1.25, 1.5, -3.3))
	await snap("cupboard_c4")
	await look(Vector3(-0.62, 0, 2.72), w4)
	await snap("w4_from_counter")
	await look(Vector3(-1.05, 0, 0.45), Vector3(-1.3, 0.1, 1.2))
	await snap("w4_under")
	if not bool((game.get("_state") as Dictionary)["firm"]["clinic"]["door_open"]):
		for eye: Array in [["passage", Vector3(1.55, 0, -1.45)], ["reception", Vector3(1.35, 0, 0.6)], ["inside", Vector3(0.15, 0, -2.45)]]:
			play().room.call("set_door", "treatment", false, true)
			await look(eye[1] as Vector3, Vector3(0.1, 1.1, -1.2))
			play().room.call("set_door", "treatment", true)   # only the leaf: the state still says shut
			await wait(0.45)
			await snap("eva_%s_moving" % eye[0])
			await wait(1.0)
			await snap("eva_%s_open" % eye[0])
	for id: String in ["k_air", "k_xray", "k_rec", "k_treat", "k_card"]:
		for node: Node in (play().get("_devices") as Dictionary)[id].find_children("Port_*", "", true, false):
			print(id, " ", node.name, " ", (node as Node3D).global_position, " out ", (node as Node3D).global_basis.z)
	await _xray()
	await stop_game()
	quit()


## The X-ray computer's cable is gone: a new one, begun at the computer, into the wall.
func _xray() -> void:
	if (game.get("_state") as Dictionary)["cables"].any(func(c: Dictionary) -> bool: return str(c).contains("k_xray")):
		return
	var spots: Dictionary[String, Vector3] = {}
	for node: Node in get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.target in ["k_panel/r2", "k_xray/eth0"] and not str(item.name).begins_with("Port_eth0"):
			spots[item.target] = item.global_position
	for id: String in ["k_xray/eth0", "k_panel/r2"]:
		await look(Vector3(-1.35, 0, -2.6), spots[id])
		print(id, " -> ", prompt())
		await snap("xray_" + id.get_slice("/", 1))
		await click_world()
		await wait(0.4)
	print("back: ", (game.get("_state") as Dictionary)["cables"].any(func(c: Dictionary) -> bool: return c["a"] == "k_xray/eth0" and c["b"] == "k_panel/r2"))
	await look(Vector3(-1.35, 0, -2.6), Vector3(-2.1, 0.3, -2.3))
	await snap("xray_back")
