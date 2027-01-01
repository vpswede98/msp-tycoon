extends "res://tests/case_lab.gd"
## The sheet in network mode: what can be put on it, how it is told, and that everything the story has works on it.


func test_starts_empty() -> void:
	var h: LabHost = lab()
	var state: Dictionary = h.get_state()
	equal(state["devices"], {}, "nothing is out")
	equal(state["cables"].size(), 0, "no cable")
	equal(state["lab"], {"places": {}, "texts": [] as Array[Dictionary], "frames": [] as Array[Dictionary]}, "an empty sheet")


func test_everything_on_the_shelf() -> void:
	var h: LabHost = lab()
	var names: Dictionary = {}
	for group: Dictionary in LabSim.facts()["shelf"]:
		for model: Dictionary in group["models"]:
			var id: String = put(h, str(model["id"]))
			var entry: Dictionary = device(h, id)
			equal(entry["shelf"], model["id"], "it says what it is")
			check(not names.has(entry["name"]), "a name of its own: " + str(entry["name"]))
			names[entry["name"]] = true
			equal(h.get_state()["lab"]["places"][id].size(), 2, "it stands somewhere")
			equal(entry["ports"].size() >= 1, true, "it has ports")
	says_no(h, LabAddCommand.new("nothing", 1, 1), "LAB_UNKNOWN_MODEL", "no such model")
	says_no(h, LabAddCommand.new("pc", -1, 1), "LAB_OFF_SHEET", "off the sheet")


func test_two_computers() -> void:
	var h: LabHost = lab()
	var a: String = at(h, "192.168.0.10")
	var b: String = at(h, "192.168.0.11")
	gives(h, a, "192.168.0.11", "NO_LINK", "no cable yet")
	join(h, a + "/eth0", b + "/eth0")
	gives(h, a, "192.168.0.11", "OK", "one cable")
	does(h, LabRemoveCommand.new(b))
	equal(h.get_state()["cables"].size(), 0, "its cable went with it")
	equal(put(h, "pc"), "d3", "a number is never used again")


func test_routed_ports() -> void:
	var h: LabHost = lab()
	var r: String = put(h, "r40")
	says_no(h, SetInternetCommand.new(r, "auto"), "NO_INTERNET_SIDE", "no internet side")
	says_no(h, SetDhcpCommand.new(r, true, "10.0.1.10", "10.0.1.20", 1), "NO_IP", "nothing to hand out")
	says_no(h, SetRouteCommand.new(r, 0, "10.0.9.0", M, "10.0.1.2"), "NO_IP", "no way to be told of yet")
	face(h, r, 1, "10.0.1.1")
	face(h, r, 2, "10.0.2.1")
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	var b: String = at(h, "10.0.2.10", "10.0.2.1")
	join(h, a + "/eth0", r + "/port1")
	join(h, b + "/eth0", r + "/port2")
	gives(h, a, "10.0.2.10", "OK", "two ports, two networks")
	gives(h, a, "10.0.2.1", "OK", "its far side answers")
	gives(h, a, "10.0.9.9", "NO_ROUTE", "it knows no other")
	check(not device(h, r)["ports"].has("wan"), "no internet port to be seen")


func test_three_in_a_row() -> void:
	var h: LabHost = lab()
	var r1: String = put(h, "r40")
	var r2: String = put(h, "r40")
	var r3: String = put(h, "r40")
	face(h, r1, 1, "10.0.1.1")
	face(h, r1, 2, "10.0.12.1", M30)
	face(h, r2, 1, "10.0.12.2", M30)
	face(h, r2, 2, "10.0.23.1", M30)
	face(h, r3, 1, "10.0.23.2", M30)
	face(h, r3, 2, "10.0.3.1")
	join(h, r1 + "/port2", r2 + "/port1")
	join(h, r2 + "/port2", r3 + "/port1")
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	var b: String = at(h, "10.0.3.10", "10.0.3.1")
	join(h, a + "/eth0", r1 + "/port1")
	join(h, b + "/eth0", r3 + "/port2")
	gives(h, a, "10.0.3.10", "NO_ROUTE", "nobody has been told")
	route(h, r1, "10.0.3.0", "10.0.12.2")
	route(h, r2, "10.0.3.0", "10.0.23.2")
	gives(h, a, "10.0.3.10", "NO_RETURN_ROUTE", "there but not back")
	route(h, r2, "10.0.1.0", "10.0.12.1")
	route(h, r3, "10.0.1.0", "10.0.23.1")
	gives(h, a, "10.0.3.10", "OK", "both ways")
	gives(h, b, "10.0.1.10", "OK", "and from the other end")


