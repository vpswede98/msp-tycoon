class_name AnswerCustomerCommand
extends NetCommand
## Say yes to a customer who has written. They write back some minutes later, and can be asked to try
## from then on.

var customer_id: String = ""


func _init(customer: String = "") -> void:
	customer_id = customer.strip_edges()


func type_name() -> String:
	return "answer_customer"


func to_dict() -> Dictionary:
	return {"type": type_name(), "customer_id": customer_id}


func read(data: Dictionary) -> void:
	customer_id = str(data.get("customer_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var known: Dictionary = AskCustomerCommand.check_written(sim, customer_id)
	if not bool(known["ok"]):
		return known
	if sim.firm.customers.is_answered(customer_id):
		return refuse("ALREADY_ANSWERED", sim.error_text("ALREADY_ANSWERED", {"customer": sim.firm.customers.called(customer_id)}), "customer")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.answer(customer_id)
	var person: Dictionary = sim.firm.customers.of(customer_id)
	return {"answered_at": person["answered_at"], "reply_at": person["reply_at"]}
