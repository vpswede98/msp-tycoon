extends "res://tests/case_care.gd"
## The state, the commands and the saves of the clinic's autumn, evenings 1 to 5.

const NEW_COMMANDS: PackedStringArray = ["ask_stellan", "care_say", "mark_log", "set_password", "set_copy", "stop_copy", "copy_now", "try_copy_back", "set_reach_ports",
		"set_picture_address", "install_update", "restart_pc", "put_label", "invoice_care", "send_errand"]


# ---------------------------------------------------------------------------
# Off

func test_nothing_of_it_is_there_while_it_is_off() -> void:
	var h: GameHost = before_care()
	Care.forced = 0

	for _day: int in 45:
		end_day(h)
	check(not firm(h).has("care"), "no part of it in the state")
	var saved: Dictionary = h.to_save()
	equal(int(saved["version"]), SaveFile.VERSION, "the version")
	check(not (saved["firm"] as Dictionary).has("care"), "no part of it in the save")
	for id: String in saved["devices"]:
		for key: String in ["patch", "restart", "password"]:
			check(not (saved["devices"][id] as Dictionary).has(key) and not (device(h, id)).has(key), "%s has no %s" % [id, key])
	for host_id: String in ["net:corvane", "net:stranger", "net:micke_work", "net:updates"]:
		check(h._sim.dev(host_id) == null, host_id + " is not on the internet")
	for one: Dictionary in (h._sim.firm._shop["items"] as Array):
		if str(one.get("from", "")) == "care":
			check(not (firm(h)["price_list"] as Array).has(one["id"]), "%s is not for sale" % one["id"])
	drive_to_clinic(h)
	for port: int in [445, 5900]:
		equal(connects(h, "k_rec", address(h, "k_xray"), port)["code"], "PORT_CLOSED", "nothing answers on %d" % port)
	for type: String in NEW_COMMANDS:
		var command: NetCommand = NetCommand.from_dict(((load(NetCommand.TYPES[type]) as GDScript).new() as NetCommand).to_dict())
		check(not bool(h.submit(command)["ok"]), type + " is refused while it is off")
	refused(h.submit(CreateMachineCommand.new("a", 128, 8, "barkbat", "192.168.1.77", "255.255.255.0", "", "clinic")), "NOT_THERE", "a machine for the clinic, from the clinic")
	Care.forced = -1


func test_a_real_save_from_before_comes_along() -> void:
	for who: String in ["nobody", "dragan"]:
		opened()
		var old: Dictionary = old_save(who)
		equal(int(old["version"]), 7, "it is from the version before")
		var text: String = JSON.stringify(old)
		var new: Dictionary = SaveFile.migrate(old)
		equal(JSON.stringify(old), text, "the old one is not changed")
		equal(int(new["version"]), SaveFile.VERSION, "it is this version")
		new["version"] = 7.0
		for key: String in ["turn", "glass"]:  # what version 8 added at the sawmill
			(new["firm"]["mill"] as Dictionary).erase(key)
		equal(JSON.stringify(new), text, "nothing else is new")
		var h: GameHost = before_care(who)
		check(not firm(h).has("care"), "it has not begun")
		equal(str(h._sim.firm.staff.hired), "" if who == "nobody" else who, "who works there")
		equal(reloaded(h).to_save(), h.to_save(), "saved again")


# ---------------------------------------------------------------------------
# Every evening

