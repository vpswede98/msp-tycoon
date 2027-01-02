extends "res://tests/case_zeb.gd"
## The clinic's autumn and Zeb's own idea with both switched on, played together. One player does what the guide says, for both of them, and
## after every evening it is looked at that the two never want the same one, that no evening is empty, that the game saves and loads, and that
## what Zeb brought and cost on the 25th is what was agreed.
##
## The first test starts from a game that was played to 25 September 2008 (MSP_AUTUMN_SAVE names another). The others start from
## tests/saves/v7_nobody.json. TOGETHER_PRINT=1 prints every evening.

const REAL := "res://tests/saves/v8_september.json"


class Both extends "res://tests/story_care.gd":
	const CARE: PackedStringArray = ["xray", "log", "copy", "alone", "papers"]
	const ZEB_EVENTS: PackedStringArray = ["zeb_mail", "zeb_rings", "zeb_missed", "zeb_done", "zeb_home", "zeb_mum"]

	## The test that owns this one: it knows what to tell Zeb on the phone.
	var zeb: RefCounted
	## Lets the phone ring once on the evening of his idea, and goes home.
	var lets_zeb_ring: bool = false
	## Does nothing about the clinic's first evening until this day.
	var away_until: int = -1
	## What his mother is told.
	var mum_hears: String = "two_days"

	var days: PackedStringArray = PackedStringArray()
	var came: Dictionary = {}  # care evening -> the day it came
	var rang: PackedStringArray = PackedStringArray()  # every evening the phone was Zeb's in October
	var broken_promises: PackedStringArray = PackedStringArray()
	var bills: PackedStringArray = PackedStringArray()

	var _seen_day: int = -1
	var _months: int = 0
	var _book: int = 0
	var _promised: Array = []
	var _promised_stage: String = ""  # which evening of the clinic's the calendar meant
	var _shown: String = ""
	var _before_bill: Dictionary = {}
	var _start_day: int = -1

	## Two evenings can stand in the calendar with the same words, such as the night and the last one, so the words alone say nothing.
	static func is_promise_of(text: String, stage: String, evening: String) -> bool:
		return stage == evening and text == str(Care.value("evenings")[evening]["calendar"])

	static func date(day: int) -> String:
		return GameDate.of(day)["text"]

	func begin(from: GameHost) -> void:
		h = from
		_start_day = h._sim.firm.day
		_months = h._sim.firm.months().size()
		_book = h._sim.firm._book.size()
		plan["until"] = 5

	func play_on(stop_after: int) -> void:
		_day_begins({})
		var last: String = ""
		var same: int = 0
		var stood: String = ""
		for _time: int in 900:
			# Saved and loaded at every turn of either story, and every new evening: see _day_begins().
			var stands: String = JSON.stringify([care_of(h).stage, care_of(h).done, h._sim.firm.zeb.stage, h._sim.firm.zeb.done.size(), h._sim.firm.zeb.call.get("id", ""), h._sim.firm.zeb.call.get("state", ""), h._sim.firm.zeb.call.get("paper", 0), h._sim.firm.zeb.mum.get("state", "")])
			if stands != stood:
				stood = stands
				h = reloaded(h)
			var state: Dictionary = h.get_state()
			var step: String = Guide.step(state)
			if _all_done(stop_after, step):
				_card(step, state)
				break
			var devices: Dictionary = state["devices"]
			var now: String = JSON.stringify([step, state["place"]["at"], state["firm"], devices["router5"]["rules"], devices["k_xray"], devices["s_box"]])
			same = same + 1 if now == last else 0
			last = now
			if problems.size() > 8 or failures.size() > 8:
				break
			if same > 1:
				_problem("doing what it says changes nothing")
				break
			_card(step, state)
			if away_until >= 0 and care_of(h).stage == "xray" and not care_of(h).is_done("xray") and h._sim.firm.day < away_until and str(state["place"]["at"]) == "garage":
				_evening = []
				_day_begins(_sleep())
				continue
			_act(step, state)
		check(_all_done(stop_after, Guide.step(h.get_state())), "it comes to an end: at %s, %s" % [Guide.step(h.get_state()), firm(h)["date"]["text"]])

	## Whoever is done with the autumn can be met by the first evening after it: stop_after may be a Saturday. That one is test_care_c2's.
	func _all_done(stop_after: int, step: String) -> bool:
		return care_of(h).is_done("papers") and care_of(h).due.is_empty() and h._sim.firm.zeb.done.size() >= Zeb.order().size() \
				and h._sim.firm.zeb.call.is_empty() and str(h._sim.firm.zeb.mum.get("state", "done")) == "done" and h._sim.firm.day >= stop_after and (Guide.is_idle(step) or care_of(h).stage == Care.FIX) \
				and str(h.get_state()["place"]["at"]) == "garage"

	func _words(step: String, state: Dictionary) -> Dictionary:
		if not step.begins_with("zeb_"):
			return super(step, state)
		var isp: Dictionary = OutWork.read_file("res://data/isp.json")
		var out: Dictionary = {"note": ""}
		for key: String in ["say", "ask", "task", "where"]:
			out[key] = SiteLines.step(state, isp, step, key)
		out["hints"] = [out["ask"]]
		return out

	func _act(step: String, state: Dictionary) -> void:
		if step.begins_with("barbro_") and str(state["place"]["at"]) == OutWork.OFFICE:
			_help_barbro(step, state)
			return
		if not step.begins_with("zeb_") or step == "zeb_wait":
			super(step, state)
			return
		match step:
			"zeb_asks":
				does(h, SettleZebCommand.new("both"))
			"zeb_customer":
				does(h, HearCustomerCommand.new())
			"zeb_read_mail", "zeb_read_note":
				does(h, NoteSeenCommand.new(Zeb.read_key(str(Zeb.wants(h._sim.firm)["id"]))))
			"zeb_send":
				does(h, SendZebCommand.new())
			"zeb_rings":
				if lets_zeb_ring and str(h._sim.firm.zeb.call["id"]) == "league":
					lets_zeb_ring = false
					_write("  HOME    without answering him")
					_day_begins(_sleep())
					return
				does(h, AnswerZebCommand.new())
			"zeb_on_phone", "zeb_on_paper", "zeb_his_drawing", "zeb_on_road":
				_on_the_phone()
			"zeb_notes":
				does(h, PickNotesCommand.new(["cables", "typed"]))
			"zeb_mum":
				does(h, AnswerMumCommand.new(mum_hears))
			"zeb_works":
				does(h, HangUpZebCommand.new("done"))
			"zeb_left":
				_to("garage")
			_:
				_problem("nobody knows how to do %s" % step)

	## She stands in the office at the end of August: see WalkIn.
	func _help_barbro(step: String, state: Dictionary) -> void:
		match step:
			"barbro_here", "barbro_here_last", "barbro_here_again", "barbro_here_again_last":
				does(h, TalkCommand.new("barbro"))
				does(h, TalkCommand.new("barbro", "yes"))
			"barbro_cable":
				does(h, ConnectCableCommand.new("b_pc/eth0", str((Guide.free_ports(state, OutWork.OFFICE_ROUTER, NetworkSim.WAN) as Array)[0])))
			"barbro_address", "barbro_no_address", "barbro_numbers":
				does(h, SetPcAutoCommand.new("b_pc"))
			"barbro_done", "barbro_home":
				does(h, TalkCommand.new("barbro"))
				does(h, TalkCommand.new("barbro", "done"))
			_:
				_problem("nobody knows how to do %s" % step)

	func _on_the_phone() -> void:
		var id: String = str(h._sim.firm.zeb.call["id"])
		if id == "league":
			# Asks first, as somebody who has not seen it would, and then has them change places.
			for one: Array in zeb.WELL["league"]:
				does(h, AskZebCommand.new(one[0], one[1], one[2]))
			zeb.tell(h, ["turn", "l_air", "l_box"])
		elif Zeb.info(id).has("slips"):
			# He takes the paper with him and calls when he has done what it says. The evenings in between are the story's own.
			for one: Array in zeb.WELL[id]:
				does(h, AskZebCommand.new(one[0], one[1], one[2]))
			does(h, WriteSlipsCommand.new(Array(str(zeb.WAYS[id][0][0][1]).split(" "))))
			does(h, HangUpZebCommand.new("take"))
			return
		else:
			zeb.look_around(h)
			for one: Array in zeb.WAYS[id][0]:
				zeb.tell(h, one)
		var call: Dictionary = zeb.call_of(h)
		if bool(call.get("paper", false)):
			does(h, HangUpZebCommand.new("take"))
		elif not bool(call.get("works", false)):
			_problem("what he was told does not make %s work" % id)

	func _go_home() -> void:
		var its: Firm = h._sim.firm
		if its.day == _start_day and _evening.is_empty():
			_evening = ["loaded"]  # the evening the game was saved on: what there was to do was done before it was saved
		_before_leaving()
		super()

	## Go home until tomorrow whatever the calendar says, as somebody who leaves something undone.
	func _sleep() -> Dictionary:
		_before_leaving()
		return end_day(h)

	## What the calendar has written down, and what is owed both ways, as it stands when the player goes.
	func _before_leaving() -> void:
		var its: Firm = h._sim.firm
		_promised_stage = Care.next_stage(its)
		_promised = its.on_its_way().map(func(one: Dictionary) -> Dictionary: return {"day": int(one["day"]), "text": str(one["text"])})
		var next: Dictionary = firm(h)["next"]
		_shown = "%s: %s" % [date(int(next["day"])), next["text"]] if not next.is_empty() else ""
		_before_bill = {"owed": its.zeb.owed.duplicate(true), "worked": its.zeb.worked, "done": its.zeb.done.duplicate(true), "deal": its.zeb.deal, "loan": its.loan}

	## Every new evening, whichever way it was come to.
	func _day_begins(reply: Dictionary) -> void:
		super(reply)
		var its: Firm = h._sim.firm
		var today: int = its.day
		var events: Array = (reply.get("events", []) as Array).filter(func(one: Dictionary) -> bool: return int(one["day"]) == today).map(func(one: Dictionary) -> String: return str(one["type"]))
		var care: Care = its.care
		var begins: bool = care.is_on() and care.day == today and not came.has(care.stage)
		if begins:
			came[care.stage] = today
		var open_now: bool = care.is_on() and not care.is_done(care.stage)
		var state: Dictionary = Zeb.snapshot(h._sim)
		var its_call: String = str(its.zeb.call.get("id", ""))
		var customer: bool = events.any(func(one: String) -> bool: return ZEB_EVENTS.has(one) or one.begins_with("customer_"))
		var zeb_wants: bool = bool(state["rings"]) or not (state["wants"] as Dictionary).is_empty() or str(its.zeb.call.get("state", "")) == Zeb.OPEN or str(its.zeb.mum.get("state", "")) == "rings" or customer
		if zeb_wants and (open_now or begins):
			check(false, "COLLISION %s: the clinic's %s and Zeb (%s, %s) both want the evening" % [date(today), care.stage, its_call, events])
		if its_call == "league" and bool(state["rings"]):
			rang.append(date(today))
		# What the calendar had written down for this day.
		if _seen_day >= 0:
			for one: Dictionary in _promised:
				if int(one["day"]) != today:
					continue
				for evening: String in Care.STAGES.slice(1):
					if is_promise_of(str(one["text"]), _promised_stage, evening) and evening == Care.next_stage(its):
						broken_promises.append("%s: \"%s\" (the clinic's %s) did not come%s. The calendar showed: %s" % [date(today), one["text"], evening, ", Zeb had the evening" if zeb_wants else "", _shown])
				if str(one["text"]) == str(Zeb.file()["calendar"]["rings"]) and not zeb_wants:
					broken_promises.append("%s: \"%s\" did not come%s. The calendar showed: %s" % [date(today), one["text"], ", the clinic's %s is open" % care.stage if open_now else "", _shown])
		_seen_day = today
		days.append("%s  step %s  care %s%s%s  zeb %s %s %s  events %s  next %s" % [date(today), Guide.step(h.get_state()), care.stage, " (comes)" if begins else "", " open" if open_now else "",
				its_call, str(its.zeb.call.get("state", "")), "rings" if bool(state["rings"]) else "", events,
				"%s: %s" % [date(int(firm(h)["next"]["day"])), firm(h)["next"]["text"]] if not (firm(h)["next"] as Dictionary).is_empty() else "-"])
		# The save is of this version and comes back as it was.
		equal(int(h.to_save()["version"]), SaveFile.VERSION, "the save's version on " + date(today))
		h = reloaded(h)
		_money()

	## Every line of the book adds up, and on the 25th what stands there about Zeb is what had been agreed.
	func _money() -> void:
		var its: Firm = h._sim.firm
		var book: Array = its._book
		for at: int in range(maxi(1, _book), book.size()):
			equal(int(book[at]["balance"]), int(book[at - 1]["balance"]) + int(book[at]["amount"]), "the book, at %s" % book[at]["text"])
		_book = book.size()
		equal(int(book[-1]["balance"]), its.money, "the last line of the book is what there is")
		var months: Array = its.months()
		while _months < months.size():
			_month(months[_months])
			_months += 1

	func _month(month: Dictionary) -> void:
		var sums: Dictionary = {Firm.IN: 0, Firm.OUT: 0}
		var zebs: Array = []
		for line: Dictionary in month["lines"]:
			if sums.has(line["kind"]):
				sums[line["kind"]] += absi(int(line["amount"]))
			var text: String = str(line["text"])
			check(not text.contains("{") and not text.contains("  "), "a line of the month is filled in: " + text)
			if text.contains("Zeb") or text.contains("Eks Bowling") or text.contains("Tallnet W4") or text.contains("Häggs") or text.contains("Tingvalls"):
				zebs.append("%s %d" % [text, line["amount"]])
		equal([int(month["in"]), int(month["out"])], [sums[Firm.IN], sums[Firm.OUT]], "%s adds up" % month["month"])
		bills.append("%s: in %d, out %d, money %d; of Zeb: %s" % [month["month"], month["in"], month["out"], h._sim.firm.money, zebs])
		if _before_bill.is_empty():
			return   # the second month in one go home: what was owed has been paid in the first
		var summer: int = Zeb.summer().size()
		var halves: int = 0  # by himself
		var done: Array = _before_bill["done"]
		var owed: Array = _before_bill["owed"]
		if done.size() >= summer and int(done[summer - 1]["day"]) < int(month["day"]) - int(Zeb.value("own_after")):
			halves = Zeb.own_hours(str(_before_bill["deal"]), int(month["day"]), h._sim.firm.zeb) * 2
		var pay: int = Zeb.cost_of(int(_before_bill["worked"]) + halves) if int(_before_bill["worked"]) + halves > 0 else 0
		var paid: int = 0
		var comes_in: int = halves * int(Zeb.value("sold")) / 2
		var boxes: int = 0
		for one: Dictionary in owed:
			comes_in += int(one["amount"])
			equal(int(one["amount"]), int(one["halves"]) * int(Zeb.value("sold")) / 2, "the hours of %s at the price of an hour" % one["id"])
			for part: Dictionary in one["parts"]:
				boxes += int(part["price"])
		var found_in: int = 0
		var found_boxes: int = 0
		for line: Dictionary in month["lines"]:
			var text: String = str(line["text"])
			var amount: int = int(line["amount"])
			if text.contains(", Zeb, ") or text.begins_with("Small jobs that Zeb"):
				found_in += amount
			elif text.begins_with("Zeb worked"):
				paid -= amount
			elif text.contains("pays for the"):
				found_boxes += amount
		equal([found_in, paid, found_boxes], [comes_in, pay, boxes], "%s: what Zeb brought, what he cost, and the boxes" % month["month"])
		_before_bill = {}
		for one: Dictionary in owed:
			for part: Dictionary in one["parts"]:
				var name: String = str(Zeb.item(h._sim.firm, str(part["item"]))["name"])
				var bought: Array = h._sim.firm._book.filter(func(line: Dictionary) -> bool: return str(line["text"]).begins_with(name + ", used at") and int(line["amount"]) == -int(part["price"]))
				check(not bought.is_empty(), "%s was paid for when he put it up" % name)


