extends "res://tests/case_spring.gd"
## January from the two letters to who gets us first: the days things come, every way through with its end, every no, what is found in the home, the pad,
## how she chooses between two envelopes, and the money of somebody who is employed.


func _date(h: GameHost) -> String:
	return str(firm(h)["date"]["text"])


# ---------------------------------------------------------------------------
# The days

func test_the_days_of_january() -> void:
	equal(_date(on("letters")), "Wednesday 7 January", "two letters")
	equal(_date(on("chairs")), "Tuesday 13 January", "three chairs")
	var h: GameHost = on("morning")
	equal(_date(h), "Monday 19 January", "the home")
	equal(int(firm(h)["clock"]), GameDate.minutes_of("09:35"), "in the morning")
	equal(str(h.get_state()["place"]["at"]), "garage", "it begins at home")
	equal(_date(on("answer")), "Wednesday 21 January", "the envelopes")
	equal(its(h)["dates"]["open"], "Wednesday 21 January", "as she said")
	equal(str(SpringJob.said_values(h._sim.firm)["start_date"]), "Wednesday 28 January", "and the work after that")


## Whatever day the letters come, the home is on a Monday, the envelopes on the Wednesday after it, and everything else fits in before.
func test_the_days_hold_whenever_it_begins() -> void:
	for from: int in range(GameDate.day_of(2009, 1, 7), GameDate.day_of(2009, 12, 20)):
		if not GameDate.is_working_day(from):
			continue
		var visit: int = SpringDays.visit_after(from)
		var label: String = str(GameDate.of(from)["text"])
		equal([GameDate.weekday_of(visit), GameDate.is_working_day(visit), GameDate.is_working_day(visit + 2)], [0, true, true], label + ": a Monday and a Wednesday of work")
		check(SpringDays.chairs_after(GameDate.add_working_days(from, 3)) < visit, label + ": the chairs are before the home")


func test_the_letters_wait_for_a_quiet_evening() -> void:
	spring_opened()
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save())), "it loads")
	var firm_now: Firm = h._sim.firm
	check(SpringDays.is_ready(firm_now), "nothing else goes on")
	firm_now.staff.looking = true
	check(not SpringDays.is_ready(firm_now), "not while a note hangs in the window")
	firm_now.staff.looking = false
	firm_now.school.stage = SchoolJob.PLANNED
	check(not SpringDays.is_ready(firm_now), "not while the school waits")
	firm_now.school.stage = SchoolJob.OVER
	SpringJob.forced = 0
	check(not SpringDays.is_ready(firm_now), "and not when it is off")


## The calendar names every day that is ahead, and never one that has gone.
func test_the_calendar() -> void:
	for point: String in POINTS:
		var h: GameHost = on(point)
		var ahead: Array[Dictionary] = SpringDays.waiting(h._sim.firm)
		equal(ahead.size(), 1, point + ": what is ahead")  # after the answer it is the day the first home is done
		for one: Dictionary in ahead:
			check(int(one["day"]) > h._sim.firm.day, point + ": it is ahead")
			check(not str(one["text"]).contains("{") and str(one["text"]) != "", point + ": it says what: " + str(one["text"]))


# ---------------------------------------------------------------------------
# The letters

func test_the_letters_are_read_at_the_office() -> void:
	var h: GameHost = on("letters")
	go(h, "garage")
	refused(h.submit(ReadLetterCommand.new("homes")), "SPRING_LETTER_AT_OFFICE", "they lie on the desk there")
	refused(h.submit(SpringCallCommand.new("homes", "")), "SPRING_NOBODY_TO_CALL", "nobody has written, as far as we know", "who")
	go(h, "office")
	refused(h.submit(ReadLetterCommand.new("bank")), "SPRING_NO_LETTER", "only two", "which")
	var letter: Dictionary = does(h, ReadLetterCommand.new("homes"))
	check((letter["lines"] as Array).size() > 3 and str(letter["from"]).contains("Stavling"), "it is hers")
	go(h, "garage")
	does(h, ReadLetterCommand.new("homes"))  # it came along
	refused(h.submit(SpringCallCommand.new("homes", "wait")), "UNKNOWN_LINE", "first she picks up", "line")
	calls_up(h, "homes")
	equal(its(h)["calls"]["homes"], ["what", "who_else", "wait", "no"], "what there is to say")
	calls_up(h, "homes", "what")
	refused(h.submit(SpringCallCommand.new("homes", "what")), "UNKNOWN_LINE", "she has answered that", "line")
	check(calls_up(h, "homes", "wait").contains("Monday 19 January, at 09:50"), "she says when")
	check(not (its(h)["calls"] as Dictionary).has("homes"), "and that is all there is to say")


