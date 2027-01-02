extends "res://tests/case_zeb.gd"
## A player skipped day after day and nobody told them anything. From the evening the sawmill has paid, nobody
## goes home twice in a row to an evening with nothing in it, until the story goes no further. Then it says so.

const Days := preload("res://tests/story_days.gd")


## This player knows nothing of the spring: the story ends in December here. test_spring_whole plays the rest.
func _without_the_spring() -> void:
	SpringJob.forced = 0
	Roofs.forced = 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		SpringJob.forced = -1
		Roofs.forced = -1


func _through(deal: String, only_to_the_end: bool = false) -> Days:
	var h: GameHost = zeb_ready(true)
	_without_the_spring()
	var player: Days = Days.new()
	player.deal = deal
	player.who = "alone"
	player.only_to_the_end = only_to_the_end
	player.play_days(h)
	return player


func test_no_empty_evenings() -> void:
	for deal: String in ["both", "not_now"]:
		var player: Days = _through(deal)
		for one: Dictionary in player.homes:
			if bool(one["over"]) or bool(one["ending"]):
				break
			# With both Zeb and Care switched off, the 60-day rest_max cap splits the 89-day wait to November's auction.
			if deal == "not_now" and int(one["to"]) - int(one["day"]) == player.h._sim.firm.rest_max():
				continue
			check(not bool(one["empty"]), "%s: an evening with nothing in it, %s: %s" % [deal, GameDate.of(one["to"])["text"], ", ".join(PackedStringArray(one["comes"]))])
		equal(Array(player.problems).filter(func(line: String) -> bool: return line.contains("stuck")), [], "%s: the way leads on" % deal)


func test_the_end_says_so() -> void:
	var player: Days = _through("not_now", true)
	var h: GameHost = player.h
	zeb_ready(true)  # the parts are open again
	_without_the_spring()
	Care.forced = 0
	equal(str(player.homes[-1]["why"]), "the month is added up", "the way home led to the evening the month is added up")
	var state: Dictionary = h.get_state()
	var month: Dictionary = (firm(h)["months"] as Array)[-1]
	equal([int(GameDate.of(int(firm(h)["day"]))["day"]), int(month["day"]), bool(firm(h)["rest"]["over"])], [25, int(firm(h)["day"]), true], "the last evening is the one the month is added up")
	var said: String = SiteLines.step(state, {}, Guide.step(state), "say")
	for part: String in [str(month["month"]), PaperTheme.kr(int(month["in"])), PaperTheme.kr(int(month["out"])), PaperTheme.kr(int(firm(h)["money"]))]:
		check(said.contains(part), "%s is told: %s" % [part, said])
	check(not said.contains("{") and not said.contains("-"), said)
	check(SiteLines.step(state, {}, Guide.step(state), "task").contains("as far as the story goes"), "the card says it")
	check((load("res://ui/sheets/calendar_sheet.gd") as GDScript).call("_going_home", firm(h)["rest"], int(firm(h)["day"])).contains("as far as the story goes"), "and so does the calendar")
	h = reloaded(h)
	for evening: int in 40:
		state = h.get_state()
		var home: Dictionary = firm(h)["rest"]
		var at: String = str(firm(h)["date"]["text"])
		equal([bool(home["over"]), int(home["day"]), str(home["why"])], [true, int(firm(h)["day"]) + 1, ""], at + ": nothing is pointed at")
		equal(Guide.targets(state)["kind"], "none", at + ": and no label hangs anywhere")
		for key: String in ["say", "ask", "task", "where"]:
			var line: String = SiteLines.step(state, {}, Guide.step(state), key)
			check(not line.contains("25th") and not line.contains("calendar"), "%s, %s: %s" % [at, key, line])
			if evening > 0 and int(firm(h)["day"]) != int((firm(h)["months"] as Array)[-1]["day"]):
				check(not line.contains("story"), "%s: it is said once: %s" % [at, line])
		does(h, EndDayCommand.new())
	Care.forced = -1


## An ordinary evening begins at ten past four, and that is still today.
func test_today_until_five() -> void:
	var state: Dictionary = zeb_ready().get_state()
	state["firm"]["rest"] = {}
	for entry: Array in [[970, "today"], [1019, "today"], [1020, "tonight"], [1200, "tonight"], [299, "tonight"], [300, "today"]]:
		state["firm"]["clock"] = entry[0]
		for step: String in ["quiet_garage", "quiet_office"]:
			var said: String = SiteLines.step(state, {}, step, "say")
			equal([said.contains("today"), said.contains("tonight")], [entry[1] == "today", entry[1] == "tonight"], "%s at %d: %s" % [step, entry[0], said])
		for step: String in ["wait_month", "wait_window"]:
			for key: String in ["say", "ask", "where"]:
				var line: String = SiteLines.step(state, {}, step, key)
				check(not line.contains("tonight" if entry[1] == "today" else "today"), "%s at %d: %s" % [step, entry[0], line])


