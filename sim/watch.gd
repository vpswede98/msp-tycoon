class_name Watch
extends RefCounted
## What our servers ask about all the time, and whether it answers. Each of the lamps in our office shows one of them.
##
## A watch is kept in Care.watches, as Care.WATCH_SHAPE. What comes of it is worked out from the network and never kept.
## Nothing here draws from the seeded generator: a lamp can be looked at as often as anybody likes, and what happens later stays the same.

const MOST := 4
const OK := "ok"
const NO := "no"
const DARK := "dark"  # nobody is asking: the server that asks is off, or cannot get out
const PING := "ping"
const TCP := "tcp"
const PART := "watch"
## In NetworkSim._tried_out: every plug at the clinic is in.
const PLUG_IN := "+"


## [{"id", "state", "code", "plain", "why"}], one for each watch there is. "plain" is what the lamp says and "why" what lies behind it.
static func look(sim: NetworkSim) -> Array[Dictionary]:
	if not sim._site_found.has(PART):
		var out: Array[Dictionary] = []
		var asleep: Dictionary = {}  # server -> why nobody is asking, or {}
		for one: Dictionary in sim.firm.care.watches:
			var from: String = str(one["from"])
			if not asleep.has(from):
				asleep[from] = _why_dark(sim, from)
			out.append({"id": int(one["id"])}.merged(_shown(sim, one) if (asleep[from] as Dictionary).is_empty() else asleep[from] as Dictionary))
		sim._site_found[PART] = out
	return (sim._site_found[PART] as Array[Dictionary]).duplicate(true)


## The watch on this lamp, or {}.
static func with_id(sim: NetworkSim, id: int) -> Dictionary:
	for one: Dictionary in sim.firm.care.watches:
		if int(one["id"]) == id:
			return one
	return {}


static func state_of(sim: NetworkSim, id: int) -> String:
	for one: Dictionary in look(sim):
		if int(one["id"]) == id:
			return str(one["state"])
	return ""


static func has(sim: NetworkSim, state: String) -> bool:
	return look(sim).any(func(one: Dictionary) -> bool: return str(one["state"]) == state)


# ---------------------------------------------------------------------------
# Setting one

## Whether this watch can be set, or why not. With `to` empty the lamp is freed, and nothing else is looked at.
static func check_set(sim: NetworkSim, id: int, from: String, to: String, ask: String, port: int, label: String) -> Dictionary:
	if not sim.firm.care.has_come_to(Care.LAMP):
		return Care.not_yet(sim)
	if id < 1 or id > MOST:
		return NetCommand.refuse("BAD_VALUE", sim.error_text("WATCH_BAD_ID", {"most": MOST}), "id")
	if to.is_empty():
		return NetCommand.accept()
	if not Hosting.NICS.has(from):
		return NetCommand.refuse("BAD_VALUE", sim.error_text("WATCH_BAD_FROM"), "from")
	if not sim.is_present(from):
		return NetCommand.refuse("SERVER_NOT_HERE", sim.error_text(Checks.not_here_key(from)), "from")
	var address: int = Ip.parse(to)
	if address < 0:
		return NetCommand.refuse("BAD_ADDRESS", sim.error_text("BAD_ADDRESS_FORMAT", {"value": to}), "to")
	if not Ip.is_unicast(address):
		return NetCommand.refuse("BAD_ADDRESS", sim.error_text("BAD_ADDRESS_RESERVED", {"value": to}), "to")
	if not ask in [PING, TCP]:
		return NetCommand.refuse("BAD_VALUE", sim.error_text("WATCH_BAD_ASK"), "ask")
	if ask == PING and port != 0:
		return NetCommand.refuse("BAD_PORT", sim.error_text("WATCH_PING_PORT"), "port")
	if ask == TCP and (port < 1 or port > NetworkSim.PORT_MAX):
		return NetCommand.refuse("BAD_PORT", sim.error_text("BAD_PORT_ONE"), "port")
	if label.length() > Care.WATCH_LABEL_MAX:
		return NetCommand.refuse("BAD_VALUE", sim.error_text("WATCH_LABEL_LONG", {"max": Care.WATCH_LABEL_MAX}), "label")
	return NetCommand.accept()


## A lamp shows one thing, so what was on it before is gone.
static func set_watch(sim: NetworkSim, id: int, from: String, to: String, ask: String, port: int, label: String) -> void:
	clear(sim, id)
	var care: Care = sim.firm.care
	care.watches.append({"id": id, "from": from, "to": Ip.to_text(Ip.parse(to)), "ask": ask, "port": port, "label": label, "since": sim.firm.day})
	care.watches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))


static func clear(sim: NetworkSim, id: int) -> void:
	var care: Care = sim.firm.care
	care.watches = care.watches.filter(func(one: Dictionary) -> bool: return int(one["id"]) != id)
	(care.lamp.get("seen", {}) as Dictionary).erase(str(id))
	sim._site_found.erase(PART)


# ---------------------------------------------------------------------------
# What it would show

## The ids of those that answer now and would not with the clinic's router off.
static func would_see(sim: NetworkSim) -> Array[int]:
	var out: Array[int] = []
	var plug: String = Care.plug_to_pull(sim) if not sim.firm.care.watches.is_empty() else ""
	if plug == "":
		return out
	for one: Dictionary in look(sim):
		if str(one["state"]) == OK and not _answers_with(sim, with_id(sim, int(one["id"])), plug):
			out.append(int(one["id"]))
	return out


