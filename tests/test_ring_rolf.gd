extends "res://tests/case_errands.gd"
## Rolf can be called about his paper of 28 July. It never helps: he gets more irritated and hangs up. It takes the time of a call, whatever is
## said in it, and he can always be driven to on another day until his son-in-law has been there.

const LINES: PackedStringArray = ["screen", "two_minutes", "sooner"]


func at_hooks() -> GameHost:
	var h: GameHost = begun()
	go(h, "office")
	return h


func rolf(h: GameHost) -> Dictionary:
	for one: Dictionary in e(h)["papers"]:
		if str(one["id"]) == "mill":
			return one
	return {}


func ring(h: GameHost, line: String = "") -> Array:
	return Array(str(does(h, RingErrandCommand.new("mill", line))["text"]).split("\n"))


func test_paper() -> void:
	var h: GameHost = at_hooks()
	check(bool(rolf(h)["can_ring"]), "the paper has a button for calling")
	check(not str(rolf(h)["text"]).to_lower().contains("don't ring") and not str(rolf(h)["text"]).contains("numbers out loud"), "and no ban on it")
	refused(h.submit(RingErrandCommand.new("mill", "screen")), "UNKNOWN_LINE", "nothing is said before he has picked up", "line")
	refused(h.submit(RingErrandCommand.new("school", "")), "UNKNOWN_LINE", "a paper that does not hang there", "line")
	refused(h.submit(RingErrandCommand.new("tomas", "")), "UNKNOWN_LINE", "Tomas is asked something", "line")


## Every order of everything there is to say. The question comes first: the other two answer what he says to it.
func test_all_in_a_row() -> void:
	for order: Array in [[0, 1, 2], [0, 2, 1]]:
		var h: GameHost = at_hooks()
		var before: String = JSON.stringify([device(h, "m_saw"), device(h, "m_pc")])
		var heard: Array = ring(h)
		equal(e(h)["left"], 3, "a call is a quarter of the day")
		for i: int in 3:
			var said: Array = ring(h, LINES[order[i]])
			equal(said.size(), 1 if i == 0 else 2, "he has had more of it for every line")
			heard.append_array(said)
			equal(e(h)["left"], 3, "and what is said takes no more time")
			reloaded(h)
		equal(heard[-1], Errands.info("mill")["phone"]["hangs_up"], "he hangs up")
		equal(rolf(h)["phone_lines"], [], "and nothing more can be said")
		equal([state_of(h, "mill"), JSON.stringify([device(h, "m_saw"), device(h, "m_pc")])], ["open", before], "nothing came of it")
		for line: String in heard:
			for word: String in ["192", "address", "number", "same"]:
				check(not line.contains(word), "he gives nothing away: " + line)
		drive(h)


