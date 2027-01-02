extends "res://tests/screen_test.gd"
## Every control of network mode, used in the running mode: right, wrong, twice in a row, and taken back. Run it in a hidden window:
## walk.sh <tree> <name> network_smoke [1920x1080]

var HOME: String = "user://test_" + (get_script() as Script).resource_path.get_file().get_basename()   ## each its own, since they are played at the same time

var out: String = ""
var passed: int = 0
var failed: int = 0
var mode: NetworkMode
var shots: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else HOME
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	for arg: String in args:
		if arg.contains("x") and arg.get_slice("x", 0).is_valid_int():
			root.size = Vector2i(int(arg.get_slice("x", 0)), int(arg.get_slice("x", 1)))
	NetworkMode.prefs_path = HOME.path_join("mode.cfg")
	LabFile.home = HOME.path_join("sheets")
	LabFile.thrown = HOME.path_join("thrown")
	_empty_folder(HOME)
	DirAccess.make_dir_recursive_absolute(HOME)
	NetworkMode.open(self)
	for i: int in 12:
		await process_frame
	mode = current_scene as NetworkMode
	check(mode != null, "the mode is open")
	if mode == null:
		return finish()
	await _they_say_who_they_are()
	await _empty_sheet()
	await _put_out_and_join()
	await _set_up_and_ping()
	await _undo_copy_remove()
	await _words_and_rings()
	await _servers()
	await _addresses()
	await _switches_with_addresses()
	await _routers_that_talk()
	await _typed_to()
	await _access_lists()
	await _double_cables()
	await _tools()
	await _table_and_helpers()
	await _sheets()
	await _example()
	await _keys()
	finish()


func check(is_right: bool, what: String) -> void:
	if is_right:
		passed += 1
	else:
		failed += 1
		print("FAIL ", what)


func equal(got: Variant, wanted: Variant, what: String) -> void:
	check(got == wanted, "%s: got %s, wanted %s" % [what, got, wanted])


func finish() -> void:
	print("network_smoke passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func wait(seconds: float = 0.12) -> void:
	await create_timer(seconds).timeout


func shot(called: String) -> void:
	await RenderingServer.frame_post_draw
	shots += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out, shots, called])


func press(called: String, inside: Node = null) -> bool:
	var button: Button = (inside if inside != null else mode).find_child(called, true, false) as Button
	if button == null or button.disabled or not button.is_visible_in_tree():
		check(false, "there is a button %s to press" % called)
		return false
	button.pressed.emit()
	await wait()
	return true


func button_of(called: String, inside: Node = null) -> Button:
	return (inside if inside != null else mode).find_child(called, true, false) as Button


func key(code: Key, ctrl: bool = false, shift: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		event.ctrl_pressed = ctrl
		event.shift_pressed = shift
		root.push_input(event)
	await wait(0.05)


func things() -> int:
	return (mode.host.get_state()["lab"]["places"] as Dictionary).size()


func cables() -> int:
	return (mode.host.get_state()["cables"] as Array).size()


static func _empty_folder(path: String) -> void:
	if not path.begins_with("user://test_") or not DirAccess.dir_exists_absolute(path):
		return
	for each: String in DirAccess.get_directories_at(path):
		_empty_folder(path.path_join(each))
		DirAccess.remove_absolute(path.path_join(each))
	for each: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(each))


# ---------------------------------------------------------------------------

## Once, the very first time, and with nothing to close: the sheet can be worked on at once.
func _they_say_who_they_are() -> void:
	check(mode.helpers.said("jocke").contains("Jocke") and mode.helpers.said("zeb").contains("zeb"), "each of them says who he is")
	await shot("meet")
	mode._quiet.button_pressed = true
	mode._quiet.button_pressed = false
	mode.drawer.put_new()
	check(mode.helpers.is_out(), "another sheet does not take them away before they have been read")
	mode._met_for = NetworkMode.MEETING
	mode._take_back_mended()
	check(not mode.helpers.is_out(), "when the work has begun they go by themselves")
	mode._meet_helpers()
	check(not mode.helpers.is_out(), "and they never say it again")


func _empty_sheet() -> void:
	check(mode._empty.visible, "an empty sheet says what to do first")
	check(button_of("Undo").disabled and button_of("Redo").disabled, "there is nothing to take back")
	await key(KEY_DELETE)
	check(mode.said().contains("Click what it is about"), "Delete with nothing chosen says so")
	await key(KEY_V, true)
	await key(KEY_C, true)
	equal(things(), 0, "still empty")
	equal(LabFile.all().size(), 0, "an empty sheet is not saved")
	mode.ask_helpers()
	check(mode.helpers.said("jocke") != "", "Jocke says where to begin")
	mode.helpers.put_away()


func _put_out_and_join() -> void:
	for model: String in ["pc", "s8", "laptop", "s8v", "k24", "s24", "s24v", "r5", "r8", "r40", "g140", "g240", "internet"]:
		var row: Button = mode.shelf.row_of(model)
		check(row != null, "%s is on the shelf" % model)
		row.pressed.emit()
	await wait()
	equal(things(), 13, "each of them came out")
	check(not mode._empty.visible, "the line is gone")
	mode.canvas.see_all(mode._free_room())
	await wait(0.3)
	await shot("each_kind")
	# A cable: the first end, the second end, and the same socket once more.
	mode.take_tool("cable")
	mode._on_used("d:d1", Vector2(500, 500), Vector2.ZERO)
	equal(mode.canvas.loose_from, "d1/eth0", "one socket is not asked about")
	mode._on_used("d:d1", Vector2(500, 500), Vector2.ZERO)
	check(not mode.sockets.visible, "not to itself")
	mode._on_used("d:d2", Vector2(700, 500), Vector2.ZERO)
	check(mode.sockets.visible, "eight sockets are")
	check(button_of("First", mode.sockets) != null and button_of("First", mode.sockets).text.contains("port 1"), "and the first free one is offered")
	await shot("which_socket")
	mode._on_socket("d2/1")
	equal(cables(), 1, "a cable")
	equal(mode.canvas.loose_from, "", "nothing in the hand")
	mode._on_used("d:d3", Vector2(700, 500), Vector2.ZERO)
	mode._on_socket("d2/1")
	equal(cables(), 1, "a taken socket takes no second cable")
	check(mode.canvas.loose_from != "", "and the end is still in the hand")
	mode._on_socket("d2/2")
	equal(cables(), 2, "the next one does")
	mode._on_used("d:d2", Vector2(700, 500), Vector2.ZERO)
	await key(KEY_ESCAPE)
	check(not mode.sockets.visible, "Esc puts the list away")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	equal(mode.canvas.tool, SheetCanvas.Tool.HAND, "and then the tool")
	await _which_socket()


