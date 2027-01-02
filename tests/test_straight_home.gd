extends "res://tests/case_zeb.gd"
## The calendar has one way home, and it leads to the first evening with something to do. Looked at on every evening of the whole story, by letting
## somebody else go home one evening at a time from there: none of the evenings that are passed has anything to do in it. What only falls on those
## days, such as money, a parcel or the new meter, is told when the player is back.

const Days := preload("res://tests/story_days.gd")

## Money, a box inside the door, and a customer who writes that a stop took long. They are there when the player is back.
const PASSED: PackedStringArray = ["month_page", "box_here", "late_read"]

var _seen_days: Array[Dictionary] = []
var _wrong: PackedStringArray = []


func _copy(h: GameHost) -> GameHost:
	var again := GameHost.new(7)
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "the copy loads")
	return again


## What there is to do on the evenings before the named day, as "date: what".
func _found_before(h: GameHost, until: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var by_day: GameHost = _copy(h)
	var before: String = Guide.step(by_day.get_state())
	while int(firm(by_day)["day"]) < until - 1:
		var today: int = int(firm(by_day)["day"])
		var reply: Dictionary = by_day.submit(EndDayCommand.new(today + 1))
		var step: String = Guide.step(by_day.get_state())
		if int(firm(by_day)["day"]) == today:
			# The night the power goes begins on the same date, and nobody goes home from it before it is over. Without this the look never ended.
			out.append("%s: %s, %s" % [GameDate.of(today)["text"], "the night begins" if by_day._sim.firm.night_call.is_on() else "refused, " + str(reply["code"]), step])
			break
		if not Guide.is_idle(step) and step != before and not step in PASSED:
			out.append("%s: %s, %s" % [GameDate.of(int(firm(by_day)["day"]))["text"], types(reply), step])
	return out


## A button on the calendar leads on: to a later date, or into the night the power goes. A date that stands still is somebody who cannot go home.
func _press(h: GameHost, to: int, label: String) -> void:
	var there: GameHost = _copy(h)
	var from: int = int(firm(there)["day"])
	var was_night: bool = there._sim.firm.night_call.is_on()
	var reply: Dictionary = there.submit(EndDayCommand.new(to))
	var night_begins: bool = not was_night and there._sim.firm.night_call.is_on()
	var is_night: bool = there._sim.firm.night_call.is_on() or NightGuest.is_on(there._sim.firm)
	_seen_days[-1].merge({"there": int(firm(there)["day"]), "comes": types(reply), "empty": not is_night and not bool(firm(there)["rest"]["over"]) and EndDayCommand._is_free(there.get_state())})
	if not bool(reply["ok"]) or int(firm(there)["day"]) <= from and not night_begins:
		_wrong.append("%s: the way home to %d leads nowhere, %s %s" % [label, to, reply["code"], reply["text"]])


## With a job to do, or a paper on the hooks: it leads to the first evening it can be done, not to one when they are closed.
func _look_with_a_job(h: GameHost, label: String) -> void:
	var by_day: GameHost = _copy(h)
	var until: int = int(firm(h)["rest"]["day"])
	while int(firm(by_day)["day"]) < until:
		var today: int = int(firm(by_day)["day"])
		var reply: Dictionary = by_day.submit(EndDayCommand.new(today + 1))
		if int(firm(by_day)["day"]) == today:
			return
		var state: Dictionary = by_day.get_state()
		var is_something: bool = not Guide.is_idle(Guide.step(state)) or not GuideErrands.fitting(state).is_empty() or EndDayCommand._is_dentist_waiting(by_day._sim) and OutWork.is_late_open(by_day._sim.firm, today + 1)
		if today + 1 == until and not is_something:
			_wrong.append("%s: nothing can be done on that evening, %s" % [label, Guide.step(state)])
		if today + 1 < until and is_something:
			_wrong.append("%s: passes %s, %s %s" % [label, GameDate.of(today + 1)["text"], Guide.step(state), types(reply)])
			return


## The way home on this evening.
func _look(h: GameHost) -> void:
	var rest: Dictionary = firm(h)["rest"]
	var from: int = int(firm(h)["day"])
	var is_far: bool = int(rest["day"]) > from + 1
	var label: String = "%s to %s" % [GameDate.of(from)["text"], rest["text"]]
	_seen_days.append({"from": from, "to": int(rest["day"]), "step": Guide.step(h.get_state()), "far": is_far})
	if rest.has("soon"):
		_wrong.append(label + ": there are two ways home")
	if EndDayCommand.rest(h._sim, h._sim.get_state()) != rest:
		_wrong.append(label + ": the calendar kept what is not so any more")
	_press(h, -1, label)
	if not is_far:
		return
	if str(rest["left"]) != "":
		_look_with_a_job(h, label)
	elif bool(rest["idle"]) and h._sim.firm.errands.open_papers().is_empty():
		var found: PackedStringArray = _found_before(h, int(rest["day"]))
		if bool(rest["known"]) and not found.is_empty():
			_wrong.append("%s passes %s" % [label, found])


func _watch(play: Callable) -> Array[Dictionary]:
	_seen_days = []
	_wrong = []
	going_home = _look
	play.call()
	going_home = Callable()
	equal(Array(_wrong), [], "nobody is sent past an evening with something in it")
	return _seen_days


func test_chapter_1() -> void:
	for plan: String in ["foretag", "villa"]:
		var days: Array[Dictionary] = _watch(func() -> void:
			var story: RefCounted = (load("res://tests/story.gd") as GDScript).new()
			story.set("plan", plan)
			story.call("play", host(2008), plan == "foretag", "Copy, March"))
		check(days.any(func(one: Dictionary) -> bool: return bool(one["far"])), plan + ": some evenings lead further than tomorrow")
		check(days.size() > 10, "%s: the whole chapter: %d" % [plan, days.size()])


func test_chapter_2() -> void:
	var days: Array[Dictionary] = _watch(func() -> void:
		var story: RefCounted = (load("res://tests/story2.gd") as GDScript).new()
		story.call("play_on", after_chapter_1()))
	check(days.size() > 5, "the dentist and the office: %d" % days.size())


func test_the_sawmill_the_school_and_zeb() -> void:
	for deal: String in ["both", "not_now"]:
		var days: Array[Dictionary] = _watch(func() -> void:
			var player: Days = Days.new()
			player.deal = deal
			player.who = "alone"
			player.play_days(zeb_ready(true)))
		check(days.size() > 5, "%s: %d" % [deal, days.size()])


func test_the_school_with_somebody_hired() -> void:
	var days: Array[Dictionary] = _watch(func() -> void:
		var story: RefCounted = (load("res://tests/story_school.gd") as GDScript).new()
		story.set("who", "malin")
		story.call("play_school", firm_ready()))
	check(days.size() > 5, "the school: %d" % days.size())


## From the evening before the two letters until the paper is written, with somebody hired and with nobody: every evening the way home leads to has something to do.
func test_january_and_february() -> void:
	for who: String in ["malin", "nobody"]:
		var winter: RefCounted = (load("res://tests/case_february.gd") as GDScript).new()
		(winter.get("_kept") as Dictionary).clear()  # played here, and not taken from what another test has left
		var days: Array[Dictionary] = _watch(func() -> void: winter.call("paper_day", who))
		equal(Array(winter.get("failures") as PackedStringArray), [], who + ": it can be played")
		days = days.filter(func(one: Dictionary) -> bool: return int(one["to"]) >= GameDate.day_of(2009, 1, 7))
		check(days.size() >= 4, "%s: %d" % [who, days.size()])
		for one: Dictionary in days:
			check(not bool(one["empty"]), "%s: %s has nothing in it, %s" % [who, GameDate.of(int(one["there"]))["text"], one["comes"]])


## The bills nobody has paid: whoever writes a reminder, or asks him so late that he comes another evening, is back on that evening and on none before it.
func test_the_two_bills() -> void:
	for what: String in ["reminder", "bring"]:
		var winter: RefCounted = (load("res://tests/case_bill.gd") as GDScript).new()
		var h: GameHost = winter.call("owes") as GameHost
		if what == "bring":
			h._sim.firm.clock = GameDate.minutes_of("20:00")
			winter.call("calls_him", h, ["bring"])
		else:
			does(h, BillWayCommand.new("reminder"))
		var its: Dictionary = h._sim.firm.spring.bill
		var day: int = int(its["comes" if what == "bring" else "answer_day"])
		var days: Array[Dictionary] = _watch(func() -> void: does(h, EndDayCommand.new()))
		equal(int(firm(h)["day"]), day, what + ": that is where home leads")
		check(not bool(days[0]["empty"]), what + ": and there is something to do")
		equal(Array(winter.get("failures") as PackedStringArray), [], what)


## The bill to the sawmill is posted: nothing before 10 July. A parcel tomorrow is no reason to come back, and something that is off at the dentist's is,
## on her next late evening. Whoever leaves that as well has chosen, and goes on to what comes next.
func test_what_is_worth_coming_back_for() -> void:
	var saw: RefCounted = (load("res://tests/case_sawmill.gd") as GDScript).new()
	var h: GameHost = saw.call("shown_round") as GameHost
	saw.call("half", h)
	does(h, LookCommand.new("m_saw"))
	does(h, ShowWorkCommand.new("mill"))
	does(h, GoCommand.new("garage"))
	does(h, InvoiceMillCommand.new())
	var paid: int = int(firm(h)["rest"]["day"])
	equal([firm(h)["rest"]["idle"], firm(h)["rest"]["left"]], [true, ""], "nothing until he pays")
	var unsaved: GameHost = _copy(h)
	for port: String in ["lan1", "lan2", "lan3", "lan4"]:
		if unsaved._sim.peer_of("k_router/" + port) != "":
			unsaved._sim.disconnect_cable(unsaved._sim.port_at("k_router/" + port).cable_id)
			break
	unsaved._sim._settle()
	unsaved._rest = {}  # the cable was pulled without a command
	var late: int = OutWork.open_day_from(unsaved._sim.firm, int(firm(unsaved)["day"]) + 1)
	check(late < paid, "she is open late before that")
	equal([firm(unsaved)["rest"]["day"], firm(unsaved)["rest"]["known"]], [late, true], "something is off at the dentist's: not tomorrow, a Friday, but her next late evening")
	equal(CalendarSheet.way_home(firm(unsaved)), "Go home until Monday 30 June", "and the button says so")
	# Birgitta has no internet the morning after, and calls about it. That comes unforeseen, so the player is back for it, and from there it is the same evening.
	does(unsaved, EndDayCommand.new())
	if int(firm(unsaved)["day"]) < late:
		equal([firm(unsaved)["rest"]["day"], firm(unsaved)["rest"]["known"]], [late, true], "she says it herself, and her evening is still the way home")
		does(unsaved, EndDayCommand.new())
	equal(int(firm(unsaved)["day"]), late, "that is where it leads")


## What the shop says to every line on its list, for every place it drives to: {"garage": {"s8": "OK"}}.
func _answers(h: GameHost) -> Dictionary:
	var out: Dictionary = {}
	for site: String in ["garage", "office", "clinic"]:
		out[site] = {}
		for item: Dictionary in Firm._read_json("res://data/shop.json")["items"]:
			if not item.has("sold_by"):
				out[site][str(item["id"])] = str(OrderItemCommand.new(str(item["id"]), site).validate(h._sim)["code"])
	return out


func _send_back(h: GameHost, item: String) -> void:
	for order: Dictionary in h._sim.firm._orders:
		if str(order["item"]) == item and str(order.get("site", "garage")) == "garage":
			order["state"] = "returned"


## The sawmill changes nothing about what can be bought for the garage, the office and the dentist's.
func test_the_shop_before_and_after_the_sawmill() -> void:
	var saw: RefCounted = (load("res://tests/case_sawmill.gd") as GDScript).new()
	var h: GameHost = saw.call("shown_round") as GameHost
	var earlier: GameHost = saw.call("micke_sits") as GameHost
	var before: Dictionary = _answers(earlier)
	saw.call("half", h)
	does(h, LookCommand.new("m_saw"))
	does(h, ShowWorkCommand.new("mill"))
	does(h, GoCommand.new("garage"))
	does(h, InvoiceMillCommand.new())
	equal(_answers(h), before, "the same as before the sawmill")
	for one: GameHost in [earlier, h]:
		_send_back(one, "s8")
		_send_back(one, "s24v")
		equal([_answers(one)["garage"]["s8"], _answers(one)["garage"]["s24v"]], ["OK", "OK"], "what isn't there any more can be ordered to the garage")
	check(not MillGuide.is_shopping(h.get_state()), "and the list opens on the garage again")


## The office window is painted on 29 May, and the month is added up on 25 June. A screen player went home for one evening and had nothing to do.
func test_the_friday_with_nothing_in_it() -> void:
	var office: RefCounted = (load("res://tests/case_office.gd") as GDScript).new()
	var h: GameHost = office.call("window_painted") as GameHost
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("gittan"))
	does(h, GoCommand.new("garage"))
	var state: Dictionary = h.get_state()
	equal(Guide.step(state), "wait_month", "nothing more tonight")
	var rest: Dictionary = state["firm"]["rest"]
	check(int(rest["day"]) > int(firm(h)["day"]) + 1, "not the next evening: %s" % rest)
	for key: String in ["ask", "task"]:
		check(SiteLines.step(state, {}, "wait_month", key).begins_with(CalendarSheet.way_home(state["firm"])), "he says what stands on the button: " + key)
