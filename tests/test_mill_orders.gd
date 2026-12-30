extends "res://tests/case_sawmill.gd"
## Rolf can be told three ways over the yard, and the player can think again. What was said last is what the next step is about, in every
## order, and following the steps always ends with a list that stays: never in a circle, and never "tell Rolf" to somebody who has.

const ITEMS: Dictionary = {"half": "s8_rolf", "fibre": "fibre_set", "copper": "drum"}
const NEXT: Dictionary = {"half": "mill_box", "fibre": "home_mill_order", "copper": "home_mill_order"}
const BACK: Dictionary = {"half": "worse_box", "fibre": "gain_length", "copper": ""}

static var _read: String = ""


## Everything is looked at, and nothing said yet.
func _looked() -> GameHost:
	if _read == "":
		var h: GameHost = shown_round()
		see_it_go(h)
		for mark: String in ["mark_office", "mark_saw"]:
			does(h, LookCommand.new(mark))
		_read = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_read) as Dictionary), "it loads")
	return out


## One, two or three things said, never the same twice in a row.
func _orders() -> Array:
	var out: Array = []
	for a: String in ITEMS:
		out.append([a])
		for b: String in ITEMS:
			if b != a:
				out.append([a, b])
				for c: String in ITEMS:
					if c != b:
						out.append([a, b, c])
	return out


## Whoever has told him something says first that they have thought again.
func _tell(h: GameHost, way: String) -> void:
	if not SiteTalk.says(h.get_state(), "rolf").has(way) and SiteTalk.says(h.get_state(), "rolf").has("other_way"):
		does(h, TalkCommand.new("rolf", "other_way"))
	does(h, TalkCommand.new("rolf", way))
	if BACK[way] != "":
		does(h, TalkCommand.new("rolf", BACK[way]))


## Does what the step says until Rolf can be shown. `way` is what the player has in mind.
func _follow(h: GameHost, way: String, label: String) -> void:
	var path: Array[String] = []
	var been: Dictionary = {}
	for turn: int in 40:
		var state: Dictionary = h.get_state()
		var now: String = Guide.step(state)
		path.append(now)
		for key: String in ["say", "ask", "where"]:
			check(not SiteLines.step(state, {}, now, key).contains("{"), "%s: %s of %s" % [label, key, now])
		if now == "show_mill":
			equal([mill(h)["mended"], mill(h)["list"]], [true, "there"], label + ": the list stays")
			return
		var here: String = JSON.stringify([state["devices"], state["cables"], state["place"], firm(h)["day"], firm(h)["orders"], mill(h)["asked"], mill(h)["glass"], mill(h)["looked"]])
		check(not been.has(here), "%s: in a circle: %s" % [label, path])
		been[here] = true
		check(now != "mill_choose", "%s: asked to tell Rolf, who has been told: %s" % [label, path])
		if not failures.is_empty():
			return
		match now:
			"home_mill_order", "home_mill_parts":
				does(h, GoCommand.new("garage"))
			"mill_order":
				does(h, OrderItemCommand.new(MillGuide.to_buy(state), "mill"))
			"wait_mill_parts":
				rest(h)
			"go_mill_parts", "go_mill_again":
				does(h, GoCommand.new("mill"))
			"mill_box":
				put_up(h, "s8_rolf")
			"mill_cut":
				cut(h)
			"mill_join":
				halves(h, "m_half/1", "m_half/2")
			"mill_drum":
				put_up(h, "drum")
			"mill_fibre_box":
				put_up(h, "fibre_set")
			"mill_fibre_run":
				# The drum did not help, and the fibre was begun before it: the box in the office is up already.
				bring_in(h, "office")
				carry(h, "saw")
				for hook: String in MillGlass.hooks():
					does(h, LayFibreCommand.new(0, 0, hook))
				bring_in(h, "saw")
				wall_box(h, "saw")
			"mill_fibre_join":
				if h._sim.port_in_use("m_saw/eth0"):
					unplug(h, "m_saw/eth0")
				for side: String in ["office", "saw"]:
					if str(mill(h)["yard"][side]) != "":
						does(h, YardPlugCommand.new(side, ""))
				join(h, "m_fo/fibre", "m_fs/fibre")
				join(h, "m_office/6", "m_fo/lan")
				join(h, "m_fs/lan", "m_saw/eth0")
			"mill_same_again":
				_tell(h, "half" if way == "copper" else way)
			"see_list":
				does(h, LookCommand.new("m_saw"))
			_:
				check(false, "%s: nobody knows what to do at %s: %s" % [label, now, path])
				return
	check(false, "%s: it never ends: %s" % [label, path])


