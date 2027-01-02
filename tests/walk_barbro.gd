extends "res://tests/walk_school.gd"
## Barbro's evening with mouse and keyboard: the card, the drive, what she says, her computer on the counter, numbers that only fit here, and then
## the setting that works in both places. Pictures as in walk_office.gd.
## Without a save it plays its own way there through the host. A save, of her evening or of one before it, can be older than she is.
##
## godot --audio-driver Dummy --path . --script res://tests/walk_barbro.gd -- <folder> 1920x1080 barbro [save.json]

const PC := "b_pc"
const ROUTER := "o_router"
const NAME_SERVER := "198.51.100.53"
const SUMMER := 126                     ## 2 June. The days from there to hers are left out
## A script error ends the walk without a word. This ends the game then too, so that no window is left open.
const AT_MOST := 480.0


func _run() -> void:
	create_timer(AT_MOST, true, false, true).timeout.connect(_out_of_time)
	await wait(0.3)
	await stop_game()
	var h: GameHost = _start()
	# After the way there: that has switches of its own.
	OutWork.forced = 1
	MillWork.forced = 1
	Errands.forced = 1
	Staff.forced = 0
	WalkIn.forced = 1
	shot_number = 1
	if h != null and SaveFile.write(h.to_save(), SAVE):
		await start_game()
		await _her_part()
		await stop_game()
	else:
		check("there is an evening to start from", false)
	_finish()


func _out_of_time() -> void:
	check("the walk comes to its end in %d seconds" % int(AT_MOST), false)
	_finish()


func _finish() -> void:
	print("WALK_BARBRO %s passed=%d failed=%d" % [mode, passed, failed])
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	WalkIn.forced = -1
	OutWork.forced = -1
	MillWork.forced = -1
	Errands.forced = -1
	Staff.forced = -1
	quit(1 if failed > 0 else 0)


# ---------------------------------------------------------------------------
# The way to her evening

## The save on the command line, or the way there through the host. Null when neither works.
func _start() -> GameHost:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var h: GameHost
	if args.size() > 3:
		h = GameHost.new(1)
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[3]))
		var loads: bool = saved is Dictionary and h.load_save(SaveFile.migrate(saved as Dictionary))
		check("the save loads", loads, args[3])
		if not loads:
			return null
		if int(h.get_state()["firm"]["day"]) < int(WalkIn.value("first_day")):
			_until_she_comes(h)
	else:
		var case: RefCounted = (load("res://tests/test_walk_in.gd") as GDScript).new()
		h = her_evening(case)
		for line: String in case.get("failures") as PackedStringArray:
			check("the way there: " + line, false)
	var state_now: Dictionary = h.get_state()
	print("        starts on ", state_now["firm"]["date"]["text"], ", at ", state_now["place"]["at"], ", step ", Guide.step(state_now))
	check("she waits at the office", WalkIn.is_there(state_now), str(state_now["firm"]["walk_in"]))
	return h if WalkIn.is_there(state_now) else null


## Wednesday 27 August, with the player in the garage and nothing else to do that evening. The firm is one from May: the days between are left out, as nothing in
## them has to do with her. `case` is a new test_walk_in.gd, and what went wrong is in its
## `failures`. The helper that writes the save for the screen players uses it too.
static func her_evening(case: RefCounted) -> GameHost:
	OutWork.forced = 1
	WalkIn.forced = 1
	# Rolf would stand in the door the evening after Micke, and she does not push in.
	MillWork.forced = 0
	Errands.forced = 0
	Staff.forced = 0
	var h: GameHost = case.call("micke_comes")
	_seat_micke(h)
	if GuideSites._is_window_new(h.get_state()):
		case.call("does", h, TalkCommand.new("gittan"))
	case.call("_reach_server", h)
	# Tomas moves during these weeks, and his new address is let in too.
	case.call("does", h, AddRuleCommand.new("router5", {"action": "allow", "proto": "tcp", "port": 22, "outside": 2, "from": "192.0.2.94", "to_ip": "192.168.1.33"}))
	_until_she_comes(h)
	for who: String in ["micke", "tomas"]:
		h._sim.firm.customers.of(who)["want"] = ""  # what they ask for is another evening's work
	case.call("equal", int(h.get_state()["firm"]["day"]), int(WalkIn.value("first_day")), "it is her evening")
	case.call("equal", bool(h.get_state()["firm"]["office"]["micke"]), true, "Micke has his chair")
	return h


