class_name HomeOwn
extends RefCounted
## What whoever came along does on their own at Sippbacken while the player does something else. Hanging the wireless and driving for a cable take their time,
## which goes with the player's own work: see HomeClock. Moving plugs, reading numbers and trying the visitor's phone are done at once, and they say what they did.

## The ladder is on its way down, and the corridor is somebody else's.
const TIDY := "tidy"
const PLUGS := "plugs"
const NUMBERS := "numbers"
const PHONE := "phone"
## Things with a number on a sticker.
const STICKERS: PackedStringArray = ["print", "medicine", "alarm", "lift"]


static func who(firm: Firm) -> String:
	return str(HomeDay.of(firm)["with"])


## Whether this takes half hours, like the player's own work.
static func is_work(what: String) -> bool:
	return (HomeDay.value("works") as Dictionary).has(what)


## One alone needs twice the time for a cable with two ends. Kent-Ove does the ladder with his eyes shut.
static func halves(sim: NetworkSim, what: String, how: String) -> int:
	var facts: Dictionary = HomeWork.info(what, how)
	return int(facts["two" if who(sim.firm) == "kent_ove" and bool(facts.get("ladder", false)) else "alone"])


static func check(sim: NetworkSim, what: String, how: String) -> Dictionary:
	var there: Dictionary = HomeDay.check_there(sim)
	if not bool(there["ok"]):
		return there
	var its: Dictionary = HomeDay.of(sim.firm)
	if str(its["with"]) == "":
		return HomeDay.refuse(sim, "HOME_NOBODY")
	if not (HomeDay.value("own") as Array).has(what) or is_work(what) and not HomeWork.is_offered(sim, what, how):
		return HomeDay.refuse(sim, "HOME_NO_WORK", {}, "what")
	var values: Dictionary = HomeWork.said(sim, "", halves(sim, what, how) if is_work(what) else 0)
	if not (its["own"] as Dictionary).is_empty():
		return HomeDay.refuse(sim, "HOME_BUSY", values, "what")
	var why: String = "HOME_FINISHED" if bool(its["done"]) else ""
	if why == "" and is_work(what):
		why = HomeWork.why_not(sim, what, how)
		if why == "":
			why = HomeWork.why_no_time(sim, what, how, halves(sim, what, how), str(its["with"]))
	elif why == "" and what == PLUGS:
		why = _why_no_plugs(sim)
	elif why == "" and what == PHONE and str(its["with"]) == "kent_ove":
		why = "HOME_NOT_KENT_OVE"
	return NetCommand.accept() if why == "" else HomeDay.refuse(sim, why, values, "what")


## The same reply as HomeWork.work() gives, with no time gone.
static func ask(sim: NetworkSim, what: String, how: String) -> Dictionary:
	var out: Dictionary = HomeWork.reply(sim)
	var its: Dictionary = HomeDay.of(sim.firm)
	match what:
		PLUGS:
			_move_plugs(sim, out)
		NUMBERS:
			for thing: String in STICKERS:
				_says(sim, out, HomeDay.words("numbers"), {"thing": HomeDay.words("things")[thing], "ip": Ip.to_text(SiteCheck._address(sim.dev("ha_" + thing)))})
		PHONE:
			_try_phone(sim, out)
		_:
			if HomeWork._is_missing_cable(sim, what, how, out):
				return out
			var late: Array = HomeWork.lates(sim, what, how)
			var more: int = late.reduce(func(sum: int, id: String) -> int: return sum + HomeWork.late_halves(id), 0)
			its["own"] = {"what": what, "how": how, "left": halves(sim, what, how) + more, "late": late}
			_says(sim, out, ours(sim)["yes"])
			return out
	out["done"] = true
	return out


## Their own words for what they did.
static func ours(sim: NetworkSim) -> Dictionary:
	return HomeDay.words("ours")[who(sim.firm)]


static func _says(sim: NetworkSim, out: Dictionary, text: String, values: Dictionary = {}) -> void:
	HomeClock.say(sim, out, {"who": who(sim.firm), "text": HomeTalk.voice(who(sim.firm), text)}, values)


# ---------------------------------------------------------------------------
# What takes its time

## Whoever is with us has finished. It has cost the player nothing, so it stands on the pad without any hours.
static func finish(sim: NetworkSim, own: Dictionary, out: Dictionary) -> void:
	for id: String in own["late"]:
		HomeWork.came_late(sim, id, 0, out)
	match str(own["what"]):
		"air":
			HomeWork.put_up(sim, "air", str(own["how"]), out)
			_says(sim, out, ours(sim)["air"], {"where": HomeDay.words("where")[own["how"]]})
		"fetch":
			HomeWork.put_up(sim, "fetch", str(own["how"]), out)
			HomeWork.lose(sim, "length", 0, out)
			_says(sim, out, ours(sim)["fetch"])


## Their ladder has to come down, since the floor is polished now.
static func break_off(sim: NetworkSim, out: Dictionary) -> void:
	HomeDay.of(sim.firm)["own"] = {"what": TIDY, "how": "", "left": HomeWork.late_halves("floor"), "late": []}
	HomeWork.lose(sim, "floor", 0, out)
	_says(sim, out, ours(sim)["broken"])


