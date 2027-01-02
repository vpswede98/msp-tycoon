class_name ShopClock
extends RefCounted
## The clock of the day at Barometerboden, and who buys something while it goes. Orders come at the minutes in data/shop_day.json, to wherever the name leads that customer
## at that minute, and never by chance. The clock moves with the work and with nothing else: see ShopWork, which begins the work and says what comes of it. At ours the
## player's own commands take their usual time, and after() counts what happened meanwhile.
##
## Minutes here are counted from the first day of the game: see now().

const SAYS_KEPT := 60


static func now(firm: Firm) -> int:
	return firm.day * NameMemory.DAY + firm.clock


## Time goes by for the player.
static func spend(sim: NetworkSim, minutes: int) -> void:
	sim.firm.clock += minutes
	run(sim, now(sim.firm))


## After every command on that day.
static func after(sim: NetworkSim) -> void:
	run(sim, now(sim.firm))
	ShopEnd.note_works(sim)


## Everything that happens up to and with this minute, in the order it happens.
static func run(sim: NetworkSim, until: int) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	var before: int = its["ran"]
	while true:
		var first: Dictionary = {}
		var at: int = until + 1
		for order: Dictionary in to_come(its):
			if order_minute(its, order) < at:
				at = order_minute(its, order)
				first = order
		var own: Dictionary = its["own"]
		if not own.is_empty() and int(own["until"]) < at:
			at = int(own["until"])
			first = {"own": own}
		var line_ends: int = int(its["line"]) + int(ShopDay.value("files")["minutes"])
		if int(its["line"]) >= 0 and line_ends < at:
			at = line_ends
			first = {"line": true}
		if first.is_empty():
			break
		its["ran"] = maxi(int(its["ran"]), at)
		if first.has("own"):
			its["own"] = {}
			ShopWork.finish(sim, str(own["what"]), str(own["how"]), str(its["with"]), int(own["from"]), at)
		elif first.has("line"):
			_line_ends(sim, at)
		else:
			_order(sim, first, at)
	if sim.place == ShopDay.SITE and before < sim.firm.day * NameMemory.DAY + ShopDay.minutes("post") and until >= sim.firm.day * NameMemory.DAY + ShopDay.minutes("post"):
		say(sim, ShopDay.SIXTEN, str(ShopDay.words("post")), {}, ShopDay.minutes("post"))
	its["ran"] = maxi(int(its["ran"]), until)


## All the files have come over the line, if there is still somewhere to put them.
static func _line_ends(sim: NetworkSim, at: int) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	var from: int = int(its["line"])
	its["line"] = -1
	var stands: bool = ShopWork.has_machines(sim) and bool(its["old"]["on"])
	if stands:
		its["copy"] = maxi(int(its["copy"]), from)
	say(sim, "", str(ShopDay.words("line")["done" if stands else "broken"]), {}, at)


# ---------------------------------------------------------------------------
# The orders

static func order_info(id: String) -> Dictionary:
	for one: Dictionary in (ShopDay.value("orders") as Array) + [ShopDay.value("last")]:
		if str(one["id"]) == id:
			return one
	return {}


static func owner_of(order: Dictionary) -> String:
	return "shop_" + str(order["shop"])


## Those who have not come yet.
static func to_come(its: Dictionary) -> Array:
	var come: Array = (its["orders"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))
	return (ShopDay.value("orders") as Array).filter(func(order: Dictionary) -> bool: return not come.has(str(order["id"])) and order_minute(its, order) > int(its["ran"]))


static func _day_of(its: Dictionary, nth: int) -> int:
	var first: int = int(its["first"])
	return first + nth - 1 if nth < 2 else GameDate.working_day_from(first + 1)


static func order_minute(its: Dictionary, order: Dictionary) -> int:
	return _day_of(its, int(order["day"])) * NameMemory.DAY + GameDate.minutes_of(str(order["at"]))


## When they last asked where the shop is: "<day> <time>", with 0 for the day before the first.
static func looked_minute(its: Dictionary, order: Dictionary) -> int:
	var parts: PackedStringArray = str(order["looked"]).split(" ")
	return _day_of(its, parts[0].to_int()) * NameMemory.DAY + GameDate.minutes_of(parts[1])


static func _order(sim: NetworkSim, order: Dictionary, at: int) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	var owner: String = owner_of(order)
	var address: int = NameMemory.known(sim.name_memory.records(ShopDay.host_name(owner)), looked_minute(its, order), at)
	take_order(sim, order, where(sim, owner, address), at)


