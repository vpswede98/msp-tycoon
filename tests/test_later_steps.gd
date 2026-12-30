extends "res://tests/case_net.gd"
## What the step card, Jocke and the mails say from the second customer to the end of the
## month when something was done differently from what the card says.


func _data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


## With the jobs on the bench ticked, which these games came here without.
func _state(h: GameHost) -> Dictionary:
	var state: Dictionary = h.get_state().duplicate(true)
	state["jobs"] = [true, true, true]
	state["firm"]["online"] = [true, true, true, true]
	if Guide.reply_day(state) < 0:
		state["firm"]["seen"]["mail_reply_1"] = true
	return state


func _lines(h: GameHost) -> FriendLines:
	return FriendLines.new(_state(h), _data("friend"), _data("isp"), _data("letters"))


func _mails(h: GameHost) -> Array[Dictionary]:
	return FirmMail.mails(_state(h), _data("letters"), {})


func _give(h: GameHost, id: String, customer: String) -> void:
	for made: Dictionary in device(h, "server")["machines"]:
		if str(made["id"]) == id:
			does(h, SetMachineCommand.new(id, int(made["memory"]), int(made["disk"]), str(made["ip"]), M, "192.168.1.1", customer))


## Gittan has said yes, the second address is in the router, and a machine that would do for her
## is down as `customer`'s.
func _made_for(customer: String) -> Array:
	var h: GameHost = at("micke")
	until_asked(h, "gittan")
	answer(h, "gittan")
	does(h, NoteSeenCommand.new("mail_gittan"))
	second_address(h)
	var made: Dictionary = does(h, CreateMachineCommand.new("yarn", 128, 10, "barkbat", HOME["gittan"], M, "192.168.1.1", customer))
	does(h, SetMachinePowerCommand.new(str(made["machine_id"]), true))
	return [h, str(made["machine_id"])]


func test_a_machine_for_nobody_or_for_somebody_else_is_noticed() -> void:
	for customer: String in ["", "micke"]:
		var made: Array = _made_for(customer)
		var h: GameHost = made[0]
		var label: String = "made for \"%s\"" % customer
		equal(Guide.step(_state(h)), "gittan_work", label)
		equal(Guide.hint(_state(h), "gittan"), "owner", label + ": there is one that would do")
		equal(Guide.stray_machine(_state(h), "gittan")["id"], made[1], label + ": that one")
		var lines: FriendLines = _lines(h)
		for key: String in ["ask", "where"]:
			var text: String = lines.step("gittan_work", key)
			check(text.contains("yarn") and text.contains("For") and text.contains("Gittan") and not text.contains("{"), "%s: %s names it: %s" % [label, key, text])
		equal("\n".join(lines.note("gittan_work")), "yarn\nFor: Gittan", label + ": the note is about that field")
		# While it runs, by the command the Server window uses.
		_give(h, made[1], "gittan")
		equal(Guide.hint(_state(h), "gittan"), "door", label + ": on to the rule")
		equal(person(h, "micke")["trouble"], {}, label + ": nothing happened to Micke")


func test_a_machine_that_is_in_use_or_too_small_is_not_offered() -> void:
	var h: GameHost = at("micke")
	until_asked(h, "gittan")
	answer(h, "gittan")
	does(h, NoteSeenCommand.new("mail_gittan"))
	second_address(h)
	equal(Guide.hint(_state(h), "gittan"), "machine", "Micke's own is his")
	does(h, CreateMachineCommand.new("tiny", 64, 5, "barkbat", HOME["gittan"], M, "192.168.1.1", ""))
	equal(Guide.hint(_state(h), "gittan"), "machine", "too small for her")
	for made: Dictionary in device(h, "server")["machines"]:
		if str(made["customer"]) == "micke":
			does(h, CreateMachineCommand.new("spare", 128, 10, "barkbat", "192.168.1.40", M, "192.168.1.1", "micke"))
			equal(Guide.stray_machine(_state(h), "gittan")["name"], "spare", "his second one, not the one he is in on")
			break


