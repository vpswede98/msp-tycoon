extends "res://tests/case_bill.gd"
## Two days that had one thing in them. On 27 August Barbro stands in the office the evening the school asks, and on 26 February Per needs a way in while Tomas's bills
## lie there, and Tomas comes the same evening when he is asked. Everything can be done in any order, or not at all.

const SCHOOL := "res://tests/case_errands.gd"
const AUGUST := "Wednesday 27 August"
const STRANGER := "198.51.100.77"
const DAY_WORDS := "res://data/days.json"
const LETTERS := "res://data/letters.json"


# ---------------------------------------------------------------------------
# 27 August

## The three papers are done in June, and then it is home until the school writes.
func _august(school: RefCounted) -> GameHost:
	var h: GameHost = school.call("papers_done") as GameHost
	WalkIn.forced = 1
	if h._sim.firm.office.sign_text == "":
		h._sim.firm.office.sign_text = "Networks"
		h._sim.firm.office.sign_day = h._sim.firm.day
	school.call("home_until", h, func() -> bool: return firm(h).has("school"))
	equal(str(firm(h)["date"]["text"]), AUGUST, "the school asks after the first day of term")
	return h


func _fine(school: RefCounted, label: String) -> void:
	equal(Array(school.get("failures") as PackedStringArray), [], label)


## A hole that is free in something of ours at the office, for the cable to her computer.
func _free_hole(h: GameHost) -> String:
	for id: String in ["o_router", "o_switch"]:
		if not (h.get_state()["devices"] as Dictionary).has(id) or not bool(device(h, id)["present"]):
			continue
		for port: String in device(h, id)["ports"]:
			if port != "wan" and str(device(h, id)["ports"][port]["peer"]) == "":
				return id + "/" + port
	check(false, "there is a hole for her cable")
	return ""


func _help_barbro(h: GameHost) -> void:
	go(h, "office")
	does(h, TalkCommand.new("barbro"))
	does(h, TalkCommand.new("barbro", "yes"))
	does(h, ConnectCableCommand.new("b_pc/eth0", _free_hole(h)))
	does(h, SetPcAutoCommand.new("b_pc"))
	does(h, TalkCommand.new("barbro"))
	does(h, TalkCommand.new("barbro", "done"))
	equal(str(firm(h)["walk_in"]["state"]), WalkIn.DONE, "her computer works at home too")


func _see_the_school(h: GameHost) -> void:
	go(h, "school")
	for line: String in ["copier", "daytime"]:
		does(h, SayCommand.new("agneta", line))
	go(h, "garage")
	check(Guide.step(h.get_state()) != "go_school", "the school has been looked at")


func test_two_things_on_27_august() -> void:
	for first: String in ["barbro", "school"]:
		var school: RefCounted = (load(SCHOOL) as GDScript).new()
		var h: GameHost = _august(school)
		check(WalkIn.is_there(h.get_state()), "she stands in the office the same evening")
		check(bool(firm(h).has("school")), "and the school has asked")
		if first == "barbro":
			_help_barbro(h)
			equal(Guide.step(h.get_state()), "go_school", "then the school is next")
			_see_the_school(h)
		else:
			_see_the_school(h)
			check(WalkIn.is_there(h.get_state()), "she is still there afterwards")
			check(Guide.step(h.get_state()).begins_with("barbro"), "and that is next: " + Guide.step(h.get_state()))
			_help_barbro(h)
		equal(str(firm(h)["date"]["text"]), AUGUST, first + " first: both on one day")
		reloaded(h)
		_fine(school, first)


## She is told to come back, or nobody goes there. The school goes on as it would have done, and she comes in a week.
func test_nobody_has_time_for_barbro() -> void:
	for told: bool in [true, false]:
		var school: RefCounted = (load(SCHOOL) as GDScript).new()
		var h: GameHost = _august(school)
		if told:
			go(h, "office")
			does(h, TalkCommand.new("barbro"))
			does(h, TalkCommand.new("barbro", "later"))
		_see_the_school(h)
		reloaded(h)
		var day: int = h._sim.firm.day
		var seen: Array = until_day(h, day + 7)
		check(types(seen).has("barbro_back" if told else "barbro_door"), "she is there a week later: %s" % [types(seen)])
		check(WalkIn.is_there(h.get_state()), "in the office")
		_fine(school, "told" if told else "not told")


