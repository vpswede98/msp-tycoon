extends "res://tests/case_office.gd"
## What somebody who only saw the screen got stuck on in the new office: Jocke in two places, one note for
## everything, a clock that sleeps past the job, a door that says nothing, names without an article.

const ISP := "res://data/isp.json"


func _line(h: GameHost, key: String) -> String:
	var isp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ISP)) as Dictionary
	return SiteLines.step(h.get_state(), isp, Guide.step(h.get_state()), key)


func _where(h: GameHost) -> Array:
	return [SiteTalk.where_is_jocke(h.get_state()), SiteTalk.is_jocke_beside(h.get_state()), SiteTalk.present(h.get_state()).has("jocke")]


func test_jocke_is_in_one_place() -> void:
	var h: GameHost = offered("bas")
	equal(_where(h), ["office", true, true], "with the computer, by the desk")
	does(h, GoCommand.new("garage"))
	equal(_where(h), ["office", false, false], "he said he would stay: his chair in the garage is empty")
	end_day(h)
	equal(_where(h), ["office", false, false], "and he is there the evening after")
	does(h, GoCommand.new("office"))
	does(h, PlaceDeviceCommand.new(int(GuideSites._orders(h.get_state(), "office", "arrived")[0]["id"])))
	does(h, ConnectCableCommand.new("o_fibre/lan", "o_router/wan"))
	does(h, ConnectCableCommand.new("o_pc/eth0", "o_router/lan1"))
	_online(h)
	equal(_where(h), ["office", true, true], "it is online, and he is still in the room")
	does(h, GoCommand.new("garage"))
	equal(_where(h), ["garage", true, false], "he went back when the player did")
	h = reloaded(h)
	does(h, GoCommand.new("office"))
	equal(_where(h), ["garage", false, false], "and does not come twice in one evening")
	end_day(h)
	equal(_where(h)[0], "garage", "in his chair from then on")


func test_where_he_is_before_the_office() -> void:
	var h: GameHost = after_chapter_1()
	equal([SiteTalk.where_is_jocke(h.get_state()), SiteTalk.is_jocke_beside(h.get_state())], ["garage", true], "every evening of chapter 1")
	h = offered()
	equal(SiteTalk.where_is_jocke(h.get_state()), "garage", "a room that is only offered")
	var old: Dictionary = wired("bas").to_save()
	(old["firm"]["office"] as Dictionary).erase("jocke_left")
	var again := GameHost.new(1)
	equal(again.load_save(old), true, "a save from before he went anywhere")
	equal(SiteTalk.where_is_jocke(again.get_state()), "office", "and he is where the work is")


## The note names what is left and nothing else. What is done is not asked for again.
func test_the_note_names_what_is_left() -> void:
	var h: GameHost = offered("bas")
	var seen: Array[String] = []
	var expect: Callable = func(left: String, has: Array, has_not: Array) -> void:
		equal(GuideSites.office_left(h.get_state()), left, "what is left")
		var task: String = _line(h, "task") + " " + _line(h, "where")
		for word: String in has:
			equal(task.to_lower().contains(word), true, "%s: '%s' in: %s" % [left, word, task])
		for word: String in has_not:
			equal(task.to_lower().contains(word), false, "%s: no '%s' in: %s" % [left, word, task])
		equal(seen.has(task), false, "%s has a note of its own: %s" % [left, task])
		seen.append(task)
		var said: String = _line(h, "say")
		var more: String = SiteLines.hint(h.get_state(), JSON.parse_string(FileAccess.get_file_as_string(ISP)) as Dictionary, Guide.step(h.get_state()), 0)
		equal(more != "" and more != said, true, "%s: asked again he says more: %s" % [left, more])
		equal(more.contains("{") or task.contains("{") or said.contains("{"), false, "every value is filled in")
	expect.call("router", ["router", "floor"], ["marked", "internet"])
	does(h, PlaceDeviceCommand.new(int(GuideSites._orders(h.get_state(), "office", "arrived")[0]["id"])))
	expect.call("both", ["fibre box", "internet", "computer", "lan"], ["floor"])
	does(h, ConnectCableCommand.new("o_fibre/lan", "o_router/wan"))
	expect.call("pc", ["computer", "lan"], ["fibre", "floor"])
	does(h, ConnectCableCommand.new("o_pc/eth0", "o_router/lan1"))
	expect.call("line", ["internet"], ["floor"])
	does(h, SetDhcpCommand.new("o_router", false, "192.168.1.100", "192.168.1.150"))
	does(h, SetInternetCommand.new("o_router", "auto"))
	expect.call("inside", ["address"], ["floor"])
	unplug(h, "o_router/wan")
	expect.call("fibre", ["fibre"], ["floor"])
	does(h, ConnectCableCommand.new("o_fibre/lan", "o_router/lan3"))
	expect.call("port", ["internet"], ["floor"])


