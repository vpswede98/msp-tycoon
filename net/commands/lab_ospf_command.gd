class_name LabOspfCommand
extends LabCommand
## All that a router on the sheet is told about OSPF, at once: see LabOspf.to_plain(). Empty `its` switches it off and forgets it.

var device: String = ""
var its: Dictionary = {}


func _init(device_value: String = "", its_value: Dictionary = {}) -> void:
	device = device_value
	its = its_value.duplicate(true)


func type_name() -> String:
	return "lab_ospf"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "its": its.duplicate(true)}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	its = (data["its"] as Dictionary).duplicate(true)


func check(sheet: LabSim) -> Dictionary:
	return LabOspf.check(sheet, device, its)


func carry_out(sheet: LabSim) -> Dictionary:
	LabOspf.put(sheet, device, its)
	sheet._settle()
	return {}