func test_every_evening_comes_and_has_its_shape() -> void:
	var days: Array = ["", "Monday 1 September", "Thursday 11 September", "Monday 22 September", "Thursday 2 October", "Monday 20 October"]
	for evening: int in [1, 2, 3, 4, 5]:
		var h: GameHost = at(evening)
		var care: Dictionary = c(h)
		equal(care["stage"], EVENINGS[evening], "evening %d" % evening)
		equal(str(GameDate.of(int(firm(h)["day"]))["text"]), days[evening], "the day of evening %d" % evening)
		equal((care["done"] as Dictionary).size(), evening - 1, "the evenings before it are done")
		for key: String in ["began", "stage", "day", "done", "said", "mails", "invoices", "due", "door", "log", "micke", "copies", "next_copy", "agreed", "choice", "old_page", "evenings", "bag",
				"label", "pictures", "school", "alone", "gets_at", "street", "pictures_ok", "pictures_work", "yellow_box", "school_page", "rings", "phone", "label_right", "next", "next_day", "drive_day", "lines",
				"copy_ways", "values"]:
			check(care.has(key), "evening %d has %s" % [evening, key])
		equal(care["door"]["open_to"], "one" if evening in [2, 3, 4] else "", "who gets to the X-ray computer on evening %d" % evening)
		equal(care["alone"], evening == 5, "shut in on evening %d" % evening)
		equal(care["yellow_box"], evening == 5, "the yellow box on evening %d" % evening)
		equal(care["pictures"], ["", "", "", "", "192.168.1.20", "192.168.1.21"][evening], "what the picture program asks on evening %d" % evening)
		equal(bool(care["pictures_work"]), true, "the pictures come")
		equal(care["rings"], evening == 1, "the phone rings on evening %d" % evening)
		equal(device(h, "k_treat")["patch"], 0, "nothing is installed")
		equal(device(h, "k_router")["password"], "", "the password it came with")
		check(not device(h, "k_guest").has("patch") and not device(h, "laptop").has("patch") and not device(h, "k_card").has("patch"), "nobody's laptop and no card machine")
		reloaded(h)
	print("    written down instead of done: ", ", ".join(stood_in))


func test_saves_in_the_middle_of_each_evening() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("june"))
	reloaded(h)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	does(h, AskStellanCommand.new("try"))
	reloaded(h)
	let_in(h)
	does(h, AskStellanCommand.new("drive"))
	h = reloaded(h)
	equal(c(h)["lines"]["stellan"], ["drive/yes", "drive/no"], "he still waits for an answer")
	h = at(2)
	say(h, "micke", "up")
	say(h, "micke", "password")
	say(h, "micke", "change")
	reloaded(h)
	h = at(3)
	drive_to_clinic(h)
	say(h, "birgitta", "copy/disk")
	say(h, "eva", "copy/disk2")
	h = reloaded(h)
	equal(c(h)["lines"]["eva"], ["copy/catch/week_old", "copy/catch/think"], "Eva still asks what can go wrong")
	say(h, "eva", "copy/catch/week_old")
	does(h, PutLabelCommand.new("Lada", "070 1740641"))
	go(h, "garage")
	does(h, OrderItemCommand.new("disk_usb_2", "clinic"))
	h = reloaded(h)
	end_day(h)
	equal(c(h)["copy_ways"]["disk2"]["order"], "arrived", "the disks are there")
	drive_to_clinic(h)
	refused(h.submit(PlaceDeviceCommand.new(int((firm(h)["orders"] as Array)[-1]["id"]))), "GOES_INSIDE", "a disk is not put up like a box")
	reloaded(h)
	h = at(4)
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	reloaded(h)
	h = at(5)
	go(h, "school")
	does(h, SetPasswordCommand.new("s_box"))
	h = reloaded(h)
	equal(device(h, "s_box")["password"], "own", "the password is kept")


