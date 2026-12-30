extends "res://tests/case_care_c2.gd"
## Money after the night at the clinic, what Eva says about it, and the one day a month that Zeb goes out when his server is all he gets for it.

const CLINIC_NAME := "Kvarnbackens Tandvård"


## The night is over on this day with this much left of the records. What comes of it is what _finish() asks for.
func _ended(outcome: String, contract: String, on: int) -> GameHost:
	var h: GameHost = at("monday")
	var its: Firm = h._sim.firm
	its.day = on
	its.clinic.contract = contract
	care_of(h).due = []
	night(h)["outcome"] = outcome
	night(h)["unpaid"] = {}
	CareWork.night_is_over(h._sim)
	return h


func _lines_from(h: GameHost, first: int) -> Array:
	return h._sim.firm._book.slice(first).filter(func(line: Dictionary) -> bool: return str(line["text"]).begins_with(CLINIC_NAME)) \
			.map(func(line: Dictionary) -> Array: return [str(line["text"]).trim_prefix(CLINIC_NAME + ", "), int(line["amount"])])


func _paid_month(its: Firm, day: int, name: String) -> void:
	for month: Dictionary in its._months.duplicate():
		if int(month["day"]) == day:
			its._months.erase(month)
	its._months.append({"day": day, "month": name, "in": 1900, "out": 0, "lines": [{"text": "%s, %s" % [CLINIC_NAME, name], "amount": 1900, "kind": Firm.IN}]})


## What Eva says last on the Monday.
func _eva_says(h: GameHost) -> Dictionary:
	var state: Dictionary = h.get_state()
	for topic: String in ["first", "after", "keep"]:
		state["firm"]["seen"][CareLines.heard_key("eva", "monday_" + topic)] = true
	(state["firm"]["care"]["said"] as Array).append("eva/monday/mail")
	return CareLines.opening(state, "eva", "")


# ---------------------------------------------------------------------------
# Eva

func test_by_the_month_two_months_are_not_paid() -> void:
	# [the day it was over, the 25th before it, the one after it, their names]
	for one: Array in [[[2008, 10, 31], [2008, 10, 25], [2008, 11, 25], "October", "November"], [[2008, 11, 9], [2008, 10, 25], [2008, 11, 25], "October", "November"],
			[[2008, 11, 28], [2008, 11, 25], [2008, 12, 25], "November", "December"], [[2008, 12, 25], [2008, 12, 25], [2009, 1, 25], "December", "January"]]:
		for outcome: String in ["old", "none"]:
			var label: String = "%s on %s" % [outcome, str(one[0])]
			var on: int = GameDate.day_of(one[0][0], one[0][1], one[0][2])
			var last: int = GameDate.day_of(one[1][0], one[1][1], one[1][2])
			var next: int = GameDate.day_of(one[2][0], one[2][1], one[2][2])
			var h: GameHost = at("monday")
			_paid_month(h._sim.firm, last, one[3])
			h._sim.firm.day = on
			h._sim.firm.clinic.contract = "month"
			night(h)["outcome"] = outcome
			CareWork.night_is_over(h._sim)
			equal(night(h)["unpaid"], {"deal": "month", "last": last, "next": next, "back": 1900}, label)
			var from: int = h._sim.firm._book.size()
			h._sim.firm.day = next - 1
			OutWork.money(h._sim.firm)
			equal(_lines_from(h, from), [], label + ": nothing before the 25th")
			h._sim.firm.day = next
			var events: Array = OutWork.money(h._sim.firm)
			equal(_lines_from(h, from), [["%s: not paid, because of the lost records" % one[4], 0], ["%s: paid back, because of the lost records" % one[3], -1900]], label + ": 3 800 less than she would have paid")
			var told: Array = events.filter(func(event: Dictionary) -> bool: return str(event["type"]) == "care_unpaid")
			equal(told.size(), 1, label + ": it is told")
			var card: String = CareWork.card(told[0])
			check(card.contains(one[3]) and card.contains(one[4]) and card.contains("1 900 kr") and not card.contains("{"), card)
			check(not events.any(func(event: Dictionary) -> bool: return str(event["type"]) == "clinic_paid"), label + ": and no payment")
			from = h._sim.firm._book.size()
			h._sim.firm.day = OutWork._bill_day_from(h._sim.firm, next + 1)
			OutWork.money(h._sim.firm)
			check(not _lines_from(h, from).any(func(line: Array) -> bool: return str(line[0]).contains("lost records")), label + ": the month after that is an ordinary one")


