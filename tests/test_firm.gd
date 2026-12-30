extends "res://tests/case.gd"
## The calendar, the account, the cash book, the loan from Jocke, the fibre order and the
## orders at the shop.


func _line(h: GameHost, index: int) -> Dictionary:
	var book: Array = firm(h)["book"] as Array
	return book[index if index >= 0 else book.size() + index] as Dictionary


## A firm on its own, put on a given day with a given account.
func _firm_with(changes: Dictionary) -> Firm:
	var f := Firm.new()
	var save: Dictionary = f.to_save()
	for key: String in changes:
		save[key] = changes[key]
	check(f.load_save(save), "the prepared firm loads")
	return f


func test_day_zero_is_monday_28_january_2008() -> void:
	var date: Dictionary = GameDate.of(0)
	equal([date["weekday"], date["day"], date["month"], date["year"]], [0, 28, 1, 2008], "day 0")
	equal(date["text"], "Monday 28 January", "the text of day 0")
	equal(GameDate.of(3)["text"], "Thursday 31 January", "day 3")
	equal(GameDate.of(4)["text"], "Friday 1 February", "day 4")
	equal(GameDate.short_text(4), "1 February", "the cash book date")


func test_2008_is_a_leap_year() -> void:
	equal(GameDate.of(32)["text"], "Friday 29 February", "29 February exists in 2008")
	equal(GameDate.of(33)["text"], "Saturday 1 March", "and March follows")
	equal(GameDate.days_in_month(2008, 2), 29, "February 2008")
	equal(GameDate.days_in_month(2009, 2), 28, "February 2009")
	check(not GameDate.is_leap_year(1900) and GameDate.is_leap_year(2000), "century years")
	var new_year: Dictionary = GameDate.of(GameDate.day_of(2009, 1, 1))
	equal([new_year["day"], new_year["month"], new_year["year"], new_year["weekday_name"]], [1, 1, 2009, "Thursday"], "1 January 2009")
	equal(GameDate.day_of(2008, 2, 25), 28, "25 February is day 28")
	for day: int in range(0, 800, 37):
		var date: Dictionary = GameDate.of(day)
		equal(GameDate.day_of(int(date["year"]), int(date["month"]), int(date["day"])), day, "there and back for day %d" % day)


func test_working_days_skip_the_weekend() -> void:
	check(GameDate.is_working_day(0) and GameDate.is_working_day(4), "Monday and Friday are working days")
	check(not GameDate.is_working_day(5) and not GameDate.is_working_day(6), "Saturday and Sunday are not")
	equal(GameDate.add_working_days(0, 1), 1, "Monday plus one is Tuesday")
	equal(GameDate.add_working_days(4, 1), 7, "Friday plus one is Monday")
	equal(GameDate.add_working_days(5, 1), 7, "Saturday plus one is Monday")
	equal(GameDate.add_working_days(0, 5), 7, "a working week later")
	equal(GameDate.add_working_days(0, 10), 14, "ten working days from Monday 28 January")
	equal(GameDate.of(14)["text"], "Monday 11 February", "which is Monday 11 February")
	equal(GameDate.add_working_days(2, 0), 2, "zero days is the same day")


func test_the_start() -> void:
	var h: GameHost = host()
	var f: Dictionary = firm(h)
	equal([f["day"], f["money"], f["loan"]], [0, 8000, 0], "day, money and loan at the start")
	equal(f["date"]["text"], "Monday 28 January", "the date")
	equal(f["fibre"], {"state": "none", "plan": "", "next_plan": "", "plan_day": -1, "install_day": -1, "fixed": false, "price": 0,
			"extra": {"state": "none", "day": -1, "ip": ""}}, "no fibre")
	equal(f["orders"], [], "no orders")
	equal(f["next"], {}, "nothing is waiting")
	equal(f["online"], [false, false, false, false], "none of the four jobs")
	equal(f["seen"], {}, "nothing seen")
	equal((f["book"] as Array).size(), 1, "the cash book has its first line")
	equal(_line(h, 0), {"day": 0, "date": "28 January", "text": "In the account at the start", "amount": 8000, "balance": 8000}, "the first line")
	for id: String in ["fibre", "router5", "switch8"]:
		equal(device(h, id)["present"], false, id + " is not in the room yet")
	for id: String in ["pc1", "pc2", "switch", "router"]:
		equal(device(h, id)["present"], true, id + " is in the room")
	equal(device(h, "router")["stored"], false, "the old router is on the bench")


