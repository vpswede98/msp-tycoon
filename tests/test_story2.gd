extends "res://tests/case_firm.gd"
## Chapter 2, stage (a), played by somebody who follows the guide. No evening may begin with nothing to
## do, no advice may go in a circle, no mail may come out of order, and no text may have a gap in it.


## None of these is enough for an evening: a page to read, a line to write, a number to type in.
const SMALL: PackedStringArray = ["tomas_moved", "sign", "sign_there", "read_contract", "go_office", "back_to_office", "stage_month", "stage_month_red", "stage_month_soon",
		"stage_month_no_office", "stage_month_no_office_red", "stage_month_rent"]


func _through(route: Dictionary, from: GameHost = null) -> RefCounted:
	var story: RefCounted = (load("res://tests/story2.gd") as GDScript).new()
	(story.get("route") as Dictionary).merge(route, true)
	story.call("play_on", from if from != null else after_chapter_1())
	var label: String = JSON.stringify(route)
	for problem: String in (story.get("problems") as PackedStringArray) + (story.get("failures") as PackedStringArray):
		check(false, label + ": " + problem)
	equal(story.call("idle_evenings"), [], label + ": evenings that begin with nothing to do")
	for evening: Dictionary in story.get("evenings"):
		var acts: Array = evening.get("acts", [])
		check(acts.any(func(step: String) -> bool: return not step in SMALL and not step.begins_with("home_")), "%s: day %d is only %s" % [label, evening["day"], acts])
	return story


func _firm(story: RefCounted) -> Dictionary:
	return firm(story.get("h") as GameHost)


func _dates(story: RefCounted) -> Array:
	return (story.get("evenings") as Array).map(func(evening: Dictionary) -> String: return str(GameDate.of(int(evening["day"]))["text"]))


## A pair that cannot be built is refused, and says what it needs.
func test_what_cannot_be_built() -> void:
	var story: GDScript = load("res://tests/story2.gd")
	for pair: Array in [["Q", []], ["R", ["r5_attic"]], ["S", ["r8"]], ["T", []]]:
		check(str(story.call("refusal", {"mend": "A", "apart": pair[0], "brings": pair[1]})) != "", "%s with %s" % pair)
	equal(story.call("refusal", {"mend": "A", "apart": "S", "brings": ["r8", "s24v"]}), "", "S with both")


func test_everything_by_what_is_there_already() -> void:
	var story: RefCounted = _through({})
	var f: Dictionary = _firm(story)
	equal([f["clinic"]["state"], f["office"]["state"], f["office"]["open_to"], f["clinic"]["meter"]], ["paid", "signed", "us", "ok"], "where it ends")
	equal(_dates(story), ["Monday 28 April", "Tuesday 29 April", "Wednesday 30 April", "Monday 5 May", "Tuesday 6 May", "Thursday 15 May", "Friday 16 May", "Sunday 25 May"], "eight evenings")
	equal(f["clinic"]["cut"].filter(func(entry: Dictionary) -> bool: return str(entry["thing"]) != "guest_out"), [], "nothing went off without a word")


func test_a_new_router_by_the_visit_without_a_word() -> void:
	var f: Dictionary = _firm(_through({"mend": "B", "apart": "R", "contract": "visit", "brings": ["r8"], "warned": false, "saves": false, "eva": "setting", "zeb": "later",
			"reply": "looking", "rents": "at_once", "plan": "bas", "from": "any", "desk": "sink"}))
	equal([f["office"]["open_to"], f["clinic"]["meter"]], ["everybody", "mended"], "open to all, and the box forgot")
	equal(f["clinic"]["invoices"].map(func(sent: Dictionary) -> int: return int(sent["amount"])), [900, 4500], "300 off where something went off")


func test_the_old_router_and_no_premises() -> void:
	var f: Dictionary = _firm(_through({"mend": "C", "apart": "Q", "brings": ["r5_attic"], "rents": "never", "saves": false}))
	equal([f["office"]["state"], f["office"]["pages"]], ["offered", ["no_office"]], "she keeps the room")


func test_two_boxes_and_a_router_that_was_bought() -> void:
	var f: Dictionary = _firm(_through({"mend": "D", "apart": "S", "brings": ["r8", "s24v"], "plan": "villa", "desk": "mirrors"}))
	equal(f["office"]["state"], "signed", "the premises are done")


## The old router is in the premises' way when it was used up at the clinic.
func test_the_old_router_and_the_premises() -> void:
	var f: Dictionary = _firm(_through({"mend": "A", "apart": "Q", "brings": ["r5_attic"], "contract": "visit"}))
	check((f["orders"] as Array).any(func(order: Dictionary) -> bool: return str(order.get("site", "")) == "office" and str(order["item"]) == "r5"), "a router was bought")


## Zeb was never spoken to, so nobody has told Eva. The save is taken up again at every step.
func test_told_by_the_player_and_loaded_all_the_way() -> void:
	var story: RefCounted = _through({"hears_zeb": false, "reloads": true, "apart": "R", "brings": ["r8"], "saves": false})
	check((_firm(story)["clinic"]["mails"] as Array).any(func(mail: Dictionary) -> bool: return str(mail["id"]) == "eva_quiet" and str(mail["reply"]) == "tell"), "the player told her")


## Everything was done on the first evening already. Eva still wants it gone through, and it is found to be right.
func test_all_of_it_the_first_evening() -> void:
	var story: RefCounted = _through({"mend": "P"})
	check((_firm(story)["clinic"]["mails"] as Array).any(func(mail: Dictionary) -> bool: return str(mail["id"]) == "eva_ahead"), "she does not say that anybody reaches them")


## The room is rented when the first month has been added up, and then the stage goes on.
func test_the_room_is_rented_later() -> void:
	var f: Dictionary = _firm(_through({"rents": "later", "brings": ["r8"], "apart": "R", "reloads": true}))
	equal([f["office"]["state"], f["office"]["pages"], f["office"]["micke"]], ["signed", ["no_office", "rent"], true], "two pages, and Micke")
