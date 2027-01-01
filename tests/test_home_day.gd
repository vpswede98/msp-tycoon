extends "res://tests/case_home_day.gd"
## The day at Sippbacken as a player meets it: when it comes and when it does not, the drive there and home, who is there and what they say, what there is to look
## at, her round, the pad and the bill.


func _date(h: GameHost) -> String:
	return str(firm(h)["date"]["text"])


func _events(reply: Dictionary) -> Array:
	return (reply["events"] as Array).map(func(one: Dictionary) -> String: return str(one["type"]))


# ---------------------------------------------------------------------------
# When it comes

func test_it_comes_five_working_days_after_the_envelopes() -> void:
	var h: GameHost = on("over")
	var ahead: Array[Dictionary] = SpringDays.waiting(h._sim.firm)
	equal(str(GameDate.of(int(ahead[0]["day"]))["text"]), "Wednesday 28 January", "it stands in the calendar")
	equal(SpringDays.taken(h._sim.firm).size(), 2, "and nobody else gets that day or the one after")
	until_morning(h)
	equal([_date(h), clock(h), str(h.get_state()["place"]["at"])], ["Wednesday 28 January", "09:45", "garage"], "the morning begins at home")
	equal(Guide.step(h.get_state()), "home_go", "Jocke says where to go")
	check((h.get_state()["place"]["known"] as Array).has("sippbacken"), "it is on the map")


func test_it_does_not_come_without_the_homes() -> void:
	var h: GameHost = on("answer")
	rules(h).envelope["result"] = "lost_dear"
	calls_up(h, "homes")
	calls_up(h, "shop")
	calls_up(h, "shop", "first")
	for _day: int in 12:
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
		check(not HomeDay.is_on(h._sim.firm) and not Sites.is_known(h._sim, "sippbacken"), "nobody has asked us for it")


## She has been waiting, and says so. It is the next working day instead, and nothing is lost.
func test_not_going_there() -> void:
	var h: GameHost = morning()
	var reply: Dictionary = does(h, EndDayCommand.new())
	equal([_date(h), clock(h)], ["Thursday 29 January", "09:45"], "the next working day")
	equal(_events(reply).count("home_again"), 1, "and it is said once: %s" % str(_events(reply)))
	equal(int(day(h)["missed"]), 1, "one day")
	_on_the_friday(h)
	h = reloaded(h)
	day(h)["missed"] = 0
	does(h, EndDayCommand.new())
	equal([_date(h), day(h)["stage"]], ["Monday 2 February", "morning"], "never on a Saturday")
	does(h, VisitHomeCommand.new())
	equal(int(day(h)["nth"]), 1, "it is still the first day")
	check("\n".join(PackedStringArray(HomeEnd.pad(h._sim))).contains("later than we had said"), "it stands on the pad")


## The same morning, as if it had been a Friday.
func _on_the_friday(h: GameHost) -> void:
	h._sim.firm.day = GameDate.day_of(2009, 1, 30)
	day(h)["day"] = h._sim.firm.day


func _a_day(h: GameHost) -> Array:
	return does(h, EndDayCommand.new(h._sim.firm.day + 1))["events"]


func _told(events: Array, type: String) -> Array:
	return events.filter(func(event: Dictionary) -> bool: return str(event["type"]) == type).map(func(event: Dictionary) -> int: return int(event["day"]))