func test_every_order_of_the_three() -> void:
	for order: Array in _orders():
		var h: GameHost = _looked()
		for way: String in order:
			_tell(h, way)
		var label: String = " then ".join(PackedStringArray(order))
		step(h, NEXT[order[-1]], label)
		var others: Array = Array(ITEMS.keys()).filter(func(way: String) -> bool: return SiteTalk.says(h.get_state(), "rolf").has(way))
		equal(others, [], label + ": the others are not offered in the same breath")
		_follow(h, order[-1], label)
		if not failures.is_empty():
			return


## A game that already stands there with everything said, and nothing written down about when.
func test_a_game_that_is_stuck() -> void:
	for order: Array in _orders():
		var saved: Dictionary = _looked().to_save()
		for way: String in order:
			for line: String in [way, BACK[way]]:
				if line != "" and not (saved["firm"]["mill"]["asked"] as Array).has(line):
					(saved["firm"]["mill"]["asked"] as Array).append(line)
		for key: String in ["plan_from", "plan_box"]:
			(saved["firm"]["mill"] as Dictionary).erase(key)
		var h: GameHost = host()
		check(h.load_save(JSON.parse_string(JSON.stringify(saved)) as Dictionary), "it loads")
		var label: String = "an older game, " + " then ".join(PackedStringArray(order))
		check(Guide.step(h.get_state()) != "mill_choose", label + ": Rolf has been told")
		does(h, GoCommand.new("garage"))
		rest(h)
		does(h, GoCommand.new("mill"))
		does(h, TalkCommand.new("rolf", "other_way"))
		for way: String in ITEMS:
			check(SiteTalk.says(h.get_state(), "rolf").has(way), "%s: %s is there again" % [label, way])
		step(h, "mill_choose", label)
		_tell(h, "fibre")
		_follow(h, "fibre", label)
		if not failures.is_empty():
			return


## As often as one likes, with parts on their way or in their boxes, and on another day.
func test_thinking_again_with_parts_bought() -> void:
	for first: String in ["fibre", "copper"]:
		for second: String in ITEMS:
			for has_come: bool in [false, true]:
				if second == first:
					continue
				var label: String = "%s bought, then %s, here: %s" % [first, second, has_come]
				var h: GameHost = _looked()
				_tell(h, first)
				does(h, GoCommand.new("garage"))
				does(h, OrderItemCommand.new(ITEMS[first], "mill"))
				if has_come:
					rest(h)
				does(h, GoCommand.new("mill"))
				_tell(h, second)
				step(h, NEXT[second], label)
				_follow(h, second, label)
				if not failures.is_empty():
					return


## Rule 9: what the player buys or puts up by themselves is what they are helped with, whatever Rolf was told before.
func test_something_else_than_was_said() -> void:
	for told: String in ["", "half", "fibre", "copper"]:
		for does_it: String in ITEMS:
			var label: String = "told %s, does %s" % [told, does_it]
			var h: GameHost = _looked()
			if told != "":
				_tell(h, told)
			if does_it == "half":
				put_up(h, "s8_rolf")
				step(h, "mill_cut", label)
			else:
				does(h, GoCommand.new("garage"))
				does(h, OrderItemCommand.new(ITEMS[does_it], "mill"))
				step(h, "wait_mill_parts", label)
				rest(h)
				step(h, "go_mill_parts", label)
				does(h, GoCommand.new("mill"))
				step(h, "mill_fibre_box" if does_it == "fibre" else "mill_drum", label)
			_follow(h, does_it, label)
			if not failures.is_empty():
				return


## Told, begun, and told something else.
func test_another_way_in_the_middle_of_the_work() -> void:
	for first: String in ["half", "fibre"]:
		for second: String in ITEMS:
			if second == first:
				continue
			var label: String = "%s begun, then %s" % [first, second]
			var h: GameHost = _looked()
			_tell(h, first)
			if first == "half":
				put_up(h, "s8_rolf")
				cut(h)
			else:
				fetch(h, "fibre_set")
				does(h, PlaceDeviceCommand.new(order_of(h, "fibre_set")))
				wall_box(h, "office")
			_tell(h, second)
			_follow(h, second, label)
			if not failures.is_empty():
				return
