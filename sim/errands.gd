class_name Errands
extends RefCounted
## What waits on the hooks on the office wall, and how much of it a day has room for. There is no clock: going to
## a customer takes the room of one errand, and what can be done from a desk of our own the room of half of one. Room is counted
## in halves. What waiting leads to stands on the paper, before anybody has chosen.
##
## The first day of it is small: three papers, and room for two. The words and the
## values are in data/errands.json. Whether an errand is done is always asked of the network.

const PATH := "res://data/errands.json"
const NONE := "none"
const OPEN := "open"
const DONE := "done"
const LOST := "lost"
const CARD := "k_card/eth0"

## Whether anything of this comes at all: "open_school" in data/site_work.json. A test can say otherwise, as with OutWork.forced.
static var forced: int = -1

## The first day of it, or -1.
var began: int = -1
## The papers: [{"id", "hook": 1 to 4, "day", "state", "done_day", "rang": [what was said on the phone], "warned"}], and "calls" and "hears" once somebody who only talks has been rung. A paper stays until somebody has seen that it is done.
var papers: Array = []
## The room used today, in halves, and where the player has been.
var used: int = 0
var been: Array = []
## Whose papers have been called about today. The first call to somebody takes room, and the next ones to them that day do not.
var called: Array = []
## The player has stood in front of the hooks since the last paper was hung up.
var read: bool = false
## What has been earned and is paid on the 25th: [{"id", "amount"}].
var owed: Array = []
## The ends of the cable the cleaner pulled out.
var pulled: Array = []


static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH)["open_school"])


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


static func knows(id: String) -> bool:
	return (file()["papers"] as Dictionary).has(id) or Care.papers().has(id)


static func info(id: String) -> Dictionary:
	if Care.papers().has(id):
		return Care.paper_info(id)
	return (file()["papers"] as Dictionary)[id]


func reset() -> void:
	var fresh := Errands.new()
	for key: String in to_save():
		set(key, fresh.get(key))


func is_on() -> bool:
	return began >= 0


func to_save() -> Dictionary:
	return {"began": began, "papers": papers.duplicate(true), "used": used, "been": been.duplicate(), "called": called.duplicate(), "read": read, "owed": owed.duplicate(true), "pulled": pulled.duplicate()}


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = to_save()
	var usable: Dictionary = {}
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, [] if key == "called" else null))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	for one: Variant in usable["papers"] as Array:
		if not one is Dictionary or not (one as Dictionary).has_all(["id", "hook", "day", "state", "done_day", "rang", "warned"]) \
				or not knows(str(one["id"])) or not str(one["state"]) in [OPEN, DONE, LOST] or not one["day"] is int or not one["done_day"] is int \
				or not one["rang"] is Array or not one["warned"] is bool or not _are_calls(one):
			return false
	for one: Variant in usable["owed"] as Array:
		if not one is Dictionary or not (one as Dictionary).get("amount", null) is int or not (one as Dictionary).get("id", null) is String:
			return false
	if (usable["called"] as Array).any(func(one: Variant) -> bool: return not one is String or not knows(one) or (usable["called"] as Array).count(one) > 1):
		return false
	if ((usable["been"] as Array) + (usable["pulled"] as Array)).any(func(one: Variant) -> bool: return not one is String) or int(usable["used"]) < 0:
		return false
	for key: String in usable:
		set(key, usable[key])
	return true


## True when the calls written on a paper are some that can have been made.
static func _are_calls(one: Dictionary) -> bool:
	var calls: Variant = one.get("calls", 0)
	var hears: Variant = one.get("hears", 0)
	if not calls is int or not hears is int:
		return false
	if not only_talks(str(one["id"])):
		return calls == 0 and hears == 0
	var words: Dictionary = info(str(one["id"]))["phone"]
	var lines: Dictionary = words["lines"]
	var rang: Array = one["rang"]
	return calls >= 0 and calls <= 2 + (words["later"] as Array).size() and hears >= 0 and hears <= (0 if calls == 0 else lines.size() - rang.size()) \
			and rang.all(func(line: Variant) -> bool: return line is String and lines.has(line) and rang.count(line) == 1)


