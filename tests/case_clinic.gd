extends "res://tests/case_site.gd"
## A save in the middle of the work for the dentist, for the tests to go on from.

## What is in the account and what is owed to Jocke when it begins, or [] for what there is.
var start_money: Array = []


func _open(open: bool = true) -> GameHost:
	OutWork.forced = 1 if open else 0
	var h: GameHost = after_chapter_1()
	if not start_money.is_empty():
		h._sim.firm.money = start_money[0]
		h._sim.firm.loan = start_money[1]
	return h


## On the first evening, at the clinic, with Birgitta's story told.
func called() -> GameHost:
	var h: GameHost = _open()
	rest(h)
	does(h, AnswerPhoneCommand.new("come"))
	does(h, GoCommand.new("clinic"))
	does(h, TalkCommand.new("birgitta"))
	return h


## Eva has asked for an offer.
func asked(contract: String = "", brings: Array = []) -> GameHost:
	var h: GameHost = called()
	does(h, TalkCommand.new("zeb"))
	does(h, SetDhcpCommand.new("k_air", false))
	does(h, ShowWorkCommand.new("mended"))
	while SiteTalk.topic(h.get_state(), "zeb") == "evening_1/reaches_xray":
		does(h, TalkCommand.new("zeb"))
	does(h, GoCommand.new("garage"))
	rest(h)
	if contract != "":
		does(h, SendOfferCommand.new(contract, brings))
		while int(firm(h)["clinic"]["visit_day"]) > int(firm(h)["day"]):
			rest(h)
		does(h, GoCommand.new("clinic"))
	return h


func _by_the_antenna(h: GameHost) -> void:
	# Way P: the wireless box first, the clinic's router behind it.
	unplug(h, "k_fibre/lan")
	unplug(h, "k_air/lan1")
	unplug(h, "k_panel/c4")
	for pair: Array in [["k_fibre/lan", "k_panel/c4"], ["k_air/lan2", "k_panel/r5"], ["k_panel/c5", "k_router/wan"]]:
		does(h, ConnectCableCommand.new(pair[0], pair[1]))
	does(h, SetInternetCommand.new("k_air", "fixed", "203.0.113.71", "255.255.255.0", "203.0.113.1"))
	does(h, SetDhcpCommand.new("k_air", true, "192.168.0.100", "192.168.0.150"))
	does(h, SetInternetCommand.new("k_router", "auto"))


func _apart(contract: String = "month", saved: bool = true, brings: Array = []) -> GameHost:
	var h: GameHost = asked(contract, brings)
	does(h, AskPauseCommand.new(true))
	_by_the_antenna(h)
	if saved:
		does(h, SaveSettingsCommand.new("k_air"))
	does(h, ShowWorkCommand.new("apart"))
	does(h, GoCommand.new("garage"))
	return h


## Tomas has written that he moves his work, and it is done.
func _tomas_moved(h: GameHost) -> void:
	while int(firm(h)["day"]) < 108:
		end_day(h)
	for found: Dictionary in device(h, "router5")["rules"]:
		if str(found["to_ip"]) == str(HOME["tomas"]):
			var mine: Dictionary = found.duplicate(true)
			mine["from"] = str(person(h, "tomas")["only_from"])
			does(h, ChangeRuleCommand.new("router5", int(found["id"]), mine))
	does(h, AskCustomerCommand.new("tomas"))
