extends "res://tests/case_zeb.gd"
## The day Zeb has his exam and Lars-Åke Frid calls the firm. The fault is on the city network's side: a ping says so and blames nobody else, the
## neighbour on the same branch is silent too, and everybody else answers. And what Zeb calls about when Lars-Åke Frid has been helped.

const EXAM := "2008-12-09"
const HIM := "203.0.113.92"
const NEIGHBOUR := "203.0.113.94"
const OTHERS: PackedStringArray = ["203.0.113.91", "203.0.113.93", "203.0.113.95", "203.0.113.1", "198.51.100.10"]
const STEPS: PackedStringArray = ["him", "other", "neighbour", "lamp", "box", "label", "city"]

static var _summer: String = ""
static var _eve: String = ""


func open_it(alone: int = 0) -> void:
	Zeb.forced = 1
	Zeb.autumn_forced = 1
	ZebDays.forced = alone
	ZebAlone.forced = alone
	ZebSame.forced = 0
	ZebAway.forced = 1


func close_it() -> void:
	Zeb.forced = -1
	Zeb.autumn_forced = -1
	ZebDays.forced = -1
	ZebAlone.forced = -1
	ZebSame.forced = -1
	ZebAway.forced = -1


func loaded(save: String) -> GameHost:
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(save) as Dictionary), "the save loads")
	return h


## The autumn goes by without anybody. Zeb's next customer is not until after the New Year, so nothing else comes in between.
func jump(h: GameHost, to: int) -> void:
	h._sim.firm.day = to
	h._sim.firm.zeb.ring_day = GameDate.working_day_from(Zeb.day_named("2009-01-20"))
	h._rest = {}


## The evening before the exam. He has been talked through the summer's customers.
func eve() -> GameHost:
	if _eve == "":
		var made: GameHost = on_phone("two")
		solve(made, WAYS["two"][0])
		does(made, HangUpZebCommand.new("done"))
		_summer = JSON.stringify(made.to_save())
		open_it()
		made = loaded(_summer)
		jump(made, Zeb.day_named(EXAM) - 1)
		_eve = JSON.stringify(made.to_save())
	open_it()
	return loaded(_eve)


func morning(deal: String = "both") -> GameHost:
	var h: GameHost = eve()
	h._sim.firm.zeb.deal = deal
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	return h


func helping(deal: String = "both") -> GameHost:
	var h: GameHost = morning(deal)
	does(h, BoyAnswerCommand.new())
	return h


func boy(h: GameHost) -> Dictionary:
	return h._sim.firm.zeb.boy


func seen_of(h: GameHost) -> Dictionary:
	return ZebAway.snapshot(h._sim).get("boy", {})


func from_here(h: GameHost, target: String) -> Dictionary:
	return ping(h, OutWork.OFFICE_PC if h._sim.place == OutWork.OFFICE else NetworkSim.SENDER, target)


## A ping to somebody whose line is down: it got through our own router and stopped at the city network.
func is_dead(h: GameHost, target: String, label: String) -> void:
	var result: Dictionary = from_here(h, target)
	equal([result["code"], result["fail_device"]], ["HOST_UNREACHABLE", NetworkSim.ISP], label + ": it stops at the city network")
	var hops: Array = result["forward"]
	equal(str((hops[-1] as Dictionary)["key"]), "isp_line_down", label + ": the last step says why")
	check(hops.slice(0, -1).all(func(hop: Dictionary) -> bool: return bool(hop["ok"])), label + ": all of ours did their part")
	check(not (str(result["plain"]) + str(result["text"]) + str(result["title"])).contains("fault"), label + ": and it leaves whose fault it is to the player")
	check(str(result["plain"]).contains("city network") and str(result["plain"]).contains(target), label + ": in plain words: %s" % result["plain"])
	for key: String in ["title", "text", "check", "plain"]:
		check(str(result[key]) != "" and not str(result[key]).contains("{"), "%s: %s is filled in" % [label, key])


func answers(h: GameHost, target: String, label: String) -> void:
	equal(str(from_here(h, target)["code"]), "OK", "%s: %s answers" % [label, target])


func lines_text(h: GameHost) -> String:
	return JSON.stringify(h._sim.firm.lines)