func paper(id: String) -> Dictionary:
	for one: Dictionary in papers:
		if str(one["id"]) == id:
			return one
	return {}


func open_papers() -> Array:
	return papers.filter(func(one: Dictionary) -> bool: return str(one["state"]) == OPEN)


## How many halves a day has: the first one has less.
func room() -> int:
	return int(file()["room_first"]) if not (papers.any(func(one: Dictionary) -> bool: return str(one["id"]) == "school")) else int(file()["room"])


## The papers that anybody but the school has on the hooks.
func small_papers() -> Array:
	return papers.filter(func(one: Dictionary) -> bool: return str(one["id"]) != "school")


## The day from which nothing else waits for the papers: one of them is away, or they have hung there long enough. What is left can be done
## whenever the player likes. -1 while that is not so yet.
func let_go_day() -> int:
	if not is_on():
		return -1
	var days: Array = small_papers().filter(func(one: Dictionary) -> bool: return str(one["state"]) != OPEN).map(func(one: Dictionary) -> int: return int(one["done_day"]))
	return int(days.min()) if not days.is_empty() else began + int(file()["let_go_after"])


## A paper with this on it waits on its hook, for as long as the player likes.
func is_hanging(id: String) -> bool:
	return open_papers().any(func(one: Dictionary) -> bool: return str(one["id"]) == id)


## True while the papers keep the days from passing: none of them has been done.
func is_first_choice() -> bool:
	return is_on() and small_papers().all(func(one: Dictionary) -> bool: return str(one["state"]) == OPEN)


func left() -> int:
	return maxi(0, room() - used)


func hang(id: String, today: int) -> void:
	var taken: Array = open_papers().map(func(one: Dictionary) -> int: return int(one["hook"]))
	var hook: int = 1
	while taken.has(hook):
		hook += 1
	papers.append({"id": id, "hook": hook, "day": today, "state": OPEN, "done_day": -1, "rang": [], "warned": false})
	read = false


# ---------------------------------------------------------------------------
# The day

## The storm at the sawmill is done with, and Rolf has given our number to the school.
static func _may_begin(sim: NetworkSim) -> bool:
	if not is_open() or sim.firm.errands.is_on() or not Sites.is_known(sim, MillWork.MILL) or not Sites.is_known(sim, OutWork.OFFICE):
		return false
	return MillWork.is_settled(sim.firm) and is_quiet(sim)


## Nobody anywhere is in trouble, so three small things in one morning are not on top of something else.
static func is_quiet(sim: NetworkSim) -> bool:
	return OutWork.is_late_open(sim.firm, sim.firm.day) and OutWork._is_quiet(sim) and ClinicOutage.off(sim).is_empty() and sim.firm.clinic.has_come_to(ClinicJob.PAID) \
			and MillWork.off(sim).is_empty() and sim.firm.office.page == ""


static func _cable_at(sim: NetworkSim, port_id: String) -> int:
	return sim._port(port_id).cable_id


static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var errands: Errands = sim.firm.errands
	var out: Array[Dictionary] = []
	errands.used = 0
	errands.been = []
	errands.called = []
	for one: Dictionary in errands.papers:
		if one.has("hears"):
			one["hears"] = 0  # nobody stays on the line until the next evening
	if _may_begin(sim):
		begin(sim)
		out.append({"type": "errands", "day": sim.firm.day, "needs_player": true})
		return out
	if not errands.is_on():
		return out
	look(sim)
	for one: Dictionary in errands.open_papers():
		var facts: Dictionary = info(str(one["id"]))
		if facts.has("lost_after") and sim.firm.day >= lost_day(one):
			_lose(sim, one)
			out.append({"type": "errand_lost", "day": sim.firm.day, "errand": one["id"], "needs_player": str(one["id"]) != PerDoor.ID})  # that is told when there is something else to come in for
		elif facts.has("lost_after") and not bool(one["warned"]) and sim.firm.day >= warn_day(one):
			one["warned"] = true
			out.append({"type": "errand_warned", "day": sim.firm.day, "errand": one["id"], "needs_player": true})
	if keeps_us(sim.firm) and not sim.firm.has_seen(left_key(sim.firm)):
		out.append({"type": "errands_wait", "day": sim.firm.day, "needs_player": true})
	return out


