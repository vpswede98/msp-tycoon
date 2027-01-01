extends "res://tests/case_phone.gd"
## The paper about who has the phone at night is one choice, and no evening of its own: it waits for the next evening with something else in it and brings nobody in. See PhoneRota.

const MOST_EVENINGS := 12
## A line about that night can be heard three days after it or twelve.
const NO_DAY: PackedStringArray = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "weekend", "yesterday", "last night", "next week", "this week", "{"]


func _copy(h: GameHost) -> GameHost:
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads")
	return out


## The same save with the player's name already on the paper.
func _written(h: GameHost) -> GameHost:
	var out: GameHost = _copy(h)
	PhoneRota.set_to(out._sim.firm, PhoneRota.PLAYER)
	return _copy(out)


## On the Monday itself, where a game from before this was: nobody goes there by themselves any more.
func _on_its_monday(first: String = "homes") -> GameHost:
	var h: GameHost = night(first)
	PhoneNight.leave(h._sim)
	h._sim.end_day(PhoneWeek.monday(h._sim.firm))
	h = _copy(h)
	equal([str(GameDate.of(h._sim.firm.day)["text"]), str(phone(h)["stage"])], [str(GameDate.of(PhoneWeek.monday(h._sim.firm))["text"]), "monday"], first + ": the Monday, and the paper hangs there")
	return h


func test_nobody_knows_of_a_day_for_it() -> void:
	var h: GameHost = night()
	equal(PhoneWeek.waiting(h._sim.firm), [], "nothing in the calendar that night")
	check(int(firm(h)["rest"]["day"]) >= PhoneWeek.monday(h._sim.firm), "the way home leads past the weekend: " + str(firm(h)["rest"]["text"]))
	to_monday(h)
	equal(PhoneWeek.waiting(h._sim.firm), [], "nor afterwards")


## With and without the paper the player comes back on the same evening.
func test_it_brings_nobody_in() -> void:
	for first: String in ["homes", "shop"]:
		var h: GameHost = _on_its_monday(first)
		var without: GameHost = _written(h)
		equal(firm(h)["rest"]["text"], firm(without)["rest"]["text"], first + ": the calendar names the same day")
		does(h, EndDayCommand.new())
		does(without, EndDayCommand.new())
		equal(str(GameDate.of(h._sim.firm.day)["text"]), str(GameDate.of(without._sim.firm.day)["text"]), first + ": and that is where both come")


func test_the_night_leads_to_an_evening_with_something_in_it() -> void:
	for first: String in ["homes", "shop"]:
		var h: GameHost = night(first)
		var events: Array = to_monday(h)
		var day: int = h._sim.firm.day
		check(day >= PhoneWeek.monday(h._sim.firm), first + ": nobody gets up in that weekend: " + str(GameDate.of(day)["text"]))
		check(day > PhoneWeek.monday(h._sim.firm) or not EndDayCommand._is_free(h.get_state()), first + ": nor on the Monday for the paper alone")
		equal(phone(h)["rota"], "", first + ": nobody has written on it")
		if GuidePhone.is_for_today(h.get_state()):
			equal(events.filter(func(one: Dictionary) -> bool: return str(one["type"]) == "phone_rota").map(func(one: Dictionary) -> int: return int(one["day"])), [day], first + ": the black card says that it hangs there, once and today")


## It comes on the card before the evening is over. While something else is on the card nothing is decided by going home, and when it is the paper the player's name stands.
func test_whoever_goes_past_it_keeps_the_phone() -> void:
	for first: String in ["homes", "shop"]:
		var h: GameHost = _on_its_monday(first)
		var cards: PackedStringArray = []
		for _evening: int in MOST_EVENINGS:
			if not Sites.is_ours(h._sim, h._sim.place):
				go(h, "garage")
			go(h, "office")
			var step: String = Guide.step(h.get_state())
			cards.append(step)
			var rest: Dictionary = firm(h)["rest"]
			does(h, EndDayCommand.new(h._sim.firm.day + 1))
			if step == "phone_rota":
				equal(bool(rest["waits"]), true, first + ": the calendar says that it isn't done")
				equal([str(phone(h)["stage"]), str(phone(h)["rota"])], ["after", "player"], first + ": the name that was there stays")
				break
			equal([str(phone(h)["stage"]), str(phone(h)["rota"])], ["monday", ""], "%s: it still hangs there after %s" % [first, step])
		check(cards.has("phone_rota"), "%s: it has been on the card: %s" % [first, cards])
		check(Guide.step(h.get_state()) != "phone_rota", first + ": and is not there again")


## A save from when the paper had the Monday for itself, left once already.
func test_an_old_save_goes_on() -> void:
	var h: GameHost = _on_its_monday()
	h._sim.firm._seen[Firm.LEFT + "phone_rota"] = true
	h = _copy(h)
	equal([str(phone(h)["stage"]), GuidePhone.step(h.get_state())], ["monday", "phone_rota"], "the paper is there to be written on")
	var written: GameHost = _copy(h)
	go(written, "office")
	does(written, PhoneRotaCommand.new("jocke"))
	equal(phone(written)["rota"], "jocke", "and can be")
	var from: int = h._sim.firm.day
	does(h, EndDayCommand.new())
	check(h._sim.firm.day > from, "the days go on")
	_copy(h)


func test_what_jocke_says_holds_on_any_day() -> void:
	for first: String in ["homes", "shop"]:
		var h: GameHost = night(first)
		var lines: Dictionary = PhoneWeek.words()["jocke_monday"]
		for key: String in lines:
			var said: String = PhoneWeek.fill(h._sim.firm, str(lines[key]))
			for word: String in NO_DAY:
				check(not said.to_lower().contains(word), "%s, %s: says \"%s\": %s" % [first, key, word, said])
