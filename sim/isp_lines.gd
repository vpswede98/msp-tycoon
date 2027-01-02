class_name IspLines
extends RefCounted
## The ISP's side of the fibre: its own gateway, the hosts on the internet and what their names
## stand for, the addresses it hands out, and what it sends down the lines.
##
## Every place with a line of its own has a fibre box, a plan and an address, and the ISP has one
## port for each. The garage's line is the firm's fibre, as it was before there were several. The
## others are in Firm.lines.

## The ISP's gateway and the hosts in data/internet.json. They are not devices in the
## room, but a packet is walked through them in the same way.
static func _build_outside(sim: NetworkSim) -> void:
	sim._outside.clear()
	sim._names.clear()
	var isp := NetworkSim.SimDevice.new()
	isp.id = NetworkSim.ISP
	isp.name = sim.firm.isp_name()
	isp.kind = "isp"
	isp.outside = true
	for site: String in sim._sites:
		var facts: Dictionary = line_info(sim, site)
		if facts.is_empty():
			continue
		var line := NetworkSim.SimPort.new()
		line.name = port_of(site)
		line.label = str(facts.get("label", sim.firm.isp_value("line_label")))
		line.ip = Ip.parse(str(sim.firm.isp_value("gateway")))
		line.mask = Ip.parse(str(sim.firm.isp_value("mask")))
		isp.ports[line.name] = line
		isp.port_order.append(line.name)
	sim._outside[NetworkSim.ISP] = isp
	var data: Dictionary = OutWork.read_file(NetworkSim.INTERNET_PATH)
	for raw: Variant in data.get("hosts", []) as Array:
		if not (raw as Dictionary).has("from"):
			_add_host(sim, raw as Dictionary)
	var names: Dictionary = data.get("names", {}) as Dictionary
	for host_name: String in names:
		sim._names[host_name.to_lower()] = Ip.parse(str(names[host_name]))


## The hosts and names that nobody has come across before this part of the story begins.
static func add_more(sim: NetworkSim, part: String) -> void:
	var data: Dictionary = OutWork.read_file(NetworkSim.INTERNET_PATH)
	for raw: Variant in data["hosts"] as Array:
		if str((raw as Dictionary).get("from", "")) == part:
			_add_host(sim, raw as Dictionary)
	var names: Dictionary = data["names_from_" + part]
	for host_name: String in names:
		sim._names[host_name.to_lower()] = Ip.parse(str(names[host_name]))
	March.follow(sim)


static func _add_host(sim: NetworkSim, info: Dictionary) -> void:
	var host := NetworkSim.SimDevice.new()
	host.id = NetworkSim.HOST_PREFIX + str(info.get("id", ""))
	host.name = str(info.get("name", host.id))
	host.kind = "nethost"
	host.role = str(info.get("role", ""))
	host.outside = true
	host.listens = info.get("listens", []) as Array
	var port := NetworkSim.SimPort.new()
	port.name = "eth0"
	port.ip = Ip.parse(str(info.get("ip", "")))
	host.ports["eth0"] = port
	host.port_order.append("eth0")
	sim._outside[host.id] = host


# ---------------------------------------------------------------------------
# The lines

## What data/sites.json says of a place's line, or {} when it can have none.
static func line_info(sim: NetworkSim, site: String) -> Dictionary:
	return sim.site_info(site).get("line", {}) as Dictionary


## The ISP's port for this place.
static func port_of(site: String) -> String:
	return NetworkSim.ISP_PORT if site == NetworkSim.GARAGE else NetworkSim.ISP_PORT + "_" + site


## The place at the other end of one of the ISP's ports.
static func site_at(port_name: String) -> String:
	return NetworkSim.GARAGE if port_name == NetworkSim.ISP_PORT else port_name.trim_prefix(NetworkSim.ISP_PORT + "_")


static func box_of(sim: NetworkSim, site: String) -> String:
	return str(line_info(sim, site).get("box", ""))


## True when there is a fibre box and something comes out of it.
static func is_open(sim: NetworkSim, site: String) -> bool:
	if not sim.is_present(box_of(sim, site)) or ZebAway.is_down(sim, site) or (site == NetworkSim.GARAGE and sim._tried_out == PhoneWeek.STREET):
		return false
	return site == NetworkSim.GARAGE or str((sim.firm.lines.get(site, {}) as Dictionary).get("state", "")) == "active"


