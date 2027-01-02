extends "res://tests/case_console.gd"
## The switch from the auction in a save: with half of the afternoon in it, from before there was anything to type on, and with something in it that
## nobody could have set.


func saved(h: GameHost) -> Dictionary:
	return JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary


func loads(data: Dictionary) -> bool:
	return host().load_save(data)


func test_every_point_of_the_afternoon() -> void:
	var h: GameHost = counter()
	reloaded(h)
	var does_it: Array[NetCommand] = [PowerPlugCommand.new(K24, true), PlugConsoleCommand.new(K24, OFFICE_PC), OpenConsoleCommand.new(K24, WORD), SetNameCommand.new(K24, GIVEN),
			SetVlanCommand.new(K24, 60, "Ours"), SetSpanningTreeCommand.new(K24, 1, true), SetSpanningTreeCommand.new(K24, 60, false), SetPortsVlanCommand.new(K24, ["2", "3"], true, 1, [60, 10]), ConnectCableCommand.new("o_router/lan4", K24 + "/2"),
			PowerPlugCommand.new(K24, false), PowerPlugCommand.new(K24, true), OpenConsoleCommand.new(K24, WORD), SetNameCommand.new(K24, GIVEN), SetPortsShutCommand.new(K24, ["2", "9"], true),
			SetSecretCommand.new(K24, "ours 26"), RemoveVlanCommand.new(K24, 20), SaveSettingsCommand.new(K24), CloseConsoleCommand.new(K24), OpenConsoleCommand.new(K24, "ours 26"), SetNameCommand.new(K24, "Later"),
			PlugConsoleCommand.new(K24, ""), RestartDeviceCommand.new("o_k24"), EmptyDeviceCommand.new(K24)]
	for command: NetCommand in does_it:
		if command is RestartDeviceCommand:
			does(h, PlugConsoleCommand.new(K24, OFFICE_PC))
		does(h, command)
		var after: GameHost = reloaded(h)
		equal(Guide.step(after.get_state()), Guide.step(h.get_state()), "after %s the same is wanted" % command.type_name())


## What is saved on the switch and what it is set to are two things, also in the game's own save.
func test_it_forgets_after_a_load_as_well() -> void:
	var h: GameHost = opened_up()
	does(h, SetNameCommand.new(K24, GIVEN))
	h = reloaded(h)
	equal([box(h)["called"], box(h)["startup"]["called"], box(h)["unsaved"]], [GIVEN, "DYGNET", true], "named, and not saved on it")
	replug(h)
	equal(box(h)["called"], "DYGNET", "it forgets")
	does(h, OpenConsoleCommand.new(K24, WORD))
	does(h, SetNameCommand.new(K24, GIVEN))
	does(h, SaveSettingsCommand.new(K24))
	h = reloaded(h)
	replug(h)
	equal([box(h)["called"], Guide.step(h.get_state())], [GIVEN, "console_done"], "and it does not")


## No new version, and nothing new in the save of somebody who has no such switch.
func test_a_save_without_it_is_as_before() -> void:
	Console.forced = 0
	var h: GameHost = at("over")
	var data: Dictionary = saved(h)
	equal(int(data["version"]), SaveFile.VERSION, "the version is as it was")
	for id: String in data["devices"]:
		for key: String in ["called", "plugged", "locked", "console_to", "stp_off", "secret", "let_in"]:
			check(not (data["devices"][id] as Dictionary).has(key), "%s has no %s" % [id, key])
	Console.forced = 1
	var later: GameHost = host()
	check(later.load_save(data), "it loads when there is something to type on")
	check(not (later.get_state()["devices"] as Dictionary).has(K24), "nobody has bought it")


## Bought by somebody who had nothing to type on then. It has been in its box, and stands there when there is.
func test_one_that_was_bought_too_early() -> void:
	var data: Dictionary = saved(at("over"))
	(data["devices"] as Dictionary).erase(K24)
	var later: GameHost = host()
	check(later.load_save(data), "it loads")
	go(later, "office")
	equal([box(later)["console"], box(later)["plugged"], box(later)["called"]], ["locked", false, "DYGNET"], "and the switch is on the counter as it came")
	reloaded(later)


