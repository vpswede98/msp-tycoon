extends "res://tests/case_phone.gd"
## The week with the phone: the letter, the night, every answer and none, and what the network says. See PhoneWeek and PhoneNight.


func test_the_letter() -> void:
	var h: GameHost = week()
	var its_day: Dictionary = GameDate.of(h._sim.firm.day)
	equal([int(its_day["day"]), int(its_day["month"]), GameDate.weekday_of(h._sim.firm.day)], [6, 3, 4], "it comes on Friday 6 March")
	equal(GameDate.short_text(int(phone(h)["night_day"])), "20 March", "two weeks before the night")
	check(Guide.step(h.get_state()) != "phone_rota" and not JSON.stringify(firm(h)["rest"]).contains("letter"), "nobody says that it has come")
	refused(h.submit(ReadLetterCommand.new("street")), "SPRING_LETTER_AT_OFFICE", "it lies in the office")
	go(h, "office")
	var letter: Dictionary = does(h, ReadLetterCommand.new("street"))
	check(" ".join(PackedStringArray(letter["lines"])).contains("between 1 and 5 in the morning on 21 March"), "what it says")
	equal([bool(phone(h)["letter_read"]), bool(phone(h)["opened"])], [true, true], "and it has been read")
	for command: NetCommand in [PhoneNightCommand.new("wait"), PhoneSayCommand.new("bye")]:
		refused(h.submit(command), "PHONE_NOT_NIGHT", "nothing of the night yet")
	refused(h.submit(PhoneRotaCommand.new("player")), "PHONE_NO_PAPER", "nor a paper")


func test_off_there_is_nothing() -> void:
	var h: GameHost = done()
	SpringJob.forced = 0
	equal(phone(h), {}, "no state")
	evenings_until(h, func() -> bool: return h._sim.firm.day >= GameDate.day_of(2009, 3, 24), "the day after")
	equal(phone(h), {}, "and none of it comes")


func test_it_begins_when_the_player_goes_home() -> void:
	var h: GameHost = night()
	equal([time(h), seen(h)["caller"], seen(h)["card"], Guide.step(h.get_state())], ["22:50", "NO NAME", "rings", "phone_night"], "ten to eleven, and it rings")
	refused(h.submit(GoCommand.new("office")), "NIGHT", "nobody drives anywhere")
	refused(h.submit(PhoneNightCommand.new("wait")), "PHONE_RINGS", "not before it is answered")
	refused(h.submit(PhoneNightCommand.new("sing")), "PHONE_CANT", "nor that", "what")
	refused(h.submit(PhoneSayCommand.new("wrong")), "PHONE_SILENT", "nobody is there yet")
	check(int(firm(h)["rest"]["day"]) >= PhoneWeek.monday(h._sim.firm), "home leads past the weekend: " + str(firm(h)["rest"]["text"]))


## He gets the two numbers right only when somebody says what is wrong with them.
func test_the_old_man() -> void:
	var h: GameHost = night()
	act(h, "answer")
	equal(can_say(h), ["outboard", "wrong"], "two things to say")
	check(tells(h, ["outboard"]).contains("bathtub"), "he explains")
	tells(h, ["wrong"])
	act(h, "wait")
	equal([time(h), str(phone(h)["rings"])], ["22:54", "rune_second"], "again after four minutes")
	var said: Array = act(h, "answer")["says"]
	var his: String = str(PhoneWeek.value("his_note"))
	var ours: String = str(PhoneWeek.value("number"))
	check(str(said[1]["text"]).contains(his), "he says what he dialled")
	equal([his.left(-2), his.right(1) + his.substr(his.length() - 2, 1)], [ours.left(-2), ours.right(2)], "the last two have changed places")
	tells(h, ["missing", "other"])
	refused(h.submit(PhoneSayCommand.new("missing")), "UNKNOWN_LINE", "once", "line")
	check(tells(h, ["swapped"]).contains("Good night"), "Rune gets his call")
	equal(phone(h)["rune"], "told", "and it is known")
	act(h, "wait")
	equal([time(h), str(phone(h)["rings"])], ["01:20", "first"], "then nobody before twenty past one")


