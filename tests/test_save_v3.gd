extends "res://tests/case_firm.gd"
## Version 3 saves, and real version 2 saves carried forward. tests/saves/ holds a game
## that was played to the end of the first customer before there were any others.

const PAID := "res://tests/saves/v2_paid.json"
const INSIDE := "res://tests/saves/v2_inside.json"


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


func test_round_trip() -> void:
	for stage: String in ["zeb", "after"]:
		var first: GameHost = at(stage)
		if stage == "zeb":
			until_asked(first, "tomas")
			does(first, SetMachinePowerCommand.new(machine_id(first, "gittan"), false))
			end_day(first)
		var second: GameHost = host(9)
		check(second.load_save(JSON.parse_string(JSON.stringify(first.to_save())) as Dictionary), "loads")
		equal(second.get_state(), first.get_state(), stage + ": the same state")
		equal(JSON.stringify(second.to_save()), JSON.stringify(first.to_save()), stage + ": it would save the same")
		days_until(first, int(firm(first)["day"]) + 40)
		days_until(second, int(firm(second)["day"]) + 40)
		equal(second.get_state(), first.get_state(), stage + ": and it carries on the same")


func test_a_planned_stop_is_kept() -> void:
	var first: GameHost = at("tomas")
	until_asked(first, "ingegerd")
	does(first, OrderItemCommand.new("mem2"))
	delivered(first)
	does(first, PlanStopCommand.new(["mem2"], "tonight", false))
	var second: GameHost = host()
	check(second.load_save(JSON.parse_string(JSON.stringify(first.to_save())) as Dictionary), "loads")
	equal(firm(second)["stop"], {"what": ["mem2"], "when": "tonight", "told": false}, "still tonight")
	end_day(second)
	equal(device(second, "server")["memory"]["total"], 2048, "and it is done")


func test_a_version_2_save() -> void:
	var old: Dictionary = _read(PAID)
	equal(int(old["version"]), 2, "a version 2 save")
	var kept: Dictionary = old.duplicate(true)
	var h: GameHost = host()
	check(h.load_save(old), "it loads")
	equal(old, kept, "and is not changed itself")
	equal([firm(h)["day"], firm(h)["money"], firm(h)["name"]], [int(old["day"]), int(old["firm"]["money"]), "Cheap IT"], "nothing is lost")
	var micke: Dictionary = person(h, "micke")
	equal([micke["state"], micke["name_ip"], micke["reached_day"], micke["memory"]], ["paid", old["firm"]["customers"]["micke"]["name_ip"], int(old["firm"]["customers"]["micke"]["reached_day"]), 256], "Micke")
	equal([device(h, "server")["machines"][0]["customer"], device(h, "server")["place"]], ["micke", "tyres"], "the machine with the page is his")
	equal(device(h, "router5")["rules"], [_kept(1, rule(22, "192.168.1.6")), _kept(2, rule(80, "192.168.1.6"))], "each opening and its forward are one rule")
	equal(tries(h).map(func(tried: Dictionary) -> Array: return [tried["port"], tried["code"]]), [[22, "OK"], [80, "OK"]], "SSH and the web page both work")
	equal(allow(h, 443, "192.168.1.6"), 3, "the next id")
	does(h, RemoveRuleCommand.new("router5", 3))
	var paid: int = int(old["firm"]["invoices"][0]["paid_day"])
	equal(person(h, "gittan")["ask_day"], paid + 5, "Gittan writes five days after he paid")
	equal(tries(h)[-1]["code"], "OK", "and he still gets in")
	_play_to_the_end(h)


func test_a_version_2_save_from_long_ago() -> void:
	var old: Dictionary = _read(PAID)
	var h: GameHost = host()
	old["firm"]["day"] = int(old["firm"]["day"]) + 40
	old["day"] = int(old["day"]) + 40
	check(h.load_save(old), "it loads")
	equal(person(h, "gittan")["ask_day"], int(firm(h)["day"]) + 1, "tomorrow, not in the past")


