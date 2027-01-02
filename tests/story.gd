extends "res://tests/case_firm.gd"
## A player who follows the guide through the whole chapter, on the host, and everything the
## game shows on the way. The texts come from the same functions as in the game.
## tests/story_transcript.gd prints it and tests/test_story.gd judges it.

const DAY_CARD := "res://game/garage/day_card.gd"
const TRIES_AT_A_STEP := 12
const SpringPlayer := preload("res://tests/spring_player.gd")

var h: GameHost
var lines: PackedStringArray = PackedStringArray()
## One for each evening: {"day", "days", "step", "idle"}.
var evenings: Array[Dictionary] = []
## What is wrong with what was shown, for the reader and the test.
var problems: PackedStringArray = PackedStringArray()
var plan: String = "foretag"

var _friend: Dictionary = Firm._read_json("res://data/friend.json")
var _letters: Dictionary = Firm._read_json("res://data/letters.json")
var _night: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/night_words.json")) as Dictionary
var _papers: Dictionary = Firm._read_json("res://data/papers.json")
var _isp: Dictionary = Firm._read_json("res://data/isp.json")
var _shop: Dictionary = Firm._read_json("res://data/shop.json")
var _days: Dictionary = Firm._read_json("res://data/days.json")
var _stop_words: Dictionary = Firm._read_json("res://data/stop.json")
var _micke: Dictionary = Firm._read_json("res://data/micke.json")
var _shown: Dictionary = {}  # what has been shown already, so that it is written once
var _tries: Dictionary = {}
var _reached: int = 0
var _now: Dictionary = {}
var _told: bool = true
var _noted: String = "copy"


## Play until the chapter is closed and put away. `told` is whether customers hear about stops.
## Where a save is left at every new step, for tests that start in the middle. "" for nowhere.
var save_to: String = ""


func play(garage: GameHost, told: bool = true, note: String = "copy") -> void:
	h = garage
	_told = told
	_noted = note
	_begin({})
	while evenings.size() < 80:
		var step: String = _settle()
		if step == "keep_on" and str(firm(h)["night"]["state"]) != "none":
			_seen("mail_micke_night")
			_write("\n=== THE CHAPTER IS CLOSED. %d evenings, %d of them began idle." % [evenings.size(), idle_evenings().size()])
			return
		if Guide.waits_for_stamp(h.get_state()):
			_write("  STAMP  PAID, on the copy of invoice 1")
			_seen(Guide.STAMPED)
			_show(step)
		if Guide.is_idle(step) or step == "box_here":
			var last: int = int(firm(h)["day"])
			var said: Dictionary = firm(h)["rest"]
			_write("  BUTTON  Go home until %s" % (said["text"] if bool(said["known"]) else "something happens  (%s)" % said["text"]))
			var reply: Dictionary = does(h, EndDayCommand.new())
			if int(firm(h)["day"]) != int(said["day"]) and not _is_surprise(reply):
				_problem("the calendar said day %d and it was day %d" % [said["day"], firm(h)["day"]])
			reply["days"] = int(firm(h)["day"]) - last
			_begin(reply)
			continue
		var tries_left: int = TRIES_AT_A_STEP
		var before: Dictionary = h.to_save()
		if save_to != "":
			SaveFile.write(before, save_to.path_join("%03d_%s.json" % [int(firm(h)["day"]), step]))
		_act(step)
		while _step() == step and h.to_save() != before and tries_left > 0:
			before = h.to_save()
			tries_left -= 1
			_show(step)
			_act(step)
		if _step() == step:
			_problem("stuck at " + step)
			return
	_problem("the chapter does not end")


func idle_evenings() -> Array[Dictionary]:
	return evenings.filter(func(evening: Dictionary) -> bool: return bool(evening["idle"]))


func _is_surprise(reply: Dictionary) -> bool:
	return types(reply).any(func(type: String) -> bool: return type in ["trouble", "minded"])


# ---------------------------------------------------------------------------
# What is shown

func _write(text: String) -> void:
	lines.append(text)
	if text.contains("{") or text.contains("}"):
		_problem("not filled in: " + text)


func _problem(text: String) -> void:
	problems.append("day %d: %s" % [int(firm(h)["day"]), text])
	lines.append("  >>>>>> " + text)


