extends "res://tests/case_care.gd"
## The days between the evenings of the clinic's autumn: what is invoiced and paid, what Eva, Micke and Tomas write, and what the
## calendar says about it.


func _due(h: GameHost) -> Array:
	return (c(h)["due"] as Array).map(func(one: Dictionary) -> String: return "%s %d" % [one["kind"], one["amount"]])


func _mails(h: GameHost, who: String) -> Array:
	return (c(h)["mails"] as Array).map(func(one: Dictionary) -> String: return str(one["id"])).filter(func(id: String) -> bool: return id.begins_with(who))


func _by_visit(h: GameHost) -> void:
	h._sim.firm.clinic.contract = "visit"


func _drives(h: GameHost) -> void:
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	does(h, AskStellanCommand.new("drive"))
	does(h, AskStellanCommand.new("drive/yes"))


func _micke_from(h: GameHost, sources: Array) -> void:
	var to: String = ""
	for one: Dictionary in (device(h, "router5")["rules"] as Array).duplicate():
		if int(one["port"]) == 22 and int(one["outside"]) == 1:
			to = str(one["to_ip"])
			does(h, RemoveRuleCommand.new("router5", int(one["id"])))
	if _micke_ip == "":
		_micke_ip = to
	for source: String in sources:
		does(h, AddRuleCommand.new("router5", rule(22, _micke_ip, {"from": source, "outside": 1})))

var _micke_ip: String = ""


func test_visit_is_invoiced_the_same_evening_and_paid() -> void:
	var h: GameHost = at(1)
	_by_visit(h)
	refused(h.submit(InvoiceCareCommand.new("visit")), "NOTHING_TO_INVOICE", "before the job is done", "kind")
	finish_xray(h)
	equal(_due(h), ["visit 650"], "due while still at the clinic")
	go(h, "garage")
	var before: int = OutWork.next_invoice(h._sim.firm)
	var sent: Dictionary = does(h, InvoiceCareCommand.new("visit"))
	equal(sent["amount"], 650, "the amount")
	equal(sent["number"], before, "the number")
	equal(OutWork.next_invoice(h._sim.firm), before + 1, "the next one gets another")
	equal(_due(h), [], "nothing more")
	refused(h.submit(InvoiceCareCommand.new("visit")), "NOTHING_TO_INVOICE", "twice", "kind")
	reloaded(h)
	var money: int = int(firm(h)["money"])
	while int(firm(h)["day"]) < int(sent["due_day"]):
		equal(int(firm(h)["money"]), money, "not paid early")
		end_day(h, int(firm(h)["day"]) + 1)
	check((firm(h)["book"] as Array).any(func(line: Dictionary) -> bool: return int(line["amount"]) == 650 and str(line["text"]).contains(str(sent["number"]))), "it is in the book")
	equal(c(h)["invoices"][0]["paid_day"], sent["due_day"], "paid on its day")


func test_no_visit_invoice_with_a_contract_by_the_month() -> void:
	var h: GameHost = at(1)
	h._sim.firm.clinic.contract = "month"
	finish_xray(h)
	equal(_due(h), [], "looked after by the month")


func test_looking_many_times_is_one_invoice() -> void:
	var h: GameHost = at(1)
	_by_visit(h)
	finish_xray(h)
	for _time: int in 5:
		Care.look(h._sim)
	equal(_due(h), ["visit 650"], "once")
	go(h, "garage")
	does(h, InvoiceCareCommand.new("visit"))
	for _time: int in 5:
		Care.look(h._sim)
	equal(_due(h), [], "not again")
	Care.forced = 0
	h._sim.firm.care.invoices = []
	Care.look(h._sim)
	equal(h._sim.firm.care.due, [], "nothing while it is not open")
	Care.forced = 1


func test_eva_writes_the_day_stellan_was_there() -> void:
	var h: GameHost = at(1)
	_drives(h)
	go(h, "garage")
	var on: int = int(c(h)["door"]["drives"])
	check(on > int(firm(h)["day"]), "another day")
	check(CareWork.waiting(h._sim.firm).any(func(one: Dictionary) -> bool: return int(one["day"]) == on and int(one["then"]) == -1), "in the calendar, and nothing to do")
	while int(firm(h)["day"]) < on:
		equal(_mails(h, "eva_drove"), [], "not before")
		end_day(h, int(firm(h)["day"]) + 1)
	equal(_mails(h, "eva_drove"), ["eva_drove"], "that day")
	end_day(h, int(firm(h)["day"]) + 1)
	equal(_mails(h, "eva_drove"), ["eva_drove"], "once")
	reloaded(h)


