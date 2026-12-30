extends "res://tests/case.gd"
## Micke's visit, the firm's name, the invoice and the money every month, and the whole
## way, evening by evening, from a garage that is online to a paid invoice.


func _micke(h: GameHost) -> Dictionary:
	return firm(h)["customers"]["micke"] as Dictionary


func _types(reply: Dictionary) -> Array:
	var out: Array = []
	for event: Dictionary in reply["events"]:
		out.append(event["type"])
	return out


func test_nothing_of_it_at_the_start() -> void:
	var f: Dictionary = firm(host())
	equal([f["name"], f["visit"], f["first"], f["invoices"]], ["", {"state": "none", "day": -1}, [false, false, false, false], []], "empty")
	var micke: Dictionary = f["customers"]["micke"]
	for key: String in ["ssh", "web"]:
		equal(micke[key], false, "Micke: " + key)
	equal([micke["state"], micke["name_ip"], micke["reached_day"], micke["price"]], ["none", "", -1, 199], "Micke")


func test_firm_name() -> void:
	var h: GameHost = host()
	for good: String in ["Ek", "Nätfix", "Bröderna Ek & Co. 2", "O'Hara-IT", "ÅÄÖ é ü", "a".repeat(24), "  Garaget  "]:
		does(h, SetFirmNameCommand.new(good))
		equal(firm(h)["name"], good.strip_edges(), "taken")
	for bad: String in ["", " ", "a", " a ", "a".repeat(25), "123", "- &", "Nät/fix", "Mañana", "a\tb"]:
		refused(h.submit(SetFirmNameCommand.new(bad)), "BAD_FIRM_NAME", "'%s'" % bad.c_escape(), "name")
	equal(h.submit(SetFirmNameCommand.new("Fix!"))["code"], "BAD_FIRM_NAME", "an exclamation mark")
	equal(firm(h)["name"], "Garaget", "a refused name changes nothing")


func test_the_visit() -> void:
	var h: GameHost = host()
	online(h)
	server(h)
	does(h, NoteSeenCommand.new("micke_talked"))
	equal(_micke(h)["state"], "none", "nobody to talk to yet")
	refused(h.submit(AskMickeCommand.new()), "NOT_TALKED", "nor to ask")
	ping(h, "pc1", "192.168.1.5")
	equal(firm(h)["next"], {"day": int(firm(h)["day"]) + 1, "text": "Micke comes to the garage"}, "the calendar knows")
	refused(cable(h, "laptop/eth0", "switch/6"), "UNKNOWN_PORT", "his laptop is not here")
	equal(_types(end_day(h)), ["visit"], "he comes")
	equal([firm(h)["visit"]["state"], device(h, "laptop")["present"]], ["here", true], "with the laptop")
	refused(h.submit(AskMickeCommand.new()), "NOT_TALKED", "before he has said what he wants")
	does(h, NoteSeenCommand.new("micke_talked"))
	equal(_micke(h)["state"], "talked", "now he has")
	refused(h.submit(AskMickeCommand.new()), "NOTHING_TO_TRY", "no machine")
	cable(h, "laptop/eth0", "switch/6")
	equal(_types(end_day(h)), ["visit_again"], "nothing done, so he is there again")
	equal(_types(end_day(h)), ["visit_again"], "and again")
	equal(device(h, "laptop")["ports"]["eth0"]["link"], true, "his cable stays in")
	machine(h)
	equal(tries(h)[0]["code"], "NO_LEASE", "no address")
	does(h, SetDhcpCommand.new("router5", true, "192.168.1.100", "192.168.1.150"))
	does(h, SetMachinePowerCommand.new("vm1", false))
	equal(tries(h)[0]["code"], "MACHINE_OFF", "his machine is stopped")
	equal([_micke(h)["state"], firm(h)["first"][2]], ["talked", false], "not in yet")
	does(h, SetMachinePowerCommand.new("vm1", true))
	var inside: Dictionary = tries(h)[0]
	equal([inside["code"], inside["from"], inside["target"], inside["port"], inside["internet"]], ["OK", "laptop", "192.168.1.30", 22, false], "in, from inside")
	texts_filled(inside, "inside")
	equal([_micke(h)["state"], firm(h)["first"][2], device(h, "server")["machines"][0]["web"]], ["inside", true, true], "the forum is on it")
	equal(connects(h, "pc1", "192.168.1.30", 80)["code"], "OK", "and it answers")
	equal(firm(h)["visit"]["state"], "here", "he stays the evening")
	equal(_types(end_day(h)), ["visit_over"], "and is gone the next")
	equal([firm(h)["visit"]["state"], device(h, "laptop")["present"], device(h, "switch")["ports"]["6"]["link"]], ["gone", false, false], "with laptop and cable")
	equal(device(h, "router5")["dhcp"]["leases"], [], "his address is free again")
	equal(_types(end_day(h)), [], "he does not come back")


