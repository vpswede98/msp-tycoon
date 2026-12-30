extends "res://tests/case_clinic.gd"
## The dentist: the phone, what may be done when, what is asked for first and what it costs, the offer, the
## invoices, the electricity meter and the months after.


# ---------------------------------------------------------------------------
# The phone

func test_shut_and_nothing_is_seen() -> void:
	var h: GameHost = _open(false)
	for day: int in 40:
		if int(firm(h)["day"]) < 130:
			rest(h)
	equal([firm(h)["clinic"]["state"], h.get_state()["place"]["known"]], ["none", ["garage"]], "nobody rings")
	refused(h.submit(AnswerPhoneCommand.new("come")), "NOT_RINGING", "nobody is there")
	equal(bool(OutWork.read_file(OutWork.PATH)["open"]), true, "but it is open in the game")
	OutWork.forced = -1


func test_the_phone() -> void:
	var h: GameHost = _open()
	rest(h)
	equal([firm(h)["day"], firm(h)["clinic"]["state"], Guide.step(h.get_state())], [91, "rang", "phone_eva"], "the first Monday")
	end_day(h)
	equal([firm(h)["day"], firm(h)["clinic"]["state"]], [92, "rang"], "again the day after when nobody answered")
	refused(h.submit(AnswerPhoneCommand.new("price")), "UNKNOWN_LINE", "something else", "line")
	does(h, AnswerPhoneCommand.new("else"))
	equal(h.get_state()["place"]["known"], ["garage"], "not on the map yet")
	check(not bool(h.submit(GoCommand.new("clinic"))["ok"]), "nowhere to go")
	equal(does(h, AnswerPhoneCommand.new("come")).get("ends"), true, "that is the end of it")
	refused(h.submit(AnswerPhoneCommand.new("come")), "NOT_RINGING", "once")
	equal(h.get_state()["place"]["known"], ["garage", "clinic"], "and on the map")


## 1 May is a holiday, and on Friday to Sunday they close early.
func test_only_when_they_are_open_late() -> void:
	var h: GameHost = _open()
	var days: Array[int] = []
	while int(firm(h)["day"]) < 105:
		end_day(h)
		if str(firm(h)["clinic"]["state"]) == "rang":
			days.append(int(firm(h)["day"]))
	equal(days, [91, 92, 93], "Monday to Thursday")


func test_a_save_from_before_goes_on() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_open().to_save())) as Dictionary
	(saved["firm"] as Dictionary).erase("clinic")
	(saved["firm"] as Dictionary).erase("office")
	var h: GameHost = host()
	check(h.load_save(saved), "it loads")
	rest(h)
	equal(firm(h)["clinic"]["state"], "rang", "and the phone rings")
	for broken: Array in [["clinic", "state", "asleep"], ["clinic", "cut", "many"], ["office", "page", 4], ["office", "state", "rented"], ["clinic", "mails", [{"id": 3}]]]:
		var bad: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
		bad["firm"][broken[0]][broken[1]] = broken[2]
		check(not host().load_save(bad), "not with %s in %s" % [broken[2], broken[1]])


# ---------------------------------------------------------------------------
# Looking and mending

func test_the_door() -> void:
	var h: GameHost = called()
	equal(Guide.step(h.get_state()), "look_rec", "the reception first")
	refused(h.submit(LookCommand.new("k_treat")), "DOOR_SHUT", "nor looked at")
	refused(h.submit(SetPcAddressCommand.new("k_treat", "192.168.1.40", "255.255.255.0")), "DOOR_SHUT", "she has a patient")
	equal(does(h, LookCommand.new("k_rec"))["ip"], "192.168.0.100", "what it says")
	equal(Guide.step(h.get_state()), "look_treat_shut", "wait for the door")
	does(h, TalkCommand.new("birgitta"))
	equal(Guide.step(h.get_state()), "look_treat", "it is open")
	does(h, LookCommand.new("k_treat"))
	equal(Guide.step(h.get_state()), "find_air", "then the box")
	does(h, LookCommand.new("k_air"))
	equal(Guide.step(h.get_state()), "mend", "then it is up to the player")
	refused(h.submit(LookCommand.new("pc1")), "NOT_THERE", "not here")


