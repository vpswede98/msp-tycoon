class_name Sites
extends RefCounted
## The places outside the garage: what stands there from the start, when somebody is there to open
## the door, what a box remembers when the power goes, and the boxes that are brought along.
##
## What each place is like is in data/sites.json. Nothing of a place is in the game before
## put_in_place() has been called for it. NetworkSim holds where the player is, and all the devices.

const BUTTON := "button"


# ---------------------------------------------------------------------------
# Places

## What a place is called in the middle of a sentence.
static func called(sim: NetworkSim, site: String) -> String:
	return str(sim.site_info(site).get("name", site))


static func is_known(sim: NetworkSim, site: String) -> bool:
	return sim.known.has(site)


## True for a customer that only Zeb goes to. The player hears of the place on the phone, and it is not on the map.
static func is_by_phone(sim: NetworkSim, site: String) -> bool:
	return bool(sim.site_info(site).get("by_phone", false))


## Everything that is known of each place: data/sites.json, and those that are only spoken of on the phone.
static func read_all() -> Dictionary:
	var out: Dictionary = OutWork.read_file(NetworkSim.SITES_PATH).duplicate()
	out.merge(OutWork.read_file(Zeb.SITES_PATH))
	out.merge(OutWork.read_file(Standard.SITES_PATH))
	out.merge(OutWork.read_file(RaceDay.SITES_PATH))
	out.merge(OutWork.read_file(ShopDay.SITES_PATH))
	return out


## True for a place that is the firm's own: the garage, and one that has been rented.
static func is_ours(sim: NetworkSim, site: String) -> bool:
	return site == NetworkSim.GARAGE or sim.firm.rented.has(site)


## Whether somebody who sets out now is let in there, and the first day they are: {"open", "day"}.
static func opens(sim: NetworkSim, site: String) -> Dictionary:
	if site == OutWork.CLINIC and NightGuest.is_on(sim.firm):
		return {"open": true, "day": sim.firm.day}  # somebody is there and lets us in
	var hours: Dictionary = sim.site_info(site).get("open", {}) as Dictionary
	if hours.is_empty():
		return {"open": true, "day": sim.firm.day}
	var there: int = sim.firm.clock + sim.firm.minutes_for("go")
	var day: int = sim.firm.day
	if there >= GameDate.minutes_of(str(hours["until"])):
		day += 1
	while not (hours["weekdays"] as Array).any(func(weekday: Variant) -> bool: return int(weekday) == GameDate.weekday_of(day)) or GameDate.is_holiday(day):
		day += 1
	return {"open": day == sim.firm.day, "day": day}


## Everything in a place as it is when the player hears of it, with its cables and its line. The
## place is on the map from now on. Doing it again changes nothing.
static func put_in_place(sim: NetworkSim, site: String) -> void:
	if is_known(sim, site) or sim.site_info(site).is_empty():
		return
	var facts: Dictionary = sim.site_info(site)
	add_devices(sim, site)
	for ends: Array in facts.get("cables", []) as Array:
		sim._join(str(ends[0]), str(ends[1]))
	var line: Dictionary = (facts.get("line", {}) as Dictionary).get("start", {}) as Dictionary
	if not line.is_empty():
		sim.firm.lines[site] = {"plan": str(line["plan"]), "state": "active", "day": -1, "ip": str(line["ip"])}
	if facts.has("started"):
		# Everything there came back in the morning after the power was gone.
		var night: int = sim.firm.night_call.day
		_note_started(sim, site, night + 1 if night >= 0 else sim.firm.day, GameDate.minutes_of(str(facts["started"])))
	sim._settle()


## The devices of a place, as they are set from the start, without cables. A save is read into these.
static func add_devices(sim: NetworkSim, site: String) -> void:
	sim.known.append(site)
	for info: Dictionary in sim.site_info(site).get("devices", []) as Array:
		sim._add_device(info, site)
		sim._sleepers = sim._sleepers or bool(info.get("sleeps", false))
	sim.hosting.more_services.append_array(sim.site_info(site).get("services", []) as Array)


# ---------------------------------------------------------------------------
# What a box remembers

## True for a model that forgets what it is set to when the power goes, unless somebody has saved it.
static func forgets(sim: NetworkSim, device: NetworkSim.SimDevice) -> bool:
	return has_button(sim, device) or Console.is_typed(sim, device)


