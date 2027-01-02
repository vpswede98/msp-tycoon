extends "res://tests/case_april.gd"
## The last 25th: every way through the spring comes to it, Barbro is helped, sent away or missed, and after her the story says that it goes no further.

const LATEST := "2009-07-25"
const MOST_EMPTY := 2


func _third(h: GameHost) -> Dictionary:
	return rules(h).third


func _step(h: GameHost) -> String:
	return Guide.step(h.get_state())


func until_barbro(h: GameHost) -> void:
	goes_on(h, func() -> bool:
		if not ThirdMonth.open_call(sim(h).firm).is_empty():
			ThirdMonth.hear(sim(h).firm, str(ThirdMonth.open_call(sim(h).firm)["who"]), "work_yes")
		return ThirdMonth.is_today(sim(h).firm))


func says(h: GameHost, line: String = "") -> Dictionary:
	return does(h, TalkCommand.new("barbro", line))


## Days without anything of this spring, in months: from the letter to the day it is over.
func _ends(h: GameHost, label: String) -> void:
	var latest: PackedStringArray = LATEST.split("-")
	check(ThirdMonth.is_over(sim(h).firm) or ThirdMonth.is_today(sim(h).firm), label + ": it comes to its end")
	check(sim(h).firm.day <= GameDate.day_of(int(latest[0]), int(latest[1]), int(latest[2])), "%s: not later than in July: %s" % [label, firm(h)["date"]["text"]])


func test_every_way_ends() -> void:
	for way: Array in [["homes", "malin", 28000, true, "no"], ["homes", "nobody", 1500, true, "price"], ["shop", "malin", 28000, true, "price"], ["shop", "malin", 1500, true, "no"],
			["shop", "nobody", 0, false, "first"], ["", "nobody", 1500, true, "no"], ["", "malin", 1500, true, "price"], ["homes", "malin", 28000, false, "no"]]:
		var h: GameHost = came(way[0], way[1], way[2])
		var label: String = str(way)
		if way[0] != "":
			pays(h, way[3])
		letter(h)
		answers(h, way[4])
		if way[0] == "" and way[4] != "no":
			pays(h, way[3])
		var empty: int = 0
		var most: int = 0
		var was: int = 0
		goes_on(h, func() -> bool:
			var calls: Array = _third(h).get("calls", [])
			if not brought("month").is_empty() or GameDate.of(sim(h).firm.day)["day"] == 25:
				empty = empty + 1 if calls.size() == was else 0
				was = calls.size()
				most = maxi(most, empty)
			return ThirdMonth.is_today(sim(h).firm))
		_ends(h, label)
		check(most <= MOST_EMPTY, "%s: %d empty months" % [label, most])
		check(sim(h).firm.loan <= 40000, "%s: owed %d" % [label, sim(h).firm.loan])


func _reads_the_page(h: GameHost) -> void:
	does(h, NoteSeenCommand.new(OwnPay.page_key(int((firm(h)["months"] as Array)[-1]["day"]))))


func test_whoever_calls_does_it_when_the_page_is_read() -> void:
	var h: GameHost = came("homes", "malin", 1500)
	pays(h)
	letter(h)
	answers(h, "no")
	var who: Array = []
	goes_on(h, func() -> bool:
		if not ThirdMonth.open_call(sim(h).firm).is_empty():
			who.append(str(ThirdMonth.open_call(sim(h).firm)["who"]))
			equal(int(GameDate.of(sim(h).firm.day)["day"]), 25, "%s calls on the 25th" % who[-1])
			ThirdMonth.hear(sim(h).firm, who[-1], "work_yes")
		return ThirdMonth.is_today(sim(h).firm))
	check(not who.is_empty(), "it takes longer from so little")
	equal(who, ["gittan", "birgitta", "micke"].slice(0, who.size()), "one a month, and never the same")


