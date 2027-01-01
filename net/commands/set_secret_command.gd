class_name SetSecretCommand
extends NetCommand
## Give a switch that is typed to a password of our own, or with "" take away the one it has. It counts at once, and is forgotten like everything else
## that is not saved. `is_scrambled`: it is written the way the switch itself shows one, as in SecretWord.

var device_id: String = ""
var word: String = ""
var is_scrambled: bool = false


func _init(device_id_value: String = "", word_value: String = "", is_scrambled_value: bool = false) -> void:
	device_id = device_id_value.strip_edges()
	word = word_value
	is_scrambled = is_scrambled_value


func type_name() -> String:
	return "set_secret"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "word": word, "is_scrambled": is_scrambled}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	word = str(data.get("word", ""))
	is_scrambled = bool(data.get("is_scrambled", false))


func validate(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = Console.check_by_hand(sim, device_id, "NO_SUCH_SECRET")
	if not bool(there["ok"]):
		return there
	var typing: Dictionary = Console.check_typing(sim, device_id)
	if not bool(typing["ok"]):
		return typing
	if is_scrambled and not SecretWord.is_one(word):
		return refuse("BAD_SECRET", sim.error_text("BAD_SCRAMBLED"), "word")
	if not is_scrambled and word != "" and not Console.is_password(word):
		return refuse("BAD_SECRET", sim.error_text("BAD_SECRET", {"max": Console.LONGEST_SECRET}), "word")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	device.secret = word if is_scrambled or word == "" else SecretWord.scramble(word)
	device.let_in = device.secret != ""  # nobody is thrown out by a password they have just given it
	return {}
