class_name AuctionPlay
extends PlacePlay
## The Saturday in Gävle, in what was somebody else's firm. The player looks at the back of things with the catalogue in one hand, says when they are
## ready, stands among the others while it is sold (Bidding), pays at the table, and carries what was bought out to the car.
##
## Everything that is shown follows from firm.auction in the state, so that a game that is loaded looks the same. Where people stand is changed only while
## it is dark, and it is dark twice: when she begins, and when the last lot is gone.

## Its room. A test may put another one here before the game starts.
static var scene: String = "res://game/places/auction.tscn"

const JOCKE := "jocke"
const MAJVOR := "auctioneer"
const CLERK := "clerk"
## Who is who among AuctionPeople.Person, and where they stand in the hall.
const WHO: Dictionary = {MAJVOR: [0, "StandAuctioneer"], CLERK: [1, "StandClerk"], "jacket": [2, "StandJacket"], "harbour": [3, "StandHarbour"], "po": [4, "StandPO"]}
const FIRST_OF_CROWD := 5
const OF_THE_CROWD := "crowd_"
const CROWD := 8
## Of the crowd, those who are still there when it is over. They have something to wait for.
const STAY: Array[int] = [3, 6, 8]
const HOLD := Vector3(0.0, -0.40, -0.62)         ## what is carried, seen from the eyes
const HEAVY := "24"
## The coffee machine is as high as from the stomach to the chin: it is held lower, and by its sides. How far under the eyes its foot is, and the hands on it.
const HIGH_ONE := Auction.COFFEE
const HOLD_FLAT := Vector3(0.0, -0.27, -0.60)    ## the switch is no thicker than a book, and would be under the edge of the picture
const HOLD_HIGH := Vector3(0.0, -0.80, -0.64)
const GRIP_HIGH := 0.43
## How the two antennas and their cables are taken in one go: flat on each other. Their places in the lot's own node.
const STACKED: Dictionary = {
	"Dish": [Vector3(0.0, 0.03, 0.0), Vector3(-PI / 2.0, 0.0, 0.0)],
	"DishDent": [Vector3(0.01, 0.10, 0.02), Vector3(-PI / 2.0, 0.14, 0.0)],
	"Cables": [Vector3(-0.02, 0.15, 0.03), Vector3.ZERO],
}
## Where the things of the man in the blue jacket lie on his trailer, in its own metres.
const ON_THE_TRAILER: Dictionary = {"21": [Vector3(-0.28, 0.0, -0.40), 12.0], "22": [Vector3(0.10, 0.0, -0.75), 185.0], "23": [Vector3(0.38, 0.0, -0.95), 200.0],
		"24": [Vector3(-0.25, 0.0, -1.15), 176.0], "25": [Vector3(0.36, 0.0, -0.45), 168.0]}
## How the player looks when she begins: at her and the chairs, not at the ceiling.
const LOOKS_DOWN := -0.13
## Ann-Christine at the grey desk when it is over: what lay on it is hers, or she has come to look at it once more. Out of the way of whoever pays.
const AT_HER_ANTENNAS := Transform3D(Basis(Vector3(0.36, 0, -0.933), Vector3(0, 1, 0), Vector3(0.933, 0, 0.36)), Vector3(3.22, 0, 0.42))
const FOUND_FOR := 7.0            ## seconds that what was found stays in the hand

var bidding: Bidding
var slip: CatalogueSlip
var _bill: BillSheet
var _crowd: Array[Node3D] = []
var _held: Node3D                ## a lot in the arms
var _held_lot: String = ""
var _held_home: Transform3D
var _held_parts: Dictionary[Node3D, Transform3D] = {}
var _outside: bool = false
var _answers: String = ""        ## of the crowd, whoever was just spoken to
var _air: float = 0.0            # how much of the yard is heard, 0 to 1
var _moving: bool = false        ## people change places in the dark
var _wants_home: bool = false
var _drives: bool = false
var _is_new: bool = true         ## the room is shown for the first time


