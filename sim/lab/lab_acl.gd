class_name LabAcl
extends RefCounted
## The access lists of a router on a sheet: what they let through, and where they stand.
##
## A list is read from the top, and the first line that fits decides. When none fits, the answer is no. It does nothing by itself: it has to be put on one
## of the router's networks, for what comes in there or for what goes out there. It has no memory, so an answer needs a line that fits it as well.
## A name that no list has lets everything through. What the router sends itself is never held up by a list on the way out.
##
## What each router has is in LabSim.lists: device id -> {"lists": [{"name", "extended", "lines": [as LabAclWords.read_kept() gives them]}], "at": {number of the
## network, 0 for the port to the internet: {"in": name, "out": name}}, "nat": the list that says whose addresses are changed, or "" for everybody's}.
## Where each rule comes from is in docs/NOTE_CHECKS.md.

const CODE := "BLOCKED_BY_LIST"
const SIDES: PackedStringArray = ["in", "out"]
const STEP := 10                       ## between the numbers of two lines
const LISTS_MOST := 16
const LINES_MOST := 32
const NAME_MOST := 24
const SEQ_MOST := 2147483647
const STANDARD_LAST := 99
const EXTENDED_LAST := 199
const LETTERS := "abcdefghijklmnopqrstuvwxyz"
const HELLO_TO := 0xE0000005           ## 224.0.0.5, where every router with OSPF listens
const ALL_NEAR := 0xFFFFFFFF
const UNREACHABLE := "unreachable"
const TIME_EXCEEDED := "time-exceeded"


static func blank() -> Dictionary:
	return {"lists": [], "at": {}, "nat": ""}


static func has_any(sim: LabSim, id: String) -> bool:
	return sim.lists.has(id)


## The list of this router with this name, or {}. Large and small letters are two names, as on a real one.
static func list_of(sim: LabSim, id: String, name: String) -> Dictionary:
	for one: Dictionary in (sim.lists.get(id, {}) as Dictionary).get("lists", []):
		if one["name"] == name:
			return one
	return {}


## 1 to 99 only look at who sends, and 100 to 199 at more. A name can be either.
static func can_be(name: String, extended: bool) -> bool:
	return not name.is_valid_int() or extended == (int(name) > STANDARD_LAST)


static func is_name(name: String) -> bool:
	if name.is_valid_int():
		return str(int(name)) == name and int(name) >= 1 and int(name) <= EXTENDED_LAST
	if name == "" or name.length() > NAME_MOST or not LETTERS.contains(name[0].to_lower()):
		return false
	for letter: String in name:
		if not (LETTERS.contains(letter.to_lower()) or (letter >= "0" and letter <= "9") or letter in ["-", "_"]):
			return false
	return true


# ---------------------------------------------------------------------------
# What gets through

## What a message is to a list: {"proto", "source", "dest", "from_port", "port", "back": it belongs to a connection that is there already, "icmp"}. A port that
## the computer has taken by itself is -1. `connection` is as in Walk._exchange().
static func message(sim: LabSim, what: String, returning: bool, source: int, dest: int, connection: Dictionary) -> Dictionary:
	var out: Dictionary = {"proto": "icmp", "source": source, "dest": dest, "from_port": -1, "port": -1, "back": returning, "icmp": ""}
	if sim.fault_word != "":
		out["icmp"] = sim.fault_word
		return out
	if connection.is_empty() and not what in ["question", "answer"]:
		out["icmp"] = "echo-reply" if returning else "echo"
		return out
	out["proto"] = str(connection.get("proto", "udp"))
	var port: int = int(connection.get("at_port", int(ReachPorts.NAMES["port"])))
	for changed: Dictionary in connection.get("forwarded", []) as Array:
		# On its way out again it has the port back that it was asked for on.
		if returning and int(changed["outside"]) == source:
			port = int(changed["port"])
	out["from_port" if returning else "port"] = port
	if out["proto"] == "udp" and port == LabDhcp.PORT:
		out["from_port"] = port  # a router and a server talk of addresses from the same port on both sides
		out["port"] = port
	return out


static func _is_who(who: Array, address: int) -> bool:
	var counts: int = Ip.FULL & ~int(who[1])
	return (int(who[0]) & counts) == (address & counts)


static func _is_port(ports: Array, port: int) -> bool:
	if ports.is_empty():
		return true
	if port < 0:
		return ports[0] <= LabAclWords.OWN_FROM and ports[1] == LabAclWords.HIGHEST
	return port >= ports[0] and port <= ports[1]


