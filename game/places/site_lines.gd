class_name SiteLines
extends RefCounted
## What Jocke says and what stands on the step card in chapter 2, with the values of this game filled in.
## Made from the state and data/site_steps.json. FriendLines hands over here for the steps in GuideSites.

## What he says when they meet is not said again: whoever asks gets on with the matter.
const GREETINGS: PackedStringArray = ["desk"]
## Said to somebody who stands in the clinic, and no use anywhere else.
const AT_THE_CLINIC: PackedStringArray = ["rec_seen_first", "cut_first", "xray_taken", "meter_mended"]
## Steps that ask the player to find out what is in the way.
const ASKS_AT_MILL: PackedStringArray = ["mill_no_internet", "mill_join_lost", "mill_broken", "storm_left"]
## These say "tonight", which is wrong from MORNING until AFTERNOON is over at 17:00, in minutes after midnight.
const BY_THE_HOUR: PackedStringArray = ["quiet_garage", "quiet_office", "wait_month", "wait_window", "stage_end"]
const QUIET: PackedStringArray = ["quiet_garage", "quiet_office"]
const MORNING := 300
const AFTERNOON := 1020
## The city network has mended the line by then: "back before six this evening" in data/zeb_calls.json.
const LINE_BACK := 1080
const NAMES: PackedStringArray = ["things", "thing", "through", "router", "other_router", "change", "dead", "hint_thing"]


## One line for a step: "say", "ask", "task" or "where". Some have another text while a mail is unread, when
## Jocke can type in what he is told on the phone, or when the lamp at the office was left off. Where there are
## several of the same, it is another one each evening.
static func step(state: Dictionary, isp: Dictionary, step_id: String, key: String) -> String:
	var words: Dictionary = _data()["steps"][step_id]
	var is_said: bool = key == "say"
	for other: String in _others(state, step_id):
		if words.has(other + key):
			key = other + key
			break
	var found: Variant = words.get(key, "")
	if found is Array:
		found = found[turn(state) % (found as Array).size()]
	if is_said and step_id in QUIET and not bool((state["firm"].get("rest", {}) as Dictionary).get("over", false)) and GuideSpring.meanwhile(state) != "":
		found = GuideSpring.meanwhile(state)
	if step_id in BY_THE_HOUR and is_daytime(state["firm"]):
		found = str(found).replace("tonight", "today")
	# He tells that Tomas has rung before anything else, whoever comes next.
	if is_said and step_id != "errand_done_tomas" and GuideErrands.STEPS.has(step_id) and str(state["place"]["at"]) == NetworkSim.GARAGE and Errands.is_tomas_just_done(state):
		found = str(Errands.file()["tomas_rang"]) + " " + str(found)
	if is_said and (GuideErrands.STEPS.has(step_id) or step_id == "bill_decide") and str(state["place"]["at"]) == NetworkSim.GARAGE and Errands.is_per_just_done(state):
		found = str(Errands.file()["per_rang"]) + " " + str(found)
	return _by_the_door_here(state, fill(str(found), values(state, isp, step_id)))


## The lines for a quiet day are written for an evening. Now and then the work is done before noon, and an ordinary one begins at ten past four.
## `firm` is the firm's part of the state.
static func is_daytime(firm: Dictionary) -> bool:
	var clock: int = int(firm.get("clock", AFTERNOON))
	return clock >= MORNING and clock < AFTERNOON


## The lines are written for the garage. Anywhere else one leaves by another door.
static func _by_the_door_here(state: Dictionary, line: String) -> String:
	if str(state["place"]["at"]) == NetworkSim.GARAGE:
		return line
	for door: String in _data()["doors"]:
		line = line.replace(door, str(_data()["doors"][door]))
	return line


