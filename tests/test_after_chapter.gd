extends "res://tests/case_night.gd"
## From the night without power to three months later: no two evenings in a row begin with nothing
## new, whether the player does what is asked for or leaves all of it, and every month has its page.


func test_every_job_done() -> void:
	OutWork.forced = 0  # chapter 1 by itself
	var seen: PackedStringArray = _play(true)
	check(seen.has("micke_more") and seen.has("tomas_moved") and seen.has("month_page"), str(seen))
	OutWork.forced = -1


func test_every_job_left() -> void:
	OutWork.forced = 0  # chapter 1 by itself
	var seen: PackedStringArray = _play(false)
	check(seen.has("micke_more") and seen.has("month_page"), str(seen))
	OutWork.forced = -1


## The morning after, with what Micke and Tomas ask for still to come.
func _morning() -> GameHost:
	var h: GameHost = woken()
	to_morning(h, "the night")
	var saved: Dictionary = h.to_save()
	saved["firm"]["customers"]["micke"].merge({"wish_day": int(firm(h)["day"]) + 4, "granted": {}}, true)
	saved["firm"]["customers"]["tomas"]["granted"] = {}
	check(h.load_save(saved), "loads")
	return h


## The big button every time: until there is something to do again. It is pressed as the calendar presses it, without a day, because only then is it known that a job was
## left, and the next way home leads past it. See EndDayCommand.rest().
func _play(work: bool) -> PackedStringArray:
	var h: GameHost = _morning()
	var until: int = int(firm(h)["day"]) + 95
	var steps := PackedStringArray()
	var nothing: int = 0
	var pages: int = 0
	while int(firm(h)["day"]) < until and steps.size() < 60:
		var now: String = step(h)
		steps.append(now)
		if now == "month_page":
			pages += 1
			equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "cashbook"}, "it points at the page")
			var line: String = FriendLines.new(h.get_state(), _json("friend"), _json("isp"), _json("letters")).step(now, "say")
			check(line != "" and not line.contains("{"), line)
			does(h, NoteSeenCommand.new(Guide.page_key(h.get_state())))
			check(step(h) != "month_page", "read once is enough")
		elif work and now == "micke_more":
			h._sim.firm.customers.note_worked("micke", int(firm(h)["day"]), true)
		elif work and now == "tomas_moved":
			h._sim.firm.customers.note_worked("tomas", int(firm(h)["day"]), true)
		var reply: Dictionary = does(h, EndDayCommand.new())
		var new_things: Array = types(reply).filter(func(type: String) -> bool: return EndDayCommand.NEEDS_PLAYER.has(type))
		nothing = nothing + 1 if new_things.is_empty() and step(h) == now else 0
		check(nothing < 2, "day %d: %d evenings in a row with nothing new, at %s" % [firm(h)["day"], nothing, now])
	check(steps.size() < 12, "%d evenings in three months: %s" % [steps.size(), steps])
	equal(pages, 3, "a page for each month")
	return steps


func _json(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


func test_the_page_says_how_the_month_went() -> void:
	var h: GameHost = woken()
	to_morning(h, "the night")
	while step(h) != "month_page":
		does(h, EndDayCommand.new(int(firm(h)["rest"]["day"])))
	var state: Dictionary = h.get_state()
	var months: Array = state["firm"]["months"]
	months[-1].merge({"in": 1500, "out": 500}, true)
	months[-2].merge({"in": 1400, "out": 500, "month": "April"}, true)
	equal([Guide.month_page_values(state)["about"], Guide.month_page_values(state)["month_more"]], ["up", "100\u00a0kr"], "up")
	months[-2]["in"] = 1600
	equal(Guide.month_page_values(state)["about"], "down", "down")
	months[-2]["in"] = 1500
	equal(Guide.month_page_values(state)["about"], "same", "same")
	months[-1]["out"] = 1501
	equal(Guide.month_page_values(state)["about"], "red", "red")
	months[-1]["not_paid"] = ["zeb"]
	var line: String = FriendLines.new(state, _json("friend"), _json("isp"), _json("letters")).step("month_page", "say")
	check(line.contains("Zeb didn't pay"), line)


## Somebody who could not get in on the 25th does not pay, and the page knows who, also after loading.
func test_somebody_did_not_pay() -> void:
	var h: GameHost = woken()
	to_morning(h, "the night")
	does(h, SetMachinePowerCommand.new(machine_id(h, "zeb"), false))
	for i: int in 40:
		does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
		if int(firm(h)["months"][-1]["day"]) == int(firm(h)["day"]):
			break
	equal(firm(h)["months"][-1].get("not_paid", []), ["zeb"], "he did not")
	again(h, "with a month that somebody did not pay")


## What was left unread some days ago is not brought up when something new has been read.
func test_the_mail_that_waits() -> void:
	var old: Dictionary = {"id": "a", "day": 100, "unread": true, "from": "Zeb"}
	var new: Dictionary = {"id": "b", "day": 111, "unread": true, "from": "Micke Sandin"}
	equal(FirmMail.waiting([old, new])["id"], "b", "the newest first")
	new["unread"] = false
	equal(FirmMail.waiting([old, new]), {}, "and then nothing waits")
	old["day"] = 111
	equal(FirmMail.waiting([old, new])["id"], "a", "but one from the same day does")


## March: the 25th falls on an evening with other work. The page is still brought up, and a player who
## always goes home at once is there that evening too.
func test_every_month_of_the_first_part_has_its_page() -> void:
	var h: GameHost = at("gittan")
	var saved: Dictionary = h.to_save()
	saved["jobs"] = [true, true, true]
	saved["firm"]["online"] = [true, true, true, true]
	(saved["firm"]["seen"] as Array).append("mail_reply_15")
	check(h.load_save(saved), "loads")
	for i: int in 40:
		if not (firm(h)["months"] as Array).is_empty():
			break
		does(h, EndDayCommand.new())
	var month: Dictionary = firm(h)["months"][-1]
	equal([month["day"], firm(h)["date"]["day"]], [firm(h)["day"], 25], "back on the 25th")
	check(Guide.is_page_new(h.get_state()), "its page is new")
	if step(h) != "month_page":
		check(not Guide.is_idle(step(h)), "only work goes before it: " + step(h))
	does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
	check(Guide.is_page_new(h.get_state()), "and it is still there the next evening")
	does(h, NoteSeenCommand.new(Guide.page_key(h.get_state())))
	check(not Guide.is_page_new(h.get_state()), "until it is read")
