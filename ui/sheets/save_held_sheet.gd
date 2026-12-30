class_name SaveHeldSheet
extends "res://ui/sheets/sheet.gd"
## Another program holds the saved game when the game starts. This lies there instead of the game until the file is free: nothing is begun
## behind it. It decides nothing, and only says what the player wants.

signal again_wanted
signal quit_wanted

const EVERY := 4.0          ## seconds between the tries it asks for by itself

var _words: Dictionary = {}
var _tried: Label
var _left: float = EVERY


func _init() -> void:
	super()
	_words = JSON.parse_string(FileAccess.get_file_as_string("res://data/save_held.json")) as Dictionary
	sheet_size = Vector2(820, 400)
	set_title(str(_words["title"]))
	# There is no game to go back to, so the ways on are the two below.
	_close_button.visible = false
	content.add_child(make_text(str(_words["what"])))
	content.add_child(make_text(str(_words["helps"])))
	_tried = make_text("", "Small")
	content.add_child(_tried)
	var air := Control.new()
	air.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(air)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	content.add_child(foot)
	var again: Button = make_button(str(_words["again"]), "arrow")
	again.pressed.connect(_ask)
	foot.add_child(again)
	var out: Button = make_button(str(_words["quit"]), "cross")
	out.pressed.connect(_cancel)
	foot.add_child(out)
	_first_focus = again


## It is still held.
func still_held() -> void:
	var clock: Dictionary = Time.get_time_dict_from_system()
	_tried.text = str(_words["tried"]).format({"time": "%02d:%02d:%02d" % [int(clock["hour"]), int(clock["minute"]), int(clock["second"])]})
	_left = EVERY


func _process(delta: float) -> void:
	if not is_open:
		return
	_left -= delta
	if _left <= 0.0:
		_ask()


func _ask() -> void:
	_left = EVERY
	again_wanted.emit()


## Nothing has begun, so Esc leaves, as the button does.
func _cancel() -> void:
	quit_wanted.emit()