## The last evening for it. Whoever wrote the paper has rung once more.
static func warn_day(one: Dictionary) -> int:
	return GameDate.add_working_days(int(one["day"]), int(info(str(one["id"]))["lost_after"]) - 1)


## The day somebody else has done it.
static func lost_day(one: Dictionary) -> int:
	return GameDate.add_working_days(int(one["day"]), int(info(str(one["id"]))["lost_after"]))


## The way home leads to the day somebody else does it. That can be past a weekend.
static func _is_lost_next(sim: NetworkSim, one: Dictionary) -> bool:
	return str(one["state"]) == OPEN and info(str(one["id"])).has("lost_after") and int(EndDayCommand.rest(sim, sim.get_state())["day"]) >= lost_day(one)


## That day in a sentence, "tomorrow" or "on Monday 3 August", or "" for a paper that can wait.
static func lost_when(firm: Firm, one: Dictionary) -> String:
	if not info(str(one["id"])).has("lost_after"):
		return ""
	return "tomorrow" if lost_day(one) == firm.day + 1 else "on " + str(GameDate.of(lost_day(one))["text"])


## Three things happen in one day, and each has a cause that can be found.
static func begin(sim: NetworkSim) -> void:
	var errands: Errands = sim.firm.errands
	var today: int = sim.firm.day
	errands.began = today
	# The cleaner at the clinic has pulled out the card machine's cable with the vacuum cleaner.
	var cable: int = _cable_at(sim, CARD)
	if cable >= 0 and OutWork.works(sim).has("card_out"):
		errands.pulled = [CARD, sim.peer_of(CARD)]
		sim.disconnect_cable(cable)
		ClinicOutage.tell(sim.firm.clinic, ["card_out"], today)
		sim.firm.clinic.note("no_card", today, int(info("clinic")["seen_at"]))
		errands.hang("clinic", today)
	# Rolf has put another computer in the saw house, and copied the numbers from the one in his office.
	var saw: NetworkSim.SimDevice = sim.dev(MillWork.SAW_PC)
	var office: NetworkSim.SimPort = sim.dev(MillWork.OFFICE_PC).ports["eth0"]
	saw.auto = false
	(saw.ports["eth0"] as NetworkSim.SimPort).ip = office.ip
	(saw.ports["eth0"] as NetworkSim.SimPort).mask = office.mask
	saw.gateway = sim.dev(MillWork.OFFICE_PC).gateway
	sim._settle()
	errands.hang("mill", today)
	if sim.firm.customers.has(Customers.TOMAS):
		errands.hang("tomas", today)


## What waiting too long leads to. It stood on the paper, and he has rung once more.
static func _lose(sim: NetworkSim, one: Dictionary) -> void:
	one["state"] = LOST
	one["done_day"] = sim.firm.day
	if str(one["id"]) == "mill":
		(sim.dev(MillWork.SAW_PC).ports["eth0"] as NetworkSim.SimPort).ip = _free_beside(sim)
		sim._settle()


## The number Rolf's son-in-law types in: the first above the office PC's that nobody has.
static func _free_beside(sim: NetworkSim) -> int:
	var ip: int = (sim.dev(MillWork.OFFICE_PC).ports["eth0"] as NetworkSim.SimPort).ip + 10
	while Array(sim._device_order).any(func(id: String) -> bool: return sim.dev(id).site == MillWork.MILL and sim.dev(id).ports.values().any(func(port: NetworkSim.SimPort) -> bool: return port.ip == ip)):
		ip += 1
	return ip


# ---------------------------------------------------------------------------
# Whether it is done

static func works(sim: NetworkSim, id: String) -> bool:
	if Care.papers().has(id):
		return Care.paper_done(sim, id)
	match id:
		"clinic":
			return OutWork.works(sim).has("card_out")
		"mill":
			return MillWork.off(sim).is_empty()
		"tomas":
			return bool(tomas_gets_in(sim)["ok"])
		"school":
			return sim.firm.school.stage == SchoolJob.OVER
		PerDoor.ID:
			return bool(PerDoor.gets_in(sim)["ok"])
	return false


