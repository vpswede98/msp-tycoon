extends "res://tests/case_march.gd"
## From the evening Per's paper hangs there to the first Monday in March, for a firm where somebody is employed. Whatever is done about him and about Tomas's bills,
## home leads there, nothing is asked for that is over, and the Monday begins as it does without them.

const EVENING := "Thursday 26 February"
const MONDAY := "Monday 2 March"
## What is done on the 26th: what about Per, and what about the bills.
const DONE: Array[Array] = [["lets_in", "let_go"], ["lets_in", ""], ["", "let_go"], ["", ""], ["asks", "reminder"], ["lets_in", "bring"], ["", "bring"]]


## The month's page of the 25th comes by itself, and so does the evening after it.
func _evening(who: String, zeb: bool) -> GameHost:
	var h: GameHost = after_february(who, "plain", BEST, zeb)
	h._sim.firm.day = GameDate.day_of(2009, 2, 24)
	h._sim.after_command("reset")
	h._rest = {}
	while h._sim.firm.day < GameDate.day_of(2009, 2, 26):
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal(str(firm(h)["date"]["text"]), EVENING, "%s: the evening" % who)
	equal(str(_per(h).get("state", "")), Errands.OPEN, who + ": Per's paper hangs there")
	check(Bill.is_open(h._sim.firm), who + ": beside the bills")
	return h


func _per(h: GameHost) -> Dictionary:
	return h._sim.firm.errands.paper(PerDoor.ID)


func _about_per(h: GameHost, what: String) -> void:
	if what == "":
		return
	does(h, RingErrandCommand.new(PerDoor.ID, "how"))
	if what == "lets_in":
		does(h, AddRuleCommand.new("router5", {"action": "allow", "proto": "tcp", "port": 2022, "outside": 1, "from": str(PerDoor.door()["home"]),
				"to_ip": str(Guide.machine_of(h.get_state(), Customers.INGEGERD)["ip"]), "to_port": 22}))
		equal(str(_per(h)["state"]), Errands.DONE, "he gets in")


## Tomas is asked to come, and the player goes home before he has been there: that is the longest way through these days.
func _about_bills(h: GameHost, what: String) -> void:
	if what == "bring":
		for line: String in ["", "about", "bring"]:
			does(h, BillCallCommand.new("tomas", line))
		equal(int(h._sim.firm.spring.bill["comes"]), h._sim.firm.day, "he comes tonight")
	elif what != "":
		does(h, BillWayCommand.new(what))


## Home by the one way there is, saved and loaded each evening, until the Monday has begun. Returns all that has happened.
func _home_to_march(h: GameHost, label: String) -> Array:
	var seen: Array = []
	for _i: int in 8:
		if March.is_on(h._sim.firm):
			return seen
		h._sim.place = NetworkSim.GARAGE
		h._sim.after_command("reset")
		var day_before: int = h._sim.firm.day
		seen.append_array(does(h, EndDayCommand.new())["events"] as Array)
		check(h._sim.firm.day > day_before, label + ": the days go on")
		check(h.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), label + ": it loads on " + str(firm(h)["date"]["text"]))
	check(March.is_on(h._sim.firm), "%s: March comes, and it is %s" % [label, firm(h)["date"]["text"]])
	return seen


func _follow(who: String, zeb: bool, per: String, bills: String) -> void:
	var label: String = "%s, Per: %s, bills: %s" % [who, per, bills]
	var h: GameHost = _evening(who, zeb)
	check(not bool(h.submit(SendErrandCommand.new(PerDoor.ID, ["how"]))["ok"]), label + ": nobody of ours is sent there with it")
	_about_per(h, per)
	_about_bills(h, bills)
	var seen: Array = _home_to_march(h, label)
	var happened: Array = seen.map(func(event: Dictionary) -> String: return str(event["type"]))
	var is_done: bool = per == "lets_in"
	equal(happened.count("errand_warned"), 0 if is_done else 1, label + ": he calls once more, or has no reason to: %s" % [happened])
	equal(str(_per(h)["state"]), Errands.DONE if is_done else Errands.LOST, label + ": his paper is over")
	equal(int(h._sim.firm.spring.march["day"]), h._sim.firm.day, label + ": it is the first of the two")
	if bills != "bring":
		# Tomas can take the Monday, and then it is the first free day after him.
		equal(str(firm(h)["date"]["text"]), MONDAY, label + ": on its own day")
	at_our_desk(h)
	var step: String = Guide.step(h.get_state())
	check(not step in ["errand_ingegerd", "errands_left", "errands_pick"], label + ": nobody asks for Per's way in: " + step)
	check(GuideMarch.STEPS.has(step), label + ": the day begins: " + step)


func test_with_somebody_hired_and_zeb() -> void:
	for one: Array in DONE:
		_follow("malin", true, one[0], one[1])


func test_with_somebody_hired_and_no_zeb() -> void:
	for one: Array in [DONE[0], DONE[3], DONE[6]]:
		_follow("dragan", false, one[0], one[1])


## The whole way through, with both done on the evening and the two Mondays after it.
func test_through_both_mondays() -> void:
	var h: GameHost = _evening("malin", true)
	_about_per(h, "lets_in")
	_about_bills(h, "let_go")
	_home_to_march(h, "both")
	until_march(h, "change")
	equal(str(firm(h)["date"]["text"]), "Monday 9 March", "the second Monday is where it was")
	check(bool(PerDoor.gets_in(h._sim)["ok"]), "and Per still gets in")
