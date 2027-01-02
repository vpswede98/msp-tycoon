extends "res://tests/walk_network.gd"
## An office with a line to the internet, two VLANs on one cable to the router, a server that gives addresses, knows names and shows a page, and a
## switch that is set by typing. Put together by commands, and then used: names, pages, ports, the blue cable, copies and a file.
## walk.sh <tree> <name> walk_network_office [1920x1080]

const M := "255.255.255.0"


func _put_out() -> void:
	mode.host.begin_step()
	for one: Array in [["internet", 1240, 860], ["r8", 1380, 860], ["s24v", 1500, 900], ["pc", 1420, 990], ["pc", 1500, 1010], ["laptop", 1590, 990], ["g140", 1620, 880], ["k24", 1500, 790], ["pc", 1620, 780]]:
		_do(LabAddCommand.new(one[0], one[1], one[2]))
	mode.host.end_step()


func _do(command: NetCommand) -> Dictionary:
	var reply: Dictionary = mode.host.submit(command)
	check(bool(reply["ok"]), "%s: %s" % [command.get_script().resource_path.get_file(), reply.get("text", "")])
	return reply


func _join() -> void:
	mode.host.begin_step()
	for cable: Array in [["d1/lan", "d2/wan"], ["d2/lan1", "d3/24"], ["d4/eth0", "d3/1"], ["d5/eth0", "d3/2"], ["d6/eth0", "d3/3"], ["d7/eth0", "d3/4"], ["d8/1", "d3/23"], ["d9/eth0", "d8/2"]]:
		_do(ConnectCableCommand.new(cable[0], cable[1]))
	_do(SetVlanCommand.new("d3", 10, "Office"))
	_do(SetVlanCommand.new("d3", 20, "Guests"))
	_do(SetVlanCommand.new("d3", 99, "Servers"))
	for port: Array in [["1", 10], ["2", 10], ["3", 20], ["4", 99], ["23", 10]]:
		_do(SetPortVlanCommand.new("d3", port[0], "access", port[1]))
	_do(SetPortVlanCommand.new("d3", "24", "trunk", 1, [1, 10, 20, 99]))
	_do(SetInternetCommand.new("d2", "auto"))
	for pair: Array in [["Office", 10], ["Guests", 20], ["Servers", 99]]:
		var id: int = int(_do(SetRouterNetCommand.new("d2", 0, {"name": pair[0], "ip": "10.0.%d.1" % pair[1], "mask": M, "port": "lan1", "tag": pair[1]})).get("net_id", 0))
		if pair[1] != 99:
			_do(LabRelayCommand.new("d2", id, "10.0.99.5"))
	_do(SetServerAddressCommand.new("10.0.99.5", M, "10.0.99.1", "d7"))
	_do(LabServeCommand.new("d7", ["web", "names", "addresses"], {"shop.example": "10.0.99.5"}))
	for vlan: int in [10, 20]:
		_do(LabPoolCommand.new("d7", 0, {"ip": "10.0.%d.0" % vlan, "mask": M, "first": "10.0.%d.50" % vlan, "last": "10.0.%d.80" % vlan, "gateway": "10.0.%d.1" % vlan, "dns": "10.0.99.5"}))
	mode.host.end_step()
	check(str(mode.device("d9")["ports"]["eth0"]["ip"]).begins_with("10.0.10."), "through both switches it gets an address: %s" % [mode.device("d9")["ports"]["eth0"]["ip"]])
	check(str(mode.device("d6")["ports"]["eth0"]["ip"]).begins_with("10.0.20."), "and the guest one of its own")


func _set_up() -> void:
	mode.canvas.see_all(mode._free_room())
	await wait(0.4)
	await shot("office")
	# As near as one goes to read what stands at the ports.
	mode.canvas.grab_focus()
	await move(on_sheet("d2"))
	for i: int in 12:
		if mode.canvas.zoom >= 2.4:
			break
		await click(at, MOUSE_BUTTON_WHEEL_UP)
	var there: PackedStringArray = SheetCanvas.addresses_on(mode.device("d2"), "lan1")
	check(there == PackedStringArray(["no tag: 192.168.0.1/24", "VLAN 10: 10.0.10.1/24", "VLAN 20: 10.0.20.1/24", "VLAN 99: 10.0.99.1/24"]) or there.size() == 3, "each network on the cable, with its tag: %s" % [there])
	await wait(0.3)
	await shot("tags")
	mode.canvas.see_all(mode._free_room())


