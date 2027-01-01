class_name SimSave
extends RefCounted
## What of a NetworkSim goes into a save, and how it is read back. A save is checked piece by
## piece: what no command could have made is refused.
##
## SaveFile puts it on disk and brings older saves up to this version.

## Everything needed to carry on later: the generator, every device setting, the cables,
## the ISP's side, the firm and the jobs. Plain values only, so it can be written as JSON.
static func to_save(sim: NetworkSim) -> Dictionary:
	var devices: Dictionary = {}
	for device_id: String in sim._device_order:
		var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
		if sim.is_not_ours_yet(device):
			continue
		var ports: Dictionary = {}
		for port_name: String in device.port_order:
			var port: NetworkSim.SimPort = device.ports[port_name] as NetworkSim.SimPort
			ports[port_name] = {"ip": Ip.to_text(port.ip), "mask": Ip.to_text(port.mask)}
			if device.kind == "switch":
				(ports[port_name] as Dictionary).merge(sim._port_vlans(port))
		devices[device_id] = {
			"name": device.name, "site": device.site, "present": device.present, "stored": device.stored,
			"gateway": Ip.to_text(device.gateway), "dns": Ip.to_text(device.dns), "ports": ports,
			"wan_mode": device.wan_mode, "wan_gateway": Ip.to_text(device.wan_gateway),
			"wan_leased": device.wan_leased, "nat": device.nat,
		}
		if device.site != NetworkSim.GARAGE:
			(devices[device_id] as Dictionary).merge({"auto": device.auto, "wan_from": device.wan_from, "kept": device.kept.duplicate(true),
					"started": {"day": device.started_day, "minutes": device.started_at}})
		if device.dead:
			devices[device_id]["dead"] = true
		if sim.firm.care.is_on():
			(devices[device_id] as Dictionary).merge(Care.device_entry(sim, device))
		if device.kind == "nat_router":
			devices[device_id]["model"] = device.model
			devices[device_id]["rules"] = device.rules.duplicate(true)
			var nets: Array[Dictionary] = []
			for net: RouterNet in device.nets:
				var leases: Dictionary = {}
				for leased_id: String in net.leases:
					leases[leased_id] = Ip.to_text(int(net.leases[leased_id]))
				nets.append(net.to_dict())
				nets[nets.size() - 1]["dhcp"]["leases"] = leases
				if net.lease_minutes > 0:
					nets[nets.size() - 1]["dhcp"]["renewed"] = net.renewed.duplicate()
			devices[device_id]["nets"] = nets
			devices[device_id]["extra_ip"] = Ip.to_text(device.extra_ip)
			devices[device_id]["next_rule_id"] = device.next_rule_id
			if not device.routes.is_empty():
				devices[device_id]["routes"] = Routes.to_plain(device)
		elif device.kind == "switch":
			devices[device_id]["model"] = device.model
			devices[device_id]["vlans"] = device.vlans.duplicate(true)
			(devices[device_id] as Dictionary).merge(Console.to_save(sim, device))
	var cables: Array[Dictionary] = []
	var ids: Array = sim._cables.keys()
	ids.sort()
	for cable_id: Variant in ids:
		cables.append((sim._cables[cable_id] as Dictionary).duplicate())
	var where: Dictionary = {"at": sim.people[NetworkSim.PLAYER], "known": sim.known.duplicate()}
	if sim.people.size() > 1:
		where["people"] = sim.others()
	var firm: Dictionary = sim.firm.to_save()
	if Sites.is_known(sim, SchoolDay.SITE):
		firm["school"] = sim.firm.school.to_save()
	if sim.firm.errands.is_on():
		firm["errands"] = sim.firm.errands.to_save()
		firm["staff"] = sim.firm.staff.to_save()
	if sim.firm.care.is_on():
		firm["care"] = sim.firm.care.to_save()
	if sim.firm.zeb.is_on():
		firm["zeb"] = sim.firm.zeb.to_save()
	if sim.firm.standard.is_on():
		firm["standard"] = sim.firm.standard.to_save()
	var names: Dictionary = {"names": sim.name_memory.to_save()} if sim.name_memory.is_on else {}
	return names.merged({
		"version": NetworkSim.SAVE_VERSION,
		# 64-bit numbers do not survive JSON as numbers, so these two are text.
		"seed": str(sim._seed), "rng_state": str(sim._rng.state),
		"day": sim.firm.day, "place": where,
		"devices": devices, "cables": cables, "next_cable_id": sim._next_cable_id,
		"isp": {"lease_count": sim._lease_count, "customer_ip": Ip.to_text(sim._customer_ip)},
		"firm": firm, "jobs": sim.jobs.snapshot(), "server": sim.hosting.to_save(),
	})