static func fits(rule: Dictionary, its: Dictionary) -> bool:
	return (rule["proto"] == "ip" or rule["proto"] == its["proto"]) and _is_who(rule["from"], its["source"]) and _is_who(rule["to"], its["dest"]) \
			and _is_port(rule["from_ports"], its["from_port"]) and _is_port(rule["ports"], its["port"]) and (rule["icmp"] == "" or rule["icmp"] == its["icmp"]) \
			and (not bool(rule["established"]) or bool(its["back"]))


## The first line of a list that fits, or {} when none does.
static func deciding(list: Dictionary, its: Dictionary) -> Dictionary:
	for line: Dictionary in list["lines"]:
		if fits(line["rule"], its):
			return line
	return {}


## What stops this at one of the router's networks, or {}: {"variant": "" for a line that says no and "end" when no line fits, "values"}.
static func stops(sim: LabSim, device: NetworkSim.SimDevice, net_id: int, side: String, its: Dictionary) -> Dictionary:
	if not sim.lists.has(device.id):
		return {}
	var name: String = str((sim.lists[device.id]["at"].get(net_id, {}) as Dictionary).get(side, ""))
	var list: Dictionary = list_of(sim, device.id, name)
	if list.is_empty():
		return {}
	var line: Dictionary = deciding(list, its)
	if not line.is_empty() and bool(line["allow"]):
		return {}
	return {"variant": "" if not line.is_empty() else "end", "values": {"list": name, "side": side, "where": place_name(sim, device, net_id),
			"line": "" if line.is_empty() else "%d %s" % [line["seq"], line["text"]], "packet": said(its)}}


static func place_name(sim: LabSim, device: NetworkSim.SimDevice, net_id: int) -> String:
	return sim.port_label(device, NetworkSim.WAN) if net_id == 0 else sim.net_of(device, net_id).called()


## The message in words: "ping from 10.0.1.5 to 10.0.2.5", "TCP from 10.0.1.5 to port 80 on 10.0.2.5".
static func said(its: Dictionary) -> String:
	var from: String = Ip.to_text(its["source"])
	var to: String = Ip.to_text(its["dest"])
	match str(its["proto"]):
		"icmp":
			return "%s from %s to %s" % [{"echo": "ping", "echo-reply": "answer to a ping"}.get(its["icmp"], "message"), from, to]
		"ospf":
			return "OSPF from " + from
	if int(its["from_port"]) >= 0:
		from = "port %d on %s" % [its["from_port"], from]
	if int(its["port"]) >= 0:
		to = "port %d on %s" % [its["port"], to]
	return "%s from %s to %s" % [str(its["proto"]).to_upper(), from, to]


## A computer that calls out for an address has none yet, and calls everybody. {} when a router hears it on this network.
static func stops_asking(sim: LabSim, router: NetworkSim.SimDevice, net: RouterNet) -> Dictionary:
	return stops(sim, router, net.id, "in", {"proto": "udp", "source": 0, "dest": ALL_NEAR, "from_port": 68, "port": LabDhcp.PORT, "back": false, "icmp": ""})


## Which of two routers has a list that keeps what the other says with OSPF out, and which list: {"router", "list"}, or {}. They first call to everybody who
## listens for it, and then talk to each other by address.
static func stops_hello(sim: LabSim, one: Dictionary, other: Dictionary) -> Dictionary:
	for pair: Array in [[one, other], [other, one]]:
		var hears: RouterNet = pair[0]["net"]
		var says: RouterNet = pair[1]["net"]
		for to: int in [HELLO_TO, hears.ip]:
			var barred: Dictionary = stops(sim, sim.dev(pair[0]["router"]), hears.id, "in", {"proto": "ospf", "source": says.ip, "dest": to, "from_port": -1, "port": -1, "back": false, "icmp": ""})
			if not barred.is_empty():
				return {"router": pair[0]["router"], "list": barred["values"]["list"]}
	return {}


## Whether the address of who sends this is changed on its way out to the internet.
static func is_changed(sim: LabSim, device: NetworkSim.SimDevice, its: Dictionary) -> bool:
	var name: String = nat_list(sim, device.id)
	if name == "":
		return true
	var line: Dictionary = deciding(list_of(sim, device.id, name), its)
	return not line.is_empty() and bool(line["allow"])


static func nat_list(sim: LabSim, id: String) -> String:
	return str((sim.lists.get(id, {}) as Dictionary).get("nat", ""))


