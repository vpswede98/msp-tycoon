extends "res://tests/case_firm.gd"
## Faults found when the one-rule firewall was reviewed. Each stays fixed.


func test_a_rule_without_a_port_is_refused() -> void:
	var h: GameHost = at("micke")
	var open: Dictionary = rule(80, "192.168.1.30")
	open.erase("port")
	var reply: Dictionary = h.submit(AddRuleCommand.new("router5", open))
	equal(reply["code"], "BAD_PORT", "no port is not every port")
	check(not bool(device(h, "router5")["wide_open"]), "nothing stands wide open")


func test_odd_values_from_a_client_are_refused() -> void:
	var h: GameHost = at("micke")
	var before: String = str(device(h, "router5")["rules"])
	for odd: Variant in [null, [], {}, "x", 1.9, "99999999999999999999"]:
		var change := ChangeRuleCommand.new()
		change.read({"device_id": "router5", "rule_id": odd, "rule": rule(81, "192.168.1.30")})
		check(not bool(h.submit(change)["ok"]), "change with id %s" % str(odd))
		var remove := RemoveRuleCommand.new()
		remove.read({"device_id": "router5", "rule_id": odd})
		check(not bool(h.submit(remove)["ok"]), "remove with id %s" % str(odd))
		var move := MoveRuleCommand.new()
		move.read({"device_id": "router5", "rule_id": int(device(h, "router5")["rules"][1]["id"]), "step": odd})
		check(not bool(h.submit(move)["ok"]), "move with step %s" % str(odd))
	equal(str(device(h, "router5")["rules"]), before, "the list is as it was")


func test_when_tomas_moves_his_own_rule_is_named() -> void:
	var h: GameHost = at("after")
	while str(person(h, "tomas")["want"]) != "moved" and int(firm(h)["day"]) < 400:
		if str(person(h, "micke")["want"]) == "more":
			for machine: Dictionary in device(h, "server")["machines"]:
				if str(machine["customer"]) == "micke":
					does(h, SetMachinePowerCommand.new(machine["id"], false))
					does(h, SetMachineCommand.new(machine["id"], 512, machine["disk"], machine["ip"], machine["mask"], machine["gateway"], "micke"))
					does(h, SetMachinePowerCommand.new(machine["id"], true))
			ask(h, "micke")
		end_day(h)
	var tried: Dictionary = ask(h, "tomas")[-1]
	equal(tried["code"], "BLOCKED_BY_FIREWALL", "his new address is not let in")
	check(str(tried).contains("192.0.2.90"), "the rule with his old address is the one named: " + str(tried.get("text", tried)))


func test_a_forgotten_second_address_has_its_own_hint() -> void:
	var h: GameHost = at("gittan")
	equal(Guide.hint(h.get_state(), "gittan"), "ask", "all right at first")
	does(h, SetExtraAddressCommand.new("router5", ""))
	equal(Guide.hint(h.get_state(), "gittan"), "second", "the router has forgotten its second address")


func test_a_block_above_is_called_a_block() -> void:
	var h: GameHost = at("micke")
	does(h, AddRuleCommand.new("router5", rule(8081, "", {"action": "block"})))
	var reply: Dictionary = does(h, AddRuleCommand.new("router5", rule(8081, "192.168.1.30")))
	check(str(reply["text"]).contains("blocks it first"), str(reply["text"]))


func test_a_refused_save_is_set_aside() -> void:
	var folder: String = "user://test_set_aside"
	DirAccess.make_dir_recursive_absolute(folder)
	var path: String = folder + "/save.json"
	check(SaveFile.write({"version": 3}, path), "written")
	SaveFile.set_aside(path)
	check(not FileAccess.file_exists(path) and FileAccess.file_exists(folder + "/save_broken.json"), "it is kept beside")
	check(SaveFile.last_error != "", "and the player is told")
	# Another program holds the place it should go to: a folder of that name cannot be written over.
	DirAccess.remove_absolute(folder + "/save_broken.json")
	DirAccess.make_dir_recursive_absolute(folder + "/save_broken.json/in_the_way")
	check(SaveFile.write({"version": 77}, path), "written again")
	SaveFile.set_aside(path)
	check(not SaveFile.write({"version": 6}, path), "a save that could not be moved is not written over")
	check(SaveFile.last_error != "" and FileAccess.get_file_as_string(path).contains("77"), "it is still there, and the player is told")
	DirAccess.remove_absolute(folder + "/save_broken.json/in_the_way")
	DirAccess.remove_absolute(folder + "/save_broken.json")
	check(SaveFile.write({"version": 6}, path), "once it can be moved, saving works again")
	check(FileAccess.get_file_as_string(folder + "/save_broken.json").contains("77"), "and the old one is beside it")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder + "/save_broken.json")
	DirAccess.remove_absolute(folder)
