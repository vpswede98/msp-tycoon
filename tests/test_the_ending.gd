extends "res://tests/case_ending.gd"
## The end of the story, however somebody got there. See case_ending.gd.


## A game as it stood on 26 July: the sawmill has paid, and nothing of the papers, Zeb or the school has begun.
func test_from_26_july() -> void:
	var h: GameHost = zeb_ready(true)
	check(h.load_save(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v7_july.json")) as Dictionary), "it loads")
	equal(firm(h)["date"]["text"], "Saturday 26 July", "that evening")
	var player: Days = _play(h, "both")
	var wrote: Array = (firm(h)["school"]["mails"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]).begins_with("agneta_room"))
	equal([wrote.size(), str(wrote[0]["id"])], [1, "agneta_room"], "Agneta has written, and says nothing about the summer")
	check(int(wrote[0]["day"]) >= GameDate.day_of(2008, 8, 27), "when the school is full: " + str(GameDate.of(int(wrote[0]["day"]))["text"]))
	for one: Dictionary in player.homes:
		check(not (bool(one["ending"]) and int(one["to"]) < int(wrote[0]["day"])), "no ending before the school")
	_ends_once(player, "from 26 July")


func test_no_to_both() -> void:
	var player: Days = _play(zeb_ready(true), "not_now", "no")
	equal(firm(player.h)["school"]["contract"], "no", "Agneta has a no")
	_ends_once(player, "no and not now")


## The school was mended before the summer.
func test_the_school_came_first() -> void:
	var h: GameHost = zeb_ready(true)
	var school: SchoolJob = h._sim.firm.school
	h._sim.put_in_place(SchoolDay.SITE)
	school.come_to(SchoolJob.OVER, GameDate.day_of(2008, 5, 14))
	school.touched = true
	school.paid = true
	school.contract = "each"
	h._sim.set_dhcp("s_box", RouterNet.FIRST, true, Ip.parse("192.168.10.100"), Ip.parse("192.168.10.149"), 480)
	h = reloaded(h)
	var player: Days = _play(h, "both")
	equal((firm(player.h)["school"]["mails"] as Array).size(), 0, "she does not write again")
	_ends_once(player, "the school in the spring")


## A game that had come to the end before this was told: some evenings after the 25th, and nothing kept about it.
func test_a_save_from_after_the_end() -> void:
	var h: GameHost = _play(zeb_ready(true), "not_now").h
	for evening: int in 4:
		does(h, EndDayCommand.new())
	h._sim.firm._seen.erase(Firm.STORY_OVER)
	h = reloaded(h)
	equal([str(firm(h)["rest"]["why"]), Days.tells_the_ending(h.get_state())], ["the month is added up", false], "one more month is added up")
	rest(h)
	check(Days.tells_the_ending(h.get_state()), "then it is told")
	_stays_quiet(h, "an older game")


## Agneta's offer has not been answered on the 25th. She asks once more, the card stays, and the ending waits for the 25th after the answer.
func test_an_answer_that_is_owed() -> void:
	var h: GameHost = _play(zeb_ready(true), "not_now").h
	var school: SchoolJob = h._sim.firm.school
	school.contract = ""
	school.day = int(firm(h)["day"])
	h._sim.firm._seen.erase(Firm.STORY_OVER)
	h = reloaded(h)
	equal([now(h), bool(firm(h)["rest"]["over"])], ["answer_school", false], "there is something left")
	var asked: Array[int] = []
	for evening: int in 45:
		var reply: Dictionary = does(h, EndDayCommand.new())
		if types(reply).has("asked_agneta"):
			asked.append(int(firm(h)["day"]))
		check(not Days.tells_the_ending(h.get_state()), "%s: not while she waits" % firm(h)["date"]["text"])
	equal(asked, [GameDate.add_working_days(h._sim.firm.school.day, 5)], "she asks once more, after five school days")
	equal(str((firm(h)["school"]["mails"] as Array)[-1]["id"]), "agneta_asks", "with a mail")
	var says: String = str(does(h, SayCommand.new("agneta", "no"))["text"])
	check(says.contains("council"), says)
	refused(h.submit(SayCommand.new("agneta", "no")), "UNKNOWN_LINE", "said once", "line")
	equal(firm(h)["school"]["lines"], ["care"], "whoever thinks again can still say yes")
	h = reloaded(h)
	if not bool(firm(h)["rest"]["over"]):
		rest(h)  # the month comes first
	check(Days.tells_the_ending(h.get_state()), "then the ending")
	_stays_quiet(h, "answered late")