func do_step(h: GameHost, step: String) -> void:
	match step:
		"him":
			from_here(h, HIM)
		"other":
			from_here(h, OTHERS[0])
		"neighbour":
			from_here(h, NEIGHBOUR)
		"city":
			var choice: Array = seen_of(h)["city"]
			if choice.is_empty():
				return  # nothing new is known since they were called the last time
			check(str(choice[0]["text"]) != "", "there is something to say to them")
			var reply: Dictionary = does(h, BoyCityCommand.new(choice[0]["box"]))
			equal(reply["found"], choice[0]["box"] != "", "they find it when they are told which box")
		_:
			does(h, BoyAskCommand.new(step))


# ---------------------------------------------------------------------------

func test_nothing_of_it_while_it_is_shut() -> void:
	var h: GameHost = eve()
	ZebAway.forced = 0
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal([h._sim.firm.zeb.boy, h._sim.firm.zeb.form, ZebAway.snapshot(h._sim)], [{}, {}, {}], "nothing")
	equal(h._sim.firm.clock, h._sim.firm.evening(), "an ordinary evening")
	for command: NetCommand in [BoyAnswerCommand.new(), BoyAskCommand.new("lamp"), BoyCityCommand.new(""), BoyTellCommand.new(), BoySendCommand.new(), BoyFormCommand.new()]:
		refused(h.submit(command), "NOT_YET", command.type_name())
	answers(h, HIM, "shut")
	close_it()


func test_the_commands_can_be_sent() -> void:
	for command: NetCommand in [BoyAnswerCommand.new(), BoyAskCommand.new("lamp"), BoyCityCommand.new("GS-4-07"), BoyTellCommand.new(), BoySendCommand.new(), BoyFormCommand.new()]:
		var data: Dictionary = command.to_dict()
		var again: NetCommand = NetCommand.from_dict(data)
		check(again != null, "%s is known" % command.type_name())
		if again != null:
			equal(again.to_dict(), data, command.type_name())


func test_what_is_on_its_way() -> void:
	eve()
	var h: GameHost = loaded(_summer)
	var both: Array[Dictionary] = ZebAway.waiting(h._sim.firm)
	equal(both.map(func(one: Dictionary) -> int: return int(one["day"])), [Zeb.day_named(EXAM), Zeb.day_named(EXAM)], "both, from the summer on: Zeb calls when the other one has been helped")
	check(not bool(both[0].get("told", false)), "nobody has spoken of the exam yet")
	h = eve()
	both = ZebAway.waiting(h._sim.firm)
	equal([both[0]["day"], both[0].get("told", false)], [Zeb.day_named(EXAM), true], "the day off is in the calendar")
	h = helping()
	equal(ZebAway.waiting(h._sim.firm).map(func(one: Dictionary) -> int: return int(one["day"])), [Zeb.day_named(EXAM) + 1, Zeb.day_named(EXAM) + 1], "he waits for an answer, and then comes the last call")
	check(not h._sim.firm.is_at_the_end(), "and the story is not over")
	close_it()


func test_he_calls_in_the_morning() -> void:
	var h: GameHost = morning()
	equal([boy(h)["state"], h._sim.firm.day, h._sim.firm.clock], ["rings", Zeb.day_named(EXAM), 600], "at ten, on the day of the exam")
	check(ZebAway.takes_day(h._sim.firm), "the day is his")
	refused(h.submit(BoyAskCommand.new("lamp")), "NO_CALL", "he has not been answered")
	refused(h.submit(BoyFormCommand.new()), "NOT_RINGING", "and Zeb has not called")
	does(h, BoyAnswerCommand.new())
	refused(h.submit(BoyAnswerCommand.new()), "NOT_RINGING", "he is answered once")
	refused(h.submit(BoyAskCommand.new("city")), "BAD_VALUE", "the city network is another call", "ask")
	refused(h.submit(BoyTellCommand.new()), "NOT_KNOWN", "nobody knows yet")
	close_it()


