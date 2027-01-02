extends "res://tests/case_april.gd"
## The player's own pay in the cash book, and the months that count.

const PAY := 7350


func test_not_before_somebody_big_has_said_yes() -> void:
	var h: GameHost = on("shop")
	check(not its(h).has("pay"), "no such line before both have had their answer")
	refused(h.submit(SetOwnPayCommand.new(true)), "OWN_PAY_NOBODY", "nobody pays for it yet")
	check(not (h.to_save()["firm"].get("spring", {}) as Dictionary).has("pay"), "and nothing in the save")
	calls_up(h, "shop")
	calls_up(h, "shop", "april")
	var pay: Dictionary = its(h)["pay"]
	equal([pay["answer"], pay["kr"], pay["line"], pay["said"]], ["", PAY, "Pay myself, 7 350 kr a month", ""], "the evening they said yes it is there")
	check(str(pay["how"]).contains("25 February"), "with the day it begins: " + str(pay["how"]))


func test_it_can_be_changed_on_any_day() -> void:
	var h: GameHost = came()
	equal(GuideSpring.step(h.get_state()), "own_pay", "Jocke has a sentence about it")
	check(Guide.is_idle("own_pay"), "that keeps nobody here")
	for wants: bool in [true, false, false, true]:
		pays(h, wants)
		equal(its(h)["pay"]["answer"], "yes" if wants else "no", "as it was put")
		check(str(its(h)["pay"]["how"]) != "", "and it says what comes of it")
	equal(GuideSpring.step(h.get_state()), "", "nothing more about it")
	var again: GameHost = reloaded(h)
	same(again.get_state(), h.get_state(), "the state after loading")
	go(h, "office")
	pays(h, false)


func test_three_months_when_both_are_paid() -> void:
	var h: GameHost = came()
	pays(h)
	to_day(h, 2009, 2, 25)
	equal(brought("homes_paid").size(), 1, "the homes pay once")
	equal(brought("own_pay").size(), 1, "and the player is paid")
	equal((lines_of_month(h)[-1] as Dictionary)["text"], "My own pay, February", "last of everything")
	check(said(h).contains("one month out of three"), said(h))
	check(OwnPay.is_page_new(h.get_state()), "the page has something to say")
	equal(GuideSpring.step(h.get_state()), "own_month", "and Jocke says so")
	does(h, NoteSeenCommand.new(OwnPay.page_key(sim(h).firm.day)))
	check(not OwnPay.is_page_new(h.get_state()), "it has been read")
	to_day(h, 2009, 3, 25)
	check(said(h).contains("two months out of three"), said(h))
	same(reloaded(h).get_state(), h.get_state(), "in the middle of it")
	letter(h)
	answers(h, "no")
	to_day(h, 2009, 4, 25)
	check(said(h).contains("the third month"), said(h))
	check(OwnPay.is_done(sim(h).firm), "and that is that")


func test_a_month_that_does_not_count_says_why() -> void:
	var h: GameHost = came()
	to_day(h, 2009, 2, 25)
	equal([said(h), brought("own_pay").size()], ["This one doesn't count. You weren't paid.", 0], "nobody decided")
	pays(h, false)
	to_day(h, 2009, 3, 25)
	equal(said(h), "This one doesn't count. You weren't paid.", "not yet")
	pays(h)
	sim(h).firm.money = 0
	rules(h).envelope["monthly"] = 500
	goes_on(h, func() -> bool: return not rules(h).other.is_empty())
	answers(h, "no")
	to_day(h, 2009, 4, 25)
	var lent: int = 0
	for line: Dictionary in lines_of_month(h):
		lent += int(line["amount"]) if str(line["kind"]) == Firm.JOCKE else 0
	check(lent > 0, "Jocke had to lend")
	equal(said(h), "This one doesn't count. Jocke had to lend you %s kr." % SchoolWork.kr(lent), "and it says how much")
	equal(OwnPay.counted(rules(h).pay), 0, "none of them counts")


func test_alone_only_the_own_pay_counts() -> void:
	var h: GameHost = came("homes", "nobody")
	pays(h)
	to_day(h, 2009, 2, 25)
	equal(brought("salary").size(), 0, "nobody else is paid")
	check(said(h).contains("Nobody else here is paid by the month") and said(h).contains("one month"), said(h))


func test_the_last_one_has_something_left() -> void:
	var h: GameHost = came()
	pays(h)
	to_day(h, 2009, 2, 25)
	rules(h).pay["months"] = [{"day": 1, "why": "", "lent": 0, "alone": false}, {"day": 2, "why": "", "lent": 0, "alone": false}]
	rules(h).envelope["monthly"] = 2000
	to_day(h, 2009, 3, 25)
	check(said(h).contains("more went out than came in"), said(h))
	check(not OwnPay.is_done(sim(h).firm), "so it was not the last")
	rules(h).envelope["monthly"] = 9500
	letter(h)
	answers(h, "no")
	to_day(h, 2009, 4, 25)
	check(said(h).contains("this time there was something left"), said(h))
	check(OwnPay.is_done(sim(h).firm), "now it was: %s" % [lines_of_month(h)])


func test_the_big_one_takes_hours_from_the_others() -> void:
	for first: String in ["homes", "shop"]:
		var h: GameHost = came(first)
		var f: Firm = sim(h).firm
		to_day(h, 2009, 2, 24)
		f.staff.months = 6
		var hours: Dictionary = SpringMoney.value("hours")
		equal(f.staff.sold(f), int(hours["to_sell"]) - int(hours[first]["first"]), "%s in the first month" % first)
		f.day += 40
		equal(f.staff.sold(f), int(hours["to_sell"]) - int(hours[first]["then"]), "%s after that" % first)


func test_everybody_big_pays_once_a_month() -> void:
	for first: String in ["homes", "shop"]:
		var h: GameHost = came(first)
		var type: String = "homes_paid" if first == "homes" else "shop_month_paid"
		var months: int = 0
		letter(h)
		answers(h, "price")
		for _day: int in 60:
			last = sim(h).end_day(sim(h).firm.day + 1)
			if GameDate.of(sim(h).firm.day)["day"] == 25:
				months += 1
				equal(brought(type).size(), 1, "%s pays once" % first)
				equal(brought("other_paid").size(), 1, "and so does the other")
			else:
				equal(brought(type).size() + brought("other_paid").size(), 0, "and never between")
		equal(months, 2, "two months")


func test_what_no_save_can_hold() -> void:
	var h: GameHost = came()
	pays(h)
	to_day(h, 2009, 2, 25)
	var good: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	check(host().load_save(good.duplicate(true)), "as it is it loads")
	for bad: Array in [["answer", "maybe"], ["bought", 7], ["months", [{"day": 1}]], ["third", -4], ["months", 3]]:
		var data: Dictionary = good.duplicate(true)
		data["firm"]["spring"]["pay"][bad[0]] = bad[1]
		check(not host().load_save(data), "%s as %s" % [bad[0], bad[1]])


func test_nothing_of_it_when_it_is_closed() -> void:
	SpringJob.forced = 0
	var h: GameHost = host()
	check(not (h.to_save()["firm"].get("spring", {}) as Dictionary).has("pay") and not (h.get_state()["firm"].get("spring", {}) as Dictionary).has("pay"), "neither in the save nor in the state")
	refused(h.submit(SetOwnPayCommand.new(true)), "OWN_PAY_NOBODY", "and it cannot be asked for")
