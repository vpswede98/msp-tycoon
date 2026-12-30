extends "res://tests/case_care_c3.gd"
## Saved and loaded at every step of the two evenings after the Monday, with "open_c3" on and off: the same state, the same save, and the same end.

## A game that was played to 25 September 2008. It is only read.
const REAL := "res://tests/saves/v8_september.json"
## Something on the internet that always answers and is not the clinic.
const OTHER := "198.51.100.53"


## Loads whatever the switch says, and goes on with it on.
func _both_ways(h: GameHost, about: String) -> GameHost:
	var saved: String = JSON.stringify(h.to_save())
	for on: int in [0, 1]:
		Care.forced_c3 = on
		var out: GameHost = host()
		if check_that(out.load_save(JSON.parse_string(saved) as Dictionary), "%s loads, %d" % [about, on]):
			equal(JSON.stringify(out.to_save()), saved, "%s would save the same, %d" % [about, on])
		reloaded(h)
	return reloaded(h)


func check_that(is_so: bool, about: String) -> bool:
	check(is_so, about)
	return is_so


func _hang(h: GameHost) -> void:
	does_or(h, HangLampCommand.new(), func() -> void: care_of(h).lamp["hangs"] = true)


func _watch(h: GameHost, to: String, label: String) -> void:
	var today: int = int(firm(h)["day"])
	var is_set: bool = does_or(h, SetWatchCommand.new(1, "server", to, "ping", 0, label, OutWork.OFFICE_PC), func() -> void:
		care_of(h).watches = [{"id": 1, "from": "server", "to": to, "ask": "ping", "port": 0, "label": label, "since": today}])
	if not is_set:
		care_of(h).done["lamp"] = today


func test_the_evening_of_the_lamp() -> void:
	var h: GameHost = at("lamp")
	go(h, "garage")
	equal(GuideCare.step(h.get_state()), "lamp_ask", "it is at the office")
	h = _both_ways(h, "lamp_ask")
	go(h, "office")
	equal(GuideCare.step(h.get_state()), "lamp_hang", "on the counter")
	h = _both_ways(h, "lamp_hang")
	_hang(h)
	equal(GuideCare.step(h.get_state()), "lamp_watch", "and dark")
	h = _both_ways(h, "lamp_watch")
	check(bool(care_of(h).lamp["hangs"]), "it still hangs")
	_watch(h, Ip.to_text(CareDoor.clinic_address(h._sim)), "clinic")
	check(care_of(h).is_done("lamp"), "it shows the clinic")
	h = _both_ways(h, "the lamp is done")
	equal([care_of(h).watches.size(), care_of(h).watches[0]["label"]], [1, "clinic"], "what it watches")


func test_the_evening_it_turns_red() -> void:
	var h: GameHost = at("watched")
	check(CareTalk.is_lamp_day(care_of(h).day), "somebody watched the clinic, so it is that Friday: " + str(firm(h)["date"]["text"]))
	h = _both_ways(h, "red, in the garage")
	go(h, "office")
	h = _both_ways(h, "red, at the office")
	for line: String in ["right", "cupboard"]:
		does_or(h, CallClinicCommand.new(line), func() -> void: CareTalk.call_clinic(h._sim, line))
		h = _both_ways(h, "in the middle of the call")
	equal(CareTalk.clinic_lines(h._sim), ["plug"], "what has been said is not said again")
	var is_said: bool = does_or(h, CallClinicCommand.new("plug"), func() -> void: CareTalk.call_clinic(h._sim, "plug"))
	if not is_said:
		care_of(h).done["watched"] = int(firm(h)["day"])
	check(care_of(h).is_done("watched"), "it is over")
	h = _both_ways(h, "the end")
	check(SiteTalk.is_by_the_lamp(h.get_state()), "Jocke still stands there")
	for step: String in ["waits_elsewhere", "quiet_office"]:
		var said: String = SiteLines.step(h.get_state(), {}, step, "say")
		check(said != "" and not said.contains("computer online"), "%s: that was another evening: %s" % [step, said])
	end_day(h)
	_both_ways(h, "the day after")


## Nobody watches the clinic. The plug is out from the Friday on and nothing is said, until they open and Birgitta calls.
func test_the_weekend_nobody_sees_it() -> void:
	var h: GameHost = at("lamp")
	go(h, "office")
	_hang(h)
	_watch(h, OTHER, "")
	check(care_of(h).is_done("lamp"), "something is watched")
	go(h, "garage")
	var silent: int = 0
	for _day: int in 40:
		if care_of(h).stage == "watched":
			break
		end_day(h)
		if care_of(h).stage == "lamp" and str(care_of(h).lamp["off"]) != "":
			silent += 1
			check(GuideCareC3.step(h.get_state()) == "" and not bool(c(h)["rings"]), "nobody says a word of it")
			for secret: String in ["off", "off_day", "off_at"]:
				check(not (c(h)["lamp"] as Dictionary).has(secret), secret + " is not told")
			h = _both_ways(h, "the weekend")
	if not check_that(care_of(h).stage == "watched", "the clinic opens again"):
		return
	check(silent > 0, "there was a weekend in between")
	check(not CareTalk.is_lamp_day(care_of(h).day) and bool(c(h)["rings"]), "Birgitta calls: " + str(firm(h)["date"]["text"]))
	h = _both_ways(h, "Birgitta calls")
	equal(GuideCare.step(h.get_state()), "lamp_call", "the phone")
	equal(Guide.step(h.get_state()), "lamp_call", "the full guide points at the phone")
	does(h, AnswerPhoneCommand.new("since"))
	h = _both_ways(h, "in the middle of her call")
	equal(does(h, AnswerPhoneCommand.new("plug")).get("ends", false), true, "she has found it")
	check(care_of(h).is_done("watched") and not bool(c(h)["rings"]), "it is over")
	h = _both_ways(h, "after her call")
	equal(CareLines._lamp_remark(h.get_state()), "lamp_last_away", "and Jocke asks")


## Only a copy in memory: the file is never written.
func test_the_game_of_25_september() -> void:
	var text: String = FileAccess.get_file_as_string(REAL)
	Care.forced = -1
	Care.forced_c2 = -1
	Zeb.forced = -1
	ZebDays.forced = -1
	Staff.forced = -1
	for on: int in [0, 1]:
		Care.forced_c3 = on
		var h: GameHost = host()
		if check_that(h.load_save(SaveFile.migrate(JSON.parse_string(text) as Dictionary)), "it loads, %d" % on):
			reloaded(h)
			equal([care_of(h).lamp, care_of(h).watches], [{}, []], "with no lamp")
			equal(GuideCareC3.step(h.get_state()), "", "and nobody speaks of one")
			end_day(h)
			reloaded(h)
	equal(FileAccess.get_file_as_string(REAL), text, "the file is as it was")
