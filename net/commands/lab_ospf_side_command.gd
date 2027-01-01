class_name LabOspfSideCommand
extends LabCommand
## One network of a router, as OSPF is to use it: `its` has "area", or -1 to leave the network out, "cost", "hello" and "dead", where 0 is what it is by
## itself, and "quiet". What the router is told about its other networks stays as it was.

var device: String = ""
var net: int = RouterNet.FIRST
var its: Dictionary = {}


func _init(device_value: String = "", net_value: int = RouterNet.FIRST, its_value: Dictionary = {}) -> void:
	device = device_value
	net = net_value
	its = its_value.duplicate()


func type_name() -> String:
	return "lab_ospf_side"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "net": net, "its": its.duplicate()}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	net = int(data["net"])
	its = (data["its"] as Dictionary).duplicate()


func check(sheet: LabSim) -> Dictionary:
	if not sheet.has_device(device) or not LabOspf.is_on(sheet, device):
		return no(sheet, "LAB_OSPF_OFF")
	var side: RouterNet = sheet.net_of(sheet.dev(device), net)
	if side == null:
		return no(sheet, "UNKNOWN_NET")
	if side.ip < 0:
		return no(sheet, "LAB_OSPF_NO_ADDRESS")
	var area: Variant = its.get("area", null)
	if LabOspf.whole_area(area) < 0 and not (area is int and area == -1) and not (area is float and area == -1.0):
		return no(sheet, "LAB_OSPF_AREA", {}, "area")
	return LabOspf.check(sheet, device, LabOspf.with_side(sheet, device, net, its))


func carry_out(sheet: LabSim) -> Dictionary:
	LabOspf.put(sheet, device, LabOspf.with_side(sheet, device, net, its))
	sheet._settle()
	return {}