func test_order_fibre() -> void:
	var h: GameHost = host()
	refused(h.submit(OrderFibreCommand.new("gigabit")), "UNKNOWN_PLAN", "a plan that does not exist", "plan")
	refused(h.submit(ChangePlanCommand.new("bas")), "NOT_INSTALLED", "a plan change with no fibre")
	check(bool(h.submit(OrderFibreCommand.new("foretag"))["ok"]), "the order is accepted")
	var f: Dictionary = firm(h)
	equal(f["fibre"], {"state": "ordered", "plan": "foretag", "next_plan": "", "plan_day": -1, "install_day": 14, "fixed": true, "price": 495,
			"extra": {"state": "none", "day": -1, "ip": ""}}, "ordered")
	equal(f["money"], 8000, "nothing is charged before the installation")
	equal(f["next"], {"day": 14, "text": "fibre installation"}, "the installation is waiting")
	var again: Dictionary = h.submit(OrderFibreCommand.new("bas"))
	refused(again, "ALREADY_ORDERED", "a second order")
	check(str(again["text"]).contains("Monday 11 February"), "the sentence names the day")
	refused(h.submit(ChangePlanCommand.new("bas")), "NOT_INSTALLED", "a plan change before the installation")
	var reply: Dictionary = skip(h)
	equal(reply["day"], 14, "the reply says what day it is")
	equal((reply["events"] as Array)[0]["type"], "fibre_installed", "and what happened")
	f = firm(h)
	equal([f["day"], f["money"]], [14, 7005], "the connection fee is charged on the day")
	equal(f["fibre"]["state"], "installed", "installed")
	equal(f["next"], {"day": 28, "text": "the month is added up"}, "only the first bills are waiting")
	equal(f["online"], [true, false, false, false], "the first job is ticked")
	equal(_line(h, -1), {"day": 14, "date": "11 February", "text": "Gästrike Stadsnät, connection fee", "amount": -995, "balance": 7005}, "the cash book line")
	equal(device(h, "fibre")["present"], true, "the fibre box is on the wall")
	refused(h.submit(OrderFibreCommand.new("bas")), "ALREADY_INSTALLED", "an order when the fibre is in")


func test_the_fibre_port_only_works_once_the_box_is_there() -> void:
	var h: GameHost = host()
	refused(cable(h, "fibre/lan", "switch/5"), "UNKNOWN_PORT", "the fibre box before it exists")
	h.submit(OrderFibreCommand.new("bas"))
	days_until(h, 13)
	refused(cable(h, "fibre/lan", "switch/5"), "UNKNOWN_PORT", "the day before the installation")
	end_day(h)
	check(bool(cable(h, "fibre/lan", "switch/5")["ok"]), "on the installation day it takes a cable")


func test_end_day() -> void:
	var h: GameHost = host()
	check(bool(end_day(h)["ok"]), "going home is always allowed")
	equal(firm(h)["day"], 1, "tomorrow")
	check(bool(end_day(h, 2)["ok"]), "naming tomorrow is allowed")
	refused(end_day(h, 2), "BAD_DAY", "today")
	refused(end_day(h, 1), "BAD_DAY", "yesterday")
	refused(end_day(h, 63), "BAD_DAY", "more than two months")
	equal(firm(h)["day"], 2, "a refused day changes nothing")
	h.submit(OrderFibreCommand.new("villa"))
	equal(firm(h)["next"]["day"], 16, "ten working days from Wednesday 30 January is Wednesday 13 February")
	equal(end_day(h, 5)["days"], 3, "a day before the waiting one: no further than that")
	equal(end_day(h, 30)["day"], 16, "a day after it: the installation ends it")
	equal(firm(h)["date"]["text"], "Wednesday 13 February", "the date after the skip")