## Something was off at the clinic on the 25th before, so she had not paid for that month and gets nothing back.
func test_a_month_she_had_not_paid_is_not_paid_back() -> void:
	var h: GameHost = at("monday")
	var its: Firm = h._sim.firm
	var last: int = GameDate.day_of(2008, 10, 25)
	_paid_month(its, last, "October")
	its._months[-1]["lines"] = []
	its.day = GameDate.day_of(2008, 10, 31)
	its.clinic.contract = "month"
	night(h)["outcome"] = "none"
	CareWork.night_is_over(h._sim)
	equal(night(h)["unpaid"]["back"], 0, "nothing to give back")
	var from: int = its._book.size()
	its.day = GameDate.day_of(2008, 11, 25)
	OutWork.money(its)
	equal(_lines_from(h, from), [["November: not paid, because of the lost records", 0]], "only the one line")


func test_by_the_visit_the_night_is_not_paid() -> void:
	var on: int = GameDate.day_of(2008, 10, 31)
	for outcome: String in ["friday", "days", "old", "none"]:
		var is_lost: bool = outcome in ["old", "none"]
		var h: GameHost = _ended(outcome, "visit", on)
		Care.look(h._sim)
		var due: Array = care_of(h).due.filter(func(one: Dictionary) -> bool: return str(one["kind"]) == "night")
		equal(due.map(func(one: Dictionary) -> int: return int(one["amount"])), [] if is_lost else [7425], outcome + ": the invoice")
		equal(night(h)["unpaid"].get("deal", ""), "visit" if is_lost else "", outcome)
		if is_lost:
			refused(h.submit(InvoiceCareCommand.new("night")), "NOTHING_TO_INVOICE", outcome, "kind")
		check(not CareWork.keeps_month(h._sim.firm), outcome + ": no month is kept")


func test_nothing_is_kept_when_the_records_are_there() -> void:
	for outcome: String in ["friday", "days"]:
		var h: GameHost = _ended(outcome, "month", GameDate.day_of(2008, 10, 31))
		equal(night(h)["unpaid"], {}, outcome)
		h._sim.firm.day = GameDate.day_of(2008, 11, 25)
		var from: int = h._sim.firm._book.size()
		OutWork.money(h._sim.firm)
		equal(_lines_from(h, from), [["November", 1900]], outcome + ": she pays as usual")


func test_what_eva_says_is_what_she_does() -> void:
	var on: int = GameDate.day_of(2008, 11, 28)
	var h: GameHost = _ended("old", "month", on)
	night(h)["unpaid"]["back"] = 1900
	var said: String = "\n".join(PackedStringArray(_eva_says(h)["lines"]))
	check(said.contains("November and December") and said.contains("already paid for November") and not said.contains("{"), said)
	night(h)["unpaid"]["back"] = 0
	said = "\n".join(PackedStringArray(_eva_says(h)["lines"]))
	check(said.contains("November and December") and not said.contains("already") and not said.contains("{"), said)
	said = "\n".join(PackedStringArray(_eva_says(_ended("none", "visit", on))["lines"]))
	check(said.contains("invoice") and not said.contains("November") and not said.contains("{"), said)
	for contract: String in ["month", "visit"]:
		equal(_eva_says(_ended("friday", contract, on)), {}, "nothing about money by the %s when only the Friday is gone" % contract)


