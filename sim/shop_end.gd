class_name ShopEnd
extends RefCounted
## What has to be so when the day at Barometerboden is over, asked of the network and of nothing else, so any way that works is right. Then the shop that is stopped to see
## whether anybody notices, the end of the day, the pad, and the bill.

const LAMP_SEES := "lamp"


# ---------------------------------------------------------------------------
# The ways in

## Every rule that leads to this inside address: [{"outside", "port", "from"}].
static func doors_to(sim: NetworkSim, ip: String) -> Array:
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	if gate == null or ip == "":
		return []
	return gate.rules.filter(func(rule: Dictionary) -> bool: return str(rule["action"]) == FirewallRule.ALLOW and str(rule["to_ip"]) == ip).map(
			func(rule: Dictionary) -> Dictionary: return {"outside": int(rule["outside"]), "port": int(rule["port"]), "from": str(rule["from"])})


## Whether somebody at this device gets to this machine from outside, by any rule there is.
static func gets_in(sim: NetworkSim, from: String, machine: NetworkSim.SimDevice) -> bool:
	var own: Array[int] = IspLines.own_addresses(sim)
	for door: Dictionary in doors_to(sim, Ip.to_text(sim.port_address(machine.id + "/" + Hosting.PORT))):
		if int(door["outside"]) > own.size():
			continue
		var port: int = int(door["port"]) if int(door["port"]) > 0 else int(ShopDay.value("port"))
		if ShopClock.answers(sim, from, own[int(door["outside"]) - 1], port) == machine.id:
			return true
	return false


## Whether whoever asks for the shop's name now comes to our machine for it.
static func opens_by_name(sim: NetworkSim, owner: String) -> bool:
	var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, owner)
	return machine != null and ShopClock.answers(sim, str(ShopDay.value("visitor")), sim.name_memory.address(ShopDay.host_name(owner))) == machine.id


## One of the two shops, or the list, cannot be reached from outside yet.
static func has_closed_door(sim: NetworkSim) -> bool:
	return Array(ShopDay.OWNERS).any(func(owner: String) -> bool:
		var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, owner)
		return machine == null or not gets_in(sim, ShopDay.LAPTOP if owner == ShopDay.LIST else str(ShopDay.value("visitor")), machine))


## The orders are printed from the list, so the printer has to get there by itself once the computer is no longer what it hangs on.
static func printer_works(sim: NetworkSim) -> bool:
	var list: NetworkSim.SimDevice = ShopDay.machine_of(sim, ShopDay.LIST)
	return list != null and list.on and sim.peer_of(ShopDay.PRINTER + "/eth0") != "" and gets_in(sim, ShopDay.PRINTER, list)


# ---------------------------------------------------------------------------
# What is wrong

## Those of our customers who get in where they should this morning.
static func who_gets_in(sim: NetworkSim) -> Array:
	return Array(sim.firm.customers.ids()).filter(func(customer: String) -> bool:
		return sim.firm.customers.has_come_to("reached", customer) and str(Tries._tries_from_home(sim, customer, false)[-1]["code"]) == "OK")


## Somebody who got in this morning may have been cut off for a moment while something was moved. The ones who get in again are no fault.
static func note_works(sim: NetworkSim) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	if str(its["stage"]) != ShopDay.TODAY or int(its["works_at"]) >= 0:
		return
	var kept_ways: bool = Wires.remember(sim, true)
	if faults(sim).is_empty():
		its["works_at"] = ShopClock.now(sim.firm)
	Wires.remember(sim, kept_ways)


## What is not as he wants it, in the order it is mended: [{"id", "text"}]. Empty when the day is done.
static func faults(sim: NetworkSim) -> Array:
	var its: Dictionary = ShopDay.of(sim.firm)
	var out: Array = []
	var three: Array[NetworkSim.SimDevice] = []
	for owner: String in ShopDay.OWNERS:
		var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, owner)
		var size: Dictionary = ShopDay.value("machines")[owner]
		if machine == null:
			out.append(_fault("no_machine", owner))
			continue
		three.append(machine)
		if not machine.on:
			out.append(_fault("machine_off", owner))
		elif machine.memory < int(size["memory"]) or machine.disk < int(size["disk"]):
			out.append(_fault("small", owner, {"memory": size["memory"], "disk": size["disk"]}))
	if int(its["copy"]) < 0:
		out.append(_fault("files"))
	elif bool(its["old"]["here"]) and not ShopClock.only_under_table(its).is_empty():
		out.append(_fault("orders" if ShopClock.only_under_table(its).size() > 1 else "order"))
	if not bool(its["open"]):
		out.append(_fault("closed"))
	if three.size() == ShopDay.OWNERS.size():
		_doors(sim, out)
		_apart(sim, three, out)
	var still: Array = who_gets_in(sim) if not (its["worked"] as Array).is_empty() else []
	for customer: String in its["worked"]:
		if not still.has(customer):
			out.append(_fault("others", "", {"customer": sim.firm.customers.called(customer)}))
			break
	if (its["orders"] as Array).any(func(one: Dictionary) -> bool: return bool(one["twice"])):
		out.append(_fault("twice"))
	if not printer_works(sim):
		out.append(_fault("printer"))
	if str(its["seen_to"]) == "":
		out.append(_fault("notice"))
	if bool(its["old"]["here"]):
		out.append(_fault("computer"))
	return out


