class_name LabAclCommand
extends LabCommand
## All the access lists of a router on the sheet at once, where they stand, and which of them says whose addresses are changed on the way out: see
## LabAcl.to_plain(). Empty `its` takes all of it away.

var device: String = ""
var its: Dictionary = {}


func _init(device_value: String = "", its_value: Dictionary = {}) -> void:
	device = device_value
	its = its_value.duplicate(true)


func type_name() -> String:
	return "lab_acl"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "its": its.duplicate(true)}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	its = (data["its"] as Dictionary).duplicate(true)


func check(sheet: LabSim) -> Dictionary:
	return LabAcl.check(sheet, device, its)


func carry_out(sheet: LabSim) -> Dictionary:
	LabAcl.put(sheet, device, its)
	sheet._settle()
	return {}
