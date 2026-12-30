class_name ApartPlan
extends RefCounted
## What to do next to keep the customers' machines away from the firm's own PCs, worked out
## from what is set up now. It is a suggestion: any other way that ends the same is as good.
##
## Two ways lead there. When the server's port is an ordinary one, all of it moves to a VLAN
## of its own. When the port is a trunk, or a machine has a tag already, the machines move one
## at a time with a tag each, so that those who are done are left alone. A firm that moved its
## own PCs first goes on with those. It changes nothing.

const ROUTER := "router5"
const SERVER := "server"
const SWITCH := "switch"
const PCS: PackedStringArray = ["pc1", "pc2"]


## {"step": one of the "net_" steps, "for_whom": "servers" or "office", "vlan": the VLAN it is
## about or 0, "net": the router's network it is about or {}, "machine": or {}, "pc": an id or "",
## "line": what gets through, as in Apart, or {}, "rule", "customer", "tag": or 0,
## "link": how a port on the switch should be set, {"port", "mode", "vlan", "allowed"}, or {}}.
static func of(state: Dictionary) -> Dictionary:
	var found: Dictionary = state["firm"]["net"]
	var shared: Dictionary = {}
	for line: Dictionary in found["reaches"]:
		# By way of the router but inside one network is no different from the same wire.
		if shared.is_empty() and (str(line["way"]) == "switch" or str(line["from_net"]) == str(line["to_net"])):
			shared = line
	# Everything on the server is done from PC-1, so that one goes before anything else.
	if str(found["idle"]) == "office" and (shared.is_empty() or str(found["idle_pc"]) == str(state["devices"][PCS[0]]["name"])):
		return _own_pc(state, str(found["idle_pc"]))
	var server: Dictionary = state["devices"][SERVER]
	if not early(state).is_empty():
		return _separate(state, {})
	if not bool(found["page"]) and not misplaced(state, server, SERVER).is_empty():
		return _plan("net_page", {"net": misplaced(state, server, SERVER)})
	if not bool(found["page"]) and Guide.nets_near(state["devices"][ROUTER], SERVER).is_empty():
		# The Server window is a page on the server, and all that follows is done there.
		return _find_home(state, {})
	if not bool(found["page"]):
		var from: Dictionary = Guide.own_net(state, PCS[0])
		var to: Dictionary = Guide.own_net(state, SERVER)
		if not from.is_empty() and not to.is_empty() and int(from["id"]) != int(to["id"]) and not (from["reach"] as Array).has(to["id"]):
			# The right tick taken from the wrong one of the two.
			return _plan("net_open", {"line": {"from_net": from["called"], "to_net": to["called"]}, "for_whom": "office"})
	# One who is on the way is brought all the way before the next is touched.
	for machine: Dictionary in _customers_machines(state):
		if Guide.nets_near(state["devices"][ROUTER], str(machine["id"])).is_empty():
			return _find_home(state, machine)
	for machine: Dictionary in _customers_machines(state):
		if not misplaced(state, machine, str(machine["id"])).is_empty():
			return _plan("net_address", {"net": misplaced(state, machine, str(machine["id"])), "machine": machine, "customer": machine["customer"]})
	var lost: Dictionary = _lost_rule(state)
	if not lost.is_empty():
		return _plan("net_rules", lost)
	if not shared.is_empty():
		return _separate(state, shared)
	if not (found["reaches"] as Array).is_empty():
		return _plan("net_reach", {"line": found["reaches"][0]})
	var who: String = str(found["cut_off"][0]["customer"]) if not (found["cut_off"] as Array).is_empty() else ""
	return _plan("net_customer", {"customer": who})


## The first on the server that has got its address in the new network before the server has
## moved there, a machine or the server itself, or {}. That is a good order too: the network
## comes to the address, and nobody is told to put the old one back. It goes on being early when
## the network has come to the office's VLAN: the server still has to go to its own.
static func early(state: Dictionary) -> Dictionary:
	var vlan: int = vlan_of(state, SERVER)
	if vlan == 0 or not _office_vlans(state).has(vlan) or _goes_by_tags(state, {}):
		return {}
	for host: Dictionary in _customers_machines(state) + ([state["devices"][SERVER]] as Array[Dictionary]):
		if Ip.parse(str(_port_of(host)["ip"])) < 0:
			continue
		var near: Array[Dictionary] = Guide.nets_near(state["devices"][ROUTER], str(host.get("id", SERVER)))
		if not near.is_empty() and not near.any(func(net: Dictionary) -> bool: return _lives_in(host, net) and _used_by_office(state, net)):
			return host
	return {}


