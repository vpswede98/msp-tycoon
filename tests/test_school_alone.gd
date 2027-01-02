extends "res://tests/case_errands.gd"
## The school with nobody to send, as the game is: from Agneta's mail to the paid bill, and that the note in the window is out of reach.


## The day has come, and the player stands in the lesson.
func in_the_lesson() -> GameHost:
	daytime()
	var h: GameHost = _keep("lesson", func() -> GameHost:
		var first: GameHost = daytime()
		does(first, SayCommand.new("agneta", "come"))
		equal(now_with_zeb_told(first), "wait_lesson", "it is arranged")
		home_until(first, func() -> bool: return int(firm(first)["day"]) == int(s(first)["go_day"]))
		return first)
	go(h, "school")
	return h


func mails(h: GameHost) -> Array:
	return (s(h)["mails"] as Array).map(func(mail: Dictionary) -> String: return str(mail["id"]))


func test_the_first_evening() -> void:
	var h: GameHost = asked_by_school()
	go(h, "school")
	refused(h.submit(SayCommand.new("agneta", "v_99")), "UNKNOWN_LINE", "a machine that nobody has", "line")
	for at: int in 3:
		equal(now(h), "school_look", "her remarks are on the way: %d" % at)
		var machine: String = ["v_16", "v_20", "v_22"][at]
		equal(does(h, SayCommand.new("agneta", machine))["text"], SchoolDay.agneta_on(machine), "she says whose it is")
		does(h, SayCommand.new("agneta", machine))
	equal([now(h), GuideErrands.targets(h.get_state(), now(h))], ["school_ask", {"kind": "person", "who": "agneta"}], "then she is asked if it may be changed")
	reloaded(h)
	check(not (s(h)["lines"] as Array).has("zeb"), "nobody by that name works here")
	does(h, SayCommand.new("agneta", "daytime"))
	equal([now(h), GuideErrands.targets(h.get_state(), now(h))], ["school_come", {"kind": "person", "who": "agneta"}], "not tonight, so she wants to know when")
	h._sim.firm.zeb.stage = Zeb.WORKS
	check((SchoolWork.lines(h._sim, "agneta") as Array).has("zeb"), "and somebody who works for us is asked about")
	check(str(does(h, SayCommand.new("agneta", "zeb"))["text"]).contains("not in a lesson"), "she says why not")
	h._sim.firm.zeb.stage = Zeb.NONE
	check(str(does(h, SayCommand.new("agneta", "come"))["text"]) != "", "she answers")
	equal([now(h), s(h)["stage"], s(h)["go_day"]], ["home_school", "planned", SchoolDay.next_school_day(int(firm(h)["day"]))], "it is agreed there and then")
	check((s(h)["lines"] as Array).has("copier") and not (s(h)["lines"] as Array).has("come"), "she can still be asked about the rest: %s" % [s(h)["lines"]])
	go(h, "garage")
	equal(now(h), "wait_lesson", "and nothing more tonight")


func test_asked_at_once_it_leads_on_all_the_same() -> void:
	var h: GameHost = asked_by_school()
	go(h, "school")
	does(h, SayCommand.new("agneta", "daytime"))
	equal(now(h), "school_look", "she has said no for tonight, but nobody knows yet what it is")
	does(h, NoteSeenCommand.new(SchoolWork.LIST_READ))
	equal(now(h), "school_come", "the list has been read, and nobody is kept there to ask about it")
	reloaded(h)
	equal(now(h), "school_come", "also in a save")


## What it pays is said before anybody says yes, and nobody speaks of a job the player has besides the firm.
func test_the_school_pays_and_nobody_loses_a_day() -> void:
	var h: GameHost = asked_by_school()
	go(h, "school")
	var said: String = str(does(h, SayCommand.new("agneta", "daytime"))["text"])
	check(said.contains("1 800 kr") and said.contains(str(GameDate.of(SchoolDay.next_school_day(int(firm(h)["day"])))["text"])), said)
	check(not said.contains("{"), said)
	go(h, "garage")
	var before: int = int(firm(h)["money"])
	var mail: Dictionary = SiteMail._school_mails(h.get_state())[-1]
	equal((mail["actions"] as Array).size(), 1, "whoever drove home without an answer gives it under her mail")
	check(not str(mail["actions"][0]["text"]).contains("{") and not str(mail["actions"][0]["words"]).contains("{"), str(mail["actions"]))
	does(h, SayCommand.new("agneta", "come"))
	check(not (SiteMail._school_mails(h.get_state())[-1] as Dictionary).has("actions"), "and once")
	home_until(h, func() -> bool: return int(firm(h)["day"]) == int(s(h)["go_day"]))
	equal([int(firm(h)["money"]), int(firm(h)["clock"])], [before, 580], "the morning costs nothing")
	for file: String in ["school_talk", "site_steps", "site_cards", "errands", "staff", "place_prompts", "command_errors", "office_talk"]:
		# Jocke has another job, and takes a day off from it in February. The player has none.
		var text: String = FileAccess.get_file_as_string("res://data/%s.json" % file).to_lower().replace("jocke took a day off", "")
		for word: String in ["day off", "without pay", "you're at work then", "not at work", "tell them at work"]:
			check(not text.contains(word), "%s: %s" % [file, word])


