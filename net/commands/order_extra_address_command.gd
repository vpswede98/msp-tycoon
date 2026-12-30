class_name OrderExtraAddressCommand
extends NetCommand
## Ask the ISP for a second address that stays, on a line there is already. It is in use at once and is paid
## with the monthly bill. `site` is whose line: the garage when nothing is said.

var site: String = NetworkSim.GARAGE


func _init(site_value: String = NetworkSim.GARAGE) -> void:
	site = site_value


func type_name() -> String:
	return "order_extra_address"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name()}
	if site != NetworkSim.GARAGE:
		out["site"] = site
	return out


func read(data: Dictionary) -> void:
	site = str(data.get("site", NetworkSim.GARAGE))


func validate(sim: NetworkSim) -> Dictionary:
	if site != NetworkSim.GARAGE and (not sim.firm.rented.has(site) or not sim.site_info(site).has("line")):
		return refuse("NOT_OURS", sim.error_text("LINE_NOT_OURS"), "site")
	if (site == NetworkSim.GARAGE and not sim.firm.fibre_installed()) or (site != NetworkSim.GARAGE and not sim.firm.lines.has(site)):
		return refuse("NOT_INSTALLED", sim.error_text("EXTRA_NO_FIBRE"))
	var extra: Dictionary = sim.firm.extra_at(site)
	match str(extra["state"]):
		"ordered":
			return refuse("ALREADY_ORDERED", sim.error_text("EXTRA_ORDERED", {"date": GameDate.of(int(extra["day"]))["text"]}))
		"active":
			return refuse("ALREADY_ORDERED", sim.error_text("EXTRA_ACTIVE", {"value": extra["ip"]}))
	if not IspLines.is_fixed(sim, site) or (site == NetworkSim.GARAGE and not bool(sim.firm.plan_info(sim.firm.coming_plan()).get("fixed", false))):
		return refuse("NO_FIXED_PLAN", sim.error_text("EXTRA_NO_FIXED_PLAN"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.order_extra(site)
	var extra: Dictionary = sim.firm.extra_at(site)
	return {"start_day": extra["day"], "ip": extra["ip"]}
