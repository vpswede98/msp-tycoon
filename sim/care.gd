class_name Care
extends RefCounted
## The clinic's autumn. Evenings 1 to 5: a man with a manual, forty-one pages, a copy that is a copy, a computer that is shut in, and three
## papers in one day. What has been said and agreed is kept here. Whether anything works is always asked of the network, never kept.
##
## This class holds the state and the days. What is said is in CareTalk, Corvane's way in in CareDoor, the X-ray computer in XrayAlone, the
## log in Knocks, the copies in CopyWork, updates in PcCare, the pupil's joke in SchoolPrank, bills and letters in CareWork. The values
## are in data/care.json and the words in data/care_talk.json.

const PATH := "res://data/care.json"
const TALK := "res://data/care_talk.json"
## The values, and the few words, for what comes after the three papers.
const MORE := "res://data/care_c2.json"
const PART := "care"

const NONE := "none"
const XRAY := "xray"
const LOG := "log"
const COPY := "copy"
const ALONE := "alone"
const PAPERS := "papers"
const FIX := "fix"
const REST := "rest"
const NIGHT := "night"
const MONDAY := "monday"
const LAMP := "lamp"
const WATCHED := "watched"
## The evenings, in order. From FIX on they only come when is_c2_open(), and from LAMP on when is_c3_open().
const STAGES: PackedStringArray = ["none", "xray", "log", "copy", "alone", "papers", "fix", "rest", "night", "monday", "lamp", "watched"]
## Those of them that come after the three papers.
const C2: PackedStringArray = ["fix", "rest", "night", "monday"]
## And those that come after the Monday: the lamp in our window, and what it sees.
const C3: PackedStringArray = ["lamp", "watched"]
## A watch, and how much fits on the tape below a lamp. "ask" is "ping" or "tcp", and "port" is 0 for a ping.
const WATCH_SHAPE: Dictionary = {"id": 0, "from": "", "to": "", "ask": "", "port": 0, "label": "", "since": 0}
const WATCH_LABEL_MAX := 14
## What can have its plug pulled out at the clinic while the lamp looks on: one of the routers, or the fibre box.
const CAN_BE_OFF: PackedStringArray = ["k_router", "k_r5", "k_r8", "k_air", "k_fibre"]
## What the calendar says of the open evening, and of the last one when it is the clinic that calls, after the end of the week.
const LAMP_WAITS := "the lamp at our office"
const NEW_WEEK := "a new week"
const CLINIC_PCS: PackedStringArray = ["k_rec", "k_treat", "k_xray"]

## Whether anything of this comes at all: "open_c" in data/site_work.json. A test can say otherwise, as with Errands.forced.
static var forced: int = -1
## The same for what comes after the three papers: "open_c2". It is only asked when something new would begin, never of a save.
static var forced_c2: int = -1
## And for what comes after the Monday: "open_c3".
static var forced_c3: int = -1

## The first day of it, or -1.
var began: int = -1
## The evening that has come last, and its day.
var stage: String = NONE
var day: int = -1
## The day each evening's job was done: {stage: day}.
var done: Dictionary = {}
## What has been said, as "who/line". See CareTalk.
var said: Array = []
## [{"id", "day", "at", "values", "reply", "reply_at"}], as in ClinicJob. CareWork writes most of them.
var mails: Array = []
## What has been invoiced, [{"id", "kind", "amount", "sent_day", "due_day", "paid_day"}], and what waits to be: [{"kind", "amount", "day"}].
var invoices: Array = []
var due: Array = []
## Corvane's way in: how many times he has tried, what his end said the last time (a key under "tried") and the code of it, the port he
## has been told, the day he got in, the day he comes himself instead, and whether he has just offered to.
var door: Dictionary = {}
## The router's log: the first day in it, and the lines with a ring round them, as ids from Knocks. "own" and "came" are what was printed: our
## addresses that day, and what came of each different line. See Knocks.print_out(). Both empty: nothing is printed, and Knocks asks the network as it is now.
var log: Dictionary = {}
## The day Micke said that he would choose another password, or -1. It counts from the day after.
var micke: Dictionary = {}
## The copies that are made: [{"id", "kind", "from", "to", "at", "keeps", "since", "nights": [days], "tried_back": day, "spoiled",
## "bad": the days among its nights that hold rubbish}]. CopyWork changes them.
var copies: Array = []
var next_copy: int = 1
## What Eva has said yes to, a key under "copies" in the words, or "", and what she has been offered and asks about. The day the page from 2006 was put back from Viktor's disk.
var agreed: String = ""
var choice: String = ""
var old_page: int = -1
## What Birgitta has been asked: "" , "night" to leave the computer on, "day" that she need not. The day she said yes to the handbag.
var evenings: String = ""
var bag: int = -1
## The label in the cupboard: {} or {"name", "phone", "day"}, as it was typed.
var label: Dictionary = {}
## The address the treatment room's program asks for pictures, or "" before anybody has had to think of it.
var pictures: String = ""
## What the pupil did, or {}. See SchoolPrank.
var school: Dictionary = {}
## The night somebody calls from the clinic, or {}: see NightGuest.
var night: Dictionary = {}
## The updates that run by themselves some night, or {}, and what came of each computer: see UpdatePlan.
var plan: Dictionary = {}
var list: Array = []
## What our servers ask about all the time, as WATCH_SHAPE. Whether it answers is never kept: see Watch.
var watches: Array = []
## The start lamp in our office: {} until its evening comes, and then as blank_lamp().
var lamp: Dictionary = {}


func _init() -> void:
	_blank_ones()


func _blank_ones() -> void:
	door = {"tries": 0, "tried": "", "code": "", "port": int(value("corvane")["port"]), "served": -1, "drives": -1, "offered": false}
	log = {"from_day": -1, "marks": [], "own": [], "came": {}}
	micke = {"asked_day": -1}


func reset() -> void:
	var fresh := Care.new()
	for key: String in to_save():
		set(key, fresh.get(key))


static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH)["open_c"])


