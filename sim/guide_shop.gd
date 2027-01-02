class_name GuideShop
extends RefCounted
## What is next on the day at Barometerboden, worked out from what is not as Sixten Lagerlund wants it: see ShopEnd.faults(). It says what is missing and at which end of
## the telephone it is done, and never that there is only one way. The words are with those of GuideSites, in data/site_steps.json, and "guide" in data/shop_day_words.json.

const STEPS: PackedStringArray = ["shop_go", "shop_machines", "shop_ways", "shop_names", "shop_move", "shop_notice", "shop_leave"]
const ABOUT: Dictionary[String, String] = {"no_machine": "shop_machines", "machine_off": "shop_machines", "small": "shop_machines", "name": "shop_names", "shop": "shop_ways",
		"list": "shop_ways", "list_open": "shop_ways", "apart": "shop_ways", "apart_pc": "shop_ways", "notice": "shop_notice"}
## The reality note that belongs to a step.
const NOTES: Dictionary[String, String] = {"shop_machines": "server_space", "shop_ways": "second_address", "shop_names": "name_memory", "shop_move": "car_or_line", "shop_notice": "watching"}
## What is done under the packing table and nowhere else. The names can be changed from both ends.
const AT_THE_TABLE: PackedStringArray = ["files", "orders", "order", "twice", "printer", "computer"]


static func of(state: Dictionary) -> Dictionary:
	return GuideSpring.of(state).get("shop_day", {}) as Dictionary


static func is_today(state: Dictionary) -> bool:
	return bool(of(state).get("is_today", false))


static func is_there(state: Dictionary) -> bool:
	return is_today(state) and str(state["place"]["at"]) == ShopDay.SITE


static func step(state: Dictionary) -> String:
	if not is_today(state):
		return ""
	var its: Dictionary = of(state)
	if (its["faults"] as Array).is_empty():
		return "shop_leave"
	if not bool(its["begun"]) and str(its["end"]) == ShopDay.OURS:
		return "shop_go"
	return str(ABOUT.get(_first(its), "shop_move"))


static func _first(its: Dictionary) -> String:
	return str((its["faults"] as Array)[0]["id"]) if not (its["faults"] as Array).is_empty() else ""


static func values(state: Dictionary) -> Dictionary:
	var its: Dictionary = of(state)
	if not is_today(state):
		return {}
	var texts: Dictionary = ShopDay.words("guide")
	var with: String = str(its["with"])
	var called: String = str(Staff.info(with)["called"]) if with != "" else ""
	var fault: String = _first(its)
	var is_ours: bool = str(its["end"]) == ShopDay.OURS
	var is_theirs: bool = AT_THE_TABLE.has(fault)
	var there: String = called if str(its["other"]) == ShopDay.TABLE else str(texts["him"])
	var how: String = ""
	if fault == "":
		how = str(texts["done_ours" if is_ours else "done_table"])
	elif is_ours and is_theirs:
		how = str(texts["ask_there"]).format({"who": there})
	elif is_ours or fault in ["notice", "name"] or is_theirs:
		how = str(texts["here"].get(fault, ""))
		if texts["here"].get(fault, "") is Dictionary:
			how = str(texts["here"][fault][str(its["end"])])
	else:
		how = str(texts["ask_ours"]).format({"who": called}) if with != "" else str(texts["drive_back"])
	how = how.format({"packing": its["packing"]})
	var addresses: Array = its["ours"]
	return {"shop_fault": str((its["faults"] as Array)[0]["text"]) if fault != "" else "", "shop_how": how, "shop_with": str(texts["with" if with != "" else "alone"]).format({"who": called}),
			"shop_way": str(texts["way" if with != "" else "way_alone"]).format({"who": called}), "shop_sizes": _sizes(), "shop_packing": str(its["packing"]),
			"shop_ours": "\n".join(PackedStringArray(addresses)), "shop_nth": str(texts["again" if int(its["nth"]) > 1 else "first"])}


## How big the three have to be, for the yellow note.
static func _sizes() -> String:
	var lines: PackedStringArray = []
	for owner: String in ShopDay.OWNERS:
		var size: Dictionary = ShopDay.value("machines")[owner]
		lines.append("%s\n%d MB, %d GB" % [ShopDay.words("owners")[owner], int(size["memory"]), int(size["disk"])])
	return "\n".join(lines)


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if not is_today(state):
		return {"kind": "none"}  # the day has just ended, and the card still has its last step
	var its: Dictionary = of(state)
	var fault: String = _first(its)
	if str(its["end"]) == ShopDay.TABLE:
		return {"kind": "person", "who": ShopDay.SIXTEN} if step_id in ["shop_leave", "shop_notice"] else {"kind": "none"}
	if step_id == "shop_go":
		return {"kind": "map", "place": ShopDay.SITE}
	if AT_THE_TABLE.has(fault) or step_id in ["shop_notice", "shop_leave"] or fault == "closed":
		return {"kind": "thing", "thing": "phone"}
	return {"kind": "none"}
