class_name Checks
extends RefCounted
## Whether something can be set the way the player wants it: addresses, networks, VLANs, rules
## and machines. The commands ask through NetworkSim before they change anything.
##
## Each check returns {"ok": true}, sometimes with what it worked out, or {"ok": false, "code",
## "text", "field"} with a sentence from data/command_errors.json. Nothing here changes anything.

## Accept a switch that can be told about VLANs, and that somebody can talk to now. Refuse anything else.
static func check_managed(sim: NetworkSim, device_id: String) -> Dictionary:
	if not sim.is_switch(device_id):
		return _refuse(sim, "UNKNOWN_DEVICE", "NOT_A_SWITCH", "", {"device": sim.device_name(device_id)})
	if not sim.is_present(device_id):
		return _refuse(sim, "NOT_HERE", "DEVICE_NOT_HERE", "", {"device": sim.device_name(device_id)})
	if not (sim._devices[device_id] as NetworkSim.SimDevice).managed:
		return _refuse(sim, "NOT_MANAGED", "SWITCH_NOT_MANAGED", "", {"device": sim.device_name(device_id)})
	return Console.check_typing(sim, device_id)


static func check_vlan(sim: NetworkSim, device_id: String, vlan: int, name: String) -> Dictionary:
	var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
	if vlan < 1 or vlan > NetworkSim.VLAN_MAX:
		return _refuse(sim, "BAD_VLAN", "BAD_VLAN", "id", {"max": NetworkSim.VLAN_MAX})
	var most: int = int(sim._net_values().get("name_max", 20))
	if name.length() > most:
		return _refuse(sim, "BAD_NAME", "NET_NAME_LONG", "name", {"max": most})
	var room: int = Console.room_for(sim, device)
	if not sim.has_vlan(device_id, vlan) and device.vlans.size() >= room:
		return _refuse(sim, "TOO_MANY_VLANS", "TOO_MANY_VLANS", "id", {"max": room})
	return {"ok": true}


## A machine's tag: 0 for none, or a VLAN's number.
static func check_tag(sim: NetworkSim, vlan: int, field: String = "vlan") -> Dictionary:
	if vlan < 0 or vlan > NetworkSim.VLAN_MAX:
		return _refuse(sim, "BAD_VLAN", "BAD_TAG", field, {"max": NetworkSim.VLAN_MAX})
	return {"ok": true}


## Whether the router can have this network. `net_id` is the one it is written over, 0 for a new one.
## `net` is {"name", "ip", "mask", "port", "tag", "dhcp"} with addresses as text.
static func check_net(sim: NetworkSim, device_id: String, net_id: int, net: Dictionary) -> Dictionary:
	var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
	var port_name: String = str(net["port"])
	var tag: int = int(net["tag"])
	if net_id == 0 and device.nets.size() >= device.net_limit:
		if device.net_limit == 1:
			return _refuse(sim, "ONE_NETWORK", "ONE_NETWORK", "", {"device": device.name})
		return _refuse(sim, "TOO_MANY_NETS", "TOO_MANY_NETS", "", {"max": device.net_limit})
	if net_id != 0 and sim.net_of(device, net_id) == null:
		return _refuse(sim, "UNKNOWN_NET", "UNKNOWN_NET", "", {})
	var most: int = int(sim._net_values().get("name_max", 20))
	if str(net["name"]).length() > most:
		return _refuse(sim, "BAD_NAME", "NET_NAME_LONG", "name", {"max": most})
	if net_id == RouterNet.FIRST:
		if not port_name.is_empty() or tag != 0:
			return _refuse(sim, "FIRST_NET_STAYS", "FIRST_NET_PORT", "port", {})
	else:
		if port_name == NetworkSim.WAN or not device.ports.has(port_name):
			return _refuse(sim, "UNKNOWN_PORT", "NET_BAD_PORT", "port", {})
		var bad_tag: Dictionary = check_tag(sim, tag, "tag")
		if not bool(bad_tag["ok"]):
			return bad_tag
		for other: RouterNet in device.nets:
			if other.id != net_id and other.port == port_name and other.tag == tag:
				var values: Dictionary = {"port": sim.port_label(device, port_name), "net": other.called(), "tag": tag}
				return _refuse(sim, "PORT_TAKEN", "NET_TAG_TAKEN" if tag > 0 else "NET_PORT_TAKEN", "tag" if tag > 0 else "port", values)
	var checked: Dictionary = check_interface(sim, str(net["ip"]), str(net["mask"]))
	if not bool(checked["ok"]):
		return checked
	if Ip.prefix_length(int(checked["mask"])) < int(sim._net_values().get("widest", 8)):
		return _refuse(sim, "BAD_MASK", "BAD_MASK_TOO_BIG", "mask", {"value": str(net["mask"])})
	var clash: Dictionary = check_overlap(sim, device_id, net_id, int(checked["ip"]), int(checked["mask"]))
	if not bool(clash["ok"]):
		return clash
	var dhcp: Dictionary = net["dhcp"] as Dictionary
	var time: Dictionary = Leases.check_time(sim, int(dhcp.get("minutes", 0)))
	if not time.is_empty():
		return time
	if not bool(dhcp["on"]):
		return {"ok": true}
	for field: String in ["first", "last"]:
		var text: String = str(dhcp[field])
		if Ip.parse(text) < 0:
			return _refuse(sim, "BAD_RANGE", "RANGE_EMPTY" if text.is_empty() else "RANGE_FORMAT", field, {"value": text})
	return _judge_range(sim, int(checked["ip"]), int(checked["mask"]), Ip.parse(str(dhcp["first"])), Ip.parse(str(dhcp["last"])))


