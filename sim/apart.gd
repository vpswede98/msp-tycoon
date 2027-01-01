class_name Apart
extends RefCounted
## Whether the customers' machines are kept away from the firm's own PCs, worked out from
## what really gets through and from nothing else. How it was done does not matter: a VLAN for
## all of them, one each, other addresses, or a switch of their own.
##
## It changes nothing.

## What is said before anybody has brought it up.
static func blank() -> Dictionary:
	return {"apart": false, "reaches": [], "beside": [], "cut_off": [], "idle": "", "idle_pc": "", "page": true}


## {"apart": bool,
##  "reaches": [{"customer", "machine", "machine_name", "machine_ip", "pc", "pc_name", "pc_ip",
##       "way": "switch" or "router", "from_net", "to_net"}]: who gets at which PC. "way" is
##       "router" when a router let it through, with its names for the two networks,
##  "beside": [the same, without "way"]: does not get there, but only because of addresses and
##       masks. The two are on the same wire, and no router stands between them,
##  "cut_off": [{"customer", "code", "text"}]: had got in before and does not now,
##  "idle": "" or why nothing is proved: "no_machine", or "office" when one of the firm's own PCs
##       is not on the network. A PC that is pulled out is only safe until it is put back,
##  "idle_pc": the name of that PC, or "",
##  "page": bool, whether PC-1 can open the server's page}
static func judge(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = blank()
	var pcs: Array[NetworkSim.SimDevice] = sim.office_pcs()
	var machines: int = 0
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		if machine.customer.is_empty():
			continue
		machines += 1
		var near: Dictionary = {}
		for entry: Dictionary in Wires.segment(sim, machine, Hosting.PORT):
			near[str(entry["device"])] = true
		for pc: NetworkSim.SimDevice in pcs:
			var address: int = sim.port_address(pc.id + "/" + pc.port_order[0])
			var line: Dictionary = {
				"customer": machine.customer, "machine": machine.id, "machine_name": machine.name,
				"machine_ip": Ip.to_text(sim.port_address(machine.id + "/" + Hosting.PORT)),
				"pc": pc.id, "pc_name": pc.name, "pc_ip": Ip.to_text(address),
			}
			var way: Dictionary = sim.gets_to(machine.id, address, pc.id)
			if way.is_empty():
				if near.has(pc.id):
					(out["beside"] as Array).append(line)
				continue
			line.merge(way)
			(out["reaches"] as Array).append(line)
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		# Nobody gets at a machine whose network stands still. That is no way to keep it apart.
		var ring: Dictionary = Rings.at(sim, machine, Hosting.PORT) if not machine.customer.is_empty() else {}
		# Whoever has been there before is asked for by name further down.
		if not ring.is_empty() and not (sim.firm.customers.has(machine.customer) and sim.firm.customers.has_come_to("reached", machine.customer)):
			(out["cut_off"] as Array).append({"customer": machine.customer, "code": Rings.CODE, "text": Rings.text(sim, ring, "plain")})
	for customer: String in sim.firm.customers.ids():
		if sim.firm.customers.has_come_to("reached", customer):
			var stopped: Dictionary = sim.stopped_at_door(customer)
			if not stopped.is_empty():
				(out["cut_off"] as Array).append({"customer": customer, "code": stopped["code"], "text": stopped["plain"]})
	out["page"] = sim.opens_server_page()
	if machines == 0:
		out["idle"] = "no_machine"
	for pc: NetworkSim.SimDevice in pcs:
		if machines > 0 and str(out["idle_pc"]).is_empty() and not _is_on_the_network(sim, pc):
			out["idle"] = "office"
			out["idle_pc"] = pc.name
	out["apart"] = (out["reaches"] as Array).is_empty() and (out["cut_off"] as Array).is_empty() and str(out["idle"]).is_empty()
	return out


## PC-1 has to get out on the internet. Any other needs an address, and somebody it can hear.
static func _is_on_the_network(sim: NetworkSim, pc: NetworkSim.SimDevice) -> bool:
	if pc.id == NetworkSim.SENDER:
		return sim.is_online(pc.id)
	return sim.port_address(pc.id + "/" + pc.port_order[0]) >= 0 and not Wires.segment(sim, pc, pc.port_order[0]).is_empty()
