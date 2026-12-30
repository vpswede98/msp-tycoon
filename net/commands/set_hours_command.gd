class_name SetHoursCommand
extends NetCommand
## Agree on how many hours a week somebody works. It counts from today.

var hours: int = 0


func _init(hours_value: int = 0) -> void:
	hours = hours_value


func type_name() -> String:
	return "set_hours"


func to_dict() -> Dictionary:
	return {"type": type_name(), "hours": hours}


func read(data: Dictionary) -> void:
	hours = int(data.get("hours", 0))


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.staff.works_here() or sim.firm.staff.end_day >= 0:
		return refuse("NOT_NOW", sim.error_text("NOBODY_WORKS_HERE"))
	if not (Staff.value("hours_choices") as Array).any(func(one: Variant) -> bool: return int(one) == hours):
		return refuse("BAD_VALUE", sim.error_text("BAD_HOURS"), "hours")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.staff.set_hours(hours)
	return {}
