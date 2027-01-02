extends "res://tests/case_site.gd"
## Who a command comes from, and where that one is. Siv is only in the tests.

const SIV := "siv"


## The player is in the garage, and Siv is at the clinic.
func _both() -> GameHost:
	var h: GameHost = host()
	h._sim.put_in_place("clinic")
	h._sim.add_person(SIV, "clinic")
	return h


func _siv(h: GameHost, command: NetCommand) -> Dictionary:
	return h.submit(command, GameHost.OWNER_ID, SIV)


func test_each_is_where_they_are() -> void:
	var h: GameHost = _both()
	equal(h.get_state()["place"], {"at": "garage", "known": ["garage", "clinic"], "people": {SIV: "clinic"}}, "both are in the state")
	refused(h.submit(SetNatCommand.new("k_router", true)), "NOT_THERE", "the player is not at the clinic")
	equal(_siv(h, SetNatCommand.new("k_router", true))["ok"], true, "Siv is")
	refused(_siv(h, _pc_address()), "NOT_THERE", "and she is not in the garage")
	equal(h.submit(_pc_address())["ok"], true, "where the player is")
	equal([h._sim.who, h._sim.place], [NetworkSim.PLAYER, "garage"], "afterwards it is the player again")


func _pc_address() -> NetCommand:
	return SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0")


func test_a_refusal_leaves_no_trace() -> void:
	var h: GameHost = _both()
	var before: Dictionary = h.get_state()
	refused(_siv(h, SetNatCommand.new("router5", false)), "NOT_THERE", "not hers to reach")
	same(h.get_state(), before, "the state")
	equal(h.get_log().size(), 0, "nothing in the log")
	equal(h._sim.who, NetworkSim.PLAYER, "and the next one is the player's")


func test_only_the_host_says_who() -> void:
	var h: GameHost = _both()
	refused(h.submit(SetNatCommand.new("k_router", true), GameHost.OWNER_ID, "nobody"), "UNKNOWN_PERSON", "somebody unknown")
	refused(h.submit(SetNatCommand.new("k_router", true), 2, SIV), "NOT_YOURS", "another player's word for it")
	var data: Dictionary = SetNatCommand.new("k_router", true).to_dict()
	data["person"] = SIV
	refused(h.submit(NetCommand.from_dict(data)), "NOT_THERE", "saying it in the command does not make it so")


func test_going_moves_only_the_one_who_goes() -> void:
	var h: GameHost = _both()
	var clinic: Dictionary = (h.to_save()["firm"]["clinic"] as Dictionary).duplicate(true)
	var clock: int = int(firm(h)["clock"])
	equal(_siv(h, GoCommand.new("garage"))["ok"], true, "Siv drives back")
	equal(h.get_state()["place"]["people"], {SIV: "garage"}, "she is there")
	equal(h.get_state()["place"]["at"], "garage", "the player has not moved")
	equal(int(firm(h)["clock"]), clock, "the player's evening is no later")
	same(h.to_save()["firm"]["clinic"], clinic, "and it is not one of the player's visits")
	refused(_siv(h, GoCommand.new("garage")), "ALREADY_THERE", "she is there already", "place")


func test_what_only_the_player_does() -> void:
	var h: GameHost = _both()
	for type: String in PlaceRules.PLAYER_ONLY:
		check(NetCommand.TYPES.has(type), type + " is a command")
		refused(_siv(h, (load(NetCommand.TYPES[type]) as GDScript).new() as NetCommand), "ONLY_PLAYER", type)


func test_nobody_else_moves_the_clock() -> void:
	var h: GameHost = _both()
	var clock: int = int(firm(h)["clock"])
	for type: String in NetCommand.TYPES:
		_siv(h, (load(NetCommand.TYPES[type]) as GDScript).new() as NetCommand)
		equal(int(firm(h)["clock"]), clock, type)
	# What can move the clock by more than its own minutes is not for others: an empty command would not show it.
	for type: String in ["plan_stop", "do_stop", "ask_micke", "ask_customer", "answer_customer", "send_offer", "reply_mail", "note_seen",
			"go_to_auction", "start_selling", "pass_lot", "leave_auction", "visit_home", "leave_home", "spring_call", "skip_note", "shut_envelope", "phone_night", "phone_say",
			"go_to_race", "leave_race", "lay_cable", "roll_up", "start_race", "next_heat"]:
		check(PlaceRules.PLAYER_ONLY.has(type), type + " is the player's")


