extends "res://tests/save_player.gd"
## Saves from before, with what is still switched off both off and on, and saves that somebody has changed by hand.
## On every run a few of each. All of it: tests/save_long.sh.

const DIR := "res://tests/saves/"
## What went through once, or stopped with an error.
const ONCE: Array = [["firm|months|0|lines|0|amount", {"x": 1}], ["firm|months|0|lines|0|text", null], ["firm|zeb|asked|0", null], ["firm|zeb|done|0|billed", null],
		["firm|zeb|call|told|at", null], ["firm|reply|at", null], ["firm|customers|gittan|trouble", {"x": 1}], ["devices|pc1|ports|eth0", {"x": 1}], ["devices|pc1|name", null], ["devices|pc1|present", {"x": 1}],
		["devices|b_box|nat", []], ["isp", {"x": 1}], ["cables|0|id", {"x": 1}], ["next_cable_id", []], ["devices|b_box|started", {"x": 1}],
		["devices|b_box|name", {"x": 1}], ["devices|router5|rules|0|id", "x"], ["firm|book|0|text", {"x": 1}], ["firm|customers|micke|granted|want", {"x": 1}], ["firm|day", -7], ["firm|clinic|cut", [{"thing": "guest_out", "day": 100, "minutes": 0, "for": "later", "back": {"x": 1}}]], ["firm|months|0|month", {"x": 1}]]
## Parts of a save that a hand could change, and that are new enough to be worth trying one by one.
const NEW_PARTS: Array = ["firm|zeb", "firm|school", "firm|staff", "firm|errands", "firm|lines", "place"]
const WRONG: Array = [null, "x", -7, 3.5, true, [], {}, ["x"], {"x": 1}, 123456789]


## What goes wrong in the scripts while something is tried.
class Errors extends Logger:
	var seen: Array = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _notify: bool, error_type: int, _traces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			seen.append("%s (%s, %s:%d)" % [rationale if rationale != "" else code, function, file, line])


func _switch(school: int, zeb: int, applicants: int) -> void:
	OutWork.forced = 1
	MillWork.forced = 1
	Errands.forced = school
	Zeb.forced = zeb
	Staff.forced = applicants


func _files() -> Array:
	var out: Array = []
	for dir: String in [DIR, OS.get_environment("SAVE_DIR")]:
		if dir != "":
			for file: String in DirAccess.get_files_at(dir):
				if file.ends_with(".json"):
					out.append(dir.path_join(file))
	return out


func test_an_older_save_means_the_same_with_everything_off_and_on() -> void:
	if OS.has_environment("SAVE_SEEDS"):
		return
	for path: String in _files():
		var text: String = FileAccess.get_file_as_string(path)
		var wanted: Dictionary = SaveFile.migrate(JSON.parse_string(text) as Dictionary)
		wanted.erase("kept")  # SaveFile.read() strips disk-write metadata before load_save()
		var first: Dictionary = {}
		var had_staff: bool = str((wanted["firm"].get("staff", {}) as Dictionary).get("hired", "")) != "" or bool((wanted["firm"].get("staff", {}) as Dictionary).get("looking", false))
		var turns: Array = range(8) if OS.has_environment("SAVE_DIR") else [0, 7]
		if had_staff:
			turns.reverse()
		for turn: int in turns:
			_switch(turn & 1, (turn >> 1) & 1, (turn >> 2) & 1)
			var h: GameHost = host()
			var at: String = "%s with %d" % [path.get_file(), turn]
			if not h.load_save(JSON.parse_string(text) as Dictionary):
				check(false, at + ": refused")
				continue
			var staff_put_away: bool = had_staff and ((turn >> 2) & 1) == 0
			if first.is_empty() and not staff_put_away:
				first = h.to_save()
				var found: Array = []
				_differences(JSON.parse_string(JSON.stringify(wanted)), JSON.parse_string(JSON.stringify(first)), "", found)
				# What an older save does not say yet is added. Nothing it says is changed.
				for one: String in found:
					# Rolf offered his old box too early in one build, and that is taken back: see MillWork.forget_early_offer().
					if one.begins_with("/firm/mill/asked:") and (wanted["firm"]["mill"]["asked"] as Array).filter(func(line: String) -> bool: return line != "copper") == h._sim.firm.mill.asked:
						continue
					# The same build wrote down the boxes of a place that nobody had been to.
					var part: PackedStringArray = one.get_slice(":", 0).split("/")
					if part[1] == "devices" and not (wanted["place"]["known"] as Array).has(wanted["devices"].get(part[2], {}).get("site", NetworkSim.GARAGE)):
						continue
					# A converter that hung where none can hang is moved to a place where one can: see MillGlass.move_old_boxes().
					if one.begins_with("/firm/mill/glass/boxes/") and _box_was_moved(wanted, first, part[5]):
						continue
					# Rolf's old switch was renamed from "Tallnet S8 from Rolf" to "Rolf's old switch" in shop.json.
					if part.size() == 5 and part[1] == "firm" and part[2] == "orders" and part[4] == "name" and one.contains("\"Tallnet S8 from Rolf\", and after loading \"Rolf's old switch\""):
						continue
					# The box on the wall was called after the new office, long after it had become ours.
					if part == PackedStringArray(["", "devices", "o_fibre", "name"]) and one.contains("\"Fibre box at the new office\", and after loading \"Fibre box at our office\""):
						continue
					# Barbro does not come in May any more, for whoever had not met her yet: see WalkIn.load_save().
					if one == "/firm/walk_in/next_day: %s, and after loading %s" % [float(WalkIn.value("may_first")), float(WalkIn.value("first_day"))]:
						continue
					check(one.contains(": \"<nothing>\", and"), "%s: %s" % [at, one])
			if staff_put_away:
				# Staff.put_away() intentionally clears hired staff and resets monthly school contract when open_applicants is off.
				equal(h._sim.firm.staff.hired, "", at + ": hired staff put away")
				check(not h._sim.firm.staff.looking, at + ": note put away")
				_same(h.to_save(), _again(h).to_save(), "the save " + path, at)
			else:
				_same(first, h.to_save(), "the save " + path, at)
			_same(h.get_state(), _again(h).get_state(), "the state " + path, at)
	_switch(-1, -1, -1)