## Drive there, put it right, and hear him say one thing about it.
func drive(h: GameHost, says_it: bool = true) -> void:
	go(h, "mill")
	var said: Array = [does(h, TalkCommand.new("rolf"))["topic"], does(h, TalkCommand.new("rolf"))["topic"]]
	equal(said.count("mill/drove_after_all"), 1 if says_it else 0, "he says it once: " + str(said))
	if says_it:
		equal(said[0], "mill/drove_after_all", "first of all")
	equal(now(h), "errand_mill", "and the job is the same")
	do_mill(h)
	equal(state_of(h, "mill"), "done", "it is done")
	equal((e(h)["owed"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == "mill").map(func(one: Dictionary) -> int: return int(one["amount"])), [450], "and he pays the same")


func test_drive_without_calling() -> void:
	var h: GameHost = at_hooks()
	drive(h, false)
	equal(e(h)["left"], 2, "one drive")


## What is wrong on 28 July is the computer he put in himself, and he does not lay it on our work.
func test_he_does_not_blame_us_for_his_own_computer() -> void:
	var h: GameHost = at_hooks()
	go(h, "mill")
	equal(does(h, TalkCommand.new("rolf"))["topic"], "mill/off_new_pc", "his own computer")


func test_mended_before_a_word() -> void:
	var h: GameHost = at_hooks()
	ring(h)
	do_mill(h)
	equal(does(h, TalkCommand.new("rolf"))["topic"], "mill/drove_after_all", "he says it afterwards too")
	check(str(does(h, TalkCommand.new("rolf"))["topic"]) != "mill/drove_after_all", "once")


## The player hangs up first, six times in a row. The first call takes the time of one, and the rest nothing.
func test_hang_up_at_once() -> void:
	var h: GameHost = at_hooks()
	var heard: Array = []
	for call: int in 6:
		equal([rolf(h)["phone_size"], e(h)["left"]], [1, 4] if call == 0 else [0, 3], "what call %d takes, and what is left" % (call + 1))
		heard.append_array(ring(h))
		reloaded(h)
	for i: int in range(1, heard.size()):
		check(heard[i] != heard[i - 1], "something else than the last time")
	drive(h)


## Call him, and two others in the same day: he can be driven to tomorrow, and it says so.
func test_too_late_today() -> void:
	var h: GameHost = at_hooks()
	does(h, RingErrandCommand.new("clinic", "restart"))
	does(h, RingErrandCommand.new("tomas", "number"))
	equal([e(h)["left"], rolf(h)["phone_size"], rolf(h)["size"], GuideErrands.is_lost_next(h.get_state(), rolf(h))], [2, 1, 2, false], "a call now takes the time for the drive")
	ring(h)
	equal(ring(h).size(), 1, "again the same day")
	equal(e(h)["left"], 1, "and one call is left")
	var no: Dictionary = h.submit(GoCommand.new("mill"))
	refused(no, "DAY_FULL", "and no drive")
	check(str(no["text"]).contains("tomorrow") and not str(no["text"]).contains("son-in-law"), "it says when: " + str(no["text"]))
	does(h, RingErrandCommand.new("clinic", "cable"))
	equal(e(h)["left"], 1, "Birgitta has been called already")
	refused(h.submit(RingErrandCommand.new("tomas", "number")), "UNKNOWN_LINE", "that has been asked", "line")
	check(bool(does(h, RingErrandCommand.new("mill", ""))["ok"]), "he can still be called, for nothing")
	go(h, "garage")
	check(not GuideErrands.is_rolfs_last(h.get_state()), "and he can be driven to tomorrow")
	rest(h)
	drive(h)


func test_second_call() -> void:
	var words: Dictionary = Errands.info("mill")["phone"]
	var h: GameHost = at_hooks()
	ring(h)
	ring(h, "screen")
	equal(ring(h), [words["again"]], "he has something else to say")
	equal((rolf(h)["phone_lines"] as Array).size(), 2, "what has not been said yet")
	equal(ring(h, "sooner")[-1], words["hangs_up"], "and hangs up after one")
	equal(rolf(h)["phone_lines"], [], "nothing more")
	equal(e(h)["left"], 3, "two calls the same day")
	drive(h)
	h = at_hooks()
	ring(h)
	for line: String in LINES:
		ring(h, line)
	equal(ring(h), [words["again_all_said"]], "all of it has been said")
	equal(rolf(h)["phone_lines"], [], "so he hangs up")


## Every day until somebody else has done it, with `others` of the day's room gone to somebody else. The next day there is always room again.
func test_every_day() -> void:
	for others: int in [0, 1, 2, 3]:
		var h: GameHost = at_hooks()
		var last: Array = []
		var days: int = 0
		while state_of(h, "mill") == "open" and days < 6:
			go(h, "office")
			h._sim.firm.errands.used = others
			for call: int in 1 + others:
				var said: Array = ring(h)
				check(said != last, "nothing comes twice in a row: " + str(said))
				last = said
			equal(e(h)["left"], 3 - others, "the same time every day")
			if others > 1:
				var no: Dictionary = h.submit(GoCommand.new("mill"))
				refused(no, "DAY_FULL", "too late for the drive")
				equal(str(no["text"]).contains("son-in-law"), GuideErrands.is_lost_next(h.get_state(), rolf(h)), "it says until when: " + str(no["text"]))
				equal(GuideErrands.is_rolfs_last(h.get_state()), GuideErrands.is_lost_next(h.get_state(), rolf(h)), "and so does Jocke")
			else:
				# The same day on a copy: it can still be done, on the last day too.
				var other: GameHost = host()
				check(other.load_save(h.to_save()), "a copy")
				drive(other)
			go(h, "garage")
			rest(h)
			days += 1
		equal([state_of(h, "mill"), days], ["lost", 3], "the son-in-law has done it")
		refused(h.submit(RingErrandCommand.new("mill", "")), "UNKNOWN_LINE", "there is nothing to call about", "line")
		go(h, "mill")
		check(str(does(h, TalkCommand.new("rolf"))["topic"]) != "mill/drove_after_all", "and nothing is said about the calls")


## Jocke does not say that it is no use, or that it has to be done.
func test_no_hint() -> void:
	var h: GameHost = at_hooks()
	equal(now(h), "errands_pick", "the player chooses")
	ring(h)
	equal(now(h), "errands_pick", "and still does")


## Both have another network now. The list gets through, and the office has lost the internet: a ping between the houses is no advice any more.
func test_advice_leads_on() -> void:
	var h: GameHost = at_hooks()
	drive(h, false)
	does(h, SetPcAddressCommand.new("m_pc", "192.168.5.10", "255.255.255.0", "192.168.5.1", "198.51.100.53"))
	equal(now(h) in ["errand_done_here", "mill_broken"], true, "the list does not get through: " + now(h))
	does(h, SetPcAddressCommand.new("m_saw", "192.168.5.20", "255.255.255.0", "192.168.5.1", "198.51.100.53"))
	equal([OutWork.is_ok(mill(h), "orders"), OutWork.is_ok(mill(h), "internet")], [true, false], "only the internet is missing")
	equal(now(h), "mill_no_internet", "so that is what he talks about")
	check(SiteLines.step(h.get_state(), {}, now(h), "where").contains("198.51.100.10"), "and what is pinged is out there")
	does(h, SetPcAddressCommand.new("m_pc", "192.168.0.10", "255.255.255.0", "192.168.0.1", "198.51.100.53"))
	does(h, SetPcAddressCommand.new("m_saw", "192.168.0.20", "255.255.255.0", "192.168.0.1", "198.51.100.53"))
	check(OutWork.is_ok(mill(h), "orders") and OutWork.is_ok(mill(h), "internet"), "all of it works")


## The papers come on each day of the week, and nothing is done. Every evening the drive is given away, what is said has to be so: when the
## calendar's way home leads past the last evening it says so, with the day, and otherwise he can still be driven to when the player is back.
func test_every_weekday() -> void:
	for weekday: int in 7:
		for others_done: bool in [false, true]:
			var h: GameHost = firm_ready()
			while GameDate.weekday_of(h._sim.firm.day) != weekday or GameDate.is_holiday(h._sim.firm.day):
				h._sim.firm.day += 1
			Errands.begin(h._sim)
			if others_done:
				go(h, "office")
				does(h, RingErrandCommand.new("clinic", "cable"))
			var said_last: bool = false
			for evening: int in 8:
				if state_of(h, "mill") != "open":
					break
				go(h, "office")
				h._sim.firm.errands.used = h._sim.firm.errands.room() - 1
				ring(h)
				var no: Dictionary = h.submit(GoCommand.new("mill"))
				refused(no, "DAY_FULL", "no time for the drive")
				said_last = str(no["text"]).contains("son-in-law")
				var lost: int = int(rolf(h)["lost_day"])
				var label: String = "papers on weekday %d, today %s: %s" % [weekday, GameDate.of(h._sim.firm.day)["text"], no["text"]]
				check(not str(no["text"]).contains("{"), label)
				if said_last:
					check(str(no["text"]).contains("tomorrow" if lost == h._sim.firm.day + 1 else str(GameDate.of(lost)["text"])), "the right day, " + label)
				equal(GuideErrands.is_rolfs_last(h.get_state()), said_last, "Jocke says the same, " + label)
				# Whoever goes home for one night only can still drive there, unless that was the last one.
				var other: GameHost = host()
				check(other.load_save(h.to_save()), "a copy")
				go(other, "garage")
				does(other, EndDayCommand.new(other._sim.firm.day + 1))
				equal(state_of(other, "mill"), "lost" if lost == h._sim.firm.day + 1 else "open", "one night, " + label)
				go(h, "garage")
				rest(h)
				equal(state_of(h, "mill"), "lost" if said_last else "open", "the way home, " + label)
			check(said_last, "it was said before he was lost, from weekday %d" % weekday)


func test_nobody_stays_on_the_line() -> void:
	var h: GameHost = at_hooks()
	ring(h)
	go(h, "garage")
	rest(h)
	equal([rolf(h)["hears"], h._sim.firm.errands.called], [0, []], "the next evening")
	refused(h.submit(RingErrandCommand.new("mill", "screen")), "UNKNOWN_LINE", "he has to be called first", "line")


## What nobody can have done is refused, and a save from before there was a call is not.
func test_saves() -> void:
	var h: GameHost = at_hooks()
	ring(h)
	ring(h, "screen")
	var save: String = JSON.stringify(h.to_save())
	for change: Array in [["calls", -1], ["calls", 6], ["calls", 0], ["calls", "1"], ["hears", -1], ["hears", 3], ["hears", 99], ["hears", 1.5], ["rang", ["nothing"]], ["rang", ["screen", "screen"]]]:
		var data: Dictionary = JSON.parse_string(save)
		_paper_in(data, "mill")[change[0]] = change[1]
		check(not host().load_save(data), "refused: " + str(change))
	for called: Variant in ["mill", ["nobody"], [1], ["mill", "mill"]]:
		var data: Dictionary = JSON.parse_string(save)
		_errands_in(data)["called"] = called
		check(not host().load_save(data), "refused: " + str(called))
	var other: Dictionary = JSON.parse_string(save)
	_paper_in(other, "clinic")["calls"] = 1
	check(not host().load_save(other), "refused: Birgitta does not count calls")
	var old: Dictionary = JSON.parse_string(save)
	_errands_in(old).erase("called")
	for key: String in ["calls", "hears"]:
		_paper_in(old, "mill").erase(key)
	_paper_in(old, "mill")["rang"] = []
	var loaded: GameHost = host()
	check(loaded.load_save(old), "an older save loads")
	equal(e(loaded)["left"], 3, "and what was used stays used")


func _errands_in(data: Dictionary) -> Dictionary:
	return data["firm"]["errands"]


func _paper_in(data: Dictionary, id: String) -> Dictionary:
	for one: Dictionary in _errands_in(data)["papers"]:
		if str(one["id"]) == id:
			return one
	return {}
