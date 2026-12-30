class_name GarageRoom
extends GamePart
## What is in the garage: finds the things in the scene, shows those the state says are there and
## makes them possible to click.

## Things in the room that open a sheet: what the guide calls them, and their node.
const THINGS: Dictionary = {"mail": "MickeMail", "leaflet": "Leaflet", "pricelist": "PriceList",
		"cashbook": "CashBook", "calendar": "WallCalendar", "letter": "IspLetter",
		"advert": "Advert", "puck": "Puck", "invoice": "InvoicePad", "invoice_copy": "InvoiceCopy",
		"parts": "ShopBoxParts", "network": "NetBoxes", "shelf": "Firm/WallShelf", "tyre_note": "TyreNote", "paper_letter": "Firm/Letter",
		"offer": "Firm/Offer", "letter_eva": "Firm/EvaLetter"}
const SKIS_GONE := 80            ## a week without snow
const SHOVEL_GONE := 95
const HOSE_OUT := 104            ## the second weekend in May
const MUG_MOVES := 14


## Jocke's screen is in plain view. Looking at it says whose it is.
func _mark_his_pc() -> void:
	var monitor: MonitorScreen = _game._monitors["pc2"]
	var spot := Interactable.new()
	spot.kind = "his_pc"
	spot.target = "pc2"
	spot.radius = 0.19
	spot.reach = 2.8
	spot.name = "HisScreen"
	_game.add_child(spot)
	spot.global_position = monitor.centre()


## A thing by its name, or by its path where two things share a name.
func _find_thing(place: String) -> Node3D:
	return (_game.get_node_or_null(place) if place.contains("/") else _game.find_child(place, true, false)) as Node3D


## The papers, the calendar, the boxes and the new devices, found by name. Each gets the
## kind of interaction the game expects, whatever the scene gave it.
func _find_things() -> void:
	for thing: String in THINGS:
		var node: Node3D = _find_thing(str(THINGS[thing]))
		if node == null:
			push_error("The garage has no node called %s." % str(THINGS[thing]))
			continue
		_things[thing] = node
		_spot_on(node, "thing", thing, 0.17)
	for item: String in GarageGame.BOXES:
		var entry: Dictionary = GarageGame.BOXES[item]
		var box_name: String = str(entry["box"])
		var box: Node3D = _game.find_child(box_name, true, false) as Node3D
		if box != null and not _game._boxes.has(box_name):
			_game._boxes[box_name] = box
			_game._box_homes[box_name] = box.global_transform
			_spot_on(box, "box", box_name, 0.24)
		var device_id: String = str(entry["device"])
		var holder: Node3D = _find_thing("Firm/WallShelf") if device_id == GarageGame.SHELF else _devices.get(device_id) as Node3D
		if holder != null and not _game._place_spots.has(device_id):
			# Where the device will stand. Only there while its box is being carried.
			var spot := Interactable.new()
			spot.kind = "place"
			spot.target = device_id
			spot.radius = 0.3
			spot.reach = 2.1
			spot.priority = 0
			spot.enabled = false
			_game.add_child(spot)
			spot.global_position = holder.global_position + Vector3(0, 0.03, 0)
			_game._place_spots[device_id] = spot
	if _devices.has(GarageGame.NEW_ROUTER):
		_spot_on(_devices[GarageGame.NEW_ROUTER], "router5", GarageGame.NEW_ROUTER, 0.13)
	if _devices.has(GarageGame.SERVER):
		_spot_on(_devices[GarageGame.SERVER], "server", GarageGame.SERVER, 0.24)
		_devices[GarageGame.SERVER].connect("set_down", _on_server_set_down)
		var mark: Node3D = _game.find_child("PuckSpot", true, false) as Node3D
		_game._puck_spot = Interactable.new()
		_game._puck_spot.kind = "puckspot"
		_game._puck_spot.radius = 0.2
		_game._puck_spot.reach = 2.1
		_game._puck_spot.priority = 0
		_game._puck_spot.enabled = false
		_game.add_child(_game._puck_spot)
		_game._puck_spot.global_position = mark.global_position + Vector3(0, 0.05, 0)
		_game._puck_home = (_game.find_child("Puck", true, false) as Node3D).global_transform
	_game._router_home = (_devices["router"] as Node3D).global_transform


