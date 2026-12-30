extends "res://tests/case_office.gd"
## The evenings with the new office: what has happened is told, and what is said fits where the player is.


## On the internet, and the player is back in the garage.
func _home_from_the_office() -> GameHost:
	var h: GameHost = wired("bas")
	# What Micke and Tomas ask for is another evening's work.
	for who: String in ["micke", "tomas"]:
		h._sim.firm.customers.of(who)["want"] = ""
	_online(h)
	does(h, GoCommand.new("garage"))
	return h


func _written() -> GameHost:
	var h: GameHost = _home_from_the_office()
	end_day(h)
	does(h, NoteSeenCommand.new("read_eva_contract_month"))
	does(h, GoCommand.new("office"))
	does(h, SetSignCommand.new("Nät & servrar"))
	return h


func _says(h: GameHost, step_id: String, key: String) -> String:
	return SiteLines.step(h.get_state(), {}, step_id, key)


func test_the_window_comes_before_the_25th() -> void:
	var h: GameHost = _home_from_the_office()
	does(h, NoteSeenCommand.new("read_eva_contract_month"))
	equal(Guide.step(h.get_state()), "wait_window", "what is next is Gittan's mail and not the month")
	check(types(rest(h)).has("asked_gittan"), "and that is what comes")
	OutWork.forced = -1


## The day it is painted is an evening: Gittan is there, and says what the player wrote.
func test_the_painted_window_is_an_evening() -> void:
	var h: GameHost = _written()
	var painted: int = int(firm(h)["office"]["sign_day"])
	does(h, GoCommand.new("garage"))
	h._sim.firm.office.tried = "somewhere"
	var came: Dictionary = {}
	for i: int in 6:
		came = rest(h)
		if int(firm(h)["day"]) >= painted:
			break
	equal(int(firm(h)["day"]), painted, "going home stops there")
	check(types(came).has("sign_up"), "it is painted")
	var state: Dictionary = h.get_state()
	check(GuideSites._is_window_new(state), "and nobody has told about it")
	does(h, GoCommand.new("office"))
	check(SiteTalk.present(h.get_state()).has("gittan"), "she is there")
	equal(does(h, TalkCommand.new("gittan"))["topic"], "sign_up", "it is what she talks about")
	check(" ".join(PackedStringArray(PlaceTalk.lines(h.get_state(), "gittan", "sign_up"))).contains("Nät & servrar"), "with the player's own words")
	check(not GuideSites._is_window_new(h.get_state()), "and then it has been told")
	OutWork.forced = -1


## With the server out of the way: which step it is, in the garage and there.
func test_the_steps_of_the_window() -> void:
	var h: GameHost = _written()
	does(h, GoCommand.new("garage"))
	does(h, AddRuleCommand.new("router5", rule(443, str(device(h, "server")["ports"]["eth0"]["ip"]))))
	does(h, GoCommand.new("office"))
	equal(connects(h, "o_pc", str(firm(h)["office"]["wan"]), 443)["code"], "OK", "the server answers")
	equal(Guide.step(h.get_state()), "wait_sign", "at the office too it is the window that is waited for")
	check(not _says(h, "wait_sign", "where").contains("garage"), "there is a calendar there too: " + _says(h, "wait_sign", "where"))
	does(h, GoCommand.new("garage"))
	equal(Guide.step(h.get_state()), "wait_sign", "in the garage")
	check(not _says(h, "wait_sign", "where").contains("garage"), "nobody is sent to where they are: " + _says(h, "wait_sign", "where"))
	rest(h)
	equal(Guide.step(h.get_state()), "see_window", "go and look")
	check(_says(h, "see_window", "say").contains("Nät & servrar"), "Jocke says what it says")
	does(h, GoCommand.new("office"))
	equal(Guide.step(h.get_state()), "window_there", "Gittan is there")
	does(h, TalkCommand.new("gittan"))
	equal(Guide.step(h.get_state()), "wait_month", "and that was it: the calendar there says until when")
	does(h, GoCommand.new("garage"))
	equal(Guide.step(h.get_state()), "wait_month", "not sent there twice")
	OutWork.forced = -1


## In the garage nobody is told to go to the garage.
func test_what_is_waited_for_in_the_garage() -> void:
	var h: GameHost = _home_from_the_office()
	for id: String in ["wait_line", "wait_office_router", "wait_window", "wait_sign", "wait_month", "wait_meter", "quiet_garage"]:
		var line: String = _says(h, id, "where")
		check(line.contains("wall calendar") and not line.contains("garage"), id + ": " + line)
	OutWork.forced = -1


## A mail that has come is mentioned, first when there is nothing else, and never twice in one breath.
func test_a_mail_that_has_come() -> void:
	var h: GameHost = _home_from_the_office()
	var state: Dictionary = h.get_state()
	check(SiteLines.with_mail(state, "wait_month", "where", "Go home.", "Birgitta").begins_with("There is a mail from Birgitta"), "before going home")
	check(SiteLines.with_mail(state, "stage_month", "where", "Click the cash book.", "Birgitta").begins_with("Click the cash book. There is also a mail from Birgitta"), "after what the step is about")
	check(SiteLines.with_mail(state, "wait_month", "say", "That's all.", "Birgitta").contains("a mail from Birgitta"), "he says so")
	equal(SiteLines.with_mail(state, "sign", "say", _says(h, "sign", "say"), "Gittan"), _says(h, "sign", "say"), "he has said that she has written")
	equal(SiteLines.with_mail(state, "address_eva", "where", "Open it.", "Eva"), "Open it.", "the step is the mail")
	equal(SiteLines.with_mail(state, "wait_month", "where", "Go home.", ""), "Go home.", "no mail")
	does(h, GoCommand.new("office"))
	check(SiteLines.with_mail(h.get_state(), "quiet_office", "where", "Stay.", "Birgitta").begins_with("There is a mail from Birgitta"), "it can be read at our own desk too")
	does(h, GoCommand.new("clinic"))
	equal(SiteLines.with_mail(h.get_state(), "quiet_clinic", "where", "Stay.", "Birgitta"), "Stay.", "and not at the clinic")
	OutWork.forced = -1