func test_monthly_fee_on_the_25th() -> void:
	var h: GameHost = host()
	fibre(h, "villa")
	days_until(h, 27)
	equal(firm(h)["money"], 7005, "nothing more before the 25th")
	end_day(h)
	equal(firm(h)["date"]["text"], "Monday 25 February", "the 25th")
	equal(firm(h)["money"], 6656, "the monthly fee for Villa")
	equal(_line(h, -1), {"day": 28, "date": "25 February", "text": "Gästrike Stadsnät, Villa for February", "amount": -349, "balance": 6656}, "the line")
	days_until(h, GameDate.day_of(2008, 3, 25))
	equal(firm(h)["money"], 6307, "and again in March")
	equal(_line(h, -1)["text"], "Gästrike Stadsnät, Villa for March", "the March line")


func test_no_fee_before_the_fibre_is_in() -> void:
	var h: GameHost = host()
	days_until(h, 15)
	h.submit(OrderFibreCommand.new("bas"))
	equal(firm(h)["next"]["day"], 29, "installation the day after the 25th")
	skip(h)
	equal((firm(h)["book"] as Array).size(), 2, "only the connection fee, no monthly fee on the 25th that passed")
	equal(firm(h)["money"], 7005, "the money")


func test_skipping_days_does_everything_on_the_way_in_order() -> void:
	var h: GameHost = host()
	h.submit(OrderFibreCommand.new("foretag"))
	days_until(h, 13)
	var reply: Dictionary = h.submit(OrderItemCommand.new("s8"))
	equal(firm(h)["next"], {"day": 14, "text": "fibre installation, the switch from Datorhallen arrives"}, "two things on one day")
	reply = skip(h)
	var types: Array = []
	for event: Dictionary in reply["events"]:
		types.append(event["type"])
	equal(types, ["fibre_installed", "arrived"], "both happened, the installation first")
	equal(firm(h)["money"], 8000 - 249 - 995, "both are paid")
	# One long skip: a delivery on the way ends it.
	h.submit(OrderItemCommand.new("r5"))
	equal(end_day(h, 28)["days"], 1, "no further than the box")
	equal(firm(h)["orders"][1]["state"], "arrived", "the router came")