## The one for the internet is never offered for a computer or a switch, and the list says what is set on each.
func _which_socket() -> void:
	for pair: Array in [["d3/eth0", "d8", "lan1"], ["d2/5", "d9", "lan1"], ["d13/lan", "d8", "wan"], ["d13/lan", "d9", "wan"], ["d9/lan1", "d8", "wan"], ["d8/lan1", "d9", "lan1"], ["", "d8", "lan1"]]:
		mode.canvas.loose_from = pair[0]
		equal(mode._first_socket(pair[1]), "%s/%s" % [pair[1], pair[2]], "the first free one on %s for %s" % [mode.device(pair[1])["shelf"], pair[0]])
	mode.canvas.loose_from = ""
	mode.take_tool("cable")
	mode.host.begin_step()
	mode.host.submit(SetVlanCommand.new("d4", 10, "Sales"))
	mode.host.submit(SetPortVlanCommand.new("d4", "2", "access", 10))
	mode.host.submit(SetPortVlanCommand.new("d4", "8", "trunk", 1, [10]))
	mode.host.end_step()
	mode._on_used("d:d4", Vector2(700, 500), Vector2.ZERO)
	equal([button_of("1", mode.sockets).text, button_of("2", mode.sockets).text, button_of("8", mode.sockets).text], ["port 1, VLAN 1, free", "port 2, VLAN 10 Sales, free", "port 8, trunk with VLAN 1, 10, free"], "the VLAN of each")
	await shot("sockets_with_vlans")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	mode.undo()


func _set_up_and_ping() -> void:
	mode.take_tool("ping")
	mode._on_used("d:d2", Vector2.ZERO, Vector2.ZERO)
	check(mode.said().contains("can't ask"), "a switch asks nobody")
	mode._on_used("d:d1", Vector2.ZERO, Vector2.ZERO)
	mode._on_used("d:d10", Vector2.ZERO, Vector2.ZERO)
	check(mode.said().contains("no address"), "nobody to write to")
	mode.take_tool("hand")
	mode.open_gear("d1")
	check(mode.windows.is_open(), "the computer opens")
	await wait(0.5)
	await shot("computer")
	var screen: PcScreen = mode.windows.front_of("d1").screen
	screen.apply_requested.emit("10.0.0.300", "255.255.255.0", "", "")
	check(str(mode.device("d1")["ports"]["eth0"]["ip"]).begins_with("169.254."), "a wrong address is not taken")
	screen.apply_requested.emit("10.0.0.1", "255.255.255.0", "", "")
	equal(str(mode.device("d1")["ports"]["eth0"]["ip"]), "10.0.0.1", "a right one is")
	mode.windows.close()
	await wait()
	check(not mode.windows.is_open(), "and it is put away")
	mode.host.submit(SetPcAddressCommand.new("d3", "10.0.0.2", "255.255.255.0", "", ""))
	mode.take_tool("ping")
	mode._on_used("d:d1", Vector2.ZERO, Vector2.ZERO)
	mode._on_used("d:d3", Vector2.ZERO, Vector2.ZERO)
	check(mode.tries.visible and mode.tries.steps() > 2, "there are stops")
	await wait(0.4)
	await press("NextStop", mode.tries)
	var at: int = mode.tries.at_step()
	await wait(1.6)
	equal(mode.tries.at_step(), at, "by hand it waits")
	await press("StepBack", mode.tries)
	equal(mode.tries.at_step(), at - 1, "back")
	await press("PlayIt", mode.tries)
	await wait(1.25 * mode.tries.steps() + 0.6)
	equal(mode.tries.at_step(), mode.tries.steps() - 1, "to the end by itself")
	equal(mode.tries.answer(), "It works", "an answer")
	await shot("ping")
	(mode.tries.find_child("To", true, false) as LineEdit).text = "not an address"
	await press("Send", mode.tries)
	check(mode.tries.said() != "", "nonsense gets a sentence")
	(mode.tries.find_child("To", true, false) as LineEdit).text = "10.0.0.2"
	(mode.tries.find_child("Other", true, false) as CheckBox).button_pressed = true
	(mode.tries.find_child("Port", true, false) as LineEdit).text = "99999"
	await press("Send", mode.tries)
	check(mode.tries.said() != "", "so does a port that is none")
	(mode.tries.find_child("Port", true, false) as LineEdit).text = "22"
	await press("Proto", mode.tries)
	await press("Send", mode.tries)
	check(mode.tries.steps() > 0, "a port on a computer is tried")
	(mode.tries.find_child("Ping", true, false) as CheckBox).button_pressed = true
	await press("Limits", mode.tries)
	check(mode.windows.is_open(), "the note about what it can't tell")
	await wait(0.5)
	await shot("limits")
	mode.windows.close()
	await wait(0.3)
	await press("Close", mode.tries)
	check(not mode.tries.visible, "the paper is put away")
	# Every window there is, opened and closed twice.
	mode.take_tool("hand")
	for id: String in ["d8", "d9", "d10", "d4", "d7", "d11", "d12", "d5"]:
		for i: int in 2:
			mode.open_gear(id)
			await wait(0.35)
			check(mode.windows.is_open(), "%s opens" % mode.device(id)["name"])
			if i == 0:
				await shot("window_%s" % mode.device(id)["shelf"])
			mode.windows.close()
			await wait(0.3)
			check(not mode.windows.is_open(), "%s closes" % mode.device(id)["name"])
	for id: String in ["d2", "d13"]:
		mode.open_gear(id)
		check(not mode.windows.is_open() and mode.gear.visible, "%s has nothing to set, and says what it is" % mode.device(id)["name"])
		mode.gear.put_away()


func _undo_copy_remove() -> void:
	var before: int = things()
	mode.canvas.choose(["d:d1", "d:d2", "d:d3"] as Array[String])
	await key(KEY_C, true)
	await key(KEY_V, true)
	equal(things(), before + 3, "three copies")
	equal(cables(), 4, "with the cables between them, and the blue one of K24 is none")
	await key(KEY_Z, true)
	equal(things(), before, "taken back in one step")
	await key(KEY_Y, true)
	equal(things(), before + 3, "and done again")
	await key(KEY_DELETE)
	check(things() <= before + 3, "Delete with what is chosen")
	mode.canvas.choose(["d:d6", "d:d7"] as Array[String])
	await key(KEY_DELETE)
	check(not mode.canvas.has("d:d6"), "gone")
	for i: int in 40:
		await key(KEY_Z, true)
	check(button_of("Undo").disabled, "to the very beginning, and no further")
	equal(things(), 0, "nothing on the sheet then")
	for i: int in 60:
		if button_of("Redo").disabled:
			break
		mode.redo()
	check(button_of("Redo").disabled, "all of it again")
	check(not mode.canvas.has("d:d6"), "as it was")
	# Moved by the arrows, and off the paper it does not go.
	mode.canvas.choose(["d:d1"] as Array[String])
	mode.canvas.grab_focus()
	var at: Vector2 = mode.canvas.place_of("d1")
	await key(KEY_RIGHT)
	equal(mode.canvas.place_of("d1"), at + Vector2(5, 0), "a square to the right")
	mode._on_moved({"d:d1": Vector2(-400, 9000)})
	check(mode.said() != "", "off the paper is refused with a sentence")


