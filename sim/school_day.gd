class_name SchoolDay
extends RefCounted
## The network at Fallåsskolan. An old box lends out fifty addresses and keeps each for eight days, and
## more machines than that come by in a week. Who comes on which weekday is in data/school.json. They come before the first
## lesson, so what is left is for the computer room.
##
## The machines of those who come and go are no devices: they are only names in the box's list. The sixteen in the
## computer room are, and they are off when nobody is there to use them. Until somebody of ours has changed
## something, the list is what it has to be on that day, worked out from the days before.
##
## Whether it works is asked of the network and of nothing else: all sixteen at once, now and the next morning.

const SITE := "school"
const PATH := "res://data/school.json"
const COPIER := "s_copier"
const HOST := "198.51.100.10"
const WEB := 80


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


static func visitors() -> Array:
	return file()["visitors"] as Array


static func is_visitor(id: String) -> bool:
	return id.begins_with("v_") and visitors().any(func(one: Dictionary) -> bool: return str(one["id"]) == id)


static func visitor_name(id: String) -> String:
	for one: Dictionary in visitors() if id.begins_with("v_") else []:
		if str(one["id"]) == id:
			return str(one["name"])
	return id


## What Agneta says when she is asked whose this machine is, or "".
static func agneta_on(id: String) -> String:
	for one: Dictionary in visitors():
		if str(one["id"]) == id:
			return str(one["agneta"])
	return ""


static func room(sim: NetworkSim) -> Array:
	return sim.site_info(SITE)["room"] as Array


static func is_school_day(day: int) -> bool:
	return GameDate.is_working_day(day)


static func next_school_day(day: int) -> int:
	return GameDate.working_day_from(day + 1)


static func _at(key: String) -> int:
	return GameDate.minutes_of(str((file()["day"] as Dictionary)[key]))


# ---------------------------------------------------------------------------
# A day at the school

