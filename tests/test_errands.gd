extends "res://tests/case_errands.gd"
## The day with three papers and room for two: every order of them, by telephone and by car, and what waiting leads to.


func test_three_papers() -> void:
	var h: GameHost = begun()
	equal([e(h)["room"], e(h)["left"]], [4, 4], "room for two")
	equal((e(h)["papers"] as Array).map(func(one: Dictionary) -> String: return str(one["id"])), ["clinic", "mill", "tomas"], "three papers")
	equal((e(h)["papers"] as Array).map(func(one: Dictionary) -> int: return int(one["hook"])), [1, 2, 3], "on three hooks")
	for one: Dictionary in e(h)["papers"]:
		check(str(one["if_it_waits"]) != "" and not str(one["if_it_waits"]).contains("{"), "it says what waiting leads to: " + str(one["if_it_waits"]))
		check(not Errands.works(h._sim, str(one["id"])), str(one["id"]) + " does not work")
	equal(now(h), "errands_read", "he says where they hang")
	go(h, "office")
	equal(now(h), "errands_pick", "and then it is the player's choice")
	reloaded(h)


## All orders, with the clinic by telephone or by car. The guide leads on in every one, and everything is done in the end.
func test_every_order() -> void:
	for order: Array in [["clinic", "mill", "tomas"], ["clinic", "tomas", "mill"], ["mill", "clinic", "tomas"], ["mill", "tomas", "clinic"], ["tomas", "clinic", "mill"], ["tomas", "mill", "clinic"]]:
		for by_phone: bool in [true, false]:
			var h: GameHost = begun()
			go(h, "office")
			var days: int = 0
			var label: String = "%s, %s" % [", ".join(PackedStringArray(order)), "by telephone" if by_phone else "by car"]
			for id: String in order:
				var needs: int = 1 if id == "tomas" or (id == "clinic" and by_phone) else 2
				while int(e(h)["left"]) < needs or (id == "clinic" and not by_phone and not bool(firm(h)["clinic"]["open_tonight"])):
					go(h, "garage")
					if int(e(h)["left"]) == 0:
						equal(now(h), "errands_full", label + ": the day is full")
					rest(h)
					days += 1
					if days > 9:
						check(false, label + ": it comes to an end")
						return
				if state_of(h, id) != "open":
					continue
				match id:
					"clinic":
						do_clinic(h, by_phone)
					"mill":
						do_mill(h)
					"tomas":
						do_tomas(h)
				equal(state_of(h, id), "done", "%s: %s" % [label, id])
				check(now(h) != "errand_" + id, label + ": and he goes on to something else")
			check(h._sim.firm.errands.small_papers().all(func(one: Dictionary) -> bool: return str(one["state"]) == "done"), label + ": all done")
			equal(days, 0 if by_phone else days, label + ": a telephone call makes room for the third")


func test_no_room_is_said_and_nothing_happens() -> void:
	var h: GameHost = begun()
	do_mill(h)
	do_clinic(h, false)
	equal(e(h)["left"], 0, "two customers, and the day is full")
	go(h, "office")
	refused(h.submit(RingErrandCommand.new("tomas", "number")), "DAY_FULL", "not even a telephone call")
	does(h, GoCommand.new("mill"))
	equal(e(h)["left"], 0, "back to where the player has been costs nothing")
	go(h, "garage")
	equal(now(h), "errands_full", "he says so")
	check(Guide.is_idle(now(h)), "and going home is what is left")


