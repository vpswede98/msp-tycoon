class_name LabRelayCommand
extends LabCommand
## Where a router sends the questions for an address that it hears on one of its networks. An empty `ip` is nowhere: they stop there.

var device: String = ""
var net: int = RouterNet.FIRST
var ip: String = ""


func _init(device_value: String = "", net_value: int = RouterNet.FIRST, ip_value: String = "") -> void:
	device = device_value
	net = net_value
	ip = ip_value.strip_edges()


func type_name() -> String:
	return "lab_relay"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "net": net, "ip": ip}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	net = int(data["net"])
	ip = str(data["ip"]).strip_edges()


func check(sheet: LabSim) -> Dictionary:
	if not sheet.has_device(device) or sheet.net_of(sheet.dev(device), net) == null:
		return no(sheet, "UNKNOWN_NET")
	if ip == "":
		return accept()
	var its: RouterNet = sheet.net_of(sheet.dev(device), net)
	var to: int = Ip.parse(ip)
	if not Ip.is_unicast(to):
		return no(sheet, "LAB_BAD_RELAY", {"value": ip}, "relay")
	if its.ip < 0:
		return no(sheet, "LAB_RELAY_NO_ADDRESS", {}, "relay")
	if its.dhcp_on:
		return no(sheet, "LAB_RELAY_GIVES", {"net": its.called()}, "relay")
	if sheet.dev(device).nets.any(func(one: RouterNet) -> bool: return one.ip == to):
		return no(sheet, "LAB_RELAY_SELF", {"value": ip}, "relay")
	return accept()


func carry_out(sheet: LabSim) -> Dictionary:
	sheet.net_of(sheet.dev(device), net).relay = Ip.parse(ip)
	sheet._settle()
	return {}
