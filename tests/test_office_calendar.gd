extends "res://tests/case_office.gd"
## The evening can end at the calendar in the new office, and the next one begins there.


func _done(h: GameHost) -> void:
	does(h, SetInternetCommand.new("o_router", "fixed", "203.0.113.72", "255.255.255.0", "203.0.113.1"))
	does(h, SetDhcpCommand.new("o_router", true, "192.168.1.100", "192.168.1.150"))
	_online_again(h)


## The evening after is in the office, and it is an arrival like any other.
func test_it_begins_where_it_ended() -> void:
	var h: GameHost = wired("foretag")
	_done(h)
	var trips: int = (firm(h)["clinic"]["trips"] as Array).size()
	var day: int = int(firm(h)["day"])
	var reply: Dictionary = does(h, EndDayCommand.new(day + 1))
	equal([place_of(h), int(firm(h)["day"])], ["office", day + 1], "in the office, a day later")
	equal((firm(h)["clinic"]["trips"] as Array).size(), trips + 1, "written down as one")
	check(not (reply["events"] as Array).any(func(event: Dictionary) -> bool: return str(event["type"]) == "at_the_bench"), "nothing calls him to the garage")
	reloaded(h)
	equal(SiteTalk.where_is_jocke(h.get_state()), "garage", "Jocke is in the garage again")
	does(h, GoCommand.new("garage"))
	does(h, EndDayCommand.new(day + 2))
	equal(place_of(h), "garage", "and from the garage it is the garage")


## The days are the same ones, whichever calendar is used.
func test_the_same_days() -> void:
	var a: GameHost = wired("foretag")
	_done(a)
	var b := GameHost.new(1)
	check(b.load_save(JSON.parse_string(JSON.stringify(a.to_save()))), "the same game twice")
	does(b, GoCommand.new("garage"))
	for i: int in 25:
		for h: GameHost in [a, b]:
			var wanted: String = "office" if h == a else "garage"
			if str(firm(h)["office"]["page"]) != "":
				if place_of(h) != "garage":
					does(h, GoCommand.new("garage"))
				does(h, ReadPageCommand.new())
			if place_of(h) != wanted:
				does(h, GoCommand.new(wanted))
		equal(firm(a)["rest"]["day"], firm(b)["rest"]["day"], "the calendar says the same")
		var one: Dictionary = does(a, EndDayCommand.new())
		var other: Dictionary = does(b, EndDayCommand.new())
		equal([one["day"], int(firm(a)["money"])], [other["day"], int(firm(b)["money"])], "the same evening, the same money")
		if int(one["day"]) != int(other["day"]):
			return


## Eva's letter comes to the bench in the garage, so that is where the evening it comes begins. The evening after, the
## same letter calls nobody.
func test_called_to_the_bench() -> void:
	var h: GameHost = offered()
	_micke_has_more(h)
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	end_day(h)
	equal(place_of(h), "office", "nothing has come yet")
	var reply: Dictionary = end_day(h)
	equal([place_of(h), Guide.step(h.get_state())], ["garage", "read_contract"], "the letter is there")
	equal(str((reply["events"] as Array)[-1]["type"]), "at_the_bench", "and he is told")
	var card: String = "\n".join(DayCard.lines(h.get_state(), reply, {}, {}))
	check(card.contains("You start in the garage tonight."), card)
	does(h, GoCommand.new("office"))
	reply = end_day(h)
	equal(place_of(h), "office", "he left it lying, and chose the office")


## A place that is not ours has no calendar of ours, and the room had none before it was rented.
func test_only_our_own() -> void:
	var h: GameHost = offered()
	does(h, GoCommand.new("office"))
	check(not GuideSites.has_calendar(h.get_state()), "Gittan's room")
	does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
	equal(place_of(h), "garage", "home from there")
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	check(GuideSites.has_calendar(h.get_state()), "ours")


## With nothing left to do in the office the card points at the calendar there, and no line sends him to the garage for it.
func test_the_card_points_at_it() -> void:
	var h: GameHost = offered()
	_micke_has_more(h)
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	does(h, GoCommand.new("garage"))
	does(h, OrderFibreCommand.new("foretag", "office"))
	does(h, GoCommand.new("office"))
	equal(Guide.step(h.get_state()), "wait_line", "it starts tomorrow")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "calendar"}, "the one on the wall here")
	h = micke_comes()
	does(h, TalkCommand.new("micke"))
	does(h, TalkCommand.new("micke"))
	equal(GuideSites.targets(h.get_state(), "stage_end"), {"kind": "thing", "thing": "calendar"}, "and one can go home")
	for step: String in ["wait_line", "wait_office_router", "wait_sign", "wait_month", "wait_eva", "wait_meter", "quiet_office", "stage_end"]:
		var where: String = SiteLines.step(h.get_state(), {}, step, "where")
		check(where.to_lower().contains("the wall calendar") and not where.contains("garage"), step + ": " + where)


## Gittan's question about the room and the others' mails are answered at the desk in the office as well.
func test_a_mail_is_answered_here() -> void:
	var h: GameHost = micke_comes()
	var state: Dictionary = h.get_state()
	for step: String in GuideSites.AT_ANY_DESK:
		equal(GuideSites.targets(state, step)["device"], "o_pc", step)
		equal(GuideSites.targets(GuideSites.seen_from_garage(state), step)["device"], "pc1", step + " in the garage")
