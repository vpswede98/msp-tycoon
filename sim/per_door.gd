class_name PerDoor
extends RefCounted
## The paper on the hook that has nothing to do with money. Ingegerd's nephew Per is to put forty old photographs on her machine before the annual meeting, and nobody
## has ever let him in to it: he sees the page like everybody else. He needs a way in with SSH, for him and nobody else. It hangs there from the evening Jocke finds
## Tomas's bills, so that evening has work in it for the hands too. See Errands, which this is a paper of, and Bill._begin().
##
## Any way in counts. Out here the port can be whatever is free, and it has to end at SSH on her machine. The words are in data/errands.json, under "ingegerd".

const ID := "ingegerd"


static func door() -> Dictionary:
	return Errands.info(ID)["door"]


## Her machine, or null.
static func machine(sim: NetworkSim) -> NetworkSim.SimDevice:
	for one: NetworkSim.SimDevice in sim.hosting.machines():
		if one.customer == Customers.INGEGERD:
			return one
	return null


## She is a customer with a machine that works, and Per has no way in yet.
static func can_hang(sim: NetworkSim) -> bool:
	var firm: Firm = sim.firm
	if not firm.errands.is_on() or not firm.errands.paper(ID).is_empty() or not firm.customers.has(Customers.INGEGERD) or not firm.customers.has_come_to("paid", Customers.INGEGERD):
		return false
	return (firm.customers.of(Customers.INGEGERD)["trouble"] as Dictionary).is_empty() and machine(sim) != null and not bool(gets_in(sim)["ok"])


## The day it can be read stands on it, so nobody has to be told a second time before it is too late.
static func hang(sim: NetworkSim, out: Array[Dictionary]) -> void:
	if not can_hang(sim):
		return
	sim.firm.errands.hang(ID, sim.firm.day)
	out.append({"type": "per_paper", "day": sim.firm.day, "needs_player": true})


## The meeting is the day before it is too late.
static func meeting(one: Dictionary) -> String:
	return str(GameDate.of(Errands.lost_day(one) - 1)["text"])


## The way in, tried from Per's home and from somebody else's: {"ok", "code", "port": where he gets in, "everybody": a stranger gets in as well, "rule": the number in the
## list of the rule that lets them}. Kept until something may have changed, as what Tomas's program meets is.
static func gets_in(sim: NetworkSim) -> Dictionary:
	if not sim._site_found.has("per_door"):
		sim._site_found["per_door"] = Kept.locked(_try(sim))
	return sim._site_found["per_door"]


