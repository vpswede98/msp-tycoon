extends "res://tests/case_site.gd"
## The commands for equipment that stands somewhere else than in the garage, and senders that lie.

func _go(h: GameHost, place: String) -> Dictionary:
	return h.submit(GoCommand.new(place))


## Whoever goes is let in: a Monday, early enough.
func _on_a_monday(h: GameHost) -> void:
	while GameDate.weekday_of(int(firm(h)["day"])) != 0:
		end_day(h)


func test_every_command_has_its_place() -> void:
	for type: String in NetCommand.TYPES:
		var lists: int = [PlaceRules.WITH_CABLE, PlaceRules.WITH_ORDER, PlaceRules.AT_DESK, PlaceRules.IN_GARAGE, PlaceRules.ANYWHERE].filter(func(list: PackedStringArray) -> bool: return list.has(type)).size()
		equal(lists + int(PlaceRules.AT_DEVICE.has(type)) + int(PlaceRules.AT_SCREEN.has(type)), 1, type + " is in one list")
		if PlaceRules.AT_DEVICE.has(type):
			check((load(NetCommand.TYPES[type]).new() as NetCommand).to_dict().has(PlaceRules.AT_DEVICE[type]), type + " names the device")


func test_the_new_commands_travel() -> void:
	for original: NetCommand in [GoCommand.new("clinic"), SwapDeviceCommand.new(3), SaveSettingsCommand.new("k_air"), SetPcAutoCommand.new("k_rec"),
			SetCardMachineCommand.new(false, "192.168.1.31", "255.255.255.0", "192.168.1.1"), OrderFibreCommand.new("foretag", "office"), OrderFibreCommand.new("foretag")]:
		var data: Dictionary = JSON.parse_string(JSON.stringify(original.to_dict())) as Dictionary
		var back: NetCommand = NetCommand.from_dict(data)
		check(back != null, original.type_name() + " is read")
		equal(back.to_dict(), original.to_dict(), original.type_name() + " is the same")
		equal(host().submit(back, 2)["code"], "NOT_YOURS", original.type_name() + " from another player")
	check(not OrderFibreCommand.new("foretag").to_dict().has("site"), "the garage's line is ordered as before")
	equal(NetCommand.from_dict({"type": "go", "place": 3}), null, "a place is a word")
	refused(host().submit(NetCommand.from_dict({"type": "order_fibre", "plan_id": "foretag", "site": 7})), "NOT_OURS", "a line to a number", "site")


func test_going_there_and_back() -> void:
	var h: GameHost = at("after")
	refused(_go(h, "clinic"), "UNKNOWN_PLACE", "nobody has phoned", "place")
	refused(_go(h, "garage"), "ALREADY_THERE", "here already", "place")
	h._sim.put_in_place("clinic")
	_on_a_monday(h)
	var clock: int = int(firm(h)["clock"])
	equal(_go(h, "clinic")["ok"], true, "on a Monday")
	equal([h.get_state()["place"]["at"], int(firm(h)["clock"]) - clock], ["clinic", 15], "a quarter of an hour's drive")
	reloaded(h)
	end_day(h)
	equal(h.get_state()["place"]["at"], "garage", "every evening begins in the garage")
	_go(h, "clinic")
	equal(_go(h, "garage")["ok"], true, "and back the same evening")


func test_when_nobody_is_there() -> void:
	var h: GameHost = at("after")
	h._sim.put_in_place("clinic")
	_on_a_monday(h)
	for day: int in 4:
		end_day(h)
	var shut: Dictionary = _go(h, "clinic")
	refused(shut, "PLACE_CLOSED", "Friday evening", "place")
	var opens: int = int(Sites.opens(h._sim, "clinic")["day"])
	check(str(shut["text"]).contains(str(GameDate.of(opens)["text"])), "it says which day: " + str(shut["text"]))
	while int(firm(h)["day"]) < opens:
		end_day(h)
	equal(_go(h, "clinic")["ok"], true, "and that day it is open")
	_go(h, "garage")
	h._sim.firm.clock = 20 * 60 - 15
	refused(_go(h, "clinic"), "PLACE_CLOSED", "too late to be there before eight", "place")
	h._sim.firm.clock = 20 * 60 - 16
	equal(_go(h, "clinic")["ok"], true, "just in time")


