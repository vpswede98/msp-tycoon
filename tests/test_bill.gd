extends "res://tests/case_bill.gd"
## Tomas's two bills. Every way out of it has an end that is told, the money fits in each of them, and doing nothing is one of them.


func test_it_is_found_on_the_page() -> void:
	var h: GameHost = on("letters", "nobody")
	answers_letters(h, "no", "no")
	var seen: Array = until_day(h, GameDate.day_of(2009, 1, 25))
	check(not types(seen).any(func(type: String) -> bool: return type.begins_with("bill_")), "nobody says anything in January: %s" % [types(seen)])
	equal(booked(h, h._sim.firm.day).map(func(line: Dictionary) -> String: return str(line["text"])), ["Tomas Hedlund, January: not paid"], "but it stands on the page")
	equal(shown(h), {"stage": "late"}, "and that is all the game shows of it")
	seen = until_day(h, GameDate.day_of(2009, 2, 25))
	equal(booked(h, h._sim.firm.day).size(), 2, "in February he is there twice")
	check(not types(seen).has("not_paid"), "and it is not because something is broken")
	seen = until_day(h, GameDate.day_of(2009, 2, 26))
	check(types(seen).has("bill_evening"), "the day after is the evening")
	without_per(h)
	equal([Guide.step(h.get_state()), int(shown(h)["sum"])], ["bill_decide", 798], "Jocke has seen it")


func test_what_he_took_off_is_not_owed() -> void:
	var h: GameHost = owes(func(it: GameHost) -> void: _free(it, 1))
	equal([(bill(h)["months"] as Array).size(), int(shown(h)["sum"])], [1, 399], "January was free")
	h = owes(func(it: GameHost) -> void: _free(it, 2))
	equal(bill(h), {}, "and with both of them free there is no such evening")


## So many months free, from January on.
func _free(h: GameHost, months: int) -> void:
	until_day(h, GameDate.day_of(2009, 1, 24))
	h._sim.firm.customers.of("tomas")["free_months"] = months


func test_without_him_there_is_nothing() -> void:
	var h: GameHost = owes(func(it: GameHost) -> void: it._sim.delete_machine(Bill.machine(it._sim).id))
	equal([bill(h), GuideBill.step(h.get_state())], [{}, ""], "he is no customer, and nothing mentions it")


func test_every_way_says_what_it_costs() -> void:
	var h: GameHost = owes()
	var ways: Array = shown(h)["ways"]
	equal(ways.map(func(way: Dictionary) -> String: return str(way["id"])), ["reminder", "call", "slices", "off", "let_go"], "five ways")
	for way: Dictionary in ways:
		whole(str(way["name"]) + str(way["cost"]))
	check(str(ways[0]["cost"]).contains("Tuesday"), "it takes until Tuesday: " + str(ways[0]["cost"]))
	check(str(ways[2]["cost"]).contains("4 months"), "four months: " + str(ways[2]["cost"]))
	refused(h.submit(BillWayCommand.new("slices")), "BILL_ONCE", "he hasn't heard about it", "way")
	refused(h.submit(BillWayCommand.new("moon")), "UNKNOWN_LINE", "no such way", "way")
	refused(h.submit(BillCallCommand.new("solveig", "")), "SPRING_NOBODY_TO_CALL", "she isn't home", "who")
	refused(h.submit(BillBagCommand.new("sit")), "BILL_NOT_HERE", "he isn't here", "")
	refused(h.submit(BillMailCommand.new()), "MAIL_NEEDS_NONE", "nobody has written", "")


