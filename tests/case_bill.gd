extends "res://tests/case_spring.gd"
## Base for the tests of the two bills nobody has paid. owes(who) gives a host on the evening of 26 February with January over and nothing else in the way, played there through
## the host. Ingegerd's paper hangs there the same evening, and is only left there when `with_per` is set: see tests/test_thin_days.gd. The rest of the story is played by the helpers: calls(), comes(), sits(), sorts().

const PLAIN: Dictionary = {"ours_1": "week", "ours_2": "week", "lottery": "away", "tyres": "week", "rent": "week", "tax": "week", "pipes": "wait", "van": "week", "wedding": "week", "remind": "away"}


var with_per: bool = false


func bill(h: GameHost) -> Dictionary:
	return h._sim.firm.spring.bill


func shown(h: GameHost) -> Dictionary:
	return its(h)["bill"]


## The evening the bills are spoken of. Neither of the two customers of January got us, so that nothing else is on its way.
func owes(prepare: Callable = Callable()) -> GameHost:
	spring_opened()
	var key: String = ("bill_owes_per" if with_per else "bill_owes") if not prepare.is_valid() else ""
	if key == "" or not _kept.has(key):
		var h: GameHost = on("letters", "nobody")
		answers_letters(h, "no", "no")
		if prepare.is_valid():
			prepare.call(h)
		go(h, "garage")
		until_day(h, GameDate.day_of(2009, 2, 26))
		if not with_per:
			without_per(h)
		if key == "":
			return h
		_kept[key] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "the evening loads")
	return out


## The bills are all there is to do this evening.
func without_per(h: GameHost) -> void:
	h._sim.firm.errands.papers.assign(h._sim.firm.errands.papers.filter(func(one: Dictionary) -> bool: return str(one["id"]) != PerDoor.ID))
	h._rest = {}


func until_day(h: GameHost, day: int) -> Array:
	var seen: Array = []
	go(h, "garage")
	while h._sim.firm.day < day:
		seen.append_array(does(h, EndDayCommand.new(mini(day, h._sim.firm.day + 1)))["events"] as Array)
		h._sim.place = "garage"
	return seen


func types(events: Array) -> Array:
	return events.map(func(event: Dictionary) -> String: return str(event["type"]))


func calls_him(h: GameHost, lines: Array) -> String:
	var out: PackedStringArray = []
	for line: String in ["", "about"] + lines:
		for one: Dictionary in does(h, BillCallCommand.new("tomas", line))["says"]:
			out.append(str(one["text"]))
	return " ".join(out)


## The evening he sits there with the bag.
func comes(h: GameHost) -> void:
	calls_him(h, ["bring"])
	until_day(h, int(bill(h)["comes"]))
	go(h, "office")


func bag(h: GameHost, what: String, with: String = "", pile: String = "") -> String:
	return " ".join(PackedStringArray((does(h, BillBagCommand.new(what, with, pile))["says"] as Array).map(func(one: Dictionary) -> String: return str(one["text"]))))


## Everything out of the bag, each in its pile. `his` is "keep" when he takes the hospital's two home, and "valves" when he is told what we know.
func sorts(h: GameHost, piles: Dictionary = PLAIN, his: String = "keep") -> void:
	bag(h, "sit")
	while str(shown(h)["bag"]["next"]) != "":
		var id: String = shown(h)["bag"]["next"]
		if bool(shown(h)["bag"]["his_next"]):
			if his == "keep":
				bag(h, "keep", id)
				continue
			bag(h, "say", "valves")
		if not bool(h.submit(BillBagCommand.new("open", id))["ok"]):
			return      # the one before it lies there without a pile
		if piles.has(id):
			bag(h, "lay", id, piles[id])
		elif str(shown(h)["bag"]["next"]) == id:
			return      # one is left without a pile


func machine_power(h: GameHost, on: bool) -> void:
	h._sim.set_machine_power(Bill.machine(h._sim).id, on)
	h._sim.after_command("set_machine_power")


func booked(h: GameHost, from: int) -> Array:
	return (firm(h)["book"] as Array).filter(func(line: Dictionary) -> bool: return int(line["day"]) >= from and str(line["text"]).contains("Tomas"))


func got(h: GameHost, from: int) -> int:
	return booked(h, from).reduce(func(sum: int, line: Dictionary) -> int: return sum + int(line["amount"]), 0)


func mails(h: GameHost) -> Array:
	return shown(h)["mails"]


func whole(text: String) -> void:
	check(text != "" and not text.contains("{") and not text.contains("%"), "a whole sentence: " + text)