## The address the router should have for those who are early: the gateway they were given, or
## else the first address of their network. "" when the router has a network that is in the way.
static func early_gateway(state: Dictionary) -> String:
	var host: Dictionary = early(state)
	if host.is_empty():
		return ""
	var ip: int = Ip.parse(str(_port_of(host)["ip"]))
	var mask: int = Ip.mask_from_prefix(24)
	for other: Dictionary in state["devices"][ROUTER]["nets"]:
		if Ip.overlaps(ip, mask, Ip.parse(str(other["ip"])), Ip.parse(str(other["mask"]))):
			return ""
	var gateway: int = Ip.parse(str(host.get("gateway", "")))
	if gateway >= 0 and Ip.same_network(gateway, ip, mask) and gateway != ip:
		return Ip.to_text(gateway)
	var first: int = Ip.network_of(ip, mask) + 1
	return Ip.to_text(first if first != ip else first + 253)


static func _plan(step: String, more: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"step": step, "for_whom": "servers", "vlan": 0, "net": {}, "machine": {}, "pc": "", "line": {}, "rule": {}, "customer": "", "tag": 0, "link": {}, "lan": ""}
	out.merge(more, true)
	return out


# --- the parts of it ---

## Take the server, or this one machine on it, out of the PCs' VLAN.
static func _separate(state: Dictionary, line: Dictionary) -> Dictionary:
	var machine: Dictionary = {}
	for one: Dictionary in _customers_machines(state):
		if str(one["id"]) == str(line.get("machine", "")):
			machine = one
	var out: Dictionary = {}
	if _goes_by_tags(state, machine):
		out = _tag_for(state, machine)
	else:
		var road: Dictionary = _road(state, "servers", [vlan_of(state, SERVER)])
		if not road.is_empty():
			out = _plan("net_server", road)
	if out.is_empty():
		var vlan: int = _spare_vlan(state)
		out = _plan("net_vlan") if vlan == 0 else _lead_to(state, vlan, "servers")
		if str(out["step"]) == "net_link" and str(out["link"]["mode"]) == "access" and not _goes_by_tags(state, machine):
			# Both doors are named in that step.
			out["step"] = "net_server"
	out["line"] = line
	return out


## A machine that no network of the router's can be heard from, or {} for the server itself.
## The server has no tag, so when others on it have, the network has to come to its VLAN.
static func _find_home(state: Dictionary, machine: Dictionary) -> Dictionary:
	var vlan: int = int(machine["vlan"]) if _tag_means_something(state, machine) else vlan_of(state, SERVER)
	var out: Dictionary = {}
	var home: Dictionary = _untagged_home(state) if int(machine.get("vlan", 0)) > 0 else {}
	if not home.is_empty():
		# The port is an ordinary one and in the right VLAN already. Only the tag is in the way.
		return _plan("net_untag", {"machine": machine, "customer": machine["customer"], "vlan": home["vlan"], "net": home["net"]})
	if _goes_by_tags(state, machine):
		out = _tag_for(state, machine) if not machine.is_empty() else {}
	else:
		var road: Dictionary = _road(state, "servers", [vlan])
		if not road.is_empty():
			out = _plan("net_server", road)
	if out.is_empty():
		if not _knows(state, vlan) or _office_vlans(state).has(vlan):
			vlan = _spare_vlan(state)
		out = _plan("net_vlan") if vlan == 0 else _lead_to(state, vlan, "servers")
		if str(out["step"]) == "net_link" and vlan_of(state, SERVER) == 0 and not _tag_means_something(state, machine):
			out["step"] = "net_server"
	out["machine"] = machine
	return out


