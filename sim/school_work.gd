class_name SchoolWork
extends RefCounted
## The work at the school from Agneta's first mail: what she asks for, who goes there, and what the next school morning
## shows. The values and the words are in data/school_talk.json.

const PATH := "res://data/school_talk.json"
const OLD_DAY := "A day off from the job, without pay"  ## a line in the book of older saves
const LIST_READ := "school_list"  ## in Firm.seen
## In SchoolJob.said. The player promised Agneta a day and did not come, and has not answered her since.
const MISSED := "you/missed"
const CAME := "you/came_%d"  ## the player was at the school on the day they had promised
## What changes something at the school. In the evening of the first visit Agneta says no to it.
const CHANGES: PackedStringArray = ["set_pc_address", "set_pc_auto", "set_router_lan", "set_internet", "set_nat", "set_dhcp", "free_lease", "set_extra_address", "add_rule", "remove_rule",
		"change_rule", "move_rule", "set_vlan", "remove_vlan", "set_port_vlan", "set_router_net", "remove_router_net", "set_reach", "connect_cable", "disconnect_cable",
		"place_device", "swap_device", "unplace_device", "set_ports_vlan", "set_name", "set_spanning_tree", "set_ports_shut", "set_secret", "restart_device"]


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


static func value(key: String) -> Variant:
	return (file()["values"] as Dictionary)[key]


## Whether anything may be changed there now. In a lesson, or when somebody of ours has begun in one.
static func may_change(sim: NetworkSim) -> bool:
	var school: SchoolJob = sim.firm.school
	return not sim.firm.errands.is_on() or sim.who != NetworkSim.PLAYER or school.stage in [SchoolJob.RINGS, SchoolJob.RESULT, SchoolJob.AGAIN, SchoolJob.OVER] or is_lesson_day(sim)


## Somebody of ours rings from the school in the middle of the day. Nothing else can be done before that is answered.
static func is_at_work(sim: NetworkSim) -> bool:
	return sim.firm.school.stage == SchoolJob.RINGS


## The day the player has promised Agneta to be there at ten.
static func is_lesson_day(sim: NetworkSim) -> bool:
	return sim.firm.school.stage == SchoolJob.PLANNED and sim.firm.school.self_goes and sim.firm.school.go_day == sim.firm.day


static func check(sim: NetworkSim, type: String) -> Dictionary:
	if is_at_work(sim) and sim.who == NetworkSim.PLAYER and type != "answer_staff":
		return {"ok": false, "code": "AT_WORK", "text": sim.error_text("AT_WORK"), "field": ""}
	if sim.place == SchoolDay.SITE and CHANGES.has(type) and not may_change(sim):
		return {"ok": false, "code": "NOT_IN_THE_EVENING", "text": sim.error_text("NOT_IN_THE_EVENING"), "field": ""}
	return {"ok": true}


# ---------------------------------------------------------------------------
# A new day

