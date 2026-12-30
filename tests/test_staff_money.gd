extends "res://tests/case_errands.gd"
## What somebody costs and brings, notice, and that nobody is ruined without a warning.


func hired_and_paid(who: String, contract: String, money: Array) -> GameHost:
	var h: GameHost = with(who, money)
	sent(h, ["page", "what", "try_all", "vouch", "copier"], "time", "480")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	does(h, SayCommand.new("agneta", contract))
	return h


func to_the_25th(h: GameHost) -> Array:
	var out: Array = []
	while true:
		out.append_array(h._sim.end_day(int(firm(h)["day"]) + 1))
		if int(firm(h)["date"]["day"]) == 25:
			return out
	return out


func test_it_pays_but_not_at_once() -> void:
	var h: GameHost = hired_and_paid("kent_ove", "month", [20000, 0])
	to_the_25th(h)
	var months: Array = []
	for month: int in 5:
		var before: int = _with_loan(h)
		to_the_25th(h)
		months.append(_from_staff(h))
		check(before != _with_loan(h), "something moves")
	check(int(months[0]) < 0, "the first whole month costs more than it brings: " + str(months))
	check(int(months[-1]) > 1000 and int(months[-1]) < 4000, "after some months it is worth it, and no gold mine: " + str(months))
	for at: int in range(1, months.size()):
		# A month with holidays or a short one has fewer days that customers pay for, so one can be weaker than the one before it.
		check(int(months[at]) >= int(months[at - 1]) - 1500, "it gets better: " + str(months))


func _with_loan(h: GameHost) -> int:
	return int(firm(h)["money"]) - int(firm(h)["loan"])


## What the last month brought and cost because of somebody who works here.
func _from_staff(h: GameHost) -> int:
	var sum: int = 0
	var day: int = int(firm(h)["day"])
	for line: Dictionary in firm(h)["book"]:
		if int(line["day"]) == day and (str(line["text"]).contains("Kent-Ove") or str(line["text"]).contains("Fallåsskolan")):
			sum += int(line["amount"])
	return sum


func test_poor_is_warned_before() -> void:
	var h: GameHost = hired_and_paid("malin", "month", [320, 0])
	to_the_25th(h)
	# A whole month's pay, and nothing in the account.
	h._sim.firm.money = 0
	h._sim.firm.school.contract = "each"
	var events: Array = to_the_25th(h)
	var order: Array = events.map(func(event: Dictionary) -> String: return str(event["type"]))
	check(order.has("pay_is_short") and order.find("pay_is_short") < order.find("salary"), "Jocke says so before the 25th")
	check(int(firm(h)["money"]) >= 0, "and lends what is missing")
	does(h, SetHoursCommand.new(5))
	refused(h.submit(SetHoursCommand.new(7)), "BAD_VALUE", "five or ten", "hours")
	equal(staff(h)["pay_each_month"], 3675, "half the pay")


func test_notice() -> void:
	var h: GameHost = hired_and_paid("dragan", "month", [20000, 0])
	var reply: Dictionary = does(h, GiveNoticeCommand.new())
	check(str(reply["text"]).contains("in time"), "he says what he thinks")
	refused(h.submit(GiveNoticeCommand.new()), "NOT_NOW", "once")
	var day: int = int(firm(h)["day"])
	var events: Array = h._sim.end_day(day + 31)
	check(events.any(func(event: Dictionary) -> bool: return str(event["type"]) == "salary"), "he is paid while he works")
	equal([staff(h)["hired"], staff(h)["was"], s(h)["contract"]], ["", ["dragan"], "each"], "a month later he is gone, and the school pays each time")
	reloaded(h)
	to_the_25th(h)
	equal(int(h._sim.firm.staff.earned), 0, "the last days are paid too")


func test_a_month_from_the_start_loads() -> void:
	var h: GameHost = hired_and_paid("kent_ove", "each", [320, 0])
	to_the_25th(h)
	reloaded(h)
	var bad: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	bad["firm"]["staff"]["hired"] = "jocke"
	check(not host().load_save(bad), "nobody else can be hired")
	bad = JSON.parse_string(JSON.stringify(h.to_save()))
	bad["firm"].erase("staff")
	check(not host().load_save(bad), "half of it is missing")
