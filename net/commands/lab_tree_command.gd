class_name LabTreeCommand
extends LabCommand
## The number a switch on the sheet has in one VLAN when the switches choose the root of spanning tree. The lowest one is it. LabTree.BE_FIRST in place of a
## number is whatever it takes to become the root, and the reply says what that was.

var device: String = ""
var vlan: int = 1
var first: int = LabTree.ORDINARY


func _init(device_value: String = "", vlan_value: int = 1, first_value: int = LabTree.ORDINARY) -> void:
	device = device_value
	vlan = vlan_value
	first = first_value


func type_name() -> String:
	return "lab_tree"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "vlan": vlan, "first": first}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	vlan = int(data["vlan"])
	first = int(data["first"])


func check(sheet: LabSim) -> Dictionary:
	return LabTree.check(sheet, device, vlan, first)


func carry_out(sheet: LabSim) -> Dictionary:
	var number: int = LabTree.put(sheet, device, vlan, first)
	sheet._settle()
	return {"first": number}
