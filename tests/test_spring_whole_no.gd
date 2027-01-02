extends "res://tests/case_april.gd"
## January to the end in July 2009 in one go, from a save of 7 January: no to everything that can be refused. See WAYS in tests/spring_story.gd. To read what is on the
## screen meanwhile, run tests/spring_print.gd.

const FROM := "res://tests/saves/v11_january.json"
const WAY := "4"


func test_the_whole_spring() -> void:
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(FileAccess.get_file_as_string(FROM)) as Dictionary), "the save of 7 January loads")
	var story: RefCounted = (load("res://tests/spring_story.gd") as GDScript).new()
	story.call("play_way", h, WAY)
	equal(Array(story.get("problems") as PackedStringArray), [], "nobody is stuck, no evening begins idle, and nothing that is asked for is refused")
	equal(Array(story.get("failures") as PackedStringArray), [], "and every command does what it says")
	var played: GameHost = story.get("h") as GameHost
	check(ThirdMonth.is_over(played._sim.firm), "the story comes to its end")
	# More goes out than comes in when every job is refused, so the third month never counts. The story ends all the same, "last_after" months after the first 25th.
	equal(str(firm(played)["date"]["text"]), "Saturday 25 July", "on the last day it can")
	equal(int((story.get("lowest") as Dictionary)["loan"]), 0, "without a loan")