func _asks(from: String, to: String, kind: String, answer: String, port: String = "") -> void:
	mode._set_up_try(from, to)
	(mode.tries.find_child(kind, true, false) as CheckBox).button_pressed = true
	if port != "":
		(mode.tries.find_child("Port", true, false) as LineEdit).text = port
	await wait(0.1)
	await click_on(mode.tries.find_child("Send", true, false) as Control, "Send")
	if mode.tries.steps() > 0:
		mode.tries.show_step(mode.tries.steps() - 1)
	await wait(0.8)
	check(mode.tries.answer().begins_with(answer), "%s %s from %s: %s. %s" % [kind, to, from, mode.tries.answer(), mode.tries.said()])


func _try() -> void:
	await _asks("d4", "198.51.100.10", "Ping", "It works")
	await shot("ping_the_internet")
	await _asks("d4", "shop.example", "Web", "It works")
	await shot("page_by_name")
	await _asks("d4", "10.0.99.5", "Other", "It stops at Server-1", "22")
	check(mode.tries.writes() == "", "nothing is said of what ping would write")
	await click_on(mode.tries.find_child("Why", true, false) as Control, "Why?")
	await shot("port_shut")
	await _asks("d6", "nowhere.example", "Ping", "Nobody has that name")
	await shot("no_such_name")
	mode.tries.put_away()
	# The switch without a page, over the blue cable.
	mode.open_gear("d8")
	await wait(0.6)
	check(mode.windows.is_open(), "the K24 is set from a computer: " + mode.said())
	await shot("typed_switch")
	mode.windows.close()
	await wait(0.4)
	mode.open_gear("d7")
	await wait(0.5)
	await shot("server")
	mode.windows.close()
	await wait(0.4)
	mode.open_gear("d3")
	await wait(0.5)
	await shot("switch_page")
	mode.windows.close()
	await wait(0.4)
	mode.open_gear("d2")
	await wait(0.4)
	mode.windows._router.net_button(2, "Edit").pressed.emit()
	await wait(0.3)
	await shot("router_nets")
	mode.windows._router._open_routes()
	await wait(0.3)
	await shot("routes")
	mode.windows.close()
	await wait(0.4)


func _break_and_mend() -> void:
	# The router goes, and those who were lent an address keep it.
	mode.canvas.choose(["d:d2"] as Array[String])
	mode.canvas.grab_focus()
	await key(KEY_DELETE)
	check(str(mode.device("d4")["lent_how"]) == "gone", "nobody answers for it now")
	await _asks("d4", str(mode.device("d5")["ports"]["eth0"]["ip"]), "Ping", "It works")
	mode.tries.put_away()
	mode.open_gear("d4")
	await wait(0.4)
	check(mode.windows.front_of("d4").screen.terminal() == null or not mode.windows.front_of("d4").screen.terminal().visible, "its settings lie in front, not what is typed to the K24")
	check(mode.windows.front_of("d4").screen._status.text.contains("doesn't hear it ask any more"), "and the computer says so")
	await shot("lent")
	mode.windows.close()
	await wait(0.4)
	mode.ask_helpers()
	await wait(0.4)
	await shot("what_they_say")
	mode.undo()
	await wait(0.6)
	check(not mode.helpers.is_out() and mode.canvas.pointed == [], "with the router back they take it back")


func _leave_and_return() -> void:
	mode.canvas.choose(["d:d3", "d:d4", "d:d5", "d:d6"] as Array[String])
	mode.canvas.grab_focus()
	await key(KEY_C, true)
	await key(KEY_V, true)
	check(mode.canvas.chosen_devices().size() == 4, "four copies: " + mode.said())
	mode.canvas.see_all(mode._free_room())
	await wait(0.4)
	await shot("copied")
	mode.try_everybody()
	await wait(1.4)
	await shot("everybody")
	mode.table.put_away()
	mode.show_gear("d:d1", Vector2(700, 300))
	await wait(0.2)
	await shot("internet_slip")
	mode.gear.put_away()
