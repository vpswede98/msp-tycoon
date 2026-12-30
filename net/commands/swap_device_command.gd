class_name SwapDeviceCommand
extends NetCommand
## Put a new box where an old one stands. The cables go back in the ports they had, and the
## settings are read over. At the sawmill it goes in place of what lightning broke, and nothing can be read out of that.
## The reply holds "device_id".

var order_id: int = -1


func _init(order_id_value: int = -1) -> void:
	order_id = order_id_value


func type_name() -> String:
	return "swap_device"


func to_dict() -> Dictionary:
	return {"type": type_name(), "order_id": order_id}


func read(data: Dictionary) -> void:
	order_id = int(data.get("order_id", -1))


func validate(sim: NetworkSim) -> Dictionary:
	var found: Dictionary = PlaceDeviceCommand.check_unpacked(sim, order_id)
	if not bool(found["ok"]):
		return found
	var order: Dictionary = sim.firm.order_info(order_id)
	var values: Dictionary = {"name": sim.firm.said(str(order["item"]))}
	if not order.has("site"):
		return refuse("GOES_INSIDE", sim.error_text("NET_GOES_IN_STOP", values)) if str(sim.firm.item_info(str(order["item"])).get("kind", "")) == "net" \
				else refuse("NOTHING_TO_SWAP", sim.error_text("NOTHING_TO_SWAP", values))
	if str(order["site"]) == MillWork.MILL:
		return accept() if MillStorm.place_for(sim, str(order["item"])) != "" else refuse("NOTHING_TO_SWAP", sim.error_text("NOTHING_TO_SWAP", values))
	if not sim.is_present(str(Sites.takes(sim, str(order["site"]), str(order["item"])).get("instead_of", ""))):
		return refuse("NOTHING_TO_SWAP", sim.error_text("NOTHING_TO_SWAP", values))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return {"device_id": Sites.swap(sim, order_id)}
