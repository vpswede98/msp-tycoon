class_name LabVlanIpCommand
extends LabCommand
## An address for a switch on the sheet, in one of its VLANs, or on a port of its own when the switch routes. `where` is the number LabVlanIp knows it by.
## Empty `its` takes the address away.

const FIELDS: PackedStringArray = ["ip", "mask", "gateway", "first", "last"]

var device: String = ""
var where: int = 1
var its: Dictionary = {}


func _init(device_value: String = "", where_value: int = 1, its_value: Dictionary = {}) -> void:
	device = device_value
	where = where_value
	_take(its_value)


func _take(from: Dictionary) -> void:
	its = {}
	if from.is_empty():
		return
	for key: String in FIELDS:
		its[key] = str(from.get(key, "")).strip_edges()


func type_name() -> String:
	return "lab_vlan_ip"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "where": where, "its": its.duplicate()}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	where = int(data["where"])
	_take(data["its"] as Dictionary)


func check(sheet: LabSim) -> Dictionary:
	return LabVlanIp.check(sheet, device, where, its)


func carry_out(sheet: LabSim) -> Dictionary:
	LabVlanIp.put(sheet, device, where, its)
	sheet._settle()
	return {}
