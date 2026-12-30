class_name WallBoxCommand
extends NetCommand
## Screw one of the sawmill's converters to a wall, or take one down with an empty `wall` and its id in `device`. The
## wall says which house it is, and so which of the two it becomes. `along` and `up` are millimetres from the
## wall's corner and from the floor. The reply has "device_id".

var wall: String = ""
var along: int = 0
var up: int = 0
var device: String = ""


func _init(wall_value: String = "", along_value: int = 0, up_value: int = 0, device_value: String = "") -> void:
	wall = wall_value.strip_edges()
	along = along_value
	up = up_value
	device = device_value.strip_edges()


func type_name() -> String:
	return "wall_box"


func to_dict() -> Dictionary:
	return {"type": type_name(), "wall": wall, "along": along, "up": up, "device": device}


func read(data: Dictionary) -> void:
	wall = str(data.get("wall", "")).strip_edges()
	along = int(data.get("along", 0))
	up = int(data.get("up", 0))
	device = str(data.get("device", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != MillWork.MILL or not bool(sim.firm.mill.glass["open"]):
		return refuse("NOT_THERE", sim.error_text("GLASS_NOT_OPEN"))
	if wall == "":
		if not MillGlass.BOX_OF.values().has(device) or not sim.is_present(device):
			return refuse("NOT_THERE", sim.error_text("GLASS_NO_BOX"))
		if sim.device_in_use(device) or str(sim.firm.mill.glass["ends"][MillGlass.side_of(device)]) == device + "/fibre":
			return refuse("HAS_CABLE", sim.error_text("GLASS_HAS_CABLE"))
		return accept()
	var why: String = MillGlass.why_not_there(wall, along, up)
	if why != "":
		return refuse(why, sim.error_text(why))
	if sim.is_present(MillGlass.BOX_OF[str(MillGlass.facts_of()["walls"][wall]["side"])]):
		return refuse("GLASS_ONE_HERE", sim.error_text("GLASS_ONE_HERE"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if wall == "":
		MillGlass.take_box(sim, device)
		return {"device_id": device}
	return {"device_id": MillGlass.hang_box(sim, wall, along, up)}