## Take over what to_save() wrote. Returns false when it cannot be used. The host loads
## into a fresh simulation and throws it away on false, so a half-read save never shows.
static func load_save(sim: NetworkSim, data: Dictionary) -> bool:
	if int(data.get("version", 0)) != NetworkSim.SAVE_VERSION:
		return false
	if not (data.get("devices", null) is Dictionary and data.get("cables", null) is Array and data.get("firm", null) is Dictionary
			and data.get("jobs", null) is Array and data.get("isp", null) is Dictionary):
		return false
	if not str(data.get("seed", "")).is_valid_int() or not str(data.get("rng_state", "")).is_valid_int():
		return false
	if not data.get("server", null) is Dictionary or not sim.hosting.load_save(data["server"] as Dictionary):
		return false
	if not sim.firm.load_save(data["firm"] as Dictionary) or not sim.jobs.restore(data["jobs"] as Array):
		return false
	HomeDay.lay_out(sim)
	ShopDay.lay_out(sim)
	if data.has("names") and not sim.name_memory.load_save(data["names"]):
		return false
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		if not machine.customer.is_empty() and not sim.firm.customers.has(machine.customer) and not Care.has_machine_for(sim, machine.customer) and not ShopDay.has_machine_for(sim.firm, machine.customer):
			return false
	if (sim.firm.upkeep.stop.get("what", []) as Array).has(NetStep.STOP) and sim.firm.net_items().any(func(item_id: String) -> bool:
			return str(sim.firm.order_info(sim.firm.owned_order(str(sim.firm.item_info(item_id)["group"]))).get("state", "")) != "arrived"):
		return false
	for customer: String in sim.firm.customers.ids():
		if not str(sim.firm.customers.of(customer)["home"]).begins_with(NetworkSim.HOST_PREFIX) or not sim._outside.has(str(sim.firm.customers.of(customer)["home"])):
			return false
	if not _load_places(sim, data.get("place", null)) or Sites.is_known(sim, SchoolDay.SITE) != (data["firm"] as Dictionary).has("school"):
		return false
	if sim.firm.care.is_on() and not Care.fits(sim) or not Auction.fits(sim) or not SpringJob.fits(sim) or not Roofs.fits(sim):
		return false
	var saved_devices: Dictionary = data["devices"] as Dictionary
	for device_id: String in sim._device_order:
		if not saved_devices.has(device_id) and bool((sim._devices[device_id] as NetworkSim.SimDevice).info.get("visitor", false)):
			sim._factory(sim._devices[device_id] as NetworkSim.SimDevice)  # a save from before anybody came with it
			for port: NetworkSim.SimPort in (sim._devices[device_id] as NetworkSim.SimDevice).ports.values():
				port.cable_id = -1
			continue
		if not saved_devices.get(device_id, null) is Dictionary:
			return false
		var saved: Dictionary = saved_devices[device_id] as Dictionary
		if not saved.get("ports", null) is Dictionary:
			return false
		var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
		sim._factory(device)
		if not Care.load_device(sim, device, saved):
			return false
		if device.kind != "fibrebox":  # nobody names those, and what an old save calls one may be what it was called then
			device.name = str(saved.get("name", device.name))
		device.present = bool(saved.get("present", device.present))
		device.stored = bool(saved.get("stored", false))
		device.gateway = Ip.parse(str(saved.get("gateway", "")))
		device.dns = Ip.parse(str(saved.get("dns", "")))
		device.wan_mode = str(saved.get("wan_mode", "none"))
		if not device.wan_mode in ["none", "fixed", "auto"]:
			return false
		device.wan_gateway = Ip.parse(str(saved.get("wan_gateway", "")))
		device.wan_leased = bool(saved.get("wan_leased", false))
		device.nat = bool(saved.get("nat", true))
		if device.site != NetworkSim.GARAGE and not _load_more(sim, device, saved):
			return false
		if device.kind in ["nat_router", "switch"]:
			var model: String = str(saved.get("model", ""))
			if not sim._models.has(model) or str((sim._models[model] as Dictionary)["kind"]) != device.kind:
				return false
			sim._become(device, model)
		if device.kind == "nat_router" and not (_load_nets(sim, device, saved) and _load_door(sim, device, saved) and Routes.load_plain(sim, device, saved)):
			return false
		if device.kind == "switch" and not _load_vlans(sim, device, saved):
			return false
		var saved_ports: Dictionary = saved["ports"] as Dictionary
		for port_name: String in device.port_order:
			if not saved_ports.get(port_name, null) is Dictionary or not (saved_ports[port_name] as Dictionary).has_all(["ip", "mask"]):
				return false
			var port: NetworkSim.SimPort = device.ports[port_name] as NetworkSim.SimPort
			port.ip = Ip.parse(str((saved_ports[port_name] as Dictionary).get("ip", "")))
			port.mask = Ip.parse(str((saved_ports[port_name] as Dictionary).get("mask", "")))
			port.cable_id = -1
			if device.kind == "switch" and not _load_port(sim, device, port, saved_ports[port_name] as Dictionary):
				return false
		if device.kind == "switch" and not Console.load_save(sim, device, saved):
			return false
		sim._mark_lan_ports(device)
	sim._cables.clear()
	for raw: Variant in data["cables"] as Array:
		if not raw is Dictionary:
			return false
		var cable: Dictionary = raw as Dictionary
		var cable_id: int = int(cable.get("id", -1))
		var a: String = str(cable.get("a", ""))
		var b: String = str(cable.get("b", ""))
		if sim.is_wireless(a) != sim.is_wireless(b) or sim.site_of(sim.device_of(a)) != sim.site_of(sim.device_of(b)):
			return false
		if cable_id < 1 or sim._cables.has(cable_id) or a == b or not sim.has_port(a) or not sim.has_port(b) or sim.port_in_use(a) or sim.port_in_use(b):
			return false
		sim._cables[cable_id] = {"id": cable_id, "a": a, "b": b}
		sim._port(a).cable_id = cable_id
		sim._port(b).cable_id = cable_id
	sim._next_cable_id = int(data.get("next_cable_id", 1))
	for cable_id: Variant in sim._cables.keys():
		sim._next_cable_id = maxi(sim._next_cable_id, int(cable_id) + 1)
	var isp: Dictionary = data["isp"] as Dictionary
	if not isp.has_all(["lease_count", "customer_ip"]):
		return false
	sim._lease_count = int(isp.get("lease_count", 0))
	sim._customer_ip = Ip.parse(str(isp.get("customer_ip", "")))
	sim._seed = str(data["seed"]).to_int()
	sim._rng.seed = sim._seed
	sim._rng.state = str(data["rng_state"]).to_int()
	if not _fits_together(sim):
		return false
	MillWork.forget_early_offer(sim)
	Auction.put_out(sim)
	Roofs.turn_on(sim)
	return true


