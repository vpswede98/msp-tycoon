class_name FibreEndCommand
extends NetCommand
## What is done with a plug of the sawmill's fibre in one of the two houses. "in" pushes it in through the wall from
## outside, or pulls it out of its port and lets it hang. A port plugs it in there. With both plugs in it is a cable, and the
## reply has "cable_id".

var side: String = ""
var port: String = ""


func _init(side_value: String = "", port_value: String = "") -> void:
	side = side_value.strip_edges()
	port = port_value.strip_edges()


func type_name() -> String:
	return "fibre_end"


func to_dict() -> Dictionary:
	return {"type": type_name(), "side": side, "port": port}


func read(data: Dictionary) -> void:
	side = str(data.get("side", "")).strip_edges()
	port = str(data.get("port", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != MillWork.MILL or not side in MillGlass.SIDES or not bool(sim.firm.mill.glass["open"]):
		return refuse("NOT_THERE", sim.error_text("GLASS_NOT_OPEN"))
	if port == MillGlass.IN:
		if MillGlass.has_come_in(sim, side):
			return accept()
		var facts: Dictionary = MillGlass.facts_of()
		return accept() if MillGlass.is_drum_by(sim, facts["holes"][side], int(facts["by_the_hole"])) else refuse("GLASS_DRUM_AWAY", sim.error_text("GLASS_DRUM_AWAY"))
	if port != MillGlass.BOX_OF[side] + "/fibre" or not sim.has_port(port):
		return refuse("WRONG_PLUG", sim.error_text("WRONG_PLUG"), "port")
	if not MillGlass.has_come_in(sim, side):
		return refuse("GLASS_NOT_IN", sim.error_text("GLASS_NOT_IN"))
	if sim.port_in_use(port) or str(sim.firm.mill.glass["ends"][side]) == port:
		return refuse("PORT_IN_USE", sim.error_text("PORT_IN_USE", {"port": port}), "port")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var ends: Dictionary = sim.firm.mill.glass["ends"]
	if port == MillGlass.IN:
		if MillGlass.cable(sim) >= 0:
			MillGlass.pull(sim, str(ends[side]))
		ends[side] = MillGlass.IN
		return {}
	ends[side] = port
	var other: String = str(ends[MillYard.SAW if side == MillYard.OFFICE else MillYard.OFFICE])
	return {"cable_id": sim.connect_cable(port, other)} if other.contains("/") else {}
