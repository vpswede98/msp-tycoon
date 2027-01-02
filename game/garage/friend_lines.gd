class_name FriendLines
extends RefCounted
## What Jocke says and what stands on the step card, with the values of this garage filled
## in. Made from the state and data/friend.json. It needs no scene and keeps nothing.

const ROUTER := "router5"
const SERVER := "server"
const OLD_ROUTER := "router"

var _state: Dictionary
var _friend_data: Dictionary
var _isp: Dictionary
var _letters: Dictionary
var _failed: Dictionary


## Whoever has set up three customers has done all of it by hand. In these jobs the card says what
## has to be reached and what is new in it, and not every click.
const KNOWN_WORK: PackedStringArray = ["tomas_work", "ingegerd_work", "micke_more", "tomas_moved", "net_order", "tomas_invoice", "ingegerd_invoice"]

## What can be left to do for a customer: every answer part_of() has.
const PARTS: PackedStringArray = ["machine", "owner", "small", "same", "same_pc", "same_server", "off", "door", "door_change", "door_remove",
		"door_open", "door_move", "second", "name", "name_failed", "ask", "ask_failed"]

## GB. With less than this free, nobody else gets a machine on the server.
const SMALL_DISK := 5
## Those a task can begin with.
const NAMES: PackedStringArray = ["Agneta", "Birgitta", "Eva", "Gittan", "Ingegerd", "Jocke", "Micke", "Per", "Rolf", "Stellan", "Tomas", "Zeb"]

var in_full: bool = false   ## every click, for whoever has asked for it or is stuck


## `failed` is what stopped each customer the last time they tried, for as long as nothing has been
## changed since: {"gittan": "Nothing answers at 192.168.1.31"}.
func _init(state: Dictionary, friend_data: Dictionary, isp: Dictionary, letters: Dictionary, failed: Dictionary = {}) -> void:
	_state = state
	_failed = failed
	_friend_data = friend_data
	_isp = isp
	_letters = letters


## One line for a step: "say", "ask", "task" or "where".
func step(step_id: String, key: String) -> String:
	if GuideSites.owns(step_id):
		var line: String = SiteLines.step(_state, _isp, step_id, key)
		return line.replace("{job}", _job_elsewhere()) if step_id == "waits_elsewhere" else line
	if GuideCare.owns(step_id):
		return str(GuideCare.texts(_state, step_id).get(key, "")) if GuideCare.PARTS.has(key) else ""
	if key == "where":
		# A cable that is already out, or in the hand, is not pulled out first.
		var target: Dictionary = Guide.targets(_state)
		if str(target["kind"]) == "cable" and not bool(target.get("pull", false)):
			var loose: String = step(step_id, "where_loose")
			if loose != "":
				return loose
	if step_id == "night_reach" and not (_firm()["known"] as Dictionary).is_empty() and key in ["say", "ask", "where"]:
		return str(_friend_data["online"]["night_reach"]["known_" + key]).format({"known": _firm()["known"]["title"], "known_check": _firm()["known"]["check"]})
	if not Guide.is_online(step_id):
		return str((_friend_data["steps"][words_key(step_id)] as Dictionary).get(key, "")).format(_values(step_id))
	var values: Dictionary = _values(step_id)
	var who: String = customer_of(step_id)
	var part: String = part_of(step_id)
	if part != "" and key == "ask":
		return hint_of(who, part)
	if part != "" and key in ["task", "where"]:
		# The card goes from the machine to the rule to the mail, as each of them is done.
		var work: Dictionary = _friend_data["work"]
		return _words_in(work.get(who + "_" + part, work.get(part, {})) as Dictionary, step_id, key).format(values)
	return _words_in((_friend_data.get("online", {}) as Dictionary).get(words_key(step_id), {}) as Dictionary, step_id, key).format(values)


## What waits for the player in another place, as its own card there names it: "write the invoice to Rolf". For all that has no sentence of its
## own under "waits" in data/site_steps.json.
func _job_elsewhere() -> String:
	var there := FriendLines.new(GuideSites.seen_from_garage(_state), _friend_data, _isp, _letters, _failed)
	var job: String = there.step(GuideSites.waiting_elsewhere(_state), "task").trim_suffix(".")
	return within(job)


## A task as it stands inside a sentence. What begins with a name keeps its first letter, and so does PC-1 or NAT.
static func within(task: String) -> String:
	var first: String = task.get_slice(" ", 0).get_slice("'", 0)
	if NAMES.has(first) or first.length() > 1 and first == first.to_upper():
		return task
	return task.left(1).to_lower() + task.substr(1)


func _words_in(entry: Dictionary, step_id: String, key: String) -> String:
	if key == "where" and not in_full and KNOWN_WORK.has(step_id) and entry.has("brief"):
		return str(entry["brief"])
	if key == "task" and not in_full and KNOWN_WORK.has(step_id) and entry.has("brief_task"):
		return str(entry["brief_task"])
	if key == "say" and entry.has("full_say") and int(_state["devices"][SERVER]["disk"]["free"]) < SMALL_DISK:
		return str(entry["full_say"])
	return str(entry.get(key, ""))


## What Jocke says about one part of the work for a customer.
func hint_of(who: String, part: String) -> String:
	var hints: Dictionary = _friend_data["hints"]
	return str(hints.get(who + "_" + part, hints.get(part, ""))).format(_values(who + "_work").merged(customer_values(who), true))


## What a part of the work is about, said once when it begins. "" when the short of it is enough.
func explained(step_id: String, part: String) -> String:
	var who: String = customer_of(step_id) if Guide.is_online(step_id) else ""
	if who == "":
		return ""
	return str((_friend_data["parts"] as Dictionary).get(who + "_" + part, "")).format(_values(step_id).merged({"leads_to": Guide.name_leads_to(_state, who)}))


