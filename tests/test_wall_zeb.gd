extends "res://tests/case_zeb.gd"
## What is drawn while Zeb calls from a customer hangs on the office wall afterwards.

const SchoolStory := preload("res://tests/story_school.gd")
## The paper he takes with him to the cellar.
const PAPER: Array = ["old_out", "new_in", "card_on", "pcs_on", "try_card", "back"]


func _hangs(h: GameHost) -> Array[String]:
	return WallSheets.pinned(h.get_state()).filter(func(sheet: String) -> bool: return sheet.begins_with(WallSheets.CALL))


## With a paper there is nothing to say on the phone. He goes down with it, and calls when he has come up.
func _gives_paper(h: GameHost) -> void:
	does(h, WriteSlipsCommand.new(PAPER))
	does(h, HangUpZebCommand.new("take"))


func _calls_again(h: GameHost) -> void:
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())


## All calls that are open are over. With `school` the room there has been drawn too.
func all_have_rung(school: bool = false) -> GameHost:
	var h: GameHost
	if school:
		# The school's story runs into the clinic's autumn. Nobody plays its evenings here, and Zeb is not to call during one.
		Care.forced = 0
		var story := SchoolStory.new()
		story.play_school(firm_ready())
		check(story.failures.is_empty(), "\n".join(story.failures))
		h = story.h
		# The story goes by what it knows. Whoever walks about there gets it on paper.
		for id: String in ["s_box", "s_pc12"]:
			h._sim.firm.school.look_at(id, str((device(h, id)["lan"] as Dictionary).get("ip", "")) if id == "s_box" else "")
		Zeb.forced = 1
		until(h, func() -> bool: return z(h).get("stage", "") == Zeb.ASKED)
	else:
		h = written()
	does(h, SettleZebCommand.new("both"))
	for id: String in Zeb.order():
		until(h, func() -> bool: return bool(z(h)["rings"]))
		does(h, AnswerZebCommand.new())
		if Zeb.info(id).has("slips"):
			_gives_paper(h)
			_calls_again(h)
		else:
			solve(h, WAYS[id][0])
		does(h, HangUpZebCommand.new("done"))
	Care.forced = -1
	return h


## The summer's, the league, and the flower shop once more.
func test_it_hangs_when_he_has_hung_up() -> void:
	_all_hang(0, 0, "letter")


## And the sewing machine shop once more, when that one is open.
func test_the_sewing_shop_has_a_place_too() -> void:
	_all_hang(1, 0, "alone")


## And the petrol station with its car wash.
func test_the_petrol_station_has_a_place_too() -> void:
	_all_hang(1, 1, "mack")


## `last` is the call that all this ends with.
func _all_hang(alone: int, same: int, last: String) -> void:
	var h: GameHost = written()
	Zeb.autumn_forced = 1
	ZebDays.forced = 1
	ZebAlone.forced = alone
	ZebSame.forced = same
	var count: int = Zeb.order().size()
	equal(Zeb.order()[-1], last, "all of them come")
	does(h, SettleZebCommand.new("both"))
	check(str(firm(h)["office"]["desk"]) != "", "the firm has its desk at the office by then")
	var before: Array[String] = []
	for id: String in Zeb.order():
		until(h, func() -> bool: return bool(z(h)["rings"]))
		does(h, AnswerZebCommand.new())
		look_around(h)
		equal(_hangs(h), before, "%s: he is still on the line" % id)
		if Zeb.info(id).has("slips"):
			_gives_paper(h)
			equal([_hangs(h), z(h)["drawings"].has(id)], [before, false], "%s: he is in the cellar, and nobody knows how it went" % id)
			_calls_again(h)
			equal(_hangs(h), before, "%s: he is on the line again" % id)
		else:
			for one: Array in WAYS[id][0]:
				tell(h, one)
		if bool(call_of(h).get("paper", false)):
			does(h, HangUpZebCommand.new("take"))
			equal([_hangs(h), z(h)["drawings"].has(id)], [before, true], "%s: he goes back tomorrow, so it lies in the folder and not on the wall" % id)
			until(h, func() -> bool: return bool(z(h)["rings"]))
			does(h, AnswerZebCommand.new())
		does(h, HangUpZebCommand.new("done"))
		before.append(WallSheets.CALL + id)
		equal(_hangs(h), before, "%s: it is over, and the ones before stay where they are" % id)
	var drawn: String = JSON.stringify(z(h)["drawings"])
	var again := GameHost.new(1)
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads")
	equal([_hangs(again), JSON.stringify(z(again)["drawings"])], [before, drawn], "the same hang there after loading")
	for day: int in 3:
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal(JSON.stringify(z(h)["drawings"]), drawn, "and they stay as they were when he hung up")
	_have_places(h.get_state(), count)
	Zeb.autumn_forced = -1
	ZebDays.forced = -1
	ZebAlone.forced = -1
	ZebSame.forced = -1


## None of them hangs where another one does. With too few places the wall begins from the first one again.
func _have_places(state: Dictionary, count: int) -> void:
	var wall := PaperWall.new()
	wall._state = state
	var spots: Array = []
	for sheet: String in WallSheets.pinned(state).filter(func(one: String) -> bool: return one.begins_with(WallSheets.CALL)):
		var at: Array = wall._spot_of(sheet)["at"]
		check(not spots.has(at), "%s has a place of its own" % sheet)
		spots.append(at)
	equal(spots.size(), count, "all of them hang there")
	wall.free()


