extends "res://tests/case_office.gd"
## Zeb comes to a firm that never took the room at Gittan's as well, so there is no sawmill and no storm to wait for.


func test_he_writes_to_a_firm_without_an_office() -> void:
	var h: GameHost = offered()
	Zeb.forced = 1
	var from: int = h._sim.firm.day
	for turn: int in 40:
		# Micke wants more room for his site. That is his own story, and he is not cut off by it.
		h._sim.firm.customers.of(Customers.MICKE)["want"] = ""
		if h._sim.firm.zeb.is_on():
			break
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	check(h._sim.firm.zeb.is_on(), "he has written")
	check(h._sim.firm.day - from <= 21, "within three weeks: %d days" % (h._sim.firm.day - from))
	equal(Guide.step(h.get_state()), "read_contract", "Eva's letter was there before him")
	does(h, NoteSeenCommand.new("read_eva_contract_month"))
	equal(Guide.step(h.get_state()), "zeb_asks", "and Jocke says so")
	does(h, SettleZebCommand.new("both"))
	for turn: int in 10:
		if str(h._sim.firm.zeb.call.get("state", "")) == Zeb.WANTS:
			# The first customer calls the garage, office or not, and he is sent there.
			does(h, HearCustomerCommand.new())
			does(h, SendZebCommand.new())
		if h._sim.firm.zeb.is_ringing(h._sim.firm):
			break
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	does(h, AnswerZebCommand.new())
	equal(Guide.step(h.get_state()), "zeb_on_phone", "he is on the phone in the garage")
	Zeb.forced = -1