func test_orders_at_the_shop() -> void:
	var h: GameHost = host()
	refused(h.submit(OrderItemCommand.new("r9")), "UNKNOWN_ITEM", "something the shop does not have", "item")
	var reply: Dictionary = h.submit(OrderItemCommand.new("r5"))
	check(bool(reply["ok"]), "the router is ordered")
	equal([reply["order_id"], reply["lent"]], [1, 0], "the reply has the order number, and nothing was lent")
	equal(firm(h)["money"], 7305, "paid at once")
	equal(_line(h, -1), {"day": 0, "date": "28 January", "text": "Datorhallen, Tallnet R5", "amount": -695, "balance": 7305}, "the line")
	equal(firm(h)["orders"], [{"id": 1, "item": "r5", "name": "Tallnet R5", "price": 695, "state": "ordered", "arrive_day": 1, "return_until": -1}], "the order")
	equal(firm(h)["next"], {"day": 1, "text": "the router from Datorhallen arrives"}, "the delivery is waiting")
	var second: Dictionary = h.submit(OrderItemCommand.new("r5g"))
	refused(second, "ALREADY_OWNED", "a second router", "item")
	check(str(second["text"]).contains("Tallnet R5"), "the sentence names the one already bought")
	refused(h.submit(PlaceDeviceCommand.new(1)), "NOT_ARRIVED", "unpacking before it has come")
	refused(h.submit(ReturnItemCommand.new(1)), "NOT_ARRIVED", "returning before it has come")
	refused(h.submit(PlaceDeviceCommand.new(7)), "UNKNOWN_ORDER", "unpacking an order that does not exist")
	refused(h.submit(ReturnItemCommand.new(7)), "UNKNOWN_ORDER", "returning an order that does not exist")
	check(bool(h.submit(OrderItemCommand.new("s8"))["ok"]), "the switch is ordered too")
	refused(h.submit(OrderItemCommand.new("s8")), "ALREADY_OWNED", "a second small switch", "item")
	equal(firm(h)["money"], 7056, "both paid")
	end_day(h)
	var order: Dictionary = firm(h)["orders"][0]
	equal([order["state"], order["return_until"]], ["arrived", 15], "arrived, with fourteen days to return it")
	equal(device(h, "router5")["present"], false, "still in its box")
	refused(cable(h, "router5/lan1", "switch/9"), "UNKNOWN_PORT", "a cable into the box")
	reply = h.submit(PlaceDeviceCommand.new(1))
	check(bool(reply["ok"]), "unpacked")
	equal(reply["device_id"], "router5", "the reply names the device")
	equal(device(h, "router5")["present"], true, "on the bench")
	equal(firm(h)["orders"][0]["state"], "placed", "placed")
	refused(h.submit(PlaceDeviceCommand.new(1)), "ALREADY_PLACED", "unpacking twice")
	check(bool(h.submit(PlaceDeviceCommand.new(2))["ok"]), "the switch is unpacked")
	equal((device(h, "switch8")["ports"] as Dictionary).size(), 8, "eight ports")
	equal(device(h, "switch8")["name"], "Tallnet S8", "its name")


func test_the_router_is_named_after_what_was_bought() -> void:
	var h: GameHost = host()
	buy(h, "r5g")
	equal(device(h, "router5")["name"], "Tallnet R5G", "the gigabit one")
	equal(firm(h)["money"], 8000 - 1195, "and its price")
	var d: Dictionary = device(h, "router5")
	equal(d["kind"], "nat_router", "kind")
	equal(d["lan"], {"ip": "192.168.0.1", "mask": "255.255.255.0"}, "the address it is sold with")
	equal(d["wan"], {"mode": "none", "ip": "", "mask": "", "gateway": "", "extra_ip": "", "up": false}, "no internet side yet")
	equal(d["nat"], true, "address translation is on")
	equal((d["ports"] as Dictionary).keys(), ["wan", "lan1", "lan2", "lan3", "lan4"], "its ports")


func test_return() -> void:
	var h: GameHost = host()
	var id: int = buy(h, "s8")
	cable(h, "switch8/1", "pc1/eth0")
	refused(h.submit(ReturnItemCommand.new(id)), "HAS_CABLE", "returning it with a cable in")
	unplug(h, "switch8/1")
	check(bool(h.submit(ReturnItemCommand.new(id))["ok"]), "returned")
	equal(firm(h)["money"], 8000, "the whole price is back")
	equal(_line(h, -1), {"day": 1, "date": "29 January", "text": "Datorhallen, Tallnet S8 returned", "amount": 249, "balance": 8000}, "the line")
	equal(firm(h)["orders"][0]["state"], "returned", "the order says so")
	equal(device(h, "switch8")["present"], false, "it is gone from the bench")
	refused(cable(h, "switch8/1", "pc1/eth0"), "UNKNOWN_PORT", "a cable into what was sent back")
	refused(h.submit(ReturnItemCommand.new(id)), "ALREADY_RETURNED", "returning it twice")
	refused(h.submit(PlaceDeviceCommand.new(id)), "ALREADY_RETURNED", "unpacking what was sent back")
	check(bool(h.submit(OrderItemCommand.new("s8"))["ok"]), "it can be bought again")