## The new door for Tomas, tried from his own place and from somebody else's:
## {"ok", "code", "text": what stops him, "everybody": a stranger gets in as well, "open": the ids of the rules a stranger
## gets in by}. It is asked in many places, so it is kept until something may have changed, as what is asked at the clinic is.
static func tomas_gets_in(sim: NetworkSim) -> Dictionary:
	if not sim._site_found.has("tomas_door"):
		sim._site_found["tomas_door"] = Kept.locked(_try_tomas(sim))
	return sim._site_found["tomas_door"]


static func _try_tomas(sim: NetworkSim) -> Dictionary:
	var door: Dictionary = info("tomas")["door"]
	var out: Dictionary = {"ok": false, "code": "NO_IP", "text": "", "everybody": false, "open": []}
	var stranger: String = str(sim.firm.customers.value("unknown_visitor"))
	for ip: int in sim.own_addresses():
		var from: String = str(sim.firm.customers.of(Customers.TOMAS)["home"])
		var tried: Dictionary = sim._connect_into(TraceWords._blank_connect(sim, from, Ip.to_text(ip), int(door["port"]), str(door["proto"])), from, ip, {}, Customers.TOMAS)
		if str(out["code"]) != "OK":
			out["code"] = tried["code"]
			out["text"] = tried["plain"]
		if str(sim.connect_port(stranger, ip, int(door["port"]), str(door["proto"]))["code"]) == "OK":
			out["everybody"] = true
			var gate: NetworkSim.SimDevice = IspLines._gate(sim)
			var source: int = ((sim._outside[stranger] as NetworkSim.SimDevice).ports["eth0"] as NetworkSim.SimPort).ip
			var rule: Dictionary = FirewallRule.deciding(gate.rules, Ip.to_text(source), Walk._outside_of(gate, ip), str(door["proto"]), int(door["port"]))
			if not rule.is_empty() and not (out["open"] as Array).has(int(rule["id"])):
				(out["open"] as Array).append(int(rule["id"]))
	out["ok"] = str(out["code"]) == "OK" and not bool(out["everybody"])
	return out


## True for the port that Tomas's new program listens on, on his own machine.
static func listens(sim: NetworkSim, customer: String, proto: String, port: int) -> bool:
	if customer != Customers.TOMAS or sim.firm.errands.paper("tomas").is_empty():
		return false
	var door: Dictionary = info("tomas")["door"]
	return proto == str(door["proto"]) and port == int(door["port"])


## See what is done now. Asked after every command and every day. Returns the ids that have just been done.
static func look(sim: NetworkSim) -> Array:
	var errands: Errands = sim.firm.errands
	var out: Array = []
	for one: Dictionary in errands.open_papers():
		var id: String = str(one["id"])
		if not works(sim, id):
			continue
		one["done_no"] = errands.papers.filter(func(other: Dictionary) -> bool: return str(other["state"]) == DONE).size() + 1
		one["state"] = DONE
		one["done_day"] = sim.firm.day
		out.append(id)
		var pay: int = pay_for(sim, id)
		if pay > 0:
			errands.owed.append({"id": id, "amount": pay})
	return out


## What it comes to. The clinic pays nothing extra while it pays by the month.
static func pay_for(sim: NetworkSim, id: String) -> int:
	return 0 if id == "clinic" and sim.firm.clinic.contract == "month" else int(info(id).get("pay", 0))


## True when the one with this id was done today.
static func is_done_today(state: Dictionary, id: String) -> bool:
	return ((state["firm"].get("errands", {}) as Dictionary).get("papers", []) as Array).any(func(one: Dictionary) -> bool:
		return str(one["id"]) == id and str(one["state"]) == DONE and int(one["done_day"]) == int(state["firm"]["day"]))


## Per got in today, and that was the last of the papers to be done.
static func is_per_just_done(state: Dictionary) -> bool:
	return is_done_today(state, PerDoor.ID)


