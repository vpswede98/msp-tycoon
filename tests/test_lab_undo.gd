extends "res://tests/case_lab.gd"
## Taking back and doing again: every kind of command, in both directions, many steps, and in a random order.


func _shown(h: LabHost) -> String:
	var state: Dictionary = h.get_state()
	state["firm"] = {}
	return JSON.stringify(state)


## A network with something of everything in it. Every command that is a step comes back with how the sheet looked before it.
func _build(h: LabHost) -> Array[String]:
	var looks: Array[String] = []
	var step: Callable = func(command: NetCommand) -> void:
		looks.append(_shown(h))
		does(h, command)
	for model: String in ["pc", "pc", "g140", "s8v", "r8", "r40", "internet", "k24"]:
		step.call(LabAddCommand.new(model, 100, 100 + looks.size() * 100))
	for ends: Array in [["d1/eth0", "d4/1"], ["d2/eth0", "d4/2"], ["d3/eth0", "d4/3"], ["d4/8", "d5/lan1"], ["d5/wan", "d7/lan"], ["d5/lan2", "d6/port1"]]:
		step.call(ConnectCableCommand.new(ends[0], ends[1]))
	step.call(SetPcAddressCommand.new("d1", "192.168.0.10", M, "192.168.0.1", "198.51.100.53"))
	step.call(SetServerAddressCommand.new("192.168.0.20", M, "192.168.0.1", "d3"))
	step.call(LabServeCommand.new("d3", ["names", "web"], {"shop.example": "192.168.0.20"}))
	step.call(CreateMachineCommand.new("Web", 128, 4, "tjader", "192.168.0.21", M, "192.168.0.1", "", 0, "d1", "d3", "eth0"))
	step.call(SetVlanCommand.new("d4", 10, "Office"))
	step.call(SetPortVlanCommand.new("d4", "5", "access", 10))
	step.call(SetPortVlanCommand.new("d4", "8", "trunk", 1, [10]))
	step.call(SetSpanningTreeCommand.new("d4", 10, false))
	step.call(SetInternetCommand.new("d5", "auto"))
	step.call(SetDhcpCommand.new("d5", true, "192.168.0.100", "192.168.0.150"))
	step.call(SetRouterNetCommand.new("d5", 0, {"name": "Office", "ip": "10.0.10.1", "mask": M, "port": "lan1", "tag": 10}))
	step.call(SetRouterNetCommand.new("d5", 0, {"name": "Next", "ip": "10.0.9.1", "mask": M30, "port": "lan2", "tag": 0}))
	step.call(AddRuleCommand.new("d5", {"action": "allow", "from": "any", "outside": 1, "proto": "tcp", "port": 80, "to_ip": "192.168.0.20", "to_port": 80}))
	step.call(SetExtraAddressCommand.new("d5", "203.0.113.11"))
	step.call(SetNatCommand.new("d5", false))
	step.call(SetReachCommand.new("d5", 2, 1, false))
	step.call(SetRouterNetCommand.new("d6", 1, {"ip": "10.0.9.2", "mask": M30}))
	step.call(SetRouteCommand.new("d6", 0, "0.0.0.0", "0.0.0.0", "10.0.9.1"))
	step.call(LabNameServerCommand.new("d6", "198.51.100.53"))
	step.call(SetVlanCommand.new("d8", 30, "Lab"))
	step.call(SetPortVlanCommand.new("d8", "3", "access", 30))
	step.call(SetNameCommand.new("d1", "Salle 4"))
	step.call(LabMoveCommand.new("d2", 900, 40))
	step.call(LabTextCommand.new(0, "The office\nis here", 50, 60))
	step.call(LabFrameCommand.new(0, "Office", 10, 10, 500, 400))
	step.call(LabCopyCommand.new(["d1", "d3", "d4", "d5"], 700, 100))
	step.call(LabRemoveCommand.new("d4"))
	step.call(SetServerAddressCommand.new("192.168.0.30", M, "", "d3"))
	return looks


func test_all_the_way_back_and_forth() -> void:
	var h: LabHost = lab()
	check(not h.can_undo() and not h.undo(), "nothing to take back")
	var looks: Array[String] = _build(h)
	var end: String = _shown(h)
	for i: int in range(looks.size() - 1, -1, -1):
		check(h.undo(), "step %d is taken back" % i)
		equal(_shown(h) == looks[i], true, "as it was before step %d" % i)
	check(not h.can_undo(), "back at the beginning")
	while h.can_redo():
		check(h.redo(), "and again")
	equal(_shown(h) == end, true, "as it was at the end")


func test_what_only_asks_is_no_step() -> void:
	var h: LabHost = lab()
	var a: String = at(h, "10.0.0.1")
	var b: String = at(h, "10.0.0.2")
	join(h, a + "/eth0", b + "/eth0")
	h.undo()
	check(h.can_redo(), "one step ahead")
	pinged(h, a, "10.0.0.2")
	does(h, LookupCommand.new(a, "shop.example"))
	check(h.can_redo(), "a ping takes nothing away")
	does(h, LabMoveCommand.new(a, 5, 5))
	check(not h.can_redo(), "something new does")


func test_no_number_twice() -> void:
	var h: LabHost = lab()
	equal(put(h, "pc"), "d1", "the first")
	h.undo()
	equal(put(h, "pc"), "d2", "another number, though the first is gone")
	h.undo()
	h.undo()
	check(not h.can_undo(), "nothing left")


func test_several_as_one_step() -> void:
	var h: LabHost = lab()
	var ids: Array[String] = [put(h, "pc"), put(h, "pc"), put(h, "pc")]
	var told: Array[int] = [0]
	h.state_changed.connect(func(_state: Dictionary) -> void: told[0] += 1)
	var before: String = _shown(h)
	h.begin_step()
	for id: String in ids:
		does(h, LabMoveCommand.new(id, 777, 777))
	h.end_step()
	equal(told[0], 1, "told once")
	h.undo()
	equal(_shown(h) == before, true, "all three back in one step")
	h.begin_step()
	h.end_step()
	check(h.can_redo(), "a step with nothing in it is none")


func test_a_step_that_was_refused_half_way() -> void:
	var h: LabHost = lab()
	put(h, "pc")
	var before: String = _shown(h)
	h.begin_step()
	does(h, LabMoveCommand.new("d1", 5, 5))
	says_no(h, LabMoveCommand.new("d1", -5, 5), "LAB_OFF_SHEET", "outside")
	h.end_step()
	h.drop_step()
	equal(_shown(h) == before, true, "nothing of it is left")
	check(not h.can_redo(), "and it is not there to do again")


func test_a_hundred_steps_and_no_more() -> void:
	var h: LabHost = lab()
	put(h, "pc")
	for i: int in 130:
		does(h, LabMoveCommand.new("d1", i, i))
	var back: int = 0
	while h.undo():
		back += 1
	equal(back, int(LabSim.facts()["undo"]), "as many as are kept")


func test_at_random() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var h: LabHost = lab()
	var looks: Array[String] = _build(h)
	looks.append(_shown(h))
	var at_step: int = looks.size() - 1
	for i: int in 60:
		var back: bool = rng.randi() % 2 == 0
		var went: bool = h.undo() if back else h.redo()
		equal(went, at_step > 0 if back else at_step < looks.size() - 1, "whether there is one")
		at_step += (-1 if back else 1) if went else 0
		equal(_shown(h) == looks[at_step], true, "step %d" % at_step)