## A save from the morning when the day still cost a day's pay: the money comes back, and only then.
func test_an_old_save_gets_the_day_back() -> void:
	var h: GameHost = in_the_lesson()
	go(h, "garage")
	var before: int = int(firm(h)["money"])
	h._sim.firm._pay(900, SchoolWork.OLD_DAY, Firm.ONCE)
	h._sim.firm._write(-50, "something bought after it", Firm.ONCE)
	h = _loaded(h)
	equal(int(firm(h)["money"]), before - 50, "it is there again")
	var book: Array = firm(h)["book"]
	equal([book[-1]["balance"], book.any(func(line: Dictionary) -> bool: return str(line["text"]) == SchoolWork.OLD_DAY)], [before - 50, false], "the book adds up without it")
	check(not h._sim.firm._month_lines.any(func(line: Dictionary) -> bool: return str(line["text"]) == SchoolWork.OLD_DAY), "and so does the month")
	equal(now(h), "go_school_day", "the day is still there")
	h = reloaded(h)
	equal(int(firm(h)["money"]), before - 50, "once is enough")
	go(h, "school")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.199"))
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	h._sim.firm._pay(900, SchoolWork.OLD_DAY, Firm.ONCE)
	var after: int = int(firm(h)["money"])
	h = reloaded(h)
	equal(int(firm(h)["money"]), after, "a day that was used is as it was")


## The game as its save opens, when the two are not to be the same.
func _loaded(h: GameHost) -> GameHost:
	var out: GameHost = host(7)
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "the save loads")
	return out


func test_the_note_is_out_of_reach() -> void:
	var h: GameHost = daytime()
	equal([staff(h)["can_hang"], s(h)["jocke_lines"]], [false, []], "no note, and Jocke is not asked who goes there")
	equal([now(h), GuideErrands.targets(h.get_state(), now(h))["kind"]], ["school_come_mail", "pc"], "it is the player, and her mail waits for an answer")
	go(h, "office")
	refused(h.submit(HangNoteCommand.new()), "NOT_NOW", "nothing can be hung there")
	refused(h.submit(HireCommand.new("dragan")), "NOT_NOW", "nobody can be chosen")
	equal(now(h), "school_come_mail", "her mail can be read there too")
	for turn: int in 6:
		go(h, "garage")
		rest(h)
	equal(staff(h)["letters"], {}, "nobody writes")


func test_the_same_evening() -> void:
	var h: GameHost = in_the_lesson()
	equal(now(h), "school_mend", "today it may be changed")
	go(h, "garage")
	equal([now(h), int(firm(h)["clock"]) < 720], ["go_school_day", true], "nothing is done, so the morning is still there")
	go(h, "school")
	var day: int = int(firm(h)["day"])
	var money: int = int(firm(h)["money"])
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, 480))
	equal([now(h), s(h)["can_ask"], s(h)["now"]], ["school_renew", ["s_pc06", "s_pc11", "s_pc14"], 13], "the three do not know it yet")
	does(h, RenewAddressCommand.new("s_pc11"))
	equal([now(h), s(h)["now"]], ["school_all", 16], "one by hand, and the others have seen it")
	does(h, SayCommand.new("teacher", "all"))
	equal(now(h), "school_done_day", "sixteen")
	go(h, "garage")
	equal([int(firm(h)["day"]), int(firm(h)["clock"]), s(h)["stage"], mails(h)[-1]], [day, h._sim.firm.evening(), "over", "agneta_thanks_today"], "she has written the same day")
	equal([now(h), s(h)["lines"]], ["answer_school", ["care", "no"]], "and there is something to answer")
	reloaded(h)
	does(h, SayCommand.new("agneta", "care"))
	equal([s(h)["contract"], s(h)["lines"], GuideErrands.step(h.get_state())], ["each", [], ""], "agreed, and the school has nothing more")
	while int(GameDate.of(int(firm(h)["day"]))["day"]) != 25:
		h._sim.end_day(int(firm(h)["day"]) + 1)
	var paid: Array = (firm(h)["book"] as Array).filter(func(line: Dictionary) -> bool: return str(line["text"]).contains("Fallåsskolan")).map(func(line: Dictionary) -> int: return int(line["amount"]))
	check(paid.has(1800), "the bill is paid: %s, %d kr before" % [paid, money])
	equal(mails(h).size(), 2, "she writes no more: " + str(mails(h)))


