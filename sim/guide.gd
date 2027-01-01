class_name Guide
extends RefCounted
## What the friend at PC-2 wants next. It reads the network state and names one step,
## says where in the room that step happens, which numbers it needs, and how his own PC
## should be set for where its cable goes. It changes nothing: the game shows his lines
## and sends his PC's settings to the host as commands.

## The steps in the order a first run meets them.
const STEPS: PackedStringArray = ["cable_pc1", "cable_pc2", "address_pc1", "ping_pc2", "cable_router",
		"address_router", "ping_router", "move_pc2", "address_eth1", "gateway_pc1", "ping_far", "done",
		# Getting the garage online. Their words are under "online" in data/friend.json.
		"request", "order_fibre", "router_full", "wait_fibre", "wait_router", "place_router",
		"cable_wan", "cable_lan", "cable_pc2_back", "router_inside", "router_internet", "pc_gateway", "ping_gateway",
		"nat_off", "nat_on", "ping_name", "set_dns", "ping_name_again", "online_done",
		# The server and the first customer.
		"read_ad", "wait_server", "place_server", "level_server", "power_server", "cable_server", "server_address",
		"ping_server", "wait_micke", "talk_micke", "name_firm", "cable_laptop", "dhcp_on", "make_machine", "start_machine",
		"micke_inside", "micke_home", "open_door", "ask_micke", "write_invoice", "wait_payment", "first_done",
		# A firm: four more customers, the full server, the tyres and the month's page.
		"next_customer", "gittan_read", "gittan_answer", "gittan_plan", "gittan_plan_wait", "gittan_address", "gittan_address_wait",
		"gittan_second", "gittan_work", "gittan_invoice", "gittan_pay",
		"zeb_read", "zeb_answer", "zeb_work", "zeb_invoice", "zeb_pay",
		# The customers' machines away from the firm's own PCs.
		"net_read", "net_look", "net_order", "net_wait", "net_fit", "net_vlan", "net_router", "net_cable", "net_server",
		"net_page", "net_address", "net_rules", "net_reach", "net_proof",
		"tomas_read", "tomas_answer", "tomas_work", "tomas_invoice", "tomas_pay",
		"ingegerd_read", "ingegerd_answer", "full_order", "full_wait", "full_fit", "fit_off", "fit_in", "fit_plug", "fit_on", "stop_tonight", "ingegerd_work", "ingegerd_invoice",
		"ingegerd_pay", "tyres_wait", "tyres_read", "shelf_order", "shelf_wait", "shelf_up", "move_server", "move_off", "move_pull", "move_lift", "move_plug", "move_on",
		"month_wait", "month_red", "chapter_end",
		# The night the power is out.
		"night_look", "night_wait", "night_door", "night_roll", "night_lead", "night_plugs", "night_start", "night_wall", "night_needed", "night_reach", "night_ringing",
		"night_tell", "night_home",
		"month_page", "keep_on", "micke_more", "tomas_moved"]
## The steps where the player can only wait. Going home passes over the evenings that would
## begin with one of them.
const IDLE: PackedStringArray = ["wait_fibre", "wait_router", "wait_server", "wait_micke", "micke_home", "wait_payment", "first_done",
		"next_customer", "gittan_plan_wait", "gittan_address_wait", "gittan_pay", "zeb_pay", "net_wait", "tomas_pay", "full_wait",
		"stop_tonight", "ingegerd_pay", "tyres_wait", "shelf_wait", "month_wait", "month_red", "keep_on"]
## The first step of getting online. From here on the steps read state["firm"].
const FIRST_ONLINE := "request"
const NEW_ROUTER := "router5"
const REPLY_KEY := "mail_reply_"
## Seen when the copy of invoice 1 has been stamped as paid.
const STAMPED := "stamped_1"
## What is noted when the player has seen a machine on the server fail to reach PC-1.
const SAW_THE_WALL := "wall_seen"
## What is noted when the player has seen it get all the way, before there was anything to stop it.
const SAW_NO_WALL := "no_wall_seen"
## How long after the 25th the page of the month is still brought up.
const PAGE_DAYS := 10
const INSIDE_ADDRESS := "192.168.1.1"
## What the new router is when it comes out of its box.
const FACTORY_ADDRESS := "192.168.0.1"
## The old router's side towards PC-2, which is the gateway Jocke gives his own PC.
const FAR_ROUTER := "192.168.2.1"
const FAR_MASK := "255.255.255.0"
## Steps that only appear after a mistake, and the ordinary step each belongs to.
const DETOURS: Dictionary = {
	"pc1_in_router": "cable_pc1", "pc2_in_router": "cable_pc2", "pc1_to_switch": "cable_router",
	"pc1_too_wide": "cable_router", "eth1_in_the_way": "address_router", "same_address_router": "address_router",
	"eth1_taken": "move_pc2", "eth0_too_wide": "address_eth1", "wrong_network_eth1": "address_eth1",
	"same_address_pc1": "address_pc1", "wrong_network_pc1": "address_pc1", "wrong_mask_pc1": "address_pc1",
	"wrong_network_router": "address_router",
	"fibre_in_old_router": "router_full", "fibre_in_switch": "router_full", "bought_switch": "router_full",
	"router_still_factory": "router_inside", "wan_taken": "cable_wan", "cable_pc1_back": "cable_lan", "old_router_left": "cable_lan",
	"pc1_no_address": "router_inside", "pc1_to_router": "router_inside", "internet_wrong": "router_internet", "wrong_dns": "set_dns",
	"server_wrong_network": "server_address", "server_same_address": "server_address", "dhcp_overlap": "dhcp_on", "machine_too_small": "make_machine",
	"name_elsewhere": "ask_micke",
	"net_own_pc": "net_reach", "net_customer": "net_reach", "net_tag": "net_server", "net_untag": "net_server", "net_back": "net_cable", "net_link": "net_cable", "net_open": "net_page",
	# Early in the list, because they can come at any time and nothing on the note waits for them.
	"minded_read": "request", "late_read": "request", "box_here": "request",
	"trouble": "first_done", "address_moved": "first_done", "address_stays": "first_done",
}
const SERVER := "server"
const LAPTOP := "laptop"
const SSH := 22
const WEB := 80


## True for the steps where the player can only wait.
static func is_idle(step_id: String) -> bool:
	return IDLE.has(step_id) or GuideSites.is_idle(step_id) or GuideErrands.IDLE.has(step_id) or GuideZeb.IDLE.has(step_id) or GuideCare.is_idle(step_id)


## The first thing that is not done yet. A mail about the last stop goes before everything but
## somebody who cannot get in. Where the next thing would be waiting, a box that was left inside
## the door today comes first. A box for the fibre can stay where it is until the fibre has come.
static func step(state: Dictionary) -> String:
	if is_night(state):
		return _night_step(state)
	if GuideAuction.is_first(state):
		return GuideAuction.step(state)
	if GuideSpring.is_first(state):
		return GuideSpring.step(state)
	if GuideRoofs.is_first(state):
		return GuideRoofs.step(state)
	if GuideRace.is_first(state):
		return GuideRace.step(state)
	if GuideSites.is_away(state):
		return _site_step(state)
	if _is_free_to_read(state):
		if minded_by(state) != "":
			return "minded_read"
		if late_for(state) != "":
			return "late_read"
		if GuideSites.is_on(state) and str((state["firm"].get("stop", {}) as Dictionary).get("hands", "")) == "" and GuideSites.urgent(state) != "" and not GuideErrands.has_paper(state, "clinic") \
				and not GuideCare.goes_before(state, GuideSites.urgent(state)):
			return GuideSites.urgent(state)
	var next: String = _next_step(state)
	# The page of the month is read when nothing else is waiting, that evening or one soon after.
	var at_eleven: bool = str((state["firm"].get("stop", {}) as Dictionary).get("hands", "")) != "" if state.has("firm") else false
	if is_idle(next) and next != "month_red" and not at_eleven and is_page_new(state):
		return "month_page"
	if not is_idle(next) or next == "stop_tonight":
		return next
	if next != "wait_fibre" and not box_today(state).is_empty():
		# The new server has a step of its own, when there is nothing else to do.
		return "lamp_server" if str(box_today(state)["item"]) == GuideCareC3.ITEM and GuideSites.is_on(state) and _site_step(state) == "lamp_server" else "box_here"
	return _site_step(state) if GuideSites.is_on(state) else next


## What the customers outside the garage lead to. What hangs on the office wall comes when nothing else is waiting, and
## the card machine is told about there and nowhere else.
static func _site_step(state: Dictionary) -> String:
	var other: String = _own_step(state)
	if GuideZeb.goes_before(GuideZeb.step(state), other):
		other = GuideZeb.step(state)
	if GuideAuction.goes_before(state, other):
		other = GuideAuction.step(state)
	if GuideSpring.goes_before(state, other):
		other = GuideSpring.step(state)
	if GuideRoofs.goes_before(state, other):
		other = GuideRoofs.step(state)
	if GuideRace.goes_before(state, other):
		other = GuideRace.step(state)
	return GuideConsole.step(state) if GuideConsole.goes_before(state, other) else other


static func _own_step(state: Dictionary) -> String:
	var own: String = GuideSites.step(state)
	if GuideCare.goes_before(state, own):
		return GuideCare.step(state)
	var errand: String = GuideErrands.step(state)
	if errand == "" or not (is_idle(own) or own == "waits_elsewhere" or (GuideErrands.has_paper(state, "clinic") and own in ["go_clinic_broken", "clinic_broken"]) \
			or (GuideErrands.has_paper(state, "mill") and own in ["go_mill_broken", "mill_broken"])):
		return own
	return errand


## True while the power is out.
static func is_night(state: Dictionary) -> bool:
	return str(((state.get("firm", {}) as Dictionary).get("night", {}) as Dictionary).get("state", "")) == NightCall.ON


## The first evening after it, until what Micke wrote has been read.
static func is_morning_after(state: Dictionary) -> bool:
	var night: Dictionary = (state["firm"] as Dictionary).get("night", {})
	return str(night.get("state", "")) == NightCall.DONE and int(state["firm"]["day"]) == int(night["day"]) + 1 \
			and not (state["firm"]["seen"] as Dictionary).has("mail_micke_night")


## The night the power is out, told by what is so and not by what was done first. While
## everybody gets in there is nothing to say about plugs, however they are.
static func _night_step(state: Dictionary) -> String:
	var night: Dictionary = state["firm"]["night"]
	if bool(night.get("ringing", false)):
		return "night_ringing"  # it stops by itself, and then the rest goes on
	if (night["cut_off"] as Array).is_empty():
		return "night_home" if bool(night["told"]) else "night_tell"
	if not bool(night["door"]):
		return "night_door" if bool(night["looked"]) else "night_look"
	if not bool(night["looked"]):
		return "night_wait"  # the door went up before he was here
	if not bool(night["rolled"]):
		return "night_roll"
	if bool(night.get("surged", false)) and bool(night.get("wall", false)):
		return "night_wall"  # it stops every time until that plug is out
	var is_over: bool = int(night["watts"]) > int(night["capacity"])
	if int(night["outlet"]) == 0 and not (bool(night["running"]) and is_over):
		return "night_lead"
	if is_over:
		return "night_plugs"
	if not (night["needed"] as Array).is_empty():
		return "night_needed"
	return "night_reach" if bool(night["running"]) else "night_start"


## What his lines about the night can name: {"watts", "capacity", "over": how much too much,
## "needed": the first thing a customer needs that has no plug in, "take_out": [things nobody
## needs that have to come out before "needed" fits, or everything needed if there is too much in already, the biggest first],
## "missing_watts": what "needed" takes, "room": how much more it can give now,
## "customer": the first who does not get in, "why", "cable": [port, port] that led them in and
## is not there any more, or []}. {} outside the night.
static func night_values(state: Dictionary) -> Dictionary:
	if not is_night(state):
		return {}
	var night: Dictionary = state["firm"]["night"]
	var facts: NightCall = NightCall.new()
	var spare: Array = (night["plugs"] as Dictionary).keys().filter(func(thing: String) -> bool:
		return bool(night["plugs"][thing]) and thing != SERVER and not (night["uses"] as Array).has(thing))
	spare.sort_custom(func(a: String, b: String) -> bool: return facts.watts_of(a) > facts.watts_of(b))
	var sum: int = int(night["watts"])
	# With too much in already, he makes room for everything at once. Otherwise one plug at a time.
	for thing: String in night["needed"] if sum > int(night["capacity"]) else (night["needed"] as Array).slice(0, 1):
		sum += facts.watts_of(thing)
	var take_out: Array = []
	while sum > int(night["capacity"]) and not spare.is_empty():
		take_out.append(spare.pop_front())
		sum -= facts.watts_of(take_out[-1])
	var cut_off: Array = night["cut_off"]
	return {
		"watts": int(night["watts"]), "capacity": int(night["capacity"]), "over": maxi(0, int(night["watts"]) - int(night["capacity"])),
		"needed": str(night["needed"][0]) if not (night["needed"] as Array).is_empty() else "", "take_out": take_out,
		"missing_watts": facts.watts_of(str(night["needed"][0])) if not (night["needed"] as Array).is_empty() else 0,
		"room": maxi(0, int(night["capacity"]) - int(night["watts"])),
		"customer": str(cut_off[0]["customer"]) if not cut_off.is_empty() else "", "why": str(cut_off[0]["text"]) if not cut_off.is_empty() else "",
		"cable": (night["loose"][0] as Array).duplicate() if not (night["loose"] as Array).is_empty() else [],
	}


