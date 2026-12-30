class_name DictateRuleCommand
extends NetCommand
## Tell Jocke on the phone, from the new office, what a rule in the garage's router should say. He types in
## exactly that: a new rule at the bottom of the list, or the rule with `rule_id` written over. What may be
## typed is checked as in AddRuleCommand and ChangeRuleCommand.
## The reply has "rule_id" and "rule", what he reads back, and "text" when a rule is never reached.

const ROUTER := "router5"

var rule: Dictionary = {}
var rule_id: int = -1


func _init(rule_value: Dictionary = {}, rule_id_value: int = -1) -> void:
	rule = FirewallRule.tidy(rule_value)
	rule_id = rule_id_value


func type_name() -> String:
	return "dictate_rule"


func to_dict() -> Dictionary:
	return {"type": type_name(), "rule": rule.duplicate(), "rule_id": rule_id}


func read(data: Dictionary) -> void:
	rule = FirewallRule.tidy(data["rule"] as Dictionary if data.get("rule", null) is Dictionary else {})
	rule_id = FirewallRule.whole(data.get("rule_id", -1))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != OutWork.OFFICE or not sim.firm.office.has_come_to(OfficeStep.ONLINE):
		return refuse("NOT_THERE", sim.error_text("DICTATE_FROM_OFFICE"))
	if not GuideSites.can_dictate(sim.get_state()):
		return refuse("NOBODY", sim.error_text("JOCKE_NOT_THERE"))
	if sim.device_kind(ROUTER) != "nat_router" or not sim.is_present(ROUTER):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(ROUTER)}))
	if rule_id != -1 and sim.rule_place(ROUTER, rule_id) < 0:
		return refuse("UNKNOWN_RULE", sim.error_text("UNKNOWN_RULE"))
	return sim.check_rule(ROUTER, rule, rule_id)


func apply(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = sim.add_rule(ROUTER, rule) if rule_id == -1 else sim.change_rule(ROUTER, rule_id, rule)
	if rule_id != -1:
		out["rule_id"] = rule_id
	out["rule"] = rule.duplicate()
	return out
