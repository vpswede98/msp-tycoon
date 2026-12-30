class_name PutLabelCommand
extends NetCommand
## Put a label with the firm's name and telephone number in the clinic's cupboard, as it was typed.

var name: String = ""
var phone: String = ""


func _init(name_value: String = "", phone_value: String = "") -> void:
	name = name_value.strip_edges()
	phone = phone_value.strip_edges()


func type_name() -> String:
	return "put_label"


func to_dict() -> Dictionary:
	return {"type": type_name(), "name": name, "phone": phone}


func read(data: Dictionary) -> void:
	name = str(data.get("name", "")).strip_edges()
	phone = str(data.get("phone", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != OutWork.CLINIC or not sim.firm.care.has_come_to(Care.COPY):
		return refuse("NOT_NOW", sim.error_text("LABEL_NOT_NOW"))
	if name == "" or phone == "":
		return refuse("EMPTY", sim.error_text("LABEL_EMPTY"), "name" if name == "" else "phone")
	var most: int = int(Care.value("label")["max"])
	if name.length() > most or phone.length() > most:
		return refuse("TOO_LONG", sim.error_text("LABEL_LONG", {"max": most}), "name" if name.length() > most else "phone")
	if Care.digits(phone) == "" or not Array(phone.split("")).all(func(letter: String) -> bool: return "0123456789 -+".contains(letter)):
		return refuse("BAD_PHONE", sim.error_text("LABEL_PHONE"), "phone")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.care.label = {"name": name, "phone": phone, "day": sim.firm.day}
	return {"right": Care.is_label_right(sim.firm)}
