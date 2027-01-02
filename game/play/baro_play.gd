class_name BaroPlay
extends PlacePlay
## The packing room at Barometerboden on the day it is moved: Sixten Lagerlund packs, the clocks go with the work, the printer rings when somebody has bought something,
## and the computer under the table is copied, shut, switched off and carried out to the yard. What is said comes from ShopPhone, which knows it wherever the player is.
##
## The host decides what a piece of work costs and what happens meanwhile. The words are in data/shop_day_play.json and data/shop_day_words.json.

const SCENE := "res://game/places/barometerboden.tscn"
const FACE := "sixten"
const CALL := "call"                         ## the telephone on his cupboard, with somebody of ours at the other end
const DOWN := "put_down"
const TOWER := "res://assets/models/baro_tower.glb"
const IN_ARMS := Vector3(0.0, -0.62, -0.60)
const PUT_DOWN := Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(1.36, 0, 4.55))
const CAR := Vector3(0.62, 1.10, 5.80)
const PHONE := Transform3D(Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)), Vector3(-1.50, 0.86, 2.10))
const INSIDE := 2.3                          ## the door is here
const SHUTS_AFTER := 1.4                     ## seconds after somebody has gone in, and then the door falls to behind them
const SHORTEST := 4.5
const RUNS: Array = [1.5, 5.0]               ## seconds that the clocks take for a piece of work, at least and at most
const QUARTER := 1.3
const IDLES := 14                            ## so many minutes the clocks go on by themselves while nothing is done
## What is looked at, by the names of the room. What is not here is only a part of the wall.
const LOOKS: Dictionary[String, String] = {"b_calendar": "calendar", "b_shelf_list": "shelf_list", "b_printer_bell": "printer", "b_parcels": "parcels", "b_packing": "parcels", "b_barograph": "barometers",
		"b_hygrometer": "barometers", "b_barometer": "barometers", "b_tall": "tall_clock", "b_under_table": "under_table", "b_clean_square": "under_table"}
const CABLE := Color("8a8f93")

var pad: HomePad
var _w: Dictionary = {}
var _sixten: SixtenView
var _walls: ClockWallMix
var _pages: Array[Dictionary] = []
var _carried: Node3D
var _on_the_way: float = 0.0                 ## how far the tower has come up into the arms
var _yard_tower: Node3D
var _laptop: Node3D
var _disk: Node3D
var _telephone: Node3D
var _goal: float = -1.0                      ## seconds of the day that the clocks are on their way to, or -1
var _sheets: Array[String] = []              ## orders that are still to come out of the printer
var _last_sheet: String = ""
var _printing: float = 0.0
var _open_since: float = INF
var _ends: String = ""                       ## the last minutes of the day: "clocks", then "goodbye"
var _busy: bool = false                      ## the tall clock is carried, or the car starts


func _on_build() -> void:
	_w = ShopPhone.texts()


func its() -> Dictionary:
	return GuideShop.of(_state)


func baro() -> BarometerbodenRoom:
	return room as BarometerbodenRoom


func shop() -> ShopPhone:
	return _game._places.shop


func _facts() -> Dictionary:
	return OutWork.read_file(ShopDay.SITES_PATH)[place] as Dictionary


# ---------------------------------------------------------------------------
# Coming and going

