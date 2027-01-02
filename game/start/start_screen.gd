class_name StartScreen
extends Node3D
## The first thing anybody sees: the garage in the evening, seen from the bench, and a page with what can be done. It knows of no game. It asks
## Playthroughs what there is, and SceneChange takes the player there.
##
## The room is game/start/start_room.tscn, which tools/godot/build_start_room.gd takes out of the garage itself.

const GAME := "res://game/garage/garage_game.gd"
const NETWORK_MODE := "res://game/network/network_mode.gd"
const CONTINUE := "continue"
const LIST := "list"
const NEW := "new"
const NETWORK := "network"
const SETTINGS := "settings"
const QUIT := "quit"
const ROOM := "res://game/start/start_room.tscn"
const DARK := 0.45         ## the black in front of the room goes in this time, and then the lamp is lit
## The page waits this long, in seconds, for what has to be read from a whole save. After that it comes without it.
const WAIT_FOR_SAVES := 0.6
const LIGHT_OUT := 0.35    ## from the click of the lamp until the game is gone

var _words: Dictionary = {}
var _entries: Array[Dictionary] = []
var _bench: StartBench
var _black: ColorRect
var _page: StartPage
var _list: PlaythroughsSheet
var _new: NewPlaythroughSheet
var _settings: StartSettingsSheet
var _is_leaving: bool = false
var _opened_with: String = ""      ## the line that opened the sheet
var _looking: int = -1             ## the task that reads whole saves, -1 for none
var _stop_looking: bool = false
var _looked: Array[Dictionary] = []
var _lock := Mutex.new()


func _ready() -> void:
	Pointer.let_go()
	_words = Playthroughs.words()
	GameSettings.load_settings()
	if GameSettings.is_new and DisplayServer.get_name() != "headless":
		GameSettings.choose_preset(FirstLevel.for_card(RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_type(),
				RenderingServer.get_video_adapter_api_version()))
	GameSettings.apply_audio_and_window()
	_bench = (load(ROOM) as PackedScene).instantiate() as StartBench
	add_child(_bench)
	_bench.apply_graphics()
	_bench.pointed.connect(_on_thing_pointed)
	_bench.chosen.connect(_on_chosen)
	_build_ui()
	_entries = Playthroughs.all()
	_look_at_saves()
	_begin()


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.name = "Ui"
	add_child(ui)
	_page = StartPage.new()
	_page.visible = false
	_page.chosen.connect(_on_chosen)
	_page.pointed.connect(_bench.point_at)
	ui.add_child(_page)
	_list = PlaythroughsSheet.new()
	_list.open_wanted.connect(play)
	_list.opened_wanted.connect(_on_opened_wanted)
	_list.rename_wanted.connect(_on_rename)
	_list.copy_wanted.connect(_on_copy)
	_list.throw_away_wanted.connect(_on_throw_away)
	_new = NewPlaythroughSheet.new()
	_new.begin_wanted.connect(_on_begin)
	_settings = StartSettingsSheet.new()
	_settings.settings.graphics_changed.connect(func(_preset: String) -> void: _bench.apply_graphics())
	for sheet: Sheet in [_list, _new, _settings]:
		sheet.left_room = 100000.0  # as far to the right as it can lie, so that the bench is seen beside it
		sheet.closed.connect(_on_sheet_closed)
		ui.add_child(sheet)
	# Nothing is seen of a room that is still being lit.
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(_black)