## Whether this inside network keeps clear of the router's others and of its internet side.
static func check_overlap(sim: NetworkSim, device_id: String, net_id: int, ip: int, mask: int) -> Dictionary:
	var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
	var outside: int = sim.port_address(device_id + "/" + NetworkSim.WAN)
	var outside_mask: int = sim.port_mask(device_id + "/" + NetworkSim.WAN)
	if outside < 0 and device.wan_mode == "auto":
		# No address yet, but which network it will come from is known.
		outside = sim.network_outside(device_id)[0]
		outside_mask = sim.network_outside(device_id)[1]
	if Ip.overlaps(ip, mask, outside, outside_mask):
		return _refuse(sim, "OVERLAPS", "OVERLAPS_INTERNET", "ip",
				{"range": Ip.range_text(outside, outside_mask)})
	for other: RouterNet in device.nets:
		if other.id != net_id and Ip.overlaps(ip, mask, other.ip, other.mask):
			return _refuse(sim, "OVERLAPS", "OVERLAPS_NET", "ip", {"net": other.called(), "range": other.range_text()})
	return {"ok": true}


## Check an address and mask for a port. Returns {"ok": true, "ip": int, "mask": int}
## or {"ok": false, "code", "text", "field"}. Real rules: the mask must be contiguous,
## and the address may not be the network's own address or its broadcast address.
static func check_interface(sim: NetworkSim, ip_text: String, mask_text: String) -> Dictionary:
	var ip_clean: String = ip_text.strip_edges()
	var mask_clean: String = mask_text.strip_edges()
	if ip_clean.is_empty():
		return _refuse(sim, "BAD_ADDRESS", "BAD_ADDRESS_EMPTY", "ip", {})
	var ip: int = Ip.parse(ip_clean)
	if ip < 0:
		return _refuse(sim, "BAD_ADDRESS", "BAD_ADDRESS_FORMAT", "ip", {"value": ip_clean})
	if not Ip.is_unicast(ip):
		return _refuse(sim, "BAD_ADDRESS", "BAD_ADDRESS_RESERVED", "ip", {"value": ip_clean})
	if mask_clean.is_empty():
		return _refuse(sim, "BAD_MASK", "BAD_MASK_EMPTY", "mask", {})
	var mask: int = Ip.parse(mask_clean)
	if mask < 0 or not Ip.is_valid_mask(mask):
		return _refuse(sim, "BAD_MASK", "BAD_MASK_FORMAT", "mask", {"value": mask_clean})
	if Ip.prefix_length(mask) > 30:
		return _refuse(sim, "BAD_MASK", "BAD_MASK_TOO_SMALL", "mask", {"value": mask_clean})
	var network: int = Ip.network_of(ip, mask)
	var broadcast: int = Ip.broadcast_of(ip, mask)
	var range_values: Dictionary = {"value": ip_clean, "first": Ip.to_text(network + 1), "last": Ip.to_text(broadcast - 1)}
	if ip == network:
		return _refuse(sim, "BAD_ADDRESS", "BAD_ADDRESS_NETWORK", "ip", range_values)
	if ip == broadcast:
		return _refuse(sim, "BAD_ADDRESS", "BAD_ADDRESS_BROADCAST", "ip", range_values)
	return {"ok": true, "ip": ip, "mask": mask}


