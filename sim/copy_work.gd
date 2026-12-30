class_name CopyWork
extends RefCounted
## The copies of the patient records: where they go, when, how many nights are kept, and whether a page can be put back.
##
## A copy goes from the reception computer to a disk in it ("disk1", "disk2", "viktor"), to the treatment room's computer ("k_treat") or to a
## machine on our server that is the clinic's (its id). Whether it gets there is asked of the engine each time, TCP 22 for a machine and 445 for
## the treatment room, on any address and port that leads there. Copy number 0 is the disk in Birgitta's drawer, from 2006: it can be tried,
## and nothing starts it.
##
## A copy runs when its hour comes and the computer is on: in the afternoon on working days, at night only when Birgitta has been asked to
## leave it on. The evening begins before the afternoon's copy and nobody pulls a cable in that half hour, so it is made with the new day.
##
## In the night somebody calls from the clinic the clock passes two while the player is there, and what is copied then is what the computer has then. A
## night that holds nothing but locked files is in "bad" as well as in "nights": see NightGuest.

const PATH := "res://data/copies.json"
const OLD := 0
const PLUGGED: PackedStringArray = ["disk1", "disk2", "viktor"]
const FOUND := "copy_ways"
## Kept with what has been said: something new has been copied over the one from 2006.
const GONE := "disk/overwritten"


static func facts() -> Dictionary:
	return OutWork.read_file(PATH)


static func source() -> String:
	return str(Care.value("copy")["from"])


static func of(sim: NetworkSim, id: int) -> Dictionary:
	for one: Dictionary in sim.firm.care.copies:
		if int(one["id"]) == id:
			return one
	return {}


static func _to(sim: NetworkSim, to: String) -> Dictionary:
	for one: Dictionary in sim.firm.care.copies:
		if str(one["to"]) == to:
			return one
	return {}


## The kind, a key under "copies" in data/care.json, that a copy to this place with so many nights is, or "".
static func kind_of(sim: NetworkSim, to: String, keeps: int) -> String:
	var ways: Dictionary = Care.value("copies")
	for kind: String in ways:
		var there: bool = str(ways[kind]["to"]) == to or (str(ways[kind]["to"]) == "machine" and _is_the_clinics(sim, to))
		if there and int(ways[kind]["keeps"]) == keeps:
			return kind
	return ""


static func _is_the_clinics(sim: NetworkSim, to: String) -> bool:
	var machine: NetworkSim.SimDevice = sim.hosting.machine(to)
	return machine != null and machine.customer == str(Care.value("copy")["customer"])


## Whether the records on the reception computer are the ones from the disk in the drawer. `night` is firm.care.night, or {} before that night.
static func is_from_old(night: Dictionary) -> bool:
	var from: Array = night.get("from_copy", [])
	return str(night.get("records", "")) == NightGuest.BACK and from.size() == 2 and int(from[0]) == OLD


## The same for a page that was put back from a copy made on this day: from that night on the copies are made of the old records. The disk from the
## drawer is only used when there is nothing better, so a copy from that very day is one made after it.
static func is_copy_of_old(night: Dictionary, copied: int) -> bool:
	return is_from_old(night) and copied >= int(night.get("day", 0))


## How many patients there are in the records now. There were fewer in 2006.
static func patients(night: Dictionary) -> int:
	return int(facts()["records"]["patients_old" if is_from_old(night) else "patients"])


# ---------------------------------------------------------------------------
# Room

## How many GB so many nights take. Each night after the first adds what is new in it.
static func size_of(nights: int) -> float:
	var records: Dictionary = facts()["records"]
	return 0.0 if nights < 1 else float(records["size"]) + float(records["each_night"]) * float(nights - 1)


## How many GB there are for copies in this place. A machine's own system takes its part of the disk first.
static func room_of(sim: NetworkSim, to: String) -> float:
	var machine: NetworkSim.SimDevice = sim.hosting.machine(to)
	if machine != null:
		return float(maxi(0, machine.disk - int(sim.hosting.system_info(machine.system).get("min_disk", 0))))
	return float((facts()["room"] as Dictionary).get(to, 0))


## 3.6 as "3.6", 20.0 as "20".
static func gb(size: float) -> String:
	return ("%.1f" % size).trim_suffix(".0")


