extends "res://tests/case_sawmill.gd"
## The storm over the sawmill: what it breaks and what it leaves alone, the phone, every way to put it right,
## who pays for it, and what happens when nobody does anything.


func _init() -> void:
	papers_too = false


## The player answers and drives out, and Rolf has said what he knows.
func out_there(h: GameHost) -> void:
	pick_up(h)
	equal(mill(h)["storm"], "called", "he waits")
	step(h, "go_mill_storm")
	does(h, GoCommand.new("mill"))
	step(h, "storm_first")
	does(h, TalkCommand.new("rolf"))
	step(h, "storm_look")
	equal(SiteTalk.says(h.get_state(), "rolf"), [], "nothing to say before it is found")
	for id: String in mill(h)["dead"]:
		equal(does(h, LookCommand.new(id)).get("dead"), true, id + " is dead")


## Shown, billed and paid. Returns the bill, or -1.
func to_the_end(h: GameHost, label: String) -> int:
	equal(mill(h)["mended"], true, label + ": it works")
	if not (mill(h)["looked"] as Array).has("list_stays"):
		see_it_stay(h)
	step(h, "storm_show", label)
	var before: int = int(firm(h)["clock"])
	var reply: Dictionary = does(h, ShowWorkCommand.new("mill"))
	equal([reply["topic"], reply["waited"], int(firm(h)["clock"]) - before >= 15], ["mill/storm_mended", 20, true], label + ": a quarter of an hour, and the way there and back")
	equal(mill(h)["sent_on"], int(firm(h)["day"]), label + ": he gives our number to somebody")
	check(not MillWork.is_settled(h._sim.firm), label + ": not the same evening")
	step(h, "home_storm", label)
	does(h, GoCommand.new("garage"))
	var amount: int = -1
	if str(mill(h)["storm"]) == "mended":
		step(h, "storm_invoice", label)
		amount = int(does(h, InvoiceMillCommand.new())["amount"])
		refused(h.submit(InvoiceMillCommand.new()), "ALREADY_SENT", label)
		invoices_add_up(h, label)
		step(h, "wait_mill_paid", label)
		rest(h)
		check(MillWork.is_settled(h._sim.firm), label + ": the school does not wait for the money")
		var days: int = 0
		while str(mill(h)["storm"]) != "over" and days < 14:
			rest(h)
			days += 1
		check((firm(h)["book"] as Array).any(func(line: Dictionary) -> bool: return int(line["amount"]) == amount and str(line["text"]).contains("lightning")), label + ": in the book")
	else:
		refused(h.submit(InvoiceMillCommand.new()), "ALREADY_SENT", label)
		rest(h)
	equal([mill(h)["storm"], mill(h)["mended"], MillWork.is_settled(h._sim.firm)], ["over", true, true], label + ": over")
	reloaded(h)
	return amount


func test_what_is_told_decides_who_pays() -> void:
	for told: Array in [["half", "worse_lightning"], ["half", "worse_box"], ["half", "worse_nothing"], []]:
		var h: GameHost = struck(half, told)
		equal([mill(h)["dead"], mill(h)["hit"], mill(h)["list"]], [["m_half"], true, "gone"], "the box on the post")
		check(MillTalk.opening(h.get_state()).has({"worse_lightning": "told_lightning", "worse_box": "told_box", "worse_nothing": "told_nothing", "": "told_nobody"}[told[1] if not told.is_empty() else ""]), "he remembers: %s" % [told])
		out_there(h)
		equal(SiteTalk.says(h.get_state(), "rolf"), ["storm_new", "storm_fibre"], "what can be done")
		does(h, TalkCommand.new("rolf", "storm_new"))
		step(h, "home_mill_order")
		fetch_again(h, "s8")
		step(h, "storm_swap")
		equal(does(h, SwapDeviceCommand.new(order_of(h, "s8")))["device_id"], "m_new", "a new one in the post")
		check(not h.get_state()["devices"]["m_half"]["present"], "the dead one is gone")
		equal(to_the_end(h, str(told)), 900 + 249 if told.has("worse_lightning") else 249, "the bill, %s" % [told])


