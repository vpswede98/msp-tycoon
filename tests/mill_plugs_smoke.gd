extends "res://tests/walk_mill.gd"
## Every plug at the sawmill comes out at the first click, wherever on it one points, and goes in again, in every state of
## both evenings: before anything is done, with either house first, and after the storm. What is printed on the cable can
## still be read right beside the plug.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/mill_plugs_smoke.gd -- <folder> 1920x1080 plugs [part of a state's name]

## Where one stands, by the house and by the shed.
const STANDS: Dictionary[String, Array] = {
	"m_saw": [Vector3(36.62, 0, -47.66), Vector3(36.35, 0, -47.95), Vector3(36.30, 0, -47.55), Vector3(36.62, 0, -48.15)],
	"m_fs": [Vector3(36.75, 0, -47.40), Vector3(36.45, 0, -47.25)],
	"m_office": [Vector3(3.85, 0, -2.10), Vector3(4.05, 0, -1.80)],
	"m_router": [Vector3(3.85, 0, -2.10), Vector3(4.05, 0, -2.35)],
	"m_fo": [Vector3(4.05, 0, -2.45)],
	"m_fibre": [Vector3(4.05, 0, -2.45)],
}
## Metres from the mouth of the socket, along the cable.
const ON_THE_PLUG: Array[float] = [0.0, 0.012, 0.024]
## A plug is 12 mm wide, and nobody aims at the very middle of it.
const BESIDE: Array[Vector2] = [Vector2.ZERO, Vector2(0.005, 0), Vector2(-0.005, 0), Vector2(0, 0.005), Vector2(0, -0.005)]


func _run() -> void:
	OutWork.forced = 1
	MillWork.forced = 1
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
	await wait(0.3)
	await stop_game()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var wanted: String = args[3] if args.size() > 3 else ""
	var states: Dictionary[String, GameHost] = _states(wanted)
	for label: String in states:
		OutWork.forced = 1
		MillWork.forced = 1
		SaveFile.write(states[label].to_save(), SAVE)
		await start_game()
		player = game.get_node("Player") as Player
		check("at the sawmill", await until(func() -> bool: return places().at == "mill" and mill_play() != null and not bool(game.get("_day_busy")), 20.0))
		await wait(0.5)
		print("== %s, step %s" % [label, game.get("_guide_step")])
		await _every_plug(label)
		await stop_game()
	print("MILL_PLUGS passed=%d failed=%d" % [passed, failed])
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func _states(wanted: String) -> Dictionary[String, GameHost]:
	var case: RefCounted = (load("res://tests/test_mill_storm.gd") as GDScript).new()
	var out: Dictionary[String, GameHost] = {}
	var make: Dictionary[String, Callable] = {
		"first evening, nothing done": func() -> GameHost: return case.call("shown_round") as GameHost,
		"first evening, the fibre set is up": func() -> GameHost: return _with_fibre(case, case.call("shown_round") as GameHost, []),
		"first evening, the fibre goes between the houses": func() -> GameHost: return _with_fibre(case, case.call("shown_round") as GameHost, [["m_fo/fibre", "m_fs/fibre"], ["m_office/6", "m_fo/lan"]]),
		"first evening, Rolf's switch": func() -> GameHost:
			var h: GameHost = case.call("shown_round") as GameHost
			case.call("half", h)
			return h,
		"after the storm, nothing done": func() -> GameHost: return _after_storm(case),
		"after the storm, the fibre set is up": func() -> GameHost: return _with_fibre(case, _after_storm(case), []),
		"after the storm, everything with fibre": func() -> GameHost: return _with_fibre(case, _after_storm(case), [["m_fo/fibre", "m_fs/fibre"], ["m_office/6", "m_fo/lan"]]),
	}
	for label: String in make:
		if wanted == "" or label.contains(wanted):
			OutWork.forced = 1
			MillWork.forced = 1
			out[label] = make[label].call() as GameHost
	for line: String in case.get("failures") as PackedStringArray:
		check("the state is made", false, line)
	return out


func _after_storm(case: RefCounted) -> GameHost:
	var h: GameHost = case.call("struck", Callable(case, "half"), ["half", "worse_lightning"]) as GameHost
	case.call("out_there", h)
	case.call("does", h, TalkCommand.new("rolf", "storm_fibre"))
	return h


