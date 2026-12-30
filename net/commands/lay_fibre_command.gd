class_name LayFibreCommand
extends NetCommand
## Take the drum of fibre to a place in the sawmill's yard, `x` and `z` in millimetres, or lift the fibre into one of the
## hooks with `hook`. The drum rolls out behind whoever carries it once one plug has gone in through a wall.

const REACH_OF_YARD := 60000

var x: int = 0
var z: int = 0
var hook: String = ""


func _init(x_value: int = 0, z_value: int = 0, hook_value: String = "") -> void:
	x = x_value
	z = z_value
	hook = hook_value.strip_edges()


func type_name() -> String:
	return "lay_fibre"


func to_dict() -> Dictionary:
	return {"type": type_name(), "x": x, "z": z, "hook": hook}


func read(data: Dictionary) -> void:
	x = int(data.get("x", 0))
	z = int(data.get("z", 0))
	hook = str(data.get("hook", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != MillWork.MILL or not bool(sim.firm.mill.glass["open"]):
		return refuse("NOT_THERE", sim.error_text("GLASS_NOT_OPEN"))
	if hook != "":
		if not MillGlass.hooks().has(hook):
			return refuse("UNKNOWN_HOOK", sim.error_text("GLASS_NOT_BY_HOOK"))
		return accept() if MillGlass.passes(sim, hook) else refuse("GLASS_NOT_BY_HOOK", sim.error_text("GLASS_NOT_BY_HOOK"))
	if absi(x) > REACH_OF_YARD or absi(z) > REACH_OF_YARD:
		return refuse("NOT_THERE", sim.error_text("GLASS_NOT_OPEN"))
	return refuse("GLASS_LAID", sim.error_text("GLASS_LAID")) if MillGlass.is_laid(sim) else accept()


func apply(sim: NetworkSim) -> Dictionary:
	var glass: Dictionary = sim.firm.mill.glass
	if hook == "":
		glass["at"] = [x, z]
	elif not (glass["hung"] as Array).has(hook):
		(glass["hung"] as Array).append(hook)
	return {}