func test_a_spoiled_save_is_not_taken() -> void:
	var good: Dictionary = at(5).to_save()
	var spoils: Dictionary = {
		"no such evening": ["care", "stage", "lamps"], "none, although it is there": ["care", "stage", "none"], "an evening ahead of the others": ["care", "done", {"xray": 3}],
		"a day that is text": ["care", "day", "today"], "half a day": ["care", "day", 260.5], "nobody's line": ["care", "said", [3]], "a mail nobody wrote": ["care", "mails", [{"id": "win_a_car", "day": 1, "at": 1, "values": {}, "reply": "", "reply_at": -1}]],
		"a copy to nowhere": ["care", "copies", [{"id": 1}]], "a port there is not": ["care", "door", {"tries": 0, "tried": "", "code": "", "port": 70000, "served": -1, "drives": -1, "offered": false}],
		"a way nobody has": ["care", "agreed", "tape"], "no address": ["care", "pictures", "over there"], "half a label": ["care", "label", {"name": "x"}], "a prank of another kind": ["care", "school", {"how": "fire"}],
		"it is a list": ["", "care", []], "no papers": ["", "errands", null], "a bill in words": ["care", "invoices", [{"id": 1, "kind": "visit", "amount": "much", "sent_day": 1, "due_day": 1, "paid_day": -1}]],
	}
	for what: String in spoils:
		var bad: Dictionary = good.duplicate(true)
		var spoil: Array = spoils[what]
		var place: Dictionary = bad["firm"] if spoil[0] == "" else bad["firm"][spoil[0]]
		if spoil[2] == null:
			place.erase(spoil[1])
		else:
			place[spoil[1]] = spoil[2]
		check(not host().load_save(bad), "not taken: " + what)
	for spoil: Array in [["s_box", "password", "maths"], ["m_saw", "patch", 7], ["m_saw", "patch", "1"], ["m_saw", "restart", 1], ["k_guest", "patch", 1], ["m_saw", "password", "own"]]:
		var bad: Dictionary = good.duplicate(true)
		bad["devices"][spoil[0]][spoil[1]] = spoil[2]
		check(not host().load_save(bad), "not taken: %s" % str(spoil))
	var no_care: Dictionary = good.duplicate(true)
	(no_care["firm"] as Dictionary).erase("care")
	check(not host().load_save(no_care), "not taken: what comes with it, without it")
	check(host().load_save(good), "the good one is")


# ---------------------------------------------------------------------------
# Who may, and where

