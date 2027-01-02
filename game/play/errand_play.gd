class_name ErrandPlay
extends GamePart
## The errands on the hooks and the one who works for the firm, in our own two places: what hangs and lies there, what is read, who is rung
## and who comes in. Everything is worked out from firm.errands, firm.school and firm.staff, so a loaded game looks the same.
##
## The papers are made when a place is shown. In the garage they lie on the kitchen table, at the office on the desk, the hooks and the window.

const KIND := "errand"
const APPLICANTS: Dictionary[String, int] = {"malin": ClinicPeople.Who.MALIN, "kent_ove": ClinicPeople.Who.KENT_OVE, "dragan": ClinicPeople.Who.DRAGAN, "marita": ClinicPeople.Who.MARITA}
const PAPER := Vector2(0.148, 0.210)
## Nearer than this a paper on a hook is read where it hangs.
const READING := 0.75
## In the garage the paper for the school lies on the kitchen table, behind the mouse and on its lead: there is no room for it on the bench. Its top is towards the wall.
const ON_TABLE := Transform3D(Basis(Vector3(0, 1, 0), -1.41), Vector3(1.392, 0.7272, -1.458))
## On the desk, from its middle: the letters on the clipboard, and the paper by the foot of the screen, where nothing else is put.
const ON_DESK: Dictionary[String, Vector3] = {"letters": Vector3(-0.72, 0.7399, 0.05), "paper": Vector3(-0.272, 0.7358, -0.278)}
const TURNED: Dictionary[String, float] = {"letters": 0.3, "paper": -0.16}
## Against the pane, with the writing towards the street. From inside the ink is seen through the paper, and what it says is read by clicking it.
const ON_GLASS := Transform3D(Basis(Vector3(0, 1, 0), 0.03) * Basis(Vector3(1, 0, 0), PI / 2.0), Vector3(-0.98, 1.36, 3.594))
const INK_THROUGH := Color(0.153, 0.196, 0.302, 0.30)
## From the bend of a hook to the middle of a paper. The hook goes through it a finger's width under its upper edge.
const UNDER_HOOK := -0.087

var is_calling: bool = false     ## it is ten in the morning, dark, and the telephone can be answered
var page: NotePage
var paper: ErrandPaperSheet
var _words: Dictionary = {}
var _answer: Callable              # who is told what was chosen on the page
var _props: Dictionary[String, Node3D] = {}
var _visitor: ApplicantView
var _visitor_who: String = ""
var _after_talk: Callable
var _shown_hooks: String = ""
var _behind_him: PhoneNoise       # what else is heard on the telephone
var _picked: String = ""          # what was done with a telephone that rang at work


func build() -> void:
	_words = GarageGame._read_data("res://data/place_prompts.json")["errands"]
	page = NotePage.new()
	page.chosen.connect(func(id: String) -> void:
		if _answer.is_valid():
			_answer.call(id))
	_game._places.add_sheet(page)
	paper = ErrandPaperSheet.new()
	paper.written.connect(_on_written)
	paper.binder_requested.connect(func() -> void: _buy("binder"))
	_game._places.add_sheet(paper)
	_game._places.talks.ended.connect(_on_talk_ended)
	_game._places.shown.connect(func(_place: String) -> void:
		_clear()
		on_state())


func _say(key: String, values: Dictionary = {}) -> String:
	return str(_words[key]).format(values)


func is_on() -> bool:
	return _firm().has("errands")


func _errands() -> Dictionary:
	return _firm()["errands"]


func _school() -> Dictionary:
	return _firm().get("school", {}) as Dictionary


func _staff() -> Dictionary:
	return _firm().get("staff", {}) as Dictionary


func _stage() -> String:
	return str(_school().get("stage", SchoolJob.NONE))


func _hired() -> String:
	return str(_staff().get("hired", ""))


func _place() -> String:
	return _game._places.at


## Show a page, and be told what is chosen on it.
func ask(what: Dictionary, answer: Callable) -> void:
	_answer = answer
	page.show_page(what)
	_game._desk._show_sheet(page)


