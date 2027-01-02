extends "res://tests/case_march.gd"
## The two Mondays: who looks after Zeb, what he does, the letter, and what a week later brings to whoever changed the number and to whoever did not.


func test_nothing_of_it_when_it_is_off() -> void:
	var h: GameHost = before("malin", 2, BEST, true)
	SpringJob.forced = 0
	for _i: int in 12:
		does(h, EndDayCommand.new())
	check(not March.is_on(h._sim.firm) and not (h.to_save()["firm"]["spring"] as Dictionary).has("march"), "nothing comes, and nothing is in the save")
	check(not ZebDays.is_whole_day(GameDate.day_of(2009, 3, 5)), "and Zeb is at school")


func test_it_comes_although_nobody_went_to_barometerboden() -> void:
	drives = false
	for who: String in ["malin", "nobody"]:
		var h: GameHost = begun(who, 0)
		equal(int(ShopDay.of(h._sim.firm)["missed"]), 2, who + ": he expected us on two days")
		equal([March.stage(h._sim.firm), firm(h)["date"]["text"]], ["practice", "Monday 2 March"], who + ": and March is as it always is")
	drives = true


func test_the_first_monday() -> void:
	var h: GameHost = begun()
	equal(str(firm(h)["date"]["text"]), "Monday 2 March", "the day")
	equal(clock(h), "09:45", "in the morning")
	equal(march(h)["finder"], "zeb", "Zeb is here")
	equal(Guide.step(h.get_state()), "march_form", "the form first")
	equal(march(h)["can_sign"], ["player", "malin"], "two can have their name on it")
	refused(h.submit(SignFormCommand.new("dragan")), "MARCH_WHO", "somebody who doesn't work here", "who")
	does(h, SignFormCommand.new("malin"))
	refused(h.submit(SignFormCommand.new("player")), "MARCH_NO_FORM", "only once")
	equal(Guide.step(h.get_state()), "march_send", "then the paper goes out")
	equal(march(h)["goes_to"], "Lindvreten", "to the home that has not had it")
	equal(march(h)["along"], ["", "malin"], "alone, or with Malin")
	does(h, SendPaperCommand.new(""))
	equal(clock(h), "11:20", "he calls when he has got there and read it")
	equal(Guide.step(h.get_state()), "march_call", "and that is what there is to do")
	var asks: String = phones(h)
	check(asks.contains("30") and asks.ends_with("who wrote this?"), "with every line right he asks why it is 30: %s" % asks)
	check(phones(h, "me").contains("why"), "and says what he would do")
	var version: int = h._sim.firm.standard.version()
	phones(h, "his")
	equal(h._sim.firm.standard.version(), version + 1, "a new paper")
	equal((march(h)["changes"] as Array)[0]["by"], "zeb", "with his name on it")
	check(str((march(h)["changes"] as Array)[0]["text"]) != "", "and the reason beside it")
	check(Standard.works(h._sim, THREE), "the third place works")
	equal(clock(h), "14:40", "and he is on his way back")

	equal(Guide.step(h.get_state()), "march_before", "there is nothing more he has to do, and what the letter asks for is left")
	equal(march(h)["letter"], {}, "it has not been read")


func test_the_letter() -> void:
	var h: GameHost = begun()
	var reply: Dictionary = does(h, ReadLetterCommand.new("march"))
	var text: String = " ".join(PackedStringArray(reply["lines"] as Array))
	for word: String in ["Monday 9 March", OLD, NEW, "noon"]:
		check(text.contains(word), "it says " + word)
	check((h._sim.firm._waiting() as Array).any(func(one: Dictionary) -> bool: return str(one["text"]) == str(March.words("calendar")["change"]) and bool(one.get("told", false))), "whoever has read it has the day in the calendar")


func test_hours_and_pay() -> void:
	var sold: Dictionary = {}
	for who: String in ["player", "malin"]:
		var h: GameHost = begun()
		does(h, SignFormCommand.new(who))
		does(h, SendPaperCommand.new("malin" if who == "malin" else ""))
		h._sim.firm.day = GameDate.day_of(2009, 3, 25)
		sold[who] = March.hours_less(h._sim.firm)
	equal(sold, {"player": 0, "malin": 7}, "four hours for the form and three for going along")