static func _others(state: Dictionary, step_id: String) -> Array[String]:
	var out: Array[String] = []
	if str(state["place"]["at"]) == MillWork.MILL:
		out.append("mill_")
	if is_unread(state, step_id):
		out.append("unread_")
	if step_id == "visit_invoice" and not (state["firm"]["clinic"]["said"] as Array).has(SiteTalk.TOLD_TWO_HOURS):
		out.append("per_hour_")
	if ThirdMonth.STEPS.has(step_id):
		out.append_array(ThirdMonth.versions(state, step_id))
	if step_id == "wait_salary":
		var spring: String = GuideSpring.while_it_waits(state)
		if spring != "":
			out.append(spring)
	if step_id in ["see_window", "go_office"] and GuideSites.has_been_at_office_today(state):
		out.append("been_")
	if step_id == "stage_end" and SiteTalk.is_micke_woken(state):
		if not bool(state["firm"]["office"]["hood"]["on"]):
			out.append("woken_off_")
		out.append("woken_")
	if step_id in ["quiet_garage", "quiet_office"] and bool((state["firm"].get("rest", {}) as Dictionary).get("over", false)):
		var last: Dictionary = (state["firm"]["months"] as Array)[-1]
		if int(last["day"]) != int(state["firm"]["day"]) or (state["firm"]["seen"] as Dictionary).has(Firm.STORY_OVER):
			out.append("over_later_")
		elif int(last["out"]) > int(last["in"]):
			out.append("over_short_")
		out.append("over_")
	if step_id in ["quiet_garage", "quiet_office"] and (GuideErrands.is_on(state) or GuideZeb.has_worked(state)):
		# The clinic was what the evenings were about. By now they are about something else.
		if GuideZeb.has_helped_today(state):
			out.append("zeb_home_")
		if GuideZeb.is_line_being_mended(state) and int((state["firm"] as Dictionary).get("clock", LINE_BACK)) < LINE_BACK:
			out.append("line_")
		out.append("since_")
	if step_id == "look_cable" and MillGuide.ends_read(state).size() == 1:
		out.append("office_read_" if MillGuide.ends_read(state)[0] == "mark_office" else "saw_read_")
	if step_id in ASKS_AT_MILL and not (state["firm"]["mill"]["found"] as Array).is_empty():
		out.append("again_")
	if step_id == "mill_tell" and not bool((state["devices"][MillWork.OFFICE_PC].get("guard", {}) as Dictionary).get("on", false)):
		out.append("open_")
	if step_id == "go_mill_broken" and MillGuide.is_shut_out(state):
		out.append("shut_")
	if step_id == "show_mill" and MillGuide.is_asked_to_test(state) and MillTalk.has_count(state):
		out.append("counted_")
	if step_id == "office_server_stopped" and (OfficeWay.is_order(state["firm"]["office"]["way"]) or not OfficeWay.is_about_rule(state["firm"]["office"]["way"])) and (is_known(state, step_id) or OfficeWay.is_seen(state["firm"]["office"]["way"])):
		out.append("way_")
	if step_id == "errands_full" and GuideErrands.is_rolfs_last(state):
		if GuideErrands.hanging(state) > 1:
			out.append("last_more_")
		out.append("last_")
	if step_id == "errands_full" and not GuideErrands.too_far(state).is_empty():
		out.append("drive_")
	if step_id == "errand_tomas" and not GuideErrands.rule_in_the_way(state).is_empty():
		out.append(str(GuideErrands.rule_in_the_way(state)["do"]) + "_")
	if step_id == "errand_ingegerd" and PerDoor.is_open_to_all(state):
		out.append("open_")
	elif step_id == "errand_ingegerd" and not PerDoor.in_the_way(state).is_empty():
		out.append(str(PerDoor.in_the_way(state)["do"]) + "_")
	var left: String = GuideSites.office_left(state)
	if left != "":
		out.append(left + "_")
	if str(state["place"]["at"]) == OutWork.OFFICE and SiteTalk.is_jocke_beside(state):
		# What he says beside the player is about the evening the computer there was connected. By the red lamp he came for something else.
		out.append("by_lamp_" if SiteTalk.is_by_the_lamp(state) else "here_")
	if str(state["place"]["at"]) == OutWork.OFFICE:
		if bool(state["firm"]["office"].get("paper", true)):
			out.append("papered_")
		out.append("there_")
	if GuideSites.can_dictate(state):
		if is_known(state, step_id):
			out.append("phone_known_")
		out.append("phone_")
	if _is_behind_air(state):
		out.append("behind_")
	if is_known(state, step_id):
		out.append("known_")
	if bool(state["firm"]["office"]["reached"]):
		out.append("reached_")
	if step_id in ["zeb_rings", "zeb_on_phone"] and not (GuideZeb.of(state).get("calls", []) as Array).is_empty():
		out.append("later_")
	if step_id == "zeb_wait" and str(GuideZeb.of(state)["sent_to"]) != "":
		out.append("back_")
	# He may be on his way already while this step is still the one in front.
	if step_id == "zeb_send" and not (GuideZeb.of(state).get("wants", {}) as Dictionary).is_empty():
		var wants: Dictionary = GuideZeb.of(state)["wants"]
		if int(wants["day"]) < int(state["firm"]["day"]):
			out.append("missed_" if str(wants["by"]) == "jocke" else "waited_")
		out.append(str(wants["id"]) + "_")
	if step_id == "zeb_on_phone":
		out.append(str((GuideZeb.of(state).get("call", {}) as Dictionary).get("id", "")) + "_")
	if not bool(state["firm"]["office"]["light_left"]):
		out.append("dark_")
	return out