func test_both_can_be_told_no() -> void:
	var h: GameHost = on("letters")
	answers_letters(h, "no", "no")
	equal([its(h)["stage"], its(h)["hired"], its(h)["first"]], ["over", "nobody", ""], "nobody is needed at ten, and January goes on without them")
	_goes_on(h, "both told no")


## Nobody is waited for. After three evenings it is a no.
func test_letters_nobody_answers() -> void:
	var h: GameHost = on("letters")
	go(h, "garage")
	for _day: int in 3:
		equal(rules(h).stage, "letters", "they still wait on " + _date(h))
		does(h, EndDayCommand.new())
	equal([rules(h).stage, its(h)["letters"]["homes"]["answer"], its(h)["letters"]["shop"]["answer"]], ["over", "no", "no"], "and then they do not")
	_goes_on(h, "nobody answered")


## Both are answered, and nothing is said about the note. That is asked for in other words, and then it is taken as "I'll do it myself".
func test_a_note_that_nobody_decides_about() -> void:
	var h: GameHost = on("letters")
	answers_letters(h)
	equal(rules(h).stage, "letters", "it is not decided")
	go(h, "garage")
	var types: Array = (does(h, EndDayCommand.new())["events"] as Array).map(func(one: Dictionary) -> String: return str(one["type"]))
	check(types.has("spring_note_again") and not types.has("spring_letters_again"), "it is the note that is waited for: %s" % str(types))
	until(h, "morning", 4)  # the evening it is given up brings nothing, so nobody is brought in for it
	equal([its(h)["note"], its(h)["hired"], its(h)["letters"]["homes"]["answer"]], ["none", "nobody", "wait"], "and the home is still looked at")


func test_one_letter_that_nobody_answers() -> void:
	var h: GameHost = on("letters")
	go(h, "office")
	does(h, ReadLetterCommand.new("shop"))
	calls_up(h, "shop")
	calls_up(h, "shop", "wait")
	until(h, "shop")
	equal([its(h)["letters"]["homes"]["answer"], its(h)["note"], its(h)["hired"]], ["no", "none", "nobody"], "the homes are told nothing, and nobody is looked for")
	check(calls_up(h, "shop").contains("Lagerlund"), "he wants to know")
	calls_up(h, "shop", "first")
	equal([its(h)["stage"], its(h)["first"]], ["over", "shop"], "he gets us first")
	_goes_on(h, "only the shop")


# ---------------------------------------------------------------------------
# The note and the chairs

func test_the_note_can_be_put_up_after_all() -> void:
	var h: GameHost = on("letters")
	go(h, "office")
	does(h, SkipNoteCommand.new())
	refused(h.submit(SkipNoteCommand.new()), "SPRING_NO_NOTE", "that has been said")
	does(h, HangNoteCommand.new())
	equal([its(h)["note"], its(h)["hired"], firm(h)["staff"]["looking"]], ["up", "", true], "it hangs")
	refused(h.submit(HangNoteCommand.new()), "NOT_NOW", "there is one note")
	answers_letters(h)
	equal(rules(h).stage, "note", "now they are waited for")


func test_three_come_and_each_is_asked_two_things() -> void:
	var h: GameHost = on("chairs")
	go(h, "office")
	equal(its(h)["applicants"], ["malin", "kent_ove", "dragan"], "the three")
	refused(h.submit(HireCommand.new("malin")), "NOT_MET", "nobody has talked to her", "who")
	refused(h.submit(MeetCommand.new("marita")), "NOT_NOW", "she has not written", "who")
	var used: int = h._sim.firm.errands.used
	for who: String in its(h)["applicants"]:
		does(h, TalkCommand.new(who, ""))
		does(h, MeetCommand.new(who))
		var left: Array = firm(h)["staff"]["questions"][who]
		equal(left.size(), 4, who + " can be asked four things")
		check(not left.has("school") and not left.has("router"), who + " is not asked about the school")
		for line: String in left.slice(0, 2):
			check(str(does(h, SayCommand.new(who, line))["text"]) != "", who + " answers")
		equal(firm(h)["staff"]["questions"][who], [], "and there is time for two")
	equal(h._sim.firm.errands.used, used, "they were here already, so nothing else has to wait")
	var reply: Dictionary = does(h, HireCommand.new("dragan"))
	check(str(reply["text"]) != "", "he says something")
	equal((reply["others"] as Dictionary).keys(), ["malin", "kent_ove"], "and so do the other two")
	equal([its(h)["hired"], firm(h)["staff"]["hired"], its(h)["stage"], firm(h)["staff"]["looking"]], ["dragan", "dragan", "before", false], "he works here")


