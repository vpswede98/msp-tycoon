class_name MoveRuleCommand
extends NetCommand
## Move a rule in the router's firewall list one step, -1 for up and 1 for down. The first
## rule that fits decides, so the order matters. The reply has "text" when the move means
## that a rule is never reached.

var device_id: String = ""
var rule_id: int = -1
var step: int = 0


func _init(device_id_value: String = "", rule_id_value: int = -1, step_value: int = 0) -> void:
	device_id = device_id_value.strip_edges()
	rule_id = rule_id_value
	step = step_value


func type_name() -> String:
	return "move_rule"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "rule_id": rule_id, "step": step}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	rule_id = FirewallRule.whole(data.get("rule_id", -1))
	var asked: Variant = data.get("step", 0)
	# What is not a number is no step at all, so that it is refused and not taken for "up".
	step = FirewallRule.whole(asked) if (asked is int or asked is float) and float(asked) in [-1.0, 1.0] else 0


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	var place: int = sim.rule_place(device_id, rule_id)
	if place < 0:
		return refuse("UNKNOWN_RULE", sim.error_text("UNKNOWN_RULE"))
	if not step in [-1, 1]:
		return refuse("BAD_STEP", sim.error_text("RULE_BAD_STEP"), "step")
	if place + step < 0:
		return refuse("AT_THE_END", sim.error_text("RULE_AT_TOP"), "step")
	if place + step >= sim.rule_count(device_id):
		return refuse("AT_THE_END", sim.error_text("RULE_AT_BOTTOM"), "step")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return sim.move_rule(device_id, rule_id, step)
