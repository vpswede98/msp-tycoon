class_name BillBag
extends RefCounted
## The evening with the carrier bag. Tomas sits in our office, and his wife's post is on the table. What comes out of the bag is opened and read, and laid in one of three
## piles, which can be changed until he puts his cap on. What there is money for in "this week" he pays the day after, by the date on it. The rest waits, and what comes of
## that he writes on 12 March: see BillAfter.

const PILES: PackedStringArray = ["week", "wait", "away"]
const WEEK := "week"
const OURS: PackedStringArray = ["ours_1", "ours_2", "ours_3", "remind"]
const HERS := "hers"
const OFFICE := "office"
const LINES: PackedStringArray = ["valves", "last_bill", "hat"]
const OWES: PackedStringArray = ["nothing", "hours", "pipes"]


## What is in the bag, from the top: what came last lies uppermost.
static func order(firm: Firm) -> Array:
	return _order(Bill.of(firm))


static func _order(its: Dictionary) -> Array:
	var months: Array = (its["months"] as Array).map(func(one: Dictionary) -> String: return str(one["month"]))
	return (Bill.value("order") as Array).filter(func(id: String) -> bool:
		if id == "remind":
			return int(its["reminded"]) >= 0
		return not id.begins_with("ours_") or months.has(str(Bill.words()["bag"]["letters"][id]["date"]).get_slice(" ", 1)))


static func amount(firm: Firm, id: String) -> int:
	if id.begins_with("ours_"):
		return int((Bill.of(firm)["months"] as Array)[0]["amount"])
	return int((Bill.value("amounts") as Dictionary).get(id, 0))


## The next one that comes out, or "" when the bag is empty.
static func next(firm: Firm) -> String:
	for id: String in order(firm):
		if not _is_out(Bill.of(firm), id):
			return id
	return ""


static func _is_out(its: Dictionary, id: String) -> bool:
	return (its["read"] as Array).has(id) or (its["his"] as Array).has(id)


## What has been opened and has no pile. His own two never get one.
static func in_hand(firm: Firm) -> Array:
	var its: Dictionary = Bill.of(firm)
	return (its["read"] as Array).filter(func(id: String) -> bool: return not (its["piles"] as Dictionary).has(id) and not (Bill.value("his_own") as Array).has(id))


## The sum of the pile that is paid this week, always as the pile is.
static func week(firm: Firm) -> int:
	return _in(firm, WEEK).reduce(func(all: int, id: String) -> int: return all + amount(firm, id), 0)


static func _in(firm: Firm, pile: String) -> Array:
	var piles: Dictionary = Bill.of(firm)["piles"]
	return order(firm).filter(func(id: String) -> bool: return str(piles.get(id, "")) == pile)


static func cash(firm: Firm) -> int:
	return int(Bill.value("cash")) + (invoice_sum() if helps(firm) else 0)


static func invoice_sum() -> int:
	return int(Bill.value("invoice")["hours"]) * int(Bill.value("invoice")["each"])


## The hospital pays in time for it to be of any use now.
static func helps(firm: Firm) -> bool:
	return int(Bill.of(firm)["invoice"]) == int(Bill.value("invoice")["counts"]) and not is_closed(firm)


static func is_closed(firm: Firm) -> bool:
	return int(Bill.of(firm)["comes"]) >= Bill.date("books_close")


# ---------------------------------------------------------------------------
# What is done with the hands

static func check_sit(sim: NetworkSim) -> Dictionary:
	var its: Dictionary = Bill.of(sim.firm)
	if not Bill.is_on(sim.firm) or not str(its["stage"]) in [Bill.COMES, Bill.HERE] or int(its["comes"]) != sim.firm.day:
		return Bill.refuse(sim, "BILL_NOT_HERE")
	return NetCommand.accept() if sim.place == OutWork.OFFICE else Bill.refuse(sim, "BILL_AT_OFFICE")


