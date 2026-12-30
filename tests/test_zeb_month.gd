extends "res://tests/case_zeb.gd"
## Zeb's calls count in the month as his pay does, every place says the same sum, and the warning about somebody's pay never counts on a
## call that has not been done.


func to_the_25th(h: GameHost) -> Array:
	var out: Array = []
	h._sim.firm.zeb.ring_day = -1  # he waits by a telephone that nobody answers otherwise, and that is paid as well
	while true:
		out.append_array(h._sim.end_day(int(firm(h)["day"]) + 1))
		if int(firm(h)["date"]["day"]) == 25:
			return out
	return out


func _json(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


func _sum(lines: Array, kinds: Array) -> int:
	return lines.filter(func(line: Dictionary) -> bool: return kinds.has(str(line["kind"]))).reduce(func(all: int, line: Dictionary) -> int: return all + int(line["amount"]), 0)


## Some calls, and the 25th.
func paid(id: String = "sewing") -> GameHost:
	var h: GameHost = on_phone(id)
	solve(h, WAYS[id][0])
	does(h, HangUpZebCommand.new("done"))
	return h


func test_his_calls_are_in_the_month() -> void:
	var h: GameHost = paid()
	var owed: int = (h._sim.firm.zeb.owed as Array).reduce(func(all: int, one: Dictionary) -> int: return all + int(one["amount"]), 0)
	var pay: int = Zeb.cost_of(h._sim.firm.zeb.worked)
	check(owed > pay and pay > 0, "%d for the customers, %d for him" % [owed, pay])
	equal(Zeb.known_now(h._sim.firm.zeb), owed - pay + _parts(h), "that much is known before the 25th")
	to_the_25th(h)
	var month: Dictionary = (firm(h)["months"] as Array)[-1]
	equal(Zeb.part_of(month), owed - pay, "and it is in the sum of the month")
	equal([int(month["in"]), int(month["out"])], [_sum(month["lines"], ["in"]), -_sum(month["lines"], ["out"])], "which is the sum of its lines")
	var today: int = int(firm(h)["day"])
	for line: Dictionary in month["lines"]:
		check((firm(h)["book"] as Array).any(func(one: Dictionary) -> bool: return one["text"] == line["text"] and int(one["amount"]) == int(line["amount"]) and int(one["day"]) <= today), "it is in the cash book: " + str(line["text"]))


func _parts(h: GameHost) -> int:
	var out: int = 0
	for one: Dictionary in h._sim.firm.zeb.owed:
		for part: Dictionary in one["parts"]:
			out += int(part["price"])
	return out


## The page, the card for the day, Jocke and the note about hiring.
func test_the_same_number_everywhere() -> void:
	var h: GameHost = paid()
	var events: Array = to_the_25th(h)
	h._rest = {}
	var state: Dictionary = h.get_state()
	var month: Dictionary = (state["firm"]["months"] as Array)[-1]
	var left: int = int(month["in"]) - int(month["out"])
	var card: String = "\n".join(PackedStringArray(DayCard.lines(state, {"ok": true, "days": 2, "events": events}, _json("days"), _json("letters"))))
	check(card.contains(PaperTheme.kr(int(month["in"]))) and card.contains(PaperTheme.kr(int(month["out"]))), "the card: " + card)
	equal(card.contains(" short"), left < 0, "it only says short when it was")
	var jocke: Dictionary = SiteLines.values(state, {}, "quiet_garage")
	equal([jocke["month_in"], jocke["month_out"], jocke["month_left"]], [PaperTheme.kr(int(month["in"])), PaperTheme.kr(int(month["out"])), PaperTheme.kr(absi(left))], "Jocke")
	check(str(Staff.costs(h._sim)["somebody"]).contains(SchoolWork.kr(absi(left)) + " kr " + ("more than it paid" if left >= 0 else "more than it got")), "the note about hiring: " + str(Staff.costs(h._sim)["somebody"]))
	var page: int = MonthSheet.paid_once(month)
	equal(page, _sum((month["lines"] as Array).filter(func(line: Dictionary) -> bool: return line.has("work")), ["once"]), "what is paid once is apart")


## A box that stays at a customer's is paid for by the customer, as he says on the phone.
func test_the_customer_pays_for_the_box() -> void:
	var h: GameHost = on_phone("two")
	solve(h, WAYS["two"][2])
	does(h, HangUpZebCommand.new("done"))
	var price: int = int(h._sim.firm.item_info("s8")["price"])
	to_the_25th(h)
	var lines: Array = (firm(h)["book"] as Array).filter(func(line: Dictionary) -> bool: return str(line["text"]).contains("Tallnet S8") and str(line["text"]).contains("Lundins Bageri"))
	equal(lines.map(func(line: Dictionary) -> int: return int(line["amount"])), [-price, price], "it is bought, and it is paid for: %s" % [lines])


## Saved and loaded between the call and the 25th, on the 25th and after it: the box is paid for once.
func test_the_box_is_paid_for_once() -> void:
	var h: GameHost = on_phone("two")
	solve(h, WAYS["two"][2])
	does(h, HangUpZebCommand.new("done"))
	h = reloaded(h)
	for month: int in 2:
		while true:
			h._sim.end_day(int(firm(h)["day"]) + 1)
			h._rest = {}
			h = reloaded(h)
			if int(firm(h)["date"]["day"]) == 25:
				break
	var paid_for: Array = (firm(h)["book"] as Array).filter(func(line: Dictionary) -> bool: return str(line["text"]).contains("Tallnet S8") and str(line["text"]).contains("Lundins Bageri") and int(line["amount"]) > 0)
	equal(paid_for.size(), 1, "once, over two months: %s" % [paid_for])


## A save from the middle of August: his calls are still owed. The months that are closed keep their sums.
func test_a_save_from_before() -> void:
	var h: GameHost = paid("driving")
	# As a month was closed before: his pay in the sum, his calls beside it.
	var pay_line: String = str(Zeb.file()["book"]["pay"]).format({"month": "July", "hours": "2"})
	var old: Dictionary = {"day": int(firm(h)["day"]) - 20, "month": "July", "in": 3000, "out": 3208, "lines": [{"text": "Micke, July", "amount": 3000, "kind": "in"}, {"text": "The rent", "amount": -3000, "kind": "out"},
			{"text": pay_line, "amount": -208, "kind": "out"}, {"text": "Blomsterhuset, Zeb, 2 h as agreed", "amount": 520, "kind": "once", "work": "by the hour"}]}
	h._sim.firm._months.append(old)
	equal(Zeb.part_of(old), -208, "only his pay was in that sum")
	var save: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	var later: GameHost = host()
	check(later.load_save(save), "it loads")
	to_the_25th(later)
	var months: Array = firm(later)["months"]
	equal([int(months[-2]["in"]), int(months[-2]["out"])], [3000, 3208], "a closed month is as it was")
	check(Zeb.part_of(months[-1]) > 0, "and the next one has his calls")


## What the warning reckons with is what is known now, and never a call that has not been done.
func test_the_warning_counts_what_is_known() -> void:
	var h: GameHost = paid("driving")
	var staff_of: Staff = h._sim.firm.staff
	var bill: int = OutWork._bill_day_from(h._sim.firm, h._sim.firm.day + 1)
	var known: int = Zeb.known_now(h._sim.firm.zeb)
	var before: int = staff_of.money_on(h._sim.firm, bill)
	# The month after his last call: last month was good, and nobody owes for anything.
	to_the_25th(h)
	h._sim.firm.zeb.owed = []
	h._sim.firm.zeb.worked = 0
	var month: Dictionary = h._sim.firm._months[-1]
	var rest_of_it: int = int(month["in"]) - int(month["out"]) - Zeb.part_of(month)
	equal(staff_of.money_on(h._sim.firm, bill + 30), h._sim.firm.money + rest_of_it, "last month's calls are not counted on again")
	check(Zeb.part_of(month) > 0 and known > 0 and before != 0, "though they were worth something")


## Somebody works here, the account is too short for the pay, and what customers owe for Zeb's calls covers it. One krona less, and it does not.
func test_short_and_covered() -> void:
	var start: GameHost = _with_staff()
	# The evening before the day the warning comes.
	var warns: int = int(Staff.value("warns_before"))
	while OutWork._bill_day_from(start._sim.firm, start._sim.firm.day + 1) - (start._sim.firm.day + 1) != warns:
		start._sim.end_day(start._sim.firm.day + 1)
	var save: String = JSON.stringify(start.to_save())
	var probe: GameHost = _loaded(save)
	probe._sim.firm.money = 0
	var found: Dictionary = _warning(probe._sim.end_day(probe._sim.firm.day + 1))
	check(not found.is_empty(), "with nothing in the account he warns")
	var base: int = probe._sim.firm.staff.money_on(probe._sim.firm, OutWork._bill_day_from(probe._sim.firm, probe._sim.firm.day))
	for short_by: int in [0, 1]:
		var h: GameHost = _loaded(save)
		h._sim.firm.money = int(found["pay"]) - base - 1000
		h._sim.firm.zeb.stage = Zeb.WORKS
		h._sim.firm.zeb.owed = [{"id": "florist", "halves": 4, "amount": 1000 - short_by, "parts": []}]
		equal(_warning(h._sim.end_day(h._sim.firm.day + 1)).is_empty(), short_by == 0, "the calls %s" % ["cover it", "do not quite"][short_by])


func _warning(events: Array) -> Dictionary:
	for event: Dictionary in events:
		if str(event["type"]) == "pay_is_short":
			return event
	return {}


func _loaded(save: String) -> GameHost:
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(save) as Dictionary), "it loads")
	return h


func _with_staff() -> GameHost:
	Zeb.forced = 1
	var h: GameHost = with("malin", [20000, 0])
	sent(h, ["page", "what", "try_all", "vouch", "copier"], "time", "480")
	home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
	does(h, SayCommand.new("agneta", "month"))
	to_the_25th(h)
	return h
