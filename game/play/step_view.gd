class_name StepView
extends GamePart
## The current step everywhere it shows: the card, the yellow note, the yellow tags in the room,
## and what is pointed at on the PCs and in the sheets.

const THING_MARKS: Dictionary = {"mail": "read this", "leaflet": "the leaflet", "pricelist": "the price list",
		"calendar": "the calendar", "advert": "the advert", "puck": "take the puck", "invoice": "blank invoices", "network": "the new boxes",
		"cashbook": "the cash book", "parts": "the parts", "shelf": "the shelf", "tyre_note": "read this", "paper_letter": "read this", "invoice_copy": "stamp this",
		"offer": "the offer", "log": "read this", "catalogue": "read this", "letter_eva": "read this", "box": "pick this up"}

var _now_marked: Array[Dictionary] = []


## Put the current step everywhere it shows: the card, the note with his numbers, the
## marks in the room, the PC's screen and the router sheets.
## What comes next with an update, when the player sits at that computer or stands beside it: {"where", "ask"}, or {}. See GuideUpdates.
func at_an_update(where: String = "") -> Dictionary:
	var seat: String = _game._seated_at if _game._mode == GarageGame.Mode.SEATED else ""
	var box: String = ""
	var monitor: MonitorScreen = _game._monitors.get(seat)
	if monitor != null:
		var window: UpdateWindow = UpdateWindow.on(monitor.screen)
		box = GuideUpdates.DARK if monitor.is_restarting else window.moment() if window != null else ""
	var play: PlacePlay = _game._places.play()
	return GuideUpdates.texts(_state, _game._guide_step, {"seat": seat, "box": box, "at_it": play != null and play.is_beside(GuideUpdates.saw())}, where)