func test_micke_writes_about_the_way_in_that_is_gone() -> void:
	var h: GameHost = at(2)
	_micke_from(h, ["192.0.2.44"])
	var events: Array = end_day(h, int(firm(h)["day"]) + 1)["events"]
	equal(_mails(h, "micke"), ["micke_shut"], "from work")
	check(events.any(func(one: Dictionary) -> bool: return str(one["type"]) == "micke_shut" and bool(one["needs_player"])), "it is read that evening")
	equal((firm(h)["customers"]["micke"]["trouble"] as Dictionary), {}, "no ordinary letter")
	# Over the weekend and two days at work.
	for _day: int in 4:
		end_day(h, int(firm(h)["day"]) + 1)
	equal(_mails(h, "micke"), ["micke_shut"], "not every day")
	reloaded(h)
	_micke_from(h, ["192.0.2.44", "192.0.2.46"])
	end_day(h, int(firm(h)["day"]) + 1)
	equal(_mails(h, "micke"), ["micke_shut", "micke_in_again"], "in again")
	equal(c(h)["mails"][-1]["values"]["time"], "14:40", "in the break")


func test_micke_shut_out_at_home_gets_one_letter() -> void:
	for pair: Array in [[["192.0.2.46"], "micke_shut_home"], [[], "micke_shut_all"]]:
		var h: GameHost = at(2)
		_micke_ip = ""
		_micke_from(h, pair[0])
		end_day(h, int(firm(h)["day"]) + 1)
		equal(_mails(h, "micke"), [pair[1]], "his letter")
		equal(CareWork.instead_of(firm(h), "micke").get("id", ""), pair[1], "in place of the ordinary one")
		_micke_from(h, ["any"])
		end_day(h, int(firm(h)["day"]) + 1)
		equal(_mails(h, "micke"), [pair[1], "micke_in_again"], "and then he is in")


func test_nobody_writes_when_nothing_was_changed() -> void:
	for evening: int in [2, 5]:
		var h: GameHost = at(evening)
		end_day(h, int(firm(h)["day"]) + 1)
		equal(_mails(h, "micke"), [], "Micke")
		equal(_mails(h, "tomas"), [], "Tomas")


func test_tomas_misses_his_copy() -> void:
	for rung: bool in [false, true]:
		var h: GameHost = at(5)
		if rung:
			say(h, "tomas", "old")
			say(h, "tomas", "take")
		var kept: Dictionary = {}
		for one: Dictionary in (device(h, "router5")["rules"] as Array).duplicate():
			if int(one["port"]) == Errands.port():
				kept = one
				does(h, RemoveRuleCommand.new("router5", int(one["id"])))
		end_day(h, int(firm(h)["day"]) + 1)
		equal(_mails(h, "tomas"), ["tomas_no_copy"], "his letter")
		equal(c(h)["mails"][-1]["values"], {"port": Errands.port(), "rung": rung}, "what it says")
		equal(CareWork.instead_of(firm(h), "tomas").get("id", ""), "tomas_no_copy", "in place of the ordinary one")
		kept.erase("id")
		does(h, AddRuleCommand.new("router5", kept))
		end_day(h, int(firm(h)["day"]) + 1)
		equal(_mails(h, "tomas"), ["tomas_no_copy", "tomas_copy_back"], "his copy is back")


## Every way to copy, with what Eva was told that it costs, and what comes every month.
func test_copy_costs_what_eva_said_yes_to() -> void:
	var h: GameHost = at(3)
	var today: int = int(firm(h)["day"])
	for pair: Array in [["disk1", 2590, 0], ["disk2", 3280, 0], ["copy_one", 1900, 249], ["copy_many", 1900, 349], ["copy_treat", 1900, 0], ["viktor", 1900, 0]]:
		var care: Care = care_of(h)
		var made: Dictionary = Care.blank_copy()
		made.merge({"id": 1, "kind": pair[0], "from": "k_rec", "to": "k_treat", "at": "02:00", "keeps": 1, "since": today, "nights": [today], "tried_back": today}, true)
		care.copies = [made]
		care.next_copy = 2
		care.done["copy"] = today
		care.agreed = ""
		Care.look(h._sim)
		equal(care.due, [], "%s: Eva has not said yes" % pair[0])
		care.agreed = "copy_treat" if pair[0] != "copy_treat" else "viktor"
		Care.look(h._sim)
		equal(care.due, [], "%s: she said yes to another" % pair[0])
		care.agreed = pair[0]
		Care.look(h._sim)
		equal(_due(h), ["copy %d" % pair[1]], str(pair[0]))
		var firm_now: Firm = h._sim.firm
		var bill: int = OutWork._bill_day_from(firm_now, today)
		firm_now.day = bill
		var paid: Array = CareWork.money(firm_now)
		equal(paid.map(func(one: Dictionary) -> int: return int(one.get("amount", -1))), [pair[2]] if pair[2] > 0 else [], "%s: on the 25th" % pair[0])
		firm_now.day = OutWork._bill_day_from(firm_now, bill + 1)
		equal(CareWork.money(firm_now).map(func(one: Dictionary) -> String: return str(one["type"])), ["care_not_paid"] if pair[2] > 0 else [], "%s: none was made since" % pair[0])
		firm_now.day = today


