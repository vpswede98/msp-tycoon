extends "res://tests/case_zeb.gd"
## The calendar has one way home when every evening before the day it names would be an empty one. Otherwise the short way leads to the first
## evening that is not, and says which when the player has been told. Looked at on
## every evening of the whole story, by letting somebody else go home one evening at a time from there.

const Days := preload("res://tests/story_days.gd")

var _seen_days: Array[Dictionary] = []
var _wrong: PackedStringArray = []
var _letters: Dictionary = Firm._read_json("res://data/letters.json")


func _copy(h: GameHost) -> GameHost:
	var again := GameHost.new(7)
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "the copy loads")
	return again


func _mails(h: GameHost) -> int:
	return FirmMail.mails(h.get_state(), _letters, {}).size()


## What one meets on the evenings before the named day, as "date: what".
func _found_before(h: GameHost, until: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var by_day: GameHost = _copy(h)
	var before: String = Guide.step(by_day.get_state())
	var mails: int = _mails(by_day)
	while int(firm(by_day)["day"]) < until - 1:
		var today: int = int(firm(by_day)["day"])
		var reply: Dictionary = by_day.submit(EndDayCommand.new(today + 1))
		var step: String = Guide.step(by_day.get_state())
		if int(firm(by_day)["day"]) == today:
			# The night the power goes begins on the same date, and nobody goes home from it before it is over. Without this the look never ended.
			out.append("%s: %s, %s" % [GameDate.of(today)["text"], "the night begins" if by_day._sim.firm.night_call.is_on() else "refused, " + str(reply["code"]), step])
			break
		if not bool(reply["ok"]) or not (reply["events"] as Array).is_empty() or not (reply["months"] as Array).is_empty() or (not Guide.is_idle(step) and step != before) or _mails(by_day) != mails:
			out.append("%s: %s, %s" % [GameDate.of(int(firm(by_day)["day"]))["text"], types(reply) if bool(reply["ok"]) else reply["code"], step])
	return out


## A button on the calendar leads on: to a later date, or into the night the power goes. A date that stands still is somebody who cannot go home.
func _press(h: GameHost, to: int, label: String) -> void:
	var there: GameHost = _copy(h)
	var from: int = int(firm(there)["day"])
	var was_night: bool = there._sim.firm.night_call.is_on()
	var reply: Dictionary = there.submit(EndDayCommand.new(to))
	var night_begins: bool = not was_night and there._sim.firm.night_call.is_on()
	if not bool(reply["ok"]) or int(firm(there)["day"]) <= from and not night_begins:
		_wrong.append("%s: the way home to %d leads nowhere, %s %s" % [label, to, reply["code"], reply["text"]])


## With a job to do, or a paper on the hooks: the short button leads to the first evening it can be done, not to one when they are closed.
func _look_with_a_job(h: GameHost, soon: int, label: String) -> void:
	var by_day: GameHost = _copy(h)
	while int(firm(by_day)["day"]) < int(firm(h)["rest"]["day"]) - 1:
		var today: int = int(firm(by_day)["day"])
		var reply: Dictionary = by_day.submit(EndDayCommand.new(today + 1))
		if int(firm(by_day)["day"]) == today:
			return
		var state: Dictionary = by_day.get_state()
		var is_something: bool = not Guide.is_idle(Guide.step(state)) or not GuideErrands.fitting(state).is_empty() or not (reply["events"] as Array).is_empty() or not (reply["months"] as Array).is_empty()
		if today + 1 == soon:
			if not is_something:
				_wrong.append("%s: nothing can be done on that evening, %s" % [label, Guide.step(state)])
			return
		if is_something:
			_wrong.append("%s: passes %s, %s %s" % [label, GameDate.of(today + 1)["text"], Guide.step(state), types(reply)])
			return
	if soon >= 0:
		_wrong.append(label + ": the evening never comes")


## Both buttons, on this evening. The short one leads to an evening with something in it, the first there is, and has its date when somebody
## has told it. Without it there is nothing before the day on the long one, or nothing the player could know of.
func _look(h: GameHost) -> void:
	var rest: Dictionary = firm(h)["rest"]
	var from: int = int(firm(h)["day"])
	var is_far: bool = int(rest["day"]) > from + 1
	var soon: int = int(rest["soon"])
	var label: String = "%s to %s, or %s" % [GameDate.of(from)["text"], rest["text"], GameDate.of(soon)["text"] if soon >= 0 else "-"]
	var one: Dictionary = {"from": from, "to": int(rest["day"]), "step": Guide.step(h.get_state()), "one_way": is_far and soon < 0, "soon": soon}
	_seen_days.append(one)
	if EndDayCommand.rest(h._sim, h._sim.get_state()) != rest:
		_wrong.append(label + ": the calendar kept what is not so any more")
	_press(h, -1, label)
	if soon >= 0:
		_press(h, soon, label)
	if not is_far:
		if soon >= 0:
			_wrong.append(label + ": two buttons for tomorrow")
		return
	if soon >= 0 and (soon <= from or soon >= int(rest["day"])):
		_wrong.append(label + ": it is not before that")
	if not bool(rest["idle"]) or not h._sim.firm.errands.open_papers().is_empty():
		_look_with_a_job(h, soon, label)
		return
	var found: PackedStringArray = _found_before(h, soon if soon >= 0 else int(rest["day"]))
	if bool(rest["known"]) and not found.is_empty():
		_wrong.append("%s passes %s" % [label, found])
	if soon >= 0:
		if str(rest["soon_text"]) != "" and str(rest["soon_text"]) != str(GameDate.of(soon)["text"]) or str(rest["soon_text"]) == "" and not bool(rest["known"]):
			_wrong.append("%s has the name '%s'" % [label, rest["soon_text"]])
		var there: GameHost = _copy(h)
		var before: Array = [Guide.step(there.get_state()), _mails(there)]
		var reply: Dictionary = there.submit(EndDayCommand.new(soon))
		var is_open: bool = OutWork.is_late_open(there._sim.firm, soon) and EndDayCommand._dentist_needs_somebody(there._sim)
		if not bool(reply["ok"]) or not is_open and (reply["events"] as Array).is_empty() and (reply["months"] as Array).is_empty() and before == [Guide.step(there.get_state()), _mails(there)]:
			_wrong.append(label + ": nothing happens on that evening")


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
		check(days.any(func(one: Dictionary) -> bool: return bool(one["one_way"])), plan + ": some evenings have one way home")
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


## The bill to the sawmill is posted: nothing before 10 July. With anything left to do, both ways are there.
func test_what_keeps_the_second_way() -> void:
	var saw: RefCounted = (load("res://tests/case_sawmill.gd") as GDScript).new()
	var h: GameHost = saw.call("shown_round") as GameHost
	saw.call("half", h)
	does(h, LookCommand.new("m_saw"))
	does(h, ShowWorkCommand.new("mill"))
	does(h, GoCommand.new("garage"))
	does(h, InvoiceMillCommand.new())
	equal([firm(h)["rest"]["idle"], firm(h)["rest"]["soon"]], [true, -1], "nothing until he pays")
	var ordered: GameHost = _copy(h)
	# The firm has one of everything by then, so one of them is sent back first.
	_send_back(ordered, "s8")
	does(ordered, OrderItemCommand.new("s8"))
	equal([firm(ordered)["rest"]["day"], firm(ordered)["rest"]["soon"]], [int(firm(ordered)["day"]) + 1, -1], "a box from the shop comes tomorrow, so that is the one way home")
	var unsaved: GameHost = _copy(h)
	for port: String in ["lan1", "lan2", "lan3", "lan4"]:
		if unsaved._sim.peer_of("k_router/" + port) != "":
			unsaved._sim.disconnect_cable(unsaved._sim.port_at("k_router/" + port).cable_id)
			break
	unsaved._sim._settle()
	unsaved._rest = {}  # the cable was pulled without a command
	check(OutWork.open_day_from(unsaved._sim.firm, int(firm(unsaved)["day"]) + 1) < int(firm(unsaved)["rest"]["day"]), "she is open late before that")
	equal(firm(unsaved)["rest"]["soon"], OutWork.open_day_from(unsaved._sim.firm, int(firm(unsaved)["day"]) + 1), "something is off at the dentist's: not tomorrow, a Friday, but her next late evening")
	equal(CalendarSheet.short_way(firm(unsaved)["rest"], false, true), "Go home until Monday 30 June", "and the button says so")
	var friday: GameHost = _copy(unsaved)
	does(friday, EndDayCommand.new(int(firm(friday)["day"]) + 1))
	# By then the dentist has asked for the player, so her evening is the way home itself and no second one is needed.
	equal([GameDate.weekday_of(int(firm(friday)["day"])), firm(friday)["rest"]["day"], firm(friday)["rest"]["known"]], [4, OutWork.open_day_from(friday._sim.firm, int(firm(friday)["day"]) + 1), true], "and the same said on the Friday")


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
	var clinic: Dictionary = state["firm"]["clinic"]
	var rest: Dictionary = state["firm"]["rest"]
	var is_near: bool = str(clinic["meter"]) == "coming"
	equal([rest["soon"], rest["soon_text"]], [int(clinic["meter_day"]), GameDate.of(int(clinic["meter_day"]))["text"]] if is_near else [-1, ""], "the new meter, or one way home")
	for key: String in ["ask", "task"]:
		check(SiteLines.step(state, {}, "wait_month", key).begins_with(CalendarSheet.way_home(state["firm"])), "he says what stands on the button: " + key)