func _refresh_guide() -> void:
	if _state.is_empty() or _game._guide_step == "" or _night.is_starting() or _game._lifting:
		return
	if _game._check_again_at < INF and _game._open_sheet != null:
		return  # he is waiting for the player to finish, and the card waits with him
	_game._reached = maxi(_game._reached, Guide.stage(_game._guide_step))
	var target: Dictionary = Guide.targets(_state)
	var unread: bool = _game._talk._step_line("unread_seated") != "" and _game._mail._has_unread() and not (_game._talk._morning_after() and _game._mode != GarageGame.Mode.SEATED)
	if (str(target["kind"]) == "thing" or _game._guide_step == "box_here") and (unread or _game._talk._morning_after()) and GuideSites.has_mail_here(_state):
		# The mail first, on the screen that is here, and the mark is where the card says.
		var screen: String = "pc1" if _game._places.is_garage() else OutWork.OFFICE_PC
		target = {"kind": "pc", "device": screen, "window": "mail", "field": ""}
	var kind: String = str(target["kind"])
	_game._wanted_thing = str(target["thing"]) if kind == "thing" else ""
	_game._wanted_device = kind if kind in ["router5", "switch", "server"] else ""
	var where: String = _game._talk._step_line("where")
	var where_now: String = _game._places.play().step_where(_game._guide_step) if _game._places.play() != null else ""
	if where_now != "":
		where = where_now
	if _game._open_sheet != null and _game._open_sheet.has_meta("card"):
		where = str(_game._open_sheet.get_meta("card"))  # the page is the way to do it
	elif _game._open_sheet != null and (kind == "pc" or (kind in ["cable", "carry", "micke", "thing", "map", "person"] and _game._desk._keeps_column(_game._open_sheet))):
		where = "Close this first. " + where
	elif _game._open_sheet != null and _game._desk._keeps_column(_game._open_sheet) and _game._wanted_device != "":
		var page: Sheet = {"router5": _game._router5_sheet, "switch": _game._switch_sheet, "server": _game._server_sheet}[kind]
		where = _on_the_page(where) if _game._open_sheet == page else "Close this first. " + where
	if _game._carry != null and _game._guide_step == "box_here":
		where = _game._talk._step_line("carried_where")
	elif unread:
		where = _game._talk._step_line("unread_where")
	if _game._mode == GarageGame.Mode.SEATED and unread:
		where = _game._talk._step_line("unread_seated")
	elif _game._mode == GarageGame.Mode.SEATED:
		# Said for the way there. Whoever sits here needs the rest of it, or the way out.
		where = where.trim_prefix("Click your monitor to sit down. ")
		var from_here: String = _game._places.play().seated_where(_game._guide_step) if _game._places.play() != null else ""
		if from_here != "":
			where = from_here
		elif _game._talk._step_line("where_seated") != "":
			where = _game._talk._step_line("where_seated")
		elif kind in ["cable", "router", "router5", "switch", "server", "carry", "thing", "micke", "map", "person"]:
			where = "Press Esc to stand up. " + where
	if not unread and _game._open_sheet == null:
		where = str(at_an_update(where).get("where", where))
	var task: String = _game._talk._step_line("task")
	var mail_from: String = Talk.sender_of(_game._talk._waiting_mail())
	if mail_from != "" and _game._open_sheet == null and _game._carry == null and not _night.is_on():
		where = SiteLines.with_mail(_state, _game._guide_step, "where_seated" if _game._mode == GarageGame.Mode.SEATED else "where", where, mail_from)
		task = SiteLines.with_mail(_state, _game._guide_step, "task", task, mail_from)
		if GuideSites.is_idle(_game._guide_step):
			target = {"kind": "pc", "device": "pc1" if _game._places.is_garage() else OutWork.OFFICE_PC, "window": "mail", "field": ""}
			kind = "pc"
	if _game._held != null and not _night.is_on() and _game._guide_step != "last_give":
		# Whatever comes first in his order, the card is about the cable in the player's hand.
		where = _game._talk._lines().in_hand(_game._held_fixed_port) if _game._places.is_garage() else _game._places.held_line(_game._held_fixed_port, _game._held_was_in)
		var goes: Dictionary = Guide.held_target(_state, _game._held_fixed_port)
		target = goes if not goes.is_empty() else {"kind": "none"}
		kind = str(target["kind"])
	elif not _game._places.is_garage() and _game._places.play() != null and _game._places.play().card_line() != "":
		where = _game._places.play().card_line()
	if _game._carry != null or _game._puck_held:
		where = _carried_where(target)
	if _game._mode == GarageGame.Mode.SEATED and _game._open_sheet == null and _game._monitors.has(_game._seated_at) and _game._monitors[_game._seated_at].screen.is_mail_open():
		where = SiteLines.in_open_mail(where)
	var middle: Dictionary = _game._places.play().in_the_middle_of() if _game._places.play() != null else _game._places.outing.quiet_card(target)
	_hud.set_step(str(middle.get("task", task)), str(middle.get("where", where)), _game._places.outing.foot())
	if middle.has("note"):
		_hud.set_facts(str(middle["note"]).split("\n\n", false), {})
	else:
		_hud.set_facts(_game._talk._lines().note(_game._guide_step), {} if Guide.is_online(_game._guide_step) else Guide.compare(_state))
	if _game._reached >= 3:
		_hud.set_note("")
	else:
		# Nobody walks from a chair, and the paper would lie on the screen's buttons.
		_hud.set_note(GarageGame.KEYS_NOTE if _game._mode == GarageGame.Mode.WALK else "")
	var shown: bool = GameSettings.guidance or _game._carry != null
	for device_id: String in _game._monitors:
		var screen: PcScreen = _game._monitors[device_id].screen
		screen.set_guidance(shown)
		if kind == "pc" and str(target["device"]) == device_id:
			var field: String = str(target["field"])
			screen.set_attention(str(target["window"]), _game._wrong_field if _game._wrong_field != "" and str(target["window"]) == "settings" else field)
		elif _game._guide_step == "online_done" and device_id == "pc1":
			screen.set_attention("mail")
		else:
			screen.set_attention("")
	_game._router_sheet.set_wanted_port(str(target["port"]) if shown and kind == "router" else "")
	# In another place it is one device of several, and the page that is open is of the one that was clicked last.
	var on_its_page: bool = kind == "router5" or (kind == "device" and target.has("field") and str(target["device"]) == _game._router_at)
	_game._router5_sheet.call("set_wanted", str(target["field"]) if shown and on_its_page else "", int(target.get("rule", -1)), _cross_wanted())
	_game._switch_sheet.call("set_wanted", str(target["field"]) if shown and kind == "switch" else "")
	_game._server_sheet.call("set_wanted", ("power" if _game._guide_step in ["power_server", "fit_off", "fit_on", "move_off", "move_on"] else "address") if shown and kind == "server" else "")
	_game._marks.visible = shown and _game._mode == GarageGame.Mode.WALK and _game._open_sheet == null and not _game._day_busy and _game._places.paper_prompt().is_empty()
	# The card, and the yellow note that hangs under it on some steps: neither a tag nor a dot may lie behind them.
	var corner: Rect2 = _hud.card_rect()
	var note: Control = _hud.get("_sticky") as Control
	if corner.has_area() and note.is_visible_in_tree():
		corner = corner.merge(note.get_global_rect())
	_game._marks.set("keep_off", corner)
	_game._marks.set("behind_a_wall", _game._places.outing.mark("behind_a_wall"))
	var room_marks: Array[Dictionary] = _room_marks(target)
	_now_marked = room_marks
	_game._marks.call("show_marks", room_marks)
	_game._wanted_ports.clear()
	for mark: Dictionary in room_marks:
		if str(mark.get("kind", "")) == "port":
			_game._wanted_ports.append_array(mark["targets"] as Array)


