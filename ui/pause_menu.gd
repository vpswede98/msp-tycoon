class_name PauseMenu
extends "res://ui/sheets/sheet.gd"
## The pause menu. Settings are read from and written to GameSettings at once. The game
## listens for the signals and does the rest: applying a graphics preset to its own
## environment, turning the mouse, saving, leaving.
##
## Resume, Esc and Close all emit resume_requested and close the sheet.

signal resume_requested
## The player pressed "Save now". Answer with set_saved_text().
signal save_requested
## The player wants what is played now saved a second time, under this name. Answer with show_copy().
signal copy_requested(copy_name: String)
## Somebody else has saved the playthrough. The player wants this one there all the same, and the other one kept. Answer with set_others().
signal save_here_requested
## These two save first. When that does not work, answer with ask_to_leave().
signal start_screen_requested
signal quit_requested
## The player chose a preset. It is already saved. Apply it with GraphicsPresets.apply().
## The same is sent when only the sharpness was changed.
signal graphics_changed(preset: String)
## The player moved the slider. It is already saved.
signal sensitivity_changed(value: float)
## The player turned "Show where to click" on or off. It is already saved.
signal guidance_changed(on: bool)

## Every control in the game: the key, then what it does.
const CONTROLS: Array = [
	["W A S D", "Walk"],
	["Mouse", "Look around"],
	["Left click", "Use what you look at"],
	["Right click", "Put back what you are holding"],
	["Hold right click", "Look closer"],
	["Left Ctrl or C", "Crouch"],
	["F1", "Ask Jocke again"],
	["Tab", "See your drawing"],
	["Esc", "Stand up, close a sheet, open this menu"],
]

## Only away from the garage is there a drawing to look at.
var _drawing_row: Array[Control] = []
## The keys of the place the player is in, last in the list.
var _keys: GridContainer
var _own_rows: Array[Control] = []
var _resume: Button
var settings: SettingsPart
var _main_buttons: HBoxContainer
var _save: Button
var _save_copy: Button
var _saved_line: Label
## The save the player is in, for the name of a copy.
var own_save: String = ""
## Where the name of the copy is written.
var _copy: PanelContainer
var _copy_name: LineEdit
var _copy_line: Label
## The question when leaving would cost the player something.
var _confirm: PanelContainer
var _confirm_line: Label
var _stay: Button
var _leave: Callable
var _leave_button: Button
## What only is there when somebody else has saved the playthrough.
var _others_buttons: Array[Button] = []
var _others: String = ""          ## the sentence about it, "" when nobody has
var _copy_words: Label


