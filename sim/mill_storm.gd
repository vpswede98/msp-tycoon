class_name MillStorm
extends RefCounted
## The thunderstorm over the sawmill, the day Rolf pays or the first quiet evening after it. What it breaks follows from
## the copper that is plugged in between the houses that day, and from nothing else: something in the post box that a
## half goes into, or the box in a house where a copper end was left in. Fibre has nothing for it to follow. A switch or a
## router breaks. The computers and the small boxes for the fibre are left alone, because Datorhallen sells no new ones.
##
## What has been said and done is kept in MillJob: "storm" and the values beside it. What is broken now is kept
## on the devices. The words are in data/mill_talk.json and data/site_steps.json.

## What a new one can take the place of, for each thing that is bought, in the order they are looked at: first what
## everything there goes through.
const TAKES_PLACE_OF: Dictionary = {"s8": ["m_office", "m_half", "m_new"], "s8_rolf": ["m_office", "m_half", "m_new"], "r5": ["m_router", "m_r5"]}
## Months nobody is surprised by thunder in.
const WARM: PackedInt32Array = [5, 6, 7, 8, 9]


# ---------------------------------------------------------------------------
# The day it comes

## What lightning gets into, as device ids: where the copper between the houses ends.
static func in_the_way(sim: NetworkSim) -> Array[String]:
	var out: Array[String] = []
	for port: String in ports_in_the_way(sim):
		if not out.has(sim.device_of(port)):
			out.append(sim.device_of(port))
	return out


## The ports that the copper over the yard is plugged into.
static func ports_in_the_way(sim: NetworkSim) -> Array[String]:
	var ports: Array[String] = []
	var whole: int = MillYard.between(sim, MillYard.OFFICE, MillYard.SAW)
	if whole >= 0:
		ports.append_array([str(sim._cables[whole]["a"]), str(sim._cables[whole]["b"])])
	for side: String in [MillYard.OFFICE, MillYard.SAW]:
		var half: int = MillYard.between(sim, MillYard.SHED, side)
		if half >= 0:
			# It stops at the post, in the first thing it comes to.
			ports.append(MillYard._end_at(sim, half, MillYard.SHED))
		elif str(sim.firm.mill.yard[side]) != "":
			ports.append(str(sim.firm.mill.yard[side]))
	return ports


## The night has passed. `gone` is what does not work there this morning.
static func new_day(sim: NetworkSim, out: Array[Dictionary], gone: Array[String]) -> void:
	var mill: MillJob = sim.firm.mill
	if mill.storm == MillJob.NONE:
		if mill.state == MillJob.PAID and gone.is_empty() and MillWork._is_quiet(sim):
			_strike(sim)
			out.append({"type": "rolf_phone", "day": sim.firm.day, "again": false, "needs_player": true})
		return
	if mill.is_storm_open() and gone.is_empty():
		# Nobody said anything, and he saw for himself in the morning that the list was back.
		_come_to_mended(sim, sim.firm.day - 1)
		mill.write("rolf_storm_" + bill_for(sim.firm), sim.firm.day)
		out.append({"type": "asked_rolf", "day": sim.firm.day, "needs_player": true})
	elif mill.storm == MillJob.RANG:
		out.append({"type": "rolf_phone", "day": sim.firm.day, "again": true, "needs_player": true})


static func _can_break(sim: NetworkSim, id: String) -> bool:
	return TAKES_PLACE_OF.values().any(func(ids: Array) -> bool: return ids.has(id)) and sim.has_device(id)


static func _strike(sim: NetworkSim) -> void:
	var mill: MillJob = sim.firm.mill
	mill.warned = mill.asked.has("worse_lightning") and MillWork.way(sim) != "fibre"
	mill.dead = in_the_way(sim).filter(func(id: String) -> bool: return _can_break(sim, id))
	for id: String in mill.dead:
		sim.dev(id).dead = true
		mill.looked.erase(id)
	sim._settle()
	mill.hit = not MillWork.off(sim).is_empty()
	mill.storm = MillJob.RANG
	mill.storm_day = sim.firm.day
	mill.storm_from = sim.firm._next_order_id
	mill.stood = sim.firm._orders.filter(func(order: Dictionary) -> bool: return str(order.get("site", "")) == MillWork.MILL and str(order["state"]) == "placed").map(func(order: Dictionary) -> int: return int(order["id"]))


# ---------------------------------------------------------------------------
# What is broken, and what takes its place

static func has_dead(sim: NetworkSim) -> bool:
	return sim._devices.values().any(func(device: NetworkSim.SimDevice) -> bool: return device.dead)


## The order for something that stands there broken.
static func is_dead(sim: NetworkSim, order: Dictionary) -> bool:
	return str(order.get("site", "")) == MillWork.MILL and str(order["state"]) == "placed" and sim.has_device(str(order["device"])) and sim.dev(str(order["device"])).dead


