class_name CareLines
extends RefCounted
## What is said, written and asked on the evenings of the clinic's autumn, as texts, made from the state and data/care_talk.json. CareTalk says
## which lines can be used now; this finds their words, how somebody begins, and the mails. It keeps nothing: what has been heard is noted
## with NoteSeenCommand under heard_key().

const PEOPLE: PackedStringArray = ["birgitta", "eva", "rolf", "agneta"]
## What the last evening is called in the words of each of the two who have a paper on the hooks.
const ON_PAPER: Dictionary = {"rolf": "yellow", "agneta": "prison"}
## What each evening is called in the words of the others.
const PARTS: Dictionary = {Care.XRAY: "xray", Care.COPY: "copy", Care.ALONE: "alone", Care.FIX: "fix", Care.MONDAY: "monday"}
const STELLAN := "stellan"
const MICKE := "micke"
const TOMAS := "tomas"


static func words() -> Dictionary:
	return Care.words()


static func is_on(state: Dictionary) -> bool:
	return GuideCare.is_on(state) and str(state["firm"]["care"]["stage"]) != Care.NONE


static func _care(state: Dictionary) -> Dictionary:
	return state["firm"]["care"]


## The Monday after the night, until Eva has been answered: they tell what they found, and nothing is to be switched off.
static func is_after_the_night(state: Dictionary) -> bool:
	return is_on(state) and str(_care(state)["stage"]) == Care.MONDAY and not (_care(state)["done"] as Dictionary).has(Care.MONDAY)


static func heard_key(who: String, topic: String) -> String:
	return "care_%s_%s" % [who, topic]


static func has_heard(state: Dictionary, who: String, topic: String) -> bool:
	return (state["firm"]["seen"] as Dictionary).has(heard_key(who, topic))


static func _said(state: Dictionary, line: String) -> bool:
	return (_care(state)["said"] as Array).has(line)


static func _fill(state: Dictionary, found: Variant, more: Dictionary = {}) -> Array[String]:
	var filled: Dictionary = (_care(state)["values"] as Dictionary).duplicate()
	filled["time"] = GameDate.time_text(int(state["firm"]["clock"]))
	filled.merge(more, true)
	var out: Array[String] = []
	for line: Variant in found as Array if found is Array else [found]:
		out.append(str(line).format(filled))
	return out


# ---------------------------------------------------------------------------
# The telephones

## Eva rings about the pictures, or Birgitta on the morning after nobody saw it, in the shape PlaceTalk.caller() gives.
static func caller(state: Dictionary = {}) -> Dictionary:
	var is_birgitta: bool = is_morning_call(state)
	var call: Dictionary = words()["phone_birgitta" if is_birgitta else "phone_eva"]
	return {"id": "birgitta" if is_birgitta else "eva", "who": call["who"], "ringing": call["ringing"], "not_answered": call["not_answered"]}


static func is_morning_call(state: Dictionary) -> bool:
	return is_on(state) and bool(_care(state)["rings"]) and str(_care(state)["stage"]) == Care.WATCHED and not is_night_call(state)


static func eva_rings(state: Dictionary) -> bool:
	return is_on(state) and bool(_care(state)["rings"]) and not is_night_call(state)


## The clinic can be called now, because of what a lamp in our office shows.
static func can_call_clinic(state: Dictionary) -> bool:
	return is_on(state) and str(state["place"]["at"]) == OutWork.OFFICE and bool(GuideCareC3.lamp(state).get("rings_out", false))


## {"id", "who", "number", "calling", "opening": [lines]}. The vacuum cleaner is heard from the first of them.
static func clinic_call() -> Dictionary:
	var call: Dictionary = words()["phone_clinic"]
	return {"id": CareTalk.ON_CLINIC_PHONE, "who": call["who"], "number": call["number"], "calling": call["calling"], "opening": call["opening"]}


