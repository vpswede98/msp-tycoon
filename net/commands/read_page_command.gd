class_name ReadPageCommand
extends NetCommand
## Put away the page of the month once it has been read. It takes no time.


func type_name() -> String:
	return "read_page"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	if sim.firm.office.page == "":
		return refuse("NO_PAGE", sim.error_text("NO_NEW_PAGE"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.office.pages.append(sim.firm.office.page)
	sim.firm.office.page = ""
	return {}
