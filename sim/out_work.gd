class_name OutWork
extends RefCounted
## The work away from the garage: the dentist who rings, and the premises the firm rents. What happens
## in the evenings between, what comes in and goes out for it, and what each thing done there leads to.
##
## What has been said is kept in ClinicJob and OfficeStep. What works is asked of SiteCheck. All dates are
## worked out from what has happened, with the values in data/site_work.json.

const CLINIC := "clinic"
const OFFICE := "office"
const OFFICE_PC := "o_pc"
const OFFICE_ROUTER := "o_router"
const AIR := "k_air"
const PATH := "res://data/site_work.json"
const TALK_PATH := "res://data/clinic_talk.json"
const STEPS_PATH := "res://data/site_steps.json"
const CARDS_PATH := "res://data/site_cards.json"
## Commands that ask or tell, and so change nothing in a customer's network.
const LEAVES_ALONE: PackedStringArray = ["go", "end_day", "note_seen", "set_light", "build_desk", "build_table", "take_paper", "plug_hood", "ping", "lookup", "connect", "save_settings", "look", "talk", "ask_pause", "ask_guest",
		"show_work", "reset", "line_turn", "pin_sheet"]
## What it is called when something bought has come to a place.
const DELIVERED: Dictionary = {CLINIC: "clinic_boxes", OFFICE: "office_router", SchoolDay.SITE: "school_boxes", "mill": "mill_boxes"}
## Eva's mails that ask for an offer.
const ASKS: PackedStringArray = ["eva_zeb", "eva_off", "eva_off_zeb", "eva_ahead"]
const UNPACKS: PackedStringArray = ["place_device", "swap_device", "unplace_device"]

## Whether the phone rings at all. It is "open" in data/site_work.json, and nowhere else. A test can say
## otherwise for itself: 1 is open, 0 is shut, and -1 is what the file says.
static var forced: int = -1

static var _files: Dictionary = {}


## A file from data/, read once. Every game gets the same one, so nobody changes what comes from here.
static func read_file(path: String) -> Dictionary:
	if not _files.has(path):
		_files[path] = Firm._read_json(path)
	return _files[path] as Dictionary


static func value(site: String, key: String) -> Variant:
	return (read_file(PATH)[site] as Dictionary)[key]


static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(read_file(PATH)["open"])


static func _calendar(key: String, values: Dictionary = {}) -> String:
	return str((read_file(PATH)["calendar"] as Dictionary)[key]).format(values)


# ---------------------------------------------------------------------------
# Days

## Whether the clinic is open late that day.
static func is_late_open(firm: Firm, day: int) -> bool:
	var hours: Dictionary = (firm._sites[CLINIC] as Dictionary)["open"]
	return not GameDate.is_holiday(day) and (hours["weekdays"] as Array).any(func(weekday: Variant) -> bool: return int(weekday) == GameDate.weekday_of(day))


static func open_day_from(firm: Firm, day: int) -> int:
	while not is_late_open(firm, day):
		day += 1
	return day


## The morning after the night without power, when the clinic had lost its contact, or -1. Somebody who has let
## weeks go by since that night is called about a power cut the clinic has had by itself.
static func called_day(firm: Firm) -> int:
	if firm.clinic.lost_day >= 0:
		return firm.clinic.lost_day
	return firm.night_call.day + 1 if firm.night_call.state == NightCall.DONE else -1


## The next evening the phone may ring, or -1.
static func ring_day(firm: Firm) -> int:
	if not is_open() or firm.clinic.state != ClinicJob.NONE or firm.night_call.state != NightCall.DONE:
		return -1
	return open_day_from(firm, maxi(firm.day + 1, firm.night_call.day + int(value(CLINIC, "rings_after_night"))))


## The first evening after today when everything for the second job is there and they are open late.
static func job_day(firm: Firm) -> int:
	var from: int = firm.day + 1
	for order: Dictionary in firm._orders:
		if str(order["state"]) == "ordered" and str(order.get("site", "")) == CLINIC:
			from = maxi(from, int(order["arrive_day"]))
	return open_day_from(firm, from)


static func _bill_day_from(firm: Firm, day: int) -> int:
	while int(GameDate.of(day)["day"]) != int(firm.isp_value("bill_day")):
		day += 1
	return day


## What is on its way, for Firm._waiting().
static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var clinic: ClinicJob = firm.clinic
	var office: OfficeStep = firm.office
	if ring_day(firm) >= 0:
		out.append({"day": ring_day(firm), "text": _calendar("phone")})
	if clinic.state == ClinicJob.AGREED and clinic.visit_day > firm.day:
		out.append({"day": clinic.visit_day, "text": _calendar("visit"), "told": true})
	elif clinic.state in [ClinicJob.CALLED, ClinicJob.SEEN] or clinic.meter == "off" or clinic.state == ClinicJob.AGREED or (ClinicOutage.is_on(clinic) and not firm.errands.is_hanging(CLINIC)):
		out.append({"day": open_day_from(firm, firm.day + 1), "text": _calendar("visit"), "told": true})
	elif (clinic.state == ClinicJob.MENDED and not has_asked(clinic)) or (clinic.state == ClinicJob.APART and int(clinic.invoice("job").get("paid_day", -1)) >= 0):
		out.append({"day": firm.day + 1, "text": _calendar("eva_mail")})
	for sent: Dictionary in clinic.invoices:
		if int(sent["paid_day"]) < 0:
			out.append({"day": int(sent["due_day"]), "text": _calendar("paid", {"number": sent["id"]}), "told": true})
			if str(sent["kind"]) != "job":
				out[-1]["then"] = -1
	if clinic.meter == "coming":
		out.append({"day": clinic.meter_day, "text": _calendar("meter"), "told": true, "then": -1})
	if next_page(firm) != "":
		out.append({"day": _bill_day_from(firm, firm.day + 1), "text": _calendar("month"), "told": true})
	if office.state == OfficeStep.ONLINE and clinic.mail("gittan_sign").is_empty():
		out.append({"day": maxi(firm.day + 1, _sign_mail_day(firm)), "text": _calendar("sign_mail")})
	if office.sign_day > firm.day:
		out.append({"day": office.sign_day, "text": _calendar("sign"), "told": true})
	if clinic.ask_day > firm.day:
		out.append({"day": clinic.ask_day, "text": _calendar("ask_again")})
	out.append_array(MillWork.waiting(firm))
	return out


