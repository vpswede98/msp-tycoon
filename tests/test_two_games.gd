extends "res://tests/case_april.gd"
## Somebody plays one game after another without closing the window. Nothing of the first may be in the second: a game from a save goes as it goes when it is the only one.
## What the games have in common, the files and the constants, is in tests/test_shared_by_games.gd. The same with the rooms is the part "away" of tests/start_smoke.gd.

const UNTIL := "2009-01-29"


## `reads`: everything on the screen is written down, and every button tried.
func spring(way: String, until: String = "", reads: bool = false) -> RefCounted:
	spring_opened()
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save())), "the save from before the winter loads")
	until_letters(h)      # the winter begins in the running game. A save of 7 January has lists of its own already
	var story: RefCounted = (load("res://tests/spring_story.gd") as GDScript).new()
	story.set("reads", reads)
	story.call("play_way", h, way, Zeb.day_named(until) if until != "" else -1)
	equal(Array(story.get("problems") as PackedStringArray), [], "way %s can be played" % way)
	return story


func test_one_game_after_another() -> void:
	var alone: RefCounted = spring("1", UNTIL, true)
	# A new game, from its first evening.
	var between: RefCounted = (load("res://tests/story.gd") as GDScript).new()
	between.call("play", host(2008), true, "Copy, March")
	var second: RefCounted = spring("1", UNTIL, true)
	check((alone.get("lines") as PackedStringArray).size() > 150, "it was read: %d lines" % (alone.get("lines") as PackedStringArray).size())
	equal(Array(second.get("lines") as PackedStringArray), Array(alone.get("lines") as PackedStringArray), "the same is on the screen")
	equal(JSON.stringify((second.get("h") as GameHost).to_save()), JSON.stringify((alone.get("h") as GameHost).to_save()), "and the same is saved")
