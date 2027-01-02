extends "res://tests/case_april.gd"
## What was promised on the telephone is named, told and paid, and the page of a month never says something else than the account does.


func _quiet(h: GameHost, key: String = "say") -> String:
	return SiteLines.step(h.get_state(), _read("isp"), "quiet_garage" if str(h.get_state()["place"]["at"]) == "garage" else "quiet_office", key)


static func _read(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file)) as Dictionary


func _card(h: GameHost, events: Array) -> String:
	return "\n".join(DayCard.lines(h.get_state(), {"ok": true, "days": 2, "events": events}, _read("days"), _read("letters")))


func _is_filled(text: String, label: String) -> void:
	check(text.strip_edges() != "" and not text.contains("{") and not text.contains("}"), "%s: %s" % [label, text])


## Who goes is said with the price, when they begin that same evening, and how it goes on the evenings until it is done.
func test_the_second_big_job_is_told() -> void:
	for first: String in ["homes", "shop"]:
		for hired: String in ["malin", "nobody"]:
			for line: String in ["price", "first"]:
				var h: GameHost = came(first, hired)
				var label: String = "%s, %s, %s" % [first, hired, line]
				letter(h)
				var who: String = str(rules(h).other["who"])
				reads(h)
				figures(h, RIGHT[who][0], RIGHT[who][1])
				calls_up(h, who)
				var say: String = str(its(h)["say"][who][line])
				_is_filled(say, label)
				check(say.contains("Malin can do it" if hired == "malin" else "I'll do it myself"), label + ": who goes: " + say)
				var answer: String = calls_up(h, who, line)
				go(h, "garage")
				var begins: String = str(GameDate.of(OtherOne.begin_day(sim(h).firm))["text"])
				check(answer.contains(begins), "%s: %s is the day they said: %s" % [label, begins, answer])
				check(_quiet(h).contains(begins), label + ": and Jocke says it the same evening: " + _quiet(h))
				var done: String = str(GameDate.of(OtherOne.done_day(sim(h).firm))["text"])
				var heard: Array = [GuideSpring.meanwhile(h.get_state())]
				while sim(h).firm.day < OtherOne.done_day(sim(h).firm) - 1:
					last = sim(h).end_day(sim(h).firm.day + 1)
					_is_filled(_quiet(h), label)
					var now: String = GuideSpring.meanwhile(h.get_state())
					check(now == "" or now.contains(done), "%s, %s: when it is done: %s" % [label, firm(h)["date"]["text"], now])
					check(now == "" or hired == "nobody" and heard[-1] == "" or not heard.has(now), "%s, %s: not the same twice: %s" % [label, firm(h)["date"]["text"], now])
					heard.append(now)
				check(heard.filter(func(line: String) -> bool: return line != "").size() >= 2, "%s: that evening, and how it goes" % label)
				last = sim(h).end_day(sim(h).firm.day + 1)
				equal(GuideSpring.meanwhile(h.get_state()), "", label + ": and then there is nothing more to tell")


## Everybody who can be hired has something to say from each of the two places.
func test_everybody_calls_from_there() -> void:
	for who: String in Staff.PEOPLE:
		for words: Dictionary in [OtherOne.words("meanwhile")["said"]["krakvilan"], OtherOne.words("meanwhile")["said"]["lindvreten"], OtherOne.words("meanwhile")["said"]["shop"], ThirdMonth.words("calls")["gittan"]["done"], ThirdMonth.words("calls")["birgitta"]["done"], ThirdMonth.words("calls")["micke"]["done"]]:
			_is_filled(str(words.get(who, "")), who)
			check(str(words.get(who, "")).contains(str(Staff.info(who)["called"])), "%s is named: %s" % [who, words.get(who, "")])


func test_what_is_paid_once_has_a_card_and_is_on_the_page() -> void:
	for first: String in ["homes", "shop"]:
		var h: GameHost = came(first)
		pays(h)
		letter(h)
		answers(h, "price")
		to_day(h, 2009, 4, 25)
		var kr: int = int(rules(h).other["once"])
		var event: Dictionary = brought("other_once")[0]
		equal(event["amount"], kr, first + ": the event")
		check(_card(h, [event]).contains(PaperTheme.kr(kr)), first + ": the card: " + _card(h, [event]))
		equal(MonthSheet.paid_once((firm(h)["months"] as Array)[-1]), kr, first + ": and the page of the month")


## The same for what the first of them pays once.
func test_the_first_one_is_on_the_page_too() -> void:
	for first: String in ["homes", "shop"]:
		var h: GameHost = came(first)
		to_day(h, 2009, 3, 24)
		var once: int = (firm(h)["months"] as Array).reduce(func(sum: int, month: Dictionary) -> int: return sum + MonthSheet.paid_once(month), 0)
		check(once >= (int(rules(h).envelope["once"]) if first == "homes" else int(SpringJob.value("shop")["once"])), "%s: %d" % [first, once])