static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var firm: Firm = sim.firm
	var school: SchoolJob = firm.school
	if not firm.errands.is_on():
		return out
	if school.stage == SchoolJob.NONE:
		if first_day(firm) == firm.day or (first_day(firm) >= 0 and first_day(firm) < firm.day and GameDate.is_working_day(firm.day)):
			sim.put_in_place(SchoolDay.SITE)
			school.come_to(SchoolJob.MAIL, firm.day)
			school.write("agneta_room", firm.day, {"job": kr(int(value("job")))})
			firm.errands.hang("school", firm.day)
			out.append({"type": "asked_agneta", "day": firm.day, "needs_player": true})
		return out
	out.append_array(Staff.new_day(sim))
	if school.stage == SchoolJob.PLANNED and school.self_goes and firm.day > school.go_day:
		# The day is gone, also when a weekend comes after it. If something was changed, the next school morning shows how.
		if not school.touched and not school.said.has(CAME % school.go_day) and not school.said.has(MISSED):
			school.said.append(MISSED)
		school.come_to(SchoolJob.RESULT if school.touched else SchoolJob.DAYTIME, firm.day)
	if not GameDate.is_working_day(firm.day):
		return out
	if is_lesson_day(sim):
		firm.clock = GameDate.minutes_of(str(value("lesson_day_at")))
		school.alone += 1
		out.append({"type": "lesson_day", "day": firm.day, "needs_player": true})
	if school.said.has(MISSED) and school.stage == SchoolJob.DAYTIME and not school.mails.any(func(one: Dictionary) -> bool: return str(one["id"]) == "agneta_missed" and int(one["day"]) > school.go_day):
		# She waited, and writes about it the next school morning.
		school.write("agneta_missed", firm.day)
		school.day = firm.day
		out.append({"type": "asked_agneta", "day": firm.day, "needs_player": true})
	if school.stage == SchoolJob.RESULT and firm.day > mini(school.day, school.go_day):
		_see_how_it_went(sim, out)
	elif school.stage == SchoolJob.OVER or school.stage == SchoolJob.AGAIN:
		_look_after(sim, out)
		if school.stage == SchoolJob.OVER and school.contract == "" and firm.day >= GameDate.add_working_days(school.day, int(value("asks_again"))) \
				and not school.mails.any(func(one: Dictionary) -> bool: return str(one["id"]) == "agneta_asks"):
			# Her offer has not been answered. She asks once more, and then never again.
			school.write("agneta_asks", firm.day, _pays(sim))
			out.append({"type": "asked_agneta", "day": firm.day, "needs_player": true})
	elif school.stage in [SchoolJob.MAIL, SchoolJob.DAYTIME] and firm.day == GameDate.add_working_days(school.day, int(value("writes_again"))):
		school.write("agneta_again", firm.day)
		school.day = firm.day
		out.append({"type": "asked_agneta", "day": firm.day, "needs_player": true})
	return out


## The first school day after one of the papers on the hooks was done, or -1. The others can hang there. Zeb comes before the school: see after_zeb().
static func first_day(firm: Firm) -> int:
	if not firm.errands.is_on() or firm.school.stage != SchoolJob.NONE:
		return -1
	var last: int = firm.errands.let_go_day()
	return in_term(GameDate.working_day_from(maxi(last + 1, after_zeb(firm, last))))


## The day itself, or the first school day after a break. She does not write when the whole job could no longer be done before the break begins.
static func in_term(day: int) -> int:
	for span: Array in file()["breaks"]:
		var found: int = day
		while _is_between(found, span):
			found += 1
		if found != day:
			return GameDate.working_day_from(found)
	return day


## A span is ["MM-DD", "MM-DD"], both days included. It may go over New Year.
static func _is_between(day: int, span: Array) -> bool:
	var date: Dictionary = GameDate.of(day)
	var at: String = "%02d-%02d" % [int(date["month"]), int(date["day"])]
	return at >= str(span[0]) and at <= str(span[1]) if str(span[0]) <= str(span[1]) else at >= str(span[0]) or at <= str(span[1])


## The day from which Zeb no longer goes before the school, when the first of the papers was done on `papers_done`. Agneta writes while he works for us, when he
## has rung from his first three customers. He goes on ringing after that. Whoever answers "not now", or does not answer, or lets him come seldom, still gets her mail.
static func after_zeb(firm: Firm, papers_done: int) -> int:
	var zeb: Zeb = firm.zeb
	if not zeb.is_on():
		return papers_done + int(value("zeb_at_most")) if Zeb.first_day(firm) >= 0 else 0
	var asked: int = int(zeb.asked[0])
	match zeb.stage:
		Zeb.NOT_NOW:
			return asked + int(value("after_not_now"))
		Zeb.WORKS:
			var calls: int = int(value("zeb_calls"))
			if zeb.done.size() >= calls:
				return mini(int((zeb.done[calls - 1] as Dictionary)["day"]) + int(value("after_zeb")), asked + int(value("zeb_at_most")))
			return asked + int(value("zeb_at_most"))
	return asked + int(value("zeb_unanswered"))