# ---------------------------------------------------------------------------
# 26 February

func _evening() -> GameHost:
	with_per = true
	var h: GameHost = owes()
	equal(str(firm(h)["date"]["text"]), "Thursday 26 February", "that evening")
	return h


func _per(h: GameHost) -> Dictionary:
	return h._sim.firm.errands.paper(PerDoor.ID)


## A rule that lets Per in to Ingegerd's machine. `more` is what is different.
func _way_in(h: GameHost, more: Dictionary = {}) -> Dictionary:
	var her: String = str(Guide.machine_of(h.get_state(), Customers.INGEGERD)["ip"])
	return {"action": "allow", "proto": "tcp", "port": 2022, "outside": 1, "from": "192.0.2.118", "to_ip": her, "to_port": 22}.merged(more, true)


func _lets_in(h: GameHost, more: Dictionary = {}) -> void:
	go(h, "garage")
	does(h, AddRuleCommand.new("router5", _way_in(h, more)))


func _said(h: GameHost) -> void:
	for key: String in ["say", "ask", "task", "where"]:
		whole(SiteLines.step(h.get_state(), {}, Guide.step(h.get_state()), key))
	for line: String in SiteLines.note(h.get_state(), {}, Guide.step(h.get_state())):
		whole(line)


func test_per_wants_in_the_evening_the_bills_are_found() -> void:
	var h: GameHost = _evening()
	equal(str(_per(h)["state"]), Errands.OPEN, "his paper hangs there")
	equal(Guide.step(h.get_state()), "errands_left", "and that is what Jocke says first")
	_said(h)
	go(h, "office")
	var answer: String = str(does(h, RingErrandCommand.new(PerDoor.ID, "how"))["text"])
	whole(answer)
	check(answer.contains("TCP 22 ") and answer.contains("192.0.2.118"), "he says what he needs: " + answer)
	equal(Guide.step(h.get_state()), "errand_ingegerd", "then the rule")
	_said(h)
	reloaded(h)
	_lets_in(h)
	equal([str(_per(h)["state"]), int(_per(h)["done_day"])], [Errands.DONE, h._sim.firm.day], "he gets in")
	equal((e_owed(h).filter(func(one: Dictionary) -> bool: return str(one["id"]) == PerDoor.ID)).size(), 1, "and it is paid for")
	equal(Guide.step(h.get_state()), "bill_decide", "then the bills")
	check(SiteLines.step(h.get_state(), {}, "bill_decide", "say").begins_with("Per has called."), "Jocke says that he has called")
	_said(h)
	reloaded(h)


func e_owed(h: GameHost) -> Array:
	return h._sim.firm.errands.owed


## Any working way: another port, SSH's own on the other address, a rule for every protocol.
func test_any_way_in_is_a_way_in() -> void:
	for more: Dictionary in [{"port": 2222}, {"port": 40022, "outside": 2}, {"port": 22, "outside": 2, "to_port": 0}, {"port": 8080, "outside": 2}, {"proto": "any"}]:
		var h: GameHost = _evening()
		_lets_in(h, more)
		equal(str(_per(h)["state"]), Errands.DONE, "%s, and nobody had to call first" % [more])


func test_what_is_no_way_in() -> void:
	for more: Dictionary in [{"from": STRANGER}, {"to_port": 80}, {"to_port": 0}, {"proto": "udp"}]:
		var h: GameHost = _evening()
		_lets_in(h, more)
		equal(str(_per(h)["state"]), Errands.OPEN, "not with %s" % [more])


## Everybody is more than Per. It is said which rule it is, and it is right when that one is narrower.
func test_nobody_but_per() -> void:
	var h: GameHost = _evening()
	go(h, "office")
	does(h, RingErrandCommand.new(PerDoor.ID, "how"))
	_lets_in(h, {"from": "any"})
	equal(str(_per(h)["state"]), Errands.OPEN, "the whole world gets in")
	check(PerDoor.is_open_to_all(h.get_state()), "and that is known")
	_said(h)
	var rules_now: Array = device(h, "router5")["rules"]
	var where: String = SiteLines.step(h.get_state(), {}, "errand_ingegerd", "where")
	check(where.contains("Rule %d " % rules_now.size()), "it is the last one: " + where)
	_lets_in(h, {"port": 2023})
	equal(str(_per(h)["state"]), Errands.OPEN, "a second rule for him alone does not close the first")
	does(h, RemoveRuleCommand.new("router5", int((rules_now[-1] as Dictionary)["id"])))
	equal(str(_per(h)["state"]), Errands.DONE, "now it is only him")