func fetch_again(h: GameHost, item: String) -> void:
	does(h, GoCommand.new("garage"))
	step(h, "mill_order")
	does(h, OrderItemCommand.new(item, "mill"))
	step(h, "wait_mill_parts")
	check(int(firm(h)["rest"]["day"]) <= int(firm(h)["day"]) + 3, "nobody waits long")
	rest(h)
	step(h, "go_mill_parts")
	does(h, GoCommand.new("mill"))


func test_over_to_fibre_after_it() -> void:
	var h: GameHost = struck(half, ["half", "worse_lightning"])
	out_there(h)
	does(h, TalkCommand.new("rolf", "storm_fibre"))
	fetch_again(h, "fibre_set")
	step(h, "mill_fibre_box")
	put_up(h, "fibre_set")
	step(h, "mill_fibre_join")
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0"), "m_saw/eth0"))
	does(h, DisconnectCableCommand.new(cable_in(h, "m_office/5"), "m_office/5"))
	join(h, "m_fo/fibre", "m_fs/fibre")
	join(h, "m_office/6", "m_fo/lan")
	join(h, "m_fs/lan", "m_saw/eth0")
	equal([mill(h)["exposed"], MillStorm.in_the_way(h._sim)], [false, []], "nothing left for it to follow")
	equal(to_the_end(h, "fibre after it"), 900 + 3450, "the hours and the parts")


func test_nothing_happens_to_glass() -> void:
	var h: GameHost = struck(glass, ["fibre", "gain_lightning"])
	equal([mill(h)["dead"], mill(h)["hit"], mill(h)["mended"]], [[], false, true], "nothing is dead")
	equal(MillTalk.phone_says(h.get_state()), ["glass_yes", "glass_luck"], "two true answers")
	pick_up(h)
	equal([mill(h)["storm"], mill(h)["sent_on"]], ["over", int(firm(h)["day"])], "no visit, and our number is passed on")
	refused(h.submit(AnswerPhoneCommand.new()), "NOT_RINGING", "it has stopped")
	refused(h.submit(OrderItemCommand.new("fibre_set", "mill")), "NOT_WANTED", "nothing to buy", "item")
	check(not MillWork.is_settled(h._sim.firm), "not the same evening")
	rest(h)
	check(MillWork.is_settled(h._sim.firm), "the next day")


## The old cable was left in, at one end or the other.
func test_the_old_cable_left_in() -> void:
	var h: GameHost = struck(func(there: GameHost) -> void: glass(there, "office"), ["fibre", "gain_lightning"])
	equal([mill(h)["dead"], mill(h)["hit"], mill(h)["warned"]], [["m_office"], true, false], "what it was plugged into")
	check(MillTalk.opening(h.get_state()).has("no_internet") or MillTalk.opening(h.get_state()).has("neither"), "the office has no internet")
	out_there(h)
	step(h, "storm_pull")
	var none_dead: Dictionary = h.get_state().duplicate(true)
	none_dead["devices"]["m_office"]["dead"] = false
	equal(MillGuide._storm_at_mill(none_dead), "mill_pull_old", "with nothing dead there he does not name anything dead")
	does(h, YardPlugCommand.new("office", ""))
	step(h, "storm_swap")
	equal(does(h, SwapDeviceCommand.new(order_of(h, "s8_rolf")))["device_id"], "m_office", "his old switch, in the office")
	equal(cable_in(h, "m_office/6") >= 0, true, "the cables are where they were")
	equal(to_the_end(h, "left in"), -1, "nothing was bought")


## The end in the saw house is in the PC, where the fibre has to go, so it can only be left in while it is of no use.
func test_only_what_is_plugged_in_counts() -> void:
	var h: GameHost = shown_round()
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0"), "m_office/5"))
	equal([mill(h)["yard"]["office"], mill(h)["yard"]["saw"]], ["", "m_saw/eth0"], "one end")
	refused(h.submit(YardPlugCommand.new("office", "m_saw/eth0")), "UNKNOWN_PORT", "the other house", "port")
	refused(h.submit(YardPlugCommand.new("office", "m_office/2")), "PORT_IN_USE", "taken", "port")
	refused(h.submit(YardPlugCommand.new("shed", "")), "NOT_THERE", "no end there")
	h = reloaded(h)
	var reply: Dictionary = does(h, YardPlugCommand.new("office", "m_office/7"))
	check(int(reply.get("cable_id", -1)) >= 0, "both ends in is a cable")
	equal([mill(h)["list"], mill(h)["yard"]["office"], mill(h)["yard"]["saw"]], ["comes_and_goes", "", ""], "and it works as badly as before")
	refused(h.submit(YardPlugCommand.new("office", "")), "NOT_LOOSE", "a cable is pulled another way")
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0"), "m_saw/eth0"))
	does(h, CutCableCommand.new(-1))
	equal(mill(h)["yard"]["office"], "m_office/7", "the end that is in stays in")
	does(h, YardPlugCommand.new("office", ""))
	put_up(h, "s8_rolf")
	halves(h, "m_half/1", "m_half/2")
	works(h, "after all that")
	does(h, GoCommand.new("garage"))
	refused(h.submit(YardPlugCommand.new("office", "")), "NOT_THERE", "from the garage")