## Nobody goes there at all. After the second day Jocke does it, with the same result as when we have been there twice and left it, and it is paid on the same day.
func test_nobody_goes_there_on_either_day() -> void:
	for who: String in ["malin", "nobody"]:
		for says: Array in [[], ["lift", "password"]]:
			var label: String = "%s with %s" % [who, says]
			var h: GameHost = morning(who, says, says)  # nothing else was found in January
			does(h, EndDayCommand.new())
			equal([_date(h), day(h)["stage"]], ["Thursday 29 January", "morning"], label + ": she waits for us once more")
			check(not str(firm(h)["rest"]["left"]).contains("home_go"), label + ": and not a third time: %s" % [firm(h)["rest"]])
			check(SpringDays.waiting(h._sim.firm).any(func(one: Dictionary) -> bool: return str(one["text"]).begins_with("the other two homes")), label + ": what comes after it is in the calendar")
			var events: Array = _a_day(h)
			equal([day(h)["stage"], day(h)["missed"], day(h)["nth"], day(h)["took"]], ["over", 2, 1, 0], label + ": Jocke has been there")
			equal(_told(events, "home_jocke"), [GameDate.day_of(2009, 1, 30)], label + ": and it is said")
			equal(wrong(h), [], label + ": everything works")
			var how: Dictionary = HomeEnd.how_it_is(h._sim)
			equal([how["address"], how["number"], how["alarm"], how["lift"]], ["203.0.113.131", "192.168.10.1", "192.168.10.50", "192.168.10.77" if not says.is_empty() else ""], label + ": as the paper will say")
			check(not Guide.step(h.get_state()).begins_with("home_"), label + ": nobody is asked to go there")
			equal(HomeEnd.pad(h._sim), [], label + ": and there is no pad from a day nobody had")
			h = reloaded(h)
			for _day: int in 60:
				if h._sim.firm.day > GameDate.day_of(2009, 3, 25):
					break
				events.append_array(_a_day(h))
			equal(_told(events, "home_jocke").size(), 1, label + ": said once")
			equal(_told(events, "home_again") + _told(events, "home_second"), [], label + ": and she never asks again")
			equal(_told(events, "home_paid"), [GameDate.day_of(2009, 2, 25)], label + ": paid once, with the bills of February")


## There on the first day, and never again. She waits for us on two more, and the rest is Jocke's. He goes on a working day.
func test_nobody_goes_back_there() -> void:
	var h: GameHost = there("malin")
	works(h, "box", "shelf")
	does(h, LeaveHomeCommand.new())
	var events: Array = []
	for _day: int in 8:
		if HomeDay.is_over(h._sim.firm):
			break
		events.append_array(_a_day(h))
	equal([_date(h), day(h)["stage"]], ["Monday 2 February", "over"], "after Thursday and Friday, and not on the Saturday")
	equal([_told(events, "home_jocke"), _told(events, "home_jocke_rest")], [[], [h._sim.firm.day]], "he did the rest")
	equal(wrong(h), [], "and it works")
	check(str(HomeEnd.pad(h._sim)).contains("Jocke did the rest on Monday 2 February."), "it stands on the pad: %s" % str(HomeEnd.pad(h._sim)))
	reloaded(h)


## Until 1 January 2027 she waited for ever, so a save can hold any number of days nobody came.
func test_a_save_from_when_she_waited_for_ever() -> void:
	for missed: int in [2, 5]:
		for stage: String in ["morning", "waiting"]:
			var h: GameHost = morning()
			day(h)["missed"] = missed
			if stage == "waiting":
				_on_the_friday(h)
				h._sim.firm.day += 1
				day(h).merge({"stage": stage, "day": GameDate.working_day_from(h._sim.firm.day)}, true)
				HomeDay.lay_out(h._sim)
			h = reloaded(h)
			for _evening: int in 2:
				if not HomeDay.is_over(h._sim.firm):
					does(h, EndDayCommand.new())
			equal([day(h)["stage"], wrong(h)], ["over", []], "%d days, %s: it comes to an end" % [missed, stage])
			reloaded(h)
	# Whoever goes there after all has the second day too.
	var late: GameHost = morning()
	day(late)["missed"] = 5
	late = reloaded(late)
	does(late, VisitHomeCommand.new())
	does(late, LeaveHomeCommand.new())
	_a_day(late)
	does(late, VisitHomeCommand.new())
	equal([day(late)["stage"], day(late)["nth"]], ["there", 2], "the next day")


