extends "res://tests/case_april.gd"
## January to the last 25th of April 2009 in one go, from a save of 7 January: homes first, Malin is hired, and everything that is asked for is done. See WAYS in tests/spring_story.gd. To read what is on the
## screen meanwhile, run tests/spring_print.gd.

const FROM := "res://tests/saves/v11_january.json"
const WAY := "1"


func test_the_whole_spring() -> void:
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(FileAccess.get_file_as_string(FROM)) as Dictionary), "the save of 7 January loads")
	var story: RefCounted = (load("res://tests/spring_story.gd") as GDScript).new()
	story.call("play_way", h, WAY)
	equal(Array(story.get("problems") as PackedStringArray), [], "nobody is stuck, no evening begins idle, and nothing that is asked for is refused")
	equal(Array(story.get("failures") as PackedStringArray), [], "and every command does what it says")
	var played: GameHost = story.get("h") as GameHost
	check(ThirdMonth.is_over(played._sim.firm), "the story comes to its end")
	equal(str(firm(played)["date"]["text"]), "Saturday 25 April", "on the day it should")
	equal(int((story.get("lowest") as Dictionary)["loan"]), 0, "without a loan")
