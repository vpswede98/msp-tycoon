class_name FixPlay
extends GamePart
## The October update on every computer that can be sat down at: the small yellow box, the firewall it brings, and what stops working because of it.
## Every place has one of these for its own screens, and the garage has one for the computers there. The one in the garage also has the list on the wall
## in our office and the paper that somebody takes along, because those can be opened from more than one part of the game.
##
## Before the evening Care.FIX nothing here is seen. The box in the saw house belongs to CareErrands until its first update is in.
## Everything is worked out from the state, so that a game that is loaded looks the same. It shows, and sends commands.

const LIST := "update_list"             ## what the paper on the wall is called as a thing, in GuideCareC2 too
const LOCKED_NOTE := "locked_files"
const WORDS := "res://data/night_words.json"
const TREATMENT_PC := "k_treat"
const RECORDS_PC := "k_rec"
## Whose computers a group on the list is about, as a place on the map.
const SITES: Dictionary[String, String] = {"mill": MillWork.MILL, "school": SchoolDay.SITE, "ours": NetworkSim.GARAGE}
## On the long wall by the desk, between the drawings and the street. A sheet from the printer, and not straight.
const LIST_AT := Vector3(-2.0965, 1.60, 0.92)
const LIST_LEAN := -2.2                 ## degrees
const LIST_SIZE := 1.42                 ## of the papers on the hooks
const ROW_LETTERS := 0.000062           ## metres for each pixel of the writing
const BLACK := 1.6                      ## seconds a computer is dark while it restarts

var list: UpdateListSheet               ## only the garage's has these two
var paper: TakeAlong
var _play: PlacePlay                    ## null in the garage
var _boxes: Dictionary[String, UpdateWindow] = {}
var _known: Dictionary[String, int] = {}   ## the screens that are listened to, by what Godot calls them: at the school they come and go
var _records: RecordsBox
var _wall_paper: Node3D
var _sat_at: String = ""
var _dark: Array[String] = []           ## those that are restarting


func _init(game: GarageGame, play: PlacePlay) -> void:
	super(game)
	_play = play


## The pages. The garage's own is asked for this once.
func build_sheets() -> void:
	list = UpdateListSheet.new()
	list.go_requested.connect(_on_go)
	list.send_requested.connect(func(errand: String, ids: Array) -> void: list.show_result(_send(errand, ids)))
	list.plan_requested.connect(_on_plan)
	list.office_added.connect(func() -> void: _sounds.play("pencil_write", -9.0))
	_game._places.add_sheet(list)
	paper = TakeAlong.new()
	paper.given.connect(_on_given)
	paper.changed.connect(func(more: bool) -> void: _sounds.play("pencil_write" if more else "pencil_rub", -9.0))
	_game._places.add_sheet(paper)


func _care() -> Dictionary:
	return _firm().get("care", {}) as Dictionary


func _rows() -> Array:
	return _care().get("updates", []) as Array


## The second update is out.
func is_on() -> bool:
	return not _rows().is_empty()


func _device(id: String) -> Dictionary:
	return (_state["devices"] as Dictionary).get(id, {}) as Dictionary


# ---------------------------------------------------------------------------
# What a place asks for

func enter() -> void:
	_sat_at = ""      # change() comes right after it, as for every place


## The room and its screens go, and the windows on them with them.
func leave() -> void:
	for id: String in _boxes.keys():
		drop(id)
	_records = null
	_wall_paper = null
	_sat_at = ""


func change(_before: Dictionary) -> void:
	for id: String in _screens():
		_show_on(id)
	_show_records()
	_show_wall_paper()
	_note_held()


## Whoever clicked the box away finds it there again the next time they sit down.
func on_process(_delta: float) -> void:
	var now: String = _game._seated_at if _screens().has(_game._seated_at) else ""
	if now == _sat_at:
		return
	_sat_at = now
	if now == "":
		return
	if _boxes.has(now):
		_boxes[now].come_back()
	if now == TREATMENT_PC:
		_try_records()


