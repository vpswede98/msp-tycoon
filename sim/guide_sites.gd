class_name GuideSites
extends RefCounted
## What the friend wants next in chapter 2: at the dentist's, in the premises, and in the garage for what
## they lead to. Like Guide it reads the state, names one step and changes nothing. A step is told by what
## is so now, never by what was done first. Guide hands over here when nobody from chapter 1 needs anything.
## The words are in data/site_steps.json.

const STEPS: PackedStringArray = ["phone_eva", "go_clinic", "go_clinic_again", "wait_clinic_fault", "ask_birgitta", "look_rec", "look_treat", "look_treat_shut",
		"find_air", "mend", "mend_left", "show_mended", "home_clinic", "visit_invoice", "visit_invoice_cut", "offer_ask_first", "offer",
		"wait_clinic", "wait_clinic_nothing", "go_clinic_2", "go_clinic_job", "wait_clinic_job", "wait_boxes", "boxes", "boxes_r5", "keep_apart",
		"keep_apart_same_numbers", "keep_apart_switch", "keep_apart_ports", "keep_apart_vlan", "keep_apart_cables", "keep_apart_rule", "keep_apart_behind",
		"keep_apart_cross", "keep_apart_silent", "keep_apart_no_internet", "keep_apart_no_nat", "keep_apart_lost", "show_apart", "clinic_back", "save_air", "home_clinic_2",
		"clinic_broken", "go_clinic_broken", "wait_clinic_broken", "job_invoice", "job_invoice_cut", "wait_eva",
		"meter", "meter_closed", "meter_there", "home_meter", "home_meter_visit", "wait_meter",
		"address_eva", "ask_again_eva", "answer_birgitta", "answer_gittan", "read_contract", "go_office", "rent", "rent_later", "home_office", "office_line_out", "office_line", "wait_line", "go_desk", "desk", "go_desk_rest", "desk_rest",
		"office_wire_buy", "office_wire_order", "wait_office_router", "back_to_office", "office_wire_r5", "office_wire_new", "office_online", "office_online_fixed", "office_online_try",
		"office_server", "office_server_here", "office_server_try", "office_server_there", "office_server_stopped", "office_server_moved",
		"sign", "sign_there", "wait_window", "wait_sign", "see_window", "window_there", "wait_month", "stage_month", "stage_month_red", "stage_month_no_office", "stage_month_no_office_red", "stage_month_rent",
		"stage_month_soon", "micke_door", "micke_here", "stage_end", "quiet_garage", "quiet_clinic", "quiet_office", "waits_elsewhere"]
## Where the player can only wait, or has nothing that needs to be done.
const IDLE: PackedStringArray = ["wait_clinic_fault", "wait_clinic", "wait_clinic_nothing", "wait_clinic_job", "wait_clinic_broken", "wait_eva", "meter_closed",
		"wait_meter", "rent_later", "wait_line", "wait_office_router", "wait_window", "wait_sign", "wait_month", "stage_end", "quiet_garage", "quiet_clinic", "quiet_office"]
## Answered on any computer of ours that gets out.
const AT_ANY_DESK: PackedStringArray = ["offer_ask_first", "address_eva", "ask_again_eva", "answer_birgitta", "answer_gittan"]
## The reality note that belongs to a step.
const NOTES: Dictionary = {
	"zeb_customer": "by_phone", "zeb_send": "by_phone", "zeb_rings": "by_phone", "zeb_on_phone": "by_phone", "zeb_on_paper": "by_phone", "zeb_his_drawing": "two_routers", "zeb_on_road": "by_phone", "zeb_notes": "by_phone", "zeb_works": "by_phone",
	"zeb_boy_him": "outside_in", "zeb_boy_other": "outside_in", "zeb_boy_box": "outside_in", "zeb_boy_lamp": "outside_in", "zeb_boy_label": "outside_in", "zeb_boy_neighbour": "outside_in", "zeb_boy_city": "outside_in", "zeb_boy_tell": "outside_in",
	"school_look": "leases", "write_paper": "leases", "school_mend": "leases", "school_renew": "ask_again", "school_taken": "leases", "school_double": "leases", "school_copier": "leases", "school_others": "leases", "school_again": "leases",
	"find_air": "dhcp_two", "mend": "dhcp_two", "save_air": "saved_settings", "meter": "saved_settings", "meter_there": "saved_settings",
	"keep_apart": "guest_network", "keep_apart_switch": "wall_sockets", "keep_apart_ports": "guest_network", "keep_apart_vlan": "guest_network",
	"keep_apart_cables": "guest_network", "keep_apart_behind": "two_routers", "keep_apart_same_numbers": "two_routers",
	"storm_look": "cable_length", "storm_mend": "cable_length", "storm_mend_glass": "cable_length", "storm_pull": "cable_length", "mill_pull_old": "cable_length", "storm_swap": "cable_length",
	"keep_apart_no_nat": "nat", "keep_apart_silent": "xray_pictures", "mill_choose": "cable_length", "mill_cut": "cable_length", "mill_same_again": "cable_length",
	"office_server": "remote_page", "office_server_here": "remote_page",
	"barbro_cable": "typed_or_handed", "barbro_address": "typed_or_handed", "barbro_no_address": "dhcp", "barbro_numbers": "typed_or_handed", "barbro_home": "typed_or_handed", "barbro_done": "typed_or_handed",
}
## While Zeb is on the phone from one of these, the note is about what is done there and not about the phone.
const CALL_NOTES: Dictionary = {"letter": "change_in_use", "alone": "static_in_pool", "mack": "same_numbers"}
## What waits until Eva's letter has been read.
const BEFORE_THAT: PackedStringArray = ["ask_again_eva", "answer_birgitta", "answer_gittan", "go_office", "office_line", "go_desk", "go_desk_rest", "office_wire_order", "back_to_office",
		"office_server_here", "office_server_try", "office_server_stopped", "office_server_moved", "sign", "see_window", "micke_door"]
