class_name AddRuleCommand
extends NetCommand
## Add a rule at the bottom of the router's firewall list: who may come in from the internet,
## on which port, and to which machine. The rule is written as in FirewallRule. Parts that are
## left out get the ordinary value: allow, from anyone, on the first address, the same port on the
## machine. The port itself has to be there: 0 for every port is never a guess.
## The reply has "rule_id", and "text" when a rule above it means that it is never reached.

var device_id: String = ""
var rule: Dictionary = {}


func _init(device_id_value: String = "", rule_value: Dictionary = {}) -> void:
	device_id = device_id_value.strip_edges()
	rule = FirewallRule.tidy(rule_value)


func type_name() -> String:
	return "add_rule"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "rule": rule.duplicate()}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	rule = FirewallRule.tidy(data["rule"] as Dictionary if data.get("rule", null) is Dictionary else {})


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	return sim.check_rule(device_id, rule)


func apply(sim: NetworkSim) -> Dictionary:
	return sim.add_rule(device_id, rule)