func test_he_can_be_left_alone() -> void:
	for way: String in ["let_ring", "hang_up", "no_rune"]:
		var h: GameHost = night()
		for _time: int in 2:
			if way == "let_ring":
				act(h, way)
			else:
				act(h, "answer")
				if way == "no_rune" and can_say(h).has(way):
					tells(h, [way])
				else:
					act(h, "hang_up")
			act(h, "wait")
		equal([time(h), str(phone(h)["rings"]), phone(h)["rune"]], ["01:20", "first", ""], way + ": he calls twice and no more")


func test_down_in_the_street_and_back_before_four() -> void:
	var h: GameHost = night()
	to_third(h)
	equal([time(h), seen(h)["caller"], seen(h)["dark"]], ["03:45", "SIPPBACKEN", true], "a quarter to four")
	act(h, "answer")
	equal(can_say(h), ["find_out", "soon", "morning", "write_no", "write_yes"], "nobody knows what it is yet")
	tells(h, ["find_out"])
	equal([time(h), seen(h)["card"], seen(h)["task"]], ["03:47", "promised", "Call the night nurse back before four"], "what has been promised")
	refused(h.submit(PhoneNightCommand.new("street")), "PHONE_CANT", "not in bed", "what")
	refused(h.submit(PhoneNightCommand.new("man")), "PHONE_NOBODY_THERE", "nor from here")
	down(h)
	act(h, "man")
	equal(can_say(h), ["letter", "long", "coffee", "bye"], "what there is to ask him")
	var heard: String = tells(h, ["letter", "long", "drops", "coffee", "bye"])
	check(heard.contains("Twenty past four. Half past, if he drops it again."), "the one thing worth knowing")
	equal(h._sim.firm.clock < GameDate.in_the_night("04:00"), true, "all of it fits before four: " + time(h))
	act(h, "back")
	equal(can_say(h).slice(0, 2), ["what", "half_past"], "now it is known")
	tells(h, ["what", "half_past", "write_no", "bye"])
	equal([phone(h)["told"], phone(h)["writes"], seen(h)["card"], seen(h)["can_back"]], [["what", "when", "write"], "no", "answered", false], "she has had all three")
	act(h, "wait")
	equal([time(h), seen(h)["dark"]], ["04:26", false], "the lamp goes out")
	check(can_man(h) == ["coffee", "bye"] or can_man(h) == ["bye"], "he has no more to say")
	act(h, "wait")
	equal([time(h), seen(h)["over"], seen(h)["card"]], ["05:00", true, "over"], "light")
	var events: Array = to_monday(h)
	check(h._sim.firm.day >= PhoneWeek.monday(h._sim.firm), "the Monday or later: " + str(GameDate.of(h._sim.firm.day)["text"]))
	equal(phone(h)["stage"], "monday", "and nobody has written on the paper")
	equal(events.any(func(one: Dictionary) -> bool: return str(one["type"]) == "phone_rota"), GuidePhone.is_for_today(h.get_state()), "it is told of when it is one of this evening's things")
	equal(PhoneRota.how_it_went(phone(h)), "right", "and it is said that it went well")


func can_man(h: GameHost) -> Array:
	act(h, "man")
	var out: Array = can_say(h)
	tells(h, ["bye"])
	return out


## Whoever goes down after the first call knows it before anybody asks.
func test_down_before_she_calls() -> void:
	var h: GameHost = night()
	to_first(h)
	act(h, "answer")
	tells(h, ["night"])
	down(h)
	act(h, "man")
	tells(h, ["long", "bye"])
	act(h, "wait")
	equal([time(h), str(phone(h)["rings"]), seen(h)["card"]], ["03:45", "third", "rings_street"], "she calls while the player is in the street")
	act(h, "answer")
	tells(h, ["what", "half_past", "write_no", "bye"])
	act(h, "wait")
	act(h, "home")
	to_monday(h)
	equal([PhoneRota.how_it_went(phone(h)), phone(h)["promised_at"]], ["at_once", -1], "an answer at once")