const CLINIC_ROUTER := "k_router"
const ATTIC_ROUTER := "k_r5"


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id) or MillGuide.owns(step_id) or GuideErrands.STEPS.has(step_id) or GuideZeb.STEPS.has(step_id) or WalkIn.STEPS.has(step_id) or GuideAuction.owns(step_id) or GuideSpring.owns(step_id) or GuideRoofs.owns(step_id) or GuideRace.owns(step_id)


## The note that goes with a step as it is now, or "".
static func note_of(state: Dictionary, step_id: String) -> String:
	var call: Dictionary = GuideZeb.of(state).get("call", {}) as Dictionary
	if GuideZeb.STEPS.has(step_id) and CALL_NOTES.has(str(call.get("id", ""))) and not _would_tell(call):
		return str(CALL_NOTES[str(call["id"])])
	return GuideSpring.note_of(state) if step_id == "home_work" else str(NOTES.get(step_id, GuideRoofs.NOTES.get(step_id, GuideShop.NOTES.get(step_id, GuideRace.NOTES.get(step_id, "")))))


## The note about the printer says what is wrong with it. So it waits until he has told what the router lends, or which addresses the
## printer and Jenny's computer have. The one about two networks with the same numbers waits until both routers have been read.
static func _would_tell(call: Dictionary) -> bool:
	if str(call["id"]) == ZebSame.ID:
		var read: Array = []
		for thing: Dictionary in (call.get("drawing", {}) as Dictionary).get("things", []):
			if bool((thing.get("address", {}) as Dictionary).get("known", false)) or bool((thing.get("lends", {}) as Dictionary).get("known", false)):
				read.append(str(thing["id"]))
		return not (read.has("mk_r") and read.has("mk_wash_r"))
	if str(call["id"]) != ZebAlone.ID:
		return false
	var has_address: Dictionary = {}
	for thing: Dictionary in (call.get("drawing", {}) as Dictionary).get("things", []):
		if bool((thing.get("lends", {}) as Dictionary).get("known", false)):
			return false
		has_address[str(thing["id"])] = bool((thing.get("address", {}) as Dictionary).get("known", false))
	return not (has_address.get(ZebAlone.PRINTER, false) and has_address.get(ZebAlone.HELP, false))


static func is_idle(step_id: String) -> bool:
	return IDLE.has(step_id) or GuideSpring.IDLE.has(step_id) or MillGuide.IDLE.has(step_id) or GuideAuction.IDLE.has(step_id) or GuideRoofs.is_idle(step_id) or GuideRace.is_idle(step_id)


## True from the first time the phone rings.
static func is_on(state: Dictionary) -> bool:
	return str(((state.get("firm", {}) as Dictionary).get("clinic", {}) as Dictionary).get("state", "none")) != "none"


## True when the player is somewhere else than in the garage. Then nothing there can be done.
static func is_away(state: Dictionary) -> bool:
	return str((state.get("place", {}) as Dictionary).get("at", NetworkSim.GARAGE)) != NetworkSim.GARAGE


static func step(state: Dictionary) -> String:
	match str(state["place"]["at"]):
		OutWork.CLINIC:
			return _at_clinic(state)
		OutWork.OFFICE:
			return _at_office(state)
		MillWork.MILL:
			return _here_or_elsewhere(state, MillGuide.at_mill(state), "quiet_mill")
	return _in_garage(state)


## What there is to do here, or word of what waits for the player in another place when that is nothing.
static func _here_or_elsewhere(state: Dictionary, next: String, quiet: String) -> String:
	return _elsewhere(state, quiet) if next == quiet else next


## `quiet` when nothing waits in another place either. Rolf has just asked them to come out, so that is told as what comes
## next, and not as an evening that is over.
static func _elsewhere(state: Dictionary, quiet: String) -> String:
	var next: String = waiting_elsewhere(state)
	return quiet if next == "" else "go_mill_out" if next == "go_mill" else "waits_elsewhere"


# ---------------------------------------------------------------------------
# At the dentist's

static func _at_clinic(state: Dictionary) -> String:
	var clinic: Dictionary = state["firm"]["clinic"]
	var today: bool = int(clinic["day"]) == int(state["firm"]["day"])
	match str(clinic["state"]):
		"called":
			return "ask_birgitta"
		"seen":
			return _mending(clinic)
		"agreed":
			return "clinic_broken" if _is_early(state) and not _broken(clinic).is_empty() else _keeping_apart(state)
	if str(clinic["meter"]) == "off":
		return "clinic_back" if bool(clinic["is_back"]) else "meter_there"
	if not _broken(clinic).is_empty():
		return "clinic_broken"
	if bool(clinic["pause"]):
		return "clinic_back"
	if ClinicJob.STATES.find(str(clinic["state"])) >= ClinicJob.STATES.find("apart") and bool(state["devices"][OutWork.AIR]["unsaved"]):
		return "save_air"
	if str(clinic["meter"]) == "mended" and _is_noted_today(state, "meter_over"):
		return "home_meter" if str(clinic["contract"]) == "month" else "home_meter_visit"
	if today and str(clinic["state"]) in ["mended", "apart"]:
		return "home_clinic" if str(clinic["state"]) == "mended" else "home_clinic_2"
	return _elsewhere(state, "quiet_clinic")


static func _is_noted_today(state: Dictionary, key: String) -> bool:
	return (state["firm"]["clinic"]["notebook"] as Array).any(func(line: Dictionary) -> bool:
		return str(line["key"]) == key and int(line["day"]) == int(state["firm"]["day"]))


static func _mending(clinic: Dictionary) -> String:
	var looked: Array = clinic["looked"]
	if bool(clinic["mended"]):
		return "show_mended"
	if bool(clinic["touched"]):
		return "mend_left"
	if not looked.has("k_rec"):
		return "look_rec"
	if not looked.has("k_treat"):
		return "look_treat" if bool(clinic["door_open"]) else "look_treat_shut"
	return "mend" if looked.has(OutWork.AIR) else "find_air"