## Where to look when everything has power and somebody still does not get in: at the cable that
## is not where it was, or else at what stopped them, from PC-1.
static func _night_reach_target(state: Dictionary) -> Dictionary:
	var night: Dictionary = state["firm"]["night"]
	for loose: Array in night["loose"]:
		# The end that has to be free is the one a plug goes into. The other keeps its plug until then.
		for ends: Array in [loose, [loose[1], loose[0]]]:
			if _peer(state, ends[1]) == "":
				var peer: String = _peer(state, ends[0])
				return {"kind": "cable", "from": [peer if peer != "" else ends[0]], "to": [ends[1]], "to_group": false, "pull": peer != ""}
	if str(night["cut_off"][0]["fail_device"]) == SERVER and not bool(state["devices"][SERVER]["power"]):
		return {"kind": "server"}
	if not bool(state["devices"]["pc1"]["powered"]):
		return {"kind": "thing", "thing": "power_strip"}
	return {"kind": "pc", "device": "pc1", "window": "console", "field": ""}


static func _peer(state: Dictionary, port_id: String) -> String:
	return str(state["devices"][port_id.get_slice("/", 0)]["ports"][port_id.get_slice("/", 1)]["peer"])


## Who has written that they minded the last stop, and has not been read yet, or "".
static func minded_by(state: Dictionary) -> String:
	return _unread_about_stop(state, "minded", "minded")


## Who had been told about the last stop, lost by it because it took longer than was said, and
## has written about that and not been read yet, or "".
static func late_for(state: Dictionary) -> String:
	return _unread_about_stop(state, "late_told", "late")


static func _unread_about_stop(state: Dictionary, list: String, mail: String) -> String:
	var stops: Array = (state.get("firm", {}) as Dictionary).get("stops", [])
	if stops.is_empty():
		return ""
	for who: String in (stops[-1] as Dictionary).get(list, []):
		if not (state["firm"]["seen"] as Dictionary).has("mail_%s_%s_%d" % [who, mail, int(stops[-1]["day"])]):
			return who
	return ""


## True unless a customer who had got in before cannot now.
static func _is_free_to_read(state: Dictionary) -> bool:
	if not (state.get("firm", {}) as Dictionary).has("net"):
		return false
	return in_trouble(state) == "" and (state["firm"]["net"].get("cut_off", []) as Array).is_empty()


## The order that came today and is still in its box, or {}.
static func box_today(state: Dictionary) -> Dictionary:
	for order: Dictionary in (state["firm"] as Dictionary).get("orders", []):
		if str(order["state"]) == "arrived" and int(order["arrive_day"]) == int(state["firm"]["day"]) and not order.has("site"):
			return order
	return {}


static func _next_step(state: Dictionary) -> String:
	var devices: Dictionary = state["devices"]
	var jobs: Array = state.get("jobs", [false, false, false])
	var pc1: Dictionary = devices["pc1"]["ports"]["eth0"]
	var pc2: Dictionary = devices["pc2"]["ports"]["eth0"]
	if jobs[2]:
		return _online_step(state)
	if not jobs[0]:
		# Somebody who built the two networks at once is not sent back to the switch.
		if _is_routed(state):
			return "ping_far" if jobs[1] else "ping_router"
		if not pc1["link"]:
			return "cable_pc1"
		if str(pc1["peer"]).begins_with("router/"):
			return "pc1_in_router"
		if not pc2["link"]:
			return "cable_pc2"
		if str(pc2["peer"]).begins_with("router/"):
			return "pc2_in_router"
		if pc1["ip"] == "":
			return "address_pc1"
		if pc1["ip"] == pc2["ip"]:
			return "same_address_pc1"
		if pc1["mask"] != pc2["mask"]:
			return "wrong_mask_pc1"
		return "ping_pc2" if _neighbours(pc1, pc2) else "wrong_network_pc1"
	return _router_step(state)


## From the first ping to the ping through the router. PC-1 is in the switch, or straight in the
## router. Either of the router's ports can be the one on its side: see near_port().
static func _router_step(state: Dictionary) -> String:
	var devices: Dictionary = state["devices"]
	var pc1: Dictionary = devices["pc1"]["ports"]["eth0"]
	var pc2: Dictionary = devices["pc2"]["ports"]["eth0"]
	var near: Dictionary = devices["router"]["ports"][near_port(state)]
	var far: Dictionary = devices["router"]["ports"][far_port(state)]
	if not pc1["link"]:
		return "cable_pc1"
	if str(pc1["peer"]).begins_with("pc2/"):
		return "pc1_to_switch"
	if pc1["ip"] == "":
		return "address_pc1"
	if _is_beside(state, "pc2/eth0") and pc1["ip"] == pc2["ip"]:
		return "same_address_pc1"
	# The other side of the router is Jocke's. PC-1's own network may not reach into it.
	if Ip.overlaps(Ip.parse(pc1["ip"]), Ip.parse(pc1["mask"]), Ip.parse(FAR_ROUTER), Ip.parse(FAR_MASK)):
		return "pc1_too_wide"
	if not _is_beside(state, "router/" + near_port(state)):
		return "cable_router"
	var taken: bool = near["ip"] == pc1["ip"] or (_is_beside(state, "pc2/eth0") and near["ip"] == pc2["ip"])
	if near["ip"] == "" or taken or not _neighbours(pc1, near):
		if Ip.overlaps(Ip.parse(router_address(state)), Ip.parse(pc1["mask"]), Ip.parse(far["ip"]), Ip.parse(far["mask"])):
			return "eth1_in_the_way"
		if near["ip"] == "":
			return "address_router"
		return "same_address_router" if taken else "wrong_network_router"
	if not (state["jobs"] as Array)[1]:
		return "ping_router"
	if str(pc2["peer"]) != "router/" + far_port(state):
		return "eth1_taken" if far["link"] else "move_pc2"
	if Ip.overlaps(Ip.parse(near["ip"]), Ip.parse(near["mask"]), Ip.parse(FAR_ROUTER), Ip.parse(FAR_MASK)):
		return "eth0_too_wide"
	if far["ip"] == "":
		return "address_eth1"
	if str(far["ip"]) != str(devices["pc2"].get("gateway", "")) or not _neighbours(pc2, far):
		return "wrong_network_eth1"
	return "ping_far" if str(devices["pc1"].get("gateway", "")) == str(near["ip"]) else "gateway_pc1"


## True when PC-1 is joined to this port by cable, with nothing but the switch in between.
static func _is_beside(state: Dictionary, port_id: String) -> bool:
	var mine: String = str(state["devices"]["pc1"]["ports"]["eth0"]["peer"])
	return mine == port_id or (mine.begins_with("switch/") and _peer(state, port_id).begins_with("switch/"))


## The old router's port on PC-1's side: the one its cable leads to. With both of them there, or
## neither, it is ETH 0, unless ETH 1 is set up for PC-1's network already or Jocke is in ETH 0.
## The steps are named after a player who begins with ETH 0. The words have the real ports.
static func near_port(state: Dictionary) -> String:
	var beside: Array = ["eth0", "eth1"].filter(func(port_name: String) -> bool: return _is_beside(state, "router/" + port_name))
	if beside.size() == 1:
		return beside[0]
	var pc1: Dictionary = state["devices"]["pc1"]["ports"]["eth0"]
	var pc2: Dictionary = state["devices"]["pc2"]["ports"]["eth0"]
	if str(pc2["peer"]).begins_with("router/"):
		return "eth1" if str(pc2["peer"]) == "router/eth0" else "eth0"
	var ports: Dictionary = state["devices"]["router"]["ports"]
	return "eth1" if _neighbours(pc1, ports["eth1"]) and pc1["ip"] != ports["eth1"]["ip"] and not _neighbours(pc1, ports["eth0"]) else "eth0"


## The other one, for Jocke's network.
static func far_port(state: Dictionary) -> String:
	return "eth0" if near_port(state) == "eth1" else "eth1"


## True when the player has made ETH 1 the port on PC-1's side.
static func is_other_way_round(state: Dictionary) -> bool:
	return near_port(state) == "eth1"


## True when a ping from PC-1 gets to PC-2 through the old router as everything is now.
static func _is_routed(state: Dictionary) -> bool:
	var devices: Dictionary = state["devices"]
	var near: Dictionary = devices["router"]["ports"][near_port(state)]
	var far_name: String = far_port(state)
	var far: Dictionary = devices["router"]["ports"][far_name]
	var pc1: Dictionary = devices["pc1"]["ports"]["eth0"]
	var pc2: Dictionary = devices["pc2"]["ports"]["eth0"]
	return _is_beside(state, "router/" + near_port(state)) and str(pc2["peer"]) == "router/" + far_name \
			and _neighbours(pc1, near) and _neighbours(pc2, far) and pc1["ip"] != near["ip"] \
			and str(devices["pc1"].get("gateway", "")) == str(near["ip"]) and str(devices["pc2"].get("gateway", "")) == str(far["ip"]) \
			and not Ip.same_network(Ip.parse(pc1["ip"]), Ip.parse(pc2["ip"]), Ip.parse(pc1["mask"]))


## PC-1's address can stay: with Jocke's mask its network no longer reaches into the one he moves to.
static func is_only_mask_wide(state: Dictionary) -> bool:
	var ip: int = Ip.parse(str(state["devices"]["pc1"]["ports"]["eth0"]["ip"]))
	var mask: int = Ip.parse(FAR_MASK)
	return str(state["devices"]["pc1"]["ports"]["eth0"]["mask"]) != FAR_MASK and not Ip.overlaps(ip, mask, Ip.parse(FAR_ROUTER), mask) \
			and ip != Ip.network_of(ip, mask) and ip != Ip.broadcast_of(ip, mask)


## PC-1's mask is not Jocke's, and with his mask the address would still be on another network.
static func is_all_wrong(state: Dictionary) -> bool:
	var pc1: Dictionary = state["devices"]["pc1"]["ports"]["eth0"]
	var pc2: Dictionary = state["devices"]["pc2"]["ports"]["eth0"]
	return pc1["mask"] != pc2["mask"] and not Ip.same_network(Ip.parse(pc1["ip"]), Ip.parse(pc2["ip"]), Ip.parse(pc2["mask"]))


## The address the old router has, or should have, on PC-1's side: what it has already when
## that works, otherwise the first one in PC-1's network that nobody has.
static func router_address(state: Dictionary) -> String:
	var pc1: Dictionary = state["devices"]["pc1"]["ports"]["eth0"]
	var pc2_ip: String = str(state["devices"]["pc2"]["ports"]["eth0"]["ip"])
	var now: Dictionary = state["devices"]["router"]["ports"][near_port(state)]
	if _neighbours(pc1, now) and str(now["ip"]) != str(pc1["ip"]) and not (_is_beside(state, "pc2/eth0") and str(now["ip"]) == pc2_ip):
		return str(now["ip"])
	if Ip.parse(pc1["ip"]) < 0:
		return INSIDE_ADDRESS
	var first: int = Ip.network_of(Ip.parse(pc1["ip"]), Ip.parse(pc1["mask"])) + 1
	while Ip.to_text(first) in [str(pc1["ip"]), pc2_ip]:
		first += 1
	return Ip.to_text(first)


## True for the steps of getting online, whose words are under "online".
static func is_online(step_id: String) -> bool:
	return stage(step_id) >= STEPS.find(FIRST_ONLINE)


## The key of this step's words in data/friend.json under "steps" or "online".
static func words_key(step_id: String) -> String:
	return "cable_pc2" if step_id == "cable_pc2_back" else step_id


## The first money the firm ever got is stamped by hand, on the copy on the wall. True from
## the evening it comes until that is done, or until the next customer has written and the
## evening for it has passed.
static func waits_for_stamp(state: Dictionary) -> bool:
	var firm: Dictionary = state.get("firm", {})
	var invoices: Array = firm.get("invoices", []) as Array
	if invoices.size() != 1 or int((invoices[0] as Dictionary).get("paid_day", -1)) < 0 or (firm.get("seen", {}) as Dictionary).has(STAMPED):
		return false
	return str(((firm.get("customers", {}) as Dictionary).get("gittan", {}) as Dictionary).get("state", "none")) == "none"


