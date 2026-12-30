class_name YardPlugCommand
extends NetCommand
## Put one end of the cable over the sawmill's yard in a port, or take it out with "", while its other end is not joined
## to anything. A plug that is left in is what lightning gets in by. With both ends in it is a cable, and
## the reply has "cable_id".

var side: String = ""
var port: String = ""


func _init(side_value: String = "", port_value: String = "") -> void:
	side = side_value.strip_edges()
	port = port_value.strip_edges()


func type_name() -> String:
	return "yard_plug"


func to_dict() -> Dictionary:
	return {"type": type_name(), "side": side, "port": port}


func read(data: Dictionary) -> void:
	side = str(data.get("side", "")).strip_edges()
	port = str(data.get("port", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != MillWork.MILL or not side in [MillYard.OFFICE, MillYard.SAW]:
		return refuse("NOT_THERE", sim.error_text("NOTHING_TO_PLUG"))
	if not MillYard.is_loose(sim, side):
		return refuse("NOT_LOOSE", sim.error_text("YARD_JOINED"))
	if port == "":
		return accept()
	if not sim.has_port(port) or sim.site_of(sim.device_of(port)) != MillWork.MILL or MillYard.spot_of(sim, port) != side or CableLength.medium(sim, port) != CableLength.COPPER:
		return refuse("UNKNOWN_PORT", sim.error_text("UNKNOWN_PORT", {"port": port}), "port")
	if sim.port_in_use(port):
		return refuse("PORT_IN_USE", sim.error_text("PORT_IN_USE", {"port": port}), "port")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.mill.yard[side] = port
	var other: String = MillYard.left_in(sim, MillYard.SAW if side == MillYard.OFFICE else MillYard.OFFICE)
	if port == "" or other == "" or MillYard.is_cut_through(sim):
		return {}
	return {"cable_id": sim.connect_cable(port, other)}