static func _try(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {"ok": false, "code": "NO_IP", "port": 0, "everybody": false, "rule": 0}
	var hers: NetworkSim.SimDevice = machine(sim)
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	if hers == null or gate == null:
		return out
	var inside: int = int(door()["inside"])
	var ports: Array = [inside]
	for rule: Dictionary in gate.rules:
		if int(rule["port"]) > 0 and str(rule["action"]) == FirewallRule.ALLOW and FirewallRule.inside_port(rule, int(rule["port"])) == inside and not ports.has(int(rule["port"])):
			ports.append(int(rule["port"]))
	var per: String = str(sim.firm.customers.of(Customers.INGEGERD)["home"])
	var stranger: String = str(sim.firm.customers.value("unknown_visitor"))
	for ip: int in sim.own_addresses():
		for port: int in ports:
			var code: String = _knock(sim, gate, per, ip, port)
			if str(out["code"]) != "OK":
				out["code"] = code
				out["port"] = port if code == "OK" else 0
			if _knock(sim, gate, stranger, ip, port) == "OK":
				out["everybody"] = true
				var from: int = ((sim._outside[stranger] as NetworkSim.SimDevice).ports["eth0"] as NetworkSim.SimPort).ip
				var lets: Dictionary = FirewallRule.deciding(gate.rules, Ip.to_text(from), Walk._outside_of(gate, ip), str(door()["proto"]), port)
				if not lets.is_empty() and int(out["rule"]) == 0:
					out["rule"] = gate.rules.find(lets) + 1
	out["ok"] = str(out["code"]) == "OK" and not bool(out["everybody"])
	return out


## "OK" only when it is SSH on her machine that answers. The same port can lead to her page at our other address, and that is no way in.
static func _knock(sim: NetworkSim, gate: NetworkSim.SimDevice, from: String, ip: int, port: int) -> String:
	var source: int = ((sim._outside[from] as NetworkSim.SimDevice).ports["eth0"] as NetworkSim.SimPort).ip
	var lets: Dictionary = FirewallRule.deciding(gate.rules, Ip.to_text(source), Walk._outside_of(gate, ip), str(door()["proto"]), port)
	if lets.is_empty() or FirewallRule.inside_port(lets, port) != int(door()["inside"]):
		return "PORT_CLOSED"
	return str(sim._connect_into(TraceWords._blank_connect(sim, from, Ip.to_text(ip), port, str(door()["proto"])), from, ip, {}, Customers.INGEGERD)["code"])


# ---------------------------------------------------------------------------
# What is said about it

## There is something to do about it tonight: Per can be called, or has said what he wants.
static func can_be_done(state: Dictionary) -> bool:
	if not (state["firm"] as Dictionary).has("errands"):
		return false
	var one: Dictionary = GuideErrands.paper(state, ID)
	return not one.is_empty() and (not (one["rang"] as Array).is_empty() or int(state["firm"]["errands"]["left"]) >= int(one["phone_size"]))


## A port that no rule in the router uses yet, for the note and for Jocke. The player can take another one.
static func free_port(state: Dictionary) -> int:
	var port: int = int(door()["port"])
	while ((state["devices"][Guide.NEW_ROUTER] as Dictionary).get("rules", []) as Array).any(func(rule: Dictionary) -> bool: return int(rule["port"]) == port and str(rule["from"]) != str(door()["home"])):
		port += 1
	return port


static func values(state: Dictionary) -> Dictionary:
	var hers: Dictionary = Guide.machine_of(state, Customers.INGEGERD)
	var stands: Dictionary = in_the_way(state)
	return {"per_port": str(free_port(state)), "per_home": str(door()["home"]), "per_ip": str(hers.get("ip", "")), "per_open": str((((state["firm"]["errands"] as Dictionary).get("per", {}) as Dictionary)).get("rule", 0)),
			"per_own": str(stands.get("own", 0)), "per_above": str(stands.get("no", 0)), "per_other": str(_unused_port(state))}


## A port that stands in no rule at all, whoever it is for.
static func _unused_port(state: Dictionary) -> int:
	var port: int = int(door()["port"])
	while ((state["devices"][Guide.NEW_ROUTER] as Dictionary).get("rules", []) as Array).any(func(rule: Dictionary) -> bool: return int(rule["port"]) == port):
		port += 1
	return port


## Per has a rule that would let him in, and another one above it decides first: {"do", "own", "no"}, with the numbers of his and of the other one in the list. {} when
## that is not what is wrong. "do" is
##   "hidden": his goes above the other one, which goes on doing what it does for everybody else
##   "port": he gets a port of his own, because the other one leads to her machine too, or because he would no longer see her page if his stood first
static func in_the_way(state: Dictionary) -> Dictionary:
	var found: Dictionary = (state["firm"]["errands"] as Dictionary).get("per", {})
	var hers: Dictionary = Guide.machine_of(state, Customers.INGEGERD)
	if found.is_empty() or bool(found["ok"]) or bool(found["everybody"]) or hers.is_empty():
		return {}
	var rules: Array = (state["devices"][Guide.NEW_ROUTER] as Dictionary).get("rules", [])
	var inside: int = int(door()["inside"])
	for at: int in rules.size():
		var own: Dictionary = rules[at]
		var port: int = int(own["port"]) if int(own["port"]) > 0 else inside
		if str(own["action"]) != FirewallRule.ALLOW or str(own["from"]) != str(door()["home"]) or str(own["to_ip"]) != str(hers["ip"]) \
				or not str(own["proto"]) in [FirewallRule.ANY, str(door()["proto"])] or FirewallRule.inside_port(own, port) != inside:
			continue
		var first: Dictionary = FirewallRule.deciding(rules, str(door()["home"]), int(own["outside"]), str(door()["proto"]), port)
		if int(first["id"]) == int(own["id"]):
			return {}  # nothing is wrong with the rules
		var is_her_page: bool = int(own["port"]) == 0 or (state["firm"]["customers"][Customers.INGEGERD]["doors"] as Array).any(func(one: Dictionary) -> bool: return int(one["port"]) == port)
		var is_to_her: bool = int(first["port"]) != 0 and str(first["to_ip"]) == str(hers["ip"])
		return {"do": "port" if is_her_page or is_to_her else "hidden", "own": at + 1, "no": rules.find(first) + 1}
	return {}


## Somebody else gets in to her machine the same way. Nobody ever needs that rule, so it can always be changed or go: her visitors need 8080 out here to end at 80, and a rule that ends at 22, or one for every port, which can't change the port, does not lead them there.
static func is_open_to_all(state: Dictionary) -> bool:
	return bool((((state["firm"].get("errands", {}) as Dictionary).get("per", {}) as Dictionary)).get("everybody", false))
