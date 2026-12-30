class_name XrayAlone
extends RefCounted
## Whether the X-ray computer is shut in: the treatment room gets its pictures, nothing else at the clinic gets anything there except for
## the pictures, and nothing at all comes in from the street. Only what gets there counts, never which settings were made. A thing that arrives and gets no answer has arrived.
##
## The pictures themselves, TCP 104, may be asked for by anybody inside.

const NEED := "pictures"
const PING := "ping"


static func machine() -> String:
	return str(Care.value("pictures")["to"])


## {"alone": all of it, "pictures_work": bool, "pictures_ok": {"ok", "code", "text"},
##  "gets_at": what gets there from inside, [{"from", "ask": "ping" or the port asked for, "port": the port it has at the computer, 0 for a ping,
##       "proto": "ping", "tcp" or "udp", "way": "switch", "router" or "cable", "through": the device where they meet, "answers", "code", "text"}],
##  "street": what gets there from outside, [{"from": the host, "ask", "proto", "port", "address"}],
##  "starts": what the X-ray computer itself can start something towards: ids of the clinic's things, and "internet". Nobody has asked for that to be
##       shut, so it is no part of "alone"}
static func judge(sim: NetworkSim) -> Dictionary:
	var before: CableLength.View = sim._links
	sim._links = CableLength.View.WORST
	var seen: Dictionary = SiteCheck.trace(sim, OutWork.CLINIC, NEED)
	sim._links = CableLength.View.BEST
	var out: Dictionary = {"pictures_ok": {"ok": str(seen["code"]) == "OK", "code": seen["code"], "text": seen["plain"]}, "gets_at": [], "street": [], "starts": []}
	var asks: Array = _asks(sim)
	var addresses: Array[int] = _addresses(sim)
	for from: Variant in Care.value("alone")["from"] as Array:
		(out["gets_at"] as Array).append_array(_from_inside(sim, str(from), asks, addresses))
	out["street"] = _from_the_street(sim, asks)
	out["starts"] = _starts(sim)
	sim._links = before
	out["pictures_work"] = str(seen["code"]) == "OK"
	out["alone"] = bool(out["pictures_work"]) and (out["gets_at"] as Array).is_empty() and (out["street"] as Array).is_empty()
	return out


## The addresses at the clinic that may lead there: its own, and the internet side of each router.
static func _addresses(sim: NetworkSim) -> Array[int]:
	var out: Array[int] = [SiteCheck._address(sim.dev(machine()))]
	for router: NetworkSim.SimDevice in CareDoor.routers(sim):
		for ip: int in [sim.port_address(router.id + "/" + NetworkSim.WAN), router.extra_ip]:
			if ip >= 0 and not out.has(ip):
				out.append(ip)
	return out


## What is tried, [{"proto", "port"}]: a ping, the ports that are asked about anyway, and every port that a rule or a list at the clinic speaks of.
## Where a rule opens all of them there is a last one that nobody has spoken of, since others above it can stop each of the rest.
static func _asks(sim: NetworkSim) -> Array:
	var tcp: Array[int] = CareDoor.ports_to_ask(sim)
	var udp: Array[int] = []
	var all: Dictionary = {}
	var named: Dictionary = {}
	for router: NetworkSim.SimDevice in CareDoor.routers(sim):
		for rule: Dictionary in router.rules:
			named[int(rule["port"])] = true
			if str(rule["action"]) != FirewallRule.ALLOW:
				continue
			for proto: String in ["tcp", "udp"]:
				if str(rule["proto"]) in [proto, NetworkSim.ANY] and int(rule["port"]) == 0:
					all[proto] = true
			if str(rule["proto"]) != "tcp" and int(rule["port"]) > 0 and not udp.has(int(rule["port"])):
				udp.append(int(rule["port"]))
		for net: RouterNet in router.nets:
			for to_id: int in net.only:
				for one: Dictionary in net.only[to_id]:
					var ports: Array[int] = tcp if str(one["proto"]) == "tcp" else udp
					named[int(one["port"])] = true
					if not ports.has(int(one["port"])):
						ports.append(int(one["port"]))
	var out: Array = [{"proto": PING, "port": 0}]
	out.append_array(tcp.map(func(port: int) -> Dictionary: return {"proto": "tcp", "port": port}))
	out.append_array(udp.map(func(port: int) -> Dictionary: return {"proto": "udp", "port": port}))
	var spare: int = 1024
	while named.has(spare):
		spare += 1
	for proto: String in all:
		out.append({"proto": proto, "port": spare, "spare": true})
	return out


