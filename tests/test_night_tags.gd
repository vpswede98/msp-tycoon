extends "res://tests/case_care_c2.gd"
## The night at the clinic: the tag in the room stands on what the card names. A player who follows nothing but the tags gets to the end, from every
## place where a cable can have been pulled out and in every order.

const PAIR: PackedStringArray = ["k_rec", "k_treat"]
## The cables between each computer and the line out, as sites.json has them: from the computer and inwards.
const WAY: Dictionary = {
	"k_rec": [["k_rec/eth0", "k_desk/2"], ["k_desk/1", "k_panel/r3"], ["k_panel/c3", "k_switch/9"]],
	"k_treat": [["k_treat/eth0", "k_panel/r1"], ["k_panel/c1", "k_switch/4"]],
}
## Every way to get one of them off the network: which of its cables is pulled, or "off" for the button.
const HOLDS: Dictionary = {"k_rec": [0, 1, 2, "off"], "k_treat": [0, 1, "off"]}

## How the treatment room PC is that night: it has it, it has no update but nothing has got in, or it is ready.
enum { ILL, BEHIND, READY }

var _starts: Dictionary = {}


func _start(treat: int) -> GameHost:
	if not _starts.has(treat):
		var h: GameHost = at("night")
		h._sim.dev("k_treat").patch = 2 if treat == READY else 0
		h._sim.dev("k_treat").guard = {"on": treat == READY, "open": []}
		settled(h)
		called_out(h)
		equal(ill(h).has("k_treat"), treat != READY, "who has it when the player comes there")
		if treat == BEHIND:
			# As it is after Install again: clean, and without a single update.
			h._sim.dev("k_treat").ill = false
			night(h)["has"] = (night(h)["has"] as Array).filter(func(one: Dictionary) -> bool: return str(one["device"]) != "k_treat")
		_starts[treat] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_starts[treat]) as Dictionary), "the night loads")
	return out


func _state(h: GameHost) -> Dictionary:
	return h.get_state()


func _take(h: GameHost, id: String, how: Variant) -> void:
	if how is String:
		does(h, PcPowerCommand.new(id, false))
	else:
		check(bool(unplug(h, WAY[id][how][0])["ok"]), "the cable at %s" % WAY[id][how][0])


## The tag against the card. Gives the target.
func _tag(h: GameHost, label: String) -> Dictionary:
	var state: Dictionary = _state(h)
	var step: String = GuideCareC2.step(state)
	if step == "":
		return {}
	var target: Dictionary = GuideCareC2.targets(state, step)
	var id: String = GuideCareC2._device_of(state, step)
	var card: String = str(GuideCareC2.texts(state, step)["task"])
	var said: String = "%s: the card says '%s' (%s), and the tag is %s" % [label, card, step, str(target)]
	check(str(target.get("thing", "")) != "lamps" or step == "night_again", said)
	if id == "" or target.is_empty():
		return target
	check(card.contains(GuideCareC2._name(id)), said)
	match str(target["kind"]):
		"device":
			check(str(target["device"]) == id, said)
		"cable":
			var ends: Array = [target["from"][0], target["to"][0]]
			check((WAY[id] as Array).has(ends), said)
			check(ends.all(func(port_id: String) -> bool: return h._sim.peer_of(port_id) == ""), "%s, where there already is a plug" % said)
		_:
			check(false, said)
	return target


