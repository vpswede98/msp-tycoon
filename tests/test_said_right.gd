extends "res://tests/case_firm.gd"
## What is said is about the customer it is for, and about what has really happened.


func _data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


func _state(h: GameHost) -> Dictionary:
	var state: Dictionary = h.get_state().duplicate(true)
	state["jobs"] = [true, true, true]
	state["firm"]["online"] = [true, true, true, true]
	if Guide.reply_day(state) < 0:
		state["firm"]["seen"]["mail_reply_1"] = true
	return state


func _lines(h: GameHost) -> FriendLines:
	return FriendLines.new(_state(h), _data("friend"), _data("isp"), _data("letters"))


func _zeb() -> GameHost:
	var h: GameHost = at("gittan")
	until_asked(h, "zeb")
	machine_for(h, "zeb")
	return h


func test_a_rule_for_every_port_is_about_its_owner() -> void:
	var h: GameHost = _zeb()
	equal(_lines(h).wide_open(), "", "nothing is open yet")
	var id: int = allow(h, 0, HOME["zeb"], {"proto": "udp"})
	var said: String = _lines(h).wide_open()
	check(said.contains("Zeb's machine") and said.contains("his game") and said.contains("UDP 28500"), said)
	check(not said.contains("page") and not said.contains("22"), "nothing of Micke's in it: " + said)
	check(said.contains("Press Edit at rule") and not said.contains("Remove"), "he is not shut out by it: " + said)
	check(not said.contains("{"), said)
	does(h, RemoveRuleCommand.new("router5", id))
	allow(h, 28500, HOME["zeb"], {"proto": "udp"})
	allow(h, 0, HOME["zeb"], {"proto": "tcp"})
	check(_lines(h).wide_open().contains("Press Remove at rule"), "with his own rule there it can go: " + _lines(h).wide_open())


func test_a_rule_for_tcp_is_not_said_to_take_it_first() -> void:
	var h: GameHost = _zeb()
	allow(h, 28500, HOME["zeb"], {"proto": "tcp"})
	var said: String = _lines(h).hint_of("zeb", "door_change")
	check(said.contains("choose UDP") and not said.contains("first rule that fits") and not said.contains("{"), said)


func test_his_port_is_in_his_mail() -> void:
	var h: GameHost = _zeb()
	does(h, AnswerCustomerCommand.new("zeb"))
	var state: Dictionary = _state(h)
	state["firm"]["seen"]["mail_zeb"] = true
	state["firm"]["seen"].erase("mail_zeb_answered")
	equal([Guide.step(state), Guide.unread_first(state, "zeb_work")], ["zeb_work", "zeb_answered"], "the mail is read first")
	state["firm"]["seen"]["mail_zeb_answered"] = true
	equal(Guide.unread_first(state, "zeb_work"), "", "and then the work goes on")
	check(not str(_data("friend")["online"]["zeb_work"]["say"]).contains("28500"), "the port is not given away at the start")
	var lines := FriendLines.new(state, _data("friend"), _data("isp"), _data("letters"))
	check(lines.explained("zeb_work", "door").contains("28500"), "it is said when the rule is made")
	equal(lines.explained("zeb_work", "machine"), "", "and not before")


func test_a_short_month_is_said() -> void:
	var h: GameHost = _zeb()
	var state: Dictionary = _state(h)
	var day: int = int(state["firm"]["day"])
	var events: Array = [{"type": "month_closed", "day": day}, {"type": "paid", "customer": "zeb", "day": day, "amount": 149}]
	var reply: Dictionary = {"ok": true, "days": 1, "events": events}
	for sums: Array in [[495, 682, true], [700, 682, false]]:
		state["firm"]["months"] = [{"day": day, "month": "February", "in": sums[0], "out": sums[1], "lines": []}]
		var card: String = "\n".join(DayCard.lines(state, reply, _data("days"), _data("letters")))
		check(card.contains("February is added up") and not card.contains("{"), card)
		equal(card.contains("187") and card.contains(" short."), sums[2], card)
		var lines := FriendLines.new(state, _data("friend"), _data("isp"), _data("letters"))
		var said: String = lines.after_days(reply, true)
		equal(said.contains("187"), sums[2], said)
		check(said.begins_with("Zeb has paid.") and not said.contains("{"), said)
		check(not lines.after_days(reply, false).contains("Zeb"), "only the first time he pays")


func test_what_has_not_been_seen_is_not_said() -> void:
	check(not str(_data("server")["words"]["lost_moved"] if _data("server").has("words") else _data("server")).contains("has changed to"), "a page that is gone does not know the new address")
	check(not JSON.stringify(_data("friend")).contains("own screen"), "the server has a little screen at the front")
	equal(str(_data("letters")["words"]["elsewhere"]), "{title}.", "she who came to the wrong machine did get in")