## `what` is "sit", "keep" (he takes the one that is next home with him), "open" and "lay" with an envelope, "say" with a line, "owe" with an answer.
static func check(sim: NetworkSim, what: String, with: String, pile: String) -> Dictionary:
	var here: Dictionary = check_sit(sim)
	if not bool(here["ok"]):
		return here
	var firm: Firm = sim.firm
	var its: Dictionary = Bill.of(firm)
	if what == "sit":
		return NetCommand.accept()
	if str(its["stage"]) != Bill.HERE:
		return Bill.refuse(sim, "BILL_NOT_HERE")
	if what == "owe":
		return NetCommand.accept() if bool(its["hat"]) and OWES.has(with) else Bill.refuse(sim, "UNKNOWN_LINE", {}, "with")
	if bool(its["hat"]):
		return Bill.refuse(sim, "BILL_HAT")
	match what:
		"open":
			if with != next(firm):
				return Bill.refuse(sim, "BILL_NEXT", {}, "with")
			if not in_hand(firm).is_empty():
				return Bill.refuse(sim, "BILL_LAY_FIRST", {}, "with")
			return NetCommand.accept() if not is_his(firm, with) else Bill.refuse(sim, "BILL_HIS", {}, "with")
		"keep":
			return NetCommand.accept() if with == next(firm) and is_his(firm, with) else Bill.refuse(sim, "BILL_NEXT", {}, "with")
		"lay":
			if not PILES.has(pile):
				return Bill.refuse(sim, "UNKNOWN_LINE", {}, "pile")
			return NetCommand.accept() if (its["read"] as Array).has(with) and not (Bill.value("his_own") as Array).has(with) else Bill.refuse(sim, "BILL_NEXT", {}, "with")
		"say":
			return NetCommand.accept() if lines(firm).has(with) else Bill.refuse(sim, "UNKNOWN_LINE", {}, "with")
	return Bill.refuse(sim, "UNKNOWN_LINE", {}, "what")


## He has laid his hand on it, and nobody has said anything.
static func is_his(firm: Firm, id: String) -> bool:
	return (Bill.value("his_own") as Array).has(id) and not bool(Bill.of(firm)["valves"])


## What the player can say now.
static func lines(firm: Firm) -> Array:
	var its: Dictionary = Bill.of(firm)
	var out: Array = []
	if bool(its["hat"]):
		return OWES
	if not bool(its["valves"]) and ((Bill.value("his_own") as Array).has(next(firm)) or not (its["his"] as Array).is_empty()):
		out.append("valves")
	if not bool(its["pad"]) and ((its["read"] as Array).size() >= int(Bill.value("asks_last_bill_after"))):
		out.append("last_bill")
	if next(firm) == "" and in_hand(firm).is_empty():
		out.append("hat")
	return out


static func does(sim: NetworkSim, what: String, with: String, pile: String) -> Dictionary:
	var firm: Firm = sim.firm
	var its: Dictionary = Bill.of(firm)
	var texts: Dictionary = Bill.words()["bag"]
	var out: Array = []
	match what:
		"sit":
			out = (texts["arrives" if str(its["stage"]) == Bill.COMES else "again"] as Array).duplicate()
			its["stage"] = Bill.HERE
			firm.clock = maxi(firm.clock, GameDate.minutes_of(str(Bill.value("bag_at"))))
		"open":
			(its["read"] as Array).append(with)
			out.append(str(texts["opens"][with]))
			if with == OFFICE:
				its["pad"] = true
				out.append_array((texts["last_bill"]["answer"] as Array).slice(1))
		"keep":
			out.append(str(texts["his" if (its["his"] as Array).is_empty() else "his_too"]))
			(its["his"] as Array).append(with)
		"lay":
			var before: int = week(firm)
			its["piles"][with] = pile
			if week(firm) > cash(firm) and before <= cash(firm):
				out.append(str(texts["over"]))
			elif week(firm) <= cash(firm) and before > cash(firm):
				out.append(str(texts["under"]))
		"say":
			out = _say(firm, with)
		"owe":
			out.append(str(texts["owes"][with]["answer"]))
			leave(sim, with)
	return {"says": out.map(func(text: String) -> Dictionary: return {"who": Customers.TOMAS, "text": Bill.fill(firm, text)})}