## A new evening, with the card before it.
func _begin(reply: Dictionary) -> void:
	var step: String = _step()
	var date: Dictionary = firm(h)["date"]
	evenings.append({"day": int(firm(h)["day"]), "days": int(reply.get("days", 0)), "step": step, "idle": _is_free(step) and not Guide.is_morning_after(h.get_state()) and not Guide.waits_for_stamp(h.get_state())})
	_write("\n=== EVENING %d. %s %d, day %d, %s%s" % [evenings.size(), date["text"], date["year"], firm(h)["day"], GameDate.time_text(int(firm(h)["clock"])),
			", after %d days" % reply["days"] if int(reply.get("days", 0)) > 1 else ""])
	# The morning after the night there is a mail to read.
	# An evening when Zeb has written is not empty, whatever the step is called.
	var written: bool = reply.has("events") and types(reply).has("zeb_mail")
	if _is_free(step) and not written and not Guide.is_morning_after(h.get_state()) and not Guide.waits_for_stamp(h.get_state()):
		_problem("THIS EVENING BEGINS IDLE: " + step)
	# What he says is said again on a new evening, also when the words are the same.
	for key: String in _shown.keys():
		if not key.get_slice("_", 0) in ["note", "mail", "sent", "buttons"]:
			_shown.erase(key)
	if Guide.is_night(h.get_state()):
		for line: String in _night["call"]:
			_write("  MICKE, on the phone in the dark  " + line)
	elif reply.has("events"):
		_card(reply)
		_looks_for_the_money(reply)
		var late: Array = (reply["events"] as Array).filter(func(event: Dictionary) -> bool: return DayCard.is_late(event))
		if not late.is_empty() and step != "late_read":
			var missed: bool = (reply["events"] as Array).any(func(event: Dictionary) -> bool: return str(event["type"]) == "minded" and str(event["customer"]) == "tomas")
			_write("  JOCKE  " + str(_friend["remarks"]["move_late"]) + (" " + str(_friend["remarks"]["move_late_missed"]) if missed else ""))
		for event: Dictionary in reply["events"]:
			if str(event["type"]) == "stop_done" and not DayCard.is_late(event) and int(firm(h)["day"]) - int(event["day"]) <= 1:
				_how_it_went(event["what"], "tonight", int(event["back_at"]))
		var after: String = FriendLines.new(h.get_state(), _friend, _isp, _letters).after_days(reply, false)
		if after != "":
			_write("  JOCKE  " + after)
	_write("  MONEY  %d kr, owed to Jocke %d kr" % [firm(h)["money"], firm(h)["loan"]])


## What has been bought while nobody was here, and nobody has told of. What is paid every month stands in the month's sum.
const MUCH := 2000

func _looks_for_the_money(reply: Dictionary) -> void:
	var card: String = "\n".join(DayCard.lines(h.get_state(), reply, _days, _letters))
	var since: int = int(firm(h)["day"]) - int(reply.get("days", 1))
	var bill_days: Array = h._sim.firm._months.map(func(month: Dictionary) -> int: return int(month["day"]))
	var untold: int = 0
	var all: int = 0
	for line: Dictionary in h._sim.firm._book:
		if int(line["amount"]) < 0 and int(line["day"]) > since and not bill_days.has(int(line["day"])):
			all -= int(line["amount"])
			untold -= 0 if card.contains(PaperTheme.kr(-int(line["amount"]))) else int(line["amount"])
	if untold > MUCH and not card.contains(PaperTheme.kr(all)):
		_problem("%d kr left the account since the last evening, and the card says nothing of it" % untold)


## The card between two evenings is put together in game/. Until that can be done without a
## scene, the words are shown as they stand in the file, with what happened.
func _card(reply: Dictionary) -> void:
	if ResourceLoader.exists(DAY_CARD):
		for line: String in (load(DAY_CARD) as GDScript).call("lines", h.get_state(), reply, _days, _letters):
			_write("  CARD  " + line)
		return
	for event: Dictionary in reply["events"]:
		lines.append("  CARD  (%s) %s   %s" % [GameDate.short_text(int(event["day"])), str(_days.get(str(event["type"]), "nothing is said")), JSON.stringify(event)])


