extends "res://tests/case_zeb.gd"
## Somebody who does anything the game lets them do, from a seed, with a save after every command.
##
## There are two games. One is never saved. The other is written down as text and read back after every command, as the file on the disk is, and gets the
## same commands. Both have to answer the same, and to be the same in every part of the save and of the state. A save that is refused, or that
## means something else, shows at the command after which it was made. The same seed always plays the same game.

const DEVICE_KINDS: Dictionary = {"set_pc_address": "pc", "set_pc_auto": "pc", "set_card_machine": "card", "set_vlan": "switch", "remove_vlan": "switch", "set_port_vlan": "switch"}

var rng := RandomNumberGenerator.new()
var plain: GameHost
var saved: GameHost
## The last commands that were accepted, for whoever has to find out what happened.
var trail: Array[String] = []
var accepted: Dictionary = {}
var loads: int = 0
var late: bool = false
var stages: Dictionary = {}
var _told: Dictionary = {}


## Play so many commands on from this game. `label` stands in what is reported.
func play_on(from: GameHost, seed_value: int, count: int, label: String) -> void:
	rng.seed = seed_value
	late = seed_value % 3 == 0
	plain = from
	saved = _read_back(plain, label + ", at the start")
	trail = []
	var done: int = 0
	for turn: int in count * 40:
		if done >= count or saved == null:
			return
		var wanted: Dictionary = _wish()
		var command: NetCommand = NetCommand.from_dict(wanted)
		if command == null:
			continue
		var reply: Dictionary = plain.submit(command)
		if not bool(reply["ok"]):
			continue
		done += 1
		trail.append(JSON.stringify(command.to_dict()))
		accepted[command.type_name()] = int(accepted.get(command.type_name(), 0)) + 1
		var at: String = "%s, seed %d, command %d (%s)" % [label, seed_value, done, command.type_name()]
		var other: Dictionary = saved.submit(NetCommand.from_dict(wanted))
		_same(reply, other, "the answer", at)
		_same(plain.to_save(), saved.to_save(), "what comes of it", at)
		_note_stages()
		saved = _read_back(plain, at)
	check(done >= count, "%s, seed %d: there was nothing more to do after %d commands" % [label, seed_value, done])


## The save of this game as text, and the game that comes out of it.
func _read_back(h: GameHost, at: String) -> GameHost:
	var before: Dictionary = h.to_save()
	var out := GameHost.new(1)
	loads += 1
	if not out.load_save(JSON.parse_string(JSON.stringify(before)) as Dictionary):
		_tell("REFUSED", "the save is refused", at)
		return null
	_same(before, out.to_save(), "the save", at)
	_same(h.get_state(), out.get_state(), "the state", at)
	return out


func _same(one: Variant, other: Variant, what: String, at: String) -> void:
	if JSON.stringify(one) == JSON.stringify(other):
		return
	var found: Array = []
	_differences(JSON.parse_string(JSON.stringify(one)), JSON.parse_string(JSON.stringify(other)), "", found)
	_tell(what + str((found[0] as String).get_slice(":", 0)), "%s is not the same: %s" % [what, "; ".join(PackedStringArray(found.slice(0, 4)))], at)


func _differences(one: Variant, other: Variant, path: String, out: Array) -> void:
	if one is Dictionary and other is Dictionary:
		for key: String in (one as Dictionary).merged(other):
			_differences(one.get(key, "<nothing>"), other.get(key, "<nothing>"), path + "/" + key, out)
	elif one is Array and other is Array and one.size() == other.size():
		for index: int in one.size():
			_differences(one[index], other[index], "%s/%d" % [path, index], out)
	elif JSON.stringify(one) != JSON.stringify(other):
		out.append("%s: %s, and after loading %s" % [path, JSON.stringify(one).left(160), JSON.stringify(other).left(160)])


## The same fault is told once.
func _tell(key: String, text: String, at: String) -> void:
	_told[key] = int(_told.get(key, 0)) + 1
	if _told[key] == 1:
		print("        !! %s: %s" % [at, text])
		check(false, "%s: %s\n          after %s" % [at, text, "\n                ".join(PackedStringArray(trail.slice(-6)))])


