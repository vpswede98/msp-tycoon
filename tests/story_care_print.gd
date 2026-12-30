extends "res://tests/screen_test.gd"
## Prints everything somebody who follows the guide sees on the five evenings of the clinic's autumn, for a reader who has never played.
##
##   godot --headless --path . --script res://tests/story_care_print.gd -- [disk1|disk2|copy_one|copy_many|copy_treat|viktor] [drive] [careless] [home|both|ring] [visit]


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var story: RefCounted = (load("res://tests/story_care.gd") as GDScript).new()
	var plan: Dictionary = story.get("plan")
	for word: String in words:
		if word.begins_with("disk") or word.begins_with("copy_") or word == "viktor":
			plan["copy"] = word
		elif word in ["home", "both", "ring"]:
			plan["micke"] = word
	if words.has("drive"):
		plan["stellan"] = "drive"
	plan["careless"] = words.has("careless")
	var h: GameHost = story.call("at", 1)
	if words.has("visit"):
		h._sim.firm.clinic.contract = "visit"
	story.call("follow", h)
	print("\n".join(story.get("lines") as PackedStringArray))
	var wrong: PackedStringArray = (story.get("problems") as PackedStringArray) + (story.get("failures") as PackedStringArray)
	print("\n%d things to look at" % wrong.size())
	for line: String in wrong:
		print("  " + line)
	quit(1 if not wrong.is_empty() else 0)
