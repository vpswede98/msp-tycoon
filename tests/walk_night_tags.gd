extends "res://tests/walk_care_fix.gd"
## The night at the clinic, when the reception PC is in order and the treatment room PC is clean and has no update: the tag in the room stands on what
## the card names, and the X-ray arm is in nobody's way there.
##
##   godot --path . --script res://tests/walk_night_tags.gd -- <folder for pictures> 1920x1080 <treat|cupboard|lamps|wall>
##
## treat      its cable is out at its own back. Both sockets have a tag, the plug is taken from the door side and from along the desk, and put back
## cupboard   its cable is out at the switch: the shut door has the tag, and then the sockets behind it
## lamps      both still have it, and both are plugged in again: now it is the lamps that are to be looked at

const TREAT := "k_treat"
const DOOR_SIDE := Vector3(0.33, 0, -2.45)
const ALONG_THE_DESK := Vector3(-0.12, 0, -2.85)
const IN_THE_DOOR := Vector3(0.30, 0, -1.55)
const AT_THE_SWITCH := Vector3(1.40, 0, -2.45)


func _run() -> void:
	await wait(0.3)
	await stop_game()
	var story: RefCounted = (load("res://tests/case_care_c2.gd") as GDScript).new()
	var h: GameHost = story.call("at", "night") as GameHost
	var treat_pc: NetworkSim.SimDevice = h._sim.dev(TREAT)
	treat_pc.patch = 0
	treat_pc.guard = {"on": false, "open": []}
	story.call("called_out", h)
	check("both have it", h._sim.dev("k_rec").ill and treat_pc.ill)
	story.call("unplug", h, "k_rec/eth0")
	story.call("unplug", h, "k_switch/4" if mode == "cupboard" else TREAT + "/eth0")
	h.submit(NoteSeenCommand.new("night_screen"))
	h.submit(NoteSeenCommand.new("night_held"))
	if mode == "lamps":
		story.call("cable", h, TREAT + "/eth0", "k_panel/r1")
		story.call("cable", h, "k_rec/eth0", "k_desk/2")
	else:
		for id: String in ["k_rec", TREAT]:
			check("%s is installed again" % id, bool(h.submit(WipePcCommand.new(id))["ok"]))
		h._sim.dev("k_rec").patch = 2
		h._sim.dev("k_rec").guard = {"on": true, "open": [{"proto": "tcp", "port": JOURNAL, "from": "near"}]}
		story.call("cable", h, "k_rec/eth0", "k_desk/2")
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.5)
	await call("_" + mode)
	print("WALK_NIGHT_TAGS %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


## The tags in the room as they are now: [[text, [what it is on]]].
func _tags() -> Array:
	return (game.get("_steps") as StepView).marks_now().map(func(mark: Dictionary) -> Array: return [str(mark["text"]), mark.get("targets", [])])


func _card() -> String:
	return str(GuideCareC2.texts(state(), step())["task"])


func _tags_are(label: String, wanted: Array) -> void:
	await wait(0.4)
	check("%s: the card says '%s' and the tags are right" % [label, _card()], _tags() == wanted, str(_tags()))


## Points at the socket from here and takes what is in it, or the end of a new cable.
func _aim_at_socket(from: Vector3, label: String) -> bool:
	await look(from, (game.get("_devices") as Dictionary)[TREAT].call("hand", "eth0").origin)
	await wait(0.4)
	var at: Interactable = game.call("_look_target") as Interactable
	var is_socket: bool = at != null and at.kind == "port" and at.target == TREAT + "/eth0"
	check("the socket can be pointed at %s" % label, is_socket, "%s, %s" % [prompt(), at.target if at != null else "nothing"])
	return is_socket


func _treat() -> void:
	check("it is about the treatment room PC", step() == "night_clean" and _card().contains("treatment room PC"), "%s: %s" % [step(), _card()])
	await look(IN_THE_DOOR, Vector3(0.45, 1.15, -3.42))
	await _tags_are("with its cable out", [["1  start here, at the back", [TREAT + "/eth0"]], ["2  then here", ["k_panel/r1"]]])
	await snap("from_the_door")
	await _aim_at_socket(ALONG_THE_DESK, "from along the desk")
	await snap("along_the_desk")
	await _aim_at_socket(DOOR_SIDE, "from the door side")
	await snap("door_side")
	await click_world()
	await wait(0.6)
	check("a plug is in the hand", game.get("_held") != null, prompt())
	await _tags_are("with the plug in the hand", [["plug it in here", ["k_panel/r1"]]])
	await snap("in_the_hand")
	await look(Vector3(0.12, 0, -2.75), (game.get("_devices") as Dictionary)["k_panel"].call("hand", "r1").origin)
	await click_world()
	check("it goes into the wall", await until(func() -> bool: return str(port(TREAT, "eth0")["peer"]) == "k_panel/r1", 6.0), prompt())
	await look(DOOR_SIDE, Vector3(0.45, 1.15, -3.42))
	await _tags_are("with the cable in", [["look at this", [TREAT]]])
	await snap("on_the_computer")
	# As it hangs there in the light.
	((play().room as Node).get("night") as ClinicNight).set_room_lights(true)
	await look(Vector3(-0.55, 0, -2.55), Vector3(0.70, 1.50, -2.40))
	await wait(2.5)
	await snap("arm_from_the_chair")
	await look(IN_THE_DOOR, Vector3(0.55, 1.35, -3.00))
	await wait(1.0)
	await snap("arm_from_the_door")


## What the tag on the first thing says to whoever sees it now, from the outside of a wall or not.
func _tag_says() -> String:
	var marks: Array = (game.get("_marks") as GuideMarks).get("_marks")
	if marks.is_empty():
		return ""
	return "that way" if str((marks[0] as Node3D).get_meta("shown", "")) == "Far" else str(_tags()[0][0])


## The tag stands on the computer in the treatment room. From the other rooms it lies on a bare wall, and then it says which way.
func _wall() -> void:
	for one: Array in [["the_reception", Vector3(-1.2, 0, 2.2), "that way"], ["the_passage", Vector3(1.40, 0, 0.45), "that way"], ["the_doorway", IN_THE_DOOR, "1  start here, at the back"], ["the_chair", Vector3(-0.55, 0, -2.55), "1  start here, at the back"]]:
		await look(one[1], Vector3(0.45, 1.15, -3.42))
		await wait(1.0)
		check("from %s it says '%s'" % [one[0], one[2]], _tag_says() == one[2], _tag_says())
		var shown: int = (game.get("_marks") as GuideMarks).each_on_screen(player.camera()).size()
		check("and it says so once", shown == (1 if one[2] == "that way" else 2), str(shown))
		await snap(one[0])


func _cupboard() -> void:
	check("it is about the treatment room PC", step() == "night_clean" and _card().contains("treatment room PC"), "%s: %s" % [step(), _card()])
	(play().room as Node).call("set_door", "cupboard", false, true)
	await look(Vector3(1.40, 0, -1.30), Vector3(1.40, 1.30, -2.50))
	await _tags_are("with the cupboard shut", [["open the cupboard", ["cupboard"]]])
	await snap("cupboard_shut")
	await use_spot("door", "cupboard")
	await wait(1.2)
	await look(AT_THE_SWITCH, (game.get("_devices") as Dictionary)["k_switch"].call("hand", "4").origin)
	await wait(0.8)
	await _tags_are("with the cupboard open", [["1  start here", ["k_panel/c1"]], ["2  then here", ["k_switch/4"]]])
	await snap("cupboard_open")


func _lamps() -> void:
	check("it has begun again", step() == "night_again", step())
	(play().room as Node).call("set_door", "cupboard", false, true)
	await look(Vector3(1.40, 0, -1.30), Vector3(1.40, 1.30, -2.50))
	await _tags_are("with the cupboard shut", [["open the cupboard", ["cupboard"]]])
	await use_spot("door", "cupboard")
	await wait(1.2)
	await look(AT_THE_SWITCH, (game.get("_devices") as Dictionary)["k_switch"].call("hand", "4").origin)
	await wait(0.8)
	await _tags_are("with the cupboard open", [["look at the lamps", ["k_switch"]]])
	await snap("lamps")