func _note_stages() -> void:
	var f: Firm = plain._sim.firm
	for one: String in ["school " + f.school.stage, "zeb " + f.zeb.stage, "call %s %s" % [f.zeb.call.get("id", ""), f.zeb.call.get("state", "")], "mill %s, storm %s" % [f.mill.state, f.mill.storm], "hired " + f.staff.hired, "stuck " + f.staff.stuck, "at " + plain._sim.place, "up all night" if f.clock == GameDate.DAY_MINUTES - 1 else "evening"]:
		stages[one] = int(stages.get(one, 0)) + 1


# ---------------------------------------------------------------------------
# What they think of next

func _wish() -> Dictionary:
	var sim: NetworkSim = plain._sim
	var f: Firm = sim.firm
	if ZebCall.is_open(sim) and rng.randf() < 0.93:
		return _to_zeb(sim)
	if not Zeb.wants(f).is_empty() and rng.randf() < 0.5:
		var wants: Dictionary = Zeb.wants(f)
		if not bool(wants["heard"]) and str(wants["how"]) != "call":
			return {"type": "note_seen", "key": Zeb.read_key(str(wants["id"]))}
		return {"type": "send_zeb" if bool(wants["heard"]) else "hear_customer"}
	if f.zeb.is_ringing(f) and rng.randf() < 0.5:
		return {"type": "answer_zeb"}
	if f.school.stage == SchoolJob.RINGS and rng.randf() < 0.7:
		return {"type": "answer_staff", "answer": _any(f.staff.answers()), "way": _any(Array(Staff.WAYS)), "value": _paper_value()}
	var roll: float = rng.randf()
	# Every third one stays up: what they do goes on until the clock waits before midnight.
	if roll < (0.01 if late else 0.10):
		return {"type": "end_day", "to_day": -1 if rng.randf() < 0.3 else f.day + 1}
	if roll < 0.16:
		return {"type": "go", "place": _any(sim.known.filter(func(site: String) -> bool: return not Sites.is_by_phone(sim, site)))}
	if roll < 0.40:
		return _with_people(sim)
	if roll < 0.90:
		return _with_the_network(sim)
	return _anything(sim)


func _to_zeb(sim: NetworkSim) -> Dictionary:
	var id: String = str(sim.firm.zeb.call["id"])
	var roll: float = rng.randf()
	if roll < 0.35:
		var one: Dictionary = _any(ZebCall.can_ask(sim))
		return {"type": "ask_zeb", "about": one["about"], "what": one["what"], "to": one["to"]}
	if roll < 0.60:
		var step: Array = _any(_any(WAYS[id]))
		return {"type": "suggest_zeb", "kind": step[0], "from": step[1], "to": step[2], "sure": rng.randf() < 0.7}
	if roll < 0.92:
		# Each kind as often as the others: there are far more cables than anything else.
		var all: Array = ZebCall.can_suggest(sim)
		var kind: String = _any(all.map(func(one: Dictionary) -> String: return str(one["kind"])).reduce(func(kinds: Array, one: String) -> Array: return kinds if kinds.has(one) else kinds + [one], []))
		var said: Dictionary = _any(all.filter(func(one: Dictionary) -> bool: return str(one["kind"]) == kind))
		return {"type": "suggest_zeb", "kind": kind, "from": said["from"], "to": "" if (said["to"] as Array).is_empty() else _any(said["to"]), "sure": rng.randf() < 0.7}
	return {"type": "hang_up_zeb", "how": _any(ZebCall.can_end(sim))["how"]}


