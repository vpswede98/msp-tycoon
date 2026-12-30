class_name SetCardMachineCommand
extends NetCommand
## The menu of the card machine in the place where the player is: `auto` lets it ask the network for its
## address, and otherwise the address, mask and gateway are typed in.

var auto: bool = true
var ip: String = ""
var mask: String = ""
var gateway: String = ""


func _init(auto_value: bool = true, ip_value: String = "", mask_value: String = "", gateway_value: String = "") -> void:
	auto = auto_value
	ip = ip_value.strip_edges()
	mask = mask_value.strip_edges()
	gateway = gateway_value.strip_edges()


func type_name() -> String:
	return "set_card_machine"


func to_dict() -> Dictionary:
	return {"type": type_name(), "auto": auto, "ip": ip, "mask": mask, "gateway": gateway}


func read(data: Dictionary) -> void:
	auto = bool(data.get("auto", true))
	ip = str(data.get("ip", "")).strip_edges()
	mask = str(data.get("mask", "")).strip_edges()
	gateway = str(data.get("gateway", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if _machine(sim).is_empty():
		return refuse("NO_CARD_MACHINE", sim.error_text("NO_CARD_MACHINE"))
	if auto:
		return accept()
	var checked: Dictionary = sim.check_interface(ip, mask)
	if not bool(checked["ok"]):
		return checked
	return sim.check_gateway(int(checked["ip"]), int(checked["mask"]), gateway, "_CARD")


func _machine(sim: NetworkSim) -> String:
	for device_id: String in sim._device_order:
		if sim.device_kind(device_id) == "card" and sim.is_present(device_id) and sim.site_of(device_id) == sim.place:
			return device_id
	return ""


func apply(sim: NetworkSim) -> Dictionary:
	if auto:
		sim.set_pc_auto(_machine(sim))
	else:
		sim.set_pc_address(_machine(sim), Ip.parse(ip), Ip.parse(mask), Ip.parse(gateway))
	return {}
