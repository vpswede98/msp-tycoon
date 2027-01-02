class_name SecondDesk
extends RefCounted
## A second place to work in our office, from the evening of the two letters. Gittan has cleared her storeroom: the table her mother cut cloth on stands inside our door in
## four pieces, and beside it the computer from the shop, with her numbers still in it. The player puts it together, runs a cable and sees to it that it gets out, by any way that
## works. Whoever is employed sits there. What nobody has got round to by their first day they do themselves.
##
## The state is SpringJob.desk: {"left": the parts that are not in place, "by": "", "you" or who did the rest}. It is empty before that evening, and then in no save either.
## The computer is a device of the office, and only there when it has been put in its place. When it works is asked of the network, never kept.

const PC := "o_pc2"
const TOP := "top"
const SIDES: PackedStringArray = ["side_a", "side_b"]
const BAR := "bar"
const TURN := "turn"                ## it lies upside down until then
const THINGS: PackedStringArray = ["pc", "screen", "chair"]
const PARTS: PackedStringArray = ["top", "side_a", "side_b", "bar", "turn", "pc", "screen", "chair"]
const YOU := "you"
const STEPS: PackedStringArray = ["spring_desk", "spring_desk_wire", "spring_desk_numbers", "spring_desk_nothing"]


## Array() of a constant is one and the same array every time. Without a copy of it the next game of the evening began with the parts that were put in place in this one.
static func blank() -> Dictionary:
	return {"left": Array(PARTS).duplicate(), "by": ""}


static func is_on(firm: Firm) -> bool:
	return not firm.spring.desk.is_empty()


static func is_built(its: Dictionary) -> bool:
	return not its.is_empty() and (its["left"] as Array).is_empty()


## Where it stands: where the mirrors were, or under the window when our first desk is there or by the sink, so that the two never share a wall.
static func where(first: String) -> String:
	return "mirrors" if first == "window" else "window"


## Why this part cannot be put in place now: "" when it can, "DONE" or "ORDER".
static func why_not(left: Array, part: String) -> String:
	if not left.has(part):
		return "DONE"
	var before: Array = []
	if SIDES.has(part):
		before = [TOP]
	elif part == BAR:
		before = Array(SIDES).duplicate()
	elif part == TURN:
		before = [BAR]
	elif THINGS.has(part):
		before = [TURN]
	return "ORDER" if before.any(func(one: String) -> bool: return left.has(one)) else ""


static func check(sim: NetworkSim, part: String) -> Dictionary:
	if sim.place != OutWork.OFFICE or not is_on(sim.firm):
		return SpringJob.refuse(sim, "TABLE_NOT_HERE")
	if not PARTS.has(part):
		return SpringJob.refuse(sim, "TABLE_NOT_HERE", {}, "part")
	match why_not(sim.firm.spring.desk["left"], part):
		"DONE":
			return SpringJob.refuse(sim, "TABLE_DONE")
		"ORDER":
			return SpringJob.refuse(sim, "TABLE_ORDER")
	return NetCommand.accept()


static func put(sim: NetworkSim, part: String) -> void:
	var its: Dictionary = sim.firm.spring.desk
	(its["left"] as Array).erase(part)
	if part == "pc":
		_bring_in(sim)
	if is_built(its):
		its["by"] = YOU


static func _bring_in(sim: NetworkSim) -> void:
	sim.dev(PC).present = true
	sim._settle()


## Whoever begins and finds it unfinished does the rest on their first morning: the table, the cable, and an address from the network. Never what the player has done already.
static func new_day(sim: NetworkSim) -> void:
	var firm: Firm = sim.firm
	if not is_on(firm) or not has_begun(firm.staff.hired, firm.staff.since, firm.day) or str(firm.spring.desk["by"]) != "":
		return
	firm.spring.desk = {"left": [], "by": firm.staff.hired}
	_bring_in(sim)
	if OutWork.gets_out(sim, PC):
		return
	if not sim.gets_address_itself(PC):
		sim.set_pc_auto(PC)
	if (sim.dev(PC).ports["eth0"] as NetworkSim.SimPort).cable_id < 0:
		var hole: String = _free_hole(sim)
		if hole != "":
			sim.connect_cable(PC + "/eth0", hole)