func test_return_from_the_box_and_too_late() -> void:
	var h: GameHost = host()
	h.submit(OrderItemCommand.new("r5"))
	h.submit(OrderItemCommand.new("s8"))
	end_day(h)
	check(bool(h.submit(ReturnItemCommand.new(1))["ok"]), "an unopened box can go back")
	equal(firm(h)["money"], 8000 - 249, "the router's price is back")
	days_until(h, 15)
	check(bool(h.submit(ReturnItemCommand.new(2))["ok"]) == true, "the last day still counts")
	h.submit(OrderItemCommand.new("s8"))
	end_day(h)
	days_until(h, 31)
	var late: Dictionary = h.submit(ReturnItemCommand.new(3))
	refused(late, "TOO_LATE", "the day after the last day")
	check(str(late["text"]).contains("Wednesday 27 February"), "the sentence names the last day: " + str(late["text"]))


func test_a_returned_router_comes_back_as_new() -> void:
	var h: GameHost = host()
	var id: int = buy(h, "r5")
	h.submit(SetRouterLanCommand.new("router5", "10.1.1.1", "255.255.255.0"))
	h.submit(SetNatCommand.new("router5", false))
	h.submit(ReturnItemCommand.new(id))
	buy(h, "r5g")
	var d: Dictionary = device(h, "router5")
	equal(d["lan"]["ip"], "192.168.0.1", "the next one has the address it is sold with")
	equal(d["nat"], true, "and address translation on")
	equal(d["name"], "Tallnet R5G", "and its own name")


func test_change_plan() -> void:
	var h: GameHost = host()
	fibre(h, "bas")
	refused(h.submit(ChangePlanCommand.new("bas")), "SAME_PLAN", "the plan already in use", "plan")
	refused(h.submit(ChangePlanCommand.new("guld")), "UNKNOWN_PLAN", "a plan that does not exist", "plan")
	var reply: Dictionary = h.submit(ChangePlanCommand.new("foretag"))
	check(bool(reply["ok"]), "the change is accepted")
	var f: Dictionary = firm(h)
	equal(f["money"], 7005 - 200, "the fee is charged at once")
	equal(_line(h, -1)["text"], "Gästrike Stadsnät, change of plan to Företag", "the line")
	equal([f["fibre"]["plan"], f["fibre"]["next_plan"], f["fibre"]["plan_day"], f["fibre"]["fixed"], f["fibre"]["price"]],
			["bas", "foretag", 15, false, 249], "the old plan is still in use today")
	equal(f["next"], {"day": 15, "text": "the Företag plan starts"}, "the change is waiting")
	var again: Dictionary = h.submit(ChangePlanCommand.new("foretag"))
	refused(again, "SAME_PLAN", "asking for the same change twice", "plan")
	check(str(again["text"]).contains("Tuesday 12 February"), "the sentence names the day it starts")
	var done: Dictionary = end_day(h)
	equal((done["events"] as Array)[0], {"type": "plan_changed", "day": 15, "plan": "foretag"}, "the reply says the plan changed")
	f = firm(h)
	equal([f["fibre"]["plan"], f["fibre"]["next_plan"], f["fibre"]["plan_day"], f["fibre"]["fixed"], f["fibre"]["price"]],
			["foretag", "", -1, true, 495], "the new plan is in use the next day")
	equal(f["next"], {"day": 28, "text": "the month is added up"}, "only the month is waiting")
	days_until(h, 28)
	equal(_line(h, -1)["amount"], -495, "the 25th is charged at the new price")


func test_change_plan_and_change_back_the_same_day() -> void:
	var h: GameHost = host()
	fibre(h, "villa")
	h.submit(ChangePlanCommand.new("bas"))
	check(bool(h.submit(ChangePlanCommand.new("villa"))["ok"]), "changing back is allowed, and costs again")
	equal(firm(h)["money"], 7005 - 400, "two fees")
	equal(firm(h)["fibre"]["next_plan"], "", "nothing is waiting any more")
	equal(firm(h)["next"], {"day": 28, "text": "the month is added up"}, "so the calendar has nothing about it")
	end_day(h)
	equal(firm(h)["fibre"]["plan"], "villa", "still Villa")