func test_nobody_and_then_marita() -> void:
	var h: GameHost = on("chairs")
	go(h, "office")
	equal((does(h, HireCommand.new("nobody"))["others"] as Dictionary).size(), 3, "all three say something")
	equal(rules(h).stage, "note", "the note is still there")
	until(h, "chairs")
	equal([_date(h), its(h)["applicants"]], ["Thursday 15 January", ["marita"]], "one more has read it")
	go(h, "office")
	does(h, MeetCommand.new("marita"))
	does(h, HireCommand.new("marita"))
	equal([its(h)["stage"], its(h)["hired"]], ["before", "marita"], "she works here")


func test_nobody_at_all() -> void:
	var h: GameHost = on("chairs")
	go(h, "office")
	does(h, HireCommand.new("nobody"))
	until(h, "chairs")
	go(h, "office")
	does(h, HireCommand.new("nobody"))
	equal([its(h)["stage"], its(h)["hired"], firm(h)["staff"]["hired"], firm(h)["staff"]["looking"]], ["before", "nobody", "", false], "the player goes alone")
	until(h, "morning")
	does(h, VisitHomeCommand.new())
	equal(its(h)["goes"], "", "with nobody at the other end of the tape")


func test_chairs_nobody_comes_to() -> void:
	var h: GameHost = on("chairs")
	go(h, "garage")
	until(h, "morning", 4)  # the evening they give up brings nothing, so nobody is brought in for it
	equal([its(h)["hired"], firm(h)["staff"]["looking"]], ["nobody", false], "they have given up, and the note is down")


func test_the_note_is_taken_down() -> void:
	var h: GameHost = on("note")
	does(h, SkipNoteCommand.new())
	equal([rules(h).stage, its(h)["note"], its(h)["hired"], firm(h)["staff"]["looking"]], ["before", "none", "nobody", false], "before anybody has come")


## Whoever has somebody already is not asked about a note.
func test_somebody_works_here_already() -> void:
	opened("dragan")
	Care.forced = 0
	Auction.forced = 0
	SpringJob.forced = 1
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save("dragan"))), "it loads")
	until_letters(h)
	if not rules(h).is_on():
		return
	equal([its(h)["note"], its(h)["hired"], its(h)["can_hang"]], ["has", "dragan", false], "no note")
	answers_letters(h)
	equal(rules(h).stage, "before", "and no chairs")
	until(h, "morning")
	does(h, VisitHomeCommand.new())
	equal(its(h)["goes"], "dragan", "he comes along")


# ---------------------------------------------------------------------------
# In the home

func test_there_and_nowhere_else() -> void:
	var early: GameHost = on("before")
	refused(early.submit(VisitHomeCommand.new()), "UNKNOWN_PLACE", "not before the day")
	var h: GameHost = on("looking")
	equal(h.get_state()["place"]["at"], SpringJob.SITE, "we are there")
	equal(int(firm(h)["clock"]), GameDate.minutes_of("09:50"), "on time")
	refused(h.submit(EndDayCommand.new()), "SPRING_STILL_THERE", "nobody sleeps there")
	refused(h.submit(GoCommand.new("garage")), "SPRING_STILL_THERE", "and it is left by the front door")
	does(h, LeaveHomeCommand.new())
	equal([h.get_state()["place"]["at"], (h.get_state()["place"]["known"] as Array).has(SpringJob.SITE)], ["office", false], "in our office, and off the map")
	refused(h.submit(LookAtHomeCommand.new("ha_lift")), "SPRING_NOT_THERE", "it cannot be looked at from here")