func test_nothing_is_done_from_somewhere_else() -> void:
	var h: GameHost = at("after")
	h._sim.put_in_place("clinic")
	for command: NetCommand in [SetDhcpCommand.new("k_air", false), SaveSettingsCommand.new("k_air"), SetPcAutoCommand.new("k_rec"), PingCommand.new("k_rec", "192.168.0.1"),
			SetPcAddressCommand.new("k_rec", "192.168.1.30", "255.255.255.0"), AddRuleCommand.new("k_router", rule(104, "192.168.1.20")),
			ConnectCableCommand.new("k_panel/c4", "k_switch/20"), SetInternetCommand.new("k_air", "auto")]:
		var reply: Dictionary = h.submit(command)
		refused(reply, "NOT_THERE", command.type_name() + " from the garage")
		check(str(reply["text"]).contains("the clinic"), "it says where to go")
	refused(h.submit(SetCardMachineCommand.new(true)), "NO_CARD_MACHINE", "none in the garage")
	h._sim.place = "clinic"
	for command: NetCommand in [SetDhcpCommand.new("router5", false), PingCommand.new("pc1", "192.168.1.1"), DisconnectCableCommand.new(cable_in(h, "pc1/eth0")),
			SetPowerCommand.new(false), DeleteMachineCommand.new("vm1"), OrderItemCommand.new("s8"), AskCustomerCommand.new("zeb"), SetRouterPortCommand.new("eth0", "10.0.0.1", "255.255.255.0")]:
		refused(h.submit(command), "NOT_THERE", command.type_name() + " from the clinic")
	equal(h.submit(NoteSeenCommand.new("a_note"))["code"] == "NOT_THERE", false, "a note is read anywhere")


func test_no_cable_between_two_places() -> void:
	var h: GameHost = at("after")
	h._sim.put_in_place("clinic")
	var free: String = str(Guide.free_ports(h.get_state(), "switch")[0])
	for place: String in ["garage", "clinic"]:
		h._sim.place = place
		refused(h.submit(ConnectCableCommand.new(free, "k_switch/20")), "NOT_THERE", "from " + place)
		refused(h.submit(ConnectCableCommand.new("k_switch/20", free)), "NOT_THERE", "from %s, the other way round" % place)


func test_what_is_not_a_cable() -> void:
	var h: GameHost = clinic()
	refused(h.submit(DisconnectCableCommand.new(cable_in(h, "k_air/air"))), "WIRELESS", "pulling the wireless")
	refused(h.submit(ConnectCableCommand.new("k_air/air", "k_switch/20")), "WIRELESS", "a cable in the wireless")
	for command: NetCommand in [PingCommand.new("k_guest", "192.168.1.20"), ConnectCableCommand.new("k_guest/wlan", "k_switch/20"), SetPcAutoCommand.new("k_guest")]:
		refused(h.submit(command), "NOT_OURS", command.type_name() + " on somebody else's laptop")
	refused(h.submit(ConnectCableCommand.new("k_panel/c5", "k_panel/c5")), "SAME_DEVICE", "both ends in one socket")


func test_from_socket_to_socket() -> void:
	# A cable between two sockets in the cupboard takes the reception on to the waiting room.
	var h: GameHost = clinic()
	does(h, SetDhcpCommand.new("k_air", false))
	for end: String in ["k_treat/eth0", "k_panel/c4", "k_panel/r4"]:
		unplug(h, end)
	does(h, ConnectCableCommand.new("k_panel/c4", "k_panel/c5"))
	does(h, ConnectCableCommand.new("k_panel/r4", "k_desk/8"))
	does(h, ConnectCableCommand.new("k_panel/r5", "k_treat/eth0"))
	equal(ping(h, "k_treat", "192.168.1.1")["code"], "OK", "through both walls")
	unplug(h, "k_panel/c4")
	check(ping(h, "k_treat", "192.168.1.1")["code"] != "OK", "and not without it")
	does(h, ConnectCableCommand.new("k_panel/c4", "k_panel/c5"))
	reloaded(h)


func test_saving_on_the_page() -> void:
	var h: GameHost = clinic()
	does(h, SetDhcpCommand.new("k_air", false))
	equal(device(h, "k_air")["unsaved"], true, "not saved")
	does(h, SaveSettingsCommand.new("k_air"))
	equal(device(h, "k_air")["unsaved"], false, "saved")
	h._sim.restart_site("clinic", 400)
	equal(device(h, "k_air")["dhcp"]["on"], false, "and remembered")
	for device_id: String in ["k_router", "k_switch"]:
		var reply: Dictionary = h.submit(SaveSettingsCommand.new(device_id))
		refused(reply, "SAVES_ITSELF", device_id)
		check(str(reply["text"]).contains("as soon as it is made"), "with that reason")
	refused(h.submit(SaveSettingsCommand.new("k_rec")), "SAVES_ITSELF", "a PC")
	refused(h.submit(SaveSettingsCommand.new("k_r8")), "UNKNOWN_DEVICE", "one that is not there")


