extends "res://tests/case_lab.gd"
## Which port spanning tree shuts, and cables that count as one. The first ones are networks as they are set in a course, some of them wrong in one
## place, with the answer real equipment gives. What each of them goes by is in docs/NOTE_CHECKS.md.


func finds(h: LabHost, what: String, label: String) -> void:
	check(_told(h).has(what), "%s: %s is told of: %s" % [label, what, _told(h)])
	for turn: int in 3:
		for line: Dictionary in LabCheck.say(h.sheet()):
			check(not str(line["text"]).contains("{"), label + ": a gap in: " + str(line["text"]))


func _told(h: LabHost) -> Array:
	return LabCheck.findings(h.sheet()).map(func(one: Dictionary) -> String: return one["what"])


## Its number in a VLAN.
func number(h: LabHost, id: String, first: int, vlan: int = 1) -> int:
	return int(does(h, LabTreeCommand.new(id, vlan, first)).get("first", -5))


## These ports in one group, beside the groups there are.
func group(h: LabHost, id: String, ports: Array, active: bool = true, called: int = 1) -> void:
	var all: Dictionary = (device(h, id).get("bundles", {}) as Dictionary).duplicate(true)
	for port: int in ports:
		all[str(port)] = {"group": called, "active": active}
	does(h, LabBundleCommand.new(id, all))


## What a switch says of one VLAN.
func tree(h: LabHost, id: String, vlan: int = 1) -> Dictionary:
	return device(h, id)["tree"][vlan]


## The ports that are shut in a VLAN.
func waits(h: LabHost, id: String, vlan: int = 1) -> Array:
	var ports: Dictionary = tree(h, id, vlan)["ports"]
	return ports.keys().filter(func(port: String) -> bool: return ports[port]["role"] in ["altn", "back"])


## What has become of a port in a group: [how, why, how many cables they are]
func became(h: LabHost, id: String, port: int) -> Array:
	var its: Dictionary = device(h, id)["grouped"][str(port)]
	return [its["how"], its["why"], its["count"]]


## A computer on port 5 of each of these switches, all on the same network. The first one gets 10.0.0.1.
func _desks(h: LabHost, switches: Array) -> Array[String]:
	return _desks_on(h, switches, 5)


