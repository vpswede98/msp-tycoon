class_name SendOfferCommand
extends NetCommand
## Send Eva the offer: how the clinic pays afterwards, "month" or "visit", and what we bring, one of the lists in
## data/site_work.json. She answers the same evening. The reply holds "visit_day" and what Jocke had to lend.

var contract: String = ""
var brings: Array = []


func _init(contract_value: String = "", brings_value: Array = []) -> void:
	contract = contract_value.strip_edges()
	brings = brings_value


func type_name() -> String:
	return "send_offer"


func to_dict() -> Dictionary:
	return {"type": type_name(), "contract": contract, "brings": brings}


func read(data: Dictionary) -> void:
	contract = str(data.get("contract", "")).strip_edges()
	brings = (data.get("brings", []) as Array).duplicate()


func validate(sim: NetworkSim) -> Dictionary:
	var clinic: ClinicJob = sim.firm.clinic
	if clinic.has_come_to(ClinicJob.AGREED):
		return refuse("ALREADY_SENT", sim.error_text("OFFER_SENT"))
	if clinic.state != ClinicJob.ASKED:
		return refuse("NOT_ASKED", sim.error_text("OFFER_NOT_ASKED"))
	if not contract in ["month", "visit"]:
		return refuse("NO_CONTRACT", _words("no_after"), "contract")
	if not (OutWork.value(OutWork.CLINIC, "brings") as Array).has(brings):
		return refuse("NO_CHOICE", _words("no_bring"), "brings")
	if brings.has("r5_attic") and not Sites.has_old_router(sim):
		return refuse("IN_USE", _words("r5_in_use"), "brings")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return OutWork.send_offer(sim, contract, brings)


static func _words(key: String) -> String:
	return str((OutWork.read_file("res://data/site_mails.json")["offer"] as Dictionary)[key])