static func _online_step(state: Dictionary) -> String:
	var devices: Dictionary = state["devices"]
	var firm: Dictionary = state.get("firm", {})
	var seen: Dictionary = firm.get("seen", {})
	var online: Array = firm.get("online", [false, false, false, false])
	var fibre: Dictionary = firm.get("fibre", {"state": "none"})
	if online[3]:
		return _first_step(state) if reply_day(state) >= 0 else "online_done"
	if not seen.has("micke_mail"):
		return "request"
	if str(fibre["state"]) == "none":
		return "order_fibre"
	if str(fibre["state"]) == "ordered":
		# The router has to be here when the fibre is, so both are ordered before anybody waits.
		if not bought(state, ["r5", "r5g"]).is_empty():
			return "wait_fibre"
		return "router_full" if bought(state, ["s8"]).is_empty() else "bought_switch"
	var box: Dictionary = devices.get(NEW_ROUTER, {})
	if not bool(box.get("present", false)):
		var router_order: Dictionary = bought(state, ["r5", "r5g"])
		if router_order.is_empty():
			var fibre_peer: String = str(devices["fibre"]["ports"]["lan"]["peer"])
			if fibre_peer.begins_with("router/"):
				return "fibre_in_old_router"
			if fibre_peer.begins_with("switch/"):
				return "fibre_in_switch"
			if not bought(state, ["s8"]).is_empty():
				return "bought_switch"
			return "router_full"
		return "wait_router" if str(router_order["state"]) == "ordered" else "place_router"
	if not bool(box["wan_linked"]):
		return "wan_taken" if bool(box["ports"]["wan"]["link"]) else "cable_wan"
	if nets_near(box, "pc1").is_empty():
		return "cable_lan" if _lan_peer(box, "switch/") == "" else "cable_pc1_back"
	if _left_in_switch(state) != "":
		return "old_router_left"
	var pc2_peer: String = str(devices["pc2"]["ports"]["eth0"]["peer"])
	if nets_near(box, "pc2").is_empty():
		# In the big switch he only lacks its cable to the router. Anywhere else he is cut off himself.
		return "cable_lan" if pc2_peer.begins_with("switch/") else "cable_pc2_back"
	var pc1_ip: String = str(devices["pc1"]["ports"]["eth0"]["ip"])
	if pc1_ip == "":
		return "pc1_no_address"
	var mine: Dictionary = own_net(state, "pc1")
	if pc1_moves(state):
		return "pc1_to_router"
	if mine.is_empty() or str(mine["ip"]) == pc1_ip:
		return "router_inside" if str(box["wan"]["mode"]) == "none" and str(box["lan"]["ip"]) == FACTORY_ADDRESS and pc1_ip != FACTORY_ADDRESS else "router_still_factory"
	if str(box["wan"]["ip"]) == "":
		return "router_internet"
	if not online[2] and not _as_the_isp_says(box["wan"], bool(fibre["fixed"])):
		return "internet_wrong"
	if str(devices["pc1"].get("gateway", "")) != str(mine["ip"]):
		return "pc_gateway"
	if not online[2]:
		# Whoever has switched NAT off already sees what happens without it now, and is not sent back
		# to the router for it later.
		if seen.has("no_nat"):
			return "nat_on"
		return "ping_gateway" if bool(box["nat"]) else "nat_off"
	if not seen.has("no_nat"):
		return "nat_off"
	if not bool(box["nat"]) or not seen.has("ping_out"):
		return "nat_on"
	if str(devices["pc1"].get("dns", "")) == "":
		return "set_dns" if seen.has("no_dns") else "ping_name"
	return "ping_name_again" if str(devices["pc1"]["dns"]) == str(_isp_data()["dns"]) else "wrong_dns"


static var _isp: Dictionary = {}


## The numbers in the ISP's letter.
static func _isp_data() -> Dictionary:
	if _isp.is_empty():
		_isp = JSON.parse_string(FileAccess.get_file_as_string("res://data/isp.json")) as Dictionary
	return _isp


## True when the router's internet side has what this plan gives. Asked for from the ISP it is
## always right.
static func _as_the_isp_says(wan: Dictionary, fixed: bool) -> bool:
	if str(wan["mode"]) != "fixed":
		return true
	return fixed and str(wan["ip"]) == str(_isp_data()["fixed_address"]) and str(wan["mask"]) == str(_isp_data()["mask"]) and str(wan["gateway"]) == str(_isp_data()["gateway"])


## True when the player has given the new router a network of his own choice and PC-1 is still on
## another. The router's address stands, and PC-1 is the one that follows.
static func pc1_moves(state: Dictionary) -> bool:
	var lan: Dictionary = state["devices"][NEW_ROUTER].get("lan", {})
	var pc1_ip: String = str(state["devices"]["pc1"]["ports"]["eth0"]["ip"])
	return pc1_ip != "" and own_net(state, "pc1").is_empty() and not str(lan.get("ip", "")) in ["", FACTORY_ADDRESS, pc1_ip] and str(lan["mask"]) == FAR_MASK


## A port of the old router that is still in the switch with an address the new router or PC-1
## has, or that the new router is about to get, or "". Any other address is in nobody's way.
static func _left_in_switch(state: Dictionary) -> String:
	var needed: Array[String] = [str(state["devices"]["pc1"]["ports"]["eth0"]["ip"]), str(state["devices"][NEW_ROUTER]["lan"]["ip"])]
	if not pc1_moves(state):
		needed.append(inside_address(state))
	for port_name: String in ["eth0", "eth1"]:
		var port: Dictionary = state["devices"]["router"]["ports"][port_name]
		if str(port["peer"]).begins_with("switch") and str(port["ip"]) != "" and needed.has(str(port["ip"])):
			return "router/" + port_name
	return ""


## The address the new router has, or should have, on PC-1's side: what it has when that works,
## otherwise the gateway PC-1 is set to already, or the first address in its network that is free.
static func inside_address(state: Dictionary) -> String:
	var pc1: Dictionary = state["devices"]["pc1"]["ports"]["eth0"]
	var pc1_ip: int = Ip.parse(pc1["ip"])
	var mask: int = Ip.parse(pc1["mask"])
	var net: Dictionary = own_net(state, "pc1")
	if not net.is_empty() and str(net["ip"]) != str(pc1["ip"]):
		return str(net["ip"])
	if pc1_ip < 0:
		return str(state["devices"][NEW_ROUTER]["lan"]["ip"]) if str(state["devices"][NEW_ROUTER]["lan"]["ip"]) != FACTORY_ADDRESS else INSIDE_ADDRESS
	var gateway: int = Ip.parse(str(state["devices"]["pc1"].get("gateway", "")))
	if gateway >= 0 and gateway != pc1_ip and gateway != Ip.network_of(pc1_ip, mask) and gateway != Ip.broadcast_of(pc1_ip, mask) and Ip.same_network(gateway, pc1_ip, mask):
		return Ip.to_text(gateway)
	var first: int = Ip.network_of(pc1_ip, mask) + 1
	return Ip.to_text(first if first != pc1_ip else first + 1)


## Who else has the server's address: "pc1", "pc2", the new router, or "".
static func server_twin(state: Dictionary) -> String:
	var devices: Dictionary = state["devices"]
	var ip: String = str(devices[SERVER]["ports"]["eth0"]["ip"])
	for id: String in ["pc1", "pc2"]:
		if ip != "" and str(devices[id]["ports"]["eth0"]["ip"]) == ip:
			return id
	return NEW_ROUTER if ip != "" and str(devices[NEW_ROUTER]["lan"]["ip"]) == ip else ""


## The server, Micke's visit, his machine, the way in from outside and invoice 1.
static func _first_step(state: Dictionary) -> String:
	var devices: Dictionary = state["devices"]
	var firm: Dictionary = state["firm"]
	var first: Array = firm.get("first", [false, false, false, false])
	var micke: Dictionary = (firm.get("customers", {}) as Dictionary).get("micke", {})
	var visit: String = str((firm.get("visit", {}) as Dictionary).get("state", "none"))
	if str(micke.get("state", "none")) == "paid":
		return _firm_step(state)
	if str(micke.get("state", "none")) == "invoiced":
		return _trouble_step(state) if in_trouble(state) != "" else "wait_payment"
	if first[3]:
		return "write_invoice"
	var server: Dictionary = devices.get(SERVER, {})
	if not bool(server.get("present", false)):
		var order: Dictionary = bought(state, ["t140"])
		if order.is_empty():
			return "read_ad"
		return "wait_server" if str(order["state"]) == "ordered" else "place_server"
	if not bool(server["level"]):
		return "level_server"
	if not bool(server["power"]):
		return "power_server"
	var port: Dictionary = server["ports"]["eth0"]
	if not bool(port["link"]):
		return "cable_server"
	if str(port["ip"]) == "":
		return "server_address"
	if not first[0]:
		# In a small switch that leads nowhere it can't be reached, whatever its address is.
		if str(port["peer"]).begins_with("switch8/") and nets_near(devices[NEW_ROUTER], SERVER).is_empty():
			return "cable_server"
		if server_twin(state) != "":
			return "server_same_address"
		return "ping_server" if _neighbours(devices["pc1"]["ports"]["eth0"], port) else "server_wrong_network"
	if visit == "none" or visit == "coming":
		return "wait_micke"
	if str(micke.get("state", "none")) == "none":
		return "talk_micke"
	if str(firm.get("name", "")) == "":
		return "name_firm"
	if visit == "here" and not first[1]:
		if not bool(devices[LAPTOP]["ports"]["eth0"]["link"]):
			return "cable_laptop"
		var dhcp: Dictionary = (devices[NEW_ROUTER] as Dictionary).get("dhcp", {})
		return "dhcp_overlap" if bool(dhcp.get("on", false)) and str(devices[LAPTOP]["ports"]["eth0"]["ip"]) != "" else "dhcp_on"
	var his: Dictionary = customer_machine(state)
	if his.is_empty():
		return "make_machine" if all_machines(state).is_empty() else "machine_too_small"
	if not bool(his["on"]):
		return "start_machine"
	if visit == "here":
		return "micke_home" if first[2] else "micke_inside"
	var box: Dictionary = devices[NEW_ROUTER]
	if not _micke_led_in(state):
		return "open_door"
	if not _micke_led_in(state, true):
		return "start_machine"
	var name_ip: String = str(micke.get("name_ip", ""))
	return "ask_micke" if name_ip in ["", str(box["wan"]["ip"]), str(box["wan"].get("extra_ip", ""))] else "name_elsewhere"


## From the first paid invoice to the end of the chapter, and after it.
## The work of a stop: done by the player, told by what is so. The rest is waited for.
static func _stop_step(state: Dictionary) -> String:
	var stop: Dictionary = state["firm"]["stop"]
	var hands: String = str(stop.get("hands", ""))
	if not hands in [Upkeep.OPEN, Upkeep.IN]:
		return "stop_tonight"
	var moves: bool = (stop["what"] as Array).has(Upkeep.MOVE)
	var peer: String = _peer(state, "server/eth0")
	if hands == Upkeep.OPEN:
		if bool(state["devices"]["server"]["power"]):
			return "move_off" if moves else "fit_off"
		if moves:
			return "move_pull" if peer != "" else "move_lift"
		return "fit_in"
	# Somebody may have pulled it out before the lid came off, too.
	if str(stop["port"]) != "" and (peer == "" or bool(state["devices"]["server"]["power"])):
		return "move_plug" if moves else "fit_plug"
	return "move_on" if moves else "fit_on"


static func _firm_step(state: Dictionary) -> String:
	var firm: Dictionary = state["firm"]
	var customers: Dictionary = firm["customers"]
	var seen: Dictionary = firm["seen"]
	if not customers.has("gittan"):
		return "first_done"
	if not (firm.get("stop", {}) as Dictionary).is_empty():
		return _stop_step(state)
	var who: String = str(firm.get("current", ""))
	var net: String = str(firm["net"]["state"])
	if net == NetStep.FITTED:
		# Whoever is cut off meanwhile is cut off by this.
		return _apart_step(state)
	if in_trouble(state) != "":
		return _trouble_step(state)
	if is_proof_due(state):
		return "net_proof"
	var unread_end: bool = str(firm["chapter"]["state"]) == "closed" and not bool(firm["chapter"]["seen"])
	if net in [NetStep.ASKED, NetStep.ORDERED, NetStep.HERE] and not unread_end and (who == "" or str(customers[who]["state"]) == "invoiced"):
		return _boxes_step(state, net)
	if who == "":
		return _between(state)
	var customer: Dictionary = customers[who]
	match str(customer["state"]):
		"reached":
			return who + "_invoice"
		"invoiced":
			return who + "_pay"
	if not seen.has("mail_" + who) and (who == "ingegerd" or not seen.has("letter_" + who)):
		return who + "_read"
	if who == "ingegerd" and not seen.has("letter_" + who) and int(customer.get("answered_day", -1)) < 0:
		return who + "_read"
	if int(customer.get("answered_day", -1)) < 0:
		return who + "_answer"
	if who == "gittan":
		var fibre: Dictionary = firm["fibre"]
		var extra: Dictionary = fibre["extra"]
		if str(extra["state"]) == "none":
			if str(fibre.get("next_plan", "")) != "":
				return "gittan_plan_wait"
			return "gittan_address" if bool(fibre["fixed"]) else "gittan_plan"
		if str(extra["state"]) == "ordered":
			return "gittan_address_wait"
		if str(state["devices"][NEW_ROUTER]["wan"].get("extra_ip", "")) != str(extra["ip"]):
			return "gittan_second"
	if who == "ingegerd" and not _fits(state, customer, who):
		var parts: Array = _orders_in(state, ["mem2", "disk146"], "arrived")
		if not parts.is_empty():
			return "full_fit"
		return "full_order" if _orders_in(state, ["mem2", "disk146"], "ordered").is_empty() else "full_wait"
	return who + "_work"


## Nobody is being set up: what the firm is waiting for.
static func _between(state: Dictionary) -> String:
	var firm: Dictionary = state["firm"]
	var customers: Dictionary = firm["customers"]
	var chapter: Dictionary = firm["chapter"]
	if str(chapter["state"]) == "closed":
		if not bool(chapter["seen"]):
			return "chapter_end"
		if is_page_new(state):
			return "month_page"
		if str(customers["micke"].get("want", "")) == "more":
			return "micke_more"
		return "tomas_moved" if str(customers["tomas"].get("want", "")) == "moved" else "keep_on"
	if str(customers["ingegerd"]["state"]) != "paid":
		return "next_customer" if str(customers["gittan"]["state"]) == "paid" else "first_done"
	match str(firm["move"]["state"]):
		"none":
			return "tyres_wait"
		"shelf_up":
			return "move_server"
		"done":
			var months: Array = firm["months"]
			var last: Dictionary = months[-1] if not months.is_empty() else {}
			var red: bool = not last.is_empty() and int(last["day"]) > int(firm["move"]["day"]) and int(last["in"]) <= int(last["out"])
			return "month_red" if red else "month_wait"
	if not (firm["seen"] as Dictionary).has("tyre_note"):
		return "tyres_read"
	var shelf: Dictionary = bought(state, ["shelf"])
	if shelf.is_empty():
		return "shelf_order"
	return "shelf_wait" if str(shelf["state"]) == "ordered" else "shelf_up"


