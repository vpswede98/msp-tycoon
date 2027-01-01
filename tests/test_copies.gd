extends "res://tests/case_care.gd"
## The copies of the patient records: CopyWork.

const HOME := "203.0.113.71"  ## the clinic, seen from the internet


## At the clinic on the third evening, with the disk from the drawer read.
func there(evening: int = 3) -> GameHost:
	var h: GameHost = at(evening)
	drive_to_clinic(h)
	return h


func ways(h: GameHost) -> Dictionary:
	return c(h)["copy_ways"]


func made(h: GameHost, id: int) -> Dictionary:
	for one: Dictionary in c(h)["copies"]:
		if int(one["id"]) == id:
			return one
	return {}


func set_to(h: GameHost, to: String, keeps: int) -> int:
	return int(does(h, SetCopyCommand.new("k_rec", to, keeps))["copy_id"])


## A machine for the clinic on our server.
func room_for(h: GameHost, disk: int, system: String = "barkbat") -> String:
	var was: String = str(h.get_state()["place"]["at"])
	go(h, "garage")
	var id: String = str(does(h, CreateMachineCommand.new("Tandkopior", 512 if system == "kontorsrum" else 128, disk, system, "192.168.10.20", "255.255.255.0", "192.168.10.1", "clinic"))["machine_id"])
	does(h, SetMachinePowerCommand.new(id, true))
	_back_at(h, was)
	return id


## The clinic shuts at eight, and nobody drives to and fro as these tests do.
func _back_at(h: GameHost, place: String) -> void:
	h._sim.firm.clock = GameDate.minutes_of("17:00")
	go(h, place)


func rule_in(h: GameHost, port: int, more: Dictionary = {}) -> int:
	var was: String = str(h.get_state()["place"]["at"])
	go(h, "garage")
	var id: int = int(does(h, AddRuleCommand.new("router5", rule(port, "192.168.10.20", more)))["rule_id"])
	_back_at(h, was)
	return id


# ---------------------------------------------------------------------------

func test_the_disk_in_the_drawer() -> void:
	var h: GameHost = there()
	refused(h.submit(SetCopyCommand.new("k_rec", "viktor", 1)), "READ_FIRST", "nobody has read it", "to")
	var back: Dictionary = does(h, TryCopyBackCommand.new(0))
	equal([back["old"], back["connect"], GameDate.short_text(int(back["night"]))], [true, {}, "14 August"], "the page is from the summer Viktor moved")
	equal(int(GameDate.of(int(back["night"]))["year"]), 2006, "two years ago")
	equal(c(h)["old_page"], firm(h)["day"], "it is known when")
	check(not (c(h)["done"] as Dictionary).has("copy"), "that is not a copy")
	var id: int = set_to(h, "viktor", 1)
	does(h, TryCopyBackCommand.new(0))
	equal(does(h, CopyNowCommand.new(id))["patients"], 1914, "it is made")
	refused(h.submit(TryCopyBackCommand.new(0)), "NO_SUCH_COPY", "there is only room for one", "id")
	does(h, StopCopyCommand.new(id))
	refused(reloaded(h).submit(TryCopyBackCommand.new(0)), "NO_SUCH_COPY", "and it does not come back", "id")


func test_a_page_put_back_is_what_counts() -> void:
	var h: GameHost = there()
	does(h, PutLabelCommand.new("Lada", OURS))
	var id: int = set_to(h, "k_treat", 1)
	refused(h.submit(TryCopyBackCommand.new(id)), "NOTHING_THERE", "nothing lies there yet", "id")
	equal(ways(h)["copy_treat"]["last"], -1, "none yet")
	equal(does(h, CopyNowCommand.new(id))["patients"], 1914, "made now")
	equal([made(h, id)["nights"], made(h, id)["at"], made(h, id)["kind"]], [[firm(h)["day"]], "16:45", "copy_treat"], "what is kept of it")
	check(not (c(h)["done"] as Dictionary).has("copy"), "a copy nobody has put anything back from is not done")
	var back: Dictionary = does(h, TryCopyBackCommand.new(id))
	equal([back["night"], back["old"], back["connect"]["code"]], [firm(h)["day"], false, "OK"], "it comes back the way it went")
	check((c(h)["done"] as Dictionary).has("copy"), "now it is done")
	reloaded(h)


