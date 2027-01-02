class_name PhoneNight
extends RefCounted
## The night to Saturday: who calls, what is said, and what the hour is. See PhoneWeek.
##
## The hour moves by what is done, never by a clock that runs. Everything that can happen has a time of its own, and whoever sleeps or waits comes to the next of them. Nobody
## calls in the middle of a talk. The night ends whatever is said, and also when nothing is.

const BED := "bed"
const UP := "up"
const STREET := "street"
const PLACES: PackedStringArray = ["bed", "up", "street"]

const RUNE_FIRST := "rune_first"
const RUNE_SECOND := "rune_second"
const FIRST := "first"
const THIRD := "third"
const THIRD_AGAIN := "third_again"
const AGAIN := "again"            ## at the time that was promised
const AGAIN_SOON := "again_soon"  ## at the time that was said, and it was the wrong one
const BACK := "back"
const BACK_MISSED := "back_missed"
const CALLS: PackedStringArray = ["rune_first", "rune_second", "first", "third", "third_again", "again", "again_soon", "back", "back_missed"]
## Those about what is wrong.
const ABOUT_IT: PackedStringArray = ["third", "third_again", "again", "again_soon", "back", "back_missed"]
const MAN := "man"

const WHAT := "what"
const WHEN := "when"
const WRITE := "write"

const ANSWER := "answer"
const LET_RING := "let_ring"
const WAIT := "wait"
const RISE := "rise"
const LIE_DOWN := "lie_down"
const GO_DOWN := "street"
const GO_UP := "home"
const DOES: PackedStringArray = ["answer", "let_ring", "wait", "rise", "lie_down", "street", "home", "back", "man", "hang_up"]
const HANG_UP := "hang_up"


static func _its(sim: NetworkSim) -> Dictionary:
	return PhoneWeek.of(sim.firm)


static func is_on(firm: Firm) -> bool:
	return PhoneWeek.is_on(firm) and str(PhoneWeek.of(firm)["stage"]) == PhoneWeek.NIGHT


static func is_due(sim: NetworkSim) -> bool:
	return PhoneWeek.is_on(sim.firm) and str(_its(sim)["stage"]) == PhoneWeek.WAITS and int(_its(sim)["night_day"]) == sim.firm.day


static func at(key: String) -> int:
	return GameDate.in_the_night(str(PhoneWeek.value(key))) if key != "starts" else GameDate.minutes_of(str(PhoneWeek.value(key)))


static func _takes(key: String) -> int:
	return int((PhoneWeek.value("minutes") as Dictionary)[key])


# ---------------------------------------------------------------------------
# From the evening to Monday

static func begin(sim: NetworkSim) -> void:
	var its: Dictionary = _its(sim)
	its.merge(PhoneWeek.who_notices(sim), true)
	if not Sites.is_ours(sim, sim.place):
		OutWork.leave(sim)
		sim.place = NetworkSim.GARAGE
	its["stage"] = PhoneWeek.NIGHT
	sim.firm.clock = at("starts")
	its["rings"] = RUNE_FIRST


## Whatever is left of it goes by without the player.
static func leave(sim: NetworkSim) -> void:
	var its: Dictionary = _its(sim)
	if not (its["talk"] as Dictionary).is_empty():
		_hang_up(sim)
	while not is_over(sim):
		if str(its["rings"]) != "":
			_miss(sim)
		else:
			_on_to_next(sim, true)
	its.merge({"stage": PhoneWeek.MONDAY, "over": true, "rings": "", "at": BED}, true)


static func is_over(sim: NetworkSim) -> bool:
	return sim.firm.clock >= at("over") and str(_its(sim)["rings"]) == "" and (_its(sim)["talk"] as Dictionary).is_empty()


static func is_dark(sim: NetworkSim) -> bool:
	return sim.firm.clock >= at("down") and sim.firm.clock < at("up")


static func has_had(its: Dictionary, call_id: String) -> bool:
	return (its["calls"] as Array).any(func(one: Dictionary) -> bool: return str(one["who"]) == call_id)


