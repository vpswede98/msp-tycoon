class_name CareErrand
extends RefCounted
## Somebody of ours takes the school's paper or the sawmill's, with lines the player has ticked. They go the next working day, or Zeb the next day
## he can, and send the same commands as the player does, under their own name. They do what is on the paper and nothing else, and tell what they left as it was.
##
## What was ticked is written on the paper itself, in Firm.errands.papers, so it is saved and shown together with it:
## "sent": {"who", "lines", "day"} until they have been there, and then "tells": {"who", "day", "said": [{"id", "values"}]}. The words are in
## data/care_talk.json, under "staff".

const LINES: Dictionary = {"care_school": ["range", "password"], "care_mill": ["update", "restart", "saw_off"]}


## The same for the papers about the rest of the computers.
const REST_LINES: Dictionary = {"rest_mill": ["update_rest", "restart_rest", "let_in", "saw_off", "try_after"], "rest_school": ["update_rest", "restart_rest", "try_after"]}


static func _all() -> Array:
	return LINES.keys() + REST_LINES.keys()


static func _lines_of(errand: String) -> Array:
	return LINES[errand] if LINES.has(errand) else REST_LINES.get(errand, [])


## Who can take a paper now: {"who", "kind": "zeb" or "staff", "called"}, or {}. When Zeb works for us it is always him.
static func goer(sim: NetworkSim) -> Dictionary:
	if Care.is_c2_open() and ZebDays.can_go(sim):
		return {"who": Zeb.WHO, "kind": "zeb", "called": called(Zeb.WHO)}
	var staff: Staff = sim.firm.staff
	return {"who": staff.hired, "kind": "staff", "called": called(staff.hired)} if staff.works_here() else {}


static func called(who: String) -> String:
	return "Zeb" if who == Zeb.WHO else str(Staff.info(who)["called"])


## True for somebody who works for us, whoever it is.
static func is_ours(firm: Firm, who: String) -> bool:
	return who != "" and (who == firm.staff.hired or (who == Zeb.WHO and firm.zeb.stage == Zeb.WORKS))


