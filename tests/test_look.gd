extends "res://tests/case.gd"
## What the garage looks like, as far as it can be counted: every machine has its lead, no
## lead ends in the air, the writing keeps its gaps, and the notes are not one block of text.

const ROOM := "res://game/garage/garage.tscn"
const LONGEST_PARAGRAPH := 560
const SHELF_END := -0.170


func test_every_machine_with_a_plug_has_its_lead() -> void:
	var room: Node = (load(ROOM) as PackedScene).instantiate()
	var firm: Node = room.get_node("Firm")
	for lead: String in ["PcPowerCable", "MonitorPowerCable", "SwitchPowerCable", "OldRouterLead/Cable", "ArmLampCable", "RadiatorCable",
			"TableLead", "Pc2PowerCable", "TubePowerCable", "StripFeed/Cable", "CandleCord/Cable", "Pc2VgaCable", "Pc2KeyboardCable", "Pc2MouseCable"]:
		check(firm.has_node(lead), "there is a %s" % lead)
	# Nothing shares a socket in the strip.
	var taken: Array[Vector3] = []
	for plug: Node in firm.find_children("Plug?", "Node3D", true, false):
		var node := plug as Node3D
		# The two old ones are parts of the strip's own model.
		var at: Vector3 = (node.get_parent() as Node3D).transform * (node as MeshInstance3D).get_aabb().get_center() if node.get_parent().name == &"PowerStrip" else node.position
		check(not taken.any(func(other: Vector3) -> bool: return other.distance_to(at) < 0.03), "%s has a socket of its own" % firm.get_path_to(plug))
		taken.append(at)
	room.free()


func test_no_lead_stands_in_the_air() -> void:
	var room: Node = (load(ROOM) as PackedScene).instantiate()
	for part: Node in room.get_node("Firm").find_children("*Cable", "MeshInstance3D", true, false):
		if not part is CableRun:
			continue
		for point: Vector3 in part.get("points") as PackedVector3Array:
			check(point.x > -1.92 and point.x < 1.8 and point.z > -3.0 and point.y >= 0.0, "%s stays inside the walls (%s)" % [part.name, point])
	# The screen's leads begin at its back, not behind it in the room.
	var monitor: Node3D = room.get_node("Firm/Pc1Monitor") as Node3D
	for lead: String in ["VgaCable", "MonitorPowerCable"]:
		var points: PackedVector3Array = room.get_node("Firm/" + lead).get("points")
		var nearest: float = minf(points[0].distance_to(monitor.position), points[-1].distance_to(monitor.position))
		check(nearest < 0.45, "%s reaches the screen (%.2f m)" % [lead, nearest])
	room.free()


func test_no_loose_end_lies_on_the_bench() -> void:
	var room: Node = (load(ROOM) as PackedScene).instantiate()
	for point: Vector3 in room.get_node("Firm/LooseCat5e").get("points") as PackedVector3Array:
		check(point.y < 0.6, "the end of the cable box stays on the floor (%s)" % point)
	# The shelf over the bench ends at x = -0.170.
	var router: Node3D = room.get_node("Firm/Router5") as Node3D
	var right: float = -INF
	for part: Node in router.find_children("*", "MeshInstance3D", true, false):
		if (part as MeshInstance3D).mesh == null:
			continue
		var at := Transform3D.IDENTITY
		var node: Node3D = part as Node3D
		while node.get_parent() is Node3D and node != room.get_node("Firm"):
			at = node.transform * at
			node = node.get_parent() as Node3D
		right = maxf(right, (at * (part as MeshInstance3D).mesh.get_aabb()).end.x)
	check(right <= SHELF_END, "the new router stands on its shelf (%.3f)" % right)
	room.free()


func test_what_the_family_keeps_stays_in_front_of_the_wall() -> void:
	var room: Node = (load(ROOM) as PackedScene).instantiate()
	for thing: String in ["ChildBike", "Skis", "LeafRake", "WindowSash", "Kicksled", "ToolBoard", "GardenHose", "CarpetStrip"]:
		var holder: Node3D = room.get_node("Family/" + thing) as Node3D
		var furthest: float = -INF
		for part: Node in holder.find_children("*", "MeshInstance3D", true, false):
			if (part as MeshInstance3D).mesh == null:
				continue
			for corner: Vector3 in (part as MeshInstance3D).mesh.get_faces():
				furthest = maxf(furthest, (holder.transform * (part as Node3D).transform * corner).x)
		check(furthest <= 1.801, "%s does not go into the wall (%.3f)" % [thing, furthest])
		check(holder.find_children("*", "Interactable", true, false).is_empty(), "%s is nothing to click" % thing)
	room.free()


func test_the_candlestick_comes_down_when_january_is_over() -> void:
	var room: Node = (load(ROOM) as PackedScene).instantiate()
	var season: Node = (load("res://game/garage/season_light.gd") as GDScript).new()
	season.call("setup", room)
	for entry: Array in [[0, true], [3, true], [4, false], [34, false], [90, false]]:
		season.call("set_day", entry[0])
		for thing: String in ["AdventCandlestick", "CandlestickLight", "CandleCord"]:
			equal((room.find_child(thing, true, false) as Node3D).visible, entry[1], "%s on day %d" % [thing, entry[0]])
	season.free()
	room.free()


func test_a_router_on_the_shelf_has_no_light() -> void:
	var view := DeviceView.new()
	view.set_plugged_in(false)
	check(not view.is_powered(), "without its lead it is dark")
	view.set_powered(false, true)
	view.set_powered(true, true)
	check(not view.is_powered(), "and stays dark when the power comes back")
	view.set_plugged_in(true)
	check(view.is_powered(), "with the lead in it is on")
	view.free()


func test_notes_are_read_in_paragraphs() -> void:
	for file: String in DirAccess.get_files_at("res://data/notes"):
		var note: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/notes/" + file)) as Dictionary
		for key: String in ["in_game", "cisco", "linux", "left_out"]:
			var part: Variant = note.get(key, "")
			var text: String = str((part as Dictionary).get("text", "")) if part is Dictionary else str(part)
			for paragraph: String in text.split("\n\n"):
				check(paragraph.length() <= LONGEST_PARAGRAPH, "%s, %s: a paragraph of %d letters" % [file, key, paragraph.length()])
				check(paragraph == paragraph.strip_edges() and not paragraph.contains("\n"), "%s, %s: nothing but whole blank lines" % [file, key])


func test_a_space_can_be_seen() -> void:
	var hand: Font = PaperTheme.hand_font()
	for font_size: int in [PaperTheme.SIZE_HAND_SMALL, PaperTheme.SIZE_HAND]:
		var gap: float = _wide(hand, "t R", font_size) - _wide(hand, "tR", font_size)
		check(gap >= font_size * 0.3, "handwriting at %d has %.1f pixels between words" % [font_size, gap])
	for font_size: int in [18, 20, 24]:
		equal(_wide(PaperTheme.mono_font(), "          ", font_size), _wide(PaperTheme.mono_font(), "ipconfig<>", font_size), "columns stay in line at %d" % font_size)


func test_the_opened_calendar_has_the_same_red_days_as_the_wall() -> void:
	var page := CalendarSheet.MonthPage.new()
	# March 2008 begins on a Saturday. Easter Day is the 23rd.
	page.first_weekday = 5
	page.red = WallCalendar.holidays(2008, 3).keys()
	for entry: Array in [[20, false], [21, true], [22, false], [23, true], [24, true], [25, false], [30, true]]:
		equal(page.is_red(entry[0]), entry[1], "%d March" % entry[0])
	page.free()


func _wide(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
