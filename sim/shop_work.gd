class_name ShopWork
extends RefCounted
## What is worked at on the day at Barometerboden, at either end of the telephone. Each piece takes what stands in data/shop_day.json, in quarters of an hour, and that is
## said before it is begun. One of ours works on their own while the player does something else. With nobody of ours under the table Sixten Lagerlund does what can be done
## by somebody who reads out what stands on the screen, and then the player is on the telephone with him and has no time for anything else.
##
## The machines, the rules and the names are the player's usual commands. Any order that would work does.

const YOU := "you"
const HELPER := "ours"
const LIST_PORT := 8443


static func info(what: String) -> Dictionary:
	return (ShopDay.value("works") as Dictionary).get(what, {}) as Dictionary


static func hows(what: String) -> Array:
	return info(what).get("hows", [""]) as Array


# ---------------------------------------------------------------------------
# Who can do it

## Which end of the telephone somebody is at, or "" when they are at none.
static func end_of(sim: NetworkSim, by: String) -> String:
	var its: Dictionary = ShopDay.of(sim.firm)
	match by:
		YOU:
			return ShopDay.end_of(sim)
		HELPER:
			if str(its["with"]) == "":
				return ""
			return str(its["other"]) if str(its["other"]) != "" else ShopDay.OURS
		ShopDay.SIXTEN:
			var is_ours_there: bool = ShopDay.end_of(sim) == ShopDay.TABLE or str(its["with"]) != "" and str(its["other"]) == ShopDay.TABLE and not str((its["own"] as Dictionary).get("what", "")) in ["trip", "go"]
			return ShopDay.TABLE if not is_ours_there else ""
	return ""


## All three machines there and running. The files have to have somewhere to go.
static func has_machines(sim: NetworkSim) -> bool:
	return Array(ShopDay.OWNERS).all(func(owner: String) -> bool:
		var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, owner)
		return machine != null and machine.on)


## Whether it is there to be chosen at all.
static func is_offered(sim: NetworkSim, what: String) -> bool:
	var its: Dictionary = ShopDay.of(sim.firm)
	var old: Dictionary = its["old"]
	var is_here: bool = bool(old["here"])
	match what:
		"say":
			return str(its["promise"]) == "" and int(its["nth"]) == 1
		"out", "send":
			return is_here and int(its["copy"]) < 0 and not (what == "send" and int(its["line"]) >= 0)
		"shut":
			return is_here and bool(old["open"])
		"reopen":
			return is_here and not bool(old["open"])
		"off":
			return is_here and bool(old["on"])
		"on":
			return is_here and not bool(old["on"])
		"last":
			return is_here and int(its["copy"]) >= 0
		"carry":
			return is_here
		"empty":
			return is_here and not bool(old["emptied"])
		"tall":
			return not is_here and not bool(its["tall"])
		"sort":
			return (its["orders"] as Array).any(func(one: Dictionary) -> bool: return bool(one["twice"]))
		"printer":
			return sim.peer_of(ShopDay.PRINTER + "/eth0") == ""
		"coffee":
			return sim.firm.clock >= ShopDay.minutes("post") and int(its["coffee"]) < int(its["nth"])
		"trip", "fetch":
			return str(its["on_disk"]["at"]) == ShopDay.TABLE
		"in":
			return str(its["on_disk"]["at"]) != "" and int(its["copy"]) < int(its["on_disk"]["stamp"])
		"open":
			return not bool(its["open"])
		"close":
			return bool(its["open"])
		"machines":
			return not Array(ShopDay.OWNERS).all(func(owner: String) -> bool: return ShopDay.machine_of(sim, owner) != null)
		"ways":
			return ShopEnd.has_closed_door(sim)
		"lamps":
			return sim.firm.care.has_come_to(Care.LAMP) and ShopDay.watched(sim).size() < ShopDay.SHOPS.size()
		"go":
			return str(its["with"]) != "" and str(its["other"]) == ""
		"test":
			return str(its["seen_to"]) != "lamp"
	return true