## Check a gateway for a host with this address and mask. It may be empty. `suffix` picks
## the words: "" for a PC, "_HOST" for the server and its machines, "_CARD" for a card machine.
static func check_gateway(sim: NetworkSim, address: int, mask: int, gateway_text: String, suffix: String = "") -> Dictionary:
	if gateway_text.is_empty():
		return {"ok": true}
	var gateway: int = Ip.parse(gateway_text)
	if gateway < 0 or not Ip.is_unicast(gateway):
		return _refuse(sim, "BAD_GATEWAY", "BAD_GATEWAY_FORMAT", "gateway", {"value": gateway_text})
	if gateway == address:
		return _refuse(sim, "BAD_GATEWAY", "BAD_GATEWAY_OWN" + suffix, "gateway", {})
	if not Ip.same_network(address, gateway, mask):
		return _refuse(sim, "GATEWAY_OFF_NETWORK", "GATEWAY_OFF_NETWORK" + suffix, "gateway", {
			"value": gateway_text, "range": Ip.range_text(address, mask),
		})
	return {"ok": true}


## Check the address, mask and gateway of the server or a machine on it.
static func check_host(sim: NetworkSim, ip_text: String, mask_text: String, gateway_text: String) -> Dictionary:
	var checked: Dictionary = check_interface(sim, ip_text, mask_text)
	if not bool(checked["ok"]):
		return checked
	return check_gateway(sim, int(checked["ip"]), int(checked["mask"]), gateway_text, "_HOST")


## Turn what Hosting or Customers found wrong into a refusal, or accept when it is {}.
static func judged(sim: NetworkSim, found: Dictionary) -> Dictionary:
	if found.is_empty():
		return {"ok": true}
	return _refuse(sim, str(found["code"]), str(found["key"]), str(found["field"]), found["values"] as Dictionary)


## A machine on the server can only be changed through the server's own page: from PC-1, or from the PC in
## the premises when the garage's router lets that one in. `host` is which of the two servers.
## Returns {"ok": true}, or the refusal with the failed connection under "connect".
static func check_server_page(sim: NetworkSim, from_device: String = NetworkSim.SENDER, host: String = NetworkSim.SERVER) -> Dictionary:
	if not sim.is_server(host) or not sim.is_present(host):
		return _refuse(sim, "SERVER_NOT_HERE", not_here_key(host), "", {})
	if not from_device in [NetworkSim.SENDER, OutWork.OFFICE_PC] or not sim.has_device(from_device) or not sim.is_present(from_device):
		return _refuse(sim, "UNKNOWN_DEVICE", "NO_SUCH_DESK", "", {})
	var address: int = sim.server_address(host)
	var port: int = sim.hosting.service_port("page")
	if from_device != NetworkSim.SENDER and host != NetworkSim.SERVER:
		var way_in: Dictionary = door_to(sim, from_device, host)
		address = int(way_in.get("address", address))
		port = int(way_in.get("port", port))
	elif from_device != NetworkSim.SENDER:
		var door: Dictionary = sim.how_site(OutWork.OFFICE)["door"]
		address = Ip.parse(str(door["address"])) if not door.is_empty() else sim.internet_address()
		port = int(door.get("port", port))
	var tried: Dictionary = sim.connect_port(from_device, address, port, "tcp", host)
	if str(tried["code"]) == "OK" and (host == NetworkSim.SERVER or str((tried["forward"] as Array)[-1]["device"]) == host):
		return {"ok": true}
	var refusal: Dictionary = _refuse(sim, "SERVER_UNREACHABLE", "SERVER_UNREACHABLE", "", {"title": tried["title"], "check": tried["check"]})
	refusal["connect"] = tried
	return refusal


