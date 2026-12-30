class_name OrderFibreCommand
extends NetCommand
## Post the ISP's order slip with one plan ticked. The installation day is set, and the
## connection fee is charged on that day. `site` is where the line goes: the garage when nothing is
## said, or somewhere else that the firm rents. With `extra` the box for a second fixed address is ticked too.

var plan_id: String = ""
var site: String = NetworkSim.GARAGE
var extra: bool = false


func _init(plan: String = "", site_value: String = NetworkSim.GARAGE, extra_value: bool = false) -> void:
	plan_id = plan
	extra = extra_value
	site = site_value


func type_name() -> String:
	return "order_fibre"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "plan_id": plan_id}
	if site != NetworkSim.GARAGE:
		out["site"] = site
	if extra:
		out["extra"] = true
	return out


func read(data: Dictionary) -> void:
	plan_id = str(data.get("plan_id", ""))
	site = str(data.get("site", NetworkSim.GARAGE))
	extra = bool(data.get("extra", false))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.firm.plan_info(plan_id).is_empty():
		return refuse("UNKNOWN_PLAN", sim.error_text("UNKNOWN_PLAN", {"plan": plan_id}), "plan")
	if extra and not bool(sim.firm.plan_info(plan_id).get("fixed", false)):
		return refuse("NO_FIXED_PLAN", sim.error_text("EXTRA_ONLY_FIXED"), "extra")
	if site != NetworkSim.GARAGE:
		return _check_line(sim)
	if sim.firm.fibre_state() == "ordered":
		var date: String = str(GameDate.of(int(sim.firm.snapshot()["fibre"]["install_day"]))["text"])
		return refuse("ALREADY_ORDERED", sim.error_text("FIBRE_ALREADY_ORDERED", {"date": date}))
	if sim.firm.fibre_state() == "installed":
		return refuse("ALREADY_INSTALLED", sim.error_text("FIBRE_ALREADY_IN"))
	return accept()


func _check_line(sim: NetworkSim) -> Dictionary:
	if not Sites.is_known(sim, site) or not Sites.is_ours(sim, site) or not sim.site_info(site).has("line"):
		return refuse("NOT_OURS", sim.error_text("LINE_NOT_OURS"), "site")
	var line: Dictionary = sim.firm.lines.get(site, {}) as Dictionary
	var values: Dictionary = {"place": Sites.called(sim, site)}
	match str(line.get("state", "none")):
		"ordered":
			values["date"] = str(GameDate.of(int(line["day"]))["text"])
			return refuse("ALREADY_ORDERED", sim.error_text("LINE_ALREADY_ORDERED", values))
		"active":
			return refuse("ALREADY_INSTALLED", sim.error_text("LINE_ALREADY_IN", values))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if site != NetworkSim.GARAGE:
		sim.firm.order_line(site, plan_id, extra)
		return {}
	sim.order_fibre(plan_id, extra)
	return {}
