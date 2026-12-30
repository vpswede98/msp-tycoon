extends "res://tests/test_school_alone.gd"
## The lesson: what the player does at the computers. One that got no address waits until somebody lets it ask again, the others there do the
## same after them, and the teacher lets the whole class try at once. Any other way that works on real equipment works here too.

const THREE: Array = ["s_pc06", "s_pc11", "s_pc14"]


func ip(h: GameHost, id: String) -> String:
	return str(device(h, id)["ports"]["eth0"]["ip"])


func mended(h: GameHost) -> Array:
	return [s(h)["now"], s(h)["mended"], s(h)["can_ask"]]


func test_nothing_helps_before_the_box_is_mended() -> void:
	var h: GameHost = in_the_lesson()
	var reply: Dictionary = does(h, RenewAddressCommand.new("s_pc06"))
	equal([reply["ip"], reply["followed"], now(h)], ["", [], "school_mend"], "there is none to get")
	equal(h.submit(PingCommand.new("s_pc06", "192.168.10.1"))["ping"]["code"], "NO_LEASE", "and it reaches nobody")
	reply = does(h, RenewAddressCommand.new("s_pc01"))
	equal([reply["ip"] != "", reply["followed"]], [true, []], "one that has an address keeps it")
	refused(h.submit(SayCommand.new("teacher", "all")), "UNKNOWN_LINE", "nothing has been changed yet", "line")


func test_the_other_two_follow() -> void:
	for first: String in THREE:
		var h: GameHost = in_the_lesson()
		does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, 480))
		equal([ip(h, first), now(h)], ["", "school_renew"], "Apply in the box gives nobody an address")
		var ping: Dictionary = h.submit(PingCommand.new(first, "192.168.10.1"))["ping"]
		check(str(ping["plain"]).contains("has to ask again"), str(ping["plain"]))
		h = reloaded(h)
		equal([ip(h, first), now(h)], ["", "school_renew"], "also after loading")
		var reply: Dictionary = does(h, RenewAddressCommand.new(first))
		equal([reply["ip"], (reply["followed"] as Array).size()], [ip(h, first), 2], "it has one, and the two others do the same")
		equal(mended(h), [16, true, []], first + " first")


## Only one address is taken back. Then only one of them gets it, and the class shows who does not.
func test_one_address_is_not_enough() -> void:
	var h: GameHost = in_the_lesson()
	does(h, FreeLeaseCommand.new("s_box", str(SchoolDay.list(h._sim, "s_box")[0]["id"])))
	equal(now(h), "school_renew", "there is one")
	var reply: Dictionary = does(h, RenewAddressCommand.new("s_pc11"))
	equal([reply["ip"] != "", reply["followed"], s(h)["now"], now(h)], [true, [], 14, "school_mend"], "and it was the only one")
	reply = does(h, SayCommand.new("teacher", "all"))
	equal([reply["without"], s(h)["teacher_lines"]], [["s_pc06", "s_pc14"], ["all"]], "the class shows it, and can be asked again")
	check(str(reply["seen"]).contains("6 and 14"), str(reply["seen"]))
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.249", 1, -1))
	does(h, RenewAddressCommand.new("s_pc06"))
	reply = does(h, SayCommand.new("teacher", "all"))
	equal([reply["without"], s(h)["teacher_lines"]], [[], []], "now all of them have it")


## Rule 9: whatever works on real equipment.
func test_every_other_way() -> void:
	var typed: GameHost = in_the_lesson()
	for at: int in 3:
		does(typed, SetPcAddressCommand.new(THREE[at], "192.168.10.%d" % (30 + at), "255.255.255.0", "192.168.10.1", "192.168.10.1"))
	equal(mended(typed), [16, true, []], "typed in at the three: nobody has to ask")
	var mixed: GameHost = in_the_lesson()
	does(mixed, SetPcAddressCommand.new("s_pc06", "192.168.10.30", "255.255.255.0", "192.168.10.1", "192.168.10.1"))
	does(mixed, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.249", 1, -1))
	equal(s(mixed)["can_ask"], ["s_pc11", "s_pc14"], "one typed in, and the two others ask")
	does(mixed, RenewAddressCommand.new("s_pc14"))
	equal(mended(mixed), [16, true, []], "typed in and asked for")
	does(mixed, SetPcAutoCommand.new("s_pc06"))
	equal(mended(mixed), [16, true, []], "back to asking: it asks at once")
	refused(typed.submit(RenewAddressCommand.new("s_pc06")), "ASKS_NOBODY", "it has a typed one")
	var pulled: GameHost = in_the_lesson()
	does(pulled, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, 480))
	for id: String in THREE:
		var other: String = pulled._sim.peer_of(id + "/eth0")
		unplug(pulled, id + "/eth0")
		does(pulled, ConnectCableCommand.new(id + "/eth0", other))
	equal(mended(pulled), [16, true, []], "a cable pulled and put back: it asks then")


## Whoever drives home without letting them ask: they are switched on again the next morning, and that is as good.
func test_they_ask_the_next_morning() -> void:
	var h: GameHost = in_the_lesson()
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, 480))
	go(h, "garage")
	equal(s(h)["stage"], "planned", "nobody says thank you while three are without")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	equal(mails(h)[-1], "agneta_thanks_alone", "she writes when she has seen it")
	equal(mails(h).size(), 2, "and nothing before that")


