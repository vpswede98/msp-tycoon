extends "res://tests/case.gd"
## The dark card between two evenings: those who pay on the same day are named in one line.

const DAYS: Dictionary = {"paid": "{who} has paid. {amount}.", "paid_many": "{who} have paid. {amount} altogether."}


func _lines(events: Array, days: int, today: int) -> Array[String]:
	var letters: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json")) as Dictionary
	return DayCard.lines({"firm": {"day": today, "date": {"text": "Today"}}}, {"ok": true, "days": days, "events": events}, DAYS, letters)


func _paid(who: String, day: int, amount: int) -> Dictionary:
	return {"type": "paid", "day": day, "customer": who, "amount": amount}


func test_one_who_pays_has_a_line_alone() -> void:
	var lines: Array[String] = _lines([_paid("micke", 10, 199)], 1, 10)
	equal(lines.size(), 2, "the date and one line")
	check(lines[1].contains(" has paid. 199"), lines[1])


func test_three_on_a_day_share_a_line() -> void:
	var lines: Array[String] = _lines([_paid("micke", 10, 199), _paid("gittan", 10, 349), _paid("zeb", 10, 100)], 1, 10)
	equal(lines.size(), 2, "the date and one line")
	check(lines[1].contains(" and ") and lines[1].contains(", "), lines[1])
	check(lines[1].contains("648"), "the sum of all three: " + lines[1])


func test_different_days_are_kept_apart() -> void:
	var lines: Array[String] = _lines([_paid("micke", 8, 199), _paid("gittan", 9, 349), _paid("zeb", 9, 100)], 3, 10)
	equal(lines.size(), 3, "the date, one alone and two together")
	check(lines[2].contains("449"), lines[2])


## Money that has gone since last time: how much, and for what.
func test_what_was_drawn_is_named() -> void:
	var days: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/days.json")) as Dictionary
	var letters: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json")) as Dictionary
	var state: Dictionary = {"firm": {"day": 14, "date": {"text": "Today"}}}
	var fibre: Array[String] = DayCard.lines(state, {"ok": true, "days": 1, "events": [{"type": "fibre_installed", "day": 14, "amount": 995, "lent": 0}]}, days, letters)
	check("\n".join(fibre).contains("995") and "\n".join(fibre).contains("connection fee"), "\n".join(fibre))
	var bills: Array[String] = DayCard.lines(state, {"ok": true, "days": 1, "events": [{"type": "bill", "day": 14, "amount": 399, "lent": 0},
			{"type": "extra_bill", "day": 14, "amount": 60, "lent": 0}, {"type": "electricity", "day": 14, "amount": 200, "lent": 0}]}, days, letters)
	var text: String = "\n".join(bills).replace(char(0xa0), " ")
	for part: String in ["659", "399 kr for the fibre", "60 kr for the second address", "200 kr for the electricity"]:
		check(text.contains(part), part + " in: " + text)


## The clinic's two invoices and the mails that came meanwhile, as they are after the first job there.
func test_eva_pays_two_invoices_and_two_have_written() -> void:
	var events: Array = [{"type": "clinic_paid", "day": 30, "amount": 900, "kind": "visit"}, {"type": "clinic_paid", "day": 30, "amount": 4800, "kind": "job"},
			{"type": "asked_eva", "day": 30}, {"type": "asked_gittan", "day": 30}]
	equal(_lines(events, 2, 30), ["Today", "Eva has paid both invoices. %s, in the cash book." % PaperTheme.kr(5700), "There are new mails from Eva and Gittan."] as Array[String], "two lines")
	equal(_lines([events[0], events[2]], 2, 30), ["Today", "Eva has paid. %s, in the cash book." % PaperTheme.kr(900), "There is a new mail from Eva."] as Array[String], "one of each")


## Whoever comes back after the 25th reads one line about it. On the evening itself every part has its own.
func test_a_month_that_was_added_up_meanwhile_is_one_line() -> void:
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/days.json")) as Dictionary
	var letters: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json")) as Dictionary
	var events: Array = [_paid("micke", 28, 199), _paid("gittan", 28, 349), {"type": "bill", "day": 28, "amount": 495, "lent": 0}, {"type": "electricity", "day": 28, "amount": 180, "lent": 0},
			{"type": "clinic_paid", "day": 28, "amount": 1900, "kind": "month"}, {"type": "school_paid", "day": 28, "amount": 900, "for": "the room"}, {"type": "rent", "day": 28, "amount": 1600}, {"type": "month_closed", "day": 28}]
	var firm: Dictionary = {"day": 29, "date": {"text": "Today"}, "months": [{"day": 28, "month": "February", "in": 2448, "out": 675}]}
	var later: Array[String] = DayCard.lines({"firm": firm}, {"ok": true, "days": 3, "events": events}, words, letters)
	equal(later.size(), 2, "the date and one line: " + str(later))
	check(later[-1].contains("February is added up") and later[-1].contains(PaperTheme.kr(2448)), later[-1])
	events.append({"type": "not_paid", "day": 28, "customer": "zeb"})
	equal(DayCard.lines({"firm": firm}, {"ok": true, "days": 3, "events": events}, words, letters).size(), 3, "who did not pay is still named")
	firm["day"] = 28
	equal(DayCard.lines({"firm": firm}, {"ok": true, "days": 3, "events": events}, words, letters).size(), 3, "also on the evening itself, when the clinic pays by the month")
	events = events.filter(func(event: Dictionary) -> bool: return str(event["type"]) != "clinic_paid")
	equal(DayCard.lines({"firm": firm}, {"ok": true, "days": 3, "events": events}, words, letters).size(), 7, "before the clinic nothing is left out")


## "there." stood on a line of its own on a wide screen.
func test_no_word_is_left_alone_on_a_line() -> void:
	var said: String = "Friday 3 October\nDatorhallen has delivered to the clinic. What you ordered is in the cupboard.\nThere is a new mail from Zeb."
	var kept: String = DayCard.kept_together(said)
	equal(kept.replace("\u00a0", " "), said, "every word is there")
	var lines: PackedStringArray = kept.split("\n")
	equal(lines[0], "Friday 3 October", "a short line is left as it is")
	check(lines[1].ends_with(" in\u00a0the\u00a0cupboard."), "the last three go together: " + lines[1])
	equal(DayCard.kept_together(""), "", "nothing is still nothing")


## The night the computers updated by themselves and a place that is still undecided both point to the list on the wall. One of them is enough.
func test_the_list_on_the_wall_is_named_once() -> void:
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/days.json")) as Dictionary
	var firm: Dictionary = {"day": 40, "date": {"text": "Today"}, "care": {"stage": Care.REST}}
	var waits: Dictionary = {"type": "errands_wait", "day": 40, "needs_player": true}
	var alone: Array[String] = DayCard.lines({"firm": firm}, {"ok": true, "days": 1, "events": [waits]}, words, {})
	check(alone.size() == 2 and alone[1].contains("The list on the wall"), "alone it says where to look: " + str(alone))
	var both: Array[String] = DayCard.lines({"firm": firm}, {"ok": true, "days": 1, "events": [waits, {"type": "updates_ran", "day": 40, "needs_player": true}]}, words, {})
	check(both.size() == 2 and both[1].contains("The planned updates have run"), "together the night that ran says it: " + str(both))
	firm["care"] = {"stage": Care.PAPERS}
	check(DayCard.lines({"firm": firm}, {"ok": true, "days": 1, "events": [waits]}, words, {})[1].contains("hooks"), "and before the updates it is about the hooks")