## The page comes when the saves have been looked at, or without them when that takes long.
func _begin() -> void:
	var until: int = Time.get_ticks_msec() + int(WAIT_FOR_SAVES * 1000.0)
	while _looking != -1 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if _is_leaving:
		return
	_page.visible = true
	_fill_page()
	SceneChange.have_ready(SceneChange.GARAGE)
	_bench.set_lamp(true)
	if Playthroughs.sent_back != "":
		# The game could not go on from it, and has moved nothing.
		_say_why(Playthroughs.sent_back)
		Playthroughs.sent_back = ""
	var lift: Tween = create_tween()
	lift.tween_property(_black, "modulate:a", 0.0, DARK).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _fill_page() -> void:
	var lines: Array = []
	var last: Dictionary = _last_played()
	if not last.is_empty():
		var known: String = Playthroughs.where_text(last, _words)
		if bool(last["is_known"]):
			known = "%s, %s" % [Playthroughs.date_text(last), PaperTheme.kr(int(last["money"]))]
		lines.append([CONTINUE, "Continue", "\n".join([str(last["name"]), known, Playthroughs.played_text(last, _words)])])
	if not _entries.is_empty():
		lines.append([LIST, "My playthroughs", ""])
	lines.append([NEW, "New playthrough", ""])
	if has_network_mode():
		lines.append([NETWORK, "Network mode", "Draw a network, set it up and see if it works"])
	lines.append([SETTINGS, "Settings", ""])
	lines.append([QUIT, "Quit", ""])
	_page.show_lines(lines)
	var month: Dictionary = GameDate.of(int(last["day"])) if not last.is_empty() and bool(last["is_known"]) else {"year": 2008, "month": 1, "day": 0}
	_bench.show_month(int(month["year"]), int(month["month"]), int(month["day"]))
	var names := PackedStringArray()
	if not last.is_empty():
		names.append(str(last["name"]))
	for entry: Dictionary in _entries:
		if last.is_empty() or str(entry["id"]) != str(last["id"]):
			names.append(str(entry["name"]))
	_bench.show_things(PackedStringArray(_page.lines.keys()), names)


## The one played last, of those that can be opened. {} when there is none.
func _last_played() -> Dictionary:
	for entry: Dictionary in _entries:
		if Playthroughs.can_open(entry):
			return entry
	return {}


static func has_network_mode() -> bool:
	return ResourceLoader.exists(NETWORK_MODE)


# ---------------------------------------------------------------------------
# What is in the saves

## Looks into the files in a thread of its own. The picture never waits for a disk.
func _look_at_saves() -> void:
	_finish_looking()
	var unsure: Array[Dictionary] = []
	for entry: Dictionary in _entries:
		if not bool(entry["is_sure"]):
			unsure.append(entry)
	if unsure.is_empty():
		return
	_stop_looking = false
	_looking = WorkerThreadPool.add_task(func() -> void:
		for entry: Dictionary in unsure:
			if _stop_looking:
				return
			var seen: Dictionary = Playthroughs.looked_at(entry)
			_lock.lock()
			_looked.append(seen)
			_lock.unlock())


func _process(_delta: float) -> void:
	if _looking == -1:
		return
	var is_done: bool = WorkerThreadPool.is_task_completed(_looking)
	_take_what_was_seen()
	if is_done:
		WorkerThreadPool.wait_for_task_completion(_looking)
		_looking = -1


func _take_what_was_seen() -> void:
	_lock.lock()
	var seen: Array[Dictionary] = _looked.duplicate()
	_looked.clear()
	_lock.unlock()
	if seen.is_empty():
		return
	for entry: Dictionary in seen:
		Playthroughs.remember(entry)
		for i: int in _entries.size():
			if str(_entries[i]["id"]) == str(entry["id"]):
				_entries[i] = entry
	_show_entries()


## No file is open any more when this returns.
func _finish_looking() -> void:
	if _looking == -1:
		return
	_stop_looking = true
	WorkerThreadPool.wait_for_task_completion(_looking)
	_looking = -1
	_take_what_was_seen()


## The list again after something in it was changed.
func _read_again(choose: String = "") -> void:
	var seen: Dictionary = {}
	for entry: Dictionary in _entries:
		seen[str(entry["id"])] = entry
	_entries = Playthroughs.all()
	for entry: Dictionary in _entries:
		var before: Dictionary = seen.get(str(entry["id"]), {})
		if not before.is_empty() and bool(before["is_sure"]) and (bool(entry["is_known"]) or not bool(before["is_known"])):
			entry["is_sure"] = true
			entry["how"] = before["how"]
	_look_at_saves()
	_show_entries(choose)


func _show_entries(choose: String = "") -> void:
	if _page.visible:
		_fill_page()
	_list.show_entries(_entries, choose)


# ---------------------------------------------------------------------------
# What is chosen

