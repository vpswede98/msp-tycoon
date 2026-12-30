class_name CareTalk
extends RefCounted
## What can be said now to each of the people on the evenings from the X-ray pictures on, and what comes of it. The words are in
## data/care_talk.json, under "c1", and those from the evening after the three papers on in data/care_talk_c2.json, under "c2".
## Those from after the Monday are in data/care_talk_c3.json, under "c3". A line is named by its way there: "copy/disk", "copy/catch/think", "xray/you_served".
## Whether a line is true now is asked of the network and of Care.

const WHO: PackedStringArray = ["stellan", "birgitta", "eva", "micke", "tomas", "rolf", "agneta", "eva_night", "marja"]
const ROOT: Dictionary = {"stellan": "stellan", "birgitta": "birgitta", "eva": "eva", "micke": "phone_micke", "tomas": "phone_tomas", "rolf": "rolf", "agneta": "agneta",
		"eva_night": "phone_eva_night", "marja": "marja"}
const C2 := "res://data/care_talk_c2.json"
const C3 := "res://data/care_talk_c3.json"
## Whoever calls from the clinic that night, in what has been said: "marja_phone/come".
const ON_NIGHT_PHONE := "marja_phone"
## Agneta leaves the school's computers on tonight: this and the day, in what has been said. See leaves_on().
const LEFT_ON := "rest/on_"
## Birgitta on the morning after nobody saw it, and whoever picks up at the clinic when we call because of a lamp.
const ON_MORNING_PHONE := "birgitta_phone"
const ON_CLINIC_PHONE := "clinic_phone"
## The computer in the school office stands behind a locked door, so she is the one who updates it when it is all that is left there.
## Noted when Agneta was there and saw that the box had been put right.
const SAW := "care_agneta_papers_saw"
const SCHOOL_OFFICE := "s_office"
const OFFICE_LINE := "rest/office"
## What there is to say against each way to make the copies, before Eva says yes.
const CATCHES: Dictionary = {"disk1": ["same_computer"], "disk2": ["week_old"], "copy_one": ["one_night", "stays_on"], "copy_many": ["stays_on"],
		"copy_treat": ["same_house", "one_night"], "viktor": ["same_computer", "one_night"]}
## Kept beside what has been said: she has tried everything, and all of it was right.
const TICKED := "alone/ticked"
## What can be said more than once. What Birgitta is asked to do in the evenings can be changed back with the copy.
const AGAIN: PackedStringArray = ["try", "port", "port_back", "drive", "drive/yes", "drive/no", "copy/evenings/night", "copy/evenings/day", "alone/you_finished", "prison/you_done", "prison/still_open", "yellow/you_done", "rest/leave_on", OFFICE_LINE]

static var _joined: Dictionary = {}


## Everything that is said in the clinic's autumn, as Care.words() gives it.
static func all_words() -> Dictionary:
	if _joined.is_empty():
		_joined = join(join(OutWork.read_file(Care.TALK)["c1"], OutWork.read_file(C2)["c2"]), OutWork.read_file(C3)["c3"])
	return _joined


## Both in one. What is in the first is never changed: the second only has more of it.
static func join(first: Dictionary, more: Dictionary) -> Dictionary:
	var out: Dictionary = first.duplicate()
	for key: String in more:
		if not out.has(key):
			out[key] = more[key]
		elif out[key] is Dictionary and more[key] is Dictionary:
			out[key] = join(out[key], more[key])
		else:
			push_error("%s is said in two of the files for the clinic" % key)
	return out


# ---------------------------------------------------------------------------
# Eva rings, and somebody else on a night

static func answers_phone(sim: NetworkSim) -> bool:
	return is_night_call(sim) or is_morning_call(sim) or sim.firm.care.stage == Care.XRAY and not sim.firm.care.has_said("eva_phone", "come") and not sim.firm.care.is_done(Care.XRAY)


## The phone rings in the garage because of what is seen at the clinic.
static func is_night_call(sim: NetworkSim) -> bool:
	return str(sim.firm.care.night.get("state", "")) == NightGuest.RANG and not sim.firm.care.has_said(ON_NIGHT_PHONE, "come")


