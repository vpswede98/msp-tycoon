class_name BillBagCommand
extends NetCommand
## One thing done at the table with the bag: "sit", "open", "keep", "lay", "say" or "owe". `with` is the letter or the line, and `pile` where it is laid. The reply has "says",
## what he says. See BillBag.

var what: String = ""
var with: String = ""
var pile: String = ""


func _init(what_value: String = "", with_value: String = "", pile_value: String = "") -> void:
	what = what_value.strip_edges()
	with = with_value.strip_edges()
	pile = pile_value.strip_edges()


func type_name() -> String:
	return "bill_bag"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "what": what, "with": with, "pile": pile}


func read(data: Dictionary) -> void:
	what = str(data.get("what", "")).strip_edges()
	with = str(data.get("with", "")).strip_edges()
	pile = str(data.get("pile", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return BillBag.check(sim, what, with, pile)


func apply(sim: NetworkSim) -> Dictionary:
	return BillBag.does(sim, what, with, pile)