func test_asking_or_typed_in() -> void:
	var h: GameHost = clinic()
	refused(h.submit(SetPcAutoCommand.new("k_rec")), "ALREADY_AUTO", "it asks already")
	pc(h, "k_rec", "192.168.1.30", "255.255.255.0", "192.168.1.1")
	equal(device(h, "k_rec")["auto"], false, "typed in")
	does(h, SetPcAutoCommand.new("k_rec"))
	equal([device(h, "k_rec")["auto"], address(h, "k_rec")], [true, "192.168.0.100"], "asking again")
	refused(h.submit(SetPcAutoCommand.new("k_xray")), "TYPED_IN_ONLY", "the X-ray computer")
	refused(h.submit(SetPcAutoCommand.new("k_card")), "UNKNOWN_DEVICE", "the card machine is no PC")
	refused(h.submit(SetPcAddressCommand.new("k_card", "192.168.1.31", "255.255.255.0")), "UNKNOWN_DEVICE", "nor is it set like one")


func test_the_card_machine() -> void:
	var h: GameHost = clinic()
	does(h, SetCardMachineCommand.new(false, "192.168.1.31", "255.255.255.0", "192.168.1.1"))
	equal([device(h, "k_card")["auto"], address(h, "k_card")], [false, "192.168.1.31"], "typed in")
	check(bool((judged(h)["needs"] as Array)[3]["ok"]), "it is in contact")
	refused(h.submit(SetCardMachineCommand.new(false, "", "", "")), "BAD_ADDRESS", "nothing typed in", "ip")
	refused(h.submit(SetCardMachineCommand.new(false, "192.168.1.300", "255.255.255.0", "")), "BAD_ADDRESS", "no such number", "ip")
	refused(h.submit(SetCardMachineCommand.new(false, "192.168.1.31", "255.0.255.0", "")), "BAD_MASK", "no such mask", "mask")
	refused(h.submit(SetCardMachineCommand.new(false, "192.168.1.31", "255.255.255.0", "192.168.7.1")), "GATEWAY_OFF_NETWORK", "a gateway it cannot reach", "gateway")
	equal(address(h, "k_card"), "192.168.1.31", "a refusal changes nothing")
	does(h, SetCardMachineCommand.new(true))
	equal([device(h, "k_card")["auto"], address(h, "k_card")], [true, "192.168.0.101"], "asking")


func test_a_box_brought_along() -> void:
	var h: GameHost = at("after")
	h._sim.put_in_place("clinic")
	var order: int = int(h._sim.order_item("r8", "clinic")["order_id"])
	refused(h.submit(SwapDeviceCommand.new(order)), "NOT_THERE", "from the garage")
	h._sim.place = "clinic"
	refused(h.submit(SwapDeviceCommand.new(order)), "NOT_ARRIVED", "it is still at the shop")
	refused(h.submit(PlaceDeviceCommand.new(order)), "NOT_ARRIVED", "nor put anywhere")
	while str(h._sim.firm.order_info(order)["state"]) == "ordered":
		end_day(h)
	h._sim.place = "clinic"
	var before: Dictionary = device(h, "k_router")
	equal(does(h, SwapDeviceCommand.new(order))["device_id"], "k_router", "in the old one's place")
	var after: Dictionary = device(h, "k_router")
	equal([after["model"], after["lan"], after["wan"], after["ports"]["lan1"]["peer"]], ["r8", before["lan"], before["wan"], "k_switch/1"], "settings and cables as before")
	refused(h.submit(SwapDeviceCommand.new(order)), "ALREADY_PLACED", "once")
	refused(h.submit(PlaceDeviceCommand.new(order)), "ALREADY_PLACED", "in one place")
	refused(h.submit(SwapDeviceCommand.new(999)), "UNKNOWN_ORDER", "no such order")
	does(h, GoCommand.new("garage"))  # the whole way: a router is called by its place only when it stands somewhere else
	refused(h.submit(ReturnItemCommand.new(order)), "NO_RETURN", "in use at the customer's")
	reloaded(h)


func test_a_box_put_next_to_the_old_one() -> void:
	var h: GameHost = clinic()
	var order: int = brought(h, "r8")
	equal(does(h, PlaceDeviceCommand.new(order))["device_id"], "k_r8", "a router of its own")
	equal([device(h, "k_router")["model"], device(h, "k_r8")["model"]], ["r5", "r8"], "both are there")
	does(h, ConnectCableCommand.new("k_r8/lan1", "k_switch/20"))
	var attics: int = Sites.bring_old_router(h._sim, "clinic")
	refused(h.submit(SwapDeviceCommand.new(attics)), "NOTHING_TO_SWAP", "the old one is no better")
	does(h, PlaceDeviceCommand.new(attics))
	does(h, GoCommand.new("garage"))
	refused(h.submit(ReturnItemCommand.new(attics)), "NO_RETURN", "our own")
	reloaded(h)


