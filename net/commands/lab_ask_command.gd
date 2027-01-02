class_name LabAskCommand
extends LabCommand
## A ping, or a trace of the way, that a router sends itself. The reply has "ask": see LabRouterAsk.

const KINDS: PackedStringArray = ["ping", "trace"]

var device: String = ""
var kind: String = "ping"
var target: String = ""


func _init(device_value: String = "", kind_value: String = "ping", target_value: String = "") -> void:
	device = device_value
	kind = kind_value
	target = target_value


func type_name() -> String:
	return "lab_ask"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "kind": kind, "target": target}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	kind = str(data["kind"])
	target = str(data["target"])


func check(sheet: LabSim) -> Dictionary:
	if sheet.device_kind(device) != "nat_router" or not KINDS.has(kind):
		return no(sheet, "LAB_NOTHING")
	if not Ip.is_unicast(Ip.parse(target)):
		return no(sheet, "BAD_ADDRESS_TARGET", {"value": target}, "target")
	return accept()


func carry_out(sheet: LabSim) -> Dictionary:
	return {"ask": LabRouterAsk.of(sheet, device, kind, Ip.parse(target))}
