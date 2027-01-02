class_name GuideRoofs
extends RefCounted
## What Jocke wants next about the roof: the call, what has to be ordered, the Saturday in our office and up there, and the two routers afterwards. Like the
## other guides it reads the state, names one step and changes nothing. step() is "" when nothing of it is going on where the player is. The words
## are with those of GuideSites, in data/site_steps.json, and what is said in more than one way is under "say" in data/roofs_words.json.
##
## Every step is read from what is so. Whoever makes the way back first, or gives the office other numbers in the morning, never sees the step for it.

const STEPS: PackedStringArray = ["roofs_call", "roofs_order", "roofs_to_office", "roofs_swap", "roofs_up", "roofs_band1", "roofs_band2", "roofs_hang", "roofs_plug", "roofs_aim", "roofs_loosen", "roofs_down",
		"roofs_garage_link", "roofs_link", "roofs_net", "roofs_ping", "roofs_numbers", "roofs_lend", "roofs_route_office", "roofs_ping_again", "roofs_to_garage", "roofs_route_garage", "roofs_trace",
		"roofs_done", "roofs_slow"]
const ORDER := "roofs_order"             ## the price list opens with our office ticked
const CALL := "roofs_call"               ## nobody is there to say it: the telephone rings, and it is he who calls
const IDLE: PackedStringArray = ["roofs_done", "roofs_slow"]
## The order of the work on the roof, by how much of it hangs there.
const MOUNTS: PackedStringArray = ["roofs_band1", "roofs_band2", "roofs_hang"]
const NOTES: Dictionary = {"roofs_aim": "radio_link", "roofs_loosen": "radio_link", "roofs_link": "radio_link", "roofs_slow": "radio_link", "roofs_net": "guest_network", "roofs_numbers": "two_routers", "roofs_lend": "dhcp",
		"roofs_route_office": "static_routes", "roofs_ping_again": "static_routes", "roofs_to_garage": "static_routes", "roofs_route_garage": "static_routes", "roofs_done": "static_routes"}


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id)


static func of(state: Dictionary) -> Dictionary:
	return (state.get("firm", {}) as Dictionary).get("roofs", {}) as Dictionary


static func _is_today(state: Dictionary) -> bool:
	return int(of(state).get("day", -1)) == int(state["firm"]["day"])


## On the Saturday nothing else is spoken of, and on the roof nothing else can be done.
static func is_first(state: Dictionary) -> bool:
	var now: String = step(state)
	return now != "" and not is_idle(now) and Roofs.OPEN_ROOF.has(str(of(state)["state"])) and (_is_today(state) or str(state["place"]["at"]) == Roofs.SITE)


static func is_idle(step_id: String) -> bool:
	return IDLE.has(step_id)


static func step(state: Dictionary) -> String:
	var its: Dictionary = of(state)
	if its.is_empty():
		return ""
	var at: String = str(state["place"]["at"])
	if at == Roofs.SITE:
		return _on_the_roof(its)
	if not at in [NetworkSim.GARAGE, OutWork.OFFICE]:
		return ""
	match str(its["state"]):
		Roofs.TOLD:
			return "roofs_call" if at == NetworkSim.GARAGE else ""
		Roofs.ORDERED:
			return "roofs_order" if at == NetworkSim.GARAGE and not (its["needs"] as Array).is_empty() else ""
		Roofs.READY, Roofs.UP, Roofs.AIMED, Roofs.LIT:
			return _in_office(state, its) if at == OutWork.OFFICE else _in_garage(state, its)
		Roofs.OVER:
			return "roofs_done" if int(its["over_day"]) == int(state["firm"]["day"]) else "roofs_slow" if is_slow(its) else ""
	return ""


static func _on_the_roof(its: Dictionary) -> String:
	if int(its["mounted"]) < MOUNTS.size():
		return MOUNTS[int(its["mounted"])]
	if not bool(its["cable_down"]):
		return "roofs_plug"
	if not bool(its["clamped"]):
		return "roofs_aim"
	return "roofs_down" if bool(its["holds"]) else "roofs_loosen"


## The last copy was not done in the morning, and it is still heard as badly.
static func is_slow(its: Dictionary) -> bool:
	var nights: Array = its["nights"]
	return not nights.is_empty() and str(nights[-1]["state"]) == RoofWay.NIGHT_PART and str(its["quality"]) == "slow"


static func _has_new_router(state: Dictionary) -> bool:
	return bool(of(state)["router_ready"])