func test_the_fault_is_out_there() -> void:
	var h: GameHost = eve()
	var before: String = lines_text(h)
	var asked: Array = Array(OTHERS) + [HIM, NEIGHBOUR]
	for target: String in asked:
		answers(h, target, "the evening before")
	h = helping()
	equal(lines_text(h), before, "the firm keeps nothing about it")
	is_dead(h, HIM, "Lars-Åke")
	equal(boy(h)["seen"], ["him"], "that is kept")
	is_dead(h, NEIGHBOUR, "the neighbour")
	for target: String in OTHERS:
		answers(h, target, "meanwhile")
	equal(boy(h)["seen"], ["him", "neighbour", "other"], "all three, once each")
	check(not bool(h._sim.how_site("driving")["mended"]), "nobody at the driving school gets out")
	for step: String in ["label", "city"]:
		do_step(h, step)
	var told: Dictionary = does(h, BoyTellCommand.new())
	check(str(told["text"]) != "" and not str(told["you"]).contains("{"), "he hears whose fault it is")
	for target: String in asked:
		answers(h, target, "afterwards")
	check(bool(h._sim.how_site("driving")["mended"]), "it works there as before")
	equal(lines_text(h), before, "nothing was changed about any line")
	close_it()


## A cable is out in our own garage: that says nothing about him.
func test_our_own_fault_proves_nothing() -> void:
	var h: GameHost = helping()
	var from: String = OutWork.OFFICE_PC if h._sim.place == OutWork.OFFICE else NetworkSim.SENDER
	var end: String = from + "/eth0"
	does(h, DisconnectCableCommand.new(h._sim.port_at(end).cable_id, end))
	check(str(from_here(h, HIM)["fail_device"]) != NetworkSim.ISP, "it never left")
	equal(boy(h)["seen"], [], "and it shows nothing")
	close_it()


func test_the_steps_in_any_order() -> void:
	var orders: Array = []
	for turn: int in STEPS.size():
		var order: Array = Array(STEPS.slice(turn)) + Array(STEPS.slice(0, turn))
		var back: Array = order.duplicate()
		back.reverse()
		orders.append_array([order, back])
	var start: String = JSON.stringify(helping().to_save())
	for order: Array in orders:
		var h: GameHost = loaded(start)
		for step: String in order:
			do_step(h, step)
		if not (seen_of(h)["city"] as Array).is_empty():
			do_step(h, "city")  # they were called before anybody knew the box
		var money: int = h._sim.firm.money
		var worked: int = h._sim.firm.zeb.worked
		var reply: Dictionary = does(h, BoyTellCommand.new())
		equal([boy(h)["state"], reply["result"], reply["amount"], h._sim.firm.money, h._sim.firm.zeb.worked], ["done", "not_ours", 0, money, worked], "%s" % [order])
		equal([(boy(h)["asked"] as Array).size(), (boy(h)["seen"] as Array).size()], [4, 3], "%s: each of them once" % [order])
	close_it()


func test_the_city_network_wants_a_box() -> void:
	var h: GameHost = helping()
	equal((seen_of(h)["city"] as Array)[0]["box"], "", "nobody knows it")
	equal(seen_of(h)["folder"], {}, "and there is nothing of it in the folder")
	is_dead(h, NEIGHBOUR, "the neighbour")
	for wrong: String in ["", "7", "GS-5-07"]:
		equal(does(h, BoyCityCommand.new(wrong))["found"], false, "'%s' is no box of theirs" % wrong)
	check(not (boy(h)["asked"] as Array).has("city"), "and they have found nothing")
	refused(h.submit(BoyTellCommand.new()), "NOT_KNOWN", "so there is nothing to tell")
	does(h, BoyAskCommand.new("label"))
	equal((seen_of(h)["folder"] as Dictionary).keys(), ["driving", "sewing"], "the label has the branch, and the neighbour is on it")
	equal((seen_of(h)["city"] as Array)[0]["box"], "GS-4-07", "now it can be said")
	check(str((seen_of(h)["city"] as Array)[0]["button"]).begins_with("Call Gästrike Stadsnät") and not str((seen_of(h)["city"] as Array)[0]["button"]).contains("{"), "and the button says to whom")
	check(str(seen_of(h)["folder_text"]).contains(HIM) and str(seen_of(h)["folder_text"]).contains("GS-4-07"), "in words too: %s" % seen_of(h)["folder_text"])
	equal(does(h, BoyCityCommand.new("gs-4-07"))["found"], true, "however it is written")
	refused(h.submit(BoyCityCommand.new("GS-4-07")), "ALREADY", "once is enough")
	close_it()


