class_name MillWork
extends RefCounted
## The sawmill: when Rolf stands in the door, what the evenings there lead to, and what he pays. What has been said
## is kept in MillJob, and what works is asked of SiteCheck. OutWork asks here for its share of everything.

const MILL := "mill"
const ROLF := "rolf"
const OFFICE_PC := "m_pc"
## What Rolf shows in the office, and so what is on the drawing from then on.
const SHOWN_BY_ROLF: PackedStringArray = ["m_fibre", "m_router", "m_office", "m_pc"]
const SAW_PC := "m_saw"
const ORDERS := "orders"
const INTERNET := "internet"
const POST: PackedStringArray = ["m_half", "m_new", "m_r5"]
const FIBRE: PackedStringArray = ["m_fo", "m_fs"]
## In "looked", when a ping between the two houses has not got over because of the cable.
const PINGED := "ping_yard"
## Also in "looked": the player has seen the list go away at the saw house, and has seen it stay since it was mended.
const SEEN_GO := "list_gone"
const SEEN_STAY := "list_stays"
## And the saw has been heard running late, the one time it does.
const LAST_LOG := "last_log"
const ENDS: PackedStringArray = ["mark_office", "mark_saw"]
const THERE := "there"
const FLAPS := "comes_and_goes"
const GONE := "gone"

## Whether Rolf comes at all. It is "open_b" in data/site_work.json, and nowhere else. A test can say otherwise for
## itself: 1 is open, 0 is shut, and -1 is what the file says.
static var forced: int = -1


static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH)["open_b"])


static func value(key: String) -> Variant:
	return OutWork.value(MILL, key)


# ---------------------------------------------------------------------------
# Days

## The first evening he may stand there, or -1 while it cannot be said: the day after Micke sat down, or some days after
## the month's page when Micke never got in.
static func first_day(firm: Firm) -> int:
	var office: OfficeStep = firm.office
	if not is_open() or not office.has_come_to(OfficeStep.RENTED):
		return -1
	if office.micke_day >= 0:
		return GameDate.working_day_from(office.micke_day + int(value("after_micke")))
	if (office.pages.has("month") or office.pages.has("rent")) and office.page == "" and not firm.months().is_empty():
		return GameDate.working_day_from(int(firm.months()[-1]["day"]) + int(value("without_micke")))
	return -1


## What is on its way, for OutWork.waiting().
static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var mill: MillJob = firm.mill
	if mill.state in [MillJob.NONE, MillJob.DOOR]:
		if first_day(firm) >= 0:
			out.append({"day": GameDate.working_day_from(maxi(firm.day + 1, first_day(firm))), "text": OutWork._calendar("rolf")})
		return out
	if (mill.state in [MillJob.ASKED, MillJob.SEEN] and not _is_ordered(firm)) or mill.off_day >= 0:
		out.append({"day": firm.day + 1, "text": OutWork._calendar("mill"), "told": true})
	if (mill.state == MillJob.PAID and mill.storm == MillJob.NONE) or mill.storm == MillJob.RANG:
		out.append({"day": firm.day + 1, "text": OutWork._calendar("mill_phone")})
	elif mill.is_storm_open() and not _is_ordered(firm):
		out.append({"day": firm.day + 1, "text": OutWork._calendar("mill"), "told": true})
	for sent: Dictionary in mill.invoices:
		if int(sent["paid_day"]) < 0:
			out.append({"day": maxi(firm.day + 1, int(sent["due_day"])), "text": OutWork._calendar("mill_paid", {"number": sent["id"]}), "told": true})
			if mill.state == MillJob.PAID:
				out[-1]["then"] = -1  # he calls on the evening he has paid the first time. The second is only money
	return out


static func _is_ordered(firm: Firm) -> bool:
	return firm._orders.any(func(order: Dictionary) -> bool: return str(order.get("site", "")) == MILL and str(order["state"]) == "ordered")


