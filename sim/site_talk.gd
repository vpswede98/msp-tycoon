class_name SiteTalk
extends RefCounted
## Who is in a place outside the garage, what they talk about now, and what there is to say to them. It
## is worked out from the state, and changes nothing. The words are in data/clinic_talk.json and
## data/office_talk.json, under the person's name and the topic: "birgitta" and "evening_1/first".

const CLINIC_PATH := "res://data/clinic_talk.json"
const OFFICE_PATH := "res://data/office_talk.json"
const WHAT_HAPPENED := "evening_1/first"
const LAST_ON_PHONE := "come"
const AT_WORK := "at_work"    ## at his own job, in the daytime
## Beside what the player has said to the dentist: she has heard that it is never less than two hours. An older save lacks it.
const TOLD_TWO_HOURS := "told_two_hours"
const OUTSIDE := "outside"  ## on the drive in front of the garage
const BEHIND_THE_DOOR: PackedStringArray = ["k_treat", "k_xray"]


## What stands at a path such as "birgitta/pause/already": a text, or a list of them.
static func at(path: String) -> Variant:
	var parts: PackedStringArray = path.split("/")
	var found: Variant = OutWork.read_file(CLINIC_PATH if parts[0] in ["phone_eva", "birgitta", "eva", "zeb"] else MillTalk.PATH if parts[0] in [MillWork.ROLF, "phone_rolf"] else OFFICE_PATH)
	if parts[0] == Auction.SITE:
		return AuctionTalk.at(parts.slice(1))
	if parts[0] in [SpringJob.SITE, SpringTalk.CHAIRS]:
		return SpringTalk.at(parts)
	for part: String in parts:
		if found is Array:
			found = (found as Array).filter(func(line: Variant) -> bool: return line is Dictionary and str((line as Dictionary).get("id", "")) == part)
			found = null if (found as Array).is_empty() else found[0]
		elif found is Dictionary:
			found = (found as Dictionary).get(part, null)
	return found


static func words(path: String) -> String:
	var found: Variant = at(path)
	return " ".join(PackedStringArray(found as Array)) if found is Array else str(found)


## What can be said on the phone, to whoever rings.
static func phone_lines(state: Dictionary) -> Array:
	if str(state["firm"]["clinic"]["state"]) != ClinicJob.RANG:
		return MillTalk.phone_says(state)
	return (at("phone_eva/say") as Array).map(func(line: Dictionary) -> String: return str(line["id"]))


# ---------------------------------------------------------------------------
# What does not work, as Birgitta says it

## `zeb_waits`: he sits in the waiting room, and is the one who notices that the internet there is gone.
static func not_yet(things: Array, zeb_waits: bool) -> String:
	return " ".join(PackedStringArray(things.map(func(id: String) -> String: return words("birgitta/not_yet/" + for_waiting_room(id, zeb_waits)))))


## The name of her line about this thing. With nobody she knows in the waiting room she says it herself.
static func for_waiting_room(id: String, zeb_waits: bool) -> String:
	return "guest_out_herself" if id == "guest_out" and not zeb_waits else id


## The first of the clinic's own things that something from the waiting room gets to, or {}.
static func first_reach(found: Dictionary) -> Dictionary:
	for reach: Dictionary in found.get("reaches", []):
		if bool(reach["arrives"]):
			return reach
	return {}


static func still_reached(reach: Dictionary) -> String:
	var key: String = "reaches"
	if str(reach["code"]) == "SAME_CABLES_AS_GUEST":
		key = "same_cables"
	elif not bool(reach["answers"]):
		key = "arrives" if str(reach["to"]) == "k_xray" else "arrives_other"
	return words("birgitta/not_yet/" + key).format({"thing": OutWork.things_text([str(reach["to"])])})


static func port_of(sim: NetworkSim, device_id: String) -> String:
	return device_id + "/" + sim.dev(device_id).port_order[0]


# ---------------------------------------------------------------------------
# Who is there