func test_a_reminder_brings_nothing_and_locks_nothing() -> void:
	var h: GameHost = owes()
	does(h, BillWayCommand.new("reminder"))
	equal(GuideBill.step(h.get_state()), "", "nothing more tonight")
	refused(h.submit(BillWayCommand.new("reminder")), "BILL_ONCE", "one is enough", "way")
	var seen: Array = until_day(h, GameDate.day_of(2009, 3, 3))
	check(types(seen).has("bill_no_answer"), "on Tuesday it is said that nothing came: %s" % [types(seen)])
	equal(GuideBill.step(h.get_state()), "bill_decide", "and it can be decided again")
	comes(h)
	bag(h, "sit")
	equal([str(shown(h)["bag"]["next"]), shown(h)["bag"]["left"]], ["remind", 12], "it lies uppermost, unopened, and makes twelve")
	bag(h, "open", "remind")
	check(str(shown(h)["bag"]["letters"]["remind"]["date"]) == "26 February", "with the day it was written")


func test_he_answers_what_he_is_asked() -> void:
	var h: GameHost = owes()
	var before: int = h._sim.firm.clock
	var said: String = calls_him(h, ["came", "copy"])
	whole(said)
	check(said.contains("My wife does the books.") and not said.contains("hip"), "and no more than that: " + said)
	equal(h._sim.firm.clock - before, 15, "a quarter of an hour")
	equal(shown(h)["calls"]["tomas"], ["bring", "bye"], "two questions a call")
	does(h, BillCallCommand.new("tomas", "bye"))
	equal(GuideBill.step(h.get_state()), "", "that was tonight")
	does(h, BillCallCommand.new("tomas", ""))
	equal(shown(h)["calls"]["tomas"], ["away", "when", "bring", "bye"], "and he can be called again")
	said = str(does(h, BillCallCommand.new("tomas", "away"))["says"][0]["text"])
	check(said.contains("hip") and said.contains("third of April"), "then he says it: " + said)
	said = str(does(h, BillCallCommand.new("tomas", "bring"))["says"][0]["text"])
	check(said.contains("tonight, at 18:30") and not said.contains("hip"), "he doesn't say it twice: " + said)
	h = owes()
	said = calls_him(h, ["bring"])
	check(said.contains("hip") and said.contains("thirty-one years"), "whoever has not asked is told why: " + said)


func test_what_he_says_about_us() -> void:
	var texts: Array = []
	for times: int in 3:
		var h: GameHost = owes()
		h._sim.firm.upkeep.stops.clear()      # the evening that is played here has had one already
		for _time: int in times:
			h._sim.firm.upkeep.stops.append({"day": 3, "what": ["server"], "when": "tonight", "told": false, "minded": ["tomas"], "late_told": [], "minutes": 5, "planned": 5, "took": 5, "back_at": 0, "minded_at": -1})
		texts.append(calls_him(h, ["copy"]))
	check(texts[0] != texts[1] and texts[1] != texts[2], "each game has its own: %s" % [texts])


func test_not_in_slices() -> void:
	var h: GameHost = owes()
	calls_him(h, ["when", "bye"])
	equal(str(does(h, BillWayCommand.new("slices"))["says"][0]["text"]), "I don't owe people money in slices.", "he won't")
	refused(h.submit(BillWayCommand.new("slices")), "BILL_ONCE", "once is enough", "way")
	equal(int(shown(h)["sum"]), 798, "and nothing has changed")


