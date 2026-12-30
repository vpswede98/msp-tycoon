extends "res://tests/case_night.gd"
## No empty months: from the night without power the player goes home again and again, doing whatever
## there is to do. More than MOST month ends in a row with nothing new to do, and the story has stopped.
## Played as far as there is a story. Where it ends is printed, because the months after that are empty.

const MOST := 2
## What comes back every month. A page to read, a wait or going home is nothing new.
const SAME: PackedStringArray = ["keep_on", "month_page", "month_wait", "month_red"]


func test_something_comes() -> void:
	_months_of({}, "the room rented at once")


func test_something_comes_when_the_room_waits() -> void:
	_months_of({"rents": "later", "brings": ["r5_attic"], "apart": "Q"}, "the room rented later")


func test_something_comes_without_the_room() -> void:
	_months_of({"rents": "never", "contract": "visit"}, "no room")


## Without the room Zeb asks for work before the sawmill has come. The same, when he is told "not now".
func test_something_comes_without_zeb() -> void:
	_months_of({"rents": "later", "brings": ["r5_attic"], "apart": "Q", "zeb_deal": "not_now"}, "the room rented later, without Zeb")
	_months_of({"rents": "never", "contract": "visit", "zeb_deal": "not_now"}, "no room, without Zeb")


func _months_of(route: Dictionary, label: String) -> void:
	var h: GameHost = woken()
	to_morning(h, "after the night")
	var night: int = int(firm(h)["day"])
	var story: RefCounted = (load("res://tests/story2.gd") as GDScript).new()
	(story.get("route") as Dictionary).merge(route, true)
	story.call("play_on", h)
	h = story.get("h") as GameHost
	check((story.get("problems") as Array).is_empty(), "%s: played to the end\n  %s" % [label, "\n  ".join(PackedStringArray(story.get("problems") as Array))])
	check(bool(story.call("is_over")), label + ": the story came to its end")

	var evenings: Array = story.get("evenings") as Array
	var ends: Array = (firm(h)["months"] as Array).map(func(month: Dictionary) -> int: return int(month["day"])).filter(func(day: int) -> bool: return day > night)
	var seen: Dictionary = {}
	var from: int = night
	var empty: int = 0
	var most: int = 0
	var told: PackedStringArray = []
	# The evening a month ends belongs to what came before it: the month is only empty if nothing has come by then.
	for end: int in ends:
		var new: PackedStringArray = []
		for evening: Dictionary in evenings:
			if int(evening["day"]) >= from and int(evening["day"]) <= end:
				for act: String in evening.get("acts", []) as Array:
					if not SAME.has(act) and not Guide.is_idle(act) and not seen.has(act):
						seen[act] = true
						new.append(act)
		from = end + 1
		empty = empty + 1 if new.is_empty() else 0
		most = maxi(most, empty)
		told.append("%s: %s" % [GameDate.of(end)["text"], ", ".join(new) if empty == 0 else "nothing"])
	check(not ends.is_empty(), label + ": a month ended")
	check(most <= MOST, "%s: %d months in a row with nothing new\n  %s" % [label, most, "\n  ".join(told)])

	var last: int = int((evenings[-1] as Dictionary)["day"])
	print("  %s: the story ends on %s, %d evenings and %d days after the night. After that nothing new comes." % [label, GameDate.of(last)["text"], evenings.size(), last - night])
