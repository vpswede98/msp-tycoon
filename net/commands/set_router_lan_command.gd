class_name SetRouterLanCommand
extends NetCommand
## Set the inside address and mask of the new router. Its LAN ports are one switch and
## share this address. It may not be on the same network as the internet side.

var device_id: String = ""
var ip: String = ""
var mask: String = ""


func _init(device: String = "", ip_text: String = "", mask_text: String = "") -> void:
	device_id = device
	ip = ip_text.strip_edges()
	mask = mask_text.strip_edges()


func type_name() -> String:
	return "set_router_lan"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "ip": ip, "mask": mask}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", ""))
	ip = str(data.get("ip", "")).strip_edges()
	mask = str(data.get("mask", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	var checked: Dictionary = sim.check_interface(ip, mask)
	if not bool(checked["ok"]):
		return checked
	var clash: Dictionary = sim.check_overlap(device_id, RouterNet.FIRST, int(checked["ip"]), int(checked["mask"]))
	if not bool(clash["ok"]):
		return clash
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return {"dhcp_stopped": true} if sim.set_router_lan(device_id, Ip.parse(ip), Ip.parse(mask)) else {}
