extends "res://tests/walk_auction.gd"
## The two antennas with mouse and keyboard, in the real rooms.
##
##   godot --path . --script res://tests/walk_roofs.gd -- <folder for pictures> 1920x1080 <part>
##
## call     the evening Jocke calls from the roof: it rings, he is asked both things, gets his yes, and what is missing is ordered
## no       the same evening, and the answer is no
## up       the Saturday: the new router, the rope, two bands, the antenna, the cable, the turning in small pulls by ear alone, the bolts, and down again
## poor     it is left turned at the wrong thing, tightened, and put right on another day
## middle   the game is left on the roof, and in the office, and loaded again
## joined   from the light on the power box: the cable, the network, the ping that stops, the routes, the other numbers, the garage, and the night
## gavle    a game where the antennas were bought at the auction: what he says then, and the floor of the office before and after they have gone up
## see      only looked at, one picture of each stage, without a mouse

const ROOF_CASE := "res://tests/case_roofs.gd"
const BY_CHIMNEY := Vector3(-5.35, 0, -0.38)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 2.0
	await wait(0.3)
	await stop_game()
	if mode in ["call", "gavle"]:
		SpringJob.forced = 0  # the two letters come first in that January, and this is about the roof
	_case = (load(ROOF_CASE) as GDScript).new()
	await call("_roof_" + mode)
	print("WALK_ROOFS %s, passed=%d failed=%d" % [mode, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func at(stage: String) -> GameHost:
	return _case.call("at", stage) as GameHost


func roofs() -> Dictionary:
	return firm()["roofs"]


func up_there() -> RoofPlay:
	return play() as RoofPlay


## The game is put away, and begins again from its own save.
func _again() -> void:
	await stop_game()
	await start_game()
	player = game.get_node("Player") as Player
	await until(func() -> bool: return not bool(game.get("_day_busy")) and not bool(game.get("_intro_up")), 30.0)
	await wait(1.5)


func _told_now(what: String) -> void:
	print("        ", what, "\n          Jocke: ", _spoken(), "\n          card:  ", _card(), "\n          tags:  ", mark_texts(), "   step ", step(), "   looks at ", _sees())


# ---------------------------------------------------------------------------
# Only looked at

func _roof_see() -> void:
	await _begin(at("saturday"))
	_told_now("the Saturday, in the office")
	await snap("office")
	await look(Vector3(0.55, 0, 2.30), Vector3(0.735, 1.40, 3.40))
	await wait(0.4)
	_told_now("the rope")
	await snap("rope")
	await stop_game()
	await _begin(at("on_roof"))
	_told_now("on the roof")
	await snap("roof")
	await look(BY_CHIMNEY + Vector3(0.6, 0, 0), roof_point("Work/Leaning") + Vector3(0, 0.3, 0))
	await wait(0.4)
	_told_now("the chimney before anything")
	await snap("chimney")
	await stop_game()
	await _begin(at("hung"))
	await look(BY_CHIMNEY + Vector3(0.3, 0, 0), roof_point("Work/DishSide"))
	await wait(0.4)
	_told_now("it hangs")
	await snap("hung")
	await stop_game()
	await _begin(at("down"))
	await look(Vector3(0.75, 0, 0.75), Vector3(1.86, 0.96, 0.66))
	await wait(0.6)
	_told_now("the counter")
	await snap("counter")
	await look(Vector3(1.25, 0, 0.50), Vector3(1.85, 0.96, 0.62))
	await wait(0.4)
	await snap("power_box")
	await look(Vector3(-0.40, 0, 1.6), Vector3(2.09, 1.9, 0.55))
	await snap("cable_up")
	await stop_game()
	await _begin(at("reached"))
	_told_now("the garage")
	await look(Vector3(-0.40, 0, -1.85), Vector3(-0.44, 1.56, -2.88))
	await wait(0.6)
	await snap("shelf")


func roof_point(path: String) -> Vector3:
	return (up_there().room.get_node(path) as Node3D).global_position


# ---------------------------------------------------------------------------
# The evening he calls

func _answer_the_phone() -> void:
	var phone: Interactable = spot_of("phone", "")
	if phone == null:
		check("there is a phone to answer", false)
		return
	await click_on("phone", phone.target, phone.global_position + Vector3(0, 0, 0.75), "Answer")
	check("he is on the phone", await until(func() -> bool: return talk().is_open, 5.0))


func _roof_call() -> void:
	await _begin(at("rings"))
	await now_at("roofs_call")
	_told_now("the evening he calls")
	await wait(2.0)
	await snap("rings")
	await _answer_the_phone()
	print("        Jocke: ", await hear_out())
	await snap("call")
	for id: String in ["needs", "safe"]:
		print("        you, %s\n        Jocke: %s" % [id, await say(id)])
		await snap("call_" + id)
	print("        you, yes\n        Jocke: ", await say("yes"))
	await snap("call_yes")
	await end_talk()
	check("he has a yes", str(roofs()["state"]) == "ordered", str(roofs()["state"]))
	await wait(1.0)
	await now_at("roofs_order")
	_told_now("what is missing")
	await _order(["antennas", "antenna_boxes", "r8"])
	await wait(1.0)
	check("nothing is missing any more", (roofs()["needs"] as Array).is_empty(), str(roofs()["needs"]))
	_told_now("everything is ordered")
	await snap("ordered")
	await _nights_until(func() -> bool: return str(roofs()["state"]) == "ready")
	_told_now("the Saturday")
	check("in the office, at two", places().at == "office", places().at)
	await snap("saturday")


func _order(items: Array) -> void:
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	await wait(0.4)
	await snap("shop")
	var shop: Sheet = sheet("_shop_sheet")
	check("it goes to the office by itself", str(shop.get("_site")) == "office", str(shop.get("_site")))
	for item: String in items:
		var button: Button = button_with(shop, "Phone it in", "item", item)
		check(item + " is on the price list", button != null)
		if button == null:
			continue
		await _into_view(button)
		await mouse(centre_of(button))
		await wait(0.9)
		check(item + " is ordered", (firm()["orders"] as Array).any(func(order: Dictionary) -> bool: return str(order["item"]) == item and str(order.get("site", "")) == "office"))
	await snap("shop_ordered")
	await esc_closes("_shop_sheet")


## Home by the wall calendar, evening after evening.
func _nights_until(condition: Callable, most: int = 8) -> void:
	for _night: int in most:
		if condition.call():
			return
		var before: int = int(firm()["day"])
		if places().is_garage():
			await _sleep("roofs")
		else:
			await _home_from_the_office()
		check("a day has gone", int(firm()["day"]) > before)
	check("it comes within %d evenings" % most, condition.call(), str(firm()["date"]["text"]))


func _home_from_the_office() -> void:
	await use_spot("thing", "calendar")
	await wait(0.6)
	await mouse(centre_of(sheet("_calendar_sheet").get("_go_home") as Control))
	await until(func() -> bool: return bool(game.get("_day_busy")), 5.0)
	print("        card between: ", (game.get("_day_label") as Label).text.replace("\n", " / "))
	await until(func() -> bool: return not bool(game.get("_day_busy")), 40.0)
	await wait(0.8)


func _roof_no() -> void:
	await _begin(at("rings"))
	await _answer_the_phone()
	print("        you, no\n        Jocke: ", await say("no"))
	await end_talk()
	check("it is left", str(roofs()["state"]) == "no", str(roofs()["state"]))
	await wait(1.0)
	_told_now("afterwards")
	check("and nothing more is said of it", not step().begins_with("roofs_"), step())
	await snap("after_no")
	await _nights_until(func() -> bool: return true)


## The antennas have stood on the office floor since the auction.
func _roof_gavle() -> void:
	await _begin(_case.call("after_the_auction") as GameHost)
	await now_at("roofs_call")
	await _answer_the_phone()
	print("        Jocke: ", await hear_out())
	print("        you, needs\n        Jocke: ", await say("needs"))
	print("        you, yes\n        Jocke: ", await say("yes"))
	await end_talk()
	await now_at("roofs_order")
	_told_now("only the router is missing")
	check("only the router is missing", (roofs()["needs"] as Array) == ["r8"], str(roofs()["needs"]))
	await stop_game()
	var h: GameHost = _case.call("after_the_auction") as GameHost
	h.submit(AnswerRoofsCommand.new(true))
	_case.call("go", h, "office")
	await _begin(h)
	await _the_floor("floor_before")
	await stop_game()
	_case.call("to_saturday", h)
	await _begin(h)
	await _the_floor("floor_after")


func _the_floor(picture: String) -> void:
	var things := play().room.find_child("Floor", true, false) as Node3D
	check("there is something on the floor", things != null)
	if things == null:
		return
	var from: Vector3 = things.global_transform * Vector3(-0.1, 0, 1.5)
	await look(Vector3(from.x, 0, from.z), things.global_position + Vector3(0, 0.15, 0))
	await wait(0.5)
	await snap(picture)


# ---------------------------------------------------------------------------
# The Saturday

func _roof_up() -> void:
	await _begin(at("saturday"))
	await now_at("roofs_swap")
	_told_now("the box on the floor")
	await click_on("box", "r8", Vector3(0.55, 0, 1.55))
	check("it is in the hands", play().get("_held") != null)
	await wait(0.8)
	_told_now("with it in the hands")
	await snap("r8_in_hands")
	check("no other router lies on the floor where the box stood", not (play().room.get_node("Brought/OldRouter") as Node3D).is_visible_in_tree())
	check("the eyes have gone up to where it goes", player.camera().global_basis.z.dot((player.camera().global_position - spot_of("put", "o_router").global_position).normalized()) > 0.95, _sees())
	var spot: Interactable = spot_of("put", "o_router")
	await look(Vector3(1.05, 0, 0.85), spot.global_position)
	await wait(0.3)
	check("the way on is offered: " + prompt(), prompt() == RoofPlay.say("office.put"), _sees())
	await click_world()
	await wait(1.0)
	check("the R8 is in", str(state()["devices"]["o_router"]["model"]) == "r8", str(state()["devices"]["o_router"]["model"]))
	await snap("r8_in_place")
	await now_at("roofs_up")
	_told_now("up")
	await _up_the_rope()
	await _work_up_there()
	await _turn_it()
	await _tighten()
	await _down()
	await now_at("roofs_link")
	_told_now("down again")
	await look(Vector3(0.95, 0, 0.62), Vector3(1.85, 0.96, 0.62))
	await wait(0.5)
	await snap("light_on_the_box")


func _up_the_rope() -> void:
	await click_spot("roof", "roof_rope", Vector3(0.62, 0, 2.55), RoofPlay.say("up"))
	check("on the roof", await until(func() -> bool: return places().at == "roof" and not bool(game.get("_day_busy")) and not places().is_changing(), 20.0), places().at)
	await wait(1.2)
	await snap("hatch")


func _work_up_there() -> void:
	for one: Array in [["band", "1", "roofs_band1", 1], ["band", "2", "roofs_band2", 2]]:
		await now_at(one[2])
		_told_now(one[2])
		await click_on(one[0], one[1], BY_CHIMNEY)
		await wait(1.2)
		check("it is tight", int(roofs()["mounted"]) == int(one[3]), str(roofs()["mounted"]))
	await snap("bands")
	await now_at("roofs_hang")
	_told_now("roofs_hang")
	await click_on("dish", "roof", BY_CHIMNEY + Vector3(0.45, 0, 0.05), RoofPlay.say("lift"))
	check("it is in the arms", play().has_hands_full())
	await wait(1.0)
	_told_now("with it in the arms")
	await snap("in_the_hand")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.5)
	check("right click puts it back", not play().has_hands_full())
	await click_on("dish", "roof", BY_CHIMNEY + Vector3(0.45, 0, 0.05), RoofPlay.say("lift"))
	await wait(0.4)
	await click_on("dish", "roof", BY_CHIMNEY + Vector3(0.1, 0, 0), RoofPlay.say("hang"))
	await wait(1.2)
	check("it hangs", int(roofs()["mounted"]) == 3, str(roofs()["mounted"]))
	await snap("hangs")
	await now_at("roofs_plug")
	_told_now("roofs_plug")
	await click_on("cable", "roof", BY_CHIMNEY + Vector3(0.4, 0, 0.05), RoofPlay.say("cable"))
	await wait(1.0)
	check("the cable is in", bool(roofs()["cable_down"]))
	await now_at("roofs_aim")
	await wait(0.6)
	_told_now("roofs_aim")
	await snap("cable_in")


# ---------------------------------------------------------------------------
# Turning it by ear

func _press_down(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = root.get_visible_rect().size * 0.5
	event.global_position = event.position
	Input.parse_input_event(event)
	await process_frame


## One pull: the button down, the mouse so far in small steps, and the button up.
func _pull_it(way: Vector2, seconds: float = 0.5) -> void:
	await _press_down(true)
	var steps: int = maxi(int(seconds * 60.0), 6)
	for _step: int in steps:
		var motion := InputEventMouseMotion.new()
		motion.relative = way / float(steps)
		motion.position = root.get_visible_rect().size * 0.5
		motion.global_position = motion.position
		Input.parse_input_event(motion)
		await process_frame
	await _press_down(false)


## The number in the last thing he said, or 96 when he hears nothing. It has to be what stands in his box.
func _number_said() -> int:
	var all: PackedStringArray = up_there().get("_said_text")
	var last: String = all[-1] if not all.is_empty() else ""
	if last == "" or not _spoken().ends_with(last):
		return 96
	var words: Dictionary = Roofs.words()["aim"]
	for none: String in ["nothing", "still_nothing", "lost", "where", "where_past", "no_cable"]:
		if last == str(words[none]):
			return 96
	if last.begins_with("Nothing"):
		return 96
	var found: RegExMatch = RegEx.create_from_string("[0-9]+").search(last)
	return int(found.get_string()) if found != null else 96


## Lets go, and waits until he has said how it is now.
func _listen() -> int:
	await wait(1.15)
	return _number_said()


## Only by what he says. Nothing here looks at where the antenna is.
func _turn_it() -> void:
	await click_on("dish", "roof", BY_CHIMNEY, RoofPlay.say("turn"))
	await wait(0.8)
	check("the eyes are behind it", bool(up_there().get("_sight")))
	check("nothing of the game's own lies over the notch", not bool((game.get("_hud") as Hud).get("_dot_visible")) and not ((game.get("_hud") as Hud).get("_tag") as Control).visible)
	_told_now("the eyes are behind it")
	await snap("aim_1_start")
	var began: float = _seconds()
	var log := PackedStringArray()
	var best: int = 96
	var worse: int = 0
	var back: int = 0
	var middle: bool = false
	for _pull: int in 60:
		await _pull_it(Vector2(110, 0))
		var now: int = await _listen()
		log.append(str(now))
		if now < 90 and not middle:
			middle = true
			await snap("aim_2_middle")
		if now < best:
			best = now
			worse = 0
			back = 0
		elif best < 96:
			worse += 1
			back += 1
		if worse >= 8 or (best <= 70 and now >= best + 12):
			break
	for _pull: int in back + 3:
		if _number_said() <= best + 1:
			break
		await _pull_it(Vector2(-80, 0))
		log.append("<%d" % await _listen())
	for way: float in [-1.0, 1.0]:
		for _pull: int in 8:
			var before: int = _number_said()
			await _pull_it(Vector2(0, 90 * way))
			var now: int = await _listen()
			log.append(("v%d" if way > 0.0 else "^%d") % now)
			if now > before:
				await _pull_it(Vector2(0, -90 * way))
				log.append("o%d" % await _listen())
				break
	print("        heard: ", " ".join(log))
	print("        %.0f seconds, and it is %d at %s" % [_seconds() - began, _number_said(), up_there().dish.at])
	check("found within two minutes", _seconds() - began < 120.0 and _number_said() <= int(Roofs.value("signal")["good"]), "%.0f s, %d" % [_seconds() - began, _number_said()])
	await wait(0.6)
	_told_now("found")
	await snap("aim_3_end")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.8)
	check("right click lets go of it", not bool(up_there().get("_sight")))
	check("and the dot is back", bool((game.get("_hud") as Hud).get("_dot_visible")))


func _seconds() -> float:
	return Time.get_ticks_msec() / 1000.0 * Engine.time_scale


func _tighten() -> void:
	await click_on("bolts", "roof", BY_CHIMNEY, RoofPlay.say("bolts_on"))
	await wait(1.6)
	check("it is tight", bool(roofs()["clamped"]))
	_told_now("tight")
	await snap("clamped_at_dusk")
	await look(BY_CHIMNEY + Vector3(0.5, 0, 0.1), roof_point("Work/DishSide") + Vector3(4.0, -0.2, 4.0))
	await wait(0.4)
	await snap("dusk")


func _down(first: String = "roofs_down") -> void:
	await now_at(first)
	await click_on("hatch", "roof", Vector3(2.35, 0, -0.38), RoofPlay.say("down"))
	check("down in the office", await until(func() -> bool: return places().at == "office" and not bool(game.get("_day_busy")) and not places().is_changing(), 20.0), places().at)
	await wait(1.2)


## Turned at the wrong thing and tightened all the same. The line is slow, or there is none, and another day it is put right.
func _roof_poor() -> void:
	await _begin(at("hung"))
	await now_at("roofs_aim")
	await _tighten_now()
	await now_at("roofs_loosen")
	_told_now("tight, and he hears nothing")
	await snap("tight_at_nothing")
	await click_on("dish", "roof", BY_CHIMNEY, RoofPlay.say("turn"))
	await wait(0.5)
	check("it cannot be turned while it is tight", not bool(up_there().get("_sight")), _spoken())
	print("        said: ", (game.get("_hud") as Hud).get("_message").text if (game.get("_hud") as Hud).get("_message") is Label else "")
	await stop_game()
	var h: GameHost = at("reached")
	h._sim.firm.roofs.aim = {"side": 0.0, "up": 5.6}
	for _night: int in 2:
		h.submit(EndDayCommand.new())
	await _begin(h)
	print("        nights: ", roofs()["nights"])
	_told_now("slow in the morning")
	await snap("slow")
	if places().is_garage():
		await drive("office", Vector3(0.0, 0, 2.2))
	await _up_the_rope()
	_told_now("up another day")
	await snap("another_day")
	await click_on("bolts", "roof", BY_CHIMNEY, RoofPlay.say("bolts_off"))
	await wait(1.0)
	await click_on("dish", "roof", BY_CHIMNEY, RoofPlay.say("turn"))
	await wait(0.8)
	for _pull: int in 10:
		var before: int = _number_said()
		await _pull_it(Vector2(0, 80))
		if await _listen() > before and before < 96:
			await _pull_it(Vector2(0, -80))
			await _listen()
			break
	print("        now ", _spoken())
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.6)
	await _tighten()
	check("it is heard well now", str(roofs()["quality"]) == "good", str(roofs()["signal"]))
	await click_on("hatch", "roof", Vector3(2.35, 0, -0.38), RoofPlay.say("down"))
	await until(func() -> bool: return places().at == "office" and not bool(game.get("_day_busy")) and not places().is_changing(), 20.0)
	await wait(1.0)
	_told_now("and down again")
	check("nothing is asked for any more", not step().begins_with("roofs_"), step())