func test_a_stray_machine_counts_when_the_server_is_full() -> void:
	var h: GameHost = at("tomas")
	until_asked(h, "ingegerd")
	answer(h, "ingegerd")
	does(h, NoteSeenCommand.new("mail_ingegerd"))
	equal(Guide.step(_state(h)), "full_order", "no room")
	parts_in(h)
	var free: Dictionary = device(h, "server")["memory"]
	does(h, CreateMachineCommand.new("photos", int(free["free"]), 15, "barkbat", HOME["ingegerd"], M, "192.168.1.1", ""))
	equal([Guide.step(_state(h)), Guide.hint(_state(h), "ingegerd")], ["ingegerd_work", "owner"], "it is there already, so nothing has to be bought")


func test_the_card_follows_what_is_left() -> void:
	var h: GameHost = at("micke")
	until_asked(h, "gittan")
	answer(h, "gittan")
	does(h, NoteSeenCommand.new("mail_gittan"))
	second_address(h)
	var seen: Array = []
	var kinds: Array = []
	for part: int in 4:
		seen.append(_lines(h).step("gittan_work", "task") + _lines(h).step("gittan_work", "where"))
		kinds.append(Guide.targets(_state(h)))
		match part:
			0:
				machine_for(h, "gittan")
			1:
				door_for(h, "gittan", 2)
			2:
				does(h, PointNameCommand.new("gittan", SECOND))
	equal(kinds.map(func(target: Dictionary) -> String: return str(target.get("window", target.get("field", "")))), ["server", "rules", "mail", "mail"], "and it is marked where")
	for part: Array in [[0, "New machine"], [1, "From outside"], [1, "Port 80, TCP"], [2, SECOND], [3, "Ask Gittan to look"]]:
		check(str(seen[part[0]]).contains(part[1]), "%s in: %s" % [part[1], seen[part[0]]])
	var hints: Dictionary = _data("friend")["work"]
	for customer: String in ["gittan", "zeb", "tomas", "ingegerd"]:
		for hint: String in ["machine", "owner", "small", "off", "door", "second", "name", "ask"]:
			var words: Dictionary = hints.get(customer + "_" + hint, hints.get(hint, {}))
			check(str(words.get("task", "")) != "" and str(words.get("where", "")).begins_with("Click "), "%s at %s: it says where" % [hint, customer])


func test_a_second_address_that_is_not_ours() -> void:
	var h: GameHost = at("micke")
	until_asked(h, "gittan")
	answer(h, "gittan")
	does(h, NoteSeenCommand.new("mail_gittan"))
	does(h, OrderExtraAddressCommand.new())
	does(h, SetExtraAddressCommand.new("router5", "203.0.113.95"))
	equal(Guide.step(_state(h)), "gittan_second", "it is not done")
	for key: String in ["say", "ask", "where"]:
		var text: String = _lines(h).step("gittan_second", key)
		check(text.contains(SECOND) and text.contains("203.0.113.95"), "both addresses: " + text)
	does(h, SetExtraAddressCommand.new("router5", SECOND))
	equal(Guide.step(_state(h)), "gittan_work", "ours")
	machine_for(h, "gittan")
	door_for(h, "gittan", 2)
	does(h, SetExtraAddressCommand.new("router5", "203.0.113.95"))
	equal(Guide.hint(_state(h), "gittan"), "second", "changed to a wrong one afterwards")