func test_only_that_place_and_only_that_way() -> void:
	var h: GameHost = morning()
	refused(h.submit(GoCommand.new("sippbacken")), "UNKNOWN_PLACE", "it has a drive of its own", "place")
	refused(h.submit(HomeWorkCommand.new("box", "shelf", "")), "SPRING_NOT_THERE", "not from the garage")
	refused(h.submit(HomeAskCommand.new("numbers")), "SPRING_NOT_THERE", "nor that")
	refused(h.submit(HomeMomentCommand.new("cord")), "SPRING_NOT_THERE", "nor that")
	refused(h.submit(LeaveHomeCommand.new()), "SPRING_NOT_THERE", "nobody leaves a place they are not in")
	var reply: Dictionary = does(h, VisitHomeCommand.new())
	equal([clock(h), h._sim.place], ["10:00", "sippbacken"], "at ten")
	equal(reply["place"], "sippbacken", "and it says where")
	refused(h.submit(VisitHomeCommand.new()), "ALREADY_THERE", "we are there")
	refused(h.submit(GoCommand.new("office")), "SPRING_STILL_THERE", "home first")
	refused(h.submit(EndDayCommand.new()), "SPRING_STILL_THERE", "nobody sleeps there")
	equal(Guide.step(h.get_state()), "home_work", "what is to be done")


## Typing, plugging and talking take no time there. Only the work does.
func test_the_clock_stands_still() -> void:
	var h: GameHost = there()
	does(h, TalkCommand.new("manager"))
	does(h, LookAtHomeCommand.new("boxes"))
	pull(h, "ha_day/eth0")
	plug(h, "ha_day/eth0", "ha_panel/r4")
	does(h, SetPcAddressCommand.new("ha_day", "192.168.10.13", MASK, "192.168.10.1"))
	equal(clock(h), "10:00", "nothing of that was work")
	var reply: Dictionary = works(h, "box", "shelf")
	equal([clock(h), reply["from"], reply["until"], reply["halves"], reply["done"]], ["11:00", 600, 660, 2, true], "this was")


# ---------------------------------------------------------------------------
# Who is there

func test_what_is_said_at_the_door() -> void:
	for who: String in WHO:
		for seen: Array in [EVERYTHING, []]:
			var h: GameHost = morning(who, seen)
			var reply: Dictionary = does(h, VisitHomeCommand.new())
			var label: String = "%s with %d" % [who, seen.size()]
			equal(said_by(reply), ["manager", "manager"] + ([] if who == "nobody" else [who]), label + ": who says something")
			check(not text_of(reply).contains("{"), label + ": every line is whole")
			if who == "malin":
				equal(HomeDay.knows(h._sim.firm, "alarm"), true, "what she asked about is known now")
			if who == "marita":
				equal(day(h)["cable"], "here" if not seen.is_empty() else "noticed", "she has looked in the boxes")


func test_everybody_can_be_talked_to() -> void:
	for who: String in WHO:
		var h: GameHost = there(who, [])
		var state: Dictionary = h.get_state()
		var present: Array = SiteTalk.present(state)
		equal(present, ["manager", "electrician", "aunt", "nephew"] + ([] if who == "nobody" else [who]), who + ": who is there")
		for one: String in present:
			var reply: Dictionary = does(h, TalkCommand.new(one))
			var lines: Array = PlaceTalk.lines(h.get_state(), one, str(reply["topic"]))
			check(not lines.is_empty() and lines.all(func(line: String) -> bool: return line != "" and not line.contains("{")), "%s says something: %s" % [one, str(lines)])


## What nobody asked in January can be asked now, and is known after that.
func test_january_can_be_asked_today() -> void:
	var h: GameHost = there("nobody", [])
	equal(SiteTalk.says(h.get_state(), "manager"), ["alarm", "off", "floor", "visitors"], "her four")
	equal(SiteTalk.says(h.get_state(), "electrician"), [], "he answers what one has looked at")
	does(h, LookAtHomeCommand.new("outlet_1"))
	equal(SiteTalk.says(h.get_state(), "electrician"), ["sockets"], "such as a socket")
	var reply: Dictionary = does(h, TalkCommand.new("electrician", "sockets"))
	check(" ".join(PackedStringArray(PlaceTalk.lines(h.get_state(), "electrician", str(reply["topic"])))).contains("under the desk"), "and he knows")
	check(HomeDay.knows(h._sim.firm, "sockets"), "so do we")
	equal(clock(h), "10:00", "it took no time")
	for one: String in SiteTalk.says(h.get_state(), "manager"):
		does(h, TalkCommand.new("manager", one))
	check(["alarm", "medicine", "floor", "visitors"].all(func(id: String) -> bool: return HomeDay.knows(h._sim.firm, id)), "and what she knows")
	equal(SiteTalk.says(h.get_state(), "manager"), [], "nothing is asked twice")