static func is_c2_open() -> bool:
	return is_open() and (forced_c2 == 1 if forced_c2 != -1 else bool(OutWork.read_file(OutWork.PATH)["open_c2"]))


static func is_c3_open() -> bool:
	return is_c2_open() and (forced_c3 == 1 if forced_c3 != -1 else bool(OutWork.read_file(OutWork.PATH)["open_c3"]))


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


static func value(key: String) -> Variant:
	return file()[key]


static func c2(part: String) -> Variant:
	return OutWork.read_file(MORE)[part]


## Why something can't be done, for what comes after the three papers.
static func c2_text(key: String, filled: Dictionary = {}) -> String:
	return DeviceNames.fill(str(c2("errors")[key]), filled)


static func words() -> Dictionary:
	return CareTalk.all_words()


func is_on() -> bool:
	return began >= 0


func is_done(evening: String) -> bool:
	return done.has(evening)


## True from the day this evening came.
func has_come_to(evening: String) -> bool:
	return STAGES.find(stage) >= STAGES.find(evening)


func has_said(who: String, line: String) -> bool:
	return said.has(who + "/" + line)


func note_said(who: String, line: String) -> void:
	if not has_said(who, line):
		said.append(who + "/" + line)


func mail(id: String) -> Dictionary:
	for one: Dictionary in mails:
		if str(one["id"]) == id:
			return one
	return {}


func write(id: String, today: int, at: int = -1, values: Dictionary = {}) -> void:
	mails.append({"id": id, "day": today, "at": at, "values": values, "reply": "", "reply_at": -1})


# ---------------------------------------------------------------------------
# Saving

func to_save() -> Dictionary:
	return {"began": began, "stage": stage, "day": day, "done": done.duplicate(), "said": said.duplicate(), "mails": mails.duplicate(true), "invoices": invoices.duplicate(true),
			"due": due.duplicate(true), "door": door.duplicate(), "log": log.duplicate(true), "micke": micke.duplicate(), "copies": copies.duplicate(true), "next_copy": next_copy,
			"agreed": agreed, "choice": choice, "old_page": old_page, "evenings": evenings, "bag": bag, "label": label.duplicate(), "pictures": pictures, "school": school.duplicate(true),
			"night": night.duplicate(true), "plan": plan.duplicate(true), "list": list.duplicate(true),
			"watches": watches.duplicate(true), "lamp": lamp.duplicate(true)}


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	data = data.merged({"watches": [], "lamp": {}})  # from before there was a lamp
	var shape: Dictionary = Care.new().to_save()
	var usable: Dictionary = {}
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, null))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	if not (usable["log"] as Dictionary).has("own") and not (usable["log"] as Dictionary).has("came"):
		(usable["log"] as Dictionary).merge({"own": [], "came": {}})
	if not (usable["night"] as Dictionary).is_empty():
		(usable["night"] as Dictionary).merge({"unpaid": {}})  # a night from before that was kept
	var at: int = STAGES.find(str(usable["stage"]))
	if int(usable["began"]) < 0 or at < 1 or int(usable["day"]) < int(usable["began"]) or int(usable["next_copy"]) < 1:
		return false
	for evening: Variant in usable["done"] as Dictionary:
		if STAGES.find(str(evening)) < 1 or STAGES.find(str(evening)) > at or not usable["done"][evening] is int:
			return false
	# Nobody comes to an evening before the one ahead of it is done.
	for before: int in range(1, at):
		if not (usable["done"] as Dictionary).has(STAGES[before]):
			return false
	if not _all_text(usable["said"]) or not str(usable["evenings"]) in ["", "night", "day"] or [usable["agreed"], usable["choice"]].any(func(way: String) -> bool: return way != "" and not (value("copies") as Dictionary).has(way)):
		return false
	if not _same_shape(usable["door"], shape["door"]) or not _same_shape(usable["log"], shape["log"]) or not _same_shape(usable["micke"], shape["micke"]) or not _all_text(usable["log"]["marks"]) \
			or not Knocks.is_a_paper(usable["log"]["own"], usable["log"]["came"]):
		return false
	if int(usable["door"]["port"]) < 1 or int(usable["door"]["port"]) > 65535 or int(usable["door"]["tries"]) < 0 \
			or not str(usable["door"]["tried"]) in ["", "waiting", "refused", "other_machine", "in"]:
		return false
	if not _each_like(usable["mails"], {"id": "", "day": 0, "at": 0, "values": {}, "reply": "", "reply_at": 0}) \
			or not (usable["mails"] as Array).all(func(one: Dictionary) -> bool: return (words()["mails"] as Dictionary).has(one["id"])):
		return false
	if not _each_like(usable["invoices"], {"id": 0, "kind": "", "amount": 0, "sent_day": 0, "due_day": 0, "paid_day": 0}) or not _each_like(usable["due"], {"kind": "", "amount": 0, "day": 0}):
		return false
	if not _each_like(usable["copies"], blank_copy()):
		return false
	var seen: Array = []
	for one: Dictionary in usable["copies"]:
		if not (value("copies") as Dictionary).has(one["kind"]) or seen.has(one["id"]) or int(one["id"]) >= int(usable["next_copy"]) or int(one["keeps"]) < 1 \
				or not ((one["nights"] as Array) + (one["bad"] as Array)).all(func(at_night: Variant) -> bool: return at_night is int):
			return false
		seen.append(one["id"])
	if not (usable["label"] as Dictionary).is_empty() and not _same_shape(usable["label"], {"name": "", "phone": "", "day": 0}):
		return false
	if str(usable["pictures"]) != "" and Ip.parse(str(usable["pictures"])) < 0:
		return false
	if not (usable["school"] as Dictionary).is_empty() and not _same_shape(usable["school"], SchoolPrank.blank()):
		return false
	if not NightGuest.is_usable(usable["night"]) or not UpdatePlan.is_usable(usable["plan"], usable["list"]):
		return false
	if not _is_a_lamp(usable["watches"], usable["lamp"], at):
		return false
	for key: String in usable:
		set(key, usable[key])
	return true


