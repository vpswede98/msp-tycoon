class_name PcSeat
extends GamePart
## Sitting at a PC: going down on the chair and up again, what the screen shows, and what is
## asked for on it, from an address and a ping to a machine on the server.


const ServerWindow := preload("res://ui/pc_screen/server_window.gd")


## The customers a machine can be made for: everyone who has written.
func _customer_names() -> Array:
	var names: Array = []
	var customers: Dictionary = _firm()["customers"]
	for id: String in customers:
		if str(customers[id]["state"]) != "none" and _letters.has(id):
			names.append({"id": id, "name": str(_game._talk._customer_name(id))})
	return ServerWindow.owners(names, _firm())


## The Server window is on the PC once there is a customer to make a machine for.
func _server_window_wanted(firm: Dictionary) -> bool:
	return str(firm["customers"]["micke"]["state"]) != "none" and str(firm["name"]) != ""


## The PC the player works at: one of a place outside, or their own in the garage.
func pc_here() -> String:
	return _game._seated_at if _game._places.play() != null and _game._places.own_pcs().has(_game._seated_at) else "pc1"


func _on_server_connect(ip: String, device_id: String) -> void:
	_on_server_connect_to(ip, 443, device_id)


func _on_server_connect_to(ip: String, port: int, device_id: String) -> void:
	var reply: Dictionary = _host.submit(ConnectCommand.new(device_id, ip, port))
	_game._traces._keep_trace(reply, device_id)
	_game._monitors[device_id].screen.show_server_connect(reply)


func _on_machine_create(spec: Dictionary) -> void:
	if _is_address_taken(spec, ""):
		return
	_machine_reply(_host.submit(CreateMachineCommand.new(str(spec["name"]), int(spec["memory"]), int(spec["disk"]),
			str(spec["system"]), str(spec["ip"]), str(spec["mask"]), str(spec["gateway"]), str(spec.get("customer", "")), int(spec.get("vlan", 0)), pc_here())))


func _on_machine_change(machine_id: String, spec: Dictionary) -> void:
	if _is_address_taken(spec, machine_id):
		return
	_machine_reply(_host.submit(SetMachineCommand.new(machine_id, int(spec["memory"]), int(spec["disk"]),
			str(spec["ip"]), str(spec["mask"]), str(spec["gateway"]), str(spec.get("customer", "")), int(spec.get("vlan", -1)), pc_here())))


## The real thing takes an address that is in use without a word, so the player can have it that
## way. But first the window says whose it is, and the same button has to be pressed once more.
func _is_address_taken(spec: Dictionary, but: String) -> bool:
	var ip: String = Ip.to_text(Ip.parse(str(spec["ip"])))
	var holder: Dictionary = Guide.holder_of(_state, ip, but)
	if holder.is_empty() or bool(spec.get("anyway", false)):
		return false
	var words: Dictionary = (GarageGame._read_data("res://data/server.json") as Dictionary)["words"]
	_game._monitors[pc_here()].screen.show_server_result({"ok": false, "code": "ADDRESS_TAKEN", "field": "ip", "text": str(words["address_taken"]).format(
			{"ip": ip, "holder": FriendLines.holder_text(_state, _letters, holder), "button": str(words["form_make" if but == "" else "form_save"])})})
	return true


func _on_machine_power(machine_id: String, on: bool) -> void:
	_machine_reply(_host.submit(SetMachinePowerCommand.new(machine_id, on, pc_here())))


func _on_machine_delete(machine_id: String) -> void:
	_machine_reply(_host.submit(DeleteMachineCommand.new(machine_id, pc_here())))


func _machine_reply(reply: Dictionary) -> void:
	_game._traces._keep_trace(reply, pc_here())
	_game._monitors[pc_here()].screen.show_server_result(reply)
	_game._talk._micke_reacts()


## What a PC knows from the state: its address, the time, its mail and the server.
func _show_on_screen(device_id: String, at_start: bool) -> void:
	var devices: Dictionary = _state["devices"]
	var firm: Dictionary = _firm()
	var port: Dictionary = devices[device_id]["ports"]["eth0"]
	var screen: PcScreen = _game._monitors[device_id].screen
	var dns: String = str(devices[device_id].get("dns", ""))
	# Every PC has the field for it, whether there is anybody to ask or not.
	screen.set_features({"dns": true,
			"mail": bool(firm["online"][3]), "server": device_id == "pc1" and _server_window_wanted(firm),
			"vlan": _game._room._has_managed_switch()})
	screen.set_clock(int(firm["clock"]))
	screen.set_config(port["ip"], port["mask"], devices[device_id].get("gateway", ""), port["link"], dns)
	if bool(firm["online"][3]):
		screen.set_mail(_game._mail._inbox())
		if device_id == "pc1":
			_game._mail._hear_new_mail(at_start)
	if device_id == "pc1":
		screen.show_server(devices[GarageGame.SERVER])
		screen.set_customers(_customer_names())


func _sit_down(device_id: String) -> void:
	_game._mode = GarageGame.Mode.SEATED
	_game._seated_at = device_id
	var monitor: MonitorScreen = _game._monitors[device_id]
	# The picture leaves the left edge free for the step card and the note.
	var view: Vector2 = _game.get_viewport().get_visible_rect().size
	var shape: float = monitor.screen_aspect()
	var room: float = _hud.column_room()
	var fill: float = clampf((view.x - room - 20.0) / (view.y * shape), 0.5, 0.86)
	var width: float = fill * view.y * shape
	var left: float = maxf((view.x - width) * 0.5, room)
	_player.lean_to(monitor.sit_view(fill, (left + width * 0.5 - view.x * 0.5) / view.y), monitor.sit_fov, 0.55)
	_night.hold_torch(false)
	_hud.set_dot(false)
	_hud.set_prompt("", false)
	_hud.set_side(true)
	Pointer.let_go()
	_sounds.play("chair_sit", -8.0)
	_game._steps._refresh_guide()
	monitor.screen.focus_wanted()
	_hud.say("Esc to stand up.", 3.0)


