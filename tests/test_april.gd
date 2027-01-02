extends "res://tests/case_april.gd"
## 1 April: whoever had to wait writes again, the price is made on the pad and said on the telephone, and every answer holds.

const FIRST_TO_WAIT: Dictionary = {"homes": "shop", "shop": "homes"}


func _other(h: GameHost) -> Dictionary:
	return rules(h).other


func _step(h: GameHost) -> String:
	return GuideSpring.step(h.get_state())


func _filled(text: String, label: String) -> void:
	check(text != "" and not text.contains("{") and not text.contains("}"), "%s: %s" % [label, text])


func test_it_comes_on_the_first_of_april() -> void:
	for first: String in FIRST_TO_WAIT:
		var h: GameHost = came(first)
		letter(h)
		equal([firm(h)["date"]["text"], _other(h)["who"]], ["Wednesday 1 April", FIRST_TO_WAIT[first]], first)
		var event: Dictionary = brought("other_letter")[0]
		equal(event["for"], its(h)["other"]["name"], "the card says from whom")


## Nobody ever drives to Barometerboden. The spring goes on all the same.
func test_the_letter_comes_although_nobody_went_there() -> void:
	drives = false
	for who: String in ["malin", "nobody"]:
		var h: GameHost = came("shop", who)
		letter(h)
		equal([firm(h)["date"]["text"], _other(h).get("who", "")], ["Wednesday 1 April", "homes"], who)
		equal([ShopDay.of(sim(h).firm)["missed"], ShopDay.is_over(sim(h).firm)], [2, true], who + ": he expected us on two days")
	drives = true


## The same with the first home: the paper, March and the letter come.
func test_the_letter_comes_although_nobody_went_to_the_first_home() -> void:
	drives = false
	for who: String in ["malin", "nobody"]:
		var h: GameHost = came("homes", who)
		letter(h)
		equal([firm(h)["date"]["text"], _other(h).get("who", "")], ["Wednesday 1 April", "shop"], who)
		equal([HomeDay.of(sim(h).firm)["missed"], HomeDay.is_over(sim(h).firm), StandardDay.is_over(sim(h).firm)], [2, true, true], who + ": Jocke did it, and the other two homes came after it")
	drives = true


func test_without_anybody_big_the_homes_write() -> void:
	var h: GameHost = came("")
	letter(h)
	equal(_other(h)["who"], "shop", "he was asked to wait")
	h = came("")
	rules(h).letters["shop"]["answer"] = "no"
	letter(h)
	equal(_other(h)["who"], "homes", "and when nobody waits, it is the homes")


func test_the_evening_step_by_step() -> void:
	for first: String in FIRST_TO_WAIT:
		var h: GameHost = came(first)
		pays(h)
		letter(h)
		var who: String = FIRST_TO_WAIT[first]
		does(h, NoteSeenCommand.new(OwnPay.page_key(int((firm(h)["months"] as Array)[-1]["day"]))))
		equal(_step(h), "other_read", "the letter")
		refused(h.submit(ReadLetterCommand.new(who)), "SPRING_LETTER_AT_OFFICE", "it is on the desk in the office")
		reads(h)
		for line: String in its(h)["other"]["letter"]["lines"]:
			_filled(line, who)
		equal(_step(h), "other_price", "then the price")
		var pad: Dictionary = its(h)["other"]["pad"]
		for line: Dictionary in pad["lines"]:
			for text: String in (line["known"] as Array) + (line["guess"] as Array):
				_filled(text, who)
		equal((pad["lines"] as Array).size(), 4 if who == "homes" else 3, "nobody drives to a shop on our server")
		equal(calls_up(h, who).contains("{"), false, "hello")
		check(not bool(h.submit(SpringCallCommand.new(who, "price"))["ok"]), "no figures yet")
		does(h, WritePadCommand.new("hours", 40))
		figures(h, 99000, 9900)
		equal(_step(h), "other_call", "then the call")
		_filled(calls_up(h, who, "ask"), "a question")
		_filled(calls_up(h, who, "price"), "too dear")
		equal(_other(h)["answer"], "", "and it is still open")
		figures(h, RIGHT[who][0], RIGHT[who][1])
		_filled(calls_up(h, who, "price"), "yes")
		equal(_other(h)["answer"], "yes", "taken")
		check(OtherOne.is_over(sim(h).firm), "the same evening")
		equal(_step(h), "", "and nothing more tonight")
		check(not bool(h.submit(WritePadCommand.new("once", 1))["ok"]), "the price has been said")