func _on_build() -> void:
	_bill = BillSheet.new()
	_bill.pay_requested.connect(_on_pay)
	_game._places.add_sheet(_bill)
	_game._places.talks.ended.connect(_on_talk_ended)
	slip = CatalogueSlip.new(_hud)
	_game._ui.add_child(slip)
	_game._ui.move_child(slip, _hud.get_index() + 1)
	slip.wrote.connect(func(_seconds: float) -> void: _sounds.play("pencil_write", -12.0))
	slip.struck.connect(func() -> void: _sounds.play("pencil_line", -8.0))
	bidding = Bidding.new(_game)
	bidding.setup(self)


func its() -> Dictionary:
	return _firm().get("auction", {}) as Dictionary


func stage() -> String:
	return str(its().get("state", Auction.NONE))


static func say(key: String, values: Dictionary = {}) -> String:
	var found: Variant = Auction.words()["play"]
	for part: String in key.split("."):
		found = (found as Dictionary)[part]
	return str(found).format(values)


func lot(id: String) -> Dictionary:
	for one: Dictionary in its()["lots"] as Array:
		if str(one["id"]) == id:
			return one
	return {}


func _lot_node(id: String) -> Node3D:
	return _held if _held_lot == id else room.get_node("Lots/Lot" + id) as Node3D


# ---------------------------------------------------------------------------
# Coming and going

func _on_enter() -> void:
	_player.ground = Callable(room, "floor_at")
	_outside = false
	_air = 0.0
	_wants_home = false
	_drives = false
	_moving = false
	_is_new = true
	for who: String in WHO:
		var somebody: Node3D = AuctionPeople.new(int(WHO[who][0]) as AuctionPeople.Person)
		somebody.name = who.capitalize()
		room.add_child(somebody)
		add_person(who, somebody, str(SiteTalk.at("auction/%s/name" % who)))
	(people[MAJVOR] as AuctionPeople).struck.connect(bidding.knock)
	var body: Node3D = JockeStandingView.new()
	body.add_child((load("res://assets/models/jocke_indoors.glb") as PackedScene).instantiate())
	(body as JockeStandingView).indoors = true
	body.name = "Jocke"
	room.add_child(body)
	add_person(JOCKE, body, str(SiteTalk.at("auction/jocke/name")))
	for number: int in range(1, CROWD + 1):
		var one: Node3D = AuctionPeople.new((FIRST_OF_CROWD + number - 1) as AuctionPeople.Person)
		one.name = "Crowd%d" % number
		room.add_child(one)
		_crowd.append(one)
		add_person(OF_THE_CROWD + str(number), one, str(SiteTalk.at("auction/crowd/%d/name" % number)))
	for somebody: Node3D in people.values():
		room.call("let_in", somebody)
	_make_pick_ups()
	_place_people()
	_show_things()
	bidding.enter()
	if stage() == Auction.SELLING:
		_among_the_others()  # a game that was left while she sold goes on from there, and not from behind them all


func _on_leave() -> void:
	bidding.leave()
	if _held != null:
		_player.carrying = false
		_player.heavy = false
	_held = null
	_held_lot = ""
	_held_parts.clear()
	_crowd.clear()
	_answers = ""
	slip.put_away()
	_player.ground = Callable()


func _on_change(_before: Dictionary) -> void:
	if _held_lot != "" and not (its()["to_carry"] as Array).has(_held_lot):
		_forget_held()
	_show_things()


## One place for each lot where it is taken up, over all of it.
func _make_pick_ups() -> void:
	for id: String in Auction.lot_ids():
		var spot := Interactable.new()
		spot.name = "PickUp"
		spot.kind = "take"
		spot.target = id
		spot.radius = 0.24
		spot.reach = 2.2
		spot.enabled = false
		_lot_node(id).add_child(spot)
		spot.position = Vector3(0, 0.12, 0)


