extends "res://tests/case_clinic.gd"
## Something at the clinic is left broken. They say so, once, the way leads back until it works, and nobody pays
## for a month without it.

const PULLED: Array[String] = ["k_fibre/lan", "k_switch/1", "k_rec/eth0"]

var _ends: Dictionary = {}


func _next_day(h: GameHost) -> Array:
	return end_day(h)["events"]


func _ids(h: GameHost, id: String) -> Array:
	return (firm(h)["clinic"]["mails"] as Array).filter(func(mail: Dictionary) -> bool: return str(mail["id"]) == id)


## To the clinic on the first evening it is open late.
func _drive(h: GameHost) -> void:
	while not bool(firm(h)["clinic"]["open_tonight"]):
		end_day(h)
	does(h, GoCommand.new("clinic"))


func _break(h: GameHost, ports: Array = PULLED) -> void:
	_drive(h)
	_ends = {}
	for port: String in ports:
		var other: String = h._sim.peer_of(port)
		if other != "":
			_ends[port] = other
			unplug(h, port)
	does(h, GoCommand.new("garage"))


func _put_back(h: GameHost) -> void:
	for port: String in _ends:
		does(h, ConnectCableCommand.new(port, _ends[port]))


## The chapter's work done and paid, to a day before or after the meter.
func _done(contract: String, before_meter: bool, saved: bool = true) -> GameHost:
	var h: GameHost = _apart(contract, saved)
	does(h, InvoiceClinicCommand.new("visit"))
	does(h, InvoiceClinicCommand.new("job"))
	while str(firm(h)["clinic"]["state"]) != "paid":
		end_day(h)
	does(h, ReplyMailCommand.new("eva_paid", "garage"))
	while not before_meter and int(firm(h)["day"]) <= int(firm(h)["clinic"]["meter_day"]):
		end_day(h)
	return h


func _income(h: GameHost, month: String) -> int:
	return (firm(h)["book"] as Array).filter(func(line: Dictionary) -> bool: return str(line["text"]) == "Kvarnbackens Tandvård, " + month).size()


# ---------------------------------------------------------------------------

func test_left_broken_in_every_way() -> void:
	for contract: String in ["month", "visit"]:
		for before_meter: bool in [true, false]:
			var where: String = "%s, %s the meter" % [contract, "before" if before_meter else "after"]
			var h: GameHost = _done(contract, before_meter)
			_break(h)
			equal(Guide.step(h.get_state()), "go_clinic_broken", where + ": back at once")
			var events: Array = _next_day(h)
			check(events.any(func(event: Dictionary) -> bool: return str(event["type"]) in ["clinic_off", "meter_same"]), where + ": she writes the next morning")
			reloaded(h)
			for days: int in 45:
				_next_day(h)
				var state: Dictionary = h.get_state()
				if bool(firm(h)["clinic"]["open_tonight"]) and str(firm(h)["office"]["page"]) == "":
					equal(Guide.step(state), "go_clinic_broken", "%s: it stays, %s" % [where, firm(h)["date"]["text"]])
			equal([_ids(h, "birgitta_off").size(), _ids(h, "birgitta_meter_same").size()], [1, 1 if before_meter else 0], where + ": nobody repeats it")
			equal(_ids(h, "birgitta_meter_ok").size(), 0 if before_meter else 1, where + ": she does not say that all is well")
			equal(_ids(h, "eva_not_paid").size(), 1 if contract == "month" else 0, where + ": Eva says it once")
			equal([_income(h, "May"), _income(h, "June")], [0, 0], where + ": and pays for neither month")
			equal(_ids(h, "eva_ask_again").size(), 0, where + ": and does not ask for more while it is off")
			for mail: Dictionary in SiteMail.mails(h.get_state()):
				check(not (str(mail["subject"]) + str(mail["lines"])).contains("{"), "nothing left to fill in: " + str(mail["id"]))
			reloaded(h)
			_drive(h)
			equal(Guide.step(h.get_state()), "clinic_broken", where + ": there")
			for who: String in ["birgitta", "eva", "zeb"]:
				equal(SiteTalk.topic(h.get_state(), who), "off", who + " knows")
				check(not " ".join(PlaceTalk.lines(h.get_state(), who, "off")).contains("{"), who)
			_put_back(h)
			check(ClinicOutage.off(h._sim).is_empty(), where + ": put right")
			check(Guide.step(h.get_state()) != "clinic_broken", where + ": and done, without telling anybody")
			equal(SiteTalk.topic(h.get_state(), "birgitta"), "other_evening", where + ": all is well")
			does(h, GoCommand.new("garage"))
			var written: int = (firm(h)["clinic"]["mails"] as Array).size()
			reloaded(h)
			for days: int in 40:
				_next_day(h)
				check(Guide.step(h.get_state()) != "go_clinic_broken", where + ": never again")
			check((firm(h)["clinic"]["mails"] as Array).size() <= written + 1, where + ": nothing more about it")
			if contract == "month":
				check(_income(h, "July") + _income(h, "August") >= 1, where + ": she pays again")
			# Another time is another time.
			_break(h, ["k_rec/eth0"])
			_next_day(h)
			equal(_ids(h, "birgitta_off")[-1]["values"]["things"], "the patient records in the treatment room and the reception computer", where + ": the second time she writes again")
			var mails: Array = SiteMail.mails(h.get_state()).map(func(mail: Dictionary) -> String: return str(mail["id"]))
			for id: String in mails:
				equal(mails.count(id), 1, "a mail of its own: " + id)
	OutWork.forced = -1


