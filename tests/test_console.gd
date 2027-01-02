extends "res://tests/case_console.gd"
## The switch from the auction, through the host: what it says of itself, who may type to it, what it forgets, its button, its plug and its cable.

const MANY: PackedStringArray = ["1", "2", "3", "4", "5", "6"]


func test_it_is_nowhere_while_there_is_nothing_to_type_on() -> void:
	Console.forced = 0
	var h: GameHost = at("over")
	go(h, "office")
	check(not (h.get_state()["devices"] as Dictionary).has(K24), "no such switch")
	check(not (h.to_save()["devices"] as Dictionary).has(K24), "and none in the save")
	refused(h.submit(PowerPlugCommand.new(K24, true)), "UNKNOWN_DEVICE", "its plug")
	refused(h.submit(OpenConsoleCommand.new(K24, WORD)), "UNKNOWN_DEVICE", "its password")
	Console.forced = -1
	equal(Console.is_open(), bool(OutWork.read_file(OutWork.PATH)["open_console"]), "the data decides")
	equal(Auction.is_console_open(), Console.is_open(), "and there is one switch for both")


## Locked: what it calls itself, its ports and that it wants a password. Nothing of what the old firm had.
func test_as_it_came() -> void:
	var h: GameHost = counter()
	var now: Dictionary = box(h)
	equal([now["present"], now["plugged"], now["powered"], now["console"], now["console_to"]], [true, false, false, "locked", ""], "on the counter, with nothing in it")
	equal(now["called"], "DYGNET", "its prompt says whose it was")
	for key: String in ["vlans", "startup", "unsaved"]:
		check(not now.has(key), "nothing is told of its " + key)
	for port: String in now["ports"]:
		for key: String in ["mode", "vlan", "allowed"]:
			check(not (now["ports"][port] as Dictionary).has(key), "port %s does not tell its %s" % [port, key])
	check(not JSON.stringify(h.get_state()).contains("VARDHEM"), "nowhere in the state")
	does(h, PowerPlugCommand.new(K24, true))
	equal([box(h)["powered"], box(h)["console"], box(h).has("vlans")], [true, "locked", false], "it runs, and is as closed as before")


## Power, cable, password: what is missing is said in the order it is needed.
func test_what_stops_somebody_who_types() -> void:
	var h: GameHost = counter()
	var typed: Array[NetCommand] = [SetVlanCommand.new(K24, 5, "Five"), RemoveVlanCommand.new(K24, 10), SetPortVlanCommand.new(K24, "1", "access", 1), SetPortsVlanCommand.new(K24, ["1", "2"], false, 1),
			SetNameCommand.new(K24, GIVEN), SetSpanningTreeCommand.new(K24, 1, false), SetPortsShutCommand.new(K24, ["1"], true), SetSecretCommand.new(K24, WORD), SaveSettingsCommand.new(K24)]
	var leaves: NetCommand = CloseConsoleCommand.new(K24)
	for command: NetCommand in typed + ([leaves, OpenConsoleCommand.new(K24, WORD)] as Array[NetCommand]):
		refused(h.submit(command), "NO_POWER", command.type_name() + " without power")
	does(h, PowerPlugCommand.new(K24, true))
	for command: NetCommand in typed + ([leaves, OpenConsoleCommand.new(K24, WORD)] as Array[NetCommand]):
		refused(h.submit(command), "NO_CONSOLE_CABLE", command.type_name() + " without the cable")
	does(h, PlugConsoleCommand.new(K24, OFFICE_PC))
	for command: NetCommand in typed + ([RestartDeviceCommand.new(K24)] as Array[NetCommand]):
		refused(h.submit(command), "LOCKED", command.type_name() + " without the password")
	does(h, leaves)
	equal(box(h)["console"], "locked", "whoever gives up at the password can always leave, and nothing has opened")
	does(h, OpenConsoleCommand.new(K24, WORD))
	for command: NetCommand in typed:
		does(h, command)
	for time: String in ["once", "twice"]:
		does(h, leaves)
		equal(box(h)["console"], "asks", "it wants its password again when it has been left " + time)
	for command: NetCommand in typed:
		refused(h.submit(command), "LOCKED", command.type_name() + " after somebody has left it")
	does(h, OpenConsoleCommand.new(K24, WORD))
	does(h, RestartDeviceCommand.new(K24))
	refused(h.submit(SetNameCommand.new(K24, GIVEN)), "LOCKED", "after it has started again")
	does(h, PlugConsoleCommand.new(K24, ""))
	refused(h.submit(SetNameCommand.new(K24, GIVEN)), "NO_CONSOLE_CABLE", "with the cable out again")
	go(h, "garage")
	for command: NetCommand in typed + ([leaves, PowerPlugCommand.new(K24, false), PlugConsoleCommand.new(K24, OFFICE_PC), EmptyDeviceCommand.new(K24)] as Array[NetCommand]):
		refused(h.submit(command), "NOT_THERE", command.type_name() + " from the garage")