func test_everything_can_be_looked_at_again() -> void:
	var h: GameHost = there("nobody", [])
	for spot: String in HomeDay.spots():
		var reply: Dictionary = does(h, LookAtHomeCommand.new(spot))
		check(str(reply["text"]) != "" and not str(reply["text"]).contains("{"), "%s has a text: %s" % [spot, reply["text"]])
	equal((day(h)["found"] as Dictionary).size(), 8, "what can be seen, and the cable in the box")
	refused(h.submit(LookAtHomeCommand.new("moon")), "SPRING_NOTHING_THERE", "there is no moon", "spot")
	check(str(does(h, LookAtHomeCommand.new("boxes"))["text"]).contains("five metres"), "there is no long cable")
	equal(day(h)["cable"], "noticed", "and now that is known")


## A socket that had something in it in January has nothing in it when the plug has been pulled.
func test_a_look_shows_what_is_there_now() -> void:
	var h: GameHost = there()
	var before: String = HomeDay.look_text(h._sim, "outlet_5")
	pull(h, "ha_day/eth0")
	check(HomeDay.look_text(h._sim, "outlet_5") != before and HomeDay.look_text(h._sim, "outlet_5").contains("nothing in it now"), "it is empty")
	plug(h, "ha_day/eth0", "ha_panel/r4")
	check(HomeDay.look_text(h._sim, "outlet_4").contains("a cable in it now"), "and the other one is not")
	check(HomeDay.look_text(h._sim, "outlet_panel").contains("2 of the eight"), "the strip has one fewer that goes all the way: %s" % HomeDay.look_text(h._sim, "outlet_panel"))


# ---------------------------------------------------------------------------
# The whole of it

## In the plain way, with whoever it is, and home the same day.
func test_a_whole_day() -> void:
	for who: String in WHO:
		var h: GameHost = there(who)
		moment(h, "call_alarm")
		for pair: Array in [["box", "shelf"], ["through", "pipe"], ["switch", "shelf"], ["alarm", "line"], ["air", "radio"]]:
			works(h, pair[0], pair[1])
		equal(wrong(h).has("net_office"), true, who + ": nothing is plugged in yet")
		plain(h)
		equal(wrong(h), [], who + ": all of it works")
		var cord: Dictionary = moment(h, "cord")
		check(text_of(cord).contains("E2") and str(day(h)["alarm"]) == "net", who + ": the voice is in the room")
		var reply: Dictionary = moment(h, "show")
		equal([reply["done"], reply["faults"]], [true, []], who + ": she has nothing to say")
		check(text_of(reply).contains("the other two in the same way"), who + ": but one thing")
		equal(Guide.step(h.get_state()), "home_leave", who + ": and home")
		refused(h.submit(HomeWorkCommand.new("lift", "line", "")), "HOME_FINISHED", who + ": it is finished", "how")
		var home: Dictionary = does(h, LeaveHomeCommand.new())
		equal([h._sim.place, str(day(h)["stage"])], ["garage", "over"], who + ": home again")
		check((home["pad"] as Array)[0].begins_with("Price: 27 hours for three houses, 9 for each. Took: "), who + ": the pad: %s" % str(home["pad"]))
		check(not str(home["pad"]).contains("{"), who + ": every line is whole")
		check(Sites.is_by_phone(h._sim, "sippbacken") and Sites.is_known(h._sim, "sippbacken"), who + ": it is a place we know, and not on the map")
		equal(HomeDay.waiting(h._sim.firm), [], who + ": nothing is left")


## The shortest: five hours of work for two who have seen everything, and less when one of them hangs the wireless meanwhile.
func test_five_hours() -> void:
	var h: GameHost = there("kent_ove")
	moment(h, "call_alarm")
	for pair: Array in [["box", "shelf"], ["through", "pipe"], ["switch", "shelf"], ["alarm", "line"], ["lift", "line"], ["air", "radio"]]:
		works(h, pair[0], pair[1])
	equal([int(day(h)["took"]), clock(h), day(h)["lost"]], [10, "15:00", []], "ten to three")
	plain(h, true)
	moment(h, "show")
	equal(does(h, LeaveHomeCommand.new())["pad"], ["Price: 27 hours for three houses, 9 for each. Took: 5.", "The price had 4 hours more in it for this house than it took."], "the pad")