static func _keeping_apart(state: Dictionary) -> String:
	var clinic: Dictionary = state["firm"]["clinic"]
	if bool(clinic["apart"]):
		return "show_apart"
	if not bool(clinic["touched"]):
		if not _orders(state, OutWork.CLINIC, "arrived").is_empty():
			return "boxes_r5" if _orders(state, OutWork.CLINIC, "arrived").any(func(order: Dictionary) -> bool: return str(order["item"]) == "r5_attic") else "boxes"
		if not _orders(state, OutWork.CLINIC, "ordered").is_empty():
			return "wait_boxes"
	if not (clinic["same_numbers"] as Dictionary).is_empty():
		return "keep_apart_same_numbers"
	if not bool(clinic["touched"]) and _orders(state, OutWork.CLINIC, "placed").is_empty():
		return "keep_apart"
	var reach: Dictionary = SiteTalk.first_reach(clinic)
	if not reach.is_empty():
		return _reached_by(state, reach)
	if OutWork.is_ok(clinic, "guest_out"):
		return "keep_apart_lost"
	return "keep_apart_no_internet" if _nat_off(clinic) == "" else "keep_apart_no_nat"


## The router whose address translation is off, so that no answer comes back to the waiting room, or "".
static func _nat_off(clinic: Dictionary) -> String:
	for need: Dictionary in clinic.get("needs", []) as Array:
		if str(need["id"]) == "guest_out":
			return str(need.get("nat_off", ""))
	return ""


## The same for his words, which stay up a moment after a cable was pulled out: then it is the one whose
## translation is off now.
static func _router_without_nat(state: Dictionary) -> String:
	var named: String = _nat_off(state["firm"]["clinic"])
	if named != "":
		return named
	for id: String in state["devices"]:
		var device: Dictionary = state["devices"][id]
		if str(device["site"]) == OutWork.CLINIC and str(device["kind"]) == "nat_router" and bool(device["present"]) and not bool(device["nat"]):
			return id
	return CLINIC_ROUTER


## Told by the way it goes, in what the player has built.
static func _reached_by(state: Dictionary, reach: Dictionary) -> String:
	var through: Dictionary = state["devices"].get(str(reach["through"]), {})
	match str(reach["code"]):
		"SAME_NETWORK_AS_GUEST":
			if str(through.get("kind", "")) == "nat_router":
				return "keep_apart_ports"
			return "keep_apart_vlan" if str(through.get("model", "")) == "s24v" else "keep_apart_switch"
		"SAME_CABLES_AS_GUEST":
			return "keep_apart_cables"
		"LET_IN_BY_RULE":
			return "keep_apart_rule"
	if not bool(reach["answers"]) and str(reach["to"]) == "k_xray":
		return "keep_apart_silent"
	return "keep_apart_cross" if (through.get("nets", []) as Array).size() > 1 else "keep_apart_behind"


static func _orders(state: Dictionary, site: String, order_state: String) -> Array:
	return (state["firm"]["orders"] as Array).filter(func(order: Dictionary) -> bool: return str(order.get("site", "")) == site and str(order["state"]) == order_state)


## What works no longer and is nobody's plan. The waiting room was off when they were only mended.
static func _broken(clinic: Dictionary) -> Array:
	var done: bool = ClinicJob.STATES.find(str(clinic["state"])) >= ClinicJob.STATES.find("apart")
	return _off(clinic).filter(func(id: String) -> bool: return id != "guest_out" or done)


static func _off(clinic: Dictionary) -> Array:
	return (clinic.get("needs", []) as Array).filter(func(need: Dictionary) -> bool: return not bool(need["ok"])).map(func(need: Dictionary) -> String: return str(need["id"]))


## True when the player has been at it for a while without changing anything. Then Jocke offers to say
## how he would do it. It is only an offer: the step stays.
static func offers_help(state: Dictionary) -> bool:
	var firm: Dictionary = state["firm"]
	var clinic: Dictionary = firm["clinic"]
	if str(state["place"]["at"]) != OutWork.CLINIC or not step(state).begins_with("keep_apart"):
		return false
	var since: int = maxi(int((clinic["trips"] as Array)[-1]["from"]), int(clinic["changed_at"]))
	return int(firm["clock"]) >= since + int(OutWork.value(OutWork.CLINIC, "offer_help_minutes"))


## How he would do it, with what stands there: the name of the text.
static func his_way(state: Dictionary) -> String:
	var devices: Dictionary = state["devices"]
	if _is_put_in(state, "r8"):
		return "keep_apart_mine_both" if _is_put_in(state, "s24v") else "keep_apart_mine_r8"
	return "keep_apart_mine_r5" if bool((devices.get(ATTIC_ROUTER, {}) as Dictionary).get("present", false)) else "keep_apart_mine_nothing"


static func _is_put_in(state: Dictionary, model: String) -> bool:
	return [CLINIC_ROUTER, "k_switch"].any(func(id: String) -> bool: return str(state["devices"][id]["model"]) == model)


# ---------------------------------------------------------------------------
# In the premises

static func _at_office(state: Dictionary) -> String:
	var office: Dictionary = state["firm"]["office"]
	match str(office["state"]):
		"offered":
			return "home_office" if bool(office["counted"]) else "rent"
		"rented":
			var next: String = _wiring(state)
			if is_idle(next):
				return _elsewhere(state, next)
			return {"office_line": "office_line_out", "go_desk": "desk", "go_desk_rest": "desk_rest", "office_wire_order": "office_wire_buy"}.get(next, next)
	if SiteTalk.is_micke_due(state):
		return "micke_here"
	if MillGuide.at_office(state) != "":
		return MillGuide.at_office(state)
	var next: String = _server_step(state, true) if _is_server_due(state) else ""
	if next == "":
		next = "sign_there" if _is_sign_due(state) else "window_there" if _is_window_new(state) else ""
	if next == "":
		next = WalkIn.step(state, true)
	if next != "":
		return next
	var next_there: String = Guide.step(seen_from_garage(state))
	# A mail is answered at the desk here as well as in the garage.
	if AT_ANY_DESK.has(next_there):
		return next_there
	if _is_the_end(state):
		return _elsewhere(state, "stage_end")
	# The calendar here says which day it is about, so what is only waited for is told as in the garage.
	if is_waited_for(next_there):
		return next_there
	return _elsewhere(state, "quiet_office")