## The rule is right and only the telling is left: the trace does not ask for a rule.
func test_told_nothing_ends_on_the_wrong_machine_and_says_so() -> void:
	var h: GameHost = at("apart")
	until_asked(h, "tomas")
	answer(h, "tomas")
	var net: Dictionary = Guide.nets_near(device(h, "router5"), "server")[0]
	var ip: String = str(net["ip"]).get_basename() + ".77"
	var made: Dictionary = does(h, CreateMachineCommand.new("copy", 128, 40, "barkbat", ip, M, net["ip"], "tomas"))
	does(h, SetMachinePowerCommand.new(str(made["machine_id"]), true))
	var tried: Dictionary = ask(h, "tomas")[-1]
	fails(tried, "WRONG_MACHINE", "no rule yet")
	check(str(tried["plain"]).contains("not his own") and not str(tried["text"]).contains("not Tomas's"), "said like a person: %s %s" % [tried["plain"], tried["text"]])
	check(str(tried["check"]).contains("needs a rule"), "a rule is missing: " + str(tried["check"]))
	allow(h, 22, ip, {"outside": 2, "from": person(h, "tomas")["only_from"]})
	tried = ask(h, "tomas")[-1]
	fails(tried, "WRONG_MACHINE", "nobody has told him")
	check(str(tried["check"]).contains(SECOND) and str(tried["check"]).contains("Point the name to") and not str(tried["check"]).contains("needs a rule"), "he has to be told: " + str(tried["check"]))


func test_the_wall_is_seen_the_same_evening() -> void:
	var h: GameHost = boxes()
	var zeb: String = machine_id(h, "zeb")
	var before: Dictionary = does(h, ReachFromMachineCommand.new(zeb, "pc1"))
	equal(before["trace"]["code"], "OK", "all the way to PC-1 before")
	office_apart(h)
	equal(Guide.step(_state(h)), "net_proof", "look at it")
	equal(Guide.targets(_state(h))["window"], "mail", "in the mail")
	var mail: Dictionary = _mails(h).filter(func(one: Dictionary) -> bool: return str(one["id"]) == "zeb_net_done")[0]
	equal([mail["actions"][0]["id"], mail["day"]], ["reach", firm(h)["day"]], "Zeb has written this evening, with a button under it")
	var was: String = JSON.stringify(h.to_save())
	var after: Dictionary = does(h, ReachFromMachineCommand.new(zeb, "pc1"))
	equal(after["trace"]["code"], "BLOCKED_BETWEEN_NETWORKS", "stopped at the router")
	texts_filled(after["trace"], "the trace from his machine")
	equal(JSON.stringify(h.to_save()), was, "looking changes nothing")
	does(h, NoteSeenCommand.new(Guide.SAW_THE_WALL))
	check(Guide.step(_state(h)) != "net_proof", "once is enough")
	refused(h.submit(ReachFromMachineCommand.new("vm99", "pc1")), "UNKNOWN_MACHINE", "no such machine")
	refused(h.submit(ReachFromMachineCommand.new(zeb, "switch")), "UNKNOWN_DEVICE", "only a PC")


func test_an_old_game_is_not_asked_to_look_at_the_wall() -> void:
	var h: GameHost = at("apart")
	end_day(h)
	check(Guide.step(_state(h)) != "net_proof", "only the same evening")


func test_somebody_says_thanks_for_being_told() -> void:
	for told: bool in [true, false]:
		var h: GameHost = at("zeb")
		new_boxes(h, told)
		var ids: Array = _mails(h).map(func(mail: Dictionary) -> String: return str(mail["id"]))
		var thanks: Array = ids.filter(func(id: String) -> bool: return id.contains("_told_"))
		equal(thanks.size(), 1 if told else 0, "one mail when they were told: %s" % [ids])
	var all: GameHost = at("moved")
	var writers: Array = _mails(all).filter(func(mail: Dictionary) -> bool: return str(mail["id"]).contains("_told_")).map(func(mail: Dictionary) -> String: return str(mail["customer"]))
	equal(writers, ["micke", "zeb"], "another one each time, and Tomas writes about the one that was late")


func test_a_rule_is_called_what_it_is_for() -> void:
	var words: Dictionary = _data("friend")["visitors"]
	var people: Dictionary = _data("customers")["customers"]
	for customer: String in people:
		for door: Dictionary in people[customer]["doors"]:
			check(words.has("%s_%d" % [customer, int(door["port"])]), "words for %s's %d" % [customer, int(door["port"])])
	check(not str(words["micke_22"]).contains("visitor"), "22 is Micke himself")


