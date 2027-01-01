extends "res://tests/case.gd"
## The commands of getting online as data: each can be sent, logged and replayed.


func _all() -> Array[NetCommand]:
	return [
		OrderFibreCommand.new("villa"),
		ChangePlanCommand.new("foretag"),
		OrderItemCommand.new("r5g"),
		ReturnItemCommand.new(3),
		PlaceDeviceCommand.new(2),
		StoreDeviceCommand.new("router"),
		EndDayCommand.new(),
		EndDayCommand.new(14),
		SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"),
		SetInternetCommand.new("router5", "fixed", "203.0.113.58", "255.255.255.0", "203.0.113.1"),
		SetInternetCommand.new("router5", "auto"),
		SetNatCommand.new("router5", false),
		SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1", "198.51.100.53"),
		PingCommand.new("pc1", "stadsnat.example"),
		LookupCommand.new("pc1", "stadsnat.example"),
		NoteSeenCommand.new("isp_leaflet"),
		ResetCommand.new(),
	]


func test_commands_survive_a_round_trip() -> void:
	var types: Dictionary = {}
	for original: NetCommand in _all():
		var data: Dictionary = original.to_dict()
		types[str(data["type"])] = true
		check(NetCommand.TYPES.has(str(data["type"])), original.type_name() + " is registered")
		var as_json: Dictionary = JSON.parse_string(JSON.stringify(data)) as Dictionary
		var copy: NetCommand = NetCommand.from_dict(as_json)
		check(copy != null, original.type_name() + " can be rebuilt")
		if copy != null:
			equal(copy.to_dict(), data, original.type_name() + " round trip, through JSON")
	for type: String in ["order_fibre", "change_plan", "order_item", "return_item", "place_device", "store_device", "end_day",
			"set_router_lan", "set_internet", "set_nat", "lookup", "note_seen"]:
		check(types.has(type), type + " is in the list above")
	for type: String in NetCommand.TYPES:
		check(ResourceLoader.exists(str(NetCommand.TYPES[type])), "the script for %s exists" % type)


func test_values_are_trimmed() -> void:
	var lan_command := SetRouterLanCommand.new("router5", " 192.168.1.1 ", " 255.255.255.0")
	equal([lan_command.ip, lan_command.mask], ["192.168.1.1", "255.255.255.0"], "inside address")
	var internet_command := SetInternetCommand.new("router5", "fixed", " 203.0.113.58", "255.255.255.0 ", " 203.0.113.1 ")
	equal([internet_command.ip, internet_command.mask, internet_command.gateway], ["203.0.113.58", "255.255.255.0", "203.0.113.1"], "internet side")
	equal(LookupCommand.new("pc1", " stadsnat.example ").name, "stadsnat.example", "a name")
	equal(SetPcAddressCommand.new("pc1", "1.2.3.4", "255.0.0.0", "", " 198.51.100.53 ").dns, "198.51.100.53", "a DNS server")


func test_another_player_cannot_spend_the_money() -> void:
	var h: GameHost = host()
	for command: NetCommand in _all():
		refused(h.submit(command, 2), "NOT_YOURS", command.type_name() + " from player 2")
	equal(h.get_state(), host().get_state(), "nothing changed")
	equal(h.get_log(), [] as Array[Dictionary], "and nothing was logged")


func test_refused_commands_change_nothing_and_are_not_logged() -> void:
	var h: GameHost = host()
	online(h)
	var before: Dictionary = h.get_state()
	var logged: int = h.get_log().size()
	var signals: Array[int] = []
	h.state_changed.connect(func(_state: Dictionary) -> void: signals.append(1))
	var bad: Array[NetCommand] = [
		OrderFibreCommand.new("bas"), ChangePlanCommand.new("foretag"), OrderItemCommand.new("r5g"), ReturnItemCommand.new(9),
		PlaceDeviceCommand.new(1), StoreDeviceCommand.new("switch"), EndDayCommand.new(3),
		SetRouterLanCommand.new("router5", "203.0.113.9", "255.255.255.0"),
		SetInternetCommand.new("router5", "fixed", "192.168.1.9", "255.255.255.0", "192.168.1.1"),
		SetNatCommand.new("switch8", true), LookupCommand.new("pc1", "nodot"), NoteSeenCommand.new("No"),
		PingCommand.new("pc1", "nodot"), SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0", "", "x"),
	]
	for command: NetCommand in bad:
		check(not bool(h.submit(command)["ok"]), command.type_name() + " is refused here")
	equal(h.get_state(), before, "the state is untouched")
	equal(h.get_log().size(), logged, "the log is untouched")
	equal(signals.size(), 0, "nobody was told of a change")


## These end with a whole sentence from somewhere else, full stop and all: key -> what is put in last.
const END_IN_ANOTHER: Dictionary = {"WATCH_NOBODY_ASKS": "{why}", "WATCH_SERVER_SHUT_IN": "{check}"}


## {why} is one of the WATCH_ sentences below, and {check} is the "plain" of a ping that did not get there. In a result code {why} is the "plain"
## of the loop, which is looked at here as well.
func test_what_is_put_in_last_ends_the_sentence() -> void:
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/command_errors.json")) as Dictionary
	for key: String in END_IN_ANOTHER:
		check(str(texts[key]).ends_with(". " + str(END_IN_ANOTHER[key])), key + " has nothing after what is put in")
	for key: String in ["WATCH_SERVER_GONE", "WATCH_SERVER_OFF", "WATCH_OFFICE_OUT"]:
		check(str(texts[key]).ends_with("."), key + " is a whole sentence")
	var codes: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/result_codes.json")) as Dictionary)["codes"]
	var seen: int = 0
	for code: String in codes:
		for key: String in codes[code]:
			if key != "plain" and not key.begins_with("plain_"):
				continue
			seen += 1
			var text: String = str(codes[code][key])
			check(text.ends_with(".") or text.ends_with(". {reason}") or text.ends_with(". {why}"), "%s of %s is a whole sentence: %s" % [key, code, text])
	check(seen > 30, "they were looked at: %d" % seen)


func test_every_new_refusal_sentence_is_in_the_data() -> void:
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/command_errors.json")) as Dictionary
	var pattern := RegEx.new()
	pattern.compile("error_text\\(\"([A-Z_]+)\"")
	var key_choice := RegEx.new()
	key_choice.compile("\"([A-Z]+_[A-Z_]+)\"")
	for file: String in DirAccess.get_files_at("res://net/commands"):
		if not file.ends_with(".gd"):
			continue
		var source: String = FileAccess.get_file_as_string("res://net/commands/" + file)
		for found: RegExMatch in pattern.search_all(source):
			check(texts.has(found.get_string(1)), "%s uses %s, which has a sentence" % [file, found.get_string(1)])
	for key: String in ["ALREADY_OWNED_ROUTER", "ALREADY_OWNED_SWITCH", "SAVE_BROKEN", "SAVE_NOT_WRITTEN", "SAVE_TOO_NEW"]:
		check(texts.has(key), key + " has a sentence")
	for key: String in texts:
		check(not str(texts[key]).contains("!"), key + " has no exclamation mark")
		check(str(texts[key]).ends_with(".") or END_IN_ANOTHER.has(key) or str(texts[key]).contains("ping 192.168.1.20") or str(texts[key]).contains("nslookup"), key + " is a whole sentence")