## Tomas's new way in is what was done last, today. After another customer nobody comes back to it.
static func is_tomas_just_done(state: Dictionary) -> bool:
	if not is_done_today(state, "tomas"):
		return false
	var done: Array = (state["firm"]["errands"]["papers"] as Array).filter(func(one: Dictionary) -> bool: return str(one["state"]) == DONE)
	done.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("done_no", 0)) < int(b.get("done_no", 0)))
	return str(done[-1]["id"]) == "tomas"


# ---------------------------------------------------------------------------
# What takes room

## What going there would take now: nothing home, nothing to a place the player has been to today.
static func cost_of_going(sim: NetworkSim, place: String) -> int:
	return 0 if not sim.firm.errands.is_on() or Sites.is_ours(sim, place) or sim.firm.errands.been.has(place) else int(file()["going"])


## `place` is where it is about going to, or "".
static func check_room(sim: NetworkSim, halves: int, place: String = "") -> Dictionary:
	if halves <= sim.firm.errands.left() or not sim.firm.errands.is_on():
		return {"ok": true}
	for one: Dictionary in sim.firm.errands.papers:
		if place != "" and str(info(str(one["id"]))["place"]) == place and _is_lost_next(sim, one):
			return {"ok": false, "code": "DAY_FULL", "text": sim.error_text("DAY_FULL_LAST", {"when": lost_when(sim.firm, one)}), "field": ""}
	return {"ok": false, "code": "DAY_FULL", "text": sim.error_text("DAY_FULL_HALF" if sim.firm.errands.left() > 0 else "DAY_FULL"), "field": ""}


static func went(sim: NetworkSim, place: String) -> void:
	var errands: Errands = sim.firm.errands
	if not errands.is_on():
		return
	if place == OutWork.OFFICE:
		errands.read = true
	errands.used += cost_of_going(sim, place)
	if not Sites.is_ours(sim, place) and not errands.been.has(place):
		errands.been.append(place)


# ---------------------------------------------------------------------------
# The phone

## What a call to them would take now.
static func cost_of_call(sim: NetworkSim, id: String) -> int:
	return 0 if sim.firm.errands.called.has(id) else int(file()["desk"])


static func note_call(sim: NetworkSim, id: String) -> void:
	sim.firm.errands.used += cost_of_call(sim, id)
	if not sim.firm.errands.called.has(id):
		sim.firm.errands.called.append(id)


## Whoever has "first" among the words for the phone listens for a while, says no and hangs up. The call takes its room when the number
## is rung, once a day, and nothing that is said takes more. The paper keeps which call was the last one, "calls", and how many more lines are heard out, "hears".
static func only_talks(id: String) -> bool:
	return (info(id).get("phone", {}) as Dictionary).has("first")


static func can_ring(sim: NetworkSim, id: String) -> bool:
	return str(sim.firm.errands.paper(id).get("state", "")) == OPEN and (only_talks(id) or not phone_lines(sim, id).is_empty())


## The things that can be said to this customer on the phone now. A line with "after" answers what they said to that one, so it
## comes only once that has been said.
static func phone_lines(sim: NetworkSim, id: String) -> Array:
	var one: Dictionary = sim.firm.errands.paper(id)
	if one.is_empty() or str(one["state"]) != OPEN:
		return []
	if only_talks(id) and int(one.get("hears", 0)) <= 0:
		return []
	var lines: Dictionary = (info(id).get("phone", {}) as Dictionary).get("lines", {}) as Dictionary
	return lines.keys().filter(func(line: String) -> bool: return not (one["rang"] as Array).has(line) and (not (lines[line] as Dictionary).has("after") or (one["rang"] as Array).has(lines[line]["after"])))


