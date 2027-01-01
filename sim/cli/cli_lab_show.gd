class_name CliLabShow
extends RefCounted
## What the show lines print on a box in network mode, and how what the state says of it is found by the names of its interfaces. Everything is made from
## how the box is set at that moment.

const NOTHING := "unassigned"
const POOL_NAME := "POOL%d"


# ---------------------------------------------------------------------------
# Interfaces

## The network of a router at this interface, as the state has it, or {}.
static func net_at(words: CliLabWords, box: Dictionary, it: Dictionary) -> Dictionary:
	for net: Dictionary in box.get("nets", []):
		if place_of(words, box, net) == it:
			return net
	return {}


## The interface that a network of a router is on.
static func place_of(words: CliLabWords, box: Dictionary, net: Dictionary) -> Dictionary:
	var id: int = int(net["id"])
	if bool(box.get("core", false)):
		return {"kind": "vlan", "number": id, "sub": 0} if id <= LabVlanIp.ALONE else {"kind": "port", "number": id - LabVlanIp.ALONE, "sub": 0}
	if id == RouterNet.FIRST:
		return {"kind": "port", "number": int(words.data["port"]["first"]), "sub": 0} if bool(box["routed"]) else {"kind": "vlan", "number": 1, "sub": 0}
	return {"kind": "sub" if int(net["tag"]) > 0 else "port", "number": words.number_of(str(net["port"])), "sub": int(net["tag"])}


## Its name by the number the state has for the network, 0 for the internet side.
static func name_by_id(words: CliLabWords, box: Dictionary, id: int) -> String:
	for net: Dictionary in box["nets"]:
		if int(net["id"]) == id:
			return words.called(place_of(words, box, net))
	return words.called({"kind": "port", "number": 0, "sub": 0})