## Eva has a patient behind the door until the computer at the reception has been looked at and a little
## while has passed, or something else has been looked at or said meanwhile.
static func is_door_open(sim: NetworkSim) -> bool:
	var clinic: ClinicJob = sim.firm.clinic
	if not clinic.state in [ClinicJob.CALLED, ClinicJob.SEEN] or bool(sim.how_site(OutWork.CLINIC)["mended"]):
		return true
	if not clinic.looked.has("k_rec"):
		return false
	var seen: Dictionary = clinic.looked["k_rec"]
	return clinic.looked.size() > 1 or clinic.heard.has("birgitta/evening_1/seen_rec") or int(seen["day"]) < sim.firm.day \
			or sim.firm.clock >= int(seen["minutes"]) + int(OutWork.value(OutWork.CLINIC, "door_minutes"))


static func is_shut_in(sim: NetworkSim, device_id: String) -> bool:
	return BEHIND_THE_DOOR.has(device_id) and not is_door_open(sim)


## What is heard when the player has woken Micke, as TalkCommand keeps it.
const WOKEN := "micke/say/wake"


## The people in the place the player is in.
static func present(state: Dictionary) -> Array[String]:
	var firm: Dictionary = state["firm"]
	if HomeTalk.is_there(state):
		return HomeTalk.present(state)
	match str(state["place"]["at"]):
		OutWork.CLINIC:
			# He was a patient in the spring. In the autumn he works, for us or for somebody else.
			var there: Array[String] = ["birgitta", "eva"]
			if not firm.has("care"):
				there.append("zeb")
			return there
		OutWork.OFFICE:
			var out: Array[String] = []
			var office: Dictionary = firm["office"]
			var today: int = int(firm["day"])
			if str(office["state"]) == "offered" or int(office["rented_day"]) == today or (int(office["sign_day"]) == today and str(office["sign"]) != ""):
				out.append("gittan")
			if where_is_jocke(state) == OutWork.OFFICE:
				out.append("jocke")
			if is_micke_due(state) or (int(office["micke_day"]) == today and not has_heard(state, WOKEN)):
				out.append("micke")
			if MillTalk.is_there(state):
				out.append(MillWork.ROLF)
			if WalkIn.is_there(state):
				out.append(WalkIn.WHO)
			out.append_array(SpringTalk.in_the_chairs(state))
			return out
		MillWork.MILL:
			return [MillWork.ROLF]
		Auction.SITE:
			return AuctionTalk.present(state)
		SpringJob.SITE:
			return SpringTalk.present(state)
	return []


## Where Jocke is this evening: one place, whatever the player does. In his chair in the garage, at the new office,
## or outside the garage in the night of the power cut. Everything that shows him or hears him asks here.
##
## He comes to the office with the computer when the line is open, and stays until it is on the internet. That
## evening he goes back to the garage when the player leaves. When a lamp has turned red he is the one who saw it, there.
static func where_is_jocke(state: Dictionary) -> String:
	var firm: Dictionary = state["firm"]
	if str((firm.get("night", {}) as Dictionary).get("state", "")) == NightCall.ON:
		return OUTSIDE
	if str((state.get("place", {}) as Dictionary).get("at", "")) == Auction.SITE:
		return Auction.SITE
	if str((state.get("place", {}) as Dictionary).get("at", "")) == RaceDay.SITE:
		return RaceDay.SITE
	var school: Dictionary = firm.get("school", {})
	if str(school.get("stage", "")) == SchoolJob.PLANNED and bool(school["self_goes"]) and int(school["go_day"]) == int(firm["day"]) \
			and int(firm["clock"]) < GameDate.minutes_of(str((SchoolDay.file()["day"] as Dictionary)["end"])):
		return AT_WORK  # he has a job of his own, and it is the middle of the day
	if SpringTalk.is_that_morning(state):
		return AT_WORK
	if GuideShop.is_today(state):
		return AT_WORK  # it is a Wednesday
	if is_by_the_lamp(state):
		return OutWork.OFFICE
	var roofs: Dictionary = firm.get("roofs", {})
	if not roofs.is_empty() and int(roofs["last_call"]) == int(firm["day"]):
		return Roofs.SITE  # he calls from up there, and has not come home when the call is over
	if str(roofs.get("state", "")) == Roofs.READY and int(roofs["day"]) == int(firm["day"]):
		return OutWork.OFFICE
	var office: Dictionary = firm.get("office", {})
	var line: Dictionary = (firm.get("lines", {}) as Dictionary).get(OutWork.OFFICE, {})
	match str(office.get("state", "")):
		"rented":
			return OutWork.OFFICE if str(line.get("state", "")) == "active" else NetworkSim.GARAGE
		"none", "offered", "":
			return NetworkSim.GARAGE
	return OutWork.OFFICE if int(office["day"]) == int(firm["day"]) and not bool(office.get("jocke_left", false)) else NetworkSim.GARAGE