func test_whoever_read_the_letter_knows() -> void:
	var h: GameHost = night("homes", "malin", true)
	to_third(h)
	act(h, "answer")
	equal(can_say(h)[1], "knew", "one more thing to say")
	tells(h, ["knew", "write_no", "bye"])
	equal([phone(h)["told"], phone(h)["again_at"]], [["when", "what", "write"], -1], "all of it")
	act(h, "wait")
	equal(time(h), "04:26", "and nobody calls again")


## A time that isn't the man's gives another call at that time.
func test_a_wrong_time() -> void:
	var h: GameHost = night()
	to_third(h)
	act(h, "answer")
	tells(h, ["soon", "write_no", "bye"])
	act(h, "wait")
	equal([time(h), str(phone(h)["rings"])], ["03:57", "again_soon"], "ten minutes later")
	act(h, "answer")
	tells(h, ["dont_know"])
	equal(phone(h)["writes"], "yes", "then she writes")
	act(h, "wait")
	equal(time(h), "04:26", "and lets the phone be")
	to_monday(h)
	equal(PhoneRota.how_it_went(phone(h)), "all_homes", "eleven pages")


## She has begun to write, and is then told that the home is back: nobody writes all eleven pages after that.
func test_told_that_it_is_over() -> void:
	var its: Dictionary = {"hit": true, "why": "line", "who": "homes", "calls": [{"who": PhoneNight.ABOUT_IT[0], "said": "find_out"}], "writes": "yes", "when": "", "promised_at": -1}
	equal(PhoneRota.how_it_went(its), "all_homes", "she wrote until it was over")
	its["when"] = "is_back"
	equal(PhoneRota.how_it_went(its), "at_once", "she could stop")
	its["promised_at"] = 240
	equal(PhoneRota.how_it_went(its), "right", "and it had been promised")


## In bed until four: she calls, and has begun.
func test_a_promise_that_is_not_kept() -> void:
	var h: GameHost = night()
	to_third(h)
	act(h, "answer")
	tells(h, ["find_out"])
	act(h, "wait")
	equal([time(h), str(phone(h)["rings"])], ["04:00", "again"], "at four")
	check(str((act(h, "answer")["says"] as Array)[0]["text"]).contains("I've begun to write"), "calm, and on page two")
	check(tells(h, ["write_no"]).contains("can go in the bin"), "she can stop")
	check(tells(h, ["bye"]) != "", "good night")


## Every answer, and none, to each of the calls, from the state itself: whatever is said the night ends, nothing is said twice in the same words, and the weekend is over.
func test_every_way_through_ends() -> void:
	for first: String in ["homes", "shop"]:
		for reads: bool in [false, true]:
			var start: String = JSON.stringify(night(first, "malin", reads).to_save())
			for draw: int in 40:
				var h: GameHost = host()
				check(h.load_save(JSON.parse_string(start) as Dictionary), "it loads")
				var dice := RandomNumberGenerator.new()
				dice.seed = draw
				var way: PackedStringArray = []
				var steps: int = 0
				while PhoneNight.is_on(h._sim.firm) and steps < 120:
					steps += 1
					var can: Array = []
					for line: String in can_say(h):
						can.append(PhoneSayCommand.new(line))
					for what: String in PhoneNight.DOES:
						var one := PhoneNightCommand.new(what)
						if bool(one.validate(h._sim)["ok"]):
							can.append(one)
					if can.is_empty():
						can.append(EndDayCommand.new())
					var command: NetCommand = can[dice.randi() % can.size()]
					way.append(str(command.to_dict().values()[-1]))
					var before: int = h._sim.firm.clock
					var reply: Dictionary = h.submit(command)
					if not bool(reply["ok"]) or (PhoneNight.is_on(h._sim.firm) and h._sim.firm.clock < before):
						check(false, "%s %s: %s" % [first, way, reply])
						break
					for said: Dictionary in reply.get("says", []):
						if str(said["text"]).contains("{") or str(said["text"]) == "":
							check(false, "a whole sentence: %s" % [said])
					if draw % 8 == 0 and PhoneNight.is_on(h._sim.firm):
						var again: GameHost = host()
						if not again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary):
							check(false, "a save in the middle: %s" % [way])
							break
						h = again
					if steps == 119:
						does(h, EndDayCommand.new())
				check(not PhoneNight.is_on(h._sim.firm) and h._sim.firm.day >= PhoneWeek.monday(h._sim.firm), "%s %d ends, on the Monday or later: %s" % [first, draw, way])


