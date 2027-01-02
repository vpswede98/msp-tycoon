class_name LabSim
extends NetworkSim
## The sheet in network mode: whatever somebody puts on it, joined and set up as they like. The rules of the network are those of the story,
## and nothing else of the story is here: nobody rings, pays, waits or forbids anything, and time stands still.
##
## Everything stands in one place, "lab". Each line from the internet provider is a device of its own, with a name in IspLines that is its id.
## What can be put out is in data/lab.json. Ids are never used twice, not even after something has been undone.

const PATH := "res://data/lab.json"
const SITE := "lab"
const INTERNET := "internet"
const LEASED_DEFAULT := 254

var places: Dictionary = {}  # device id -> Vector2i, in millimetres
var texts: Dictionary = {}  # id -> {"text", "x", "y"}
var frames: Dictionary = {}  # id -> {"name", "rect": Rect2i}
## What the servers and the machines on them answer to: id -> {"services": [ids], "names": {name: address as a number}}
var serves: Dictionary = {}
var spared: Dictionary = {}  # router -> [[first, last]]: the addresses it never gives anybody, whatever its ranges say
var ospf: Dictionary = {}  # router -> what it is told of OSPF. See LabOspf
var lists: Dictionary = {}  # router -> its access lists, and where they stand. See LabAcl
var fault_word: String = ""  # while a router tells somebody that it can't get something further: what kind of message that is, as in LabAclWords.ICMP
var asked: Dictionary = {}  # how far LabCheck.say() has come with each thing it has found
var tried: Dictionary = {}  # what was sent last, by hand: see again()
var pools: Dictionary = {}  # server, machine or router -> [LabPool]: the ranges it hands out addresses from
var line_from: Dictionary = {}  # computer -> the line that its address comes from, when it is plugged straight in to one
var lent: Dictionary = {}  # computer -> the address it was lent. See LabLease

var _kept: Dictionary = {}  # the computers with a lent address that they would not be given now -> why. See LabLease
var _by_itself: Dictionary = {}  # the computers that were given no address and have taken one of their own
var _relayed: Dictionary = {}  # what came of each question a router passed on, while everybody asks
var _settles: bool = false
var _reads_file: bool = false  # a sheet is read, where every id has to be its own. A copy gets new ones.
var _sheet_rings: Dictionary = {}  # what LabRings has found, while it is held
var _holds_rings: bool = false
var _map: Dictionary = {}  # what LabOspf has found, while the rings are held
var _shelf: Dictionary = {}  # model -> its lines in data/lab.json
var _next_device: int = 1
var _next_mark: int = 1  # for texts and frames


func _init(seed_value: int = 1) -> void:
	super(seed_value)
	var data: Dictionary = facts()
	_devices.clear()
	_device_order = PackedStringArray()
	known = [SITE] as Array[String]
	people = {PLAYER: SITE}
	hosting = LabHosting.new()
	for group: Dictionary in data["shelf"]:
		for model: Dictionary in group["models"]:
			_shelf[str(model["id"])] = model
	_models = _models.duplicate(true)
	_models.merge(data["models"] as Dictionary)
	for model: String in data["routes"]:
		_models[model]["routes"] = int(data["routes"][model])
	_balance = _balance.duplicate(true)
	_balance["ping"]["max_hops"] = int(data["max_hops"])
	_error_texts = _error_texts.duplicate()
	_error_texts.merge(data["refused"] as Dictionary, true)
	_codes = _other_words(_codes, data["words_for"]["codes"])
	_connect_texts = _other_words(_connect_texts, data["words_for"]["connect"])
	_return_reasons = _return_reasons.merged(data["words_for"]["return_reasons"], true)
	_hop_texts = _hop_texts.merged(data["words_for"]["hops"], true)
	# The garage is only named so that the provider has a port for its own address. Nothing leads there.
	_sites = {GARAGE: {"name": "", "line": {"box": ""}}, SITE: {"name": ""}}
	firm._sites = _sites
	IspLines._build_outside(self)
	for host_id: String in _outside.keys():
		if host_id != ISP and not (data["internet"]["hosts"] as Array).has(host_id.trim_prefix(HOST_PREFIX)):
			_outside.erase(host_id)


## The story's words for each result, with those that only fit a garage written over.
static func _other_words(words: Dictionary, over: Dictionary) -> Dictionary:
	var out: Dictionary = words.duplicate(true)
	for code: String in over:
		out[code] = (out.get(code, {}) as Dictionary).merged(over[code], true)
	return out


static func facts() -> Dictionary:
	return OutWork.read_file(PATH)


# ---------------------------------------------------------------------------
# What is on the sheet

func limit() -> int:
	return int(facts()["limit"])