## What NoteSeenCommand is told when the page of the last month has been read.
static func page_key(state: Dictionary) -> String:
	var months: Array = state["firm"]["months"]
	return "month_%d" % int((months[-1] as Dictionary)["day"]) if not months.is_empty() else ""


## The month was added up the other day and nobody has looked at it. The one that closes the first
## part of the story has a step of its own, and a month without money has nothing to read.
static func is_page_new(state: Dictionary) -> bool:
	var firm: Dictionary = state["firm"]
	var months: Array = firm["months"]
	# At the clinic and after it the pages that are worth an evening have steps of their own.
	if months.is_empty() or GuideSites.is_on(state):
		return false
	var last: Dictionary = months[-1]
	var at: int = int(last["day"])
	return int(firm["day"]) - at <= PAGE_DAYS and int(last["in"]) + int(last["out"]) > 0 \
			and not (str(firm["chapter"]["state"]) == "closed" and at == int(firm["chapter"]["day"])) \
			and not (firm["seen"] as Dictionary).has(page_key(state))


## The step without the month's page, which keeps nobody in the garage.
static func step_after_page(state: Dictionary) -> String:
	return step(_as_if_seen(state, [page_key(state)]) if is_page_new(state) else state)


## The same state with these on the list of what has been seen. Only for asking: everything else in it is shared with the real one.
static func _as_if_seen(state: Dictionary, keys: Array) -> Dictionary:
	var then: Dictionary = state.duplicate()
	then["firm"] = (state["firm"] as Dictionary).duplicate()
	then["firm"]["seen"] = (state["firm"]["seen"] as Dictionary).duplicate()
	for key: String in keys:
		then["firm"]["seen"][key] = true
	return then


## The same, for the evenings that are passed over. A mail from somebody who had been told and lost
## by it all the same asks for nothing, so it waits for the next evening with something in it.
static func step_on_the_way(state: Dictionary) -> String:
	var next: String = step_after_page(state)
	if next != "late_read":
		return next
	var stop: Dictionary = state["firm"]["stops"][-1]
	return step_after_page(_as_if_seen(state, (stop["late_told"] as Array).map(func(who: String) -> String: return "mail_%s_late_%d" % [who, int(stop["day"])])))


## True the same evening the two networks came apart, until the player has seen what happens
## when somebody on a customer's machine tries to reach PC-1.
static func is_proof_due(state: Dictionary) -> bool:
	var net: Dictionary = state["firm"]["net"]
	return str(net["state"]) == NetStep.DONE and int(net["asked_day"]) >= 0 and int(net["day"]) == int(state["firm"]["day"]) \
			and not (state["firm"]["seen"] as Dictionary).has(SAW_THE_WALL) and not machine_of(state, "zeb").is_empty()


## Getting the switch and the router that can keep two networks apart.
static func _boxes_step(state: Dictionary, net: String) -> String:
	if not (state["firm"]["seen"] as Dictionary).has("mail_net"):
		return "net_read"
	match net:
		NetStep.ORDERED:
			return "net_wait"
		NetStep.HERE:
			return "net_fit"
	return "net_look" if can_look_before(state) and not (state["firm"]["seen"] as Dictionary).has(SAW_NO_WALL) else "net_order"


## True while Zeb's mail about our PCs has a button that shows how far his machine gets today.
static func can_look_before(state: Dictionary) -> bool:
	return str(state["firm"]["net"]["state"]) in [NetStep.ASKED, NetStep.ORDERED, NetStep.HERE] and not machine_of(state, "zeb").is_empty() \
			and str(state["devices"]["pc1"]["ports"]["eth0"]["ip"]) != ""


## True the evening the two networks came apart, when it has been looked at: the biggest job of
## the chapter is over, and somebody has to say so.
static func is_wall_done(state: Dictionary) -> bool:
	var net: Dictionary = state["firm"]["net"]
	return str(net["state"]) == NetStep.DONE and int(net["asked_day"]) >= 0 and int(net["day"]) == int(state["firm"]["day"]) \
			and (state["firm"]["seen"] as Dictionary).has(SAW_THE_WALL)


## The boxes are in. What is left is told by what still gets through, and by who does not get
## in any more.
static func _apart_step(state: Dictionary) -> String:
	return str(ApartPlan.of(state)["step"])


## The numbers and names his lines about the two networks need, all from what is set up now.
## A value that says nothing in this step is "". See the "net_" steps.
static func net_values(state: Dictionary) -> Dictionary:
	var devices: Dictionary = state["devices"]
	var firm: Dictionary = state["firm"]
	var net: Dictionary = firm["net"]
	var box: Dictionary = devices[NEW_ROUTER]
	var box_ports: Dictionary = box["ports"]
	var out: Dictionary = {}
	for key: String in ["items", "machine", "machine_ip", "customer", "pc", "pc_ip", "from_net", "to_net", "net", "net_ip", "net_range", "net_port",
			"server_port", "server_vlan", "pc_port", "pc_vlan", "free_port", "free_lan", "new_vlan", "new_ip", "server_ip", "suggest_ip",
			"rule_no", "rule_port", "rule_ip", "rule_should", "why", "ports_text"]:
		out[key] = ""
	if net.has("missing"):
		out["items"] = " and ".join(PackedStringArray(net["missing"] as Array))
	if not (net["reaches"] as Array).is_empty():
		var line: Dictionary = net["reaches"][0]
		for pair: Array in [["machine", "machine_name"], ["machine_ip", "machine_ip"], ["pc", "pc_name"], ["pc_ip", "pc_ip"], ["from_net", "from_net"], ["to_net", "to_net"], ["customer", "customer"]]:
			out[pair[0]] = str(line.get(pair[1], ""))
	elif not (net["cut_off"] as Array).is_empty():
		out["customer"] = str(net["cut_off"][0]["customer"])
		out["why"] = str(net["cut_off"][0]["text"])
	for pair: Array in [["server", SERVER], ["pc", "pc1"]]:
		var peer: String = str(devices[pair[1]]["ports"]["eth0"]["peer"])
		if peer.begins_with("switch/"):
			out[pair[0] + "_port"] = peer.get_slice("/", 1)
			out[pair[0] + "_vlan"] = str(int(devices["switch"]["ports"][peer.get_slice("/", 1)]["vlan"]))
	var free: Array = free_ports(state, "switch")
	out["free_port"] = str(free[0]).get_slice("/", 1) if not free.is_empty() else ""
	var taken: Array = []
	for other: Dictionary in box["nets"]:
		# One with a tag shares its port, so that one can still get a network without.
		if int(other["id"]) != RouterNet.FIRST and int(other["tag"]) == 0:
			taken.append(str(other["port"]))
	for port_name: String in box_ports:
		if port_name != "wan" and not bool(box_ports[port_name]["link"]) and not taken.has(port_name) and str(out["free_lan"]) == "":
			out["free_lan"] = port_name.trim_prefix("lan")
	var vlan: int = 10
	while (devices["switch"]["vlans"] as Array).any(func(known: Dictionary) -> bool: return int(known["id"]) == vlan):
		vlan += 10
	out["new_vlan"] = str(vlan)
	for third: int in range(10, 250, 10):
		var ip: int = Ip.parse("192.168.%d.1" % third)
		var mask: int = Ip.mask_from_prefix(24)
		if str(out["new_ip"]) == "" and not (box["nets"] as Array).any(
				func(other: Dictionary) -> bool: return Ip.overlaps(ip, mask, Ip.parse(str(other["ip"])), Ip.parse(str(other["mask"])))):
			out["new_ip"] = Ip.to_text(ip)
	if ApartPlan.early_gateway(state) != "":
		out["new_ip"] = ApartPlan.early_gateway(state)
	out["server_ip"] = str(devices[SERVER]["ports"]["eth0"]["ip"])
	var plan: Dictionary = ApartPlan.of(state)
	out.merge(ApartPlan.words(state, plan), true)
	if str(plan["lan"]) != "":
		out["free_lan"] = str(plan["lan"]).trim_prefix("lan")
	var about: Dictionary = plan["net"]
	var wrong: Dictionary = {}
	var line: Dictionary = plan["line"]
	for pair: Array in [["machine", "machine_name"], ["machine_ip", "machine_ip"], ["pc", "pc_name"], ["pc_ip", "pc_ip"], ["from_net", "from_net"], ["to_net", "to_net"], ["customer", "customer"]]:
		out[pair[0]] = str(line.get(pair[1], out[pair[0]]))
	match str(plan["step"]):
		"net_page":
			wrong = {"ip": out["server_ip"]}
		"net_own_pc":
			wrong = devices[plan["pc"]]["ports"]["eth0"]
		"net_address", "net_tag", "net_untag":
			wrong = plan["machine"]
			out["machine"] = str(wrong["name"])
			out["machine_ip"] = str(wrong["ip"])
			out["customer"] = str(wrong["customer"])
		"net_rules":
			out["customer"] = plan["customer"]
			out["rule_id"] = int(plan["rule"]["id"])
			for index: int in (box["rules"] as Array).size():
				if int(box["rules"][index]["id"]) == int(plan["rule"]["id"]):
					out["rule_no"] = str(index + 1)
			out["rule_port"] = str(int(plan["rule"]["port"]))
			out["rule_ip"] = str(plan["rule"]["to_ip"])
			out["rule_should"] = plan["ip"]
	if not about.is_empty():
		out["net"] = str(about["called"])
		out["net_ip"] = str(about["ip"])
		out["net_range"] = "%s/%d" % [Ip.to_text(Ip.network_of(Ip.parse(str(about["ip"])), Ip.parse(str(about["mask"])))), Ip.prefix_length(Ip.parse(str(about["mask"])))]
		out["net_port"] = str(about["port"]).trim_prefix("lan")
		if not wrong.is_empty():
			out["suggest_ip"] = _same_place_in(state, str(wrong["ip"]), about)
	return out


## An address on this network that nothing has, with the last part as in `old` when it can be.
static func _same_place_in(state: Dictionary, old: String, net: Dictionary) -> String:
	var taken: Dictionary = {}
	for id: String in state["devices"]:
		for port_name: String in state["devices"][id]["ports"]:
			if str(state["devices"][id]["ports"][port_name]["ip"]) != old:
				taken[Ip.parse(str(state["devices"][id]["ports"][port_name]["ip"]))] = true
	for machine: Dictionary in all_machines(state):
		if str(machine["ip"]) != old:
			taken[Ip.parse(str(machine["ip"]))] = true
	var mask: int = Ip.parse(str(net["mask"]))
	var low: int = Ip.network_of(Ip.parse(str(net["ip"])), mask) + 1
	var high: int = Ip.broadcast_of(Ip.parse(str(net["ip"])), mask) - 1
	var dhcp: Dictionary = net.get("dhcp", {"on": false})
	taken[Ip.parse(str(net["ip"]))] = true
	var wanted: int = low - 1 + (Ip.parse(old) & (~mask & Ip.FULL)) if Ip.parse(old) >= 0 else low
	for start: int in [wanted, low]:
		for place: int in 300:
			var ip: int = start + place
			var handed_out: bool = bool(dhcp["on"]) and ip >= Ip.parse(str(dhcp["first"])) and ip <= Ip.parse(str(dhcp["last"]))
			if ip >= low and ip <= high and not taken.has(ip) and not handed_out:
				return Ip.to_text(ip)
	return ""


## The router's inside networks that this device can be heard on without a router between.
static func nets_near(box: Dictionary, device_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for net: Dictionary in box.get("nets", []):
		if (net["near"] as Array).has(device_id):
			out.append(net)
	return out


## The network this PC belongs to: it can be heard there, and it and the router take each
## other for neighbours. {} when there is none.
static func own_net(state: Dictionary, device_id: String) -> Dictionary:
	for net: Dictionary in nets_near(state["devices"].get(NEW_ROUTER, {}), device_id):
		if _neighbours(net, state["devices"][device_id]["ports"]["eth0"]):
			return net
	return {}


## A name that leads to an address we no longer have is its own story: the ISP moved us. On
## a plan where that happens again, or on the one where it was the last time.
static func _trouble_step(state: Dictionary) -> String:
	var customer: Dictionary = state["firm"]["customers"][in_trouble(state)]
	if str((customer["trouble"] as Dictionary).get("code", "NAME_POINTS_ELSEWHERE")) != "NAME_POINTS_ELSEWHERE":
		var care: String = GuideCare.trouble(state, in_trouble(state))
		return care if care != "" else "trouble"
	return "address_stays" if bool(state["firm"]["fibre"]["fixed"]) else "address_moved"


## The customer who has been cut off the longest, or "". The first evening of an address that
## stays counts too, before anybody has had to write: see name_left_behind().
static func in_trouble(state: Dictionary) -> String:
	var found: String = ""
	var since: int = 0
	var customers: Dictionary = state["firm"]["customers"]
	for id: String in customers:
		var trouble: Dictionary = (customers[id] as Dictionary).get("trouble", {})
		# What a customer has asked for has its own step.
		if trouble.is_empty() or str((customers[id] as Dictionary).get("want", "")) != "":
			continue
		if found == "" or int(trouble["day"]) < since:
			found = id
			since = int(trouble["day"])
	return found if found != "" else name_left_behind(state)


## A customer who has got in before and whose name leads to an address that is not ours, now
## that we have one that stays, or "".
static func name_left_behind(state: Dictionary) -> String:
	if not bool(state["firm"]["fibre"]["fixed"]) or own_addresses(state)[0] == "":
		return ""
	for id: String in state["firm"]["customers"]:
		var customer: Dictionary = state["firm"]["customers"][id]
		if int(customer["reached_day"]) >= 0 and str(customer["want"]) == "" and str(customer["name_ip"]) != "" \
				and not own_addresses(state).has(str(customer["name_ip"])):
			return id
	return ""


## The machines on every server we have, in the order they were made.
static func all_machines(state: Dictionary) -> Array:
	var devices: Dictionary = state["devices"]
	var first: Array = (devices.get(SERVER, {}) as Dictionary).get("machines", [])
	var more: Array = (devices.get(Hosting.SECOND, {}) as Dictionary).get("machines", [])
	if more.is_empty():
		return first
	var out: Array = []
	out.append_array(first)
	out.append_array(more)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]).trim_prefix("vm").to_int() < str(b["id"]).trim_prefix("vm").to_int())
	return out