static func _say(firm: Firm, line: String) -> Array:
	var its: Dictionary = Bill.of(firm)
	var texts: Dictionary = Bill.words()["bag"]
	match line:
		"valves":
			its["valves"] = true
			var out: Array = [str(texts["valves"]["answer"])]
			for id: String in its["his"]:  # the one that is in his pocket already comes out again
				(its["read"] as Array).append(id)
				out.append(str(texts["opens"][id]))
				if id == OFFICE and not bool(its["pad"]):
					its["pad"] = true
					out.append_array((texts["last_bill"]["answer"] as Array).slice(1))
			its["his"] = []
			return out
		"last_bill":
			its["pad"] = true
			return (texts["last_bill"]["answer"] as Array).duplicate()
	# The cap is on. What there is no money for he says himself, and then he takes out his wallet.
	put_on_hat(firm)
	var said: Array = [str(texts["hat"]["answer"])]
	var short: Array = (its["waited"] as Array).filter(func(id: String) -> bool: return str(its["piles"].get(id, "")) == WEEK)
	if not short.is_empty():
		said.append(str(texts["short"]).format({"names": GuideAuction._together(short.map(func(id: String) -> String: return str(texts["names"][id])))}))
	said.append_array(texts["ours"][str(its["piles"].get(_our_last(firm), WEEK))])
	said.append(str(texts["owe"]))
	return said


## The newest of our bills decides what he says about it.
static func _our_last(firm: Firm) -> String:
	return order(firm).filter(func(id: String) -> bool: return id.begins_with("ours_"))[0]


## What is paid and what waits. Our own is paid here and now, wherever it lay.
static func put_on_hat(firm: Firm) -> void:
	var its: Dictionary = Bill.of(firm)
	its["hat"] = true
	var left: int = cash(firm) - Bill.sum(firm)
	var waited: Array = []
	for id: String in Bill.value("by_date"):
		if str((its["piles"] as Dictionary).get(id, "")) == WEEK and amount(firm, id) <= left:
			left -= amount(firm, id)
		else:
			waited.append(id)
	if str((its["piles"] as Dictionary).get("wedding", "")) != WEEK:
		waited.append("wedding")
	its["waited"] = waited
	Bill.pay(firm)


## He goes, with what he was asked to pay for the evening.
static func leave(sim: NetworkSim, took: String) -> void:
	Bill.of(sim.firm)["accepted"] = took
	if took == "hours":
		sim.firm._write(int(Bill.value("evening_hours")) * int(Bill.value("hour")), Bill.fill(sim.firm, str(Bill.words()["book"]["evening"])), Firm.ONCE)
	Bill._end(sim.firm, Bill.BAG)


static func leave_quietly(firm: Firm) -> void:
	Bill.of(firm)["accepted"] = "nothing"
	Bill._end(firm, Bill.BAG)


# ---------------------------------------------------------------------------
# The invoice

## He has his pad on the table, and one of our blank invoices in front of him.
static func check_invoice(sim: NetworkSim, to: String, what: String, hours: int, each: int, days: int) -> Dictionary:
	var its: Dictionary = Bill.of(sim.firm)
	var right: Dictionary = Bill.value("invoice")
	if not bool(check_sit(sim)["ok"]) or str(its["stage"]) != Bill.HERE or bool(its["hat"]) or not bool(its["pad"]) or int(its["invoice"]) > 0:
		return Bill.refuse(sim, "BILL_NO_INVOICE")
	if to != str(right["to"]):
		return Bill.refuse(sim, "BILL_INVOICE_TO", {}, "to")
	if what.strip_edges() == "":
		return Bill.refuse(sim, "BILL_INVOICE_WHAT", {}, "what")
	if hours != int(right["hours"]):
		return Bill.refuse(sim, "BILL_INVOICE_HOURS", {}, "hours")
	if each != int(right["each"]):
		return Bill.refuse(sim, "BILL_INVOICE_EACH", {}, "each")
	return NetCommand.accept() if (right["days"] as Array).any(func(one: Variant) -> bool: return int(one) == days) else Bill.refuse(sim, "UNKNOWN_LINE", {}, "days")


