class_name SkipNoteCommand
extends NetCommand
## No note in the window: the player goes there at ten. Also takes the note down again when it hangs. See SpringJob.


func type_name() -> String:
	return "skip_note"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return SpringJob.check_skip(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return SpringJob.skip_note(sim)