## Lines from data/school_talk.json or data/staff.json as choices in a conversation.
static func said_lines(who: String, ids: Array, values: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var talk: Dictionary = Staff.info(who)["questions"] if Staff.PEOPLE.has(who) else SchoolWork.file()["talk"][who]
	for id: String in ids:
		out.append({"id": id, "text": str(talk[id]["say"]).format(values), "command": SayCommand.new(who, id).to_dict()})
	return out


# ---------------------------------------------------------------------------
# What hangs and lies there

func _clear() -> void:
	for prop: Node3D in _props.values():
		if is_instance_valid(prop):
			prop.queue_free()      # what lay in the garage. The rest went with its place
	_props.clear()
	_visitor = null
	_visitor_who = ""
	_shown_hooks = ""


func on_state() -> void:
	if rings() and not _game._day_busy and not _game._intro_up:
		# A saved game from the middle of that call.
		_game._evenings.go_on_at_work.call_deferred()
	if not is_on():
		for prop: Node3D in _props.values():
			prop.queue_free()
		_props.clear()
		return
	if _place() == OutWork.OFFICE and _game._places.current() != null:
		_show_office()
	elif _game._places.is_garage():
		_show("paper", _game, ON_TABLE, _has_paper(), _say("tag_paper", {"who": _called()}))


func _has_paper() -> bool:
	return _hired() != ""


func _called() -> String:
	return str(Staff.info(_hired())["called"]) if _hired() != "" else ""


func _show_office() -> void:
	var room: Node3D = _game._places.current()
	var hooks: String = JSON.stringify((_errands()["papers"] as Array).map(func(one: Dictionary) -> Array: return [one["id"], one["hook"], one["state"]]))
	if hooks != _shown_hooks:
		_shown_hooks = hooks
		_hang_papers(room)
	var on_desk: Transform3D = (room.get_node("Desk") as Node3D).transform
	var letters: Dictionary = _staff().get("letters", {})
	var is_spring: bool = not GuideSpring.of(_state).is_empty()      # the letters and the note of January are SpringDesk's
	_show("letters", room, on_desk * Transform3D(Basis(Vector3.UP, TURNED["letters"]), ON_DESK["letters"]), (not letters.is_empty() and not is_spring) or _hired() != "", _say("tag_folder", {"who": _called()}) if _hired() != "" else _say("tag_letters"))
	_show("paper", room, on_desk * Transform3D(Basis(Vector3.UP, TURNED["paper"]), ON_DESK["paper"]), _has_paper(), _say("tag_paper", {"who": _called()}))
	var hung: bool = bool(_staff().get("looking", false))
	_show("note", room, ON_GLASS, (hung or _may_hang()) and not is_spring, _say("tag_note" if hung else "tag_note_empty"), str(Staff.file()["note"]["text"]) if hung else "")
	if _props.has("note"):
		_shine_through(_props["note"])


## The writing as it is seen from behind, on a paper with the light on its other side.
func _shine_through(prop: Node3D) -> void:
	for part: String in ["Heading", "Text"]:
		var front := prop.get_node(part) as Label3D
		var behind := prop.get_node_or_null(part + "Through") as Label3D
		if behind == null:
			behind = front.duplicate() as Label3D
			behind.name = part + "Through"
			behind.double_sided = true
			behind.modulate = INK_THROUGH
			prop.add_child(behind)
			behind.position.y = -front.position.y
		behind.text = front.text
	(prop.get_node("Use") as Interactable).position.y = -0.02      # on the side it is clicked from


func _may_hang() -> bool:
	return bool(_staff().get("can_hang", false))


## Papers from different pads, hung by whoever wrote them: none of them straight.
func _hang_papers(room: Node3D) -> void:
	var board: Node3D = room.get_node("Salon/Hooks") as Node3D
	# Whoever hung the papers took the cape down. It covered the third hook.
	(board.get_node("Cape") as Node3D).visible = false
	for id: String in _props.keys():
		if id.begins_with("hook_"):
			_props[id].queue_free()
			_props.erase(id)
	for one: Dictionary in _errands()["papers"]:
		if str(one["state"]) != Errands.OPEN:
			continue
		var hook: Node3D = board.find_child("Hook_%d" % int(one["hook"]), true, false) as Node3D
		if hook == null:
			continue
		var id: String = "hook_" + str(one["id"])
		_show(id, room, on_hook(board.global_basis.orthonormalized(), hook.global_position, int(one["hook"])), true, str(one["who"]).get_slice(",", 0), str(one["text"]))


## Where the paper on a hook hangs. `face` is how the board is turned, and `hook` the bend of it.
static func on_hook(face: Basis, hook: Vector3, number: int) -> Transform3D:
	var lean: float = [0.06, -0.09, 0.03, -0.04][(number - 1) % 4]
	return Transform3D(face * Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, PI / 2.0), hook + face * Vector3(0, UNDER_HOOK, 0.014 + 0.004 * float(number % 2)))