## The longest: alone, with nothing seen in January, and the drill used all the way through. The first day is full until supper, and the second is over by one.
func test_the_longest_day() -> void:
	var h: GameHost = there("nobody", [])
	equal(bool(works(h, "through", "drill")["done"]), false, "there is no long cable")
	for pair: Array in [["fetch", "cable"], ["through", "drill"], ["through", "drill"], ["switch", "beside"], ["lift", "line"]]:
		works(h, pair[0], pair[1])
	equal([int(day(h)["took"]), clock(h)], [14, "17:00"], "ten to five, and not a minute later")
	refused(h.submit(HomeWorkCommand.new("alarm", "line", "")), "HOME_SUPPER", "the rest has to wait", "how")
	does(h, LeaveHomeCommand.new())
	does(h, EndDayCommand.new())
	does(h, VisitHomeCommand.new())
	for pair: Array in [["box", "shelf"], ["alarm", "line"], ["air", "high"]]:
		works(h, pair[0], pair[1])
	equal([int(day(h)["took"]), clock(h)], [20, "13:00"], "three hours more, with somebody at the other end")
	# The new switch is beside the old one, so what ends in the lift room goes into the router.
	for pair: Array in [["ha_fibre/lan", "ha_box/wan"], ["ha_box/lan1", "ha_run1/lift"], ["ha_run1/office", "ha_switch/1"], ["ha_switch/2", "ha_old/8"], ["ha_box/lan2", "ha_alarm/eth0"], ["ha_box/lan3", "ha_air/lan1"], ["ha_box/lan4", "ha_lift/eth0"]]:
		plug(h, pair[0], pair[1])
	sets_router(h, true)
	visitors_net(h, "lan3", 0)
	equal(wrong(h), [], "and it works")


# ---------------------------------------------------------------------------
# Two days, and a third for Jocke

func test_the_rest_on_the_next_day() -> void:
	var h: GameHost = there("malin")
	works(h, "box", "shelf")
	var reply: Dictionary = does(h, LeaveHomeCommand.new())
	check(text_of(reply).contains("Thursday 29 January") and (reply["pad"] as Array).is_empty(), "tomorrow at ten: %s" % text_of(reply))
	equal(str(SpringDays.waiting(h._sim.firm)[0]["text"]), "Sippbacken, at ten in the morning", "it stands in the calendar")
	equal(Guide.step(h.get_state()) == "home_go", false, "not this evening")
	var events: Array = _events(does(h, EndDayCommand.new()))
	check(events.has("home_second"), "the morning says so: %s" % str(events))
	reply = does(h, VisitHomeCommand.new())
	equal([int(day(h)["nth"]), day(h)["at"]["box"]], [2, "shelf"], "everything is where we left it")
	check(text_of(reply).contains("nobody has touched it"), "and she says so")
	for pair: Array in [["through", "pipe"], ["switch", "shelf"], ["alarm", "line"], ["air", "high"]]:
		works(h, pair[0], pair[1])
	plain(h)
	equal(ids(moment(h, "show"), "faults"), [], "it works")
	does(h, LeaveHomeCommand.new())
	equal(str(day(h)["stage"]), "over", "and that was it")


## Alone, and with nothing seen, nobody has heard of the pipe. On the second day the floor and the drill are no ways any more, so he tells about it.
func test_somebody_tells_about_the_pipe() -> void:
	for who: String in ["nobody", "malin"]:
		var h: GameHost = there(who, [])
		works(h, "box", "shelf")
		does(h, LeaveHomeCommand.new())
		does(h, EndDayCommand.new())
		var reply: Dictionary = does(h, VisitHomeCommand.new())
		check(text_of(reply).contains("There's a pipe through the wall") and HomeDay.knows(h._sim.firm, "pipe"), who + ": he says so at the door: %s" % text_of(reply))
		check(bool(works(h, "through", "pipe")["done"]), who + ": and it goes through")
		for _half: int in 20:
			h.submit(HomeWorkCommand.new("wait", "sit", ""))
		equal(clock(h), "17:00", who + ": nobody sits in the hall all night")


