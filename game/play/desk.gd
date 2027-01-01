class_name Desk
extends GamePart
## The papers and the settings pages: opening and closing them, what they show, and what is
## asked for in them, sent to the host.

const IspSheetScript := preload("res://ui/sheets/isp_sheet.gd")
const ShopSheetScript := preload("res://ui/sheets/shop_sheet.gd")
const CashbookSheetScript := preload("res://ui/sheets/cashbook_sheet.gd")
const CalendarSheetScript := preload("res://ui/sheets/calendar_sheet.gd")
const Router5SheetScript := preload("res://ui/sheets/router5_sheet.gd")
const PaperSheetScript := preload("res://ui/sheets/paper_sheet.gd")
const AdvertSheetScript := preload("res://ui/sheets/advert_sheet.gd")
const ServerSheetScript := preload("res://ui/sheets/server_sheet.gd")
const FirmNameSheetScript := preload("res://ui/sheets/firm_name_sheet.gd")
const InvoiceSheetScript := preload("res://ui/sheets/invoice_sheet.gd")
const StopSheetScript := preload("res://ui/sheets/stop_sheet.gd")
const PowerSheetScript := preload("res://ui/sheets/power_sheet.gd")
const MonthSheetScript := preload("res://ui/sheets/month_sheet.gd")

const POCKET_AFTER := 0.8     ## seconds of silence before the line about what is in the pocket
const POCKET_SECONDS := 6.0

var _lent_sheet: LentSheet
var _server_at: String = GarageGame.SERVER   ## the server whose front is on the server's sheet
var _told_pocket: bool = false
var _wall_words: Dictionary = GarageGame._read_data("res://data/place_prompts.json")["wall"]


## What is in each port of the switch, for its sheet.
func _plugged_in_switch() -> Dictionary:
	var out: Dictionary = {}
	var ports: Dictionary = _state["devices"][_game._switch_at]["ports"]
	for port_name: String in ports:
		var peer: String = str(ports[port_name]["peer"])
		if peer != "":
			# On a list, so without the article it has in a sentence.
			var label: String = _game._port_label(peer).trim_prefix("the ")
			out[port_name] = label.left(1).to_upper() + label.substr(1)
	return out


func _open_thing(thing: String) -> void:
	if use_wall(_game.get_node("Firm/Papers") as PaperWall, thing):
		return
	match thing:
		"mail":
			_game._paper_sheet.call("show_paper", _game._papers.get("micke_mail", {}), {})
			_show_sheet(_game._paper_sheet)
			if not (_firm()["seen"] as Dictionary).has("micke_mail") and _game._jobs_done[2]:
				_host.submit(NoteSeenCommand.new("micke_mail"))
		"letter":
			var letter: Dictionary = (_game._papers.get("isp_letter", {}) as Dictionary).duplicate(true)
			var more: Array = letter.get("lines_fixed" if bool(_firm()["fibre"]["fixed"]) else "lines_auto", []) as Array
			var values: Dictionary = _game._talk._isp_values()
			var extra: Dictionary = _firm()["fibre"]["extra"]
			# Only what was there the day the installer came. What is phoned in later stands on the leaflet.
			if str(extra["state"]) == "active" and int(extra["day"]) == int(_firm()["fibre"]["install_day"]):
				more = letter["lines_two"]
				values["extra_ip"] = str(extra["ip"])
			letter["lines"] = (letter.get("lines", []) as Array) + more
			_game._paper_sheet.call("show_paper", letter, values)
			_show_sheet(_game._paper_sheet)
		"leaflet":
			_game._isp_sheet.call("show_offer", _game._isp, _firm())
			_show_sheet(_game._isp_sheet)
		"pricelist":
			_game._shop_sheet.set("wanted_site", MillWork.MILL if MillGuide.is_shopping(_state) else OutWork.OFFICE if GuideRoofs.step(_state) == GuideRoofs.ORDER else "garage")
			_game._shop_sheet.call("show_list", _game._shop, _firm())
			_show_sheet(_game._shop_sheet)
		CareErrands.THING:
			_game._places.errands.show_log()
		AuctionErrand.THING:
			_game._places.auction.open()
		"offer":
			_game._offer_sheet.show_offer(_state)
			_show_sheet(_game._offer_sheet)
		"letter_eva":
			_open_letter()
		"cashbook":
			if str(_firm()["office"]["page"]) != "":
				_game._month_sheet.call("show_month", _game._month_words, _firm(), false)
				_show_sheet(_game._month_sheet)
				_host.submit(ReadPageCommand.new())
				return
			if _game._guide_step == "chapter_end":
				_game._month_sheet.call("show_month", _game._month_words, _firm(), true)
				_show_sheet(_game._month_sheet)
				return
			if Guide.is_page_new(_state):
				_game._month_sheet.call("show_month", _game._month_words, _firm(), false)
				_show_sheet(_game._month_sheet)
				_host.submit(NoteSeenCommand.new(Guide.page_key(_state)))
				return
			if OwnPay.is_page_new(_state):
				_game._month_sheet.call("show_month", _game._month_words, _firm(), false)
				_show_sheet(_game._month_sheet)
				_host.submit(NoteSeenCommand.new(OwnPay.page_key(int((_firm()["months"] as Array)[-1]["day"]))))
				return
			_game._cashbook_sheet.call("show_book", _firm())
			_show_sheet(_game._cashbook_sheet)
		"calendar":
			_game._calendar_sheet.call("show_days", _firm().merged({"to_do": _to_do(), "to_do_said": _game._guide_step == "waits_elsewhere", "unread": _game._mail._has_unread(), "boat": str(_state["place"]["at"]) == OutWork.OFFICE}))
			_show_sheet(_game._calendar_sheet)
		"advert":
			_game._advert_sheet.call("show_advert", _game._advert, _firm())
			_show_sheet(_game._advert_sheet)
		"puck":
			_game._hands._take_puck()
		"paper_letter":
			_game._paper_sheet.call("show_paper", _as_paper(_letters["ingegerd"]["letter"], "typed"), {})
			_show_sheet(_game._paper_sheet)
			_host.submit(NoteSeenCommand.new("letter_ingegerd"))
		"tyre_note":
			_game._paper_sheet.call("show_paper", _as_paper(_letters["words"]["tyre_note"], "hand"), {})
			_show_sheet(_game._paper_sheet)
			_host.submit(NoteSeenCommand.new("tyre_note"))
		"network":
			if _game._room._net_boxes_here().size() < 2:
				_hud.say("One of the two is still on its way. They go in together.", 4.0)
				return
			_game._stop_sheet.call("show_stop", _game._stop_words, _firm(), _server_for_sheet(), ["network"] + _game._room._parts_here())
			_show_sheet(_game._stop_sheet)
		"parts", "shelf":
			if _game._work._is_time_to_work():
				_game._work._do_the_work()
				return
			_game._stop_sheet.call("show_stop", _game._stop_words, _firm(), _server_for_sheet(), ["move"] if thing == "shelf" else _game._room._parts_here())
			_show_sheet(_game._stop_sheet)
		"invoice", "invoice_copy":
			_game._invoice_sheet.call("show_invoice", _game._invoice_words, _firm_for_invoice())
			_show_sheet(_game._invoice_sheet)