## A sheet of paper with writing on it, that can be clicked. Its face is up along its own +Y, and its top along -Z.
func _show(id: String, where: Node3D, at: Transform3D, on: bool, heading: String, text: String = "") -> void:
	var prop: Node3D = _props.get(id)
	if prop == null:
		if not on:
			return
		prop = _new_paper(id, where)
		_props[id] = prop
	prop.transform = at
	prop.visible = on
	(prop.get_node("Use") as Interactable).enabled = on
	(prop.get_node("Heading") as Label3D).text = heading
	(prop.get_node("Text") as Label3D).text = text


func _new_paper(id: String, where: Node3D) -> Node3D:
	var prop := Node3D.new()
	prop.name = "Errand_" + id
	where.add_child(prop)
	var sheet := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(PAPER.x, 0.0007, PAPER.y)
	sheet.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = {"hook_mill": Color("e9dfb4"), "hook_tomas": Color("dfe3df"), "hook_ingegerd": Color("e6dcc6"), "hook_care_mill": Color("e9dfb4"), "hook_care_tomas": Color("dfe3df"), "hook_rest_mill": Color("e9dfb4"), "update_list": Color("ece9e0"), "note": Color("ece7d9"), "letters": Color("e2d9c3")}.get(id, Color("ebe5d3"))
	material.roughness = 0.93
	sheet.material_override = material
	prop.add_child(sheet)
	var hand: Font = PaperTheme.spaced_hand(true, 9)
	for part: Array in [["Heading", 0.00024, -PAPER.y * 0.40], ["Text", 0.000125, -PAPER.y * 0.22]]:
		var label := Label3D.new()
		label.name = part[0]
		label.font = hand
		label.font_size = 64
		label.pixel_size = part[1]
		label.modulate = Color("27324d")
		label.outline_size = 0
		label.width = (PAPER.x - 0.018) / float(part[1])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.shaded = true
		label.double_sided = false
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		label.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.009 - PAPER.x * 0.5, 0.0006, float(part[2]) - 0.012))
		prop.add_child(label)
	var spot := Interactable.new()
	spot.name = "Use"
	spot.kind = KIND
	spot.target = id
	spot.radius = 0.10
	spot.reach = 2.1
	spot.priority = 0
	prop.add_child(spot)
	spot.position = Vector3(0, 0.02, 0)
	return prop


# ---------------------------------------------------------------------------
# Looking and clicking

func prompt_for(target: Interactable, free_hands: String) -> Array:
	if target.kind != KIND:
		return []
	var key: String = target.target
	var values: Dictionary = {"who": _called()}
	if key.begins_with("hook_"):
		values["who"] = str(_paper(key.trim_prefix("hook_")).get("who", "")).get_slice(",", 0)
		key = "hook"
	elif key == "letters" and _hired() != "":
		key = "folder"
	elif key == "note" and not _may_hang():
		key = "note_hangs"
	# From so near that the paper can be read, the words must not lie on top of it.
	if key == "hook" and _player.camera().global_position.distance_to(target.global_position) < READING:
		_hud.low_prompt()
	return [_say("look_" + key, values), free_hands == "", free_hands]


func use(target: Interactable) -> bool:
	if target.kind != KIND:
		return false
	match target.target:
		"note":
			_open_note()
		"letters":
			if _hired() != "":
				_open_folder()
			else:
				_open_letters("")
		"paper":
			_open_paper()
		_:
			_open_hook(target.target.trim_prefix("hook_"))
	return true


func mark(target: Dictionary) -> Dictionary:
	if not is_on():
		return {}
	if str(target["kind"]) == "person" and str(target.get("who", "")) == "jocke" and _game._places.is_garage():
		var head: Vector3 = _game._friend.global_position + Vector3(0, 1.55, 0)
		return {"text": _say("mark_jocke"), "at": head, "kind": "friend", "targets": _game._steps._targets_of("friend")}
	if str(target["kind"]) != "thing":
		return {}
	var id: String = str(target["thing"])
	if id == "hooks":
		for one: Dictionary in _errands()["papers"]:
			if _game._places.is_garage():
				return _game._places.outing.mark_for_door()
			if _props.has("hook_" + str(one["id"])):
				var hooks: Array = _props.keys().filter(func(prop: String) -> bool: return prop.begins_with("hook_"))
				var board: Node3D = _game._places.current().get_node("Salon/Hooks") as Node3D
				return {"text": _say("mark_hooks" if hooks.size() > 1 else "mark_hook"), "at": board.global_position + Vector3(0, 0.16, 0), "around": _game._steps._around(board), "kind": KIND, "targets": hooks}
		return {}
	if id == "note" and not (_staff().get("letters", {}) as Dictionary).is_empty():
		id = "letters"
	if id == "paper" and _hired() == "":
		return _game._places.outing.mark_for_door() if _game._places.is_garage() else {}
	if not _props.has(id) or not _props[id].visible:
		return {}
	return {"text": _say("mark_" + id), "at": _props[id].global_position + Vector3(0, 0.10, 0), "around": _game._steps._around(_props[id]), "kind": KIND, "targets": [id]}


