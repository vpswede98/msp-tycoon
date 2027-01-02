class_name CareWork
extends RefCounted
## Bills, letters and what is noticed the day after, on the evenings from the X-ray pictures on. Care decides when an evening
## comes and when its job is done, and writes the two letters that begin one (birgitta_disk, eva_alone).
##
## The invoice can be written the same evening the job is done, so that no evening holds an invoice and nothing else. The words for the
## cash book, the calendar and the card between two days are in data/care_mails.json. Prices are in data/care.json.

const WORDS := "res://data/care_mails.json"
const KINDS: PackedStringArray = ["visit", "copy", "alone", "night"]
## What Micke writes, by what does not work any more.
const SHUT: PackedStringArray = ["micke_shut", "micke_shut_home", "micke_shut_all"]
## Not something he says, only that he has been in from work once: nobody misses a way in they never had.
const BEEN_IN := "in_from_work"
## What is left of the records when Eva does not pay: see NightGuest.outcome().
const RECORDS_LOST: PackedStringArray = ["old", "none"]


static func words(part: String) -> Dictionary:
	return OutWork.read_file(WORDS)[part]


# ---------------------------------------------------------------------------
# Invoices

## See what there is to invoice now. Asked after every command and every day, so it has to stand being asked again.
static func look(sim: NetworkSim) -> void:
	var care: Care = sim.firm.care
	if not Care.is_open() or not care.is_on():
		return
	var now: Array[Dictionary] = []
	for kind: String in KINDS:
		if not care.is_done({"visit": Care.XRAY, "copy": Care.COPY, "alone": Care.ALONE, "night": Care.NIGHT}[kind]) or not of_kind(care, kind).is_empty():
			continue
		# Nobody writes a bill for that night before the clinic has opened again.
		if kind == "night" and not care.has_come_to(Care.MONDAY):
			continue
		var sum: int = amount(sim, kind)
		if sum > 0:
			var since: Array = care.due.filter(func(one: Dictionary) -> bool: return str(one["kind"]) == kind)
			now.append({"kind": kind, "amount": sum, "day": since[0]["day"] if not since.is_empty() else sim.firm.day})
	care.due = now


## The invoice of this kind that has been sent, or {}.
static func of_kind(care: Care, kind: String) -> Dictionary:
	for one: Dictionary in care.invoices:
		if str(one["kind"]) == kind:
			return one
	return {}


## What it comes to, or 0 when there is nothing to write an invoice for. Eva pays for the way to copy that she has said yes to, and only
## when that is the one that was made: a page has been put back from it.
static func amount(sim: NetworkSim, kind: String) -> int:
	var firm: Firm = sim.firm
	match kind:
		"visit":
			return int(OutWork.value(OutWork.CLINIC, "later_visit")) if firm.clinic.contract != "month" else 0
		"alone":
			return int(Care.value("alone")["price"])
		"night":
			# Whoever is looked after by the month has paid for it already, and nobody pays for a night that lost the records.
			var bill: Dictionary = Care.c2("night")["bill"]
			return int(bill["hours"]) * int(bill["each"]) if firm.clinic.contract != "month" and str(unpaid(firm).get("deal", "")) != "visit" else 0
		"copy":
			# Work that has been done is owed, also when the copy is lost before the invoice is written.
			for one: Dictionary in firm.care.due:
				if str(one["kind"]) == kind and firm.care.agreed != "":
					return int(one["amount"])
			if not agreed_is_made(firm.care):
				return 0
			var item: String = str(Care.value("copies")[firm.care.agreed].get("item", ""))
			return int(Care.value("copy")["setup"]) + (int(firm.item_info(item)["price"]) if item != "" else 0)
	return 0


## A page has been put back from a copy of the kind Eva has said yes to.
static func agreed_is_made(care: Care) -> bool:
	return care.agreed != "" and care.copies.any(func(one: Dictionary) -> bool:
		return str(one["kind"]) == care.agreed and int(one["tried_back"]) >= 0 and not bool(one["spoiled"]))


static func check_invoice(sim: NetworkSim, kind: String) -> Dictionary:
	if not sim.firm.care.is_on() or not sim.firm.care.due.any(func(one: Dictionary) -> bool: return str(one["kind"]) == kind):
		return NetCommand.refuse("NOTHING_TO_INVOICE", sim.error_text("INVOICE_NOTHING"), "kind")
	return NetCommand.accept()