## Where the last try from there stopped, and would stop again: then he says what it is and not how to find out.
static func is_known(state: Dictionary, step_id: String) -> bool:
	return str((state["firm"]["known"] as Dictionary).get("site", "")) == str({"mend_left": OutWork.CLINIC, "office_server_stopped": OutWork.OFFICE}.get(step_id, "-"))


## Only the patient records are off, because the reception gets its address from the wireless box, which has
## the internet by itself.
static func _is_behind_air(state: Dictionary) -> bool:
	var clinic: Dictionary = state["firm"]["clinic"]
	var air: Dictionary = (state["devices"] as Dictionary).get(OutWork.AIR, {})
	if air.is_empty() or (clinic.get("needs", []) as Array).is_empty() or OutWork.is_ok(clinic, "journal") or not OutWork.is_ok(clinic, "rec_out") or str(air["ports"]["wan"]["ip"]) == "":
		return false
	return str(state["devices"]["k_rec"]["ports"]["eth0"]["ip"]).get_slice(".", 2) == str(air["ports"]["lan1"]["ip"]).get_slice(".", 2)


## A line with word of a mail that has come and has not been read, where the player can read it. `key` is "say", "ask",
## "task", "where" or "where_seated". The line is as it was when it is about a mail or its sender already. Before
## going home the mail comes first.
static func with_mail(state: Dictionary, step_id: String, key: String, line: String, mail_from: String) -> String:
	if mail_from == "" or not GuideSites.has_mail_here(state) or not GuideSites.owns(step_id) or str(GuideSites.targets(state, step_id)["kind"]) == "pc" \
			or line.contains("mail from") or (line.contains("mail") and line.contains(mail_from.get_slice(" ", 0))) or line.contains(mail_from.get_slice(" ", 0) + "'s mail") or (key in ["say", "ask"] and line.contains(mail_from.get_slice(" ", 0))):
		return line
	var words: Dictionary = _data()["mail"]
	var idle: bool = GuideSites.is_idle(step_id)
	if key == "task":
		return str(words["task"]).format({"mail_from": mail_from}) if idle else line
	if key == "where_seated":
		return (str(words["where_seated"]).format({"mail_from": mail_from}) + ("" if idle else " " + ("Then press" + line.trim_prefix("Press") if line.begins_with("Press Esc") else line))).strip_edges()
	var said: String = str(words["where_first" if idle and key == "where" else "say" if key == "ask" else key]).format({"mail_from": mail_from})
	return said + " " + line if idle and key == "where" else (line + " " + said).strip_edges()


## The same words for somebody who has the list of mails in front of them already: which mail to click, and not how to get to Mail.
static func in_open_mail(line: String) -> String:
	line = RegEx.create_from_string("Click Mail to read ([^.]+)\\.").sub(line, "Click $1 in the list.", true)
	line = line.replace("Click Mail to open it.", "Click it in the list to open it.").replace("Click Mail and read ", "Read ")
	return line.replace("Click Mail, and click ", "Click ").replace("Open Mail and click it.", "Click it in the list.").replace("Open Mail and click ", "Click ")


## How many evenings something has happened on, in this stage.
static func turn(state: Dictionary) -> int:
	var days: Dictionary = {}
	for log: String in ["trips", "mails"]:
		for entry: Dictionary in state["firm"]["clinic"][log]:
			days[int(entry["day"])] = true
	return days.size()


