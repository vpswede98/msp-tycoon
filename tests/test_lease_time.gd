extends "res://tests/case_site.gd"
## Addresses that are lent for a time: who keeps one, when it ends, what a full range says and the two ways
## out of it. The school is only in the tests: four addresses, three computers, and two laptops that have gone home.

const WEEK := 7 * 1440


func school(minutes: int = WEEK, h: GameHost = host()) -> GameHost:
	_build(h, minutes)
	h._sim.put_in_place("clinic")
	h._sim.put_in_place("hall")
	h._sim.place = "hall"
	return h


func _build(h: GameHost, minutes: int) -> void:
	var devices: Array = [
		{"id": "s_router", "name": "School's router", "kind": "nat_router", "model": "r5", "ports": ["wan", "lan1", "lan2", "lan3", "lan4"],
			"labels": {"wan": "INTERNET", "lan1": "LAN 1", "lan2": "LAN 2", "lan3": "LAN 3", "lan4": "LAN 4"}, "lan_label": "LAN ports",
			"lan": {"name": "School", "ip": "10.1.0.1", "mask": "255.255.255.0", "dhcp": {"first": "10.1.0.10", "last": "10.1.0.13",
				"leases": {"s_gone1": "10.1.0.10", "s_gone2": "10.1.0.11"}}}},
	]
	if minutes > 0:
		(devices[0]["lan"]["dhcp"] as Dictionary).merge({"minutes": minutes, "silent": {"s_gone1": 2 * 1440, "s_gone2": 60}})
	for number: int in [1, 2, 3]:
		devices.append({"id": "s_pc%d" % number, "name": "School PC %d" % number, "kind": "pc", "auto": true, "chooses": true, "ports": ["eth0"], "labels": {"eth0": "network port"}})
	for number: int in [1, 2]:
		devices.append({"id": "s_gone%d" % number, "name": "Teacher's laptop %d" % number, "kind": "pc", "auto": true, "present": false, "ports": ["eth0"], "labels": {"eth0": "network port"}})
	h._sim._sites["hall"] = {"name": "the school", "guest": "", "needs": [], "own": [], "devices": devices,
			"cables": [["s_pc1/eth0", "s_router/lan1"], ["s_pc2/eth0", "s_router/lan2"], ["s_pc3/eth0", "s_router/lan3"]]}


func _pool(h: GameHost) -> Dictionary:
	return device(h, "s_router")["dhcp"]


func _have(h: GameHost) -> Array:
	return [1, 2, 3].map(func(number: int) -> String: return address(h, "s_pc%d" % number))


func set_time(h: GameHost, last: String, minutes: int) -> Dictionary:
	return h.submit(SetDhcpCommand.new("s_router", true, "10.1.0.10", last, 1, minutes))


func test_old_leases_fill_the_range() -> void:
	var h: GameHost = school()
	equal(_have(h), ["10.1.0.12", "10.1.0.13", ""], "two get one and the third does not")
	var result: Dictionary = h._sim.ping("s_pc3", Ip.parse("10.1.0.1"))
	fails(result, "NO_LEASE", "the third")
	texts_filled(result, "a full range")
	for words: String in ["School's router", "all 4", "2 of them"]:
		check(str(result["plain"]).contains(words), "it says " + words)


func test_the_list_says_how_long_is_left() -> void:
	var h: GameHost = school()
	equal(_pool(h)["minutes"], WEEK, "the time it is set to")
	var list: Array = _pool(h)["leases"] as Array
	equal(list.map(func(one: Dictionary) -> Array: return [one["name"], one["silent"], one["left"]]),
			[["Teacher's laptop 1", 2880, WEEK - 2880], ["Teacher's laptop 2", 60, WEEK - 60], ["School PC 1", 0, WEEK], ["School PC 2", 0, WEEK]], "who, how long since, how long left")