func test_nobody_answers_at_all() -> void:
	for first: String in ["homes", "shop"]:
		var h: GameHost = night(first)
		to_monday(h)
		equal([h._sim.firm.day >= PhoneWeek.monday(h._sim.firm), phone(h)["stage"], PhoneRota.how_it_went(phone(h))], [true, "monday", "nobody"], first + ": it ends, and it is said afterwards")
		check(PhoneRota.said_on_monday(h._sim.firm).begins_with({"homes": "The night nurse", "shop": "Sixten Lagerlund"}[first] + " called the first night you had the phone, and nobody answered."), first + ": by name: " + PhoneRota.said_on_monday(h._sim.firm))
		equal((phone(h)["calls"] as Array).map(func(one: Dictionary) -> String: return str(one["who"])), ["rune_first", "rune_second", "first", "third", "third_again"], first + ": who has called")
		does(h, EndDayCommand.new())


func test_he_calls_from_his_kitchen() -> void:
	var h: GameHost = night("shop")
	to_first(h)
	check(str((act(h, "answer")["says"] as Array)[0]["text"]).contains("Lagerlund"), "Sixten Lagerlund")
	tells(h, ["ask", "asked_what", "night"])
	act(h, "wait")
	equal([time(h), str(phone(h)["rings"])], ["03:45", "third"], "his too")
	var text: String = " ".join(PackedStringArray((act(h, "answer")["says"] as Array).map(func(one: Dictionary) -> String: return str(one["text"]))))
	check(text.contains("Bergen"), "a man in Bergen")
	check(text.begins_with("Lagerlund. I said that I wouldn't do it again."), "he did say so: " + text)
	tells(h, ["find_out"])


## Only whoever has said good night has said that they won't call.
func test_what_was_said_before_good_night() -> void:
	for first: String in ["homes", "shop"]:
		var promise: String = "I said that I wouldn't"
		for way: String in ["night", "let_ring", "hang_up"]:
			var h: GameHost = night(first)
			to_first(h)
			if way == "let_ring":
				act(h, "let_ring")
			else:
				act(h, "answer")
				if way == "night":
					tells(h, ["night"])
				else:
					act(h, "hang_up")
			act(h, "wait")
			equal([time(h), str(phone(h)["rings"])], ["03:45", "third"], "%s, %s: a quarter to four" % [first, way])
			var says: Array = act(h, "answer")["says"]
			equal(str(says[0]["text"]).contains(promise), way == "night", "%s, %s: %s" % [first, way, says[0]["text"]])
			equal(says.size(), 3, "%s, %s: and then what it is about" % [first, way])
			equal(seen(h)["says"], says, "%s, %s: the same when it is looked at again" % [first, way])


## He doesn't say twenty past four when it is.
func test_what_the_man_says_depends_on_the_hour() -> void:
	for hour: String in ["04:14", "04:15", "04:22"]:
		var h: GameHost = night()
		to_third(h)
		act(h, "answer")
		tells(h, ["morning", "write_no", "bye"])
		down(h)
		h._sim.firm.clock = GameDate.in_the_night(hour)
		act(h, "man")
		var heard: String = tells(h, ["long"])
		equal([heard.contains("Twenty past four"), heard.contains("Any minute now")], [hour == "04:14", hour != "04:14"], "%s: %s" % [hour, heard])
		check((phone(h)["found"] as Array).has("when") and can_say(h).has("drops"), hour + ": it is known, and there is more to ask")