func test_everything_can_be_looked_at() -> void:
	var h: GameHost = on("looking", "nobody")
	for spot: String in SpringPrice.spots():
		var first: Dictionary = does(h, LookAtHomeCommand.new(spot))
		check(bool(first["first"]) and str(first["text"]) != "", spot + " says something")
		check(not bool(does(h, LookAtHomeCommand.new(spot))["first"]), spot + " is seen once")
	refused(h.submit(LookAtHomeCommand.new("the_moon")), "SPRING_NOTHING_THERE", "not that", "spot")
	for way: Dictionary in SpringPrice.value("ways"):
		var metres: float = float(does(h, MeasureHomeCommand.new(way["ends"][0], way["ends"][1]))["metres"])
		equal(float(does(h, MeasureHomeCommand.new(way["ends"][1], way["ends"][0]))["metres"]), metres, "it is as long from the other end")
	refused(h.submit(MeasureHomeCommand.new("radio_top", "ceiling_office")), "SPRING_ROUND_THE_CORNER", "the tape does not bend", "to")
	refused(h.submit(MeasureHomeCommand.new("radio_top", "radio_top")), "SPRING_SAME_END", "two ends", "to")
	refused(h.submit(MeasureHomeCommand.new("radio_top", "ha_lift")), "SPRING_NO_TAPE_THERE", "nothing to hold on to", "to")
	# The lift is only asked about, so everything but that has been found with the eyes.
	equal(SpringPrice.finds().map(func(one: Dictionary) -> String: return one["id"]).filter(func(id: String) -> bool: return not SpringPrice.has_found(rules(h), id)), ["medicine", "lift"], "what has to be asked")
	equal(SpringPrice.late_hours(rules(h)), 3, "and what it costs not to have")


## What hangs on the walls is about the week we come in, whenever that is.
func test_the_dates_on_the_walls() -> void:
	var spring: SpringJob = rules(on("looking"))
	check(SpringPrice.look_text(spring, "board").contains("Thursday 22 January"), SpringPrice.look_text(spring, "board"))
	check(SpringPrice.look_text(spring, "schedule").contains("weeks 4 and 5"), SpringPrice.look_text(spring, "schedule"))
	spring.visit_day = GameDate.day_of(2009, 2, 2)
	check(SpringPrice.look_text(spring, "board").contains("Thursday 5 February"), SpringPrice.look_text(spring, "board"))
	check(SpringPrice.look_text(spring, "schedule").contains("weeks 6 and 7"), SpringPrice.look_text(spring, "schedule"))


## She has eleven minutes, and there is more to ask than that.
func test_eleven_minutes() -> void:
	var h: GameHost = on("looking")
	equal(SiteTalk.says(h.get_state(), "manager"), [] as Array[String], "she says good morning first")
	var reply: Dictionary = does(h, TalkCommand.new("manager", ""))
	equal([reply["topic"], reply["minutes_left"]], ["first", 11], "she has all of them left")
	check(not (its(h)["home"]["paper"] as Dictionary).is_empty(), "and her paper is in our hand")
	var asked: int = 0
	while not SiteTalk.says(h.get_state(), "manager").is_empty():
		reply = does(h, TalkCommand.new("manager", SiteTalk.says(h.get_state(), "manager")[0]))
		asked += 1
	check(asked < 6 and int(reply["minutes_left"]) >= 0, "not everything can be asked: %d, %s left" % [asked, str(reply["minutes_left"])])
	equal(SiteTalk.topic(h.get_state(), "manager"), "gone", "that was it")
	refused(h.submit(TalkCommand.new("manager", "houses")), "UNKNOWN_LINE", "she has no time", "line")


## Everything can be learnt in more than one way, or by asking somebody who has all day.
func test_everything_can_be_found() -> void:
	var h: GameHost = on("looking", "nobody")
	for spot: String in SpringPrice.spots():
		does(h, LookAtHomeCommand.new(spot))
	does(h, MeasureHomeCommand.new("ceiling_lift", "ceiling_office"))
	for who: String in ["nurse", "electrician", "aunt"]:
		does(h, TalkCommand.new(who, ""))
		while not SiteTalk.says(h.get_state(), who).is_empty():
			does(h, TalkCommand.new(who, SiteTalk.says(h.get_state(), who)[0]))
		equal(SiteTalk.topic(h.get_state(), who), "after", who + " has said what there is to say")
	equal(SpringPrice.late_hours(rules(h)), 0, "nothing is left, and nobody has asked her a thing")