## Something with a day of its own, that the player can only go home and wait for.
static func is_waited_for(step_id: String) -> bool:
	return owns(step_id) and is_idle(step_id) and (step_id.begins_with("wait_") or step_id == "meter_closed")


## What is left before the computer there is on the internet, as it is told in the premises themselves.
static func _wiring(state: Dictionary) -> String:
	var firm: Dictionary = state["firm"]
	var line: Dictionary = (firm["lines"] as Dictionary).get(OutWork.OFFICE, {})
	if line.is_empty() or str(line["state"]) == "none":
		return "office_line"
	if str(line["state"]) != "active":
		return "wait_line"
	if str(firm["office"]["desk"]) == "":
		return "go_desk"
	if not (firm["office"].get("desk_left", []) as Array).is_empty():
		return "go_desk_rest"
	var devices: Dictionary = state["devices"]
	if not bool(devices[OutWork.OFFICE_ROUTER]["present"]):
		var here: Array = _orders(state, OutWork.OFFICE, "arrived")
		if not here.is_empty():
			return "office_wire_r5" if str(here[0]["item"]) == "r5_attic" else "office_wire_new"
		return "office_wire_order" if _orders(state, OutWork.OFFICE, "ordered").is_empty() else "wait_office_router"
	var in_place: Array = _orders(state, OutWork.OFFICE, "placed")
	if str(devices["o_fibre"]["ports"]["lan"]["peer"]) == "" or str(devices[OutWork.OFFICE_PC]["ports"]["eth0"]["peer"]) == "":
		return "office_wire_r5" if not in_place.is_empty() and str(in_place[0]["item"]) == "r5_attic" else "office_wire_new"
	if bool(firm["office"]["online"]):
		return "office_online_try"
	return "office_online_fixed" if _is_fixed(state) else "office_online"


## What is left of the job in the new office, for the card and for what Jocke says when he is asked. While the
## cables are not in: "router", "both", "fibre" or "pc". After that, while the computer is not on the internet:
## "taken" and "port" for a cable in the wrong port, "line", "inside" or "address". "" when it is none of these.
static func office_left(state: Dictionary) -> String:
	var office: Dictionary = state["firm"]["office"]
	if str(office["state"]) != "rented" or str(office["desk"]) == "" or not (office.get("desk_left", []) as Array).is_empty():
		return ""
	var router: Dictionary = state["devices"][OutWork.OFFICE_ROUTER]
	if not bool(router["present"]):
		return "router"
	var fibre: bool = str(state["devices"]["o_fibre"]["ports"]["lan"]["peer"]) == ""
	var pc: bool = str(state["devices"][OutWork.OFFICE_PC]["ports"]["eth0"]["peer"]) == ""
	if fibre or pc:
		return "both" if fibre and pc else "fibre" if fibre else "pc"
	if bool(office["online"]):
		return ""
	if str(router["ports"]["wan"]["peer"]) != "o_fibre/lan":
		return "taken" if str(router["ports"]["wan"]["peer"]) != "" else "port"
	if str(router["wan"]["ip"]) == "":
		return "line"
	if str(state["devices"][OutWork.OFFICE_PC]["ports"]["eth0"]["ip"]) != "":
		return ""
	return "address" if (router.get("nets", []) as Array).any(func(net: Dictionary) -> bool: return bool((net.get("dhcp", {}) as Dictionary).get("on", false))) else "inside"


static func _is_fixed(state: Dictionary) -> bool:
	return bool(state["firm"]["office"]["fixed"])


## Micke has sat down this evening, and that is the last thing in the stage.
static func _is_the_end(state: Dictionary) -> bool:
	return int(state["firm"]["office"]["micke_day"]) == int(state["firm"]["day"])


## The server is what the evening is about once Gittan has written about the window: both are done there. The
## player can try it before that, and then he helps at once.
static func _is_server_due(state: Dictionary) -> bool:
	return _has_mail(state, "gittan_sign") or _has_tried(state)


static func _has_tried(state: Dictionary) -> bool:
	var office: Dictionary = state["firm"]["office"]
	return str(office["tried"]) != "" or bool(office["reached"]) or str(office["open_to"]) != "" or not server_rule(state).is_empty()


## True when the player is at the desk in the premises and Jocke sits in the garage, by the router. Then he can
## type in a rule that he is told on the phone: DictateRuleCommand.
static func can_dictate(state: Dictionary) -> bool:
	return str(state["place"]["at"]) == OutWork.OFFICE and not str(state["firm"]["office"]["state"]) in ["none", "offered", "rented"] \
			and not SiteTalk.present(state).has("jocke")


## The way in to the server's page from the desk, or "" when there is nothing left to do about it.
static func _server_step(state: Dictionary, there: bool) -> String:
	var office: Dictionary = state["firm"]["office"]
	if str(office["open_to"]) != "":
		if bool(office["reached"]):
			return ""
		return "office_server_there" if there else "office_server_try"
	if not bool(office["online"]):
		return "office_online_fixed" if there and _is_fixed(state) else "office_online" if there else "back_to_office"
	var way: Dictionary = office["way"]
	if OfficeWay.is_seen(way) or str(way.get("id", "rule_none")) != "rule_none":
		return "office_server_moved" if bool(office["reached"]) and str(way.get("id", "")) == "rule_from" else "office_server_stopped"
	return "office_server" if there else "office_server_here"


## The rule in the garage that is about the server's own page and lets nobody in from the premises:
## {"no", "from"}, or {} when there is none.
static func server_rule(state: Dictionary) -> Dictionary:
	var server: String = str(state["devices"][NetworkSim.SERVER]["ports"]["eth0"]["ip"])
	var rules: Array = state["devices"]["router5"].get("rules", [])
	for at: int in rules.size():
		if str(rules[at]["action"]) == FirewallRule.ALLOW and str(rules[at]["to_ip"]) == server:
			return {"no": at + 1, "from": str(rules[at]["from"])}
	return {}