## Calling them again without the numbers gives other words: what is missing, and not the same answer once more.
func test_the_city_network_says_what_is_missing() -> void:
	var h: GameHost = helping()
	var first: String = str(does(h, BoyCityCommand.new(""))["text"])
	h = loaded(JSON.stringify(h.to_save()))
	var second: String = str(does(h, BoyCityCommand.new(""))["text"])
	check(first != second and second.contains("number") and second.contains("nearby"), "'%s', and then '%s'" % [first, second])
	equal(seen_of(h)["city"], [], "and nobody is sent there again before something more is known")
	equal(str(does(h, BoyCityCommand.new(""))["text"]), second, "a third time")
	do_step(h, "label")
	do_step(h, "neighbour")
	equal(does(h, BoyCityCommand.new("GS-4-07"))["found"], true, "with both they find it")
	close_it()


## Found by a player: he had read out the label, and the city network still asked for the number on it. From there one could only go to and fro
## between the two of them until one hung up on both.
func test_nobody_is_sent_to_and_fro() -> void:
	var h: GameHost = helping()
	do_step(h, "city")
	do_step(h, "lamp")
	do_step(h, "label")
	equal((seen_of(h)["city"] as Array).size(), 1, "with the number there is a reason to call again")
	check(str((seen_of(h)["city"] as Array)[0]["text"]).contains("GS-4-07"), "and it is said: " + str((seen_of(h)["city"] as Array)[0]["text"]))
	var third: String = str(does(h, BoyCityCommand.new(""))["text"])
	check(third.contains("GS-4-07") and not third.contains("grey box") and third.contains("street"), "they ask for somebody else and not for what they have: " + third)
	h = loaded(JSON.stringify(h.to_save()))
	equal([seen_of(h)["city"], seen_of(h)["asks"], seen_of(h)["tell"]], [[], [], ""], "nothing is left on the phone")
	check(str(seen_of(h)["call_back"]) != "", "so the player ends it, with a reason")
	equal(GuideZeb.step(h.get_state()), "zeb_boy_him", "and the card says what to do at the computer")
	do_step(h, "him")
	do_step(h, "other")
	equal(GuideZeb.step(h.get_state()), "zeb_boy_neighbour", "to the one in the same street")
	do_step(h, "neighbour")
	equal((seen_of(h)["city"] as Array)[0]["box"], "GS-4-07", "and then there is something to call about")
	check(str(does(h, BoyCityCommand.new(""))["text"]) != third, "whoever calls without saying it hears something else")
	close_it()


## The box alone is not enough: they ask whether anybody else has it.
func test_the_city_network_asks_for_the_neighbour() -> void:
	var h: GameHost = helping()
	for step: String in ["label", "him"]:
		do_step(h, step)
	equal((seen_of(h)["city"] as Array)[0]["box"], "", "the player cannot say that the neighbour is silent")
	equal(does(h, BoyCityCommand.new("GS-4-07"))["found"], false, "they do not look yet")
	do_step(h, "neighbour")
	do_step(h, "city")
	equal((boy(h)["asked"] as Array), ["label", "city"], "now they have")
	equal([seen_of(h)["send"], seen_of(h)["send_button"]], ["", ""], "and nobody has to go there and look")
	close_it()