## All sixteen work today, and the staff are without tomorrow or in some days. She writes when it shows, and then the evening will do.
func test_when_it_does_not_hold() -> void:
	var h: GameHost = in_the_lesson()
	unplug(h, "s_box/lan2")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, 1440))
	does(h, RenewAddressCommand.new("s_pc06"))
	does(h, SayCommand.new("teacher", "all"))
	equal(now(h), "school_done", "the sixteen work")
	go(h, "garage")
	equal([now(h), s(h)["stage"]], ["wait_result", "planned"], "nobody says thank you for a day that will not come")
	rest(h)
	equal([s(h)["stage"], mails(h)[-1]], ["again", "agneta_staff"], "the staff are without")
	equal(GuideErrands.step(h.get_state()), "school_back" if GameDate.is_working_day(int(firm(h)["day"])) else "school_weekend", "and one drives there")
	go(h, "school")
	does(h, ConnectCableCommand.new("s_box/lan2", "s_panel/c24"))
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	equal([mails(h)[-1], now(h)], ["agneta_thanks_alone", "answer_school"], "then it holds")


func test_taken_back_by_hand() -> void:
	var h: GameHost = in_the_lesson()
	for one: Dictionary in SchoolDay.list(h._sim, "s_box").slice(0, 3):
		does(h, FreeLeaseCommand.new("s_box", str(one["id"])))
	go(h, "garage")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "again")
	check(mails(h)[-1] in ["agneta_staff", "agneta_pcs"], "it comes back: " + str(mails(h)))
	check(GuideErrands.step(h.get_state()) in ["school_back", "school_weekend"], GuideErrands.step(h.get_state()))


## A save from when somebody could be hired. Nobody is there any more, wherever it was saved.
func test_a_save_with_somebody_in_it() -> void:
	for at: String in ["note", "hired", "planned", "rings"]:
		var h: GameHost = with("kent_ove")
		if at == "note":
			h._sim.firm.staff.hired = ""
			h._sim.firm.staff.looking = true
			h._sim.firm.school.stage = SchoolJob.NOTE
		elif at == "planned":
			does(h, WritePaperCommand.new(["page"], "", ""))
		elif at == "rings":
			sent(h, ["try_all"], "", "")
			equal(s(h)["stage"], "rings", "he rings")
		var save: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
		Staff.forced = 0
		var again: GameHost = host()
		check(again.load_save(save), at + ": it loads")
		equal([s(again)["stage"], staff(again)["hired"], staff(again)["looking"], again._sim.others()], ["daytime", "", false, {}], at + ": somebody still has to go there")
		check(not bool(s(again)["at_work"]), at + ": the phone is still")
		go(again, "garage")
		does(again, SayCommand.new("agneta", "come"))
		equal(now(again), "wait_lesson", at + ": and it goes on")


## No line that can be seen now speaks of a note, a letter about it or somebody who is hired.
func test_no_step_speaks_of_somebody_hired() -> void:
	var story: RefCounted = (load("res://tests/story_school.gd") as GDScript).new()
	story.set("who", "alone")
	story.call("play_school", firm_ready())
	var wrong: PackedStringArray = (story.get("problems") as PackedStringArray) + (story.get("failures") as PackedStringArray)
	check(wrong.is_empty(), "\n        ".join(wrong))
	var all: String = "\n".join(story.get("lines") as PackedStringArray)
	for word: String in ["the note in", "The note", "applicant", "Kent-Ove", "Malin", "Dragan", "Marita", "works for us", "write a new paper"]:
		check(not all.contains(word), "nobody has heard of '%s'" % word)
