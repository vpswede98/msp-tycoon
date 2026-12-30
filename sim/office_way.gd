class_name OfficeWay
extends RefCounted
## Why the computer in the new office does not get in to the server's page: the first thing on the way that is wrong. What Jocke says about each is
## under "office_way" in data/site_steps.json.

## What he sees from where he sits in the garage. The rest is found with Why, or by asking him.
const SEEN: PackedStringArray = ["line_cable", "line_address", "line_wrong", "server_cable", "server_apart", "server_net", "server_off", "server_address"]


## {"id", and what the words about it name}. The id is one of SEEN, "rule_none", "rule_from", "rule_port", "rule_proto", "rule_outside", "rule_to", "rule_above" or "rule_above_all" for the
## rule that is meant for it, or "other" with the "title" and "check" of the try.
static func of(sim: NetworkSim) -> Dictionary:
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	var out: Dictionary = {"id": "", "rule_no": "", "rule_from": "", "rule_port": "", "rule_to": "", "above": "", "box": "", "port": "", "has": "", "gave": "", "title": "", "check": ""}
	if sim.device_of(sim.peer_of(gate.id + "/" + NetworkSim.WAN)) != "fibre":
		out["id"] = "line_cable"
		return out
	if sim.internet_address() < 0:
		out["id"] = "line_address"
		return out
	if IspLines.line_for(sim, sim.internet_address()) != NetworkSim.GARAGE:
		out.merge({"id": "line_wrong", "has": Ip.to_text(sim.internet_address()), "gave": Ip.to_text(IspLines.address_of(sim, NetworkSim.GARAGE))}, true)
		return out
	var at: int = meant(sim, gate)
	if at < 0:
		out["id"] = "rule_none"
		return out
	var rule: Dictionary = gate.rules[at]
	var page: int = sim.hosting.service_port("page")
	var inside: int = int(rule["to_port"]) if int(rule["to_port"]) > 0 else int(rule["port"])
	out.merge({"rule_no": str(at + 1), "rule_from": str(rule["from"]), "rule_port": str(inside), "rule_to": str(rule["to_ip"])}, true)
	out["id"] = _in_rule(sim, rule, inside, page)
	if out["id"] != "":
		return out
	var address: int = sim.port_address(gate.id + "/" + NetworkSim.WAN) if int(rule["outside"]) == 1 else gate.extra_ip
	if address < 0:
		out["id"] = "rule_outside"
		return out
	var port: int = int(rule["port"]) if int(rule["port"]) > 0 else page
	var first: Dictionary = FirewallRule.deciding(gate.rules, Ip.to_text(IspLines.address_of(sim, OutWork.OFFICE)), int(rule["outside"]), "tcp", port)
	if first != rule:
		# What the one above lets in goes on to a machine of its own, and must not be taken from it.
		var takes_all: bool = str(first["action"]) == FirewallRule.ALLOW and str(rule["from"]) == NetworkSim.ANY
		out.merge({"id": "rule_above_all" if takes_all else "rule_above", "above": str(gate.rules.find(first) + 1)}, true)
		return out
	out["id"] = _at_server(sim, gate, out)
	if out["id"] == "":
		var tried: Dictionary = sim.connect_port(OutWork.OFFICE_PC, address, port)
		out.merge({"id": "other", "title": str(tried["title"]), "check": str(tried["check"])}, true)
	return out


static func is_seen(way: Dictionary) -> bool:
	return SEEN.has(str(way.get("id", "")))


static func is_about_rule(way: Dictionary) -> bool:
	return str(way.get("id", "")).begins_with("rule_")


## The rule is right and stands in the wrong place. That is mended at the router: Jocke types in what a rule says, and cannot be told where it goes.
static func is_order(way: Dictionary) -> bool:
	return str(way.get("id", "")).begins_with("rule_above")