static func clinic_choices(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for one: Dictionary in words()["phone_clinic"]["say"]:
		if not _said(state, CareTalk.ON_CLINIC_PHONE + "/" + str(one["id"])):
			out.append(_choice(str(one["id"]), str(one["you"]), CallClinicCommand.new(str(one["id"]))))
	return out


## What stands on the card when the call is over: whether the lamp turned green again, or the box had forgotten what it was to do. The last lamp
## has no green, so it only goes out.
static func clinic_card(state: Dictionary) -> String:
	var green: Array = _on_the_clinic(state).filter(func(one: Dictionary) -> bool: return str(one["state"]) == Watch.OK)
	var is_last: bool = not green.is_empty() and green.all(func(one: Dictionary) -> bool: return int(one["id"]) == Watch.MOST)
	return str(words()["phone_clinic"]["card"]["forgot" if _is_clinic_red(state) else "back_4" if is_last else "back"])


## The watches that ask for the clinic's address on the internet.
static func _on_the_clinic(state: Dictionary) -> Array:
	var ip: String = GuideCare.clinic_ip(state)
	return GuideCareC3.watches(state).filter(func(one: Dictionary) -> bool: return ip != "" and str(one["to"]) == ip)


static func _is_clinic_red(state: Dictionary) -> bool:
	return str(GuideCareC3.red_one(state).get("to", "")) == GuideCare.clinic_ip(state) and GuideCare.clinic_ip(state) != ""


## Whoever calls from the clinic on the night, in the same shape. The call is answered as Eva's is, with AnswerPhoneCommand.
static func night_caller() -> Dictionary:
	var call: Dictionary = words()["marja"]["phone"]
	return {"id": "marja", "who": call["who"], "ringing": call["ringing"], "not_answered": call["not_answered"]}


static func is_night_call(state: Dictionary) -> bool:
	return is_on(state) and bool(_care(state)["rings"]) and str((_care(state)["night"] as Dictionary).get("state", "")) == NightGuest.RANG


static func night_opening() -> Array:
	return words()["marja"]["phone"]["opening"]


static func night_choices(state: Dictionary) -> Array[Dictionary]:
	return _phone_choices(state, words()["marja"]["phone"]["say"], CareTalk.ON_NIGHT_PHONE)


static func phone_opening(state: Dictionary = {}) -> Array:
	return words()["phone_birgitta" if is_morning_call(state) else "phone_eva"]["opening"]


static func phone_choices(state: Dictionary) -> Array[Dictionary]:
	if is_morning_call(state):
		return _phone_choices(state, words()["phone_birgitta"]["say"], CareTalk.ON_MORNING_PHONE)
	return _phone_choices(state, words()["phone_eva"]["say"], "eva_phone")


static func _phone_choices(state: Dictionary, say: Array, said_to: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for one: Dictionary in say:
		if not _said(state, said_to + "/" + str(one["id"])):
			out.append(_choice(str(one["id"]), str(one["you"]), AnswerPhoneCommand.new(str(one["id"]))))
	return out


## Micke can be rung when he has been found in the log and there is something left to say to him.
static func can_ring_micke(state: Dictionary) -> bool:
	if not is_on(state) or not (_care(state)["lines"] as Dictionary).has(MICKE):
		return false
	if (_care(state)["done"] as Dictionary).has(Care.LOG) or _said(state, "micke/up"):
		return true
	var log: Dictionary = _care(state)["log"]
	return (log["lines"] as Array).any(func(line: Dictionary) -> bool: return (str(line["who"]) == Knocks.TRIES or str(line["name"]) == "work") and (log["marks"] as Array).has(line["id"]))


## From his paper on the hooks at our office, while there is something left to ask him.
static func can_ring_tomas(state: Dictionary) -> bool:
	return is_on(state) and not ((_care(state)["lines"] as Dictionary).get(TOMAS, []) as Array).is_empty()


# ---------------------------------------------------------------------------
# How somebody begins

## What this person says when the player comes up to them: {"topic", "lines"}, or {} when it is what SiteTalk says. `usual` is SiteTalk's topic:
## something at the clinic that has stopped working goes before all of this, except while the X-ray computer is being shut in.
static func opening(state: Dictionary, who: String, usual: String) -> Dictionary:
	if not is_on(state) or not PEOPLE.has(who):
		return {}
	var stage: String = str(_care(state)["stage"])
	# The day after the three papers and all days after it are one to Rolf and Agneta.
	if ON_PAPER.has(who) and Care.STAGES.find(stage) > Care.STAGES.find(Care.PAPERS):
		stage = Care.REST
	var topic: String = _topic(state, who, stage)
	# What the evening itself has stopped is not an ordinary fault.
	var is_its_own: bool = stage in [Care.ALONE, Care.MONDAY] or (stage == Care.FIX and GuideCareC2.is_journal_shut(state)) or (stage == Care.REST and topic == "stopped")
	if topic == "" or (not is_its_own and (usual.begins_with("off") or usual.begins_with("evening_6"))):
		return {}
	var part: String = "rest" if stage == Care.REST else str(ON_PAPER.get(who, PARTS.get(stage, "")))
	if part == "" or not (words()[who] as Dictionary).has(part):
		return {}
	var here: Dictionary = words()[who][part]
	# The last answer once more, for somebody who has asked for a proposal and put the page away before the end of it.
	var found: Variant = here[topic] if here.has(topic) else CareTalk._find(who, part + "/" + topic).get("answer", "")
	if topic == "first" and has_heard(state, who, stage + "_first"):
		found = (found as Array).slice(-1)
	elif topic == "first" and who == "eva" and stage == Care.MONDAY and (care_night(state).get("had", []) as Array).has(GuideCareC2.XRAY):
		found = (here["xray"] as Array) + (found as Array)  # her question comes last
	return {"topic": stage + "_" + topic, "lines": _fill(state, found, CareWork.unpaid_months(care_night(state).get("unpaid", {})))}


static func _topic(state: Dictionary, who: String, stage: String) -> String:
	var care: Dictionary = _care(state)
	var done: int = int((care["done"] as Dictionary).get(stage, -1))
	var today: int = int(state["firm"]["day"])
	var greeted: bool = has_heard(state, who, stage + "_first")
	if ON_PAPER.has(who):
		return _paper_topic(state, who, greeted) if stage == Care.PAPERS else _rest_topic(state, who) if stage == Care.REST else ""
	match stage:
		Care.XRAY:
			if done >= 0 and done < today:
				return ""
			if who == "birgitta":
				return "served" if int(care["door"]["served"]) >= 0 else "drives" if int(care["door"]["drives"]) >= 0 else "waiting" if greeted else "first"
			if _said(state, "eva/xray/you_served") or _said(state, "eva/xray/you_drives"):
				return "after"
			# Stellan has been in and set it right. She has not looked yet, and does not say that they are pale.
			if int(care["door"]["served"]) >= 0:
				return "finished"
			return "waiting" if greeted or done >= 0 else "first"
		Care.COPY:
			return _copy_topic(state, who, done, greeted)
		Care.ALONE:
			if not greeted:
				return "first" if done < 0 else "after" if who == "eva" else ""
			if who == "birgitta":
				if done >= 0 and (done < today or _said(state, "birgitta/" + CareTalk.TICKED)):
					return ""
				return "working" if OutWork.is_ok(state["firm"]["clinic"], "rec_out") and OutWork.is_ok(state["firm"]["clinic"], "card_out") else "working_paused"
			if not bool(care["pictures_work"]):
				return "too_much" if bool(state["devices"]["k_xray"]["ports"]["eth0"]["link"]) else "cable_out"
			return "working" if done < 0 else "after" if has_heard(state, who, stage + "_finished") else "finished"
		Care.FIX:
			if done >= 0 and done < today:
				return ""
			if GuideCareC2.is_journal_shut(state):
				return "journal"
			if done >= 0:
				return "after"
			var is_hers_done: bool = GuideCareC2._is_updated(state, GuideCareC2.REC)
			# Her own was done first. She does not send anybody to Birgitta before it.
			if who == "eva" and GuideCareC2._is_updated(state, GuideCareC2.TREAT):
				return ""
			if not greeted and not is_hers_done:
				return "first"
			if who == "birgitta":
				return "working"
			# Birgitta's was done before anybody spoke to Eva. She says once that hers can be taken, while it is left.
			return "working" if not greeted and not has_heard(state, who, stage + "_working") else ""
		Care.MONDAY:
			return _monday_topic(state, who, greeted) if done < 0 or done == today else ""
	return ""


## What is left after the night, and what Eva asks. Each of it is said once.
static func _monday_topic(state: Dictionary, who: String, greeted: bool) -> String:
	var outcome: String = str((care_night(state)).get("outcome", ""))
	if outcome == "":
		return ""
	var heard: Callable = func(topic: String) -> bool: return has_heard(state, who, Care.MONDAY + "_" + topic)
	if who == "birgitta":
		return outcome if not heard.call(outcome) else "again"
	if not greeted:
		return "first"
	if not (_care(state)["said"] as Array).any(func(line: String) -> bool: return line.begins_with("eva/monday/")):
		return "waiting"
	if not heard.call("keep") and not heard.call("keep_good"):
		return "keep_good" if outcome in ["friday", "days"] and _was_kept_elsewhere(state) else "keep"
	var typing: String = _typing(care_night(state).get("unpaid", {}))
	return typing if CareWork.RECORDS_LOST.has(outcome) and not heard.call(typing) else ""


## What she says about the money depends on how she pays, and on whether the first of the two months has been paid already.
static func _typing(unpaid: Dictionary) -> String:
	match str(unpaid.get("deal", "")):
		"visit":
			return "typing_visit"
		"month":
			return "typing_month_back" if int(unpaid["back"]) > 0 else "typing_month"
	return "typing"


static func care_night(state: Dictionary) -> Dictionary:
	return _care(state)["night"]


## The copy that the records came back from was not in the building.
static func _was_kept_elsewhere(state: Dictionary) -> bool:
	var from: Array = care_night(state).get("from_copy", [])
	var kind: String = str(GuideCare.made_copy(state).get("kind", ""))
	for one: Dictionary in _care(state)["copies"]:
		if not from.is_empty() and int(one["id"]) == int(from[0]):
			kind = str(one["kind"])
	return kind in ["copy_one", "copy_many", "disk2"]


## Rolf and Agneta about the update, while it is on its way to them. Rolf also when his orders have stopped because of it, however late that is.
static func _rest_topic(state: Dictionary, who: String) -> String:
	var is_left: bool = str(_care(state)["stage"]) == Care.REST and not GuideCareC2._left_at(state, MillWork.MILL if who == "rolf" else SchoolDay.SITE).is_empty()
	var greeted: bool = has_heard(state, who, Care.REST + ("_first" if who == "rolf" else "_term")) or has_heard(state, who, Care.REST + "_holiday")
	if who == "agneta" and is_left and GuideCareC2._left_at(state, SchoolDay.SITE) == [CareTalk.SCHOOL_OFFICE]:
		return "last"
	if who == "agneta":
		return "" if greeted or not is_left else "holiday" if ZebDays.is_whole_day(int(state["firm"]["day"])) else "term"
	if _has_stopped_orders(state):
		return "stopped"
	if MillGuide.is_to_be_told(state):
		return "after"
	return "first" if is_left and not greeted else ""


## The firewall in Rolf's own computer has kept the saw house out since the day before, or since it was updated by itself earlier today. When the player
## has just installed it, he has not missed any orders yet.
static func _has_stopped_orders(state: Dictionary) -> bool:
	return MillGuide.is_shut_out(state) and (_care(state).get("updates", []) as Array).any(func(one: Dictionary) -> bool:
			return str(one["device"]) == MillWork.OFFICE_PC and int(one.get("day", -1)) >= 0 and (int(one["day"]) < int(state["firm"]["day"]) or str(one.get("by", "")) == UpdatePlan.BY_ITSELF))


## Rolf and Agneta, while their paper hangs and on the evening it is done.
## What Agneta says of her own accord when the box is put right while she is there, or [] when that is not what happened between `before` and `now`.
static func agneta_saw(before: Dictionary, now: Dictionary) -> Array[String]:
	if before.is_empty() or not is_on(now) or _school_paper(before) != Errands.OPEN or _school_paper(now) != Errands.DONE or (now["firm"]["seen"] as Dictionary).has(CareTalk.SAW) \
			or _said(now, "agneta/prison/own_password") or _said(now, "agneta/prison/own_network"):
		return []
	return _fill(now, words()["agneta"]["prison"]["asks" if _said(now, "agneta/prison/you_done") else "saw"])


static func _school_paper(state: Dictionary) -> String:
	for one: Dictionary in (state["firm"].get("errands", {}) as Dictionary).get("papers", []) as Array:
		if str(one["id"]) == "care_school":
			return str(one["state"])
	return ""


static func _paper_topic(state: Dictionary, who: String, greeted: bool) -> String:
	var paper: Array = (state["firm"]["errands"]["papers"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == "care_" + ("mill" if who == "rolf" else "school"))
	if paper.is_empty():
		return ""
	var saw: bool = who == "agneta" and (state["firm"]["seen"] as Dictionary).has(CareTalk.SAW)
	if saw or _said(state, who + "/" + str(ON_PAPER[who]) + "/you_done"):
		# Agneta has asked what happens the next time, and wants to know that first.
		return "" if who == "rolf" or not bool(state["firm"]["school"]["mended"]) else "after" if _said(state, "agneta/prison/own_password") or _said(state, "agneta/prison/own_network") else "asks" if saw else "done"
	if not greeted:
		return "first"
	if who == "rolf" and not bool(_care(state)["yellow_box"]) and not OutWork.is_ok(state["firm"]["mill"], MillWork.ORDERS):
		return "off"
	if who == "agneta" and bool(state["firm"]["school"]["mended"]):
		return "ready"
	return "waiting" if str(paper[0]["state"]) == Errands.OPEN else ""


static func _copy_topic(state: Dictionary, who: String, done: int, greeted: bool) -> String:
	var care: Dictionary = _care(state)
	if who == "eva":
		if done >= 0 and GuideCare._is_what_eva_wants(state):
			return "done"
		if str(care["choice"]) != "":
			return str(care["choice"])
		if str(care["agreed"]) != "":
			return "chosen"
		return "first" if greeted or not _can_say(state, "birgitta", "copy/you_page") and int(care["old_page"]) >= 0 else "before"
	if done >= 0:
		if bool(care["label_right"]) and not has_heard(state, who, "copy_label"):
			return "label"
		return "after" if done < int(state["firm"]["day"]) else "done"
	var order: String = str(((care["copy_ways"] as Dictionary).get(str(care["agreed"]), {}) as Dictionary).get("order", "none"))
	if order == "ordered":
		return "wait"
	if order == "arrived" and not has_heard(state, who, "copy_parts_here"):
		return "parts_here"
	return "not_tried" if greeted and _said(state, "birgitta/copy/disk") and int(care["old_page"]) < 0 else "first"


## What is said on the night and at dawn by whoever cleans at the clinic: a key under "marja" in the words. Some of it is said differently on the
## evening before All Saints' Day. That is asked of the evening it began, which is still the same when the clock has passed midnight.
static func marja(state: Dictionary, key: String) -> Array[String]:
	var found: Variant = words()["marja"][key]
	if found is Dictionary:
		found = found["saints" if is_saints_eve(int(care_night(state).get("day", state["firm"]["day"]))) else "late"]
	return _fill(state, found)


## The Friday before All Saints' Day, which is the Saturday between 31 October and 6 November.
static func is_saints_eve(day: int) -> bool:
	var next: Dictionary = GameDate.of(day + 1)
	return GameDate.weekday_of(day + 1) == 5 and ((int(next["month"]) == 10 and int(next["day"]) == 31) or (int(next["month"]) == 11 and int(next["day"]) <= 6))


## The line on the card in the morning for an evening that has one of its own, or "".
static func card(evening: String) -> String:
	return str((words()["cards"] as Dictionary).get(evening, ""))


## Whoever goes somewhere for the firm, by the name they are called.
static func called(who: String) -> String:
	return "Zeb" if who == "zeb" else str(Staff.info(who)["called"])


static func _can_say(state: Dictionary, who: String, line: String) -> bool:
	return ((_care(state)["lines"] as Dictionary).get(who, []) as Array).has(line)


## Stellan on the reception's telephone, and Micke in the welding shop.
static func call_opening(state: Dictionary, who: String) -> Array[String]:
	if who == STELLAN:
		return _fill(state, words()[STELLAN]["again" if has_heard(state, STELLAN, "opening") else "opening"])
	# Once he knows that it hangs, he does not ask whether it was found.
	if who == MICKE and not _said(state, "micke/lamp/hangs") and ((_care(state)["lines"] as Dictionary).get(MICKE, []) as Array).any(func(line: String) -> bool: return line.begins_with("lamp/")):
		return _fill(state, words()[CareTalk.ROOT[who]]["lamp_opening"])
	return _fill(state, words()[CareTalk.ROOT[who]]["opening"])


# ---------------------------------------------------------------------------
# What the player can say

static func choices(state: Dictionary, who: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_on(state):
		return out
	for line: String in (_care(state)["lines"] as Dictionary).get(who, []) as Array:
		var command: NetCommand = AskStellanCommand.new(line) if who == STELLAN else CareSayCommand.new(who, line)
		out.append(_choice(line, you(state, who, line), command))
		if line.get_file() == "bye":
			out[-1]["last"] = true  # goodbye is not in the middle of what can still be asked
	return out


static func you(state: Dictionary, who: String, line: String) -> String:
	var found: Dictionary = CareTalk._find(who, line)
	var text: String = str(found.get("you", ""))
	if text == "":
		var here: Dictionary = words()[CareTalk.ROOT[who]]
		for part: String in line.split("/"):
			var next: Variant = here.get(part, "")
			if next is Dictionary:
				here = next
			else:
				text = str(next)
	var more: Dictionary = {}
	if who == STELLAN and int(_care(state)["door"]["other_port"]) > 0:
		more["port"] = _care(state)["door"]["other_port"]
	return _fill(state, text, more)[0]


static func _choice(id: String, text: String, command: NetCommand) -> Dictionary:
	return {"id": id, "text": text, "command": command.to_dict()}


# ---------------------------------------------------------------------------
# Mails

## Everything that has come, in the shape SiteMail.mails() gives. The ones that stand in for an ordinary letter about trouble are left out:
## FirmMail puts those in its place, with what can be done about it.
static func mails(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not GuideCare.is_on(state):
		return out
	var firm: Dictionary = state["firm"]
	var instead: Array = []
	for who: String in [Customers.MICKE, Customers.TOMAS]:
		# The ordinary list shows it then, with the ordinary buttons.
		if (firm["customers"] as Dictionary).has(who) and FirmMail.writes_of_trouble(firm["customers"][who] as Dictionary):
			instead.append(CareWork.instead_of(firm, who))
	for raw: Dictionary in _care(state)["mails"]:
		if instead.has(raw) or (int(raw["day"]) == int(firm["day"]) and int(raw["at"]) > int(firm["clock"])):
			continue
		out.append_array(mail(state, raw))
	return out


## One letter, and what was written back to it.
static func mail(state: Dictionary, raw: Dictionary) -> Array[Dictionary]:
	var id: String = str(raw["id"])
	var found: Dictionary = (words()["mails"][id] as Dictionary).duplicate(true)
	var values: Dictionary = (_care(state)["values"] as Dictionary).duplicate()
	values.merge(raw["values"], true)
	if found.has("not_rung") and not bool(values.get("rung", true)):
		found["lines"][1] = found["not_rung"]
	# The same thing can happen twice. The first keeps its plain name, which the steps ask for.
	var same: Array = (_care(state)["mails"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == id)
	var shown: String = id if same.find(raw) <= 0 else "%s_%d" % [id, int(raw["day"])]
	var out: Array[Dictionary] = [SiteMail._mail(state, shown, str(found["from"]), found, int(raw["day"]), int(raw["at"]), values)]
	if not found.has("reply"):
		return out
	# Until it is answered the date is the next one. After that it is the one that was promised.
	var said: Dictionary = _reply_values(state)
	if str(raw["reply"]) != "":
		said.merge(raw["values"], true)
	var text: String = "\n".join(PackedStringArray(_fill(state, found["reply"], said)))
	if str(raw["reply"]) == "":
		out[0]["actions"] = Care.replies_to(id).map(func(choice: String) -> Dictionary:
			return {"id": "reply:" + choice, "text": str(found["button"]), "words": text, "command": ReplyMailCommand.new(id, choice).to_dict()})
		return out
	out[0]["sent"] = {"text": text, "time": FirmMail.clock_text(int(raw["reply_at"]))}
	if found.has("answered"):
		out.append(SiteMail._mail(state, id + "_answered", str(found["from"]), found["answered"], int((raw["values"] as Dictionary).get("reply_day", raw["day"])), int(raw.get("answered_at", raw["reply_at"])), said))
	return out


static func _reply_values(state: Dictionary) -> Dictionary:
	return GuideCare.care_values(state).merged({"firm": str(state["firm"].get("name", ""))}, true)


# ---------------------------------------------------------------------------
# What Jocke notices by himself, once each

static func remarks(state: Dictionary) -> Array[String]:
	var due: Array[String] = []
	if not is_on(state):
		return due
	var care: Dictionary = _care(state)
	var made: Dictionary = GuideCare.made_copy(state)
	if (care["done"] as Dictionary).has(Care.LOG) and bool(care["micke"]["home"]) and bool(care["micke"]["work"]) and not bool(care["micke"]["stranger"]):
		due.append("micke_two_rules")
	if str(made.get("kind", "")) in ["disk1", "viktor"] and not _said(state, "eva/copy/catch/same_computer"):
		due.append("copy_same_disk")
	if not made.is_empty() and GuideCare._is_on_server(str(made["kind"])) and str(GuideCare.copy_rule(state).get("from", "")) == FirewallRule.ANY:
		due.append("copy_open")
	# Once the lamp is what the evenings are about, that night is weeks ago.
	if str(state["place"]["at"]) == NetworkSim.GARAGE and GuideCare._is_done(state, Care.MONDAY) and not Care.C3.has(str(care["stage"])):
		due.append("light_out")
	var about_lamp: String = _lamp_remark(state)
	if about_lamp != "":
		due.append(about_lamp)
	return due.filter(func(id: String) -> bool: return not (state["firm"]["seen"] as Dictionary).has("remark_" + id))


## The last evening is over. Nobody watched the clinic, so he asks once, on that day or the next. Or nobody was asking, because our own end was off.
## Or the plug is in again and the box has forgotten what it was to do: that goes first.
static func _lamp_remark(state: Dictionary) -> String:
	var care: Dictionary = _care(state)
	var done: int = int((care["done"] as Dictionary).get(Care.WATCHED, -1))
	var today: int = int(state["firm"]["day"])
	if done < 0 or today - done > 1 or not str(state["place"]["at"]) in [NetworkSim.GARAGE, OutWork.OFFICE]:
		return ""
	if GuideCareC3.is_seen(state):
		return "" if today != done else "lamp_forgot" if _is_clinic_red(state) else _lamp_back(state)
	if _has_box_forgotten(state, done):
		return "lamp_box_forgot" if today == done else ""
	var seen: Dictionary = state["firm"]["seen"]
	if bool(GuideCareC3.lamp(state).get("sees", false)) or ["lamp_last", "lamp_last_away", "lamp_last_full", "lamp_last_dark"].any(func(id: String) -> bool: return seen.has("remark_" + id)):
		return ""
	var clinic: Array = _on_the_clinic(state)
	if not clinic.is_empty():
		# Why only has something to say about it while it is still dark.
		return "lamp_last_dark" if clinic.all(func(one: Dictionary) -> bool: return str(one["state"]) == Watch.DARK) else ""
	if GuideCareC3.watches(state).any(func(one: Dictionary) -> bool: return int(one["id"]) == Watch.MOST):
		return "lamp_last_full"
	return "lamp_last" if str(state["place"]["at"]) == OutWork.OFFICE else "lamp_last_away"


## Said in front of the lamp, when the player has called and the plug is in again. The last lamp has no green.
static func _lamp_back(state: Dictionary) -> String:
	var well: Array = _on_the_clinic(state).filter(func(one: Dictionary) -> bool: return str(one["state"]) == Watch.OK)
	if well.is_empty() or not bool(GuideCareC3.lamp(state).get("called", false)) or str(state["place"]["at"]) != OutWork.OFFICE:
		return ""
	return "lamp_back_last" if well.all(func(one: Dictionary) -> bool: return int(one["id"]) == Watch.MOST) else "lamp_back"


## A box at the clinic that only keeps what somebody has saved started again on this day, and nothing there has got out to the internet since.
static func _has_box_forgotten(state: Dictionary, day: int) -> bool:
	var clinic: Dictionary = state["firm"]["clinic"]
	if OutWork.is_ok(clinic, "rec_out") or OutWork.is_ok(clinic, "card_out"):
		return false
	return Array(Care.CAN_BE_OFF).any(func(id: String) -> bool:
		var box: Dictionary = (state["devices"] as Dictionary).get(id, {})
		return bool(box.get("present", false)) and int((box.get("started", {}) as Dictionary).get("day", -1)) == day)


static func remark(state: Dictionary, id: String) -> String:
	var all: Dictionary = (GuideCareC2.file()["remarks"] as Dictionary).merged(GuideCare.file()["remarks"], true).merged(GuideCareC3.file()["remarks"])
	return str(all[id]).format(GuideCare.care_values(state))
