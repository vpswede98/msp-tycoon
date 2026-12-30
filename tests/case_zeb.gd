extends "res://tests/case_errands.gd"
## Base for the tests of Zeb, who works for the firm and rings from the customers. It starts from a firm that has been played until
## the storm at the sawmill is over.

static var _asked_save: Dictionary = {}

## The ways to a network that works, the shortest ones first: what a player can tell him in each call. "take" with lines is a paper: he is given it with
## those lines on it, does what it says, and calls again. "notes" are the two things he is told to write down after every job.
const WAYS: Dictionary = {
	"florist": [[["cable", "f_box/lan2", "f_box/wan"]], [["cable", "f_till", "f_box/lan3"], ["cable", "f_fibre", "f_box/wan"]]],
	"driving": [[["address", "d_two", "itself"], ["address", "d_print", "d_desk"]], [["address", "d_print", "d_one"], ["address", "d_two", "d_one"]]],
	"bowling": [[["cable", "b_box/lan4", "b_wall/s2"], ["cable", "b_card", "b_wall/k2"]], [["box", "s8", "b_kiosk"], ["cable", "b_card", "b_s8"]]],
	"sewing": [
		[["stand", "sew_box", "shop"], ["cable", "sew_fibre", "sew_wall/v1"], ["cable", "sew_wall/s2", "sew_box/wan"], ["cable", "sew_till", "sew_box/lan1"], ["cable", "sew_card", "sew_box/lan2"], ["cable", "sew_rose", "sew_box/lan3"],
			["cable", "sew_box/lan4", "sew_wall/s1"], ["cable", "sew_wall/v2", "sew_back"]],
		[["stand", "sew_box", "vault"], ["box", "s8", "shop"], ["cable", "sew_fibre", "sew_box/wan"], ["cable", "sew_back", "sew_box/lan1"], ["cable", "sew_box/lan2", "sew_wall/v1"], ["cable", "sew_wall/s2", "sew_s8/1"],
			["cable", "sew_till", "sew_s8"], ["cable", "sew_card", "sew_s8"], ["cable", "sew_rose", "sew_s8"]],
	],
	"two": [
		[["pack", "r5", ""], ["go", "petrol", ""], ["go", "bakery", ""], ["box", "r5", "bun_old"]],
		[["go", "bakery", ""], ["box", "s8", "bun_old"], ["address", "bun_shop", "bun_print"], ["address", "bun_oven", "bun_shop"], ["go", "petrol", ""]],
		[["go", "petrol", ""], ["go", "bakery", ""], ["box", "s8", "bun_old"], ["address", "bun_oven", "bun_print"], ["address", "bun_shop", "bun_print"]],
	],
	"league": [[["cable", "l_fibre", "l_air/wan"], ["cable", "l_air/lan1", "l_box/wan"]], [["box", "r8", "l_box"], ["cable", "l_lanes", "l_s8"], ["cable", "l_air/wan", "l_r8/lan2"], ["own_net", "l_r8/lan2", ""]]],
	"letter": [[["take", "old_out new_in card_on pcs_on try_card back", ""]]],
	"alone": [[["pool_below", "a_box", ""], ["notes", "cables typed", ""]], [["address", "a_print", "outside"], ["notes", "typed done", ""]], [["address", "a_print", "itself"], ["notes", "outside done", ""]]],
	"mack": [[["box", "s8", "mk_wash_r"], ["address", "mk_till", "itself"]], [["new_numbers", "mk_r", "192.168.2.0"], ["open_for", "mk_wash_r", "mk_till"]],
		[["new_numbers", "mk_wash_r", "192.168.2.0"], ["address", "mk_till", "itself"], ["open_for", "mk_wash_r", "mk_till"]]],
}