## With the box in the folder three things are enough: a ping, the city network and the answer to Lars-Åke.
func test_what_zeb_wrote_down_pays_off() -> void:
	var h: GameHost = on_phone(ZebAlone.ID)
	solve(h, WAYS["alone"][2])
	check(h._sim.firm.zeb.notes.has(ZebAway.OUTSIDE), "he writes down what is outside")
	does(h, HangUpZebCommand.new("done"))
	open_it(1)
	jump(h, Zeb.day_named(EXAM) - 1)
	h = reloaded(h)
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	does(h, BoyAnswerCommand.new())
	var folder: Dictionary = seen_of(h)["folder"]
	equal([folder["driving"]["address"], folder["driving"]["box"]], [HIM, "GS-4-07"], "his box is in the folder")
	equal([folder["sewing"]["address"], folder["sewing"]["box"]], ["203.0.113.98", "GS-4-11"], "and the neighbour, as the shop is now")
	is_dead(h, HIM, "Lars-Åke")
	is_dead(h, "203.0.113.98", "the neighbour")
	equal(boy(h)["seen"], ["him", "neighbour"], "both are kept")
	does(h, BoyCityCommand.new((seen_of(h)["city"] as Array)[0]["box"]))
	does(h, BoyTellCommand.new())
	equal([boy(h)["state"], boy(h)["asked"]], ["done", ["city"]], "nobody had to look for anything")
	answers(h, "203.0.113.98", "afterwards")
	reloaded(h)
	close_it()


func test_a_save_at_every_step() -> void:
	var h: GameHost = reloaded(eve())
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	h = reloaded(h)
	equal([boy(h)["state"], h._sim.firm.clock], ["rings", 600], "he is on the phone")
	does(h, BoyAnswerCommand.new())
	for step: String in STEPS:
		do_step(h, step)
		h = reloaded(h)
		check(ZebAway.is_down(h._sim, "driving") and ZebAway.is_down(h._sim, "sewing"), step + ": both are down")
		check(not ZebAway.is_down(h._sim, "bowling") and not ZebAway.is_down(h._sim, NetworkSim.GARAGE), step + ": and nobody else")
		is_dead(h, HIM, step)
	# Somebody who opens this with the switch off has a line that works, and can go on.
	var save: String = JSON.stringify(h.to_save())
	ZebAway.forced = 0
	check(not ZebAway.is_down(loaded(save)._sim, "driving"), "shut: nothing is down")
	ZebAway.forced = 1
	does(h, BoyTellCommand.new())
	h = reloaded(h)
	answers(h, HIM, "afterwards")
	close_it()


func test_he_is_not_taken_out_of_his_exam() -> void:
	var cost: int = Zeb.cost_of(2)
	equal(cost, 104, "an hour of his")
	for deal: String in ["both", "pay", "free"]:
		var h: GameHost = helping(deal)
		refused(h.submit(BoySendCommand.new()), "AT_SCHOOL", deal + ": his phone is off")
		h._sim.firm.clock = 14 * 60 + 29
		refused(h.submit(BoySendCommand.new()), "AT_SCHOOL", deal + ": a minute too early")
		check(str(seen_of(h)["send_button"]).contains("Zeb"), deal + ": the button says who is called")
		h._sim.firm.clock = 14 * 60 + 30
		var money: int = h._sim.firm.money
		var worked: int = h._sim.firm.zeb.worked
		var owed: Array = h._sim.firm.zeb.owed.duplicate(true)
		var reply: Dictionary = does(h, BoySendCommand.new())
		var is_paid: bool = deal != "free"
		equal([reply["cost"], reply["amount"]], [cost if is_paid else 0, 0], deal + ": ours to pay, and no bill")
		equal([str(reply["jocke"]) != "", str(h._sim.firm._book[-1]["text"]).contains("{"), h._sim.firm._book[-1]["amount"]], [is_paid, false, 0], deal + ": Jocke says what it cost, and the book has a line")
		equal([h._sim.firm.zeb.worked, h._sim.firm.zeb.owed, h._sim.firm.money], [worked + (2 if is_paid else 0), owed, money], deal + ": it comes on the 25th")
		equal([boy(h)["sent"], h._sim.firm.clock], [true, 15 * 60 + 30], deal + ": an hour has gone")
		check(ZebAway.is_down(h._sim, "driving"), deal + ": and it is as dead as before")
		refused(h.submit(BoySendCommand.new()), "ALREADY", deal + ": he has been there")
		h = reloaded(h)
		do_step(h, "neighbour")
		do_step(h, "city")  # he read the label
		does(h, BoyTellCommand.new())
		equal(boy(h)["state"], "done", deal + ": it ends the same way")
	close_it()