## He calls from our office about the red lamp, and stays there until the player has gone home.
static func is_by_the_lamp(state: Dictionary) -> bool:
	if not GuideCare.is_on(state) or not GuideCareC3.is_seen(state):
		return false
	var done: Dictionary = state["firm"]["care"]["done"]
	return not done.has(Care.WATCHED) or (int(done[Care.WATCHED]) == int(state["firm"]["day"]) and str(state["place"]["at"]) == OutWork.OFFICE)


## True when he and the player are in the same place. Otherwise what he says comes over the phone.
static func is_jocke_beside(state: Dictionary) -> bool:
	var at: String = str(state["place"]["at"])
	var where: String = where_is_jocke(state)
	return where == at or (where == OUTSIDE and at == NetworkSim.GARAGE)


## Micke stands at the door when the month's page has been read and the letters are on the glass.
static func is_micke_due(state: Dictionary) -> bool:
	var office: Dictionary = state["firm"]["office"]
	return not bool(office["micke"]) and str(office["page"]) == "" and ((office["pages"] as Array).has("month") or (office["pages"] as Array).has("rent")) \
			and str(office["sign"]) != "" and int(office["sign_day"]) <= int(state["firm"]["day"])


static func _heard(state: Dictionary, what: String) -> int:
	return (state["firm"]["clinic"]["heard"] as Array).count(what)


static func has_heard(state: Dictionary, what: String) -> bool:
	return _heard(state, what) > 0


# ---------------------------------------------------------------------------
# What they talk about

## What this person talks about now, or "" when they only wait for what the player says.
static func topic(state: Dictionary, who: String) -> String:
	if str(state["place"]["at"]) == Auction.SITE:
		return AuctionTalk.topic(state, who)
	if SpringTalk.owns(state, who):
		return SpringTalk.topic(state, who)
	match who:
		"birgitta":
			return _birgitta(state)
		"eva":
			return _eva(state)
		"zeb":
			return _zeb(state)
		"gittan":
			return _gittan(state)
		MillWork.ROLF:
			return MillTalk.topic(state)
		WalkIn.WHO:
			return WalkIn.topic(state)
		"jocke":
			if is_by_the_lamp(state):
				return ""  # he says what he has just said
			return "" if str(state["firm"]["office"]["desk"]) == "" else "online" if str(state["firm"]["office"]["state"]) == "online" else "after_desk"
		"micke":
			if bool(state["firm"]["office"]["micke"]):
				return "after"
			if not has_heard(state, "micke/first"):
				return "first"
			return "seated"
	return ""


## The first of these that has not been heard yet, or the last one.
static func _next_of(state: Dictionary, who: String, topics: Array) -> String:
	for one: String in topics:
		if not has_heard(state, who + "/" + one):
			return one
	return str(topics[-1])


static func _is_ok(state: Dictionary, need: String) -> bool:
	return OutWork.is_ok(state["firm"]["clinic"], need)


