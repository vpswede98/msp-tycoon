extends "res://tests/case_sawmill.gd"
## The sawmill played by somebody who follows the guide, each way from beginning to end, with the game saved and
## loaded before every step. Nothing may be stuck, go in a circle, be without words or leave an evening empty.


func _through(goes: String, asks: bool, talks_first: bool = false, never_watches: bool = false, from: GameHost = null, deal: String = "both") -> RefCounted:
	if from == null:
		from = micke_sits()
	var months: int = (firm(from)["months"] as Array).size()
	var story: RefCounted = (load("res://tests/story_mill.gd") as GDScript).new()
	story.set("goes", goes)
	story.set("asks", asks)
	story.set("talks_first", talks_first)
	story.set("never_watches", never_watches)
	(story.get("route") as Dictionary)["reloads"] = true
	(story.get("route") as Dictionary)["zeb_deal"] = deal
	story.call("play_mill", from)
	for problem: String in (story.get("problems") as PackedStringArray) + (story.get("failures") as PackedStringArray):
		check(false, goes + ": " + problem)
	check((firm(story.get("h") as GameHost)["months"] as Array).size() - months <= 2, goes + ": no empty months")
	return story


func _amount(story: RefCounted) -> int:
	return int(firm(story.get("h") as GameHost)["mill"]["invoices"][0]["amount"])


## The bill for the evening after the storm, or -1 when there was none.
func _second(story: RefCounted) -> int:
	var sent: Array = firm(story.get("h") as GameHost)["mill"]["invoices"]
	return int(sent[1]["amount"]) if sent.size() > 1 else -1


func test_the_short_way() -> void:
	var story: RefCounted = _through("half", true)
	equal([_amount(story), _second(story)], [900, 900 + 249], "two hours, and he was told what lightning does")


func test_without_a_word_to_rolf() -> void:
	var story: RefCounted = _through("half", false)
	equal(firm(story.get("h") as GameHost)["mill"]["told"], [], "nothing said, nothing asked for")
	equal(_second(story), 3450, "he pays for the fibre, and not for the hours")


func test_a_new_switch() -> void:
	var story: RefCounted = _through("half_new", true)
	equal([_amount(story), _second(story)], [900 + 249, -1], "with the switch, and his old one takes its place for nothing")


func test_fibre() -> void:
	var story: RefCounted = _through("fibre", true)
	equal([_amount(story), _second(story)], [900 + 3450, -1], "with the parts")
	equal(firm(story.get("h") as GameHost)["mill"]["hit"], false, "nothing for lightning to follow")


func test_fibre_with_the_old_cable_left_in() -> void:
	var story: RefCounted = _through("fibre_left", true)
	equal(firm(story.get("h") as GameHost)["mill"]["dead"], ["m_office"], "what the old cable was plugged into")
	equal(_second(story), -1, "and he has nothing to pay")


func test_a_new_cable_first() -> void:
	var story: RefCounted = _through("copper", true)
	equal([_amount(story), _second(story)], [900, 900 + 249], "the drum is ours")


## Clicks Rolf before anything else, asks him everything, and offers him everything there is to offer.
func test_somebody_who_talks_first() -> void:
	var story: RefCounted = _through("half", true, true)
	equal(_amount(story), 900, "and is not sent home for a drum of cable")


## The steps that ask the player to watch the list only advise. Each way, and the storm after it, is played by somebody who
## never does, from a save without the notes about it before every step.
func test_nobody_has_to_watch_the_list() -> void:
	for goes: String in ["half", "fibre", "copper"]:
		var story: RefCounted = _through(goes, goes == "copper", false, true)
		var end: Dictionary = firm(story.get("h") as GameHost)["mill"]
		equal([end["state"], end["storm"]], ["paid", "over"], goes + ": paid, and the storm done with")
		check(not (end["looked"] as Array).has("list_stays"), goes + ": it was never watched")


## The room is rented some weeks late, so Zeb has asked for work before Rolf has heard of us. Rolf comes all the same, whatever Zeb was told.
func test_zeb_came_first() -> void:
	for deal: String in ["both", "not_now"]:
		micke_sits()  # the parts that are open
		var night: RefCounted = (load("res://tests/case_night.gd") as GDScript).new()
		var from: GameHost = night.call("woken") as GameHost
		night.call("to_morning", from, "after the night")
		var before: RefCounted = (load("res://tests/story2.gd") as GDScript).new()
		(before.get("route") as Dictionary).merge({"rents": "later", "brings": ["r5_attic"], "apart": "Q", "zeb_deal": deal}, true)
		before.call("play_on", from)
		equal(before.get("problems"), PackedStringArray(), deal + ": played until Micke sits there")
		from = before.get("h") as GameHost
		OutWork.forced = 1
		MillWork.forced = 1
		check(firm(from).has("zeb"), deal + ": Zeb has written")
		equal(mill(from)["state"], "none", deal + ": and Rolf has not")
		equal(firm(_through("half", true, false, false, from, deal).get("h") as GameHost)["mill"]["storm"], "over", deal + ": the sawmill is played to its end")
