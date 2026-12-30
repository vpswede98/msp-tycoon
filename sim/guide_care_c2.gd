class_name GuideCareC2
extends RefCounted
## What the friend wants next from the evening after the three papers to the Monday after the night. GuideCare asks here first. Like GuideCare it
## reads the state, names one step and changes nothing. step() is "" when nothing of this is going on.
## The words are in data/care_steps_c2.json, in the same shape as those of GuideCare.

const PATH := "res://data/care_steps_c2.json"
## The night at the clinic has its own names where the power cut already has the word: "guest_".
const STEPS: PackedStringArray = ["fix_go", "fix_one", "fix_journal", "fix_two", "fix_copy", "rest_list", "rest_paper", "rest_plan",
		"rest_here", "rest_sent", "rest_missed", "night_phone", "night_go", "guest_wall", "night_which", "night_screen",
		"night_hold", "night_others", "night_again", "night_clean", "night_connect", "night_records", "guest_look", "guest_home",
		"night_churchyard", "monday", "monday_bill"]
## Where the player can only wait.
const IDLE: PackedStringArray = ["rest_sent"]
## The steps of the night that nobody says anything about. The card says only what is wanted: first what it is, and then that it is to be stopped.
const SILENT: PackedStringArray = ["guest_wall", "night_which", "night_screen", "night_hold", "night_others"]
## What NoteSeenCommand is given when the player has seen it.
const SEEN: PackedStringArray = ["guest_wall", "night_screen", "night_held", "guest_look", FIX_WHY, NIGHT_WHY]
## Why has been pressed in the treatment room, and said that the reception PC's own firewall stops the records: on the evening of the first two
## updates, and in the night. What was read in October is not what is read then.
const FIX_WHY := "fix_why_read"
const NIGHT_WHY := "night_why_read"
## The list on the wall in our office has been read: this and the day, as list_key() gives it.
const LIST_READ := "update_list_"

const REC := "k_rec"
## So many computers in one room are done one after another. With more than that there is a better way.
const A_FEW := 4
const TREAT := "k_treat"
const SCHOOL_HOURS := "12:00"     ## of the hours an update can be planned for
const XRAY := "k_xray"
## The two that are updated by hand first, and the two that we can put right after the night.
const PAIR: PackedStringArray = ["k_rec", "k_treat"]
const SAFE := 2
## When the treatment room can't have its records: what the program asks for on Birgitta's computer.
const RECORDS_PORT := 8400
## The way to copy that goes from her computer to the one in the treatment room.
const COPY := "copy_treat"
## The socket on each box at the clinic that leads on towards the line out.
const INWARDS: Dictionary = {"k_desk": "k_desk/1", "k_switch": "k_switch/1", "k_router": "k_router/wan", "k_air": "k_air/wan"}
const LINE := "k_fibre"
## Whose cable to look for when one of these does not work.
const CABLES_OF: Dictionary = {"rec_out": ["k_rec/eth0"], "journal": ["k_treat/eth0", "k_rec/eth0"], "card_out": ["k_card/eth0"], "guest_out": ["k_air/wan"], "pictures": ["k_xray/eth0", "k_treat/eth0"]}


static func file() -> Dictionary:
	return OutWork.read_file(PATH)["c2"]


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id)


static func is_idle(step_id: String) -> bool:
	return IDLE.has(step_id)


static func list_key(day: int) -> String:
	return LIST_READ + str(day)


# ---------------------------------------------------------------------------
# What is so

static func _care(state: Dictionary) -> Dictionary:
	return state["firm"]["care"]


static func _night(state: Dictionary) -> Dictionary:
	return _care(state).get("night", {})


static func _at(state: Dictionary) -> String:
	return str(state["place"]["at"])


static func _is_at_ours(state: Dictionary) -> bool:
	return _at(state) in [NetworkSim.GARAGE, OutWork.OFFICE]


static func _has_seen(state: Dictionary, key: String) -> bool:
	return (state["firm"]["seen"] as Dictionary).has(key)


static func _pc(state: Dictionary, id: String) -> Dictionary:
	return (state["devices"] as Dictionary).get(id, {})


## True while the night goes on. Then nothing else at the clinic is told about.
static func is_in_the_night(state: Dictionary) -> bool:
	return GuideCare.is_on(state) and str(_night(state).get("state", "")) != ""