func test_nobody_answers_him() -> void:
	var h: GameHost = morning()
	var again: int = int(ZebAway.waiting(h._sim.firm)[0]["day"])
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal([boy(h)["state"], boy(h)["day"], h._sim.firm.day, h._sim.firm.clock], ["rings", again, again, 600], "he calls the next morning")
	check(not bool(seen_of(h)["exam"]), "there is no exam today")
	does(h, BoyAnswerCommand.new())
	refused(h.submit(BoySendCommand.new()), "AT_SCHOOL", "but Zeb is at school")
	close_it()


## The day has gone by in a game that was saved before there was any of this.
func test_the_date_is_past() -> void:
	eve()
	for one: Array in [["2008-12-10", "2008-12-11"], ["2008-12-12", "2008-12-15"], ["2008-12-19", "2009-01-12"]]:
		var h: GameHost = loaded(_summer)
		jump(h, Zeb.day_named(one[0]))
		equal(ZebAway.waiting(h._sim.firm).map(func(it: Dictionary) -> int: return int(it["day"])), [Zeb.day_named(one[1]), Zeb.day_named(one[1])], "from %s" % one[0])
	var h: GameHost = loaded(_summer)
	jump(h, Zeb.day_named("2008-12-10"))
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal([boy(h)["state"], seen_of(h)["exam"]], ["rings", false], "he calls on an ordinary day at school")
	close_it()


## Something else has the day: his customer is on the phone when the morning comes.
func test_the_day_is_taken() -> void:
	var h: GameHost = eve()
	h._sim.firm.day = Zeb.day_named(EXAM)
	h._sim.firm.zeb.mum = {"state": "rings", "day": h._sim.firm.day, "choice": "", "until": -1, "test_day": -1, "passed": false}
	equal(ZebAway.new_day(h._sim), [] as Array[Dictionary], "nobody else calls")
	equal([boy(h)["state"], boy(h)["day"]], ["waits", Zeb.day_named(EXAM) + 1], "he waits for the next day at school")
	h._sim.firm.zeb.mum = {}
	h._sim.firm.day += 1
	equal(ZebAway.new_day(h._sim).map(func(event: Dictionary) -> String: return str(event["type"])), ["boy_rings"], "and calls then")
	close_it()


## Nobody tells him anything. The others on the branch have called the city network, and it is mended without us.
func test_it_is_left_lying() -> void:
	var h: GameHost = helping()
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal([boy(h)["state"], h._sim.firm.clock], ["open", h._sim.firm.evening()], "he still waits")
	is_dead(h, HIM, "the next evening")
	for turn: int in 4:
		if str(boy(h)["state"]) == "done":
			break
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal([boy(h)["state"], h._sim.firm.day], ["done", GameDate.add_working_days(Zeb.day_named(EXAM), 3)], "three working days")
	answers(h, HIM, "mended")
	close_it()


## Whoever goes home first hears another day than this evening, and it is the day it really comes back.
func test_the_words_on_a_later_day() -> void:
	for found_first: bool in [false, true]:
		var h: GameHost = helping()
		for step: String in ["label", "neighbour"]:
			do_step(h, step)
		if found_first:
			check(str(does(h, BoyCityCommand.new("GS-4-07"))["text"]).contains("this evening"), "the same day")
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
		if not found_first:
			var city: String = str(does(h, BoyCityCommand.new("GS-4-07"))["text"])
			check(city.contains("Tuesday 9 December") and city.contains("Friday 12 December") and not city.contains("this evening") and not city.contains("{"), "the city network: " + city)
		check(not str(h.submit(BoyCityCommand.new("GS-4-07"))["text"]).contains("this evening"), "asked again")
		var left: GameHost = loaded(JSON.stringify(h.to_save()))
		var you: String = str(does(h, BoyTellCommand.new())["you"])
		check(you.contains("Friday 12 December") and not you.contains("this evening"), "what Lars-Åke is told: " + you)
		while str(boy(left)["state"]) == "open" and left._sim.firm.day < Zeb.day_named("2008-12-20"):
			does(left, EndDayCommand.new(left._sim.firm.day + 1))
		equal(left._sim.firm.day, Zeb.day_named("2008-12-12"), "and that is the day")
	close_it()


