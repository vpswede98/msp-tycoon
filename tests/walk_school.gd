extends "res://tests/walk_mill.gd"
## Plays the errands, the school and the one who is sent there in the real rooms, with mouse and keyboard, from the three papers on the
## hooks to the paid bill.
##
##   godot --path . --script res://tests/walk_school.gd -- <folder for pictures> 1920x1080 kent_ove [write_paper]
##
## With a step as the fourth word everything before it has been done already.
##
## kent_ove, malin, dragan   somebody is hired and gets a paper. Malin's says too little, Dragan is not announced, so both ring
## kent_rings                Kent-Ove's paper says neither where the page is nor what to change, so he rings, and is told both on the telephone
## marita                    everybody has been turned down once, the note goes up again, and somebody new writes. Starts at hang_note
## alone                     the game as it is: nobody can be hired, the player says when and does it in a lesson
## nobody                    the same with the note in the window put away: the player says when and does it in a lesson
## tries                     what is refused the first evening, and every control at the school and in the office that the story does not need
##
## At every step the thing the guide points at is clicked. Everything that is written anywhere is looked through for names that only the
## game knows, and for text outside its paper.

const PAPERS: Dictionary[String, Array] = {
	"kent_ove": ["page", "what", "try_all", "copier", "write_down"], "malin": ["what", "try_all"], "dragan": ["what", "try_all", "copier"],
	"kent_rings": ["try_all", "copier"],
	"marita": ["page", "what", "try_all"],
}
const INSIDE_NAMES: PackedStringArray = ["s_box", "s_pc", "s_switch", "s_r8", "s_s24v", "kent_ove", "try_all", "ask_first", "errands_", "{", "}", "<null>", "res://"]

var _seen_steps: PackedStringArray = []