## Whichever rule it is that lets others in with SSH, what Jocke says about it can be done: Per gets in alone, and her page is as it was. No rule can be that one and
## carry her page as well, so there is no other text for it. See PerDoor.is_open_to_all().
func test_the_rule_that_lets_others_in_is_nobodys() -> void:
	for more: Dictionary in [{}, {"proto": "any"}, {"port": 22, "outside": 2, "to_port": 0}, {"port": 8080, "outside": 2}, {"port": 0, "outside": 2, "proto": "any", "to_port": 0}]:
		for way: String in ["change", "remove"]:
			var label: String = "%s, %s" % [more, way]
			var h: GameHost = _evening()
			does(h, RingErrandCommand.new(PerDoor.ID, "how"))
			_page_works(h, label + ", before")
			_lets_in(h, more.merged({"from": "any"}))
			check(PerDoor.is_open_to_all(h.get_state()), label + ": others get in")
			var rule_now: Dictionary = (device(h, "router5")["rules"] as Array)[-1]
			check(not Guide._is_needed(h.get_state(), rule_now), label + ": and nobody needs it")
			_said(h)
			if way == "change":
				does(h, ChangeRuleCommand.new("router5", int(rule_now["id"]), _way_in(h, more)))
			else:
				does(h, RemoveRuleCommand.new("router5", int(rule_now["id"])))
				check(not PerDoor.is_open_to_all(h.get_state()), label + ": closed")
				_lets_in(h)
			equal(str(_per(h)["state"]), Errands.DONE, label + ": Per gets in, and nobody else")
			_page_works(h, label + ", after")
	# The one rule that could have done both: every port out here, all of them to one port in there. The router doesn't take it.
	var h: GameHost = _evening()
	for inside: int in [22, 80]:
		refused(h.submit(AddRuleCommand.new("router5", _way_in(h, {"from": "any", "port": 0, "to_port": inside}))), "BAD_PORT", "every port to %d" % inside, "to_port")


## A rule above Per's decides first. What Jocke says then is done, word for word, until Per gets in, and everybody else still gets in where they did.
func test_the_advice_about_a_hidden_rule_leads_on() -> void:
	var every: Dictionary = {"port": 0, "to_port": 0}
	# What it is, what stands in the list before Per's rule, his rule (null: as Jocke says), and what the first advice about it is.
	for one: Array in [
		["every port to Tomas's machine", {"tomas": true}, {"outside": 2}, "hidden"],
		["the same, and a rule of an every-port kind", {"tomas": true}, every.merged({"outside": 2}), "port"],
		["the same, from the beginning", {"tomas": true}, null, "hidden"],
		["a Block", {"action": "block", "from": "any", "to_ip": "", "to_port": 0}, {}, "hidden"],
		["Micke's port", {}, {"port": 22, "to_port": 0}, "hidden"],
		["every port, under Micke's", {}, every, "port"],
		["the port of her page", {}, {"port": 8080}, "port"],
		["one of his own that ends at the wrong port", {"to_port": 0}, {}, "port"],
		["one that leads anybody to her page", {"from": "any", "to_port": 80}, {}, "port"],
	]:
		var label: String = one[0]
		var h: GameHost = _evening()
		does(h, RingErrandCommand.new(PerDoor.ID, "how"))
		var above: Dictionary = one[1]
		if above.has("tomas"):
			_every_port_to_tomas(h)
		elif not above.is_empty():
			does(h, AddRuleCommand.new("router5", _way_in(h, above)))
		var could: Array = _who_gets_in(h)
		if one[2] == null:
			var port: int = int(PerDoor.values(h.get_state())["per_port"])
			does(h, AddRuleCommand.new("router5", _way_in(h, {"port": port, "outside": 2})))
		else:
			does(h, AddRuleCommand.new("router5", _way_in(h, one[2] as Dictionary)))
		equal(PerDoor.in_the_way(h.get_state()).get("do", ""), one[3], label + ": what is said first")
		equal(Guide.step(h.get_state()), "errand_ingegerd", label + ": and it is said")
		reloaded(h)
		_follow(h, label)
		equal(_who_gets_in(h), could, label + ": everybody else gets in as before")
		_page_works(h, label)