## What is said afterwards goes by whether Zeb was there, and by what was known when he went.
func test_the_words_when_zeb_has_been_there() -> void:
	var said: Dictionary = {}
	for known: bool in [false, true]:
		var h: GameHost = helping()
		do_step(h, "neighbour")
		if known:
			do_step(h, "label")
			do_step(h, "city")
		h._sim.firm.clock = 15 * 60
		said[known] = str(does(h, BoySendCommand.new())["jocke"])
		if not known:
			do_step(h, "city")
		check(str(does(h, BoyTellCommand.new())["text"]).contains("when he was here"), "Lars-Åke has met him")
	check(said[false].contains("find out first") and not said[true].contains("find out first"), "Jocke knows what was known: %s" % said)
	var alone: GameHost = helping()
	for step: String in ["label", "neighbour", "city"]:
		do_step(alone, step)
	check(not str(does(alone, BoyTellCommand.new())["text"]).contains("when he was here"), "nobody was there")
	close_it()


func test_the_box_is_not_looked_for_twice() -> void:
	for one: Array in [["lamp", ["label"], "zeb_boy_label"], ["label", ["lamp"], "zeb_boy_him"], ["box", ["lamp", "label"], "zeb_boy_lamp"]]:
		var h: GameHost = helping()
		do_step(h, one[0])
		equal((seen_of(h)["asks"] as Array).map(func(ask: Dictionary) -> String: return str(ask["id"])), one[1], "%s: what is left to ask" % one[0])
		equal(GuideZeb.step(h.get_state()), one[2], "%s: and what Jocke wants next can be asked" % one[0])
	close_it()


## Zeb calls about the last thing when Lars-Åke has been helped, and not before.
func test_he_calls_when_the_other_one_is_helped() -> void:
	var h: GameHost = helping()
	refused(h.submit(BoyFormCommand.new()), "NOT_RINGING", "Lars-Åke waits for an answer")
	var waits: GameHost = loaded(JSON.stringify(h.to_save()))
	does(waits, EndDayCommand.new(waits._sim.firm.day + 1))
	equal(boy(waits)["state"], "open", "nobody has told him anything")
	refused(waits.submit(BoyFormCommand.new()), "NOT_RINGING", "and the next evening Zeb has not called either")
	for step: String in ["label", "neighbour", "city"]:
		do_step(h, step)
	does(h, BoyTellCommand.new())
	check(not h._sim.firm.is_at_the_end(), "something is still to come")
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal([h._sim.firm.zeb.form, h._sim.firm.clock], [{"state": "rings", "day": Zeb.day_named(EXAM) + 1}, h._sim.firm.evening()], "the evening after")
	h = reloaded(h)
	equal((ZebAway.snapshot(h._sim)["form"] as Dictionary)["shop"], {}, "the drawing is not in the folder yet")
	var kept: Array = h._sim.firm.zeb.notes
	h._sim.firm.zeb.notes = ["cables", "typed"]
	var told: String = "\n".join(PackedStringArray((ZebAway.snapshot(h._sim)["form"] as Dictionary)["lines"]))
	check(told.contains("the two things you wanted, whats plugged in where and the addresses."), "he says which two: " + told)
	h._sim.firm.zeb.notes = kept
	# Nobody answers him that week, not on the Friday either, so he calls on the Monday.
	var later: GameHost = loaded(JSON.stringify(h.to_save()))
	while later._sim.firm.day < Zeb.day_named("2008-12-12"):
		does(later, EndDayCommand.new(later._sim.firm.day + 1))
	equal(later._sim.firm.zeb.form, {"state": "rings", "day": Zeb.day_named("2008-12-12")}, "every evening")
	does(later, EndDayCommand.new(Zeb.day_named("2008-12-15")))
	equal(later._sim.firm.zeb.form, {"state": "rings", "day": Zeb.day_named("2008-12-15")}, "again on the next working day")
	does(h, BoyFormCommand.new())
	refused(h.submit(BoyFormCommand.new()), "NOT_RINGING", "once")
	h = reloaded(h)
	equal(h._sim.firm.zeb.form["state"], "done", "that was it")
	check(str((ZebAway.snapshot(h._sim)["form"] as Dictionary)["shop"]["id"]) != "", "and it hangs in the folder")
	equal(ZebAway.waiting(h._sim.firm), [] as Array[Dictionary], "nothing more is on its way")
	close_it()