## True when this customer has a machine that is big enough, or one can still be made.
static func _fits(state: Dictionary, customer: Dictionary, who: String) -> bool:
	var machine: Dictionary = machine_of(state, who)
	if machine.is_empty():
		machine = stray_machine(state, who)
	# What the machine has already is only free again on the server it is on.
	for id: String in [SERVER, Hosting.SECOND]:
		var server: Dictionary = (state["devices"] as Dictionary).get(id, {})
		if not server.has("memory"):
			continue
		var is_here: bool = str(machine.get("host", SERVER)) == id
		var memory: int = int(server["memory"]["free"]) + (int(machine.get("memory", 0)) if is_here else 0)
		var disk: int = int(server["disk"]["free"]) + (int(machine.get("disk", 0)) if is_here else 0)
		if memory >= int(customer["memory"]) and disk >= int(customer["disk"]):
			return true
	return false


static func _orders_in(state: Dictionary, items: Array, order_state: String) -> Array:
	return ((state["firm"] as Dictionary)["orders"] as Array).filter(func(order: Dictionary) -> bool:
		return items.has(str(order["item"])) and str(order["state"]) == order_state)


## The newest machine made for this customer, or {}.
static func machine_of(state: Dictionary, who: String) -> Dictionary:
	var found: Dictionary = {}
	for raw: Variant in all_machines(state):
		if str((raw as Dictionary).get("customer", "")) == who:
			found = raw as Dictionary
	return found


## The newest machine that would do for this customer but is down as nobody's, or as somebody's
## who has another one already. {} when they have a machine, or when there is no such one. One
## that another customer gets in to is in use, whatever name stands on it.
static func stray_machine(state: Dictionary, who: String) -> Dictionary:
	var found: Dictionary = {}
	if not machine_of(state, who).is_empty():
		return found
	var customers: Dictionary = state["firm"]["customers"]
	var machines: Array = all_machines(state)
	for machine: Dictionary in machines:
		var owner: String = str(machine["customer"])
		if int(machine["memory"]) < int(customers[who]["memory"]) or int(machine["disk"]) < int(customers[who]["disk"]):
			continue
		if owner != "" and machines.filter(func(other: Dictionary) -> bool: return str(other["customer"]) == owner).size() < 2:
			continue
		if not customers.keys().any(func(other: String) -> bool: return other != who and _comes_in_to(state, other, str(machine["ip"]))):
			found = machine
	return found


## True when the rules lead this customer to the machine with this address.
static func _comes_in_to(state: Dictionary, who: String, ip: String) -> bool:
	return not (state["firm"]["customers"][who]["doors"] as Array).is_empty() and ip != "" \
			and [1, 2].any(func(outside: int) -> bool: return _doors_right(state["devices"][NEW_ROUTER], state["firm"]["customers"][who], outside, ip, false))


## True when the router has another second address than the one the ISP gave us.
static func has_wrong_second(state: Dictionary) -> bool:
	var ordered: Dictionary = state["firm"]["fibre"]["extra"]
	return str(ordered["state"]) == "active" and own_addresses(state)[1] != "" and own_addresses(state)[1] != str(ordered["ip"])


## What stands between this customer and their machine, as far as Jocke can see from his
## chair: "machine", "owner" when there is one that is not down as theirs, "small", "same" when something
## else has its address, "off", "door" for the router's rules, "name" when the rules are
## right at one of our addresses but the customer's name leads to another, or "ask".
static func hint(state: Dictionary, who: String) -> String:
	var customer: Dictionary = state["firm"]["customers"][who]
	var machine: Dictionary = machine_of(state, who)
	if machine.is_empty():
		return "machine" if stray_machine(state, who).is_empty() else "owner"
	if int(machine["memory"]) < int(customer["memory"]) or int(machine["disk"]) < int(customer["disk"]):
		return "small"
	if not holder_of(state, str(machine["ip"]), str(machine["id"])).is_empty():
		return "same"
	if not bool(machine["on"]):
		return "off"
	var box: Dictionary = state["devices"][NEW_ROUTER]
	var right: Array[String] = _right_addresses(state, who)
	var own: Array[String] = own_addresses(state)
	var no_second: bool = has_wrong_second(state) or (own[1] == "" and str(state["firm"]["fibre"]["extra"]["state"]) == "active")
	if no_second and not right.has(own[0]) and _doors_right(box, customer, 2, str(machine["ip"])):
		return "second"
	if right.is_empty():
		return "door"
	return "ask" if right.has(name_leads_to(state, who)) else "name"


## Who has this address in here already: {"id", "name", "customer"}, or {} when nobody has. `but`
## is the machine that is asking. A PC or router port without a cable is on no network, so it does not count.
static func holder_of(state: Dictionary, ip: String, but: String = "") -> Dictionary:
	if Ip.parse(ip) < 0:
		return {}
	var devices: Dictionary = state["devices"]
	for machine: Dictionary in all_machines(state):
		if str(machine["id"]) != but and str(machine["ip"]) == ip:
			return {"id": str(machine["id"]), "name": str(machine["name"]), "customer": str(machine["customer"])}
	for id: String in devices:
		var device: Dictionary = devices[id]
		if id == NEW_ROUTER:
			if bool(device.get("present", false)) and (device.get("nets", []) as Array).any(func(net: Dictionary) -> bool: return str(net["ip"]) == ip):
				return {"id": id, "name": str(device["name"]), "customer": ""}
			continue
		if not (device.get("ports", null) is Dictionary) or id == "fibre":
			continue
		for port_name: String in device["ports"]:
			var port: Dictionary = device["ports"][port_name]
			if str(port.get("ip", "")) == ip and bool(port.get("link", false)):
				return {"id": id, "name": str(device["name"]), "customer": ""}
	return {}


## A running machine with the address of our own PC or of the server keeps the PC away from the server's
## page, so the machine cannot be changed there. Which of the two has to give way, or "".
static func locked_out_by(state: Dictionary, who: String) -> String:
	var machine: Dictionary = theirs(state, who)
	var holder: String = "" if machine.is_empty() or not bool(machine["on"]) else str(holder_of(state, str(machine["ip"]), str(machine["id"])).get("id", ""))
	return holder if holder in ["pc1", SERVER] else ""


## Which of our two addresses this customer should come in at, 1 or 2: the first, unless what they
## need there is somebody else's.
static func outside_for(state: Dictionary, who: String) -> int:
	return 2 if (state["firm"]["customers"][who]["doors"] as Array).any(func(door: Dictionary) -> bool: return _is_someone_elses(state, who, 1, door)) else 1


## What has to be done to the router's list before this customer gets all the way in, at the address
## that is meant for them: {"do", "outside", "wanted", "rule", "no", "good", "good_no"}. "do" is
##   "add": a rule is missing, "wanted" is that rule
##   "change": the rule with the id "rule" has to become "wanted"
##   "remove": "rule" is read before "good", which is right, and nobody needs it
##   "open": the same, but it lies after it and lets in people who may not
##   "move": "rule" is read before "good" and has to stay, so "good" has to stand above it
## "no" and "good_no" are where the two stand in the list. {} when nothing is wrong.
static func rule_advice(state: Dictionary, who: String) -> Dictionary:
	var customer: Dictionary = state["firm"]["customers"][who]
	var machine: Dictionary = theirs(state, who)
	if machine.is_empty():
		return {}
	var ip: String = str(machine["ip"])
	var box: Dictionary = state["devices"][NEW_ROUTER]
	var rules: Array = box.get("rules", [])
	var home: String = str(customer["home"])
	var only: String = str(customer["only_from"])
	var outside: int = outside_for(state, who)
	for door: Dictionary in customer["doors"]:
		var is_open: bool = only != "" and _leads_to(box, door, outside, "", ip)
		if _leads_to(box, door, outside, home, ip) and not is_open:
			continue
		var proto: String = str(door["proto"])
		var port: int = int(door["port"])
		var wanted: Dictionary = FirewallRule.tidy({"action": "allow", "from": only if only != "" else "any", "outside": outside,
				"proto": proto, "port": port, "to_ip": ip, "to_port": int(door["inside"])})
		var first: Dictionary = FirewallRule.deciding(rules, "" if is_open else home, outside, proto, port)
		var good: Dictionary = {}
		for rule: Dictionary in rules:
			if good.is_empty() and rule != first and FirewallRule.misses(rule, home, outside, proto, port).is_empty() and str(rule["action"]) == FirewallRule.ALLOW \
					and str(rule["to_ip"]) == ip and FirewallRule.inside_port(rule, port) == int(door["inside"]) and (only == "" or str(rule["from"]) == only):
				good = rule
		var out: Dictionary = {"do": "add", "outside": outside, "wanted": wanted, "rule": -1, "no": 0, "good": int(good.get("id", -1)), "good_no": rules.find(good) + 1}
		if first.is_empty():
			# One that leads to their machine and helps nobody was meant for this, with something wrong in it.
			for rule: Dictionary in rules:
				if str(rule["to_ip"]) == ip and out["do"] == "add" and not _is_needed(state, rule):
					out.merge({"do": "change", "rule": int(rule["id"]), "no": rules.find(rule) + 1}, true)
			return out
		out.merge({"rule": int(first["id"]), "no": rules.find(first) + 1}, true)
		var is_free: bool = int(first["port"]) != 0 and not _is_needed(state, first, who)
		if is_open:
			out["do"] = "change" if good.is_empty() else "open"
		elif is_free:
			out["do"] = "change" if good.is_empty() else "remove"
		elif not good.is_empty():
			out["do"] = "move"
		return out
	return {}


## True when somebody else than `but` comes in by this rule, or has one of their ports let in by it.
static func _is_needed(state: Dictionary, rule: Dictionary, but: String = "") -> bool:
	var rules: Array = state["devices"][NEW_ROUTER]["rules"]
	for other: String in state["firm"]["customers"]:
		var them: Dictionary = state["firm"]["customers"][other]
		var machine: Dictionary = theirs(state, other)
		if other == but or machine.is_empty() or str(rule["to_ip"]) != str(machine["ip"]):
			continue
		# Somebody whose name leads to our other address does not come in here.
		var own: Array[String] = own_addresses(state)
		if own.has(name_leads_to(state, other)) and own[int(rule["outside"]) - 1] != name_leads_to(state, other):
			continue
		for door: Dictionary in them["doors"]:
			if FirewallRule.deciding(rules, str(them["home"]), int(rule["outside"]), str(door["proto"]), int(door["port"])) == rule:
				return true
	return false


## Our first and our second address, "" for one there is not.
static func own_addresses(state: Dictionary) -> Array[String]:
	var wan: Dictionary = state["devices"][NEW_ROUTER]["wan"]
	return [str(wan["ip"]), str(wan.get("extra_ip", ""))]


## Where this customer's name leads. Until somebody says otherwise that is our first address.
static func name_leads_to(state: Dictionary, who: String) -> String:
	var name_ip: String = str(state["firm"]["customers"][who]["name_ip"])
	return name_ip if name_ip != "" else own_addresses(state)[0]


## Our addresses where everything this customer needs leads to their own machine. `alone` is
## whether a way in that is meant for them only may not be open to others as well.
static func _right_addresses(state: Dictionary, who: String, alone: bool = true) -> Array[String]:
	var out: Array[String] = []
	var machine: Dictionary = customer_machine(state) if who == "micke" else machine_of(state, who)
	for outside: int in [1, 2]:
		var own: String = own_addresses(state)[outside - 1]
		if own != "" and not machine.is_empty() and _doors_right(state["devices"][NEW_ROUTER], state["firm"]["customers"][who], outside, str(machine["ip"]), alone):
			out.append(own)
	return out


## True when every door this customer needs leads to their machine from one of the router's
## addresses. Where only they may get in, nobody else may be led to the same place.
static func _doors_right(box: Dictionary, customer: Dictionary, outside: int, ip: String, alone: bool = true) -> bool:
	for raw: Variant in customer["doors"] as Array:
		var door: Dictionary = raw as Dictionary
		if not _leads_to(box, door, outside, str(customer["home"]), ip):
			return false
		if alone and str(customer["only_from"]) != "" and _leads_to(box, door, outside, "", ip):
			return false
	return true


## True when the first rule that fits this door leads to the machine and the port it should.
## `from` "" stands for somebody nobody knows.
static func _leads_to(box: Dictionary, door: Dictionary, outside: int, from: String, ip: String) -> bool:
	var port: int = int(door["port"])
	var rule: Dictionary = FirewallRule.deciding(box.get("rules", []) as Array, from, outside, str(door["proto"]), port)
	return not rule.is_empty() and str(rule["action"]) == FirewallRule.ALLOW and str(rule["to_ip"]) == ip \
			and FirewallRule.inside_port(rule, port) == int(door.get("inside", port))