func test_the_password() -> void:
	var h: GameHost = connected()
	var before: Dictionary = h.get_state()
	for word: String in ["", "siv1998", "Siv1998 ", " Siv1998", "SIV1998", "cisco", "%s", "{device}"]:
		refused(h.submit(OpenConsoleCommand.new(K24, word)), "WRONG_WORD", "'%s'" % word, "word")
	equal(h.get_state(), before, "a wrong one costs nothing and changes nothing")
	does(h, OpenConsoleCommand.new(K24, WORD))
	var now: Dictionary = box(h)
	equal([now["console"], now["called"], now["unsaved"]], ["", "DYGNET", false], "it opens")
	equal((now["vlans"] as Array).map(func(one: Dictionary) -> String: return "%d %s" % [one["id"], one["name"]]), ["1 ", "10 KONTOR", "20 VARDHEM", "30 KLOCKOR", "40 HAMNEN", "50 GNALLSPIKEN", "99 JOUR"], "and tells who they were")
	equal([now["ports"]["7"]["vlan"], now["ports"]["16"]["vlan"], now["ports"]["24"]["vlan"], now["ports"]["20"]["vlan"]], [20, 50, 99, 1], "port by port")
	equal(CliShow.settings(now["startup"]), set_to(h), "the same is saved on it")
	equal(now["secret"], now["startup"]["secret"], "their password stands in both")
	check(not JSON.stringify(h.get_state()["devices"]).contains(WORD) and SecretWord.fits(WORD, now["secret"]), "and never as it is typed")
	replug(h)
	equal([box(h)["console"], box(h).has("vlans")], ["asks", true], "it asks again when it has been without power, and what was seen once is known")
	refused(h.submit(OpenConsoleCommand.new(K24, "cisco")), "WRONG_WORD", "a wrong one", "word")
	does(h, OpenConsoleCommand.new(K24, WORD))
	equal(box(h)["console"], "", "in again")


## Everything is lost that nobody saved, whether the plug is pulled or it is told to restart.
func test_it_forgets_what_is_not_saved() -> void:
	for how: String in ["plug", "restart"]:
		var h: GameHost = opened_up()
		var old: Dictionary = set_to(h)
		var again: Callable = func() -> void:
			if how == "plug":
				replug(h)
			else:
				does(h, RestartDeviceCommand.new(K24))
			does(h, OpenConsoleCommand.new(K24, WORD))
		does(h, SetNameCommand.new(K24, GIVEN))
		does(h, SetVlanCommand.new(K24, 60, "Ours"))
		does(h, RemoveVlanCommand.new(K24, 50))
		does(h, SetPortsVlanCommand.new(K24, ["20", "21"], true, 1, [60, 20]))
		equal(box(h)["unsaved"], true, how + ": it says that something is not saved")
		again.call()
		equal(set_to(h), old, how + ": all of it is gone")
		equal(box(h)["unsaved"], false, "and nothing is left to lose")
		does(h, SetNameCommand.new(K24, GIVEN))
		does(h, SetPortsVlanCommand.new(K24, ["20", "21"], true, 1, [20, 10]))
		does(h, SaveSettingsCommand.new(K24))
		var mine: Dictionary = set_to(h)
		equal([box(h)["unsaved"], CliShow.settings(box(h)["startup"])], [false, mine], how + ": saved")
		does(h, SetVlanCommand.new(K24, 61, "Later"))
		again.call()
		equal(set_to(h), mine, how + ": it comes back with what was saved, and without what came after")
		equal(box(h)["ports"]["20"]["allowed"], [10, 20], "with the VLANs in order")