## What is left this evening, for the calendar. What waits in another place is a whole sentence, that says where.
func _to_do() -> String:
	return _game._talk._step_line("ask") if _game._guide_step == "waits_elsewhere" else _game._talk._step_line("task").trim_suffix(".")


## The letter from Eva: what we have promised, with her name under it.
func _open_letter() -> void:
	var id: String = letter_id(_state)
	if id == "":
		return
	var letter: Dictionary = SiteMail.letter(_state, _game._isp, id)
	var page: Dictionary = {"title": letter["heading"], "kind": "typed", "lines": [letter["to"], letter["date"]]}
	for line: Variant in letter["lines"] as Array:
		(page["lines"] as Array).append_array(["", line])
	_game._paper_sheet.call("show_paper", page, {})
	_show_sheet(_game._paper_sheet)
	if not (_firm()["seen"] as Dictionary).has("read_" + id):
		_host.submit(NoteSeenCommand.new("read_" + id))


## The newest letter from Eva that lies in the garage, or "".
static func letter_id(state: Dictionary) -> String:
	var newest: String = ""
	for letter: Dictionary in SiteMail.letters(state):
		if str(letter["place"]) == NetworkSim.GARAGE:
			newest = str(letter["id"])
	return newest


# ---------------------------------------------------------------------------
# The drawings on the wall

## What has been signed with a customer and read, for the wall at the office: {customer: the letter}. In the garage it
## lies on the bench instead.
func contracts() -> Dictionary:
	var id: String = letter_id(_state)
	if WallSheets.wall_place(_firm()) == WallSheets.OURS or id == "" or not (_firm()["seen"] as Dictionary).has("read_" + id):
		return {}
	return {OutWork.CLINIC: SiteMail.letter(_state, _game._isp, id)}


## What the drawing of a customer is of, as it is said in a sentence.
func sheet_name(sheet: String) -> String:
	var names: Dictionary = _wall_words["names"]
	return str(names[sheet]) if names.has(sheet) else str(_wall_words["network"]).format({"name": _firm()["customers"][sheet]["called"]})


## What can be done with a paper on the wall, or "" when it is not one.
func wall_prompt(target: String) -> String:
	if target == FixPlay.LIST:
		return _game._errands._say("look_hook", {"who": FixPlay.title()})
	if target.begins_with(PaperWall.PIN):
		return str(_wall_words["pin"]).format({"name": sheet_name(target.trim_prefix(PaperWall.PIN))})
	if not target.begins_with(PaperWall.SHEET):
		return ""
	var sheet: String = target.trim_prefix(PaperWall.SHEET)
	return str(_wall_words["contract"] if sheet.begins_with(PaperWall.CONTRACT) else _wall_words["look"]).format({"name": sheet_name(sheet)})


## A click on the wall. True when it was meant for a paper there.
func use_wall(wall: PaperWall, target: String) -> bool:
	if target == FixPlay.LIST:
		_game._places.errands.updates.open_list()
	elif target.begins_with(PaperWall.PIN):
		_put_up(wall, target.trim_prefix(PaperWall.PIN))
	elif target.begins_with(PaperWall.SHEET):
		open_wall_sheet(target.trim_prefix(PaperWall.SHEET))
	else:
		return false
	return true