## Version 8 came in two shapes: with the fibre put up by hand, and with the clinic's autumn but without that. Version 9 has both. None of them
## knows of the computers' own firewalls or of the night.
func test_versions_8_and_9_get_what_came_after_them() -> void:
	for one: Array in [["v8_fibre_up", 8, ""], ["v8_care_no_glass", 8, Care.XRAY], ["v9_care_copy", 9, Care.COPY]]:
		var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "%s.json" % one[0]))
		var kept: Dictionary = old.duplicate(true)
		equal(int(old["version"]), one[1], "%s: its version" % one[0])
		equal((old["firm"]["mill"] as Dictionary).has("glass"), one[0] != "v8_care_no_glass", "%s: its shape" % one[0])
		var h: GameHost = host()
		if not h.load_save(old):
			check(false, "%s: refused" % one[0])
			continue
		equal(old, kept, "%s is not changed itself" % one[0])
		var now: Dictionary = h.to_save()
		equal(int(now["version"]), SaveFile.VERSION, "%s is saved as the new kind" % one[0])
		equal(now["firm"]["mill"]["glass"]["ends"], {"office": "m_fo/fibre", "saw": "m_fs/fibre"}, "%s: the fibre is up" % one[0])
		equal(h._sim.firm.care.is_on(), one[2] != "", "%s: the clinic's autumn" % one[0])
		if one[2] == "":
			check(not (now["firm"] as Dictionary).has("care") and not (now["devices"]["pc1"] as Dictionary).has("guard"), "%s: nothing of it has begun" % one[0])
			continue
		var care: Care = h._sim.firm.care
		equal([care.stage, care.night, care.plan, care.list], [one[2], {}, {}, []], "%s: the evening, and no night yet" % one[0])
		equal([now["devices"]["k_rec"]["guard"], now["devices"]["k_rec"]["ill"]], [{"on": false, "open": []}, false], "%s: no firewall on the computers" % one[0])
		if one[2] == Care.COPY:
			equal([care.copies.size(), care.copies[0]["bad"], care.copies[0]["tried_back"], care.agreed], [1, [], h._sim.firm.day, "copy_treat"], "%s: the copy" % one[0])
			equal(now["devices"]["m_saw"]["patch"], 1, "%s: what was installed" % one[0])


