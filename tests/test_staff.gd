extends "res://tests/case_errands.gd"
## Somebody to send to the school: the note, the letters, the choice, and what becomes of the paper with each of the three.


func test_from_the_mail_to_the_choice() -> void:
	var h: GameHost = asked_by_school()
	Staff.forced = 1
	equal(now(h), "go_school", "she has written")
	equal(e(h)["room"], 6, "and from now on there is room for three")
	go(h, "school")
	equal(now(h), "school_look", "look first")
	refused(h.submit(SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.199")), "NOT_IN_THE_EVENING", "Agneta says no")
	does(h, PingCommand.new("s_pc06", "192.168.10.1"))
	refused(h.submit(SayCommand.new("agneta", "month")), "UNKNOWN_LINE", "nothing about pay yet", "line")
	for machine: String in ["v_16", "v_20", "v_22"]:
		equal(now(h), "school_look", "whose are they?")
		does(h, SayCommand.new("agneta", machine))
	equal(now(h), "school_ask", "and may anything be changed?")
	for line: String in ["same", "before", "copier", "daytime"]:
		check(str(does(h, SayCommand.new("agneta", line))["text"]) != "", "she answers " + line)
	equal([now(h), s(h)["touched"]], ["home_school", false], "nothing was changed")
	go(h, "garage")
	equal(now(h), "ask_jocke", "who goes there?")
	check(str(does(h, SayCommand.new("jocke", "ask"))["text"]).begins_with("Me? No."), "not him")
	refused(h.submit(HangNoteCommand.new()), "NOT_THERE", "the window is in the office")
	go(h, "office")
	equal(now(h), "hang_note", "the window")
	does(h, HangNoteCommand.new())
	var came: Array = []
	for turn: int in 3:
		# Zeb asks for work once more on one of these evenings, and is told "not now".
		home_until(h, func() -> bool: return (staff(h)["letters"] as Dictionary).size() > came.size())
		equal(now(h), "meet", "somebody has written")
		var who: String = str((staff(h)["letters"] as Dictionary).keys()[-1])
		came.append(who)
		go(h, "office")
		refused(h.submit(HireCommand.new(who)), "NOT_MET", "not from a letter alone", "who")
		does(h, MeetCommand.new(who))
		var asked: Array = staff(h)["questions"][who]
		equal(asked.size(), 4, "there is a choice of questions")
		does(h, SayCommand.new(who, asked[0]))
		does(h, SayCommand.new(who, asked[2]))
		refused(h.submit(SayCommand.new(who, asked[1])), "UNKNOWN_LINE", "there was time for two", "line")
		reloaded(h)
	equal(came, ["malin", "kent_ove", "dragan"], "in this order")
	equal(now(h), "choose", "all of them have been there")
	does(h, HireCommand.new("dragan"))
	equal(now(h), "write_paper", "and one of them gets a paper")
	equal(staff(h)["can_write"].has("copier"), true, "what Agneta said can be on it")


func test_what_was_not_asked_is_not_on_the_paper() -> void:
	var h: GameHost = asked_by_school()
	Staff.forced = 1
	go(h, "school")
	does(h, SayCommand.new("agneta", "daytime"))
	go(h, "office")
	does(h, HangNoteCommand.new())
	home_until(h, func() -> bool: return (staff(h)["letters"] as Dictionary).has("malin"))
	go(h, "office")
	does(h, MeetCommand.new("malin"))
	does(h, HireCommand.new("malin"))
	refused(h.submit(WritePaperCommand.new(["copier"], "", "")), "UNKNOWN_LINE", "nobody has told the player about the copier", "lines")
	refused(h.submit(WritePaperCommand.new(["where", "page", "what", "ask_first", "try_all", "write_down"], "time", "60")), "PAPER_FULL", "five lines", "lines")
	refused(h.submit(WritePaperCommand.new(["what"], "time", "soon")), "BAD_VALUE", "a number", "value")
	refused(h.submit(WritePaperCommand.new(["what"], "", "")), "BAD_VALUE", "nothing chosen", "value")
	does(h, BuyForStaffCommand.new("binder"))
	does(h, WritePaperCommand.new(["where", "page", "what", "ask_first", "try_all", "write_down"], "time", "60"))


func test_nobody() -> void:
	Care.forced = 0  # the clinic's autumn begins when the school is over, and it has tests of its own
	var h: GameHost = daytime()
	Staff.forced = 1
	go(h, "office")
	does(h, HangNoteCommand.new())
	does(h, HireCommand.new("nobody"))
	equal(now(h), "school_come_mail", "that is an answer")
	var before: int = int(firm(h)["money"])
	does(h, SayCommand.new("agneta", "come"))
	go(h, "garage")
	home_until(h, func() -> bool: return int(firm(h)["day"]) == int(s(h)["go_day"]))
	equal([now(h), int(firm(h)["money"]) - before], ["go_school_day", 0], "the firm is the job, so nobody loses a day's pay")
	equal(int(firm(h)["clock"]), 580, "it is morning")
	reloaded(h)
	go(h, "school")
	equal(now(h), "school_mend", "today it may be changed")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.199"))
	equal(now(h), "school_renew", "there is an address for everybody, and those without one have to ask again")
	does(h, RenewAddressCommand.new("s_pc11"))
	does(h, SayCommand.new("teacher", "all"))
	equal(now(h), "school_done_day", "sixteen")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	refused(h.submit(SayCommand.new("agneta", "month")), "UNKNOWN_LINE", "by the month needs somebody in the daytime", "line")
	does(h, SayCommand.new("agneta", "each"))
	check(Guide.is_idle(now_with_zeb_told(h)), "and it leads on: " + now(h))
	Care.forced = -1


func test_a_school_day_where_nothing_is_done() -> void:
	var h: GameHost = daytime()
	# A Friday, so that a weekend comes after it.
	while int(GameDate.of(int(firm(h)["day"]))["weekday"]) != 3:
		does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
	does(h, SayCommand.new("agneta", "come"))
	home_until(h, func() -> bool: return int(firm(h)["day"]) == int(s(h)["go_day"]))
	rest(h)
	equal(s(h)["stage"], "daytime", "it is where it was, and not on Monday first")
	check(not str(firm(h)["rest"]["why"]).contains("ten o'clock"), "nobody is told of a day that has been")
	check(not Guide.is_idle(now(h)), "and there is something to choose: " + now(h))
