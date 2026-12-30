class_name SchoolPrank
extends RefCounted
## What the pupil in seat 12 did on the box's page, on the last lesson on a Thursday. He made it hand out few addresses from an odd number on. The other
## computers had theirs before the front row did, so the front row gets none. Where that would not leave the front row without, because addresses are typed in
## there or because nobody else is there to take the few, he has typed in another gateway on the front row instead.


static func blank() -> Dictionary:
	return {"how": "", "day": -1, "router": "", "net": 0, "before_first": "", "before_last": "", "odd_first": "", "odd_last": ""}


static func front_row() -> Array:
	return Care.value("prank")["front_row"]


## The last Thursday before a day, when they had maths.
static func maths_before(day: int) -> int:
	day -= 1
	while GameDate.weekday_of(day) != 3 or not SchoolDay.is_school_day(day):
		day -= 1
	return day


static func maths_after(day: int) -> int:
	day += 1
	while GameDate.weekday_of(day) != 3 or not SchoolDay.is_school_day(day):
		day += 1
	return day


static func play(sim: NetworkSim) -> void:
	var care: Care = sim.firm.care
	care.school = blank()
	care.school["day"] = maths_before(sim.firm.day)
	sim.firm.school.touched = true  # from now on the box's list is what it is, and not worked out from the day
	var giver: Dictionary = _giver(sim)
	if giver.is_empty() or not _narrow(sim, giver["router"], giver["net"]):
		_type_gateway(sim)
	sim._school_found = {}


static func _giver(sim: NetworkSim) -> Dictionary:
	var kept: String = sim._awake
	sim._awake = SchoolDay.SITE
	var out: Dictionary = {}
	for id: Variant in front_row():
		var pc: NetworkSim.SimDevice = sim.dev(str(id))
		var found: Dictionary = sim._giver_near(pc, pc.port_order[0]) if pc.auto else {}
		if found.is_empty() or (not out.is_empty() and out["net"] != found["net"]):
			out = {}
			break
		out = found
	sim._awake = kept
	return out


## Leave just enough addresses for everybody else on that network. False, with nothing changed, when the front row would have addresses all the same.
static func _narrow(sim: NetworkSim, router: NetworkSim.SimDevice, net: RouterNet) -> bool:
	var kept: String = sim._awake
	sim._awake = SchoolDay.SITE
	var others: Array[String] = []
	for id: String in sim._device_order:
		var device: NetworkSim.SimDevice = sim.dev(id)
		if device.site == SchoolDay.SITE and device.kind == "pc" and device.auto and not front_row().has(id) and sim._giver_near(device, device.port_order[0]).get("net", null) == net:
			others.append(id)
	var first: int = net.dhcp_first + int(Care.value("prank")["skip"])
	if first + others.size() - 1 > net.dhcp_last:
		first = net.dhcp_last - others.size() + 1
	if others.is_empty() or first <= net.dhcp_first:
		sim._awake = kept
		return false
	var before: Array = [net.dhcp_first, net.dhcp_last, net.leases, net.renewed]
	net.dhcp_first = first
	net.dhcp_last = first + others.size() - 1
	net.leases = {}
	net.renewed = {}
	for at: int in others.size():
		net.leases[others[at]] = first + at
		if net.lease_minutes > 0:
			net.renewed[others[at]] = sim.now()
	# Another box in there may have addresses for the front row.
	var finds_another: bool = front_row().any(func(id: Variant) -> bool:
		var found: Dictionary = sim._giver_near(sim.dev(str(id)), sim.dev(str(id)).port_order[0])
		return not found.is_empty() and sim._has_address_for(found["net"], str(id)))
	sim._awake = kept
	if finds_another:
		net.dhcp_first = before[0]
		net.dhcp_last = before[1]
		net.leases = before[2]
		net.renewed = before[3]
		return false
	sim.firm.care.school.merge({"how": "range", "router": router.id, "net": net.id, "before_first": Ip.to_text(before[0]), "before_last": Ip.to_text(before[1]),
			"odd_first": Ip.to_text(net.dhcp_first), "odd_last": Ip.to_text(net.dhcp_last)}, true)
	return true


## Another gateway on each computer in the front row. One that gets its address from the box has to be given one by hand first, or it would
## have the right gateway again at once.
static func _type_gateway(sim: NetworkSim) -> void:
	sim.firm.care.school["how"] = "typed"
	sim.firm.care.school["odd_first"] = str(Care.value("prank")["gateway"])
	var kept: String = sim._awake
	sim._awake = SchoolDay.SITE
	var asking: Array = front_row().map(func(id: Variant) -> NetworkSim.SimDevice: return sim.dev(str(id))).filter(func(pc: NetworkSim.SimDevice) -> bool: return pc.auto)
	for pc: NetworkSim.SimDevice in asking:
		sim._settle_auto(pc)
	for pc: NetworkSim.SimDevice in asking:
		var port: NetworkSim.SimPort = pc.ports[pc.port_order[0]]
		if port.ip < 0:
			continue  # it has no address, and nobody can type a gateway in without one
		var address: int = _free_beside(sim, sim._giver_near(pc, port.name)["net"], port.ip)
		pc.auto = false
		sim._lease_from(null, pc.id)
		port.ip = address
	sim._awake = kept
	for id: Variant in front_row():
		if not sim.dev(str(id)).auto:
			sim.dev(str(id)).gateway = Ip.parse(str(Care.value("prank")["gateway"]))


## An address on this network that no box there lends to anybody and nobody has, from the top. `own` when there is none.
static func _free_beside(sim: NetworkSim, net: RouterNet, own: int) -> int:
	for address: int in range(net.highest(), net.lowest() - 1, -1):
		if address == net.ip or (net.dhcp_on and address >= net.dhcp_first and address <= net.dhcp_last) or net.leases.values().has(address):
			continue
		if Walk._holders_of(sim, address, SchoolDay.SITE).is_empty():
			return address
	return own


## All sixteen are on the internet, and none of them gets to a page that opens with the password it came with.
static func is_mended(sim: NetworkSim) -> bool:
	return bool(sim.how_site(SchoolDay.SITE)["mended"]) and (Care.found(sim)["school_page"] as Array).is_empty()


## A router's page is on its address in its first network, and gets no further than that network and those that may reach it.
## [{"from": a computer in the room, "router"}] for each that gets there and is let in by the password it came with.
static func page_from(sim: NetworkSim) -> Array:
	var out: Array = []
	var kept: Dictionary = SchoolDay._keep(sim)
	sim._awake = SchoolDay.SITE
	for id: String in SchoolDay.room(sim):
		if sim.dev(id).auto:
			sim._settle_auto(sim.dev(id))
	for router_id: String in routers(sim):
		if sim.dev(router_id).password != "":
			continue
		for id: String in SchoolDay.room(sim):
			var result: Dictionary = sim.connect_port(id, sim.dev(router_id).nets[0].ip, 80)
			if str(result["code"]) in ["OK", "PORT_CLOSED"] and str((result["forward"] as Array)[-1]["device"]) == router_id:
				out.append({"from": id, "router": router_id})
	SchoolDay._put_back(sim, kept)
	return out


static func routers(sim: NetworkSim) -> Array:
	return Array(sim._device_order).filter(func(id: String) -> bool: return sim.dev(id).site == SchoolDay.SITE and sim.device_kind(id) == "nat_router" and sim.is_present(id))