func _paper(id: String) -> Dictionary:
	for one: Dictionary in _errands()["papers"]:
		if str(one["id"]) == id:
			return one
	return {}


# ---------------------------------------------------------------------------
# The hooks

func _open_hook(id: String) -> void:
	var one: Dictionary = _paper(id)
	if one.is_empty():
		return
	var left: int = int(_errands()["left"])
	var buttons: Array = []
	if bool(one["can_ring"]):
		buttons.append({"id": "ring", "text": _say("ring", {"who": str(one["who"]).get_slice(",", 0)}), "problem": "" if left >= int(one["phone_size"]) else _say("no_time_ring")})
	if id == "care_tomas" and _game._places.errands.can_ring_tomas():
		var may: bool = left >= int(one["phone_size"]) or GuideCare._has_rung_tomas(_state)
		buttons.append({"id": "ring", "text": _say("ring", {"who": str(one["who"]).get_slice(",", 0)}), "problem": "" if may else _say("no_time_ring")})
	var updates: FixPlay = _game._places.errands.updates
	if updates.can_send(id):
		buttons.append({"id": "send", "text": str(FixPlay.words()["send"]).format({"who": str(_firm()["care"]["goer"]["called"])}) if updates.sent(id).is_empty() else str(FixPlay.words()["send_again"])})
	if str(one["place"]) != NetworkSim.GARAGE:
		buttons.append({"id": "drive", "text": _say("drive"), "problem": "" if left >= int(one["size"]) else _say("no_time_drive")})
	elif not (one["rang"] as Array).is_empty():
		buttons.append({"id": "drive", "text": _say("drive_garage")})
	var lines: Array = [one["text"]]
	for said: String in [] if Errands.only_talks(id) else one["rang"]:
		lines.append("%s: \"%s\"" % [str(one["who"]).get_slice(",", 0), str((Errands.info(id)["phone"]["lines"] as Dictionary)[said]["answer"]).format(Errands.door_values(id))])
	lines.append_array(updates.about(id))
	var foot: String = _time_left(left)
	if Errands.only_talks(id) and left >= int(one["size"]) and left - int(one["phone_size"]) < int(one["size"]):
		foot += " " + _say("ring_last" if GuideErrands.is_lost_next(_state, one) else "ring_waits", {"when": one["lost_when"]})
	ask({"title": str(one["who"]), "hand": true, "lines": lines, "waits": _say("waits", {"text": str(one["if_it_waits"])}), "foot": foot, "buttons": buttons}, func(answer: String) -> void:
		_game._desk._close_sheet()
		if answer == "ring" and id == "care_tomas":
			_game._places.errands.ring_tomas()
		elif answer == "ring":
			_ring(id)
		elif answer == "send":
			updates.open_paper(id)
		else:
			_game._places.outing.show_map(str(one["place"])))


## How much there is time for today, in errands and phone calls and not in halves.
func _time_left(left: int) -> String:
	if left <= 0:
		return _say("left_none")
	@warning_ignore("integer_division")
	var going: int = left / 2
	if going == 0:
		return _say("left_call")
	var hanging: Array = (_errands()["papers"] as Array).filter(func(one: Dictionary) -> bool: return str(one["state"]) == Errands.OPEN)
	if hanging.size() == 1 and int(hanging[0]["size"]) <= left:
		return _say("left_one")
	return _say("left_going", {"n": _say("count_%d" % going), "calls": _say("count_%d" % left)}) if left % 2 == 0 else _say("left_both", {"n": _say("count_%d" % going)})


func _ring(id: String) -> void:
	var one: Dictionary = _paper(id)
	var name: String = str(one["who"]).get_slice(",", 0)
	var voice: String = {"clinic": "birgitta", "tomas": "tomas", "mill": MillWork.ROLF, PerDoor.ID: "alarm_centre"}.get(id, "tomas")
	var asked: int = (one["rang"] as Array).size()
	var opening: String = ""
	if Errands.only_talks(id):
		var reply: Dictionary = _host.submit(RingErrandCommand.new(id, ""))
		if not bool(reply["ok"]):
			_hud.say(str(reply["text"]), 5.0)
			return
		opening = str(reply["text"])
		if bool(reply["nobody"]):
			name = str(one["who"]).get_slice(", ", 1)
			voice = ""
		_behind_him = PhoneNoise.begin(_game, _sounds, str(reply["heard"]))
	else:
		opening = _say("answers_" + id)
	_call(name, voice, [opening], func() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for line: String in _paper(id).get("phone_lines", []):
			out.append({"id": line, "text": str(Errands.info(id)["phone"]["lines"][line]["say"]), "command": RingErrandCommand.new(id, line).to_dict()})
		if (_paper(id).get("rang", []) as Array).size() > asked:
			out.append_array(_goodbye(id))
		return out, true)


