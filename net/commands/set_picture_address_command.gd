class_name SetPictureAddressCommand
extends NetCommand
## Type in where the treatment room's program asks for the X-ray pictures.

var ip: String = ""


func _init(ip_value: String = "") -> void:
	ip = ip_value.strip_edges()


func type_name() -> String:
	return "set_picture_address"


func to_dict() -> Dictionary:
	return {"type": type_name(), "ip": ip}


func read(data: Dictionary) -> void:
	ip = str(data.get("ip", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return XrayAlone.check_address(sim, ip)


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.care.pictures = Ip.to_text(Ip.parse(ip))
	return {}
