extends "res://tests/case_zeb.gd"
## The note goes up again: after "nobody", after somebody has left, and when the school's job is done.


## What Zeb is told when he asks for work, which he does while the note hangs there. Each way is played.
var _deal: String = "not_now"


## The step, when Zeb has been seen to: he is answered, and talked through what he rings about.
func now(h: GameHost) -> String:
	for turn: int in 12:
		match super(h):
			"zeb_asks":
				does(h, SettleZebCommand.new(_deal))
			"zeb_rings":
				does(h, AnswerZebCommand.new())
			"zeb_on_phone", "zeb_on_paper", "zeb_his_drawing", "zeb_on_road":
				solve(h, WAYS[str(call_of(h)["id"])][0])
			"zeb_works":
				does(h, HangUpZebCommand.new("done"))
			"zeb_left":
				go(h, "garage")
			var step:
				return step
	return super(h)


## Everybody who is to write has written and has been asked two things. Returns {who: [questions]}.
func meet_all(h: GameHost) -> Dictionary:
	var out: Dictionary = {}
	while not bool(staff(h)["all_written"]) or (staff(h)["met"] as Dictionary).size() < (staff(h)["letters"] as Dictionary).size():
		for who: String in staff(h)["letters"]:
			if (staff(h)["met"] as Dictionary).has(who) or int(e(h)["left"]) == 0:
				continue
			equal(now(h), "meet", "somebody has written")
			go(h, "office")
			does(h, MeetCommand.new(who))
			out[who] = (staff(h)["questions"][who] as Array).slice(0, 2)
			for question: String in out[who]:
				does(h, SayCommand.new(who, question))
		if not bool(staff(h)["all_written"]) or (staff(h)["met"] as Dictionary).size() < (staff(h)["letters"] as Dictionary).size():
			go(h, "garage")
			rest(h)
		if out.size() > 4 or not _turns_left():
			break
	return out


var _turns: int = 0


func _turns_left() -> bool:
	_turns += 1
	return _turns < 40


## "Nobody", twice. The second time all of them write, and one who has not written before.
func test_after_nobody() -> void:
	for deal: String in ["not_now", "both"]:
		_deal = deal
		zeb_told = deal
		_after_nobody()


func _after_nobody() -> void:
	_turns = 0
	var h: GameHost = daytime()
	Staff.forced = 1
	go(h, "office")
	check(bool(staff(h)["can_hang"]), "it can go up")
	check(str(staff(h)["costs"]["somebody"]).contains("7 350") and str(staff(h)["costs"]["somebody"]).contains("third month"), "what it costs is said: " + str(staff(h)["costs"]))
	does(h, HangNoteCommand.new())
	refused(h.submit(HangNoteCommand.new()), "NOT_NOW", "it hangs there")
	var asked: Dictionary = meet_all(h)
	equal(asked.keys(), ["malin", "kent_ove", "dragan"], "three the first time")
	does(h, HireCommand.new("nobody"))
	equal(now(h), "school_come_mail", "nobody is an answer")
	equal(GuideErrands.targets(h.get_state(), "school_come_mail")["device"], OutWork.OFFICE_PC, "her mail on the computer in the office is marked")
	for text: String in [str(staff(h)["costs"]["somebody"]), str(staff(h)["costs"]["nobody"]), "%s kr" % GuideErrands.values(h.get_state())["job"]]:
		check(not text.contains(".0 kr") and text.contains(" kr"), "whole kronor: " + text)
	go(h, "office")
	does(h, HangNoteCommand.new())
	equal(now(h), "wait_letters", "it hangs there again")
	reloaded(h)
	_turns = 0
	var again: Dictionary = meet_all(h)
	equal(again.keys(), ["malin", "kent_ove", "dragan", "marita"], "and one more the second time")
	for who: String in asked:
		check((again[who] as Array).all(func(line: String) -> bool: return not (asked[who] as Array).has(line)), who + " is asked something else")
		check(str(staff(h)["people"][who]["letter"]) != str(Staff.info(who)["letter"]), who + " does not send the same letter again")
	equal(now(h), "choose", "all have written")
	go(h, "office")
	does(h, HireCommand.new("marita"))
	equal(now(h), "write_paper", "and it goes on")
	sent(h, ["where", "try_all"], "", "")
	check(told(h).has("own_idea") and told(h).has("tried_all"), "it works when she leaves: " + str(told(h)))
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "again")
	equal((s(h)["mails"] as Array)[-1]["id"], "agneta_staff", "and the next morning somebody else is without")
	sent(h, ["what", "try_all"], "time", "480")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	reloaded(h)


## The player went there by themselves and the school is done. Somebody can be hired all the same, and then the school can pay by the month.
func test_when_the_school_is_done() -> void:
	for deal: String in ["not_now", "both"]:
		_deal = deal
		zeb_told = deal
		_when_the_school_is_done()


func _when_the_school_is_done() -> void:
	var h: GameHost = daytime([20000, 0])
	Staff.forced = 1
	does(h, SayCommand.new("agneta", "come"))
	home_until(h, func() -> bool: return int(firm(h)["day"]) == int(s(h)["go_day"]))
	go(h, "school")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.199"))
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	does(h, SayCommand.new("agneta", "each"))
	go(h, "office")
	does(h, HangNoteCommand.new())
	var step: String = now(h)
	check(str(s(h)["stage"]) == "over" and step in (["wait_letters"] if _deal == "not_now" else ["wait_letters", "meet", "zeb_customer", "zeb_read_mail", "zeb_read_note", "zeb_send"]), "the school is as done as it was: %s" % step)
	reloaded(h)
	home_until(h, func() -> bool: return (staff(h)["letters"] as Dictionary).has("kent_ove"))
	go(h, "office")
	does(h, MeetCommand.new("kent_ove"))
	does(h, HireCommand.new("kent_ove"))
	equal([s(h)["stage"], staff(h)["can_hang"]], ["over", false], "he works here")
	# With Zeb in the firm one of the customers may be waiting for him.
	check(now(h) in (["wait_salary"] if _deal == "not_now" else ["wait_salary", "zeb_customer", "zeb_read_mail", "zeb_read_note", "zeb_send"]), "and it leads on: " + now(h))
	does(h, SayCommand.new("agneta", "month"))
	equal(s(h)["contract"], "month", "and the school pays by the month")
	go(h, "garage")
	home_until(h, func() -> bool: return int(staff(h)["months"]) == 1)


## Somebody who leaves before the school was done, and then the note.
func test_after_somebody_has_left() -> void:
	var h: GameHost = with("kent_ove", [20000, 0])
	does(h, GiveNoticeCommand.new())
	h._sim.end_day(int(firm(h)["day"]) + 31)
	equal([staff(h)["hired"], s(h)["stage"], staff(h)["can_hang"]], ["", "daytime", true], "nobody is going there now")
	go(h, "office")
	equal(now(h), "hang_note", "it leads on")
	does(h, HangNoteCommand.new())
	check((staff(h)["letters"] as Dictionary).is_empty(), "the old letters are put away")
	_turns = 0
	equal(meet_all(h).keys(), ["malin", "kent_ove", "dragan"] if not (staff(h)["before"] as Dictionary).has("dragan") else ["malin", "kent_ove", "dragan", "marita"], "they write again, and Kent-Ove too")
	go(h, "office")
	does(h, HireCommand.new("dragan"))
	equal(now(h), "write_paper", "and on it goes")