static func has_answered(its: Dictionary, call_id: String) -> bool:
	return (its["calls"] as Array).any(func(one: Dictionary) -> bool: return str(one["who"]) == call_id and str(one["said"]) != "")


# ---------------------------------------------------------------------------
# What comes, and when

## The next call: [minutes, id], or [] when nobody calls any more.
static func _next_call(its: Dictionary) -> Array:
	if int(its["rune_next"]) >= 0 and not has_had(its, RUNE_SECOND):
		return [int(its["rune_next"]), RUNE_SECOND]
	if not has_had(its, FIRST):
		return [at("first"), FIRST]
	if not bool(its["hit"]):
		return []
	if not has_had(its, THIRD) and not _has_called_back(its):
		return [at("third"), THIRD]
	if int(its["again_at"]) >= 0:
		return [int(its["again_at"]), AGAIN_SOON]
	if int(its["promised_at"]) >= 0 and (its["told"] as Array).is_empty() and str(its["writes"]) == "" and not has_had(its, AGAIN):
		return [int(its["promised_at"]), AGAIN]
	if has_had(its, THIRD) and not has_answered(its, THIRD) and not has_had(its, THIRD_AGAIN) and not _has_called_back(its):
		return [at("third") + _takes("third_again"), THIRD_AGAIN]
	return []


static func _has_called_back(its: Dictionary) -> bool:
	return has_had(its, BACK) or has_had(its, BACK_MISSED)


## Time passes, and if somebody has called by then it rings. A call that comes after the cable is mended has nothing left to be about.
static func _pass(sim: NetworkSim, minutes: int) -> void:
	sim.firm.clock += minutes
	_look(sim)


static func _look(sim: NetworkSim) -> void:
	var its: Dictionary = _its(sim)
	if str(its["rings"]) != "" or not (its["talk"] as Dictionary).is_empty():
		return
	var next: Array = _next_call(its)
	if next.is_empty() or int(next[0]) > sim.firm.clock:
		return
	if ABOUT_IT.has(str(next[1])) and sim.firm.clock >= at("up"):
		its["again_at"] = -1
		its["promised_at"] = -1
		return
	if str(next[1]) == AGAIN_SOON:
		its["again_at"] = -1
	its["rings"] = str(next[1])


## To the next thing that happens. `through` does not stop at the light that goes out: nobody is awake to see it.
static func _on_to_next(sim: NetworkSim, through: bool = false) -> void:
	var its: Dictionary = _its(sim)
	var times: Array[int] = [at("over")]
	var next: Array = _next_call(its)
	if not next.is_empty():
		times.append(maxi(int(next[0]), sim.firm.clock))
	if sim.firm.clock < at("up") and not through and (str(its["at"]) != BED or bool(its["hit"])):
		times.append(at("up"))
	var before: int = sim.firm.clock
	sim.firm.clock = maxi(before, times.min())
	_look(sim)
	if sim.firm.clock == before and str(its["rings"]) == "":
		sim.firm.clock = maxi(before, at("over"))  # what was left to call about is over


## Nobody answers.
static func _miss(sim: NetworkSim) -> void:
	var its: Dictionary = _its(sim)
	var id: String = str(its["rings"])
	its["rings"] = ""
	(its["calls"] as Array).append({"who": id, "at": sim.firm.clock, "said": ""})
	_after(sim, id)
	if id in [THIRD_AGAIN, AGAIN, AGAIN_SOON] and not (its["told"] as Array).has(WRITE):
		its["writes"] = "yes"
	_pass(sim, _takes("ring"))


## What follows on a call that is over, answered or not.
static func _after(sim: NetworkSim, id: String) -> void:
	if id == RUNE_FIRST:
		_its(sim)["rune_next"] = sim.firm.clock + _takes("rune_again")


# ---------------------------------------------------------------------------
# What the player does