## Nothing in the rooms belongs to this but the list, and Desk answers for what hangs on a wall. `free_hands` is as in PlacePlay._prompt().
func prompt(_item: Interactable, _free_hands: String = "") -> Array:
	return []


func use(_item: Interactable) -> bool:
	return false


## The list on the wall. A computer is marked as any computer is. As in PlacePlay._mark(): {} when it is not about this.
func mark(target: Dictionary) -> Dictionary:
	if str(target["kind"]) != "thing" or str(target.get("thing", "")) != LIST or _wall_paper == null or not _wall_paper.visible:
		return {}
	return {"text": _game._errands._say("mark_hook"), "at": _wall_paper.global_position + Vector3(0, 0.19, 0), "around": _game._steps._around(_wall_paper), "kind": "thing", "targets": [LIST]}


# ---------------------------------------------------------------------------
# The computers

## In the garage the computers are the two on the benches. A place knows its own.
func _screens() -> Array[String]:
	var out: Array[String] = []
	for id: String in _play.screens() if _play != null else ["pc1", "pc2"]:
		if _game._monitors.has(id) and _device(id).has("patch"):
			out.append(id)
	return out


## The computer belongs to the X-ray firm and may not be updated. It asks for it all the same, for as long as the evening is about the clinic.
func _wants(id: String) -> bool:
	var device: Dictionary = _device(id)
	if not is_on() or bool(device.get("ill", false)) or _is_off(id):
		return false
	if id == CareErrands._saw() and bool(_care()["yellow_box"]):
		return false
	if PcCare.is_forbidden(id):
		return str(_care()["stage"]) == Care.FIX
	return int(device["patch"]) < PcCare.safe() or bool(device.get("restart", false))


func _waits(id: String) -> bool:
	return int(_device(id)["patch"]) >= PcCare.safe() and bool(_device(id).get("restart", false))


func _is_off(id: String) -> bool:
	return ((_care().get("night", {}) as Dictionary).get("off", []) as Array).has(id)


func _has_guard(id: String) -> bool:
	return is_on() and int(_device(id)["patch"]) >= PcCare.safe() and not bool(_device(id).get("restart", false)) and not bool(_device(id).get("ill", false))


func _show_on(id: String) -> void:
	var screen: PcScreen = _game._monitors[id].screen
	if _known.get(id, 0) != screen.get_instance_id():
		_known[id] = screen.get_instance_id()
		screen.guard_requested.connect(_on_guard.bind(id))
		screen.guard_undo_requested.connect(_on_undo.bind(id))
	_show_box(id, screen)
	# One that has no firewall, or none any more, is shown as a computer without the update.
	screen.set_guard(_device(id) if _has_guard(id) else {}, _near(id))


func _show_box(id: String, screen: PcScreen) -> void:
	var there: bool = _wants(id)
	if not _boxes.has(id):
		if not there:
			return
		var box: UpdateWindow = UpdateWindow.attach(screen)
		box.install_requested.connect(_on_install.bind(id))
		box.restart_requested.connect(_on_restart.bind(id))
		box.why_requested.connect(_on_why.bind(id))
		box.moment_changed.connect(_game._steps._refresh_guide, CONNECT_DEFERRED)
		_boxes[id] = box
	_boxes[id].show_state(there, there and _waits(id))


## The network the computer is in, as it is written: "192.168.1.0/24".
func _near(id: String) -> String:
	var port: Dictionary = _device(id)["ports"]["eth0"]
	var ip: int = Ip.parse(str(port["ip"]))
	var mask: int = Ip.parse(str(port["mask"]))
	return "%s/%d" % [Ip.to_text(Ip.network_of(ip, mask)), Ip.prefix_length(mask)] if ip >= 0 and mask >= 0 else ""


