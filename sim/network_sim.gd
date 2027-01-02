class_name NetworkSim
extends RefCounted
## The network in the garage: the PCs, the switches and the routers, the fibre box and
## the cables between them, the server with the machines on it, and beyond the fibre the ISP
## and a few hosts on the internet.
##
## No nodes, no rendering. It only changes through the methods that the commands in
## net/commands/ call, after the host has validated them.
##
## A ping, or a connection to a TCP or UDP port, is walked hop by hop, and the way back is
## checked too. The answer is the path taken and one result code. Nothing here is random
## except the reply times, which come from one seeded generator.

const DEVICES_PATH := "res://data/devices.json"
const BALANCE_PATH := "res://data/balance.json"
const RESULT_CODES_PATH := "res://data/result_codes.json"
const COMMAND_ERRORS_PATH := "res://data/command_errors.json"
const INTERNET_PATH := "res://data/internet.json"
const SITES_PATH := "res://data/sites.json"

const SAVE_VERSION := 11
## The place everything of chapter 1 stands in.
const GARAGE := "garage"
const PLAYER := "player"
const FIBRE := "fibre"
const FIBRE_PORT := "fibre/lan"
const ISP := "isp"
const ISP_PORT := "line"
const HOST_PREFIX := "net:"
const WAN := "wan"
const SENDER := "pc1"
const SERVER := "server"
const SERVER_PORT := "server/eth0"
const LAPTOP := "laptop"
## What a firewall opening or a forward can be for.
const PROTOS: PackedStringArray = ["tcp", "udp", "any"]
const ANY := "any"
const PORT_MAX := 65535
const VLAN_MAX := 4094
## Commands that leave everything as it was for what gets through where.
const ONLY_LOOKS: PackedStringArray = ["ping", "lookup", "connect", "reach_from_machine", "note_seen", "order_item", "order_fibre", "set_firm_name",
		"send_invoice", "cancel_stop", "close_chapter", "aim_dish"]
## Kinds that pass a packet on when it is not for themselves.
const ROUTING_KINDS: PackedStringArray = ["router", "nat_router", "isp"]

## Kinds with one port and an address of their own.
const HOST_KINDS: PackedStringArray = ["pc", "server", "card"]

const SimPort := preload("res://sim/sim_port.gd")
const SimDevice := preload("res://sim/sim_device.gd")

var jobs: Jobs
var firm: Firm
var hosting: Hosting

var _devices: Dictionary = {}  # id -> SimDevice, the things in the room
var _device_order: PackedStringArray = PackedStringArray()
var _outside: Dictionary = {}  # id -> SimDevice, the ISP and the hosts on the internet
var _names: Dictionary = {}  # host name -> address
var _cables: Dictionary = {}  # id -> {"id": int, "a": String, "b": String}
var _next_cable_id: int = 1
var _seed: int = 1
var _rng := RandomNumberGenerator.new()
var _lease_count: int = 0  # how many addresses the ISP has handed out
var _customer_ip: int = -1  # the last one, on a plan without a fixed address
var _models: Dictionary = {}
var _sites: Dictionary = {}  # data/sites.json: what is known of each place
## Who the command that is being carried out comes from, and where each person is. Between commands it is
## always the player, so `place` is where the player is.
var who: String = PLAYER
var people: Dictionary = {PLAYER: GARAGE}
var place: String:
	get:
		return str(people[who])
	set(value):
		people[who] = value
## The places on the map.
var known: Array[String] = [GARAGE]
var _apart: Dictionary = {}  # what Apart found the last time, or {} when something may have changed
var _night: Dictionary = {}  # what the night's work found the last time, or {} in the same way
var _all_lit: bool = false  # while asking what would be so if everything had power
var _tried_out: String = ""  # while Watch asks what would be so with this one's plug out, or with Watch.PLUG_IN what would be so with every plug in. PhoneWeek asks with its cable in the street cut
var _keeps_ways: bool = false  # see Wires.remember()
var _met_tags: bool = false  # whether the way that is followed right now has come to somebody who reads tags
var _ways: Dictionary = {}
var _ways_for: Array = []  # what they hold for: see Wires._laid_out()
var _rings: Dictionary = {}  # what Rings has counted, for as long as the same holds
## True while the two dishes hear each other. Whoever turns them says so, also when a save has been read. See AirLink.
var air_up: bool = false
var _links: CableLength.View = CableLength.View.NOW  # what a link that comes and goes is taken for
var _balance: Dictionary = {}
var _codes: Dictionary = {}
var _lookup_texts: Dictionary = {}
var _return_reasons: Dictionary = {}
var _hop_texts: Dictionary = {}
var _rule_texts: Dictionary = {}
var _connect_texts: Dictionary = {}
var _net_texts: Dictionary = {}
var _site_texts: Dictionary = {}
var _school_found: Dictionary = {}  # the same for the school, which only changes when somebody is there or a day has passed
## At the school, where the computers are off when nobody is there. See SchoolDay.
var _sleepers: bool = false
var _awake: String = ""  # a place whose computers are on although nobody of ours is there
var _here: Dictionary = {}  # who is there while a school day is worked out: asker -> the networks they can ask
var _site_found: Dictionary = {}  # what SiteCheck found the last time for each place, emptied in the same way
var _drawn: Dictionary = {}  # the drawing of each call that is over, and what it was made of: see ZebCall.kept_drawing()
var _error_texts: Dictionary = {}
var name_memory := NameMemory.new()  # how long others remember where a name leads: off until the day at Barometerboden


func _init(seed_value: int = 1) -> void:
	_seed = seed_value
	_rng.seed = seed_value
	_balance = OutWork.read_file(BALANCE_PATH)
	var results: Dictionary = OutWork.read_file(RESULT_CODES_PATH)
	_codes = results.get("codes", {}) as Dictionary
	_lookup_texts = results.get("lookup", {}) as Dictionary
	_return_reasons = results.get("return_reasons", {}) as Dictionary
	_hop_texts = results.get("hops", {}) as Dictionary
	_rule_texts = results.get("rules", {}) as Dictionary
	_connect_texts = results.get("connect", {}) as Dictionary
	_net_texts = results.get("nets", {}) as Dictionary
	_site_texts = results.get("sites", {}) as Dictionary
	_error_texts = OutWork.read_file(COMMAND_ERRORS_PATH)
	_sites = Sites.read_all()
	jobs = Jobs.new()
	firm = Firm.new()
	hosting = Hosting.new()
	_build_devices()
	IspLines._build_outside(self)


func _build_devices() -> void:
	_devices.clear()
	_device_order = PackedStringArray()
	var data: Dictionary = OutWork.read_file(DEVICES_PATH)
	_models = data.get("models", {}) as Dictionary
	for entry: Variant in data.get("devices", []) as Array:
		_add_device(entry as Dictionary, GARAGE)


## Put a device there from its lines in the data.
func _add_device(info: Dictionary, site: String) -> void:
	var device: SimDevice = _new_device(info, site)
	_devices[device.id] = device
	_device_order.append(device.id)


## Make a device from its lines in the data, the way it comes out of its box.
func _new_device(info: Dictionary, site: String) -> SimDevice:
	var device := SimDevice.new()
	device.id = str(info.get("id", ""))
	device.kind = str(info.get("kind", ""))
	device.site = site
	device.info = info
	var labels: Dictionary = info.get("labels", {}) as Dictionary
	var names: Array = info.get("ports", []) as Array
	if info.has("port_count"):
		names = []
		for number: int in int(info["port_count"]):
			names.append(str(number + 1))
	for port_name: Variant in names:
		var port := SimPort.new()
		port.name = str(port_name)
		port.label = str(labels.get(port.name, str(info.get("label_prefix", "")) + port.name))
		device.ports[port.name] = port
		device.port_order.append(port.name)
	device.dead = bool(info.get("dead", false))
	_factory(device)
	return device


## Put a device back the way it comes out of its box. Cables are not touched.
func _factory(device: SimDevice) -> void:
	var info: Dictionary = device.info
	device.name = str(info.get("name", device.id))
	device.present = bool(info.get("present", true))
	device.stored = false
	device.gateway = Ip.parse(str(info.get("gateway", "")))
	device.dns = Ip.parse(str(info.get("dns", "")))
	device.listens = info.get("listens", []) as Array
	device.lan_label = str(info.get("lan_label", ""))
	device.wan_mode = "none"
	device.wan_gateway = -1
	device.wan_leased = false
	device.wan_from = ""
	device.kept = {}
	device.extra_ip = -1
	device.nat = bool(info.get("nat", true))
	device.auto = bool(info.get("auto", false))
	device.patch = 0
	device.restart = false
	device.guard = {"on": false, "open": []}
	device.ill = false
	device.password = ""
	device.called = ""
	device.stp_off = []
	device.plugged = true
	device.locked = false
	device.console_to = ""
	device.secret = ""
	device.let_in = false
	device.rules = []
	device.next_rule_id = 1
	device.routes = []
	device.vlans = []
	device.nets = []
	_become(device, str(info.get("model", "")))
	var lan: Dictionary = info.get("lan", {}) as Dictionary
	for port_name: String in device.port_order:
		var port: SimPort = device.ports[port_name] as SimPort
		port.ip = Ip.parse(str(info.get("ip", "")))
		port.mask = Ip.parse(str(info.get("mask", "")))
		port.trunk = false
		port.vlan = 1
		port.allowed = []
		port.shut = false
	if device.kind == "nat_router":
		var first := RouterNet.new()
		first.name = str(lan.get("name", ""))
		first.ip = Ip.parse(str(lan.get("ip", "")))
		first.mask = Ip.parse(str(lan.get("mask", "")))
		if lan.has("dhcp"):
			first.dhcp_on = true
			first.dhcp_first = Ip.parse(str(lan["dhcp"]["first"]))
			first.dhcp_last = Ip.parse(str(lan["dhcp"]["last"]))
			for leased_id: String in (lan["dhcp"] as Dictionary).get("leases", {}):
				first.leases[leased_id] = Ip.parse(str(lan["dhcp"]["leases"][leased_id]))
			first.lend_for(int((lan["dhcp"] as Dictionary).get("minutes", 0)), now())
			for leased_id: String in (lan["dhcp"] as Dictionary).get("silent", {}):
				# So many minutes ago it was last heard of.
				first.renewed[leased_id] = now() - int(lan["dhcp"]["silent"][leased_id])
		device.nets.append(first)
		_mark_lan_ports(device)
	if info.has("wan"):
		var typed: Dictionary = info["wan"] as Dictionary
		device.wan_mode = "fixed"
		device.wan_gateway = Ip.parse(str(typed["gateway"]))
		(device.ports[WAN] as SimPort).ip = Ip.parse(str(typed["ip"]))
		(device.ports[WAN] as SimPort).mask = Ip.parse(str(typed["mask"]))


## The device is of this model from now on. What it is set to stays, and so do its cables.
func _become(device: SimDevice, model: String) -> void:
	var facts: Dictionary = _models.get(model, {}) as Dictionary
	device.model = model
	device.managed = bool(facts.get("managed", false))
	device.net_limit = int(facts.get("nets", 1))
	device.routes = device.routes.slice(0, int(facts.get("routes", 0)))
	if device.kind == "switch" and device.vlans.is_empty():
		device.vlans.append({"id": 1, "name": str(device.info.get("vlan_name", ""))})


## Write on each LAN port the address of the network that has it whole.
func _mark_lan_ports(device: SimDevice) -> void:
	for net: RouterNet in device.nets:
		if net.tag > 0:
			continue
		for port_name: String in net_ports(device, net):
			(device.ports[port_name] as SimPort).ip = net.ip
			(device.ports[port_name] as SimPort).mask = net.mask


# ---------------------------------------------------------------------------
# Reading

func has_device(device_id: String) -> bool:
	return _devices.has(device_id)


## True when the device stands in the room and is in use: delivered, unpacked and not
## put away.
func is_present(device_id: String) -> bool:
	if not _devices.has(device_id):
		return false
	var device: SimDevice = _devices[device_id] as SimDevice
	return device.present and not device.stored


## True for something of our own that has not been bought. It is in no state and in no save.
func is_not_ours_yet(device: SimDevice) -> bool:
	return (device.site == GARAGE or bool(device.info.get("unseen", false))) and not device.present and bool(device.info.get("visitor", false))


func is_stored(device_id: String) -> bool:
	return _devices.has(device_id) and (_devices[device_id] as SimDevice).stored


