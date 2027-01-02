extends "res://tests/case_zeb.gd"
## Bergs Mack and the car wash next door: both have a router with the same network inside. The two ways to build it, what is forgotten on the way, what each
## way costs, the day it comes, and a save at every step.

const PETROL_NEW: Array = [["new_numbers", "mk_r", "192.168.2.0"], ["open_for", "mk_wash_r", "mk_till"]]
const WASH_NEW: Array = [["new_numbers", "mk_wash_r", "192.168.2.0"], ["address", "mk_till", "itself"], ["open_for", "mk_wash_r", "mk_till"]]
const WASH_TYPED: Array = [["new_numbers", "mk_wash_r", "192.168.2.0"], ["address", "mk_till", "outside"], ["open_for", "mk_wash_r", "mk_till"]]
const ONE_BOX: Array = [["box", "s8", "mk_wash_r"], ["address", "mk_till", "itself"]]
const ONE_TYPED: Array = [["box", "s8", "mk_wash_r"], ["address", "mk_till", "outside"]]

## The evening he calls from there: without the sewing machine shop before it, and with it.
static var _evenings: Dictionary = {}


func open_it(c: int, d: int = 1) -> void:
	Zeb.forced = 1
	Zeb.autumn_forced = 1
	ZebDays.forced = 1
	ZebAlone.forced = c
	ZebSame.forced = d
	ZebAway.forced = 0
	Care.forced = 0


func close_it() -> void:
	Zeb.forced = -1
	Zeb.autumn_forced = -1
	ZebDays.forced = -1
	ZebAlone.forced = -1
	ZebSame.forced = -1
	ZebAway.forced = -1
	Care.forced = -1
	Care.forced_c2 = -1


func loaded(save: String) -> GameHost:
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(save) as Dictionary), "the save loads")
	return h


## The day he calls from the car wash. `c`: 1 with the sewing machine shop before it.
func rings(c: int = 0) -> GameHost:
	if not _evenings.has(c):
		var made: GameHost = written()
		open_it(c)
		does(made, SettleZebCommand.new("both"))
		for earlier: String in Zeb.order():
			until(made, func() -> bool:
				if ZebAlone.is_calling(made._sim.firm):
					does(made, AnswerMumCommand.new(ZebAlone.AS_NOW))
				return bool(z(made)["rings"]))
			if earlier == ZebSame.ID:
				break
			does(made, AnswerZebCommand.new())
			solve(made, WAYS[earlier][0])
			does(made, HangUpZebCommand.new("done"))
		_evenings[c] = JSON.stringify(made.to_save())
	open_it(c)
	return loaded(_evenings[c])


func wash(c: int = 0) -> GameHost:
	var h: GameHost = rings(c)
	does(h, AnswerZebCommand.new())
	equal(str(call_of(h).get("id", "")), ZebSame.ID, "he is at the car wash")
	return h


func ok_needs(h: GameHost) -> Array:
	return net_state(h, ZebSame.ID).filter(func(need: Dictionary) -> bool: return bool(need["ok"])).map(func(need: Dictionary) -> String: return str(need["id"]))


func hint_of(h: GameHost) -> String:
	return str(call_of(h)["hint"]["key"])


func said_of(what: String) -> String:
	return str(ZebCall._words("did", what)).get_slice("{", 0)


func offers_of(h: GameHost, kind: String, from: String) -> Array:
	for one: Dictionary in call_of(h)["can_suggest"]:
		if str(one["kind"]) == kind and str(one["from"]) == from:
			return one["to"]
	return ["not there"]


## The same evening out of a file: everything works and can be said as before.
func again(h: GameHost, label: String) -> GameHost:
	var other: GameHost = loaded(JSON.stringify(h.to_save()))
	equal(ok_needs(other), ok_needs(h), label + ": the same works")
	equal(ZebSame.way(other._sim), ZebSame.way(h._sim), label + ": it is built the same way")
	equal(JSON.stringify(call_of(other).get("can_suggest", [])), JSON.stringify(call_of(h).get("can_suggest", [])), label + ": the same can be said")
	equal(JSON.stringify(call_of(other).get("hint", {})), JSON.stringify(call_of(h).get("hint", {})), label + ": and Jocke thinks the same")
	return other