## Let Jocke set his own PC, show what is new, and return the step.
func _settle() -> String:
	for round: int in 3:
		var state: Dictionary = h.get_state()
		var wanted: Dictionary = Guide.pc2_settings(state, _friend)
		var dns: String = str(state["devices"]["pc1"].get("dns", ""))
		if Guide.pc2_matches(state, wanted) and str(state["devices"]["pc2"].get("dns", "")) == dns:
			break
		h.submit(SetPcAddressCommand.new("pc2", wanted["ip"], wanted["mask"], wanted["gateway"], dns))
	var step: String = _step()
	_show(step)
	return step


## Nothing to do at this step but go home. The heats at the gravel pit are watched, and the yellow lamp is told once.
func _is_free(step: String) -> bool:
	return Guide.is_idle(step) and not SpringPlayer.owns(step)


func _step() -> String:
	return Guide.step(h.get_state())


func _show(step: String) -> void:
	_now = h.get_state()
	_reached = maxi(_reached, Guide.stage(step))
	_show_mails()
	var said := FriendLines.new(_now, _friend, _isp, _letters)
	for part: Array in [["say", "JOCKE"], ["ask", "JOCKE, asked"], ["task", "TASK"], ["where", "WHERE"]]:
		var text: String = said.step(step, part[0])
		if _is_new(step + part[0], text):
			_write("  %s  %s" % [part[1], text])
			# When Micke has sat down, nothing more is said. Neither where the line is there and left empty on purpose.
			if text == "" and not (part[0] == "say" and (step == "stage_end" or _meant_to_be_silent(step))):
				_problem("%s has no words for \"%s\"" % [step, part[0]])
	var brief: String = said.step(step, "where")
	said.in_full = true
	if said.step(step, "where") != brief and _is_new(step + "full", said.step(step, "where")):
		_write("  WHERE, after F1  " + said.step(step, "where"))
	var note: PackedStringArray = said.note(step)
	if _is_new("note", " | ".join(note)):
		_write("  NOTE  " + " | ".join(note).replace("\n", " / "))


## A step whose first line is written down as nothing: the telephone rings, or what to do says it all. A line that is missing is no such step.
func _meant_to_be_silent(step: String) -> bool:
	return str((SiteLines._data()["steps"] as Dictionary).get(step, {}).get("say", "missing")) == ""


func _is_new(key: String, text: String) -> bool:
	if str(_shown.get(key, "never")) == text:
		return false
	_shown[key] = text
	return true


## New mails, and the buttons under each when they change. Every button is tried on a copy.
func _show_mails() -> void:
	if not bool(firm(h)["online"][3]):
		return
	var mails: Array[Dictionary] = FirmMail.inbox(_now, _papers, _letters, _tries, str(_tries.get("micke", "OK")))
	var now: int = int(firm(h)["day"]) * GameDate.DAY_MINUTES + int(firm(h)["clock"])
	var last: int = -1
	for mail: Dictionary in mails:
		var at: int = int(mail["day"]) * GameDate.DAY_MINUTES + int(mail["minutes"])
		if at < last:
			_problem("%s is out of order" % mail["id"])
		if at > now:
			_problem("%s was written %s, and it is %s" % [mail["id"], mail["date"], GameDate.time_text(int(firm(h)["clock"]))])
		last = at
		if _is_new("mail_" + str(mail["id"]), str(mail["date"]) + str(mail["lines"])):
			_write("  MAIL  %s, %s: %s" % [mail["from"], mail["date"], mail["subject"]])
			for line: String in mail["lines"]:
				_write("        | " + line)
			if int(mail["day"]) * GameDate.DAY_MINUTES + int(mail["minutes"]) < int(_shown.get("newest", -1)):
				_problem("%s landed above a mail that was there already" % mail["id"])
		_shown["newest"] = maxi(int(_shown.get("newest", -1)), at)
		if mail.has("sent") and _is_new("sent_" + str(mail["id"]), str(mail["sent"]["text"])):
			_write("  OUR ANSWER, %s: %s" % [mail["sent"]["time"], str(mail["sent"]["text"]).replace("\n", " / ")])
		var buttons := PackedStringArray()
		for action: Dictionary in mail.get("actions", []):
			buttons.append("[%s]" % action["text"])
		if not buttons.is_empty() and _is_new("buttons_" + str(mail["id"]), " ".join(buttons)):
			_write("  BUTTONS under %s's mail  %s" % [mail["from"], " ".join(buttons)])
			for action: Dictionary in mail["actions"]:
				_try_button(str(mail["id"]), str(action["id"]), action.get("command", {}) as Dictionary)