## The places that are on the map, each with its devices, and where the player is. "people" is where the others
## are. It is only there when there are any.
static func _load_places(sim: NetworkSim, saved: Variant) -> bool:
	if not saved is Dictionary or not (saved as Dictionary).get("known", null) is Array or str((saved["known"] as Array + [""])[0]) != NetworkSim.GARAGE:
		return false
	for site: Variant in (saved["known"] as Array).slice(1):
		if Sites.is_known(sim, str(site)) or sim.site_info(str(site)).is_empty():
			return false
		Sites.add_devices(sim, str(site))
	sim.place = str((saved as Dictionary).get("at", ""))
	if not (saved as Dictionary).get("people", {}) is Dictionary:
		return false
	var others: Dictionary = (saved as Dictionary).get("people", {}) as Dictionary
	for person: Variant in others:
		if str(person).is_empty() or str(person) == NetworkSim.PLAYER or not others[person] is String or not Sites.is_known(sim, str(others[person])):
			return false
		# Nobody of those works here any more: see Staff.put_away().
		if not Staff.PEOPLE.has(str(person)) or sim.firm.staff.hired == str(person):
			sim.add_person(str(person), str(others[person]))
	return Sites.is_known(sim, sim.place) and sim.firm.lines.keys().all(func(site: String) -> bool: return Sites.is_known(sim, site))