func _tighten_now() -> void:
	await click_on("bolts", "roof", BY_CHIMNEY, RoofPlay.say("bolts_on"))
	await wait(1.2)


# ---------------------------------------------------------------------------
# Left in the middle

func _roof_middle() -> void:
	await _begin(at("on_roof"))
	await click_on("band", "1", BY_CHIMNEY)
	await wait(1.0)
	await _again()
	check("still on the roof", places().at == "roof", places().at)
	await now_at("roofs_band2")
	_told_now("loaded on the roof")
	await snap("loaded_on_the_roof")
	await _down("roofs_band2")
	await now_at("roofs_up")
	_told_now("in the office, and not ready")
	await _nights_until(func() -> bool: return true)
	await _home_from_the_office()
	_told_now("the evening after")
	check("the game goes on", str(roofs()["state"]) == "up", str(roofs()["state"]))
	await snap("the_evening_after")
	if places().is_garage():
		await drive("office", Vector3(0.0, 0, 2.2))
	await _up_the_rope()
	check("everything is as it was left", int(roofs()["mounted"]) == 1, str(roofs()["mounted"]))
	_told_now("up again")
	await snap("up_again")


# ---------------------------------------------------------------------------
# From the light on the box

func _roof_joined() -> void:
	await _begin(at("down"))
	await now_at("roofs_link")
	await cable("o_dish/lan", "o_router/lan4")
	check("it is joined to the router", str(state()["devices"]["o_dish"]["ports"]["lan"]["peer"]) == "o_router/lan4", str(state()["devices"]["o_dish"]["ports"]["lan"]["peer"]))
	await wait(0.8)
	await snap("cable_in_the_router")
	await now_at("roofs_net")
	_told_now("a network for it")
	await _router_page("Networks")
	await snap("page_networks")
	var page: Sheet = sheet("_router5_sheet")
	for pair: Array in [["name", "Roof"], ["ip", str(roofs()["our_ip"])], ["mask", "255.255.255.0"]]:
		await fill(edit_of(page.get("_net"), pair[0]), pair[1])
	await mouse(centre_of(page.get("_net")["port"]["boxes"]["lan4"] as Control))
	await wait(0.2)
	await mouse(centre_of(page.get("_net_go") as Control))
	await wait(0.6)
	check("the antennas have a network", bool(roofs()["joined"]), str(state()["devices"]["o_router"]["nets"]))
	await snap("page_networks_done")
	await _shut_page()
	await now_at("roofs_ping")
	_told_now("the first ping")
	await _ping_and_trace("stops")
	await now_at("roofs_route_office")
	_told_now("it stopped")
	await stand()
	await _router_page("Routes")
	await snap("page_routes")
	await _type_route(str(roofs()["garage_net"]), str(roofs()["their_ip"]))
	await snap("page_routes_done")
	await _shut_page()
	await now_at("roofs_ping_again")
	_told_now("our router knows the way")
	await _ping_and_trace("no_way_back")
	_told_now("it arrived, and nothing came back")
	await stand()
	if step() == "roofs_numbers":
		await _router_page("Inside")
		await fill(edit_of(sheet("_router5_sheet").get("_lan"), "ip"), str(roofs()["new_ip"]))
		await tap(KEY_ENTER)
		await wait(0.6)
		await snap("page_inside")
		_told_now("other numbers")
		for pair: Array in [["first", str(roofs()["lends"]["first"])], ["last", str(roofs()["lends"]["last"])]]:
			await fill(edit_of(sheet("_router5_sheet").get("_dhcp"), pair[0]), pair[1])
		await mouse(centre_of(sheet("_router5_sheet").get("_dhcp_box") as Control))
		await mouse(centre_of(find_button(sheet("_router5_sheet").get("_dhcp_part") as Control, "Apply")))
		await wait(0.6)
		await snap("page_inside_done")
		await _shut_page()
	await now_at("roofs_to_garage")
	_told_now("to the garage")
	await drive("garage", Vector3(1.30, 0, 2.30))
	await now_at("roofs_route_garage")
	_told_now("in the garage")
	await snap("garage")
	await use_router5()
	check("the page opens at the routes", str(sheet("_router5_sheet").call("page_name")) == "Routes", str(sheet("_router5_sheet").call("page_name")))
	await _type_route(str(roofs()["office_net"]), str(roofs()["our_ip"]))
	await snap("garage_routes_done")
	await _shut_page()
	check("they reach each other", str(roofs()["state"]) == "over", str(roofs()["way"]))
	await now_at("roofs_done")
	_told_now("done")
	await snap("done")
	await _nights_until(func() -> bool: return not (roofs()["nights"] as Array).is_empty())
	print("        nights: ", roofs()["nights"])
	_told_now("in the morning")
	await snap("the_day_after")
	if places().is_garage():
		await drive("office", Vector3(0.0, 0, 2.2))
	await sit("o_pc")
	await wait(0.6)
	await open_office_window("Copies")
	await wait(0.5)
	await snap("copies")
	await stand()