## What they are doing now, and for how long: {"name", "left", "hours"}, or {}.
static func now_text(its: Dictionary) -> Dictionary:
	var own: Dictionary = its["own"]
	if own.is_empty():
		return {}
	return {"name": HomeDay.words("own")[own["what"]], "left": own["left"], "hours": HomeEnd.time_text(int(own["left"]))}


# ---------------------------------------------------------------------------
# What is done at once

static func _plugs_in(sim: NetworkSim, device_id: String) -> Array:
	return Array(sim.dev(device_id).port_order).filter(func(port_name: String) -> bool:
		var peer: String = sim.peer_of(device_id + "/" + port_name)
		return peer != "" and not sim.device_of(peer) in [HomeWork.OLD, HomeWork.NEW])


## The ports where a computer of the home belongs: free, and in the home's own network.
static func _free_plain(sim: NetworkSim) -> Array:
	var switch: NetworkSim.SimDevice = sim.dev(HomeWork.NEW)
	return Array(switch.port_order).filter(func(port_name: String) -> bool:
		var port: NetworkSim.SimPort = switch.ports[port_name] as NetworkSim.SimPort
		var peer: String = sim.peer_of(HomeWork.NEW + "/" + port_name)
		return not port.trunk and port.vlan == 1 and (peer == "" or sim.device_of(peer) == HomeWork.OLD))


static func _why_no_plugs(sim: NetworkSim) -> String:
	if str(HomeDay.of(sim.firm)["at"]["switch"]) != "beside":
		return "HOME_NO_SWITCH"
	if _plugs_in(sim, HomeWork.OLD).is_empty():
		return "HOME_NOTHING_TO_MOVE"
	return "HOME_PORTS" if _plugs_in(sim, HomeWork.OLD).size() > _free_plain(sim).size() else ""


static func _move_plugs(sim: NetworkSim, out: Dictionary) -> void:
	for port_name: String in sim.dev(HomeWork.OLD).port_order:
		var link: String = HomeWork.OLD + "/" + port_name
		if sim.device_of(sim.peer_of(link)) == HomeWork.NEW:
			sim.disconnect_cable(sim.port_at(link).cable_id)  # nothing is left in the old one to reach
	var moved: Array = []
	var ports: Array = []
	for port_name: String in _plugs_in(sim, HomeWork.OLD):
		var peer: String = sim.peer_of(HomeWork.OLD + "/" + port_name)
		var hole: String = _free_plain(sim)[0]
		moved.append(_far_name(sim, peer))
		ports.append(hole)
		sim.disconnect_cable(sim.port_at(peer).cable_id)
		sim.connect_cable(peer, HomeWork.NEW + "/" + hole)
	_says(sim, out, ours(sim)["plugs"], {"things": GuideAuction._together(moved), "ports": ("port " if ports.size() == 1 else "ports ") + GuideAuction._together(ports)})


## "the printer": what is at the other end of it, through the wall when it goes there.
static func _far_name(sim: NetworkSim, port_id: String) -> String:
	var device: String = sim.device_of(port_id)
	var things: Dictionary = HomeDay.words("things")
	if device == "ha_panel" and port_id.get_slice("/", 1).begins_with("c"):
		device = sim.device_of(sim.peer_of("ha_panel/r" + port_id.get_slice("/", 1).trim_prefix("c")))
	return "the " + str(things.get(device.trim_prefix("ha_").rstrip("0123456789"), things["panel"]))


static func _try_phone(sim: NetworkSim, out: Dictionary) -> void:
	var texts: Dictionary = ours(sim)
	if str(HomeDay.of(sim.firm)["at"]["air"]) == "":
		_says(sim, out, texts["phone_none"])
		return
	_says(sim, out, texts["phone_ok" if str(SiteCheck.trace(sim, HomeDay.place(), "phone_net")["code"]) == "OK" else "phone_off"])
	var got: Array = Standard.reached(sim, HomeDay.place())
	if not got.is_empty():
		_says(sim, out, texts["phone_in"], {"thing": HomeEnd.thing(str(got[0]))})


# ---------------------------------------------------------------------------

## What they can be asked for: [{"id", "name", "hows": [{"id", "name", "halves", "hours", "why", "code"}]}]. What is done at once has one way, "".
static func snapshot(sim: NetworkSim) -> Array:
	var out: Array = []
	if who(sim.firm) == "":
		return out
	for what: String in HomeDay.value("own"):
		var hows: Array = []
		for how: String in (HomeDay.value("works")[what] as Dictionary).keys() if is_work(what) else [""]:
			if is_work(what) and not HomeWork.is_offered(sim, what, how):
				continue
			var why: Dictionary = check(sim, what, how)
			var takes: int = halves(sim, what, how) if is_work(what) else 0
			hows.append({"id": how, "name": "" if how == "" else HomeDay.words("works")[what]["hows"][how], "halves": takes, "hours": HomeEnd.time_text(takes) if takes > 0 else "", "why": "" if bool(why["ok"]) else str(why["text"]),
					"code": str(why["code"])})
		if not hows.is_empty():
			out.append({"id": what, "name": HomeDay.words("own")[what], "hows": hows})
	return out
