class_name GuideCare
extends RefCounted
## What the friend wants next on the evenings of the clinic's autumn: Stellan and the X-ray pictures, the router's log, the copies, the
## computer that is shut in, and the day with three papers. Like GuideSites it reads the state, names one step and changes nothing.
## step() is "" when nothing of this is going on where the player is, and then the others decide.
##
## A step is told by what is so now. Whoever does things in another order, or in another way that works, is never sent back.
## The words are in data/care_steps.json. Which of a step's texts is the true one is said by variants(), and texts() fills them in.

const PATH := "res://data/care_steps.json"
const DOORS := "res://data/site_steps.json"
const STEPS: PackedStringArray = ["care_phone", "go_clinic_xray", "xray_rule", "xray_port", "xray_try", "xray_no_way_back", "xray_served", "xray_drives", "xray_bill",
		"care_go", "care_wait", "care_home", "log_read", "log_do", "log_micke_shut",
		"copy_mail", "copy_look", "copy_old", "copy_make", "copy_tell", "copy_parts", "copy_wait", "copy_machine", "copy_door", "copy_on", "copy_bag", "copy_first", "copy_back", "copy_label", "copy_bill",
		"alone_ask", "alone_parts", "alone_make", "alone_too_much", "alone_too_little", "alone_street", "alone_left", "alone_show", "alone_bill",
		"papers", "paper_school", "paper_mill", "paper_tomas", "papers_left", "papers_sent", "papers_done", "paper_missed"]
## Where the player can only wait, or may leave everything as it is.
const IDLE: PackedStringArray = ["care_wait", "log_do", "copy_wait", "alone_parts", "papers_sent", "papers_done"]
const PARTS: PackedStringArray = ["say", "ask", "task", "where"]
## The steps where an invoice to the clinic is written.
const BILLS: PackedStringArray = ["xray_bill", "copy_bill", "alone_bill", "monday_bill"]
const NOON := 720
## The names that begin with a small letter in the middle of a sentence.
const NAMES: PackedStringArray = ["router", "inner", "gateway_box", "from", "box", "thing", "things", "other", "copy_place", "places"]
## Seats that got no address on the first day.
const FRONT_ROW := 4
const XRAY_PC := "k_xray"
## What NoteSeenCommand is given when the player has pressed Why and seen that the X-ray computer cannot answer Stellan.
const WHY_READ := "xray_why_read"
const TREAT_PC := "k_treat"
const GUEST_PC := "k_guest"
const ROUTERS: PackedStringArray = ["k_router", "k_air", "k_r5", "k_r8"]


static func file() -> Dictionary:
	return OutWork.read_file(PATH)["c1"]


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id) or GuideCareC2.owns(step_id) or GuideCareC3.owns(step_id) or GuideConsole.owns(step_id)


## Its place among the steps of the whole autumn.
static func place_of(step_id: String) -> int:
	if GuideConsole.owns(step_id):
		return STEPS.size() + GuideCareC2.STEPS.size() + GuideCareC3.STEPS.size() + GuideConsole.STEPS.find(step_id)
	if GuideCareC3.owns(step_id):
		return STEPS.size() + GuideCareC2.STEPS.size() + GuideCareC3.STEPS.find(step_id)
	return STEPS.size() + GuideCareC2.STEPS.find(step_id) if GuideCareC2.owns(step_id) else STEPS.find(step_id)


static func is_idle(step_id: String) -> bool:
	return IDLE.has(step_id) or GuideCareC2.is_idle(step_id) or GuideCareC3.is_idle(step_id) or GuideConsole.is_idle(step_id)


static func is_on(state: Dictionary) -> bool:
	return state.has("firm") and (state["firm"] as Dictionary).has("care")


static func _care(state: Dictionary) -> Dictionary:
	return state["firm"]["care"]


static func _at(state: Dictionary) -> String:
	return str(state["place"]["at"])


static func _is_done(state: Dictionary, evening: String) -> bool:
	return (_care(state)["done"] as Dictionary).has(evening)


static func _is_today(state: Dictionary, evening: String) -> bool:
	return int((_care(state)["done"] as Dictionary).get(evening, -1)) == int(state["firm"]["day"])


static func _is_open_late(state: Dictionary) -> bool:
	return bool(state["firm"]["clinic"]["open_tonight"])


## What has been read is noted under the same key as every other letter's.
static func _has_read(state: Dictionary, mail_id: String) -> bool:
	return (state["firm"]["seen"] as Dictionary).has("mail_" + mail_id)


static func _mail(state: Dictionary, mail_id: String) -> Dictionary:
	for one: Dictionary in _care(state)["mails"]:
		if str(one["id"]) == mail_id:
			return one
	return {}


static func _can_say(state: Dictionary, who: String, line: String) -> bool:
	return ((_care(state)["lines"] as Dictionary).get(who, []) as Array).has(line)


# ---------------------------------------------------------------------------
# The step

static func step(state: Dictionary) -> String:
	if not is_on(state):
		return ""
	# From the evening after the three papers on. One that can only wait does not hide a bill.
	var later: String = GuideCareC3.step(state)
	if later == "" or is_idle(later):
		# The lamp can be left alone. A bill for the night, or a copy that has stopped, is still there on its evenings.
		var before: String = GuideCareC2.step(state)
		if later == "" or (before != "" and not is_idle(before)):
			later = before
	if later != "" and not is_idle(later):
		return later
	var next: String = ""
	match str(_care(state)["stage"]):
		Care.XRAY:
			next = _xray(state)
		Care.LOG:
			next = _log(state)
		Care.COPY:
			next = _copy(state)
		Care.ALONE:
			next = _alone(state)
		Care.PAPERS:
			next = _papers(state)
		Care.FIX, Care.MONDAY:
			# What is done there has steps of its own. Here is only the way there, and the way home from the first of them.
			if not _is_done(state, str(_care(state)["stage"])):
				next = _to_clinic(state)
			elif str(_care(state)["stage"]) == Care.FIX and _at(state) == OutWork.CLINIC and _is_today(state, Care.FIX):
				next = "care_home"
	if next != "" and not is_idle(next):
		return next
	var bill: String = _bill(state)
	if bill != "":
		return bill
	if _at(state) == NetworkSim.GARAGE and _is_micke_shut(state):
		return "log_micke_shut"
	return later if later != "" else next


## True when this goes before what GuideSites says. At the clinic the job of the evening is what is on the table: a computer that stands
## without a cable in the middle of it is no accident, and what Eva needs is a part of the job.
static func goes_before(state: Dictionary, own: String) -> bool:
	var mine: String = step(state)
	if GuideCareC2.is_in_the_night(state):
		return mine != ""
	if mine == "rest_sent" and own == "waits_elsewhere":
		return false  # there is only waiting left of the updates, and somebody else needs the player
	if mine == "" or Guide.is_idle(own) or own == "waits_elsewhere":
		return mine != ""
	# The phone, or the red lamp, is how the player hears that something is wrong at the clinic.
	if mine in ["lamp_red", "lamp_call"] and own in ["go_clinic_broken", "clinic_broken", "wait_clinic_broken"]:
		return true
	if mine == "lamp_try" and GuideCareC3.is_trying(state):
		return true
	if _at(state) != OutWork.CLINIC or mine == "care_home":
		return false
	# She has said yes to a restart of both, so she hears that it is back when both have been done, and the copy gets there.
	if own == "clinic_back" and mine in ["fix_one", "fix_two", "fix_copy"]:
		return true
	return own in ["home_clinic", "home_clinic_2", "home_meter", "home_meter_visit", "save_air"] \
			or (own == "clinic_back" and (str(_care(state)["stage"]) == Care.ALONE or not bool((state["firm"]["clinic"] as Dictionary).get("paused_off", false)))) \
			or (own == "clinic_broken" and (str(_care(state)["stage"]) == Care.ALONE or mine in ["fix_journal", "monday"]))


## An invoice that waits to be written, in the garage: that is where the paper lies.
static func _bill(state: Dictionary) -> String:
	if _at(state) != NetworkSim.GARAGE or (_care(state)["due"] as Array).is_empty():
		return ""
	return str({"visit": "xray_bill", "copy": "copy_bill", "alone": "alone_bill"}.get(str(_care(state)["due"][0]["kind"]), ""))


## Going there and waiting for them to be open again, for work that is left at the clinic.
static func _to_clinic(state: Dictionary) -> String:
	if _at(state) in [NetworkSim.GARAGE, OutWork.OFFICE]:
		return ("care_go" if _at(state) == NetworkSim.GARAGE else "") if _is_open_late(state) else "care_wait"
	return ""