func test_nobody_has_us() -> void:
	spring_opened()
	var h: GameHost = on("letters", "nobody")
	answers_letters(h, "no", "no")
	# From the letters on 7 January it is 77 evenings.
	evenings_until(h, func() -> bool: return h._sim.firm.day >= GameDate.day_of(2009, 3, 25), "the week after", 80)
	equal(phone(h), {}, "nothing mentions it")


# ---------------------------------------------------------------------------
# Who has the phone

## In the office on the first evening after the night that has something in it, the Monday or later. Nobody has written on the paper.
func _on_monday(first: String = "homes", who: String = "malin") -> GameHost:
	var h: GameHost = night(first, who)
	to_monday(h)
	refused(h.submit(PhoneRotaCommand.new("player")), "PHONE_PAPER_AT_OFFICE", "it hangs in the office")
	go(h, "office")
	equal(GuidePhone.step(h.get_state()), "phone_rota", "it is there to be written on, whatever else the card says first")
	return h


func _lines(h: GameHost, text: String) -> Array:
	return (firm(h)["book"] as Array).filter(func(line: Dictionary) -> bool: return str(line["text"]).contains(text)).map(func(line: Dictionary) -> int: return int(line["amount"]))


func _to(h: GameHost, month: int, day: int) -> void:
	evenings_until(h, func() -> bool: return h._sim.firm.day >= GameDate.day_of(2009, month, day), "%d/%d" % [day, month])


func test_each_name_on_the_paper() -> void:
	for who: String in ["player", "staff", "jocke", "nobody"]:
		var h: GameHost = _on_monday()
		var paper: Dictionary = its(h)["phone"]["paper"]
		equal((paper["days"] as Array).map(func(one: Dictionary) -> String: return str(one["name"])), ["You", "You", "You", "You", "You", "You", "You"], "seven times")
		for option: Dictionary in paper["options"]:
			check(str(option["cost"]) != "" and not (str(option["cost"]) + str(option["says"])).contains("{"), "%s says what it costs" % option["id"])
			check(str(option["writes"]) != "", "%s has a name to write" % option["id"])
			if str(option["id"]) == "nobody":
				check(str(option["cost"]).contains("300 kr"), "what is lost is said before it is chosen: " + str(option["cost"]))
		equal(str(paper["struck"]), "", "nothing is crossed out yet")
		refused(h.submit(PhoneRotaCommand.new("zeb")), "PHONE_NOT_ZEB", "he is sixteen", "who")
		var took: String = str(does(h, PhoneRotaCommand.new(who))["text"])
		check(took != "" and not took.contains("{"), who + " has something to say: " + took)
		check(who != "nobody" or took.contains("300 kronor"), "the same money as in the cost: " + took)
		paper = its(h)["phone"]["paper"]
		var written: String = {"player": "You", "staff": "Malin", "jocke": "Jocke", "nobody": "Nobody"}[who]
		equal([str(paper["days"][0]["name"]), str(paper["days"][6]["name"]), str(paper["struck"])], [written, written, "" if who == "player" else "You"], who + ": the paper as it hangs there")
		refused(h.submit(PhoneRotaCommand.new(who)), "PHONE_SAME_NAME", "it is there", "who")
		check(Guide.step(h.get_state()) != "phone_rota", "it is decided")
		var written_on: int = int(phone(h)["rota_day"])
		_to(h, 4, 27)
		equal(_lines(h, "The phone at night"), [-2800] if who == "staff" else [], who + ": two weeks in April")
		equal(_lines(h, "nobody answers after ten"), ([-300, -300] if written_on < GameDate.day_of(2009, 3, 25) else [-300]) if who == "nobody" else [], "%s: what is taken off, written on %s" % [who, GameDate.of(written_on)["text"]])
		equal(bool(phone(h)["mentioned"]), who == "jocke", who + ": a customer mentions him once")
		equal(phone(h)["rota"], who, "it holds until it is changed there")


