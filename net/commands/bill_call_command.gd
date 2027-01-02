class_name BillCallCommand
extends NetCommand
## Call somebody about the bills, or pick up when they call, and say one thing. `line` is "" for the first word. The reply has "says", and "over" when they have hung up.
## Who can be called, and what there is to say, is in the state under "spring", "bill" and "calls". See Bill.

var who: String = ""
var line: String = ""


func _init(who_value: String = "", line_value: String = "") -> void:
	who = who_value.strip_edges()
	line = line_value.strip_edges()


func type_name() -> String:
	return "bill_call"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "who": who, "line": line}


func read(data: Dictionary) -> void:
	who = str(data.get("who", "")).strip_edges()
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return Bill.check_call(sim, who, line)


func apply(sim: NetworkSim) -> Dictionary:
	return Bill.call_them(sim, who, line)