func device_kind(device_id: String) -> String:
	var device: SimDevice = _dev(device_id)
	return device.kind if device != null else ""


func device_name(device_id: String) -> String:
	var device: SimDevice = _dev(device_id)
	return device.name if device != null else SchoolDay.visitor_name(device_id)


## True for a computer that is off because nobody is there to use it.
func sleeps(device: SimDevice) -> bool:
	return _sleepers and device != null and bool(device.info.get("sleeps", false)) and _awake != device.site and not people.values().has(device.site)


## True for a port on a device that is in use. A device that is not in the room, or is
## put away, has no usable ports.
func has_port(port_id: String) -> bool:
	return _port(port_id) != null and is_present(device_of(port_id))


func port_in_use(port_id: String) -> bool:
	var port: SimPort = _port(port_id)
	return port != null and port.cable_id >= 0


## True when a cable is plugged into any port of the device.
func device_in_use(device_id: String) -> bool:
	if not _devices.has(device_id):
		return false
	var device: SimDevice = _devices[device_id] as SimDevice
	for port_name: String in device.port_order:
		if (device.ports[port_name] as SimPort).cable_id >= 0:
			return true
	return false


func has_cable(cable_id: int) -> bool:
	return _cables.has(cable_id)


func port_address(port_id: String) -> int:
	var port: SimPort = _port(port_id)
	return port.ip if port != null else -1


func port_mask(port_id: String) -> int:
	var port: SimPort = _port(port_id)
	return port.mask if port != null else -1


func gateway_of(device_id: String) -> int:
	return (_devices[device_id] as SimDevice).gateway if _devices.has(device_id) else -1


func dns_of(device_id: String) -> int:
	return (_devices[device_id] as SimDevice).dns if _devices.has(device_id) else -1


## True for a host that asks the network for its address.
func gets_address_itself(device_id: String) -> bool:
	return _devices.has(device_id) and (_devices[device_id] as SimDevice).auto


func wan_mode(device_id: String) -> String:
	return (_devices[device_id] as SimDevice).wan_mode if _devices.has(device_id) else ""


## One end of a cable, or "" for a cable that is not there.
func cable_end(cable_id: int) -> String:
	return str((_cables[cable_id] as Dictionary)["a"]) if _cables.has(cable_id) else ""


func device_of(port_id: String) -> String:
	return port_id.get_slice("/", 0)


func port_name_of(port_id: String) -> String:
	return port_id.get_slice("/", 1)


## The room device an order from the shop becomes, or "" for an order that is not known.
func device_for_order(order_id: int) -> String:
	var order: Dictionary = firm.order_info(order_id)
	if order.is_empty():
		return ""
	if order.has("site"):
		return str(order["device"]) if str(order["device"]) != "" else str(Sites.takes(self, str(order["site"]), str(order["item"])).get("device", ""))
	return str(firm.item_info(str(order["item"])).get("device", ""))


## The port at the other end of the cable in this port, or "".
func peer_of(port_id: String) -> String:
	var port: SimPort = _port(port_id)
	return other_end(port.cable_id, port_id) if port != null and port.cable_id >= 0 else ""


func other_end(cable_id: int, port_id: String) -> String:
	var cable: Dictionary = _cables[cable_id] as Dictionary
	return str(cable["b"]) if str(cable["a"]) == port_id else str(cable["a"])


## Everything a player's screen needs. Addresses are dotted text, "" when not set.
func get_state() -> Dictionary:
	var kept_ways: bool = Wires.remember(self, true)
	var ring_marks: Dictionary = Rings.marks(self)
	var devices: Dictionary = {}
	for device_id: String in _device_order:
		var device: SimDevice = _devices[device_id] as SimDevice
		if (Sites.is_by_phone(self, device.site) and device.site != firm.standard.at) or is_not_ours_yet(device):
			continue
		var ports: Dictionary = {}
		var is_on: bool = has_power(device_id)
		for port_name: String in device.port_order:
			var port: SimPort = device.ports[port_name] as SimPort
			# Most holes are empty, and there is nothing to follow from those. An antenna has light on the air side without a cable.
			var has_cable: bool = port.cable_id >= 0
			ports[port_name] = {
				"ip": Ip.to_text(port.ip),
				"mask": Ip.to_text(port.mask),
				"link": has_cable,
				"cable_id": port.cable_id,
				"peer": peer_of(device_id + "/" + port_name) if has_cable else "",
				"lit": (has_cable or device.kind == AirLink.KIND) and is_on and NightPower._is_lit(self, device_id + "/" + port_name),
			}
			if device.kind == "switch" and not device.locked:
				(ports[port_name] as Dictionary).merge(_port_vlans(port))
			if ring_marks.has(device_id + "/" + port_name):
				(ports[port_name] as Dictionary).merge(ring_marks[device_id + "/" + port_name] as Dictionary)
				if device.locked:
					(ports[port_name] as Dictionary).erase("held")  # its VLANs are nobody's business, but anybody sees the lamp
		var entry: Dictionary = {"kind": device.kind, "name": device.name, "site": device.site, "present": device.present, "powered": is_on, "ports": ports}
		if HOST_KINDS.has(device.kind):
			entry["gateway"] = Ip.to_text(device.gateway)
			entry["dns"] = Ip.to_text(device.dns)
			if device.auto:
				entry["auto"] = true
			if may_choose(device_id):
				entry.merge({"auto": device.auto, "chooses": true}, true)
			if device.kind == "server":
				entry.merge(hosting.snapshot(device_id))
		elif device.kind == "router":
			entry["stored"] = device.stored
		elif device.kind == "switch":
			entry["model"] = device.model
			entry["managed"] = device.managed
			if not device.locked:
				entry["vlans"] = device.vlans.duplicate(true)
			entry.merge(Console.entry(self, device))
		elif device.kind == "nat_router":
			var lan: RouterNet = device.nets[0]
			var wan: SimPort = device.ports[WAN] as SimPort
			entry["model"] = device.model
			entry["lan"] = {"ip": Ip.to_text(lan.ip), "mask": Ip.to_text(lan.mask)}
			entry["wan"] = {
				"mode": device.wan_mode, "ip": Ip.to_text(wan.ip), "mask": Ip.to_text(wan.mask),
				"gateway": Ip.to_text(device.wan_gateway),
				"extra_ip": Ip.to_text(device.extra_ip),
			}
			entry["wan_linked"] = IspLines._reaches_isp(self, device_id + "/" + WAN)
			entry["wan"]["up"] = wan.ip >= 0 and bool(entry["wan_linked"]) and has_power(device_id) and IspLines.has_light(self, device_id + "/" + WAN)
			if device.site != GARAGE:
				entry["dns"] = Ip.to_text(name_server_of(device))
				entry["wan"]["from"] = device.wan_from
				entry["wan"]["same_inside"] = not same_on_both_sides(device).is_empty()
				if not bool(entry["wan_linked"]) and wan.ip >= 0:
					entry["wan"]["up"] = Wires.segment(self, device, WAN).any(func(near: Dictionary) -> bool: return answers_at(near, device.wan_gateway) and CableLength.first_fault(self, near, CableLength.View.NOW).is_empty())
			entry["nat"] = device.nat
			entry["rules"] = device.rules.duplicate(true)
			entry["nets"] = _nets_snapshot(device)
			entry["dhcp"] = (entry["nets"][0]["dhcp"] as Dictionary).duplicate(true)
			entry["wide_open"] = _is_wide_open(device)
			if not device.routes.is_empty():
				entry["routes"] = Routes.snapshot(self, device)
			if device.info.has("wireless_name"):
				entry["wireless_name"] = str(device.info["wireless_name"])
		if device.site == MillWork.MILL:
			entry["dead"] = device.dead
		if firm.care.is_on():
			entry.merge(Care.device_entry(self, device))
		if device.kind == "nat_router" and Sites.has_button(self, device):
			entry["unsaved"] = Sites.is_unsaved(self, device)
			entry["started"] = {"day": device.started_day, "minutes": device.started_at}
		devices[device_id] = entry
	var cables: Array[Dictionary] = []
	var ids: Array = _cables.keys()
	ids.sort()
	for cable_id: Variant in ids:
		var its_site: String = site_of(device_of(str(_cables[cable_id]["a"])))
		if Sites.is_by_phone(self, its_site) and its_site != firm.standard.at:
			continue
		cables.append((_cables[cable_id] as Dictionary).duplicate())
		if is_wireless(str(cables[-1]["a"])):
			cables[-1]["wireless"] = true
		var metres: int = CableLength.length(self, int(cable_id))
		if metres > 0:
			cables[-1]["length"] = metres
	var firm_entry: Dictionary = firm.snapshot()
	firm_entry["lines"] = IspLines.snapshot(self)
	firm_entry["known"] = LastTry.known(self)
	for customer: String in firm.customers.ids():
		var home: String = Ip.to_text(home_address(customer))
		firm_entry["customers"][customer]["home"] = home
		firm_entry["customers"][customer]["only_from"] = home if _is_private(customer) else ""
	var on_map: Array = known.filter(func(site: String) -> bool: return not Sites.is_by_phone(self, site))
	for site: String in on_map:
		if not site in [GARAGE, Auction.SITE, SpringJob.SITE, Roofs.SITE, RaceDay.SITE]:
			(firm_entry.get_or_add(site, {}) as Dictionary).merge(how_site(site))
		if site == SchoolDay.SITE:
			(firm_entry[site] as Dictionary).merge(firm.school.snapshot())
			(firm_entry[site] as Dictionary).merge(SchoolWork.snapshot(self))
		if site == OutWork.CLINIC:
			(firm_entry[site] as Dictionary).merge(OutWork.facts(self))
		if site == OutWork.OFFICE:
			(firm_entry[site] as Dictionary).merge(OutWork.office_facts(self))
			firm_entry["walk_in"] = WalkIn.snapshot(self)
		if site == MillWork.MILL:
			(firm_entry[site] as Dictionary).merge(MillWork.facts(self))
			for order: Dictionary in firm_entry["orders"]:
				if MillStorm.is_dead(self, order):
					order["dead"] = true
				if firm.mill.is_billed(int(order["id"])):
					order["billed"] = true
	if firm.errands.is_on():
		firm_entry["errands"] = Errands.snapshot(self)
		firm_entry["staff"] = Staff.snapshot(self)
	if firm.care.is_on():
		firm_entry["care"] = Care.snapshot(self)
	if firm.zeb.is_on():
		firm_entry["zeb"] = Zeb.snapshot(self)
	if firm.auction.is_on():
		firm_entry["auction"] = Auction.snapshot(self)
	if firm.spring.is_on():
		firm_entry["spring"] = SpringJob.snapshot(self)
	if firm.standard.is_shown():
		firm_entry["standard"] = Standard.snapshot(self)
	if firm.roofs.is_on():
		firm_entry["roofs"] = Roofs.snapshot(self)
	if firm.race.is_on():
		firm_entry["race"] = RaceDay.snapshot(self)
	(firm_entry["net"] as Dictionary).merge(_how_apart())
	(firm_entry["night"] as Dictionary).merge(who_is_in())
	var where: Dictionary = {"at": place, "known": on_map}
	var beside: Dictionary = others()
	beside.erase(Zeb.WHO)
	if not beside.is_empty():
		where["people"] = beside
	Wires.remember(self, kept_ways)
	return {"devices": devices, "cables": cables, "jobs": jobs.snapshot(), "firm": firm_entry, "place": where}


## Where everybody but the player is: {person: place}.
func others() -> Dictionary:
	var out: Dictionary = people.duplicate()
	out.erase(PLAYER)
	return out


## Somebody who can send commands of their own from now on.
func add_person(person: String, at: String = GARAGE) -> void:
	people[person] = at


func remove_person(person: String) -> void:
	if person != PLAYER:
		people.erase(person)


## The address a customer tries from.
func home_address(customer: String) -> int:
	return ((_outside[str(firm.customers.of(customer)["home"])] as SimDevice).ports["eth0"] as SimPort).ip


## True for a customer whose machine nobody else may reach.
func _is_private(customer: String) -> bool:
	return firm.customers.info("only_from_home", customer) is bool


## A switch port's place among the VLANs, as plain values. "shut" is only there when it is.
func _port_vlans(port: SimPort) -> Dictionary:
	var out: Dictionary = {"mode": "trunk" if port.trunk else "access", "vlan": port.vlan, "allowed": port.allowed.duplicate()}
	if port.shut:
		out["shut"] = true
	return out