## Whether it gets there, without asking about the answer: {"end": the device it ends at or "", "port": the port it has there, "hops"}.
static func _sends(sim: NetworkSim, from: String, address: int, ask: Dictionary) -> Dictionary:
	var own: int = SiteCheck._address(sim.dev(from))
	if own < 0 or address < 0:
		return {"end": "", "port": 0, "hops": []}
	var is_ping: bool = str(ask["proto"]) == PING
	var connection: Dictionary = {} if is_ping else {"proto": ask["proto"], "port": ask["port"], "at_port": ask["port"], "forwarded": []}
	var started: Array[String] = []
	var walked: Dictionary = sim._walk(from, own, address, PING if is_ping else "connection", false, [], started, connection)
	return {"end": str(walked["end_device"]) if str(walked["code"]) == "OK" else "", "port": int(connection.get("at_port", 0)), "hops": walked["hops"]}


## True when there is no more to learn from asking this one: the same port has got there already, or anything at all when it is the spare one.
static func _is_known(found: Array, ask: Dictionary) -> bool:
	if ask.has("spare"):
		return found.any(func(one: Dictionary) -> bool: return str(one["proto"]) != PING)
	return found.any(func(one: Dictionary) -> bool: return str(one["ask"]) == str(ask["port"]))


static func _is_pictures(ask: Dictionary, sent: Dictionary) -> bool:
	return str(ask["proto"]) == "tcp" and int(sent["port"]) == int(Care.value("pictures")["port"])


static func _from_inside(sim: NetworkSim, from: String, asks: Array, addresses: Array[int]) -> Array:
	var out: Array = []
	var asker: NetworkSim.SimDevice = sim.dev(from)
	var target: NetworkSim.SimDevice = sim.dev(machine())
	for ask: Dictionary in asks:
		if _is_known(out, ask):
			continue
		for address: int in addresses:
			var sent: Dictionary = _sends(sim, from, address, ask)
			if str(sent["end"]) != target.id or _is_pictures(ask, sent):
				continue
			var hops: Array = sent["hops"]
			var router: String = SiteCheck._passed_on_by(sim, hops)
			var line: Dictionary = {"from": from, "ask": PING if str(ask["proto"]) == PING else str(ask["port"]), "proto": ask["proto"], "port": int(sent["port"]), "way": "router" if router != "" else "switch",
					"through": router if router != "" else Wires.meeting(sim, from, target.id)}
			line["answers"] = _answers(sim, from, address, ask)
			line["code"] = ("SENT_ON_BY_ROUTER" if bool(line["answers"]) else "ARRIVES_WITHOUT_ANSWER") if router != "" else "SAME_NETWORK_AS_GUEST"
			line["text"] = _text(sim, str(line["code"]), asker, target, router)
			var ports: Array = ReachPorts.let_through(sim, from, address) if router != "" else []
			if not ports.is_empty() and bool(line["answers"]):
				line["code"] = "LET_IN_ON_PORTS"
				line["text"] = DeviceNames.fill(str(sim._site_texts["LET_IN_ON_PORTS"]), {"guest": asker.name, "to": target.name, "router": sim.device_name(router), "ports": ReachPorts.ports_text(sim, ports)})
			out.append(line)
			break
	if out.is_empty() and Wires.segment(sim, asker, asker.port_order[0]).any(func(entry: Dictionary) -> bool: return str(entry["device"]) == target.id and CableLength.first_fault(sim, entry, sim._links).is_empty()):
		# Other numbers, and the same cables. Whoever sits there only has to type in one of the others.
		out.append({"from": from, "ask": PING, "proto": PING, "port": 0, "way": "cable", "through": Wires.meeting(sim, from, target.id), "answers": false, "code": "SAME_CABLES_AS_GUEST",
				"text": _text(sim, "SAME_CABLES_AS_GUEST", asker, target, "")})
	return out


## Whether the answer comes back. The ping is asked without the time it takes, so nothing is drawn from the dice for it.
static func _answers(sim: NetworkSim, from: String, address: int, ask: Dictionary) -> bool:
	if str(ask["proto"]) != PING:
		return str(sim.connect_port(from, address, int(ask["port"]), str(ask["proto"]))["code"]) in ["OK", "PORT_CLOSED"]
	return str(sim._exchange(sim._blank_result(from, ""), sim._start_values(from, ""), from, address, "ping", "reply")["code"]) == "OK"