func test_what_is_left_of_a_month() -> void:
	var month: Dictionary = {"in": 100, "out": 130, "lines": [{"kind": Firm.IN, "amount": 100}, {"kind": Firm.OUT, "amount": -130}, {"kind": Firm.ONCE, "amount": 50}, {"kind": Firm.ONCE, "amount": -15}, {"kind": Firm.JOCKE, "amount": 900}]}
	equal(OwnPay.left_of(month), 5, "a job that is paid once counts, less what was bought, and what Jocke lent does not")
	(month["lines"] as Array).remove_at(2)
	equal(OwnPay.left_of(month), -30, "what was bought is not taken from what comes every month")


## Whoever takes both big ones has paid a salary for the move in April, and was paid once for it: that is the last of the three months.
func test_april_ends_it_for_whoever_takes_both() -> void:
	var h: GameHost = came("homes", "malin")
	pays(h)
	letter(h)
	answers(h, "price")
	to_day(h, 2009, 4, 24)
	sim(h).firm._pay(4000, "A dear month", Firm.OUT)
	goes_on(h, func() -> bool: return ThirdMonth.is_today(sim(h).firm) or sim(h).firm.day > GameDate.day_of(2009, 5, 1))
	equal(firm(h)["date"]["text"], "Saturday 25 April", "the day it ends")
	var page: Dictionary = (firm(h)["months"] as Array)[-1]
	check(int(page["in"]) < int(page["out"]), "what comes every month is not enough by itself: %d and %d" % [page["in"], page["out"]])


## Whoever said yes to a few hours hears that it was done, and has the money then.
func test_a_few_hours_are_done_and_paid() -> void:
	for hired: String in ["malin", "nobody"]:
		for answer: String in ["work_yes", "work_no"]:
			var h: GameHost = came("homes", hired, 1500)
			letter(h)
			answers(h, "no")
			goes_on(h, func() -> bool: return not ThirdMonth.open_call(sim(h).firm).is_empty())
			var who: String = str(ThirdMonth.open_call(sim(h).firm)["who"])
			ThirdMonth.hear(sim(h).firm, who, "")
			ThirdMonth.hear(sim(h).firm, who, answer)
			same(reloaded(h).get_state(), h.get_state(), "promised")
			var told: Array = []
			var money: int = 0
			for _day: int in 10:
				var before: int = sim(h).firm.money
				last = sim(h).end_day(sim(h).firm.day + 1)
				if not brought("work_done").is_empty():
					told.append_array(brought("work_done"))
					money = sim(h).firm.money - before
			if answer == "work_no":
				equal(told, [], hired + ": nobody goes")
				continue
			equal(told.size(), 1, "%s: once" % hired)
			equal([int(told[0]["amount"]), money], [ThirdMonth._pay_of(who), ThirdMonth._pay_of(who)], hired + ": and the money is there the same day")
			check(not bool(told[0].get("needs_player", false)), "it brings nobody in")
			_is_filled(_card(h, [told[0]]), hired)
			check(_card(h, [told[0]]).contains("Malin" if hired == "malin" else "You've"), "by whoever went: " + _card(h, [told[0]]))


## The first payday has an answer: whether there is money for it.
func test_the_first_payday_is_answered() -> void:
	var h: GameHost = came()
	var state: Dictionary = h.get_state()
	var day: int = int(state["firm"]["day"])
	for sums: Array in [[9000, 1000, "can afford it."], [7000, 6500, "not by much"], [6000, 6500, "not every month"]]:
		state["firm"]["months"] = [{"day": day, "month": "January", "in": sums[0], "out": sums[1], "lines": []}]
		for is_first: bool in [true, false]:
			var said: String = FriendLines.new(state, _read("friend"), _read("isp"), _read("letters")).after_days({"ok": true, "days": 1, "events": [{"type": "salary", "day": day, "amount": 2800, "who": "malin", "first": is_first}, {"type": "month_closed", "day": day}]}, false)
			equal(said.contains(str(sums[2])) and said.contains("Malin has been paid"), is_first, said)
			check(not said.contains("{"), said)


func test_the_visit_comes_before_the_payday() -> void:
	var h: GameHost = on("before")
	var ask: String = SiteLines.step(h.get_state(), _read("isp"), "wait_salary", "ask")
	check(ask.contains(str(its(h)["dates"]["visit"])) and ask.contains("Sippbacken") and ask.contains("Malin"), ask)


func test_what_a_paper_says_is_lost_is_what_it_pays() -> void:
	var papers: Dictionary = _read("errands")["papers"]
	for id: String in ["mill", "ingegerd"]:
		check(str(papers[id]["if_it_waits"]).contains("{pay} kr") and int(papers[id]["pay"]) > 0, id + ": it says how much")