## What was changed back by hand is as good as saved.
func test_unsaved_is_about_what_it_is_set_to() -> void:
	var h: GameHost = opened_up()
	does(h, SetPortVlanCommand.new(K24, "3", "access", 20))
	does(h, SetVlanCommand.new(K24, 77, ""))
	equal(box(h)["unsaved"], true, "two things")
	does(h, RemoveVlanCommand.new(K24, 77))
	does(h, SetPortVlanCommand.new(K24, "3", "access", 10))
	equal(box(h)["unsaved"], false, "and both undone")
	does(h, SetSpanningTreeCommand.new(K24, 1, true))
	equal([box(h)["unsaved"], box(h).has("stp_off"), box(h)["startup"]["stp_off"]], [true, false, [1]], "spanning tree is one of them")
	does(h, SetSpanningTreeCommand.new(K24, 1, false))
	equal([box(h)["unsaved"], box(h)["stp_off"]], [false, [1]], "and off again")


func test_without_power_it_carries_nothing() -> void:
	var h: GameHost = emptied()
	var router: String = str(device(h, "o_router")["lan"]["ip"])
	between(h, "1", "2")
	check(bool(box(h)["ports"]["1"]["lit"]), "a lamp at port 1")
	equal(ping(h, OFFICE_PC, router)["code"], "OK", "it carries what goes through it")
	does(h, SetPortVlanCommand.new(K24, "2", "trunk", 1, []))
	does(h, SetVlanCommand.new(K24, 5, ""))
	does(h, SetPortVlanCommand.new(K24, "1", "access", 5))
	check(str(ping(h, OFFICE_PC, router)["code"]) != "OK", "and stops what is in another VLAN")
	does(h, PowerPlugCommand.new(K24, false))
	equal([box(h)["ports"]["1"]["lit"], box(h)["ports"]["1"]["link"]], [false, true], "dark, with the cable in")
	var tried: Dictionary = ping(h, OFFICE_PC, router)
	check(str(tried["code"]) != "OK", "nothing gets through")
	texts_filled(tried, "a ping into the dark")
	does(h, PowerPlugCommand.new(K24, true))
	equal(ping(h, OFFICE_PC, router)["code"], "OK", "and everything again once it has power, since that VLAN was never saved")