## What the player says to end it, once something has been asked. It depends on what came out of the call.
func _goodbye(id: String) -> Array[Dictionary]:
	for end: Dictionary in (Errands.info(id)["phone"] as Dictionary).get("ends", []):
		if (_paper(id)["rang"] as Array).has(end["after"]):
			return [{"id": "goodbye", "text": str(end["say"]), "ends": [str(end["answer"])]}]
	return []


func _call(name: String, voice: String, opening: Array, choices: Callable, with_goodbye: bool = false) -> void:
	_sounds.play("phone_pick_up", -4.0)
	_game._places.talks.begin_lines("call_" + voice, null, name, voice, opening, choices, with_goodbye)


# ---------------------------------------------------------------------------
# The note, the letters and whoever comes in

func _open_note() -> void:
	var note: Dictionary = Staff.file()["note"]
	var what: Dictionary = {"title": _say("note_title"), "hand": true, "lines": [note["text"]], "foot": str(_staff()["costs"]["somebody"]), "buttons": []}
	if _may_hang():
		what["buttons"] = [{"id": "hang", "text": _say("hang"), "icon": "tick"}]
		what["foot"] = (str(what["foot"]) + "\n\n" + _self_words()).strip_edges()
	else:
		what["foot"] = _say("note_hangs")
		what["buttons"] = [_no_one()]
	ask(what, func(answer: String) -> void:
		var reply: Dictionary = _host.submit(HangNoteCommand.new() if answer == "hang" else HireCommand.new("nobody"))
		if not bool(reply["ok"]):
			page.show_result(reply)
			return
		_sounds.play("paper", -4.0)
		_game._desk._close_sheet()
		_hud.say(_say("hung") if answer == "hang" else _said_no(), 7.0)
		_game._save())


## Going there oneself is only a choice while the school is waiting for somebody.
func _said_no() -> String:
	return _say("nobody" if _stage() == SchoolJob.DAYTIME else "note_down")


func _no_one() -> Dictionary:
	return {"id": "nobody", "text": str(Staff.file()["nobody"]["text"]) if _stage() == SchoolJob.NOTE else _say("take_down")}


func _self_words() -> String:
	if _stage() != SchoolJob.DAYTIME:
		return ""
	return str(_staff()["costs"]["nobody"]) + " " + _say("self_where")


## The letters lie in a pile. The last one that has come is on top until another is asked for.
func _open_letters(who: String) -> void:
	var staff: Dictionary = _staff()
	var letters: Array = (staff["letters"] as Dictionary).keys()
	if letters.is_empty():
		return
	if who == "":
		who = str(letters[-1])
		for one: String in letters:
			if not (staff["met"] as Dictionary).has(one):
				who = one
	var them: Dictionary = staff["people"][who]
	var met: Dictionary = staff["met"]
	var lines: Array = (them["letter"] as Array).duplicate()
	var buttons: Array = []
	if met.has(who):
		for asked: String in met[who]:
			var line: Dictionary = Staff.info(who)["questions"][asked]
			lines.append(_say("asked", {"say": line["say"], "who": them["called"], "answer": line["answer"]}))
		buttons.append({"id": "hire:" + who, "text": _say("hire", {"who": them["called"]}), "icon": "tick"})
	else:
		buttons.append({"id": "meet:" + who, "text": _say("meet", {"who": them["called"]}), "problem": "" if int(_errands()["left"]) > 0 else _say("no_time_meet")})
	for one: String in letters:
		if one != who:
			buttons.append({"id": "read:" + one, "text": _say("read_other", {"who": staff["people"][one]["called"]})})
	buttons.append(_no_one())
	var foot: String = str(staff["costs"]["somebody"]) if met.has(who) else _say("meet_first")
	if not bool(staff["all_written"]):
		foot += " " + _say("more_may_write")
	ask({"title": str(them["name"]), "small": str(them["how"]) + ".", "hand": who == "dragan", "lines": lines, "foot": foot, "buttons": buttons}, _on_letter)