# ---------------------------------------------------------------------------

## Also when a test stops half way: what comes after expects the flags as data/site_work.json has them.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Care.forced = -1
		Care.forced_c2 = -1
		Care.forced_c3 = -1
		ZebDays.forced = -1
		ZebAlone.forced = -1
		ZebSame.forced = -1
		ZebAway.forced = -1
		Zeb.forced = -1
		Zeb.autumn_forced = -1
		Staff.forced = -1
		OutWork.forced = -1
		MillWork.forced = -1
		Errands.forced = -1


func _switch_on() -> void:
	Care.forced = 1
	Care.forced_c2 = 1
	Care.forced_c3 = 1
	ZebDays.forced = 1
	ZebAlone.forced = 0  # what comes in November has a test of its own
	# Kent Berg waits for the clinic's Monday, and Lars-Åke calls in December. Both come after the evenings that are played here: see test_zeb_same.gd and test_zeb_away.gd.
	ZebSame.forced = 0
	ZebAway.forced = 0
	Zeb.forced = 1
	Zeb.autumn_forced = 1
	Staff.forced = 0  # as the game is: no note hangs in the window
	OutWork.forced = -1
	MillWork.forced = -1
	Errands.forced = -1


func _switch_off() -> void:
	Care.forced = -1
	Care.forced_c2 = -1
	Care.forced_c3 = -1
	ZebDays.forced = -1
	ZebAlone.forced = -1
	ZebSame.forced = -1
	ZebAway.forced = -1
	Zeb.forced = -1
	Zeb.autumn_forced = -1
	Staff.forced = -1
	OutWork.forced = -1
	MillWork.forced = -1
	Errands.forced = -1