## What pressing Why about the records is noted as now.
static func why_key(state: Dictionary) -> String:
	return NIGHT_WHY if is_in_the_night(state) else FIX_WHY


## What Why has to say to be noted: this computer asked, and it was stopped inside the other one.
static func tells_why(state: Dictionary, asked_by: String, code: String) -> bool:
	return asked_by == TREAT and code == "BLOCKED_BY_THE_COMPUTER" and is_journal_shut(state)


static func _has_read_why(state: Dictionary) -> bool:
	return _has_seen(state, why_key(state))


## The update waits for its restart on this one.
static func _waits(state: Dictionary, id: String) -> bool:
	return int(_pc(state, id).get("patch", 0)) >= SAFE and bool(_pc(state, id).get("restart", false))


static func _is_updated(state: Dictionary, id: String) -> bool:
	return int(_pc(state, id).get("patch", 0)) >= SAFE and not bool(_pc(state, id).get("restart", false))


## Those of these that do not have the update, or have not been restarted with it.
static func _left_of(state: Dictionary, ids: Array) -> Array:
	return ids.filter(func(id: String) -> bool: return _pc(state, id).has("patch") and bool(_pc(state, id).get("present", true)) and not _is_updated(state, id))


## What is on the list about the update: [{"device", "state", "by", "day"}].
static func _rows(state: Dictionary) -> Array:
	return _care(state).get("updates", [])


static func _left_at(state: Dictionary, site: String) -> Array:
	var ids: Array = _rows(state).map(func(one: Dictionary) -> String: return str(one["device"]))
	if ids.is_empty():
		ids = (state["devices"] as Dictionary).keys().filter(func(id: String) -> bool: return id != SchoolDay.COPIER)
	return _left_of(state, ids.filter(func(id: String) -> bool: return id != UpdatePlan.HIS and str(_pc(state, id).get("site", "")) == site))


## Those that were to update by themselves and did not. The list says why.
static func missed(state: Dictionary) -> Array:
	return _left_of(state, _rows(state).filter(func(one: Dictionary) -> bool: return str(one["state"]) in ["off", "no_way_out", "waits_restart"]).map(func(one: Dictionary) -> String: return str(one["device"])))


## The last day the list has been read, or -1.
static func _read_on(state: Dictionary) -> int:
	var last: int = -1
	for key: String in state["firm"]["seen"] as Dictionary:
		if key.begins_with(LIST_READ):
			last = maxi(last, key.trim_prefix(LIST_READ).to_int())
	return last


## Something new stands on the list since it was read.
static func _has_new_misses(state: Dictionary) -> bool:
	var ids: Array = missed(state)
	return _rows(state).any(func(one: Dictionary) -> bool: return ids.has(str(one["device"])) and int(one.get("day", -1)) > _read_on(state))


## Who can be sent with a paper: {"who", "kind", "called"}, or {}. "day" is the first day they can go when that is not tomorrow, with "why".
static func _goer(state: Dictionary) -> Dictionary:
	return _care(state).get("goer", {})


static func _is_busy(state: Dictionary) -> bool:
	return str(_goer(state).get("why", "")) != "" and int(_goer(state).get("day", -1)) >= 0


## Nothing is left to decide: wherever somebody is still without the update, one of ours is on the way or it comes some night.
static func _is_out(state: Dictionary) -> bool:
	return _undecided(state).is_empty() and (not (_care(state).get("plan", {}) as Dictionary).is_empty() or not GuideCare.sent_papers(state).is_empty())


## The places on the list where somebody is without the update, nobody of ours is on the way and no night is planned. The papers for them keep the
## days from passing (Errands.keeps_us), so the card may not tell anybody to wait.
static func _undecided(state: Dictionary) -> Array:
	var gone_to: Array = GuideCare.sent_papers(state).map(func(one: Dictionary) -> String: return str((Care.c2("papers") as Dictionary).get(one["id"], {}).get("place", "")))
	return [SchoolDay.SITE, MillWork.MILL].filter(func(place: String) -> bool: return not _left_at(state, place).is_empty() and not gone_to.has(place) and not _is_planned(state, place))


## Those of them where some computers have it already: somebody has been there and did not get to all of them.
static func _half_done(state: Dictionary) -> Array:
	return _undecided(state).filter(func(place: String) -> bool: return _rows(state).any(func(one: Dictionary) -> bool: return str(one["state"]) == "done" and str(_pc(state, str(one["device"])).get("site", "")) == place))