## A machine with an address that something else has: the card asks for a free one first and never
## sends anybody to the double one. When the address has changed the rule has to follow.
func test_an_address_that_is_taken() -> void:
	for ip: String in ["192.168.1.30", "192.168.1.20"]:
		var h: GameHost = at("micke")
		until_asked(h, "gittan")
		answer(h, "gittan")
		does(h, NoteSeenCommand.new("mail_gittan"))
		second_address(h)
		var id: String = machine_for(h, "gittan", ip)
		allow(h, 80, ip, {"outside": 2})
		check(not Guide.holder_of(_state(h), ip, id).is_empty(), ip + " is somebody's")
		equal(Guide.hint(_state(h), "gittan"), "same", ip + ": seen before the rule is")
		var note: String = "\n".join(_lines(h).note("gittan_work"))
		check(not note.contains(ip + "\n") and not note.ends_with(ip), "the note offers another one: " + note)
		var free: String = str(_lines(h).customer_values("gittan")["free_ip"])
		check(note.contains(free) and Guide.holder_of(_state(h), free).is_empty(), "and that one is free: " + free)
		for key: String in ["ask", "where"]:
			var text: String = _lines(h).step("gittan_work", key)
			check(text.contains(free) and not text.contains("{"), "%s says it: %s" % [key, text])
		does(h, SetMachinePowerCommand.new(id, false))
		does(h, SetMachineCommand.new(id, 128, 10, free, M, "192.168.1.1", "gittan"))
		does(h, SetMachinePowerCommand.new(id, true))
		equal([Guide.hint(_state(h), "gittan"), _lines(h).part_of("gittan_work")], ["door", "door_change"], ip + ": then the rule")
		check(_lines(h).step("gittan_work", "where").contains("set Destination to " + free), "it has to follow: " + _lines(h).step("gittan_work", "where"))


## The address of the firm's own PC or of the server: then the server's page is out of reach, and the card
## says what can still be done.
func test_a_machine_that_shuts_the_player_out() -> void:
	for what: String in ["pc1", "server"]:
		var h: GameHost = at("micke")
		until_asked(h, "gittan")
		answer(h, "gittan")
		does(h, NoteSeenCommand.new("mail_gittan"))
		second_address(h)
		var port: Dictionary = device(h, what)["ports"]["eth0"]
		machine_for(h, "gittan", str(port["ip"]))
		equal(Guide.targets(_state(h))["kind"], "pc" if what == "pc1" else "server", what + ": where it can be put right")
		var free: String = str(_lines(h).customer_values("gittan")["free_ip"])
		check(_lines(h).step("gittan_work", "where").contains(free) and "\n".join(_lines(h).note("gittan_work")).contains(free), what + ": with an address that is free")
		if what == "pc1":
			does(h, SetPcAddressCommand.new("pc1", free, str(port["mask"]), str(device(h, "pc1")["gateway"]), str(device(h, "pc1")["dns"])))
		else:
			does(h, SetServerAddressCommand.new(free, str(port["mask"]), str(device(h, "server")["gateway"])))
		equal(Guide.hint(_state(h), "gittan"), "door", what + ": and on to the rule")