## Does what the tag points at, and nothing else, until the computers are in order.
func _follow(h: GameHost, label: String) -> void:
	for _turn: int in 20:
		var target: Dictionary = _tag(h, label)
		var step: String = GuideCareC2.step(_state(h))
		if step in ["", "night_records", "guest_look", "guest_home"]:
			return
		if target.get("kind", "") == "cable":
			check(bool(cable(h, target["from"][0], target["to"][0])["ok"]), "%s: the plug goes in: %s" % [label, str(target)])
			continue
		if target.get("kind", "") != "device":
			check(false, "%s: nothing to do at %s in %s" % [label, str(target), step])
			return
		var id: String = str(target["device"])
		var one: NetworkSim.SimDevice = h._sim.dev(id)
		if one.ill:
			does(h, WipePcCommand.new(id))
		elif (night(h)["off"] as Array).has(id):
			does(h, PcPowerCommand.new(id, true))
		elif one.restart:
			does(h, RestartPcCommand.new(id))
		elif one.patch < 2:
			var reply: Dictionary = h.submit(InstallUpdateCommand.new(id))
			check(bool(reply["ok"]), "%s: %s fetches the update where the tag says: %s" % [label, id, reply["text"]])
			if not bool(reply["ok"]):
				return
		elif GuideCareC2.is_journal_shut(_state(h)):
			does(h, SetGuardCommand.new("k_rec", true, [JOURNAL]))
		else:
			check(false, "%s: the tag is on %s in %s, and it has nothing left to do there" % [label, id, step])
			return
	check(false, "%s: it goes round in a circle" % label)


func test_every_cable_and_every_order() -> void:
	for treat: int in [ILL, BEHIND, READY]:
		for rec_how: Variant in HOLDS["k_rec"]:
			for treat_how: Variant in HOLDS["k_treat"]:
				for is_treat_first: bool in [false, true]:
					var h: GameHost = _start(treat)
					var label: String = "treatment %s, reception by %s, treatment by %s, %s first" % [["ill", "behind", "ready"][treat], str(rec_how), str(treat_how), "treatment" if is_treat_first else "reception"]
					var order: Array = [["k_treat", treat_how], ["k_rec", rec_how]] if is_treat_first else [["k_rec", rec_how], ["k_treat", treat_how]]
					for one: Array in order:
						_take(h, one[0], one[1])
						_tag(h, label)
					_follow(h, label)


## Installed again, and more than one of its cables out: the one nearest the computer comes first, and then the next.
func test_all_of_its_cables_out() -> void:
	var h: GameHost = _start(BEHIND)
	for id: String in PAIR:
		for at_cable: int in (WAY[id] as Array).size():
			_take(h, id, at_cable)
	_follow(h, "all of them out")


## The player goes on in an order of its own: whatever has been done, the tag and the card agree about what is left.
func test_an_order_of_its_own() -> void:
	var jobs: Array = ["wipe k_rec", "wipe k_treat", "plug k_rec", "plug k_treat"]
	for treat: int in [ILL, BEHIND, READY]:
		for first: int in 4:
			for second: int in 4:
				for third: int in 4:
					if first == second or second == third or first == third:
						continue
					var h: GameHost = _start(treat)
					_take(h, "k_rec", 0)
					_take(h, "k_treat", 1)
					var label: String = "treatment %s" % ["ill", "behind", "ready"][treat]
					for at_job: int in [first, second, third]:
						var id: String = str(jobs[at_job]).get_slice(" ", 1)
						label += ", " + jobs[at_job]
						if str(jobs[at_job]).begins_with("wipe"):
							if h._sim.dev(id).ill:
								does(h, WipePcCommand.new(id))
						else:
							var ends: Array = WAY[id][0 if id == "k_rec" else 1]
							cable(h, ends[0], ends[1])
						_tag(h, label)


## Those that still have it are plugged in again. Only then is it the lamps that show which.
func test_the_lamps_only_when_they_are_asked_for() -> void:
	var h: GameHost = _start(ILL)
	hold(h, true)
	h.submit(NoteSeenCommand.new("night_held"))
	equal(GuideCareC2.step(_state(h)), "night_clean", "it is held")
	_tag(h, "held")
	for id: String in PAIR:
		cable(h, WAY[id][0][0], WAY[id][0][1])
	equal(GuideCareC2.step(_state(h)), "night_again", "it has begun again")
	equal(GuideCareC2.targets(_state(h), "night_again"), {"kind": "thing", "thing": "lamps"}, "and the lamps show who")
	check(str(GuideCareC2.texts(_state(h), "night_again")["where"]).contains("lamps"), "the card says so too")