static func _text(sim: NetworkSim, code: String, from: NetworkSim.SimDevice, to: NetworkSim.SimDevice, router: String) -> String:
	var values: Dictionary = {"guest": from.name, "to": to.name, "router": sim.device_name(router) if router != "" else ""}
	values["why"] = DeviceNames.fill(str(sim._site_texts["no_gateway" if to.gateway < 0 else "answer_lost"]), values)
	return DeviceNames.fill(str(sim._site_texts[code]), values)


## Somebody nobody knows walks by, and Corvane, who was let in once.
static func _from_the_street(sim: NetworkSim, asks: Array) -> Array:
	var out: Array = []
	var address: int = CareDoor.clinic_address(sim)
	for from: String in [str(Care.value("strangers")["walks_by"]), str(Care.value("corvane")["host"])]:
		var found: Array = []
		for ask: Dictionary in asks:
			var sent: Dictionary = {} if _is_known(found, ask) else _sends(sim, from, address, ask)
			if str(sent.get("end", "")) == machine():
				found.append({"from": from, "ask": PING if str(ask["proto"]) == PING else str(ask["port"]), "proto": ask["proto"], "port": int(sent["port"]), "address": Ip.to_text(address)})
		out.append_array(found)
	return out


## An open port is enough: the walk is for anything at all.
static func _starts(sim: NetworkSim) -> Array:
	var own: NetworkSim.SimDevice = sim.dev(machine())
	var out: Array = (Care.value("alone")["from"] as Array).filter(func(id: Variant) -> bool: return str(SiteCheck._send(sim, own, SiteCheck._address(sim.dev(str(id))), {}).get("end_device", "")) == str(id))
	var line: NetworkSim.SimPort = sim.dev(NetworkSim.ISP).ports[NetworkSim.ISP_PORT]
	if str(_sends(sim, own.id, line.ip, {"proto": PING, "port": 0})["end"]) != "" or bool(sim.is_online(own.id)):
		out.append("internet")
	return out


# ---------------------------------------------------------------------------
# The picture program

## The address the program asks when it is not told anything else: the computer's own, or the way in that works.
static func asked_now(sim: NetworkSim) -> String:
	if sim.firm.care.pictures != "":
		return sim.firm.care.pictures
	var own: String = Ip.to_text(SiteCheck._address(sim.dev(machine())))
	var way: Dictionary = SiteCheck.trace(sim, OutWork.CLINIC, NEED)
	return str(way["target"]) if str(way["code"]) == "OK" and str(way["target"]) != "" else own


## The need "pictures" once an address stands in the program: something has to answer there, and it has to be the X-ray computer.
static func trace_pictures(sim: NetworkSim) -> Dictionary:
	var facts: Dictionary = Care.value("pictures")
	var address: int = Ip.parse(sim.firm.care.pictures)
	var from: String = str(facts["from"])
	var port: int = int(facts["port"])
	var result: Dictionary = sim.connect_port(from, address, port)
	var sent: Dictionary = CareDoor.sends(sim, from, address, port)
	if str(result["code"]) != "OK" or (str(sent["end"]) == str(facts["to"]) and int(sent["port"]) == port):
		return result
	# A rule can lead the question to another port, where something else answers.
	var values: Dictionary = sim._start_values(from, Ip.to_text(address))
	values.merge({"device": sim.device_name(str(sent["end"])), "door": TraceWords._door_text(sim, "tcp", port), "target": Ip.to_text(address)}, true)
	return sim._finish(result, "PORT_CLOSED", str(sent["end"]), "", values, "", false)


static func check_address(sim: NetworkSim, ip: String) -> Dictionary:
	if not sim.firm.care.has_come_to(Care.ALONE) or sim.place != OutWork.CLINIC:
		return NetCommand.refuse("NOT_NOW", sim.error_text("PICTURES_NOT_NOW"))
	if SiteTalk.is_shut_in(sim, str(Care.value("pictures")["from"])):
		return NetCommand.refuse("DOOR_SHUT", sim.error_text("DOOR_SHUT", {"device": sim.device_name(str(Care.value("pictures")["from"])), "place": Sites.called(sim, OutWork.CLINIC)}))
	var address: int = Ip.parse(ip)
	if address < 0 or address == Ip.parse("0.0.0.0") or address == Ip.parse("255.255.255.255"):
		return NetCommand.refuse("BAD_IP", sim.error_text("PICTURES_BAD"), "ip")
	if address == SiteCheck._address(sim.dev(str(Care.value("pictures")["from"]))):
		return NetCommand.refuse("BAD_IP", sim.error_text("PICTURES_OWN", {"ip": Ip.to_text(address)}), "ip")
	return NetCommand.accept()
