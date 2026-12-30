class_name RenewAddressCommand
extends NetCommand
## A PC that gets its address from the network asks for it once more. On a real one: ipconfig /renew.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "renew_address"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "pc" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("UNKNOWN_DEVICE", {"device": sim.device_name(device_id)}))
	if not sim.gets_address_itself(device_id):
		return refuse("ASKS_NOBODY", sim.error_text("ASKS_NOBODY", {"device": sim.device_name(device_id)}))
	return accept()


## {"ip": what it has now, or "", "followed": those beside it that have done the same and have an address now}
func apply(sim: NetworkSim) -> Dictionary:
	return SchoolDay.ask_again(sim, device_id)
