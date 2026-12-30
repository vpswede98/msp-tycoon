class_name CloseChapterCommand
extends NetCommand
## Put the month's page away once the month that ends the first part of the story is closed.
## The firm goes on.


func type_name() -> String:
	return "close_chapter"


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.chapter_closed():
		return refuse("NOT_CLOSED", sim.error_text("MONTH_NOT_CLOSED"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.note_chapter_seen()
	return {}
