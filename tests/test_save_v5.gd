extends "res://tests/case_firm.gd"
## Version 5 saves carried forward, from five places in chapter 1, two of them in the night without power.

const NAMES: PackedStringArray = ["online", "zeb", "two_networks", "night", "night_villa"]


func _same_within(old: Variant, now: Variant, where: String) -> void:
	if not old is Dictionary or not now is Dictionary:
		equal(now, old, where)
		return
	for key: String in old as Dictionary:
		check((now as Dictionary).has(key), "%s: %s is there" % [where, key])
		_same_within(old[key], (now as Dictionary).get(key, null), "%s: %s" % [where, key])


func test_they_load_with_nothing_lost() -> void:
	for name: String in NAMES:
		var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v5_%s.json" % name)) as Dictionary
		var kept: Dictionary = old.duplicate(true)
		equal(int(old["version"]), 5, name + " is an older save")
		var h: GameHost = host()
		check(h.load_save(old), name + " loads")
		equal(old, kept, name + " is not changed itself")
		var now: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
		equal(int(now["version"]), SaveFile.VERSION, name + " is saved as the new kind")
		equal(now["place"], {"at": "garage", "known": ["garage"]}, name + ": the garage is all there is")
		equal([now["firm"]["lines"], now["firm"]["rented"]], [{}, []], name + ": no other line")
		for key: String in old:
			if not key in ["version", "firm", "devices"]:
				equal(now[key], old[key], "%s: %s" % [name, key])
		for key: String in old["firm"]:
			if not key in ["customers", "night"]:
				equal(now["firm"][key], old["firm"][key], "%s: %s of the firm" % [name, key])
		# A customer and the night can have fields that came later. What was there is the same.
		_same_within(old["firm"].get("night", {}), now["firm"].get("night", {}), name + ": the night")
		_same_within(old["firm"]["customers"], now["firm"]["customers"], name + ": customers")
		for id: String in old["devices"]:
			for key: String in old["devices"][id]:
				equal(now["devices"][id][key], old["devices"][id][key], "%s: %s of %s" % [name, key, id])


func test_the_night_can_be_played_on() -> void:
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v5_night_villa.json")) as Dictionary), "loads")
	equal(firm(h)["night"]["state"], "on", "the power is out")
	does(h, NightCallMickeCommand.new())
	does(h, EndDayCommand.new())
	equal(firm(h)["night"]["state"], "done", "and it is over")