## Tomas has moved: the card follows the rule, and ends with asking him.
func test_the_new_office_leads_on_to_asking() -> void:
	var h: GameHost = at("after")
	while str(person(h, "micke")["want"]) != "more" and int(firm(h)["day"]) < 400:
		if types(end_day(h)).has("night_call"):
			through_the_night(h)
	if Guide.step(_state(h)) == "micke_more":
		check(_lines(h).step("micke_more", "task").contains("mail"), "Micke's mail first")
		does(h, NoteSeenCommand.new("mail_micke_more"))
		var need: int = int(person(h, "micke")["memory"])
		check(_lines(h).step("micke_more", "where").contains("%d MB" % need), "what he needs: " + _lines(h).step("micke_more", "where"))
		equal(Guide.targets(_state(h)).get("window", ""), "server", "in the Server window")
		var his: Dictionary = Guide.theirs(_state(h), "micke")
		if his.is_empty():
			his = Guide.machine_of(_state(h), "micke")
		does(h, SetMachinePowerCommand.new(str(his["id"]), false))
		does(h, SetMachineCommand.new(str(his["id"]), need, int(his["disk"]), str(his["ip"]), str(his["mask"]), str(his["gateway"]), "micke"))
		check(_lines(h).step("micke_more", "where").contains("Start"), "then start it: " + _lines(h).step("micke_more", "where"))
		does(h, SetMachinePowerCommand.new(str(his["id"]), true))
		check(_lines(h).step("micke_more", "task").contains("Ask Micke to try"), "then ask him: " + _lines(h).step("micke_more", "task"))
		equal(ask(h, "micke")[-1]["code"], "OK", "Micke is content")
	while str(person(h, "tomas")["want"]) != "moved" and int(firm(h)["day"]) < 400:
		end_day(h)
	equal(Guide.step(_state(h)), "tomas_moved", "he has written")
	check(_lines(h).step("tomas_moved", "task").contains("mail"), "the mail comes first")
	does(h, NoteSeenCommand.new("mail_tomas_moved"))
	var home: String = person(h, "tomas")["only_from"]
	equal(Guide.targets(_state(h))["kind"], "router5", "then the router")
	var lines: FriendLines = _lines(h)
	check(not lines.step("tomas_moved", "where").begins_with("Click"), "what is wanted, not every click: " + lines.step("tomas_moved", "where"))
	lines.in_full = true
	var place: int = int(Guide.rule_advice(_state(h), "tomas")["no"])
	check(lines.step("tomas_moved", "where").contains("Rule %d " % place) and lines.step("tomas_moved", "where").contains(home), "and every click when asked: " + lines.step("tomas_moved", "where"))
	var saved: String = JSON.stringify(h.to_save())
	for way: String in ["changed", "new below", "new on top"]:
		h = host()
		h.load_save(JSON.parse_string(saved) as Dictionary)
		var advice: Dictionary = Guide.rule_advice(_state(h), "tomas")
		if way == "changed":
			does(h, ChangeRuleCommand.new("router5", advice["rule"], advice["wanted"]))
		else:
			var id: int = int(does(h, AddRuleCommand.new("router5", advice["wanted"]))["rule_id"])
			for up: int in ((device(h, "router5")["rules"] as Array).size() - 1 if way == "new on top" else 0):
				does(h, MoveRuleCommand.new("router5", id, -1))
		equal(Guide.targets(_state(h)).get("window", ""), "mail", way + ": the mail next")
		check(_lines(h).step("tomas_moved", "task").contains("Ask Tomas to try"), "%s: ask him: %s" % [way, _lines(h).step("tomas_moved", "task")])
		check(not _lines(h).step("tomas_moved", "ask").contains("old"), way + ": and nothing about the old address")
		equal(ask(h, "tomas")[-1]["code"], "OK", way + ": he gets in")
		check(Guide.step(_state(h)) != "tomas_moved", way + ": done")


## What the invoice says is the size the machine had when it was sent, also after a load.
func test_the_invoice_has_the_real_size() -> void:
	var h: GameHost = at("micke")
	until_asked(h, "gittan")
	answer(h, "gittan")
	second_address(h)
	var made: Dictionary = does(h, CreateMachineCommand.new("yarn", 192, 12, "barkbat", HOME["gittan"], M, "192.168.1.1", "gittan"))
	does(h, SetMachinePowerCommand.new(str(made["machine_id"]), true))
	door_for(h, "gittan", 2)
	does(h, PointNameCommand.new("gittan", SECOND))
	ask(h, "gittan")
	check(_lines(h).step("gittan_invoice", "task").contains("mail"), "her mail is read before the invoice")
	does(h, NoteSeenCommand.new("mail_gittan_works"))
	check(_lines(h).step("gittan_invoice", "task").contains("invoice"), "and then the invoice")
	does(h, SendInvoiceCommand.new("gittan"))
	var again: GameHost = host()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	check(again.load_save(saved.duplicate(true)), "it loads")
	var bill: Dictionary = firm(again)["invoices"][-1]
	equal([bill["memory"], bill["disk"]], [192, 12], "the size on the paper")
	for line: Dictionary in saved["firm"]["invoices"] if saved["firm"].has("invoices") else []:
		line.erase("memory")
		line.erase("disk")
	check(host().load_save(saved), "a game from before that loads too")


