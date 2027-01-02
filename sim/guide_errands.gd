class_name GuideErrands
extends RefCounted
## What the friend wants next from the day with three papers on the wall until somebody works for the firm. Like
## GuideSites it reads the state, names one step and changes nothing. The words are in data/site_steps.json.
## step() is "" when nothing of this is going on, and then GuideSites decides.

const STEPS: PackedStringArray = ["errands_read", "errands_pick", "errands_left", "errand_clinic", "errand_mill", "errand_tomas", "errand_ingegerd", "errand_done_here", "errand_done_last", "errand_done_tomas", "errands_full",
		"go_school", "school_weekend", "school_look", "school_ask", "home_school", "ask_jocke", "hang_note", "school_come", "school_come_mail", "wait_letters", "meet", "meet_full", "choose", "write_paper", "wait_school", "wait_lesson", "go_school_day",
		"school_mend", "school_renew", "school_double", "school_taken", "school_all", "school_copier", "school_others", "school_done", "school_done_day", "staff_rings", "read_tells", "wait_result", "school_again", "school_back", "answer_agneta", "answer_school", "wait_salary"]
const IDLE: PackedStringArray = ["errands_full", "errand_done_tomas", "school_weekend", "wait_letters", "meet_full", "wait_school", "wait_lesson", "wait_result", "wait_salary"]


static func is_on(state: Dictionary) -> bool:
	return state.has("firm") and (state["firm"] as Dictionary).has("errands")


## The card machine is on a paper of its own, so nobody has to be told twice.
static func has_paper(state: Dictionary, id: String) -> bool:
	return is_on(state) and not paper(state, id).is_empty()


## The open paper with this id, or {}.
static func paper(state: Dictionary, id: String) -> Dictionary:
	for one: Dictionary in state["firm"]["errands"]["papers"]:
		if str(one["id"]) == id and str(one["state"]) == Errands.OPEN:
			return one
	return {}


static func _is_ours(one: Dictionary) -> bool:
	return str(one["state"]) == Errands.OPEN and Errands.info(str(one["id"])).has("called")


static func _small(state: Dictionary) -> Array:
	return (state["firm"]["errands"]["papers"] as Array).filter(func(one: Dictionary) -> bool: return _is_ours(one) and str(one["id"]) != "school")


## The way home leads to the day somebody else does what is on this paper.
static func is_lost_next(state: Dictionary, one: Dictionary) -> bool:
	var home: int = int((state["firm"].get("rest", {}) as Dictionary).get("day", int(state["firm"]["day"]) + 1))
	return int(one.get("lost_day", -1)) >= 0 and home >= int(one["lost_day"])


## Rolf's paper hangs there on the last evening for it, and there is no time to go.
static func is_rolfs_last(state: Dictionary) -> bool:
	return is_lost_next(state, paper(state, "mill")) and int(paper(state, "mill")["size"]) > int(state["firm"]["errands"]["left"])


## Every paper on the hooks, the school's too.
static func hanging(state: Dictionary) -> int:
	return (state["firm"]["errands"]["papers"] as Array).filter(_is_ours).size()


## Whose of the small papers there is time for today, all of them together, when somebody opens. The school's has its own step.
static func fitting(state: Dictionary) -> Array:
	var out: Array = []
	if not is_on(state):
		return out
	var left: int = int(state["firm"]["errands"]["left"])
	for one: Dictionary in _small(state):
		var takes: int = int(one["size" if (one["phone_lines"] as Array).is_empty() else "phone_size"])
		if _fits(state, one) and takes <= left:
			left -= takes
			out.append(str(one["who"]).get_slice(",", 0))
	return out


## Where there are papers left that somebody has to drive to, and there is no time for it today: the names of the places.
static func too_far(state: Dictionary) -> Array:
	return (state["firm"]["errands"]["papers"] as Array).filter(func(one: Dictionary) -> bool:
		return _is_ours(one) and str(one["place"]) != NetworkSim.GARAGE and int(one["size"]) > int(state["firm"]["errands"]["left"])).map(func(one: Dictionary) -> String: return str(one["who"]).get_slice(", ", 1))


## True when some of what hangs there can still be done today.
static func _fits(state: Dictionary, one: Dictionary) -> bool:
	var left: int = int(state["firm"]["errands"]["left"])
	if not Errands.only_talks(str(one["id"])) and not (one["phone_lines"] as Array).is_empty() and left >= int(one["phone_size"]):
		return true
	if str(one["place"]) == NetworkSim.GARAGE:
		return false
	return int(one["size"]) <= left and (str(one["place"]) != OutWork.CLINIC or bool(state["firm"]["clinic"]["open_tonight"]))


