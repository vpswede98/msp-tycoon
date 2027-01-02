class_name GearWindows
extends Control
## The windows a thing on the sheet is set up in. They are those of the story, and here they only get to know which device they are about. What they
## ask for goes to the host, and the answer goes back to them.

signal sounded(sound: String, db: float)
signal emptied                          ## the last window has been put away
signal why_wanted(result: Dictionary)   ## the way of the last ping from a computer
signal more_wanted(device_id: String, what: String)  ## what a server is set up to do stands on a paper of its own: see GearSlip.DOES

var host: LabHost
var words: Dictionary = {}
var _state: Dictionary = {}
var _router: Router5Sheet
var _with_internet: Router5Sheet        ## the window of a router with an internet side, and that of one without. _router is the one in use
var _routed: Router5Sheet
var _switch: SwitchSheet
var _server: ServerSheet
var _note: NoteSheet
var _at: String = ""                    ## the device the open window is about
var _open: Sheet
var _under: Sheet
var _fronts: Dictionary = {}            ## device id -> PcFront
var _front: PcFront
var _label_of: Callable
var _last: Dictionary = {}              ## device id -> what came of the last thing that was sent from its screen


func _init(its_host: LabHost, its_words: Dictionary, label_of: Callable) -> void:
	host = its_host
	words = its_words
	_label_of = label_of
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_with_internet = Router5Sheet.new()
	_routed = Router5Sheet.new()
	for router: Router5Sheet in [_with_internet, _routed]:
		router.set_words(words["router_words"])
	_routed.make_routed(_sockets_of("r40"))
	_router = _with_internet
	_switch = SwitchSheet.new()
	_server = ServerSheet.new()
	_server.set_words(words["server_words"])
	for what: String in ["serve", "gives"]:
		_server.add_way(str(GearSlip.DOES[what][0]), str(GearSlip.DOES[what][1])).pressed.connect(func() -> void: more_wanted.emit(_at, what))
	_note = NoteSheet.new()
	_note.has_rings = true
	for sheet: Sheet in [_with_internet, _routed, _switch, _server, _note]:
		add_child(sheet)
		sheet.opened.connect(func() -> void: sounded.emit("paper", -6.0))
		sheet.closed.connect(_on_closed.bind(sheet))
	_switch.note_requested.connect(open_note)
	_server.note_requested.connect(open_note)
	for router: Router5Sheet in [_with_internet, _routed]:
		router.note_requested.connect(open_note)
		_wire_router(router)
	_switch.vlan_set_requested.connect(func(id: int, called: String) -> void: _tell(_switch, SetVlanCommand.new(_at, id, called)))
	_switch.vlan_remove_requested.connect(func(id: int) -> void: _tell(_switch, RemoveVlanCommand.new(_at, id)))
	_switch.port_vlan_requested.connect(func(port: String, mode: String, vlan: int, allowed: Array) -> void: _tell(_switch, SetPortVlanCommand.new(_at, port, mode, vlan, allowed)))
	_server.power_requested.connect(func(on: bool) -> void:
		if bool(_tell(_server, SetPowerCommand.new(on, _at))["ok"]):
			sounded.emit("switch_relay", -4.0))
	_server.address_requested.connect(func(ip: String, mask: String, gateway: String) -> void: _tell(_server, SetServerAddressCommand.new(ip, mask, gateway, _at)))
	_server.address_on_port_requested.connect(func(ip: String, mask: String, gateway: String, port: String) -> void: _tell(_server, SetServerAddressCommand.new(ip, mask, gateway, _at, port)))


## What stands beside the sockets of a model on the shelf.
static func _sockets_of(model_id: String) -> Dictionary:
	for group: Dictionary in LabSim.facts()["shelf"]:
		for model: Dictionary in group["models"]:
			if str(model["id"]) == model_id:
				return model["box"]["labels"]
	return {}