## The way home from 1 April on: every day it leads to has something in it.
func test_nobody_comes_in_for_nothing() -> void:
	for way: Array in [["homes", "malin", 28000, "price"], ["shop", "malin", 1500, "no"], ["homes", "nobody", 1500, "first"]]:
		var h: GameHost = came(way[0], way[1], way[2])
		pays(h)
		letter(h)
		answers(h, way[3])
		_reads_the_page(h)
		for _time: int in 30:
			if ThirdMonth.is_today(sim(h).firm):
				break
			var brings: Array = does(h, EndDayCommand.new())["events"]
			var state: Dictionary = h.get_state()
			check(OwnPay.is_page_new(state) or not ThirdMonth.open_call(sim(h).firm).is_empty() or ThirdMonth.is_today(sim(h).firm) or GuideBill.step(state) != "" or not Guide.is_idle(Guide.step(state)),
					"%s: %s has nothing in it: %s" % [way, firm(h)["date"]["text"], brings.map(func(event: Dictionary) -> String: return str(event["type"]))])
			check(not brings.any(func(event: Dictionary) -> bool: return str(event["type"]) == "other_done" and bool(event.get("needs_player", false))), "that it is done brings nobody in")
			if not ThirdMonth.open_call(sim(h).firm).is_empty():
				ThirdMonth.hear(sim(h).firm, str(ThirdMonth.open_call(sim(h).firm)["who"]), "work_no")
			if OwnPay.is_page_new(state):
				_reads_the_page(h)
		check(ThirdMonth.is_today(sim(h).firm), "%s: it comes to its end" % [way])


## The same for somebody who never picks up the telephone and answers no letter: whoever gives up on him does it without an evening of its own.
func test_whoever_gives_up_brings_nobody_in() -> void:
	# From January on only until it is over: what comes after that is the last two.
	for way: Array in [["letters", "malin"], ["note", "malin"], ["chairs", "malin"], ["shop", "malin"], ["over", "malin"], ["over", "nobody"]]:
		var from: String = way[0]
		var who: String = way[1]
		var h: GameHost = on(from, who)
		go(h, "garage")
		for _time: int in 120:
			if ThirdMonth.is_today(sim(h).firm) or sim(h).firm.day > GameDate.day_of(2009, 7, 25) or (from != "over" and rules(h).stage == SpringJob.OVER):
				break
			var before: String = "%s, %s" % [firm(h)["date"]["text"], Guide.step(h.get_state())]
			var brings: Array = does(h, EndDayCommand.new())["events"]
			var state: Dictionary = h.get_state()
			if OwnPay.is_page_new(state):
				_reads_the_page(h)
			check(OwnPay.is_page_new(state) or not Guide.is_idle(Guide.step(state)) or brings.any(func(event: Dictionary) -> bool: return event.get("needs_player", false) or str(event["type"]) in EndDayCommand.NEEDS_PLAYER),
					"from %s, %s: %s has nothing in it, after %s: %s" % [from, who, firm(h)["date"]["text"], before, brings.map(func(event: Dictionary) -> String: return str(event["type"]))])
			if sim(h).place != NetworkSim.GARAGE:
				go(h, "garage")


func test_the_third_month_is_in_april_when_all_goes_well() -> void:
	var h: GameHost = came()
	pays(h)
	letter(h)
	answers(h, "no")
	until_barbro(h)
	equal(firm(h)["date"]["text"], "Saturday 25 April", "the day")
	check(said(h).contains("the third month"), "and the page says so: " + said(h))


func test_barbro_and_the_cable() -> void:
	var h: GameHost = came()
	pays(h)
	letter(h)
	answers(h, "no")
	until_barbro(h)
	go(h, "garage")
	equal(_step(h), "last_page", "the page first")
	_reads_the_page(h)
	equal(_step(h), "last_door", "she is at the office")
	go(h, "office")
	equal(_step(h), "last_here", "talk to her")
	check(str(says(h)["topic"]).begins_with("last_"), "she says what is wrong")
	same(reloaded(h).get_state(), h.get_state(), "before the computer is on the counter")
	says(h, "last_yes")
	equal(_step(h), "last_cable", "another cable")
	equal(says(h)["topic"], "last_no_cable", "she wonders")
	var port: String = str((Guide.free_ports(h.get_state(), OutWork.OFFICE_ROUTER, NetworkSim.WAN) as Array)[0])
	does(h, ConnectCableCommand.new("b_pc/eth0", port))
	equal([_third(h)["worked"], _step(h)], [true, "last_pull"], "it works at once")
	same(reloaded(h).get_state(), h.get_state(), "with the cable in")
	equal(says(h)["topic"], "last_works", "she sees it")
	does(h, DisconnectCableCommand.new(sim(h).port_at("b_pc/eth0").cable_id))
	equal(_step(h), "last_give", "and she can have the cable")
	says(h)
	var money: int = sim(h).firm.money
	says(h, "last_twenty")
	equal(sim(h).firm.money - money, 20, "two tens")
	check(ThirdMonth.is_over(sim(h).firm), "she goes home")
	check(not sim(h).dev("b_pc").present, "with her computer")
	check(not WalkIn.is_there(h.get_state()), "nobody stands there")
	same(reloaded(h).get_state(), h.get_state(), "and after her")