static func _is_sign_due(state: Dictionary) -> bool:
	return str(state["firm"]["office"]["sign"]) == "" and _has_mail(state, "gittan_sign")


## The window was painted today, and Gittan is there and has not told about it.
static func _is_window_new(state: Dictionary) -> bool:
	var office: Dictionary = state["firm"]["office"]
	return str(office["sign"]) != "" and int(office["sign_day"]) == int(state["firm"]["day"]) and not SiteTalk.has_heard(state, "gittan/sign_up")


# ---------------------------------------------------------------------------
# In the garage

## The way back to the clinic when something there is off and they are open this evening, or "". That goes before what
## anybody only wishes for.
static func urgent(state: Dictionary) -> String:
	var clinic: Dictionary = state["firm"]["clinic"]
	if str(clinic["state"]) in ["none", "rang", "called", "seen"] or not bool(clinic["open_tonight"]):
		return ""
	if str(clinic["meter"]) == "off":
		return "meter"
	if str(clinic["state"]) == "agreed" and not _is_early(state):
		return ""
	return "go_clinic_broken" if not _broken(clinic).is_empty() else ""


## The day they agreed on for the second job has not come.
static func _is_early(state: Dictionary) -> bool:
	return int(state["firm"]["clinic"]["visit_day"]) > int(state["firm"]["day"])


## The same state for somebody who stands in the garage. Only for asking the guide: nothing in it is changed.
static func seen_from_garage(state: Dictionary) -> Dictionary:
	var there: Dictionary = state.duplicate()
	there["place"] = (state["place"] as Dictionary).duplicate()
	there["place"]["at"] = NetworkSim.GARAGE
	return there


## True where the player can read mail: in the garage, and at our own desk in the office once that is on the internet.
static func has_mail_here(state: Dictionary) -> bool:
	return not is_away(state) or (str(state["place"]["at"]) == OutWork.OFFICE and bool(state["firm"]["office"]["online"]))


## True where an evening can end: a wall calendar hangs in the garage, and in our own office once it is rented.
static func has_calendar(state: Dictionary) -> bool:
	match str((state.get("place", {}) as Dictionary).get("at", NetworkSim.GARAGE)):
		NetworkSim.GARAGE:
			return true
		OutWork.OFFICE:
			return not str(state["firm"]["office"]["state"]) in ["none", "offered"]
	return false


## True when what comes next needs the bench in the garage: papers, boxes, the phone or the machines there.
static func is_at_the_bench(state: Dictionary) -> bool:
	var there: Dictionary = seen_from_garage(state)
	var next: String = Guide.step(there)
	return not Guide.is_idle(next) and not next in ["box_here"] and not AT_ANY_DESK.has(next) and str(Guide.targets(there).get("kind", "")) != "map" and not _can_be_done_at_office(state, next)


## The same step is there for whoever stands in the office, and nothing of it is anywhere else. Somebody who calls about the homes is answered on the phone that is
## in the player's hand, and what follows is done with the papers on our desk.
static func _can_be_done_at_office(state: Dictionary, step_id: String) -> bool:
	var office: Dictionary = state["firm"]["office"]
	if str(office["state"]) in ["none", "offered"] or str(office["desk"]) == "":
		return false
	var here: Dictionary = state.duplicate()
	here["place"] = (state["place"] as Dictionary).duplicate()
	here["place"]["at"] = OutWork.OFFICE
	return Guide.step(here) == step_id and str(Guide.targets(here).get("kind", "")) != "map"


## What the card would ask for in the garage, for somebody who is somewhere else with nothing to do there. "" when
## nothing is waiting there either.
static func waiting_elsewhere(state: Dictionary) -> String:
	var next: String = Guide.step(seen_from_garage(state))
	return "" if Guide.is_idle(next) or next in ["box_here", "month_page"] else next


static func _in_garage(state: Dictionary) -> String:
	var next: String = _next_in_garage(state)
	var is_off: bool = is_idle(next) and not str(state["firm"]["clinic"]["state"]) in ["called", "seen", "agreed"] and str(state["firm"]["clinic"]["meter"]) != "off" and not _broken(state["firm"]["clinic"]).is_empty()
	# Eva's letter is no evening of its own. It is read before something else is done.
	# Somebody who is half way through with the server finishes that first, with its numbers in front of them.
	if (is_idle(next) or next in BEFORE_THAT and not (next.begins_with("office_server") and _has_tried(state))) and unread_letter(state) != "":
		return "read_contract"
	# Rolf stands in the door this evening and no longer.
	var mill: String = MillGuide.in_garage(state)
	if mill != "" and (is_idle(next) or (mill in ["rolf_door", "phone_rolf"] and next != urgent(state) and str(state["firm"]["office"]["page"]) == "")) \
			and (not is_idle(mill) or next == "quiet_garage" and not is_off):
		return mill
	# They are closed this evening, and there is nothing else to do either.
	if is_off:
		return "wait_clinic_broken"
	return "stage_end" if is_idle(next) and _is_the_end(state) else next


## The letter from Eva that lies on the bench and has not been read, or "".
static func unread_letter(state: Dictionary) -> String:
	for letter: Dictionary in state["firm"]["clinic"]["letters"]:
		if str(letter["id"]).begins_with("eva_contract_") and not (state["firm"]["seen"] as Dictionary).has("read_" + str(letter["id"])):
			return str(letter["id"])
	return ""


