class_name SetPasswordCommand
extends NetCommand
## Give a router a password of its own. The word is typed and judged on the router's page and is not in the command, because every command is written
## down and somebody may type one they use themselves. What is known here is only that it is another one.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "set_password"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.care.is_on():
		return Care.not_yet(sim)
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_ROUTER_PASSWORD"))
	if sim.dev(device_id).password != "":
		return refuse("ALREADY", sim.error_text("PASSWORD_OWN_ALREADY", {"device": sim.device_name(device_id)}))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.dev(device_id).password = "own"
	return {}