static func _birgitta(state: Dictionary) -> String:
	var clinic: Dictionary = state["firm"]["clinic"]
	var today: bool = int(clinic["day"]) == int(state["firm"]["day"])
	var looked: Array = clinic["looked"]
	match str(clinic["state"]):
		"called":
			return WHAT_HAPPENED
		"seen":
			if bool(clinic["mended"]):
				return ""
			if looked.has("k_air") and not has_heard(state, "birgitta/evening_1/seen_air"):
				return "evening_1/seen_air"
			if looked.has("k_rec") and looked.has("k_treat"):
				return "evening_1/seen_both"
			if looked.has("k_rec"):
				return _next_of(state, "birgitta", ["evening_1/seen_rec", "evening_1/treat_open"])
			return "evening_1/nothing_yet"
		"mended", "asked":
			if not GuideSites._broken(clinic).is_empty():
				return "off"
			return "evening_1/after" if today and str(clinic["state"]) == "mended" else "evening_2_back/nothing_to_do"
		"agreed":
			if _boxes(state, "ordered") > 0:
				return "evening_2_back/before_boxes"
			var first: String = "evening_3/first_nothing"
			if _boxes(state, "arrived") + _boxes(state, "placed") > 0:
				first = "evening_3/first_own_box" if (clinic["brings"] as Array).has("r5_attic") else "evening_3/first" if (clinic["brings"] as Array).size() > 1 else "evening_3/first_one_box"
			if not has_heard(state, "birgitta/" + first):
				return first
			if not knows_sockets(state):
				return "evening_3/sockets"
			if bool(clinic["apart"]):
				return ""
			if bool(clinic["pause"]):
				return "evening_3/working_paused"
			if not bool(clinic["touched"]) and _boxes(state, "placed") == 0 and not has_heard(state, "birgitta/evening_3/nothing_yet"):
				return "evening_3/nothing_yet"
			return "evening_3/working" if bool(clinic["mended"]) else ""
		"apart", "paid":
			if str(clinic["meter"]) == "off":
				if not has_heard(state, "birgitta/evening_6/first"):
					return "evening_6/first"
				return "" if bool(clinic["is_back"]) else "evening_6/nothing_yet"
			if not GuideSites._broken(clinic).is_empty():
				return "card/first" if GuideErrands.has_paper(state, "clinic") and GuideSites._broken(clinic) == ["card_out"] and not has_heard(state, "birgitta/card/first") else "off"
			if Errands.is_done_today(state, "clinic"):
				return "card/after"
			if str(clinic["meter"]) == "ok" and int(clinic["meter_day"]) == int(state["firm"]["day"]):
				return "evening_6/visit_ok"
			return "evening_3/after" if today and str(clinic["state"]) == "apart" else "other_evening"
	return "other_evening"


## How many of the boxes for the clinic are "ordered", "arrived" or "placed".
static func _boxes(state: Dictionary, order_state: String) -> int:
	return (state["firm"]["orders"] as Array).filter(func(order: Dictionary) -> bool: return str(order.get("site", "")) == OutWork.CLINIC and str(order["state"]) == order_state).size()


## Birgitta has told which sockets in the walls nobody uses.
static func knows_sockets(state: Dictionary) -> bool:
	return has_heard(state, "birgitta/evening_3/sockets") or has_heard(state, "birgitta/say/sockets")


static func _eva(state: Dictionary) -> String:
	var clinic: Dictionary = state["firm"]["clinic"]
	var today: bool = int(clinic["day"]) == int(state["firm"]["day"])
	match str(clinic["state"]):
		"called", "seen":
			if not bool(clinic["door_open"]):
				return "evening_1/door_shut"
			for one: String in ["evening_1/comes_out", "evening_1/treat"]:
				if not has_heard(state, "eva/" + one) and not bool(clinic["mended"]):
					return one
			if bool(clinic["touched"]) and not bool(clinic["mended"]):
				return "evening_1/not_mended"
			return "evening_1/looking" if (clinic["looked"] as Array).has("k_air") or bool(clinic["mended"]) else "evening_1/nothing_yet"
		"mended", "asked":
			if not today or str(clinic["state"]) == "asked":
				return "evening_2_back"
			return "evening_1/after" if has_heard(state, "eva/say/son") or has_heard(state, "eva/say/setting") else "evening_1/asks"
		"agreed":
			if _boxes(state, "ordered") > 0:
				return "evening_2_back"
			if not has_heard(state, "eva/evening_3/first") and bool(clinic["mended"]):
				return "evening_3/first"
			for pair: Array in [["journal", "evening_3/off/journal"], ["pictures", "evening_3/off/pictures"]]:
				if not _is_ok(state, pair[0]):
					return pair[1]
			return "evening_3/working" if bool(clinic["touched"]) or bool(clinic["apart"]) else "evening_3/nothing_yet"
		"apart", "paid":
			if str(clinic["meter"]) == "off":
				return "evening_6"
			if not GuideSites._broken(clinic).is_empty():
				return "off"
			if str(clinic["meter"]) == "mended" and has_heard(state, "eva/evening_6"):
				return "evening_6_after_unsaved" if bool(state["devices"][OutWork.AIR]["unsaved"]) else "evening_6_after"
			if today and str(clinic["state"]) == "apart":
				return _next_of(state, "eva", ["evening_3/finished", "evening_3/after"])
	return "other_evening"