## The network that what has no tag on the server is in, when its port is an ordinary one:
## {"net", "vlan"}, or {} when there is none that is the servers' own.
static func _untagged_home(state: Dictionary) -> Dictionary:
	var port: String = _switch_port(state, SERVER + "/eth0")
	if port == "" or str(state["devices"][SWITCH]["ports"][port]["mode"]) != "access":
		return {}
	var vlan: int = vlan_of(state, SERVER)
	return _road(state, "servers", _all_vlans(state).filter(func(other: int) -> bool: return other != vlan))


## The office's own network when no cable brings it to the switch, or {}: somebody has pulled
## the one there was. {"net", "lan": a free port of it}.
static func _cut_loose(state: Dictionary, pc: String) -> Dictionary:
	for net: Dictionary in state["devices"][ROUTER]["nets"]:
		if int(net["id"]) != RouterNet.FIRST or not _lives_in(state["devices"][pc], net) or (net["ports"] as Array).is_empty():
			continue
		var free: String = ""
		for port_name: String in net["ports"]:
			if _switch_port(state, "%s/%s" % [ROUTER, port_name]) != "":
				return {}
			if free == "" and str(state["devices"][ROUTER]["ports"][port_name]["peer"]) == "":
				free = port_name
		return {"net": net, "lan": free} if free != "" else {}
	return {}


## The VLAN this PC is in. With its own cable out as well: the one the other PC is in, or 1.
static func _where_pcs_are(state: Dictionary, pc: String) -> int:
	for id: String in [pc, PCS[0], PCS[1]]:
		if vlan_of(state, id) > 0:
			return vlan_of(state, id)
	return 1


## One of the firm's own PCs that is not on the network.
static func _own_pc(state: Dictionary, pc_name: String) -> Dictionary:
	var pc: String = PCS[0]
	for id: String in PCS:
		if str(state["devices"][id]["name"]) == pc_name:
			pc = id
	var out: Dictionary = {}
	var near: Array[Dictionary] = Guide.nets_near(state["devices"][ROUTER], pc)
	if not near.is_empty():
		var net: Dictionary = near[0]
		for other: Dictionary in near:
			if _lives_in(state["devices"][pc], other) or (_used_by_servers(state, net) and not _lives_in(state["devices"][pc], net)):
				net = other
		out = _plan("net_own_pc", {"net": net, "vlan": vlan_of(state, pc)})
	elif not _cut_loose(state, pc).is_empty() and _port_in(state, _where_pcs_are(state, pc)) != "":
		var loose: Dictionary = _cut_loose(state, pc)
		var there: int = _where_pcs_are(state, pc)
		out = _plan("net_back", {"net": loose["net"], "vlan": there, "lan": loose["lan"], "link": _link(state, "", there, 0)})
	else:
		var road: Dictionary = _road(state, "office", _server_vlans(state))
		var vlan: int = vlan_of(state, pc)
		if not road.is_empty():
			out = _plan("net_own_pc", road)
		elif vlan > 0 and not _server_vlans(state).has(vlan):
			out = _lead_to(state, vlan, "office")
		else:
			road = _road(state, "", [])
			out = _plan("net_own_pc", road) if not road.is_empty() else _plan("net_router")
	out["for_whom"] = "office"
	out["pc"] = pc
	return out


## A network for this VLAN: one the router has and nobody lives in, with a cable that brings it
## there, or else a new one.
static func _lead_to(state: Dictionary, vlan: int, for_whom: String) -> Dictionary:
	var box: Dictionary = state["devices"][ROUTER]
	for tag: int in [vlan, 0]:
		for net: Dictionary in box["nets"]:
			if int(net["id"]) == RouterNet.FIRST or int(net["tag"]) != tag or not _is_free(state, net, for_whom):
				continue
			var linked: bool = bool(box["ports"][net["port"]]["link"])
			var port: String = _switch_port(state, "%s/%s" % [ROUTER, net["port"]])
			if linked and port == "":
				continue
			return _plan("net_link" if linked else "net_cable", {"for_whom": for_whom, "vlan": vlan, "net": net, "link": _link(state, port, vlan, tag)})
	return _plan("net_router", {"for_whom": for_whom, "vlan": vlan, "lan": _lan_into(state, vlan)})