func test_the_sum_is_always_the_pile() -> void:
	var h: GameHost = owes()
	comes(h)
	var said: String = bag(h, "sit")
	check(said.contains("21") and said.contains("300"), "he says first what there is: " + said)
	equal([clock(h), shown(h)["bag"]["left"]], ["18:30", 11], "eleven letters at half past six")
	refused(h.submit(BillBagCommand.new("open", "pipes")), "BILL_NEXT", "the one on top comes first", "with")
	var sum: int = 0
	var heard: String = ""
	while str(shown(h)["bag"]["next"]) != "":
		var id: String = shown(h)["bag"]["next"]
		whole(str(shown(h)["bag"]["front"]))
		if bool(shown(h)["bag"]["his_next"]):
			refused(h.submit(BillBagCommand.new("open", id)), "BILL_HIS", "his hand is on it", "with")
			heard += bag(h, "keep", id)
			continue
		bag(h, "open", id)
		for line: String in shown(h)["bag"]["letters"][id]["lines"]:
			whole(line)
		refused(h.submit(BillBagCommand.new("say", "hat")), "UNKNOWN_LINE", "not yet", "with")
		sum += int(shown(h)["bag"]["letters"][id]["amount"])
		heard += bag(h, "lay", id, "week")
		equal(int(shown(h)["bag"]["week"]), sum, id + ": the slip says what lies there")
		reloaded(h)
	equal(sum, 798 + 3200 + 4800 + 6940 + 14860 + 2310, "all of it")
	equal(heard.count("more than there is"), 1, "he says it once: " + heard)
	bag(h, "lay", "pipes", "wait")
	equal(int(shown(h)["bag"]["week"]), sum - 14860, "and a pile can be changed")
	said = bag(h, "say", "hat")
	refused(h.submit(BillBagCommand.new("lay", "pipes", "week")), "BILL_HAT", "not after that", "")
	check(said.contains("What do I owe you"), "he asks at the door: " + said)
	bag(h, "owe", "nothing")
	equal([bill(h)["stage"], bill(h)["way"], bill(h)["waited"]], ["over", "bag", ["pipes"]], "over")
	equal(got(h, h._sim.firm.day), 798, "and we have our money")


func clock(h: GameHost) -> String:
	return GameDate.time_text(h._sim.firm.clock)


func test_our_own_is_paid_wherever_it_lies() -> void:
	var heard: Array = []
	for pile: String in ["week", "wait", "away"]:
		var h: GameHost = owes()
		comes(h)
		sorts(h, PLAIN.merged({"ours_1": pile, "ours_2": pile}, true))
		heard.append(bag(h, "say", "hat"))
		equal(got(h, h._sim.firm.day), 798, pile + ": it is paid")
		bag(h, "owe", "hours")
		equal(got(h, h._sim.firm.day), 798 + 900, "and two hours of the evening")
	var rule: String = "I pay a bill the day I get it"
	check(not str(heard[0]).contains(rule) and str(heard[1]).contains(rule) and str(heard[2]).contains(rule), "in his own words: %s" % [heard])


func test_the_hospitals_two_letters() -> void:
	var h: GameHost = owes()
	comes(h)
	bag(h, "sit")
	while not bool(shown(h)["bag"]["his_next"]):
		var id: String = shown(h)["bag"]["next"]
		bag(h, "open", id)
		bag(h, "lay", id, "wait")
	bag(h, "keep", "hers")
	check((shown(h)["bag"]["lines"] as Array).has("valves"), "it can be said later as well")
	var said: String = bag(h, "say", "valves")
	check(said.contains("at eleven"), "then the one in his pocket comes out again: " + said)
	check(str(shown(h)["bag"]["letters"]["hers"]["lines"]).contains("Friday 3 April, at eleven"), "and says when she comes home")
	equal(bill(h)["his"], [], "he keeps nothing")