func _stand_up() -> void:
	if _game._mode != GarageGame.Mode.SEATED:
		return
	_game._mode = GarageGame.Mode.WALK
	(_game._monitors[_game._seated_at] as MonitorScreen).screen.leave()
	_game._seated_at = ""
	_game._wrong_field = ""
	_player.lean_back(0.45)
	_night.hold_torch(true)
	_hud.set_dot(true)
	_hud.set_side(false)
	Pointer.hold()
	_sounds.play("chair_stand", -8.0)
	_game._steps._refresh_guide()


func _on_pc_apply(ip: String, mask: String, gateway: String, dns: String, device_id: String) -> void:
	var result: Dictionary = _host.submit(SetPcAddressCommand.new(device_id, ip, mask, gateway, dns))
	for other: String in ["pc1", "pc2"]:
		if bool(result["ok"]) and ip != "" and other != device_id and str(_state["devices"][other]["ports"]["eth0"]["ip"]) == ip:
			result["taken_by"] = str(_state["devices"][other]["name"])
	_game._monitors[device_id].screen.show_apply_result(result)
	# The arrow stays at what was turned down until that is put right.
	_game._wrong_field = "" if bool(result["ok"]) else str(result.get("field", ""))
	_game._steps._refresh_guide()


func _on_pc_lookup(lookup_name: String, device_id: String) -> void:
	var reply: Dictionary = _host.submit(LookupCommand.new(device_id, lookup_name))
	_game._monitors[device_id].screen.show_lookup(reply)
	if reply.has("lookup"):
		_game._last_ping = reply["lookup"]
		_game._traces._note_trace(device_id)


func _on_pc_renew(device_id: String) -> void:
	_game._monitors[device_id].screen.show_renewed(_host.submit(RenewAddressCommand.new(device_id)))


func _on_pc_ping(target: String, device_id: String) -> void:
	var result: Dictionary = _host.submit(PingCommand.new(device_id, target))
	if not result.has("ping"):
		_game._monitors[device_id].screen.show_ping({"text": result.get("text", "")})
		return
	_game._last_ping = result["ping"]
	_comment(device_id, PcScreen.PING_STEP * (4.2 if _game._last_ping["code"] == "OK" else 1.4))
	_game._monitors[device_id].screen.show_ping(_game._last_ping)
	_game._traces._show_ping_in_room(_game._last_ping)
	_game._traces._note_trace(device_id)
	_note_ping()


## A ping with a count.
func _on_pc_count(target: String, count: int, device_id: String) -> void:
	LongPing.run(_game, device_id, target, count, func(result: Dictionary, seconds: float) -> void:
		_game._last_ping = result
		_comment(device_id, seconds)
		_note_ping())


## He comments once the screen has shown the result. A finished job has its own line.
func _comment(device_id: String, shown_after: float) -> void:
	if _game._pending_line == "" or _game._last_ping["code"] != "OK":
		# With the wrong name server typed in he goes to the fault, not round it.
		var wrong_dns: bool = str(_game._last_ping["code"]) in ["DNS_NO_ANSWER", "NAME_NOT_FOUND"] and Guide.step(_state) == "wrong_dns"
		_game._talk._friend_say(_game._talk._step_line("say") if wrong_dns and _game._guide_step == "wrong_dns" else _about_ping(device_id), shown_after)
	else:
		_game._line_ready_at = _now() + shown_after
		if str(Guide.odd_answer(_state, _game._last_ping, device_id)["about"]) != "":
			_game._talk._friend_remark(_game._talk._lines().answered(_game._last_ping, device_id))


func _note_ping() -> void:
	if int(_firm()["day"]) == 0 and not (_firm()["seen"] as Dictionary).has("look_trace") and _game._remark == "":
		_game._talk._friend_remark(str(_friend_data["remarks"]["trace"]))
		_host.submit(NoteSeenCommand.new("look_trace"))
	# Something beyond the ISP's own gateway answered. It counts whenever it was, also before the
	# NAT lesson, so nobody has to do it again.
	var seen: Dictionary = _firm()["seen"]
	if _game._last_ping["code"] == "OK" and bool(_game._last_ping.get("internet", false)) \
			and not seen.has("ping_out") and str(_game._last_ping["target"]) != str(_game._isp.get("gateway", "")):
		_host.submit(NoteSeenCommand.new("ping_out"))


func _about_ping(device_id: String) -> String:
	var code: String = str(_game._last_ping["code"])
	if code == "NO_RETURN_ROUTE" and _game._last_ping.has("nat_off"):
		return str(_friend_data["ping"]["NO_RETURN_ROUTE_no_nat"])
	if _game._last_ping.has("gone"):
		return str(_friend_data["ping"]["VLAN_MISMATCH_gone"])
	return _game._talk._lines().answered(_game._last_ping, device_id) if code == "OK" else str(_friend_data["ping"].get(code, ""))


func _on_key_typed(heavy: bool, device_id: String) -> void:
	_sounds.play_at("key_enter" if heavy else "key", _game._monitors[device_id].global_position, -4.0)


func _on_screen_click(device_id: String) -> void:
	_sounds.play_at("mouse_click", _game._monitors[device_id].global_position, -4.0)
