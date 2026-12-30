extends "res://tests/screen_test.gd"
## Prints everything somebody who follows the guide sees at the sawmill, for a reader who has never played.
##
##   godot --headless --path . --script res://tests/story_mill_print.gd -- [half|half_new|fibre|fibre_left|copper] [silent] [talks]


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var case: RefCounted = (load("res://tests/case_sawmill.gd") as GDScript).new()
	var story: RefCounted = (load("res://tests/story_mill.gd") as GDScript).new()
	for word: String in words:
		if word in ["half", "half_new", "fibre", "fibre_left", "copper"]:
			story.set("goes", word)
	story.set("asks", not words.has("silent"))
	story.set("talks_first", words.has("talks"))
	story.call("play_mill", case.call("micke_sits") as GameHost)
	print("\n".join(story.get("lines") as PackedStringArray))
	var wrong: PackedStringArray = (story.get("problems") as PackedStringArray) + (story.get("failures") as PackedStringArray)
	print("\n%d things to look at" % wrong.size())
	for line: String in wrong:
		print("  " + line)
	quit(1 if not wrong.is_empty() else 0)
