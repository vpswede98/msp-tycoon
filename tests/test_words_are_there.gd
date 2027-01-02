extends "res://tests/case.gd"
## The screen of a place asks for its words by name while it is drawn. One that was never written stops the script in every picture, and no test of the
## rules sees it. Here the names are read out of the scripts and looked for in the files.

## The script, what the words are called in it, and the file they come from.
const WHERE: Array = [
	["res://game/play/baro_play.gd", "_w", "res://data/shop_day_play.json"],
	["res://game/play/shop_phone.gd", "texts\\(\\)", "res://data/shop_day_play.json"],
	["res://game/places/phone_night_room.gd", "_words", "res://data/phone_week_words.json"],
	["res://game/play/race_play.gd", "words\\(\\)", "res://data/race_words.json"],
]


func test_every_word_that_is_asked_for() -> void:
	for one: Array in WHERE:
		var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(one[2])) as Dictionary
		var asked: int = 0
		for found: RegExMatch in RegEx.create_from_string("(?<![A-Za-z_])%s\\[\"([a-z_0-9]+)\"\\]" % one[1]).search_all(FileAccess.get_file_as_string(one[0])):
			asked += 1
			check(words.has(found.get_string(1)), "%s asks for \"%s\", and %s has it" % [str(one[0]).get_file(), found.get_string(1), str(one[2]).get_file()])
		print("  %s: %d" % [str(one[0]).get_file(), asked])
