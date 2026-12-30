class_name SetExtraAddressCommand
extends NetCommand
## Type the second address in on the router's internet side, or take it away with "".

var device_id: String = ""
var ip: String = ""


func _init(device: String = "", ip_value: String = "") -> void:
	device_id = device.strip_edges()
	ip = ip_value.strip_edges()


func type_name() -> String:
	return "set_extra_address"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "ip": ip}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	ip = str(data.get("ip", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	if ip.is_empty():
		return accept()
	var extra: Dictionary = sim.firm.extra_at(sim.site_of(device_id))
	match str(extra["state"]):
		"none":
			return refuse("NOT_ORDERED", sim.error_text("EXTRA_NOT_ORDERED"), "ip")
		"ordered":
			return refuse("NOT_ACTIVE", sim.error_text("EXTRA_NOT_ACTIVE", {"date": GameDate.of(int(extra["day"]))["text"]}), "ip")
	var checked: Dictionary = sim.check_interface(ip, str(sim.firm.isp_value("mask")))
	if not bool(checked["ok"]):
		return checked
	var address: int = int(checked["ip"])
	if address == sim.port_address(device_id + "/" + NetworkSim.WAN):
		return refuse("SAME_ADDRESS", sim.error_text("EXTRA_SAME", {"value": Ip.to_text(address)}), "ip")
	if Ip.is_private(address) or address == Ip.parse(str(sim.firm.isp_value("gateway"))):
		return refuse("BAD_ADDRESS", sim.error_text("EXTRA_NOT_FROM_ISP", {"value": Ip.to_text(address)}), "ip")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_extra_address(device_id, Ip.parse(ip))
	return {}
