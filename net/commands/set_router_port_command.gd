class_name SetRouterPortCommand
extends NetCommand
## Set the address and mask on one of the router's ports ("eth0" or "eth1").
## Both empty clears the port. Two ports may not be on the same network.

const ROUTER := "router"

var port_name: String = ""
var ip: String = ""
var mask: String = ""


func _init(port: String = "", ip_text: String = "", mask_text: String = "") -> void:
	port_name = port
	ip = ip_text.strip_edges()
	mask = mask_text.strip_edges()


func type_name() -> String:
	return "set_router_port"


func to_dict() -> Dictionary:
	return {"type": type_name(), "port_name": port_name, "ip": ip, "mask": mask}


func read(data: Dictionary) -> void:
	port_name = str(data.get("port_name", ""))
	ip = str(data.get("ip", "")).strip_edges()
	mask = str(data.get("mask", "")).strip_edges()


func _port_id() -> String:
	return ROUTER + "/" + port_name


func validate(sim: NetworkSim) -> Dictionary:
	if sim.is_stored(ROUTER):
		return refuse("UNKNOWN_PORT", sim.error_text("ROUTER_STORED"))
	if not sim.has_port(_port_id()):
		return refuse("UNKNOWN_PORT", sim.error_text("NOT_A_ROUTER_PORT", {"port": port_name}))
	if ip.is_empty() and mask.is_empty():
		return accept()
	var checked: Dictionary = sim.check_interface(ip, mask)
	if not bool(checked["ok"]):
		return checked
	var address: int = int(checked["ip"])
	var mask_value: int = int(checked["mask"])
	var state: Dictionary = sim.get_state()
	var ports: Dictionary = ((state["devices"] as Dictionary)[ROUTER] as Dictionary)["ports"] as Dictionary
	for other_name: String in ports:
		if other_name == port_name:
			continue
		var other_ip: int = sim.port_address(ROUTER + "/" + other_name)
		var other_mask: int = sim.port_mask(ROUTER + "/" + other_name)
		if other_ip < 0:
			continue
		# Two networks overlap if they match under the shorter of the two masks.
		var shared: int = mask_value & other_mask
		if Ip.same_network(address, other_ip, shared):
			var values: Dictionary = {"other": other_name.to_upper().replace("ETH", "ETH "), "ip": Ip.to_text(other_ip),
					"other_mask": Ip.to_text(other_mask), "mask": Ip.to_text(mask_value)}
			# With the other port's mask they would have been apart, so it is this mask that is wrong.
			if not Ip.same_network(address, other_ip, other_mask):
				return refuse("SAME_NETWORK", sim.error_text("SAME_NETWORK_MASK", values), "mask")
			return refuse("SAME_NETWORK", sim.error_text("SAME_NETWORK", values), "ip")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if ip.is_empty() and mask.is_empty():
		sim.set_router_port(_port_id(), -1, -1)
	else:
		sim.set_router_port(_port_id(), Ip.parse(ip), Ip.parse(mask))
	return {}
