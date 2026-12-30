class_name AskCustomerCommand
extends NetCommand
## Ask a customer to try their machine from where they are, by name, one door after the
## other. Micke does it from his laptop while he is in the garage.

var customer_id: String = ""


func _init(customer: String = "") -> void:
	customer_id = customer.strip_edges()


func type_name() -> String:
	return "ask_customer"


func to_dict() -> Dictionary:
	return {"type": type_name(), "customer_id": customer_id}


func read(data: Dictionary) -> void:
	customer_id = str(data.get("customer_id", "")).strip_edges()


## Accept a customer who has said what they want, refuse anyone else.
static func check_written(sim: NetworkSim, customer: String) -> Dictionary:
	if not sim.firm.customers.has(customer):
		return refuse("UNKNOWN_CUSTOMER", sim.error_text("UNKNOWN_CUSTOMER"), "customer")
	if not sim.firm.customers.has_written(customer):
		return refuse("NOT_WRITTEN", sim.error_text("NOT_WRITTEN", {"customer": sim.firm.customers.called(customer)}), "customer")
	return accept()


## The same, and they have been told yes.
static func check_answered(sim: NetworkSim, customer: String) -> Dictionary:
	var known: Dictionary = check_written(sim, customer)
	if bool(known["ok"]) and not sim.firm.customers.is_answered(customer):
		return refuse("NOT_ANSWERED", sim.error_text("NOT_ANSWERED", {"customer": sim.firm.customers.called(customer)}), "customer")
	return known


func validate(sim: NetworkSim) -> Dictionary:
	if customer_id == Customers.MICKE:
		return AskMickeCommand.new().validate(sim)
	var known: Dictionary = check_answered(sim, customer_id)
	if not bool(known["ok"]):
		return known
	if int(sim.firm.customers.of(customer_id)["name_ip"]) < 0 and sim.internet_address() < 0:
		return refuse("NO_INTERNET_ADDRESS", sim.error_text("NO_INTERNET_ADDRESS"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return {"tries": sim.ask_customer(customer_id)}