func test_the_treatment_room_has_to_be_reached() -> void:
	var h: GameHost = there()
	var id: int = set_to(h, "k_treat", 1)
	var socket: String = h._sim.peer_of("k_treat/eth0")
	unplug(h, "k_treat/eth0")
	var tried: Dictionary = does(h, CopyNowCommand.new(id))
	check(int(tried["patients"]) == 0 and str(tried["connect"]["code"]) != "OK" and str(tried["text"]) != "", "without its cable: " + str(tried["text"]))
	check(str(tried["text"]).begins_with("The treatment room PC has no IP address") and not str(tried["connect"]["check"]).contains("{"), "it is the other computer that has no address: " + str(tried["text"]))
	check(not bool(ways(h)["copy_treat"]["ok"]) and str(ways(h)["copy_treat"]["why_never"]) != "", "the state says so")
	cable(h, "k_treat/eth0", socket)
	equal(does(h, CopyNowCommand.new(id))["patients"], 1914, "with it")
	unplug(h, "k_treat/eth0")
	var back: Dictionary = does(h, TryCopyBackCommand.new(id))
	equal([back["night"], made(h, id)["tried_back"]], [-1, -1], "a page does not come back without it either")
	var today: int = int(firm(h)["day"])
	end_day(h)
	drive_to_clinic(h)
	h._sim.firm.clock = GameDate.minutes_of("17:00")
	equal(made(h, id)["nights"], [today], "the next afternoon nothing got there")
	check(str(ways(h)["copy_treat"]["missed"]) != "", "and the state says why")


## Behind a router of its own it is reached through the outside of that one.
func test_the_treatment_room_behind_a_router() -> void:
	var h: GameHost = there(4)
	does(h, StopCopyCommand.new(1))
	h._sim.dev("k_r5").present = true
	var socket: String = h._sim.peer_of("k_treat/eth0")
	unplug(h, "k_treat/eth0")
	cable(h, socket, "k_r5/wan")
	cable(h, "k_r5/lan1", "k_treat/eth0")
	does(h, SetRouterLanCommand.new("k_r5", "192.168.77.1", "255.255.255.0"))
	does(h, SetInternetCommand.new("k_r5", "fixed", "192.168.1.21", "255.255.255.0", "192.168.1.1"))
	does(h, SetPcAddressCommand.new("k_treat", "192.168.77.20", "255.255.255.0", "192.168.77.1"))
	var id: int = set_to(h, "k_treat", 1)
	equal(does(h, CopyNowCommand.new(id))["patients"], 0, "nothing is let in")
	does(h, AddRuleCommand.new("k_r5", rule(445, "192.168.77.20")))
	equal(does(h, CopyNowCommand.new(id))["patients"], 1914, "with a rule it gets there")
	equal([ways(h)["copy_treat"]["address"], ways(h)["copy_treat"]["port"]], ["192.168.1.21", 445], "through the outside")


func test_our_server() -> void:
	var h: GameHost = there()
	var vm: String = room_for(h, 8)
	equal([ways(h)["copy_one"]["to"], ways(h)["copy_one"]["id"]], [vm, -1], "the place is there before it is used")
	var id: int = set_to(h, vm, 1)
	var tried: Dictionary = does(h, CopyNowCommand.new(id))
	equal([tried["patients"], tried["connect"]["code"]], [0, "WRONG_MACHINE"], "port 22 is Micke's")
	check(str(tried["text"]).contains("Mickes") and not (str(tried["text"]) + str(tried["connect"]["text"]) + str(tried["connect"]["check"]) + str(tried["connect"]["forward"][-1]["what"])).contains("{"), "it says whose: " + str(tried["text"]))
	check(str(tried["connect"]["check"]).contains("2222"), "and gives a free port")
	var no: int = rule_in(h, 2222, {"to_port": 2200})
	tried = does(h, CopyNowCommand.new(id))
	equal([tried["patients"], tried["connect"]["port"], tried["connect"]["code"]], [0, 2222, "PORT_CLOSED"], "the way that comes nearest is shown")
	go(h, "garage")
	does(h, RemoveRuleCommand.new("router5", no))
	_back_at(h, "clinic")
	rule_in(h, 2222, {"to_port": 22, "from": "192.0.2.150"})
	equal(does(h, CopyNowCommand.new(id))["patients"], 0, "a rule for somebody else")
	rule_in(h, 2200, {"to_port": 22, "from": HOME})
	equal(does(h, CopyNowCommand.new(id))["patients"], 1914, "a rule for the clinic")
	equal([ways(h)["copy_one"]["address"], ways(h)["copy_one"]["port"], ways(h)["copy_one"]["open"]], ["203.0.113.58", 2200, false], "where it goes in, and nobody else can")
	rule_in(h, 2020, {"to_port": 22})
	reloaded(h)
	does(h, TryCopyBackCommand.new(id))
	does(h, PutLabelCommand.new("Lada", OURS))
	check(not (c(h)["done"] as Dictionary).has("copy"), "at two at night her computer is off")
	check(str(ways(h)["copy_one"]["why_never"]).contains("Birgitta"), "and the state says so")
	var today: int = int(firm(h)["day"])
	end_day(h)
	equal(made(h, id)["nights"], [today], "so nothing ran")
	h._sim.firm.clock = GameDate.minutes_of("16:10")
	drive_to_clinic(h)
	does(h, TryCopyBackCommand.new(0))
	for line: String in ["copy/copy_one", "copy/catch/stays_on"]:
		say(h, "eva", line)
	for line: String in ["copy/evenings", "copy/evenings/night"]:
		say(h, "birgitta", line)
	check((c(h)["done"] as Dictionary).has("copy"), "she leaves it on, and then it is done")
	end_day(h)
	equal(made(h, id)["nights"], [firm(h)["day"]], "it ran at two, and keeps one night")


