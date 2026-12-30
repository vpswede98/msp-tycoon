extends "res://tests/case_sawmill.gd"
## What somebody who only saw the screen stumbled over on 26 and 27 June: a cable that is cut in every order, and the old one that is
## forgotten in its port.

const WAYS: Dictionary = {"fibre": "fibre_set", "copper": "drum", "half": "s8_rolf"}


func said(h: GameHost, key: String) -> String:
	return SiteLines.step(h.get_state(), {}, Guide.step(h.get_state()), key)


func ready_to_choose() -> GameHost:
	var h: GameHost = shown_round()
	see_it_go(h)
	for mark: String in ["mark_office", "mark_saw"]:
		does(h, LookCommand.new(mark))
	return h


## Cut before anything is bought, while it is on its way, or when it has come: every way over the yard still leads to the list.
func test_cut_at_any_time() -> void:
	for way: String in WAYS:
		for when: String in ["at once", "on its way", "it is here"]:
			var label: String = "%s, cut %s" % [way, when]
			var h: GameHost = ready_to_choose()
			does(h, TalkCommand.new("rolf", way))
			if way != "copper":
				does(h, TalkCommand.new("rolf", {"fibre": "gain_length", "half": "worse_box"}[way]))
			if when == "at once":
				cut(h)
			if WAYS[way] != "s8_rolf":
				does(h, GoCommand.new("garage"))
				does(h, OrderItemCommand.new(WAYS[way], "mill"))
				if when == "on its way":
					does(h, GoCommand.new("mill"))
					cut(h)
					step(h, "home_mill_parts", label)
					does(h, GoCommand.new("garage"))
				rest(h)
				step(h, "go_mill_parts", label)
				does(h, GoCommand.new("mill"))
			if str(mill(h)["yard"]["copper"]) == "whole":
				cut(h)
			step(h, {"fibre": "mill_fibre_box", "copper": "mill_drum", "half": "mill_box"}[way], label)
			check(not said(h, "say").contains("{"), said(h, "say"))
			equal(SiteLines.remarks(h.get_state()).filter(func(id: String) -> bool: return id.begins_with("cut_")), {"fibre": ["cut_fibre"], "copper": ["cut_drum"], "half": []}[way], label + ": what he says about it")
			put_up(h, WAYS[way])
			match way:
				"fibre":
					for side: String in ["office", "saw"]:
						does(h, YardPlugCommand.new(side, ""))
					join(h, "m_fo/fibre", "m_fs/fibre")
					join(h, "m_office/6", "m_fo/lan")
					join(h, "m_fs/lan", "m_saw/eth0")
				"copper":
					step(h, "mill_same_again", label + ": just as long, and whole again")
					put_up(h, "s8_rolf")
					cut(h)
					halves(h, "m_half/1", "m_half/2")
				"half":
					halves(h, "m_half/1", "m_half/2")
			works(h, label)


## The old cable is said to be in before Rolf is told that it is done, and only where it still is.
func test_the_old_cable_comes_out_first() -> void:
	for is_cut: bool in [false, true]:
		var label: String = "cut: %s" % is_cut
		var h: GameHost = ready_to_choose()
		fetch(h, "fibre_set")
		put_up(h, "fibre_set")
		if is_cut:
			cut(h)
			does(h, YardPlugCommand.new("saw", ""))
		else:
			does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0"), "m_saw/eth0"))
		join(h, "m_fo/fibre", "m_fs/fibre")
		join(h, "m_office/6", "m_fo/lan")
		join(h, "m_fs/lan", "m_saw/eth0")
		step(h, "mill_pull_old", label)
		for key: String in ["say", "ask", "where"]:
			check(said(h, key).contains("in the office") and not said(h, key).contains("in the saw house"), label + ": " + said(h, key))
		var target: Dictionary = Guide.targets(h.get_state())
		equal((target.get("in", []) as Array).map(func(one: Dictionary) -> Array: return [one["port"], one["spot"]]), [["m_office/5", "office"]], label + ": that plug is marked")
		does(h, YardPlugCommand.new("office", ""))
		works(h, label)


## What can be offered gives away what is wrong, so nothing is offered before both numbers are read. When he has said yes, the others
## are gone until the player thinks again.
func test_what_he_is_offered() -> void:
	var h: GameHost = shown_round()
	see_it_go(h)
	h._sim.firm.mill.note("looked", MillWork.PINGED)
	does(h, LookCommand.new("mark_office"))
	for offer: String in WAYS:
		check(not SiteTalk.says(h.get_state(), "rolf").has(offer), offer + " with one number read")
	does(h, LookCommand.new("mark_saw"))
	for offer: String in WAYS:
		check(SiteTalk.says(h.get_state(), "rolf").has(offer), offer + " with both")
	does(h, TalkCommand.new("rolf", "fibre"))
	does(h, TalkCommand.new("rolf", "gain_length"))
	equal(SiteTalk.says(h.get_state(), "rolf"), ["other_way"], "he has said yes to the fibre")
	does(h, TalkCommand.new("rolf", "other_way"))
	equal(SiteTalk.says(h.get_state(), "rolf"), ["half", "fibre", "copper"], "and the player has thought again")


## The new cable does the same thing as the old one, so then there is something to offer again.
func test_the_drum_is_no_agreement_when_it_did_not_help() -> void:
	var h: GameHost = ready_to_choose()
	does(h, TalkCommand.new("rolf", "copper"))
	equal(SiteTalk.says(h.get_state(), "rolf"), ["other_way"], "he has said yes to the drum")
	fetch(h, "drum")
	put_up(h, "drum")
	equal(SiteTalk.says(h.get_state(), "rolf"), ["half", "fibre"], "it is just as long")