## Which of our addresses this customer's name can be sent to: those where the rules lead to
## their own machine, and not the one it leads to already. A name that leads to an address that
## is not ours can always be brought home. While no rule is right yet, that is to any address
## where the ports they need are nobody else's.
static func name_choices(state: Dictionary, who: String) -> Array[String]:
	var out: Array[String] = []
	var now: String = name_leads_to(state, who)
	var own: Array[String] = own_addresses(state)
	var right: Array[String] = _right_addresses(state, who, false)
	var machine: Dictionary = customer_machine(state) if who == "micke" else machine_of(state, who)
	for outside: int in [1, 2]:
		var ip: String = own[outside - 1]
		if ip == "" or ip == now:
			continue
		if right.has(ip) or (right.is_empty() and not machine.is_empty() and not own.has(now) and not _leads_elsewhere(state, state["firm"]["customers"][who], who, outside)):
			out.append(ip)
	return out


## True when a port this customer needs leads to a machine that is somebody else's, or leads
## to none at the moment and is one that somebody else's visitors come in by.
static func _leads_elsewhere(state: Dictionary, customer: Dictionary, who: String, outside: int) -> bool:
	for door: Dictionary in customer["doors"]:
		var rule: Dictionary = FirewallRule.deciding(state["devices"][NEW_ROUTER]["rules"], str(customer["home"]), outside, str(door["proto"]), int(door["port"]))
		var found: bool = false
		if str(rule.get("action", "")) == FirewallRule.ALLOW:
			for machine: Dictionary in all_machines(state):
				if str(machine["ip"]) == str(rule["to_ip"]):
					found = true
					if not str(machine["customer"]) in ["", who]:
						return true
		if not found and _is_someone_elses(state, who, outside, door):
			return true
	return false


## True when another customer who gets in has their name on this address and the same port.
static func _is_someone_elses(state: Dictionary, who: String, outside: int, door: Dictionary) -> bool:
	var wan: Dictionary = state["devices"][NEW_ROUTER]["wan"]
	var ip: String = str(wan["ip"]) if outside == 1 else str(wan.get("extra_ip", ""))
	for other: String in state["firm"]["customers"]:
		var them: Dictionary = state["firm"]["customers"][other]
		if other == who or int(them["reached_day"]) < 0:
			continue
		# Micke's name has always led to the first one.
		if str(them["name_ip"]) != ip and not (str(them["name_ip"]) == "" and outside == 1):
			continue
		for theirs: Dictionary in them["doors"]:
			if str(theirs["proto"]) == str(door["proto"]) and int(theirs["port"]) == int(door["port"]):
				return true
	return false


## The machine that is big enough for Micke: a running one first, then the newest.
static func customer_machine(state: Dictionary) -> Dictionary:
	var found: Dictionary = {}
	var his: Dictionary = state["firm"]["customers"]["micke"]
	for raw: Variant in all_machines(state):
		var machine: Dictionary = raw as Dictionary
		if int(machine["memory"]) < int(his["memory"]) or int(machine["disk"]) < int(his["disk"]) or not str(machine.get("customer", "")) in ["", "micke"]:
			continue
		if found.is_empty() or bool(machine["on"]) or not bool(found["on"]):
			found = machine
	return found


## The machine this customer comes in on. Micke's does not have to be down as his yet.
static func theirs(state: Dictionary, who: String) -> Dictionary:
	var his: Dictionary = customer_machine(state) if who == "micke" else {}
	return his if not his.is_empty() else machine_of(state, who)


## True when the rules lead Micke to a machine that would do for him, on all he needs. It does not
## have to be the one that customer_machine() would pick. With `running` it has to be on.
static func _micke_led_in(state: Dictionary, running: bool = false) -> bool:
	var his: Dictionary = state["firm"]["customers"]["micke"]
	return all_machines(state).any(func(machine: Dictionary) -> bool:
		return str(machine["customer"]) in ["", "micke"] and (bool(machine["on"]) or not running) and int(machine["memory"]) >= int(his["memory"]) and int(machine["disk"]) >= int(his["disk"]) \
				and [1, 2].any(func(outside: int) -> bool: return own_addresses(state)[outside - 1] != "" and _doors_right(state["devices"][NEW_ROUTER], his, outside, str(machine["ip"]))))


## The day the owner answered Micke's mail, or -1. It is kept as "mail_reply_<day>".
static func reply_day(state: Dictionary) -> int:
	for key: Variant in (state.get("firm", {}) as Dictionary).get("seen", {}) as Dictionary:
		if str(key).begins_with(REPLY_KEY):
			return str(key).trim_prefix(REPLY_KEY).to_int()
	return -1


## The time the owner answered Micke's first mail and the time he wrote back, that evening, in
## minutes after midnight: {"at", "back_at"}. -1 before it, and in a game from before the time
## was kept.
static func reply_times(state: Dictionary) -> Dictionary:
	return (state["firm"] as Dictionary).get("reply", {"at": -1, "back_at": -1})


## What the last closed month came to: "month", "in" and "out" in kronor, and "month_in" and
## "month_out" as text for a line. {} before the first one.
static func month_values(state: Dictionary) -> Dictionary:
	var months: Array = state["firm"]["months"]
	if months.is_empty():
		return {}
	var last: Dictionary = months[-1]
	# The day after the 25th before it, or the evening the firm began.
	var since: int = int((months[-2] as Dictionary)["day"]) + 1 if months.size() > 1 else 0
	return {"since": _short_date(since), "until": _short_date(int(last["day"])), "month": str(last["month"]), "in": int(last["in"]), "out": int(last["out"]), "month_in": _kronor(int(last["in"])), "month_out": _kronor(int(last["out"]))}


## How the last month went beside the one before it, for what is said about it: "unpaid", "red",
## "first", "same", "up" or "down". And the sums: "month_left" is what was left, "month_more" how much
## that is above or below the month before, "unpaid" who did not pay.
static func month_page_values(state: Dictionary) -> Dictionary:
	var out: Dictionary = month_values(state)
	if out.is_empty():
		return out
	var months: Array = state["firm"]["months"]
	var left: int = int(out["in"]) - int(out["out"])
	var before: Dictionary = months[-2] if months.size() > 1 else {}
	var more: int = left - (int(before["in"]) - int(before["out"])) if not before.is_empty() else 0
	out.merge({"month_left": _kronor(absi(left)), "month_more": _kronor(absi(more)), "unpaid": (months[-1] as Dictionary).get("not_paid", []),
			"month_before": str(before.get("month", "")), "about": "same"})
	if not (out["unpaid"] as Array).is_empty():
		out["about"] = "unpaid"
	elif left < 0:
		out["about"] = "red"
	elif before.is_empty():
		out["about"] = "first"
	elif more != 0:
		out["about"] = "up" if more > 0 else "down"
	return out


## "26 March"
static func _short_date(day: int) -> String:
	var date: Dictionary = GameDate.of(day)
	return "%d\u00a0%s" % [date["day"], date["month_name"]]


## "1 345 kr", with gaps that do not break over two lines.
static func _kronor(amount: int) -> String:
	var left: String = str(amount)
	var out: String = ""
	while left.length() > 3:
		out = "\u00a0" + left.right(3) + out
		left = left.left(-3)
	return left + out + "\u00a0kr"


## The newest order for one of these items that the firm still has (ordered, arrived or
## placed), or {}.
static func bought(state: Dictionary, items: Array) -> Dictionary:
	var found: Dictionary = {}
	for raw: Variant in (state.get("firm", {}) as Dictionary).get("orders", []) as Array:
		var order: Dictionary = raw as Dictionary
		if items.has(str(order["item"])) and not str(order["state"]) in ["returned", "broken"]:
			found = order
	return found


## The first inside port of the new router whose cable goes to a device whose port id
## starts with `prefix`, or "".
static func _lan_peer(box: Dictionary, prefix: String) -> String:
	for port_name: String in box["ports"]:
		if port_name != "wan" and str(box["ports"][port_name]["peer"]).begins_with(prefix):
			return port_name
	return ""


## How far along `step_id` is: its place in STEPS. A detour counts as the step it belongs to.
static func stage(step_id: String) -> int:
	if GuideCare.owns(step_id):
		return STEPS.size() + GuideSites.STEPS.size() + MillGuide.STEPS.size() + GuideErrands.STEPS.size() + GuideZeb.STEPS.size() + GuideCare.place_of(step_id)
	if GuideZeb.STEPS.has(step_id):
		return STEPS.size() + GuideSites.STEPS.size() + MillGuide.STEPS.size() + GuideErrands.STEPS.size() + GuideZeb.STEPS.find(step_id)
	if GuideErrands.STEPS.has(step_id):
		return STEPS.size() + GuideSites.STEPS.size() + MillGuide.STEPS.size() + GuideErrands.STEPS.find(step_id)
	if GuideSites.owns(step_id):
		return STEPS.size() + (GuideSites.STEPS.size() + MillGuide.STEPS.find(step_id) if MillGuide.owns(step_id) else GuideSites.STEPS.find(step_id))
	return STEPS.find(str(DETOURS.get(step_id, step_id)))


