class_name BillWayCommand
extends NetCommand
## Do something about a bill that is not paid, from the paper on the hook: "reminder", "slices" or "let_go". The reply has "text" and "says". See Bill.

var way: String = ""


func _init(way_value: String = "") -> void:
	way = way_value.strip_edges()


func type_name() -> String:
	return "bill_way"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "way": way}


func read(data: Dictionary) -> void:
	way = str(data.get("way", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return Bill.check_way(sim, way)


func apply(sim: NetworkSim) -> Dictionary:
	return Bill.take_way(sim, way)
