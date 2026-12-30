extends "res://tests/case_care.gd"
## The clinic has a machine on our server without being one of the customers from the first chapter: it has a name, and no doors, bills or mails.


func machine_for_clinic(h: GameHost) -> String:
	return str(does(h, CreateMachineCommand.new("records", 128, 20, "barkbat", "192.168.10.20", "255.255.255.0", "192.168.10.1", "clinic")).get("machine_id", ""))


func test_it_is_made_and_the_days_go_on() -> void:
	var h: GameHost = at(3)
	var before: Dictionary = h.get_state()["firm"]
	var id: String = machine_for_clinic(h)
	check(id != "", "it is made")
	does(h, SetMachinePowerCommand.new(id, true))
	equal(h._sim.firm.customers.doors("clinic").size(), 0, "no doors of its own")
	check(not (h.get_state()["firm"]["customers"] as Dictionary).has("clinic"), "and it is not one of the customers")
	Guide.step(h.get_state())
	h = reloaded(h)
	for _day: int in 3:
		end_day(h)
		Guide.step(h.get_state())
	equal((h.get_state()["firm"]["customers"] as Dictionary).keys(), (before["customers"] as Dictionary).keys(), "the same customers as before")
	equal((h.get_state()["firm"]["invoices"] as Array).filter(func(sent: Dictionary) -> bool: return str(sent["customer"]) == "clinic").size(), 0, "no bill of the first chapter's kind")


func test_whoever_ends_up_there_is_told_whose_it_is() -> void:
	var h: GameHost = at(3)
	var his: Dictionary = {}
	for machine: Dictionary in h.get_state()["devices"]["server"]["machines"]:
		if str(machine["customer"]) == "micke":
			his = machine
	check(not his.is_empty(), "Micke has a machine")
	does(h, SetMachineCommand.new(str(his["id"]), int(his["memory"]), int(his["disk"]), str(his["ip"]), str(his["mask"]), str(his["gateway"]), "clinic"))
	var stopped: Dictionary = h._sim.stopped_at_door("micke")
	equal(str(stopped.get("code", "")), "WRONG_MACHINE", "it is not his any more")
	check(str(stopped.get("plain", "")).contains("the clinic's machine"), "it says whose: " + str(stopped.get("plain", "")))


func test_nobody_can_make_up_a_customer() -> void:
	var h: GameHost = at(3)
	var id: String = machine_for_clinic(h)
	for name: String in ["nobody", "Clinic", "k_rec", "{customer}"]:
		refused(h.submit(CreateMachineCommand.new("more", 128, 2, "barkbat", "192.168.10.21", "255.255.255.0", "", name)), "UNKNOWN_CUSTOMER", "made for " + name, "customer")
		refused(h.submit(SetMachineCommand.new(id, 128, 20, "192.168.10.20", "255.255.255.0", "192.168.10.1", name)), "UNKNOWN_CUSTOMER", "given to " + name, "customer")
	for command: NetCommand in [SendInvoiceCommand.new("clinic"), AskCustomerCommand.new("clinic"), AnswerCustomerCommand.new("clinic"), PointNameCommand.new("clinic")]:
		check(not bool(h.submit(command)["ok"]), "%s is not for the clinic" % command.get_script().resource_path.get_file())


func test_not_before_the_third_evening() -> void:
	refused(at(2).submit(CreateMachineCommand.new("records", 128, 2, "barkbat", "192.168.10.20", "255.255.255.0", "", "clinic")), "UNKNOWN_CUSTOMER", "too early", "customer")
