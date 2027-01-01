class_name CloseConsoleCommand
extends NetCommand
## Whoever types at a switch leaves it, or goes back to where one can only look. One that has a password asks for it the next time.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "close_console"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = Console.check_by_hand(sim, device_id, "CONSOLE_NOT_LOCKED")
	return there if not bool(there["ok"]) else Console.check_typing(sim, device_id, true)


func apply(sim: NetworkSim) -> Dictionary:
	sim.dev(device_id).let_in = false
	return {}
