extends "res://tests/case_office.gd"
## What a page or Jocke says is true where the player stands and on the day it is said.

const Calendar := preload("res://ui/sheets/calendar_sheet.gd")

## The evening as it was saved, so that it is played to only once.
static var _saved: Dictionary = {}


## Rented and wired with a second address, on the evening of 27 May: the first month's page has been read before.
func _late(extra: bool = true) -> GameHost:
	if not _saved.has(extra):
		_saved[extra] = JSON.stringify(_play_to(extra).to_save())
	var h := GameHost.new(1)
	check(h.load_save(JSON.parse_string(_saved[extra])), "that evening again")
	return h


func _play_to(extra: bool) -> GameHost:
	var h: GameHost = offered()
	_tomas_moved(h)
	while int(firm(h)["day"]) < 119:
		end_day(h)
		if str(firm(h)["office"]["page"]) != "":
			does(h, ReadPageCommand.new())
	does(h, NoteSeenCommand.new("read_eva_contract_month"))
	_micke_has_more(h)
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	does(h, GoCommand.new("garage"))
	does(h, OrderFibreCommand.new("foretag", "office", extra))
	end_day(h)
	does(h, GoCommand.new("office"))
	return h


func _wire(h: GameHost) -> void:
	does(h, SetDeskCommand.new("sink"))
	does(h, PlaceDeviceCommand.new(int(GuideSites._orders(h.get_state(), "office", "arrived")[0]["id"])))
	does(h, ConnectCableCommand.new("o_fibre/lan", "o_router/wan"))
	does(h, ConnectCableCommand.new("o_pc/eth0", "o_router/lan1"))
	does(h, SetInternetCommand.new("o_router", "fixed", "203.0.113.72", "255.255.255.0", "203.0.113.1"))
	does(h, SetDhcpCommand.new("o_router", true, "192.168.1.100", "192.168.1.150"))


func test_two_addresses_in_the_letter_and_on_the_drawing() -> void:
	var h: GameHost = _late()
	var isp: Dictionary = OutWork.read_file("res://data/isp.json")
	var letter: String = "\n".join(PackedStringArray(SiteMail.letter(h.get_state(), isp, "isp_office")["lines"]))
	check(letter.contains("203.0.113.72") and letter.contains("203.0.113.74"), "both stand there")
	check(not letter.contains("This address belongs") and not letter.contains("one fixed public address. It"), "and nothing speaks of one: " + letter)
	_wire(h)
	equal(_drawn(h, "203.0.113.74"), false, "not on the drawing before the router has it")
	does(h, SetExtraAddressCommand.new("o_router", "203.0.113.74"))
	check(_drawn(h, "203.0.113.74") and _drawn(h, "203.0.113.72") and _drawn(h, "192.168.1.1"), "all three on the drawing")


func _drawn(h: GameHost, address: String) -> bool:
	var sheet: Object = (load("res://ui/sheets/sketch_sheet.gd") as GDScript).new()
	sheet.call("lay_out", "office", h.get_state())
	var found: bool = (sheet.call("words_on_it") as Array).any(func(word: Dictionary) -> bool: return str(word["text"]).ends_with(" " + address))
	sheet.free()
	return found


## The card never promises that nothing happens until the month is over.
func test_nobody_waits_for_a_month() -> void:
	var h: GameHost = _late(false)
	_wire(h)
	_online_again(h)
	for i: int in 14:
		var state: Dictionary = h.get_state()
		var step: String = Guide.step(state)
		if GuideSites.owns(step):
			var said: String = " ".join(["say", "ask", "task", "where"].map(func(key: String) -> String: return SiteLines.step(state, {}, step, key)))
			check(not said.contains("Wait for the 25th") and not said.contains("{"), step + ": " + said)
			if step == "wait_window":
				var day: int = int(firm(h)["office"]["sign_mail_day"])
				var home: Dictionary = firm(h)["rest"]
				equal([home["day"], home["known"]], [day, false], "straight to the evening she writes, and nobody says that it is known")
				check(not said.contains(str(GameDate.of(day)["text"])) and not said.contains(GameDate.short_text(day)), "he cannot know the day Gittan writes: " + said)
			if step == "wait_month":
				check(said.contains("may") and said.contains("month's page in the cash book on"), step + ": " + said)
				check(str(firm(h)["clinic"]["meter"]) != "coming" or said.contains("meter at the clinic on"), "the meter we know of is named: " + said)
		if str(firm(h)["office"]["page"]) != "":
			does(h, GoCommand.new("garage")) if place_of(h) != "garage" else null
			does(h, ReadPageCommand.new())
		end_day(h)