## All of its interfaces, each port with the networks on it after it, and what is in a VLAN last.
static func all_places(words: CliLabWords, box: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var nets: Array = (box.get("nets", []) as Array).map(func(net: Dictionary) -> Dictionary: return place_of(words, box, net))
	var by_number: Callable = func(a: Dictionary, b: Dictionary) -> bool: return a["number"] < b["number"] if a["number"] != b["number"] else a["sub"] < b["sub"]
	nets.sort_custom(by_number)
	for number: int in CliLabTree.numbers(box.get("bundles", {})):
		out.append({"kind": "group", "number": number, "sub": 0})
	for at: int in (words.data["port"]["names"] as Array).size():
		var number: int = at + int(words.data["port"]["first"])
		out.append({"kind": "port", "number": number, "sub": 0})
		out.append_array(nets.filter(func(it: Dictionary) -> bool: return it["kind"] == "sub" and it["number"] == number))
	out.append_array(nets.filter(func(it: Dictionary) -> bool: return it["kind"] == "vlan"))
	var own: Dictionary = box.get("own", {})
	if not own.is_empty():
		out.append({"kind": "vlan", "number": int(own["vlan"]), "sub": 0})
	return out


# ---------------------------------------------------------------------------
# What it gives to others

## The ranges a router gives addresses from: {"id", "net", "name", "ip", "mask", "first", "last", "gateway", "dns"}. One that was set in the window of a
## network has the number of that network as "net", and the others 0.
static func pools(box: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for net: Dictionary in box["nets"]:
		if bool(net["dhcp"]["on"]):
			var number: int = Ip.network_of(Ip.parse(str(net["ip"])), Ip.parse(str(net["mask"])))
			var dns: String = str(box.get("name_server", ""))
			if dns == "":
				dns = str(box.get("dns", ""))
			out.append({"id": 0, "net": int(net["id"]), "name": str(net["called"]).replace(" ", "-"), "ip": Ip.to_text(number), "mask": net["mask"], "first": net["dhcp"]["first"],
					"last": net["dhcp"]["last"], "gateway": net["ip"], "dns": dns if dns != "" else net["ip"]})
	for given: Dictionary in box["gives"]:
		var one: Dictionary = {"net": 0}
		for key: String in ["id", "name", "ip", "mask", "first", "last", "gateway", "dns"]:
			one[key] = given[key]
		if str(one["name"]) == "":
			one["name"] = POOL_NAME % int(one["id"])
		out.append(one)
	return out


## The addresses that are never given: what has been typed in, and what a shorter range leaves out of its network.
static func spared(box: Dictionary) -> Array:
	var out: Array = (box["spared"] as Array).duplicate(true)
	for pool: Dictionary in pools(box):
		var ip: int = Ip.parse(str(pool["ip"]))
		var last: int = Ip.broadcast_of(ip, Ip.parse(str(pool["mask"]))) - 1
		for pair: Array in [[ip + 1, Ip.parse(str(pool["first"])) - 1], [Ip.parse(str(pool["last"])) + 1, last]]:
			var texts: Array = [Ip.to_text(pair[0]), Ip.to_text(pair[1])]
			if pair[0] <= pair[1] and not out.has(texts):
				out.append(texts)
	return out


# ---------------------------------------------------------------------------
# The settings

## The settings as the lines that make them.
static func config(words: CliLabWords, box: Dictionary, set_to: Dictionary, name: String) -> Array[String]:
	var is_switch: bool = box["kind"] == "switch"
	var is_core: bool = bool(box.get("core", false))
	var out: Array[String] = ["!", "hostname " + name, "!"]
	if set_to.has("secret"):
		out.append_array(["enable secret 5 " + str(set_to["secret"]), "!"])
	if not is_switch:
		_add_pools(out, box)
	if is_switch or is_core:
		for id: int in set_to["stp_off"]:
			out.append("no spanning-tree vlan %d" % id)
		for vlan: String in set_to.get("tree_first", {}):
			out.append("spanning-tree vlan %s priority %d" % [vlan, set_to["tree_first"][vlan]])
		for vlan: Dictionary in set_to["vlans"]:
			if int(vlan["id"]) != 1:
				_part(out)
				out.append("vlan %d" % int(vlan["id"]))
				if str(vlan["name"]) != "":
					out.append(" name " + str(vlan["name"]))
	for it: Dictionary in all_places(words, box):
		_part(out)
		out.append_array(interface(words, box, set_to, it))
	if not is_switch:
		_add_ospf(out, words, box)
		_part(out)
		out.append_array(CliLabLists.config(box))
		if not bool(box["routed"]):
			_part(out)
			out.append_array(CliLabLists.config_nat(words, box))
		_add_routes(out, box)
	elif str((box.get("own", {}) as Dictionary).get("gateway", "")) != "":
		_part(out)
		out.append("ip default-gateway " + str(box["own"]["gateway"]))
	_part(out)
	out.append("end")
	return out


static func _part(out: Array[String]) -> void:
	if out[-1] != "!":
		out.append("!")


static func _add_pools(out: Array[String], box: Dictionary) -> void:
	for pair: Array in spared(box):
		out.append("ip dhcp excluded-address " + (str(pair[0]) if pair[0] == pair[1] else "%s %s" % pair))
	for pool: Dictionary in pools(box):
		_part(out)
		out.append_array(["ip dhcp pool " + str(pool["name"]), " network %s %s" % [pool["ip"], pool["mask"]]])
		if str(pool["gateway"]) != "":
			out.append(" default-router " + str(pool["gateway"]))
		if str(pool["dns"]) != "":
			out.append(" dns-server " + str(pool["dns"]))
	_part(out)


static func _add_ospf(out: Array[String], words: CliLabWords, box: Dictionary) -> void:
	var its: Dictionary = (box.get("ospf", {}) as Dictionary).get("set", {})
	if int(its.get("process", 0)) == 0:
		return
	_part(out)
	out.append("router ospf %d" % int(its["process"]))
	if str(its["id"]) != "":
		out.append(" router-id " + str(its["id"]))
	for id: int in its["passive"]:
		out.append(" passive-interface " + name_by_id(words, box, id))
	for one: Dictionary in its["networks"]:
		out.append(" network %s %s area %d" % [one["ip"], one["wild"], one["area"]])
	if str(its["default"]) != "":
		out.append(" default-information originate" + (" always" if its["default"] == "always" else ""))


static func _add_routes(out: Array[String], box: Dictionary) -> void:
	_part(out)
	if box["wan"]["mode"] == "fixed" and str(box["wan"]["gateway"]) != "":
		out.append("ip route 0.0.0.0 0.0.0.0 " + str(box["wan"]["gateway"]))
	for route: Dictionary in box["routes"]:
		out.append("ip route %s %s %s%s" % [route["to"], route["mask"], route["via"], "" if int(route["distance"]) == Routes.LEAST else " %d" % int(route["distance"])])


## The lines about one interface.
static func interface(words: CliLabWords, box: Dictionary, set_to: Dictionary, it: Dictionary) -> Array[String]:
	var out: Array[String] = ["interface " + words.called(it)]
	if it["kind"] == "group":
		return CliLabTree.group_config(words, set_to, int(it["number"]))
	var net: Dictionary = net_at(words, box, it)
	if it["kind"] == "port" and (box["kind"] == "switch" or bool(box.get("core", false))):
		if net.is_empty():
			return CliShow.port_config(words, set_to, str(it["number"])) + CliLabTree.in_group(set_to, str(it["number"]))
		out.append(" no switchport")
	if box["kind"] == "switch":
		var own: Dictionary = box.get("own", {})
		out.append(" ip address %s %s" % [own["ip"], own["mask"]] if int(own.get("vlan", 0)) == int(it["number"]) else " no ip address")
		return out
	if not bool(box["routed"]) and it["kind"] == "port" and int(it["number"]) == 0:
		var wan: Dictionary = box["wan"]
		out.append({"auto": " ip address dhcp", "fixed": " ip address %s %s" % [wan["ip"], wan["mask"]]}.get(wan["mode"], " no ip address"))
		out.append_array(CliLabLists.at_interface(box, 0, true))
		return out
	if it["kind"] == "sub":
		out.append(" encapsulation dot1Q %d" % int(it["sub"]))
	if net.is_empty():
		# A port of a small router that has no network of its own belongs to Vlan1.
		if bool(box["routed"]) or it["kind"] != "port":
			out.append(" no ip address")
		return out
	out.append(" ip address %s %s" % [net["ip"], net["mask"]] if str(net["ip"]) != "" else " no ip address")
	out.append_array(CliLabLists.at_interface(box, int(net["id"]), not bool(box["routed"])))
	if str(net["relay"]) != "":
		out.append(" ip helper-address " + str(net["relay"]))
	var side: Dictionary = ((box.get("ospf", {}) as Dictionary).get("set", {}) as Dictionary).get("sides", {}).get(str(net["id"]), {})
	for pair: Array in [["cost", "cost"], ["hello", "hello-interval"], ["dead", "dead-interval"]]:
		if int(side.get(pair[0], 0)) > 0:
			out.append(" ip ospf %s %d" % [pair[1], side[pair[0]]])
	return out


# ---------------------------------------------------------------------------
# Tables

## The ports of a switch, where one that is in no VLAN is a routed one.
static func ports(words: CliLabWords, set_to: Dictionary, lit: Array[String]) -> Array[String]:
	var marked: Dictionary = set_to.duplicate(true)
	for port: String in marked["ports"]:
		if int(marked["ports"][port]["vlan"]) == 0:
			marked["ports"][port]["trunk"] = true
	var out: Array[String] = CliShow.ports(words, marked, lit)
	var at: int = 1
	for port: String in marked["ports"]:
		if int(marked["ports"][port]["vlan"]) == 0:
			out[at] = out[at].trim_suffix("trunk") + "routed"
		at += 1
	return out


static func interfaces(words: CliLabWords, box: Dictionary) -> Array[String]:
	var out: Array[String] = ["Interface".rpad(23) + "IP-Address".rpad(16) + "OK? Method " + "Status".rpad(22) + "Protocol"]
	for it: Dictionary in all_places(words, box):
		var net: Dictionary = net_at(words, box, it)
		var ip: String = str(net.get("ip", ""))
		var how: String = "manual"
		var ports: Array = net.get("ports", [])
		if it["kind"] == "port" and net.is_empty():
			ports = [words.port_of(int(it["number"]))]
			if box["kind"] == "nat_router" and not bool(box["routed"]) and int(it["number"]) == 0:
				ip = str(box["wan"]["ip"])
				how = "DHCP" if box["wan"]["mode"] == "auto" else how
		var up: bool = ports.any(func(port: String) -> bool: return bool(box["ports"][port]["lit"]))
		if box["kind"] == "switch" and it["kind"] == "vlan":
			ip = str(box["own"]["ip"])
			up = _is_carried(box, int(it["number"]))
		if it["kind"] == "group":
			up = CliLabTree.members(box["bundles"], int(it["number"])).any(func(port: String) -> bool: return box["grouped"][port]["how"] == LabBundle.IN)
		var status: String = "up" if up else "down"
		out.append((words.called(it).rpad(23) + (ip if ip != "" else NOTHING).rpad(16) + "YES " + (how if ip != "" else "unset").rpad(7) + status.rpad(22) + status))
	return out


## Whether some port with a light carries this VLAN of a switch.
static func _is_carried(box: Dictionary, vlan: int) -> bool:
	var set_to: Dictionary = CliShow.settings(box)
	return CliShow.known(set_to).has(vlan) and (box["ports"] as Dictionary).keys().any(func(port: String) -> bool:
		return bool(box["ports"][port]["lit"]) and (CliShow.carried(set_to["ports"][port]).has(vlan) if bool(set_to["ports"][port]["trunk"]) else int(set_to["ports"][port]["vlan"]) == vlan))


static func routes(words: CliLabWords, box: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.assign(words.say("codes").split("\n"))
	var way_out: String = ""
	var rows: Array[String] = []
	var before: String = ""
	for way: Dictionary in box["table"]:
		var to: String = "%s/%d" % [way["to"], Ip.prefix_length(Ip.parse(str(way["mask"])))]
		var where: String = name_by_id(words, box, int(way["net"]))
		if way["code"] == "C":
			rows.append("C".rpad(6) + "%s is directly connected, %s" % [to, where])
			rows.append("L".rpad(6) + "%s/32 is directly connected, %s" % [_own_ip(box, int(way["net"])), where])
			before = to
			continue
		var code: String = str(way["code"])
		if way["mask"] == "0.0.0.0":
			way_out = str(way["via"])
			code = "S*" if code == "S" else code
		var start: String = code.rpad(6) + to + " " if to != before else " ".repeat(6 + to.length() + 1)
		rows.append("%s[%d/%d] via %s%s" % [start, way["distance"], way["cost"], way["via"], "" if code.begins_with("S") else ", " + where])
		before = to
	if rows.is_empty():
		return [words.say("no_routes")]
	out.append_array(["", words.say("gateway_is", {"via": way_out}) if way_out != "" else words.say("gateway_none"), ""])
	out.append_array(rows)
	return out


static func _own_ip(box: Dictionary, id: int) -> String:
	for net: Dictionary in box["nets"]:
		if int(net["id"]) == id:
			return str(net["ip"])
	return str(box["wan"]["ip"])


static func neighbors(words: CliLabWords, box: Dictionary) -> Array[String]:
	var its: Dictionary = box["ospf"]
	if not bool(its["on"]):
		return [words.say("ospf_not_on").trim_prefix("% ").replace(" with that number", "")]
	if (its["neighbours"] as Array).is_empty():
		return [words.say("no_neighbors")]
	var out: Array[String] = ["Neighbor ID".rpad(16) + "Pri   " + "State".rpad(16) + "Dead Time   " + "Address".rpad(16) + "Interface"]
	for one: Dictionary in its["neighbours"]:
		var dead: int = int(one["dead"])
		out.append(str(one["id"]).rpad(16) + "  1   " + ("%s/%s" % [one["state"], one["role"]]).rpad(16) + ("%02d:%02d:%02d" % [dead / 3600, dead / 60 % 60, dead % 60]).rpad(12) + str(one["ip"]).rpad(16)
				+ name_by_id(words, box, int(one["net"])))
	return out


static func bindings(words: CliLabWords, box: Dictionary) -> Array[String]:
	var out: Array[String] = ["IP address".rpad(17) + "Client"]
	var all: Array = []
	for net: Dictionary in box["nets"]:
		all.append_array(net["dhcp"]["leases"])
	for given: Dictionary in box["gives"]:
		all.append_array(given["leases"])
	for lent: Dictionary in all:
		out.append(str(lent["ip"]).rpad(17) + str(lent["name"]))
	return out if out.size() > 1 else ([words.say("nobody_lent")] as Array[String])


## What came of a ping or a trace, as LabRouterAsk has it.
static func asked(words: CliWords, its: Dictionary) -> Array[String]:
	if its["kind"] == "trace":
		return _traced(words, its)
	var out: Array[String] = [words.say("sending", its)]
	match str(its["end"]):
		"ok":
			out.append_array(["!!!!!", words.say("rate_all")])
		"told":
			out.append_array(["U.U.U", words.say("rate_none"), words.say("ping_told", its)])
		"barred":
			out.append_array(["U.U.U", words.say("rate_none"), words.say("ping_barred", its)])
		"round":
			out.append(words.say("round"))
		"unknown":
			out.append_array(CliHelp.fold(words.say("unknown", its)))
		_:
			out.append_array([".....", words.say("rate_none")])
	return out


static func _traced(words: CliWords, its: Dictionary) -> Array[String]:
	var out: Array[String] = [words.say("tracing", its)]
	var hops: Array = its["hops"]
	for at: int in hops.size():
		out.append("%3d %s" % [at + 1, hops[at] if str(hops[at]) != "" else " *  *  *"])
	if str(its["end"]) == "barred" and not hops.is_empty():
		out[-1] += " !A"
	match str(its["end"]):
		"lost":
			if hops.is_empty() or str(hops[-1]) != "":
				out.append("%3d  *  *  *" % (hops.size() + 1))
			out.append(words.say("trace_silent"))
		"told":
			out.append(words.say("trace_told", its))
		"barred":
			out.append(words.say("trace_barred", its))
		"round":
			out.append(words.say("round"))
		"unknown":
			out.append_array(CliHelp.fold(words.say("unknown", its)))
	return out
