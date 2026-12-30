class_name InstallUpdateCommand
extends NetCommand
## Install the update that waits on a computer. `from` is where it comes from: "net".

var device_id: String = ""
var from: String = "net"


func _init(device_id_value: String = "", from_value: String = "net") -> void:
	device_id = device_id_value.strip_edges()
	from = from_value.strip_edges()


func type_name() -> String:
	return "install_update"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "from": from}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	from = str(data.get("from", "net")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return PcCare.check_install(sim, device_id, from)


func apply(sim: NetworkSim) -> Dictionary:
	return PcCare.install(sim, device_id, from)