func _on_enter() -> void:
	_ends = ""
	_busy = false
	_goal = -1.0
	_sheets.clear()
	_last_sheet = ""
	_open_since = INF
	_sixten = SixtenView.new()
	_sixten.name = "Sixten"
	room.add_child(_sixten)
	_sixten.global_transform = (room.get_node("Places/StandSixten") as Node3D).global_transform
	_sixten.watch(baro())
	add_person(FACE, _sixten, ShopPhone.called(FACE))
	make_solid(FACE, 0.22)
	_walls = ClockWallMix.new()
	_walls.name = "ClockWallMix"
	room.add_child(_walls)
	_walls.setup(baro(), _sounds)
	_walls.follow(_sixten)
	(room.get_node("Computer/PcToRouter") as Node3D).visible = false      # the game's own cable lies there
	_yard_tower = _model(TOWER, PUT_DOWN)
	_laptop = _model("res://assets/models/laptop.glb", (room.get_node("Places/PutLaptop") as Node3D).global_transform)
	_disk = _model("res://assets/models/usb_disk.glb", (room.get_node("Places/PutDrive") as Node3D).global_transform)
	_telephone = _model("res://assets/models/auction_phone.glb", PHONE)
	_add_spot(CALL, "shop", PHONE.origin + Vector3(0, 0.06, 0), 0.14, 2.0)
	_add_spot("laptop", ShopDay.LAPTOP, _laptop.global_position + Vector3(0, 0.12, 0), 0.18, 1.9)
	_add_spot("leave", "car", CAR, 0.45, 2.6)
	_add_spot(DOWN, "tower", PUT_DOWN.origin + Vector3(0, 0.25, 0), 0.34, 2.4)
	# The router sits just above the floor with a stool before it, and nobody gets close enough to it standing up.
	for spot: Interactable in _spots("port"):
		if spot.target.get_slice("/", 0) == ShopDay.BOX:
			spot.reach = 2.0
	for spot: Interactable in _spots("look"):
		if not LOOKS.has(spot.target) and not spot.target in ["b_sheet", "b_pc_button"]:
			spot.enabled = false
	pad = HomePad.new()
	pad.name = "HomePad"
	room.add_child(pad)
	pad.setup(_player.camera())
	pad.turned_page.connect(func() -> void: _sounds.play("page_turn", -9.0))


func _model(path: String, where: Transform3D) -> Node3D:
	var out: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	room.add_child(out)
	out.global_transform = where
	return out


func _add_spot(kind: String, target: String, at: Vector3, radius: float, reach: float) -> void:
	var spot := Interactable.new()
	spot.name = kind.to_pascal_case() + target.to_pascal_case()
	spot.kind = kind
	spot.target = target
	spot.radius = radius
	spot.reach = reach
	room.add_child(spot)
	spot.global_position = at


func _on_leave() -> void:
	_let_go_of_it()
	if pad != null:
		pad.drop()
	pad = null
	_sixten = null
	_walls = null
	_yard_tower = null
	_laptop = null
	_disk = null
	_telephone = null
	_ends = ""


func _colour_of(_port_a: String, _port_b: String) -> Color:
	return CABLE


func _on_change(before: Dictionary) -> void:
	if _ends != "" or not GuideShop.is_today(_state):
		return
	var now: Dictionary = its()
	_show_things(before.is_empty())
	_note_orders({} if before.is_empty() else GuideShop.of(before))
	_write_pages()
	if not before.is_empty() and float(_firm()["clock"]) * 60.0 > baro().seconds:
		_run_clock(int(_firm()["clock"]))
	_sixten.set_doing("pack" if int(_firm()["clock"]) < ShopDay.minutes("post") else "wait")
	for spot: Interactable in _spots(CALL):
		spot.enabled = str(now["with"]) != ""
	_telephone.visible = str(now["with"]) != ""


## What stands where, as the host has it.
func _show_things(at_once: bool) -> void:
	var old: Dictionary = its()["old"]
	var here: bool = bool(old["here"]) and _carried == null
	if at_once or here != (room.get_node("Computer") as Node3D).visible:
		baro().set_computer(here)
		baro().set_leaf(here, at_once)
	baro().set_computer_on(bool(old["on"]))
	baro().set_tall_clock("in_place" if bool(its()["tall"]) else "behind")
	_game._monitors[ShopDay.PC].set_powered(bool(old["on"]))
	_yard_tower.visible = not bool(old["here"])
	_laptop.visible = not bool(old["here"])
	_disk.visible = str(its()["on_disk"]["at"]) == ShopDay.TABLE
	for spot: Interactable in _spots("laptop"):
		spot.enabled = _laptop.visible
	for spot: Interactable in _spots("pc"):
		spot.enabled = here
	for spot: Interactable in _spots(DOWN):
		spot.enabled = _carried != null
	for cable: CableView in _game._cables.values():
		if cable.port_a.begins_with(ShopDay.PC + "/") or cable.port_b.begins_with(ShopDay.PC + "/"):
			cable.visible = here