func test_lying_senders() -> void:
	var h: GameHost = at(3)
	drive_to_clinic(h)
	h._sim.add_person("dragan", "clinic")
	var before: String = JSON.stringify(h.to_save())
	for type: String in ["ask_stellan", "care_say", "mark_log", "set_copy", "stop_copy", "put_label", "invoice_care", "send_errand"]:
		var command: NetCommand = (load(NetCommand.TYPES[type]) as GDScript).new() as NetCommand
		equal(h.submit(command, GameHost.OWNER_ID, "dragan")["code"], "ONLY_PLAYER", type + " by somebody who works for us")
		equal(h.submit(command, GameHost.OWNER_ID + 1)["code"], "NOT_YOURS", type + " by another firm")
	for data: Dictionary in [{"type": "set_copy", "from": "k_rec", "to": "k_treat"}, {"type": "set_copy", "from": "k_rec", "to": "k_treat", "keeps": 1.5}, {"type": "set_copy", "from": 3, "to": "k_treat", "keeps": 1},
			{"type": "ask_stellan"}, {"type": "copy_now", "id": "1"}, {"type": "set_reach_ports", "device_id": "k_router", "from_id": 1, "to_id": 2, "ports": "all"}, {"type": "send_errand", "errand": "care_mill", "lines": {}},
			{"type": "put_label", "name": "x", "phone": 7}, {"type": "set_password", "device_id": null}]:
		check(NetCommand.from_dict(data) == null, "not a command: " + str(data))
	for one: Array in [[SetCopyCommand.new("k_treat", "k_rec", 1), "BAD_VALUE", "from"], [SetCopyCommand.new("k_rec", "k_xray", 1), "NOT_ALLOWED", "to"], [SetCopyCommand.new("k_rec", "k_card", 1), "BAD_VALUE", "to"],
			[SetCopyCommand.new("k_rec", "server", 14), "BAD_VALUE", "to"], [SetCopyCommand.new("k_rec", "k_treat", 999), "BAD_VALUE", "keeps"], [SetCopyCommand.new("k_rec", str(h._sim.hosting.machines()[0].id), 14), "BAD_VALUE", "to"],
			[StopCopyCommand.new(0), "NO_SUCH_COPY", "id"], [CopyNowCommand.new(7), "NO_SUCH_COPY", "id"], [TryCopyBackCommand.new(-1), "NO_SUCH_COPY", "id"],
			[InstallUpdateCommand.new("k_xray"), "NOT_ALLOWED", ""], [RestartPcCommand.new("k_xray"), "NOT_ALLOWED", ""], [InstallUpdateCommand.new("k_card"), "UNKNOWN_DEVICE", ""], [InstallUpdateCommand.new("k_rec", "a friend"), "BAD_VALUE", "from"],
			[InstallUpdateCommand.new("m_saw"), "NOT_THERE", ""], [InstallUpdateCommand.new("net:stranger"), "UNKNOWN_DEVICE", ""], [InstallUpdateCommand.new("k_guest"), "NOT_OURS", ""], [RestartPcCommand.new("nobody"), "UNKNOWN_DEVICE", ""],
			[SetPasswordCommand.new("s_box"), "NOT_THERE", ""], [SetPasswordCommand.new("k_rec"), "UNKNOWN_DEVICE", ""], [SetReachPortsCommand.new("k_router", 1, 2, []), "UNKNOWN_NET", ""], [SetReachPortsCommand.new("k_router", 1, 1, []), "UNKNOWN_NET", ""],
			[SetReachPortsCommand.new("k_switch", 1, 2, []), "UNKNOWN_DEVICE", ""], [SetPictureAddressCommand.new("192.168.1.20"), "NOT_NOW", ""], [AskStellanCommand.new("try"), "NOT_ON_THE_PHONE", ""],
			[CareSayCommand.new("stellan", "try"), "NOT_HERE", "who"], [CareSayCommand.new("tomas", "take"), "NOT_HERE", "who"], [CareSayCommand.new("eva", "copy/viktor"), "UNKNOWN_LINE", "line"], [CareSayCommand.new("eva", "copy/catch/think"), "UNKNOWN_LINE", "line"],
			[CareSayCommand.new("birgitta", "copy/done_you"), "UNKNOWN_LINE", "line"], [CareSayCommand.new("birgitta", "../eva/copy"), "UNKNOWN_LINE", "line"], [MarkLogCommand.new("1"), "NO_SUCH_LINE", "line_id"],
			[PutLabelCommand.new("", OURS), "EMPTY", "name"], [PutLabelCommand.new("x", ""), "EMPTY", "phone"], [PutLabelCommand.new("x".repeat(29), OURS), "TOO_LONG", "name"], [PutLabelCommand.new("x", "ring us"), "BAD_PHONE", "phone"], [PutLabelCommand.new("x", "- -"), "BAD_PHONE", "phone"],
			[InvoiceCareCommand.new("copy"), "NOT_THERE", ""], [SendErrandCommand.new("care_mill", ["update"]), "NOT_THERE", ""], [ReplyMailCommand.new("birgitta_disk", "yes"), "NOT_THERE", ""], [OrderItemCommand.new("disk_usb"), "NOT_THERE", ""]]:
		refused(h.submit(one[0]), one[1], "%s %s" % [(one[0] as NetCommand).type_name(), str((one[0] as NetCommand).to_dict())], one[2])
	equal(JSON.stringify(h.to_save()), before, "nothing has changed")
	go(h, "garage")
	refused(h.submit(ReplyMailCommand.new("birgitta_disk", "yes")), "NO_ANSWER", "a mail that needs no answer", "mail_id")
	refused(h.submit(InvoiceCareCommand.new("everything")), "NOTHING_TO_INVOICE", "a bill for everything", "kind")
	refused(h.submit(OrderItemCommand.new("disk_usb")), "NO_USE", "a disk for the garage", "item")
	refused(h.submit(SendErrandCommand.new("care_mill", ["update"])), "NO_SUCH_ERRAND", "an errand that is not on the hooks", "errand")
	h = at(5, "dragan")
	refused(h.submit(SendErrandCommand.new("care_mill", ["update", "sabotage"])), "BAD_VALUE", "a line of our own", "lines")
	refused(h.submit(SendErrandCommand.new("care_mill", ["update", "update"])), "BAD_VALUE", "the same line twice", "lines")
	refused(h.submit(SendErrandCommand.new("care_tomas", ["update"])), "NO_SUCH_ERRAND", "nobody else rings Tomas", "errand")
	refused(h.submit(SendErrandCommand.new("care_school", [])), "BAD_VALUE", "an empty paper", "lines")