## What is in the way of it, as the code of a refusal, or "".
static func why_not(sim: NetworkSim, what: String, how: String) -> String:
	var its: Dictionary = ShopDay.of(sim.firm)
	var old: Dictionary = its["old"]
	if what in ["out", "send", "last", "empty", "shut", "reopen"] and not bool(old["on"]):
		return "SHOP_PC_OFF"
	match what:
		"out":
			return "SHOP_DISK_FULL" if str(its["on_disk"]["at"]) != "" else ""
		"send", "last":
			if not has_machines(sim):
				return "SHOP_NO_MACHINES"
			var fetcher: NetworkSim.SimDevice = ShopDay.machine_of(sim, ShopDay.SHOPS[0])
			return "" if ShopClock.answers(sim, fetcher.id, ShopDay.old_address()) == ShopDay.PC else "SHOP_NO_WAY_OUT"
		"in":
			if str(its["on_disk"]["at"]) != ShopDay.OURS:
				return "SHOP_DISK_THERE"
			return "" if has_machines(sim) else "SHOP_NO_MACHINES"
		"open":
			if not has_machines(sim):
				return "SHOP_NO_MACHINES"
			return "SHOP_NO_FILES" if int(its["copy"]) < 0 else ""
		"off", "carry", "empty":
			return "SHOP_ONLY_COPY" if int(its["copy"]) < 0 else ""
		"nightly":
			if not has_machines(sim):
				return "SHOP_NO_MACHINES"
			if str(its["nightly"]) == how:
				return "SHOP_ALREADY"
			return "" if sim.is_present(how) and sim.hosting.is_powered(how) else "SHOP_NO_SERVER"
		"machines":
			return "" if sim.is_present(how) and sim.hosting.is_powered(how) else "SHOP_NO_SERVER"
		"ways", "lamps":
			return "" if has_machines(sim) else "SHOP_NO_MACHINES"
		"test":
			if not bool(its["open"]):
				return "SHOP_NOT_OPEN"
			var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, how)
			return "" if machine != null and machine.on else "SHOP_NO_MACHINES"
		"wait":
			return "SHOP_NOBODY_WORKS" if how == "them" and (its["own"] as Dictionary).is_empty() else ""
		"five":
			return "SHOP_NOT_BEGUN" if not bool(its["begun"]) else ""
	return ""


## Until half past twelve they pack, and he finishes the parcel in his hands before anybody gets at the computer. Once is enough.
static func waits_for_parcel(sim: NetworkSim, what: String) -> bool:
	return bool(info(what).get("pc", false)) and not bool(ShopDay.of(sim.firm)["parcel"]) and sim.firm.clock < ShopDay.minutes("post")


## What it says that it takes, in minutes.
static func minutes(sim: NetworkSim, what: String, how: String) -> int:
	var step: int = int(ShopDay.value("step"))
	if what == "wait" and how == "hour":
		return step * 4
	if what == "wait" and how == "them":
		var own: Dictionary = ShopDay.of(sim.firm)["own"]
		return maxi(0, int(own.get("until", 0)) - ShopClock.now(sim.firm))
	return int(info(what)["quarters"]) * step + (step if waits_for_parcel(sim, what) else 0)


static func check(sim: NetworkSim, what: String, how: String, by: String) -> Dictionary:
	var its: Dictionary = ShopDay.of(sim.firm)
	if not ShopDay.is_today(sim.firm):
		return ShopDay.check_drive(sim, ShopDay.TABLE)
	if info(what).is_empty() or not hows(what).has(how) or not (info(what)["who"] as Array).has(by) or not is_offered(sim, what):
		return ShopDay.refuse(sim, "SHOP_NO_WORK", {}, "what")
	var values: Dictionary = ShopDay.called(sim)
	var end: String = end_of(sim, by)
	if end == "" or str(info(what)["at"]) != "" and end != str(info(what)["at"]):
		return ShopDay.refuse(sim, "SHOP_OTHER_END_" + str(info(what)["at"]).to_upper() if str(info(what)["at"]) != "" else "SHOP_NO_WORK", values, "by")
	if by == HELPER and not (its["own"] as Dictionary).is_empty():
		return ShopDay.refuse(sim, "SHOP_BUSY", values.merged({"time": GameDate.time_text(int(its["own"]["until"]) % NameMemory.DAY)}), "by")
	var wrong: String = why_not(sim, what, how)
	if wrong != "":
		return ShopDay.refuse(sim, wrong, values, "what")
	if (end == ShopDay.TABLE or what in ["fetch", "go"]) and sim.firm.clock + minutes(sim, what, how) > ShopDay.minutes("ends"):
		return ShopDay.refuse(sim, "SHOP_TOO_LATE", values)
	return NetCommand.accept()


