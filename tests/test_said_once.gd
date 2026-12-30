extends "res://tests/case_office.gd"
## What a player saw between 29 May and 26 June, playing from the pictures: the same speech three times over, a button that jumps past a mark
## in the calendar without a word, a caller who was named before he was seen, and two voices at the shed at once.


func test_gittan_says_it_once() -> void:
	var h: GameHost = window_painted()
	if place_of(h) != "office":
		does(h, GoCommand.new("office"))
	var topics: Array = []
	for i: int in 3:
		topics.append(str(does(h, TalkCommand.new("gittan"))["topic"]))
	equal(topics, ["sign_up", "sign_up_again", "sign_up_again"], "the long speech once")
	does(h, PlugHoodCommand.new(true))
	equal(str(does(h, TalkCommand.new("gittan"))["topic"]), "sign_up_hood", "she hears the hood behind her")
	for topic: String in ["sign_up_again", "sign_up_hood"]:
		check(not PlaceTalk.lines(h.get_state(), "gittan", topic).is_empty(), "there are words for " + topic)
	var ids: Callable = func() -> Array: return PlaceTalk.choices(h.get_state(), "gittan").map(func(one: Dictionary) -> String: return str(one["id"]))
	equal(ids.call(), ["thanks"], "the player can thank her")
	does(h, TalkCommand.new("gittan", "thanks"))
	equal(ids.call(), [], "once")


## The meter at the clinic is changed before the evening the button leads to.
func test_the_calendar_says_what_it_jumps_past() -> void:
	var h: GameHost = window_painted()
	if place_of(h) != "office":
		does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("gittan"))
	h._sim.firm.customers.of("tomas")["wish_day"] = -1  # his move is over in this story, so the button names a day
	h._rest = {}  # changed without a command, and the calendar is worked out once for each
	var rest: Dictionary = firm(h)["rest"]
	var meter: int = int(firm(h)["clinic"]["meter_day"])
	check(meter > int(firm(h)["day"]) and meter < int(rest["day"]), "the meter comes first")
	check(bool(rest.get("passes", false)), "the calendar knows that it jumps past it")


func test_nobody_is_named_before_he_is_seen() -> void:
	var words: Dictionary = OutWork.read_file("res://data/site_steps.json")["steps"]["micke_door"]
	for key: String in words:
		check(not str(words[key]).contains("Micke"), "somebody, and no name: " + str(words[key]))
	check(str(SiteTalk.words("micke/first")).contains("letting me in"), "and he came in with the player")


## Jocke says over the phone what the two halves are for, so no notice says it at the same moment.
func test_one_voice_at_the_shed() -> void:
	check(not JSON.stringify(OutWork.read_file("res://data/place_prompts.json")).contains("The cable is cut, and there is a new plug"), "one voice")