func test_a_shorter_time_is_one_cure() -> void:
	var h: GameHost = school()
	check(bool(set_time(h, "10.1.0.13", 1440)["ok"]), "a day")
	equal(_have(h), ["10.1.0.12", "10.1.0.13", "10.1.0.10"], "the one that was gone for two days makes room, and nobody else has to move")
	equal((_pool(h)["leases"] as Array).map(func(one: Dictionary) -> String: return str(one["device"])), ["s_pc3", "s_gone2", "s_pc1", "s_pc2"], "the other laptop still has its own")


func test_a_longer_range_is_another() -> void:
	var h: GameHost = school()
	check(bool(set_time(h, "10.1.0.20", -1)["ok"]), "more addresses")
	equal(_have(h), ["10.1.0.12", "10.1.0.13", "10.1.0.14"], "the next free one")
	equal([_pool(h)["minutes"], (_pool(h)["leases"] as Array).size()], [WEEK, 5], "the time and the old ones are as they were")


func test_waiting_is_enough_in_the_end() -> void:
	var h: GameHost = school()
	days_until(h, firm(h)["day"] + 4)
	equal(address(h, "s_pc3"), "", "after four days nothing has ended")
	days_until(h, firm(h)["day"] + 2)
	equal(_have(h), ["10.1.0.12", "10.1.0.13", "10.1.0.10"], "after six the first one has, and those that are there kept theirs")


func test_it_ends_in_the_middle_of_an_evening_too() -> void:
	var h: GameHost = school(120)
	equal(_have(h), ["10.1.0.10", "10.1.0.12", "10.1.0.13"], "the one from two days ago ended at once")
	check((_pool(h)["leases"] as Array).any(func(one: Dictionary) -> bool: return str(one["device"]) == "s_gone2"), "the one from an hour ago is there")
	for turn: int in 21:
		does(h, SetDhcpCommand.new("s_router", true, "10.1.0.10", "10.1.0.13"))
	check(not (_pool(h)["leases"] as Array).any(func(one: Dictionary) -> bool: return str(one["device"]) == "s_gone2"), "an hour later it is not")
	equal(_have(h), ["10.1.0.10", "10.1.0.12", "10.1.0.13"], "nobody who is there loses anything")


func test_a_pulled_cable_does_not_give_the_address_back() -> void:
	var h: GameHost = school()
	unplug(h, "s_pc1/eth0")
	equal(address(h, "s_pc1"), "", "it cannot use it")
	equal(address(h, "s_pc3"), "", "and nobody else gets it")
	cable(h, "s_pc1/eth0", "s_router/lan1")
	equal(address(h, "s_pc1"), "10.1.0.12", "back in, it has the same one")


func test_times_that_cannot_be() -> void:
	var h: GameHost = school()
	for minutes: int in [1, -5, 525601]:
		refused(set_time(h, "10.1.0.13", minutes), "BAD_LEASE_TIME", "%d minutes" % minutes, "minutes")
	for value: Variant in ["soon", 3.5, null]:
		var data: Dictionary = SetDhcpCommand.new("s_router", true, "10.1.0.10", "10.1.0.13").to_dict()
		data["minutes"] = value
		refused(h.submit(NetCommand.from_dict(data)), "BAD_LEASE_TIME", str(value), "minutes")
	equal(_pool(h)["minutes"], WEEK, "nothing changed")
	check(bool(set_time(h, "10.1.0.13", 0)["ok"]), "no time at all is allowed")
	check(not _pool(h).has("minutes"), "and then there is none")
	equal(address(h, "s_pc3"), "10.1.0.10", "without a time those that are gone give theirs back")


func test_the_time_goes_along_with_the_network() -> void:
	var h: GameHost = school()
	does(h, SetRouterNetCommand.new("s_router", 1, {"name": "Rooms", "dhcp": {"on": true, "first": "10.1.0.10", "last": "10.1.0.12"}}))
	equal(_pool(h)["minutes"], WEEK, "left out it stays")
	does(h, SetRouterNetCommand.new("s_router", 1, {"dhcp": {"on": true, "first": "10.1.0.10", "last": "10.1.0.12", "minutes": 60}}))
	equal(_pool(h)["minutes"], 60, "and it can be set there")
	refused(h.submit(SetRouterNetCommand.new("s_router", 1, {"dhcp": {"on": true, "first": "10.1.0.10", "last": "10.1.0.12", "minutes": 1}})), "BAD_LEASE_TIME", "a minute", "minutes")
	equal(NetCommand.from_dict(SetDhcpCommand.new("s_router", true, "10.1.0.10", "10.1.0.12", 1, 60).to_dict()).to_dict()["minutes"], 60, "the command travels")


