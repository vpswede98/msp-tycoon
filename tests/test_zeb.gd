extends "res://tests/case_zeb.gd"
## How Zeb comes to work for the firm, what it costs and brings, and that nothing of it is there while it is switched off.


func test_nothing_of_it_while_it_is_off() -> void:
	var h: GameHost = zeb_ready()
	Zeb.forced = 0
	for turn: int in 40:
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	check(not firm(h).has("zeb"), "nothing in the state")
	check(not (h.to_save()["firm"] as Dictionary).has("zeb"), "nothing in the save")
	check(not Zeb.is_open(), "he is off")
	Zeb.forced = -1


func test_he_writes_after_the_sawmill() -> void:
	var h: GameHost = zeb_ready()
	var sent: int = int(mill(h)["sent_on"])
	until(h, func() -> bool: return not z(h).is_empty())
	check(h._sim.firm.day - sent <= 21, "no empty month: %d days" % (h._sim.firm.day - sent))
	equal(now(h), "zeb_asks", "the step")
	equal((z(h)["offers"] as Array).map(func(offer: Dictionary) -> String: return offer["id"]), ["both", "pay", "free", "not_now"], "four answers")
	for offer: Dictionary in z(h)["offers"]:
		check(not str(offer["month"]).contains("{") and not str(offer["month"]).contains(".0"), "the sums are filled in: " + str(offer["month"]))
		if str(offer["id"]) != "not_now":
			check(str(offer["month"]).contains("%d hours" % Zeb.own_hours(offer["id"])), "the hours stand beside the sum: " + str(offer["month"]))


## The player does one of the three papers by hand. The other two hang there, and hold nobody up.
func test_one_paper_by_hand_and_then_he_writes() -> void:
	for id: String in ["clinic", "mill", "tomas"]:
		var h: GameHost = _papers()
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
		check(not firm(h).has("zeb"), id + ": not before one is done")
		go(h, "office")
		call("do_" + id, h) if id != "clinic" else do_clinic(h, true)
		equal(state_of(h, id), Errands.DONE, id + " is done")
		var day: int = h._sim.firm.day
		go(h, "garage")
		until(h, func() -> bool: return firm(h).has("zeb"))
		check(h._sim.firm.day - day <= 3, "%s: %d days, with a weekend" % [id, h._sim.firm.day - day])
		equal((h._sim.firm.errands.open_papers() as Array).size(), 2, id + ": two are left")
		equal(now(h), "zeb_asks", id + ": he goes before the papers")
		does(h, SettleZebCommand.new("not_now"))
		check(now(h).begins_with("errand"), id + ": and then there are the papers: " + now(h))


func test_nobody_does_a_paper() -> void:
	var h: GameHost = _papers()
	var day: int = h._sim.firm.day
	until(h, func() -> bool: return firm(h).has("zeb"))
	check(h._sim.firm.day - day <= 14, "he writes all the same: %d days" % (h._sim.firm.day - day))
	does(h, SettleZebCommand.new("both"))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	equal(now(h), "zeb_rings", "the phone goes before the papers")


func _papers() -> GameHost:
	var h: GameHost = zeb_ready(true)
	until(h, func() -> bool: return firm(h).has("errands"))
	return h


func test_the_mail_knows_the_time_of_the_year() -> void:
	for pair: Array in [["2008-04-20", "before"], ["2008-06-10", "summer"], ["2008-08-18", "summer"], ["2008-08-19", "term"], ["2008-12-01", "term"], ["2009-02-01", "term"]]:
		for day: int in 420:
			var date: Dictionary = GameDate.of(day)
			if "%04d-%02d-%02d" % [date["year"], date["month"], date["day"]] == pair[0]:
				equal(Zeb.season(day), pair[1], pair[0])


## What was agreed is agreed. There is no button under what he says to it, and none later either.
func test_an_answer_is_given_once() -> void:
	for deal: String in ["both", "pay", "free"]:
		var h: GameHost = written()
		check(_buttons(h) == 1, "his mail can be answered")
		does(h, SettleZebCommand.new(deal))
		for turn: int in 3:
			equal(_buttons(h), 0, deal + ": nothing to answer")
			for other: String in ["both", "pay", "free", "not_now"]:
				refused(h.submit(SettleZebCommand.new(other)), "NOT_NOW", "%s, then %s" % [deal, other], "deal")
			does(h, EndDayCommand.new(h._sim.firm.day + 1))
		equal(z(h)["deal"], deal, "and it stands")


func _buttons(h: GameHost) -> int:
	var actions: Array = []
	for mail: Dictionary in SiteMail._zeb_mails(h.get_state()):
		actions.append_array(mail.get("actions", []) as Array)
	return actions.filter(func(one: Dictionary) -> bool: return one["id"] == "zeb_answer").size()