## An order that has its paper comes out of the printer when the clocks have come to it.
func _note_orders(before: Dictionary) -> void:
	var known: Array = (before.get("orders", its()["orders"]) as Array).map(func(one: Dictionary) -> String: return str(one["id"]))
	for one: Dictionary in its()["orders"] as Array:
		if not bool(one["paper"]):
			continue
		if known.has(str(one["id"])):
			_last_sheet = str(one["id"])
		else:
			_sheets.append(str(one["id"]))


func _sheet_words(id: String) -> String:
	var info: Dictionary = ShopClock.order_info(id)
	var who: String = str(ShopDay.words("people")[id])
	return str(_w["sheet"]).format({"who": who.left(1).to_upper() + who.substr(1), "what": _w["page"]["what"][info["shop"]], "kr": SchoolWork.kr(int(info["kr"]))})


# ---------------------------------------------------------------------------
# The time

## The clocks go with the work, and never in one jump.
func _show_time(at_once: bool) -> void:
	if not at_once:
		return
	super(true)
	_let_them_idle(int(_firm()["clock"]))


func _run_clock(until: int) -> void:
	var left: float = float(until) * 60.0 - baro().seconds
	if left <= 0.0:
		return
	_goal = float(until) * 60.0
	baro().stops_at = _goal
	baro().rate = left / clampf(left / 900.0 * QUARTER, float(RUNS[0]), float(RUNS[1]))


## They go on by themselves while nothing is done, but not so far that they strike before the time.
func _let_them_idle(clock: int) -> void:
	baro().rate = 1.0
	baro().stops_at = float(mini(clock + IDLES, clock - clock % 60 + 55 if clock % 60 < 55 else clock)) * 60.0 + 50.0


func is_clock_going() -> bool:
	return _goal >= 0.0


## The player's own work. What comes of it is told when the clocks stand still again.
func work(what: String, how: String) -> void:
	if what == "tall":
		_carry_the_clock()
		return
	var before: int = int(_firm()["clock"])
	if what == "five":
		_ends = "clocks"
	var reply: Dictionary = _host.submit(ShopWorkCommand.new(what, how, ShopWork.YOU))
	if not bool(reply["ok"]):
		_ends = ""
		tell(str(reply["text"]))
		return
	match what:
		"coffee":
			_sounds.play("coffee_sip", -6.0)
		"off", "on":
			_sounds.play("switch_relay", -8.0)
	_game._save()
	_game._steps._refresh_guide()
	if what == "five":
		_end_the_day(before)


func tell(text: String) -> void:
	_hud.say(text, maxf(Hud.reading_time(text), SHORTEST))


## Nobody can talk while they strike, and nobody says what came of something before it is done.
func can_be_told(who: String) -> bool:
	return not is_clock_going() and _carried == null and not _busy and _ends != "clocks" and _printing <= 0.0 and _sheets.is_empty() and not pad.is_read() and (who == "" or not baro().is_striking())


func somebody_speaks(who: String, seconds: float) -> void:
	if seconds > 0.0:
		_walls.hush(seconds)
	if who != FACE:
		return
	_sixten.look_at_player(seconds > 0.0)
	if seconds > 0.0:
		_sixten.say_started()
	else:
		_sixten.say_ended()


# ---------------------------------------------------------------------------
# The end of the day