## Only a box in a place that is refused now may be moved, and only to one that is not.
func _box_was_moved(wanted: Dictionary, now: Dictionary, id: String) -> bool:
	var old: Dictionary = wanted["firm"]["mill"]["glass"]["boxes"][id]
	var new: Dictionary = now["firm"]["mill"]["glass"]["boxes"][id]
	for key: String in old:
		if not key in ["wall", "along", "up"] and JSON.stringify(old[key]) != JSON.stringify(JSON.parse_string(JSON.stringify(new[key]))):
			return false
	return old["wall"] != "" and MillGlass.why_not_there(old["wall"], int(old["along"]), int(old["up"])) != "" \
			and MillGlass.why_not_there(new["wall"], int(new["along"]), int(new["up"])) == ""


func _again(h: GameHost) -> GameHost:
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "and again")
	return out


## Somebody has played with a part that is switched off afterwards. The game goes on without it.
func test_a_save_from_when_it_was_on_goes_on_when_it_is_off() -> void:
	if OS.has_environment("SAVE_SEEDS"):
		return
	var starts: Dictionary = {}
	var is_long: bool = OS.has_environment("SAVE_DIR")
	for id: String in (Zeb.order() if is_long else ["two"]):
		starts["zeb at " + id] = JSON.stringify(on_phone(id).to_save())
	starts["zeb has written"] = JSON.stringify(written().to_save())
	starts["the papers"] = JSON.stringify(begun().to_save())
	starts["agneta"] = JSON.stringify(daytime().to_save())
	for who: String in (Array(Staff.FIRST) if is_long else ["dragan"]):
		starts["hired " + who] = JSON.stringify(with(who).to_save())
	for label: String in starts:
		_switch(0, 0, 0)
		var h: GameHost = host()
		if not h.load_save(JSON.parse_string(starts[label]) as Dictionary):
			check(false, label + ": refused when it is off")
			continue
		play_on(h, 5, 5, label + ", switched off")
		var last: int = h._sim.firm.day
		for day: int in (20 if is_long else 8):
			h.submit(EndDayCommand.new(h._sim.firm.day + 1))
		check(h._sim.firm.day > last, label + ": the days go on")
		_read_back(h, label + ", switched off, some days later")
	_switch(-1, -1, -1)


## Whatever has been changed by hand: the save is refused, or it is a game that can be shown, saved and played on.
func test_a_save_changed_by_hand_is_refused_or_whole() -> void:
	var errors := Errors.new()
	OS.add_logger(errors)
	var kinds: Dictionary = {}
	for label: String in ["two", "hired"]:
		if OS.has_environment("SAVE_ONLY") and OS.get_environment("SAVE_ONLY") != label:
			continue
		var text: String = JSON.stringify((_in_the_middle() if label == "two" else with("dragan")).to_save())
		var paths: Array = []
		_paths(JSON.parse_string(text), "", paths)
		rng.seed = maxi(1, OS.get_environment("SAVE_FIRST").to_int())
		var tried: Array = _one_of_each(paths, JSON.parse_string(text)) if OS.has_environment("SAVE_SEEDS") else []
		if tried.is_empty():
			for path: String in paths:
				if NEW_PARTS.any(func(part: String) -> bool: return path.begins_with(part)) and rng.randf() < 0.02:
					tried.append(path)
			for more: int in 15:
				tried.append(_any(paths))
			for one: Array in ONCE if label == "two" else []:
				check(_at(JSON.parse_string(text), one[0]) == null or str(_at(JSON.parse_string(text), one[0])) != "<nothing>", str(one[0]) + " is in the save")
				var spoiled: Dictionary = JSON.parse_string(text)
				_change(spoiled, one[0], one[1])
				check(not host().load_save(spoiled), "refused: %s" % str(one))
		for path: String in tried:
			for wrong: Variant in ([null, -7, {"x": 1}, "x", "<nothing>"] if OS.has_environment("SAVE_SEEDS") else [_any(WRONG + ["<nothing>"])]):
				errors.seen.clear()
				var data: Dictionary = JSON.parse_string(text)
				_change(data, path, wrong)
				var usable: Dictionary = SaveFile.migrate(data)
				var sim := NetworkSim.new(1)
				if not usable.is_empty() and sim.load_save(usable):
					if errors.seen.is_empty():
						_look_for_loss(sim.to_save(), path, wrong, JSON.parse_string(text), errors.seen)
					var h: GameHost = host()
					h._sim = sim
					h.get_state()
					if errors.seen.is_empty():
						h.submit(EndDayCommand.new(sim.firm.day + 1))
						if errors.seen.is_empty() and not host().load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary):
							errors.seen.append("taken, but the evening after it is refused")
				elif not errors.seen.is_empty():
					errors.seen[0] = "refused, after: " + str(errors.seen[0])
				if not errors.seen.is_empty():
					var kind: String = str(errors.seen[0])
					if not kinds.has(kind):
						kinds[kind] = "%s: %s = %s" % [label, path, JSON.stringify(wrong)]
		print("        %s: %d places in the save tried" % [label, tried.size()])
	OS.remove_logger(errors)
	for kind: String in kinds:
		check(false, "%s\n          with %s" % [kind, kinds[kind]])