func test_waiting() -> void:
	var h: GameHost = begun()
	go(h, "office")
	go(h, "garage")
	var warned: int = -1
	while state_of(h, "mill") == "open":
		var reply: Dictionary = rest(h)
		equal(reply["days"], 1, "one day passes")
		if types(reply).has("errand_warned"):
			warned = int(firm(h)["day"])
	equal([warned >= 0, state_of(h, "mill")], [true, "lost"], "Rolf rang the day before, and then his nephew did it")
	check(warned < int(firm(h)["day"]), "the warning came first")
	check(OutWork.is_ok(h._sim.how_site("mill"), "orders"), "the orders get through")
	check(not (e(h)["owed"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == "mill"), "and nobody pays us for it")
	equal([state_of(h, "clinic"), state_of(h, "tomas")], ["open", "open"], "the other two still wait")
	equal((firm(h)["clinic"]["mails"] as Array).filter(func(mail: Dictionary) -> bool: return str(mail["id"]) == "birgitta_off").size(), 0, "Birgitta does not write about what is on the paper")


func test_a_restart_does_not_help() -> void:
	var h: GameHost = begun()
	go(h, "office")
	var reply: Dictionary = does(h, RingErrandCommand.new("clinic", "restart"))
	check(str(reply["text"]).contains("NO CONTACT"), "she has tried")
	equal([state_of(h, "clinic"), e(h)["left"]], ["open", 3], "half an errand for nothing")
	does(h, RingErrandCommand.new("clinic", "cable"))
	equal([state_of(h, "clinic"), e(h)["left"]], ["done", 3], "but there is another question, and it is the same evening's call")


func test_other_ways() -> void:
	# The office computer gets another number instead, and the saw house keeps what it was given.
	var h: GameHost = begun()
	go(h, "mill")
	does(h, SetPcAddressCommand.new("m_pc", "192.168.0.33", "255.255.255.0", "192.168.0.1", "198.51.100.53"))
	equal(state_of(h, "mill"), "done" if Errands.works(h._sim, "mill") else "open", "it is judged by what gets through")
	# Tomas, open to everybody: he said that only he may use it.
	go(h, "garage")
	does(h, RingErrandCommand.new("tomas", "number"))
	var rule: Dictionary = tomas_rule(h)
	rule["from"] = NetworkSim.ANY
	var made: Dictionary = does(h, AddRuleCommand.new("router5", rule))
	equal([state_of(h, "tomas"), e(h)["tomas"]["everybody"]], ["open", true], "everybody gets in, so it is not what he asked for")
	does(h, RemoveRuleCommand.new("router5", int(made["rule_id"])))
	rule["from"] = firm(h)["customers"]["tomas"]["home"]
	rule["port"] = 9999
	does(h, AddRuleCommand.new("router5", rule))
	equal(state_of(h, "tomas"), "open", "the wrong port")


func _said(h: GameHost, key: String) -> String:
	var line: String = SiteLines.step(h.get_state(), {}, now(h), key)
	check(line != "" and not line.contains("{"), "%s, %s: %s" % [now(h), key, line])
	return line


## The router has two addresses and the form asks for one of them. His program gets in through both, and that is said wherever the rule is.
func test_either_address_will_do() -> void:
	for at: int in [1, 2]:
		var h: GameHost = begun()
		go(h, "office")
		does(h, RingErrandCommand.new("tomas", "number"))
		go(h, "garage")
		equal(now(h), "errand_tomas", "the rule is next")
		var own: Array[String] = Guide.own_addresses(h.get_state())
		check(_said(h, "where").contains("Came in at") and _said(h, "ask").contains("ither"), "he says that both will do")
		var note: String = SiteLines.fill(str(OutWork.read_file("res://data/site_steps.json")["notes"]["errand_tomas"]), SiteLines.values(h.get_state(), {}, "errand_tomas"))
		check(note.contains(own[0]) and note.contains(own[1]), "and so does the yellow note: " + note)
		var rule: Dictionary = tomas_rule(h)
		rule["outside"] = at
		does(h, AddRuleCommand.new("router5", rule))
		equal(state_of(h, "tomas"), "done", "in at address %d" % at)
	var h: GameHost = begun()
	(h._sim._devices["router5"] as NetworkSim.SimDevice).extra_ip = -1
	h._sim._settle()
	equal(str(GuideErrands.values(h.get_state())["either_where"]), "", "with one address there is nothing to choose")


## Whatever was done last, somebody says that it works before anything else is talked about, and the way back is the one that is there.
func test_every_job_has_an_end() -> void:
	var h: GameHost = papers_done()
	check(now(h) != "errand_done_tomas", "the end is said where the work was")
	h = begun()
	go(h, "office")
	do_tomas(h)
	equal(now(h), "errands_left", "the others still hang there")
	check(_said(h, "say").contains("Tomas") and _said(h, "say").contains("works"), "Tomas first")
	do_mill(h)
	equal(now(h), "errand_done_here", "and at the sawmill")
	check(_said(h, "where").contains("car") and not _said(h, "where").contains("way out"), "there the way back is the car")
	# The last one of all. There is no time for three in one evening, so Tomas has given up waiting.
	h = begun()
	rest(h)
	while not bool(firm(h)["clinic"]["open_tonight"]):
		rest(h)
	(h._sim.firm.errands.paper("tomas") as Dictionary)["state"] = Errands.LOST
	do_mill(h)
	do_clinic(h, false)
	equal(now(h), "errand_done_last", "the last one, at the clinic")
	check(_said(h, "where").contains("way out"), "there it is the door")
	# On two evenings: the school has written, and hangs there too. Here the job still ends first, and then it is the school.
	h = begun()
	go(h, "office")
	do_tomas(h)
	go(h, "garage")
	# In the game Rolf's paper is gone by the time the school writes: his son-in-law does it after three working days, as the paper says, and the
	# school is shut in the summer. This is about the order when both hang there, so Zeb is left out and Rolf has only just rung.
	Zeb.forced = 0
	while not firm(h).has("school") or str(s(h)["stage"]) == "none" or not bool(firm(h)["clinic"]["open_tonight"]):
		(h._sim.firm.errands.paper("mill") as Dictionary).merge({"day": int(firm(h)["day"]), "warned": false}, true)
		rest(h)
	equal(str(h._sim.firm.errands.paper("mill")["state"]), Errands.OPEN, "Rolf's paper still hangs there")
	do_mill(h)
	equal(now(h), "errand_done_here", "with two more on the hooks")
	do_clinic(h, false)
	equal([now(h), GuideErrands.hanging(h.get_state())], ["errand_done_here", 1], "the school's paper is left on the hooks")
	check(_said(h, "say").contains("works"), "he says that it works")
	go(h, "garage")
	equal(now(h), "go_school", "and then the school")
	check(not _said(h, "say").contains("Tomas"), "that was another evening")
	Zeb.forced = -1
	# Tomas while the school waits: he has rung, and then the school.
	h = begun()
	do_mill(h)
	go(h, "garage")
	while not firm(h).has("school") or str(s(h)["stage"]) == "none":
		rest(h)
	go(h, "office")
	do_tomas(h)
	go(h, "garage")
	equal(now(h), "go_school", "she goes before the last paper")
	check(_said(h, "say").begins_with("Tomas has called") and _said(h, "say").contains("Fallåsskolan"), _said(h, "say"))
	# Tomas first, and then Birgitta by telephone the same evening.
	h = begun()
	go(h, "office")
	do_tomas(h)
	go(h, "office")
	do_clinic(h, true)
	go(h, "garage")
	reloaded(h)
	check(not _said(h, "say").contains("Tomas"), "nobody comes back to Tomas: " + _said(h, "say"))
	# Tomas last.
	h = begun()
	go(h, "office")
	do_clinic(h, true)
	do_mill(h)
	do_tomas(h)
	equal(now(h), "errand_done_tomas", "the last one, in the garage")
	check(_said(h, "say").contains("works") and Guide.is_idle(now(h)), "he says that it works, and the evening is over")
	rest(h)
	check(now(h) != "errand_done_tomas", "only that evening")


## What there is time for is one truth, and it counts the papers that are left.
func test_what_there_is_time_for() -> void:
	var h: GameHost = begun()
	go(h, "office")
	do_tomas(h)
	go(h, "office")
	equal([now(h), e(h)["left"]], ["errands_left", 3], "two papers, and room for three halves")
	check(_said(h, "ask").contains("Birgitta and Rolf are still waiting.") and _said(h, "ask").contains("one customer and make one phone call"), _said(h, "ask"))
	do_clinic(h, true)
	go(h, "office")
	equal([now(h), e(h)["left"]], ["errands_left", 2], "one paper, and room for a drive")
	for key: String in ["say", "ask"]:
		check(_said(h, key).contains("One paper hangs on the hooks, from Rolf, and there's time for him today."), _said(h, key))
	check(not _said(h, "task").to_lower().contains("pick a paper"), "with one left there is nothing to pick from")


## Whatever is left, and however much of the day, he says who waits, and every sentence is whole.
func test_who_is_left() -> void:
	for done: Array in [[], ["clinic"], ["mill"], ["tomas"], ["clinic", "mill"], ["clinic", "tomas"], ["mill", "tomas"]]:
		for used: int in 5:
			var h: GameHost = begun()
			go(h, "office")
			for one: Dictionary in h._sim.firm.errands.papers:
				if done.has(str(one["id"])):
					one["state"] = Errands.DONE
					one["done_day"] = int(firm(h)["day"]) - 1
			h._sim.firm.errands.used = used
			var state: Dictionary = h.get_state()
			for step_id: String in ["errands_left", "errands_full"]:
				for key: String in ["say", "ask", "where"]:
					var line: String = SiteLines.step(state, {}, step_id, key)
					check(not line.contains("{") and not line.contains("  ") and line.ends_with("."), "%s %s: %s" % [step_id, key, line])
			var ask: String = SiteLines.step(state, {}, "errands_left", "ask")
			for id: String in ["clinic", "mill", "tomas"]:
				equal(ask.contains({"clinic": "Birgitta", "mill": "Rolf", "tomas": "Tomas"}[id]), not done.has(id), "%s, %d used: %s" % [id, used, ask])
	var h: GameHost = begun()
	do_mill(h)
	go(h, "office")
	do_tomas(h)
	go(h, "office")
	equal(e(h)["left"], 1, "time for one call")
	check(_said(h, "say").contains("One paper hangs on the hooks, from Birgitta. There's time to call her today, but not to drive there."), _said(h, "say"))


## Whatever has been asked on the phone, there is something to say that ends it, and they answer. Rolf ends it himself.
func test_every_call_has_an_end() -> void:
	for id: String in Errands.file()["papers"]:
		var phone: Dictionary = Errands.info(id).get("phone", {})
		if phone.is_empty() or phone.has("first"):
			continue
		for line: String in phone["lines"]:
			var ends: Array = (phone.get("ends", []) as Array).filter(func(end: Dictionary) -> bool: return str(end["after"]) == line)
			equal(ends.size(), 1, "%s, %s: a goodbye" % [id, line])
			check(not ends.is_empty() and str(ends[0]["say"]) != "" and str(ends[0]["answer"]).contains("Bye"), "%s, %s: and an answer" % [id, line])


## The card machine is out and Birgitta has been asked to wait. When it works she says so, and there is nothing left to tell her.
func test_birgitta_knows_that_it_is_back() -> void:
	for asked: bool in [true, false]:
		var h: GameHost = begun()
		while not bool(firm(h)["clinic"]["open_tonight"]):
			rest(h)
		go(h, "clinic")
		var first: Dictionary = does(h, TalkCommand.new("birgitta"))
		equal(first["topic"], "card/first", "she tells what has happened")
		for line: String in PlaceTalk.lines(h.get_state(), "birgitta", str(first["topic"])):
			check(not line.contains(" still "), "nobody has heard of it yet: " + line)
		if asked:
			does(h, AskPauseCommand.new(true))
		does(h, ConnectCableCommand.new("k_card/eth0", h._sim.firm.errands.pulled[1]))
		equal([state_of(h, "clinic"), firm(h)["clinic"]["pause"]], ["done", false], "it is done, and she waits for nothing")
		equal(now(h), "errand_done_here", "and nobody has to be told")
		equal(firm(h)["clinic"]["notebook"][-1]["key"], "back", "it stands in her notebook")
		check(JSON.stringify(SiteMail.notebook(h.get_state())).contains("The card machine started working again"), "with what it was")
		equal(does(h, TalkCommand.new("birgitta"))["topic"], "card/after", "she has tried it")
		reloaded(h)


func test_the_money() -> void:
	var h: GameHost = papers_done()
	equal(e(h)["owed"], [{"id": "tomas", "amount": 150}, {"id": "mill", "amount": 450}], "the clinic pays by the month")
	while int(GameDate.of(int(firm(h)["day"]))["day"]) != 25:
		h._sim.end_day(int(firm(h)["day"]) + 1)
	equal(e(h)["owed"], [], "paid on the 25th")
	var book: Array = (firm(h)["book"] as Array).map(func(line: Dictionary) -> String: return str(line["text"]))
	check(book.has("Grönåsens Såg, the computer in the saw house"), "it is in the book")


func test_shut_there_is_nothing() -> void:
	var h: GameHost = firm_ready()
	Errands.forced = 0
	for turn: int in 8:
		rest(h)
	check(not firm(h).has("errands") and not h.to_save()["firm"].has("errands"), "nothing of it is anywhere")
	Errands.forced = 1


## A paper is left and the day is full: the calendar says that it is tomorrow, and whose paper it is, and gives nothing else away.
func test_a_paper_is_left_for_tomorrow() -> void:
	var h: GameHost = begun()
	go(h, "office")
	do_clinic(h, true)
	do_tomas(h)
	h._sim.firm.errands.used = h._sim.firm.errands.room()
	go(h, "office")
	go(h, "garage")
	equal(now(h), "errands_full", "there is no time for the last one")
	var home: Dictionary = firm(h)["rest"]
	var tomorrow: String = str(GameDate.of(int(firm(h)["day"]) + 1)["text"])
	equal([home["hooks"], home["known"]], [["Rolf Westin"], true], "Rolf's can be done tomorrow")
	var says: String = CalendarSheet._going_home(home, int(firm(h)["day"]))
	check(says.contains("Rolf Westin") and says.count("Rolf") == 1, "it says whose: " + says)
	equal(CalendarSheet.way_home(firm(h)), "Go home until " + tomorrow, "and the button says the day")
	# On the last evening it is his son-in-law who comes tomorrow.
	var one: Dictionary = h._sim.firm.errands.paper("mill")
	while Errands.lost_day(one) > h._sim.firm.day + 1:
		one["day"] = int(one["day"]) - 1
	go(h, "office")
	go(h, "garage")
	equal(firm(h)["rest"]["hooks"], [], "nobody says that there is time for it tomorrow")
	# With nothing on the hooks there is nothing of the kind.
	equal(firm(papers_done())["rest"]["hooks"], [], "nothing left, nothing said")


## Papers can hang. They are there again the next evening they can be done, and whoever leaves them then as well is not brought back to them evening
## after evening: the way home goes on to what comes next. A save in between remembers it, and one that is done brings the others back.
func test_the_same_papers_left_twice() -> void:
	var h := GameHost.new(7)
	check(h.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v10_papers.json")) as Dictionary)), "the three papers hang in November")
	var today: int = int(firm(h)["day"])
	check(str(firm(h)["rest"]["left"]) != "" and bool(firm(h)["rest"]["known"]), "they can be done tonight, and that is said: %s" % firm(h)["rest"])
	var leads_to: int = int(firm(h)["rest"]["day"])
	does(h, EndDayCommand.new())
	equal(int(firm(h)["day"]), leads_to, "the way home leads to the next evening for them")
	check(leads_to > today, "which is a later one")
	var again := GameHost.new(7)
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads")
	for one: GameHost in [h, again]:
		check(not str(firm(one)["rest"]["left"]).contains("papers"), "they were left the evening before, so home leads past them: %s" % firm(one)["rest"])
		check(str(firm(one)["rest"]["why"]) != "what is still on the hooks", "and they are not the reason any more: %s" % firm(one)["rest"])


## Agneta's mail is told of as one mail, and no longer once it has been read.
func test_her_mail_is_one_mail() -> void:
	var h: GameHost = asked_by_school()
	go(h, "garage")
	for key: String in ["say", "ask", "where", "where_seated"]:
		var line: String = SiteLines.step(h.get_state(), {}, "go_school", key)
		check(line.contains("Agneta"), key + " names her: " + line)
		equal(SiteLines.with_mail(h.get_state(), "go_school", key, line, "Agneta"), line, key + ": nothing is added about a second mail")
	for mail: Dictionary in s(h)["mails"]:
		does(h, NoteSeenCommand.new("mail_%s_%d" % [mail["id"], int(mail["day"])]))
	for key: String in ["ask", "where", "where_seated"]:
		check(not SiteLines.step(h.get_state(), {}, "go_school", key).contains("mail"), key + " is not about the mail any more")


## The clinic is not what he talks about on an evening that was about something else.
func test_nothing_left_to_do_after_the_papers() -> void:
	var h: GameHost = papers_done()
	var state: Dictionary = h.get_state()
	check(not SiteLines.step(state, {}, "quiet_garage", "say").contains("clinic"), SiteLines.step(state, {}, "quiet_garage", "say"))
	state["firm"]["zeb"] = {"calls": [{"id": "two", "day": int(state["firm"]["day"])}]}
	check(GuideZeb.has_helped_today(state), "Zeb has been somewhere today")
	state["firm"]["zeb"]["calls"][0]["day"] = int(state["firm"]["day"]) - 1
	check(not GuideZeb.has_helped_today(state), "that was yesterday")


## Somebody who is on the line can be asked one thing more, also when it was the last half hour that was used to ring.
func test_one_call_is_one_call() -> void:
	var h: GameHost = begun()
	do_mill(h)
	go(h, "office")
	h._sim.firm.errands.used = h._sim.firm.errands.room() - 1
	for line: String in Errands.phone_lines(h._sim, "clinic"):
		if Errands.phone_lines(h._sim, "clinic").has(line):
			does(h, RingErrandCommand.new("clinic", line))
	equal(e(h)["left"], 0, "one half, and no more")
	h = reloaded(h)
	refused(h.submit(RingErrandCommand.new("tomas", "number")), "DAY_FULL", "somebody else is another call")
	does(h, EndDayCommand.new())
	equal(h._sim.firm.errands.called, [], "tomorrow it is a new call")