static func _call(sim: NetworkSim) -> Dictionary:
	return Care.words()["marja"]["phone"] if is_night_call(sim) else Care.words()["phone_birgitta"] if is_morning_call(sim) else Care.words()["phone_eva"]


static func _said_to(sim: NetworkSim) -> String:
	return ON_NIGHT_PHONE if is_night_call(sim) else ON_MORNING_PHONE if is_morning_call(sim) else "eva_phone"


static func phone_lines(sim: NetworkSim) -> Array:
	return (_call(sim)["say"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))


## "" only picks it up.
static func on_the_phone(sim: NetworkSim, line: String) -> Dictionary:
	if line == "":
		return {}
	return _answer_on_phone(sim, _call(sim)["say"], _said_to(sim), line)


static func _answer_on_phone(sim: NetworkSim, there_is: Array, said_to: String, line: String) -> Dictionary:
	var is_about_lamp: bool = said_to in [ON_MORNING_PHONE, ON_CLINIC_PHONE]
	sim.firm.care.note_said(said_to, line)
	for one: Dictionary in there_is:
		if str(one["id"]) != line:
			continue
		var out: Dictionary = {"text": _texts(one["answer"], {})}
		for sound: String in ["before", "after"]:
			if one.has(sound):
				out[sound] = str(one[sound])
		if bool(one.get("ends", false)):
			out["ends"] = true
			if is_about_lamp:
				sim.firm.care.lamp["called"] = true
		return out
	return {}


# ---------------------------------------------------------------------------
# The plug that made room for something else

static func clinic_phone() -> String:
	return str(Care.words()["phone_clinic"]["number"])


## Whether an evening of this kind began on the day of the week when a lamp can turn red, and not in the morning after it.
static func is_lamp_day(day: int) -> bool:
	return (Care.value("evenings")[Care.WATCHED]["weekdays"] as Array).any(func(weekday: Variant) -> bool: return int(weekday) == GameDate.weekday_of(day))


static func _is_last_evening(sim: NetworkSim) -> bool:
	var care: Care = sim.firm.care
	return care.stage == Care.WATCHED and not care.is_done(Care.WATCHED) and not bool(care.lamp.get("called", false))


## Birgitta calls when they open, because no lamp had seen it.
static func is_morning_call(sim: NetworkSim) -> bool:
	return _is_last_evening(sim) and not is_lamp_day(sim.firm.care.day)


## A lamp has turned red, and nobody has been asked about it yet. CallClinicCommand asks this.
static func can_call_clinic(sim: NetworkSim) -> bool:
	return _is_last_evening(sim) and is_lamp_day(sim.firm.care.day) and sim.place == OutWork.OFFICE


static func clinic_lines(sim: NetworkSim) -> Array:
	return (Care.words()["phone_clinic"]["say"] as Array).map(func(one: Dictionary) -> String: return str(one["id"])).filter(func(id: String) -> bool: return not sim.firm.care.has_said(ON_CLINIC_PHONE, id))


## Say something to whoever answers at the clinic. "" only calls. {"text", "ends"}, and "before" and "after" with what is heard then.
static func call_clinic(sim: NetworkSim, line: String) -> Dictionary:
	return _answer_on_phone(sim, Care.words()["phone_clinic"]["say"], ON_CLINIC_PHONE, line) if line != "" else {}


# ---------------------------------------------------------------------------
# Who is there

