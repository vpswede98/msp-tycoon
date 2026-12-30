class_name RemoveRuleCommand
extends NetCommand
## Take a rule out of the router's firewall list.

var device_id: String = ""
var rule_id: int = -1


func _init(device_id_value: String = "", rule_id_value: int = -1) -> void:
	device_id = device_id_value.strip_edges()
	rule_id = rule_id_value


func type_name() -> String:
	return "remove_rule"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "rule_id": rule_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	rule_id = FirewallRule.whole(data.get("rule_id", -1))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	if sim.rule_place(device_id, rule_id) < 0:
		return refuse("UNKNOWN_RULE", sim.error_text("UNKNOWN_RULE"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.remove_rule(device_id, rule_id)
	return {}
