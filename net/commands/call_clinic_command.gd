class_name CallClinicCommand
extends NetCommand
## Call the clinic from our office because of what a lamp shows, and say something. The reply is what CareTalk.call_clinic() gives. When the call
## has ended the plug is back in its socket: see Care.look().

## What is said, or "" to only call.
var line: String = ""


func _init(line_value: String = "") -> void:
	line = line_value.strip_edges()


func type_name() -> String:
	return "call_clinic"


func to_dict() -> Dictionary:
	return {"type": type_name(), "line": line}


func read(data: Dictionary) -> void:
	line = str(data.get("line", "")).strip_edges()


## There is no reason to call before a lamp has turned red.
func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.care.has_come_to(Care.LAMP):
		return Care.not_yet(sim)
	if not CareTalk.can_call_clinic(sim):
		return refuse("NOT_NOW", sim.error_text("CLINIC_NO_CALL"))
	if line != "" and not CareTalk.clinic_lines(sim).has(line):
		return refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "line")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return CareTalk.call_clinic(sim, line)