static func is_there(sim: NetworkSim, who: String) -> bool:
	var care: Care = sim.firm.care
	match who:
		"stellan":
			return sim.place == OutWork.CLINIC and CareDoor.is_on_the_phone(sim)
		"birgitta", "eva":
			return sim.place == OutWork.CLINIC and (care.stage in [Care.XRAY, Care.COPY, Care.ALONE, Care.FIX, Care.MONDAY] or Care.C3.has(care.stage))
		"micke":
			return Sites.is_ours(sim, sim.place) and care.has_come_to(Care.LOG)
		"tomas":
			return Sites.is_ours(sim, sim.place) and care.stage == Care.PAPERS and not sim.firm.errands.paper("care_tomas").is_empty()
		"rolf":
			return sim.place == MillWork.MILL and care.stage == Care.PAPERS and not sim.firm.errands.paper("care_mill").is_empty()
		"agneta":
			return sim.place == SchoolDay.SITE and care.stage in [Care.PAPERS, Care.REST]
		"eva_night":
			# She is called from the reception, by somebody who has read what the screen says.
			return sim.place == OutWork.CLINIC and NightGuest.is_on(sim.firm) and sim.firm.has_seen("night_screen")
		"marja":
			# Nobody has time for that before it has stopped.
			return sim.place == OutWork.CLINIC and str(care.night.get("state", "")) in [NightGuest.HELD, NightGuest.CLEAN]
	return false


static func lines(sim: NetworkSim, who: String) -> Array[String]:
	var out: Array[String] = []
	if not sim.firm.care.is_on() or not is_there(sim, who):
		return out
	var found: Array = []
	match who:
		"stellan":
			found = _stellan(sim)
		"birgitta":
			found = _birgitta(sim)
		"eva":
			found = _eva(sim)
		"micke":
			found = _micke(sim)
		"tomas":
			found = _tomas(sim)
		"rolf":
			found = _rolf(sim)
		"agneta":
			found = _agneta(sim)
		"eva_night":
			found = _eva_night(sim)
		"marja":
			found = (Care.words()["marja"]["sit"] as Dictionary).keys().map(func(topic: String) -> String: return "sit/" + topic)
	for line: String in found:
		if AGAIN.has(line) or line.begins_with("copy/catch/") or line.begins_with("copy/change/") or _is_offer(line) or not sim.firm.care.has_said(who, line):
			out.append(line)
	return out


static func _is_offer(line: String) -> bool:
	return line.begins_with("copy/") and CATCHES.has(line.trim_prefix("copy/"))


## Only the lines whose second value is true.
static func _true_ones(pairs: Array) -> Array:
	return pairs.filter(func(pair: Array) -> bool: return bool(pair[1])).map(func(pair: Array) -> String: return str(pair[0]))


static func _stellan(sim: NetworkSim) -> Array:
	var care: Care = sim.firm.care
	if bool(care.door["offered"]):
		return ["drive/yes", "drive/no"]
	var usual: bool = int(care.door["port"]) == int(CareDoor.facts()["port"])
	var made: bool = CareDoor.has_rule(sim)
	return _true_ones([["router", not made and not care.has_said("stellan", "router_made")], ["router_made", made and not care.has_said("stellan", "router")], ["address", true], ["what", true],
			["updates", true], ["section_nine", care.has_said("stellan", "updates")], ["port", usual and CareDoor.other_port(sim) > 0], ["port_back", not usual], ["try", true], ["drive", true]])


static func _birgitta(sim: NetworkSim) -> Array:
	var care: Care = sim.firm.care
	match care.stage:
		Care.COPY:
			var seen: bool = care.old_page >= 0
			var at_night: bool = care.agreed != "" and str(Care.value("copies")[care.agreed]["at"]) == "02:00"
			return _true_ones([["copy/disk", true], ["copy/drawer", true], ["copy/viktor", seen], ["copy/you_page", seen], ["copy/account", seen and care.has_said("birgitta", "copy/viktor")],
					["copy/stopped", seen], ["copy/evenings", care.agreed != ""], ["copy/evenings/night", care.has_said("birgitta", "copy/evenings") and at_night and care.evenings != "night"],
					["copy/evenings/day", care.has_said("birgitta", "copy/evenings") and care.agreed != "" and not at_night and care.evenings != "day"], ["copy/bag", care.agreed == "disk2"], ["copy/done_you", CopyWork.is_done(sim)]])
		Care.ALONE:
			return _true_ones([["alone/you_finished", str(care.mail("eva_alone").get("reply", "")) != "" and not _is_as_it_was(sim) and not (care.has_said("birgitta", TICKED) and bool(Care.found(sim)["alone"]))]])
	return []


