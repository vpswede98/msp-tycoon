class_name SetFirmNameCommand
extends NetCommand
## Write the firm's name on its registration form. It may be changed until it stands on an
## invoice that has been sent.

var name: String = ""


func _init(name_value: String = "") -> void:
	name = name_value.strip_edges()


func type_name() -> String:
	return "set_firm_name"


func to_dict() -> Dictionary:
	return {"type": type_name(), "name": name}


func read(data: Dictionary) -> void:
	name = str(data.get("name", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.customers.invoice().is_empty():
		return refuse("NAME_SENT", sim.error_text("FIRM_NAME_SENT", {"name": sim.firm.customers.firm_name}), "name")
	var wrong: Dictionary = sim.firm.customers.check_firm_name(name)
	if not wrong.is_empty():
		return refuse("BAD_FIRM_NAME", sim.error_text(str(wrong["key"]), wrong["values"] as Dictionary), "name")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_firm_name(name)
	return {}