## What Jocke reads back when he has typed in a rule on the phone, from "rule" in the reply: exactly what stands
## there now, right or wrong.
static func read_back(state: Dictionary, reply: Dictionary) -> String:
	var words: Dictionary = _data()["read_back"]
	var rule: Dictionary = reply["rule"]
	var blocks: bool = str(rule["action"]) == FirewallRule.BLOCK
	var values_now: Dictionary = {"no": 1, "action": words[str(rule["action"])], "proto": str(rule["proto"]).to_upper() if str(rule["proto"]) != FirewallRule.ANY else str(words["any_proto"]),
			"port": str(words["port"]).format({"port": rule["port"]}) if int(rule["port"]) > 0 else str(words["all_ports"]),
			"from": str(words["anybody"]) if str(rule["from"]) == FirewallRule.ANY else str(rule["from"]), "to": str(rule["to_ip"])}
	values_now["no"] = rule_number(state, int(reply["rule_id"]))
	if int(rule["to_port"]) > 0:
		values_now["to"] = "%s, %s" % [values_now["to"], str(words["port"]).format({"port": rule["to_port"]})]
	var out: String = str(words["blocked" if blocks else "allowed"]).format(values_now)
	if int(rule["outside"]) == 2:
		out += " " + str(words["second"])
	# He either asks for a change or says that it can be tried, and not both.
	out += " " + (str(words["everybody"]).format(GuideSites.values(state, "")) if lets_in_everybody(state, int(values_now["no"])) else str(words["end"]))
	return out + (" " + str(reply["text"]) if str(reply.get("text", "")) != "" else "")


## True when it is the rule with this number that opens the server's own page to anybody.
static func lets_in_everybody(state: Dictionary, rule_no: int) -> bool:
	var office: Dictionary = state["firm"]["office"]
	return str(office["open_to"]) == "everybody" and int(office["open_no"]) == rule_no


## The number a rule has in the list now, from 1.
static func rule_number(state: Dictionary, rule_id: int) -> int:
	var rules: Array = state["devices"][DictateRuleCommand.ROUTER]["rules"]
	for at: int in rules.size():
		if int(rules[at]["id"]) == rule_id:
			return at + 1
	return 1


## One step further each time he is asked: the first, second or third hint, or "ask" when there are none.
static func hint(state: Dictionary, isp: Dictionary, step_id: String, asked: int) -> String:
	var words: Dictionary = _data()["steps"][step_id]
	var hints: Array = words.get("hints", [])
	for other: String in _others(state, step_id):
		if words.has(other + "hints"):
			hints = words[other + "hints"]
			break
	if step_id == "keep_apart_switch" and not _is_plain_switch(state):
		hints = hints.slice(0, 1)
	if step_id in ["zeb_on_phone", "zeb_his_drawing"]:
		# What is wrong now goes before what there is to find out, and nothing is asked for that he has told already.
		var call: Dictionary = GuideZeb.of(state)["call"]
		var now: Dictionary = words.get(str(call["id"]) + "_now", {})
		if now.has(str(call["hint"]["key"])):
			hints = [now[str(call["hint"]["key"])]]
		asked = maxi(asked, int(call["hint"]["skip"]))
	if hints.is_empty():
		return step(state, isp, step_id, "ask")
	return _by_the_door_here(state, fill(str(hints[clampi(asked, 0, hints.size() - 1)]), values(state, isp, step_id)))


static func _is_plain_switch(state: Dictionary) -> bool:
	return str(SiteTalk.first_reach(state["firm"]["clinic"]).get("through", "")) in ["k_desk", "k_switch"]