## A rule that opens every port: whose machine it is, and what to do so that they still get in. "" when
## there is none.
func wide_open() -> String:
	var rules: Array = _state["devices"][ROUTER].get("rules", [])
	var words: Dictionary = _friend_data["wide_open"]
	for place: int in rules.size():
		var rule: Dictionary = rules[place]
		if str(rule["action"]) != FirewallRule.ALLOW or int(rule["port"]) != 0 or str(rule["from"]) != FirewallRule.ANY \
				or not FirewallRule.hidden_by(rules, place).is_empty():
			continue
		if int(rule["outside"]) == 2 and Guide.own_addresses(_state)[1] == "":
			continue
		var who: String = ""
		for machine: Dictionary in Guide.all_machines(_state):
			if str(machine["ip"]) == str(rule["to_ip"]):
				who = str(machine["customer"])
		var values: Dictionary = {"no": place + 1, "to_ip": rule["to_ip"]}
		if who == "":
			return str(words["nobody"]).format(values)
		values.merge(customer_values(who))
		values["own"] = str((words["own"] as Dictionary)[who])
		var home: String = str(_firm()["customers"][who]["home"])
		var others: Array = rules.filter(func(other: Dictionary) -> bool:
			return other != rule and str(other["action"]) == FirewallRule.ALLOW and str(other["to_ip"]) == str(rule["to_ip"]))
		var doors: Array = _firm()["customers"][who]["doors"]
		var has_all: bool = doors.all(func(door: Dictionary) -> bool:
			return not FirewallRule.deciding(others, home, int(rule["outside"]), str(door["proto"]), int(door["port"])).is_empty())
		values["advice"] = str(words["remove" if has_all else "change" if doors.size() == 1 else "add"]).format(values)
		return online("wide_open", "say", values)
	return ""


## What he says the morning after about money that nobody else mentions: Zeb's first invoice, and a month
## where more went out than came in. The step has its own words when it is about that page.
func after_days(reply: Dictionary, zeb_owes: bool) -> String:
	var remarks: Dictionary = _friend_data["remarks"]
	var out := PackedStringArray()
	var events: Array = reply.get("events", [])
	if zeb_owes and events.any(func(event: Dictionary) -> bool: return str(event["type"]) == "paid" and str(event.get("customer", "")) == "zeb"):
		out.append(str(remarks["zeb_paid"]))
	var closed: bool = events.any(func(event: Dictionary) -> bool: return str(event["type"]) == "month_closed")
	if closed and not Guide.step(_state) in ["month_page", "month_red"]:
		var month: Dictionary = Guide.month_page_values(_state)
		var first: Array = events.filter(func(event: Dictionary) -> bool: return str(event["type"]) == "salary" and bool(event["first"]))
		if not first.is_empty():
			var left: int = int(month["in"]) - int(month["out"])
			var how: String = "short" if left < 0 else "little" if left < int(first[0]["amount"]) else "well"
			out.append(str(remarks["first_pay_" + how]).format(month.merged({"who": CareLines.called(str(first[0]["who"]))})))
		elif int(month["in"]) < int(month["out"]) and (month["unpaid"] as Array).is_empty():
			out.append(str(remarks["month_short"]).format(month))
	return " ".join(out)


## Which part of the work this step is at: what Guide.hint() says, with what is to be done to a rule
## that is there already ("door_change", "door_remove", "door_open", "door_move"), and "ask_failed"
## when they have tried and nothing has been changed since. "" when the step's own words will do.
func part_of(step_id: String) -> String:
	var who: String = customer_of(step_id) if Guide.is_online(step_id) else ""
	if step_id == "ask_micke" or step_id in ["trouble", "address_try", "address_moved", "address_stays"] and words_key(step_id) in ["trouble", "address_try"]:
		return "ask_failed" if _failed.has(who) else ""
	if who == "" or not (step_id.ends_with("_work") or step_id in ["open_door", "micke_more", "tomas_moved"]) or words_key(step_id) == "mail_first":
		return ""
	var part: String = "door" if step_id == "open_door" else Guide.hint(_state, who)
	if part == "door":
		var what: String = str(Guide.rule_advice(_state, who).get("do", "add"))
		if step_id == "tomas_moved" and what == "change" or step_id == "open_door" and what == "add":
			return ""
		return "door" if what == "add" else "door_" + what
	if part == "same":
		return {"pc1": "same_pc", SERVER: "same_server"}.get(Guide.locked_out_by(_state, who), "same")
	if step_id == "micke_more" and part == "small":
		return ""
	if part == "ask" and _failed.has(who):
		return "ask_failed"
	if part == "name" and _failed.has(who) and _letters[who].has("customer"):
		return "name_failed"
	return part


## The yellow note: what has to be typed in or looked for in this step and nothing else, as
## blocks of lines. Empty when the step needs none. While a customer is set up it follows
## the work: first the machine, then the rule, then the name.
func note(step_id: String) -> PackedStringArray:
	if GuideSites.owns(step_id):
		var its: PackedStringArray = SiteLines.note(_state, _isp, step_id)
		return its if not its.is_empty() else GuideCare.note_under(_state, step_id).split("\n\n", false)
	if GuideCare.owns(step_id):
		return str(GuideCare.texts(_state, step_id)["note"]).split("\n\n", false)
	var notes: Dictionary = _friend_data["notes"]
	var text: String = str(notes.get(words_key(step_id).trim_suffix("_next") if Guide.is_online(step_id) else words_key(step_id), ""))
	var who: String = customer_of(step_id) if Guide.is_online(step_id) else ""
	var part: String = part_of(step_id)
	if part != "":
		text = str(notes.get(who + "_" + part, notes.get("work_" + part, "")))
		if not in_full and KNOWN_WORK.has(step_id):
			# What the mail and the machine say, and not what follows from it.
			text = str(notes.get("%s_%s_brief" % [who, part], text))
	if part == "door_change":
		text = "rule {rule_no}\n" + str(notes.get(who + "_door", notes["work_door"]))
	return text.format(_values(step_id)).split("\n\n", false)