static func _doors(sim: NetworkSim, out: Array) -> void:
	for owner: String in ShopDay.SHOPS:
		if sim.name_memory.address(ShopDay.host_name(owner)) == ShopDay.old_address():
			out.append(_fault("name", owner, {"name": ShopDay.host_name(owner)}))
		elif not opens_by_name(sim, owner):
			out.append(_fault("shop", owner, {"name": ShopDay.host_name(owner)}))
	var list: NetworkSim.SimDevice = ShopDay.machine_of(sim, ShopDay.LIST)
	if not gets_in(sim, ShopDay.LAPTOP, list):
		out.append(_fault("list"))
	if gets_in(sim, str(ShopDay.value("visitor")), list):
		out.append(_fault("list_open"))


## The three reach nobody else of ours, and nobody else reaches them. What they do with each other is their own.
static func _apart(sim: NetworkSim, three: Array[NetworkSim.SimDevice], out: Array) -> void:
	var others: Array[NetworkSim.SimDevice] = []
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		if not three.has(machine) and machine.customer != "" and machine.on:
			others.append(machine)
	for machine: NetworkSim.SimDevice in three:
		for other: NetworkSim.SimDevice in others:
			if _reach(sim, machine, other) or _reach(sim, other, machine):
				out.append(_fault("apart", "", {"machine": machine.name, "other": other.name}))
				return
		for pc: NetworkSim.SimDevice in sim.office_pcs():
			if _reach(sim, machine, pc):
				out.append(_fault("apart_pc", "", {"machine": machine.name, "other": pc.name}))
				return


static func _reach(sim: NetworkSim, from: NetworkSim.SimDevice, to: NetworkSim.SimDevice) -> bool:
	var there: int = sim.port_address(to.id + "/" + to.port_order[0])
	if not from.on or sim.gets_to(from.id, there, to.id).is_empty():
		return false
	# Only the port that the shops have open to the whole world, so that a lamp can ask there: that lets nobody in who wasn't in before.
	return ReachPorts.let_through(sim, from.id, there) != [{"proto": "tcp", "port": int(ShopDay.value("port"))}]


static func _fault(id: String, owner: String = "", values: Dictionary = {}) -> Dictionary:
	var texts: Dictionary = ShopDay.words("faults")
	var named: Dictionary = {"which": ShopDay.words("owners")[owner]} if owner != "" else {}
	return {"id": id, "text": str(texts[id]).format(values.merged(named))}


# ---------------------------------------------------------------------------
# "I want to see that you notice"

## The lamps that are green now and red without this machine.
static func lamps_that_see(sim: NetworkSim, machine: NetworkSim.SimDevice) -> Array[int]:
	var out: Array[int] = []
	if sim.firm.care.watches.is_empty() or not machine.on:
		return out
	var before: Array[Dictionary] = Watch.look(sim)
	var found: Dictionary = sim._site_found
	machine.on = false
	sim._site_found = {}
	var after: Array[Dictionary] = Watch.look(sim)
	machine.on = true
	sim._site_found = found
	for i: int in before.size():
		if str(before[i]["state"]) == Watch.OK and str(after[i]["state"]) != Watch.OK:
			out.append(int(before[i]["id"]))
	return out


## One of the shops is stopped, and he looks at the clocks. Whoever is at ours calls him when the lamp goes red. It is started again after that.
static func test(sim: NetworkSim, owner: String, at: int) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	var sees: bool = bool(sim.firm.care.lamp.get("hangs", false)) and not lamps_that_see(sim, ShopDay.machine_of(sim, owner)).is_empty()
	var somebody: bool = ShopDay.end_of(sim) == ShopDay.OURS or str(its["with"]) != "" and str(its["other"]) == ShopDay.OURS
	var came: String = "nobody" if not sees else LAMP_SEES if somebody else "empty"
	if str(its["seen_to"]) != "":
		came = came if came == LAMP_SEES else str(its["seen_to"])
	its["seen_to"] = came
	var texts: Dictionary = ShopDay.words("test")
	for line: Dictionary in texts["stops"] + texts[came]:
		var who: String = str(line["who"])
		var text: Variant = line["text"]
		if who == "ours":
			who = str(its["with"]) if ShopDay.end_of(sim) == ShopDay.TABLE else ShopWork.YOU
			text = text[who]
		ShopClock.say(sim, who, str(text), ShopDay.called(sim).merged({"which": ShopDay.words("owners")[owner]}), at)


# ---------------------------------------------------------------------------
# The end of the day