func _wire_router(router: Router5Sheet) -> void:
	var says: Callable = func(command: NetCommand) -> void: _tell(router, command)
	router.lan_requested.connect(func(ip: String, mask: String) -> void:
		var reply: Dictionary = host.submit(SetRouterLanCommand.new(_at, ip, mask))
		if bool(reply["ok"]) and ip != "":
			var other: String = _who_has(ip, _at)
			if other != "":
				reply["taken_by"] = other
		router.show_result(reply))
	router.internet_requested.connect(func(mode: String, ip: String, mask: String, gateway: String) -> void: says.call(SetInternetCommand.new(_at, mode, ip, mask, gateway)))
	router.nat_requested.connect(func(on: bool) -> void: says.call(SetNatCommand.new(_at, on)))
	router.dhcp_requested.connect(func(on: bool, first: String, last: String) -> void: says.call(SetDhcpCommand.new(_at, on, first, last)))
	router.rule_add_requested.connect(func(rule: Dictionary) -> void: says.call(AddRuleCommand.new(_at, rule)))
	router.rule_change_requested.connect(func(id: int, rule: Dictionary) -> void: says.call(ChangeRuleCommand.new(_at, id, rule)))
	router.rule_remove_requested.connect(func(id: int) -> void: says.call(RemoveRuleCommand.new(_at, id)))
	router.rule_move_requested.connect(func(id: int, step: int) -> void: says.call(MoveRuleCommand.new(_at, id, step)))
	router.second_address_requested.connect(func(ip: String) -> void: says.call(SetExtraAddressCommand.new(_at, ip)))
	router.net_requested.connect(func(id: int, net: Dictionary) -> void: says.call(SetRouterNetCommand.new(_at, id, net)))
	router.net_remove_requested.connect(func(id: int) -> void: says.call(RemoveRouterNetCommand.new(_at, id)))
	router.reach_requested.connect(func(from_id: int, to_id: int, on: bool) -> void: says.call(SetReachCommand.new(_at, from_id, to_id, on)))
	router.reach_ports_requested.connect(func(from_id: int, to_id: int, ports: Array) -> void: says.call(SetReachPortsCommand.new(_at, from_id, to_id, ports)))
	router.route_requested.connect(func(id: int, to: String, mask: String, via: String, distance: int) -> void: says.call(SetRouteCommand.new(_at, id, to, mask, via, distance)))
	router.route_remove_requested.connect(func(id: int) -> void: says.call(RemoveRouteCommand.new(_at, id)))


func _tell(window: Object, command: NetCommand) -> Dictionary:
	var reply: Dictionary = host.submit(command)
	window.call("show_result", reply)
	return reply


func _device(id: String) -> Dictionary:
	return ((_state.get("devices", {}) as Dictionary).get(id, {}) as Dictionary).duplicate(true)


## The name of somebody else who has this address, or "".
func _who_has(ip: String, but: String) -> String:
	for id: String in _state["devices"]:
		if id == but:
			continue
		for port: Dictionary in ((_state["devices"][id] as Dictionary)["ports"] as Dictionary).values():
			if Ip.parse(str(port["ip"])) == Ip.parse(ip):
				return str(_state["devices"][id]["name"])
	return ""


func is_open() -> bool:
	return _open != null or (_front != null and _front.visible)


## The device whose window is open, or "".
func about() -> String:
	return _at if is_open() else ""


# ---------------------------------------------------------------------------
# Opening

## Whether there is a window for this device. A switch without a page, and the internet, have nothing to set.
static func has_window(device: Dictionary) -> bool:
	match str(device.get("kind", "")):
		"switch":
			return bool(device.get("managed", false))
		"pc", "server", "nat_router":
			return true
	return false


## Open what this device is set up in. Returns "", or what is missing.
func open(device_id: String) -> String:
	var device: Dictionary = _device(device_id)
	match "switch" if bool(device.get("core", false)) else str(device.get("kind", "")):
		"pc":
			_show_front(device_id)
		"nat_router":
			_at = device_id
			_router = _routed if bool(device.get("routed", false)) else _with_internet
			_router.set_features(router_features(device))
			_router.begin_at_front()
			_show_router()
			_open = _router
		"server":
			_at = device_id
			_server.set_other({})
			_server.show_server(_server_device(device_id))
			_open = _server
		"switch":
			if device.has("console_to"):
				return _open_console(device_id)
			_at = device_id
			_switch.show_switch(device, _plugged(device))
			_open = _switch
	return ""


## The switch without a page is set from a computer, over the blue cable. The first computer on the sheet that has no such cable in it gets it.
func _open_console(device_id: String) -> String:
	var pc_id: String = str(_state["devices"][device_id]["console_to"])
	if pc_id == "":
		var taken: Array = (_state["devices"] as Dictionary).values().map(func(one: Dictionary) -> String: return str(one.get("console_to", "")))
		for id: String in _state["devices"]:
			if str(_state["devices"][id]["kind"]) == "pc" and not taken.has(id):
				pc_id = id
				break
		if pc_id == "":
			return str(words["console_no_pc"]).format({"name": _state["devices"][device_id]["name"]})
		var reply: Dictionary = host.submit(PlugConsoleCommand.new(device_id, pc_id))
		if not bool(reply["ok"]):
			return str(reply["text"])
	_show_front(pc_id)
	_front.screen.terminal().open()
	return ""


func open_note(note_id: String) -> void:
	if note_id == "spanning_tree":
		note_id = "sheet_tree"  # the story's own says what its switches can't do, and these can
	_lay_on_top(_note, func() -> void: _note.open_note(note_id))


func open_note_data(note: Dictionary) -> void:
	_lay_on_top(_note, func() -> void: _note.open_note_data(note))