## He says it differently for a plan with its own numbers and one without.
func words_key(step_id: String) -> String:
	if step_id in ["night_hold", "night_others"]:
		return "night_silent_hold"  # another thing to do, so he begins again
	if GuideCareC3.SILENT.has(step_id):
		return "lamp_silent"
	if GuideCareC2.SILENT.has(step_id):
		return "night_silent"  # it is one card to the player, so he goes on with his second question
	if GuideCare.owns(step_id):
		# He begins again when something else about it has become true.
		return "/".join(PackedStringArray([step_id]) + PackedStringArray(GuideCare.variants(_state, step_id)))
	var words_key: String = Guide.words_key(step_id)
	if step_id == "address_pc1" and bool((_state["jobs"] as Array)[0]):
		return "address_pc1_again"
	if step_id == "same_address_pc1" and _state["devices"]["pc1"]["ports"]["eth0"]["mask"] != _state["devices"]["pc2"]["ports"]["eth0"]["mask"]:
		return "same_address_and_mask_pc1"
	if step_id == "wrong_mask_pc1" and Guide.is_all_wrong(_state):
		return "wrong_address_and_mask_pc1"
	if step_id == "pc1_too_wide" and Guide.is_only_mask_wide(_state):
		return "pc1_mask_too_wide"
	if step_id == "gateway_pc1" and str(_state["devices"]["pc1"].get("gateway", "")) != "":
		return "gateway_pc1_wrong"
	if step_id == "cable_server" and bool(_state["devices"][SERVER]["ports"]["eth0"]["link"]):
		return "cable_server_small"
	if step_id == "cable_pc2_back":
		var his_peer: String = str(_state["devices"]["pc2"]["ports"]["eth0"]["peer"])
		if his_peer.begins_with("switch8/"):
			return "cable_pc2_small"
		if not his_peer.begins_with("router/"):
			return "cable_pc2_loose"
	if step_id == "ping_name_again" and not (_firm()["seen"] as Dictionary).has("no_dns"):
		return "ping_name_first"  # the name server was typed in before anybody had asked for a name
	if step_id == "router_full" and str(_firm()["fibre"]["state"]) == "ordered":
		return "order_router"
	if step_id == "wait_fibre" and str(Guide.bought(_state, ["r5", "r5g"]).get("state", "ordered")) != "ordered":
		return "wait_fibre_box"
	if step_id == "place_router" and int(Guide.bought(_state, ["r5", "r5g"]).get("arrive_day", 0)) <= int(_firm()["fibre"]["install_day"]):
		return "place_router_first"
	if step_id == "router_full" and not (bool(_state["devices"][OLD_ROUTER]["ports"]["eth0"]["link"]) and bool(_state["devices"][OLD_ROUTER]["ports"]["eth1"]["link"])):
		return "router_too_simple"
	if step_id == "address_router" and Guide.is_other_way_round(_state) and not str(_state["devices"]["pc2"]["ports"]["eth0"]["peer"]).begins_with("router/"):
		return "address_router_other"
	if step_id == "first_done" and Guide.waits_for_stamp(_state):
		return "first_stamp"
	if step_id == "cable_lan" and not bool(Guide.targets(_state).get("pull", false)):
		return "cable_lan_new"
	if step_id == "cable_wan" and fibre_socket() != "":
		return "cable_wan_other"
	if step_id in ["router_inside", "router_still_factory"] and str(_state["devices"][ROUTER]["lan"]["ip"]) == str(_state["devices"]["pc1"]["ports"]["eth0"]["ip"]):
		return "router_same_address"
	if step_id == "nat_off" and not bool(_firm()["online"][2]):
		return "nat_off_first"
	if step_id == "nat_on" and not bool(_state["devices"][ROUTER]["nat"]) and (_firm()["seen"] as Dictionary).has("ping_out"):
		return "nat_on_only"
	if step_id in ["nat_off", "nat_on"] and str(Guide.targets(_state)["kind"]) == "pc":
		return step_id + "_ping"  # the switch is right already
	if step_id in ["router_internet", "internet_wrong"]:
		return words_key + ("_fixed" if bool(_firm()["fibre"]["fixed"]) else "_auto")
	if step_id == "net_router" and str(Guide.net_values(_state)["early"]) != "":
		return "net_router_early"
	if step_id == "gittan_second" and Guide.has_wrong_second(_state):
		return "gittan_second_wrong"
	# The trouble can be over before the step has been changed: then nobody is left to ask about.
	if step_id in ["address_moved", "address_stays"] and customer_of(step_id) != "":
		var person: Dictionary = _firm()["customers"][customer_of(step_id)]
		if Guide.own_addresses(_state).has(str(person["name_ip"])):
			return "address_try"
		if step_id == "address_moved" and str(_firm()["fibre"].get("next_plan", "")) != "":
			return "address_waits"
	if step_id == "month_page":
		var about: String = str(Guide.month_page_values(_state)["about"])
		return "month_page" + ("" if about == "up" else "_" + about)
	if step_id == "night_plugs" and int(_firm()["night"]["outlet"]) == 0:
		return "night_plugs_lead"
	if step_id == "night_tell" and int(_firm()["night"].get("calls", 0)) > 0:
		return "night_tell_again"
	if step_id == "night_needed":
		return "night_needed" + ("" if bool(_firm()["night"]["running"]) else "_before") \
				+ ("" if (Guide.night_values(_state)["take_out"] as Array).is_empty() else "_full")
	if Guide.is_idle(step_id) and not step_id in ["stop_tonight", "keep_on"] and Guide.is_wall_done(_state):
		return "net_over"
	if Guide.unread_first(_state, step_id) != "":
		return "mail_first"
	if step_id == "stop_tonight" and str((_firm()["stop"] as Dictionary).get("hands", "")) == Upkeep.STARTED:
		return "stop_started_disk" if (_firm()["stop"]["what"] as Array).has("disk146") else "stop_started"
	if step_id == "ingegerd_read":
		var seen: Dictionary = _firm()["seen"]
		return "ingegerd_read_letter" if seen.has("mail_ingegerd") else "ingegerd_read_mail" if seen.has("letter_ingegerd") else step_id
	if step_id == "keep_on" and Guide.is_morning_after(_state):
		return "keep_on_after"
	if step_id == "box_here" and str(Guide.box_today(_state).get("item", "")) == "s8" and str(_firm()["net"]["state"]) in ["fitted", "done"]:
		return "box_here_s8"
	if step_id == "box_here" and str(Guide.box_today(_state).get("item", "")) == GuideCareC3.ITEM:
		return "box_here_g240"
	if step_id == "net_link" and str((ApartPlan.of(_state)["link"] as Dictionary).get("mode", "")) == "access":
		return "net_link_access"
	if _is_next(step_id) and (_friend_data["online"] as Dictionary).has(words_key + "_next"):
		return words_key + "_next"
	return words_key