func test_his_first_invoice() -> void:
	var h: GameHost = owes()
	comes(h)
	refused(h.submit(BillInvoiceCommand.new("office", "Valves", 43, 420, 10)), "BILL_NO_INVOICE", "nobody knows of any hours", "")
	sorts(h, PLAIN.merged({"pipes": "week"}, true), "valves")
	check(bool(shown(h)["bag"]["can_invoice"]) and not (shown(h)["bag"]["lines"] as Array).has("last_bill"), "the letter has said it already")
	check(int(shown(h)["bag"]["week"]) > int(shown(h)["bag"]["cash"]), "there is too little")
	for wrong: Array in [["ward", "Valves", 43, 420, 10, "BILL_INVOICE_TO", "to"], ["office", " ", 43, 420, 10, "BILL_INVOICE_WHAT", "what"], ["office", "Valves", 34, 420, 10, "BILL_INVOICE_HOURS", "hours"],
			["office", "Valves", 43, 402, 10, "BILL_INVOICE_EACH", "each"], ["office", "Valves", 43, 420, 11, "UNKNOWN_LINE", "days"]]:
		refused(h.submit(BillInvoiceCommand.new(wrong[0], wrong[1], wrong[2], wrong[3], wrong[4])), wrong[5], "not like that", wrong[6])
	var said: String = str(does(h, BillInvoiceCommand.new("office", "Valves in the culvert", 43, 420, 10))["says"][0]["text"])
	check(said.contains("18 060") and said.contains("March"), "he says when it is here: " + said)
	equal(int(shown(h)["bag"]["cash"]), 21300 + 18060, "and it changes what can be paid")
	var so_far: String = str(shown(h)["bag"]["so_far"])
	check(so_far.contains("21 300 kr") and so_far.contains("18 060 kr") and so_far.contains("9 March") and not so_far.contains("39 360"), "what isn't there yet is not counted as his, and has its day: " + so_far)
	bag(h, "say", "hat")
	equal(bill(h)["waited"], [], "all of it")
	bag(h, "owe", "pipes")
	until_day(h, GameDate.day_of(2009, 3, 12))
	var text: String = str(mails(h)[-1]["lines"])
	check(text.contains("The hospital has paid for January.") and text.contains("copy of the books was there"), "and he writes so: " + text)


func test_what_became_of_the_piles() -> void:
	for his: String in ["keep", "valves"]:
		var h: GameHost = owes()
		comes(h)
		var away: Dictionary = {}
		for id: String in PLAIN:
			away[id] = "wait"
		sorts(h, away, his)
		bag(h, "say", "hat")
		bag(h, "owe", "nothing")
		var seen: Array = until_day(h, GameDate.day_of(2009, 3, 12))
		check(types(seen).has("bill_after"), "it is said on 12 March")
		var lines: Array = mails(h)[-1]["lines"]
		equal(lines.size(), 6 + (2 if his == "keep" else 1) + 2, "a line for each thing: %s" % [lines])
		for line: String in lines:
			whole(line)
		check(str(lines[-2]).contains("copy"), "and the last one is about the copy")
		seen = until_day(h, GameDate.day_of(2009, 4, 8))
		check(types(seen).has("bill_wife") and not types(seen).has("bill_left"), "his wife calls")
		equal(GuideBill.step(h.get_state()), "bill_wife", "and it is the phone")
		var said: String = str(does(h, BillCallCommand.new("solveig", ""))["says"][0]["text"])
		check(said.contains("the tax office"), "about what waited: " + said)
		equal(shown(h)["calls"]["solveig"], ["me", "both"], "somebody thought so")
		does(h, BillCallCommand.new("solveig", "both"))
		equal([bill(h)["wife"], bill(h)["wife_said"]], ["done", "both"], "and it is kept who it was")
		reloaded(h)


func test_switched_off() -> void:
	var h: GameHost = owes()
	machine_power(h, false)
	equal(GuideBill.step(h.get_state()), "", "that is something too")
	var seen: Array = until_day(h, h._sim.firm.day + 1)
	check(types(seen).has("bill_no_copy") and not types(seen).has("trouble") and not types(seen).has("tomas_no_copy"), "he writes once: %s" % [types(seen)])
	check(mails(h)[-1].has("reply"), "and can be answered")
	does(h, BillMailCommand.new())
	refused(h.submit(BillMailCommand.new()), "MAIL_NEEDS_NONE", "once", "")
	equal([bill(h)["stage"], GuideBill.step(h.get_state())], ["door", "bill_door"], "he comes the same evening")
	refused(h.submit(BillDoorCommand.new("")), "BILL_AT_OFFICE", "to the office", "")
	go(h, "office")
	for text: Dictionary in does(h, BillDoorCommand.new(""))["says"]:
		whole(str(text["text"]))
	check(str(does(h, BillDoorCommand.new("take"))["says"][0]["text"]).contains("tells me first"), "he needs somebody who does")
	equal([got(h, h._sim.firm.day), GuideBill.step(h.get_state())], [798, "bill_on"], "exact money, and his machine goes on again")
	machine_power(h, true)
	equal(GuideBill.step(h.get_state()), "", "on")
	until_day(h, GameDate.day_of(2009, 3, 25))
	equal(got(h, h._sim.firm.day), 399, "he pays for March")
	seen = until_day(h, GameDate.day_of(2009, 4, 25))
	check(types(seen).has("bill_left") and types(seen).has("bill_gittan") and not types(seen).has("bill_wife"), "then he is gone, and Gittan has heard: %s" % [types(seen)])
	equal(got(h, h._sim.firm.day), 0, "and pays no more")
	machine_power(h, false)
	seen = until_day(h, h._sim.firm.day + 2)
	check(not types(seen).has("trouble"), "nor does he miss his machine")
	reloaded(h)