func _words_and_rings() -> void:
	mode.take_tool("words")
	mode._on_used("", Vector2(700, 300), Vector2(1200, 700))
	check(mode.gear.visible, "a slip for the words")
	mode.gear.keep()
	check(not mode.gear.visible, "no words, no text")
	mode._on_used("", Vector2(700, 300), Vector2(1200, 700))
	(mode.gear.find_child("Words", true, false) as TextEdit).text = "Second floor\nask Berit for the key"
	mode.gear.keep()
	equal((mode.host.get_state()["lab"]["texts"] as Array).size(), 1, "a text")
	mode.take_tool("ring")
	mode._on_ring(Rect2(1100, 650, 200, 120))
	(mode.gear.find_child("Name", true, false) as LineEdit).text = "Upstairs"
	mode.gear.keep()
	equal(str(mode.host.get_state()["lab"]["frames"][0]["name"]), "Upstairs", "a ring with a name")
	mode.take_tool("hand")
	mode.canvas.choose(["t:%d" % int(mode.host.get_state()["lab"]["texts"][0]["id"]), "f:%d" % int(mode.host.get_state()["lab"]["frames"][0]["id"])] as Array[String])
	await key(KEY_DELETE)
	equal((mode.host.get_state()["lab"]["texts"] as Array).size() + (mode.host.get_state()["lab"]["frames"] as Array).size(), 0, "both gone")
	# Names: the same as another, empty, and a good one.
	mode.show_gear("d:d1", Vector2(600, 400))
	await shot("slip")
	var name_edit: LineEdit = mode.gear.find_child("Name", true, false) as LineEdit
	name_edit.text = str(mode.device("d2")["name"])
	mode.gear.keep()
	check(mode.gear._problem.visible, "a name that is taken")
	name_edit.text = ""
	mode.gear.keep()
	check(mode.gear._problem.visible, "no name")
	name_edit.text = "Reception"
	mode.gear.keep()
	equal(str(mode.device("d1")["name"]), "Reception", "a good one")
	mode.show_gear("", Vector2(900, 300))
	check(mode.gear.visible, "the paper has a slip too")
	mode._on_asked("", "all")


func _servers() -> void:
	mode.show_serve("d11", Vector2(800, 300))
	(mode.serve.find_child("Names", true, false) as CheckBox).button_pressed = true
	var names: TextEdit = mode.serve._names
	names.text = "shop.example"
	mode.serve.keep()
	check(mode.serve._problem.visible, "a name without an address")
	names.text = "shop.example 10.0.0.5\nshop.example 10.0.0.6"
	mode.serve.keep()
	check(mode.serve._problem.visible, "the same name twice")
	names.text = "shop.example 10.0.0.5"
	await shot("answers_to")
	mode.serve.keep()
	equal(mode.device("d11")["serves"]["names"], {"shop.example": "10.0.0.5"}, "it knows the name")
	mode._on_asked("d:d9", "names")
	mode.serve._ip.text = "300.1.1.1"
	mode.serve.keep()
	check(mode.serve._problem.visible, "no name server has that address")
	mode.serve._ip.text = "10.0.0.5"
	mode.serve.keep()
	equal(str(mode.device("d9")["name_server"]), "10.0.0.5", "the router tells of it")


## The slip with the addresses of a switch: of one that routes, with every kind of row and every button, and of one that only has its own.
func _switches_with_addresses() -> void:
	var before: int = things()
	for model: String in ["m24", "s8v", "pc"]:
		mode.host.submit(LabAddCommand.new(model, 300 + 300 * (mode.host.sheet().ids().size() % 4), 1700))
	var ids: Array = mode.host.sheet().ids().slice(-3)
	var core: String = ids[0]
	var slip: VlanSlip = mode.vlans
	mode.show_gear("d:" + core, Vector2(700, 300))
	await press("Own", mode.gear)
	check(slip.visible and slip._rows.get_child_count() == 1, "no address yet, and it says so")
	await press("NewVlan", slip)
	await press("KeepAddress", slip)
	check(slip._problem.visible and slip._form.visible, "no VLAN and no address")
	_type(slip, {"where": "10", "ip": "10.0.10.1"})
	await press("KeepAddress", slip)
	check(not slip._form.visible and slip._rows.has_node("Net10"), "an address in VLAN 10")
	check(((slip._rows.get_node("Net10") as Node).get_child(0) as Label).text.contains("no such VLAN"), "which is not there yet")
	mode.host.submit(SetVlanCommand.new(core, 10, "Office"))
	await wait()
	check(((slip._rows.get_node("Net10") as Node).get_child(0) as Label).text.contains("Office"), "made in the window, the slip follows")
	await press("NewVlan", slip)
	_type(slip, {"where": "10", "ip": "10.0.11.1"})
	await press("KeepAddress", slip)
	check(slip._problem.visible, "that one has an address already")
	await press("LeaveAddress", slip)
	await press("NewPort", slip)
	_type(slip, {"where": "25", "ip": "10.0.0.2", "mask": "255.255.255.252"})
	await press("KeepAddress", slip)
	check(slip._problem.visible, "there is no port 25")
	_type(slip, {"where": "24"})
	await press("KeepAddress", slip)
	equal(int(mode.device(core)["ports"]["24"]["vlan"]), 0, "port 24 by itself")
	await press("NewRoute", slip)
	_type(slip, {"to": "0.0.0.0", "mask": "0.0.0.0", "via": "10.7.7.7"})
	await press("KeepAddress", slip)
	check(slip._problem.visible, "through somebody it can't reach")
	_type(slip, {"via": "10.0.0.1"})
	await press("KeepAddress", slip)
	equal((mode.device(core)["routes"] as Array).size(), 1, "a route")
	check(mode.address_to(str(ids[2]), core) in ["10.0.10.1", "10.0.0.2"], "the ping tool knows an address of the switch")  # that of a VLAN, or of port 24
	await wait(0.3)
	await shot("switch_that_routes")
	await press("Change", slip._routes)
	_type(slip, {"distance": "5"})
	await press("KeepAddress", slip)
	equal(int(mode.device(core)["routes"][0]["distance"]), 5, "changed")
	await press("Remove", slip._routes)
	equal((mode.device(core)["routes"] as Array).size(), 0, "and taken away")
	await press("Change", slip._rows)
	_type(slip, {"first": "10.0.10.50", "last": "10.0.10.60"})
	await press("KeepAddress", slip)
	check(bool((mode.device(core)["nets"] as Array).filter(func(net: Dictionary) -> bool: return int(net["id"]) == 10)[0]["dhcp"]["on"]), "it gives addresses in VLAN 10")
	await press("How", slip)
	check(mode.windows._note.is_open, "the note about it")
	await wait(0.4)
	await shot("routing_note")
	mode.windows.close()
	await press("Close", slip)
	mode.open_gear(core)
	await wait(0.4)
	check(mode.windows._switch.is_open, "its window is the one of a switch")
	await shot("routing_window")
	mode.windows.close()
	# One that only has an address of its own.
	mode.show_gear("d:" + str(ids[1]), Vector2(700, 300))
	await press("Own", mode.gear)
	check(slip._form.visible and not slip._leave.visible and not slip._new_vlan.visible, "a single address")
	_type(slip, {"where": "1", "ip": "10.0.1.2", "gateway": "10.9.9.9"})
	await press("KeepAddress", slip)
	check(slip._problem.visible, "the gateway is on another network")
	_type(slip, {"gateway": "10.0.1.1"})
	await press("KeepAddress", slip)
	equal(str(mode.device(ids[1])["own"]["ip"]), "10.0.1.2", "it has it")
	await wait(0.3)
	await shot("switch_address")
	await press("TakeAway", slip)
	equal(mode.device(ids[1])["own"], {}, "and has it no longer")
	mode.canvas.grab_focus()
	await key(KEY_ESCAPE)
	check(not slip.visible, "Esc puts it away")
	for id: String in ids:
		mode.host.submit(LabRemoveCommand.new(id))
	equal(things(), before, "as before")