static func step(state: Dictionary) -> String:
	if not is_on(state):
		return ""
	var at: String = str(state["place"]["at"])
	var small: Array = _small(state)
	for one: Dictionary in small:
		if str(one["place"]) == at and at != NetworkSim.GARAGE:
			return "errand_" + str(one["id"])
	# What was done here has its end first, whoever waits elsewhere.
	if (at == OutWork.CLINIC and Errands.is_done_today(state, "clinic")) or (at == MillWork.MILL and Errands.is_done_today(state, "mill")):
		return "errand_done_here" if hanging(state) > 0 else "errand_done_last"
	# Somebody who waits for us goes before a paper that can hang there.
	var school: String = _school(state, at)
	if hanging(state) == 0 and (school == "" or IDLE.has(school)) and at == NetworkSim.GARAGE and Errands.is_tomas_just_done(state):
		return "errand_done_tomas"
	if small.is_empty() or (school != "" and not IDLE.has(school)) or at == SchoolDay.SITE:
		return school
	if not at in [NetworkSim.GARAGE, OutWork.OFFICE]:
		return "errand_done_here"
	var none_done: bool = (state["firm"]["errands"]["papers"] as Array).all(func(one: Dictionary) -> bool: return str(one["id"]) == "school" or str(one["state"]) == Errands.OPEN)
	if not bool(state["firm"]["errands"]["read"]) and none_done:
		return "errands_read"
	if not paper(state, "tomas").is_empty() and not (paper(state, "tomas")["rang"] as Array).is_empty():
		return "errand_tomas"
	if not paper(state, PerDoor.ID).is_empty() and not (paper(state, PerDoor.ID)["rang"] as Array).is_empty():
		return "errand_ingegerd"
	if small.any(func(one: Dictionary) -> bool: return _fits(state, one)):
		return "errands_pick" if none_done else "errands_left"
	return school if school != "" else "errands_full"


## The note can hang there whatever is going on at the school, so its steps come where there would be nothing else to do.
static func _school(state: Dictionary, at: String) -> String:
	var own: String = _school_only(state, at)
	if (own == "" or IDLE.has(own)) and own != "wait_letters" and at != SchoolDay.SITE and bool((state["firm"].get("staff", {}) as Dictionary).get("looking", false)) and str(state["firm"]["school"]["stage"]) != SchoolJob.NOTE \
			and not (state["firm"] as Dictionary).has("spring"):  # those who come in January are with GuideSpring
		var note: String = _note(state)
		if own == "" or not IDLE.has(note):
			return note
	return own


## There is something wrong in the box, or it is right and those that have given up have to ask again.
static func _mend(school: Dictionary) -> String:
	if not (school["double"] as Dictionary).is_empty():
		return "school_double"
	return "school_mend" if (school["can_ask"] as Array).is_empty() else "school_renew"


