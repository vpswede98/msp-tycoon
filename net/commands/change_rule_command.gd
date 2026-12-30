class_name ChangeRuleCommand
extends NetCommand
## Write a new rule over one in the router's firewall list. It keeps its place and its id.
## The reply has "text" when the change means that a rule is never reached.

var device_id: String = ""
var rule_id: int = -1
var rule: Dictionary = {}


func _init(device_id_value: String = "", rule_id_value: int = -1, rule_value: Dictionary = {}) -> void:
	device_id = device_id_value.strip_edges()
	rule_id = rule_id_value
	rule = FirewallRule.tidy(rule_value)


func type_name() -> String:
	return "change_rule"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "rule_id": rule_id, "rule": rule.duplicate()}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	rule_id = FirewallRule.whole(data.get("rule_id", -1))
	rule = FirewallRule.tidy(data["rule"] as Dictionary if data.get("rule", null) is Dictionary else {})


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	if sim.rule_place(device_id, rule_id) < 0:
		return refuse("UNKNOWN_RULE", sim.error_text("UNKNOWN_RULE"))
	return sim.check_rule(device_id, rule, rule_id)


func apply(sim: NetworkSim) -> Dictionary:
	return sim.change_rule(device_id, rule_id, rule)
