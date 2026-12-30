extends "res://tests/case_sawmill.gd"
## Every way to get the order list over the yard that would work on real equipment, two that nobody has thought of
## for the player, and the ones that do not help.


func test_it_comes_and_goes() -> void:
	var h: GameHost = shown_round()
	equal([mill(h)["list"], mill(h)["mended"]], ["comes_and_goes", false], "as it is found")
	var seen: Dictionary = {}
	for turn: int in 10:
		does(h, LineTurnCommand.new())
		var now: bool = bool(mill(h)["list_now"])
		seen[now] = true
		equal(str(connects(h, "m_saw", "192.168.0.10", 5150)["code"]) == "OK", now, "what is shown is what gets through")
	equal(seen.size(), 2, "both")
	equal(ping(h, "m_pc", NET)["code"], "OK", "the office is on the internet")
	refused(h.submit(ShowWorkCommand.new("mill")), "NOT_WORKING", "never on a good minute", "job")
	equal(h.submit(ShowWorkCommand.new("mill"))["connect"]["code"], "LINK_COMES_AND_GOES", "and it says why")


## Neither the computer nor Jocke says how long the cable is, how long it may be or what helps, before both numbers are read.
func test_nobody_gives_it_away() -> void:
	var h: GameHost = shown_round()
	for read: Array in [["", false], ["mark_saw", false], ["mark_office", true]]:
		if str(read[0]) != "":
			does(h, LookCommand.new(str(read[0])))
		var said: PackedStringArray = []
		var from: Dictionary = {}
		for way: Array in [["m_saw", "192.168.0.10"], ["m_saw", "192.168.0.1"], ["m_pc", "192.168.0.20"]]:
			for turn: int in 3:
				does(h, LineTurnCommand.new())
				var result: Dictionary = ping(h, way[0], way[1])
				if str(result["code"]) != "OK":
					from[way[0]] = true
					equal(result["code"], "LINK_COMES_AND_GOES", "what it is")
					texts_filled(result, "read: %s" % [read])
					for key: String in ["title", "plain", "text", "check"]:
						said.append(str(result[key]))
					for hop: Dictionary in (result["forward"] as Array) + (result["back"] as Array):
						said.append(str(hop["what"]))
		equal(from.size(), 2, "tried from both ends")
		var shown: Dictionary = h.submit(ShowWorkCommand.new("mill"))["connect"]
		said.append_array([str(shown["plain"]), str(shown["text"]), str(shown["check"])])
		var all: String = " ".join(said)
		check(all.contains("140") == bool(read[1]), "the length, once it can be worked out: %s" % [read])
		for word: String in ["100", "too long", "switch on the way", "lay fibre", "copper"]:
			check(not all.contains(word), "nobody has said %s: %s" % [word, read])
	var friend: Dictionary = Firm._read_json("res://data/friend.json")["ping"]
	for code: String in ["LINK_COMES_AND_GOES", "CABLE_TOO_LONG"]:
		for word: String in ["too long", "switch", "fibre"]:
			check(not str(friend[code]).contains(word), "nor does Jocke")
	var steps: Dictionary = OutWork.read_file("res://data/site_steps.json")["steps"]
	for id: String in ["go_mill", "mill_first", "look_saw", "look_cable"]:
		for word: String in ["100", "hundred", "too long", "fibre", "switch"]:
			check(not JSON.stringify(steps[id]).contains(word), "%s says %s" % [id, word])
	for id: String in ["office_online", "office_online_fixed"]:
		check(str(steps[id]["say"]).contains("hundred metres"), "it has been said once, before: " + id)


## A new cable of the same kind, bought by somebody who never looked. They are sent to look, and not told.
func test_the_new_cable_before_looking() -> void:
	var h: GameHost = shown_round()
	refused(h.submit(TalkCommand.new("rolf", "copper")), "UNKNOWN_LINE", "nothing is offered yet", "line")
	fetch(h, "drum")
	put_up(h, "drum")
	step(h, "look_saw")
	for what: String in ["m_saw", "mark_office"]:
		does(h, LookCommand.new(what))
	see_it_go(h)
	step(h, "look_cable")
	does(h, LookCommand.new("mark_saw"))
	step(h, "mill_same_again")