func test_which_machine_he_tries() -> void:
	var h: GameHost = host()
	online(h)
	micke_here(h)
	dhcp(h)
	machine(h, "tiny", "192.168.1.40", 64, 2)
	var small: Dictionary = tries(h)[0]
	equal([small["code"], small["fail_device"]], ["MACHINE_TOO_SMALL", "vm1"], "only a small one")
	texts_filled(small, "too small")
	check(str(small["text"]).contains("64 MB") and str(small["plain"]).contains("256 MB"), "with the sizes: " + str(small["text"]))
	equal(small["forward"][small["forward"].size() - 1]["ok"], false, "the last hop says so")
	machine(h, "big", "192.168.1.41")
	machine(h, "newer", "192.168.1.42")
	machine(h, "short", "192.168.1.43", 192, 10)
	equal(tries(h)[0]["target"], "192.168.1.42", "the newest that is big enough")
	does(h, SetMachinePowerCommand.new("vm3", false))
	equal(tries(h)[0]["target"], "192.168.1.41", "of those that run")


func test_the_invoice_and_the_months() -> void:
	var h: GameHost = host()
	online(h)
	refused(h.submit(SendInvoiceCommand.new()), "NOT_REACHED", "an invoice for nothing")
	micke_gone(h)
	doors(h)
	refused(h.submit(SendInvoiceCommand.new()), "NOT_REACHED", "before he got in from home")
	tries(h)
	refused(h.submit(SendInvoiceCommand.new()), "NO_FIRM_NAME", "with no sender")
	does(h, SetFirmNameCommand.new("Garaget"))
	var day: int = int(firm(h)["day"])
	equal(GameDate.of(day)["month"], 2, "still February")
	var due: int = GameDate.working_day_from(day + 1)
	equal(due, day + 3, "a Friday: he pays on Monday")
	equal(does(h, SendInvoiceCommand.new())["invoice_id"], 1, "invoice 1")
	equal(firm(h)["invoices"], [{"id": 1, "customer": "micke", "amount": 199, "sent_day": day, "due_day": due, "paid_day": -1, "note": "", "noted": "", "memory": 256, "disk": 10}], "the copy")
	equal(_micke(h)["state"], "invoiced", "invoiced")
	refused(h.submit(SendInvoiceCommand.new()), "ALREADY_SENT", "twice")
	refused(h.submit(SetFirmNameCommand.new("Annat")), "NAME_SENT", "a new name now", "name")
	equal(firm(h)["next"], {"day": due, "text": "Micke pays invoice 1"}, "the payment is waiting")
	var money: int = int(firm(h)["money"])
	var paid: Dictionary = end_day(h, due)
	equal(paid["events"], [{"type": "paid", "day": due, "customer": "micke", "invoice": 1, "amount": 199}], "paid")
	equal([firm(h)["money"], _micke(h)["state"], firm(h)["invoices"][0]["paid_day"]], [money + 199, "paid", due], "money in, invoice paid")
	var book: Array = firm(h)["book"]
	equal([book[-1]["text"], book[-1]["amount"]], ["Micke, first invoice, no. 1", 199], "the line")
	equal(firm(h)["next"], {"day": due + 5, "text": "somebody Micke talked to may write"}, "the next one is waiting")
	days_until(h, GameDate.day_of(2008, 2, 24))
	equal(_types(end_day(h)), ["bill", "electricity", "month_closed"], "the 25th in the invoice's own month: bills only")
	equal(firm(h)["money"], money + 199 - 495 - 180, "no second payment")
	book = firm(h)["book"]
	equal([book[-1]["text"], book[-1]["amount"]], ["Electricity for the server, February", -180], "the electricity")
	days_until(h, GameDate.day_of(2008, 3, 24))
	equal(_types(end_day(h)), ["paid", "bill", "electricity", "month_closed"], "the 25th of March: the customer first")
	equal(firm(h)["money"], money + 199 - 495 - 180 + 199 - 495 - 180, "both ways")
	equal((firm(h)["book"] as Array)[-3]["text"], "Micke, March", "the line for March")
	does(h, SetPowerCommand.new(false))
	days_until(h, GameDate.day_of(2008, 4, 24))
	equal(_types(end_day(h)), ["not_paid", "bill", "month_closed"], "no electricity for a server that is off, and no money from who cannot use it")