func _try_button(mail_id: String, action: String, its_own: Dictionary = {}) -> void:
	var who: String = FirmMail.sender(mail_id)
	var command: NetCommand
	if not its_own.is_empty():
		command = NetCommand.from_dict(its_own)
	elif action == "answer":
		command = AnswerCustomerCommand.new(who)
	elif action == "try":
		command = AskCustomerCommand.new(who)
	elif action == "point":
		command = PointNameCommand.new()
	elif action.begins_with("point:"):
		command = PointNameCommand.new(who, action.trim_prefix("point:"))
	elif action == "reach":
		command = ReachFromMachineCommand.new(str(Guide.machine_of(h.get_state(), who)["id"]), "pc1")
	elif action == "page":
		command = ConnectCommand.new("pc1", str(Guide.machine_of(h.get_state(), who)["ip"]), 80)
	elif action in ["why", "shop_names"]:  # only opens a page
		return
	if command == null:
		_problem("a button that does nothing: " + action)
		return
	var copy := GameHost.new(1)
	copy.load_save(h.to_save())
	var reply: Dictionary = copy.submit(command)
	if not bool(reply["ok"]):
		_problem("the button %s under %s is refused: %s" % [action, mail_id, reply["text"]])


# ---------------------------------------------------------------------------
# What the player does

func _seen(key: String) -> void:
	does(h, NoteSeenCommand.new(key))


func _order(item: String) -> void:
	for raw: Dictionary in _shop["items"]:
		if str(raw["id"]) == item:
			_write("  BUY  %s, %d kr" % [raw["name"], raw["price"]])
	if not (firm(h)["price_list"] as Array).has(item):
		_problem("%s is not on the price list" % item)
	does(h, OrderItemCommand.new(item))


func _ask_to_try(who: String) -> void:
	var result: Dictionary = (does(h, AskCustomerCommand.new(who)).get("tries", [{}]) as Array)[-1]
	_tries[who] = str(result.get("code", ""))
	_write("  %s tries: %s" % [who.capitalize(), "gets in" if _tries[who] == "OK" else str(result.get("title", "")) + ". " + str(result.get("plain", ""))])


func _stop(what: Array, when: String) -> void:
	_write("  STOP  %s, %s, %s" % [", ".join(PackedStringArray(what)), when, "everybody told" if _told else "nobody told"])
	var by_hand: bool = not what.has("network") and (when == "now" or not what.has("move"))
	var reply: Dictionary = does(h, PlanStopCommand.new(what, when, _told, by_hand))
	if by_hand:
		if when == "tonight":
			_write("  CARD  " + str(_days["stay"]))
		return
	for event: Dictionary in reply["events"]:
		lines.append("  CARD  " + JSON.stringify(event))
	if when == "now":
		_how_it_went(what, when)


func _how_it_went(what: Array, when: String, back_at: int = 0) -> void:
	var kind: String = "swapped" if what.has("network") else "moved" if what.has("move") else "parts"
	var minded: String = "_minded" if not (firm(h)["stops"][-1]["minded"] as Array).is_empty() else ""
	_write("  JOCKE  " + str(_friend["remarks"]["%s_%s%s" % [kind, when, minded]]).format({"back": FirmMail.clock_text(back_at)}))


func _click_cable() -> void:
	var target: Dictionary = Guide.targets(h.get_state())
	if bool(target.get("pull", false)):
		unplug(h, target["from"][0])
		target = Guide.targets(h.get_state())
	if str(target["kind"]) == "cable" and not (target["to"] as Array).is_empty():
		does(h, ConnectCableCommand.new(target["from"][0], target["to"][0]))