## A game saved after "not now", when he used to ask twice and no more.
func test_an_old_not_now_gets_his_last_mail() -> void:
	for asked: int in [1, 2]:
		var h: GameHost = written()
		does(h, SettleZebCommand.new("not_now"))
		if asked == 2:
			until(h, func() -> bool: return str(z(h)["stage"]) == Zeb.ASKED)
			does(h, SettleZebCommand.new("not_now"))
		for i: int in h._sim.firm.zeb.asked.size():
			h._sim.firm.zeb.asked[i] = int(h._sim.firm.zeb.asked[i]) - 40  # all of them, so that the last is still the last
		var again: GameHost = host()
		check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "it loads")
		does(again, EndDayCommand.new(again._sim.firm.day + 1))
		equal((again._sim.firm.zeb.asked as Array).size(), asked + 1, "he has written again")
		equal(_buttons(again), 1, "and can be answered")
		does(again, SettleZebCommand.new("both"))
		until(again, func() -> bool: return bool(z(again)["rings"]))


func test_not_now_can_be_changed() -> void:
	var h: GameHost = written()
	does(h, SettleZebCommand.new("not_now"))
	refused(h.submit(SettleZebCommand.new("not_now")), "NOT_NOW", "once is enough", "deal")
	equal(z(h)["ring_day"], -1, "he does not ring")
	var day: int = h._sim.firm.day
	until(h, func() -> bool: return str(z(h)["stage"]) == Zeb.ASKED)
	equal(h._sim.firm.day - day, 15, "half way there a customer calls in vain, and he asks once more")
	does(h, SettleZebCommand.new("not_now"))
	equal(_buttons(h), 0, "nothing to answer")
	for turn: int in 90:
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal((h._sim.firm.zeb.asked as Array).size(), 3, "one last mail, and no more")
	equal(z(h)["stage"], Zeb.NOT_NOW, "which waits for nobody")
	equal((z(h)["offers"] as Array).map(func(offer: Dictionary) -> String: return offer["id"]), ["both", "pay", "free"], "only a yes is left")
	equal(_buttons(h), 1, "it can be answered whenever one wants")
	does(h, SettleZebCommand.new("pay"))
	until(h, func() -> bool: return bool(z(h)["rings"]))


func test_nothing_can_be_done_before_its_time() -> void:
	var h: GameHost = zeb_ready()
	refused(h.submit(SettleZebCommand.new("both")), "NOT_NOW", "not asked", "deal")
	refused(h.submit(AnswerZebCommand.new()), "NOT_RINGING", "no phone")
	h = written()
	refused(h.submit(SettleZebCommand.new("double")), "NO_SUCH_DEAL", "no such deal", "deal")
	refused(h.submit(AskZebCommand.new("f_box", "all")), "NO_CALL", "no call")
	refused(h.submit(SuggestZebCommand.new("restart", "f_box")), "NO_CALL", "no call")
	refused(h.submit(HangUpZebCommand.new("done")), "NO_CALL", "no call")
	h = on_phone("florist")
	refused(h.submit(SettleZebCommand.new("pay")), "NOT_NOW", "he has got his answer", "deal")
	refused(h.submit(AskZebCommand.new("f_back", "says")), "CANNOT_ASK", "nobody has spoken of it", "about")
	refused(h.submit(SuggestZebCommand.new("cable", "f_till", "f_fibre/none")), "CANNOT_SUGGEST", "no such end", "from")
	refused(h.submit(HangUpZebCommand.new("done")), "NOT_DONE", "it does not work", "how")
	refused(h.submit(GoCommand.new("florist")), "UNKNOWN_PLACE", "not on the map", "place")
	solve(h, WAYS["florist"][0])
	refused(h.submit(HangUpZebCommand.new("tomorrow")), "NOT_DONE", "it works", "how")


func test_the_player_sees_only_what_he_tells() -> void:
	var h: GameHost = on_phone("florist")
	var state: Dictionary = h.get_state()
	check(not (state["devices"] as Dictionary).has("f_box"), "not among the devices")
	check(not (state["place"]["known"] as Array).has("florist"), "not on the map")
	check(not (state["place"] as Dictionary).has("people"), "nor where he is")
	check(not (firm(h)["lines"] as Dictionary).has("florist"), "nor its line")
	check(not firm(h).has("florist"), "nor what works there")
	check(not JSON.stringify(state).contains("203.0.113.91"), "nor its address")
	var ends: Array = call_of(h)["drawing"]["things"].filter(func(thing: Dictionary) -> bool: return thing["id"] == "f_box")[0]["ends"]
	check(ends.all(func(end: Dictionary) -> bool: return not bool(end["known"]) and end["to"] == "" and end["lamp"] == ""), "nothing is known of the box")
	does(h, AskZebCommand.new("f_box/lan2", "goes"))
	ends = call_of(h)["drawing"]["things"].filter(func(thing: Dictionary) -> bool: return thing["id"] == "f_box")[0]["ends"]
	equal(ends[2]["to"], "f_fibre/lan", "now one is")
	equal(ends[2]["name"], "the second of the four", "the word is painted over")
	does(h, AskZebCommand.new("f_box", "says"))
	check(JSON.stringify(call_of(h)["drawing"]).contains("LAN 2"), "now it can be read")


