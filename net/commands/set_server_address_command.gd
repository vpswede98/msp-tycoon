class_name SetServerAddressCommand
extends NetCommand
## Type the server's own address, mask and gateway in on its pull-out screen. The gateway
## may be empty. All three empty clears them. The second server has two network ports, and its page is on the one it is
## given an address on.

var ip: String = ""
var mask: String = ""
var gateway: String = ""
var device_id: String = NetworkSim.SERVER
var port: String = Hosting.PORT


func _init(ip_value: String = "", mask_value: String = "", gateway_value: String = "", device_value: String = NetworkSim.SERVER,
		port_value: String = Hosting.PORT) -> void:
	ip = ip_value.strip_edges()
	mask = mask_value.strip_edges()
	gateway = gateway_value.strip_edges()
	device_id = device_value.strip_edges()
	port = port_value.strip_edges()


func type_name() -> String:
	return "set_server_address"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "ip": ip, "mask": mask, "gateway": gateway}
	if device_id != NetworkSim.SERVER:
		out["device_id"] = device_id
	if port != Hosting.PORT:
		out["port"] = port
	return out


func read(data: Dictionary) -> void:
	ip = str(data.get("ip", "")).strip_edges()
	mask = str(data.get("mask", "")).strip_edges()
	gateway = str(data.get("gateway", "")).strip_edges()
	device_id = str(data.get("device_id", NetworkSim.SERVER)).strip_edges()
	port = str(data.get("port", Hosting.PORT)).strip_edges()


func _clears() -> bool:
	return ip.is_empty() and mask.is_empty() and gateway.is_empty()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.is_server(device_id) or not sim.is_present(device_id):
		return refuse("SERVER_NOT_HERE", sim.error_text(Checks.not_here_key(device_id)))
	if not sim.hosting.is_powered(device_id):
		return refuse("SERVER_OFF", sim.error_text("SERVER_OFF"))
	if not sim.nics_of(device_id).has(port):
		return refuse("BAD_VALUE", sim.error_text("NO_SUCH_SERVER_PORT"), "port")
	if _clears():
		return accept()
	var address: Dictionary = sim.check_host(ip, mask, gateway)
	if not bool(address["ok"]):
		return address
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if sim.nics_of(device_id).size() > 1:
		sim.set_page_port(port, device_id)
	if _clears():
		sim.set_pc_address(device_id, -1, -1, -1)
	else:
		sim.set_pc_address(device_id, Ip.parse(ip), Ip.parse(mask), Ip.parse(gateway))
	return {}
