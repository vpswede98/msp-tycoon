extends "res://tests/walk_tomas.gd"
## The Saturday in Gävle with mouse and keyboard, in the real rooms.
##
##   godot --path . --script res://tests/walk_auction.gd -- <folder for pictures> 1920x1080 <part>
##
## told     the evening Jocke comes with the catalogue: it is read, turned over, written in, and answered
## no       the same evening, and the answer is no
## look     that morning: the map, the way there, everything that can be looked at and everybody who can be talked to
## bid      she is told to begin, and the player gets lots 21, 23 and 25, and lets the others go
## empty    nothing is bid on: it is watched, and then there is the yard and the way home
## poor     300 kr in the account: a hand that stays down
## yard     the bill, the door, three things out to the car, the man in the blue jacket, and home
## offer    he has lot 21 on his trailer, and sells it
## home     the office in the evening: what came home, and a cup of coffee
## leave    home before she has begun
## middle   the game is left while she sells, and loaded again
## save     from the save of the game being played, in one go: told, home by the calendar, there, everything bought that there is money for, home, and the
##          evening after. Only where that file is
## Any of them with _0 after it is the same without a command line in the game: the switch went at nine, and there are four lots.
##
## may      a firm that is in its second spring when it comes: the hall and the yard in another season

const CASE := "res://tests/case_auction.gd"
const DAYS := "res://tests/test_auction_days.gd"