## Somebody who asks a few things that matter, looks at the drawing, and then says what to do.
const WELL: Dictionary = {
	"florist": [["customer", "changed", ""], ["f_box", "all", ""], ["f_box", "says", ""]],
	"driving": [["customer", "changed", ""], ["d_two", "address", ""], ["d_print", "address", ""]],
	"bowling": [["customer", "need", ""], ["place", "around", ""], ["b_box", "all", ""], ["b_cam", "says", ""], ["b_wall/k2", "goes", ""]],
	"sewing": [["customer", "need", ""], ["customer", "wires", ""], ["sew_wall/v1", "goes", ""]],
	"two": [["customer", "petrol_now", ""], ["customer", "bakery_looks", ""], ["customer", "bakery_box", ""], ["customer", "bakery_pay", ""]],
	"league": [["customer", "private", ""], ["l_phone", "reach", "l_desk"]],
	"letter": [["customer", "need", ""], ["customer", "closed", ""]],
	"alone": [["customer", "days", ""], ["customer", "new", ""], ["place", "around", ""], ["a_print", "address", ""], ["a_temp", "address", ""], ["a_box", "lends", ""]],
	"mack": [["customer", "need", ""], ["customer", "till", ""], ["mk_r", "address", ""], ["mk_wash_r", "address", ""], ["mk_till", "address", ""]],
}
## Somebody who does what the customer believes, and then tries things.
const GUESSES: Dictionary = {
	"florist": [["restart", "f_box", ""], ["take_out", "f_card", ""], ["cable", "f_card", "f_box/lan3"], ["cable", "f_box/lan2", "f_box/lan1"], ["cable", "f_till", "f_box/lan1"]],
	"driving": [["take_out", "d_two", ""], ["cable", "d_two", "d_switch"], ["address", "d_two", "d_one"], ["restart", "d_box", ""], ["address", "d_print", "d_two"]],
	"bowling": [["cable", "b_card", "b_box"], ["cable", "b_card", "b_wall/k2"], ["cable", "b_wall/s2", "b_wall/s1"], ["cable", "b_box/lan2", "b_wall/s2"], ["cable", "b_lanes", "b_box/lan2"], ["take_out", "b_cam", ""], ["cable", "b_wall/s2", "b_box/lan4"], ["cable", "b_box/lan3", "b_wall/s1"]],
	"sewing": [["stand", "sew_box", "shop"], ["cable", "sew_fibre", "sew_wall/v1"], ["cable", "sew_wall/s1", "sew_box/wan"], ["cable", "sew_till", "sew_box/lan1"], ["cable", "sew_card", "sew_box/lan2"], ["cable", "sew_rose", "sew_box/lan3"],
			["cable", "sew_box/lan4", "sew_wall/s2"], ["cable", "sew_wall/v2", "sew_back"], ["take", "", ""],
			["restart", "sew_box", ""], ["take_out", "sew_card", ""], ["cable", "sew_card", "sew_box"], ["address", "sew_back", "sew_till"], ["address", "sew_back", "itself"], ["cable", "sew_box/wan", "sew_box/lan4"]],
	"two": [["go", "bakery", ""], ["restart", "bun_old", ""], ["cable", "bun_print", "bun_old/5"], ["pack", "r5", ""], ["box", "r5", "bun_old"], ["go", "petrol", ""]],
	"league": [["take", "", ""], ["restart", "l_air", ""], ["take_out", "l_air/wan", ""], ["cable", "l_fibre", "l_air/wan"], ["cable", "l_air/lan1", "l_box/wan"]],
	"letter": [["take", "old_out new_in try_card back", ""], ["take", "old_out new_in card_on pcs_on try_card back", ""]],
	"alone": [["restart", "a_box", ""], ["restart", "a_s8", ""], ["pool_below", "a_box", ""], ["notes", "done outside", ""]],
	"mack": [["restart", "mk_wash_r", ""], ["restart", "mk_r", ""], ["new_numbers", "mk_wash_r", "192.168.2.0"], ["address", "mk_till", "itself"], ["open_for", "mk_wash_r", "mk_till"]],
}


## Nothing of the school, so that he comes as soon as the sawmill has settled. With `school` its three papers come first.
func zeb_ready(school: bool = false) -> GameHost:
	var h: GameHost = firm_ready()
	Errands.forced = 1 if school else 0
	Zeb.forced = 1
	Zeb.autumn_forced = -1
	ZebDays.forced = -1
	ZebAlone.forced = -1
	ZebSame.forced = -1
	ZebAway.forced = -1
	return h


## He has written.
func written() -> GameHost:
	if _asked_save.is_empty():
		var made: GameHost = zeb_ready()
		until(made, func() -> bool: return z(made).get("stage", "") == Zeb.ASKED)
		_asked_save = made.to_save()
	var h: GameHost = host()
	Errands.forced = 0
	Zeb.forced = 1
	Zeb.autumn_forced = -1
	ZebDays.forced = -1
	ZebAlone.forced = -1
	ZebSame.forced = -1
	ZebAway.forced = -1
	OutWork.forced = 1
	MillWork.forced = 1
	check(h.load_save(JSON.parse_string(JSON.stringify(_asked_save)) as Dictionary), "the evening he writes loads")
	return h