func test_what_ours_sees() -> void:
	for pair: Array in [["malin", "password"], ["kent_ove", "pipe"], ["dragan", "medicine"]]:
		var h: GameHost = on("looking", pair[0])
		check(SiteTalk.present(h.get_state()).has(pair[0]), pair[0] + " is there")
		var says: Dictionary = does(h, MeasureHomeCommand.new("floor_lift", "floor_office"))["says"]
		equal([says["who"], SpringPrice.has_found(rules(h), pair[1])], [pair[0], true], "%s says it with the tape: %s" % pair)
		equal(does(h, MeasureHomeCommand.new("floor_lift", "floor_office"))["says"], {}, "once")
		h = on("looking", pair[0])
		var said: Array = does(h, LeaveHomeCommand.new())["says"]
		equal([said.size(), said[0]["who"], said[1]["who"], SpringPrice.has_found(rules(h), pair[1])], [2, "manager", pair[0], true], "or in the car, and she runs after us with her paper")


## Whoever has found it already does not hear it as something new.
func test_ours_does_not_repeat_it() -> void:
	var h: GameHost = on("looking", "kent_ove")
	does(h, LookAtHomeCommand.new("pipe_through"))
	equal(does(h, MeasureHomeCommand.new("floor_lift", "floor_office"))["says"], {}, "he saw us look at it")


# ---------------------------------------------------------------------------
# The pad

func test_the_pad_says_what_is_known() -> void:
	var blind: Dictionary = its(on("pad", "nobody"))["pad"]
	var h: GameHost = on("looking", "nobody")
	does(h, TalkCommand.new("manager", ""))
	does(h, TalkCommand.new("manager", "houses"))
	does(h, TalkCommand.new("manager", "today"))
	does(h, MeasureHomeCommand.new("ceiling_lift", "ceiling_office"))
	does(h, LookAtHomeCommand.new("wall_concrete"))
	does(h, LeaveHomeCommand.new())
	var seen: Dictionary = its(h)["pad"]
	check((seen["lines"][0]["known"] as Array).size() > (blind["lines"][0]["known"] as Array).size(), "more is known")
	check((seen["lines"][0]["guess"] as Array).size() < (blind["lines"][0]["guess"] as Array).size(), "and less is guessed")
	check(str(seen["lines"][3]["known"]).contains("9 300"), "what they pay today")
	check(not str(blind["lines"][3]["known"]).contains("9 300"), "is not known to who has not asked")
	does(h, WritePadCommand.new("hours", 15))
	does(h, WritePadCommand.new("boxes", 8370))
	equal(its(h)["pad"]["added"], 15 * 450 + 8370, "it adds up what is there")
	does(h, WritePadCommand.new("hours", -1))
	equal([its(h)["pad"]["added"], its(h)["pad"]["lines"][0]["value"]], [8370, -1], "and rubs out")
	does(h, WritePadCommand.new("boxes", -1))
	equal(its(h)["pad"]["added"], -1, "with nothing there is no sum")
	# Neither the sum nor anything else says whether it is a good price.
	for word: String in ["good", "cheap", "expensive", "too much", "too little", "enough", "should cost", "%"]:
		var texts: String = JSON.stringify(SpringPrice.value("pad")).replace("a good place", "")
		check(not texts.contains(word), "the pad does not say \"%s\"" % word)


func test_the_pad_refuses_nonsense() -> void:
	var h: GameHost = on("pad")
	refused(h.submit(WritePadCommand.new("wages", 5)), "SPRING_NO_LINE", "no such line", "line")
	refused(h.submit(WritePadCommand.new("once", 100000)), "SPRING_BAD_PRICE", "too long for the line", "value")
	refused(h.submit(WritePadCommand.new("hours", 1000)), "SPRING_BAD_HOURS", "nobody has that many", "value")
	refused(h.submit(WritePadCommand.new("once", -2)), "SPRING_BAD_PRICE", "less than nothing", "value")
	refused(h.submit(WriteOfferCommand.new(["day", "day"])), "SPRING_NO_LINE", "twice", "lines")
	refused(h.submit(WriteOfferCommand.new(["visitors"])), "SPRING_NO_LINE", "nobody has seen that", "lines")
	refused(h.submit(WriteOfferCommand.new([3])), "SPRING_NO_LINE", "not a line", "lines")
	refused(h.submit(ShutEnvelopeCommand.new()), "SPRING_NO_ONCE", "no price", "once")
	does(h, WritePadCommand.new("once", 0))
	refused(h.submit(ShutEnvelopeCommand.new()), "SPRING_NO_MONTHLY", "half a price", "monthly")
	does(h, WritePadCommand.new("monthly", 0))
	does(h, ShutEnvelopeCommand.new())
	refused(h.submit(WritePadCommand.new("once", 5)), "SPRING_SHUT", "it is shut")
	refused(h.submit(WriteOfferCommand.new([])), "SPRING_SHUT", "all of it")
	refused(h.submit(ShutEnvelopeCommand.new()), "SPRING_SHUT", "once")
	var there: GameHost = on("looking")
	does(there, WritePadCommand.new("hours", 5))
	refused(there.submit(ShutEnvelopeCommand.new()), "SPRING_SHUT_AT_HOME", "that is done at home")


