extends "res://tests/case_sawmill.gd"
## Rolf is offered a way over the yard, and the player leaves the talk somewhere in it. Nobody is told to buy or build anything
## before he has said yes, and whoever has his yes is not sent back to him.

const ITEM: Dictionary = {"fibre": "fibre_set", "half": "s8_rolf", "copper": "drum"}
## Every place the talk can be left in: what has been said by then, and the way he has said yes to there, "think" or "".
const LEFT: Array = [
	[["fibre"], ""], [["fibre", "gain_lightning"], "fibre"], [["fibre", "gain_length"], "fibre"], [["fibre", "other_way"], "think"],
	[["half"], ""], [["half", "worse_lightning"], "half"], [["half", "worse_box"], "half"], [["half", "worse_nothing"], "half"], [["half", "other_way"], "think"],
	[["copper"], "copper"], [["copper", "other_way"], "think"],
	[["copper", "other_way", "fibre"], ""], [["copper", "other_way", "half"], ""], [["fibre", "gain_length", "other_way", "half"], ""],
	[["half", "worse_box", "other_way", "fibre"], ""], [["fibre", "other_way", "copper"], "copper"], [["half", "other_way", "fibre", "gain_length"], "fibre"],
]
const NEXT: Dictionary = {"fibre": ["home_mill_order", "mill_order"], "copper": ["home_mill_order", "mill_order"], "half": ["mill_box", "go_mill_again"], "think": ["mill_choose", "go_mill_again"],
		"": ["mill_answer", "go_mill_answer"]}


func _to_choose() -> GameHost:
	var h: GameHost = shown_round()
	see_it_go(h)
	for mark: String in ["mark_office", "mark_saw"]:
		does(h, LookCommand.new(mark))
	return h


func _tell(h: GameHost, lines: Array) -> void:
	for line: String in lines:
		check(SiteTalk.says(h.get_state(), "rolf").has(line), "%s can be said after %s" % [line, lines])
		does(h, TalkCommand.new("rolf", line))


func _advice(h: GameHost, wanted: String, label: String) -> void:
	step(h, wanted, label)
	for key: String in ["say", "ask", "task", "where"]:
		var line: String = SiteLines.step(h.get_state(), {}, wanted, key)
		check(line != "" and not line.contains("{"), "%s, %s: %s" % [label, key, line])


func test_every_place_to_leave_in() -> void:
	for left: Array in LEFT:
		var label: String = " ".join(left[0])
		var h: GameHost = _to_choose()
		_tell(h, left[0])
		_advice(h, NEXT[left[1]][0], label)
		does(h, GoCommand.new("garage"))
		_advice(h, NEXT[left[1]][1], label + ", from home")
		# The same after the game has been put away.
		var again: GameHost = host()
		check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), label + ": it loads")
		_advice(again, NEXT[left[1]][1], label + ", loaded")
		if left[1] == "":
			does(h, GoCommand.new("mill"))
			step(h, "mill_answer", label + ", back again")
			var way: String = str((left[0] as Array)[-1])
			_tell(h, ["gain_length" if way == "fibre" else "worse_box"])
			step(h, NEXT[way][0], label + ", answered")


## Whoever orders or puts up something without his yes has gone ahead, and is told how to go on with it.
func test_whoever_goes_ahead() -> void:
	var h: GameHost = _to_choose()
	_tell(h, ["fibre"])
	does(h, GoCommand.new("garage"))
	does(h, OrderItemCommand.new(ITEM["fibre"], "mill"))
	step(h, "wait_mill_parts", "ordered")
	h = _to_choose()
	_tell(h, ["half"])
	cut(h)
	put_up(h, ITEM["half"])
	step(h, "mill_join", "put up")


## What was bought before he was offered it is no yes.
func test_bought_before_he_was_asked() -> void:
	var h: GameHost = _to_choose()
	fetch(h, ITEM["fibre"])
	step(h, "mill_fibre_box", "bought without a word")
	_tell(h, ["fibre"])
	step(h, "mill_answer", "and then he is asked")
	_tell(h, ["gain_lightning"])
	step(h, "mill_fibre_box", "and says yes")


## After the thunder he says yes at once, and so he does to a new cable.
func test_where_nothing_is_asked_back() -> void:
	for id: String in ["storm_new", "storm_new_glass", "storm_new_pulled", "storm_fibre", "copper"]:
		var found: Array = (SiteTalk.at("rolf/say") as Array).filter(func(line: Dictionary) -> bool: return str(line["id"]) == id)
		check(found.size() == 1 and bool(found[0].get("ends", false)), id + " has his yes")