## What is on the drawing: what Rolf showed, what was put up, and nothing that has not been seen.
func test_what_has_been_seen() -> void:
	var h: GameHost = shown_round()
	equal(mill(h)["looked"], ["m_fibre", "m_router", "m_office", "m_pc"], "what Rolf shows in the office")
	put_up(h, "s8_rolf")
	check((mill(h)["looked"] as Array).has("m_half"), "whoever put it up knows where it is")
	check(not (mill(h)["looked"] as Array).has("m_saw"), "nobody has been in the saw house")


func test_half_with_his_old_switch() -> void:
	var h: GameHost = shown_round()
	put_up(h, "s8_rolf")
	step(h, "look_saw", "nothing is cut before it has been seen what is wrong")
	see_it_go(h)
	step(h, "look_cable")
	does(h, LookCommand.new("mark_office"))
	does(h, LookCommand.new("mark_shed"))
	step(h, "look_cable", "the shed is not an end")
	does(h, LookCommand.new("mark_saw"))
	step(h, "mill_cut")
	for key: String in ["say", "ask", "task", "where"]:
		var line: String = SiteLines.step(h.get_state(), Firm._read_json("res://data/isp.json"), "mill_cut", key)
		check(not line.begins_with("Cut") and not line.contains("{"), "an offer and no order: " + line)
	var other: GameHost = reloaded(h)
	does(other, TalkCommand.new("rolf", "fibre"))
	step(other, "mill_answer", "he hasn't said yes")
	does(other, TalkCommand.new("rolf", "gain_length"))
	step(other, "home_mill_order", "the box in the post is not in the way of another plan")
	does(other, UnplaceDeviceCommand.new(order_of(other, "s8_rolf")))
	step(other, "home_mill_order")
	cut(h)
	step(h, "mill_join")
	halves(h, "m_half/1", "m_half/2")
	equal(to_the_money(h, "half"), 900, "two hours and nothing else")
	equal(mill(h)["way"], "half", "the way")


## Seen by a ping instead of on the screen. When something goes off again it has to be seen once more.
func test_seen_to_stay() -> void:
	var h: GameHost = shown_round()
	put_up(h, "s8_rolf")
	cut(h)
	halves(h, "m_half/1", "m_half/2")
	step(h, "see_list")
	ping(h, "m_pc", NET)
	step(h, "see_list", "that one never went over the yard")
	equal(ping(h, "m_saw", "192.168.0.10")["code"], "OK", "over the yard")
	step(h, "show_mill")
	unplug(h, "m_half/2")
	step(h, "mill_join")
	join(h, "m_half/2", "m_saw/eth0")
	step(h, "see_list", "once more")
	equal(ping(h, "m_pc", "192.168.0.20")["code"], "OK", "from the other side")
	step(h, "show_mill")


func test_half_with_a_new_switch() -> void:
	var h: GameHost = shown_round()
	fetch(h, "s8")
	step(h, "look_saw", "bought before anything was looked at")
	for what: String in ["m_saw", "mark_office", "mark_saw"]:
		does(h, LookCommand.new(what))
	step(h, "mill_box")
	put_up(h, "s8")
	refused(h.submit(PlaceDeviceCommand.new(order_of(h, "s8_rolf"))), "NO_ROOM", "one box in the post")
	cut(h)
	halves(h, "m_new/8", "m_new/3")
	equal(to_the_money(h, "new switch"), 900 + 249, "with the switch")


func test_fibre() -> void:
	var h: GameHost = shown_round()
	does(h, LookCommand.new("mark_office"))
	does(h, LookCommand.new("mark_saw"))
	does(h, TalkCommand.new("rolf", "fibre"))
	does(h, TalkCommand.new("rolf", "gain_lightning"))
	equal(mill(h)["told"], ["lightning"], "remembered")
	fetch(h, "fibre_set")
	step(h, "mill_fibre_box")
	put_up(h, "fibre_set")
	step(h, "mill_fibre_join")
	refused(h.submit(ConnectCableCommand.new("m_fo/fibre", "m_office/6")), "WRONG_PLUG", "fibre in a copper port")
	join(h, "m_fo/fibre", "m_fs/fibre")
	join(h, "m_office/6", "m_fo/lan")
	unplug(h, "m_saw/eth0")
	join(h, "m_fs/lan", "m_saw/eth0")
	equal(to_the_money(h, "fibre"), 900 + 3450, "with the parts")
	equal(mill(h)["way"], "fibre", "the way")