static func _zeb(state: Dictionary) -> String:
	var clinic: Dictionary = state["firm"]["clinic"]
	var today: bool = int(clinic["day"]) == int(state["firm"]["day"])
	match str(clinic["state"]):
		"called", "seen", "mended", "asked":
			if str(clinic["state"]) == "asked" or (str(clinic["state"]) == "mended" and not today):
				return "other_evening" if _is_ok(state, "guest_out") else _next_of(state, "zeb", ["evening_1/still_off", "evening_1/still_off_again"])
			if not has_heard(state, "zeb/evening_1/first"):
				return "evening_1/first"
			if _is_ok(state, "guest_out"):
				var xray: bool = (clinic["reaches"] as Array).any(func(reach: Dictionary) -> bool: return str(reach["to"]) == "k_xray" and bool(reach["answers"]))
				if not xray:
					return "evening_1/works"
				return _next_of(state, "zeb", ["evening_1/reaches_xray", "evening_1/reaches_xray_again"])
			if bool(clinic["mended"]):
				return _next_of(state, "zeb", ["evening_1/still_off", "evening_1/still_off_again"])
			return _next_of(state, "zeb", ["evening_1/no_internet", "evening_1/nothing_yet"])
		"agreed":
			if has_heard(state, "zeb/evening_3/first") or has_heard(state, "zeb/evening_3/first_off"):
				return ""
			return "evening_3/first" if _is_ok(state, "guest_out") or bool(clinic["touched"]) else "evening_3/first_off"
		"apart", "paid":
			if str(clinic["meter"]) == "off" and not _is_ok(state, "guest_out"):
				return "evening_6"
			if not _is_ok(state, "guest_out"):
				return "off"
			if today and str(clinic["state"]) == "apart":
				return "evening_3/after"
	return "other_evening"


static func _gittan(state: Dictionary) -> String:
	var firm: Dictionary = state["firm"]
	var office: Dictionary = firm["office"]
	if str(office["state"]) == "offered":
		if not has_heard(state, "gittan/first"):
			return "first"
		if not (firm["seen"] as Dictionary).has("paper_gittan"):
			return "nothing_yet"
		return "back_undecided" if bool(office["counted"]) or has_heard(state, "gittan/say/count") else "back_read"
	if str(office["sign"]) != "" and int(office["sign_day"]) == int(firm["day"]):
		# The long speech once. After that she has seen it, and she hears what stands behind her.
		return "sign_up" if not has_heard(state, "gittan/sign_up") else "sign_up_hood" if bool(office["hood"]["on"]) else "sign_up_again"
	return "rented" if str(office["desk"]) == "" else "rented_desk"


# ---------------------------------------------------------------------------
# What the player can say

## The lines that can be said to this person with TalkCommand now. What has a command of its own, such as
## asking for a pause, is in PlaceTalk.
static func says(state: Dictionary, who: String) -> Array[String]:
	var out: Array[String] = []
	if str(state["place"]["at"]) == Auction.SITE:
		return AuctionTalk.says(state, who)
	if SpringTalk.owns(state, who):
		return SpringTalk.says(state, who)
	match who:
		MillWork.ROLF:
			return MillTalk.says(state)
		WalkIn.WHO:
			return WalkIn.says(state)
		"birgitta":
			if str(state["firm"]["clinic"]["state"]) == "agreed" and not knows_sockets(state) and topic(state, "birgitta") == "evening_3/sockets":
				out = ["sockets"]
		"eva":
			if topic(state, "eva") == "evening_1/asks" and has_heard(state, "eva/evening_1/asks"):
				out = ["son", "setting"]
		"zeb":
			# Only straight after he has asked.
			if (state["firm"]["clinic"]["heard"] as Array).filter(func(what: String) -> bool: return what.begins_with("zeb/")) == ["zeb/evening_1/first"]:
				return ["dentist"]
			if OutWork.zeb_has_told(state["firm"]["clinic"]["heard"]) and str(state["firm"]["clinic"]["state"]) in ["seen", "called", "mended"] \
					and not has_heard(state, "zeb/say/tell") and not has_heard(state, "zeb/say/later"):
				out = ["tell", "later"]
		"gittan":
			if str(state["firm"]["office"]["state"]) == "offered" and has_heard(state, "gittan/first"):
				for line: String in ["mirrors", "hood", "internet"]:
					if not has_heard(state, "gittan/say/" + line):
						out.append(line)
				out.append("count")
			elif has_heard(state, "gittan/sign_up") and not has_heard(state, "gittan/say/thanks") and present(state).has("gittan"):
				out.append("thanks")
		"micke":
			return _micke_says(state)
	return out