## A router half way, set so that it works, is broken the same way.
func test_a_router_in_the_post() -> void:
	var h: GameHost = struck(func(there: GameHost) -> void:
		fetch(there, "r5")
		put_up(there, "r5")
		cut(there)
		halves(there, "m_r5/lan1", "m_r5/lan2")
		does(there, SetRouterLanCommand.new("m_r5", "192.168.0.2", "255.255.255.0")), ["half", "worse_lightning"])
	equal(mill(h)["dead"], ["m_r5"], "the router")
	out_there(h)
	does(h, TalkCommand.new("rolf", "storm_new"))
	fetch_again(h, "r5")
	step(h, "storm_swap")
	does(h, SwapDeviceCommand.new(order_of(h, "r5")))
	step(h, "mill_no_internet")
	does(h, SetRouterLanCommand.new("m_r5", "192.168.0.2", "255.255.255.0"))
	equal(to_the_end(h, "a router"), 900 + 695, "the hours and the router")


## In another order than Jocke's, with parts sent back and the old one thrown away first.
func test_every_way_out_of_it() -> void:
	var base: Dictionary = {}
	var h: GameHost = struck(half, ["half", "worse_lightning"])
	out_there(h)
	base = h.to_save()
	# Thrown away first, and another one put up in the empty box.
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0")))
	does(h, DisconnectCableCommand.new(cable_in(h, "m_office/5")))
	var rolfs: int = order_of(h, "s8_rolf")
	equal(does(h, UnplaceDeviceCommand.new(rolfs)).get("broken"), true, "in the bin")
	refused(h.submit(PlaceDeviceCommand.new(rolfs)), "ALREADY_RETURNED", "and it stays there")
	step(h, "mill_loose")
	h = reloaded(h)
	does(h, GoCommand.new("garage"))
	refused(h.submit(ReturnItemCommand.new(rolfs)), "NO_RETURN", "nobody takes it back")
	does(h, OrderItemCommand.new("s8", "mill"))
	rest(h)
	does(h, GoCommand.new("mill"))
	put_up(h, "s8")
	step(h, "mill_join")
	halves(h, "m_new/3", "m_new/4")
	equal(to_the_end(h, "thrown away first"), 900 + 249, "the bill")
	# A new switch that is sent back, and fibre in the end.
	check(h.load_save(base), "loads")
	does(h, GoCommand.new("garage"))
	does(h, OrderItemCommand.new("s8", "mill"))
	rest(h)
	does(h, ReturnItemCommand.new(order_of(h, "s8")))
	step(h, "go_mill_again")
	does(h, OrderItemCommand.new("fibre_set", "mill"))
	rest(h)
	does(h, GoCommand.new("mill"))
	put_up(h, "fibre_set")
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0"), "m_saw/eth0"))
	join(h, "m_fo/fibre", "m_fs/fibre")
	join(h, "m_office/6", "m_fo/lan")
	join(h, "m_fs/lan", "m_saw/eth0")
	equal([mill(h)["exposed"], MillTalk._again(h.get_state())], [true, "again_old"], "one half is still plugged in")
	does(h, ShowWorkCommand.new("mill"))
	step(h, "mill_pull_old")
	does(h, DisconnectCableCommand.new(cable_in(h, "m_office/5"), "m_office/5"))
	step(h, "home_storm")
	does(h, GoCommand.new("garage"))
	equal(does(h, InvoiceMillCommand.new())["amount"], 900 + 3450, "only what is there")


