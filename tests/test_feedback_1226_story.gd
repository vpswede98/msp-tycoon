extends "res://tests/case_zeb.gd"
## What the player pointed out on 26 December about the story: what can be said to Rolf, what has to be read before Zeb is sent, the answer to
## Lars-Åke, what is said when Zeb is sent, the school day that was missed, and the box in Zeb's bag. And the calendar at the office.


# ---------------------------------------------------------------------------
# The calendar at the office

func test_the_calendar_at_the_office_is_pointed_to() -> void:
	var state: Dictionary = {"place": {"at": OutWork.OFFICE}, "firm": {"office": {"state": "rented"}}}
	equal(GuideZeb.targets(state, "zeb_wait"), {"kind": "thing", "thing": "calendar"}, "the evening can end at the office too")
	state["firm"]["office"]["state"] = "offered"
	equal(GuideZeb.targets(state, "zeb_wait"), {"kind": "none"}, "not before the room is ours")


# ---------------------------------------------------------------------------
# Rolf on the phone

func test_rolf_is_asked_before_anything_answers_him() -> void:
	var h: GameHost = begun()
	go(h, "office")
	does(h, RingErrandCommand.new("mill", ""))
	equal(Errands.phone_lines(h._sim, "mill"), ["screen"], "only the question, when he has picked up")
	for line: String in ["two_minutes", "sooner"]:
		refused(h.submit(RingErrandCommand.new("mill", line)), "UNKNOWN_LINE", "%s answers something he has not said" % line, "line")
	does(h, RingErrandCommand.new("mill", "screen"))
	equal(Errands.phone_lines(h._sim, "mill"), ["two_minutes", "sooner"], "now that he has said no")
	h = reloaded(h)
	does(h, RingErrandCommand.new("mill", "sooner"))
	does(h, RingErrandCommand.new("mill", "two_minutes"))


# ---------------------------------------------------------------------------
# Read first, then send

## The customer has been in touch this evening, and nothing has been done about it.
func _waiting_for(id: String) -> GameHost:
	var before: String = str(Zeb.order()[Zeb.order().find(id) - 1])
	var h: GameHost = on_phone(before)
	solve(h, WAYS[before][0])
	does(h, HangUpZebCommand.new("done"))
	for turn: int in 120:
		if str((z(h).get("wants", {}) as Dictionary).get("id", "")) == id:
			return h
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	check(false, id + " never gets in touch")
	return h


func test_a_mail_is_read_before_he_is_sent() -> void:
	var h: GameHost = _waiting_for("driving")
	equal([bool(z(h)["wants"]["heard"]), GuideZeb.step(h.get_state())], [false, "zeb_read_mail"], "it is not known yet what it is")
	var target: Dictionary = GuideZeb.targets(h.get_state(), "zeb_read_mail")
	equal([target["kind"], target.get("window", "")], ["pc", "mail"], "the mail is marked, not the phone")
	var reply: Dictionary = h.submit(SendZebCommand.new())
	refused(reply, "NOT_HEARD", "nothing to tell him yet", "")
	check(str(reply["text"]).contains("Read the mail from Lars-Åke"), str(reply["text"]))
	h = reloaded(h)
	does(h, NoteSeenCommand.new("mail_customer_driving"))  # what opening it in Mail does, see MailRound
	equal([bool(z(h)["wants"]["heard"]), GuideZeb.step(h.get_state())], [true, "zeb_send"], "read")
	does(h, SendZebCommand.new())


func test_a_note_is_read_before_he_is_sent() -> void:
	for id: String in ["sewing", "two"]:
		var h: GameHost = _waiting_for(id)
		equal([bool(z(h)["wants"]["heard"]), GuideZeb.step(h.get_state())], [false, "zeb_read_note"], id + ": the note first")
		equal(GuideZeb.targets(h.get_state(), "zeb_read_note"), {"kind": "thing", "thing": ZebPlay.NOTE}, id + ": the note is marked")
		refused(h.submit(SendZebCommand.new()), "NOT_HEARD", id + ": nothing to tell him yet", "")
		does(h, NoteSeenCommand.new(Zeb.read_key(id)))
		equal(GuideZeb.step(h.get_state()), "zeb_send", id + ": read")
		does(h, SendZebCommand.new())


## A save where the mail was opened before this counted: it has been read.
func test_a_mail_that_was_read_before_counts() -> void:
	var h: GameHost = _waiting_for("driving")
	does(h, NoteSeenCommand.new("mail_customer_driving"))
	h = reloaded(h)
	equal(GuideZeb.step(h.get_state()), "zeb_send", "nothing to read again")


# ---------------------------------------------------------------------------
# The answer to Lars-Åke

func _his_mail(h: GameHost) -> Dictionary:
	for mail: Dictionary in SiteMail.mails(h.get_state()):
		if str(mail["id"]) == "customer_driving":
			return mail
	return {}


