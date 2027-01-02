class_name OpenConsoleCommand
extends NetCommand
## Type the password a switch asks for: that of the firm that had it before, or one of our own. Capital letters count. A wrong one costs nothing. The
## right one lets whoever sits there in until they leave it, and the switch asks again the next time.

var device_id: String = ""
var word: String = ""


func _init(device_id_value: String = "", word_value: String = "") -> void:
	device_id = device_id_value.strip_edges()
	word = word_value


func type_name() -> String:
	return "open_console"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "word": word}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	word = str(data.get("word", ""))


func validate(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = Console.check_by_hand(sim, device_id, "CONSOLE_NOT_LOCKED")
	if not bool(there["ok"]):
		return there
	var typing: Dictionary = Console.check_typing(sim, device_id, true)
	if not bool(typing["ok"]):
		return typing
	var secret: String = sim.dev(device_id).secret
	if secret == "":
		return refuse("ALREADY_SO", sim.error_text("CONSOLE_NOT_LOCKED", {"device": sim.device_name(device_id)}))
	if not SecretWord.fits(word, secret):
		return refuse("WRONG_WORD", sim.error_text("CONSOLE_WRONG_WORD"), "word")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.dev(device_id).locked = false
	sim.dev(device_id).let_in = true
	return {}
