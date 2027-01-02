class_name LabCheck
extends RefCounted
## Looks at a whole sheet: who reaches whom, and what is worth saying about it.
##
## everybody() tries every computer against every other, which takes a while with sixty of them. begin() and go_on() do the same a little at a
## time, on a sheet as it was when it began, so the screen can go on meanwhile.
##
## say() only says what has been tried or read on this very sheet. The first time something is found, it is what can be seen; when it is asked
## for again, where to look, and then why. The words are in data/lab_says.json.

const WORDS := "res://data/lab_says.json"
const ORDER: PackedStringArray = ["first", "then", "why"]
const AGAIN := "again"  # instead of beginning with where to look once more, for what may be just as somebody wants it
const FIRST := 1000  # what was tried last is told of before the rest, and what has been told to the end and may be meant after it
const MOST := 5  # said at once
const TRIED := 12  # networks that say() tries against each other

var answers: Array[Dictionary] = []
var tried: int = 0  # how many of them were sent. The rest are the same as one of these: see _find_twins()

var _sim: LabSim
var _hosts: PackedStringArray
var _kinds: Dictionary = {}  # computer -> what it has in common with its twins
var _known: Dictionary = {}  # kind of the one that asks + kind of the other -> {"from", "to", "answer"}
var _next: int = 0


# ---------------------------------------------------------------------------
# Everybody to everybody

## Every pair, in both directions: [{"from", "to", "code", "title", "at": the device where it stopped, or ""}].
static func everybody(sim: LabSim) -> Array:
	var all: LabCheck = begin(sim)
	while not all.go_on(1000000):
		pass
	return all.answers


## With `each`, every pair is really sent, also when it is the same as one before.
static func begin(sim: LabSim, each: bool = false) -> LabCheck:
	var out := LabCheck.new()
	out._sim = LabSim.new(1)
	out._sim.load_save(sim.to_save())
	out._hosts = hosts(out._sim)
	out._sim.hold_rings(true)
	Wires.remember(out._sim, true)
	if not each:
		out._find_twins()
	return out


## Goes on for about this many microseconds. Returns true when every pair has been tried.
func go_on(microseconds: int = 4000) -> bool:
	var stop: int = Time.get_ticks_usec() + microseconds
	var count: int = _hosts.size()
	while _next < count * count:
		var from: String = _hosts[_next / count]
		var to: String = _hosts[_next % count]
		_next += 1
		if from == to:
			continue
		answers.append(_answer(from, to))
		if Time.get_ticks_usec() >= stop:
			break
	return _next >= count * count


func _answer(from: String, to: String) -> Dictionary:
	var kind: String = "%s > %s" % [_kinds.get(from, from), _kinds.get(to, to)]
	if _known.has(kind):
		var one: Dictionary = _known[kind]
		var title: String = _said_of(one, to)
		if title != "":
			return (one["answer"] as Dictionary).merged({"from": from, "to": to, "title": title}, true)
	tried += 1
	var out: Dictionary = _pair(_sim, from, to)
	_known[kind] = {"from": from, "to": to, "answer": out}
	return out


## The title of an answer when it is about another one with this kind of address, or "" when it cannot be said without sending it: what stopped
## at one of the two, and a title with one of their names in it, is about those two.
func _said_of(one: Dictionary, to: String) -> String:
	var like: Dictionary = one["answer"]
	var title: String = like["title"]
	if like["code"] != "OK" and like["at"] in [one["from"], one["to"], ""] or title.contains(_sim.device_name(one["from"])) or title.contains(_sim.device_name(one["to"])) \
			or title.contains(Ip.to_text(address_of(_sim, one["from"]))):
		return ""
	var before: String = Ip.to_text(address_of(_sim, one["to"]))
	var rest: String = title.replace(before, "")
	if rest == title:
		return title
	# Another address in it can begin with the same digits.
	return "" if rest.count(".") > 0 else title.replace(before, Ip.to_text(address_of(_sim, to)))