## True for one of those with a page, and a Save button on it.
static func has_button(sim: NetworkSim, device: NetworkSim.SimDevice) -> bool:
	return str((sim._models.get(device.model, {}) as Dictionary).get("saves", "")) == BUTTON


## Everything a router or a switch is set to, as plain values. Nothing it was handed by others is in it.
static func settings(device: NetworkSim.SimDevice) -> Dictionary:
	if device.kind == "switch":
		return Console.settings(device)
	var wan: NetworkSim.SimPort = device.ports[NetworkSim.WAN] as NetworkSim.SimPort
	var typed: bool = device.wan_mode == "fixed"
	var out: Dictionary = {
		"wan_mode": device.wan_mode, "wan_ip": Ip.to_text(wan.ip) if typed else "", "wan_mask": Ip.to_text(wan.mask) if typed else "",
		"wan_gateway": Ip.to_text(device.wan_gateway) if typed else "", "dns": Ip.to_text(device.dns), "nat": device.nat,
		"extra_ip": Ip.to_text(device.extra_ip), "rules": device.rules.duplicate(true), "next_rule_id": device.next_rule_id,
		"nets": device.nets.map(func(net: RouterNet) -> Dictionary: return net.to_dict()),
	}
	if not device.routes.is_empty():
		out["routes"] = Routes.to_plain(device)
	return out


## Set it to what settings() gave. Returns false when no command could have set it so.
static func take_settings(sim: NetworkSim, device: NetworkSim.SimDevice, kept: Dictionary) -> bool:
	if device.kind == "switch":
		return Console.take_settings(sim, device, kept)
	var wanted: Dictionary = kept.duplicate(true)
	if not wanted.get("nets", null) is Array:
		return false
	for raw: Variant in wanted["nets"] as Array:
		if not raw is Dictionary or not (raw as Dictionary).get("dhcp", null) is Dictionary:
			return false
		raw["dhcp"]["leases"] = {}
	device.rules = []
	if not str(wanted.get("wan_mode", "")) in ["none", "fixed", "auto"] or not SimSave._load_nets(sim, device, wanted) or not SimSave._load_door(sim, device, wanted) \
			or not Routes.load_plain(sim, device, wanted):
		return false
	device.wan_mode = str(wanted["wan_mode"])
	device.wan_leased = false
	device.wan_from = ""
	var wan: NetworkSim.SimPort = device.ports[NetworkSim.WAN] as NetworkSim.SimPort
	wan.ip = Ip.parse(str(wanted.get("wan_ip", "")))
	wan.mask = Ip.parse(str(wanted.get("wan_mask", "")))
	device.wan_gateway = Ip.parse(str(wanted.get("wan_gateway", "")))
	device.dns = Ip.parse(str(wanted.get("dns", "")))
	device.nat = bool(wanted.get("nat", true))
	sim._mark_lan_ports(device)
	return true


static func keep_settings(device: NetworkSim.SimDevice) -> void:
	device.kept = settings(device)


## What this one is set to after its power has been gone: what was saved on it last, or what it
## came out of its box with when nothing ever was.
static func after_restart(sim: NetworkSim, device: NetworkSim.SimDevice) -> Dictionary:
	if not device.kept.is_empty():
		return device.kept
	return Console.blank(device) if device.kind == "switch" else settings(sim._new_device(device.info, device.site))


## True when something on it would be gone after a power cut.
static func is_unsaved(sim: NetworkSim, device: NetworkSim.SimDevice) -> bool:
	return forgets(sim, device) and settings(device) != after_restart(sim, device)


## The power has been gone in this place and is back. Whatever nobody saved is forgotten, and
## everybody who asks for an address asks again.
static func restart(sim: NetworkSim, site: String, day: int, minutes: int) -> void:
	for device_id: String in sim._device_order:
		var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
		if device.site == site:
			_forget(sim, device)
	_note_started(sim, site, day, minutes)
	sim._settle()


## The same for one thing that has had its plug out.
static func restart_one(sim: NetworkSim, device_id: String, day: int, minutes: int) -> void:
	var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
	_forget(sim, device)
	device.started_day = day
	device.started_at = minutes
	sim._settle()


