extends "res://tests/case_firm.gd"
## The call to Birgit, the numbers Jocke gives for the player's own network, the mails that
## want to be noticed, and the first invoice that is paid.


func _data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


func _lines(h: GameHost) -> FriendLines:
	return FriendLines.new(h.get_state(), _data("friend"), _data("isp"), _data("letters"))


func _unread(h: GameHost) -> Array:
	return FirmMail.inbox(h.get_state(), _data("papers"), _data("letters"), {}, "OK").filter(
			func(mail: Dictionary) -> bool: return bool(mail["unread"])).map(func(mail: Dictionary) -> String: return str(mail["id"]))


func test_only_yes_buys_and_the_price_is_in_it() -> void:
	var call: Dictionary = _data("advert")["words"]["call"]
	var yes: Array = (call["say"] as Array).filter(func(line: Dictionary) -> bool: return str(line["id"]) == "yes")
	equal(yes.size(), 1, "one way to say yes")
	check(str(yes[0]["you"]).contains("{price}"), "with the price in the line")
	for word: String in ["private sale", "does not go back"]:
		check(not JSON.stringify([_data("advert"), _data("shop")]).to_lower().contains(word), "a firm sells it: " + word)


func test_his_answer_is_new_until_it_is_read() -> void:
	var h: GameHost = host()
	online(h)
	equal(_unread(h), [], "no Mail on the PC before a name has answered")
	ping(h, "pc1", "stadsnat.example")
	equal(_unread(h), ["any_news"], "his question")
	does(h, NoteSeenCommand.new("mail_reply_%d" % int(firm(h)["day"])))
	equal(_unread(h), ["micke_answer"], "his answer, and not what has been answered")
	does(h, NoteSeenCommand.new("mail_micke_answer"))
	equal(_unread(h), [], "read")


func test_the_numbers_follow_the_players_own_network() -> void:
	var h: GameHost = host()
	online(h)
	var usual: Dictionary = _lines(h).house_values()
	equal([usual["server_try"], usual["machine_try"], usual["lend_from"], usual["lend_to"], usual["house_gateway"]],
			["192.168.1.5", "192.168.1.30", "192.168.1.100", "192.168.1.150", "192.168.1.1"], "the usual ones")
	does(h, SetRouterLanCommand.new("router5", "10.0.7.1", "255.255.255.0"))
	pc(h, "pc1", "10.0.7.120", "255.255.255.0", "10.0.7.1")
	var own: Dictionary = _lines(h).house_values()
	equal([own["server_try"], own["machine_try"], own["lend_from"], own["lend_to"], own["house_gateway"]],
			["10.0.7.5", "10.0.7.30", "10.0.7.160", "10.0.7.210", "10.0.7.1"], "beside the player, clear of what is typed in")
	check(_lines(h).step("server_address", "ask").contains("10.0.7.5"), "and he says them")
	pc(h, "pc1", "10.0.7.2", "255.255.255.240", "10.0.7.1")
	var small: Dictionary = _lines(h).house_values()
	for key: String in ["server_try", "machine_try", "lend_from", "lend_to"]:
		check(Ip.same_network(Ip.parse(str(small[key])), Ip.parse("10.0.7.1"), Ip.parse("255.255.255.240")), "%s fits in a small network: %s" % [key, small[key]])


## The evening Micke has paid, with the early steps done so that the guide follows the firm.
func _paid() -> GameHost:
	var saved: Dictionary = at("micke").to_save()
	saved["jobs"] = [true, true, true]
	saved["firm"]["online"] = [true, true, true, true]
	(saved["firm"]["seen"] as Array).append("mail_reply_15")
	var h: GameHost = host()
	check(h.load_save(saved), "loads")
	return h


func test_the_first_payment_is_stamped_by_hand() -> void:
	var h: GameHost = _paid()
	equal(Guide.step(h.get_state()), "first_done", "he has paid")
	check(Guide.waits_for_stamp(h.get_state()), "and the copy waits")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "invoice_copy"}, "on the wall")
	check(_lines(h).step("first_done", "where").contains("Stamp it"), "the card says so")
	check(_unread(h).has("micke_paid"), "he has written about it")
	does(h, NoteSeenCommand.new(Guide.STAMPED))
	check(not Guide.waits_for_stamp(h.get_state()), "once")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "calendar"}, "then home")
	check(_lines(h).step("first_done", "where").contains("calendar"), "and the card too")


func test_the_first_money_has_an_evening_of_its_own() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	doors(h)
	tries(h)
	does(h, SetFirmNameCommand.new("Garaget"))
	var saved: Dictionary = h.to_save()
	saved["jobs"] = [true, true, true]
	saved["firm"]["online"] = [true, true, true, true]
	(saved["firm"]["seen"] as Array).append("mail_reply_15")
	check(h.load_save(saved), "loads")
	does(h, SendInvoiceCommand.new())
	equal(Guide.step(h.get_state()), "wait_payment", "posted")
	var due: int = int(firm(h)["invoices"][0]["due_day"])
	equal(firm(h)["rest"]["day"], due, "the calendar leads there")
	var reply: Dictionary = rest(h)
	equal([reply["day"], types(reply)], [due, ["paid"]], "the evening the money comes, and nobody else that evening")


func test_who_goes_home_without_stamping_is_not_held_up() -> void:
	var h: GameHost = _paid()
	rest(h)
	equal(Guide.step(h.get_state()), "gittan_read", "the next customer")
	check(not Guide.waits_for_stamp(h.get_state()), "and the copy counts as stamped")
	equal(_unread(h), ["gittan"], "only what is new")
