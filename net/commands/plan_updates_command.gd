class_name PlanUpdatesCommand
extends NetCommand
## Let the updates in these places run by themselves, on this day at this time, as "02:00".

var sites: Array = []
var day: int = -1
var at: String = ""


func _init(sites_value: Array = [], day_value: int = -1, at_value: String = "") -> void:
	sites = sites_value.duplicate(true)
	day = day_value
	at = at_value.strip_edges()


func type_name() -> String:
	return "plan_updates"


func to_dict() -> Dictionary:
	return {"type": type_name(), "sites": sites.duplicate(true), "day": day, "at": at}


func read(data: Dictionary) -> void:
	sites = (data.get("sites", []) as Array).duplicate(true)
	day = int(data.get("day", -1))
	at = str(data.get("at", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return UpdatePlan.check(sim, sites, day, at)


func apply(sim: NetworkSim) -> Dictionary:
	return UpdatePlan.plan(sim, sites, day, at)