## Eight minutes to five the bell on the printer rings once more, when what was moved works. Then the clocks strike five, one after the other, and he says goodbye.
func _end_the_day(from: int) -> void:
	_player.can_walk = false
	_note_orders_at_the_end()
	if from < ShopDay.minutes("last_order"):
		_run_clock(ShopDay.minutes("last_order"))
		await _until(func() -> bool: return not is_clock_going(), 8.0)
	if room != null and not _sheets.is_empty():
		_print_next()
		await _until(func() -> bool: return _printing <= 0.0, 6.0)
		if room != null:
			tell(_sheet_words(_last_sheet))
			await _until(func() -> bool: return false, SHORTEST)
	if room == null:
		return
	_run_clock(ShopDay.minutes("ends") + 4)
	await _until(func() -> bool: return not is_clock_going(), 8.0)
	await _until(func() -> bool: return not baro().is_striking(), 16.0)
	_ends = "goodbye"
	await _until(func() -> bool: return shop().is_quiet(), 14.0)
	if room == null:
		return
	_player.can_walk = true
	var trip: CarTrip = CarTrip.begin(_sounds, place, NetworkSim.GARAGE, int(_firm()["day"]))
	if not await _game._places.go(NetworkSim.GARAGE, str(_w["home_card"]), Callable(), trip.arrive):
		trip.break_off()
	_game._save()


func _note_orders_at_the_end() -> void:
	for one: Dictionary in its()["orders"] as Array:
		if str(one["id"]) == str(ShopDay.value("last")["id"]) and bool(one["paper"]):
			_sheets = [str(one["id"])] as Array[String]


func _until(is_so: Callable, most: float) -> void:
	var stops: float = _now() + most
	while room != null and _now() < stops and not bool(is_so.call()):
		await _game.get_tree().process_frame


func in_the_middle_of() -> Dictionary:
	return {"task": str(_w["end"]["task"]), "where": str(_w["end"]["where"]), "say": ""} if _ends != "" else {}


# ---------------------------------------------------------------------------
# What is carried

func _take_the_tower() -> void:
	_sounds.play("server_bay", -7.0)
	_carried = _model(TOWER, (room.get_node("Places/PutUnderTable") as Node3D).global_transform)
	_carried.global_transform = (room.get_node("Computer/Tower") as Node3D).global_transform
	_on_the_way = 0.0
	InArms.take(_carried)
	_player.carrying = true
	_show_things(false)
	tell(str(_w["card_carry"]))
	_game._steps._refresh_guide()


func _let_go_of_it() -> void:
	if _carried != null and is_instance_valid(_carried):
		InArms.let_go(_carried)
		_carried.queue_free()
	_carried = null
	_player.carrying = false


func _put_the_tower_back() -> void:
	_let_go_of_it()
	_sounds.play("server_bay", -9.0)
	_show_things(false)
	_game._steps._refresh_guide()


func _put_the_tower_down() -> void:
	_let_go_of_it()
	_sounds.play_at("server_bay", PUT_DOWN.origin, -5.0)
	work("carry", "")
	_show_things(false)


func _follow_the_hands(delta: float) -> void:
	if _carried == null:
		return
	_on_the_way = minf(_on_the_way + delta / 0.6, 1.0)
	var eye: Camera3D = _player.camera()
	var level := Basis(Vector3.UP, eye.global_basis.get_euler().y)
	var wanted := Transform3D(level, eye.global_position + level * IN_ARMS)
	_carried.global_transform = _carried.global_transform.interpolate_with(wanted, clampf(delta * lerpf(4.0, 16.0, _on_the_way), 0.0, 1.0))


## Two metres of clock takes two to carry, and neither of them sees the other meanwhile.
func _carry_the_clock() -> void:
	_busy = true
	var reply: Array[Dictionary] = [{}]
	await _game._evenings._behind_a_card(str(_w["tall_card"]), 2.6, ["tall_clock_down"], func() -> void:
		reply[0] = _host.submit(ShopWorkCommand.new("tall", "", ShopWork.YOU)))
	_busy = false
	if room == null:
		return
	if not bool(reply[0]["ok"]):
		tell(str(reply[0]["text"]))
	_game._save()
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# While the player is there