static func note(state: Dictionary, isp: Dictionary, step_id: String) -> PackedStringArray:
	var values_now: Dictionary = values(state, isp, step_id)
	if step_id == "keep_apart_same_numbers":
		if not values_now.has("change"):
			return PackedStringArray()  # it was put right this moment
		values_now["router"] = values_now["change"]
	if step_id in ["mend", "mend_left"]:
		# Only for somebody who has begun to type addresses in.
		var typed: PackedStringArray = PackedStringArray()
		for pair: Array in [["k_rec", "mend_typed_rec"], ["k_card", "mend_typed_card"]]:
			if types_addresses(state):
				typed.append(str(_data()["notes"][pair[1]]))
		return typed
	if step_id == "read_contract":
		return PackedStringArray()
	if step_id == "errand_tomas" and int(GuideErrands.rule_in_the_way(state).get("good", 0)) > 0:
		return PackedStringArray()  # his rule is there, so nothing has to be typed in
	if step_id == "errand_ingegerd" and PerDoor.is_open_to_all(state):
		return PackedStringArray()  # a rule has to be made narrower, or go
	var per_stands: String = str(PerDoor.in_the_way(state).get("do", "")) if step_id == "errand_ingegerd" else ""
	if per_stands == "hidden":
		return PackedStringArray()  # his rule only has to be moved
	if per_stands == "port":
		step_id = "errand_ingegerd_port"
	if step_id == "office_server_stopped" and not OfficeWay.is_about_rule(state["firm"]["office"]["way"]):
		return PackedStringArray()  # nothing has to be typed in for a cable
	var place: String = str({"office_server_here": "office_server", "office_server_there": "office_server_try"}.get(step_id, step_id))
	return fill(str((_data()["notes"] as Dictionary).get(place, "")), values_now).split("\n\n", false)


## True when an address is being typed in by hand on the reception's computer or the card machine, or has been.
## The screen notes that somebody has begun with NoteSeenCommand("typing_k_rec") or ("typing_k_card").
static func types_addresses(state: Dictionary) -> bool:
	return ["k_rec", "k_card"].any(func(id: String) -> bool:
		return (state["firm"]["seen"] as Dictionary).has("typing_" + id) or not bool(state["devices"][id]["auto"]))


static func values(state: Dictionary, isp: Dictionary, step_id: String) -> Dictionary:
	var out: Dictionary = GuideSites.values(state, step_id)
	out.merge({"known": (state["firm"]["known"] as Dictionary).get("title", ""), "known_check": (state["firm"]["known"] as Dictionary).get("check", "")})
	var way: Dictionary = (state["firm"]["office"] as Dictionary).get("way", {})
	if step_id == "office_server_stopped" and not way.is_empty():
		var words: Dictionary = _data()["office_way"][str(way["id"])]
		out["way"] = fill(str(words["what"]), out)
		out["way_do"] = fill(str(words["do"]), out)
		out["way_go"] = str(_data()["office_way"]["go"]) if GuideSites.is_away(state) else ""
	if step_id == "waits_elsewhere":
		var waits: Dictionary = _data()["waits"]
		var next: String = GuideSites.waiting_elsewhere(state)
		if GuideSites.has_been_told(state, next):
			next += "_been"
		var his: String = str((_data()["waits_said"] as Dictionary).get(next, ""))
		if waits.has(next + "_been") and GuideSites.has_been_at_office_today(state):
			next += "_been"
		var by_place: String = str(GuideSites.targets(state, step_id)["place"])
		out["waits"] = GuideCare.waits(next) if GuideCare.waits(next) != "" else str(waits.get(next, waits[by_place]))
		out["waits_said"] = his if his != "" else str(out["waits"])  # Jocke does not speak of himself by name
	out.merge(GuideZeb.values(state))
	if out.has("paid"):
		out["paid"] = PaperTheme.kr(int(out["paid"]))
	if step_id in ["quiet_garage", "quiet_office"] and not (state["firm"]["months"] as Array).is_empty():
		var last: Dictionary = (state["firm"]["months"] as Array)[-1]
		out.merge({"month": str(last["month"]), "month_in": PaperTheme.kr(int(last["in"])), "month_out": PaperTheme.kr(int(last["out"])),
				"month_left": PaperTheme.kr(absi(int(last["in"]) - int(last["out"]))), "account": PaperTheme.kr(int(state["firm"]["money"]))}, true)
	out["way_home"] = CalendarSheet.way_home(state["firm"])
	var rest: Dictionary = state["firm"].get("rest", {})
	if step_id in ["wait_eva", "wait_meter"] and str(rest.get("text", "")) == str(out["date"]) and bool(rest.get("known", true)):
		out["way_home"] = str(OutWork.read_file(OutWork.CARDS_PATH)["way_home"]["then"])  # he has just said the date
	if step_id == "wait_month":
		out["known"] = dates_we_have(state)
	out.merge({"address": str((state["firm"]["office"] as Dictionary).get("ip", "")), "mask": str(isp.get("mask", "")), "gateway": str(isp.get("gateway", "")), "dns": str(isp.get("dns", "")),
			"each_month": PaperTheme.kr(absi(int((state["firm"]["office"] as Dictionary).get("each_month", 0))))})
	return out