static func check(sim: NetworkSim, what: String) -> Dictionary:
	if not is_on(sim.firm):
		return SpringJob.refuse(sim, "PHONE_NOT_NIGHT")
	if not DOES.has(what):
		return SpringJob.refuse(sim, "PHONE_CANT", {}, "what")
	var its: Dictionary = _its(sim)
	var rings: bool = str(its["rings"]) != ""
	var talks: bool = not (its["talk"] as Dictionary).is_empty()
	if what in [ANSWER, LET_RING]:
		return NetCommand.accept() if rings else SpringJob.refuse(sim, "PHONE_SILENT")
	if what == HANG_UP:
		return NetCommand.accept() if talks else SpringJob.refuse(sim, "PHONE_SILENT")
	if talks:
		return SpringJob.refuse(sim, "PHONE_TALKING")
	if rings:
		return SpringJob.refuse(sim, "PHONE_RINGS")
	var place: String = str(its["at"])
	match what:
		WAIT:
			return NetCommand.accept() if not is_over(sim) else SpringJob.refuse(sim, "PHONE_MORNING")
		RISE:
			return NetCommand.accept() if place == BED else SpringJob.refuse(sim, "PHONE_CANT", {}, "what")
		LIE_DOWN, GO_DOWN:
			return NetCommand.accept() if place == UP else SpringJob.refuse(sim, "PHONE_CANT", {}, "what")
		GO_UP:
			return NetCommand.accept() if place == STREET else SpringJob.refuse(sim, "PHONE_CANT", {}, "what")
		BACK:
			return NetCommand.accept() if can_call_back(sim) else SpringJob.refuse(sim, "PHONE_NOBODY_WAITS")
		MAN:
			return NetCommand.accept() if place == STREET and can_talk_to_man(sim) else SpringJob.refuse(sim, "PHONE_NOBODY_THERE")
	return SpringJob.refuse(sim, "PHONE_CANT", {}, "what")


## The reply has "says": [{"who", "text"}], what is said by it, and "from" and "to": the hour before and after.
static func act(sim: NetworkSim, what: String) -> Dictionary:
	var its: Dictionary = _its(sim)
	var from: int = sim.firm.clock
	var says: Array = []
	match what:
		ANSWER:
			says = _open(sim, str(its["rings"]))
		LET_RING:
			_miss(sim)
		HANG_UP:
			_hang_up(sim)
		WAIT:
			_on_to_next(sim, str(its["at"]) == BED and card(sim) in ["answered", "awake"])   # whoever owes nobody anything sleeps until the morning
		RISE:
			its["at"] = UP
			_pass(sim, _takes("rise"))
		LIE_DOWN:
			its["at"] = BED
		GO_DOWN:
			its["at"] = STREET
			_pass(sim, _takes("street"))
		GO_UP:
			its["at"] = UP
			_pass(sim, _takes("home"))
		BACK:
			says = _open(sim, BACK_MISSED if _has_not_explained(its) else BACK)
		MAN:
			says = _open(sim, MAN)
			_find(its, WHAT)
			sim.firm.clock += _takes("man")
	return {"says": says, "from": from, "to": sim.firm.clock}


static func _open(sim: NetworkSim, id: String) -> Array:
	var its: Dictionary = _its(sim)
	its["rings"] = ""
	its["talk"] = {"call": id, "said": [], "last": []}
	if id == THIRD or id == THIRD_AGAIN:
		its["again_at"] = -1
	return _spoken(sim)


## She has called, and nobody has heard what about.
static func _has_not_explained(its: Dictionary) -> bool:
	return not ABOUT_IT.has(_last_answered(its)) and not _has_called_back(its)


static func _last_answered(its: Dictionary) -> String:
	for place: int in range((its["calls"] as Array).size() - 1, -1, -1):
		if str(its["calls"][place]["said"]) != "":
			return str(its["calls"][place]["who"])
	return ""


## Somebody waits for an answer, or could be told that it is over.
static func can_call_back(sim: NetworkSim) -> bool:
	var its: Dictionary = _its(sim)
	if not has_had(its, THIRD):
		return false
	return owes(its) or (sim.firm.clock >= at("up") and not bool(its["said_back"]))


## What it is and how long, and whether she has to write: as long as neither is said there is something to call about.
static func owes(its: Dictionary) -> bool:
	return has_had(its, THIRD) and not [WHAT, WHEN, WRITE].all(func(part: String) -> bool: return (its["told"] as Array).has(part))


