class_name ChangeStandardCommand
extends NetCommand
## Write out how we do it again, with something else on at least one line. A paper that has been somewhere is followed by the next one. See Standard.

var lines: Dictionary = {}


func _init(lines_value: Dictionary = {}) -> void:
	lines = lines_value.duplicate(true)


func type_name() -> String:
	return "change_standard"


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
	if standard.version() == 0:
		return refuse("NOT_WRITTEN", sim.error_text("PAPER_NOT_WRITTEN"))
	if standard.papers[-1] == lines:
		return refuse("SAME_PAPER", sim.error_text("PAPER_NOT_CHANGED"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.standard.write(lines)
	March.wrote(sim)
	return {"version": sim.firm.standard.version()}
