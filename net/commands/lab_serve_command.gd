class_name LabServeCommand
extends LabCommand
## What a server, or a machine on one, answers to: the ids of "services" in data/lab.json. `names` is what its name server knows,
## {name: address}, and is only kept with "names" among the services.

var device: String = ""
var services: Array = []
var names: Dictionary = {}


func _init(device_value: String = "", services_value: Array = [], names_value: Dictionary = {}) -> void:
	device = device_value
	services = services_value.duplicate()
	names = names_value.duplicate()


func type_name() -> String:
	return "lab_serve"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "services": services.duplicate(), "names": names.duplicate()}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	services = (data["services"] as Array).duplicate()
	names = (data["names"] as Dictionary).duplicate()


func check(sheet: LabSim) -> Dictionary:
	if sheet.dev(device) == null or not sheet.dev(device).kind in ["server", "vm"]:
		return no(sheet, "LAB_NOT_A_SERVER")
	return sheet.check_services(services, names)


func carry_out(sheet: LabSim) -> Dictionary:
	sheet.serve(device, services, names)
	sheet._settle()
	return {}
