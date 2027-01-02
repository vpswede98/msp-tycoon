class_name LabBundleCommand
extends LabCommand
## Which ports of a switch on the sheet count as one, all of them at once: see LabBundle.check(). Empty `ports` takes every group away.

var device: String = ""
var ports: Dictionary = {}


func _init(device_value: String = "", ports_value: Dictionary = {}) -> void:
	device = device_value
	ports = ports_value.duplicate(true)


func type_name() -> String:
	return "lab_bundle"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "ports": ports.duplicate(true)}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	ports = (data["ports"] as Dictionary).duplicate(true)


func check(sheet: LabSim) -> Dictionary:
	return LabBundle.check(sheet, device, ports)


func carry_out(sheet: LabSim) -> Dictionary:
	LabBundle.put(sheet.dev(device), ports)
	sheet._settle()
	return {}