## Zeb has worked for us before the day with the papers in some games. The clinic is not what Jocke talks about then either, and the city network has
## the line to the driving school until six.
func test_a_quiet_day_is_about_zeb() -> void:
	var state: Dictionary = zeb_ready().get_state()
	(state["firm"] as Dictionary).erase("errands")
	state["firm"]["rest"] = {}
	state["firm"]["clock"] = 620
	var today: int = int(state["firm"]["day"])
	# As Zeb.snapshot() gives it, for somebody who has finished one job and is not on the phone.
	state["firm"]["zeb"] = {"stage": Zeb.WORKS, "deal": "both", "since": today - 30, "mail": {}, "offers": [], "said": [], "said_at": [], "ring_day": -1, "rings": false, "lost": {},
			"from": "", "sent_to": "", "wants": {}, "mails": [], "call": {}, "calls": [{"id": "mack", "day": today - 3}], "drawings": {}, "knows": {}, "worked": "0", "costs": 0,
			"notes": [], "mum": {}, "september_job": {}, "away": {}}
	var said: String = SiteLines.step(state, {}, "quiet_garage", "say")
	check(said.contains("today") and not said.contains("clinic"), said)
	state["firm"]["zeb"]["away"] = {"boy": {"state": ZebAway.DONE, "day": today}}
	for step: String in ["quiet_garage", "quiet_office"]:
		state["firm"]["clock"] = 620
		said = SiteLines.step(state, {}, step, "say")
		check(said.contains("driving school") and said.contains("Nothing else is waiting today.") and not said.contains("clinic"), said)
		state["firm"]["clock"] = 1080
		check(not SiteLines.step(state, {}, step, "say").contains("driving school"), step + ": it is mended by six")
	state["firm"]["zeb"]["calls"][0]["day"] = today
	check(SiteLines.step(state, {}, "quiet_garage", "say").contains("Zeb is on his way home"), "he has just hung up")


## A month with more going out than coming in is told without a minus sign.
func test_a_last_month_that_was_short() -> void:
	var state: Dictionary = zeb_ready().get_state()
	state["firm"]["rest"]["over"] = true
	state["firm"]["months"] = [{"day": int(state["firm"]["day"]), "month": "August", "in": 1000, "out": 1250, "lines": []}]
	var said: String = SiteLines.step(state, {}, "quiet_garage", "say")
	check(said.contains("it was 250\u00a0kr short") and not said.contains("-"), said)


## Zeb rings on the evening the calendar leads to, whatever he is paid with and however long it is between two of his calls.
func test_zeb_rings_when_the_calendar_says() -> void:
	for deal: String in ["both", "pay", "free"]:
		var h: GameHost = written()
		does(h, SettleZebCommand.new(deal))
		var rang: int = 0
		for turn: int in 40:
			match now(h):
				"zeb_rings":
					rang += 1
					does(h, AnswerZebCommand.new())
					solve(h, WAYS[str(call_of(h)["id"])][0])
					does(h, HangUpZebCommand.new("done"))
				"zeb_customer", "zeb_read_mail", "zeb_read_note", "zeb_send":
					send_him(h)
				"zeb_wait":
					var to: int = int(firm(h)["rest"]["day"])
					rest(h)
					equal(int(firm(h)["day"]), to, "%s: the evening it said" % deal)
					check(now(h) in ["zeb_customer", "zeb_read_mail", "zeb_read_note", "zeb_send", "zeb_rings", "zeb_mum", "zeb_boy_rings", "zeb_form"], "%s: something is there on %s, and not %s" % [deal, GameDate.of(to)["text"], now(h)])
				var other when other == "zeb_mum" or other == "zeb_form" or other.begins_with("zeb_boy_"):
					var by: Days = Days.new()
					by.h = h
					by._with_zeb(other)
					equal(Array(by.problems), [], "%s: %s is done" % [deal, other])
				_:
					break
		equal(rang, Zeb.order().size(), deal + ": every one of his calls")


