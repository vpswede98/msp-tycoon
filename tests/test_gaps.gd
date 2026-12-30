extends "res://tests/case_zeb.gd"
## Zeb, the errands and the school, played through, with every answer that can be given. No word for a gap that should have been filled in may be left in
## anything that comes back, that is kept, or that is written on a card, in a mail or in the cash book.

static var _gaps: Dictionary = {}      ## text -> where it was seen first
static var _files: Dictionary = {}


## Every text in it that still has a gap.
static func look(what: Variant, where: String) -> void:
	if what is String or what is StringName:
		if (str(what).contains("{") or str(what).contains("}")) and not _gaps.has(str(what)):
			_gaps[str(what)] = where
	elif what is Dictionary:
		for key: Variant in what:
			look(what[key], "%s/%s" % [where, key])
	elif what is Array or what is PackedStringArray:
		for one: Variant in what:
			look(one, where)


## All that can be read after a command.
static func look_at(h: GameHost, reply: Dictionary, where: String) -> void:
	look(reply, where + ", the answer")
	if _files.is_empty():
		for name: String in ["papers", "letters", "days"]:
			_files[name] = Firm._read_json("res://data/%s.json" % name)
	var state: Dictionary = h.get_state()
	look(state["firm"], where + ", the state")
	look(FirmMail.inbox(state, _files["papers"], _files["letters"], {}, "OK"), where + ", the mails")
	if reply.has("events"):
		look(DayCard.lines(state, reply, _files["days"], _files["letters"]), where + ", the card")


func does(h: GameHost, command: NetCommand) -> Dictionary:
	var reply: Dictionary = super(h, command)
	var where: String = JSON.stringify(command.to_dict())
	look(reply, where)
	# All that is kept is read when a day has gone by, and at the end of each call.
	if reply.has("events") or command is HangUpZebCommand or command is SettleZebCommand:
		look_at(h, reply, where)
	return reply


func none_left(label: String) -> void:
	for text: String in _gaps:
		check(false, "%s: \"%s\" in %s" % [label, text, _gaps[text]])
	_gaps.clear()


func test_a_gap_is_found() -> void:
	look({"a": ["fine", {"b": "ok. but {server} kr"}]}, "here")
	equal(_gaps.keys(), ["ok. but {server} kr"], "a gap is found, however deep it lies")
	_gaps.clear()


## Every answer to his mail, and every other answer after it.
func test_every_answer_to_zeb() -> void:
	for first: String in ["both", "pay", "free", "not_now"]:
		for then: String in (["both", "pay", "free"] if first == "not_now" else [""]):
			var h: GameHost = written()
			look_at(h, {}, "his mail")
			does(h, SettleZebCommand.new(first))
			does(h, EndDayCommand.new(h._sim.firm.day + 1))
			look_at(h, {}, "after " + first)
			if then != "":
				until(h, func() -> bool: return str(z(h)["stage"]) == Zeb.ASKED)
				does(h, SettleZebCommand.new(then))
				look_at(h, {}, "then " + then)
	none_left("his answers")


## A game that was saved with the gap in it.
func test_a_save_with_the_gap() -> void:
	var h: GameHost = written()
	h._sim.firm.zeb.said = ["ok. but {server} kr is like two hours of raking. so i can come once a month"]
	h._sim.firm.zeb.said_at = [h._sim.firm.day, h._sim.firm.clock]
	equal(str(z(h)["said"][0]), "ok. but %d kr is like two hours of raking. so i can come once a month" % Zeb.sums()["server"], "it is filled in")


## Every call, in every way that is known, and the months that are paid after them.
func test_every_call() -> void:
	for deal: String in ["both", "pay", "free"]:
		for turn: int in 3:
			var h: GameHost = written()
			ZebAway.forced = 0  # nobody answers Lars-Åke here, and Zeb does not call while he waits
			does(h, SettleZebCommand.new(deal))
			for id: String in Zeb.order():
				until(h, func() -> bool: return bool(z(h)["rings"]))
				does(h, AnswerZebCommand.new())
				if turn == 0:
					play(h, "all")
				elif turn == 1:
					play(h, "guess")
				elif id == "league" and h._sim.is_present("l_s8") and str(h._sim.firm.zeb.call["told"].get("stands:l_s8", "")) == "kiosk":
					# As in test_zeb_idea: the switch stands in the kiosk since the summer, so the wireless has a hole to itself already.
					look_around(h)
					tell(h, WAYS[id][-1][0])
					tell(h, ["own_net", h._sim.peer_of("l_air/wan"), ""])
					send(h)
				else:
					solve(h, WAYS[id][-1])
				if not bool(call_of(h)["works"]):
					solve(h, [])
				look_at(h, {}, "at the end of " + id)
				does(h, HangUpZebCommand.new("done"))
			ZebAway.forced = -1  # what comes in the days after the calls is read as well
			for day: int in 45 if turn == 0 else 0:
				does(h, EndDayCommand.new(h._sim.firm.day + 1))
	none_left("his calls")


## Every line that can be said on the telephone about a paper on a hook.
func test_every_errand() -> void:
	for id: String in ["clinic", "tomas", "mill"]:
		var lines: Dictionary = (Errands.info(id).get("phone", {}) as Dictionary).get("lines", {})
		for line: String in lines:
			var h: GameHost = begun()
			go(h, "office")
			if Errands.only_talks(id):
				does(h, RingErrandCommand.new(id, ""))
			look_at(h, h.submit(RingErrandCommand.new(id, line)), "%s, %s" % [id, line])
	var h: GameHost = papers_done()
	home_until(h, func() -> bool: return firm(h).has("school"))
	none_left("the errands")


## The school with everybody who can be hired, and with nobody. All that Agneta can be asked is asked on a copy at every step.
func test_the_school() -> void:
	for who: String in ["alone", "nobody", "malin", "kent_ove", "dragan"]:
		var story := Reader.new()
		story.who = who
		story.play_school(firm_ready())
		for line: String in story.lines:
			look(line, who + ", the story")
	none_left("the school")


class Reader:
	extends "res://tests/story_school.gd"

	func does(at: GameHost, command: NetCommand) -> Dictionary:
		var reply: Dictionary = super(at, command)
		look_at(at, reply, JSON.stringify(command.to_dict()))
		return reply

	func look_at(at: GameHost, reply: Dictionary, where: String) -> void:
		(load("res://tests/test_gaps.gd") as GDScript).call("look_at", at, reply, where)

	func _act(step: String) -> void:
		for line: String in (firm(h).get("school", {}) as Dictionary).get("lines", []):
			var copy := GameHost.new(1)
			copy.load_save(h.to_save())
			look_at(copy, copy.submit(SayCommand.new("agneta", line)), "agneta, " + line)
		super(step)
