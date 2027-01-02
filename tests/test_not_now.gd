extends "res://tests/case_zeb.gd"
## Zeb is told "not now". No stretch after that is much longer than two weeks, a customer calls in vain once and no more, Zeb writes again that
## evening, and the choice stays open.

const Days := preload("res://tests/story_days.gd")
const MOST := 16
## From here the clinic's autumn has evenings of its own, which are not played here: see test_autumn_together.
const AUTUMN := [2008, 8, 28]


## Somebody who says "not now" to every mail, also the one that comes when a customer has called in vain.
class Refuses:
	extends "res://tests/story_days.gd"

	func _go_home() -> bool:
		if Guide.step(h.get_state()) == "zeb_lost":
			does(h, SettleZebCommand.new("not_now"))
		return super()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		SpringJob.forced = -1
		Roofs.forced = -1


func _refuse() -> GameHost:
	var h: GameHost = written()
	SpringJob.forced = 0  # nor the spring's
	Roofs.forced = 0
	Care.forced = 0  # nobody here plays the autumn's evenings
	does(h, SettleZebCommand.new("not_now"))
	return h


func _on(h: GameHost, days: int) -> Array[int]:
	var called: Array[int] = []
	for turn: int in days:
		for event: Dictionary in does(h, EndDayCommand.new(h._sim.firm.day + 1))["events"]:
			if str(event["type"]) == "zeb_lost":
				called.append(int(event["day"]))
	return called


## Every evening from the answer to the end of the story. The papers are done at once, or left hanging for some days.
func test_no_long_stretch() -> void:
	var h: GameHost = zeb_ready(true)
	SpringJob.forced = 0  # this player knows nothing of the spring
	Roofs.forced = 0
	var player := Refuses.new()
	player.deal = "not_now"
	player.who = "alone"
	player.only_to_the_end = true
	player.play_days(h)
	var since: int = -1
	var lost: int = 0
	for one: Dictionary in player.homes:
		var to: int = int(one["to"])
		if (one["comes"] as Array).has("zeb_mail") and since < 0:
			since = to
		if since < 0:
			continue
		lost += int((one["comes"] as Array).has("zeb_lost"))
		if not bool(one["empty"]) or not (one["comes"] as Array).is_empty():
			check(since >= GameDate.day_of(AUTUMN[0], AUTUMN[1], AUTUMN[2]) or to - since <= MOST, "nothing from %s to %s" % [GameDate.of(since)["text"], GameDate.of(to)["text"]])
			since = to
	equal(lost, 1, "one customer calls in vain\n  " + "\n  ".join(player.listed()))
	equal(Array(player.problems).filter(func(line: String) -> bool: return line.contains("stuck")), [], "the way leads on")


func test_half_way() -> void:
	# Without the school the next thing is that he asks again.
	var h: GameHost = _refuse()
	var from: int = h._sim.firm.day
	equal(_on(h, 15), [from + 15], "it is half way there")
	equal([str(z(h)["stage"]), (h._sim.firm.zeb.asked as Array).size()], [Zeb.ASKED, 2], "and he has written again")
	does(h, SettleZebCommand.new("not_now"))
	equal(_on(h, 60), [], "and nobody calls in vain a second time")
	equal((h._sim.firm.zeb.asked as Array).size(), Zeb.ASKS, "he still writes a last time")
	Care.forced = -1


## What Jocke says that evening, and that both answers lead on.
func test_that_evening() -> void:
	var h: GameHost = _refuse()
	_on(h, 15)
	var state: Dictionary = h.get_state()
	equal(Guide.step(state), "zeb_lost", "Jocke tells it")
	var said: String = ""
	for key: String in ["say", "ask", "task", "where"]:
		said += SiteLines.step(state, {}, "zeb_lost", key) + " "
	check(said.contains("260 kr") and not said.contains("{"), "with what it was worth: " + said)
	check(DayCard.lines(state, {"events": [{"type": "zeb_lost", "day": h._sim.firm.day}]}, Firm._read_json("res://data/days.json"), Firm._read_json("res://data/letters.json")).size() > 1, "the card for the day has a line")
	h = reloaded(h)
	equal(Guide.step(h.get_state()), "zeb_lost", "also after loading")
	var no: GameHost = reloaded(h)
	_on(no, 1)
	check(Guide.step(no.get_state()) != "zeb_lost", "whoever says nothing goes on")
	does(h, SettleZebCommand.new("both"))
	# By hand, because until() sends him as soon as anybody has called.
	for turn: int in 10:
		if not (z(h)["wants"] as Dictionary).is_empty():
			break
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal((z(h)["wants"] as Dictionary).get("lines", []), Zeb.info(str(Zeb.order()[0]))["wants"]["again_lines"], "she has called before")
	until(h, func() -> bool: return bool(z(h)["rings"]))
	equal(str(z(h)["from"]), str(Zeb.info(Zeb.order()[0])["place"]), "whoever says yes gets that customer")
	Care.forced = -1


## A save from before this has no such day. Before the date it comes, and after it never does.
func test_old_saves() -> void:
	for gone: int in [3, 20]:
		var h: GameHost = _refuse()
		var from: int = h._sim.firm.day
		_on(h, gone)
		var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
		(data["firm"]["zeb"] as Dictionary).erase("lost")
		var old: GameHost = host()
		check(old.load_save(data), "it loads, %d days after" % gone)
		equal(_on(old, 27 - gone), [from + 15] if gone < 15 else [], "%d days after" % gone)
	Care.forced = -1


## Any day he may have written, without the school.
func test_every_date() -> void:
	var h: GameHost = _refuse()
	var firm_now: Firm = h._sim.firm
	for first: int in range(130, 330):
		firm_now.zeb.asked = [first]
		firm_now.zeb.lost = -1
		var day: int = Zeb.lost_day(firm_now)
		check(day > first and day - first <= MOST and first + int(Zeb.value("asks_again")) - day <= MOST, "%s: %d" % [GameDate.of(first)["text"], day - first])
	Care.forced = -1
