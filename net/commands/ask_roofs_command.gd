class_name AskRoofsCommand
extends NetCommand
## Ask Jocke one of the things there are to ask about the antennas: on the phone before the answer, or when the office has reached the garage. What he says is in
## "text". See RoofTalk.

var line: String = ""


func _init(line_value: String = "") -> void:
	line = line_value.strip_edges()


func type_name() -> String:
	return "ask_roofs"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "line": line}


func read(data: Dictionary) -> void:
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return accept() if sim.firm.roofs.is_on() and RoofTalk.asks(sim.get_state()).has(line) else refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "line")


func apply(sim: NetworkSim) -> Dictionary:
	var said: Array[String] = RoofTalk.answer(sim.get_state(), line)
	sim.firm.roofs.asked.append(line)
	return {"text": "\n".join(PackedStringArray(said))}