## A router's inside networks. "ports" are the LAN ports each one is on, and "near" is who
## it finds there without passing another router. That is how the cables go and what is set
## up, so it does not change when the power goes.
func _nets_snapshot(device: SimDevice) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for net: RouterNet in device.nets:
		var entry: Dictionary = net.to_dict()
		entry["called"] = net.called()
		var leases: Array[Dictionary] = []
		var leased: Array = net.leases.keys()
		leased.sort_custom(func(a: String, b: String) -> bool: return int(net.leases[a]) < int(net.leases[b]))
		for leased_id: String in leased:
			leases.append({"device": leased_id, "name": device_name(leased_id), "ip": Ip.to_text(int(net.leases[leased_id]))})
			if net.lease_minutes > 0:
				leases[-1].merge({"left": net.left(leased_id, now()), "silent": now() - int(net.renewed[leased_id])})
		entry["dhcp"]["leases"] = leases
		entry["ports"] = Array(net_ports(device, net))
		var near: Array[String] = []
		if device.present:
			for found: Dictionary in Wires.segment(self, device, "", net, false, true):
				if not near.has(str(found["device"])) and str(found["device"]) != device.id and Wires.hears_back(self, device, "", net, found, true):
					near.append(str(found["device"]))
		entry["near"] = near
		out.append(entry)
	return out


# ---------------------------------------------------------------------------
# Networks inside, and VLANs

## The PCs that belong to the firm itself.
func office_pcs() -> Array[SimDevice]:
	var out: Array[SimDevice] = []
	for device_id: String in _device_order:
		var device: SimDevice = _devices[device_id] as SimDevice
		if bool(device.info.get("office", false)) and is_present(device_id):
			out.append(device)
	return out


## What data/sites.json says of a place, or {}.
func site_info(site: String) -> Dictionary:
	return _sites.get(site, {}) as Dictionary


## True for a device's wireless side. What hangs on it has no cable that can be pulled.
func is_wireless(port_id: String) -> bool:
	var device: SimDevice = _dev(device_of(port_id))
	return device != null and str(device.info.get("wireless", "")) == port_name_of(port_id)


func site_of(device_id: String) -> String:
	var device: SimDevice = _dev(device_id)
	return device.site if device != null else ""


func dev(device_id: String) -> SimDevice:
	return _dev(device_id)


func port_at(port_id: String) -> SimPort:
	return _port(port_id)


func port_label(device: SimDevice, port_name: String) -> String:
	return (device.ports[port_name] as SimPort).label


## Whether a port is held back because it is set otherwise than those it is to count as one with. That is only so on a sheet in network mode. When it is, the
## names for the words are put in `values`.
func is_held_apart(_device: SimDevice, _port_name: String, _values: Dictionary) -> bool:
	return false


## The router's inside network with this id, or null.
func net_of(device: SimDevice, net_id: int) -> RouterNet:
	for net: RouterNet in device.nets:
		if net.id == net_id:
			return net
	return null


## The LAN ports a network is on. The first one has all that no other has taken whole.
func net_ports(device: SimDevice, net: RouterNet) -> PackedStringArray:
	if net.id != RouterNet.FIRST:
		return PackedStringArray([net.port])
	var out: PackedStringArray = PackedStringArray()
	for port_name: String in device.port_order:
		if port_name != WAN and not device.nets.any(func(other: RouterNet) -> bool: return other.port == port_name and other.tag == 0):
			out.append(port_name)
	return out


## True when the one an entry from Wires.segment() leads to answers to the address there.
func answers_at(entry: Dictionary, address: int) -> bool:
	var device: SimDevice = _dev(str(entry["device"]))
	if int(entry["net"]) > 0:
		return net_of(device, int(entry["net"])).ip == address
	return _answers_to(device, str(entry["port"]), address)


# What the sheet in network mode answers in its own way: see LabSim. Here it is as it is in the story.

## The line that comes out of this fibre box, as IspLines knows it: every place has one.
func line_of(box: SimDevice) -> String:
	return box.site


## True for a server with a page of its own, that machines can be put on.
func is_server(device_id: String) -> bool:
	return Hosting.NICS.has(device_id)


func nics_of(device_id: String) -> Array:
	return Hosting.NICS.get(device_id, []) as Array


## Whether this router listens to what others tell it of their networks, and what they have told it, as in Routes.ways(). In the story nobody does.
func learns(_device: SimDevice) -> bool:
	return false


func learned(_device: SimDevice) -> Array[Dictionary]:
	return []


## What the way out to the internet counts as, beside the routes that somebody has typed in. See Routes.
func default_distance(_device: SimDevice) -> int:
	return Routes.LEAST


## How many routes a router of this model holds.
func routes_for(model: String) -> int:
	return Routes.room_for(model)


## Whether anybody can say which ports get from one of a router's networks to another. {} when they can, or else why not.
func why_no_port_lists() -> Dictionary:
	return {} if firm.care.is_on() else Care.not_yet(self)


## True for whatever somebody can sit at and send something from.
func is_sender(device_id: String) -> bool:
	return device_kind(device_id) == "pc"


## True when something more than usual answers on this port of a device.
func answers_more(_device: SimDevice, _proto: String, _port: int) -> bool:
	return false


func is_name_server(device: SimDevice) -> bool:
	return device.kind == "nethost" and device.role == "dns"


## What a name server says that a name stands for, or -1.
func address_at(_server: SimDevice, host_name: String) -> int:
	return IspLines._address_of_name(self, host_name)


## True when the one address the ISP gives on this line is taken by somebody else.
func is_line_taken(device: SimDevice, line: String) -> bool:
	return IspLines.is_taken(self, device, line)


## What keeps this side of a device from reaching anybody by cable, however it is all set: {"code", "device", "values"}, or {}.
func stuck_at(_device: SimDevice, _port_name: String, _net: RouterNet) -> Dictionary:
	return {}


## Which of the words for "nobody gave it an address" fit. See Walk._why_no_lease().
func why_no_lease(device: SimDevice, port: SimPort, values: Dictionary) -> String:
	return Walk._why_no_lease(self, device, port, values)


## True when this one was given no address, took one by itself, and gets nowhere near the target with that.
func is_by_itself(_device: SimDevice, _target: int) -> bool:
	return false


## The variant of NO_RETURN_ROUTE when it is the one that was to answer that could not, for this reason. In the story there is none.
func lost_answer(_code: String, _variant: String) -> String:
	return ""


## What there is to say of an address that no router passes on: {"code", "variant"}, or {} for all others.
func never_passed_on(_device: SimDevice, _port: SimPort, _target: int) -> Dictionary:
	return {}


## What keeps this out where it comes in to one of a router's networks, or where it goes out there: {"variant", "values"}, or {}. In the story nothing does.
func barred_by(_device: SimDevice, _net_id: int, _is_in: bool, _what: String, _returning: bool, _source: int, _dest: int, _connection: Dictionary) -> Dictionary:
	return {}


## Whether a router that changes addresses changes this one. In the story it changes all of them.
func is_translated(_device: SimDevice, _what: String, _returning: bool, _source: int, _dest: int, _connection: Dictionary) -> bool:
	return true


## Which words tell why a router that has this id left an address as it was. "" is that it changes none at all.
func why_unchanged(_device_id: String) -> String:
	return ""


## Whether a network of a router is there at all. In the story it is as soon as it has an address.
func is_up(_device: SimDevice, _net: RouterNet) -> bool:
	return true


## True for everything whose ports can be put in VLANs.
func is_switch(device_id: String) -> bool:
	return device_kind(device_id) == "switch"


## True for a router whose ports can be without an address.
func may_have_no_address(_device: SimDevice) -> bool:
	return false


## Whether a switch that is typed to has to have its cable in a computer first.
func needs_blue_cable() -> bool:
	return true


func check_name(device_id: String, name: String) -> Dictionary:
	var managed: Dictionary = check_managed(device_id)
	if not bool(managed["ok"]):
		return managed
	if not Console.is_name(name):
		return NetCommand.refuse("BAD_NAME", error_text("BAD_PROMPT_NAME", {"max": Console.LONGEST}), "name")
	return NetCommand.accept()


func give_name(device_id: String, name: String) -> void:
	dev(device_id).called = name


## The networks a router has an address on. One that nobody has given any is on none.
func set_nets(device: SimDevice) -> Array[RouterNet]:
	return device.nets.filter(func(net: RouterNet) -> bool: return net.ip >= 0)


func has_vlan(device_id: String, vlan: int) -> bool:
	return (_devices[device_id] as SimDevice).knows(vlan)


func _net_values() -> Dictionary:
	return _balance.get("networks", {}) as Dictionary


## The inside network that shares addresses with this one, or null.
func net_overlapping(device_id: String, ip: int, mask: int) -> RouterNet:
	for net: RouterNet in (_devices[device_id] as SimDevice).nets:
		if Ip.overlaps(ip, mask, net.ip, net.mask):
			return net
	return null


func net_info(device_id: String, net_id: int) -> Dictionary:
	return net_of(_devices[device_id] as SimDevice, net_id).to_dict()


func has_net(device_id: String, net_id: int) -> bool:
	return net_of(_devices[device_id] as SimDevice, net_id) != null


# Changing these. Only commands call them, after validation.

func set_vlan(device_id: String, vlan: int, name: String) -> void:
	var device: SimDevice = _devices[device_id] as SimDevice
	for known: Dictionary in device.vlans:
		if int(known["id"]) == vlan:
			known["name"] = name
			return
	device.vlans.append({"id": vlan, "name": name})
	device.vlans.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	_settle()


## The VLAN goes. On a switch with a page the ports that were in it go back to VLAN 1. On one that is typed to they stay in it, and nothing gets
## through them until it is there again.
func remove_vlan(device_id: String, vlan: int) -> void:
	var device: SimDevice = _devices[device_id] as SimDevice
	device.vlans = device.vlans.filter(func(known: Dictionary) -> bool: return int(known["id"]) != vlan)
	for port_name: String in device.port_order:
		if Console.is_typed(self, device):
			break
		var port: SimPort = device.ports[port_name] as SimPort
		port.allowed.erase(vlan)
		if port.vlan == vlan:
			port.vlan = 1
			port.allowed.erase(1)
	_settle()


func set_port_vlan(port_id: String, trunk: bool, vlan: int, allowed: Array[int]) -> void:
	var port: SimPort = _port(port_id)
	port.trunk = trunk
	port.vlan = vlan
	port.allowed.assign(allowed if trunk else [])
	_settle()


## The same for several ports of one switch at once.
func set_ports_vlan(device_id: String, names: Array, trunk: bool, vlan: int, allowed: Array[int]) -> void:
	for port_name: String in names:
		var port: SimPort = _port(device_id + "/" + port_name)
		port.trunk = trunk
		port.vlan = vlan
		port.allowed.assign(allowed if trunk else [])
	_settle()


## Shut these ports of a switch down, or turn them on again.
func shut_ports(device_id: String, names: Array, shut: bool) -> void:
	for port_name: String in names:
		_port(device_id + "/" + port_name).shut = shut
	_settle()


## Returns the network's id. A new one may reach every other, and every other may reach it.
func set_net(device_id: String, net_id: int, wanted: Dictionary) -> int:
	var device: SimDevice = _devices[device_id] as SimDevice
	var net: RouterNet = net_of(device, net_id)
	if net == null:
		net = RouterNet.new()
		for other: RouterNet in device.nets:
			net.id = maxi(net.id, other.id + 1)
		for other: RouterNet in device.nets:
			net.reach.append(other.id)
			other.reach.append(net.id)
		device.nets.append(net)
	net.name = str(wanted["name"])
	net.port = str(wanted["port"])
	net.tag = int(wanted["tag"])
	net.ip = Ip.parse(str(wanted["ip"]))
	net.mask = Ip.parse(str(wanted["mask"]))
	var dhcp: Dictionary = wanted["dhcp"] as Dictionary
	net.dhcp_on = bool(dhcp["on"])
	net.dhcp_first = Ip.parse(str(dhcp["first"]))
	net.dhcp_last = Ip.parse(str(dhcp["last"]))
	Leases.set_time(self, device, net, int(dhcp.get("minutes", 0)))
	_mark_lan_ports(device)
	_settle()
	return net.id


func remove_net(device_id: String, net_id: int) -> void:
	var device: SimDevice = _devices[device_id] as SimDevice
	device.nets.erase(net_of(device, net_id))
	for other: RouterNet in device.nets:
		other.reach.erase(net_id)
		other.only.erase(net_id)
	_mark_lan_ports(device)
	_settle()