## Gittan writes about the window the day after the premises are on the internet. When Tomas is going to
## write some days later she waits for that evening, so that neither of them has one with nothing else in it.
static func _sign_mail_day(firm: Firm) -> int:
	return maxi(firm.office.day + 1, int(firm.customers.of(Customers.TOMAS)["wish_day"]) if firm.customers.has(Customers.TOMAS) else -1)


## Which page of the month would be put before the player on the next 25th, or "". The first one after the
## clinic has paid, and once more when the room was rented after that.
static func next_page(firm: Firm) -> String:
	if firm.clinic.state != ClinicJob.PAID or firm.office.pages.has("month") or firm.office.pages.has("rent"):
		return ""
	var rented: bool = firm.office.has_come_to(OfficeStep.RENTED)
	if firm.office.pages.has("no_office"):
		return "rent" if rented else ""
	return "month" if rented else "no_office"


# ---------------------------------------------------------------------------
# Money. Firm asks on every new day, before the month is added up. A job that is paid once is written as
# such, so that what a month brings is what the next one brings too. `gone` is what does not work at the clinic.

static func money(firm: Firm, gone: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var clinic: ClinicJob = firm.clinic
	var date: Dictionary = GameDate.of(firm.day)
	var book: Dictionary = read_file(CARDS_PATH)["book"]
	var work: Dictionary = read_file(PATH)["work"]
	for sent: Dictionary in clinic.invoices:
		if int(sent["paid_day"]) < 0 and firm.day >= int(sent["due_day"]):
			sent["paid_day"] = firm.day
			firm._write(int(sent["amount"]), str(book[sent["kind"]]).format({"number": sent["id"]}), Firm.ONCE, str(work[sent["kind"]]))
			out.append({"type": "clinic_paid", "day": firm.day, "amount": sent["amount"], "invoice": sent["id"], "kind": sent["kind"]})
	out.append_array(MillWork.money(firm))
	if int(date["day"]) != int(firm.isp_value("bill_day")):
		return out
	var month: String = str(date["month_name"])
	if CareWork.keeps_month(firm):
		out.append(CareWork.keep_month(firm))
	elif clinic.contract == "month" and clinic.has_come_to(ClinicJob.APART) and clinic.day < firm.day and not gone.is_empty():
		out.append(ClinicOutage.not_paid(firm, gone, month))
	elif clinic.contract == "month" and clinic.has_come_to(ClinicJob.APART) and clinic.day < firm.day:
		var care: int = int(value(CLINIC, "month"))
		firm._write(care, str(book["month"]).format({"month": month}), Firm.IN, str(work["month"]))
		out.append({"type": "clinic_paid", "day": firm.day, "amount": care, "kind": "month"})
	if firm.office.has_come_to(OfficeStep.RENTED) and firm.office.rented_day < firm.day:
		if firm.day == _bill_day_from(firm, firm.office.rented_day + 1):
			firm._write(0, str(book["rent_free"]).format({"month": month}), Firm.OUT)
			out.append({"type": "rent_free", "day": firm.day})
		else:
			var rent: int = int(value(OFFICE, "rent"))
			out.append({"type": "rent", "day": firm.day, "amount": rent, "lent": firm._pay(rent, str(book["rent"]).format({"month": month}), Firm.OUT)})
	var hood: Dictionary = Hood.bill(firm, month)
	if not hood.is_empty():
		out.append(hood)
	return out


## What comes back every month, when no job is paid and nothing is bought: {"month_in": from the customers in the
## garage, "month_out": for the garage, "costs": what else is in the sum, "each_month": what is left}. Until a plan has been
## ordered for the premises it is the one with a fixed address.
static func each_month(firm: Firm) -> Dictionary:
	var comes_in: int = 0
	for sent: Dictionary in firm.customers._invoices:
		if str(sent["customer"]) != Zeb.WHO or not firm.zeb.has_free_server():
			comes_in += int(sent["amount"])
	var goes_out: int = int(firm.plan_info(firm._plan).get("price", 0)) + firm.customers.electricity()
	if firm._extra_state == "active":
		goes_out += int(firm._extra_value("price"))
	var costs: Dictionary = _costs(firm)
	return {"month_in": comes_in, "month_out": goes_out, "costs": costs,
			"each_month": comes_in - goes_out + int(costs["clinic"]) - int(costs["rent"]) - int(costs["line"]) - int(costs["second"])}


## What the clinic pays every month, and each thing the premises cost every month.
static func _costs(firm: Firm) -> Dictionary:
	var plan: Dictionary = firm.plan_info(str((firm.lines.get(OFFICE, {}) as Dictionary).get("plan", value(OFFICE, "plan"))))
	return {"clinic": int(value(CLINIC, "month")) if firm.clinic.contract == "month" else 0, "rent": int(value(OFFICE, "rent")),
			"line": int(plan.get("price", 0)), "fixed": bool(plan.get("fixed", false)),
			"second": int(firm._extra_value("price")) if str(firm.extra_at(OFFICE)["state"]) != "none" else 0}


## What the work comes to, with what is taken off: {"amount", "cut"}.
static func price(firm: Firm, kind: String) -> Dictionary:
	var visit: Dictionary = value(CLINIC, "visit")
	var whole: int = int(value(CLINIC, "job")) if kind == "job" else int(visit["hours"]) * int(visit["each"])
	var off: int = int(value(CLINIC, "deduction")) if firm.clinic.was_cut(kind) else 0
	return {"amount": whole - off, "cut": off}


## The invoices that can be written now.
static func due_invoices(clinic: ClinicJob) -> Array[String]:
	var out: Array[String] = []
	# Not the same evening: Eva writes first if there is something she does not want to pay for.
	if clinic.has_come_to(ClinicJob.MENDED) and has_asked(clinic) and clinic.invoice("visit").is_empty():
		out.append("visit")
	if clinic.has_come_to(ClinicJob.APART) and clinic.invoice("job").is_empty():
		out.append("job")
	return out


## The number of the next invoice to somebody who is visited.
static func next_invoice(firm: Firm) -> int:
	return firm.customers._invoices.size() + firm.clinic.invoices.size() + firm.mill.invoices.size() + firm.care.invoices.size() + 1


static func send_invoice(sim: NetworkSim, kind: String) -> Dictionary:
	var firm: Firm = sim.firm
	var sum: Dictionary = price(firm, kind)
	var number: int = next_invoice(firm)
	var due: int = GameDate.working_day_from(firm.day + int(value(CLINIC, "pay_days")))
	firm.clinic.invoices.append({"id": number, "kind": kind, "amount": sum["amount"], "cut": sum["cut"], "day": firm.day, "due_day": due, "paid_day": -1,
			"visit_day": _work_day(firm.clinic, kind)})
	return {"invoice_id": number, "amount": sum["amount"], "due_day": due}


static func _work_day(clinic: ClinicJob, kind: String) -> int:
	for line: Dictionary in clinic.notebook:
		if str(line["key"]) == ("tick_apart" if kind == "job" else "mended"):
			return int(line["day"])
	return clinic.day


# ---------------------------------------------------------------------------
# A new day

## Everything the night and the day brought. The player is in the garage, and the day has been counted.
static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var firm: Firm = sim.firm
	var clinic: ClinicJob = firm.clinic
	var out: Array[Dictionary] = []
	_ring(sim, out)
	if clinic.state in [ClinicJob.NONE, ClinicJob.RANG]:
		return out
	# Nobody was told, but they find out for themselves when they come in in the morning.
	if clinic.state in [ClinicJob.CALLED, ClinicJob.SEEN] and bool(sim.how_site(CLINIC)["mended"]):
		_come_to_mended(sim, firm.day - 1, 1200)
	if clinic.state == ClinicJob.AGREED and bool(sim.how_site(CLINIC)["apart"]) and clinic.touched:
		_come_to_apart(sim, firm.day - 1, 1200)
	if clinic.meter == "off" and is_back(sim):
		_meter_over(sim, firm.day - 1, 1200)
		out.append({"type": "meter_over", "day": firm.day})
	clinic.touched = false
	clinic.changed_at = -1
	# Neither of them says that all is well when it is not. What they had to say comes when it is.
	var gone: Array[String] = ClinicOutage.off(sim)
	if clinic.state == ClinicJob.MENDED and clinic.day < firm.day and not has_asked(clinic) and gone.is_empty():
		_eva_asks(sim, out)
	if clinic.state == ClinicJob.AGREED and firm.day == clinic.visit_day:
		out.append({"type": "clinic_open", "day": firm.day})
	var job: Dictionary = clinic.invoice("job")
	if clinic.state == ClinicJob.APART and not job.is_empty() and int(job["paid_day"]) >= 0 and gone.is_empty():
		clinic.come_to(ClinicJob.PAID, firm.day)
		if clinic.contract == "visit":
			clinic.ask_day = _bill_day_from(firm, firm.day + 1)
		clinic.write("eva_paid", firm.day)
		clinic.write("gittan_room", firm.day)
		firm.office.come_to(OfficeStep.OFFERED, firm.day)
		sim.put_in_place(OFFICE)
		out.append({"type": "asked_eva", "day": firm.day, "needs_player": true})
		out.append({"type": "asked_gittan", "day": firm.day})
	if is_contract_coming(firm) and firm.day >= contract_day(firm):
		clinic.letters.append({"id": "eva_contract_" + clinic.contract, "day": firm.day})
		out.append({"type": "contract_garage", "day": firm.day})
	_office(sim, out)
	_meter(sim, out)
	ClinicOutage.new_day(sim, out)
	if clinic.ask_day == firm.day and not ClinicOutage.off(sim).is_empty():
		clinic.ask_day = _bill_day_from(firm, firm.day + 1)  # she has something else to think about
	if clinic.ask_day == firm.day:
		clinic.write("eva_ask_again", firm.day)
		out.append({"type": "asked_eva", "day": firm.day, "needs_player": true})
	_questions(firm, out)
	Hood.new_day(firm, out)
	MillWork.new_day(sim, out)
	WalkIn.new_day(sim, out)
	return out


## Without the premises an evening could be one number to change, or one page to read. Then somebody asks
## something as well.
static func _questions(firm: Firm, out: Array[Dictionary]) -> void:
	var clinic: ClinicJob = firm.clinic
	if firm.customers.has(Customers.TOMAS):
		var tomas: Dictionary = firm.customers.of(Customers.TOMAS)
		if str(tomas["want"]) == Customers.WANT_MOVED and int(tomas["want_day"]) == firm.day and clinic.state == ClinicJob.PAID \
				and clinic.mail("gittan_sign").is_empty() and clinic.mail("birgitta_socket").is_empty():
			clinic.write("birgitta_socket", firm.day)
			out.append({"type": "asked_birgitta", "day": firm.day, "needs_player": true})
	if firm.office.state == OfficeStep.OFFERED and firm.office.page == "no_office" and clinic.mail("gittan_keep").is_empty():
		clinic.write("gittan_keep", firm.day)
		out.append({"type": "asked_gittan", "day": firm.day, "needs_player": true})


## The phone rings when nothing else is going on, and again the next evening if nobody answered.
static func _ring(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if firm.clinic.state == ClinicJob.RANG:
		firm.clinic.come_to(ClinicJob.NONE, firm.day)
	if not is_open() or firm.clinic.state != ClinicJob.NONE or firm.night_call.state != NightCall.DONE:
		return
	if firm.day < firm.night_call.day + int(value(CLINIC, "rings_after_night")) or not is_late_open(firm, firm.day) or not _is_quiet(sim):
		return
	if firm.clinic.lost_day < 0 and firm.day > firm.night_call.day + int(value(CLINIC, "night_is_old_after")):
		firm.clinic.lost_day = firm.day - int(value(CLINIC, "rings_after_own"))
	firm.clinic.come_to(ClinicJob.RANG, firm.day)
	out.append({"type": "phone", "day": firm.day, "needs_player": true})


## Nobody in chapter 1 is in trouble, waits for an answer or is cut off.
static func _is_quiet(sim: NetworkSim) -> bool:
	var firm: Firm = sim.firm
	if not firm.chapter_seen() or not firm.upkeep.stop.is_empty() or firm.customers.current() != "":
		return false
	for customer: String in firm.customers.ids():
		var person: Dictionary = firm.customers.of(customer)
		if not (person.get("trouble", {}) as Dictionary).is_empty() or str(person.get("want", "")) != "":
			return false
	return (sim._how_apart()["cut_off"] as Array).is_empty()


static func has_asked(clinic: ClinicJob) -> bool:
	return clinic.mails.any(func(mail: Dictionary) -> bool: return str(mail["id"]) in ASKS or str(mail["id"]) == "eva_quiet")


## Zeb has told the player about the X-ray computer: that it answers now, or that it did before the power cut.
static func zeb_has_told(heard: Array) -> bool:
	return ["reaches_xray", "still_off", "works"].any(func(topic: String) -> bool: return heard.has("zeb/evening_1/" + topic))


## What Eva writes the day after depends on how the waiting room was left, and on what Zeb found there.
static func _eva_asks(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var clinic: ClinicJob = sim.firm.clinic
	var found: Dictionary = sim.how_site(CLINIC)
	if clinic.was_cut("visit"):
		clinic.write("eva_cut_visit" if _took_the_cards(clinic, "visit") else "eva_cut_visit_other", sim.firm.day)
	var id: String = "eva_quiet"
	if bool(found["apart"]):
		id = "eva_ahead"
	elif not is_ok(found, "guest_out"):
		id = "eva_off_zeb" if zeb_has_told(clinic.heard) else "eva_off"
	elif zeb_has_told(clinic.heard):
		id = "eva_zeb"
	clinic.write(id, sim.firm.day)
	if id != "eva_quiet":
		clinic.come_to(ClinicJob.ASKED, sim.firm.day)
	out.append({"type": "asked_eva", "day": sim.firm.day, "needs_player": true})


static func _took_the_cards(clinic: ClinicJob, kind: String) -> bool:
	return clinic.cut.any(func(entry: Dictionary) -> bool: return str(entry["for"]) == kind and str(entry["thing"]) == "card_out")


static func _is_contract(letter: Dictionary) -> bool:
	return str(letter["id"]).begins_with("eva_contract_")


## True from when she has the address until the agreement lies on the bench.
static func is_contract_coming(firm: Firm) -> bool:
	return str(firm.clinic.mail("eva_paid").get("reply", "")) != "" and not firm.clinic.letters.any(_is_contract)


## Eva writes the agreement at work the day after she has the address, and the post takes a night.
static func contract_day(firm: Firm) -> int:
	return GameDate.add_working_days(int(firm.clinic.mail("eva_paid").get("reply_day", firm.day - 3)), 2)


static func _office(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	var office: OfficeStep = firm.office
	var line: Dictionary = firm.lines.get(OFFICE, {}) as Dictionary
	if not line.is_empty() and str(line["state"]) == "active" and int(line["day"]) == firm.day:
		firm.clinic.letters.append({"id": "isp_office", "day": firm.day})
		if Sites.has_old_router(sim):
			Sites.bring_old_router(sim, OFFICE)
		out.append({"type": "jocke_office", "day": firm.day, "needs_player": true})
	if office.state == OfficeStep.ONLINE and firm.day >= _sign_mail_day(firm) and firm.clinic.mail("gittan_sign").is_empty():
		firm.clinic.write("gittan_sign", firm.day)
		out.append({"type": "asked_gittan", "day": firm.day, "needs_player": true})
	if office.sign_day == firm.day:
		out.append({"type": "sign_up", "day": firm.day, "needs_player": true})
	if int(GameDate.of(firm.day)["day"]) == int(firm.isp_value("bill_day")) and office.page == "":
		office.page = next_page(firm)


## The ISP's address on a line without a fixed one changes now and then, like the garage's.
static func moves_tonight(firm: Firm) -> bool:
	var line: Dictionary = firm.lines.get(OFFICE, {}) as Dictionary
	if line.is_empty() or str(line["state"]) != "active" or bool(firm.plan_info(str(line["plan"])).get("fixed", false)):
		return false
	var since: int = firm.day - int(line["day"])
	return since > 0 and since % int(value(OFFICE, "line_changes_every")) == 0


## The electricity company, at six in the morning. What comes back is worked out from what was saved. When
## everything did, nobody is needed, and it is one line on the next evening's card.
static func _meter(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var clinic: ClinicJob = sim.firm.clinic
	if clinic.meter != "coming" or sim.firm.day != clinic.meter_day:
		return
	var before: Array[String] = works(sim)
	var off_before: Array[String] = ClinicOutage.off(sim)
	sim.restart_site(CLINIC, GameDate.minutes_of(str((value(CLINIC, "meter") as Dictionary)["at"])))
	var now: Array[String] = works(sim)
	var lost: Array = before.filter(func(id: String) -> bool: return not now.has(id))
	clinic.meter = "ok" if lost.is_empty() else "off"
	clinic.meter_lost = lost
	# What was off already is not the meter's doing, and she says so.
	var still: Array = off_before.filter(func(id: String) -> bool: return not now.has(id))
	if not still.is_empty():
		var is_news: bool = not lost.is_empty() or still.any(func(id: String) -> bool: return not ClinicOutage.is_told(clinic, id))
		ClinicOutage.tell(clinic, still, sim.firm.day)
		clinic.write("birgitta_meter_same" if lost.is_empty() else "birgitta_meter_more", sim.firm.day, -1, {"things": things_text(lost), "before": things_text(still)})
		out.append({"type": "meter_same" if lost.is_empty() else "meter", "day": sim.firm.day, "needs_player": is_news})
		return
	var id: String = "birgitta_meter_some"
	if lost.is_empty():
		id = "birgitta_meter_ok"
	elif not now.has("rec_out") and not now.has("card_out") and not now.has("guest_out") and not sim.is_online("k_treat"):
		id = "birgitta_meter_all"
	elif lost == ["guest_out"]:
		id = "birgitta_meter_guest"
	elif lost.has("rec_out") and lost.has("card_out") and now.has("pictures") and sim.is_online("k_treat"):
		id = "birgitta_meter_reception"
	clinic.write(id, sim.firm.day, -1, {"things": things_text(lost)})
	out.append({"type": "meter_ok" if lost.is_empty() else "meter", "day": sim.firm.day, "needs_player": not lost.is_empty()})


# ---------------------------------------------------------------------------
# What works

static func is_ok(found: Dictionary, need_id: String) -> bool:
	return (found["needs"] as Array).any(func(need: Dictionary) -> bool: return str(need["id"]) == need_id and bool(need["ok"]))


## What gets through at the clinic now, as the ids in "needs".
static func works(sim: NetworkSim) -> Array[String]:
	var out: Array[String] = []
	for need: Dictionary in sim.how_site(CLINIC)["needs"]:
		if bool(need["ok"]):
			out.append(str(need["id"]))
	return out


## What follows from the rules and is no use to work out twice: "door_open" to the treatment room, "is_back"
## after the meter, "open_tonight" and "next_open" (a day), "due": the invoices that can be written with
## what they come to, and "still_off": what Birgitta waits for, and "called_day",
## the date over her first lines in the notebook.
static func facts(sim: NetworkSim) -> Dictionary:
	var due: Array = due_invoices(sim.firm.clinic).map(func(kind: String) -> Dictionary: return {"kind": kind}.merged(price(sim.firm, kind)))
	return {"door_open": SiteTalk.is_door_open(sim), "is_back": is_back(sim), "open_tonight": bool(Sites.opens(sim, CLINIC)["open"]),
			"next_open": open_day_from(sim.firm, sim.firm.day + 1), "due": due, "still_off": still_off(sim) if sim.firm.clinic.pause else [], "same_numbers": same_numbers(sim),
			"called_day": called_day(sim.firm)}


## Two routers at the clinic with the same network inside, one behind the other, or about to be:
## {"router": the one behind, "other", "network": "192.168.0.x"}. {} when there are none.
static func same_numbers(sim: NetworkSim) -> Dictionary:
	var routers: Array[NetworkSim.SimDevice] = []
	for id: String in sim._device_order:
		var device: NetworkSim.SimDevice = sim.dev(id)
		if device.site == CLINIC and device.kind == "nat_router" and sim.is_present(id):
			routers.append(device)
	for router: NetworkSim.SimDevice in routers:
		var beyond: Array = Wires.segment(sim, router, NetworkSim.WAN).map(func(entry: Dictionary) -> String: return str(entry["device"]))
		# The old one from the attic is told about before it has a cable.
		var bare: bool = str(router.info["id"]) == GuideSites.ATTIC_ROUTER and not sim.device_in_use(router.id)
		for other: NetworkSim.SimDevice in routers:
			if other == router or not (bare or beyond.has(other.id)):
				continue
			for net: RouterNet in router.nets:
				for near: RouterNet in other.nets:
					if net.ip >= 0 and near.ip >= 0 and (Ip.same_network(net.ip, near.ip, net.mask) or Ip.same_network(net.ip, near.ip, near.mask)):
						return {"router": router.id, "other": other.id, "network": Ip.to_text(net.ip).get_basename() + ".x"}
	return {}


## What his lines about the premises need besides: "ip", the premises' own address; "wan", where the
## garage is found from outside; "fixed"; "next_page" with "month_day", the next 25th; and each_month().
static func office_facts(sim: NetworkSim) -> Dictionary:
	return each_month(sim.firm).merged({"fixed": sim.firm.lines.has(OFFICE) and IspLines.is_fixed(sim, OFFICE), "wan": Ip.to_text(sim.internet_address()), "next_page": next_page(sim.firm), "sign_mail_day": maxi(sim.firm.day + 1, _sign_mail_day(sim.firm)),
			"month_day": _bill_day_from(sim.firm, sim.firm.day + 1)})


## Everything that was lost when the meter was changed works again, and nothing of their own is off.
static func is_back(sim: NetworkSim) -> bool:
	var now: Array[String] = works(sim)
	return bool(sim.how_site(CLINIC)["mended"]) and sim.firm.clinic.meter_lost.all(func(id: String) -> bool: return now.has(id))


## "the card machine and the X-ray pictures", for the ids of needs or devices.
static func things_text(ids: Array) -> String:
	var names: Dictionary = read_file(STEPS_PATH)["names"]
	var out := PackedStringArray(ids.map(func(id: String) -> String: return str(names[id])))
	return "".join(out) if out.size() < 2 else ", ".join(out.slice(0, -1)) + " and " + out[-1]


## What the premises are like: whether the PC there is on the internet, and who gets at the server's
## page from outside: {"online", "open_to": "", "us" or "everybody", "door": {"address", "port", "rule_no"}
## or {}, "open_no": the number of the rule a stranger gets in by, or 0, "own_no": that of one for this address only, or 0,
## "ip", "stopped": why it is not reached, or "",
## "way": the first thing that is wrong on the way there, as in OfficeWay, or {}}.
static func judge_office(sim: NetworkSim) -> Dictionary:
	var active: bool = str((sim.firm.lines.get(OFFICE, {}) as Dictionary).get("state", "")) == "active"
	var out: Dictionary = {"online": false, "open_to": "", "door": {}, "open_no": 0, "own_no": 0, "ip": Ip.to_text(IspLines.address_of(sim, OFFICE)) if active else "", "stopped": "", "way": {}}
	if not sim.is_present(OFFICE_PC):
		return out
	out["online"] = gets_out(sim, OFFICE_PC)
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	if gate == null or not sim.is_present(NetworkSim.SERVER):
		return out
	var page: int = sim.hosting.service_port("page")
	for at: int in gate.rules.size():
		var rule: Dictionary = gate.rules[at]
		if not _is_for_the_page(sim, rule, page):
			continue
		var address: int = sim.port_address(gate.id + "/" + NetworkSim.WAN) if int(rule["outside"]) == 1 else gate.extra_ip
		var port: int = int(rule["port"]) if int(rule["port"]) > 0 else page
		if address >= 0 and ends_at_server(sim.connect_port(OFFICE_PC, address, port)) and (out["door"] as Dictionary).is_empty():
			out["door"] = {"address": Ip.to_text(address), "port": port, "rule_no": at + 1}
			out["open_to"] = "us"
		# Another rule than the one we come in by can let in others, so a stranger tries each of them.
		var tried_by: Dictionary = _stranger_at_page(sim, address, port) if address >= 0 else {}
		if int(out["open_no"]) == 0 and not tried_by.is_empty():
			out["open_no"] = gate.rules.find(tried_by) + 1
		if int(out["own_no"]) == 0 and str(rule["from"]) == str(out["ip"]):
			out["own_no"] = at + 1
	if int(out["open_no"]) > 0 and str(out["open_to"]) != "":
		out["open_to"] = "everybody"
	if (out["door"] as Dictionary).is_empty():
		var tried: Dictionary = sim.connect_port(OFFICE_PC, sim.internet_address(), page) if sim.internet_address() >= 0 else {"code": "NO_IP"}
		out["stopped"] = str(tried["code"])
		out["way"] = OfficeWay.of(sim) if bool(out["online"]) else {}
	return out


## The rule by which somebody nobody knows gets to the server's page here, or {}.
static func _stranger_at_page(sim: NetworkSim, address: int, port: int) -> Dictionary:
	var stranger: String = str(sim.firm.customers.value("unknown_visitor"))
	if not ends_at_server(sim.connect_port(stranger, address, port)):
		return {}
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	var source: int = ((sim._outside[stranger] as NetworkSim.SimDevice).ports["eth0"] as NetworkSim.SimPort).ip
	return FirewallRule.deciding(gate.rules, Ip.to_text(source), Walk._outside_of(gate, address), "tcp", port)


## True when this rule lets somebody in to the server's own page.
static func _is_for_the_page(sim: NetworkSim, rule: Dictionary, page: int) -> bool:
	var inside: int = int(rule["to_port"]) if int(rule["to_port"]) > 0 else int(rule["port"])
	return str(rule["action"]) == FirewallRule.ALLOW and str(rule["proto"]) in ["tcp", NetworkSim.ANY] and Ip.parse(str(rule["to_ip"])) == sim.port_address(NetworkSim.SERVER_PORT) \
			and inside in [0, page]


static func ends_at_server(result: Dictionary) -> bool:
	return str(result.get("code", "")) == "OK" and str((result["forward"] as Array)[-1]["device"]) == NetworkSim.SERVER


## True when this one finds stadsnat.example by its name, and gets an answer from it.
static func gets_out(sim: NetworkSim, device_id: String) -> bool:
	return str(sim.connect_name(device_id, "stadsnat.example", 80)["code"]) == "OK"


# ---------------------------------------------------------------------------
# While the player is there. The host asks before() and after() around every command.

static func before(sim: NetworkSim) -> Array[String]:
	return works(sim) if sim.place == CLINIC and sim.firm.clinic.state != ClinicJob.NONE else ([] as Array[String])


## What a new box is put in the place of is off while that is done, however short it is.
static func behind(sim: NetworkSim, type: String, data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if type != "swap_device" or sim.place != CLINIC or sim.firm.clinic.state == ClinicJob.NONE:
		return out
	var order: Dictionary = sim.firm.order_info(int(data["order_id"]))
	var old: String = str(Sites.takes(sim, CLINIC, str(order.get("item", ""))).get("instead_of", ""))
	for id: String in works(sim):
		var way: Dictionary = SiteCheck.trace(sim, CLINIC, id)
		if ((way["forward"] as Array) + (way["back"] as Array)).any(func(hop: Dictionary) -> bool: return str(hop["device"]) == old):
			out.append(id)
	return out


## What this command did to them. Returns {"cut": [ids], "back": [ids]} for the reply, without what is empty.
static func after(sim: NetworkSim, type: String, had: Array[String], swapped: Array[String]) -> Dictionary:
	var out: Dictionary = {}
	var firm: Firm = sim.firm
	var clinic: ClinicJob = firm.clinic
	if sim.place == CLINIC and clinic.state != ClinicJob.NONE and not LEAVES_ALONE.has(type) and not NightGuest.is_on(firm):
		clinic.changed_at = firm.clock
		if not UNPACKS.has(type):
			clinic.touched = true
		var now: Array[String] = works(sim)
		var lost: Array[String] = had.filter(func(id: String) -> bool: return not now.has(id) or swapped.has(id))
		if clinic.pause and not lost.is_empty():
			clinic.paused_off = true
		var told: Array = _cut_off(firm, lost, firm.day, firm.clock) if not clinic.pause else []
		if not told.is_empty():
			out["cut"] = told
		var back: Array = ClinicOutage.is_back(firm, now)
		# She has said herself that it is back, so nobody has to tell her, and she waits for nothing more.
		if clinic.pause and not back.is_empty() and ClinicOutage.off(sim).is_empty() and still_off(sim).is_empty():
			clinic.pause = false
			clinic.paused_off = false
		if not back.is_empty() and told.is_empty():
			out["back"] = back
	MillWork.after(sim, type)
	# A router that is set right is not enough: somebody has sat down there and seen that it works.
	if firm.office.state == OfficeStep.RENTED and firm.office.seen_out and sim.place == OFFICE and sim.is_present(OFFICE_PC) and bool(sim.how_site(OFFICE)["online"]):
		firm.office.come_to(OfficeStep.ONLINE, firm.day)
	return out


## Write down what went off without anybody having been told: once for each thing and evening.
static func _cut_off(firm: Firm, things: Array, day: int, at: int) -> Array:
	# Nobody sits there and waits for anything in the middle of the night.
	if NightGuest.is_on(firm):
		return []
	var clinic: ClinicJob = firm.clinic
	var told: Array = []
	var work: String = "later"
	if clinic.state in [ClinicJob.CALLED, ClinicJob.SEEN]:
		work = "visit"
	elif not clinic.has_come_to(ClinicJob.APART):
		work = "job"
	for thing: String in things:
		if clinic.cut.any(func(entry: Dictionary) -> bool: return str(entry["thing"]) == thing and int(entry["day"]) == day):
			continue
		clinic.cut.append({"thing": thing, "day": day, "minutes": at, "for": work, "back": false})
		clinic.note("cut", day, at, thing)
		told.append(thing)
	return told


# ---------------------------------------------------------------------------
# Coming and going

## The evening is over. When Jocke is at the office he is the last one out, and pulls
## the plug of the drying hood.
static func lock_up(sim: NetworkSim) -> void:
	if bool(sim.firm.office.hood["on"]) and SiteTalk.where_is_jocke(sim.get_state()) == OFFICE:
		Hood.plug(sim.firm, false)


static func arrive(sim: NetworkSim) -> void:
	var firm: Firm = sim.firm
	var clinic: ClinicJob = firm.clinic
	if sim.place == OFFICE:
		firm.office.visited = true
	if sim.place != NetworkSim.GARAGE:
		clinic.trips.append({"place": sim.place, "day": firm.day, "from": firm.clock, "until": -1, "km": 2 * int(value(sim.place, "km"))})
	if sim.place == MillWork.MILL:
		MillWork.arrive(sim)
	if sim.place != CLINIC:
		return
	clinic.touched = false
	clinic.changed_at = -1
	clinic.note("visit", firm.day, firm.clock)
	if clinic.state == ClinicJob.AGREED and clinic.brings.has("r5_attic") and Sites.has_old_router(sim):
		Sites.bring_old_router(sim, CLINIC)


## The player leaves the place they are in. What Birgitta was promised back and is not back then is as
## bad as if nobody had told her.
static func leave(sim: NetworkSim) -> void:
	var firm: Firm = sim.firm
	var clinic: ClinicJob = firm.clinic
	if not clinic.trips.is_empty() and int(clinic.trips[-1]["until"]) < 0:
		clinic.trips[-1]["until"] = firm.clock
	WallSheets.leave(sim)
	if sim.place == OFFICE:
		firm.office.light_left = firm.office.light
		if firm.office.has_come_to(OfficeStep.ONLINE):
			firm.office.jocke_left = true
	if sim.place != CLINIC or not clinic.pause:
		return
	var left: Array = still_off(sim)
	clinic.pause = false
	if left.is_empty():
		clinic.note("pause_over" if clinic.paused_off else "pause_none", firm.day, firm.clock)
	else:
		_cut_off(firm, left, firm.day, firm.clock)


## What Birgitta had when she was asked to do without it, and does not have now.
static func still_off(sim: NetworkSim) -> Array:
	var now: Array[String] = works(sim)
	return sim.firm.clinic.had.filter(func(id: String) -> bool: return not now.has(id))


static func set_pause(sim: NetworkSim, on: bool) -> void:
	var clinic: ClinicJob = sim.firm.clinic
	clinic.pause = on
	if on:
		clinic.had = works(sim)
		clinic.pauses += 1
	clinic.note("pause" if on else "pause_over" if clinic.paused_off else "pause_none", sim.firm.day, sim.firm.clock)
	clinic.paused_off = false


# ---------------------------------------------------------------------------
# The jobs

static func show_mended(sim: NetworkSim) -> void:
	if sim.firm.clinic.meter == "off":
		_meter_over(sim, sim.firm.day, sim.firm.clock)
	else:
		_come_to_mended(sim, sim.firm.day, sim.firm.clock)


static func _come_to_mended(sim: NetworkSim, day: int, at: int) -> void:
	var clinic: ClinicJob = sim.firm.clinic
	clinic.come_to(ClinicJob.MENDED, day)
	clinic.pause = false
	clinic.note("mended", day, at)


static func _meter_over(sim: NetworkSim, day: int, at: int) -> void:
	sim.firm.clinic.meter = "mended"
	sim.firm.clinic.pause = false
	sim.firm.clinic.note("meter_over", day, at)


static func show_apart(sim: NetworkSim) -> void:
	_come_to_apart(sim, sim.firm.day, sim.firm.clock)


static func _come_to_apart(sim: NetworkSim, day: int, at: int) -> void:
	var clinic: ClinicJob = sim.firm.clinic
	clinic.come_to(ClinicJob.APART, day)
	clinic.pause = false
	clinic.note("tick_apart", day, at)
	clinic.meter = "coming"
	clinic.meter_day = open_day_from(sim.firm, day + int((value(CLINIC, "meter") as Dictionary)["days"]))
	if clinic.was_cut("job"):
		clinic.write("eva_cut_job" if _took_the_cards(clinic, "job") else "eva_cut_job_other", day, mini(at + 6, 1439))
	clinic.write("birgitta_meter_notice", day, mini(at + 9, 1439), {"meter_date": str(GameDate.of(clinic.meter_day)["text"])})


## The offer goes to Eva, and she answers. What we bring is paid for now and driven to the clinic.
static func send_offer(sim: NetworkSim, contract: String, brings: Array) -> Dictionary:
	var firm: Firm = sim.firm
	var clinic: ClinicJob = firm.clinic
	var lent: int = 0
	clinic.contract = contract
	clinic.brings = brings.duplicate()
	for item: String in brings:
		if str(firm.item_info(item).get("sold_by", "")) != "us":
			lent += int(sim.order_item(item, CLINIC)["lent"])
	clinic.come_to(ClinicJob.AGREED, firm.day)
	clinic.visit_day = job_day(firm)
	firm.clock += int((value(CLINIC, "answers_in") as Dictionary)["offer"])
	clinic.write("eva_yes_" + contract, firm.day, firm.clock, {"date": str(GameDate.of(clinic.visit_day)["text"])})
	return {"lent": lent, "visit_day": clinic.visit_day}


## The replies a mail can be given, or [] for one that needs none.
static func replies_to(mail_id: String) -> Array:
	return {"eva_quiet": ["tell"], "eva_paid": ["garage", "looking"], "eva_ask_again": ["month", "visit"], "birgitta_socket": ["no", "ring"],
			"gittan_keep": ["keep", "not_now"]}.get(mail_id, []) as Array


static func reply(sim: NetworkSim, mail_id: String, choice: String) -> Dictionary:
	var firm: Firm = sim.firm
	var clinic: ClinicJob = firm.clinic
	var mail: Dictionary = clinic.mail(mail_id)
	mail["reply"] = choice
	mail["reply_at"] = firm.clock
	mail["reply_day"] = firm.day
	firm.clock += int((value(CLINIC, "answers_in") as Dictionary)[mail_id])
	mail["answered_at"] = firm.clock
	match mail_id:
		"eva_quiet":
			clinic.come_to(ClinicJob.ASKED, firm.day)
		"eva_ask_again":
			clinic.contract = choice
	return {"answered_at": firm.clock}


static func rent(sim: NetworkSim) -> void:
	var firm: Firm = sim.firm
	firm.office.come_to(OfficeStep.RENTED, firm.day)
	firm.office.rented_day = firm.day
	firm.rented.append(OFFICE)


static func set_desk(sim: NetworkSim, where: String) -> void:
	sim.firm.office.desk = where
	sim.dev(OFFICE_PC).present = true
	sim._settle()


static func set_sign(sim: NetworkSim, text: String) -> void:
	sim.firm.office.sign_text = text
	sim.firm.office.sign_day = sim.firm.day + 1


## Something was asked from the PC in the premises: a ping or a connection. An answer from anything that is not in the
## room itself shows that it gets out, whatever it was that answered.
static func note_answer(sim: NetworkSim, result: Dictionary) -> void:
	var way: Array = result.get("forward", []) as Array
	if str(result.get("code", "")) != "OK" or way.is_empty():
		return
	var end: String = str(way[-1]["device"])
	if not sim.has_device(end) or sim.dev(end).site != OFFICE:
		sim.firm.office.seen_out = true


## The player has tried the server's page from the desk in the premises.
static func note_try(sim: NetworkSim, result: Dictionary) -> void:
	if ends_at_server(result) and str(result["service"]) == sim.hosting.service_name("tcp", sim.hosting.service_port("page")):
		sim.firm.office.reached = true
		sim.firm.office.tried = ""
	elif Ip.parse(str(result.get("target", ""))) in IspLines.own_addresses(sim):
		sim.firm.office.tried = str(result["code"])