static func _is_planned(state: Dictionary, place: String) -> bool:
	return ((_care(state).get("plan", {}) as Dictionary).get("sites", []) as Array).has(place)


## They get it while the school is open, and then they are on without anybody having to be asked.
static func _is_by_day(state: Dictionary) -> bool:
	return _at(state) == SchoolDay.SITE and str((_care(state).get("plan", {}) as Dictionary).get("at", "")) == SCHOOL_HOURS


## Agneta leaves the school's computers on tonight, because she was asked.
static func _is_left_on(state: Dictionary) -> bool:
	return _at(state) == SchoolDay.SITE and (_care(state)["said"] as Array).has("agneta/" + CareTalk.LEFT_ON + str(int(state["firm"]["day"])))


## More of them in the room than anybody does in an evening, one after another.
static func _is_a_roomful(state: Dictionary) -> bool:
	return _at(state) == SchoolDay.SITE and _left_at(state, SchoolDay.SITE).size() > A_FEW


## This computer's own firewall lets nobody in who comes from there on this port.
static func _shuts_out(state: Dictionary, id: String, from: String, port: int) -> bool:
	var guard: Dictionary = _pc(state, id).get("guard", {})
	if not bool(guard.get("on", false)):
		return false
	var own: Dictionary = _pc(state, id)["ports"]["eth0"]
	var source: String = str(_pc(state, from)["ports"]["eth0"]["ip"])
	for one: Dictionary in guard["open"]:
		if str(one["proto"]) != "tcp" or not int(one["port"]) in [0, port]:
			continue
		if str(one["from"]) in ["any", source] or (str(one["from"]) == "near" and Ip.same_network(Ip.parse(str(own["ip"])), Ip.parse(source), Ip.parse(str(own["mask"])))):
			return false
	return true


## The records do not open in the treatment room, and it is the update that did it. A cable that is out is told about as on any other day.
static func is_journal_shut(state: Dictionary) -> bool:
	return GuideSites._broken(state["firm"]["clinic"]).has("journal") and not _is_shut_off(state, REC) and not _is_shut_off(state, TREAT) and _shuts_out(state, REC, TREAT, RECORDS_PORT)


## The copy to the treatment room is stopped by that computer's own firewall.
static func is_copy_shut(state: Dictionary) -> bool:
	return str(GuideCare.made_copy(state).get("kind", "")) == COPY and _is_way_to_copy_shut(state)


static func _is_way_to_copy_shut(state: Dictionary) -> bool:
	var way: Dictionary = (_care(state)["copy_ways"] as Dictionary).get(COPY, {})
	return not bool(way.get("ok", true)) and str(way.get("code", "")) == "BLOCKED_BY_THE_COMPUTER"


## The newest copy that can be opened lies in the treatment room, and that computer's own firewall keeps Birgitta's out. No other place has one as new.
static func _is_best_copy_shut(state: Dictionary) -> bool:
	if not _is_way_to_copy_shut(state):
		return false
	var there: int = -1
	var other: int = -1
	for one: Dictionary in _night(state).get("nights", []) as Array:
		if not bool(one["good"]):
			continue
		if str(one["kind"]) == COPY:
			there = maxi(there, int(one["night"]))
		else:
			other = maxi(other, int(one["night"]))
	return there >= 0 and there > other


## The records have been put back from a copy that is older than it had to be: the newest one that can be opened, or {}. A night or two is
## the player's own choice. From the disk in the drawer two years are missing.
static func _newer_copy(state: Dictionary) -> Dictionary:
	var night: Dictionary = _night(state)
	if str(night.get("records", "")) != "back" or str(night.get("outcome", "")) != "old":
		return {}
	var out: Dictionary = {}
	for one: Dictionary in night.get("nights", []) as Array:
		if bool(one["good"]) and str(one["kind"]) != "old" and (out.is_empty() or int(one["night"]) > int(out["night"])):
			out = one
	return out


## The kind of the copy that runs tonight and has not run yet, while the computer it is made from still has it, or "".
static func _copy_to_come(state: Dictionary) -> String:
	if not _is_ill(state, REC) or str(_care(state).get("evenings", "")) != "night" or int(_night(state).get("copy_day", -1)) > int(state["firm"]["day"]):
		return ""
	for one: Dictionary in _care(state)["copies"]:
		if GuideCare._is_on_server(str(one["kind"])):
			return str(one["kind"])
	return ""