## Tomas's own rule has been opened to every port and to anybody, and it stands above whatever is new.
func _every_port_to_tomas(h: GameHost) -> void:
	var ip: String = str(Guide.machine_of(h.get_state(), Customers.TOMAS)["ip"])
	for rule_now: Dictionary in device(h, "router5")["rules"]:
		if str(rule_now["to_ip"]) == ip:
			does(h, ChangeRuleCommand.new("router5", int(rule_now["id"]), rule_now.merged({"from": "any", "port": 0, "to_port": 0, "proto": "any"}, true)))
			return
	check(false, "Tomas has a rule")


## Those customers whose every door opens.
func _who_gets_in(h: GameHost) -> Array:
	return h._sim.firm.customers.ids().filter(func(who: String) -> bool: return Tries.stopped_at_door(h._sim, who).is_empty())


func _follow(h: GameHost, label: String) -> void:
	for _turn: int in 20:
		if str(_per(h)["state"]) == Errands.DONE:
			return
		var state: Dictionary = h.get_state()
		var stands: Dictionary = PerDoor.in_the_way(state)
		if stands.is_empty():
			break
		_said(h)
		for key: String in ["say", "ask", "where"]:
			var line: String = SiteLines.step(state, {}, "errand_ingegerd", key)
			check(line.contains("ule %d" % stands["own"]) and (line.contains("ule %d" % stands["no"]) or key == "ask"), "%s, %s names the rules: %s" % [label, key, line])
		var own: Dictionary = (device(h, "router5")["rules"] as Array)[int(stands["own"]) - 1]
		var note: String = "\n".join(SiteLines.note(state, {}, "errand_ingegerd"))
		if str(stands["do"]) == "hidden":
			equal(note, "", label + ": there is nothing to type")
			does(h, MoveRuleCommand.new("router5", int(own["id"]), -1))
		else:
			var port: String = PerDoor.values(state)["per_other"]
			check(note.contains(port), label + ": the port is on the note: " + note)
			does(h, ChangeRuleCommand.new("router5", int(own["id"]), own.merged({"port": port.to_int(), "to_port": 22}, true)))
	check(str(_per(h)["state"]) == Errands.DONE, "%s: it never ends: %s" % [label, PerDoor.in_the_way(h.get_state())])


## Her page, for Per and for somebody nobody knows.
func _page_works(h: GameHost, label: String) -> void:
	equal(Tries.stopped_at_door(h._sim, Customers.INGEGERD), {}, label + ": her page from Per's home")
	# Whoever is out there is no computer of ours, so it is asked of the network and not as a command.
	equal(h._sim.connect_port(str(h._sim.firm.customers.value("unknown_visitor")), Ip.parse(Guide.name_leads_to(h.get_state(), Customers.INGEGERD)), 8080)["code"], "OK", label + ": and from anywhere")


## The bills first, and Per after that.
func test_in_the_other_order() -> void:
	var h: GameHost = _evening()
	go(h, "office")
	does(h, BillWayCommand.new("reminder"))
	equal(Guide.step(h.get_state()), "errands_left", "Per's paper is still there")
	does(h, RingErrandCommand.new(PerDoor.ID, "how"))
	_lets_in(h)
	equal(str(_per(h)["state"]), Errands.DONE, "both on one evening")
	check(str(bill(h)["stage"]) == Bill.OPEN and int(bill(h)["reminded"]) == h._sim.firm.day, "and the reminder is in the post")


func test_tomas_comes_the_same_evening() -> void:
	var h: GameHost = _evening()
	var said: String = calls_him(h, ["bring"])
	whole(said)
	check(said.contains("tonight, at 18:30"), "he says so: " + said)
	equal([bill(h)["stage"], int(bill(h)["comes"])], [Bill.COMES, h._sim.firm.day], "tonight")
	check(str(shown(h)["paper"]["lines"][-1]).contains("tonight"), "it stands on the paper: %s" % [shown(h)["paper"]["lines"]])
	equal(Guide.step(h.get_state()), "bill_bag", "he goes before a paper that can hang there")
	_said(h)
	reloaded(h)
	go(h, "office")
	sorts(h)
	bag(h, "say", "hat")
	bag(h, "owe", "nothing")
	equal([bill(h)["stage"], got(h, h._sim.firm.day)], [Bill.OVER, 798], "gone through and paid on the day it was found")
	_lets_in(h)
	equal(str(_per(h)["state"]), Errands.DONE, "and Per has his way in, the third thing that evening")
	equal(str(firm(h)["date"]["text"]), "Thursday 26 February", "all on one day")


