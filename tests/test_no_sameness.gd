extends "res://tests/case.gd"
## Variety. Every evening has one main thing the player does. Two evenings of mending never follow each other,
## at most one in three is mending, and in any five there is one with the hands, one with people or money, and one that is new or happens once.
## The kinds are a judgement by whoever read the evenings, so they stand here and never in data/.
## A new evening that is not in the table stops this test: whoever builds it has to say what kind it is.

const MEND := "mend"
const HANDS := "hands"
const PEOPLE := "people"
const MONEY := "money"
const NEW := "new"       ## a new place, or something that happens once
const PLAN := "plan"

const MOST_IN_THREE := 1
## From here on. What came before is as it is.
const FROM := "2008-11-29"

## In the order they come in, with the earliest date. "care/..." is a stage in Care.STAGES, "zeb/..." a call in data/zeb_calls.json. An entry with a
## switch counts when the switch is on.
## Who has the phone at night is not here. It is one choice on a paper that waits for the next evening with something else in it, so it is no evening of its own:
## tests/test_phone_paper.gd holds it to that.
const EVENINGS: Array[Array] = [
	# Zeb's first five come one after another when he has begun, whenever that is.
	["2008-08-01", "zeb/florist", [PEOPLE, MEND]],
	["2008-08-04", "zeb/driving", [PEOPLE, MEND]],
	["2008-08-06", "zeb/bowling", [PEOPLE, MEND]],
	["2008-08-11", "zeb/sewing", [PEOPLE, MEND]],
	["2008-08-13", "zeb/two", [PLAN, PEOPLE]],
	["2008-09-08", "care/xray", [MEND]],
	["2008-09-18", "care/log", [NEW]],
	["2008-10-06", "care/copy", [MEND]],
	["2008-10-08", "zeb/league", [PEOPLE, MEND]],
	["2008-10-20", "care/alone", [PLAN, NEW]],
	["2008-10-22", "zeb/letter", [PEOPLE]],
	["2008-11-06", "zeb/alone", [PEOPLE, MEND]],
	["2008-11-18", "zeb/mack", [PLAN]],
	["2008-11-24", "care/papers", [MEND]],
	["2008-11-29", "auction", [NEW, MONEY, HANDS]],
	["2008-12-01", "care/fix", [MEND]],
	["2008-12-02", "care/rest", [PLAN, PEOPLE]],
	["2008-12-03", "mill/list", [MEND]],
	["2008-12-05", "care/night", [NEW, HANDS, PEOPLE]],
	["2008-12-08", "care/monday", [PEOPLE, MONEY]],
	["2008-12-09", "zeb/away", [PEOPLE]],
	["2008-12-17", "care/lamp", [HANDS]],
	["2008-12-19", "zeb/cobbler", [PEOPLE, MEND]],
	["2009-01-02", "care/watched", [NEW]],
	["2009-01-07", "spring/letters", [MONEY, PEOPLE]],
	["2009-01-10", "roofs", [HANDS, NEW, PLAN]],
	["2009-01-13", "spring/chairs", [PEOPLE]],
	["2009-01-19", "spring/home", [NEW, MONEY, HANDS]],
	["2009-01-21", "spring/answer", [MONEY, PEOPLE]],
	["2009-01-28", "spring/shop_day", [NEW, HANDS, PEOPLE, MONEY]],
	["2009-02-10", "spring/standard", [PLAN, PEOPLE, MONEY]],
	["2009-02-26", "spring/bill", [PEOPLE, MONEY, HANDS, NEW]],
	["2009-03-02", "spring/practice", [PEOPLE, PLAN, NEW]],
	["2009-03-09", "spring/everywhere", [MEND, PEOPLE]],
	["2009-03-20", "spring/phone", [NEW, PEOPLE]],
	["2009-04-01", "spring/other", [MONEY, PEOPLE]],
	["2009-04-18", "race", [NEW, HANDS, PEOPLE]],
	["2009-04-25", "spring/last", [HANDS, PEOPLE]],
]


func _is_on(key: String) -> bool:
	return Roofs.is_open() if key == "roofs" else RaceDay.is_open() if key == "race" else Auction.is_open() if key == "auction" else SpringJob.is_open() if key.begins_with("spring/") else true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		SpringJob.forced = -1


## January is in the table before it is in the game.
func test_it_holds_with_january_too() -> void:
	SpringJob.forced = 1
	check(_is_on("spring/home"), "it is on")
	test_never_two_of_mending_in_a_row()
	test_what_five_evenings_hold()
	var checked: Array = EVENINGS.map(func(evening: Array) -> String: return evening[1])
	for evening: String in ["letters", "chairs", "home", "answer", "shop_day", "standard", "bill", "practice", "everywhere", "phone", "other", "last"]:
		check(checked.has("spring/" + evening), evening + " is in the table")
	SpringJob.forced = -1


func _main(evening: Array) -> String:
	return str((evening[2] as Array)[0])


func test_every_evening_has_a_kind() -> void:
	var known: Array = EVENINGS.map(func(evening: Array) -> String: return evening[1])
	for stage: String in Care.STAGES:
		check(stage == "none" or known.has("care/" + stage), "care/%s is in the table" % stage)
	var calls: Dictionary = OutWork.read_file(Zeb.CALLS_PATH)["calls"]
	for call: String in calls:
		check(known.has("zeb/" + call), "zeb/%s is in the table" % call)
	var last: String = ""
	for evening: Array in EVENINGS:
		check(str(evening[0]) >= last, "%s is in its place" % evening[1])
		last = str(evening[0])


func test_never_two_of_mending_in_a_row() -> void:
	var before: Array = []
	for evening: Array in EVENINGS.filter(func(one: Array) -> bool: return _is_on(str(one[1]))):
		if not before.is_empty() and str(evening[0]) >= FROM:
			check(not (_main(before) == MEND and _main(evening) == MEND), "%s on %s and %s on %s are both mending" % [before[1], before[0], evening[1], evening[0]])
		before = evening


func test_what_five_evenings_hold() -> void:
	var on: Array = EVENINGS.filter(func(one: Array) -> bool: return _is_on(str(one[1])))
	for i: int in on.size():
		if str((on[i] as Array)[0]) < FROM or i < 4:
			continue
		var five: Array = on.slice(i - 4, i + 1)
		var kinds: Array = []
		for evening: Array in five:
			kinds.append_array(evening[2] as Array)
		var label: String = "the five up to %s on %s" % [(on[i] as Array)[1], (on[i] as Array)[0]]
		check(kinds.has(HANDS), label + " have one with the hands")
		check(kinds.has(PEOPLE) or kinds.has(MONEY), label + " have one with people or money")
		check(kinds.has(NEW), label + " have one that is new or happens once")
		if i >= 6:
			var mending: int = on.slice(i - 5, i + 1).filter(func(one: Array) -> bool: return _main(one) == MEND).size()
			check(mending <= MOST_IN_THREE * 2 + 1, "%s: %d of six are mending" % [label, mending])