## Between the job and the money. She pays, and does not write that everything works until it does.
func test_broken_before_it_is_paid() -> void:
	var h: GameHost = _apart("month")
	does(h, InvoiceClinicCommand.new("visit"))
	does(h, InvoiceClinicCommand.new("job"))
	_break(h, ["k_rec/eth0"])
	while int(firm(h)["day"]) < 112:
		_next_day(h)
	equal([firm(h)["clinic"]["state"], _ids(h, "eva_paid").size()], ["apart", 0], "she says nothing about it")
	check(int(firm(h)["clinic"]["invoices"][-1]["paid_day"]) >= 0, "and has paid what she owed")
	reloaded(h)
	_drive(h)
	_put_back(h)
	does(h, GoCommand.new("garage"))
	check(bool(firm(h)["rest"]["day"] == int(firm(h)["day"]) + 1) or not bool(firm(h)["rest"]["idle"]), "tomorrow")
	_next_day(h)
	equal([firm(h)["clinic"]["state"], _ids(h, "eva_paid").size()], ["paid", 1], "and then it goes on")
	OutWork.forced = -1


## Eva's thanks after the first visit wait too, and so does what follows from them.
func test_broken_after_the_first_visit() -> void:
	var h: GameHost = called()
	does(h, SetDhcpCommand.new("k_air", false))
	does(h, ShowWorkCommand.new("mended"))
	var other: String = h._sim.peer_of("k_rec/eth0")
	unplug(h, "k_rec/eth0")
	does(h, GoCommand.new("garage"))
	_next_day(h)
	equal([_ids(h, "eva_quiet").size(), _ids(h, "birgitta_off").size()], [0, 1], "not that everything has worked")
	_drive(h)
	equal(Guide.step(h.get_state()), "clinic_broken", "back there")
	does(h, ConnectCableCommand.new("k_rec/eth0", other))
	check(ClinicOutage.off(h._sim).is_empty(), "it works")
	does(h, GoCommand.new("garage"))
	_next_day(h)
	check(OutWork.has_asked(h._sim.firm.clinic), "now she writes")
	OutWork.forced = -1


## Not by the player's hand there: the state is all that counts.
func test_broken_without_being_there() -> void:
	var h: GameHost = _done("month", false)
	h._sim.disconnect_cable(int((h._sim.dev("k_rec").ports["eth0"] as NetworkSim.SimPort).cable_id))
	h._sim._settle()
	var cuts: int = (firm(h)["clinic"]["cut"] as Array).size()
	var events: Array = _next_day(h)
	check(events.any(func(event: Dictionary) -> bool: return str(event["type"]) == "clinic_off"), "she writes")
	equal((firm(h)["clinic"]["cut"] as Array).size(), cuts + 2, "it is known")
	equal(Guide.in_trouble(h.get_state()), "", "nobody in the garage")
	OutWork.forced = -1


## The meter takes some of it, and some was off already. Each is told as it is.
func test_the_meter_and_something_else() -> void:
	var h: GameHost = _done("month", true, false)
	_break(h, ["k_rec/eth0"])
	while int(firm(h)["day"]) < int(firm(h)["clinic"]["meter_day"]):
		_next_day(h)
	var mail: Dictionary = (firm(h)["clinic"]["mails"] as Array)[-1]
	equal([mail["id"], firm(h)["clinic"]["meter"]], ["birgitta_meter_more", "off"], "both")
	check(str(mail["values"]["before"]) == "the patient records in the treatment room and the reception computer" and not str(mail["values"]["things"]).contains("reception"), str(mail["values"]))
	equal(Guide.step(h.get_state()), "meter", "one way there")
	reloaded(h)
	_next_day(h)
	equal((firm(h)["clinic"]["mails"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) in ["birgitta_off", "birgitta_meter_more"]).size(), 1 + int(not _ids(h, "birgitta_off").is_empty()), "once")
	OutWork.forced = -1


## A customer in the garage who does not get in is nearer, and comes first.
func test_what_comes_first() -> void:
	var h: GameHost = _done("month", false)
	_break(h)
	equal(Guide.step(h.get_state()), "go_clinic_broken", "before what Micke would like")
	does(h, SetMachinePowerCommand.new(machine_id(h, "zeb"), false))
	_next_day(h)
	check(Guide.in_trouble(h.get_state()) != "" and Guide.step(h.get_state()) != "go_clinic_broken", "somebody who is cut off: " + Guide.step(h.get_state()))
	OutWork.forced = -1
