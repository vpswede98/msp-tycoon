extends "res://tests/case_care_c3.gd"
## What the card, the messages, the mail list and the tags in the room say about one and the same thing. Two people who only saw the pictures
## found each of these saying two things at once.


func _letters() -> Dictionary:
	return OutWork.read_file("res://data/letters.json")


## Every mail there is, with none of them opened.
func _all_closed(h: GameHost) -> Array[Dictionary]:
	var state: Dictionary = h.get_state().duplicate(true)
	for key: String in (state["firm"]["seen"] as Dictionary).keys():
		if key.begins_with("mail_"):
			(state["firm"]["seen"] as Dictionary).erase(key)
	return FirmMail.mails(state, _letters(), {}) + SiteMail.mails(state)


## Whoever answers has read it, however it was done. A letter without an answer is still new, so that nothing else has gone quiet.
func test_an_answered_mail_is_not_unread() -> void:
	var met: Dictionary = {}
	for evening: Variant in [1, 5, "lamp"]:
		for mail: Dictionary in _all_closed(at(evening)):
			var is_answered: bool = mail.has("sent") or bool(mail.get("answered", false))
			met[is_answered] = int(met.get(is_answered, 0)) + 1
			equal(bool(mail["unread"]), not is_answered, "%s on evening %s" % [mail["id"], evening])
	check(int(met.get(true, 0)) > 5 and int(met.get(false, 0)) > 5, "there are some of both: %s" % met)


## The question Eva has under her letter is answered from the page beside it, and the letter itself may never have been opened.
func test_a_customer_who_was_told_is_not_unread() -> void:
	var h: GameHost = at(1)
	var told: Array = FirmMail.mails(h.get_state(), _letters(), {}).filter(func(mail: Dictionary) -> bool: return bool(mail.get("answered", false)))
	check(told.size() >= 2, "Micke and Gittan have had their answers")
	for mail: Dictionary in told:
		check(not (mail.has("actions")), "%s has no button any more" % mail["id"])


## Somebody who hung up can be called back at once, and that is what the card says. So does the message.
func test_a_missed_call_says_one_thing() -> void:
	for path: String in ["care_talk", "care_talk_c3", "zeb_sheet"]:
		var text: String = FileAccess.get_file_as_string("res://data/%s.json" % path)
		check(not text.contains("try again in a moment"), path + ": nobody is said to call again by themselves")
	var words: Dictionary = OutWork.read_file("res://data/zeb_sheet.json")
	for key: String in ["mum_quiet", "frid_quiet", "not_answered", "customer_quiet"]:
		check(_text_of(words, key).contains("Click the phone to call"), "%s: %s" % [key, _text_of(words, key)])


func _text_of(value: Variant, key: String) -> String:
	if value is Dictionary:
		if (value as Dictionary).has(key):
			return str(value[key])
		for inner: Variant in (value as Dictionary).values():
			var found: String = _text_of(inner, key)
			if found != "":
				return found
	return ""


## Two invoices wait: both are named, with what they come to. With one of them left the words are the ones it always had.
func test_the_card_names_every_invoice() -> void:
	var h: GameHost = at(5)
	var state: Dictionary = h.get_state()
	var both: Array = [{"kind": "copy", "amount": 1900, "day": 1}, {"kind": "alone", "amount": 3200, "day": 1}]
	for step_id: String in GuideCare.BILLS:
		state["firm"]["care"]["due"] = both
		var words: Dictionary = GuideCare.texts(state, step_id)
		for key: String in ["say", "ask", "where"]:
			check(str(words[key]).contains(SchoolWork.kr(1900)) and str(words[key]).contains(SchoolWork.kr(3200)), "%s, %s: %s" % [step_id, key, words[key]])
		for key: String in GuideCare.PARTS:
			check(not str(words[key]).contains("{") and str(words[key]) != "", "%s, %s is filled in: %s" % [step_id, key, words[key]])
		check(not (words["hints"] as Array).is_empty() and str(words["task"]).contains("two"), str(words["task"]))
		state["firm"]["care"]["due"] = [{"kind": {"xray_bill": "visit", "copy_bill": "copy", "alone_bill": "alone", "monday_bill": "night"}[step_id], "amount": 1900, "day": 1}]
		check(not str(GuideCare.texts(state, step_id)["task"]).contains("two"), "%s: one is one" % step_id)
	state["firm"]["care"]["due"] = both + [{"kind": "visit", "amount": 800, "day": 1}, {"kind": "night", "amount": 7425, "day": 1}]
	check(str(GuideCare.texts(state, "copy_bill")["where"]).contains("There are four for Eva"), "and four are four")


## It has been our office since the firm moved in. Only what is said while it is being got and wired calls it new.
func test_the_office_is_ours() -> void:
	for path: String in ["device_names", "sites", "command_errors", "days", "jobs"]:
		check(not FileAccess.get_file_as_string("res://data/%s.json" % path).contains("new office"), "data/%s.json" % path)
	var h: GameHost = at("lamp")
	equal(str(h.get_state()["devices"]["o_fibre"]["name"]), "Fibre box at our office", "the box on its wall, in a game that was saved when it was called something else")
	equal(DeviceNames.in_text("Fibre box at our office"), "the fibre box at our office", "in a sentence")


## What came today is on the card of that evening. The new server never goes to the bench: it has a step of its own, and when an invoice is what is
## waiting the card still says where it stands and where it goes.
func test_what_came_today() -> void:
	var h: GameHost = at("lamp")
	finish_lamp(h)
	go(h, "garage")
	var id: int = int(does(h, OrderItemCommand.new("g240"))["order_id"])
	for _day: int in 6:
		if str(h._sim.firm.order_info(id)["state"]) == "arrived":
			break
		end_day(h)
	var state: Dictionary = h.get_state().duplicate(true)
	equal([(state["firm"]["care"]["due"] as Array).size(), Guide.step(state)], [2, "box_here"], "two invoices wait, and it has come")
	var lines := FriendLines.new(state, OutWork.read_file("res://data/friend.json"), OutWork.read_file("res://data/isp.json"), _letters())
	for part: String in ["task", "where", "carried_where", "unread_where", "say", "ask"]:
		var text: String = lines.step("box_here", part).replace("{mail_from}", "Eva")  # who has written is filled in where the mail is known
		check(text != "" and not text.contains("bench") and not text.contains("unpack") and not text.contains("{") and not text.contains("The box"), "%s: %s" % [part, text])
	check(lines.step("box_here", "where").contains("yellow tag on the floor"), "and where it goes")
	state["firm"]["care"]["due"] = []
	equal(Guide.step(state), "lamp_server", "with nothing else waiting it is the step itself")
	equal(Guide.targets(state), {"kind": "thing", "thing": "box"}, "and what is marked")