func _act(step: String) -> void:
	var unread: String = Guide.unread_first(h.get_state(), step)
	if unread != "":
		_seen("mail_" + unread)
		return
	if str(Guide.targets(h.get_state())["kind"]) == "cable":
		_click_cable()
		return
	var who: String = step.get_slice("_", 0)
	if who in ["gittan", "zeb", "tomas", "ingegerd"]:
		match step.trim_prefix(who + "_"):
			"read":
				if who == "ingegerd" and str(Guide.targets(h.get_state())["kind"]) == "thing":
					_seen("letter_ingegerd")
					for line: String in _letters[who]["letter"]["lines"]:
						_write("  LETTER  " + line)
					return
				_seen("mail_" + who)
				return
			"answer":
				does(h, AnswerCustomerCommand.new(who))
				return
			"invoice":
				var note: String = _noted if who == "tomas" else ""
				_write("  INVOICE  to %s, %d kr%s" % [who.capitalize(), person(h, who)["price"], ", with \"%s\" on it" % note if note != "" else ""])
				does(h, SendInvoiceCommand.new(who, note))
				return
			"work":
				_work_for(who)
				return
	match step:
		"address_pc1":
			pc(h, "pc1", "192.168.1.10")
		"ping_pc2":
			ping(h, "pc1", "192.168.1.20")
		"address_router":
			router(h, "eth0", "192.168.1.1")
		"ping_router":
			ping(h, "pc1", "192.168.1.1")
		"address_eth1":
			router(h, "eth1", "192.168.2.1")
		"gateway_pc1":
			pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
		"ping_far":
			ping(h, "pc1", "192.168.2.20")
		"request":
			for line: String in _papers["micke_mail"]["lines"]:
				_write("  PAPER  " + line)
			_seen("micke_mail")
		"order_fibre":
			var found: Array = (_isp["plans"] as Array).filter(func(line: Dictionary) -> bool: return str(line["id"]) == plan)
			_write("  BUY  the plan %s, %d kr a month, %d kr once" % [found[0]["name"], found[0]["price"], _isp["connection_fee"]])
			does(h, OrderFibreCommand.new(plan))
		"router_full":
			_order("r5")
		"place_router":
			does(h, PlaceDeviceCommand.new(int(Guide.bought(h.get_state(), ["r5"])["id"])))
		"router_inside":
			does(h, SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"))
		"router_internet":
			if plan == "foretag":
				internet(h, FIRST)
			else:
				does(h, SetInternetCommand.new("router5", "auto"))
		"pc_gateway":
			pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
		"ping_gateway":
			ping(h, "pc1", "203.0.113.1")
		"nat_off":
			does(h, SetNatCommand.new("router5", false))
			ping(h, "pc1", "203.0.113.1")
		"nat_on":
			does(h, SetNatCommand.new("router5", true))
			ping(h, "pc1", "198.51.100.10")
			_seen("ping_out")
		"ping_name", "ping_name_again":
			ping(h, "pc1", "stadsnat.example")
		"set_dns":
			pc_dns(h, "pc1", "192.168.1.10", "192.168.1.1", "198.51.100.53")
		"online_done":
			_seen(Guide.REPLY_KEY + str(int(firm(h)["day"])))
		"read_ad":
			for raw: Dictionary in _shop["items"]:
				if str(raw["id"]) == "t140":
					_write("  BUY  the server in the paper, %d kr" % raw["price"])
			does(h, BuyServerCommand.new())
		"place_server":
			does(h, PlaceDeviceCommand.new(int(Guide.bought(h.get_state(), ["t140"])["id"])))
		"level_server":
			does(h, LevelServerCommand.new())
		"power_server":
			does(h, SetPowerCommand.new(true))
		"server_address":
			does(h, SetServerAddressCommand.new("192.168.1.5", "255.255.255.0", "192.168.1.1"))
		"ping_server":
			ping(h, "pc1", "192.168.1.5")
		"talk_micke":
			for line: String in _micke["talk"]:
				_write("  MICKE  " + line)
			_seen("micke_talked")
		"name_firm":
			does(h, SetFirmNameCommand.new("Garaget"))
		"dhcp_on":
			does(h, SetDhcpCommand.new("router5", true, "192.168.1.100", "192.168.1.150"))
		"make_machine":
			does(h, CreateMachineCommand.new("folkrace", 256, 10, "barkbat", HOME["micke"], "255.255.255.0", "192.168.1.1"))
		"start_machine":
			does(h, SetMachinePowerCommand.new(str(device(h, "server")["machines"][0]["id"]), true))
		"micke_inside", "ask_micke":
			_ask_to_try("micke")
		"open_door":
			doors(h)
		"write_invoice":
			_write("  INVOICE  to Micke, %d kr" % person(h, "micke")["price"])
			does(h, SendInvoiceCommand.new())
		"gittan_plan":
			does(h, ChangePlanCommand.new("foretag"))
		"gittan_address":
			_write("  BUY  a second address, %d kr a month" % int(_isp["extra"]["price"]))
			does(h, OrderExtraAddressCommand.new())
		"gittan_second":
			does(h, SetExtraAddressCommand.new("router5", SECOND))
		"address_moved", "address_stays", "trouble":
			var cut: String = Guide.in_trouble(h.get_state())
			if step != "trouble" and not FirmMail.inbox(h.get_state(), _papers, _letters, _tries, str(_tries.get("micke", "OK"))).any(func(mail: Dictionary) -> bool:
				return FirmMail.sender(str(mail["id"])) == cut and (mail.get("actions", []) as Array).any(func(action: Dictionary) -> bool: return str(action["id"]).begins_with("point:"))):
				_problem("no mail with a button that sends %s the new address" % cut)
			does(h, PointNameCommand.new(cut))
			_ask_to_try(cut)
		"minded_read":
			var by: String = Guide.minded_by(h.get_state())
			_seen("mail_%s_minded_%d" % [by, int((firm(h)["stops"] as Array)[-1]["day"])])
		"late_read":
			_seen("mail_%s_late_%d" % [Guide.late_for(h.get_state()), int((firm(h)["stops"] as Array)[-1]["day"])])
		"net_read":
			_seen("mail_zeb_net")
			_seen("mail_net")
		"net_look":
			_write("  BUTTON  " + str(_letters["words"]["reach"]))
			_write("  TRACE  " + str(does(h, ReachFromMachineCommand.new(str(Guide.machine_of(h.get_state(), "zeb")["id"]), "pc1"))["trace"]["plain"]))
			_seen(Guide.SAW_NO_WALL)
		"net_order":
			for item: String in ["s24v", "r8"]:
				_order(item)
		"net_fit":
			_stop(["network"], "now")
		"net_vlan", "net_router", "net_server", "net_page", "net_address", "net_rules", "net_reach", "net_customer":
			_two_networks(step)
		"net_proof":
			_write("  BUTTON  " + str(_letters["words"]["reach"]))
			var trace: Dictionary = does(h, ReachFromMachineCommand.new(str(Guide.machine_of(h.get_state(), "zeb")["id"]), "pc1"))["trace"]
			_write("  TRACE  %s. %s" % [trace["title"], trace["plain"]])
			_seen(Guide.SAW_THE_WALL)
		"full_order":
			for item: String in ["mem2", "disk146"]:
				_order(item)
		"full_fit":
			_stop(["mem2", "disk146"], "tonight")
		"fit_off", "fit_on", "move_off", "move_on":
			_write("  CLICK  the power button")
			var done: int = (firm(h)["stops"] as Array).size()
			does(h, SetPowerCommand.new(step.ends_with("_on")))
			if (firm(h)["stops"] as Array).size() > done:
				_how_it_went(firm(h)["stops"][-1]["what"], "now")
		"fit_in", "move_lift":
			if step == "fit_in":
				_write("  CARD  " + str(_days["work_both_tonight"]))
			does(h, DoStopCommand.new())
		"tyres_read":
			for line: String in _letters["words"]["tyre_note"]["lines"]:
				_write("  NOTE ON THE TYRES  " + line)
			_seen("tyre_note")
		"shelf_order":
			_order("shelf")
		"shelf_up":
			does(h, PlaceDeviceCommand.new(int(Guide.bought(h.get_state(), ["shelf"])["id"])))
		"move_server":
			_stop(["move"], "tonight")
		"chapter_end":
			does(h, CloseChapterCommand.new())
			_write("  BUTTON  Yes, go home for the night")
			_begin(does(h, EndDayCommand.new(-1)))
		"month_page":
			_write("  CLICK  the cash book, at the month's page")
			_seen(Guide.page_key(h.get_state()))
		"night_look":
			_write("  CLICK  the light switch")
			does(h, NightLookCommand.new(NightCall.LIGHT_SWITCH))
		"night_door":
			_write("  CLICK  the garage door")
			does(h, NightDoorCommand.new())
		"night_roll":
			_write("  CLICK  the generator on the trailer")
			does(h, RollGeneratorCommand.new())
		"night_lead":
			_write("  CLICK  outlet 1")
			does(h, GeneratorLeadCommand.new(1))
		"night_plugs":
			for thing: String in Guide.night_values(h.get_state())["take_out"]:
				_write("  PULL OUT  " + thing)
				does(h, PlugCommand.new(thing, false))
		"night_start":
			_write("  CLICK  the cord")
			does(h, StartGeneratorCommand.new())
		"night_wall":
			_write("  CLICK  the plug in the wall")
			does(h, WallPlugCommand.new(false))
		"night_tell":
			_write("  PHONE  Micke")
			for line: String in _night["tell"]:
				_write("  MICKE, on the phone  " + line)
			does(h, NightCallMickeCommand.new())
		"night_home":
			_write("  BUTTON  Go home")
			_begin(does(h, EndDayCommand.new()))
		_:
			_problem("the player does not know what to do at " + step)


## A machine, its door and the name, one at a time, and a try after each.
func _work_for(who: String) -> void:
	match Guide.hint(h.get_state(), who):
		"machine":
			var needs: Dictionary = person(h, who)["needs"]
			var near: Dictionary = _customers_net()
			var made: Dictionary = does(h, CreateMachineCommand.new(who, int(needs["memory"]), int(needs["disk"]), str(needs["system"]),
					_place_for(who), str(near["mask"]), str(near["ip"]), who))
			does(h, SetMachinePowerCommand.new(str(made.get("machine_id", "")), true))
		"door":
			var second: bool = who in ["gittan", "tomas"]
			var from: String = str(person(h, who)["only_from"])
			for door: Dictionary in person(h, who)["doors"]:
				allow(h, int(door["port"]), str(Guide.machine_of(h.get_state(), who)["ip"]), {"proto": door["proto"], "to_port": door["inside"],
						"outside": 2 if second else 1, "from": from if from != "" else "any"})
		"name":
			does(h, PointNameCommand.new(who, Guide.name_choices(h.get_state(), who)[0]))
		"ask":
			_ask_to_try(who)


## The router's network the customers' machines are on.
func _customers_net() -> Dictionary:
	return Guide.nets_near(device_state("router5"), "server")[0]


func device_state(id: String) -> Dictionary:
	return h.get_state()["devices"][id] as Dictionary


func _place_for(who: String) -> String:
	return str(_customers_net()["ip"]).get_slice(".", 0) + "." + str(_customers_net()["ip"]).get_slice(".", 1) + "." \
			+ str(_customers_net()["ip"]).get_slice(".", 2) + "." + str(HOME[who]).get_slice(".", 3)


## The way Jocke suggests, with the numbers he gives.
func _two_networks(step: String) -> void:
	var v: Dictionary = Guide.net_values(h.get_state())
	match step:
		"net_vlan":
			does(h, SetVlanCommand.new("switch", int(v["new_vlan"]), "Servers"))
		"net_router":
			does(h, SetRouterNetCommand.new("router5", 0, net_of(str(v["new_ip"]), "lan" + str(v["free_lan"]), 0, "Servers")))
		"net_server":
			var vlan: int = int(device_state("switch")["vlans"][-1]["id"])
			var lan: String = str(device_state("router5")["ports"][str(device_state("router5")["nets"][-1]["port"])]["peer"]).get_slice("/", 1)
			for port: String in [str(v["server_port"]), lan]:
				does(h, SetPortVlanCommand.new("switch", port, "access", vlan))
		"net_page":
			does(h, SetServerAddressCommand.new(str(v["suggest_ip"]), "255.255.255.0", str(v["net_ip"])))
		"net_address":
			for machine: Dictionary in device_state("server")["machines"]:
				if str(machine["name"]) == str(v["machine"]):
					does(h, SetMachineCommand.new(str(machine["id"]), int(machine["memory"]), int(machine["disk"]), str(v["suggest_ip"]), "255.255.255.0", str(v["net_ip"])))
		"net_rules":
			for found: Dictionary in device_state("router5")["rules"]:
				if int(found["id"]) == int(v["rule_id"]):
					found["to_ip"] = v["rule_should"]
					does(h, ChangeRuleCommand.new("router5", int(found["id"]), found))
		"net_customer":
			_ask_to_try(str(v["customer"]))
		"net_reach":
			does(h, SetReachCommand.new("router5", int(device_state("router5")["nets"][-1]["id"]), 1, false))