func set_reach(device_id: String, from_id: int, to_id: int, on: bool) -> void:
	var net: RouterNet = net_of(_devices[device_id] as SimDevice, from_id)
	net.reach.erase(to_id)
	net.only.erase(to_id)  # everything or nothing, and no longer some ports
	if on:
		net.reach.append(to_id)
		net.reach.sort()


# What Apart asks. None of these changes anything.

## How something this device sends gets to an address: {"way": "switch"} or {"way": "router",
## "from_net", "to_net"}. {} when it does not, or when it comes to somebody else than `who`.
## The two names are "" when the router passed it on inside one network.
func gets_to(from_device: String, address: int, who: String = "") -> Dictionary:
	var own: int = (_dev(from_device).ports[own_port(_dev(from_device))] as SimPort).ip
	if own < 0 or address < 0 or not has_power(from_device):
		return {}
	var started: Array[String] = []
	var walked: Dictionary = _walk(from_device, own, address, "connection", false, [], started)
	if str(walked["code"]) != "OK" or (not who.is_empty() and str(walked["end_device"]) != who):
		return {}
	var out: Dictionary = {"way": "router" if int(walked["routers"]) > 0 else "switch", "from_net": "", "to_net": ""}
	if not started.is_empty():
		var passed: PackedStringArray = started[-1].split(" ")
		out["from_net"] = net_of(_dev(passed[0]), passed[1].to_int()).called()
		out["to_net"] = net_of(_dev(passed[0]), passed[2].to_int()).called()
	return out


func opens_server_page(host: String = SERVER) -> bool:
	return is_present(host) and str(connect_port(SENDER, server_address(host), hosting.service_port("page"), "tcp", host)["code"]) == "OK"


## The port a device sends from: the only one a PC has. The second server has two, and its page is on one of them.
func own_port(device: SimDevice) -> String:
	return str(hosting.second["page_port"]) if device.id == Hosting.SECOND else device.port_order[0]


## The server this machine is on, or "" when it is no machine.
func host_of(machine_id: String) -> String:
	var machine: SimDevice = hosting.machine(machine_id)
	return Hosting.host_of(machine) if machine != null else ""


## The address of a server's own page, or -1.
func server_address(host: String = SERVER) -> int:
	return port_address(host + "/" + own_port(_dev(host)))


## True when a ping from here would get to the ISP and back.
func is_online(from_device: String) -> bool:
	var line: SimPort = (_outside[ISP] as SimDevice).ports[ISP_PORT] as SimPort
	var result: Dictionary = _blank_result(from_device, "")
	return str(_exchange(result, _start_values(from_device, ""), from_device, line.ip, "ping", "reply")["code"]) == "OK"


## What Apart says, worked out anew only when something may have changed. While the power is
## out it says nothing: what does not get through then proves nothing.
func _how_apart() -> Dictionary:
	if firm.night_call.is_on():
		return Apart.blank()
	if _apart.is_empty():
		_apart = Kept.locked(Apart.judge(self) if firm.net.is_known() else Apart.blank())
	return _apart


## What SiteCheck says of a customer's place, and OutWork of our own premises, worked out anew only when something may have changed. Everybody
## who asks gets the same one: see Kept.
func how_site(site: String) -> Dictionary:
	if site == SchoolDay.SITE:
		if _school_found.is_empty():
			_school_found = Kept.locked(SchoolDay.judge(self))
		return _school_found
	if not _site_found.has(site):
		var kept_ways: bool = Wires.remember(self, true)
		_site_found[site] = Kept.locked(SiteCheck.judge(self, site) if site_info(site).has("needs") else OutWork.judge_office(self))
		Wires.remember(self, kept_ways)
	return _site_found[site]


## True when the switch and the router that can keep two networks apart are in use. Without
## them the step is never done, whatever trick with addresses hides one from the other.
func has_net_boxes() -> bool:
	var able: Dictionary = {}
	for device_id: String in _device_order:
		var device: SimDevice = _devices[device_id] as SimDevice
		if device.site != GARAGE:
			continue
		able[device.kind] = bool(able.get(device.kind, false)) or device.managed or device.net_limit > 1
	return bool(able.get("switch", false)) and bool(able.get("nat_router", false))


## The host calls this after every command. Returns true when this was what ended the step
## of keeping the customers' machines away from the firm's own.
func after_command(type: String) -> bool:
	if Leases.tend(self):
		_settle()
	if not ONLY_LOOKS.has(type):
		_apart = {}
		_night = {}
		_site_found = {}
		SchoolDay.after(self, type)
		if firm.errands.is_on():
			Errands.look(self)
		if firm.care.is_on():
			Care.look(self)
		if March.is_on(firm):
			March.look(self)
		ThirdMonth.look(self)
		finish_stop()
		NightPower.note_who_is_in(self)
	# The Saturday follows from what is ordered, and that only looks.
	if firm.roofs.is_on() and (type == "order_item" or not ONLY_LOOKS.has(type)):
		Roofs.look(self)
	if firm.race.is_on() and not ONLY_LOOKS.has(type):
		RaceDay.look(self)
	# Also after what only looks: time has passed.
	if NightGuest.is_on(firm):
		NightGuest.after(self, type)
	if ShopDay.is_today(firm):
		ShopClock.after(self)
	if not firm.net.is_known() or firm.net.state == NetStep.DONE or not has_net_boxes():
		return false
	var found: Dictionary = _how_apart()
	if firm.net.state == NetStep.FITTED and not ONLY_LOOKS.has(type):
		firm.note_cut_off((found["cut_off"] as Array).map(func(line: Dictionary) -> String: return str(line["customer"])))
	if not bool(found["apart"]):
		return false
	firm.note_apart()
	return true


## True when a rule lets anyone reach every port of a machine.
func _is_wide_open(device: SimDevice) -> bool:
	for place: int in device.rules.size():
		var rule: Dictionary = device.rules[place]
		if int(rule["outside"]) == 2 and device.extra_ip < 0:
			continue
		if str(rule["action"]) == FirewallRule.ALLOW and int(rule["port"]) == 0 and str(rule["from"]) == ANY \
				and FirewallRule.hidden_by(device.rules, place).is_empty():
			return true
	return false


## A sentence for a refused command, from data/command_errors.json.
func error_text(key: String, values: Dictionary = {}) -> String:
	return DeviceNames.fill(str(_error_texts.get(key, key)), values)


## Whether the provider has given the place this router stands in a second address. See Firm.extra_at().
func extra_for(device_id: String) -> Dictionary:
	return firm.extra_at(site_of(device_id))


func extra_ip(device_id: String) -> int:
	return (_devices[device_id] as SimDevice).extra_ip if _devices.has(device_id) else -1


## True when this port of the device answers to the address.
func _answers_to(device: SimDevice, port_name: String, address: int) -> bool:
	var own: int = (device.ports[port_name] as SimPort).ip
	return own == address or (port_name == WAN and own >= 0 and device.extra_ip >= 0 and device.extra_ip == address)


## Where in the router's list the rule with this id stands, from 0, or -1.
func rule_place(device_id: String, rule_id: int) -> int:
	var rules: Array[Dictionary] = (_devices[device_id] as SimDevice).rules
	for place: int in rules.size():
		if int(rules[place]["id"]) == rule_id:
			return place
	return -1


func rule_count(device_id: String) -> int:
	return (_devices[device_id] as SimDevice).rules.size()


# ---------------------------------------------------------------------------
# Changing. Only commands call these, after validation.

func connect_cable(port_a: String, port_b: String) -> int:
	var cable_id: int = _join(port_a, port_b)
	_settle()
	return cable_id


func _join(port_a: String, port_b: String) -> int:
	var cable_id: int = _next_cable_id
	_next_cable_id += 1
	_cables[cable_id] = {"id": cable_id, "a": port_a, "b": port_b}
	_port(port_a).cable_id = cable_id
	_port(port_b).cable_id = cable_id
	return cable_id


func disconnect_cable(cable_id: int) -> void:
	var cable: Dictionary = _cables[cable_id] as Dictionary
	_port(str(cable["a"])).cable_id = -1
	_port(str(cable["b"])).cable_id = -1
	_cables.erase(cable_id)
	_settle()


func set_pc_address(device_id: String, ip: int, mask: int, gateway: int, dns: int = -1) -> void:
	var device: SimDevice = _devices[device_id] as SimDevice
	var port: SimPort = device.ports[own_port(device)] as SimPort
	if device.auto:
		device.auto = false
		_lease_from(null, device_id)
	port.ip = ip
	port.mask = mask
	device.gateway = gateway
	device.dns = dns
	_settle()


## Let a host that may choose ask the network for its address again.
func set_pc_auto(device_id: String) -> void:
	(_devices[device_id] as SimDevice).auto = true
	firm.school.gave_up.erase(device_id)
	_settle()


## A device that gets its address from the network asks once more, now.
func renew_address(device_id: String) -> void:
	firm.school.gave_up.erase(device_id)
	_settle()


## True for a host whose address can be typed in or asked for, whichever the player likes.
func may_choose(device_id: String) -> bool:
	return _devices.has(device_id) and bool((_devices[device_id] as SimDevice).info.get("chooses", false))


func set_router_port(port_id: String, ip: int, mask: int) -> void:
	var port: SimPort = _port(port_id)
	port.ip = ip
	port.mask = mask


## The router's address on its first inside network.
## True when it stopped handing out addresses by that, because its range is in another network now.
func set_router_lan(device_id: String, ip: int, mask: int) -> bool:
	var device: SimDevice = _devices[device_id] as SimDevice
	var net: RouterNet = device.nets[0]
	var hands_out: bool = net.dhcp_on
	net.ip = ip
	net.mask = mask
	if net.dhcp_on and not str(check_range(ip, mask, net.dhcp_first, net.dhcp_last)["code"]).is_empty():
		net.dhcp_on = false
	var stopped: bool = hands_out and not net.dhcp_on
	_mark_lan_ports(device)
	_settle()
	return stopped


## Type the internet side in by hand.
func set_internet_fixed(device_id: String, ip: int, mask: int, gateway: int) -> void:
	var device: SimDevice = _devices[device_id] as SimDevice
	var wan: SimPort = device.ports[WAN] as SimPort
	device.wan_mode = "fixed"
	device.wan_leased = false
	wan.ip = ip
	wan.mask = mask
	device.wan_gateway = gateway
	_settle()


## Let the ISP hand out the internet side's address. Asking again gives up the address
## it had, and on a plan without a fixed address the next one is another.
func set_internet_auto(device_id: String) -> void:
	var device: SimDevice = _devices[device_id] as SimDevice
	device.wan_mode = "auto"
	IspLines._release(device)
	_settle()


## The second address on the internet side, or -1 to take it away.
func set_extra_address(device_id: String, ip: int) -> void:
	(_devices[device_id] as SimDevice).extra_ip = ip


func set_nat(device_id: String, on: bool) -> void:
	(_devices[device_id] as SimDevice).nat = on


## Let the router hand out addresses on one of its networks, or stop it. Stopping keeps the range.
## `minutes` is how long each is lent for, 0 for no time, or -1 to leave that as it is.
func set_dhcp(device_id: String, net_id: int, on: bool, first: int, last: int, minutes: int = -1) -> void:
	var net: RouterNet = net_of(_devices[device_id] as SimDevice, net_id)
	net.dhcp_on = on
	if on:
		net.dhcp_first = first
		net.dhcp_last = last
		if minutes >= 0:
			Leases.set_time(self, _devices[device_id] as SimDevice, net, minutes)
	_settle()


## Take back an address that is lent out. Somebody who waits for one can have it at once.
func free_lease(device_id: String, net_id: int, holder: String) -> void:
	net_of(_devices[device_id] as SimDevice, net_id).give_back(holder)
	_settle()


## Returns {"rule_id"}, with "text" when a rule above it decides everything it could.
func add_rule(device_id: String, rule: Dictionary) -> Dictionary:
	var device: SimDevice = _devices[device_id] as SimDevice
	var rule_id: int = device.next_rule_id
	device.next_rule_id += 1
	var before: Array[int] = _hidden_rules(device)
	device.rules.append(_kept_rule(rule_id, rule))
	var out: Dictionary = _never_reached(device, rule_id, before)
	out["rule_id"] = rule_id
	return out


func change_rule(device_id: String, rule_id: int, rule: Dictionary) -> Dictionary:
	var device: SimDevice = _devices[device_id] as SimDevice
	var before: Array[int] = _hidden_rules(device)
	device.rules[rule_place(device_id, rule_id)] = _kept_rule(rule_id, rule)
	return _never_reached(device, rule_id, before)


