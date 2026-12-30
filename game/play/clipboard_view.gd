class_name ClipboardView
extends GamePart
## The job list: its pages, what is ticked on them, and the clipboard on the bench that shows the
## page being worked on.


## Say it when a job on one of the first pages has been ticked on the clipboard.
func _note_jobs(before: Dictionary) -> void:
	var firm: Dictionary = _firm()
	var done: Array = _state.get("jobs", [false, false, false])
	for i: int in done.size():
		if done[i] and not _game._jobs_done[i] and not before.is_empty():
			_hud.say(_ticked(str(_game._jobs[i]["title"]), not _game._jobs_done.has(true)), GarageGame.TICK_SHOWN)
			_sounds.play("paper", -8.0)
	_game._jobs_done = done.duplicate()
	var online: Array = firm["online"]
	var online_jobs: Array = (_game._job_words.get("online", {}) as Dictionary).get("jobs", []) as Array
	for i: int in online.size():
		if online[i] and not _game._online_done[i] and not before.is_empty() and i < online_jobs.size():
			if _game._day_busy:
				# The card between two evenings is up. It is said when the room is back.
				_game._after_day.append(_ticked(str(online_jobs[i]["title"])))
			else:
				_hud.say(_ticked(str(online_jobs[i]["title"])), GarageGame.TICK_SHOWN)
				_sounds.play("paper", -8.0)
	_game._online_done = online.duplicate()
	var first: Array = firm["first"]
	var first_jobs: Array = (_game._job_words.get("first", {}) as Dictionary).get("jobs", []) as Array
	for i: int in first.size():
		if first[i] and not _game._first_done[i] and not before.is_empty() and i < first_jobs.size():
			_hud.say(_ticked(str(first_jobs[i]["title"])), GarageGame.TICK_SHOWN)
			_sounds.play("paper", -8.0)
	_game._first_done = first.duplicate()


## The first time it says where the list is.
func _ticked(title: String, first: bool = false) -> String:
	return ("Ticked off on your job list, the clipboard on the bench: " if first else "Ticked off the job list: ") + title


## Say it when one of the firm's jobs has been ticked on the clipboard.
func _note_firm_jobs(quietly: bool) -> void:
	var ticked: Dictionary = {}
	for page: Dictionary in _job_pages():
		for i: int in (page["jobs"] as Array).size():
			var job: Dictionary = page["jobs"][i]
			if not job.has("id") or not bool(page["done"][i]):
				continue
			ticked[str(job["id"])] = true
			if quietly or _game._firm_done.has(str(job["id"])):
				continue
			if _game._day_busy:
				_game._after_day.append("Ticked off the job list: " + str(job["title"]))
			else:
				_hud.say("Ticked off the job list: " + str(job["title"]), GarageGame.TICK_SHOWN)
				_sounds.play("paper", -8.0)
	_game._firm_done = ticked


## The pages of the clipboard: the bench jobs, then getting online once that has begun.
func _job_pages() -> Array:
	var pages: Array = [{"heading": str(_game._job_words.get("heading", "")), "jobs": _game._jobs, "done": _game._jobs_done}]
	if _game._jobs_done.size() > 2 and _game._jobs_done[2] and _game._job_words.has("online"):
		var online: Dictionary = _game._job_words["online"]
		pages.append({"heading": str(online.get("heading", "")), "jobs": online.get("jobs", []), "done": _game._online_done})
		if Guide.reply_day(_state) >= 0 and bool(_game._online_done[3]):
			var first: Dictionary = _game._job_words["first"]
			# A job is on the list once somebody has asked for it: first the server, then what Micke
			# needs when he is here, and the way in from home when he has gone home.
			var visit: String = str(_firm()["visit"]["state"])
			var asked: Array[bool] = [true, visit in ["here", "gone"], str(_firm()["customers"]["micke"]["state"]) != "none", visit == "gone"]
			var listed: Array = []
			var ticks: Array = []
			for i: int in (first.get("jobs", []) as Array).size():
				if asked[i] or bool(_game._first_done[i]):
					listed.append(first["jobs"][i])
					ticks.append(_game._first_done[i])
			pages.append({"heading": str(first.get("heading", "")), "jobs": listed, "done": ticks})
	if str(_firm()["customers"]["gittan"]["state"]) != "none" and _game._job_words.has("firm"):
		var words: Dictionary = _game._job_words["firm"]
		var shown: Array = []
		var ticked: Array = []
		for raw: Variant in words["jobs"] as Array:
			var job: Dictionary = raw as Dictionary
			var id: String = str(job["id"])
			var known: bool = false
			var done: bool = false
			match id:
				"move":
					known = str(_firm()["move"]["state"]) != "none"
					done = str(_firm()["move"]["state"]) == "done"
				"net":
					known = int(_firm()["net"]["asked_day"]) >= 0
					done = str(_firm()["net"]["state"]) == "done"
				"month":
					known = str(_firm()["move"]["state"]) == "done"
					done = str(_firm()["chapter"]["state"]) == "closed"
				_:
					known = str(_firm()["customers"][id]["state"]) != "none"
					done = str(_firm()["customers"][id]["state"]) in ["invoiced", "paid"]
			if known:
				shown.append(job)
				ticked.append(done)
		pages.append({"heading": str(words["heading"]), "jobs": shown, "done": ticked})
	var town: Dictionary = _town_page()
	if not town.is_empty():
		pages.append(town)
	return pages


