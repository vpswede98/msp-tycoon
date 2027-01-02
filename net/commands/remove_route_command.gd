class_name RemoveRouteCommand
extends NetCommand
## Take back what SetRouteCommand has told a router.

var device_id: String = ""
var id: int = 0


func _init(device_id_value: String = "", id_value: int = 0) -> void:
	device_id = device_id_value.strip_edges()
	id = id_value


func type_name() -> String:
	return "remove_route"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "id": id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	id = NetworkSim._whole(data.get("id", 0))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	if sim.routes_for(device.model) == 0:
		return refuse("NO_ROUTES", sim.error_text("NO_ROUTES", {"device": device.name}))
	if Routes.with_id(device, id).is_empty():
		return refuse("UNKNOWN_ROUTE", sim.error_text("UNKNOWN_ROUTE"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	Routes.remove(sim, device_id, id)
	return {}