func test_open_to_anybody() -> void:
	var h: GameHost = there()
	var id: int = set_to(h, room_for(h, 8), 1)
	rule_in(h, 2222, {"to_port": 22})
	equal(does(h, CopyNowCommand.new(id))["patients"], 1914, "it works")
	check(bool(ways(h)["copy_one"]["open"]), "and so it does for anybody")


func test_the_server_and_the_machine_have_to_be_on() -> void:
	var h: GameHost = there()
	var vm: String = room_for(h, 8)
	var id: int = set_to(h, vm, 1)
	rule_in(h, 2222, {"to_port": 22})
	go(h, "garage")
	does(h, SetMachinePowerCommand.new(vm, false))
	_back_at(h, "clinic")
	equal(does(h, CopyNowCommand.new(id))["patients"], 0, "the machine is stopped")
	go(h, "garage")
	does(h, SetMachinePowerCommand.new(vm, true))
	_back_at(h, "clinic")
	equal(does(h, CopyNowCommand.new(id))["patients"], 1914, "it is started")
	go(h, "garage")
	does(h, SetMachinePowerCommand.new(vm, false))
	does(h, DeleteMachineCommand.new(vm))
	_back_at(h, "clinic")
	check(str(ways(h)["copy_one"]["text"]).contains("gone"), "the machine is thrown away: " + str(ways(h)["copy_one"]["text"]))
	equal(does(h, CopyNowCommand.new(id))["patients"], 0, "and no copy is made")
	end_day(h)
	equal(made(h, id)["nights"], [], "what lay on it went with it")
	reloaded(h)
	drive_to_clinic(h)
	does(h, StopCopyCommand.new(id))
	equal(c(h)["copies"], [], "it can be stopped")


func test_the_room() -> void:
	var h: GameHost = there()
	var vm: String = room_for(h, 8)
	refused(h.submit(SetCopyCommand.new("k_rec", vm, 14)), "NO_ROOM", "fourteen nights on 8 GB", "to")
	equal(CopyWork.gb(CopyWork.size_of(14)), "15.3", "what they take")
	for disk: int in [int(Care.value("copies")["copy_one"]["disk"]), int(Care.value("copies")["copy_many"]["disk"])]:
		var nights: int = 1 if disk == 8 else 14
		check(CopyWork.size_of(nights) <= float(disk - 4), "%d GB is enough with the bigger of the two small systems" % disk)
	go(h, "garage")
	does(h, SetMachinePowerCommand.new(vm, false))
	does(h, SetMachineCommand.new(vm, 128, 20, "192.168.10.20", "255.255.255.0", "192.168.10.1"))
	does(h, SetMachinePowerCommand.new(vm, true))
	_back_at(h, "clinic")
	rule_in(h, 2222, {"to_port": 22, "from": HOME})
	var id: int = set_to(h, vm, 14)
	care_of(h).evenings = "night"
	for _day: int in 20:
		end_day(h)
	equal([(made(h, id)["nights"] as Array).size(), int(made(h, id)["nights"][-1])], [14, int(firm(h)["day"])], "fourteen nights, the last one tonight")
	equal(int(made(h, id)["nights"][0]), int(firm(h)["day"]) - 13, "the older ones are gone")
	equal(ways(h)["copy_many"]["used"], CopyWork.size_of(14), "what it takes now")
	# Somebody makes the machine smaller, which it was not when the copy was set up.
	h._sim.hosting.machine(vm).disk = 8
	h._sim.after_command("set_machine")
	end_day(h)
	check(int(made(h, id)["nights"][-1]) < int(firm(h)["day"]), "a full disk takes no more")


