extends "res://tests/case_errands.gd"
## Where only one customer may come in, a rule that lets in others is named, by its number now, until it is gone. It is judged by who
## gets in, and doing what the lines say always leads to the end.

const BOX := "router5"


func _rung() -> GameHost:
	var h: GameHost = begun()
	go(h, "office")
	does(h, RingErrandCommand.new("tomas", "number"))
	go(h, "garage")
	equal(now(h), "errand_tomas", "the rule is next")
	return h


## His own rule, whatever has been done to the one for his old program.
func tomas_rule(h: GameHost) -> Dictionary:
	return rule(8730, str(Guide.machine_of(h.get_state(), "tomas")["ip"]), {"from": str(firm(h)["customers"]["tomas"]["home"])})


func _copy(h: GameHost) -> GameHost:
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads again")
	return out


func _rules(h: GameHost) -> Array:
	return device(h, BOX)["rules"]


func _way(h: GameHost) -> Dictionary:
	return GuideErrands.rule_in_the_way(h.get_state())


func _said(h: GameHost, key: String) -> String:
	var line: String = SiteLines.step(h.get_state(), {}, now(h), key)
	check(line != "" and not line.contains("{") and not line.contains("  "), "%s: %s" % [key, line])
	return line


func _anyone(h: GameHost, more: Dictionary = {}) -> Dictionary:
	return tomas_rule(h).merged({"from": NetworkSim.ANY, "outside": 1}, true).merged(more, true)


func _add(h: GameHost, rule: Dictionary, to_top: bool = false) -> int:
	var id: int = int(does(h, AddRuleCommand.new(BOX, rule))["rule_id"])
	for up: int in (_rules(h).size() - 1 if to_top else 0):
		does(h, MoveRuleCommand.new(BOX, id, -1))
	return id


## Does what the lines ask for, until he has what he wants.
func _follow(h: GameHost, label: String) -> void:
	for turn: int in 14:
		if state_of(h, "tomas") == "done":
			return
		var way: Dictionary = _way(h)
		var wrong: int = int(_rules(h)[int(way["no"]) - 1]["id"]) if not way.is_empty() else -1
		if not way.is_empty():
			for key: String in ["say", "ask", "where"]:
				check(_said(h, key).contains("ule %d" % way["no"]), "%s, %s names rule %d: %s" % [label, key, way["no"], _said(h, key)])
		match str(way.get("do", "add")):
			"add":
				check(_said(h, "ask").begins_with("Make a new rule"), label + ": " + _said(h, "ask"))
				_add(h, tomas_rule(h))
			"remove":
				does(h, RemoveRuleCommand.new(BOX, wrong))
			"change":
				does(h, ChangeRuleCommand.new(BOX, wrong, (_rules(h)[int(way["no"]) - 1] as Dictionary).merged({"from": firm(h)["customers"]["tomas"]["home"]}, true)))
			"block":
				if GuideErrands._own_rule(_rules(h), Errands.info("tomas")["door"], str(firm(h)["customers"]["tomas"]["home"]), str(Guide.machine_of(h.get_state(), "tomas")["ip"])) == 0:
					_add(h, tomas_rule(h).merged({"outside": 1}, true))
				_add(h, {"action": "block", "from": "any", "outside": Guide.own_addresses(h.get_state()).find(way["at"]) + 1, "proto": "tcp", "port": 8730}, true)
			"hidden":
				does(h, MoveRuleCommand.new(BOX, int(_rules(h)[int(way["good"]) - 1]["id"]), -1))
	check(false, "%s: it never ends: %s" % [label, str(_way(h))])


## What the player had: open to anyone, and then the right one, put above it.
func test_the_right_one_above_the_open_one() -> void:
	var h: GameHost = _rung()
	_add(h, _anyone(h))
	equal(_way(h)["do"], "change", "his address is all that is missing")
	check(_said(h, "ask").contains(str(firm(h)["customers"]["tomas"]["home"])), "and it is said")
	var own: int = _add(h, tomas_rule(h).merged({"outside": 1}, true))
	var last: int = _rules(h).size()
	equal([_way(h)["do"], _way(h)["no"], _way(h)["good"]], ["remove", last - 1, last], "never reached")
	does(h, MoveRuleCommand.new(BOX, own, -1))
	equal(state_of(h, "tomas"), "open", "anyone still gets in")
	equal([_way(h)["do"], _way(h)["no"], _way(h)["good"]], ["remove", last, last - 1], "the numbers are the ones on the page now")
	check(_said(h, "where").contains("Rule %d lets anyone in on TCP 8730" % last), _said(h, "where"))
	equal(SiteLines.note(h.get_state(), {}, "errand_tomas"), PackedStringArray(), "nothing is left to type in")
	_follow(h, "above")