func _init() -> void:
	super()
	sheet_size = Vector2(1330, 540)  # wide enough for one line to a key, also where a room has keys of its own
	tilt_degrees = 0.8
	set_title("Paused")

	_resume = make_button("Resume", "arrow")
	_resume.pressed.connect(_on_resume)
	content.add_child(_resume)
	_first_focus = _resume
	content.add_child(HSeparator.new())

	# Settings on the left, the list of controls on the right.
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	content.add_child(columns)
	settings = SettingsPart.new(self)
	settings.size_flags_stretch_ratio = 0.92
	settings.graphics_changed.connect(graphics_changed.emit)
	settings.sensitivity_changed.connect(sensitivity_changed.emit)
	settings.guidance_changed.connect(guidance_changed.emit)
	columns.add_child(settings)
	columns.add_child(VSeparator.new())
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(controls)

	controls.add_child(make_heading("Controls"))
	var keys := GridContainer.new()
	keys.name = "ControlsList"
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 18)
	keys.add_theme_constant_override("v_separation", 9)
	controls.add_child(keys)
	_keys = keys
	for entry: Array in CONTROLS:
		var row: Array[Control] = _add_key(entry)
		if str(entry[0]) == "Tab":
			_drawing_row = row
	set_has_drawing(false)
	# Saving sits under the controls: the button, and under it when it was last done.
	controls.add_child(HSeparator.new())
	var saving := HBoxContainer.new()
	saving.add_theme_constant_override("separation", 12)
	controls.add_child(saving)
	_save = make_button("Save now", "tick")
	_save.pressed.connect(func() -> void: save_requested.emit())
	saving.add_child(_save)
	_save_copy = make_button("Save a copy with a name", "note")
	_save_copy.pressed.connect(_ask_for_name)
	saving.add_child(_save_copy)
	_copy = _build_copy()
	controls.add_child(_copy)
	_saved_line = make_text("", "Small")
	_saved_line.visible = false
	controls.add_child(_saved_line)
	content.add_child(HSeparator.new())

	_main_buttons = HBoxContainer.new()
	_main_buttons.add_theme_constant_override("separation", 12)
	content.add_child(_main_buttons)
	var to_start: Button = make_button("To the start screen", "arrow")
	to_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	to_start.pressed.connect(func() -> void: start_screen_requested.emit())
	_main_buttons.add_child(to_start)
	var quit: Button = make_button("Quit to desktop", "close")
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(func() -> void: quit_requested.emit())
	_main_buttons.add_child(quit)

	_confirm = PanelContainer.new()
	_confirm.theme_type_variation = "Field"
	_confirm.visible = false
	content.add_child(_confirm)
	var ask := VBoxContainer.new()
	ask.add_theme_constant_override("separation", 10)
	_confirm.add_child(ask)
	_confirm_line = make_text("")
	ask.add_child(_confirm_line)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", 12)
	ask.add_child(answers)
	var as_copy: Button = make_button("Save mine with a new name", "note")
	as_copy.pressed.connect(func() -> void:
		if not is_double_click():
			_set_confirm_visible(false)
			_ask_for_name())
	var here: Button = make_button("Save mine here", "tick")
	here.pressed.connect(func() -> void:
		if not is_double_click():
			save_here_requested.emit())
	_others_buttons = [as_copy, here]
	for button: Button in _others_buttons:
		answers.add_child(button)
	_stay = make_button("Stay here", "cross")
	_stay.pressed.connect(_hide_confirm)
	answers.add_child(_stay)
	_leave_button = make_button("Leave without saving", "arrow")
	_leave_button.pressed.connect(func() -> void:
		if not is_double_click():
			_leave.call())
	answers.add_child(_leave_button)


func _build_copy() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "Field"
	panel.visible = false
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 8)
	panel.add_child(lines)
	_copy_words = make_text("")
	lines.add_child(_copy_words)
	_copy_name = LineEdit.new()
	_copy_name.max_length = Playthroughs.LONGEST_NAME
	_copy_name.text_submitted.connect(func(_text: String) -> void: _send_copy())
	lines.add_child(_copy_name)
	_copy_line = make_text("", "Problem")
	lines.add_child(_copy_line)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", 12)
	lines.add_child(answers)
	var send: Button = make_button("Save the copy", "tick")
	send.pressed.connect(_send_copy)
	answers.add_child(send)
	var back: Button = make_button("No copy", "cross")
	back.pressed.connect(_no_copy)
	answers.add_child(back)
	return panel


func _ask_for_name() -> void:
	_copy_name.text = Playthroughs.copy_name(Playthroughs.name_at(own_save))
	_copy_line.visible = false
	_copy_words.text = "What should the copy be called? It becomes a playthrough of its own, and you go on in the one you are in." if _others == "" \
			else "What should yours be called? It becomes a playthrough of its own, and you go on in that one."
	_copy.visible = true
	_saved_line.visible = false
	_save_copy.disabled = true
	refit()
	_copy_name.grab_focus()
	_copy_name.select_all()


func _send_copy() -> void:
	if not is_double_click():
		copy_requested.emit(_copy_name.text)


## How it went with the copy. With `ok` the name field goes, and the line says where the copy is.
func show_copy(ok: bool, text: String) -> void:
	if ok:
		_hide_copy()
		set_saved_text(text)
		return
	_copy_line.text = text
	_copy_line.visible = true
	refit()
	_copy_name.grab_focus()


## Thinking better of it. When somebody else has saved this one, the question that led here comes back.
func _no_copy() -> void:
	_hide_copy()
	if _others != "":
		_ask()