func _on_process(delta: float) -> void:
	pad.process(delta)
	_follow_the_hands(delta)
	if _goal >= 0.0 and baro().seconds >= _goal - 0.5:
		var minute: int = roundi(_goal / 60.0)
		_goal = -1.0
		_let_them_idle(minute)
	_printing = maxf(0.0, _printing - delta)
	if _ends == "" and _goal < 0.0 and not _sheets.is_empty() and _printing <= 0.0 and not baro().is_striking():
		_print_next()
	_mind_the_door()


func _print_next() -> void:
	_last_sheet = _sheets.pop_front()
	_printing = 3.2
	baro().print_sheet()


## It falls to behind whoever has gone in, as he wants it: the warmth stays in, and one sees the room.
func _mind_the_door() -> void:
	var is_in: bool = _player.global_position.z < INSIDE - 0.75
	if not baro().is_door_open() or not is_in or _carried != null:
		_open_since = INF
		return
	if _open_since == INF:
		_open_since = _now()
	elif _now() > _open_since + SHUTS_AFTER:
		baro().set_door("yard", false)
		_open_since = INF


# ---------------------------------------------------------------------------
# What can be clicked

func talk_to(who: String) -> void:
	if who == FACE and _can_talk():
		shop().open_face(_sixten)


func _can_talk() -> bool:
	return not is_clock_going() and _ends == "" and not _busy and _carried == null and not baro().is_striking()


func leave_word(_who: String) -> String:
	return str(_w["close"])


func syllable() -> void:
	if not shop().syllable():
		super()


func _work_of(what: String) -> Dictionary:
	for one: Dictionary in its().get("works", []) as Array:
		if str(one["what"]) == what and str(one["by"]) == ShopWork.YOU:
			return one
	return {}


func _has_looked(spot: String) -> bool:
	return (its()["looked"] as Array).has(spot)


## The tower is lifted out from the place where one looks under the table, once that has been done.
func _would_carry() -> bool:
	return _has_looked("under_table") and bool(_work_of("carry").get("ok", false))


func _would_move_the_clock() -> bool:
	return bool(_work_of("tall").get("ok", false))


func _prompt(target: Interactable, free_hands: String) -> Array:
	var words: Dictionary = _w["prompts"]
	if _ends != "" or _busy:
		return ["", false, ""]
	if _carried != null and not target.kind in ["door", DOWN]:
		return [str(words["in_arms"]), false, str(words["back"])]
	var still: String = str(_w["strikes"]) if baro().is_striking() else ""
	match target.kind:
		"door":
			return [str(words["door_shut" if baro().is_door_open() else "door_open"]), true, ""]
		DOWN:
			return [str(words["put_down"]), true, str(words["back"])]
		"leave":
			return [str(words["car"]), free_hands == "", str(words["car_note"]) if free_hands == "" else free_hands]
		"person":
			return [_game._places.outing.talk_prompt(FACE, ShopPhone.called(FACE)), free_hands == "" and still == "", free_hands if free_hands != "" else still]
		"pc":
			var is_on: bool = bool(its()["old"]["on"])
			return [str(words["screen"]), free_hands == "" and is_on, free_hands if free_hands != "" else "" if is_on else str(_w["dark"])]
		"laptop":
			return [str(words["laptop"]), free_hands == "", free_hands]
		CALL:
			return [str(words["phone"]).format({"who": ShopPhone.called(str(its()["with"]))}), free_hands == "" and still == "", free_hands if free_hands != "" else still]
		"look":
			return _look_prompt(target.target, free_hands)
	return []


