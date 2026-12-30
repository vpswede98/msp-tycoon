class_name BuyForStaffCommand
extends NetCommand
## Buy something for whoever works here: see "things" in data/staff.json. It is paid at once and is there at once.

var item: String = ""


func _init(item_value: String = "") -> void:
	item = item_value.strip_edges()


func type_name() -> String:
	return "buy_for_staff"


func to_dict() -> Dictionary:
	return {"type": type_name(), "item": item}


func read(data: Dictionary) -> void:
	item = str(data.get("item", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.staff.works_here() or not (Staff.file()["things"] as Dictionary).has(item):
		return refuse("NOT_NOW", sim.error_text("NOBODY_TO_BUY_FOR"), "item")
	if sim.firm.staff.things.has(item):
		return refuse("ALREADY_OWNED", sim.error_text("STAFF_HAS_IT"), "item")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var thing: Dictionary = (Staff.file()["things"] as Dictionary)[item]
	sim.firm.staff.things.append(item)
	return {"lent": sim.firm._pay(int(thing["price"]), str(thing["name"]), Firm.ONCE)}