func move_rule(device_id: String, rule_id: int, step: int) -> Dictionary:
	var device: SimDevice = _devices[device_id] as SimDevice
	var before: Array[int] = _hidden_rules(device)
	var place: int = rule_place(device_id, rule_id)
	var moved: Dictionary = device.rules[place]
	device.rules[place] = device.rules[place + step]
	device.rules[place + step] = moved
	return _never_reached(device, rule_id, before)


func remove_rule(device_id: String, rule_id: int) -> void:
	(_devices[device_id] as SimDevice).rules.remove_at(rule_place(device_id, rule_id))


func _kept_rule(rule_id: int, rule: Dictionary) -> Dictionary:
	var kept: Dictionary = {"id": rule_id}
	kept.merge(rule)
	return kept


## The ids of the rules that something above them keeps from ever deciding.
func _hidden_rules(device: SimDevice) -> Array[int]:
	var out: Array[int] = []
	for place: int in device.rules.size():
		if not FirewallRule.hidden_by(device.rules, place).is_empty():
			out.append(int(device.rules[place]["id"]))
	return out


## {"text"} about the rule that was just touched when it is never reached, otherwise about
## the first one that was reached `before` and no longer is. {} when there is none.
func _never_reached(device: SimDevice, rule_id: int, before: Array[int]) -> Dictionary:
	var hidden: Array[int] = _hidden_rules(device)
	var about: int = rule_id if hidden.has(rule_id) else -1
	for other: int in hidden:
		if about < 0 and not before.has(other):
			about = other
	if about < 0:
		return {}
	var place: int = rule_place(device.id, about)
	var above: Dictionary = FirewallRule.hidden_by(device.rules, place)
	var blocks: bool = str(above["action"]) == FirewallRule.BLOCK and str(device.rules[place]["action"]) == FirewallRule.ALLOW
	return {"text": error_text("RULE_NEVER_REACHED_BLOCK" if blocks else "RULE_NEVER_REACHED",
			{"no": place + 1, "above_no": device.rules.find(above) + 1, "rule": TraceWords._rule_text(self, device, device.rules[place]), "above": TraceWords._rule_text(self, device, above)})}


func level_server() -> void:
	hosting.level = true


func set_power(on: bool, device_id: String = SERVER) -> void:
	if device_id == Hosting.SECOND:
		hosting.second["power"] = on
	else:
		hosting.power = on
	_settle()


## The second server's page moves to this port, with the address it gets there. The other port has none.
func set_page_port(port_name: String, _device_id: String = Hosting.SECOND) -> void:
	var server: SimDevice = _dev(Hosting.SECOND)
	for other: String in server.port_order:
		(server.ports[other] as SimPort).ip = -1
		(server.ports[other] as SimPort).mask = -1
	hosting.second["page_port"] = port_name


## Put parts in the server or move it to the wall. Everything on it is off meanwhile and
## comes back as it was. Returns what happened, one {"type", ...} for each.
func run_stop(what: Array, when: String, told: bool) -> Array[Dictionary]:
	if str(firm.upkeep.stop.get("hands", "")) != Upkeep.STARTED:
		_carry_out(what)
	return _stop_is_over(what, when, told)


## The player does it. Tonight means staying until 23:00, when the customers are off.
func open_stop(what: Array, when: String, told: bool) -> void:
	if when == Upkeep.TONIGHT:
		firm.clock = maxi(firm.clock, firm.night())
	firm.upkeep.stop = {"what": what.duplicate(), "when": when, "told": told, "hands": Upkeep.OPEN, "port": peer_of(SERVER_PORT)}


func do_stop() -> void:
	_carry_out(firm.upkeep.stop["what"] as Array)
	firm.upkeep.stop["hands"] = Upkeep.IN


## A stop done by hand is over when the server runs and hangs in the network again. At night the
## rest of it, the copying and what the customers noticed, belongs to the end of the day.
func finish_stop() -> void:
	var stop: Dictionary = firm.upkeep.stop
	if str(stop.get("hands", "")) != Upkeep.IN or not hosting.power or not _is_back_in(str(stop["port"])):
		return
	if str(stop["when"]) == Upkeep.TONIGHT:
		stop["hands"] = Upkeep.STARTED
		return
	_stop_is_over(stop["what"] as Array, Upkeep.NOW, bool(stop["told"]))
	firm.upkeep.stops[-1]["by_hand"] = true


## In the port it had, in another one of the same network there, or anywhere the customers get in.
func _is_back_in(port_id: String) -> bool:
	var peer: String = peer_of(SERVER_PORT)
	if port_id.is_empty() or peer == port_id:
		return true
	var was: SimPort = _port(port_id)
	var now: SimPort = _port(peer)
	if was != null and now != null and device_of(peer) == device_of(port_id) and now.vlan == was.vlan and now.trunk == was.trunk:
		return true
	var there: Array = firm.customers.ids().filter(func(customer: String) -> bool: return firm.customers.has_come_to("reached", customer))
	return now != null and not there.is_empty() and there.all(func(customer: String) -> bool:
		return firm.customers.doors(customer).all(func(door: Dictionary) -> bool:
			return str(Tries._from_home(self, customer, door, firm.customers.size_of(customer, false))["code"]) == "OK"))


func _carry_out(what: Array) -> void:
	for item: Variant in what:
		if str(item) == Upkeep.MOVE:
			hosting.place = Hosting.ON_SHELF
			firm.upkeep.come_to("done", firm.day)
		elif str(item) == NetStep.STOP:
			_swap_boxes()
		else:
			hosting.fit(str(item))
			firm.mark_placed(firm.owned_order(str(firm.item_info(str(item))["group"])))


func _stop_is_over(what: Array, when: String, told: bool) -> Array[Dictionary]:
	var done: Dictionary = firm.note_stop(what, when, told)
	var out: Array[Dictionary] = [{"type": "stop_done", "day": firm.day, "what": what.duplicate(), "when": when, "told": told, "minutes": done["minutes"],
			"planned": done["planned"], "took": done["took"], "back_at": done["back_at"], "late_told": done["late_told"]}]
	for customer: String in done["minded"]:
		out.append({"type": "minded", "day": firm.day, "customer": customer, "when": when})
	return out


## The new switch and the new router take the places of the old ones, with every cable in the
## port it had and every setting read over.
func _swap_boxes() -> void:
	for item_id: String in firm.net_items():
		var order_id: int = firm.owned_order(str(firm.item_info(item_id)["group"]))
		var device: SimDevice = _devices[str(firm.item_info(item_id)["device"])] as SimDevice
		_become(device, str(firm.item_info(item_id)["model"]))
		device.present = true
		device.name = str(firm.order_info(order_id)["name"])
		firm.mark_placed(order_id)
	firm.net.come_to(NetStep.FITTED, firm.day)
	_settle()


## True when a better device stands where this item would: it has made way, or came too late.
func is_replaced(item_id: String) -> bool:
	var item: Dictionary = firm.item_info(item_id)
	var device: SimDevice = _devices.get(str(item.get("device", "")), null) as SimDevice
	return device != null and item.has("model") and device.model != str(item["model"]) and device.model != str(device.info.get("model", ""))


## Returns the new machine's id. It is off until it is started.
func create_machine(name: String, memory: int, disk: int, system: String, ip: int, mask: int, gateway: int,
		customer: String = "", vlan: int = 0, host: String = SERVER, nic: String = Hosting.PORT) -> String:
	var made: SimDevice = hosting.add(name, memory, disk, system, host, nic)
	made.vlan = vlan
	_give_to(made, customer)
	_address_machine(made, ip, mask, gateway)
	return made.id


## With `customer` "" it stays with whoever has it, with `vlan` -1 the tag stays, and with `nic` "" it hangs where it did.
func set_machine(machine_id: String, memory: int, disk: int, ip: int, mask: int, gateway: int, customer: String = "", vlan: int = -1, nic: String = "") -> void:
	var device: SimDevice = hosting.machine(machine_id)
	if nic != "":
		hosting.set_nic(machine_id, nic)
	if vlan >= 0:
		device.vlan = vlan
	device.memory = memory
	device.disk = disk
	if not customer.is_empty():
		_give_to(device, customer)
	_address_machine(device, ip, mask, gateway)


## The machine is for this customer from now on. Micke puts his forum on it himself when he
## gets in. The others have what they need on it from the start.
func _give_to(device: SimDevice, customer: String) -> void:
	if customer == device.customer:
		return
	device.customer = customer
	device.web = false
	if customer != Customers.MICKE:
		for door: Dictionary in firm.customers.doors(customer):
			if str(door["proto"]) == "tcp" and int(door["inside"]) == hosting.service_port("web"):
				device.web = true


func _address_machine(device: SimDevice, ip: int, mask: int, gateway: int) -> void:
	var port: SimPort = device.ports[Hosting.PORT] as SimPort
	port.ip = ip
	port.mask = mask
	device.gateway = gateway
	_settle()


func set_machine_power(machine_id: String, on: bool) -> void:
	hosting.machine(machine_id).on = on
	_settle()


func delete_machine(machine_id: String) -> void:
	hosting.remove(machine_id)
	_settle()


func set_firm_name(name: String) -> void:
	firm.customers.firm_name = name


## A customer's name on the internet now leads to this address, or to the router's first
## address when it is -1.
func point_name(customer: String = Customers.MICKE, ip: int = -1) -> void:
	var person: Dictionary = firm.customers.of(customer)
	var first: Variant = firm.customers.info("name_first", customer)
	if ip >= 0 and first is String and int(person["name_ip"]) == Ip.parse(first as String):
		# They had typed the wrong one themselves, and write back about it.
		person["named_day"] = firm.day
		person["named_at"] = firm.customers.clock
	person["name_ip"] = ip if ip >= 0 else internet_address()
	name_memory.change(str(firm.customers.info("host_name", customer)), ShopClock.now(firm), int(person["name_ip"]))


func send_invoice(customer: String = Customers.MICKE, note: String = "") -> int:
	return firm.customers.send_invoice(firm.day, customer, note, Guide.theirs(get_state(), customer))


func order_fibre(plan_id: String, extra: bool = false) -> void:
	firm.order_fibre(plan_id, extra)


## Returns what Jocke had to lend for the fee.
func change_plan(plan_id: String, extra: bool = false) -> int:
	return firm.change_plan(plan_id, extra)


## Returns {"order_id", "lent", "arrive_day"}.
func order_item(item_id: String, site: String = GARAGE) -> Dictionary:
	return firm.order_item(item_id, site)


## Unpack an arrived order and put it where it is used. A shelf goes up on the wall.
func place_order(order_id: int) -> void:
	if device_for_order(order_id).is_empty():
		firm.mark_placed(order_id)
		firm.upkeep.come_to("shelf_up", firm.day)
		return
	if firm.order_info(order_id).has("site") and Sites.devices_of(self, order_id).is_empty():
		firm.mark_placed(order_id, device_for_order(order_id))
		firm.mill.way = "copper"
		MillYard.lay_new(self)
		return
	var device: SimDevice = _devices[device_for_order(order_id)] as SimDevice
	if device.site == GARAGE:
		_factory(device)
	elif str(firm.order_info(order_id)["item"]) == "fibre_set":
		# The box is open. Its two converters are put up one by one.
		firm.mill.glass["open"] = true
		firm.mark_placed(order_id, device.id)
		return
	else:
		for more: String in Sites.devices_of(self, order_id).slice(1):
			(_devices[more] as SimDevice).present = true
	device.present = true
	if device.site == GARAGE or Sites.devices_of(self, order_id).size() == 1:
		device.name = str(firm.order_info(order_id)["name"])
	if Console.is_typed(self, device):
		Console.as_it_came(self, device)
	firm.mark_placed(order_id, device.id)
	_settle()


## Take out a box that was put in place somewhere, and put it back in its carton with nothing set.
## A broken one is thrown away instead: then this returns true.
func unplace_order(order_id: int) -> bool:
	if _dev(device_for_order(order_id)).dead:
		MillStorm.throw_away(self, device_for_order(order_id))
		_settle()
		return true
	for device_id: String in Sites.devices_of(self, order_id):
		if Console.is_typed(self, _devices[device_id] as SimDevice):
			firm.note_seen(Console.PACKED)
		_factory(_devices[device_id] as SimDevice)
	if str(firm.order_info(order_id)["item"]) == "fibre_set":
		firm.mill.glass = MillGlass.fresh()
	firm.mark_unplaced(order_id)
	_settle()
	return false