func test_lars_ake_gets_an_answer() -> void:
	var h: GameHost = _waiting_for("driving")
	var actions: Array = _his_mail(h).get("actions", [])
	equal(actions.size(), 1, "there is a button under his mail")
	if actions.is_empty():
		return
	check(str(actions[0]["words"]).contains("Zeb") and not str(actions[0]["words"]).contains("{"), str(actions[0]["words"]))
	does(h, NetCommand.from_dict(actions[0]["command"]))
	h = reloaded(h)
	var mail: Dictionary = _his_mail(h)
	equal([mail.has("actions"), str((mail.get("sent", {}) as Dictionary).get("text", ""))], [false, actions[0]["words"]], "it stands under his mail, and once")
	refused(h.submit(ReplyMailCommand.new("customer_driving", "come")), "ALREADY_ANSWERED", "not twice", "mail_id")
	does(h, NoteSeenCommand.new("mail_customer_driving"))
	does(h, SendZebCommand.new())


func test_he_can_be_answered_after_zeb_has_gone() -> void:
	var h: GameHost = _waiting_for("driving")
	send_him(h)
	check(_his_mail(h).has("actions"), "nobody has to answer first")
	does(h, ReplyMailCommand.new("customer_driving", "come"))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	solve(h, WAYS["driving"][0])
	does(h, HangUpZebCommand.new("done"))
	h = reloaded(h)
	check(_his_mail(h).has("sent") and not _his_mail(h).has("actions"), "the answer is still there when the job is done")


func test_nothing_to_answer_when_the_job_is_done() -> void:
	var h: GameHost = _waiting_for("driving")
	send_him(h)
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	solve(h, WAYS["driving"][0])
	does(h, HangUpZebCommand.new("done"))
	check(not _his_mail(h).is_empty() and not _his_mail(h).has("actions"), "no button under an old job")
	refused(h.submit(ReplyMailCommand.new("customer_driving", "come")), "NO_ANSWER", "nothing to answer", "mail_id")
	refused(h.submit(ReplyMailCommand.new("customer_florist", "come")), "NO_MAIL", "she called", "mail_id")


# ---------------------------------------------------------------------------
# What is said when he is sent

func test_every_dispatch_is_a_short_call() -> void:
	for id: String in Zeb.summer():
		var words: Dictionary = Zeb.info(id)["wants"]
		check(str(words["you"]) != "" and str(words["zeb"]).contains("call"), "%s: he says that he calls from there: %s" % [id, words["zeb"]])
		equal(str(words["zeb"]), str(words["zeb"]).to_lower(), id + ": he writes without capitals")
		check(str(words["how"]) == "call" or str(words.get("first", "")).begins_with("Read the "), id + ": what to read first is said")
	var play: Dictionary = (load("res://game/play/zeb_play.gd") as Script).get_script_constant_map()
	check(play.has("PASSES_SECONDS") and not play.has("TOLD_TWICE"), "nobody is left out, and the ride takes a moment on the screen")
	check(str(CallSheet.words()["play"].get("later", "")) != "", "which says how long it was")


# ---------------------------------------------------------------------------
# The school day that was missed

## The day the player has promised has come.
func _promised() -> GameHost:
	var h: GameHost = daytime()
	does(h, SayCommand.new("agneta", "come"))
	home_until(h, func() -> bool: return int(firm(h)["day"]) == int(s(h)["go_day"]))
	return h


func _school_mail_ids(h: GameHost) -> Array:
	return (s(h)["mails"] as Array).map(func(mail: Dictionary) -> String: return str(mail["id"]))


func test_a_missed_day_gets_a_mail_and_a_sorry() -> void:
	var h: GameHost = _promised()
	var promised: int = int(s(h)["go_day"])
	var reply: Dictionary = does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
	check(_school_mail_ids(h).has("agneta_missed"), "she writes that she waited: %s, %s" % [_school_mail_ids(h), reply.get("events")])
	check(int(firm(h)["day"]) > promised and GameDate.is_working_day(int(firm(h)["day"])), "the next school morning")
	h = reloaded(h)
	var mail: Dictionary = SiteMail._school_mails(h.get_state())[-1]
	var actions: Array = mail.get("actions", [])
	equal(actions.size(), 1, "she is answered under that mail")
	if actions.is_empty():
		return
	check(str(actions[0]["words"]).begins_with("Sorry") and str(actions[0]["text"]).contains("sorry") and not (str(actions[0]["words"]) + str(actions[0]["text"])).contains("{"), str(actions))
	does(h, NetCommand.from_dict(actions[0]["command"]))
	equal([s(h)["stage"], s(h)["go_day"]], ["planned", SchoolDay.next_school_day(int(firm(h)["day"]))], "a new day")
	check(not (s(h)["said"] as Array).has(SchoolWork.MISSED), "and that is the end of it")
	var written: int = _school_mail_ids(h).count("agneta_missed")
	home_until(h, func() -> bool: return int(firm(h)["day"]) == int(s(h)["go_day"]))
	does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
	equal(_school_mail_ids(h).count("agneta_missed"), written + 1, "missed again, and she writes again")