## The work outside the garage, from when the dentist has rung. {} before that.
func _town_page() -> Dictionary:
	var clinic: int = ClinicJob.STATES.find(str(_firm()["clinic"]["state"]))
	var office: Dictionary = _firm()["office"]
	if clinic < ClinicJob.STATES.find(ClinicJob.CALLED):
		return {}
	var rented: bool = not str(office["state"]) in [OfficeStep.NONE, OfficeStep.OFFERED]
	# For each job: whether somebody has asked for it, and whether it is done.
	var now: Dictionary = {
		"mend": [true, clinic >= ClinicJob.STATES.find(ClinicJob.MENDED)],
		"apart": [clinic >= ClinicJob.STATES.find(ClinicJob.ASKED), clinic >= ClinicJob.STATES.find(ClinicJob.APART)],
		"room": [str(office["state"]) != OfficeStep.NONE, rented],
		"desk": [rented, bool(office["reached"])],
	}
	var words: Dictionary = _game._job_words["town"]
	var shown: Array = (words["jobs"] as Array).filter(func(job: Dictionary) -> bool: return bool(now[job["id"]][0]))
	return {"heading": str(words["heading"]), "jobs": shown, "done": shown.map(func(job: Dictionary) -> bool: return bool(now[job["id"]][1]))}


func _load_jobs() -> void:
	var file: FileAccess = FileAccess.open("res://data/jobs.json", FileAccess.READ)
	if file == null:
		push_error("data/jobs.json is missing")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Array:
		_game._jobs = parsed
	elif parsed is Dictionary and (parsed as Dictionary).has("jobs"):
		_game._job_words = parsed
		_game._jobs = (parsed as Dictionary)["jobs"]


## The lines on the clipboard in the room: room for the longest page.
func _build_clipboard_text() -> void:
	var paper: MeshInstance3D = _game._clipboard.find_child("Paper", true, false) as MeshInstance3D
	if paper == null:
		push_error("The clipboard model has no part called Paper.")
		return
	var box: AABB = paper.mesh.get_aabb()
	var flat := Basis(Vector3.RIGHT, deg_to_rad(-90.0))
	var top: float = box.position.z + 0.045
	print_verbose("clipboard paper ", box)
	_game._clipboard_heading = _paper_text("", 0.017)
	paper.add_child(_game._clipboard_heading)
	_game._clipboard_heading.transform = Transform3D(flat, Vector3(box.get_center().x, box.end.y + 0.0006, top))
	var gap: float = 0.047
	for i: int in 4:
		# Left-aligned text starts at the label's own origin and wraps at its width, so
		# the line begins right of the tick and ends inside the paper's right margin.
		var line: Label3D = _paper_text("", 0.0125)
		var left: float = box.position.x + 0.036
		line.width = (box.end.x - 0.01 - left) / line.pixel_size
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		paper.add_child(line)
		line.transform = Transform3D(flat, Vector3(left, box.end.y + 0.0006, top + 0.03 + gap * float(i)))
		_game._job_labels.append(line)
		var tick: Label3D = _paper_text("", 0.026)
		paper.add_child(tick)
		tick.transform = Transform3D(flat * Basis(Vector3(0, 0, 1), deg_to_rad(8.0)),
				Vector3(box.position.x + 0.02, box.end.y + 0.0008, top + 0.037 + gap * float(i)))
		_game._job_ticks.append(tick)


func _paper_text(text: String, height: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = _game._hand_font
	label.font_size = 64
	label.pixel_size = height / 64.0
	label.modulate = Color("1b1a18")
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	return label


## The clipboard in the room shows the page being worked on.
func _refresh_clipboard_text() -> void:
	if _game._clipboard_heading == null:
		return
	var pages: Array = _job_pages()
	var page: Dictionary = pages[pages.size() - 1]
	var jobs: Array = page["jobs"]
	var done: Array = page["done"]
	_game._clipboard_heading.text = "Att göra / To do" if pages.size() == 1 else "Att göra %d / To do" % pages.size()
	for i: int in _game._job_labels.size():
		_game._job_labels[i].text = "%d. %s" % [i + 1, str(jobs[i]["title"])] if i < jobs.size() else ""
		_game._job_ticks[i].text = "V" if i < done.size() and done[i] else ""
	if _game._clipboard_page >= 0 and pages.size() - 1 != _game._clipboard_page:
		_sounds.play_at("paper", _game._clipboard.global_position, -4.0)
	_game._clipboard_page = pages.size() - 1