func test_the_clinic_can_have_a_machine_from_the_third_evening() -> void:
	refused(at(2).submit(CreateMachineCommand.new("records", 128, 2, "barkbat", "192.168.1.77", "255.255.255.0", "", "clinic")), "UNKNOWN_CUSTOMER", "too early", "customer")
	var h: GameHost = at(3)
	var made: Dictionary = h.submit(CreateMachineCommand.new("records", 128, 2, "barkbat", "192.168.1.77", "255.255.255.0", "", "clinic"))
	check(str(made["code"]) != "UNKNOWN_CUSTOMER", "a machine for the clinic: " + str(made))
	if not bool(made["ok"]):
		# The server is full. Micke's machine is stopped and thrown away, which is nobody's advice.
		var old: String = str(h._sim.hosting.machines()[0].id)
		h.submit(SetMachinePowerCommand.new(old, false))
		h.submit(DeleteMachineCommand.new(old))
		made = does(h, CreateMachineCommand.new("records", 128, 2, "barkbat", "192.168.1.77", "255.255.255.0", "", "clinic"))
	equal(CopyWork.kind_of(h._sim, str(made.get("machine_id", "")), 14), "copy_many", "the copies can go there")
	reloaded(h)
	end_day(h)
	Guide.step(h.get_state())


# ---------------------------------------------------------------------------
# Evening 1

func at_the_clinic(evening: int = 1) -> GameHost:
	var h: GameHost = at(evening)
	if evening == 1:
		does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	return h


func tries_it(h: GameHost) -> Array:
	var reply: Dictionary = does(h, AskStellanCommand.new("try"))
	check(not str(reply["text"]).contains("{"), "his words are filled in: " + str(reply["text"]))
	return [reply["tried"], reply["connect"]["code"]]


func test_stellan_gets_in_only_when_the_answer_finds_its_way_back() -> void:
	var h: GameHost = at_the_clinic()
	tries_it(h)
	equal(c(h)["door"]["tried"], "waiting", "nothing lets him in")
	equal(tries_it(h)[0], "waiting_again", "and the second time")
	check((c(h)["lines"]["stellan"] as Array).has("router") and not (c(h)["lines"]["stellan"] as Array).has("router_made"), "there is no rule")
	let_in(h, {"from": "192.0.2.150"})
	check((c(h)["lines"]["stellan"] as Array).has("router_made"), "there is a rule")
	equal(c(h)["door"]["open_to"], "one", "he gets there, although no answer comes")
	equal(tries_it(h)[1], "NO_RETURN_ROUTE", "it arrives, and the X-ray computer has no gateway")
	check(int(c(h)["door"]["served"]) < 0 and not (c(h)["done"] as Dictionary).has("xray"), "that does not count")
	give_gateway(h, str(device(h, "k_treat")["gateway"]))
	equal(tries_it(h), ["in", "OK"], "now he is in")
	equal((c(h)["done"] as Dictionary).get("xray", -1), firm(h)["day"], "the evening's job is done")
	equal(c(h)["lines"].get("stellan", []), [], "he has rung off")
	refused(h.submit(AskStellanCommand.new("try")), "NOT_ON_THE_PHONE", "he has rung off")
	check(str(say(h, "eva", "xray/you_served")["text"]).contains("black"), "Eva sees the difference")