func test_the_button() -> void:
	var h: GameHost = counter()
	refused(h.submit(EmptyDeviceCommand.new(K24)), "NO_POWER", "nothing happens without power")
	does(h, PowerPlugCommand.new(K24, true))
	does(h, EmptyDeviceCommand.new(K24))  # no cable is needed for it
	var now: Dictionary = box(h)
	equal([now["console"], now["called"], now["vlans"], now["startup"], now["unsaved"]], ["", "", [{"id": 1, "name": ""}], {}, false], "nothing is left of them")
	check(not now.has("stp_off"), "spanning tree is on everywhere, as in a new one")
	check((now["ports"] as Dictionary).values().all(func(port: Dictionary) -> bool: return [port["mode"], port["vlan"], port["allowed"]] == ["access", 1, []]), "in any port")
	does(h, PlugConsoleCommand.new(K24, OFFICE_PC))
	refused(h.submit(OpenConsoleCommand.new(K24, WORD)), "ALREADY_SO", "and there is no password")
	sits_down(h)
	equal(prompt(h), "K24>", "it says what it is")
	does(h, SetNameCommand.new(K24, GIVEN))
	replug(h)
	equal(prompt(h), "K24>", "and forgets as before")
	does(h, SetNameCommand.new(K24, GIVEN))
	does(h, SaveSettingsCommand.new(K24))
	does(h, EmptyDeviceCommand.new(K24))
	equal([box(h)["called"], box(h)["startup"]], ["", {}], "the button takes what is ours as well")
	refused(h.submit(EmptyDeviceCommand.new("o_router")), "NOT_ON_IT", "the router has none")


func test_the_plug_and_the_cable() -> void:
	var h: GameHost = counter()
	refused(h.submit(PowerPlugCommand.new(K24, false)), "ALREADY_SO", "it is out")
	does(h, PowerPlugCommand.new(K24, true))
	refused(h.submit(PowerPlugCommand.new(K24, true)), "ALREADY_SO", "it is in")
	refused(h.submit(PowerPlugCommand.new("o_router", false)), "NOT_ON_IT", "the plug of the router")
	refused(h.submit(PlugConsoleCommand.new(K24, "")), "ALREADY_SO", "the cable is loose", "pc_id")
	for wrong: String in ["pc1", "o_router", K24, "b_pc", "nobody", "o_fibre"]:
		refused(h.submit(PlugConsoleCommand.new(K24, wrong)), "NOT_A_PC", "the cable to " + wrong, "pc_id")
	refused(h.submit(PlugConsoleCommand.new("o_router", OFFICE_PC)), "NOT_ON_IT", "the cable in the router")
	does(h, PlugConsoleCommand.new(K24, OFFICE_PC))
	equal(box(h)["console_to"], OFFICE_PC, "it goes to the desk")
	refused(h.submit(PlugConsoleCommand.new(K24, OFFICE_PC)), "ALREADY_SO", "once is enough", "pc_id")
	does(h, PowerPlugCommand.new(K24, false))
	equal(box(h)["console_to"], OFFICE_PC, "it stays there when the power goes")
	does(h, PlugConsoleCommand.new(K24, ""))
	equal(box(h)["console_to"], "", "and comes out")
	does(h, PlugConsoleCommand.new(K24, OFFICE_PC))  # also with the switch off


## Several ports in one minute, all of them or none.
func test_several_ports_at_once() -> void:
	var h: GameHost = opened_up()
	var at_first: int = int(firm(h)["clock"])
	does(h, SetPortsVlanCommand.new(K24, Array(MANY), false, 30))
	equal(int(firm(h)["clock"]) - at_first, 1, "one minute for six ports")
	check(Array(MANY).all(func(port: String) -> bool: return int(box(h)["ports"][port]["vlan"]) == 30), "all six")
	does(h, SetPortsVlanCommand.new(K24, ["23", "24"], true, 1, [30, 10, 10, 1]))
	equal([box(h)["ports"]["23"]["mode"], box(h)["ports"]["23"]["allowed"], box(h)["ports"]["24"]["allowed"]], ["trunk", [10, 30], [10, 30]], "a trunk carries each once")
	var before: Dictionary = h.get_state()
	refused(h.submit(SetPortsVlanCommand.new(K24, ["1", "25"], false, 10)), "UNKNOWN_PORT", "one it does not have", "port")
	refused(h.submit(SetPortsVlanCommand.new(K24, ["1", 2], false, 10)), "UNKNOWN_PORT", "a number is no name", "ports")
	refused(h.submit(SetPortsVlanCommand.new(K24, [], false, 10)), "UNKNOWN_PORT", "none", "ports")
	refused(h.submit(SetPortsVlanCommand.new(K24, range(30).map(func(_no: int) -> String: return "1"), false, 10)), "UNKNOWN_PORT", "more than it has", "ports")
	refused(h.submit(SetPortsVlanCommand.new(K24, ["1"], false, 4095)), "BAD_VLAN", "a VLAN that nobody can have", "vlan")
	refused(h.submit(SetPortsVlanCommand.new(K24, ["1"], true, 10, [5000])), "BAD_VLAN", "nor on a trunk", "allowed")
	refused(h.submit(SetPortsVlanCommand.new(K24, ["1"], true, 10, range(100, 124))), "TOO_MANY_VLANS", "nor more than there is room for", "allowed")
	refused(h.submit(SetPortsVlanCommand.new(K24, ["1"], true, 10, ["x"])), "BAD_VLAN", "nor a word", "allowed")
	refused(h.submit(SetPortsVlanCommand.new("o_router", ["1"], false, 1)), "UNKNOWN_DEVICE", "a router")
	equal(h.get_state(), before, "nothing has changed, in any port")