## Nobody is finished with what has not been begun: the X-ray computer still answers the reception over nothing but the switch.
static func _is_as_it_was(sim: NetworkSim) -> bool:
	return bool(Care.found(sim)["pictures_work"]) and (Care.found(sim)["gets_at"] as Array).any(func(one: Dictionary) -> bool: return str(one["from"]) == "k_rec" and str(one["way"]) == "switch" and bool(one["answers"]))


static func _eva(sim: NetworkSim) -> Array:
	var care: Care = sim.firm.care
	match care.stage:
		Care.XRAY:
			return _true_ones([["xray/you_served", int(care.door["served"]) >= 0], ["xray/you_drives", int(care.door["drives"]) >= 0]])
		Care.COPY:
			if care.choice != "":
				return (CATCHES[care.choice] as Array).map(func(one: String) -> String: return "copy/catch/" + one) + ["copy/catch/think"]
			if care.agreed != "":
				return ["copy/change/yes", "copy/change/no"]
			return CATCHES.keys().filter(func(way: String) -> bool: return way != "viktor" or care.old_page >= 0).map(func(way: String) -> String: return "copy/" + way)
		Care.MONDAY:
			var answers: Array = (Care.words()["eva"]["monday"]["say"] as Array).map(func(one: Dictionary) -> String: return "monday/" + str(one["id"]))
			return [] if answers.any(func(line: String) -> bool: return care.has_said("eva", line)) else answers
	return []


## On the phone late that night: what has happened, then whether she should pay, and then goodbye.
static func _eva_night(sim: NetworkSim) -> Array:
	var care: Care = sim.firm.care
	if not care.has_said("eva_night", "told"):
		return ["told"]
	return ["bye"] if care.has_said("eva_night", "no") or care.has_said("eva_night", "copy_first") else ["no", "copy_first"]


static func _micke(sim: NetworkSim) -> Array:
	var care: Care = sim.firm.care
	var up: bool = care.has_said("micke", "up")
	var asked: bool = care.has_said("micke", "password") and int(care.micke["asked_day"]) < 0
	var gets_in: Dictionary = Care.found(sim)["micke_now"]
	var work: bool = asked and bool(gets_in["work"])
	var home: bool = asked and bool(gets_in["home"])
	return _true_ones([["lamp/hangs", bool(care.lamp.get("hangs", false))], ["lamp/ring", care.has_come_to(Care.LAMP)], ["up", true], ["tries", up and Knocks.tries_in_a_row(sim) > 1], ["password", up], ["change", work], ["change_home", home and not work], ["from", up],
			["work_address", care.has_said("micke", "from")], ["bye", up]])


static func _tomas(sim: NetworkSim) -> Array:
	var asked: bool = sim.firm.care.has_said("tomas", "old") and not sim.firm.care.has_said("tomas", "take") and not sim.firm.care.has_said("tomas", "gone")
	var old_door: bool = Care._has_old_door(sim)
	return _true_ones([["new", bool(Errands.tomas_gets_in(sim)["ok"]) and sim.firm.care.mail("tomas_no_copy").is_empty()], ["old", true], ["take", asked and old_door], ["gone", asked and not old_door]])


static func _rolf(sim: NetworkSim) -> Array:
	var gone: bool = not PcCare.has_yellow_box(sim)
	var back: bool = sim.firm.care.has_said("rolf", "yellow/you_done") and not sim.firm.care.has_said("rolf", "yellow/back_yes") and not sim.firm.care.has_said("rolf", "yellow/back_ring")
	return _true_ones([["yellow/since", true], ["yellow/says", true], ["yellow/planks", true], ["yellow/you_done", gone and not sim.firm.care.has_said("rolf", "yellow/you_done")], ["yellow/back_yes", gone and back], ["yellow/back_ring", gone and back]])


## The school's computers are on that night, because she was asked in the evening.
static func leaves_on(care: Care, day: int) -> bool:
	return care.has_said("agneta", LEFT_ON + str(day))