## What the card says while a cable is in the player's hand. `held` is the port its other end is in.
## "" when the step's own words will do.
func in_hand(held: String) -> String:
	var words: Dictionary = _friend_data["hand"]
	var from: String = _end_name(held, 0)
	var target: Dictionary = Guide.held_target(_state, held)
	if target.is_empty():
		var asked: Dictionary = Guide.targets(_state)
		var is_wanted: bool = str(asked["kind"]) == "cable" and not (asked["to"] as Array).is_empty()
		# This one mends nothing, but something is without its cable, so he does not say that nothing is needed.
		var key: String = "other" if is_wanted else "missing" if not Guide.missing_links(_state).is_empty() else "away"
		return str(words[key]).format({"from": from})
	var goals: Array = target["to"] if (target["from"] as Array).has(held) else target["from"]
	if goals.is_empty():
		return str(words["away"]).format({"from": from})
	var is_group: bool = goals.size() > 1 and str(goals[0]).begins_with("switch/")
	var to: String = str(words["any"]) if is_group else _end_name(str(goals[0]), 1)
	if Guide.is_spare_cable(_state, target):
		return str(GuideCareC3.file()["hand"]["spare"]).format({"from": from, "to": to})
	if goals.size() > 1 and str(goals[0]).begins_with(Hosting.SECOND + "/"):
		return str(GuideCareC3.file()["hand"]["either"]).format({"from": from})
	return str(words["goes"]).format({"from": from, "to": to})


## One end of a cable, as the card names it: 0 for where it comes from, 1 for the socket to click.
func _end_name(port_id: String, which: int) -> String:
	var id: String = port_id.get_slice("/", 0)
	var port: String = port_id.get_slice("/", 1)
	var is_new: bool = not bool(_firm()["online"][3])
	if id == ROUTER:
		return ("the port marked INTERNET" if port == "wan" else ("port %s" if is_new else "LAN %s") % port.trim_prefix("lan")) + (" on the new router" if is_new else " on the router")
	if id == OLD_ROUTER:
		return port.to_upper().replace("ETH", "ETH ") + (" on the old router" if bool(_state["devices"][ROUTER].get("present", false)) else " on the router")
	if id.begins_with("switch"):
		return "port %s on the %s" % [port, "switch" if id == "switch" else "small switch"]
	if id == Hosting.SECOND:
		return str(GuideCareC3.file()["hand"]["end"]).format({"no": port.trim_prefix("eth").to_int() + 1})
	if (_friend_data["hand"]["ends"] as Dictionary).has(id):
		return str((_friend_data["hand"]["ends"][id] as Array)[which])
	# Out in town every device is called what it is called in the rest of the story.
	var device: Dictionary = _state["devices"][id]
	var names: Dictionary = OutWork.read_file(OutWork.STEPS_PATH)["names"]
	var label: String = str((device.get("labels", {}) as Dictionary).get(port, "port " + port))
	return "%s on %s" % ["the " + label if label.contains(" port") else "the port marked INTERNET" if port == "wan" else label, str(names.get(id, device["name"]))]


## What he says to a ping that was answered. It is only praise when it is what it should be.
func answered(ping: Dictionary, device_id: String) -> String:
	var odd: Dictionary = Guide.odd_answer(_state, ping, device_id)
	var about: String = str(odd["about"])
	if about == "":
		return str(_friend_data["ping"]["OK"])
	var values: Dictionary = {"ip": str(ping["resolved"]) if str(ping.get("resolved", "")) != "" else str(ping["target"])}
	if str(odd["who"]) != "":
		values.merge(customer_values(str(odd["who"])))
		if about == "name_wrong" and str(values["at"]) == "":
			about = "name_router"
	return str(_friend_data["odd"][about]).format(values)


## The socket on the new router that the fibre box's cable is in when it is the wrong one: "LAN 2".
func fibre_socket() -> String:
	var peer: String = str((_state["devices"]["fibre"]["ports"]["lan"] as Dictionary).get("peer", ""))
	return "LAN " + peer.trim_prefix(ROUTER + "/lan") if peer.begins_with(ROUTER + "/lan") else ""


## True when he has explained this step already and it only goes on with the next machine,
## the next rule or the next person.
func _is_next(step_id: String) -> bool:
	var devices: Dictionary = _state["devices"]
	var home: Dictionary = (devices.get(SERVER, {}) as Dictionary).get("ports", {}).get("eth0", {})
	match step_id:
		"net_address":
			for raw: Variant in Guide.all_machines(_state):
				if _is_beside(str((raw as Dictionary)["ip"]), home):
					return true
		"net_rules":
			for raw: Variant in devices[ROUTER]["rules"] as Array:
				if _is_beside(str((raw as Dictionary)["to_ip"]), home):
					return true
		"minded_read":
			var stop: Dictionary = (_firm()["stops"] as Array)[-1]
			return str((stop["minded"] as Array)[0]) != Guide.minded_by(_state)
	return false


static func _is_beside(ip: String, port: Dictionary) -> bool:
	return Ip.parse(ip) >= 0 and Ip.parse(str(port["ip"])) >= 0 and Ip.same_network(Ip.parse(ip), Ip.parse(str(port["ip"])), Ip.parse(str(port["mask"])))


