extends "res://tests/case_zeb.gd"
## The customers get in touch with the firm, and the player sends Zeb. He never knows of a customer before we do.

const CALLS: Array = ["florist", "driving", "bowling", "sewing", "two"]


func wants_of(h: GameHost) -> Dictionary:
	return z(h).get("wants", {}) as Dictionary


## The evenings go by and nobody sends him anywhere, until a customer has been in touch.
func to_customer(h: GameHost) -> void:
	for turn: int in 60:
		if not wants_of(h).is_empty():
			return
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	check(false, "no customer gets in touch")


## A mail or a note is read before he can be sent, as the player does it.
func read_it(h: GameHost) -> void:
	if str(wants_of(h).get("how", "call")) != "call":
		does(h, NoteSeenCommand.new(Zeb.read_key(str(wants_of(h)["id"]))))


## With the ones before it done in the shortest way.
func customer(id: String) -> GameHost:
	var h: GameHost = written()
	does(h, SettleZebCommand.new("both"))
	for earlier: String in CALLS:
		to_customer(h)
		if earlier == id:
			return h
		send_him(h)
		does(h, AnswerZebCommand.new())
		solve(h, WAYS[earlier][0])
		does(h, HangUpZebCommand.new("done"))
	return h


func test_the_customer_comes_first() -> void:
	for id: String in CALLS:
		var h: GameHost = customer(id)
		equal(str(wants_of(h)["id"]), id, "who it is")
		check(not bool(z(h)["rings"]), id + ": Zeb does not call before he has been sent")
		check(not bool(h.submit(AnswerZebCommand.new())["ok"]), id + ": and cannot be answered")
		if bool(wants_of(h)["rings"]):
			equal(now(h), "zeb_customer", id + ": the step")
			check(not bool(h.submit(SendZebCommand.new())["ok"]), id + ": nobody is sent before the phone is answered")
			does(h, HearCustomerCommand.new())
			check(not bool(h.submit(HearCustomerCommand.new())["ok"]), id + ": it is answered once")
		elif str(wants_of(h)["how"]) != "call":
			equal(now(h), "zeb_read_" + str(wants_of(h)["how"]), id + ": read first")
			check(not bool(h.submit(SendZebCommand.new())["ok"]), id + ": nobody is sent before it is read")
			read_it(h)
		equal(now(h), "zeb_send", id + ": then he is sent")
		var clock: int = h._sim.firm.clock
		var said: Dictionary = does(h, SendZebCommand.new())
		check(bool(said["today"]) and h._sim.firm.clock > clock, id + ": it takes him a while to get there")
		check(bool(z(h)["rings"]), id + ": he calls the same day")
		check(not bool(h.submit(SendZebCommand.new())["ok"]), id + ": he is sent once")


func test_waiting_three_days_loses_nobody() -> void:
	for id: String in CALLS:
		var h: GameHost = customer(id)
		var asked: int = h._sim.firm.day
		var paid: int = h._sim.firm.zeb.worked
		for turn: int in 3:
			does(h, EndDayCommand.new(h._sim.firm.day + 1))
			equal(int(wants_of(h).get("day", -1)), asked, id + ": still waiting, since the day it was")
			var how: String = str(wants_of(h)["how"])
			equal(now(h), "zeb_send" if how == "call" else "zeb_read_" + how, id + ": Jocke took the call, and a mail or a note waits to be read")
			check(JSON.stringify(Zeb.waiting(h._sim.firm)).contains(str(GameDate.of(asked)["text"])), id + ": the calendar says since when")
		check(h._sim.firm.zeb.worked <= paid, id + ": he has not been paid for waiting (the 25th empties it)")
		read_it(h)
		does(h, SendZebCommand.new())
		until(h, func() -> bool: return bool(z(h)["rings"]))
		does(h, AnswerZebCommand.new())
		solve(h, WAYS[id][0])
		does(h, HangUpZebCommand.new("done"))


func test_too_late_for_today() -> void:
	var h: GameHost = customer("driving")
	h._sim.firm.clock = GameDate.minutes_of("18:40")
	read_it(h)
	check(not bool(does(h, SendZebCommand.new())["today"]), "he goes there tomorrow")
	check(not bool(z(h)["rings"]), "and does not call tonight")
	equal(now(h), "zeb_wait", "nothing more today")
	check(bool(z(h)["ring_day"] > h._sim.firm.day), "the day is known")
	until(h, func() -> bool: return bool(z(h)["rings"]))


func test_nobody_knows_of_a_customer_before_they_call() -> void:
	var h: GameHost = written()
	does(h, SettleZebCommand.new("both"))
	for one: Dictionary in Zeb.waiting(h._sim.firm):
		check(not bool(one.get("told", false)), "nobody has told: %s" % [one])


func test_it_is_kept_in_the_save() -> void:
	for id: String in CALLS:
		var h: GameHost = customer(id)
		var again: GameHost = host()
		check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), id + " loads")
		equal(wants_of(again), wants_of(h), id + " waits as before")
		var old: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
		old["firm"]["zeb"]["call"]["told"] = {}
		check(not host().load_save(old), id + ": waiting since no day is refused")
		old["firm"]["zeb"]["call"]["state"] = Zeb.RINGS
		again = host()
		check(again.load_save(old), id + ": one from before the customers called loads")
		check(bool(z(again)["rings"]), id + ": and he calls as he did")


## The school and the ending leave no long quiet, and nobody comes the same day as another.
func test_the_last_one_comes_half_way() -> void:
	var h: GameHost = customer("two")
	var days: Array = (h._sim.firm.zeb.done as Array).map(func(one: Dictionary) -> int: return int(one["day"]))
	days.append(int(wants_of(h)["day"]))
	for i: int in range(1, days.size()):
		check(days[i] > days[i - 1], "one at a time: %s" % [days])
		check(days[i] - days[i - 1] <= 14, "two weeks at most: %s" % [days])
