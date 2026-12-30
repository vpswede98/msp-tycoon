class_name SetLightCommand
extends NetCommand
## The switch inside the door of the premises beside Gittan's shop, or the one on the lamp on the desk there.

const ROOM := "room"
const DESK := "desk"

var on: bool = true
var lamp: String = ROOM


func _init(on_value: bool = true, lamp_value: String = ROOM) -> void:
	on = on_value
	lamp = lamp_value


func type_name() -> String:
	return "set_light"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "on": on, "lamp": lamp}


func read(data: Dictionary) -> void:
	on = bool(data.get("on", true))
	lamp = str(data.get("lamp", ROOM))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != OutWork.OFFICE:
		return refuse("NOT_THERE", sim.error_text("LIGHT_NOT_HERE"))
	if lamp == DESK and (sim.firm.office.desk == "" or sim.firm.office.desk_left.has("lamp")):
		return refuse("NOT_THERE", sim.error_text("DESK_LAMP_NOT_HERE"))
	return accept() if lamp in [ROOM, DESK] else refuse("NOT_THERE", sim.error_text("LIGHT_NOT_HERE"))


func apply(sim: NetworkSim) -> Dictionary:
	if lamp == DESK:
		sim.firm.office.desk_lamp = on
	else:
		sim.firm.office.light = on
	return {}
