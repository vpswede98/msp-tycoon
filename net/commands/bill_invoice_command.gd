class_name BillInvoiceCommand
extends NetCommand
## The first invoice that Tomas writes himself, on one of ours: who it is for, what for, the hours and the price from his pad, and in how many days it is to be paid. See BillBag.

var to: String = ""
var what: String = ""
var hours: int = 0
var each: int = 0
var days: int = 0


func _init(to_value: String = "", what_value: String = "", hours_value: int = 0, each_value: int = 0, days_value: int = 0) -> void:
	to = to_value.strip_edges()
	what = what_value.strip_edges()
	hours = hours_value
	each = each_value
	days = days_value


func type_name() -> String:
	return "bill_invoice"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "to": to, "what": what, "hours": hours, "each": each, "days": days}


func read(data: Dictionary) -> void:
	to = str(data.get("to", "")).strip_edges()
	what = str(data.get("what", "")).strip_edges()
	hours = int(data.get("hours", 0))
	each = int(data.get("each", 0))
	days = int(data.get("days", 0))


func validate(sim: NetworkSim) -> Dictionary:
	return BillBag.check_invoice(sim, to, what, hours, each, days)


func apply(sim: NetworkSim) -> Dictionary:
	return BillBag.write_invoice(sim, days)
