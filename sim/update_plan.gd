class_name UpdatePlan
extends RefCounted
## Updates that run by themselves some night, and what came of each computer. Care.plan is what has been planned, and Care.list what came of it.
##
## The list on the wall has three places: the sawmill, the school and our own. Whether a computer has the update is always asked of the computer. What
## is kept is only who did it and when, and why it did not come. Ours are not looked at by anybody until somebody has done something about one of them.
##
## A plan can do nothing about a computer that is switched off. Those in the school's computer room are off when nobody is there, unless Agneta has been
## asked to leave them on.

## How it went at a computer. "none" is one nobody has done anything about, and "not_checked" one nobody has looked at. "older" has the update before this one:
## somebody was there and installed it, and the list says so.
const STATES: PackedStringArray = ["none", "older", "waits_restart", "done", "off", "no_way_out", "refused", "not_checked"]
const OURS := "ours"
## Who did it when nobody of us was there, as "by" in the list.
const BY_ITSELF := "plan"
## Jocke's own computer in our garage. He sets it up himself, so nobody else is asked to do it.
const HIS := "pc2"
const JOCKE := "jocke"


## Whether these can stand in a save as Care.plan and Care.list: {} or {"sites", "day", "at"}, and [{"device", "state", "by", "day"}].
static func is_usable(planned: Dictionary, came_of_it: Array) -> bool:
	if not planned.is_empty() and (not Care._same_shape(planned, {"sites": [], "day": 0, "at": ""}) or not Care._all_text(planned["sites"]) \
			or not (planned["sites"] as Array).all(func(place: String) -> bool: return _places().has(place)) or not (_facts()["hours"] as Array).has(planned["at"])):
		return false
	return Care._each_like(came_of_it, {"device": "", "state": "", "by": "", "day": 0}) and came_of_it.all(func(one: Dictionary) -> bool: return STATES.has(one["state"]))


static func _facts() -> Dictionary:
	return Care.c2("updates")


static func _places() -> Dictionary:
	return _facts()["places"]


# ---------------------------------------------------------------------------
# The list

## The computers in this place that are in use.
static func at_place(sim: NetworkSim, place: String) -> Array:
	return (_places().get(place, []) as Array).filter(func(id: String) -> bool: return sim.has_device(id) and sim.is_present(id))


## Those of them that do not have the update, or still wait for the restart. Jocke's is not for anybody else to do.
static func left_at(sim: NetworkSim, place: String) -> Array:
	return at_place(sim, place).filter(func(id: String) -> bool: return id != HIS and not PcCare.is_up_to_date(sim, id, PcCare.safe()))


static func _entry(sim: NetworkSim, device_id: String) -> Dictionary:
	for one: Dictionary in sim.firm.care.list:
		if str(one["device"]) == device_id:
			return one
	return {}


## Write down what came of this computer. The last thing that happened is what stands there.
static func note(sim: NetworkSim, device_id: String, state: String, by: String, day: int = -1) -> void:
	var one: Dictionary = _entry(sim, device_id)
	if one.is_empty():
		one = {"device": device_id}
		sim.firm.care.list.append(one)
	one.merge({"state": state, "by": by, "day": day if day >= 0 else sim.firm.day}, true)


## It got the update before today, or by itself: whoever uses it has had time to notice what else came with it.
static func is_from_before(sim: NetworkSim, device_id: String) -> bool:
	var one: Dictionary = _entry(sim, device_id)
	return int(one.get("day", -1)) >= 0 and (int(one["day"]) < sim.firm.day or str(one["by"]) == BY_ITSELF)


## It has the update, or has had it.
static func has_had(sim: NetworkSim, device_id: String) -> bool:
	return PcCare.is_up_to_date(sim, device_id, PcCare.safe()) or str(_entry(sim, device_id).get("state", "")) == "done"


static func _state_of(sim: NetworkSim, place: String, device_id: String) -> String:
	if PcCare.is_up_to_date(sim, device_id, PcCare.safe()):
		return "done"
	if sim.dev(device_id).patch >= PcCare.safe():
		return "waits_restart"
	var last: String = str(_entry(sim, device_id).get("state", ""))
	if last in ["off", "no_way_out", "refused"]:
		return last
	if sim.dev(device_id).patch > 0:
		return "older"
	return "not_checked" if place == OURS and last == "" else "none"


## For the state: [{"device", "site": a place in the list, "name", "state", "by", "day"}]. "by" is "" and "day" -1 when nobody has done anything.
static func list(sim: NetworkSim) -> Array:
	var out: Array = []
	if not sim.firm.care.has_come_to(Care.FIX):
		return out
	for place: String in _places():
		for id: String in at_place(sim, place):
			var last: Dictionary = _entry(sim, id)
			out.append({"device": id, "site": place, "name": sim.device_name(id), "state": _state_of(sim, place, id), "by": str(last.get("by", "")), "day": int(last.get("day", -1))})
	return out


# ---------------------------------------------------------------------------
# The plan