## The plan on this place's line gives one address that stays.
static func is_fixed(sim: NetworkSim, site: String) -> bool:
	return sim.firm.plan_is_fixed() if site == NetworkSim.GARAGE else bool(sim.firm.plan_info(str(sim.firm.lines[site]["plan"])).get("fixed", false))


## The address the ISP sends down this place's line, or -1. On a plan without a fixed one it is
## the one it handed out last.
static func address_of(sim: NetworkSim, site: String) -> int:
	if site != NetworkSim.GARAGE:
		return Ip.parse(str((sim.firm.lines.get(site, {}) as Dictionary).get("ip", "")))
	return Ip.parse(str(sim.firm.isp_value("fixed_address"))) if sim.firm.plan_is_fixed() else sim._customer_ip


## The place whose line the ISP sends this address down, or "".
static func line_for(sim: NetworkSim, address: int) -> String:
	if address < 0:
		return ""
	if sim.firm.fibre_installed() and address in [Ip.parse(sim.firm.extra_address()), address_of(sim, NetworkSim.GARAGE)]:
		return NetworkSim.GARAGE
	for site: String in sim.firm.lines:
		if is_open(sim, site) and address in [address_of(sim, site), Ip.parse(str(sim.firm.extra_at(site)["ip"]))]:
			return site
	return ""


## True when somebody has this address, and the fault on the way there is the ISP's own. A line that is only ordered has none.
static func is_fault_on_way(sim: NetworkSim, address: int) -> bool:
	return address >= 0 and sim.firm.lines.keys().any(func(site: String) -> bool:
		return ZebAway.is_down(sim, site) and str(sim.firm.lines[site]["state"]) == "active" and address in [address_of(sim, site), Ip.parse(str(sim.firm.extra_at(site)["ip"]))])


## Every line for the state: {"plan", "state": "none", "ordered" or "active", "day", "ip"}. "day" is
## when it came or will come, or -1.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var fibre: Dictionary = sim.firm.snapshot_fibre()
	var out: Dictionary = {NetworkSim.GARAGE: {
		"plan": fibre["plan"], "state": "active" if str(fibre["state"]) == "installed" else str(fibre["state"]), "day": fibre["install_day"],
		"ip": Ip.to_text(address_of(sim, NetworkSim.GARAGE)) if sim.firm.fibre_installed() else "",
	}}
	for site: String in sim.firm.lines:
		if not Sites.is_by_phone(sim, site):
			out[site] = (sim.firm.lines[site] as Dictionary).duplicate(true)
			if (out[site] as Dictionary).has("extra"):
				out[site]["extra"] = sim.firm.extra_at(site)
	return out


# ---------------------------------------------------------------------------

## The garage's router towards the ISP, or null: the one with an internet side.
static func _gate(sim: NetworkSim) -> NetworkSim.SimDevice:
	for device_id: String in sim._device_order:
		var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
		if device.site == NetworkSim.GARAGE and device.kind == "nat_router" and device.present:
			return device
	return null