## The screen goes away, as those at the school do when somebody stands up.
func drop(id: String) -> void:
	if _boxes.has(id) and is_instance_valid(_boxes[id]):
		_boxes[id].detach()
	_boxes.erase(id)
	if _sat_at == id:
		_sat_at = ""


func _on_install(id: String) -> void:
	_answer(id, _host.submit(InstallUpdateCommand.new(id)))


func _on_restart(id: String) -> void:
	if _dark.has(id):
		return
	var reply: Dictionary = _host.submit(RestartPcCommand.new(id))
	if bool(reply["ok"]):
		await _black_out(id)
	else:
		_answer(id, reply)


## Everything that follows from it is shown already: the answer is written last, over that.
func _answer(id: String, reply: Dictionary) -> void:
	if _boxes.has(id):
		_boxes[id].show_result(reply)
	_game._steps._refresh_guide()


func _on_guard(on: bool, open: Array, id: String) -> void:
	_answer_guard(id, _host.submit(SetGuardCommand.new(id, on, open)))


## The computer restarts for it, and the window goes with the update.
func _on_undo(id: String) -> void:
	if _dark.has(id):
		return
	var reply: Dictionary = _host.submit(UndoUpdateCommand.new(id))
	if bool(reply["ok"]):
		await _black_out(id)
	else:
		_answer_guard(id, reply)


func _answer_guard(id: String, reply: Dictionary) -> void:
	if _game._monitors.has(id):
		_game._monitors[id].screen.show_guard_result(reply)
	_game._steps._refresh_guide()


## Black for a moment, as when anything is restarted.
func _black_out(id: String) -> void:
	var monitor: MonitorScreen = _game._monitors.get(id)
	if monitor != null:
		_dark.append(id)
		monitor.is_restarting = true
		monitor.set_powered(false)
		_game._steps._refresh_guide()
		await _game.get_tree().create_timer(BLACK).timeout
		_dark.erase(id)
		if is_instance_valid(monitor):
			monitor.is_restarting = false
			if not _is_off(id):
				monitor.set_powered(true)
	_game._steps._refresh_guide()


func _on_why(way: Dictionary, id: String) -> void:
	# What stops the records has been read now, and the card goes on from there.
	if is_on() and GuideCareC2.tells_why(_state, id, str(way.get("code", ""))):
		note_seen(GuideCareC2.why_key(_state))
	_game._last_ping = way
	_game._traces._note_trace(id)
	_game._desk._open_trace()


# ---------------------------------------------------------------------------
# The records in the treatment room

## Birgitta's computer no longer lets the treatment room in. The program there says so, and has the way it took.
func _show_records() -> void:
	if _play == null or _play.place != OutWork.CLINIC or not _game._monitors.has(TREATMENT_PC):
		return
	var shut: bool = is_on() and GuideCareC2.is_journal_shut(_state)
	if not shut:
		if _records != null:
			_records.put_away()
			_records = null
		return
	if _records == null:
		_records = RecordsBox.new()
		_records.setup(_game._monitors[TREATMENT_PC].screen)
		_records.why_requested.connect(_on_why.bind(TREATMENT_PC))


## The program asks for the records when somebody sits down at it, and after that when they press Why.
func _try_records() -> void:
	if _records == null:
		return
	var there: String = str(_device(RECORDS_PC)["ports"]["eth0"]["ip"])
	var reply: Dictionary = _host.submit(ConnectCommand.new(TREATMENT_PC, there, GuideCareC2.RECORDS_PORT))
	if _records != null:
		_records.show_result(reply)


# ---------------------------------------------------------------------------
# What has been seen, and the note about locked files

## Something the player has seen, for the steps that ask: one of GuideCareC2.SEEN, or list_key(). It is sent once.
func note_seen(key: String) -> void:
	if not (_firm()["seen"] as Dictionary).has(key):
		_host.submit(NoteSeenCommand.new(key))