## Any drawing of the firm's, from wherever the player is: it lies on top of what is open.
func open_wall_sheet(sheet: String) -> void:
	if sheet.begins_with(PaperWall.CONTRACT):
		_open_letter()
		return
	if sheet.begins_with(WallSheets.CALL):
		_open_call_drawing(sheet.trim_prefix(WallSheets.CALL))
		return
	_lay_on_top(_game._sketch_sheet, func() -> void: _game._sketch_sheet.show_sketch(sheet, _state))


## The same sheet as in Zeb's folder, with the one that was clicked on top and the others under it.
func _open_call_drawing(id: String) -> void:
	_game._zeb.drawings.show_drawings(_firm()["zeb"] as Dictionary, id)
	_show_sheet(_game._zeb.drawings)


## Whether nobody says anything, or is about to.
func _is_quiet() -> bool:
	return not _hud.is_writing() and _game._pending_line == "" and _game._next_line == "" and _game._remark == "" and _now() > maxf(_game._line_ends_at + 0.6, _game._line_ready_at) \
			and not _game._places.talks.is_on()


## Whoever comes in with a drawing in the pocket is told once where it goes. After that they know.
func _on_place_shown(place: String) -> void:
	if _told_pocket or WallSheets.pocket(_state).is_empty() or WallSheets.wall_place(_firm()) != place:
		return
	_told_pocket = true
	# The room is still behind the card. Then somebody may have something to say, and one thing is read at a time.
	var quiet: float = 0.0
	while quiet < POCKET_AFTER:
		await _game.get_tree().process_frame
		if not is_instance_valid(_game):
			return
		if _game._places.at != place and not _game._day_busy or WallSheets.pocket(_state).is_empty():
			_told_pocket = false
			return
		quiet = quiet + _game.get_process_delta_time() if not _game._day_busy and _game._open_sheet == null and _is_quiet() else 0.0
	_hud.say(str(_wall_words["pocket"]).format({"name": sheet_name(str(WallSheets.pocket(_state)[0]))}), POCKET_SECONDS)
	_game._line_ready_at = maxf(_game._line_ready_at, _now() + POCKET_SECONDS)


func _put_up(wall: PaperWall, sheet: String) -> void:
	var reply: Dictionary = _host.submit(PinSheetCommand.new(sheet))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 4.0)
		return
	var eyes: Node3D = _game._player.camera()
	wall.put_up(sheet, eyes.global_position - eyes.global_basis.z * 0.45 - eyes.global_basis.y * 0.25)
	_sounds.play_at("paper", wall.at(sheet), -5.0)
	await _game.get_tree().create_timer(PaperWall.PUT_UP * 0.85).timeout
	if is_instance_valid(wall):
		_sounds.play_at("paper_tear", wall.at(sheet), -14.0)


## A sheet that shows the state is drawn again when the state changes under it.
func _refresh_open_sheet() -> void:
	if _game._open_sheet == null or not _game._open_sheet.is_open:
		return
	if _game._open_sheet == _game._isp_sheet:
		_game._isp_sheet.call("show_offer", _game._isp, _firm())
	elif _game._open_sheet == _game._shop_sheet:
		_game._shop_sheet.call("show_list", _game._shop, _firm())
	elif _game._open_sheet == _game._cashbook_sheet:
		_game._cashbook_sheet.call("show_book", _firm())
	elif _game._open_sheet == _game._advert_sheet:
		_game._advert_sheet.call("show_advert", _game._advert, _firm())
	elif _game._open_sheet == _game._server_sheet:
		_show_other_server()
		_game._server_sheet.call("show_server", _server_at_hand())
	elif _game._open_sheet == _game._invoice_sheet:
		_game._invoice_sheet.call("show_invoice", _game._invoice_words, _firm_for_invoice())
	elif _game._open_sheet == _game._offer_sheet:
		_game._offer_sheet.show_offer(_state)
	elif _game._open_sheet == _game._switch_sheet:
		_game._switch_sheet.call("show_switch", (_state["devices"][_game._switch_at] as Dictionary).duplicate(true), _plugged_in_switch())
	elif _game._open_sheet == _game._power_sheet:
		_game._power_sheet.call("update_strip", _game._in_the_night.for_the_strip(), NightScene.plugs(_firm()["night"]), int(_firm()["night"]["capacity"]))
	elif _game._open_sheet == _game._router5_sheet:
		_game._router5_sheet.call("show_router", (_state["devices"][_game._router_at] as Dictionary).duplicate(true), _firm())
	elif _game._open_sheet is UpdateListSheet:
		_game._places.errands.updates.refresh_list()


func _on_fibre_order(plan_id: String) -> void:
	var reply: Dictionary = _host.submit(OrderFibreCommand.new(plan_id, NetworkSim.GARAGE, _game._isp_sheet.call("wants_extra")))
	_game._isp_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("paper", -4.0)
		if not bool(_firm()["fibre"]["fixed"]):
			_game._talk._friend_remark(_game._talk._online_line("plan_not_fixed", "say"))


