class_name LooseSheet
extends "res://ui/sheets/sheet.gd"
## Something that somebody made and that lies there by itself: an envelope, a notebook, a drawing.
## It behaves like every other sheet, but it has no sheet of paper behind it, no heading and no
## frame. The thing itself is what is seen, and the way out hangs at its upper right corner.

const Pen := preload("res://ui/pen.gd")
const PAGES_PATH := "res://data/place_pages.json"

static var _page_words: Dictionary = {}


func _init() -> void:
	super()
	_paper.self_modulate.a = 0.0
	_title.visible = false
	_header.alignment = BoxContainer.ALIGNMENT_END
	(_header.get_parent().get_child(1) as Control).visible = false
	for side: String in ["left", "right"]:
		_margin.add_theme_constant_override("margin_" + side, 8)
	_margin.add_theme_constant_override("margin_top", 0)
	_margin.add_theme_constant_override("margin_bottom", 0)


## The words of these pages that belong to nobody in the game: data/place_pages.json, one part each.
static func page_words(part: String) -> Dictionary:
	if _page_words.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PAGES_PATH))
		_page_words = parsed as Dictionary if parsed is Dictionary else {}
	return _page_words.get(part, {}) as Dictionary


## Wrapped lines find their height a frame or two after they get their width.
func refit() -> void:
	super()
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
		if not is_open:
			return
	_layout()


## A button that is only what is drawn under it: no frame, no field, also not when the keyboard is on it.
static func bare(button: Button) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())


## A piece of paper of a known size that somebody else draws on.
class Board:
	extends Control

	func _init(board_size: Vector2) -> void:
		custom_minimum_size = board_size
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
