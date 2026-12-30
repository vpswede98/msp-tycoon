extends "res://tests/case_zeb.gd"
## What the player points at is what Zeb changes, and nothing else. The driving school.

const CABLES_BETWEEN := 9      ## One in so many of the ways to move a cable is tried. Everything else is tried in full.


## At every customer, before the first change and after each step of every way that works: no other machine gets other settings, and no other cable is moved.
## A test for each of them, so that they can be run side by side.
func test_only_what_was_pointed_at_florist() -> void:
	_only_what_was_pointed_at("florist")


func test_only_what_was_pointed_at_driving() -> void:
	_only_what_was_pointed_at("driving")


func test_only_what_was_pointed_at_bowling() -> void:
	_only_what_was_pointed_at("bowling")


func test_only_what_was_pointed_at_sewing() -> void:
	_only_what_was_pointed_at("sewing")


func test_only_what_was_pointed_at_two() -> void:
	_only_what_was_pointed_at("two")


func test_only_what_was_pointed_at_league() -> void:
	_only_what_was_pointed_at("league")


func test_only_what_was_pointed_at_letter() -> void:
	_only_what_was_pointed_at("letter")


func test_only_what_was_pointed_at_alone() -> void:
	_only_what_was_pointed_at("alone")


func test_only_what_was_pointed_at_mack() -> void:
	_only_what_was_pointed_at("mack")


func test_no_customer_is_left_out() -> void:
	var here: Array = get_method_list().map(func(one: Dictionary) -> String: return str(one["name"]))
	for id: String in WAYS:
		check(here.has("test_only_what_was_pointed_at_" + id), id + " has a test of its own here")


func _only_what_was_pointed_at(id: String) -> void:
	var tried: int = 0
	for way: Array in WAYS[id]:
		var h: GameHost = on_phone(id)
		ask_all(h)
		for step: int in way.size() + 1:
			if step > 0:
				if way[step - 1][0] == "take":
					break
				tell(h, way[step - 1])
			if call_of(h).is_empty():
				break
			tried += _try_everything(h, id, step)
	print("        %s: %d changes were tried" % [id, tried])
	# To the letter he goes with a paper and nothing is told on the phone, so there is nothing to point at.
	var by_paper: bool = (WAYS[id] as Array).all(func(way: Array) -> bool: return str(way[0][0]) == "take")
	check(tried == 0 if by_paper else tried > 20, "%s: %d changes were tried" % [id, tried])


func _try_everything(h: GameHost, id: String, step: int) -> int:
	var tried: int = 0
	var save: String = JSON.stringify(h.to_save())
	var cable: int = step
	for one: Dictionary in call_of(h)["can_suggest"]:
		if str(one["kind"]) in ["go", "pack"]:
			continue  # What he mends by himself is another matter.
		for to: String in (one["to"] if not (one["to"] as Array).is_empty() else [""]):
			if str(one["kind"]) == "cable":
				cable += 1
				if cable % CABLES_BETWEEN != 0:
					continue
			var copy: GameHost = host()
			copy.load_save(JSON.parse_string(save))
			_one_change(copy, id, str(one["kind"]), str(one["from"]), to)
			tried += 1
	return tried


func _one_change(h: GameHost, id: String, kind: String, from: String, to: String) -> void:
	var before: Dictionary = _settings(h, id)
	var cables: Dictionary = _cables(h, id)
	var told: Dictionary = (h._sim.firm.zeb.call["told"] as Dictionary).duplicate()
	tell(h, [kind, from, to])
	var what: String = "%s: %s %s %s" % [id, kind, from, to]
	var after: Dictionary = _settings(h, id)
	var named: Array = [_device(id, from), _device(id, to)]
	for device: String in before:
		if after.has(device) and not named.has(device):
			equal(after[device], before[device], "%s changes the settings of %s" % [what, device])
	var now: Dictionary = _cables(h, id)
	for port_id: String in cables:
		if now.has(port_id) and now[port_id] != cables[port_id]:
			var touched: Array = [port_id, cables[port_id], now[port_id]].map(func(end: String) -> String: return end.get_slice("/", 0))
			check(touched.any(func(device: String) -> bool: return named.has(device)) or kind == "box" or kind == "take_back", "%s moves the cable in %s" % [what, port_id])
	if kind != "address" or call_of(h).is_empty():
		return
	equal(now, cables, what + " moves no cable")
	for thing: String in ZebCall.things(id):
		if thing != from and thing != to:
			equal(h._sim.firm.zeb.call["told"].get("address:" + thing, "not asked"), told.get("address:" + thing, "not asked"), "%s: what is written at %s" % [what, thing])


func _device(id: String, what: String) -> String:
	return ZebCall.device_of(id, ZebCall.thing_at(id, what) if what.contains("/") else what) if what != "" and (what.contains("/") or ZebCall.things(id).has(what)) else ""


## How every machine there is set. What an automatic one has been lent belongs to the cables, and not to its settings.
func _settings(h: GameHost, id: String) -> Dictionary:
	var out: Dictionary = {}
	for device_id: String in h._sim._device_order:
		if h._sim.site_of(device_id) != id or not h._sim.is_present(device_id):
			continue
		var device: NetworkSim.SimDevice = h._sim.dev(device_id)
		var port: NetworkSim.SimPort = device.ports[device.port_order[0]]
		out[device_id] = "by itself" if device.auto else ("typed %s %s %s" % [port.ip, port.mask, device.gateway] if device.kind in ["pc", "printer"] else "")
		if device.kind == "nat_router":
			out[device_id] = "lends %s" % device.nets[0].dhcp_on
	return out


func _cables(h: GameHost, id: String) -> Dictionary:
	var out: Dictionary = {}
	for thing: String in ZebCall.things(id):
		if h._sim.is_present(ZebCall.device_of(id, thing)):
			for port_id: String in ZebCall.ends(h._sim, id, thing):
				out[port_id] = h._sim.peer_of(port_id)
	return out


## The two that were bought with the printer have typed addresses. The other two have asked by themselves from the start.
func test_the_driving_school() -> void:
	var h: GameHost = on_phone("driving")
	equal([h._sim.dev("d_desk").auto, h._sim.dev("d_one").auto, h._sim.dev("d_two").auto, h._sim.dev("d_print").auto], [true, true, false, false], "as he finds it")
	var had: int = ZebCall.address(h._sim, "driving", "d_one")
	check(Ip.to_text(had).begins_with("192.168.1."), "theory computer 1 has an address already: " + Ip.to_text(had))
	tell(h, ["address", "d_print", "itself"])
	equal([h._sim.dev("d_one").auto, ZebCall.address(h._sim, "driving", "d_one")], [true, had], "and keeps it")
	equal(h._sim.dev("d_two").auto, false, "computer 2 is not touched")
