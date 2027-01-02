class_name ShopDay
extends RefCounted
## "Under the packing table": the Wednesday two web pages and a list are moved from Barometerboden to our server while people buy from them. It comes only when Sixten
## Lagerlund got us first, five working days after the envelopes. What is not finished by five is done on the next working day.
##
## This class holds the state, which is a dictionary in SpringJob.shop_day, and says when the day comes, what can be looked at and what a save may hold. The clock and the
## orders are in ShopClock, the work in ShopWork, what is asked and the end of it in ShopEnd, and how long others remember a name in NameMemory. The figures are in
## data/shop_day.json, the words in data/shop_day_words.json and the place in data/shop_net.json. Nothing is left to chance. internal/SHOP_DAY_BUILD.md is the contract.

const PATH := "res://data/shop_day.json"
const WORDS := "res://data/shop_day_words.json"
const SITES_PATH := "res://data/shop_net.json"
const SITE := "barometerboden"
const PC := "bb_pc"
const BOX := "bb_box"
const PRINTER := "bb_printer"
const LAPTOP := "bb_lap"

const TODAY := "today"
const WAITING := "waiting"    ## something is left to do on another day
const OVER := "over"
const STAGES: PackedStringArray = ["today", "waiting", "over"]

## The two ends of the telephone.
const OURS := "ours"
const TABLE := "table"
const SIXTEN := "sixten"
const OWNERS: PackedStringArray = ["shop_clocks", "shop_barometers", "shop_list"]
const SHOPS: PackedStringArray = ["shop_clocks", "shop_barometers"]
const LIST := "shop_list"


static func value(key: String) -> Variant:
	return OutWork.read_file(PATH)[key]


static func words(part: String) -> Variant:
	return OutWork.read_file(WORDS)[part]


static func minutes(key: String) -> int:
	return GameDate.minutes_of(str(value(key)))


## "first": the day it began on, and "nth": 1 for that day and 2 for the next. "other": which end whoever is with us is at, "" before that is chosen. "own": what they
## are doing. "disk": where the disk with the files is, and from when the files on it are. "line": when the files began to go over the line, or -1. "copy": from when the
## files at ours are. "orders": what has come so far. "seen_to": what came of the shop that was stopped. "ran": the minute everything has been counted up to.
static func blank() -> Dictionary:
	return {"stage": TODAY, "day": -1, "first": -1, "nth": 1, "missed": 0, "begun": false, "with": "", "other": "", "changed": false, "own": {}, "old": {"open": true, "on": true, "here": true, "emptied": false},
			"on_disk": {"at": "", "stamp": -1}, "line": -1, "copy": -1, "open": false, "nightly": "", "orders": [], "seen_to": "", "promise": "", "works_at": -1, "parcel": false, "tall": false, "coffee": 0,
			"looked": [], "remarked": [], "says": [], "said": 0, "worked": [], "ran": -1, "causes": [], "told": false, "scrap": -1, "billed": -1}


static func of(firm: Firm) -> Dictionary:
	return firm.spring.shop_day


static func is_on(firm: Firm) -> bool:
	return not of(firm).is_empty()


static func is_today(firm: Firm) -> bool:
	return is_on(firm) and str(of(firm)["stage"]) == TODAY


static func is_over(firm: Firm) -> bool:
	return is_on(firm) and str(of(firm)["stage"]) == OVER


## It is ahead, or going on. March does not begin before it is over. On the last day he expects us it is over when that day is.
static func is_awaited(firm: Firm) -> bool:
	return is_on(firm) and not is_over(firm) and not is_last_day(firm) or _can_come(firm)


## He does not expect us once more after today. What is not done tonight, Jocke does: see ShopEnd.close().
static func is_last_day(firm: Firm) -> bool:
	if not is_today(firm):
		return false
	var its: Dictionary = of(firm)
	return int(its["nth"]) > 1 if bool(its["begun"]) else int(its["missed"]) + 1 >= int(value("missed_most"))


## The player stands in the packing room.
static func is_there(sim: NetworkSim) -> bool:
	return is_today(sim.firm) and sim.place == SITE


## Which end of the telephone the player is at.
static func end_of(sim: NetworkSim) -> String:
	return TABLE if sim.place == SITE else OURS


static func old_address() -> int:
	return Ip.parse(str(OutWork.read_file(SITES_PATH)[SITE]["line"]["start"]["ip"]))