func test_whoever_went_there_is_not_told_that_nobody_came() -> void:
	var h: GameHost = _promised()
	go(h, "school")
	go(h, "garage")
	h = reloaded(h)
	does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
	check(not _school_mail_ids(h).has("agneta_missed") and not (s(h)["said"] as Array).has(SchoolWork.MISSED), "the player was there: %s" % [_school_mail_ids(h)])
	var actions: Array = (SiteMail._school_mails(h.get_state())[-1] as Dictionary).get("actions", [])
	if not actions.is_empty():
		check(not str(actions[0]["words"]).contains("Sorry"), str(actions[0]["words"]))


# ---------------------------------------------------------------------------
# The box in his bag

func _carried(h: GameHost) -> Array:
	return (call_of(h)["bag"] as Array).filter(func(one: Dictionary) -> bool: return bool(one["carried"])).map(func(one: Dictionary) -> String: return one["item"])


func _offered(h: GameHost, kind: String, item: String) -> bool:
	return (call_of(h)["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return str(one["kind"]) == kind and str(one["from"]) == item)


func test_the_switch_is_in_the_bag_and_can_come_out() -> void:
	var h: GameHost = on_phone("two")
	equal(_carried(h), ["s8"], "the switch is packed from the start")
	check((call_of(h)["said"] as Array).any(func(one: Dictionary) -> bool: return str(one["text"]).contains("put the s8 in")), "and he says so")
	check(_offered(h, "unpack", "s8") and not _offered(h, "unpack", "r5"), "it can be taken out")
	var reply: Dictionary = does(h, SuggestZebCommand.new("unpack", "s8"))
	check(str(reply["text"]).contains("tallnet s8"), str(reply["text"]))
	equal(_carried(h), [], "nothing in the bag")
	h = reloaded(h)
	equal(_carried(h), [], "also after loading")
	refused(h.submit(SuggestZebCommand.new("unpack", "s8")), "CANNOT_SUGGEST", "it is not in there", "from")
	does(h, SuggestZebCommand.new("pack", "r5"))
	equal(_carried(h), ["r5"], "either can be packed")
	does(h, SuggestZebCommand.new("unpack", "r5"))
	does(h, SuggestZebCommand.new("pack", "s8"))
	equal(_carried(h), ["s8"], "and put back")
	does(h, SuggestZebCommand.new("go", "bakery"))
	check(not _offered(h, "unpack", "s8") and _offered(h, "box", "s8"), "once he is somewhere the box is there to be used")


## From a save made before there was anything in the bag from the start.
func test_an_old_save_of_the_two_gets_the_switch() -> void:
	var h: GameHost = _waiting_for("two")
	send_him(h)
	check(not (h._sim.firm.zeb.call["told"] as Dictionary).has("bag"), "nothing has been said about the bag")
	h = reloaded(h)
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	equal(_carried(h), ["s8"], "it is there when he calls")


# ---------------------------------------------------------------------------
# The 2-hours-a-month deal stays once a month, all the way through

func test_zeb_free_deal_stays_once_a_month() -> void:
	var h: GameHost = written()
	does(h, SettleZebCommand.new("free"))
	var days: Array[int] = []
	for id: String in Zeb.summer():
		until(h, func() -> bool: return bool(z(h)["rings"]))
		days.append(h._sim.firm.day)
		does(h, AnswerZebCommand.new())
		solve(h, WAYS[id][0])
		does(h, HangUpZebCommand.new("done"))
	for i: int in range(1, days.size()):
		check(days[i] - days[i - 1] >= int(Zeb.value("free_every")), "call %d waits about a month after call %d: %d days" % [i + 1, i, days[i] - days[i - 1]])
	for turn: int in 65:
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	var call5_day: int = int(h._sim.firm.zeb.done[-1]["day"])
	var own_days: Array = (firm(h)["book"] as Array).filter(func(line: Dictionary) -> bool: return str(line["text"]).contains("Small jobs that Zeb does by himself")).map(func(line: Dictionary) -> int: return int(line["day"]))
	check(not own_days.is_empty(), "he does 2 h of small jobs a month afterwards")
	var call5_bill: int = OutWork._bill_day_from(h._sim.firm, call5_day)
	check(int(own_days[0]) > call5_bill, "not in the same billing month as his fifth call: call5_bill=%d, own=%s" % [call5_bill, own_days])