## Nobody answers, nobody drives, and it is all still there.
func test_left_alone() -> void:
	var h: GameHost = struck(half)
	for evening: int in 3:
		step(h, "phone_rolf", "evening %d" % evening)
		check(int(firm(h)["rest"]["day"]) == int(firm(h)["day"]) + 1, "he rings again tomorrow")
		h = reloaded(h)
		check(types(rest(h)).has("rolf_phone"), "it rings again")
	pick_up(h)
	for evening: int in 3:
		equal(GuideSites.waiting_elsewhere(h.get_state()), "go_mill_storm", "he waits")
		check(not types(rest(h)).has("mill_off"), "and does not ring about the same thing twice")
	# Straight there without a word to him, and home again without showing him.
	does(h, GoCommand.new("mill"))
	does(h, TalkCommand.new("rolf"))
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0")))
	does(h, DisconnectCableCommand.new(cable_in(h, "m_office/5")))
	does(h, UnplaceDeviceCommand.new(order_of(h, "s8_rolf")))
	does(h, GoCommand.new("garage"))
	does(h, OrderItemCommand.new("s8", "mill"))
	rest(h)
	does(h, GoCommand.new("mill"))
	put_up(h, "s8")
	halves(h, "m_new/1", "m_new/2")
	does(h, GoCommand.new("garage"))
	check(types(rest(h)).has("asked_rolf"), "he writes")
	equal([mill(h)["storm"], mill(h)["sent_on"], MillWork.is_settled(h._sim.firm)], ["mended", int(firm(h)["day"]) - 1, true], "he saw it for himself")
	step(h, "storm_invoice")


## Out there before the phone is answered.
func test_there_before_he_is_answered() -> void:
	var h: GameHost = struck(half)
	does(h, GoCommand.new("mill"))
	step(h, "storm_first")
	does(h, TalkCommand.new("rolf"))
	step(h, "storm_look")
	does(h, GoCommand.new("garage"))
	refused(h.submit(AnswerPhoneCommand.new()), "NOT_RINGING", "he has seen them")
	step(h, "go_mill_again")


## A switch that was bought for the post is broken. Another one can be ordered, in the window as well as by the host.
func test_the_same_thing_bought_again() -> void:
	var h: GameHost = struck(func(there: GameHost) -> void:
		fetch(there, "s8")
		put_up(there, "s8")
		cut(there)
		halves(there, "m_new/1", "m_new/2"), ["half", "worse_lightning"])
	equal(mill(h)["dead"], ["m_new"], "the new one")
	out_there(h)
	step(h, "storm_swap")
	does(h, TalkCommand.new("rolf", "storm_new"))
	does(h, GoCommand.new("garage"))
	var old: int = order_of(h, "s8")
	var marked: Array = (firm(h)["orders"] as Array).filter(func(order: Dictionary) -> bool: return bool(order.get("dead", false)))
	equal(marked.map(func(order: Dictionary) -> int: return int(order["id"])), [old], "the window knows")
	refused(h.submit(ReturnItemCommand.new(old)), "NO_RETURN", "lightning has been in it")
	does(h, OrderItemCommand.new("s8", "mill"))
	h = reloaded(h)
	rest(h)
	does(h, GoCommand.new("mill"))
	equal(does(h, SwapDeviceCommand.new(order_of(h, "s8")))["device_id"], "m_new", "in the same place")
	equal(to_the_end(h, "bought again"), 900 + 249, "only the second one")


## What is dead does not answer, does not light and is told in plain words.
func test_dead_looks_dead() -> void:
	var h: GameHost = struck(half)
	out_there(h)
	var dead: Dictionary = device(h, "m_half")
	equal([dead["dead"], dead["powered"], dead["present"]], [true, false, true], "it stands there")
	for port: String in dead["ports"]:
		check(not bool(dead["ports"][port]["lit"]), port + " is dark")
	check(not bool(device(h, "m_office")["dead"]) and bool(device(h, "m_office")["powered"]), "and the others are not")
	var result: Dictionary = ping(h, "m_saw", "192.168.0.10")
	equal(result["code"], "NO_POWER", "a ping stops there")
	texts_filled(result, "the dead box")
	for key: String in ["title", "plain", "text", "check"]:
		check(not str(result.get(key, "")).contains("generator"), "no generator here: " + str(result.get(key, "")))