## A firm at its office where every call there is has been finished, and Zeb has told about the network he made by himself, or not.
func _all_done(form: String) -> Dictionary:
	var state: Dictionary = written().get_state().duplicate(true)
	state["firm"]["office"]["desk"] = "desk"
	state["firm"]["pocket"] = []
	state["firm"]["zeb"]["calls"] = Zeb.all_order().map(func(id: String) -> Dictionary: return {"id": id})
	var shop: Dictionary = {"title": "Viklunds Skomakeri", "customer": "Börje Viklund", "date": "19 December 2008"} if form == ZebAway.DONE else {}
	state["firm"]["zeb"]["away"] = {"boy": {}, "form": {"state": form, "shop": shop, "folder_text": "It worked."}} if form != "" else {}
	return state


## The one he drew by himself hangs with the others when he has told about it, and not a day before.
func test_his_own_drawing_has_a_place() -> void:
	var own: String = WallSheets.CALL + str(OutWork.read_file(WallSheets.OWN_PATH)["own_drawing"]["id"])
	var calls: int = Zeb.all_order().size()
	for form: String in ["", ZebAway.RINGS]:
		var before: Dictionary = _all_done(form)
		check(not WallSheets.sheets(before).has(own), "nobody knows of it yet: '%s'" % form)
		check(WallSheets.own_drawing(before["firm"]["zeb"]).is_empty(), "and it is not in the folder: '%s'" % form)
		_have_places(before, calls)
	var after: Dictionary = _all_done(ZebAway.DONE)
	equal(WallSheets.sheets(after)[-1], own, "it is the last one")
	_have_places(after, calls + 1)
	equal(WallSheets.call_drawing(after["firm"]["zeb"], own.trim_prefix(WallSheets.CALL))["title"], "Viklunds Skomakeri", "and it says whose it is")
	equal(own.trim_prefix(WallSheets.CALL), ZebAway.words()["form"]["shop"]["id"], "with one name for it everywhere")
	var wall := PaperWall.new()
	wall._state = after
	check(wall._made_from(own) != 0 and wall._papers_of(own).size() == 1, "the wall can draw it too")
	wall.free()


## With the switch off there is nothing about it in the state.
func test_nothing_of_it_with_the_switch_off() -> void:
	ZebAway.forced = 0
	var h: GameHost = written()
	ZebAway.forced = 0
	h._sim.firm.zeb.form = {"state": ZebAway.DONE, "day": h._sim.firm.day}
	check(WallSheets.own_drawing(h.get_state()["firm"]["zeb"]).is_empty(), "no drawing of his own")
	ZebAway.forced = -1


func test_with_the_switch_off_there_are_six() -> void:
	Zeb.autumn_forced = 1
	ZebDays.forced = 0
	ZebSame.forced = 0
	check(Zeb.order().size() == 6 and not Zeb.order().has("letter"), "the flower shop does not call again: %s" % [Zeb.order()])
	Zeb.autumn_forced = -1
	ZebDays.forced = -1
	ZebSame.forced = -1


## The note is about the change while he is at the flower shop, and about the phone everywhere else.
func test_the_note_is_about_the_call() -> void:
	for one: Array in [["letter", "change_in_use"], ["alone", "by_phone"], ["florist", "by_phone"]]:
		equal(GuideSites.note_of({"firm": {"zeb": {"call": {"id": one[0]}}}}, "zeb_on_phone"), one[1], str(one[0]))
	# The one about the printer would say what is wrong, so it waits until that is on the drawing.
	for one: Array in [[[], "by_phone"], [["a_print"], "by_phone"], [["a_temp"], "by_phone"], [["a_print", "a_temp"], "static_in_pool"], [["a_box"], "static_in_pool"]]:
		var things: Array = ["a_box", "a_print", "a_temp"].map(func(id: String) -> Dictionary:
			var knows: bool = (one[0] as Array).has(id)
			return {"id": id, "lends": {"known": knows, "text": ""}} if id == "a_box" else {"id": id, "address": {"known": knows, "text": ""}})
		equal(GuideSites.note_of({"firm": {"zeb": {"call": {"id": "alone", "drawing": {"things": things}}}}}, "zeb_on_phone"), one[1], "alone, and he has told of %s" % [one[0]])
	equal(GuideSites.note_of({"firm": {"zeb": {"call": {}}}}, "zeb_send"), "by_phone", "nobody is on the phone")
	equal(GuideSites.note_of({"firm": {}}, "school_renew"), "ask_again", "and Zeb has nothing to do with it")
	for id: String in GuideSites.CALL_NOTES.values():
		check(FileAccess.file_exists("res://data/notes/%s.json" % id), id + " is there")


func test_each_has_a_name() -> void:
	var names: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/place_prompts.json")) as Dictionary)["wall"]["names"]
	for id: String in Zeb.all_order():
		check(names.has(WallSheets.CALL + id), "%s has a name on the wall" % id)
	var own: String = str(OutWork.read_file(WallSheets.OWN_PATH)["own_drawing"]["id"])
	check(names.has(WallSheets.CALL + own), "and so has the one he drew by himself")
	check(not Zeb.all_order().has(own), "which is no call")


## What he was told to write down after every job he has written down at the shoe repair shop too, and nothing of it when it was something else.
func test_what_he_wrote_down_stands_under_his_own_drawing() -> void:
	var own: Dictionary = WallSheets.own_drawing(_all_done(ZebAway.DONE)["firm"]["zeb"])
	for notes: Array in [[ZebAway.OUTSIDE, "done"], ["cables", "done"]]:
		var folder := DrawingsSheet.new()
		folder._zeb = {"notes": notes, "calls": []}
		folder._own = own
		var line: String = folder._outside(str(own["id"]))
		equal([line.contains(str(own["outside"]["address"])), line.contains(str(own["outside"]["box"]))], [notes.has(ZebAway.OUTSIDE), notes.has(ZebAway.OUTSIDE)], "%s: %s" % [notes, line])
		folder.free()
