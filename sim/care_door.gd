class_name CareDoor
extends RefCounted
## Corvane's way in to the X-ray computer, on the first evening. Stellan presses Connect once, and what comes of it is asked of the network.
## It is an occasion: once he has been in, nobody asks whether he still can.

const ROUTER := "nat_router"


static func facts() -> Dictionary:
	return Care.value("corvane")


## Stellan is on the telephone on the reception desk.
static func is_on_the_phone(sim: NetworkSim) -> bool:
	var care: Care = sim.firm.care
	return care.stage == Care.XRAY and care.has_said("eva_phone", "come") and not care.is_done(Care.XRAY)


## Whether what somebody sends gets to a device, without asking about the answer. "ask" is a TCP port, or 0 for a ping.
## Returns {"end": the device it ends at or "", "port": the port it has there, "hops"}.
static func sends(sim: NetworkSim, from: String, address: int, ask: int) -> Dictionary:
	var connection: Dictionary = {} if ask == 0 else {"proto": "tcp", "port": ask, "at_port": ask, "forwarded": []}
	var walked: Dictionary = SiteCheck._send(sim, sim.dev(from), address, connection)
	return {"end": str(walked.get("end_device", "")), "port": int(connection.get("at_port", 0)), "hops": walked.get("hops", [])}


## The clinic's address on the internet.
static func clinic_address(sim: NetworkSim) -> int:
	return Ip.parse(str(sim.firm.lines[OutWork.CLINIC]["ip"]))


## The routers at the clinic that are in use.
static func routers(sim: NetworkSim) -> Array[NetworkSim.SimDevice]:
	var out: Array[NetworkSim.SimDevice] = []
	for device_id: String in sim._device_order:
		if sim.dev(device_id).site == OutWork.CLINIC and sim.device_kind(device_id) == ROUTER and sim.is_present(device_id):
			out.append(sim.dev(device_id))
	return out


## Every port that a rule at the clinic speaks of, and those that are asked about anyway.
static func ports_to_ask(sim: NetworkSim) -> Array[int]:
	var out: Array[int] = [int(facts()["port"]), int(Care.value("shares")["port"]), int(Care.value("pictures")["port"])]
	for router: NetworkSim.SimDevice in routers(sim):
		for rule: Dictionary in router.rules:
			if str(rule["action"]) == FirewallRule.ALLOW and int(rule["port"]) > 0 and not out.has(int(rule["port"])):
				out.append(int(rule["port"]))
	return out


## The port outside that leads to the X-ray computer's screen when it is not the usual one, or 0.
static func other_port(sim: NetworkSim) -> int:
	for port: int in ports_to_ask(sim):
		if port != int(facts()["port"]):
			var sent: Dictionary = sends(sim, str(facts()["host"]), clinic_address(sim), port)
			if str(sent["end"]) == str(facts()["machine"]) and int(sent["port"]) == int(facts()["port"]):
				return port
	return 0


## Who gets to the X-ray computer's screen from the street: "" for nobody, "one" for Corvane, "anybody".
static func open_to(sim: NetworkSim) -> String:
	for who: Array in [[str(Care.value("strangers")["walks_by"]), "anybody"], [str(facts()["host"]), "one"]]:
		for port: int in ports_to_ask(sim):
			var sent: Dictionary = sends(sim, who[0], clinic_address(sim), port)
			if str(sent["end"]) == str(facts()["machine"]) and int(sent["port"]) == int(facts()["port"]):
				return who[1]
	return ""


## A rule in one of the clinic's routers that speaks of his port, wherever it leads.
static func has_rule(sim: NetworkSim) -> bool:
	return routers(sim).any(func(router: NetworkSim.SimDevice) -> bool: return router.rules.any(func(rule: Dictionary) -> bool:
		return str(rule["action"]) == FirewallRule.ALLOW and int(facts()["port"]) in [int(rule["port"]), int(rule["to_port"])] or (str(rule["action"]) == FirewallRule.ALLOW and int(rule["port"]) == 0)))


## He presses Connect. Returns {"connect": the whole way as for any connection, "tried": a key under "tried" in his words}.
static func knock(sim: NetworkSim) -> Dictionary:
	var care: Care = sim.firm.care
	var port: int = int(care.door["port"])
	var result: Dictionary = sim.connect_port(str(facts()["host"]), clinic_address(sim), port)
	var sent: Dictionary = sends(sim, str(facts()["host"]), clinic_address(sim), port)
	var code: String = str(result["code"])
	var key: String = "waiting"
	if code == "OK":
		key = "in" if str(sent["end"]) == str(facts()["machine"]) and int(sent["port"]) == int(facts()["port"]) else "other_machine"
	elif code == "PORT_CLOSED":
		key = "refused"
	var said: String = key
	if key == "waiting" and str(care.door["tried"]) == "waiting":
		said = "waiting_again"
	elif key == "in" and int(care.door["tries"]) == 0:
		said = "in_first_time"
	care.door["tries"] = int(care.door["tries"]) + 1
	care.door["tried"] = key
	care.door["code"] = code
	if key == "in":
		care.door["served"] = sim.firm.day
	return {"connect": result, "tried": said}


static func snapshot(sim: NetworkSim) -> Dictionary:
	return {"on_phone": is_on_the_phone(sim), "open_to": open_to(sim), "other_port": other_port(sim), "has_rule": has_rule(sim)}