## The way in from outside to a server's page through one of the rules in the garage's router: {"address", "port"}, or {} when there is none.
static func door_to(sim: NetworkSim, from_device: String, host: String) -> Dictionary:
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	var page: int = sim.hosting.service_port("page")
	for rule: Dictionary in gate.rules if gate != null else []:
		if str(rule["action"]) != FirewallRule.ALLOW or not str(rule["proto"]) in ["tcp", NetworkSim.ANY]:
			continue
		var address: int = sim.port_address(gate.id + "/" + NetworkSim.WAN) if int(rule["outside"]) == 1 else gate.extra_ip
		var port: int = int(rule["port"]) if int(rule["port"]) > 0 else page
		var tried: Dictionary = sim.connect_port(from_device, address, port) if address >= 0 else {}
		if str(tried.get("code", "")) == "OK" and str((tried["forward"] as Array)[-1]["device"]) == host:
			return {"address": address, "port": port}
	return {}


static func _refuse(sim: NetworkSim, code: String, text_key: String, field: String, values: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "text": sim.error_text(text_key, values), "field": field}


static func not_here_key(host: String) -> String:
	return "SECOND_SERVER_NOT_HERE" if host == Hosting.SECOND else "SERVER_NOT_HERE"


## Whether a machine can hang on this port of this server.
static func check_nic(sim: NetworkSim, host: String, nic: String) -> Dictionary:
	if sim.nics_of(host).has(nic):
		return {"ok": true}
	return _refuse(sim, "BAD_VALUE", "NO_SUCH_SERVER_PORT", "nic", {})


static func check_dhcp(sim: NetworkSim, device_id: String, net_id: int, first: int, last: int) -> Dictionary:
	var net: RouterNet = sim.net_of(sim._devices[device_id] as NetworkSim.SimDevice, net_id)
	return _judge_range(sim, net.ip, net.mask, first, last)


static func _judge_range(sim: NetworkSim, ip: int, mask: int, first: int, last: int) -> Dictionary:
	var found: Dictionary = check_range(ip, mask, first, last)
	return judged(sim, {} if str(found["code"]).is_empty() else found)


## Whether this rule can stand in the router's list. `rule_id` is the one it is written over,
## or -1 for a new one. `rule` has been through FirewallRule.tidy().
static func check_rule(sim: NetworkSim, device_id: String, rule: Dictionary, rule_id: int = -1) -> Dictionary:
	var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
	var port: int = int(rule["port"])
	var to_port: int = int(rule["to_port"])
	if not FirewallRule.ACTIONS.has(str(rule["action"])):
		return _refuse(sim, "BAD_ACTION", "BAD_ACTION", "action", {})
	if str(rule["from"]) != NetworkSim.ANY and not Ip.is_unicast(Ip.parse(str(rule["from"]))):
		return _refuse(sim, "BAD_ADDRESS", "BAD_RULE_FROM", "from", {"value": rule["from"]})
	if not int(rule["outside"]) in [1, 2]:
		return _refuse(sim, "BAD_OUTSIDE", "BAD_OUTSIDE", "outside", {})
	if int(rule["outside"]) == 2 and device.extra_ip < 0:
		return _refuse(sim, "NO_SECOND_ADDRESS", "NO_SECOND_ADDRESS", "outside", {})
	if not NetworkSim.PROTOS.has(str(rule["proto"])):
		return _refuse(sim, "BAD_PROTO", "BAD_PROTO", "proto", {})
	if port < 0 or port > NetworkSim.PORT_MAX:
		return _refuse(sim, "BAD_PORT", "BAD_PORT", "port", {})
	if str(rule["action"]) == FirewallRule.ALLOW:
		if to_port < 0 or to_port > NetworkSim.PORT_MAX:
			return _refuse(sim, "BAD_PORT", "BAD_PORT_INSIDE", "to_port", {})
		if port == 0 and to_port != 0:
			return _refuse(sim, "BAD_PORT", "RULE_ALL_TO_ONE", "to_port", {})
		var target: Dictionary = _check_rule_target(sim, device, str(rule["to_ip"]))
		if not bool(target["ok"]):
			return target
	for other: Dictionary in device.rules:
		if int(other["id"]) != rule_id and FirewallRule.same(other, rule):
			return _refuse(sim, "RULE_EXISTS", "RULE_EXISTS", "port", {})
	return {"ok": true}


