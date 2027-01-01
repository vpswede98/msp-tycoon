class_name Leases
extends RefCounted
## Addresses that are lent for a time. Whoever is there renews its lease when half the time has gone,
## and keeps its address. Whoever is not keeps it as well, until the time is up. Then somebody else can have it.
##
## A network without a time is left alone: see RouterNet.lease_minutes.


## Renew and end what is due by now. Returns true when a lease has ended. Asked after every command and
## at every change, so nobody can have come or gone since the last time. With a `site` only there.
static func tend(sim: NetworkSim, site: String = "") -> bool:
	var ended: bool = false
	for device_id: String in sim._device_order:
		var router: NetworkSim.SimDevice = sim.dev(device_id)
		for net: RouterNet in router.nets:
			if net.lease_minutes == 0 or (site != "" and router.site != site):
				continue
			for asker: String in net.leases.keys():
				var since: int = sim.now() - int(net.renewed[asker])
				var half: int = maxi(1, net.lease_minutes / 2)
				if since >= half and hears(sim, router, net, asker):
					net.renewed[asker] = int(net.renewed[asker]) + since / half * half
				elif since >= net.lease_minutes:
					net.give_back(asker)
					ended = true
	return ended


## Change how long a network lends its addresses for. Without a time whoever is not there gives its own back.
static func set_time(sim: NetworkSim, router: NetworkSim.SimDevice, net: RouterNet, minutes: int) -> void:
	if minutes == net.lease_minutes:
		return
	for asker: String in net.leases.keys() if minutes == 0 else []:
		if not hears(sim, router, net, asker, true):
			net.give_back(asker)
	net.lend_for(minutes, sim.now())


static func renew(sim: NetworkSim, net: RouterNet, asker: String) -> void:
	if net.lease_minutes > 0:
		net.renewed[asker] = sim.now()


## True when this one uses the address it was lent here, and can ask to go on doing so. Nobody can while something goes round and round there, but with
## `is_there` that does not count.
static func hears(sim: NetworkSim, router: NetworkSim.SimDevice, net: RouterNet, asker: String, is_there: bool = false) -> bool:
	if not sim._here.is_empty() and router.site == SchoolDay.SITE:
		return net.dhcp_on and router.present and (sim._here.get(asker, []) as Array).has(net)
	var device: NetworkSim.SimDevice = sim.dev(asker)
	if device == null or sim.sleeps(device):
		return false
	if not net.dhcp_on or not router.present or not device.present or not sim.has_power(router.id):
		return false
	var port_name: String = device.port_order[0]
	if device.kind == "nat_router":
		if device.wan_mode != "auto":
			return false
		port_name = NetworkSim.WAN
	elif not device.auto:
		return false
	if not is_there and not Rings.at(sim, device, port_name).is_empty():
		return false
	return (device.ports[port_name] as NetworkSim.SimPort).ip == int(net.leases[asker]) \
			and Wires.segment(sim, device, port_name).any(func(entry: Dictionary) -> bool:
				return str(entry["device"]) == router.id and int(entry["net"]) == net.id and Wires.hears_back(sim, device, port_name, null, entry) \
						and CableLength.first_fault(sim, entry, CableLength.View.BEST).is_empty())


## Who holds the addresses of a full pool, as words: {"count", "silent": how many of them are not there}, or
## {} when it is not full.
static func full(sim: NetworkSim, router: NetworkSim.SimDevice, net: RouterNet) -> Dictionary:
	var held: Array = net.leases.keys().filter(func(id: String) -> bool: return int(net.leases[id]) >= net.dhcp_first and int(net.leases[id]) <= net.dhcp_last)
	if held.size() < net.dhcp_last - net.dhcp_first + 1:
		return {}
	return {"count": held.size(), "silent": held.filter(func(id: String) -> bool: return not hears(sim, router, net, id)).size()}


## What is wrong with a time somebody wants to set, or {}. 0 is no time.
static func check_time(sim: NetworkSim, minutes: int) -> Dictionary:
	var least: int = int(sim._net_values()["lease_min"])
	var most: int = int(sim._net_values()["lease_max"])
	if minutes == 0 or (minutes >= least and minutes <= most):
		return {}
	return {"ok": false, "code": "BAD_LEASE_TIME", "text": sim.error_text("BAD_LEASE_TIME", {"least": least, "days": most / GameDate.DAY_MINUTES}), "field": "minutes"}