## Every address that some list compares with, as [address, what of it counts], for LabCheck.
static func compared(sim: LabSim) -> Array:
	var out: Array = []
	for id: String in sim.lists:
		for list: Dictionary in sim.lists[id]["lists"]:
			for line: Dictionary in list["lines"]:
				for who: Array in [line["rule"]["from"], line["rule"]["to"]]:
					out.append([int(who[0]), Ip.FULL & ~int(who[1])])
	return out


# ---------------------------------------------------------------------------
# Setting it, and as plain values. Only LabAclCommand calls these, and whoever reads a sheet

## Whether a router can have these. As plain values each line is text, "10 permit tcp any any eq www", and one without a number goes last.
static func check(sim: LabSim, id: String, raw: Dictionary) -> Dictionary:
	if not sim.has_device(id) or sim.dev(id).kind != "nat_router":
		return LabCommand.no(sim, "LAB_ACL_NOT_HERE")
	if raw.is_empty():
		return {"ok": true}
	if not raw.get("lists", null) is Array or not raw.get("at", null) is Dictionary or not raw.get("nat", null) is String:
		return LabCommand.no(sim, "LAB_NOTHING")
	if (raw["lists"] as Array).size() > LISTS_MOST:
		return LabCommand.no(sim, "LAB_ACL_FULL", {"max": LISTS_MOST}, "line")
	var names: Array[String] = []
	for list: Variant in raw["lists"] as Array:
		var said_no: Dictionary = _check_list(sim, list, names)
		if not bool(said_no["ok"]):
			return said_no
		if not (list["lines"] as Array).is_empty():
			names.append(str(list["name"]))
	var device: NetworkSim.SimDevice = sim.dev(id)
	for number: Variant in raw["at"] as Dictionary:
		var net_id: int = LabSheet.whole(number) if not number is String else str(number).to_int() if str(number).is_valid_int() else -1
		if net_id < 0 or (sim.is_routed(device) if net_id == 0 else sim.net_of(device, net_id) == null) or not raw["at"][number] is Dictionary:
			return LabCommand.no(sim, "UNKNOWN_NET")
		for side: Variant in raw["at"][number] as Dictionary:
			var name: Variant = raw["at"][number][side]
			if not side is String or not SIDES.has(side) or not name is String or (str(name) != "" and not is_name(str(name))):
				return LabCommand.no(sim, "LAB_ACL_NAME", {"value": str(name).left(40), "max": NAME_MOST}, "line")
	if raw["nat"] != "":
		if sim.is_routed(device):
			return LabCommand.no(sim, "LAB_NO_INTERNET_SIDE", {"device": device.name})
		if not names.has(raw["nat"]):
			return LabCommand.no(sim, "LAB_ACL_NAT_NEEDS" if nat_list(sim, id) == raw["nat"] else "LAB_ACL_NAT_NONE", {"list": str(raw["nat"]).left(40)}, "nat")
	return {"ok": true}


static func _check_list(sim: LabSim, list: Variant, names: Array[String]) -> Dictionary:
	if not list is Dictionary or not (list as Dictionary).get("name", null) is String or not (list as Dictionary).get("extended", null) is bool or not (list as Dictionary).get("lines", null) is Array:
		return LabCommand.no(sim, "LAB_NOTHING")
	var name: String = list["name"]
	if not is_name(name) or names.has(name) or not can_be(name, list["extended"]):
		return LabCommand.no(sim, "LAB_ACL_NAME", {"value": name.left(40), "max": NAME_MOST}, "line")
	if (list["lines"] as Array).size() > LINES_MOST:
		return LabCommand.no(sim, "LAB_ACL_LONG", {"list": name, "max": LINES_MOST}, "line")
	var numbers: Dictionary = {}
	for text: Variant in list["lines"] as Array:
		var line: Dictionary = LabAclWords.read_kept(str(text), list["extended"]) if text is String and str(text).length() < 200 else {}
		if line.is_empty():
			return LabCommand.no(sim, "LAB_ACL_LINE", {"value": str(text).left(80)}, "line")
		if int(line["seq"]) > SEQ_MOST or (int(line["seq"]) > 0 and numbers.has(line["seq"])):
			return LabCommand.no(sim, "LAB_ACL_NUMBER", {"value": line["seq"], "list": name}, "line")
		numbers[line["seq"]] = true
		for ports: Array in [line["rule"]["from_ports"], line["rule"]["ports"]]:
			if not ports.is_empty() and ports[0] != ports[1] and ports[1] >= LabAclWords.OWN_FROM and not (ports[0] <= LabAclWords.OWN_FROM and ports[1] == LabAclWords.HIGHEST):
				return LabCommand.no(sim, "LAB_ACL_RANGE", {"first": LabAclWords.OWN_FROM, "last": LabAclWords.HIGHEST}, "line")
	return {"ok": true}


