extends "res://tests/screen_test.gd"
## What there is to do on every day somebody who follows the guide is at work, one line for each day: the date, how many days were slept through before
## it, and the steps they did. A day with one short step in it is what to look for. Internal: for whoever plans the calendar.
##
##   godot --headless --path . --script res://tests/days_print.gd -- one|two|days|care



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
			player.who = "zeb"
			player.play_days(player.zeb_ready(true))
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