## What the yellow tags point at now.
func marks_now() -> Array[Dictionary]:
	return _now_marked


## The same words for somebody who has the page open already: without the way to it.
func _on_the_page(where: String) -> String:
	var way := RegEx.create_from_string("^Click the (?:new )?(?:router|switch|server)(?: on the shelf|, away from its ports| and use the little screen at the front)?(?:, then ([^.]+?)| and open the (?:page )?([^.]+?)(?: page)?)?\\. (?:On the page that opens, c)?")
	var found: RegExMatch = way.search(where)
	if found == null:
		return where
	var rest: String = where.substr(found.get_end())
	if found.get_string().ends_with("opens, c"):
		rest = "C" + rest
	var page: String = found.get_string(1) + found.get_string(2)
	return rest if page == "" or page == str(_game._router5_sheet.call("page_name")) else "Click %s at the top. %s" % [page, rest]


## What the card says to somebody who has picked the thing up already: where it goes.
func _carried_where(target: Dictionary) -> String:
	var its_step: bool = _game._puck_held or (str(target["kind"]) == "carry" and int(target.get("order", -1)) == _game._carry_order)
	var words: String = _game._talk._step_line("carried_where") if its_step else ""
	return words if words != "" else _game._talk._online_line("carried", "where", {"thing": "the server" if _game._carry_item in ["t140", "g240"] else "the box"})


## The two networks whose cross the step is about: from, to.
func _cross_wanted() -> PackedStringArray:
	if not _game._guide_step in ["net_reach", "net_open"]:
		return PackedStringArray()
	var values: Dictionary = Guide.net_values(_state)
	return PackedStringArray([str(values["from_net"]), str(values["to_net"])])


func _mouths(port_ids: Array) -> Array:
	var mouths: Array = []
	for port_id: Variant in port_ids:
		var parts: PackedStringArray = str(port_id).split("/")
		mouths.append(_devices[parts[0]].hand(parts[1]))
	return mouths


