extends "res://tests/screen_test.gd"
## Everything that can be said while the player sits at a screen, with the longest task and
## a full note of numbers beside it: nothing may cover anything else.
##   godot --headless --path . --script res://tests/ui_smoke_hud.gd [-- picture folder]

const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(3440, 1440), Vector2i(3840, 2160), Vector2i(1280, 800), Vector2i(1280, 1024)]

var _checks: int = 0
var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var friend: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json"))
	var said: Array[String] = []
	_collect(friend, said)
	var tasks: Array = []
	for step: String in friend["online"]:
		var words: Variant = friend["online"][step]
		if words is Dictionary and (words as Dictionary).has("task"):
			tasks.append([words["task"], words["where"], words["say"]])
			tasks.append([words["task"], words["where"], words.get("ask", words["say"])])
	tasks.sort_custom(func(a: Array, b: Array) -> bool: return (str(a[0]) + str(a[1])).length() > (str(b[0]) + str(b[1])).length())
	# Every note there is, with values as long as they get. The longest one stands beside every line he says.
	var notes: Array[PackedStringArray] = []
	for text: String in (friend["notes"] as Dictionary).values():
		notes.append(_filled(text).split("\n\n", false))
	notes.sort_custom(func(x: PackedStringArray, y: PackedStringArray) -> bool: return "\n".join(x).count("\n") > "\n".join(y).count("\n"))
	for view: Vector2i in SIZES:
		root.size = view
		var hud := Hud.new()
		root.add_child(hud)
		await process_frame
		hud.set_side(true)
		for note: PackedStringArray in notes:
			hud.set_facts(note, {})
			await process_frame
			var paper: Control = hud.get("_sticky") as Control
			for block: String in note:
				for row: String in paper.call("_rows_of", block) as PackedStringArray:
					var wide: float = (paper.get("hand") as Font).get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, int(paper.call("_size_px"))).x
					_check(wide <= paper.size.x - 20.0 * hud.unit(), "%s: a row that fits the note: %s" % [view, row])
			_check(paper.position.y + paper.size.y <= view.y, "%s: the whole note is on the screen: %s" % [view, note])
		hud.set_facts(notes[0], {})
		for task: Array in tasks:
			await _say(hud, task[0], task[1], task[2], view)
		for text: String in said:
			await _say(hud, tasks[0][0], tasks[0][1], text, view)
		await _passing(hud, view)
		await _beside_the_tags(hud, view)
		hud.clear_speech()
		await process_frame
		_check((hud.get("_card_where") as Control).visible and (hud.get("_sticky") as Control).modulate.a == 1.0, "%s: all is back afterwards" % view)
		hud.queue_free()
		await process_frame
	print("UI_HUD_OK checks=%d" % _checks if _failed == 0 else "UI_HUD_FAILED %d of %d" % [_failed, _checks])
	quit(0 if _failed == 0 else 1)


func _collect(value: Variant, into: Array[String]) -> void:
	if value is String and (value as String).length() > 90:
		into.append(value)
	elif value is Array:
		for part: Variant in value:
			_collect(part, into)
	elif value is Dictionary:
		for key: String in value:
			_collect(value[key], into)


func _say(hud: Hud, task: String, where: String, text: String, view: Vector2i) -> void:
	var names: Dictionary = {"who": "Ingegerd", "wan": "203.0.113.101"}
	hud.set_step(task.format(names), where.format(names), "F1: Jocke says it again")
	hud.speak("Jocke", text.format(names), 5.0)
	await process_frame
	await process_frame
	var speech: Rect2 = (hud.get("_speech") as Control).get_rect()
	var card: Rect2 = (hud.get("_card") as Control).get_rect()
	if not (hud.get("_card") as Control).visible:
		card = Rect2()
	var sticky := hud.get("_sticky") as Control
	var label: String = "%s: %s" % [view, text.left(60)]
	_check(speech.position.y >= card.end.y, "under the task, " + label)
	_check(sticky.modulate.a == 0.0 or (speech.position.y >= sticky.get_rect().end.y and sticky.position.y >= card.end.y), "under the note, " + label + " (note %s to %s, said from %s, card to %s)" % [sticky.position.y, sticky.get_rect().end.y, speech.position.y, card.end.y])
	_check(speech.end.y <= hud.get_viewport_rect().size.y, "above the bottom, " + label)
	_check((hud.get("_speech_label") as Label).size.y >= float((hud.get("_speech_label") as Label).get_minimum_size().y), "all of it, " + label)


