extends "res://tests/case_errands.gd"
## Somebody who does what the guide says, step by step, with each of the three and with nobody. The game is saved and loaded at every step.


func _play(who: String, paper: Array = []) -> void:
	var story: RefCounted = (load("res://tests/story_school.gd") as GDScript).new()
	story.set("who", who)
	(story.get("route") as Dictionary)["reloads"] = true
	if not paper.is_empty():
		story.set("lines_on_paper", paper)
	story.call("play_school", firm_ready())
	var wrong: PackedStringArray = (story.get("problems") as PackedStringArray) + (story.get("failures") as PackedStringArray)
	check(wrong.is_empty(), "%s, %s: %s" % [who, paper, "\n        ".join(wrong)])


func test_alone() -> void:
	_play("alone")


func test_nobody_hired() -> void:
	_play("nobody")


func test_malin() -> void:
	_play("malin")


func test_malin_with_a_short_paper() -> void:
	_play("malin", ["where"])


func test_kent_ove() -> void:
	_play("kent_ove", ["where"])


func test_dragan() -> void:
	_play("dragan", ["where"])