## At the school when somebody of ours has been there: the sixteen, or the others when the sixteen work.
static func _what_is_left(state: Dictionary) -> String:
	var school: Dictionary = state["firm"]["school"]
	if not bool(school["mended"]):
		return _mend(school)
	if (school["later"] as Dictionary).is_empty():
		return "school_done"
	var told: bool = (state["firm"]["staff"]["tells"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == "one_more")
	if str(school["stage"]) == SchoolJob.RESULT:
		return "school_copier" if told else "school_done"  # nobody has said that anything is wrong yet
	return "school_copier" if school["wrote_about"] == [SchoolDay.COPIER] else "school_others"


static func _note(state: Dictionary) -> String:
	var staff: Dictionary = state["firm"]["staff"]
	if (staff["letters"] as Dictionary).size() > (staff["met"] as Dictionary).size():
		return "meet" if int(state["firm"]["errands"]["left"]) > 0 else "meet_full"
	return "choose" if bool(staff["all_written"]) else "wait_letters"


static func _school_only(state: Dictionary, at: String) -> String:
	var firm: Dictionary = state["firm"]
	if not firm.has("school"):
		return ""
	var school: Dictionary = firm["school"]
	var staff: Dictionary = firm["staff"]
	var there: bool = at == SchoolDay.SITE
	var said: Array = school["said"]
	match str(school["stage"]):
		SchoolJob.MAIL:
			if there:
				return "school_ask" if SchoolWork.knows_why(firm) else "school_look"
			if not GameDate.is_working_day(int(firm["day"])):
				return "school_weekend"
			return "go_school" if int(paper(state, "school").get("size", 0)) <= int(firm["errands"]["left"]) else "errands_full"
		SchoolJob.DAYTIME:
			if there:
				return "school_look" if not SchoolWork.knows_why(firm) else "home_school" if Staff.is_open() else "school_come"
			if said.has("note/nobody") or not Staff.is_open():
				return "school_come_mail"
			return "hang_note" if said.has("jocke/ask") or at == OutWork.OFFICE else "ask_jocke"
		SchoolJob.NOTE:
			return _note(state)
		SchoolJob.READY:
			return "write_paper"
		SchoolJob.PLANNED:
			if not bool(school["self_goes"]):
				return "wait_school"
			if int(school["go_day"]) != int(firm["day"]):
				return "wait_lesson" if not there else "home_school" if SchoolWork.knows_why(firm) else "school_look"
			if bool(school["mended"]) and bool(school["touched"]):
				if not there:
					return "wait_result"
				if not (school["taken"] as Array).is_empty():
					return "school_taken"
				if not (school["teacher_lines"] as Array).is_empty():
					return "school_all"
				return "school_done_day" if SchoolWork.is_done_today(school) else "school_done"
			return _mend(school) if there else "go_school_day"
		SchoolJob.RINGS:
			return "staff_rings"
		SchoolJob.RESULT:
			# It is told, so it can be put right before it hits somebody.
			if not there and not (school["later"] as Dictionary).is_empty() and (staff["tells"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == "one_more"):
				return "read_tells"
			return "wait_result" if not there else _what_is_left(state)
		SchoolJob.AGAIN:
			if bool(school["mended"]) and (school["later"] as Dictionary).is_empty():
				return ("school_done" if (school["taken"] as Array).is_empty() else "school_taken") if there else "wait_result"
			if not there and str(staff["hired"]) == "" and not GameDate.is_working_day(int(firm["day"])):
				return "school_weekend"
			return _what_is_left(state) if there else "school_again" if str(staff["hired"]) != "" else "school_back"
		SchoolJob.OVER:
			if there:
				return "school_done"
			if str(school["contract"]) == "":
				return "answer_agneta" if Staff.is_open() else "answer_school"
	return "wait_salary" if str(staff["hired"]) != "" and int(staff["months"]) == 0 else ""


## What is wrong with the rules that are there already for Tomas's new program: {"do", "no", "from", "good", "at"}. "do" is
##   "remove": others get in by it, and he doesn't need it, or it leads somewhere else
##   "change": others get in by it, and his address is all that is missing in it
##   "block": others get in by it, and somebody else needs it, so it is kept off this port from above
##   "hidden": his own rule is right, and this one above it decides first
## "no" and "good" are the numbers of the rule and of his own one in the list, "good" 0 without one. {} when a rule of his own
## is all that is missing.
static func rule_in_the_way(state: Dictionary) -> Dictionary:
	var found: Dictionary = (state["firm"]["errands"] as Dictionary).get("tomas", {})
	var machine: Dictionary = Guide.machine_of(state, Customers.TOMAS)
	if found.is_empty() or bool(found["ok"]) or machine.is_empty():
		return {}
	var door: Dictionary = Errands.info("tomas")["door"]
	var home: String = str(state["firm"]["customers"][Customers.TOMAS]["home"])
	var rules: Array = state["devices"][Guide.NEW_ROUTER].get("rules", [])
	for at: int in rules.size():
		var rule: Dictionary = rules[at]
		if not (found["open"] as Array).any(func(id: Variant) -> bool: return int(id) == int(rule["id"])):
			continue
		var without: Array = rules.filter(func(one: Dictionary) -> bool: return int(one["id"]) != int(rule["id"]))
		var good: int = _own_rule(rules, door, home, str(machine["ip"]), int(rule["id"]))
		var out: Dictionary = {"do": "remove", "no": at + 1, "from": str(rule["from"]), "good": good, "at": Guide.own_addresses(state)[int(rule["outside"]) - 1]}
		if int(rule["port"]) == 0 and Guide._is_needed(state, rule):
			out["do"] = "block"
		elif good == 0 and int(rule["port"]) == int(door["port"]) and str(rule["to_ip"]) == str(machine["ip"]) \
				and [1, 2].all(func(outside: int) -> bool: return not Guide._leads_to({"rules": without}, door, outside, home, str(machine["ip"]))):
			out["do"] = "change"
		return out
	if str(found["code"]) == "OK":
		return {}
	var own: int = _own_rule(rules, door, home, str(machine["ip"]))
	if own == 0:
		return {}
	var first: Dictionary = FirewallRule.deciding(rules, home, int(rules[own - 1]["outside"]), str(door["proto"]), int(door["port"]))
	if int(first["id"]) == int(rules[own - 1]["id"]):
		return {}  # nothing is wrong with the rules
	return {"do": "hidden", "no": rules.find(first) + 1, "from": str(first["from"]), "good": own, "at": ""}


## The number of the rule that is for him alone and leads where it should, or 0. `but` is the id of one that does not count.
static func _own_rule(rules: Array, door: Dictionary, home: String, ip: String, but: int = -1) -> int:
	for at: int in rules.size():
		var rule: Dictionary = rules[at]
		if int(rule["id"]) != but and str(rule["from"]) == home and str(rule["action"]) == FirewallRule.ALLOW and str(rule["to_ip"]) == ip \
				and FirewallRule.misses(rule, home, int(rule["outside"]), str(door["proto"]), int(door["port"])).is_empty() \
				and FirewallRule.inside_port(rule, int(door["port"])) == int(door["port"]):
			return at + 1
	return 0


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	match step_id:
		"errands_read":
			return {"kind": "map", "place": OutWork.OFFICE}
		"errands_pick", "errands_left":
			return {"kind": "thing", "thing": "hooks"} if str(state["place"]["at"]) == OutWork.OFFICE else {"kind": "map", "place": OutWork.OFFICE}
		"errand_tomas", "errand_ingegerd":
			return {"kind": "router5", "field": "rules"} if str(state["place"]["at"]) == NetworkSim.GARAGE else {"kind": "map", "place": NetworkSim.GARAGE}
		"errand_done_here", "errand_done_last", "home_school", "school_done", "school_done_day":
			return {"kind": "map", "place": NetworkSim.GARAGE}
		"go_school", "go_school_day", "school_back", "read_tells":
			return {"kind": "map", "place": SchoolDay.SITE}
		"errand_clinic":
			return {"kind": "device", "device": "k_card"}
		"errand_mill":
			return {"kind": "device", "device": "m_saw"}
		"school_ask", "school_come":
			return {"kind": "person", "who": "agneta"}
		"school_renew":
			return {"kind": "device", "device": str((state["firm"]["school"]["can_ask"] as Array)[0])}
		"school_all":
			return {"kind": "person", "who": "teacher"}
		"school_double":
			var both: Dictionary = state["firm"]["school"]["double"]
			return {"kind": "device", "device": str(both["typed"] if str(both["typed"]) != "" else "s_box")}
		"school_look", "school_mend", "school_taken", "school_copier", "school_others":
			return {"kind": "device", "device": "s_box"}
		"ask_jocke":
			return {"kind": "person", "who": "jocke"} if str(state["place"]["at"]) == NetworkSim.GARAGE else {"kind": "map", "place": NetworkSim.GARAGE}
		"hang_note", "meet", "choose":
			return {"kind": "thing", "thing": "note"} if str(state["place"]["at"]) == OutWork.OFFICE else {"kind": "map", "place": OutWork.OFFICE}
		"write_paper", "school_again":
			return {"kind": "thing", "thing": "paper"}
		"staff_rings":
			return {"kind": "thing", "thing": "phone"}
		"answer_agneta", "answer_school", "school_come_mail":
			return {"kind": "pc", "device": OutWork.OFFICE_PC if str(state["place"]["at"]) == OutWork.OFFICE else "pc1", "window": "mail", "field": ""}
	return {"kind": "thing", "thing": "calendar"} if IDLE.has(step_id) and GuideSites.has_calendar(state) else {"kind": "none"}


## Who still waits, and what there is time for today: one truth, the same as at the foot of a paper.
static func _papers_left(state: Dictionary) -> String:
	var words: Dictionary = Errands.file()["papers_left"]
	var open: Array = _open(state)
	var left: int = int(state["firm"]["errands"]["left"])
	if open.is_empty():
		return ""
	if open.size() == 1:
		var only_a_call: bool = str(open[0]["place"]) != NetworkSim.GARAGE and int(open[0]["size"]) > left
		return str(words["one_call" if only_a_call else "one_left"]).format(_called(open[0]))
	# Somebody who has been called today can be called again however full the day is.
	var again: Array = fitting(state) if left == 0 else []
	var names: Array = open.map(func(one: Dictionary) -> String: return str(_called(one)["name"]))
	var last: String = names.pop_back()
	return str(words["many_left"]).format({"names": ", ".join(PackedStringArray(names)) + str(words["and"]) + last}) + " " + (str(words["again"]).format({"who": again[0]}) if not again.is_empty() else str(words["time_%d" % mini(left, 4)]))


## The papers that hang there, from the first hook to the last.
static func _open(state: Dictionary) -> Array:
	var out: Array = (state["firm"]["errands"]["papers"] as Array).filter(_is_ours)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["hook"]) < int(b["hook"]))
	return out