## It is agreed, and he is on the phone from this customer. The ones before are done in the shortest way.
func on_phone(id: String, deal: String = "both") -> GameHost:
	var h: GameHost = written()
	Zeb.autumn_forced = -1 if Zeb.summer().has(id) else 1
	if id == ZebSame.ID:
		ZebSame.forced = 1
	if not Zeb.order().has(id):
		ZebDays.forced = 1
	if not Zeb.order().has(id):
		ZebAlone.forced = 1
	does(h, SettleZebCommand.new(deal))
	for earlier: String in Zeb.order():
		until(h, func() -> bool: return bool(z(h)["rings"]))
		does(h, AnswerZebCommand.new())
		if earlier == id:
			return h
		solve(h, WAYS[earlier][0])
		does(h, HangUpZebCommand.new("done"))
	return h


## A customer has been in touch, and Zeb is told to go there.
func send_him(h: GameHost) -> void:
	if (z(h).get("wants", {}) as Dictionary).is_empty():
		return
	if bool(z(h)["wants"]["rings"]):
		does(h, HearCustomerCommand.new())
	elif not bool(z(h)["wants"]["heard"]):
		does(h, NoteSeenCommand.new(Zeb.read_key(str(z(h)["wants"]["id"]))))  # a mail or a note is read first
	does(h, SendZebCommand.new())


func z(h: GameHost) -> Dictionary:
	return Zeb.snapshot(h._sim) if h._sim.firm.zeb.is_on() else {}


func call_of(h: GameHost) -> Dictionary:
	return z(h).get("call", {})


func until(h: GameHost, reached: Callable) -> void:
	for turn: int in 120:
		send_him(h)
		if bool(reached.call()):
			return
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	check(false, "it never comes")


## Ask about everything there is, until nothing new can be asked.
func ask_all(h: GameHost) -> void:
	for turn: int in 200:
		var left: Array = (call_of(h).get("can_ask", []) as Array).filter(func(one: Dictionary) -> bool: return not bool(one["asked"]))
		if left.is_empty():
			return
		does(h, AskZebCommand.new(left[0]["about"], left[0]["what"], left[0]["to"]))
		if call_of(h).is_empty():
			until(h, func() -> bool: return bool(z(h)["rings"]))
			does(h, AnswerZebCommand.new())


## One of the three: "well", "all" or "guess".
func play(h: GameHost, how: String) -> void:
	var id: String = str(call_of(h)["id"])
	match how:
		"well":
			for one: Array in WELL[id]:
				does(h, AskZebCommand.new(one[0], one[1], one[2]))
		"all":
			ask_all(h)
		"guess":
			look_around(h)
	for one: Array in (GUESSES if how == "guess" else {id: WAYS[id][0]})[id]:
		if one[0] == "take":
			send(h, str(one[1]))
			continue
		if one[0] == "notes":
			does(h, PickNotesCommand.new(Array(str(one[1]).split(" "))))
			continue
		var reply: Dictionary = does(h, SuggestZebCommand.new(one[0], one[1], one[2]))
		if bool(reply["asks"]):
			does(h, SuggestZebCommand.new(one[0], one[1], one[2], true))
		if how == "all" and one[0] == "go":
			ask_all(h)
	send(h)


func look_around(h: GameHost) -> void:
	if (call_of(h)["can_ask"] as Array).any(func(one: Dictionary) -> bool: return one["what"] == "around"):
		does(h, AskZebCommand.new("place", "around", ""))


## What is only drawn he takes with him, and rings when it is built. With `lines` he is given a paper with those on it first.
func send(h: GameHost, lines: String = "") -> void:
	if lines != "":
		does(h, WriteSlipsCommand.new(Array(lines.split(" "))))
	elif not bool(call_of(h).get("paper", false)):
		return
	does(h, HangUpZebCommand.new("take"))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())


func tell(h: GameHost, one: Array) -> Dictionary:
	if str(one[0]) == "take":
		send(h, str(one[1]))
		return {"ok": true}
	if str(one[0]) == "notes":
		return does(h, PickNotesCommand.new(Array(str(one[1]).split(" "))))
	return does(h, SuggestZebCommand.new(str(one[0]), str(one[1]), str(one[2]), true))


## Tell him this, whatever has been spoken of. What is not on the drawing yet he is asked for first.
func solve(h: GameHost, way: Array) -> void:
	look_around(h)
	for one: Array in way:
		tell(h, one)
	send(h)
	check(bool(call_of(h)["works"]), "%s: it works after %s" % [call_of(h)["id"], way])


func net_state(h: GameHost, id: String) -> Array:
	return h._sim.how_site(id)["needs"]