static func take_order(sim: NetworkSim, order: Dictionary, found: Dictionary, at: int) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	var is_old: bool = str(found["where"]) == "old"
	var prints: bool = is_old or str(found["where"]) == "new" and ShopEnd.printer_works(sim)
	(its["orders"] as Array).append({"id": str(order["id"]), "at": at, "where": str(found["where"]), "why": str(found["why"]), "twice": false, "paper": prints})
	var is_day: bool = ShopDay.is_today(sim.firm) and at <= now(sim.firm) and at / NameMemory.DAY == sim.firm.day
	if str(found["where"]) != "lost":
		if is_old and bool(its["open"]):
			_note_stray(sim, at, is_day)
		return
	cause(its, "lost_" + str(found["why"]), int(order["kr"]))
	if is_day:
		say(sim, ShopDay.SIXTEN, str(ShopDay.words("lost")[str(found["why"])]), order_values(order), at)


## The shop is open at ours, and somebody still came to the table.
static func _note_stray(sim: NetworkSim, at: int, is_day: bool) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	if is_day and not (its["causes"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == "strays"):
		say(sim, ShopDay.SIXTEN, str(ShopDay.words("stray")), {}, at)
	cause(its, "strays", 1)


## Where somebody ends up who goes to this address: {"where": "old", "new" or "lost", "why"}.
static func where(sim: NetworkSim, owner: String, address: int) -> Dictionary:
	var its: Dictionary = ShopDay.of(sim.firm)
	var answerer: String = answers(sim, str(ShopDay.value("visitor")), address)
	if address == ShopDay.old_address():
		if not bool(its["old"]["on"]) or not bool(its["old"]["here"]) or answerer != ShopDay.PC:
			return {"where": "lost", "why": "off"}
		return {"where": "old", "why": ""} if bool(its["old"]["open"]) else {"where": "lost", "why": "shut"}
	var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, owner)
	if machine == null or answerer != machine.id:
		return {"where": "lost", "why": "nobody"}
	return {"where": "new", "why": ""} if bool(its["open"]) else {"where": "lost", "why": "closed"}


## Who answers on the shops' port at this address, or "".
static func answers(sim: NetworkSim, from: String, address: int, port: int = -1) -> String:
	if address < 0:
		return ""
	var result: Dictionary = sim.connect_port(from, address, port if port > 0 else int(ShopDay.value("port")))
	return str((result["forward"] as Array)[-1]["device"]) if str(result["code"]) == "OK" else ""


## The orders that are under the table and not in what was copied to ours.
static func only_under_table(its: Dictionary) -> Array:
	return (its["orders"] as Array).filter(func(one: Dictionary) -> bool: return str(one["where"]) == "old" and int(one["at"]) > int(its["copy"]))


static func lost_since(its: Dictionary, minute: int) -> Array:
	return (its["orders"] as Array).filter(func(one: Dictionary) -> bool: return str(one["where"]) == "lost" and int(one["at"]) >= minute)


static func sum(orders: Array) -> int:
	return orders.reduce(func(so_far: int, one: Dictionary) -> int: return so_far + int(order_info(str(one["id"]))["kr"]), 0)


static func count_text(number: int) -> String:
	var texts: Array = ShopDay.words("numbers")
	return str(texts[number]) if number < texts.size() else str(number)


static func order_values(order: Dictionary) -> Dictionary:
	var people: Dictionary = ShopDay.words("people")
	return {"name": people[str(order["id"])], "kr": SchoolWork.kr(int(order["kr"]))}


# ---------------------------------------------------------------------------

## What made a difference, for the pad.
static func cause(its: Dictionary, id: String, number: int = 0) -> void:
	for one: Dictionary in its["causes"]:
		if str(one["id"]) == id:
			one["number"] += number
			return
	(its["causes"] as Array).append({"id": id, "number": number})


## Something is said or seen. "who" is "" for what anybody can see. It is kept in the state, so that what happens while the player works at something else is told too.
static func say(sim: NetworkSim, who: String, text: String, values: Dictionary = {}, at: int = -1) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	its["said"] += 1
	(its["says"] as Array).append({"n": int(its["said"]), "who": who, "text": HomeTalk.voice(who, text.format(values)), "at": (at if at >= 0 else now(sim.firm)) % NameMemory.DAY})
	if (its["says"] as Array).size() > SAYS_KEPT:
		its["says"] = (its["says"] as Array).slice(-SAYS_KEPT)
