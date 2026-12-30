extends "res://tests/case.gd"
## What the next two of Zeb's stories stand on: which call comes next when one of the earlier ones was not open, and saves with any of them in it.
## The call at Bergs Mack is not written yet, so its id is put into the list here when the data has none.

var _calls: Dictionary = {}


## `c`, `d`, `e`: 1 is open, 0 is shut.
func open_it(c: int, d: int, e: int = 0) -> void:
	Zeb.forced = 1
	Zeb.autumn_forced = 1
	ZebDays.forced = 1
	ZebAlone.forced = c
	ZebSame.forced = d
	ZebAway.forced = e
	if _calls.is_empty():
		_calls = OutWork.read_file(Zeb.CALLS_PATH)
		OutWork._files[Zeb.CALLS_PATH] = _calls.merged({"autumn_d": [ZebSame.ID]}, true)


func close_it() -> void:
	Zeb.forced = -1
	Zeb.autumn_forced = -1
	ZebDays.forced = -1
	ZebAlone.forced = -1
	ZebSame.forced = -1
	ZebAway.forced = -1
	if not _calls.is_empty():
		OutWork._files[Zeb.CALLS_PATH] = _calls
		_calls = {}


func finished(ids: Array) -> Array:
	return ids.map(func(id: String) -> Dictionary: return {"id": id, "day": 1, "halves": 1, "billed": 1, "amount": 1, "parts": 0, "told": {}, "tries": 0, "blind": 0})


func with_done(ids: Array) -> Zeb:
	var zeb := Zeb.new()
	zeb.stage = Zeb.WORKS
	zeb.deal = "both"
	zeb.since = 1
	zeb.done = finished(ids)
	return zeb


## Through JSON, as a file does it.
func loads(zeb: Zeb, change: Dictionary = {}) -> bool:
	var data: Dictionary = JSON.parse_string(JSON.stringify(zeb.to_save().merged(change, true)))
	return Zeb.new().load_save(data)


func up_to(id: String) -> Array:
	return Zeb.all_order().slice(0, Zeb.all_order().find(id) + 1)


# ---------------------------------------------------------------------------

func test_both_wait_for_their_switches() -> void:
	close_it()
	var switches: Dictionary = OutWork.read_file(OutWork.PATH)
	check(switches.has("open_zeb_d") and switches.has("open_zeb_e"), "both have a switch")
	equal([ZebSame.is_open(), ZebAway.is_open()], [bool(switches["open_zeb_d"]), bool(switches["open_zeb_e"])], "and it decides")
	open_it(1, 0, 0)
	check(not ZebSame.is_open() and not ZebAway.is_open(), "off")
	check(not Zeb.order().has(ZebSame.ID) and Zeb.all_order().has(ZebSame.ID), "nobody meets it, and a save can still hold it")
	open_it(1, 1, 1)
	check(ZebSame.is_open() and ZebAway.is_open(), "on")
	equal(Zeb.order(), Zeb.all_order(), "all of them come")
	Zeb.autumn_forced = 0
	check(not ZebSame.is_open() and not ZebAway.is_open(), "never without the autumn")
	Zeb.autumn_forced = 1
	Zeb.forced = 0
	check(not ZebSame.is_open() and not ZebAway.is_open(), "and never without Zeb")
	close_it()


func test_nothing_comes_of_the_day_he_is_away_while_it_is_shut() -> void:
	open_it(1, 0, 0)
	var h: GameHost = host()
	equal(ZebAway.new_day(h._sim), [] as Array[Dictionary], "no morning")
	equal(ZebAway.waiting(h._sim.firm), [] as Array[Dictionary], "nothing in the calendar")
	equal(ZebAway.snapshot(h._sim), {}, "nothing in the state")
	for site: String in ["driving", "sewing", NetworkSim.GARAGE]:
		check(not ZebAway.is_down(h._sim, site), site + ": the line is not down")
	close_it()


func test_which_call_comes_next() -> void:
	open_it(1, 1)
	equal(with_done([]).next_id(), str(Zeb.summer()[0]), "the first one")
	var all: Array = Zeb.all_order()
	for at: int in all.size():
		equal(with_done(all.slice(0, at + 1)).next_id(), str(all[at + 1]) if at + 1 < all.size() else "", "after %s" % all[at])
	open_it(0, 1)
	equal(with_done(up_to("letter")).next_id(), ZebSame.ID, "the one that is shut is passed over")
	open_it(1, 1)
	equal(with_done(up_to("letter") + [ZebSame.ID]).next_id(), "", "and it does not come when it opens afterwards")
	open_it(1, 0)
	equal(with_done(up_to(ZebAlone.ID)).next_id(), "", "the last one is shut")
	open_it(0, 0)
	equal(with_done(up_to("letter")).next_id(), "", "both are shut")
	equal(with_done(up_to(ZebAlone.ID)).next_id(), "", "also for whoever has done one of them")
	ZebDays.forced = 0
	ZebSame.forced = 1
	equal(with_done(up_to("league")).next_id(), ZebSame.ID, "two in a row can be passed over")
	close_it()


