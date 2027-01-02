extends "res://tests/walk_auction.gd"
## January 2009 with mouse and keyboard, in the real rooms: two letters, three chairs, and a price in an envelope.
##
##   godot --path . --script res://tests/walk_spring.gd -- <folder for pictures> 1920x1080 <part>
##
## letters  the two letters, the two calls, and the note in the window
## other    the shop's letter first, the game closed in the middle, the telephone at home, and no note
## table    the second place to work: Gittan's table by hand, the computer on it, its cable and its numbers; table_b is with our desk where the mirrors hung
## desks    the desk at each of its places, the note up and down again, and a no to both
## chairs   two of the three are asked in, and what they answer is written on their letters
## hired    one gets the job, and the other two are told
## nobody   none of the three, and then the one who read it later
## home     the drive there, the manager and her paper, and the tape along the corridor
## tape     the other two ways, and the tape wound in half-way
## look     everything that can be looked at, and the full pad
## people   everybody there is asked everything
## alone    nobody came along: the tape is hooked, and home by the front door
## price    the price on the pad in the garage, and the envelope; price_office is the same in the office
## rate     what a picture costs in the home, with everybody there and the pad held up
## opened   she calls, and then he does; lost is the same when it was too dear

const SPRING := "res://tests/case_spring.gd"


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 2.0
	await wait(0.3)
	await stop_game()
	SpringJob.forced = 1
	_case = (load(SPRING) as GDScript).new()
	await call("_part_" + mode)
	print("WALK_SPRING %s, passed=%d failed=%d" % [mode, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func spring() -> Dictionary:
	return firm()["spring"]


func at_desk(x: float, y: float, z: float) -> Vector3:
	return (play().room.get_node("Desk") as Node3D).to_global(Vector3(x, y, z))


func desk() -> SpringDesk:
	return (play() as OfficePlay).spring


func thing(target: String) -> Interactable:
	return spot_of("thing", target)


## Straight at something, with a click on it.
func _click_thing(kind: String, target: String, from: Vector3, wanted: String, picture: String = "") -> void:
	await _use_kind(kind, target, from, wanted, picture)


func _in_the_hand(what: String) -> void:
	check("%s is held up" % what, await until(func() -> bool: return desk().hand.is_up(), 3.0), str([desk().get("_held"), desk().get("_doing")]))
	await wait(0.45)


func _is_down() -> void:
	check("it is put back", await until(func() -> bool: return not desk().is_held(), 3.0), str([desk().get("_held"), desk().get("_doing")]))
	await wait(0.4)


## One of the letters from the desk to the eyes and back.
func _read(which: String, from: Vector3, picture: bool = true) -> void:
	await _click_thing("thing", "spring_letter_" + which, from, "Pick up")
	await _in_the_hand("the envelope from " + which)
	check("the foot says that it can be opened", prompt().begins_with("Open"), prompt())
	if picture:
		await snap("envelope_" + which)
	await click_world()
	if picture:
		for i: int in 5:
			await wait(0.26)
			await snap("opens_%s_%d" % [which, i])
	check("%s is read" % which, await until(func() -> bool: return bool(spring()["letters"][which]["read"]) and desk().hand.is_up() and str(desk().get("_doing")) == "reading", 4.0))
	await wait(0.5)
	if picture:
		await snap("letter_" + which)
	await click_world()
	await _is_down()


## The telephone is picked up, and the name is found in its display when there is more than one.
func _call_up(who: String, from: Vector3, picture: String = "") -> void:
	await _use_kind("phone", spot_phone().target, from, "Answer" if who == "" else "C")
	if page_open() is PhoneListSheet:
		if picture != "":
			await wait(0.4)
			await snap(picture)
		var row: Button = (page_open() as PhoneListSheet).row_of(who)
		check("%s is in the display" % who, row != null)
		if row != null:
			await mouse(centre_of(row))
	check("somebody answers", await until(func() -> bool: return talk().is_open, 3.0), _sees())


## In front of the bench in the garage, where the phone lies.
func _at_the_phone() -> Vector3:
	return spot_phone().global_position * Vector3(1, 0, 1) + Vector3(0, 0, 0.75)


func page_open() -> Sheet:
	return game.get("_open_sheet") as Sheet


## Everything there is to ask, and then this.
func _ask_all(but: Array, last: String) -> void:
	await wait(0.8)
	print("        ", await hear_out())
	for i: int in 8:
		var rows: Array = (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return not (row as Button).disabled and not row.is_queued_for_deletion() and not but.has(str(row.get_meta("id"))) and str(row.get_meta("id")) != "")
		if rows.is_empty() or not talk().is_open:
			break
		print("        you: %s\n        %s" % [(rows[0] as Button).text, await say(str(rows[0].get_meta("id")))])
	print("        you: %s\n        %s" % [last, await say(last)])
	if talk().is_open:
		await end_talk()


func _where_we_are(what: String) -> void:
	print("        %s: card: %s   tags: %s   step %s" % [what, _card(), mark_texts(), step()])


func spot_phone() -> Interactable:
	for node: Node in get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.kind == "phone" and item.enabled and item.is_visible_in_tree():
			return item
	return null


func _part_letters() -> void:
	await _begin(_in_office(_case.call("on", "letters") as GameHost))
	_where_we_are("the letters are here")
	_tag("open these")
	await look(at_desk(0.1, 0, 0.95), at_desk(0.1, 0.74, 0.05))
	await wait(0.5)
	await snap("desk")
	await look(at_desk(0.72, 0, 0.72), at_desk(0.80, 0.74, 0.18))
	await wait(0.4)
	await snap("two_letters")
	await _read("homes", at_desk(0.72, 0, 0.72))
	_tag("open this")
	await look(at_desk(0.72, 0, 0.72), at_desk(0.80, 0.74, 0.18))
	await wait(0.3)
	await snap("letter_lies")
	await _read("shop", at_desk(0.55, 0, 0.72))
	await look(at_desk(0.1, 0, 0.95), at_desk(0.1, 0.74, 0.05))
	await wait(0.3)
	await snap("both_read")
	_where_we_are("both are read")
	_tag("call from here")
	await _call_up("homes", at_desk(0.3, 0, 0.80), "display")
	await wait(0.6)
	await snap("on_the_phone")
	await _ask_all(["wait", "no"], "wait")
	_where_we_are("she has been called")
	await _call_up("shop", at_desk(0.3, 0, 0.80))
	await _ask_all(["wait", "no"], "wait")
	_where_we_are("both have been called")
	check("both can wait", str(spring()["letters"]["homes"]["answer"]) == "wait" and str(spring()["letters"]["shop"]["answer"]) == "wait")
	_tag("the note")
	# Read again after that, with the same hands.
	await _click_thing("thing", "spring_letter_homes", at_desk(0.72, 0, 0.72), "Read Inger")
	await _in_the_hand("her letter")
	await click_world(MOUSE_BUTTON_RIGHT)
	await _is_down()
	await _the_note("note")
	await _press("hang")
	await wait(0.6)
	await snap("carried")
	_where_we_are("the note is carried")
	_tag("hang it here")
	check("nothing else can be done with it", prompt().begins_with("Holding the note") or prompt() == "" or prompt().begins_with("Hang"), prompt())
	await click_world(MOUSE_BUTTON_RIGHT)
	await _is_down()
	check("it lies on the desk again", spot_of("thing", "spring_note") != null and str(spring()["note"]) == "")
	await _the_note()
	await _press("hang")
	await wait(0.5)
	await look(Vector3(-0.98, 0, 2.35), SpringDesk.ON_GLASS.origin)
	await wait(0.3)
	check("it can be hung there", prompt().begins_with("Hang the note here"), _sees())
	await snap("at_the_window")
	await click_world()
	await wait(1.2)
	await snap("hangs")
	check("it hangs", str(spring()["note"]) == "up" and str(spring()["stage"]) == "note", str(spring()["stage"]))
	check("the hands are free", not player.carrying and not desk().is_held())
	_where_we_are("the note hangs")
	if spring()["calls"].has("zeb"):
		await _call_up("zeb", at_desk(0.3, 0, 0.80))
		await _ask_all([], "tell")
	await _saved_here()
	check("the note hangs after a load", desk().get("_note") != null and spot_of("thing", "spring_note") != null)
	await look(Vector3(-0.98, 0, 2.30), SpringDesk.ON_GLASS.origin)
	await wait(0.4)
	await snap("hangs_after_load")


func _in_office(h: GameHost) -> GameHost:
	if str(h.get_state()["place"]["at"]) != OutWork.OFFICE:
		h.submit(GoCommand.new(OutWork.OFFICE))
	return h


## The note on the desk is read on its own paper, with the sums beside it.
func _the_note(picture: String = "") -> void:
	await _click_thing("thing", "spring_note", at_desk(-0.25, 0, 0.78), "Read the note")
	check("the note is read", await until(func() -> bool: return desk().note_sheet.is_open, 2.0))
	await _on_paper(desk().note_sheet, "the note")
	if picture != "":
		await snap(picture)


func _press(what: String) -> void:
	await wait(0.4)
	await mouse(centre_of(desk().note_sheet.get("_" + what) as Control))
	await wait(0.4)


## The player closes the game here, and opens it again.
func _saved_here() -> void:
	await stop_game()
	await start_game()
	player = game.get_node("Player") as Player
	await until(func() -> bool: return not bool(game.get("_day_busy")) and not bool(game.get("_intro_up")), 30.0)
	await wait(1.2)


## The other way round: the shop's letter first, a call in between, the game closed twice, the telephone at home, and nobody at all is asked for.
func _part_other() -> void:
	await _begin(_in_office(_case.call("on", "letters") as GameHost))
	await _read("shop", at_desk(0.55, 0, 0.72), false)
	_where_we_are("his is read")
	await _call_up("shop", at_desk(0.3, 0, 0.80), "display_one")
	await _ask_all(["wait", "no", "what"], "what")
	await _saved_here()
	_where_we_are("after a load")
	check("the letter that was read lies open", (desk().get("_read_papers") as Dictionary).has("shop") and not (desk().get("_read_papers") as Dictionary).has("homes"))
	await _call_up("shop", at_desk(0.3, 0, 0.80))
	await _ask_all(["wait", "no"], "no")
	await _read("homes", at_desk(0.72, 0, 0.72), false)
	# He has had his answer. She is called from home.
	await home_to("garage")
	_where_we_are("at home")
	var phone: Interactable = spot_phone()
	check("the telephone at home can be used for it", phone != null)
	if phone != null and await reach(phone):
		await snap("garage_phone")
		await _call_up("homes", _at_the_phone())
		await _ask_all(["wait", "no"], "wait")
	_where_we_are("she has been called from home")
	await home_to("office")
	await wait(0.8)
	await _the_note()
	await _press("skip")
	await wait(0.6)
	await snap("myself")
	_where_we_are("I go myself")
	check("nobody is asked for", str(spring()["note"]) == "none" and str(spring()["stage"]) == "before" and str(spring()["hired"]) == "nobody", str(spring()["stage"]))
	check("the note is gone", spot_of("thing", "spring_note") == null)


## The desk at the other two places in the room, the note up and down again, and a no to both of them.
func _part_desks() -> void:
	for place: String in ["mirrors", "sink", "window"]:
		if game != null:
			await stop_game()
		var h: GameHost = _in_office(_case.call("on", "letters") as GameHost)
		h._sim.firm.office.desk = place
		await _begin(h)
		await look(at_desk(0.5, 0, 0.95), at_desk(0.45, 0.74, 0.05))
		await wait(0.5)
		await snap("desk_" + place)
		await _read("homes", at_desk(0.72, 0, 0.72), false)
		await _read("shop", at_desk(0.55, 0, 0.72), false)
		if place != "window":
			continue
		await _call_up("homes", at_desk(0.3, 0, 0.80))
		await _ask_all(["wait", "no", "what", "who_else"], "no")
		await _the_note()
		await _press("hang")
		await look(Vector3(-0.98, 0, 2.35), SpringDesk.ON_GLASS.origin)
		await wait(0.3)
		await click_world()
		await wait(1.0)
		check("it hangs before he has been called", str(spring()["note"]) == "up" and str(spring()["stage"]) == "letters")
		_where_we_are("the note hangs, he has not been called")
		await _click_thing("thing", "spring_note", Vector3(-0.98, 0, 2.35), "Read the note in the window")
		await _on_paper(desk().note_sheet, "the note in the window")
		await snap("take_down")
		await _press("skip")
		await wait(0.8)
		check("it is down", str(spring()["note"]) == "none" and spot_of("thing", "spring_note") == null)
		await _call_up("shop", at_desk(0.3, 0, 0.80))
		await _ask_all(["wait", "no", "what", "today"], "no")
		check("that was all", str(spring()["stage"]) == "over", str(spring()["stage"]))
		_where_we_are("no to both")
		await snap("no_to_both")


# ---------------------------------------------------------------------------
# The second place to work

func second() -> SecondDeskPlay:
	return (play() as OfficePlay).second


## From this side of a piece, wherever it is.
func _beside(where: Vector3, away: float = 1.15) -> Vector3:
	var out: Vector3 = (Vector3(-0.1, 0, 0.0) - where) * Vector3(1, 0, 1)
	return where * Vector3(1, 0, 1) + out.normalized() * minf(away, maxf(out.length(), 0.6))


func _carries(part: String, picture: bool) -> void:
	var spot: Interactable = spot_of("table", "table_" + part)
	check("%s can be taken" % part, spot != null)
	if spot == null:
		return
	await _use_kind("table", "table_" + part, _beside(spot.global_position), "", ("waits_" + part) if picture else "")
	check("%s is carried" % part, second().is_held(), _sees())
	var there: Node3D = second().get("_root") as Node3D
	await look(there.to_global(Vector3(0.12, 0, 1.75)), there.to_global(Vector3(0, 0.25, 0)))
	await wait(0.6)
	if picture:
		await snap("carries_" + part)
		_tag("put it here")
	if part == "side_a":
		await click_world(MOUSE_BUTTON_RIGHT)
		await wait(0.7)
		check("it is back by the wall", not second().is_held() and (firm()["spring"]["desk"]["left"] as Array).has(part), _sees())
		await _use_kind("table", "table_" + part, _beside(spot.global_position))
		await look(there.to_global(Vector3(0.12, 0, 1.75)), there.to_global(Vector3(0, 0.25, 0)))
		await wait(0.4)
	check("it can go there: %s" % prompt(), prompt().begins_with("Lay") or prompt().begins_with("Put"), _sees())
	await click_world()
	await wait(1.6 if part == "bar" else 0.9)
	check("%s is in place" % part, not (firm()["spring"]["desk"]["left"] as Array).has(part) and not player.carrying, str(firm()["spring"]["desk"]))


func _part_table_b() -> void:
	await _part_table("mirrors", false)


func _part_table(first: String = "window", full: bool = true) -> void:
	var h: GameHost = _in_office(_case.call("on", "note") as GameHost)
	h._sim.firm.office.desk = first
	await _begin(h)
	await expect_step("spring_desk", "table")
	_where_we_are("in pieces")
	await look(Vector3(0.7, 0, 0.6), Vector3(-1.7, 0.4, -1.5))
	await wait(0.5)
	await snap("in_pieces")
	await look(Vector3(-0.3, 0, -0.9), Vector3(1.75, 0.3, 0.1))
	await wait(0.3)
	await snap("computer_waits")
	for part: String in ["top", "side_a", "side_b", "bar"]:
		await _carries(part, full and part != "side_b")
		_where_we_are(part)
	var there: Node3D = second().get("_root") as Node3D
	await look(there.to_global(Vector3(0.3, 0, 1.6)), there.to_global(Vector3(0, 0.4, 0)))
	await wait(0.3)
	await snap("on_its_face")
	if full:
		await _saved_here()
		there = second().get("_root") as Node3D
		check("it is as it was after a load", (firm()["spring"]["desk"]["left"] as Array).size() == 4)
	_tag("turn it over")
	await _use_kind("table", "table_turn", there.to_global(Vector3(0.2, 0, 1.55)), "Turn the table")
	await snap("turns")
	await wait(1.6)
	await snap("on_its_legs")
	for part: String in ["chair", "screen", "pc"] if full else ["pc", "screen", "chair"]:
		await _carries(part, full)
	await look(there.to_global(Vector3(0.5, 0, 1.7)), there.to_global(Vector3(0, 0.55, 0)))
	await wait(1.8)
	await snap("stands")
	await expect_step("spring_desk_wire", "cable")
	_where_we_are("it wants a cable")
	var hole: String = str(Guide.free_ports(state(), OutWork.OFFICE_ROUTER, NetworkSim.WAN)[0])
	if await use_spot("port", SecondDesk.PC + "/eth0"):
		await snap("cable_in_hand")
		await use_spot("port", hole)
	check("the cable is in", await until(func() -> bool: return bool(port(SecondDesk.PC, "eth0")["link"]), 4.0), _sees())
	await wait(1.0)
	await expect_step("spring_desk_numbers", "numbers")
	_where_we_are("it has her numbers")
	await sit(SecondDesk.PC)
	await wait(0.6)
	await snap("her_numbers")
	var screen: PcScreen = (game.get("_monitors") as Dictionary)[SecondDesk.PC].screen
	await screen_click(SecondDesk.PC, centre_of(screen.get("_from_network") as Control))
	await wait(0.3)
	await screen_press(SecondDesk.PC, "Apply")
	await wait(0.8)
	check("it works", bool(firm()["spring"]["desk"]["works"]), str(device(SecondDesk.PC)))
	await console(SecondDesk.PC, "ping stadsnat.example")
	await ping_done(SecondDesk.PC)
	await snap("it_gets_out")
	await stand()
	await wait(0.6)
	_where_we_are("done")
	await look(Vector3(1.2, 0, -1.6), Vector3(-1.0, 0.7, 1.3))
	await wait(0.4)
	await snap("two_desks")


## Somebody has begun, and it is theirs.
func _part_table_theirs() -> void:
	var h: GameHost = _case.call("on", "morning", "kent_ove") as GameHost
	h._sim.place = OutWork.OFFICE
	await _begin(h)
	var there: Node3D = second().get("_root") as Node3D
	check("Kent-Ove has put it together", str(firm()["spring"]["desk"]["by"]) == "kent_ove" and bool(firm()["spring"]["desk"]["works"]), str(firm()["spring"]["desk"]))
	await look(there.to_global(Vector3(-0.35, 0, 1.15)), there.to_global(Vector3(-0.35, 0.75, 0.1)))
	await wait(1.6)
	await snap("their_name")


# ---------------------------------------------------------------------------
# Three chairs

func chairs() -> SpringChairs:
	return desk().chairs


func _letter_of(who: String) -> Interactable:
	return spot_of("thing", SpringChairs.LETTER + who)


## Their letter from the desk to the eyes.
func _take_up(who: String) -> void:
	var spot: Interactable = _letter_of(who)
	if spot == null:
		check("the letter from %s is there" % who, false)
		return
	await look(at_desk(-0.33, 0, 0.80), _on_letter(who))
	await wait(0.2)
	check("the letter from %s: %s" % [who, prompt()], game.call("_look_target") == spot and prompt().begins_with("Read "), _sees())
	await click_world()
	await _in_the_hand("the letter from " + who)


## Where it is seen past the others that lie on it.
func _on_letter(who: String) -> Vector3:
	return (_letter_of(who).get_parent() as Node3D).to_global(Vector3(-0.075 if who in ["malin", "kent_ove"] else 0.02, 0.004, 0.04))


## In they come, both questions are asked, and then this: "" leaves it at that, and "job" gives it to them.
func _on_the_chair(who: String, last: String = "", picture: bool = true) -> void:
	await _take_up(who)
	if picture:
		await snap("reads_" + who)
	check("the foot asks them in", prompt().begins_with("Ask "), prompt())
	await click_world()
	check("%s sits there" % who, await until(func() -> bool: return talk().is_open, 9.0), _sees())
	await wait(1.0)
	if picture:
		await snap("sits_" + who)
	print("        %s: %s" % [who, await hear_out()])
	for i: int in 2:
		var rows: Array = (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return not row.is_queued_for_deletion() and not (row as Button).disabled and not str(row.get_meta("id")) in ["", "job"])
		if rows.is_empty():
			break
		print("        you: %s\n        %s" % [(rows[0] as Button).text, await say(str(rows[0].get_meta("id")))])
	check("two questions and no third", (firm()["staff"]["met"][who] as Array).size() == 2 and (firm()["staff"]["questions"].get(who, []) as Array).is_empty(), str(firm()["staff"]["met"]))
	if picture:
		await snap("asked_" + who)
	if last == "":
		await end_talk()
		check("%s goes out again" % who, await until(func() -> bool: return chairs().get("_sitter") == null and not bool(game.get("_day_busy")), 9.0))
		await wait(0.6)
		return
	await say("job")
	await until(func() -> bool: return talk().is_open and str(places().talks.answer) != "", 3.0)
	await wait(0.8)
	print("        %s: %s" % [who, await hear_out()])
	if picture:
		await snap("sure_" + who)


func _give_it() -> void:
	print("        you: yes\n        ", await say("yes"))
	await wait(0.4)
	await snap("said_yes")


## The others come in and are told, one after the other.
func _others_are_told(how_many: int) -> void:
	for i: int in how_many:
		check("the others hear it too", await until(func() -> bool: return talk().is_open and places().talks.who.begins_with("told_"), 9.0), places().talks.who)
		await wait(0.9)
		await snap("told_%d" % i)
		print("        %s: %s" % [places().talks.who, await hear_out()])
		await end_talk()
		await wait(0.3)
	check("and they go", await until(func() -> bool: return (chairs().get("_standing") as Dictionary).is_empty() and not bool(game.get("_day_busy")), 9.0))
	await wait(1.0)


func _part_chairs() -> void:
	await _begin(_in_office(_case.call("on", "chairs") as GameHost))
	_where_we_are("they are here")
	_tag("read these")
	await look(at_desk(0.0, 0, 0.98), at_desk(-0.32, 0.74, 0.0))
	await wait(0.5)
	await snap("their_letters")
	await _on_the_chair("dragan")
	_where_we_are("one has been asked")
	# What was asked stands on the letter.
	await _take_up("dragan")
	await snap("answers_dragan")
	await click_world(MOUSE_BUTTON_RIGHT)
	await _is_down()
	await _on_the_chair("kent_ove")
	_where_we_are("two have been asked")


func _part_hired() -> void:
	await _begin(_in_office(_case.call("on", "chairs") as GameHost))
	await _on_the_chair("malin", "job")
	await say("wait")
	await wait(1.2)
	check("nobody is employed by thinking", str(firm()["staff"]["hired"]) == "" and talk().is_open)
	await hear_out()
	await say("job")
	await wait(1.2)
	await _give_it()
	check("malin works here", str(firm()["staff"]["hired"]) == "malin", str(firm()["staff"]["hired"]))
	await end_talk()
	await _others_are_told(2)
	_where_we_are("she has the job")
	await snap("stays")
	check("she can be talked to", play().people.has("malin"))
	await reach(play().get("_talk_spots")["malin"] as Interactable)
	await click_world()
	check("and answers", await until(func() -> bool: return talk().is_open, 3.0), _sees())
	await wait(0.5)
	print("        malin: ", await hear_out())
	await end_talk()
	check("the letters are gone", _letter_of("malin") == null)
	await _saved_here()
	await snap("after_load")
	check("she sits there after a load", play().people.has("malin"))


## Nobody of the three, and then the one who read it later.
func _part_nobody() -> void:
	await _begin(_in_office(_case.call("on", "chairs") as GameHost))
	await _on_the_chair("malin", "", false)
	await _saved_here()
	check("what was asked is still asked", (firm()["staff"]["met"]["malin"] as Array).size() == 2)
	_where_we_are("after a load")
	await _click_thing("thing", "spring_note", Vector3(-0.98, 0, 2.35), "Read the note in the window")
	await _on_paper(desk().note_sheet, "the note while they wait")
	await snap("none_of_them")
	await _press("hang")
	await _others_are_told(3)
	_where_we_are("none of them")
	check("the note stays", str(spring()["stage"]) == "note" and int(spring()["turn"]) == 2, str(spring()["stage"]))
	await stop_game()
	var h: GameHost = _case.call("on", "chairs") as GameHost
	h.submit(HireCommand.new("nobody"))
	_case.call("until", h, "chairs")
	await _begin(_in_office(h))
	_tag("read this")
	_where_we_are("Marita is here")
	await _on_the_chair("marita")
	_where_we_are("she has been asked")
	await _click_thing("thing", "spring_note", Vector3(-0.98, 0, 2.35), "Read the note in the window")
	await _press("skip")
	await _others_are_told(1)
	check("I go myself", str(spring()["hired"]) == "nobody" and str(spring()["stage"]) == "before", str(spring()["stage"]))


# ---------------------------------------------------------------------------
# The home

func home() -> HomePlay:
	return play() as HomePlay


func _to_the_home(who: String = "malin") -> void:
	await _begin(_case.call("on", "morning", who) as GameHost)
	_where_we_are("that morning")
	await snap("morning")
	await drive("home", Vector3(0.0, 0, 2.2))
	await wait(0.8)
	await snap("comes_in")
	_where_we_are("there")


## Straight into the room: the drive has a part of its own.
func _there(who: String = "malin") -> void:
	await _begin(_case.call("on", "looking", who) as GameHost)
	check("in the home", home() != null)
	await until(func() -> bool: return home() != null and (home().get("_paths") as RoomPaths).is_ready, 12.0)


func _written() -> Array:
	return home().get("_notes") as Array


func _pad_is_away() -> void:
	await until(func() -> bool: return home().pad.state == HomePad.Is.AWAY, 9.0)


func _part_home() -> void:
	await _to_the_home()
	_tag("Inger")
	await until(func() -> bool: return (home().get("_paths") as RoomPaths).is_ready, 12.0)
	await reach(home().get("_talk_spots")["manager"] as Interactable)
	await click_world()
	check("she talks", await until(func() -> bool: return talk().is_open, 3.0), _sees())
	await wait(0.8)
	await snap("manager")
	print("        Inger: ", await hear_out())
	for id: String in ["off", "alarm"]:
		print("        you, %s: %s" % [id, await say(id)])
	check("her minutes go", int(spring()["home"]["minutes_left"]) == 7, str(spring()["home"]["minutes_left"]))
	await end_talk()
	check("her paper is held up", await until(func() -> bool: return home().pad.is_up(), 4.0))
	await wait(0.5)
	await snap("her_paper")
	await click_world()
	await wait(0.6)
	await snap("pad_turned")
	await click_world(MOUSE_BUTTON_RIGHT)
	await _pad_is_away()
	await wait(3.0)
	await snap("she_walks")
	await _tape_between("ceiling_lift", "ceiling_corridor", "wall_to_corridor", true)


## The one end here, the walk there with the reel, and what it says.
func _tape_between(a: String, b: String, picture: String, is_first: bool = false) -> void:
	var before: int = _written().size()
	await _door_open_for(a)
	await reach(spot_of("measure", a))
	check("the tape begins here: " + prompt(), prompt().begins_with("Give ") or prompt().begins_with("Hook "), prompt())
	await click_world()
	check("the reel is in the hand", await until(func() -> bool: return home().tape.is_out(), 2.0))
	await wait(1.6)
	await snap(picture + "_out")
	await _door_open_for(b)
	await reach(spot_of("measure", b))
	await wait(1.4)
	await snap(picture + "_hangs")
	check("it can be read here: " + prompt(), prompt().begins_with("Measure to here"), prompt())
	await click_world()
	check("it is read", await until(func() -> bool: return home().tape.is_read(), 2.0), _spoken())
	await wait(1.3)
	await snap(picture + "_reads")
	print("        ", _spoken())
	await click_world()
	check("and is seen to be written down", await until(func() -> bool: return home().pad.state == HomePad.Is.NOTING, 1.0))
	for i: int in 3 if is_first else 0:
		await wait(0.45)
		await snap(picture + "_writes_%d" % i)
	check("it stands on the pad", _written().size() > before, str(_written()))
	await _pad_is_away()
	check("the hands are free", not home().tape.is_held())


func _door_open_for(spot: String) -> void:
	var which: String = "lift_room" if spot.ends_with("_lift") else "office" if spot.ends_with("_office") else ""
	if which != "" and not bool(home().room.call("is_door_open", which)):
		home().room.call("set_door", which, true)
		await wait(1.2)


func _part_tape() -> void:
	await _there("kent_ove")
	await _tape_between("ceiling_lift", "ceiling_office", "wall")
	await _tape_between("floor_office", "floor_lift", "floor")
	# Let go of in the middle, and taken up again.
	await reach(spot_of("measure", "ceiling_corridor"))
	await click_world()
	await wait(1.0)
	await reach(home().get("_talk_spots")["electrician"] as Interactable)
	check("he is not talked to with a reel in the hand", prompt().begins_with("Holding the tape"), prompt())
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(1.0)
	check("it is wound in", not home().tape.is_held() and home().tape.state == HomeTape.Is.AWAY)


## Nobody came along: everything with two ends is hooked, and all of it is done from the front door and home again.
func _part_alone() -> void:
	await _there("nobody")
	check("nobody came along", str(spring()["goes"]) == "")
	await _tape_between("ceiling_lift", "radio_top", "day")
	await look(Vector3(0.0, 0, 4.4), Vector3(0.0, 1.3, 8.0))
	await _out_of_the_door()


func _out_of_the_door() -> void:
	var spot: Interactable = _way_out()
	await reach(spot)
	check("the front door is shut", prompt().begins_with("Open the front door"), prompt())
	await click_world()
	await wait(1.4)
	await reach(spot)
	await snap("way_home")
	check("and then it leads to our office", prompt().begins_with("Drive to our office"), prompt())
	await click_world()
	if not bool((spring()["home"] as Dictionary).get("paper", {}) != {}):
		await wait(0.6)
		print("        ", _spoken())
		await snap("she_stops_me")
		await reach(spot)
		await click_world()
	check("in our office", await until(func() -> bool: return places().at == "office" and not bool(game.get("_day_busy")), 40.0), places().at)
	await wait(1.4)
	print("        ", _spoken())
	_where_we_are("home again")
	await snap("home_again")


func _way_out() -> Interactable:
	for node: Node in get_nodes_in_group("interactable"):
		if (node as Interactable).kind == "leave" and (node as Interactable).is_visible_in_tree():
			return node as Interactable
	return null


## Everything that can be looked at, everybody who can be talked to, and what stands on the pad after that.
func _part_look() -> void:
	await _there("dragan")
	for which: String in ["lift_room", "office", "kitchen"]:
		home().room.call("set_door", which, true)
	await wait(1.5)
	var spots: Array[Interactable] = []
	for node: Node in get_nodes_in_group("interactable"):
		if (node as Interactable).kind == "look" and (node as Interactable).is_visible_in_tree():
			spots.append(node as Interactable)
	print("        %d things to look at" % spots.size())
	var done: Dictionary = {}
	for spot: Interactable in spots:
		if done.has(spot.target) or not await _reach_quietly(spot):
			continue
		done[spot.target] = true
		var asks: String = prompt()
		await click_world()
		await wait(0.25)
		print("        %-16s %-30s %s" % [spot.target, asks, _spoken()])
		check("%s says something" % spot.target, _spoken().length() > 8)
		if spot.target in ["keyboard_note", "wall_concrete", "pipe_through", "ha_fibre"]:
			await wait(0.9)
			await snap("look_" + spot.target)
	for which: String in ["ha_office", "ha_medicine", "ha_day"]:
		if await reach(spot_of("pc", which)):
			await click_world()
			await wait(0.3)
			check("the computer says something: " + _spoken(), _spoken() == home().say("computers." + which))
	# What is under a desk or behind something has only a few places it can be seen from.
	for spot: Interactable in spots:
		if not done.has(spot.target) and await _reach_from_anywhere(spot):
			done[spot.target] = true
			await click_world()
			await wait(0.3)
			print("        %-16s %-30s %s" % [spot.target, prompt(), _spoken()])
			check("%s says something" % spot.target, _spoken().length() > 8)
			if spot.target in ["outlet_1", "ha_old"]:
				await snap("look_" + spot.target)
	var missed: Array = spots.map(func(spot: Interactable) -> String: return spot.target).filter(func(target: String) -> bool: return not done.has(target))
	check("everything has been looked at", missed.is_empty(), str(missed))
	await wait(1.0)
	await tap(KEY_TAB)
	await wait(0.8)
	await snap("pad_full")
	for i: int in home().pad.page_count() - 1:
		await click_world()
		await wait(0.7)
		await snap("pad_page_%d" % (i + 2))
	await tap(KEY_TAB)
	await _pad_is_away()


## On their feet, and then crouching, as one does to see under a desk.
func _reach_from_anywhere(spot: Interactable) -> bool:
	if await _reach_with_eyes_at(spot, 1.62):
		return true
	await tap(KEY_C)
	await wait(0.6)
	var got: bool = await _reach_with_eyes_at(spot, 0.95)
	if got:
		print("        crouching: ", prompt())
		await click_world()
		await wait(0.2)
	await tap(KEY_C)
	await wait(0.6)
	return got


func _reach_with_eyes_at(spot: Interactable, eyes: float) -> bool:
	var at: Vector3 = spot.global_position
	for i: int in 23 * 23:
		var here := Vector3(at.x + float(i % 23 - 11) * 0.18, 0, at.z + float(i / 23 - 11) * 0.18)
		if (here + Vector3(0, eyes, 0)).distance_to(at) < spot.reach and _is_floor(here):
			await look(here, at)
			if game.call("_look_target") == spot and prompt() != "":
				return true
	return false


## The dearest views that the artist measured. Alone on the graphics card, or the figures are not worth much.
func _part_rate() -> void:
	await _there("kent_ove")
	home().room.call("set_door", "lift_room", true)
	var views: Dictionary = {"lift_room": [Vector3(0.70, 0, -1.32), Vector3(2.9, 1.15, -1.45)], "office": [Vector3(2.45, 0, 1.98), Vector3(1.95, 0.85, 0.2)],
			"hall": [Vector3(2.75, 0, 6.10), Vector3(-0.60, 1.10, 2.4)], "corridor": [Vector3(0.05, 0, 5.75), Vector3(0.0, 1.3, -10.0)]}
	for view: String in views:
		await look(views[view][0], views[view][1])
		await wait(1.0)
		await _picture_costs(view)
	await tap(KEY_TAB)
	await wait(1.0)
	await _picture_costs("corridor, pad up")


func _picture_costs(view: String) -> void:
	var viewport: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await wait(0.5)
	var each: Array[float] = []
	for i: int in 120:
		await process_frame
		each.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	each.sort()
	print("RATE %s %s  graphics card %.2f ms in the middle, %.2f the best" % [view, root.size, each[60], each[0]])


## From this side of its wall or the other: some of them can be looked at from two rooms, and one is enough.
func _reach_quietly(spot: Interactable) -> bool:
	for far: float in [0.75, 1.0, 1.3, 1.6, 1.9]:
		for turn: int in 16:
			var here := Vector3(spot.global_position.x, 0, spot.global_position.z) + Vector3.FORWARD.rotated(Vector3.UP, TAU * float(turn) / 16.0) * far
			if _is_floor(here) and not _is_in_the_way(here, spot.global_position, 0.0):
				await look(here, spot.global_position)
				if game.call("_look_target") == spot and prompt() != "":
					return true
	return false


## What stands at the foot of the view, and otherwise what somebody says.
func _spoken() -> String:
	var hud: Hud = game.get("_hud") as Hud
	return (hud.get("_line_label") as Label).text if (hud.get("_line") as Control).visible else super()


func _part_people() -> void:
	await _there("kent_ove")
	for who: String in ["kent_ove", "nurse", "electrician", "aunt", "manager"]:
		var spot: Interactable = home().get("_talk_spots")[who] as Interactable
		await _door_open_for("x_kitchen")
		if who == "nurse":
			home().room.call("set_door", "kitchen", true)
			await wait(1.0)
		if not await reach(spot):
			continue
		await click_world()
		await wait(0.9)
		await snap("with_" + who)
		if not talk().is_open:
			print("        %s: %s" % [who, _spoken()])
			check("%s answers" % who, _spoken().length() > 5)
			continue
		print("        %s: %s" % [who, await hear_out()])
		for i: int in 8:
			var rows: Array = (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return not (row as Button).disabled and not row.is_queued_for_deletion() and str(row.get_meta("id")) != "")
			if rows.is_empty() or not talk().is_open:
				break
			print("        you: %s\n        %s" % [(rows[0] as Button).text, await say(str(rows[0].get_meta("id")))])
		if talk().is_open:
			await end_talk()
		await wait(0.5)
		await click_world(MOUSE_BUTTON_RIGHT)
		await _pad_is_away()
	check("she has gone her way", await until(func() -> bool: return bool(home().get("_is_leaving")), 8.0))
	await reach(spot_of("bird", "bird"))
	await click_world()
	await wait(0.3)
	await snap("bird")
	print("        ", _spoken())


# ---------------------------------------------------------------------------
# The price

func price() -> PriceSheet:
	return places().price.sheet


func _write_figure(line: String, number: String) -> void:
	await mouse(centre_of(price().field(line)))
	await type(number)
	await tap(KEY_ENTER)
	await wait(0.4)


func _part_price() -> void:
	var h: GameHost = _case.call("on", "looking", "malin") as GameHost
	for spot: String in ["wall_concrete", "pipe_through", "keyboard_note", "ha_lift", "floor_times", "ha_old"]:
		h.submit(LookAtHomeCommand.new(spot))
	h.submit(MeasureHomeCommand.new("ceiling_lift", "ceiling_office"))
	h.submit(LeaveHomeCommand.new())
	await _begin(h)
	_where_we_are("home with the pad")
	await _part_price_at("garage")


func _part_price_office() -> void:
	var h: GameHost = _case.call("on", "pad", "malin") as GameHost
	await _begin(_in_office(h))
	_where_we_are("the pad in the office")
	await _part_price_at("office")


func _part_price_at(where: String) -> void:
	_tag("write the price here")
	await use_spot("thing", SpringPad.PAD, "lies_there")
	check("the pad is opened", await until(func() -> bool: return price().is_open, 2.0))
	await wait(0.6)
	await _on_paper(price(), "the pad")
	var seen: Array = []
	for i: int in 12:
		if seen.has(price().page_of()):
			break
		seen.append(price().page_of())
		await snap("page_" + price().page_of())
		for line: String in {"hours": "27", "boxes": "6400", "driving": "900", "month": "7500", "once": "14000", "monthly": "8000"}:
			var field: LineEdit = price().field(line)
			if field != null and field.is_visible_in_tree():
				await _write_figure(line, {"hours": "27", "boxes": "6400", "driving": "900", "month": "7500", "once": "14000", "monthly": "8000"}[line])
		for id: String in ["day", "same", "alarm", "one"]:
			var tick: Button = price().tick_button(id)
			if tick != null and tick.is_visible_in_tree() and not (spring()["envelope"]["says"] as Array).has(id):
				await mouse(centre_of(tick))
				await wait(0.3)
		await snap("page_%s_written" % price().page_of())
		if price().next_button().visible:
			await mouse(centre_of(price().next_button()))
			await wait(0.6)
	print("        pages: ", seen)
	check("both figures are written", int(spring()["envelope"]["once"]) == 14000 and int(spring()["envelope"]["monthly"]) == 8000, str(spring()["envelope"]))
	check("and all her four", (spring()["envelope"]["says"] as Array).size() == 4, str(spring()["envelope"]["says"]))
	check("it can be put in", price().put_in_button().is_visible_in_tree())
	await mouse(centre_of(price().put_in_button()))
	await wait(0.9)
	await snap("open_envelope")
	check("it is in the hands", places().price.is_held() and prompt().begins_with("Lick"), prompt())
	# Down with it, still open, and up again.
	await click_world(MOUSE_BUTTON_RIGHT)
	check("it lies there, still open", await until(func() -> bool: return not places().price.is_held(), 3.0) and str(spring()["stage"]) == "pad")
	await wait(0.4)
	_tag("shut the envelope")
	await use_spot("thing", SpringPad.ENVELOPE)
	await wait(0.9)
	await click_world()
	for i: int in 5:
		await wait(0.45)
		await snap("shuts_%d" % i)
	check("it is shut", await until(func() -> bool: return str(spring()["stage"]) == "sent" and not places().price.is_held(), 6.0), str(spring()["stage"]))
	await wait(0.6)
	await snap("shut")
	print("        ", _spoken())
	_where_we_are("the envelope is shut")
	await use_spot("thing", SpringPad.ENVELOPE)
	print("        ", _spoken())
	check("nobody opens it again", not price().is_open and not places().price.is_held())
	if where == "garage":
		await _saved_here()
		await look(Vector3(-0.2, 0, -1.6), Vector3(-0.2, 0.9, -2.5))
		await wait(0.4)
		await snap("lies_shut_after_load")


# ---------------------------------------------------------------------------
# Opened

func _part_opened() -> void:
	await _begin(_case.call("on", "answer", "malin") as GameHost)
	_where_we_are("she calls")
	await wait(1.0)
	await snap("rings")
	await _call_up("", _at_the_phone())
	await wait(1.0)
	await snap("she_says")
	print("        Inger: ", await hear_out())
	await end_talk()
	await wait(1.0)
	_where_we_are("she has said it")
	check("we have won", str(spring()["envelope"]["result"]).begins_with("won"), str(spring()["envelope"]["result"]))
	check("now the other one", str(spring()["stage"]) == "shop", str(spring()["stage"]))
	await until(func() -> bool: return spot_phone() != null, 12.0)
	await _call_up("", _at_the_phone())
	await wait(1.0)
	print("        Lagerlund: ", await hear_out())
	await snap("lagerlund")
	print("        you: april\n        ", await say("april"))
	await end_talk()
	await wait(1.0)
	check("that was January", str(spring()["stage"]) == "over", str(spring()["stage"]))
	_where_we_are("after January")


## Dearer than the others, and one of her four is missing on the paper.
func _part_lost() -> void:
	var h: GameHost = _case.call("on", "pad", "malin") as GameHost
	_case.call("price", h, 40000, 16000, ["day", "same", "one"])
	_case.call("until", h, "answer")
	await _begin(h)
	await _call_up("", _at_the_phone())
	await wait(1.0)
	print("        Inger: ", await hear_out())
	await snap("lost")
	await end_talk()
	check("we have lost", str(spring()["envelope"]["result"]).begins_with("lost"), str(spring()["envelope"]["result"]))
	await until(func() -> bool: return spot_phone() != null, 12.0)
	await _call_up("", _at_the_phone())
	await wait(1.0)
	print("        Lagerlund: ", await hear_out())
	print("        you: first\n        ", await say("first"))
	await end_talk()
	await wait(1.0)
	check("he gets us first", str(spring()["first"]) == "shop" and str(spring()["stage"]) == "over", str(spring()["first"]))
	_where_we_are("the shop first")