func _on_plan_change(plan_id: String) -> void:
	var reply: Dictionary = _host.submit(ChangePlanCommand.new(plan_id, _game._isp_sheet.call("wants_extra")))
	_game._isp_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("paper", -4.0)
		if int(reply.get("lent", 0)) > 0:
			_game._talk._say_lent(int(reply["lent"]))
		else:
			_game._talk._friend_say(_game._talk._online_line("wait_plan", "say"), 0.8)


## One call to the shop at a time. A second click that lands where another button has
## just appeared (send back, then order again) is not a second call.
func _shop_on_the_line() -> bool:
	if _now() < _game._shop_quiet_until:
		return true
	_game._shop_quiet_until = _now() + 0.6
	return false


func _on_shop_order(item_id: String, site: String = NetworkSim.GARAGE) -> void:
	if _shop_on_the_line():
		return
	var reply: Dictionary = _host.submit(OrderItemCommand.new(item_id, site))
	_game._shop_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("mouse_click", -6.0)
		_game._talk._say_lent(int(reply.get("lent", 0)))


func _on_shop_return(order_id: int) -> void:
	if _shop_on_the_line():
		return
	var reply: Dictionary = _host.submit(ReturnItemCommand.new(order_id))
	_game._shop_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("mouse_click", -6.0)


func _on_router5_lan(ip: String, mask: String) -> void:
	var result: Dictionary = _host.submit(SetRouterLanCommand.new(_game._router_at, ip, mask))
	for other: String in _game._places.own_pcs():
		if bool(result["ok"]) and str(_state["devices"][other]["ports"]["eth0"]["ip"]) == str(_state["devices"][_game._router_at]["lan"]["ip"]):
			result["taken_by"] = str(_state["devices"][other]["name"])
	_game._router5_sheet.call("show_result", result)


func _on_router5_internet(mode: String, ip: String, mask: String, gateway: String) -> void:
	_game._router5_sheet.call("show_result", _host.submit(SetInternetCommand.new(_game._router_at, mode, ip, mask, gateway)))


func _on_router5_nat(on: bool) -> void:
	_game._router5_sheet.call("show_result", _host.submit(SetNatCommand.new(_game._router_at, on)))


func _on_router5_dhcp(on: bool, first: String, last: String) -> void:
	_game._router5_sheet.call("show_result", _host.submit(SetDhcpCommand.new(_game._router_at, on, first, last)))
	_game._talk._micke_reacts()


func _on_router5_lending(on: bool, first: String, last: String, minutes: int) -> void:
	_game._router5_sheet.call("show_result", _host.submit(SetDhcpCommand.new(_game._router_at, on, first, last, RouterNet.FIRST, minutes)))


## Who has an address of the router's, over its page.
func _open_lent_list() -> void:
	_lay_on_top(_lent_sheet, func() -> void: _lent_sheet.show_list(_state["devices"][_game._router_at] as Dictionary, _state))


func _on_lent_back(holder: String) -> void:
	var reply: Dictionary = _host.submit(FreeLeaseCommand.new(_game._router_at, holder))
	_lent_sheet.show_list(_state["devices"][_game._router_at] as Dictionary, _state)
	_lent_sheet.show_result(reply)


func _on_net(net_id: int, net: Dictionary) -> void:
	_game._router5_sheet.call("show_result", _host.submit(SetRouterNetCommand.new(_game._router_at, net_id, net)))


func _on_net_remove(net_id: int) -> void:
	_game._router5_sheet.call("show_result", _host.submit(RemoveRouterNetCommand.new(_game._router_at, net_id)))


func _on_route(id: int, to: String, mask: String, via: String, distance: int) -> void:
	_game._router5_sheet.call("show_result", _host.submit(SetRouteCommand.new(_game._router_at, id, to, mask, via, distance)))


func _on_route_remove(id: int) -> void:
	_game._router5_sheet.call("show_result", _host.submit(RemoveRouteCommand.new(_game._router_at, id)))


func _on_reach(from_id: int, to_id: int, on: bool) -> void:
	_game._router5_sheet.call("show_result", _host.submit(SetReachCommand.new(_game._router_at, from_id, to_id, on)))


func _on_vlan(id: int, vlan_name: String) -> void:
	_game._switch_sheet.call("show_result", _host.submit(SetVlanCommand.new(_game._switch_at, id, vlan_name)))


func _on_vlan_remove(id: int) -> void:
	_game._switch_sheet.call("show_result", _host.submit(RemoveVlanCommand.new(_game._switch_at, id)))


func _on_port_vlan(port: String, mode: String, vlan: int, allowed: Array) -> void:
	var reply: Dictionary = _host.submit(SetPortVlanCommand.new(_game._switch_at, port, mode, vlan, allowed))
	_game._switch_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("mouse_click", -8.0)


func _on_rule_add(rule: Dictionary) -> void:
	_game._router5_sheet.call("show_result", _host.submit(AddRuleCommand.new(_game._router_at, rule)))


func _on_rule_change(rule_id: int, rule: Dictionary) -> void:
	_game._router5_sheet.call("show_result", _host.submit(ChangeRuleCommand.new(_game._router_at, rule_id, rule)))


