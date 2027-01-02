class_name ShopWorkCommand
extends NetCommand
## Work at something on the day at Barometerboden: `what` and `how` as in "works" of data/shop_day.json, and `by` for who does it: "you", "ours" for whoever is with us, or
## "sixten". What takes the player's time moves the clock. The reply is that of ShopWork.work().

var what: String = ""
var how: String = ""
var by: String = "you"


func _init(what_value: String = "", how_value: String = "", by_value: String = "you") -> void:
	what = what_value.strip_edges()
	how = how_value.strip_edges()
	by = by_value.strip_edges()


func type_name() -> String:
	return "shop_work"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "what": what, "how": how, "by": by}


func read(data: Dictionary) -> void:
	what = str(data.get("what", "")).strip_edges()
	how = str(data.get("how", "")).strip_edges()
	by = str(data.get("by", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return ShopWork.check(sim, what, how, by)


func apply(sim: NetworkSim) -> Dictionary:
	return ShopWork.work(sim, what, how, by)