func test_another_port_and_anybody() -> void:
	var h: GameHost = at_the_clinic()
	give_gateway(h, str(device(h, "k_treat")["gateway"]))
	var way: Array[String] = way_in(h)
	equal(way, ["k_air", "k_router"], "two routers in a row")
	does(h, AddRuleCommand.new(way[0], rule(59000, str(device(h, way[1])["ports"]["wan"]["ip"]), {"to_port": 5900})))
	equal(c(h)["door"]["other_port"], 0, "only half of the way is open")
	does(h, AddRuleCommand.new(way[1], rule(5900, address(h, "k_xray"))))
	equal([c(h)["door"]["other_port"], c(h)["door"]["open_to"]], [59000, "anybody"], "the port to tell him, and who gets there")
	equal(tries_it(h)[0], "waiting", "he uses the one in the book")
	check(str(does(h, AskStellanCommand.new("port"))["text"]).contains("59000"), "he repeats it")
	equal(tries_it(h)[0], "in", "and gets in")


func test_he_drives() -> void:
	var h: GameHost = at_the_clinic()
	does(h, AskStellanCommand.new("drive"))
	refused(h.submit(AskStellanCommand.new("try")), "UNKNOWN_LINE", "he waits for yes or no", "line")
	does(h, AskStellanCommand.new("drive/no"))
	does(h, AskStellanCommand.new("drive"))
	check(bool(does(h, AskStellanCommand.new("drive/yes"))["ends"]), "he rings off")
	equal(str(GameDate.of(int(c(h)["door"]["drives"]))["text"]), "Thursday 4 September", "the day he comes")
	say(h, "eva", "xray/you_drives")
	come_to(h, "log")
	equal(c(h)["door"]["open_to"], "", "nothing is open")


# ---------------------------------------------------------------------------
# Evenings 2 to 5

func test_micke_and_who_gets_in_to_his_machine() -> void:
	var h: GameHost = at(2)
	equal([c(h)["micke"]["home"], c(h)["micke"]["work"], c(h)["micke"]["stranger"]], [true, true, true], "his port is open to anybody")
	for line: String in ["up", "password", "change"]:
		say(h, "micke", line)
	equal(c(h)["micke"]["new_password"], false, "not the same evening")
	end_day(h)
	equal(c(h)["micke"]["new_password"], true, "from the day after")
	check(not c(h).has("password") and not JSON.stringify(c(h)["log"]).contains("password"), "the log knows nothing of it")


func test_the_label() -> void:
	var h: GameHost = at_the_clinic(3)
	for typed: Array in [[OURS, true], ["0701740641", true], ["070-174 06 42", false]]:
		does(h, PutLabelCommand.new("Lada", typed[0]))
		equal([c(h)["label"]["phone"], c(h)["label_right"]], typed, "the label as it was typed")