## Nobody has thought of it for the player: half way, but past the office's switch, straight into Rolf's router.
func test_odd_straight_into_the_router() -> void:
	var h: GameHost = shown_round()
	put_up(h, "s8_rolf")
	cut(h)
	join(h, "m_router/lan3", "m_half/4")
	join(h, "m_half/7", "m_saw/eth0")
	equal(to_the_money(h, "router"), 900, "paid the same")


## An R5 as a plain switch: two LAN ports, and an address that is not in the way.
func test_odd_a_router_used_as_a_switch() -> void:
	var h: GameHost = shown_round()
	fetch(h, "r5")
	put_up(h, "r5")
	cut(h)
	halves(h, "m_r5/lan1", "m_r5/lan2")
	if not bool(mill(h)["mended"]):
		check(str(Guide.step(h.get_state())) in ["mill_no_internet", "mill_join_lost"], "it says what is wrong")
		does(h, SetRouterLanCommand.new("m_r5", "192.168.0.2", "255.255.255.0"))
	equal(to_the_money(h, "R5 as a switch"), 900 + 695, "with the router")


## An R5 as a router: the saw house gets a network of its own behind it.
func test_odd_a_network_behind_a_router() -> void:
	var h: GameHost = shown_round()
	fetch(h, "r5")
	put_up(h, "r5")
	cut(h)
	halves(h, "m_r5/wan", "m_r5/lan2")
	step(h, "mill_join_lost")
	does(h, SetRouterLanCommand.new("m_r5", "192.168.7.1", "255.255.255.0"))
	does(h, SetInternetCommand.new("m_r5", "auto"))
	does(h, SetPcAddressCommand.new("m_saw", "192.168.7.20", "255.255.255.0", "192.168.7.1", ""))
	equal(to_the_money(h, "behind a router"), 900 + 695, "with the router")


## Fibre, with the converter in the office in Rolf's router and the old cable left hanging.
func test_odd_fibre_from_the_router() -> void:
	var h: GameHost = shown_round()
	fetch(h, "fibre_set")
	put_up(h, "fibre_set")
	unplug(h, "m_saw/eth0")
	join(h, "m_fs/lan", "m_saw/eth0")
	join(h, "m_fs/fibre", "m_fo/fibre")
	join(h, "m_fo/lan", "m_router/lan2")
	to_the_money(h, "fibre from the router")


func test_a_new_cable_does_not_help() -> void:
	var h: GameHost = shown_round()
	for what: String in ["mark_office", "mark_saw"]:
		does(h, LookCommand.new(what))
	does(h, TalkCommand.new("rolf", "copper"))
	does(h, GoCommand.new("garage"))
	step(h, "mill_order")
	does(h, GoCommand.new("mill"))
	var before: int = int(firm(h)["money"]) - int(firm(h)["loan"])
	fetch(h, "drum")
	equal(int(firm(h)["money"]) - int(firm(h)["loan"]), before - 790, "it costs")
	step(h, "mill_drum")
	for what: String in ["m_saw", "mark_office", "mark_saw"]:
		does(h, LookCommand.new(what))
	var other: GameHost = reloaded(h)
	does(other, GoCommand.new("garage"))
	does(other, ReturnItemCommand.new(order_of(other, "drum")))
	equal(int(firm(other)["money"]) - int(firm(other)["loan"]), before, "sent back for the whole price")
	step(other, "go_mill_again", "and nobody asks for it once more")
	does(other, GoCommand.new("mill"))
	check(Guide.step(other.get_state()) in ["look_saw", "look_cable", "mill_choose"], "back to thinking")
	put_up(h, "drum")
	equal([mill(h)["list"], mill(h)["way"], mill(h)["yard"]["new"]], ["comes_and_goes", "copper", true], "the same as before")
	equal(device(h, "m_saw")["ports"]["eth0"]["peer"], "m_office/5", "in the ports the old one had")
	step(h, "mill_same_again")
	refused(h.submit(UnplaceDeviceCommand.new(order_of(h, "drum"))), "TOOK_A_PLACE", "it hangs there")
	var home: GameHost = reloaded(h)
	does(home, GoCommand.new("garage"))
	refused(home.submit(ReturnItemCommand.new(order_of(home, "drum"))), "NO_RETURN", "it hangs over the yard")
	reloaded(h)
	put_up(h, "s8_rolf")
	cut(h)
	halves(h, "m_half/1", "m_half/2")
	equal(to_the_money(h, "after the new cable"), 900, "he does not pay for what did not help")


