extends "res://tests/case_office.gd"
## Barbro, who comes in with her grandson's old computer because there are letters on the window.

const PC := "b_pc"


## The evening she comes, with everything else done that can be done, and the player in the garage.
func _evening(day: int = 123) -> GameHost:
	WalkIn.forced = 1
	var h: GameHost = _signed()
	_reach_server(h)
	# Tomas moves during these weeks. His new address is let in too, or "something is wrong" goes before her.
	does(h, AddRuleCommand.new("router5", {"action": "allow", "proto": "tcp", "port": 22, "outside": 2, "from": "192.0.2.94", "to_ip": "192.168.1.33"}))
	for i: int in 200:
		if int(firm(h)["day"]) >= day:
			break
		end_day(h, mini(int(firm(h)["day"]) + 1, day))
	for who: String in ["micke", "tomas"]:
		h._sim.firm.customers.of(who)["want"] = ""  # what they ask for is another evening's work
	equal(int(firm(h)["day"]), day, "it is her evening")
	return h


func _she_is_there(h: GameHost) -> bool:
	return WalkIn.is_there(h.get_state())


func _on_the_counter() -> GameHost:
	var h: GameHost = _evening()
	does(h, GoCommand.new("office"))
	if GuideSites._is_window_new(h.get_state()):
		does(h, TalkCommand.new("gittan"))
	equal(does(h, TalkCommand.new("barbro"))["topic"], "first", "she says who she is")
	does(h, TalkCommand.new("barbro", "yes"))
	return h


func _her(h: GameHost) -> Dictionary:
	return firm(h)["walk_in"]


func test_she_comes_on_the_last_friday_in_may() -> void:
	equal(GameDate.short_text(123), GameDate.short_text(WalkIn.value("first_day")), "the 30th of May")
	var h: GameHost = _evening(122)
	check(not _she_is_there(h), "not on the Thursday")
	var came: Dictionary = end_day(h, 123)
	check(types(came).has("barbro_door"), "the card tells about her")
	check(_she_is_there(h), "and she is there")
	does(h, GoCommand.new("office"))
	check(SiteTalk.present(h.get_state()).has("barbro"), "she can be talked to")
	equal(bool(device(h, PC)["present"]), false, "with the computer still in the trolley")
	OutWork.forced = -1
	WalkIn.forced = -1


func test_mended_so_that_it_works_at_home() -> void:
	var h: GameHost = _on_the_counter()
	var money: int = int(firm(h)["money"])
	equal(Guide.step(h.get_state()), "barbro_cable", "first a cable")
	equal(does(h, TalkCommand.new("barbro"))["topic"], "no_cable", "she wonders about it")
	does(h, ConnectCableCommand.new(PC + "/eth0", "o_router/lan2"))
	equal(Guide.step(h.get_state()), "barbro_address", "then the numbers")
	check(not bool(_her(h)["works"]), "her grandson's numbers do not fit")
	does(h, SetPcAutoCommand.new(PC))
	check(bool(_her(h)["works"]), "it asks, and gets out")
	equal(Guide.step(h.get_state()), "barbro_done", "tell her")
	equal(does(h, TalkCommand.new("barbro"))["topic"], "works", "she asks about home")
	does(h, TalkCommand.new("barbro", "done"))
	equal(int(firm(h)["money"]) - money, 150, "she pays")
	equal(cable_in(h, "o_router/lan2"), -1, "the hole is free again")
	equal(bool(device(h, PC)["present"]), false, "she has it with her")
	check(not _she_is_there(h), "and she has gone")
	check(not Guide.step(h.get_state()).begins_with("barbro"), "nothing more about her")
	OutWork.forced = -1
	WalkIn.forced = -1


