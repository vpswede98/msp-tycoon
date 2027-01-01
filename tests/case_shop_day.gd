extends "res://tests/case_spring.gd"
## Base for the tests of the Wednesday at Barometerboden. shop("malin") gives a host on the morning of 28 January, with whoever is asked for along, or "nobody".

const OLD := "203.0.113.147"
const LATE := 1440


func shop(who: String = "malin") -> GameHost:
	spring_opened()
	var key: String = "shop_" + who
	if not _kept.has(key):
		var h: GameHost = on("letters", who)
		answers_letters(h, "no", "wait")
		if who == "nobody":
			does(h, SkipNoteCommand.new())
		else:
			does(h, HangNoteCommand.new())
			until(h, "chairs")
			if who == "marita":
				# She only writes when none of the first three was taken.
				go(h, "office")
				does(h, HireCommand.new("nobody"))
				until(h, "chairs")
			to_before(h, who)
		until(h, "shop")
		calls_up(h, "shop")
		calls_up(h, "shop", "first")
		for _day: int in 12:
			if not day(h).is_empty():
				break
			does(h, EndDayCommand.new())
		equal(day(h).get("stage", "nothing"), "today", "the morning has come")
		equal(h._sim.firm.staff.hired, "" if who == "nobody" else who, "and it is %s who works here" % who)
		_kept[key] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "the morning loads")
	return out


## The state in the rules.
func day(h: GameHost) -> Dictionary:
	return h._sim.firm.spring.shop_day


func works(h: GameHost, what: String, by: String = "you", how: String = "") -> Dictionary:
	return does(h, ShopWorkCommand.new(what, how, by))


func stops(h: GameHost, what: String, code: String, by: String = "you", how: String = "") -> void:
	refuses(h, ShopWorkCommand.new(what, how, by), code)


func refuses(h: GameHost, command: NetCommand, code: String) -> void:
	var reply: Dictionary = h.submit(command)
	equal(str(reply.get("code", "OK")), code, "%s is refused" % command.type_name())
	check(str(reply.get("text", "")).contains(" ") and not str(reply.get("text", "")).contains("{"), "and says why: %s" % reply.get("text", ""))


func faults(h: GameHost) -> Array:
	return ShopEnd.faults(h._sim).map(func(one: Dictionary) -> String: return str(one["id"]))


func until_free(h: GameHost) -> void:
	if not (day(h)["own"] as Dictionary).is_empty():
		works(h, "wait", "you", "them")


## The machines and the ways in, as somebody of ours makes them. With nobody employed the test does it as Jocke would, without the time it takes.
func built(h: GameHost) -> void:
	if str(day(h)["with"]) != "":
		works(h, "machines", "ours", "server")
		until_free(h)
		works(h, "ways", "ours")
		until_free(h)
	else:
		equal(ShopHands.machines(h._sim, "server"), "machines", "there is room")
		equal(ShopHands.ways(h._sim), "ways", "they can be reached")
	h._sim.after_command("add_rule")


func outside(h: GameHost, owner: String) -> String:
	for address: int in IspLines.own_addresses(h._sim):
		if ShopClock.answers(h._sim, "net:unknown", address) == ShopDay.machine_of(h._sim, owner).id:
			return Ip.to_text(address)
	return ""


func name_all(h: GameHost, minutes: int = 0) -> void:
	for owner: String in ShopDay.SHOPS:
		does(h, ShopNameCommand.new(owner, outside(h, owner), minutes))


func keeps(h: GameHost, minutes: int) -> void:
	for owner: String in ShopDay.SHOPS:
		does(h, ShopNameCommand.new(owner, "", minutes))


## Every order is there once, in one place or lost, up to the minute that everything has been counted to.
func orders_are_right(h: GameHost, about: String = "") -> void:
	var its: Dictionary = day(h)
	var come: Array = (its["orders"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))
	for id: String in come:
		equal(come.count(id), 1, "%s once %s" % [id, about])
	for order: Dictionary in ShopDay.value("orders"):
		if ShopClock.order_minute(its, order) <= int(its["ran"]):
			check(come.has(str(order["id"])), "%s is counted %s" % [order["id"], about])


func kr_lost(h: GameHost) -> int:
	return ShopClock.sum(ShopClock.lost_since(day(h), 0))
