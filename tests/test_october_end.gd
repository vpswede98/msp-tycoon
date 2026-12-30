extends "res://tests/case_ending.gd"
## With Zeb's October in the game the story ends one month later, and still only once. It starts from a game as it stood in July, before the papers,
## Zeb and the school, or from the save in AUTUMN_SAVE. With the car wash and the day of his exam as well it ends at Christmas. The auction in November
## belongs to a game that goes on after October, so it is out of the ones that end before it.


## Does what the guide says on the day Lars-Åke calls too, and writes down which steps there were.
class December extends "res://tests/story_days.gd":
	var steps: PackedStringArray = []

	func _with_zeb(step: String) -> void:
		if not step.begins_with("zeb_boy_") and step != "zeb_form":
			super(step)
			return
		steps.append(step)
		var boy: Dictionary = (firm(h)["zeb"]["away"] as Dictionary)["boy"]
		match step:
			"zeb_boy_rings":
				does(h, BoyAnswerCommand.new())
			"zeb_boy_left":
				_go("garage")
			"zeb_boy_box", "zeb_boy_lamp", "zeb_boy_label":
				does(h, BoyAskCommand.new(step.trim_prefix("zeb_boy_")))
			"zeb_boy_him", "zeb_boy_other", "zeb_boy_neighbour":
				# The number on the yellow note is what is typed in.
				var typed: PackedStringArray = SiteLines.note(h.get_state(), {}, step)
				does(h, PingCommand.new(str(GuideZeb.targets(h.get_state(), step)["device"]), " ".join(typed).trim_prefix("ping ")))
			"zeb_boy_city":
				does(h, BoyCityCommand.new(str((boy["city"] as Array)[0]["box"])))
			"zeb_boy_tell":
				does(h, BoyTellCommand.new())
			"zeb_form":
				does(h, BoyFormCommand.new())


func _to_the_end(deal: String, puts_off: String = "", autumn: int = 1, winter: int = 0, player: Days = Days.new()) -> Days:
	var path: String = OS.get_environment("AUTUMN_SAVE") if OS.has_environment("AUTUMN_SAVE") else "res://tests/saves/v7_july.json"
	var h: GameHost = zeb_ready(true)
	Zeb.autumn_forced = autumn
	ZebSame.forced = winter
	ZebAway.forced = winter
	Auction.forced = 0 if winter == 0 else -1
	check(h.load_save(JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary), "it loads")
	return _play(h, deal, "care", puts_off, player)


func _ends_on(player: Days, day: int, calls: int, what: String) -> void:
	var h: GameHost = player.h
	equal([firm(h)["date"]["text"], h._sim.firm.zeb.done.size()], [GameDate.of(day)["text"], calls], what + ": the evening, and the calls")
	_ends_once(player, what)
	Zeb.autumn_forced = -1
	ZebSame.forced = -1
	ZebAway.forced = -1
	Auction.forced = -1


func test_the_call_is_taken() -> void:
	_ends_on(_to_the_end("both"), GameDate.day_of(2008, 10, 25), 6, "taken")


func test_the_call_is_put_off() -> void:
	_ends_on(_to_the_end("both", "league"), GameDate.day_of(2008, 10, 25), 6, "put off")


## He writes three times. Here the second mail, which came with a customer who called in vain, is answered late, so the last one comes at the end of
## August and the story ends with September. His October has no part in that: without it the story ends on the same evening.
func test_zeb_is_turned_down() -> void:
	for autumn: int in [1, 0]:
		var what: String = "turned down, with October" if autumn == 1 else "turned down, without October"
		var player: Days = _to_the_end("not_now", "", autumn)
		var asked: Array = player.h._sim.firm.zeb.asked
		equal([asked.size(), GameDate.of(int(asked[-1]))["text"]], [Zeb.ASKS, GameDate.of(GameDate.day_of(2008, 8, 28))["text"]], what + ": his last mail")
		_ends_on(player, GameDate.day_of(2008, 9, 25), 0, what)


## The car wash, the day of his exam and the call before Christmas come after October. The story ends once, on Christmas Day, when the month is added up.
func test_it_ends_at_christmas() -> void:
	var player: December = December.new()
	_to_the_end("both", "", 1, 1, player)
	var h: GameHost = player.h
	equal([str(h._sim.firm.zeb.boy.get("state", "")), str(h._sim.firm.zeb.form.get("state", ""))], [ZebAway.DONE, ZebAway.DONE], "Lars-Åke has been told, and Zeb has called")
	check(h._sim.firm.zeb.done.any(func(one: Dictionary) -> bool: return str(one["id"]) == ZebSame.ID), "the car wash is done")
	# Nobody told Zeb to write the box down here, so Lars-Åke has to look for it.
	equal(Array(player.steps), ["zeb_boy_rings", "zeb_boy_box", "zeb_boy_lamp", "zeb_boy_label", "zeb_boy_him", "zeb_boy_other", "zeb_boy_neighbour", "zeb_boy_city", "zeb_boy_tell", "zeb_form"],
			"every step once, from our end to theirs")
	_ends_on(player, GameDate.day_of(2008, 12, 25), 7, "Christmas")