## `off` is what has its plug out at the clinic, since `off_day` at `off_at`. `sees` is whether any watch would notice it, and `seen` is what each
## lamp showed last: {"1": "ok", "no" or "dark"}.
static func blank_lamp() -> Dictionary:
	return {"hangs": false, "off": "", "off_day": -1, "off_at": -1, "called": false, "sees": false, "seen": {}}


## Whether a save can have these with its last evening at this place in STAGES. There is a lamp from its evening on and never before.
static func _is_a_lamp(all: Array, its: Dictionary, at: int) -> bool:
	if at < STAGES.find(LAMP):
		return all.is_empty() and its.is_empty()
	if not _same_shape(its, blank_lamp()) or all.size() > Watch.MOST or not _each_like(all, WATCH_SHAPE):
		return false
	if not (str(its["off"]) == "" or CAN_BE_OFF.has(str(its["off"]))) or (str(its["off"]) == "") != (int(its["off_day"]) < 0):
		return false
	for id: Variant in its["seen"] as Dictionary:
		if not str(id) in ["1", "2", "3", "4"] or not its["seen"][id] in [Watch.OK, Watch.NO, Watch.DARK]:
			return false
	var ids: Array = []
	for one: Dictionary in all:
		if int(one["id"]) < 1 or int(one["id"]) > Watch.MOST or ids.has(one["id"]) or not str(one["from"]) in [NetworkSim.SERVER, "server2"]:
			return false
		if Ip.parse(str(one["to"])) < 0 or str(one["label"]).length() > WATCH_LABEL_MAX or not str(one["ask"]) in ["ping", "tcp"]:
			return false
		if str(one["ask"]) == "tcp" and (int(one["port"]) < 1 or int(one["port"]) > 65535) or str(one["ask"]) == "ping" and int(one["port"]) != 0:
			return false
		ids.append(one["id"])
	return true


static func blank_copy() -> Dictionary:
	return {"id": 0, "kind": "", "from": "", "to": "", "at": "", "keeps": 1, "since": -1, "nights": [], "tried_back": -1, "spoiled": false, "bad": []}


## True for the one thing at the clinic that has had its plug pulled out. NightPower asks this about everything, all the time.
static func is_plug_out(sim: NetworkSim, device_id: String) -> bool:
	return device_id != "" and str(sim.firm.care.lamp.get("off", "")) == device_id and sim._tried_out != Watch.PLUG_IN


static func has_plug_out(firm: Firm) -> bool:
	return str(firm.care.lamp.get("off", "")) != ""


## What goes dark there when somebody needs the socket: the router their line ends in, or the fibre box when there is none.
static func plug_to_pull(sim: NetworkSim) -> String:
	for id: String in CAN_BE_OFF:
		if sim.is_present(id) and sim.device_kind(id) == "nat_router" and IspLines.line_at(sim, id + "/" + NetworkSim.WAN) == OutWork.CLINIC:
			return id
	return CAN_BE_OFF[-1] if sim.is_present(CAN_BE_OFF[-1]) else ""


static func _pull_plug(sim: NetworkSim) -> void:
	sim.firm.care.lamp.merge({"off": plug_to_pull(sim), "off_day": sim.firm.day, "off_at": sim.firm.clock}, true)
	if not has_plug_out(sim.firm):
		sim.firm.care.lamp.merge({"off_day": -1, "off_at": -1}, true)
	sim._site_found = {}
	sim._settle()


## It is back in its socket. What nobody had saved is gone, as after any other time without power.
static func _put_plug_back(sim: NetworkSim) -> void:
	var id: String = str(sim.firm.care.lamp["off"])
	sim.firm.care.lamp.merge({"off": "", "off_day": -1, "off_at": -1}, true)
	sim._site_found = {}
	if sim.is_present(id):
		Sites.restart_one(sim, id, sim.firm.day, sim.firm.clock)
	else:
		sim._settle()


static func _same_shape(data: Variant, shape: Dictionary) -> bool:
	return data is Dictionary and (data as Dictionary).size() == shape.size() and shape.keys().all(func(key: String) -> bool:
		return (data as Dictionary).has(key) and ClinicJob.is_like(data[key], shape[key]))


static func _each_like(list: Variant, shape: Dictionary) -> bool:
	return (list as Array).all(func(one: Variant) -> bool: return _same_shape(one, shape))


static func _all_text(list: Variant) -> bool:
	return list is Array and (list as Array).all(func(one: Variant) -> bool: return one is String)


## What the school can be in once this has begun. It begins when the work there is over, and not while a paper hangs on the hooks, so whoever
## broke something there before the autumn has to put it right first. After that anything that stops working there leads back into it:
## "over" to "again" the next school morning; then "planned" (a paper for somebody of ours), "rings" and "result", and from there "over" or "again".
## If they stop working here on the way it is "daytime", and from there "note" and "ready" with somebody new, or "planned" with a day off.
## Only "none" and "mail" never come back: they are from before anybody of ours had been there.
const SCHOOL_CAN_BE: PackedStringArray = ["daytime", "note", "ready", "planned", "rings", "result", "again", "over"]


## What cannot be so for a firm with this in its save.
static func fits(sim: NetworkSim) -> bool:
	return sim.firm.errands.is_on() and SCHOOL_CAN_BE.has(sim.firm.school.stage) and Sites.is_known(sim, OutWork.CLINIC) and Sites.is_known(sim, SchoolDay.SITE)


## What a device has more of once this has begun, in the state and in a save.
static func device_entry(sim: NetworkSim, device: NetworkSim.SimDevice) -> Dictionary:
	if device.kind == "nat_router":
		return {"password": device.password}
	return {"patch": device.patch, "restart": device.restart, "guard": device.guard.duplicate(true), "ill": device.ill} if PcCare.can_have_updates(sim, device) else {}