static func write_invoice(sim: NetworkSim, days: int) -> Dictionary:
	var firm: Firm = sim.firm
	Bill.of(firm)["invoice"] = days
	var texts: Dictionary = Bill.words()["bag"]["invoice"]
	var key: String = "written_closed" if is_closed(firm) else "written" if helps(firm) else "written_late"
	return {"says": [{"who": Customers.TOMAS, "text": Bill.fill(firm, str(texts[key]), {"invoice_day": GameDate.short_text(paid_on(firm))})}]}


## The day the hospital's money is there: they get it the day after this evening.
static func paid_on(firm: Firm) -> int:
	return GameDate.working_day_from(int(Bill.of(firm)["comes"]) + 1 + int(Bill.of(firm)["invoice"]))


# ---------------------------------------------------------------------------

## The table as it is. What is written in a letter is there when it has been opened, and not before.
static func snapshot(firm: Firm) -> Dictionary:
	var its: Dictionary = Bill.of(firm)
	var texts: Dictionary = Bill.words()["bag"]
	var out: Dictionary = {"next": next(firm), "front": "", "left": order(firm).filter(func(id: String) -> bool: return not _is_out(its, id)).size(), "in_hand": in_hand(firm), "letters": {},
			"week": week(firm), "slip": str(texts["slip"]).format({"sum": SchoolWork.kr(week(firm))}), "cash": cash(firm), "so_far": so_far(firm), "lines": lines(firm), "say": {}, "his_next": is_his(firm, next(firm)),
			"can_invoice": bool(its["pad"]) and int(its["invoice"]) == 0 and not bool(its["hat"]), "pad_lines": texts["pad"]["lines"] if bool(its["pad"]) else []}
	if str(out["next"]) != "":
		out["front"] = front(firm, str(out["next"]))
	for id: String in its["read"]:
		var letter: Dictionary = texts["letters"][id]
		out["letters"][id] = {"front": front(firm, id), "date": Bill.fill(firm, str(letter["date"])), "lines": (letter["lines"] as Array).map(func(line: String) -> String: return Bill.fill(firm, line)),
				"amount": amount(firm, id)}
	for line: String in out["lines"]:
		out["say"][line] = Bill.fill(firm, str((texts["owes"][line] if OWES.has(line) else texts[line])["say"]))
	return out


## What is in this week's pile, beside what there is for it. What the hospital pays is not there yet, and that is said with its day.
static func so_far(firm: Firm) -> String:
	var texts: Dictionary = Bill.words()["bag"]["room"]
	var with: Dictionary = {"week": SchoolWork.kr(week(firm)), "cash": SchoolWork.kr(cash(firm))}
	if not helps(firm):
		return str(texts["so_far"]).format(with)
	with.merge({"now": SchoolWork.kr(cash(firm) - invoice_sum()), "more": SchoolWork.kr(invoice_sum()), "more_on": GameDate.short_text(paid_on(firm))})
	var out: String = str(texts["so_far_more"]).format(with)
	return out if week(firm) <= cash(firm) - invoice_sum() else out + " " + str(texts["so_far_then"])


static func front(firm: Firm, id: String) -> String:
	return Bill.fill(firm, str(Bill.words()["bag"]["front"][id]))


static func is_sound(its: Dictionary) -> bool:
	var known: Array = _order(its)
	var is_known: Callable = func(id: Variant) -> bool: return known.has(id)
	if not (its["read"] as Array).all(is_known) or not (its["his"] as Array).all(is_known) or not (its["piles"] as Dictionary).keys().all(func(id: Variant) -> bool: return (its["read"] as Array).has(id) and PILES.has(str(its["piles"][id]))):
		return false
	if not (its["waited"] as Array).all(func(id: Variant) -> bool: return (Bill.value("asks_about") as Array).has(id)):
		return false
	var days: Array = [0] + (Bill.value("invoice")["days"] as Array).map(func(one: Variant) -> int: return int(one))
	return days.has(int(its["invoice"])) and (str(its["accepted"]) == "" or OWES.has(str(its["accepted"]))) and (not bool(its["hat"]) or int(its["settled"]) >= 0)