## Micke stands in the office, and is spoken to until he sits down.
static func _seat_micke(h: GameHost) -> void:
	for turn: int in 8:
		if bool(h.get_state()["firm"]["office"]["micke"]):
			return
		h.submit(TalkCommand.new("micke"))
		for line: String in SiteTalk.says(h.get_state(), "micke"):
			h.submit(TalkCommand.new("micke", line))


## One evening at a time, from the garage, until the summer. A page that lies there is read, or it would go before her. Then it is the evening the school writes, which
## is the one she comes on. The school itself is left out.
static func _until_she_comes(h: GameHost) -> void:
	if str(h.get_state()["place"]["at"]) == "office" and SiteTalk.is_micke_due(h.get_state()):
		_seat_micke(h)
	if str(h.get_state()["place"]["at"]) != "garage":
		h.submit(GoCommand.new("garage"))
	while int(h.get_state()["firm"]["day"]) < SUMMER:
		if str(h.get_state()["firm"]["office"]["page"]) != "":
			h.submit(ReadPageCommand.new())
		if not bool(h.submit(EndDayCommand.new(int(h.get_state()["firm"]["day"]) + 1))["ok"]):
			return
	h._sim.firm.day = maxi(h._sim.firm.day, WalkIn.value("first_day"))
	var happened: Array[Dictionary] = [{"type": "asked_agneta", "day": h._sim.firm.day, "needs_player": true}]
	WalkIn.with_others(h._sim, happened)
	h._rest = {}


# ---------------------------------------------------------------------------
# Her evening

func _her_part() -> void:
	await until(func() -> bool: return not bool(game.get("_day_busy")), 15.0)
	await wait(1.5)
	check("the saved game goes on, and no new one", not bool(game.get("_intro_up")) and int(firm()["day"]) == int(WalkIn.value("first_day")), str(firm()["date"]["text"]))
	if bool(game.get("_intro_up")):
		await snap("a_new_game")
		return
	await _speak("garage")
	await drive_to("office")
	if place() == null or _her() == null:
		check("she is there", false, str(state()["place"]["at"]))
		return
	await _speak("office")
	await _look_at_her()
	await _to_her()
	print("PROMPT ", prompt())
	await click_world()
	await _listen("first")
	await choose(talk(), "Put it on the counter")
	await _let_go()
	check("it stands on the counter", bool(device(PC)["present"]))
	if not bool(device(PC)["present"]):
		return
	await expect_step("barbro_cable", "on our network before")
	await _speak("cable")
	await look_from(Vector3(0.75, 0, 0.95), Vector3(1.85, 0.98, 1.15), "on_the_counter")
	await look_from(Vector3(1.25, 0, 0.75), Vector3(1.80, 0.97, 1.20), "its_side")
	var hole: String = await _wire_up()
	if hole == "":
		return
	await look_from(Vector3(0.95, 0, 0.85), Vector3(1.87, 0.96, 1.05), "wired")
	await expect_step("barbro_address", "look at Network settings")
	await _speak("address")
	await _type_numbers()
	await expect_step("barbro_home", "At home she has another router")
	await _speak("home")
	await _to_her()
	await click_world()
	await _listen("and_at_home")
	await choose(talk(), "Not yet")
	await _let_go()
	await sit(PC)
	await _auto()
	check("it asks for one now", bool(device(PC)["auto"]) and bool(firm()["walk_in"]["works"]), str(device(PC)))
	await snap("asks_by_itself")
	await stand()
	await expect_step("barbro_done", "Tell her it's ready")
	await _speak("done")
	var money: int = int(firm()["money"])
	await _to_her()
	await click_world()
	await _listen("works")
	await choose(talk(), "It'll work at home too")
	await wait(0.4)
	await snap("thanks")
	await _let_go()
	check("she has paid", int(firm()["money"]) - money == int(WalkIn.value("pay")), str(int(firm()["money"]) - money))
	check("she goes", await until(func() -> bool: return _her() == null and not bool(game.get("_day_busy")), 12.0))
	await wait(0.8)
	await look_from(Vector3(0.75, 0, 0.95), Vector3(1.85, 0.98, 1.15), "counter_empty")
	check("nothing hangs from the router", str(port(ROUTER, hole.get_slice("/", 1))["peer"]) == "", hole)
	await _speak("after")
	print("END ", step())