func _on_rule_remove(rule_id: int) -> void:
	_game._router5_sheet.call("show_result", _host.submit(RemoveRuleCommand.new(_game._router_at, rule_id)))


func _on_rule_move(rule_id: int, step: int) -> void:
	_game._router5_sheet.call("show_result", _host.submit(MoveRuleCommand.new(_game._router_at, rule_id, step)))


func _on_server_buy() -> void:
	if _shop_on_the_line():
		return
	var reply: Dictionary = _host.submit(BuyServerCommand.new())
	_game._advert_sheet.call("show_result", reply)
	if reply["ok"]:
		_game._talk._say_lent(int(reply.get("lent", 0)))


## The server with the address of its one port beside the rest, the way its screen shows it.
func _server_for_sheet() -> Dictionary:
	var server: Dictionary = (_state["devices"][GarageGame.SERVER] as Dictionary).duplicate(true)
	server["ip"] = str(server["ports"]["eth0"]["ip"])
	server["mask"] = str(server["ports"]["eth0"]["mask"])
	server["booted"] = _now() - _game._server_on_at
	return server


## The one whose front is up: the first, or the second with the address its page has.
func _server_at_hand() -> Dictionary:
	if not (_state["devices"] as Dictionary).has(_server_at):
		_server_at = GarageGame.SERVER
	if _server_at == GarageGame.SERVER:
		return _server_for_sheet()
	var server: Dictionary = (_state["devices"][_server_at] as Dictionary).duplicate(true)
	var port: Dictionary = server["ports"][str(server["page_port"])]
	server["ip"] = str(port["ip"])
	server["mask"] = str(port["mask"])
	return server


func _open_server(device_id: String) -> void:
	_server_at = device_id if (_state["devices"] as Dictionary).has(device_id) else GarageGame.SERVER
	_show_other_server()
	_game._server_sheet.call("show_server", _server_at_hand())
	_show_sheet(_game._server_sheet)


func _show_other_server() -> void:
	var other: String = Hosting.SECOND if _server_at == GarageGame.SERVER else GarageGame.SERVER
	var there: Dictionary = (_state["devices"] as Dictionary).get(other, {}) as Dictionary
	_game._server_sheet.call("set_other", {"id": other, "name": str(there["name"])} if (_state["devices"] as Dictionary).has(Hosting.SECOND) and not there.is_empty() else {})


func _on_server_chosen(device_id: String) -> void:
	_server_at = device_id
	_show_other_server()
	_game._server_sheet.call("change_server", _server_at_hand())
	if _server_at == GarageGame.SERVER:
		_devices[GarageGame.SERVER].call("show_screen", bool(_state["devices"][GarageGame.SERVER]["power"]))


func _on_server_power(on: bool) -> void:
	if _server_at != GarageGame.SERVER:
		_game._server_sheet.call("show_result", _game._work._power_second(on))
		return
	var by_hand: bool = str(_firm()["stop"].get("hands", "")) in [Upkeep.OPEN, Upkeep.IN]
	if on and not bool(_state["devices"][GarageGame.SERVER]["power"]):
		_game._server_on_at = _now()
	var reply: Dictionary = _host.submit(SetPowerCommand.new(on))
	if on and reply["ok"]:
		_devices[GarageGame.SERVER].call("start_up", _server_for_sheet(), _game._server_words)
	_game._server_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play_at("switch_relay", _devices[GarageGame.SERVER].global_position, -2.0)
	if reply["ok"] and by_hand:
		# There is something to see on the server itself, and the paper would lie over it.
		_close_sheet()
		_game._save()


func _on_server_address(ip: String, mask: String, gateway: String) -> void:
	_game._server_sheet.call("show_result", _host.submit(SetServerAddressCommand.new(ip, mask, gateway)))


func _on_second_page(ip: String, mask: String, gateway: String, port: String) -> void:
	_game._server_sheet.call("show_result", _host.submit(SetServerAddressCommand.new(ip, mask, gateway, _server_at, port)))


func _on_firm_name(firm_name: String) -> void:
	var reply: Dictionary = _host.submit(SetFirmNameCommand.new(firm_name))
	_game._name_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("paper", -4.0)
		_close_sheet()
		_game._talk._micke_say(str(_game._micke_words["named"]).format({"firm": str(_firm()["name"])}), true)


## What the invoices need: the firm, and how big the machine is that the next one is for.
func _firm_for_invoice() -> Dictionary:
	return _firm().merged({"machine": Guide.theirs(_state, str(_firm()["current"]))})


func _on_invoice_send(customer_id: String = "micke", note: String = "") -> void:
	var reply: Dictionary = _host.submit(SendInvoiceCommand.new(customer_id, note))
	_game._invoice_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("paper", -4.0)


func _on_clinic_invoice(kind: String) -> void:
	var reply: Dictionary = _host.submit(InvoiceClinicCommand.new(kind))
	_game._invoice_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("paper", -4.0)


func _on_care_invoice(kind: String) -> void:
	var reply: Dictionary = _host.submit(InvoiceCareCommand.new(kind))
	_game._invoice_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("paper", -4.0)


func _on_mill_invoice() -> void:
	var reply: Dictionary = _host.submit(InvoiceMillCommand.new())
	_game._invoice_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("paper", -4.0)


