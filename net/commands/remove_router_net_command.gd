class_name RemoveRouterNetCommand
extends NetCommand
## Take a network off a router. A port it had to itself goes back to the first network. Rules
## that lead to it stay in the list, and lead nowhere.

var device_id: String = ""
var id: int = 0


func _init(device_id_value: String = "", id_value: int = 0) -> void:
	device_id = device_id_value.strip_edges()
	id = id_value


func type_name() -> String:
	return "remove_router_net"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "id": id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	id = int(data.get("id", 0))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	if id == RouterNet.FIRST:
		return refuse("FIRST_NET_STAYS", sim.error_text("FIRST_NET_STAYS"))
	if not sim.has_net(device_id, id):
		return refuse("UNKNOWN_NET", sim.error_text("UNKNOWN_NET"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.remove_net(device_id, id)
	return {}