## From here on nothing gets any further, and that may be talked about.
func is_held() -> bool:
	return str((_care().get("night", {}) as Dictionary).get("state", "")) in [NightGuest.HELD, NightGuest.CLEAN, NightGuest.OVER, NightGuest.DAWN] or (_firm()["seen"] as Dictionary).has("night_held")


## It is noted when the command that did it is finished, and not in the middle of it.
func _note_held() -> void:
	if _play != null and _play.place == OutWork.CLINIC and str((_care().get("night", {}) as Dictionary).get("state", "")) == NightGuest.HELD and not (_firm()["seen"] as Dictionary).has("night_held"):
		note_seen.call_deferred("night_held")


## A reality note for whoever has this. The one about locked files would tell what the night is about, so it waits until it is held.
func open_note(id: String) -> void:
	if id != LOCKED_NOTE or is_held():
		_game._desk._open_note(id)


# ---------------------------------------------------------------------------
# The list on the wall

func _show_wall_paper() -> void:
	if _play == null or _play.place != OutWork.OFFICE or _play.room == null:
		return
	var there: bool = has_list()
	if _wall_paper == null:
		if not there:
			return
		_wall_paper = _game._errands._new_paper(LIST, _play.room)
		_wall_paper.transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, deg_to_rad(LIST_LEAN)) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3.ONE * LIST_SIZE), LIST_AT)
		var spot := _wall_paper.get_node("Use") as Interactable
		spot.kind = "thing"
		spot.target = LIST
		var small := _wall_paper.get_node("Text") as Label3D
		small.width *= small.pixel_size / ROW_LETTERS
		small.pixel_size = ROW_LETTERS
	_wall_paper.visible = there
	(_wall_paper.get_node("Use") as Interactable).enabled = there
	(_wall_paper.get_node("Heading") as Label3D).text = title()
	var said: Dictionary = CareLines.words()["pages"][LIST]
	(_wall_paper.get_node("Text") as Label3D).text = "\n".join(PackedStringArray(_rows().map(func(one: Dictionary) -> String: return "%s:  %s" % [one["name"], said[one["state"]]])))


## It hangs there from the day the clinic has the update.
func has_list() -> bool:
	return is_on() and Care.STAGES.find(str(_care()["stage"])) >= Care.STAGES.find(Care.REST)


static func title() -> String:
	return str(CareLines.words()["pages"][LIST]["title"])


func open_list() -> void:
	if not has_list():
		return
	note_seen(GuideCareC2.list_key(int(_firm()["day"])))
	refresh_list()
	_game._desk._show_sheet(list)


## Desk asks for it when the state changes while the list lies open.
func refresh_list() -> void:
	var slips: Array = []
	var on_the_way: Dictionary = {}
	for errand: String in CareErrand.REST_LINES:
		if can_send(errand):
			if not sent(errand).is_empty():
				on_the_way[errand] = sent(errand)
			for slip: Dictionary in slips_for(errand):
				slips.append(slip.merged({"errand": errand}))
	list.show_list(_rows(), _care().get("goer", {}) as Dictionary, slips, _care().get("plan", {}) as Dictionary, int(_firm()["day"]), on_the_way)


func _on_go(site: String) -> void:
	_game._desk._close_sheet()
	_game._places.outing.show_map(str(SITES.get(site, site)))


func _on_plan(sites: Array, day: int, at: String) -> void:
	var reply: Dictionary = _host.submit(PlanUpdatesCommand.new(sites, day, at))
	list.show_result(reply)
	_after(reply)


func _after(reply: Dictionary) -> void:
	if bool(reply["ok"]):
		_sounds.play("paper", -4.0)
		_game._save()
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# Somebody who takes a paper along

func _hook(errand: String) -> Dictionary:
	for one: Dictionary in (_firm().get("errands", {}) as Dictionary).get("papers", []) as Array:
		if str(one["id"]) == errand:
			return one
	return {}