## It has to be fetched over the network. Whoever has it, or only waits for a restart, needs no cable.
static func _is_to_fetch(state: Dictionary, id: String) -> bool:
	return id != "" and not _is_ill(state, id) and int(_pc(state, id).get("patch", 0)) < SAFE


# ---------------------------------------------------------------------------
# The cable that is out

## This socket, or the same one on the box that has taken the place of the one that was there. "" when nothing here has it.
static func _socket_now(state: Dictionary, port_id: String) -> String:
	var facts: Dictionary = OutWork.read_file(NetworkSim.SITES_PATH)[OutWork.CLINIC]
	var boxes: Array = [port_id.get_slice("/", 0)]
	for model: String in facts["takes"]:
		if str(facts["takes"][model].get("instead_of", "")) == boxes[0]:
			boxes.append(str(facts["takes"][model]["device"]))
	for id: String in boxes:
		if bool(_pc(state, id).get("present", true)) and (_pc(state, id).get("ports", {}) as Dictionary).has(port_id.get_slice("/", 1)):
			return id + "/" + port_id.get_slice("/", 1)
	return ""


## The cables from this socket to the line out, as they were when we came to know the clinic: [[port, port]], from here and inwards.
static func _way_out(port_id: String) -> Array:
	var out: Array = []
	var at: String = port_id
	while at != "":
		var ends: Array = (OutWork.read_file(NetworkSim.SITES_PATH)[OutWork.CLINIC]["cables"] as Array).filter(func(one: Array) -> bool: return one.has(at))
		if ends.is_empty():
			break
		var other: String = str(ends[0][0] if str(ends[0][1]) == at else ends[0][1])
		out.append([at, other])
		if other.begins_with("k_panel/"):
			# A socket on a wall comes out in the cupboard, under the same number, and the other way round.
			at = "k_panel/" + ("c" if other.contains("/r") else "r") + other.right(1)
		else:
			at = str(INWARDS.get(other.get_slice("/", 0), ""))
	return out


## The first cable on that way with nothing in either end: {"from", "to"}, or {} when they all sit somewhere. What the player has wired in a way
## of his own is left alone.
static func _gap(state: Dictionary, port_id: String) -> Dictionary:
	for ends: Array in _way_out(port_id):
		var from: String = _socket_now(state, str(ends[0]))
		var to: String = _socket_now(state, str(ends[1]))
		if from != "" and to != "" and Guide._peer(state, from) == "" and Guide._peer(state, to) == "":
			return {"from": from, "to": to}
	return {}


## Where the plug goes: both ends of the cable that is out, or {} when none of them is.
static func _plug_in(state: Dictionary, port_id: String) -> Dictionary:
	var gap: Dictionary = _gap(state, port_id)
	return {"kind": "cable", "from": [gap["from"]], "to": [gap["to"]], "to_group": false, "pull": false} if not gap.is_empty() else {}


## The other end of what sits in this socket, through the wall when it is one of the sockets on it. "" when nothing does.
static func _far_end(state: Dictionary, port_id: String) -> String:
	var peer: String = Guide._peer(state, port_id)
	if not peer.begins_with("k_panel/"):
		return peer
	return Guide._peer(state, "k_panel/" + ("c" if peer.contains("/r") else "r") + peer.right(1))


## No cables lead from this one to the line out, whichever way the player has laid them.
static func _is_shut_off(state: Dictionary, id: String) -> bool:
	var known: Array[String] = [id]
	var at: int = 0
	while at < known.size():
		for port: String in _pc(state, known[at]).get("ports", {}):
			var far: String = _far_end(state, known[at] + "/" + port).get_slice("/", 0)
			if far == LINE:
				return false
			if far != "" and not known.has(far):
				known.append(far)
		at += 1
	return true


## All that is left at the school is the computer in the locked office, and Agneta is the one who gets to it.
static func _is_office_left(state: Dictionary) -> bool:
	return _at(state) == SchoolDay.SITE and _left_at(state, SchoolDay.SITE) == [CareTalk.SCHOOL_OFFICE]


# ---------------------------------------------------------------------------
# The step

