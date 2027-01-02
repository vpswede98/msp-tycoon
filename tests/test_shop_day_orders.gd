extends "res://tests/case_shop_day.gd"
## Every order of the pieces, both roads for the files, shut or not, the names made shorter or not, the old computer left on or not, at either end, with each of the four and with
## nobody. No way ends in a wall, none takes more than two days, and every order is in one place, once, or told as lost and why.

const WHO: PackedStringArray = ["malin", "kent_ove", "dragan", "marita", "nobody"]
const LAST_ONES: Array = ["shut", "last", "open", "names", "printer", "test"]


## A game with nobody looking at it. The state for the screen is made after every command, and is half of the time a play here takes. What it says is tested in
## test_shop_day.gd and test_shop_day_saves.gd.
class Unseen extends GameHost:
	func get_state() -> Dictionary:
		return {}


func _unseen(who: String) -> GameHost:
	spring_opened()
	if not _kept.has("shop_" + who):
		shop(who)
	var h := Unseen.new()
	check(h.load_save(JSON.parse_string(_kept["shop_" + who]) as Dictionary), "the morning loads")
	return h


## What can be done of this list now, the first there is, by anybody who can. Returns "" when there is nothing.
func _next(h: GameHost, wishes: Array) -> String:
	var all: Array = ShopWork.all(h._sim)  # once: nothing is done before this returns
	for wish: String in wishes:
		if wish == "names":
			if _names(h):
				return wish
			continue
		for one: Dictionary in all:
			if str(one["what"]) == wish and bool(one["ok"]) and str(one["how"]) in ["", "server", "shop_clocks"]:
				works(h, wish, str(one["by"]), str(one["how"]))
				return wish
	return ""


func _names(h: GameHost) -> bool:
	var did: bool = false
	for owner: String in ShopDay.SHOPS:
		if ShopDay.machine_of(h._sim, owner) != null and outside(h, owner) != "" and h._sim.name_memory.address(ShopDay.host_name(owner)) != Ip.parse(outside(h, owner)):
			does(h, ShopNameCommand.new(owner, outside(h, owner)))
			did = true
	return did


## Play it to the end with these wishes, the most wanted first. Drives, waits and stops for the day when nothing else can be done.
func _play(h: GameHost, how: Dictionary) -> void:
	var about: String = str(how)
	if bool(how["short"]):
		keeps(h, 5)
	if str(how["end"]) == "table":
		does(h, ShopDriveCommand.new("table"))
	var done_once: Dictionary = {}
	for _step: int in 160:
		if str(day(h)["stage"]) != "today":
			if str(day(h)["stage"]) == "over":
				break
			does(h, EndDayCommand.new())
			check(int(day(h)["nth"]) <= 2, "two days at the most %s" % about)
			continue
		var wishes: Array = ["machines", "ways"] if str(day(h)["with"]) != "" else []
		if str(day(h)["with"]) == "" and not ShopWork.has_machines(h._sim) and h._sim.place == "garage":
			built(h)
		wishes.append_array(["sort", "send"] if str(how["road"]) == "line" else ["sort", "in", "fetch", "trip", "out"])
		for piece: String in how["order"]:
			if piece == "shut" and (not bool(how["shut"]) or done_once.has("open")) or done_once.has(piece) and piece != "names":
				continue
			wishes.append(piece)
		if int(day(h)["copy"]) >= 0 and bool(day(h)["open"]) and (str(how["old"]) != "stays" or int(day(h)["nth"]) == 2):
			if str(how["old"]) == "stays" and not ShopClock.only_under_table(day(h)).is_empty():
				wishes.append("last")
			wishes.append_array(["off"] if str(how["old"]) == "off" and int(day(h)["nth"]) == 1 else ["empty", "carry"])
		if str(day(h)["other"]) == "" and h._sim.place == "garage":
			wishes.append("go")
		var did: String = _next(h, wishes)
		if did != "":
			done_once[did] = true
			continue
		if faults(h).is_empty():
			works(h, "five")
			continue
		var other: String = "ours" if h._sim.place == "barometerboden" else "table"
		if not (day(h)["own"] as Dictionary).is_empty():
			works(h, "wait", "you", "them")
		elif str(day(h)["with"]) == "" and int(done_once.get("drives", 0)) < 6 and bool(ShopDay.check_drive(h._sim, other)["ok"]):
			done_once["drives"] = int(done_once.get("drives", 0)) + 1
			does(h, ShopDriveCommand.new(other))
		else:
			works(h, "five")
			done_once["drives"] = 0
	equal(str(day(h)["stage"]), "over", "it comes to an end %s" % about)
	does(h, EndDayCommand.new())
	orders_are_right(h, about)
	equal(ShopClock.only_under_table(day(h)), [], "nothing is only under the table %s" % about)
	check(not (day(h)["orders"] as Array).any(func(one: Dictionary) -> bool: return bool(one["twice"])), "nothing is in both places %s" % about)
	check(not ShopEnd.faults(h._sim).any(func(one: Dictionary) -> bool: return str(one["id"]) != "notice"), "and it works %s: %s" % [about, str(faults(h))])
	var jocke: bool = (day(h)["causes"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == "jocke")
	check(not jocke, "done without Jocke %s" % about)
	for one: Dictionary in day(h)["orders"]:
		check((str(one["where"]) == "lost") == (str(one["why"]) != ""), "lost, and why %s" % about)


func _choices(who: String, end: String) -> void:
	for road: String in ["disk", "line"]:
		for shut: bool in [true, false]:
			for short: bool in [true, false]:
				for old: String in ["stays", "off", "out"]:
					_play(_unseen(who), {"who": who, "end": end, "road": road, "shut": shut, "short": short, "old": old, "order": LAST_ONES})


func test_choices_malin_ours() -> void: _choices("malin", "ours")
func test_choices_malin_table() -> void: _choices("malin", "table")
func test_choices_kent_ove_ours() -> void: _choices("kent_ove", "ours")
func test_choices_kent_ove_table() -> void: _choices("kent_ove", "table")
func test_choices_dragan_ours() -> void: _choices("dragan", "ours")
func test_choices_dragan_table() -> void: _choices("dragan", "table")
func test_choices_marita_ours() -> void: _choices("marita", "ours")
func test_choices_marita_table() -> void: _choices("marita", "table")
func test_choices_nobody_ours() -> void: _choices("nobody", "ours")
func test_choices_nobody_table() -> void: _choices("nobody", "table")


static func orders_of(pieces: Array) -> Array:
	if pieces.size() < 2:
		return [pieces]
	var out: Array = []
	for i: int in pieces.size():
		var rest: Array = pieces.duplicate()
		rest.remove_at(i)
		for one: Array in orders_of(rest):
			out.append([pieces[i]] + one)
	return out


## The five last pieces in every order, 120 of them, in shares of 30, with somebody and alone by turns.
func _every_order(share: int) -> void:
	var all: Array = orders_of(["shut", "last", "open", "names", "printer"])
	for i: int in range(share * 30, (share + 1) * 30):
		_play(_unseen("nobody" if i % 2 == 0 else "malin"), {"who": i % 2, "end": "ours" if i % 4 < 2 else "table", "road": "disk", "shut": true, "short": i % 3 == 0, "old": ["stays", "off", "out"][i % 3], "order": all[i] + ["test"]})


func test_every_order_1() -> void: _every_order(0)
func test_every_order_2() -> void: _every_order(1)
func test_every_order_3() -> void: _every_order(2)
func test_every_order_4() -> void: _every_order(3)