static func _agneta(sim: NetworkSim) -> Array:
	if sim.firm.care.stage == Care.REST:
		var is_left: bool = SchoolDay.room(sim).any(func(id: String) -> bool: return not PcCare.is_up_to_date(sim, id, 2))
		if is_left:
			return ["rest/leave_on"] if not leaves_on(sim.firm.care, sim.firm.day) else []
		return [OFFICE_LINE] if UpdatePlan.left_at(sim, SchoolDay.SITE).has(SCHOOL_OFFICE) else []
	# She may have seen for herself that it works, and asked at once: see SAW.
	var saw: bool = sim.firm.has_seen(SAW)
	var asked: bool = saw or sim.firm.care.has_said("agneta", "prison/you_done")
	var reached: bool = not (Care.found(sim)["school_page"] as Array).is_empty()
	var own: bool = SchoolPrank.routers(sim).all(func(id: String) -> bool: return sim.dev(id).password != "")
	return _true_ones([["prison/how", true], ["prison/who", true], ["prison/password", true], ["prison/you_done", bool(sim.how_site(SchoolDay.SITE)["mended"]) and not saw],
			["prison/own_password", asked and own], ["prison/own_network", asked and not own and not reached], ["prison/still_open", asked and reached]])


# ---------------------------------------------------------------------------
# Saying it

static func check(sim: NetworkSim, who: String, line: String) -> Dictionary:
	if not sim.firm.care.is_on() or not WHO.has(who) or who == "stellan" or not is_there(sim, who):
		return NetCommand.refuse("NOT_HERE", sim.error_text("CARE_NOT_HERE"), "who")
	if not lines(sim, who).has(line):
		return NetCommand.refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "line")
	# A call to Tomas takes the room of half an errand, once.
	return Errands.check_room(sim, int(Errands.file()["desk"])) if who == "tomas" and _is_first_to(sim, who) else NetCommand.accept()


static func _is_first_to(sim: NetworkSim, who: String) -> bool:
	return not sim.firm.care.said.any(func(one: String) -> bool: return one.begins_with(who + "/"))


## Returns {"text": [the answer], "ends": true when it ends the call}.
static func say(sim: NetworkSim, who: String, line: String) -> Dictionary:
	var care: Care = sim.firm.care
	var answer: Variant = _answer(sim, who, line)
	var out: Dictionary = {"text": _texts(answer, values(sim, who))}
	if who == "eva" and line.begins_with("monday/"):
		# With the answer the step is over, so nobody has to come back to her to hear this.
		(out["text"] as Array).append_array(Care.words()["eva"]["monday"]["after"])
	if bool(_find(who, line).get("ends", false)):
		out["ends"] = true
	if who == "tomas" and _is_first_to(sim, who):
		sim.firm.errands.used += int(Errands.file()["desk"])
	care.note_said(who, line)
	var last: String = line.get_file()
	match who + "/" + line.get_base_dir():
		"birgitta/alone":
			# She has tried everything herself, so nobody has to tell her once more that it is back.
			if last == "you_finished" and bool(Care.found(sim)["alone"]) and _off_for_birgitta(sim).is_empty():
				care.note_said(who, TICKED)
				if sim.firm.clinic.pause:
					OutWork.set_pause(sim, false)
		"birgitta/copy":
			if last == "bag":
				care.bag = sim.firm.day
		"birgitta/copy/evenings":
			care.evenings = last
		"eva/copy":
			care.choice = last
		"eva/copy/catch":
			care.agreed = care.choice if last != "think" else ""
			care.choice = ""
		"eva/copy/change":
			if last == "yes":
				care.agreed = ""
		"agneta/rest":
			if line == OFFICE_LINE:
				_update_the_office(sim)
			else:
				care.note_said("agneta", LEFT_ON + str(sim.firm.day))
		"marja/sit":
			(care.night["marja"] as Array).append(last)
		"micke/":
			if last in ["change", "change_home"]:
				care.micke["asked_day"] = sim.firm.day
	return out


## The update is in already and only waits for its restart, or it can be fetched now.
static func _can_update_the_office(sim: NetworkSim) -> bool:
	return sim.dev(SCHOOL_OFFICE).patch >= PcCare.safe() or str(PcCare.fetch(sim, SCHOOL_OFFICE)["code"]) == "OK"


