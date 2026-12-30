extends "res://tests/case_firm.gd"
## Version 4 saves, and real version 3 saves carried forward: one from a few days after Zeb
## paid, one where Ingegerd has just written, and one from after the first year.

func _read(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v3_%s.json" % name)) as Dictionary


func _loaded(name: String) -> GameHost:
	var h: GameHost = host()
	var old: Dictionary = _read(name)
	var kept: Dictionary = old.duplicate(true)
	check(h.load_save(old), name + " loads")
	equal(old, kept, name + " is not changed itself")
	equal([firm(h)["day"], firm(h)["money"], (firm(h)["orders"] as Array).size()], [int(old["day"]), int(old["firm"]["money"]), (old["firm"]["orders"] as Array).size()], name + ": nothing is lost")
	return h


## What the guide says. These games never had the early steps, so they are filled in.
func _step(h: GameHost) -> String:
	var state: Dictionary = h.get_state()
	state["jobs"] = [true, true, true]
	state["firm"]["online"] = [true, true, true, true]
	state["firm"]["seen"]["mail_reply_3"] = true
	return Guide.step(state)


func test_round_trip() -> void:
	var first: GameHost = at("apart")
	does(first, SetPortVlanCommand.new("switch", "9", "trunk", 20, [1]))
	does(first, SetRouterNetCommand.new("router5", 0, net_of("10.77.0.1", "lan2", 77, "Guests", "255.255.0.0")))
	does(first, SetDhcpCommand.new("router5", true, "10.77.1.1", "10.77.2.2", 3))
	does(first, SetReachCommand.new("router5", 3, 1, false))
	does(first, CreateMachineCommand.new("tagged", 64, 2, "barkbat", "10.77.0.9", "255.255.0.0", "10.77.0.1", "", 77))
	var second: GameHost = host(9)
	check(second.load_save(JSON.parse_string(JSON.stringify(first.to_save())) as Dictionary), "loaded")
	equal(second.get_state(), first.get_state(), "the same state")
	equal(JSON.stringify(second.to_save()), JSON.stringify(first.to_save()), "it would save the same")
	for h: GameHost in [first, second]:
		until_asked(h, "tomas")
	equal(second.get_state(), first.get_state(), "and it carries on the same")


func test_zeb_had_paid_and_tomas_was_on_his_way() -> void:
	var h: GameHost = _loaded("zeb")
	var day: int = int(firm(h)["day"])
	equal([firm(h)["net"]["state"], firm(h)["net"]["day"], person(h, "tomas")["ask_day"]], ["none", day + 1, -1], "it comes up tomorrow, and he waits")
	var box: Dictionary = device(h, "router5")
	equal([box["model"], (box["nets"] as Array).size(), box["nets"][0]["ip"], box["dhcp"]["on"], box["dhcp"]["first"]], ["r5", 1, "192.168.1.1", true, "192.168.1.100"], "the router as it was")
	equal([device(h, "switch")["model"], device(h, "switch")["managed"], device(h, "switch")["vlans"]], ["s24", false, [{"id": 1, "name": "Office"}]], "the switch too")
	for customer: String in ["micke", "gittan", "zeb"]:
		equal(ask(h, customer)[-1]["code"], "OK", customer + " still gets in")
	for customer: String in ["tomas", "ingegerd"]:
		until_asked(h, customer)
		serve(h, customer)
		until_paid(h, customer)
	equal(troubles(h), {}, "and it can be played on")


func test_ingegerd_had_written() -> void:
	var h: GameHost = _loaded("tomas")
	equal([person(h, "tomas")["state"], person(h, "ingegerd")["state"]], ["paid", "asked"], "nobody is sent back")
	end_day(h)
	equal([firm(h)["net"]["state"], firm(h)["current"]], ["asked", "ingegerd"], "both at once")
	equal(_step(h), "ingegerd_read", "she comes first")
	serve(h, "ingegerd")
	equal(_step(h), "net_read", "and then this")
	until_paid(h, "ingegerd")
	new_boxes(h)
	office_apart(h)
	equal([firm(h)["net"]["state"], person(h, "tomas")["ask_day"] == _read("tomas")["firm"]["customers"]["tomas"]["ask_day"]], ["done", true], "done, and Tomas is not asked again")


func test_after_the_first_year() -> void:
	var h: GameHost = _loaded("closed")
	equal(firm(h)["chapter"]["state"], "closed", "it stays closed")
	new_boxes(h)
	office_apart(h)
	equal([firm(h)["net"]["state"], troubles(h)], ["done", {}], "and it can still be done")


func test_what_cannot_be_used() -> void:
	var h: GameHost = at("apart")
	does(h, SetPortVlanCommand.new("switch", "9", "trunk", 1, [20]))
	var good: Dictionary = h.to_save()
	var state: Dictionary = h.get_state()
	var net_two: Callable = func(data: Dictionary) -> Dictionary: return data["devices"]["router5"]["nets"][1]
	var switch_in: Callable = func(data: Dictionary) -> Dictionary: return data["devices"]["switch"]
	var cases: Dictionary = {
		"no model": func(d: Dictionary) -> void: d["devices"]["switch"].erase("model"),
		"a router for a switch": func(d: Dictionary) -> void: d["devices"]["switch"]["model"] = "r8",
		"no VLANs": func(d: Dictionary) -> void: switch_in.call(d)["vlans"] = [],
		"a VLAN twice": func(d: Dictionary) -> void: switch_in.call(d)["vlans"].append({"id": 20, "name": ""}),
		"VLAN 5000": func(d: Dictionary) -> void: switch_in.call(d)["vlans"].append({"id": 5000, "name": ""}),
		"half a VLAN": func(d: Dictionary) -> void: switch_in.call(d)["vlans"].append({"id": 20.5, "name": ""}),
		"a VLAN without a name": func(d: Dictionary) -> void: switch_in.call(d)["vlans"].append({"id": 30}),
		"a port in no VLAN": func(d: Dictionary) -> void: switch_in.call(d)["ports"]["1"]["vlan"] = 30,
		"a strange mode": func(d: Dictionary) -> void: switch_in.call(d)["ports"]["1"]["mode"] = "both",
		"a trunk for a VLAN that is gone": func(d: Dictionary) -> void: switch_in.call(d)["ports"]["9"]["allowed"] = [30],
		"an access port that carries more": func(d: Dictionary) -> void: switch_in.call(d)["ports"]["1"]["allowed"] = [1],
		"VLANs on the old switch": func(d: Dictionary) -> void: switch_in.call(d)["model"] = "s24",
		"two networks on the old router": func(d: Dictionary) -> void: d["devices"]["router5"]["model"] = "r5",
		"no networks": func(d: Dictionary) -> void: d["devices"]["router5"]["nets"] = [],
		"no first network": func(d: Dictionary) -> void: d["devices"]["router5"]["nets"].remove_at(0),
		"a network twice": func(d: Dictionary) -> void: net_two.call(d)["id"] = 1,
		"networks that overlap": func(d: Dictionary) -> void: net_two.call(d)["ip"] = "192.168.1.99",
		"a network on no port": func(d: Dictionary) -> void: net_two.call(d)["port"] = "lan9",
		"a network on the internet port": func(d: Dictionary) -> void: net_two.call(d)["port"] = "wan",
		"a tag too big": func(d: Dictionary) -> void: net_two.call(d)["tag"] = 4095,
		"a bad address": func(d: Dictionary) -> void: net_two.call(d)["ip"] = "10.10.10",
		"a bad mask": func(d: Dictionary) -> void: net_two.call(d)["mask"] = "255.0.255.0",
		"a range backwards": func(d: Dictionary) -> void: net_two.call(d)["dhcp"] = {"on": true, "first": "10.10.10.9", "last": "10.10.10.2", "leases": {}},
		"no leases": func(d: Dictionary) -> void: net_two.call(d)["dhcp"].erase("leases"),
		"reach to nowhere": func(d: Dictionary) -> void: net_two.call(d)["reach"] = [7],
		"reach to itself": func(d: Dictionary) -> void: net_two.call(d)["reach"] = [2],
		"no reach": func(d: Dictionary) -> void: net_two.call(d).erase("reach"),
		"a machine with a tag too big": func(d: Dictionary) -> void: d["server"]["machines"][0]["vlan"] = 9999,
		"a machine without one": func(d: Dictionary) -> void: d["server"]["machines"][0].erase("vlan"),
		"a stop for boxes that are in already": func(d: Dictionary) -> void: d["firm"]["stop"] = {"what": ["network"], "when": "tonight", "told": true},
		"no step": func(d: Dictionary) -> void: d["firm"].erase("net"),
		"a step that does not exist": func(d: Dictionary) -> void: d["firm"]["net"]["state"] = "soon",
		"a step without a day": func(d: Dictionary) -> void: d["firm"]["net"].erase("day"),
	}
	for label: String in cases:
		var broken: Dictionary = good.duplicate(true)
		(cases[label] as Callable).call(broken)
		check(broken != good, label + " is a change")
		check(not h.load_save(broken), label + " is not taken")
	equal(h.get_state(), state, "and the game is as it was")
	check(h.load_save(good), "the good one still loads")
	equal(SaveFile.migrate({"version": 3, "devices": {}, "firm": {}, "server": {}}), {}, "an old one with nothing in it")