func test_nothing_done_and_he_does_it_himself() -> void:
	var h: GameHost = begun()
	until_march(h, "change")
	equal(str(firm(h)["date"]["text"]), "Monday 9 March", "a week later")
	equal(march(h)["form"], "player", "the player's name is on it")
	equal(march(h)["zeb"]["answer"], "none", "nobody answered him")
	check(MarchPaper.has_been(h._sim, THREE), "he has been there")
	equal(off(h), [ONE, TWO, THREE], "it beeps in all three")


func test_the_same_stop_in_all_three() -> void:
	var h: GameHost = begun()
	until_march(h, "change")
	equal(clock(h), "12:01", "one minute past twelve")
	var codes: Array = (march(h)["homes"] as Array).map(func(home: Dictionary) -> String: return str(home["why"]["code"]))
	check(codes.count(codes[0]) == 3 and codes[0] != "OK", "the trace says the same three times: %s" % [codes])
	for home: Dictionary in march(h)["homes"]:
		check(str(home["log"]).contains(NEW), "the router has written who was stopped")
	var said: Array = []
	for site: String in [ONE, TWO, THREE]:
		equal(march(h)["rings"], site, "they call one after the other")
		equal(Guide.step(h.get_state()), "march_answer", "and are answered first")
		said.append(phones(h))
	check(str(said[0]).contains("storm") and str(said[1]).contains("cleaner") and str(said[2]).contains("electrician"), "each believes something else")
	equal(Guide.step(h.get_state()), "march_mend", "then it is mended")


func test_done_in_time_with_both() -> void:
	var h: GameHost = begun()
	roll(h, "all", [ONE, TWO], [OLD, NEW])
	equal(off(h), [], "both can get in")
	until_march(h, "change")
	equal(off(h), [], "and the day comes without a beep")
	equal(Guide.step(h.get_state()), "march_friday", "the form for the first week")
	check(not (march(h)["friday"] as Array).is_empty(), "with what he has done on it")
	does(h, SignFormCommand.new("player"))
	equal(Guide.step(h.get_state()), "march_tidy", "then the door for somebody who has moved")
	roll(h, "all", [ONE, TWO, THREE], [NEW])
	equal(Guide.step(h.get_state()), "march_why", "and why")
	does(h, WriteWhyCommand.new("Trygglarm has a new address since 9 March."))
	check(not str(Guide.step(h.get_state())).begins_with("march"), "then the day is done")
	until_march(h, "over", 1)


func test_changed_too_early() -> void:
	var h: GameHost = begun()
	var reply: Dictionary = roll(h, "all", [ONE, TWO], [NEW])
	equal(off(h), [ONE, TWO], "until Monday they come from the old one, and now they don't get in")
	equal((reply["says"] as Array).size(), 2, "both homes say so")
	var money: int = h._sim.firm.money
	does(h, EndDayCommand.new())
	equal(str(firm(h)["date"]["text"]), "Tuesday 3 March", "it isn't slept away")
	equal(money - h._sim.firm.money, 1800, "somebody sat by the panel in two homes")
	go(h, "office")
	equal(off(h), [ONE, TWO, THREE], "and the third was set up with the same number")
	while str(march(h)["rings"]) != "":
		phones(h)
	roll(h, "all", [ONE, TWO, THREE], [NEW, OLD])
	equal(off(h), [], "with both of them it is quiet")


## The home beside the one that works takes the number by hand in time, the others don't.
func test_by_hand_in_time_in_one() -> void:
	var h: GameHost = begun()
	roll(h, "hand", [TWO], [OLD, NEW])
	until_march(h, "change")
	equal(off(h), [ONE, THREE], "it beeps where nobody has been")


