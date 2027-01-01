class_name LabSpareCommand
extends LabCommand
## The addresses a router never gives anybody, all of them at once: [[first, last]] as text. With none, its ranges are given as they are.

var device: String = ""
var pairs: Array = []


func _init(device_value: String = "", pairs_value: Array = []) -> void:
	device = device_value
	pairs = pairs_value.duplicate(true)


func type_name() -> String:
	return "lab_spare"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "pairs": pairs.duplicate(true)}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	pairs = (data["pairs"] as Array).duplicate(true)


func check(sheet: LabSim) -> Dictionary:
	return LabDhcp.check_spared(sheet, device, pairs)


func carry_out(sheet: LabSim) -> Dictionary:
	LabDhcp.spare(sheet, device, pairs)
	sheet._settle()
	return {}