static func can_talk_to_man(sim: NetworkSim) -> bool:
	return sim.firm.clock >= at("down") and sim.firm.clock < at("over")


static func _find(its: Dictionary, part: String) -> void:
	if not (its["found"] as Array).has(part):
		(its["found"] as Array).append(part)


# ---------------------------------------------------------------------------
# What is said

## What the player can say now, in the order it is shown. "hang_up" is not among them: it can always be done.
static func lines(sim: NetworkSim) -> Array:
	var its: Dictionary = _its(sim)
	var talk: Dictionary = its["talk"]
	if talk.is_empty():
		return []
	var said: Array = talk["said"]
	var out: Array = []
	match str(talk["call"]):
		RUNE_FIRST:
			out = ["outboard", "wrong"]
		RUNE_SECOND:
			out = ["no_rune", "missing", "other", "swapped"]
		FIRST:
			out = [("asked_what" if said.has("ask") else "ask"), "night"]
		MAN:
			out = _to_the_man(sim)
		_:
			return _about_it(sim)
	return out.filter(func(line: String) -> bool: return not said.has(line))


static func _to_the_man(sim: NetworkSim) -> Array:
	var its: Dictionary = _its(sim)
	var is_up: bool = sim.firm.clock >= at("up")
	var out: Array = []
	if not is_up:
		if not has_had_man(its):
			out.append("had_letter" if bool(its["letter_read"]) else "letter")
		if not (its["found"] as Array).has(WHEN):
			out.append("long")
		elif (its["talk"]["said"] as Array).has("long"):
			out.append("drops")
	if not bool(its["coffee"]):
		out.append("coffee")
	return out + ["bye"]


## Whether he has been told about the letter already. It is said once.
static func has_had_man(its: Dictionary) -> bool:
	return (its["found"] as Array).has("man")


static func _about_it(sim: NetworkSim) -> Array:
	var its: Dictionary = _its(sim)
	var id: String = str(its["talk"]["call"])
	var told: Array = its["told"]
	var found: Array = its["found"]
	var is_up: bool = sim.firm.clock >= at("up")
	var out: Array = []
	if not told.has(WHAT) and found.has(WHAT):
		out.append("what")
	if is_up:
		if not bool(its["said_back"]):
			out.append("is_back")
	elif not told.has(WHEN):
		if bool(its["letter_read"]) and not told.has(WHAT):
			out.append("knew")
		if found.has(WHEN):
			out.append("half_past")
		else:
			out.append("soon")
		out.append("morning")
	if not told.has(WRITE):
		out.append("write_no")
		if not is_up:
			out.append("write_yes")
	var has_said: bool = not (its["talk"]["said"] as Array).is_empty()
	if has_said:
		out.append("bye")
	elif id in [THIRD, THIRD_AGAIN, BACK_MISSED] and int(its["promised_at"]) < 0 and sim.firm.clock < at("back_by"):
		out.push_front("find_out")
	elif not is_up:
		out.append("dont_know")
	else:
		out.append("bye")
	return out


static func check_say(sim: NetworkSim, line: String) -> Dictionary:
	if not is_on(sim.firm):
		return SpringJob.refuse(sim, "PHONE_NOT_NIGHT")
	if (_its(sim)["talk"] as Dictionary).is_empty():
		return SpringJob.refuse(sim, "PHONE_SILENT")
	return NetCommand.accept() if lines(sim).has(line) else SpringJob.refuse(sim, "UNKNOWN_LINE", {}, "line")


## As act(), with "over" true when they have hung up.
static func say(sim: NetworkSim, line: String) -> Dictionary:
	var its: Dictionary = _its(sim)
	var talk: Dictionary = its["talk"]
	var id: String = str(talk["call"])
	var from: int = sim.firm.clock
	(talk["said"] as Array).append(line)
	var ends: bool = false
	var answer: String = line
	match id:
		RUNE_FIRST:
			ends = line == "wrong"
		RUNE_SECOND:
			ends = line in ["no_rune", "swapped"]
			if line == "swapped":
				its["rune"] = "told"
		FIRST:
			ends = line == "night"
		MAN:
			ends = line == "bye"
			if line == "long" and from >= at("nearly"):
				answer = "long_late"  # twenty past four is now, or has been
			_hear_man(sim, line)
		_:
			answer = _tell(sim, line)
			ends = answer in ["find_out", "dont_know", "dont_know_yet", "bye", "bye_writes"]
	talk["last"] = [answer]
	var out: Dictionary = {"says": _spoken(sim), "over": ends}
	if ends:
		_end_talk(sim, line)
	out.merge({"from": from, "to": sim.firm.clock})
	return out