## Changing the inside address can switch off the handing out of addresses, and the answer says so.
func test_the_router_says_when_dhcp_stops() -> void:
	var h: GameHost = wired("bas")
	does(h, SetDhcpCommand.new("o_router", true, "192.168.1.100", "192.168.1.150"))
	check(not does(h, SetRouterLanCommand.new("o_router", "192.168.1.2", "255.255.255.0")).has("dhcp_stopped"), "the range still fits")
	check(bool(does(h, SetRouterLanCommand.new("o_router", "10.18.0.1", "255.255.255.0")).get("dhcp_stopped", false)), "the range is in the old network")
	check(not does(h, SetRouterLanCommand.new("o_router", "10.19.0.1", "255.255.255.0")).has("dhcp_stopped"), "it was off already")
	OutWork.forced = -1


## Without the room, Eva's letter is no evening of its own. It is not gone either: it is read on the next one.
func test_the_letter_is_no_evening_of_its_own() -> void:
	var h: GameHost = offered()
	for who: String in ["micke", "tomas"]:
		h._sim.firm.customers.of(who)["want"] = ""
	does(h, GoCommand.new("office"))
	does(h, GoCommand.new("garage"))
	var from: int = int(firm(h)["day"])
	var said: int = int(firm(h)["rest"]["day"])
	var came: Dictionary = rest(h)
	equal(int(firm(h)["day"]), said, "the calendar keeps its word")
	check(said > from + 1 and types(came).has("contract_garage"), "the letter came on the way")
	check("\n".join(DayCard.lines(h.get_state(), came, {}, {})).contains("Eva") or "\n".join(DayCard.lines(h.get_state(), came, {}, {})).contains("letter"), "the card says so: " + "\n".join(DayCard.lines(h.get_state(), came, {}, {})))
	check(GuideSites.unread_letter(h.get_state()) != "", "and it is still to be read")
	if str(firm(h)["office"]["page"]) != "":
		check(Guide.step(h.get_state()).begins_with("stage_month"), "after the page")
		does(h, ReadPageCommand.new())
	equal(Guide.step(h.get_state()), "read_contract", "that evening")
	does(h, NoteSeenCommand.new("read_" + GuideSites.unread_letter(h.get_state())))
	check(not Guide.is_idle(Guide.step(h.get_state())), "with more than the letter in it: " + Guide.step(h.get_state()))
	OutWork.forced = -1


## The mail on the PC explains the paper on the window, so it stays on the card for whoever sits there.
func test_an_unread_mail_while_seated() -> void:
	var state: Dictionary = _written().get_state()
	var line: String = "Press Esc to stand up. Click the paper on the window."
	equal(SiteLines.with_mail(state, "sign_there", "where_seated", line, "Gittan"), "Click Mail to read the mail from Gittan. Then press Esc to stand up. Click the paper on the window.", "the mail first, then what there is to do")
	check(SiteLines.with_mail(state, "sign_there", "where", line, "Gittan").contains("also a mail from Gittan"), "and standing up it is said too")


## Mail is in sight on the screen, so nobody is told to click Mail.
func test_a_mail_when_mail_is_open() -> void:
	for pair: Array in [
			["Click Mail to read the mail from Eva.", "Click the mail from Eva in the list."],
			["Click Mail to read the mail from Eva. Then press Esc to stand up. Go out.", "Click the mail from Eva in the list. Then press Esc to stand up. Go out."],
			["Click Mail to read Agneta's mail. Then press Esc, click the garage door.", "Click Agneta's mail in the list. Then press Esc, click the garage door."],
			["Click Mail, and click the mail from Rolf in the list.", "Click the mail from Rolf in the list."],
			["There is a mail from Gittan. Click Mail to open it.", "There is a mail from Gittan. Click it in the list to open it."],
			["Click Mail and read the one from Micke, called SOLD.", "Read the one from Micke, called SOLD."],
			["There's a mail from Tomas you haven't read. Open Mail and click it.", "There's a mail from Tomas you haven't read. Click it in the list."],
			["Open Mail and click the new mail from Zeb to read it.", "Click the new mail from Zeb to read it."],
			["Press Esc to stand up. Click the paper on the window.", "Press Esc to stand up. Click the paper on the window."]]:
		equal(SiteLines.in_open_mail(str(pair[0])), str(pair[1]), str(pair[0]))


func test_the_card_can_be_read() -> void:
	var words: Array = ["Wednesday 25 June", "June is added up. The customers paid 3 245 kr for the month, and the bills were 1 230 kr.",
			"2 June.  They changed the electricity meter at the clinic at six in the morning. Birgitta writes that everything came back by itself."]
	check(DayCard.reading_time(words) >= 10.0, "three words a second: %s" % DayCard.reading_time(words))
	check(DayCard.reading_time(["Friday 30 May"]) < 3.0, "a date alone is quick")