func test_shut_in_is_what_arrives() -> void:
	var h: GameHost = at(5)
	drive_to_clinic(h)
	check(bool(c(h)["alone"]), "it is shut in")
	for from: String in ["k_rec", "k_card"]:
		equal(h._sim.connect_port(from, Ip.parse("192.168.1.21"), 104)["code"], "OK", "%s may ask for pictures" % from)
	var no: int = int(does(h, AddRuleCommand.new("k_r5", rule(445, "192.168.77.20")))["rule_id"])
	check(not bool(c(h)["alone"]), "its shared files are open")
	equal((c(h)["gets_at"] as Array).map(func(one: Dictionary) -> String: return one["from"] + " " + one["ask"]), ["k_rec 445", "k_card 445", "k_treat 445"], "who gets there. Zeb is behind another router")
	does(h, RemoveRuleCommand.new("k_r5", no))
	# Without a gateway no answer comes, and it has still arrived.
	no = int(does(h, AddRuleCommand.new("k_r5", rule(6000, "192.168.77.20", {"to_port": 5900})))["rule_id"])
	does(h, SetPcAddressCommand.new("k_xray", "192.168.77.20", "255.255.255.0", ""))
	check((c(h)["gets_at"] as Array).any(func(one: Dictionary) -> bool: return one["ask"] == "6000" and not bool(one["answers"])), "it arrives without an answer")
	check(not bool(c(h)["pictures_work"]), "and the pictures do not come")
	does(h, SetPcAddressCommand.new("k_xray", "192.168.77.20", "255.255.255.0", "192.168.77.1"))
	does(h, RemoveRuleCommand.new("k_r5", no))
	check(bool(c(h)["alone"]), "shut in again")
	does(h, SetPictureAddressCommand.new("192.168.1.20"))
	check(not bool(c(h)["pictures_work"]) and not bool(c(h)["alone"]), "the program asks where nothing is")
	refused(h.submit(SetPictureAddressCommand.new("the X-ray computer")), "BAD_IP", "no address", "ip")
	does(h, SetPictureAddressCommand.new("192.168.1.21"))
	# From the street, by both routers and through the wall.
	does(h, AddRuleCommand.new("k_air", rule(5900, str(device(h, "k_router")["ports"]["wan"]["ip"]))))
	does(h, AddRuleCommand.new("k_router", rule(5900, "192.168.1.21")))
	check(bool(c(h)["alone"]), "it stops at the wall")
	does(h, AddRuleCommand.new("k_r5", rule(5900, "192.168.77.20", {"from": "192.0.2.213"})))
	equal((c(h)["street"] as Array).map(func(one: Dictionary) -> String: return one["from"]), ["net:stranger"], "somebody nobody knows gets there")
	check((c(h)["gets_at"] as Array).is_empty() and not bool(c(h)["alone"]), "that is not shut in, although nobody inside gets there")


func test_other_numbers_on_the_same_cables_do_not_shut_it_in() -> void:
	var h: GameHost = at_the_clinic(4)
	does(h, SetPcAddressCommand.new("k_xray", "192.168.77.20", "255.255.255.0", ""))
	check((c(h)["gets_at"] as Array).any(func(one: Dictionary) -> bool: return one["from"] == "k_rec" and one["way"] == "cable"), "they share the switch")
	unplug(h, "k_xray/eth0")
	check((c(h)["gets_at"] as Array).is_empty() and not bool(c(h)["alone"]), "without its cable nothing gets there, and no pictures come")


func test_the_school() -> void:
	var h: GameHost = at(5)
	var room: Array = firm(h)["school"]["room"]
	equal(room.filter(func(one: Dictionary) -> bool: return not bool(one["ok"])).map(func(one: Dictionary) -> String: return one["id"]), ["s_pc01", "s_pc02", "s_pc03", "s_pc04"], "the front row has no internet")
	equal(c(h)["school"]["how"], "range", "by what the box hands out")
	equal((c(h)["school_page"] as Array).size(), 12, "whoever has an address gets to the page")
	go(h, "school")
	var was: Dictionary = c(h)["school"]
	equal([was["before_first"], was["odd_first"], was["title"]], ["192.168.10.100", "192.168.10.137", "WELCOME TO MATHS PRISON"], "what he changed")
	does(h, SetDhcpCommand.new("s_box", true, was["before_first"], was["before_last"]))
	equal([int(firm(h)["school"]["now"]), firm(h)["school"]["can_ask"]], [12, ["s_pc01", "s_pc02", "s_pc03", "s_pc04"]], "the front row has not asked again")
	let_one_ask(h)
	equal([int(firm(h)["school"]["now"]), firm(h)["school"]["can_ask"]], [16, []], "all sixteen")
	equal(paper(h, "care_school"), "open", "and all sixteen get to the page")
	say(h, "agneta", "prison/you_done")
	check((c(h)["lines"]["agneta"] as Array).has("prison/still_open"), "it would happen again")
	does(h, SetPasswordCommand.new("s_box"))
	refused(h.submit(SetPasswordCommand.new("s_box")), "ALREADY", "it has one already")
	equal([paper(h, "care_school"), (c(h)["school_page"] as Array).size()], ["done", 0], "now it is done")
	check((c(h)["lines"]["agneta"] as Array).has("prison/own_password"), "she is told how")