## What there is a date for until the month is added up, and that too: "the new electricity meter at the clinic on Monday
## 2 June and the month's page on Wednesday 25 June". What nobody has told us about is not here.
static func dates_we_have(state: Dictionary) -> String:
	var words: Dictionary = _data()["known"]
	var clinic: Dictionary = state["firm"]["clinic"]
	var month_day: int = int(state["firm"]["office"]["month_day"])
	var out: PackedStringArray = PackedStringArray()
	if str(clinic["meter"]) == "coming" and int(clinic["meter_day"]) <= month_day:
		out.append(str(words["meter"]).format({"date": GameDate.of(int(clinic["meter_day"]))["text"]}))
	out.append(str(words["month"]).format({"date": GameDate.of(month_day)["text"]}))
	return str(words["and"]).join(out)


## Where it stopped, when that is in another place. The place is said first, so the name of the box does not say it again.
static func stopped_in(site: String, device_id: String, label: String) -> String:
	var words: Dictionary = OutWork.read_file(OutWork.CARDS_PATH)
	return str(words["stopped_in"][site]).format({"device": str((words["short_names"] as Dictionary).get(device_id, DeviceNames.in_text(label)))})


## A name that begins a sentence gets a capital letter.
static func fill(text: String, filled: Dictionary) -> String:
	for key: String in NAMES:
		var value: String = str(filled.get(key, ""))
		var hole: String = "{" + key + "}"
		for before: String in [". ", "? ", "\n\n"]:
			text = text.replace(before + hole, before + value.left(1).to_upper() + value.substr(1))
		if text.begins_with(hole):
			text = value.left(1).to_upper() + value.substr(1) + text.substr(hole.length())
	return text.format(filled)


## True when there is a mail to read before this step makes sense.
static func is_unread(state: Dictionary, step_id: String) -> bool:
	if step_id == "go_school":
		return ((state["firm"].get("school", {}) as Dictionary).get("mails", []) as Array).any(func(mail: Dictionary) -> bool:
			return not (state["firm"]["seen"] as Dictionary).has("mail_%s_%d" % [mail["id"], int(mail["day"])]))
	var ids: Array = ["gittan_room"] if step_id == "go_office" else Array(OutWork.ASKS) if step_id == "offer" else []
	return (state["firm"]["clinic"]["mails"] as Array).any(func(mail: Dictionary) -> bool:
		return ids.has(str(mail["id"])) and not (state["firm"]["seen"] as Dictionary).has("mail_" + str(mail["id"])))