func _her() -> Node3D:
	return place().people.get(WalkIn.WHO) as Node3D if place() != null else null


func _look_at_her() -> void:
	var her: Node3D = _her()
	await look_from(Vector3(1.30, 0, 2.95), her.global_position + Vector3(0, 0.95, 0), "from_the_door")
	await look_from(her.global_transform * Vector3(0.05, 0, 1.75), her.global_position + Vector3(0, 0.80, 0), "whole")
	await look_from(her.global_transform * Vector3(-0.15, 0, 1.15), her.global_position + Vector3(0, 1.36, 0), "face")
	await look_from(her.global_transform * Vector3(1.5, 0, 0.9), her.global_position + Vector3(0, 0.75, 0), "side")


## In front of her, with the eyes on her. It is not clicked yet.
func _to_her() -> void:
	var her: Node3D = _her()
	await look(her.global_transform * Vector3(0, 0, 1.2), her.global_position + Vector3(0, 1.05, 0))
	await wait(0.3)
	var seen: Interactable = game.call("_look_target") as Interactable
	check("she can be spoken to", seen != null and seen.kind == "person" and seen.target == WalkIn.WHO, "[%s]" % prompt())


## From her computer to a free LAN port, standing where each of them can be clicked. The port it is in, or "" when it did not go in.
func _wire_up() -> String:
	var free: Array = Guide.free_ports(state(), ROUTER, NetworkSim.WAN)
	check("the router has a LAN port free", not free.is_empty())
	if free.is_empty():
		return ""
	var hole: String = str(free[-1])
	if await use_spot("port", PC + "/eth0"):
		await use_spot("port", hole)
	var is_in: bool = await until(func() -> bool: return bool(port(PC, "eth0")["link"]), 4.0)
	check("the cable is in " + hole, is_in, prompt())
	await wait(1.0)
	return hole if is_in else ""


## Numbers that fit the router here, whatever it has been set to.
func _type_numbers() -> void:
	var gateway: String = str(device(ROUTER)["lan"]["ip"])
	await sit(PC)
	await wait(0.6)
	await snap("her_screen")
	await set_pc(PC, gateway.get_basename() + ".77", "255.255.255.0", gateway)
	await wait(0.6)
	await screen_field(PC, "dns", NAME_SERVER)
	await screen_press(PC, "Apply")
	await wait(0.8)
	check("typed in, and it works here", bool(firm()["walk_in"]["works"]), str(device(PC)))
	await console(PC, "ping stadsnat.example")
	await ping_done(PC)
	await snap("typed_and_out")
	await stand()


func _auto() -> void:
	var screen: PcScreen = (game.get("_monitors") as Dictionary)[PC].screen
	await screen_click(PC, centre_of(screen.get("_from_network") as Control))
	await wait(0.3)
	await screen_press(PC, "Apply")
	await wait(0.8)


## What she says, to its end, with a picture of the beginning and one of what can be answered.
func _listen(picture: String) -> void:
	check("the conversation is up", await until(func() -> bool: return talk().is_open, 4.0), prompt())
	await wait(0.6)
	await snap(picture)
	print("SHE SAYS ", await hear_out())
	await wait(0.5)
	await snap(picture + "_answers")


## What is still to be said, and then the way out. The button for more is always on the paper, so it cannot tell whether there is more.
func _let_go() -> void:
	await hear_out()
	if talk().is_open:
		await end_talk()


func _speak(name: String) -> void:
	await until(func() -> bool: return said() != "", 8.0)
	await until(func() -> bool: return not (game.get("_hud") as Hud).is_writing(), 25.0)
	await wait(0.2)
	await snap("say_" + name)
	print("SAID ", name, " [", step(), "]: ", said())
	await tap(KEY_F1)
	await wait(1.0)
	await until(func() -> bool: return not (game.get("_hud") as Hud).is_writing(), 25.0)
	print("F1 ", name, ": ", said())
