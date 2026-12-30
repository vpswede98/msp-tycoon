class_name WriteSlipsCommand
extends NetCommand
## Give Zeb a paper with these lines, in this order. Only their ids are sent: what each of them does is known to the host alone.

var slips: Array = []


func _init(slips_value: Array = []) -> void:
	slips = slips_value.duplicate(true)


func type_name() -> String:
	return "write_slips"


func to_dict() -> Dictionary:
	return {"type": type_name(), "slips": slips.duplicate(true)}


func read(data: Dictionary) -> void:
	slips = (data.get("slips", []) as Array).duplicate(true)


func validate(sim: NetworkSim) -> Dictionary:
	return ZebSlips.check(sim, slips)


func apply(sim: NetworkSim) -> Dictionary:
	return ZebSlips.write(sim, slips)