## Half an hour before he comes he says so, and after eight it is another evening.
func test_when_he_is_called_late() -> void:
	var h: GameHost = _evening()
	h._sim.firm.clock = GameDate.minutes_of("18:20")
	var said: String = calls_him(h, ["bring"])
	check(said.contains("in half an hour") and int(bill(h)["comes"]) == h._sim.firm.day, "soon: " + said)
	h = _evening()
	h._sim.firm.clock = GameDate.minutes_of("20:00")
	said = calls_him(h, ["bring"])
	check(said.contains("on Friday 27 February, at 18:30"), "tomorrow: " + said)
	equal(int(bill(h)["comes"]), h._sim.firm.day + 1, "and so it is")
	check(types(until_day(h, h._sim.firm.day + 1)).has("bill_comes"), "he is there the evening after")


## Whoever does nothing is told once more, and then it is too late. Nobody has to come in for that, and nothing is stuck.
func test_doing_nothing_about_per() -> void:
	var h: GameHost = _evening()
	does(h, BillWayCommand.new("let_go"))
	var seen: Array = does(h, EndDayCommand.new())["events"]
	equal(str(firm(h)["date"]["text"]), "Friday 27 February", "the last evening for it is where home leads")
	check(seen.any(func(event: Dictionary) -> bool: return str(event["type"]) == "errand_warned" and str(event["errand"]) == PerDoor.ID), "he has called again: %s" % [types(seen)])
	_card(h, seen, "Per has called about his aunt's photographs.")
	reloaded(h)
	seen = until_day(h, GameDate.day_of(2009, 3, 2))
	check(types(seen).has("errand_lost"), "the meeting is over: %s" % [types(seen)])
	check(seen.all(func(event: Dictionary) -> bool: return str(event["type"]) != "errand_lost" or not bool(event["needs_player"])), "and that is no evening of ours")
	_card(h, seen, "has had its annual meeting")
	equal(str(_per(h)["state"]), Errands.LOST, "somebody else's evening")
	check(not (Guide.step(h.get_state()) in ["errands_left", "errand_ingegerd"]), "nobody asks for it any more: " + Guide.step(h.get_state()))
	var day: int = h._sim.firm.day
	does(h, EndDayCommand.new())
	check(h._sim.firm.day > day, "and the days go on")


## The card says it about Per and his aunt, and not as about any other paper.
func _card(h: GameHost, events: Array, says: String) -> void:
	var lines: Array[String] = DayCard.lines(h.get_state(), {"ok": true, "days": 1, "events": events}, OutWork.read_file(DAY_WORDS), OutWork.read_file(LETTERS))
	check(lines.any(func(line: String) -> bool: return line.contains(says)), "%s: %s" % [says, lines])
	for line: String in lines:
		whole(line)


## He has a way in already, or his aunt is no customer: then nobody asks for one, and the evening is as it was.
func test_when_there_is_nothing_to_ask_for() -> void:
	with_per = true
	var h: GameHost = owes(func(it: GameHost) -> void: _lets_in(it))
	equal([_per(h), Guide.step(h.get_state())], [{}, "bill_decide"], "he can do it himself")
	h = owes(func(it: GameHost) -> void: it._sim.delete_machine(PerDoor.machine(it._sim).id))
	equal(_per(h), {}, "she has no machine, so there is nothing to let him in to")


## What Per says on the phone is where he really comes from.
func test_his_address_is_one_address() -> void:
	var home: String = ""
	var nets: Dictionary = OutWork.read_file("res://data/internet.json")
	for list: Variant in nets.values():
		if list is Array:
			for one: Variant in list as Array:
				if one is Dictionary and str((one as Dictionary).get("id", "")) == Customers.INGEGERD:
					home = str((one as Dictionary)["ip"])
	equal(home, str(PerDoor.door()["home"]), "data/internet.json and data/errands.json")