func _with_fibre(case: RefCounted, h: GameHost, joins: Array) -> GameHost:
	case.call("fetch_again" if bool(h.get_state()["firm"]["mill"]["hit"]) else "fetch", h, "fibre_set")
	case.call("put_up", h, "fibre_set")
	for pair: Array in joins:
		case.call("join", h, pair[0], pair[1])
	return h


## The house a port is in, or "" for what is not at the sawmill's houses.
func _house_of(port_id: String) -> String:
	return "saw" if port_id.get_slice("/", 0) in ["m_saw", "m_fs"] else "office" if STANDS.has(port_id.get_slice("/", 0)) else ""


func _into(spot: String) -> void:
	player.global_position = Vector3(35.85, 0, -47.7) if spot == "saw" else Vector3(2.9, 0, -1.4)
	check("he is at the " + spot, await until(func() -> bool: return mill_play().spot == spot, 5.0), mill_play().spot)
	await wait(0.2)


func _every_plug(label: String) -> void:
	for spot: String in ["saw", "office"]:
		await _into(spot)
		var ports: Array[String] = []
		for id: String in STANDS:
			var view: DeviceView = (game.get("_devices") as Dictionary).get(id) as DeviceView
			if view == null or not view.is_visible_in_tree():
				continue
			for port_name: String in view.port_names:
				var port_id: String = "%s/%s" % [id, port_name]
				if _house_of(port_id) == spot and (int(game.call("_port_info", port_id).get("cable_id", -1)) != -1 or str(mill_play().call("_line_in", port_id)) != ""):
					ports.append(port_id)
		for port_id: String in ports:
			await _one_plug(label, port_id)
	if label.contains("is up"):
		await _the_old_one_into_the_new(label)


func _aim(port_id: String, out: float, beside := Vector2.ZERO) -> Vector3:
	var hand: Transform3D = (game.get("_devices") as Dictionary)[port_id.get_slice("/", 0)].call("hand", port_id.get_slice("/", 1))
	return hand.origin + hand.basis.z * out + hand.basis.x * beside.x + hand.basis.y * beside.y


func _one_plug(label: String, port_id: String) -> void:
	for from: Vector3 in STANDS[port_id.get_slice("/", 0)]:
		for out: float in ON_THE_PLUG:
			var others: PackedStringArray = []
			for beside: Vector2 in BESIDE:
				await look(from, _aim(port_id, out, beside))
				var seen: Interactable = game.call("_look_target") as Interactable
				if seen == null or seen.kind != "port" or seen.target != port_id or not prompt().begins_with("Pull the plug"):
					others.append("%s beside it: %s, %s" % [beside, seen.kind + " " + seen.target if seen != null else "nothing", prompt()])
			check("%s, %s, %.0f mm out, from %s: pulls it" % [label, port_id, out * 1000.0, from], others.is_empty(), "; ".join(others))
	await _click_port(port_id, 0.0)
	check("%s, %s: in the hand at the first click" % [label, port_id], game.get("_held") != null, (game.get("_hud") as Hud).call("spoken_text"))
	if game.get("_held") == null:
		return
	await _click_port(port_id, 0.0)
	check("%s, %s: in again at the first click" % [label, port_id], game.get("_held") == null, (game.get("_hud") as Hud).call("spoken_text"))
	if game.get("_held") != null:
		await click_world(MOUSE_BUTTON_RIGHT)
		await wait(0.4)


func _click_port(port_id: String, out: float) -> void:
	await look((STANDS[port_id.get_slice("/", 0)] as Array)[0], _aim(port_id, out))
	await click_world()
	await wait(0.4)


## As a player did it: the network cable out of the computer in the saw house and into the MC1, with nothing done in the office.
func _the_old_one_into_the_new(label: String) -> void:
	await _into("saw")
	await _click_port("m_saw/eth0", 0.012)
	check(label + ": the old plug is out", game.get("_held") != null)
	await _click_port("m_fs/lan", 0.0)
	check(label + ": and in the MC1", game.get("_held") == null and (str(mill_play().call("_line_in", "m_fs/lan")) != "" or int(game.call("_port_info", "m_fs/lan").get("cable_id", -1)) != -1), (game.get("_hud") as Hud).call("spoken_text"))
	# What is printed on the cable is read on the same cable, a hand's breadth away.
	var read: Interactable = spot_of("mark", "mark_saw")
	await look(Vector3(36.62, 0, -47.66), read.global_position)
	check(label + ": and it can be read", prompt().begins_with("Read"), prompt())