static func _update_the_office(sim: NetworkSim) -> void:
	if not _can_update_the_office(sim):
		UpdatePlan.note(sim, SCHOOL_OFFICE, "no_way_out", sim.who)
		return
	if sim.dev(SCHOOL_OFFICE).patch < PcCare.safe():
		PcCare.install(sim, SCHOOL_OFFICE, "net")
	PcCare.restart(sim, SCHOOL_OFFICE)


## The entry with "you" and "answer", or {} for a line whose answer is a part of its own.
static func _find(who: String, line: String) -> Dictionary:
	var here: Dictionary = Care.words()[ROOT[who]]
	var steps: PackedStringArray = line.split("/")
	for at: int in steps.size() - 1:
		here = here.get(steps[at], {})
	var last: String = steps[-1]
	# "drive" is a line, and also the name of what can be answered to it.
	if here.get(last, null) is Dictionary and (here[last] as Dictionary).has("answer"):
		return here[last]
	for key: String in here:
		if here[key] is Array:
			for one: Variant in here[key] as Array:
				if one is Dictionary and str((one as Dictionary).get("id", "")) == last:
					return one
	return {}


static func _answer(sim: NetworkSim, who: String, line: String) -> Variant:
	var found: Dictionary = _find(who, line)
	if who == "agneta" and line == OFFICE_LINE and not _can_update_the_office(sim):
		return found["no_update"]
	if found.has("answer"):
		return found["answer"]
	var part: Dictionary = Care.words()[ROOT[who]][line.get_base_dir()]
	if line == "alone/you_finished":
		return _tried_everything(sim, part)
	return part[line.get_file().trim_prefix("you_").trim_suffix("_you")]


## Everything the clinic needs and does not have, whether it went off before she was asked to wait or after. The pictures are Eva's, and have their own line.
static func _off_for_birgitta(sim: NetworkSim) -> Array:
	var works: Array[String] = OutWork.works(sim)
	var needs: Array = (sim.site_info(OutWork.CLINIC)["needs"] as Array).map(func(need: Dictionary) -> String: return str(need["id"]))
	return needs.filter(func(id: String) -> bool: return id != "pictures" and not works.has(id))


## Birgitta tries one thing at a time, and says what is left.
static func _tried_everything(sim: NetworkSim, part: Dictionary) -> Variant:
	var found: Dictionary = Care.found(sim)
	var off: Array = _off_for_birgitta(sim)
	if not off.is_empty():
		return [SiteTalk.not_yet(off, false), part["not_yet"]["end"]]
	var inside: Array = (found["gets_at"] as Array).map(func(one: Dictionary) -> String: return str(one["from"]))
	var not_yet: Dictionary = part["not_yet"]
	if not bool(found["pictures_work"]):
		return [not_yet["pictures"], not_yet["end"]]
	if inside.is_empty():
		return part["finished"]
	var key: String = "rec_in" if inside.has("k_rec") else "treat_in" if inside.all(func(id: String) -> bool: return id == "k_treat") else "other_in"
	var other: String = str((inside.filter(func(id: String) -> bool: return id != "k_treat") + [""])[0])
	return [str(not_yet[key]).format({"from": DeviceNames.in_text(sim.device_name(other))}), not_yet["end"]]


static func _texts(answer: Variant, filled: Dictionary) -> Array:
	return (answer as Array if answer is Array else [answer]).map(func(one: Variant) -> String: return str(one).format(filled))


# ---------------------------------------------------------------------------
# Stellan

static func check_stellan(sim: NetworkSim, line: String) -> Dictionary:
	if not CareDoor.is_on_the_phone(sim):
		return NetCommand.refuse("NOT_ON_THE_PHONE", sim.error_text("NOT_ON_THE_PHONE"))
	if sim.place != OutWork.CLINIC:
		return NetCommand.refuse("NOT_THERE", sim.error_text("STELLAN_AT_CLINIC"))
	return NetCommand.accept() if lines(sim, "stellan").has(line) else NetCommand.refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "line")


