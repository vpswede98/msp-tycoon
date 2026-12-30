class_name StoreDeviceCommand
extends NetCommand
## Put the old two-port router away on the shelf. It must have no cable in it. After
## this its ports cannot be used.

const ROUTER := "router"

var device_id: String = ""


func _init(device: String = "") -> void:
	device_id = device


func type_name() -> String:
	return "store_device"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", ""))


func validate(sim: NetworkSim) -> Dictionary:
	if device_id != ROUTER or not sim.has_device(device_id):
		return refuse("NOT_STORABLE", sim.error_text("STORE_ONLY_ROUTER"))
	if sim.is_stored(device_id):
		return refuse("ALREADY_STORED", sim.error_text("ALREADY_STORED"))
	if sim.device_in_use(device_id):
		return refuse("HAS_CABLE", sim.error_text("STORE_HAS_CABLE"))
	if sim.firm.upkeep.is_in_hand() and str(sim.firm.upkeep.stop["port"]).get_slice("/", 0) == device_id:
		return refuse("WAITS_FOR_SERVER", sim.error_text("STORE_WAITS_FOR_SERVER"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.store_device(device_id)
	return {}