static func put(sim: LabSim, id: String, raw: Dictionary) -> void:
	sim.lists.erase(id)
	if raw.is_empty():
		return
	var out: Dictionary = blank()
	for list: Dictionary in raw["lists"]:
		var lines: Array[Dictionary] = []
		for text: String in list["lines"]:
			var line: Dictionary = LabAclWords.read_kept(text, list["extended"])
			if int(line["seq"]) == 0:
				var highest: int = 0
				for other: Dictionary in lines:
					highest = maxi(highest, int(other["seq"]))
				line["seq"] = highest + STEP
			lines.append(line)
		lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["seq"]) < int(b["seq"]))
		if not lines.is_empty():
			(out["lists"] as Array).append({"name": list["name"], "extended": list["extended"], "lines": lines})
	for number: Variant in raw["at"]:
		var its: Dictionary = {}
		for side: String in SIDES:
			if str((raw["at"][number] as Dictionary).get(side, "")) != "":
				its[side] = str(raw["at"][number][side])
		if not its.is_empty():
			out["at"][str(number).to_int()] = its
	out["nat"] = raw["nat"]
	if out != blank():
		sim.lists[id] = out


## A network that is gone takes its place for a list along.
static func tidy(sim: LabSim) -> void:
	for id: String in sim.lists.keys():
		var places: Dictionary = sim.lists[id]["at"]
		for number: int in places.keys():
			if number != 0 and sim.net_of(sim.dev(id), number) == null:
				places.erase(number)
		if sim.lists[id] == blank():
			sim.lists.erase(id)


## What this router has, as put() takes it, and as every screen reads it.
static func to_plain(sim: LabSim, id: String) -> Dictionary:
	var out: Dictionary = blank()
	if not sim.lists.has(id):
		return out
	for list: Dictionary in sim.lists[id]["lists"]:
		(out["lists"] as Array).append({"name": list["name"], "extended": list["extended"], "lines": (list["lines"] as Array).map(func(line: Dictionary) -> String: return "%d %s" % [line["seq"], line["text"]])})
	for number: int in sim.lists[id]["at"]:
		out["at"][str(number)] = (sim.lists[id]["at"][number] as Dictionary).duplicate()
	out["nat"] = sim.lists[id]["nat"]
	return out


# ---------------------------------------------------------------------------
# Changing one thing, for whoever sends all of it. Each gives back a new copy of `its`, as put() takes it

static func find(its: Dictionary, name: String) -> Dictionary:
	for list: Dictionary in its["lists"]:
		if list["name"] == name:
			return list
	return {}


## With one line more. Without a number it goes last. A line that is there already stays where it is.
static func with_line(its: Dictionary, name: String, extended: bool, text: String) -> Dictionary:
	var out: Dictionary = its.duplicate(true)
	var list: Dictionary = find(out, name)
	if list.is_empty():
		list = {"name": name, "extended": extended, "lines": []}
		(out["lists"] as Array).append(list)
	if not has_line(list, text):
		(list["lines"] as Array).append(text)
	return out


## Whether the list says this already, whatever number it has there.
static func has_line(list: Dictionary, text: String) -> bool:
	return (list.get("lines", []) as Array).any(func(line: String) -> bool: return bare(line) == bare(text))


## A line without its number.
static func bare(line: String) -> String:
	return line.substr(line.find(" ") + 1) if line.get_slice(" ", 0).is_valid_int() else line


## Without the line that has this number or says this. {} when there is none.
static func without_line(its: Dictionary, name: String, text: String) -> Dictionary:
	var out: Dictionary = its.duplicate(true)
	var list: Dictionary = find(out, name)
	var before: Array = list.get("lines", [])
	var left: Array = before.filter(func(line: String) -> bool: return line.get_slice(" ", 0) != text and bare(line) != text)
	if left.size() == before.size():
		return {}
	list["lines"] = left
	return out


static func without_list(its: Dictionary, name: String) -> Dictionary:
	var out: Dictionary = its.duplicate(true)
	out["lists"] = (out["lists"] as Array).filter(func(list: Dictionary) -> bool: return list["name"] != name)
	return out


## With this list at one of its networks, or with "" none.
static func with_place(its: Dictionary, net_id: int, side: String, name: String) -> Dictionary:
	var out: Dictionary = its.duplicate(true)
	var place: Dictionary = (out["at"] as Dictionary).get_or_add(str(net_id), {})
	place.erase(side)
	if name != "":
		place[side] = name
	if place.is_empty():
		(out["at"] as Dictionary).erase(str(net_id))
	return out