func _values(step_id: String) -> Dictionary:
	var values: Dictionary = Guide.compare(_state)
	if values.is_empty():
		values = {"a": _state["devices"]["pc1"]["ports"]["eth0"].get("ip", ""), "b": _state["devices"]["pc2"]["ports"]["eth0"].get("ip", "")}
	if not Guide.is_online(step_id):
		values.merge(_bench_values())
		return values
	values.merge(isp_values(), true)
	var box: Dictionary = _state["devices"][ROUTER]
	if box.has("lan"):
		var inside: String = Guide.inside_address(_state)
		var my_mask: String = str(_state["devices"]["pc1"]["ports"]["eth0"]["mask"])
		values.merge({"inside": inside, "inside_mask": my_mask if my_mask != "" else Guide.FAR_MASK, "inside_now": str(box["lan"]["ip"]), "in_part": inside.get_basename()})
		if Guide.pc1_moves(_state):
			# The router keeps the address the player gave it, and PC-1 comes to it.
			var there: String = str(box["lan"]["ip"])
			values["in_part"] = there.get_basename()
			values["in_not"] = there.get_extension() if there.ends_with(".20") else there.get_extension() + " or 20"
	if step_id == "server_same_address":
		values["twin_is"] = {"pc1": "your PC", "pc2": "my PC"}.get(Guide.server_twin(_state), "the router")
	if step_id == "old_router_left":
		values["old_ip"] = str(_state["devices"][OLD_ROUTER]["ports"][str(Guide.targets(_state)["from"][0]).get_slice("/", 1)]["ip"])
		values["old_why"] = "Your PC has that one too" if values["old_ip"] == values["a"] else \
				("The new router has that one too" if values["old_ip"] == values.get("inside_now", "") else "The new router is getting that one")
	values["fibre_in"] = fibre_socket()
	if step_id.begins_with("net_"):
		values.merge(net_values(), true)
	if step_id == "chapter_end":
		values.merge(Guide.month_values(_state), true)
	if step_id == "month_page":
		values.merge(Guide.month_page_values(_state), true)
		var short := PackedStringArray()
		for who: String in values.get("unpaid", []) as Array:
			short.append(customer_name(_letters, who))
		values["who"] = " and ".join(short) if short.size() < 3 else "%s and %s" % [", ".join(short.slice(0, -1)), short[-1]]
	if step_id.begins_with("night_"):
		values.merge(Guide.night_values(_state), true)
		values["missing"] = str((_friend_data["night_things"] as Dictionary).get(str(values.get("needed", "")), ""))
		values["out_said"] = _named_plugs(values.get("take_out", []) as Array, false)
		values["out_tape"] = _named_plugs(values.get("take_out", []) as Array, true)
		values["customer"] = customer_name(_letters, str(values["customer"])) if str(values.get("customer", "")) != "" else ""
	if step_id.begins_with("move_") or step_id == "fit_plug":
		# The label on the switch, as he reads it: "p5" is port 5.
		var port: String = str((_firm()["stop"] as Dictionary).get("port", ""))
		var at: Dictionary = (_state["devices"] as Dictionary).get(port.get_slice("/", 0), {})
		if at.is_empty():
			values["move_port"] = "the port it was in"
		elif port.begins_with("switch"):
			values["move_port"] = "port %s on the switch" % port.get_slice("/", 1).trim_prefix("p")
		else:
			values["move_port"] = "%s on the router" % str(at["ports"][port.get_slice("/", 1)].get("label", port.get_slice("/", 1).to_upper()))
	if step_id == "box_here":
		values["item"] = str(Guide.box_today(_state).get("name", ""))
	var who: String = customer_of(step_id)
	if who != "":
		values.merge(customer_values(who), true)
	return values


## The plugs that have to come out, with what each takes: as he says it, or as it stands on the
## tape of the power strip.
func _named_plugs(things: Array, on_the_tape: bool) -> String:
	var facts := NightCall.new()
	var names := PackedStringArray()
	for thing: String in things:
		var called: String = facts.label(thing) if on_the_tape else str((_friend_data["night_things"] as Dictionary).get(thing, thing))
		names.append("%s (%d watts)" % [called, facts.watts_of(thing)])
	return " and ".join(names)


## The numbers of the first evening. What the player chose himself counts, not what was suggested.
func _bench_values() -> Dictionary:
	var near: Dictionary = _friend_data["pc2_on_switch"]
	var his: String = str(near["ip"])
	var pc1: Dictionary = _state["devices"]["pc1"]["ports"]["eth0"]
	var out: Dictionary = {"his_part": his.get_basename(), "his_last": his.get_extension(), "his_ip": his, "mask": near["mask"],
			"router_ip": Guide.router_address(_state), "far_ip": _friend_data["pc2_on_router"]["ip"], "far_gw": _friend_data["pc2_on_router"]["gateway"]}
	if bool((_state["jobs"] as Array)[0]) and str(pc1["mask"]) != "":
		out["mask"] = pc1["mask"]
	# A new address for PC-1 later on: beside the router when that has a network of its own already.
	var near_port: String = Guide.near_port(_state)
	var router: Dictionary = _state["devices"][OLD_ROUTER]["ports"][near_port]
	out["near"] = "ETH 1" if near_port == "eth1" else "ETH 0"
	out["far"] = "ETH 0" if near_port == "eth1" else "ETH 1"
	out["near_side"] = "right" if near_port == "eth1" else "left"
	out["far_side"] = "left" if near_port == "eth1" else "right"
	var part: String = his.get_basename()
	if str(router["mask"]) == Guide.FAR_MASK and str(router["ip"]).get_basename() != Guide.FAR_ROUTER.get_basename():
		part = str(router["ip"]).get_basename()
	var taken := PackedStringArray([str(router["ip"]).get_extension() if str(router["ip"]).get_basename() == part else "1"])
	if part == his.get_basename() and not taken.has(his.get_extension()):
		taken.append(his.get_extension())
	out["gateway_now"] = str(_state["devices"]["pc1"].get("gateway", ""))
	out["own_part"] = part
	out["own_not"] = " or ".join(taken)
	return out