## What only the things outside the garage have.
static func _load_more(sim: NetworkSim, device: NetworkSim.SimDevice, saved: Dictionary) -> bool:
	if not saved.get("kept", null) is Dictionary or not saved.get("started", null) is Dictionary or not (saved["started"] as Dictionary).has_all(["day", "minutes"]) or not saved.get("auto", null) is bool:
		return false
	if bool(saved["auto"]) != device.auto and not bool(device.info.get("chooses", false)):
		return false
	if device.kind == "nat_router" and not (saved["kept"] as Dictionary).is_empty():
		# It has to be something the box can be set to.
		var trial: NetworkSim.SimDevice = sim._new_device(device.info, device.site)
		if not Sites.take_settings(sim, trial, saved["kept"] as Dictionary):
			return false
		device.kept = Sites.settings(trial)
	if Console.is_typed(sim, device) and not (saved["kept"] as Dictionary).is_empty():
		device.kept = Console.tidy(sim, device, saved["kept"] as Dictionary)
		if device.kept.is_empty():
			return false
	device.auto = bool(saved["auto"])
	device.wan_from = str(saved.get("wan_from", ""))
	if device.wan_from != "" and sim.device_kind(device.wan_from) != "nat_router":
		return false
	device.started_day = _whole((saved["started"] as Dictionary).get("day", null))
	device.started_at = _whole((saved["started"] as Dictionary).get("minutes", null))
	if not saved.get("dead", false) is bool:
		return false
	device.dead = bool(saved.get("dead", false))
	# One that was dead when we came to it is never mended, only replaced.
	if bool(device.info.get("dead", false)):
		return device.dead
	if device.dead and (device.site != MillWork.MILL or not sim.firm.mill.dead.has(device.id)):
		return false
	return true


## What can only be judged once all of a save is read. Mends the one thing that would leave
## the player waiting for ever: the next customer without a day to write on.
## An inside network with the ISP's own numbers is let through: older games allowed it, and the
## player can still change it.
static func _fits_together(sim: NetworkSim) -> bool:
	if sim.firm.mill.has_come_to(MillJob.ASKED) != Sites.is_known(sim, MillWork.MILL) or (Sites.is_known(sim, MillWork.MILL) and not (MillYard.fits(sim) and MillGlass.fits(sim))):
		return false
	if Sites.is_known(sim, MillWork.MILL):
		MillGlass.move_old_boxes(sim)
	if not Zeb.fits(sim) or not Standard.fits(sim) or not HomeDay.fits(sim) or not ShopDay.fits(sim) or not RaceDay.fits(sim):
		return false
	ZebCall.move_old_boxes(sim)
	if not Console.fits(sim):
		return false
	if sim.firm.net.is_fitted() and not sim.has_net_boxes():
		return false
	if sim.firm.night_call.is_on():
		var plugs: Array = sim.firm.night_call.plugs.keys()
		if plugs.size() != sim.plugged_things().size() or not sim.plugged_things().all(func(thing: String) -> bool: return plugs.has(thing)):
			return false
		if not sim.firm.night_call.wires.keys().all(func(port: String) -> bool: return sim.has_port(port) and sim.has_port(str(sim.firm.night_call.wires[port]))):
			return false
	if not _can_be_done(sim, sim.firm.upkeep.stop.get("what", []) as Array):
		sim.firm.upkeep.stop = {}
	if sim.firm.net.state == NetStep.DONE:
		sim.firm.customers.let_go(sim.firm.day)
	NightPower.note_who_is_in(sim)
	if sim.firm.care.is_on():
		Care.open_net(sim)
	return true


## Whether everything a planned stop is for is really here. One that is not is dropped, and
## the rest of the game is kept.
static func _can_be_done(sim: NetworkSim, what: Array) -> bool:
	var is_done: bool = str(sim.firm.upkeep.stop.get("hands", "")) in [Upkeep.IN, Upkeep.STARTED]
	for index: int in what.size():
		var item: String = str(what[index])
		if what.find(what[index]) != index:
			return false
		if item == NetStep.STOP:
			continue
		if item == Upkeep.MOVE:
			if what.size() > 1 or sim.firm.upkeep.move_state != ("done" if is_done else "shelf_up"):
				return false
		elif str(sim.firm.item_info(item).get("kind", "")) != "part" \
				or str(sim.firm.order_info(sim.firm.owned_order(str(sim.firm.item_info(item)["group"]))).get("state", "")) != ("placed" if is_done else "arrived"):
			return false
	return true