func test_saves_of_it() -> void:
	var h: GameHost = struck(half)
	var saved: Dictionary = h.to_save()
	var old: Dictionary = shown_round().to_save()
	for key: String in MillJob.ADDED:
		(old["firm"]["mill"] as Dictionary).erase(key)
	check(host().load_save(JSON.parse_string(JSON.stringify(old)) as Dictionary), "from before there was a storm")
	for change: Array in [["storm", "rain"], ["dead", [4]], ["dead", []], ["state", "seen"]]:
		var broken: Dictionary = saved.duplicate(true)
		broken["firm"]["mill"][change[0]] = change[1]
		check(not host().load_save(broken), "refused: %s" % [change])


## Somebody else is in trouble the day he pays: then it comes the first quiet evening after.
func test_it_waits_for_a_quiet_evening() -> void:
	var h: GameHost = shown_round()
	half(h)
	does(h, ShowWorkCommand.new("mill"))
	does(h, GoCommand.new("garage"))
	does(h, InvoiceMillCommand.new())
	h._sim.firm.office.page = "month"
	while str(mill(h)["state"]) != "paid":
		end_day(h, int(firm(h)["day"]) + 1)
	equal(mill(h)["storm"], "none", "not on top of it")
	check(int(firm(h)["rest"]["day"]) <= int(firm(h)["day"]) + 1, "and no evening is slept over")


## Every word that can be asked for is there.
func test_words() -> void:
	for topic: String in ["storm_first", "storm_list", "storm_internet", "storm_mended", "storm_bill_both", "storm_bill_part", "storm_bill_none", "storm_bill_part_glass", "storm_bill_none_glass"]:
		check(SiteTalk.at("rolf/mill/" + topic) is Array, topic)
	for id: String in ["storm_new", "storm_new_glass", "storm_new_pulled", "storm_fibre", "again_can", "again_no", "again_old", "again_who", "counted", "worth_trying", "too_long_new"]:
		check(SiteTalk.at("rolf/say/" + id) is Dictionary, id)
	for id: String in ["storm_saw", "storm_saw_office", "storm_come", "storm_come_unpaid", "glass_yes", "glass_left", "glass_luck"]:
		check(SiteTalk.at("phone_rolf/say/" + id) is Dictionary, id)
	var mails: Dictionary = OutWork.read_file("res://data/site_mails.json")["mails"]
	for id: String in ["rolf_lad", "rolf_paid_half", "rolf_paid_box", "rolf_paid_fibre", "rolf_paid_new", "rolf_storm_both", "rolf_storm_part", "rolf_storm_none"]:
		check(mails.has(id), id)


## The old plug was put in Rolf's own router. A new one comes with nothing set in it, and the guide says what is wrong.
func test_rolfs_own_router() -> void:
	var h: GameHost = struck(func(there: GameHost) -> void:
		glass(there)
		does(there, YardPlugCommand.new("office", "m_router/lan3")), ["fibre", "gain_length"])
	equal(mill(h)["dead"], ["m_router"], "the router")
	check(MillTalk.opening(h.get_state()).has("no_internet"), "only the internet is gone")
	out_there(h)
	does(h, YardPlugCommand.new("office", ""))
	step(h, "storm_mend_glass")
	equal(SiteTalk.says(h.get_state(), "rolf"), ["storm_new_pulled"], "there is fibre already")
	does(h, TalkCommand.new("rolf", "storm_new_pulled"))
	fetch_again(h, "r5")
	step(h, "storm_swap")
	equal(does(h, SwapDeviceCommand.new(order_of(h, "r5")))["device_id"], "m_router", "in its place")
	if not bool(mill(h)["mended"]):
		step(h, "mill_no_internet")
		does(h, SetInternetCommand.new("m_router", "auto"))
		does(h, SetRouterLanCommand.new("m_router", "192.168.0.1", "255.255.255.0"))
	equal(to_the_end(h, "his router"), 695, "the router, and not the hours")