## Computers that nothing on the sheet can tell apart: in ports of the same switch that are set the same, heard by the same and hearing the same, with the
## same mask and gateway, and with addresses that are on the same side of every mask there is. What one of them reaches the others reach as well, so in
## a room with twenty of them it is enough to try one. Everybody else is a kind of its own.
func _find_twins() -> void:
	var masks: Dictionary = {}  # [network, mask] of everything an address can be compared with
	for private: Array in [["169.254.0.0", "255.255.0.0"], ["10.0.0.0", "255.0.0.0"], ["172.16.0.0", "255.240.0.0"], ["192.168.0.0", "255.255.0.0"]]:
		masks[[Ip.parse(private[0]), Ip.parse(private[1])]] = true
	var holders: Dictionary = {}  # address -> how many have it
	var hears: Dictionary = {}  # who is asked for -> who hears them
	for id: String in _sim.ids():
		var device: NetworkSim.SimDevice = _sim.dev(id)
		for port: NetworkSim.SimPort in device.ports.values():
			_note_address(masks, holders, port.ip, port.mask)
		for net: RouterNet in device.nets:
			_note_address(masks, holders, net.ip, net.mask)
			for port_name: String in _sim.net_ports(device, net).slice(0, 1):
				_note_heard(hears, device, port_name, net)
		for way: Dictionary in device.routes:
			masks[[int(way["to"]), int(way["mask"])]] = true
			masks[[int(way["via"]), Ip.FULL]] = true
		for rule: Dictionary in device.rules:
			masks[[Ip.parse(str(rule["from"])), Ip.FULL]] = true
		for address: int in [device.gateway, device.wan_gateway, device.extra_ip]:
			masks[[address, Ip.FULL]] = true
		if device.kind == "nat_router" and not _sim.is_routed(device):
			_note_heard(hears, device, NetworkSim.WAN, null)
	for pair: Array in LabAcl.compared(_sim):
		masks[pair] = true
	for id: String in _hosts:
		var device: NetworkSim.SimDevice = _sim.dev(id)
		_note_heard(hears, device, _sim.own_port(device), null)
		if device.kind == "vm":
			_note_address(masks, holders, (device.ports[Hosting.PORT] as NetworkSim.SimPort).ip, (device.ports[Hosting.PORT] as NetworkSim.SimPort).mask)
			masks[[device.gateway, Ip.FULL]] = true
	for id: String in _hosts:
		var device: NetworkSim.SimDevice = _sim.dev(id)
		var port: NetworkSim.SimPort = device.ports[device.port_order[0]] if device.kind == "pc" else null
		if port == null or port.ip < 0 or port.cable_id < 0 or int(holders[port.ip]) > 1:
			continue
		var peer: String = _sim.peer_of(id + "/" + port.name)
		var hole: NetworkSim.SimPort = _sim.port_at(peer)
		var near: Array = Wires.segment(_sim, device, port.name).map(func(entry: Dictionary) -> String: return "%s/%s/%d" % [entry["device"], entry["port"], entry["net"]])
		near.append("%s/%s/0" % [id, port.name])
		near.sort()
		var heard: Array = (hears.get(id, []) as Array) + [id + "//0"]
		heard.sort()
		var sides: String = ""
		for one: Array in masks:
			sides += "1" if (port.ip & int(one[1])) == (int(one[0]) & int(one[1])) else "0"
		_kinds[id] = str([_sim.device_of(peer), hole.trunk, hole.vlan, hole.allowed, hole.shut, port.mask, device.gateway, _sim.get_by_itself(id), sides, near, heard])


static func _note_address(masks: Dictionary, holders: Dictionary, ip: int, mask: int) -> void:
	if ip >= 0:
		masks[[Ip.network_of(ip, mask), mask]] = true
		masks[[Ip.network_of(ip, mask), Ip.FULL]] = true
		masks[[Ip.broadcast_of(ip, mask), Ip.FULL]] = true
		holders[ip] = int(holders.get(ip, 0)) + 1


func _note_heard(hears: Dictionary, device: NetworkSim.SimDevice, port_name: String, net: RouterNet) -> void:
	for entry: Dictionary in Wires.segment(_sim, device, port_name, net):
		if not hears.has(entry["device"]):
			hears[entry["device"]] = []
		(hears[entry["device"]] as Array).append("%s//%d" % [device.id, net.id if net != null else 0])


## How far it has come, from 0 to 1.
func done() -> float:
	return 1.0 if _hosts.is_empty() else float(_next) / float(_hosts.size() * _hosts.size())


## Every computer, server and machine on a server.
static func hosts(sim: LabSim) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in sim.ids():
		if sim.device_kind(id) in ["pc", "server"]:
			out.append(id)
			for machine: NetworkSim.SimDevice in sim.hosting.machines(id):
				out.append(machine.id)
	return out


static func address_of(sim: LabSim, id: String) -> int:
	var device: NetworkSim.SimDevice = sim.dev(id)
	return (device.ports[sim.own_port(device)] as NetworkSim.SimPort).ip


static func _pair(sim: LabSim, from: String, to: String) -> Dictionary:
	var address: int = address_of(sim, to)
	if address < 0:
		return {"from": from, "to": to, "code": "NO_IP", "title": TraceWords._code_text(sim, "NO_IP", "title", {"device": sim.device_name(to)}), "at": to}
	var result: Dictionary = sim.ping(from, address)
	return {"from": from, "to": to, "code": result["code"], "title": result["title"], "at": where(result)}


## The device where something stopped, also when it was the answer that did. "" when nothing did.
static func where(result: Dictionary) -> String:
	for way: String in ["forward", "back"]:
		for hop: Dictionary in result.get(way, []):
			if not bool(hop["ok"]):
				return str(hop["device"])
	return "" if str(result["code"]) == "OK" else str(result.get("fail_device", ""))


# ---------------------------------------------------------------------------
# What to say

## [{"who": "jocke" or "zeb", "text", "about": [ids], "weight"}], the most important first. Asking again on the same sheet leads on to the next thing
## that can be said of each.
static func say(sim: LabSim) -> Array[Dictionary]:
	var words: Dictionary = OutWork.read_file(WORDS)
	var out: Array[Dictionary] = []
	var asked: Dictionary = {}
	for found: Dictionary in findings(sim).slice(0, MOST):
		var told: int = _next_of(sim, words, found)
		asked[found["key"]] = told
		out.append(_line_of(words, found, told))
	sim.asked = asked
	return out