## The marks for a step: first where to start, then where to go. With a cable in the
## hand only the other end is marked.
func _room_marks(target: Dictionary) -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	if _game._carry != null:
		# Whatever the step is about, somebody with a box in their hands wants to put it down.
		var there: Vector3 = _game._place_spots[str(GarageGame.BOXES[_game._carry_item]["device"])].global_position + Vector3(0, 0.08, 0)
		return [{"text": ("2  " if str(target["kind"]) == "carry" and _game._guide_step != "box_here" else "") + str({"t140": "put it down here", "g240": "put it down here", "shelf": "put it up here"}.get(_game._carry_item, "unpack it here")), "at": there}]
	var letter: Dictionary = _game._places.spring.mark(target).merged(_game._places.price.mark(target)).merged(_game._places.race.mark(target))
	if not letter.is_empty():
		return [letter]
	if _game._zeb.is_quiet(target):
		return marks
	var call: Dictionary = _game._zeb.mark(target)
	if not call.is_empty():
		return [call]
	var errand: Dictionary = _game._errands.mark(target)
	if not errand.is_empty():
		return [errand]
	var play: PlacePlay = _game._places.play()
	if play != null:
		var there: Array[Dictionary] = play.marks_for(target)
		if not there.is_empty():
			return there
	if not _game._places.is_garage():
		# Nothing in the garage is pointed at from somewhere else.
		if play == null or (str(target["kind"]) == "pc" and not play.owns(str(target["device"]))) \
				or (str(target["kind"]) == "cable" and ((target["from"] as Array).is_empty() or not play.owns(str(target["from"][0]).get_slice("/", 0)))):
			return marks
	elif str(target["kind"]) == "map":
		return [_game._places.outing.mark_for_door()]
	elif str(target.get("thing", "")) == "phone" and not _night.is_on():
		return [_game._places.outing.mark_for_phone()]
	match str(target["kind"]):
		"cable":
			var from: Array = target["from"]
			var to: Array = target["to"]
			if (from + to).any(func(port_id: Variant) -> bool: return not _game._has_socket(str(port_id))):
				return marks
			var group: bool = bool(target["to_group"]) and to.size() > 1
			if _game._held == null:
				marks.append({"text": "1  pull this plug" if bool(target["pull"]) else "1  start here", "mouths": _mouths(from), "around": _around_port(from), "kind": "port", "targets": from})
				if to.is_empty() and bool(target["pull"]):
					marks[0]["text"] = "pull this plug"
				elif not to.is_empty() and bool(target["pull"]) and _game._mouth(str(from[0])).origin.distance_to(_game._mouth(str(to[0])).origin) < 0.25:
					# Side by side the two tags would lie on top of each other. The second comes when the plug is out.
					marks[0]["text"] = "pull this plug"
				elif not to.is_empty():
					marks.append({"text": "2  then any free port" if group else "2  then here", "mouths": _mouths(to), "around": _around_port(to), "kind": "port", "targets": to, "free": group})
			elif from.has(_game._held_fixed_port) and not to.is_empty():
				# The new server's two sockets are low down. A tag under the pair of them would lie on the floor, so it stands over the
				# server and points at the first one that is free. The other one can be clicked as well.
				var shown: Array = to.slice(0, 1) if not group and str(to[0]).begins_with(Hosting.SECOND + "/") else to
				marks.append({"text": "any free port here" if group else "plug it in here", "mouths": _mouths(shown), "around": _around_port(shown), "kind": "port", "targets": to, "free": group})
			elif to.has(_game._held_fixed_port):
				marks.append({"text": "plug it in here", "mouths": _mouths(from), "around": _around_port(from), "kind": "port", "targets": from})
			for mark: Dictionary in marks:
				if play != null and (mark["targets"] as Array).size() == 1:
					_over_the_top(mark)
		"pc" when _game._monitors.has(str(target["device"])):
			marks.append({"text": "sit down here", "at": _game._monitors[str(target["device"])].top_edge(), "kind": "pc", "targets": [str(target["device"])]})
		"router":
			marks.append({"text": "click the router", "at": _devices["router"].flag_position(), "around": _around(_devices["router"]), "kind": "router", "targets": _targets_of("router")})
		"router5" when play == null:
			marks.append({"text": "click this router" if GuideSites.is_on(_state) else "click the new router", "at": _devices[GarageGame.NEW_ROUTER].flag_position(), "around": _around(_devices[GarageGame.NEW_ROUTER]), "kind": "router5", "targets": _targets_of("router5")})
		"switch" when play == null:
			marks.append({"text": "click the switch", "at": _devices["switch"].flag_position(), "around": _around(_devices["switch"]), "kind": "switch", "targets": _targets_of("switch")})
		"thing" when play == null:
			var thing: String = str(target["thing"])
			if not _night.mark_for(thing).is_empty():
				marks.append(_night.mark_for(thing))
			elif thing == "puck" and _game._puck_held:
				marks.append({"text": "under this corner", "at": _game._puck_spot.global_position + Vector3(0, 0.04, 0)})
			elif _things.has(thing):
				marks.append({"text": str(THING_MARKS.get(thing, "here")), "at": _things[thing].global_position + Vector3(0, 0.06, 0), "around": _around(_things[thing])})
		"server":
			marks.append({"text": "the parts go in here" if _game._guide_step == "fit_in" else "click the server", "at": _devices[GarageGame.SERVER].flag_position(), "around": _around(_devices[GarageGame.SERVER]), "kind": "server", "targets": _targets_of("server")})
		"device" when _devices.has(str(target.get("device", ""))):
			var dev_id: String = str(target["device"])
			var is_second: bool = dev_id == Hosting.SECOND  # both servers are clicked as a "server", so it is told apart by its id
			var free: Array = _free_sockets_of(dev_id) if is_second and _game._guide_step == "lamp_server" else []
			if free.size() == 2:
				# It has no cable at all yet, and that comes first. The sockets are framed, and the tag says which side they are on.
				return [{"text": "port 1 and port 2, at the back", "mouths": _mouths(free), "over": (_devices[dev_id] as Server2View).back_edge(),
						"around": _around(_devices[dev_id]), "kind": "port", "targets": free, "free": true}]
			marks.append({"text": "the new server" if is_second else "click here", "at": _devices[dev_id].flag_position(), "around": _around(_devices[dev_id]),
					"kind": "server" if is_second else dev_id, "targets": [dev_id] if is_second else _targets_of(dev_id)})
		"micke":
			marks.append({"text": "take the form" if _game._guide_step == "name_firm" else "talk to him", "at": _game._micke.global_position + Vector3(0, 2.0, 0), "kind": "micke", "targets": _targets_of("micke")})
		"carry":
			if _game._carry == null:
				# Only the box this step is about, when the other one stands there too.
				for raw: Variant in _firm()["orders"] as Array:
					var order: Dictionary = raw as Dictionary
					if int(order["id"]) == int(target.get("order", -1)) and GarageGame.BOXES.has(str(order["item"])):
						var wanted_box: Node3D = _game._boxes.get(str(GarageGame.BOXES[str(order["item"])]["box"])) as Node3D
						if wanted_box != null and wanted_box.visible:
							# On the evening it comes nothing has to be done about it: the tag only shows where it is.
							marks.append({"text": "what you ordered" if _game._guide_step == "box_here" else "1  pick this up", "at": wanted_box.global_position + Vector3(0, 0.2, 0), "around": _around(wanted_box)})
	return marks