func test_what_she_says_when_it_does_not_work() -> void:
	var h: GameHost = called()
	var no: Dictionary = h.submit(ShowWorkCommand.new("mended"))
	refused(no, "NOT_WORKING", "not yet", "job")
	equal([no["things"], no["connect"]["code"] != "OK"], [["journal", "rec_out", "card_out"], true], "what, and the way")
	refused(h.submit(ShowWorkCommand.new("apart")), "NOT_NOW", "nobody asked for that")
	refused(h.submit(ShowWorkCommand.new("lunch")), "UNKNOWN_JOB", "or that", "job")


## Whoever goes home without a word: they find out in the morning, if it works.
func test_home_without_a_word() -> void:
	var h: GameHost = called()
	does(h, SetDhcpCommand.new("k_air", false))
	does(h, GoCommand.new("garage"))
	equal(Guide.step(h.get_state()), "go_clinic_again", "she does not know yet")
	end_day(h)
	equal([firm(h)["clinic"]["state"], Guide.step(h.get_state())], ["mended", "visit_invoice"], "and then she does")
	equal(firm(h)["clinic"]["mails"][-1]["id"], "eva_quiet", "Zeb said nothing")
	h = called()
	does(h, GoCommand.new("garage"))
	end_day(h)
	equal([firm(h)["clinic"]["state"], Guide.step(h.get_state())], ["seen", "go_clinic_again"], "nothing works by itself")
	while Guide.step(h.get_state()) == "go_clinic_again":
		end_day(h)
	equal([Guide.step(h.get_state()), firm(h)["date"]["text"]], ["wait_clinic_fault", "Thursday 1 May"], "on a holiday they are closed")


# ---------------------------------------------------------------------------
# Asked first or not

func test_a_cut() -> void:
	var h: GameHost = asked("month")
	var reply: Dictionary = unplug(h, "k_router/lan1")
	check((reply["cut"] as Array).has("rec_out") and (reply["cut"] as Array).has("card_out"), "the reception lost the internet: " + str(reply["cut"]))
	var back: Dictionary = cable(h, "k_router/lan1", "k_switch/1")
	check((back.get("back", []) as Array).has("rec_out"), "and it is back")
	var count: int = (firm(h)["clinic"]["cut"] as Array).size()
	check(not unplug(h, "k_router/lan1").has("cut"), "the same thing is only written down once an evening")
	equal((firm(h)["clinic"]["cut"] as Array).size(), count, "no more lines")
	equal(OutWork.price(h._sim.firm, "job"), {"amount": 4500, "cut": 300}, "300, however many")
	equal(OutWork.price(h._sim.firm, "visit"), {"amount": 900, "cut": 0}, "not on the first invoice")


func test_asked_first() -> void:
	var h: GameHost = asked("month")
	does(h, AskPauseCommand.new(true))
	refused(h.submit(AskPauseCommand.new(true)), "ALREADY_SO", "once is enough")
	check(not unplug(h, "k_router/lan1").has("cut"), "she knows")
	var no: Dictionary = h.submit(AskPauseCommand.new(false))
	refused(no, "STILL_OFF", "not back")
	check((no["things"] as Array).has("card_out"), "she names it")
	cable(h, "k_router/lan1", "k_switch/1")
	equal(_can_say(h, "birgitta", "back"), "Everything is back now.", "it was off, and is back")
	equal(does(h, AskPauseCommand.new(false))["topic"], "pause/end_ok", "she tries it")
	equal(firm(h)["clinic"]["cut"], [], "nothing in the book")
	refused(h.submit(AskPauseCommand.new(false)), "ALREADY_SO", "she has her things")


