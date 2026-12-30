class_name SetPcAddressCommand
extends NetCommand
## Set a PC's IP address, subnet mask, default gateway and DNS server by hand.
## The gateway and the DNS server may be empty. All of them empty clears the settings.

var device_id: String = ""
var ip: String = ""
var mask: String = ""
var gateway: String = ""
var dns: String = ""


func _init(device: String = "", ip_text: String = "", mask_text: String = "", gateway_text: String = "",
		dns_text: String = "") -> void:
	device_id = device
	ip = ip_text.strip_edges()
	mask = mask_text.strip_edges()
	gateway = gateway_text.strip_edges()
	dns = dns_text.strip_edges()


func type_name() -> String:
	return "set_pc_address"


## What Jocke sets on his own PC takes none of the player's time.
func takes_time() -> bool:
	return device_id != "pc2"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "ip": ip, "mask": mask, "gateway": gateway, "dns": dns}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", ""))
	ip = str(data.get("ip", "")).strip_edges()
	mask = str(data.get("mask", "")).strip_edges()
	gateway = str(data.get("gateway", "")).strip_edges()
	dns = str(data.get("dns", "")).strip_edges()


func _clears() -> bool:
	return ip.is_empty() and mask.is_empty() and gateway.is_empty() and dns.is_empty()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.has_device(device_id) or sim.device_kind(device_id) != "pc":
		return refuse("UNKNOWN_DEVICE", sim.error_text("UNKNOWN_DEVICE", {"device": device_id}))
	if not sim.is_present(device_id):
		return refuse("NOT_HERE", sim.error_text("NOT_IN_THE_ROOM", {"device": sim.device_name(device_id)}))
	if sim.gets_address_itself(device_id) and not sim.may_choose(device_id):
		return refuse("AUTO_ADDRESS", sim.error_text("AUTO_ADDRESS", {"device": sim.device_name(device_id)}))
	if _clears():
		return accept()
	var checked: Dictionary = sim.check_interface(ip, mask)
	if not bool(checked["ok"]):
		return checked
	if not dns.is_empty() and not Ip.is_unicast(Ip.parse(dns)):
		return refuse("BAD_DNS", sim.error_text("BAD_DNS_FORMAT", {"value": dns}), "dns")
	var gateway_check: Dictionary = sim.check_gateway(int(checked["ip"]), int(checked["mask"]), gateway)
	if not bool(gateway_check["ok"]):
		var port: String = device_id + "/eth0"
		if str(gateway_check["code"]) == "GATEWAY_OFF_NETWORK" and int(checked["ip"]) == sim.port_address(port) and int(checked["mask"]) == sim.port_mask(port):
			# Only the gateway was changed, so there is nothing else to go with it.
			return refuse("GATEWAY_OFF_NETWORK", sim.error_text("GATEWAY_OFF_NETWORK_ONLY",
					{"value": gateway, "range": Ip.range_text(int(checked["ip"]), int(checked["mask"]))}), "gateway")
		return gateway_check
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if _clears():
		sim.set_pc_address(device_id, -1, -1, -1)
	else:
		sim.set_pc_address(device_id, Ip.parse(ip), Ip.parse(mask), Ip.parse(gateway), Ip.parse(dns))
	return {}