## Read what device_entry() gave. A save from before this has none of it, and one that has it anyway is not one of ours.
static func load_device(sim: NetworkSim, device: NetworkSim.SimDevice, saved: Dictionary) -> bool:
	var shape: Dictionary = device_entry(sim, device) if sim.firm.care.is_on() else {}
	for key: String in ["patch", "restart", "guard", "ill", "password"]:
		if saved.has(key) != shape.has(key):
			return false
		if not shape.has(key):
			continue
		var found: Variant = ClinicJob.whole(saved[key])
		if not ClinicJob.is_like(found, shape[key]) or (key == "patch" and (found < 0 or found > 2)) or (key == "password" and not found in ["", "own"]):
			return false
		# Its firewall came with the second update. Nothing is ill but at the clinic, on that night.
		if (key == "guard" and (not PcCare.is_a_guard(found) or (bool(found["on"]) and device.patch < 2))) \
				or (key == "ill" and bool(found) and not (CLINIC_PCS.has(device.id) and NightGuest.is_on(sim.firm))):
			return false
		device.set(key, found)
	return true


# ---------------------------------------------------------------------------
# What is there on the network once it has begun

static func open_net(sim: NetworkSim) -> void:
	_name_guest(sim)
	IspLines.add_more(sim, PART)
	for service: Dictionary in value("services") as Array:
		if not sim.hosting.more_services.has(service):
			sim.hosting.more_services.append(service)
	if not sim.firm.errands.paper("care_tomas").is_empty():
		_tomas_has_moved(sim)


## Zeb sat in the waiting room in the spring. Since the autumn it is whoever has an appointment, and that computer is nobody's we know.
static func _name_guest(sim: NetworkSim) -> void:
	var guest: NetworkSim.SimDevice = sim.dev(str(value("guest")["id"]))
	if guest != null:
		guest.name = str(value("guest")["name"])


## Tomas uses the new way in, and is not in trouble when the old one is gone.
static func _tomas_has_moved(sim: NetworkSim) -> void:
	var new_door: Dictionary = Errands.info("tomas")["door"]
	sim.firm.customers.moved[Customers.TOMAS] = [{"proto": new_door["proto"], "port": new_door["port"], "inside": new_door["port"]}]


## True for what a computer answers on without anybody having thought of it: its shared files, and on the X-ray computer its screen.
static func listens(sim: NetworkSim, device: NetworkSim.SimDevice, proto: String, port: int) -> bool:
	var shares: Dictionary = value("shares")
	var corvane: Dictionary = value("corvane")
	if PcCare.can_have_updates(sim, device) and proto == str(shares["proto"]) and port == int(shares["port"]):
		return true
	return device.id == str(corvane["machine"]) and proto == str(corvane["proto"]) and port == int(corvane["port"])


## The clinic can have a machine on our server, from the evening of the copies.
static func has_machine_for(sim: NetworkSim, customer: String) -> bool:
	return customer == str(value("copy")["customer"]) and sim.firm.care.has_come_to(COPY)


## Something can be ordered for the clinic.
static func may_bring(firm: Firm) -> bool:
	return firm.care.stage in [COPY, ALONE]


# ---------------------------------------------------------------------------
# The days

## The first day this may begin, or -1 while the school is not over with. Whoever works for us has their first pay before it, and that day is known.
static func _first_day(firm: Firm) -> int:
	if not is_open() or firm.care.is_on() or firm.school.stage != SchoolJob.OVER:
		return -1
	var begins: Dictionary = value("begins")
	var out: int = maxi(GameDate.day_of(int(begins["year"]), int(begins["month"]), int(begins["day"])), firm.school.day + int(begins["after_school"]))
	return maxi(out, _first_pay_day(firm)) if _waits_for_pay(firm) else out


static func _waits_for_pay(firm: Firm) -> bool:
	return firm.staff.works_here() and firm.staff.months == 0


## The next 25th, or the day after the last one they work here when that comes first.
static func _first_pay_day(firm: Firm) -> int:
	var bill: int = OutWork._bill_day_from(firm, firm.day + 1)
	return mini(bill, maxi(firm.staff.end_day, firm.day) + 1) if firm.staff.end_day >= 0 else bill


## The evening that comes next, or "".
static func next_stage(firm: Firm) -> String:
	if not firm.care.is_on():
		return XRAY if _first_day(firm) >= 0 else ""
	var at: int = STAGES.find(firm.care.stage)
	if not firm.care.is_done(firm.care.stage) or at + 1 >= STAGES.size():
		return ""
	var next: String = STAGES[at + 1]
	# An evening without a day in data/care.json never comes.
	return next if (not C2.has(next) or is_c2_open()) and (not C3.has(next) or is_c3_open()) and (value("evenings") as Dictionary).has(next) else ""


## The day it comes at the earliest, counted from tomorrow, or -1.
static func next_day(firm: Firm) -> int:
	var next: String = next_stage(firm)
	if next == "":
		return -1
	var from: int = _first_day(firm) if next == XRAY else int(firm.care.done[firm.care.stage]) + int(value("evenings")[next]["after"])
	# The Monday after that night waits for nobody. Anything else can come once Zeb is done, the same day.
	if next != MONDAY and Zeb.is_open() and not firm.zeb.call.is_empty():
		from = maxi(from, firm.zeb.ring_day if firm.zeb.ring_day > firm.day else GameDate.add_working_days(firm.day, 1))
	if next == WATCHED and has_plug_out(firm):
		return OutWork.open_day_from(firm, firm.day + 1)
	var fits_on: int = _fitting_day(firm, next, FullDays.care_from(firm, next, maxi(from, firm.day + 1)))
	return OutWork.open_day_from(firm, fits_on + 1) if _is_unseen(firm, next) else fits_on


## No lamp would show it, so it is not known before the clinic opens again.
static func _is_unseen(firm: Firm, evening: String) -> bool:
	return evening == WATCHED and not bool(firm.care.lamp.get("sees", false))


static func _fitting_day(firm: Firm, evening: String, from: int) -> int:
	var blocked: Array[int] = _blocked_days(firm, evening)
	while not _fits_day(firm, evening, from) or _is_blocked(firm, evening, from, blocked):
		from += 1
	return from