## What he says fits what was said and what was put up, and not only the one or the other.
func test_what_he_says_fits() -> void:
	var h: GameHost = struck(func(there: GameHost) -> void:
		fetch(there, "s8")
		put_up(there, "s8")
		cut(there)
		halves(there, "m_new/1", "m_new/2"), ["fibre", "gain_lightning"])
	check(MillTalk.opening(h.get_state()).has("told_other"), "told about glass, and got something else")
	check(MillTalk.phone_says(h.get_state()).has("storm_saw"), "the list is gone")
	equal((mill(h)["mails"] as Array).map(func(mail: Dictionary) -> String: return str(mail["id"])), ["rolf_paid_box"], "it is not his old switch on the post")
	for mark: String in mill(h)["marks"]:
		check(str(Firm._read_json("res://data/shop.json")["items"].filter(func(item: Dictionary) -> bool: return str(item["id"]) == "drum")[0]["name"]).contains("200 m") and int(mill(h)["marks"][mark]) <= 200, "the number can be on the cable from the drum")


## The part Rolf was shown is taken down again and sent back before the bill. Another one can be bought, and the way leads there.
func test_the_part_sent_back_after_it_worked() -> void:
	for told: Array in [["half", "worse_lightning"], ["half"]]:
		var h: GameHost = struck(half, told)
		out_there(h)
		does(h, TalkCommand.new("rolf", "storm_new"))
		fetch_again(h, "s8")
		does(h, SwapDeviceCommand.new(order_of(h, "s8")))
		does(h, ShowWorkCommand.new("mill"))
		for port: String in ["m_new/1", "m_new/2"]:
			does(h, DisconnectCableCommand.new(cable_in(h, port)))
		does(h, UnplaceDeviceCommand.new(order_of(h, "s8")))
		step(h, "mill_box")
		does(h, GoCommand.new("garage"))
		does(h, ReturnItemCommand.new(order_of(h, "s8")))
		h = reloaded(h)
		step(h, "go_mill_broken")
		check((firm(h)["price_list"] as Array).has("fibre_set"), "it is on the list")
		does(h, OrderItemCommand.new("s8", "mill"))
		step(h, "wait_mill_parts")
		rest(h)
		step(h, "go_mill_broken")
		does(h, GoCommand.new("mill"))
		step(h, "mill_box")
		put_up(h, "s8")
		halves(h, "m_new/1", "m_new/2")
		equal(mill(h)["mended"], true, "it works again")
		does(h, GoCommand.new("garage"))
		refused(h.submit(OrderItemCommand.new("fibre_set", "mill")), "NOT_WANTED", "nothing is missing now", "item")
		step(h, "storm_invoice")
		equal(does(h, InvoiceMillCommand.new())["amount"], (900 if told.has("worse_lightning") else 0) + 249, "one switch")


## What Rolf has got a bill for is his. It is taken down again and stays unsold.
func test_what_is_billed_is_not_sent_back() -> void:
	var h: GameHost = shown_round()
	fetch(h, "s8")
	put_up(h, "s8")
	cut(h)
	halves(h, "m_new/1", "m_new/2")
	does(h, ShowWorkCommand.new("mill"))
	does(h, GoCommand.new("garage"))
	var bought: int = order_of(h, "s8")
	equal(does(h, InvoiceMillCommand.new())["amount"], 900 + 249, "the bill")
	equal(mill(h)["invoices"][0]["orders"], [bought], "what is on it")
	does(h, GoCommand.new("mill"))
	for port: String in ["m_new/1", "m_new/2"]:
		does(h, DisconnectCableCommand.new(cable_in(h, port)))
	does(h, UnplaceDeviceCommand.new(bought))
	put_up(h, "s8_rolf")
	halves(h, "m_half/1", "m_half/2")
	does(h, GoCommand.new("garage"))
	h = reloaded(h)
	var before: int = int(firm(h)["money"])
	refused(h.submit(ReturnItemCommand.new(bought)), "NO_RETURN", "he has a bill for it")
	equal(int(firm(h)["money"]), before, "no money")
	check((firm(h)["orders"] as Array).any(func(order: Dictionary) -> bool: return int(order["id"]) == bought and bool(order.get("billed", false))), "the window knows")
	# After the storm it goes up again, and he does not pay for it a second time.
	while str(mill(h)["storm"]) == "none":
		rest(h)
	out_there(h)
	does(h, TalkCommand.new("rolf", "storm_new"))
	step(h, "storm_swap")
	does(h, SwapDeviceCommand.new(bought))
	equal(to_the_end(h, "billed once"), -1, "nothing more to pay")