## An address nobody has yet, on the server's own network: the first free one after .30,
## where he puts the customers' machines.
func _free_ip() -> String:
	var port: Dictionary = _state["devices"][SERVER]["ports"]["eth0"]
	var own: String = str(port["ip"])
	for last: int in range(30, 100) + range(2, 30) + range(100, 255):
		var ip: String = own.get_basename() + "." + str(last)
		if ip == own or ip == str(_state["devices"][SERVER].get("gateway", "")) or not Guide.holder_of(_state, ip).is_empty() or _is_handed_out(ip):
			continue
		if Ip.same_network(Ip.parse(ip), Ip.parse(own), Ip.parse(str(port["mask"]))) and Ip.parse(ip) != Ip.broadcast_of(Ip.parse(own), Ip.parse(str(port["mask"]))) \
				and Ip.parse(ip) != Ip.network_of(Ip.parse(own), Ip.parse(str(port["mask"]))):
			return ip
	return ""


## True when the router can lend this address to somebody.
func _is_handed_out(ip: String) -> bool:
	return (_state["devices"][ROUTER].get("nets", []) as Array).any(func(net: Dictionary) -> bool:
		var dhcp: Dictionary = net["dhcp"]
		return bool(dhcp["on"]) and Ip.parse(ip) >= Ip.parse(str(dhcp["first"])) and Ip.parse(ip) <= Ip.parse(str(dhcp["last"])))


## One of his lines that is not a step: said when the thing happens.
func online(key: String, part: String, values: Dictionary = {}) -> String:
	var all: Dictionary = isp_values()
	all.merge(values, true)
	return str(((_friend_data.get("online", {}) as Dictionary).get(key, {}) as Dictionary).get(part, "")).format(all)


## The numbers the ISP gave, and the other values his lines and the papers can name.
func isp_values() -> Dictionary:
	var firm: Dictionary = _firm()
	var fibre: Dictionary = firm["fibre"]
	var plan_name: String = str(fibre["plan"])
	for raw: Variant in _isp.get("plans", []) as Array:
		if str((raw as Dictionary)["id"]) == str(fibre["plan"]):
			plan_name = str((raw as Dictionary)["name"])
	var next: Dictionary = firm.get("next", {})
	var date: String = str(GameDate.of(int(next["day"]))["text"]) if next.has("day") else str(firm["date"]["text"])
	if str(fibre["state"]) == "ordered":
		date = str(GameDate.of(int(fibre["install_day"]))["text"])  # the router comes before that
	# The addresses the player really gave, and his own suggestions until there is one.
	var server_ip: String = str(_state["devices"][SERVER]["ports"]["eth0"]["ip"])
	var his: Dictionary = Guide.customer_machine(_state)
	var free: Dictionary = house_values()
	return {"server": server_ip if server_ip != "" else str(free["server_try"]), "machine": str(his.get("ip", "")) if str(his.get("ip", "")) != "" else str(free["machine_try"]),
			"server_try": free["server_try"], "machine_try": free["machine_try"], "lend_from": free["lend_from"], "lend_to": free["lend_to"],
			"house_gateway": free["house_gateway"], "house_mask": free["house_mask"],
			"address": str(_isp.get("fixed_address", "")), "mask": str(_isp.get("mask", "")),
			"gateway": str(_isp.get("gateway", "")), "dns": str(_isp.get("dns", "")), "plan": plan_name, "date": date,
			"month_end": _month_end(), "arrives": _arrives(), "why_days": _why_days()}


## Addresses nobody has yet for the server, Micke's machine and the ones the router lends out,
## on whatever network the player has made in here.
func house_values() -> Dictionary:
	var devices: Dictionary = _state["devices"]
	if not (devices[ROUTER] as Dictionary).has("lan"):
		return {"server_try": "192.168.1.5", "machine_try": "192.168.1.30", "lend_from": "192.168.1.100", "lend_to": "192.168.1.150", "house_gateway": "192.168.1.1", "house_mask": Guide.FAR_MASK}
	var inside: int = Ip.parse(Guide.inside_address(_state))
	var mask_text: String = str(devices["pc1"]["ports"]["eth0"]["mask"])
	if Ip.parse(mask_text) < 0:
		mask_text = Guide.FAR_MASK
	var mask: int = Ip.parse(mask_text)
	var from: int = maxi(Ip.network_of(inside, mask), inside - inside % 256)
	var last: int = mini(Ip.broadcast_of(inside, mask), from + 255) - 1
	var typed: Array[int] = [inside, Ip.parse(str(devices["pc1"]["ports"]["eth0"]["ip"])), Ip.parse(str(devices["pc2"]["ports"]["eth0"]["ip"])), Ip.parse(str(devices[ROUTER]["lan"]["ip"]))]
	for raw: Variant in Guide.all_machines(_state):
		typed.append(Ip.parse(str((raw as Dictionary)["ip"])))
	var server: int = _first_free(from + 5, from + 1, last, typed)
	typed.append(server)
	typed.append(Ip.parse(str(devices[SERVER]["ports"]["eth0"]["ip"])))
	var machine: int = _first_free(from + 30, from + 1, last, typed)
	typed.append(machine)
	var lend: Array[int] = [from + 1, from + 1]
	var found: bool = false
	for first: int in [100, 160, 200, 40]:
		if not found and from + first + 50 <= last and not typed.any(func(ip: int) -> bool: return ip >= from + first and ip <= from + first + 50):
			lend = [from + first, from + first + 50]
			found = true
	if not found:
		# A small network: the longest row that nobody has typed in.
		var start: int = from + 1
		var best: int = 0
		for ip: int in range(from + 1, last + 2):
			if ip > last or typed.has(ip):
				if ip - start > best:
					best = ip - start
					lend = [start, ip - 1]
				start = ip + 1
	return {"server_try": Ip.to_text(server), "machine_try": Ip.to_text(machine), "lend_from": Ip.to_text(lend[0]), "lend_to": Ip.to_text(lend[1]),
			"house_gateway": Ip.to_text(inside), "house_mask": mask_text}


static func _first_free(wanted: int, first: int, last: int, taken: Array[int]) -> int:
	for ip: int in range(wanted, last + 1):
		if not taken.has(ip):
			return ip
	for ip: int in range(first, last + 1):
		if not taken.has(ip):
			return ip
	return first


