class_name FreeLeaseCommand
extends NetCommand
## Take back an address a router has lent, although its time is not up. Whoever had it asks for another one
## the next time it is switched on. `holder` is the id in the router's list of lent addresses.

var device_id: String = ""
var net: int = RouterNet.FIRST
var holder: String = ""


func _init(device_id_value: String = "", holder_value: String = "", net_value: int = RouterNet.FIRST) -> void:
	device_id = device_id_value.strip_edges()
	holder = holder_value.strip_edges()
	net = net_value


func type_name() -> String:
	return "free_lease"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "net": net, "holder": holder}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	net = int(data.get("net", RouterNet.FIRST))
	holder = str(data.get("holder", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	if not sim.has_net(device_id, net):
		return refuse("UNKNOWN_NET", sim.error_text("UNKNOWN_NET"))
	var lent: RouterNet = sim.net_of(sim.dev(device_id), net)
	if not lent.leases.has(holder):
		return refuse("NOT_LENT", sim.error_text("NOT_LENT"), "holder")
	if Leases.hears(sim, sim.dev(device_id), lent, holder):
		return refuse("LEASE_IN_USE", sim.error_text("LEASE_IN_USE", {"device": sim.device_name(holder), "ip": Ip.to_text(int(lent.leases[holder]))}), "holder")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.free_lease(device_id, net, holder)
	return {"text": sim.error_text("LEASE_FREED", {"device": sim.device_name(holder)})}