func test_a_payment_due_on_the_25th_is_not_doubled() -> void:
	var c := Customers.new()
	c.send_invoice(GameDate.day_of(2008, 2, 24))
	equal(c.payments(GameDate.day_of(2008, 2, 25), 25).size(), 1, "one payment on the 25th")
	equal(c.payments(GameDate.day_of(2008, 3, 25), 25).size(), 1, "and one in March")
	c.reset()
	c.send_invoice(GameDate.day_of(2008, 12, 30))
	equal(c.payments(GameDate.day_of(2008, 12, 31), 25).size(), 1, "the invoice")
	equal(c.payments(GameDate.day_of(2009, 1, 25), 25).size(), 1, "January comes after December")


func test_the_electricity_can_need_a_loan() -> void:
	var f := Firm.new()
	var save: Dictionary = f.to_save()
	save.merge({"day": 27, "money": 100}, true)
	check(f.load_save(save), "the prepared firm loads")
	var events: Array[Dictionary] = f.advance_day(true)
	equal(events, [{"type": "electricity", "day": 28, "amount": 180, "lent": 500}, {"type": "month_closed", "day": 28}] as Array[Dictionary], "lent for the electricity")
	equal([f.money, f.loan], [420, 500], "account and loan")


func test_the_whole_way_and_a_reset() -> void:
	var h: GameHost = host()
	online(h)
	does(h, StoreDeviceCommand.new("router"))
	does(h, BuyServerCommand.new())
	skip(h)
	does(h, PlaceDeviceCommand.new(2))
	does(h, LevelServerCommand.new())
	does(h, SetPowerCommand.new(true))
	does(h, ConnectCableCommand.new("server/eth0", "switch/5"))
	does(h, SetServerAddressCommand.new("192.168.1.5", "255.255.255.0", "192.168.1.1"))
	equal(ping(h, "pc1", "192.168.1.5")["code"], "OK", "the server answers")
	skip(h)
	does(h, NoteSeenCommand.new("micke_talked"))
	does(h, SetFirmNameCommand.new("Garage IT"))
	does(h, ConnectCableCommand.new("laptop/eth0", "switch/6"))
	does(h, SetDhcpCommand.new("router5", true, "192.168.1.100", "192.168.1.150"))
	var id: String = str(does(h, CreateMachineCommand.new("Micke", 256, 10, "tjader", "192.168.1.30", "255.255.255.0", "192.168.1.1"))["machine_id"])
	does(h, SetMachinePowerCommand.new(id, true))
	equal(tries(h)[0]["code"], "OK", "in from the laptop")
	end_day(h)
	doors(h)
	equal(tries(h).size(), 2, "in from home, both ways")
	does(h, SendInvoiceCommand.new())
	skip(h)
	equal(_micke(h)["state"], "paid", "a paying customer")
	equal(firm(h)["first"], [true, true, true, true], "every job")
	equal(firm(h)["money"], 8000 - 995 - 695 - 1800 + 199, "and the money adds up")
	does(h, ResetCommand.new())
	equal(h.get_state(), host().get_state(), "a reset takes all of it away")