## When the next order comes, as it is said: "tomorrow", or "on Monday 10 March".
func _arrives() -> String:
	var today: int = int(_firm()["day"])
	var first: int = -1
	for raw: Variant in _firm().get("orders", []) as Array:
		var order: Dictionary = raw as Dictionary
		var day: int = int(order["arrive_day"])
		if str(order["state"]) == "ordered" and day > today and (first < 0 or day < first):
			first = day
	return "tomorrow" if first <= today + 1 else "on " + str(GameDate.of(first)["text"])


## Why an order takes longer than until tomorrow, as half a sentence of his. "" when it does not.
func _why_days() -> String:
	var today: int = int(_firm()["day"])
	for raw: Variant in _firm().get("orders", []) as Array:
		var order: Dictionary = raw as Dictionary
		if str(order["state"]) == "ordered" and int(order["arrive_day"]) > today + 1:
			if not (GameDate.is_holiday(today + 1) or GameDate.is_holiday(int(order["arrive_day"]) - 1)):
				return " They don't deliver at weekends."
			var easter: int = GameDate.easter(int(GameDate.of(today)["year"]))
			return " They're closed over Easter." if absi(today - easter) < 7 else " They're closed over the holiday."
	return ""


## The next day the month is added up, after today, as it is said: "Friday 25 April".
func _month_end() -> String:
	var day: int = int(_firm()["day"]) + 1
	while int(GameDate.of(day)["day"]) != int(_isp.get("bill_day", 25)):
		day += 1
	return str(GameDate.of(day)["text"])


## The values for the two networks, in words that also hold when there is no such port.
func net_values() -> Dictionary:
	var values: Dictionary = Guide.net_values(_state)
	if Ip.parse(str(values["net_ip"])) >= 0 and str(values["net_range"]).contains("/"):
		values["net_range"] = _range_text(str(values["net_range"]), str(values["net_ip"]))
	values["free_lan_text"] = "LAN " + str(values["free_lan"]) if str(values["free_lan"]) != "" else "a LAN port of its own"
	values["vlan_or_text"] = str(values["vlan_text"]) if str(values["vlan_text"]) != "" else "a VLAN of its own"
	if str(values["cable_text"]) == "":
		values["cable_text"] = "The cable from there to %s comes next." % values["vlan_or_text"]
	values["told_text"] = str(_friend_data["remarks"]["net_told" if _is_net_told() else "net_untold"])
	values["server_port_text"] = "port " + str(values["server_port"]) if str(values["server_port"]) != "" else "the port the server is plugged into"
	values["rule_door"] = "every port" if str(values["rule_port"]) == "0" else "port " + str(values["rule_port"])
	values["who"] = customer_name(_letters, str(values["customer"])) if str(values["customer"]) != "" else ""
	values["visitors"] = _visitors(str(values["customer"]), str(values["rule_port"]), str(values["who"]))
	# The player knows whose a machine is, not always what it was called.
	for raw: Variant in Guide.all_machines(_state):
		var machine: Dictionary = raw as Dictionary
		var owner: String = str(machine.get("customer", ""))
		for key: String in ["machine", "early"]:
			if str(machine["name"]) == str(values.get(key, "")) and owner != "":
				var plain: String = "%s's machine" % customer_name(_letters, owner)
				values[key] = plain if str(machine["name"]).to_lower() == plain.to_lower() else "%s (%s)" % [plain, machine["name"]]
	return values


## True when the customers got a mail before the new switch and router went in. It covers the rest
## of the work as well.
func _is_net_told() -> bool:
	for raw: Variant in _firm().get("stops", []) as Array:
		if (raw["what"] as Array).has("network") and bool(raw["told"]):
			return true
	return false


## Who comes in by this customer's rule for a port: "Micke's own login", "visitors to Gittan's
## page". A rule for all ports, or for one they never asked for, is just theirs.
func _visitors(who: String, port: String, called: String) -> String:
	return str((_friend_data["visitors"] as Dictionary).get(who + "_" + port, "whoever uses %s's machine" % called)) if who != "" else ""


## "192.168.10.0/24" as the addresses there are to choose from.
static func _range_text(net: String, router: String) -> String:
	var first: int = Ip.parse(net.get_slice("/", 0))
	# The router usually has the first one.
	return "%s to %s" % [Ip.to_text(first + (2 if Ip.parse(router) == first + 1 else 1)), Ip.to_text(first + (1 << (32 - int(net.get_slice("/", 1)))) - 2)]


## Whose step this is, or "".
func customer_of(step_id: String) -> String:
	if step_id in ["trouble", "address_moved", "address_stays"]:
		return Guide.in_trouble(_state)
	if step_id == "late_read":
		return "tomas"
	if step_id in ["open_door", "ask_micke"]:
		return "micke"
	if step_id == "minded_read":
		return Guide.minded_by(_state)
	if step_id == "full_order":
		return "ingegerd"
	var who: String = step_id.get_slice("_", 0)
	return who if _letters.has(who) and Guide.stage(step_id) > Guide.STEPS.find("first_done") else ""