## How many more things there is room for.
func room() -> int:
	return limit() - _device_order.size()


func most(what: String) -> int:
	return int(facts()["words"][what])


func shelf_info(model: String) -> Dictionary:
	return _shelf.get(model, {}) as Dictionary


func is_on_sheet(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x <= int(facts()["sheet"]["wide"]) and y <= int(facts()["sheet"]["high"])


## The model on the shelf that this was.
func model_of(device_id: String) -> String:
	return str(dev(device_id).info["shelf"])


func ids() -> PackedStringArray:
	return _device_order.duplicate()


## A new one from the shelf, with a name nothing else has. Returns its id.
func put_out(model: String, x: int, y: int) -> String:
	var id: String = "d%d" % _next_device
	_make(id, model, free_name(str(shelf_info(model)["called"])), Vector2i(x, y))
	_settle()
	return id


func _make(id: String, model: String, called: String, at: Vector2i) -> SimDevice:
	_next_device = maxi(_next_device, id.trim_prefix("d").to_int() + 1)
	var info: Dictionary = (shelf_info(model)["box"] as Dictionary).duplicate(true)
	info.merge({"id": id, "name": called, "shelf": model})
	_add_device(info, SITE)
	var device: SimDevice = dev(id)
	places[id] = at
	LabVlanIp.prepare(device)
	if is_routed(device) and not LabVlanIp.is_core(device):
		_bare_ports(device)
	if device.kind == "server":
		(hosting as LabHosting).add_server(id, model, device.port_order[0])
	if device.kind == "fibrebox":
		_open_line(id)
	give_name(id, called)
	return device


## A router whose ports are each a network of its own. It has no internet side.
func is_routed(device: SimDevice) -> bool:
	return bool((_models.get(device.model, {}) as Dictionary).get("routed", false))


## Each port of such a router has a network with no address yet. The internet side is only there so that everybody who looks finds nothing on it.
func _bare_ports(device: SimDevice) -> void:
	var none := SimPort.new()
	none.name = WAN
	none.label = ""
	device.ports[WAN] = none
	device.nets = []
	for at: int in device.port_order.size():
		var net := RouterNet.new()
		net.id = at + 1
		net.name = str(device.info["labels"][device.port_order[at]]).capitalize()
		net.port = device.port_order[at] if at > 0 else ""
		for other: RouterNet in device.nets:
			other.reach.append(net.id)
			net.reach.append(other.id)
		device.nets.append(net)


## The first name with this beginning that nothing on the sheet has.
func free_name(beginning: String) -> String:
	var number: int = 1
	while is_name_taken(beginning + str(number)):
		number += 1
	return beginning + str(number)


func is_name_taken(called: String, but: String = "") -> bool:
	for id: String in _device_order:
		if id != but and device_name(id).to_lower() == called.to_lower():
			return true
	return false


func take_off(device_id: String) -> void:
	var device: SimDevice = dev(device_id)
	for port_name: String in device.port_order:
		var cable_id: int = (device.ports[port_name] as SimPort).cable_id
		if cable_id >= 0:
			_port(other_end(cable_id, device_id + "/" + port_name)).cable_id = -1
			_cables.erase(cable_id)
	if device.kind == "server":
		for machine: SimDevice in hosting.machines(device_id):
			serves.erase(machine.id)
			_forget_giver(machine.id)
		(hosting as LabHosting).remove_server(device_id)
	if device.kind == "fibrebox":
		_close_line(device_id)
	_devices.erase(device_id)
	_device_order.remove_at(_device_order.find(device_id))
	places.erase(device_id)
	serves.erase(device_id)
	line_from.erase(device_id)
	ospf.erase(device_id)
	lists.erase(device_id)
	spared.erase(device_id)
	_by_itself.erase(device_id)
	lent.erase(device_id)
	_forget_giver(device_id)
	for pool: LabPool in all_pools():
		pool.give_back(device_id)
	for other_id: String in _device_order:
		var other: SimDevice = dev(other_id)
		if other.console_to == device_id:
			other.console_to = ""
		for net: RouterNet in other.nets:
			net.give_back(device_id)
	_settle()


## The same things once more, `by` to the side. Returns {old id: new id}.
func copy(device_ids: Array, by: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	# In the order they stand in, whatever order they were chosen in.
	for id: String in Array(_device_order).filter(func(one: String) -> bool: return device_ids.has(one)):
		var plain: Dictionary = LabSheet.device_to_plain(self, id)
		var new_id: String = "d%d" % _next_device
		plain.merge({"id": new_id, "name": free_name(str(shelf_info(model_of(id))["called"])), "x": places[id].x + by.x, "y": places[id].y + by.y}, true)
		LabSheet.make_new(self, plain)
		LabSheet.device_from_plain(self, plain)
		out[id] = new_id
	for old: String in out:
		var its: SimDevice = dev(str(out[old]))
		its.console_to = str(out.get(dev(old).console_to, ""))
	for cable_id: int in _cables.keys():
		var ends: Array = [str(_cables[cable_id]["a"]), str(_cables[cable_id]["b"])]
		if ends.all(func(end: String) -> bool: return out.has(device_of(end))):
			_join("%s/%s" % [out[device_of(ends[0])], port_name_of(ends[0])], "%s/%s" % [out[device_of(ends[1])], port_name_of(ends[1])])
	_settle()
	return out


## Returns the id of the words, or 0 when they are gone.
func write(id: int, text: String, x: int, y: int) -> int:
	if text.is_empty():
		texts.erase(id)
		return 0
	if id == 0:
		id = _next_mark
		_next_mark += 1
	texts[id] = {"text": text, "x": x, "y": y}
	return id


func ring(id: int, called: String, rect: Rect2i) -> int:
	if rect.size.x == 0:
		frames.erase(id)
		return 0
	if id == 0:
		id = _next_mark
		_next_mark += 1
	frames[id] = {"name": called, "rect": rect}
	return id


## Everything a screen needs, as in the story, and "lab" with where it all stands. Beside what the story says of a device there is "shelf", the
## model it was on the shelf, and "routed" and "route_room" for a router, "name_server" for the one it was told of, "serves" for a server and
## each machine on one, and "public" for a line from the internet. A switch that can have an address has it under "own", and one that routes has "core".
## A switch with settings has "tree", what spanning tree has come to in each VLAN, and "port_costs", both as in LabTree, and "grouped", the ports that
## are in a group with others, as in LabBundle. "up" on a network of a router says whether its address is there now. "gives" is what one of them hands
## out addresses from, "relay" on a network of a router is where it sends questions for an address on to, and "by_itself" is true for a computer that has taken an address of its own. When one
## keeps an address that it would not be given now, "lent_how" says why, as in LabLease, and "lent_by" is the name of whoever lent it. Else both are "".
func get_state() -> Dictionary:
	var held: bool = _holds_rings
	hold_rings(true)
	var state: Dictionary = super()
	var tree: Dictionary = Rings.find(self)
	for id: String in state["devices"]:
		var entry: Dictionary = state["devices"][id]
		var device: SimDevice = dev(id)
		entry["shelf"] = model_of(id)
		if device.managed and not device.locked:
			entry["tree"] = LabTree.snapshot(self, tree, id)
			entry["port_costs"] = LabTree.costs(self, tree["joined"], device)
			entry["grouped"] = LabBundle.snapshot(self, tree["joined"], id)
		match device.kind:
			"nat_router":
				entry.merge({"routed": is_routed(device), "route_room": routes_for(device.model), "name_server": Ip.to_text(device.dns), "gives": LabDhcp.told(self, id)})
				for at: int in device.nets.size():
					entry["nets"][at].merge({"relay": Ip.to_text(device.nets[at].relay), "up": is_up(device, device.nets[at])})
				if not entry.has("routes"):
					entry["routes"] = []
				entry["spared"] = LabDhcp.spared_text(self, id)
				entry["lists"] = LabAcl.to_plain(self, id)
				entry["table"] = LabTable.of(self, device)
				if LabOspf.can_have(self, device):
					entry["ospf"] = LabOspf.snapshot(self, _the_map() if not ospf.is_empty() else {}, id)
				if LabVlanIp.is_core(device):
					LabVlanIp.add_state(device, entry, _port_vlans)
			"switch":
				if device.ports.has(LabVlanIp.OWN) and not device.locked:
					entry["own"] = LabVlanIp.own_to_plain(device)
			"server":
				entry["serves"] = _serves_plain(id)
				entry["gives"] = LabDhcp.told(self, id)
				for machine: Dictionary in entry["machines"]:
					machine["serves"] = _serves_plain(str(machine["id"]))
					machine["gives"] = LabDhcp.told(self, str(machine["id"]))
			"pc":
				entry["by_itself"] = _by_itself.has(id)
				entry["lent_how"] = kept_how(id)
				entry["lent_by"] = lender_of(id) if _kept.has(id) else ""
			"fibrebox":
				entry["public"] = _public(id)
	var at: Dictionary = {}
	for id: String in places:
		at[id] = [places[id].x, places[id].y]
	var words: Array[Dictionary] = []
	for id: int in texts:
		words.append({"id": id, "text": texts[id]["text"], "x": texts[id]["x"], "y": texts[id]["y"]})
	var rings: Array[Dictionary] = []
	for id: int in frames:
		var rect: Rect2i = frames[id]["rect"]
		rings.append({"id": id, "name": frames[id]["name"], "x": rect.position.x, "y": rect.position.y, "w": rect.size.x, "h": rect.size.y})
	hold_rings(held)
	state["lab"] = {"places": at, "texts": words, "frames": rings}
	return state


func _serves_plain(id: String) -> Dictionary:
	var its: Dictionary = serves.get(id, {"services": [], "names": {}})
	var names: Dictionary = {}
	for called: String in its["names"]:
		names[called] = Ip.to_text(int(its["names"][called]))
	return {"services": (its["services"] as Array).duplicate(), "names": names}


# ---------------------------------------------------------------------------
# Lines from the internet

func _open_line(id: String) -> void:
	var taken: Array = firm.lines.values().map(func(line: Dictionary) -> String: return str(line["ip"]))
	var address: int = Ip.parse(str(facts()["internet"]["first"]))
	while taken.has(Ip.to_text(address)):
		address += 2
	_sites[id] = {"name": "", "line": {"box": id, "label": "line to the customer", "extra_address": Ip.to_text(address + 1)}}
	firm.lines[id] = {"plan": str(facts()["internet"]["plan"]), "state": "active", "day": -1, "ip": Ip.to_text(address), "extra": {"state": "active", "day": -1}}
	var isp: SimDevice = _outside[ISP]
	var line := SimPort.new()
	line.name = IspLines.port_of(id)
	line.label = str(_sites[id]["line"]["label"])
	line.ip = Ip.parse(str(firm.isp_value("gateway")))
	line.mask = Ip.parse(str(firm.isp_value("mask")))
	isp.ports[line.name] = line
	isp.port_order.append(line.name)


func _close_line(id: String) -> void:
	var isp: SimDevice = _outside[ISP]
	isp.ports.erase(IspLines.port_of(id))
	isp.port_order.remove_at(isp.port_order.find(IspLines.port_of(id)))
	firm.lines.erase(id)
	_sites.erase(id)


## What the provider has written on the paper that came with the line.
func _public(id: String) -> Dictionary:
	return {"ip": str(firm.lines[id]["ip"]), "extra_ip": str(firm.extra_at(id)["ip"]), "mask": str(firm.isp_value("mask")), "gateway": str(firm.isp_value("gateway")),
			"dns": str(firm.isp_value("dns"))}


func line_of(box: SimDevice) -> String:
	return box.id


func is_line_taken(device: SimDevice, line: String) -> bool:
	return super(device, line) or line_from.keys().any(func(id: String) -> bool: return id != device.id and str(line_from[id]) == line)


# ---------------------------------------------------------------------------
# Who gives a computer its address. See LabDhcp

func _settle() -> void:
	if _settles:
		return
	_settles = true
	_relayed = {}
	_by_itself.clear()
	_kept.clear()
	LabOspf.tidy(self)
	LabAcl.tidy(self)
	var held: bool = _holds_rings
	hold_rings(true)
	super()
	# A question can be passed on through a router that has only now been given its own address.
	if not pools.is_empty() and _device_order.size() > 0 and Array(_device_order).any(func(id: String) -> bool: return dev(id).wan_mode == "auto"):
		_relayed = {}
		super()
	for id: String in _device_order:
		var device: SimDevice = dev(id)
		if device.kind == "pc" and device.auto and not lent.has(id) and not _by_itself.has(id) and not line_from.has(id):
			var port: SimPort = device.ports[device.port_order[0]]
			if port.ip >= 0:
				LabLease.note(self, device, port, _giver_near(device, port.name)["router"])
	hold_rings(held)
	_relayed = {}
	_settles = false


func all_pools() -> Array[LabPool]:
	var out: Array[LabPool] = []
	for id: String in pools:
		out.append_array(pools[id])
	return out


func _forget_giver(id: String) -> void:
	pools.erase(id)


func relayed(router: SimDevice, net: RouterNet) -> Dictionary:
	var key: String = "%s %d" % [router.id, net.id]
	if not _relayed.has(key):
		var found: Dictionary = LabDhcp.relay(self, router, net)
		if not _settles:
			return found
		_relayed[key] = found
	return (_relayed[key] as Dictionary).duplicate(true)


func _giver_near(device: SimDevice, port_name: String) -> Dictionary:
	var nearest: Dictionary = {}
	for offer: Dictionary in LabDhcp.offers(self, device, port_name):
		var net: RouterNet = offer["net"]
		if net == null:
			continue
		var clashes: bool = port_name == WAN and net_overlapping(device.id, net.ip, net.mask) != null
		if not clashes and (_holds_one(net, device.id) or LabDhcp.free_address(self, net, device, port_name) >= 0):
			return offer
		if nearest.is_empty():
			nearest = offer
	return nearest


func _holds_one(net: RouterNet, asker: String) -> bool:
	var held: int = int(net.leases.get(asker, -1))
	return held >= 0 and held >= net.dhcp_first and held <= net.dhcp_last


func _lease_from(giver: RouterNet, asker: String) -> int:
	var all: Array[RouterNet] = []
	for id: String in _device_order:
		all.append_array(dev(id).nets)
	all.append_array(all_pools())
	for net: RouterNet in all:
		if net.leases.has(asker) and ((net != giver and net.lease_minutes == 0) or not _holds_one(net, asker)):
			net.give_back(asker)
	if giver == null or dev(asker) == null:
		return -1
	if not giver.leases.has(asker):
		var free: int = LabDhcp.free_address(self, giver, dev(asker), WAN if device_kind(asker) == "nat_router" else dev(asker).port_order[0])
		if free < 0:
			return -1
		giver.leases[asker] = free
	return giver.leases[asker]


## As in the story, and from a server or through another router as well: then the gateway is what is typed in there, and may be none.
func _settle_behind(device: SimDevice) -> void:
	super(device)
	if device.wan_leased and device.wan_from != "":
		var pool: LabPool = _pool_of(device.id)
		if pool != null:
			device.wan_gateway = pool.gateway


func _pool_of(asker: String) -> LabPool:
	for pool: LabPool in all_pools():
		if pool.leases.has(asker):
			return pool
	return null


## A computer goes on with the address it was lent. One that has none and is given none takes one by itself, as soon as there is light in its port.
func _settle_auto(device: SimDevice) -> void:
	var port: SimPort = device.ports[device.port_order[0]]
	var found: Dictionary = _giver_near(device, port.name)
	var held: Dictionary = LabLease.held(self, device)
	_settle_given(device, port, found)
	if not held.is_empty():
		line_from.erase(device.id)
		LabLease.go_on(self, device, port, held, found)
		return
	lent.erase(device.id)
	_by_itself.erase(device.id)
	if port.ip < 0 and NightPower._is_lit(self, device.id + "/" + port.name):
		_by_itself[device.id] = true
		port.ip = LabDhcp.near_address(self, device)
		port.mask = LabDhcp.NEAR_MASK


func _settle_given(device: SimDevice, port: SimPort, found: Dictionary) -> void:
	var giver: RouterNet = found.get("net")
	var address: int = _lease_from(giver, device.id)
	if address >= 0 and address != port.ip:
		Leases.renew(self, giver, device.id)
	port.ip = address
	port.mask = giver.mask if address >= 0 else -1
	device.gateway = -1
	device.dns = -1
	if giver is LabPool and address >= 0:
		device.gateway = (giver as LabPool).gateway
		device.dns = (giver as LabPool).dns
	elif address >= 0:
		device.gateway = giver.ip
		# A router that knows of no name server says "ask me".
		var names: int = name_server_of(found["router"])
		device.dns = names if names >= 0 else giver.ip
	_settle_on_line(device, port, found)


## Asked for again by hand, it forgets what it was lent.
func renew_address(device_id: String) -> void:
	lent.erase(device_id)
	super(device_id)


func set_pc_address(device_id: String, ip: int, mask: int, gateway: int, dns: int = -1) -> void:
	lent.erase(device_id)
	super(device_id, ip, mask, gateway, dns)


## Why this computer has an address that it would not be given now: LabLease.GONE, OFF or CHANGED. "" for everybody else.
func kept_how(device_id: String) -> String:
	return _kept.get(device_id, "")


## The one that lent it its address, by the name it has now, or had last.
func lender_of(device_id: String) -> String:
	return device_name(lent[device_id]["by"]) if has_device(lent[device_id]["by"]) else str(lent[device_id]["called"])


## The words for an answer that was lost, by what is wrong with the one that was to answer.
func lost_answer(code: String, variant: String) -> String:
	if variant == "mask":
		return "mask"
	if code == LabRings.LOOP:
		return "stopped"
	return str({"NO_GATEWAY": "no_gateway", "GATEWAY_UNREACHABLE": "gateway_gone"}.get(code, ""))


func why_no_lease(device: SimDevice, port: SimPort, values: Dictionary) -> String:
	return LabDhcp.why(self, device, port, values)


func get_by_itself(device_id: String) -> bool:
	return _by_itself.has(device_id)


func is_by_itself(device: SimDevice, target: int) -> bool:
	return _by_itself.has(device.id) and not LabDhcp.is_near(target)


## No router passes on anything from or to an address that begins with 169.254. What two on the same cable do with it, when only one of them has such
## an address, is not the same on all systems.
func never_passed_on(device: SimDevice, port: SimPort, target: int) -> Dictionary:
	if LabDhcp.is_near(port.ip) == LabDhcp.is_near(target):
		return {}
	for entry: Dictionary in Wires.segment(self, device, port.name):
		if answers_at(entry, target):
			return {"code": LabRings.NOT_KNOWN, "variant": "near"}
	return {"code": "HOST_UNREACHABLE", "variant": "near"}


## A computer that finds nobody to ask is given the line's own address when it is plugged in to the provider's socket.
func _settle_on_line(device: SimDevice, port: SimPort, found: Dictionary) -> void:
	var held: String = str(line_from.get(device.id, ""))
	line_from.erase(device.id)
	if port.ip >= 0 or not found.is_empty():
		return
	var line: String = IspLines.line_at(self, device.id + "/" + port.name)
	if line.is_empty() or (held != line and is_line_taken(device, line)):
		return
	line_from[device.id] = line
	port.ip = IspLines.address_of(self, line)
	port.mask = Ip.parse(str(firm.isp_value("mask")))
	device.gateway = Ip.parse(str(firm.isp_value("gateway")))
	device.dns = Ip.parse(str(firm.isp_value("dns")))


## The name server a router tells others of: the one it was told of itself, or the one its provider or the router before it says.
func name_server_of(router: SimDevice, depth: int = 0) -> int:
	if router.dns >= 0:
		return router.dns
	if router.wan_mode == "auto" and router.wan_leased and _pool_of(router.id) != null:
		return _pool_of(router.id).dns
	if router.wan_mode == "fixed":
		return Ip.parse(str(firm.isp_value("dns"))) if IspLines._reaches_isp(self, router.id + "/" + WAN) else -1
	return super(router, depth)


# ---------------------------------------------------------------------------
# What the servers answer to

## {"ok": true}, or what is wrong with what somebody wants a server to answer to.
func check_services(services: Array, names: Dictionary) -> Dictionary:
	var there: Array = (facts()["services"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))
	for at: int in services.size():
		if not there.has(services[at]) or services.find(services[at]) != at:
			return LabCommand.no(self, "LAB_UNKNOWN_SERVICE", {}, "services")
	if names.size() > int(facts()["names_most"]):
		return LabCommand.no(self, "LAB_NAMES_FULL", {"max": int(facts()["names_most"])}, "names")
	for called: Variant in names:
		if not called is String or not Ip.is_name(str(called)):
			return LabCommand.no(self, "LAB_BAD_NAME", {"value": str(called).left(40)}, "names")
		if not names[called] is String or not Ip.is_unicast(Ip.parse(str(names[called]))):
			return LabCommand.no(self, "LAB_BAD_NAME_ADDRESS", {"value": str(names[called]).left(40), "name": called}, "names")
	return {"ok": true}


func serve(id: String, services: Array, names: Dictionary) -> void:
	var kept: Dictionary = {}
	if services.has("names"):
		for called: String in names:
			kept[called.to_lower()] = Ip.parse(str(names[called]))
	serves[id] = {"services": services.duplicate(), "names": kept}
	if services.is_empty():
		serves.erase(id)


func answers_more(device: SimDevice, proto: String, port: int) -> bool:
	if not serves.has(device.id):
		return false
	for service: Dictionary in facts()["services"]:
		if (serves[device.id]["services"] as Array).has(service["id"]) \
				and (service["ports"] as Array).any(func(one: Dictionary) -> bool: return str(one["proto"]) == proto and int(one["port"]) == port):
			return true
	return false


func is_name_server(device: SimDevice) -> bool:
	return super(device) or (serves.has(device.id) and (serves[device.id]["services"] as Array).has("names"))


func address_at(server: SimDevice, host_name: String) -> int:
	return super(server, host_name) if server.outside else int(serves[server.id]["names"].get(host_name, -1))


func is_server(device_id: String) -> bool:
	return (hosting as LabHosting).has_server(device_id)


func nics_of(device_id: String) -> Array:
	return Array(dev(device_id).port_order) if is_server(device_id) else []


func own_port(device: SimDevice) -> String:
	if device.ports.has(LabVlanIp.OWN):
		return LabVlanIp.OWN
	return (hosting as LabHosting).page_port(device.id) if is_server(device.id) else device.port_order[0]


func set_page_port(port_name: String, device_id: String = "") -> void:
	var server: SimDevice = dev(device_id)
	for other: String in server.port_order:
		(server.ports[other] as SimPort).ip = -1
		(server.ports[other] as SimPort).mask = -1
	(hosting as LabHosting).set_page_port(device_id, port_name)
	# What was found out about who hears whom went by the other port.
	_ways = {}
	_ways_for = []


func set_power(on: bool, device_id: String = "") -> void:
	(hosting as LabHosting).set_powered(device_id, on)
	_settle()


## Whoever has the sheet in front of them can open any page on it.
func check_server_page(_from_device: String = "", host: String = "") -> Dictionary:
	return {"ok": true} if is_server(host) else LabCommand.no(self, "LAB_NOT_A_SERVER")


func delete_machine(machine_id: String) -> void:
	serves.erase(machine_id)
	_forget_giver(machine_id)
	super(machine_id)


# ---------------------------------------------------------------------------
# What is otherwise than in the story

func routes_for(model: String) -> int:
	return int((_models.get(model, {}) as Dictionary).get("routes", 0))


func stuck_at(device: SimDevice, port_name: String, net: RouterNet) -> Dictionary:
	if _sheet_rings.is_empty():
		_sheet_rings = LabRings.find(self)
	var ring: Dictionary = LabRings.at(self, _sheet_rings, device, port_name, net)
	if not _holds_rings:
		_sheet_rings = {}
	return {} if ring.is_empty() else {"code": ring["code"], "device": ring["devices"][0], "values": LabRings.values(self, ring)}


## Which routers tell each other what. It goes by cables, lights and settings, and not by anything that somebody is lent.
func _the_map() -> Dictionary:
	if not _map.is_empty():
		return _map
	var found: Dictionary = LabOspf.find(self)
	if _holds_rings:
		_map = found
	return found


func learns(device: SimDevice) -> bool:
	return LabOspf.is_on(self, device.id)


func learned(device: SimDevice) -> Array[Dictionary]:
	return LabOspf.ways(self, _the_map(), device)


func barred_by(device: SimDevice, net_id: int, is_in: bool, what: String, returning: bool, source: int, dest: int, connection: Dictionary) -> Dictionary:
	if not lists.has(device.id):
		return {}
	return LabAcl.stops(self, device, net_id, "in" if is_in else "out", LabAcl.message(self, what, returning, source, dest, connection))


func is_translated(device: SimDevice, what: String, returning: bool, source: int, dest: int, connection: Dictionary) -> bool:
	return not lists.has(device.id) or LabAcl.is_changed(self, device, LabAcl.message(self, what, returning, source, dest, connection))


func why_unchanged(device_id: String) -> String:
	return "list" if has_device(device_id) and dev(device_id).nat and LabAcl.nat_list(self, device_id) != "" else ""


## A port of its own without its address, and without what came with that.
func bare(device_id: String, net_id: int) -> void:
	var net: RouterNet = net_of(dev(device_id), net_id)
	net.ip = -1
	net.mask = -1
	net.dhcp_on = false
	net.dhcp_first = -1
	net.dhcp_last = -1
	net.relay = -1
	net.leases.clear()
	_mark_lan_ports(dev(device_id))
	_settle()


## Its internet side has no address any more.
func set_internet_none(device_id: String) -> void:
	var device: SimDevice = dev(device_id)
	device.wan_mode = "none"
	IspLines._release(device)
	_settle()


## A way out that came with an address from the provider counts as 254, and gives way to any that somebody has typed in.
func default_distance(device: SimDevice) -> int:
	return LEASED_DEFAULT if device.wan_leased else super(device)


## While `on`, the rings are counted once, and so is who tells whom of the networks. Nobody may touch a cable or a setting meanwhile.
func hold_rings(on: bool) -> void:
	_holds_rings = on
	_sheet_rings = {}
	_map = {}


## Every line on the sheet comes with a second address, and it can be typed in before the cable is there.
func extra_for(_device_id: String) -> Dictionary:
	return {"state": "active", "ip": ""}


func is_held_apart(device: SimDevice, port_name: String, values: Dictionary) -> bool:
	if not device.bundles.has(port_name) or not LabBundle.differs(device, port_name):
		return false
	var group: int = int(device.bundles[port_name]["group"])
	values.merge({"shut_port": port_label(device, port_name), "group": group, "like": port_label(device, LabBundle.lowest(device, group))}, true)
	return true


func why_no_port_lists() -> Dictionary:
	return {}


func may_have_no_address(device: SimDevice) -> bool:
	return is_routed(device)


## A port of a big router that has no light takes its address with it, and so does a VLAN with no port that has one.
func is_up(device: SimDevice, net: RouterNet) -> bool:
	return not is_routed(device) or Routes._has_light(self, device, net)


func is_switch(device_id: String) -> bool:
	return super(device_id) or (has_device(device_id) and LabVlanIp.is_core(dev(device_id)))


## The address of a routed port is its network's, so it is not asked for twice.
func _answers_to(device: SimDevice, port_name: String, address: int) -> bool:
	return not is_routed(device) and super(device, port_name, address)


func set_port_vlan(port_id: String, trunk: bool, vlan: int, allowed: Array[int]) -> void:
	LabVlanIp.join(dev(device_of(port_id)), port_name_of(port_id))
	super(port_id, trunk, vlan, allowed)


func set_ports_vlan(device_id: String, names: Array, trunk: bool, vlan: int, allowed: Array[int]) -> void:
	for port_name: String in names:
		LabVlanIp.join(dev(device_id), port_name)
	super(device_id, names, trunk, vlan, allowed)


func needs_blue_cable() -> bool:
	return false


## A computer, a server, and the socket on the internet: from there it is somebody out in the world who asks.
func is_sender(device_id: String) -> bool:
	return device_kind(device_id) in ["pc", "server", "vm", "fibrebox"]


func _sent_by(from_device: String) -> String:
	return HOST_PREFIX + str(facts()["internet"]["visitor"]) if device_kind(from_device) == "fibrebox" else from_device


func ping(from_device: String, target: int) -> Dictionary:
	if _holds_rings:
		return super(_sent_by(from_device), target)
	hold_rings(true)
	var out: Dictionary = super(_sent_by(from_device), target)
	hold_rings(false)
	return out


func connect_port(from_device: String, target: int, port: int, proto: String = "tcp", page_of: String = "") -> Dictionary:
	if _holds_rings:
		return super(_sent_by(from_device), target, port, proto, page_of)
	hold_rings(true)
	var out: Dictionary = super(_sent_by(from_device), target, port, proto, page_of)
	hold_rings(false)
	return out


## The same question as the one that `result` came of, as it goes now. {} when whoever asked is gone.
func again(result: Dictionary) -> Dictionary:
	var from: String = result["from"]
	if not has_device(from) and hosting.machine(from) == null:
		return {}
	var to: String = str(result["name"]) if str(result.get("name", "")) != "" else str(result["target"])
	var address: int = Ip.parse(to)
	if result.has("proto"):
		return connect_port(from, address, int(result["port"]), result["proto"]) if address >= 0 else connect_name(from, to, int(result["port"]), result["proto"])
	return lookup(from, to) if result.has("lookup") else ping(from, address) if address >= 0 else ping_name(from, to)


## A name that could not be looked up has words of its own here. See LabNames.
func _finish(result: Dictionary, code: String, fail_device: String, fail_port: String, values: Dictionary, variant: String, is_ping: bool) -> Dictionary:
	super(result, code, fail_device, fail_port, values, variant, is_ping)
	if LabNames.CODES.has(code):
		LabNames.lead_on(self, result)
	return result


## A routed port has no socket on an internet side.
func has_port(port_id: String) -> bool:
	return super(port_id) and dev(device_of(port_id)).port_order.has(port_name_of(port_id))


## Its first port is a port like the others, and never has those that have no network.
func net_ports(device: SimDevice, net: RouterNet) -> PackedStringArray:
	if LabVlanIp.is_core(device):
		return LabVlanIp.ports_of(device, net)
	return PackedStringArray([device.port_order[0]]) if net.id == RouterNet.FIRST and is_routed(device) else super(device, net)


func check_name(device_id: String, called: String) -> Dictionary:
	if not has_device(device_id):
		return LabCommand.no(self, "LAB_UNKNOWN_DEVICE")
	if called.is_empty():
		return LabCommand.no(self, "LAB_NAME_EMPTY", {}, "name")
	if called.length() > most("name"):
		return LabCommand.no(self, "LAB_NAME_LONG", {"max": most("name")}, "name")
	if is_name_taken(called, device_id):
		return LabCommand.no(self, "LAB_NAME_TAKEN", {"name": called}, "name")
	return {"ok": true}


## The name on the sheet is also what a switch says at its prompt, with hyphens where there is a blank, when it is one a prompt can say.
func give_name(device_id: String, called: String) -> void:
	var device: SimDevice = dev(device_id)
	device.name = called
	if device.managed:
		var prompt: String = called.replace(" ", "-")
		device.called = prompt if Console.is_name(prompt) else ""


## None of the story's customers is anywhere.
func home_address(_customer: String) -> int:
	return -1


func how_site(_site: String) -> Dictionary:
	return {}


func after_command(_type: String) -> bool:
	return false


# ---------------------------------------------------------------------------
# Saving, in lab_sheet.gd. It is another kind of file than a playthrough.

func to_save() -> Dictionary:
	return LabSheet.to_plain(self)


func load_save(data: Dictionary) -> bool:
	return LabSheet.from_plain(self, data)