func test_saved_and_loaded() -> void:
	var h: GameHost = school()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	var again: GameHost = _loaded(saved)
	check(again != null, "it loads")
	same(again.get_state(), h.get_state(), "the state")
	equal(JSON.stringify(again.to_save()), JSON.stringify(h.to_save()), "it would save the same")
	days_until(h, firm(h)["day"] + 6)
	days_until(again, firm(again)["day"] + 6)
	equal(_have(again), _have(h), "and the leases end on the same day")


## Nobody has to go home. The clock waits a minute before midnight, so no lease is renewed on the day after.
func test_an_evening_that_goes_on_until_midnight_can_be_saved() -> void:
	var h: GameHost = school()
	does(h, SetDhcpCommand.new("s_router", true, "10.1.0.10", "10.1.0.20", 1, 60))
	for time: int in 165:
		does(h, SetDhcpCommand.new("s_router", true, "10.1.0.10", "10.1.0.20" if time % 2 == 0 else "10.1.0.21", 1))
	equal(int(firm(h)["clock"]), GameDate.DAY_MINUTES - 1, "it does not become midnight")
	var again: GameHost = _loaded(JSON.parse_string(JSON.stringify(h.to_save())))
	check(again != null, "it loads")
	if again != null:
		equal(JSON.stringify(again.to_save()), JSON.stringify(h.to_save()), "it would save the same")
		equal(_have(again), _have(h), "they have the same addresses")
	days_until(h, firm(h)["day"] + 1)
	check(_loaded(JSON.parse_string(JSON.stringify(h.to_save()))) != null, "and it loads the evening after")


func test_spoiled_saves_are_refused() -> void:
	var good: Dictionary = JSON.parse_string(JSON.stringify(school().to_save())) as Dictionary
	for change: Array in [["minutes", 0], ["minutes", 1], ["minutes", "week"], ["minutes", 2.5], ["renewed", {}], ["renewed", []],
			["renewed", {"s_gone1": 1, "s_gone2": 1, "s_pc1": 1, "s_pc3": 1}], ["renewed", {"s_gone1": 1, "s_gone2": 1, "s_pc1": 1, "s_pc2": 99999999}]]:
		var bad: Dictionary = good.duplicate(true)
		bad["devices"]["s_router"]["nets"][0]["dhcp"][change[0]] = change[1]
		check(_loaded(bad) == null, "refused: %s" % str(change))


func _loaded(saved: Dictionary) -> GameHost:
	var out: GameHost = host(7)
	_build(out, WEEK)
	return out if out._sim.load_save(SaveFile.migrate(saved)) else null


func test_without_a_time_everything_is_as_it_was() -> void:
	var h: GameHost = school(0)
	does(h, SetDhcpCommand.new("s_router", true, "10.1.0.10", "10.1.0.13"))
	equal(_have(h), ["10.1.0.12", "10.1.0.13", "10.1.0.10"], "who is not there holds nothing")
	equal(_pool(h).keys(), ["on", "first", "last", "leases"], "no time in the state")
	equal((_pool(h)["leases"][0] as Dictionary).keys(), ["device", "name", "ip"], "nor in the list")
	equal((h.to_save()["devices"]["s_router"]["nets"][0]["dhcp"] as Dictionary).keys(), ["on", "first", "last", "leases"], "nor in the save")
	does(h, SetDhcpCommand.new("s_router", true, "10.1.0.10", "10.1.0.11"))
	var result: Dictionary = h._sim.ping("s_pc2", Ip.parse("10.1.0.1"))
	check(str(result["plain"]).contains("switch on DHCP"), "a full range says what it always said")
