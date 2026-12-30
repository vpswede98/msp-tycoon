class_name HearCustomerCommand
extends NetCommand
## Pick up the phone when a customer calls who has something for Zeb to do.

func type_name() -> String:
	return "hear_customer"


func validate(sim: NetworkSim) -> Dictionary:
	if not Zeb.customer_calls(sim.firm):
		return refuse("NOT_RINGING", sim.error_text("ZEB_NOT_RINGING"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.zeb.call["told"]["heard"] = "you"
	return {"text": "\n".join(PackedStringArray(Zeb.wants(sim.firm)["lines"]))}