## Two of them side by side, and the same place with more nights is still the same copy.
func test_two_places_and_changing_the_nights() -> void:
	var h: GameHost = there()
	var id: int = set_to(h, "k_treat", 1)
	var vm: String = room_for(h, 20)
	rule_in(h, 2222, {"to_port": 22})
	var other: int = set_to(h, vm, 1)
	check(other != id and (c(h)["copies"] as Array).size() == 2, "both are made")
	refused(h.submit(SetCopyCommand.new("k_rec", vm, 1)), "ALREADY", "it is there", "to")
	does(h, CopyNowCommand.new(other))
	equal(set_to(h, vm, 14), other, "the same copy")
	equal([made(h, other)["kind"], made(h, other)["keeps"], (made(h, other)["nights"] as Array).size()], ["copy_many", 14, 1], "with what it had")
	equal(ways(h)["copy_one"]["id"], -1, "the shorter one is not used")
	refused(h.submit(CopyNowCommand.new(9)), "NO_SUCH_COPY", "a number nobody has", "id")


func test_the_disks_from_the_shop() -> void:
	var h: GameHost = there()
	refused(h.submit(SetCopyCommand.new("k_rec", "disk1", 30)), "NOT_ARRIVED", "there is none", "to")
	go(h, "garage")
	does(h, OrderItemCommand.new("disk_usb", "clinic"))
	_back_at(h, "clinic")
	refused(h.submit(SetCopyCommand.new("k_rec", "disk1", 30)), "NOT_ARRIVED", "it is on its way", "to")
	check(not str(h.submit(SetCopyCommand.new("k_rec", "disk1", 30))["text"]).contains("{"), "the sentence is filled in")
	while str(ways(h)["disk1"]["order"]) != "arrived":
		end_day(h)
	drive_to_clinic(h)
	var id: int = set_to(h, "disk1", 30)
	equal(ways(h)["disk1"]["order"], "placed", "it is out of its box")
	# Home every evening for three weeks. In one go it would stop on the next evening the clinic is open: the copy is not finished.
	go(h, "garage")
	for _day: int in 20:
		end_day(h)
	var nights: Array = made(h, id)["nights"]
	check(nights.all(func(night: int) -> bool: return GameDate.is_working_day(night)) and nights.size() >= 13, "on working days only: %d" % nights.size())
	# A Saturday is not a copy that was missed. This is looked at in a game of its own, where the days run on.
	var later: NetworkSim = reloaded(h)._sim
	while GameDate.weekday_of(later.firm.day) != 4:
		later.firm.day += 1
		CopyWork.new_day(later)
	later.firm.day += 1
	equal(CopyWork.new_day(later), [], "nobody is told about a Saturday")
	reloaded(h)
	drive_to_clinic(h)
	does(h, StopCopyCommand.new(id))
	equal([ways(h)["disk1"]["order"], c(h)["copies"]], ["arrived", []], "it is back in its box")
	set_to(h, "disk1", 30)
	equal(ways(h)["disk1"]["last"], -1, "and empty when it is taken out again")


## The evening begins at 16:10. Before a quarter to five the copy of the day has not been made.
func test_the_afternoons_copy_is_not_there_before_its_time() -> void:
	var h: GameHost = there()
	var id: int = set_to(h, "k_treat", 1)
	equal(ways(h)["copy_treat"]["next"], GameDate.working_day_from(int(firm(h)["day"]) + 1), "today's has passed")
	does(h, CopyNowCommand.new(id))
	end_day(h)
	var today: int = int(firm(h)["day"])
	h._sim.firm.clock = GameDate.minutes_of("16:30")
	equal(ways(h)["copy_treat"]["next"], today, "it comes in a moment")
	check(int(ways(h)["copy_treat"]["last"]) < today, "it has not been made yet")
	h._sim.firm.clock = GameDate.minutes_of("17:00")
	equal([ways(h)["copy_treat"]["last"], ways(h)["copy_treat"]["missed"]], [today, ""], "and now it is there")


## Nothing of it can be done before its evening, or from somewhere else.
func test_when_and_where() -> void:
	var h: GameHost = at(2)
	refused(h.submit(SetCopyCommand.new("k_rec", "k_treat", 1)), "NOT_NOW", "before the evening")
	h = at(3)
	refused(h.submit(SetCopyCommand.new("k_rec", "k_treat", 1)), "NOT_NOW", "from the garage")
	refused(h.submit(TryCopyBackCommand.new(0)), "NOT_NOW", "the disk is at the clinic")


func test_the_last_visit_is_in_the_week_before() -> void:
	var h: GameHost = there()
	var day: int = CopyWork.last_visit(c(h))
	equal(GameDate.of(day)["text"], "Wednesday 24 September", "Elin Norrby was there")
	does(h, TryCopyBackCommand.new(0))
	end_day(h)
	equal(CopyWork.last_visit(c(h)), day, "and that does not change")