## What is wrong is said as it is: not that a typed-in address does not fit, when the computer already asks for one.
func test_other_faults_are_told_right() -> void:
	var h: GameHost = _on_the_counter()
	does(h, ConnectCableCommand.new(PC + "/eth0", "o_router/lan2"))
	does(h, SetPcAddressCommand.new(PC, "192.168.77.7", "255.255.255.0", "192.168.77.1", "198.51.100.53"))
	equal(Guide.step(h.get_state()), "barbro_numbers", "other numbers that do not fit")
	does(h, SetPcAddressCommand.new("o_pc", "192.168.1.50", "255.255.255.0", "192.168.1.1", "198.51.100.53"))  # so that only hers is without
	does(h, SetDhcpCommand.new("o_router", false, "192.168.1.100", "192.168.1.150"))
	does(h, SetPcAutoCommand.new(PC))
	equal(Guide.step(h.get_state()), "barbro_no_address", "nobody gives it one")
	does(h, SetDhcpCommand.new("o_router", true, "192.168.1.100", "192.168.1.150"))
	equal(Guide.step(h.get_state()), "barbro_done", "and now somebody does")
	OutWork.forced = -1
	WalkIn.forced = -1


## Four numbers, and one of them wrong at a time.
func test_typed_in_with_one_fault() -> void:
	var h: GameHost = _on_the_counter()
	does(h, ConnectCableCommand.new(PC + "/eth0", "o_router/lan2"))
	var right: Array[String] = ["192.168.1.77", "255.255.255.0", "192.168.1.1", "198.51.100.53"]
	for wrong: Array in [[0, "192.168.2.77"], [2, "192.168.1.9"], [3, "198.51.100.1"], [0, "192.168.1.1"]]:
		var numbers: Array[String] = right.duplicate()
		numbers[int(wrong[0])] = str(wrong[1])
		h.submit(SetPcAddressCommand.new(PC, numbers[0], numbers[1], numbers[2], numbers[3]))
		check(not bool(_her(h)["works"]), "not with " + str(numbers))
		check(SiteTalk.says(h.get_state(), "barbro").is_empty(), "and nobody says that it does")
	does(h, SetPcAddressCommand.new(PC, right[0], right[1], right[2], right[3]))
	check(bool(_her(h)["works"]), "with all four it does")
	does(h, TalkCommand.new("barbro"))
	var money: int = int(firm(h)["money"])
	does(h, TalkCommand.new("barbro", "leave"))
	equal(int(firm(h)["money"]) - money, 150, "she pays for that too")
	equal(str(_her(h)["state"]), "done", "and does not come again")
	OutWork.forced = -1
	WalkIn.forced = -1


## On her last evening nobody says that she comes again.
func test_the_last_evening() -> void:
	var h: GameHost = _evening(WalkIn.value("last_day"))
	check(_she_is_there(h), "nobody has seen to her, so she is there")
	does(h, GoCommand.new("office"))
	equal(Guide.step(h.get_state()), "barbro_here_last", "no word of another time")
	does(h, TalkCommand.new("barbro"))
	equal(SiteTalk.says(h.get_state(), "barbro"), ["yes", "no"] as Array[String], "nor from the player")
	OutWork.forced = -1
	WalkIn.forced = -1


## Typed-in numbers that fit are a way that works, and it shows that they only fit here.
func test_typed_in_works_here_and_is_said() -> void:
	var h: GameHost = _on_the_counter()
	var lan: Dictionary = device(h, "o_router")["ports"]["lan1"]
	does(h, ConnectCableCommand.new(PC + "/eth0", "o_router/lan3"))
	does(h, SetPcAddressCommand.new(PC, "192.168.1.77", "255.255.255.0", "192.168.1.1" if str(lan["ip"]) == "" else str(lan["ip"]), "198.51.100.53"))
	check(bool(_her(h)["works"]), "it gets out")
	equal(Guide.step(h.get_state()), "barbro_home", "and what about her home?")
	equal(does(h, TalkCommand.new("barbro"))["topic"], "at_home", "she asks it herself")
	equal(does(h, TalkCommand.new("barbro"))["topic"], "at_home_again", "and does not say it all once more")
	equal(SiteTalk.says(h.get_state(), "barbro"), ["change", "leave"] as Array[String], "two honest answers")
	does(h, TalkCommand.new("barbro", "change"))
	does(h, SetPcAutoCommand.new(PC))
	equal(does(h, TalkCommand.new("barbro"))["topic"], "works_again", "she has seen the internet already")
	equal(SiteTalk.says(h.get_state(), "barbro"), ["done"] as Array[String], "and then it is ready")
	OutWork.forced = -1
	WalkIn.forced = -1