func test_jocke_does_what_is_left() -> void:
	for says: Array in [[], ["lift", "password"]]:
		var h: GameHost = there("nobody", EVERYTHING, says)
		does(h, LeaveHomeCommand.new())
		does(h, EndDayCommand.new())
		does(h, VisitHomeCommand.new())
		works(h, "box", "office")
		works(h, "switch", "over")
		var reply: Dictionary = does(h, LeaveHomeCommand.new())
		check(text_of(reply).contains("Jocke") and text_of(reply).contains("Friday 30 January"), "he goes there: %s" % text_of(reply))
		check(str(reply["pad"]).contains("Jocke did the rest on Friday 30 January."), "and it stands on the pad: %s" % str(reply["pad"]))
		equal(wrong(h), [], "after him everything works, with %s on the paper" % str(says))
		var how: Dictionary = HomeEnd.how_it_is(h._sim)
		equal([how["address"], how["number"], how["alarm"], how["lift"]], ["203.0.113.131", "192.168.10.1", "192.168.10.50", "192.168.10.77" if not says.is_empty() else ""], "as the paper will say")
		equal([how["lends"], how["visitors"]["tag"], how["visitors"]["hole"]], [{"first": "192.168.10.100", "last": "192.168.10.200"}, 30, "6"], "and the visitors")


## She has a look on the way out, when nobody has asked her to. Whoever is with us finishes first.
func test_leaving_without_asking_her() -> void:
	var h: GameHost = there("malin")
	moment(h, "call_alarm")
	for pair: Array in [["box", "shelf"], ["through", "pipe"], ["switch", "shelf"]]:
		works(h, pair[0], pair[1])
	does(h, HomeAskCommand.new("air", "radio_socket"))
	works(h, "alarm", "line")
	plain_but_the_wireless(h)
	plug(h, "ha_air/lan1", "ha_panel/r4")
	plug(h, "ha_panel/c4", "ha_old/5")
	equal(wrong(h).is_empty(), false, "the visitors are on the home's own network that way")
	var reply: Dictionary = does(h, LeaveHomeCommand.new())
	equal(str(day(h)["stage"]), "waiting", "so there is something left: %s" % text_of(reply))
	h = there("malin")
	moment(h, "call_alarm")
	for pair: Array in [["box", "shelf"], ["through", "pipe"], ["switch", "shelf"], ["alarm", "line"], ["air", "radio"]]:
		works(h, pair[0], pair[1])
	plain(h)
	reply = does(h, LeaveHomeCommand.new())
	check(str(day(h)["stage"]) == "over" and text_of(reply).contains("the other two") and text_of(reply).contains("E2"), "she sees it, and he pulls his cord: %s" % text_of(reply))


func plain_but_the_wireless(h: GameHost) -> void:
	for pair: Array in [["ha_fibre/lan", "ha_box/wan"], ["ha_box/lan1", "ha_switch/1"], ["ha_switch/2", "ha_run1/lift"], ["ha_run1/office", "ha_old/8"], ["ha_switch/3", "ha_alarm/eth0"]]:
		plug(h, pair[0], pair[1])
	sets_router(h)


# ---------------------------------------------------------------------------
# The bill

func test_what_is_paid_once_comes_with_the_month() -> void:
	var h: GameHost = there("nobody")
	does(h, LeaveHomeCommand.new())
	does(h, EndDayCommand.new())
	does(h, VisitHomeCommand.new())
	does(h, LeaveHomeCommand.new())
	var paid: Array = []
	for _day: int in 60:
		var before: int = h._sim.firm.money
		for event: Dictionary in (does(h, EndDayCommand.new(h._sim.firm.day + 1))["events"] as Array):
			if str(event["type"]) == "home_paid":
				paid.append([_date(h), int(event["amount"]), h._sim.firm.money - before])
	equal(paid.size(), 1, "once")
	equal([paid[0][0], paid[0][1]], ["Wednesday 25 February", ONCE], "with the bills of February")
	check((h.get_state()["firm"]["book"] as Array).any(func(line: Dictionary) -> bool: return int(line["amount"]) == ONCE and str(line["text"]).contains("three homes")), "it stands in the cash book")
