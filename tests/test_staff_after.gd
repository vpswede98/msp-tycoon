extends "res://tests/case_errands.gd"
## What the next mornings show of what somebody of ours has done at the school.


func test_kent_ove_tries_one_when_nothing_is_said() -> void:
	var h: GameHost = with("kent_ove")
	sent(h, ["page", "what"], "range", "192.168.10.150")
	equal([s(h)["stage"], told(h).has("tried_one"), s(h)["mended"]], ["again", true, false], "the one by the door works, and that is all he knows")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "again")
	equal([(s(h)["mails"] as Array)[-1]["id"], now(h)], ["agneta_pcs", "school_again"], "Agneta writes which ones")
	# A new paper is one way on, and going there oneself is another.
	sent(h, ["page", "what", "try_all"], "range", "192.168.10.199")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")


func test_malin_changes_one_thing_more() -> void:
	var h: GameHost = with("malin")
	sent(h, ["page", "what", "try_all"], "time", "120")
	check(told(h).has("one_more_quiet") and not told(h).has("one_more"), "she says that something was changed, and not what")
	equal(device(h, "s_box")["dhcp"]["first"], "192.168.10.2", "it begins further down")
	var seen: Array[String] = home_until(h, func() -> bool: return str(s(h)["stage"]) == "again")
	equal((s(h)["mails"] as Array)[-1]["id"], "agneta_copier", "somebody got the old copier's number: " + str(seen))
	go(h, "school")
	equal(now(h), "school_copier", "the sixteen work, so it is about the copier, and it may be changed in the evening")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.199"))
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	equal((s(h)["mails"] as Array).filter(func(mail: Dictionary) -> bool: return str(mail["id"]).begins_with("agneta_thanks")).size(), 1, "she asks about the pay once")


func test_malin_tells_when_she_was_asked_to() -> void:
	var h: GameHost = with("malin")
	sent(h, ["page", "what", "try_all", "write_down"], "time", "120")
	equal([s(h)["stage"], now(h)], ["result", "read_tells"], "the evening it is told")
	check(told(h).has("one_more"), "it is on the paper, so it can be put right the same evening")
	go(h, "school")
	equal(now(h), "school_copier", "and that is what is to be done there")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149"))
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	h = with("malin")
	sent(h, ["copier"], "", "")
	equal([told(h).has("own_idea"), s(h)["mended"], s(h)["later"]], [true, true, {}], "she finds it herself, and leaves the copier alone")


func test_dragan_finds_it_himself() -> void:
	var h: GameHost = with("dragan")
	sent(h, ["vouch"], "", "")
	equal([told(h), s(h)["mended"], s(h)["later"]], [["own_idea", "did_time", "tried_all"], true, {}], "one day")


func test_taken_back_by_hand_comes_back() -> void:
	var h: GameHost = with("dragan")
	sent(h, ["what", "vouch"], "free", "3")
	equal([s(h)["stage"], s(h)["mended"], (s(h)["later"] as Dictionary).is_empty()], ["again", true, false], "they worked that day, and the next morning somebody was without")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "again")
	check(str((s(h)["mails"] as Array)[-1]["id"]) in ["agneta_staff"], "the staff, not the pupils: " + str((s(h)["mails"] as Array)[-1]))
	go(h, "school")
	equal(now(h), "school_others", "the sixteen work")
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.199"))
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	equal((s(h)["mails"] as Array)[-1]["id"], "agneta_thanks_staff", "and then it holds")
	equal((s(h)["mails"] as Array).filter(func(mail: Dictionary) -> bool: return str(mail["id"]).begins_with("agneta_thanks")).size(), 1, "one thank you")
