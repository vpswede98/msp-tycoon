extends "res://tests/case_errands.gd"
## Faults a reader found in the code of the school and of whoever is sent there. Each of them was wrong on the screen.


func _words(who: String, id: String, values: Dictionary) -> String:
	return str(Staff.file()["tells"][who][id]).format(values)


## Five hours a week, and all of them go to the school the first month.
func test_nobody_buys_any_hours_yet() -> void:
	var staff := Staff.new()
	staff.hours = 5
	var prompts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/place_prompts.json"))["errands"]
	for month: int in 5:
		staff.months = month
		var said: String = str(prompts[ErrandPlay.sold_key(staff.sold())]).format({"who": "Malin", "sold": staff.sold(), "each": "450"})
		check(not said.contains(" 0 hours") and not said.contains(" 1 hours"), "month %d: %s" % [month, said])


func test_one_of_something() -> void:
	equal(StaffErrand.how_long(1), "one minute", "one minute")
	for who: String in Staff.PEOPLE:
		var h: GameHost = with(who) if who != "marita" else null
		if h == null:
			continue
		sent(h, ["page", "what", "vouch", "try_all"], "free", "1")
		var tells: Array = staff(h)["tells"]
		var said: String = "\n".join(PackedStringArray(tells.map(func(one: Dictionary) -> String: return _words(who, str(one["id"]), one["values"]))))
		check(told(h).any(func(id: String) -> bool: return id.begins_with("did_free")), who + " tells about it")
		check(not said.contains("1 addresses") and not said.contains("1 of the old ones"), who + ": " + said)


## Fifty are lent and a good many of them are on. Nobody takes back ninety.
func test_they_say_how_many_they_took_back() -> void:
	var h: GameHost = with("dragan")
	sent(h, ["page", "what", "vouch"], "free", "90")
	for one: Dictionary in staff(h)["tells"]:
		if str(one["id"]).begins_with("did_free"):
			check(int(one["values"]["value"]) < 50 and int(one["values"]["value"]) > 20, "as many as were free to take: " + str(one["values"]))
			return
	check(false, "nothing was told: " + str(told(h)))


## The way home goes past the day Dragan is at the school. The calendar says what comes on the day it leads to.
func test_the_day_after_he_was_there() -> void:
	var h: GameHost = with("dragan")
	does(h, WritePaperCommand.new(["what", "page", "vouch"], "time", "480"))
	go(h, "garage")
	equal(s(h)["stage"], "planned", "he goes there")
	var home: Dictionary = firm(h)["rest"]
	equal([int(home["day"]), home["why"]], [SchoolDay.next_school_day(int(s(h)["go_day"])), "Agneta sees how it went"], "not that he goes there that day")


## Somebody was there, and does not work here any more when Agneta says thank you.
func test_thanks_for_somebody_who_has_left() -> void:
	var h: GameHost = with("dragan")
	sent(h, ["what", "page"], "time", "480")
	does(h, AnswerStaffCommand.new("vouch"))
	# On a Tuesday or a Thursday he has to fetch his son, and goes there again the next school day.
	# The way home goes past that day when nobody needs the player, so one day at a time here.
	for i: int in 7:
		if str(s(h)["stage"]) == "planned":
			does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
	equal(s(h)["stage"], "result", "it has been done")
	h._sim.firm.staff.end_day = int(firm(h)["day"])
	h._sim.end_day(int(firm(h)["day"]) + 1)
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	equal(staff(h)["hired"], "", "he has left")
	for mail: Dictionary in s(h)["mails"]:
		for line: String in SchoolWork.file()["mails"][str(mail["id"])]["lines"]:
			check(not (line.contains("{who}") and str(mail["values"].get("who", "")) == ""), "nobody is named: %s" % mail["id"])


## The day is full, and somebody has written. There is no more on the hooks.
func test_no_time_to_meet_anybody() -> void:
	var h: GameHost = daytime()
	Staff.forced = 1
	go(h, "office")
	does(h, HangNoteCommand.new())
	home_until(h, func() -> bool: return not (staff(h)["letters"] as Dictionary).is_empty())
	h._sim.firm.errands.used = h._sim.firm.errands.room()
	equal(now(h), "meet_full", "it is about the one who wrote, not about the papers")
	check(Guide.is_idle(now(h)), "and one goes home")


## A calendar hangs in the garage and in the office. What is done in a calendar is done where the player is.
func test_the_calendar_where_the_player_is() -> void:
	var h: GameHost = daytime()
	for place: String in ["garage", "office"]:
		go(h, place)
		for step: String in GuideErrands.IDLE:
			equal(GuideErrands.targets(h.get_state(), step), {"kind": "thing", "thing": "calendar"}, "%s in the %s" % [step, place])
	go(h, "school")
	equal(GuideErrands.targets(h.get_state(), "school_weekend"), {"kind": "none"}, "there is none at the school")


## A day has been agreed with the school, and Zeb's mail has not been answered. The day comes all the same, whichever button is pressed,
## and that morning the school is what the card asks for. When nobody goes there, it is asked for again.
func test_zeb_waits_and_the_school_day_comes() -> void:
	zeb_told = ""
	var h: GameHost = begun()
	go(h, "office")
	do_clinic(h, true)
	go(h, "garage")
	home_until(h, func() -> bool: return firm(h).has("school"))
	equal(str(firm(h)["zeb"]["stage"]), Zeb.ASKED, "he has not been answered")
	go(h, "school")
	does(h, SayCommand.new("agneta", "daytime"))
	go(h, "garage")
	does(h, SayCommand.new("agneta", "come"))
	equal(now(h), "zeb_asks", "his mail lies there")
	var day: int = int(s(h)["go_day"])
	var save: Dictionary = h.to_save()
	for button: bool in [true, false]:
		h = host()
		check(h.load_save(JSON.parse_string(JSON.stringify(save)) as Dictionary), "loads")
		while int(firm(h)["day"]) < day:
			does(h, EndDayCommand.new() if button else EndDayCommand.new(int(firm(h)["day"]) + 1))
		equal([int(firm(h)["day"]), now(h)], [day, "go_school_day"], "the day is not jumped past, and the school goes before the mail")
	rest(h)
	equal(s(h)["stage"], "daytime", "nobody was there")
	for turn: int in 3:
		if now(h) == "zeb_asks":
			does(h, SettleZebCommand.new("not_now"))
	equal(now(h), "school_come_mail", "and another day is asked for")