func _loaded(path: String) -> GameHost:
	var h: GameHost = host()
	var saved: Dictionary = SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary)
	equal(int(saved.get("version", 0)), SaveFile.VERSION, "brought forward to this version")
	check(h.load_save(saved), "%s loads" % path.get_file())
	return h


## As somebody stands who has had all of Zeb's summer, and has not heard of the autumn: the fixture, played on with the clinic's autumn off.
func _end_of_september() -> GameHost:
	_switch_on()
	Care.forced = 0
	Zeb.autumn_forced = 0
	var h: GameHost = _loaded("res://tests/saves/v7_nobody.json")
	for turn: int in 120:
		if h._sim.firm.zeb.done.size() == Zeb.summer().size() and h._sim.firm.day >= GameDate.day_of(2008, 9, 25):
			break
		if h._sim.firm.zeb.stage == Zeb.ASKED:
			does(h, SettleZebCommand.new("both"))
		send_him(h)
		if bool(z(h).get("rings", false)):
			does(h, AnswerZebCommand.new())
			var id: String = str(call_of(h)["id"])
			look_around(h)
			for one: Array in WAYS[id][0]:
				tell(h, one)
			if bool(call_of(h).get("paper", false)):
				does(h, HangUpZebCommand.new("take"))
				end_day(h)
				does(h, AnswerZebCommand.new())
			does(h, HangUpZebCommand.new("done"))
		else:
			end_day(h)
	equal(h._sim.firm.zeb.done.size(), 5, "the summer's five are done")
	_switch_on()
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "and it loads with the autumn on")
	return out


