extends "res://tests/case_school.gd"
## The school's computer room: what is wrong, every way out of it, and what each way leads to.


func test_as_it_is_found() -> void:
	for day: int in [TUESDAY, 9, 10, 11, 14, 60, 87, 130, 200, 333]:
		if not SchoolDay.is_school_day(day):
			continue
		var h: GameHost = school(day)
		equal(have(h), 13, "day %d: three are without" % day)
		equal((found(h)["room"] as Array).filter(func(one: Dictionary) -> bool: return not bool(one["ok"])).map(func(one: Dictionary) -> String: return str(one["id"])),
				["s_pc06", "s_pc11", "s_pc14"], "day %d: these three" % day)
		equal((pool(h)["leases"] as Array).size(), 50, "day %d: all are lent" % day)
		check(not bool(found(h)["mended"]), "not mended")
		equal(firm(h)["school"]["touched"], false, "nobody has touched it")


func test_why_names_the_box_and_the_page() -> void:
	var h: GameHost = school()
	var stopped: Dictionary = found(h)["stopped"]
	equal([stopped["code"], stopped["device"], stopped["page"]], ["NO_LEASE", BOX, "inside"], "where the fault is")
	check(str(stopped["text"]).containsn("School's Tallnet R3") and str(stopped["text"]).contains("50"), "in words: " + str(stopped["text"]))
	var result: Dictionary = does(h, PingCommand.new("s_pc06", "192.168.10.1"))["ping"]
	fails(result, "NO_LEASE", "the computer itself")
	for key: String in ["title", "plain", "check"]:
		check(str(result[key]).containsn("School's Tallnet R3"), key + " names the box: " + str(result[key]))
	check(str(result["check"]).contains("Inside page"), "and the page")


func test_moving_the_computer_does_not_help() -> void:
	var h: GameHost = school()
	unplug(h, "s_pc06/eth0")
	unplug(h, "s_pc01/eth0")
	does(h, ConnectCableCommand.new("s_pc06/eth0", "s_panel/r1"))
	does(h, ConnectCableCommand.new("s_pc01/eth0", "s_panel/r5"))
	equal(have(h), 13, "it is the same three")
	equal(address(h, "s_pc06"), "", "in another socket as well")
	check(address(h, "s_pc01") != "", "and the other one works in its place")


# ---------------------------------------------------------------------------
# The ways

func test_a_shorter_time() -> void:
	for minutes: int in [120, 480, 1440]:
		var h: GameHost = school()
		lend(h, "192.168.10.149", minutes)
		equal(have(h), 16, "%d minutes: all at once" % minutes)
		all_well(h, "%d minutes" % minutes)


func test_a_longer_range() -> void:
	var h: GameHost = school()
	lend(h, "192.168.10.199")
	all_well(h, "a hundred addresses")


func test_a_range_with_four_more_is_enough_for_the_room() -> void:
	var h: GameHost = school()
	lend(h, "192.168.10.152")
	check(bool(found(h)["mended"]), "53 addresses: 36 who come by, the office and the sixteen")
	all_well(h, "just enough")


func test_a_network_of_its_own_behind_another_router() -> void:
	var h: GameHost = school()
	_second_router(h)
	unplug(h, "s_switch/24")
	does(h, ConnectCableCommand.new("s_r5/lan1", "s_switch/24"))
	does(h, ConnectCableCommand.new("s_r5/wan", "s_box/lan1"))
	does(h, SetInternetCommand.new("s_r5", "fixed", "192.168.10.2", "255.255.255.0", "192.168.10.1"))
	does(h, SetDhcpCommand.new("s_r5", true, "192.168.0.100", "192.168.0.150"))
	equal(address(h, "s_pc14"), "", "it does not know that there is a new one until it asks")
	does(h, RenewAddressCommand.new("s_pc14"))
	equal(address(h, "s_pc14"), "192.168.0.113", "they get theirs from the new one")
	all_well(h, "a router of their own")


func test_a_router_that_asks_for_an_address_needs_one_as_well() -> void:
	var h: GameHost = school()
	_second_router(h)
	does(h, ConnectCableCommand.new("s_r5/wan", "s_box/lan3"))
	does(h, SetInternetCommand.new("s_r5", "auto"))
	equal(device(h, "s_r5")["wan"]["ip"], "", "there is none left for it either")