static func step(state: Dictionary) -> String:
	if not GuideCare.is_on(state):
		return ""
	if is_in_the_night(state):
		return _in_the_night(state)
	var care: Dictionary = _care(state)
	var next: String = ""
	match str(care["stage"]):
		Care.FIX:
			next = _fix(state)
		Care.REST:
			next = _rest(state)
		Care.MONDAY:
			next = "monday" if _at(state) == OutWork.CLINIC and not GuideCare._is_done(state, Care.MONDAY) else ""
	if next != "" and not is_idle(next):
		return next
	if _at(state) == NetworkSim.GARAGE and not (care["due"] as Array).is_empty() and str(care["due"][0]["kind"]) == "night":
		return "monday_bill"
	return "fix_copy" if _asks_about_copy(state) else next


static func _fix(state: Dictionary) -> String:
	if _at(state) != OutWork.CLINIC:
		return "fix_go" if _at(state) == NetworkSim.GARAGE and not GuideCare._is_done(state, Care.FIX) and GuideCare._is_open_late(state) else ""
	if is_journal_shut(state):
		return "fix_journal"
	return ["", "fix_two", "fix_one"][_left_of(state, Array(PAIR)).size()]


## At the clinic as soon as the rest there is done, so that nobody has to drive back for it. From our own places when a copy has not been made.
static func _asks_about_copy(state: Dictionary) -> bool:
	var stage: String = str(_care(state)["stage"])
	# It is as true on every evening after that Monday as on the day itself.
	if not stage in [Care.FIX, Care.REST, Care.MONDAY, Care.LAMP, Care.WATCHED] or not is_copy_shut(state):
		return false
	if _at(state) == OutWork.CLINIC:
		return true
	return stage != Care.FIX and _is_at_ours(state) and str(_care(state)["copy_ways"][COPY].get("missed", "")) != ""


static func _rest(state: Dictionary) -> String:
	if GuideCare._is_done(state, Care.REST):
		return ""
	var at: String = _at(state)
	if at in [MillWork.MILL, SchoolDay.SITE] and not _left_at(state, at).is_empty() and not (_is_planned(state, at) and (_is_left_on(state) or _is_by_day(state))):
		return "rest_here"
	if at == OutWork.CLINIC:
		return ""
	if _has_new_misses(state):
		return "rest_missed" if _is_at_ours(state) else "rest_list"
	if _is_out(state):
		return "rest_sent"
	if at != OutWork.OFFICE or _read_on(state) < 0:
		return "rest_list"
	return "rest_plan" if _goer(state).is_empty() else "rest_paper"


static func _in_the_night(state: Dictionary) -> String:
	var night: Dictionary = _night(state)
	var is_over: bool = str(night["state"]) == NightGuest.OVER
	if str(night["state"]) == NightGuest.DAWN:
		return "night_churchyard"
	if _at(state) != OutWork.CLINIC:
		if str(night["state"]) == NightGuest.RANG and not (_care(state)["said"] as Array).has(CareTalk.ON_NIGHT_PHONE + "/come"):
			return "night_phone"
		return "" if is_over else "night_go"
	if is_over and not _newer_copy(state).is_empty() and not _has_seen(state, "guest_look"):
		return "night_records"
	if is_over:
		return "guest_home" if _has_seen(state, "guest_look") else "guest_look"
	if str(night["state"]) in [NightGuest.HELD, NightGuest.CLEAN]:
		return _putting_right(state)
	if _has_seen(state, "night_held"):
		return "night_again"
	# Whoever has read the list, or already got the reception PC off the network, knows what it is and is not sent back to look.
	var knows: bool = _has_seen(state, "night_screen") or _is_rec_cut_off(state)
	if not knows and not _has_seen(state, "guest_wall"):
		return "guest_wall"
	var busy: bool = not (night.get("busy", {}) as Dictionary).is_empty()
	if not knows:
		return "night_which" if busy else "night_screen"
	var gets_out: Array = (night.get("pairs", []) as Array).map(func(pair: Array) -> String: return str(pair[0]))
	return "night_hold" if gets_out.has(REC) else "night_others" if not gets_out.is_empty() else "night_which"


## Nothing gets any further. What is left is one computer at a time, then the cables, and the records last.
static func _putting_right(state: Dictionary) -> String:
	# Nobody is sent to look at a computer that has been installed again.
	if str(_night(state)["state"]) == NightGuest.HELD and _is_ill(state, REC) and not _has_seen(state, "night_screen") and not _is_rec_cut_off(state):
		return "night_screen"
	if not _to_clean(state).is_empty():
		return "night_clean"
	if not _still_off(state).is_empty() or _loose(state) != "":
		return "night_connect"
	return "night_records" if str(_night(state).get("records", "")) == "lost" else ""