func test_its_name() -> void:
	var h: GameHost = opened_up()
	for name: String in ["", "1st", "-a", "two words", "Å", "a_b", "a.b", "a".repeat(21), "a\nb", "a{b}"]:
		refused(h.submit(SetNameCommand.new(K24, name)), "BAD_NAME", "'%s'" % name, "name")
	for name: String in ["a", "A-1", "a".repeat(20), "Garaget", "x-"]:
		does(h, SetNameCommand.new(K24, name))
		equal(box(h)["called"], name, "as it was typed")
	equal(box(h)["name"], "Tallnet K24", "what it is called in the room is another thing")


## The ones with a page take the same commands, need no cable for it, and go on saving by themselves.
func test_the_others_save_by_themselves() -> void:
	var h: GameHost = at("over")
	go(h, "garage")
	equal(device(h, "switch")["model"], "s24v", "the managed switch in the garage")
	check(not device(h, "switch").has("called") and not device(h, "switch").has("console"), "it says nothing new of itself")
	does(h, SetNameCommand.new("switch", "Bench"))
	var vlans: Array = device(h, "switch")["vlans"]
	equal(device(h, "switch")["called"], "Bench", "it can have a name")
	does(h, RestartDeviceCommand.new("switch"))
	equal([device(h, "switch")["called"], device(h, "switch")["vlans"]], ["Bench", vlans], "and still has it afterwards, with all the rest")
	refused(h.submit(SaveSettingsCommand.new("switch")), "SAVES_ITSELF", "there is nothing to save")
	equal(device(reloaded(h), "switch")["called"], "Bench", "the game remembers it")
	for command: NetCommand in [PowerPlugCommand.new("switch", false), PlugConsoleCommand.new("switch", "pc1"), EmptyDeviceCommand.new("switch"), OpenConsoleCommand.new("switch", WORD), CloseConsoleCommand.new("switch"),
			SetSecretCommand.new("switch", WORD), SetPortsShutCommand.new("switch", ["1"], true)] as Array[NetCommand]:
		refused(h.submit(command), "NOT_ON_IT", command.type_name() + " on one with a page")
	for command: NetCommand in [SetNameCommand.new("pc1", "x"), RestartDeviceCommand.new("pc1"), SetPortsVlanCommand.new("pc1", ["eth0"], false, 1)] as Array[NetCommand]:
		refused(h.submit(command), "UNKNOWN_DEVICE", command.type_name() + " on a computer")


## A ping that stops in it says which VLANs, and not what the old firm called them, before somebody has got in.
func test_a_locked_one_does_not_tell_names() -> void:
	for is_open: bool in [false, true]:
		var h: GameHost = opened_up() if is_open else connected()
		var router: String = str(device(h, "o_router")["lan"]["ip"])
		between(h, "7", "1")
		equal(TraceWords.vlan_text(h._sim, h._sim.dev(K24), 20).contains("VARDHEM"), is_open, "the name is told: %s" % is_open)
		check(is_open or not JSON.stringify(ping(h, OFFICE_PC, router)).contains("VARDHEM"), "nor in a ping")


