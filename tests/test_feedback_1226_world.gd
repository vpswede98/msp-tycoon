extends "res://tests/case_zeb.gd"
## What the player pointed out on 26 December about the world: a dot that says which way to turn, no "past the ..." on the yellow tags, the
## sign that hung in the air in the red shed, the card on the way to our own office, and the office's calendar.

const CALENDAR: Dictionary = {"kind": "thing", "thing": "calendar"}


# ---------------------------------------------------------------------------
# The dot at the edge of the picture

func test_the_dot_stands_on_the_side_to_turn_to() -> void:
	for screen: Vector2 in [Vector2(1920, 1080), Vector2(3440, 1440), Vector2(1920, 1200)]:
		var inset: float = screen.y * GuideMarks.DOT_INSET
		# Seen from the eyes: +x to the right, +y up, -z ahead.
		for one: Array in [[Vector3(-5, 0, -1), "left"], [Vector3(-3, 0.2, 4), "left"], [Vector3(-0.1, -0.8, 5), "left"],
				[Vector3(5, 0, -1), "right"], [Vector3(3, -0.5, 4), "right"], [Vector3(0.1, -0.8, 5), "right"],
				[Vector3(0, 6, -1), "top"], [Vector3(0, -6, -1), "bottom"], [Vector3(0, 0, 3), "right"]]:
			var at: Vector2 = GuideMarks.dot_point(one[0], screen, inset)
			check(Rect2(Vector2.ZERO, screen).has_point(at), "%s on %s is inside the picture: %s" % [one[0], screen, at])
			var on: Dictionary = {"left": is_equal_approx(at.x, inset), "right": is_equal_approx(at.x, screen.x - inset),
					"top": is_equal_approx(at.y, inset), "bottom": is_equal_approx(at.y, screen.y - inset)}
			check(bool(on[one[1]]), "%s on %s is at the %s edge: %s" % [one[0], screen, one[1], at])


# ---------------------------------------------------------------------------
# "past the planks"

func test_no_tag_says_what_it_is_past() -> void:
	var words: Dictionary = OutWork.read_file("res://data/place_prompts.json")["mill"]
	for key: String in words:
		check(not key.begins_with("past_"), "the words for %s are gone" % key)
		check(not str(words[key]).contains("past the"), "%s: %s" % [key, words[key]])
	check(not FileAccess.get_file_as_string("res://game/play/mill_play.gd").contains("past_"), "nothing asks for them")
	equal([words["far_ladder"], words["far_glass_drum"]], ["the ladder", "the drum of fibre"], "from behind a house, a thing has its name")


# ---------------------------------------------------------------------------
# The sign in the red shed

func test_the_name_board_lies_flat_on_the_top_plank() -> void:
	var face: float = -19.25  # the side of the stall's planks that is seen: z1 + 0.030
	var top_plank := Vector2(-0.50 + 0.98, -0.50 + 1.21)
	var model: Node = (load("res://assets/models/sawmill_shed_horse.glb") as PackedScene).instantiate()
	var board := AABB()
	var seen: int = 0
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i: int in part.mesh.get_surface_count():
			if (part.mesh as ArrayMesh).surface_get_name(i) != "BarnPlankPale":
				continue
			for point: Vector3 in part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				if point.x > 23.75 and point.x < 24.31:
					board = AABB(point, Vector3.ZERO) if seen == 0 else board.expand(point)
					seen += 1
	model.free()
	check(seen > 0, "the board is found")
	check(absf(board.position.z - face) < 0.001, "its back is on the plank: %f" % board.position.z)
	check(board.position.y > top_plank.x and board.end.y < top_plank.y, "all of it on the top plank: %s to %s" % [board.position.y, board.end.y])

	var place: Node = (load("res://game/places/sawmill.tscn") as PackedScene).instantiate()
	var text: Label3D = place.get_node("Shed/HorseText") as Label3D
	var gap: float = text.position.z - board.end.z
	check(gap > 0.0 and gap < 0.003, "her name is painted on the board, not in front of it: %f" % gap)
	check(absf(text.position.y - board.get_center().y) < 0.005, "in the middle of it: %f" % text.position.y)
	place.free()


# ---------------------------------------------------------------------------
# The way to our own office