## The number is rung. The reply has "text", "nobody" when nobody talks, and "heard": "saw", "ring" or "busy".
static func ring_up(sim: NetworkSim, id: String) -> Dictionary:
	var one: Dictionary = sim.firm.errands.paper(id)
	var words: Dictionary = info(id)["phone"]
	note_call(sim, id)
	# After the last of the calls nobody answers comes the first of them again.
	var calls: int = int(one.get("calls", 0)) + 1
	if calls > 2 + (words["later"] as Array).size():
		calls = 3
	one["calls"] = calls
	one["hears"] = 0
	if calls > 2:
		var later: Dictionary = (words["later"] as Array)[calls - 3]
		return {"text": later["text"], "nobody": true, "heard": later["heard"]}
	var unsaid: int = (words["lines"] as Dictionary).size() - (one["rang"] as Array).size()
	one["hears"] = unsaid if calls == 1 else mini(1, unsaid)
	return {"text": words["first"] if calls == 1 else words["again" if unsaid > 0 else "again_all_said"], "nobody": false, "heard": "saw"}


## What he answers, and that he has had enough.
static func _tell(sim: NetworkSim, id: String, line: String) -> Dictionary:
	var one: Dictionary = sim.firm.errands.paper(id)
	var words: Dictionary = info(id)["phone"]
	(one["rang"] as Array).append(line)
	one["hears"] = int(one["hears"]) - 1
	var text: String = answer(sim, id, line)
	if int(one["hears"]) == 0:
		text += "\n" + str(words["hangs_up"])
	elif (one["rang"] as Array).size() == 2:
		text += "\n" + str(words["enough"])
	return {"text": text}


## Ring them. Birgitta looks under the counter herself when she is asked to, and Tomas reads out a number.
static func ring(sim: NetworkSim, id: String, line: String) -> Dictionary:
	if only_talks(id):
		return ring_up(sim, id) if line == "" else _tell(sim, id, line)
	var errands: Errands = sim.firm.errands
	note_call(sim, id)
	(errands.paper(id)["rang"] as Array).append(line)
	if id == "clinic" and line == "cable" and _cable_at(sim, str(errands.pulled[0])) < 0 and _cable_at(sim, str(errands.pulled[1])) < 0:
		sim.connect_cable(str(errands.pulled[0]), str(errands.pulled[1]))
		if OutWork.works(sim).has("card_out"):
			ClinicOutage.is_back(sim.firm, ["card_out"])
	return {"text": answer(sim, id, line)}


## The port of Tomas's new program.
static func port() -> int:
	return int((info("tomas")["door"] as Dictionary)["port"])


static func answer(_sim: NetworkSim, id: String, line: String) -> String:
	return str((((info(id)["phone"] as Dictionary)["lines"] as Dictionary)[line] as Dictionary)["answer"]).format(door_values(id))


## What an answer can name of the way in they want, with whole numbers.
static func door_values(id: String) -> Dictionary:
	var out: Dictionary = {}
	var wanted: Dictionary = info(id).get("door", {})
	for key: String in wanted:
		out[key] = int(wanted[key]) if wanted[key] is float else wanted[key]
	return out


# ---------------------------------------------------------------------------
# Money and the calendar