static func _is_ill(state: Dictionary, id: String) -> bool:
	return (_night(state).get("has", []) as Array).any(func(one: Dictionary) -> bool: return str(one["device"]) == id)


## Those that have it first, and then those that are not ready to meet the others. The X-ray computer is Corvane's to put right.
static func _to_clean(state: Dictionary) -> Array:
	var ill: Array = Array(PAIR).filter(func(id: String) -> bool: return _is_ill(state, id))
	return ill + _left_of(state, Array(PAIR)).filter(func(id: String) -> bool: return not ill.has(id))


static func _is_switched_off(state: Dictionary, id: String) -> bool:
	return (_night(state).get("off", []) as Array).has(id)


## Nothing gets out of this one: it has no power, or no cable.
static func _is_cut_off(state: Dictionary, id: String) -> bool:
	return _is_switched_off(state, id) or not bool(_pc(state, id)["ports"]["eth0"]["link"])


## The reception PC is off the network, whether at its own back, at the switch under the desk, or in the cupboard.
static func _is_rec_cut_off(state: Dictionary) -> bool:
	return _is_cut_off(state, REC) or GuideSites._broken(state["firm"]["clinic"]).has("rec_out")


## The computer that still has no cable, or no power, or "".
static func _loose(state: Dictionary) -> String:
	for id: String in PAIR:
		if _is_cut_off(state, id):
			return id
	return ""


## What does not work yet of what we can put right tonight.
static func _still_off(state: Dictionary) -> Array:
	var xray_waits: bool = _is_ill(state, XRAY) or _is_cut_off(state, XRAY)
	return GuideSites._broken(state["firm"]["clinic"]).filter(func(id: String) -> bool: return id != "pictures" or not xray_waits)


## The computer a step is about, or "".
static func _device_of(state: Dictionary, step_id: String) -> String:
	match step_id:
		"fix_one", "fix_two":
			var left: Array = _left_of(state, Array(PAIR))
			var waiting: Array = left.filter(func(id: String) -> bool: return _waits(state, id))
			return str((waiting + left + [""])[0])
		"night_clean":
			return str((_to_clean(state) + [""])[0])
		"night_connect":
			return _loose(state)
		"rest_here":
			return str((_left_at(state, _at(state)) + [""])[0])
	return ""


# ---------------------------------------------------------------------------
# What is said

static func variants(state: Dictionary, step_id: String) -> Array[String]:
	var out: Array[String] = []
	var id: String = _device_of(state, step_id)
	match step_id:
		"fix_go":
			if int(state["firm"]["day"]) > GameDate.day_of(2008, 11, 2):
				out.append("late")
		"fix_one", "fix_two":
			var told: bool = bool(state["firm"]["clinic"]["pause"])
			if _waits(state, id):
				out.assign(["told_restart", "restart"] if told else ["restart"])
			elif told:
				out.append("told")
		"fix_journal":
			if _has_read_why(state):
				out.append("read")
		"fix_copy":
			if _at(state) != OutWork.CLINIC:
				out.append("away")
		"rest_list":
			# At the sawmill one leaves by the car, and nothing is called the way out.
			if _at(state) == MillWork.MILL:
				out.append("mill")
			if not _is_at_ours(state):
				out.append("away")
			elif _at(state) == OutWork.OFFICE:
				out.append("office")
			if _goer(state).is_empty():
				if out.has("office"):
					out.push_front("office_alone")  # in front of the list, and with nobody to send
				out.append("alone")
		"rest_sent":
			if _at(state) == MillWork.MILL:
				out.append("mill")
			if not _is_at_ours(state):
				out.append("away")
		"rest_here":
			if _is_office_left(state):
				out.append("office")
			elif _is_left_on(state):
				out.append("on")
			elif _is_a_roomful(state):
				out.append("many")
			elif _left_at(state, _at(state)).filter(func(one: String) -> bool: return one != CareTalk.SCHOOL_OFFICE).size() == 1:
				out.append("last")
		"rest_paper", "rest_plan":
			if not _half_done(state).is_empty():
				out.append("again")
			if step_id == "rest_paper" and _is_busy(state):
				out.append("busy")
		"night_clean":
			if not _is_ill(state, id):
				# One that has just been installed has no updates at all.
				var how: String = "restart" if _waits(state, id) else "update" if int(_pc(state, id).get("patch", 0)) == 0 else "behind"
				if not _is_shut_off(state, id):
					out.append(how + "_in")  # its cable is where it should be
				out.append(how)
		"night_connect":
			if id == "":
				if is_journal_shut(state) and _has_read_why(state):
					out.append("door_read")  # in front of the one that sends the player there to press Why
				out.append("door" if is_journal_shut(state) else "rest")
			elif _is_switched_off(state, id):
				out.append("off")
		"night_records":
			if _is_best_copy_shut(state):
				out.append("door")
			elif not _newer_copy(state).is_empty():
				out.append("newer")
		"monday":
			if _has_heard_birgitta(state):
				out.append("eva")
	return out


