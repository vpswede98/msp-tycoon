extends "res://tests/screen_test.gd"
## What there is to do on every day somebody who follows the guide is at work, one line for each day: the date, how many days were slept through before
## it, and the steps they did. A day with one short step in it is what to look for. Internal: for whoever plans the calendar.
##
##   godot --headless --path . --script res://tests/days_print.gd -- one|two|days
##   godot --headless --path . --script res://tests/days_print.gd -- all start|<save> [last day, as 2009-01-02]
##
## "all" plays with everything open that is open in the game, and counts what is finished each day: see tests/full_days_player.gd. "start" is the
## first evening of chapter 2.


class Listed extends "res://tests/story_days.gd":
	var did: Array = []

	func _act(step: String) -> void:
		var day: int = int(firm(h)["day"])
		if did.is_empty() or int(did[-1]["day"]) != day:
			did.append({"day": day, "acts": []})
		if not (did[-1]["acts"] as Array).has(step):
			(did[-1]["acts"] as Array).append(step)
		super(step)


func _init() -> void:
	var what: String = (OS.get_cmdline_user_args() as Array + ["one"])[0]
	var days: Array = []
	if what == "all":
		_all(OS.get_cmdline_user_args())
		quit(0)
		return
	match what:
		"one", "two":
			var story: RefCounted = (load("res://tests/story2.gd" if what == "two" else "res://tests/story.gd") as GDScript).new()
			if what == "two":
				story.call("play_on", story.call("after_chapter_1"))
			else:
				story.call("play", GameHost.new(2008), true, "copy")
			days = story.get("evenings")
		"days":
			var player := Listed.new()
			player.who = "alone"
			player.play_days((load("res://tests/case_zeb.gd") as GDScript).new().call("zeb_ready", true))
			days = player.did
			for one: Dictionary in player.homes:
				if not days.any(func(day: Dictionary) -> bool: return int(day["day"]) == int(one["to"])):
					days.append({"day": int(one["to"]), "acts": ["(" + ", ".join(PackedStringArray(one["comes"])) + ")"]})
			days.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["day"]) < int(b["day"]))
	var last: int = -1
	for one: Dictionary in days:
		var acts: Array = one.get("acts", [])
		print("%3d  +%-3d %-28s %2d  %s" % [int(one["day"]), int(one["day"]) - last if last >= 0 else 0, GameDate.of(int(one["day"]))["text"], acts.size(), ", ".join(PackedStringArray(acts))])
		last = int(one["day"])
	quit(0)


func _all(words: PackedStringArray) -> void:
	var from: String = words[1] if words.size() > 1 else "start"
	var last: int = Zeb.day_named(words[2] if words.size() > 2 else "2009-01-03")
	var player: RefCounted = (load("res://tests/full_days_player.gd") as GDScript).new()
	var h: GameHost
	if from == "start":
		h = player.call("after_chapter_1") as GameHost
	else:
		h = GameHost.new(7)
		if not h.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(from)) as Dictionary)):
			print("the save does not load")
			return
	player.call("play_to", h, last)
	print("From %s" % from.get_file())
	for line: String in player.call("table"):
		print(line)
	for line: String in player.get("problems") as PackedStringArray:
		print("PROBLEM " + line)
	for line: String in player.get("failures") as PackedStringArray:
		print("FAILURE " + line)