## Everything the night brought there, and Rolf in the door.
static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	var mill: MillJob = firm.mill
	if mill.state == MillJob.DOOR:
		mill.come_to(MillJob.NONE, firm.day)  # he comes by again
	if mill.state == MillJob.NONE:
		if first_day(firm) >= 0 and firm.day >= first_day(firm) and GameDate.is_working_day(firm.day) and _is_quiet(sim):
			mill.come_to(MillJob.DOOR, firm.day)
			out.append({"type": "rolf_door", "day": firm.day, "needs_player": true})
		return
	if not Sites.is_known(sim, MILL):
		return
	MillGlass.new_day(sim)
	var gone: Array[String] = off(sim)
	# Nobody was told, but he sees for himself in the morning that the list stays.
	if mill.state == MillJob.SEEN and gone.is_empty():
		_come_to_mended(sim, firm.day - 1)
		mill.write("rolf_lad", firm.day)
		out.append({"type": "asked_rolf", "day": firm.day, "needs_player": true})
	elif mill.touched and not mill.is_storm_open() and _is_missed(mill, gone):
		mill.off_day = firm.day
		out.append({"type": "mill_off_internet" if gone.has(INTERNET) else "mill_off", "day": firm.day, "needs_player": true})
	mill.touched = false
	if mill.state == MillJob.PAID and mill.day == firm.day and mill.storm == MillJob.NONE and gone.is_empty():
		mill.write("rolf_paid_" + ("new" if bool(mill.yard["new"]) else "fibre" if way(sim) == "fibre" else "half" if sim.is_present("m_half") else "box"), firm.day)
		out.append({"type": "asked_rolf", "day": firm.day})
	MillStorm.new_day(sim, out, gone)
	follow(sim)


## Rolf had it when the player came there, or was shown it, and does not have it now.
static func _is_missed(mill: MillJob, gone: Array[String]) -> bool:
	return gone.has(INTERNET) or (mill.has_come_to(MillJob.MENDED) and not gone.is_empty())


## After every command, wherever it was given, and after every night.
static func follow(sim: NetworkSim) -> void:
	if not Sites.is_known(sim, MILL):
		return
	sim.firm.mill.lacks = not off(sim).is_empty()
	if sim.firm.mill.lacks:
		sim.firm.mill.looked.erase(SEEN_STAY)
		sim.firm.mill.counted = []
	else:
		sim.firm.mill.found = []
	MillFault.note_emptied(sim)
	forget_early_offer(sim)
	MillStorm.follow(sim)


## Nobody is in trouble or waits for the player, at the dentist's or anywhere else.
static func _is_quiet(sim: NetworkSim) -> bool:
	var firm: Firm = sim.firm
	return OutWork._is_quiet(sim) and firm.clinic.meter != "off" and firm.office.page == "" and ClinicOutage.off(sim).is_empty()