func _router_page(wanted: String) -> void:
	await click_on("router5", "o_router", Vector3(1.05, 0, 0.85))
	var page: Sheet = sheet("_router5_sheet")
	check("the router's page is up", page.is_open)
	check("it opens at " + wanted, str(page.call("page_name")) == wanted, str(page.call("page_name")))
	await wait(0.4)


func _type_route(to: String, via: String) -> void:
	var part: Control = sheet("_router5_sheet").get("_routes_part") as Control
	for pair: Array in [["to", to], ["mask", "255.255.255.0"], ["via", via]]:
		await fill(edit_of(part.get("_fields"), pair[0]), pair[1])
	await tap(KEY_ENTER)
	await wait(0.7)


func _ping_and_trace(picture: String) -> void:
	await sit("o_pc")
	await console("o_pc", "ping " + str(roofs()["server_ip"]))
	await ping_done("o_pc")
	await wait(0.6)
	print("          ", console_text("o_pc").right(500).replace("\n", "\n          "))
	await snap("ping_" + picture)
	var trace: Button = _on_screen("Why? Show the trace")
	check("there is a Why to press", trace != null)
	if trace == null:
		return
	await screen_click("o_pc", centre_of(trace))
	check("the trace is up", await until(func() -> bool: return sheet("_trace_sheet").is_open, 6.0))
	await wait(2.0)
	await snap("trace_" + picture)
	await esc_closes("_trace_sheet")
	await wait(0.4)


func _on_screen(text: String) -> Button:
	var screen: PcScreen = (game.get("_monitors") as Dictionary)["o_pc"].screen
	for node: Node in screen.find_children("*", "Button", true, false):
		if (node as Button).is_visible_in_tree() and (node as Button).text.strip_edges().begins_with(text):
			return node as Button
	return null