## He agreed to the fibre himself, so he does not ask what was done about it. One who was never asked does.
func test_he_knows_what_he_agreed_to() -> void:
	for has_agreed: bool in [true, false]:
		var h: GameHost = ready_to_choose()
		if has_agreed:
			does(h, TalkCommand.new("rolf", "fibre"))
			does(h, TalkCommand.new("rolf", "gain_length"))
		glass(h)
		works(h, "fibre")
		does(h, ShowWorkCommand.new("mill"))
		does(h, TalkCommand.new("rolf", "too_long"))
		equal(SiteTalk.says(h.get_state(), "rolf"), [] if has_agreed else ["did_fibre"], "agreed: %s" % has_agreed)
		equal(MillTalk.has_asked_for_bill(h.get_state()), has_agreed, "the bill comes by itself")
		if not has_agreed:
			does(h, TalkCommand.new("rolf", "did_fibre"))
		does(h, GoCommand.new("garage"))
		check(said(h, "say").contains("the parts") and not said(h, "say").contains("{"), "Jocke about the bill: " + said(h, "say"))


## The words are asked for from the first evening of the game, long before there is a sawmill.
func test_the_lines_before_the_sawmill() -> void:
	var state: Dictionary = host().get_state()
	check(not (state["firm"]["mill"] as Dictionary).has("due"), "nothing is due there yet")
	check(MillGuide.values(state, "mill_invoice").has("and_parts"), "and the words can be filled in")


## Fifty pings are most of a minute, and not fifty of them.
func test_a_ping_takes_a_second() -> void:
	var h: GameHost = shown_round()
	var from: int = int(firm(h)["clock"])
	for number: int in range(1, 51):
		h.submit(PingCommand.new("m_pc", "192.168.0.20", number, 50))
	equal(int(firm(h)["clock"]) - from, 1, "one minute")


## Whoever drives off with the cable out of the computer hears about it, once.
func test_what_is_left_behind() -> void:
	var h: GameHost = ready_to_choose()
	does(h, GoCommand.new("garage"))
	check(not SiteLines.remarks(h.get_state()).has("left_no_list"), "it comes and goes, as it did before")
	does(h, GoCommand.new("mill"))
	unplug(h, "m_saw/eth0")
	check(not SiteLines.remarks(h.get_state()).has("left_no_list"), "not while one is there")
	does(h, GoCommand.new("garage"))
	check(SiteLines.remarks(h.get_state()).has("left_no_list"), "the list is gone")
	check(not SiteLines.remark(h.get_state(), {}, "left_no_list").contains("{"), "in words")
	does(h, NoteSeenCommand.new("remark_left_no_list"))
	check(not SiteLines.remarks(h.get_state()).has("left_no_list"), "once")


## Somebody who goes home instead of driving out to Rolf hears that he waited, once.
func test_he_waited() -> void:
	var h: GameHost = in_the_door()
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("rolf"))
	does(h, TalkCommand.new("rolf", "look"))
	check(not SiteLines.remarks(h.get_state()).has("rolf_waited"), "not the same evening")
	does(h, EndDayCommand.new(-1))
	check(SiteLines.remarks(h.get_state()).has("rolf_waited"), "the evening after")
	check(not SiteLines.remark(h.get_state(), {}, "rolf_waited").contains("{"), "in words")
	does(h, NoteSeenCommand.new("remark_rolf_waited"))
	check(not SiteLines.remarks(h.get_state()).has("rolf_waited"), "once")
	does(h, GoCommand.new("mill"))
	does(h, TalkCommand.new("rolf"))
	equal(mill(h)["state"], "seen", "and he can still be driven out to")


## Another way is agreed on: what there is to order changes in the line, though the step is the same.
func test_what_to_order_follows_the_last_way() -> void:
	var h: GameHost = ready_to_choose()
	does(h, TalkCommand.new("rolf", "copper"))
	step(h, "home_mill_order", "copper")
	var before: String = said(h, "ask")
	does(h, TalkCommand.new("rolf", "other_way"))
	does(h, TalkCommand.new("rolf", "fibre"))
	does(h, TalkCommand.new("rolf", "gain_length"))
	step(h, "home_mill_order", "fibre")
	check(said(h, "ask") != before and said(h, "ask").contains("fibre"), said(h, "ask"))


## The player leaves with his question unanswered: he asks it again, and another way can still be chosen.
func test_he_still_asks() -> void:
	for offer: String in ["fibre", "half"]:
		var h: GameHost = ready_to_choose()
		does(h, TalkCommand.new("rolf", offer))
		var topic: String = SiteTalk.topic(h.get_state(), "rolf")
		equal(topic, "mill/still_asks_" + offer, "his question")
		var line: String = " ".join(PlaceTalk.lines(h.get_state(), "rolf", topic))
		check(line.contains("still") and not line.contains("{"), line)
		check(SiteTalk.says(h.get_state(), "rolf").has("other_way"), "and the player can think again")
		does(h, TalkCommand.new("rolf", "other_way"))
		equal(SiteTalk.says(h.get_state(), "rolf"), ["half", "fibre", "copper"], "with all three ways there")
		check(not SiteTalk.topic(h.get_state(), "rolf").begins_with("mill/still_asks"), "and he asks no more")