func test_a_version_2_save_with_micke_still_there() -> void:
	var h: GameHost = host()
	check(h.load_save(_read(INSIDE)), "it loads")
	equal([firm(h)["visit"]["state"], person(h, "micke")["state"], person(h, "gittan")["ask_day"], firm(h)["current"]], ["here", "inside", -1, "micke"], "nobody else yet")
	end_day(h)
	for port: int in [22, 80]:
		allow(h, port, "192.168.1.6")
	equal(tries(h)[-1]["code"], "OK", "he gets in")
	does(h, SendInvoiceCommand.new())
	end_day(h)
	equal(person(h, "gittan")["ask_day"], int(firm(h)["day"]) + 5, "and then Gittan is on her way")


func _kept(id: int, wanted: Dictionary) -> Dictionary:
	var out: Dictionary = {"id": id}
	out.merge(wanted)
	return out


## The rules a version 2 router comes out with.
func _joined(openings: Array, forwards: Array) -> Array:
	var old: Dictionary = _read(PAID)
	old["devices"]["router5"]["rules"] = openings
	old["devices"]["router5"]["forwards"] = forwards
	var box: Dictionary = SaveFile.migrate(old)["devices"]["router5"]
	check(not box.has("forwards") and not box.has("next_forward_id"), "no forwards left")
	equal(box["next_rule_id"], (box["rules"] as Array).size() + 1, "the next id")
	check(host().load_save(SaveFile.migrate(old)), "and it loads")
	return (box["rules"] as Array).map(func(made: Dictionary) -> Array:
		return [made["from"], made["proto"], made["port"], made["to_ip"], made["to_port"]])


func test_openings_and_forwards_become_rules() -> void:
	var a: String = "192.168.1.6"
	var b: String = "192.168.1.7"
	var ssh: Dictionary = {"id": 1, "proto": "tcp", "port": 22, "from": "any"}
	var all: Dictionary = {"id": 2, "proto": "any", "port": 0, "from": "192.0.2.44"}
	var to_a: Dictionary = {"id": 1, "proto": "tcp", "port": 22, "to_ip": a, "to_port": 2222}
	var all_to_b: Dictionary = {"id": 2, "proto": "any", "port": 0, "to_ip": b, "to_port": 0}
	equal(_joined([ssh], []), [], "an opening with no forward did nothing")
	equal(_joined([], [to_a]), [], "nor a forward with no opening")
	equal(_joined([{"id": 1, "proto": "udp", "port": 22, "from": "any"}], [to_a]), [], "nor two of different kinds")
	equal(_joined([ssh], [to_a]), [["any", "tcp", 22, a, 2222]], "the two halves")
	equal(_joined([ssh], [all_to_b]), [["any", "tcp", 22, b, 0]], "the narrower port of the two")
	equal(_joined([all], [to_a]), [["192.0.2.44", "tcp", 22, a, 2222]], "whichever half it is in")
	equal(_joined([ssh, all], [all_to_b, to_a]), [["any", "tcp", 22, a, 2222], ["192.0.2.44", "any", 0, b, 0]], "one port before all ports, and nothing that is never reached")


## From the version 2 save, on a plan whose address changes, to the month that closes.
func _play_to_the_end(h: GameHost) -> void:
	until_asked(h, "gittan")
	does(h, ChangePlanCommand.new("foretag"))
	end_day(h)
	fails(tries(h)[0], "NAME_POINTS_ELSEWHERE", "a new plan, a new address")
	does(h, PointNameCommand.new())
	for customer: String in ["gittan", "zeb", "tomas", "ingegerd"]:
		until_asked(h, customer)
		serve(h, customer)
		until_paid(h, customer)
	move_server(h)
	while str(firm(h)["chapter"]["state"]) == "open" and int(firm(h)["day"]) < 300:
		end_day(h)
	does(h, CloseChapterCommand.new())
	equal([firm(h)["chapter"]["state"], troubles(h)], ["closed", {}], "played to the end on day %d" % int(firm(h)["day"]))


