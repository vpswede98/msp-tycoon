class_name NightPower
extends RefCounted
## The night the power is out, as far as the network is concerned: what has power, which
## customers get in, what they need for it, and which cables are not where they were.
##
## How far the player has come with the generator is in NightCall.

## False for a device without power, and for the machines on a server without it. Whoever is
## not in the garage has their own. One that lightning has broken has none, whatever is plugged in.
##
## Whoever follows a cable asks this at every device on the way, so what is only so on one night is not looked into on the others.
static func has_power(sim: NetworkSim, device_id: String) -> bool:
	var care: Care = sim.firm.care
	if not care.night.is_empty() and NightGuest.is_off(sim, device_id):
		return false
	if (not care.lamp.is_empty() and Care.is_plug_out(sim, device_id)) or (sim._tried_out == device_id and device_id != ""):
		return false
	var device: NetworkSim.SimDevice = sim._devices.get(device_id)
	if device != null and (device.dead or not device.plugged or (device.site == MillWork.MILL and MillGlass.side_of(device_id) != "" and not MillGlass.has_lead_in(sim, device_id))):
		return false
	if sim._sleepers and sim.sleeps(device):
		return false
	if sim._all_lit or not sim.firm.night_call.is_on() or not sim.site_of(device_id) in [NetworkSim.GARAGE, ""]:
		return true
	return sim.firm.night_call.powers(sim.host_of(device_id) if sim.hosting.machine(device_id) != null else device_id)


## True when the light at this port is on: a cable, and power at both ends of it, and neither end is a port that is shut. A wall socket
## has no light, and passes on who is at the other end.
static func _is_lit(sim: NetworkSim, port_id: String) -> bool:
	var peer: String = str(Wires.far_end(sim, port_id)["port"]) if sim.device_kind(sim.device_of(port_id)) != "panel" else ""
	if peer.is_empty():
		return AirLink.is_lit(sim, port_id)
	return not sim.port_at(port_id).shut and not sim.port_at(peer).shut and has_power(sim, sim.device_of(port_id)) and has_power(sim, sim.device_of(peer)) and CableLength.has_link(sim, port_id)


## Everything that has a plug in the power strip: the devices in use, and the radiator.
static func plugged_things(sim: NetworkSim) -> Array[String]:
	var out: Array[String] = []
	for thing: String in sim.firm.night_call.things():
		if thing == NightCall.RADIATOR or sim.is_present(thing):
			out.append(thing)
	return out


## Whether the phone rings tonight: the month's page has been put away, it has not happened
## before, and the player has nothing unfinished. Somebody who cannot get in, who has asked
## for something or is being set up comes first, and so do a stop tonight, the new switch and
## router, and a box that came today. A box left in its box for longer keeps nobody waiting.
static func is_night_call_due(sim: NetworkSim) -> bool:
	if not sim.firm.chapter_seen() or sim.firm.night_call.state != NightCall.NONE or not sim.firm.upkeep.stop.is_empty() or sim.firm.has_new_box() \
			or not sim.firm.net.state in [NetStep.NONE, NetStep.DONE] or not sim.firm.customers.current().is_empty() or IspLines._isp_moves_us_tonight(sim):
		return false
	var guests: int = 0
	for customer: String in sim.firm.customers.ids():
		var person: Dictionary = sim.firm.customers.of(customer)
		if not (person["trouble"] as Dictionary).is_empty() or str(person["want"]) != "":
			return false
		if sim.firm.customers.has_come_to("reached", customer):
			guests += 1
			# Only looks. Trying for real would write down what Micke has got in to.
			if str(Tries._ways_in(sim, customer)[-1]["code"]) != "OK":
				return false
	return guests > 0


static func begin_night(sim: NetworkSim) -> void:
	var led_in: Dictionary = {}
	for customer: String in sim.firm.customers.ids():
		if sim.firm.customers.has_come_to("reached", customer):
			for result: Dictionary in Tries._ways_in(sim, customer):
				for cable_id: int in (result["cables_forward"] as Array) + (result["cables_back"] as Array):
					led_in[sim._cables[cable_id]["a"]] = sim._cables[cable_id]["b"]
	sim.firm.begin_night(plugged_things(sim), led_in)
	sim._night = {}