func _type(slip: Slip, what: Dictionary) -> void:
	for key: String in what:
		((slip.get("_fields") as Dictionary)[key] as LineEdit).text = what[key]


## OSPF between two routers: on, a network ticked, an area that is wrong, one that is right, seconds, a cost, quiet, an id, what is told of the rest, and off.
func _routers_that_talk() -> void:
	var before: int = things()
	for at: int in 2:
		mode.host.submit(LabAddCommand.new("r40", 500 + 500 * at, 1700))
	mode.host.submit(LabAddCommand.new("pc", 1000, 1900))
	var ids: Array = Array(mode.host.sheet().ids()).slice(-3)
	mode.host.submit(ConnectCableCommand.new(ids[2] + "/eth0", ids[1] + "/port2"))
	for at: int in 2:
		mode.host.submit(SetRouterNetCommand.new(ids[at], 1, {"ip": "10.0.12.%d" % (at + 1), "mask": "255.255.255.252"}))
		mode.host.submit(SetRouterNetCommand.new(ids[at], 2, {"ip": "10.0.%d.1" % (at + 1), "mask": "255.255.255.0"}))
	mode.host.submit(ConnectCableCommand.new(ids[0] + "/port1", ids[1] + "/port1"))
	mode.host.submit(LabOspfCommand.new(ids[1], LabOspf.blank().merged({"networks": [{"ip": "10.0.0.0", "wild": "0.255.255.255", "area": 0}]}, true)))
	var one: String = ids[0]
	var slip: OspfSlip = mode.ospf
	mode.show_gear("d:" + one, Vector2(700, 200))
	await press("Ospf", mode.gear)
	check(slip.visible and not slip._rest.visible, "it is off")
	slip._on.button_pressed = true
	await wait()
	check(bool(mode.device(one)["ospf"]["on"]) and slip._rest.visible, "on")
	equal((mode.device(one)["ospf"]["neighbours"] as Array).size(), 0, "on none of its networks yet")
	(slip._nets.get_node("Net1/Runs") as CheckBox).button_pressed = true
	await wait()
	equal((mode.device(one)["ospf"]["neighbours"] as Array).size(), 1, "ticked, it has a neighbour")
	await press("Change", slip._nets)
	_type(slip, {"area": "x"})
	await press("KeepSide", slip)
	check(slip._problem.visible and slip._form.visible, "an area is a number")
	_type(slip, {"area": "1", "cost": "20", "hello": "5"})
	await press("KeepSide", slip)
	equal(str(mode.device(one)["ospf"]["apart"][0]["why"]), "area", "another area, and they part")
	await wait(0.3)
	await shot("ospf_apart")
	await press("Change", slip._nets)
	_type(slip, {"area": "0", "hello": ""})
	await press("KeepSide", slip)
	equal([(mode.device(one)["ospf"]["neighbours"] as Array).size(), int(mode.device(one)["ospf"]["ways"][0]["cost"])], [1, 21], "neighbours again, and a way that costs 20 more")
	await press("Change", slip._nets)
	slip._quiet.button_pressed = true
	await press("LeaveSide", slip)
	equal((mode.device(one)["ospf"]["neighbours"] as Array).size(), 1, "left as it was")
	slip._id.text = "1.1.1"
	await press("KeepId", slip)
	check(slip._problem.visible, "that is no router ID")
	slip._id.text = "1.1.1.1"
	await press("KeepId", slip)
	equal(str(mode.device(one)["ospf"]["id"]), "1.1.1.1", "that is one")
	slip._default.item_selected.emit(2)
	await wait()
	equal(str(mode.device(ids[1])["ospf"]["ways"][-1]["to"]), "0.0.0.0", "the other one has heard of everything else")
	(slip._nets.get_node("Net2/Runs") as CheckBox).button_pressed = true
	await wait(0.3)
	await shot("ospf")
	await press("How", slip)
	check(mode.windows._note.is_open, "the note about it")
	await wait(0.4)
	await shot("ospf_note")
	mode.windows.close()
	slip._on.button_pressed = false
	await wait()
	equal(mode.device(one)["ospf"]["set"], {}, "off, and all of it forgotten")
	mode.undo()
	await wait()
	check(slip._on.button_pressed and slip._rest.visible, "taken back, it is on again")
	mode.canvas.grab_focus()
	await key(KEY_ESCAPE)
	check(not slip.visible, "Esc puts it away")
	for id: String in ids:
		mode.host.submit(LabRemoveCommand.new(id))
	equal(things(), before, "as before")


## A letter at a time to the black window, and Enter.
func _letters(line: String) -> void:
	for letter: String in line:
		var event := InputEventKey.new()
		event.unicode = letter.unicode_at(0)
		event.pressed = true
		root.push_input(event)
	await key(KEY_ENTER)