func _on_letter(answer: String) -> void:
	var who: String = answer.get_slice(":", 1)
	match answer.get_slice(":", 0):
		"read":
			_open_letters(who)
		"meet":
			var reply: Dictionary = _host.submit(MeetCommand.new(who))
			if not bool(reply["ok"]):
				page.show_result(reply)
				return
			_game._desk._close_sheet()
			_come_in(who)
		"hire":
			var reply: Dictionary = _host.submit(HireCommand.new(who))
			if not bool(reply["ok"]):
				page.show_result(reply)
				return
			_game._desk._close_sheet()
			_game._save()
			_call(str(Staff.info(who)["name"]), who, [str(reply["text"])], func() -> Array[Dictionary]: return [])
		"nobody":
			var reply: Dictionary = _host.submit(HireCommand.new("nobody"))
			if not bool(reply["ok"]):
				page.show_result(reply)
				return
			_game._desk._close_sheet()
			_hud.say(_said_no(), 7.0)
			_game._save()


## They come in while it is dark for a moment, and stand where a customer stands.
func _come_in(who: String) -> void:
	var room: OfficeRoom = _game._places.current() as OfficeRoom
	await _game._evenings._behind_a_card(_say("comes_in", {"who": Staff.info(who)["called"]}), 1.1, ["glass_door_open", "glass_door_shut"], func() -> void:
		_visitor = ApplicantView.new()
		_visitor.who = APPLICANTS[who] as ClinicPeople.Who
		_visitor.player = _player.camera()
		_visitor.name = "Applicant"
		_visitor.transform = room.place_of("StandMicke")
		room.add_child(_visitor)
		_visitor_who = who
		_player.global_position = _visitor.global_position + _visitor.global_basis.z * 1.35)
	if _visitor == null or _game._places.current() != room:
		return
	_game._places.talks.begin_lines("applicant", _visitor, str(Staff.info(who)["name"]), who, [_say(("back_" if (_staff()["before"] as Dictionary).has(who) else "hello_") + who)], func() -> Array[Dictionary]:
		return said_lines(who, (_staff().get("questions", {}) as Dictionary).get(who, []) as Array))


func _on_talk_ended(who: String) -> void:
	if who.begins_with("call_"):
		_sounds.play("phone_hang_up", -4.0)
		if _behind_him != null:
			_behind_him.stop()
			_behind_him = null
	if who == "applicant" and _visitor != null:
		var gone: String = _visitor_who
		var node: ApplicantView = _visitor
		_visitor = null
		await _game._evenings._behind_a_card("", 0.4, ["glass_door_open", "glass_door_shut"], func() -> void:
			if is_instance_valid(node):
				node.queue_free())
		if _place() == OutWork.OFFICE:
			_open_letters(gone)
	if _after_talk.is_valid():
		var then: Callable = _after_talk
		_after_talk = Callable()
		then.call()


# ---------------------------------------------------------------------------
# Whoever works for us

## Which line says how much of their time others buy.
static func sold_key(hours: int) -> String:
	return {0: "folder_sold_none", 1: "folder_sold_one"}.get(hours, "folder_sold")


func _open_folder() -> void:
	var staff: Dictionary = _staff()
	var who: String = _called()
	var lines: Array = [_say("folder_pay", {"who": who, "hours": staff["hours"], "pay": PaperTheme.number(int(staff["pay_each_month"]))}), _say(sold_key(int(staff["sold"])), {"who": who, "sold": staff["sold"], "each": PaperTheme.number(int(Staff.value("hour_sold")))})]
	lines.append(_say("folder_" + str(_school()["contract"])) if str(_school()["contract"]) != "" else _say("folder_no_contract"))
	var buttons: Array = []
	if int(staff["end_day"]) >= 0:
		lines.append(_say("folder_leaves", {"who": who, "date": GameDate.of(int(staff["end_day"]))["text"]}))
	else:
		for hours: int in Staff.value("hours_choices"):
			if hours != int(staff["hours"]):
				buttons.append({"id": "hours:%d" % hours, "text": _say("hours", {"hours": hours})})
	if not (staff["things"] as Array).has("mobile"):
		var mobile: Dictionary = Staff.file()["things"]["mobile"]
		buttons.append({"id": "mobile", "text": "%s, %s" % [mobile["name"], PaperTheme.kr(int(mobile["price"]))]})
		lines.append(_say("folder_mobile", {"line": mobile["line"]}))
	if int(staff["end_day"]) < 0:
		buttons.append({"id": "notice", "text": _say("notice", {"who": who})})
	ask({"title": str(Staff.info(_hired())["name"]), "lines": lines, "buttons": buttons}, _on_folder)