func test_the_night_is_in_the_book_as_included() -> void:
	var its_lines: Callable = func(h: GameHost) -> Array:
		return h._sim.firm._book.filter(func(line: Dictionary) -> bool: return str(line["text"]).contains("11 hours, included"))
	var h: GameHost = at("monday")
	equal(h._sim.firm.clinic.contract, "month", "the save is of a firm that is paid by the month")
	equal((its_lines.call(h) as Array).map(func(line: Dictionary) -> int: return int(line["amount"])), [0], "once, when the night was over")
	h = at("night")
	h._sim.firm.clinic.contract = "visit"
	finish_night(h)
	equal(its_lines.call(h), [], "and not by the visit")


## It is kept in a save, and a night that was saved before it was kept still loads: then she pays as she did.
func test_it_is_kept_in_a_save() -> void:
	var h: GameHost = at("monday")
	night(h)["outcome"] = "old"
	CareWork.night_is_over(h._sim)
	equal(reloaded(h)._sim.firm.care.night["unpaid"], night(h)["unpaid"], "the same after loading")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	for wrong: Variant in [[], {"deal": "month"}, {"deal": "week", "last": 1, "next": 2, "back": 0}, {"deal": "month", "last": 1, "next": 2, "back": -5}]:
		var bad: Dictionary = saved.duplicate(true)
		bad["firm"]["care"]["night"]["unpaid"] = wrong
		check(not host().load_save(bad), "refused: %s" % str(wrong))
	(saved["firm"]["care"]["night"] as Dictionary).erase("unpaid")
	var before: GameHost = host()
	check(before.load_save(saved), "one from before loads")
	equal(night(before)["unpaid"], {}, "and nothing is taken off")
	equal("\n".join(PackedStringArray(_eva_says(before)["lines"])).contains("paying"), false, "nor does she say so")


# ---------------------------------------------------------------------------
# The copy

func _copied(kind: String) -> GameHost:
	var h: GameHost = at(3)
	var care: Care = care_of(h)
	var today: int = h._sim.firm.day
	var made: Dictionary = Care.blank_copy()
	made.merge({"id": 1, "kind": kind, "from": "k_rec", "to": "k_treat", "at": "02:00", "since": today, "nights": [today], "tried_back": today}, true)
	care.copies = [made]
	care.next_copy = 2
	care.done["copy"] = today
	care.agreed = kind
	Care.look(h._sim)
	return h


func test_a_copy_that_is_lost_is_still_invoiced() -> void:
	for one: Array in [["disk2", 3280], ["copy_one", 1900]]:
		var h: GameHost = _copied(one[0])
		var due: Array = care_of(h).due.duplicate(true)
		equal(due.map(func(what: Dictionary) -> int: return int(what["amount"])), [one[1]], "%s: it waits to be written" % one[0])
		NightGuest._nothing_left(care_of(h).copies[0])
		Care.look(h._sim)
		equal(care_of(h).due, due, "%s: and still does" % one[0])
		equal(does(h, InvoiceCareCommand.new("copy"))["amount"], one[1], "%s: the invoice" % one[0])
		equal(care_of(h).due, [], "%s: once" % one[0])


func test_a_monthly_fee_that_stops_is_told_about() -> void:
	for one: Array in [["copy_one", ["care_not_paid"]], ["copy_many", ["care_not_paid"]], ["disk2", []]]:
		var h: GameHost = _copied(one[0])
		NightGuest._nothing_left(care_of(h).copies[0])
		h._sim.firm.day = GameDate.day_of(2008, 10, 25)
		equal(CareWork.money(h._sim.firm).map(func(event: Dictionary) -> String: return str(event["type"])), one[1], one[0])


# ---------------------------------------------------------------------------
# Zeb, for his server alone

func _with_zeb(deal: String) -> GameHost:
	var h: GameHost = at("rest")
	Zeb.forced = 1
	Zeb.autumn_forced = 1
	ZebDays.forced = 1
	var zeb: Zeb = h._sim.firm.zeb
	zeb.stage = Zeb.WORKS
	zeb.deal = deal
	zeb.ring_day = -1
	zeb.done = Zeb.summer().map(func(id: String) -> Dictionary: return {"id": id, "day": 1, "halves": 1, "billed": 1, "amount": 1, "parts": 0, "told": {}, "tries": 0, "blind": false})
	return h


