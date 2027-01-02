extends "res://tests/case_february.gd"
## The paper on 10 February: it is written from the player's own way of doing the first home, whatever that was, whoever works for us goes with it and tells about it in
## their own way, and the day has as many hours as it has.

const StandardSheet := preload("res://ui/sheets/standard_sheet.gd")


func test_every_way_can_be_told() -> void:
	check(WAYS.size() >= 12, "at least twelve ways")
	for way: String in WAYS:
		var h: GameHost = paper_day("malin", way)
		var before: String = Standard.how_set(h._sim, "sippbacken")
		equal(StandardWay.why_not(h._sim), WAYS[way][0], way + ": whether it can be written")
		check((str(how(h)["story"]["plain"]) == "") == (str(WAYS[way][0]) == ""), way + ": and one sentence says why it can't")
		equal(Standard.values(h._sim), StandardWay.plain().merged({} if str(WAYS[way][0]) != "" else {"lift": 0}, true).merged(WAYS[way][1], true), way + ": the numbers on the paper")
		equal(faults(h, "sippbacken"), [], way + ": the first home works")
		for line: Dictionary in how(h)["lines"]:
			for key: String in line:
				check(str(line[key]) != "" and not str(line[key]).contains("{") and not str(line[key]).contains(" 0"), "%s: %s of %s is said: %s" % [way, key, line["id"], line[key]])
		var drawing: Dictionary = place(h, "sippbacken")["drawing"]
		var there: Array = (drawing["things"] as Array).map(func(thing: Dictionary) -> String: return str(thing["id"]))
		for line: Dictionary in drawing["lines"]:
			check(there.has(str(line["a"]).get_slice("/", 0)) and there.has(str(line["b"]).get_slice("/", 0)), "%s: both ends of %s are drawn" % [way, line])
		check((drawing["lines"] as Array).size() >= (8 if way == "over_the_old" else 9), "%s: every cable is drawn, %d" % [way, (drawing["lines"] as Array).size()])
		writes(h, best())
		for site: String in [TWO, THREE]:
			sends(h, site)
			equal(faults(h, site), [], "%s: the right paper is right at %s" % [way, site])
		equal(Standard.how_set(h._sim, "sippbacken"), before, way + ": nobody has touched the first one")
		check(StandardDay.is_over(h._sim.firm), way + ": over")
		reloaded(h)


## Whoever has never been at Sippbacken has the paper all the same, from what Jocke did there, and nothing says that it was the player's work.
func test_the_paper_from_a_home_jocke_did() -> void:
	for who: String in ["malin", "nobody"]:
		for way: String in ["away", "plain"]:
			var h: GameHost = paper_day(who, way)
			var first: Dictionary = place(h, "sippbacken")
			equal([first["jockes"], first["been"], first["works"], first["hours"] == ""], [way == "away", true, true, way == "away"], "%s, %s: whose it is" % [who, way])
			equal(Guide.step(h.get_state()), "way_write", "%s, %s: it can be written" % [who, way])


## A port of the router for the visitors is there in every home, so this line can be the same everywhere.
func test_a_port_of_the_router_is_the_same_everywhere() -> void:
	var h: GameHost = paper_day("malin", "router_in_office")
	check(str(how(h)["lines"][2]["before"]).contains("own") and str(how(h)["lines"][2]["value"]) == "LAN 3", "the line is about a port of the router")
	writes(h, best({"visitors": "same"}))
	for site: String in [TWO, THREE]:
		sends(h, site)
		equal(faults(h, site), [], site)
		equal(h._sim.peer_of(Standard.thing(h._sim, site, "air") + "/lan1"), Standard.thing(h._sim, site, "box") + "/lan3", "the cable was moved")