func test_she_may_be_told_no() -> void:
	var h: GameHost = _evening()
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("barbro"))
	does(h, TalkCommand.new("barbro", "no"))
	check(not _she_is_there(h), "she goes")
	for i: int in 25:
		end_day(h, int(firm(h)["day"]) + 1)
		check(not _she_is_there(h), "and does not come back")
	OutWork.forced = -1
	WalkIn.forced = -1


## Another evening costs nothing: the next Friday she is there again, and the calendar knows it.
func test_another_evening() -> void:
	var h: GameHost = _evening()
	var money: int = int(firm(h)["money"])
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("barbro"))
	does(h, TalkCommand.new("barbro", "later"))
	equal(int(firm(h)["money"]), money, "it costs nothing")
	check(not _she_is_there(h), "she has gone")
	var told: Array = firm(h)["next"] if firm(h)["next"] is Array else [firm(h)["next"]]
	check(not told.is_empty(), "something is on its way")
	does(h, GoCommand.new("garage"))
	for i: int in 7:
		end_day(h, int(firm(h)["day"]) + 1)
	equal(int(firm(h)["day"]), 130, "a week")
	check(_she_is_there(h), "there she is")
	equal(WalkIn.step(h.get_state(), false), "barbro_door_again", "by her name")  # the month's page may be read first
	does(h, GoCommand.new("office"))
	equal(Guide.step(h.get_state()), "barbro_here_again", "Jocke knows her now")
	equal(does(h, TalkCommand.new("barbro"))["topic"], "back", "she remembers")
	OutWork.forced = -1
	WalkIn.forced = -1


## Going home with it on the counter: she takes it along, and nothing is left hanging.
func test_left_unfinished() -> void:
	var h: GameHost = _on_the_counter()
	does(h, ConnectCableCommand.new(PC + "/eth0", "o_router/lan2"))
	does(h, GoCommand.new("garage"))
	equal(WalkIn.step(h.get_state(), false), "barbro_waits", "she still waits there")  # the month's page may be read first
	end_day(h, 124)
	equal(cable_in(h, "o_router/lan2"), -1, "no loose cable")
	equal(str(_her(h)["state"]), "none", "she is home")
	check(bool(_her(h)["agreed"]), "and comes again")
	OutWork.forced = -1
	WalkIn.forced = -1


func test_saved_and_read_again() -> void:
	var h: GameHost = _on_the_counter()
	does(h, ConnectCableCommand.new(PC + "/eth0", "o_router/lan2"))
	var again: GameHost = host()
	check(again.load_save(_through_json(h.to_save())), "it can be read")
	equal(_her(again), _her(h), "her evening is the same")
	equal(again.get_state()["devices"][PC], h.get_state()["devices"][PC], "and so is her computer")
	OutWork.forced = -1
	WalkIn.forced = -1


## A save from before her: no word of her, and no computer of hers.
func test_an_old_save() -> void:
	for day: int in [122, 126]:
		var h: GameHost = _evening(day)
		var old: Dictionary = _through_json(h.to_save())
		(old["firm"] as Dictionary).erase("walk_in")
		(old["devices"] as Dictionary).erase(PC)
		var again: GameHost = host()
		check(again.load_save(old), "an old save from day %d can be read" % day)
		var seen: bool = false
		for i: int in 25:
			end_day(again, int(firm(again)["day"]) + 1)
			seen = seen or _she_is_there(again)
		equal(seen, day == 122, "from day %d" % day)
	OutWork.forced = -1
	WalkIn.forced = -1


func test_a_broken_save_is_refused() -> void:
	var h: GameHost = _evening(122)
	for wrong: Variant in ["x", {}, {"state": "gone", "day": -1, "next_day": 123, "agreed": false}, {"state": "here", "day": -1, "next_day": 130, "agreed": false},
			{"state": "none", "day": -1, "next_day": 125, "agreed": false}]:
		var bad: Dictionary = _through_json(h.to_save())
		bad["firm"]["walk_in"] = wrong
		check(not host().load_save(bad), "refused: %s" % str(wrong))
	OutWork.forced = -1
	WalkIn.forced = -1


func _through_json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))