func _month_of(day: int) -> Array:
	return [GameDate.of(day)["year"], GameDate.of(day)["month"]]


func test_a_paper_makes_a_customer_wait_for_another_month() -> void:
	var h: GameHost = _with_zeb("free")
	var zeb: Zeb = h._sim.firm.zeb
	var goes: int = int(does(h, SendErrandCommand.new("rest_mill", ["update_rest"]))["go_day"])
	zeb.ring_day = goes
	ZebDays.make_room(h._sim.firm)
	check(zeb.ring_day > goes and _month_of(zeb.ring_day) != _month_of(goes), "the customer comes another month: %s" % GameDate.of(zeb.ring_day)["text"])
	check(GameDate.is_working_day(zeb.ring_day), "on a working day")
	check(_month_of(zeb.next_ring(h._sim.firm.day, h._sim.firm)) != _month_of(goes), "and so it is when the day is asked for")
	# He has been there.
	h._sim.firm.errands.paper("rest_mill").erase("sent")
	zeb.papers = [{"id": "rest_mill", "day": goes, "halves": 4}]
	zeb.ring_day = goes + 1 if _month_of(goes + 1) == _month_of(goes) else goes
	ZebDays.make_room(h._sim.firm)
	check(_month_of(zeb.ring_day) != _month_of(goes), "also afterwards")
	for deal: String in ["both", "pay"]:
		zeb.deal = deal
		zeb.ring_day = goes
		ZebDays.make_room(h._sim.firm)
		equal(zeb.ring_day, goes, deal + ": he is paid by the hour and goes to both")
	Zeb.autumn_forced = -1


func test_a_customer_makes_a_paper_wait_for_another_month() -> void:
	var h: GameHost = _with_zeb("free")
	var zeb: Zeb = h._sim.firm.zeb
	h._sim.firm.day = GameDate.day_of(2008, 11, 4)
	zeb.done[-1]["day"] = GameDate.day_of(2008, 11, 3)
	equal(ZebDays.next_day(h._sim, h._sim.firm.day, []), GameDate.day_of(2008, 12, 1), "not before December")
	zeb.done[-1]["day"] = GameDate.day_of(2008, 10, 31)
	equal(ZebDays.next_day(h._sim, h._sim.firm.day, []), GameDate.day_of(2008, 11, 5), "he was out in October, and November is free")
	zeb.deal = "both"
	zeb.done[-1]["day"] = GameDate.day_of(2008, 11, 3)
	equal(ZebDays.next_day(h._sim, h._sim.firm.day, []), GameDate.day_of(2008, 11, 5), "by the hour he goes the next day")
	Zeb.autumn_forced = -1


func test_no_hours_of_his_own_when_he_has_been_out_with_a_paper() -> void:
	# [the deal, the day of the paper or [], whether he does small jobs by himself in November]
	for one: Array in [["free", [], true], ["free", [2008, 11, 3], false], ["free", [2008, 10, 29], false], ["free", [2008, 10, 25], false], ["free", [2008, 10, 24], true], ["both", [2008, 11, 3], true]]:
		var h: GameHost = _with_zeb(one[0])
		var its: Firm = h._sim.firm
		its.day = GameDate.day_of(2008, 11, 25)
		its.zeb.papers = [{"id": "rest_mill", "day": GameDate.day_of(one[1][0], one[1][1], one[1][2]), "halves": 4}] if not (one[1] as Array).is_empty() else []
		var from: int = its._book.size()
		Zeb.money(its)
		var own: Array = its._book.slice(from).filter(func(line: Dictionary) -> bool: return str(line["text"]).begins_with("Small jobs that Zeb does"))
		equal(own.size(), 1 if one[2] else 0, "%s, out on %s" % [one[0], str(one[1])])
	Zeb.autumn_forced = -1
