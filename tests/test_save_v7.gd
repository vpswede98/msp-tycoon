extends "res://tests/case_errands.gd"
## Version 7 saves carried forward. A game that only knows version 7 says that a newer one is too new, and does not call it broken.


## The same game as the one before this wrote it down.
func _as_version_7(h: GameHost) -> Dictionary:
	var out: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	out["version"] = 7.0
	(out["firm"]["mill"] as Dictionary).erase("turn")
	return out


func test_they_load_and_mean_the_same() -> void:
	var from: Dictionary = {"at the sawmill": shown_round(), "after the storm": firm_ready()}
	for name: String in from:
		var old: Dictionary = _as_version_7(from[name])
		var kept: Dictionary = old.duplicate(true)
		var h: GameHost = host()
		check(h.load_save(old), name + " loads")
		equal(old, kept, name + " is not changed itself")
		var now: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
		equal(int(now["version"]), SaveFile.VERSION, name + " is saved as the new kind")
		equal(int(now["firm"]["mill"]["turn"]), 0, name + ": the link begins its round")
		for new: String in ["school", "errands", "staff", "zeb"]:
			check(not (now["firm"] as Dictionary).has(new), "%s: %s has not begun" % [name, new])
		now["version"] = 7.0
		(now["firm"]["mill"] as Dictionary).erase("turn")
		equal(JSON.stringify(now), JSON.stringify(kept), name + ": the rest is as it was")


## The same rule with the number it had then.
func test_a_version_7_game_says_that_this_one_is_too_new() -> void:
	var before := GDScript.new()
	var source: String = FileAccess.get_file_as_string("res://net/save_file.gd")
	before.source_code = source.replace("class_name SaveFile\n", "").replace("const VERSION := %d" % SaveFile.VERSION, "const VERSION := 7")
	check(before.source_code.contains("const VERSION := 7"), "it is a version 7 game")
	equal(before.reload(), OK, "it can be read")
	equal(before.call("migrate", firm_ready().to_save()), {}, "it does not take the save")
	equal(before.get("last_error"), before.call("_sentence", "SAVE_TOO_NEW", {}), "and says why")
