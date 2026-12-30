extends "res://tests/case.gd"
## Saves with a server and a customer in them, and saves from before there were any.

const PATH := "user://test_save_v2.json"


func _json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data)) as Dictionary


## A game in the middle of everything. Without `left` Micke is still there.
func _played(seed_value: int, left: bool = true) -> GameHost:
	var h: GameHost = host(seed_value)
	online(h, "bas", "auto")
	if not left:
		micke_here(h)
		dhcp(h)
		machine(h)
		return h
	micke_gone(h)
	doors(h)
	does(h, RemoveRuleCommand.new("router5", allow(h, 0, "192.168.1.30", {"from": "192.0.2.44", "proto": "udp"})))
	machine(h, "spare", "192.168.1.31", 64, 2)
	does(h, SetFirmNameCommand.new("Nätfix"))
	tries(h)
	does(h, SendInvoiceCommand.new())
	return h


func _onward(h: GameHost) -> Array:
	var out: Array = []
	out.append(ping(h, "pc1", "192.168.1.30"))
	out.append(ping(h, "pc1", "vrangbo.example"))
	out.append(does(h, AskMickeCommand.new()))
	var made: int = allow(h, 443, "192.168.1.5")
	out.append(does(h, AddRuleCommand.new("router5", {"action": "block", "from": "192.0.2.7", "port": 0})))
	out.append(does(h, MoveRuleCommand.new("router5", int(out[-1]["rule_id"]), -1)))
	out.append(does(h, ChangeRuleCommand.new("router5", made, rule(443, "192.168.1.6"))))
	out.append(does(h, CreateMachineCommand.new("new", 64, 2, "barkbat", "192.168.1.33", "255.255.255.0", "")))
	out.append(end_day(h))
	unplug(h, "router5/wan")
	cable(h, "fibre/lan", "router5/wan")
	days_until(h, 60)
	out.append(ping(h, "pc1", "192.168.1.5"))
	out.append(h.get_state())
	return out


func test_round_trip() -> void:
	for left: bool in [true, false]:
		var first: GameHost = _played(11, left)
		check(SaveFile.write(first.to_save(), PATH), "written")
		var second: GameHost = host(5)
		check(second.load_save(SaveFile.read(PATH)), "loaded")
		equal(second.get_state(), first.get_state(), "the same state")
		equal(_json(second.to_save()), _json(first.to_save()), "it would save the same")
		equal(_onward(second), _onward(first), "and it carries on the same")
		SaveFile.erase(PATH)


func test_same_seed_and_replay() -> void:
	var first: GameHost = _played(42)
	var out: Array = _onward(first)
	equal(_onward(_played(42)), out, "two runs with one seed")
	var second: GameHost = host(42)
	for entry: Dictionary in first.get_log():
		check(bool(second.submit(NetCommand.from_dict(_json(entry)))["ok"]), "%s is accepted again" % entry["type"])
	equal(second.to_save(), first.to_save(), "the log gives the same game")


## The evening an older game was left on: online, with a delivery on its way.
func _older(seed_value: int) -> GameHost:
	var h: GameHost = host(seed_value)
	online(h, "bas", "auto")
	does(h, StoreDeviceCommand.new("router"))
	does(h, OrderItemCommand.new("s8"))
	return h


func test_a_version_1_save() -> void:
	var old: Dictionary = _json(_older(3).to_save())
	old["version"] = 1
	old.erase("server")
	for key: String in ["server", "laptop"]:
		old["devices"].erase(key)
	for key: String in ["model", "nets", "rules", "next_rule_id", "extra_ip"]:
		old["devices"]["router5"].erase(key)
	for key: String in ["name", "visit", "first", "customers", "invoices", "stop", "stops", "move", "months", "month_lines", "chapter", "net"]:
		old["firm"].erase(key)
	old["firm"]["fibre"].erase("extra")
	var kept: Dictionary = old.duplicate(true)
	var h: GameHost = host()
	check(h.load_save(old), "it loads")
	equal(old, kept, "and is not changed itself")
	var same: GameHost = _older(3)
	var expected: Dictionary = same.get_state()
	expected["firm"]["clock"] = 970
	equal(h.get_state(), expected, "nothing is lost and nothing new has happened, and the evening begins again")
	for target: String in ["stadsnat.example", "192.168.1.20", "203.0.113.1"]:
		equal(ping(h, "pc1", target), ping(same, "pc1", target), "the same answer from " + target)
	micke_gone(h)
	doors(h)
	equal(tries(h).size(), 2, "and it can be played on")
	equal(int(SaveFile.migrate(old)["version"]), SaveFile.VERSION, "a save of this version comes out")
	equal(SaveFile.migrate({"version": 1}), {}, "an empty old save cannot be used")


func test_a_save_that_cannot_be_used() -> void:
	var h: GameHost = _played(6)
	var good: Dictionary = h.to_save()
	var state: Dictionary = h.get_state()
	var cases: Dictionary = {}
	for label: String in ["no server", "a machine too big", "a machine twice", "no name on a machine", "a visit that does not exist",
			"a customer state that does not exist", "a bad firm name", "half an invoice", "a rule for another protocol", "a rule that does nothing", "a rule to nowhere", "a rule twice", "no rules",
			"a lease for nobody", "three jobs"]:
		cases[label] = good.duplicate(true)
	cases["no server"].erase("server")
	cases["a machine too big"]["server"]["machines"][0]["memory"] = 4096
	cases["a machine twice"]["server"]["machines"][1]["id"] = "vm1"
	cases["no name on a machine"]["server"]["machines"][0]["name"] = ""
	cases["a visit that does not exist"]["firm"]["visit"]["state"] = "asleep"
	cases["a customer state that does not exist"]["firm"]["customers"]["micke"]["state"] = "angry"
	cases["a bad firm name"]["firm"]["name"] = "<b>"
	cases["half an invoice"]["firm"]["invoices"][0].erase("due_day")
	cases["a rule for another protocol"]["devices"]["router5"]["rules"][0]["proto"] = "icmp"
	cases["a rule that does nothing"]["devices"]["router5"]["rules"][0]["action"] = "maybe"
	cases["a rule to nowhere"]["devices"]["router5"]["rules"][0]["to_ip"] = ""
	cases["a rule twice"]["devices"]["router5"]["rules"][1]["id"] = 1
	cases["no rules"]["devices"]["router5"].erase("rules")
	cases["a lease for nobody"]["devices"]["router5"]["nets"][0]["dhcp"]["leases"]["pc9"] = "192.168.1.100"
	cases["three jobs"]["firm"]["first"] = [true, true, true]
	for label: String in cases:
		check(not h.load_save(cases[label]), label + " is not taken")
	equal(h.get_state(), state, "and the game is as it was")
	check(h.load_save(good), "the good one still loads")