## A job that can be done now is not slept past by the big button.
## tests/test_evenings.gd has the evenings when nothing waits.
func test_the_calendar_knows_that_something_waits() -> void:
	var h: GameHost = offered("bas")
	equal(firm(h)["rest"]["waits"], true, "an office without its internet waits")


## tests/walk_office.gd goes up to one and clicks it.
func test_a_door_is_a_door_all_over() -> void:
	for path: String in ["res://game/garage/garage.tscn", "res://game/places/office.tscn", "res://game/places/clinic.tscn"]:
		var scene: Node = (load(path) as PackedScene).instantiate()
		var doors: Array = scene.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Interactable and (n as Interactable).half != Vector2.ZERO and (n as Interactable).kind != "paper")
		equal(doors.is_empty(), false, path + " has a door that is as wide as it is")
		for door: Interactable in doors:
			equal(door.half.x > 0.3 and door.half.y > 0.8, true, "%s in %s is as large as a door: %s" % [door.name, path, door.half])
		scene.free()


## The firm's name, the question and the answer stand under each other on the paper for the window, whatever they are.
func test_the_paper_for_the_window_has_room_for_every_name() -> void:
	var limits: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/firm_names.json")) as Dictionary)
	var text: String = JSON.stringify(limits)
	equal(text.contains("\"max\":24") or text.contains("\"max\":24.0"), true, "the longest name is still 24 signs")
	var scene: Node = (load("res://game/places/office.tscn") as PackedScene).instantiate()
	var paper: Node3D = scene.get_node("Papers/SignPaper") as Node3D
	var first: float = 0.0
	for firm_name: String in ["IT", "Nät", "Norrbo Servers", "Gästrike Data & Nät", "Wwwwwwwwwwwwwwwwwwwwwwww", "Wwwwwwwwwww Wwwwwwwwwwww", "Mm Mm Mm Mm Mm Mm Mm Mmm"]:
		for line: String in ["", "Computers", "Computers and coffee", "Wwwwwwwwwwwwwwwwwwwwwwwwwwww", "Wwwwwwwww Wwwwwwww Wwwwwwwww"]:
			OfficePlay.write_sign_paper(paper, firm_name, line)
			var under: float = -0.148
			for row: String in ["Firm", "Ask", "Line"]:
				var label: Label3D = paper.get_node(row) as Label3D
				var what: String = "%s for \"%s\" and \"%s\"" % [row, firm_name, line]
				if label.text == "":
					continue
				var size: Vector2 = label.font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, label.width, label.font_size, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE) * label.pixel_size
				check(label.position.z >= under, "%s is under what is above it (%.3f, %.3f)" % [what, label.position.z, under])
				check(size.x <= 0.200, "%s is no wider than the paper (%.3f)" % [what, size.x])
				check(label.pixel_size * label.font_size >= 0.011, "%s can be read (%.4f)" % [what, label.pixel_size * label.font_size])
				under = label.position.z + size.y
			check(under <= 0.146, "\"%s\" and \"%s\" end on the paper (%.3f)" % [firm_name, line, under])
			if firm_name == "IT" and line == "":
				first = (paper.get_node("Ask") as Label3D).position.z
			if firm_name == "Norrbo Servers":
				check((paper.get_node("Ask") as Label3D).position.z >= first, "a longer name does not push the question up")
	scene.free()