## What is wrong with the room there for so many nights, as the key of a sentence and its values, or {}.
static func _too_small(sim: NetworkSim, to: String, nights: int) -> Dictionary:
	if size_of(nights) <= room_of(sim, to) + 0.001:
		return {}
	var machine: NetworkSim.SimDevice = sim.hosting.machine(to)
	return {"key": "no_room" if machine != null else "no_room_plain", "values": {"place": _place_name(sim, to), "free": gb(room_of(sim, to)), "need": gb(size_of(nights)),
			"disk": machine.disk if machine != null else 0}}


static func _place_name(sim: NetworkSim, to: String) -> String:
	return sim.hosting.machine(to).name if sim.hosting.machine(to) != null else sim.device_name(to) if sim.has_device(to) else str(Care.words()["copies"][to]["name"])


# ---------------------------------------------------------------------------
# Whether it gets there

## The records are sent to it now, as the program does it. Returns {"ok", "text": why not, "connect": the way, {} for a disk, "address", "port"}.
static func knock(sim: NetworkSim, to: String) -> Dictionary:
	if PLUGGED.has(to):
		return {"ok": true, "text": "", "connect": {}, "address": "", "port": 0}
	var is_machine: bool = not sim.has_device(to)
	if is_machine and not _is_the_clinics(sim, to):
		var key: String = "gone" if sim.hosting.machine(to) == null else "not_the_clinics"
		return {"ok": false, "text": _sentence("stopped", key, {"place": "" if key == "gone" else _place_name(sim, to)}), "connect": {}, "address": "", "port": 0}
	var inside: int = int(facts()["inside"]["machine" if is_machine else to])
	var best: Dictionary = {}
	var most: int = -1
	for way: Array in _ways_to(sim, to, inside, is_machine):
		var sent: Dictionary = CareDoor.sends(sim, source(), int(way[0]), int(way[1])) if int(way[0]) >= 0 else {"end": "", "port": 0}
		var right: bool = str(sent["end"]) == to
		# Of the ways that fail, the one that comes nearest is the one worth looking at.
		var near: int = 3 if right and int(sent["port"]) == inside else 2 if right else 1 if bool(way[2]) else 0
		if near < 3 and near <= most:
			continue  # it fails, and one that came as near has been looked at
		var result: Dictionary = _ask(sim, to, int(way[0]), int(way[1]))
		if near == 3 and str(result["code"]) == "OK":
			return {"ok": true, "text": "", "connect": result, "address": Ip.to_text(int(way[0])), "port": int(way[1])}
		if near > most:
			most = near
			if str(result["code"]) == "OK":
				_call_it_wrong(sim, result, str(sent["end"]), "machine" if is_machine else to, inside)
			best = {"ok": false, "text": str(result["plain"]), "connect": result, "address": Ip.to_text(int(way[0])) if int(way[0]) >= 0 else "", "port": int(way[1])}
	return best


static func _ask(sim: NetworkSim, to: String, address: int, port: int) -> Dictionary:
	if address >= 0:
		return sim.connect_port(source(), address, port)
	var result: Dictionary = TraceWords._blank_connect(sim, source(), "", port, "tcp")
	var out: Dictionary = TraceWords._finish(sim, result, "NO_IP", to, "", {"device": _place_name(sim, to), "from": sim.device_name(source()), "target": ""}, "", false)
	# It is the one that is asked for, and not the one that sends.
	for key: String in ["title", "plain", "text", "check"]:
		out[key] = DeviceNames.fill(str(facts()["no_address"][key]), {"device": _place_name(sim, to)})
	return out