## It is morning and the power is back.
static func end_night(sim: NetworkSim) -> void:
	sim.firm.night_call.end()
	sim._night = {}


## While the power is out, worked out from what really gets through:
## {"cut_off": [{"customer", "code", "text", "fail_device"}]: who does not get in,
##  "uses": the things with a plug that lie on the customers' way in,
##  "needed": those of them that have no plug in,
##  "loose": [[port, port]]: cables that led the customers in and are not where they were}.
## `loose` is empty while everybody gets in, however the player has done it.
static func who_is_in(sim: NetworkSim) -> Dictionary:
	if not sim.firm.night_call.is_on():
		return {"cut_off": [], "uses": [], "needed": [], "loose": []}
	if sim._night.is_empty():
		sim._night = _find_who_is_in(sim)
	return sim._night.duplicate(true)


## Whether it still works, for Micke who sees it at home.
static func note_who_is_in(sim: NetworkSim) -> void:
	if sim.firm.night_call.is_on():
		var now: Dictionary = who_is_in(sim)
		sim.firm.night_call.note_who((now["cut_off"] as Array).is_empty(), now["needed"] as Array)


static func _find_who_is_in(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {"cut_off": [], "uses": [], "needed": [], "loose": []}
	var used: Dictionary = {}
	var plugs: Dictionary = sim.firm.night_call.plugs
	for customer: String in sim.firm.customers.ids():
		if not sim.firm.customers.has_come_to("reached", customer):
			continue
		var now: Array[Dictionary] = Tries._ways_in(sim, customer)
		if str(now[-1]["code"]) != "OK":
			(out["cut_off"] as Array).append({"customer": customer, "code": now[-1]["code"], "text": now[-1]["plain"], "fail_device": now[-1]["fail_device"]})
			# What it takes shows in the way they would come if everything had power.
			sim._all_lit = true
			now.append_array(Tries._ways_in(sim, customer))
			sim._all_lit = false
		for result: Dictionary in now:
			for hop: Dictionary in (result["forward"] as Array) + (result["back"] as Array):
				used[sim.host_of(str(hop["device"])) if sim.hosting.machine(str(hop["device"])) != null else str(hop["device"])] = true
	for thing: String in plugs:
		if used.has(thing):
			(out["uses"] as Array).append(thing)
			if not bool(plugs[thing]):
				(out["needed"] as Array).append(thing)
	if not (out["cut_off"] as Array).is_empty():
		for port: String in sim.firm.night_call.wires:
			if sim.peer_of(port) != str(sim.firm.night_call.wires[port]):
				(out["loose"] as Array).append([port, sim.firm.night_call.wires[port]])
	return out


## Why this device has no power, as the end of a key in the data: "_plug" when only its own
## plug is out, "_dead" when it is broken, or "" when nothing here has any.
static func no_power_key(sim: NetworkSim, device_id: String) -> String:
	if sim._devices.has(device_id) and (sim._devices[device_id] as NetworkSim.SimDevice).dead:
		return "_dead"
	if (MillGlass.side_of(device_id) != "" or Care.is_plug_out(sim, device_id) or (sim._devices.has(device_id) and not (sim._devices[device_id] as NetworkSim.SimDevice).plugged)) \
			and not has_power(sim, device_id):
		return "_lead"
	return "_plug" if sim.firm.night_call.is_live() and not has_power(sim, device_id) else ""


## The way to whoever has this address, when it only is not heard because something on that
## way has no power: {"entry", "at": how many of its "passed" it gets through, "device"}. {}
## when that is not why. `blind` is as in Wires.segment().
static func _dark_way(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, net: RouterNet, address: int, blind: bool) -> Dictionary:
	if not sim.firm.night_call.is_on() and not MillStorm.has_dead(sim) and not MillGlass.has_dark(sim):
		return {}
	for entry: Dictionary in Wires.segment(sim, device, port_name, net, blind, true):
		if not sim.answers_at(entry, address):
			continue
		var passed: Array = entry["passed"] as Array
		for at: int in passed.size():
			if not has_power(sim, str(passed[at]["device"])):
				return {"entry": entry, "at": at, "device": str(passed[at]["device"])}
		if not has_power(sim, str(entry["device"])):
			return {"entry": entry, "at": passed.size(), "device": str(entry["device"])}
	return {}