## Before there is a machine the trace says that, and a rule that is there is not asked for.
func test_what_the_trace_says_is_missing() -> void:
	var h: GameHost = at("micke")
	until_asked(h, "gittan")
	var tried: Dictionary = ask(h, "gittan")[-1]
	check(str(tried["plain"]).contains("no machine for Gittan yet"), "no machine: " + str(tried["plain"]))
	machine_for(h, "gittan")
	allow(h, 80, HOME["gittan"])
	tried = ask(h, "gittan")[-1]
	check(str(tried["check"]).contains("has a rule already") and not str(tried["check"]).contains("needs a rule"), "it is there, but below: " + str(tried["check"]))
	texts_filled(tried, "hidden")


## Moving the server to its own group shuts everybody out in the afternoon. Who was told before the
## boxes went in knows. Who was not writes, once.
func test_shutting_them_out_has_a_price_unless_they_were_told() -> void:
	for told: bool in [true, false]:
		var h: GameHost = at("zeb")
		# In the night nobody of them is there, so this far nobody has minded.
		new_boxes_tonight(h, told)
		equal(_complaints(h), [], "nobody was there in the night")
		does(h, SetVlanCommand.new("switch", 20, "Servers"))
		equal(_complaints(h), [], "a group with nothing in it stops nobody")
		var port: String = str(device(h, "server")["ports"]["eth0"]["peer"]).get_slice("/", 1)
		for round: int in 2:
			does(h, SetPortVlanCommand.new("switch", port, "access", 20))
			equal(_complaints(h), [] if told else ["micke", "zeb"], "told: %s, round %d" % [told, round])
			does(h, SetPortVlanCommand.new("switch", port, "access", 1))
		var again: GameHost = host()
		check(again.load_save(h.to_save()), "the save loads")
		equal(_complaints(again), _complaints(h), "and remembers")


func new_boxes_tonight(h: GameHost, told: bool) -> void:
	while str(firm(h)["net"]["state"]) == "none":
		end_day(h)
	for item: String in ["s24v", "r8"]:
		does(h, OrderItemCommand.new(item))
	delivered(h)
	does(h, PlanStopCommand.new(["network"], "tonight", told))
	end_day(h)
	equal(firm(h)["net"]["state"], "fitted", "the boxes are in")


func _complaints(h: GameHost) -> Array:
	var out: Array = []
	for stop: Dictionary in firm(h)["stops"]:
		out.append_array(stop["minded"])
	return out


## The mail that says our PCs can be seen has the button that shows it, until something is done.
func test_it_is_seen_before_anything_is_ordered() -> void:
	var h: GameHost = at("zeb")
	while str(firm(h)["net"]["state"]) == "none":
		end_day(h)
	does(h, NoteSeenCommand.new("mail_net"))
	equal([Guide.step(_state(h)), Guide.targets(_state(h))["window"]], ["net_look", "mail"], "look first")
	var mail: Dictionary = _mails(h).filter(func(one: Dictionary) -> bool: return str(one["id"]) == "zeb_net")[0]
	equal(mail["actions"][0]["id"], "reach", "the button is there")
	var ordered: GameHost = host()
	check(ordered.load_save(h.to_save()), "loads")
	for item: String in ["s24v", "r8"]:
		does(ordered, OrderItemCommand.new(item))
	equal(Guide.step(_state(ordered)), "net_wait", "whoever orders at once is not held back")
	does(h, NoteSeenCommand.new(Guide.SAW_NO_WALL))
	equal(Guide.step(_state(h)), "net_order", "then the order")
	new_boxes(h)
	office_apart(h)
	equal(Guide.step(_state(h)), "net_proof", "what was seen before is not what is seen after")