func test_switched_off_without_a_word() -> void:
	var h: GameHost = owes()
	machine_power(h, false)
	var seen: Array = until_day(h, h._sim.firm.day + 3)
	check(types(seen).count("bill_no_copy") == 2 and types(seen).has("bill_heard"), "Jocke tells him in the end: %s" % [types(seen)])
	seen = until_day(h, h._sim.firm.day + 1)
	check(types(seen).has("bill_in_the_slot"), "and whoever isn't there finds it on the floor")
	equal([got(h, h._sim.firm.day), bill(h)["way"]], [798, "off"], "paid")
	h = owes()
	machine_power(h, false)
	until_day(h, h._sim.firm.day + 1)
	machine_power(h, true)
	seen = until_day(h, h._sim.firm.day + 1)
	check(types(seen).has("bill_copy_back") and Bill.is_open(h._sim.firm), "put on again, and nobody has said anything")


func test_let_go_and_doing_nothing() -> void:
	for way: String in ["let_go", ""]:
		var h: GameHost = owes()
		if way != "":
			does(h, BillWayCommand.new(way))
			equal([got(h, h._sim.firm.day), shown(h)["ways"]], [0, []], "crossed out, and the paper is gone")
		var seen: Array = until_day(h, GameDate.day_of(2009, 4, 8))
		check(types(seen).has("bill_wife"), "she calls")
		var said: String = str(does(h, BillCallCommand.new("solveig", ""))["says"][0]["text"])
		check(said.contains("January, February and March") and said.contains("three bills"), "about all of them: " + said)
		whole(said)
		does(h, BillCallCommand.new("solveig", str(shown(h)["calls"]["solveig"][0])))
		equal(got(h, h._sim.firm.day), 3 * 399, "and it is paid the same day")
		until_day(h, GameDate.day_of(2009, 4, 25))
		equal(got(h, h._sim.firm.day), 399, "and then it is as it always was")


func test_nobody_answers_her() -> void:
	var h: GameHost = owes()
	var seen: Array = until_day(h, GameDate.day_of(2009, 4, 16))
	equal([types(seen).count("bill_wife_again"), types(seen).count("bill_wife_wrote")], [2, 1], "she writes in the end")
	equal([bill(h)["way"], got(h, GameDate.day_of(2009, 4, 8))], ["april", 3 * 399], "and has paid")


func test_nobody_is_there_when_he_comes() -> void:
	var h: GameHost = owes()
	calls_him(h, ["bring"])
	var seen: Array = until_day(h, GameDate.day_of(2009, 3, 6))
	equal(types(seen).count("bill_comes_again"), 2, "he comes back twice: %s" % [types(seen)])
	check(types(seen).has("bill_missed") and Bill.is_open(h._sim.firm), "and then it is as before")
	h = owes()
	comes(h)
	bag(h, "sit")
	bag(h, "open", "ours_2")
	seen = until_day(h, h._sim.firm.day + 1)
	check(types(seen).has("bill_comes_again"), "whoever goes home in the middle goes on another evening: %s" % [types(seen)])
	equal(int(bill(h)["comes"]), h._sim.firm.day, "the one after, since he was here on the first")
	go(h, "office")
	bag(h, "sit")
	equal(bill(h)["read"], ["ours_2"], "with what was done already")