## Send an order back to the shop. A unit that was in use leaves the room.
func return_order(order_id: int) -> void:
	var order: Dictionary = firm.order_info(order_id)
	if str(firm.item_info(str(order["item"])).get("device", "")) == Hosting.SECOND:
		hosting.clear_second()  # it goes back empty
	# In the garage a new router takes the place of the one before, which then lies in the attic.
	if str(order["state"]) == "placed" and (order.has("site") or not is_replaced(str(order["item"]))) and not Sites.has_made_way(self, order):
		_factory(_devices[device_for_order(order_id)] as SimDevice)
	if str(order["item"]) == "fibre_set":
		firm.mill.glass = MillGlass.fresh()
	firm.return_order(order_id)
	_settle()


## Put the old router away on the shelf. It keeps its settings but is out of the network.
func store_device(device_id: String) -> void:
	(_devices[device_id] as SimDevice).stored = true
	_settle()


## Go forward to a day, one day at a time, and let everything on the way happen. Each day
## ends with the stop that is planned for the night, then the ISP may hand out another address, and then everyone who has got in before
## tries again. Returns what happened: see run_stop(), _try_everyone() and Firm.advance_day().
func end_day(to_day: int) -> Array[Dictionary]:
	var happened: Array[Dictionary] = []
	if firm.day < to_day:
		happened.append_array(Zeb.night(self))
		OutWork.lock_up(self)
		# Everybody goes home. The days are counted from the garage; EndDayCommand says where the evening begins.
		OutWork.leave(self)
		if place == OutWork.OFFICE:
			firm.office.light = true  # the first thing whoever comes in there does
		firm.pocket.clear()  # what was in the pocket hangs there in the morning
		for person: String in people:
			people[person] = GARAGE
	while firm.day < to_day:
		var stop: Dictionary = firm.upkeep.stop
		if not stop.is_empty():
			happened.append_array(run_stop(stop["what"] as Array, str(stop["when"]), bool(stop["told"])))
		if IspLines._isp_moves_us_tonight(self):
			for device_id: String in _device_order:
				var router: SimDevice = _devices[device_id] as SimDevice
				if router.site == GARAGE and router.kind == "nat_router" and router.wan_mode == "auto":
					IspLines._release(router)
			_settle()
		if OutWork.moves_tonight(firm) and _devices.has(OutWork.OFFICE_ROUTER) and (_devices[OutWork.OFFICE_ROUTER] as SimDevice).wan_leased:
			IspLines._release(_devices[OutWork.OFFICE_ROUTER] as SimDevice)
			_settle()
			happened.append({"type": "office_ip_changed", "day": firm.day + 1})
		happened.append_array(Tries._try_everyone(self))
		for event: Dictionary in firm.advance_day(hosting.power, ClinicOutage.unpaid(self), is_present(Hosting.SECOND) and hosting.is_powered(Hosting.SECOND)):
			if str(event["type"]) == "net_asked" and has_net_boxes() and bool(Apart.judge(self)["apart"]):
				# They are apart already, so there is nothing for anybody to have seen.
				firm.note_apart()
				continue
			happened.append(event)
			match str(event["type"]):
				"fibre_installed":
					(_devices[FIBRE] as SimDevice).present = true
				"visit":
					(_devices[LAPTOP] as SimDevice).present = true
				"visit_over":
					_take_away(LAPTOP)
				"plan_changed":
					# Another plan, another address: the ISP starts over with this connection.
					for device_id: String in _device_order:
						var device: SimDevice = _devices[device_id] as SimDevice
						if device.site == GARAGE and device.kind == "nat_router" and device.wan_mode == "auto":
							IspLines._release(device)
		_settle()
		SchoolDay.new_day(self)
		happened.append_array(OutWork.new_day(self))
		happened.append_array(Errands.new_day(self))
		happened.append_array(SchoolWork.new_day(self))
		happened.append_array(Zeb.new_day(self))
		happened.append_array(Care.new_day(self))  # after Zeb, so that it knows whether he takes this evening
		happened.append_array(AuctionDays.new_day(self))  # and after both of them
		happened.append_array(SpringDays.new_day(self))
		happened.append_array(RoofDays.new_day(self))
		happened.append_array(RaceDay.new_day(self))
		WalkIn.with_others(self, happened)  # last, because she comes when there is something else to do
	return happened


## A place comes on the map, with everything in it. See Sites.
func put_in_place(site: String) -> void:
	Sites.put_in_place(self, site)


## The power has been gone in a place and is back. See Sites.restart().
func restart_site(site: String, minutes: int = -1) -> void:
	Sites.restart(self, site, firm.day, minutes if minutes >= 0 else firm.clock)


## A device leaves the room, with its cables pulled.
func _take_away(device_id: String) -> void:
	var device: SimDevice = _devices[device_id] as SimDevice
	for port_name: String in device.port_order:
		var cable_id: int = (device.ports[port_name] as SimPort).cable_id
		if cable_id >= 0:
			disconnect_cable(cable_id)
	_factory(device)


# ---------------------------------------------------------------------------
# Beginning again, and what follows by itself from every change

func note_seen(key: String) -> void:
	firm.note_seen(key)
	if key == "micke_talked" and firm.customers.visit == "here":
		firm.customers.come_to("talked")


## Everything back to day 0: cables out, addresses cleared, the new devices gone, the
## account and the calendar as at the start. The seed carries on.
func reset() -> void:
	_cables.clear()
	_next_cable_id = 1
	_lease_count = 0
	_customer_ip = -1
	who = PLAYER
	people = {PLAYER: GARAGE}
	air_up = false
	known = [GARAGE]
	_sleepers = false
	_school_found = {}
	for device_id: String in _device_order.duplicate():
		if site_of(device_id) != GARAGE:
			_devices.erase(device_id)
			_device_order.remove_at(_device_order.find(device_id))
	for device_id: String in _device_order:
		var device: SimDevice = _devices[device_id] as SimDevice
		_factory(device)
		for port_name: String in device.port_order:
			(device.ports[port_name] as SimPort).cable_id = -1
	jobs.reset()
	firm.reset()
	hosting.reset()
	HomeDay.lay_out(self)
	ShopDay.lay_out(self)
	name_memory.stop()


## Runs after every change to cables, devices, plans and addresses: addresses from the ISP
## and from the router come and go with the link, and the jobs are ticked by what is now true.
func _settle() -> void:
	_site_found = {}
	var kept_ways: bool = Wires.remember(self, true)
	Leases.tend(self)
	for device_id: String in _device_order:
		var device: SimDevice = _devices[device_id] as SimDevice
		if device.kind != "nat_router":
			continue
		if device.wan_mode != "auto":
			if device.site != GARAGE:
				_lease_from(null, device_id)
			continue
		var line: String = IspLines.line_at(self, device_id + "/" + WAN) if device.present else ""
		var linked: bool = not line.is_empty()
		if linked and not device.wan_leased and not is_line_taken(device, line) and Rings.at(self, device, WAN).is_empty():
			IspLines._lease(self, device, line)
		elif not linked and (device.wan_leased or device.present):
			_settle_behind(device)
	if firm.fibre_installed():
		firm.tick_online(Firm.JOB_FIBRE)
	for device_id: String in _device_order:
		var device: SimDevice = _devices[device_id] as SimDevice
		if device.site == GARAGE and device.kind == "nat_router" and device.present and IspLines._reaches_isp(self, device_id + "/" + WAN) \
				and device.nets.any(func(net: RouterNet) -> bool: return not _cabled_ports(device, net).is_empty()):
			firm.tick_online(Firm.JOB_ROUTER)
	for device_id: String in _device_order:
		if (_devices[device_id] as SimDevice).auto:
			_settle_auto(_devices[device_id] as SimDevice)
	Wires.remember(self, kept_ways)


## A host that asks the network for its address gets one from the first network with DHCP on
## that it can reach without crossing a router: the lowest address in the range that is not
## handed out already. The router knows nothing about addresses typed in by hand.
func _settle_auto(device: SimDevice) -> void:
	var port: SimPort = device.ports[device.port_order[0]] as SimPort
	if sleeps(device):
		# It is off. What it has been lent is still its own.
		port.ip = -1
		port.mask = -1
		return
	if SchoolDay.waits(self, device):
		port.ip = -1
		port.mask = -1
		device.gateway = -1
		return
	var stands_still: bool = not Rings.at(self, device, port.name).is_empty()
	var found: Dictionary = _giver_near(device, port.name) if not stands_still else _lender_near(device, port.name)
	var giver: RouterNet = found.get("net", null) as RouterNet
	var address: int = _lease_from(giver, device.id)
	if address < 0 and giver != null:
		SchoolDay.gives_up(self, device)
	if giver != null and address >= 0 and address != port.ip and not stands_still:
		Leases.renew(self, giver, device.id)
	port.ip = address
	port.mask = giver.mask if address >= 0 else -1
	device.gateway = giver.ip if address >= 0 else -1
	if not bool(site_info(device.site).get("names_by_hand", false)):
		# The name server comes with the address. A router that knows of none says "ask me".
		var names: int = name_server_of(found["router"] as SimDevice) if address >= 0 else -1
		device.dns = names if names >= 0 or address < 0 else giver.ip
	if address >= 0 and device.site == GARAGE and _same_address(device, port).is_empty():
		firm.customers.tick(Customers.JOB_LEASE, firm.day)


## The nearest network with DHCP on that this port can reach without crossing a router and that has an
## address for it: {"net": RouterNet, "router": SimDevice}. One with nothing left makes no offer, and a
## router does not take one from its own inside network's numbers. When none will do, the nearest
## one stands for what is wrong. {} when nobody hands out any.
func _giver_near(device: SimDevice, port_name: String) -> Dictionary:
	if not device.present:
		return {}
	var nearest: Dictionary = {}
	for entry: Dictionary in Wires.segment(self, device, port_name):
		# Over a link that comes and goes the question gets there sooner or later.
		if int(entry["net"]) > 0 and str(entry["device"]) != device.id and Wires.hears_back(self, device, port_name, null, entry) \
				and CableLength.first_fault(self, entry, CableLength.View.BEST).is_empty():
			var router: SimDevice = _dev(str(entry["device"]))
			if net_of(router, int(entry["net"])).dhcp_on:
				var found: Dictionary = {"net": net_of(router, int(entry["net"])), "router": router}
				var clashes: bool = port_name == WAN and net_overlapping(device.id, (found["net"] as RouterNet).ip, (found["net"] as RouterNet).mask) != null
				if not clashes and _has_address_for(found["net"] as RouterNet, device.id):
					return found
				if nearest.is_empty():
					nearest = found
	return nearest


## The same while something goes round and round on this piece of network. Nobody can ask, so whoever has been lent an address keeps it, and nobody
## gets a new one.
func _lender_near(device: SimDevice, port_name: String) -> Dictionary:
	var out: Dictionary = {}
	for entry: Dictionary in Wires.segment(self, device, port_name):
		var router: SimDevice = _dev(str(entry["device"]))
		var net: RouterNet = net_of(router, int(entry["net"])) if int(entry["net"]) > 0 else null
		var held: int = int(net.leases.get(device.id, -1)) if net != null and net.dhcp_on else -1
		if held >= 0 and held >= net.dhcp_first and held <= net.dhcp_last and (out.is_empty() or held == port_address(device.id + "/" + port_name)):
			out = {"net": net, "router": router}
	return out


## True when this network has lent the asker an address, or has one left.
func _has_address_for(giver: RouterNet, asker: String) -> bool:
	var taken: Dictionary = {}
	for other: String in giver.leases:
		var held: int = int(giver.leases[other])
		if held >= giver.dhcp_first and held <= giver.dhcp_last:
			if other == asker:
				return true
			taken[held] = true
	return taken.size() < giver.dhcp_last - giver.dhcp_first + 1


## The address this device has from this network: the one it had, or the lowest that is free. -1
## when there is none. Whatever it had from any other network is given back, except where addresses are lent
## for a time: there it is held until the time is up.
func _lease_from(giver: RouterNet, asker: String) -> int:
	for device_id: String in _device_order:
		for net: RouterNet in (_devices[device_id] as SimDevice).nets:
			var held: int = int(net.leases.get(asker, -1))
			if (net != giver and net.lease_minutes == 0) or held < net.dhcp_first or held > net.dhcp_last:
				net.give_back(asker)
	if giver == null:
		return -1
	var address: int = int(giver.leases.get(asker, -1))
	var candidate: int = giver.dhcp_first
	var taken: Array = giver.leases.values() if address < 0 else []
	while address < 0 and candidate <= giver.dhcp_last:
		if not taken.has(candidate):
			address = candidate
			giver.leases[asker] = address
		candidate += 1
	return address