func test_the_drawing_has_the_box_that_took_over() -> void:
	var h: GameHost = clinic()
	does(h, PlaceDeviceCommand.new(brought(h, "s24v")))
	does(h, ConnectCableCommand.new("k_router/lan2", "k_s24v/1"))
	for id: String in ["k_switch", "k_s24v"]:
		does(h, LookCommand.new(id))
	var drawn: Callable = func() -> Array:
		var sheet := SketchSheet.new()
		sheet.lay_out("clinic", h.get_state())
		var texts: Array = sheet.words_on_it().map(func(word: Dictionary) -> String: return str(word["text"]))
		sheet.free()
		return [texts.has("Tallnet S24"), texts.has("Tallnet S24V")]
	equal(drawn.call(), [true, true], "both have cables, and both are drawn")
	for cable: Dictionary in h.get_state()["cables"]:
		if str(cable["a"]).begins_with("k_switch/") or str(cable["b"]).begins_with("k_switch/"):
			does(h, DisconnectCableCommand.new(int(cable["id"])))
	equal(drawn.call(), [false, true], "the old one has none left, and is off the drawing")


func test_what_is_for_the_garage_stays_there() -> void:
	var h: GameHost = host()
	online(h, "foretag", "auto")
	h._sim.put_in_place("clinic")
	var order: int = h._sim.firm.owned_order("router")
	h._sim.place = "clinic"
	refused(h.submit(PlaceDeviceCommand.new(order)), "NOT_THERE", "the garage's router at the clinic")
	refused(h.submit(SwapDeviceCommand.new(order)), "NOT_THERE", "nor instead of theirs")
	h._sim.place = "garage"
	equal(bool(h.submit(SwapDeviceCommand.new(order))["ok"]), false, "nothing is swapped like that in the garage")


func test_a_line_of_our_own() -> void:
	var h: GameHost = at("after")
	refused(h.submit(OrderFibreCommand.new("foretag", "office")), "NOT_OURS", "a place nobody has heard of", "site")
	h._sim.put_in_place("office")
	refused(h.submit(OrderFibreCommand.new("foretag", "office")), "NOT_OURS", "not rented", "site")
	h._sim.put_in_place("clinic")
	refused(h.submit(OrderFibreCommand.new("foretag", "clinic")), "NOT_OURS", "the clinic's is the clinic's", "site")
	h._sim.firm.rented.append("office")
	refused(h.submit(OrderFibreCommand.new("nonsense", "office")), "UNKNOWN_PLAN", "no such plan", "plan")
	does(h, OrderFibreCommand.new("foretag", "office"))
	var again: Dictionary = h.submit(OrderFibreCommand.new("foretag", "office"))
	refused(again, "ALREADY_ORDERED", "once is enough")
	check(str(again["text"]).contains(str(GameDate.of(int(firm(h)["lines"]["office"]["day"]))["text"])), "it says when")
	end_day(h)
	refused(h.submit(OrderFibreCommand.new("foretag", "office")), "ALREADY_INSTALLED", "it is in")
	refused(h.submit(OrderFibreCommand.new("foretag")), "ALREADY_INSTALLED", "and so is the garage's")


func test_not_in_the_middle_of_the_night() -> void:
	var h: GameHost = at("closed")
	h._sim.put_in_place("clinic")
	end_day(h)
	check(h._sim.firm.night_call.is_on(), "the power is out")
	refused(_go(h, "clinic"), "NIGHT", "the clinic")
	refused(h.submit(SwapDeviceCommand.new(1)), "NIGHT", "swapping boxes")


func test_every_refusal_has_words() -> void:
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/command_errors.json")) as Dictionary
	for key: String in ["NOT_THERE", "ORDER_ELSEWHERE", "AT_OUR_DESK", "IN_THE_GARAGE", "NOT_OURS", "UNKNOWN_PLACE", "ALREADY_THERE", "PLACE_CLOSED", "NOTHING_TO_SWAP",
			"NO_RETURN_SITE", "NO_RETURN_OURS", "SAVES_ITSELF", "NOTHING_TO_SAVE", "ALREADY_AUTO", "TYPED_IN_ONLY", "NO_CARD_MACHINE", "WIRELESS_NO_SOCKET", "WIRELESS_NO_CABLE",
			"LINE_NOT_OURS", "LINE_ALREADY_ORDERED", "LINE_ALREADY_IN", "OVERLAPS_BOTH_SIDES"]:
		check(str(texts.get(key, "")).length() > 15, "words for " + key)