## What is done from the garage. Whoever is somewhere else hears that it waits for them there.
static func _in_garage(state: Dictionary, step_id: String) -> String:
	return step_id if _at(state) == NetworkSim.GARAGE else "care_home" if _at(state) == OutWork.CLINIC else ""


static func _xray(state: Dictionary) -> String:
	var care: Dictionary = _care(state)
	var door: Dictionary = care["door"]
	var there: bool = _at(state) == OutWork.CLINIC
	if _is_done(state, Care.XRAY):
		if not there or not _is_today(state, Care.XRAY):
			return ""
		return "xray_served" if _can_say(state, "eva", "xray/you_served") else "xray_drives" if _can_say(state, "eva", "xray/you_drives") else "care_home"
	if bool(care["rings"]):
		return "care_phone" if _at(state) == NetworkSim.GARAGE else ""
	if not there:
		var next: String = _to_clinic(state)
		return "go_clinic_xray" if next == "care_go" and not _has_been_there(state, int(care["day"])) else next
	if str(door["open_to"]) == "":
		return "xray_rule"
	if int(door["other_port"]) > 0 and int(door["port"]) != int(door["other_port"]) and not _leads_to_xray(state, int(door["port"])):
		return "xray_port"
	return "xray_no_way_back" if str(door["tried"]) == "waiting" and gateway_fault(state) != "" else "xray_try"


static func _has_been_there(state: Dictionary, since: int) -> bool:
	return (state["firm"]["clinic"]["trips"] as Array).any(func(trip: Dictionary) -> bool: return str(trip["place"]) == OutWork.CLINIC and int(trip["day"]) >= since)


static func _log(state: Dictionary) -> String:
	if not _is_done(state, Care.LOG):
		return "log_read" if _at(state) == NetworkSim.GARAGE else ""
	return "log_do" if _is_today(state, Care.LOG) and _at(state) == NetworkSim.GARAGE else ""


## He has said on the phone where he logs in from, and the rules stop him there: {"ips": [his addresses that are stopped]}, or {"ask": true} when
## he has not been asked yet which address he has at work. {} when he gets in, or when nobody can know that he does not.
static func _micke_is_out(state: Dictionary) -> Dictionary:
	var said: Array = _care(state)["said"]
	var micke: Dictionary = _care(state)["micke"]
	if not said.has("micke/from") or (bool(micke["home"]) and bool(micke["work"])):
		return {}
	if not bool(micke["work"]) and not said.has("micke/work_address"):
		return {"ask": true}
	var ips: Array = []
	if not bool(micke["home"]):
		ips.append(_ip_of(str(state["firm"]["customers"][Customers.MICKE]["home"])))
	if not bool(micke["work"]):
		ips.append(_ip_of(str(Care.value("strangers")["micke_work"])))
	return {"ips": ips}


## He has written that he is shut out, and he still is.
static func _is_micke_shut(state: Dictionary) -> bool:
	var micke: Dictionary = _care(state)["micke"]
	return CareWork.is_waiting(state["firm"], Customers.MICKE) and not (bool(micke["home"]) and bool(micke["work"]))


## The step for somebody who is cut off and has written one of these evenings' letters about it, or "". Guide asks when its own answer would
## be the ordinary "trouble". What is wrong with a machine that does not run is told there.
static func trouble(state: Dictionary, who: String) -> String:
	if not is_on(state) or CareWork.instead_of(state["firm"], who).is_empty() or not bool(Guide.machine_of(state, who).get("on", false)):
		return ""
	if who == Customers.TOMAS:
		return "paper_missed" if _is_tomas_shut(state) else ""
	return "log_micke_shut" if _is_micke_shut(state) else ""


# The copies ---------------------------------------------------------------

## The copy that counts: the one Eva has said yes to, or else the last one that was set up. {} when there is none.
static func made_copy(state: Dictionary) -> Dictionary:
	var care: Dictionary = _care(state)
	var out: Dictionary = {}
	for one: Dictionary in care["copies"]:
		if str(one["kind"]) == str(care["agreed"]):
			return one
		out = one
	return out


static func _way(state: Dictionary, kind: String) -> Dictionary:
	return (_care(state)["copy_ways"] as Dictionary).get(kind, {})


static func _is_on_server(kind: String) -> bool:
	return kind != "" and str(Care.value("copies")[kind]["to"]) == "machine"


static func _copy(state: Dictionary) -> String:
	var care: Dictionary = _care(state)
	var there: bool = _at(state) == OutWork.CLINIC
	var agreed: String = str(care["agreed"])
	var made: Dictionary = made_copy(state)
	if _is_done(state, Care.COPY):
		if not there or not _is_today(state, Care.COPY):
			return ""
		return "care_home" if _is_what_eva_wants(state) else "copy_tell"
	if made.is_empty() and agreed == "" and int(care["old_page"]) < 0 and not there and not _has_read(state, "birgitta_disk"):
		return "copy_mail" if _at(state) == NetworkSim.GARAGE else ""
	# What has to be there first is bought and made at home.
	if agreed != "" and (made.is_empty() or str(made["kind"]) != agreed):
		var before: String = _before_copy(state, agreed)
		if before != "":
			return before
	if not made.is_empty() and _is_on_server(str(made["kind"])) and Guide.machine_of(state, str(Care.value("copy")["customer"])).is_empty():
		return _on_server(state, "copy_machine")
	if not made.is_empty() and _is_stopped_by_router(state, made):
		return _on_server(state, "copy_door")
	if not there:
		return _to_clinic(state)
	if made.is_empty() and agreed == "":
		if int(care["old_page"]) < 0:
			return "copy_look"
		return "copy_old" if _can_say(state, "birgitta", "copy/you_page") and not (care["said"] as Array).has("eva/copy/" + str(care["choice"])) else "copy_make"
	if agreed == "":
		return "copy_tell"
	if made.is_empty() or str(made["kind"]) != agreed:
		return "copy_make"
	if agreed == "disk2" and int(care["bag"]) < 0:
		return "copy_bag"
	if str(made["at"]) == "02:00" and str(care["evenings"]) != "night":
		return "copy_on"
	if (made["nights"] as Array).is_empty() or bool(made["spoiled"]):
		return "copy_first"
	return "copy_back" if int(made["tried_back"]) < 0 else "copy_label"


static func _is_what_eva_wants(state: Dictionary) -> bool:
	var made: Dictionary = made_copy(state)
	return not made.is_empty() and str(made["kind"]) == str(_care(state)["agreed"])


## The parts, or the machine on our server, that this way to copy needs before it can be set up at the clinic. "" when it is there.
static func _before_copy(state: Dictionary, kind: String) -> String:
	if _is_on_server(kind):
		if Guide.machine_of(state, str(Care.value("copy")["customer"])).is_empty():
			return _on_server(state, "copy_machine")
		# Whoever is in the garage already makes the way in too, and is spared a drive back for it.
		return "copy_door" if _at(state) == NetworkSim.GARAGE and copy_rule(state).is_empty() else ""
	if not (Care.value("copies")[kind] as Dictionary).has("item"):
		return ""
	match str(_way(state, kind).get("order", "none")):
		"none":
			return "copy_parts"
		"ordered":
			return "copy_wait" if _at(state) != OutWork.CLINIC else "care_home"
	return ""


## The Server window and the router's page are reached from both of our desks.
static func _on_server(state: Dictionary, step_id: String) -> String:
	return step_id if _at(state) in [NetworkSim.GARAGE, OutWork.OFFICE, OutWork.CLINIC] else ""


static func _is_stopped_by_router(state: Dictionary, made: Dictionary) -> bool:
	return _is_on_server(str(made["kind"])) and not bool(_way(state, str(made["kind"])).get("ok", true)) and copy_rule(state).is_empty()


## The rule in the garage's router that leads from outside to the clinic's machine, or {}.
static func copy_rule(state: Dictionary) -> Dictionary:
	var machine: Dictionary = Guide.machine_of(state, str(Care.value("copy")["customer"]))
	var inside: int = int(Care.value("copy")["port"])
	for one: Dictionary in state["devices"][Guide.NEW_ROUTER]["rules"]:
		if str(one["action"]) != FirewallRule.ALLOW or str(one["to_ip"]) != str(machine.get("ip", "")) or not str(one["proto"]) in ["tcp", FirewallRule.ANY]:
			continue
		if (int(one["to_port"]) if int(one["to_port"]) > 0 else int(one["port"])) in [inside, 0] and str(one["from"]) in [FirewallRule.ANY, clinic_ip(state)]:
			return one
	return {}