func test_every_answer_is_carried_out() -> void:
	for first: String in FIRST_TO_WAIT:
		for line: String in ["price", "first", "no"]:
			for hired: String in ["malin", "nobody"]:
				var h: GameHost = came(first, hired)
				var label: String = "%s, %s, %s" % [first, line, hired]
				letter(h)
				answers(h, line)
				equal(_other(h)["answer"], {"price": "yes", "first": "first", "no": "no"}[line], label)
				if line == "no":
					to_day(h, 2009, 4, 24)
					equal([brought("other_done").size(), OtherOne.is_paying(sim(h).firm)], [0, false], label + ": nothing more of it")
					continue
				goes_on(h, func() -> bool: return bool(_other(h)["told"]), 20)
				_filled(str((brought("other_done")[0] as Dictionary)["said"]), label)
				to_day(h, 2009, 4, 25)
				equal(brought("other_paid").size(), 1, label + ": it is paid on the 25th")
				var kr: int = RIGHT[FIRST_TO_WAIT[first]][1]
				equal((brought("other_paid")[0] as Dictionary)["amount"], kr if line == "price" else OtherOne.share(kr, FIRST_TO_WAIT[first]), label + ": as it was said")


func test_it_costs_more_hours_than_the_first() -> void:
	var hours: Dictionary = OtherOne.value("job_hours")
	check(int(hours["paper"]) > 0, "the paper for the other kind has to be written")
	for first: String in FIRST_TO_WAIT:
		var h: GameHost = came(first)
		letter(h)
		reads(h)
		var texts: String = str(its(h)["other"]["pad"]["lines"][0]["known"])
		check(texts.contains("%d hours to write" % int(hours["paper"])), texts)


func test_nobody_calls() -> void:
	var h: GameHost = came()
	letter(h)
	var again: int = 0
	for _day: int in 10:
		last = sim(h).end_day(sim(h).firm.day + 1)
		again += brought("other_again").size()
	equal([_other(h)["answer"], again], ["left", 2], "it lies there two more evenings, and then he has understood")
	check(OtherOne.is_over(sim(h).firm), "and the days go on")


func test_micke_calls_about_the_race() -> void:
	for line: String in ["race_yes", "race_no"]:
		RaceDay.forced = 1
		Rings.forced = 1      # without anything that can go round there is no race day
		var h: GameHost = came()
		pays(h)
		letter(h)
		does(h, NoteSeenCommand.new(OwnPay.page_key(int((firm(h)["months"] as Array)[-1]["day"]))))      # March's page
		answers(h, "no")
		equal([_other(h)["race"], _step(h)], ["rings", "race_call"], "the phone rings when the other one has had an answer")
		equal(OtherOne.caller(its(h)["other"]), "micke", "it is him")
		_filled(calls_up(h, "micke"), "what he asks")
		equal(OtherOne.caller(its(h)["other"]), "", "it does not ring any more")
		same(reloaded(h).get_state(), h.get_state(), "in the middle of the call")
		_filled(calls_up(h, "micke", line), line)
		equal(_other(h)["race"], line.trim_prefix("race_"), "and RaceDay has been told")
		equal([_step(h), GuideRace.step(h.get_state())], ["", "race_order" if line == "race_yes" else ""], "and then it is about the cable, or nothing more")
		equal(firm(h)["race"]["state"], RaceDay.TOLD if line == "race_yes" else RaceDay.NO, "the Saturday is agreed, or it is not")