## What a player met: she said that everything was back when nothing had been off.
func test_nothing_was_switched_off() -> void:
	var h: GameHost = asked("month")
	does(h, AskPauseCommand.new(true))
	equal(_can_say(h, "birgitta", "back"), "It can wait. I'm not switching anything off just now.", "nothing to say is back")
	equal(does(h, AskPauseCommand.new(false))["topic"], "pause/end_none", "nor does she")
	equal(firm(h)["clinic"]["notebook"][-1]["key"], "pause_none", "and it stands in her notebook")
	does(h, AskPauseCommand.new(true))
	unplug(h, "k_router/lan1")
	cable(h, "k_router/lan1", "k_switch/1")
	var again := ClinicJob.new()
	check(again.load_save(h._sim.firm.clinic.to_save()) and again.paused_off, "it is in the save")
	does(h, AskPauseCommand.new(false))
	does(h, AskPauseCommand.new(true))
	equal(_can_say(h, "birgitta", "back"), "It can wait. I'm not switching anything off just now.", "the time before does not count")


func _can_say(h: GameHost, who: String, id: String) -> String:
	for choice: Dictionary in PlaceTalk.choices(h.get_state(), who):
		if str(choice["id"]) == id:
			return str(choice["text"])
	return ""


func test_leaving_it_off_is_not_asking() -> void:
	var h: GameHost = asked("month")
	does(h, AskPauseCommand.new(true))
	unplug(h, "k_router/lan1")
	does(h, GoCommand.new("garage"))
	check((firm(h)["clinic"]["cut"] as Array).any(func(entry: Dictionary) -> bool: return str(entry["thing"]) == "card_out"), "she was told a few minutes")
	equal(firm(h)["clinic"]["pause"], false, "and it is over")


func test_a_new_box_counts_as_off() -> void:
	var h: GameHost = asked("month", ["r8"])
	var order: int = int((firm(h)["orders"] as Array)[-1]["id"])
	var reply: Dictionary = does(h, SwapDeviceCommand.new(order))
	check((reply.get("cut", []) as Array).has("card_out") and not (reply["cut"] as Array).has("pictures"), "what went through the router: " + str(reply.get("cut", [])))


## What only the waiting room loses costs nothing.
func test_the_waiting_room_is_only_mentioned() -> void:
	var h: GameHost = asked("month")
	equal(unplug(h, "k_air/lan1").get("cut", []), ["guest_out"], "she says so")
	equal(OutWork.price(h._sim.firm, "job")["cut"], 0, "and Eva pays all of it")


# ---------------------------------------------------------------------------
# The offer and the invoices

func test_the_offer() -> void:
	var h: GameHost = called()
	does(h, GoCommand.new("garage"))
	refused(h.submit(SendOfferCommand.new("month", [])), "NOT_ASKED", "nobody asked")
	h = asked()
	refused(h.submit(SendOfferCommand.new("", [])), "NO_CONTRACT", "no answer", "contract")
	refused(h.submit(SendOfferCommand.new("month", ["r8", "r8"])), "NO_CHOICE", "not in the offer", "brings")
	refused(h.submit(SendOfferCommand.new("month", ["t140"])), "NO_CHOICE", "nor that", "brings")
	refused(h.submit(NetCommand.from_dict({"type": "send_offer", "contract": "month", "brings": [["r8"]]})), "NO_CHOICE", "nor lists in lists", "brings")
	var money: int = int(firm(h)["money"])
	does(h, SendOfferCommand.new("visit", ["r8", "s24v"]))
	equal([int(firm(h)["money"]) - int(firm(h)["loan"]) - money, firm(h)["clinic"]["state"]], [-2790, "agreed"], "paid, and agreed the same evening")
	refused(h.submit(SendOfferCommand.new("month", [])), "ALREADY_SENT", "once")
	h = asked()
	Sites.bring_old_router(h._sim, "clinic")
	refused(h.submit(SendOfferCommand.new("month", ["r5_attic"])), "IN_USE", "it is somewhere else", "brings")


func test_something_more_is_ordered() -> void:
	var h: GameHost = asked()
	refused(h.submit(OrderItemCommand.new("r8", "clinic")), "NOT_OURS", "nothing is agreed", "site")
	does(h, SendOfferCommand.new("month", []))
	refused(h.submit(OrderItemCommand.new("shelf", "clinic")), "NO_USE", "a shelf", "item")
	does(h, OrderItemCommand.new("r8", "clinic"))
	refused(h.submit(OrderItemCommand.new("r8", "clinic")), "ALREADY_OWNED", "two of them", "item")
	equal(types(rest(h)).has("clinic_boxes"), true, "it comes there")
	check(Guide.step(h.get_state()) != "box_here", "and not here")
	refused(h.submit(SwapDeviceCommand.new(int((firm(h)["orders"] as Array)[-1]["id"]))), "NOT_THERE", "from here")