## A router set by typing: its window, the keys in it, what a refused line does, and that the pages show the same.
func _typed_to() -> void:
	var before: int = things()
	mode.host.submit(LabAddCommand.new("r40", 500, 1700))
	mode.host.submit(LabAddCommand.new("r8", 1000, 1700))
	var ids: Array = Array(mode.host.sheet().ids()).slice(-2)
	var one: String = ids[0]
	var slip: TypeSlip = mode.type
	mode.show_gear("d:" + one, Vector2(700, 200))
	await press("Type", mode.gear)
	check(slip.visible and slip.text().has_focus(), "the window is open, and takes the keys")
	var called: String = slip.session().prompt()
	await _letters("enable")
	await _letters("conf t")
	await _letters("hostname Office")
	equal(str(mode.device(one)["name"]), "Office", "a name")
	equal(slip.session().prompt(), "Office(config)#", "which the prompt shows at once, instead of " + called)
	await _letters("interface g0/1")
	await _letters("ip address 10.0.7.1 255.255.255.0")
	equal(str(mode.device(one)["nets"][0]["ip"]), "10.0.7.1", "an address")
	await _letters("ip address 10.0.7.255 255.255.255.0")
	slip.text().finish()
	var last: Array = slip.text().as_read().slice(-5)
	check(last.any(func(row: String) -> bool: return row.begins_with("% ")), "one that can't be is refused: %s" % [last])
	equal(str(mode.device(one)["nets"][0]["ip"]), "10.0.7.1", "and the old one stays")
	await key(KEY_UP)
	await key(KEY_UP)
	equal(slip.text().typed, "ip address 10.0.7.1 255.255.255.0", "the arrow brings a line back")
	await key(KEY_C, true)
	equal(slip.text().typed, "", "Ctrl+C throws it away")
	await key(KEY_Z, true)
	equal(slip.session().prompt(), "Office#", "Ctrl+Z leaves the settings, and takes nothing back on the sheet")
	equal(str(mode.device(one)["nets"][0]["ip"]), "10.0.7.1", "the address is still there")
	slip.paste("configure terminal\r\nip dhcp excluded-address 10.0.7.1 10.0.7.9\r\nip dhcp pool OFFICE\r\n network 10.0.7.0 255.255.255.0\r\n default-router 10.0.7.1\r\nend\r\nshow run")
	equal(slip.text().typed, "show run", "the last line waits for Enter")
	equal([mode.device(one)["spared"], str(mode.device(one)["gives"][0]["name"])], [[["10.0.7.1", "10.0.7.9"]], "OFFICE"], "the others have been typed")
	await key(KEY_ENTER)
	await wait(1.5)
	await shot("typed")
	await _letters("conf t")
	var help := InputEventKey.new()
	help.unicode = "?".unicode_at(0)
	help.pressed = true
	root.push_input(help)
	await wait(2.5)
	await shot("typed_help")
	mode.show_type(ids[1])
	await wait(0.2)
	check(slip.session().prompt().ends_with(">"), "the other one has a window of its own")
	mode.show_type(one)
	await wait(0.2)
	equal(slip.session().prompt(), "Office(config)#", "and this one is as it was left")
	await press("How", slip)
	check(mode.windows._note.is_open, "the note about it")
	await wait(0.4)
	await shot("typed_note")
	mode.windows.close()
	slip.text().grab_focus()
	await key(KEY_ESCAPE)
	check(not slip.visible, "Esc puts it away")
	mode.show_give(one, Vector2(700, 200))
	equal(mode.give._spared.text, "10.0.7.1 - 10.0.7.9", "the same in the slip of the addresses it gives")
	mode.give._spared.text = "10.0.7.1 - 10.0.7.9, 10.0.7"
	mode.give._keep_spared()
	check(mode.give._problem.visible, "half an address is refused")
	mode.give._spared.text = "10.0.7.1-10.0.7.9, 10.0.7.254"
	mode.give._keep_spared()
	await wait(0.3)
	equal(mode.device(one)["spared"], [["10.0.7.1", "10.0.7.9"], ["10.0.7.254", "10.0.7.254"]], "one more")
	await shot("gives_spared")
	mode.give.put_away()
	mode.undo()
	await wait()
	equal(mode.device(one)["spared"], [["10.0.7.1", "10.0.7.9"]], "taken back")
	for id: String in ids:
		mode.host.submit(LabRemoveCommand.new(id))
	equal(things(), before, "as before")


## The addresses a server and a router give: ticked, a range that is wrong, one that is right, changed and taken away.
func _addresses() -> void:
	var before: int = things()
	mode.show_serve("d11", Vector2(700, 300))
	(mode.serve.find_child("Addresses", true, false) as CheckBox).button_pressed = true
	mode.serve.keep()
	check(mode.give.visible and not mode.serve.visible, "ticked without a range, that is asked for next")
	await press("NewRange", mode.give)
	await press("KeepRange", mode.give)
	check(mode.give._problem.visible, "an empty range")
	await press("LeaveRange", mode.give)
	check(not mode.give._form.visible, "left")
	await press("NewRange", mode.give)
	for pair: Array in [["ip", "10.0.0.0"], ["first", "10.0.0.50"], ["last", "10.0.1.60"], ["gateway", "10.0.0.1"], ["dns", "10.0.0.5"]]:
		(mode.give._fields[pair[0]] as LineEdit).text = pair[1]
	await press("KeepRange", mode.give)
	check(mode.give._problem.visible and mode.give._form.visible, "the last one is on another network")
	await shot("range_wrong")
	(mode.give._fields["last"] as LineEdit).text = "10.0.0.60"
	await press("KeepRange", mode.give)
	equal((mode.device("d11")["gives"] as Array).size(), 1, "a range")
	await press("Change", mode.give)
	(mode.give._fields["last"] as LineEdit).text = "10.0.0.70"
	await press("KeepRange", mode.give)
	equal(str(mode.device("d11")["gives"][0]["last"]), "10.0.0.70", "changed")
	mode.give._on.button_pressed = false
	await wait()
	check(not mode.give._new.visible and not mode.give._ranges.visible, "switched off")
	mode.give._on.button_pressed = true
	await wait()
	# Somebody who asks, first with nobody to answer.
	mode.host.submit(LabAddCommand.new("pc", 300, 1700))
	mode.host.submit(LabAddCommand.new("s8", 600, 1700))
	var asker: String = mode.host.sheet().ids()[-2]
	var middle: String = mode.host.sheet().ids()[-1]
	mode.host.submit(ConnectCableCommand.new(asker + "/eth0", middle + "/1"))
	check(bool(mode.device(asker)["by_itself"]), "it takes one by itself")
	mode.open_gear(asker)
	await wait(0.4)
	mode.windows.front_of(asker).screen._focus_settings("")
	await wait(0.4)
	check(mode.windows.front_of(asker).screen._status.text.contains("169.254."), "and its settings say so")
	await shot("by_itself")
	mode.windows.close()
	mode.host.submit(SetServerAddressCommand.new("10.0.0.5", "255.255.255.0", "10.0.0.1", "d11"))
	mode.host.submit(ConnectCableCommand.new("d11/eth0", middle + "/2"))
	equal(str(mode.device(asker)["ports"]["eth0"]["ip"]), "10.0.0.50", "and gets a real one")
	await shot("ranges")
	await press("Remove", mode.give)
	equal((mode.device("d11")["gives"] as Array).size(), 0, "no range")
	await press("Close", mode.give)
	# A router passes questions on.
	mode.host.submit(SetRouterNetCommand.new("d10", 1, {"ip": "10.0.0.1", "mask": "255.255.255.0"}))
	mode.host.submit(SetRouterNetCommand.new("d10", 2, {"ip": "10.0.20.1", "mask": "255.255.255.0"}))
	mode.show_gear("d:d10", Vector2(700, 300))
	await press("Gives", mode.gear)
	check(mode.give.visible, "the router's paper")
	var field: LineEdit = mode.give._relay_fields[2]
	field.text = "10.0.20.1"
	field.text_submitted.emit(field.text)
	check(mode.give._problem.visible, "not to itself")
	field = mode.give._relay_fields[2]
	field.text = "10.0.0.5"
	field.text_submitted.emit(field.text)
	equal(str(mode.device("d10")["nets"][1]["relay"]), "10.0.0.5", "to the server")
	await wait()
	await shot("relay")
	mode.canvas.grab_focus()
	await key(KEY_ESCAPE)
	check(not mode.give.visible, "Esc puts it away")
	for id: String in [asker, middle]:
		mode.host.submit(LabRemoveCommand.new(id))
	mode.host.submit(SetServerAddressCommand.new("", "", "", "d11"))
	equal(things(), before, "as before")


