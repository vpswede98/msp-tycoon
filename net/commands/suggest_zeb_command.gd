class_name SuggestZebCommand
extends NetCommand
## Tell Zeb what to do. `sure` is the answer when he has asked whether he really should. See ZebCall.can_suggest().

var kind: String = ""
var from: String = ""
var to: String = ""
var sure: bool = false


func _init(kind_value: String = "", from_value: String = "", to_value: String = "", sure_value: bool = false) -> void:
	kind = kind_value.strip_edges()
	from = from_value.strip_edges()
	to = to_value.strip_edges()
	sure = sure_value


func type_name() -> String:
	return "suggest_zeb"


## What he does takes as long as it takes: see "minutes" in data/zeb.json.
func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "kind": kind, "from": from, "to": to, "sure": sure}


func read(data: Dictionary) -> void:
	kind = str(data.get("kind", "")).strip_edges()
	from = str(data.get("from", "")).strip_edges()
	to = str(data.get("to", "")).strip_edges()
	sure = bool(data.get("sure", false))


func validate(sim: NetworkSim) -> Dictionary:
	if not ZebCall.is_open(sim):
		return refuse("NO_CALL", sim.error_text("ZEB_NO_CALL"))
	for one: Dictionary in ZebCall.can_suggest(sim):
		if str(one["kind"]) == kind and str(one["from"]) == from and ((one["to"] as Array).has(to) or (to == "" and (one["to"] as Array).is_empty())):
			return accept()
	return refuse("CANNOT_SUGGEST", sim.error_text("ZEB_CANNOT_SUGGEST"), "from")


func apply(sim: NetworkSim) -> Dictionary:
	if kind == "unpack":
		return ZebCall.unpack(sim, from).merged({"asks": false})
	return ZebHands.suggest(sim, kind, from, to, sure)