## Whether the router can be told this way. `id` is the route it is written over, 0 for a new one.
static func check_route(sim: NetworkSim, device_id: String, id: int, to_text: String, mask_text: String, via_text: String, distance: int) -> Dictionary:
	var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
	var room: int = sim.routes_for(device.model)
	if room == 0:
		return _refuse(sim, "NO_ROUTES", "NO_ROUTES", "", {"device": device.name})
	if id != 0 and Routes.with_id(device, id).is_empty():
		return _refuse(sim, "UNKNOWN_ROUTE", "UNKNOWN_ROUTE", "", {})
	if id == 0 and device.routes.size() >= room:
		return _refuse(sim, "TOO_MANY_ROUTES", "TOO_MANY_ROUTES", "", {"device": device.name, "max": room})
	if to_text.is_empty():
		return _refuse(sim, "BAD_ADDRESS", "ROUTE_TO_EMPTY", "to", {})
	var to: int = Ip.parse(to_text)
	if to < 0 or (to != 0 and not Ip.is_unicast(to)):
		return _refuse(sim, "BAD_ADDRESS", "ROUTE_TO_FORMAT", "to", {"value": to_text})
	if mask_text.is_empty():
		return _refuse(sim, "BAD_MASK", "BAD_MASK_EMPTY", "mask", {})
	var mask: int = Ip.parse(mask_text)
	if mask < 0 or (mask == 0) != (to == 0) or (mask != 0 and not Ip.is_valid_mask(mask)):
		return _refuse(sim, "BAD_MASK", "ROUTE_MASK_ALL" if to == 0 or mask == 0 else "BAD_MASK_FORMAT", "mask", {"value": mask_text})
	if not Routes.is_network(to, mask):
		return _refuse(sim, "BAD_ADDRESS", "ROUTE_TO_INSIDE", "to", {"value": to_text, "network": Ip.to_text(Ip.network_of(to, mask))})
	for net: RouterNet in device.nets:
		if net.mask == mask and net.holds(to):
			return _refuse(sim, "OVERLAPS", "ROUTE_OWN_NETWORK", "to", {"range": net.range_text(), "device": device.name})
	var outside: Array = [sim.port_address(device_id + "/" + NetworkSim.WAN), sim.port_mask(device_id + "/" + NetworkSim.WAN)]
	if int(outside[0]) < 0 and device.wan_mode == "auto":
		outside = Array(sim.network_outside(device_id))
	if int(outside[0]) >= 0 and int(outside[1]) == mask and Ip.same_network(int(outside[0]), to, mask):
		return _refuse(sim, "OVERLAPS", "ROUTE_INTERNET_NETWORK", "to", {"range": Ip.range_text(to, mask), "device": device.name})
	var next: Dictionary = _check_next_router(sim, device, via_text, outside)
	if not bool(next["ok"]):
		return next
	if distance < Routes.LEAST or distance > Routes.MOST:
		return _refuse(sim, "BAD_DISTANCE", "BAD_DISTANCE", "distance", {"min": Routes.LEAST, "max": Routes.MOST})
	if mask == 0 and distance == sim.default_distance(device) and device.wan_mode != "none":
		return _refuse(sim, "ROUTE_EXISTS", "ROUTE_LIKE_LINE", "distance", {"device": device.name})
	var twin: Dictionary = Routes.twin_of(device, to, mask, distance, id)
	if not twin.is_empty():
		return _refuse(sim, "ROUTE_EXISTS", "ROUTE_EXISTS", "distance", {"via": Ip.to_text(int(twin["via"])), "distance": distance})
	return {"ok": true}