## A whole number from a save, or -1 for anything else.
static func _whole(value: Variant) -> int:
	if not (value is int or value is float) or float(value) != floorf(float(value)):
		return -1
	return int(value)


static func _load_vlans(sim: NetworkSim, device: NetworkSim.SimDevice, saved: Dictionary) -> bool:
	if not saved.get("vlans", null) is Array:
		return false
	device.vlans = []
	for raw: Variant in saved["vlans"] as Array:
		if not raw is Dictionary:
			return false
		var vlan: int = _whole((raw as Dictionary).get("id", null))
		var name: Variant = (raw as Dictionary).get("name", null)
		if not name is String or sim.has_vlan(device.id, vlan) or not bool(sim.check_vlan(device.id, vlan, str(name))["ok"]):
			return false
		# One that is typed to never lets go of the name of VLAN 1. An older game did.
		device.vlans.append({"id": vlan, "name": str(name) if vlan != 1 or not Console.is_typed(sim, device) else str(device.info.get("vlan_name", ""))})
	return sim.has_vlan(device.id, 1)


static func _load_port(sim: NetworkSim, device: NetworkSim.SimDevice, port: NetworkSim.SimPort, saved: Dictionary) -> bool:
	if not saved.get("mode", null) in ["access", "trunk"] or not saved.get("allowed", null) is Array or (saved["allowed"] as Array).size() >= Console.room_for(sim, device) \
			or not saved.get("shut", false) is bool:
		return false
	port.shut = bool(saved.get("shut", false))
	if port.shut and not Console.is_typed(sim, device):
		return false
	port.trunk = str(saved["mode"]) == "trunk"
	port.vlan = _whole(saved.get("vlan", null))
	port.allowed = []
	for raw: Variant in saved["allowed"] as Array:
		var vlan: int = _whole(raw)
		if not Console.takes_vlan(sim, device, vlan) or port.allowed.has(vlan) or vlan == port.vlan:
			return false
		port.allowed.append(vlan)
	return Console.takes_vlan(sim, device, port.vlan) and (port.trunk or port.allowed.is_empty()) and (device.managed or (port.vlan == 1 and not port.trunk))