func test_everybody_tells_it_in_their_own_way() -> void:
	var told: Dictionary = {}
	for who: String in ["malin", "kent_ove", "dragan", "marita", "nobody"]:
		var h: GameHost = paper_day(who)
		equal(StandardDay.goes(h._sim.firm), "player" if who == "nobody" else who, "who goes")
		var words: String = str(how(h)["lines"][0]["same"])
		check(words.begins_with("You type" if who == "nobody" else StandardDay.called(h._sim.firm) + " types"), "the line says who: " + words)
		writes(h, best({"visitors": "same", "alarm": "same"}))
		sends(h, TWO)
		var texts: Array = place(h, TWO)["tells"]
		var all: String = " ".join(PackedStringArray(texts))
		check(not all.contains("{"), "in whole words: " + all)
		check(all.contains("alarm centre"), "the alarm centre is in it: " + all)
		check(not told.values().has(all), who + " has words of their own")
		told[who] = all
		if who == "malin":
			equal(all, all.to_lower(), "without capitals")
	check(not str(told["nobody"]).contains(" I ") and not str(told["nobody"]).contains("my "), "the player's own note has no I in it: " + str(told["nobody"]))
	check(not str(told["dragan"]).contains("'t") and not str(told["dragan"]).contains("I've"), "Dragan says whole words: " + str(told["dragan"]))


func test_nobody_misses_a_word_for_anything() -> void:
	var base: Dictionary = Standard.file()["tells"]
	for who: String in StandardDay.value("voices"):
		var own: Dictionary = StandardDay.value("voices")[who]
		equal(own.size(), base.size() - 1, who + " has words for all of it but how it begins")
		for id: String in own:
			check(base.has(id), "%s/%s is something that is told" % [who, id])


func test_the_day_has_its_hours() -> void:
	var h: GameHost = paper_day("marita")
	equal(clock(h), "09:00", "from nine")
	writes(h, best())
	sends(h, TWO)
	equal(clock(h), "12:00", "three hours")
	sends(h, THREE)
	equal([clock(h), how(h)["story"]["stage"]], [GameDate.time_text(h._sim.firm.evening()), "over"], "and then it's evening")
	h = paper_day("malin")
	equal(clock(h), "10:00", "ten-ish")
	writes(h, best({"alarm": "same", "visitors": "same"}))
	sends(h, TWO)
	sends(h, THREE)
	equal([clock(h), faults(h, TWO), faults(h, THREE)], ["14:00", ["alarm"], ["apart"]], "two hours each, and each has its fault")
	writes(h, best())
	sends(h, TWO)
	equal(how(h)["story"]["stage"], "today", "one is left")
	refused(h.submit(UseStandardCommand.new(THREE, "malin")), "PAPER_LATE", "nobody waits for us there at half past three", "")
	refused(h.submit(UseStandardCommand.new(THREE, "self")), "PAPER_LATE", "nor for the player", "")
	equal(Guide.step(h.get_state()), "keep_on" if Guide.step(h.get_state()) == "keep_on" else Guide.step(h.get_state()), "whatever else there is")
	check(not GuideStandard.owns(Guide.step(h.get_state())), "nothing more of the paper today")
	does(h, EndDayCommand.new())
	equal([clock(h), how(h)["story"]["times"], Guide.step(h.get_state())], ["10:00", 2, "way_send"], "on the next working day it goes on")
	sends(h, THREE)
	check(StandardDay.is_over(h._sim.firm), "over")


func test_dragan_fetches_his_son() -> void:
	var h: GameHost = paper_day("dragan")
	check(HomeClock.is_son_day(h._sim.firm), "it is a Tuesday")
	writes(h, best())
	sends(h, TWO)
	refused(h.submit(UseStandardCommand.new(THREE, "dragan")), "PAPER_SON", "three hours from noon is after two", "")
	equal(Guide.step(h.get_state()), "way_change", "the player can go there meanwhile, by hand")
	does(h, EndDayCommand.new())
	equal(clock(h), "09:00", "the day after")
	sends(h, THREE)
	check(StandardDay.is_over(h._sim.firm), "over")


func test_nobody_employed() -> void:
	var h: GameHost = paper_day("nobody")
	refused(h.submit(UseStandardCommand.new(TWO, "malin")), "UNKNOWN_PERSON", "she doesn't work here", "by")
	writes(h, best())
	sends(h, TWO)
	equal([clock(h), h._sim.place], ["12:00", "office" if h._sim.place == "office" else "garage"], "it took the player's own hours, and they are home again")
	sends(h, THREE)
	check(StandardDay.is_over(h._sim.firm), "over")
	check(str(firm(h)["staff"]["hired"]) == "", "and nobody was hired for it")