## Returns {"text", "ends"}, and for "try" also "connect" and "tried".
static func ask_stellan(sim: NetworkSim, line: String) -> Dictionary:
	var care: Care = sim.firm.care
	if line == "try":
		var out: Dictionary = CareDoor.knock(sim)
		var words: Dictionary = Care.words()["stellan"]["tried"]
		out["text"] = _texts(words["in" if str(out["tried"]) == "in_first_time" else str(out["tried"])], values(sim, "stellan"))
		if str(out["tried"]) == "in_first_time":
			(out["text"] as Array).push_front(str(words["in_first_time"]))
		if str(care.door["tried"]) == "in":
			out["ends"] = true
		return out
	var filled: Dictionary = values(sim, "stellan")
	match line:
		"port":
			care.door["port"] = CareDoor.other_port(sim)
		"port_back":
			care.door["port"] = int(CareDoor.facts()["port"])
		"drive":
			care.door["offered"] = true
		"drive/yes":
			care.door["drives"] = Care.drive_day(sim.firm)
			care.door["offered"] = false
		"drive/no":
			care.door["offered"] = false
	care.note_said("stellan", line)
	var out: Dictionary = {"text": _texts(_find("stellan", line)["answer"], filled)}
	if bool(_find("stellan", line).get("ends", false)):
		out["ends"] = true
	return out


# ---------------------------------------------------------------------------

## The last line of the sawmill's order list that day, as the screen has it: [for whom, size, length, pieces].
static func last_order(day: int) -> Array:
	var list: Dictionary = OutWork.read_file("res://data/mill_orders.json")
	return (list["orders"] as Array)[(day * int(list["new_each_day"]) + (list["wanted"] as Array).size() - 1) % (list["orders"] as Array).size()]


## What the words can hold. "port" is Stellan's in his call, and otherwise the port of Tomas's new program.
static func values(sim: NetworkSim, who: String = "") -> Dictionary:
	var care: Care = sim.firm.care
	var out: Dictionary = {"phone": Care.value("phone"), "firm": sim.firm.customers.firm_name, "time": GameDate.time_text(sim.firm.clock), "year": int(CareDoor.facts()["year"]),
			"drive_date": GameDate.of(int(care.door["drives"]) if int(care.door["drives"]) >= 0 else Care.drive_day(sim.firm))["text"],
			"xray_ip": Ip.to_text(SiteCheck._address(sim.dev(XrayAlone.machine()))), "price": SchoolWork.kr(int(Care.value("alone")["price"])) + " kr", "setup": SchoolWork.kr(int(Care.value("copy")["setup"])) + " kr",
			"n": Knocks.tries_in_a_row(sim), "patient": Care.value("copy")["patient"], "length": str(last_order(sim.firm.day)[2]).trim_suffix(" m"), "pieces": last_order(sim.firm.day)[3]}
	if who == "stellan":
		out["port"] = CareDoor.other_port(sim) if int(care.door["port"]) == int(CareDoor.facts()["port"]) and CareDoor.other_port(sim) > 0 else int(care.door["port"])
	else:
		out["port"] = Errands.port()
		out["old_port"] = int(sim.firm.customers.doors(Customers.TOMAS, true)[0]["port"])
		out["tomas_home"] = Ip.to_text(sim.home_address(Customers.TOMAS))
	for pair: Array in [["disk1_price", "disk1"], ["disk2_price", "disk2"]]:
		out[pair[0]] = SchoolWork.kr(int(sim.firm.item_info(str(Care.value("copies")[pair[1]]["item"]))["price"])) + " kr"
	for pair: Array in [["one_month", "copy_one"], ["many_month", "copy_many"]]:
		out[pair[0]] = SchoolWork.kr(int(Care.value("copies")[pair[1]]["month"])) + " kr"
	if care.agreed != "":
		out["at"] = Care.value("copies")[care.agreed]["at"]
		out["thing"] = str(Care.words()["copies"][care.agreed]["name"]).to_lower()
	if not care.school.is_empty():
		out["maths_day"] = GameDate.of(int(care.school["day"]))["text"]
		out["next_maths"] = GameDate.of(SchoolPrank.maths_after(sim.firm.day))["text"]
		for key: String in ["before_first", "before_last", "odd_first"]:
			out[key] = care.school[key]
	return out
