class_name NoteSheet
extends "res://ui/sheets/sheet.gd"
## A reality note: how the game does a job, how a Cisco router does it, how Linux does
## it, and what the game left out. Notes live in res://data/notes/<id>.json.
## A tab is only there when the note has something for it.

const NOTES_DIR := "res://data/notes/"
const TAB_TITLES: PackedStringArray = ["In the game", "On Cisco equipment", "On Linux", "Left out", "Read more"]
const LINK_WIDTH := 680.0
const TAB_KEYS: PackedStringArray = ["in_game", "cisco", "linux", "left_out", "read_more"]

var has_rings: bool = false  ## messages can go round here, whatever the story has come to

var _note: Dictionary = {}
var _tabs: TabBar
var _shown_keys: PackedStringArray = PackedStringArray()
var _page: VBoxContainer
var _copied_labels: Array[Label] = []


func _init() -> void:
	super()
	sheet_size = Vector2(980, 640)
	tilt_degrees = 0.4
	set_title("Reality note")

	_tabs = TabBar.new()
	_tabs.tab_changed.connect(_show_tab)
	content.add_child(_tabs)
	_first_focus = _tabs

	var card := PanelContainer.new()
	card.theme_type_variation = "Field"
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 300.0
	content.add_child(card)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 10)
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_page)


## Load a note by id and open it. Returns false if the file is missing or broken; the
## sheet still opens and says so.
func open_note(note_id: String) -> bool:
	var path: String = NOTES_DIR + note_id + ".json"
	if not FileAccess.file_exists(path):
		push_error("NoteSheet: there is no note at %s." % path)
		_show_missing(note_id, "The page for this note is gone.")
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("NoteSheet: %s is not a valid note." % path)
		_show_missing(note_id, "The page for this note cannot be read.")
		return false
	open_note_data(parsed as Dictionary)
	return true


## A note as it reads where messages can go round, or where they can't.
static func as_it_is(note: Dictionary, rings: bool) -> Dictionary:
	return note.merged({"left_out": note["left_out_loops"]}, true) if rings and note.has("left_out_loops") else note


## Open a note that is already loaded.
func open_note_data(note: Dictionary) -> void:
	_note = as_it_is(note, has_rings or Rings.is_open())
	set_title(str(note.get("title", "Reality note")))
	_shown_keys.clear()
	_tabs.clear_tabs()
	for i: int in TAB_KEYS.size():
		if _has_content(note.get(TAB_KEYS[i], "")):
			_shown_keys.append(TAB_KEYS[i])
			_tabs.add_tab(TAB_TITLES[i])
	_tabs.visible = _tabs.tab_count > 0
	if _tabs.tab_count > 0:
		_tabs.current_tab = 0
	_show_tab(0)
	refit()
	open_sheet()


func _show_missing(note_id: String, sentence: String) -> void:
	_note = {}
	set_title("Reality note")
	_shown_keys.clear()
	_tabs.visible = false
	_clear(_page)
	_page.add_child(make_text(sentence))
	refit()
	open_sheet()


func _show_tab(index: int) -> void:
	_clear(_page)
	if _shown_keys.is_empty():
		return
	var key: String = _shown_keys[clampi(index, 0, _shown_keys.size() - 1)]
	if key == "read_more":
		_fill_links(_note.get("read_more", []) as Array)
		return
	var part: Variant = _note.get(key, "")
	var text: String = ""
	var commands: Array = []
	if part is Dictionary:
		text = str((part as Dictionary).get("text", ""))
		commands = (part as Dictionary).get("commands", []) as Array
	else:
		text = str(part)
	# A blank line in the text starts a new paragraph.
	for paragraph: String in text.split("\n\n", false):
		_page.add_child(make_text(paragraph))
	for command: Variant in commands:
		var entry: Dictionary = command as Dictionary
		var strip := PanelContainer.new()
		strip.theme_type_variation = "Strip"
		_page.add_child(strip)
		strip.add_child(make_text(str(entry.get("cmd", "")), "Mono"))
		var does: String = str(entry.get("does", ""))
		if does != "":
			_page.add_child(make_text(does, "Small"))


func _has_content(part: Variant) -> bool:
	if part is Dictionary:
		return str((part as Dictionary).get("text", "")) != "" or not ((part as Dictionary).get("commands", []) as Array).is_empty()
	if part is Array:
		return not (part as Array).is_empty()
	return str(part) != ""


func _fill_links(sources: Array) -> void:
	var _sources: VBoxContainer = _page
	_copied_labels.clear()
	for source: Variant in sources:
		var entry: Dictionary = source as Dictionary
		var url: String = str(entry.get("url", ""))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_sources.add_child(row)
		var button: Button = make_button(str(entry.get("title", url)), "arrow")
		button.tooltip_text = "Copy the address: " + url
		# A long title goes on to a second line, never into dots.
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.x = LINK_WIDTH
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(button)
		var copied := Label.new()
		copied.theme_type_variation = "Small"
		copied.text = "Copies the address"
		row.add_child(copied)
		_copied_labels.append(copied)
		button.pressed.connect(_copy.bind(url, copied))


func _copy(url: String, said: Label) -> void:
	DisplayServer.clipboard_set(url)
	for label: Label in _copied_labels:
		label.text = "Copies the address"
	said.text = "Address copied"


func _clear(box: Node) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()