## All kinds of invoices, in any order: no number twice and none missing.
func test_no_number_is_used_twice() -> void:
	var orders: Array = [["visit", "copy", "alone", "clinic", "mill"], ["clinic", "visit", "mill", "copy", "alone"], ["mill", "alone", "clinic", "copy", "visit"]]
	for order: Array in orders:
		var h: GameHost = at(2)
		var f: Firm = h._sim.firm
		var care: Care = f.care
		f.clinic.contract = "visit"
		care.done["copy"] = f.day
		care.done["alone"] = f.day
		var made: Dictionary = Care.blank_copy()
		made.merge({"id": 1, "kind": "copy_treat", "tried_back": f.day}, true)
		care.copies = [made]
		care.agreed = "copy_treat"
		Care.look(h._sim)
		for kind: String in order:
			if kind == "clinic":
				OutWork.send_invoice(h._sim, "job")
			elif kind == "mill":
				f.mill.invoices.append({"id": OutWork.next_invoice(f), "kind": "job", "amount": 1, "cut": 0, "day": f.day, "due_day": f.day + 9, "paid_day": -1, "orders": []})
			else:
				does(h, InvoiceCareCommand.new(kind))
		var numbers: Array = []
		for list: Array in [f.customers._invoices, f.clinic.invoices, f.mill.invoices, care.invoices]:
			numbers.append_array(list.map(func(one: Dictionary) -> int: return int(one["id"])))
		numbers.sort()
		equal(numbers, range(1, numbers.size() + 1), "the numbers with %s" % str(order))


## What Datorhallen brings to the clinic on a day it is shut does not make an evening.
func test_a_box_at_the_clinic_makes_no_evening() -> void:
	var h: GameHost = at(3)
	while GameDate.weekday_of(int(firm(h)["day"])) != 3:
		end_day(h, int(firm(h)["day"]) + 1)
	does(h, OrderItemCommand.new("disk_usb", "clinic"))
	equal(int(h._sim.firm.needed()["day"]), int(firm(h)["day"]) + 4, "they are open again on Monday")
	Care.forced = 0
	check(h._sim.firm._waiting().any(func(one: Dictionary) -> bool: return int(one["day"]) == int(firm(h)["day"]) + 1 and not one.has("then")), "before this, as it was")
	Care.forced = 1


func test_every_word_that_is_needed_is_there() -> void:
	for id: String in ["care_not_paid", "eva_drove", "micke_shut", "micke_shut_home", "micke_shut_all", "micke_in_again", "tomas_no_copy", "tomas_copy_back"]:
		check(CareWork.card({"type": id, "day": 1}) != "", id)
	equal(CareWork.card({"type": "care_paid", "day": 1, "kind": "copy", "invoice": 9, "amount": 2590}), "Eva has paid invoice no. 9. 2 590 kr, in the cash book.", "paid")
	equal(CareWork.card({"type": "care_paid", "day": 1, "kind": "month", "amount": 249}), "", "the month's page has it")


## Whoever has sent somebody with both papers and taken the third themselves is asked nothing until they have been there. The calendar says
## which day that is, that is the day it becomes, and the paper that is finished in the morning is not on the hooks any more.
func test_a_paper_somebody_has_taken_is_no_errand_of_ours() -> void:
	var h: GameHost = at(5, "dragan")
	for one: Dictionary in h._sim.firm.errands.papers:
		if str(one["id"]) == "care_tomas":
			one["state"] = Errands.DONE
	check(Errands.waits_for_us(h._sim.firm), "two papers wait for us")
	var first: int = int(does(h, SendErrandCommand.new("care_school", ["range", "password"]))["go_day"])
	check(Errands.waits_for_us(h._sim.firm), "and still the sawmill's")
	var second: int = int(does(h, SendErrandCommand.new("care_mill", ["update", "restart", "saw_off"]))["go_day"])
	check(not Errands.waits_for_us(h._sim.firm), "both are taken")
	for bill: Dictionary in care_of(h).due.duplicate():
		does(h, InvoiceCareCommand.new(str(bill["kind"])))
	h = reloaded(h)
	check(not Errands.waits_for_us(h._sim.firm), "and still when the game has been loaded")
	equal(Guide.step(h.get_state()), "papers_sent", "nothing for the player")
	var said: Dictionary = GuideCare.texts(h.get_state(), "papers_sent")
	check(not str(said).contains("{who}") and not str(said).contains("{place}") and str(said["ask"]).contains("Dragan"), str(said))
	# Successful staff errands are told on the next evening that has something else in it, not on an empty evening of their own.
	var notes: Dictionary = (load("res://ui/sheets/calendar_sheet.gd") as GDScript).call("notes_of", firm(h))
	check(notes.has(first) and notes.has(second), "both errands stand in the calendar")
	var events: Array = rest(h)["events"]
	check(int(firm(h)["day"]) > second, "nobody is called back just to hear that both succeeded")
	equal(events.filter(func(one: Dictionary) -> bool: return str(one["type"]) == "errands_wait").size(), 0, "nothing on the hooks is ours")
	var told: Array = events.filter(func(one: Dictionary) -> bool: return str(one["type"]) == "staff_errand")
	equal(told.size(), 2, "both errands are told when the next evening comes")
	for i: int in 2:
		var words: String = str(OutWork.read_file(OutWork.CARDS_PATH)["days"]["staff_errand"]).format({"who": "Dragan", "for": told[i]["for"], "said": told[i]["said"]})
		check(words.contains("the school" if i == 0 else "the sawmill") and not words.contains("{"), words)


