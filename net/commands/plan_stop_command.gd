class_name PlanStopCommand
extends NetCommand
## Stop the server to put in parts, to change the switch and the router, or to move it to the wall: at once, or tonight when the
## customers are asleep. `told` says whether they have been told first.
##
## With `by_hand` the player does the work: at once, or by staying until 23:00. The stop is then open
## until DoStopCommand has been given and the server runs again. The network is never done that way.

var what: Array = []
var when: String = ""
var told: bool = false
var by_hand: bool = false


func _init(what_value: Array = [], when_value: String = "", told_value: bool = false, by_hand_value: bool = false) -> void:
	what = what_value.duplicate()
	when = when_value.strip_edges()
	told = told_value
	by_hand = by_hand_value


func type_name() -> String:
	return "plan_stop"


func to_dict() -> Dictionary:
	return {"type": type_name(), "what": what.duplicate(), "when": when, "told": told, "by_hand": by_hand}


func read(data: Dictionary) -> void:
	what = (data["what"] as Array).duplicate() if data.get("what", null) is Array else []
	when = str(data.get("when", "")).strip_edges()
	told = bool(data.get("told", false))
	by_hand = bool(data.get("by_hand", false))


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.is_present(NetworkSim.SERVER):
		return refuse("SERVER_NOT_HERE", sim.error_text("SERVER_NOT_HERE"))
	if not sim.firm.upkeep.stop.is_empty():
		return refuse("STOP_PLANNED", sim.error_text("STOP_PLANNED"))
	if not when in [Upkeep.NOW, Upkeep.TONIGHT]:
		return refuse("BAD_WHEN", sim.error_text("STOP_BAD_WHEN"), "when")
	if what.is_empty():
		return refuse("BAD_WHAT", sim.error_text("STOP_NOTHING"), "what")
	if what.has(Upkeep.MOVE):
		if what.size() > 1:
			return refuse("BAD_WHAT", sim.error_text("STOP_MOVE_ALONE"), "what")
		return _check_move(sim)
	for index: int in what.size():
		if str(what[index]) == NetStep.STOP and what.find(what[index]) == index:
			continue
		if str(sim.firm.item_info(str(what[index])).get("kind", "")) != "part" or what.find(what[index]) != index:
			return refuse("BAD_WHAT", sim.error_text("STOP_BAD_WHAT"), "what")
	if by_hand and what.has(NetStep.STOP):
		return refuse("BAD_WHAT", sim.error_text("STOP_BAD_WHAT"), "what")
	var goes_in: Array[String] = []
	for raw: Variant in what:
		if str(raw) != NetStep.STOP:
			goes_in.append(str(raw))
			continue
		if sim.firm.net.is_fitted() and not sim.firm.net_items().any(func(item_id: String) -> bool:
				return str(sim.firm.order_info(sim.firm.owned_order(str(sim.firm.item_info(item_id)["group"]))).get("state", "")) != "placed"):
			return refuse("ALREADY_FITTED", sim.error_text("STOP_NET_FITTED"), "what")
		for item_id: String in sim.firm.net_items():
			goes_in.append(str(item_id))
	for part: String in goes_in:
		var order: Dictionary = sim.firm.order_info(sim.firm.owned_order(str(sim.firm.item_info(part)["group"])))
		var values: Dictionary = {"name": sim.firm.said(part)}
		match str(order.get("state", "")):
			"":
				return refuse("NOT_HERE", sim.error_text("STOP_NOT_HERE", values), "what")
			"ordered":
				values["date"] = str(GameDate.of(int(order["arrive_day"]))["text"])
				return refuse("NOT_ARRIVED", sim.error_text("ORDER_NOT_ARRIVED", values), "what")
			"placed":
				return refuse("ALREADY_FITTED", sim.error_text("STOP_FITTED"), "what")
	return accept()


func _check_move(sim: NetworkSim) -> Dictionary:
	match sim.firm.upkeep.move_state:
		"shelf_up":
			return accept()
		"done":
			return refuse("ALREADY_MOVED", sim.error_text("STOP_MOVED"), "what")
	return refuse("NO_SHELF", sim.error_text("STOP_NO_SHELF"), "what")


func apply(sim: NetworkSim) -> Dictionary:
	if by_hand:
		# After 23:00 there is no other time than tonight.
		sim.open_stop(what, Upkeep.TONIGHT if sim.firm.clock >= sim.firm.night() else when, told)
		return {"stop": sim.firm.upkeep.stop.duplicate(true), "events": []}
	if when == Upkeep.TONIGHT:
		sim.firm.upkeep.stop = {"what": what.duplicate(), "when": when, "told": told}
		return {"stop": sim.firm.upkeep.stop.duplicate(true), "events": []}
	var events: Array[Dictionary] = sim.run_stop(what, when, told)
	return {"stop": sim.firm.upkeep.stops[-1].duplicate(true), "events": events}