func _on_folder(answer: String) -> void:
	if answer == "notice":
		ask({"title": _called(), "lines": [str(Staff.file()["notice"]["text"]).format({"who": _called()})], "buttons": [{"id": "sure", "text": _say("notice_sure", {"who": _called()})}, {"id": "back", "text": _say("notice_back")}]}, func(sure: String) -> void:
			if sure == "back":
				_open_folder()
				return
			var who: String = _hired()
			var said: Dictionary = _host.submit(GiveNoticeCommand.new())
			if not bool(said["ok"]):
				page.show_result(said)
				return
			_game._desk._close_sheet()
			_game._save()
			_call(str(Staff.info(who)["name"]), who, [str(said["text"])], func() -> Array[Dictionary]: return []))
		return
	if answer == "mobile":
		_buy("mobile")
		return
	var reply: Dictionary = _host.submit(SetHoursCommand.new(int(answer.get_slice(":", 1))))
	if bool(reply["ok"]):
		_sounds.play("paper", -4.0)
		_open_folder()
	page.show_result(reply)


func _buy(item: String) -> void:
	var reply: Dictionary = _host.submit(BuyForStaffCommand.new(item))
	if item == "binder":
		if bool(reply["ok"]):
			paper.show_paper(_staff())
		paper.show_result(reply)
	else:
		if bool(reply["ok"]):
			_open_folder()
		page.show_result(reply)
	if bool(reply["ok"]):
		_sounds.play("paper", -4.0)
		_game._talk._say_lent(int(reply.get("lent", 0)))


func _open_paper() -> void:
	if not _stage() in [SchoolJob.READY, SchoolJob.AGAIN, SchoolJob.PLANNED] or bool(_school()["self_goes"]) and _stage() == SchoolJob.PLANNED:
		ask(_old_paper(), func(_id: String) -> void: return)
		return
	paper.show_paper(_staff())
	_game._desk._show_sheet(paper)


## The paper as it was taken along, when nothing can be changed on it.
func _old_paper() -> Dictionary:
	var words: Dictionary = Staff.file()["paper"]
	var written: Dictionary = _staff()["paper"]
	var lines: Array = []
	for id: String in written.get("lines", []):
		lines.append(str(words["lines"][id]["text"]).format({"who": _called(), "what": _way_words(str(written["way"]), str(written["value"]))}))
	return {"title": str(words["head"]).format({"who": _called()}), "hand": true, "lines": lines if not lines.is_empty() else [_say("paper_empty")], "foot": _say("paper_not_now")}


static func _way_words(way: String, value: String) -> String:
	if way == "":
		return ""
	return str(Staff.file()["paper"]["ways"][way]["text"]).format({"value": StaffErrand.how_long(int(value)) if way == "time" else value})


func _on_written(lines: Array, way: String, value: String) -> void:
	if rings():
		_answer_with(way, value)
		return
	var reply: Dictionary = _host.submit(WritePaperCommand.new(lines, way, value))
	paper.show_result(reply)
	if not bool(reply["ok"]):
		return
	_sounds.play("paper", -4.0)
	_game._desk._close_sheet()
	_hud.say(_say("paper_given", {"who": _called(), "day": GameDate.of(int(reply["go_day"]))["weekday_name"]}), 7.0)
	_game._save()


# ---------------------------------------------------------------------------
# The phone

## Somebody stands at the school and cannot get on.
func rings() -> bool:
	return is_on() and bool(_school().get("at_work", false))