## The whole of it from the black window: the password, looking, a name, saving.
func test_typed_from_the_desk() -> void:
	var h: GameHost = connected()
	sits_down(h)
	equal(prompt(h), "DYGNET>", "it says who it thinks it is")
	type(h, ["enable", "wrong"])
	equal(box(h)["console"], "locked", "that was not it")
	type(h, ["enable", WORD])
	equal(prompt(h), "DYGNET#", "in")
	check("\n".join(PackedStringArray(type(h, ["show vlan brief"]))).contains("GNALLSPIKEN"), "there is something to read")
	type(h, ["configure terminal", "hostname " + GIVEN, "end", "copy running-config startup-config"])
	equal([prompt(h), box(h)["called"], box(h)["startup"]["called"], box(h)["unsaved"]], [GIVEN + "#", GIVEN, GIVEN, false], "named and saved")
	does(h, PowerPlugCommand.new(K24, false))
	equal(prompt(h), "", "black")
	does(h, PowerPlugCommand.new(K24, true))
	equal(prompt(h), GIVEN + ">", "it still says so")
	type(h, ["enable"])
	equal(prompt(h), "Password: ", "and it still wants their password, since nobody has taken it away")


## What it prints of itself, typed line by line into an empty one, gives the same switch. Through the host, and saved.
func test_what_it_prints_makes_the_same_switch() -> void:
	var h: GameHost = opened_up()
	does(h, SetPortsVlanCommand.new(K24, ["22", "23"], true, 99, [10, 20, 30]))
	does(h, SetNameCommand.new(K24, GIVEN))
	var wanted: Dictionary = set_to(h)
	sits_down(h)
	var lines: Array[String] = type(h, ["enable", WORD, "show running-config"])
	lines = lines.filter(func(line: String) -> bool: return not line.begins_with("Building") and not line.begins_with("Current"))
	var other: GameHost = emptied()
	sits_down(other)
	type(other, ["enable", "configure terminal"])
	for line: String in lines:
		var said: Array[String] = type(other, [line])
		check(not said.any(func(one: String) -> bool: return one.begins_with("%") or one.contains("^")), "'%s' is taken: %s" % [line, said])
	equal(set_to(other), wanted, "the same switch")
	type(other, ["end", "write"])
	replug(other)
	equal(set_to(other), wanted, "also when it has been without power")


## One bought in the shop is the same second-hand switch, and one that has been back in its carton is empty.
func test_the_one_from_the_shop() -> void:
	var h: GameHost = yard_without_switch()
	does(h, BuyFromJacketCommand.new(false))
	for lot: String in auction(h)["to_carry"]:
		does(h, CarryLotCommand.new(lot))
	does(h, LeaveAuctionCommand.new())
	go(h, "office")
	check(not (h.get_state()["devices"] as Dictionary).has(K24), "nobody has bought it")
	var order: int = h._sim.firm.bring("k24", "office")
	does(h, PlaceDeviceCommand.new(order))
	equal([box(h)["console"], box(h)["plugged"], box(h).has("vlans")], ["locked", false, false], "as it came")
	does(h, PowerPlugCommand.new(K24, true))
	does(h, PlugConsoleCommand.new(K24, OFFICE_PC))
	does(h, UnplaceDeviceCommand.new(order))
	check(not (h.get_state()["devices"] as Dictionary).has(K24), "it is in its carton")
	does(h, PlaceDeviceCommand.new(order))
	equal([box(h)["console"], box(h)["plugged"], box(h)["console_to"], box(h)["called"]], ["", false, "", ""], "and comes out empty, with nothing in it")