## The evening before the auction is no evening for what can go on through the night, or until the Monday. Anybody else can have the same day: see FullDays.
static func _blocked_days(firm: Firm, evening: String) -> Array[int]:
	var out: Array[int] = []
	if evening in [NIGHT, WATCHED] and firm.auction.state in [Auction.TOLD, Auction.GOING]:
		out.append(firm.auction.day - 1)
	return out


## The end of the week can go on into the next one, so the morning the clinic opens has to be free as well.
static func _is_blocked(firm: Firm, evening: String, at: int, blocked: Array[int]) -> bool:
	return blocked.has(at) or (evening == WATCHED and blocked.has(OutWork.open_day_from(firm, at + 1)))


static func _fits_day(firm: Firm, evening: String, at: int) -> bool:
	var facts: Dictionary = value("evenings")[evening]
	var first: Dictionary = facts.get("not_before", {})
	if not first.is_empty() and at < GameDate.day_of(int(first["year"]), int(first["month"]), int(first["day"])):
		return false
	var date: Dictionary = GameDate.of(at)
	if (facts.get("not_on", []) as Array).has("%02d-%02d" % [date["month"], date["day"]]):
		return false
	return (facts["weekdays"] as Array).map(func(weekday: Variant) -> int: return int(weekday)).has(GameDate.weekday_of(at)) and not GameDate.is_holiday(at) \
			and (not bool(facts["clinic"]) or OutWork.is_late_open(firm, at))


## True when it can come today. `joins` is for a day with something in it already: then some of them do not wait for as many days as they would otherwise.
static func is_day_for(firm: Firm, evening: String, joins: bool = false) -> bool:
	if evening == XRAY and _waits_for_pay(firm):
		return false
	var facts: Dictionary = value("evenings")[evening]
	var from: int = _first_day(firm) if evening == XRAY else int(firm.care.done[firm.care.stage]) + int(facts["after"])
	if joins and facts.has("joins"):
		from = int(firm.school.day if evening == XRAY else firm.care.done[firm.care.stage]) + int(facts["joins"])
	elif not joins:
		from = FullDays.care_from(firm, evening, maxi(from, firm.day))
	return firm.day >= from and _fits_day(firm, evening, firm.day) and not _is_blocked(firm, evening, firm.day, _blocked_days(firm, evening))


## How much of a day it takes: see FullDays.
static func size_of(evening: String) -> int:
	return int((value("evenings") as Dictionary)[evening].get("size", 1))


## Nobody is in trouble and Zeb has nobody waiting, so there is room for something new. A paper that still hangs on a hook holds nothing up: it is told
## about until it is done. Only the day of the three papers needs the hooks free.
static func is_quiet_for(sim: NetworkSim, evening: String) -> bool:
	if evening == MONDAY:
		return true  # the clinic opens, however the weekend was
	if ZebAlone.mum_takes_evening(sim.firm) or ZebAway.takes_day(sim.firm):
		return false
	if C3.has(evening) and str(sim.firm.zeb.boy.get("state", "")) == ZebAway.OPEN:
		return false
	if not OutWork._is_quiet(sim) or not ClinicOutage.off(sim).is_empty() or sim.firm.office.page != "":
		return false
	if sim.firm.zeb.stage == Zeb.ASKED or not (sim.firm.zeb.call.is_empty() or FullDays.is_building(sim.firm)) or (evening != NIGHT and Zeb.is_due(sim) and not Zeb.is_held_back(sim)):
		return false
	var is_mill_whole: bool = MillWork.off(sim).is_empty()
	if evening == PAPERS:
		return is_mill_whole and sim.firm.errands.open_papers().is_empty()
	if evening == NIGHT and not NightGuest.is_clinic_working(sim):
		return false
	return is_mill_whole or str(sim.firm.errands.paper("mill").get("state", "")) == Errands.OPEN


static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var care: Care = sim.firm.care
	var out: Array[Dictionary] = []
	_note_lamps(sim)
	if care.is_on():
		out.append_array(CopyWork.new_day(sim))
		out.append_array(UpdatePlan.new_day(sim))
		look(sim)
		out.append_array(CareErrand.new_day(sim))
		out.append_array(CareWork.new_day(sim))
	var next: String = next_stage(sim.firm)
	if next == WATCHED and has_plug_out(sim.firm):
		# Nobody saw it. The clinic has been closed since, and now they open.
		if OutWork.is_late_open(sim.firm, sim.firm.day):
			begin(sim, next)
			out.append({"type": "care", "day": sim.firm.day, "evening": next, "needs_player": true})
	elif next != "" and is_day_for(sim.firm, next) and is_quiet_for(sim, next):
		out.append_array(come(sim, next))
	if _is_a_morning(sim):
		sim.firm.clock = GameDate.minutes_of(str(value("evenings")[care.stage]["at" if care.stage == MONDAY else "else_at"]))
	return out


## It is the day for it, and nobody is in its way.
static func come(sim: NetworkSim, evening: String) -> Array[Dictionary]:
	if evening == WATCHED and Watch.would_see(sim).is_empty():
		_pull_plug(sim)  # and nobody is told
		return []
	begin(sim, evening)
	return [{"type": "care", "day": sim.firm.day, "evening": evening, "needs_player": true}]


## The Monday after the night begins before work, and so does every day the clinic is open until Eva has been answered. The same goes for the
## morning Birgitta calls about what no lamp had seen.
static func _is_a_morning(sim: NetworkSim) -> bool:
	return _begins_in_the_morning(sim.firm) and not sim.firm.care.is_done(sim.firm.care.stage) and OutWork.is_late_open(sim.firm, sim.firm.day)


static func _begins_in_the_morning(firm: Firm) -> bool:
	return firm.care.stage == MONDAY or (firm.care.stage == WATCHED and not CareTalk.is_lamp_day(firm.care.day))