## What was put there has to be there after loading, or what it means has to be the same as before.
func _look_for_loss(now: Dictionary, path: String, wrong: Variant, before: Dictionary, out: Array) -> void:
	# What is missing is taken as it is in an older save, and a day that cannot be is moved to one that can.
	if (wrong is String and wrong == "<nothing>") or wrong is int:
		return
	wrong = JSON.parse_string(JSON.stringify(wrong))
	var here: Variant = _at(JSON.parse_string(JSON.stringify(now)), path)
	if JSON.stringify(here) in [JSON.stringify(wrong), JSON.stringify(_at(before, path))]:
		return
	var names: PackedStringArray = path.split("|")
	if names[0] == "devices" and names.size() > 1:
		names[1] = "*"
	out.append("taken as something else: %s" % "|".join(Array(names).map(func(part: String) -> String: return "#" if part.is_valid_int() else part)))


func _at(data: Variant, path: String) -> Variant:
	for key: String in path.split("|"):
		if data is Array and key.to_int() < (data as Array).size():
			data = data[key.to_int()]
		elif data is Dictionary and (data as Dictionary).has(key):
			data = data[key]
		else:
			return "<nothing>"
	return data


## At two customers at once: the petrol station he has mended by himself, and at the bakery the grey box is away and the list comes. There is
## another box in his bag and a question from him in the air.
func _in_the_middle() -> GameHost:
	var h: GameHost = on_phone("two")
	for one: Array in [["pack", "s8", ""], ["go", "petrol", ""], ["go", "bakery", ""], ["box", "s8", "bun_old"], ["address", "bun_shop", "bun_print"], ["pack", "r5", ""]]:
		tell(h, one)
	does(h, SuggestZebCommand.new("take_out", "bun_print", ""))
	check(not (call_of(h)["asks"] as Dictionary).is_empty(), "he asks first")
	var told: Dictionary = h._sim.firm.zeb.call["told"]
	check(told.has("gone:bun_old") and str(told["bag"]) == "r5" and str(told["at"]) == "bakery", "and the rest of it is as it should be")
	return h


## One place of each kind: not every line in the book, and not every port on every box.
func _one_of_each(paths: Array, data: Dictionary) -> Array:
	var found: Dictionary = {}
	for path: String in paths:
		var parts: Array = []
		var before: String = ""
		for part: String in path.split("|"):
			if before == "devices":
				part = "%s at %s" % [(data["devices"][part]["ports"] as Dictionary).size(), data["devices"][part]["site"]] if (data["devices"][part] as Dictionary).get("ports", {}) is Dictionary else part
			elif part.is_valid_int() or before in ["ports", "leases", "renewed", "customers"]:
				part = "#"
			parts.append(part)
			before = part
		found.get_or_add("|".join(PackedStringArray(parts)), path)
	return found.values()


func _paths(value: Variant, path: String, out: Array) -> void:
	if path != "":
		out.append(path)
	if value is Dictionary:
		for key: String in value:
			_paths(value[key], key if path == "" else path + "|" + key, out)
	elif value is Array:
		for index: int in (value as Array).size():
			_paths(value[index], "%s|%d" % [path, index], out)


func _change(data: Dictionary, path: String, wrong: Variant) -> void:
	var at: Variant = data
	var keys: PackedStringArray = path.split("|")
	for key: String in keys.slice(0, -1):
		at = at[key.to_int()] if at is Array else at[key]
	var last: String = keys[-1]
	if at is Array:
		if wrong is String and wrong == "<nothing>":
			(at as Array).remove_at(last.to_int())
		else:
			at[last.to_int()] = wrong
	elif wrong is String and wrong == "<nothing>":
		(at as Dictionary).erase(last)
	else:
		at[last] = wrong