func _hide_copy() -> void:
	var was_asking: bool = _copy.visible
	_copy.visible = false
	_save_copy.disabled = false
	_show_saved_line()
	if was_asking and is_open and _save_copy.is_inside_tree():
		_save_copy.grab_focus()
	refit()


## The line under "Save now": when the game was last saved, or why it could not be.
## Empty takes the line away.
func set_saved_text(text: String) -> void:
	_saved_line.text = text
	_show_saved_line()
	refit()


## Not while a name is asked for, and not when the same sentence stands in the question below.
func _show_saved_line() -> void:
	_saved_line.visible = _saved_line.text != "" and not _copy.visible and not (_confirm.visible and _others != "")


## True where the player has a drawing of the place, so that Tab does something.
func _add_key(entry: Array) -> Array[Control]:
	var key := Label.new()
	key.text = str(entry[0])
	key.theme_type_variation = "Mono"
	key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_keys.add_child(key)
	var does: Label = make_text(str(entry[1]))
	does.custom_minimum_size.x = 170.0
	_keys.add_child(does)
	return [key, does]


## [[key, what it does]] for what can be done only where the player is.
func set_own_keys(entries: Array) -> void:
	for part: Control in _own_rows:
		part.queue_free()
	_own_rows.clear()
	for entry: Array in entries:
		_own_rows.append_array(_add_key(entry))


func set_has_drawing(on: bool) -> void:
	for part: Control in _drawing_row:
		part.visible = on


## Open the menu showing the current settings.
func open_menu() -> void:
	settings.fill()
	_hide_confirm()
	_hide_copy()
	refit()
	open_sheet()


func open_sheet() -> void:
	if not is_open:
		settings.fill()
		_leave = Callable()
		_set_confirm_visible(false)
		_hide_copy()
		if _others != "":
			_ask()
	super()


func _on_resume() -> void:
	resume_requested.emit()
	close_sheet()


## The game could not be saved. `why` says so. `leave` is what is done when the player goes all the same.
func ask_to_leave(why: String, leave: Callable) -> void:
	_hide_copy()
	_leave = leave
	is_double_click()  # the second click of two on the button before this must not answer it
	_ask(why)


## Somebody else has saved the playthrough that is played, and `why` says so. "" when that is over. It is asked about as long as the menu is open.
func set_others(why: String) -> void:
	var is_new: bool = why != _others
	_others = why
	if why == "" and is_new:
		_set_confirm_visible(false)
	elif why != "" and is_open and not _copy.visible and (is_new or not _confirm.visible):
		_ask()
	refit()


## Yours has been saved after all. If the player was on the way out, that is where it goes on.
func go_on_leaving() -> void:
	var leave: Callable = _leave
	_leave = Callable()
	if leave.is_valid():
		leave.call()


func _ask(why: String = _others) -> void:
	var is_leaving: bool = _leave.is_valid()
	_confirm_line.text = why
	if _others != "":
		_confirm_line.text += " You can save yours with a new name and go on in that one. Or you save yours here, and then the other one gets a name of its own under My playthroughs."
	if is_leaving:
		_confirm_line.text += " If you leave now, what you have done since it was last saved is lost."
	_leave_button.visible = is_leaving
	for button: Button in _others_buttons:
		button.visible = _others != ""
	_set_confirm_visible(true)
	if _stay.is_inside_tree():
		_stay.grab_focus()
	refit()


func _hide_confirm() -> void:
	var was_asking: bool = _confirm.visible
	_leave = Callable()
	_set_confirm_visible(false)
	if was_asking and is_open and _resume.is_inside_tree():
		_resume.grab_focus()
	refit()


func _set_confirm_visible(asking: bool) -> void:
	_confirm.visible = asking
	_show_saved_line()
	_main_buttons.visible = not asking


## Esc backs out of the question first. Otherwise it resumes.
func _cancel() -> void:
	if _confirm.visible:
		_hide_confirm()
		return
	if _copy.visible:
		_no_copy()
		return
	_on_resume()