func test_the_invoices() -> void:
	var h: GameHost = called()
	does(h, SetDhcpCommand.new("k_air", false))
	refused(h.submit(InvoiceClinicCommand.new("visit")), "NOT_THERE", "at the desk")
	does(h, GoCommand.new("garage"))
	refused(h.submit(InvoiceClinicCommand.new("visit")), "NOT_DONE", "not shown", "kind")
	does(h, GoCommand.new("clinic"))
	does(h, ShowWorkCommand.new("mended"))
	does(h, GoCommand.new("garage"))
	refused(h.submit(InvoiceClinicCommand.new("visit")), "TOMORROW", "tomorrow", "kind")
	rest(h)
	refused(h.submit(InvoiceClinicCommand.new("lunch")), "UNKNOWN_KIND", "for what", "kind")
	equal(does(h, InvoiceClinicCommand.new("visit"))["amount"], 900, "two hours")
	refused(h.submit(InvoiceClinicCommand.new("visit")), "ALREADY_SENT", "once")
	refused(h.submit(InvoiceClinicCommand.new("job")), "NOT_DONE", "not the other", "kind")
	refused(h.submit(ReplyMailCommand.new("eva_paid", "garage")), "NO_MAIL", "she has not written that", "mail_id")
	refused(h.submit(ReplyMailCommand.new("eva_quiet", "thanks")), "UNKNOWN_LINE", "one of the answers", "choice")


# ---------------------------------------------------------------------------
# The meter

## Saved, everything comes back. Not saved, it is as the wireless box was before.
func test_the_meter() -> void:
	for saved: bool in [true, false]:
		var h: GameHost = _apart("month", saved)
		does(h, InvoiceClinicCommand.new("visit"))
		does(h, InvoiceClinicCommand.new("job"))
		var day: int = int(firm(h)["clinic"]["meter_day"])
		check(GameDate.weekday_of(day) < 4 and day >= int(firm(h)["day"]) + 9, "an evening they are open")
		while int(firm(h)["day"]) < day:
			end_day(h)
		equal(firm(h)["clinic"]["meter"], "ok" if saved else "off", "saved" if saved else "not saved")
		equal(firm(h)["clinic"]["mails"][-1]["id"], "birgitta_meter_ok" if saved else "birgitta_meter_all", "what she writes")
		if saved:
			continue
		does(h, GoCommand.new("clinic"))
		equal(Guide.step(h.get_state()), "meter_there", "there")
		refused(h.submit(ShowWorkCommand.new("mended")), "NOT_WORKING", "not yet", "job")
		does(h, SetInternetCommand.new("k_air", "fixed", "203.0.113.71", "255.255.255.0", "203.0.113.1"))
		equal(Guide.step(h.get_state()), "clinic_back", "tell her")
		equal(does(h, ShowWorkCommand.new("mended"))["topic"], "evening_6/mended", "she says so")
		equal(OutWork.due_invoices(h._sim.firm.clinic), [] as Array[String], "for nothing")


# ---------------------------------------------------------------------------
# The months after