func test_money() -> void:
	for deal: String in ["both", "pay", "free"]:
		var h: GameHost = on_phone("florist", deal)
		solve(h, WAYS["florist"][0])
		var reply: Dictionary = does(h, HangUpZebCommand.new("done"))
		equal(reply["amount"], int(float(reply["hours"]) * 260), "the customer pays by the hour")
		var from: int = (firm(h)["book"] as Array).size()
		var before: int = h._sim.firm.zeb.worked
		check(before > 0, "he has worked")
		until(h, func() -> bool: return int(GameDate.of(h._sim.firm.day)["day"]) == 25)
		var lines: Array = (firm(h)["book"] as Array).slice(from)
		var all: String = JSON.stringify(lines)
		check(all.contains("Häggs Blommor"), "%s: the flower shop pays" % deal)
		equal(all.contains("Zeb worked"), deal != "free", deal + ": his pay")
		equal(all.contains("It is part of his pay"), deal != "pay", deal + ": his server is free")
		equal(h._sim.firm.zeb.worked, 0, "paid once")
	equal(Zeb.cost_of(2), 104, "an hour")
	equal(Zeb.cost_of(16), 832, "eight hours are eight times that")


func test_his_server_is_paid_for_or_free() -> void:
	var sums: Dictionary = {}
	for deal: String in ["both", "pay"]:
		var h: GameHost = written()
		does(h, SettleZebCommand.new(deal))
		var out: Array = []
		until(h, func() -> bool:
			return int(GameDate.of(h._sim.firm.day)["day"]) == 25)
		out = (firm(h)["book"] as Array).filter(func(line: Dictionary) -> bool: return int(line["day"]) == h._sim.firm.day and int(line["amount"]) == 149)
		sums[deal] = out.size()
	equal(sums["both"], sums["pay"] - 1, "149 kr less")


func test_not_answered() -> void:
	var h: GameHost = written()
	does(h, SettleZebCommand.new("both"))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	equal(now(h), "zeb_rings", "the step")
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	check(str(call_of(h)["said"][1]["text"]).contains("nobody answered"), "he says so, after who he is")


func test_the_evening_ends_with_him_on_the_phone() -> void:
	var h: GameHost = on_phone("florist")
	does(h, AskZebCommand.new("f_box", "all"))
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal(call_of(h), {}, "he has gone home")
	check((z(h)["drawings"] as Dictionary).has("florist"), "the drawing is kept")
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	check((call_of(h)["drawing"]["lines"] as Array).size() == 4, "with its lines")
	solve(h, WAYS["florist"][0])
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal((z(h)["calls"] as Array).size(), 1, "it worked, so it is finished without a goodbye")


func test_he_goes_home_when_it_is_late() -> void:
	var h: GameHost = on_phone("florist")
	h._sim.firm.clock = GameDate.minutes_of("20:29")
	var reply: Dictionary = does(h, AskZebCommand.new("f_box", "all"))
	check(bool(reply["went_home"]) and call_of(h).is_empty(), "mum rang")
	check(not bool(z(h)["rings"]), "not again tonight")


func test_after_the_last_call_he_does_some_by_himself() -> void:
	var h: GameHost = on_phone("two")
	solve(h, WAYS["two"][0])
	does(h, HangUpZebCommand.new("done"))
	equal((z(h)["calls"] as Array).size(), 5, "five")
	for turn: int in 45:
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	check(JSON.stringify(firm(h)["book"]).contains("Small jobs that Zeb does by himself"), "and it brings in money each month")


func test_a_broken_save_is_refused() -> void:
	var h: GameHost = on_phone("florist")
	var good: String = JSON.stringify(h.to_save())
	for change: Callable in [
			func(d: Dictionary) -> void: d["firm"].erase("zeb"),
			func(d: Dictionary) -> void: d["firm"]["zeb"]["call"]["id"] = "bowling",
			func(d: Dictionary) -> void: d["firm"]["zeb"]["deal"] = "",
			func(d: Dictionary) -> void: d["firm"]["zeb"]["call"].erase("told"),
			func(d: Dictionary) -> void: d["place"]["at"] = "florist",
			func(d: Dictionary) -> void: d["place"].erase("people")]:
		var data: Dictionary = JSON.parse_string(good)
		change.call(data)
		check(not host().load_save(data), "refused")
	check(host().load_save(JSON.parse_string(good)), "the good one loads")
