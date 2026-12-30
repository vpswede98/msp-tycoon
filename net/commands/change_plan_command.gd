class_name ChangePlanCommand
extends NetCommand
## Ask the ISP for another plan. The fee is charged now and the plan starts the next day. With
## `extra` a second fixed address starts with it.

var plan_id: String = ""
var extra: bool = false


func _init(plan: String = "", extra_value: bool = false) -> void:
	plan_id = plan
	extra = extra_value


func type_name() -> String:
	return "change_plan"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "plan_id": plan_id}
	if extra:
		out["extra"] = true
	return out


func read(data: Dictionary) -> void:
	plan_id = str(data.get("plan_id", ""))
	extra = bool(data.get("extra", false))


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.fibre_installed():
		return refuse("NOT_INSTALLED", sim.error_text("FIBRE_NOT_IN"))
	var plan: Dictionary = sim.firm.plan_info(plan_id)
	if plan.is_empty():
		return refuse("UNKNOWN_PLAN", sim.error_text("UNKNOWN_PLAN", {"plan": plan_id}), "plan")
	if plan_id == sim.firm.coming_plan():
		var fibre: Dictionary = sim.firm.snapshot()["fibre"] as Dictionary
		if plan_id == str(fibre["next_plan"]):
			return refuse("SAME_PLAN", sim.error_text("SAME_PLAN_COMING", {
				"plan": str(plan["name"]), "date": str(GameDate.of(int(fibre["plan_day"]))["text"]),
			}), "plan")
		return refuse("SAME_PLAN", sim.error_text("SAME_PLAN", {"plan": str(plan["name"])}), "plan")
	if extra and not bool(plan.get("fixed", false)):
		return refuse("NO_FIXED_PLAN", sim.error_text("EXTRA_ONLY_FIXED"), "extra")
	if extra and sim.firm.extra_state() == "active":
		return refuse("ALREADY_ORDERED", sim.error_text("EXTRA_ACTIVE", {"value": sim.firm.extra_address()}), "extra")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return {"lent": sim.change_plan(plan_id, extra)}