func _with_people(sim: NetworkSim) -> Dictionary:
	var f: Firm = sim.firm
	var out: Array = [{"type": "hang_note"}, {"type": "give_notice"}, {"type": "buy_for_staff", "item": _any(["binder", "mobile"])}, {"type": "set_hours", "hours": rng.randi_range(0, 12)}]
	var lines: Array = Array(Staff.LINES).filter(func(_line: String) -> bool: return rng.randf() < 0.4)
	out.append({"type": "write_paper", "lines": lines, "way": _any(Array(Staff.WAYS)), "value": _paper_value()})
	for who: String in ["agneta", "jocke"] + Array(Staff.PEOPLE):
		for line: String in SchoolWork.lines(sim, who):
			out.append({"type": "say", "who": who, "line": line})
	if sim.place == SchoolDay.SITE:
		out.append({"type": "say", "who": "agneta", "line": _any(SchoolDay.visitors())["id"]})
	for who: String in f.staff.letters:
		out.append({"type": "meet", "who": who})
		out.append({"type": "hire", "who": who})
	for one: Dictionary in Zeb.offers(f.zeb):
		out.append({"type": "settle_zeb", "deal": one["id"]})
	for one: Dictionary in f.errands.papers:
		if Errands.only_talks(str(one["id"])):
			out.append({"type": "ring_errand", "errand": one["id"], "line": ""})
		for line: String in Errands.phone_lines(sim, str(one["id"])):
			out.append({"type": "ring_errand", "errand": one["id"], "line": line})
	if rng.randf() < 0.4:
		return _any(out)
	# Whoever is in the room, and what has to be looked at before they will hear of anything.
	out = [{"type": "show_work", "job": _any(["mill", "mended", "apart"])}, {"type": "invoice_mill"}, {"type": "look", "device_id": _any(["mark_office", "mark_shed", "mark_saw"] + _devices(sim))}]
	var state: Dictionary = plain.get_state()
	for who: String in SiteTalk.present(state):
		out.append({"type": "talk", "who": who, "line": ""})
		for line: String in SiteTalk.says(state, who):
			out.append({"type": "talk", "who": who, "line": line})
	if f.mill.storm == MillJob.RANG:
		for line: String in SiteTalk.phone_lines(state):
			out.append({"type": "answer_phone", "line": line})
	for one: Dictionary in f._orders:
		if str(one["state"]) == "arrived":
			for type: String in ["place_device", "swap_device"]:
				out.append({"type": type, "order_id": one["id"]})
	return _any(out)


func _paper_value() -> String:
	return _any(["120", "480", "1440", "11520", "3", "20", "0", "192.168.10.180", "192.168.10.200", "192.168.10.50", "10.0.0.5", ""])


func _with_the_network(sim: NetworkSim) -> Dictionary:
	var here: Array = _devices(sim)
	var type: String = _any(["connect_cable", "connect_cable", "connect_cable", "connect_cable", "disconnect_cable", "disconnect_cable", "set_pc_address", "set_pc_auto", "set_dhcp", "set_dhcp", "free_lease", "set_router_lan", "set_internet",
			"set_nat", "set_router_net", "remove_router_net", "set_vlan", "remove_vlan", "set_port_vlan", "set_reach", "add_rule", "remove_rule", "change_rule", "move_rule", "save_settings", "order_item", "place_device", "swap_device", "unplace_device",
			"return_item", "yard_plug", "wall_box", "box_lead", "fibre_end", "lay_fibre", "cut_cable", "set_extra_address", "ping", "lookup", "look", "order_extra_address"])
	return _fill(sim, type, here)


func _anything(sim: NetworkSim) -> Dictionary:
	# Beginning anew is no part of a game.
	return _fill(sim, _any(NetCommand.TYPES.keys().filter(func(type: String) -> bool: return type != "reset")), _devices(sim))


func _devices(sim: NetworkSim) -> Array:
	return Array(sim._device_order).filter(func(id: String) -> bool: return sim.site_of(id) == sim.place and sim.is_present(id))