# ---------------------------------------------------------------------------
# Doing it

## The reply has "from" and "until", the clock before and after it for the player. What is said and seen meanwhile is in the state's "says".
static func work(sim: NetworkSim, what: String, how: String, by: String) -> Dictionary:
	var its: Dictionary = ShopDay.of(sim.firm)
	var from: int = ShopClock.now(sim.firm)
	var out: Dictionary = {"from": sim.firm.clock, "until": sim.firm.clock}
	its["begun"] = its["begun"] or what != "say"
	var takes: int = minutes(sim, what, how)
	if waits_for_parcel(sim, what):
		its["parcel"] = true
		ShopClock.cause(its, "parcel")
		ShopClock.say(sim, ShopDay.SIXTEN, str(ShopDay.words("parcel")))
	if by == HELPER and takes > 0:
		its["own"] = {"what": what, "how": how, "from": from, "until": from + takes}
		return out
	var who: String = str(its["with"]) if by == HELPER else by
	if what == "five":
		ShopEnd.finish_day(sim)
	else:
		ShopClock.spend(sim, takes)
		finish(sim, what, how, who, from, from + takes)
	out["until"] = sim.firm.clock
	return out


## It is done, and this is what came of it.
static func finish(sim: NetworkSim, what: String, how: String, who: String, from: int, at: int) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	var old: Dictionary = its["old"]
	var key: String = what
	match what:
		"say":
			its["promise"] = how
			who = ShopDay.SIXTEN  # it is his to write down
		"out":
			its["on_disk"] = {"at": ShopDay.TABLE, "stamp": from}
		"trip", "fetch":
			its["on_disk"]["at"] = ShopDay.OURS
		"in":
			if not has_machines(sim):
				key = "in_nowhere"
			else:
				its["copy"] = maxi(int(its["copy"]), int(its["on_disk"]["stamp"]))
				its["line"] = -1
		"send":
			its["line"] = from
		"shut", "reopen":
			old["open"] = what == "reopen"
		"last":
			key = _last_piece(sim, from, at)
		"sort":
			for one: Dictionary in its["orders"]:
				one["twice"] = false
		"printer":
			_plug_printer(sim)
		"off", "on":
			old["on"] = what == "on"
			if what == "off" and int(its["line"]) >= 0:
				its["line"] = -1
				key = "off_line"
		"empty":
			old["emptied"] = true
			old["open"] = false
		"carry":
			_carry_out(sim, at)
			key = "carry" if bool(old["emptied"]) else "carry_full"
		"tall":
			its["tall"] = true
		"coffee":
			its["coffee"] += 1
			ShopClock.say(sim, ShopDay.SIXTEN, str(ShopDay.words("coffee")[int(its["coffee"]) - 1]), {}, at)
			return
		"open", "close":
			its["open"] = what == "open"
			if what == "open":
				# The note about the quarter of an hour goes from the old page too, for whoever still finds the way there.
				key = "open" if bool(old["here"]) and not bool(old["open"]) else "open_both" if bool(old["here"]) else "open_only"
				old["open"] = bool(old["here"]) and not bool(old["emptied"])
		"nightly":
			its["nightly"] = how
			key = "nightly_same" if str(ShopDay.copied(sim).values()).contains("same") else "nightly"
		"machines":
			key = ShopHands.machines(sim, how)
		"ways":
			key = ShopHands.ways(sim)
		"lamps":
			key = ShopHands.lamps(sim)
		"go":
			its["other"] = ShopDay.TABLE
		"test":
			ShopEnd.test(sim, how, at)
			return
		"wait":
			return
	_tell(sim, what, key, who, at)