# ---------------------------------------------------------------------------

func test_how_it_is_when_he_comes() -> void:
	var h: GameHost = wash()
	var sim: NetworkSim = h._sim
	equal(ok_needs(h), ["pump", "kent_net"], "the petrol station works, and nothing in the car wash")
	equal([Ip.to_text(sim.dev("mk_r").nets[0].ip), Ip.to_text(sim.dev("mk_wash_r").nets[0].ip)], ["192.168.1.1", "192.168.1.1"], "both have the same number")
	check(not sim.same_on_both_sides(sim.dev("mk_wash_r")).is_empty(), "and that is why")
	equal(sim.port_address("mk_r/wan"), Ip.parse("203.0.113.99"), "it has an address of its own")
	check(Array(sim._device_order).all(func(id: String) -> bool: return not id.begins_with("mk_bun") and not id.begins_with("mk_old")), "nothing of the bakery came along")
	equal([ZebSame.eyes("petrol"), ZebSame.eyes("wash")], ["kent", "zeb"], "Kent looks in one house, and Zeb in the other")
	equal([ZebSame.way(sim), str(call_of(h)["agreed"])], ["", "1.5 or 3"], "nothing is built, and there are two prices")
	equal([str(call_of(h)["at"]), (call_of(h)["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return str(one["kind"]) in ["go", "pack"])], ["", false], "he is not on the road between two customers")
	again(h, "when he calls")
	close_it()


func test_every_way_works_and_has_its_price() -> void:
	for one: Array in [[PETROL_NEW, "apart", 6, 780, 0], [WASH_NEW, "apart", 6, 780, 0], [WASH_TYPED, "apart", 6, 780, 0], [ONE_BOX, "one", 3, 390, 249], [ONE_TYPED, "one", 3, 390, 249]]:
		var h: GameHost = wash()
		var label: String = str(one[0])
		for step: Array in one[0]:
			check(not bool(call_of(h)["works"]), "%s: not before %s" % [label, step])
			var reply: Dictionary = tell(h, step)
			check(bool(reply["ok"]), "%s: %s" % [label, step])
			h = again(h, "%s after %s" % [label, step])
		check(bool(call_of(h)["works"]), label + ": it works")
		equal([ZebSame.way(h._sim), hint_of(h)], [one[1], ""], label + ": built like that")
		var said: String = str(does(h, HangUpZebCommand.new("done"))["text"])
		check(not (Zeb.file()["ends"]["few"] as Array).any(func(line: String) -> bool: return said.contains(line)), label + ": nothing was done twice: " + said)
		var done: Dictionary = h._sim.firm.zeb.done[-1]
		equal([done["id"], done["billed"], done["amount"], done["parts"], done["told"]["way"]], [ZebSame.ID, one[2], one[3], one[4], one[1]], label + ": the bill")
		again(h, label + " when he has gone home")
	close_it()


func test_new_numbers_always_come_with_new_ones_to_lend() -> void:
	for router: String in ["mk_r", "mk_wash_r"]:
		var h: GameHost = wash()
		tell(h, ["new_numbers", router, "192.168.2.0"])
		var net: RouterNet = h._sim.dev(router).nets[0]
		equal([Ip.to_text(net.ip), net.dhcp_on, Ip.to_text(net.dhcp_first), Ip.to_text(net.dhcp_last)], ["192.168.2.1", true, "192.168.2.100", "192.168.2.150"], router + ": it lends from its new network")
		for host_id: String in (["mk_kent", "mk_pump"] if router == "mk_r" else ["mk_wash_card"]):
			check(net.holds(ZebCall.address(h._sim, ZebSame.ID, host_id)), host_id + " has a new address")
		check(ok_needs(h).has("wash_card") and ok_needs(h).has("pump"), router + ": both card machines work")
		equal(offers_of(h, "new_numbers", router), ["192.168.3.0"], router + ": the next one is free as well")
	# Whoever has turned it off does not get it back.
	var off: GameHost = wash()
	tell(off, ["stop_lending", "mk_wash_r", ""])
	tell(off, ["new_numbers", "mk_wash_r", "192.168.2.0"])
	check(not off._sim.dev("mk_wash_r").nets[0].dhcp_on, "it is still off")
	close_it()


func test_a_typed_address_stays_behind() -> void:
	var h: GameHost = wash()
	var reply: Dictionary = tell(h, WASH_NEW[0])
	check(str(reply["text"]).contains("192.168.1.100 typed in by hand"), "he sees it: " + str(reply["text"]))
	equal([ZebCall.address(h._sim, ZebSame.ID, "mk_till"), hint_of(h)], [Ip.parse("192.168.1.100"), "typed"], "the till has the old number")
	reply = tell(h, ["open_for", "mk_wash_r", "mk_till"])
	check(str(reply["text"]).contains("isnt in its network") and h._sim.dev("mk_wash_r").rules.is_empty(), "nothing can be opened to it, and he reads why off the page: " + str(reply["text"]))
	# With one network it is the number that somebody at the petrol station has been lent.
	h = wash()
	tell(h, ONE_BOX[0])
	equal([bool(call_of(h)["works"]), hint_of(h)], [false, "typed"], "two have the same one")
	check(str((call_of(h)["said"] as Array).map(func(one: Dictionary) -> String: return str(one["text"]))).contains("its address is 192.168.1.100"), "the pump stops, and he reads the number that the till has too")
	h = wash()
	tell(h, ["take_out", "mk_kent", ""])
	check(not str((call_of(h)["said"] as Array).map(func(one: Dictionary) -> String: return str(one["text"]))).contains("its address is"), "a cable that is out has nothing to do with a number")
	close_it()


## Found by a player: two networks, the port for the till, and the same answer five times: "its still on the old numbers". He never says the
## same thing twice while it is refused, and never what to do. The third time everything one has to know stands in one line.
func test_he_is_puzzled_and_never_says_it_twice() -> void:
	var h: GameHost = wash()
	tell(h, WASH_NEW[0])
	var said: Array = []
	for time: int in 3:
		var reply: Dictionary = tell(h, ["open_for", "mk_wash_r", "mk_till"])
		check(bool(reply["ok"]) and not str(reply["text"]).contains("{") and not said.has(str(reply["text"])), "time %d: %s" % [time + 1, reply["text"]])
		check(not str(reply["text"]).contains("by itself"), "what to do is left to the player")
		said.append(str(reply["text"]))
		h = again(h, "refused %d times" % (time + 1))
	for part: String in ["192.168.2.1,", "the till in the car wash 192.168.1.100", "the card machine in the car wash 192.168.2."]:
		check(str(said[-1]).contains(part), "he has written down everything in there: %s has %s" % [said[-1], part])
	equal(str(tell(h, ["open_for", "mk_wash_r", "mk_till"])["text"]), said[-1], "and after that he reads it out again")
	tell(h, ["address", "mk_till", "itself"])
	tell(h, ["open_for", "mk_wash_r", "mk_till"])
	equal([bool(call_of(h)["works"]), ZebSame.way(h._sim)], [true, "apart"], "two networks, and the till can be opened")
	# From the petrol station's own router there is nothing to send to a machine in the other house.
	h = wash()
	tell(h, WASH_NEW[0])
	var other: Dictionary = tell(h, ["open_for", "mk_r", "mk_till"])
	check(not str(other["text"]).contains("{"), str(other["text"]))
	close_it()


## Everybody has answered, and the player does not know that it is for them to begin.
func test_he_asks_where_to_look_when_kent_has_said_it_all() -> void:
	var h: GameHost = wash()
	var asks: Array = (ZebCall.about(h._sim)["customer_asks"] as Dictionary).keys()
	for what: String in asks:
		var said: String = str(does(h, AskZebCommand.new("customer", what, ""))["text"])
		equal(said.contains("what do i look at first"), what == asks[-1], "%s: %s" % [what, said])
	check(not str(does(h, AskZebCommand.new("customer", asks[0], ""))["text"]).contains("what do i look at first"), "once")
	h = wash()
	does(h, AskZebCommand.new("mk_till", "says", ""))
	for what: String in asks:
		check(not str(does(h, AskZebCommand.new("customer", what, ""))["text"]).contains("what do i look at first"), "whoever has begun knows how: " + what)
	close_it()


func test_jocke_writes_names_as_names() -> void:
	var h: GameHost = wash()
	tell(h, ["take_out", "mk_kent", ""])
	equal([hint_of(h), call_of(h)["hint"]["thing"]], ["stops", "Kent's computer"], "not the way Zeb writes")
	close_it()


func test_the_opening_is_forgotten() -> void:
	var h: GameHost = wash()
	tell(h, PETROL_NEW[0])
	equal([ok_needs(h), hint_of(h), ZebSame.way(h._sim)], [["pump", "kent_net", "wash_card"], "shut", ""], "only the till is missing")
	tell(h, PETROL_NEW[1])
	check(bool(call_of(h)["works"]), "and then it is not")
	check(str(tell(h, PETROL_NEW[1])["text"]).begins_with(said_of("open_for_there")), "once is enough")
	var reply: Dictionary = tell(h, ["address", "mk_till", "itself"])
	check(str(reply["text"]).contains("nobody has that address any more"), "the port leads to nobody: " + str(reply["text"]))
	equal([bool(call_of(h)["works"]), hint_of(h)], [false, "lost"], "so it has stopped")
	h = again(h, "with an old opening")
	tell(h, PETROL_NEW[1])
	equal([bool(call_of(h)["works"]), h._sim.dev("mk_wash_r").rules.size()], [true, 1], "the new one takes its place")
	close_it()


func test_the_opening_can_come_first() -> void:
	var h: GameHost = wash()
	var reply: Dictionary = tell(h, PETROL_NEW[1])
	check(bool(reply["ok"]) and not str(reply["text"]).contains("{"), str(reply["text"]))
	check(not bool(call_of(h)["works"]), "nobody gets to that door yet")
	tell(h, PETROL_NEW[0])
	check(bool(call_of(h)["works"]), "the order does not matter")
	close_it()


func test_no_ring_and_the_router_can_come_back() -> void:
	var h: GameHost = wash()
	var sim: NetworkSim = h._sim
	tell(h, ONE_BOX[0])
	equal(sim.peer_of("mk_yard/w1"), "mk_s8/1", "the cable from the yard is in the switch")
	check(ZebCall.makes_a_ring(sim, "mk_s8/5", "mk_r/lan1"), "the houses are joined already")
	var cables: int = sim._cables.size()
	check(not ZebHands._cables(sim, {"cut": ["mk_yard/w1"], "join": [["mk_yard/w1", "mk_s8/6"], ["mk_s8/5", "mk_r/lan1"]]}), "one more way between them is a ring")
	equal([sim._cables.size(), sim.peer_of("mk_yard/w1")], [cables, "mk_s8/1"], "everything is as it was")
	tell(h, ["take_back", "mk_s8", ""])
	equal(["wan", "lan1", "lan2"].map(func(port: String) -> String: return sim.peer_of("mk_wash_r/" + port)), ["mk_yard/w1", "mk_till/eth0", "mk_wash_card/eth0"], "every cable is in the hole it came from")
	equal([sim.is_present("mk_s8"), (sim.firm.zeb.call["bought"] as Array).size()], [false, 0], "and nobody pays for the switch")
	solve(h, PETROL_NEW)
	equal(ZebSame.way(sim), "apart", "the other way is still there")
	close_it()


func test_he_has_an_idea_when_he_has_read_it_all() -> void:
	var h: GameHost = wash()
	var idea: String = str(Zeb.info(ZebSame.ID)["proposal"])
	var before: int = h._sim.firm.clock
	var reply: Dictionary = does(h, AskZebCommand.new("mk_wash_r", "address", ""))
	check(str(reply["text"]).contains(str(ZebCall._words("answers", "same_on_wan"))) and not str(reply["text"]).contains(idea), "one router says that something is wrong")
	var near: int = h._sim.firm.clock - before
	equal(call_of(h)["proposal"], {}, "and nothing more")
	equal(int(call_of(h)["hint"]["skip"]), 0, "Jocke does not say yet that both are the same")
	before = h._sim.firm.clock
	reply = does(h, AskZebCommand.new("mk_r", "address", ""))
	check(str(reply["text"]).contains("192.168.1.1 on both sides") and str(reply["text"]).contains(idea), "with both he sees it: " + str(reply["text"]))
	equal(h._sim.firm.clock - before, near + ZebSame.minutes("yard"), "he had to walk over the yard for that one")
	equal(int(call_of(h)["hint"]["skip"]), 1, "Jocke goes on from there")
	var its: Dictionary = call_of(h)["proposal"]
	equal([its["kind"], its["from"], its["to"]], ["new_numbers", "mk_r", "192.168.2.0"], "the house where nobody has typed anything")
	h = again(h, "with his idea")
	check(not str(does(h, AskZebCommand.new("mk_kent", "address", ""))["text"]).contains(idea), "he says it once")
	tell(h, [its["kind"], its["from"], its["to"]])
	equal(call_of(h)["proposal"], {}, "it has been done")
	check(ok_needs(h).has("wash_card"), "and it was a good one")
	close_it()


func test_kent_is_asked_at_the_petrol_station() -> void:
	var h: GameHost = wash()
	does(h, AskZebCommand.new("place", "around", ""))
	var before: int = h._sim.firm.clock
	var reply: Dictionary = does(h, AskZebCommand.new("mk_pump", "says", ""))
	check(str(reply["text"]).begins_with("kent says: "), str(reply["text"]))
	equal(h._sim.firm.clock - before, int(Zeb.value("minutes")["says"]) + ZebSame.minutes("kent"), "it takes longer")
	check(not str(does(h, AskZebCommand.new("mk_till", "says", ""))["text"]).begins_with("kent says"), "Zeb looks in the car wash himself")
	check(not (call_of(h)["can_ask"] as Array).any(func(one: Dictionary) -> bool: return str(one["what"]) == "reach" and [one["about"], one["to"]] in [["mk_kent", "mk_wash_r"], ["mk_till", "mk_kent"]]), "an answer from the same number in the other house says nothing")
	check(ZebSame.can_renumber(h._sim, "mk_r") and ZebSame.can_renumber(h._sim, "mk_wash_r") and not ZebSame.can_renumber(h._sim, "mk_till"), "both routers can be changed")
	check(ZebSame.can_open_for(h._sim, "mk_wash_r") and not ZebSame.can_open_for(h._sim, "mk_kent"), "a router can let somebody in")
	# Everything that can be asked can be answered.
	ask_all(h)
	check((call_of(h)["said"] as Array).all(func(one: Dictionary) -> bool: return str(one["text"]) != "" and not str(one["text"]).contains("{")), "in whole sentences")
	close_it()


func test_the_day_it_comes() -> void:
	var h: GameHost = rings()
	var firm: Firm = h._sim.firm
	equal(int(firm.zeb.call["told"]["asked"]) >= Zeb.day_named("2008-11-18"), true, "never before its date")
	firm.zeb.call = {}
	firm.day = Zeb.day_named("2008-11-10")
	equal(ZebSame.fitting_day(firm, firm.day), Zeb.day_named("2008-11-18"), "a Tuesday when nothing else is in the way")
	Care.forced = 1
	Care.forced_c2 = 1
	firm.care.began = Zeb.day_named("2008-10-27")
	firm.care.stage = Care.NIGHT
	firm.care.done[Care.NIGHT] = firm.day - 1  # so that only the Monday after it is left
	firm.zeb.ring_day = -1
	equal([ZebSame.fitting_day(firm, firm.day), firm.zeb.next_ring(firm.day, firm)], [-1, -1], "nobody knows while the clinic's night has not been")
	check(Zeb.waiting(firm).all(func(event: Dictionary) -> bool: return int(event["day"]) > firm.day), "and the calendar has no day before today")
	firm.zeb.ring_day = Zeb.day_named("2008-11-18")
	check(Zeb.waiting(firm).all(func(event: Dictionary) -> bool: return int(event["day"]) != firm.zeb.ring_day), "not one it can't keep either")
	firm.care.stage = Care.MONDAY
	firm.care.done[Care.MONDAY] = Zeb.day_named("2008-11-24")
	firm.day = Zeb.day_named("2008-11-24")
	equal([ZebSame.fitting_day(firm, firm.day), ZebSame.fitting_day(firm, firm.day + 1)], [Zeb.day_named("2008-11-24"), Zeb.day_named("2008-11-25")],
			"that Monday itself, when the clinic has been seen to, or the day after it")
	close_it()


## The day was set for the sewing machine shop, and that is shut now. The next one keeps its own date.
func test_the_day_of_one_that_was_shut() -> void:
	var h: GameHost = rings()
	var firm: Firm = h._sim.firm
	firm.zeb.call = {}
	firm.day = Zeb.day_named("2008-11-05")
	firm.zeb.ring_day = firm.day
	Zeb.new_day(h._sim)
	# The old day stands in the save. Every time it is asked about, the one that comes next says its own.
	equal([firm.zeb.call, Zeb.is_due(h._sim), Zeb.next_evening(firm)], [{}, false, Zeb.day_named("2008-11-18")], "he does not begin two weeks early")
	check(Zeb.waiting(firm).any(func(event: Dictionary) -> bool: return int(event["day"]) == Zeb.day_named("2008-11-18")), "and the calendar has the right day")
	firm.day = Zeb.day_named("2008-11-17")
	equal(Zeb.is_due(h._sim), false, "nor the day before")
	firm.day = Zeb.day_named("2008-11-18")
	equal(Zeb.is_due(h._sim), true, "but on that day")
	close_it()


func test_it_comes_after_the_sewing_machine_shop_too() -> void:
	var h: GameHost = wash(1)
	equal(h._sim.firm.zeb.done[-1]["id"], ZebAlone.ID, "that one is done")
	solve(h, ONE_BOX)
	does(h, HangUpZebCommand.new("done"))
	equal([h._sim.firm.zeb.next_id(), h._sim.firm.zeb.ring_day], ["", -1], "and there are no more")
	again(h, "after both")
	# It is opened afterwards, or shut while a save has it: neither breaks anything.
	open_it(1, 0)
	again(h, "with this one shut")
	h = wash()
	solve(h, PETROL_NEW)
	does(h, HangUpZebCommand.new("done"))
	open_it(1, 1)
	h = again(h, "with the shop open after this one")
	equal(h._sim.firm.zeb.next_id(), "", "the shop is passed over")
	close_it()


func test_nothing_of_it_while_it_is_shut() -> void:
	open_it(1, 0)
	check(not Zeb.order().has(ZebSame.ID) and Zeb.all_order().has(ZebSame.ID), "nobody meets it")
	close_it()
	var switches: Dictionary = OutWork.read_file(OutWork.PATH)
	equal([ZebSame.is_open(), ZebAway.is_open()], [bool(switches["open_zeb_d"]), bool(switches["open_zeb_e"])], "the switches decide")


func test_the_commands_of_the_day_he_is_away_are_known() -> void:
	for type: String in ["boy_answer", "boy_ask", "boy_city", "boy_tell", "boy_send", "boy_form"]:
		check(NetCommand.TYPES.has(type) and NightRules.LATER.has(type) and PlaceRules.AT_DESK.has(type) and PlaceRules.PLAYER_ONLY.has(type), type + " has its rules")
		var command: NetCommand = (load(str(NetCommand.TYPES[type])) as GDScript).new() as NetCommand
		equal(NetCommand.from_dict(command.to_dict()).type_name(), type, type + " can be sent")


func _drawn(h: GameHost) -> CallSheet:
	var sheet := CallSheet.new()
	sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sheet.size = Vector2(1920, 1080)
	sheet.show_call(call_of(h), Zeb.file()["you"], Zeb.info(ZebSame.ID), [], false)
	return sheet


## What the slip by this router offers of what is changed on its page.
func _on_slip(h: GameHost, router: String) -> Array:
	var sheet: CallSheet = _drawn(h)
	sheet._drop_everything()
	sheet._show_questions(router)
	var wish: Dictionary = CallSheet.words()["suggest"]
	var texts: String = "|".join(PackedStringArray(sheet.scrap.rows.map(func(row: CallRow) -> String: return row.text)))
	sheet.free()
	var parts: Dictionary = {"new_numbers": str(wish["new_numbers"]).get_slice("{", 0), "open_for": str(wish["open_for"]).get_slice("}", 1)}
	return parts.keys().filter(func(kind: String) -> bool: return texts.contains(str(parts[kind])))


## The answers are not on the slip before both routers have been read, and only the one in front of the till can let anybody in to it.
func test_the_slip_waits_for_both_addresses() -> void:
	var h: GameHost = wash()
	equal([_on_slip(h, "mk_r"), _on_slip(h, "mk_wash_r")], [[], []], "before anything is known")
	does(h, AskZebCommand.new("mk_wash_r", "address", ""))
	equal([_on_slip(h, "mk_r"), _on_slip(h, "mk_wash_r")], [[], []], "with one of them")
	does(h, AskZebCommand.new("mk_r", "address", ""))
	equal([_on_slip(h, "mk_r"), _on_slip(h, "mk_wash_r")], [["new_numbers"], ["new_numbers", "open_for"]], "with both")
	close_it()


## The cable under the yard goes from one paper to the other from the start, once, and also when somebody has asked about it.
func test_the_cable_under_the_yard_is_drawn() -> void:
	var h: GameHost = wash()
	for turn: int in 2:
		var sheet: CallSheet = _drawn(h)
		var keys: Array = sheet.paper.layout._last.map(func(mark: PencilMark) -> String: return mark.key)
		equal(keys.filter(func(key: String) -> bool: return key.begins_with("wall:") or key.begins_with("note:yard")), ["wall:mk_yard/p1|mk_yard/w1", "note:yard:mk_yard/p1|mk_yard/w1"], "one cable with its name")
		sheet.free()
		ask_all(h)
	close_it()


## The hand has drawn a spruce where the date goes on the second paper.
func test_the_date_is_not_written_on_a_doodle() -> void:
	var h: GameHost = wash()
	var sheet: CallSheet = _drawn(h)
	sheet.paper.doodle(1.0, true)
	check(sheet.paper._shows_doodle(), "it is there while he works")
	sheet.free()
	solve(h, PETROL_NEW)
	sheet = _drawn(h)
	sheet.paper.doodle(1.0, true)
	check(sheet.paper.layout.signed != "" and not sheet.paper._shows_doodle(), "and gone when the date stands there")
	sheet.free()
	close_it()