## Returns {"number", "amount", "due_day"}.
static func invoice(sim: NetworkSim, kind: String) -> Dictionary:
	var care: Care = sim.firm.care
	var today: int = sim.firm.day
	var number: int = OutWork.next_invoice(sim.firm)
	var sum: int = amount(sim, kind)
	var due_day: int = GameDate.working_day_from(today + int(OutWork.value(OutWork.CLINIC, "pay_days")))
	care.invoices.append({"id": number, "kind": kind, "amount": sum, "sent_day": today, "due_day": due_day, "paid_day": -1})
	look(sim)
	return {"number": number, "amount": sum, "due_day": due_day}


## What is paid today, for the firm's book. Called every day with the other customers' money.
static func money(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var care: Care = firm.care
	if not care.is_on():
		return out
	var work: String = str(Care.value("work"))
	for sent: Dictionary in care.invoices:
		if int(sent["paid_day"]) < 0 and firm.day >= int(sent["due_day"]):
			sent["paid_day"] = firm.day
			firm._write(int(sent["amount"]), str(words("book")[sent["kind"]]).format({"number": sent["id"]}), Firm.ONCE, work)
			out.append({"type": "care_paid", "day": firm.day, "kind": sent["kind"], "amount": sent["amount"], "invoice": sent["id"]})
	if int(GameDate.of(firm.day)["day"]) != int(firm.isp_value("bill_day")) or care.agreed == "":
		return out
	var month: int = int(Care.value("copies")[care.agreed].get("month", 0))
	if month == 0 or int(care.done.get(Care.COPY, firm.day)) >= firm.day:
		return out
	# Also when the copy is gone altogether: money that stops is told about.
	if not agreed_is_made(care) or not _has_run_since(care, _last_bill_day(firm)):
		return out + ([{"type": "care_not_paid", "day": firm.day}] as Array[Dictionary])
	firm._write(month, str(words("book")["month"]).format({"month": GameDate.of(firm.day)["month_name"]}), Firm.IN, work)
	out.append({"type": "care_paid", "day": firm.day, "kind": "month", "amount": month})
	return out


static func _has_run_since(care: Care, from: int) -> bool:
	return care.copies.any(func(one: Dictionary) -> bool:
		return str(one["kind"]) == care.agreed and (one["nights"] as Array).any(func(night: int) -> bool: return night >= from))


static func _last_bill_day(firm: Firm) -> int:
	var at: int = firm.day - 1
	while int(GameDate.of(at)["day"]) != int(firm.isp_value("bill_day")):
		at -= 1
	return at


# ---------------------------------------------------------------------------
# What the night comes to

## The night is over, and what is left of the records is known. Whoever pays by the month has it in the book as included. What Eva will not pay is
## settled here, once: {} when she pays as usual, or {"deal": "month" or "visit", "last" and "next": the two days for the clinic's month that
## it is about, "back": what she had paid on the first of them}. By the visit it is the night itself, and the days are -1.
static func night_is_over(sim: NetworkSim) -> void:
	var firm: Firm = sim.firm
	var is_monthly: bool = firm.clinic.contract == "month"
	if is_monthly:
		firm._write(0, str(words("book")["night_included"]).format({"hours": int(Care.c2("night")["bill"]["hours"])}), Firm.IN, _month_work())
	if not RECORDS_LOST.has(str(firm.care.night["outcome"])):
		return
	if not is_monthly:
		firm.care.night["unpaid"] = {"deal": "visit", "last": -1, "next": -1, "back": 0}
		return
	var is_bill_day: bool = int(GameDate.of(firm.day)["day"]) == int(firm.isp_value("bill_day"))
	var last: int = firm.day if is_bill_day else _last_bill_day(firm)
	firm.care.night["unpaid"] = {"deal": "month", "last": last, "next": OutWork._bill_day_from(firm, firm.day + 1), "back": _month_paid_on(firm, last)}


## What Eva does not pay after that night, or {}. A save from before this was kept has none of it.
static func unpaid(firm: Firm) -> Dictionary:
	return firm.care.night.get("unpaid", {})


## The names of the two months it is about, for what is said and written, or {}.
static func unpaid_months(from: Dictionary) -> Dictionary:
	if str(from.get("deal", "")) != "month":
		return {}
	return {"last_month": GameDate.of(int(from["last"]))["month_name"], "next_month": GameDate.of(int(from["next"]))["month_name"]}


static func _month_work() -> String:
	return str(OutWork.read_file(OutWork.PATH)["work"]["month"])


## What the clinic paid for its month on this day. Nothing when something there did not work then, or when it was before they paid by the month.
static func _month_paid_on(firm: Firm, day: int) -> int:
	var text: String = str(OutWork.read_file(OutWork.CARDS_PATH)["book"]["month"]).format({"month": GameDate.of(day)["month_name"]})
	for month: Dictionary in firm.months():
		if int(month["day"]) == day:
			for line: Dictionary in month["lines"]:
				if str(line["text"]) == text:
					return int(line["amount"])
	return 0


## True on the 25th that Eva keeps the clinic's month.
static func keeps_month(firm: Firm) -> bool:
	return str(unpaid(firm).get("deal", "")) == "month" and int(unpaid(firm)["next"]) == firm.day


## That month is not paid, and what she had paid for the one before it goes back to her.
static func keep_month(firm: Firm) -> Dictionary:
	var names: Dictionary = unpaid_months(unpaid(firm))
	var back: int = int(unpaid(firm)["back"])
	firm._write(0, str(words("book")["month_unpaid"]).format(names), Firm.IN, _month_work())
	var out: Dictionary = {"type": "care_unpaid", "day": firm.day, "text": names["next_month"], "back": names["last_month"], "amount": back}
	if back > 0:
		out["lent"] = firm._pay(back, str(words("book")["month_back"]).format(names), Firm.OUT)
	return out


## What this adds to the calendar beside the evenings: money on its way, Stellan's visit, and somebody of ours at the school or the sawmill.
## Only the last one can bring the player back: they tell how it went, on the next evening with something else in it when there is one.
static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sent: Dictionary in firm.care.invoices:
		if int(sent["paid_day"]) < 0:
			out.append({"day": int(sent["due_day"]), "text": str(words("calendar")["paid"]).format({"number": sent["id"]}), "told": true, "then": -1})
	for paper: Dictionary in firm.errands.open_papers():
		var going: Dictionary = taken(firm, paper)
		if not going.is_empty():
			out.append({"day": maxi(int(going["day"]), firm.day + 1), "text": str(words("calendar")["sent"]).format({"who": CareErrand.called(str(going["who"])), "place": words("places")[paper["id"]]}), "told": true, "report": true})
	if int(firm.care.door["drives"]) > firm.day:
		out.append({"day": int(firm.care.door["drives"]), "text": str(words("calendar")["drives"]), "told": true, "then": -1})
	return out


## Who of ours is on their way with this paper: {"who", "lines", "day"}, or {}. Whoever has left the firm goes nowhere, and what cannot be
## read in a save is an ordinary paper.
static func taken(firm: Firm, paper: Dictionary) -> Dictionary:
	var out: Variant = paper.get("sent", null)
	if not out is Dictionary or not (out as Dictionary).get("day", null) is int or not CareErrand.is_ours(firm, str((out as Dictionary).get("who", ""))) \
			or not (words("places") as Dictionary).has(paper["id"]):
		return {}
	return out


## The line on the card between two days for something that happened, or "" when it has none. What is paid by the month is in the
## line about the month.
static func card(event: Dictionary) -> String:
	if str(event.get("kind", "")) == "month":
		return ""
	var key: String = "copy_missed_off" if str(event["type"]) == "copy_missed" and bool(event["off"]) else str(event["type"])
	if key == "care_unpaid" and int(event["amount"]) > 0:
		key = "care_unpaid_back"
	var line: String = str(words("days").get(key, ""))
	if str(event["type"]) == "copy_missed":
		line += " " + str(words("days")["copy_where"])
	return line.format({"why": event.get("text", ""), "number": event.get("invoice", ""), "back": event.get("back", ""), "amount": "%s kr" % SchoolWork.kr(int(event.get("amount", 0)))})


# ---------------------------------------------------------------------------
# What is noticed the day after

static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var care: Care = sim.firm.care
	if int(care.door["drives"]) >= 0 and sim.firm.day >= int(care.door["drives"]) and care.mail("eva_drove").is_empty():
		_write(sim, "eva_drove", {}, out)
	if sim.firm.customers.has_come_to("reached", Customers.MICKE):
		_micke(sim, out)
	if not sim.firm.errands.paper("care_tomas").is_empty():
		_tomas(sim, out)
	_rolf(sim, out)
	return out


## Micke tries from home every morning and from work in the break. He writes when a way in that he had is gone, and again when it is
## another one. When the page is down too, his ordinary letter from chapter 1 comes instead: see instead_of().
static func _micke(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var care: Care = sim.firm.care
	var ssh: int = sim.hosting.service_port("ssh")
	var home: bool = Care.gets_in(sim, str(sim.firm.customers.of(Customers.MICKE)["home"]), Customers.MICKE, ssh)
	var work: bool = Care.gets_in(sim, str(Care.value("strangers")["micke_work"]), Customers.MICKE, ssh)
	if work:
		care.note_said(Customers.MICKE, BEEN_IN)
	if not home and not Care.gets_in(sim, str(sim.firm.customers.of(Customers.MICKE)["home"]), Customers.MICKE, sim.hosting.service_port("web")):
		return
	var last: String = str(_last(care, Array(SHUT) + ["micke_in_again"]).get("id", ""))
	if home and (work or not care.has_said(Customers.MICKE, BEEN_IN)):
		if SHUT.has(last):
			_write(sim, "micke_in_again", {"time": str(words("after")[last])}, out, str(words("after")[last]))
		return
	var trouble: Dictionary = sim.firm.customers.of(Customers.MICKE)["trouble"]
	# He is at work on working days only, and one letter about the same thing is enough.
	if not GameDate.is_working_day(sim.firm.day) or not care.has_said(Customers.MICKE, BEEN_IN) or (not trouble.is_empty() and int(trouble["day"]) != sim.firm.day):
		return
	var now: String = SHUT[0] if home else SHUT[1] if work else SHUT[2]
	if now == last or (home and not trouble.is_empty()):
		return
	_write(sim, now, {}, out)


## The morning after the yellow box has gone somebody has read the last order. Whoever has told Rolf so to his face has had his answer, and what
## somebody of ours did there he has told them.
static func _rolf(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var paper: Dictionary = sim.firm.errands.paper("care_mill")
	if str(paper.get("state", "")) != Errands.DONE or paper.has("tells") or not sim.firm.care.mail("rolf_box_gone").is_empty() or sim.firm.care.has_said(MillWork.ROLF, "yellow/you_done"):
		return
	# The saw stands still on a weekend. In a game where it was long ago he has better things to do than to write about it.
	if GameDate.is_working_day(sim.firm.day) and sim.firm.day == GameDate.add_working_days(int(paper["done_day"]), 1):
		_write(sim, "rolf_box_gone", {}, out)


## Tomas's program tries his new way in at two o'clock.
static func _tomas(sim: NetworkSim, out: Array[Dictionary]) -> void:
	if Bill.is_quiet(sim, Customers.TOMAS):
		return
	var care: Care = sim.firm.care
	var last: String = str(_last(care, ["tomas_no_copy", "tomas_copy_back"]).get("id", ""))
	# That everybody else gets in there as well is another matter, and stops no copy.
	if str(Errands.tomas_gets_in(sim)["code"]) == "OK":
		if last == "tomas_no_copy":
			_write(sim, "tomas_copy_back", {}, out)
	elif last != "tomas_no_copy":
		_write(sim, "tomas_no_copy", {"port": Errands.port(), "rung": care.has_said(Customers.TOMAS, "take")}, out)


static func _last(care: Care, ids: Array) -> Dictionary:
	var found: Array = care.mails.filter(func(one: Dictionary) -> bool: return ids.has(str(one["id"])))
	return found[-1] if not found.is_empty() else {}


## Somebody who cannot get in is read the same evening. The others are no evening of their own.
static func _write(sim: NetworkSim, id: String, values: Dictionary, out: Array[Dictionary], time: String = "") -> void:
	sim.firm.care.write(id, sim.firm.day, GameDate.minutes_of(time if time != "" else str(Care.words()["mails"][id]["time"])), values)
	var event: Dictionary = {"type": id, "day": sim.firm.day}
	if SHUT.has(id) or id == "tomas_no_copy":
		event["needs_player"] = true
	out.append(event)


## The letter of these evenings that says the same as the ordinary one about this customer's trouble, and better, or {}. The mail
## program shows it in place of the other. `firm` is the firm in the state.
static func instead_of(firm: Dictionary, customer: String) -> Dictionary:
	var trouble: Dictionary = (firm["customers"][customer] as Dictionary).get("trouble", {})
	if trouble.is_empty() or not firm.has("care"):
		return {}
	for one: Dictionary in firm["care"]["mails"] as Array:
		if int(one["day"]) == int(trouble["day"]) and str(one["id"]).begins_with(customer + "_") and (SHUT.has(str(one["id"])) or str(one["id"]) == "tomas_no_copy"):
			return one
	return {}


## True while what they wrote about is still so, as far as they know: they have not written that it is over.
static func is_waiting(firm: Dictionary, customer: String) -> bool:
	var theirs: Array = (firm["care"]["mails"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]).begins_with(customer + "_"))
	return not theirs.is_empty() and (SHUT.has(str(theirs[-1]["id"])) or str(theirs[-1]["id"]) == "tomas_no_copy")