## A cable that has been cut can be put right with a new one, and is then as bad as it was.
func test_a_new_cable_after_the_cut() -> void:
	var h: GameHost = shown_round()
	cut(h)
	fetch(h, "drum")
	step(h, "mill_drum")  # what was bought for it is named, and it needs no halves
	put_up(h, "drum")
	equal([mill(h)["list"], mill(h)["yard"]["copper"]], ["comes_and_goes", "whole"], "whole again")


## The fibre and the drum are on the list while there is a yard to cross, and an order says the same as the list.
func test_what_is_on_the_price_list() -> void:
	for there: GameHost in [micke_sits(), in_the_door(), shown_round()]:
		for item: String in ["fibre_set", "drum"]:
			var listed: bool = (firm(there)["price_list"] as Array).has(item)
			equal(listed, str(mill(there)["state"]) == "seen", item + " is on the list")
			equal(str(OrderItemCommand.new(item, "mill").validate(there._sim)["code"]), "OK" if listed else "NOT_WANTED", item + " can be ordered")
	var h: GameHost = shown_round()
	refused(h.submit(OrderItemCommand.new("drum", "mill")), "NOT_THERE", "the price list lies in the garage")
	does(h, GoCommand.new("garage"))
	refused(h.submit(OrderItemCommand.new("r8", "mill")), "NO_USE", "a box that nobody needs there", "item")


func test_what_the_yard_does_not_allow() -> void:
	var h: GameHost = shown_round()
	put_up(h, "s8_rolf")
	refused(h.submit(ConnectCableCommand.new("m_office/6", "m_half/1")), "YARD_NOT_CUT", "straight past")
	var spare: Dictionary = h.submit(ConnectCableCommand.new("m_office/6", "m_router/lan4"))
	equal(spare["ok"], true, "a short one is no trouble")
	refused(h.submit(CutCableCommand.new(int(spare["cable_id"]))), "NOT_THIS_ONE", "not that one")
	cut(h)
	refused(h.submit(CutCableCommand.new(-1)), "YARD_CUT", "once")
	refused(h.submit(ConnectCableCommand.new("m_office/5", "m_saw/eth0")), "YARD_CUT", "too short now")
	join(h, "m_office/5", "m_half/1")
	refused(h.submit(ConnectCableCommand.new("m_office/7", "m_half/2")), "YARD_IN_USE", "one half to each house")
	equal([mill(h)["yard"]["office"], mill(h)["yard"]["saw"]], ["m_office/5", "m_saw/eth0"], "where the halves are")
	reloaded(h)
	unplug(h, "m_half/1")
	does(h, GoCommand.new("garage"))
	refused(h.submit(CutCableCommand.new(-1)), "NOT_THERE", "from the garage")
	refused(h.submit(OrderItemCommand.new("drum")), "NO_USE", "nobody needs it here", "item")


## Pulled out at both ends first, and cut then.
func test_cut_while_it_hangs_loose() -> void:
	var h: GameHost = shown_round()
	unplug(h, "m_saw/eth0")
	equal(mill(h)["list"], "gone", "nothing at all")
	does(h, CutCableCommand.new(-1))
	put_up(h, "s8_rolf")
	halves(h, "m_half/1", "m_half/2")
	works(h, "cut loose")
	refused(h.submit(UnplaceDeviceCommand.new(order_of(h, "s8_rolf"))), "HAS_CABLE", "with cables in it")