## Why somebody wants the rule stands on the card, before what to type.
func test_the_rule_has_a_reason() -> void:
	var h: GameHost = _late(false)
	_wire(h)
	_online_again(h)
	while not GuideSites._has_mail(h.get_state(), "gittan_sign"):
		end_day(h)
	if place_of(h) != "office":
		does(h, GoCommand.new("office"))
	equal(Guide.step(h.get_state()), "office_server", "what there is to do")
	for step: String in ["office_server", "office_server_here"]:
		check(SiteLines.step(h.get_state(), {}, step, "where").contains("only answers inside the garage"), step + ": " + SiteLines.step(h.get_state(), {}, step, "where"))
		var why: String = "look after the server" if step == "office_server_here" else "With a rule in the router, it can"
		check(SiteLines.step(h.get_state(), {}, step, "say").contains(why), step + ": " + SiteLines.step(h.get_state(), {}, step, "say"))


## Open to the whole world works and is allowed. He says what it means when he types it in.
func test_open_to_everybody() -> void:
	for from: String in ["any", "203.0.113.72"]:
		var h: GameHost = _late(false)
		_wire(h)
		_online_again(h)
		end_day(h)
		if place_of(h) != "office":
			does(h, GoCommand.new("office"))
		var reply: Dictionary = does(h, DictateRuleCommand.new({"action": "allow", "proto": "tcp", "port": 443, "from": from, "to_ip": str(device(h, "server")["ports"]["eth0"]["ip"]), "to_port": 0, "outside": 1}, -1))
		var said: String = SiteLines.read_back(h.get_state(), reply)
		equal(said.contains("everybody else too") and said.contains("203.0.113.72 as the source"), from == "any", said)
		equal(said.contains("Try it now."), from != "any", "a warning or an invitation, never both: " + said)
		if from == "any":
			reply = does(h, DictateRuleCommand.new({"action": "block", "proto": "udp", "port": 53, "from": "any", "to_ip": "", "to_port": 0, "outside": 1}, -1))
			said = SiteLines.read_back(h.get_state(), reply)
			check(not said.contains("everybody else too"), "nothing about it after another rule: " + said)


## What he says about the room he says in the room.
func test_said_in_the_room() -> void:
	var h: GameHost = _late(false)
	check(not _due(h).has("room_dark"), "the lamp is on")
	does(h, SetLightCommand.new(false))
	check(_due(h).has("room_dark"), "it is dark, and he stands in it")
	_wire(h)
	check(_due(h).has("desk_sink"), "a word about the corner by the sink")
	does(h, GoCommand.new("garage"))
	equal(_due(h).filter(func(id: String) -> bool: return id.begins_with("desk_") or id in ["room_dark", "hood_left_on"]), [], "not in the garage")


func test_the_hood_he_sees() -> void:
	var h: GameHost = _late(false)
	does(h, PlugHoodCommand.new(true))
	check(not _due(h).has("hood_left_on"), "it was plugged in this moment")
	for i: int in 4:
		if int(firm(h)["office"]["hood"]["hours"]) < 1:
			does(h, GoCommand.new("garage"))
			does(h, GoCommand.new("office"))
	equal(SiteTalk.where_is_jocke(h.get_state()), "office", "he is still there, for nothing is wired")
	check(_due(h).has("hood_left_on"), "it blew while we were away: %d h" % int(firm(h)["office"]["hood"]["hours"]))
	does(h, NoteSeenCommand.new("remark_hood_left_on"))
	check(not _due(h).has("hood_left_on"), "once")
	end_day(h)
	check(not bool(firm(h)["office"]["hood"]["on"]), "and he pulls the plug when he goes home")


func _due(h: GameHost) -> Array[String]:
	return SiteLines.remarks(h.get_state())


## What there is a date for stands in the calendar.
func test_the_calendar_knows_the_office() -> void:
	var h: GameHost = _late()
	var line: Dictionary = firm(h)["lines"]["office"]
	equal(_notes(h, int(line["day"])), PackedStringArray(["router comes", "internet, our office"]) if _notes(h, int(line["day"])).size() > 1 else PackedStringArray(["internet, our office"]), "the day the line comes")
	check(_notes(h, int(firm(h)["clinic"]["visit_day"])).has("to the clinic"), "the visit that was agreed")
	var paid: Dictionary = (firm(h)["clinic"]["invoices"] as Array)[0]
	check(_notes(h, int(paid["paid_day"])).has("clinic pays"), "and the money")