static func _has_heard_birgitta(state: Dictionary) -> bool:
	return (state["firm"]["seen"] as Dictionary).keys().any(func(key: String) -> bool: return key.begins_with("care_birgitta_monday_"))


## {"say", "ask", "task", "where", "hints", "note"}, as GuideCare.texts() gives them.
static func texts(state: Dictionary, step_id: String) -> Dictionary:
	var words: Dictionary = file()["steps"][step_id]
	var set_of: Array[String] = variants(state, step_id)
	var filled: Dictionary = values(state, step_id)
	var out: Dictionary = {}
	for key: String in GuideCare.PARTS:
		out[key] = GuideCare.fill(str(GuideCare._pick(words, set_of, key)), filled)
	var own_ask: bool = set_of.any(func(one: String) -> bool: return words.has(one + "_ask"))
	out["hints"] = [out["ask"]]
	if words.has("hints") and not own_ask:
		out["hints"] = (words["hints"] as Array).map(func(one: String) -> String: return GuideCare.fill(one, filled)).filter(func(one: String) -> bool: return one != "")
	# What has to be typed in for one set of words only stands with those words.
	var note: String = str(GuideCare._pick(words, set_of, "note"))
	out["note"] = "" if set_of.has("away") else GuideCare.fill(note if note != "" else str((file()["notes"] as Dictionary).get(step_id, "")), filled)
	return out


static func values(state: Dictionary, step_id: String) -> Dictionary:
	var out: Dictionary = GuideCare.values(state, step_id)
	var goer: Dictionary = _goer(state)
	var device: String = _name(_device_of(state, step_id))
	out.merge({"at": Care.value("copies")[COPY]["at"], "device": device, "device_start": device.left(1).to_upper() + device.substr(1), "who": str(goer.get("called", "")), "why": str(goer.get("why", "")),
			"go_date": str(GameDate.of(int(goer["day"]))["text"]) if int(goer.get("day", -1)) >= 0 else "", "pcs": "", "things": "",
			"rec_ip": str(_pc(state, REC)["ports"]["eth0"]["ip"])}, true)
	if step_id in ["rest_paper", "rest_plan"]:
		out["half_done"] = GuideCare._join(_half_done(state).map(func(place: String) -> String: return str(CareWork.words("places")["rest_" + place])))
	if step_id == "rest_here":
		# The one in the school office comes last, and has words of its own.
		var left: Array = _left_at(state, _at(state))
		out["pcs"] = names_of(left if _is_office_left(state) else left.filter(func(id: String) -> bool: return id != CareTalk.SCHOOL_OFFICE))
	elif step_id == "rest_missed":
		out["pcs"] = names_of(missed(state))
	elif step_id == "fix_two":
		# There are two computers in the treatment room, and only one of them is ours to update.
		out["stands"] = str(file()["steps"][step_id]["stands"]) if _device_of(state, step_id) == TREAT else ""
	elif step_id == "night_clean":
		var own: String = _device_of(state, step_id)
		out["others"] = str(file()["steps"][step_id]["others"]) if (_night(state).get("has", []) as Array).any(func(one: Dictionary) -> bool: return str(one["device"]) != own) else ""
		var kind: String = _copy_to_come(state)
		out["two"] = str(file()["steps"][step_id]["one_two" if int(Care.value("copies")[kind]["keeps"]) == 1 else "many_two"]) if kind != "" else ""
	elif step_id == "night_records" and not _newer_copy(state).is_empty():
		out["newest"] = str(GameDate.of(int(_newer_copy(state)["night"]))["text"])
	elif step_id == "night_connect":
		out["things"] = OutWork.things_text(_still_off(state))
	return out


static func _name(id: String) -> String:
	return str((file()["names"] as Dictionary).get(id, ""))