static func check(sim: NetworkSim, places: Array, day: int, at: String) -> Dictionary:
	if not sim.firm.care.has_come_to(Care.REST) or NightGuest.is_on(sim.firm):
		return Care.not_yet(sim)
	if places.is_empty() or not places.all(func(place: Variant) -> bool: return place is String and _places().has(place) and places.count(place) == 1):
		return NetCommand.refuse("BAD_VALUE", Care.c2_text("plan_places"), "sites")
	var most: int = int(_facts()["days_ahead"])
	if day <= sim.firm.day or day > sim.firm.day + most:
		return NetCommand.refuse("BAD_DAY", Care.c2_text("plan_day", {"max": most}), "day")
	if not (_facts()["hours"] as Array).has(at):
		return NetCommand.refuse("BAD_VALUE", Care.c2_text("plan_hour", {"hours": ", ".join(PackedStringArray(_facts()["hours"] as Array))}), "at")
	if places.all(func(place: String) -> bool: return left_at(sim, place).is_empty()):
		return NetCommand.refuse("ALREADY", Care.c2_text("plan_nothing"), "sites")
	return NetCommand.accept()


## A new plan takes the place of the one before it.
static func plan(sim: NetworkSim, places: Array, day: int, at: String) -> Dictionary:
	sim.firm.care.plan = {"sites": places.duplicate(), "day": day, "at": at}
	return {}


## The first evening the player can see how it went: what runs after the evening has begun is seen the day after.
static func _seen_on(firm: Firm) -> int:
	return int(firm.care.plan["day"]) + (1 if GameDate.minutes_of(str(firm.care.plan["at"])) >= firm.evening() else 0)


## True for a paper about computers that the plan takes care of.
static func covers(firm: Firm, paper_id: String) -> bool:
	return not firm.care.plan.is_empty() and (Care.c2("papers") as Dictionary).has(paper_id) and (firm.care.plan["sites"] as Array).has(Care.c2("papers")[paper_id]["place"])


static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not firm.care.plan.is_empty():
		out.append({"day": maxi(firm.day + 1, _seen_on(firm)), "text": str(CareWork.words("calendar")["updates"]), "told": true, "report": true})
	return out


static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var care: Care = sim.firm.care
	_he_does_his(sim)
	if care.plan.is_empty() or sim.firm.day < _seen_on(sim.firm):
		return out
	var planned: Dictionary = care.plan
	care.plan = {}
	for place: String in planned["sites"]:
		var is_school_on: bool = place == SchoolDay.SITE and _is_school_on(sim, int(planned["day"]), str(planned["at"]))
		if is_school_on:
			sim._awake = SchoolDay.SITE
			SchoolDay.arrive(sim)
		for id: String in at_place(sim, place):
			_run(sim, id, int(planned["day"]))
		if is_school_on:
			sim._awake = ""
			sim._school_found = {}
			sim._settle()
	sim._site_found = {}
	Errands.look(sim)
	_rolf_sees_it(sim, planned["sites"], out)
	# When all of them got it there is nothing to do about it, and it is told together with the next thing there is.
	out.append({"type": "updates_ran", "day": sim.firm.day, "needs_player": (planned["sites"] as Array).any(func(place: String) -> bool: return not left_at(sim, place).is_empty())})
	return out


## He has seen what it is about before anybody else has, and does his own the same day. What his firewall lets in is his business and stays as it was.
static func _he_does_his(sim: NetworkSim) -> void:
	if not sim.firm.care.has_come_to(Care.FIX) or not sim.has_device(HIS) or PcCare.is_up_to_date(sim, HIS, PcCare.safe()):
		return
	sim.dev(HIS).patch = PcCare.safe()
	sim.dev(HIS).restart = false
	note(sim, HIS, "done", JOCKE)


## The computer room is on during a lesson day, and in a night that Agneta has been asked about the evening before.
static func _is_school_on(sim: NetworkSim, day: int, at: String) -> bool:
	if GameDate.minutes_of(at) < GameDate.minutes_of("06:00"):
		return CareTalk.leaves_on(sim.firm.care, day - 1)
	if GameDate.minutes_of(at) < sim.firm.evening():
		return SchoolDay.is_school_day(day) and SchoolWork.in_term(day) == day and not ZebDays.is_whole_day(day)
	return CareTalk.leaves_on(sim.firm.care, day)


## Fetched, installed and restarted, as far as it gets. Whatever came of it, it is written down on the day it was planned for.
static func _run(sim: NetworkSim, device_id: String, day: int) -> void:
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	if PcCare.is_up_to_date(sim, device_id, PcCare.safe()):
		return
	if not sim.has_power(device_id):
		note(sim, device_id, "off", BY_ITSELF, day)
		return
	if device.patch < PcCare.safe():
		if str(PcCare.fetch(sim, device_id)["code"]) != "OK":
			note(sim, device_id, "no_way_out", BY_ITSELF, day)
			return
		PcCare.install(sim, device_id, "net")
	PcCare.restart(sim, device_id)
	note(sim, device_id, "done", BY_ITSELF, day)


## MillWork has already looked this morning, and nobody at the sawmill waits a day before they say that the orders have stopped.
static func _rolf_sees_it(sim: NetworkSim, places: Array, out: Array[Dictionary]) -> void:
	if not places.has(MillWork.MILL):
		return
	var mill: MillJob = sim.firm.mill
	var gone: Array[String] = MillWork.off(sim)
	if mill.off_day < 0 and MillWork._is_missed(mill, gone):
		mill.off_day = sim.firm.day
		out.append({"type": "mill_off_internet" if gone.has(MillWork.INTERNET) else "mill_off", "day": sim.firm.day, "needs_player": true})
	MillWork.follow(sim)
