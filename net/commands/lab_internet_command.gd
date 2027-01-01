class_name LabInternetCommand
extends LabCommand
## The internet side of a router as it is typed in, a line at a time: the address may be there before the provider's router is, which the router's own
## page asks for together. An empty `ip` takes the address away.

var device: String = ""
var ip: String = ""
var mask: String = ""
var gateway: String = ""


func _init(device_value: String = "", ip_value: String = "", mask_value: String = "", gateway_value: String = "") -> void:
	device = device_value
	ip = ip_value
	mask = mask_value
	gateway = gateway_value


func type_name() -> String:
	return "lab_internet"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "ip": ip, "mask": mask, "gateway": gateway}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	ip = str(data["ip"])
	mask = str(data["mask"])
	gateway = str(data["gateway"])


func check(sheet: LabSim) -> Dictionary:
	if sheet.device_kind(device) != "nat_router" or sheet.is_routed(sheet.dev(device)):
		return no(sheet, "LAB_NO_INTERNET_SIDE", {"device": sheet.device_name(device) if sheet.has_device(device) else ""})
	if ip == "" and mask == "" and gateway == "":
		return accept()
	var full: Dictionary = SetInternetCommand.new(device, "fixed", ip, mask, gateway).validate(sheet)
	if bool(full["ok"]) or gateway != "":
		return full
	# Everything but the provider's router. Any address on the network does to have the rest looked at.
	var checked: Dictionary = sheet.check_interface(ip, mask)
	if not bool(checked["ok"]) or ip == "":
		return full
	var other: int = int(checked["ip"]) + 1
	if other >= Ip.broadcast_of(other - 1, int(checked["mask"])):
		other -= 2
	return SetInternetCommand.new(device, "fixed", ip, mask, Ip.to_text(other)).validate(sheet)


func carry_out(sheet: LabSim) -> Dictionary:
	if ip == "":
		sheet.set_internet_none(device)
	else:
		sheet.set_internet_fixed(device, Ip.parse(ip), Ip.parse(mask), Ip.parse(gateway))
	return {}
