extends "res://tests/screen_test.gd"
## Prints everything somebody who follows the guide sees from the day with three papers to the first payday, for a reader who has never played.
##
##   godot --headless --path . --script res://tests/story_school_print.gd -- [alone|malin|kent_ove|dragan|nobody] [short]
##
## "alone" is the game as it is. The others have the note in the window. "short" is a paper with almost nothing on it.


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var case: RefCounted = (load("res://tests/case_errands.gd") as GDScript).new()
	var story: RefCounted = (load("res://tests/story_school.gd") as GDScript).new()
	for word: String in words:
		if word in ["alone", "malin", "kent_ove", "dragan", "nobody"]:
			story.set("who", word)
	if words.has("short"):
		story.set("lines_on_paper", ["where"])
	story.call("play_school", case.call("firm_ready") as GameHost)
	print("\n".join(story.get("lines") as PackedStringArray))
	var wrong: PackedStringArray = (story.get("problems") as PackedStringArray) + (story.get("failures") as PackedStringArray)
	print("\n%d things to look at" % wrong.size())
	for line: String in wrong:
		print("  " + line)
	quit(1 if not wrong.is_empty() else 0)