## The lines are written for the garage. At the office, the clinic, the sawmill and the school nobody is sent to the garage door.
func test_nobody_is_sent_to_a_door_that_is_elsewhere() -> void:
	var steps: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/site_steps.json")) as Dictionary)["steps"]
	var state: Dictionary = zeb_ready().get_state()
	var seen: int = 0
	for id: String in steps:
		var lines: Array = []
		for key: String in steps[id]:
			lines.append_array(steps[id][key] if steps[id][key] is Array else [steps[id][key]])
		for line: Variant in lines:
			if not str(line).to_lower().contains("garage door"):
				continue
			seen += 1
			state["place"]["at"] = "office"
			var there: String = SiteLines._by_the_door_here(state, str(line))
			check(not there.to_lower().contains("garage door"), "%s at the office: %s" % [id, there])
			state["place"]["at"] = "garage"
			equal(SiteLines._by_the_door_here(state, str(line)), str(line), id + " in the garage")
	check(seen > 15, "%d lines" % seen)


## From the first bill to the sawmill: one way home, over the days when nobody needs anybody, to the evening he pays and rings.
func test_from_the_first_bill() -> void:
	var saw: RefCounted = (load("res://tests/case_sawmill.gd") as GDScript).new()
	var h: GameHost = saw.call("shown_round") as GameHost
	saw.call("half", h)
	does(h, LookCommand.new("m_saw"))
	does(h, ShowWorkCommand.new("mill"))
	does(h, GoCommand.new("garage"))
	does(h, InvoiceMillCommand.new())
	equal(Guide.step(h.get_state()), "wait_mill_paid", "the bill is posted")
	var to: int = int(firm(h)["rest"]["day"])
	check(SiteLines.step(h.get_state(), {}, "wait_mill_paid", "where").contains(str(GameDate.of(to)["text"])), "the card names the evening the button leads to")
	var reply: Dictionary = does(h, EndDayCommand.new())
	equal([int(reply["day"]), Guide.step(h.get_state())], [to, "phone_rolf"], "there at once, and the phone rings")


## Somebody who leaves all three papers hanging, with the clinic's card machine unplugged, is not stopped on every evening it is open late.
func test_papers_can_hang() -> void:
	var h: GameHost = zeb_ready(true)
	var in_a_row: int = 0
	for turn: int in 25:
		var reply: Dictionary = does(h, EndDayCommand.new())
		in_a_row = in_a_row + 1 if (reply["events"] as Array).is_empty() else 0
		check(in_a_row < 2, "nothing twice in a row up to %s" % GameDate.of(reply["day"])["text"])


## The day it leads to is told with its reason, and what lies before it is not forgotten.
func test_the_reason_stands_there() -> void:
	var sheet: GDScript = load("res://ui/sheets/calendar_sheet.gd")
	var rest: Dictionary = {"day": 9, "text": "Monday 25 August", "known": true, "why": "the month is added up", "passes": true}
	equal(sheet.call("_going_home", rest, 3), " Monday 25 August: the month is added up. Everything marked before that day gets done without you.", "both are said")
	rest["why"] = ""
	rest["passes"] = false
	check(str(sheet.call("_going_home", rest, 3)).contains("Nobody needs you before Monday 25 August."), "a day, and no name")
	rest["waits"] = true
	equal(sheet.call("_going_home", rest, 3), "", "not while something waits tonight")
	rest["waits"] = false
	rest["known"] = false
	equal(sheet.call("_going_home", rest, 3), "", "a day nobody knows is not given away")
	# A call is never named before it comes.
	var events: Array = Zeb.summer().map(func(id: String) -> String: return str(Zeb.info(id)["wants"]["event"]))
	var calls: Array = _through("both").homes.filter(func(one: Dictionary) -> bool: return (one["comes"] as Array).any(func(type: String) -> bool: return events.has(type)))
	check(calls.size() >= 4 and calls.all(func(one: Dictionary) -> bool: return not str(one["why"]).contains("Zeb") and not str(one["why"]).contains("call")), "no name: %s" % [calls.map(func(one: Dictionary) -> String: return str(one["why"]))])


## A customer can have been helped before noon, and then nobody says "tonight".
func test_a_quiet_morning_is_not_an_evening() -> void:
	var state: Dictionary = zeb_ready().get_state()
	state["firm"]["rest"] = {}
	for step: String in ["quiet_garage", "quiet_office"]:
		for day: int in 3:
			state["firm"]["day"] = int(state["firm"]["day"]) + 1
			state["firm"]["clock"] = 10 * 60 + 20
			var morning: String = SiteLines.step(state, {}, step, "say")
			check(morning != "" and not morning.contains("tonight"), "%s in the morning: %s" % [step, morning])
			state["firm"]["clock"] = 18 * 60
			equal(SiteLines.step(state, {}, step, "say").replace("tonight", "today"), morning, step + ": the same in the evening")