func _on_offer_send(contract: String, brings: Array) -> void:
	var reply: Dictionary = _host.submit(SendOfferCommand.new(contract, brings))
	_game._offer_sheet.show_result(reply)
	if reply["ok"]:
		_sounds.play("paper", -4.0)
		_game._talk._say_lent(int(reply.get("lent", 0)))


## The player's drawing of the clinic, pulled out from under the offer and laid on top of it.
func _on_offer_sketch() -> void:
	_lay_on_top(_game._sketch_sheet, func() -> void: _game._sketch_sheet.show_sketch(OutWork.CLINIC, _state))


func _on_line_order(plan_id: String, site: String) -> void:
	var reply: Dictionary = _host.submit(OrderFibreCommand.new(plan_id, site, _game._isp_sheet.call("wants_extra")))
	_game._isp_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("paper", -4.0)


## The first money: the player puts the stamp on the copy, and it stays on the wall.
func _on_invoice_stamp() -> void:
	if not Guide.waits_for_stamp(_state):
		return
	_sounds.play("rubber_stamp", -3.0)
	_host.submit(NoteSeenCommand.new(Guide.STAMPED))


## A letter from data/letters.json as a page to read: its heading first, and air between
## the paragraphs of a typed one.
func _as_paper(letter: Dictionary, kind: String) -> Dictionary:
	var lines: Array = []
	for line: Variant in letter["lines"] as Array:
		if kind == "typed" and not lines.is_empty():
			lines.append("")
		lines.append(line)
	return {"title": str(letter["heading"]), "kind": kind, "lines": lines}


func _on_extra_address() -> void:
	var reply: Dictionary = _host.submit(OrderExtraAddressCommand.new(_game._isp_sheet.call("extra_site")))
	_game._isp_sheet.call("show_result", reply)
	if reply["ok"]:
		_sounds.play("paper", -4.0)


func _on_second_address(ip: String) -> void:
	var reply: Dictionary = _host.submit(SetExtraAddressCommand.new(_game._router_at, ip))
	var at: String = str(_state["place"]["at"])
	var given: String = str(_firm()["fibre"]["extra"]["ip"]) if at == NetworkSim.GARAGE else str((((_firm()["lines"] as Dictionary).get(at, {}) as Dictionary).get("extra", {}) as Dictionary).get("ip", ""))
	if reply["ok"] and ip != "" and given != "" and Ip.parse(ip) != Ip.parse(given):
		reply["text"] = "The router has it now, but it is not ours. Gästrike Stadsnät gave us %s." % given
	_game._router5_sheet.call("show_result", reply)


## Yes or not yet, in the cash book.
func _on_own_pay(wants: bool) -> void:
	var reply: Dictionary = _host.submit(SetOwnPayCommand.new(wants))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play("pencil_line", -10.0)
	_game._save()


## The month's page is read, and the evening is over.
func _on_month_read() -> void:
	_host.submit(CloseChapterCommand.new())
	_close_sheet()
	_game._save()
	_game._evenings._end_day(-1)