## The same for the state, with "day" and "why" when the first day they can go is later than the next working day. {} when they never can.
static func goer_facts(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = goer(sim)
	if out.is_empty() or str(out["kind"]) != "zeb":
		return out
	var day: int = go_day(sim, "")
	if day < 0:
		return {}
	var first: int = GameDate.working_day_from(sim.firm.day + 1)
	if day > first:
		out["day"] = day
		out["why"] = str(Care.c2("rest")["why"][_why_later(sim, first, day)])
	return out


static func _why_later(sim: NetworkSim, first: int, day: int) -> String:
	if ZebDays.is_exam(first):
		return "exam"
	if _taken(sim, "").has(first):
		return "sent"
	if ZebDays.is_taken(sim, first):
		return "call"
	if ZebAlone.keeps_him_home(sim.firm, first) and not (sim.firm.zeb.deal == "free" and ZebDays.out_this_month(sim.firm, first, _taken(sim, ""))):
		return "mum"
	return "free" if sim.firm.zeb.deal == "free" else "exam" if range(first, day).any(func(at: int) -> bool: return ZebDays.is_exam(at)) else "sent"


static func check_send(sim: NetworkSim, errand: String, lines: Array) -> Dictionary:
	if not _all().has(errand) or str(sim.firm.errands.paper(errand).get("state", "")) != Errands.OPEN:
		return NetCommand.refuse("NO_SUCH_ERRAND", sim.error_text("SEND_NO_PAPER"), "errand")
	if goer(sim).is_empty() or go_day(sim, errand) < 0:
		return NetCommand.refuse("NOBODY", sim.error_text("SEND_NOBODY"))
	if lines.is_empty() or not lines.all(func(line: Variant) -> bool: return line is String and _lines_of(errand).has(line) and lines.count(line) == 1):
		return NetCommand.refuse("BAD_VALUE", sim.error_text("SEND_LINES"), "lines")
	return NetCommand.accept()


## Sending somebody again before they have gone is the same paper with other lines on it. Returns {"go_day"}.
static func send(sim: NetworkSim, errand: String, lines: Array) -> Dictionary:
	var day: int = go_day(sim, errand)
	# In the order they are done, whatever order they were ticked in.
	sim.firm.errands.paper(errand)["sent"] = {"who": goer(sim)["who"], "lines": _lines_of(errand).filter(func(line: String) -> bool: return lines.has(line)), "day": day}
	ZebDays.make_room(sim.firm)
	return {"go_day": day}


## Something has been agreed about Zeb's days. A paper that he was to go with on one he does not work any more gets another day.
static func plan_again(sim: NetworkSim) -> void:
	for errand: String in _all():
		var going: Dictionary = sent(sim, errand)
		if going.is_empty() or str(going["who"]) != Zeb.WHO or ZebDays.arrives(sim.firm, int(going["day"])) >= 0:
			continue
		going["day"] = go_day(sim, errand)
		if int(going["day"]) < 0:
			sim.firm.errands.paper(errand).erase("sent")


## The days of the other papers that are on their way.
static func _taken(sim: NetworkSim, errand: String) -> Array:
	var out: Array = []
	for other: String in _all():
		if other != errand and not sent(sim, other).is_empty():
			out.append(int(sent(sim, other)["day"]))
	return out


## The first working day they are not on another errand, or -1 when they no longer work here by then.
static func go_day(sim: NetworkSim, errand: String) -> int:
	var taken: Array = _taken(sim, errand)
	if str(goer(sim).get("who", "")) == Zeb.WHO:
		return ZebDays.next_day(sim, sim.firm.day, taken)
	var staff: Staff = sim.firm.staff
	var day: int = GameDate.working_day_from(maxi(sim.firm.day + 1, staff.since))
	while taken.has(day) or _is_at_school(sim, day):
		day = GameDate.working_day_from(day + 1)
	return day if staff.end_day < 0 or day <= staff.end_day else -1


## They are at the school that day for the work that Agneta asked for: see StaffErrand.
static func _is_at_school(sim: NetworkSim, day: int) -> bool:
	var school: SchoolJob = sim.firm.school
	return school.stage in [SchoolJob.PLANNED, SchoolJob.RINGS] and not school.self_goes and school.go_day == day


## Something else has taken today since the paper was written.
static func _is_busy(sim: NetworkSim, who: String) -> bool:
	if who != Zeb.WHO:
		return _is_at_school(sim, sim.firm.day)
	return sim.people.has(who) or ZebDays.is_taken(sim, sim.firm.day) or (sim.firm.zeb.deal == "free" and ZebDays.out_this_month(sim.firm, sim.firm.day))


## Who is on their way with this paper: {"who", "lines", "day"}, or {}.
static func sent(sim: NetworkSim, errand: String) -> Dictionary:
	var out: Variant = sim.firm.errands.paper(errand).get("sent", {})
	if not out is Dictionary or not (out as Dictionary).get("lines", null) is Array or not (out as Dictionary).get("day", null) is int or not (out as Dictionary).get("who", null) is String:
		return {}
	return out


static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for errand: String in _all():
		var paper: Dictionary = sim.firm.errands.paper(errand)
		var going: Dictionary = sent(sim, errand)
		if going.is_empty():
			continue
		var who: String = str(going["who"])
		# The player was there first, or they have left the firm.
		if str(paper["state"]) != Errands.OPEN or who != str(goer(sim).get("who", "")):
			paper.erase("sent")
		elif int(going["day"]) <= sim.firm.day and _is_busy(sim, who):
			# Something was written down later for the same day. This one waits.
			going["day"] = go_day(sim, errand)
			if int(going["day"]) < 0:
				paper.erase("sent")
		elif int(going["day"]) <= sim.firm.day:
			paper.erase("sent")
			out.append(_go(sim, who, errand, going["lines"]))
	return out


## Everything they have to tell about this errand, in their own words: [one text for each thing].
static func told(sim: NetworkSim, errand: String) -> Array:
	var tells: Variant = sim.firm.errands.paper(errand).get("tells", {})
	if not tells is Dictionary or not (tells as Dictionary).get("said", null) is Array:
		return []
	var words: Dictionary = (Care.words()["staff"]["tells"] as Dictionary).get(tells.get("who", ""), {})
	return (tells["said"] as Array).filter(func(one: Variant) -> bool: return one is Dictionary and words.has(one.get("id", "")) and one.get("values", null) is Dictionary) \
			.map(func(one: Dictionary) -> String: return str(words[one["id"]]).format(one["values"]))


# ---------------------------------------------------------------------------

static func _go(sim: NetworkSim, who: String, errand: String, lines: Array) -> Dictionary:
	var clock: int = sim.firm.clock
	var came: int = ZebDays.there_at(sim.firm.day) if who == Zeb.WHO else GameDate.minutes_of(str(Staff.value("at")))
	sim.firm.clock = came
	if not sim.people.has(who):
		sim.add_person(who)
	var said: Array = []
	var goes_again: bool = false
	SlipRunner.act(sim, who, GoCommand.new(str(Care.paper_info(errand)["place"])))
	match errand:
		"care_school":
			_school(sim, who, lines, said)
		"care_mill":
			_mill(sim, who, lines, said)
		_:
			goes_again = _rest(sim, who, errand, lines, said)
	_as_they_write(who, said)
	var at: int = sim.firm.clock
	# He has gone home before anything is saved: a save where Zeb stands somewhere without a call is not a sound one.
	sim.remove_person(who)
	sim._school_found = {}
	sim._site_found = {}
	sim._settle()
	sim.firm.clock = clock
	if who == Zeb.WHO:
		ZebDays.note_paper(sim, errand, at - came)
	var paper: Dictionary = sim.firm.errands.paper(errand)
	paper["tells"] = {"who": who, "day": sim.firm.day, "said": said}
	# There was only too little time. They take the same paper with them on their next day, and nobody has to write it again.
	if goes_again and str(paper["state"]) == Errands.OPEN and go_day(sim, errand) >= 0:
		send(sim, errand, lines)
	return {"type": "staff_errand", "day": sim.firm.day, "who": who, "at": at, "errand": errand, "for": CareWork.words("places")[errand], "said": "\n".join(PackedStringArray(told(sim, errand))),
			"done": str(paper["state"]) == Errands.DONE, "needs_player": str(paper["state"]) != Errands.DONE and sent(sim, errand).is_empty()}


## One command from them. Zeb is paid by the hour, so his clock goes on.
static func _do(sim: NetworkSim, who: String, command: NetCommand) -> Dictionary:
	var reply: Dictionary = SlipRunner.act(sim, who, command)
	if who == Zeb.WHO:
		sim.firm.clock += int(reply.get("minutes", 0))
	return reply


## The time the saw is off, for whoever waits for it.
static func _saw_off_at(sim: NetworkSim, who: String) -> int:
	return ZebDays.saw_off_at(sim.firm, sim.firm.day) if who == Zeb.WHO else GameDate.minutes_of(str(Staff.value("again_at")))


static func _tell(said: Array, id: String, values: Dictionary = {}) -> void:
	said.append({"id": id, "values": values})


## Zeb and Malin write names with small letters, and Zeb leaves out the apostrophe.
static func _as_they_write(who: String, said: Array) -> void:
	if not who in [Zeb.WHO, "malin"]:
		return
	for one: Dictionary in said:
		for key: String in ["pcs", "device", "things"]:
			if (one["values"] as Dictionary).has(key):
				var text: String = str(one["values"][key]).to_lower()
				one["values"][key] = text.replace("'", "") if who == Zeb.WHO else text


## The front row and the box's password.
static func _school(sim: NetworkSim, who: String, lines: Array, said: Array) -> void:
	var was: Dictionary = sim.firm.care.school
	var off: Array = _off(sim)
	if off.is_empty() and lines.has("range"):
		_tell(said, "already")
	elif lines.has("range"):
		var refused: Dictionary = {}
		for command: NetCommand in _put_right(sim):
			var reply: Dictionary = _do(sim, who, command)
			if not bool(reply["ok"]) and refused.is_empty():
				refused = reply
		off = _off(sim)
		if not refused.is_empty():
			_tell(said, "refused", {"text": refused["text"]})
		elif not off.is_empty():
			_tell(said, "still", {"pcs": SchoolWork._numbers(off)})
		else:
			_tell(said, "range_typed" if str(was["how"]) == "typed" else "range", {"odd_first": was["odd_first"], "before_first": was["before_first"], "before_last": was["before_last"]})
	elif not off.is_empty():
		_tell(said, "front_row_off", {"pcs": SchoolWork._numbers(off)})
	var open: Array = _pages(sim)
	# With no address in the whole room no computer there gets to the page. They stand beside the box all the same.
	var box: String = str(was["router"])
	if open.is_empty() and not off.is_empty() and box != "" and sim.has_device(box) and sim.dev(box).password == "":
		open.append(box)
	if lines.has("password"):
		for router_id: String in open:
			_do(sim, who, SetPasswordCommand.new(router_id))
		if not open.is_empty():
			_tell(said, "password")
	elif not open.is_empty() and off.is_empty():
		_tell(said, "password_missing")
	if said.is_empty():
		_tell(said, "already")


static func _off(sim: NetworkSim) -> Array:
	var have: Array = StaffErrand.room_now(sim)
	return SchoolDay.room(sim).filter(func(id: String) -> bool: return not have.has(id))


## The routers whose page the pupils can open with the password it came with.
static func _pages(sim: NetworkSim) -> Array:
	var out: Array = []
	for one: Dictionary in SchoolPrank.page_from(sim):
		if not out.has(one["router"]):
			out.append(one["router"])
	return out


## What the pupil changed, changed back: what the box hands out, or the gateway typed in on the front row, which is taken from a computer that works.
static func _put_right(sim: NetworkSim) -> Array[NetCommand]:
	var out: Array[NetCommand] = []
	var was: Dictionary = sim.firm.care.school
	if str(was["how"]) == "range":
		out.append(SetDhcpCommand.new(str(was["router"]), true, str(was["before_first"]), str(was["before_last"]), int(was["net"])))
		return out
	var good: Array = SchoolDay.room(sim).filter(func(id: String) -> bool: return not SchoolPrank.front_row().has(id))
	for id: Variant in SchoolPrank.front_row():
		var pc: NetworkSim.SimDevice = sim.dev(str(id))
		if not pc.auto and Ip.to_text(pc.gateway) == str(was["odd_first"]):
			var port: NetworkSim.SimPort = pc.ports[pc.port_order[0]]
			out.append(SetPcAddressCommand.new(pc.id, Ip.to_text(port.ip), Ip.to_text(port.mask), Ip.to_text(sim.dev(str(good[0])).gateway), Ip.to_text(pc.dns) if pc.dns >= 0 else ""))
	return out


## The yellow box. Nobody gets to the computer while the saw is on, so whoever has not been told to wait for it comes home again.
static func _mill(sim: NetworkSim, who: String, lines: Array, said: Array) -> void:
	var pc: String = str(Care.value("updates")["machine"])
	if not lines.has("saw_off"):
		return _tell(said, "mill_saw_on")
	# The saw is off while Rolf eats, and when they stop for the day.
	sim.firm.clock = maxi(sim.firm.clock, _saw_off_at(sim, who))
	if lines.has("update") and sim.dev(pc).patch == 0:
		var reply: Dictionary = _do(sim, who, InstallUpdateCommand.new(pc))
		if not bool(reply["ok"]):
			return _tell(said, "mill_not_fetched", {"text": reply["text"]})
	if lines.has("restart"):
		_do(sim, who, RestartPcCommand.new(pc))
	_tell(said, "mill_done" if PcCare.is_up_to_date(sim, pc) else "mill_no_restart" if sim.dev(pc).patch > 0 else "mill_no_update", {"pieces": CareTalk.last_order(sim.firm.day)[3]})


# ---------------------------------------------------------------------------
# The rest of the computers

## As many as there is time for, the one in the saw house last, when the saw is off. What was let in is lost if the computer is restarted after it.
## True when time was all that was missing, and some of them are done.
static func _rest(sim: NetworkSim, who: String, errand: String, lines: Array, said: Array) -> bool:
	var facts: Dictionary = Care.c2("rest")
	var place: String = str(Care.c2("papers")[errand]["place"])
	var came_to: Dictionary = {"done": [], "waits": [], "late": [], "refused": ""}
	var saw: String = str(facts["saw"])
	var left: Array = UpdatePlan.left_at(sim, place)
	if left.is_empty():
		_tell(said, "already")
	elif lines.has("update_rest") or lines.has("restart_rest"):
		for id: String in left:
			if id != saw:
				_one_pc(sim, who, place, id, lines, came_to)
	if lines.has("let_in"):
		_let_in(sim, who, place, facts["let_in"], said)
	if left.has(saw) and not lines.has("saw_off"):
		_tell(said, "mill_saw_on")
	elif left.has(saw) and (lines.has("update_rest") or lines.has("restart_rest")):
		sim.firm.clock = maxi(sim.firm.clock, _saw_off_at(sim, who))
		_one_pc(sim, who, place, saw, lines, came_to)
	if not (came_to["done"] as Array).is_empty():
		_tell(said, "rest_done", {"pcs": _names(sim, came_to["done"])})
	if not (came_to["waits"] as Array).is_empty():
		_tell(said, "rest_no_restart", {"pcs": _names(sim, came_to["waits"])})
	if str(came_to["refused"]) != "":
		_tell(said, "mill_not_fetched", {"text": came_to["refused"]})
	if not (came_to["late"] as Array).is_empty():
		_tell(said, "rest_left", {"pcs": _names(sim, came_to["late"])})
	if not left.is_empty() and not lines.has("update_rest") and left.any(func(id: String) -> bool: return sim.dev(id).patch < PcCare.safe()):
		_tell(said, "mill_no_update")
	if lines.has("try_after"):
		_try(sim, who, place, said)
	elif not left.is_empty():
		_tell(said, "rest_not_tried")
	return not (came_to["done"] as Array).is_empty() and not (came_to["late"] as Array).is_empty() and (came_to["waits"] as Array).is_empty() and str(came_to["refused"]) == ""


## One computer, when there is time for it before they have to be home.
static func _one_pc(sim: NetworkSim, who: String, place: String, id: String, lines: Array, came_to: Dictionary) -> void:
	var slips: Array = []
	var minutes: int = 0
	if lines.has("update_rest") and sim.dev(id).patch < PcCare.safe():
		slips.append({"id": "update", "op": "update", "device": id})
		minutes += sim.firm.minutes_for("install_update")
	if lines.has("restart_rest") and (sim.dev(id).restart or not slips.is_empty()):
		slips.append({"id": "restart", "op": "restart", "device": id})
		minutes += sim.firm.minutes_for("restart_pc")
	if slips.is_empty():
		if sim.dev(id).restart:
			(came_to["waits"] as Array).append(id)
		return
	if sim.firm.clock + minutes > GameDate.minutes_of(str(Care.c2("rest")["home_by"]["zeb" if who == Zeb.WHO else "staff"])):
		(came_to["late"] as Array).append(id)
		return
	var how: Array = SlipRunner.run(sim, who, place, slips)["said"]
	if not how.is_empty() and str(how[0]["id"]) == "update" and str(how[0]["how"]) == SlipRunner.REFUSED:
		if str(came_to["refused"]) == "":
			came_to["refused"] = str(how[0]["text"])
		UpdatePlan.note(sim, id, "no_way_out", who)
	elif PcCare.is_up_to_date(sim, id, PcCare.safe()):
		(came_to["done"] as Array).append(id)
	elif sim.dev(id).restart:
		(came_to["waits"] as Array).append(id)


static func _let_in(sim: NetworkSim, who: String, place: String, what: Dictionary, said: Array) -> void:
	var id: String = str(what["device"])
	var slip: Dictionary = {"id": "let_in", "op": "let_in", "device": id, "proto": str(what["proto"]), "port": int(what["port"]), "from": str(what["from"])}
	var how: Array = SlipRunner.run(sim, who, place, [slip])["said"]
	if how.is_empty():
		return
	var values: Dictionary = {"port": int(what["port"]), "device": _names(sim, [id]), "text": how[0]["text"]}
	_tell(said, "rest_let_in" if str(how[0]["how"]) == SlipRunner.DONE else "rest_let_in_refused", values)


## What they use there, tried from their own computers.
static func _try(sim: NetworkSim, who: String, place: String, said: Array) -> void:
	var facts: Dictionary = Care.c2("rest")
	var slips: Array = []
	for need: String in (facts["needs"] as Dictionary).get(place, []) as Array:
		slips.append({"id": need, "op": "try", "site": place, "need": need, "if_not": SlipRunner.GO_ON})
	if (facts["tries"] as Dictionary).has(place):
		var what: Dictionary = facts["tries"][place]
		for from: String in what["from"] as Array:
			slips.append({"id": from, "op": "try", "from": from, "address": str(what["address"]), "port": int(what["port"]), "proto": str(what["proto"]), "if_not": SlipRunner.GO_ON})
	var off := PackedStringArray()
	for one: Dictionary in SlipRunner.run(sim, who, place, slips)["said"]:
		if str(one["how"]) != SlipRunner.WORKS:
			off.append(str(facts["things"][one["id"]]))
	if off.is_empty():
		_tell(said, "rest_tried")
	else:
		_tell(said, "rest_tried_fails", {"things": _list(off)})


## The computers as they would say it, those in the computer room together.
static func _names(sim: NetworkSim, ids: Array) -> String:
	var words: Dictionary = Care.c2("rest")["names"]
	var room: Array = ids.filter(func(id: String) -> bool: return SchoolDay.room(sim).has(id))
	var out := PackedStringArray()
	if room.size() == SchoolDay.room(sim).size():
		out.append(str(words["room_all"]))
	elif not room.is_empty():
		out.append(str(words["room_one" if room.size() == 1 else "room_some"]).format({"n": SchoolWork._numbers(room)}))
	for id: String in ids:
		if not room.has(id):
			out.append(str(words.get(id, sim.device_name(id))))
	return _list(out)


static func _list(parts: PackedStringArray) -> String:
	return "".join(parts) if parts.size() < 2 else ", ".join(parts.slice(0, -1)) + " and " + parts[-1]
