class_name WalkIn
extends RefCounted
## Barbro, who sees the letters on the window and comes in with her grandson's old computer. The only one who walks in by herself.
##
## She comes at the end of August, on an evening that has something else in it: the first is the one Agneta at the school writes. After that she comes once a week, for as
## long as nobody has helped her or said no. What she says is in data/office_talk.json, and the days, the evenings she joins and the pay in data/site_work.json. Her computer is a device of the office, and only there while it stands on
## the counter.

const WHO := "barbro"
const PC := "b_pc"
const NONE := "none"
const HERE := "here"    ## her computer stands on the counter
const DONE := "done"
const NO := "no"
const STATES: PackedStringArray = [NONE, HERE, DONE, NO]
const STEPS: PackedStringArray = ["barbro_door", "barbro_door_again", "barbro_here", "barbro_here_last", "barbro_here_again", "barbro_here_again_last",
		"barbro_cable", "barbro_address", "barbro_no_address", "barbro_numbers", "barbro_home", "barbro_done", "barbro_waits",
		"last_page", "last_door", "last_here", "last_cable", "last_no", "last_pull", "last_give"]
const WEEK := 7

## For a test: 1 lets her come and 0 does not, whatever the data says. -1 asks the data.
static var forced: int = -1

var state: String = NONE
## The evening she stands in the office, or -1.
var day: int = -1
## The next day she comes, or -1. Before she has been here it is the first day she can come, and she waits for an evening with something else in it: see with_others().
var next_day: int = -1
## The player has told her to come back another evening, so the day is known.
var agreed: bool = false


## Whether she comes at all: "open_walk_in" in data/site_work.json.
static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_walk_in", false))


static func value(key: String) -> int:
	return int(OutWork.value("walk_in", key))


func reset() -> void:
	state = NONE
	day = -1
	next_day = value("first_day")
	agreed = false


func to_save() -> Dictionary:
	return {"state": state, "day": day, "next_day": next_day, "agreed": agreed}


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var usable: Dictionary = {}
	for key: String in to_save():
		usable[key] = ClinicJob.whole(data.get(key, null))
		if not ClinicJob.is_like(usable[key], to_save()[key]):
			return false
	if not STATES.has(str(usable["state"])) or int(usable["day"]) < -1 or not _is_her_day(int(usable["next_day"])) or not _is_her_day(int(usable["day"])):
		return false
	if str(usable["state"]) == HERE and int(usable["day"]) < 0:
		return false
	for key: String in usable:
		set(key, usable[key])
	if state == NONE and day == -1 and not agreed and next_day == value("may_first"):
		next_day = value("first_day")  # she had not been here yet, and does not come in May any more
	return true


## In a save from before 31 December 2026 she came on the last Friday in May, and on the three after it.
static func _is_her_day(at: int) -> bool:
	return at == -1 or (at >= value("first_day") and at <= value("last_day")) or _is_in_may(at)


static func _is_in_may(at: int) -> bool:
	return at >= value("may_first") and at <= value("may_last") and (at - value("may_first")) % WEEK == 0


## She has not been here, and nobody knows that she will come.
func is_new() -> bool:
	return next_day == value("first_day")


# ---------------------------------------------------------------------------
# Coming and going

## What is on its way, for Firm._waiting(). Nobody knows that she comes, unless she has been told to.
static func waiting(firm: Firm) -> Array[Dictionary]:
	var her: WalkIn = firm.walk_in
	if not is_open() or her.state != NONE or her.is_new() or her.next_day <= firm.day or not _sees_the_window(firm, her.next_day):
		return []  # the first time she makes no evening of her own, so there is nothing on its way
	var event: Dictionary = {"day": her.next_day, "text": OutWork._calendar(WHO)}
	if her.agreed:
		event["told"] = true
	return [event]


static func _sees_the_window(firm: Firm, at: int) -> bool:
	return firm.office.state == OfficeStep.ONLINE and firm.office.sign_text != "" and firm.office.sign_day >= 0 and firm.office.sign_day <= at


static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	var her: WalkIn = firm.walk_in
	if her.state == HERE:
		# She took it home again. The next time it is as it was when she left.
		_take_away(sim)
		her.state = NONE
		her.agreed = true
	if not is_open() or her.state != NONE or her.is_new() or her.next_day != firm.day:
		return
	if not _sees_the_window(firm, firm.day):
		her.next_day = -1  # she has walked past, and there was nothing to see
		return
	_comes(sim, out)