func _notes(h: GameHost, day: int) -> PackedStringArray:
	return Calendar.notes_of(firm(h)).get(day, PackedStringArray())


## The list of controls has every key there is, and Tab only where it does something.
func test_the_list_of_controls() -> void:
	var menu: Object = (load("res://ui/pause_menu.gd") as GDScript).new()
	for on: bool in [false, true]:
		menu.call("set_has_drawing", on)
		var row: Array = (menu.get("_drawing_row") as Array)
		equal(row.map(func(part: Control) -> bool: return part.visible), [on, on], "Tab")
	menu.free()


## On the tag where a ping stopped the place is named once.
func test_the_place_is_named_once() -> void:
	var state: Dictionary = _late(false).get_state()
	for id: String in state["devices"]:
		var site: String = str(state["devices"][id].get("site", ""))
		if site in ["office", "clinic", "mill"]:
			var said: String = SiteLines.stopped_in(site, id, str(state["devices"][id]["name"])).to_lower()
			for word: String in ["our office", "clinic", "sawmill"]:
				check(said.count(word) <= 1, said)
	equal(SiteLines.stopped_in("office", "o_fibre", "Fibre box at our office"), "It stopped at our office, at the fibre box.", "short")


## What there is a date for is named with its date, and nothing is promised about the days between.
func test_the_dates_we_have() -> void:
	var state: Dictionary = offered().get_state()
	equal(str(state["firm"]["clinic"]["meter"]), "coming", "the meter is on its way")
	for key: String in ["say", "ask", "where"]:
		var said: String = SiteLines.step(state, {}, "wait_month", key)
		check(said.contains("the new electricity meter at the clinic on Monday 12 May and the month's page in the cash book on Sunday 25 May"), key + ": " + said)
		check(said.contains("they'll write") or said.contains("may well write") or said.contains("may write"), key + ": " + said)
	state["firm"]["clinic"]["meter"] = "ok"
	check(not SiteLines.step(state, {}, "wait_month", "where").contains("meter"), "it has been")


## In a save from before the two hours were said on the phone, Jocke tells the player so instead of saying that Eva has heard the price.
func test_the_price_she_was_told() -> void:
	var h: GameHost = called()
	does(h, SetDhcpCommand.new("k_air", false))
	does(h, GoCommand.new("garage"))
	end_day(h)
	equal(Guide.step(h.get_state()), "visit_invoice", "the bill")
	var now: String = SiteLines.step(h.get_state(), {}, "visit_invoice", "say")
	check(now.contains("never less than two hours") and now.contains("you told her the price"), now)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	saved["firm"]["clinic"]["said"] = ["come"]  # as an earlier build wrote it
	var old: GameHost = host()
	check(old.load_save(saved), "it loads")
	equal(Guide.step(old.get_state()), "visit_invoice", "the same evening")
	var before: String = SiteLines.step(old.get_state(), {}, "visit_invoice", "say")
	check(before.contains("You told her 450 an hour") and not before.contains("told her the price"), before)
	equal(SiteLines.step(old.get_state(), {}, "visit_invoice", "ask"), SiteLines.step(h.get_state(), {}, "visit_invoice", "ask"), "the rest is the same")


## He sends Zeb out, so he knows the day. That Zeb is going to need help nobody knows.
func test_nobody_knows_that_zeb_will_ring() -> void:
	var words: Dictionary = OutWork.read_file("res://data/site_steps.json")["steps"]["zeb_wait"]
	for key: String in words:
		check(not str(words[key]).contains("Zeb rings") and not str(words[key]).contains("Zeb to ring"), key + ": " + str(words[key]))
	check(str(words["ask"]).contains("When somebody calls"), "nobody knows who, or when: " + str(words["ask"]))
	check(not str(Zeb.file()["calendar"]["rings"]).contains("rings"), "nor the calendar")


## The page on the phone is about the garage's router, whichever router the player looked at last.
func test_the_rules_on_the_phone_are_the_garages() -> void:
	var firm_now: Dictionary = _late().get_state()["firm"]
	for state: String in ["active", "none"]:
		firm_now["fibre"]["extra"]["state"] = state
		equal(OfficePlay.features_told(firm_now)["second"], state == "active", "the garage's second address: " + state)