## The router's address on the internet at this moment, or -1.
static func internet_address(sim: NetworkSim) -> int:
	var gate: NetworkSim.SimDevice = _gate(sim)
	return (gate.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip if gate != null else -1


## Every address the router answers to on the internet: its own and the second one.
static func own_addresses(sim: NetworkSim) -> Array[int]:
	var out: Array[int] = []
	var gate: NetworkSim.SimDevice = _gate(sim)
	if gate != null and (gate.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip >= 0:
		out.append((gate.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip)
		if gate.extra_ip >= 0:
			out.append(gate.extra_ip)
	return out


## The network the ISP's customers are on, as [address, mask].
static func isp_network(sim: NetworkSim) -> Array[int]:
	var line: NetworkSim.SimPort = (sim._outside[NetworkSim.ISP] as NetworkSim.SimDevice).ports[NetworkSim.ISP_PORT] as NetworkSim.SimPort
	return [Ip.network_of(line.ip, line.mask), line.mask]


## On a plan where the address may change, it does: for the first time in the night after the
## day that follows the first paid invoice, and then every so many days. Always the same days
## after the same event, so it can be foreseen, and played again.
static func _isp_moves_us_tonight(sim: NetworkSim) -> bool:
	var paid: int = sim.firm.customers.first_paid_day()
	if paid < 0 or not sim.firm.fibre_installed() or sim.firm.plan_is_fixed():
		return false
	var days: Dictionary = sim.firm.isp_value("auto_days") as Dictionary
	var since: int = sim.firm.day - paid - int(days["first"])
	return since >= 0 and since % maxi(1, int(days["every"])) == 0


## The ISP hands an address to a router that asks on this place's line. On a plan with a fixed
## address it is always the same one. On the others it is the next in line each time. Nobody is
## given one that somebody else on the ISP's network has.
static func _lease(sim: NetworkSim, device: NetworkSim.SimDevice, site: String) -> void:
	var wan: NetworkSim.SimPort = device.ports[NetworkSim.WAN] as NetworkSim.SimPort
	var line: NetworkSim.SimPort = (sim._outside[NetworkSim.ISP] as NetworkSim.SimDevice).ports[port_of(site)] as NetworkSim.SimPort
	if is_fixed(sim, site):
		wan.ip = address_of(sim, site)
	else:
		var taken: Array = [address_of(sim, NetworkSim.GARAGE)] if site != NetworkSim.GARAGE else []
		for other: String in sim.firm.lines:
			taken.append(address_of(sim, other))
		var count: int = maxi(1, int(sim.firm.isp_value("auto_count")))
		for attempt: int in count:
			wan.ip = Ip.parse(str(sim.firm.isp_value("auto_first"))) + sim._lease_count % count
			sim._lease_count += 1
			if not taken.has(wan.ip):
				break
		if site == NetworkSim.GARAGE:
			sim._customer_ip = wan.ip
		else:
			sim.firm.lines[site]["ip"] = Ip.to_text(wan.ip)
	wan.mask = line.mask
	device.wan_gateway = line.ip
	device.wan_leased = true
	device.wan_from = ""


## True when another router on this line has the one address the ISP gives there. The garage has
## only ever had one router with an internet side.
static func is_taken(sim: NetworkSim, device: NetworkSim.SimDevice, site: String) -> bool:
	return Array(sim._device_order).any(func(device_id: String) -> bool:
		var other: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
		return other != device and other.site != NetworkSim.GARAGE and other.wan_leased and other.wan_from.is_empty() and line_at(sim, device_id + "/" + NetworkSim.WAN) == site)


static func _release(device: NetworkSim.SimDevice) -> void:
	var wan: NetworkSim.SimPort = device.ports[NetworkSim.WAN] as NetworkSim.SimPort
	wan.ip = -1
	wan.mask = -1
	device.wan_gateway = -1
	device.wan_leased = false
	device.wan_from = ""


## The place whose fibre box this port is cabled to, straight or through switches, or "". An
## address from the ISP is kept while the power is out, so that does not count here.
static func line_at(sim: NetworkSim, port_id: String) -> String:
	var port: NetworkSim.SimPort = sim._port(port_id)
	if port == null or port.cable_id < 0:
		return ""
	for entry: Dictionary in Wires.segment(sim, sim._dev(sim.device_of(port_id)), sim.port_name_of(port_id), null, false, true):
		if str(entry["device"]) == NetworkSim.ISP and CableLength.first_fault(sim, entry, CableLength.View.BEST).is_empty():
			return site_at(str(entry["port"]))
	return ""


static func _reaches_isp(sim: NetworkSim, port_id: String) -> bool:
	return not line_at(sim, port_id).is_empty()


## True when the fibre box this port leads to has power.
static func has_light(sim: NetworkSim, port_id: String) -> bool:
	return sim.has_power(box_of(sim, line_at(sim, port_id)))


## What the name servers know, the customers' names included once they lead somewhere. -1 for no such name.
static func _address_of_name(sim: NetworkSim, host_name: String) -> int:
	for customer: String in sim.firm.customers.ids():
		if host_name == str(sim.firm.customers.info("host_name", customer)):
			return int(sim.firm.customers.of(customer)["name_ip"])
	if sim.name_memory.has(host_name):
		return sim.name_memory.address(host_name)
	return int(sim._names.get(host_name, -1))


## The host on the internet with this address, or null.
static func _host_with(sim: NetworkSim, address: int) -> NetworkSim.SimDevice:
	for host_id: String in sim._outside:
		var host: NetworkSim.SimDevice = sim._outside[host_id] as NetworkSim.SimDevice
		if host.kind == "nethost" and (host.ports["eth0"] as NetworkSim.SimPort).ip == address:
			return host
	return null