## A router that asks for its internet side's address and is not on the ISP's line gets one from the
## router it is behind, like any other. It takes none from its own inside network's numbers.
func _settle_behind(device: SimDevice) -> void:
	var stands_still: bool = not Rings.at(self, device, WAN).is_empty()
	var found: Dictionary = _giver_near(device, WAN) if not stands_still else _lender_near(device, WAN)
	var giver: RouterNet = found.get("net", null) as RouterNet
	if giver != null and net_overlapping(device.id, giver.ip, giver.mask) != null:
		giver = null
	var address: int = _lease_from(giver, device.id)
	if address < 0:
		if device.wan_leased:
			IspLines._release(device)
		return
	var wan: SimPort = device.ports[WAN] as SimPort
	if address != wan.ip and not stands_still:
		Leases.renew(self, giver, device.id)
	wan.ip = address
	wan.mask = giver.mask
	device.wan_gateway = giver.ip
	device.wan_leased = true
	device.wan_from = (found["router"] as SimDevice).id


## The network the internet side is on, or will be on once it has an address, as [address, mask]: the
## one of the router it is behind, or else the ISP's.
func network_outside(device_id: String) -> Array[int]:
	var found: Dictionary = _giver_near(_devices[device_id] as SimDevice, WAN)
	if found.is_empty() or not IspLines.line_at(self, device_id + "/" + WAN).is_empty():
		return isp_network()
	return [(found["net"] as RouterNet).ip, (found["net"] as RouterNet).mask]


## Why a router that asks for its address has none, when that is because the router it is behind has
## the same network inside: {"range", "other"}. {} when it is not so.
func same_on_both_sides(device: SimDevice) -> Dictionary:
	if device.site == GARAGE or device.wan_mode != "auto" or device.wan_leased:
		return {}
	var found: Dictionary = _giver_near(device, WAN)
	var inside: RouterNet = null
	if not found.is_empty():
		inside = net_overlapping(device.id, (found["net"] as RouterNet).ip, (found["net"] as RouterNet).mask)
	if inside == null:
		return {}
	return {"range": Ip.range_text(inside.ip, inside.mask), "other": (found["router"] as SimDevice).name}


## The name server a router knows of: from whoever gave it its address, or the one typed in. -1 for none.
func name_server_of(router: SimDevice, depth: int = 0) -> int:
	if router.wan_mode == "fixed" and router.dns < 0 and router.site != GARAGE and firm.care.is_on():
		# The clinic's W4 came without one, and no page has a field for it. From the autumn it knows the ISP's, as the other boxes do.
		return Ip.parse(str(firm.isp_value("dns")))
	if router.wan_mode != "auto":
		return router.dns if router.wan_mode == "fixed" else -1
	if not router.wan_leased or depth > _devices.size():
		return -1
	return Ip.parse(str(firm.isp_value("dns"))) if router.wan_from.is_empty() else name_server_of(_dev(router.wan_from), depth + 1)


## The minutes since the first day began. Everything that ends at a time is counted in these.
func now() -> int:
	return firm.day * GameDate.DAY_MINUTES + firm.clock


## Everything else that is awake on this port's piece of network with the same address.
func _same_address(device: SimDevice, port: SimPort) -> Array[String]:
	var twins: Array[String] = []
	var stands_still: bool = not Rings.at(self, device, port.name).is_empty()
	for entry: Dictionary in Wires.segment(self, device, port.name):
		if stands_still and not (entry["cables"] as Array).is_empty():
			continue  # it is there, and nobody hears it
		if answers_at(entry, port.ip) and _is_awake(str(entry["device"])) and Wires.hears_back(self, device, port.name, null, entry) \
				and CableLength.first_fault(self, entry, _links).is_empty():
			twins.append(str(entry["device"]))
	return twins


## False for a machine that is stopped, and for the server and all on it when it is off.
func _is_awake(device_id: String) -> bool:
	if is_server(device_id):
		return hosting.is_powered(device_id)
	var machine: SimDevice = hosting.machine(device_id)
	return machine == null or (machine.on and hosting.is_powered(Hosting.host_of(machine)))


# ---------------------------------------------------------------------------
# Ping, connections and names

## Send a ping from a PC to an address and say what happened, with the path both ways.
func ping(from_device: String, target: int) -> Dictionary:
	var result: Dictionary = _blank_result(from_device, Ip.to_text(target))
	return _ping_into(result, from_device, target)


## Send a ping from a PC to a name. The PC first asks its DNS server for the address.
## When that fails the result is about the question, and carries its trace.
func ping_name(from_device: String, host_name: String) -> Dictionary:
	var result: Dictionary = _blank_result(from_device, host_name)
	result["name"] = host_name
	var values: Dictionary = _start_values(from_device, host_name)
	var asked: Dictionary = _ask(result, values, from_device, host_name)
	if str(asked["code"]) != "OK":
		return _finish(result, str(asked["code"]), str(asked["fail_device"]), str(asked["fail_port"]), values, str(asked["variant"]), true)
	var address: int = int(asked["address"])
	result["resolved"] = Ip.to_text(address)
	result["target"] = Ip.to_text(address)
	for key: String in ["forward", "back", "cables_forward", "cables_back", "dup_devices"]:
		result[key] = []
	result["internet"] = false
	return _ping_into(result, from_device, address)


## Open a connection from a PC, or from a host on the internet, to a TCP or UDP port and
## say what happened. The answer has the shape of a ping result, plus "port", "proto" and
## "service". It changes nothing. `page_of` is the server whose page is meant when it has no address yet.
func connect_port(from_device: String, target: int, port: int, proto: String = "tcp", page_of: String = SERVER) -> Dictionary:
	var result: Dictionary = TraceWords._blank_connect(self, from_device, Ip.to_text(target), port, proto)
	return _connect_into(result, from_device, target, {}, "", page_of)


## Open a connection to a name. The PC first asks its DNS server for the address.
func connect_name(from_device: String, host_name: String, port: int, proto: String = "tcp") -> Dictionary:
	var result: Dictionary = TraceWords._blank_connect(self, from_device, host_name, port, proto)
	result["name"] = host_name
	var values: Dictionary = _start_values(from_device, host_name)
	var asked: Dictionary = _ask(result, values, from_device, host_name)
	if str(asked["code"]) != "OK":
		return _finish(result, str(asked["code"]), str(asked["fail_device"]), str(asked["fail_port"]), values, str(asked["variant"]), false)
	var address: int = int(asked["address"])
	result["resolved"] = Ip.to_text(address)
	result["target"] = Ip.to_text(address)
	for key: String in ["forward", "back", "cables_forward", "cables_back", "dup_devices"]:
		result[key] = []
	result["internet"] = false
	return _connect_into(result, from_device, address, {})


## `size` is what the machine at the far end has to have, {"memory", "disk"}, or {} when
## any size will do. `customer` is who tries, or "" when it is not one of them: they have to
## end up on a machine that is theirs.
func _connect_into(result: Dictionary, from_device: String, target: int, size: Dictionary, customer: String = "", page_of: String = SERVER) -> Dictionary:
	var values: Dictionary = _start_values(from_device, Ip.to_text(target))
	values["name"] = str(result["name"])
	values["resolved"] = str(result["resolved"])
	var port: int = int(result["port"])
	var proto: String = str(result["proto"])
	values["number"] = port
	values["proto"] = proto.to_upper()
	values["door"] = TraceWords._door_text(self, proto, port)
	if target < 0:
		# Only a server's page is ever asked for without an address, when it has none yet.
		var server: SimDevice = _devices[page_of] as SimDevice
		values["device"] = server.name
		result["forward"] = [TraceWords._hop(server, "", "", TraceWords._connect_text(self, "NO_IP", "hop", values, "server"), false, "NO_IP")]
		return _finish(result, "NO_IP", page_of, page_of + "/" + own_port(server), values, "server", false)
	var connection: Dictionary = {"proto": proto, "port": port, "at_port": port, "forwarded": []}
	var sent: Dictionary = _exchange(result, values, from_device, target, "connection", "answer", connection)
	var code: String = str(sent["code"])
	var forward: Array = result["forward"] as Array
	if int(connection["at_port"]) != port:
		result["service"] = hosting.service_name(proto, int(connection["at_port"]))
	if not customer.is_empty() and code in ["OK", "PORT_CLOSED"] and Tries._is_wrong_machine(self, str(sent["answerer"]), customer, code):
		var other: SimDevice = _dev(str(sent["answerer"]))
		values.merge({"device": other.name, "who": firm.customers.who_tries(customer), "customer": firm.customers.called(customer),
				"owner": firm.customers.called(other.customer)}, true)
		values["door"] = TraceWords._door_text(self, proto, port)
		values["own"] = firm.customers.info("own", customer)
		values["elsewhere"] = Tries._own_door_elsewhere(self, customer, target, proto, port)
		var own_no: int = Tries._own_rule_below(self, customer, target, proto, port)
		if other.customer.is_empty():
			sent["variant"] = "nobody"
		elif not hosting.machines().any(func(machine: SimDevice) -> bool: return machine.customer == customer):
			sent["variant"] = "none"
		elif own_no > 0:
			sent["variant"] = "hidden"
			values["own_no"] = own_no
			var gate: SimDevice = IspLines._gate(self)
			values["above_no"] = gate.rules.find(FirewallRule.deciding(gate.rules, Ip.to_text(home_address(customer)), Walk._outside_of(gate, target), proto, port)) + 1
		elif str(values["elsewhere"]) != "":
			sent["variant"] = "told"
		code = "WRONG_MACHINE"
		sent["fail_device"] = other.id
		TraceWords._rewrite(forward[forward.size() - 1] as Dictionary, code, TraceWords._code_text(self, code, "hop", values, str(sent["variant"])), false)
	elif code == "OK":
		var answerer: SimDevice = _dev(str(sent["answerer"]))
		values["device"] = answerer.name
		if answerer.kind == "vm" and not size.is_empty() and not Tries._is_big_enough(answerer, size):
			if not customer in ["", Customers.MICKE]:
				sent["variant"] = "other"
				values["who"] = firm.customers.who_tries(customer)
				values["customer"] = firm.customers.called(customer)
			values["memory"] = answerer.memory
			values["disk"] = answerer.disk
			values["need_memory"] = size["memory"]
			values["need_disk"] = size["disk"]
			TraceWords._rewrite(forward[forward.size() - 1] as Dictionary, "MACHINE_TOO_SMALL", TraceWords._code_text(self, "MACHINE_TOO_SMALL", "hop", values, str(sent["variant"])), false)
			code = "MACHINE_TOO_SMALL"
			sent["fail_device"] = answerer.id
	return _finish(result, code, str(sent["fail_device"]), str(sent["fail_port"]), values, str(sent["variant"]), false)


# ---------------------------------------------------------------------------

## Ask the PC's DNS server what address a name stands for, and stop there. The answer
## has the shape of a ping result, with "resolved" filled in when the code is "OK".
func lookup(from_device: String, host_name: String) -> Dictionary:
	var result: Dictionary = _blank_result(from_device, host_name)
	result["name"] = host_name
	var values: Dictionary = _start_values(from_device, host_name)
	var asked: Dictionary = _ask(result, values, from_device, host_name)
	if str(asked["code"]) != "OK":
		return _finish(result, str(asked["code"]), str(asked["fail_device"]), str(asked["fail_port"]), values, str(asked["variant"]), false)
	result["resolved"] = Ip.to_text(int(asked["address"]))
	result["code"] = "OK"
	for key: String in ["title", "text", "check", "plain"]:
		result[key] = DeviceNames.fill(str(_lookup_texts.get(key, "")), values)
	return result


func _ping_into(result: Dictionary, from_device: String, target: int) -> Dictionary:
	var values: Dictionary = _start_values(from_device, Ip.to_text(target))
	values["name"] = str(result["name"])
	values["resolved"] = str(result["resolved"])
	var sent: Dictionary = _exchange(result, values, from_device, target, "ping", "reply")
	if str(sent["code"]) == "OK":
		result["times_ms"] = _reply_times(int(sent["routers"]), bool(sent["local"]), bool(result["internet"]))
	return _finish(result, str(sent["code"]), str(sent["fail_device"]), str(sent["fail_port"]), values, str(sent["variant"]), true)