## Whoever did it says so in their own way. On their own work the player gets the plain line, which is nobody's: it is never put in somebody else's mouth.
static func _tell(sim: NetworkSim, what: String, key: String, who: String, at: int) -> void:
	var done: Dictionary = ShopDay.words("done")
	var texts: Dictionary = done.get(who, {}) as Dictionary
	var values: Dictionary = ShopDay.called(sim).merged({"time": GameDate.time_text(at % NameMemory.DAY)})
	if texts.has(key):
		ShopClock.say(sim, who, str(texts[key]), values, at)
	elif (done["plain"] as Dictionary).has(key):
		ShopClock.say(sim, "", str(done["plain"][key]), values, at)
	var remark: Dictionary = (ShopDay.words("remarks") as Dictionary).get(who, {}) as Dictionary
	var heard: Array = ShopDay.of(sim.firm)["remarked"]
	if remark.has(what) and not heard.has(what):
		heard.append(what)
		ShopClock.say(sim, who, str(remark[what]), values, at)


## What has come in since the first copy is fetched over the line. An order that comes meanwhile is in both places, unless the page is shut.
static func _last_piece(sim: NetworkSim, from: int, at: int) -> String:
	var its: Dictionary = ShopDay.of(sim.firm)
	var is_new: bool = false
	for one: Dictionary in its["orders"]:
		if str(one["where"]) == "old" and int(one["at"]) > from and int(one["at"]) <= at and not bool(one["twice"]):
			one["twice"] = true
			is_new = true
			ShopClock.cause(its, "twice", 1)
	its["copy"] = maxi(int(its["copy"]), at if is_new else from)
	return "last_twice" if is_new else "last"


static func _plug_printer(sim: NetworkSim) -> void:
	for port_name: String in ["lan3", "lan4", "lan1", "lan2"]:
		if sim.peer_of(ShopDay.BOX + "/" + port_name) == "":
			sim._join(ShopDay.PRINTER + "/eth0", ShopDay.BOX + "/" + port_name)
			sim._settle()
			return


## Out to the yard with it. What came to it and never went over is on his papers, and he writes that in himself.
static func _carry_out(sim: NetworkSim, at: int) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	var papers: int = ShopClock.only_under_table(its).size()
	if papers > 0:
		ShopClock.cause(its, "papers", papers)
		ShopClock.say(sim, ShopDay.SIXTEN, str(ShopDay.words("papers")), {}, at)
	its["copy"] = maxi(int(its["copy"]), at)
	its["line"] = -1
	(its["old"] as Dictionary).merge({"open": false, "on": false, "here": false}, true)
	HomeWork.unplug(sim, ShopDay.PC)
	sim.dev(ShopDay.PC).present = false
	sim._settle()


# ---------------------------------------------------------------------------

## Everything that is there to be chosen, for the telephone and the hands: [{"what", "how", "by", "at", "minutes", "ok", "why"}].
static func all(sim: NetworkSim) -> Array:
	var out: Array = []
	var kept_ways: bool = Wires.remember(sim, true)  # nothing is done here, only looked at
	for what: String in ShopDay.value("works"):
		if not is_offered(sim, what):
			continue
		for by: String in info(what)["who"]:
			var end: String = end_of(sim, by)
			if end == "" or str(info(what)["at"]) != "" and end != str(info(what)["at"]):
				continue
			for how: String in hows(what):
				var verdict: Dictionary = check(sim, what, how, by)
				out.append({"what": what, "how": how, "by": by, "at": end, "minutes": minutes(sim, what, how), "ok": bool(verdict["ok"]), "why": str(verdict.get("text", ""))})
	Wires.remember(sim, kept_ways)
	return out