static func _in_rule(sim: NetworkSim, rule: Dictionary, inside: int, page: int) -> String:
	if not str(rule["from"]) in [NetworkSim.ANY, Ip.to_text(IspLines.address_of(sim, OutWork.OFFICE))]:
		return "rule_from"
	if not str(rule["proto"]) in [NetworkSim.ANY, "tcp"]:
		return "rule_proto"
	if not inside in [0, page]:
		return "rule_port"
	if sim.port_address(NetworkSim.SERVER_PORT) < 0:
		return "server_address"
	return "" if Ip.parse(str(rule["to_ip"])) == sim.port_address(NetworkSim.SERVER_PORT) else "rule_to"


static func _at_server(sim: NetworkSim, gate: NetworkSim.SimDevice, out: Dictionary) -> String:
	if sim.peer_of(NetworkSim.SERVER_PORT) == "":
		return "server_cable"
	var ids: Array[String] = LooseEnds.reached(sim, NetworkSim.SERVER)
	if not ids.has(gate.id):
		var box: String = LooseEnds.last_switch(sim, ids)
		out["box"] = DeviceNames.in_text(sim.device_name(box)) if box != "" else ""
		return "server_apart" if box != "" else "server_cable"
	for net: RouterNet in gate.nets:
		var ports: PackedStringArray = sim.net_ports(gate, net)
		if net.ip >= 0 and Ip.same_network(net.ip, sim.port_address(NetworkSim.SERVER_PORT), net.mask) and not Array(ports).any(func(name: String) -> bool: return sim.peer_of(gate.id + "/" + name) != ""):
			out["port"] = sim.port_label(gate, ports[0]) if not ports.is_empty() else ""
			return "server_net" if not ports.is_empty() else ""
	return "" if sim.hosting.power else "server_off"


## Nothing above it takes what it is for, and it is for an address the router has.
static func _is_first(gate: NetworkSim.SimDevice, rule: Dictionary, office: String, page: int) -> bool:
	if int(rule["outside"]) != 1 and gate.extra_ip < 0:
		return false
	return FirewallRule.deciding(gate.rules, office, int(rule["outside"]), "tcp", int(rule["port"]) if int(rule["port"]) > 0 else page) == rule


## The place in the list of the rule that is meant to let the office in, or -1: one that leads to the server, or is for the office's address, or
## is for the page's port and leads to nobody. One with nothing wrong in it goes first, then the one with most of it right. What lets everybody in to
## something else on the server, such as SSH, is meant for that.
static func meant(sim: NetworkSim, gate: NetworkSim.SimDevice) -> int:
	var best: int = -1
	var most: int = 0
	var office: String = Ip.to_text(IspLines.address_of(sim, OutWork.OFFICE))
	var page: int = sim.hosting.service_port("page")
	var others: Array = ["ssh", "web", "game"].map(func(id: String) -> int: return sim.hosting.service_port(id))
	for at: int in gate.rules.size():
		var rule: Dictionary = gate.rules[at]
		if str(rule["action"]) != FirewallRule.ALLOW:
			continue
		var to: int = Ip.parse(str(rule["to_ip"]))
		var inside: int = int(rule["to_port"]) if int(rule["to_port"]) > 0 else int(rule["port"])
		if str(rule["from"]) != office and int(rule["port"]) != page and inside in others:
			continue
		var right: int = 0
		if _in_rule(sim, rule, inside, page) in ["", "server_address"]:
			right += 20 if _is_first(gate, rule, office, page) else 10
		if to >= 0 and to == sim.port_address(NetworkSim.SERVER_PORT):
			right += 4
		if str(rule["from"]) == office:
			right += 4
		if int(rule["port"]) == page and not sim.hosting.machines().any(func(machine: NetworkSim.SimDevice) -> bool: return (machine.ports[machine.port_order[0]] as NetworkSim.SimPort).ip == to):
			right += 2
		if right > most:
			most = right
			best = at
	return best