func test_the_paper_has_room_for_six() -> void:
	var h: GameHost = on("looking", "nobody")
	for spot: String in ["floor_times", "visitors_notice", "keyboard_note"]:
		does(h, LookAtHomeCommand.new(spot))
	does(h, LeaveHomeCommand.new())
	refused(h.submit(WriteOfferCommand.new(DEMANDS + ["floor", "visitors", "password"])), "SPRING_PAPER_FULL", "seven", "lines")
	does(h, WriteOfferCommand.new(DEMANDS + ["floor", "visitors"]))
	equal((its(h)["pad"]["offer"] as Array).filter(func(one: Dictionary) -> bool: return one["on"]).size(), 6, "six")


# ---------------------------------------------------------------------------
# Who gets it

func _with(once: int, monthly: int, says: Array, shut: bool = true) -> Dictionary:
	return SpringPrice.blank().merged({"once": once, "monthly": monthly, "says": says, "shut": shut}, true)


func test_how_she_chooses() -> void:
	var theirs: int = SpringPrice.theirs()
	equal(theirs, 14900 + 12 * 8400, "what the other envelope comes to in a year")
	var tenth: int = theirs + theirs / 10
	equal(SpringPrice.judge(_with(theirs, 0, DEMANDS)), "won", "the same price")
	equal(SpringPrice.judge(_with(theirs + 1, 0, DEMANDS)), "lost_dear", "one krona more")
	equal(SpringPrice.judge(_with(theirs + 1, 0, DEMANDS + ["visitors"])), "won_seen", "one more, and something she had not thought of")
	equal(SpringPrice.judge(_with(tenth, 0, DEMANDS + ["floor"])), "won_seen", "a tenth more")
	equal(SpringPrice.judge(_with(tenth + 1, 0, DEMANDS + ["floor"])), "lost_dear_seen", "and not a krona over that")
	equal(SpringPrice.judge(_with(0, 0, DEMANDS)), "won", "for nothing")
	for left_out: String in DEMANDS:
		equal(SpringPrice.judge(_with(0, 0, DEMANDS.filter(func(one: String) -> bool: return one != left_out) + ["floor"])), "lost_missing", "without " + left_out)
	equal(SpringPrice.judge(_with(0, 0, DEMANDS, false)), "none", "one that was never shut")


func _ends(h: GameHost, result: String, says: String, stage: String, first: String) -> String:
	until(h, "answer")
	equal(its(h)["envelope"]["result"], result, "what she chooses")
	var said: String = calls_up(h, "homes")
	check(said.contains(says), "%s: she says why: %s" % [result, said])
	equal([its(h)["stage"], its(h)["first"]], [stage, first], result + ": what comes of it")
	return said


func test_the_homes_first() -> void:
	var h: GameHost = on("sent")
	_ends(h, "won", "5 700 kronor cheaper", "shop", "homes")
	calls_up(h, "shop")
	equal(its(h)["calls"]["shop"], ["april", "no"], "there is no first place left to give away")
	refused(h.submit(SpringCallCommand.new("shop", "first")), "UNKNOWN_LINE", "not to him either", "line")
	calls_up(h, "shop", "april")
	equal([its(h)["stage"], its(h)["first"], its(h)["letters"]["shop"]["answer"]], ["over", "homes", "april"], "he writes again")
	_day_one(h)
	_goes_on(h, "the homes first")