func test_everybody_goes_home() -> void:
	var h: GameHost = _both()
	end_day(h)
	equal(h.get_state()["place"]["people"], {SIV: "garage"}, "the next evening begins in the garage")


func test_the_log_says_who_and_can_be_replayed() -> void:
	var first: GameHost = _both()
	does(first, _pc_address())
	equal(_siv(first, SetNatCommand.new("k_router", false))["ok"], true, "Siv")
	equal(_siv(first, GoCommand.new("garage"))["ok"], true, "Siv drives")
	equal(first.get_log().map(func(entry: Dictionary) -> String: return str(entry.get("person", ""))), ["", SIV, SIV], "only when it was not the player")
	var second: GameHost = _both()
	for entry: Dictionary in first.get_log():
		equal(second.submit(NetCommand.from_dict(entry), GameHost.OWNER_ID, str(entry.get("person", NetworkSim.PLAYER)))["ok"], true, str(entry))
	same(second.get_state(), first.get_state(), "the state after replay")


func test_saved_and_loaded() -> void:
	var h: GameHost = _both()
	var again: GameHost = reloaded(h)
	equal(again._sim.people, {NetworkSim.PLAYER: "garage", SIV: "clinic"}, "both are where they were")
	equal(_siv(again, SetNatCommand.new("k_router", true))["ok"], true, "and Siv can go on")


func test_alone_nothing_is_new_in_the_save() -> void:
	var h: GameHost = clinic()
	equal(h.to_save()["place"], {"at": "clinic", "known": ["garage", "clinic"]}, "the save")
	equal(h.get_state()["place"], {"at": "clinic", "known": ["garage", "clinic"]}, "the state")
	equal(reloaded(h)._sim.people, {NetworkSim.PLAYER: "clinic"}, "a save without others is the player's")


func test_spoiled_saves_are_refused() -> void:
	var good: Dictionary = JSON.parse_string(JSON.stringify(_both().to_save())) as Dictionary
	for people: Variant in [[], "siv", null, {"": "garage"}, {"player": "clinic"}, {SIV: "moon"}, {SIV: "office"}, {SIV: 3}]:
		var bad: Dictionary = good.duplicate(true)
		bad["place"]["people"] = people
		check(not host().load_save(bad), "refused: %s" % str(people))


## The second-hand switch, its cable and its button are where they stand, for whoever sends the command.
func test_the_switch_that_is_typed_to() -> void:
	var h: GameHost = _both()
	Console.forced = 1
	for command: NetCommand in [SetPortsVlanCommand.new("switch", ["1", "2"], false, 1), SetNameCommand.new("switch", "Siv"), OpenConsoleCommand.new("switch", "x"), RestartDeviceCommand.new("switch"),
			EmptyDeviceCommand.new("switch"), PowerPlugCommand.new("switch", false), PlugConsoleCommand.new("switch", "pc1"), SaveSettingsCommand.new("switch"),
			CloseConsoleCommand.new("switch"), SetSecretCommand.new("switch", "x", true), SetPortsShutCommand.new("switch", ["1", "2"], false)] as Array[NetCommand]:
		var before: Dictionary = h.get_state()
		refused(_siv(h, command), "NOT_THERE", command.type_name() + " from the clinic")
		same(h.get_state(), before, command.type_name())
		equal(NetCommand.from_dict(JSON.parse_string(JSON.stringify(command.to_dict())) as Dictionary).to_dict(), command.to_dict(), command.type_name() + " comes through a network as it was")
		for field: String in command.to_dict():
			var broken: Dictionary = command.to_dict()
			broken[field] = {}
			equal(NetCommand.from_dict(broken), null, "%s with a broken %s" % [command.type_name(), field])
	Console.forced = -1
