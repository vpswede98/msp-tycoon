class_name ConnectCommand
extends NetCommand
## Open a connection from a PC in the room to a port on an address or a name. It changes
## nothing. The host answers with what happened and where.

var from_device: String = ""
var target: String = ""
var port: int = 0
var proto: String = "tcp"


func _init(from_device_value: String = "", target_value: String = "", port_value: int = 0,
		proto_value: String = "tcp") -> void:
	from_device = from_device_value.strip_edges()
	target = target_value.strip_edges()
	port = port_value
	proto = proto_value.strip_edges()


func type_name() -> String:
	return "connect"


func to_dict() -> Dictionary:
	return {"type": type_name(), "from_device": from_device, "target": target, "port": port, "proto": proto}


func read(data: Dictionary) -> void:
	from_device = str(data.get("from_device", "")).strip_edges()
	target = str(data.get("target", "")).strip_edges()
	port = int(data.get("port", 0))
	proto = str(data.get("proto", "tcp")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.has_device(from_device):
		return refuse("UNKNOWN_DEVICE", sim.error_text("UNKNOWN_DEVICE", {"device": from_device}))
	if sim.device_kind(from_device) != "pc" or not sim.is_present(from_device):
		return refuse("NOT_A_PC", sim.error_text("NOT_IN_THE_ROOM", {"device": sim.device_name(from_device)}))
	if Ip.parse(target) < 0 and not Ip.is_name(target):
		return refuse("BAD_ADDRESS", sim.error_text("BAD_ADDRESS_CONNECT", {"value": target}), "target")
	if not proto in ["tcp", "udp"]:
		return refuse("BAD_PROTO", sim.error_text("BAD_PROTO_ONE"), "proto")
	if port < 1 or port > NetworkSim.PORT_MAX:
		return refuse("BAD_PORT", sim.error_text("BAD_PORT_ONE"), "port")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var result: Dictionary = sim.connect_name(from_device, target, port, proto) if Ip.parse(target) < 0 else sim.connect_port(from_device, Ip.parse(target), port, proto)
	if from_device == OutWork.OFFICE_PC:
		OutWork.note_answer(sim, result)
		OutWork.note_try(sim, result)
	LastTry.note(sim, result, port, proto)
	return {"connect": result}