func test_in_the_evening_it_is_the_same() -> void:
	var h: GameHost = in_the_lesson()
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.105", 1, 480))
	go(h, "garage")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "again" and GameDate.is_working_day(int(firm(h)["day"])))
	go(h, "school")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, 480))
	equal(now(h), "school_renew", "somebody has to let them ask")
	does(h, RenewAddressCommand.new(str((s(h)["can_ask"] as Array)[0])))
	equal([now(h), s(h)["teacher_lines"]], ["school_done", []], "and there is no class to ask")


## Saves from before the computers waited: in the lesson, before and after the box was changed.
func test_older_saves() -> void:
	var before: Dictionary = in_the_lesson().to_save()
	(before["firm"]["school"] as Dictionary).erase("gave_up")
	var h: GameHost = host()
	check(h.load_save(before), "from before")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, 480))
	if now(h) == "school_renew":
		does(h, RenewAddressCommand.new("s_pc06"))
	equal(mended(h), [16, true, []], "it leads on")
	var after: Dictionary = h.to_save()
	(after["firm"]["school"] as Dictionary).erase("gave_up")
	h = host()
	check(h.load_save(after), "from after")
	equal([mended(h), now(h)], [[16, true, []], "school_all"], "all of them keep what they have")
	go(h, "garage")
	equal(s(h)["stage"], "over", "and nobody has to ask the class")
	var broken: Dictionary = in_the_lesson().to_save()
	broken["firm"]["school"]["gave_up"] = [7]
	check(not host().load_save(broken), "one that somebody has changed is refused")


## The old copier has 192.168.10.20 typed in. A range with that one in it works today, and somebody says so in time.
func test_the_copiers_address_is_not_lent() -> void:
	var h: GameHost = in_the_lesson()
	equal(s(h)["taken"], [], "nobody lends it as it is found")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.10", "192.168.10.149", 1, -1))
	does(h, RenewAddressCommand.new("s_pc06"))
	equal(mended(h), [16, true, []], "it is allowed, and all of them work today")
	equal([now(h), s(h)["taken"]], ["school_taken", [{"who": "the old copier", "ip": "192.168.10.20"}]], "but it is said")
	reloaded(h)
	equal(now(h), "school_taken", "also in a save")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.30", "192.168.10.149", 1, -1))
	equal([now(h), s(h)["taken"]], ["school_all", []], "a range beside it is enough")
	var left: GameHost = in_the_lesson()
	does(left, SetDhcpCommand.new("s_box", true, "192.168.10.10", "192.168.10.149", 1, -1))
	does(left, RenewAddressCommand.new("s_pc06"))
	go(left, "garage")
	check(now(left) != "school_taken" and now(left) != "go_school_day", "whoever drives home with it so is not sent back: " + now(left))


## The box lends the copier's own address to the first that asks: the step says who has it as well, and what helps.
func test_two_with_the_same_address_is_said() -> void:
	var h: GameHost = in_the_lesson()
	equal(s(h)["double"], {}, "nobody shares one as it is found")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.20", "192.168.10.149", 1, -1))
	does(h, RenewAddressCommand.new("s_pc06"))
	equal([ip(h, "s_pc06"), s(h)["mended"]], ["192.168.10.20", false], "the first free one is the copier's")
	equal([now(h), s(h)["double"]], ["school_double", {"ip": "192.168.10.20", "one": "Computer 6", "other": "the old copier", "typed": ""}], "so that is the next step")
	equal(GuideErrands.targets(h.get_state(), now(h)), {"kind": "device", "device": "s_box"}, "at the box")
	# Typed in on the computer it works, but the box may lend that one one day, and the copier's too.
	does(h, SetPcAddressCommand.new("s_pc06", "192.168.10.50", "255.255.255.0", "192.168.10.1", "198.51.100.53"))
	equal([mended(h).slice(0, 2), now(h)], [[16, true], "school_taken"], "all of them work, and it is said what can happen")
	equal((s(h)["taken"] as Array).map(func(one: Dictionary) -> String: return str(one["ip"])), ["192.168.10.20", "192.168.10.50"], "both of them")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.51", "192.168.10.149", 1, -1))
	equal([s(h)["taken"], now(h)], [[], "school_all"], "a range beside both is enough")


## He has said that he is at work at ten, so he is not in the garage that morning.
func test_jocke_is_at_work_in_the_morning() -> void:
	var h: GameHost = in_the_lesson()
	go(h, "garage")
	equal([SiteTalk.where_is_jocke(h.get_state()), SiteTalk.is_jocke_beside(h.get_state())], [SiteTalk.AT_WORK, false], "he rings from there")
	go(h, "school")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, 480))
	does(h, RenewAddressCommand.new("s_pc06"))
	go(h, "garage")
	check(SiteTalk.where_is_jocke(h.get_state()) != SiteTalk.AT_WORK, "and in the evening he is back")


## The mail that the card speaks of is not spoken of as one more.
func test_one_mail_is_one_mail() -> void:
	var h: GameHost = asked_by_school()
	var line: String = "The mail is from Agneta Broman. Click the garage door."
	equal(SiteLines.with_mail(h.get_state(), "go_school", "where", line, "Agneta Broman"), line, "it is the same one")
	check(SiteLines.with_mail(h.get_state(), "go_school", "where", line, "Rolf Westin").contains("Rolf"), "another one is said")