## Before she begins they walk about, while she sells they stand round her, and afterwards most of them have gone.
func _place_people() -> void:
	var now: String = stage()
	var over: bool = now in [Auction.PAYING, Auction.YARD]
	room.call("set_selling", now == Auction.SELLING, true)
	for who: String in WHO:
		_stand(people[who], str(WHO[who][1]))
	_stand(people[JOCKE], "StandJocke")
	if over:
		_stand(people["jacket"], "YardJacket")
		_stand(people[JOCKE], "YardJocke")
		people["harbour"].transform = AT_HER_ANTENNAS
	if "with_truck" in people["jacket"]:
		people["jacket"].set("with_truck", not over)
	for i: int in _crowd.size():
		_crowd[i].visible = not over or STAY.has(i + 1)
		_stand(_crowd[i], "Crowd%d" % (i + 1))
	if room.has_method("set_people"):
		room.call("set_people", not over)
	if over:
		for who: String in people:
			if people[who].visible:
				make_solid(who, 0.24)
	mix.set_crowd(3 if over else CROWD)
	_who_answers()


func _stand(somebody: Node3D, where: String) -> void:
	var there: Transform3D = room.call("place_of", where) as Transform3D
	somebody.transform = there


## Only whoever has something to say can be spoken to. Of the crowd that is everybody who is still here.
func _who_answers() -> void:
	var here: Array[String] = SiteTalk.present(_state)
	for who: String in _talk_spots:
		_talk_spots[who].enabled = (here.has(who) or who.begins_with(OF_THE_CROWD) and people[who].visible) and not bidding.is_on() and not _moving


## What is sold, what has been carried out, what lies on the trailer, and what can be clicked now.
func _show_things() -> void:
	var now: Dictionary = its()
	var at: String = str(now["state"])
	var looks: bool = at == Auction.LOOKING and not _moving
	for thing: Node in room.get_node("Lots").get_children():
		var number: String = str(thing.name).trim_prefix("Lot")
		if not _is_for_sale(number):
			room.call("set_sold", number, "somebody")
	for id: String in Auction.lot_ids():
		var sold: Dictionary = lot(id)["sold"]
		if not bidding.is_on():
			room.call("set_sold", id, str(sold.get("to", "")))
		var is_out: bool = (now["carried"] as Array).has(id)
		if _held_lot != id:
			room.call("show_lot", id, not is_out)
			if at == Auction.YARD and not is_out and not _moving and (str(sold.get("to", "")) == Auction.JACKET or sold.has("from")):
				_put_on_the_trailer(id)
		if room.has_method("set_loaded"):
			room.call("set_loaded", id, is_out)
		(_lot_node(id).get_node("PickUp") as Interactable).enabled = at == Auction.YARD and _held == null and (now["to_carry"] as Array).has(id) and not _moving
	for spot: Interactable in _spots("look"):
		spot.enabled = at != Auction.SELLING and not _moving if spot.target.begins_with("wall/") else looks and _is_for_sale(spot.target.get_slice("/", 0))
	for spot: Interactable in _spots("table"):
		spot.enabled = at == Auction.PAYING and not _moving
	for spot: Interactable in _spots("door"):
		spot.enabled = at != Auction.SELLING and not _moving
	for spot: Interactable in _spots("boot"):
		spot.enabled = at == Auction.YARD
	if _is_new and (now["seen"] as Array).has("24/bay"):
		room.call("open_bay", true)  # it stays out
	_is_new = false
	_who_answers()


## What went at nine still stands there with the red word on it, as the furniture does. There is nothing to look at on it.
func _is_for_sale(id: String) -> bool:
	return Auction.lot_ids().has(id)


func _put_on_the_trailer(id: String) -> void:
	var trailer := room.get_node_or_null("Yard/Trailer") as Node3D
	var node: Node3D = room.get_node("Lots/Lot" + id) as Node3D
	if trailer == null or node.has_meta("on_trailer"):
		return
	node.set_meta("on_trailer", true)
	var bed: Node3D = trailer.find_child("Bed", true, false) as Node3D
	var marker: Node3D = bed.find_child("Bed", true, false) as Node3D if bed != null else null
	var high: float = trailer.to_local(marker.global_position).y if marker != null else 0.45
	var where: Array = ON_THE_TRAILER[id]
	node.global_transform = trailer.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(float(where[1]))), (where[0] as Vector3) + Vector3(0, high, 0))
	if id == Auction.DISHES:
		_stack(node)
	var solid := room.get_node_or_null("Solid/Lot" + id) as CollisionShape3D
	if solid != null:
		solid.set_deferred("disabled", true)