## They could not do it, so the paper is ours again the next morning.
func test_a_paper_that_comes_back_waits_for_us() -> void:
	var h: GameHost = at(5, "dragan")
	for one: Dictionary in h._sim.firm.errands.papers:
		if str(one["id"]) in ["care_tomas", "care_school"]:
			one["state"] = Errands.DONE
	does(h, SendErrandCommand.new("care_mill", ["update", "restart"]))
	rest(h)
	check(Errands.waits_for_us(h._sim.firm), "the saw was on, and nothing was done")
	check(not GuideCare.is_idle(Guide.step(h.get_state())), "and the card on the wall leads to it: " + Guide.step(h.get_state()))
	rest(h)
	check(Errands.waits_for_us(h._sim.firm) and not GuideCare.is_idle(Guide.step(h.get_state())), "it hangs there the next morning, and holds no day up")


func test_a_copy_that_stops_is_said_on_the_card() -> void:
	for off: bool in [true, false]:
		var words: String = CareWork.card({"type": "copy_missed", "day": 1, "id": 1, "kind": "copy_one", "off": off, "text": "The machine it went to is gone, and the copies went with it."})
		check(words.contains("was not made") and not words.contains("{") and words.contains("switched off") == off, words)


## With a short time on the box the last addresses run out in the night, and then it is all of them. What is said holds for that too.
func test_the_whole_room_can_be_without() -> void:
	var h: GameHost = at(5)
	var four: String = str(GuideCare.texts(_at_school(h), "paper_school")["say"])
	check(four.contains("front row") and not four.contains("not only"), four)
	for id: Variant in SchoolDay.room(h._sim):
		h._sim.dev(str(id)).auto = false
		(h._sim.dev(str(id)).ports["eth0"] as NetworkSim.SimPort).ip = -1
	h._sim._school_found = {}
	h._sim._site_found = {}
	var all: String = str(GuideCare.texts(_at_school(h), "paper_school")["say"])
	check(all.contains("Not one of the sixteen has internet"), all)


func _at_school(h: GameHost) -> Dictionary:
	if str(h.get_state()["place"]["at"]) != "school":
		go(h, "school")
	return h.get_state()


## The build before this ends in the last days of August, with the school done and perhaps with a paper left on a hook. Eva rings in the first week
## of September, after one night at home at the most, whether anybody was taken on or not.
func test_it_begins_in_the_first_week_of_september() -> void:
	for left: String in ["", "tomas", "mill"]:
		for contract: String in ["each", "month", ""]:
			opened()
			var h: GameHost = host()
			check(h.load_save(SaveFile.migrate(old_save())), "the save loads")
			h._sim.firm.school.contract = contract
			var last: int = GameDate.day_of(2008, 8, 28)
			while h._sim.firm.day < last:
				end_day(h, mini(last, h._sim.firm.day + h._sim.firm.rest_max()))
				if care_of(h).is_on():
					break
			equal(care_of(h).stage, Care.NONE, "nothing before the build before it is over")
			if left != "":
				h._sim.firm.errands.paper(left)["state"] = Errands.OPEN
			end_day(h, h._sim.firm.day + h._sim.firm.rest_max())
			for _night: int in 4:
				# With a paper left and nothing answered to Agneta, there is something to do each evening. It is never an empty one.
				if care_of(h).is_on():
					break
				equal([contract, Guide.step(h.get_state())], ["", "answer_agneta"], "an evening before Eva's has something in it")
				end_day(h)
			var date: Dictionary = GameDate.of(h._sim.firm.day)
			equal([care_of(h).stage, int(date["month"]), int(date["day"]) <= 5], [Care.XRAY, 9, true], "a paper for '%s', the school pays '%s': %s" % [left, contract, date["text"]])
			equal(Guide.step(h.get_state()), "care_phone", "and Eva's call is what there is to do")