static func _in_office(state: Dictionary, its: Dictionary) -> String:
	if not (its["needs"] as Array).is_empty():
		return "roofs_order"
	if not _has_new_router(state):
		return "roofs_swap"
	if not bool(its["holds"]):
		return "roofs_up"
	if str(its["their_ip"]) == "":
		return "roofs_to_garage"
	var peer: String = _peer_of(state, Roofs.OURS)
	if not bool(its["joined"]):
		return "roofs_net" if peer.get_slice("/", 0) == OutWork.OFFICE_ROUTER else "roofs_link"
	return _numbers_and_routes(its)


## In the garage: what can only be done there, or word of what waits in our office.
static func _in_garage(state: Dictionary, its: Dictionary) -> String:
	if not (its["needs"] as Array).is_empty():
		return "roofs_order"
	if str(its["state"]) != Roofs.READY and str(its["their_ip"]) == "":
		return "roofs_garage_link"
	if not _has_new_router(state) or not bool(its["holds"]) or not bool(its["joined"]):
		return "roofs_to_office"
	var next: String = _numbers_and_routes(its)
	return "roofs_route_garage" if next == "roofs_to_garage" else next if next == "roofs_trace" else "roofs_to_office"


## What a ping from the office comes to, one thing at a time. The word "route" is not used before the player has seen a ping stop.
static func _numbers_and_routes(its: Dictionary) -> String:
	var way: Dictionary = its["way"]
	var seen: Array = its["seen"]
	if bool(its["server_same"]):
		return "roofs_numbers"  # the computer here looks for the server in this room, so nothing else can be seen before that
	if str(way["code"]) == "NO_IP" and str(way["device"]) == RoofWay.COPY_FROM or not bool(its["pc_fits"]):
		return "roofs_lend"
	if not seen.has(Roofs.SEEN_STOP) and not seen.has(Roofs.SEEN_BACK):
		return "roofs_ping"
	if not bool(way["arrived"]):
		return "roofs_route_office" if not bool(its["knows_way"]) else "roofs_trace"
	if not seen.has(Roofs.SEEN_BACK):
		return "roofs_ping_again"
	if bool(its["same"]):
		return "roofs_numbers"
	return "roofs_to_garage" if not bool(its["knows_back"]) else "roofs_trace"


## Before what can wait, and not before somebody who is in trouble or on the phone. When it is done it is only what is said while nothing else is waiting.
## A telephone that rings in the garage is answered before anybody drives to the office for two letters.
static func goes_before(state: Dictionary, other: String) -> bool:
	match step(state):
		"":
			return false
		"roofs_call":
			if other in ["spring_read", "spring_call", "spring_note"]:
				return true
		"roofs_done", "roofs_slow":
			return other in ["quiet_garage", "quiet_office"]
		"roofs_to_office":
			return Guide.is_idle(other) or other == "waits_elsewhere"
	return Guide.is_idle(other) or GuideAuction.CAN_WAIT.has(other)


# ---------------------------------------------------------------------------
# What the texts say of it

static func _said(key: String) -> String:
	return str((Roofs.words()["say"] as Dictionary)[key])


## "the two antennas, their two power boxes and an R8 for the office". Without the antennas before them the power boxes say what they are for.
static func things(parts: Array) -> String:
	var names: Dictionary = Roofs.words()["things"]
	return GuideAuction._together(parts.map(func(part: String) -> String: return str(names[part if part != "boxes" or parts.has("dishes") else "boxes_alone"])))


## What the power box is joined to. Before the antenna hangs on the chimney there is no box in the state.
static func _peer_of(state: Dictionary, box: String) -> String:
	var it: Dictionary = (state["devices"] as Dictionary).get(box, {})
	return "" if it.is_empty() else str(it["ports"][AirLink.LAN]["peer"])


static func _port_text(peer: String) -> String:
	return "LAN %s" % peer.get_slice("/", 1).trim_prefix("lan") if peer.get_slice("/", 0) == OutWork.OFFICE_ROUTER else ""