func _lay_on_top(sheet: Sheet, show_it: Callable) -> void:
	if _open != null and _open != sheet and _open.is_open:
		_under = _open
		_open.cover()
	_open = sheet
	show_it.call()
	sheet.open_sheet()
	sheet.move_to_front()


func _on_closed(sheet: Sheet) -> void:
	sounded.emit("paper", -10.0)
	if _under != null and sheet != _under:
		_open = _under
		_under = null
		_open.uncover()
		show_state(_state)
		return
	if sheet == _open:
		_open = null
	if not is_open():
		emptied.emit()


func close() -> void:
	if _under != null:
		var under: Sheet = _under
		_under = null
		under.close_sheet()
	if _open != null:
		_open.close_sheet()
	if _front != null:
		_front.put_away()


# ---------------------------------------------------------------------------
# A new state

func show_state(state: Dictionary) -> void:
	_state = state
	var devices: Dictionary = state["devices"]
	for id: String in _fronts.keys():
		if not devices.has(id):
			if _front == _fronts[id]:
				_front = null
			(_fronts[id] as PcFront).queue_free()
			_fronts.erase(id)
	if _front != null and _front.visible:
		_fill_front(_front)
	if _open == null:
		return
	if not devices.has(_at) and _open != _note:
		close()
		return
	if _open == _router:
		_show_router()
	elif _open == _switch:
		_switch.show_switch(_device(_at), _plugged(_device(_at)))
	elif _open == _server:
		_server.show_server(_server_device(_at))


func _show_router() -> void:
	# What it can do is told once, in open(). Told again it turns the page, and somebody can be writing a route on it.
	var device: Dictionary = _device(_at)
	_router.given = {}
	for port: Dictionary in (device["ports"] as Dictionary).values():
		var box: Dictionary = _device(str(port["peer"]).get_slice("/", 0))
		if box.has("public"):
			_router.given = {"mask": box["public"]["mask"], "gateway": box["public"]["gateway"]}
	device.erase("started")
	device.erase("unsaved")
	_router.show_router(device, _state["firm"])


## A router on the sheet has everything its model has, from the start. Only the time an address is lent for is not asked: no time passes on the sheet.
static func router_features(device: Dictionary) -> Dictionary:
	var is_big: bool = str(device.get("model", "")) != "r5"
	var has_outside: bool = not bool(device.get("routed", false))
	return {"dhcp": has_outside, "outside": has_outside, "second": has_outside, "nets": is_big, "lending": false, "routes": int(device.get("route_room", 0)), "log": false}


## The server with the address its page has beside the rest, as its own screen shows it.
func _server_device(id: String) -> Dictionary:
	var device: Dictionary = _device(id)
	var port_name: String = str(device.get("page_port", (device["ports"] as Dictionary).keys()[0]))
	device["ip"] = str(device["ports"][port_name]["ip"])
	device["mask"] = str(device["ports"][port_name]["mask"])
	if (device["ports"] as Dictionary).size() == 1:
		device.erase("page_port")
	var runs: Array = (device["serves"] as Dictionary).get("services", [])
	var called: Array = (LabSim.facts()["services"] as Array).filter(func(one: Dictionary) -> bool: return runs.has(one["id"])).map(func(one: Dictionary) -> String: return str(one["name"]))
	device["runs"] = str(words["server_runs"]).format({"what": ", ".join(called)}) if not called.is_empty() else str(words["server_runs_nothing"])
	return device