func test_the_way_to_the_office_after_it_is_ours() -> void:
	var state: Dictionary = {"firm": {"office": {"state": "none"}}}
	for before: String in ["none", "offered"]:
		state["firm"]["office"]["state"] = before
		equal(Outing.drive_words(state, OutWork.OFFICE), "To Storgatan, next door to Gittan's shop.", before)
	for after: String in ["rented", "signed"]:
		state["firm"]["office"]["state"] = after
		equal(Outing.drive_words(state, OutWork.OFFICE), "Going to the office.", after)
		equal(Outing.drive_words(state, NetworkSim.GARAGE), "Back to the garage.", "the garage is as before")


# ---------------------------------------------------------------------------
# The calendar in the office

## Evening after evening from the office, once Micke has been in: whenever there is nothing to do but go home, the calendar here
## is the one pointed at. The start comes from the office's own tests.
func test_quiet_evenings_end_at_the_office_calendar() -> void:
	var office: RefCounted = load("res://tests/case_office.gd").new()
	var h: GameHost = office.call("micke_comes")
	failures.append_array(office.get("failures") as PackedStringArray)
	does(h, TalkCommand.new("micke"))
	does(h, TalkCommand.new("micke"))
	office.set("failures", PackedStringArray())
	office.call("_reach_server", h)  # so that there is a job less
	failures.append_array(office.get("failures") as PackedStringArray)
	var idle: PackedStringArray = []
	for turn: int in 40:
		if str(h.get_state()["place"]["at"]) != OutWork.OFFICE:
			does(h, GoCommand.new(OutWork.OFFICE))
		var step: String = Guide.step(h.get_state())
		if Guide.is_idle(step) and not bool(firm(h)["rest"].get("over", false)):
			idle.append(step)
			equal(Guide.targets(h.get_state()), CALENDAR, "%s on day %d" % [step, firm(h)["day"]])
		elif step == "waits_elsewhere":
			var other := host()
			check(other.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "the same evening again")
			does(other, GoCommand.new(NetworkSim.GARAGE))
			check(not Guide.is_idle(Guide.step(other.get_state())), "nobody is sent to the garage only to look at its calendar: " + Guide.step(other.get_state()))
		var day: int = int(firm(h)["day"])
		if not bool(h.submit(EndDayCommand.new()).get("ok", false)):
			break
		check(int(firm(h)["day"]) > day, "the evening ends from the office")
	check(not idle.is_empty(), "there were quiet evenings on the way")


func test_waiting_for_zeb_ends_at_the_office_calendar() -> void:
	var h: GameHost = written()
	does(h, SettleZebCommand.new("both"))
	for turn: int in 40:
		match now(h):
			"zeb_wait":
				break
			"zeb_rings":
				does(h, AnswerZebCommand.new())
				solve(h, WAYS[str(call_of(h)["id"])][0])
				does(h, HangUpZebCommand.new("done"))
			"zeb_customer", "zeb_read_mail", "zeb_read_note", "zeb_send":
				send_him(h)
			_:
				does(h, EndDayCommand.new(h._sim.firm.day + 1))
	equal(now(h), "zeb_wait", "he is waited for")
	go(h, OutWork.OFFICE)
	equal(now(h), "zeb_wait", "at the office too")
	equal(Guide.targets(h.get_state()), CALENDAR, "the calendar on this wall")
	var day: int = int(firm(h)["day"])
	does(h, EndDayCommand.new())
	check(int(firm(h)["day"]) > day, "and the evening ends there")


# ---------------------------------------------------------------------------
# The line under the card

func test_nobody_is_called_among_the_graves() -> void:
	var words: Dictionary = OutWork.read_file("res://data/place_prompts.json")
	for beside: bool in [false, true]:
		equal(Outing.foot_at(words, ChurchyardPlay.PLACE, false, beside), "", "nothing under the card at the churchyard")
		var away: String = Outing.foot_at(words, OutWork.CLINIC, false, beside)
		check(away.contains("F1") and away.contains("Tab"), "both at the clinic: " + away)
		var home: String = Outing.foot_at(words, NetworkSim.GARAGE, true, beside)
		check(home.contains("F1") and not home.contains("Tab"), "and only he at home: " + home)