## That somebody works for us was said on the evening they got the job. It is not said once more when the envelope is shut, nor when she has answered.
func test_what_jocke_says_while_we_wait() -> void:
	var h: GameHost = on("sent", "malin")
	var isp: Dictionary = OutWork.read_file("res://data/isp.json")
	equal(Guide.step(h.get_state()), "wait_salary", "nothing to do but go home")
	var first: Dictionary = OutWork.read_file("res://data/site_steps.json")["steps"]["wait_salary"]
	for key: String in ["say", "ask", "task"]:
		var line: String = SiteLines.step(h.get_state(), isp, "wait_salary", key)
		check(line != str(first[key]) and line.contains("Inger Stavling") and not line.contains("{"), "%s is about the envelope: %s" % [key, line])
	until(h, "answer")
	calls_up(h, "homes")
	calls_up(h, "shop")
	calls_up(h, "shop", "april")
	equal([its(h)["stage"], Guide.step(h.get_state())], ["over", "own_pay"], "somebody big pays from now on, so there is the own pay to decide about")
	does(h, SetOwnPayCommand.new(true))
	equal(Guide.step(h.get_state()), "wait_salary", "and the first payday is still to come")
	equal(SiteLines.step(h.get_state(), isp, "wait_salary", "say"), "The next date is the 25th. That's when Malin gets paid.", "which is what he says")


func test_the_homes_for_a_bit_more() -> void:
	var h: GameHost = on("looking", "kent_ove")
	does(h, LookAtHomeCommand.new("visitors_notice"))
	does(h, LeaveHomeCommand.new())
	price(h, 16000, 8800, DEMANDS + ["visitors"])
	_ends(h, "won_seen", "internet of their own", "shop", "homes")
	calls_up(h, "shop")
	calls_up(h, "shop", "no")
	equal([its(h)["stage"], its(h)["first"]], ["over", "homes"], "and the shop has been told no")


func test_too_dear() -> void:
	var h: GameHost = on("pad")
	price(h, 30000, 12000)
	_ends(h, "lost_dear", "58 300 kronor cheaper", "shop", "")
	calls_up(h, "shop")
	equal(its(h)["calls"]["shop"], ["first", "april", "no"], "the shop can be first")
	check(calls_up(h, "shop", "first").contains("Wednesday 28 January"), "and he knows when")
	equal([its(h)["stage"], its(h)["first"]], ["over", "shop"], "the shop first")
	_goes_on(h, "the shop first")


func test_too_dear_although_we_had_seen() -> void:
	var h: GameHost = on("looking", "nobody")
	does(h, LookAtHomeCommand.new("floor_times"))
	does(h, LeaveHomeCommand.new())
	price(h, 30000, 12000, DEMANDS + ["floor"])
	_ends(h, "lost_dear_seen", "while the floor is polished", "shop", "")


func test_something_missing_on_the_paper() -> void:
	var h: GameHost = on("pad")
	price(h, 1000, 1000, ["day", "same", "one"])
	_ends(h, "lost_missing", "the alarm centre", "shop", "")


func test_no_price_at_all() -> void:
	var h: GameHost = on("pad")
	_ends(h, "none", "only got one envelope", "shop", "")
	calls_up(h, "shop")
	calls_up(h, "shop", "no")
	equal([its(h)["stage"], its(h)["first"]], ["over", ""], "neither of them")
	_goes_on(h, "neither")


func test_not_going_there() -> void:
	var h: GameHost = on("morning")
	does(h, EndDayCommand.new())
	equal([its(h)["envelope"]["result"], (h.get_state()["place"]["known"] as Array).has(SpringJob.SITE)], ["absent", false], "she has given up on us")
	_ends(h, "absent", "nobody came", "shop", "")


## The shop has said no thanks to waiting, or has been told no: then the homes are the end of it.
func test_only_the_homes() -> void:
	var h: GameHost = on("letters")
	answers_letters(h, "wait", "no")
	does(h, SkipNoteCommand.new())
	until(h, "morning")
	does(h, VisitHomeCommand.new())
	does(h, LeaveHomeCommand.new())
	price(h, ONCE, MONTHLY)
	until(h, "over")
	equal([_date(h), its(h)["first"], its(h)["envelope"]["result"]], ["Wednesday 21 January", "homes", "won"], "a call is no day of its own, so she writes")
	check((its(h)["mails"][0]["lines"] as Array).any(func(line: String) -> bool: return line.contains("You get it")), "and says why: %s" % str(its(h)["mails"][0]["lines"]))


func test_nobody_picks_up() -> void:
	var h: GameHost = on("answer")
	until(h, "shop", 6)
	equal([_date(h), its(h)["first"]], ["Monday 26 January", "homes"], "Wednesday, Thursday and Friday she called, and it is ours all the same")
	var mail: Dictionary = its(h)["mails"][0]
	check((mail["lines"] as Array).any(func(line: String) -> bool: return line.contains("You get it")), "she has written it: %s" % str(mail["lines"]))
	until(h, "over", 6)
	equal(its(h)["letters"]["shop"]["answer"], "no", "and he has asked somebody else")