## The numbers and names in the texts, all from what is so now.
static func values(state: Dictionary, step_id: String) -> Dictionary:
	var its: Dictionary = of(state)
	var out: Dictionary = {"roofs_date": str(its["date"]), "roofs_time": str(its["time"]), "roofs_needs": things(its["needs"]), "roofs_signal": int(its["signal"]), "roofs_say": "", "roofs_ask": ""}
	out["roofs_when"] = _said("when").format(out) if str(its["state"]) == Roofs.ORDERED else ""
	match step_id:
		"roofs_swap", "roofs_up", "roofs_to_office":
			var by_jocke: String = "_jocke" if step_id == "roofs_up" and str(its["r8_by"]) == Roofs.JOCKE else ""
			out["roofs_say"] = _said(step_id + by_jocke if str(its["state"]) == Roofs.READY else step_id + "_again").format(out)
		"roofs_down":
			out["roofs_say"] = _said("down_" + str(its["quality"])).format(out)
	if not its.has("our_ip"):
		return out
	var peer: String = _peer_of(state, Roofs.OURS)
	var new_net: String = str(its["new_ip"]).get_basename()
	out.merge({"roofs_our_ip": its["our_ip"], "roofs_their_ip": its["their_ip"], "roofs_air_mask": its["air_mask"], "roofs_server": its["server_ip"], "roofs_garage_net": its["garage_net"], "roofs_garage_mask": its["garage_mask"],
			"roofs_office_net": its["office_net"], "roofs_office_mask": its["office_mask"], "roofs_new_ip": its["new_ip"], "roofs_new_net": new_net + ".0", "roofs_free_net": its["free_net"],
			"roofs_first": str(its["lends"]["first"]), "roofs_last": str(its["lends"]["last"]), "roofs_port": _port_text(peer) if peer != "" else "LAN 4"})
	match step_id:
		"roofs_numbers":
			out["roofs_say"] = _said("numbers_server" if bool(its["server_same"]) else "numbers_back").format(out)
		"roofs_to_garage":
			out["roofs_say"] = _said("garage_link" if str(its["their_ip"]) == "" else "garage_back").format(out)
			out["roofs_ask"] = _said("garage_link_ask" if str(its["their_ip"]) == "" else "garage_back_ask").format(out)
		"roofs_trace":
			var copy: Dictionary = its["copy"]
			var is_known: bool = str(copy["plain"]) != "" and not bool(copy["ok"])
			out["roofs_say"] = str(copy["plain"]) if is_known else _said("trace")
			out["roofs_ask"] = str(copy["check"]) if is_known and str(copy["check"]) != "" else _said("trace_ask").format(out)
		"roofs_done":
			out["roofs_see"] = _said("see_office" if str(state["place"]["at"]) == OutWork.OFFICE else "see_garage")
		"roofs_slow":
			out["roofs_share"] = int((its["nights"] as Array)[-1]["share"])
	return out


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	var in_garage: bool = str(state["place"]["at"]) == NetworkSim.GARAGE
	var pc: Dictionary = {"kind": "pc", "device": NetworkSim.SENDER if in_garage else OutWork.OFFICE_PC, "window": "console", "field": ""}
	match step_id:
		"roofs_call":
			return {"kind": "thing", "thing": "phone"}
		"roofs_order":
			return {"kind": "thing", "thing": "pricelist"} if in_garage else {"kind": "map", "place": NetworkSim.GARAGE}
		"roofs_to_office":
			return {"kind": "map", "place": OutWork.OFFICE}
		"roofs_to_garage":
			return {"kind": "map", "place": NetworkSim.GARAGE}
		"roofs_swap":
			return {"kind": "thing", "thing": "box"}
		"roofs_up":
			return {"kind": "thing", "thing": "roof_rope"}
		"roofs_band1", "roofs_band2":
			return {"kind": "thing", "thing": step_id.trim_prefix("roofs_")}
		"roofs_hang", "roofs_aim":
			return {"kind": "thing", "thing": "dish"}
		"roofs_plug":
			return {"kind": "thing", "thing": "roof_cable"}
		"roofs_loosen":
			return {"kind": "thing", "thing": "bolts"}
		"roofs_down":
			return {"kind": "thing", "thing": "hatch"}
		"roofs_link":
			return Guide._move_cable(state, Roofs.OURS + "/" + AirLink.LAN, Guide.free_ports(state, OutWork.OFFICE_ROUTER, NetworkSim.WAN), true)
		"roofs_garage_link":
			var free: Array = Guide.free_ports(state, RoofWay.GARAGE_ROUTER, NetworkSim.WAN)
			if _peer_of(state, Roofs.THEIRS) == "" and not free.is_empty():
				return {"kind": "cable", "from": [Roofs.THEIRS + "/" + AirLink.LAN], "to": free, "to_group": true, "pull": false}
			return {"kind": "router5", "field": "nets"}
		"roofs_net", "roofs_numbers", "roofs_lend", "roofs_route_office":
			var field: String = {"roofs_net": "nets", "roofs_numbers": "lan", "roofs_lend": "dhcp", "roofs_route_office": "routes"}[step_id]
			return {"kind": "router5" if in_garage else "device", "device": OutWork.OFFICE_ROUTER, "field": field}
		"roofs_route_garage":
			return {"kind": "router5", "field": "routes"}
		"roofs_ping", "roofs_ping_again", "roofs_trace":
			return pc
		"roofs_done":
			return {"kind": "thing", "thing": "calendar"}
		"roofs_slow":
			return {"kind": "thing", "thing": "roof_rope"} if str(state["place"]["at"]) == OutWork.OFFICE else {"kind": "map", "place": OutWork.OFFICE}
	return {"kind": "none"}