## The router's port whose cable already goes to this VLAN and that has no network of its own
## yet, "lan2", or "". Until it has one, that cable carries the office's network in there.
static func _lan_into(state: Dictionary, vlan: int) -> String:
	var box: Dictionary = state["devices"][ROUTER]
	for net: Dictionary in box["nets"]:
		if int(net["id"]) != RouterNet.FIRST:
			continue
		for port_name: String in net["ports"]:
			var port: String = _switch_port(state, "%s/%s" % [ROUTER, port_name])
			if port != "" and int(state["devices"][SWITCH]["ports"][port]["vlan"]) == vlan:
				return port_name
	return ""


## A tag for a machine that brings it to a network of the router's: the one it has, then one
## that no other customer is in, then any. {} when there is none.
static func _tag_for(state: Dictionary, machine: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_worth: int = -1
	var port: String = _switch_port(state, SERVER + "/eth0")
	for known: Dictionary in state["devices"][SWITCH]["vlans"]:
		var vlan: int = int(known["id"])
		var road: Dictionary = _road(state, "servers", _all_vlans(state).filter(func(other: int) -> bool: return other != vlan))
		if road.is_empty() or vlan == _server_native(state):
			continue
		var alone: bool = not _customers_machines(state).any(func(other: Dictionary) -> bool:
			return str(other["id"]) != str(machine["id"]) and (road["net"]["near"] as Array).has(str(other["id"])))
		var worth: int = 2 if vlan == int(machine["vlan"]) else (1 if alone else 0)
		if worth > best_worth:
			best_worth = worth
			best = _plan("net_tag", {"machine": machine, "customer": machine["customer"], "tag": vlan, "vlan": vlan, "net": road["net"], "link": _link(state, port, vlan, vlan)})
	return best


## How a port on the switch should be set to carry this VLAN with this tag, or without one.
## What it carries already is left as it is. `port` "" is one that nothing is in yet.
static func _link(state: Dictionary, port: String, vlan: int, tag: int) -> Dictionary:
	var now: Dictionary = {"mode": "access", "vlan": 1, "allowed": []}
	if port == "" and tag > 0:
		now["vlan"] = _server_native(state)
	elif port != "":
		now = state["devices"][SWITCH]["ports"][port]
	var native: int = int(now["vlan"])
	if tag == 0 and str(now["mode"]) == "access":
		return {"port": port, "mode": "access", "vlan": vlan, "allowed": []}
	var allowed: Array = (now["allowed"] as Array).duplicate()
	if tag == 0:
		native = vlan
	else:
		if native == vlan:
			native = int((_all_vlans(state).filter(func(other: int) -> bool: return other != vlan) + [1])[0])
		if not allowed.has(vlan):
			allowed.append(vlan)
	allowed.erase(native)
	allowed.sort()
	return {"port": port, "mode": "trunk", "vlan": native, "allowed": allowed}


# --- what is where ---

## A network of the router's that can be heard in a VLAN where the other side is not:
## {"net", "vlan"}, or {}. `but` are VLANs that do not count. With `for_whom` "" any will do.
static func _road(state: Dictionary, for_whom: String, but: Array) -> Dictionary:
	for net: Dictionary in state["devices"][ROUTER]["nets"]:
		if (for_whom == "servers" and _used_by_office(state, net)) or (for_whom == "office" and _used_by_servers(state, net)):
			continue
		for vlan: int in _vlans_of_net(state, net):
			if not but.has(vlan) and not (for_whom == "servers" and _office_vlans(state).has(vlan)):
				return {"net": net, "vlan": vlan}
	return {}


## The VLANs in which this network can be heard and answered.
static func _vlans_of_net(state: Dictionary, net: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for port_name: String in net["ports"]:
		var port: String = _switch_port(state, "%s/%s" % [ROUTER, port_name])
		if port == "":
			continue
		var there: Dictionary = state["devices"][SWITCH]["ports"][port]
		if int(net["tag"]) == 0:
			out.append(int(there["vlan"]))
		elif str(there["mode"]) == "trunk" and (there["allowed"] as Array).any(func(id: Variant) -> bool: return int(id) == int(net["tag"])):
			out.append(int(net["tag"]))
	return out


## The port on the big switch that this cable end leads to, straight or through the small
## one, or "".
static func _switch_port(state: Dictionary, port_id: String) -> String:
	var devices: Dictionary = state["devices"]
	var peer: String = str(devices[port_id.get_slice("/", 0)]["ports"][port_id.get_slice("/", 1)]["peer"])
	if peer.begins_with(SWITCH + "/"):
		return peer.get_slice("/", 1)
	if peer.begins_with("switch8/"):
		for port_name: String in devices["switch8"]["ports"]:
			var on: String = str(devices["switch8"]["ports"][port_name]["peer"])
			if on.begins_with(SWITCH + "/"):
				return on.get_slice("/", 1)
	return ""


## The port on the big switch that this device has to itself, or "". The one that leads to the
## small switch has everybody there behind it.
static func _own_port(state: Dictionary, device_id: String) -> String:
	var peer: String = str(state["devices"][device_id]["ports"]["eth0"]["peer"])
	return peer.get_slice("/", 1) if peer.begins_with(SWITCH + "/") else ""


## The VLAN that what this device sends without a tag is in, or 0 when it is not on the switch.
static func vlan_of(state: Dictionary, device_id: String) -> int:
	var port: String = _switch_port(state, device_id + "/eth0")
	return int(state["devices"][SWITCH]["ports"][port]["vlan"]) if port != "" else 0


## The VLAN that what has no tag on the server is in. When its cable is not on the switch: the
## one it has to be in there to keep its own network.
static func _server_native(state: Dictionary) -> int:
	var vlan: int = vlan_of(state, SERVER)
	for net: Dictionary in state["devices"][ROUTER]["nets"]:
		var there: Array[int] = _vlans_of_net(state, net)
		if vlan == 0 and _lives_in(state["devices"][SERVER], net) and not there.is_empty():
			vlan = there[0]
	return maxi(vlan, 1)


static func _all_vlans(state: Dictionary) -> Array:
	return (state["devices"][SWITCH]["vlans"] as Array).map(func(known: Dictionary) -> int: return int(known["id"]))


static func _knows(state: Dictionary, vlan: int) -> bool:
	return _all_vlans(state).has(vlan)


## The VLANs the firm's own PCs are in, also those that one of the router's networks joins.
static func _office_vlans(state: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for pc: String in PCS:
		out.append(vlan_of(state, pc))
		for net: Dictionary in Guide.nets_near(state["devices"][ROUTER], pc):
			out.append_array(_vlans_of_net(state, net))
	return out


static func _server_vlans(state: Dictionary) -> Array[int]:
	var out: Array[int] = [vlan_of(state, SERVER)]
	for machine: Dictionary in _customers_machines(state):
		out.append(int(machine["vlan"]))
	return out


## A VLAN for the servers that none of the PCs is in, or 0. The one the server is in already
## comes first, then one that a cable from the router or a free network leads to, and then the
## newest. That the office's network still comes in there by a cable from the router does not
## make it the office's: that ends when the port gets a network of its own.
static func _spare_vlan(state: Dictionary) -> int:
	var best: int = 0
	var best_worth: int = -1
	for vlan: int in _all_vlans(state):
		if Array(PCS).any(func(pc: String) -> bool: return vlan_of(state, pc) == vlan) or (vlan_of(state, SERVER) == 0 and vlan == _server_native(state)):
			continue
		if vlan == vlan_of(state, SERVER) and _goes_by_tags(state, {}):
			continue
		var worth: int = 1 if _lan_into(state, vlan) != "" else 0
		if vlan == vlan_of(state, SERVER):
			worth = 2
		for net: Dictionary in state["devices"][ROUTER]["nets"]:
			if int(net["id"]) != RouterNet.FIRST and _is_free(state, net, "servers") and (int(net["tag"]) == vlan or _vlans_of_net(state, net).has(vlan)):
				worth = maxi(worth, 1)
		if worth >= best_worth:
			best = vlan
			best_worth = worth
	return best


## True when tags are used on the server already, or have to be. Then moving its whole port
## would cut off somebody who is done.
static func _goes_by_tags(state: Dictionary, machine: Dictionary) -> bool:
	var port: String = _switch_port(state, SERVER + "/eth0")
	if port != "" and str(state["devices"][SWITCH]["ports"][port]["mode"]) == "trunk":
		return true
	# On an ordinary port a tag only says something when the router has a network with it. Any
	# other was put there by mistake, and is taken off when the server is where it should be.
	return _tag_means_something(state, machine) or _customers_machines(state).any(func(other: Dictionary) -> bool: return _tag_means_something(state, other))


static func _tag_means_something(state: Dictionary, machine: Dictionary) -> bool:
	var tag: int = int(machine.get("vlan", 0))
	return tag > 0 and (state["devices"][ROUTER]["nets"] as Array).any(func(net: Dictionary) -> bool: return int(net["tag"]) == tag)


static func _customers_machines(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for machine: Dictionary in Guide.all_machines(state):
		if str(machine["customer"]) != "":
			out.append(machine)
	return out


static func _port_of(host: Dictionary) -> Dictionary:
	return host if host.has("ip") else host["ports"]["eth0"]


static func _lives_in(host: Dictionary, net: Dictionary) -> bool:
	return Guide._neighbours(net, _port_of(host))


static func _used_by_office(state: Dictionary, net: Dictionary) -> bool:
	return Array(PCS).any(func(pc: String) -> bool: return _lives_in(state["devices"][pc], net))


static func _used_by_servers(state: Dictionary, net: Dictionary) -> bool:
	return _lives_in(state["devices"][SERVER], net) or _customers_machines(state).any(func(machine: Dictionary) -> bool: return _lives_in(machine, net))


## True when this network can be led somewhere else without anybody losing it.
static func _is_free(state: Dictionary, net: Dictionary, for_whom: String) -> bool:
	if for_whom == "office":
		return not _used_by_servers(state, net)
	if not early(state).is_empty():
		# The server's port and the network's go to the VLAN together.
		return not _used_by_office(state, net)
	return not _used_by_office(state, net) and not _customers_machines(state).any(func(machine: Dictionary) -> bool:
		return _lives_in(machine, net) and (net["near"] as Array).has(str(machine["id"])))


## The network a host stands on when its address or its gateway does not belong there, or {}.
static func misplaced(state: Dictionary, host: Dictionary, id: String) -> Dictionary:
	var there: Array[Dictionary] = Guide.nets_near(state["devices"][ROUTER], id)
	for net: Dictionary in there:
		if _lives_in(host, net) and str(host.get("gateway", "")) == str(net["ip"]):
			return {}
	for net: Dictionary in there:
		if not _used_by_office(state, net):
			return net
	return there[0] if not there.is_empty() else {}


## The rule that decides for somebody who is cut off and leads to another address than the one
## their machine has: {"rule", "customer", "ip": where it should lead}, or {}.
static func _lost_rule(state: Dictionary) -> Dictionary:
	var box: Dictionary = state["devices"][ROUTER]
	for line: Dictionary in state["firm"]["net"]["cut_off"]:
		var customer: Dictionary = state["firm"]["customers"][line["customer"]]
		var machine: Dictionary = Guide.machine_of(state, str(line["customer"]))
		var outside: int = 1 if str(customer["name_ip"]) == str(box["wan"]["ip"]) else 2
		for door: Dictionary in customer["doors"]:
			var rule: Dictionary = FirewallRule.deciding(box["rules"], str(customer["home"]), outside, str(door["proto"]), int(door["port"]))
			if not machine.is_empty() and str(rule.get("action", "")) == FirewallRule.ALLOW and str(rule["to_ip"]) != str(machine["ip"]):
				return {"rule": rule, "customer": str(line["customer"]), "ip": str(machine["ip"])}
	return {}


# --- how it is said ---

## The words his lines need for this plan, beside those in Guide.net_values().
static func words(state: Dictionary, plan: Dictionary) -> Dictionary:
	var server_port: String = _own_port(state, SERVER)
	var pc: String = str(plan["pc"]) if str(plan["pc"]) != "" else PCS[0]
	var pc_port: String = _own_port(state, pc)
	var link: Dictionary = plan["link"]
	var server_door: String = "port " + server_port if server_port != "" else "a free port on the switch, with the server's cable in it"
	var ahead: Dictionary = early(state)
	return {
		"cable_text": "Its cable to %s is there already." % _vlan_text(state, int(plan["vlan"])) if str(plan["lan"]) != "" else "",
		"early": str(ahead.get("name", "")), "early_ip": str(_port_of(ahead)["ip"]) if not ahead.is_empty() else "",
		"for_whom": plan["for_whom"], "for_them": "your PCs" if str(plan["for_whom"]) == "office" else "the servers",
		"idle_pc": str(state["devices"][pc]["name"]) if str(plan["pc"]) != "" else "",
		"tag": str(int(plan["tag"])) if int(plan["tag"]) > 0 else "",
		"old_tag": str(int((plan["machine"] as Dictionary).get("vlan", 0))),
		"back_port": _port_in(state, int(plan["vlan"])),
		"vlan": str(int(plan["vlan"])) if int(plan["vlan"]) > 0 else "",
		"vlan_text": _vlan_text(state, int(plan["vlan"])),
		"tag_door": "port " + str(link["port"]) if str(link.get("port", "")) != "" else "a free port on the switch, with the server's cable in it,",
		"ports_text": _ports_text(state, plan, server_door), "link_port": str(link.get("port", "")), "port_should": _link_text(state, link),
		"server_door": server_door,
		"pc_place": _place_text(state, pc_port, int(plan["vlan"])),
	}


## The ports on the switch that should be in the VLAN of this plan and are not yet, of the
## server's and the one the router's cable for it goes to: "port 4", "port 4 and port 7".
static func _ports_text(state: Dictionary, plan: Dictionary, server_door: String) -> String:
	if str(plan["step"]) != "net_server":
		return server_door
	var out := PackedStringArray([server_door] if _own_port(state, SERVER) == "" else [])
	for port: String in [_own_port(state, SERVER), str((plan["link"] as Dictionary).get("port", ""))]:
		if port != "" and int(state["devices"][SWITCH]["ports"][port]["vlan"]) != int(plan["vlan"]) and not out.has("port " + port):
			out.append("port " + port)
	return " and ".join(out) if not out.is_empty() else server_door


## A port on the switch that has nothing in it: one in this VLAN, or else any ordinary one, or
## "". Then the PC is brought to where the cable is, afterwards.
static func _port_in(state: Dictionary, vlan: int) -> String:
	var any: String = ""
	for port: String in state["devices"][SWITCH]["ports"]:
		var there: Dictionary = state["devices"][SWITCH]["ports"][port]
		if str(there["peer"]) == "" and str(there["mode"]) == "access":
			if int(there["vlan"]) == vlan:
				return port
			any = port if any == "" else any
	return any


## Where a PC's cable goes, and what that port is.
static func _place_text(state: Dictionary, port: String, vlan: int) -> String:
	if vlan == 0:
		return "where it is now"
	return "%s, in %s" % ["port " + port if port != "" else "a free port on the switch", _vlan_text(state, vlan)]


static func _vlan_text(state: Dictionary, vlan: int) -> String:
	for known: Dictionary in state["devices"][SWITCH]["vlans"]:
		if int(known["id"]) == vlan and str(known["name"]) != "":
			return "VLAN %d (%s)" % [vlan, known["name"]]
	return "VLAN %d" % vlan if vlan > 0 else ""


## "an access port in VLAN 10 (Servers)", "a trunk with VLAN 1 without a tag, and VLANs 10 and 20 with one".
static func _link_text(state: Dictionary, link: Dictionary) -> String:
	if link.is_empty():
		return ""
	if str(link["mode"]) == "access":
		return "an access port in " + _vlan_text(state, int(link["vlan"]))
	var numbers: PackedStringArray = PackedStringArray((link["allowed"] as Array).map(func(id: Variant) -> String: return str(int(id))))
	var out: String = "a trunk with VLAN %d without a tag" % int(link["vlan"])
	return out if numbers.is_empty() else out + ", and VLAN%s " % ("" if numbers.size() == 1 else "s") + " and ".join(numbers) + " with one"