static func clinic_ip(state: Dictionary) -> String:
	return str(((state["firm"]["lines"] as Dictionary).get(OutWork.CLINIC, {}) as Dictionary).get("ip", ""))


# The computer that is shut in -----------------------------------------------

static func _alone(state: Dictionary) -> String:
	var care: Dictionary = _care(state)
	var there: bool = _at(state) == OutWork.CLINIC
	if str(_mail(state, "eva_alone").get("reply", "")) == "":
		return "alone_ask" if _at(state) == NetworkSim.GARAGE else _shutting_in(state) if there and not _is_as_it_was(state) else ""
	if _is_done(state, Care.ALONE):
		if not there:
			return ""
		if bool(care["alone"]) and not GuideSites._broken(state["firm"]["clinic"]).is_empty():
			return "alone_left"
		if not _is_today(state, Care.ALONE):
			return ""
		if not bool(care["alone"]):
			# It was shut in a moment ago, and something has been opened since.
			return _shutting_in(state)
		return "alone_show" if _can_say(state, "birgitta", "alone/you_finished") and not (care["said"] as Array).has("birgitta/" + CareTalk.TICKED) else "care_home"
	if there:
		return _shutting_in(state)
	# The evening the answer goes there is time to think. After that they are expected.
	var alone_mail: Dictionary = _mail(state, "eva_alone")
	var answered_day: int = int((alone_mail.get("values", {}) as Dictionary).get("reply_day", alone_mail["day"]))
	if answered_day == int(state["firm"]["day"]) and not _has_been_there(state, int(care["day"])):
		return "alone_parts"
	if not GuideSites._orders(state, OutWork.CLINIC, "ordered").is_empty():
		return "care_wait"
	return _to_clinic(state)


## The X-ray computer still sits in the same network as the reception, and answers it.
static func _is_as_it_was(state: Dictionary) -> bool:
	return bool(_care(state)["pictures_work"]) and (_care(state)["gets_at"] as Array).any(func(one: Dictionary) -> bool: return str(one["from"]) == "k_rec" and str(one["way"]) == "switch" and bool(one["answers"]))


## What was ordered for the clinic stands on the floor of its cupboard, and nobody has unpacked it.
static func _is_boxed(state: Dictionary) -> bool:
	return GuideSites._orders(state, OutWork.CLINIC, "arrived").any(func(one: Dictionary) -> bool: return str(one["item"]) in ["r5w", "r5_attic", "r8", "s24v"])


static func _shutting_in(state: Dictionary) -> String:
	var care: Dictionary = _care(state)
	if _is_as_it_was(state):
		return "alone_make"
	if not bool(care["pictures_work"]):
		return "alone_too_much"
	if not (care["gets_at"] as Array).is_empty():
		return "alone_too_little"
	return "alone_street" if not (care["street"] as Array).is_empty() else "alone_left" if not GuideSites._broken(state["firm"]["clinic"]).is_empty() else "alone_show"


# The three papers -----------------------------------------------------------

static func _papers(state: Dictionary) -> String:
	var at: String = _at(state)
	var open: Array = open_papers(state)
	if _is_tomas_shut(state) and at == NetworkSim.GARAGE:
		return "paper_missed"
	if open.is_empty() and not sent_papers(state).is_empty():
		return "papers_sent" if at in [NetworkSim.GARAGE, OutWork.OFFICE] else ""
	if open.is_empty():
		return "papers_done" if _is_today(state, Care.PAPERS) and at != OutWork.CLINIC else ""
	for one: String in open:
		if {"care_school": SchoolDay.SITE, "care_mill": MillWork.MILL}.get(one, "") == at:
			return "paper_" + one.trim_prefix("care_")
	if not at in [NetworkSim.GARAGE, OutWork.OFFICE]:
		return "papers_left"
	if not bool(state["firm"]["errands"]["read"]):
		return "papers"
	# He has been asked. What is left of it is in the router in the garage, and there it comes first. Anywhere else it waits for the papers
	# that can be done from here.
	if open.has("care_tomas") and _has_rung_tomas(state) and (at == NetworkSim.GARAGE or for_today(state) == ["care_tomas"]):
		return "paper_tomas"
	var fits: Array = _that_fit(state)
	if fits.is_empty():
		return "errands_full"
	if fits == ["care_tomas"]:
		return "paper_tomas"
	return "school_weekend" if fits == ["care_school"] and not SchoolDay.is_school_day(int(state["firm"]["day"])) else "papers_left"


## Those there is time for today.
static func _that_fit(state: Dictionary) -> Array:
	var left: int = int(state["firm"]["errands"]["left"])
	return open_papers(state).filter(func(id: String) -> bool: return _size(state, id) <= left)


## Those that can be done today: there is time for them, and somebody is there.
static func for_today(state: Dictionary) -> Array:
	return _that_fit(state).filter(func(id: String) -> bool: return id != "care_school" or SchoolDay.is_school_day(int(state["firm"]["day"])))


## Those the player has to do something about. One that somebody of ours is on their way with is in good hands.
static func open_papers(state: Dictionary) -> Array:
	return (state["firm"]["errands"]["papers"] as Array).filter(func(one: Dictionary) -> bool:
		return str(one["id"]).begins_with("care_") and str(one["state"]) == Errands.OPEN and not _is_sent(state, one)).map(func(one: Dictionary) -> String: return str(one["id"]))


## The ones somebody of ours takes, the first day first.
static func sent_papers(state: Dictionary) -> Array:
	var out: Array = (state["firm"]["errands"]["papers"] as Array).filter(func(one: Dictionary) -> bool: return str(one["state"]) == Errands.OPEN and _is_sent(state, one))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["sent"]["day"]) < int(b["sent"]["day"]))
	return out


static func _is_sent(state: Dictionary, paper: Dictionary) -> bool:
	var sent: Variant = paper.get("sent", null)
	if not sent is Dictionary or not (sent as Dictionary).get("day", null) is int:
		return false
	# Zeb goes with a paper without being employed.
	var who: String = str((sent as Dictionary).get("who", ""))
	return who != "" and who in [str(state["firm"]["staff"]["hired"]), str((_care(state).get("goer", {}) as Dictionary).get("who", ""))]


## The name of whoever has the paper, and before anybody has it of whoever could take it. Zeb is not in Staff.hired: he has his own place in the firm.
static func _on_the_way(state: Dictionary) -> String:
	var sent: Array = sent_papers(state)
	if not sent.is_empty():
		return CareErrand.called(str(sent[0]["sent"]["who"]))
	return str((_care(state).get("goer", {}) as Dictionary).get("called", ""))


## In halves of what an errand takes. A call to Tomas takes one of them, and only the first time.
static func _size(state: Dictionary, id: String) -> int:
	if id == "care_tomas":
		return 0 if _has_rung_tomas(state) else int(Errands.file()["desk"])
	return int(GuideErrands.paper(state, id)["size"])


## How many of the room's computers have no internet now. The last addresses run out in the night, so it can be more than the front row.
static func _off_at_school(state: Dictionary) -> int:
	return (state["firm"]["school"]["room"] as Array).size() - int(state["firm"]["school"]["now"])


## The box has an address for these computers now, but they got none before and have not asked since. One of them has to be let to.
static func _can_ask(state: Dictionary) -> Array:
	return state["firm"]["school"]["can_ask"]


static func _has_rung_tomas(state: Dictionary) -> bool:
	return (_care(state)["said"] as Array).any(func(one: String) -> bool: return one.begins_with("tomas/"))


## He has written that no copy came, and nothing in the router lets the new one in.
static func _is_tomas_shut(state: Dictionary) -> bool:
	if not CareWork.is_waiting(state["firm"], Customers.TOMAS):
		return false
	var his: Dictionary = Guide.machine_of(state, Customers.TOMAS)
	return not (state["devices"][Guide.NEW_ROUTER]["rules"] as Array).any(func(one: Dictionary) -> bool:
		return str(one["action"]) == FirewallRule.ALLOW and int(one["port"]) in [Errands.port(), 0] and str(one["to_ip"]) == str(his.get("ip", "")))


# ---------------------------------------------------------------------------
# The way in to the X-ray computer