## Make a node clickable: reuse the spot the scene gave it, or add one.
func _spot_on(node: Node3D, kind: String, target: String, radius: float) -> void:
	var spot: Interactable = null
	for child: Node in node.find_children("*", "Node3D", true, false):
		if child is Interactable and (child as Interactable).kind != "port":
			spot = child as Interactable
			break
	if spot == null:
		spot = Interactable.new()
		spot.radius = radius
		spot.reach = 1.9
		node.add_child(spot)
		spot.position = Vector3(0, 0.03, 0)
	spot.kind = kind
	spot.target = target
	spot.enabled = true


## Show the things the state says are in the garage: the fibre box and its letter, the
## boxes from the shop, the devices that came out of them, the old router's place.
func _show_what_is_there(at_once: bool) -> void:
	var devices: Dictionary = _state["devices"]
	var firm: Dictionary = _state["firm"]
	for device_id: String in ["fibre", GarageGame.NEW_ROUTER, "switch8", GarageGame.SERVER, GarageGame.LAPTOP]:
		var view: Node3D = _devices.get(device_id) as Node3D
		if view == null:
			continue
		var present: bool = bool(devices[device_id].get("present", false))
		if present and not view.visible and not at_once:
			_sounds.play_at("cable_drop", view.global_position, -4.0)
		_set_there(view, present)
	_show_second(devices, at_once)
	_show_first_customer(at_once)
	_show_firm(at_once)
	_show_traces()
	if _things.has("letter"):
		var letter: Node3D = _things["letter"]
		_set_there(letter, bool(devices["fibre"].get("present", false)))
		var values: Node3D = letter.get_node_or_null("Values") as Node3D
		if values != null:
			# The typed-in numbers are only on the letter for a plan that has its own.
			values.visible = bool(firm["fibre"]["fixed"])
	# A box stands inside the door only while there is something in it. An empty one left
	# there looks like a delivery that nobody has seen to.
	var waiting: Dictionary[String, bool] = {}
	var model: String = "R5"
	for raw: Variant in firm["orders"] as Array:
		var order: Dictionary = raw as Dictionary
		if order.has("site") or not GarageGame.BOXES.has(str(order["item"])):
			continue
		var box_name: String = str(GarageGame.BOXES[str(order["item"])]["box"])
		if str(order["state"]) in ["arrived", "placed"]:
			if str(order["item"]) == "r5g":
				model = "R5G"
		if str(order["state"]) == "arrived":
			waiting[box_name] = true
	for holder: Node3D in [_devices.get(GarageGame.NEW_ROUTER) as Node3D, _game._boxes.get("ShopBoxRouter") as Node3D]:
		var printed: Label3D = holder.get_node_or_null("ModelLabel") as Label3D if holder != null else null
		if printed != null:
			printed.text = model
	for box_name: String in _game._boxes:
		var box: Node3D = _game._boxes[box_name]
		if box == _game._carry:
			continue
		_set_there(box, waiting.has(box_name))
		box.global_transform = _game._box_homes[box_name]
		for child: Node in box.find_children("*", "Node3D", true, false):
			if child is Interactable:
				(child as Interactable).enabled = waiting.has(box_name)
	# The old router: on the upper shelf once it has been put away.
	var old_router: Node3D = _devices["router"] as Node3D
	var stored: bool = bool(devices["router"].get("stored", false))
	var shelf: Node3D = _game.find_child("OldRouterShelf", true, false) as Node3D
	var wanted: Transform3D = shelf.global_transform if stored and shelf != null else _game._router_home
	if not old_router.global_transform.is_equal_approx(wanted):
		if at_once:
			old_router.global_transform = wanted
		else:
			var tween: Tween = old_router.create_tween()
			tween.tween_property(old_router, "global_transform", wanted, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			_sounds.play_at("cable_drop", wanted.origin, -5.0)
	for child: Node in old_router.find_children("*", "Node3D", true, false):
		if child is Interactable:
			(child as Interactable).enabled = not stored
	# Up there it has no lead, and so no light.
	old_router.call("set_plugged_in", not stored)
	var lead: Node3D = _game.find_child("OldRouterLead", true, false) as Node3D
	if lead != null:
		lead.visible = not stored


## The second server, on the floor by the wall. It is in the state only once it has been unpacked.
func _show_second(devices: Dictionary, at_once: bool) -> void:
	var view := _devices.get(Hosting.SECOND) as Server2View
	if view == null:
		return
	var second: Dictionary = devices.get(Hosting.SECOND, {}) as Dictionary
	var is_new: bool = not second.is_empty() and not view.visible
	if is_new and not at_once:
		_sounds.play_at("cable_drop", view.global_position, -4.0)
	view.set_present(not second.is_empty())
	view.set_power(bool(second.get("power", false)))
	for child: Node in view.find_children("*", "Node3D", true, false):
		if child is Interactable:
			(child as Interactable).enabled = not second.is_empty()
	# The box it comes in is what the step means by "box", as long as it stands there.
	if _has_arrived("g240") and _game._boxes.has("ServerBox"):
		_things["box"] = _game._boxes["ServerBox"]
	else:
		_things.erase("box")


## The newspaper page, the server on its tyres, the visitor and the invoice.
func _show_first_customer(at_once: bool) -> void:
	var firm: Dictionary = _state["firm"]
	var server: Dictionary = _state["devices"][GarageGame.SERVER]
	var there: bool = bool(server.get("present", false))
	_set_there(_things.get("advert") as Node3D, Guide.reply_day(_state) >= 0 and bool(firm["online"][3]) and not there)
	_set_there(_things.get("puck") as Node3D, true)
	_set_spot(_things.get("puck") as Node3D, there and not bool(server["level"]) and not _game._puck_held)
	# Jocke has run it out before the player comes in and finds the server by the door.
	_set_there(_game.find_child("ExtensionLead", true, false) as Node3D, there or _has_arrived("t140"))
	var view: Node3D = _devices.get(GarageGame.SERVER) as Node3D
	if view != null:
		view.call("show_state", bool(server["level"]), bool(server["power"]), at_once)
		var ip: String = str(server["ports"]["eth0"]["ip"])
		_night.show_who_is_in(_who_is_in(), at_once or _game._day_busy)
		view.call("set_screen_text", _night.server_words() if _night.server_words() != "" else
				"Bergfors G140\n%s\n%d machines" % [ip if ip != "" else "no address", (server["machines"] as Array).size()])
	var here: bool = str(firm["visit"]["state"]) == "here"
	_set_there(_game._micke, here)
	_set_spot(_game._micke, here)
	var invoices: Array = firm["invoices"]
	var to_write: bool = false
	for customer: Variant in (firm["customers"] as Dictionary).values():
		to_write = to_write or str((customer as Dictionary)["state"]) == "reached"
	to_write = to_write or not (firm["clinic"].get("due", []) as Array).is_empty() or not (firm["mill"].get("due", []) as Array).is_empty() \
			or not ((firm.get("care", {}) as Dictionary).get("due", []) as Array).is_empty()
	_set_there(_things.get("invoice") as Node3D, to_write)
	_set_spot(_things.get("invoice") as Node3D, to_write)
	_set_there(_things.get("invoice_copy") as Node3D, not invoices.is_empty())
	_set_spot(_things.get("invoice_copy") as Node3D, not invoices.is_empty())
	if not invoices.is_empty() and _things.has("invoice_copy"):
		for i: int in mini(invoices.size(), 5):
			var sent: Dictionary = invoices[i]
			var date: Dictionary = GameDate.of(int(sent["sent_day"]))
			var copy: Node = _things["invoice_copy"] if i == 0 else _things["invoice_copy"].get_node_or_null("Copy_%d" % (i + 1))
			if copy == null:
				continue
			(copy.get_node("Firm") as Label3D).text = str(firm["name"])
			(copy.get_node("Date") as Label3D).text = "%d-%02d-%02d" % [int(date["year"]), int(date["month"]), int(date["day"])]
			(copy.get_node("Paid") as Node3D).visible = int(sent["paid_day"]) >= 0 and not (i == 0 and Guide.waits_for_stamp(_state))
	_set_spot(_things.get("advert") as Node3D, Guide.reply_day(_state) >= 0 and not there)
	_show_clinic_papers(at_once)


## What the clinic has led to on the bench: the offer, from when Eva asks until the job is paid, the letter with
## what we promised, and the copies of her invoices on the nail with the others.
func _show_clinic_papers(at_once: bool) -> void:
	var clinic: Dictionary = _firm()["clinic"]
	var offer: Node3D = _things["offer"]
	var letter: Node3D = _things["letter_eva"]
	var there: Dictionary[Node3D, bool] = {offer: str(clinic["state"]) in [ClinicJob.ASKED, ClinicJob.AGREED, ClinicJob.APART], letter: Desk.letter_id(_state) != "" and _game._desk.contracts().is_empty()}
	for paper: Node3D in there:
		if there[paper] and not paper.visible and not at_once and not _game._day_busy:
			_sounds.play_at("paper", paper.global_position, -5.0)
		_set_there(paper, there[paper])
		_set_spot(paper, there[paper])
	(offer.get_node("Firm") as Label3D).text = str(_firm()["name"])
	(letter.get_node("Address") as Label3D).text = "%s\nSkogsvägen 12\n811 60 Sandviken" % str(_firm()["name"])
	if not clinic.has("invoices"):
		return
	var words: Dictionary = GarageGame._read_data("res://data/invoice.json")
	# The nail holds her last two outermost. The older ones are under them.
	var hers: Array = (clinic["invoices"] as Array).filter(func(sent: Dictionary) -> bool: return str(sent["kind"]) in ["visit", "job"])
	hers = hers.map(func(sent: Dictionary) -> Dictionary: return sent.merged({"part": "clinic", "sent_day": sent["day"]}))
	hers.append_array(((_firm().get("care", {}) as Dictionary).get("invoices", []) as Array).map(func(sent: Dictionary) -> Dictionary: return sent.merged({"part": "care"})))
	hers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	hers = hers.slice(-2)
	for at: int in 2:
		var copy: Node3D = _things["invoice_copy"].get_node(["Clinic_visit", "Clinic_job"][at]) as Node3D
		copy.visible = at < hers.size()
		if copy.visible:
			var sent: Dictionary = hers[at]
			var date: Dictionary = GameDate.of(int(sent["sent_day"]))
			var line: String = str((words[sent["part"]] as Dictionary)[str(sent["kind"]) + "_line"])
			(copy.get_node("Line") as Label3D).text = line.get_slice(".", 0).get_slice(",", 0).get_slice(" on {", 0)
			(copy.get_node("Firm") as Label3D).text = str(_firm()["name"])
			(copy.get_node("Number") as Label3D).text = str(int(sent["id"]))
			(copy.get_node("Date") as Label3D).text = "%d-%02d-%02d" % [int(date["year"]), int(date["month"]), int(date["day"])]
			(copy.get_node("Sum") as Label3D).text = str(int(sent["amount"]))
			(copy.get_node("Paid") as Node3D).visible = int(sent.get("paid_day", -1)) >= 0


## The small things that change while nobody mentions them.
func _show_traces() -> void:
	var traces: Node3D = _game.get_node_or_null("Firm/Traces") as Node3D
	if traces == null:
		return
	var day: int = int(_firm()["day"])
	var devices: Dictionary = _state["devices"]
	(traces.get_node("DrillDust") as Node3D).visible = bool(devices["fibre"].get("present", false)) and day < 45  # swept in March
	(traces.get_node("FlatRouter") as Node3D).visible = bool(devices[GarageGame.NEW_ROUTER].get("present", false))
	(traces.get_node("FlatSwitch") as Node3D).visible = bool(devices["switch8"].get("present", false))
	(_game.get_node("Family/Skis") as Node3D).visible = day < SKIS_GONE
	(_game.get_node("Family/Kicksled") as Node3D).visible = day < SKIS_GONE
	var sled: CollisionShape3D = _game.get_node_or_null("Solid/Sled") as CollisionShape3D
	if sled != null:
		sled.set_deferred("disabled", day >= SKIS_GONE)
	# What is used outside follows the year. The skis and the kick-sled do not come
	# back with the snow: other things may stand there now.
	var spring: float = SeasonLight._day_of_year(day) - SeasonLight._day_of_year(0)
	var snow: bool = SeasonLight.snow_lies(day)
	(_game.get_node("Family/SnowShovel") as Node3D).visible = spring < SHOVEL_GONE or snow
	(_game.get_node("Family/LeafRake") as Node3D).visible = spring >= SKIS_GONE and not snow
	(_game.get_node("Family/GardenHose").find_child("Hose", true, false) as Node3D).visible = spring < HOSE_OUT or snow
	var mug: Node3D = _game.get_node("Firm/Mug") as Node3D
	if _game._mug_home == Transform3D():
		_game._mug_home = mug.transform
	@warning_ignore("integer_division")
	var away: bool = (day / MUG_MOVES) % 2 == 1
	mug.transform = (traces.get_node("MugOnSill") as Node3D).transform if away else _game._mug_home


func _has_arrived(item: String) -> bool:
	return (_firm()["orders"] as Array).any(func(order: Dictionary) -> bool:
		return str(order["item"]) == item and str(order["state"]) == "arrived" and not order.has("site"))


## The letter, the parts, the shelf, the note on the tyres and the copies on the nail.
func _show_firm(at_once: bool) -> void:
	var firm: Dictionary = _state["firm"]
	var customers: Dictionary = firm["customers"]
	var move: String = str(firm["move"]["state"])
	var there: Dictionary = {
		"paper_letter": str(customers["ingegerd"]["state"]) == "asked",
		"parts": not _parts_here().is_empty(),
		"network": not _net_boxes_here().is_empty(),
		"tyre_note": move in ["note", "shelf_up"],
		"shelf": move in ["shelf_up", "done"],
	}
	for thing: String in there:
		if not _things.has(thing):
			continue
		if bool(there[thing]) and not (_things[thing] as Node3D).visible and not at_once:
			_sounds.play_at("cable_drop" if thing in ["parts", "shelf", "network"] else "paper", _things[thing].global_position, -5.0)
		_set_there(_things[thing], bool(there[thing]))
		_set_spot(_things[thing], bool(there[thing]) and not (thing == "shelf" and (move == "done" or Guide.step(_state) == "move_pull")))
	if _things.has("network"):
		for pair: Array in [["ForSwitch", "s24v"], ["ForRouter", "r8"]]:
			(_things["network"].get_node(str(pair[0])) as Node3D).visible = _net_boxes_here().has(pair[1])
	for device_id: String in ["switch", GarageGame.NEW_ROUTER]:
		_devices[device_id].call("show_model", str(_state["devices"][device_id].get("model", "")))
	_set_spot(_devices["switch"], _has_managed_switch())
	var tyres: Node3D = _game.find_child("TyreStack", true, false) as Node3D
	if move != "done" or at_once or _game._day_busy:
		_set_there(tyres, move != "done")
	elif tyres.visible and not _game._tyres_go:
		_roll_tyres_away(tyres)
	_set_there(_game.find_child("TyreMarks", true, false) as Node3D, move == "done")
	var server: Dictionary = _state["devices"][GarageGame.SERVER]
	_devices[GarageGame.SERVER].call("place", str(server["place"]), at_once)
	var date: Dictionary = firm["date"]
	_things["calendar"].call("show_month", int(date["year"]), int(date["month"]), int(date["day"]))
	var invoices: Array = firm["invoices"]
	for i: int in range(2, 6):
		(_things["invoice_copy"].get_node("Copy_%d" % i) as Node3D).visible = invoices.size() >= i
	(_game.get_node("Firm/Papers") as PaperWall).show_wall(_state)


## Jocke takes the tyres out to the car once the server is up, while the player looks another way.
func _roll_tyres_away(tyres: Node3D) -> void:
	_game._tyres_go = true
	var turned: float = 0.0
	while str(_firm()["move"]["state"]) == "done" and tyres.visible:
		await _game.get_tree().create_timer(0.25).timeout
		var seen: bool = _player.camera().is_position_in_frustum(tyres.global_position + Vector3(0, 0.3, 0))
		turned = 0.0 if seen or bool(_devices[GarageGame.SERVER].call("is_moving")) else turned + 0.25
		if turned >= 0.5:
			_set_there(tyres, false)
	_game._tyres_go = false


func _parts_here() -> Array:
	var here: Array = []
	for raw: Variant in _firm()["orders"] as Array:
		var order: Dictionary = raw as Dictionary
		if str(order["item"]) in ["mem2", "disk146"] and str(order["state"]) == "arrived" and not order.has("site"):
			here.append(str(order["item"]))
	return here


## The new switch and the new router, those that have come and are not fitted yet.
func _net_boxes_here() -> Array:
	var here: Array = []
	for raw: Variant in _firm()["orders"] as Array:
		if str((raw as Dictionary)["item"]) in ["s24v", "r8"] and str((raw as Dictionary)["state"]) == "arrived" and not (raw as Dictionary).has("site"):
			here.append(str((raw as Dictionary)["item"]))
	return here


func _has_managed_switch() -> bool:
	return bool(_state["devices"]["switch"].get("managed", false))


## In the night without power: the customers who get in now that the generator runs.
func _who_is_in() -> PackedStringArray:
	var names := PackedStringArray()
	var night: Dictionary = _firm()["night"]
	if not Guide.is_night(_state) or not bool(night["running"]) or not (night["cut_off"] as Array).is_empty():
		return names
	for id: String in _firm()["customers"] as Dictionary:
		if int(_firm()["customers"][id].get("reached_day", -1)) >= 0:
			names.append(_game._talk._customer_name(id))
	return names


## The server moved when the puck went in, and its network plug goes with it.
func _on_server_set_down() -> void:
	_sounds.play_at("cable_drop", _devices[GarageGame.SERVER].global_position, 0.0)
	for view: CableView in _game._cables.values():
		for end: int in 2:
			var port_id: String = view.port_a if end == 0 else view.port_b
			if port_id == GarageGame.SERVER + "/eth0":
				view.seat(end, _game._mouth(port_id), false)


## Let a thing be clicked, or not.
func _set_spot(node: Node3D, on: bool) -> void:
	if node == null:
		return
	for child: Node in node.find_children("*", "Node3D", true, false):
		if child is Interactable and (child as Interactable).kind != "port":
			(child as Interactable).enabled = on


## Show or hide a thing, with whatever makes it solid.
func _set_there(node: Node3D, there: bool) -> void:
	if node == null:
		return
	node.visible = there
	var shapes: Array[Node] = node.find_children("*", "CollisionShape3D", true, false)
	var solid: Node = _game.get_node_or_null("Solid/" + str(node.name))
	if solid != null:
		shapes.append(solid)
	for shape: Node in shapes:
		if shape is CollisionShape3D:
			(shape as CollisionShape3D).set_deferred("disabled", not there)
