extends "res://tests/play_through.gd"
## Looks at the first evening and the way online on the screen: what the marks, the note and
## the arrows say at the places where somebody was led wrong.
##   godot --path . --script res://tests/walk_online.gd -- <folder for screenshots> 1920x1080


func _run() -> void:
	shot_number = 1
	await wait(1.5)
	player = game.get_node("Player") as Player
	await press(sheet("_paper_sheet"), "Turn the light on")
	for which: String in ["jocke", "step", "marks"]:
		await read_look(which)
	var his: Node3D = (game.get("_monitors") as Dictionary)["pc2"] as Node3D
	await look(his.global_position + Vector3(0.1, 0, 0.9), (his as MonitorScreen).centre())
	check("his screen says whose it is", prompt() == GarageGame.HIS_PC, prompt())
	await snap("his_pc")
	var h: GameHost = _host()
	h.submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	h.submit(ConnectCableCommand.new("pc2/eth0", "switch/2"))
	h.submit(SetPcAddressCommand.new("pc1", "10.0.5.2", "255.255.255.0", "10.0.5.1"))
	await wait(1.0)
	await sit("pc1")
	for turn: int in 3:
		if (game.get("_first_look") as FirstLook).is_open:
			await read_look("note", 5.0)
	await set_pc("pc1", "192.168.1.50", "255.255.255.0", "10.0.5.1")
	await wait(0.8)
	check("the old gateway is turned down with what to do", status_text("pc1").contains("Clear the default gateway"), status_text("pc1"))
	await snap("old_gateway")
	await set_pc("pc1", "192.168.1.50", "255.255.255.0", "")
	h.submit(PingCommand.new("pc1", "192.168.1.20"))
	h.submit(ConnectCableCommand.new("router/eth0", "switch/3"))
	h.submit(DisconnectCableCommand.new(int(port("pc2", "eth0")["cable_id"])))
	await wait(0.5)
	await console("pc1", "ping 192.168.1.20")
	await ping_done()
	await wait(0.6)
	var trace: Sheet = sheet("_trace_sheet")
	await screen_press("pc1", "Why? Show the trace")
	await wait(0.8)
	await snap("trace")
	if trace.is_open:
		await press(trace, "Show in the room")
		await wait(1.0)
	if int(game.get("_mode")) == 1:
		await stand()
	await look(player.global_position + Vector3(0, 0, 0.5), ((game.get("_devices") as Dictionary)["pc1"] as Node3D).global_position)
	await snap("tag_in_the_room")

	print("== the way online")
	await _from("foretag")
	await wait(4.0)
	await expect_step("cable_wan", "Run a cable")
	await snap("cable_wan")
	h = _host()
	h.submit(ConnectCableCommand.new("fibre/lan", "router5/wan"))
	h.submit(ConnectCableCommand.new("router5/lan1", "switch/24"))
	h.submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	h.submit(ConnectCableCommand.new("pc2/eth0", "switch/2"))
	h.submit(SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1"))
	await wait(0.6)
	check("the inside address", step() == "router_inside", step())
	await use_router5()
	await snap("inside")
	h.submit(SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"))
	await wait(0.8)
	var sheet5: Sheet = sheet("_router5_sheet")
	check("the internet side", step() == "router_internet", step())
	await snap("internet_choice")
	((sheet5.get("_fixed")) as CheckBox).button_pressed = true
	await wait(0.4)
	await snap("internet_numbers")
	h.submit(SetInternetCommand.new("router5", "fixed", "203.0.113.58", "255.255.255.0", "203.0.113.1"))
	await wait(0.4)
	h.submit(PingCommand.new("pc1", "203.0.113.1"))
	await wait(0.8)
	check("NAT off", step() == "nat_off", step())
	await snap("nat_off")
	((sheet5.get("_nat")) as CheckBox).button_pressed = false
	await wait(0.8)
	await snap("nat_is_off")
	check("the card does not ask for the switch again", not _card().contains("NAT off") and _card().contains("Close this first"), _card())
	await esc_closes("_router5_sheet")
	h.submit(PingCommand.new("pc1", "203.0.113.1"))
	h.submit(SetNatCommand.new("router5", true))
	h.submit(PingCommand.new("pc1", "198.51.100.10"))
	h.submit(NoteSeenCommand.new("ping_out"))
	h.submit(PingCommand.new("pc1", "stadsnat.example"))
	h.submit(SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1", "198.51.100.53"))
	h.submit(PingCommand.new("pc1", "stadsnat.example"))
	await wait(0.8)
	check("the answer to Micke", step() == "online_done", step())
	await sit("pc1")
	await wait(4.0)
	await snap("answer_micke")
	print("WALK_ONLINE passed=%d failed=%d" % [passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


## The game again, from the evening the new router has been unpacked.
func _from(plan: String) -> void:
	await stop_game()
	var help: RefCounted = (load("res://tests/test_online_orders.gd") as GDScript).new()
	check("the garage before this part can be saved", SaveFile.write((help.call("_ready_for", plan, true) as GameHost).to_save(), SAVE))
	await start_game()


func _card() -> String:
	return str((game.get("_hud") as Node).get("_card_where").text)
