extends "res://tests/case_care.gd"
## The autumn while Zeb works for the firm: his calls from the customers and the five evenings go on beside each other.

const Zebs := preload("res://tests/case_zeb.gd")

var _both: PackedStringArray = PackedStringArray()   ## days on which an evening came and he rang from somewhere new
var _calls: int = 0


## Day by day until the evening has come. Whoever calls is answered and helped.
func _come_to(h: GameHost, evening: String) -> void:
	go(h, "garage")
	for _day: int in 80:  # the save is from July, and the autumn begins in September
		if care_of(h).stage == evening:
			return
		var had: String = str(h._sim.firm.zeb.call.get("id", ""))
		var reply: Dictionary = does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
		var kinds: Array = (reply["events"] as Array).map(func(one: Dictionary) -> String: return str(one["type"]))
		if kinds.has("care") and (kinds.has("zeb_mail") or (had == "" and kinds.any(func(one: String) -> bool: return one == "zeb_rings" or one.begins_with("customer_")))):
			_both.append("%s: %s" % [firm(h)["date"]["text"], kinds])
		_help_zeb(h)
	check(false, "%s never comes: %s, office page '%s', step %s, Zeb %s on %d, papers %s" % [evening, firm(h)["date"]["text"], h._sim.firm.office.page, Guide.step(h.get_state()), h._sim.firm.zeb.stage, h._sim.firm.zeb.ring_day,
			h._sim.firm.errands.open_papers()])


func _help_zeb(h: GameHost) -> void:
	var zeb: Dictionary = firm(h).get("zeb", {})
	if zeb.is_empty():
		return
	var helper := Zebs.new()
	if str(zeb["stage"]) == Zeb.ASKED:
		does(h, SettleZebCommand.new("both"))
	helper.send_him(h)
	if bool(helper.z(h)["rings"]):
		does(h, AnswerZebCommand.new())
		helper.solve(h, Zebs.WAYS[str(h._sim.firm.zeb.call["id"])][0])
		does(h, HangUpZebCommand.new("done"))
		_calls += 1
	for problem: String in helper.failures:
		check(false, "Zeb's call: " + problem)


## The school's is put right there. The other two are only taken off their hooks.
func _finish_papers(h: GameHost) -> void:
	while not bool(Sites.opens(h._sim, "school")["open"]):
		does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
		_help_zeb(h)
	go(h, "school")
	does(h, SetDhcpCommand.new("s_box", true, c(h)["school"]["before_first"], c(h)["school"]["before_last"]))
	check(let_one_ask(h), "one in the front row asks for an address again")
	does(h, SetPasswordCommand.new("s_box"))
	go(h, "garage")
	for id: String in Care.papers():
		if str(h._sim.firm.errands.paper(id).get("state", "")) == Errands.OPEN:
			h._sim.firm.errands.paper(id)["state"] = Errands.DONE
	Care.look(h._sim)
	h._rest = {}  # written past the commands, so the calendar is worked out again


func test_the_five_evenings_beside_his_calls() -> void:
	var h: GameHost = before_care()
	Zeb.forced = 1
	for evening: int in [1, 2, 3, 4, 5]:
		_come_to(h, EVENINGS[evening])
		h = reloaded(h)
		check(h._sim.firm.zeb.stage == Zeb.WORKS, "he works for us on evening %d: %s" % [evening, h._sim.firm.zeb.stage])
		if evening < 5:
			call("finish_" + EVENINGS[evening], h)
			go(h, "garage")
	equal(Array(_both), [], "no evening begins on the day he rings from somewhere new")
	check(_calls > 0, "and he did ring")
	print("        he rang %d times before %s" % [_calls, firm(h)["date"]["text"]])
	_finish_papers(h)
	h = reloaded(h)


## The autumn ends here, and says so: not before the last evening is done. With "open_c2" off, or the story would go on.
## The auction in November belongs to a game that goes on after October, so it is out of this one.
func test_where_the_story_ends() -> void:
	Care.forced_c2 = 0
	Auction.forced = 0
	# This is the end of a story without the winter and the spring. Where the whole one ends is in tests/test_spring_end.gd.
	Roofs.forced = 0
	SpringJob.forced = 0
	var h: GameHost = at(4)
	check(not bool(EndDayCommand.rest(h._sim, h.get_state())["over"]), "not on the fourth")
	h = at(5)
	check(not bool(EndDayCommand.rest(h._sim, h.get_state())["over"]), "not while three papers hang")
	_finish_papers(h)
	for due: Dictionary in care_of(h).due.duplicate():
		does(h, InvoiceCareCommand.new(str(due["kind"])))
	for _day: int in 60:
		var rest: Dictionary = EndDayCommand.rest(h._sim, h.get_state())
		if bool(rest["over"]):
			break
		_help_zeb(h)
		end_day(h)
	var rest: Dictionary = EndDayCommand.rest(h._sim, h.get_state())
	check(bool(rest["over"]), "then it does: %s" % Guide.step(h.get_state()))
	check(SiteLines.step(h.get_state(), {}, Guide.step(h.get_state()), "task").contains("as far as the story goes"), "and the card says it: " + Guide.step(h.get_state()))
	Care.forced_c2 = -1
	Auction.forced = -1
	Roofs.forced = -1
	SpringJob.forced = -1


## The calendar gives the day of an evening nobody has spoken of, and not what it is.
func test_nobody_needs_you_before() -> void:
	var h: GameHost = at(1)
	finish_xray(h)
	go(h, "garage")
	var found: Dictionary = h._sim.firm.needed()
	check(bool(found["known"]), "there is a day: %s" % found)
	for event: Dictionary in Care.waiting(h._sim.firm):
		if int(event["day"]) == Care.next_day(h._sim.firm):
			check(bool(event.get("unforeseen", false)), "and nothing says what comes")


## An old paper that hangs keeps the three new ones away. Then the calendar promises no day, and the story is not said to be over either.
func test_an_old_paper_keeps_the_last_evening_away() -> void:
	var h: GameHost = at(4)
	finish_alone(h)
	go(h, "mill")
	var end: String = h._sim.peer_of("m_saw/eth0")
	unplug(h, "m_saw/eth0")
	go(h, "garage")
	h._sim.firm.errands.hang("mill", int(firm(h)["day"]))
	for _day: int in 3:
		var rest: Dictionary = EndDayCommand.rest(h._sim, h.get_state())
		check(not bool(rest["over"]), "not over: " + Guide.step(h.get_state()))
		var before: String = c(h)["stage"]
		var reply: Dictionary = does(h, EndDayCommand.new(int(rest["day"])))
		equal([before, c(h)["stage"]], ["alone", "alone"], "still the fourth")
		print("        %s: %s" % [firm(h)["date"]["text"], (reply["events"] as Array).map(func(one: Dictionary) -> String: return str(one["type"]))])
	go(h, "mill")
	cable(h, "m_saw/eth0", end)
	equal(str(h._sim.firm.errands.paper("mill")["state"]), Errands.DONE, "it is done")
	come_to(h, "papers")