static func host_name(owner: String) -> String:
	return str(value("machines")[owner]["host_name"])


## The three can have machines on our servers from the morning of that day.
static func has_machine_for(firm: Firm, customer: String) -> bool:
	return is_on(firm) and OWNERS.has(customer)


## The machine made for one of the three, or null.
static func machine_of(sim: NetworkSim, owner: String) -> NetworkSim.SimDevice:
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		if machine.customer == owner:
			return machine
	return null


static func listens(sim: NetworkSim, device: NetworkSim.SimDevice, proto: String, port: int) -> bool:
	return device.kind == "vm" and proto == "tcp" and port == int(value("port")) and has_machine_for(sim.firm, device.customer)


# ---------------------------------------------------------------------------
# The dates

static func _can_come(firm: Firm) -> bool:
	return firm.spring.stage == SpringJob.OVER and firm.spring.first == "shop" and not is_on(firm)


## The day it begins, from this day on, or -1.
static func next(firm: Firm, from: int) -> int:
	return GameDate.working_day_from(maxi(from, SpringDays.start_day(firm.spring))) if _can_come(firm) else -1


static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tomorrow: int = GameDate.working_day_from(firm.day + 1)
	var texts: Dictionary = words("calendar")
	if _can_come(firm):
		out.append({"day": next(firm, firm.day + 1), "text": str(texts["first"]), "mark": str(texts["mark"]), "told": true})
	elif is_on(firm) and not is_over(firm) and not is_last_day(firm):
		var its: Dictionary = of(firm)
		out.append({"day": maxi(tomorrow, int(its["day"])), "text": str(texts["first" if int(its["nth"]) == 1 and not bool(its["begun"]) else "again"]), "mark": str(texts["mark"]), "told": true})
	elif is_on(firm) and firm.day < int(of(firm)["scrap"]):
		out.append({"day": int(of(firm)["scrap"]), "text": str(texts["scrap"]), "unforeseen": true, "report": true})
	return out


static func taken(firm: Firm) -> Array[int]:
	var out: Array[int] = []
	if is_over(firm):
		return out
	for one: Dictionary in waiting(firm):
		out.append_array([int(one["day"]), GameDate.working_day_from(int(one["day"]) + 1)])
	return out


## What the day brings. Whoever has not begun is expected on the next working day instead. The second time nobody comes Jocke does all of it, and that is told once.
static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if next(firm, firm.day) == firm.day:
		firm.spring.shop_day = blank()
		Sites.put_in_place(sim, SITE)
		sim.dev(BOX).rules = []
		sim.add_rule(BOX, FirewallRule.tidy({"port": int(value("port")), "to_ip": str(value("old_door")["to"])}))
		_begin(sim, "shop_morning", out)
		return
	if not is_on(firm):
		return
	var its: Dictionary = of(firm)
	if str(its["stage"]) == TODAY:
		var has_begun: bool = its["begun"]
		ShopEnd.close(sim)
		if is_over(firm) and not has_begun:
			out.append({"type": "shop_jocke", "day": firm.day, "amount": int(SpringJob.value("shop")["once"])})
	if not bool(its["told"]):
		_after_the_night(sim, out)
	if str(its["stage"]) == WAITING and firm.day >= int(its["day"]) and GameDate.is_working_day(firm.day):
		_begin(sim, "shop_second" if bool(its["begun"]) else "shop_again", out)
	elif firm.day == int(its["scrap"]):
		out.append({"type": "shop_scrap", "day": firm.day})