func test_a_network_of_its_own_in_a_better_box() -> void:
	var h: GameHost = school()
	does(h, SwapDeviceCommand.new(h._sim.firm.bring("r8", "school")))
	equal((pool(h)["leases"] as Array).size(), 50, "what was lent goes along")
	var wanted: Dictionary = net_of("192.168.20.1", "lan1", 0, "Computer room")
	wanted["dhcp"] = {"on": true, "first": "192.168.20.100", "last": "192.168.20.130"}
	does(h, SetRouterNetCommand.new(BOX, 0, wanted))
	all_well(h, "a network of its own")


func test_typed_addresses() -> void:
	var h: GameHost = school()
	_type_all(h, 200)
	all_well(h, "typed in above the range")


func test_only_the_three_typed() -> void:
	var h: GameHost = school()
	for pair: Array in [["s_pc06", "201"], ["s_pc11", "202"], ["s_pc14", "203"]]:
		does(h, SetPcAddressCommand.new(pair[0], "192.168.10." + pair[1], "255.255.255.0", "192.168.10.1"))
	all_well(h, "the three that had none")


# The odd ones

func test_odd_typed_inside_the_range() -> void:
	var h: GameHost = school()
	_type_all(h, 100)
	check(not bool(found(h)["mended"]), "somebody else has those numbers")
	var stopped: Dictionary = found(h)["stopped"]
	equal(stopped["code"], "DUPLICATE_IP", "and that is why")
	equal([stopped["device"], stopped["page"]], [BOX, "inside"], "the box lends what is typed in elsewhere")
	check(str(stopped["text"]).contains("typed in"), str(stopped["text"]))


func test_odd_the_staff_room_pulled_out() -> void:
	# The ones who come by have nothing to ask. It is a bad thing to do, and the room works.
	var h: GameHost = school()
	unplug(h, "s_box/lan2")
	equal(have(h), 13, "what is lent is lent")
	lend(h, "192.168.10.149", 1440)
	check(bool(found(h)["mended"]), "the room is on")
	check(not (found(h)["later"] as Dictionary).is_empty(), "and the staff room is not")
	check((found(h)["later"]["who"] as Array).has("MAJLIS-DATOR"), "Majli is one of them")


func test_odd_no_time_at_all() -> void:
	var h: GameHost = school()
	lend(h, "192.168.10.149", 0)
	all_well(h, "nobody keeps anything")


func test_odd_two_boxes_that_lend_on_the_same_network() -> void:
	var h: GameHost = school()
	_second_router(h)
	does(h, SetRouterLanCommand.new("s_r5", "192.168.10.3", "255.255.255.0"))
	does(h, SetDhcpCommand.new("s_r5", true, "192.168.10.210", "192.168.10.230"))
	does(h, ConnectCableCommand.new("s_r5/lan1", "s_switch/20"))
	does(h, RenewAddressCommand.new("s_pc06"))
	check(address(h, "s_pc06").begins_with("192.168.10.2"), "they ask the one that stands nearest, all of them: " + address(h, "s_pc06"))
	check(not bool(found(h)["mended"]), "but that box leads nowhere")
	equal(device(h, "s_pc06")["gateway"], "192.168.10.3", "it says that it is the way out")


func test_odd_a_time_so_short_that_nobody_minds() -> void:
	var h: GameHost = school()
	lend(h, "192.168.10.149", 2)
	all_well(h, "two minutes")


func test_odd_handing_out_nothing() -> void:
	var h: GameHost = school()
	does(h, SetDhcpCommand.new(BOX, false))
	check(not bool(found(h)["mended"]), "off is not a cure")
	equal(found(h)["now"], 0, "nobody has anything")


func test_odd_a_time_that_is_only_a_little_shorter() -> void:
	# Eight days to six: those who come once a week make room, but only just before they are back.
	var h: GameHost = school()
	lend(h, "192.168.10.149", 6 * 1440)
	var says: Dictionary = found(h)
	var is_enough: bool = bool(says["mended"]) and (says["later"] as Dictionary).is_empty()
	var seen: Array = school_days(h, 10)
	equal(seen.all(func(without: Array) -> bool: return without.is_empty()), is_enough, "what it says beforehand is what happens")


# ---------------------------------------------------------------------------
# Taken back by hand