## Every address and port that could lead there: [address, port, somebody has made a rule for it].
static func _ways_to(sim: NetworkSim, to: String, inside: int, is_machine: bool) -> Array:
	var out: Array = []
	var device: NetworkSim.SimDevice = sim.hosting.machine(to) if is_machine else sim.dev(to)
	var own: int = SiteCheck._address(device)
	var gates: Array = [IspLines._gate(sim)] if is_machine else CareDoor.routers(sim)
	if not is_machine:
		out.append([own, inside, false])
	for gate: NetworkSim.SimDevice in gates:
		if gate == null:
			continue
		var addresses: Array = sim.own_addresses() if is_machine else [(gate.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip]
		for address: int in addresses:
			if address < 0:
				continue
			if is_machine:
				out.append([address, inside, false])
			for rule: Dictionary in gate.rules:
				if str(rule["action"]) == FirewallRule.ALLOW and str(rule["proto"]) != "udp":
					var port: int = int(rule["port"]) if int(rule["port"]) > 0 else inside
					var way: Array = [address, port, Ip.parse(str(rule["to_ip"])) == own]
					if not out.has(way):
						out.append(way)
	if out.is_empty():
		out.append([own, inside, false])
	return out


## It answers, and it is somebody else.
static func _call_it_wrong(sim: NetworkSim, result: Dictionary, end: String, own: String, inside: int) -> void:
	var words: Dictionary = facts()["wrong"]
	var values: Dictionary = {"port": result["port"], "target": result["target"], "device": sim.device_name(end), "own": words[own], "own_start": words[own + "_start"], "inside": inside, "free_port": free_port(sim)}
	result["code"] = "WRONG_MACHINE"
	result["fail_device"] = end
	for key: String in ["title", "plain", "text", "check"]:
		result[key] = str(words[key]).format(values)
	var way: Array = result["forward"]
	if not way.is_empty():
		TraceWords._rewrite(way[-1] as Dictionary, "WRONG_MACHINE", str(words["hop"]).format(values), false)


## A port on the outside of the garage's router that no rule there uses.
static func free_port(sim: NetworkSim) -> int:
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	for port: Variant in facts()["free_ports"]:
		if gate == null or not gate.rules.any(func(rule: Dictionary) -> bool: return int(rule["port"]) == int(port)):
			return int(port)
	return 0


static func _sentence(part: String, key: String, values: Dictionary = {}) -> String:
	return str(facts()[part][key]).format(values)


# ---------------------------------------------------------------------------
# The commands

static func _refuse(code: String, key: String, values: Dictionary = {}, field: String = "") -> Dictionary:
	return NetCommand.refuse(code, _sentence("errors", key, values), field)


## Where it can be set to go. Whether it gets there is another matter, and is seen when it is tried.
static func check_set(sim: NetworkSim, from: String, to: String, keeps: int) -> Dictionary:
	if not sim.firm.care.has_come_to(Care.COPY) or sim.place != OutWork.CLINIC:
		return NetCommand.refuse("NOT_NOW", sim.error_text("COPY_NOT_NOW"))
	if from != source():
		return NetCommand.refuse("BAD_VALUE", sim.error_text("COPY_NOT_FROM"), "from")
	if to == XrayAlone.machine():
		return NetCommand.refuse("NOT_ALLOWED", sim.error_text("COPY_NOT_XRAY"), "to")
	var could_keep: Array = []
	for kind: String in Care.value("copies"):
		var nights: int = int(Care.value("copies")[kind]["keeps"])
		if kind_of(sim, to, nights) != "":
			could_keep.append(nights)
	if could_keep.is_empty():
		return NetCommand.refuse("BAD_VALUE", sim.error_text("COPY_NOT_TO"), "to")
	if not could_keep.has(keeps):
		return NetCommand.refuse("BAD_VALUE", sim.error_text("COPY_KEEPS", {"keeps": " or ".join(PackedStringArray(could_keep.map(func(nights: int) -> String: return str(nights))))}), "keeps")
	if int(_to(sim, to).get("keeps", 0)) == keeps:
		return _refuse("ALREADY", "already", {}, "to")
	if to == "viktor" and sim.firm.care.old_page < 0:
		return _refuse("READ_FIRST", "read_first", {}, "to")
	var item: String = str(Care.value("copies")[kind_of(sim, to, keeps)].get("item", ""))
	if item != "" and _to(sim, to).is_empty():
		var order: Dictionary = _order_of(sim, item)
		match str(order.get("state", "")):
			"arrived", "placed":
				pass
			"ordered":
				return _refuse("NOT_ARRIVED", "on_the_way", {"name": str(order["name"]), "date": GameDate.of(int(order["arrive_day"]))["text"]}, "to")
			_:
				return _refuse("NOT_ARRIVED", "no_order", {}, "to")
	var small: Dictionary = _too_small(sim, to, keeps)
	return NetCommand.accept() if small.is_empty() else _refuse("NO_ROOM", str(small["key"]), small["values"], "to")


## The one that is here, or else the one on its way.
static func _order_of(sim: NetworkSim, item: String) -> Dictionary:
	var out: Dictionary = {}
	for order: Dictionary in sim.firm._orders:
		if str(order["item"]) == item and str(order.get("site", "")) == OutWork.CLINIC and str(order["state"]) in ["ordered", "arrived", "placed"] \
				and (out.is_empty() or str(out["state"]) == "ordered"):
			out = order
	return out


## The same place with another number of nights is the same copy: what lies there stays. Returns {"copy_id"}.
static func set_copy(sim: NetworkSim, from: String, to: String, keeps: int) -> Dictionary:
	var care: Care = sim.firm.care
	var kind: String = kind_of(sim, to, keeps)
	var facts_of: Dictionary = Care.value("copies")[kind]
	var one: Dictionary = _to(sim, to)
	if one.is_empty():
		one = Care.blank_copy()
		one.merge({"id": care.next_copy, "from": from, "to": to, "since": sim.firm.day}, true)
		care.next_copy += 1
		care.copies.append(one)
		var order: Dictionary = _order_of(sim, str(facts_of.get("item", ""))) if facts_of.has("item") else {}
		if str(order.get("state", "")) == "arrived":
			sim.firm.mark_placed(int(order["id"]), str(order["item"]))
	one["kind"] = kind
	one["at"] = str(facts_of["at"])
	one["keeps"] = keeps
	_drop_old(one)
	return {"copy_id": int(one["id"])}


static func _drop_old(one: Dictionary) -> void:
	var nights: Array = one["nights"]
	while nights.size() > int(one["keeps"]):
		(one["bad"] as Array).erase(nights.pop_front())


## The nights of this copy that can be opened.
static func good_nights(one: Dictionary) -> Array:
	return (one["nights"] as Array).filter(func(night: int) -> bool: return not (one["bad"] as Array).has(night))


## For the three commands that name a copy. Only trying takes number 0, and only trying needs that something lies there.
static func check_copy(sim: NetworkSim, id: int, may_be_old: bool = false) -> Dictionary:
	if not sim.firm.care.has_come_to(Care.COPY) or sim.place != OutWork.CLINIC:
		return NetCommand.refuse("NOT_NOW", sim.error_text("COPY_NOT_NOW"))
	if may_be_old and id == OLD:
		return _refuse("NO_SUCH_COPY", "overwritten", {}, "id") if is_old_gone(sim) else NetCommand.accept()
	if of(sim, id).is_empty():
		return NetCommand.refuse("NO_SUCH_COPY", sim.error_text("NO_SUCH_COPY"), "id")
	if may_be_old and (of(sim, id)["nights"] as Array).is_empty():
		return _refuse("NOTHING_THERE", "none_yet", {}, "id")
	return NetCommand.accept()


## Viktor's disk keeps one copy. The first new one takes the place of the one from 2006.
static func is_old_gone(sim: NetworkSim) -> bool:
	return sim.firm.care.said.has(GONE)


## What lay there goes with it. A disk we bought is back in its box.
static func stop(sim: NetworkSim, id: int) -> Dictionary:
	var one: Dictionary = of(sim, id)
	var item: String = str(Care.value("copies")[one["kind"]].get("item", ""))
	sim.firm.care.copies.erase(one)
	if item != "" and str(_order_of(sim, item).get("state", "")) == "placed":
		sim.firm.mark_unplaced(int(_order_of(sim, item)["id"]))
	return {}


## The copy is made at once, the way it would be tonight. Returns {"patients": how many, 0 when it was not made, "text": why not, "connect": the way}.
static func make_now(sim: NetworkSim, id: int) -> Dictionary:
	var done: Dictionary = _run(sim, of(sim, id), sim.firm.day)
	return {"patients": patients(sim.firm.care.night) if bool(done["ok"]) else 0, "text": done["text"], "connect": done["connect"]}


## Returns {"ok", "text", "connect"}.
static func _run(sim: NetworkSim, one: Dictionary, today: int) -> Dictionary:
	var nothing: String = NightGuest.nothing_to_copy(sim)
	if nothing != "":
		return {"ok": false, "text": nothing, "connect": {}}
	var sent: Dictionary = knock(sim, str(one["to"]))
	if not bool(sent["ok"]):
		return sent
	var nights: Array = one["nights"]
	var count: int = mini(int(one["keeps"]), nights.size() + (0 if nights.has(today) else 1))
	var small: Dictionary = _too_small(sim, str(one["to"]), count)
	if not small.is_empty():
		return {"ok": false, "text": _sentence("stopped", "full", small["values"]), "connect": {}}
	if not nights.has(today):
		nights.append(today)
	(one["bad"] as Array).erase(today)
	if sim.dev(source()).ill:
		(one["bad"] as Array).append(today)
	_drop_old(one)
	if str(one["to"]) == "viktor":
		sim.firm.care.note_said(GONE.get_slice("/", 0), GONE.get_slice("/", 1))
	return sent


## Elin Norrby's page is put back beside the one that is there. Returns {"night": the day it is from, or -1 when it did not come, "old": bool,
## "text": why it did not, "connect": the way}.
static func try_back(sim: NetworkSim, id: int) -> Dictionary:
	if id == OLD:
		if sim.firm.care.old_page < 0:
			sim.firm.care.old_page = sim.firm.day
		return {"night": old_day(), "old": true, "text": "", "connect": {}}
	var one: Dictionary = of(sim, id)
	var sent: Dictionary = knock(sim, str(one["to"]))
	if not bool(sent["ok"]):
		return {"night": -1, "old": false, "text": sent["text"], "connect": sent["connect"]}
	if (one["bad"] as Array).has(one["nights"][-1]):
		return {"night": -1, "old": false, "text": Care.c2_text("bad_night", {"date": GameDate.of(int(one["nights"][-1]))["text"]}), "connect": {}}
	one["tried_back"] = sim.firm.day
	return {"night": int((one["nights"] as Array)[-1]), "old": false, "text": "", "connect": sent["connect"]}


## The day of the last copy on Viktor's disk. It lies before the first day of the game, so it is a number below 0.
static func old_day() -> int:
	var day: Dictionary = facts()["old_day"]
	return GameDate.day_of(int(day["year"]), int(day["month"]), int(day["day"]))


## Elin Norrby's last visit: in the week before the day somebody first looked.
static func last_visit(care: Dictionary) -> int:
	var seen: int = int(care["old_page"]) if int(care["old_page"]) >= 0 else int(care["day"])
	var day: int = seen - GameDate.weekday_of(seen) - 5
	while not GameDate.is_working_day(day):
		day -= 1
	return day


# ---------------------------------------------------------------------------
# By itself

## Whether the reception computer is on at the hour of this copy, on this day.
static func is_on_at(sim: NetworkSim, one: Dictionary, day: int) -> bool:
	return sim.firm.care.evenings == "night" if _is_at_night(one) else GameDate.is_working_day(day)


static func _is_at_night(one: Dictionary) -> bool:
	return GameDate.minutes_of(str(one["at"])) < GameDate.minutes_of("06:00")


## What ran, and what did not for the first time after it had: {"type": "copy_missed", "day", "id", "kind", "off": the computer was off, "text"}.
static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var today: int = sim.firm.day
	for one: Dictionary in sim.firm.care.copies:
		if not _is_at_night(one) and not GameDate.is_working_day(today):
			continue
		if _is_at_night(one) and int(sim.firm.care.night.get("copy_day", -1)) == today:
			continue  # its hour came while the player was at the clinic
		var ran_last: bool = not (one["nights"] as Array).is_empty() and int(one["nights"][-1]) >= _run_before(one, today)
		var on: bool = is_on_at(sim, one, today)
		var done: Dictionary = _run(sim, one, today) if on else {"ok": false, "text": _sentence("stopped", "off", {"at": one["at"]})}
		if str(one["to"]).begins_with("vm") and sim.hosting.machine(str(one["to"])) == null:
			# The machine was thrown away, with all that lay on it.
			one["nights"] = []
			one["bad"] = []
			one["tried_back"] = -1
		if not bool(done["ok"]) and ran_last:
			out.append({"type": "copy_missed", "day": today, "id": int(one["id"]), "kind": one["kind"], "off": not on, "text": done["text"]})
	return out


## The hour of the copies at night has come while the player is up. `today` is the day it is by then.
static func run_at_night(sim: NetworkSim, today: int) -> void:
	for one: Dictionary in sim.firm.care.copies:
		if _is_at_night(one) and is_on_at(sim, one, today):
			_run(sim, one, today)


## The day this copy should have run last, before `day`.
static func _run_before(one: Dictionary, day: int) -> int:
	day -= 1
	while not _is_at_night(one) and not GameDate.is_working_day(day):
		day -= 1
	return day


## A page has been put back from a copy that is still made: its place is there, and the computer is on when it runs.
static func is_done(sim: NetworkSim) -> bool:
	return sim.firm.care.copies.any(func(one: Dictionary) -> bool:
		return int(one["tried_back"]) >= 0 and not bool(one["spoiled"]) and (PLUGGED.has(str(one["to"])) or sim.has_device(str(one["to"])) or _is_the_clinics(sim, str(one["to"]))) \
				and (not _is_at_night(one) or sim.firm.care.evenings == "night"))


# ---------------------------------------------------------------------------
# For the state

## The ways there are: {kind: {"at", "keeps", "disk": GB on our server, "month", "price": of what has to be bought, "order": "none", "ordered", "arrived" or "placed",
## "to": the place, "" while there is none, "room": GB there, "needs": GB for all its nights, "id": of the copy that is made this way or -1}}, and for one that is made also
## {"ok": it gets there now, "text": why not, "code", "address", "port", "open": anybody on the internet gets there, "used": GB, "last": the day of the newest or -1,
##  "next": the day it runs next or -1, "why_never", "missed": why the last one is not there, or ""}.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {}
	for kind: String in Care.value("copies"):
		var kind_facts: Dictionary = Care.value("copies")[kind]
		var item: String = str(kind_facts.get("item", ""))
		var one: Dictionary = {}
		for made: Dictionary in sim.firm.care.copies:
			if str(made["kind"]) == kind:
				one = made
		var to: String = str(one["to"]) if not one.is_empty() else _first_machine(sim) if str(kind_facts["to"]) == "machine" else str(kind_facts["to"])
		out[kind] = {"at": kind_facts["at"], "keeps": int(kind_facts["keeps"]), "disk": int(kind_facts.get("disk", 0)), "month": int(kind_facts.get("month", 0)),
				"price": int(sim.firm.item_info(item).get("price", 0)), "order": str(_order_of(sim, item).get("state", "none")) if item != "" else "none",
				"to": to, "room": room_of(sim, to), "needs": size_of(int(kind_facts["keeps"])), "id": int(one.get("id", -1))}
		if not one.is_empty():
			(out[kind] as Dictionary).merge(_how(sim, one))
	return out


## The clinic's machine with the most room, or "".
static func _first_machine(sim: NetworkSim) -> String:
	var best: String = ""
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		if _is_the_clinics(sim, machine.id) and (best == "" or room_of(sim, machine.id) > room_of(sim, best)):
			best = machine.id
	return best


static func _how(sim: NetworkSim, one: Dictionary) -> Dictionary:
	var today: int = sim.firm.day
	var nights: Array = (one["nights"] as Array).filter(func(night: int) -> bool: return night < today or int(one["since"]) == today or sim.firm.clock >= GameDate.minutes_of(str(one["at"])))
	if not sim._site_found.has(FOUND):
		sim._site_found[FOUND] = {}
	var known: Dictionary = sim._site_found[FOUND]
	if not known.has(one["to"]):
		var sent: Dictionary = knock(sim, str(one["to"]))
		known[one["to"]] = {"ok": sent["ok"], "text": sent["text"], "code": str((sent["connect"] as Dictionary).get("code", "OK" if bool(sent["ok"]) else "GONE")), "address": sent["address"], "port": sent["port"],
				"open": bool(sent["ok"]) and sim.hosting.machine(str(one["to"])) != null and _is_open(sim, str(one["to"]), str(sent["address"]), int(sent["port"]))}
	var out: Dictionary = (known[one["to"]] as Dictionary).duplicate()
	var last: int = int(nights[-1]) if not nights.is_empty() else -1
	var due: int = _last_due(sim, one)
	out.merge({"used": size_of(nights.size()), "last": last, "next": -1, "why_never": "", "missed": ""})
	if _is_at_night(one) and sim.firm.care.evenings != "night":
		out["why_never"] = _sentence("stopped", "off_soon", {"at": one["at"]})
	elif not bool(out["ok"]):
		out["why_never"] = out["text"]
	else:
		out["next"] = _next_run(sim, one)
	if due > int(one["since"]) and last < due:
		out["missed"] = _sentence("stopped", "off", {"at": one["at"]}) if not is_on_at(sim, one, due) else out["text"]
	return out


static func _is_open(sim: NetworkSim, to: String, address: String, port: int) -> bool:
	return str(CareDoor.sends(sim, str(Care.value("strangers")["walks_by"]), Ip.parse(address), port)["end"]) == to


## The latest day whose copy should be there by now.
static func _last_due(sim: NetworkSim, one: Dictionary) -> int:
	var is_past: bool = sim.firm.clock >= GameDate.minutes_of(str(one["at"])) and (_is_at_night(one) or GameDate.is_working_day(sim.firm.day))
	return sim.firm.day if is_past else _run_before(one, sim.firm.day)


static func _next_run(sim: NetworkSim, one: Dictionary) -> int:
	if _is_at_night(one):
		return sim.firm.day + 1
	var is_ahead: bool = sim.firm.clock < GameDate.minutes_of(str(one["at"])) and int(one["since"]) < sim.firm.day
	return GameDate.working_day_from(sim.firm.day if is_ahead else sim.firm.day + 1)