static func money(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if int(GameDate.of(firm.day)["day"]) != int(firm.isp_value("bill_day")):
		return out
	for one: Dictionary in firm.errands.owed:
		firm._write(int(one["amount"]), str(info(str(one["id"]))["book"]), Firm.ONCE, str(file()["work"]))
		out.append({"type": "errand_paid", "day": firm.day, "amount": one["amount"], "errand": one["id"], "for": info(str(one["id"]))["book"]})
	firm.errands.owed = []
	return out


## Something on the hooks waits for the player tomorrow. The school's own paper has its own days, and so has Per's, and a paper that somebody of ours has taken
## is theirs until they have been there. Nor does one that a planned night takes care of. The calendar and the morning both ask here.
static func waits_for_us(firm: Firm) -> bool:
	return firm.errands.open_papers().any(func(one: Dictionary) -> bool:
		return not str(one["id"]) in ["school", PerDoor.ID] and CareWork.taken(firm, one).is_empty() and not UpdatePlan.covers(firm, str(one["id"])))


## True while the papers keep the days from passing. The first ones do until one of them is done, and what is left of them can hang for as long
## as the player likes. The autumn goes no further before its papers are done, so those do for as long as one waits for us.
static func keeps_us(firm: Firm) -> bool:
	return firm.errands.is_first_choice() or (firm.care.is_on() and waits_for_us(firm))


## What Firm.note_left() is given when these papers are left for another evening. Whoever leaves the same ones twice is not brought back to them evening
## after evening.
static func left_key(firm: Firm) -> String:
	return "%spapers_%d" % [Firm.LEFT, ",".join(firm.errands.open_papers().map(func(one: Dictionary) -> String: return str(one["id"]))).hash()]


## "hook" is there for a paper on a hook. It is done beside whatever else there is, so it takes nobody's evening: see Bill.bag_day().
static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var errands: Errands = firm.errands
	if not errands.is_on():
		if is_open() and firm.mill.sent_on >= 0:
			out.append({"day": OutWork.open_day_from(firm, firm.day + 1), "text": str(file()["calendar"]["errands"])})
		return out
	if keeps_us(firm) and not firm.has_seen(left_key(firm)):
		out.append({"day": firm.day + 1, "text": str(file()["calendar"]["wait"]), "told": true, "hook": true})
	# The day somebody else does it stands on the paper, so the calendar never jumps past the evening before it.
	for one: Dictionary in errands.open_papers():
		if info(str(one["id"])).has("lost_after"):
			out.append({"day": lost_day(one) if bool(one["warned"]) else warn_day(one), "text": str((info(str(one["id"]))["calendar"] as Dictionary)["lost" if bool(one["warned"]) else "last"]), "told": true, "hook": true})
			if str(one["id"]) == PerDoor.ID and bool(one["warned"]):
				out[-1]["then"] = -1  # the meeting is no evening of ours
	return out


# ---------------------------------------------------------------------------

## For the state: the papers in words, and the room that is left. "size" and "phone_size" are in halves.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var errands: Errands = sim.firm.errands
	var out: Dictionary = {"room": errands.room(), "used": errands.used, "left": errands.left(), "read": errands.read, "been": errands.been.duplicate(), "no_time": sim.known.filter(func(site: String) -> bool: return site != sim.place and cost_of_going(sim, site) > errands.left()), "owed": errands.owed.duplicate(true), "papers": []}
	for one: Dictionary in errands.papers:
		var facts: Dictionary = info(str(one["id"]))
		var entry: Dictionary = one.duplicate()
		entry["who"] = facts["who"]
		entry["place"] = facts["place"]
		entry["text"] = facts["text"]
		entry["size"] = cost_of_going(sim, str(facts["place"]))
		entry["phone_lines"] = phone_lines(sim, str(one["id"]))
		entry["can_ring"] = can_ring(sim, str(one["id"]))
		entry["lost_day"] = lost_day(one) if facts.has("lost_after") else -1
		entry["lost_when"] = lost_when(sim.firm, one)
		entry["phone_size"] = cost_of_call(sim, str(one["id"]))
		entry["if_it_waits"] = str(facts["if_it_waits_each" if str(one["id"]) == "clinic" and sim.firm.clinic.contract != "month" else "if_it_waits"]).format({"pay": SchoolWork.kr(int(facts.get("pay", 0))), "day": GameDate.of(lost_day(one))["text"] if facts.has("lost_after") else "", "date": GameDate.short_text(OutWork._bill_day_from(sim.firm, sim.firm.day))})
		entry["over"] = str(facts.get("lost" if str(one["state"]) == LOST else "done", "")) if str(one["state"]) != OPEN else ""
		if Care.papers().has(str(one["id"])):
			entry["text"] = str(entry["text"]).format(CareTalk.values(sim))
		elif str(one["id"]) == PerDoor.ID:
			entry["text"] = str(entry["text"]).format({"meeting": PerDoor.meeting(one)})
		(out["papers"] as Array).append(entry)
	if not errands.paper("tomas").is_empty() and str(errands.paper("tomas")["state"]) == OPEN:
		out["tomas"] = tomas_gets_in(sim)
	if str(errands.paper(PerDoor.ID).get("state", "")) == OPEN:
		out["per"] = PerDoor.gets_in(sim)
	return out