## From the days when it stood there and could do nothing.
func test_a_switch_from_before_it_could_be_typed_to() -> void:
	var data: Dictionary = saved(counter())
	for key: String in ["called", "plugged", "locked", "console_to", "secret"]:
		(data["devices"][K24] as Dictionary).erase(key)
	data["devices"][K24]["kept"] = {}
	data["devices"][K24]["vlans"] = [{"id": 1, "name": ""}]
	for port: String in data["devices"][K24]["ports"]:
		data["devices"][K24]["ports"][port]["vlan"] = 1
	var h: GameHost = host()
	check(h.load_save(data), "it loads")
	equal([box(h)["console"], box(h)["called"]], ["locked", "DYGNET"], "as it came")
	does(h, PowerPlugCommand.new(K24, true))
	does(h, PlugConsoleCommand.new(K24, OFFICE_PC))
	does(h, OpenConsoleCommand.new(K24, WORD))
	equal((box(h)["vlans"] as Array).size(), 7, "with all the old firm had")


## Broken or made up by hand: refused, and never mended into something else.
func test_what_nobody_could_have_set_is_refused() -> void:
	var good: GameHost = opened_up()
	does(good, SetNameCommand.new(K24, GIVEN))
	does(good, SetPortsVlanCommand.new(K24, ["2"], true, 1, [10, 20]))
	does(good, SaveSettingsCommand.new(K24))
	var data: Dictionary = saved(good)
	check(loads(data.duplicate(true)), "the good one loads")
	var wrong: Dictionary[String, Callable] = {
		"a name with spaces": func(its: Dictionary) -> void: its["called"] = "two words",
		"a name that is a number": func(its: Dictionary) -> void: its["called"] = 7,
		"a name that is too long": func(its: Dictionary) -> void: its["called"] = "a".repeat(21),
		"half a plug": func(its: Dictionary) -> void: its["plugged"] = "yes",
		"no plug in a computer": func(its: Dictionary) -> void: its.erase("console_to"),
		"no lock": func(its: Dictionary) -> void: its.erase("locked"),
		"a cable to nobody": func(its: Dictionary) -> void: its["console_to"] = "nobody",
		"a cable to the garage": func(its: Dictionary) -> void: its["console_to"] = "pc1",
		"a cable to the router": func(its: Dictionary) -> void: its["console_to"] = "o_router",
		"a cable to Barbro's computer": func(its: Dictionary) -> void: its["console_to"] = "b_pc",
		"locked, with nothing in it": func(its: Dictionary) -> void: its.merge({"locked": true, "kept": {}}, true),
		"locked, and changed": func(its: Dictionary) -> void: its.merge({"locked": true, "called": "Other"}, true),
		"without power, and not as saved": func(its: Dictionary) -> void: its.merge({"plugged": false, "called": "Other"}, true),
		"saved: a name with a dot": func(its: Dictionary) -> void: its["kept"]["called"] = "a.b",
		"saved: no VLANs": func(its: Dictionary) -> void: its["kept"].erase("vlans"),
		"saved: not VLAN 1": func(its: Dictionary) -> void: (its["kept"]["vlans"] as Array).remove_at(0),
		"saved: a VLAN twice": func(its: Dictionary) -> void: (its["kept"]["vlans"] as Array).append({"id": 99, "name": ""}),
		"saved: VLAN 5000": func(its: Dictionary) -> void: (its["kept"]["vlans"] as Array).append({"id": 5000, "name": ""}),
		"saved: a VLAN and a half": func(its: Dictionary) -> void: its["kept"]["vlans"][1]["id"] = 10.5,
		"saved: more than it has room for": func(its: Dictionary) -> void: (its["kept"]["vlans"] as Array).append_array(range(100, 130).map(func(id: int) -> Dictionary: return {"id": id, "name": ""})),
		"saved: a long name": func(its: Dictionary) -> void: its["kept"]["vlans"][1]["name"] = "x".repeat(60),
		"saved: a port too few": func(its: Dictionary) -> void: (its["kept"]["ports"] as Dictionary).erase("3"),
		"saved: a port too many": func(its: Dictionary) -> void: its["kept"]["ports"]["25"] = {"trunk": false, "vlan": 1, "allowed": []},
		"saved: a port in VLAN 0": func(its: Dictionary) -> void: its["kept"]["ports"]["3"]["vlan"] = 0,
		"saved: a trunk for VLAN 5000": func(its: Dictionary) -> void: its["kept"]["ports"]["2"]["allowed"] = [5000],
		"saved: a VLAN with and without a tag": func(its: Dictionary) -> void: its["kept"]["ports"]["2"]["allowed"] = [1],
		"saved: tags on an ordinary port": func(its: Dictionary) -> void: its["kept"]["ports"]["3"]["allowed"] = [10],
		"saved: half a trunk": func(its: Dictionary) -> void: its["kept"]["ports"]["2"]["trunk"] = "maybe",
		"spanning tree: a word": func(its: Dictionary) -> void: its["stp_off"] = "all",
		"spanning tree: a VLAN twice": func(its: Dictionary) -> void: its["stp_off"] = [1, 1],
		"spanning tree: VLAN 5000": func(its: Dictionary) -> void: its["stp_off"] = [5000],
		"saved: spanning tree in half a VLAN": func(its: Dictionary) -> void: its["kept"]["stp_off"] = [1.5],
		"saved: spanning tree the wrong way round": func(its: Dictionary) -> void: its["kept"]["stp_off"] = [10, 1],
		"half shut": func(its: Dictionary) -> void: its["ports"]["3"]["shut"] = "half",
		"saved: half shut": func(its: Dictionary) -> void: its["kept"]["ports"]["3"]["shut"] = 1,
		"saved: a trunk with more than there is room for": func(its: Dictionary) -> void: its["kept"]["ports"]["2"]["allowed"] = range(100, 124),
		"a password that can be read": func(its: Dictionary) -> void: its["secret"] = WORD,
		"a password that is a number": func(its: Dictionary) -> void: its["secret"] = 5,
		"saved: a password that can be read": func(its: Dictionary) -> void: its["kept"]["secret"] = WORD,
		"locked with a password of ours": func(its: Dictionary) -> void: its.merge({"locked": true, "secret": SecretWord.scramble("ours")}, true),
		"in, and locked": func(its: Dictionary) -> void: its.merge({"locked": true, "let_in": true}, true),
		"in, without a password": func(its: Dictionary) -> void: its.erase("secret"),
		"in, without power": func(its: Dictionary) -> void: its["plugged"] = false,
		"half in": func(its: Dictionary) -> void: its["let_in"] = "yes",
		"saved: words": func(its: Dictionary) -> void: its["kept"] = "all of it",
	}
	for label: String in wrong:
		var broken: Dictionary = data.duplicate(true)
		wrong[label].call(broken["devices"][K24])
		check(not loads(broken), "refused: " + label)
	var other: Dictionary = data.duplicate(true)
	other["devices"]["switch"]["called"] = "no good"
	check(not loads(other), "refused: a bad name on the one in the garage")


## Spanning tree is only in the save where somebody has turned it off, and one from before there was any has it on.
func test_spanning_tree_in_a_save() -> void:
	var h: GameHost = opened_up()
	var data: Dictionary = saved(h)
	equal([data["devices"][K24]["stp_off"], data["devices"][K24]["kept"]["stp_off"]], [[1.0], [1.0]], "off in VLAN 1, as it came")
	does(h, SetSpanningTreeCommand.new(K24, 1, true))
	does(h, SaveSettingsCommand.new(K24))
	data = saved(h)
	check(not JSON.stringify(data).contains("stp_off"), "on everywhere, so nothing is written")
	equal(box(reloaded(h))["unsaved"], false, "and it is the same when it is read")
	go(h, "garage")
	does(h, SetSpanningTreeCommand.new("switch", 1, false))
	equal(device(reloaded(h), "switch").get("stp_off", []), [1], "the one in the garage keeps it by itself")