## Zeb or whoever works for us, with a paper that still hangs there.
func can_send(errand: String) -> bool:
	return not (_care().get("goer", {}) as Dictionary).is_empty() and str(_hook(errand).get("state", "")) == Errands.OPEN and (CareErrand.LINES.has(errand) or CareErrand.REST_LINES.has(errand))


static func words() -> Dictionary:
	return OutWork.read_file(WORDS)[LIST]


## What is on the way already: {"who", "lines", "day"}, or {}.
func sent(errand: String) -> Dictionary:
	var out: Variant = _hook(errand).get("sent", {})
	return out as Dictionary if out is Dictionary else {}


## What can be written on this paper, as SlipPad takes it. What was written the last time is on it, first and in that order.
func slips_for(errand: String) -> Array:
	var texts: Dictionary = CareLines.words()["staff"]["lines"]
	var values: Dictionary = (_care().get("school", {}) as Dictionary).duplicate()
	var in_rest: Dictionary = Care.c2("rest")["let_in"]
	values.merge({"pcs": words()["pcs"], "port": int(in_rest["port"]), "device": _device(str(in_rest["device"])).get("name", "")}, true)
	var written: Array = sent(errand).get("lines", [])
	var known: Array = CareErrand.LINES.get(errand, CareErrand.REST_LINES.get(errand, []))
	var out: Array = []
	for id: String in written.filter(func(one: String) -> bool: return known.has(one)) + known.filter(func(one: String) -> bool: return not written.has(one)):
		var line: Dictionary = texts[id]
		var text: String = str(line["typed_text"] if id == "range" and str(values.get("how", "")) == "typed" else line["text"])
		out.append({"id": id, "text": text.format(values), "if_not": false, "is_try": false, "picked": written.has(id)})
	return out


## From a paper on the hooks.
func open_paper(errand: String) -> void:
	if not can_send(errand):
		return
	var goer: Dictionary = _care()["goer"]
	paper.show_paper(errand, goer, slips_for(errand), CareWork.words("places")[errand])
	_game._desk._show_sheet(paper)


func _send(errand: String, ids: Array) -> Dictionary:
	var reply: Dictionary = _host.submit(SendErrandCommand.new(errand, ids))
	_after(reply)
	return reply


func _on_given(errand: String, ids: Array) -> void:
	var who: String = str((_care()["goer"] as Dictionary).get("called", ""))
	var reply: Dictionary = _send(errand, ids)
	paper.show_result(reply)
	if bool(reply["ok"]):
		_game._desk._close_sheet()
		_hud.say(_goes(who, errand, int(reply["go_day"])), 7.0)


static func _goes(who: String, errand: String, day: int) -> String:
	return str(words()["sent"]).format({"who": who, "site": CareWork.words("places")[errand], "date": GameDate.of(day)["text"]})


## What the paper on the hook says about it: who is on the way with it, and what they told who have been there.
func about(errand: String) -> PackedStringArray:
	var out := PackedStringArray()
	var tells: Variant = _hook(errand).get("tells", {})
	if tells is Dictionary and not (tells as Dictionary).is_empty():
		var texts: Dictionary = (CareLines.words()["staff"]["tells"] as Dictionary).get(tells["who"], {})
		for one: Dictionary in tells["said"]:
			if texts.has(one["id"]):
				out.append("%s: \"%s\"" % [CareErrand.called(str(tells["who"])), str(texts[one["id"]]).format(one["values"])])
	if not sent(errand).is_empty():
		out.append(_goes(CareErrand.called(str(sent(errand)["who"])), errand, int(sent(errand)["day"])))
	return out


# ---------------------------------------------------------------------------