## The strip about something that just happened: all of every long line, inside the screen and beside
## the column.
func _passing(hud: Hud, view: Vector2i) -> void:
	var lines: Array[String] = []
	for file: String in DirAccess.get_files_at("res://data"):
		if file.ends_with(".json"):
			_collect(JSON.parse_string(FileAccess.get_file_as_string("res://data/" + file)), lines)
	lines.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for side: bool in [true, false]:
		hud.set_side(side)
		for text: String in lines.filter(func(line: String) -> bool: return line.length() < 420).slice(0, 60):
			hud.say(_filled(text), 5.0)
			await process_frame
			var room: Vector2 = hud.get_viewport_rect().size  # smaller windows show the same picture smaller
			var strip: Rect2 = (hud.get("_line") as Control).get_rect()
			var label := hud.get("_line_label") as Label
			var what: String = "%s, %s: %s" % [view, "at a screen" if side else "walking", text.left(60)]
			_check(strip.position.x >= (hud.column_room() if side else 0.0) and strip.end.x <= room.x, "the strip is inside the screen, %s to %s, " % [strip.position.x, strip.end.x] + what)
			_check(strip.position.y >= 0.0 and strip.end.y <= room.y, "from top to bottom, " + what)
			_check(label.size.y >= label.get_minimum_size().y and label.get_visible_line_count() == label.get_line_count(), "all of the strip, " + what)
			hud.set_prompt("Router", true, _filled(text).left(120))
			await process_frame
			_check((hud.get("_tag") as Control).get_rect().end.x <= room.x, "the tag is inside the screen, %s, " % (hud.get("_tag") as Control).get_rect().end.x + what)
			hud.set_prompt("", false)
	hud.clear_say()
	hud.set_side(true)


## The yellow tags in the room are read whole or not there at all, and what a click does never lies over one. The head turns past the tag,
## a little at a time.
func _beside_the_tags(hud: Hud, view: Vector2i) -> void:
	var camera := Camera3D.new()
	camera.fov = 68.0
	root.add_child(camera)
	camera.current = true
	var marks := GuideMarks.new()
	root.add_child(marks)
	var thing := Vector3(0.2, -0.3, -1.6)
	var round_it := PackedVector3Array()
	for corner: int in 8:
		round_it.append(AABB(thing - Vector3(0.1, 0.06, 0.1), Vector3(0.2, 0.12, 0.2)).get_endpoint(corner))
	hud.set_side(false)
	for around: bool in [true, false]:
		var mark: Dictionary = {"text": "the phone rings", "at": thing, "kind": "phone", "targets": ["phone"]}
		if around:
			mark["around"] = round_it
		marks.show_marks([mark] as Array[Dictionary])
		hud.set_prompt("Sit down at PC-1", true)
		await process_frame
		var cut: String = ""
		var covered: String = ""
		var lost: String = ""
		var seen: int = 0
		for turn: int in range(-70, 71):
			for down: int in [-14, 0, 8]:
				camera.rotation_degrees = Vector3(down, turn, 0)
				marks.call("_place")
				var there: Array[Rect2] = marks.each_on_screen(camera)
				hud.set_marks(there)
				var room: Vector2 = root.get_visible_rect().size
				var at: Vector2 = camera.unproject_position(thing)
				if there.is_empty() or not Rect2(Vector2.ZERO, room).intersects(there[0]):
					if not camera.is_position_behind(thing) and Rect2(Vector2.ZERO, room).has_point(at):
						lost = "%d, %d" % [turn, down]
					continue
				seen += 1
				if not Rect2(Vector2.ZERO, room).encloses(there[0]):
					cut = "%d, %d: %s" % [turn, down, there[0]]
				var prompt: Rect2 = (hud.get("_tag") as Control).get_rect()
				if prompt.intersects(there[0]) or not Rect2(Vector2.ZERO, room).encloses(prompt):
					covered = "%d, %d: %s and %s" % [turn, down, prompt, there[0]]
		var what: String = "%s, %s" % [view, "with a string" if around else "without one"]
		_check(seen > 40, "%s: the tag is seen, %d times" % [what, seen])
		_check(cut == "", "%s: a tag is whole: %s" % [what, cut])
		_check(lost == "", "%s: and there as long as its place is in the picture: %s" % [what, lost])
		_check(covered == "", "%s: the prompt is not over it: %s" % [what, covered])
	hud.set_marks([] as Array[Rect2])
	hud.set_prompt("", false)
	hud.set_side(true)
	marks.free()
	camera.free()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		if _failed < 20:
			print("FAILED ", what)


func _filled(text: String) -> String:
	var out: String = text
	for pair: Array in [["who", "Ingegerd"], ["machine", "192.168.10.133"], ["memory", "512"], ["disk", "40"], ["door", "TCP 22 and TCP 80"], ["ports_text", "port 14 and port 17"],
			["port_should", "a trunk with VLAN 10 (Servers)"], ["vlan_text", "VLAN 10 (Servers)"], ["free_lan_text", "a LAN port of its own"], ["rule_door", "port 28500"], ["rule_no", "12"],
			["net_port", "2"], ["link_port", "17"], ["tag", "10"], ["new_vlan", "10"], ["idle_pc", "PC-1"], ["plan", "Företag"]]:
		out = out.replace("{%s}" % pair[0], pair[1])
	var rest := RegEx.create_from_string("\\{[a-z_]+\\}")
	return rest.sub(out, "255.255.255.0", true)
