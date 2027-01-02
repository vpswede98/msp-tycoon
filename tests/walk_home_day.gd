extends "res://tests/walk_auction.gd"
## The working day at Sippbacken with mouse and keyboard: things are carried, put, plugged in, pulled through the wall and screwed up on a ladder.
##
##   godot --path . --script res://tests/walk_home_day.gd -- <folder for pictures> 1920x1080 <part>
##
## wire      in the car, in at the door, the cable through the pipe with Malin, and the wireless in the ceiling
## boxes     the router, the switch in the place of the old one, the alarm centre, the alarm's cable, a cup of coffee
## settings  the patching, the router's page with the numbers on the note, the phone, and Inger Stavling's round
## end       everything works: the round, the way home, and the pad in the evening
## alone     nobody employed: both ends, the tape comes off, begun and closed in the middle, and nothing measured
## ours      what Malin is asked to do, and how that is seen

const DAY := "res://tests/case_home_day.gd"
const LIFT := Vector3(1.75, 0, -1.55)              ## on the floor of the lift room, under the pipe
const DESK_AT := Vector3(2.02, 0, 0.98)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 2.0
	await wait(0.3)
	await stop_game()
	SpringJob.forced = 1
	_case = (load(DAY) as GDScript).new()
	await call("_part_" + mode)
	print("WALK_HOME_DAY %s, passed=%d failed=%d" % [mode, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


# ---------------------------------------------------------------------------
# Helpers

func day() -> Dictionary:
	return firm()["spring"]["day_one"]


func home() -> HomeDayPlay:
	return play() as HomeDayPlay


func hands() -> HomeDayHands:
	return home().hands


func clock() -> String:
	return str(day()["clock_text"])


## Everything that is said about the last piece of work, to its end.
func _heard_all() -> void:
	var lines: PackedStringArray = []
	var hud: Hud = game.get("_hud") as Hud
	for i: int in 900:
		for now: String in [_spoken(), (hud.get("_line_label") as Label).text if (hud.get("_line") as Control).visible else ""]:
			if now != "" and not lines.has(now):
				lines.append(now)
		if (home().get("_queue") as Array).is_empty() and not bool(home().call("_is_clock_going")) and i > 12:
			break
		await wait(0.1)
	for line: String in lines:
		print("        | ", line)
	await wait(0.3)


func _take(what: String, from: Vector3, wanted: String = "", picture: String = "") -> void:
	await _use_kind("take", what, from, wanted, picture)


func _put(what: String, from: Vector3, wanted: String = "", picture: String = "") -> void:
	await _use_kind("put", what, from, wanted, picture)


func button(down: bool) -> void:
	var at: Vector2 = root.get_final_transform() * (root.get_visible_rect().size * 0.5)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	await process_frame


## Hold the button on this until it says that it is over, and let go when somebody says so.
func _hold(target: String, from: Vector3, is_over: Callable, picture: String = "", most: float = 40.0) -> void:
	var spot: Interactable = spot_of("put", target)
	if spot == null:
		check("%s can be held" % target, false, card_text())
		return
	if from != Vector3.INF:
		await look(from, spot.global_position)
	await wait(0.2)
	check("hold %s: %s" % [target, prompt()], game.call("_look_target") == spot, _sees())
	await button(true)
	var shots: int = 0
	var began: float = float(Time.get_ticks_msec())
	while not bool(is_over.call()) and float(Time.get_ticks_msec()) - began < most * 1000.0 / Engine.time_scale:
		await wait(0.15)
		if home() == null:
			break
		if float(hands().get("_caught")) > 0.0:
			if picture != "" and shots < 2:
				await snap(picture + "_caught%d" % shots)
			await button(false)
			await wait(1.8)
			await button(true)
			shots += 1
		elif picture != "" and shots == 0 and hands().begun.has("through") and int(hands().begun["through"]["got"]) == 2:
			await snap(picture)
			shots = 1
	await button(false)
	check("%s is over" % target, bool(is_over.call()), str([hands().begun, prompt()]) if home() != null else "")


func _enter(h: GameHost) -> void:
	await _begin(h)
	check("we are at Sippbacken", places().at == "sippbacken", places().at)
	check("and everything in the room has parts", hands() != null)
	await wait(0.5)


func _runs() -> Array:
	return day()["runs"]


# ---------------------------------------------------------------------------
# The cable through the pipe, and the wireless

func _part_wire() -> void:
	var h: GameHost = _case.call("morning") as GameHost
	await _begin(h)
	print("        ", step(), " | ", _card())
	await drive("sippbacken", Vector3(-0.2, 0, 1.7))
	await snap("hall")
	print("        ", step(), " | ", _card())
	await _tag("the boxes from the car")
	await _heard_all()
	await look(Vector3(0.6, 0, 4.4), Vector3(2.0, 0.2, 5.6))
	await wait(0.4)
	await snap("boxes")
	await _pull_through("pipe")
	await _hang_the_wireless()


## The reel goes to the lift room, its end into the pipe, and somebody pulls at the other end.
func _pull_through(way: String) -> void:
	await _take("reel", Vector3(0.95, 0, 5.35), "Pick up", "reel")
	await wait(0.6)
	await snap("reel_in_arms")
	check("the card says where it goes", card_text().contains("lift room"), card_text())
	await _use_kind("door", "lift_room", Vector3(0.35, 0, -1.36), "")
	await wait(1.2)
	await _put("reel/lift", Vector3(1.75, 0, -1.15), "Put the cable down", "reel_there")
	check("it stands there", hands().has == "")
	await _take("reel", Vector3(1.70, 0, -1.35), "Take the end")
	check("the end is in the hand", hands().has == "end")
	await wait(0.4)
	print("        ", _card())
	await snap("end")
	check("it says that the door has to be shut", card_text().contains("Shut the door"), card_text())
	await _shut_the_door()
	await _put("pipe", LIFT, "Tape it", "tape_on")
	await wait(0.5)
	await snap("taped")
	print("        ", _card())
	if way == "pipe":
		await _use_kind("door", "lift_room", Vector3(1.85, 0, -1.36), "")
		await wait(0.6)
		await _to_the_office()
		await _hold("pull", Vector3(1.95, 0, 1.05), func() -> bool: return not _runs().is_empty(), "pull")
	else:
		await _hold("feed", LIFT, func() -> bool: return not _runs().is_empty(), "feed")
	await _heard_all()
	check("there is a cable through the wall", _runs().size() == 1 and str(_runs()[0]["way"]) == way, str(_runs()))
	check("its ends can be plugged in", (game.get("_devices") as Dictionary).has("ha_run1"))
	print("        it is ", clock())
	player.toggle_crouch()
	await wait(0.8)
	await look(DESK_AT, Vector3(1.55, 0.30, 0.05))
	await wait(0.3)
	await snap("ends_office")
	player.toggle_crouch()
	await wait(0.6)
	await look(Vector3(1.95, 0, -1.55), Vector3(1.95, 1.12, -2.29))
	await wait(0.3)
	await snap("ends_lift")


func _shut_the_door() -> void:
	if bool(play().room.call("is_door_open", "lift_room")):
		await _use_kind("door", "lift_room", Vector3(1.72, 0, -1.72), "")
		await wait(1.2)
	check("the door is shut", not bool(play().room.call("is_door_open", "lift_room")))


func _to_the_office() -> void:
	player.global_position = Vector3(0.35, 0, 1.2)
	await wait(1.6)


func _hang_the_wireless() -> void:
	await _take("ladder", Vector3(1.75, 0, 5.75), "Pick up", "ladder")
	await wait(0.5)
	await snap("ladder_in_arms")
	await _put("ladder/ceiling", Vector3(0.02, 0, -6.2), "Put the ladder", "ladder_goes_here")
	await wait(0.3)
	await snap("ladder_stands")
	await _take("air", Vector3(0.95, 0, 5.05), "Pick up")
	await wait(0.4)
	print("        ", _card())
	await _use_kind("put", "climb", Vector3(0.05, 0, -6.75), "Climb")
	check("up", await until(func() -> bool: return player.is_climbing(), 2.0))
	key(KEY_W, true)
	await wait(1.6)
	key(KEY_W, false)
	await snap("on_the_ladder")
	var spot: Interactable = spot_of("put", "air/ceiling")
	check("the place in the ceiling can be reached", spot != null)
	if spot != null:
		var to: Vector3 = spot.global_position - player.camera().global_position
		player.set("_yaw", atan2(-to.x, -to.z))
		player.set("_pitch", atan2(to.y, Vector2(to.x, to.z).length()))
		await wait(0.3)
	await _hold("air/ceiling", Vector3.INF, func() -> bool: return hands().begun.has("air"), "screws")
	await snap("air_up")
	await click_world()
	check("down again", await until(func() -> bool: return not player.is_climbing(), 4.0))
	print("        ", _card())
	await _walk_the_cable()
	check("the wireless hangs in the ceiling", str(day()["at"]["air"]) == "ceiling", str(day()["at"]))
	print("        it is ", clock())
	await look(Vector3(0.3, 0, -4.6), Vector3(0.05, 2.2, -7.9))
	await wait(0.3)
	await snap("air_with_cable")


## From the reel to the box, really walked, and the cable goes up behind.
func _walk_the_cable() -> void:
	if not bool(play().room.call("is_door_open", "lift_room")):
		play().room.call("set_door", "lift_room", true)
		await wait(1.0)
	await _take("reel", Vector3(1.70, 0, -1.35), "Take the end")
	player.global_position = Vector3(1.75, 0, -1.36)
	var points: Array[Vector3] = [Vector3(0.75, 0, -1.40), Vector3(0.30, 0, -2.6), Vector3(0.42, 0, -4.4)]
	check("walks out with it", await walk(points))
	key(KEY_W, false)
	await look(player.global_position, Vector3(1.0, 2.2, -2.6))
	await snap("cable_behind")
	points = [Vector3(0.42, 0, -5.6), Vector3(0.62, 0, -7.2)]
	check("to the box", await walk(points))
	key(KEY_W, false)
	await _put("air_end", Vector3(0.62, 0, -7.0), "Plug the cable", "air_end")
	await _heard_all()


# ---------------------------------------------------------------------------
# The boxes

func _part_boxes() -> void:
	await _enter(_case.call("there") as GameHost)
	await _heard_all()
	await _take("box", Vector3(1.25, 0, 4.75), "Pick up", "router_box")
	await wait(0.4)
	print("        ", _card())
	await _use_kind("door", "lift_room", Vector3(0.35, 0, -1.36), "")
	await wait(1.1)
	await _put("box/shelf", Vector3(1.85, 0, -1.30), "Put the router", "box_goes_here")
	check("the plug is in the hand", hands().has == "adapter")
	await wait(0.4)
	print("        ", _card())
	await snap("adapter")
	await _put("mains", Vector3(1.75, 0, -1.45), "Plug in", "mains")
	check("it stands on the shelf", str(day()["at"]["box"]) == "shelf", str(day()["at"]))
	await _heard_all()
	await look(Vector3(1.85, 0, -1.30), Vector3(1.80, 1.35, -2.2))
	await wait(0.3)
	await snap("router_up")
	await _switch_over()
	await _the_alarm()
	for i: int in 8:
		if spot_of("sit", "coffee") != null:
			break
		await _wait_on_the_bench()
	await _use_kind("sit", "coffee", Vector3(-4.42, 0, 6.9), "Sit down")
	await wait(1.7)
	await snap("coffee")
	await _heard_all()
	check("on the feet again", await until(func() -> bool: return player.can_walk and not player.is_away(), 6.0))
	print("        it is ", clock())


func _wait_on_the_bench(picture: String = "") -> void:
	await _use_kind("sit", "wait", Vector3(2.2, 0, 5.42), "Sit down")
	await wait(1.6)
	if picture != "":
		await snap(picture)
	await _heard_all()
	check("on the feet again at " + clock(), await until(func() -> bool: return player.can_walk and not player.is_away(), 8.0))


func _switch_over() -> void:
	await _take("switch", Vector3(1.25, 0, 4.95), "Pick up")
	await _put("switch/over", DESK_AT, "Put it in place", "over_here")
	await wait(1.2)
	check("whoever does it is down under the desk", player.is_crouching())
	await _put("mains", player.global_position, "Plug in")
	var left: int = (hands().call("_plugs_left") as Array).size()
	check("the plugs are to be moved, one after the other", left >= 3, str(left))
	await wait(0.8)
	await snap("plugs_before")
	for i: int in left:
		if i == 1:
			# Away from it in the middle, and back again.
			await look(Vector3(2.45, 0, 1.98), Vector3(1.47, 0.5, 0.30))
			await wait(1.0)
			check("whoever walks away from it stands up", not player.is_crouching())
			await _put("plugs", DESK_AT, "Get down under the desk")
			await wait(1.0)
			check("and is down there again", player.is_crouching())
		await _put("plugs", player.global_position, "Move the plug", "plug_%d" % i if i == 1 else "")
	check("the switch has taken the old one's place", str(day()["at"]["switch"]) == "over", str(day()["at"]))
	await _heard_all()
	await look(DESK_AT, Vector3(1.45, 0.2, 0.2))
	await snap("switch_over")
	print("        it is ", clock())


func _the_alarm() -> void:
	await _use_kind("look", "alarm_box", Vector3(2.35, 0, -1.50), "")
	await wait(0.4)
	await _heard_all()
	if not bool(day()["called"]):
		await _use_kind("look", "alarm_box", Vector3(2.35, 0, -1.50), "Call the alarm centre", "call")
		await _is_said("Good that you call before", 12.0)
	await _heard_all()
	check("the alarm centre knows", bool(day()["called"]))
	await _use_kind("look", "alarm_box", Vector3(2.45, 0, -1.55), "Put up a cable", "alarm_socket")
	check("a short cable is in the hand", hands().has == "line", prompt())
	await _put("line_end", Vector3(2.10, 0, -1.35), "Hang it", "line_end")
	check("the alarm box has its cable", str(day()["alarm"]) == "up", str(day()["alarm"]))
	await _heard_all()
	await look(Vector3(2.0, 0, -1.1), Vector3(2.7, 1.4, -2.2))
	await snap("line_up")


# ---------------------------------------------------------------------------
# The settings

func _laid(who: String = "malin") -> GameHost:
	var h: GameHost = _case.call("there", who) as GameHost
	for work: Array in [["air", "ceiling"], ["box", "shelf"], ["through", "pipe"], ["switch", "shelf"]]:
		_case.call("works", h, work[0], work[1])
	if not bool(h._sim.firm.spring.day_one["called"]):
		_case.call("moment", h, "call_alarm")
	_case.call("works", h, "alarm", "line")
	return h


func _part_settings() -> void:
	await _enter(_laid())
	await _heard_all()
	await _use_kind("door", "lift_room", Vector3(0.35, 0, -1.36), "")
	await wait(1.1)
	await look(Vector3(1.95, 0, -1.40), Vector3(1.95, 1.25, -2.2))
	await wait(0.3)
	await snap("shelf_before")
	for pair: Array in [["ha_fibre/lan", "ha_box/wan"], ["ha_box/lan1", "ha_switch/1"], ["ha_run1/lift", "ha_switch/2"], ["ha_alarm/eth0", "ha_switch/3"], ["ha_air/lan1", "ha_switch/6"]]:
		await cable(pair[0] as String, pair[1] as String)
		check("%s to %s" % pair, bool(port((pair[0] as String).get_slice("/", 0), (pair[0] as String).get_slice("/", 1))["link"]), prompt())
	await look(Vector3(1.95, 0, -1.40), Vector3(1.95, 1.25, -2.2))
	await wait(0.3)
	await snap("shelf_after")
	await cable("ha_run1/office", "ha_old/8")
	check("and to the old switch", bool(port("ha_run1", "office")["link"]))
	await look(DESK_AT, Vector3(1.5, 0.3, 0.1))
	await snap("desk_after")
	await _use_kind("router5", "ha_box", Vector3(1.85, 0, -1.30), "")
	check("the router's page is open", await until(func() -> bool: return (game.get("_router5_sheet") as Sheet).is_open, 3.0))
	await wait(0.6)
	await snap("router_page")
	var note: String = (game.get("_hud") as Hud).facts_text()
	check("the numbers of the fibre firm are on the note", note.contains("203.0.113.131") and note.contains("203.0.113.1"), note.left(400))
	await tap(KEY_ESCAPE)
	await wait(0.6)
	await tap(KEY_TAB)
	await wait(0.9)
	await snap("pad_paper")
	await click_world()
	await wait(0.7)
	await snap("pad_letter")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.6)
	check("the pad is away", not home().pad.is_read())
	await _ask_inger("show")
	await wait(0.5)
	await _heard_all()
	check("nothing is finished yet", not bool(day()["done"]))
	print("        it is ", clock(), " | ", _card())


## She goes about with her papers, so whoever wants her walks up to her where she is.
func _ask_inger(what: String) -> void:
	await until(func() -> bool: return not (home().get("_walkers") as Dictionary)["manager"].is_walking(), 25.0)
	var her: Node3D = play().people["manager"]
	await _use_kind("person", "manager", her.global_position + her.global_basis.z * 1.3, "")
	check("she listens", await until(func() -> bool: return talk().is_open, 3.0), _sees())
	await wait(0.6)
	print("        ", await hear_out())
	await snap("inger_" + what)
	for row: Node in (talk().get("_rows") as Node).get_children():
		print("        > ", (row as Button).text)
	await say(what)


# ---------------------------------------------------------------------------
# The end of it

func _part_end() -> void:
	var h: GameHost = _laid()
	_case.call("plain", h)
	print("        wrong: ", _case.call("wrong", h))
	await _enter(h)
	await _heard_all()
	var his: Node3D = play().people["electrician"]
	await _use_kind("person", "electrician", his.global_position + his.global_basis.z * 1.4, "")
	await wait(0.6)
	await hear_out()
	await say("cord")
	await _heard_all()
	await _ask_inger("show")
	await wait(0.4)
	await snap("round")
	await _heard_all()
	check("the day is done", bool(day()["done"]), str(_case.call("wrong", h)))
	print("        ", step(), " | ", _card())
	await _use_kind("leave", "", Vector3(0.05, 0, 5.6), "Open the front door") if spot_of("leave", "") != null else await _leave_by("Open the front door")
	await wait(1.4)
	await _leave_by("Drive home", "front_door")
	check("home again", await until(func() -> bool: return places().is_garage() and not bool(game.get("_day_busy")), 40.0), places().at)
	check("the pad comes up", await until(func() -> bool: return places().evening.is_held(), 8.0))
	await wait(1.0)
	await snap("evening_pad")
	for i: int in 6:
		if not places().evening.is_held():
			break
		print("        ", prompt())
		await click_world()
		await wait(0.9)
	check("and is put away", not places().evening.is_held())
	await wait(0.5)
	print("        ", step(), " | ", _card())
	await snap("evening")


func _leave_by(wanted: String, picture: String = "") -> void:
	for node: Node in get_nodes_in_group("interactable"):
		var spot := node as Interactable
		if spot.kind == "leave" and spot.is_visible_in_tree() and spot.enabled:
			await _use_kind("leave", spot.target, Vector3(spot.global_position.x, 0, 5.4), wanted, picture)
			return
	check("there is a way out", false)


# ---------------------------------------------------------------------------
# Nobody with us, and nothing looked at in January

func _part_alone() -> void:
	await _enter(_case.call("there", "") as GameHost)
	await _heard_all()
	await _take("box", Vector3(1.25, 0, 4.75), "Pick up")
	check("a thing is in the hands", hands().has == "box")
	await wait(0.4)
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("and is put back", hands().has == "")
	await _take("box", Vector3(1.25, 0, 4.75), "Pick up")
	await _put("box/office", Vector3(2.35, 0, 0.95), "Put the router", "office_shelf")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("taken down again before it had power", hands().has == "" and hands().begun.is_empty())
	check("no time has gone", clock() == "10:00", clock())
	await _pull_alone()
	# Closed in the middle of something: it stands in the hall again.
	await _take("switch", Vector3(1.25, 0, 4.95), "Pick up")
	await stop_game()
	await start_game()
	player = game.get_node("Player") as Player
	await until(func() -> bool: return not bool(game.get("_day_busy")) and not bool(game.get("_intro_up")), 30.0)
	await wait(1.0)
	check("the same place after loading", places().at == "sippbacken" and hands().has == "")
	check("the switch stands in the hall", spot_of("take", "switch") != null)
	check("and the cable is still through the wall", _runs().size() == 1)
	await _wait_on_the_bench("bench")


func _pull_alone() -> void:
	await _take("reel", Vector3(0.95, 0, 5.35), "Pick up")
	await _use_kind("door", "lift_room", Vector3(0.35, 0, -1.36), "")
	await wait(1.2)
	await _put("reel/lift", Vector3(1.75, 0, -1.15), "Put the cable down")
	await _take("reel", Vector3(1.70, 0, -1.35), "Take the end")
	await _shut_the_door()
	await _put("pipe", LIFT, "Tape it")
	await look(LIFT, spot_of("put", "feed").global_position)
	await wait(0.2)
	print("        ", prompt())
	await button(true)
	check("it catches", await until(func() -> bool: return float(hands().get("_caught")) > 0.0, 12.0))
	await wait(0.3)
	await snap("caught_alone")
	print("        ", prompt())
	check("the tape comes off when nobody lets go", await until(func() -> bool: return float(hands().get("_caught")) < 0.0, 6.0))
	await button(false)
	await wait(1.4)
	await _hold("feed", LIFT, func() -> bool: return not _runs().is_empty())
	await _heard_all()
	check("through, alone", _runs().size() == 1, str(_runs()))
	print("        it is ", clock())


# ---------------------------------------------------------------------------
# What Malin does

func _part_ours() -> void:
	await _enter(_case.call("there") as GameHost)
	await _heard_all()
	await _ask_ours("air")
	await wait(0.6)
	await say("ceiling")
	await _heard_all()
	check("she has begun", not (day()["own"] as Dictionary).is_empty(), str(day()["own"]))
	await look(Vector3(0.3, 0, -4.4), Vector3(0.05, 1.4, -7.8))
	# The player stands in the middle of the corridor and looks on: she goes round.
	check("she stands on her ladder", await until(func() -> bool: return (home().get("_their_ladder") as Node3D).visible, 40.0))
	await wait(0.6)
	await snap("malin_on_the_ladder")
	await _how_fast("the corridor")
	await _take("box", Vector3(1.25, 0, 4.75), "Pick up")
	await _use_kind("door", "lift_room", Vector3(0.35, 0, -1.36), "")
	await wait(1.1)
	await _put("box/shelf", Vector3(1.85, 0, -1.30), "Put the router")
	await _put("mains", Vector3(1.75, 0, -1.45), "Plug in")
	await _heard_all()
	print("        it is ", clock(), " ", day()["own"], " ", day()["at"])


func _ask_ours(what: String) -> void:
	await until(func() -> bool: return not (home().get("_walkers") as Dictionary)[str(day()["with"])].is_walking(), 20.0)
	var ours: Node3D = play().people[str(day()["with"])]
	await _use_kind("person", str(day()["with"]), ours.global_position + ours.global_basis.z * 1.2, "")
	check("they listen", await until(func() -> bool: return talk().is_open, 3.0), _sees())
	await wait(0.5)
	await hear_out()
	await snap("ask_ours")
	for row: Node in (talk().get("_rows") as Node).get_children():
		print("        > ", (row as Button).text)
	await say(what)


## How long the graphics card needs for a picture here, in the middle and at its worst. Only told, never judged: other work may be going on beside it.
func _how_fast(where: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var all: Array[float] = []
	for i: int in 90:
		await process_frame
		if i >= 30:
			all.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), false)
	all.sort()
	print("        GPU in %s: %.1f ms in the middle, %.1f at its worst, %s" % [where, all[all.size() / 2], all[-1], root.size])