func _on_chosen(what: String) -> void:
	if _is_leaving or _is_sheet_open():
		return
	_opened_with = what
	match what:
		CONTINUE:
			play(str(_last_played()["id"]))
		LIST:
			_list.show_entries(_entries, str(_entries[0]["id"]))
			_open(_list)
		NEW:
			_page.visible = false
			_new.ask(Playthroughs.free_name(_entries))
		SETTINGS:
			_open(_settings)
		NETWORK:
			_leave_for_network()
		QUIT:
			_quit()


## The mouse is over something on the bench. The line about it is pointed at too.
func _on_thing_pointed(what: String) -> void:
	if not _is_leaving and _page.visible and _page.pointed_at() != what:
		_page.point_at(what)


func _open(sheet: Sheet) -> void:
	_page.visible = false
	sheet.open_sheet()


func _is_sheet_open() -> bool:
	return _list.is_open or _new.is_open or _settings.is_open


func _on_sheet_closed() -> void:
	if _is_leaving:
		return
	_page.visible = true
	_fill_page()
	_page.point_at(_opened_with)


## Into a playthrough. The words stand on the black card while the garage is made ready. The save is looked at first: the list may not have come to
## this one yet, or it may have been changed since.
func play(id: String) -> void:
	if _is_leaving:
		return
	_finish_looking()
	var entry: Dictionary = _look_now(id)
	if entry.is_empty():
		return
	if not Playthroughs.can_open(entry):
		_say_why(id)
		return
	_is_leaving = true
	SceneChange.go(self, SceneChange.GARAGE, str(entry["name"]), func() -> void:
		Playthroughs.opened(id)
		# By name: whoever only opens the start screen does not have to wait for the whole game to be read.
		(load(GAME) as GDScript).set("save_path", Playthroughs.path_of(id)))


## What is known of this one after a look into its file now. {} when it is not in the list.
func _look_now(id: String) -> Dictionary:
	for i: int in _entries.size():
		if str(_entries[i]["id"]) != id:
			continue
		SaveFile.patience = SaveFile.QUICK
		_entries[i] = Playthroughs.looked_at(_entries[i])
		SaveFile.patience = SaveFile.PATIENCE
		Playthroughs.remember(_entries[i])
		return _entries[i]
	return {}


## The list, open at the one that cannot be opened. There it says why.
func _say_why(id: String) -> void:
	if _look_now(id).is_empty():
		return
	_opened_with = LIST
	_show_entries(id)
	if _list.is_open:
		_list.point_at_chosen()
	else:
		_open(_list)


func _on_opened_wanted(id: String) -> void:
	if _is_leaving:
		return
	_finish_looking()
	if not Playthroughs.take_opened(id):
		_list.show_wrong(Playthroughs.last_error)
		return
	_entries = Playthroughs.all()
	play(id)


func _on_begin(playthrough_name: String) -> void:
	if _is_leaving:
		return
	_finish_looking()
	var id: String = Playthroughs.begin(playthrough_name)
	if id == "":
		_new.show_wrong(Playthroughs.last_error)
		return
	_entries = Playthroughs.all()
	play(id)


func _on_rename(id: String, new_name: String) -> void:
	_finish_looking()
	if Playthroughs.rename(id, new_name):
		_read_again(id)
		_list.point_at_chosen()
	else:
		_list.show_wrong(Playthroughs.last_error)


func _on_copy(id: String, copy_name: String) -> void:
	_finish_looking()
	var copy: String = Playthroughs.copy(id, copy_name)
	if copy == "":
		_list.show_wrong(Playthroughs.last_error)
		return
	_read_again(copy)
	_list.point_at_chosen()


func _on_throw_away(id: String) -> void:
	_finish_looking()
	if not Playthroughs.throw_away(id):
		_list.show_wrong(Playthroughs.last_error)
		return
	_read_again()
	if _entries.is_empty():
		_opened_with = NEW
		_list.close_sheet()
	else:
		_list.point_at_chosen()


func _leave_for_network() -> void:
	_finish_looking()
	(load(NETWORK_MODE) as GDScript).call("open", get_tree())


func _quit() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	_bench.set_lamp(false)
	get_tree().create_timer(LIGHT_OUT).timeout.connect(get_tree().quit)


func _exit_tree() -> void:
	_stop_looking = true
	if _looking != -1:
		WorkerThreadPool.wait_for_task_completion(_looking)
		_looking = -1
