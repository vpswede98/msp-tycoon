class_name PlaceDeviceCommand
extends NetCommand
## Unpack an order that has arrived and put the device where it is used. From then on
## its ports can take cables. A shelf is put up on the wall. What was bought for another place is
## put there, next to what it has. SwapDeviceCommand puts it instead of something.

var order_id: int = -1


func _init(id: int = -1) -> void:
	order_id = id


func type_name() -> String:
	return "place_device"


func to_dict() -> Dictionary:
	return {"type": type_name(), "order_id": order_id}


func read(data: Dictionary) -> void:
	order_id = int(data.get("order_id", -1))


## Whether an order has come, and still lies in its box.
static func check_unpacked(sim: NetworkSim, order_id: int) -> Dictionary:
	var order: Dictionary = sim.firm.order_info(order_id)
	if order.is_empty():
		return refuse("UNKNOWN_ORDER", sim.error_text("UNKNOWN_ORDER"))
	var values: Dictionary = {"name": sim.firm.said(str(order["item"]))}
	match str(order["state"]):
		"ordered":
			values["date"] = str(GameDate.of(int(order["arrive_day"]))["text"])
			return refuse("NOT_ARRIVED", sim.error_text("ORDER_NOT_ARRIVED", values))
		"placed":
			return refuse("ALREADY_PLACED", sim.error_text("ORDER_ALREADY_PLACED", values))
		"broken":
			return refuse("ALREADY_RETURNED", sim.error_text("ORDER_BROKEN", values))
		"returned":
			return refuse("ALREADY_RETURNED", sim.error_text("ORDER_RETURNED", values))
	return accept()


func validate(sim: NetworkSim) -> Dictionary:
	var found: Dictionary = check_unpacked(sim, order_id)
	var order: Dictionary = sim.firm.order_info(order_id)
	if not bool(found["ok"]):
		return found
	if str(sim.firm.item_info(str(order["item"])).get("kind", "")) == "disk":
		return refuse("GOES_INSIDE", sim.error_text("DISK_GOES_IN", {"name": sim.firm.said(str(order["item"]))}))
	if order.has("site"):
		var use: Dictionary = Sites.takes(sim, str(order["site"]), str(order["item"]))
		if use.has("for"):
			# There is no room for it beside the old one.
			return refuse("TAKES_A_PLACE", sim.error_text("GOES_IN_ITS_PLACE", {"name": sim.firm.said(str(order["item"])), "device": sim.device_name(str(use["instead_of"]))}))
		var full: String = Sites.taken_by(sim, str(order["site"]), str(order["item"]))
		return found if full == "" else refuse("NO_ROOM", sim.error_text("POST_FULL", {"name": sim.firm.said(str(order["item"])), "device": sim.device_name(full)}))
	var values: Dictionary = {"name": sim.firm.said(str(order["item"]))}
	if str(sim.firm.item_info(str(order["item"])).get("kind", "")) == "part":
		return refuse("GOES_INSIDE", sim.error_text("PART_GOES_INSIDE", values))
	if str(sim.firm.item_info(str(order["item"])).get("kind", "")) == "net":
		return refuse("GOES_INSIDE", sim.error_text("NET_GOES_IN_STOP", values))
	if sim.is_replaced(str(order["item"])):
		values["new"] = sim.device_name(sim.device_for_order(order_id))
		return refuse("PLACE_TAKEN", sim.error_text("PLACE_TAKEN", values))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.place_order(order_id)
	var device: String = sim.device_for_order(order_id)
	var order: Dictionary = sim.firm.order_info(order_id)
	if sim.place == MillWork.MILL:
		# Whoever has put a thing up knows where it is.
		for id: String in Sites.devices_of(sim, order_id).filter(sim.is_present):
			sim.firm.mill.note("looked", id)
	return {"device_id": device if not device.is_empty() else str(order["item"])}
