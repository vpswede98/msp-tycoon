class_name LabSheet
extends RefCounted
## A sheet as plain values, and back. Sheets are passed between students, so what is read is looked at piece by piece, and whatever no command
## could have made is refused. It is read into a new LabSim that is thrown away when something is wrong.
##
## A device only says what is not as it was on the shelf: of a switch with twenty-four ports, those that have been changed.

const VERSION := 1
const HIGHEST := 1000000  # for ids. Nobody gets there, and a number in a file cannot be used to run out of them.


static func to_plain(sim: LabSim) -> Dictionary:
	var devices: Array[Dictionary] = []
	for id: String in sim.ids():
		devices.append(device_to_plain(sim, id))
	var cables: Array[Dictionary] = []
	for cable_id: int in sim._cables:
		cables.append((sim._cables[cable_id] as Dictionary).duplicate())
	var texts: Array[Dictionary] = []
	for id: int in sim.texts:
		texts.append((sim.texts[id] as Dictionary).merged({"id": id}))
	var frames: Array[Dictionary] = []
	for id: int in sim.frames:
		var rect: Rect2i = sim.frames[id]["rect"]
		frames.append({"id": id, "name": sim.frames[id]["name"], "x": rect.position.x, "y": rect.position.y, "w": rect.size.x, "h": rect.size.y})
	return {
		"kind": "sheet", "version": VERSION, "devices": devices, "cables": cables, "texts": texts, "frames": frames,
		"next": {"device": sim._next_device, "cable": sim._next_cable_id, "mark": sim._next_mark, "machine": (sim.hosting as LabHosting).next_number()},
	}


static func from_plain(sim: LabSim, data: Dictionary) -> bool:
	if not data.get("kind", null) is String or str(data["kind"]) != "sheet" or whole(data.get("version", null)) != VERSION:
		return false
	for key: String in ["devices", "cables", "texts", "frames"]:
		if not data.get(key, null) is Array:
			return false
	sim._reads_file = true
	if (data["devices"] as Array).size() > sim.limit() or not _read_marks(sim, data):
		return false
	for raw: Variant in data["devices"] as Array:
		if not raw is Dictionary or not _is_new_device(sim, raw as Dictionary):
			return false
		make_new(sim, raw as Dictionary)
	# Only now is every id known that one of them can name.
	for raw: Dictionary in data["devices"] as Array:
		if not device_from_plain(sim, raw) or not _read_ties(sim, raw):
			return false
	if not _read_cables(sim, data["cables"] as Array) or not _read_next(sim, data.get("next", null)):
		return false
	sim._reads_file = false
	LabLease.find_places(sim)
	sim._settle()
	return true


# ---------------------------------------------------------------------------
# One device