## The days after it are as before: nothing is left lying, and a month goes by.
## The homes are ours, so the first of them is done by hand. Here nothing is done at all, and Jocke does the rest. Tested in tests/test_home_day.gd.
func _day_one(h: GameHost) -> void:
	go(h, "garage")
	for _day: int in 30:
		if HomeDay.is_over(h._sim.firm):
			return
		if HomeDay.is_the_morning(h._sim.firm):
			does(h, VisitHomeCommand.new())
			does(h, LeaveHomeCommand.new())
		else:
			does(h, EndDayCommand.new())
	check(false, "the first home is never done")


func _goes_on(h: GameHost, label: String) -> void:
	go(h, "garage")
	var from: int = h._sim.firm.day
	for _day: int in 30:
		var asked: String = Guide.step(h.get_state())      # Barometerboden, February, March, April and the week with the phone have evenings of their own: see test_shop_day, test_february, test_march, test_april and test_phone_week
		check(not GuideSpring.owns(asked) or GuideStandard.owns(asked) or GuideBill.owns(asked) or GuideMarch.STEPS.has(asked) or GuideShop.STEPS.has(asked) or GuidePhone.STEPS.has(asked) or GuideSpring.LATER.has(asked), "%s: nobody asks for it on %s" % [label, _date(h)])
		does(h, EndDayCommand.new())
	check(h._sim.firm.day >= from + 28, label + ": a month has gone by")
	var april: Array = (OtherOne.words("calendar") as Dictionary).values() + (ThirdMonth.words("calendar") as Dictionary).values()
	var others: Array = StandardDay.waiting(h._sim.firm) + March.waiting(h._sim.firm) + Bill.waiting(h._sim.firm)
	for one: Dictionary in SpringDays.waiting(h._sim.firm):
		check(others.has(one) or april.any(func(text: String) -> bool: return str(one["text"]).contains(text.get_slice("}", text.count("}")).strip_edges())), "%s: nothing of January is ahead: %s" % [label, one["text"]])


# ---------------------------------------------------------------------------
# The two who are called besides

func test_agneta_pays_by_the_month() -> void:
	var h: GameHost = on("before")
	var school: SchoolJob = h._sim.firm.school
	school.stage = SchoolJob.OVER
	school.contract = "each"
	check((its(h)["calls"] as Dictionary).has("agneta"), "she can be asked")
	check(calls_up(h, "agneta", "month").contains("3 400"), "and says what it is")
	equal([school.contract, (its(h)["calls"] as Dictionary).has("agneta")], ["month", false], "once")
	var alone: GameHost = on("before", "nobody")
	alone._sim.firm.school.stage = SchoolJob.OVER
	alone._sim.firm.school.contract = "each"
	check(not (its(alone)["calls"] as Dictionary).has("agneta"), "not when nobody can come at ten")


# ---------------------------------------------------------------------------
# The money

## Until the salary and the bills have been paid twice: with plenty and with next to nothing. It never ends the game.
func _two_months(h: GameHost, money: int) -> Array:
	h._sim.firm.money = money
	go(h, "garage")
	for _day: int in 70:
		if h._sim.firm.staff.months >= 2:
			break
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal(h._sim.firm.staff.months, 2, "paid twice")
	return [h._sim.firm.money, h._sim.firm.loan]


func test_the_salary_with_plenty_and_with_nothing() -> void:
	var rich: Array = _two_months(on("before"), 40000)
	check(int(rich[1]) == 0 and int(rich[0]) < 40000, "it is taken from the account: %s" % str(rich))
	var poor: Array = _two_months(on("before"), 500)
	check(int(poor[1]) > 0 and int(poor[0]) >= 0, "Jocke lends what is missing: %s" % str(poor))
	equal(int(rich[0]) - 40000, int(poor[0]) - 500 - int(poor[1]), "and it costs the same")


func test_alone_costs_nothing() -> void:
	var h: GameHost = on("before", "nobody")
	var before: int = h._sim.firm.money
	until(h, "answer")
	check(h._sim.firm.staff.earned == 0 and h._sim.firm.money >= 0 and before >= 0, "nobody is paid")