static func _hear_man(sim: NetworkSim, line: String) -> void:
	var its: Dictionary = _its(sim)
	match line:
		"letter", "had_letter":
			_find(its, "man")
		"long":
			_find(its, WHEN)
			sim.firm.clock += _takes("line")
		"coffee":
			its["coffee"] = true
			sim.firm.clock += _takes("coffee")


## What the player tells her, and the name of her answer.
static func _tell(sim: NetworkSim, line: String) -> String:
	var its: Dictionary = _its(sim)
	var told: Array = its["told"]
	var has_begun: bool = has_had(its, AGAIN) or str(its["talk"]["call"]) == AGAIN or str(its["writes"]) == "yes"
	match line:
		"find_out":
			its["promised_at"] = at("back_by")
		"what":
			told.append(WHAT)
		"knew":
			_tell_time(its, line)
			told.append(WHAT)
		"half_past", "morning":
			_tell_time(its, line)
			if line == "morning":
				return "morning_no" if str(its["writes"]) == "no" else "morning"
		"soon":
			_tell_time(its, line)
			if sim.firm.clock + _takes("soon") + _takes("call") < at("up"):
				its["again_at"] = sim.firm.clock + _takes("soon") + _takes("call")
		"is_back":
			_tell_time(its, line)
			its["said_back"] = true
			if not told.has(WRITE):
				told.append(WRITE)  # there is nothing left to write for
				its["writes"] = "no" if str(its["writes"]) != "yes" else "yes"
		"write_no":
			told.append(WRITE)
			its["writes"] = "no"
			return "write_no_begun" if has_begun else line
		"write_yes":
			told.append(WRITE)
			its["writes"] = "yes"
		"dont_know":
			its["writes"] = "yes"
			return line if has_begun else "dont_know_yet"
		"bye":
			if told.has(WRITE) or sim.firm.clock >= at("up"):
				return line
			if (its["talk"]["said"] as Array).count("bye") < 2:
				return "bye_asks"
			its["writes"] = "yes"
			return "bye_writes"
	return line


static func _tell_time(its: Dictionary, line: String) -> void:
	its["when"] = line
	its["again_at"] = -1
	if not (its["told"] as Array).has(WHEN):
		(its["told"] as Array).append(WHEN)


static func _end_talk(sim: NetworkSim, line: String) -> void:
	var its: Dictionary = _its(sim)
	var id: String = str(its["talk"]["call"])
	its["talk"] = {}
	if id != MAN:
		(its["calls"] as Array).append({"who": id, "at": sim.firm.clock, "said": line})
		_after(sim, id)
		_pass(sim, _takes("call") if ABOUT_IT.has(id) or id == FIRST else 0)
	else:
		_look(sim)


## In the middle of a talk. Whoever asked and got nothing out of it writes.
static func _hang_up(sim: NetworkSim) -> void:
	var its: Dictionary = _its(sim)
	if ABOUT_IT.has(str(its["talk"]["call"])) and not (its["told"] as Array).has(WRITE):
		its["writes"] = "yes"
	_end_talk(sim, HANG_UP)


# ---------------------------------------------------------------------------
# For the screen

static func _texts(its: Dictionary, id: String) -> Dictionary:
	var all: Dictionary = PhoneWeek.words()
	if id in [RUNE_FIRST, RUNE_SECOND]:
		return all["rune"][id]
	if id == MAN:
		return all["man"]
	var theirs: Dictionary = all[its["who"]]
	return theirs[id] if id == FIRST else theirs