## The player drives away, from the clinic on the Monday after the night. After such a morning comes a day at work, and the firm waits until the evening.
static func leave(sim: NetworkSim) -> void:
	var care: Care = sim.firm.care
	if _begins_in_the_morning(sim.firm) and (sim.place == OutWork.CLINIC or care.stage != MONDAY) and int(care.done.get(care.stage, -1)) == sim.firm.day:
		sim.firm.clock = maxi(sim.firm.clock, sim.firm.evening())


## What each lamp showed before this day began. A lamp that shows something else now has clicked since.
static func _note_lamps(sim: NetworkSim) -> void:
	if not sim.firm.care.has_come_to(LAMP):
		return
	var seen: Dictionary = {}
	for one: Dictionary in Watch.look(sim):
		seen[str(one["id"])] = one["state"]
	sim.firm.care.lamp["seen"] = seen


## It came during the day, or just now when the day has something else behind it already.
static func _written_at(sim: NetworkSim, id: String) -> int:
	return maxi(GameDate.minutes_of(str(words()["mails"][id]["time"])), sim.firm.clock if sim.firm.clock > sim.firm.evening() else 0)


## An evening comes, and what has happened out there since the last one with it.
static func begin(sim: NetworkSim, evening: String) -> void:
	var care: Care = sim.firm.care
	var today: int = sim.firm.day
	care.stage = evening
	care.day = today
	if care.began < 0:
		care.began = today
		open_net(sim)
	match evening:
		LOG:
			care.log["from_day"] = today - int(value("log")["days"])
			care.log.merge(Knocks.print_out(sim), true)
		COPY:
			care.write("birgitta_disk", today, _written_at(sim, "birgitta_disk"))
		ALONE:
			care.pictures = XrayAlone.asked_now(sim)
			care.write("eva_alone", today, _written_at(sim, "eva_alone"))
		PAPERS:
			SchoolPrank.play(sim)
			sim.firm.errands.hang("care_school", today)
			if PcCare.wants_update(sim, str(value("updates")["machine"])):
				sim.firm.errands.hang("care_mill", today)
			if _has_old_door(sim):
				sim.firm.errands.hang("care_tomas", today)
				_tomas_has_moved(sim)
		REST:
			# Also for a place where it has been done already: that is seen at once, and is paid for like any other.
			for id: String in c2("papers"):
				sim.firm.errands.hang(id, today)
		LAMP:
			care.lamp = blank_lamp()
		WATCHED:
			if not has_plug_out(sim.firm):
				_pull_plug(sim)
	sim._site_found = {}
	sim._settle()


## See what is done now, and what there is to invoice for it. Asked after every command and every day.
static func look(sim: NetworkSim) -> void:
	var care: Care = sim.firm.care
	if care.stage == WATCHED and bool(care.lamp["called"]) and has_plug_out(sim.firm):
		_put_plug_back(sim)  # whoever we talked to has done it
	if not care.is_done(care.stage) and _is_finished(sim):
		care.done[care.stage] = sim.firm.day
	if care.stage == LAMP:
		if not has_plug_out(sim.firm):
			care.lamp["sees"] = not Watch.would_see(sim).is_empty()
		elif int(care.lamp["off_day"]) == sim.firm.day and not Watch.sees_plug(sim).is_empty():
			# Somebody set a watch on that very evening, and it turned red at once.
			care.lamp["sees"] = true
			begin(sim, WATCHED)
	_draw_what_was_used(sim)
	CareWork.look(sim)


## What the player has worked with at the clinic is on their drawing of it, also when they never stopped to look at it by itself: the X-ray computer
## after the evening with Stellan, and the big switch once they have stood at the shelf beside it. It gets the address it has now.
static func _draw_what_was_used(sim: NetworkSim) -> void:
	var care: Care = sim.firm.care
	var clinic: ClinicJob = sim.firm.clinic
	if not care.is_done(XRAY) and not care.has_come_to(ALONE):
		return
	var used: Array[String] = [XrayAlone.machine()]
	if clinic.looked.has("k_router") or clinic.looked.has("k_panel") or clinic.looked.has("k_r8") or clinic.looked.has("k_r5") or _has_put_up(sim.firm):
		used.append("k_switch")
	for id: String in used:
		if clinic.looked.has(id) or not sim.has_device(id) or not sim.is_present(id):
			continue
		var device: NetworkSim.SimDevice = sim.dev(id)
		clinic.look_at(id, Ip.to_text((device.ports[str(device.port_order[0])] as NetworkSim.SimPort).ip), sim.firm.day, sim.firm.clock)


## Something that was sent to the clinic, or brought there, stands on the shelf in the cupboard.
static func _has_put_up(firm: Firm) -> bool:
	return firm._orders.any(func(one: Dictionary) -> bool: return str(one.get("site", "")) == OutWork.CLINIC and str(one["state"]) == "placed" and str(one["item"]) in ["r5w", "r5_attic", "r8", "s24v"])


static func _is_finished(sim: NetworkSim) -> bool:
	var care: Care = sim.firm.care
	match care.stage:
		XRAY:
			return int(care.door["served"]) >= 0 or int(care.door["drives"]) >= 0
		LOG:
			return Knocks.is_read(sim)
		COPY:
			return CopyWork.is_done(sim) and is_label_right(sim.firm)
		ALONE:
			return str(care.mail("eva_alone").get("reply", "")) != "" and bool(found(sim)["alone"])
		PAPERS:
			return papers().keys().all(func(id: String) -> bool: return str(sim.firm.errands.paper(id).get("state", Errands.DONE)) != Errands.OPEN)
		FIX:
			# Whoever has taken an update off again has found a way to get the records open, and has had it all the same.
			return OutWork.works(sim).has("journal") and (c2("updates")["by_hand"] as Array).all(func(id: String) -> bool: return UpdatePlan.has_had(sim, id))
		REST:
			return (c2("updates")["needed"] as Array).all(func(place: String) -> bool: return UpdatePlan.left_at(sim, place).is_empty())
		NIGHT:
			return NightGuest.is_past(sim.firm)
		MONDAY:
			return ["mail", "anybody", "reach"].any(func(answer: String) -> bool: return care.has_said("eva", "monday/" + answer))
		LAMP:
			return bool(care.lamp["hangs"]) and Watch.has(sim, Watch.OK)
		WATCHED:
			return bool(care.lamp["called"])
	return false


