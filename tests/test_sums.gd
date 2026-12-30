extends "res://tests/case_clinic.gd"
## Every sum on a paper comes out of the lines that can be read on it, with everything that can be ordered.


## What stands on our slip beside Gittan's paper: every amount but the last is a line, and the last is the sum.
func _slip_adds_up(h: GameHost, label: String) -> int:
	var amounts: Array[int] = []
	var last: String = ""
	for row: String in SiteMail.letter(h.get_state(), {}, "gittan_terms")["own"]:
		if row.contains("\t"):
			amounts.append(kronor(row.get_slice("\t", 1)))
			last = row
	var sum: int = amounts.pop_back() * (-1 if last.begins_with("Short") else 1)
	equal(sum, amounts.reduce(func(so_far: int, one: int) -> int: return so_far + one, 0), label + ": the lines make the sum")
	equal(sum, int(firm(h)["office"]["each_month"]), label + ": and it is what we reckon with")
	return sum


## Every plan there is for the room, with and without a second address, and the garage's second one too.
func test_gittans_paper() -> void:
	for contract: String in ["month", "visit"]:
		for extra_at_home: bool in [false, true]:
			for plan: String in ["bas", "villa", "foretag", "foretag+"]:
				var label: String = "%s, %s, %s" % [contract, plan, "two at home" if extra_at_home else "one at home"]
				var h: GameHost = _room(contract)
				if extra_at_home and str(firm(h)["fibre"]["extra"]["state"]) == "none":
					does(h, OrderExtraAddressCommand.new())
					end_day(h)
				_slip_adds_up(h, label + ", before")
				does(h, GoCommand.new("office"))
				does(h, RentCommand.new())
				does(h, GoCommand.new("garage"))
				does(h, OrderFibreCommand.new(plan.trim_suffix("+"), "office", plan.ends_with("+")))
				_slip_adds_up(h, label + ", ordered")
				end_day(h)
				_slip_adds_up(h, label + ", opened")
	OutWork.forced = -1


## And a whole month later the page of the cash book has the same sum.
func test_the_month_is_what_the_slip_said() -> void:
	var h: GameHost = _room("month")
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	does(h, GoCommand.new("garage"))
	does(h, OrderFibreCommand.new("foretag", "office", true))
	_tomas_moved(h)
	var sum: int = _slip_adds_up(h, "ordered")
	while int(firm(h)["day"]) < 149:
		end_day(h)
	var june: Dictionary = (firm(h)["months"] as Array)[-1]
	equal(int(june["in"]) - int(june["out"]), sum, "June")
	_books_add_up(h, "June")
	OutWork.forced = -1


## The clinic's invoices, with and without something taken off for what was switched off without a word.
func test_the_clinics_invoices() -> void:
	for told: bool in [true, false]:
		var h: GameHost = asked("month")
		if not told:
			unplug(h, "k_router/lan1")
			cable(h, "k_router/lan1", "k_switch/1")
		does(h, AskPauseCommand.new(true))
		_by_the_antenna(h)
		does(h, ShowWorkCommand.new("apart"))
		does(h, GoCommand.new("garage"))
		equal((firm(h)["clinic"]["due"] as Array).any(func(one: Dictionary) -> bool: return int(one["cut"]) > 0), not told, "something is taken off when nobody was told")
		check(invoices_add_up(h, "to write") >= 2, "both invoices")
		does(h, InvoiceClinicCommand.new("visit"))
		does(h, InvoiceClinicCommand.new("job"))
		invoices_add_up(h, "sent")
	OutWork.forced = -1


func _room(contract: String) -> GameHost:
	var h: GameHost = _apart(contract, true)
	does(h, InvoiceClinicCommand.new("visit"))
	does(h, InvoiceClinicCommand.new("job"))
	while str(firm(h)["office"]["state"]) != "offered":
		end_day(h)
	does(h, ReplyMailCommand.new("eva_paid", "garage"))
	return h


## The book and every month in it.
func _books_add_up(h: GameHost, label: String) -> void:
	equal((firm(h)["book"] as Array).reduce(func(sum: int, line: Dictionary) -> int: return sum + int(line["amount"]), 0), int(firm(h)["money"]), label + ": the book makes what is in the account")
	for month: Dictionary in firm(h)["months"]:
		var sums: Dictionary = {"in": 0, "out": 0}
		for line: Dictionary in month["lines"]:
			if sums.has(str(line["kind"])):
				sums[str(line["kind"])] += absi(int(line["amount"]))
		equal([sums["in"], sums["out"]], [int(month["in"]), int(month["out"])], label + ": " + str(month["month"]))