static func _forget(sim: NetworkSim, device: NetworkSim.SimDevice) -> void:
	if forgets(sim, device):
		var called: String = device.called
		take_settings(sim, device, after_restart(sim, device).duplicate(true))
		if device.kind == "switch":
			Console.note_start(sim, device, called)
	if device.wan_leased:
		IspLines._release(device)
	for net: RouterNet in device.nets:
		net.leases = {}
		net.renewed = {}


static func _note_started(sim: NetworkSim, site: String, day: int, minutes: int) -> void:
	for device_id: String in sim._device_order:
		var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
		if device.site == site:
			device.started_day = day
			device.started_at = minutes


# ---------------------------------------------------------------------------
# What is brought along

## Which device in a place an item becomes when it is put there, and which one it can take the
## place of: {"device", "instead_of"}, or {} when there is no use for it there.
static func takes(sim: NetworkSim, site: String, item_id: String) -> Dictionary:
	return use_of(sim.site_info(site), item_id)


## The same from what data/sites.json says of the place. What is only there for routes, or for the roof, has no use before there are any.
static func use_of(info: Dictionary, item_id: String) -> Dictionary:
	var found: Dictionary = (info.get("takes", {}) as Dictionary).get(item_id, {}) as Dictionary
	return {} if (str(found.get("for", "")) == "routes" and not Routes.is_open()) or (str(found.get("for", "")) == "roofs" and not Roofs.is_open()) else found


## True when another model stands where this order was put: it has made way for a better one, and only its papers are left.
static func has_made_way(sim: NetworkSim, order: Dictionary) -> bool:
	var device: NetworkSim.SimDevice = sim.dev(str(order.get("device", "")))
	return str(order.get("site", "")) == OutWork.OFFICE and device != null and device.kind == "nat_router" and device.model != str(sim.firm.item_info(str(order["item"])).get("model", device.model))


## Everything an order becomes there: some come as a pair.
static func devices_of(sim: NetworkSim, order_id: int) -> Array:
	var order: Dictionary = sim.firm.order_info(order_id)
	var found: Dictionary = takes(sim, str(order["site"]), str(order["item"]))
	return [] if bool(found.get("cable", false)) else [str(found["device"])] + (found.get("also", []) as Array)


## What stands already where this item would go, when there is room for one, or "".
static func taken_by(sim: NetworkSim, site: String, item_id: String) -> String:
	var room: String = str(takes(sim, site, item_id).get("room", ""))
	for other: String in sim.site_info(site).get("takes", {}):
		var there: Dictionary = takes(sim, site, other)
		if room != "" and str(there.get("room", "")) == room and sim.is_present(str(there["device"])):
			return str(there["device"])
	return ""


## The new box takes the place of the old one, with every cable in the port it had and every setting read over.
static func swap(sim: NetworkSim, order_id: int) -> String:
	var order: Dictionary = sim.firm.order_info(order_id)
	if str(order["site"]) == MillWork.MILL:
		return MillStorm.swap(sim, order_id)
	var device: NetworkSim.SimDevice = sim._dev(str(takes(sim, str(order["site"]), str(order["item"]))["instead_of"]))
	sim._become(device, str(sim.firm.item_info(str(order["item"]))["model"]))
	device.name = str(order["name"])
	sim.firm.mark_placed(order_id, device.id)
	sim._settle()
	return device.id


## The router that made way for a new one in the garage lies in the attic.
static func has_old_router(sim: NetworkSim) -> bool:
	return (sim._devices["router5"] as NetworkSim.SimDevice).model != str((sim._devices["router5"] as NetworkSim.SimDevice).info["model"]) \
			and sim.firm.brought_order("r5_attic") < 0


## Take the old router along to a place. It still has the inside network the garage had, since nobody has
## touched it. Returns the order's id: it can be put in place like anything else.
static func bring_old_router(sim: NetworkSim, site: String) -> int:
	var order_id: int = sim.firm.bring("r5_attic", site)
	var old: NetworkSim.SimDevice = sim._dev(str(takes(sim, site, "r5_attic")["device"]))
	var garage: RouterNet = (sim._devices["router5"] as NetworkSim.SimDevice).nets[0]
	var net: RouterNet = old.nets[0]
	net.ip = garage.ip
	net.mask = garage.mask
	net.dhcp_on = garage.dhcp_on
	net.dhcp_first = garage.dhcp_first
	net.dhcp_last = garage.dhcp_last
	net.lend_for(garage.lease_minutes, sim.now())
	sim._mark_lan_ports(old)
	return order_id
