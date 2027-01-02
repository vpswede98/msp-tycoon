extends "res://tests/case_spring.gd"
## January in a save: switched off it is as if it were not there, every point of it can be saved and loaded, and what cannot have come to be is refused.

const OLD: PackedStringArray = ["v3_zeb", "v5_two_networks", "v5_zeb", "v7_dragan", "v7_july", "v7_nobody", "v8_care_no_glass", "v8_fibre_up", "v9_care_copy"]


func _file(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/%s.json" % name)) as Dictionary


## The switch is the data's here. The whole spring has been open since 2 January 2027.
func test_it_is_on() -> void:
	SpringJob.forced = -1
	check(SpringJob.is_open(), "January is open")


## The version is the only thing the step to 11 changes.
func test_the_step_only_adds() -> void:
	for name: String in OLD:
		var ten: Dictionary = SaveFile.migrate(_file(name))
		check(not ten.is_empty() and int(ten["version"]) == 11, name + " comes to 11")
		ten["version"] = 10
		var eleven: Dictionary = SaveFile.migrate(ten)
		equal(int(eleven["version"]), 11, name + " comes to 11 from 10")
		eleven["version"] = 10
		equal(JSON.stringify(eleven), JSON.stringify(ten), name + " is otherwise the same")


## Off, no state and no save says a word about it, whatever evening it is.
func test_off_there_is_nothing_of_it() -> void:
	spring_opened()
	SpringJob.forced = 0
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save())), "the old save loads")
	go(h, "garage")
	var from: int = h._sim.firm.day
	for _day: int in 220:
		does(h, EndDayCommand.new())
		if h._sim.firm.day > GameDate.day_of(2009, 1, 30):
			break
	check(h._sim.firm.day > GameDate.day_of(2009, 1, 30), "January has gone by from %d: %s" % [from, firm(h)["date"]["text"]])
	check(not firm(h).has("spring"), "not in the state")
	check(not (h.to_save()["firm"] as Dictionary).has("spring"), "not in a save")
	check(not (h.get_state()["place"]["known"] as Array).has(SpringJob.SITE), "not on the map")
	refused(h.submit(ReadLetterCommand.new("homes")), "SPRING_NO_LETTER", "there is no letter", "which")
	refused(h.submit(VisitHomeCommand.new()), "UNKNOWN_PLACE", "nowhere to go")
	refused(h.submit(GoCommand.new(SpringJob.SITE)), "UNKNOWN_PLACE", "and not by the map either", "place")


## An old save has its letters on the first free day, whenever it is.
func test_old_saves_get_there() -> void:
	spring_opened()
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save())), "it loads")
	until_letters(h)
	equal(str(firm(h)["date"]["text"]), "Wednesday 7 January", "the first day it can be")


func _is_the_same(h: GameHost, label: String) -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	var other: GameHost = host()
	check(other.load_save(SaveFile.migrate(saved)), label + " loads")
	equal(JSON.stringify(other.get_state()["firm"].get("spring", {})), JSON.stringify(h.get_state()["firm"].get("spring", {})), label + " is the same afterwards")
	equal(JSON.stringify(other.to_save()), JSON.stringify(h.to_save()), label + " is saved the same again")


func test_every_point_is_saved() -> void:
	for point: String in POINTS:
		_is_the_same(on(point), point)


func test_every_point_with_nobody() -> void:
	for point: String in ["before", "looking", "pad", "answer", "over"]:
		_is_the_same(on(point, "nobody"), point + " alone")


## A save loaded where the switch is off again goes on where it was.
func test_a_begun_january_goes_on_without_the_switch() -> void:
	var h: GameHost = on("before")
	SpringJob.forced = 0
	_is_the_same(h, "before")
	until(h, "morning")


func _spoiled(point: String, change: Callable, label: String) -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(on(point).to_save())) as Dictionary
	change.call(saved)
	var h: GameHost = host()
	var before: String = JSON.stringify(h.to_save())
	check(not h.load_save(saved), "%s: %s is refused" % [point, label])
	equal(JSON.stringify(h.to_save()), before, "%s: %s has changed nothing" % [point, label])