## The paper for somebody who goes to one place: the lines that can be written on it, and the button that hands it over.
class TakeAlong:
	extends Sheet

	signal given(errand: String, ids: Array)
	signal changed(more: bool)

	const PAD := Vector2(560, 520)

	var pad: SlipPad
	var give: Button
	var _how: Label
	var _problem: Label
	var _errand: String = ""
	var _count: int = 0

	func _init() -> void:
		super()
		sheet_size = Vector2(PAD.x + 60.0, 300)
		_how = make_text("", "Small")
		content.add_child(_how)
		pad = SlipPad.new()
		pad.custom_minimum_size = PAD
		content.add_child(pad)
		pad.changed.connect(_on_changed)
		_problem = make_text("", "Problem")
		_problem.custom_minimum_size.y = 28.0
		content.add_child(_problem)
		give = make_button("", "tick")
		give.size_flags_horizontal = Control.SIZE_SHRINK_END
		give.pressed.connect(func() -> void:
			if not is_double_click():
				given.emit(_errand, pad.ids()))
		content.add_child(give)

	func show_paper(errand: String, goer: Dictionary, slips: Array, site: String) -> void:
		var its: Dictionary = FixPlay.words()
		var who: String = str(goer["called"])
		_errand = errand
		set_title(str(its["paper_title"]).format({"who": who, "site": site}))
		var how: String = str(its["paper_how"]).format({"who": who})
		if str(goer.get("why", "")) != "":
			how += " " + str(its["busy"]).format({"who": who, "date": GameDate.of(int(goer["day"]))["text"], "why": goer["why"]})
		_how.text = how
		give.text = str(its["give"]).format({"who": who})
		var on_pad: Dictionary = (its["paper"] as Dictionary).duplicate()
		on_pad["head"] = str(on_pad["head"]).format({"who": who})
		pad.words = on_pad
		pad.fit(PAD)
		pad.show_slips(slips, true)
		_count = pad.ids().size()
		_show_give()
		refit()

	func show_result(reply: Dictionary) -> void:
		if not bool(reply.get("ok", false)):
			_problem.text = str(reply.get("text", ""))
			refit()

	func _on_changed(_slips: Array) -> void:
		var now: int = pad.ids().size()
		changed.emit(now > _count)
		_count = now
		_show_give()

	func _show_give() -> void:
		give.disabled = _count == 0
		_problem.text = str(FixPlay.words()["nothing_on_it"]) if _count == 0 else ""


## The program with the records, on the computer that can't get at them: what came of it, and Why.
class RecordsBox:
	extends Panel

	signal why_requested(way: Dictionary)

	const SIZE := Vector2(604, 172)

	var _text: Label
	var _why: Button
	var _way: Dictionary = {}

	func setup(screen: PcScreen) -> void:
		add_theme_stylebox_override("panel", screen._raised(PcScreen.FRAME))
		size = SIZE
		position = Vector2(PcScreen.EDGE, screen.size.y - PcScreen.TASKBAR - SIZE.y - PcScreen.EDGE)
		var head := ColorRect.new()
		head.color = PcScreen.TITLE
		head.position = Vector2(6, 6)
		head.size = Vector2(SIZE.x - 12.0, 34)
		add_child(head)
		head.add_child(screen._label(str(CopyWork.facts()["patients"]["title"]), screen._ui_bold, 21, Color.WHITE, Vector2(10, 4)))
		_text = screen._label("", screen._ui_font, 21, PcScreen.INK, Vector2(20, 46))
		_text.size = Vector2(SIZE.x - 40.0, 76)
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(_text)
		_why = screen._button(str(CareLines.words()["pages"]["yellow_box"]["why"]), Rect2(SIZE.x - 128.0, SIZE.y - 46.0, 110, 38))
		_why.pressed.connect(func() -> void: why_requested.emit(_way))
		add_child(_why)
		visible = false
		screen.add_child(self)

	func show_result(reply: Dictionary) -> void:
		_way = reply.get("connect", {}) as Dictionary
		_text.text = str(_way.get("title", reply.get("text", "")))
		_why.visible = not _way.is_empty()
		visible = true
		move_to_front()

	func put_away() -> void:
		queue_free()