static func _next_in_garage(state: Dictionary) -> String:
	var firm: Dictionary = state["firm"]
	var clinic: Dictionary = firm["clinic"]
	var office: Dictionary = firm["office"]
	var stage: String = str(clinic["state"])
	if str(office["page"]) != "":
		return _page_step(state)
	if stage == "rang":
		return "phone_eva"
	if stage in ["called", "seen"]:
		if not bool(clinic["open_tonight"]):
			return "wait_clinic_fault"
		return "go_clinic_again" if _has_been_there(clinic, int(clinic["day"]) if stage == "called" else 0) else "go_clinic"
	if urgent(state) != "":
		return urgent(state)
	# They are closed this evening, but somebody else may need the player.
	if str(clinic["meter"]) == "off":
		var other: String = _besides_the_clinic(state)
		return "meter_closed" if is_idle(other) else other
	return _besides_the_clinic(state)


static func _besides_the_clinic(state: Dictionary) -> String:
	var firm: Dictionary = state["firm"]
	var clinic: Dictionary = firm["clinic"]
	var office: Dictionary = firm["office"]
	for due: Dictionary in clinic["due"]:
		return str(due["kind"]) + ("_invoice_cut" if int(due["cut"]) > 0 else "_invoice")
	var stage: String = str(clinic["state"])
	match stage:
		"mended":
			return "quiet_garage" if not _has_mail(state, "eva_quiet") else "offer_ask_first"
		"asked":
			return "offer"
		"agreed":
			if int(clinic["visit_day"]) > int(firm["day"]):
				return "wait_clinic" if not _orders(state, OutWork.CLINIC, "ordered").is_empty() else "wait_clinic_nothing"
			if not bool(clinic["open_tonight"]):
				return "wait_clinic_job"
			return "go_clinic_job" if _has_been_there(clinic, int(clinic["visit_day"])) else "go_clinic_2"
	if stage == "apart":
		return "wait_eva"
	if _waits_for_reply(state, "eva_paid"):
		return "address_eva"
	if _waits_for_reply(state, "eva_ask_again"):
		return "ask_again_eva"
	if _waits_for_reply(state, "birgitta_socket"):
		return "answer_birgitta"
	if _waits_for_reply(state, "gittan_keep") and str(office["state"]) == "offered":
		return "answer_gittan"
	var next: String = _office_from_here(state)
	if next != "":
		return next
	if int(office["sign_day"]) > int(firm["day"]):
		return "wait_sign"
	if str(office["state"]) == "online" and not _has_mail(state, "gittan_sign"):
		return "wait_window"
	if str(office["state"]) == "offered":
		return "rent_later"
	if (office["pages"] as Array).is_empty() or str(office["next_page"]) != "":
		return "wait_month"
	return "wait_meter" if str(clinic["meter"]) == "coming" else "quiet_garage"


static func _has_been_there(clinic: Dictionary, since: int, place: String = OutWork.CLINIC) -> bool:
	return (clinic["trips"] as Array).any(func(trip: Dictionary) -> bool: return str(trip["place"]) == place and int(trip["day"]) >= since)


static func _has_mail(state: Dictionary, id: String) -> bool:
	return (state["firm"]["clinic"]["mails"] as Array).any(func(mail: Dictionary) -> bool: return str(mail["id"]) == id)


static func _waits_for_reply(state: Dictionary, id: String) -> bool:
	return (state["firm"]["clinic"]["mails"] as Array).any(func(mail: Dictionary) -> bool: return str(mail["id"]) == id and str(mail["reply"]) == "")


static func _page_step(state: Dictionary) -> String:
	var office: Dictionary = state["firm"]["office"]
	var months: Array = state["firm"]["months"]
	var red: bool = not months.is_empty() and int(months[-1]["in"]) <= int(months[-1]["out"])
	if str(office["page"]) == "no_office":
		return "stage_month_no_office_red" if red else "stage_month_no_office"
	if not red and int(office["each_month"]) < 0:
		return "stage_month_soon"
	return "stage_month_red" if red else "stage_month_rent" if str(office["page"]) == "rent" else "stage_month"


## What there is to do about the premises for somebody who stands in the garage, or "".
static func _office_from_here(state: Dictionary) -> String:
	var office: Dictionary = state["firm"]["office"]
	match str(office["state"]):
		"none":
			return ""
		"offered":
			# Whoever has been there and driven off without an answer has left Gittan waiting for one this evening.
			return "go_office" if not bool(office["counted"]) and int(office["day"]) == int(state["firm"]["day"]) else ""
		"rented":
			var next: String = _wiring(state)
			return next if next in ["office_line", "wait_line", "go_desk", "go_desk_rest", "office_wire_order", "wait_office_router"] else "back_to_office"
	if _is_sign_due(state) and not _has_tried(state):
		return "sign"
	var next: String = _server_step(state, false) if _is_server_due(state) else ""
	if next != "":
		return next
	if _is_sign_due(state):
		return "sign"
	if SiteTalk.is_micke_due(state):
		return "micke_door"
	# She stands there the whole evening, also for somebody who has been in and out again without a word to her.
	return "see_window" if _is_window_new(state) else WalkIn.step(state, false)


## The player has been at the new office this evening.
static func has_been_at_office_today(state: Dictionary) -> bool:
	return _has_been_there(state["firm"]["clinic"], int(state["firm"]["day"]), OutWork.OFFICE)


## Whoever has driven to the office today began the evening in the garage, and heard there what it is about. Then the card names the place itself.
static func has_been_told(state: Dictionary, step_id: String) -> bool:
	return GuideCare.waits(step_id + "_been") != "" and has_been_at_office_today(state)


# ---------------------------------------------------------------------------
# What his lines need