func test_each_of_the_four_and_nobody() -> void:
	for who: String in WHO:
		var h: GameHost = begun("malin" if who == "marita" else who)
		if who == "marita":
			h._sim.firm.staff.hired = who
			h._sim.after_command("reset")
		equal((march(h)["can_sign"] as Array).size(), 1 if who == "nobody" else 2, "%s can sign" % who)
		equal((march(h)["along"] as Array).size(), 1 if who == "nobody" else 2, "%s can go along" % who)
		does(h, SignFormCommand.new((march(h)["can_sign"] as Array)[-1]))
		does(h, SendPaperCommand.new((march(h)["along"] as Array)[-1]))
		phones(h)
		phones(h, "somebody")
		phones(h, "keep")
		until_march(h, "change")
		equal(off(h).size(), 3, "%s: three beep" % who)


func test_without_zeb_somebody_of_ours_finds_the_line() -> void:
	var h: GameHost = begun("dragan", 2, BEST.merged({"outside": "same"}, true), false)
	equal(march(h)["finder"], "dragan", "he goes")
	check(not bool(march(h)["to_sign"]), "there is no form")
	equal(Guide.step(h.get_state()), "march_send", "the paper goes out")
	does(h, SendPaperCommand.new(""))
	check(phones(h).contains("203.0.113.131"), "he reads the number that belongs to another home")
	phones(h, "me")
	phones(h, "his")
	equal(MarchPaper.now(h._sim.firm, "outside"), "look", "the line is changed")


func test_nobody_at_all_still_gets_the_letter() -> void:
	var h: GameHost = before("nobody", 2, BEST, false)
	for _i: int in 10:
		if March.stage(h._sim.firm) == "change":
			break
		does(h, EndDayCommand.new())
	equal(March.stage(h._sim.firm), "change", "the second Monday comes")
	equal(off(h).size(), 2, "it beeps in both that were set up")


func test_one_home_and_the_shop() -> void:
	for homes: int in [1, 0]:
		var h: GameHost = begun("malin", homes)
		equal(March.stage(h._sim.firm), "practice", "Zeb is there with %d" % homes)
		equal(march(h)["change_day"], -1, "and there is no second Monday")
		refused(h.submit(ReadLetterCommand.new("march")), "SPRING_NO_LETTER", "nor a letter", "which")
		does(h, SignFormCommand.new("player"))
		equal(march(h)["along"], [], "nobody goes anywhere with the paper")
		does(h, EndDayCommand.new())
		equal(March.stage(h._sim.firm), "over", "and that was it")


func test_the_player_changes_the_paper_while_he_waits() -> void:
	var h: GameHost = begun("malin", 2, BEST.merged({"inside": "same"}, true))
	does(h, SignFormCommand.new("player"))
	does(h, SendPaperCommand.new(""))
	check(phones(h).contains("192.168.10.101"), "the printer has a number the router lends")
	phones(h, "somebody")
	phones(h, "own")
	equal(Guide.step(h.get_state()), "march_line", "the line is to be changed")
	does(h, ChangeStandardCommand.new(BEST))
	equal(march(h)["zeb"]["answer"], "own", "that was the answer")
	equal(march(h)["zeb"]["right"], true, "and it holds")
	check(Standard.works(h._sim, THREE), "he has done it")


func test_one_choice_home_at_every_point() -> void:
	var h: GameHost = begun()
	equal(firm(h)["rest"]["text"], "Monday 9 March", "he is only here with the form today, so nobody comes back for it tomorrow")
	for _i: int in 5:
		if March.stage(h._sim.firm) == "over":
			break
		check(bool(h.submit(EndDayCommand.new())["ok"]), "nobody is kept from going home on %s" % firm(h)["date"]["text"])
	var beeped: bool = h._sim.firm._book.any(func(line: Dictionary) -> bool: return str(line["text"]).begins_with("The alarm centre's own fitter"))
	check(beeped, "whoever does nothing at all pays for it in the end")
	equal(March.stage(h._sim.firm), "over", "and it is over")


func _said_when_quiet(h: GameHost) -> String:
	var isp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/isp.json")) as Dictionary
	return SiteLines.step(h.get_state(), isp, "quiet_garage" if str(h.get_state()["place"]["at"]) == "garage" else "quiet_office", "say")


