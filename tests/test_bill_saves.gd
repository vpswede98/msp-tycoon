extends "res://tests/case_bill.gd"
## A save in the middle of it goes on from there, one from before it loads as it did, and one that could not have come to be is refused.


func test_every_point_comes_back() -> void:
	var h: GameHost = owes()
	reloaded(h)
	calls_him(h, ["came"])
	reloaded(h)
	does(h, BillCallCommand.new("tomas", "bring"))
	reloaded(h)
	until_day(h, int(bill(h)["comes"]))
	go(h, "office")
	sorts(h)
	reloaded(h)
	bag(h, "say", "hat")
	reloaded(h)
	until_day(h, h._sim.firm.day + 1)
	equal([bill(h)["stage"], bill(h)["accepted"]], ["over", "nothing"], "whoever goes home without an answer took nothing")
	reloaded(h)


func test_off_is_off() -> void:
	spring_opened()
	SpringJob.forced = 0
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save())), "the old save loads")
	until_day(h, GameDate.day_of(2009, 2, 27))
	check(not firm(h).has("spring") and not JSON.stringify(h.to_save()).contains("not paid"), "nothing of it")
	check(not JSON.stringify(h.to_save()["firm"]["customers"]).contains("\"left\""), "nor in what is kept of him")
	SpringJob.forced = 1


func test_january_from_before_it_was_built() -> void:
	var h: GameHost = on("over", "nobody")
	var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	equal(data["firm"]["spring"]["bill"], {}, "a save from January has it empty")
	var other: GameHost = host()
	check(other.load_save(data), "and loads")


func test_spoiled_saves_are_refused() -> void:
	var h: GameHost = owes()
	comes(h)
	sorts(h)
	var values: Dictionary = {"stage": "moon", "way": "moon", "months": [], "comes": -1, "asked": ["moon"], "piles": {"moon": "week"}, "read": ["moon"], "invoice": 7, "accepted": "moon", "wife": "moon", "why": "moon", "hat": true,
			"mails": [{"id": "moon", "day": 1, "at": 1, "lines": [], "replied": -1}], "waited": ["moon"]}
	for key: String in values:
		var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
		data["firm"]["spring"]["bill"][key] = values[key]
		check(not host().load_save(data), "%s: %s" % [key, values[key]])
	var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	(data["firm"]["spring"]["bill"] as Dictionary).erase("piles")
	check(not host().load_save(data), "nothing may be missing")
