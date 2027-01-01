class_name PlugConsoleCommand
extends NetCommand
## Put the other end of the flat blue cable in a computer, or take it out with "". The first end sits in the CONSOLE socket of the switch it came with.

var device_id: String = ""
var pc_id: String = ""


func _init(device_id_value: String = "", pc_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()
	pc_id = pc_id_value.strip_edges()


func type_name() -> String:
	return "plug_console"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "pc_id": pc_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	pc_id = str(data.get("pc_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = Console.check_by_hand(sim, device_id, "BLUE_CABLE_NOT_ITS")
	if not bool(there["ok"]):
		return there
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	if Console.cable_to(sim, device) == pc_id:
		return refuse("ALREADY_SO", sim.error_text("BLUE_CABLE_IS_OUT" if pc_id == "" else "BLUE_CABLE_IS_IN", {"device": sim.device_name(pc_id)}), "pc_id")
	if pc_id != "" and not Console.can_reach(sim, device, pc_id):
		return refuse("NOT_A_PC", sim.error_text("BLUE_CABLE_NOT_THERE"), "pc_id")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.dev(device_id).console_to = pc_id
	return {}
