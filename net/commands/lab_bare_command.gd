class_name LabBareCommand
extends LabCommand
## Takes the address off a port of a router whose ports are each a network of its own. The port is as it was when the router was put out.

var device: String = ""
var net: int = RouterNet.FIRST


func _init(device_value: String = "", net_value: int = RouterNet.FIRST) -> void:
	device = device_value
	net = net_value


func type_name() -> String:
	return "lab_bare"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "net": net}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	net = int(data["net"])


func check(sheet: LabSim) -> Dictionary:
	if not sheet.has_device(device) or not sheet.is_routed(sheet.dev(device)) or LabVlanIp.is_core(sheet.dev(device)):
		return no(sheet, "LAB_NOTHING")
	return accept() if sheet.net_of(sheet.dev(device), net) != null else no(sheet, "UNKNOWN_NET")


func carry_out(sheet: LabSim) -> Dictionary:
	sheet.bare(device, net)
	return {}