## Who can ask whom for an address: {asker: [networks, the nearest first]}. It is how the cables go and what is set up, so
## it is the same all day.
static func _who_hears(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {}
	for id: String in room(sim) + (sim.site_info(SITE)["always_on"] as Array):
		var device: NetworkSim.SimDevice = sim.dev(id)
		out[id] = _nets_near(sim, device, device.port_order[0]) if device.auto else []
	for device_id: String in sim._device_order:
		var router: NetworkSim.SimDevice = sim.dev(device_id)
		if router.site == SITE and router.kind == "nat_router" and router.present and router.wan_mode == "auto":
			out[device_id] = _nets_near(sim, router, NetworkSim.WAN)
	# Everybody else hangs on the switch in the staff room, where the office is as well.
	var office: NetworkSim.SimDevice = sim.dev(str((sim.site_info(SITE)["always_on"] as Array)[0]))
	var near: Array = _nets_near(sim, office, office.port_order[0])
	for one: Dictionary in visitors():
		out[str(one["id"])] = near
	return out


static func _nets_near(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String) -> Array:
	var out: Array = []
	if not Rings.at(sim, device, port_name).is_empty():
		return out  # something goes round and round there, and nobody hears the question
	for entry: Dictionary in Wires.segment(sim, device, port_name):
		if int(entry["net"]) > 0 and str(entry["device"]) != device.id and Wires.hears_back(sim, device, port_name, null, entry):
			var net: RouterNet = sim.net_of(sim.dev(str(entry["device"])), int(entry["net"]))
			if net.dhcp_on and not out.has(net):
				out.append(net)
	return out


## Ask for an address as anything does that is switched on: the one it had, or else the lowest that is free.
static func _ask(sim: NetworkSim, asker: String, nets: Array) -> bool:
	for net: RouterNet in nets:
		if net.leases.has(asker) and int(net.leases[asker]) >= net.dhcp_first and int(net.leases[asker]) <= net.dhcp_last:
			# Whoever is switched on says that it is back, and its time starts again.
			Leases.renew(sim, net, asker)
			return true
	for net: RouterNet in nets:
		var taken: Dictionary = {}
		for held: int in net.leases.values():
			taken[held] = true
		for address: int in range(net.dhcp_first, net.dhcp_last + 1):
			if not taken.has(address):
				net.leases[asker] = address
				if net.lease_minutes > 0:
					net.renewed[asker] = sim.now()
				return true
	return false


# A computer that got no address waits before it asks again. The game keeps that to the computer room, and it waits until somebody lets it ask.

## True for one in the room that has asked for nothing. Somebody who works for us does what is needed there without being told, and at home nobody sees it.
static func waits(sim: NetworkSim, device: NetworkSim.SimDevice) -> bool:
	if device.site != SITE or not sim.firm.school.gave_up.has(device.id):
		return false
	if (device.ports[device.port_order[0]] as NetworkSim.SimPort).cable_id < 0:
		# Plugged in again it asks at once.
		sim.firm.school.gave_up.erase(device.id)
		return false
	return sim.who == NetworkSim.PLAYER and sim.people.values().has(SITE)


static func gives_up(sim: NetworkSim, device: NetworkSim.SimDevice) -> void:
	if device.site == SITE and sim._awake == "" and sim.who == NetworkSim.PLAYER and room(sim).has(device.id) and not sim.firm.school.gave_up.has(device.id):
		sim.firm.school.gave_up.append(device.id)


## Those that would get an address if they asked now.
static func can_ask_again(sim: NetworkSim) -> Array:
	return sim.firm.school.gave_up.duplicate().filter(func(id: String) -> bool:
		var device: NetworkSim.SimDevice = sim.dev(id)
		if not device.auto or not waits(sim, device):
			return false
		var found: Dictionary = sim._giver_near(device, device.port_order[0])
		return not found.is_empty() and sim._has_address_for(found["net"] as RouterNet, id))


## The player has let one of them ask again. When that helped, whoever sits at the others has seen how it is done.
static func ask_again(sim: NetworkSim, device_id: String) -> Dictionary:
	var had_given_up: bool = sim.firm.school.gave_up.has(device_id)
	sim.renew_address(device_id)
	var ip: int = (sim.dev(device_id).ports[sim.dev(device_id).port_order[0]] as NetworkSim.SimPort).ip
	var out: Dictionary = {"ip": Ip.to_text(ip) if ip >= 0 else "", "followed": []}
	if not had_given_up or ip < 0:
		return out
	var others: Array = sim.firm.school.gave_up.duplicate()
	sim.firm.school.gave_up.clear()
	sim._settle()
	out["followed"] = others.filter(func(id: String) -> bool: return not sim.firm.school.gave_up.has(id))
	return out


static func _set_time(sim: NetworkSim, day: int, at: int) -> void:
	sim.firm.day = day
	sim.firm.clock = at


## The morning of a school day until the first lesson has begun. Returns who has got no address.
static func _morning(sim: NetworkSim, day: int, near: Dictionary, with_room: bool = true) -> Array[String]:
	var out: Array[String] = []
	var today: Array = visitors().filter(func(one: Dictionary) -> bool: return (one["days"] as Array).any(func(weekday: Variant) -> bool: return int(weekday) == GameDate.weekday_of(day)))
	var here: Dictionary = {}
	for id: String in near:
		if not is_visitor(id) and not room(sim).has(id):
			here[id] = near[id]
	# What has run out in the night is free before anybody comes.
	sim._here = here
	_set_time(sim, day, _at("arrive"))
	Leases.tend(sim, SITE)
	for id: String in here:
		if not (near[id] as Array).is_empty():
			_ask(sim, id, near[id])
	for one: Dictionary in today:
		here[str(one["id"])] = near[one["id"]]
		if not _ask(sim, str(one["id"]), near[one["id"]]):
			out.append(str(one["id"]))
	if with_room:
		_set_time(sim, day, _at("start"))
		for id: String in file()["starts"]:
			here[id] = near[id]
			if sim.dev(id).auto and not _ask(sim, id, near[id]):
				out.append(id)
	return out


## The lessons are over. Everybody who was there has kept what they had until now.
static func _evening(sim: NetworkSim, day: int) -> void:
	_set_time(sim, day, _at("end"))
	Leases.tend(sim, SITE)
	for device_id: String in sim._device_order:
		if sim.dev(device_id).site == SITE:
			for net: RouterNet in sim.dev(device_id).nets:
				if net.lease_minutes == 0:
					for asker: String in net.leases.keys():
						if is_visitor(asker):
							net.give_back(asker)
	sim._here = {}


## The box's list as it is on a day when nobody of ours has touched it. The computer room had a new floor laid, and
## for two weeks only the others were there. Those three days since then are enough: what is lent stays lent.
## Public holidays are left out of it: a loose Thursday must not make it look as if the fault had mended itself.
static func _as_found(sim: NetworkSim, today: int) -> void:
	var before: Dictionary = file()["before"]
	var clock: int = sim.firm.clock
	var days: Array[int] = []
	var at: int = today
	while days.size() < int(before["without_room"]) + int(before["with_room"]):
		if GameDate.weekday_of(at) < GameDate.WORKING_DAYS_A_WEEK:
			days.push_front(at)
		at -= 1
	var near: Dictionary = _who_hears_awake(sim)
	for device_id: String in sim._device_order:
		if sim.dev(device_id).site == SITE:
			for net: RouterNet in sim.dev(device_id).nets:
				net.leases = {}
				net.renewed = {}
	for index: int in days.size():
		_morning(sim, days[index], near, index >= int(before["without_room"]))
		if days[index] < today or clock >= _at("end"):
			_evening(sim, days[index])
	sim._here = {}
	_set_time(sim, today, clock)


static func _who_hears_awake(sim: NetworkSim) -> Dictionary:
	var kept_ways: bool = Wires.remember(sim, true)
	sim._awake = SITE
	var near: Dictionary = _who_hears(sim)
	sim._awake = ""
	Wires.remember(sim, kept_ways)
	return near


## The day that has just been. Asked before anybody of ours is there.
static func new_day(sim: NetworkSim) -> void:
	if not Sites.is_known(sim, SITE):
		return
	sim._school_found = {}
	var school: SchoolJob = sim.firm.school
	if not school.touched or not is_school_day(sim.firm.day):
		return
	var clock: int = sim.firm.clock
	var near: Dictionary = _who_hears_awake(sim)
	school.without = _morning(sim, sim.firm.day, near)
	for clash: Dictionary in _clashes(sim, near):
		school.without.append(str(clash["device"]))
	_evening(sim, sim.firm.day)
	_set_time(sim, sim.firm.day, clock)


## Somebody of ours comes in, and the computers are on.
static func arrive(sim: NetworkSim) -> void:
	if not sim.firm.school.touched:
		_as_found(sim, sim.firm.day)
	sim.firm.school.gave_up.clear()  # they have just been switched on
	sim._school_found = {}
	sim._settle()


## What was done there may have changed what works.
static func after(sim: NetworkSim, type: String) -> void:
	if sim.place != SITE:
		return
	sim._school_found = {}
	if SchoolWork.CHANGES.has(type):
		sim.firm.school.touched = true


# ---------------------------------------------------------------------------
# Whether it works

## {"room": [{"id", "ok", "code", "text"}]: each of the sixteen now, "now" and "morning": how many of them are on the
##  internet, "morning_day", "mended": all of them both times,
##  "stopped": {"id", "code", "text", "device": where the fault is, "page": its page or ""}: the first that is not, or {},
##  "later": {"day", "who": [names], "ids"}: the first school day in the next two weeks when somebody at the school is without, or {}}.
static func judge(sim: NetworkSim) -> Dictionary:
	var kept: Dictionary = _keep(sim)
	if not sim.firm.school.touched and not sim.people.values().has(SITE):
		_as_found(sim, sim.firm.day)
	sim._awake = SITE
	var kept_ways: bool = Wires.remember(sim, true)
	for id: String in room(sim):
		if sim.dev(id).auto:
			sim._settle_auto(sim.dev(id))
	var out: Dictionary = {"room": _try_all(sim), "now": 0, "morning": 0, "mended": false, "stopped": {}, "later": {}, "can_ask": can_ask_again(sim)}
	out["now"] = _count(out["room"])
	var waiting: Array = sim.firm.school.gave_up
	sim.firm.school.gave_up = []  # tomorrow all of them are switched on again
	var day: int = next_school_day(sim.firm.day)
	out["morning_day"] = day
	var near: Dictionary = _who_hears(sim)
	var without: Array[String] = _morning(sim, day, near)
	_routers_ask(sim)
	for id: String in room(sim):
		if sim.dev(id).auto:
			sim._settle_auto(sim.dev(id))
	var next: Array = _try_all(sim)
	for clash: Dictionary in _clashes(sim, near):
		for one: Dictionary in next:
			if str(one["id"]) == str(clash["device"]) and bool(one["ok"]):
				one.merge(clash["result"] as Dictionary, true)
	out["morning"] = _count(next)
	out["mended"] = int(out["now"]) == room(sim).size() and int(out["morning"]) == room(sim).size()
	for one: Dictionary in (out["room"] as Array) + next:
		if not bool(one["ok"]) and (out["stopped"] as Dictionary).is_empty():
			out["stopped"] = {"id": one["id"], "code": one["code"], "text": one["text"], "device": one["device"], "page": one["page"]}
	for one: Dictionary in out["room"]:
		one.erase("device")
		one.erase("page")
	for turn: int in int(file()["ahead"]):
		if turn > 0:
			day = next_school_day(day)
			without = _morning(sim, day, near)
		for clash: Dictionary in _clashes(sim, near):
			without.append(str(clash["device"]))
		_evening(sim, day)
		if not without.is_empty():
			out["later"] = {"day": day, "who": without.map(func(id: String) -> String: return sim.device_name(id)), "ids": without}
			break
	Wires.remember(sim, kept_ways)
	_put_back(sim, kept)
	sim.firm.school.gave_up = waiting
	return out


static func _count(tried: Array) -> int:
	return tried.filter(func(one: Dictionary) -> bool: return bool(one["ok"])).size()


static func _try_all(sim: NetworkSim) -> Array:
	var can_ask: Array = can_ask_again(sim)
	return room(sim).map(func(id: String) -> Dictionary:
		var result: Dictionary = sim.connect_port(id, Ip.parse(HOST), WEB)
		var out: Dictionary = {"id": id, "ok": str(result["code"]) == "OK", "code": result["code"], "text": result["plain"], "device": str(result["fail_device"]), "page": ""}
		if str(result["code"]) == "NO_LEASE":
			if can_ask.has(id):
				out["device"] = id
				return out
			# It asked as it should. What is wrong is in the box that had nothing to give.
			var found: Dictionary = sim._giver_near(sim.dev(id), sim.dev(id).port_order[0])
			if not found.is_empty():
				out["device"] = (found["router"] as NetworkSim.SimDevice).id
				out["page"] = "inside"
		return out)


## A router that asks for its internet side's address, when the one it had may have run out.
static func _routers_ask(sim: NetworkSim) -> void:
	for device_id: String in sim._device_order:
		var router: NetworkSim.SimDevice = sim.dev(device_id)
		if router.site == SITE and router.kind == "nat_router" and router.present and router.wan_mode == "auto" and IspLines.line_at(sim, device_id + "/" + NetworkSim.WAN).is_empty():
			sim._settle_behind(router)


## Addresses that somebody at the school has typed in and that a router there may lend as well, whether it has done so or not: [{"who", "ip"}].
static func taken(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if sim.place != SITE:
		return out
	var office: NetworkSim.SimDevice = sim.dev(str((sim.site_info(SITE)["always_on"] as Array)[0]))
	for id: String in [COPIER] + room(sim):
		var device: NetworkSim.SimDevice = sim.dev(id)
		var ip: int = (device.ports[device.port_order[0]] as NetworkSim.SimPort).ip
		if device.auto or ip < 0 or not _is_beside(sim, device, office):
			continue
		var found: Dictionary = sim._giver_near(device, device.port_order[0])
		if not found.is_empty() and ip >= (found["net"] as RouterNet).dhcp_first and ip <= (found["net"] as RouterNet).dhcp_last:
			out.append({"who": _called(sim, id), "ip": Ip.to_text(ip)})
	return out


static func _called(sim: NetworkSim, id: String) -> String:
	return str((file().get("called", {}) as Dictionary).get(id, sim.device_name(id)))


## The first computer in the room that has the same address as another one there or as the old copier: {"ip", "one", "other", "typed": the computer
## where one of the two was typed in, or "" when the box has to lend others}. {} when there is none.
static func double(sim: NetworkSim) -> Dictionary:
	if sim.place != SITE:
		return {}
	var has: Dictionary = {}  # address -> who had it first
	for id: String in [COPIER] + room(sim):
		var device: NetworkSim.SimDevice = sim.dev(id)
		var ip: int = (device.ports[device.port_order[0]] as NetworkSim.SimPort).ip
		if ip < 0:
			continue
		if not has.has(ip):
			has[ip] = id
			continue
		var first: String = has[ip]
		if not _is_beside(sim, device, sim.dev(first)):
			continue
		var typed: Array = [id, first].filter(func(one: String) -> bool: return one != COPIER and not sim.dev(one).auto)
		return {"ip": Ip.to_text(ip), "one": _called(sim, id), "other": _called(sim, first), "typed": "" if typed.is_empty() else str(typed[0])}
	return {}


## Typed addresses that a router has lent to somebody who is there now: [{"device", "result"}]. The old copier has one too. The two computers cannot
## both be trusted to get their answers.
static func _clashes(sim: NetworkSim, near: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var office: NetworkSim.SimDevice = sim.dev(str((sim.site_info(SITE)["always_on"] as Array)[0]))
	for id: String in room(sim) + [COPIER]:
		var device: NetworkSim.SimDevice = sim.dev(id)
		if device.auto or not _is_beside(sim, device, office):
			continue
		var ip: int = (device.ports[device.port_order[0]] as NetworkSim.SimPort).ip
		for asker: String in sim._here:
			for net: RouterNet in near[asker]:
				if (is_visitor(asker) or id == COPIER) and int(net.leases.get(asker, -1)) == ip and ip >= 0:
					var router: String = _router_of(sim, net)
					var text: String = DeviceNames.fill(str(file()["clash"]), {"device": device.name, "ip": Ip.to_text(ip), "router": sim.device_name(router), "other": visitor_name(asker)})
					out.append({"device": id, "result": {"ok": false, "code": "DUPLICATE_IP", "text": text, "device": router, "page": "inside"}})
	return out


static func _is_beside(sim: NetworkSim, device: NetworkSim.SimDevice, other: NetworkSim.SimDevice) -> bool:
	return Wires.segment(sim, device, device.port_order[0]).any(func(entry: Dictionary) -> bool: return str(entry["device"]) == other.id)


static func _router_of(sim: NetworkSim, net: RouterNet) -> String:
	for device_id: String in sim._device_order:
		if sim.dev(device_id).nets.has(net):
			return device_id
	return ""


# Everything that is tried is put back as it was.

static func _keep(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {"day": sim.firm.day, "clock": sim.firm.clock, "nets": [], "devices": []}
	for device_id: String in sim._device_order:
		var device: NetworkSim.SimDevice = sim.dev(device_id)
		if device.site != SITE:
			continue
		for net: RouterNet in device.nets:
			(out["nets"] as Array).append([net, net.leases.duplicate(), net.renewed.duplicate()])
		var port: NetworkSim.SimPort = device.ports[NetworkSim.WAN if device.kind == "nat_router" else device.port_order[0]]
		(out["devices"] as Array).append([device, port, port.ip, port.mask, device.gateway, device.dns, device.wan_gateway, device.wan_leased, device.wan_from])
	return out


static func _put_back(sim: NetworkSim, kept: Dictionary) -> void:
	sim._awake = ""
	sim._here = {}
	_set_time(sim, int(kept["day"]), int(kept["clock"]))
	for one: Array in kept["nets"]:
		(one[0] as RouterNet).leases = one[1]
		(one[0] as RouterNet).renewed = one[2]
	for one: Array in kept["devices"]:
		var device: NetworkSim.SimDevice = one[0]
		(one[1] as NetworkSim.SimPort).ip = one[2]
		(one[1] as NetworkSim.SimPort).mask = one[3]
		device.gateway = one[4]
		device.dns = one[5]
		device.wan_gateway = one[6]
		device.wan_leased = one[7]
		device.wan_from = one[8]


# ---------------------------------------------------------------------------
# The list, as a page to read

## What the page of lent addresses shows, the ones that are longest since heard of first: [{"id", "name", "ip", "silent" and
## "left" in minutes, "here": it is on now, "agneta": what she says about it, or ""}]. The minutes are -1 without a time.
static func list(sim: NetworkSim, router_id: String, net_id: int = RouterNet.FIRST) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var router: NetworkSim.SimDevice = sim.dev(router_id)
	var net: RouterNet = sim.net_of(router, net_id)
	for holder: String in net.leases:
		var says: String = agneta_on(holder)
		var timed: bool = net.lease_minutes > 0
		out.append({"id": holder, "name": sim.device_name(holder), "ip": Ip.to_text(int(net.leases[holder])), "silent": sim.now() - int(net.renewed[holder]) if timed else -1,
				"left": net.left(holder, sim.now()) if timed else -1, "here": Leases.hears(sim, router, net, holder), "agneta": says})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["silent"]) > int(b["silent"]) if int(a["silent"]) != int(b["silent"]) else Ip.parse(str(a["ip"])) < Ip.parse(str(b["ip"])))
	return out