## The broken one this item can take the place of, or "".
static func place_for(sim: NetworkSim, item_id: String) -> String:
	for id: String in TAKES_PLACE_OF.get(item_id, []):
		if sim.has_device(id) and sim.dev(id).dead:
			return id
	return ""


## The new one goes where the broken one is, with every cable in the port it had. Nothing can be read out of a broken
## one, so it is set the way it comes. In the post box it is another device, and in the office the same id.
static func swap(sim: NetworkSim, order_id: int) -> String:
	var order: Dictionary = sim.firm.order_info(order_id)
	var old: String = place_for(sim, str(order["item"]))
	var new: String = str(Sites.takes(sim, MillWork.MILL, str(order["item"]))["device"]) if MillWork.POST.has(old) else old
	var peers: Dictionary = {}
	for port_name: String in sim.dev(old).port_order:
		var peer: String = sim.peer_of(old + "/" + port_name)
		if peer != "":
			peers[port_name] = peer
			sim.disconnect_cable(sim.port_at(peer).cable_id)
	throw_away(sim, old)
	var device: NetworkSim.SimDevice = sim.dev(new)
	device.present = true
	if new != old:
		device.name = str(order["name"])
	for port_name: String in peers:
		sim._join(new + "/" + port_name, str(peers[port_name]))
	sim.firm.mark_placed(order_id, new)
	sim._settle()
	return new


## A broken one goes in the bin, and so does what it was bought as.
static func throw_away(sim: NetworkSim, device_id: String) -> void:
	sim._factory(sim.dev(device_id))
	sim.dev(device_id).dead = false
	for order: Dictionary in sim.firm._orders:
		if str(order.get("site", "")) == MillWork.MILL and str(order["state"]) == "placed" and str(order["device"]) == device_id:
			order["state"] = "broken"
			order["device"] = ""


# ---------------------------------------------------------------------------
# What follows from the rules, for the state

static func facts(sim: NetworkSim) -> Dictionary:
	var swaps: Dictionary = {}
	for order: Dictionary in sim.firm._orders:
		if str(order.get("site", "")) == MillWork.MILL and str(order["state"]) == "arrived" and place_for(sim, str(order["item"])) != "":
			swaps[str(order["item"])] = place_for(sim, str(order["item"]))
	return {"calls": sim.firm.mill.storm == MillJob.RANG, "swaps": swaps, "exposed": not in_the_way(sim).is_empty(),
			"black_in": ports_in_the_way(sim).map(func(port: String) -> Dictionary: return {"port": port, "spot": MillYard.spot_of(sim, port)})}


# ---------------------------------------------------------------------------
# What is said and done

## Something was said to him on the phone.
static func note_call(sim: NetworkSim, line: String) -> Dictionary:
	var mill: MillJob = sim.firm.mill
	mill.note("asked", line)
	if not bool((SiteTalk.at("phone_rolf/say/" + line) as Dictionary).get("ends", false)):
		return {}
	if mill.hit:
		mill.storm = MillJob.CALLED
	else:
		mill.storm = MillJob.OVER
		mill.sent_on = sim.firm.day
	return {"ends": true}


static func show_mended(sim: NetworkSim) -> void:
	_come_to_mended(sim, sim.firm.day)


## The part he would have paid for was taken down again before he got the bill, and it works without it: then there is none to write.
static func follow(sim: NetworkSim) -> void:
	var mill: MillJob = sim.firm.mill
	if mill.storm == MillJob.MENDED and mill.invoices.size() == 1 and not mill.lacks and due(sim.firm).is_empty():
		mill.storm = MillJob.OVER


## With nothing to pay for it is over at once. He gives our number to somebody either way.
static func _come_to_mended(sim: NetworkSim, day: int) -> void:
	var mill: MillJob = sim.firm.mill
	mill.sent_on = day
	mill.storm = MillJob.MENDED
	if due(sim.firm).is_empty():
		mill.storm = MillJob.OVER


# ---------------------------------------------------------------------------
# Money

## As MillWork.due(). He was told of the risk and pays for the evening, or he was not and pays for what was put up.
static func due(firm: Firm) -> Array[Dictionary]:
	var mill: MillJob = firm.mill
	if mill.storm != MillJob.MENDED or mill.invoices.size() != 1:
		return []
	var out: Dictionary = MillWork.sum_of(firm, "mill_storm", mill.warned)
	out["visit_day"] = mill.sent_on
	return [out] as Array[Dictionary] if int(out["amount"]) > 0 else [] as Array[Dictionary]


## What he said that he would pay: "both", "part" or "none".
static func bill_for(firm: Firm) -> String:
	return "both" if firm.mill.warned else "none" if firm.mill.storm != MillJob.MENDED else "part"