## Who came in the night, and where they were taken. When the work is over, the ones who found nothing are told of in the morning.
static func _after_the_night(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var its: Dictionary = of(sim.firm)
	if not bool(its["begun"]):
		return
	ShopClock.run(sim, sim.firm.day * NameMemory.DAY + minutes("leaves"))
	if is_over(sim.firm):
		its["told"] = true
		var lost: Array = ShopClock.lost_since(its, int(its["day"]) * NameMemory.DAY + minutes("ends"))
		if not lost.is_empty():
			out.append({"type": "shop_lost" if lost.size() > 1 else "shop_lost_one", "day": sim.firm.day, "orders": ShopClock.count_text(lost.size()), "amount": ShopClock.sum(lost)})


static func _begin(sim: NetworkSim, event: String, out: Array[Dictionary]) -> void:
	var its: Dictionary = of(sim.firm)
	its.merge({"stage": TODAY, "day": sim.firm.day, "with": SpringJob.goes_along(sim.firm), "other": "", "changed": false, "own": {}, "parcel": false}, true)
	if not bool(its["begun"]):
		its["first"] = sim.firm.day
		its["orders"] = []
		its["worked"] = ShopEnd.who_gets_in(sim)
	sim.firm.clock = minutes("leaves")
	its["ran"] = ShopClock.now(sim.firm)
	if not sim.name_memory.is_on:
		sim.name_memory.start(_names_today(sim), its["ran"])
	lay_out(sim)
	out.append({"type": event, "day": sim.firm.day, "needs_player": true})


## Where every name leads on the morning it begins to count how long others remember it.
static func _names_today(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {}
	for customer: String in sim.firm.customers.ids():
		out[str(sim.firm.customers.info("host_name", customer))] = int(sim.firm.customers.of(customer)["name_ip"])
	for owner: String in SHOPS:
		out[host_name(owner)] = old_address()
	return out


## The place is on the map while we are expected there, and is only heard of on the phone before and after it.
static func lay_out(sim: NetworkSim) -> void:
	var info: Dictionary = (OutWork.read_file(SITES_PATH)[SITE] as Dictionary).duplicate(true)
	info["by_phone"] = not is_today(sim.firm)
	sim._sites[SITE] = info


static func refuse(sim: NetworkSim, code: String, values: Dictionary = {}, field: String = "") -> Dictionary:
	return NetCommand.refuse(code, sim.error_text(code, values), field)


# ---------------------------------------------------------------------------
# There and back

static func check_drive(sim: NetworkSim, to: String) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	if not is_today(sim.firm):
		return refuse(sim, "SHOP_NOT_TODAY", {"date": SpringJob._date(int(its["day"]))} if is_on(sim.firm) and not is_over(sim.firm) else {"date": ""})
	if not to in [OURS, TABLE]:
		return refuse(sim, "UNKNOWN_PLACE", {}, "to")
	if to == end_of(sim):
		return refuse(sim, "ALREADY_THERE", {"place": Sites.called(sim, SITE if to == TABLE else sim.place)}, "to")
	if to == TABLE and sim.firm.clock + int(value("drive")) + int(value("step")) > minutes("ends"):
		return refuse(sim, "SHOP_TOO_LATE")
	if str(its["with"]) != "" and str(its["other"]) != "":
		var called: Dictionary = {"who": Staff.info(str(its["with"]))["called"]}
		if bool(its["changed"]):
			return refuse(sim, "SHOP_ONE_CHANGE", called)
		if not (its["own"] as Dictionary).is_empty():
			return refuse(sim, "SHOP_BUSY", called.merged({"time": GameDate.time_text(int(its["own"]["until"]) % NameMemory.DAY)}))
	return NetCommand.accept()


## Whoever is with us takes the other end, and the two change places when the player drives again. A disk under the table goes along to ours whoever drives.
static func drive(sim: NetworkSim, to: String) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	var is_first: bool = not (its["looked"] as Array).has("door")
	its["begun"] = true
	if str(its["with"]) != "":
		its["changed"] = str(its["other"]) != ""
		its["other"] = OURS if to == TABLE else TABLE
	if str(its["on_disk"]["at"]) == TABLE and (to == OURS or bool(its["changed"])):
		its["on_disk"]["at"] = OURS
	if to == TABLE:
		OutWork.leave(sim)
		sim.place = SITE
		ShopClock.spend(sim, maxi(int(value("drive")), minutes("starts") - sim.firm.clock))
	else:
		sim.place = NetworkSim.GARAGE
		OutWork.arrive(sim)
		ShopClock.spend(sim, int(value("drive")))
	sim._settle()
	if to == TABLE and is_first:
		(its["looked"] as Array).append("door")
		for line: Dictionary in words("door")["first" if str(its["with"]) == "" else "first_with"]:
			ShopClock.say(sim, str(line["who"]), str(line["text"]), called(sim))
	return {"place": sim.place, "clock": sim.firm.clock}


## Whoever is with us, for the texts.
static func called(sim: NetworkSim) -> Dictionary:
	var with: String = str(of(sim.firm)["with"])
	return {"who": str(Staff.info(with)["called"]) if with != "" else "", "firm": sim.firm.customers.firm_name}


static func spots() -> Array:
	return (words("looks") as Dictionary).keys()


static func check_look(sim: NetworkSim, spot: String) -> Dictionary:
	if not is_there(sim):
		return refuse(sim, "SPRING_NOT_THERE")
	return NetCommand.accept() if spots().has(spot) else refuse(sim, "SPRING_NO_SPOT", {}, "spot")


static func look(sim: NetworkSim, spot: String) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	var is_new: bool = not (its["looked"] as Array).has(spot)
	if is_new:
		(its["looked"] as Array).append(spot)
	var texts: Dictionary = words("looks")[spot]
	var key: String = "text"
	if spot == "under_table" and not bool(its["old"]["here"]):
		key = "clock" if bool(its["tall"]) else "gone"
	elif spot == "under_table" and not bool(its["old"]["on"]):
		key = "off"
	return {"text": str(texts[key]), "first": is_new}


## What Sixten Lagerlund wrote that morning. The page for the names is reached from it for as long as we work there.
static func mails(firm: Firm) -> Array:
	if not is_on(firm):
		return []
	var texts: Dictionary = words("mail")
	var out: Dictionary = {"id": "shop_names", "day": int(of(firm)["first"]), "at": GameDate.minutes_of(str(texts["time"])), "from": texts["from"], "subject": texts["subject"], "lines": texts["lines"]}
	if is_today(firm):
		out["actions"] = [{"id": "shop_names", "text": str(texts["open"])}]
	return [out]


# ---------------------------------------------------------------------------
# What others ask

## Which of the three somebody would notice the end of: one of our lamps asks for it, at any address that leads there.
static func watched(sim: NetworkSim) -> Array[String]:
	var out: Array[String] = []
	for owner: String in OWNERS:
		var machine: NetworkSim.SimDevice = machine_of(sim, owner)
		if machine != null and machine.on and not ShopEnd.lamps_that_see(sim, machine).is_empty():
			out.append(owner)
	return out


## Which of the three are copied every night, and to where: owner -> "other" for another server than their own, or "same" for the disk they live on.
static func copied(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {}
	var to: String = str(of(sim.firm).get("nightly", ""))
	for owner: String in OWNERS:
		var machine: NetworkSim.SimDevice = machine_of(sim, owner)
		if to != "" and machine != null:
			out[owner] = "same" if sim.host_of(machine.id) == to else "other"
	return out


## How the three are made: owner -> {"machine", "memory", "disk", "server", "nic", "vlan", "ip", "doors": [{"outside", "port", "from"}], "watched", "copied"}. A key is missing when there is no such machine.
static func how_it_is(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {}
	if not is_on(sim.firm):
		return out
	var seen: Array[String] = watched(sim)
	var kept: Dictionary = copied(sim)
	for owner: String in OWNERS:
		var machine: NetworkSim.SimDevice = machine_of(sim, owner)
		if machine != null:
			var ip: String = Ip.to_text(sim.port_address(machine.id + "/" + Hosting.PORT))
			out[owner] = {"machine": machine.id, "memory": machine.memory, "disk": machine.disk, "server": sim.host_of(machine.id), "nic": Hosting.nic_of(machine), "vlan": machine.vlan, "ip": ip,
					"doors": ShopEnd.doors_to(sim, ip), "watched": seen.has(owner), "copied": str(kept.get(owner, ""))}
	return out


# ---------------------------------------------------------------------------
# The state for the game, and the save

## What Jocke says about the day after, when something was left there, or "".
static func _left(sim: NetworkSim) -> String:
	var its: Dictionary = of(sim.firm)
	if str(its["stage"]) != WAITING or not bool(its["begun"]):
		return ""
	var faults: Array = ShopEnd.faults(sim)
	var at: int = maxi(GameDate.working_day_from(sim.firm.day + 1), int(its["day"]))
	var texts: Dictionary = words("left")
	var what: String = "orders" if not faults.is_empty() and str(faults[0]["id"]) in ["orders", "order"] else "other"
	return str(texts[what]).format({"date": texts["tomorrow"] if at == sim.firm.day + 1 else str(texts["on"]).format({"date": SpringJob._date(at)})})


static func snapshot(sim: NetworkSim) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	var out: Dictionary = its.duplicate(true)
	out["is_today"] = is_today(sim.firm)
	out["pad"] = ShopEnd.pad(sim) if is_over(sim.firm) else []
	if not is_today(sim.firm):
		out["left"] = _left(sim)
		return out
	out["end"] = end_of(sim)
	out["works"] = ShopWork.all(sim)
	out["faults"] = ShopEnd.faults(sim)
	out["by_hour"] = (value("by_hour") as Array).duplicate()
	out["files"] = (value("files") as Dictionary).duplicate()
	out["line_done"] = int(its["line"]) + int(value("files")["minutes"]) if int(its["line"]) >= 0 else -1
	out["printer"] = ShopEnd.printer_works(sim)
	out["ours"] = IspLines.own_addresses(sim).map(func(one: int) -> String: return Ip.to_text(one))
	out["packing"] = Ip.to_text(old_address())
	out["names"] = []
	for owner: String in SHOPS:
		var records: Array = sim.name_memory.records(host_name(owner))
		(out["names"] as Array).append({"owner": owner, "name": host_name(owner), "ip": Ip.to_text(int(records[-1]["ip"])), "minutes": int(records[-1]["minutes"]),
				"all_know": maxi(NameMemory.all_know_by(records), 0), "is_old": int(records[-1]["ip"]) == old_address()})
	return out


static func is_sound(raw: Variant, firm_stage: String, first: String) -> bool:
	if not Care._same_shape(raw, blank()) or firm_stage != SpringJob.OVER or first != "shop":
		return false
	var its: Dictionary = raw
	if not STAGES.has(str(its["stage"])) or not int(its["nth"]) in [1, 2] or int(its["first"]) < 0 or int(its["day"]) < int(its["first"]) or int(its["missed"]) < 0 or int(its["said"]) < (its["says"] as Array).size():
		return false
	if str(its["with"]) != "" and not Staff.PEOPLE.has(str(its["with"])) or not str(its["other"]) in ["", OURS, TABLE] or str(its["with"]) == "" and (str(its["other"]) != "" or not (its["own"] as Dictionary).is_empty()):
		return false
	if not str(its["on_disk"]["at"]) in ["", OURS, TABLE] or not str(its["nightly"]) in ["", Hosting.FIRST, Hosting.SECOND] or not str(its["seen_to"]) in ["", "lamp", "empty", "nobody"]:
		return false
	if str(its["promise"]) != "" and not (value("works")["say"]["hows"] as Array).has(str(its["promise"])) or not int(its["coffee"]) in [0, 1, 2]:
		return false
	var own: Dictionary = its["own"]
	if not own.is_empty() and not (Care._same_shape(own, {"what": "", "how": "", "from": 0, "until": 0}) and (value("works") as Dictionary).has(str(own["what"])) and int(own["until"]) >= int(own["from"])):
		return false
	if not (its["orders"] as Array).all(func(one: Variant) -> bool:
			return Care._same_shape(one, {"id": "", "at": 0, "where": "", "why": "", "twice": false, "paper": false}) and not ShopClock.order_info(str(one["id"])).is_empty() and str(one["where"]) in ["old", "new", "lost"]):
		return false
	if not (its["says"] as Array).all(func(one: Variant) -> bool: return Care._same_shape(one, {"n": 0, "who": "", "text": "", "at": 0})):
		return false
	if not (its["causes"] as Array).all(func(one: Variant) -> bool: return Care._same_shape(one, {"id": "", "number": 0}) and (words("pad")["causes"] as Dictionary).has(str(one["id"]))):
		return false
	return (its["looked"] as Array).all(func(one: Variant) -> bool: return one is String and (one == "door" or spots().has(one))) and ((its["worked"] as Array) + (its["remarked"] as Array)).all(func(one: Variant) -> bool: return one is String)


static func fits(sim: NetworkSim) -> bool:
	if not is_on(sim.firm):
		return not sim.name_memory.is_on and sim.place != SITE and not Sites.is_known(sim, SITE)
	var its: Dictionary = of(sim.firm)
	if not sim.name_memory.is_on or not Sites.is_known(sim, SITE) or not sim.firm.lines.has(SITE) or int(its["day"]) < sim.firm.day and is_today(sim.firm):
		return false
	if not Array(SHOPS).all(func(owner: String) -> bool: return sim.name_memory.has(host_name(owner))):
		return false
	return (sim.place != SITE or is_today(sim.firm)) and sim.is_present(PC) == bool(its["old"]["here"])
