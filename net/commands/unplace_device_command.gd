class_name UnplaceDeviceCommand
extends NetCommand
## Take out a box that was put in place at a customer's or in the premises, and put it back in its carton. Everything set
## on it is gone. One that took the place of an old one stays. One that is broken is thrown away, and the reply has "broken".

var order_id: int = -1


func _init(order_id_value: int = -1) -> void:
	order_id = order_id_value


func type_name() -> String:
	return "unplace_device"


func to_dict() -> Dictionary:
	return {"type": type_name(), "order_id": order_id}


func read(data: Dictionary) -> void:
	order_id = int(data.get("order_id", -1))


func validate(sim: NetworkSim) -> Dictionary:
	var order: Dictionary = sim.firm.order_info(order_id)
	if order.is_empty() or not order.has("site") or str(order["state"]) != "placed":
		return refuse("NOT_PLACED", sim.error_text("NOT_PUT_IN_PLACE"))
	var values: Dictionary = {"name": sim.firm.said(str(order["item"]))}
	if Sites.has_made_way(sim, order):
		return refuse("TOOK_A_PLACE", sim.error_text("REPLACED_THERE", {"name": values["name"], "new": sim.device_name(str(order["device"]))}))
	if (str(order["site"]) == MillWork.MILL and str(order["device"]) != str(Sites.takes(sim, str(order["site"]), str(order["item"]))["device"])) or str(order["device"]) == str(Sites.takes(sim, str(order["site"]), str(order["item"])).get("instead_of", "")):
		return refuse("TOOK_A_PLACE", sim.error_text("TOOK_A_PLACE", values))
	if bool(Sites.takes(sim, str(order["site"]), str(order["item"])).get("cable", false)):
		return refuse("TOOK_A_PLACE", sim.error_text("CABLE_STAYS", values))
	if Sites.devices_of(sim, order_id).any(sim.device_in_use):
		return refuse("HAS_CABLE", sim.error_text("RETURN_HAS_CABLE", values))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return {"broken": true} if sim.unplace_order(order_id) else {}
