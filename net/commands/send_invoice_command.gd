class_name SendInvoiceCommand
extends NetCommand
## Send a customer their first invoice, with a line of the player's own on it if they like.
## They pay it some days later, and after that every month.

var customer_id: String = Customers.MICKE
var note: String = ""


func _init(customer: String = Customers.MICKE, note_text: String = "") -> void:
	customer_id = customer.strip_edges()
	note = note_text.strip_edges()


func type_name() -> String:
	return "send_invoice"


func to_dict() -> Dictionary:
	return {"type": type_name(), "customer_id": customer_id, "note": note}


func read(data: Dictionary) -> void:
	customer_id = str(data.get("customer_id", Customers.MICKE)).strip_edges()
	note = str(data.get("note", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var customers: Customers = sim.firm.customers
	if not customers.has(customer_id):
		return refuse("UNKNOWN_CUSTOMER", sim.error_text("UNKNOWN_CUSTOMER"), "customer")
	var sent: Dictionary = customers.invoice(customer_id)
	if not sent.is_empty():
		return refuse("ALREADY_SENT", sim.error_text("INVOICE_SENT", {"number": sent["id"], "date": GameDate.of(int(sent["sent_day"]))["text"]}))
	if not customers.has_come_to("reached", customer_id):
		var key: String = "INVOICE_NOT_REACHED" if customer_id == Customers.MICKE else "INVOICE_NOT_THROUGH"
		return refuse("NOT_REACHED", sim.error_text(key, {"customer": customers.called(customer_id)}))
	if customers.firm_name.is_empty():
		return refuse("NO_FIRM_NAME", sim.error_text("INVOICE_NO_NAME"))
	if note.length() > sim.firm.invoice_note_max() or note != note.strip_escapes():
		return refuse("BAD_NOTE", sim.error_text("INVOICE_NOTE", {"max": sim.firm.invoice_note_max(), "count": note.length()}), "note")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return {"invoice_id": sim.send_invoice(customer_id, note)}