## What the two of them put down when they are asked: the most important, and beside it something from the other one when that matters as well. What
## they keep to themselves begins from the start when its turn comes.
static func answer(sim: LabSim) -> Array[Dictionary]:
	var words: Dictionary = OutWork.read_file(WORDS)
	var out: Array[Dictionary] = []
	var asked: Dictionary = {}
	for found: Dictionary in findings(sim).slice(0, MOST):
		var told: int = _next_of(sim, words, found)
		var line: Dictionary = _line_of(words, found, told)
		if out.is_empty() or (out.size() == 1 and line["who"] != out[0]["who"] and int(found["weight"]) >= 30):
			out.append(line)
			asked[found["key"]] = told
		elif sim.asked.has(found["key"]):
			asked[found["key"]] = sim.asked[found["key"]]
	sim.asked = asked
	return out


## Which of its lines comes next: how far it has been told of, and one more.
static func _next_of(sim: LabSim, words: Dictionary, found: Dictionary) -> int:
	var told: int = int(sim.asked.get(found["key"], -1)) + 1
	if (words[found["what"]] as Dictionary).has(AGAIN):
		return told if told <= ORDER.size() else ORDER.size() - 1
	return told if told < ORDER.size() else 1  # from where to look, once more


static func _line_of(words: Dictionary, found: Dictionary, told: int) -> Dictionary:
	var line: Dictionary = words[found["what"]][ORDER[told] if told < ORDER.size() else AGAIN]
	return {"who": line["who"], "text": DeviceNames.fill(str(line["text"]), found["values"] as Dictionary).strip_edges(), "about": found["about"], "weight": found["weight"],
			"key": found["key"], "values": found["values"]}


## The first thing said of one of the findings, for when nobody has asked. Asking afterwards leads on from it.
static func first_line(sim: LabSim, found: Dictionary) -> Dictionary:
	var line: Dictionary = OutWork.read_file(WORDS)[found["what"]][ORDER[0]]
	sim.asked[found["key"]] = 0
	return {"who": line["who"], "text": DeviceNames.fill(str(line["text"]), found["values"] as Dictionary), "about": found["about"], "weight": found["weight"]}


## Everything there is to say, the most important first: [{"key", "what": which words, "values", "about", "weight"}]. What was sent last, by hand, and
## still doesn't get there, is before all else, when `with_tried`.
static func findings(sim: LabSim, with_tried: bool = true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all: PackedStringArray = hosts(sim)
	if sim.ids().is_empty():
		_add(sim, out, "EMPTY", [])
		return out
	sim.hold_rings(true)
	var kept: bool = Wires.remember(sim, true)
	for ring: Dictionary in LabRings.find(sim)["rings"]:
		_add(sim, out, str(ring["code"]), ring["devices"], LabRings.values(sim, ring))
	for id: String in sim.ids():
		_look_at_ports(sim, out, sim.dev(id))
	if not sim.ospf.is_empty():
		_look_at_ospf(sim, out)
	_look_at_groups(sim, out)
	var well: Array[String] = []
	for id: String in all:
		if _look_at_host(sim, out, sim.dev(id)):
			well.append(id)
	_try(sim, out, well)
	var tried_key: String = _look_at_tried(sim, out) if with_tried else ""
	_look_well(sim, out)
	var is_quiet: bool = out.all(func(found: Dictionary) -> bool: return int(found["weight"]) <= 30 and found["what"] != "ALL_WELL")
	if all.is_empty() and is_quiet:
		_add(sim, out, "NO_COMPUTER", [])
	elif well.size() == 1 and is_quiet:
		_add(sim, out, "ALONE", [well[0]], {"device": sim.device_name(well[0])})
	Wires.remember(sim, kept)
	sim.hold_rings(false)
	var words: Dictionary = OutWork.read_file(WORDS)
	var rank: Dictionary = {}
	for found: Dictionary in out:
		var is_over: bool = (words[found["what"]] as Dictionary).has(AGAIN) and int(sim.asked.get(found["key"], -1)) >= ORDER.size() - 1
		rank[found["key"]] = int(found["weight"]) + (-FIRST if is_over else FIRST if found["key"] == tried_key else 0)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rank[a["key"]] > rank[b["key"]] if rank[a["key"]] != rank[b["key"]] else str(a["key"]) < str(b["key"]))
	return out


## One thing of each kind about the same devices.
static func _add(sim: LabSim, out: Array[Dictionary], what: String, about: Array, values: Dictionary = {}) -> String:
	var key: String = what + " " + " ".join(about)
	if out.any(func(found: Dictionary) -> bool: return found["key"] == key):
		return key
	out.append({"key": key, "what": what, "values": values, "about": about.filter(func(id: String) -> bool: return sim.has_device(id)), "weight": int(OutWork.read_file(WORDS)[what]["weight"])})
	return key


