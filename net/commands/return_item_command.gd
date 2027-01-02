class_name ReturnItemCommand
extends NetCommand
## Send an order back to the shop for the whole price. Only something that has arrived,
## within the shop's return time, with no cable plugged into it, and no machines on it when it is a server.

var order_id: int = -1


func _init(id: int = -1) -> void:
	order_id = id


func type_name() -> String:
	return "return_item"


func to_dict() -> Dictionary:
	return {"type": type_name(), "order_id": order_id}


func read(data: Dictionary) -> void:
	order_id = int(data.get("order_id", -1))


func validate(sim: NetworkSim) -> Dictionary:
	var order: Dictionary = sim.firm.order_info(order_id)
	if order.is_empty():
		return refuse("UNKNOWN_ORDER", sim.error_text("UNKNOWN_ORDER"))
	var values: Dictionary = {"name": sim.firm.said(str(order["item"]))}
	match str(order["state"]):
		"ordered":
			values["date"] = str(GameDate.of(int(order["arrive_day"]))["text"])
			return refuse("NOT_ARRIVED", sim.error_text("ORDER_NOT_ARRIVED", values))
		"broken":
			return refuse("NO_RETURN", sim.error_text("NO_RETURN_DEAD", values))
		"returned":
			return refuse("ALREADY_RETURNED", sim.error_text("ORDER_RETURNED", values))
	var kind: String = str(sim.firm.item_info(str(order["item"])).get("kind", ""))
	if not kind.is_empty() and str(order["state"]) == "placed":
		var why: Dictionary = {"part": "NO_RETURN_PART", "shelf": "NO_RETURN_SHELF", "net": "NO_RETURN_NET"}
		return refuse("NO_RETURN", sim.error_text(str(why[kind]) if not order.has("site") else "NO_RETURN_SITE", values))
	if MillStorm.is_dead(sim, order):
		return refuse("NO_RETURN", sim.error_text("NO_RETURN_DEAD", values))
	if sim.firm.mill.is_billed(order_id):
		return refuse("NO_RETURN", sim.error_text("NO_RETURN_BILLED", values))
	# The fibre is two boxes and the drum is a cable over a yard: once they are up, they stay.
	if str(order["state"]) == "placed" and order.has("site"):
		var takes: Dictionary = Sites.takes(sim, str(order["site"]), str(order["item"]))
		if takes.has("also") or takes.has("cable") or (str(order["site"]) == MillWork.MILL and str(order["device"]) != str(takes["device"])):
			return refuse("NO_RETURN", sim.error_text("NO_RETURN_SITE", values))
	if (sim.firm.upkeep.stop.get("what", []) as Array).has(NetStep.STOP if kind == "net" else str(order["item"])):
		return refuse("STOP_PLANNED", sim.error_text("RETURN_STOP_PLANNED", values))
	if str(sim.firm.item_info(str(order["item"])).get("sold_by", "")) == "us":
		return refuse("NO_RETURN", sim.error_text("NO_RETURN_OURS", values))
	if bool(sim.firm.item_info(str(order["item"])).get("no_return", false)):
		return refuse("NO_RETURN", sim.error_text("NO_RETURN", values))
	if sim.firm.day > int(order["return_until"]):
		values["date"] = str(GameDate.of(int(order["return_until"]))["text"])
		return refuse("TOO_LATE", sim.error_text("RETURN_TOO_LATE", values))
	# Before the cables: without them its page cannot be opened, and the machines are deleted there.
	var device_id: String = str(sim.firm.item_info(str(order["item"])).get("device", ""))
	if str(order["state"]) == "placed" and Hosting.NICS.has(device_id) and not sim.hosting.machines(device_id).is_empty():
		return refuse("HAS_MACHINES", sim.error_text("RETURN_HAS_MACHINES", values))
	if str(order["state"]) == "placed" and (order.has("site") or not sim.is_replaced(str(order["item"]))) and not Sites.has_made_way(sim, order) and sim.device_in_use(sim.device_for_order(order_id)):
		return refuse("HAS_CABLE", sim.error_text("RETURN_HAS_CABLE", values))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.return_order(order_id)
	return {}
