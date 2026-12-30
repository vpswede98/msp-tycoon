extends "res://tests/play_through.gd"
## The first evening by somebody who plugs in the cables in his own order, takes Jocke's address and
## aims below a plug he is asked to pull. Runs without a window:
##   godot --headless --path . --script res://tests/walk_ahead.gd


func shot(_file_name: String) -> void:
	pass


## Without a window the mouse cannot be caught, so the game is given the socket in the middle of the view.
func click_world(_button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var item: Interactable = game.call("_look_target") as Interactable
	check("a socket is in the middle", item != null and item.kind == "port")
	if item != null and item.kind == "port":
		(game.get("_hands") as Hands)._click_port(item.target)
	await process_frame


func _run() -> void:
	await wait(1.5)
	player = game.get_node("Player") as Player
	await press(sheet("_paper_sheet"), "Turn the light on")
	await wait(1.0)
	for which: String in ["jocke", "step", "marks"]:
		await read_look(which)
	await wait(1.0)
	await look_at_port("pc2/eth0")
	await click_world()
	await wait(0.4)
	var hud: Hud = game.get("_hud") as Hud
	check("his cable first is as good", hud.step_text().contains("comes from PC-2") and not hud.step_text().contains("put it away"), hud.step_text())
	check("and its place is marked", mark_texts().has("any free port here"), str(mark_texts()))
	await look_at_port("switch/2")
	await click_world()
	await wait(0.4)
	check("it is in", bool(port("pc2", "eth0")["link"]))
	await until(func() -> bool: return said().contains("ahead of me"), 30.0)
	check("he has seen it", said().contains("ahead of me"), said())
	check("his own PC is still next", step() == "cable_pc1", step())
	await look_at_port("switch/5")
	await click_world()
	await look_at_port("switch/6")
	await wait(0.2)
	check("the tag says that the other end is in the switch", (hud.get("_tag_extra") as Label).text.contains("already in this switch"), (hud.get("_tag_extra") as Label).text)
	await look_at_port("pc1/eth0")
	await click_world()
	await wait(0.4)
	check("from the switch to the PC works as well", step() == "address_pc1", step())
	_host().submit(SetPcAddressCommand.new("pc1", "192.168.1.20", "255.255.255.0"))
	(game.get("_pc") as PcSeat)._sit_down("pc1")
	await wait(1.0)
	await read_look("note", 40.0)
	# He pings when Jocke has finished what he was saying.
	await wait(14.0)
	(game.get("_pc") as PcSeat)._on_pc_ping("192.168.1.20", "pc1")
	check("the ping is his own", str((game.get("_last_ping") as Dictionary).get("code", "")) == "OK")
	await until(func() -> bool: return said().contains("You have my address"), 30.0)
	check("no praise for pinging himself", said().contains("You have my address"), said())
	check("and no job is done", step() == "same_address_pc1", step())
	(game.get("_pc") as PcSeat)._stand_up()
	await wait(1.0)
	await _frame_wins()
	print("WALK_AHEAD  passed=%d failed=%d" % [passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


## Just under a framed plug in the switch sits the next socket. Inside the frame it is still the framed one.
func _frame_wins() -> void:
	game.set("_wanted_ports", PackedStringArray(["switch/2"]))
	var mouth: Transform3D = (game.get("_devices") as Dictionary)["switch"].call("hand", "2")
	await look(mouth.origin + mouth.basis.z.normalized() * 0.6, mouth.origin - mouth.basis.y.normalized() * 0.0095)
	game.set("_wanted_ports", PackedStringArray(["switch/2"]))
	var found: Interactable = game.call("_look_target") as Interactable
	check("low in the frame it is the framed plug", found != null and found.target == "switch/2", str(found.target if found != null else "nothing"))
