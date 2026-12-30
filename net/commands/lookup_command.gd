class_name LookupCommand
extends NetCommand
## Ask a PC's DNS server what address a name stands for, and stop there. It changes
## nothing in the network. The host answers with what happened and where.

var from_device: String = ""
var name: String = ""


func _init(device: String = "", name_text: String = "") -> void:
	from_device = device
	name = name_text.strip_edges()


func type_name() -> String:
	return "lookup"


func to_dict() -> Dictionary:
	return {"type": type_name(), "from_device": from_device, "name": name}


func read(data: Dictionary) -> void:
	from_device = str(data.get("from_device", ""))
	name = str(data.get("name", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.has_device(from_device):
		return refuse("UNKNOWN_DEVICE", sim.error_text("UNKNOWN_DEVICE", {"device": from_device}))
	if sim.device_kind(from_device) != "pc":
		return refuse("NOT_A_PC", sim.error_text("NOT_A_PC", {"device": sim.device_name(from_device)}))
	if not sim.is_present(from_device):
		return refuse("NOT_HERE", sim.error_text("NOT_IN_THE_ROOM", {"device": sim.device_name(from_device)}))
	if not Ip.is_name(name):
		return refuse("BAD_NAME", sim.error_text("BAD_NAME", {"value": name}), "name")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return {"lookup": sim.lookup(from_device, name)}