var _most_days: int = 31


func _play(name: String, from: GameHost, lets_zeb_ring: bool = false, away_until: int = -1, stop: String = "2008-10-25", mum_hears: String = "two_days") -> Firm:
	var both := Both.new()
	both.zeb = self
	both.lets_zeb_ring = lets_zeb_ring
	both.away_until = away_until
	both.mum_hears = mum_hears
	both.most_days = _most_days
	both.begin(from)
	var began: String = Both.date(from._sim.firm.day)
	var clock: int = Time.get_ticks_msec()
	both.play_on(Zeb.day_named(stop))
	var at: Firm = both.h._sim.firm
	var came: PackedStringArray = PackedStringArray()
	for evening: String in Both.CARE:
		check(at.care.is_done(evening), "the clinic's %s is done" % evening)
		came.append("%s came %s, done %s" % [evening, Both.date(int(both.came[evening])) if both.came.has(evening) else "never", Both.date(int(at.care.done[evening])) if at.care.is_done(evening) else "never"])
	var league: Array = at.zeb.done.filter(func(one: Dictionary) -> bool: return str(one["id"]) == "league")
	check(league.size() == 1, "Zeb's own idea is done")
	var letter: Array = at.zeb.done.filter(func(one: Dictionary) -> bool: return str(one["id"]) == "letter")
	check(letter.size() == 1, "the paper for the flower shop is done")
	equal(at.loan, int(from._sim.firm.loan), "nobody has had to lend the firm money")
	print("      -- %s, from %s to %s (%d s)" % [name, began, Both.date(at.day), (Time.get_ticks_msec() - clock) / 1000])
	print("      care: " + "; ".join(came))
	print("      league: phone %s; done %s; %s h billed, %d kr, parts %d kr" % [both.rang, Both.date(int(league[0]["day"])) if not league.is_empty() else "never",
			Zeb.hours_text(int(league[0]["billed"])) if not league.is_empty() else "-", int(league[0]["amount"]) if not league.is_empty() else 0, int(league[0]["parts"]) if not league.is_empty() else 0])
	if not letter.is_empty():
		print("      letter: done %s; %s h billed, %d kr" % [Both.date(int(letter[0]["day"])), Zeb.hours_text(int(letter[0]["billed"])), int(letter[0]["amount"])])
	for line: String in both.bills:
		if line.begins_with("September") or line.begins_with("October") or line.begins_with("November"):
			print("      " + line)
	for line: String in both.broken_promises:
		print("      CALENDAR " + line)
	if OS.get_environment("TOGETHER_PRINT") == "1":
		for line: String in both.days:
			print("      | " + line)
		for line: String in both.lines:
			print("      > " + line)
	for problem: String in both.problems:
		failures.append("%s: %s" % [name, problem])
	for problem: String in both.failures:
		failures.append("%s: %s" % [name, problem])
	return at