## Where the step happens.
##   {"kind": "cable", "from": [port ids], "to": [port ids], "to_group": bool, "pull": bool}
##   {"kind": "pc", "device": "pc1", "window": "settings" or "console", "field": "ip" or "gateway" or ""}
##   {"kind": "router", "port": "eth0" or "eth1"}
##   {"kind": "switch", "field": "vlan" or "ports"}: the switch's own sheet
##   {"kind": "none"}
## For a cable, either end may be plugged first. "pull" means the first end is a plug
## that is in the wrong socket now.
static func targets(state: Dictionary) -> Dictionary:
	var devices: Dictionary = state["devices"]
	if GuideCare.owns(step(state)):
		return GuideCare.targets(state, step(state))
	if GuideZeb.STEPS.has(step(state)):
		return GuideZeb.targets(state, step(state))
	if GuideErrands.STEPS.has(step(state)):
		return GuideErrands.targets(state, step(state))
	if GuideSites.owns(step(state)):
		return GuideSites.targets(state, step(state))
	match step(state):
		"cable_pc1":
			return {"kind": "cable", "from": ["pc1/eth0"], "to": free_ports(state, "switch"), "to_group": true, "pull": false}
		"cable_pc2":
			return {"kind": "cable", "from": ["pc2/eth0"], "to": free_ports(state, "switch"), "to_group": true, "pull": false}
		"pc1_in_router", "pc1_to_switch":
			return {"kind": "cable", "from": [_peer(state, "pc1/eth0")], "to": free_ports(state, "switch"), "to_group": true, "pull": true}
		"pc2_in_router":
			return {"kind": "cable", "from": [_peer(state, "pc2/eth0")], "to": free_ports(state, "switch"), "to_group": true, "pull": true}
		"eth1_taken":
			return {"kind": "cable", "from": ["router/" + far_port(state)], "to": [], "to_group": false, "pull": true}
		"cable_router":
			return {"kind": "cable", "from": ["router/" + near_port(state)], "to": free_ports(state, "switch"), "to_group": true, "pull": false}
		"move_pc2":
			var peer: String = str(devices["pc2"]["ports"]["eth0"]["peer"])
			var goal: Array = [] if bool(devices["router"]["ports"][far_port(state)]["link"]) else ["router/" + far_port(state)]
			if peer == "":
				return {"kind": "cable", "from": ["pc2/eth0"], "to": goal, "to_group": false, "pull": false}
			return {"kind": "cable", "from": [peer], "to": goal, "to_group": false, "pull": true}
		"pc1_too_wide":
			return {"kind": "pc", "device": "pc1", "window": "settings", "field": "mask" if is_only_mask_wide(state) else "ip"}
		"address_pc1", "same_address_pc1", "wrong_network_pc1":
			return {"kind": "pc", "device": "pc1", "window": "settings", "field": "ip"}
		"wrong_mask_pc1":
			return {"kind": "pc", "device": "pc1", "window": "settings", "field": "ip" if is_all_wrong(state) else "mask"}
		"gateway_pc1":
			return {"kind": "pc", "device": "pc1", "window": "settings", "field": "gateway"}
		"ping_pc2", "ping_router", "ping_far":
			return {"kind": "pc", "device": "pc1", "window": "console", "field": ""}
		"address_router", "wrong_network_router", "same_address_router", "eth0_too_wide":
			return {"kind": "router", "port": near_port(state)}
		"address_eth1", "eth1_in_the_way", "wrong_network_eth1":
			return {"kind": "router", "port": far_port(state)}
		"request":
			return {"kind": "thing", "thing": "mail"}
		"order_fibre":
			return {"kind": "thing", "thing": "leaflet"}
		"wait_fibre", "wait_router":
			return {"kind": "thing", "thing": "calendar"}
		"ingegerd_read":
			if not (state["firm"]["seen"] as Dictionary).has("letter_ingegerd"):
				return {"kind": "thing", "thing": "paper_letter"}
			return _by_kind("ingegerd_read")
		"router_full", "fibre_in_old_router", "fibre_in_switch", "bought_switch":
			return {"kind": "thing", "thing": "pricelist"}
		"place_router":
			return {"kind": "carry", "order": int(bought(state, ["r5", "r5g"])["id"])}
		"cable_wan":
			return _move_cable(state, "fibre/lan", [NEW_ROUTER + "/wan"], false)
		"cable_lan":
			# The cable that ran from the big switch to the old router moves to the new one.
			var goal: Array = [NEW_ROUTER + "/lan1"] if not bool(devices[NEW_ROUTER]["ports"]["lan1"]["link"]) else free_ports(state, NEW_ROUTER, "wan")
			for port_name: String in ["eth0", "eth1"]:
				if str(devices["router"]["ports"][port_name]["peer"]).begins_with("switch/"):
					return {"kind": "cable", "from": ["router/" + port_name], "to": goal, "to_group": false, "pull": true}
			return {"kind": "cable", "from": goal, "to": free_ports(state, "switch"), "to_group": true, "pull": false}
		"wan_taken":
			return {"kind": "cable", "from": [NEW_ROUTER + "/wan"], "to": [], "to_group": false, "pull": true}
		"old_router_left":
			return {"kind": "cable", "from": [_left_in_switch(state)], "to": [], "to_group": false, "pull": true}
		"cable_pc1_back":
			return _move_cable(state, "pc1/eth0", free_ports(state, "switch"), true)
		"cable_pc2_back":
			return _move_cable(state, "pc2/eth0", free_ports(state, "switch"), true)
		"net_read", "net_look", "net_proof":
			return {"kind": "pc", "device": "pc1", "window": "mail", "field": ""}
		"net_order":
			return {"kind": "thing", "thing": "pricelist"}
		"net_wait":
			return {"kind": "thing", "thing": "calendar"}
		"net_fit":
			return {"kind": "thing", "thing": "network"}
		"net_router", "net_reach", "net_open":
			return {"kind": "router5", "field": "nets" if step(state) == "net_router" else "reach"}
		"net_cable":
			var goal: String = "%s/%s" % [NEW_ROUTER, ApartPlan.of(state)["net"]["port"]]
			return {"kind": "cable", "from": [goal], "to": free_ports(state, "switch"), "to_group": true, "pull": false}
		"net_back":
			var ends: Dictionary = ApartPlan.of(state)
			var back: String = ApartPlan._port_in(state, int(ends["vlan"]))
			return {"kind": "cable", "from": ["%s/%s" % [NEW_ROUTER, ends["lan"]]], "to": ["switch/" + back] if back != "" else free_ports(state, "switch"), "to_group": false, "pull": false}
		"net_page":
			return {"kind": "server"}
		"net_address", "net_tag", "net_untag":
			return {"kind": "pc", "device": "pc1", "window": "server", "field": ""}
		"net_link":
			return {"kind": "switch", "field": "ports"}
		"net_rules":
			return {"kind": "router5", "field": "rules", "rule": int((ApartPlan.of(state)["rule"] as Dictionary).get("id", -1))}
		"net_own_pc":
			var pc: String = ApartPlan.of(state)["pc"]
			if str(devices[pc]["ports"]["eth0"]["peer"]) == "":
				return {"kind": "cable", "from": [pc + "/eth0"], "to": free_ports(state, "switch"), "to_group": true, "pull": false}
			if pc != "pc1" or ApartPlan.vlan_of(state, pc) != int(ApartPlan.of(state)["vlan"]):
				return {"kind": "switch", "field": "ports"}
			return {"kind": "pc", "device": "pc1", "window": "settings", "field": "ip"}
		"net_vlan", "net_server":
			return {"kind": "switch", "field": "vlan" if step(state) == "net_vlan" else "ports"}
		"router_inside", "router_still_factory":
			return {"kind": "router5", "field": "lan"}
		"router_internet", "internet_wrong":
			return {"kind": "router5", "field": "internet_fixed" if bool(state["firm"]["fibre"]["fixed"]) else "internet"}
		"nat_off":
			if bool(devices[NEW_ROUTER]["nat"]):
				return {"kind": "router5", "field": "nat"}
			return {"kind": "pc", "device": "pc1", "window": "console", "field": ""}
		"nat_on":
			if not bool(devices[NEW_ROUTER]["nat"]):
				return {"kind": "router5", "field": "nat"}
			return {"kind": "pc", "device": "pc1", "window": "console", "field": ""}
		"pc_gateway":
			return {"kind": "pc", "device": "pc1", "window": "settings", "field": "gateway"}
		"pc1_no_address", "pc1_to_router":
			return {"kind": "pc", "device": "pc1", "window": "settings", "field": "ip"}
		"set_dns", "wrong_dns":
			return {"kind": "pc", "device": "pc1", "window": "settings", "field": "dns"}
		"read_ad":
			return {"kind": "thing", "thing": "advert"}
		"wait_server", "wait_micke", "micke_home", "wait_payment":
			return {"kind": "thing", "thing": "calendar"}
		"place_server":
			return {"kind": "carry", "order": int(bought(state, ["t140"])["id"])}
		"shelf_up":
			return {"kind": "carry", "order": int(bought(state, ["shelf"])["id"])}
		"level_server":
			return {"kind": "thing", "thing": "puck"}
		"power_server", "server_address", "server_wrong_network", "server_same_address":
			return {"kind": "server"}
		"cable_server":
			return _move_cable(state, SERVER + "/eth0", free_ports(state, "switch"), true)
		"cable_laptop":
			return {"kind": "cable", "from": [LAPTOP + "/eth0"], "to": free_ports(state, "switch"), "to_group": true, "pull": false}
		"talk_micke", "name_firm", "micke_inside":
			return {"kind": "micke"}
		"dhcp_on", "dhcp_overlap":
			return {"kind": "router5", "field": "dhcp"}
		"open_door":
			return _rule_target(state, "micke")
		"make_machine", "machine_too_small", "start_machine":
			return {"kind": "pc", "device": "pc1", "window": "server", "field": ""}
		"ask_micke", "name_elsewhere", "gittan_answer", "zeb_answer", "tomas_answer", "ingegerd_answer", "minded_read", "late_read":
			return {"kind": "pc", "device": "pc1", "window": "mail", "field": ""}
		"write_invoice":
			return {"kind": "thing", "thing": "invoice"}
		"chapter_end":
			return {"kind": "thing", "thing": "cashbook"}
		"ping_server":
			return {"kind": "pc", "device": "pc1", "window": "console", "field": ""}
		"ping_gateway", "ping_name", "ping_name_again":
			return {"kind": "pc", "device": "pc1", "window": "console", "field": ""}
		"box_here":
			return {"kind": "carry", "order": int(box_today(state)["id"])}
		"gittan_plan", "gittan_address":
			return {"kind": "thing", "thing": "leaflet"}
		"gittan_second":
			return {"kind": "router5", "field": "second"}
		"full_order", "shelf_order":
			return {"kind": "thing", "thing": "pricelist"}
		"full_fit":
			return {"kind": "thing", "thing": "parts"}
		"fit_off", "fit_in", "fit_on", "move_off", "move_on":
			return {"kind": "server"}
		"move_pull":
			return {"kind": "cable", "from": ["server/eth0"], "to": [], "to_group": false, "pull": true}
		"move_lift":
			return {"kind": "thing", "thing": "shelf"}
		"move_plug", "fit_plug":
			return {"kind": "cable", "from": ["server/eth0"], "to": [str(state["firm"]["stop"]["port"])], "to_group": false, "pull": _peer(state, "server/eth0") != ""}
		"move_server":
			return {"kind": "thing", "thing": "shelf"}
		"tyres_read":
			return {"kind": "thing", "thing": "tyre_note"}
		"month_red", "month_page":
			return {"kind": "thing", "thing": "cashbook"}
		"trouble", "address_moved", "address_stays":
			return {"kind": "pc", "device": "pc1", "window": "mail", "field": ""}
		"night_look":
			return {"kind": "thing", "thing": "light_switch"}
		"night_wait":
			return {"kind": "none"}
		"night_door":
			return {"kind": "thing", "thing": "garage_door"}
		"night_roll":
			return {"kind": "thing", "thing": "trailer"}
		"night_lead":
			return {"kind": "thing", "thing": "generator_outlet"}
		"night_wall":
			return {"kind": "thing", "thing": "wall_plug"}
		"night_start":
			return {"kind": "thing", "thing": "generator_start"}
		"night_plugs", "night_needed":
			return {"kind": "thing", "thing": "power_strip"}
		"night_reach":
			return _night_reach_target(state)
		"night_tell", "night_ringing":
			return {"kind": "thing", "thing": "phone"}
		"night_home":
			return {"kind": "thing", "thing": "calendar"}
	if step(state).ends_with("_work"):
		return _where_to_work(state, str(state["firm"]["current"]))
	if unread_first(state, step(state)) != "":
		return {"kind": "pc", "device": "pc1", "window": "mail", "field": ""}
	if step(state) in ["micke_more", "tomas_moved"]:
		return _where_to_work(state, step(state).get_slice("_", 0))
	return _by_kind("first_stamp" if step(state) == "first_done" and waits_for_stamp(state) else step(state))


## Where what is left to do for the customer who is being set up is done.
static func _where_to_work(state: Dictionary, who: String) -> Dictionary:
	match hint(state, who):
		"door":
			return _rule_target(state, who)
		"same":
			match locked_out_by(state, who):
				"pc1":
					return {"kind": "pc", "device": "pc1", "window": "settings", "field": "ip"}
				SERVER:
					return {"kind": "server"}
		"second":
			return {"kind": "router5", "field": "second"}
		"name", "ask":
			return {"kind": "pc", "device": "pc1", "window": "mail", "field": ""}
	return {"kind": "pc", "device": "pc1", "window": "server", "field": ""}


## The mail that has come from a customer and has to be read before this step makes sense, as its id,
## or "": that they got in, before the invoice, and what they want, before it is done.
static func unread_first(state: Dictionary, step_id: String) -> String:
	var mail: String = {"micke_more": "micke_more", "tomas_moved": "tomas_moved"}.get(step_id, "")
	if step_id == "zeb_work" and not hint(state, "zeb") in ["ask", "name"]:
		mail = "zeb_answered"  # which port the game uses stands there and nowhere else
	elif step_id.ends_with("_invoice") and step_id != "write_invoice":
		mail = step_id.trim_suffix("_invoice") + "_works"
	elif step_id in ["trouble", "address_moved", "address_stays"] and in_trouble(state) != "":
		var who: String = in_trouble(state)
		var trouble: Dictionary = (state["firm"]["customers"][who] as Dictionary).get("trouble", {})
		if not trouble.is_empty():
			mail = "%s_trouble_%d" % [who, int(trouble["day"])]
	return "" if (state["firm"]["seen"] as Dictionary).has("mail_" + mail) else mail


## The router's list, at the rule that something has to be done to, or at the form for a new one.
static func _rule_target(state: Dictionary, who: String) -> Dictionary:
	var advice: Dictionary = rule_advice(state, who)
	match str(advice.get("do", "add")):
		"change", "remove", "open":
			return {"kind": "router5", "field": "rules", "rule": int(advice["rule"])}
		"move":
			return {"kind": "router5", "field": "rules", "rule": int(advice["good"])}
	return {"kind": "router5", "field": "rules"}


## The steps that come once for every customer: a mail, an invoice, or going home.
static func _by_kind(step_id: String) -> Dictionary:
	if step_id == "first_stamp":
		return {"kind": "thing", "thing": "invoice_copy"}
	if is_idle(step_id):
		return {"kind": "thing", "thing": "calendar"}
	if step_id.ends_with("_invoice"):
		return {"kind": "thing", "thing": "invoice"}
	if step_id.ends_with("_read"):
		return {"kind": "pc", "device": "pc1", "window": "mail", "field": ""}
	return {"kind": "none"}


## Where the cable in the player's hand can go. `held` is the port its other end is in. It is what the
## step asks for when the cable fits it. A cable that comes before its turn is right as well, and
## goes where it will be needed. {} when nothing is waiting for it.
static func held_target(state: Dictionary, held: String) -> Dictionary:
	var target: Dictionary = targets(state)
	if str(target["kind"]) == "cable":
		if (target["from"] as Array).has(held) or ((target["to"] as Array).has(held) and not bool(target["pull"])):
			return target
		if (target["to"] as Array).is_empty() and held.begins_with("switch/"):
			return {}  # just pulled out, to be put away
	var goals: Array = _early_goals(state, held)
	if goals.is_empty():
		goals = _missing_goals(state, held)
	if goals.is_empty():
		goals = _new_server_goals(state, held, str(target["kind"]) == "cable")
		if not goals.is_empty() and held.get_slice("/", 0) != Hosting.SECOND:
			return {"kind": "cable", "from": [held], "to": goals, "to_group": false, "pull": false}  # two sockets, and each has its own number
	return {"kind": "cable", "from": [held], "to": goals, "to_group": goals.size() > 1, "pull": false} if not goals.is_empty() else {}


## The links that everything in the garage hangs on and that have no cable now: the line from the fibre box, the server's own, and the one from the
## router to the server's network. Each is [the ports one end can be in, the ports the other end can be in]. It holds once every port has a place of
## its own, whatever the step is about: a cable that puts one of them right is never one to be put away.
static func missing_links(state: Dictionary) -> Array[Array]:
	var out: Array[Array] = []
	var devices: Dictionary = state["devices"]
	var box: Dictionary = devices.get(NEW_ROUTER, {})
	if is_night(state) or not (state["firm"]["stop"] as Dictionary).is_empty() or str(state["firm"]["net"]["state"]) != NetStep.DONE or not bool(box.get("present", false)):
		return out
	if _peer(state, "fibre/lan") == "" and _peer(state, NEW_ROUTER + "/wan") == "":
		out.append([["fibre/lan"], [NEW_ROUTER + "/wan"]])
	var vlan: int = ApartPlan._server_native(state)
	var own: String = SERVER + "/eth0"
	if _peer(state, own) == "":
		var tagged: Array = ApartPlan._server_vlans(state).filter(func(one: int) -> bool: return one > 0 and one != vlan)
		out.append([[own], _switch_ports_for(state, vlan, tagged)])
	for net: Dictionary in box["nets"]:
		var ports: Array = (net["ports"] as Array).map(func(port_name: String) -> String: return NEW_ROUTER + "/" + port_name)
		if ports.is_empty() or str(devices[SERVER]["gateway"]) != str(net["ip"]) or not ApartPlan._lives_in(devices[SERVER], net):
			continue
		if ports.all(func(port_id: String) -> bool: return _peer(state, port_id) == ""):
			out.append([ports, _switch_ports_for(state, vlan, []) if int(net["tag"]) == 0 else _switch_ports_for(state, 0, [int(net["tag"])])])
	return out