## A device with nothing in any port, a routed port with a cable and no address, and an address in a VLAN that nothing leads to, when somebody has an
## address from that network.
static func _look_at_ports(sim: LabSim, out: Array[Dictionary], device: NetworkSim.SimDevice) -> void:
	var has_cable: bool = false
	for port_name: String in device.port_order:
		has_cable = has_cable or (device.ports[port_name] as NetworkSim.SimPort).cable_id >= 0
	if not has_cable and sim.ids().size() > 1:
		_add(sim, out, "LOOSE", [device.id], {"device": device.name})
	if not sim.is_routed(device):
		return
	for net: RouterNet in device.nets:
		var ports: PackedStringArray = sim.net_ports(device, net)
		if net.ip >= 0 and net.port == "" and LabVlanIp.is_core(device) and not sim.is_up(device, net) and _is_wanted(sim, net):
			_add(sim, out, "OWN_DARK" if device.knows(net.tag) else "OWN_GONE", [device.id], {"device": device.name, "address": Ip.to_text(net.ip), "vlan": sim.vlan_text(device, net.tag)})
		if net.ip < 0 and net.tag == 0 and ports.size() == 1 and (device.ports[ports[0]] as NetworkSim.SimPort).cable_id >= 0 \
				and not device.nets.any(func(other: RouterNet) -> bool: return other.ip >= 0 and sim.net_ports(device, other).has(ports[0])):
			_add(sim, out, "PORT_BARE_own" if LabVlanIp.is_core(device) else "PORT_BARE", [device.id], {"device": device.name, "port": sim.port_label(device, ports[0])})


## Routers that hear each other and both use OSPF, and still are no neighbours. When somebody has told one of them not to look for any there, or has
## not told it of that network at all, it can be meant: then it is only said when they do not hear of each other in some other way either.
static func _look_at_ospf(sim: LabSim, out: Array[Dictionary]) -> void:
	var map: Dictionary = sim._the_map()
	var roots: Dictionary = map["roots"]
	for root: String in map["unsure"]:
		var why: Dictionary = map["unsure"][root]
		_add(sim, out, "OSPF_AREAS" if str(why["variant"]) == "ospf_area" else "OSPF_SAME_ID", why["routers"], {"names": why["names"], "value": why["value"]})
	for router: String in roots:
		for way: Dictionary in sim.learned(sim.dev(router)):
			if way.has("unsure") and str(way["unsure"]["variant"]) == "ospf_default":
				_add(sim, out, "OSPF_DEFAULT", way["unsure"]["routers"], {"names": way["unsure"]["names"]})
	for two: Dictionary in map["apart"]:
		var pair: Array = [two["a"]["router"], two["b"]["router"]]
		var what: String = "OSPF_" + str(two["why"]).to_upper()
		if what == "OSPF_NET" or (what == "OSPF_PASSIVE" and roots[pair[0]] == roots[pair[1]]):
			continue
		_add(sim, out, what, pair, LabOspf.why_values(sim, two["a"], two["b"], two["why"]))
	for one: Dictionary in LabOspf.left_out(sim, map):
		var other: String = one["b"]
		if not roots.has(other) or roots[other] != roots[one["a"]["router"]]:
			_add(sim, out, "OSPF_LEFT_OUT", [one["a"]["router"], other], {"device": sim.device_name(one["a"]["router"]), "other": sim.device_name(other)})