# ---------------------------------------------------------------------------
# While the player is there

func _on_process(delta: float) -> void:
	slip.covered = _game._open_sheet != null or _game._day_busy
	bidding.process(delta)
	if _answers != "" and _speaking != _answers:
		_look_up("")
	if _held != null:
		var wanted: Transform3D = _player.camera().global_transform * Transform3D(Basis(Vector3.UP, float(_held.get_meta(InArms.TURNED, 0.0))), _hold_of(_held_lot))
		_held.global_transform = _held.global_transform.interpolate_with(wanted, clampf(delta * 14.0, 0.0, 1.0))
	var out: bool = _is_outside(_player.global_position)
	if out != _outside:
		_outside = out
		if _held != null and InArms.of(_held) != null:
			InArms.of(_held).set_sky(Vector3(0.62, 0.66, 0.70), 1.0 if out else 0.0)
		_game._steps._refresh_guide()
	if out or _air > 0.0:
		_air = move_toward(_air, 1.0 if out else 0.0, delta * 1.8)
		mix.set_open(_air, _player.camera().global_position)
	if _game._day_busy or _game._open_sheet != null or _game._places.talks.is_on() or _moving or _drives:
		return
	if _wants_home:
		_wants_home = false
		_drive_home()
	elif stage() == Auction.SELLING and not bidding.is_on():
		_begin_selling()


func _is_outside(feet: Vector3) -> bool:
	return room.has_method("is_outside") and bool(room.call("is_outside", feet))


## She has been told to begin. It is dark for as long as it takes everybody to come up to the pallet. In a game that is loaded they stand there already.
func _begin_selling() -> void:
	if not bool(room.call("is_selling")):
		_moving = true
		_show_things()
		await _game._evenings._behind_a_card("", 0.5, ["carpet_crowd"], func() -> void:
			_place_people()
			_among_the_others())
		_moving = false
		if not is_here():
			return
		bidding.begin(true)
	else:
		bidding.begin(false)
	_show_things()
	_game._steps._refresh_guide()


## The player stands behind the others, with her over their shoulders.
func _among_the_others() -> void:
	var mark := room.get_node_or_null("Places/Bidder") as Node3D
	if mark == null:
		return
	_player.place_at(mark.global_transform)
	_player.led(mark.global_position, 0.0, LOOKS_DOWN)


## The last hammer has fallen, and she has said where to pay.
func after_selling() -> void:
	_moving = true
	_show_things()
	await _game._evenings._behind_a_card("", 0.7, ["carpet_crowd", "steel_door_shut"], func() -> void: _place_people())
	_moving = false
	if not is_here():
		return
	_show_things()
	_game._talk._friend_check()
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# What is said

## Something that has to come now, such as a price, and not after what somebody else is saying.
func call_out(who: String, text: String, seconds: float) -> void:
	if _speaking != "" and people.has(_speaking) and people[_speaking].has_method("say_ended"):
		people[_speaking].call("say_ended")
	_aloud.clear()
	_speaking = who
	_hud.speak(_names.get(who, ""), text, seconds)
	_aloud_until = _now() + seconds
	_game._line_ready_at = maxf(_game._line_ready_at, _aloud_until)
	_game._line_ends_at = maxf(_game._line_ends_at, _aloud_until)
	if people.has(who) and people[who].has_method("say_started"):
		people[who].call("say_started")


func talk_to(who: String) -> void:
	if who == CLERK and stage() == Auction.PAYING:
		_go_to_the_table()
	elif who.begins_with(OF_THE_CROWD):
		_one_of_the_crowd(who)
	elif SiteTalk.topic(_state, who) == "" and SiteTalk.says(_state, who).is_empty():
		_hud.say(say("quiet." + who), 4.0)
	else:
		super(who)