func _look_prompt(id: String, free_hands: String) -> Array:
	var words: Dictionary = _w["prompts"]
	match id:
		"b_pc_button":
			var what: String = "off" if bool(its()["old"]["on"]) else "on"
			var one: Dictionary = _work_of(what)
			return [str(words[what]), free_hands == "" and bool(one.get("ok", false)), free_hands if free_hands != "" else str(one.get("why", ""))]
		"b_under_table":
			if _would_carry():
				return [str(words["carry"]), free_hands == "", free_hands if free_hands != "" else "" if bool(its()["old"]["emptied"]) else str(words["carry_full"])]
		"b_tall":
			if _would_move_the_clock():
				return [str(words["tall"]), free_hands == "", free_hands]
	return [str((words["looks"] as Dictionary).get(id, "")), free_hands == "", free_hands]


func _use(target: Interactable) -> bool:
	if _ends != "" or _busy:
		return true
	if _carried != null and not target.kind in ["door", DOWN]:
		_hud.nudge_prompt()
		return true
	match target.kind:
		"door":
			baro().set_door("yard", not baro().is_door_open())
		DOWN:
			_put_the_tower_down()
		"leave":
			_game._places.outing.go(NetworkSim.GARAGE)
		"pc", "laptop":
			if target.kind == "laptop" or bool(its()["old"]["on"]):
				shop().open_page()
			else:
				_hud.nudge_prompt()
		CALL:
			if _can_talk():
				shop().open_talk(ShopPhone.WITH)
			else:
				_hud.nudge_prompt()
		"look":
			_look_at_it(target.target)
		_:
			return false
	return true


func _look_at_it(id: String) -> void:
	match id:
		"b_pc_button":
			var what: String = "off" if bool(its()["old"]["on"]) else "on"
			if bool(_work_of(what).get("ok", false)):
				work(what, "")
			else:
				_hud.nudge_prompt()
			return
		"b_sheet":
			tell(_sheet_words(_last_sheet))
			_sounds.play("paper", -8.0)
			return
		"b_under_table":
			if _would_carry():
				_take_the_tower()
				return
		"b_tall":
			if _would_move_the_clock():
				_carry_the_clock()
				return
	var spot: String = "under_table" if id == "b_tall" and bool(its()["tall"]) else LOOKS[id]
	var reply: Dictionary = _host.submit(ShopLookCommand.new(spot))
	tell(str(reply["text"]))
	_game._save()


func _put_back() -> bool:
	if _carried != null:
		_put_the_tower_back()
		return true
	if pad.is_read():
		pad.put_down()
		return true
	return false


func is_holding() -> bool:
	return _carried != null


func has_hands_full() -> bool:
	return _carried != null


func click() -> bool:
	if pad.is_read():
		if pad.is_up():
			pad.turn()
		return true
	return false


func paper_prompt() -> Array:
	if not pad.is_read():
		return []
	return [str(_w["pad"]["read"]), pad.page_count() > 1, str(_w["pad"]["away"])]


# ---------------------------------------------------------------------------
# The pad: what he wants, and what is left of it

func _write_pages() -> void:
	var left: Array = (its()["faults"] as Array).map(func(one: Dictionary) -> String: return str(one["text"]))
	var pages: Array[Dictionary] = HomePadDrawing.pages_of(ShopDay.words("wishes") as Array, str(ShopDay.words("wishes_head")))
	pages.append_array(HomePadDrawing.pages_of(left if not left.is_empty() else [str(_w["wishes_none"])], str(_w["wishes_left"])))
	if pages != _pages or pad.page_count() == 0:
		_pages = pages
		pad.show_pages(_pages)


func show_drawing() -> void:
	if _carried != null or _ends != "" or _busy:
		_hud.nudge_prompt()
	elif pad.is_read():
		pad.put_down()
	else:
		pad.read(0 if pad.at_page() >= pad.page_count() else pad.at_page())
		_sounds.play("paper", -8.0)
		_hud.clear_say()


func has_drawing() -> bool:
	return false


func own_keys() -> Array:
	return [["Tab", str(_w["pad_key"])]]


func card_line() -> String:
	return str(_w["card_carry"]) if _carried != null else ""