func test_what_cannot_be_used() -> void:
	var h: GameHost = at("ingegerd")
	var good: Dictionary = h.to_save()
	var state: Dictionary = h.get_state()
	var cases: Dictionary = {}
	for label: String in ["a customer missing", "a state that does not exist", "a want that does not exist", "a home nobody has", "an invoice to nobody",
			"a machine for nobody", "a part the shop never had", "a place that does not exist", "a third address", "an extra address in a strange state",
			"no months", "no chapter", "a move to nowhere", "a stop for nothing"]:
		cases[label] = good.duplicate(true)
	cases["a customer missing"]["firm"]["customers"].erase("zeb")
	cases["a state that does not exist"]["firm"]["customers"]["zeb"]["state"] = "talked"
	cases["a want that does not exist"]["firm"]["customers"]["zeb"]["want"] = "gold"
	cases["a home nobody has"]["firm"]["customers"]["zeb"]["home"] = "pc1"
	cases["an invoice to nobody"]["firm"]["invoices"][0]["customer"] = "lasse"
	cases["a machine for nobody"]["server"]["machines"][0]["customer"] = "lasse"
	cases["a part the shop never had"]["server"]["parts"] = ["turbo"]
	cases["a place that does not exist"]["server"]["place"] = "roof"
	cases["a third address"]["devices"]["router5"]["rules"][0]["outside"] = 3
	cases["an extra address in a strange state"]["firm"]["fibre"]["extra"]["state"] = "soon"
	cases["no months"]["firm"].erase("months")
	cases["no chapter"]["firm"].erase("chapter")
	cases["a move to nowhere"]["firm"]["move"]["state"] = "moon"
	cases["a stop for nothing"]["firm"]["stop"] = {"what": [], "when": "tonight", "told": true}
	for label: String in cases:
		check(not h.load_save(cases[label]), label + " is not taken")
	equal(h.get_state(), state, "and the game is as it was")
	equal(SaveFile.migrate({"version": 2}), {}, "an empty old save cannot be used")
	equal(SaveFile.migrate({"version": 2, "devices": {}, "firm": {}, "server": {}}), {}, "nor one with nothing in it")


## Older games let the router fetch an address on the very network it had inside. Such a save
## still loads, says what is wrong when the page is applied, and can be put right.
func test_a_save_with_the_isps_numbers_inside() -> void:
	var old: Dictionary = _read("res://tests/saves/v3_month.json")
	var router: Dictionary = old["devices"]["router5"] as Dictionary
	router["wan_mode"] = "auto"
	for port_name: String in ["lan1", "lan2", "lan3", "lan4"]:
		router["ports"][port_name]["ip"] = "203.0.113.200"
	router["dhcp"]["on"] = false
	var h: GameHost = host()
	check(h.load_save(old), "it loads")
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "and once more, as version 4")
	equal(str(h.submit(SetInternetCommand.new("router5", "auto"))["code"]), "OVERLAPS", "the internet page says why")
	does(h, SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"))
	does(h, SetInternetCommand.new("router5", "auto"))


## A stop for something that was never bought is dropped when the save is read. Nothing comes free.
func test_a_planned_stop_that_cannot_be() -> void:
	for what: Array in [["xyz"], ["mem2"], ["move"], ["mem2", "mem2"]]:
		var first: GameHost = at("tomas")
		var data: Dictionary = JSON.parse_string(JSON.stringify(first.to_save())) as Dictionary
		data["firm"]["stop"] = {"what": what, "when": "tonight", "told": true}
		var second: GameHost = host()
		check(second.load_save(data), "%s: the game is kept" % [what])
		equal(firm(second)["stop"], {}, "%s: the stop is not" % [what])
		end_day(second)
		equal(device(second, "server")["memory"]["total"], 1024, "%s: no free memory" % [what])


## What comes over the wire with a field missing or of the wrong kind does nothing at all.
func test_a_broken_command_does_nothing() -> void:
	var h: GameHost = at("tomas")
	var before: String = JSON.stringify(h.to_save())
	for data: Dictionary in [{"type": "set_power"}, {"type": "set_power", "device_id": "server", "on": null}, {"type": "end_day"}, {"type": "end_day", "to_day": []},
			{"type": "end_day", "to_day": 70.5}, {"type": "end_day", "to_day": NAN}, {"type": "disconnect_cable", "cable_id": 1.5}, {"type": "disconnect_cable", "cable_id": "1"}]:
		check(NetCommand.from_dict(data) == null, "refused: " + str(data))
	for type: String in NetCommand.TYPES:
		check(NetCommand.from_dict(JSON.parse_string(JSON.stringify((load(NetCommand.TYPES[type]) as GDScript).new().to_dict())) as Dictionary) != null, type + " still travels")
	equal(JSON.stringify(h.to_save()), before, "nothing has changed")