func _build_sheets() -> void:
	_game._trace_sheet = TraceSheet.new()
	_game._router_sheet = RouterSheet.new()
	_game._note_sheet = NoteSheet.new()
	_game._jobs_sheet = JobsSheet.new()
	_game._pause = PauseMenu.new()
	_game._isp_sheet = IspSheetScript.new() as Sheet
	_game._shop_sheet = ShopSheetScript.new() as Sheet
	_game._cashbook_sheet = CashbookSheetScript.new() as Sheet
	(_game._cashbook_sheet as CashbookSheetScript).own_pay.asked.connect(_on_own_pay)
	_game._calendar_sheet = CalendarSheetScript.new() as Sheet
	_game._router5_sheet = Router5SheetScript.new() as Sheet
	_game._paper_sheet = PaperSheetScript.new() as Sheet
	_game._advert_sheet = AdvertSheetScript.new() as Sheet
	_game._server_sheet = ServerSheetScript.new() as Sheet
	_game._name_sheet = FirmNameSheetScript.new() as Sheet
	_game._invoice_sheet = InvoiceSheetScript.new() as Sheet
	_game._switch_sheet = SwitchSheet.new()
	_game._stop_sheet = StopSheetScript.new() as Sheet
	_game._month_sheet = MonthSheetScript.new() as Sheet
	_game._power_sheet = PowerSheetScript.new() as Sheet
	_game._offer_sheet = OfferSheet.new()
	_game._sketch_sheet = SketchSheet.new()
	_lent_sheet = LentSheet.new()
	_game._sheets = [_game._trace_sheet, _game._router_sheet, _game._jobs_sheet, _game._pause, _game._note_sheet, _game._isp_sheet, _game._shop_sheet,
			_game._cashbook_sheet, _game._calendar_sheet, _game._router5_sheet, _game._paper_sheet,
			_game._advert_sheet, _game._server_sheet, _game._name_sheet, _game._invoice_sheet, _game._stop_sheet, _game._month_sheet, _game._switch_sheet, _game._power_sheet,
			_game._offer_sheet, _game._sketch_sheet, _lent_sheet]
	for sheet: Sheet in _game._sheets:
		_game._ui.add_child(sheet)
		sheet.opened.connect(_on_sheet_opened.bind(sheet))
		sheet.closed.connect(_on_sheet_closed.bind(sheet))
	_game._trace_sheet.show_in_room.connect(_game._traces._on_show_in_room)
	_game._trace_sheet.note_requested.connect(_open_note)
	_game._router_sheet.note_requested.connect(_open_note)
	_game._router_sheet.apply_requested.connect(_on_router_apply)
	_game._pause.resume_requested.connect(_close_sheet)
	_game._pause.start_screen_requested.connect(_game._to_the_start_screen)
	_game._pause.copy_requested.connect(_game._save_copy)
	_game._pause.save_here_requested.connect(_game._save_over_the_other)
	_game._pause.own_save = GarageGame.save_path
	_game._pause.quit_requested.connect(_game._quit)
	_game._pause.graphics_changed.connect(_game._on_graphics_changed)
	_game._pause.sensitivity_changed.connect(_game._on_sensitivity_changed)
	_game._pause.connect("guidance_changed", _game._on_guidance_changed)
	_game._pause.connect("save_requested", _game._save.bind(true))
	_game._pause.set_saved_text("Saved by itself at the end of each day and after each step.")
	_game._isp_sheet.connect("order_requested", _on_fibre_order)
	_game._isp_sheet.connect("change_requested", _on_plan_change)
	_game._isp_sheet.connect("line_requested", _on_line_order)
	_game._isp_sheet.connect("note_requested", _open_note)
	_game._offer_sheet.send_requested.connect(_on_offer_send)
	_game._offer_sheet.sketch_requested.connect(_on_offer_sketch)
	_game._shop_sheet.connect("order_requested", _on_shop_order)
	_game._shop_sheet.connect("order_to_requested", _on_shop_order)
	_game._shop_sheet.connect("return_requested", _on_shop_return)
	_game._calendar_sheet.connect("end_day_requested", _game._evenings._end_day)
	_game._router5_sheet.connect("lan_requested", _on_router5_lan)
	_game._router5_sheet.connect("internet_requested", _on_router5_internet)
	_game._router5_sheet.connect("nat_requested", _on_router5_nat)
	_game._router5_sheet.connect("note_requested", _open_note)
	_game._router5_sheet.connect("page_shown", _game._steps._refresh_guide)
	_game._router5_sheet.connect("dhcp_requested", _on_router5_dhcp)
	_game._router5_sheet.connect("lending_requested", _on_router5_lending)
	_game._router5_sheet.connect("lent_list_requested", _open_lent_list)
	_lent_sheet.take_back_requested.connect(_on_lent_back)
	_lent_sheet.closed.connect(func() -> void:
		if _game._router_at == "s_box" and not (_state["firm"]["seen"] as Dictionary).has(SchoolWork.LIST_READ):
			_host.submit(NoteSeenCommand.new(SchoolWork.LIST_READ)))
	_lent_sheet.whose_requested.connect(func(holder: String) -> void: _lent_sheet.show_whose(_host.submit(SayCommand.new("agneta", holder))))
	_game._router5_sheet.connect("rule_add_requested", _on_rule_add)
	_game._router5_sheet.connect("net_requested", _on_net)
	_game._router5_sheet.connect("net_remove_requested", _on_net_remove)
	_game._router5_sheet.connect("reach_requested", _on_reach)
	_game._router5_sheet.connect("route_requested", _on_route)
	_game._router5_sheet.connect("route_remove_requested", _on_route_remove)
	_game._switch_sheet.connect("vlan_set_requested", _on_vlan)
	_game._switch_sheet.connect("vlan_remove_requested", _on_vlan_remove)
	_game._switch_sheet.connect("port_vlan_requested", _on_port_vlan)
	_game._switch_sheet.connect("note_requested", _open_note)
	_game._router5_sheet.connect("rule_remove_requested", _on_rule_remove)
	_game._router5_sheet.connect("rule_change_requested", _on_rule_change)
	_game._router5_sheet.connect("rule_move_requested", _on_rule_move)
	_game._advert_sheet.connect("buy_requested", _on_server_buy)
	_game._advert_sheet.connect("sounded", _sounds.play)
	_game._server_sheet.connect("power_requested", _on_server_power)
	_game._server_sheet.connect("address_requested", _on_server_address)
	_game._server_sheet.connect("address_on_port_requested", _on_second_page)
	_game._server_sheet.connect("server_chosen", _on_server_chosen)
	_game._server_sheet.connect("note_requested", _open_note)
	_game._server_sheet.connect("boot_skipped", func() -> void:
		_game._server_on_at = -INF
		_devices[GarageGame.SERVER].call("skip_start"))
	_game._name_sheet.connect("name_chosen", _on_firm_name)
	_game._invoice_sheet.connect("send_requested", _on_invoice_send)
	_game._invoice_sheet.connect("clinic_send_requested", _on_clinic_invoice)
	_game._invoice_sheet.connect("mill_send_requested", _on_mill_invoice)
	_game._invoice_sheet.connect("care_send_requested", _on_care_invoice)
	_game._invoice_sheet.connect("note_requested", _open_note)
	_game._invoice_sheet.connect("stamp_requested", _on_invoice_stamp)
	_game._stop_sheet.connect("stop_requested", _game._work._on_stop)
	_game._stop_sheet.connect("cancel_requested", _game._work._on_stop_cancel)
	_game._stop_sheet.connect("note_requested", _open_note)
	_game._month_sheet.connect("go_on_requested", _on_month_read)
	_game._power_sheet.connect("plug_requested", _game._in_the_night._on_plug)
	_game._power_sheet.connect("note_requested", _open_note)
	_game._isp_sheet.connect("extra_requested", _on_extra_address)
	_game._router5_sheet.connect("second_address_requested", _on_second_address)


