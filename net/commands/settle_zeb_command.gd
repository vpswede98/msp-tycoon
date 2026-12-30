class_name SettleZebCommand
extends NetCommand
## Say what Zeb gets for working here, or not now. An answer is given once. After "not now" he writes again, and that mail can be answered.

var deal: String = ""


func _init(deal_value: String = "") -> void:
	deal = deal_value.strip_edges()


func type_name() -> String:
	return "settle_zeb"


## What he does takes as long as it takes: see "minutes" in data/zeb.json.
func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "deal": deal}


func read(data: Dictionary) -> void:
	deal = str(data.get("deal", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.zeb.is_on():
		return refuse("NOT_NOW", sim.error_text("ZEB_NOT_ASKED"), "deal")
	if Zeb.offers(sim.firm.zeb).is_empty():
		return refuse("NOT_NOW", sim.error_text("ZEB_ANSWERED"), "deal")
	if not Zeb.offers(sim.firm.zeb).any(func(offer: Dictionary) -> bool: return str(offer["id"]) == deal):
		return refuse("NO_SUCH_DEAL", sim.error_text("ZEB_DEAL"), "deal")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return Zeb.settle(sim, deal)