## For Firm._waiting(): what is coming, and what is not finished.
static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if next_stage(firm) == PAPERS and not firm.errands.open_papers().is_empty():
		pass  # it comes when the hooks are free, and that is for the player to say
	elif next_day(firm) >= 0:
		# Nobody has said that it comes, so the calendar gives the day and not what it is.
		var text: String = NEW_WEEK if _is_unseen(firm, next_stage(firm)) else str(value("evenings")[next_stage(firm)]["calendar"])
		out.append({"day": next_day(firm), "text": text, "told": true, "unforeseen": true})
	elif firm.care.is_on() and not firm.care.is_done(firm.care.stage):
		var words_for: Dictionary = value("calendar")
		if firm.care.stage in [XRAY, COPY, ALONE, FIX, MONDAY]:
			out.append({"day": OutWork.open_day_from(firm, firm.day + 1), "text": str(words_for["clinic"]), "told": true})
		elif firm.care.stage == LOG:
			out.append({"day": firm.day + 1, "text": str(words_for["log"]), "told": true})
		elif C3.has(firm.care.stage):
			out.append({"day": firm.day + 1, "text": LAMP_WAITS, "told": true})
		elif firm.care.stage == NIGHT and not NightGuest.is_on(firm):
			# On the evening itself nobody knows of anything before the next working day.
			var is_tonight: bool = _fits_day(firm, NIGHT, firm.day)
			out.append({"day": GameDate.working_day_from(firm.day + 1) if is_tonight else _fitting_day(firm, NIGHT, firm.day + 1), "text": str(value("evenings")[NIGHT]["calendar"]), "told": false, "unforeseen": true})
	out.append_array(UpdatePlan.waiting(firm))
	out.append_array(CareWork.waiting(firm))
	return out


# ---------------------------------------------------------------------------
# Mails that are answered

static func replies_to(mail_id: String) -> Array:
	return {"eva_alone": ["yes"]}.get(mail_id, [])


## The answer goes, and Eva says when.
static func reply(sim: NetworkSim, mail_id: String, choice: String) -> Dictionary:
	var one: Dictionary = sim.firm.care.mail(mail_id)
	one["reply"] = choice
	one["reply_at"] = sim.firm.clock
	(one["values"] as Dictionary)["reply_day"] = sim.firm.day
	(one["values"] as Dictionary)["date"] = _promised(sim.firm, sim.firm.day)
	return {"visit_day": OutWork.job_day(sim.firm)}


## The evening that stands in an answer written on this day.
static func _promised(firm: Firm, day: int) -> String:
	return str(GameDate.of(OutWork.open_day_from(firm, day + 1))["text"])


## A letter keeps the date that was written in it. Older saves have not kept it, and there it is worked out from the day of the answer.
static func _keep_dates(firm: Firm, letters: Array) -> void:
	for one: Dictionary in letters:
		var values: Dictionary = one["values"]
		if str(one["reply"]) != "" and not replies_to(str(one["id"])).is_empty() and not values.has("date"):
			values["date"] = _promised(firm, int(values.get("reply_day", one["day"])))


# ---------------------------------------------------------------------------
# The three papers, and the two about the rest of the computers

## Those from later on are always known, so that a save with one of them loads whatever is open.
static func papers() -> Dictionary:
	return (value("papers") as Dictionary).merged(c2("papers"))


## A paper as Errands.info() gives it: the words and what it pays.
static func paper_info(id: String) -> Dictionary:
	if (c2("papers") as Dictionary).has(id):
		return (c2("papers")[id] as Dictionary).duplicate()
	var out: Dictionary = (words()["papers"][papers()[id]["words"]] as Dictionary).duplicate()
	out["pay"] = int(papers()[id]["pay"])
	return out


static func paper_done(sim: NetworkSim, id: String) -> bool:
	match id:
		"care_school":
			return SchoolPrank.is_mended(sim)
		"care_mill":
			return PcCare.is_up_to_date(sim, str(value("updates")["machine"]))
		"care_tomas":
			return not _has_old_door(sim) and bool(Errands.tomas_gets_in(sim)["ok"])
		"rest_mill", "rest_school":
			return UpdatePlan.left_at(sim, str(c2("papers")[id]["place"])).is_empty()
	return false


## The way in for Tomas's first program still leads to his machine.
static func _has_old_door(sim: NetworkSim) -> bool:
	if not sim.firm.customers.has_come_to("reached", Customers.TOMAS) or sim.firm.errands.paper("tomas").is_empty():
		return false
	if not sim._site_found.has("tomas_old_door"):
		var home: String = str(sim.firm.customers.of(Customers.TOMAS)["home"])
		sim._site_found["tomas_old_door"] = sim.firm.customers.doors(Customers.TOMAS, true).any(func(old: Dictionary) -> bool: return gets_in(sim, home, Customers.TOMAS, int(old["port"])))
	return sim._site_found["tomas_old_door"]


## True when somebody out there gets an answer from this customer's machine on this port, at any address of ours.
static func gets_in(sim: NetworkSim, host_id: String, customer: String, port: int) -> bool:
	for ip: int in sim.own_addresses():
		var tried: Dictionary = sim.connect_port(host_id, ip, port)
		var way: Array = tried["forward"]
		if str(tried["code"]) == "OK" and not way.is_empty():
			var machine: NetworkSim.SimDevice = sim.hosting.machine(str(way[-1]["device"]))
			if machine != null and machine.customer == customer:
				return true
	return false


# ---------------------------------------------------------------------------
# Small things

## The answer of a rule that a later piece fills in. Nobody can meet it: nothing of this comes while "open_c" is off.
static func not_yet(sim: NetworkSim) -> Dictionary:
	return NetCommand.refuse("NOT_YET", sim.error_text("CARE_NOT_YET"))


