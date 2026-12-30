class_name MakeStandardCommand
extends NetCommand
## Write out how we do it, for the first time: one of the three for each line, as {line: "same", "look" or "leave"}. See Standard.

var lines: Dictionary = {}


func _init(lines_value: Dictionary = {}) -> void:
	lines = lines_value.duplicate(true)


func type_name() -> String:
	return "make_standard"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "lines": lines.duplicate(true)}


func read(data: Dictionary) -> void:
	lines = (data["lines"] as Dictionary).duplicate(true) if data.get("lines", null) is Dictionary else {}


func validate(sim: NetworkSim) -> Dictionary:
	var standard: Standard = sim.firm.standard
	if not standard.is_shown():
		return refuse("NO_PAPER", sim.error_text("PAPER_NONE"))
	if not Standard.is_paper(lines):
		return refuse("BAD_PAPER", sim.error_text("PAPER_LINES"), "lines")
	if standard.at != "":
		return refuse("AWAY", sim.error_text("PAPER_AWAY", {"place": Sites.called(sim, standard.at)}))
	if standard.version() > 0:
		return refuse("WRITTEN", sim.error_text("PAPER_WRITTEN"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.standard.write(lines)
	return {"version": sim.firm.standard.version()}
