extends "res://tests/case_office.gd"
## Micke comes to the new office and asks where to sit. Every answer leads on, and he ends up under the hood.


func _asked() -> GameHost:
	var h: GameHost = micke_comes()
	equal(str(does(h, TalkCommand.new("micke"))["topic"]), "first", "is this it?")
	return h


func _ids(h: GameHost) -> Array:
	return PlaceTalk.choices(h.get_state(), "micke").map(func(choice: Dictionary) -> String: return str(choice["id"]))


func test_three_answers() -> void:
	var h: GameHost = _asked()
	equal(_ids(h), ["chair", "floor", "how"], "at once there is something to say")
	for id: String in ["chair", "floor", "how", "how_good", "how_rent", "garage", "forum", "forum_dark"]:
		var said: String = " ".join(PlaceTalk.lines(h.get_state(), "micke", "say/" + id))
		check(said != "" and said == said.to_lower(), "he answers in his own small letters: " + said)


func test_every_way_ends_in_the_chair() -> void:
	for way: Array in [["chair"], ["floor"], ["how", "how_good", "floor"], ["how", "how_rent", "chair"], ["how", "chair"], []]:
		var h: GameHost = _asked()
		for id: String in way:
			check(_ids(h).has(id), "%s can be said, of %s" % [id, _ids(h)])
			does(h, TalkCommand.new("micke", id))
		equal(str(does(h, TalkCommand.new("micke"))["topic"]), "seated", "he sits down: %s" % [way])
		equal(firm(h)["office"]["micke"], true, "and that is the evening he came for")
		check(_ids(h).size() >= 3 and _ids(h)[0] == "hood", "and the talk goes on: %s" % [_ids(h)])
		equal(str(does(h, TalkCommand.new("micke"))["topic"]), "after", "wake me up")
		check(SiteTalk.words("micke/after").contains("wake me up before you go"), "in those words")


func test_the_hood_over_his_head() -> void:
	var h: GameHost = _asked()
	check(not _ids(h).has("hood"), "nobody plugs it in before he sits there")
	does(h, TalkCommand.new("micke"))
	var choice: Dictionary = PlaceTalk.choices(h.get_state(), "micke")[0]
	equal(str(does(h, NetCommand.from_dict(choice["command"]))["topic"]), "hood_on", "it is loud")
	equal(firm(h)["office"]["hood"]["on"], true, "it runs")
	reloaded(h)
	choice = PlaceTalk.choices(h.get_state(), "micke")[0]
	equal(str(does(h, NetCommand.from_dict(choice["command"]))["topic"]), "hood_off", "it was just getting warm")
	equal(firm(h)["office"]["hood"]["on"], false, "it stands still")
