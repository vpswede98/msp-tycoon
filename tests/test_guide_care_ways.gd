extends "res://tests/story_care.gd"
## Somebody who follows the guide, for everything there is to choose on the five evenings: tests/story_care.gd.


## Somebody who follows the guide as in tests/test_guide_care.gd.
func _story(from: int, changes: Dictionary, until: int = 5) -> RefCounted:
	var guided: RefCounted = (load("res://tests/test_guide_care.gd") as GDScript).new()
	var story: RefCounted = guided._story(from, changes, until)
	failures.append_array(guided.failures)
	return story


func test_every_way_to_copy_leads_on() -> void:
	for kind: String in Care.value("copies"):
		var story: RefCounted = _story(3, {"copy": kind, "visit": true}, 3)
		var drives: int = Array(story.lines as PackedStringArray).filter(func(line: String) -> bool: return line == "  DRIVE   to clinic").size()
		check(drives <= 2, "%s: one drive to talk about it and one to do it, not %d" % [kind, drives])


func test_whatever_is_done_about_micke() -> void:
	for choice: String in ["leave", "ring", "home", "both"]:
		var story: RefCounted = _story(2, {"micke": choice}, 3)
		equal((story.steps as PackedStringArray).has("log_micke_shut"), choice == "home", "he has to be let in again after " + choice)


func test_the_papers_in_every_order() -> void:
	for order: Array in [["care_school", "care_mill", "care_tomas"], ["care_tomas", "care_mill", "care_school"], ["care_mill", "care_tomas", "care_school"], ["care_school", "care_tomas", "care_mill"],
			["care_tomas", "care_school", "care_mill"], ["care_mill", "care_school", "care_tomas"]]:
		_story(5, {"papers": order}, 5)