## The free ports on the switch that are set to carry these: `vlan` for what has no tag, or 0 when that does not matter, and all of `tagged`. When
## none is, the first free one: it has to be plugged in somewhere before it can be set right.
static func _switch_ports_for(state: Dictionary, vlan: int, tagged: Array) -> Array:
	var free: Array = free_ports(state, "switch")
	if not bool(state["devices"]["switch"]["managed"]):
		return free
	var fits: Array = free.filter(func(port_id: String) -> bool:
		var port: Dictionary = state["devices"]["switch"]["ports"][port_id.get_slice("/", 1)]
		if vlan > 0 and int(port["vlan"]) != vlan:
			return false
		return tagged.is_empty() or (str(port["mode"]) == "trunk" and tagged.all(func(tag: int) -> bool: return (port["allowed"] as Array).any(func(one: Variant) -> bool: return int(one) == tag))))
	return fits if not fits.is_empty() else free.slice(0, 1)


static func _missing_goals(state: Dictionary, held: String) -> Array:
	for link: Array in missing_links(state):
		for end: int in 2:
			if not (link[end] as Array).has(held):
				continue
			var goals: Array = link[1 - end]
			# The words for several are "any free port on the switch", so they are only for when any of them will do.
			var is_some: bool = not goals.is_empty() and str(goals[0]).begins_with("switch/") and goals.size() < free_ports(state, "switch").size()
			return goals.slice(0, 1) if is_some else goals
	return []


## The second server is bought or not, so no step waits for its cable. While its page cannot be reached yet, a cable from the
## switch or the router goes in one of its two ports, and one that starts in it goes back there. When it can be reached, a second cable may go in the
## port that is left, unless the step asks for another cable.
static func _new_server_goals(state: Dictionary, held: String, asks_for_cable: bool) -> Array:
	if is_night(state) or not (state["firm"]["stop"] as Dictionary).is_empty() or GuideCareC3._new_server(state).is_empty():
		return []
	var boxes: Array[String] = ["switch", "switch8", NEW_ROUTER]
	var id: String = held.get_slice("/", 0)
	if id == Hosting.SECOND:
		for box: String in boxes:
			var its: Dictionary = (state["devices"] as Dictionary).get(box, {})
			var free: Array = free_ports(state, box, "wan") if not its.is_empty() and bool(its.get("present", true)) else []
			if not free.is_empty():
				return free
	elif boxes.has(id) and held != NEW_ROUTER + "/wan" and not (asks_for_cable and GuideCareC3._is_new_one_going(state)):
		return free_ports(state, Hosting.SECOND)
	return []


## The new server can be reached already, so this cable may go in it and does not have to. `target` is what held_target() gave.
static func is_spare_cable(state: Dictionary, target: Dictionary) -> bool:
	if target.is_empty() or not GuideCareC3._is_new_one_going(state):
		return false
	return ((target["from"] as Array) + (target["to"] as Array)).any(func(port_id: String) -> bool: return port_id.begins_with(Hosting.SECOND + "/"))


static func _early_goals(state: Dictionary, held: String) -> Array:
	var devices: Dictionary = state["devices"]
	var firm: Dictionary = state["firm"]
	# When every port has its own place, only the step says where a cable goes.
	if is_night(state) or not (firm["stop"] as Dictionary).is_empty() or str(firm["net"]["state"]) in [NetStep.FITTED, NetStep.DONE]:
		return []
	var id: String = held.get_slice("/", 0)
	var any: Array = free_ports(state, "switch")
	var is_free: Callable = func(port_id: String) -> bool: return _peer(state, port_id) == ""
	var box: Dictionary = devices[NEW_ROUTER]
	if bool(box.get("present", false)):
		var needs_switch: bool = _lan_peer(box, "switch/") == ""
		match id:
			"fibre":
				return [NEW_ROUTER + "/wan"].filter(is_free)
			NEW_ROUTER:
				if held == NEW_ROUTER + "/wan":
					return ["fibre/lan"].filter(is_free)
				return any if needs_switch else []
			"pc1", "pc2", SERVER, LAPTOP:
				return any
			"switch":
				var waiting: Array = free_ports(state, NEW_ROUTER, "wan").slice(0, 1) if needs_switch else []
				for other: String in ["pc1", "pc2", SERVER, LAPTOP]:
					if bool(devices[other].get("present", true)) and is_free.call(other + "/eth0"):
						waiting.append(other + "/eth0")
				return waiting.slice(0, 1)
		return []
	var far: String = "router/" + far_port(state)
	var is_moving: bool = bool((state["jobs"] as Array)[1])
	match id:
		"pc1":
			return any
		"pc2":
			return [far].filter(is_free) if is_moving else any
		"router":
			var other: String = "router/eth1" if held == "router/eth0" else "router/eth0"
			if not _peer(state, other).begins_with("switch/"):
				return any
			return ["pc2/eth0"].filter(is_free) if is_moving else []
		"switch":
			var waiting: Array = ["pc1/eth0"].filter(is_free)
			if not is_moving:
				waiting.append_array(["pc2/eth0"].filter(is_free))
			var near: String = "router/" + near_port(state)
			if not _is_beside(state, near) and is_free.call(near):
				waiting.append(near)
			return waiting.slice(0, 1)
	return []


## Why a ping that was answered is still not what it should be: "own" for the PC's own address,
## "own_taken" when Jocke has the same one, "name_elsewhere", "name_wrong" and "name_router" for a
## customer's name that leads to somebody else, to the wrong one of our addresses, or to the right one
## with nothing behind it yet. "" when there is nothing to say. Gives {"about", "who"}.
static func odd_answer(state: Dictionary, ping: Dictionary, device_id: String) -> Dictionary:
	var none: Dictionary = {"about": "", "who": ""}
	if str(ping["code"]) != "OK" or int(ping.get("port", 0)) != 0:
		return none
	var ip: String = str(ping["resolved"]) if str(ping.get("resolved", "")) != "" else str(ping["target"])
	var devices: Dictionary = state["devices"]
	if ip == str(devices[device_id]["ports"]["eth0"]["ip"]):
		var both: bool = device_id == "pc1" and ip == str(devices["pc2"]["ports"]["eth0"]["ip"])
		return {"about": "own_taken" if both else "own", "who": ""}
	var customers: Dictionary = state["firm"]["customers"]
	for who: String in customers:
		if str(customers[who]["state"]) == "none" or str(customers[who]["host_name"]) != str(ping.get("name", "")).to_lower():
			continue
		if not own_addresses(state).has(ip):
			return {"about": "name_elsewhere", "who": who}
		var right: Array[String] = _right_addresses(state, who, false)
		if right.has(ip):
			return none
		var meant: String = own_addresses(state)[outside_for(state, who) - 1]
		return {"about": "name_wrong" if not right.is_empty() or (meant != "" and meant != ip) else "name_router", "who": who}
	return none


## A cable that has to end up between `fixed_port` and one of `goals`. If `fixed_port`
## already has a cable going somewhere else, the far plug is the one to pull.
static func _move_cable(state: Dictionary, fixed_port: String, goals: Array, group: bool) -> Dictionary:
	var parts: PackedStringArray = fixed_port.split("/")
	var peer: String = str(state["devices"][parts[0]]["ports"][parts[1]]["peer"])
	if peer == "":
		return {"kind": "cable", "from": [fixed_port], "to": goals, "to_group": group, "pull": false}
	return {"kind": "cable", "from": [peer], "to": goals, "to_group": group, "pull": true}


## The ports of a device with nothing plugged in, in the device's own order.
static func free_ports(state: Dictionary, device_id: String, skip: String = "") -> Array:
	var free: Array = []
	var ports: Dictionary = state["devices"][device_id]["ports"]
	for port_name: String in ports:
		if port_name != skip and not bool(ports[port_name]["link"]):
			free.append(device_id + "/" + port_name)
	return free


## Two addresses side by side, for the steps where they should match and do not.
## {"a_label", "a", "b_label", "b", "octet", "what"}: "octet" is the first of the four
## numbers that differs (0 to 3), "what" is "network" or "mask". Empty when the step has
## nothing to compare.
static func compare(state: Dictionary) -> Dictionary:
	var devices: Dictionary = state["devices"]
	var pc1: Dictionary = devices["pc1"]["ports"]["eth0"]
	var pc2: Dictionary = devices["pc2"]["ports"]["eth0"]
	match step(state):
		"wrong_network_pc1":
			return _side_by_side("me now", str(pc1["ip"]), "Jocke", str(pc2["ip"]), "network")
		"wrong_mask_pc1":
			return _side_by_side("my mask", str(pc1["mask"]), "Jocke's", str(pc2["mask"]), "mask")
		"wrong_network_router":
			return _side_by_side("me", str(pc1["ip"]), "router now", str(devices["router"]["ports"][near_port(state)]["ip"]), "network")
	return {}


## Which of his two sets of settings PC-2 should have: "pc2_on_router" when its cable
## goes to the router, otherwise "pc2_on_switch".
static func pc2_plan(state: Dictionary) -> String:
	var peer: String = str(state["devices"]["pc2"]["ports"]["eth0"]["peer"])
	return "pc2_on_router" if peer.begins_with("router/") else "pc2_on_switch"


## How his own PC should be set for where its cable goes and for the network that is really
## there: {"ip", "mask", "gateway"}. `friend` is data/friend.json. With the new router in
## place he follows it, and until PC-1 is on the router's network he stays beside PC-1.
static func pc2_settings(state: Dictionary, friend: Dictionary) -> Dictionary:
	var out: Dictionary = (friend[pc2_plan(state)] as Dictionary).duplicate()
	var box: Dictionary = (state["devices"] as Dictionary).get(NEW_ROUTER, {})
	if pc2_plan(state) != "pc2_on_switch" or not bool(box.get("present", false)):
		return out
	out["gateway"] = INSIDE_ADDRESS
	var there: Array[Dictionary] = nets_near(box, "pc2")
	if there.is_empty():
		return out
	var net: Dictionary = there[0]
	for other: Dictionary in there:
		if other == own_net(state, "pc1"):
			net = other
	var pc1: Dictionary = state["devices"]["pc1"]["ports"]["eth0"]
	if (net["near"] as Array).has("pc1") and own_net(state, "pc1").is_empty() and str(pc1["ip"]) != "":
		var gateway: String = str(state["devices"]["pc1"].get("gateway", ""))
		net = {"ip": pc1["ip"], "mask": pc1["mask"]}
		if not Ip.same_network(Ip.parse(INSIDE_ADDRESS), Ip.parse(str(pc1["ip"])), Ip.parse(str(pc1["mask"]))):
			out["gateway"] = gateway
	else:
		out["gateway"] = net["ip"]
	# The number he has already is kept as long as it fits.
	var now: String = str(state["devices"]["pc2"]["ports"]["eth0"]["ip"])
	var ip: String = now if _is_on(now, net) else _same_place_in(state, str(out["ip"]), net)
	if ip != "":
		out["ip"] = ip
		out["mask"] = net["mask"]
	return out


static func _is_on(ip: String, net: Dictionary) -> bool:
	return Ip.parse(ip) >= 0 and ip != str(net["ip"]) and Ip.same_network(Ip.parse(ip), Ip.parse(str(net["ip"])), Ip.parse(str(net["mask"])))


## True when PC-2 already has the settings in `wanted` ({"ip", "mask", "gateway"}).
static func pc2_matches(state: Dictionary, wanted: Dictionary) -> bool:
	var pc2: Dictionary = state["devices"]["pc2"]
	var port: Dictionary = pc2["ports"]["eth0"]
	return port["ip"] == wanted["ip"] and port["mask"] == wanted["mask"] and str(pc2.get("gateway", "")) == wanted["gateway"]


## True when each of the two ports sees the other inside its own network.
static func _neighbours(a: Dictionary, b: Dictionary) -> bool:
	var a_ip: int = Ip.parse(str(a["ip"]))
	var b_ip: int = Ip.parse(str(b["ip"]))
	var a_mask: int = Ip.parse(str(a["mask"]))
	var b_mask: int = Ip.parse(str(b["mask"]))
	if a_ip < 0 or b_ip < 0 or a_mask < 0 or b_mask < 0:
		return false
	return Ip.same_network(a_ip, b_ip, a_mask) and Ip.same_network(a_ip, b_ip, b_mask)


static func _side_by_side(a_label: String, a: String, b_label: String, b: String, what: String) -> Dictionary:
	var a_parts: PackedStringArray = a.split(".")
	var b_parts: PackedStringArray = b.split(".")
	var octet: int = 3
	for i: int in mini(a_parts.size(), b_parts.size()):
		if a_parts[i] != b_parts[i]:
			octet = i
			break
	return {"a_label": a_label, "a": a, "b_label": b_label, "b": b, "octet": octet, "what": what,
			"a_part": ".".join(a_parts.slice(0, octet + 1)), "b_part": ".".join(b_parts.slice(0, octet + 1))}