## Both ways of paying for a year, with the room and without. The player always goes on.
func test_a_year() -> void:
	for contract: String in ["month", "visit"]:
		for rents: bool in [true, false]:
			var h: GameHost = _apart(contract)
			does(h, InvoiceClinicCommand.new("visit"))
			does(h, InvoiceClinicCommand.new("job"))
			while str(firm(h)["clinic"]["state"]) != "paid":
				end_day(h)
			does(h, ReplyMailCommand.new("eva_paid", "looking"))
			if rents:
				does(h, GoCommand.new("office"))
				does(h, RentCommand.new())
				does(h, GoCommand.new("garage"))
				does(h, OrderFibreCommand.new("foretag", "office"))
			var asked_again: bool = false
			while int(firm(h)["day"]) < 91 + 365:
				var reply: Dictionary = end_day(h)
				check(bool(reply["ok"]), "a day")
				for mail: Dictionary in firm(h)["clinic"]["mails"]:
					if str(mail["id"]) == "eva_ask_again" and str(mail["reply"]) == "":
						asked_again = true
						refused(h.submit(ReplyMailCommand.new("eva_ask_again", "never")), "UNKNOWN_LINE", "a choice", "choice")
						does(h, ReplyMailCommand.new("eva_ask_again", "month"))
			equal(asked_again, contract == "visit", "only who pays by the visit")
			var texts: Array = (firm(h)["book"] as Array).map(func(line: Dictionary) -> String: return str(line["text"]))
			var paid: int = 0
			for month: Dictionary in firm(h)["months"]:
				for line: Dictionary in month["lines"]:
					if str(line["text"]).begins_with("Gittan Lindqvist, rent") and int(line["amount"]) == -1600:
						paid += 1
			equal(paid, 11 if rents else 0, "%s, %s: the rent from the second month" % [contract, rents])
			equal(texts.any(func(text: String) -> bool: return text.begins_with("Kvarnbackens Tandvård, ")), true, "the clinic pays every month")
			reloaded(h)


# ---------------------------------------------------------------------------
# People who lie

func test_nobody_else_and_nowhere_else() -> void:
	var h: GameHost = asked()
	for type: String in ["answer_phone", "look", "talk", "ask_pause", "ask_guest", "show_work", "send_offer", "reply_mail", "invoice_clinic", "rent", "set_desk", "set_sign", "unplace_device", "read_page", "dictate_rule"]:
		var command: NetCommand = NetCommand.from_dict((load(NetCommand.TYPES[type]).new() as NetCommand).to_dict())
		check(command != null, type + " travels")
		var before: String = JSON.stringify(h.to_save())
		equal(h.submit(command, 2)["code"], "NOT_YOURS", type + " from somebody else")
		var reply: Dictionary = h.submit(command)
		check(not bool(reply["ok"]), type + " with nothing in it, from the garage")
		check(str(reply["text"]).contains(" ") and not str(reply["text"]).contains("{"), type + " says why: " + str(reply["text"]))
		equal(JSON.stringify(h.to_save()), before, type + " changes nothing")
	OutWork.forced = -1


func test_a_box_is_taken_out_again() -> void:
	var h: GameHost = asked("month", ["r5_attic"])
	var order: int = int((firm(h)["orders"] as Array)[-1]["id"])
	refused(h.submit(UnplaceDeviceCommand.new(order)), "NOT_PLACED", "it is in its box")
	does(h, PlaceDeviceCommand.new(order))
	unplug(h, "k_panel/c4")
	does(h, ConnectCableCommand.new("k_r5/lan1", "k_panel/c4"))
	refused(h.submit(UnplaceDeviceCommand.new(order)), "HAS_CABLE", "with a cable in it")
	unplug(h, "k_r5/lan1")
	does(h, UnplaceDeviceCommand.new(order))
	equal([device(h, "k_r5")["present"], Guide.step(h.get_state()).begins_with("keep_apart")], [false, true], "in its box again")
	reloaded(h)
	does(h, PlaceDeviceCommand.new(order))
	h = asked("month", ["r8"])
	order = int((firm(h)["orders"] as Array)[-1]["id"])
	does(h, SwapDeviceCommand.new(order))
	refused(h.submit(UnplaceDeviceCommand.new(order)), "TOOK_A_PLACE", "the old one is gone")


# ---------------------------------------------------------------------------
# Forty tangles

