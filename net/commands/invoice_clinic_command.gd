class_name InvoiceClinicCommand
extends NetCommand
## Post the clinic's invoice: "visit" for the first evening, "job" for the work on the waiting room. The host works out
## the sum. The reply holds "invoice_id", "amount" and "due_day".

var kind: String = ""


func _init(kind_value: String = "") -> void:
	kind = kind_value.strip_edges()


func type_name() -> String:
	return "invoice_clinic"


func to_dict() -> Dictionary:
	return {"type": type_name(), "kind": kind}


func read(data: Dictionary) -> void:
	kind = str(data.get("kind", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var clinic: ClinicJob = sim.firm.clinic
	if not kind in ["visit", "job"]:
		return refuse("UNKNOWN_KIND", sim.error_text("NO_SUCH_INVOICE"), "kind")
	var sent: Dictionary = clinic.invoice(kind)
	if not sent.is_empty():
		return refuse("ALREADY_SENT", sim.error_text("INVOICE_SENT", {"number": sent["id"], "date": GameDate.of(int(sent["day"]))["text"]}))
	if kind == "visit" and clinic.state == ClinicJob.MENDED and not OutWork.has_asked(clinic):
		return refuse("TOMORROW", sim.error_text("INVOICE_TOMORROW"), "kind")
	if not OutWork.due_invoices(clinic).has(kind):
		return refuse("NOT_DONE", sim.error_text("CLINIC_NOT_DONE"), "kind")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return OutWork.send_invoice(sim, kind)