## The first time she comes on an evening that has something else in it, one of those in "with". `happened` is all the day has brought, so this is asked last. Without
## letters on the window she walks past, and comes on a later one.
static func with_others(sim: NetworkSim, happened: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	var her: WalkIn = firm.walk_in
	if not is_open() or her.state != NONE or not her.is_new() or firm.day < her.next_day:
		return
	if firm.day > value("last_day"):
		her.next_day = -1
		return
	var joins: Array = OutWork.value("walk_in", "with") as Array
	if _sees_the_window(firm, firm.day) and happened.any(func(event: Dictionary) -> bool: return joins.has(str(event["type"])) and int(event.get("day", firm.day)) == firm.day):
		_comes(sim, happened)


static func _comes(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	var her: WalkIn = firm.walk_in
	var last: int = value("may_last" if firm.day <= value("may_last") else "last_day")
	her.next_day = firm.day + WEEK if firm.day + WEEK <= last else -1
	if firm.mill.state == MillJob.DOOR or SiteTalk.is_micke_due(sim.get_state()):
		return  # somebody stands there already, and she does not like to push in
	her.day = firm.day
	var has_been: bool = firm.clinic.heard.has(WHO + "/first")
	her.agreed = her.agreed or has_been
	out.append({"type": "barbro_back" if has_been else "barbro_door", "day": firm.day, "needs_player": true})


static func _take_away(sim: NetworkSim) -> void:
	for port: NetworkSim.SimPort in sim.dev(PC).ports.values():
		if port.cable_id >= 0:
			sim.disconnect_cable(port.cable_id)
	sim.dev(PC).present = false
	sim._settle()


## She stands in the office this evening.
static func is_there(state_now: Dictionary) -> bool:
	var her: Dictionary = state_now["firm"].get("walk_in", {})
	return ThirdMonth.is_there(state_now) or not her.is_empty() and int(her["day"]) == int(state_now["firm"]["day"]) and str(her["state"]) in [NONE, HERE]


# ---------------------------------------------------------------------------
# Her computer

## What the state says of her: "works" is true when her computer reaches the internet from here, by whatever way, and "by_itself" when it asks the
## network for its address, so that it works where she lives too. "as_it_came" is true for as long as her grandson's numbers are in it.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = sim.firm.walk_in.to_save()
	var is_here: bool = sim.firm.walk_in.state == HERE
	out["works"] = is_here and OutWork.gets_out(sim, PC)
	out["by_itself"] = is_here and sim.dev(PC).auto
	out["as_it_came"] = not is_here or Ip.to_text((sim.dev(PC).ports["eth0"] as NetworkSim.SimPort).ip) == str(sim.dev(PC).info["ip"])
	return out


static func _is_plugged(state_now: Dictionary) -> bool:
	return str(state_now["devices"][PC]["ports"]["eth0"]["peer"]) != ""


# ---------------------------------------------------------------------------
# What is said

static func topic(state_now: Dictionary) -> String:
	if ThirdMonth.is_there(state_now):
		return ThirdMonth.topic(state_now)
	var her: Dictionary = state_now["firm"]["walk_in"]
	if str(her["state"]) == NONE:
		if not SiteTalk.has_heard(state_now, WHO + "/first"):
			return "first"
		return "back" if bool(her["agreed"]) else "again"
	if bool(her["works"]):
		var again: String = "_again" if ["works", "at_home"].any(func(heard: String) -> bool: return SiteTalk.has_heard(state_now, WHO + "/" + heard)) else ""
		return ("works" if bool(her["by_itself"]) else "at_home") + again
	return "not_yet" if _is_plugged(state_now) else "no_cable"


static func says(state_now: Dictionary) -> Array[String]:
	if ThirdMonth.is_there(state_now):
		return ThirdMonth.says(state_now)
	var her: Dictionary = state_now["firm"]["walk_in"]
	if str(her["state"]) == NONE:
		if not SiteTalk.has_heard(state_now, WHO + "/first"):
			return []
		return ["yes", "later", "no"] as Array[String] if int(her["next_day"]) >= 0 else ["yes", "no"] as Array[String]
	if not bool(her["works"]):
		return []
	return ["done"] as Array[String] if bool(her["by_itself"]) else ["change", "leave"] as Array[String]


static func note_talk(sim: NetworkSim, line: String) -> void:
	if ThirdMonth.is_today(sim.firm):
		ThirdMonth.note_talk(sim, line)
		return
	var her: WalkIn = sim.firm.walk_in
	match line:
		"yes":
			her.state = HERE
			sim.dev(PC).present = true
			sim._settle()
		"later":
			her.day = -1
			her.agreed = true
		"no":
			her.state = NO
		"done", "leave":
			_take_away(sim)
			her.state = DONE
			sim.firm._write(value("pay"), str((OutWork.read_file(OutWork.CARDS_PATH)["book"] as Dictionary)[WHO]), Firm.IN)


# ---------------------------------------------------------------------------
# What there is to do

## The step about her, or "" when she is not there this evening.
static func step(state_now: Dictionary, is_office: bool) -> String:
	if not is_there(state_now):
		return ""
	if ThirdMonth.is_there(state_now):
		return ThirdMonth.step(state_now, is_office)
	var her: Dictionary = state_now["firm"]["walk_in"]
	if str(her["state"]) == NONE:
		var again: String = "_again" if _has_met_before(state_now) else ""
		if not is_office:
			return "barbro_door" + again
		return "barbro_here" + again + ("" if int(her["next_day"]) >= 0 else "_last")
	if not is_office:
		return "barbro_waits"
	if not _is_plugged(state_now):
		return "barbro_cable"
	if not bool(her["works"]):
		if bool(her["by_itself"]):
			return "barbro_no_address"
		return "barbro_address" if bool(her["as_it_came"]) else "barbro_numbers"
	return "barbro_done" if bool(her["by_itself"]) else "barbro_home"


## On an earlier evening, and not only a moment ago.
static func _has_met_before(state_now: Dictionary) -> bool:
	return SiteTalk.has_heard(state_now, WHO + "/first") and bool(state_now["firm"]["walk_in"]["agreed"])


static func targets(state_now: Dictionary, step_id: String) -> Dictionary:
	if ThirdMonth.STEPS.has(step_id):
		return ThirdMonth.targets(state_now, step_id)
	match step_id:
		"barbro_door", "barbro_door_again", "barbro_waits":
			return {"kind": "map", "place": OutWork.OFFICE}
		"barbro_cable":
			return {"kind": "cable", "from": [PC + "/eth0"], "to": Guide.free_ports(state_now, OutWork.OFFICE_ROUTER, NetworkSim.WAN), "to_group": true, "pull": false}
		"barbro_address", "barbro_no_address", "barbro_numbers":
			return {"kind": "device", "device": PC}
	return {"kind": "person", "who": WHO}