## Things done at random. Whatever comes of it, everything that is said has words and leads on.
func test_forty_tangles() -> void:
	for number: int in 40:
		var h: GameHost = asked("month", [[], ["r5_attic"], ["r8"], ["r8", "s24v"]][number % 4])
		var random := RandomNumberGenerator.new()
		random.seed = 900 + number
		for order: Dictionary in GuideSites._orders(h.get_state(), "clinic", "arrived"):
			does(h, PlaceDeviceCommand.new(int(order["id"])) if str(order["item"]) == "r5_attic" else SwapDeviceCommand.new(int(order["id"])))
		for turn: int in 14:
			h.submit(_anything(h, random))
			_all_has_words(h, "tangle %d, turn %d" % [number, turn])
		reloaded(h)
		# And then it is put right, from wherever it was.
		for cable_now: Dictionary in h.get_state()["cables"]:
			if str(cable_now["a"]).begins_with("k_air/") or str(cable_now["b"]).begins_with("k_air/"):
				if not str(cable_now["a"]).contains("/air"):
					h.submit(DisconnectCableCommand.new(int(cable_now["id"])))
		if not bool(firm(h)["clinic"]["mended"]):
			check(not Guide.is_idle(Guide.step(h.get_state())), "there is something to do")
	OutWork.forced = -1


func _anything(h: GameHost, random: RandomNumberGenerator) -> NetCommand:
	var state: Dictionary = h.get_state()
	var ports: Array[String] = []
	for id: String in state["devices"]:
		if str(state["devices"][id].get("site", "")) == "clinic" and bool(state["devices"][id].get("present", true)):
			for port: String in state["devices"][id]["ports"]:
				ports.append(id + "/" + port)
	var routers: Array = ["k_air", "k_router", "k_r5"]
	var box: String = routers[random.randi() % 3]
	match random.randi() % 8:
		0, 1, 2:
			return ConnectCableCommand.new(ports[random.randi() % ports.size()], ports[random.randi() % ports.size()])
		3:
			var cables: Array = state["cables"]
			return DisconnectCableCommand.new(int(cables[random.randi() % cables.size()]["id"]))
		4:
			return SetDhcpCommand.new(box, random.randi() % 2 == 0, "", "")
		5:
			return SetInternetCommand.new(box, "auto")
		6:
			return SetRouterLanCommand.new(box, "192.168.%d.1" % (random.randi() % 3), "255.255.255.0")
	return SetPcAutoCommand.new("k_rec") if random.randi() % 2 == 0 else SetPcAddressCommand.new("k_rec", "192.168.%d.30" % (random.randi() % 3), "255.255.255.0", "192.168.1.1")


func _all_has_words(h: GameHost, label: String) -> void:
	var state: Dictionary = h.get_state()
	var isp: Dictionary = Firm._read_json("res://data/isp.json")
	var step: String = Guide.step(state)
	check(step.begins_with("keep_apart") or step == "show_apart", label + ": " + step)
	equal(step == "show_apart", bool(state["firm"]["clinic"]["apart"]), label + ": finished when it is")
	for key: String in ["say", "ask", "task", "where"]:
		var text: String = SiteLines.step(state, isp, step, key)
		check(text != "" and not text.contains("{") and not text.contains("  "), "%s: %s %s: %s" % [label, step, key, text])
	var own: String = SiteLines.step(state, isp, GuideSites.his_way(state), "say")
	check(not own.contains("{"), label + ": his own way: " + own)
	for id: String in SiteLines.remarks(state):
		check(not SiteLines.remark(state, isp, id).contains("{"), label + ": " + id)
	for who: String in SiteTalk.present(state):
		for line: String in PlaceTalk.lines(state, who, SiteTalk.topic(state, who)):
			check(line != "" and not line.contains("{") and line != "<null>", "%s: %s: %s" % [label, who, line])
	var said: Array = does(h, AskGuestCommand.new())["said"]
	check(not said.is_empty() and said.all(func(line: String) -> bool: return line != "" and line != "<null>" and not line.contains("{")), label + ": Zeb " + str(said))
	var copy: GameHost = GameHost.new(1)
	copy.load_save(h.to_save())
	var shown: Dictionary = copy.submit(ShowWorkCommand.new("apart"))
	equal(bool(shown["ok"]), step == "show_apart", label + ": she agrees")
	if not bool(shown["ok"]):
		refused(shown, "NOT_WORKING", label, "job")