static func _who(its: Dictionary, id: String) -> String:
	return "rune" if id in [RUNE_FIRST, RUNE_SECOND] else MAN if id == MAN else str(its["who"])


## The last thing they said, one line for each breath: [{"who", "text"}].
static func _spoken(sim: NetworkSim) -> Array:
	var its: Dictionary = _its(sim)
	var talk: Dictionary = its["talk"]
	if talk.is_empty():
		return []
	var id: String = str(talk["call"])
	var texts: Dictionary = _texts(its, id)
	var out: Array = []
	if not (talk["last"] as Array).is_empty():
		out = [texts["answer"][talk["last"][0]]]
	elif id == MAN:
		out = texts["opening_up" if sim.firm.clock >= at("up") else "opening_again" if has_had_man(its) else "opening"]
	elif id == BACK_MISSED:
		out = (texts[id]["opening"] as Array) + (texts[THIRD]["opening"] as Array).slice(1)
	elif id == THIRD and _said_good_night(its):
		out = [texts[id]["after_good_night"]] + (texts[id]["opening"] as Array).slice(1)
	elif ABOUT_IT.has(id):
		out = texts[id]["opening"]
	else:
		out = texts["opening"]
	return out.map(func(text: String) -> Dictionary: return {"who": _who(its, id), "text": PhoneWeek.fill(sim.firm, text)})


## Whether the first call ended with good night. Then they have said that they won't call any more.
static func _said_good_night(its: Dictionary) -> bool:
	return (its["calls"] as Array).any(func(one: Dictionary) -> bool: return str(one["who"]) == FIRST and str(one["said"]) == "night")


## The card: what has been promised, and nothing about where to look.
static func card(sim: NetworkSim) -> String:
	var its: Dictionary = _its(sim)
	if str(its["rings"]) != "":
		return "rings_street" if str(its["at"]) == STREET else "rings"
	if not (its["talk"] as Dictionary).is_empty():
		return "talks"
	if has_had(its, THIRD) and sim.firm.clock < at("over") and str(its["writes"]) != "yes" and (its["told"] as Array).is_empty():
		return "missed" if _has_not_explained(its) else "promised" if int(its["promised_at"]) > sim.firm.clock else "owed"
	if sim.firm.clock >= at("over"):
		return "over"
	if bool(its["hit"]) and has_had(its, THIRD):
		return "answered" if not (its["told"] as Array).is_empty() else "awake"
	return "sleep" if str(its["at"]) == BED else "awake"


static func snapshot(sim: NetworkSim) -> Dictionary:
	var its: Dictionary = _its(sim)
	var all: Dictionary = PhoneWeek.words()
	var talk: Dictionary = its["talk"]
	var id: String = str(talk.get("call", ""))
	var caller: String = str(its["rings"]) if str(its["rings"]) != "" else id if id != MAN else ""
	var card_words: Array = all["card"][card(sim)]
	var where: String = str(card_words[1]) + (" " + str(all["card_up"]) if str(its["at"]) == UP and card(sim) in ["answered", "awake", "over"] else "")
	var out: Dictionary = {"clock": GameDate.time_text(sim.firm.clock), "minutes": sim.firm.clock, "dark": is_dark(sim), "over": is_over(sim), "digging": sim.firm.clock >= at("down"), "card": card(sim), "task": PhoneWeek.fill(sim.firm, str(card_words[0])),
			"where": PhoneWeek.fill(sim.firm, where), "intro": PhoneWeek.fill(sim.firm, str(all["intro"])), "caller": str(all["names"][_who(its, caller)]["phone"]) if caller != "" else "",
			"can_back": can_call_back(sim) and talk.is_empty() and str(its["rings"]) == "", "back": PhoneWeek.fill(sim.firm, str(all["line"]["back"])), "says": _spoken(sim), "with": str(all["names"][_who(its, id)]["called"]) if id != "" else "", "choices": []}
	if not talk.is_empty():
		var texts: Dictionary = _texts(its, id)
		out["choices"] = lines(sim).map(func(line: String) -> Dictionary: return {"id": line, "say": PhoneWeek.fill(sim.firm, str(texts["say"][line]))})
	return out