## The routers somebody on the internet meets on the way to the X-ray computer, the one at the fibre box first. As they stand, whatever rules
## there are.
static func way_in(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var inner: String = ""
	var gateway: String = str(state["devices"][TREAT_PC]["gateway"])
	for id: String in ROUTERS:
		var box: Dictionary = (state["devices"] as Dictionary).get(id, {})
		if not bool(box.get("present", false)):
			continue
		if bool(box["wan_linked"]):
			out.append(id)
		elif (box["nets"] as Array).any(func(net: Dictionary) -> bool: return str(net["ip"]) == gateway) and str(box["wan"]["ip"]) != "":
			inner = id
	if inner != "" and not out.is_empty():
		out.append(inner)
	return out


## The routers a question on this port really goes through, by their rules. The last one hands it over to the X-ray computer, or stops it.
static func followed(state: Dictionary, port: int) -> Array[String]:
	var out: Array[String] = []
	var at: String = way_in(state)[0] if not way_in(state).is_empty() else ""
	while at != "" and not out.has(at):
		out.append(at)
		var led: Dictionary = _rule_for(state, at, port)
		at = ""
		if led.is_empty() or str(led["to_ip"]) == xray_ip(state):
			break
		port = int(led["to_port"]) if int(led["to_port"]) > 0 else port
		for id: String in ROUTERS:
			var box: Dictionary = (state["devices"] as Dictionary).get(id, {})
			if bool(box.get("present", false)) and str(box["wan"]["ip"]) == str(led["to_ip"]):
				at = id
	return out


static func _rule_for(state: Dictionary, router: String, port: int) -> Dictionary:
	for one: Dictionary in state["devices"][router]["rules"]:
		if int(one["port"]) in [port, 0] and int(one["outside"]) == 1:
			return one if str(one["action"]) == FirewallRule.ALLOW else {}
	return {}


static func _leads_to_xray(state: Dictionary, port: int) -> bool:
	var way: Array[String] = followed(state, port)
	return not way.is_empty() and str(_rule_for(state, way[-1], port).get("to_ip", "")) == xray_ip(state)


## Where Stellan sits, as he says it himself.
static func corvane_ip() -> String:
	return _ip_of(str(Care.value("corvane")["host"]))


## The address of somebody on the internet, from the name they have in the network. What is an address already stays as it is.
static func _ip_of(host_id: String) -> String:
	if Ip.parse(host_id) >= 0:
		return host_id
	for one: Dictionary in OutWork.read_file("res://data/internet.json")["hosts"]:
		if "net:" + str(one["id"]) == host_id:
			return str(one["ip"])
	return ""


static func xray_ip(state: Dictionary) -> String:
	return str(state["devices"][XRAY_PC]["ports"]["eth0"]["ip"])


## What is wrong with where the X-ray computer sends its answer: "none", "far", "wrong", or "" when nothing is.
static func gateway_fault(state: Dictionary) -> String:
	var gateway: String = str(state["devices"][XRAY_PC]["gateway"])
	if gateway == "":
		return "none"
	var port: Dictionary = state["devices"][XRAY_PC]["ports"]["eth0"]
	if not Ip.same_network(Ip.parse(gateway), Ip.parse(str(port["ip"])), Ip.parse(str(port["mask"]))):
		return "far"
	var way: Array[String] = followed(state, int(_care(state)["door"]["port"]))
	if way.is_empty() or (state["devices"][way[-1]]["nets"] as Array).any(func(net: Dictionary) -> bool: return str(net["ip"]) == gateway):
		return ""
	return "wrong"


# ---------------------------------------------------------------------------
# Where it happens

static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if GuideConsole.owns(step_id):
		return GuideConsole.targets(state, step_id)
	if GuideCareC3.owns(step_id):
		return GuideCareC3.targets(state, step_id)
	if GuideCareC2.owns(step_id):
		return GuideCareC2.targets(state, step_id)
	var at: String = _at(state)
	var home: bool = at in [NetworkSim.GARAGE, OutWork.OFFICE]
	match step_id:
		"care_phone":
			return {"kind": "thing", "thing": "phone"}
		"go_clinic_xray", "care_go":
			return {"kind": "map", "place": OutWork.CLINIC}
		"xray_rule":
			if not (_care(state)["said"] as Array).any(func(line: String) -> bool: return str(line).begins_with("stellan/")):
				return {"kind": "person", "who": "stellan"}
			var way: Array[String] = way_in(state)
			return {"kind": "device", "device": _stopped_at(state)} if not way.is_empty() else {"kind": "none"}
		"xray_try", "xray_port":
			return {"kind": "person", "who": "stellan"}
		"xray_no_way_back":
			return {"kind": "device", "device": XRAY_PC}
		"xray_served", "xray_drives", "copy_tell":
			return {"kind": "person", "who": "eva"}
		"xray_bill", "copy_bill", "alone_bill":
			return {"kind": "thing", "thing": "invoice"}
		"care_home":
			return {"kind": "map", "place": NetworkSim.GARAGE}
		"log_read":
			return {"kind": "thing", "thing": "log"}
		"log_micke_shut", "copy_mail", "alone_ask", "paper_missed":
			return {"kind": "pc", "device": "pc1", "window": "mail", "field": ""}
		"copy_look", "copy_first", "copy_back", "copy_make":
			return {"kind": "device", "device": "k_rec"}
		"copy_old", "copy_on", "copy_bag", "alone_show":
			return {"kind": "person", "who": "birgitta"}
		"copy_parts":
			return {"kind": "thing", "thing": "pricelist"} if home else {"kind": "map", "place": NetworkSim.GARAGE}
		"copy_machine":
			return {"kind": "pc", "device": "pc1" if at == NetworkSim.GARAGE else OutWork.OFFICE_PC, "window": "server", "field": ""} if home else {"kind": "map", "place": NetworkSim.GARAGE}
		"copy_door":
			if at == NetworkSim.GARAGE:
				return {"kind": "router5", "field": "rules"}
			return {"kind": "thing", "thing": "phone"} if GuideSites.can_dictate(state) else {"kind": "map", "place": NetworkSim.GARAGE}
		"copy_label":
			return {"kind": "thing", "thing": "cupboard"}
		"alone_make" when _is_boxed(state):
			return {"kind": "thing", "thing": "box"}
		"alone_make", "alone_too_little", "alone_street":
			return {"kind": "device", "device": XRAY_PC if step_id != "alone_street" else str((way_in(state) + ["k_router"])[0])}
		"alone_too_much":
			return {"kind": "device", "device": TREAT_PC}
		"papers":
			return {"kind": "thing", "thing": "hooks"} if at == OutWork.OFFICE else {"kind": "map", "place": OutWork.OFFICE}
		"paper_school":
			var asks: Array = _can_ask(state)
			return {"kind": "device", "device": "s_box" if asks.is_empty() else str(asks[0])}
		"paper_mill":
			return {"kind": "device", "device": "m_saw"}
		"paper_tomas":
			if _has_rung_tomas(state):
				return {"kind": "router5", "field": "rules"} if at == NetworkSim.GARAGE else {"kind": "map", "place": NetworkSim.GARAGE}
			return {"kind": "thing", "thing": "hooks"} if at == OutWork.OFFICE else {"kind": "map", "place": OutWork.OFFICE}
		"papers_left":
			var left: Array = for_today(state)
			if at == OutWork.OFFICE and left.has("care_tomas") and not _has_rung_tomas(state):
				return {"kind": "thing", "thing": "hooks"}
			# He is called from our office. After that all that is left of it is in the router in the garage.
			var for_tomas: String = NetworkSim.GARAGE if _has_rung_tomas(state) else OutWork.OFFICE
			return {"kind": "map", "place": SchoolDay.SITE if left.has("care_school") else MillWork.MILL if left.has("care_mill") else for_tomas}
		"log_do" when _micke_is_out(state).has("ips"):
			return {"kind": "router5", "field": "rules"}
		"log_do" when _micke_is_out(state).has("ask"):
			return {"kind": "thing", "thing": "phone"}
	# Everything else is waited for, and the calendar hangs where the evening ends.
	if IDLE.has(step_id):
		return {"kind": "thing", "thing": "calendar"} if home else {"kind": "map", "place": NetworkSim.GARAGE}
	return {"kind": "none"}


## The router that has something left to be told: the first one on the way that hands the question on to nobody.
static func _stopped_at(state: Dictionary) -> String:
	var way: Array[String] = followed(state, int(_care(state)["door"]["port"]))
	return way[-1] if not way.is_empty() else ""


# ---------------------------------------------------------------------------
# What is said

## The sets of words that hold now, the one that fits best first: "inner" stands for "inner_say", "inner_ask" and the rest.
static func variants(state: Dictionary, step_id: String) -> Array[String]:
	if GuideConsole.owns(step_id):
		return GuideConsole.variants(state, step_id)
	if GuideCareC3.owns(step_id):
		return GuideCareC3.variants(state, step_id)
	if GuideCareC2.owns(step_id):
		return GuideCareC2.variants(state, step_id)
	var care: Dictionary = _care(state)
	var out: Array[String] = []
	match step_id:
		"care_go":
			if int(state["firm"]["clock"]) < NOON:
				out.append("morning")
			if str(care["stage"]) == Care.ALONE and not _has_been_there(state, int(care["day"])) and not _has_something(state):
				out.append("bare")
		"care_wait":
			if not GuideSites._orders(state, OutWork.CLINIC, "ordered").is_empty():
				out.append("box")
			elif str(care["stage"]) == Care.ALONE and _is_boxed(state):
				out.append("here")
		"xray_rule":
			var way: Array[String] = way_in(state)
			var gone: Array[String] = followed(state, int(care["door"]["port"]))
			if gone.size() > 1 and _rule_for(state, gone[-1], int(care["door"]["port"])).is_empty():
				out.append("inner")
			elif way.size() > 1 and _rule_for(state, way[0], int(care["door"]["port"])).is_empty() and not _rule_for(state, way[1], int(care["door"]["port"])).is_empty():
				out.append("wrong")
			elif not gone.is_empty() and not _rule_for(state, gone[-1], int(care["door"]["port"])).is_empty():
				var led: Dictionary = _rule_for(state, gone[-1], int(care["door"]["port"]))
				out.append("astray" if str(led["to_ip"]) != xray_ip(state) else "source" if not str(led["from"]) in [FirewallRule.ANY, corvane_ip()] else "lost")
			# He has said where he comes from, so nobody is sent back to the telephone to ask for it.
			if (care["said"] as Array).has("stellan/address"):
				if out.has("source"):
					out.push_front("source_known")
				elif out.is_empty():
					if way.size() > 1:
						out.append("known_two")
					out.append("known")
			if way.size() > 1:
				out.append("two")
		"xray_try":
			if str(care["door"]["tried"]) == "waiting":
				out.append("again")
		"xray_no_way_back":
			var fault: String = gateway_fault(state)
			if fault in ["far", "wrong"]:
				out.append(fault)
			elif fault == "none" and (state["firm"]["seen"] as Dictionary).has(WHY_READ):
				out.append("read")
		"log_do":
			var is_out: Dictionary = _micke_is_out(state)
			if not is_out.is_empty():
				out.append("shut" if is_out.has("ips") else "unasked")
			if not bool(care["micke"]["stranger"]):
				out.append("other" if not _other_let_in(state).is_empty() else "quiet")
			elif (care["said"] as Array).has("micke/up") and (care["said"] as Array).has("micke/from"):
				out.append("called")
		"copy_make":
			if str(care["agreed"]) != "":
				out.append("told")
		"copy_tell":
			if str(care["agreed"]) != "":
				out.append("other")
		"copy_machine":
			var kind: String = _wanted(state)
			if _free_disk(state) < int(Care.value("copies")[kind]["disk"]):
				if _free_disk(state) < int(Care.value("copies")["copy_one"]["disk"]):
					out.append("full_one")
				out.append("full")
			if not (state["firm"]["customers"] as Dictionary).has(Customers.TOMAS):
				out.append("first")
		"copy_door":
			if _is_taken(state):
				out.append("taken")
			if GuideSites.can_dictate(state):
				out.append("phone")
			if made_copy(state).is_empty():
				out.append("before")
		"copy_first", "copy_back":
			if not bool(_way(state, str(made_copy(state).get("kind", ""))).get("ok", true)):
				out.append("stopped")
		"alone_parts":
			if WallSheets.wall_place(state["firm"]) != WallSheets.OURS:
				out.append("office")
		"alone_make":
			# Once she has put her things down there is nobody left to tell.
			var paused: bool = bool(state["firm"]["clinic"]["pause"])
			if _is_boxed(state):
				if paused:
					out.append("box_paused")
				out.append("box")
			elif paused:
				out.append("paused")
		"alone_too_much":
			if _asks_another_address(state):
				out.append("address")
		"alone_too_little":
			var first: Dictionary = _who_gets_in(state)
			if first.is_empty():
				# The last way in was closed a moment ago, and the page is still open on this step.
				out.append("shut")
			elif str(first["from"]) == GUEST_PC:
				# Nobody can sit down at that one, so he says what the others are told by Why.
				out.append("wireless" if str(first["way"]) != "router" and str(first["through"]) == OutWork.AIR else "guest")
			elif str(first["code"]) == "SAME_CABLES_AS_GUEST":
				out.append("cable")
			elif not bool(first["answers"]):
				out.append("silent")
			elif str(first["from"]) == TREAT_PC:
				out.append("treat")
		"papers":
			if open_papers(state).size() == 2:
				out.append("two")
			elif open_papers(state).size() == 1:
				out.append("one")
			if str(state["firm"]["staff"]["hired"]) != "":
				out.append("send")
		"papers_left":
			if (state["firm"]["errands"]["papers"] as Array).all(func(one: Dictionary) -> bool: return not str(one["id"]).begins_with("care_") or str(one["state"]) == Errands.OPEN):
				out.append("begin")
			if open_papers(state) == ["care_tomas"]:
				out.append("rang" if _has_rung_tomas(state) else "call")
			# There one leaves by the car, and nothing is called the way out.
			if _at(state) == MillWork.MILL:
				out.push_front("mill" if out.is_empty() else "mill_" + out[-1])
				out.append("mill")
		"papers_done":
			if _at(state) == NetworkSim.GARAGE:
				out.append("home")
		"paper_school":
			if bool(state["firm"]["school"]["mended"]):
				out.append("again")
			else:
				if not _can_ask(state).is_empty():
					if _can_ask(state).size() > FRONT_ROW:
						out.append("renew_any")
					out.append("renew")
				if _off_at_school(state) > FRONT_ROW:
					out.append("more")
				if str(_care(state)["school"]["how"]) == "typed":
					out.append("typed")
		"paper_mill":
			var saw: Dictionary = state["devices"]["m_saw"]
			if int(saw.get("patch", 0)) > 0 and bool(saw.get("restart", false)):
				out.append("restart")
			elif not _is_saw_online(state):
				out.append("online")
		"paper_tomas":
			if _has_rung_tomas(state):
				out.append("rang")
	return out


## More than one job at the clinic waits to be paid for. All of them are named, so that nobody posts one and thinks that was it.
static func _texts_of_bills(state: Dictionary) -> Dictionary:
	var words: Dictionary = file()["bills"]
	var due: Array = _care(state)["due"]
	var each: Array = due.map(func(one: Dictionary) -> String: return str(words["one"]).format({"amount": SchoolWork.kr(int(one["amount"])), "what": str(words.get(str(one["kind"]), one["kind"]))}))
	var filled: Dictionary = {"bills": _join(each), "bill_count": str((words["counts"] as Array)[mini(due.size(), 4)])}
	var out: Dictionary = {}
	for key: String in PARTS:
		out[key] = fill(str(words.get(key, "")), filled)
	out["hints"] = [out["ask"]]
	out["note"] = ""
	return out


## Everything that is said and shown for a step, filled in: "say", "ask", "task", "where", "hints" (what he says when he is asked
## again and again, never empty) and "note" for the yellow note, "" when nothing has to be typed.
static func texts(state: Dictionary, step_id: String) -> Dictionary:
	var out: Dictionary = _texts(state, step_id)
	for key: String in PARTS:
		out[key] = by_the_door_here(state, str(out[key]))
	out["hints"] = (out["hints"] as Array).map(func(one: String) -> String: return by_the_door_here(state, one))
	return out


## The way out is called what its tag says: the garage door at home, the car at the sawmill, and the way out in the other places. A line can be
## written for any of them.
static func by_the_door_here(state: Dictionary, line: String) -> String:
	var doors: Dictionary = OutWork.read_file(DOORS)[{NetworkSim.GARAGE: "doors_garage", MillWork.MILL: "doors_mill"}.get(_at(state), "doors")]
	for door: String in doors:
		line = line.replace(door, str(doors[door]))
	return line


static func _texts(state: Dictionary, step_id: String) -> Dictionary:
	if GuideConsole.owns(step_id):
		return GuideConsole.texts(state, step_id)
	if BILLS.has(step_id) and (_care(state)["due"] as Array).size() > 1:
		return _texts_of_bills(state)
	if GuideCareC3.owns(step_id):
		return GuideCareC3.texts(state, step_id)
	if GuideCareC2.owns(step_id):
		return GuideCareC2.texts(state, step_id)
	var words: Dictionary = file()["steps"][step_id]
	var set_of: Array[String] = variants(state, step_id)
	var filled: Dictionary = values(state, step_id)
	var out: Dictionary = {}
	for key: String in PARTS:
		out[key] = fill(str(_pick(words, set_of, key)), filled)
	var hints: Array = []
	for one: String in set_of:
		if hints.is_empty() and words.has(one + "_hints"):
			hints = (words[one + "_hints"] as Array).duplicate()
	if step_id == "log_read":
		hints = [words["ask"], words[_next_ring(state) + "_ask"]]
	var own_ask: bool = set_of.any(func(one: String) -> bool: return words.has(one + "_ask"))
	if hints.is_empty() and words.has("hints") and not own_ask:
		hints = (words["hints"] as Array).duplicate()
		if set_of.has("two") and words.has("two_hint"):
			hints[-1] = words["two_hint"]
		if step_id == "xray_no_way_back" and str(state["devices"][TREAT_PC]["gateway"]) == "":
			hints.remove_at(1)
	var plain: Dictionary = file()["steps"]["alone_make"]
	if step_id == "alone_make":
		hints = _way_to_shut_in(state).map(func(key: String) -> String: return str(plain[key]))
	elif step_id == "alone_too_much" and not own_ask:
		hints = [words["ask"]] + _rest_of_the_way(state).map(func(key: String) -> String: return str(plain[key]))
	out["hints"] = hints.map(func(one: String) -> String: return fill(one, filled)) if not hints.is_empty() else [out["ask"]]
	var note: String = _note_of(set_of, step_id)
	if note == "xray_rule" and _has_two_routers(state):
		note = "xray_rule_last"
	out["note"] = fill(str((file()["notes"] as Dictionary).get(note, "")), filled)
	return out


## What the note says while something else at the clinic goes first. Whoever stands in the middle of the rule for Stellan still has it to type in.
static func note_under(state: Dictionary, own: String) -> String:
	if own != "clinic_broken" or not is_on(state) or step(state) != "xray_rule":
		return ""
	return str(texts(state, "xray_rule")["note"])


static func _note_of(set_of: Array[String], step_id: String) -> String:
	if step_id == "paper_school" and (set_of.has("again") or set_of.has("renew") or set_of.has("typed")):
		return ""
	if step_id == "xray_rule" and set_of.has("two"):
		return "xray_rule_two"
	if step_id == "xray_no_way_back":
		return "xray_no_way_back_read" if set_of.has("read") else ""
	return step_id + "_rang" if step_id == "paper_tomas" and set_of.has("rang") else step_id


static func _pick(words: Dictionary, set_of: Array[String], key: String) -> Variant:
	for one: String in set_of:
		if words.has(one + "_" + key):
			return words[one + "_" + key]
	return words.get(key, "")


## A name that begins a sentence gets a capital letter.
static func fill(text: String, filled: Dictionary) -> String:
	for key: String in NAMES:
		var value: String = str(filled.get(key, ""))
		var hole: String = "{" + key + "}"
		for before: String in [". ", "? ", "\n\n"]:
			text = text.replace(before + hole, before + value.left(1).to_upper() + value.substr(1))
		if text.begins_with(hole):
			text = value.left(1).to_upper() + value.substr(1) + text.substr(hole.length())
	return text.format(filled).strip_edges()


## What somebody who is somewhere else hears about a step that waits for them, or "" when it has no words of its own.
## With "_been" after the step it is for those who came from there today and have been told already.
static func waits(step_id: String) -> String:
	if GuideConsole.owns(step_id):
		return ""  # nobody waits for it
	var plain: String = step_id.trim_suffix("_been")
	if GuideCareC3.owns(plain):
		return GuideCareC3.waits(step_id)
	if GuideCareC2.owns(plain):
		return GuideCareC2.waits(step_id)
	return str((file()["waits"] as Dictionary).get(step_id, ""))


## The id of the reality note that belongs to a step, or "". Only those after the Monday have one here: the others open from their windows.
static func note_of(state: Dictionary, step_id: String) -> String:
	if GuideConsole.owns(step_id):
		return GuideConsole.note_of(step_id)
	return GuideCareC3.note_of(state, step_id) if GuideCareC3.owns(step_id) else ""


static func _name(id: String) -> String:
	return str((file()["names"] as Dictionary).get(id, ""))


static func values(state: Dictionary, step_id: String) -> Dictionary:
	var firm: Dictionary = state["firm"]
	var care: Dictionary = care_values(state)
	var out: Dictionary = (_care(state)["values"] as Dictionary).duplicate()
	out.merge(care, true)
	if step_id.begins_with("xray") or step_id == "alone_street":
		out.merge(_values_of_way(state), true)
	elif step_id.begins_with("log"):
		var line: Dictionary = _other_let_in(state)
		out.merge({"left": _left_to_find(state), "port": line.get("port", ""), "no": line.get("rule", ""), "shut_ip": _join(_micke_is_out(state).get("ips", []) as Array)}, true)
	elif step_id.begins_with("copy"):
		out.merge(_values_of_copy(state), true)
	elif step_id.begins_with("alone") or str(_care(state)["stage"]) == Care.ALONE:
		out.merge(_values_of_alone(state), true)
	elif step_id.begins_with("paper"):
		var his: Dictionary = Guide.machine_of(state, Customers.TOMAS)
		out["tomas_ip"] = str(his.get("ip", ""))
		out["tomas_home"] = str(((firm["customers"] as Dictionary).get(Customers.TOMAS, {}) as Dictionary).get("home", ""))
		out["who"] = _on_the_way(state)
		out["places"] = _join(open_papers(state).map(func(id: String) -> String: return _name(id)))
		if not sent_papers(state).is_empty():
			out["place"] = _name(str(sent_papers(state)[0]["id"]))
			out["go_date"] = str(GameDate.of(int(sent_papers(state)[0]["sent"]["day"]))["text"])
		out["off"] = _off_at_school(state) if step_id == "paper_school" else 0
		out["asks"] = _join(_can_ask(state).map(func(id: String) -> String: return str(id.trim_prefix("s_pc").to_int())), "or") if step_id == "paper_school" else ""
		var is_all: bool = int(out["off"]) == (firm["school"]["room"] as Array).size()
		out["off_say"] = _name("off_say_all" if is_all else "off_say").format({"n": out["off"]})
		out["off_where"] = _name("off_where_all" if is_all else "off_where").format({"n": out["off"]})
		out["how"] = _name("how" if not open_papers(state).has("care_tomas") else "how_rang" if _has_rung_tomas(state) else "how_ring")
		out["box"] = _name("s_r8") if str(state["devices"]["s_box"]["model"]) == "r8" else _name("s_box")
	return out


static func care_values(state: Dictionary) -> Dictionary:
	var firm: Dictionary = state["firm"]
	var due: Array = _care(state)["due"]
	return {"date": str(GameDate.of(_date(state))["text"]), "money": SchoolWork.kr(int(firm["money"])), "amount": SchoolWork.kr(int(due[0]["amount"])) if not due.is_empty() else "",
			"xray_ip": xray_ip(state), "wan": str(firm["office"].get("wan", "")), "clinic_ip": clinic_ip(state)}


## The evening the clinic is open again, or the day after something that is on its way there has come.
static func _date(state: Dictionary) -> int:
	return int(state["firm"]["clinic"]["next_open"])


static func _called(state: Dictionary, id: String) -> String:
	return GuideSites.called(id, state)


static func _join(list: Array, last: String = "and") -> String:
	return "" if list.is_empty() else str(list[0]) if list.size() == 1 else ", ".join(PackedStringArray(list.slice(0, -1))) + " %s " % last + str(list[-1])


## There is more than one router at the clinic, also while a cable between them is out and only one is left on the way in.
static func _has_two_routers(state: Dictionary) -> bool:
	return Array(ROUTERS).filter(func(id: String) -> bool: return bool(((state["devices"] as Dictionary).get(id, {}) as Dictionary).get("present", false))).size() > 1


## The router on the X-ray computer's own network, whether or not anything gets to it from outside now. "" when there is none.
static func _facing_xray(state: Dictionary) -> String:
	var way: Array[String] = way_in(state)
	if way.size() > 1:
		return way[1]
	var gateway: String = str(state["devices"][TREAT_PC]["gateway"])
	var port: Dictionary = state["devices"][XRAY_PC]["ports"]["eth0"]
	var near: Array[String] = []
	for id: String in ROUTERS:
		var box: Dictionary = (state["devices"] as Dictionary).get(id, {})
		if not bool(box.get("present", false)):
			continue
		if gateway != "" and (box["nets"] as Array).any(func(net: Dictionary) -> bool: return str(net["ip"]) == gateway):
			return id
		if (box["nets"] as Array).any(func(net: Dictionary) -> bool: return Ip.same_network(Ip.parse(str(net["ip"])), Ip.parse(str(port["ip"])), Ip.parse(str(port["mask"])))):
			# Without its cable the treatment room has lost its gateway too. A box that only spreads wireless has nothing on its internet side.
			if str(box["wan"]["ip"]) != "":
				near.push_front(id)
			else:
				near.append(id)
	return near[0] if not near.is_empty() else way[0] if not way.is_empty() else ""


static func _values_of_way(state: Dictionary) -> Dictionary:
	var way: Array[String] = way_in(state)
	var last: Array[String] = followed(state, int(_care(state)["door"]["port"]))
	# "router" can be the second one, when it is that one the words are about. "outer" is always the one by the fibre box.
	var outer: String = _called(state, way[0]) if not way.is_empty() else ""
	var out: Dictionary = {"router": outer, "outer": outer, "stellan": corvane_ip() if (_care(state)["said"] as Array).has("stellan/address") else _name("ask_stellan"), "inner": "", "inner_ip": "", "last_router": "", "opened": _care(state)["door"]["other_port"]}
	if way.size() > 1:
		out.merge({"inner": _called(state, way[1]), "has_rule": _called(state, way[1]), "inner_ip": state["devices"][way[1]]["wan"]["ip"]}, true)
	if _facing_xray(state) != "":
		out["last_router"] = _called(state, _facing_xray(state))
	var gateway: String = str(state["devices"][XRAY_PC]["gateway"])
	if gateway == "" and not last.is_empty():
		gateway = _inside_address(state, last[-1])
		out["gateway_box"] = _called(state, last[-1])
	out["gateway"] = gateway
	var led: Dictionary = _rule_for(state, last[-1], int(_care(state)["door"]["port"])) if not last.is_empty() else {}
	out.merge({"astray": str(led.get("to_ip", "")), "source": str(led.get("from", "")), "asked": int(_care(state)["door"]["port"])})
	if variants(state, "xray_rule").has("astray") or variants(state, "xray_rule").has("source"):
		out["router"] = _called(state, last[-1])
	if not (_care(state)["street"] as Array).is_empty():
		out["router"] = _called(state, last[0]) if not last.is_empty() else out["router"]
	return out


## The router's address in the network the X-ray computer is in.
static func _inside_address(state: Dictionary, router: String) -> String:
	var port: Dictionary = state["devices"][XRAY_PC]["ports"]["eth0"]
	for net: Dictionary in state["devices"][router]["nets"]:
		if Ip.same_network(Ip.parse(str(net["ip"])), Ip.parse(str(port["ip"])), Ip.parse(str(port["mask"]))):
			return str(net["ip"])
	return str(state["devices"][router]["nets"][0]["ip"])


## One thing at a time, and the same one that he helps with.
static func _left_to_find(state: Dictionary) -> String:
	return str(file()["steps"]["log_read"][_first_left(state) + "_find"])


## The one nobody knows is what the paper was printed for. Those we know come after.
static func _first_left(state: Dictionary) -> String:
	var log: Dictionary = _care(state)["log"]
	for id: String in ["stranger", "got", "tries", "known"]:
		if (log["to_find"] as Array).has(id) and not (log["found"] as Array).has(id):
			return id
	return "known"


## What has not been found yet, the first of it, and in which words he helps with that.
static func _next_ring(state: Dictionary) -> String:
	var id: String = _first_left(state)
	var was_let_in: bool = (_care(state)["log"]["lines"] as Array).any(func(one: Dictionary) -> bool: return str(one["who"]) in ["stranger", "got"] and str(one["result"]) == "let_in")
	return "got_let" if id == "got" and was_let_in else id


## The first line where the one nobody knows was let in on something else than a page for everybody, and where a rule still
## lets anybody in on that port. "rule" is that rule's number as the list is now.
static func _other_let_in(state: Dictionary) -> Dictionary:
	var rules: Array = state["devices"][Guide.NEW_ROUTER]["rules"]
	for one: Dictionary in _care(state)["log"]["lines"]:
		if not str(one["who"]) in ["stranger", "got"] or str(one["result"]) != "let_in" or int(one["port"]) == Guide.WEB:
			continue
		for index: int in rules.size():
			var rule: Dictionary = rules[index]
			if str(rule["action"]) == FirewallRule.ALLOW and str(rule["from"]) == FirewallRule.ANY and int(rule["port"]) in [0, int(one["port"])]:
				return one.merged({"rule": index + 1}, true)
	return {}


# The copies

static func _wanted(state: Dictionary) -> String:
	var agreed: String = str(_care(state)["agreed"])
	return agreed if agreed != "" else str(made_copy(state).get("kind", "copy_one"))


static func _free_disk(state: Dictionary) -> int:
	var best: int = int(state["devices"][NetworkSim.SERVER]["disk"]["free"])
	if state["devices"].has(Hosting.SECOND):
		best = maxi(best, int(state["devices"][Hosting.SECOND]["disk"]["free"]))
	return best


## The port the clinic would ask for outside leads to somebody else's machine already.
static func _is_taken(state: Dictionary) -> bool:
	return not _taken_by(state).is_empty()


static func _taken_by(state: Dictionary) -> Dictionary:
	for one: Dictionary in state["devices"][Guide.NEW_ROUTER]["rules"]:
		if str(one["action"]) == FirewallRule.ALLOW and int(one["port"]) == int(Care.value("copy")["port"]) and int(one["outside"]) == 1 and str(one["from"]) in [FirewallRule.ANY, clinic_ip(state)]:
			return one
	return {}


static func _free_port(state: Dictionary) -> int:
	var port: int = 2200 + int(Care.value("copy")["port"])
	while (state["devices"][Guide.NEW_ROUTER]["rules"] as Array).any(func(one: Dictionary) -> bool: return int(one["port"]) == port):
		port += 1
	return port


static func _values_of_copy(state: Dictionary) -> Dictionary:
	var kind: String = _wanted(state)
	var made: Dictionary = made_copy(state)
	var machine: Dictionary = Guide.machine_of(state, str(Care.value("copy")["customer"]))
	var item: String = str((Care.value("copies")[kind] as Dictionary).get("item", ""))
	var out: Dictionary = {"thing": _name(item if item != "" and Guide.step(state) in ["copy_parts", "copy_wait"] else kind), "disk": str(int(Care.value("copies")[kind]["disk"])) if _is_on_server(kind) else "", "free": maxi(0, _free_disk(state)),
			"at": Care.value("copies")[kind]["at"], "machine": str(machine.get("ip", "")), "port": _free_port(state) if _is_taken(state) else int(Care.value("copy")["port"]), "free_port": _free_port(state),
			"firm": str(state["firm"].get("name", "")), "phone": str(_care(state)["phone"]), "copy_place": _name({"k_treat": "to_treat", "disk1": "to_disk", "disk2": "to_disk", "viktor": "to_disk"}.get(str(made.get("to", "")), "to_machine"))}
	out["thing_start"] = str(out["thing"]).left(1).to_upper() + str(out["thing"]).substr(1)
	out["made"] = _name(str(made.get("kind", ""))) if not made.is_empty() else ""
	var taken: Dictionary = _taken_by(state)
	for other: Dictionary in Guide.all_machines(state):
		if not taken.is_empty() and str(other["ip"]) == str(taken["to_ip"]):
			out["other"] = str(((state["firm"]["customers"] as Dictionary).get(str(other["customer"]), {}) as Dictionary).get("called", other["name"])) + "'s machine"
	out.get_or_add("other", "another machine")
	return out


# The computer that is shut in

## The program in the treatment room asks somewhere the X-ray computer, or an opening to it, no longer is.
static func _asks_another_address(state: Dictionary) -> bool:
	var asked: String = str(_care(state)["pictures"])
	return asked != "" and pictures_address(state) != "" and asked != pictures_address(state)


## The address that would give the treatment room its pictures now: the X-ray computer's own, or the outside of a router with an opening
## for them. "" when nothing leads there yet.
static func pictures_address(state: Dictionary) -> String:
	var own: String = xray_ip(state)
	for id: String in ROUTERS:
		var box: Dictionary = (state["devices"] as Dictionary).get(id, {})
		if bool(box.get("present", false)) and str(box["wan"]["ip"]) != "" and not bool(box["wan_linked"]) and str(_rule_for(state, id, int(Care.value("pictures")["port"])).get("to_ip", "")) == own:
			return str(box["wan"]["ip"])
	var inside: bool = Array(ROUTERS).any(func(id: String) -> bool: return bool((state["devices"].get(id, {}) as Dictionary).get("present", false)) \
			and (state["devices"][id]["nets"] as Array).any(func(net: Dictionary) -> bool: return str(net["ip"]) == str(state["devices"][XRAY_PC]["gateway"])))
	return own if inside and str(state["devices"][XRAY_PC]["ports"]["eth0"]["peer"]) != "" else ""


## Whoever gets in with an answer goes first, and among them somebody else than the treatment room.
static func _who_gets_in(state: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for one: Dictionary in _care(state)["gets_at"]:
		if best.is_empty() or (bool(one["answers"]) and not bool(best["answers"])) or (bool(one["answers"]) == bool(best["answers"]) and str(best["from"]) == TREAT_PC and str(one["from"]) != TREAT_PC):
			best = one
	return best


static func _values_of_alone(state: Dictionary) -> Dictionary:
	var care: Dictionary = _care(state)
	var first: Dictionary = _who_gets_in(state)
	var ports: Array = []
	for one: Dictionary in care["gets_at"]:
		if not first.is_empty() and str(one["from"]) == str(first["from"]):
			var port: int = int(one["port"])
			var said: String = _name("ping") if port == 0 else _name({445: "shared", 5900: "screen", 104: "pictures_port"}.get(port, "")) if port in [445, 5900, 104] else "TCP %d" % port
			if not ports.has(said):
				ports.append(said)
	var from: String = str(OutWork.things_text([str(first.get("from", "k_rec"))])) if str(first.get("from", "")) != "k_guest" else _name("k_guest")
	var has_r8: bool = GuideSites._is_put_in(state, "r8") or GuideSites._orders(state, OutWork.CLINIC, "arrived").any(func(one: Dictionary) -> bool: return str(one["item"]) == "r8")
	var words: Dictionary = file()["steps"]["alone_parts"]
	var routers: int = Array(ROUTERS).filter(func(id: String) -> bool: return bool((state["devices"].get(id, {}) as Dictionary).get("present", false))).size()
	var price: int = _price("r5w")
	var in_stock: bool = _has_spare_r5(state)
	var out: Dictionary = {"from": from, "from_start": from.left(1).to_upper() + from.substr(1), "ports": _join(ports), "why": str(first.get("text", "")), "through": _called(state, str(first.get("through", ""))) if state["devices"].has(str(first.get("through", ""))) else "", "old_ip": str(care["pictures"]), "new_ip": pictures_address(state),
			"r5_price": SchoolWork.kr(price), "things": OutWork.things_text(GuideSites._broken(state["firm"]["clinic"]))}
	out["has"] = str(words["has_r8"]) if has_r8 else str(words["has_r5"]) if in_stock else str(words["has_none"]) if routers == 1 else ""
	if not has_r8 and not in_stock and int(state["firm"]["money"]) < price:
		out["has"] = (str(out["has"]) + " " + str(words["money_say"]).format({"money": SchoolWork.kr(int(state["firm"]["money"])), "r5_price": SchoolWork.kr(price)})).strip_edges()
	out["router"] = _called(state, "k_router" if GuideSites._is_put_in(state, "r8") else "k_r8")
	out["front"] = "the R8" if _wall_box(state) == "k_r8" else "the R5"
	return out


## How the X-ray computer is shut in with what there is at the clinic, one thing at a time and in the order it is done: what is on the floor or has to be
## ordered, the cables, the addresses, what may get through, and then the test. The last three are always those. The keys of the words, in "alone_make".
static func _way_to_shut_in(state: Dictionary) -> Array:
	var boxes: Array = GuideSites._orders(state, OutWork.CLINIC, "arrived").map(func(one: Dictionary) -> String: return str(one["item"]))
	var has_net: bool = GuideSites._is_put_in(state, "r8") or boxes.has("r8")
	# There is only room for one R5. When that one is at the fibre box, another on the floor is of no use.
	var is_taken: bool = _is_at_fibre(state, "k_r5")
	var has_wall: bool = _wall_box(state) != "" or (not is_taken and (boxes.has("r5w") or boxes.has("r5_attic")))
	var keys: Array = []
	if is_taken and not has_net and not has_wall:
		return ["plain_taken", _net_key(state), "plain_net_address", "plain_net_open", "plain_test"]
	if _is_boxed(state):
		keys.append("plain_box_r8" if boxes.has("r8") and not has_wall else "plain_box")
	if has_net and not has_wall:
		return keys + [_net_key(state), "plain_net_address", "plain_net_open", "plain_test"]
	if not has_wall:
		keys.append("plain_none")
	return keys + ["plain_front", "plain_front_address", "plain_front_open", "plain_front_test"]


static func _net_key(state: Dictionary) -> String:
	return "plain_net_vlan" if GuideSites._is_put_in(state, "s24v") else "plain_net"


static func _is_at_fibre(state: Dictionary, id: String) -> bool:
	var box: Dictionary = (state["devices"] as Dictionary).get(id, {})
	return bool(box.get("present", false)) and bool(box["wan_linked"])


## What is left of it when the pictures are gone in the middle of the work. Without a router that can do it, getting one is all there is to say. One that is
## still in its box is unpacked and has its cables put in first. After that it is the address and the opening.
static func _rest_of_the_way(state: Dictionary) -> Array:
	var keys: Array = _way_to_shut_in(state)
	for missing: String in ["plain_none", "plain_taken"]:
		if keys.has(missing):
			return [missing]
	return keys.slice(0, -1) if _is_boxed(state) else keys.slice(-3, -1)


## The router that can stand in front of the X-ray computer, or does so already: one on the shelf besides the clinic's own. "" when there is none. With
## several networks in the clinic's router, one that has another job there is left alone.
static func _wall_box(state: Dictionary) -> String:
	for id: String in ["k_r8", "k_r5"]:
		var box: Dictionary = (state["devices"] as Dictionary).get(id, {})
		if not bool(box.get("present", false)) or bool(box["wan_linked"]):
			continue
		var is_free: bool = (box["ports"] as Dictionary).values().all(func(port: Dictionary) -> bool: return str(port.get("peer", "")) == "")
		var own: Dictionary = state["devices"][XRAY_PC]["ports"]["eth0"]
		var is_its: bool = (box["nets"] as Array).any(func(net: Dictionary) -> bool: return Ip.same_network(Ip.parse(str(net["ip"])), Ip.parse(str(own["ip"])), Ip.parse(str(net["mask"]))))
		if is_free or is_its or not GuideSites._is_put_in(state, "r8"):
			return id
	return ""


static func _price(item: String) -> int:
	for one: Dictionary in OutWork.read_file("res://data/shop.json")["items"]:
		if str(one["id"]) == item:
			return int(one["price"])
	return 0


## Something that has come for this job, or a router in the cupboard that can have several networks.
static func _has_something(state: Dictionary) -> bool:
	return GuideSites._is_put_in(state, "r8") or (state["firm"]["orders"] as Array).any(func(one: Dictionary) -> bool:
		return str(one.get("site", "")) == OutWork.CLINIC and str(one["state"]) in ["ordered", "arrived"])


## The router that made way for a new one in the garage: it lies in the attic still, or has come along to the clinic.
static func _has_spare_r5(state: Dictionary) -> bool:
	var brought: Array = (state["firm"]["orders"] as Array).filter(func(one: Dictionary) -> bool: return str(one["item"]) == "r5_attic")
	if brought.is_empty():
		return str(state["devices"][Guide.NEW_ROUTER]["model"]) != "r5"
	return brought.any(func(one: Dictionary) -> bool: return str(one["state"]) == "arrived" and str(one.get("site", "")) == OutWork.CLINIC)


static func _is_saw_online(state: Dictionary) -> bool:
	return str(state["devices"]["m_saw"]["gateway"]) != ""