## Things he says once, when they are so: the names of the texts, without those that have been said. The game
## says one and notes it with NoteSeenCommand("remark_" + name).
static func remarks(state: Dictionary) -> Array[String]:
	var firm: Dictionary = state["firm"]
	var clinic: Dictionary = firm["clinic"]
	var office: Dictionary = firm["office"]
	var stage: int = ClinicJob.STATES.find(str(clinic["state"]))
	var today: int = int(firm["day"])
	var due: Array[String] = []
	if stage < ClinicJob.STATES.find("called"):
		return due
	var devices: Dictionary = state["devices"]
	var fresh: bool = int(clinic["day"]) == today
	if (clinic["looked"] as Array).has("k_rec") and not (clinic["looked"] as Array).has("k_treat") and str(clinic["state"]) in ["called", "seen"]:
		due.append("rec_seen_first")
	if (clinic["cut"] as Array).any(func(entry: Dictionary) -> bool: return int(entry["day"]) == today and str(entry["thing"]) != "guest_out" and int(entry.get("told", -1)) != today):
		due.append("cut_first")
	if str(clinic["state"]) in ["called", "seen"] and types_addresses(state):
		due.append("xray_taken")
	if str(clinic["state"]) == "mended" and fresh:
		if not OutWork.is_ok(clinic, "guest_out"):
			due.append("guest_off")
		if not bool(devices["k_rec"]["auto"]) and not bool(devices["k_card"]["auto"]) and _hands_out(devices[OutWork.AIR]):
			due.append("typed_addresses")
	if str(clinic["state"]) == "agreed":
		due.append("price_nothing" if cost(clinic) == 0 else "price_boxes")
	if str(clinic["state"]) == "apart" and fresh:
		due.append("xray_open")
		if Ip.is_private(Ip.parse(str(devices["k_router"]["wan"]["ip"]))):
			due.append("two_routers")
	if str(clinic["meter"]) == "mended" and not bool(devices[OutWork.AIR]["unsaved"]):
		due.append("meter_mended")
	if str(office["state"]) == "offered" and (firm["seen"] as Dictionary).has("paper_gittan") and int(office["each_month"]) < 0:
		due.append("room_minus")
	# What he says about the room he only says in the room.
	if str(state["place"]["at"]) == OutWork.OFFICE and SiteTalk.is_jocke_beside(state):
		if not bool(office["light"]):
			due.append("room_dark")
		if str(office["desk"]) != "" and (office.get("desk_left", []) as Array).is_empty():
			due.append("desk_" + str(office["desk"]))
		if bool(office["hood"]["on"]) and int(office["hood"]["hours"]) >= 1 and not SiteTalk.is_micke_seated(state):
			due.append("hood_left_on")
	if bool(office["reached"]) and str(office["open_to"]) != "":
		due.append("office_open_still" if str(office["open_to"]) == "everybody" and int(office["own_no"]) > 0 else "office_open_" + str(office["open_to"]))
		if str(office["open_to"]) == "us" and not bool(office["fixed"]):
			due.append("office_plan_changes")
	if str(state["place"]["at"]) == SchoolDay.SITE and _lends_shorter(state):
		due.append("lease_shorter")
	if str(state["place"]["at"]) == MillWork.MILL and MillGuide.after_cut(state) != "":
		due.append(MillGuide.after_cut(state))
	if MillGuide.has_waited(state):
		due.append("rolf_waited")
	if MillGuide.left_behind(state) != "":
		due.append(MillGuide.left_behind(state))
	var elsewhere: bool = str(state["place"]["at"]) != OutWork.CLINIC
	return due.filter(func(id: String) -> bool: return not (firm["seen"] as Dictionary).has("remark_" + id) and not (elsewhere and AT_THE_CLINIC.has(id)))


## The school's box lends for a shorter time than it did when the player came there.
static func _lends_shorter(state: Dictionary) -> bool:
	var minutes: int = int(((state["devices"]["s_box"]["nets"] as Array)[0] as Dictionary)["dhcp"].get("minutes", 0))
	for facts: Dictionary in OutWork.read_file("res://data/sites.json")[SchoolDay.SITE]["devices"]:
		if str(facts["id"]) == "s_box":
			return minutes > 0 and minutes < int(facts["lan"]["dhcp"]["minutes"])
	return false


static func remark(state: Dictionary, isp: Dictionary, id: String) -> String:
	var values_now: Dictionary = values(state, isp, "")
	var spent: int = cost(state["firm"]["clinic"])
	values_now.merge({"page_no": state["firm"]["office"].get("open_no", 0), "page_own": state["firm"]["office"].get("own_no", 0)}, true)
	values_now.merge({"cost": PaperTheme.kr(spent), "left": PaperTheme.kr(int(OutWork.value(OutWork.CLINIC, "job")) - spent)}, true)
	return fill(str(_data()["remarks"][id]), values_now)


## What we pay for what goes with the offer.
static func cost(clinic: Dictionary) -> int:
	var sum: int = 0
	for item: String in clinic["brings"]:
		sum += price(item)
	return sum


static func price(item_id: String) -> int:
	for item: Dictionary in OutWork.read_file("res://data/shop.json")["items"]:
		if str(item["id"]) == item_id:
			return int(item.get("price", 0))
	return 0


static func _hands_out(router: Dictionary) -> bool:
	return (router.get("nets", []) as Array).any(func(net: Dictionary) -> bool: return bool((net.get("dhcp", {}) as Dictionary).get("on", false)))


static func _data() -> Dictionary:
	return OutWork.read_file(OutWork.STEPS_PATH)