## The Saturday he names is the one it is: when he asks, in the answer, in the calendar, on Jocke's card and on the page the projector shows. When it is not the
## 18th because of us he says so, and otherwise nobody hears that it was ever another day.
func test_the_day_of_the_race_is_the_same_everywhere() -> void:
	for is_booked: bool in [false, true]:
		var label: String = "booked" if is_booked else "free"
		var h: GameHost = _micke_rings()
		if is_booked:
			_book(h, GameDate.day_of(2009, 4, 17))
		var asks: String = calls_up(h, "micke")
		var day: int = RaceDay.saturday(sim(h).firm)
		equal(day, GameDate.day_of(2009, 4, 25 if is_booked else 18), label + ": the Saturday")
		check(asks.contains("saturday the 25th" if is_booked else "saturday the 18th"), "%s: he names it: %s" % [label, asks])
		equal([asks.contains("jocke says"), asks.contains("going to be the 18th")], [is_booked, is_booked], label + ": a reason only when there is one: " + asks)
		equal(int(_other(h)["race_day"]), day, label + ": and it is kept for him")
		same(reloaded(h).get_state(), h.get_state(), label + ": in a save as well")
		# Something else is agreed before he has had his answer. It is not the day he was promised.
		equal(RaceDay.taken(sim(h).firm), day, label + ": nobody else gets that day")
		_book(h, day - 1)
		var text: String = str(GameDate.of(day)["text"])
		check(OtherOne.says(sim(h).firm, "micke", "race_yes").contains(text), "%s: the answer names it: %s" % [label, OtherOne.says(sim(h).firm, "micke", "race_yes")])
		calls_up(h, "micke", "race_yes")
		equal([sim(h).firm.race.day, _other(h).has("race_day"), firm(h)["race"]["date"]], [day, false, text], label + ": and that is the day it is")
		check(RaceDay.waiting(sim(h).firm).any(func(event: Dictionary) -> bool: return int(event["day"]) == day), label + ": in the calendar")
		equal(GuideRace.values(h.get_state(), "race_order")["race_date"], text, label + ": and on Jocke's card")


## Zeb is going to call on the Friday, and nobody knows that yet. The race moves, and there is no reason that Micke or Jocke could give.
func test_no_reason_that_nobody_knows() -> void:
	var firm_there: Firm = sim(_micke_rings()).firm
	Zeb.forced = 1
	firm_there.zeb.stage = Zeb.WORKS
	firm_there.zeb.call = {"state": "done"}
	firm_there.zeb.ring_day = GameDate.day_of(2009, 4, 17)
	var said: Dictionary = OtherOne._race_numbers(firm_there)
	Zeb.forced = 0
	equal([said["race_day"], said["race_date"], said["moved"]], ["saturday the 25th", "Saturday 25 April", ""], "only the day it is")


func test_how_he_says_a_day() -> void:
	var april: int = GameDate.day_of(2009, 4, 3)
	var said: Array = [[4, 11], [4, 18], [4, 25], [5, 2], [5, 23]].map(func(at: Array) -> String: return RaceDay.spoken(GameDate.day_of(2009, at[0], at[1]), april))
	equal(said, ["saturday the 11th", "saturday the 18th", "saturday the 25th", "saturday the 2nd of may", "saturday the 23rd of may"], "the way he talks")


func test_a_day_no_game_could_have_kept() -> void:
	var h: GameHost = _micke_rings()
	calls_up(h, "micke")
	var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	for bad: Variant in ["saturday", 3, GameDate.day_of(2009, 4, 20)]:
		var wrong: Dictionary = data.duplicate(true)
		wrong["firm"]["spring"]["other"]["race_day"] = bad
		check(not host().load_save(wrong), "race_day as %s" % bad)
	# One from before he kept it.
	data["firm"]["spring"]["other"].erase("race_day")
	check(host().load_save(data), "without it he works it out again")


func _micke_rings() -> GameHost:
	RaceDay.forced = 1
	Rings.forced = 1
	var h: GameHost = came()
	letter(h)
	answers(h, "no")
	equal(_other(h)["race"], "rings", "Micke calls")
	return h


## The reminder to somebody who has not paid is answered that day, and it is in the calendar.
func _book(h: GameHost, day: int) -> void:
	sim(h).firm.spring.bill = Bill.blank().merged({"stage": Bill.OPEN, "day": sim(h).firm.day, "months": [{"month": "March", "amount": 249}], "answer_day": day}, true)
	h._rest = {}


