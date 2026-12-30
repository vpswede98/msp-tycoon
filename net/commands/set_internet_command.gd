class_name SetInternetCommand
extends NetCommand
## Set the internet side of the new router. Mode "fixed": the address, mask and gateway
## are typed in. Mode "auto": the router asks the ISP, and the three fields are not used.

var device_id: String = ""
var mode: String = ""
var ip: String = ""
var mask: String = ""
var gateway: String = ""


func _init(device: String = "", mode_text: String = "", ip_text: String = "", mask_text: String = "",
		gateway_text: String = "") -> void:
	device_id = device
	mode = mode_text
	ip = ip_text.strip_edges()
	mask = mask_text.strip_edges()
	gateway = gateway_text.strip_edges()


func type_name() -> String:
	return "set_internet"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "mode": mode, "ip": ip, "mask": mask, "gateway": gateway}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", ""))
	mode = str(data.get("mode", ""))
	ip = str(data.get("ip", "")).strip_edges()
	mask = str(data.get("mask", "")).strip_edges()
	gateway = str(data.get("gateway", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	if mode == "auto":
		# The address comes later, but which network it will be on is known.
		return _check_inside(sim, sim.network_outside(device_id)[0], sim.network_outside(device_id)[1], "mode")
	if mode != "fixed":
		return refuse("BAD_MODE", sim.error_text("BAD_MODE"), "mode")
	var checked: Dictionary = sim.check_interface(ip, mask)
	if not bool(checked["ok"]):
		# An address from in here is no example for this side.
		if str(checked["code"]) == "BAD_ADDRESS" and Ip.parse(ip) < 0:
			return refuse("BAD_ADDRESS", sim.error_text("INTERNET_ADDRESS_EMPTY" if ip.is_empty() else "INTERNET_ADDRESS_FORMAT", {"value": ip}), "ip")
		return checked
	var address: int = int(checked["ip"])
	var mask_value: int = int(checked["mask"])
	if address == sim.extra_ip(device_id):
		return refuse("SAME_ADDRESS", sim.error_text("INTERNET_SAME_AS_SECOND", {"value": Ip.to_text(address)}), "ip")
	if gateway.is_empty():
		return refuse("BAD_GATEWAY", sim.error_text("INTERNET_GATEWAY_EMPTY"), "gateway")
	var gateway_value: int = Ip.parse(gateway)
	if gateway_value < 0 or not Ip.is_unicast(gateway_value):
		return refuse("BAD_GATEWAY", sim.error_text("INTERNET_GATEWAY_FORMAT", {"value": gateway}), "gateway")
	if gateway_value == address:
		return refuse("BAD_GATEWAY", sim.error_text("INTERNET_GATEWAY_OWN"), "gateway")
	if not Ip.same_network(address, gateway_value, mask_value):
		return refuse("GATEWAY_OFF_NETWORK", sim.error_text("INTERNET_GATEWAY_OFF_NETWORK", {
			"value": gateway, "range": Ip.range_text(address, mask_value),
		}), "gateway")
	return _check_inside(sim, address, mask_value, "ip")


func _check_inside(sim: NetworkSim, address: int, mask_value: int, field: String) -> Dictionary:
	var inside: RouterNet = sim.net_overlapping(device_id, address, mask_value)
	var behind: Dictionary = sim._giver_near(sim.dev(device_id), NetworkSim.WAN)
	if inside != null and not behind.is_empty():
		return refuse("OVERLAPS", sim.error_text("OVERLAPS_BOTH_SIDES", {
			"range": inside.range_text(),
			"device": sim.device_name(device_id), "other": (behind["router"] as NetworkSim.SimDevice).name,
		}), field)
	if inside != null:
		return refuse("OVERLAPS", sim.error_text("OVERLAPS_INSIDE", {
			"range": inside.range_text(),
		}), field)
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if mode == "auto":
		sim.set_internet_auto(device_id)
	else:
		sim.set_internet_fixed(device_id, Ip.parse(ip), Ip.parse(mask), Ip.parse(gateway))
	return {}