func test_the_internet() -> void:
	var h: LabHost = lab()
	var cloud: String = put(h, "internet")
	var r: String = put(h, "r5")
	join(h, cloud + "/lan", r + "/wan")
	does(h, SetInternetCommand.new(r, "auto"))
	does(h, SetDhcpCommand.new(r, true, "192.168.0.100", "192.168.0.150"))
	var a: String = put(h, "pc")
	join(h, a + "/eth0", r + "/lan1")
	gives(h, a, "198.51.100.53", "OK", "out on the internet")
	gives(h, cloud, "203.0.113.10", "OK", "the router answers from outside")
	var second: String = put(h, "internet")
	check(device(h, second)["public"]["ip"] != device(h, cloud)["public"]["ip"], "each line has an address of its own")
	var bare: String = put(h, "pc")
	join(h, bare + "/eth0", second + "/lan")
	gives(h, bare, "198.51.100.53", "OK", "a computer straight in the socket")


func test_words_and_frames() -> void:
	var h: LabHost = lab()
	does(h, LabTextCommand.new(0, "Salle 4", 10, 20))
	does(h, LabFrameCommand.new(0, "Branch", 10, 20, 300, 200))
	var of: Dictionary = h.get_state()["lab"]
	equal(of["texts"], [{"id": 1, "text": "Salle 4", "x": 10, "y": 20}] as Array[Dictionary], "the words")
	equal(of["frames"], [{"id": 2, "name": "Branch", "x": 10, "y": 20, "w": 300, "h": 200}] as Array[Dictionary], "the frame")
	does(h, LabTextCommand.new(1, "", 0, 0))
	does(h, LabFrameCommand.new(2, "", 0, 0, 0, 0))
	equal(h.get_state()["lab"]["texts"].size() + h.get_state()["lab"]["frames"].size(), 0, "both are gone")


func test_nothing_of_the_story() -> void:
	var h: LabHost = lab()
	for command: NetCommand in [EndDayCommand.new(), OrderFibreCommand.new("foretag"), OrderItemCommand.new("r5"), SendInvoiceCommand.new(), SetFirmNameCommand.new("Firm")]:
		check(not bool(h.submit(command)["ok"]), "the story's own command is refused: " + command.type_name())
	var story: GameHost = host()
	check(not bool(story.submit(LabAddCommand.new("pc", 1, 1))["ok"]), "and the sheet's in the story")


## The refusals and results that a sheet can give say nothing about the garage, its papers and its people.
func test_no_words_from_the_garage() -> void:
	var h: LabHost = lab()
	var sheet: LabSim = h.sheet()
	var told: RegEx = RegEx.create_from_string("(?i)garage|fibre|leaflet|'s letter|PC-1|jocke|micke|bench|office")
	var all: Dictionary = {}
	# These three are about one of the story's customers, and a sheet has none.
	for code: String in sheet._codes:
		if not code in ["NAME_POINTS_ELSEWHERE", "WRONG_MACHINE", "MACHINE_TOO_SMALL"]:
			all[code] = sheet._codes[code]
	all["connect"] = sheet._connect_texts
	all["return"] = sheet._return_reasons
	all["hops"] = sheet._hop_texts
	var found: PackedStringArray = []
	_look(all, "", told, found)
	equal(found, PackedStringArray(), "words for the garage only")
	var refusals: Dictionary = {}
	for type: String in LabHost.FROM_THE_STORY:
		var code: String = FileAccess.get_file_as_string("res://net/commands/%s_command.gd" % type)
		for one: RegExMatch in RegEx.create_from_string("error_text\\(\"([A-Z_0-9]+)\"").search_all(code + FileAccess.get_file_as_string("res://sim/checks.gd")):
			refusals[one.get_string(1)] = sheet._error_texts.get(one.get_string(1), "")
	for never: String in ["GLASS_NOT_IN", "SERVER_CROOKED", "WRONG_PLUG", "EXTRA_NOT_ORDERED", "EXTRA_NOT_ACTIVE"]:
		refusals.erase(never)
	found = []
	_look(refusals, "", told, found)
	equal(found, PackedStringArray(), "and none when something is refused")


func _look(value: Variant, at_key: String, told: RegEx, found: PackedStringArray) -> void:
	if value is Dictionary:
		for key: Variant in value as Dictionary:
			_look(value[key], "%s.%s" % [at_key, key], told, found)
	elif value is String and told.search(value) != null:
		found.append("%s: %s" % [at_key, value])