## Somebody rings from the school at ten in the morning, while the player is somewhere else. It is dark, and nothing else can be done
## before it is answered or has stopped ringing. Gives what there is to say about it on the card for the evening.
func take_calls() -> PackedStringArray:
	var out := PackedStringArray()
	is_calling = true
	var called: String = _called()
	for sheet: Node in [page, paper, _game._places.talks.sheet]:
		_game._ui.move_child(sheet, -1)      # over the dark card
	while rings():
		var again: bool = int(_firm()["clock"]) >= GameDate.minutes_of(str(Staff.value("again_at")))
		var cards: Dictionary = OutWork.read_file(OutWork.CARDS_PATH)["days"]
		_picked = ""
		_sounds.start_loop("phone_ring", Outing.RING_DB)
		ask({"must": true, "title": str(Staff.info(_hired())["name"]), "small": str(_firm()["date"]["text"]), "lines": [str(cards["staff_rings_again" if again else "staff_rings"]).format({"who": called})], "buttons": [
				{"id": "answer", "text": _say("pick_up"), "icon": "tick"}, {"id": "let_ring", "text": str(Staff.file()["answers"]["let_ring"])}]}, func(way: String) -> void:
			_picked = way
			_game._desk._close_sheet())
		while page.is_open:
			await _game.get_tree().process_frame
		_sounds.stop_loop("phone_ring", 0.05)
		if _picked == "let_ring":
			var before: int = (_staff()["tells"] as Array).size()
			var reply: Dictionary = _host.submit(AnswerStaffCommand.new("let_ring"))
			if str(reply.get("message", "")) != "":
				out.append(str(cards["staff_message"]).format({"who": called, "said": str(reply["message"]).replace("\n", " ")}))
				for line: String in _new_tells(before).call():
					out.append("%s: \"%s\"" % [called, line])
			await _game.get_tree().create_timer(0.8).timeout
		elif _picked == "answer":
			_talk_with_staff([_last_tell()])
			var quiet: int = 0
			while quiet < 20:            # from the talk to the paper and back there are some frames with neither
				if not is_instance_valid(_game):
					return out           # the game was shut in the middle of the call
				quiet = 0 if _game._places.talks.is_on() or _game._places.talks.sheet.is_open or paper.is_open else quiet + 1
				await _game.get_tree().process_frame
	is_calling = false
	return out


func _last_tell() -> String:
	var tells: Array = _staff()["tells"]
	return _tell(tells[-1]) if not tells.is_empty() else ""


func _tell(one: Dictionary) -> String:
	return str(Staff.file()["tells"][_hired()][str(one["id"])]).format(one["values"])


func _talk_with_staff(opening: Array) -> void:
	_call(str(Staff.info(_hired())["name"]), _hired(), opening, func() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		if not rings():
			return out
		for answer: String in _staff()["answers"]:
			if answer == "let_ring":
				continue                 # the telephone is in the hand already
			if answer == "what":
				out.append({"id": answer, "text": _say("answer_what"), "then": func() -> void:
					_after_talk = func() -> void:
						paper.show_paper(_staff(), true)
						_game._desk._show_sheet(paper)})
			else:
				out.append({"id": answer, "text": str(Staff.file()["answers"][answer]), "command": AnswerStaffCommand.new(answer).to_dict(), "after": _new_tells((_staff()["tells"] as Array).size())})
		return out)


## What they have told since there were so many of them.
func _new_tells(before: int) -> Callable:
	return func() -> Array:
		_game._save.call_deferred()
		return (_staff()["tells"] as Array).slice(before).map(func(one: Dictionary) -> String: return _tell(one))


func _answer_with(way: String, value: String) -> void:
	var before: int = (_staff()["tells"] as Array).size()
	var reply: Dictionary = _host.submit(AnswerStaffCommand.new("what", way, value))
	if not bool(reply["ok"]):
		paper.show_result(reply)
		return
	_game._desk._close_sheet()
	var lines: Array = Array(str(reply.get("text", "")).split("\n", false)) + (_new_tells(before).call() as Array)
	_talk_with_staff(lines if not lines.is_empty() else [_say("all_right")])


# ---------------------------------------------------------------------------
# Jocke

## In the garage he is asked about the school when there is something to ask, and about the antennas on the roof when they work. False when there is nothing.
func talk_to_jocke() -> bool:
	if not _game._places.is_garage() or _night.is_on() or _lines_for_jocke().is_empty():
		return false
	return _game._places.talks.begin_lines("jocke", _game._friend, str(_friend_data["name"]), "jocke", [_say("jocke_asks")], _lines_for_jocke)


## Whoever still has something to do gets that from him, and not a talk about the roof.
func _lines_for_jocke() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if is_on():
		out.append_array(said_lines("jocke", _school().get("jocke_lines", []) as Array))
	if not RoofTalk.is_calling(_state) and Guide.is_idle(Guide.step(_state)):
		for id: String in RoofTalk.asks(_state):
			out.append({"id": id, "text": RoofTalk.question(id), "command": AskRoofsCommand.new(id).to_dict()})
	return out


## What Jocke has to say about the pay the morning after.
func after_day(reply: Dictionary) -> void:
	for event: Dictionary in reply.get("events", []):
		if str(event["type"]) != "pay_is_short":
			continue
		var text: String = str(Staff.file()["short"]).format({"who": Staff.info(str(event["who"]))["called"], "pay": PaperTheme.number(int(event["pay"])), "money": PaperTheme.number(int(event["have"])),
				"date": GameDate.of(OutWork._bill_day_from(_host._sim.firm, int(event["day"])))["text"]})
		if bool(_staff().get("short_each", false)):
			text += " " + str(Staff.file()["short_each"])
		_game._talk._say_first(text)