## They have one thing to say, and say it where they stand.
func _one_of_the_crowd(who: String) -> void:
	if _speaking == who:
		return
	_look_up(who)
	var text: String = str(SiteTalk.at("auction/crowd/%s/%s" % [who.trim_prefix(OF_THE_CROWD), "before" if stage() == Auction.LOOKING else "after"]))
	call_out(who, text, Hud.reading_time(text))


## Whoever answers looks at the player for as long as that takes. "" for nobody.
func _look_up(who: String) -> void:
	if _answers != "" and people.has(_answers):
		people[_answers].call("look_at_player", false)
	_answers = who
	if who != "":
		people[who].call("look_at_player", true)


## The clerk reads the sum out once. After that the roll lies on the table.
func _go_to_the_table() -> void:
	if SiteTalk.has_heard(_state, "auction/clerk/pay"):
		_show_bill()
	else:
		super.talk_to(CLERK)


func _on_talk_ended(who: String) -> void:
	if is_here() and who == CLERK and stage() == Auction.PAYING and SiteTalk.has_heard(_state, "auction/clerk/pay"):
		_show_bill.call_deferred()


func _show_bill() -> void:
	if not is_here() or stage() != Auction.PAYING or _bill.is_open:
		return
	_sounds.play("adding_machine", -8.0)
	_bill.show_bill(its()["bill"] as Dictionary)
	_game._desk._show_sheet(_bill)


func _on_pay() -> void:
	var reply: Dictionary = _host.submit(PayAuctionCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_bill.close_sheet()
	_sounds.play("cash_box", -6.0)
	for text: String in SiteTalk.at("auction/clerk/paid") as Array:
		say_aloud(CLERK, text)


## The bill has just been read line by line. What is left is what counts then.
func tells_money(rows: Array) -> bool:
	if rows.size() < 2:
		return false
	var paid: int = 0
	for row: Dictionary in rows:
		paid -= int(row["amount"])
	_hud.say(say("paid", {"kr": PaperTheme.kr(paid), "left": PaperTheme.kr(int(_firm()["money"]))}), 5.0)
	return true


## Jocke asks once whether they are really going, since there is no other day for it.
func _ask_about_leaving() -> void:
	_game._places.talks.begin_lines(JOCKE, people[JOCKE], _names[JOCKE], JOCKE, [say("leave.asks")], func() -> Array[Dictionary]:
		return [{"id": "yes", "text": say("leave.yes"), "then": func() -> void: _wants_home = true},
				{"id": "no", "text": say("leave.no"), "ends": [say("leave.stays")]}] as Array[Dictionary])


func _drive_home() -> void:
	_drives = true
	await _game._places.outing.go(Auction.home_of(_state))
	_drives = false


# ---------------------------------------------------------------------------
# What can be clicked

func _prompt(target: Interactable, free_hands: String) -> Array:
	if _held != null:
		var called: Dictionary = {"name": Auction.lot_name(_held_lot)}
		if target.kind == "boot":
			return [say("put_in", called), true, ""]
		return [_door_words(), true, ""] if target.kind == "door" else [say("hands", called), false, ""]
	match target.kind:
		"look":
			return [say("looks." + target.target), free_hands == "", free_hands]
		"take":
			return [say("pick_up", {"name": Auction.lot_name(target.target)}), free_hands == "", free_hands]
		"table":
			return [say("pay"), true, ""]
		"door":
			return [say("door_pay"), false, ""] if stage() == Auction.PAYING else [_door_words(), true, ""]
		"boot":
			var left: Array = its()["to_carry"]
			if not left.is_empty():
				return [say("boot"), false, say("boot_first", {"name": Auction.lot_name(str(left[0]))})]
			return [say("car"), true, ""]
	return []


func _door_words() -> String:
	return say("go_home") if stage() == Auction.LOOKING else say("door_shut" if bool(room.call("is_door_open")) else "door_open")


func _use(target: Interactable) -> bool:
	match target.kind:
		"look":
			if _held == null:
				_look(target.target)
		"take":
			_take(target.target)
		"table":
			_go_to_the_table()
		"door":
			if stage() == Auction.LOOKING:
				_ask_about_leaving()
			elif stage() == Auction.YARD:
				room.call("set_door", not bool(room.call("is_door_open")))
			else:
				_hud.nudge_prompt()
		"boot":
			if _held != null:
				_put_in_the_boot()
			elif (its()["to_carry"] as Array).is_empty():
				_drive_home()
			else:
				_hud.nudge_prompt()
		_:
			if _held != null:
				_hud.nudge_prompt()
				return true
			return false
	return true


## What is found is written on the catalogue. What hangs on the walls is only seen.
func _look(spot: String) -> void:
	var reply: Dictionary = _host.submit(LookAtLotCommand.new(spot))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 4.0)
		return
	var text: String = str(reply["text"])
	if spot.begins_with("wall/"):
		if spot == "wall/letters":
			_sounds.play("paper", -9.0)
		_hud.say(text, Hud.reading_time(text))
		return
	match spot:
		"24/bay":
			_sounds.play_at("server_bay", _lot_node("24").global_position, -4.0)
			room.call("open_bay")
		"23/box":
			_sounds.play_at("charger_box", _lot_node("23").global_position, -4.0)
		"22/cables":
			_sounds.play_at("cable_take", _lot_node("22").global_position, -6.0)
	slip.show_found(lot(spot.get_slice("/", 0)), text, bool(reply["first"]), FOUND_FOR)