func _show_sheet(sheet: Sheet) -> void:
	if _game._open_sheet != null and _game._open_sheet != sheet:
		_game._open_sheet.close_sheet()
	_game._open_sheet = sheet
	if not sheet.is_open:
		sheet.open_sheet()


## The sheets that are worked in step by step, with the task and his voice beside them.
func _keeps_column(sheet: Sheet) -> bool:
	return sheet in [_game._router_sheet, _game._router5_sheet, _game._server_sheet, _game._switch_sheet] or sheet.has_meta("keeps_column")


func _close_sheet() -> void:
	if _game._under_note != null:
		var under: Sheet = _game._under_note
		_game._under_note = null
		under.close_sheet()
	if _game._open_sheet != null:
		_game._open_sheet.close_sheet()


func _on_sheet_opened(sheet: Sheet) -> void:
	# One sheet at a time. A note or a drawing opened from a sheet lies on top of it.
	if not _lies_on_top(sheet):
		_game._under_note = null
	for other: Sheet in _game._sheets:
		if other != sheet and other != _game._under_note and other.is_open:
			other.close_sheet()
	_game._open_sheet = sheet
	sheet.left_room = _hud.column_room() / sheet.get_global_transform().get_scale().x if _keeps_column(sheet) else 0.0
	sheet.refit()
	if sheet == _game._server_sheet and _server_at == GarageGame.SERVER:
		_devices[GarageGame.SERVER].call("show_screen", bool(_state["devices"][GarageGame.SERVER]["power"]))
	# Nothing sticks out from behind the paper. The router sheet is small, and its
	# numbers are on the note, so the column stays beside it.
	_hud.visible = _keeps_column(sheet)
	_hud.set_side(true)
	_hud.set_dot(false)
	_game._marks.visible = false
	if _keeps_column(sheet):
		_game._steps._refresh_guide()
	_player.can_look = false
	_player.can_walk = false
	Pointer.let_go()
	_sounds.play("paper", -6.0)


func _on_sheet_closed(sheet: Sheet) -> void:
	if _game._open_sheet != sheet:
		return
	if _lies_on_top(sheet) and _game._under_note != null:
		var back: Sheet = _game._under_note
		_game._under_note = null
		_on_sheet_opened(back)
		back.uncover()
		return
	_game._open_sheet = null
	if _game._check_again_at < INF:
		_game._talk._friend_check()
	if _game._intro_up:
		_game._evenings._end_intro()
	_hud.visible = true
	_hud.set_side(_game._mode == GarageGame.Mode.SEATED)
	_game._steps._refresh_guide()
	_game._sheet_closed_frame = Engine.get_process_frames()
	# Going home closes the calendar. The evening is over: nothing is handed back yet.
	_player.can_look = not _game._day_busy
	_player.can_walk = not _game._day_busy
	_sounds.play("paper", -10.0)
	if _game._mode == GarageGame.Mode.WALK:
		_hud.set_dot(not _game._day_busy)
		Pointer.hold()
	else:
		_game._monitors[_game._seated_at].screen.focus_wanted()


func _open_trace() -> void:
	if _game._last_ping.is_empty():
		return
	_game._trace_sheet.show_result(_game._last_ping, not _game._last_ping.has("meant") and not _game._traces._flag_devices(_game._last_ping).is_empty())
	_show_sheet(_game._trace_sheet)


func _open_note(note_id: String) -> void:
	_lay_on_top(_game._note_sheet, func() -> void: _game._note_sheet.open_note(note_id))


func _lies_on_top(sheet: Sheet) -> bool:
	return sheet == _game._note_sheet or sheet == _game._sketch_sheet or sheet == _lent_sheet


## Show something over the sheet that is open. That one is back, with everything typed in it, when this is put away.
func _lay_on_top(sheet: Sheet, show: Callable) -> void:
	if _game._open_sheet != null and not _lies_on_top(_game._open_sheet) and _game._open_sheet.is_open:
		_game._under_note = _game._open_sheet
		_game._open_sheet.cover()
		_game._open_sheet = sheet
	show.call()
	_show_sheet(sheet)


func _on_router_apply(port_name: String, ip: String, mask: String) -> void:
	var result: Dictionary = _host.submit(SetRouterPortCommand.new(port_name, ip, mask))
	if result["ok"]:
		_game._router_sheet.show_applied((_state["devices"]["router"] as Dictionary).duplicate(true))
	else:
		_game._router_sheet.show_problem(port_name, str(result.get("field", "")), str(result.get("text", "")))
