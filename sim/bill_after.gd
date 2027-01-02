class_name BillAfter
extends RefCounted
## What comes of the two bills: the mornings without a copy and the evening he stands in the door, what became of the piles on 12 March, the customer who takes his copy
## elsewhere, and the evening in April when his wife sits down with her pencil. See Bill.

const NO_COPY: PackedStringArray = ["no_copy", "no_copy_again"]


# ---------------------------------------------------------------------------
# His machine is off

## The morning after a night with or without a copy. Whoever says nothing for three nights lets Jocke say it.
static func night(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	var its: Dictionary = Bill.of(firm)
	if not Bill.is_off(sim):
		if int(its["off"]) > 0:
			its["off"] = 0
			_write(firm, "copy_back")
			out.append({"type": "bill_copy_back", "day": firm.day})
		return
	its["off"] += 1
	if int(its["off"]) > NO_COPY.size():
		_write(firm, "heard")
		its["stage"] = Bill.DOOR
		out.append(Bill._event(firm, "bill_heard"))
		return
	_write(firm, NO_COPY[int(its["off"]) - 1])
	its.merge({"asks": true, "why": "copy"}, true)
	out.append(Bill._event(firm, "bill_no_copy"))


static func _write(firm: Firm, id: String, lines: Array = []) -> void:
	var words: Dictionary = Bill.words()["mails"][id]
	var text: Array = (lines if not lines.is_empty() else words["lines"] as Array).map(func(line: String) -> String: return Bill.fill(firm, line))
	(Bill.of(firm)["mails"] as Array).append({"id": id, "day": firm.day, "at": GameDate.minutes_of(str(words["time"])), "lines": text, "replied": -1})


static func can_reply(sim: NetworkSim) -> bool:
	return Bill.is_open(sim.firm) and int(Bill.of(sim.firm)["off"]) > 0 and not bool(Bill.of(sim.firm)["wrote"]) and Bill.is_off(sim)


static func check_reply(sim: NetworkSim) -> Dictionary:
	return NetCommand.accept() if can_reply(sim) else Bill.refuse(sim, "MAIL_NEEDS_NONE")


## He gets to know what it is about, and comes the same evening.
static func reply(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	(Bill.of(firm)["mails"] as Array)[-1]["replied"] = firm.clock
	firm.clock = maxi(firm.clock, GameDate.minutes_of(str(Bill.value("door_at"))))
	Bill.of(firm).merge({"wrote": true, "stage": Bill.DOOR, "asks": false, "on_phone": false}, true)
	return {}


## He stands in the door. `line` is "" to hear him, and "take" to take the money.
static func check_door(sim: NetworkSim, line: String) -> Dictionary:
	if not Bill.is_on(sim.firm) or str(Bill.of(sim.firm)["stage"]) != Bill.DOOR:
		return Bill.refuse(sim, "BILL_NOT_HERE")
	if sim.place != OutWork.OFFICE:
		return Bill.refuse(sim, "BILL_AT_OFFICE")
	return NetCommand.accept() if line == ("take" if bool(Bill.of(sim.firm)["on_phone"]) else "") else Bill.refuse(sim, "UNKNOWN_LINE", {}, "line")


static func door(sim: NetworkSim, line: String) -> Dictionary:
	var firm: Firm = sim.firm
	var texts: Dictionary = Bill.words()["door"]
	if line == "":
		Bill.of(firm)["on_phone"] = true
		firm.clock = maxi(firm.clock, GameDate.minutes_of(str(Bill.value("door_at"))))
		return {"says": (texts["tomas"] as Array).map(func(text: String) -> Dictionary: return {"who": Customers.TOMAS, "text": Bill.fill(firm, text)})}
	Bill.pay(firm)
	Bill._end(firm, Bill.OFF)
	return {"says": [{"who": Customers.TOMAS, "text": Bill.fill(firm, str(texts["take"]["answer"]))}]}


# ---------------------------------------------------------------------------
# The weeks after

static func _writes_on(firm: Firm) -> int:
	var its: Dictionary = Bill.of(firm)
	if str(its["way"]) != Bill.BAG or (its["mails"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == "after"):
		return -1
	return GameDate.working_day_from(maxi(Bill.date("writes"), GameDate.add_working_days(int(its["settled"]), int(Bill.value("writes_after")))))


## Whether his wife has anything to call about in April. Whoever has moved his copy elsewhere has nothing more to do with us.
static func _she_calls(its: Dictionary) -> bool:
	return str(its["wife"]) == "" and str(its["way"]) != Bill.OFF and str(its["stage"]) in [Bill.OPEN, Bill.OVER]


static func waiting(firm: Firm) -> Array[Dictionary]:
	var its: Dictionary = Bill.of(firm)
	var texts: Dictionary = Bill.words()["calendar"]
	var out: Array[Dictionary] = []
	if _writes_on(firm) > firm.day:
		out.append({"day": _writes_on(firm), "text": str(texts["after"]), "unforeseen": true, "then": -1})
	if _she_calls(its):
		out.append({"day": GameDate.working_day_from(maxi(firm.day + 1, Bill.date("solveig"))), "text": str(texts["solveig"]), "unforeseen": true})
	elif str(its["wife"]) == "calls":
		out.append({"day": GameDate.working_day_from(firm.day + 1), "text": str(texts["solveig"]), "unforeseen": true})
		if int(its["wife_tries"]) + 1 >= int(Bill.value("solveig_most")):
			out[-1]["then"] = -1  # she writes instead, and a mail is no evening of its own
	return out


static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if not Bill.is_on(firm):
		return
	var its: Dictionary = Bill.of(firm)
	if _writes_on(firm) == firm.day:
		_write(firm, "after", _became(sim))
		out.append({"type": "bill_after", "day": firm.day})
	if str(its["way"]) == Bill.OFF and firm.day >= Bill.date("leaves") and not Bill.has_left(firm):
		_write(firm, "leaving")
		firm.customers.of(Customers.TOMAS)["left"] = true
		out.append({"type": "bill_left", "day": firm.day})
	if str(its["way"]) == Bill.OFF and firm.day == Bill.date("gittan"):
		out.append({"type": "bill_gittan", "day": firm.day})
	if not GameDate.is_working_day(firm.day):
		return
	match str(its["wife"]):
		"":
			if _she_calls(its) and firm.day >= Bill.date("solveig") and Bill.is_free(sim):
				its["wife"] = "calls"
				its["asks"] = false
				out.append(Bill._event(firm, "bill_wife"))
		"calls":
			its["wife_tries"] += 1
			if int(its["wife_tries"]) >= int(Bill.value("solveig_most")):
				_write(firm, "solveig" if int(its["settled"]) < 0 else "solveig_bag")
				_she_is_done(firm)
				out.append({"type": "bill_wife_wrote", "day": firm.day})
			else:
				out.append(Bill._event(firm, "bill_wife_again"))
		"asks":
			_she_is_done(firm)  # somebody hung up on her


## What he writes on 12 March: a line for each thing that waited and cost him something, and the last one about the copy.
static func _became(sim: NetworkSim) -> Array:
	var its: Dictionary = Bill.of(sim.firm)
	var texts: Dictionary = Bill.words()["after"]
	var keys: Array = (its["waited"] as Array).duplicate()
	if (its["his"] as Array).has(BillBag.HERS):
		keys.append(BillBag.HERS)
	if int(its["invoice"]) > 0:
		keys.append("invoice" if BillBag.helps(sim.firm) else "invoice_late")
	elif BillBag.is_closed(sim.firm):
		keys.append("office_closed")
	else:
		keys.append("office" if (its["his"] as Array).has(BillBag.OFFICE) else "office_open")
	if (its["waited"] as Array).is_empty():
		keys.push_front("nothing")
	var no_trouble: bool = (sim.firm.customers.of(Customers.TOMAS)["trouble"] as Dictionary).is_empty()
	keys.append("copy" if no_trouble and Bill.machine(sim) != null and not Bill.is_off(sim) else "no_copy")
	return keys.map(func(key: String) -> String: return str(texts[key])) + [str(Bill.value("names")["his_name"])]


# ---------------------------------------------------------------------------
# His wife

## What she wants to know.
static func _her_topic(firm: Firm) -> String:
	var its: Dictionary = Bill.of(firm)
	if str(its["way"]) == Bill.BAG:
		return "in_order" if (its["waited"] as Array).is_empty() else "waited"
	return "let_go" if str(its["way"]) == Bill.LET_GO else "nothing"


## What the player can answer her.
static func answers(firm: Firm) -> Array:
	return {"in_order": ["good"], "waited": ["me", "both"], "let_go": ["yes", "no"], "nothing": ["thought", "wondered"]}[_her_topic(firm)]


static func wife(sim: NetworkSim, line: String) -> Dictionary:
	var firm: Firm = sim.firm
	var its: Dictionary = Bill.of(firm)
	var texts: Dictionary = Bill.words()["call"][Bill.WIFE]
	if line == "":
		its["wife"] = "asks"
		firm.clock = maxi(firm.clock, GameDate.minutes_of(str(Bill.value("solveig_at"))))
		var what: String = ""
		for id: String in Bill.value("asks_about"):
			if what == "" and (its["waited"] as Array).has(id):
				what = str(Bill.words()["call"]["solveig_what"][id])
		var reminder: String = Bill.fill(firm, str(texts["has_reminder" if int(its["reminded"]) >= 0 else "no_reminder"]))
		return {"says": [{"who": Bill.WIFE, "text": Bill.fill(firm, str(texts["pick_up"]["answer"]) + str(texts[_her_topic(firm)]["answer"]), {"what": what, "reminder": reminder})}], "over": false}
	its["wife_said"] = line
	var says: Array = [{"who": Bill.WIFE, "text": Bill.fill(firm, str(texts[line]["answer"]))}]
	_she_is_done(firm)
	return {"says": says, "over": true}


## All of it is paid the same day.
static func _she_is_done(firm: Firm) -> void:
	var its: Dictionary = Bill.of(firm)
	its["wife"] = "done"
	if int(its["settled"]) < 0:
		Bill.pay(firm)
	if str(its["stage"]) != Bill.OVER:
		Bill._end(firm, Bill.APRIL)


# ---------------------------------------------------------------------------

## What has come by mail, for the state: as SpringJob.mails_text() has it, with "reply" when he can be told what it is about and "sent" when he has been.
static func mails_text(firm: Firm) -> Array:
	var out: Array = []
	var texts: Dictionary = Bill.words()
	var answer: Dictionary = texts["reply"]
	for one: Dictionary in Bill.of(firm)["mails"]:
		var words: Dictionary = texts["mails"][one["id"]]
		out.append({"id": "%s_%d" % [one["id"], one["day"]], "day": one["day"], "at": one["at"], "from": str(Bill.value("names")[words["from"]]), "subject": str(words["subject"]), "lines": one["lines"]})
		var text: String = Bill.fill(firm, "\n".join(PackedStringArray(answer["lines"])))
		if int(one["replied"]) >= 0:
			out[-1]["sent"] = {"text": text, "at": int(one["replied"])}
		elif NO_COPY.has(str(one["id"])) and int(one["day"]) == firm.day and Bill.is_open(firm) and int(Bill.of(firm)["off"]) > 0:
			out[-1]["reply"] = {"button": str(answer["button"]), "text": text}
	return out