## Several computers in one sentence. Those in the school's computer room are called by their numbers.
static func names_of(ids: Array) -> String:
	var numbered: Array = ids.filter(func(id: String) -> bool: return id.begins_with("s_pc"))
	var out: Array = ids.filter(func(id: String) -> bool: return not numbered.has(id) and _name(id) != "").map(func(id: String) -> String: return _name(id))
	if not numbered.is_empty():
		var numbers: String = GuideCare._join(numbered.map(func(id: String) -> String: return str(id.trim_prefix("s_pc").to_int())))
		out.append(_name("room_all" if numbered.size() == 16 else "room_one" if numbered.size() == 1 else "room_some").format({"n": numbers}))
	return GuideCare._join(out)


## What somebody who is somewhere else hears about a step that waits for them, or "".
static func waits(step_id: String) -> String:
	return str((file()["waits"] as Dictionary).get(step_id, ""))


# ---------------------------------------------------------------------------
# Where it happens

static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if SILENT.has(step_id):
		return {"kind": "none"}  # a dot would say what the card does not
	var at_office: bool = _at(state) == OutWork.OFFICE
	match step_id:
		"fix_go", "night_go":
			return {"kind": "map", "place": OutWork.CLINIC}
		"rest_here" when _is_left_on(state) and not _is_office_left(state):
			return {"kind": "map", "place": OutWork.OFFICE}
		"rest_here" when _is_office_left(state) or _is_a_roomful(state):
			return {"kind": "person", "who": "agneta"}
		"night_clean":
			# The card names a computer. The tag is on it, or on the socket that its cable has to go back into first.
			var ill: String = _device_of(state, step_id)
			var plug: Dictionary = _plug_in(state, ill + "/eth0") if _is_to_fetch(state, ill) and _is_shut_off(state, ill) else {}
			return plug if not plug.is_empty() else {"kind": "device", "device": ill}
		"fix_one", "fix_two" when variants(state, step_id).has("restart") and not bool(state["firm"]["clinic"]["pause"]):
			return {"kind": "person", "who": "birgitta"}
		"fix_one", "fix_two", "rest_here":
			return {"kind": "device", "device": _device_of(state, step_id)}
		"fix_journal":
			return {"kind": "device", "device": REC if _has_read_why(state) else TREAT}
		"fix_copy":
			if _at(state) == OutWork.CLINIC:
				return {"kind": "device", "device": REC}
			return {"kind": "map", "place": OutWork.CLINIC} if GuideCare._is_open_late(state) else {"kind": "thing", "thing": "calendar"}
		"rest_list", "rest_missed":
			return {"kind": "thing", "thing": "update_list"} if at_office else {"kind": "map", "place": OutWork.OFFICE}
		"rest_paper", "rest_plan":
			return {"kind": "thing", "thing": "update_list"}
		"rest_sent":
			return {"kind": "thing", "thing": "calendar"} if _is_at_ours(state) else {"kind": "map", "place": NetworkSim.GARAGE}
		"night_phone":
			return {"kind": "thing", "thing": "phone"}
		"night_again":
			return {"kind": "thing", "thing": "lamps"}
		"night_connect":
			var id: String = _loose(state)
			if id != "" and _is_switched_off(state, id):
				return {"kind": "device", "device": id}
			if id == "" and is_journal_shut(state):
				return {"kind": "device", "device": REC if _has_read_why(state) else TREAT}
			if id != "":
				var back: Dictionary = _plug_in(state, id + "/eth0")
				return back if not back.is_empty() else {"kind": "device", "device": id}
			for need: String in _still_off(state):
				for port_id: String in CABLES_OF.get(need, []):
					var left: Dictionary = _plug_in(state, port_id)
					if not left.is_empty():
						return left
			return {"kind": "thing", "thing": "cupboard"}
		"night_records":
			return {"kind": "device", "device": TREAT if _is_best_copy_shut(state) else REC}
		"guest_look":
			return {"kind": "thing", "thing": "light"}
		"guest_home":
			return {"kind": "map", "place": NetworkSim.GARAGE}
		"night_churchyard":
			return {"kind": "thing", "thing": "grave"}
		"monday":
			return {"kind": "person", "who": "eva" if _has_heard_birgitta(state) else "birgitta"}
		"monday_bill":
			return {"kind": "thing", "thing": "invoice"}
	return {"kind": "none"}