static func _called(one: Dictionary) -> Dictionary:
	var called: Dictionary = (Errands.info(str(one["id"]))["called"] as Dictionary).duplicate()
	if not called.has("short"):
		called["short"] = called["name"]
	return called


## What the papers say about waiting: "say" while there is time today, "stay" when the day is full. Then the one somebody else does before
## the player is back is left out.
static func _about_waiting(state: Dictionary, key: String) -> String:
	var open: Array = _open(state)
	if key == "stay" and is_rolfs_last(state):
		open = open.filter(func(one: Dictionary) -> bool: return str(one["id"]) != "mill")
	if open.is_empty():
		return ""
	var words: Dictionary = Errands.file()["papers_left"]
	return str(words["one_%ss" % key]).format(_called(open[0])) if open.size() == 1 else str(words["many_" + key])


static func values(state: Dictionary) -> Dictionary:
	if not is_on(state):
		return {}
	var firm: Dictionary = state["firm"]
	var who: String = str((firm.get("staff", {}) as Dictionary).get("hired", ""))
	var out: Dictionary = {"port": str(Errands.port()), "who": str(Staff.info(who)["called"]) if who != "" else "", "job": SchoolWork.kr(int(SchoolWork.value("job"))),
			"papers": {1: "one paper", 2: "two papers", 3: "three papers"}.get((firm["errands"]["papers"] as Array).size(), ""),
			"left": {0: "nothing", 1: "a phone call"}.get(int(firm["errands"]["left"]), "")}
	var his: Dictionary = Guide.machine_of(state, Customers.TOMAS)
	if not his.is_empty():
		out["tomas_ip"] = str(his["ip"])
		out["tomas_home"] = str(firm["customers"][Customers.TOMAS]["home"])
	var stands: Dictionary = rule_in_the_way(state)
	if not stands.is_empty():
		var words: Dictionary = Errands.info("tomas")["rules"]
		out["open_no"] = stands["no"]
		out["open_from"] = str(words["anyone"]) if str(stands["from"]) == FirewallRule.ANY else str(stands["from"])
		out["open_at"] = stands["at"]
		out["open_rest"] = str(words["own_is_there" if int(stands["good"]) > 0 else "own_is_missing"]).format({"good_no": stands["good"]})
		out["good_no"] = stands["good"]
	if not paper(state, PerDoor.ID).is_empty():
		out.merge(PerDoor.values(state))
	out["papers_left"] = _papers_left(state)
	var asks := PackedStringArray(((firm.get("school", {}) as Dictionary).get("can_ask", []) as Array).map(func(id: String) -> String: return str(id.trim_prefix("s_pc").to_int())))
	out["asks"] = "".join(asks) if asks.size() < 2 else ", ".join(asks.slice(0, -1)) + " or " + asks[-1]
	var both: Dictionary = (firm.get("school", {}) as Dictionary).get("double", {})
	if not both.is_empty():
		out["double_ip"] = str(both["ip"])
		out["double_one"] = str(both["one"])
		out["double_other"] = str(both["other"])
	for one: Dictionary in ((firm.get("school", {}) as Dictionary).get("taken", []) as Array).slice(0, 1):
		out["taken_ip"] = str(one["ip"])
		out["taken_who"] = str(one["who"])
	out["far"] = " or ".join(PackedStringArray(too_far(state)))
	out["papers_say"] = _about_waiting(state, "say")
	out["papers_stay"] = _about_waiting(state, "stay")
	out["rolf_when"] = str(paper(state, "mill").get("lost_when", ""))
	# The router may have two addresses, and his program reaches his machine through both.
	var own: Array = Guide.own_addresses(state)
	for part: String in ["note", "say", "where"]:
		out["either_" + part] = str(Errands.info("tomas")["either"][part]).format({"first": own[0], "second": own[1]}) if own.size() > 1 and str(own[1]) != "" else ""
	if firm.has("school") and int(firm["school"]["go_day"]) >= 0:
		out["go_day"] = str(GameDate.of(int(firm["school"]["go_day"]))["text"])
	if firm.has("school"):
		out["next_day"] = str(GameDate.of(SchoolDay.next_school_day(int(firm["day"])))["text"])
	return out