## The numbers and names in the texts of this step, all from what is so now.
static func values(state: Dictionary, step_id: String) -> Dictionary:
	var firm: Dictionary = state["firm"]
	var clinic: Dictionary = firm["clinic"]
	var office: Dictionary = firm["office"]
	var today: int = int(firm["day"])
	var out: Dictionary = {"date": str(GameDate.of(_date_for(state, step_id))["text"]), "day": str(GameDate.of(today)["weekday_name"]), "firm": str(firm.get("name", "")),
			"rec_ip": str((clinic["seen_ip"] as Dictionary).get("k_rec", "")), "treat_ip": str((clinic["seen_ip"] as Dictionary).get("k_treat", ""))}
	if step_id == "boxes":
		out["things"] = OutWork.things_text(_orders(state, OutWork.CLINIC, "arrived").map(func(order: Dictionary) -> String: return str(order["item"])))
	elif step_id == "meter_there":
		var off: Array = _off(clinic)
		out["things"] = OutWork.things_text((clinic["meter_lost"] as Array).filter(func(id: String) -> bool: return off.has(id)) if not off.is_empty() else [])
		if out["things"] == "":
			out["things"] = OutWork.things_text(off)
	else:
		out["things"] = OutWork.things_text(_off(clinic) if step_id == "keep_apart_lost" else _broken(clinic))
	var reach: Dictionary = SiteTalk.first_reach(clinic)
	if not reach.is_empty():
		out["thing"] = OutWork.things_text([str(reach["to"])])
		out["through"] = called(str(reach["through"]), state)
	if step_id.begins_with("keep_apart"):
		out["free_ip"] = free_network(state)
		out["free_lan"] = free_lan(state)
		out["new_vlan"] = _free_vlan(state)
		if step_id == "keep_apart_no_nat":
			out["router"] = called(_router_without_nat(state), state)
		var same: Dictionary = clinic.get("same_numbers", {})
		if not same.is_empty():
			out.merge({"router": called(str(same["router"]), state), "other_router": called(str(same["other"]), state), "network": same["network"],
					"change": called(str(same["other"]) if str(same["router"]) == CLINIC_ROUTER else str(same["router"]), state)})
	if GuideErrands.STEPS.has(step_id):
		out.merge(GuideErrands.values(state), true)
	if MillGuide.owns(step_id):
		out.merge(MillGuide.values(state, step_id), true)
	if GuideAuction.owns(step_id):
		out.merge(GuideAuction.values(state), true)
	if GuideSpring.owns(step_id) or (step_id == "wait_salary" and GuideSpring.while_it_waits(state) != ""):
		out.merge(GuideSpring.values(state), true)
	if ThirdMonth.STEPS.has(step_id):
		out.merge(GuideSpring._later_values(state), true)
	if GuideRoofs.owns(step_id):
		out.merge(GuideRoofs.values(state, step_id), true)
	if GuideRace.owns(step_id):
		out.merge(GuideRace.values(state, step_id), true)
	out["office_ip"] = str(office.get("ip", ""))
	out["sign"] = str(office["sign"])
	out["server"] = str(state["devices"][NetworkSim.SERVER]["ports"]["eth0"]["ip"])
	out["wan"] = str(office.get("wan", ""))
	# The way in that the player has made. It need not be the one he would have made.
	var door: Dictionary = office.get("door", {})
	out["door"] = str(door.get("address", out["wan"]))
	out["door_port"] = str(int(door.get("port", 443)))
	var way: Dictionary = office.get("way", {})
	for key: String in way:
		out["way_" + key] = way[key]
	out["rule_no"] = str(way.get("rule_no", server_rule(state).get("no", "")))
	return out


## The name of a box in the clinic, as he says it.
static func called(device_id: String, state: Dictionary) -> String:
	if device_id == CLINIC_ROUTER and _is_put_in(state, "r8"):
		return OutWork.things_text(["k_r8"])
	if device_id == "k_switch" and _is_put_in(state, "s24v"):
		return OutWork.things_text(["k_s24v"])
	return OutWork.things_text([device_id])


static func _date_for(state: Dictionary, step_id: String) -> int:
	var firm: Dictionary = state["firm"]
	var today: int = int(firm["day"])
	var clinic: Dictionary = firm["clinic"]
	if MillGuide.owns(step_id):
		return MillGuide.day_for(state, step_id)
	match step_id:
		"wait_clinic", "wait_clinic_nothing":
			return int(clinic["visit_day"])
		"wait_clinic_fault", "wait_clinic_job", "wait_clinic_broken", "meter_closed", "wait_boxes":
			return int(clinic["next_open"]) if step_id != "wait_boxes" else int(clinic["visit_day"])
		"wait_eva":
			for sent: Dictionary in clinic["invoices"]:
				if str(sent["kind"]) == "job":
					return maxi(int(sent["due_day"]), today + 1)
		"wait_meter":
			return int(clinic["meter_day"])
		"wait_month":
			return int(firm["office"]["month_day"])
		"wait_line":
			return int((firm["lines"] as Dictionary).get(OutWork.OFFICE, {}).get("day", firm["day"]))
		"wait_office_router":
			for order: Dictionary in _orders(state, OutWork.OFFICE, "ordered"):
				return int(order["arrive_day"])
	return int(firm["day"])


## The router's address in a network nobody at the clinic uses yet: 192.168.5.1, or the next one.
static func free_network(state: Dictionary) -> String:
	var used: Array = []
	for id: String in state["devices"]:
		var device: Dictionary = state["devices"][id]
		if str(device.get("site", "")) == OutWork.CLINIC:
			for net: Dictionary in device.get("nets", []):
				used.append(str(net["ip"]).get_basename())
			for port: String in device["ports"]:
				used.append(str((device["ports"][port] as Dictionary).get("ip", "")).get_basename())
	for number: int in range(5, 250):
		if not used.has("192.168.%d" % number):
			return "192.168.%d.1" % number
	return ""


static func free_lan(state: Dictionary) -> String:
	var ports: Dictionary = state["devices"][CLINIC_ROUTER]["ports"]
	for port: String in ports:
		if port != NetworkSim.WAN and not bool(ports[port]["link"]):
			return str(ports[port].get("label", port))
	return "LAN 4"


static func _free_vlan(state: Dictionary) -> String:
	var used: Array = (state["devices"]["k_switch"].get("vlans", []) as Array).map(func(vlan: Dictionary) -> int: return int(vlan["id"]))
	for number: int in range(20, 100, 10):
		if not used.has(number):
			return str(number)
	return "100"


# ---------------------------------------------------------------------------
# Where it happens

