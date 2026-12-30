class_name InvoiceCareCommand
extends NetCommand
## Invoice the clinic for something from these evenings: "visit", "copy" or "alone". The reply has "number", "amount" and "due_day".

var kind: String = ""


func _init(kind_value: String = "") -> void:
	kind = kind_value.strip_edges()


func type_name() -> String:
	return "invoice_care"


func to_dict() -> Dictionary:
	return {"type": type_name(), "kind": kind}


func read(data: Dictionary) -> void:
	kind = str(data.get("kind", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return CareWork.check_invoice(sim, kind)


func apply(sim: NetworkSim) -> Dictionary:
	return CareWork.invoice(sim, kind)
