class_name SetPcAutoCommand
extends NetCommand
## Let a PC ask the network for its address, instead of the one that is typed in. SetPcAddressCommand
## is the other way.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "set_pc_auto"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "pc" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("UNKNOWN_DEVICE", {"device": sim.device_name(device_id)}))
	if sim.gets_address_itself(device_id):
		return refuse("ALREADY_AUTO", sim.error_text("ALREADY_AUTO", {"device": sim.device_name(device_id)}))
	if not sim.may_choose(device_id):
		return refuse("TYPED_IN_ONLY", sim.error_text("TYPED_IN_ONLY", {"device": sim.device_name(device_id)}))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_pc_auto(device_id)
	return {}