## It lies there afterwards too, for whoever wants to know what it said.
func test_the_letter_after_the_night() -> void:
	var h: GameHost = _on_monday()
	does(h, ReadLetterCommand.new("street"))
	equal([bool(phone(h)["opened"]), bool(phone(h)["letter_read"])], [true, false], "open, and it was not read in time")


func test_whoever_leaves_leaves_the_phone() -> void:
	var h: GameHost = _on_monday()
	does(h, PhoneRotaCommand.new("staff"))
	h._sim.firm.staff.hired = ""
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal(phone(h)["rota"], "player", "it is the player's again")


func test_with_nobody_employed() -> void:
	var h: GameHost = _on_monday("shop", "nobody")
	check(not (its(h)["phone"]["paper"]["options"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == "staff"), "no such line on the paper")
	refused(h.submit(PhoneRotaCommand.new("staff")), "PHONE_NO_SUCH_NAME", "and no such name", "who")


# ---------------------------------------------------------------------------
# What the network says

func test_only_the_network_decides() -> void:
	var h: GameHost = friday()
	var before: String = JSON.stringify(h.to_save())
	equal(PhoneWeek.who_notices(h._sim), {"hit": true, "why": "line"}, "one line, and it is dark")
	equal(JSON.stringify(h.to_save()), before, "nothing is left behind by asking")
	# The same question with nothing cut. It is the server that asks, and nobody can sit down at that one and send a ping.
	check(PhoneWeek._gets_out(h._sim), "and the line is there")


## The shop is looked for at the address its name leads to, and that is in our garage.
func test_the_shop_is_asked_for_by_its_name() -> void:
	var h: GameHost = friday("shop")
	check(ShopDay.is_over(h._sim.firm), "the two shops had moved before the letter came")
	equal(PhoneWeek.who_notices(h._sim), {"hit": true, "why": "line"}, "with the street dark nobody finds it")
	check(PhoneWeek._is_shop_found(h._sim), "and otherwise it is there")


# ---------------------------------------------------------------------------
# Other people's days

func test_it_keeps_off_the_days_of_others() -> void:
	var h: GameHost = week()
	var firm_now: Firm = h._sim.firm
	var night_day: int = int(phone(h)["night_day"])
	for day: int in range(night_day, night_day + 4):
		check(PhoneWeek.holds(firm_now, day), "%s is taken" % GameDate.of(day)["text"])
	check(March._is_taken(firm_now, night_day + 3), "neither of March's Mondays begins on the one with the paper")
	check(March._is_taken(firm_now, night_day - 4), "nor has its second Monday there")
	check(not PhoneWeek.holds(firm_now, night_day + 4), "the day after it is free")
	for day: int in [night_day, night_day + 3]:
		var bag: int = Bill.bag_day(firm_now, day)
		check(bag == -1 or not PhoneWeek.holds(firm_now, bag), "nobody comes with a bag of post on %s" % GameDate.of(day)["text"])


func test_the_letter_waits_for_a_free_weekend() -> void:
	var h: GameHost = week()
	var firm_now: Firm = h._sim.firm
	var night_day: int = int(phone(h)["night_day"])
	firm_now.spring.phone = {}
	firm_now.spring.march = {}
	check(PhoneWeek.is_free(firm_now, night_day), "nobody has the Friday or the Monday")
	firm_now.spring.march = March.blank().merged({"day": night_day - 4, "change_day": night_day + 3}, true)
	check(not PhoneWeek.is_free(firm_now, night_day), "March has the Monday")
	check(PhoneWeek.is_free(firm_now, night_day + 7), "the week after is free")
	firm_now.spring.march = {}
	check(not PhoneWeek.is_free(firm_now, GameDate.day_of(2009, 5, 22)), "a Monday that is a 25th has the month's page")


## A firm that comes late to it: the letter has not come on 3 April 2009, and Race day can be played.
func _late() -> GameHost:
	Rings.forced = 1
	RaceDay.forced = 1
	var h: GameHost = week()
	var firm_now: Firm = h._sim.firm
	firm_now.spring.phone = {}
	firm_now.spring.march = {}
	firm_now.day = GameDate.day_of(2009, 4, 3)
	return h


## Only the letter, one day after the other.
func _until_the_letter(h: GameHost) -> void:
	var out: Array[Dictionary] = []
	for _day: int in WAITED:
		PhoneWeek.new_day(h._sim, out)
		if PhoneWeek.is_on(h._sim.firm):
			return
		h._sim.firm.day += 1
	check(false, "the letter never comes")


func _no_race() -> void:
	Rings.forced = -1
	RaceDay.forced = -1


func test_race_day_was_told_first() -> void:
	var h: GameHost = _late()
	var firm_now: Firm = h._sim.firm
	check(PhoneWeek.is_free(firm_now, GameDate.day_of(2009, 4, 17)), "without a race the letter comes the same day")
	RaceDay.told(h._sim, true)
	var race: int = RaceDay.taken(firm_now)
	equal(GameDate.of(race)["text"], GameDate.of(GameDate.day_of(2009, 4, 18))["text"], "the first Saturday there is")
	check(not PhoneWeek.is_free(firm_now, race - 1), "nobody is up the night before it")
	_until_the_letter(h)
	check(not PhoneWeek.holds(firm_now, race) and not PhoneWeek.holds(firm_now, race + 2), "the letter waits for another weekend: " + str(GameDate.of(int(phone(h)["night_day"]))["text"]))
	check(int(phone(h)["night_day"]) > race, "after the race")
	check(GameDate.is_working_day(int(phone(h)["letter_day"])), "and it comes on a day with post")
	_no_race()


func test_the_letter_came_before_race_day() -> void:
	for yes: bool in [true, false]:
		var h: GameHost = _late()
		var firm_now: Firm = h._sim.firm
		_until_the_letter(h)
		equal(GameDate.of(int(phone(h)["night_day"]))["text"], GameDate.of(GameDate.day_of(2009, 4, 17))["text"], "the night before the first Saturday Micke could have")
		RaceDay.told(h._sim, yes)
		var race: int = firm_now.race.day
		check(race > PhoneWeek.monday(firm_now), "the race waits until the weekend with the phone is over: " + str(GameDate.of(race)["text"]))
		check(not PhoneWeek.holds(firm_now, race - 1), "nor is the evening before it taken")
		# The weekend is taken by the phone itself, so it is asked without it: would the letter still come today?
		var its_own: Dictionary = firm_now.spring.phone
		firm_now.spring.phone = {}
		check(PhoneWeek.is_free(firm_now, int(its_own["night_day"])), "and neither is in the way of the other")
		firm_now.spring.phone = its_own
		var again: GameHost = host()
		check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads")
		equal([again._sim.firm.race.day, int(phone(again)["night_day"])], [race, int(phone(h)["night_day"])], "with both dates as they were")
		_no_race()


## Micke tries again on the next working day, but not in the weekend with the phone.
func test_micke_does_not_call_in_that_weekend() -> void:
	var h: GameHost = _late()
	var firm_now: Firm = h._sim.firm
	_until_the_letter(h)
	firm_now.spring.other = OtherOne.blank().merged({"who": SpringJob.SHOP, "day": firm_now.day, "answer": OtherOne.NO, "race": OtherOne.RINGS}, true)
	var called: Array[Dictionary] = []
	for day: int in [int(phone(h)["night_day"]), PhoneWeek.monday(firm_now)]:
		firm_now.day = day
		OtherOne.new_day(h._sim, called)
		equal([called.size(), int(firm_now.spring.other["tries"])], [0, 0], "nobody calls, and it does not count as a try: " + str(GameDate.of(day)["text"]))
	firm_now.day = PhoneWeek.monday(firm_now) + 1
	OtherOne.new_day(h._sim, called)
	equal(called.map(func(one: Dictionary) -> String: return str(one["type"])), ["race_calls"], "on Tuesday he does")
	_no_race()


func _notification(what: int) -> void:
	super(what)
	# Nothing of its own can be called any more when it is let go, so this is _no_race() written out.
	if what == NOTIFICATION_PREDELETE:
		Rings.forced = -1
		RaceDay.forced = -1