func test_loan_rounds_up_to_the_next_500() -> void:
	var exact: Firm = _firm_with({"money": 695})
	equal(exact.order_item("r5g")["lent"], 500, "500 missing, 500 lent")
	equal([exact.money, exact.loan], [0, 500], "account and loan")
	var over: Firm = _firm_with({"money": 694})
	equal(over.order_item("r5g")["lent"], 1000, "501 missing, 1 000 lent")
	equal([over.money, over.loan], [499, 1000], "account and loan")
	var enough: Firm = _firm_with({"money": 1195})
	equal(enough.order_item("r5g")["lent"], 0, "exactly enough, nothing lent")
	equal([enough.money, enough.loan], [0, 0], "account and loan")
	var book: Array = over.snapshot()["book"] as Array
	equal(book[book.size() - 2]["text"], "Lent by Jocke", "the loan is written down first")
	equal([book[book.size() - 2]["amount"], book[book.size() - 2]["balance"]], [1000, 1694], "with its sum")
	equal([book[book.size() - 1]["text"], book[book.size() - 1]["amount"], book[book.size() - 1]["balance"]],
			["Datorhallen, Tallnet R5G", -1195, 499], "then the purchase")


func test_no_purchase_is_refused_for_money() -> void:
	var h: GameHost = host()
	fibre(h, "foretag")
	# Thirty-five changes of mind at 200 kr each leave 5 kr in the account.
	for i: int in 35:
		check(bool(h.submit(ChangePlanCommand.new("bas" if i % 2 == 0 else "villa"))["ok"]), "change %d" % i)
	equal([firm(h)["money"], firm(h)["loan"]], [5, 0], "nearly empty, nothing owed")
	var reply: Dictionary = h.submit(ChangePlanCommand.new("villa"))
	check(bool(reply["ok"]), "the change goes through anyway")
	equal(reply["lent"], 500, "Jocke lent 500")
	equal([firm(h)["money"], firm(h)["loan"]], [305, 500], "account and loan")
	reply = h.submit(OrderItemCommand.new("r5g"))
	check(bool(reply["ok"]), "and so does the router")
	equal(reply["lent"], 1000, "890 missing, 1 000 lent")
	equal([firm(h)["money"], firm(h)["loan"]], [110, 1500], "account and loan")
	var balance: int = 0
	for line: Dictionary in firm(h)["book"]:
		balance += int(line["amount"])
		equal(line["balance"], balance, "the cash book adds up at '%s'" % line["text"])
	equal(balance, firm(h)["money"], "and ends at what is in the account")


func test_repayment_on_the_25th() -> void:
	var all: Firm = _firm_with({"day": 27, "money": 4000, "loan": 1500})
	var events: Array[Dictionary] = all.advance_day()
	equal([all.money, all.loan], [2500, 0], "the whole loan is paid, the rest stays")
	equal(events, [{"type": "repaid", "day": 28, "amount": 1500}] as Array[Dictionary], "the event")
	var book: Array = all.snapshot()["book"] as Array
	equal(book[book.size() - 1], {"day": 28, "date": "25 February", "text": "Paid back to Jocke", "amount": -1500, "balance": 2500}, "the line")

	var part: Firm = _firm_with({"day": 27, "money": 2500, "loan": 1500})
	part.advance_day()
	equal([part.money, part.loan], [1500, 500], "everything above 1 500 goes to Jocke")

	var none: Firm = _firm_with({"day": 27, "money": 1500, "loan": 1500})
	equal(none.advance_day(), [] as Array[Dictionary], "at 1 500 nothing is paid back")
	equal([none.money, none.loan], [1500, 1500], "unchanged")

	var other_day: Firm = _firm_with({"day": 20, "money": 9000, "loan": 500})
	other_day.advance_day()
	equal(other_day.loan, 500, "no repayment on another day")


