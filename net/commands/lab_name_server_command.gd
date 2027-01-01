class_name LabNameServerCommand
extends LabCommand
## The name server a router tells those of that it hands addresses to. "" for none of its own: then it says what its provider says.

var device: String = ""
var ip: String = ""


func _init(device_value: String = "", ip_value: String = "") -> void:
	device = device_value
	ip = ip_value.strip_edges()


func type_name() -> String:
	return "lab_name_server"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "ip": ip}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	ip = str(data["ip"]).strip_edges()


func check(sheet: LabSim) -> Dictionary:
	if sheet.device_kind(device) != "nat_router" or not sheet.has_device(device):
		return no(sheet, "LAB_NOT_A_ROUTER")
	if ip != "" and not Ip.is_unicast(Ip.parse(ip)):
		return no(sheet, "LAB_BAD_DNS", {"value": ip}, "ip")
	return accept()


func carry_out(sheet: LabSim) -> Dictionary:
	sheet.dev(device).dns = Ip.parse(ip)
	sheet._settle()
	return {}