## The roof has a Saturday of its own, and the race can only be on its own. So the roof waits a week, and Jocke says so once, when the player has said yes.
func test_the_roof_makes_way_for_the_race() -> void:
	for line: String in ["race_yes", "race_no"]:
		var h: GameHost = _micke_rings()
		var day: int = GameDate.day_of(2009, 4, 18)
		_roof_agreed(h)
		while sim(h).firm.roofs.day < day and sim(h).firm.day < day - 3:
			sim(h).firm.day += 1
			RoofDays.settle(sim(h))
		equal([sim(h).firm.roofs.day, RaceDay.saturday(sim(h).firm)], [day, day], "both want the 18th")
		does(h, SpringCallCommand.new("micke", ""))
		var said: Dictionary = does(h, SpringCallCommand.new("micke", line))
		if line == "race_yes":
			check(sim(h).firm.roofs.day > day, "the roof waits")
			equal(str(said.get("jocke", "")), "We were going up on the roof that Saturday. We'll do that on %s instead." % GameDate.of(sim(h).firm.roofs.day)["text"], "Jocke says which day it is now")
		else:
			equal([sim(h).firm.roofs.day, str(said.get("jocke", ""))], [day, ""], "nothing has moved, and nothing is said")
		same(reloaded(h).get_state(), h.get_state(), line + ": it is in the save")
	Roofs.forced = 1
	var none: GameHost = _micke_rings()
	does(none, SpringCallCommand.new("micke", ""))
	equal(str(does(none, SpringCallCommand.new("micke", "race_yes")).get("jocke", "")), "", "nobody hears of a roof that nobody has agreed on")


func _roof_agreed(h: GameHost) -> void:
	Roofs.forced = 1
	var firm_there: Firm = sim(h).firm
	firm_there.roofs.state = Roofs.ORDERED
	for part: String in Roofs.PARTS:
		firm_there.bring(str(Roofs.value("parts")[part]["item"]), OutWork.OFFICE)
	RoofDays.settle(sim(h))
	h._rest = {}


func test_micke_gives_up() -> void:
	RaceDay.forced = 1
	Rings.forced = 1
	var h: GameHost = came()
	letter(h)
	answers(h, "price")
	for _day: int in 6:
		last = sim(h).end_day(sim(h).firm.day + 1)
	equal(_other(h)["race"], "no", "nobody answered him")
	check(OtherOne.is_over(sim(h).firm), "and the days go on")


func test_without_the_race_he_does_not_call() -> void:
	RaceDay.forced = 0
	var h: GameHost = came()
	letter(h)
	answers(h, "price")
	equal([_other(h)["race"], (its(h)["calls"] as Dictionary).has("micke")], ["", false], "nobody calls")


## Each line of the pad by itself. "month" is a word elsewhere in a save, and a number here.
func test_every_line_of_the_pad_is_kept() -> void:
	for first: String in ["homes", "shop"]:
		var h: GameHost = came(first)
		letter(h)
		reads(h)
		for line: String in OtherOne._lines(str(_other(h)["who"])) + Array(SpringPrice.FIGURES):
			does(h, WritePadCommand.new(line, 40))
			same(reloaded(h).get_state(), h.get_state(), "%s, %s" % [_other(h)["who"], line])


func test_saved_at_every_point() -> void:
	var h: GameHost = came("shop")
	letter(h)
	var points: Array[Callable] = [func() -> void: pass, func() -> void: reads(h), func() -> void: does(h, WritePadCommand.new("driving", 2000)), func() -> void: figures(h, 24000, 8700),
			func() -> void: calls_up(h, "homes"), func() -> void: calls_up(h, "homes", "first"), func() -> void: goes_on(h, func() -> bool: return bool(_other(h)["bought"]), 12)]
	for i: int in points.size():
		points[i].call()
		same(reloaded(h).get_state(), h.get_state(), "after step %d" % i)
	var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	for bad: Array in [["who", "bank"], ["answer", "perhaps"], ["race", "maybe"], ["once", -9], ["lines", {"roof": 3}], ["said", ["shout"]], ["done", -1]]:
		var wrong: Dictionary = data.duplicate(true)
		wrong["firm"]["spring"]["other"][bad[0]] = bad[1]
		check(not host().load_save(wrong), "%s as %s" % [bad[0], bad[1]])