## The sockets of this device that have no cable in them.
func _free_sockets_of(id: String) -> Array:
	var out: Array = []
	for port_name: String in _devices[id].port_names:
		if int(_game._port_info("%s/%s" % [id, port_name]).get("cable_id", -1)) == -1:
			out.append("%s/%s" % [id, port_name])
	return out


## The socket of a computer against a wall cannot be seen. Its tag points at the edge of the case over it, on the
## far side, and says so, as the card does. A laptop has its socket on the side.
func _over_the_top(mark: Dictionary) -> void:
	var id: String = str((mark["targets"] as Array)[0]).get_slice("/", 0)
	if str(_state["devices"].get(id, {}).get("kind", "")) != "pc":
		return
	var case: AABB = _devices[id].case_box()
	var mouth: Vector3 = _devices[id].global_transform.affine_inverse() * (mark["mouths"][0] as Transform3D).origin
	var out: Vector3 = (_devices[id].global_transform.basis.inverse() * (mark["mouths"][0] as Transform3D).basis.z).normalized()
	if absf(out.x) > absf(out.z):
		mark["over"] = _devices[id].global_transform * Vector3(case.end.x if out.x > 0.0 else case.position.x, case.end.y, mouth.z)
		mark["text"] = str(mark["text"]) + ", on the side"
		return
	mark["over"] = _devices[id].global_transform * Vector3(case.get_center().x, case.end.y, clampf(mouth.z, case.position.z, case.end.z))
	mark["text"] = str(mark["text"]) + ", at the back"


## The corners of what can be seen of a thing, so that its tag is not hung over it. Leads that
## go to it from somewhere else do not count.
func _around(node: Node3D) -> PackedVector3Array:
	var into: Transform3D = node.global_transform.affine_inverse()
	var box := AABB()
	var parts: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		parts.append(node)
	for part: Node in parts:
		var mesh := part as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree() or mesh is CableRun or mesh.name in [&"Spill", &"PowerAdapter"]:
			continue
		var here: AABB = (into * mesh.global_transform) * mesh.get_aabb()
		box = here if not box.has_volume() else box.merge(here)
	var corners := PackedVector3Array()
	for i: int in 8:
		corners.append(node.global_transform * box.get_endpoint(i))
	return corners


## The same for the device that one socket is on. A whole row of sockets has its tag under it.
func _around_port(port_ids: Array) -> PackedVector3Array:
	if port_ids.size() == 1 and str(_state["devices"][str(port_ids[0]).get_slice("/", 0)]["kind"]) == "panel":
		return PackedVector3Array()   # the wall sockets of a whole house are one device
	return _around(_devices[str(port_ids[0]).get_slice("/", 0)]) if port_ids.size() == 1 else PackedVector3Array()


## Everything of this kind that can be pressed in the room.
func _targets_of(kind: String) -> Array:
	var out: Array = []
	for node: Node in _game.get_tree().get_nodes_in_group("interactable"):
		if (node as Interactable).kind == kind:
			out.append((node as Interactable).target)
	return out