func _line(h: GameHost, key: String = "say") -> String:
	var line: String = SiteLines.step(h.get_state(), {}, _step(h), key)
	check(line != "" and not line.contains("{") and not line.contains("  "), "%s %s is whole: %s" % [_step(h), key, line])
	return line


func _never_met(h: GameHost) -> void:
	sim(h).firm.clinic.heard = sim(h).firm.clinic.heard.filter(func(one: String) -> bool: return not one.begins_with("barbro/"))


## Jocke has promised to stop calling it a hobby. When the third month has been read he keeps it, on the way to her, once and never when it is not so.
func test_jocke_keeps_his_word() -> void:
	for way: Array in [["homes", "malin", 28000, true, "Three months."], ["homes", "malin", 28000, false, "It isn't three months yet"], ["", "nobody", 1500, true, "We didn't get anybody big"]]:
		var h: GameHost = came(way[0], way[1], way[2])
		var label: String = str(way)
		if way[0] != "":
			pays(h, way[3])
		letter(h)
		answers(h, "no")
		_never_met(h)
		until_barbro(h)
		go(h, "garage")
		equal(int(GameDate.of(sim(h).firm.day)["day"]), 25, label + ": on the day of the page, and on no day of its own")
		if way[0] != "":
			equal(_step(h), "last_page", label + ": the page is read first")
			check(not _line(h).contains("something else to call it"), label + ": and he does not tell what stands on it")
			_reads_the_page(h)
		equal(_step(h), "last_door", label + ": then to the office")
		for one: String in ["Three months.", "It isn't three months yet", "We didn't get anybody big"]:
			equal(_line(h).contains(one), one == way[4], "%s: %s" % [label, _line(h)])
		check(_line(h).contains("Gittan called. A lady with a shopping trolley"), label + ": and who is waiting: " + _line(h))
		go(h, "office")
		says(h)
		says(h, "last_later")
		until_barbro(h)
		go(h, "garage")
		check(_line(h).begins_with("Gittan called."), label + ": a week later he has said it: " + _line(h))


## Once she has said her name he uses it, whether that was in May or a moment ago.
func test_she_has_a_name() -> void:
	for has_met: bool in [false, true]:
		var h: GameHost = came()
		pays(h)
		letter(h)
		answers(h, "no")
		_never_met(h)
		if has_met:
			sim(h).firm.clinic.heard.append("barbro/first")
		until_barbro(h)
		equal(brought("last_visit").size(), 1 if has_met else 0, "Gittan knows who it is when we do")
		go(h, "garage")
		_reads_the_page(h)
		equal(_line(h).contains("Barbro"), has_met, "at the door: " + _line(h))
		go(h, "office")
		for key: String in ["say", "ask", "task", "where"]:
			equal([_line(h, key).contains("lady"), _line(h, key).contains("Barbro")], [not has_met and key != "say", has_met], "%s: %s" % [key, _line(h, key)])
		says(h)
		check(_line(h, "ask").contains("Barbro"), "she has said her name: " + _line(h, "ask"))
		says(h, "last_later")
		check(str(ThirdMonth.waiting(sim(h).firm)[0]["text"]).contains("Barbro"), "in the calendar too")
		until_barbro(h)
		equal([brought("last_visit_back").size(), brought("last_visit_again").size()], [1, 0], "and when she comes again")


## Nobody met her: she is still the lady with the trolley, in the calendar as well.
func test_nobody_has_met_her() -> void:
	var h: GameHost = came()
	pays(h)
	letter(h)
	answers(h, "no")
	_never_met(h)
	until_barbro(h)
	last = sim(h).end_day(sim(h).firm.day + 1)
	check(not str(ThirdMonth.waiting(sim(h).firm)[0]["text"]).contains("Barbro"), "nobody knows her name: " + str(ThirdMonth.waiting(sim(h).firm)[0]["text"]))
	until_barbro(h)
	equal([brought("last_visit_back").size(), brought("last_visit_again").size()], [0, 1], "a lady, again")