func _plugged(device: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for port_name: String in device["ports"]:
		var peer: String = str(device["ports"][port_name]["peer"])
		if peer != "":
			out[port_name] = said_socket(peer)
	return out


## "PC-1", or "R1, LAN 2" for something with more than one socket.
func said_socket(port_id: String) -> String:
	var its: Dictionary = _state["devices"][port_id.get_slice("/", 0)]
	return str(its["name"]) if (its["ports"] as Dictionary).size() == 1 else "%s, %s" % [its["name"], _label_of.call(port_id)]


# ---------------------------------------------------------------------------
# Computers

func _show_front(id: String) -> void:
	if not _fronts.has(id):
		var made := PcFront.new(id, str(_state["devices"][id]["name"]).to_lower().replace(" ", "-"))
		add_child(made)
		_fronts[id] = made
		_wire_front(made)
	if _front != null and _front != _fronts[id]:
		_front.visible = false
	_front = _fronts[id]
	_front.visible = true
	_front.move_to_front()
	_at = id
	_fill_front(_front)
	if _front.screen.terminal() != null:
		_front.screen.terminal().close()  # it lies over the settings, and its button is on the task bar
	if str((_state["devices"][id]["ports"] as Dictionary).values()[0]["ip"]) == "":
		_front.screen._focus_settings("")
	else:
		_front.screen.focus_console()
	sounded.emit("desk_thing", -10.0)


func front_of(id: String) -> PcFront:
	return _fronts.get(id) as PcFront


func _fill_front(front: PcFront) -> void:
	var device: Dictionary = _state["devices"][front.device_id]
	var port: Dictionary = (device["ports"] as Dictionary).values()[0]
	var screen: PcScreen = front.screen
	screen.set_features({"dns": true, "auto": bool(device.get("chooses", false))})
	screen.set_clock(int((_state["firm"] as Dictionary).get("clock", 970)))
	screen.by_itself = str(words["pc_by_itself"]) if bool(device.get("by_itself", false)) else ""
	screen.lent = ""
	if str(device.get("lent_how", "")) != "":
		screen.lent = str(words["pc_lent"][device["lent_how"]]).format({"by": device["lent_by"]})
	screen.set_config(str(port["ip"]), str(port["mask"]), str(device.get("gateway", "")), bool(port["link"]), str(device.get("dns", "")), bool(device.get("auto", false)))
	screen.set_terminal(_state, front.device_id)


func _wire_front(front: PcFront) -> void:
	var id: String = front.device_id
	var screen: PcScreen = front.screen
	front.shut.connect(func() -> void:
		sounded.emit("desk_thing", -14.0)
		if not is_open():
			emptied.emit())
	screen.key_typed.connect(func(heavy: bool) -> void: sounded.emit("key_enter" if heavy else "key", -8.0))
	screen.mouse_clicked.connect(func() -> void: sounded.emit("mouse_click", -8.0))
	screen.stand_up_requested.connect(front.put_away)
	screen.note_requested.connect(func(note_id: String) -> void:
		open_note(note_id)
		_note.move_to_front())
	screen.apply_requested.connect(func(ip: String, mask: String, gateway: String, dns: String) -> void:
		var reply: Dictionary = host.submit(SetPcAddressCommand.new(id, ip, mask, gateway, dns))
		if bool(reply["ok"]) and ip != "":
			var other: String = _who_has(ip, id)
			if other != "":
				reply["taken_by"] = other
		screen.show_apply_result(reply))
	screen.auto_requested.connect(func() -> void:
		if bool(_state["devices"][id].get("auto", false)):
			screen.show_renewed(host.submit(RenewAddressCommand.new(id)))
		else:
			screen.show_apply_result(host.submit(SetPcAutoCommand.new(id))))
	screen.renew_requested.connect(func() -> void: screen.show_renewed(host.submit(RenewAddressCommand.new(id))))
	screen.ping_requested.connect(func(target: String) -> void:
		var reply: Dictionary = host.submit(PingCommand.new(id, target))
		if reply.has("ping"):
			_last[id] = reply["ping"]
		screen.show_ping(reply["ping"] if reply.has("ping") else {"text": reply.get("text", "")}))
	screen.count_requested.connect(func(target: String, count: int) -> void: _count(screen, id, target, count))
	screen.lookup_requested.connect(func(called: String) -> void:
		var reply: Dictionary = host.submit(LookupCommand.new(id, called))
		if reply.has("lookup"):
			_last[id] = (reply["lookup"] as Dictionary).merged({"lookup": true})
		screen.show_lookup(reply))
	screen.why_requested.connect(func() -> void:
		if _last.has(id):
			why_wanted.emit(_last[id]))
	screen.terminal_commands_wanted.connect(func(commands: Array) -> void:
		host.begin_step()  # one line is one step to take back
		ConsolePlay.carry_out(host, screen, commands)
		host.end_step())


## ping -c: one question after the other, each of them asked for itself, until it is enough or somebody stops it.
func _count(screen: PcScreen, id: String, target: String, count: int) -> void:
	var received: int = 0
	var sent: int = 0
	var lost: Dictionary = {}
	for number: int in range(1, count + 1):
		var reply: Dictionary = host.submit(PingCommand.new(id, target, number, count))
		if not reply.has("ping"):
			screen.show_ping({"text": reply.get("text", "")})
			return
		var result: Dictionary = reply["ping"]
		if number == 1 and str(result["code"]) in ["NO_DNS_SERVER", "DNS_NO_ANSWER", "NAME_NOT_FOUND"]:
			_last[id] = result
			screen.show_ping(result)  # there is no address, so nothing is sent
			return
		if number == 1:
			screen.begin_count(result)
		if not is_inside_tree():
			return
		await get_tree().create_timer(PcScreen.count_step(count)).timeout
		if not is_instance_valid(screen):
			return
		sent = number
		if str(result["code"]) == "OK":
			received += 1
		else:
			lost = result
		_last[id] = lost if not lost.is_empty() else result
		screen.show_one(result, number)
		if screen.is_stopped() or not screen.is_visible_in_tree():
			break
	screen.end_count(sent, received, lost)