func test_the_game_of_25_september() -> void:
	var path: String = OS.get_environment("MSP_AUTUMN_SAVE") if OS.has_environment("MSP_AUTUMN_SAVE") else REAL
	_switch_on()
	_play("the game of 25 September", _loaded(path))
	_switch_off()


## The clinic's part after the papers is closed here: since the days were put together it comes before Zeb is done. test_full_days.gd plays all of it from July.
func test_from_july_with_everything_on() -> void:
	_switch_on()
	Care.forced_c2 = 0
	_most_days = 40   # the evenings of October and November are the clinic's after the papers, and those are closed
	_play("from July, Zeb's summer and the clinic at once", _loaded("res://tests/saves/v7_nobody.json"))
	_most_days = 31
	_switch_off()


func test_from_the_end_of_september() -> void:
	_play("from the end of September", _end_of_september())
	_switch_off()


func test_when_his_call_is_left_ringing() -> void:
	_play("his call left ringing once", _end_of_september(), true)
	_switch_off()


func test_when_the_clinic_is_left_waiting_past_his_day() -> void:
	_play("the clinic left waiting until 15 October", _end_of_september(), false, GameDate.day_of(2008, 10, 15))
	_switch_off()


## He goes back to the sewing machine shop in November and his mother calls after it, with the clinic's evenings on both sides. The clinic's part after
## the papers is closed here, so that the month can be added up on the 25th.
func test_with_the_printer_and_his_mother() -> void:
	var from: GameHost = _end_of_september()
	ZebAlone.forced = 1
	Care.forced_c2 = 0
	var at: Firm = _play("with the printer and his mother", from, false, -1, "2008-11-25")
	var alone: Array = at.zeb.done.filter(func(one: Dictionary) -> bool: return str(one["id"]) == "alone")
	if check_one(alone):
		check(int(alone[0]["day"]) >= Zeb.day_named("2008-11-06"), "not before the 6th of November: " + Both.date(int(alone[0]["day"])))
	equal([at.zeb.mum.get("state", ""), at.zeb.mum.get("choice", "")], ["done", "two_days"], "his mother has got her answer")
	check(at._book.any(func(line: Dictionary) -> bool: return str(line["text"]).contains("4 h in November. Two afternoons a week until Christmas")), "and the book says why he did less")
	_switch_off()


## The night at the clinic and the last evening are both "the end of the week" in the calendar. A promise of the one is never taken for the other.
func test_a_promise_is_of_one_evening() -> void:
	var evenings: Dictionary = Care.value("evenings")
	equal(evenings[Care.WATCHED]["calendar"], evenings[Care.NIGHT]["calendar"], "the same words")
	for evening: String in Care.STAGES.slice(1):
		check(evenings.has(evening) and str(evenings[evening]["calendar"]) != "", evening + " stands in the calendar")
		for stage: String in Care.STAGES.slice(1):
			equal(Both.is_promise_of(str(evenings[stage]["calendar"]), stage, evening), stage == evening, "%s, meant for %s" % [evening, stage])
	for stage: String in Care.C3:
		check(not Both.CARE.has(stage), stage + " is not one of those that are played here")


func check_one(found: Array) -> bool:
	check(found.size() == 1, "the printer at the sewing machine shop is done")
	return found.size() == 1