## The card about the day says who is calling. Jocke says something else.
func test_the_card_and_jocke_do_not_say_the_same() -> void:
	var h: GameHost = came("homes", "malin", 1500)
	pays(h)
	letter(h)
	answers(h, "no")
	goes_on(h, func() -> bool: return not ThirdMonth.open_call(sim(h).firm).is_empty())
	go(h, "garage")
	equal(_step(h), "work_call", "somebody calls")
	var who: String = str((ThirdMonth.words("calls") as Dictionary)[ThirdMonth.open_call(sim(h).firm)["who"]]["name"])
	equal(str(brought("spring_work_call")[0]["for"]), who, "the card names them")
	check(not _line(h).contains(who) and not _line(h).contains("ringing"), "and he does not: " + _line(h))
	check(_line(h, "task").contains(who), "whoever has forgotten can read it: " + _line(h, "task"))


func test_the_story_says_where_it_ends() -> void:
	var h: GameHost = came()
	pays(h)
	letter(h)
	answers(h, "no")
	until_barbro(h)
	check(not sim(h).firm.is_story_over(), "not while she stands there")
	go(h, "office")
	says(h)
	says(h, "last_yes")
	does(h, ConnectCableCommand.new("b_pc/eth0", str((Guide.free_ports(h.get_state(), OutWork.OFFICE_ROUTER, NetworkSim.WAN) as Array)[0])))
	does(h, DisconnectCableCommand.new(sim(h).port_at("b_pc/eth0").cable_id))
	says(h, "last_nothing")
	var left: Array = sim(h).firm._waiting().map(func(event: Dictionary) -> String: return str(event["text"]))
	equal(left, [], "nothing is on its way")
	check(sim(h).firm.is_story_over(), "and that evening says that the story goes no further")


func test_she_can_be_sent_home() -> void:
	var h: GameHost = came()
	pays(h)
	letter(h)
	answers(h, "no")
	until_barbro(h)
	var visits: int = 0
	for _time: int in 5:
		if ThirdMonth.is_over(sim(h).firm):
			break
		until_barbro(h)
		visits += 1
		go(h, "office")
		says(h)
		says(h, "last_later")
	equal([visits, ThirdMonth.is_over(sim(h).firm)], [3, true], "she comes three times, and that is all")


func test_nobody_goes_there() -> void:
	var h: GameHost = came("shop", "nobody")
	pays(h)
	letter(h)
	answers(h, "no")
	until_barbro(h)
	go(h, "office")
	says(h)
	says(h, "last_yes")
	goes_on(h, func() -> bool: return ThirdMonth.is_over(sim(h).firm), 40)
	check(not sim(h).dev("b_pc").present, "her computer went home with her")


func test_a_cable_that_does_not_work_here_goes_home_with_her() -> void:
	var h: GameHost = came()
	pays(h)
	letter(h)
	answers(h, "no")
	until_barbro(h)
	go(h, "office")
	says(h)
	says(h, "last_yes")
	does(h, ConnectCableCommand.new("b_pc/eth0", OutWork.OFFICE_ROUTER + "/lan1") if sim(h).port_at(OutWork.OFFICE_ROUTER + "/lan1").cable_id < 0 else ConnectCableCommand.new("b_pc/eth0", str((Guide.free_ports(h.get_state(), OutWork.OFFICE_ROUTER, NetworkSim.WAN) as Array)[0])))
	_third(h)["worked"] = false
	var state: Dictionary = h.get_state()
	state["firm"]["spring"]["third"]["worked"] = false
	equal(ThirdMonth.step(state, true), "last_no", "it is said what to look at")
	equal(ThirdMonth.says(state), ["last_try"] as Array[String], "and she can try it at home")


func test_what_no_save_can_hold() -> void:
	var h: GameHost = came("", "nobody")
	letter(h)
	answers(h, "no")
	until_barbro(h)
	var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	check(host().load_save(data.duplicate(true)), "as it is it loads")
	for bad: Array in [["stage", "dancing"], ["tries", -1], ["calls", [{"who": "bank", "day": 1, "heard": true, "answer": "", "paid": false}]], ["worked", "yes"]]:
		var wrong: Dictionary = data.duplicate(true)
		wrong["firm"]["spring"]["third"][bad[0]] = bad[1]
		check(not host().load_save(wrong), "%s as %s" % [bad[0], bad[1]])