func test_every_way_to_leave_it_open() -> void:
	var from: GameHost = _rung()
	var other: String = str(_rules(from)[0]["to_ip"])
	var home: String = str(firm(from)["customers"]["tomas"]["home"])
	var ways: Dictionary = {
		"open at the first": [_anyone(from)],
		"open at the second": [_anyone(from, {"outside": 2})],
		"TCP and UDP": [_anyone(from, {"proto": "any"})],
		"every port, to him": [_anyone(from, {"port": 0})],
		"open at both": [_anyone(from), _anyone(from, {"outside": 2})],
		"two that say the same": [_anyone(from), _anyone(from, {"proto": "any"})],
		"to somebody else's web page": [_anyone(from, {"to_ip": other, "to_port": 80})],
		"to the wrong port on his machine": [_anyone(from, {"to_port": 22})],
		"his own rule at the other address": [_anyone(from), tomas_rule(from).merged({"outside": 2}, true)],
	}
	for label: String in ways:
		for with_own: String in ["", "above", "below"]:
			for on_top: bool in [false, true]:
				var h: GameHost = _copy(from)
				if with_own == "above":
					_add(h, tomas_rule(h).merged({"outside": 1}, true), on_top)
				for rule: Dictionary in ways[label]:
					var made: Dictionary = h.submit(AddRuleCommand.new(BOX, rule))
					if bool(made["ok"]) and on_top and with_own != "above":
						for up: int in _rules(h).size() - 1:
							does(h, MoveRuleCommand.new(BOX, int(made["rule_id"]), -1))
				if with_own == "below":
					h.submit(AddRuleCommand.new(BOX, tomas_rule(h).merged({"outside": 1}, true)))
				var name: String = "%s, own %s, on top %s" % [label, with_own, on_top]
				if bool(e(h)["tomas"]["everybody"]) if state_of(h, "tomas") == "open" else false:
					check(not _way(h).is_empty(), name + ": it is not silent")
				_follow(h, name)
	check(home != "", "he has an address")


## A Block above the open one keeps everybody out, so there is nothing to say about it.
func test_a_block_makes_it_harmless() -> void:
	var h: GameHost = _rung()
	_add(h, _anyone(h))
	_add(h, {"action": "block", "from": "any", "outside": 1, "proto": "tcp", "port": 8730}, true)
	equal([e(h)["tomas"]["everybody"], _way(h)], [false, {}], "nobody gets in, and his own rule is what is missing")
	check(_said(h, "ask").begins_with("Make a new rule"), "as from the start")
	_add(h, tomas_rule(h).merged({"outside": 1}, true))
	equal(_way(h)["do"], "hidden", "the Block decides before his rule")
	_follow(h, "blocked")
	check(_rules(h).any(func(rule: Dictionary) -> bool: return str(rule["from"]) == NetworkSim.ANY and int(rule["port"]) == 8730 and str(rule["action"]) == "allow"), "and the open one may stay")


## A rule for every port that somebody else comes in by is not taken away.
func test_one_that_others_need() -> void:
	var h: GameHost = _rung()
	var his: Dictionary = {}
	for rule: Dictionary in _rules(h):
		if str(rule["to_ip"]) == str(Guide.machine_of(h.get_state(), "tomas")["ip"]):
			his = rule
	var id: int = int(his["id"])
	does(h, ChangeRuleCommand.new(BOX, id, his.merged({"from": NetworkSim.ANY, "port": 0, "to_port": 0, "proto": "any"}, true)))
	equal(e(h)["tomas"]["everybody"], true, "anyone gets in to his machine")
	equal(_way(h)["do"], "block", "his old program comes in by it")
	_follow(h, "every port")
	check(_rules(h).any(func(rule: Dictionary) -> bool: return int(rule["id"]) == id), "it is still there")