func paper(h: GameHost, id: String) -> String:
	for one: Dictionary in firm(h)["errands"]["papers"]:
		if str(one["id"]) == id:
			check(not str(one["text"]).contains("{") and not str(one["if_it_waits"]).contains("{"), "the paper is filled in: " + str(one["text"]))
			return str(one["state"])
	return ""


func test_tomas_and_the_old_way_in() -> void:
	var h: GameHost = at(5)
	equal([paper(h, "care_school"), paper(h, "care_mill"), paper(h, "care_tomas")], ["open", "open", "open"], "three papers")
	for one: Dictionary in firm(h)["errands"]["papers"]:
		if str(one["id"]) == "care_tomas":
			var home: String = str(firm(h)["customers"]["tomas"]["home"])
			check(home != "" and str(one["text"]).contains("Tomas's address is %s." % home), "his paper has the address the rule is for: " + str(one["text"]))
			check(str(one["text"]).length() <= 240, "and it fits on the paper: %d" % str(one["text"]).length())
	var room: int = int(firm(h)["errands"]["left"])
	say(h, "tomas", "old")
	equal(int(firm(h)["errands"]["left"]), room - 1, "the call takes the room of half an errand")
	say(h, "tomas", "new")
	equal(int(firm(h)["errands"]["left"]), room - 1, "one call, however much is said")
	var kept: Array = device(h, "router5")["rules"]
	for one: Dictionary in kept:
		if int(one["port"]) == 22 and str(one["from"]) != "any":
			does(h, RemoveRuleCommand.new("router5", int(one["id"])))
	equal(paper(h, "care_tomas"), "done", "the old rule is gone and the new one is there")
	check((c(h)["lines"]["tomas"] as Array).has("gone"), "he can be told so")
	h = reloaded(h)
	end_day(h)
	check((firm(h)["customers"]["tomas"]["trouble"] as Dictionary).is_empty(), "he does not miss it: " + str(firm(h)["customers"]["tomas"]["trouble"]))


func test_the_yellow_box_goes_when_the_computer_is_up_to_date() -> void:
	var h: GameHost = at(5)
	h._sim.dev("m_saw").patch = 1
	h._sim.dev("m_saw").restart = true
	h._sim.after_command("restart_pc")
	equal([c(h)["yellow_box"], paper(h, "care_mill")], [true, "open"], "it waits for a restart")
	h._sim.dev("m_saw").restart = false
	h._sim.after_command("restart_pc")
	equal([c(h)["yellow_box"], paper(h, "care_mill")], [false, "done"], "it is gone")


## Every line that can be said on any evening has an answer, and nothing in it is left unfilled.
func test_every_line_has_an_answer() -> void:
	for evening: int in [1, 2, 3, 4, 5]:
		for place: String in ["garage", "clinic", "mill", "school"]:
			if evening == 1 and place != "clinic" or evening != 5 and place in ["mill", "school"]:
				continue
			var h: GameHost = at_the_clinic(evening) if place == "clinic" else at(evening)
			go(h, place)
			if evening == 3:
				care_of(h).old_page = int(firm(h)["day"])
			for _turn: int in 40:
				var all: Dictionary = c(h)["lines"]
				var fresh: Array = []
				for who: String in all:
					for line: String in all[who]:
						if not (c(h)["said"] as Array).has(who + "/" + line) and line != "try":
							fresh.append([who, line])
				if fresh.is_empty():
					break
				var one: Array = fresh[0]
				var command: NetCommand = AskStellanCommand.new(one[1]) if one[0] == "stellan" else CareSayCommand.new(one[0], one[1])
				var reply: Dictionary = h.submit(command)
				if str(reply["code"]) == "DAY_FULL":
					break
				check(bool(reply["ok"]) and reply["text"] is Array and not (reply["text"] as Array).is_empty(), "%s answers %s: %s" % [one[0], one[1], str(reply)])
				check(not str(reply["text"]).contains("{") and not str(reply["text"]).contains("null"), "%s's answer to %s is filled in: %s" % [one[0], one[1], str(reply["text"])])