func _card(h: GameHost, events: Array) -> String:
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/days.json")) as Dictionary
	var letters: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json")) as Dictionary
	return "\n".join(DayCard.lines(h.get_state(), {"ok": true, "days": 2, "events": events}, words, letters))


func _on_the_card(h: GameHost, key: String) -> String:
	var isp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/isp.json")) as Dictionary
	return SiteLines.step(h.get_state(), isp, Guide.step(h.get_state()), key)


## All that Zeb needs on the first Monday.
func _monday_done(h: GameHost) -> void:
	does(h, SignFormCommand.new("player"))
	does(h, SendPaperCommand.new(""))
	for line: String in ["", "me", "his"]:
		phones(h, line)
	check(not bool(march(h)["asked"]), "he has his answer")
	at_our_desk(h)


## Somebody heard of the letter, read "Nothing is waiting" on the card, went home and had three alarms. The card names it with the day, wherever one is, until every
## home lets the new address in.
func test_the_card_names_the_new_address() -> void:
	var h: GameHost = begun()
	_monday_done(h)
	for place: String in ["office", "garage"]:
		if place == "garage":
			go(h, place)
		equal(Guide.step(h.get_state()), "march_before", "in the %s" % place)
		for key: String in ["say", "ask", "task"]:
			check(_on_the_card(h, key).contains("Monday 9 March") and _on_the_card(h, key).contains("alarm centre"), _on_the_card(h, key))
	at_our_desk(h)
	equal(Guide.targets(h.get_state()).get("thing", ""), "march", "first the letter")
	check(_on_the_card(h, "where").contains("letter") and not _on_the_card(h, "where").contains(NEW), _on_the_card(h, "where"))
	check((h.get_state()["firm"]["rest"] as Dictionary)["text"] == "Monday 9 March" and bool(h.get_state()["firm"]["rest"]["known"]), "and the calendar says where going home leads: %s" % [h.get_state()["firm"]["rest"]])
	does(h, ReadLetterCommand.new("march"))
	equal(Guide.targets(h.get_state()).get("thing", ""), "how", "then the paper")
	check(_on_the_card(h, "where").contains(NEW) and _on_the_card(h, "where").contains("Sippbacken"), _on_the_card(h, "where"))
	roll(h, "hand", [ONE], [OLD, NEW])
	equal(Guide.step(h.get_state()), "march_before", "one of them is done")
	check(not _on_the_card(h, "where").contains("Sippbacken"), _on_the_card(h, "where"))
	roll(h, "all", march(h)["sites"], [OLD, NEW])
	check(not str(Guide.step(h.get_state())).begins_with("march"), "all of them: %s" % Guide.step(h.get_state()))


## The same for whoever comes back a few days later, and for nobody on the day itself.
func test_it_is_named_until_the_day() -> void:
	var h: GameHost = begun()
	_monday_done(h)
	does(h, EndDayCommand.new(h._sim.firm.day + 2))
	at_our_desk(h)
	equal(Guide.step(h.get_state()), "march_before", str(firm(h)["date"]["text"]))
	until_march(h, "change")
	check(str(Guide.step(h.get_state())) != "march_before", "now it is too late for that")


## Somebody lets the alarm centre in by a rule of their own. What stands in the router is what counts.
func test_any_rule_that_lets_it_in_will_do() -> void:
	var h: GameHost = begun()
	for site: String in march(h)["homes"].map(func(home: Dictionary) -> String: return str(home["id"])):
		check(not MarchPaper.is_ready(h._sim, site), site)
		var gate: NetworkSim.SimDevice = h._sim.dev(Standard.thing(h._sim, site, "box"))
		for rule: Dictionary in Standard.rules_for(h._sim, site, "alarm"):
			rule["from"] = FirewallRule.ANY
		check(MarchPaper.is_ready(h._sim, site), "%s, from anybody: %s" % [site, gate.rules])


## On the first Monday as well: with only the new address in the routers it beeps at once, and the card says so.
func test_too_early_is_on_the_card_the_same_day() -> void:
	var h: GameHost = begun()
	_monday_done(h)
	roll(h, "all", march(h)["sites"], [NEW])
	check(not off(h).is_empty(), "they come from the old one for a week more")
	while str(march(h)["rings"]) != "":
		phones(h)
	equal(Guide.step(h.get_state()), "march_mend", "that is what there is to do")