func customer_values(who: String) -> Dictionary:
	var customer: Dictionary = _firm()["customers"][who]
	var machine: Dictionary = Guide.theirs(_state, who)
	var doors := PackedStringArray()
	for raw: Variant in customer.get("doors", []) as Array:
		doors.append("%s %d" % [str((raw as Dictionary)["proto"]).to_upper(), int((raw as Dictionary)["port"])])
	var server: Dictionary = _state["devices"][SERVER]
	var stray: Dictionary = Guide.stray_machine(_state, who)
	var stray_owner: String = str(stray.get("customer", ""))
	var values: Dictionary = {}
	var pronouns: Array = _friend_data["pronouns"][who]
	for place: int in 3:
		values[["he", "him", "his"][place]] = pronouns[place]
		values[["He", "Him", "His"][place]] = str(pronouns[place]).capitalize()
	if not machine.is_empty():
		values["twin"] = holder_text(_state, _letters, Guide.holder_of(_state, str(machine["ip"]), str(machine["id"])))
	var is_on: bool = bool(machine.get("on", false))
	values["to_change"] = "press Stop, then Change" if is_on else "press Change"
	values["give_more"] = "Stop the machine first, then press Change and give it more." if is_on else "Press Change and give it more."
	values["size_why"] = str(customer.get("size_why", ""))
	values["host"] = str(customer.get("host_name", ""))
	values["failed"] = str(_failed.get(who, ""))
	var choices: Array[String] = Guide.name_choices(_state, who)
	values["point"] = choices[0] if not choices.is_empty() else ""
	var at: int = Guide.outside_for(_state, who)
	values["at"] = Guide.own_addresses(_state)[at - 1] if at == 1 or Guide.own_addresses(_state)[1] != "" else str(_firm()["fibre"]["extra"]["ip"])
	values["at_name"] = "our first address" if at == 1 else "our second address"
	values.merge(_rule_values(who))
	# "writer" is who sends the mails: Per does it for Ingegerd.
	values.merge({"who": customer_name(_letters, who), "writer": str(_letters[who]["called"]), "try_button": str(_letters[who]["try"]), "memory": int(customer.get("memory", 256)), "disk": int(customer.get("disk", 10)), "door": " and ".join(doors),
			"machine": str(machine.get("ip", "")), "only_from": str(customer.get("only_from", "")), "free_ip": _free_ip(), "server_gateway": str(server.get("gateway", "")), "server_mask": str(server["ports"]["eth0"]["mask"]),
			"machine_name": str(stray.get("name", "")), "stray_owner": customer_name(_letters, stray_owner) + "'s" if stray_owner != "" else "nobody's",
			"typed": Guide.own_addresses(_state)[1], "extra": str(_firm()["fibre"]["extra"]["ip"]), "wan": str(_state["devices"][ROUTER]["wan"]["ip"]),
			"free_memory": "%d MB" % int(server["memory"]["free"]), "free_disk": "%d GB" % int(server["disk"]["free"]) if int(server["disk"]["free"]) > 0 else "no disk"})
	return values


## Whose address it is, as it is said to the player. "" for nobody's.
static func holder_text(state: Dictionary, letters: Dictionary, holder: Dictionary) -> String:
	if holder.is_empty():
		return ""
	if str(holder["customer"]) != "":
		return "%s's machine" % customer_name(letters, str(holder["customer"]))
	var known: Dictionary = {"pc1": "your own PC", "pc2": "Jocke's PC", SERVER: "the server itself", Hosting.SECOND: "the new server", ROUTER: "the router", OLD_ROUTER: "the old router", "laptop": "Micke's laptop"}
	return str(known.get(holder["id"], "the machine called %s" % holder["name"]))


## What his lines about a rule that is there already can name: which one it is, what it does now, and
## what has to be done to it, as the page says it.
func _rule_values(who: String) -> Dictionary:
	var advice: Dictionary = Guide.rule_advice(_state, who)
	if advice.is_empty() or int(advice["rule"]) < 0:
		return {}
	var wanted: Dictionary = advice["wanted"]
	var now: Dictionary = {}
	for rule: Dictionary in _state["devices"][ROUTER]["rules"]:
		if int(rule["id"]) == int(advice["rule"]):
			now = rule
	var called: String = customer_name(_letters, who)
	var port: String = "%s port %d at %s" % [str(wanted["proto"]).to_upper(), int(wanted["port"]), Guide.own_addresses(_state)[int(wanted["outside"]) - 1]]
	var blocks: bool = str(now["action"]) == FirewallRule.BLOCK
	var says: String = "Rule %d leads to %s's machine, but not everything in it is right." % [advice["no"], called]
	if blocks:
		says = "Rule %d blocks %s, and that is the port %s needs." % [advice["no"], port, called]
	elif str(now["to_ip"]) != str(wanted["to_ip"]):
		says = "Rule %d takes %s and leads to %s. %s's machine has the address %s." % [advice["no"], port, now["to_ip"], called, wanted["to_ip"]]
	elif str(now["from"]) == "any" and str(wanted["from"]) != "any":
		says = "Rule %d leads to %s's machine, but it lets in anybody." % [advice["no"], called]
	var todo := PackedStringArray()
	if now["from"] != wanted["from"]:
		todo.append("empty the field Source" if str(wanted["from"]) == "any" else "set Source to %s" % wanted["from"])
	if now["outside"] != wanted["outside"]:
		todo.append("choose %s under Came in at" % Guide.own_addresses(_state)[int(wanted["outside"]) - 1])
	if now["port"] != wanted["port"]:
		todo.append("set Port to %d" % wanted["port"])
	if now["proto"] != wanted["proto"]:
		todo.append("choose %s" % str(wanted["proto"]).to_upper())
	if blocks:
		todo.append("choose Allow")
	if now["to_ip"] != wanted["to_ip"]:
		todo.append("set Destination to %s" % wanted["to_ip"])
	if now["to_port"] != wanted["to_port"]:
		todo.append("empty the field Port there" if int(wanted["to_port"]) == 0 else "set Port there to %d" % wanted["to_port"])
	var decides: bool = not FirewallRule.deciding(_state["devices"][ROUTER]["rules"], str(_firm()["customers"][who]["home"]), int(wanted["outside"]), str(wanted["proto"]), int(wanted["port"])).is_empty()
	var why: String = "The router uses the first rule that fits, so another one below it won't help." if decides else "You don't need a new one."
	return {"rule_why": why, "rule_door": "%s %d" % [str(wanted["proto"]).to_upper(), int(wanted["port"])], "rule_no": advice["no"], "good_no": advice["good_no"], "rule_says": says, "rule_port": port,
			"rule_does": "blocks it" if blocks else "sends it to %s" % now["to_ip"], "changes": "%s and press Save" % ", ".join(todo)}


## What a customer is called in here: the name their letters are kept under.
static func customer_name(letters: Dictionary, id: String) -> String:
	var words: Dictionary = letters.get(id, {})
	var others: Dictionary = OutWork.read_file("res://data/customers.json")["others"]
	if words.is_empty() and others.has(id):
		return str(others[id])
	# Per writes the mails, but Ingegerd is the customer.
	return str(words.get("customer", words.get("called", id)))


func _firm() -> Dictionary:
	return _state["firm"]
