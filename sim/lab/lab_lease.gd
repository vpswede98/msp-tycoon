class_name LabLease
extends RefCounted
## What a computer on a sheet does with an address it was lent.
##
## A lease holds until its time is out, also when whoever gave it is gone or gives something else now, and no time passes on a sheet. So it is
## kept until the computer has reason to ask again: somebody tells it to, its own cable has been out or sits somewhere else, or the port it sits in
## is in another VLAN. Then it asks for the address it had.

## Why one that is kept is not what it would be given now. See LabSim.kept_how().
const GONE := "gone"  # nobody hears it ask
const OFF := "off"  # the one that gave it gives none any more
const CHANGED := "changed"  # it would be given something else
const BARRED := "barred"  # an access list keeps its question out

## LabSim.lent is computer -> {"ip", "mask", "gateway", "dns", "by": who gave it, "called": the name of that one, "place": see place()}. LabSim._kept
## is computer -> one of the four.


## The socket at the other end of its cable, and the VLAN it is in there. "" without a cable or without light.
static func place(sim: LabSim, device: NetworkSim.SimDevice) -> String:
	var own: String = device.id + "/" + device.port_order[0]
	var peer: String = sim.peer_of(own)
	if peer == "" or not NightPower._is_lit(sim, own):
		return ""
	return "%s %d" % [peer, sim.port_at(peer).vlan_of(0)]


static func note(sim: LabSim, device: NetworkSim.SimDevice, port: NetworkSim.SimPort, giver: NetworkSim.SimDevice) -> void:
	sim.lent[device.id] = {"ip": port.ip, "mask": port.mask, "gateway": device.gateway, "dns": device.dns, "by": giver.id, "called": giver.name, "place": place(sim, device)}


## The lease it still has, or {}. One it has reason to ask again for is forgotten.
static func held(sim: LabSim, device: NetworkSim.SimDevice) -> Dictionary:
	var its: Dictionary = sim.lent.get(device.id, {})
	if not its.is_empty() and (its["place"] == "" or its["place"] != place(sim, device)):
		return {}
	return its


## Go on with it, whatever it has just been offered in `found`.
static func go_on(sim: LabSim, device: NetworkSim.SimDevice, port: NetworkSim.SimPort, its: Dictionary, found: Dictionary) -> void:
	var offered: Array = [port.ip, port.mask, device.gateway, device.dns]
	var giver: NetworkSim.SimDevice = sim.dev(its["by"]) if sim.has_device(its["by"]) else null
	its["now"] = offered[3] if port.ip >= 0 else its["dns"]  # the name server it would be told of
	if offered == [its["ip"], its["mask"], its["gateway"], its["dns"]]:
		sim._kept.erase(device.id)
		its["by"] = (found["router"] as NetworkSim.SimDevice).id
	elif port.ip >= 0:
		sim._kept[device.id] = CHANGED
		if offered[0] != its["ip"]:
			(found["net"] as RouterNet).give_back(device.id)
	else:
		var hears: bool = giver != null and Wires.segment(sim, device, port.name).any(func(entry: Dictionary) -> bool: return str(entry["device"]) == giver.id)
		var is_barred: bool = LabDhcp.offers(sim, device, port.name).any(func(offer: Dictionary) -> bool: return offer["fault"] == "barred" and (offer["router"] as NetworkSim.SimDevice).id == its["by"])
		sim._kept[device.id] = BARRED if is_barred else OFF if hears or (giver != null and not LabDhcp.is_giver(sim, giver.id)) else GONE
	if sim.has_device(its["by"]):
		its["called"] = sim.device_name(its["by"])
	port.ip = its["ip"]
	port.mask = its["mask"]
	device.gateway = its["gateway"]
	device.dns = its["dns"]


static func to_plain(sim: LabSim, id: String) -> Dictionary:
	var its: Dictionary = sim.lent[id]
	return {"ip": Ip.to_text(its["ip"]), "mask": Ip.to_text(its["mask"]), "gateway": Ip.to_text(its["gateway"]), "dns": Ip.to_text(its["dns"]), "by": its["by"], "called": sim.lender_of(id)}


## Read what to_plain() wrote. Returns false for what no router and no server could have lent.
static func from_plain(sim: LabSim, id: String, raw: Variant) -> bool:
	if not raw is Dictionary or not ["ip", "mask", "gateway", "dns", "by", "called"].all(func(key: String) -> bool: return (raw as Dictionary).get(key) is String and str(raw[key]).length() < 400):
		return false
	var by: String = raw["by"]
	var called: String = raw["called"]
	if raw["ip"] == "" or not bool(sim.check_host(raw["ip"], raw["mask"], raw["gateway"])["ok"]) or (raw["dns"] != "" and not Ip.is_unicast(Ip.parse(raw["dns"]))) \
			or RegEx.create_from_string("\\A(?:d|vm)[1-9][0-9]{0,6}\\z").search(by) == null or called.strip_edges() != called or called == "" or called.length() > 40 or LabSheet.has_signs(called):
		return false
	sim.lent[id] = {"ip": Ip.parse(raw["ip"]), "mask": Ip.parse(raw["mask"]), "gateway": Ip.parse(raw["gateway"]), "dns": Ip.parse(raw["dns"]), "by": by, "called": called, "place": ""}
	return true


## After a sheet has been read: they sit where they sat.
static func find_places(sim: LabSim) -> void:
	for id: String in sim.lent:
		sim.lent[id]["place"] = place(sim, sim.dev(id))