## The box's page still has the pupil's words where its name was.
static func has_prank(firm: Firm) -> bool:
	return not firm.care.school.is_empty() and str(firm.errands.paper("care_school").get("state", "")) != Errands.DONE


static func digits(phone: String) -> String:
	return "".join(Array(phone.split("")).filter(func(letter: String) -> bool: return letter >= "0" and letter <= "9"))


## The name may be written as the player likes. Whoever reads the label has to get somebody on the phone.
static func is_label_right(firm: Firm) -> bool:
	return digits(str(firm.care.label.get("phone", ""))) == digits(str(value("phone")))


## True from the day after Micke said that he would choose another password.
static func micke_has_new_password(firm: Firm) -> bool:
	return int(firm.care.micke["asked_day"]) >= 0 and firm.day > int(firm.care.micke["asked_day"])


## The day Stellan can be at the clinic himself.
static func drive_day(firm: Firm) -> int:
	return GameDate.add_working_days(firm.day, int(value("corvane")["drive_after"]))


# ---------------------------------------------------------------------------

## The day somebody at the clinic expects us for the work of this evening, for the calendar on the wall, or -1: the computer that is shut in from when
## Eva has her answer, and the copy from when what it needs is ordered.
static func visit_day(firm: Firm) -> int:
	var care: Care = firm.care
	if care.is_done(care.stage):
		return -1
	var can_be_today: bool = false
	match care.stage:
		ALONE:
			var alone_mail: Dictionary = care.mail("eva_alone")
			if str(alone_mail.get("reply", "")) == "":
				return -1
			var answered_day: int = int((alone_mail.get("values", {}) as Dictionary).get("reply_day", alone_mail["day"]))
			can_be_today = answered_day < firm.day and not _is_on_its_way(firm, "")
		COPY:
			var item: String = str(((value("copies") as Dictionary).get(care.agreed, {}) as Dictionary).get("item", ""))
			if item == "":
				return -1
			var has_come: bool = firm._orders.any(func(order: Dictionary) -> bool: return str(order["state"]) in ["arrived", "placed"] and str(order["item"]) == item and str(order.get("site", "")) == OutWork.CLINIC)
			if not has_come and not _is_on_its_way(firm, item):
				return -1
			can_be_today = has_come
		_:
			return -1
	return firm.day if can_be_today and OutWork.is_late_open(firm, firm.day) else OutWork.job_day(firm)


## This is ordered to the clinic and has not come. With "" it is anything at all.
static func _is_on_its_way(firm: Firm, item: String) -> bool:
	return firm._orders.any(func(order: Dictionary) -> bool: return str(order["state"]) == "ordered" and str(order.get("site", "")) == OutWork.CLINIC and item in ["", str(order["item"])])


## For the state. What is worked out is only worked out again when something may have changed.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var care: Care = sim.firm.care
	var out: Dictionary = care.to_save()
	if care.has_come_to(LAMP):
		# Nobody is told that a plug is out. They can see that a lamp is red.
		for secret: String in ["off", "off_day", "off_at"]:
			(out["lamp"] as Dictionary).erase(secret)
		out["lamp"]["rings_out"] = CareTalk.can_call_clinic(sim)
		out.merge(Watch.snapshot(sim), true)
	else:
		out.erase("watches")
		out.erase("lamp")
	out.merge(found(sim))
	(out["door"] as Dictionary).merge(out["door_now"] as Dictionary)
	out.erase("door_now")
	(out["micke"] as Dictionary).merge({"new_password": micke_has_new_password(sim.firm)})
	(out["micke"] as Dictionary).merge(out["micke_now"] as Dictionary)
	out.erase("micke_now")
	(out["log"] as Dictionary).merge(Knocks.snapshot(sim))
	out["rings"] = CareTalk.answers_phone(sim)
	out["phone"] = str(value("phone"))
	out["label_right"] = is_label_right(sim.firm)
	out["next"] = next_stage(sim.firm)
	out["next_day"] = next_day(sim.firm)
	out["drive_day"] = drive_day(sim.firm)
	out["visit_day"] = visit_day(sim.firm)
	out["lines"] = {}
	for who: String in CareTalk.WHO:
		var lines: Array[String] = CareTalk.lines(sim, who)
		if not lines.is_empty():
			out["lines"][who] = lines
	out["copy_ways"] = CopyWork.snapshot(sim)
	out["values"] = CareTalk.values(sim)
	_keep_dates(sim.firm, out["mails"])
	out["night"] = NightGuest.snapshot(sim)
	out["updates"] = UpdatePlan.list(sim)
	out["goer"] = CareErrand.goer_facts(sim)
	for one: Dictionary in out["copies"]:
		one.erase("bad")  # nobody knows before they have looked
	if has_prank(sim.firm):
		out["school"]["title"] = str(words()["pages"]["box_name"])
	return out


## What is asked of the network, kept until something may have changed. Everybody who asks gets the same one: see Kept.
static func found(sim: NetworkSim) -> Dictionary:
	if not sim._site_found.has(PART):
		var kept_ways: bool = Wires.remember(sim, true)
		sim._site_found[PART] = Kept.locked(_found(sim))
		Wires.remember(sim, kept_ways)
	return sim._site_found[PART]


static func _found(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {"door_now": CareDoor.snapshot(sim), "micke_now": {}, "yellow_box": PcCare.has_yellow_box(sim)}
	var names: Dictionary = {"home": str(sim.firm.customers.of(Customers.MICKE)["home"]), "work": str(value("strangers")["micke_work"]), "stranger": str(value("strangers")["walks_by"])}
	for key: String in names:
		out["micke_now"][key] = gets_in(sim, names[key], Customers.MICKE, sim.hosting.service_port("ssh"))
	out.merge(XrayAlone.judge(sim))
	out["school_page"] = SchoolPrank.page_from(sim) if sim.firm.care.stage == PAPERS else []
	return out