## First where he can sit, and how it is going if he is told to ask. Once he sits there is the rest.
static func _micke_says(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var said: Callable = func(line: String) -> bool: return has_heard(state, "micke/say/" + line)
	if bool(state["firm"]["office"]["micke"]):
		if not is_micke_seated(state):
			return out
		if not said.call("forum") and not said.call("forum_dark"):
			out.append("forum" if bool(state["firm"]["office"]["light_left"]) else "forum_dark")
		if not said.call("garage"):
			out.append("garage")
		if has_heard(state, "micke/after"):
			out.append("wake")
		return out
	if not has_heard(state, "micke/first") or said.call("chair") or said.call("floor"):
		return out
	if said.call("how") and not said.call("how_good") and not said.call("how_rent"):
		out.assign(["how_good", "how_rent"])
	out.append_array(["chair", "floor"])
	if not said.call("how"):
		out.append("how")
	return out


## Micke sits under the hood this evening.
static func is_micke_seated(state: Dictionary) -> bool:
	return bool(state["firm"]["office"]["micke"]) and present(state).has("micke")


## The player woke him this evening, and he has gone home.
static func is_micke_woken(state: Dictionary) -> bool:
	return has_heard(state, WOKEN) and int(state["firm"]["office"]["micke_day"]) == int(state["firm"]["day"])


## Which of the clinic's computers the update makes somebody restart this evening: "k_rec", "k_treat", "both", or "" when it is not about that. With both
## left she is asked once for the two of them.
static func to_restart(state: Dictionary) -> String:
	if not GuideCare.is_on(state) or GuideCareC2.is_in_the_night(state) or str(state["firm"]["care"]["stage"]) != Care.FIX:
		return ""
	var left: Array = GuideCareC2._left_of(state, Array(GuideCareC2.PAIR))
	return "" if left.is_empty() else str(left[0]) if left.size() == 1 else "both"


static func pause_topic(state: Dictionary) -> String:
	if not _is_ok(state, "rec_out") and not _is_ok(state, "card_out"):
		return "pause/already_off"
	if to_restart(state) != "":
		return "pause/restart/" + to_restart(state)
	var yes: Array = at("birgitta/pause/yes")
	return "pause/yes/%d" % (maxi(0, int(state["firm"]["clinic"]["pauses"]) - 1) % yes.size())


## What Zeb says when he has tried, from what came of it.
static func guest_says(sim: NetworkSim, tries: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	var guest: NetworkSim.SimDevice = sim.dev(str(sim.site_info(OutWork.CLINIC)["guest"]))
	var there: String = "zeb/evening_3/"
	if (guest.ports[guest.port_order[0]] as NetworkSim.SimPort).ip < 0:
		return [words(there + "no_address")]
	var internet: bool = str(tries[0]["code"]) == "OK"
	var answered: bool = false
	for tried: Dictionary in tries.slice(1):
		var device: String = str(tried["thing"])
		var ip: String = Ip.to_text(sim.port_address(port_of(sim, device)))
		if str(tried["code"]) == "OK":
			answered = true
			out.append(words(there + ("xray_other" if device == "k_xray" and ip != "192.168.1.20" else device.trim_prefix("k_"))).format({"ip": ip}))
		elif device == "k_xray" and ip == "192.168.1.20":
			out.append(words(there + "xray_silent"))
	if not internet:
		out.append(words(there + "no_internet"))
	elif answered:
		out.append(words(there + "internet_too"))
	elif out.is_empty():
		out.append_array(at(there + "only_internet") as Array)
	else:
		out.append(words(there + "internet_too"))
	return out