## Whether a route can lead through this address: another router's, on one of the networks this one is on itself. `outside` is
## [address, mask] on the internet side, with -1 for none.
static func _check_next_router(sim: NetworkSim, device: NetworkSim.SimDevice, text: String, outside: Array) -> Dictionary:
	if text.is_empty():
		return _refuse(sim, "BAD_GATEWAY", "ROUTE_VIA_EMPTY", "via", {})
	var via: int = Ip.parse(text)
	if via < 0 or not Ip.is_unicast(via):
		return _refuse(sim, "BAD_GATEWAY", "ROUTE_VIA_FORMAT", "via", {"value": text})
	var sides: Array = sim.set_nets(device).map(func(net: RouterNet) -> Array: return [net.ip, net.mask])
	if int(outside[0]) >= 0:
		sides.append(outside)
	var ranges: PackedStringArray = PackedStringArray()
	for side: Array in sides:
		var address: int = int(side[0])
		var mask: int = int(side[1])
		if via == address and (side != outside or sim.port_address(device.id + "/" + NetworkSim.WAN) == via):
			return _refuse(sim, "BAD_GATEWAY", "ROUTE_VIA_OWN", "via", {"value": text, "device": device.name})
		if Ip.same_network(address, via, mask):
			if via == Ip.network_of(via, mask) or via == Ip.broadcast_of(via, mask):
				return _refuse(sim, "BAD_GATEWAY", "ROUTE_VIA_NOBODY", "via", {"value": text, "first": Ip.to_text(Ip.network_of(via, mask) + 1), "last": Ip.to_text(Ip.broadcast_of(via, mask) - 1)})
			return {"ok": true}
		ranges.append(Ip.range_text(address, mask))
	return _refuse(sim, "OFF_NETWORK", "ROUTE_VIA_OFF_NETWORKS", "via", {"value": text, "device": device.name, "ranges": ", ".join(ranges)})


## Whether a rule can lead to this address: one on any of the router's inside networks, not its own.
static func _check_rule_target(sim: NetworkSim, device: NetworkSim.SimDevice, text: String) -> Dictionary:
	if text.is_empty():
		return _refuse(sim, "BAD_ADDRESS", "RULE_TO_EMPTY", "to_ip", {})
	var value: int = Ip.parse(text)
	if value < 0:
		return _refuse(sim, "BAD_ADDRESS", "RULE_TO_FORMAT", "to_ip", {"value": text})
	var ranges: PackedStringArray = PackedStringArray()
	for net: RouterNet in device.nets:
		if value == net.ip:
			return _refuse(sim, "BAD_ADDRESS", "RULE_TO_ROUTER", "to_ip", {"value": text})
		if value >= net.lowest() and value <= net.highest():
			return {"ok": true}
		ranges.append(net.range_text())
	if device.nets.size() > 1:
		return _refuse(sim, "OFF_NETWORK", "RULE_TO_OFF_NETWORKS", "to_ip", {"value": text, "ranges": ", ".join(ranges)})
	return _refuse(sim, "OFF_NETWORK", "RULE_TO_OFF_NETWORK", "to_ip",
			{"value": text, "first": Ip.to_text(device.nets[0].lowest()), "last": Ip.to_text(device.nets[0].highest())})


## Whether a router with this address on a network can hand out this range there. Returns
## {"code": ""} when it can, otherwise {"code", "key", "field", "values"}.
static func check_range(ip: int, mask: int, first: int, last: int) -> Dictionary:
	var lowest: int = Ip.network_of(ip, mask) + 1
	var highest: int = Ip.broadcast_of(ip, mask) - 1
	for field: String in ["first", "last"]:
		var value: int = first if field == "first" else last
		if value < lowest or value > highest:
			return {"code": "OFF_NETWORK", "key": "RANGE_OFF_NETWORK", "field": field,
					"values": {"value": Ip.to_text(value), "first": Ip.to_text(lowest), "last": Ip.to_text(highest)}}
	if last < first:
		return {"code": "BAD_RANGE", "key": "RANGE_BACKWARDS", "field": "last",
				"values": {"first": Ip.to_text(first), "last": Ip.to_text(last)}}
	if ip >= first and ip <= last:
		return {"code": "BAD_RANGE", "key": "RANGE_HOLDS_ROUTER", "field": "first", "values": {"value": Ip.to_text(ip)}}
	return {"code": ""}


## Whether a machine can be for this customer: "" is nobody yet.
static func check_customer(sim: NetworkSim, customer: String) -> Dictionary:
	if customer.is_empty() or sim.firm.customers.has_written(customer) or Care.has_machine_for(sim, customer) or ShopDay.has_machine_for(sim.firm, customer):
		return {"ok": true}
	if not sim.firm.customers.has(customer):
		return _refuse(sim, "UNKNOWN_CUSTOMER", "UNKNOWN_CUSTOMER", "customer", {})
	return _refuse(sim, "NOT_WRITTEN", "NOT_WRITTEN", "customer", {"customer": sim.firm.customers.called(customer)})
