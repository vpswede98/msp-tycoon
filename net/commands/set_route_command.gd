class_name SetRouteCommand
extends NetCommand
## Tell a router the way to a network it is not on itself: what is for `to` with `mask` goes to the router at `via`. `distance` is what the way
## counts as, and among several to the same network the one that counts as the least is used. With `id` 0 it is a new route, otherwise the one
## with that number is written over. The reply holds "route_id".

var device_id: String = ""
var id: int = 0
var to: String = ""
var mask: String = ""
var via: String = ""
var distance: int = Routes.LEAST


func _init(device_id_value: String = "", id_value: int = 0, to_value: String = "", mask_value: String = "", via_value: String = "", distance_value: int = Routes.LEAST) -> void:
	device_id = device_id_value.strip_edges()
	id = id_value
	to = to_value.strip_edges()
	mask = mask_value.strip_edges()
	via = via_value.strip_edges()
	distance = distance_value


func type_name() -> String:
	return "set_route"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "id": id, "to": to, "mask": mask, "via": via, "distance": distance}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	id = NetworkSim._whole(data.get("id", 0))
	to = str(data.get("to", "")).strip_edges()
	mask = str(data.get("mask", "")).strip_edges()
	via = str(data.get("via", "")).strip_edges()
	distance = NetworkSim._whole(data.get("distance", Routes.LEAST))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	return Checks.check_route(sim, device_id, id, to, mask, via, distance)


func apply(sim: NetworkSim) -> Dictionary:
	return {"route_id": Routes.put(sim, device_id, id, to, mask, via, distance)}