## As Guide.targets(), with three more kinds: {"kind": "person", "who"}, {"kind": "device", "device"} and
## {"kind": "map", "place"} for the door and what to pick on the map.
static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if GuideErrands.STEPS.has(step_id):
		return GuideErrands.targets(state, step_id)
	if MillGuide.owns(step_id):
		return MillGuide.targets(state, step_id)
	if WalkIn.STEPS.has(step_id):
		return WalkIn.targets(state, step_id)
	if GuideAuction.owns(step_id):
		return GuideAuction.targets(state, step_id)
	if GuideSpring.owns(step_id):
		return GuideSpring.targets(state, step_id)
	if GuideRoofs.owns(step_id):
		return GuideRoofs.targets(state, step_id)
	if GuideRace.owns(step_id):
		return GuideRace.targets(state, step_id)
	var things: Dictionary = {"phone_eva": "phone", "visit_invoice": "invoice", "visit_invoice_cut": "invoice", "job_invoice": "invoice", "job_invoice_cut": "invoice",
			"office_line": "leaflet", "office_wire_order": "pricelist", "stage_month": "cashbook", "stage_month_red": "cashbook", "stage_month_no_office": "cashbook",
			"stage_month_no_office_red": "cashbook", "stage_month_rent": "cashbook", "stage_month_soon": "cashbook", "read_contract": "letter_eva", "sign_there": "sign", "desk": "desk", "rent": "terms",
			"office_wire_r5": "box", "office_wire_new": "box", "boxes": "box", "boxes_r5": "box"}
	if step_id == "offer":
		for mail: Dictionary in state["firm"]["clinic"]["mails"]:
			if OutWork.ASKS.has(str(mail["id"])) and not (state["firm"]["seen"] as Dictionary).has("mail_" + str(mail["id"])):
				return {"kind": "pc", "device": "pc1", "window": "mail", "field": ""}
		return {"kind": "thing", "thing": "offer"}
	if step_id in ["office_wire_r5", "office_wire_new"] and bool(state["devices"][OutWork.OFFICE_ROUTER]["present"]):
		var fibre: bool = str(state["devices"]["o_fibre"]["ports"]["lan"]["peer"]) == ""
		return {"kind": "cable", "from": ["o_fibre/lan" if fibre else OutWork.OFFICE_PC + "/eth0"],
				"to": [OutWork.OFFICE_ROUTER + "/wan"] if fibre else Guide.free_ports(state, OutWork.OFFICE_ROUTER, NetworkSim.WAN), "to_group": not fibre, "pull": false}
	if things.has(step_id):
		return {"kind": "thing", "thing": things[step_id]}
	match step_id:
		"waits_elsewhere":
			var next: String = waiting_elsewhere(state)
			var goal: Dictionary = targets(state, next) if owns(next) else GuideCare.targets(state, next) if has_been_told(state, next) else {}
			return goal if str(goal.get("kind", "")) == "map" else {"kind": "map", "place": NetworkSim.GARAGE}
		"go_clinic", "go_clinic_again", "go_clinic_2", "go_clinic_job", "go_clinic_broken", "meter":
			return {"kind": "map", "place": OutWork.CLINIC}
		"go_office", "go_desk", "go_desk_rest", "back_to_office", "micke_door", "office_server_try", "sign", "see_window":
			return {"kind": "map", "place": OutWork.OFFICE}
		"home_clinic", "home_clinic_2", "home_meter", "home_meter_visit", "home_office", "office_line_out", "office_wire_buy", "wait_boxes", "quiet_clinic":
			return {"kind": "map", "place": NetworkSim.GARAGE}
		"ask_birgitta", "show_mended", "clinic_back", "show_apart":
			return {"kind": "person", "who": "birgitta"}
		"micke_here":
			return {"kind": "person", "who": "micke"}
		"window_there":
			return {"kind": "person", "who": "gittan"}
		"look_rec":
			return {"kind": "device", "device": "k_rec"}
		"look_treat":
			return {"kind": "device", "device": "k_treat"}
		"offer_ask_first", "address_eva", "ask_again_eva", "answer_birgitta", "answer_gittan":
			return {"kind": "pc", "device": OutWork.OFFICE_PC if str(state["place"]["at"]) == OutWork.OFFICE else "pc1", "window": "mail", "field": ""}
		"office_server", "office_server_here", "office_server_moved", "office_server_stopped":
			var way: Dictionary = state["firm"]["office"]["way"]
			var is_order: bool = OfficeWay.is_order(way) and str((state["firm"]["known"] as Dictionary).get("site", "")) == OutWork.OFFICE
			if not way.is_empty() and (is_order or not OfficeWay.is_about_rule(way)):
				if is_away(state):
					return {"kind": "map", "place": NetworkSim.GARAGE}
				return {"kind": "server"} if str(way["id"]).begins_with("server_") else {"kind": "router5", "field": ""}
			if can_dictate(state):
				return {"kind": "thing", "thing": "phone"}
			return {"kind": "router5", "field": "rules"} if not is_away(state) else {"kind": "map", "place": NetworkSim.GARAGE}
		"office_server_there":
			return {"kind": "pc", "device": OutWork.OFFICE_PC, "window": "server", "field": ""}
		"office_online_try":
			return {"kind": "pc", "device": OutWork.OFFICE_PC, "window": "console", "field": ""}
		"office_online", "office_online_fixed":
			# A cable in the wrong port is moved before anything can be set. What sits in INTERNET has to go first.
			var wan: String = OutWork.OFFICE_ROUTER + "/wan"
			match office_left(state):
				"taken":
					return {"kind": "cable", "from": [wan], "to": Guide.free_ports(state, OutWork.OFFICE_ROUTER, NetworkSim.WAN), "to_group": true, "pull": true}
				"port":
					return Guide._move_cable(state, "o_fibre/lan", [wan], false)
			return {"kind": "device", "device": OutWork.OFFICE_ROUTER}
	if is_idle(step_id) and has_calendar(state) and not bool((state["firm"].get("rest", {}) as Dictionary).get("over", false)):
		return {"kind": "thing", "thing": "calendar"}
	return {"kind": "none"}