func _access_lists() -> void:
	var before: int = things()
	mode.host.submit(LabAddCommand.new("r8", 1000, 1700))
	var one: String = Array(mode.host.sheet().ids())[-1]
	var slip: AclSlip = mode.lists
	mode.show_gear("d:" + one, Vector2(700, 150))
	await press("Lists", mode.gear)
	check(slip.visible and slip._lists.get_child_count() == 1, "the slip is there, and says that there are none")
	for pair: Array in [["101", "permit tcp 192.168.0.0 0.0.0.255 any eq 80"], ["101", "permit udp any any eq domain"], ["101", "deny   ip any host 10.0.0.5"], ["7", "permit 192.168.0.0 255.255.255.0"]]:
		slip._name.text = pair[0]
		slip._rule.text = pair[1]
		await press("Add", slip)
	check(slip._problem.visible and slip._problem.text.contains("0.0.0.255"), "an ordinary mask is written in, and he is told: " + slip._problem.text)
	equal((mode.device(one)["lists"]["lists"] as Array).map(func(list: Dictionary) -> int: return (list["lines"] as Array).size()), [3, 1], "two lists")
	slip._name.text = "101"
	slip._rule.text = "permit tcp any any eq 80 please"
	await press("Add", slip)
	check(slip._problem.visible and slip._rule.text != "", "one nobody can read is refused, and stays to be mended")
	slip._rule.text = "15 permit icmp any any"
	slip._rule.text_submitted.emit(slip._rule.text)
	await wait()
	equal(str(mode.device(one)["lists"]["lists"][0]["lines"][1]), "15 permit icmp any any", "Enter writes it in, between two others")
	slip._rule.text = "permit icmp any any"
	await press("Add", slip)
	check(slip._problem.visible, "the same line once more")
	slip._rule.text = ""
	var choice: OptionButton = slip.find_child("In1", true, false)
	choice.item_selected.emit(1)
	await wait()
	slip._nat.item_selected.emit(2)
	await wait()
	equal([mode.device(one)["lists"]["at"], mode.device(one)["lists"]["nat"]], [{"1": {"in": "101"}}, "7"], "where one stands, and what the other is for")
	equal((slip.find_child("In1", true, false) as OptionButton).selected, 1, "and it shows")
	await wait(0.3)
	await shot("lists")
	await press("Take", slip.find_child("List_7", true, false))
	check(slip._problem.visible and (mode.device(one)["lists"]["lists"] as Array).size() == 2, "the one that says who is changed can't be taken out")
	slip._nat.item_selected.emit(0)
	await wait()
	await press("Take", slip.find_child("List_7", true, false))
	await press("Take", slip.find_child("Line_101_15", true, false))
	equal((mode.device(one)["lists"]["lists"] as Array).map(func(list: Dictionary) -> int: return (list["lines"] as Array).size()), [3], "one list less, and one line")
	await press("Take", slip.find_child("List_101", true, false))
	check((slip.find_child("In1", true, false) as OptionButton).text.contains("101"), "its place still has its name")
	mode.undo()
	await wait()
	equal((mode.device(one)["lists"]["lists"] as Array).size(), 1, "taken back")
	await press("How", slip)
	check(mode.windows._note.is_open, "the note about it")
	await wait(0.4)
	await shot("lists_note")
	mode.windows.close()
	mode.canvas.grab_focus()
	await key(KEY_ESCAPE)
	check(not slip.visible, "Esc puts it away")
	mode.host.submit(LabRemoveCommand.new(one))
	equal(things(), before, "as before")


func _double_cables() -> void:
	var before: int = things()
	var two: Array[String] = []
	for at: int in 2:
		mode.host.submit(LabAddCommand.new("s8v", 1000 + 300 * at, 1700))
		two.append(Array(mode.host.sheet().ids())[-1])
	for port: String in ["1", "2"]:
		mode.host.submit(ConnectCableCommand.new("%s/%s" % [two[0], port], "%s/%s" % [two[1], port]))
	await wait()
	var slip: TreeSlip = mode.tree
	mode.show_gear("d:" + two[1], Vector2(700, 150))
	await press("Tree", mode.gear)
	check(slip.visible and slip._trees.get_child_count() == 2, "the slip is there, with VLAN 1 and the port that is shut")
	await wait(0.3)
	await shot("double_cables_shut")
	await press("Lowest", slip.find_child("Vlan1", true, false))
	equal([mode.device(two[1])["tree"][1]["first"], mode.device(two[1])["tree"][1]["is_root"]], [24576, true], "it is the root")
	check(slip.find_child("Lowest", true, false) == null, "so there is nothing to press for that")
	var number: OptionButton = slip.find_child("Number", true, false)
	equal(number.get_item_id(number.selected), 24576, "and its number shows")
	number.item_selected.emit(8)
	await wait()
	equal(mode.device(two[1])["tree"][1]["is_root"], false, "32768 again, and the older one is it")
	await press("Put", slip)
	check(slip._problem.visible, "no port is named")
	slip._ports.text = "1-9"
	await press("Put", slip)
	check(slip._problem.visible and slip._problem.text.contains("1-9") and slip._ports.text == "1-9", "it has no port 9: " + slip._problem.text)
	slip._ports.text = "1-2"
	slip._group.text = "x"
	await press("Put", slip)
	check(slip._problem.visible, "x is no number: " + slip._problem.text)
	slip._group.text = "1"
	await press("Put", slip)
	check(not slip._problem.visible and mode.device(two[1])["grouped"]["1"]["why"] == "nobody", "a group, and nobody at the other end")
	await wait(0.3)
	await shot("double_cables_alone")
	mode.show_tree(two[0], Vector2(700, 150))
	await wait()
	slip._mode.select(1)
	slip._ports.text = "1, 2"
	slip._ports.text_submitted.emit(slip._ports.text)
	await wait()
	equal([mode.device(two[0])["grouped"]["2"]["mode"], mode.device(two[0])["grouped"]["2"]["count"]], ["passive", 2], "Enter puts them together, and they count as one")
	mode.show_tree(two[1], Vector2(700, 150))
	await wait(0.3)
	equal(slip._trees.get_child_count(), 1, "nothing is shut")
	await shot("double_cables_one")
	await press("Take", slip.find_child("Port2", true, false))
	equal((mode.device(two[1])["bundles"] as Dictionary).keys(), ["1"], "one is taken out")
	mode.undo()
	await wait()
	equal((mode.device(two[1])["bundles"] as Dictionary).size(), 2, "taken back")
	await press("How", slip)
	check(mode.windows._note.is_open, "the note about it")
	await wait(0.4)
	await shot("double_cables_note")
	mode.windows.close()
	mode.canvas.grab_focus()
	await key(KEY_ESCAPE)
	check(not slip.visible, "Esc puts it away")
	for id: String in two:
		mode.host.submit(LabRemoveCommand.new(id))
	equal(things(), before, "as before")