## The first lesson the day after somebody of ours was there. The staff are asked as well.
static func _see_how_it_went(sim: NetworkSim, out: Array[Dictionary]) -> void:
	if not sim.firm.school.without.is_empty() or not bool(sim.how_site(SchoolDay.SITE)["mended"]):
		_write_about(sim, out)
		return
	_thank(sim, out, false)


## True when the lesson the player came for has done what it was for, and nobody at the school notices anything else tomorrow.
static func is_done_today(school: Dictionary) -> bool:
	var later: Dictionary = school["later"]
	return bool(school["touched"]) and bool(school["mended"]) and (later.is_empty() or int(later["day"]) > int(school["morning_day"]))


## The player drives from the school. On that day the lessons go on, and when they are over Agneta has seen how it went and written.
## When it does not work yet the day is still there, and one can drive back.
static func leave(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if is_lesson_day(sim) and not sim.firm.school.said.has(CAME % sim.firm.day):
		sim.firm.school.said.append(CAME % sim.firm.day)
	if not is_lesson_day(sim) or not sim.firm.school.touched or not is_done_today({"touched": true}.merged(sim.how_site(SchoolDay.SITE))):
		return out
	sim.firm.clock = sim.firm.evening()
	_thank(sim, out, true)
	return out


static func _thank(sim: NetworkSim, out: Array[Dictionary], is_today: bool) -> void:
	var school: SchoolJob = sim.firm.school
	var today: int = sim.firm.day
	school.come_to(SchoolJob.OVER, today)
	var id: String = "agneta_works_again" if school.paid else "agneta_thanks_staff"
	if not school.paid and not Staff.is_open():
		id = "agneta_thanks_today" if is_today else "agneta_thanks_alone"
	elif not school.paid and (school.self_goes or not sim.firm.staff.works_here()):
		id = "agneta_thanks_self"
	school.write(id, today, _pays(sim))
	Errands.look(sim)
	if not school.paid:
		school.paid = true
		sim.firm.errands.owed.append({"id": "school", "amount": int(value("job"))})
	out.append({"type": "agneta_thanks", "day": today, "needs_player": true})


static func _pays(sim: NetworkSim) -> Dictionary:
	return {"who": _who(sim), "each": kr(int(Staff.value("school_each"))), "month": kr(int(Staff.value("school_month"))), "job": kr(int(value("job")))}


## Something at the school does not work: who, and what she says about it.
static func _write_about(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var school: SchoolJob = sim.firm.school
	var found: Dictionary = sim.how_site(SchoolDay.SITE)
	var ids: Array = school.without.duplicate()
	for one: Dictionary in found["room"]:
		if not bool(one["ok"]) and not ids.has(one["id"]):
			ids.append(one["id"])
	var pcs: Array = ids.filter(func(id: String) -> bool: return SchoolDay.room(sim).has(id))
	var others: Array = ids.filter(func(id: String) -> bool: return not pcs.has(id))
	school.wrote_about = ids
	school.come_to(SchoolJob.AGAIN, sim.firm.day)
	var id: String = "agneta_pcs"
	if pcs.size() == SchoolDay.room(sim).size():
		id = "agneta_none"
	elif pcs.is_empty():
		id = "agneta_copier" if others == [SchoolDay.COPIER] else "agneta_told" if school.told else "agneta_staff"
	school.write(id, sim.firm.day, {"count": pcs.size(), "pcs": _numbers(pcs), "who": ", ".join(PackedStringArray(others.map(func(one: String) -> String: return sim.device_name(one))))})
	var sheet: Dictionary = sim.firm.errands.paper("school")
	if not sheet.is_empty() and str(sheet["state"]) != Errands.OPEN:
		sheet["state"] = Errands.OPEN
		sheet["done_day"] = -1
	out.append({"type": "agneta_wrote", "day": sim.firm.day, "needs_player": true})


static func _numbers(pcs: Array) -> String:
	var out := PackedStringArray(pcs.map(func(id: String) -> String: return str(id.trim_prefix("s_pc").to_int())))
	return "".join(out) if out.size() < 2 else ", ".join(out.slice(0, -1)) + " and " + out[-1]


## After it is mended. When somebody is without she writes once, and when all of them are on again it is over.
## While the paper about the pupil's joke hangs on the hooks she has said it already. What is still wrong when that one is done she writes about as usual.
static func _look_after(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var school: SchoolJob = sim.firm.school
	if str(sim.firm.errands.paper("care_school").get("state", "")) == Errands.OPEN:
		return
	var found: Dictionary = sim.how_site(SchoolDay.SITE)
	if school.without.is_empty() and bool(found["mended"]):
		if school.stage == SchoolJob.AGAIN:
			_see_how_it_went(sim, out)
		return
	if school.stage == SchoolJob.OVER or not school.without.all(func(id: String) -> bool: return school.wrote_about.has(id)):
		_write_about(sim, out)
	else:
		out.append({"type": "agneta_waits", "day": sim.firm.day, "needs_player": true})


## 1800 as "1 800".
@warning_ignore("integer_division")
static func kr(sum: int) -> String:
	return "%d %03d" % [sum / 1000, sum % 1000] if sum >= 1000 else str(sum)


static func _who(sim: NetworkSim) -> String:
	return str(Staff.info(sim.firm.staff.hired)["called"]) if sim.firm.staff.hired != "" else ""


# ---------------------------------------------------------------------------
# What is said

## What there is to say to this one now. Agneta at the school, or by mail when she has asked about the pay; Jocke in the
## garage; and somebody who has come to the office about the note.
static func lines(sim: NetworkSim, who: String) -> Array:
	var school: SchoolJob = sim.firm.school
	var out: Array = []
	if not sim.firm.errands.is_on():
		return out
	match who:
		"agneta":
			if sim.place == SchoolDay.SITE and (school.stage in [SchoolJob.MAIL, SchoolJob.DAYTIME] or (school.stage == SchoolJob.PLANNED and school.self_goes and not school.touched)):
				out = ["same", "before", "whose", "copier", "daytime"]
				if asked_whose(school.said) > 0:
					out.erase("whose")  # the list has been found
				if school.stage == SchoolJob.DAYTIME:
					out.push_front("come")
				if school.stage != SchoolJob.MAIL and sim.firm.zeb.stage == Zeb.WORKS:
					out.append("zeb")
			elif Sites.is_ours(sim, sim.place) and school.stage in [SchoolJob.DAYTIME, SchoolJob.NOTE]:
				return ["come"]  # an answer to her mail
			elif sim.place == SchoolDay.SITE and school.touched and not school.told and not (sim.how_site(SchoolDay.SITE)["later"] as Dictionary).is_empty():
				out = ["some_days"]
			elif Sites.is_ours(sim, sim.place) and school.stage == SchoolJob.OVER and school.contract != "month":
				if not Staff.is_open():
					return (["care"] if school.contract in ["", "no"] else []) + (["no"] if school.contract == "" else [])
				return (["each"] if school.contract in ["", "no"] else []) + (["month"] if sim.firm.staff.works_here() else []) + (["no"] if school.contract == "" else [])
		"teacher":
			# She is there in the lesson. When it does not work for everybody she can be asked again.
			if sim.place == SchoolDay.SITE and is_lesson_day(sim) and school.touched and sim.firm.clock < GameDate.minutes_of(str((SchoolDay.file()["day"] as Dictionary)["end"])):
				out = ["all"]
		"jocke":
			if sim.place == NetworkSim.GARAGE and school.stage in [SchoolJob.DAYTIME, SchoolJob.NOTE]:
				out = ["ask"] if Staff.is_open() else []
				if school.stage == SchoolJob.NOTE and sim.firm.staff.letters.has("kent_ove"):
					out.append("three")
		_:
			if sim.place == OutWork.OFFICE and sim.firm.staff.met.has(who) and sim.firm.staff.looking:
				return questions(sim, who)
	# A day that came to nothing can be promised once more.
	return out.filter(func(line: String) -> bool: return line == "come" or not school.has_said(who, line))


## The questions that are left for this one. There is time for two.
static func questions(sim: NetworkSim, who: String) -> Array:
	var asked: Array = sim.firm.staff.met.get(who, []) as Array
	if asked.size() >= int(Staff.value("questions")):
		return []
	var all: Array = (Staff.talk(sim.firm, who)["questions"] as Dictionary).keys()
	var known: Array = sim.firm.staff.before.get(who, []) as Array if not sim.firm.spring.is_on() else []
	# What was asked the last time is known, until there is nothing else to ask.
	if all.all(func(line: String) -> bool: return known.has(line) or asked.has(line)):
		known = []
	return all.filter(func(line: String) -> bool: return not asked.has(line) and not known.has(line))


## True for a machine on the list of lent addresses, when Agneta is there to be asked whose it is.
static func can_ask_whose(sim: NetworkSim, who: String, line: String) -> bool:
	return who == "agneta" and sim.place == SchoolDay.SITE and SchoolDay.is_visitor(line) and SchoolDay.list(sim, "s_box").any(func(one: Dictionary) -> bool: return str(one["id"]) == line)


## True when the cause has been in front of the player: the list of what the box has lent has been read, or she has said whose enough of them are.
static func knows_why(firm: Dictionary) -> bool:
	return (firm.get("seen", {}) as Dictionary).has(LIST_READ) or asked_whose(firm["school"]["said"] as Array) >= int(value("ask_whose"))


## How many machines Agneta has been asked about.
static func asked_whose(said: Array) -> int:
	return said.filter(func(line: String) -> bool: return line.begins_with("agneta/v_")).size()


static func say(sim: NetworkSim, who: String, line: String) -> Dictionary:
	var school: SchoolJob = sim.firm.school
	if can_ask_whose(sim, who, line):
		if not school.has_said(who, line):
			school.said.append(who + "/" + line)
		return {"text": SchoolDay.agneta_on(line)}
	if Staff.PEOPLE.has(who):
		(sim.firm.staff.met[who] as Array).append(line)
		return {"text": str(((Staff.talk(sim.firm, who)["questions"] as Dictionary)[line] as Dictionary)["answer"])}
	if who == "teacher":
		return _all_at_once(sim)
	if not school.has_said(who, line):
		school.said.append(who + "/" + line)
	match who + "/" + line:
		"agneta/daytime":
			school.come_to(SchoolJob.DAYTIME, sim.firm.day)
		"agneta/come":
			school.said.erase(MISSED)
			school.come_to(SchoolJob.PLANNED, sim.firm.day)
			school.self_goes = true
			school.go_day = SchoolDay.next_school_day(sim.firm.day)
		"agneta/each", "agneta/month", "agneta/no":
			school.contract = line
		"agneta/care":
			school.contract = "each"
		"agneta/some_days":
			school.told = true
	return {"text": str((((file()["talk"] as Dictionary)[who] as Dictionary)[line] as Dictionary)["answer"]).format(says(sim.firm.day))}


## What the lines can name: the next school day, and what the school pays when all sixteen work.
static func says(day: int) -> Dictionary:
	return {"next_day": str(GameDate.of(SchoolDay.next_school_day(day))["text"]), "job": kr(int(value("job")))}


## Until 25 December 2026 the player lost a day's pay on the morning of that day. In a save from the day itself it is given back.
static func give_back(firm: Firm) -> void:
	if firm.school.stage != SchoolJob.PLANNED or not firm.school.self_goes or firm.school.go_day != firm.day:
		return
	for at: int in range(firm._book.size() - 1, -1, -1):
		var line: Dictionary = firm._book[at]
		if int(line["day"]) != firm.day:
			return
		if str(line["text"]) != OLD_DAY:
			continue
		firm._book.remove_at(at)
		firm.money -= int(line["amount"])
		for later: int in range(at, firm._book.size()):
			firm._book[later]["balance"] = int(firm._book[later]["balance"]) - int(line["amount"])
		for of_month: int in range(firm._month_lines.size() - 1, -1, -1):
			if str(firm._month_lines[of_month]["text"]) == OLD_DAY:
				firm._month_lines.remove_at(of_month)
				return
		return


## The whole room opens a page at the same time. {"text", "seen": what she sees on the screens afterwards, "without": the computers that did not get there}
static func _all_at_once(sim: NetworkSim) -> Dictionary:
	var without: Array = (sim.how_site(SchoolDay.SITE)["room"] as Array).filter(func(one: Dictionary) -> bool: return not bool(one["ok"])).map(func(one: Dictionary) -> String: return str(one["id"]))
	var words: Dictionary = (file()["talk"] as Dictionary)["teacher"]["all"]
	if without.is_empty():
		sim.firm.school.said.append("teacher/all")
		return {"text": str(words["answer"]), "seen": str(words["all"]), "without": []}
	return {"text": str(words["answer"]), "seen": str(words["nobody" if without.size() == SchoolDay.room(sim).size() else "some" if without.size() > 1 else "one"]).format({"pcs": _numbers(without)}), "without": without}


# ---------------------------------------------------------------------------
# The calendar and the state

static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var words: Dictionary = Errands.file()["calendar"]
	var school: SchoolJob = firm.school
	var staff: Staff = firm.staff
	var who: Dictionary = {"who": str(Staff.info(staff.hired)["called"]) if staff.hired != "" else ""}
	if first_day(firm) >= 0:
		out.append({"day": maxi(first_day(firm), GameDate.working_day_from(firm.day + 1)), "text": str(words["school"])})
	if staff.looking and not firm.spring.is_on():
		for one: String in staff.applicants():
			if not staff.letters.has(one):
				out.append({"day": maxi(firm.day + 1, Staff.letter_day(staff, one)), "text": str(words["letter"])})
	match school.stage:
		SchoolJob.PLANNED when school.self_goes and firm.day >= school.go_day:
			# The day itself, in the evening. Whatever was changed there shows on the next school day. With nothing changed, another day can be agreed tomorrow.
			if school.touched:
				out.append({"day": SchoolDay.next_school_day(firm.day), "text": str(words["after"]), "told": true})
			else:
				out.append({"day": firm.day + 1, "text": str(words["after"]), "told": true, "unforeseen": true})
		SchoolJob.PLANNED:
			out.append({"day": maxi(firm.day + 1, school.go_day), "text": str(words["lesson" if school.self_goes else "go"]).format(who), "told": true})
			if not school.self_goes:
				out[-1]["then"] = SchoolDay.next_school_day(int(out[-1]["day"]))  # if all goes well nobody needs the player before that
				out[-1]["then_text"] = str(words["after"])
		SchoolJob.RESULT, SchoolJob.AGAIN:
			out.append({"day": SchoolDay.next_school_day(firm.day), "text": str(words["after"]), "told": true})
	if staff.works_here() and staff.months == 0:
		out.append({"day": OutWork._bill_day_from(firm, firm.day + 1), "text": str(words["salary"]).format(who), "told": true, "then": -1})  # money is no evening
	return out


static func snapshot(sim: NetworkSim) -> Dictionary:
	return {"may_change": may_change(sim), "at_work": is_at_work(sim), "lines": lines(sim, "agneta"), "teacher_lines": lines(sim, "teacher"), "jocke_lines": lines(sim, "jocke"), "taken": SchoolDay.taken(sim), "double": SchoolDay.double(sim)}