## The same, on another port.
func _desks_on(h: LabHost, switches: Array, port: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in switches:
		out.append(at(h, "10.0.0.%d" % (out.size() + 1)))
		join(h, out[-1] + "/eth0", "%s/%d" % [id, port])
	return out


func _all_reach(h: LabHost, desks: Array[String], label: String) -> void:
	for from: String in desks:
		for i: int in desks.size():
			if desks[i] != from:
				gives(h, from, "10.0.0.%d" % (i + 1), "OK", label)


## A, B and C, each joined to both others: A1-B1, A2-C1, B2-C2.
func _triangle(h: LabHost, model: String = "s8v") -> Dictionary:
	var n: Dictionary = {"a": put(h, model, "A"), "b": put(h, model, "B"), "c": put(h, model, "C")}
	join(h, n["a"] + "/1", n["b"] + "/1")
	join(h, n["a"] + "/2", n["c"] + "/1")
	join(h, n["b"] + "/2", n["c"] + "/2")
	return n


## Two switches with cables between the same ports at both ends.
func _pair(h: LabHost, ports: Array, model: String = "s8v", other: String = "s8v") -> Dictionary:
	var n: Dictionary = {"a": put(h, model, "A"), "b": put(h, other, "B")}
	for port: int in ports:
		join(h, "%s/%d" % [n["a"], port], "%s/%d" % [n["b"], port])
	return n


# 1. Three switches in a triangle, as they come. All have 32768, so the oldest one is the root, and the last port of the last one waits.
func test_01_a_triangle() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _triangle(h)
	var desks: Array[String] = _desks(h, [n["a"], n["b"], n["c"]])
	equal([tree(h, n["a"])["is_root"], tree(h, n["b"])["root"], tree(h, n["c"])["root"]], [true, "A", "A"], "who is the root")
	equal([waits(h, n["a"]), waits(h, n["b"]), waits(h, n["c"])], [[], [], ["2"]], "what waits")
	equal([tree(h, n["b"])["way"], tree(h, n["b"])["cost"], tree(h, n["c"])["way"], tree(h, n["c"])["cost"]], ["1", 4, "1", 4], "the ways there")
	equal((device(h, n["c"])["ports"]["2"] as Dictionary)["held"], [{"vlan": 1, "since": "1"}], "and why, for a screen")
	_all_reach(h, desks, "everybody")
	unplug(h, n["c"] + "/1")
	equal([waits(h, n["c"]), tree(h, n["c"])["way"], tree(h, n["c"])["cost"]], [[], "2", 8], "without its cable to the root the spare opens")
	_all_reach(h, desks, "by the spare")
	number(h, n["c"], 4096)
	equal([tree(h, n["a"])["root"], tree(h, n["a"])["cost"], tree(h, n["c"])["is_root"]], ["C", 8, true], "a lower number, and another root")


# 2. Wrong: the old switch in the cupboard is the root, so what goes between the two quick ones goes through it. The task is to make one of those the root.
func test_02_the_slow_one_is_the_root() -> void:
	var h: LabHost = lab()
	var old: String = put(h, "k24", "Cupboard")
	var one: String = put(h, "m24", "Core1")
	var two: String = put(h, "m24", "Core2")
	join(h, old + "/1", one + "/1")
	join(h, old + "/2", two + "/1")
	join(h, one + "/2", two + "/2")
	var desks: Array[String] = _desks(h, [old, one, two])
	equal([tree(h, one)["cost"], tree(h, two)["cost"], tree(h, two)["root"]], [19, 19, "Cupboard"], "100 Mbit/s costs 19")
	equal([waits(h, old), waits(h, one), waits(h, two)], [[], [], ["2"]], "the quick cable waits")
	equal(devices_in(gives(h, desks[1], "10.0.0.3", "OK", "a long way round")["forward"]).has(old), true, "through the cupboard")
	equal(number(h, one, LabTree.BE_FIRST), 24576, "root primary")
	equal([tree(h, two)["cost"], tree(h, old)["cost"], waits(h, two), waits(h, old)], [4, 19, [], ["2"]], "now the cupboard has the spare")
	equal(devices_in(gives(h, desks[1], "10.0.0.3", "OK", "straight on")["forward"]).has(old), false, "not through the cupboard")
	_all_reach(h, desks, "everybody")


# 3. Two switches share the work: one is the root for VLAN 10, and the other for VLAN 20. Both cables from the third one are used.
func test_03_a_tree_for_each_vlan() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _triangle(h)
	for id: String in n.values():
		for vlan: int in [10, 20]:
			does(h, SetVlanCommand.new(id, vlan, "V%d" % vlan))
		for port: String in ["1", "2"]:
			trunk(h, id, port, 1, [10, 20])
	number(h, n["a"], 24576, 10)
	number(h, n["b"], 28672, 10)
	number(h, n["b"], 24576, 20)
	number(h, n["a"], 28672, 20)
	equal([tree(h, n["c"], 10)["root"], waits(h, n["c"], 10)], ["A", ["2"]], "VLAN 10")
	equal([tree(h, n["c"], 20)["root"], waits(h, n["c"], 20)], ["B", ["1"]], "VLAN 20")
	for vlan: int in [10, 20]:
		access(h, n["a"], "5", vlan)
		access(h, n["c"], "5", vlan)
		var used: LabHost = lab()
		check(used.load_save(JSON.parse_string(JSON.stringify(h.sheet().to_save()))), "a copy to try on")
		var desks: Array[String] = _desks(used, [n["a"], n["c"]])
		var way: Dictionary = gives(used, desks[0], "10.0.0.2", "OK", "in VLAN %d" % vlan)
		equal(devices_in(way["forward"]).has(n["b"]), vlan == 20, "VLAN %d goes by its own root" % vlan)


# 4. Two cables that cross between the same two switches. The port with the lowest number at the root decides, not the one at the switch itself.
func test_04_crossed_cables() -> void:
	var h: LabHost = lab()
	var a: String = put(h, "s8v", "A")
	var b: String = put(h, "s8v", "B")
	join(h, a + "/1", b + "/2")
	join(h, a + "/2", b + "/1")
	equal([tree(h, b)["way"], waits(h, b), waits(h, a)], ["2", ["1"], []], "port 2 leads to port 1 of the root, and is kept")
	number(h, b, 4096)
	equal([tree(h, a)["way"], waits(h, a), waits(h, b)], ["2", ["1"], []], "the same from the other side")


# 5. Two cables as one. Nothing is shut, and one can be pulled out.
func test_05_two_cables_as_one() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _pair(h, [1, 2])
	var desks: Array[String] = _desks(h, [n["a"], n["b"]])
	equal(waits(h, n["b"]), ["2"], "before that one waits")
	group(h, n["a"], [1, 2])
	group(h, n["b"], [1, 2], false, 7)
	equal([became(h, n["a"], 1), became(h, n["a"], 2), became(h, n["b"], 2)], [["in", "", 2], ["in", "", 2], ["in", "", 2]], "one asks, one answers, and the numbers differ")
	equal([waits(h, n["b"]), tree(h, n["b"])["cost"]], [[], 3], "nothing waits, and two cables cost 3")
	equal((tree(h, n["b"])["ports"] as Dictionary).keys(), ["1"], "the group is one port, and the computer has no part in it")
	_all_reach(h, desks, "as one")
	check(not _told(h).any(func(what: String) -> bool: return what.begins_with("BUNDLE")), "nothing to say of it: %s" % [_told(h)])
	unplug(h, n["a"] + "/1")
	equal([became(h, n["a"], 1), became(h, n["a"], 2), tree(h, n["b"])["cost"]], [["dark", "", 0], ["in", "", 1], 4], "one is out")
	_all_reach(h, desks, "by the one that is left")


# 6. Wrong: both ends only answer. Nobody ever asks, so they are two ordinary cables, and one of them waits.
func test_06_both_only_answer() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _pair(h, [1, 2])
	var desks: Array[String] = _desks(h, [n["a"], n["b"]])
	group(h, n["a"], [1, 2], false)
	group(h, n["b"], [1, 2], false)
	equal([became(h, n["a"], 1), became(h, n["b"], 2), waits(h, n["b"])], [["alone", "both_wait", 0], ["alone", "both_wait", 0], ["2"]], "nobody asks")
	_all_reach(h, desks, "it still works")
	finds(h, "BUNDLE_WAIT", "both are passive")
	group(h, n["b"], [1, 2])
	equal([became(h, n["a"], 1), waits(h, n["b"])], [["in", "", 2], []], "one end asks")
	check(not _told(h).has("BUNDLE_WAIT"), "and then it is not told of")


# 7. Wrong: a port in the group has another list of VLANs than the first. It is held back. When the good cable is lost, nothing gets through.
func test_07_one_port_is_set_otherwise() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _pair(h, [7, 8])
	for id: String in n.values():
		does(h, SetVlanCommand.new(id, 20, "Office"))
		trunk(h, id, "7", 1, [20])
		trunk(h, id, "8", 1, [20])
		access(h, id, "5", 20)
		group(h, id, [7, 8])
	var desks: Array[String] = _desks(h, [n["a"], n["b"]])
	equal([became(h, n["a"], 8), waits(h, n["b"], 20)], [["in", "", 2], []], "alike")
	access(h, n["b"], "8", 1)
	equal([became(h, n["b"], 8), became(h, n["a"], 8), became(h, n["a"], 7)], [["apart", "", 0], ["alone", "held", 0], ["in", "", 1]], "port 8 of B is not like port 7")
	_all_reach(h, desks, "by the other cable")
	finds(h, "BUNDLE_APART", "which port")
	unplug(h, n["a"] + "/7")
	for pair: Array in [[desks[0], "10.0.0.2"], [desks[1], "10.0.0.1"]]:
		var result: Dictionary = gives(h, pair[0], pair[1], "PORT_SHUT", "the only cable is held back")
		check(str(result["title"]).contains("held back") and str(result["text"]).contains("port 7"), "and it says so: %s / %s" % [result["title"], result["text"]])
	trunk(h, n["b"], "8", 1, [20])
	_all_reach(h, desks, "set alike again")


# 8. Wrong: only one of the two switches has a group.
func test_08_a_group_at_one_end() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _pair(h, [1, 2])
	var desks: Array[String] = _desks(h, [n["a"], n["b"]])
	group(h, n["b"], [1, 2])
	equal([became(h, n["b"], 1), waits(h, n["b"])], [["alone", "nobody", 0], ["2"]], "nobody answers")
	_all_reach(h, desks, "ordinary ports")
	finds(h, "BUNDLE_NOBODY", "the other end is in no group")


# 9. Wrong: the cables of one group end in two switches. Each is a line of its own then, and the ring has to be broken as before.
func test_09_a_group_to_two_switches() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _triangle(h)
	group(h, n["a"], [2])
	group(h, n["b"], [2])
	group(h, n["c"], [1, 2])
	equal([became(h, n["c"], 1), became(h, n["c"], 2)], [["in", "", 1], ["in", "", 1]], "one cable each")
	equal(waits(h, n["c"]), ["2"], "so one waits")
	finds(h, "BUNDLE_SPLIT", "they lead to two switches")
	h = lab()
	n = _pair(h, [1, 2])
	group(h, n["a"], [1, 2])
	group(h, n["b"], [1], true, 1)
	group(h, n["b"], [2], true, 2)
	equal(waits(h, n["b"]), ["2"], "two groups at the other end are two lines")
	finds(h, "BUNDLE_TWO", "one group at one end and two at the other")


# 10. Two groups in a triangle. The spare is the whole group, and what a group costs decides which one it is.
func test_10_groups_in_a_triangle() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _triangle(h)
	join(h, n["b"] + "/3", n["c"] + "/3")
	group(h, n["b"], [2, 3], true, 4)
	group(h, n["c"], [2, 3], false, 4)
	equal([waits(h, n["c"]), tree(h, n["c"])["cost"]], [["2"], 4], "straight to the root costs 4, and by the group 7")
	var ports: Dictionary = device(h, n["c"])["ports"]
	check(ports["2"].has("held") and ports["3"].has("held"), "both cables of the group wait")
	unplug(h, n["a"] + "/2")
	equal([waits(h, n["c"]), tree(h, n["c"])["cost"], tree(h, n["c"])["way"]], [[], 7, "2"], "and both open")
	_all_reach(h, _desks(h, [n["a"], n["b"], n["c"]]), "by the group")


# ---------------------------------------------------------------------------
# The rest

func test_what_a_way_costs() -> void:
	for one: Array in [[1000, 1, 4], [1000, 2, 3], [1000, 3, -1], [1000, 8, -1], [100, 1, 19], [100, 2, 12], [100, 4, -1]]:
		equal(LabTree.cost_of(one[0], one[1]), one[2], "%d cables of %d Mbit/s" % [one[1], one[0]])
	var h: LabHost = lab()
	var n: Dictionary = _pair(h, [1, 2, 3, 4], "m24", "k24")
	group(h, n["a"], [1, 2])
	group(h, n["b"], [1, 2])
	equal([tree(h, n["b"])["way"], tree(h, n["b"])["cost"], waits(h, n["b"])], ["1", 12, ["3", "4"]], "a cable is as quick as the slower end, and a group beats the ones beside it")


## Nobody has said what more than two cables cost. Only where that decides something is it told that it isn't known.
func test_more_than_two_cables() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _pair(h, [1, 2, 3])
	group(h, n["a"], [1, 2, 3])
	group(h, n["b"], [1, 2, 3])
	equal([tree(h, n["b"])["way"], tree(h, n["b"])["cost"], tree(h, n["b"])["unsure"], waits(h, n["b"])], ["1", -1, "", []], "one way, and what it costs isn't known")
	equal([tree(h, n["a"])["cost"], device(h, n["a"])["port_costs"]["1"]], [0, -1], "at the root")
	var c: String = put(h, "s8v", "C")
	join(h, c + "/1", n["b"] + "/4")
	join(h, c + "/4", n["a"] + "/4")
	equal([tree(h, c)["way"], tree(h, c)["cost"], tree(h, c)["unsure"], waits(h, c)], ["4", 4, "", ["1"]], "by B it costs more than 4 whatever the group costs")
	join(h, c + "/2", n["b"] + "/5")
	join(h, c + "/3", n["b"] + "/6")
	group(h, n["b"], [4, 5, 6], true, 2)
	group(h, c, [1, 2, 3])
	equal([tree(h, c)["cost"], tree(h, c)["unsure"]], [-1, "cost"], "two groups of three can cost less than one cable, or more")
	equal([tree(h, n["a"])["unsure"], tree(h, n["b"])["unsure"], tree(h, n["b"])["way"]], ["", "", "1"], "the other two are as they are")
	_all_reach(h, _desks_on(h, [n["a"], n["b"], c], 8), "everybody is reached either way")
	number(h, c, 4096)
	equal([tree(h, c)["is_root"], tree(h, c)["unsure"], tree(h, n["a"])["unsure"]], [true, "", "cost"], "with C as the root it is A that has two ways")


## Many kinds of groups are too many costs to try, and then none of the ways in a ring is told as sure.
func test_many_kinds_of_groups() -> void:
	var h: LabHost = lab()
	var n: Dictionary = {"a": put(h, "k24", "A"), "b": put(h, "k24", "B"), "c": put(h, "k24", "C")}
	for port: int in [1, 2, 3]:
		join(h, "%s/%d" % [n["a"], port], "%s/%d" % [n["b"], port])
	for port: int in [11, 12, 13, 14]:
		join(h, "%s/%d" % [n["b"], port], "%s/%d" % [n["c"], port])
	group(h, n["a"], [1, 2, 3])
	group(h, n["b"], [1, 2, 3])
	group(h, n["b"], [11, 12, 13, 14], true, 2)
	group(h, n["c"], [11, 12, 13, 14])
	equal([tree(h, n["c"])["unsure"], tree(h, n["c"])["cost"]], ["", -1], "in a row there is only one way")
	join(h, n["a"] + "/20", n["c"] + "/20")
	equal([tree(h, n["a"])["unsure"], tree(h, n["b"])["unsure"], tree(h, n["c"])["unsure"]], ["", "cost", "cost"], "in a ring there are two")


## The number that is low enough, whatever the others have.
func test_becoming_the_root() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _triangle(h)
	equal(number(h, n["c"], LabTree.BE_FIRST), 24576, "24576 when that is enough")
	equal(number(h, n["b"], LabTree.BE_FIRST), 20480, "one step below when it isn't")
	equal(number(h, n["b"], LabTree.BE_FIRST), 20480, "asked again it stays")
	check(tree(h, n["b"])["is_root"], "B is the root")
	number(h, n["a"], 0)
	says_no(h, LabTreeCommand.new(n["b"], 1, LabTree.BE_FIRST), "LAB_TREE_TOP", "nothing is below 0")
	number(h, n["a"], LabTree.ORDINARY)
	check(not device(h, n["a"]).has("tree_first"), "as from the start is nothing to keep")
	var lonely: String = put(h, "s8v")
	equal([tree(h, lonely)["is_root"], number(h, lonely, LabTree.BE_FIRST)], [true, 24576], "one with no cables has only itself")


## Switches that take no part in it, between those that do.
func test_what_nobody_can_know() -> void:
	var h: LabHost = lab()
	var a: String = put(h, "s8v", "A")
	var b: String = put(h, "s8v", "B")
	var plain: String = put(h, "s8", "Plain")
	join(h, a + "/1", plain + "/1")
	join(h, b + "/1", plain + "/2")
	var desks: Array[String] = _desks(h, [a, b])
	_all_reach(h, desks, "there is no ring")
	equal([tree(h, a)["unsure"], tree(h, b)["unsure"]], ["", "between"], "B has A as its root only if the one between passes that on")
	join(h, a + "/2", b + "/2")
	gives(h, desks[0], "10.0.0.2", "NOT_KNOWN", "a ring with one of those in it")
	equal(tree(h, b)["unsure"], "between", "and which port waits depends on it")


## Where it is off there is no tree, and nothing breaks the ring.
func test_turned_off() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _pair(h, [1, 2])
	var desks: Array[String] = _desks(h, [n["a"], n["b"]])
	for id: String in n.values():
		does(h, SetSpanningTreeCommand.new(id, 1, false))
	equal(tree(h, n["b"]), {"on": false}, "nothing to say")
	gives(h, desks[0], "10.0.0.2", "LOOP", "round and round")
	group(h, n["a"], [1, 2])
	group(h, n["b"], [1, 2])
	gives(h, desks[0], "10.0.0.2", "OK", "two cables that count as one are no ring")


## A cable from a switch back to itself.
func test_back_to_itself() -> void:
	for model: String in ["s8v", "m24"]:
		var h: LabHost = lab()
		var a: String = put(h, model, "A")
		join(h, a + "/1", a + "/2")
		equal([waits(h, a), tree(h, a)["ports"]["2"]["role"]], [["2"], "back"], model + ": the higher port waits")
		group(h, a, [1, 2])
		equal([became(h, a, 1), waits(h, a)], [["alone", "itself", 0], ["2"]], model + ": a group doesn't help")
		var other: LabHost = lab()
		check(other.load_save(JSON.parse_string(JSON.stringify(h.sheet().to_save()))), model + ": it can be saved and read")
		equal(JSON.stringify(other.get_state()["devices"]), JSON.stringify(h.get_state()["devices"]), model + ": and is the same")
		says_no(h, ConnectCableCommand.new(a + "/3", a + "/3"), "SAME_DEVICE", model + ": a port to itself")
	var routers: LabHost = lab()
	var r: String = put(routers, "r40", "R")
	says_no(routers, ConnectCableCommand.new(r + "/port1", r + "/port2"), "SAME_DEVICE", "a router is no switch")


## The notes that say what is left out say what is true on a sheet, where messages can go round.
func test_the_notes_know_of_rings() -> void:
	for id: String in ["vlan", "trunk", "cable_snap"]:
		var note: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/notes/%s.json" % id))
		equal([NoteSheet.as_it_is(note, true)["left_out"], NoteSheet.as_it_is(note, false)["left_out"]], [note["left_out_loops"], note["left_out"]], id)
		check(not str(NoteSheet.as_it_is(note, true)["left_out"]).contains("nothing goes round"), id + ": it doesn't say that nothing goes round")


## The address of a switch is reached and answers by the port that is open.
func test_an_address_behind_a_shut_port() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _triangle(h)
	for pair: Array in [["b", "10.0.0.102"], ["c", "10.0.0.103"]]:
		does(h, LabVlanIpCommand.new(n[pair[0]], 1, {"ip": pair[1], "mask": M}))
	# No switch sends a ping here, so it is the computers that ask, and the switches that answer.
	var desks: Array[String] = _desks(h, [n["a"], n["b"], n["c"]])
	gives(h, desks[0], "10.0.0.103", "OK", "from A to C")
	for one: Array in [[desks[1], "10.0.0.103", "from B to C"], [desks[2], "10.0.0.102", "from C to B"]]:
		var way: Dictionary = gives(h, one[0], one[1], "OK", one[2])
		for side: String in ["forward", "back"]:
			check(devices_in(way[side]).has(n["a"]), "%s, %s: by the root, since the cable between them waits: %s" % [one[2], side, devices_in(way[side])])


func test_it_is_kept_and_taken_back() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _pair(h, [1, 2], "s8v", "k24")
	var bare: String = JSON.stringify(h.sheet().to_save())
	check(not bare.contains("bundles") and not bare.contains("tree_first"), "a sheet without any has nothing of it in its file")
	number(h, n["b"], 4096)
	group(h, n["a"], [1, 2])
	group(h, n["b"], [1, 2], false, 3)
	check(device(h, n["b"])["unsaved"], "one that forgets has not saved it")
	var other: LabHost = lab()
	check(other.load_save(JSON.parse_string(JSON.stringify(h.sheet().to_save()))), "it can be saved and read")
	for id: String in n.values():
		equal(JSON.stringify(device(other, id)), JSON.stringify(device(h, id)), "and is the same")
	equal([tree(other, n["a"])["root"], tree(other, n["a"])["cost"]], ["B", 12], "and works")
	for step: int in 3:
		h.undo()
	equal(JSON.stringify(h.sheet().to_save()), bare, "taken back")
	h.redo()
	equal(tree(h, n["b"])["first"], 4096, "and done again")
	var text: String = JSON.stringify(other.sheet().to_save())
	for change: Array in [["\"tree_first\":{\"1\":4096}", "\"tree_first\":{\"1\":4097}"], ["\"tree_first\":{\"1\":4096}", "\"tree_first\":{\"0\":4096}"], ["\"group\":3", "\"group\":25"], ["\"group\":3", "\"group\":\"3\""]]:
		check(text.contains(change[0]), "this is in the file: " + change[0])
		check(not other.load_save(JSON.parse_string(text.replace(change[0], change[1]))), "no sheet: " + change[1])


func test_what_is_refused() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "k24")
	var core: String = put(h, "m24")
	var plain: String = put(h, "s8")
	var computer: String = put(h, "pc")
	does(h, LabVlanIpCommand.new(core, LabVlanIp.ALONE + 5, {"ip": "10.0.5.1", "mask": M}))
	var before: String = JSON.stringify(h.sheet().to_save())
	for id: String in [plain, computer, "d99"]:
		says_no(h, LabTreeCommand.new(id, 1, 4096), "LAB_TREE_NOT_HERE", id)
		says_no(h, LabBundleCommand.new(id, {}), "LAB_BUNDLE_NOT_HERE", id)
	for first: int in [1, 4095, 65536, -4096]:
		says_no(h, LabTreeCommand.new(s, 1, first), "LAB_TREE_NUMBER", str(first))
	for vlan: int in [0, 4095]:
		says_no(h, LabTreeCommand.new(s, vlan, 4096), "BAD_VLAN", "VLAN %d" % vlan)
	for port: String in ["25", "0", "mgmt", "port 1"]:
		says_no(h, LabBundleCommand.new(s, {port: {"group": 1, "active": true}}), "LAB_BUNDLE_PORTS", port)
	says_no(h, LabBundleCommand.new(s, {"1": {"group": 1}}), "LAB_BUNDLE_PORTS", "nothing about who asks")
	for called: int in [0, 25, -1]:
		says_no(h, LabBundleCommand.new(s, {"1": {"group": called, "active": true}}), "LAB_BUNDLE_GROUP", "group %d" % called)
	var many: Dictionary = {}
	for port: int in range(1, 10):
		many[str(port)] = {"group": 1, "active": true}
	says_no(h, LabBundleCommand.new(s, many), "LAB_BUNDLE_FULL", "nine")
	says_no(h, LabBundleCommand.new(core, {"5": {"group": 1, "active": true}}), "LAB_BUNDLE_ALONE", "a port with an address of its own")
	equal(JSON.stringify(h.sheet().to_save()), before, "nothing has changed")
	group(h, core, [6])
	says_no(h, LabVlanIpCommand.new(core, LabVlanIp.ALONE + 6, {"ip": "10.0.6.1", "mask": M}), "LAB_BUNDLE_OWN", "the other way round")
