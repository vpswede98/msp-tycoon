extends "res://tests/screen_test.gd"
## Prints everything a player who follows the guide sees from the first evening to the end of
## the chapter, in order. Whoever reads it should read it as somebody who has never played.
##
##   godot --headless --path . --script res://tests/story_transcript.gd -- [foretag|villa|bas] [untold] [save=<file>] [saves=<folder>]
##
## With "chapter2" it goes on from there, or from the save, to the end of chapter 2, stage (a), in the same way. The
## choices are those of `route` in tests/story2.gd: mend=A..D apart=P..S contract=month|visit brings=r8,s24v rents=at_once|never
## plan=bas from=any warned=no saves=no phones=no and so on. Without brings= the offer has what the way needs, and a pair that cannot
## be built is refused.
##
## What is wrong is marked with >>>>>>, and listed again at the end.


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var second: bool = words.has("chapter2")
	var story: RefCounted = (load("res://tests/story2.gd" if second else "res://tests/story.gd") as GDScript).new()
	var garage := GameHost.new(2008)
	for word: String in words:
		if word in ["foretag", "villa", "bas"]:
			story.set("plan", word)
		elif word.begins_with("saves="):
			story.set("save_to", word.trim_prefix("saves="))
		elif word.begins_with("save="):
			garage.load_save(JSON.parse_string(FileAccess.get_file_as_string(word.trim_prefix("save="))) as Dictionary)
	if second:
		_second(story, garage, words)
	else:
		story.call("play", garage, not words.has("untold"), "" if words.has("untold") else "copy")
	print("\n".join(story.get("lines") as PackedStringArray))
	var wrong: PackedStringArray = (story.get("problems") as PackedStringArray) + (story.get("failures") as PackedStringArray)
	print("\n%d things to look at" % wrong.size())
	for line: String in wrong:
		print("  " + line)
	quit(1 if not wrong.is_empty() else 0)


func _second(story: RefCounted, garage: GameHost, words: PackedStringArray) -> void:
	var route: Dictionary = story.get("route")
	for word: String in words:
		var key: String = word.get_slice("=", 0)
		if not route.has(key):
			continue
		var value: String = word.trim_prefix(key + "=")
		route[key] = Array(value.split(",", false)) if route[key] is Array else value != "no" if route[key] is bool else value
	# The boxes that the way needs come along by themselves when nothing is said about them.
	if not Array(words).any(func(word: String) -> bool: return word.begins_with("brings=")):
		route["brings"] = (story.get("NEEDS") as Dictionary).get(str(route["apart"]), []).duplicate()
	if int(firm_of(garage)["day"]) == 0:
		garage = story.call("after_chapter_1")
	story.call("play_on", garage)


func firm_of(garage: GameHost) -> Dictionary:
	return garage.get_state()["firm"]