static func device_to_plain(sim: LabSim, id: String) -> Dictionary:
	var device: NetworkSim.SimDevice = sim.dev(id)
	var out: Dictionary = {"id": id, "model": sim.model_of(id), "name": device.name, "x": sim.places[id].x, "y": sim.places[id].y}
	match device.kind:
		"pc":
			out["auto"] = device.auto
			if not device.auto:
				out.merge(_host_to_plain(device, device.port_order[0]))
				out["dns"] = Ip.to_text(device.dns)
			elif sim.line_from.has(id):
				out["line"] = sim.line_from[id]
			elif sim.kept_how(id) != "":
				out["lent"] = LabLease.to_plain(sim, id)
		"server":
			var port_name: String = sim.own_port(device)
			out.merge(_host_to_plain(device, port_name))
			out.merge({"page_port": port_name, "power": sim.hosting.is_powered(id), "machines": [] as Array[Dictionary]})
			out.merge(_serves_to_plain(sim, id))
			out.merge(_pools_to_plain(sim, id))
			for machine: NetworkSim.SimDevice in sim.hosting.machines(id):
				var plain: Dictionary = {"id": machine.id, "name": machine.name, "memory": machine.memory, "disk": machine.disk, "system": machine.system, "on": machine.on,
						"vlan": machine.vlan, "nic": Hosting.nic_of(machine)}
				plain.merge(_host_to_plain(machine, Hosting.PORT))
				plain.merge(_serves_to_plain(sim, machine.id))
				plain.merge(_pools_to_plain(sim, machine.id))
				(out["machines"] as Array).append(plain)
		"switch":
			if device.managed:
				var its: Dictionary = Console.settings(device)
				its["ports"] = _changed_ports(its["ports"] as Dictionary)
				out["settings"] = its
			if Console.is_typed(sim, device):
				out.merge({"plugged": device.plugged, "let_in": device.let_in, "kept": device.kept.duplicate(true), "console_to": device.console_to})
		"nat_router":
			out["settings"] = Sites.settings(device)
			if LabVlanIp.is_core(device):
				out["switch"] = LabVlanIp.ports_to_plain(device)
				out["switch"]["ports"] = _changed_ports(out["switch"]["ports"] as Dictionary)
			out["leases"] = device.nets.map(func(net: RouterNet) -> Dictionary: return _leases_to_plain(net))
			out.merge(_pools_to_plain(sim, id))
			if sim.spared.has(id):
				out["spared"] = LabDhcp.spared_text(sim, id)
			if sim.ospf.has(id):
				out["ospf"] = LabOspf.to_plain(sim, id)
			if sim.lists.has(id):
				out["lists"] = LabAcl.to_plain(sim, id)
			for net: RouterNet in device.nets:
				if net.relay >= 0:
					out["relays"] = (out.get("relays", {}) as Dictionary).merged({str(net.id): Ip.to_text(net.relay)})
			if device.wan_leased:
				out["leased"] = {"ip": Ip.to_text((device.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip), "mask": Ip.to_text((device.ports[NetworkSim.WAN] as NetworkSim.SimPort).mask),
						"gateway": Ip.to_text(device.wan_gateway), "from": device.wan_from}
		"fibrebox":
			out["ip"] = str(sim.firm.lines[id]["ip"])
	return out


static func _host_to_plain(device: NetworkSim.SimDevice, port_name: String) -> Dictionary:
	var port: NetworkSim.SimPort = device.ports[port_name]
	return {"ip": Ip.to_text(port.ip), "mask": Ip.to_text(port.mask), "gateway": Ip.to_text(device.gateway)}


static func _serves_to_plain(sim: LabSim, id: String) -> Dictionary:
	return {"serves": sim._serves_plain(id)} if sim.serves.has(id) else {}


## The ranges it hands out addresses from, and beside them who has been lent which.
static func _pools_to_plain(sim: LabSim, id: String) -> Dictionary:
	if not sim.pools.has(id):
		return {}
	return {"pools": (sim.pools[id] as Array).map(func(pool: LabPool) -> Dictionary: return pool.to_dict()),
			"pool_leases": (sim.pools[id] as Array).map(func(pool: LabPool) -> Dictionary: return _leases_to_plain(pool))}


static func _leases_to_plain(net: RouterNet) -> Dictionary:
	var out: Dictionary = {}
	for id: String in net.leases:
		out[id] = Ip.to_text(int(net.leases[id]))
	return out


static func _changed_ports(ports: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for port_name: String in ports:
		if ports[port_name] != {"trunk": false, "vlan": 1, "allowed": []}:
			out[port_name] = ports[port_name]
	return out


## Whether these lines begin something that can stand on the sheet: a model there is, an id and a name nothing has, and a place on the paper.
static func _is_new_device(sim: LabSim, raw: Dictionary) -> bool:
	if not (raw.get("id", null) is String and raw.get("model", null) is String and raw.get("name", null) is String):
		return false
	var id: String = raw["id"]
	var number: int = id.trim_prefix("d").to_int() if id.length() < 9 else 0
	var called: String = raw["name"]
	return number >= 1 and number < HIGHEST and id == "d%d" % number and not sim.has_device(id) and not sim.shelf_info(raw["model"]).is_empty() \
			and called == called.strip_edges() and called != "" and called.length() <= sim.most("name") and not has_signs(called) and not sim.is_name_taken(called) \
			and sim.is_on_sheet(whole(raw.get("x", null)), whole(raw.get("y", null)))


## True for signs that cannot be seen, such as a new line in a name.
static func has_signs(text: String, but: String = "") -> bool:
	for at: int in text.length():
		if text.unicode_at(at) < 32 and not but.contains(text[at]):
			return true
	return false


static func make_new(sim: LabSim, raw: Dictionary) -> void:
	sim._make(raw["id"], raw["model"], raw["name"], Vector2i(whole(raw["x"]), whole(raw["y"])))


## What it is set to. Returns false when no command could have set it so.
static func device_from_plain(sim: LabSim, raw: Dictionary) -> bool:
	var device: NetworkSim.SimDevice = sim.dev(raw["id"])
	match device.kind:
		"pc":
			if not raw.get("auto", null) is bool:
				return false
			device.auto = raw["auto"]
			if device.auto:
				# A copy has never asked anybody.
				return not raw.has("lent") or not sim._reads_file or LabLease.from_plain(sim, device.id, raw["lent"])
			device.dns = Ip.parse(_text(raw, "dns"))
			return _read_host(sim, device, device.port_order[0], raw) and (_text(raw, "dns") == "" or Ip.is_unicast(device.dns))
		"server":
			return _read_server(sim, device, raw)
		"switch":
			return _read_switch(sim, device, raw)
		"nat_router":
			return _read_router(sim, device, raw) and _read_ospf(sim, device.id, raw) and _read_spared(sim, device.id, raw) and _read_lists(sim, device.id, raw)
		"fibrebox":
			return true
	return false


## A text in the file, or something that is no address and no name when there is none.
static func _text(raw: Dictionary, key: String) -> String:
	return raw[key] if raw.get(key, null) is String and (raw[key] as String).length() < 400 else "?"


static func _read_host(sim: LabSim, device: NetworkSim.SimDevice, port_name: String, raw: Dictionary) -> bool:
	var port: NetworkSim.SimPort = device.ports[port_name]
	if [_text(raw, "ip"), _text(raw, "mask"), _text(raw, "gateway")] == ["", "", ""]:
		return true
	if not bool(sim.check_host(_text(raw, "ip"), _text(raw, "mask"), _text(raw, "gateway"))["ok"]):
		return false
	port.ip = Ip.parse(raw["ip"])
	port.mask = Ip.parse(raw["mask"])
	device.gateway = Ip.parse(raw["gateway"])
	return true


static func _read_serves(sim: LabSim, id: String, raw: Dictionary) -> bool:
	if not raw.has("serves"):
		return true
	var its: Dictionary = raw["serves"] if raw["serves"] is Dictionary else {}
	if not its.get("services", null) is Array or not its.get("names", null) is Dictionary or not bool(sim.check_services(its["services"], its["names"])["ok"]):
		return false
	sim.serve(id, its["services"], its["names"])
	return true


static func _read_pools(sim: LabSim, id: String, raw: Dictionary) -> bool:
	if not raw.has("pools"):
		return true
	if not raw["pools"] is Array:
		return false
	for one: Variant in raw["pools"] as Array:
		if not one is Dictionary or (one as Dictionary).is_empty():
			return false
		for key: String in ["ip", "mask", "first", "last", "gateway", "dns"]:
			if not (one as Dictionary).get(key, null) is String:
				return false
		var checked: Dictionary = LabDhcp.check(sim, id, 0, one)
		var number: int = whole((one as Dictionary).get("id", null))
		if not bool(checked["ok"]) or number < 1 or number > HIGHEST or (sim.pools.get(id, []) as Array).any(func(pool: LabPool) -> bool: return pool.id == number):
			return false
		LabDhcp.put(sim, id, 0, checked["pool"])
		(checked["pool"] as LabPool).id = number
	return true


## Who has been lent which address. It names other devices, so it is read when all of them are there.
static func _read_pool_leases(sim: LabSim, id: String, raw: Dictionary) -> bool:
	if not raw.has("pool_leases"):
		return true
	var pools: Array = sim.pools.get(id, [])
	if not raw["pool_leases"] is Array or (raw["pool_leases"] as Array).size() != pools.size():
		return false
	for at: int in pools.size():
		if not raw["pool_leases"][at] is Dictionary or not _read_leases(sim, pools[at], raw["pool_leases"][at]):
			return false
	return true


static func _read_leases(sim: LabSim, net: RouterNet, raw: Dictionary) -> bool:
	for holder: Variant in raw:
		var address: int = Ip.parse(_text(raw, str(holder)))
		if not sim.has_device(str(holder)) or address < 0:
			return false
		net.leases[str(holder)] = address
	return true


static func _read_relays(sim: LabSim, device: NetworkSim.SimDevice, raw: Dictionary) -> bool:
	if not raw.has("relays"):
		return true
	if not raw["relays"] is Dictionary:
		return false
	for id: Variant in raw["relays"] as Dictionary:
		var command := LabRelayCommand.new(device.id, str(id).to_int(), _text(raw["relays"], str(id)))
		if command.ip == "" or not bool(command.check(sim)["ok"]):
			return false
		sim.net_of(device, command.net).relay = Ip.parse(command.ip)
	return true


static func _read_spared(sim: LabSim, id: String, raw: Dictionary) -> bool:
	if not raw.has("spared"):
		return true
	if not raw["spared"] is Array or (raw["spared"] as Array).is_empty() or not bool(LabDhcp.check_spared(sim, id, raw["spared"])["ok"]):
		return false
	LabDhcp.spare(sim, id, raw["spared"])
	return true


static func _read_ospf(sim: LabSim, id: String, raw: Dictionary) -> bool:
	if not raw.has("ospf"):
		return true
	if not raw["ospf"] is Dictionary or (raw["ospf"] as Dictionary).is_empty() or not bool(LabOspf.check(sim, id, raw["ospf"])["ok"]):
		return false
	LabOspf.put(sim, id, raw["ospf"])
	return true


static func _read_lists(sim: LabSim, id: String, raw: Dictionary) -> bool:
	if not raw.has("lists"):
		return true
	if not raw["lists"] is Dictionary or (raw["lists"] as Dictionary).is_empty() or not bool(LabAcl.check(sim, id, raw["lists"])["ok"]):
		return false
	LabAcl.put(sim, id, raw["lists"])
	return true


static func _read_server(sim: LabSim, device: NetworkSim.SimDevice, raw: Dictionary) -> bool:
	var hosting: LabHosting = sim.hosting as LabHosting
	if not raw.get("power", null) is bool or not raw.get("machines", null) is Array or not sim.nics_of(device.id).has(_text(raw, "page_port")):
		return false
	hosting.set_page_port(device.id, raw["page_port"])
	hosting.set_powered(device.id, raw["power"])
	if not _read_host(sim, device, raw["page_port"], raw) or not _read_serves(sim, device.id, raw) or not _read_pools(sim, device.id, raw):
		return false
	for one: Variant in raw["machines"] as Array:
		if not one is Dictionary or not _read_machine(sim, device.id, one as Dictionary):
			return false
	return true


static func _read_machine(sim: LabSim, host: String, raw: Dictionary) -> bool:
	var hosting: LabHosting = sim.hosting as LabHosting
	var id: String = _text(raw, "id")
	var number: int = id.trim_prefix("vm").to_int() if id.length() < 9 else 0
	# A copy has the numbers of the first ones, and gets its own.
	if number > 0 and hosting.machine(id) != null and hosting.host_of(hosting.machine(id)) != host and not sim._reads_file:
		number = hosting.next_number()
		id = "vm%d" % number
	var memory: int = whole(raw.get("memory", null))
	var disk: int = whole(raw.get("disk", null))
	var called: String = _text(raw, "name")
	if not sim._reads_file and not hosting.check_name(called).is_empty():
		called = _next_name(hosting, called)
	if number < 1 or number >= HIGHEST or id != "vm%d" % number or hosting.machine(id) != null or not hosting.check_name(called).is_empty() \
			or not hosting.check_size(memory, disk, _text(raw, "system"), null, host).is_empty() or not raw.get("on", null) is bool \
			or not bool(sim.check_tag(whole(raw.get("vlan", null)))["ok"]) or not sim.nics_of(host).has(_text(raw, "nic")):
		return false
	var made: NetworkSim.SimDevice = hosting.add_as(number, host, raw["nic"])
	made.name = called
	made.memory = memory
	made.disk = disk
	made.system = raw["system"]
	made.on = raw["on"]
	made.vlan = whole(raw["vlan"])
	return _read_host(sim, made, Hosting.PORT, raw) and _read_serves(sim, id, raw) and _read_pools(sim, id, raw)


## "Web 2" after "Web", for the copy of a machine: two of the same name cannot be told apart.
static func _next_name(hosting: Hosting, called: String) -> String:
	for number: int in range(2, 1000):
		var next: String = "%s %d" % [called.left(16), number]
		if hosting.check_name(next).is_empty():
			return next
	return called


static func _read_switch(sim: LabSim, device: NetworkSim.SimDevice, raw: Dictionary) -> bool:
	if not device.managed:
		return true
	if not raw.get("settings", null) is Dictionary:
		return false
	var wanted: Dictionary = _whole_settings(device, raw["settings"] as Dictionary)
	if wanted.is_empty():
		return false
	var names: Dictionary = _open_vlans(device, wanted)
	if not Console.take_settings(sim, device, wanted):
		return false
	if not Console.is_typed(sim, device):
		for one: Dictionary in device.vlans:
			one["name"] = names[one["id"]]
		return true
	for key: String in ["plugged", "let_in"]:
		if not raw.get(key, null) is bool:
			return false
	if not raw.get("kept", null) is Dictionary:
		return false
	device.plugged = raw["plugged"]
	device.let_in = bool(raw["let_in"]) and device.secret != ""
	device.kept = {}
	if not (raw["kept"] as Dictionary).is_empty():
		device.kept = Console.tidy(sim, device, raw["kept"] as Dictionary)
		return not device.kept.is_empty()
	return true


## One with a page only takes a VLAN that it has, so those are there before the ports are read. Returns their names: number -> name.
static func _open_vlans(device: NetworkSim.SimDevice, wanted: Dictionary) -> Dictionary:
	var names: Dictionary = {}
	device.vlans = []
	for one: Variant in wanted["vlans"] as Array if wanted.get("vlans", null) is Array else []:
		if one is Dictionary and (one as Dictionary).get("name", null) is String and not has_signs(one["name"]):
			names[whole((one as Dictionary).get("id", null))] = one["name"]
			device.vlans.append({"id": whole((one as Dictionary).get("id", null)), "name": one["name"]})
	return names


## Settings with every port in them, or {} when they name a port it does not have.
static func _whole_settings(device: NetworkSim.SimDevice, raw: Dictionary) -> Dictionary:
	if not raw.get("ports", null) is Dictionary:
		return {}
	var ports: Dictionary = Console.blank(device)["ports"]
	for port_name: Variant in raw["ports"] as Dictionary:
		if not ports.has(port_name):
			return {}
		ports[port_name] = raw["ports"][port_name]
	return raw.merged({"ports": ports}, true)


static func _read_router(sim: LabSim, device: NetworkSim.SimDevice, raw: Dictionary) -> bool:
	if not raw.get("settings", null) is Dictionary:
		return false
	var its: Dictionary = raw["settings"]
	if not _are_nets(its.get("nets", null)) or not _are_rules(its.get("rules", null)) or whole(its.get("next_rule_id", null)) < 1 or whole(its["next_rule_id"]) > HIGHEST:
		return false
	for key: String in ["wan_ip", "wan_mask", "wan_gateway", "dns", "extra_ip", "wan_mode"]:
		if not its.get(key, null) is String:
			return false
	if LabVlanIp.is_core(device):
		return _read_core(sim, device, raw, its)
	if not its.get("nat", null) is bool or not Sites.take_settings(sim, device, its):
		return false
	if its["dns"] != "" and not Ip.is_unicast(device.dns):
		return false
	if not _read_pools(sim, device.id, raw) or not _read_relays(sim, device, raw):
		return false
	if sim.is_routed(device):
		device.nat = false
		return device.wan_mode == "none" and its["wan_ip"] == "" and device.rules.is_empty() and device.extra_ip < 0
	if device.wan_mode != "fixed":
		return its["wan_ip"] == "" and its["wan_gateway"] == ""
	return bool(sim.check_host(its["wan_ip"], its["wan_mask"], its["wan_gateway"])["ok"]) \
			and sim.net_overlapping(device.id, Ip.parse(its["wan_ip"]), Ip.parse(its["wan_mask"])) == null


## A switch that routes: its ports and VLANs first, and then the addresses in them.
static func _read_core(sim: LabSim, device: NetworkSim.SimDevice, raw: Dictionary, its: Dictionary) -> bool:
	if not raw.get("switch", null) is Dictionary or its["wan_mode"] != "none" or its["wan_ip"] != "" or its["extra_ip"] != "" or not (its["rules"] as Array).is_empty():
		return false
	var ports: Dictionary = _whole_settings(device, raw["switch"] as Dictionary)
	if ports.is_empty():
		return false
	var names: Dictionary = _open_vlans(device, ports)
	if not Console.take_settings(sim, device, ports):
		return false
	for one: Dictionary in device.vlans:
		if not names.has(one["id"]):
			return false
		one["name"] = names[one["id"]]
	device.nat = false
	device.dns = Ip.parse(its["dns"])
	return LabVlanIp.nets_from_plain(sim, device, its["nets"] as Array) and Routes.load_plain(sim, device, its) and (its["dns"] == "" or Ip.is_unicast(device.dns)) \
			and _read_pools(sim, device.id, raw) and _read_relays(sim, device, raw)


## Whether each of these is what a network of a router looks like: a text where a text should be, and so on. What it says is looked at afterwards.
static func _are_nets(raw: Variant) -> bool:
	if not raw is Array:
		return false
	for net: Variant in raw as Array:
		if not net is Dictionary or not (net as Dictionary).get("dhcp", null) is Dictionary or not (net["dhcp"] as Dictionary).get("on", null) is bool:
			return false
		for text: String in ["name", "ip", "mask", "port"]:
			if not (net as Dictionary).get(text, null) is String:
				return false
		for text: String in ["first", "last"]:
			if not (net["dhcp"] as Dictionary).get(text, null) is String:
				return false
		if has_signs(net["name"]):
			return false
	return true


static func _are_rules(raw: Variant) -> bool:
	if not raw is Array or (raw as Array).size() > 200:
		return false
	for rule: Variant in raw as Array:
		if not rule is Dictionary or whole((rule as Dictionary).get("id", null)) < 1 or whole(rule["id"]) > HIGHEST:
			return false
		for text: String in ["action", "from", "proto", "to_ip"]:
			if not (rule as Dictionary).get(text, null) is String:
				return false
		for number: String in ["port", "to_port"]:
			if whole((rule as Dictionary).get(number, null)) < 0 or whole(rule[number]) > 65535:
				return false
	return true


## Who holds which address, and which computer the blue cable goes to. These name other devices, so they are read when all of them are there.
static func _read_ties(sim: LabSim, raw: Dictionary) -> bool:
	var device: NetworkSim.SimDevice = sim.dev(raw["id"])
	if raw.has("line"):
		if sim.device_kind(_text(raw, "line")) != "fibrebox" or not device.auto:
			return false
		sim.line_from[device.id] = raw["line"]
	if raw.has("console_to"):
		device.console_to = _text(raw, "console_to")
		if device.console_to != "" and not Console.can_reach(sim, device, device.console_to):
			return false
	if device.kind == "fibrebox" and not _read_line(sim, device.id, _text(raw, "ip")):
		return false
	if not _read_pool_leases(sim, device.id, raw):
		return false
	for machine: Variant in raw["machines"] as Array if device.kind == "server" else []:
		if not _read_pool_leases(sim, _text(machine, "id"), machine):
			return false
	if device.kind != "nat_router":
		return true
	if not raw.get("leases", null) is Array or (raw["leases"] as Array).size() != device.nets.size():
		return false
	for at: int in device.nets.size():
		if not raw["leases"][at] is Dictionary or not _read_leases(sim, device.nets[at], raw["leases"][at]):
			return false
		device.nets[at].lend_for(device.nets[at].lease_minutes, sim.now())
	if raw.has("leased"):
		var leased: Dictionary = raw["leased"] if raw["leased"] is Dictionary else {}
		if device.wan_mode != "auto" or not bool(sim.check_host(_text(leased, "ip"), _text(leased, "mask"), _text(leased, "gateway"))["ok"]) \
				or (_text(leased, "from") != "" and not sim.device_kind(_text(leased, "from")) in ["nat_router", "server", "vm"]):
			return false
		var wan: NetworkSim.SimPort = device.ports[NetworkSim.WAN]
		wan.ip = Ip.parse(leased["ip"])
		wan.mask = Ip.parse(leased["mask"])
		device.wan_gateway = Ip.parse(leased["gateway"])
		device.wan_leased = true
		device.wan_from = leased["from"]
	return true


## The line's public address. It is one that the provider could have given it, and nobody else has it.
static func _read_line(sim: LabSim, id: String, ip: String) -> bool:
	var address: int = Ip.parse(ip)
	var above: int = address - Ip.parse(str(LabSim.facts()["internet"]["first"]))
	if address < 0 or above < 0 or above > 2 * sim.limit() or above % 2 != 0:
		return false
	for other: String in sim.firm.lines:
		if other != id and str(sim.firm.lines[other]["ip"]) == Ip.to_text(address):
			# The next one in the file says itself which it has, and gets this one's for the moment.
			sim.firm.lines[other]["ip"] = sim.firm.lines[id]["ip"]
			sim._sites[other]["line"]["extra_address"] = sim._sites[id]["line"]["extra_address"]
	sim.firm.lines[id]["ip"] = Ip.to_text(address)
	sim._sites[id]["line"]["extra_address"] = Ip.to_text(address + 1)
	return true


# ---------------------------------------------------------------------------
# The rest of the sheet

static func _read_cables(sim: LabSim, cables: Array) -> bool:
	for raw: Variant in cables:
		if not raw is Dictionary:
			return false
		var id: int = whole((raw as Dictionary).get("id", null))
		var a: String = _text(raw, "a")
		var b: String = _text(raw, "b")
		if id < 1 or id >= HIGHEST or sim.has_cable(id) or not sim.has_port(a) or not sim.has_port(b) or sim.port_in_use(a) or sim.port_in_use(b):
			return false
		# Only a switch can have a cable back to itself, as in ConnectCableCommand.
		if a == b or (sim.device_of(a) == sim.device_of(b) and not sim.is_switch(sim.device_of(a))):
			return false
		sim._next_cable_id = id
		sim._join(a, b)
	for id: int in sim._cables:
		sim._next_cable_id = maxi(sim._next_cable_id, id + 1)
	return true


static func _read_marks(sim: LabSim, data: Dictionary) -> bool:
	if (data["texts"] as Array).size() > sim.most("most") or (data["frames"] as Array).size() > sim.most("frames"):
		return false
	for raw: Variant in (data["texts"] as Array) + (data["frames"] as Array):
		if not raw is Dictionary:
			return false
		var one: Dictionary = raw
		var id: int = whole(one.get("id", null))
		var is_frame: bool = one.has("w")
		var words: Variant = one.get("name" if is_frame else "text", null)
		var x: int = whole(one.get("x", null))
		var y: int = whole(one.get("y", null))
		if id < 1 or id >= HIGHEST or sim.texts.has(id) or sim.frames.has(id) or not words is String or (words as String).length() > sim.most("longest") \
				or has_signs(words, "\n") or not sim.is_on_sheet(x, y):
			return false
		sim._next_mark = maxi(sim._next_mark, id + 1)
		if not is_frame:
			if (words as String).strip_edges() == "":
				return false
			sim.texts[id] = {"text": words, "x": x, "y": y}
			continue
		var w: int = whole(one.get("w", null))
		var h: int = whole(one.get("h", null))
		if w < 1 or h < 1 or not sim.is_on_sheet(x + w, y + h):
			return false
		sim.frames[id] = {"name": words, "rect": Rect2i(x, y, w, h)}
	return true


## Numbers that have been used up stay so, also when what had them is gone.
static func _read_next(sim: LabSim, raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	var next: Dictionary = {}
	for key: String in ["device", "cable", "mark", "machine"]:
		next[key] = whole((raw as Dictionary).get(key, null))
		if int(next[key]) < 1 or int(next[key]) > HIGHEST:
			return false
	sim._next_device = maxi(sim._next_device, next["device"])
	sim._next_cable_id = maxi(sim._next_cable_id, next["cable"])
	sim._next_mark = maxi(sim._next_mark, next["mark"])
	(sim.hosting as LabHosting).use_up(next["machine"])
	return true


## A whole number, or -1 for anything else. One with a point and a zero is what JSON makes of it.
static func whole(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(float(value)) or float(value) != floorf(float(value)) or absf(float(value)) > 1e9:
		return -1
	return int(value)