func key(code: Key) -> bool:
	if bidding.key(code):
		return true
	return super(code)


## A click that is no click on a thing: while she sells, every one is a hand in the air.
func click() -> bool:
	return bidding.click()


## Everybody walks up to the pallet, or away from it, and it is dark for as long as that takes.
func is_moving() -> bool:
	return _moving


## There is no drawing of this place. What the player has in the hand is the catalogue.
func show_drawing() -> void:
	_game._places.auction.open()


func has_drawing() -> bool:
	return false


## The keys that do something only here, for the list in the menu.
func own_keys() -> Array:
	return Auction.words()["play"]["keys"] as Array


func step_sound() -> String:
	if not _outside:
		return "carpet_step"
	return "yard_step_snow" if SeasonLight.road_for(int(_firm()["day"])) == "snow" else "yard_step"


# ---------------------------------------------------------------------------
# Out to the car

static func _hold_of(id: String) -> Vector3:
	return {HIGH_ONE: HOLD_HIGH, Auction.SWITCH_LOT: HOLD_FLAT}.get(id, HOLD)


func _take(id: String) -> void:
	var node: Node3D = _lot_node(id)
	_held = node
	_held_lot = id
	_held_home = node.global_transform
	_held_parts.clear()
	for part: Node in node.get_children():
		if part is Node3D:
			_held_parts[part as Node3D] = (part as Node3D).transform
	if id == Auction.DISHES:
		_stack(node)
	if node.has_node("Sticker") and id == Auction.DISHES:
		(node.get_node("Sticker") as Node3D).visible = false
	if id == HIGH_ONE:
		node.set_meta(InArms.GRIP, GRIP_HIGH)
		_machine_is_off(node)
	InArms.take(node)
	if InArms.of(node) != null:
		InArms.of(node).set_sky(Vector3(0.62, 0.66, 0.70), 1.0 if _outside else 0.0)
	_player.carrying = true
	_player.heavy = id == HEAVY
	_sounds.play_at("desk_thing", node.global_position, -6.0)
	_show_things()
	_game._steps._refresh_guide()


## Its plug has been pulled out: the little lamp on it is dark from then on.
static func _machine_is_off(node: Node3D) -> void:
	var glow := node.find_child("Lamp", true, false) as Node3D
	if glow != null:
		glow.visible = false


static func _stack(node: Node3D) -> void:
	for part: String in STACKED:
		var piece := node.get_node_or_null(part) as Node3D
		if piece != null:
			piece.transform = Transform3D(Basis.from_euler(STACKED[part][1] as Vector3), STACKED[part][0] as Vector3)


