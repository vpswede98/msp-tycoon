class_name AskMickeCommand
extends NetCommand
## Ask Micke to try his machine. In the garage he logs in from his laptop. At home he uses
## his name on the internet, first for SSH and then for the web page.



func type_name() -> String:
	return "ask_micke"


func validate(sim: NetworkSim) -> Dictionary:
	var micke: Customers = sim.firm.customers
	if not micke.has_come_to("talked"):
		return refuse("NOT_TALKED", sim.error_text("MICKE_NOT_ASKED"))
	if micke.visit == "here" and sim.micke_machine() == null:
		return refuse("NOTHING_TO_TRY", sim.error_text("NOTHING_TO_TRY"))
	if micke.visit == "gone" and int(micke.of(Customers.MICKE)["name_ip"]) < 0 and sim.internet_address() < 0:
		return refuse("NO_INTERNET_ADDRESS", sim.error_text("NO_INTERNET_ADDRESS"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return {"tries": sim.ask_micke()}