## The command with something in every field that could stand there.
func _fill(sim: NetworkSim, type: String, here: Array) -> Dictionary:
	var out: Dictionary = (load(str(NetCommand.TYPES[type])) as GDScript).new().to_dict()
	var fit: Array = here.filter(func(id: String) -> bool: return sim.device_kind(id) == str(DEVICE_KINDS.get(type, "nat_router")))
	var device: String = _any(fit if not fit.is_empty() else here)
	var ports: Array = []
	for id: String in here:
		for port: String in sim.dev(id).port_order:
			ports.append(id + "/" + port)
	var net: int = _any([1, 1, 1, 2, 3])
	var third: int = _any([0, 0, 10, 10, 20])
	var base: String = "192.168.%d." % third
	var box: NetworkSim.SimDevice = sim.dev(device)
	if box != null and not box.nets.is_empty() and rng.randf() < 0.8:
		base = Ip.to_text(box.nets[0].ip).get_slice(".", 0) + "." + Ip.to_text(box.nets[0].ip).get_slice(".", 1) + "." + Ip.to_text(box.nets[0].ip).get_slice(".", 2) + "."
	for field: String in out:
		match field:
			"type":
				pass
			"device_id", "from_device":
				out[field] = device
			"port_a", "port_b", "port_id":
				# Most cables go into a hole that is free.
				var free: Array = ports.filter(func(port: String) -> bool: return not sim.port_in_use(port))
				out[field] = _any(free if not free.is_empty() and rng.randf() < 0.9 else ports)
			"port":
				if out[field] is String:
					out[field] = _any(["", _any(ports)]) if type in ["yard_plug", "fibre_end"] else (_any(Array(box.port_order)) if box != null else "")
				else:
					out[field] = _any([0, 22, 80, 8730])
			"cable_id":
				out[field] = _any(sim._cables.keys().filter(func(id: int) -> bool: return sim.site_of(sim.device_of(str(sim._cables[id]["a"]))) == sim.place))
			"order_id":
				out[field] = _any(sim.firm._orders.map(func(order: Dictionary) -> int: return int(order["id"])))
			"item", "item_id":
				out[field] = _any(["r5", "r5g", "r8", "s8", "s24v", "fibre_set", "drum"])
			"site":
				out[field] = sim.place
			"wall":
				out[field] = _any(["", "office_east", "office_north", "saw_east", "saw_front", "saw_west"])
			"along":
				out[field] = rng.randi_range(0, 2000)
			"up":
				out[field] = rng.randi_range(1200, 1700)
			"device":
				out[field] = _any(["m_fo", "m_fs"]) if type in ["wall_box", "box_lead"] else out[field]
			"hook":
				out[field] = _any(["", "hut", "shed", "sawhouse"])
			"x":
				out[field] = rng.randi_range(4000, 39000)
			"z":
				out[field] = rng.randi_range(-47000, 0)
			"side":
				out[field] = _any(["office", "saw"])
			"ip", "to_ip", "target":
				out[field] = "" if rng.randf() < 0.08 else base + str(rng.randi_range(1, 254))
			"mask":
				out[field] = _any(["255.255.255.0", "255.255.255.0", "255.255.255.0", "255.255.0.0", "255.255.255.128"])
			"gateway":
				out[field] = _any(["", base + "1", base + "254"])
			"dns":
				out[field] = _any(["", "198.51.100.53"])
			"first":
				out[field] = base + str(rng.randi_range(2, 120))
			"last":
				out[field] = base + str(rng.randi_range(121, 254))
			"minutes":
				out[field] = _any([-1, 0, 2, 5, 120, 480, 1440, 11520])
			"net", "net_id", "from_net", "to_net":
				out[field] = net if field != "to_net" else _any([1, 2, 3])
			"tag", "vlan":
				out[field] = _any([0, 1, 10, 20, 30])
			"allowed":
				out[field] = _any([[], [10], [10, 20]])
			"mode":
				out[field] = _any(["access", "trunk", "none", "fixed", "auto"])
			"rule_id":
				out[field] = _any([1, 2, 3])
			"rule":
				out[field] = {"action": _any(FirewallRule.ACTIONS), "from": _any(["any", "198.51.100.10"]), "proto": _any(NetworkSim.PROTOS), "port": _any([0, 22, 80]), "to_ip": base + str(rng.randi_range(2, 200)), "to_port": _any([0, 80]), "outside": _any([1, 2])}
			"holder":
				out[field] = _any(box.nets[0].leases.keys()) if box != null and not box.nets.is_empty() else ""
			"customer_id":
				out[field] = _any(sim.firm.customers.ids())
			"machine_id":
				out[field] = _any(["vm1", "vm2", "vm3", "vm4", "vm5"])
			"place", "site_id":
				out[field] = _any(sim.known)
			"name":
				out[field] = _any(["Inside", "Å b/c \"d\"", "x", "www.example.com"])
			_:
				if out[field] is bool:
					out[field] = rng.randf() < 0.6
				elif out[field] is int:
					out[field] = rng.randi_range(-1, 12)
	if type in ["order_item", "order_extra_address", "order_fibre", "change_plan"] and sim.place != NetworkSim.GARAGE:
		out["site"] = sim.place
	return out


func _any(from: Variant) -> Variant:
	var list: Array = Array(from)
	return list[rng.randi_range(0, list.size() - 1)] if not list.is_empty() else ""