func _put_in_the_boot() -> void:
	var reply: Dictionary = _host.submit(CarryLotCommand.new(_held_lot))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play_at("boot_thing", (room.get_node("Yard/Car/UseBoot") as Node3D).global_position, -2.0)
	_game._steps._refresh_guide()


## It is out of the hands and not where it was either: the car has its own.
func _forget_held() -> void:
	InArms.let_go(_held)
	_held.global_transform = _held_home
	_held = null
	_held_lot = ""
	_player.carrying = false
	_player.heavy = false


func has_hands_full() -> bool:
	return _held != null


func _put_back() -> bool:
	if _held == null:
		return false
	var node: Node3D = _held
	_forget_held()
	for part: Node3D in _held_parts:
		if is_instance_valid(part):
			part.transform = _held_parts[part]
	if node.has_node("Sticker"):
		(node.get_node("Sticker") as Node3D).visible = true
	_sounds.play_at("desk_thing", _held_home.origin, -5.0)
	_show_things()
	_game._steps._refresh_guide()
	return true


# ---------------------------------------------------------------------------
# The card and the tags

func card_line() -> String:
	return say("carrying", {"name": Auction.lot_name(_held_lot)}) if _held != null else ""


## Whoever stands in the yard is not told to go out to it.
func step_where(step: String) -> String:
	if not _outside or not (Auction.words()["play"]["outside"] as Dictionary).has(step):
		return ""
	return say("outside.auction_home_empty" if step == "auction_home" and (its()["carried"] as Array).is_empty() else "outside." + step)


## The clerk has the bill ready: whoever is done with him sees it.
func leave_word(who: String) -> String:
	return say("to_bill") if who == CLERK and stage() == Auction.PAYING else ""


func in_the_middle_of() -> Dictionary:
	return bidding.card()


func marks_for(target: Dictionary) -> Array[Dictionary]:
	if bidding.is_on() or _moving:
		return []
	if _held != null:
		return [_mark_at("Yard/Car/UseBoot", "boot", "boot", ["auction"], 0.35) if _outside else _door_mark("yard")]
	var kind: String = str(target["kind"])
	var thing: String = str(target.get("thing", ""))
	if thing.begins_with("lot_"):
		return _lot_marks(thing.trim_prefix("lot_"))
	if thing == "auction_table":
		return [_mark_at("Table/UseTable", "table", "table", ["clerk"], 0.30)]
	if kind == "map":
		return [_mark_at("Yard/Car/UseBoot", "car", "boot", ["auction"], 0.35) if _outside else _door_mark("yard")]
	if kind == "person" and str(target["who"]) == "jacket" and not _outside:
		return [_door_mark("yard")]
	return super(target)


func _lot_marks(id: String) -> Array[Dictionary]:
	var node: Node3D = _lot_node(id)
	if stage() == Auction.YARD:
		if _is_outside(node.global_position) != _outside:
			return [_door_mark("yard" if not _outside else "hall")]
		return [{"text": say("marks.carry"), "at": node.global_position + Vector3(0, 0.34, 0), "around": _game._steps._around(node), "kind": "take", "targets": [id]}]
	var unseen: Array = _spots("look").filter(func(spot: Interactable) -> bool: return spot.target.begins_with(id + "/")).map(func(spot: Interactable) -> String: return spot.target)
	return [{"text": say("marks.look", {"lot": id}), "at": node.global_position + Vector3(0, 0.40, 0), "around": _game._steps._around(node), "kind": "look", "targets": unseen}]


func _door_mark(word: String) -> Dictionary:
	return _mark_at("YardDoor/UseDoor", word, "door", ["yard"], 0.45)


func _mark_at(path: String, word: String, kind: String, targets: Array, up: float) -> Dictionary:
	return {"text": say("marks." + word), "at": (room.get_node(path) as Node3D).global_position + Vector3(0, up, 0), "kind": kind, "targets": targets}


# ---------------------------------------------------------------------------
# There is no network here

func _facts() -> Dictionary:
	return {"devices": [], "line": {"box": ""}}
