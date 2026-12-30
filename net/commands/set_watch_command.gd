class_name SetWatchCommand
extends NetCommand
## Let one of our servers ask all the time whether something answers, and show it on one of the lamps in the office. `ask` is "ping", or "tcp" with
## a port. With `to` empty the lamp is free again.

var id: int = 0
var from: String = ""
var to: String = ""
var ask: String = "ping"
var port: int = 0
## What is written on the tape below the lamp.
var label: String = ""
## The PC the Server window is open on: PC-1, or the one in the firm's own premises.
var from_device: String = NetworkSim.SENDER


func _init(id_value: int = 0, from_value: String = "", to_value: String = "", ask_value: String = "ping", port_value: int = 0,
		label_value: String = "", from_device_value: String = NetworkSim.SENDER) -> void:
	id = id_value
	from = from_value.strip_edges()
	to = to_value.strip_edges()
	ask = ask_value.strip_edges()
	port = port_value
	label = label_value.strip_edges()
	from_device = from_device_value.strip_edges()


func type_name() -> String:
	return "set_watch"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "id": id, "from": from, "to": to, "ask": ask, "port": port, "label": label}
	if from_device != NetworkSim.SENDER:
		out["from_device"] = from_device
	return out


func read(data: Dictionary) -> void:
	id = int(data.get("id", 0))
	from = str(data.get("from", "")).strip_edges()
	to = str(data.get("to", "")).strip_edges()
	ask = str(data.get("ask", "ping")).strip_edges()
	port = int(data.get("port", 0))
	label = str(data.get("label", "")).strip_edges()
	from_device = str(data.get("from_device", NetworkSim.SENDER)).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not Care.is_c3_open():
		return Care.not_yet(sim)
	var verdict: Dictionary = Watch.check_set(sim, id, from, to, ask, port, label)
	if not bool(verdict["ok"]):
		return verdict
	# It is set on the page of the server that asks. One that has left the room has no page, and its lamp can be freed all the same.
	var asks: String = from if to != "" else str(Watch.with_id(sim, id).get("from", ""))
	if to == "" and not sim.is_present(asks):
		return accept()
	return sim.check_server_page(from_device, asks)


func apply(sim: NetworkSim) -> Dictionary:
	if to == "":
		Watch.clear(sim, id)
	else:
		Watch.set_watch(sim, id, from, to, ask, port, label)
	return {}