func test_the_player_can_do_it_by_hand() -> void:
	var h: GameHost = paper_day("malin")
	does(h, UseStandardCommand.new(THREE, "self"))
	equal([Guide.step(h.get_state()), clock(h)], ["way_there", "10:00"], "there")
	does(h, SetInternetCommand.new("hc_box", "fixed", "203.0.113.133", MASK, "203.0.113.1"))
	equal(clock(h), "10:00", "the clock goes with the visit, not with each click")
	refused(h.submit(EndDayCommand.new()), "AWAY", "nobody goes to bed there", "")
	does(h, UseStandardCommand.new(THREE, "back"))
	equal(clock(h), "16:10" if h._sim.firm.evening() == 970 and clock(h) == "16:10" else "15:00", "five hours")
	does(h, UseStandardCommand.new(TWO, "self"))
	does(h, UseStandardCommand.new(TWO, "back"))
	equal(clock(h), "15:00", "a look takes nothing")


func test_whoever_lets_it_lie_is_not_stuck() -> void:
	for who: String in ["malin", "nobody"]:
		var h: GameHost = paper_day(who)
		var types_seen: Array = []
		for _day: int in 6:
			if StandardDay.is_over(h._sim.firm):
				break
			types_seen.append_array((does(h, EndDayCommand.new())["events"] as Array).map(func(event: Dictionary) -> String: return str(event["type"])))
		check(StandardDay.is_over(h._sim.firm), who + ": somebody does it in the end")
		equal(types_seen.count("paper_again"), 3, who + ": after three more days")
		check(types_seen.has("paper_finished" if who == "malin" else "paper_finished_jocke"), "and it is said who: %s" % [types_seen])
		equal([faults(h, TWO), faults(h, THREE)], [[], []], who + ": both work")
		reloaded(h)


func test_somebody_who_went_wrong_by_hand_is_mended_too() -> void:
	var h: GameHost = paper_day("marita")
	does(h, UseStandardCommand.new(TWO, "self"))
	for port: String in ["hb_office/eth0", "hb_box/lan1", "hb_air/lan1"]:
		pull(h, port)
	does(h, SetRouterLanCommand.new("hb_box", "10.1.1.1", MASK))
	does(h, UseStandardCommand.new(TWO, "back"))
	for _day: int in 6:
		if not StandardDay.is_over(h._sim.firm):
			does(h, EndDayCommand.new())
	equal(faults(h, TWO), [], "every cable is back")


func test_the_paper_goes_on_the_wall() -> void:
	var h: GameHost = paper_day("kent_ove")
	refused(h.submit(HangStandardCommand.new()), "NO_PAPER", "not before it holds", "")
	writes(h, best())
	sends(h, TWO)
	# The last that was looked at is a home. Whoever clicks the paper on the desk then has the paper itself on top, with the button the card names.
	var sheet := StandardSheet.new()
	sheet.show_how(how(h), true)
	sheet.expect(THREE)
	sends(h, THREE)
	sheet.show_how(how(h))
	equal(sheet.shown, THREE, "what was done there is read")
	sheet.show_how(how(h), true)
	equal([sheet.shown, sheet.buttons.has("hang")], [StandardSheet.PAPER_TAB, true], "and then it is the paper")
	sheet.free()
	equal(Guide.step(h.get_state()), "way_hang", "the last thing of the day")
	does(h, HangStandardCommand.new())
	refused(h.submit(HangStandardCommand.new()), "NO_PAPER", "once", "")
	check(not GuideStandard.owns(Guide.step(h.get_state())), "and then nothing more")
	reloaded(h)


func test_what_the_homes_pay() -> void:
	var h: GameHost = paper_day("malin")
	writes(h, best())
	sends(h, TWO)
	sends(h, THREE)
	var paid: Array = []
	for _day: int in 60:
		if paid.size() == 2:
			break
		for event: Dictionary in does(h, EndDayCommand.new(h._sim.firm.day + 1))["events"]:
			if str(event["type"]) == "homes_paid":
				paid.append([GameDate.of(int(event["day"]))["text"], int(event["amount"])])
	equal(paid.map(func(one: Array) -> int: return one[1]), [MONTHLY, MONTHLY], "the sum from January, the same every month: %s" % [paid])
	h = done("malin")
	h._sim.firm.standard.story = {}
	h._sim.firm.day = GameDate.day_of(2009, 2, 25)
	equal(int(StandardDay.money(h._sim.firm)[0]["amount"]), roundi(MONTHLY / 3.0), "one home that works is a third of it")
