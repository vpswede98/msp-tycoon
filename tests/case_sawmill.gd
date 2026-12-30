extends "res://tests/case_site.gd"
## The sawmill, from the evening Micke has sat down in the new office. The way there is played once, by somebody who
## follows the guide, and then loaded from its save.

const NET := "198.51.100.10"

static var _micke: String = ""


## False in tests about nothing but the storm: three papers come the morning after it, and one of them is a new computer at Rolf's.
## Whoever plays the sawmill through meets them, in test_mill_played.gd.
var papers_too: bool = true


## The evening stage (a) ends.
func micke_sits(open: bool = true) -> GameHost:
	OutWork.forced = 1
	MillWork.forced = 1  # the way there is played in the game as it is, with everybody who may write
	Errands.forced = -1
	if _micke == "":
		var night: RefCounted = (load("res://tests/case_night.gd") as GDScript).new()
		var h: GameHost = night.call("woken") as GameHost
		night.call("to_morning", h, "after the night")
		var story: RefCounted = (load("res://tests/story2.gd") as GDScript).new()
		story.call("play_on", h)
		check((story.get("problems") as Array).is_empty(), "\n".join(PackedStringArray(story.get("problems") as Array)))
		_micke = JSON.stringify((story.get("h") as GameHost).to_save())
	MillWork.forced = 1 if open else 0
	Errands.forced = -1 if papers_too else 0
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_micke) as Dictionary), "the save loads")
	return out


func mill(h: GameHost) -> Dictionary:
	return firm(h)["mill"]


func step(h: GameHost, expected: String, label: String = "") -> void:
	equal(Guide.step(h.get_state()), expected, "the step, %s" % label)


## Rolf stands in the door.
func in_the_door() -> GameHost:
	var h: GameHost = micke_sits()
	if str(h.get_state()["place"]["at"]) != "garage":
		does(h, GoCommand.new("garage"))
	rest(h)
	equal(mill(h)["state"], "door", "he comes the next working day")
	return h


## Out at the sawmill, after Rolf has shown them round.
func shown_round() -> GameHost:
	var h: GameHost = in_the_door()
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("rolf"))
	does(h, TalkCommand.new("rolf", "look"))
	does(h, GoCommand.new("mill"))
	does(h, TalkCommand.new("rolf"))
	return h


## The newest one, since a broken one can still stand there.
func order_of(h: GameHost, item: String) -> int:
	var found: int = -1
	for order: Dictionary in firm(h)["orders"]:
		if str(order["item"]) == item and str(order.get("site", "")) == "mill" and not str(order["state"]) in ["returned", "broken"]:
			found = int(order["id"])
	return found


## Order it from the garage, and come back when it is there.
func fetch(h: GameHost, item: String) -> void:
	does(h, GoCommand.new("garage"))
	does(h, OrderItemCommand.new(item, "mill"))
	step(h, "wait_mill_parts", item)
	rest(h)
	step(h, "go_mill_parts", item)
	does(h, GoCommand.new("mill"))


func put_up(h: GameHost, item: String) -> void:
	does(h, PlaceDeviceCommand.new(order_of(h, item)))
	if item == "fibre_set":
		by_hand(h)


## Everything in the fibre set put up, from the office and over the yard, with the plugs hanging by the converters.
func by_hand(h: GameHost, hooks: Array = MillGlass.hooks()) -> void:
	wall_box(h, "office")
	bring_in(h, "office")
	carry(h, "saw")
	for hook: String in hooks:
		does(h, LayFibreCommand.new(0, 0, hook))
	bring_in(h, "saw")
	wall_box(h, "saw")


func wall_box(h: GameHost, side: String) -> void:
	var usual: Dictionary = MillGlass.facts_of()["usual"][side]
	does(h, WallBoxCommand.new(str(usual["wall"]), int(usual["along"]), int(usual["up"])))
	does(h, BoxLeadCommand.new(MillGlass.BOX_OF[side]))


## The drum is taken to the wall of a house.
func carry(h: GameHost, side: String) -> void:
	var hole: Array = MillGlass.facts_of()["holes"][side]
	does(h, LayFibreCommand.new(int(hole[0]) + 400, int(hole[1]) + 900))


func bring_in(h: GameHost, side: String) -> void:
	if not MillGlass.is_laid(h._sim):
		carry(h, side)
	does(h, FibreEndCommand.new(side, "in"))