## It is left for today: he goes home at five, whatever is done. The clocks strike, and the player is home again.
static func finish_day(sim: NetworkSim) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	if not (its["own"] as Dictionary).is_empty():
		var until: int = int(its["own"]["until"])
		ShopClock.spend(sim, maxi(0, until - ShopClock.now(sim.firm)))
	var five: int = ShopDay.minutes("ends")
	if sim.firm.clock < five:
		ShopClock.spend(sim, five - sim.firm.clock)
	close(sim)
	if sim.place == ShopDay.SITE:
		sim.place = NetworkSim.GARAGE
		OutWork.arrive(sim)
	sim.firm.clock = maxi(sim.firm.clock, sim.firm.evening())
	ShopDay.lay_out(sim)
	sim._settle()


## What is so now is what the day came to. The first order through ours is Rolf's, when there is a way for it. What is wrong on the second day is done by Jocke,
## and so is everything when nobody has come there for the second time.
static func close(sim: NetworkSim) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	var day_ends: int = int(its["day"]) * NameMemory.DAY + ShopDay.minutes("ends")
	ShopClock.run(sim, day_ends)
	var is_absent: bool = not bool(its["begun"])
	var is_last: bool = ShopDay.is_last_day(sim.firm)
	if is_absent:
		its["missed"] += 1
	if is_absent and not is_last:
		its["stage"] = ShopDay.WAITING
		its["day"] = GameDate.working_day_from(int(its["day"]) + 1)
		_home(sim)
		return
	if not (its["own"] as Dictionary).is_empty():
		its["own"] = {}
	var is_done: bool = faults(sim).is_empty()
	if not is_done and not is_last:
		its["stage"] = ShopDay.WAITING
		its["nth"] = 2
		its["day"] = GameDate.working_day_from(int(its["day"]) + 1)
		_say_leave(sim, "tomorrow" if int(its["day"]) == day_ends / NameMemory.DAY + 1 else "later", day_ends)
		_home(sim)
		return
	if not is_absent:
		_say_leave(sim, "done" if is_done else "jocke", day_ends)
	if not is_done:
		its["begun"] = true
		ShopHands.rest(sim)
		ShopClock.cause(its, "jocke_alone" if is_absent else "jocke")
	var last: Dictionary = ShopDay.value("last")
	var found: Dictionary = ShopClock.where(sim, ShopClock.owner_of(last), sim.name_memory.address(ShopDay.host_name(ShopClock.owner_of(last))))
	if str(found["where"]) == "new" and not (its["orders"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == str(last["id"])):
		ShopClock.take_order(sim, last, found, int(its["day"]) * NameMemory.DAY + ShopDay.minutes("last_order"))
	if int(its["works_at"]) < 0:
		its["works_at"] = day_ends
	its["tall"] = true
	its["stage"] = ShopDay.OVER
	if not bool(its["old"]["emptied"]):
		its["scrap"] = GameDate.working_day_from(int(its["day"]) + int(ShopDay.value("scrap_after")))
	_home(sim)


static func _say_leave(sim: NetworkSim, key: String, at: int) -> void:
	ShopClock.say(sim, ShopDay.SIXTEN, str(ShopDay.words("leave")[key]), {"date": SpringJob._date(int(ShopDay.of(sim.firm)["day"]))}, at)


static func _home(sim: NetworkSim) -> void:
	if sim.place == ShopDay.SITE:
		sim.place = NetworkSim.GARAGE
		OutWork.arrive(sim)
	ShopDay.lay_out(sim)
	sim._settle()


# ---------------------------------------------------------------------------
# The pad and the money

## [{"text"}]: what the player said it would take, what it took, and one short line for each thing that made a difference. No total, and no grade.
static func pad(sim: NetworkSim) -> Array:
	var its: Dictionary = ShopDay.of(sim.firm)
	var texts: Dictionary = ShopDay.words("pad")
	var out: Array = []
	var took: Dictionary = {"time": GameDate.time_text(int(its["works_at"]) % NameMemory.DAY), "said": str(its["promise"])}
	@warning_ignore("integer_division")
	var is_first_day: bool = int(its["works_at"]) / NameMemory.DAY == int(its["first"])
	if str(its["promise"]) != "":
		out.append({"text": str(texts["said"]).format(took)})
	out.append({"text": str(texts["took" if is_first_day else "took_two"]).format(took)})
	for one: Dictionary in its["causes"]:
		var line: Variant = texts["causes"][str(one["id"])]
		var number: int = int(one["number"])
		if line is Array:
			line = line[0 if number == 1 else 1]
		out.append({"text": str(line).format({"kr": SchoolWork.kr(number), "count": ShopClock.count_text(number)})})
	return out


## What is paid once goes out by itself with the month.
static func money(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not ShopDay.is_over(firm) or int(ShopDay.of(firm)["billed"]) >= 0 or int(GameDate.of(firm.day)["day"]) != int(firm.isp_value("bill_day")):
		return out
	ShopDay.of(firm)["billed"] = firm.day
	var once: int = int(SpringJob.value("shop")["once"])
	firm._write(once, str(ShopDay.words("book")), Firm.ONCE, str((Staff.file()["book"] as Dictionary)["work"]))
	out.append({"type": "shop_paid", "day": firm.day, "amount": once})
	return out
