extends SceneTree
## Plays the spring of 2009 and writes what was on the screen: -- <save> <way> [<out file> [<where the save of each day goes>]]. See tests/spring_story.gd.


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var script: GDScript = load("res://tests/spring_story.gd") as GDScript
	if script == null or not script.can_instantiate():
		print("PROBLEM the story does not compile")
		quit(1)
		return
	var story: RefCounted = script.new()
	var h: GameHost = GameHost.new(7)
	if not h.load_save(JSON.parse_string(FileAccess.get_file_as_string(words[0])) as Dictionary):
		print("the save does not load")
		quit(1)
		return
	story.set("reads", words.size() > 2)
	story.set("save_to", words[3] if words.size() > 3 else "")
	story.call("play_way", h, words[1])
	if (story.get("money") as Array).is_empty():
		print("PROBLEM nothing was played\n1 problems")
		quit(1)
		return
	if words.size() > 2:
		FileAccess.open(words[2], FileAccess.WRITE).store_string("\n".join(story.get("lines") as PackedStringArray) + "\n")
	for line: String in story.call("table") as PackedStringArray:
		print(line)
	print("MONEY, way ", words[1], ": ", (story.get("WAYS") as Dictionary)[words[1]]["called"])
	for line: String in story.call("money_table") as PackedStringArray:
		print(line)
	var bad: PackedStringArray = (story.get("problems") as PackedStringArray) + (story.get("failures") as PackedStringArray)
	for line: String in bad:
		print("PROBLEM ", line)
	print("%d problems" % bad.size())
	quit(0 if bad.is_empty() else 1)