## Sit at the computer in the saw house until the list goes away.
func see_it_go(h: GameHost) -> void:
	does(h, LookCommand.new("m_saw"))
	for turn: int in 2:
		if not (mill(h)["looked"] as Array).has("list_gone"):
			does(h, LineTurnCommand.new())
			does(h, LookCommand.new("m_saw"))
	check((mill(h)["looked"] as Array).has("list_gone"), "it was seen")


## Sit there again, when it has been mended.
func see_it_stay(h: GameHost) -> void:
	step(h, "see_list")
	does(h, LookCommand.new("m_saw"))


func cut(h: GameHost) -> void:
	does(h, CutCableCommand.new(cable_in(h, "m_saw/eth0")))


func join(h: GameHost, a: String, b: String) -> void:
	does(h, ConnectCableCommand.new(a, b))


## The two halves into two ports at the post.
func halves(h: GameHost, first: String, second: String) -> void:
	join(h, "m_office/5", first)
	join(h, second, "m_saw/eth0")


func works(h: GameHost, label: String) -> void:
	equal([mill(h)["mended"], mill(h)["list"]], [true, "there"], label + ": it works")
	if bool(mill(h)["exposed"]) and MillGuide.is_joined_by_fibre(h.get_state()):
		# The old cable is still in, and that comes before anybody is told. Whoever wants to can go on all the same.
		step(h, "mill_pull_old", label)
		does(h, LookCommand.new("m_saw"))
		return
	if not (mill(h)["looked"] as Array).has("list_stays"):
		see_it_stay(h)
	step(h, "show_mill", label)


## Rolf is shown, the bill is written and paid. Returns what came in.
func to_the_money(h: GameHost, label: String) -> int:
	works(h, label)
	equal(does(h, ShowWorkCommand.new("mill")).get("topic", ""), "mill/mended", label)
	check(Guide.step(h.get_state()) == ("mill_pull_old" if bool(mill(h)["exposed"]) and MillGuide.is_joined_by_fibre(h.get_state()) else "home_mill"), label + ": home, or the old cable first")
	does(h, GoCommand.new("garage"))
	step(h, "mill_invoice", label)
	var before: int = int(firm(h)["money"])
	var sent: Dictionary = does(h, InvoiceMillCommand.new())
	refused(h.submit(InvoiceMillCommand.new()), "ALREADY_SENT", label)
	var days: int = 0
	while str(mill(h)["state"]) != "paid" and days < 12:
		rest(h)
		days += 1
	equal(mill(h)["state"], "paid", label + ": he pays")
	check((firm(h)["book"] as Array).any(func(line: Dictionary) -> bool: return int(line["amount"]) == int(sent["amount"]) and str(line["text"]).begins_with("Grönåsens")), label + ": it is in the book")
	check(int(firm(h)["money"]) != before or int(sent["amount"]) > 0, label)
	equal(mill(h)["storm"], "rang", label + ": and that afternoon there is thunder")
	invoices_add_up(h, label)
	return int(sent["amount"])


## Rolf has paid, and the storm has been. `how` puts it up, from the evening after they were shown round.
func struck(how: Callable, told: Array = []) -> GameHost:
	var h: GameHost = shown_round()
	for mark: String in ["mark_office", "mark_saw"]:
		does(h, LookCommand.new(mark))
	for line: String in told:
		does(h, TalkCommand.new("rolf", line))
	how.call(h)
	to_the_money(h, "before the storm")
	return h


func half(h: GameHost) -> void:
	put_up(h, "s8_rolf")
	cut(h)
	halves(h, "m_half/1", "m_half/2")


func glass(h: GameHost, leave: String = "") -> void:
	fetch(h, "fibre_set")
	put_up(h, "fibre_set")
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0"), "m_saw/eth0"))
	equal(mill(h)["yard"]["office"], "m_office/5", "the other end stays in")
	if leave == "":
		does(h, YardPlugCommand.new("office", ""))
	join(h, "m_fo/fibre", "m_fs/fibre")
	join(h, "m_office/6", "m_fo/lan")
	join(h, "m_fs/lan", "m_saw/eth0")


func pick_up(h: GameHost) -> void:
	step(h, "phone_rolf")
	equal(PlaceTalk.caller(h.get_state())["id"], "rolf", "he is the one who rings")
	for line: String in PlaceTalk.opening(h.get_state()):
		check(not line.contains("{"), line)
	does(h, AnswerPhoneCommand.new(MillTalk.phone_says(h.get_state())[-1]))