## The router's inside networks. Each has to be one that a command could have made.
static func _load_nets(sim: NetworkSim, device: NetworkSim.SimDevice, saved: Dictionary) -> bool:
	if not saved.get("nets", null) is Array or (saved["nets"] as Array).is_empty() or (saved["nets"] as Array).size() > device.net_limit:
		return false
	device.nets = []
	for raw: Variant in saved["nets"] as Array:
		if not raw is Dictionary:
			return false
		var entry: Dictionary = raw as Dictionary
		var net := RouterNet.new()
		net.id = _whole(entry.get("id", null))
		net.tag = _whole(entry.get("tag", null))
		if net.id < 1 or sim.net_of(device, net.id) != null or (net.id == RouterNet.FIRST) != device.nets.is_empty() \
				or not (entry.get("dhcp", null) is Dictionary and entry.get("reach", null) is Array and entry.get("name", null) is String and entry.get("port", null) is String):
			return false
		net.name = str(entry["name"])
		net.port = str(entry["port"])
		var checked: Dictionary = sim.check_interface(str(entry.get("ip", "")), str(entry.get("mask", "")))
		if str(entry.get("ip", "")) == "" and str(entry.get("mask", "")) == "" and sim.may_have_no_address(device):
			checked = {"ok": true, "ip": -1, "mask": -1}
		if not bool(checked["ok"]) or net.name.length() > int(sim._net_values().get("name_max", 20)):
			return false
		net.ip = int(checked["ip"])
		net.mask = int(checked["mask"])
		if net.id == RouterNet.FIRST:
			if not net.port.is_empty() or net.tag != 0:
				return false
		elif net.port == NetworkSim.WAN or not device.ports.has(net.port) or net.tag < 0 or net.tag > NetworkSim.VLAN_MAX:
			return false
		for other: RouterNet in device.nets:
			if Ip.overlaps(net.ip, net.mask, other.ip, other.mask) or (net.port == other.port and net.tag == other.tag):
				return false
		var dhcp: Dictionary = entry["dhcp"] as Dictionary
		net.dhcp_on = bool(dhcp.get("on", false))
		net.dhcp_first = Ip.parse(str(dhcp.get("first", "")))
		net.dhcp_last = Ip.parse(str(dhcp.get("last", "")))
		if net.dhcp_on and not str(sim.check_range(net.ip, net.mask, net.dhcp_first, net.dhcp_last)["code"]).is_empty():
			return false
		if not dhcp.get("leases", null) is Dictionary:
			return false
		var leases: Dictionary = dhcp["leases"] as Dictionary
		for leased_id: String in leases:
			if not (sim._devices.has(leased_id) or (device.site == SchoolDay.SITE and SchoolDay.is_visitor(leased_id))) or Ip.parse(str(leases[leased_id])) < 0:
				return false
			net.leases[leased_id] = Ip.parse(str(leases[leased_id]))
		if not _load_lease_time(sim, net, dhcp):
			return false
		device.nets.append(net)
	for place: int in device.nets.size():
		for raw: Variant in (saved["nets"][place] as Dictionary)["reach"] as Array:
			var other_id: int = _whole(raw)
			if other_id == device.nets[place].id or sim.net_of(device, other_id) == null or device.nets[place].reach.has(other_id):
				return false
			device.nets[place].reach.append(other_id)
	return ReachPorts.load_nets(sim, device, saved["nets"])


## A lease time is only there when one has been set, with when each lease was last renewed.
static func _load_lease_time(sim: NetworkSim, net: RouterNet, dhcp: Dictionary) -> bool:
	if not dhcp.has("minutes"):
		return not dhcp.has("renewed")
	net.lease_minutes = _whole(dhcp["minutes"])
	if net.lease_minutes < 1 or not Leases.check_time(sim, net.lease_minutes).is_empty() or not dhcp.get("renewed", {}) is Dictionary:
		return false
	var renewed: Dictionary = dhcp.get("renewed", {}) as Dictionary
	if renewed.size() != net.leases.size():
		return false
	for leased_id: String in net.leases:
		var at: Variant = renewed.get(leased_id, null)
		# It can be from before the first day, and from later today: the whole school day has been when somebody of ours rings from there at ten.
		# On the night at the clinic today goes on past midnight.
		if not (at is int or at is float) or float(at) != floorf(float(at)) or int(at) > sim.firm.day * GameDate.DAY_MINUTES + sim.firm.latest_clock():
			return false
		net.renewed[leased_id] = int(at)
	return true


static func _load_door(sim: NetworkSim, device: NetworkSim.SimDevice, saved: Dictionary) -> bool:
	if not saved.get("rules", null) is Array:
		return false
	device.extra_ip = Ip.parse(str(saved.get("extra_ip", "")))
	device.next_rule_id = int(saved.get("next_rule_id", 1))
	for raw: Variant in saved["rules"] as Array:
		if not raw is Dictionary or _whole((raw as Dictionary).get("id", 0)) < 0:
			return false
		var rule: Dictionary = FirewallRule.tidy(raw as Dictionary)
		var rule_id: int = int((raw as Dictionary).get("id", 0))
		var is_allow: bool = str(rule["action"]) == FirewallRule.ALLOW
		if not (FirewallRule.ACTIONS.has(str(rule["action"])) and NetworkSim.PROTOS.has(str(rule["proto"])) and int(rule["outside"]) in [1, 2]
				and int(rule["port"]) >= 0 and int(rule["to_port"]) >= 0 and (str(rule["from"]) == NetworkSim.ANY or Ip.parse(str(rule["from"])) >= 0)
				and (not is_allow or Ip.parse(str(rule["to_ip"])) >= 0)) or device.rules.any(func(other: Dictionary) -> bool: return int(other["id"]) == rule_id):
			return false
		device.rules.append(sim._kept_rule(rule_id, rule))
		device.next_rule_id = maxi(device.next_rule_id, rule_id + 1)
	return true