## Ports that somebody has put in a group, and that do not count as one.
static func _look_at_groups(sim: LabSim, out: Array[Dictionary]) -> void:
	var joined: Dictionary = LabBundle.find(sim)
	var ends: Dictionary = {}  # switch and group -> {"values", "device", "others": {the port that stands for them: where they lead}}
	for port_id: String in joined["ports"]:
		var its: Dictionary = joined["ports"][port_id]
		var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
		var other: String = sim.device_of(its["peer"])
		var values: Dictionary = {"device": device.name, "port": sim.port_label(device, sim.port_name_of(port_id)).capitalize(), "group": its["group"], "other": sim.device_name(other) if other != "" else "",
				"like": sim.port_label(device, LabBundle.lowest(device, its["group"]))}
		if its["how"] == LabBundle.APART:
			_add(sim, out, "BUNDLE_APART", [device.id], values)
		elif its["why"] == "both_wait":
			var pair: Array = [device.id, other]
			pair.sort()
			_add(sim, out, "BUNDLE_WAIT", pair, values)
		elif its["why"] == "nobody":
			_add(sim, out, "BUNDLE_NOBODY", [device.id, other], values)
		elif its["how"] == LabBundle.IN:
			var end: Dictionary = ends.get_or_add("%s %d" % [device.id, its["group"]], {"values": values, "device": device.id, "others": {}})
			end["others"][joined["lead"][port_id]] = other
	for end: Dictionary in ends.values():
		var others: Array = []
		for other: String in (end["others"] as Dictionary).values():
			if not others.has(other):
				others.append(other)
		if others.size() > 1:
			var names: Array = others.map(func(id: String) -> String: return sim.device_name(id))
			_add(sim, out, "BUNDLE_SPLIT", [end["device"]] + others, (end["values"] as Dictionary).merged({"names": "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]]}))
		elif (end["others"] as Dictionary).size() > 1:
			_add(sim, out, "BUNDLE_TWO", [end["device"], others[0]], end["values"])


## Whether some computer on the sheet has an address from this network.
static func _is_wanted(sim: LabSim, net: RouterNet) -> bool:
	return Array(sim.ids()).any(func(id: String) -> bool: return sim.is_sender(id) and address_of(sim, id) >= 0 and net.holds(address_of(sim, id)))


## The router that has this address on some other piece of network than the one it was asked for on, or "".
static func _who_has(sim: LabSim, address: int) -> String:
	for id: String in sim.ids():
		if sim.device_kind(id) == "nat_router" and sim.dev(id).nets.any(func(net: RouterNet) -> bool: return net.ip == address):
			return id
	return ""


## What is wrong with a computer by itself. True when it is worth trying what it reaches.
static func _look_at_host(sim: LabSim, out: Array[Dictionary], device: NetworkSim.SimDevice) -> bool:
	var port: NetworkSim.SimPort = device.ports[sim.own_port(device)]
	var is_plugged: bool = port.cable_id >= 0 or device.kind == "vm"
	if not is_plugged or not sim._is_awake(device.id):
		return false
	var near: Array[Dictionary] = Wires.segment(sim, device, port.name)
	if not sim.stuck_at(device, port.name, null).is_empty():
		return false
	if port.ip < 0 or sim.get_by_itself(device.id):
		if device.auto:
			_look_at_question(sim, out, device, port)
		else:
			_add(sim, out, "NO_IP", [device.id], {"device": device.name})
		return false
	var how: String = sim.kept_how(device.id)
	if how != "":
		var by: String = sim.lender_of(device.id)
		if not out.any(func(found: Dictionary) -> bool: return found["what"] == LEASE[how] and found["values"]["other"] == by):
			_add(sim, out, LEASE[how], [device.id], {"device": device.name, "other": by, "address": Ip.to_text(port.ip)})
	elif device.auto:
		_look_at_givers(sim, out, device, port)
	var twins: Array[String] = sim._same_address(device, port)
	if not twins.is_empty():
		var both: Array[String] = [device.id]
		both.append_array(twins)
		both.sort()
		_add(sim, out, "DUPLICATE_IP", both, {"address": Ip.to_text(port.ip), "names": TraceWords._name_list(sim, both)})
		return false
	var routers: Array[Dictionary] = near.filter(func(entry: Dictionary) -> bool: return int(entry["net"]) > 0)
	for entry: Dictionary in near:
		var other: NetworkSim.SimDevice = sim.dev(str(entry["device"]))
		var its: Array = _side(sim, other, entry)
		if int(its[0]) < 0 or int(its[1]) == port.mask or not (Ip.same_network(port.ip, its[0], port.mask) or Ip.same_network(port.ip, its[0], its[1])):
			continue
		if int(entry["net"]) == 0 and not routers.is_empty() or other.outside:
			continue  # the router's mask is the one to go by
		var pair: Array[String] = [device.id, other.id]
		if int(entry["net"]) == 0:
			pair.sort()
		_add(sim, out, "MASK", pair, {"device": sim.device_name(pair[0]), "other": sim.device_name(pair[1]), "mask": Ip.to_text(port.mask if pair[0] == device.id else its[1]),
				"other_mask": Ip.to_text(its[1] if pair[0] == device.id else port.mask)})
		return false
	if device.gateway >= 0:
		var there: Array[Dictionary] = near.filter(func(entry: Dictionary) -> bool: return sim.answers_at(entry, device.gateway))
		var values: Dictionary = {"device": device.name, "gateway": Ip.to_text(device.gateway)}
		if there.is_empty():
			var elsewhere: String = _who_has(sim, device.gateway)
			if how == "" and elsewhere != "":
				_add(sim, out, "GATEWAY_ELSEWHERE", [device.id, elsewhere], values.merged({"other": sim.device_name(elsewhere)}))
			elif how == "":
				_add(sim, out, "GATEWAY_NOBODY", [device.id], values)
			return false
		if not NetworkSim.ROUTING_KINDS.has(sim.device_kind(str(there[0]["device"]))) and not sim.dev(str(there[0]["device"])).outside:
			_add(sim, out, "GATEWAY_HOST", [device.id, there[0]["device"]], values.merged({"other": sim.device_name(str(there[0]["device"]))}))
			return false
	else:
		for entry: Dictionary in routers:
			var net: RouterNet = sim.net_of(sim.dev(str(entry["device"])), int(entry["net"]))
			if net.holds(port.ip):
				_add(sim, out, "NO_GATEWAY", [device.id, entry["device"]], {"device": device.name, "other": sim.device_name(str(entry["device"])), "right": Ip.to_text(net.ip)})
				return false
	return true


## The address and mask that somebody on the same piece of network has there.
static func _side(sim: LabSim, other: NetworkSim.SimDevice, entry: Dictionary) -> Array:
	if int(entry["net"]) > 0:
		var net: RouterNet = sim.net_of(other, int(entry["net"]))
		return [net.ip, net.mask]
	var port: NetworkSim.SimPort = other.ports[str(entry["port"])]
	return [port.ip, port.mask]


## Which words of data/lab_says.json go with each reason for being given no address.
const NO_LEASE: Dictionary = {
	"vlan": "NO_LEASE_vlan", "gone": "NO_LEASE_vlan", "shut": "NO_LEASE_vlan", "no_relay": "NO_LEASE_no_relay", "relay_lost": "NO_LEASE_relay_lost",
	"relay_nobody": "NO_LEASE_relay_nobody", "relay_no_range": "NO_LEASE_no_range", "server_no_range": "NO_LEASE_no_range",
	"relay_no_way_back": "NO_LEASE_no_way_back", "full": "NO_LEASE_full", "server_bare": "NO_LEASE_server_bare", "dark": "NO_LEASE_dark", "barred": "NO_LEASE_barred",
	"no_giver": "NO_LEASE_no_giver",
}


## And with each reason for having one that it would not be given now.
const LEASE: Dictionary = {"gone": "LEASE_GONE", "off": "LEASE_OFF", "changed": "LEASE_CHANGED", "barred": "LEASE_BARRED"}


## Why this one was given no address. What is the fault of a server or a router is only told of once, whoever asks.
static func _look_at_question(sim: LabSim, out: Array[Dictionary], device: NetworkSim.SimDevice, port: NetworkSim.SimPort) -> void:
	var values: Dictionary = {"device": device.name}
	var reason: String = sim.why_no_lease(device, port, values)
	var what: String = str(NO_LEASE.get(reason, "NO_LEASE"))
	if NO_LEASE.has(reason) and not reason in ["vlan", "gone", "shut", "dark"]:
		for found: Dictionary in out:
			if found["what"] == what and ["router", "other", "network"].all(func(key: String) -> bool: return (found["values"] as Dictionary).get(key) == values.get(key)):
				return
	_add(sim, out, what, [device.id], values)


## Two that hand out addresses on the same network, when it matters which of them a computer listens to.
static func _look_at_givers(sim: LabSim, out: Array[Dictionary], device: NetworkSim.SimDevice, port: NetworkSim.SimPort) -> void:
	var well: Array[Dictionary] = LabDhcp.offers(sim, device, port.name).filter(func(offer: Dictionary) -> bool: return offer["net"] != null)
	for at: int in range(1, well.size()):
		var one: RouterNet = well[0]["net"]
		var other: RouterNet = well[at]["net"]
		if one == other or (Ip.network_of(one.ip, one.mask) == Ip.network_of(other.ip, other.mask) and one.mask == other.mask and _gateway_from(one) == _gateway_from(other) \
				and (one.dhcp_last < other.dhcp_first or other.dhcp_last < one.dhcp_first)):
			continue
		var both: Array[String] = [(well[0]["router"] as NetworkSim.SimDevice).id, (well[at]["router"] as NetworkSim.SimDevice).id]
		both.sort()
		_add(sim, out, "TWO_GIVERS", both, {"device": device.name, "names": TraceWords._name_list(sim, both)})
		return


static func _gateway_from(net: RouterNet) -> int:
	return (net as LabPool).gateway if net is LabPool else net.ip


## Tries one from each network against one from each other, where there is cable all the way between them.
static func _try(sim: LabSim, out: Array[Dictionary], well: Array[String]) -> void:
	var islands: Dictionary = _islands(sim)
	var ones: Array[String] = []
	var seen: Dictionary = {}
	var pairs: Array[Array] = []  # two on the same network, one pair from each
	for id: String in well:
		var device: NetworkSim.SimDevice = sim.dev(id)
		var port: NetworkSim.SimPort = device.ports[sim.own_port(device)]
		var near: Array = Wires.segment(sim, device, port.name).map(func(entry: Dictionary) -> String: return str(entry["device"]))
		near.append(id)
		near.sort()
		var kind: String = "%d %d %d %s" % [Ip.network_of(port.ip, port.mask), port.mask, device.gateway, near]
		if not seen.has(kind):
			seen[kind] = id
			ones.append(id)
		elif seen[kind] != "":
			pairs.append([seen[kind], id])
			seen[kind] = ""
	var tried: int = 0
	var failed: int = 0
	for i: int in mini(ones.size(), TRIED):
		var home: String = islands[_box(sim, ones[i])]
		for j: int in range(i + 1, mini(ones.size(), TRIED)):
			if islands[_box(sim, ones[j])] != home:
				# They may be meant to be apart. A router that has been told the way and has no cable there is another thing.
				var apart: Dictionary = sim.ping(ones[i], address_of(sim, ones[j]))
				if str(apart["code"]) == "NO_LINK" and sim.has_device(where(apart)) and not sim.dev(where(apart)).routes.is_empty():
					tried += 1
					failed += 1
					_tell(sim, out, apart, ones[i], sim.device_name(ones[j]), ones[j], address_of(sim, ones[j]))
				continue
			tried += 1
			var there: Dictionary = sim.ping(ones[i], address_of(sim, ones[j]))
			if str(there["code"]) == "OK":
				continue
			failed += 1
			if str(sim.ping(ones[j], address_of(sim, ones[i]))["code"]) != "OK":
				_tell(sim, out, there, ones[i], sim.device_name(ones[j]), ones[j], address_of(sim, ones[j]))
			else:
				_one_way(sim, out, there, ones[i], ones[j])
		if Array(sim.ids()).any(func(id: String) -> bool: return sim.device_kind(id) == "fibrebox" and islands[id] == home):
			tried += 1
			var outside: int = Ip.parse(str(sim.firm.isp_value("dns")))
			var result: Dictionary = sim.ping(ones[i], outside)
			if str(result["code"]) != "OK":
				failed += 1
				_tell(sim, out, result, ones[i], "the internet", "", outside)
	for pair: Array in pairs.slice(0, TRIED):
		tried += 1
		var next: Dictionary = sim.ping(pair[0], address_of(sim, pair[1]))
		if str(next["code"]) != "OK":
			failed += 1
			_tell(sim, out, next, pair[0], sim.device_name(pair[1]), pair[1], address_of(sim, pair[1]))
	for id: String in ones:
		if islands[_box(sim, id)] != islands[_box(sim, ones[0])]:
			_add(sim, out, "NO_CABLE", [ones[0], id], {"device": sim.device_name(ones[0]), "other": sim.device_name(id)})
			break
	_try_names(sim, out, ones)
	if tried > 0 and failed == 0:
		_add(sim, out, "ALL_WELL" if ones.size() <= TRIED else "SOME_WELL", [], {"count": TRIED})


## That all is well is only said when nothing else is wrong.
static func _look_well(_sim: LabSim, out: Array[Dictionary]) -> void:
	if out.any(func(found: Dictionary) -> bool: return int(found["weight"]) > 30):
		for at: int in range(out.size() - 1, -1, -1):
			if out[at]["what"] in ["ALL_WELL", "SOME_WELL"]:
				out.remove_at(at)


## A server here knows a name, and one from each network tries to look it up.
static func _try_names(sim: LabSim, out: Array[Dictionary], ones: Array[String]) -> void:
	var called: String = ""
	for id: String in sim.serves:
		if called == "" and sim._dev(id) != null and not (sim.serves[id]["names"] as Dictionary).is_empty():
			called = (sim.serves[id]["names"] as Dictionary).keys()[0]
	if called == "":
		return
	for id: String in ones.slice(0, TRIED):
		if sim.device_kind(id) != "pc":
			continue
		var result: Dictionary = sim.lookup(id, called)
		if str(result["code"]) != "OK" and not str(result.get("cause", "")) in MEANT:
			_tell_name(sim, out, result)


## What was sent last, when it still doesn't get there. Returns the key of what there is to say of it, or "".
static func _look_at_tried(sim: LabSim, out: Array[Dictionary]) -> String:
	if sim.tried.is_empty():
		return ""
	var result: Dictionary = sim.again(sim.tried)
	if result.is_empty() or str(result["code"]) == "OK":
		return ""
	if LabNames.CODES.has(str(result["code"])):
		return _tell_name(sim, out, result)
	var target: int = Ip.parse(str(result["target"]))
	var to: String = ""
	for id: String in hosts(sim):
		if address_of(sim, id) == target:
			to = id
	if to != "" and to != result["from"] and not str(result["code"]) in MEANT and str(sim.ping(to, address_of(sim, result["from"]))["code"]) == "OK":
		return _one_way(sim, out, result, result["from"], to)
	var before: int = out.size()
	var key: String = _tell(sim, out, result, result["from"], sim.device_name(to) if to != "" else str(result["target"]), to, target)
	if not key.begins_with("OTHER") and key != "":
		return key
	# What is wrong there by itself says more than that it stops there. A port that nobody listens on is about nothing else.
	var got_there: bool = where(result) == to and str(result["code"]) != "NO_RETURN_ROUTE"
	var fault: String = _fault_at(out, where(result)) if not got_there else ""
	if fault == "":
		return key
	if out.size() > before:
		out.pop_back()
	return fault


## The worst thing that is known to be wrong with this device by itself, or "".
static func _fault_at(out: Array[Dictionary], at: String) -> String:
	var worst: Dictionary = {}
	for found: Dictionary in out:
		if found["what"] != "OTHER" and int(found["weight"]) > 55 and (found["about"] as Array).has(at) and int(found["weight"]) > int(worst.get("weight", 0)):
			worst = found
	return str(worst.get("key", ""))


## Which words of data/lab_says.json go with what LabNames has found.
const NAMES: Dictionary = {"router": "NAME_ROUTER", "router_lent": "NAME_ROUTER", "none": "NAME_NONE", "none_lent": "NAME_NONE", "no_program": "NAME_NO_PROGRAM", "no_name_server": "NAME_NO_PROGRAM",
	"unknown": "NAME_UNKNOWN", "unknown_outside": "NAME_UNKNOWN"}
## What somebody can have set up just so.
const MEANT: PackedStringArray = ["BLOCKED_BETWEEN_NETWORKS", LabAcl.CODE]


## A name that could not be looked up. Returns the key of what there is to say of it.
static func _tell_name(sim: LabSim, out: Array[Dictionary], result: Dictionary) -> String:
	var from: String = result["from"]
	var found: Dictionary = result.get("look_up", {})
	var kind: String = found.get("kind", "")
	var values: Dictionary = {"from": sim.device_name(from), "name": result["name"], "dns": "", "know": ""}.merged(found.get("values", {}) as Dictionary, true)
	values.merge({"plain": result["plain"], "check": result["check"]}, true)
	var at: String = where(result)
	if kind in ["again", "again_none"]:
		# It is told of each that lends once, and this is the one it is about.
		for i: int in range(out.size() - 1, -1, -1):
			if out[i]["what"] == "LEASE_CHANGED" and out[i]["values"]["other"] == values["by"]:
				out.remove_at(i)
		return _add(sim, out, "LEASE_CHANGED", [from], {"device": sim.device_name(from), "other": values["by"], "address": Ip.to_text(address_of(sim, from))})
	if NAMES.has(kind):
		return _add(sim, out, NAMES[kind], [at, from] if at != from else [from], values)
	if str(result.get("cause", "")) in MEANT:
		return _add(sim, out, "NAME_APART", [at, from], values)
	var fault: String = _fault_at(out, at)
	return fault if fault != "" else _add(sim, out, "NAME_OTHER", [at, from], values)


## The thing on the sheet that this is, or that it is a machine on.
static func _box(sim: LabSim, id: String) -> String:
	var host: String = sim.host_of(id)
	return id if host.is_empty() else host


## Which devices have cable all the way between them: device -> the first of them.
static func _islands(sim: LabSim) -> Dictionary:
	var out: Dictionary = {}
	for id: String in sim.ids():
		if out.has(id):
			continue
		var queue: Array[String] = [id]
		out[id] = id
		while not queue.is_empty():
			var one: String = queue.pop_front()
			for port_name: String in sim.dev(one).port_order:
				var peer: String = sim.device_of(sim.peer_of(one + "/" + port_name)) if (sim.dev(one).ports[port_name] as NetworkSim.SimPort).cable_id >= 0 else ""
				if peer != "" and not out.has(peer):
					out[peer] = id
					queue.append(peer)
	return out


## The first one gets no answer from the other, and the other way round it works. That is what address translation and rules are for.
static func _one_way(sim: LabSim, out: Array[Dictionary], result: Dictionary, from: String, to: String) -> String:
	var at: String = where(result)
	return _add(sim, out, "ONE_WAY", [at, from, to].filter(func(id: String) -> bool: return sim.has_device(id)), {"from": sim.device_name(from), "to": sim.device_name(to), "at": sim.device_name(at)})


## Returns the key of what there is to say of it, or "" when something else says it already.
static func _tell(sim: LabSim, out: Array[Dictionary], result: Dictionary, from: String, to_name: String, to: String, target: int) -> String:
	var at: String = where(result)
	var hops: Array = (result["forward"] as Array) + (result.get("back", []) as Array)
	var last: String = str((hops[-1] as Dictionary)["key"]) if not hops.is_empty() else ""
	var values: Dictionary = {"from": sim.device_name(from), "to": to_name, "at": sim.device_name(at), "target": Ip.to_text(target), "check": result["check"], "text": result["text"]}
	var what: String = "OTHER"
	match str(result["code"]):
		"NO_ROUTE":
			what = "NO_ROUTE" if sim.is_routed(sim.dev(at)) or (sim.dev(at).ports[NetworkSim.WAN] as NetworkSim.SimPort).ip >= 0 or Ip.is_private(target) else "NO_WAY_OUT"
		"NO_RETURN_ROUTE":
			what = "NO_RETURN_ROUTE"
		"VLAN_MISMATCH":
			what = "VLAN"
		"PORT_SHUT":
			what = "PORT_SHUT"
			var bundles: Dictionary = sim.dev(at).bundles
			if bundles.keys().any(func(port_name: String) -> bool: return LabBundle.differs(sim.dev(at), port_name)):
				return ""  # the group has been told of
		"BLOCKED_BETWEEN_NETWORKS":
			what = "APART"
		"NO_GATEWAY":
			what = "TWO_NETWORKS" if to != "" and _hears(sim, from, to) else "OTHER"
		"NO_LINK":
			what = "NO_LINK" if sim.device_kind(at) == "nat_router" and at != from and not LabVlanIp.is_core(sim.dev(at)) else "OTHER"
		"GATEWAY_UNREACHABLE":
			var way: Dictionary = Routes.pick(sim, sim.dev(at), target) if sim.device_kind(at) == "nat_router" else {}
			if way.has("via"):
				what = "NEXT_ROUTER"
				values["next"] = Ip.to_text(int(way["via"]))
		"HOST_UNREACHABLE":
			if last == "too_many_hops":
				what = "ROUND"
			elif last == "HOST_UNREACHABLE" and to != "" and sim.device_kind(at) == "nat_router":
				what = "NOBODY"
				values["asked"] = Ip.to_text(target)
	if what in ["LOOP", "NOT_KNOWN"] or str(result["code"]) in [LabRings.LOOP, LabRings.NOT_KNOWN]:
		return ""  # the ring has been told of
	if last == LabAcl.CODE:
		var stop: Dictionary = hops[-1]["barred"]
		what = "LIST_BACK" if str(result["code"]) == "NO_RETURN_ROUTE" else "LIST" if str(stop["line"]) != "" else "LIST_END"
		values.merge(stop)
	# The same router with the same fault is told of once, however many ask.
	var key: String = "%s %s" % [what, at]
	if what in ["OTHER", "TWO_NETWORKS", "APART", "LIST", "LIST_END", "LIST_BACK"]:
		key += " %s %s" % [from, to]
	if out.any(func(found: Dictionary) -> bool: return found["key"] == key):
		return key
	var about: Array = []
	for id: String in [at, from, to]:
		if sim.has_device(id) and not about.has(id):
			about.append(id)
	out.append({"key": key, "what": what, "values": values, "about": about, "weight": int(OutWork.read_file(WORDS)[what]["weight"])})
	return key


## True when the two are on the same piece of network.
static func _hears(sim: LabSim, from: String, to: String) -> bool:
	var device: NetworkSim.SimDevice = sim.dev(from)
	return Wires.segment(sim, device, sim.own_port(device)).any(func(entry: Dictionary) -> bool: return str(entry["device"]) == to)