func test_zeb_has_three_weeks() -> void:
	for first: int in [2, 0]:
		var h: GameHost = begun("malin", first)
		var has_letter: bool = int(state_of(h)["change_day"]) >= 0
		var card: String = _card(h, [{"type": "march_practice", "day": h._sim.firm.day}])
		equal(card.contains("The post has come"), has_letter, card)
		if not has_letter:
			at_our_desk(h)
			check(_said_when_quiet(h).contains("Zeb"), "he is given something to do: " + _said_when_quiet(h))
		var ends: Array = []
		for _day: int in 30:
			ends.append_array(h._sim.end_day(h._sim.firm.day + 1).filter(func(event: Dictionary) -> bool: return str(event["type"]).begins_with("march_last")))
		equal(ends.size(), 1, "his last day is told once")
		equal(str(GameDate.of(int(ends[0]["day"]))["text"]), "Friday 20 March", "on the day")
		check(_card(h, ends).contains("Zeb") and not _card(h, ends).contains("{"), _card(h, ends))


## At noon on the day it changes three homes call, and all there is to do about it is at our office. Whoever went home from there begins there, and nobody is told of a
## bench or of tonight.
func test_the_day_it_changes_begins_where_the_work_is() -> void:
	var h: GameHost = begun()
	_monday_done(h)
	var reply: Dictionary = {}
	for _i: int in 6:
		reply = does(h, EndDayCommand.new())
		if March.stage(h._sim.firm) == "change":
			break
	equal(str(h.get_state()["place"]["at"]), "office", "where he went home from")
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/days.json")) as Dictionary
	var letters: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json")) as Dictionary
	var card: String = "\n".join(DayCard.lines(h.get_state(), reply, words, letters))
	check(card.contains("one minute past twelve") and not card.contains("tonight") and not card.contains("bench"), card)
	check(phones(h).contains("Sippbacken"), "and the phone is answered there")


## Something that is only in the garage, at noon and in the evening.
func test_the_card_says_today_by_day() -> void:
	var h: GameHost = begun()
	for hour: int in [12, 18]:
		h._sim.firm.clock = hour * 60
		var card: String = _card(h, [{"type": "at_the_bench", "day": h._sim.firm.day}])
		equal([card.contains("today"), card.contains("tonight")], [hour == 12, hour == 18], card)


## The last Friday of Zeb's three weeks is a day of its own: what is left on the form is signed.
func test_the_last_weeks_are_signed() -> void:
	for signs: bool in [true, false]:
		var h: GameHost = begun()
		_monday_done(h)
		roll(h, "all", march(h)["sites"], [OLD, NEW])
		until_march(h, "change")
		if signs:
			does(h, SignFormCommand.new("player"))
		h._sim.firm.spring.phone = {}
		while h._sim.firm.day < GameDate.day_of(2009, 3, 20):
			does(h, EndDayCommand.new(h._sim.firm.day + 1))
		at_our_desk(h)
		equal(Guide.step(h.get_state()), "march_last", "Friday 20 March")
		equal((march(h)["last_weeks"] as Array).size(), 2, "with what he has done")
		var again: GameHost = host()
		check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "a save from that day loads")
		does(h, SignFormCommand.new("player"))
		equal(state_of(h)["signed"], March.ALL_SIGNED, "all of them, also when nobody signed the first")
		refused(h.submit(SignFormCommand.new("player")), "MARCH_NO_FORM", "once")
		check(Guide.step(h.get_state()) != "march_last", "and that was it")
		check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "and one from after it")


## Whoever was not here that day is not told that it is today.
func test_a_day_that_has_been_is_not_today() -> void:
	var h: GameHost = begun()
	for key: String in ["march_last", "march_last_shop"]:
		var card: String = _card(h, [{"type": key, "day": h._sim.firm.day - 1}])
		check(card.contains("Zeb") and not card.contains("Today"), card)
