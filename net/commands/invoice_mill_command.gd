class_name InvoiceMillCommand
extends NetCommand
## Post the sawmill's invoice: the two hours, and the parts that stay there, or what the storm came to. The host works out the sum. The reply
## holds "invoice_id", "amount" and "due_day".

func type_name() -> String:
	return "invoice_mill"


func validate(sim: NetworkSim) -> Dictionary:
	var mill: MillJob = sim.firm.mill
	if MillWork.due(sim.firm).is_empty():
		if not mill.invoices.is_empty():
			return refuse("ALREADY_SENT", sim.error_text("INVOICE_SENT", {"number": mill.invoices[-1]["id"], "date": GameDate.of(int(mill.invoices[-1]["day"]))["text"]}))
		return refuse("NOT_DONE", sim.error_text("MILL_NOT_DONE"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return MillWork.send_invoice(sim)