func _run() -> void:
	Staff.forced = 0 if mode in ["alone", "tries"] else 1
	Errands.forced = 1
	OutWork.forced = 1
	MillWork.forced = 1
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
	await wait(0.3)
	await stop_game()
	var case: RefCounted = (load("res://tests/case_errands.gd") as GDScript).new()
	var h: GameHost = case.call("firm_ready") as GameHost
	Staff.forced = 0 if mode in ["alone", "tries"] else 1
	Errands.forced = 1
	OutWork.forced = 1
	MillWork.forced = 1
	var from: String = "go_school" if mode == "tries" else OS.get_cmdline_user_args()[3] if OS.get_cmdline_user_args().size() > 3 else ""
	if mode == "marita":
		from = "hang_note"
	if from != "":
		# Straight to the first evening at the school.
		var story := SchoolUntil.new()
		story.stop_at = from
		story.who = "alone" if mode == "tries" else "kent_ove" if mode in ["nobody", "kent_rings"] else mode
		story.call("play_school", h)
		h = story.get("h")
		Staff.forced = 0 if mode in ["alone", "tries"] else 1
		Errands.forced = 1
		MillWork.forced = 1
	if mode == "marita":
		h.submit(GoCommand.new("office"))
		h.submit(HangNoteCommand.new())
		h.submit(GoCommand.new("garage"))
		for i: int in 14:
			if bool(h.get_state()["firm"]["staff"]["all_written"]):
				break
			h.submit(EndDayCommand.new(-1))
		h.submit(HireCommand.new("nobody"))
		from = "school_come_mail"
		check("three have been turned down", (h.get_state()["firm"]["staff"]["letters"] as Dictionary).size() == 3 and Guide.step(h.get_state()) == from, Guide.step(h.get_state()))
	for i: int in 0 if from != "" else 60:
		if Guide.step(h.get_state()) == "errands_read":
			break
		if str(h.get_state()["place"]["at"]) != "garage":
			h.submit(GoCommand.new("garage"))
		h.submit(EndDayCommand.new(-1))
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	await wait(2.0)
	await now_at(from if from != "" else "errands_read")
	if mode == "tries":
		await _tries()
	else:
		await _play_on()
	print("        steps: ", " ".join(_seen_steps))
	print("WALK_SCHOOL %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


## The story, where nobody does anything more once it gets to a step.
class SchoolUntil extends "res://tests/story_school.gd":
	var stop_at: String = ""

	func _act(step: String) -> void:
		if step != stop_at:
			super(step)


func school() -> Dictionary:
	return firm()["school"] if firm().has("school") else {}


func staff() -> Dictionary:
	return firm()["staff"]


func errand_play() -> ErrandPlay:
	return game.get("_errands") as ErrandPlay


func page() -> NotePage:
	return errand_play().page


# ---------------------------------------------------------------------------
# Finding a place to stand

## Somewhere on the floor from where it is seen and in reach. Nobody stands in a table.
func reach(spot: Interactable) -> bool:
	var at: Vector3 = spot.global_position
	var free: Array[Vector3] = []
	for far: float in [0.75, 1.0, 1.3, 1.6, 1.9]:
		for turn: int in 16:
			var here := Vector3(at.x, 0, at.z) + Vector3.FORWARD.rotated(Vector3.UP, TAU * float(turn) / 16.0) * far
			if _is_floor(here):
				free.append(here)
	# Whoever sits there is not in the way of himself. A paper hangs on its wall, and nobody reads it from behind.
	var near: float = 0.45 if spot.kind in ["person", "friend"] else 0.0
	# First where nothing is between: nobody clicks through a wall from the street.
	free.sort_custom(func(a: Vector3, b: Vector3) -> bool: return int(_is_in_the_way(a, at, near)) < int(_is_in_the_way(b, at, near)))
	var got: PackedStringArray = []
	for here: Vector3 in free:
		if _is_in_the_way(here, at, near) and got.size() > 24:
			break
		await look(here, at)
		var hit: Interactable = game.call("_look_target")
		got.append("%s:%s" % [here, (hit.kind + " " + hit.target) if hit != null else "-"])
		if game.call("_look_target") == spot and not prompt().is_empty():
			return true
	check("%s %s can be reached" % [spot.kind, spot.target], false, "%d places to stand: %s" % [free.size(), ", ".join(got.slice(0, 5))])
	if not free.is_empty():
		await look(free[0], at)
		await snap("not_reached_" + spot.target.replace("/", "_"))
	return false


func _is_in_the_way(here: Vector3, at: Vector3, near: float) -> bool:
	var eye: Vector3 = here + Vector3(0, 1.62, 0)
	var ray := PhysicsRayQueryParameters3D.create(eye, at.move_toward(eye, 0.12))
	ray.exclude = [player.get_rid()]
	ray.hit_from_inside = true  # nobody stands in the wall behind him
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and (hit["position"] as Vector3).distance_to(at) > near


func _is_floor(here: Vector3) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = 0.2
	body.height = 1.5
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.transform = Transform3D(Basis.IDENTITY, here + Vector3(0, 0.95, 0))
	ask.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


func use_spot(kind: String, target: String, picture: String = "") -> bool:
	var spot: Interactable = spot_of(kind, target)
	check("%s %s is there" % [kind, target], spot != null)
	if spot == null or not await reach(spot):
		return false
	_words_are_fit(prompt(), "the prompt of %s %s" % [kind, target])
	if picture != "":
		await wait(0.3)
		await snap(picture)
	await click_world()
	await wait(0.6)
	return true


## No name of the game's own, and nothing that was never filled in.
func _words_are_fit(text: String, where: String) -> void:
	for word: String in INSIDE_NAMES:
		if text.contains(word):
			check("%s has words for people" % where, false, text)
			return


## Every word on an open sheet is inside it.
func _on_paper(sheet: Sheet, what: String) -> void:
	await wait(0.4)
	var edge: Rect2 = (sheet.get("_paper") as Control).get_global_rect().grow(1.0)
	var bad: PackedStringArray = []
	for node: Node in sheet.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or not (control is Label or control is Button or control is LineEdit):
			continue
		var text: String = str(control.get("text"))
		_words_are_fit(text, what)
		var inside: bool = false
		var parent: Node = control.get_parent()
		while parent != null and parent != sheet:
			inside = inside or parent is ScrollContainer
			parent = parent.get_parent()
		var box: Rect2 = control.get_global_rect()
		if text != "" and not inside and not edge.encloses(box):
			bad.append(text.left(40))
		if control is Label and (control as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and (control as Label).text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and control.get_minimum_size().x > control.size.x + 1.0:
			bad.append("too wide: " + text.left(40))
	check(what + ": the text is on the paper", bad.is_empty(), " | ".join(bad))
	check(what + " fits the screen", root.get_visible_rect().encloses(edge.grow(-2.0)), str(edge))


func choose_on_page(id_start: String) -> bool:
	for button: Node in (page().get("_ways") as Node).find_children("*", "Button", true, false):
		if (button as Button).is_visible_in_tree() and not (button as Button).disabled and (button as Button).text.begins_with(id_start):
			await wait(0.5)
			await mouse(centre_of(button as Control))
			await wait(0.6)
			return true
	check("'%s' can be chosen" % id_start, false, str((page().get("_ways") as Node).find_children("*", "Button", true, false).map(func(one: Button) -> String: return one.text)))
	return false


func all_lines(picture: String = "", but: Array = []) -> void:
	await wait(1.0)
	await hear_out()
	if picture != "":
		await snap(picture)
	_words_are_fit((talk().get("_said") as Label).text, "what is said")
	for i: int in 12:
		var rows: Array = (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return not (row as Button).disabled and not row.is_queued_for_deletion() and not but.has(str(row.get_meta("id"))))
		if rows.is_empty() or not talk().is_open:
			break
		await say(str(rows[0].get_meta("id")))
		_words_are_fit((talk().get("_said") as Label).text, "what is said")
	if talk().is_open:
		await end_talk()


func home_to(place: String) -> void:
	if places().at == place:
		return
	var kind: String = "gate" if places().is_garage() else "leave"
	if not await use_spot(kind, spot_target()):
		return
	await wait(0.4)
	await _click_map(place)
	check("in the " + place, await until(func() -> bool: return places().at == place and not bool(game.get("_day_busy")), 40.0), places().at)
	await wait(1.2)


# ---------------------------------------------------------------------------
# The story, one step at a time

func _play_on() -> void:
	var stuck: int = 0
	var last: String = ""
	for i: int in 160:
		await until(func() -> bool: return not bool(game.get("_day_busy")) and not places().is_changing(), 15.0)
		await wait(0.3)
		var now: String = step()
		var mark: String = JSON.stringify([now, firm()["day"], places().at, firm()["clock"], errands_seen(), school(), staff() if firm().has("staff") else {}])
		stuck = stuck + 1 if mark == last else 0
		last = mark
		if stuck > 2:
			check("it goes on from " + now, false, card_text())
			await snap("stuck_at_" + now)
			return
		if _seen_steps.is_empty() or _seen_steps[-1] != now:
			_seen_steps.append(now)
			print("== %s, day %d, %s" % [now, int(firm()["day"]), places().at])
			_words_are_fit(card_text(), "the card")
		if not GuideErrands.STEPS.has(now):
			if school().get("contract", "") != "" and _is_paid():
				check("the bill is paid", true)
				if str(staff()["hired"]) != "":
					await _folder()
				return
			if places().is_garage():
				await _sleep(now)
			else:
				await home_to("garage")
			continue
		await _do(now)
	check("it comes to an end", false)


func errands_seen() -> Array:
	return (firm()["errands"]["papers"] as Array).map(func(one: Dictionary) -> Array: return [one["id"], one["state"], one["rang"]])


func _is_paid() -> bool:
	return (firm()["book"] as Array).any(func(line: Dictionary) -> bool: return str(line["text"]).contains("Fallåsskolan") and int(line["amount"]) > 0)


func _sleep(now: String) -> void:
	await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	if not _seen_steps.has("cal_" + now):
		_seen_steps.append("cal_" + now)
		await _on_paper(sheet("_calendar_sheet"), "the calendar")
		await snap("calendar_" + now)
	await mouse(centre_of(sheet("_calendar_sheet").get("_go_home") as Control))
	var label: Label = game.get("_day_label") as Label
	await until(func() -> bool: return label.text != "", 5.0)
	_words_are_fit(label.text, "the card between two evenings")
	print("        card: ", label.text.replace("\n", " / "))
	for i: int in 12:
		await until(func() -> bool: return not bool(game.get("_day_busy")) or page().is_open, 30.0)
		if not page().is_open:
			break
		await _ten_o_clock()
	await wait(0.4)


## The telephone rings while it is dark. Dragan's call is not answered, the others' are.
func _ten_o_clock() -> void:
	await wait(0.6)
	await _on_paper(page(), "the call at ten")
	await snap("rings_at_ten")
	check("it is ten in the morning at work", bool(school()["at_work"]) and str(firm()["clock"]) != str(16 * 60 + 10), str(firm()["clock"]))
	if mode == "dragan":
		await choose_on_page("Let it ring")
		await until(func() -> bool: return not bool(school()["at_work"]))
		return
	await choose_on_page("Answer")
	check("the employee talks", await until(func() -> bool: return talk().is_open))
	for i: int in 6:
		if not talk().is_open:
			break
		await hear_out()
		await snap("employee_rings")
		var rows: Array = (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return not row.is_queued_for_deletion() and not (row as Button).disabled).map(func(row: Node) -> String: return str(row.get_meta("id", "")))
		if rows.size() > 1:
			rows.erase("come_home")
		if rows.is_empty():
			break
		check("the phone is not let ring while it is answered", not rows.has("let_ring"))
		var id: String = rows[0]
		await say(id)
		if id == "what":
			await _say_what()
		elif mode == "kent_rings" and not _seen_steps.has("loaded"):
			# The game is shut in the middle of the call, and comes back to it.
			_seen_steps.append("loaded")
			await wait(0.6)
			await stop_game()
			await start_game()
			check("it rings again after loading", await until(func() -> bool: return page().is_open, 10.0))
			await snap("rings_after_loading")
			return
	if talk().is_open:
		await hear_out()
		await snap("employee_goes_on")
		await end_talk()
	check("the call is over", await until(func() -> bool: return not bool(school()["at_work"])))


func _say_what() -> void:
	check("the paper comes up", await until(func() -> bool: return errand_play().paper.is_open))
	await mouse(centre_of((errand_play().paper.get("_way_boxes") as Dictionary)["time"] as Control))
	await fill(errand_play().paper.get("_value") as LineEdit, "480")
	await _on_paper(errand_play().paper, "the paper on the phone")
	await snap("paper_on_the_phone")
	await wait(0.5)
	await press(errand_play().paper, "Say it to " + str(Staff.info(hired())["called"]))
	await until(func() -> bool: return talk().is_open)


func hired() -> String:
	return "kent_ove" if mode == "kent_rings" else mode


func _do(now: String) -> void:
	var goal: Dictionary = game.call("_guide_target") if game.has_method("_guide_target") else GuideErrands.targets(state(), now)
	if str(goal["kind"]) == "map":
		if now == "go_school":
			await _read_mail("agneta_room")
		elif now in ["school_again", "school_back"]:
			await _read_mail("agneta_")
		await home_to(str(goal["place"]))
		return
	if GuideErrands.IDLE.has(now):
		if places().is_garage():
			await _sleep(now)
		else:
			await home_to("garage")
		return
	if not now in ["errand_tomas", "answer_agneta", "answer_school", "school_come_mail", "ask_jocke", "write_paper"]:
		check(now + " is marked", mark_texts().size() >= 1, "no mark")
	match now:
		"errands_pick", "errands_left":
			await _pick_hook()
		"errand_clinic":
			await home_to("garage")
		"errand_mill":
			await _mill_errand()
		"errand_tomas":
			await _tomas_errand()
		"school_look":
			await _first_evening()
		"school_ask":
			await use_spot("person", "agneta", "agneta")
			await until(func() -> bool: return talk().is_open)
			await all_lines("agneta_talks", [] if mode == "alone" else ["come"])
			var wanted: String = SchoolJob.PLANNED if mode == "alone" else SchoolJob.DAYTIME
			check("she has said that it has to be in the daytime, and she has got an answer when there is nobody to send", str(school()["stage"]) == wanted, str(school()["stage"]))
		"school_come":
			await use_spot("person", "agneta", "agneta")
			await until(func() -> bool: return talk().is_open)
			await say("come")
			await end_talk()
			check("it is agreed", str(school()["stage"]) == SchoolJob.PLANNED)
		"ask_jocke":
			await use_spot("friend", _friend_target(), "ask_jocke")
			await until(func() -> bool: return talk().is_open)
			await all_lines()
		"hang_note":
			if mode in ["nobody", "tries"]:
				await home_to("garage")
				await _say_when()
				return
			await _hang("note")
		"school_come_mail":
			if mode == "marita":
				await home_to("office")
				await _hang("note_again")
				return
			await _say_when()
		"meet":
			await _meet()
		"choose":
			await _choose()
		"write_paper":
			await _write_paper()
		"school_mend", "school_copier", "school_others":
			await _mend()
		"school_renew":
			await _renew_one()
		"school_all":
			await _all_at_once()
		"read_tells":
			await _read_mail(hired() + "_school")
			await home_to("school")
		"answer_agneta", "answer_school":
			await _answer_agneta()
		"school_again":
			await _read_mail("agneta_")
			if staff()["hired"] != "" and mode == "dragan":
				await _write_paper()
			else:
				await home_to("school")
		_:
			check("the walk knows what to do at " + now, false)
			await wait(0.5)


func _hang(picture: String) -> void:
	await use_spot("errand", "note")
	await _on_paper(page(), "the note")
	await snap(picture)
	await choose_on_page("Put it up")
	check("it hangs", str(school()["stage"]) == SchoolJob.NOTE and bool(staff()["looking"]))
	await snap("note_hangs")


func _friend_target() -> String:
	for node: Node in get_nodes_in_group("interactable"):
		if (node as Interactable).kind == "friend":
			return (node as Interactable).target
	return ""


# ---------------------------------------------------------------------------
# The hooks

func _pick_hook() -> void:
	if places().is_garage():
		await home_to("office")
	for id: String in ["clinic", "tomas", "mill"]:
		var one: Dictionary = GuideErrands.paper(state(), id)
		if one.is_empty():
			continue
		var left: int = int(firm()["errands"]["left"])
		if id != "mill" and (left < 1 or (one["phone_lines"] as Array).is_empty()):
			continue
		if id == "mill" and left < int(one["size"]):
			continue
		await use_spot("errand", "hook_" + id)
		check("the paper is up", page().is_open)
		await _on_paper(page(), "the paper from " + id)
		await snap("paper_" + id)
		if id == "mill":
			await choose_on_page("Drive there")
			check("the map comes up", places().outing.map.is_open)
			await _click_map("mill")
			await until(func() -> bool: return places().at == "mill" and not bool(game.get("_day_busy")), 40.0)
			await wait(1.0)
			return
		await choose_on_page("Call")
		check("somebody answers", await until(func() -> bool: return talk().is_open))
		await all_lines("call_" + id)
		return


func _mill_errand() -> void:
	# He has typed in the same number as the office has.
	await over_to("saw")
	await sit("m_saw")
	await wait(1.0)
	await set_pc("m_saw", "192.168.0.20", "255.255.255.0", "192.168.0.1")
	await wait(0.4)
	await stand()
	await over_to("yard")
	await home_to("garage")


func _tomas_errand() -> void:
	if not places().is_garage():
		await home_to("garage")
		return
	var rule: Dictionary = {}
	for one: Dictionary in device("router5")["rules"]:
		if str(one["from"]) == str(firm()["customers"]["tomas"]["home"]):
			rule = one.duplicate()
	rule.erase("id")
	rule["port"] = 8730
	# The page for ways in has tests of its own.
	(game.get("_host") as GameHost).submit(AddRuleCommand.new("router5", rule))
	await wait(0.6)


# ---------------------------------------------------------------------------
# The school

func _first_evening() -> void:
	await wait(0.5)
	await snap("school_first")
	for what: String in ["turns", "cabinet", "board", "rules", "map"]:
		await use_spot("look", what)
		check(what + " is read", sheet("_paper_sheet").is_open)
		await _on_paper(sheet("_paper_sheet"), "what stands on " + what)
		if what in ["turns", "cabinet"]:
			await snap("read_" + what)
		await esc_closes("_paper_sheet")
	await _sit_at("s_pc06")
	await wait(1.0)
	await snap("screen_6")
	await stand()
	await _open_box()
	await _lent_list(true)
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await tap(KEY_TAB)
	await wait(0.6)
	await snap("sketch")
	await tap(KEY_ESCAPE)
	await wait(0.4)


func _sit_at(id: String) -> void:
	await use_spot("pc", id)
	check("sits at " + id, await until(func() -> bool: return str(game.get("_seated_at")) == id, 3.0), str(game.get("_seated_at")))


func _open_box() -> void:
	await use_spot("router5", "s_box", "cabinet")
	check("they begin with Inside", (sheet("_router5_sheet").get("_tabs") as TabBar).current_tab == 0)
	check("the box's pages are open", sheet("_router5_sheet").is_open)
	await _on_paper(sheet("_router5_sheet"), "the box's page")


## The page has two parts, each with its own Apply.
func _press_lending() -> void:
	var all: Array = sheet("_router5_sheet").find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.is_visible_in_tree() and one.text == "Apply")
	await mouse(centre_of(all[-1] as Control))


func _to_inside() -> void:
	var tabs: TabBar = sheet("_router5_sheet").get("_tabs") as TabBar
	await mouse(tabs.get_global_transform() * tabs.get_tab_rect(0).get_center())
	await wait(0.5)


func _lent_list(picture: bool) -> void:
	await _to_inside()
	if picture:
		await _on_paper(sheet("_router5_sheet"), "Inside")
		await snap("inside")
	await press(sheet("_router5_sheet"), "Lent addresses")
	await wait(0.5)
	var list: Sheet = (game.get("_desk") as Desk).get("_lent_sheet") as Sheet
	check("the list is open", list.is_open)
	await _on_paper(list, "the lent addresses")
	if picture:
		await snap("lent")
		await _ask_whose(list)
		var bar: ScrollContainer = list.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
		var at: Vector2 = centre_of(bar)
		for i: int in 30:
			for down: bool in [true, false]:
				var wheel := InputEventMouseButton.new()
				wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
				wheel.pressed = down
				wheel.position = root.get_final_transform() * at
				wheel.global_position = wheel.position
				Input.parse_input_event(wheel)
			await process_frame
		check("the list scrolls", bar.scroll_vertical > 0, str(bar.scroll_vertical))
		await snap("lent_end")
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("back on the box's page", sheet("_router5_sheet").is_open and sheet("_router5_sheet").visible)


## Whose three of the machines are, from the top of the list, those that have been gone the longest.
func _ask_whose(list: Sheet) -> void:
	var asked: int = 0
	var seen: Rect2 = (list.find_children("*", "ScrollContainer", true, false)[0] as Control).get_global_rect()
	for button: Button in list.find_children("*", "Button", true, false):
		if asked == 3 or button.text != "Whose is it?" or not seen.encloses(button.get_global_rect()):
			continue
		await mouse(centre_of(button))
		await wait(0.4)
		var said: String = (list.get("_answer") as Label).text
		_words_are_fit(said, "what Agneta says")
		check("Agneta says whose it is", said.begins_with("Agneta: "), said)
		asked += 1
		await snap("whose_%d" % asked)
	check("three machines were asked about", SchoolWork.asked_whose(school()["said"]) == 3, str(school()["said"]))


func _mend() -> void:
	await wait(0.5)
	await snap("school_day" if mode in ["nobody", "alone"] else "school_again")
	if mode in ["nobody", "alone"] and spot_of("person", "pupil") != null:
		await _talk_to_the_class("before")
		await _ask_to_move()
	await _open_box()
	await _to_inside()
	var fields: Dictionary = sheet("_router5_sheet").get("_dhcp")
	await fill(edit_of(fields, "first"), "192.168.10.100")
	await fill(edit_of(fields, "last"), "192.168.10.149")
	await fill(edit_of(fields, "minutes"), "480")
	await snap("inside_480")
	await _press_lending()
	await wait(0.6)
	check("the box lends for eight hours", JSON.stringify(device("s_box")).contains("480"))
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("nobody has to ask again, or somebody can", bool(school()["mended"]) != (not (school()["can_ask"] as Array).is_empty()), str(school()["stopped"]))


## One of those that have given up asks for its address again, with the button on its screen. Somebody else does the others.
func _renew_one() -> void:
	var id: String = str((school()["can_ask"] as Array)[0])
	await snap("ask_mark")
	await _sit_at(id)
	await wait(0.6)
	await snap("ask_before")
	var shown: Node = game.get("_monitors")[id].screen
	var button := shown.get("_ask_again") as Button
	check("the button can be seen", button.is_visible_in_tree())
	await screen_click(id, centre_of(button))
	await until(func() -> bool: return str(shown.get("_current")["ip"]) != "", 3.0)
	check("it has an address", str(shown.get("_current")["ip"]) != "", str(shown.get("_current")["ip"]))
	await wait(0.6)
	await snap("ask_after")
	await stand()
	await wait(3.2)
	await snap("ask_others")
	check("the others have one as well", bool(school()["mended"]), str(school()["stopped"]))


## The teacher lets all sixteen open a page at once.
func _all_at_once() -> void:
	await use_spot("person", "teacher", "all_words")
	await all_lines("all")
	player.global_position = Vector3(-3.05, 0, -2.6)
	player.set("_yaw", atan2(-3.6, -2.9))
	player.set("_pitch", -0.12)
	await wait(1.6)
	check("nothing is said yet about what comes next", not (play().call("in_the_middle_of") as Dictionary).is_empty() and step() == "school_all", step())
	await snap("all_opening")
	await until(func() -> bool: return (play().call("in_the_middle_of") as Dictionary).is_empty(), 25.0)
	await wait(1.0)
	await snap("all_open")
	check("the teacher has seen it", (school()["said"] as Array).has("teacher/all"), str(school()["said"]))
	await _talk_to_the_class("after")


## Everybody in the lesson says something of their own, and two things when they are asked twice and have two.
func _talk_to_the_class(when: String) -> void:
	var words: Dictionary = GarageGame._read_data("res://data/place_prompts.json")["school"]["class"]
	var said: Dictionary = {}
	for who: String in words:
		for time: int in 2:
			if not await use_spot("person", who, "%s_%s" % [who, when] if time == 0 else ""):
				break
			await all_lines()
			var line: String = str((play() as SchoolPlay).call("_class_says", who))
			_words_are_fit(line, "what %s says" % who)
			said[line] = who
			await wait(0.4)
	check("eight people have more than eight things to say %s" % when, said.size() >= 8, str(said))
	var wrong: PackedStringArray = []
	for line: String in said:
		var mended: bool = (words[said[line]]["mended"] as Array + words[said[line]].get("tested", []) as Array).has(line)
		if mended != (when == "after"):
			wrong.append("%s: %s" % [said[line], line])
	check("and it fits how it is %s" % when, wrong.is_empty(), str(wrong))


## Whoever sits at a computer makes room for the player, and comes back to it when he has gone.
func _ask_to_move() -> void:
	var here := play().room as SchoolRoom
	for number: int in SchoolRoom.PUPILS:
		var id: String = "s_pc%02d" % number
		var chair := here.get_node("Chairs/Chair%02d" % number) as Node3D
		var stood: Vector3 = chair.position
		if not await use_spot("pc", id, "ask_%02d" % number):
			continue
		await wait(1.0)
		check("the player sits at number %d" % number, str(game.get("_seated_at")) == id)
		check("and whoever sat there has moved", chair.position.distance_to(stood) > 0.35, str(chair.position - stood))
		await snap("moved_%02d" % number)
		await tap(KEY_ESCAPE)
		await wait(0.8)
		player.global_position = Vector3(-3.05, 0, -2.6)
		await wait(1.2)
		check("and is back at number %d afterwards" % number, chair.position.distance_to(stood) < 0.01, str(chair.position - stood))


# ---------------------------------------------------------------------------
# The answer to Agneta, the letters and the paper

## The answer under her mail, for whoever drove home without having said when.
func _say_when() -> void:
	if not places().is_garage():
		await home_to("garage")
	await sit("pc1")
	var ids: Array = mail_ids().filter(func(id: String) -> bool: return id.begins_with("agneta_"))
	await open_mail(str(ids[-1]))
	await snap("agneta_when")
	var buttons: Array = (pc().get("_mail_actions") as Array).filter(func(one: Button) -> bool: return one.is_visible_in_tree())
	check("there is one answer to give", buttons.size() == 1 and str((buttons[0] as Button).text).begins_with("Answer: yes, on "), str(buttons.map(func(one: Button) -> String: return one.text)))
	await screen_click("pc1", centre_of(buttons[0]))
	await wait(0.6)
	check("it is agreed", bool(school()["self_goes"]) and str(school()["stage"]) == SchoolJob.PLANNED)
	await snap("agneta_when_answered")
	await stand()


func _meet() -> void:
	await use_spot("errand", "letters", "letters_on_the_desk")
	check("a letter is up", page().is_open)
	await _on_paper(page(), "the letter")
	await snap("letter")
	await choose_on_page("Ask ")
	check("somebody comes in", await until(func() -> bool: return talk().is_open, 15.0))
	await wait(0.6)
	await hear_out()
	await snap("somebody_came")
	for i: int in 2:
		var rows: Array = (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return not (row as Button).disabled)
		if rows.is_empty():
			break
		await say(str(rows[0].get_meta("id")))
	check("two questions and no more", (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return not (row as Button).disabled).is_empty())
	await end_talk()
	check("the letter is up again, with the answers", await until(func() -> bool: return page().is_open, 12.0))
	await _on_paper(page(), "the letter with the answers")
	await snap("letter_answers")
	await tap(KEY_ESCAPE)
	await wait(0.5)


func _choose() -> void:
	await use_spot("errand", "letters")
	var called: String = str(Staff.info(hired())["called"])
	if button_starting(page(), "Give %s the job" % called) == null:
		await choose_on_page("Read what " + called)
	await snap("choose")
	await choose_on_page("Give %s the job" % called)
	check(called + " answers", await until(func() -> bool: return talk().is_open))
	await all_lines()
	check("hired", str(staff()["hired"]) == hired(), str(staff()["hired"]))


## Everything in the folder of whoever works for the firm, to the end.
func _folder() -> void:
	await home_to("office")
	await use_spot("errand", "letters")
	check("the folder is open", page().is_open)
	await _on_paper(page(), "the folder")
	await snap("folder")
	await choose_on_page("5 hours")
	check("five hours a week", int(staff()["hours"]) == 5, str(staff()["hours"]))
	await choose_on_page("Mobile phone")
	check("there is a mobile phone", (staff()["things"] as Array).has("mobile"))
	await _on_paper(page(), "the folder, changed")
	await snap("folder_changed")
	await choose_on_page("Let ")
	await _on_paper(page(), "the notice")
	await snap("notice")
	await choose_on_page("No, not now")
	check("back in the folder", page().is_open and int(staff()["end_day"]) < 0)
	await choose_on_page("Let ")
	await choose_on_page("Yes, tell")
	check("they answer", await until(func() -> bool: return talk().is_open))
	await snap("notice_answered")
	await all_lines()
	check("it has an end", int(staff()["end_day"]) >= 0)
	await use_spot("errand", "letters")
	await _on_paper(page(), "the folder of somebody who leaves")
	await snap("folder_leaves")
	await tap(KEY_ESCAPE)
	await wait(0.4)


func _write_paper() -> void:
	await use_spot("errand", "paper")
	var paper: ErrandPaperSheet = errand_play().paper
	check("the paper is up", paper.is_open)
	await _on_paper(paper, "the paper for the school")
	if mode == "dragan" and not (staff()["things"] as Array).has("binder"):
		await mouse(centre_of(paper.get("_binder") as Control))
		await wait(0.5)
		check("the binder is bought", (staff()["things"] as Array).has("binder"), str(paper.get("_problem").text))
		await _on_paper(paper, "the paper with a binder")
	var boxes: Dictionary = paper.get("_boxes")
	for id: String in PAPERS[mode] + (["vouch"] if str(school()["stage"]) == SchoolJob.AGAIN else []):
		if (boxes[id] as Control).is_visible_in_tree() and not (boxes[id] as CheckBox).button_pressed:
			await mouse(centre_of(boxes[id] as Control))
	await wait(0.4)
	if PAPERS[mode].has("what"):
		await mouse(centre_of((paper.get("_way_boxes") as Dictionary)["time"] as Control))
	if PAPERS[mode].has("what"):
		await fill(paper.get("_value") as LineEdit, "480")
	await _on_paper(paper, "the paper for the school, filled in")
	await snap("paper_written")
	await wait(0.5)
	await press(paper, "Leave it to " + str(Staff.info(hired())["called"]))
	await wait(0.6)
	check("it is taken along", str(school()["stage"]) == SchoolJob.PLANNED, str(paper.get("_problem").text))


# ---------------------------------------------------------------------------
# The mail

func mail_ids() -> Array:
	return ((game.get("_mail") as MailRound)._inbox() as Array).map(func(mail: Dictionary) -> String: return str(mail["id"]))


func _read_mail(start: String) -> void:
	if not places().is_garage():
		await home_to("garage")
	await sit("pc1")
	var ids: Array = mail_ids()
	ids = ids.filter(func(id: String) -> bool: return id.begins_with(start))
	check("there is a mail %s" % start, not ids.is_empty())
	if not ids.is_empty():
		await open_mail(str(ids[-1]))
		await snap("mail_" + str(ids[-1]))
	await stand()


func _answer_agneta() -> void:
	if not places().is_garage():
		await home_to("garage")
	await sit("pc1")
	var ids: Array = mail_ids().filter(func(id: String) -> bool: return id.begins_with("agneta_thanks"))
	check("she has thanked", not ids.is_empty())
	await open_mail(str(ids[-1]))
	await snap("agneta_thanks")
	var buttons: Array = (pc().get("_mail_actions") as Array).filter(func(one: Button) -> bool: return one.is_visible_in_tree())
	check("it can be answered", not buttons.is_empty())
	await screen_click("pc1", centre_of(buttons[-1]))
	await wait(0.6)
	check("she has the answer", str(school()["contract"]) != "")
	await snap("agneta_answered")
	await stand()


# ---------------------------------------------------------------------------
# What the story does not need

func _tries() -> void:
	var host: GameHost = game.get("_host") as GameHost
	await wait(1.0)
	await home_to("school")
	print("== nothing is changed the first evening")
	await _open_box()
	await _to_inside()
	var fields: Dictionary = sheet("_router5_sheet").get("_dhcp")
	await fill(edit_of(fields, "minutes"), "480")
	await _press_lending()
	await wait(0.5)
	await snap("refused")
	check("it says why not", not JSON.stringify(device("s_box")).contains("480"))
	await tap(KEY_ESCAPE)
	await wait(0.5)
	var cables: int = (state()["cables"] as Array).size()
	await use_spot("port", "s_switch/1")
	check("no cable is pulled", (state()["cables"] as Array).size() == cables and game.get("_held") == null)
	print("== every computer can be sat at")
	for i: int in 16:
		await _sit_at("s_pc%02d" % (i + 1))
		await stand()
	print("== a cable in a lesson")
	await use_spot("person", "agneta")
	await all_lines()
	for i: int in 30:
		await until(func() -> bool: return not bool(game.get("_day_busy")) and not places().is_changing(), 15.0)
		await wait(0.4)
		var now: String = step()
		if now == "school_mend":
			break
		if GuideErrands.STEPS.has(now):
			await _do(now)
		elif places().is_garage():
			await _sleep(now)
		else:
			await home_to("garage")
	check("it is a lesson", step() == "school_mend", step())
	await snap("lesson")
	for port_id: String in ["s_switch/1", "s_box/lan1"]:
		var other: String = ""
		for cable: Dictionary in state()["cables"]:
			if [str(cable["a"]), str(cable["b"])].has(port_id):
				other = str(cable["b"]) if str(cable["a"]) == port_id else str(cable["a"])
		await use_spot("port", port_id)
		check("it is in the hand: " + port_id, game.get("_held") != null)
		await snap("cable_in_the_hand")
		await use_spot("port", port_id)
		check("and in again", joined(port_id, other), other)
	await snap("cable_back")


## Scrolled to with the wheel, as anybody does.
func _into_view(control: Control) -> void:
	var around: Node = control.get_parent()
	while around != null and not around is ScrollContainer:
		around = around.get_parent()
	if around == null:
		return
	var shown: ScrollContainer = around as ScrollContainer
	for i: int in 40:
		if shown.get_global_rect().encloses(control.get_global_rect()):
			return
		for down: bool in [true, false]:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = down
			wheel.position = root.get_final_transform() * centre_of(shown)
			wheel.global_position = wheel.position
			Input.parse_input_event(wheel)
		await process_frame