var _case: RefCounted
var _console: int = 1
var _heard: PackedStringArray = []


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 2.0
	await wait(0.3)
	await stop_game()
	_case = (load(CASE) as GDScript).new()
	if mode.ends_with("_0"):
		_console = 0
		mode = mode.trim_suffix("_0")
	Console.forced = _console
	await call("_part_" + mode)
	print("WALK_AUCTION %s, command line %d, passed=%d failed=%d" % [mode, _console, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func auction() -> Dictionary:
	return firm()["auction"]


func hall() -> AuctionPlay:
	return play() as AuctionPlay


func bidding() -> Bidding:
	return hall().bidding


## The game as it is at this point of the story, loaded from a file as the player's is.
func _begin(h: GameHost) -> void:
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	await until(func() -> bool: return not bool(game.get("_day_busy")) and not bool(game.get("_intro_up")), 30.0)
	await wait(1.5)


func _that_morning() -> GameHost:
	var h: GameHost = _case.call("at", "going") as GameHost
	for i: int in 6:
		if int(h.get_state()["firm"]["day"]) == int(h.get_state()["firm"]["auction"]["day"]):
			break
		h.submit(EndDayCommand.new())
	return h


func _card() -> String:
	var hud: Hud = game.get("_hud") as Hud
	return (hud.get("_card_task") as Label).text + " | " + (hud.get("_card_where") as Label).text


func _is_said(part: String, seconds: float = 12.0) -> void:
	var ok: bool = await until(func() -> bool: return _spoken().contains(part), seconds)
	check("somebody says '%s'" % part, ok, _spoken())


func _paper() -> CatalogueSheet:
	return places().auction.sheet


## Every tag, and what can be clicked: at every step the way on is seen.
func _tag(part: String) -> void:
	var texts: PackedStringArray = mark_texts()
	check("a tag says '%s'" % part, Array(texts).any(func(text: String) -> bool: return text.contains(part)), str(texts))


func _use_kind(kind: String, target: String, from: Vector3, wanted: String = "", picture: String = "") -> void:
	var spot: Interactable = spot_of(kind, target)
	if spot == null:
		check("%s %s is there" % [kind, target], false)
		return
	await look(from, spot.global_position)
	await wait(0.2)
	check("%s %s: %s" % [kind, target, prompt()], game.call("_look_target") == spot and prompt().begins_with(wanted), _sees())
	if picture != "":
		await snap(picture)
	await click_world()
	await wait(0.4)


func _sees() -> String:
	var hit: Interactable = game.call("_look_target") as Interactable
	return (hit.kind + " " + hit.target if hit != null else "nothing") + " [" + prompt() + "]"


# ---------------------------------------------------------------------------
# The evening before

func _part_told() -> void:
	await _part_told_from(_case.call("at", "told") as GameHost)


func _part_told_from(h: GameHost) -> void:
	await _begin(h)
	await now_at("auction_told")
	await _is_said("Gävle", 20.0)
	print("        Jocke: ", _spoken(), "\n        card: ", _card())
	await _tag("read this")
	var paper: Node3D = game.get_node("Things/Catalogue") as Node3D if game.has_node("Things/Catalogue") else places().auction.get("_paper") as Node3D
	await look(paper.global_position + Vector3(0.1, 0, 0.95), paper.global_position)
	await wait(0.4)
	await snap("bench")
	check("the bench: " + prompt(), prompt().begins_with("Read the catalogue"), prompt())
	await click_world()
	check("it opens", await until(func() -> bool: return _paper().is_open))
	await wait(0.6)
	await snap("catalogue")
	await _on_paper(_paper(), "the catalogue")
	await wait(2.4)
	await mouse(centre_of(_paper().turn_button()))
	await wait(0.6)
	await snap("back_empty")
	await mouse(centre_of(_paper().field(Auction.lot_ids()[0])) if not _paper().answer_button(true).visible else centre_of(_paper().turn_button()))
	await wait(0.4)
	if _paper().side != "open":
		await mouse(centre_of(_paper().turn_button()))
		await wait(0.4)
	await mouse(centre_of(_paper().answer_button(mode != "no")))
	check("answered", await until(func() -> bool: return str(auction()["state"]) == ("going" if mode != "no" else "no")), str(auction()["state"]))
	await wait(1.6)
	await snap("answered")
	print("        Jocke: ", _spoken(), "\n        card: ", _card(), "   step ", step())
	if _paper().is_open:
		await tap(KEY_ESCAPE)
		await wait(0.6)
	print("        after: ", _spoken(), "\n        card: ", _card(), "   step ", step())
	await snap("after")


func _part_no() -> void:
	await _part_told()


# ---------------------------------------------------------------------------
# There

func _part_look() -> void:
	await _begin(_that_morning())
	await now_at("auction_go")
	await snap("that_morning")
	print("        card: ", _card())
	await _click_on_the_way("garage")
	await _look_round()


func _click_on_the_way(_from: String) -> void:
	await drive("auction", Vector3(0.0, 0, 2.2))
	await snap("arrived")
	print("        there: ", _spoken(), "\n        card: ", _card())


func _look_round() -> void:
	await now_at("auction_look")
	await _tag("lot " + Auction.lot_ids()[0])
	if _console == 0:
		check("the switch is sold", bool(hall().room.call("is_sold", "21")))
		check("and there is nothing to look at on it", not (hall().room.get_node("Lots/Lot21/Look_front") as Interactable).enabled)
		await look(Vector3(-3.0, 0, 0.3), Vector3(-4.09, 0.75, -0.24))
		await wait(0.5)
		await snap("switch_sold")
	for view: Array in [["hall", Vector3(3.3, 0, 2.6), Vector3(-1.5, 1.2, -1.5)], ["window_side", Vector3(-3.6, 0, 2.0), Vector3(1.5, 1.2, -2.0)], ["server_room", Vector3(5.2, 0, -2.0), Vector3(7.0, 1.0, -2.4)]]:
		await look(view[1] as Vector3, view[2] as Vector3)
		await wait(0.5)
		await snap(view[0])
	for id: String in ["21/front", "21/back", "21/top", "22/dishes", "22/cables", "23/box", "24/front", "24/bay", "25/machine"].filter(func(spot: String) -> bool: return Auction.spots().has(spot)):
		await use_spot("look", id)
		check(id + " is written down", (auction()["seen"] as Array).has(id))
		check("and seen on the slip", hall().slip.shown().get("found", "") != "", str(hall().slip.shown()))
		await wait(1.6)
		await snap("found_" + id.replace("/", "_"))
	for id: String in ["wall/rota", "wall/prices", "wall/letters", "wall/phone"]:
		await use_spot("look", id)
		await wait(0.4)
		await snap(id.replace("/", "_"))
	for who: String in ["po", "harbour", "jacket", "clerk", "jocke", "auctioneer"]:
		await _talk_with(who)
	await tap(KEY_TAB)
	check("Tab opens it", await until(func() -> bool: return _paper().is_open))
	await wait(0.5)
	check("it opens where the prices are written", _paper().side == "back", _paper().side)
	await mouse(centre_of(_paper().turn_button()))
	await wait(0.6)
	check("and can be turned to the lots", _paper().side == "open", _paper().side)
	await snap("catalogue_found")
	await mouse(centre_of(_paper().turn_button()))
	await wait(0.6)
	var first: String = Auction.lot_ids()[0]
	for one: Array in [[first, "900"], ["25", "300"]]:
		await mouse(centre_of(_paper().field(one[0])))
		await type(one[1])
		await tap(KEY_ENTER)
		await wait(0.3)
	for id: String in ["22", "23", "24"].filter(func(lot: String) -> bool: return lot != first):
		await mouse(centre_of(_paper().line_button(id)))
		await wait(0.4)
	await snap("back_written")
	check("the prices are written", int((auction()["limits"] as Dictionary).get(first, -1)) == 900 and int((auction()["limits"] as Dictionary).get("24", -1)) == 0, str(auction()["limits"]))
	await tap(KEY_ESCAPE)
	await wait(0.6)
	print("        card: ", _card())
	await now_at("auction_ready")


## Everything that can be said to somebody, until there is only goodbye left.
func _talk_with(who: String) -> void:
	var spot: Interactable = hall().get("_talk_spots")[who] as Interactable
	if not await reach(spot):
		return
	await wait(0.2)
	await click_world()
	if not await until(func() -> bool: return talk().is_open, 3.0):
		check("%s talks" % who, false, _sees())
		return
	await wait(0.6)
	await snap("talk_" + who)
	print("        %s: %s" % [who, await hear_out()])
	for turn: int in 6:
		var left: Array = (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return str(row.get_meta("id", "")) != "" and str(row.get_meta("id", "")) != "ready" and not (row as Button).disabled)
		if left.is_empty() or not talk().is_open:
			break
		var id: String = str((left[0] as Node).get_meta("id"))
		print("        you, %s: %s" % [id, (left[0] as Button).text])
		print("        %s: %s" % [who, await say(id)])
	await end_talk()


# ---------------------------------------------------------------------------
# She sells

func _part_bid() -> void:
	await _begin(_ready_to_begin())
	await _start_her()
	await _sell({"21": 900, "23": 250, "25": 450})
	await _after_the_hammer()


func _part_empty() -> void:
	await _begin(_ready_to_begin())
	await _start_her()
	await _sell({})
	await _out_to_the_yard()
	if not (auction()["offer"] as Dictionary).is_empty():
		await now_at("auction_yard")
		print("        card: ", _card())
		await reach(hall().get("_talk_spots")["jacket"] as Interactable)
		await click_world()
		await until(func() -> bool: return talk().is_open)
		print("        jacket: ", await hear_out())
		print("        jacket: ", await say("no"))
		if talk().is_open:
			await end_talk()
	await _drive_home("garage")
	print("        home: ", _spoken(), "\n        card: ", _card())


func _part_poor() -> void:
	var h: GameHost = _ready_to_begin()
	var sim: NetworkSim = h.get("_sim") as NetworkSim
	sim.firm.money = 300
	await _begin(h)
	await _start_her()
	await until(func() -> bool: return bidding().shown.get("next", 0) == 300 and hall().slip.is_up(), 20.0)
	await wait(1.0)
	await tap(KEY_SPACE)
	await wait(0.4)
	check("the hand stays down", not bidding().hand.is_up())
	print("        ", line_text())
	await snap("no_money")
	await tap(KEY_Q)
	await _sell({"25": 100})


func _ready_to_begin() -> GameHost:
	var h: GameHost = _case.call("at", "looking") as GameHost
	for spot: String in Auction.spots():
		h.submit(LookAtLotCommand.new(spot))
	for id: String in Auction.lot_ids():
		h.submit(SetLimitCommand.new(id, {"21": 900, "25": 300}.get(id, 0)))
	return h


func _start_her() -> void:
	await now_at("auction_ready")
	await _tag("talk to")
	await reach(hall().get("_talk_spots")["auctioneer"] as Interactable)
	await click_world()
	await until(func() -> bool: return talk().is_open)
	await say("ready")
	if talk().is_open:
		await end_talk()
	check("she begins", await until(func() -> bool: return bidding().is_on(), 12.0))
	await wait(1.4)
	await snap("begins")
	await _is_said("Eleven", 4.0)


## `most` is how high the player goes for each lot. The others are let go.
func _sell(most: Dictionary) -> void:
	var pictured: Dictionary = {}
	var last: String = ""
	var began: int = Time.get_ticks_msec()
	for tick: int in 6000:
		if not bidding().is_on():
			break
		var said_now: String = _spoken()
		if said_now != last:
			last = said_now
			print("        %6.1f  %s" % [float(Time.get_ticks_msec() - began) / 1000.0, said_now])
		var up: String = str(hall().slip.shown().get("lot", ""))
		var bid: Dictionary = hall().slip.shown().get("bid", {})
		if not bid.is_empty() and bidding().can_raise():
			if not pictured.has(up):
				pictured[up] = true
				await wait(0.8)
				await snap("lot_%s" % up)
				check("the card names it", _card().contains(up), _card())
			if int(bidding().shown["next"]) <= int(most.get(up, 0)):
				await wait(0.5)
				if bidding().can_raise():
					if tick % 2 == 0:
						await click_world()
					else:
						await tap(KEY_SPACE)
					await wait(0.25)
					if not pictured.has("hand" + up):
						pictured["hand" + up] = true
						await snap("hand_%s" % up)
			elif bidding().can_raise():
				await tap(KEY_Q)
				await wait(0.3)
				if not pictured.has("gone"):
					pictured["gone"] = true
					await snap("let_go_%s" % up)
		var sold: String = bidding()._sold_to()
		if sold != "" and not pictured.has("sold" + bidding()._lot):
			pictured["sold" + bidding()._lot] = true
			await wait(0.5)
			check("the card says that it is sold", _card().contains("Lot " + bidding()._lot + " is"), _card())
			await snap("sold_%s_%s" % [bidding()._lot, sold])
		await wait(0.1)
	check("it ends", not bidding().is_on())
	print("        it took %.0f seconds" % (float(Time.get_ticks_msec() - began) / 1000.0))
	print("        sold: ", auction()["sold"])
	await until(func() -> bool: return not bool(game.get("_day_busy")), 10.0)
	await wait(1.0)


func _after_the_hammer() -> void:
	await now_at("auction_pay")
	await wait(1.5)
	print("        said: ", _spoken(), "\n        card: ", _card())
	await _tag("pay here")
	await look(Vector3(-1.0, 0, 1.4), Vector3(2.2, 1.0, 1.8))
	await wait(0.4)
	await snap("afterwards")


# ---------------------------------------------------------------------------
# The table, the yard and home

func _part_yard() -> void:
	await _begin(_case.call("at", "paying") as GameHost)
	await _after_the_hammer()
	await _pay_and_carry()
	await _drive_home("office")
	await _the_evening()


func _pay_and_carry() -> void:
	await _talk_with("po")
	await _talk_with("harbour")
	for one: String in ["crowd_3", "crowd_6", "crowd_8"]:
		if await reach(hall().get("_talk_spots")[one] as Interactable):
			await click_world()
			await _is_said(str(SiteTalk.at("auction/crowd/%s/after" % one.right(1))).left(12), 4.0)
			await snap("says_" + one)
			await wait(5.0)
	await use_spot("table", "clerk", "table")
	check("he talks", await until(func() -> bool: return talk().is_open))
	print("        clerk: ", await hear_out())
	equal_text("the button says where it leads", (talk().get("_leave") as Button).text, AuctionPlay.say("to_bill"))
	await end_talk()
	var bill: BillSheet = hall().get("_bill") as BillSheet
	check("the bill comes", await until(func() -> bool: return bill.is_open))
	await wait(1.0)
	await snap("bill")
	print("        bill: ", bill.rows())
	await mouse(centre_of(bill.pay_button()))
	check("it is paid", await until(func() -> bool: return bool(auction()["paid"])))
	await wait(0.8)
	await _is_said("Thank you", 6.0)
	await now_at("auction_carry")
	print("        card: ", _card())
	await snap("paid")
	for id: String in (auction()["to_carry"] as Array).duplicate():
		if bool(hall().call("_is_outside", player.global_position)):
			await look(Vector3(3.76, 0, 4.4), Vector3(3.76, 1.3, 0.0))
			await walk([Vector3(3.76, 0, 2.6)] as Array[Vector3])
		await _carry(id)


func _carry(id: String) -> void:
	await use_spot("take", id, "pick_" + id)
	check("%s is in the arms" % id, hall().has_hands_full())
	print("        card: ", _card())
	await wait(0.8)
	await snap("arms_" + id)
	await _out_to_the_yard()
	await wait(0.6)
	await snap("out_" + id)
	await use_spot("boot", "auction", "boot_" + id)
	check("%s is in the car" % id, (auction()["carried"] as Array).has(id), str(auction()["carried"]))
	await look(Vector3(1.6, -0.17, 5.0), Vector3(2.0, 0.6, 7.0))
	await wait(0.4)
	await snap("loaded_" + id)


func equal_text(label: String, found: String, wanted: String) -> void:
	check(label, found == wanted, "\"%s\" and not \"%s\"" % [found, wanted])


## Through the door, on foot.
func _out_to_the_yard() -> void:
	if bool(hall().call("_is_outside", player.global_position)):
		return
	if not bool(hall().room.call("is_door_open")):
		await _use_kind("door", "yard", Vector3(3.7, 0, 2.5), "Open the door")
		await wait(1.4)
	await look(Vector3(3.76, 0, 2.6), Vector3(3.76, 1.3, 6.0))
	await wait(0.2)
	check("out through the door", await walk([Vector3(3.76, 0, 3.4), Vector3(3.76, 0, 4.6)] as Array[Vector3]), str(player.global_position))
	check("and it is the yard", bool(hall().call("_is_outside", player.global_position)))


func _part_offer() -> void:
	await _begin(_case.call("yard_without_switch") as GameHost)
	await now_at("auction_yard")
	print("        card: ", _card())
	check("the card says where he is", _card().contains("behind the table"), _card())
	await _out_to_the_yard()
	await wait(0.5)
	check("and out there it says no more of the door", not _card().contains("door"), _card())
	await look(Vector3(2.0, 0, 4.6), Vector3(-2.0, 0.6, 7.0))
	await wait(0.4)
	await snap("trailer")
	await reach(hall().get("_talk_spots")["jacket"] as Interactable)
	await click_world()
	await until(func() -> bool: return talk().is_open)
	print("        jacket: ", await hear_out())
	await snap("offer")
	print("        jacket: ", await say("yes"))
	if talk().is_open:
		await end_talk()
	check("it is ours", str(auction()["sold"]["21"]["to"]) == "you", str(auction()["sold"]["21"]))
	await now_at("auction_carry")
	print("        card: ", _card())
	for id: String in (auction()["to_carry"] as Array).duplicate():
		if bool(hall().call("_is_outside", player.global_position)):
			await look(Vector3(3.76, 0, 4.4), Vector3(3.76, 1.3, 0.0))
			await walk([Vector3(3.76, 0, 2.6)] as Array[Vector3])
		await _carry(id)
	await _talk_with("jacket")
	await _talk_with("jocke")
	await _drive_home("office")


func _drive_home(to: String) -> void:
	await now_at("auction_home")
	print("        card: ", _card())
	await use_spot("boot", "auction", "the_car")
	check("home, in the " + to, await until(func() -> bool: return places().at == to and not bool(game.get("_day_busy")), 40.0), places().at)
	await wait(2.0)
	await snap("home")


## Everything is bought, and stands in our office: with no desk there yet, and with the desk along the back wall.
func _part_home() -> void:
	for desk: String in ["", "sink"]:
		if game != null:
			await stop_game()
		var h: GameHost = _case.call("at", "selling") as GameHost
		_case.call("bids", h, Auction.lot_ids())
		for stage: String in ["yard", "over"]:
			_case.call("to_" + stage, h)
		h._sim.firm.office.desk = desk
		await _begin(h)
		shot_number = 1 if desk == "" else 11
		await _the_evening(desk)


func _the_evening(desk: String = "", is_busy: bool = false) -> void:
	if is_busy:
		check("the evening is about something else: " + step(), not step().begins_with("auction_"), step())
	else:
		await now_at("console_plug" if _console == 1 else "auction_after")  # there is something to do with the switch at once
	print("        Jocke: ", _spoken(), "\n        card: ", _card())
	await look(Vector3(0.9, 0, 0.2), Vector3(0.1, 0.8, -3.4))
	await wait(3.0)
	await snap("office_" + desk)
	for one: Array in [["dishes", Vector3(-0.9, 0, 0.9) if desk == "sink" else Vector3(0.5, 0, -1.9)], ["box", Vector3(-0.7, 0, 0.4) if desk == "sink" else Vector3(1.2, 0, -1.9)],
			["server", Vector3(-0.5, 0, -0.1) if desk == "sink" else Vector3(1.3, 0, -1.6)]]:
		if spot_of("gavle", one[0]) != null:
			await _use_kind("gavle", one[0], one[1])
			print("        ", one[0], ": ", (game.get("_hud") as Hud).get("_message").text if (game.get("_hud") as Hud).get("_message") is Label else "")
			await snap("%s_%s" % [one[0], desk])
	if spot_of("gavle", "coffee") == null:
		return
	await _use_kind("gavle", "coffee", Vector3(-0.55, 0, -2.0), "Make a cup")
	await wait(0.2)
	await snap("mug_" + desk)
	check("it is pouring", prompt().begins_with("It's still pouring"), prompt())
	await wait(5.4)
	await snap("pours_" + desk)
	check("and is done", await until(func() -> bool: return prompt().begins_with("Drink the coffee"), 12.0), prompt())
	await wait(1.6)
	await snap("coffee_" + desk)
	await _use_kind("gavle", "mug", Vector3(-0.55, 0, -2.0), "Drink the coffee")
	for one: Array in [[0.75, "up"], [0.85, "sip1"], [0.65, "between"], [1.20, "sip2"], [0.75, "down"]]:
		await wait(one[0])
		await snap("drinks_%s_%s" % [one[1], desk])
	check("nobody walks with a mug at the mouth", not (game.get("_player") as Player).can_walk)
	check("and it is empty when it is back", await until(func() -> bool: return prompt().begins_with("Make a cup"), 6.0), prompt())
	check("and the way is free", (game.get("_player") as Player).can_walk)
	await snap("empty_" + desk)


func _part_leave() -> void:
	await _begin(_case.call("at", "looking") as GameHost)
	await _use_kind("door", "yard", Vector3(3.7, 0, 2.5), "Go home")
	check("Jocke asks", await until(func() -> bool: return talk().is_open))
	print("        Jocke: ", await hear_out())
	await snap("asks")
	print("        Jocke: ", await say("no"))
	await end_talk()
	await wait(1.0)
	check("still there", places().at == "auction")
	await _use_kind("door", "yard", Vector3(3.7, 0, 2.5), "Go home")
	await until(func() -> bool: return talk().is_open)
	await say("yes")
	check("home", await until(func() -> bool: return places().at == "garage" and not bool(game.get("_day_busy")), 40.0), places().at)
	await wait(2.0)
	await snap("home")
	print("        card: ", _card(), "   step ", step(), "\n        Jocke: ", _spoken())


func _part_middle() -> void:
	await _begin(_case.call("at", "selling") as GameHost)
	check("she goes on", await until(func() -> bool: return bidding().is_on(), 12.0))
	await wait(1.5)
	var her: Vector3 = (hall().people["auctioneer"] as Node3D).global_position + Vector3(0, 1.3, 0)
	check("she can be seen from where the player stands", player.camera().is_position_in_frustum(her) and player.global_position.distance_to(her) < 7.0, str(player.global_position))
	await snap("goes_on")
	print("        said: ", _spoken(), "\n        card: ", _card())
	await tap(KEY_SPACE)
	await wait(0.5)
	await tap(KEY_TAB)
	check("Tab opens the catalogue", await until(func() -> bool: return _paper().is_open))
	var before: Dictionary = bidding().shown.duplicate()
	await wait(6.0)
	await snap("catalogue_meanwhile")
	check("and she waits", bidding().shown == before and str(auction()["lot"]) == Auction.lot_ids()[0], str(bidding().shown))
	await tap(KEY_ESCAPE)
	await wait(0.6)
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await snap("pause")
	await stop_game()
	await start_game()
	player = game.get_node("Player") as Player
	check("and goes on after that too", await until(func() -> bool: return places().at == "auction" and bidding().is_on(), 20.0))
	await wait(1.5)
	print("        said: ", _spoken(), "\n        card: ", _card())
	await _sell({Auction.lot_ids()[0]: 1500})
	await _after_the_hammer()


# ---------------------------------------------------------------------------
# From saves

## The game that is being played, from the evening Jocke comes until the evening after, without anything being set by hand.
func _part_save() -> void:
	_case = (load(DAYS) as GDScript).new()
	var from: String = str(_case.get("REAL"))
	if not FileAccess.file_exists(from):
		print("        no such save here")
		return
	var h: GameHost = _case.call("from", from, true) as GameHost
	Console.forced = _console
	_case.call("until_told", h, 10)
	await _part_told_from(h)
	print("        and then: ", _card(), "   step ", step())
	await _home_until(int(auction()["day"]))
	print("        that morning: ", GameDate.of(int(firm()["day"]))["text"], "   ", _card(), "   step ", step(), "   ", int(firm()["money"]), " kr")
	await snap("that_morning")
	await now_at("auction_go")
	await _click_on_the_way("garage")
	await _look_round()
	await _start_her()
	await _sell({"21": 1500, "22": 1500, "23": 400, "24": 1200, "25": 400})
	await _after_the_hammer()
	await _pay_and_carry()
	await _drive_home("office")
	await _the_evening(str(firm()["office"]["desk"]), true)
	await wait(1.0)
	print("        the evening: ", _card(), "   step ", step(), "   ", int(firm()["money"]), " kr")


func _part_may() -> void:
	_case = (load(DAYS) as GDScript).new()
	_case.call("auction_opened", _console == 1)
	Auction.forced = 0
	var h: GameHost = _case.call("host") as GameHost
	h.load_save(SaveFile.migrate(_case.call("old_save") as Dictionary))
	_case.call("go", h, "garage")
	while h._sim.firm.day < 480:
		h.submit(EndDayCommand.new())
	Auction.forced = 1
	h = _case.call("reloaded", h) as GameHost
	_case.call("until_told", h, 30)
	print("        ", h.get_state()["firm"]["auction"]["date"])
	_case.call("to_going", h)
	_case.call("to_looking", h)
	await _begin(h)
	await look(Vector3(3.3, 0, 2.6), Vector3(-1.5, 1.2, -1.5))
	await wait(0.5)
	await snap("may_hall")
	print("        Jocke: ", _spoken(), "\n        card: ", _card())
	hall().room.call("set_door", true)
	await look(Vector3(3.76, 0, 1.6), Vector3(3.76, 1.2, 6.0))
	await wait(1.5)
	await snap("may_door")


## Home by the calendar on the garage's wall, evening after evening, until this day.
func _home_until(day: int) -> void:
	for _evening: int in 8:
		var today: int = int(firm()["day"])
		if today >= day:
			return
		await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
		await wait(0.5)
		var home: Button = button_starting(sheet("_calendar_sheet"), "Go home")
		check("the calendar has a way home from %s" % GameDate.of(today)["text"], home != null)
		if home == null:
			return
		await mouse(centre_of(home))
		check("another day", await until(func() -> bool: return int(firm()["day"]) > today and not bool(game.get("_day_busy")), 40.0), str(firm()["day"]))
		await wait(2.0)
		print("        %s: %s   step %s   at %s" % [GameDate.of(int(firm()["day"]))["text"], _card(), step(), places().at])
	check("the day comes", int(firm()["day"]) >= day)
