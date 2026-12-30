class_name SetSignCommand
extends NetCommand
## Write the line under the firm's name that goes on the window. It is painted the next day, and can be changed until then.

var text: String = ""


func _init(text_value: String = "") -> void:
	text = text_value.strip_edges()


func type_name() -> String:
	return "set_sign"


func to_dict() -> Dictionary:
	return {"type": type_name(), "text": text}


func read(data: Dictionary) -> void:
	text = str(data.get("text", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	if sim.place != OutWork.OFFICE or firm.clinic.mail("gittan_sign").is_empty():
		return refuse("NOT_THERE", sim.error_text("SIGN_NOT_HERE"))
	if firm.office.sign_day >= 0 and firm.office.sign_day <= firm.day:
		return refuse("ALREADY_SO", sim.error_text("SIGN_PAINTED"))
	if text.is_empty():
		return refuse("BAD_SIGN", sim.error_text("SIGN_EMPTY"), "text")
	var most: int = int(OutWork.value(OutWork.OFFICE, "sign_max"))
	if text.length() > most:
		return refuse("BAD_SIGN", sim.error_text("SIGN_LONG", {"max": most, "count": text.length()}), "text")
	var has_letter: bool = false
	for i: int in text.length():
		has_letter = has_letter or Customers.is_letter(text[i])
		if not Customers.is_letter(text[i]) and not Customers.is_digit(text[i]) and not text[i] in OutWork.value(OutWork.OFFICE, "sign_extra"):
			return refuse("BAD_SIGN", sim.error_text("SIGN_LETTER", {"letter": text[i]}), "text")
	if not has_letter:
		return refuse("BAD_SIGN", sim.error_text("SIGN_EMPTY"), "text")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	OutWork.set_sign(sim, text)
	return {}