## Inside a sentence a thing has its article, in every place there is.
func test_things_are_named_as_people_do() -> void:
	equal(DeviceNames.in_text("Fibre box"), "the fibre box", "in the middle")
	equal(DeviceNames.first("Fibre box"), "The fibre box", "at the start")
	equal(DeviceNames.fill("{a} has no power. {a} is off, and {a} too.", {"a": "Fibre box"}), "The fibre box has no power. The fibre box is off, and the fibre box too.", "both")
	equal(DeviceNames.in_text("PC-1"), "PC-1", "a name of its own")
	var h: GameHost = wired("bas")
	for id: String in h.get_state()["devices"]:
		var label: String = str(h.get_state()["devices"][id].get("label", ""))
		if label == "":
			continue
		var inside: String = DeviceNames.in_text(label)
		var own: bool = RegEx.create_from_string("[0-9]|^[A-Z]{2}").search(label) != null
		equal(inside.begins_with("the ") or inside.contains("'s ") or own, true, "%s (%s) is said as: %s" % [label, id, inside])


func test_the_leaves() -> void:
	# Day 0 is 28 January 2008.
	for pair: Array in [[0, 0.0], [90, 0.0], [120, 0.5], [150, 1.0], [220, 1.0], [280, 0.0], [330, 0.0], [380, 0.0]]:
		var found: float = SeasonLight.leaves_for(int(pair[0]))
		equal(found >= 0.5 if float(pair[1]) == 0.5 else is_equal_approx(found, float(pair[1])), true, "day %d: %.2f" % [pair[0], found])
	equal([SeasonLight.autumn_for(120), SeasonLight.autumn_for(245) > 0.1], [0.0, true], "they turn in September")


## A cable lies on the router and on the ribbed mat, and does not go through them.
func test_the_counter_in_the_office() -> void:
	var room: Node = (load("res://game/places/office.tscn") as PackedScene).instantiate()
	for model: String in ["Model", "ModelR8"]:
		equal(room.get_node("Firm/Router/" + model).has_meta("cable_case"), true, model + " is something to go round")
	var high: float = 0.0
	for surface: Array in room.get_meta("cable_surfaces") as Array:
		if (surface[0] as Rect2).has_point(Vector2(1.72, 1.32)):
			high = maxf(high, float(surface[1]))
	equal(high > 0.95, true, "on the mat, and not in it")
	room.free()


## One article, never two and never none, wherever the name stands.
func test_one_article() -> void:
	for row: Array in [["The {name} is broken.", "The Tallnet R5 from the attic is broken."], ["Take the {name} out.", "Take the Tallnet R5 from the attic out."],
			["{name} is broken.", "The Tallnet R5 from the attic is broken."], ["It is in {name}.", "It is in the Tallnet R5 from the attic."]]:
		equal(DeviceNames.fill(str(row[0]), {"name": "Tallnet R5 from the attic"}), row[1], str(row[0]))
	for row: Array in [["The {name} is broken.", "Rolf's old switch is broken."], ["Take the {name} out.", "Take Rolf's old switch out."],
			["{name} is broken.", "Rolf's old switch is broken."], ["It is in {name}.", "It is in Rolf's old switch."]]:
		equal(DeviceNames.fill(str(row[0]), {"name": "Rolf's old switch"}), row[1], str(row[0]))
	equal(DeviceNames.fill("The {name} is broken.", {"name": "Tallnet S8"}), "The Tallnet S8 is broken.", "a make and model")
	equal(DeviceNames.fill("The {name} is broken.", {"name": "Fibre box"}), "The fibre box is broken.", "in small letters")
