class_name NewPlaythroughSheet
extends "res://ui/sheets/sheet.gd"
## What a new playthrough is to be called.

signal begin_wanted(playthrough_name: String)

var _name: LineEdit
var _wrong: Label


func _init() -> void:
	super()
	sheet_size = Vector2(640, 300)
	set_title("New playthrough")
	_close_button.visible = false
	content.add_child(make_text("What do you want to call it? You can change the name later. Your other playthroughs stay as they are."))
	_name = LineEdit.new()
	_name.max_length = Playthroughs.LONGEST_NAME
	_name.text_submitted.connect(func(_text: String) -> void: _begin())
	content.add_child(_name)
	_wrong = make_text("", "Problem")
	content.add_child(_wrong)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	content.add_child(foot)
	var begin: Button = make_button("Begin", "arrow")
	begin.pressed.connect(_begin)
	foot.add_child(begin)
	var back: Button = make_button("Back", "cross")
	back.pressed.connect(_cancel)
	foot.add_child(back)
	_first_focus = _name


func ask(suggested: String) -> void:
	_name.text = suggested
	_wrong.visible = false
	open_sheet()
	_name.select_all()


func show_wrong(text: String) -> void:
	_wrong.text = text
	_wrong.visible = true
	refit()
	_name.grab_focus()


func _begin() -> void:
	if not is_double_click():
		begin_wanted.emit(_name.text)