## The question a PC sends before it can ping a name. Fills the result with the trace of
## the question. Returns {"code", "fail_device", "fail_port", "address", "variant"}.
func _ask(result: Dictionary, values: Dictionary, from_device: String, host_name: String) -> Dictionary:
	var source: SimDevice = _devices[from_device] as SimDevice
	var out: Dictionary = {"code": "OK", "fail_device": "", "fail_port": "", "address": -1, "variant": ""}
	values["name"] = host_name
	if source.dns < 0:
		result["forward"] = [TraceWords._hop(source, "", "", TraceWords._code_text(self, "NO_DNS_SERVER", "hop", values), false, "NO_DNS_SERVER")]
		out["code"] = "NO_DNS_SERVER"
		out["fail_device"] = from_device
		return out
	values["dns"] = Ip.to_text(source.dns)
	var asked: Array[String] = []
	return _ask_at(result, values, from_device, source.dns, asked)


## One question to the name server at this address, from a PC or from a router that passes one on. `asked` is the
## routers that have passed it on already. Returns the same as _ask(), with the variant "router" once one of them has.
func _ask_at(result: Dictionary, values: Dictionary, asker: String, address: int, asked: Array[String]) -> Dictionary:
	var out: Dictionary = {"code": "OK", "fail_device": "", "fail_port": "", "address": -1, "variant": "" if asked.is_empty() else "router"}
	var question: Dictionary = _start_values(asker, Ip.to_text(address))
	question["name"] = values["name"]
	question["dns"] = Ip.to_text(address)
	var sent: Dictionary = _exchange(result, question, asker, address, "question", "answer")
	if str(sent["code"]) != "OK":
		values["reason"] = TraceWords._stopped_reason(self, result, question, str(sent["code"]), str(sent["variant"]))
		result["cause"] = str(sent["code"])
		out["code"] = "DNS_NO_ANSWER"
		out["fail_device"] = sent["fail_device"]
		out["fail_port"] = sent["fail_port"]
		return out
	var server: SimDevice = _dev(str(sent["answerer"]))
	var upstream: int = name_server_of(server) if server.kind == "nat_router" else -1
	var forward: Array = result["forward"] as Array
	var arrival: Dictionary = forward[forward.size() - 1] as Dictionary
	var cause: String = "NOT_A_NAME_SERVER"
	if upstream >= 0:
		if str(arrival["in"]) == WAN:
			# It answers those inside it. A router that did so for anybody outside would be an open name server.
			cause = "NAMES_ONLY_INSIDE"
		elif asked.has(server.id) or Walk._owns(self, server, upstream):
			cause = "NAME_SERVERS_IN_A_CIRCLE"
		else:
			return _pass_question_on(result, values, server, upstream, asked)
	var asked_router: String = "_router" if server.kind == "nat_router" and server.site != GARAGE and cause == "NOT_A_NAME_SERVER" else ""
	if not is_name_server(server):
		values["device"] = server.name
		question["device"] = server.name
		values["reason"] = DeviceNames.fill(str(_return_reasons.get(cause + asked_router, "")), question)
		TraceWords._rewrite(arrival, cause.to_lower(), DeviceNames.fill(str(_hop_texts.get(cause.to_lower() + asked_router, "")), question), false)
		result["back"] = []
		result["cables_back"] = []
		result["cause"] = cause
		out["code"] = "DNS_NO_ANSWER"
		out["fail_device"] = server.id
		return out
	var known: int = address_at(server, str(values["name"]).to_lower())
	if known < 0:
		TraceWords._rewrite(arrival, "NAME_NOT_FOUND", TraceWords._code_text(self, "NAME_NOT_FOUND", "hop", values), false)
		out["code"] = "NAME_NOT_FOUND"
		out["fail_device"] = server.id
		return out
	out["address"] = known
	values["resolved"] = Ip.to_text(known)
	TraceWords._rewrite(arrival, "name_known", DeviceNames.fill(str(_hop_texts.get("name_known", "")), values), true)
	return out


## A router that got a question asks its own name server. Its question goes into the trace after the one it got, and
## the answer to that one only follows when it has got an answer itself.
func _pass_question_on(result: Dictionary, values: Dictionary, router: SimDevice, upstream: int, asked: Array[String]) -> Dictionary:
	values["router"] = router.name
	values["upstream"] = Ip.to_text(upstream)
	asked.append(router.id)
	var before: Dictionary = result.duplicate()
	(before["forward"] as Array).append(TraceWords._hop(router, "", "", DeviceNames.fill(str(_hop_texts.get("router_asks", "")), values), true, "router_asks"))
	for key: String in ["forward", "back", "cables_forward", "cables_back"]:
		result[key] = []
	result["internet"] = false
	var out: Dictionary = _ask_at(result, values, router.id, upstream, asked)
	for key: String in ["forward", "cables_forward"]:
		result[key] = (before[key] as Array) + (result[key] as Array)
	if str(out["code"]) != "DNS_NO_ANSWER":
		for key: String in ["back", "cables_back"]:
			result[key] = (result[key] as Array) + (before[key] as Array)
	result["internet"] = bool(result["internet"]) or bool(before["internet"])
	return out


func _reply_times(routers: int, local: bool, internet: bool) -> Array[int]:
	var settings: Dictionary = _balance.get("ping", {}) as Dictionary
	var times: Array[int] = []
	for i: int in int(settings.get("count", 4)):
		if local:
			times.append(0)
			continue
		var value: int = int(settings.get("base_ms", 1)) + routers * int(settings.get("per_router_ms", 1))
		if internet:
			value += int(settings.get("internet_ms", 0))
		value += _rng.randi_range(0, int(settings.get("jitter_ms", 1)))
		if i == 0:
			value += _rng.randi_range(0, int(settings.get("first_extra_ms_max", 3)))
		times.append(value)
	return times


## The ports of an inside network that have a cable.
func _cabled_ports(device: SimDevice, net: RouterNet) -> PackedStringArray:
	var cabled: PackedStringArray = PackedStringArray()
	for port_name: String in net_ports(device, net):
		if (device.ports[port_name] as SimPort).cable_id >= 0:
			cabled.append(port_name)
	return cabled


## A device by id: in the room, on the server, or out on the internet.
func _dev(device_id: String) -> SimDevice:
	if _devices.has(device_id):
		return _devices[device_id] as SimDevice
	var machine: SimDevice = hosting.machine(device_id)
	if machine != null:
		return machine
	return _outside.get(device_id, null) as SimDevice


func _port(port_id: String) -> SimPort:
	var device: SimDevice = _dev(device_of(port_id))
	if device == null or port_id.count("/") != 1:
		return null
	return device.ports.get(port_name_of(port_id), null) as SimPort


# ---------------------------------------------------------------------------
# What can be set, in sim/checks.gd. None of these changes anything.

func check_managed(device_id: String) -> Dictionary:
	return Checks.check_managed(self, device_id)


func check_vlan(device_id: String, vlan: int, name: String) -> Dictionary:
	return Checks.check_vlan(self, device_id, vlan, name)


func check_tag(vlan: int, field: String = "vlan") -> Dictionary:
	return Checks.check_tag(self, vlan, field)


func check_net(device_id: String, net_id: int, net: Dictionary) -> Dictionary:
	return Checks.check_net(self, device_id, net_id, net)


func check_overlap(device_id: String, net_id: int, ip: int, mask: int) -> Dictionary:
	return Checks.check_overlap(self, device_id, net_id, ip, mask)


func check_interface(ip_text: String, mask_text: String) -> Dictionary:
	return Checks.check_interface(self, ip_text, mask_text)


func check_gateway(address: int, mask: int, gateway_text: String, suffix: String = "") -> Dictionary:
	return Checks.check_gateway(self, address, mask, gateway_text, suffix)


func check_host(ip_text: String, mask_text: String, gateway_text: String) -> Dictionary:
	return Checks.check_host(self, ip_text, mask_text, gateway_text)


func judged(found: Dictionary) -> Dictionary:
	return Checks.judged(self, found)


func check_server_page(from_device: String = SENDER, host: String = SERVER) -> Dictionary:
	return Checks.check_server_page(self, from_device, host)


func check_dhcp(device_id: String, net_id: int, first: int, last: int) -> Dictionary:
	return Checks.check_dhcp(self, device_id, net_id, first, last)


func check_rule(device_id: String, rule: Dictionary, rule_id: int = -1) -> Dictionary:
	return Checks.check_rule(self, device_id, rule, rule_id)


func check_range(ip: int, mask: int, first: int, last: int) -> Dictionary:
	return Checks.check_range(ip, mask, first, last)


func check_customer(customer: String) -> Dictionary:
	return Checks.check_customer(self, customer)


# ---------------------------------------------------------------------------
# Saving, in sim/sim_save.gd

func to_save() -> Dictionary:
	return SimSave.to_save(self)


func load_save(data: Dictionary) -> bool:
	return SimSave.load_save(self, data)


static func _whole(value: Variant) -> int:
	return SimSave._whole(value)


# ---------------------------------------------------------------------------
# The night the power is out, in sim/night_power.gd

func has_power(device_id: String) -> bool:
	return NightPower.has_power(self, device_id)


func plugged_things() -> Array[String]:
	return NightPower.plugged_things(self)


func is_night_call_due() -> bool:
	return NightPower.is_night_call_due(self)


func begin_night() -> void:
	NightPower.begin_night(self)


func end_night() -> void:
	NightPower.end_night(self)


func who_is_in() -> Dictionary:
	return NightPower.who_is_in(self)


func no_power_key(device_id: String) -> String:
	return NightPower.no_power_key(self, device_id)


# ---------------------------------------------------------------------------
# Customers who try to get in, in sim/tries.gd

func stopped_at_door(customer: String) -> Dictionary:
	return Tries.stopped_at_door(self, customer)


func ask_micke() -> Array[Dictionary]:
	return Tries.ask_micke(self)


func ask_customer(customer: String) -> Array[Dictionary]:
	return Tries.ask_customer(self, customer)


func micke_machine() -> SimDevice:
	return Tries.micke_machine(self)


# ---------------------------------------------------------------------------
# The words of a trace, in sim/trace_words.gd

func vlan_text(device: SimDevice, vlan: int) -> String:
	return TraceWords.vlan_text(self, device, vlan)


func tag_text(tag: int) -> String:
	return TraceWords.tag_text(self, tag)


func _blank_result(from_device: String, target_text: String) -> Dictionary:
	return TraceWords._blank_result(from_device, target_text)


func _start_values(from_device: String, target_text: String) -> Dictionary:
	return TraceWords._start_values(self, from_device, target_text)


func _finish(result: Dictionary, code: String, fail_device: String, fail_port: String, values: Dictionary,
		variant: String, is_ping: bool) -> Dictionary:
	return TraceWords._finish(self, result, code, fail_device, fail_port, values, variant, is_ping)


# ---------------------------------------------------------------------------
# The way of a packet, in sim/walk.gd

func _exchange(result: Dictionary, values: Dictionary, from_device: String, target: int, ask: String, answer: String,
		connection: Dictionary = {}) -> Dictionary:
	# Rings are counted once for the whole way, and not again at every step of it.
	var kept_ways: bool = Wires.remember(self, true) if Rings.is_open() else _keeps_ways
	var out: Dictionary = Walk._exchange(self, result, values, from_device, target, ask, answer, connection)
	Wires.remember(self, kept_ways)
	return out


func _walk(start_device: String, source_address: int, dest_address: int, what: String, returning: bool,
		translations: Array[Dictionary], started: Array[String], connection: Dictionary = {}) -> Dictionary:
	# Rings are counted once for the whole way, and not again at every step of it.
	var kept_ways: bool = Wires.remember(self, true) if Rings.is_open() else _keeps_ways
	var out: Dictionary = Walk._walk(self, start_device, source_address, dest_address, what, returning, translations, started, connection)
	Wires.remember(self, kept_ways)
	return out


func _nat_route(device: SimDevice, dest: int) -> Dictionary:
	return Walk._nat_route(self, device, dest)


# ---------------------------------------------------------------------------
# The ISP's side, in sim/isp_lines.gd

func internet_address() -> int:
	return IspLines.internet_address(self)


func own_addresses() -> Array[int]:
	return IspLines.own_addresses(self)


func isp_network() -> Array[int]:
	return IspLines.isp_network(self)