## The night took the settings and no cable. The box can be set right in two ways, on its own pages.
func test_only_the_settings_are_lost() -> void:
	var h: GameHost = called()
	equal([device(h, "k_air")["ports"]["wan"]["link"], device(h, "k_air")["wan"]["mode"]], [true, "none"], "its cable is in, and nothing is set")
	var from: Dictionary = h.to_save()
	does(h, SetDhcpCommand.new("k_air", false))
	equal(firm(h)["clinic"]["mended"], true, "it stops handing out addresses, and everything works")
	h.load_save(from)
	does(h, SetInternetCommand.new("k_air", "auto"))
	var clinic: Dictionary = firm(h)["clinic"]
	equal([OutWork.is_ok(clinic, "rec_out"), OutWork.is_ok(clinic, "card_out"), OutWork.is_ok(clinic, "guest_out"), OutWork.is_ok(clinic, "journal")], [true, true, true, false], "set up again it leads out, but the reception is behind it")
	check(SiteLines.step(h.get_state(), {}, "mend_left", "ask").begins_with("There are two ways"), "and he says so")
	does(h, SetDhcpCommand.new("k_air", false))
	equal(firm(h)["clinic"]["mended"], true, "then the right one hands them out")
	# A wrong address by hand. Once a ping has shown where it stops, nobody asks for it again.
	does(h, SetPcAddressCommand.new("k_rec", "192.168.9.9", "255.255.255.0", "192.168.9.1", "198.51.100.53"))
	equal(Guide.step(h.get_state()), "mend_left", "it is off again")
	check(not SiteLines.step(h.get_state(), {}, "mend_left", "say").contains("{"), "asked")
	ping(h, "k_rec", "198.51.100.10")
	var known: String = str(firm(h)["known"]["title"])
	for key: String in ["say", "where"]:
		check(known != "" and SiteLines.step(h.get_state(), {}, "mend_left", key).contains(known), "found out: " + SiteLines.step(h.get_state(), {}, "mend_left", key))
	does(h, SetPcAddressCommand.new("k_rec", "192.168.1.77", "255.255.255.0", "192.168.1.1", "198.51.100.53"))
	equal(firm(h)["known"], {}, "it does not stop there any more, so nothing is known to be wrong")


## Any way that works is a way. Two routers in a row, and an opening in the inner one.
func test_records_through_an_opening() -> void:
	for outside_port: int in [8400, 18400, 0]:
		var h: GameHost = called()
		does(h, SetInternetCommand.new("k_air", "auto"))
		equal([firm(h)["clinic"]["mended"], OutWork.is_ok(firm(h)["clinic"], "journal")], [false, false], "the records are behind the wireless box")
		var rec: String = str(device(h, "k_rec")["ports"]["eth0"]["ip"])
		does(h, AddRuleCommand.new("k_air", rule(outside_port, "192.168.0.77")))
		equal(firm(h)["clinic"]["mended"], false, "an opening to somebody else is none")
		var wrong: int = int(device(h, "k_air")["rules"][0]["id"])
		does(h, ChangeRuleCommand.new("k_air", wrong, rule(outside_port, rec, {"to_port": 8400 if outside_port > 0 else 0})))
		equal(firm(h)["clinic"]["mended"], true, "port %d outside: the treatment room gets in" % outside_port)
		var way: Dictionary = SiteCheck.trace(h._sim, "clinic", "journal")
		equal([way["code"], way["forward"][-1]["device"]], ["OK", "k_rec"], "all the way to the reception")
		reloaded(h)


func test_an_opening_that_does_not_help_is_shown() -> void:
	var h: GameHost = called()
	does(h, SetInternetCommand.new("k_air", "auto"))
	does(h, AddRuleCommand.new("k_air", rule(80, str(device(h, "k_rec")["ports"]["eth0"]["ip"]))))
	equal(firm(h)["clinic"]["mended"], false, "nothing listens on 80")
	equal(SiteCheck.trace(h._sim, "clinic", "journal")["fail_device"], "k_rec", "Why shows that it got there and no further")


