extends "res://tests/case_errands.gd"
## The call at ten: why each of them rings, what can be answered, and what letting it ring leads to.


func test_kent_ove_rings_for_what_is_missing() -> void:
	var h: GameHost = with("kent_ove")
	sent(h, ["try_all"], "", "")
	equal([staff(h)["stuck"], now(h), staff(h)["answers"]], ["page", "staff_rings", ["page", "come_home", "let_ring"]], "where are the settings?")
	reloaded(h)
	does(h, AnswerStaffCommand.new("page"))
	equal(staff(h)["stuck"], "what", "and what is to be changed?")
	refused(h.submit(AnswerStaffCommand.new("vouch")), "NOT_NOW", "that is not what he asked", "answer")
	refused(h.submit(AnswerStaffCommand.new("what", "range", "far")), "BAD_VALUE", "an address", "value")
	# A wrong number is typed in as it was said, and he sees that it did not help.
	does(h, AnswerStaffCommand.new("what", "range", "192.168.10.151"))
	equal(staff(h)["stuck"], "still", "one of them is still without")
	does(h, AnswerStaffCommand.new("what", "range", "192.168.10.199"))
	equal([s(h)["stage"], s(h)["mended"]], ["result", true], "then they all work")
	check(told(h).has("tried_all"), "he tried all of them")


func test_dragan_is_stopped_by_somebody_else() -> void:
	var h: GameHost = with("dragan")
	sent(h, ["what", "page"], "time", "480")
	equal([staff(h)["stuck"], s(h)["touched"]], ["teacher", false], "the teacher does not let him in")
	var weekday: int = int(firm(h)["date"]["weekday"])
	var reply: Dictionary = does(h, AnswerStaffCommand.new("vouch"))
	check(str(reply["text"]).contains("Agneta"), "Agneta puts it right: " + str(reply["text"]))
	if weekday in [1, 3]:
		equal(s(h)["stage"], "planned", "it is too late for him that day, so he goes the next school day")
		home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	equal([str(s(h)["stage"]) in ["result", "over"], s(h)["mended"]], [true, true], "and then it is done")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")


func test_dragan_leaves_at_two() -> void:
	for mobile: bool in [false, true]:
		var h: GameHost = with("dragan")
		if mobile:
			does(h, BuyForStaffCommand.new("mobile"))
		while GameDate.weekday_of(SchoolDay.next_school_day(int(firm(h)["day"]))) != 1:
			h._sim.end_day(int(firm(h)["day"]) + 1)
		sent(h, ["what"], "time", "480")
		equal(int(firm(h)["date"]["weekday"]), 1, "a Tuesday")
		does(h, AnswerStaffCommand.new("vouch"))
		equal(s(h)["stage"], "result" if mobile else "planned", "he handed the teacher his telephone" if mobile else "he has gone for his son")


func test_a_lesson_is_not_disturbed() -> void:
	for who: String in Staff.FIRST:
		var h: GameHost = with(who)
		sent(h, ["page", "what", "try_all", "vouch"], "typed", "192.168.10.201")
		equal([staff(h)["stuck"], s(h)["touched"]], ["lesson", false], who + " asks first")
		refused(h.submit(EndDayCommand.new()), "AT_WORK", "nothing else before it is answered")
		equal(firm(h)["clock"], 600, "it is ten in the morning")
		var reply: Dictionary = does(h, AnswerStaffCommand.new("let_ring"))
		check(str(reply["message"]) != "" and told(h)[-1] == "not_answered", who + " leaves a message")
		equal([firm(h)["clock"], h._sim.people.size()], [h._sim.firm.evening(), 1], "and the player comes home in the evening")
		equal([s(h)["stage"], now(h) in ["school_again", "school_weekend"]], ["again", true], who + ": nobody answered, and it goes on all the same")
		reloaded(h)


## With a mobile phone they stand beside the box and can try once more.
func test_the_mobile_rings_twice() -> void:
	var h: GameHost = with("kent_ove")
	does(h, BuyForStaffCommand.new("mobile"))
	sent(h, ["page"], "", "")
	equal(does(h, AnswerStaffCommand.new("let_ring"))["rings"], true, "he tries again")
	equal([firm(h)["clock"], staff(h)["stuck"], s(h)["at_work"]], [720, "what", true], "at twelve")
	reloaded(h)
	does(h, AnswerStaffCommand.new("what", "range", "192.168.10.199"))
	equal([s(h)["mended"], s(h)["at_work"], firm(h)["clock"]], [true, false, h._sim.firm.evening()], "and then it is done")
