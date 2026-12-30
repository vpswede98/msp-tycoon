extends "res://tests/case_care_c2.gd"
## A computer's own firewall by commands: it comes with the second update, and only what is let in gets in.


func there() -> GameHost:
	var h: GameHost = at("fix")
	drive_to_clinic(h)
	return h


func update(h: GameHost, id: String) -> void:
	does(h, InstallUpdateCommand.new(id))
	does(h, RestartPcCommand.new(id))


func works(h: GameHost, need: String) -> bool:
	return OutWork.works(h._sim).has(need)


func test_it_comes_with_the_restart() -> void:
	var h: GameHost = there()
	refused(h.submit(SetGuardCommand.new("k_rec", true, [JOURNAL])), "NO_FIREWALL", "before the update")
	does(h, InstallUpdateCommand.new("k_rec"))
	equal([device(h, "k_rec")["patch"], device(h, "k_rec")["restart"], device(h, "k_rec")["guard"]["on"]], [2, true, false], "installed, and nothing has changed yet")
	check(works(h, "journal"), "the records open in the treatment room")
	refused(h.submit(SetGuardCommand.new("k_rec", true, [JOURNAL])), "NO_FIREWALL", "before the restart")
	does(h, RestartPcCommand.new("k_rec"))
	equal(device(h, "k_rec")["guard"], {"on": true, "open": []}, "on, and nobody gets in")
	check(not works(h, "journal") and works(h, "rec_out"), "the records do not open, and what goes out does")
	reloaded(h)


func test_every_way_to_let_the_records_through() -> void:
	var from: String = address(there(), "k_treat")
	for one: Array in [[true, [JOURNAL], true], [true, [{"proto": "tcp", "port": 8400, "from": from}], true], [true, [{"proto": "tcp", "port": 0, "from": "any"}], true], [false, [], true],
			[true, [{"proto": "udp", "port": 8400, "from": "near"}], false], [true, [{"proto": "tcp", "port": 8400, "from": "192.0.2.7"}], false], [true, [SHARES], false]]:
		var h: GameHost = there()
		update(h, "k_rec")
		does(h, SetGuardCommand.new("k_rec", one[0], one[1]))
		equal(works(h, "journal"), one[2], "with %s" % str(one))
		update(h, "k_treat")
		equal(care_of(h).is_done("fix"), one[2], "the evening is done when they open: %s" % str(one))
		reloaded(h)


func test_a_list_that_cannot_be() -> void:
	var h: GameHost = there()
	update(h, "k_rec")
	var before: String = JSON.stringify(h.to_save())
	var many: Array = []
	for port: int in 9:
		many.append({"proto": "tcp", "port": 8400 + port, "from": "near"})
	refused(h.submit(SetGuardCommand.new("k_rec", true, many)), "LIST_FULL", "nine lines", "open")
	for bad: Variant in [{"proto": "tcp", "port": 70000, "from": "near"}, {"proto": "tcp", "port": -1, "from": "near"}, {"proto": "icmp", "port": 1, "from": "near"}, {"proto": "tcp", "port": 1, "from": "the moon"}, {"port": 1}, "8400"]:
		refused(h.submit(SetGuardCommand.new("k_rec", true, [bad])), "BAD_VALUE", str(bad), "open")
	equal(JSON.stringify(h.to_save()), before, "nothing has changed")


## The copy to the treatment room goes to its shared files.
func test_the_copy_to_the_treatment_room() -> void:
	var h: GameHost = there()
	equal(does(h, CopyNowCommand.new(1))["patients"], 1914, "before the update")
	update(h, "k_treat")
	var tried: Dictionary = does(h, CopyNowCommand.new(1))
	equal([tried["patients"], tried["connect"]["code"]], [0, "BLOCKED_BY_THE_COMPUTER"], "after it")
	does(h, SetGuardCommand.new("k_treat", true, [SHARES]))
	equal(does(h, CopyNowCommand.new(1))["patients"], 1914, "with 445 let in")


func test_the_update_can_be_taken_off() -> void:
	var h: GameHost = there()
	refused(h.submit(UndoUpdateCommand.new("k_rec")), "NOTHING_THERE", "nothing to take off")
	update(h, "k_rec")
	check(not works(h, "journal"), "the records do not open")
	does(h, UndoUpdateCommand.new("k_rec"))
	equal([device(h, "k_rec")["patch"], device(h, "k_rec")["restart"], device(h, "k_rec")["guard"]], [1, false, {"on": false, "open": []}], "as it was")
	check(works(h, "journal"), "and they open")
	update(h, "k_treat")
	check(care_of(h).is_done("fix"), "it has had it, and the records open")
	reloaded(h)


func test_nothing_of_it_while_it_is_off() -> void:
	var h: GameHost = at(5)
	Care.forced_c2 = 0
	go(h, "mill")
	does(h, InstallUpdateCommand.new("m_saw"))
	does(h, RestartPcCommand.new("m_saw"))
	equal([device(h, "m_saw")["patch"], device(h, "m_saw")["guard"]], [1, {"on": false, "open": []}], "one update, and no firewall")