## A switch was bought and left in its box, and his old one used. After the storm it is there already.
func test_a_new_one_lies_there_already() -> void:
	for told: Array in [["half", "worse_lightning"], ["half"]]:
		var h: GameHost = struck(func(there: GameHost) -> void:
			fetch(there, "s8")
			half(there), told)
		equal(mill(h)["dead"], ["m_half"], "his old one")
		pick_up(h)
		step(h, "go_mill_storm")
		does(h, GoCommand.new("mill"))
		does(h, TalkCommand.new("rolf"))
		step(h, "storm_look")
		does(h, LookCommand.new("m_half"))
		does(h, TalkCommand.new("rolf", "storm_new"))
		step(h, "storm_swap")
		does(h, GoCommand.new("garage"))
		step(h, "go_mill_again")
		h = reloaded(h)
		does(h, GoCommand.new("mill"))
		does(h, SwapDeviceCommand.new(order_of(h, "s8")))
		equal(to_the_end(h, "bought earlier"), (900 if told.has("worse_lightning") else 0) + 249, "what was put up is paid for")


## Two dead ones, whatever led to it: the one that everything goes through is put right first.
func test_the_office_before_the_post() -> void:
	for box: Array in [["m_office", "s8_rolf"], ["m_router", "r5"]]:
		var h: GameHost = struck(func(there: GameHost) -> void: glass(there, "office"), ["fibre"])
		for id: String in ["m_half", "m_r5", "m_office", "m_router"]:
			h._sim.dev(id).present = true
			h._sim.dev(id).dead = true
		equal(MillStorm.place_for(h._sim, str(box[1])), box[0], "first of all")


## Something is pulled out after he was shown, and the player drives there and back again before the night. He sees it all the same.
func test_broken_and_been_there_again() -> void:
	for twice: bool in [true, false]:
		var h: GameHost = shown_round()
		half(h)
		does(h, ShowWorkCommand.new("mill"))
		does(h, GoCommand.new("garage"))
		does(h, InvoiceMillCommand.new())
		while int(firm(h)["day"]) < int(mill(h)["invoices"][0]["due_day"]) - 1:
			end_day(h, int(firm(h)["day"]) + 1)
		does(h, GoCommand.new("mill"))
		unplug(h, "m_half/2")
		if twice:
			does(h, GoCommand.new("garage"))
			does(h, GoCommand.new("mill"))
		does(h, GoCommand.new("garage"))
		h = reloaded(h)
		check(types(end_day(h, int(firm(h)["day"]) + 1)).has("mill_off"), "he rings, twice there: %s" % twice)
		equal([mill(h)["state"], mill(h)["storm"]], ["mended", "none"], "and he does not pay on the day")
		does(h, GoCommand.new("mill"))
		join(h, "m_half/2", "m_saw/eth0")
		does(h, GoCommand.new("garage"))
		end_day(h, int(firm(h)["day"]) + 1)
		equal(mill(h)["state"], "paid", "he does when it works")


## The new part is taken down before the bill, and Rolf's old one used. There is nothing to bill, and nobody waits for money.
func test_nothing_left_to_bill() -> void:
	var h: GameHost = struck(func(there: GameHost) -> void:
		fetch(there, "s8")
		put_up(there, "s8")
		cut(there)
		halves(there, "m_new/1", "m_new/2"), ["half"])
	out_there(h)
	does(h, TalkCommand.new("rolf", "storm_new"))
	does(h, GoCommand.new("garage"))
	does(h, OrderItemCommand.new("s8", "mill"))
	rest(h)
	does(h, GoCommand.new("mill"))
	does(h, SwapDeviceCommand.new(order_of(h, "s8")))
	does(h, ShowWorkCommand.new("mill"))
	equal(mill(h)["storm"], "mended", "there is a switch to pay for")
	for port: String in ["m_new/1", "m_new/2"]:
		does(h, DisconnectCableCommand.new(cable_in(h, port)))
	does(h, UnplaceDeviceCommand.new(order_of(h, "s8")))
	equal(mill(h)["storm"], "mended", "not while it does not work")
	put_up(h, "s8_rolf")
	halves(h, "m_half/1", "m_half/2")
	equal([mill(h)["mended"], mill(h)["storm"]], [true, "over"], "nothing to bill")
	does(h, GoCommand.new("garage"))
	does(h, ReturnItemCommand.new(order_of(h, "s8")))
	check(not Guide.step(h.get_state()) in ["wait_mill_paid", "storm_invoice"], "and nothing to wait for: " + Guide.step(h.get_state()))