## Whatever is finished under one set of switches loads under all of them.
func test_a_save_loads_whatever_is_open() -> void:
	var stories: Array = []
	for bits: int in 8:
		open_it(bits & 1, (bits >> 1) & 1)
		ZebDays.forced = (bits >> 2) & 1
		for count: int in Zeb.order().size() + 1:
			if not stories.has(Zeb.order().slice(0, count)):
				stories.append(Zeb.order().slice(0, count))
	check(stories.has(up_to("letter") + [ZebSame.ID]), "one without the sewing machine shop is among them")
	for bits: int in 16:
		open_it(bits & 1, (bits >> 1) & 1, (bits >> 2) & 1)
		ZebDays.forced = (bits >> 3) & 1
		for story: Array in stories:
			check(loads(with_done(story)), "%s with switches %d" % [story, bits])
	close_it()


func test_an_order_that_cannot_be_is_refused() -> void:
	open_it(1, 1)
	var summer: Array = Zeb.summer()
	for wrong: Array in [[summer[1]], [summer[0], summer[2]], [summer[1], summer[0]], [ZebSame.ID], summer.slice(0, 4) + ["league"], summer + ["letter", "league"],
			up_to("letter") + [ZebSame.ID, ZebAlone.ID], [summer[0], summer[0]], ["nobody"]]:
		check(not loads(with_done(wrong)), "not %s" % [wrong])
	var call: Dictionary = {"id": ZebAlone.ID, "state": Zeb.WANTS, "minutes": 0, "told": {"asked": "1"}, "said": [], "asks": {}, "tries": 0, "blind": 0, "missed": 0, "days": 0, "ok": [], "bought": [], "paper": 0}
	check(loads(with_done(up_to("letter")), {"call": call}), "the next one has begun")
	check(not loads(with_done(up_to(ZebAlone.ID)), {"call": call}), "not one that is finished")
	check(not loads(with_done(up_to("letter") + [ZebSame.ID]), {"call": call}), "not one that was passed over")
	close_it()


func test_what_is_kept_of_the_day_he_is_away() -> void:
	open_it(1, 0, 0)
	var fresh: Dictionary = Zeb.new().to_save()
	equal([fresh["boy"], fresh["form"]], [{}, {}], "nothing to begin with")
	var old: Dictionary = JSON.parse_string(JSON.stringify(with_done(up_to("league")).to_save()))
	old.erase("boy")
	old.erase("form")
	var zeb := Zeb.new()
	check(zeb.load_save(old), "a save from before it loads")
	equal([zeb.boy, zeb.form], [{}, {}], "and has nothing of it")
	var boy: Dictionary = {"state": ZebAway.OPEN, "day": 340, "asked": ["lamp", "label"], "seen": ["him"], "sent": false}
	var form: Dictionary = {"state": ZebAway.WAITS, "day": 350}
	for e: int in 2:
		ZebAway.forced = e
		zeb = Zeb.new()
		check(zeb.load_save(JSON.parse_string(JSON.stringify(with_done(up_to("league")).to_save().merged({"boy": boy, "form": form}, true))) as Dictionary), "one from the middle of it loads, %d" % e)
		equal([zeb.boy, zeb.form], [boy, form], "as it was, %d" % e)
	zeb.reset()
	equal([zeb.boy, zeb.form], [{}, {}], "a new game has nothing of it")
	for change: Dictionary in [{"state": "down"}, {"day": -1}, {"day": 1.5}, {"day": "1"}, {"asked": ["who"]}, {"asked": ["lamp", "lamp"]}, {"seen": [1]}, {"seen": "him"}, {"sent": 1}, {"more": 1}]:
		check(not ZebAway.check_save(boy.merged(change, true), {}), "not with %s" % change)
		check(not loads(with_done([]), {"boy": boy.merged(change, true)}), "nor in a save: %s" % change)
	for wrong: Variant in [{"state": ZebAway.OPEN, "day": 1}, {"state": ZebAway.DONE}, {"day": 1}, [], null, 1]:
		check(not ZebAway.check_save({}, wrong), "not a call with %s" % [wrong])
	check(not ZebAway.check_save(null, {}) and not ZebAway.check_save([], {}), "nor a day that is nothing")
	check(ZebAway.check_save({}, {}), "none of it is all right")
	close_it()


func test_the_games_of_others_load() -> void:
	equal(SaveFile.VERSION, 10, "the format has the same number")
	for name: String in ["v7_july", "v8_fibre_up", "v9_care_copy"]:
		for on: int in 2:
			open_it(on, on, on)
			var h: GameHost = host()
			check(h.load_save(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/%s.json" % name)) as Dictionary), "%s loads, %d" % [name, on])
			equal([h._sim.firm.zeb.boy, h._sim.firm.zeb.form], [{}, {}], "%s has nothing of it, %d" % [name, on])
			var again: GameHost = host()
			check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "%s loads again, %d" % [name, on])
			equal(again._sim.firm.zeb.to_save(), h._sim.firm.zeb.to_save(), "%s is the same, %d" % [name, on])
	close_it()