static func _free_hole(sim: NetworkSim) -> String:
	var router: NetworkSim.SimDevice = sim.dev(OutWork.OFFICE_ROUTER)
	for port: String in router.port_order if sim.is_present(OutWork.OFFICE_ROUTER) else PackedStringArray():
		if port != NetworkSim.WAN and (router.ports[port] as NetworkSim.SimPort).cable_id < 0:
			return OutWork.OFFICE_ROUTER + "/" + port
	return ""


static func has_begun(who: String, since: int, today: int) -> bool:
	return who != "" and since >= 0 and today >= since


# ---------------------------------------------------------------------------
# In the state and in a save

static func snapshot(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	var out: Dictionary = firm.spring.desk.duplicate(true)
	out["works"] = sim.is_present(PC) and OutWork.gets_out(sim, PC)
	out["whose"] = firm.staff.hired if has_begun(firm.staff.hired, firm.staff.since, firm.day) else ""
	return out


## The parts that are left are such that somebody can have come so far.
static func is_sound(data: Variant) -> bool:
	if data is Dictionary and (data as Dictionary).is_empty():
		return true
	if not Care._same_shape(data, {"left": [], "by": ""}):
		return false
	var left: Array = data["left"]
	if left.any(func(part: Variant) -> bool: return not part is String or not PARTS.has(part)) or not (str(data["by"]) in ["", YOU] or Staff.PEOPLE.has(str(data["by"]))):
		return false
	for part: String in PARTS:
		if left.count(part) > 1 or not left.has(part) and why_not(left + [part], part) == "ORDER":
			return false
	return left.is_empty() == (str(data["by"]) != "")


# ---------------------------------------------------------------------------
# What there is to do. It can always wait: see GuideSpring.goes_before().

static func step(state: Dictionary) -> String:
	var its: Dictionary = GuideSpring.of(state).get("desk", {})
	if its.is_empty() or bool(its["works"]):
		return ""
	if not (its["left"] as Array).is_empty():
		return "spring_desk"
	var pc: Dictionary = state["devices"][PC]
	if str(pc["ports"]["eth0"]["peer"]) == "":
		return "spring_desk_wire"
	return "spring_desk_nothing" if bool(pc["auto"]) else "spring_desk_numbers"


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if str(state["place"]["at"]) != OutWork.OFFICE:
		return {"kind": "map", "place": OutWork.OFFICE}
	match step_id:
		"spring_desk":
			return {"kind": "thing", "thing": "table_" + next_part(GuideSpring.of(state)["desk"]["left"])}
		"spring_desk_wire":
			return {"kind": "cable", "from": [PC + "/eth0"], "to": Guide.free_ports(state, OutWork.OFFICE_ROUTER, NetworkSim.WAN), "to_group": true, "pull": false}
	return {"kind": "device", "device": PC}


## The first that can be put in its place now.
static func next_part(left: Array) -> String:
	for part: String in PARTS:
		if why_not(left, part) == "":
			return part
	return ""


## For the texts: who it is for, where it is going to stand, and what comes now.
static func values(state: Dictionary) -> Dictionary:
	var its: Dictionary = GuideSpring.of(state)
	if (its.get("desk", {}) as Dictionary).is_empty():
		return {}
	var texts: Dictionary = SpringJob.words("desk")
	var staff: Dictionary = state["firm"]["staff"]
	var who: String = str(staff["hired"])
	var why: String = "somebody" if str(its["note"]) == SpringJob.UP and who == "" else "nobody" if who == "" else "has" if str(its["note"]) == SpringJob.HAS else "hired"
	var place: String = where(str(state["firm"]["office"]["desk"]))
	var next: String = next_part(its["desk"]["left"])
	var now: String = "side" if SIDES.has(next) else "things" if THINGS.has(next) else next
	return {"desk_for": str(texts["for"][why]).format({"who": str(Staff.info(who)["called"]) if who != "" else ""}), "desk_there": str(texts["there"][place]),
			"desk_now": "" if now == "" else str(texts["now"][now]).format({"there": str(texts["there"][place])}), "desk_router": str(state["firm"]["office"].get("ip", ""))}