func _in(point: String, key: String, value: Variant) -> void:
	_spoiled(point, func(saved: Dictionary) -> void: saved["firm"]["spring"][key] = value, "%s = %s" % [key, str(value)])


func test_spoiled_ones_are_refused() -> void:
	_in("letters", "stage", "holiday")
	_in("letters", "stage", "none")
	_in("letters", "letters", {})
	_in("letters", "letters", {"homes": {"read": true, "said": [], "answer": "april"}, "shop": {"read": true, "said": [], "answer": ""}})
	_in("letters", "letters", {"homes": {"read": true, "said": ["nonsense"], "answer": ""}, "shop": {"read": true, "said": [], "answer": ""}})
	_in("letters", "visit_day", 3)
	_in("letters", "open_day", "soon")
	_in("letters", "letters_day", 12)
	_in("note", "turn", 7)
	_in("chairs", "note", "torn")
	_in("before", "hired", "jocke")
	_in("before", "tries", -1)
	_in("before", "mails", [{"id": "nobody", "day": 1, "at": 1}])
	_in("over", "first", "shop")
	_spoiled("chairs", func(saved: Dictionary) -> void: saved["firm"]["staff"]["looking"] = false, "a note that is gone")
	_spoiled("before", func(saved: Dictionary) -> void: (saved["firm"]["spring"] as Dictionary).erase("envelope"), "no envelope")
	_spoiled("looking", func(saved: Dictionary) -> void: saved["firm"]["spring"]["stage"] = "pad", "home again and still there")
	_spoiled("pad", func(saved: Dictionary) -> void: saved["firm"]["spring"]["stage"] = "looking", "there and at home")


func _paper(point: String, key: String, value: Variant) -> void:
	_spoiled(point, func(saved: Dictionary) -> void: saved["firm"]["spring"]["envelope"][key] = value, "envelope %s = %s" % [key, str(value)])


func test_a_spoiled_envelope_is_refused() -> void:
	_paper("pad", "seen", ["the_moon"])
	_paper("pad", "found", {"treasure": "looked"})
	_paper("pad", "found", {"pipe": "jocke"})
	_paper("pad", "lines", {"hours": -4})
	_paper("pad", "lines", {"wages": 4})
	_paper("pad", "says", ["day", "day"])
	_paper("pad", "says", ["visitors"])
	_paper("pad", "shut", true)
	_paper("sent", "once", -1)
	_paper("sent", "result", "won")
	_paper("answer", "result", "lost_dear")
	_paper("answer", "result", "perhaps")
	_paper("answer", "monthly", 9999999)


## When Barometerboden has been told no and nothing hangs on the hooks, her call would be the whole day. Then she writes.
func test_a_call_is_never_the_whole_day() -> void:
	var h: GameHost = on("letters")
	answers_letters(h, "wait", "no")
	does(h, SkipNoteCommand.new())
	until(h, "morning")
	does(h, VisitHomeCommand.new())
	does(h, LeaveHomeCommand.new())
	equal(h.get_state()["place"]["at"], "office", "the price is written in our office")
	price(h, ONCE, MONTHLY)
	check(SpringDays.has_more(on("sent")._sim.firm), "with Barometerboden waiting there is more that day")
	check(not SpringDays.has_more(h._sim.firm), "and here there is not")
	until(h, "over")
	var mails: Array = its(h)["mails"]
	equal(mails.map(func(one: Dictionary) -> String: return str(one["id"])), ["manager_wrote"], "she has written")
	check(str(its(h)["envelope"]["result"]).begins_with("won"), "and it is ours")
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "and loaded")


## Each line of the pad by itself. "month" is a word elsewhere in a save, and a number here.
func test_every_line_of_the_pad_is_kept() -> void:
	var h: GameHost = on("pad")
	for line: String in Array(SpringPrice.LINES) + Array(SpringPrice.FIGURES):
		does(h, WritePadCommand.new(line, 40))
		_is_the_same(h, "with the line " + line)