func test_taken_back_by_hand() -> void:
	var h: GameHost = school()
	refused(h.submit(FreeLeaseCommand.new(BOX, "s_pc01")), "LEASE_IN_USE", "somebody who is on", "holder")
	refused(h.submit(FreeLeaseCommand.new(BOX, "nobody")), "NOT_LENT", "somebody unknown", "holder")
	for who: String in _longest_gone(h, 3):
		var reply: Dictionary = does(h, FreeLeaseCommand.new(BOX, who))
		check(str(reply["text"]).contains("asks for a new one"), "it says what will happen: " + str(reply["text"]))
	equal(have(h), 16, "the three take them at once")
	check(bool(found(h)["mended"]), "and have them the next morning")
	var later: Dictionary = found(h)["later"]
	check(not later.is_empty(), "but it is told beforehand that somebody will be without")
	check((later["ids"] as Array).all(func(id: String) -> bool: return SchoolDay.is_visitor(id)), "it is not the room: " + str(later["who"]))
	var day: int = int(firm(h)["day"])
	while int(firm(h)["day"]) < int(later["day"]):
		equal(firm(h)["school"]["without"], [], "nobody until then")
		end_day(h)
	equal(firm(h)["school"]["without"], later["ids"], "on that day, those")
	check(int(firm(h)["day"]) - day <= 7, "it takes less than a week")


## Who has been gone longest and holds an address.
func _longest_gone(h: GameHost, count: int) -> Array:
	return SchoolDay.list(h._sim, BOX).slice(0, count).map(func(one: Dictionary) -> String: return str(one["id"]))


func test_the_list() -> void:
	var h: GameHost = school()
	var list: Array[Dictionary] = SchoolDay.list(h._sim, BOX)
	equal(list.size(), 50, "all of them")
	var names: Dictionary = {}
	for one: Dictionary in list:
		names[one["name"]] = true
		check(int(one["silent"]) >= 0 and int(one["left"]) > 0 and int(one["silent"]) + int(one["left"]) == 8 * 1440, "the times add up: " + str(one))
		equal(str(one["agneta"]) != "", SchoolDay.is_visitor(str(one["id"])), "Agneta knows whose it is")
	equal(names.size(), 50, "no two have the same name")
	check(not bool(list[0]["here"]) and int(list[0]["silent"]) > 3 * 1440, "the one that is longest gone is first")
	equal(list.filter(func(one: Dictionary) -> bool: return bool(one["here"])).size(), 14, "the thirteen and the office are on")
	equal((pool(h)["leases"] as Array).filter(func(one: Dictionary) -> bool: return str(one["name"]) == "KOPIATOR-2").size(), 1, "the box's own page has the names too")


# ---------------------------------------------------------------------------

func test_looking_changes_nothing() -> void:
	var h: GameHost = school()
	var before: String = JSON.stringify(h.to_save())
	for turn: int in 3:
		h._sim._school_found = {}
		found(h)
	equal(JSON.stringify(h.to_save()), before, "the save is the same")


func test_nobody_is_there() -> void:
	var h: GameHost = school()
	does(h, GoCommand.new("garage"))
	equal([device(h, "s_pc01")["powered"], address(h, "s_pc01")], [false, ""], "the computers are off")
	equal([found(h)["now"], found(h)["morning"]], [13, 13], "and what works is known all the same")
	does(h, GoCommand.new("school"))
	equal([device(h, "s_pc01")["powered"], address(h, "s_pc01") != ""], [true, true], "on again")


func test_saved_and_loaded() -> void:
	var h: GameHost = school()
	reloaded(h)
	lend(h, "192.168.10.149", 1440)
	var again: GameHost = reloaded(h)
	equal(school_days(again, 3), school_days(h, 3), "it goes on in the same way")
	var good: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	for change: Variant in [null, [], {"touched": 1, "without": []}, {"touched": true, "without": [3]}, {"touched": true}]:
		var bad: Dictionary = good.duplicate(true)
		bad["firm"]["school"] = change
		check(not host().load_save(bad), "refused: " + str(change))
	good["firm"].erase("school")
	check(not host().load_save(good), "a school without what was said there")


func test_what_is_bought_for_it() -> void:
	var h: GameHost = school()
	does(h, GoCommand.new("garage"))
	does(h, OrderItemCommand.new("r5", "school"))
	refused(h.submit(OrderItemCommand.new("r5g", "school")), "ALREADY_OWNED", "one is enough", "item")
	var reply: Dictionary = end_day(h)
	check(types(reply).has("school_boxes"), "it is driven there")


func _second_router(h: GameHost) -> void:
	does(h, PlaceDeviceCommand.new(h._sim.firm.bring("r5", "school")))


func _type_all(h: GameHost, from: int) -> void:
	for number: int in range(1, 17):
		does(h, SetPcAddressCommand.new("s_pc%02d" % number, "192.168.10.%d" % (from + number), "255.255.255.0", "192.168.10.1"))
