class_name OrderItemCommand
extends NetCommand
## Phone the shop and order one line from the price list. It is paid for now and
## arrives the next day the shop drives out, or the same evening. The firm keeps one of each kind at most, and some things are only
## for sale once somebody needs them. `site` is where it is driven: the garage when nothing is said, the
## clinic or the sawmill while the job there is going on, or premises of our own.

var item_id: String = ""
var site: String = NetworkSim.GARAGE


func _init(item: String = "", site_value: String = NetworkSim.GARAGE) -> void:
	item_id = item
	site = site_value.strip_edges()


func type_name() -> String:
	return "order_item"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "item_id": item_id}
	if site != NetworkSim.GARAGE:
		out["site"] = site
	return out


func read(data: Dictionary) -> void:
	item_id = str(data.get("item_id", ""))
	site = str(data.get("site", NetworkSim.GARAGE)).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var item: Dictionary = sim.firm.item_info(item_id)
	if item_id == "r5_attic" and site == OutWork.CLINIC and Care.may_bring(sim.firm):
		# Our own old one goes along, if it is still ours to take.
		return _check_site(sim, item) if Sites.has_old_router(sim) else refuse("NOT_WANTED", sim.error_text("UNKNOWN_ITEM", {"item": str(item["name"])}), "item")
	if item.is_empty() or item.has("sold_by"):
		return refuse("UNKNOWN_ITEM", sim.error_text("UNKNOWN_ITEM", {"item": item_id}), "item")
	if not sim.firm.is_wanted(item):
		var why: Dictionary = {"part": "NOT_WANTED_PART", "shelf": "NOT_WANTED_SHELF", "net": "NOT_WANTED_NET"}
		return refuse("NOT_WANTED", sim.error_text(str(why.get(str(item.get("kind", "")), "UNKNOWN_ITEM")), {"item": str(item["name"])}), "item")
	if Roofs.is_for_the_roof(item_id):
		return Roofs.check_order(sim, item_id, site)
	if site != NetworkSim.GARAGE:
		return _check_site(sim, item)
	if item.has("only"):
		return refuse("NO_USE", sim.error_text("ORDER_ONLY_THERE", {"place": Sites.called(sim, str(item["only"]))}), "item")
	var group: String = str(item.get("group", ""))
	var owned: int = sim.firm.owned_order(group)
	if owned >= 0:
		var key: String = "ALREADY_OWNED_ROUTER" if group == "router" else "ALREADY_OWNED_SWITCH"
		if item.has("kind"):
			key = "ALREADY_OWNED_OTHER"
		elif group == Hosting.SECOND:
			key = "ALREADY_OWNED_SERVER"
		return refuse("ALREADY_OWNED", sim.error_text(key, {"name": str(item.get("said", sim.firm.order_info(owned)["name"]))}), "item")
	if sim.is_replaced(item_id):
		var new: String = sim.device_name(str(item["device"]))
		return refuse("ALREADY_OWNED", sim.error_text("PLACE_TAKEN", {"new": new, "name": str(item["name"])}), "item")
	return accept()


## Only what there is a use for in that place, and one of each.
func _check_site(sim: NetworkSim, item: Dictionary) -> Dictionary:
	if not Sites.is_known(sim, site) or not (Sites.is_ours(sim, site) or (site == OutWork.CLINIC and (sim.firm.clinic.state == ClinicJob.AGREED or Care.may_bring(sim.firm))) or (site == MillWork.MILL and sim.firm.mill.wants_parts()) or site == SchoolDay.SITE):
		return refuse("NOT_OURS", sim.error_text("ORDER_NOT_THERE"), "site")
	var values: Dictionary = {"name": str(item["name"]), "place": Sites.called(sim, site)}
	var takes: Dictionary = Sites.takes(sim, site, item_id)
	if takes.is_empty() or (takes.has("for") and not sim.is_present(str(takes["instead_of"]))):
		return refuse("NO_USE", sim.error_text("ORDER_NO_USE_OFFICE" if site == OutWork.OFFICE else "ORDER_NO_USE", values), "item")
	if site == OutWork.OFFICE and item.has("model") and sim.is_present(str(takes["device"])) and sim.dev(str(takes["device"])).model != str(item["model"]):
		return refuse("ALREADY_OWNED", sim.error_text("ORDER_ONE_THERE", values), "item")
	for order: Dictionary in sim.firm.snapshot()["orders"]:
		if str(order["state"]) == "broken" or MillStorm.is_dead(sim, order):
			continue
		if str(order.get("site", "")) == site and str(order["state"]) != "returned" and str(Sites.takes(sim, site, str(order["item"])).get("device", "")) == str(takes["device"]):
			return refuse("ALREADY_OWNED", sim.error_text("ORDER_ONE_THERE", values), "item")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if item_id == "r5_attic":
		return {"order_id": Sites.bring_old_router(sim, site), "lent": 0, "arrive_day": sim.firm.day}
	var out: Dictionary = sim.order_item(item_id, site)
	if site == OutWork.CLINIC and sim.firm.clinic.state == ClinicJob.AGREED:
		sim.firm.clinic.visit_day = OutWork.job_day(sim.firm)
	return out
