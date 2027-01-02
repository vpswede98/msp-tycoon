class_name WriteOfferCommand
extends NetCommand
## What it says on the paper beside the price: the ids of the lines, in order. The state has them under "spring", "pad" and "offer". See SpringPrice.

var says: Array = []


func _init(says_value: Array = []) -> void:
	says = says_value.duplicate()


func type_name() -> String:
	return "write_offer"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "says": says.duplicate()}


func read(data: Dictionary) -> void:
	says = (data["says"] as Array).duplicate() if data.get("says", null) is Array else []


func validate(sim: NetworkSim) -> Dictionary:
	return SpringPrice.check_offer(sim, says)


func apply(sim: NetworkSim) -> Dictionary:
	return SpringPrice.offer(sim, says)