## He pays on the day, unless something we did there does not work. Then he pays when it does.
static func money(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var mill: MillJob = firm.mill
	for sent: Dictionary in mill.invoices:
		if int(sent["paid_day"]) < 0 and firm.day >= int(sent["due_day"]) and mill.off_day < 0 and not mill.lacks:
			sent["paid_day"] = firm.day
			var book: Dictionary = OutWork.read_file(OutWork.CARDS_PATH)["book"]
			firm._write(int(sent["amount"]), str(book[str(sent["kind"])]).format({"number": sent["id"]}), Firm.ONCE, str(OutWork.read_file(OutWork.PATH)["work"]["mill"]))
			var is_first: bool = mill.state != MillJob.PAID
			if not is_first:
				mill.storm = MillJob.OVER
			else:
				mill.come_to(MillJob.PAID, firm.day)
			out.append({"type": "mill_paid", "day": firm.day, "amount": sent["amount"], "invoice": sent["id"], "needs_player": is_first})
	return out


## The invoice that can be written now: [{"kind", "amount", "work", "parts", "items", "orders"}], or []. Rolf pays for what stays there, at
## the price in the list. A cable that did not help is ours to pay.
static func due(firm: Firm) -> Array[Dictionary]:
	if not firm.mill.invoices.is_empty():
		return MillStorm.due(firm)
	return [sum_of(firm, MILL, true)] as Array[Dictionary] if firm.mill.has_come_to(MillJob.MENDED) else [] as Array[Dictionary]


## The hours, when he pays for them, and the parts that are up and that he has no bill for. What the storm found there is not on its bill.
static func sum_of(firm: Firm, kind: String, with_hours: bool) -> Dictionary:
	var visit: Dictionary = value("visit")
	var work: int = int(visit["hours"]) * int(visit["each"]) if with_hours else 0
	var parts: int = 0
	var items: Array[Dictionary] = []
	var orders: Array[int] = []
	for order: Dictionary in firm._orders:
		if str(order.get("site", "")) == MILL and str(order["state"]) == "placed" and not firm.mill.is_billed(int(order["id"])) and not firm.mill.stood.has(int(order["id"])) and (value("on_invoice") as Array).has(str(order["item"])):
			parts += int(order["price"])
			items.append({"item": str(order["item"]), "price": int(order["price"])})
			orders.append(int(order["id"]))
	return {"kind": kind, "amount": work + parts, "work": work, "parts": parts, "items": items, "orders": orders}


static func send_invoice(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	var sum: Dictionary = due(firm)[0]
	var number: int = OutWork.next_invoice(firm)
	# He counts from the day the postman has been, and pays nobody on a weekend.
	var comes: int = GameDate.working_day_from(firm.day + 1)
	var due_day: int = GameDate.working_day_from(comes + int(value("pay_days")))
	firm.mill.invoices.append(sum.merged({"id": number, "day": firm.day, "due_day": due_day, "paid_day": -1, "visit_day": firm.mill.sent_on if firm.mill.state == MillJob.PAID else firm.mill.day}))
	return {"invoice_id": number, "amount": sum["amount"], "due_day": due_day}


# ---------------------------------------------------------------------------
# What works

## The ids in "needs" that do not work now.
static func off(sim: NetworkSim) -> Array[String]:
	var out: Array[String] = []
	for need: Dictionary in sim.how_site(MILL)["needs"]:
		if not bool(need["ok"]):
			out.append(str(need["id"]))
	return out


## One of the needs, tried as if every link that comes and goes were away, or as `view` says.
static func trace(sim: NetworkSim, need_id: String, view: CableLength.View = CableLength.View.WORST) -> Dictionary:
	var before: CableLength.View = sim._links
	sim._links = view
	var out: Dictionary = SiteCheck.trace(sim, MILL, need_id)
	sim._links = before
	return out


## What follows from the rules, beside what SiteCheck finds.
static func facts(sim: NetworkSim) -> Dictionary:
	var list: String = THERE
	if off(sim).has(ORDERS):
		list = FLAPS if str(trace(sim, ORDERS, CableLength.View.BEST)["code"]) == "OK" else GONE
	var marks: Dictionary = {}
	for mark: String in sim.site_info(MILL)["marks"]:
		marks[mark] = int(sim.site_info(MILL)["marks"][mark])
	return {"list": list, "list_now": list == THERE or (list == FLAPS and str(trace(sim, ORDERS, CableLength.View.NOW)["code"]) == "OK"),
			"marks": marks, "due": due(sim.firm), "fault": MillFault.of(sim), "turns_left": CableLength.turns_left(sim, MILL), "seconds_left": CableLength.seconds_left(sim, MILL)}.merged(MillStorm.facts(sim))


## How the list gets over the yard now.
static func way(sim: NetworkSim) -> String:
	if Array(FIBRE).all(func(id: String) -> bool: return sim.peer_of(id + "/fibre") != "" and sim.peer_of(id + "/lan") != "") and MillYard.between(sim, MillYard.SHED, MillYard.SAW) < 0:
		return "fibre"
	return "half" if MillYard.between(sim, MillYard.SHED, MillYard.SAW) >= 0 else ""


# ---------------------------------------------------------------------------
# While the player is there

## The place comes on the map when Rolf has been asked.
static func ask_to_come(sim: NetworkSim) -> void:
	sim.firm.mill.come_to(MillJob.ASKED, sim.firm.day)
	sim.put_in_place(MILL)


## The player comes to the sawmill. Rolf has put his old switch on the desk.
static func arrive(sim: NetworkSim) -> void:
	var item: String = str(value("brings"))
	# What was pulled out earlier the same evening is not forgotten by driving away and back.
	if not _is_missed(sim.firm.mill, off(sim)):
		sim.firm.mill.touched = false
	if not sim.firm.mill.brings.has(item):
		sim.firm.bring(item, MILL)
		sim.firm.mill.brings.append(item)


static func after(sim: NetworkSim, type: String) -> void:
	if sim.place != MILL:
		follow(sim)
		return
	MillYard.tidy(sim)
	MillGlass.tidy(sim)
	if not OutWork.LEAVES_ALONE.has(type):
		sim.firm.mill.touched = true
		if sim.firm.mill.off_day >= 0 and off(sim).is_empty():
			sim.firm.mill.off_day = -1
	follow(sim)


## A ping between the houses that the cable stopped. `number` is which question of a ping with a count it is, or 0.
static func note_ping(sim: NetworkSim, result: Dictionary, number: int = 0) -> void:
	if number > 0:
		_count(sim, result, number)
	MillFault.note_ping(sim, result)
	if sim.place == MILL and str(result["code"]) in ["LINK_COMES_AND_GOES", "CABLE_TOO_LONG"]:
		sim.firm.mill.note("looked", PINGED)
	elif sim.place == MILL and str(result["code"]) == "OK" and _is_over_the_yard(sim, result) and off(sim).is_empty():
		sim.firm.mill.note("looked", SEEN_STAY)


## How many went over the yard and how many came back. Rolf can be told when it was enough of them to mean something.
static func _count(sim: NetworkSim, result: Dictionary, number: int) -> void:
	var mill: MillJob = sim.firm.mill
	if sim.place != MILL or not _is_over_the_yard(sim, result):
		mill.run = []
		return
	if number == 1 or mill.run.is_empty():
		mill.run = [0, 0]
	mill.run = [int(mill.run[0]) + 1, int(mill.run[1]) + (1 if str(result["code"]) == "OK" else 0)]
	if int(mill.run[0]) < int(value("count_enough")):
		return
	if off(sim).is_empty() and mill.run[0] == mill.run[1]:
		mill.counted = mill.run.duplicate()
	elif str(facts(sim)["list"]) == FLAPS and int(mill.run[1]) > 0 and int(mill.run[1]) < int(mill.run[0]):
		mill.lost = mill.run.duplicate()


## It was tried from one house to the other.
static func _is_over_the_yard(sim: NetworkSim, result: Dictionary) -> bool:
	var is_to_saw: bool = str(result["target"]) == Ip.to_text(sim.port_address(SAW_PC + "/eth0"))
	return is_to_saw != (str(result["from"]) == SAW_PC)


## What the list in the saw house does while somebody sits there.
static func note_list(sim: NetworkSim) -> void:
	if off(sim).is_empty():
		sim.firm.mill.note("looked", SEEN_STAY)
	elif not bool(facts(sim)["list_now"]):
		sim.firm.mill.note("looked", SEEN_GO)


## In an older game Rolf could be offered a new cable before anybody had looked at the old one. That is forgotten, unless it has
## been ordered.
static func forget_early_offer(sim: NetworkSim) -> void:
	var mill: MillJob = sim.firm.mill
	if mill.state != MillJob.SEEN or not mill.asked.has("copper") or sim.firm._orders.any(func(order: Dictionary) -> bool: return str(order["item"]) == "drum"):
		return
	if not MillGuide.knows_fault(sim.get_state()):
		mill.asked.erase("copper")


## Rolf goes over and stands there. Returns how long, in minutes.
static func show_mended(sim: NetworkSim) -> int:
	sim.firm.clock += int(value("watch_minutes"))
	if sim.firm.mill.state == MillJob.PAID:
		MillStorm.show_mended(sim)
	else:
		_come_to_mended(sim, sim.firm.day)
	return int(value("watch_minutes"))


## True from the day after the storm is done with, and the next part can begin. His last bill may still be unpaid.
static func is_settled(firm: Firm) -> bool:
	return firm.mill.sent_on >= 0 and firm.day > firm.mill.sent_on


static func _come_to_mended(sim: NetworkSim, day: int) -> void:
	sim.firm.mill.come_to(MillJob.MENDED, day)
	sim.firm.mill.way = way(sim)


## What was said, or what he told: a topic as in SiteTalk, or "say/" and the line.
static func note_talk(sim: NetworkSim, topic: String) -> void:
	var mill: MillJob = sim.firm.mill
	if topic == "mill/first" and mill.state == MillJob.ASKED:
		mill.come_to(MillJob.SEEN, sim.firm.day)
		# He points at each of them while he says what it is for.
		for shown: String in SHOWN_BY_ROLF:
			mill.note("looked", shown)
	if topic == "mill/storm_first":
		mill.storm = MillJob.SEEN
	if not topic.begins_with("say/"):
		return
	var line: String = topic.trim_prefix("say/")
	if line in MillTalk.OFFERS or line == "other_way" or MillTalk.HONEST.has(line):
		mill.note_last("asked", line)
	else:
		mill.note("asked", line)
	if line in MillTalk.OFFERS:
		mill.plan_from = sim.firm._next_order_id
		mill.plan_box = MillGuide.is_up(sim.get_state())
	if line == "look":
		ask_to_come(sim)
	if MillTalk.HONEST.has(line):
		mill.note("told", MillTalk.HONEST[line])