## The ids of those that are red because of the plug that is out.
static func sees_plug(sim: NetworkSim) -> Array[int]:
	var out: Array[int] = []
	if not Care.has_plug_out(sim.firm):
		return out
	for one: Dictionary in look(sim):
		if str(one["state"]) == NO and _answers_with(sim, with_id(sim, int(one["id"])), PLUG_IN):
			out.append(int(one["id"]))
	return out


## Ask once as if this one's plug were out, or every plug in. Nothing of it is left behind.
static func _answers_with(sim: NetworkSim, one: Dictionary, plug: String) -> bool:
	var found: Dictionary = sim._site_found
	var before: String = sim._tried_out
	sim._site_found = {}
	sim._tried_out = plug
	var out: bool = str(_ask(sim, one)["code"]) == "OK"
	sim._tried_out = before
	sim._site_found = found
	return out


# ---------------------------------------------------------------------------
# Asking

## The result as from NetworkSim.ping() or connect_port(), with its words, and "answerer". A ping is sent without the times it takes: those are
## drawn from the seeded generator.
static func _ask(sim: NetworkSim, one: Dictionary) -> Dictionary:
	var from: String = str(one["from"])
	var address: int = Ip.parse(str(one["to"]))
	var result: Dictionary = {}
	if str(one["ask"]) == TCP:
		result = sim.connect_port(from, address, int(one["port"]))
		result["answerer"] = str((result["forward"] as Array)[-1]["device"]) if str(result["code"]) == "OK" else ""
		return result
	result = sim._blank_result(from, str(one["to"]))
	var values: Dictionary = sim._start_values(from, str(one["to"]))
	var sent: Dictionary = sim._exchange(result, values, from, address, "ping", "reply")
	result = sim._finish(result, str(sent["code"]), str(sent["fail_device"]), str(sent["fail_port"]), values, str(sent["variant"]), false)
	result["answerer"] = str(sent["answerer"])
	return result


static func _shown(sim: NetworkSim, one: Dictionary) -> Dictionary:
	var result: Dictionary = _ask(sim, one)
	var code: String = str(result["code"])
	var values: Dictionary = {"to": str(one["to"]), "server": sim.device_name(str(one["from"])), "isp": sim.firm.isp_name(), "name": ""}
	if code == "OK":
		var who: String = str(result["answerer"])
		values["name"] = sim.device_name(who)
		var is_here: bool = not sim._dev(who).outside and (sim.hosting.machine(who) != null or sim.site_of(who) == NetworkSim.GARAGE)
		return {"state": OK, "code": code, "plain": sim.error_text("WATCH_ANSWERS", values), "why": sim.error_text("WATCH_ALSO_HERE", values) if is_here else str(result["plain"])}
	var why: String = str(result["plain"])
	if code == "NO_POWER" and not sim.site_of(str(result["fail_device"])) in [NetworkSim.GARAGE, ""]:
		# From here nobody can tell why it is silent.
		why = sim.error_text("WATCH_FAR_SILENT", values)
	elif Ip.is_private(Ip.parse(str(one["to"]))) and (bool(result["internet"]) or str(result["fail_device"]) == NetworkSim.ISP):
		why = sim.error_text("WATCH_PRIVATE", values)
	return {"state": NO, "code": code, "plain": sim.error_text("WATCH_SILENT", values), "why": why}


## Why nothing this server asks comes to the lamps, as look() shows it, or {}.
static func _why_dark(sim: NetworkSim, from: String) -> Dictionary:
	if not sim.is_present(from):
		return _dark(sim, "SERVER_NOT_HERE", sim.error_text("WATCH_SERVER_GONE"))
	var values: Dictionary = {"server": sim.device_name(from), "check": ""}
	if not sim.hosting.is_powered(from):
		return _dark(sim, "SERVER_OFF", sim.error_text("WATCH_SERVER_OFF", values))
	if not sim.is_online(from):
		var tried: Dictionary = _ask(sim, {"from": from, "to": Ip.to_text(((sim._outside[NetworkSim.ISP] as NetworkSim.SimDevice).ports[NetworkSim.ISP_PORT] as NetworkSim.SimPort).ip), "ask": PING, "port": 0})
		values["check"] = str(tried["plain"])
		return _dark(sim, "SERVER_SHUT_IN", sim.error_text("WATCH_SERVER_SHUT_IN", values))
	if not sim.is_present(OutWork.OFFICE_PC) or not sim.is_online(OutWork.OFFICE_PC):
		return _dark(sim, "OFFICE_OUT", sim.error_text("WATCH_OFFICE_OUT"))
	return {}


static func _dark(sim: NetworkSim, code: String, why: String) -> Dictionary:
	return {"state": DARK, "code": code, "plain": sim.error_text("WATCH_NOBODY_ASKS", {"why": why}), "why": why}


# ---------------------------------------------------------------------------

## For the state: {"watches": [{"id", "from", "to", "ask", "port", "label", "since", "state", "code", "plain", "why"}]}, or {} before there is a lamp.
static func snapshot(sim: NetworkSim) -> Dictionary:
	if not sim.firm.care.has_come_to(Care.LAMP):
		return {}
	var out: Array[Dictionary] = []
	for one: Dictionary in look(sim):
		out.append(with_id(sim, int(one["id"])).merged(one))
	return {"watches": out}