func test_bills_come_before_the_repayment() -> void:
	var fibre_in: Dictionary = {"state": "installed", "plan": "foretag", "next_plan": "", "plan_day": -1, "install_day": 14,
			"extra": {"state": "none", "day": -1}}
	var f: Firm = _firm_with({"day": 27, "money": 2500, "loan": 2000, "fibre": fibre_in})
	var types: Array = []
	for event: Dictionary in f.advance_day():
		types.append(event["type"])
	equal(types, ["bill", "repaid", "month_closed"], "the bill first, then Jocke")
	equal([f.money, f.loan], [1500, 1495], "495 to the ISP, then 505 to Jocke")

	var short: Firm = _firm_with({"day": 27, "money": 100, "loan": 0, "fibre": fibre_in})
	var events: Array[Dictionary] = short.advance_day()
	equal(events.map(func(event: Dictionary) -> String: return str(event["type"])), ["bill", "month_closed"], "a bill that needs a loan is not followed by a repayment")
	equal(events[0]["lent"], 500, "395 missing, 500 lent")
	equal([short.money, short.loan], [105, 500], "account and loan")


func test_seen_keys() -> void:
	var h: GameHost = host()
	check(bool(h.submit(NoteSeenCommand.new("isp_leaflet_2"))["ok"]), "a plain key is kept")
	equal(firm(h)["seen"], {"isp_leaflet_2": true}, "it is in the state")
	check(bool(h.submit(NoteSeenCommand.new("isp_leaflet_2"))["ok"]), "noting it again is fine")
	check(bool(h.submit(NoteSeenCommand.new("a".repeat(40)))["ok"]), "forty characters fit")
	refused(h.submit(NoteSeenCommand.new("a".repeat(41))), "BAD_KEY", "forty-one do not", "key")
	refused(h.submit(NoteSeenCommand.new("")), "BAD_KEY", "an empty key", "key")
	refused(h.submit(NoteSeenCommand.new("Leaflet")), "BAD_KEY", "a capital letter", "key")
	refused(h.submit(NoteSeenCommand.new("isp leaflet")), "BAD_KEY", "a space", "key")
	equal((firm(h)["seen"] as Dictionary).size(), 2, "refused keys are not kept")


func test_store_the_old_router() -> void:
	var h: GameHost = host()
	refused(h.submit(StoreDeviceCommand.new("switch")), "NOT_STORABLE", "the switch")
	refused(h.submit(StoreDeviceCommand.new("pc9")), "NOT_STORABLE", "something that does not exist")
	cable(h, "router/eth0", "switch/3")
	refused(h.submit(StoreDeviceCommand.new("router")), "HAS_CABLE", "the router with a cable in it")
	unplug(h, "router/eth0")
	check(bool(h.submit(StoreDeviceCommand.new("router"))["ok"]), "stored")
	equal(device(h, "router")["stored"], true, "the state says so")
	refused(h.submit(StoreDeviceCommand.new("router")), "ALREADY_STORED", "storing it twice")
	refused(cable(h, "router/eth0", "switch/3"), "UNKNOWN_PORT", "a cable into the router on the shelf")
	refused(router(h, "eth0", "192.168.1.1"), "UNKNOWN_PORT", "an address for the router on the shelf")


func test_reset_goes_back_to_day_zero() -> void:
	var h: GameHost = host()
	online(h)
	h.submit(StoreDeviceCommand.new("router"))
	h.submit(NoteSeenCommand.new("leaflet"))
	ping(h, "pc1", "stadsnat.example")
	equal(firm(h)["online"], [true, true, true, true], "everything was done")
	check(bool(h.submit(ResetCommand.new())["ok"]), "reset")
	equal(h.get_state(), host().get_state(), "the state is the one a new game starts with")
	online(h, "bas", "auto")
	equal(device(h, "router5")["wan"]["ip"], "203.0.113.100", "the ISP starts over with its addresses too")