## The stop that is looked at lies inside what is seen of the stops, and the paper inside the window, clear of the tools.
func _sees_whole_stop() -> bool:
	var seen: Rect2 = mode.tries._scroll.get_global_rect().grow(1.0)
	for line: Control in mode.tries._steps.get_children():
		if line is TrySlip.StopLine and (line as TrySlip.StopLine).is_now and not seen.encloses(line.get_global_rect()):
			return false
	return mode.tries.get_global_rect().end.y <= mode.size.y and not mode.tries.get_global_rect().intersects((mode.get_node("Foot") as Control).get_global_rect())


## What lies along the lower edge, each used by its own button.
func _tools() -> void:
	for pair: Array in [["Cable", "cable"], ["Words", "words"], ["Ring", "ring"], ["Ping", "ping"], ["Hand", "hand"]]:
		await press(pair[0], mode.get_node("Foot"))
		var held: Array = mode._tools.keys().filter(func(id: String) -> bool: return (mode._tools[id] as Button).button_pressed)
		equal(held, [pair[1]], "only %s is in the hand" % pair[0])
		check(mode.said() != "", "and the tape says what it does")
	var foot: Control = mode.get_node("Foot")
	mode._say("One line.")  # what the hand does takes two by itself
	await wait(0.2)
	var before: float = foot.position.y
	mode._say("A sentence that is too long for one line, as some of those are that say why something was refused. ".repeat(2))
	await wait(0.2)
	check(foot.position.y < before and foot.get_global_rect().end.y <= mode.size.y, "a long sentence takes two lines, upwards")
	await shot("tools_long_line")
	mode._say("One line.")
	await wait(0.2)
	equal(foot.position.y, before, "and back")
	mode._say("")
	var quiet: CheckBox = mode.find_child("Quiet", true, false)
	quiet.button_pressed = true
	var kept := ConfigFile.new()
	check(kept.load(NetworkMode.prefs_path) == OK and bool(kept.get_value("helpers", "quiet", false)), "quiet is kept")
	quiet.button_pressed = false


func _table_and_helpers() -> void:
	await press("Everybody")
	await wait(0.8)
	check(mode.table.visible and mode._check == null, "the table is there")
	equal(str(mode.table.answer_of("d1", "d3").get("code", "")), "OK", "a tick")
	await shot("everybody")
	mode.look_at_pair("d1", "d3")
	check(mode.tries.visible and not mode.table.visible, "a pair is followed on the sheet")
	mode.tries.put_away()
	mode.look_at_pair("d1", "d11")
	check(mode.tries.visible and mode.tries.said().contains("no address") and mode.tries._plain.visible, "one without an address is told of where the answer always stands")
	await shot("pair_without_address")
	mode.tries.put_away()
	await press("Ask")
	var first: String = mode.helpers.said("jocke") + mode.helpers.said("zeb")
	check(first != "", "they say something")
	await shot("notes")
	await press("Ask")
	check(mode.helpers.said("jocke") + mode.helpers.said("zeb") != first, "and something else the next time")
	mode.helpers.put_away()


func _sheets() -> void:
	mode.drawer.finish()
	equal(LabFile.all().size(), 1, "it has been saved by itself")
	mode._name.text = "Lesson 3"
	mode._on_sheet_named()
	equal(str(LabFile.all()[0]["name"]), "Lesson 3", "with the name it was given")
	mode._name.text = "   "
	mode._on_sheet_named()
	equal(mode._name.text, "Lesson 3", "an empty name changes nothing")
	await press("ShowSheets")
	check(mode.sheets.visible, "the drawer")
	await press("Copy", mode.sheets)
	equal(LabFile.all().size(), 2, "a copy")
	await shot("sheets")
	var file: String = ProjectSettings.globalize_path(HOME.path_join("given.sheet"))
	FilePick.stand_in = func(_is_saving: bool, _called: String) -> String: return file
	await press("Give", mode.sheets)
	check(FileAccess.file_exists(file), "a file: " + mode.sheets.said())
	await press("Take", mode.sheets)
	equal(LabFile.all().size(), 3, "and back in from it")
	var strange: FileAccess = FileAccess.open(file, FileAccess.WRITE)
	strange.store_string("{\"version\": 1, \"sheet\": [")
	strange.close()
	await press("Take", mode.sheets)
	equal(LabFile.all().size(), 3, "a strange file does nothing")
	check(mode.sheets.said() != "", "and is told about")
	FilePick.stand_in = func(_is_saving: bool, _called: String) -> String: return ""
	await press("Give", mode.sheets)
	FilePick.stand_in = func(_is_saving: bool, _called: String) -> String: return "%s/picture_of_sheet" % out
	await press("Picture", mode.sheets)
	await wait(0.6)
	check(FileAccess.file_exists("%s/picture_of_sheet.png" % out), "a picture: " + mode.sheets.said())
	var before: int = LabFile.all().size()
	await press("Throw", mode.sheets)
	await press("No", mode.sheets)
	equal(LabFile.all().size(), before, "kept")
	await press("Throw", mode.sheets)
	await press("Yes", mode.sheets)
	equal(LabFile.all().size(), before - 1, "thrown away")
	await press("New", mode.sheets)
	equal(things(), 0, "a new one is empty")
	check(not mode.sheets.visible, "and nothing lies over it")
	check(mode._is_on_sheet(Vector2(800, 400)), "so what is dropped there gets there")
	await press("ShowSheets")
	await press("Open", mode.sheets)
	check(things() > 0, "and the other one is opened")
	check(not mode.sheets.visible, "with the drawer shut")


