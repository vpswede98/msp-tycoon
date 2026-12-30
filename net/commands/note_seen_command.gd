class_name NoteSeenCommand
extends NetCommand
## Remember that the player has been shown something, so it is not shown twice and so a
## saved game knows it too. The key is free text: 1 to 40 of a-z, 0-9 and "_".

var key: String = ""


func _init(key_text: String = "") -> void:
	key = key_text


func type_name() -> String:
	return "note_seen"


func to_dict() -> Dictionary:
	return {"type": type_name(), "key": key}


func read(data: Dictionary) -> void:
	key = str(data.get("key", ""))


func validate(sim: NetworkSim) -> Dictionary:
	if not Firm.is_seen_key(key):
		return refuse("BAD_KEY", sim.error_text("BAD_SEEN_KEY"), "key")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.note_seen(key)
	return {}
