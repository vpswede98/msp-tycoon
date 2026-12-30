extends "res://tests/case_net.gd"
## Whatever rules are in the router's list, and in whatever order they were made: what the card
## says about them leads on to a customer who gets in, never in a circle, and nobody who got in
## before is shut out by it.

const BOX := "router5"
const AT: Dictionary = {"micke": 1, "gittan": 2, "zeb": 1, "tomas": 2, "ingegerd": 1}


func _data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


## With the jobs on the bench ticked, which these games came here without.
func _state(h: GameHost) -> Dictionary:
	var state: Dictionary = h.get_state().duplicate(true)
	state["jobs"] = [true, true, true]
	state["firm"]["online"] = [true, true, true, true]
	if Guide.reply_day(state) < 0:
		state["firm"]["seen"]["mail_reply_1"] = true
	state["firm"]["seen"]["mail_zeb_answered"] = true  # his port stands in it
	return state


func _lines(h: GameHost) -> FriendLines:
	return FriendLines.new(_state(h), _data("friend"), _data("isp"), _data("letters"))


## Answered, with a running machine and the second address in the router.
func _ready_for(customer: String) -> GameHost:
	var h: GameHost
	if customer == "micke":
		h = host()
		online(h)
		micke_gone(h)
		does(h, SetFirmNameCommand.new("Garaget"))
		equal(Guide.step(_state(h)), "open_door", "the step")
		return h
	h = at("apart" if customer == "tomas" else ORDER[ORDER.find(customer) - 1])
	until_asked(h, customer)
	answer(h, customer)
	does(h, NoteSeenCommand.new("mail_" + customer))
	if customer == "ingegerd":
		parts_in(h)
	if str(device(h, BOX)["wan"].get("extra_ip", "")) == "":
		second_address(h)
	machine_for(h, customer)
	return h


## What can stand in the way of this customer's first port, and the rule that is right.
func _in_the_way(h: GameHost, customer: String) -> Array:
	var door: Dictionary = person(h, customer)["doors"][0]
	var port: int = int(door["port"])
	var home: String = str(person(h, customer)["home"])
	var only: String = str(person(h, customer)["only_from"])
	var base: Dictionary = {"proto": door["proto"], "outside": AT[customer], "to_port": door["inside"]}
	var other: String = "192.168.1.30" if customer != "micke" else "192.168.1.77"
	return [
		rule(port, HOME[customer], base.merged({"from": only if only != "" else "any"})),
		rule(port, other, base),
		rule(port, "192.168.1.99", base.merged({"from": home})),
		rule(port, HOME[customer], base.merged({"to_port": 4444})),
		{"action": "block", "from": "any", "outside": AT[customer], "proto": door["proto"], "port": port},
		{"action": "block", "from": home, "outside": AT[customer], "proto": "any", "port": port},
		rule(port, HOME[customer], base),
		rule(port, HOME[customer], base.merged({"outside": 3 - int(AT[customer])})),
	]


func _is_open(h: GameHost, customer: String) -> bool:
	return not Guide.rule_advice(_state(h), customer).is_empty() if customer == "micke" else Guide.hint(_state(h), customer) == "door"


func _who_gets_in(h: GameHost) -> Array:
	return Array(ORDER).filter(func(who: String) -> bool:
		return int(person(h, who)["reached_day"]) >= 0 and str(ask(h, who)[-1]["code"]) == "OK")


## Do what the card says until it no longer talks about rules.
func _follow(h: GameHost, customer: String, label: String) -> void:
	var step: String = "open_door" if customer == "micke" else customer + "_work"
	for turn: int in 9:
		if not _is_open(h, customer):
			break
		check(turn < 8, label + ": it ends")
		var state: Dictionary = _state(h)
		var advice: Dictionary = Guide.rule_advice(state, customer)
		var lines: FriendLines = _lines(h)
		for key: String in ["task", "where", "ask"]:
			var text: String = lines.step(step, key)
			check(text != "" and not text.contains("{"), "%s: %s is whole: %s" % [label, key, text])
		if advice["do"] != "add":
			check(lines.step(step, "where").contains("rule %d" % advice["no"]) or lines.step(step, "where").contains("Rule %d" % advice["no"]), "%s: it names the rule: %s" % [label, lines.step(step, "where")])
			equal(Guide.targets(state)["rule"], advice["good"] if advice["do"] == "move" else advice["rule"], label + ": the arrow is on it")
		match str(advice["do"]):
			"add":
				does(h, AddRuleCommand.new(BOX, advice["wanted"]))
			"change":
				does(h, ChangeRuleCommand.new(BOX, advice["rule"], advice["wanted"]))
			"remove", "open":
				does(h, RemoveRuleCommand.new(BOX, advice["rule"]))
			"move":
				does(h, MoveRuleCommand.new(BOX, advice["good"], -1))


func _every_order(customer: String) -> void:
	var saved: String = JSON.stringify(_ready_for(customer).to_save())
	var h: GameHost = host()
	h.load_save(JSON.parse_string(saved) as Dictionary)
	var before: Array = _who_gets_in(h)
	var ways: Array = _in_the_way(h, customer)
	for a: int in ways.size():
		for b: int in ways.size():
			for on_top: bool in ([false, true] if a == b else [(a + b) % 2 == 0]):
				var made: GameHost = host()
				made.load_save(JSON.parse_string(saved) as Dictionary)
				for way: Dictionary in ([ways[a]] if a == b else [ways[a], ways[b]]):
					var added: Dictionary = made.submit(AddRuleCommand.new(BOX, way))
					if not added["ok"]:
						continue
					for up: int in ((device(made, BOX)["rules"] as Array).size() - 1 if on_top else 0):
						does(made, MoveRuleCommand.new(BOX, int(added["rule_id"]), -1))
				var label: String = "%s, rules %d and %d%s" % [customer, a, b, " on top" if on_top else ""]
				var in_now: Array = _who_gets_in(made)
				_follow(made, customer, label)
				if Guide.hint(_state(made), customer) == "name":
					does(made, PointNameCommand.new(customer, Guide.name_choices(_state(made), customer)[0]))
				if customer == "micke":
					equal(tries(made)[-1]["code"], "OK", label + ": he gets in")
				else:
					equal(ask(made, customer)[-1]["code"], "OK", label + ": they get in")
				var in_after: Array = _who_gets_in(made)
				for who: String in in_now:
					check(in_after.has(who), "%s: %s still gets in" % [label, who])
	check(customer == "micke" or before.has("micke"), "Micke got in to begin with")


func test_micke() -> void:
	_every_order("micke")


func test_gittan() -> void:
	_every_order("gittan")


func test_zeb() -> void:
	_every_order("zeb")


func test_tomas() -> void:
	_every_order("tomas")


func test_ingegerd() -> void:
	_every_order("ingegerd")