## Ways nobody would choose, and which work on real equipment.
func test_odd_ways_that_work() -> void:
	# The treatment room's computer moved to the wireless box's side, with the X-ray computer left where it is.
	var h: GameHost = called()
	does(h, SetInternetCommand.new("k_air", "auto"))
	unplug(h, "k_panel/c1")
	unplug(h, "k_air/lan1")
	cable(h, "k_panel/c1", "k_panel/c5")
	cable(h, "k_panel/r5", "k_air/lan2")
	cable(h, "k_air/lan1", "k_desk/5")
	unplug(h, "k_desk/1")
	equal(_off_now(h), [], "both behind the wireless box: they share its network, and go out through it to the pictures")
	# A router of our own is not needed for an opening in two steps: the clinic's own can have the opening.
	h = called()
	unplug(h, "k_desk/1")
	does(h, SetInternetCommand.new("k_air", "fixed", "192.168.1.50", "255.255.255.0", "192.168.1.1"))
	does(h, AddRuleCommand.new("k_air", rule(8400, str(device(h, "k_rec")["ports"]["eth0"]["ip"]))))
	equal(_off_now(h), [], "the reception with the wireless box as its only way out, and an address typed in on it")
	# Only the reception's own address typed in, and the box left as it was.
	h = called()
	for id: String in ["k_rec"]:
		does(h, SetPcAddressCommand.new(id, "192.168.1.60", "255.255.255.0", "192.168.1.1", "198.51.100.53"))
	does(h, SetCardMachineCommand.new(false, "192.168.1.61", "255.255.255.0", "192.168.1.1"))
	equal(_off_now(h), [], "addresses by hand")


## What the clinic itself cannot do now.
func _off_now(h: GameHost) -> Array:
	return GuideSites._broken(firm(h)["clinic"])


## A cable is out at the clinic. Nobody has to ping for that: he says which, and where it belongs.
func test_loose_cables_are_named() -> void:
	for one: Array in [["k_card/eth0", "the card machine"], ["k_rec/eth0", "the reception computer"], ["k_router/wan", "INTERNET"], ["k_router/lan1", "the big switch"], ["k_desk/1", "the small switch"]]:
		var h: GameHost = called()
		does(h, SetDhcpCommand.new("k_air", false))
		equal(firm(h)["clinic"]["mended"], true, "all is well")
		var before: String = str(device(h, (one[0] as String).get_slice("/", 0))["ports"][(one[0] as String).get_slice("/", 1)]["peer"])
		does(h, DisconnectCableCommand.new(cable_in(h, one[0])))
		equal(Guide.step(h.get_state()), "mend_left", str(one[0]))
		for key: String in ["say", "where"]:
			var line: String = SiteLines.step(h.get_state(), {}, "mend_left", key)
			check(line.contains(one[1]) and not line.contains("{"), "%s: %s" % [one[0], line])
		does(h, ConnectCableCommand.new(one[0], before))
		equal([firm(h)["clinic"]["mended"], firm(h)["known"]], [true, {}], "back in")


## Zeb only says that the internet is gone when he sits there. In the autumn he works for us, and Birgitta says it herself.
func test_zeb_is_only_quoted_when_he_sits_there() -> void:
	var state: Dictionary = asked("month").get_state().duplicate(true)
	(state["firm"] as Dictionary).erase("care")
	check(SiteTalk.present(state).has("zeb"), "he waits for his turn")
	equal(PlaceTalk.cut_line(state, {"cut": ["guest_out"]}), SiteTalk.words("birgitta/cut/guest_out"), "he has told her")
	check(SiteTalk.not_yet(["guest_out"], true).contains("Zeb"), "and he says that it is still gone")
	state["firm"]["care"] = {}
	check(not SiteTalk.present(state).has("zeb"), "in the autumn he is not there")
	var line: String = PlaceTalk.cut_line(state, {"cut": ["guest_out"]})
	check(line.contains("waiting room") and not line.contains("Zeb"), line)
	line = SiteTalk.not_yet(["guest_out"], false)
	check(line.contains("waiting room") and not line.contains("Zeb"), line)
	equal(PlaceTalk.cut_line(state, {"cut": ["card_out"]}), SiteTalk.words("birgitta/cut/card_out"), "the rest is as it was")