func _example() -> void:
	mode.drawer.put_example()
	await wait(0.2)
	equal(things(), 8, "the finished one is put together")
	mode.try_everybody()
	await wait(0.6)
	equal(mode.table.said(), "All 12 were answered.", "and all of it works")
	mode.table.put_away()
	await shot("example")
	mode._look_around()
	check(mode._was_well, "they have seen that it works")
	var route: int = int(mode.device("d5")["routes"][0]["id"])
	mode.host.submit(RemoveRouteCommand.new("d5", route))
	mode._look_around()
	check(mode.helpers.is_out(), "a route is gone, and somebody says so without being asked")
	await wait(0.3)
	await shot("something_broke")
	mode.helpers.put_away()
	mode._look_around()
	check(not mode.helpers.is_out(), "once")
	await _what_is_mended(route)
	mode.undo()
	mode._look_around()
	mode._quiet.button_pressed = true
	mode.redo()
	mode._look_around()
	check(not mode.helpers.is_out(), "and not at all when they are to be quiet")
	mode._quiet.button_pressed = false
	mode.undo()


func _keys() -> void:
	mode.canvas.grab_focus()
	for pair: Array in [[KEY_C, SheetCanvas.Tool.CABLE], [KEY_P, SheetCanvas.Tool.PING], [KEY_T, SheetCanvas.Tool.WORDS], [KEY_R, SheetCanvas.Tool.RING], [KEY_V, SheetCanvas.Tool.HAND]]:
		await key(pair[0])
		equal(mode.canvas.tool, pair[1], "%s takes the tool" % OS.get_keycode_string(pair[0]))
	await key(KEY_TAB)
	equal(mode.canvas.chosen.size(), 1, "Tab chooses the first thing")
	await key(KEY_ENTER)
	check(mode.windows.is_open(), "Enter opens it")
	mode.windows.close()
	await wait(0.3)
	await key(KEY_A, true)
	check(mode.canvas.chosen.size() > 8, "Ctrl+A")
	await key(KEY_ESCAPE)
	equal(mode.canvas.chosen.size(), 0, "Esc")
	var seen: Dictionary = {}
	for i: int in 4:
		await key(KEY_F6)
		var focus: Control = root.gui_get_focus_owner()
		seen[str(focus.get_path()) if focus != null else ""] = true
	check(seen.size() >= 3, "F6 goes round the papers: %s" % [seen.keys()])
	await press("ShowKeys")
	await shot("keys")
	await key(KEY_ESCAPE)
	check(not mode.keys.visible, "the slip with the keys goes away")


## A route is missing. Told of, tried and mended: nothing of it stays, not the note, not the ring and not the answer.
func _what_is_mended(route: int) -> void:
	mode.ask_helpers()
	check(mode.helpers.is_out() and not mode.canvas.pointed.is_empty(), "asked, they point at it")
	var result: Dictionary = {}
	for pair: Array in [["d1", "d8"], ["d8", "d1"], ["d1", "d7"], ["d7", "d1"], ["d2", "d8"], ["d2", "d7"]]:
		if mode.host.sheet().is_sender(pair[0]) and mode.host.sheet().is_sender(pair[1]):
			result = mode.host.submit(PingCommand.new(pair[0], mode.address_to(pair[0], pair[1])))["ping"]
			if str(result["code"]) == "NO_ROUTE":
				mode._set_up_try(pair[0], mode.address_to(pair[0], pair[1]))
				break
	equal(str(result["code"]), "NO_ROUTE", "a try stops at it")
	mode.tries.send()
	mode.tries.show_step(mode.tries.steps() - 1)
	await wait(1.0)
	var answer: String = mode.tries.answer()
	check(answer.begins_with("It stops at R") and mode.tries.writes().ends_with("Destination net unreachable."), "where, and what a computer writes: %s / %s" % [answer, mode.tries.writes()])
	check(not mode.tries._plain.visible and not mode.tries._check.visible, "the rest is not told by itself")
	await shot("it_stops")
	await press("Why", mode.tries)
	check(mode.tries._plain.visible and mode.tries._check.visible, "only when somebody asks why")
	await wait(0.3)
	check(_sees_whole_stop(), "the stop it is about can be read from its first word to its last")
	await shot("why")
	# Moved a little, it is as true as before.
	mode.canvas.choose(["d:d1"] as Array[String])
	mode.canvas.grab_focus()
	await key(KEY_LEFT)
	await wait(0.6)
	equal(mode.tries.answer(), answer, "moving something changes nothing")
	mode.undo()
	mode.undo()
	await wait(0.6)
	check(int(mode.device("d5")["routes"][0]["id"]) == route, "the route is back")
	check(not mode.helpers.is_out(), "the note is gone")
	equal(mode.canvas.pointed, [], "so is the ring")
	check(mode.tries.answer() != answer and not mode.tries._why.visible, "and the answer: " + mode.tries.answer())
	await shot("mended")
	mode.tries.put_away()
	mode.redo()
	mode.redo()
	mode.ask_helpers()
	for who: String in ["Zeb", "Jocke"]:
		var close: Button = (mode.helpers.find_child(who, true, false) as Node).find_child("Close", true, false) as Button
		if close.is_visible_in_tree():
			close.pressed.emit()
	equal(mode.canvas.pointed, [], "put away by hand, the ring goes with it")
	mode.canvas.choose([] as Array[String])
	# A route is added on the page, and the page stays.
	mode.open_gear("d5")
	await wait(0.4)
	var page: Router5Sheet = mode.windows._router
	page._open_routes()
	await wait(0.2)
	for pair: Array in [["to", "172.16.0.0"], ["mask", "255.255.0.0"], ["via", "10.0.0.2"]]:
		page._routes_part._edit(pair[0]).text = pair[1]
	page._routes_part._send()
	await wait(0.2)
	check(page._is_on_routes() and page._routes_part._problem.visible, "through itself it does not go, and the page says so")
	page._routes_part._edit("via").text = "10.0.0.1"
	page._routes_part._send()
	await wait(0.2)
	check(page._is_on_routes(), "after a route the routes are still there")
	await shot("routes")
	mode.windows.close()
	await wait(0.3)
	while not (mode.device("d5")["routes"] as Array).is_empty() and str(mode.device("d5")["routes"][-1]["to"]) == "172.16.0.0":
		mode.undo()
	mode.helpers.put_away()
