extends "res://tests/case_sawmill.gd"
## The drawings of the networks the firm looks after, on the wall by the desk: which there are, where they hang, and
## what comes home in the pocket.


func _pocket(h: GameHost) -> Array:
	return WallSheets.pocket(h.get_state())


## Out to the clinic again, whatever day it is.
func _visit(h: GameHost) -> void:
	OutWork.leave(h._sim)
	h._sim.place = "clinic"
	OutWork.arrive(h._sim)


func _hangs(h: GameHost) -> Array[String]:
	return WallSheets.pinned(h.get_state())


func test_the_wall_moves_with_the_desk() -> void:
	var h: GameHost = clinic(true)
	equal(WallSheets.wall_place(firm(h)), "garage", "by the bench until there is an office")
	check(not WallSheets.sheets(h.get_state()).has("garage"), "nobody needs a drawing of the room they stand in")
	for customer: String in firm(h)["customers"]:
		equal(WallSheets.sheets(h.get_state()).has(customer), str(firm(h)["customers"][customer]["state"]) in ["invoiced", "paid"], "%s, whose machine we have" % customer)
	h._sim.firm.office.desk = "mirrors"
	var hangs: Array[String] = WallSheets.sheets(h.get_state())
	check(hangs.has("garage"), "at the office the garage has one too (%s)" % [hangs])


func test_a_drawing_comes_home_in_the_pocket() -> void:
	var h: GameHost = clinic(true)
	does(h, GoCommand.new("garage"))
	equal([_pocket(h), _hangs(h).has("clinic")], [[], false], "nothing was drawn, so nothing is brought")
	_visit(h)
	does(h, LookCommand.new("k_rec"))
	refused(h.submit(PinSheetCommand.new("clinic")), "NO_SUCH_SHEET", "it is in the hand, at the customer's", "sheet")
	does(h, GoCommand.new("garage"))
	equal([_pocket(h), _hangs(h).has("clinic")], [["clinic"], false], "in the pocket")
	reloaded(h)
	refused(h.submit(PinSheetCommand.new("mill")), "NO_SUCH_SHEET", "not one that nobody has drawn", "sheet")
	does(h, PinSheetCommand.new("clinic"))
	equal([_pocket(h), _hangs(h).has("clinic")], [[], true], "and on the wall")
	refused(h.submit(PinSheetCommand.new("clinic")), "NO_SUCH_SHEET", "once", "sheet")
	reloaded(h)
	# The next visit takes it along.
	_visit(h)
	check(_hangs(h).has("clinic"), "it hangs there for whoever is on the phone")
	does(h, GoCommand.new("garage"))
	equal(_pocket(h), ["clinic"], "and is brought again")
	var at: int = int(firm(h)["clock"])
	does(h, PinSheetCommand.new("clinic"))
	equal(int(firm(h)["clock"]), at, "it takes no time")


func test_nobody_has_to() -> void:
	var h: GameHost = clinic(true)
	does(h, LookCommand.new("k_rec"))
	does(h, GoCommand.new("garage"))
	var step_before: String = Guide.step(h.get_state())
	does(h, PinSheetCommand.new("clinic"))
	equal(Guide.step(h.get_state()), step_before, "no step waits for it")
	_visit(h)
	does(h, GoCommand.new("garage"))
	_visit(h)
	equal([_pocket(h), _hangs(h).has("clinic")], [[], true], "it was hung up on the way out")
	does(h, GoCommand.new("garage"))
	end_day(h)
	equal([_pocket(h), _hangs(h).has("clinic")], [[], true], "or before going to bed")


func test_the_mill_too() -> void:
	var h: GameHost = shown_round()
	equal(WallSheets.wall_place(firm(h)), "office", "there is a desk at the office")
	does(h, LookCommand.new("m_office"))
	does(h, GoCommand.new("garage"))
	refused(h.submit(PinSheetCommand.new("mill")), "NO_SUCH_SHEET", "the wall is not here", "sheet")
	equal(_pocket(h), ["mill"], "still in the pocket")
	does(h, GoCommand.new("office"))
	does(h, PinSheetCommand.new("mill"))
	var hangs: Array[String] = _hangs(h)
	for sheet: String in ["garage", "clinic", "mill"]:
		check(hangs.has(sheet), "%s hangs there (%s)" % [sheet, hangs])


func test_what_is_drawn_at_the_school_is_kept() -> void:
	var h: GameHost = (load("res://tests/case_school.gd") as GDScript).new().call("school") as GameHost
	does(h, LookCommand.new("s_box"))
	does(h, LookCommand.new("s_pc12"))
	var school: Dictionary = firm(h)["school"]
	equal([school["looked"], str(school["seen_ip"]["s_box"])], [["s_box", "s_pc12"], str(device(h, "s_box")["lan"]["ip"])], "on the drawing, with the address")
	reloaded(h)
	does(h, GoCommand.new("garage"))
	equal(_pocket(h), ["school"], "and brought home")
	for broken: Variant in [4, {"s_box": 1}, {"s_box": {"ip": "1"}}, {"s_box": {"ip": "1", "was": [3]}}]:
		var bad: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
		bad["firm"]["school"]["looked"] = broken
		check(not host().load_save(bad), "a drawing like %s is refused" % [broken])


func test_saves() -> void:
	var h: GameHost = clinic(true)
	does(h, LookCommand.new("k_rec"))
	does(h, GoCommand.new("garage"))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	(saved["firm"] as Dictionary).erase("pocket")
	var old: GameHost = host()
	check(old.load_save(saved), "a save from before the wall loads")
	equal([_pocket(old), _hangs(old).has("clinic")], [[], true], "and its drawings hang there")
	for broken: Variant in ["clinic", [3], ["micke"], ["clinic", "clinic"], ["nobody"]]:
		var bad: Dictionary = saved.duplicate(true)
		bad["firm"]["pocket"] = broken
		check(not host().load_save(bad), "a pocket like %s is refused" % [broken])


## Every sheet there can be has a place of its own on both walls, and none hides more than a corner of another.
func test_there_is_room_for_all() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/wall.json")) as Dictionary
	check((data["office"]["next"] as Array).size() >= 4 and (data["office"]["drawings"] as Array).size() >= Zeb.all_order().size(), "the rest of chapter 1, and everybody Zeb can call from, each have a place at the office")
	for which: String in data:
		var papers: Dictionary = data[which]["papers"]
		var free: Array = (data[which]["next"] as Array) + (data[which]["drawings"] as Array)
		var all: Array = papers.keys() + range(free.size()).map(func(i: int) -> String: return "next %d" % i)
		var boxes: Dictionary = {}
		for id: String in all:
			var spot: Dictionary = papers[id] if papers.has(id) else free[int(id.trim_prefix("next "))]
			var size := Vector2(float(spot["wide"]), float(spot["wide"]) * (1.413 if id.begins_with("contract") else 0.317 if float(spot["wide"]) < 0.4 else 0.568))
			boxes[id] = Rect2(Vector2(float(spot["at"][0]), float(spot["at"][1])) - size * 0.5, size)
			check((boxes[id] as Rect2).end.y < 2.32 and (boxes[id] as Rect2).position.y > 1.2, "%s in the %s is between the desk and the frieze" % [id, which])
		for a: String in boxes:
			for b: String in boxes:
				if a < b:
					var both: float = (boxes[a] as Rect2).intersection(boxes[b]).get_area()
					var least: float = minf((boxes[a] as Rect2).get_area(), (boxes[b] as Rect2).get_area())
					check(both < least * 0.13, "%s and %s in the %s cover %d%% of each other" % [a, b, which, int(both / least * 100.0)])
