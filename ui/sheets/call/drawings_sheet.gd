class_name DrawingsSheet
extends "res://ui/sheets/sheet.gd"
## The drawings from Zeb's calls, one customer on each, as they looked when he hung up. They can be looked at and turned over.

const Pen := preload("res://ui/pen.gd")

const SMALLER := 0.84             ## so that there is room for four lines under it on a screen of any shape
const LINE_SIZE := 26
const SITES_PATH := "res://data/zeb_sites.json"
const SEWING := "sewing"          ## Tingvalls Symaskiner, where he once was without telling

var _paper_drawing: CallPaper
var _old_slip: CallLayout.OldSlip   ## what somebody left with a drawing
var _next: Button
var _line: Label
var _ids: Array = []
var _at: int = 0
var _zeb: Dictionary = {}
var _own: Dictionary = {}           ## the one he drew by himself, or {}
var _words: Dictionary = {}


func _init() -> void:
	super()
	_words = CallSheet.words()["play"]
	sheet_size = Vector2(1500, 1000)
	_paper_drawing = CallPaper.new()
	_paper_drawing.layout.words = CallSheet.words()
	_paper_drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper_drawing.focus_mode = Control.FOCUS_NONE
	var holder := Control.new()
	holder.custom_minimum_size = CallPaper.SIZE * SMALLER
	_paper_drawing.scale = Vector2.ONE * SMALLER
	holder.add_child(_paper_drawing)
	_old_slip = CallLayout.OldSlip.new()
	_paper_drawing.add_child(_old_slip)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(holder)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	content.add_child(foot)
	_next = make_button(str(_words["folder_next"]), "arrow")
	_next.pressed.connect(func() -> void:
		_at = (_at + 1) % _ids.size()
		_show())
	_next.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	foot.add_child(_next)
	_line = make_text("", "Hand")
	_line.add_theme_font_size_override("font_size", LINE_SIZE)
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	foot.add_child(_line)


## `zeb` is firm.zeb. The newest lies on top, or the one that is asked for.
func show_drawings(zeb: Dictionary, top: String = "") -> void:
	_zeb = zeb
	_own = WallSheets.own_drawing(zeb)
	_ids = Array((zeb["drawings"] as Dictionary).keys())
	if not _own.is_empty():
		_ids.append(str(_own["id"]))
	if _ids.has(top):
		_ids.erase(top)
		_ids.append(top)
	_ids.reverse()
	_at = 0
	set_title(str(_words["folder_tag"]))
	_show()
	open_sheet()


func _show() -> void:
	var id: String = _ids[_at]
	var drawing: Dictionary = WallSheets.call_drawing(_zeb, id)
	var is_own: bool = str(_own.get("id", "")) == id
	_paper_drawing.layout.setup(WallSheets.call_things(id))
	_paper_drawing.layout.on_paper = bool(drawing.get("paper", false))
	_paper_drawing.layout.signed = str(_own["date"]) if is_own else ""
	for one: Dictionary in _zeb["calls"]:
		if str(one["id"]) == id:
			_paper_drawing.layout.signed = str(GameDate.of(int(one["day"]))["text"])
	_paper_drawing.show_drawing(drawing, true)
	_old_slip.show_job(_zeb.get("september_job", {}) as Dictionary if id == SEWING else {}, _paper_drawing.layout)
	_next.visible = _ids.size() > 1
	_line.text = ""
	for one: Dictionary in _zeb["calls"]:
		if str(one["id"]) == id:
			_line.text = str(_words["folder_line" if str(one["hours"]) == str(one["billed"]) else "folder_price"]).format({"billed": one["billed"], "who": one["who"], "date": GameDate.of(int(one["day"]))["text"], "hours": one["hours"]})
	if is_own:
		_line.text = str(_words["folder_own"]).format({"who": _own["customer"], "date": _own["date"], "text": _own["text"]})
	elif _line.text == "":
		_line.text = str(_words["folder_waits"])
	var outside: String = _outside(id)
	if outside != "":
		_line.text += "\n" + outside
	refit()


## Where the customer is found from outside, when that is in the folder: their address on the internet, and the number on the fibre box. A customer who has
## been helped twice has the same on both drawings, and it is the latest.
func _outside(id: String) -> String:
	if str(_own.get("id", "")) == id:
		# He wrote it down there too, when he has been told to.
		return _outside_line(_own.get("outside", {}) as Dictionary) if (_zeb.get("notes", []) as Array).has(ZebAway.OUTSIDE) else ""
	if not (ZebSame.is_open() or ZebAway.is_open()):
		return ""
	var boy: Dictionary = (_zeb.get("away", {}) as Dictionary).get("boy", {}) as Dictionary
	if id == str(ZebAway.value("customer")) and str(boy.get("state", "")) == ZebAway.OPEN:
		return str(boy["folder_text"])
	var chain: Array[String] = _same_customer(id)
	var known: Dictionary = {}
	for one: String in chain:
		known.merge((boy.get("folder", {}) as Dictionary).get(one, {}) as Dictionary)
	if (_zeb.get("notes", []) as Array).has(ZebAway.OUTSIDE):
		var line: Dictionary = (OutWork.read_file(SITES_PATH)[chain[-1]] as Dictionary).get("line", {}).get("start", {})
		known["address"] = str(line.get("ip", known.get("address", "")))
	return _outside_line(known)


## What is known of {"address", "box"}, in words.
func _outside_line(known: Dictionary) -> String:
	var out := PackedStringArray()
	if str(known.get("address", "")) != "":
		out.append(str(_words["folder_address"]).format(known))
	if str(known.get("box", "")) != "":
		out.append(str(_words["folder_box"]).format(known))
	return " ".join(out)


## The calls that were about the same place, the first one first: a later one goes on where the one before it ended.
func _same_customer(id: String) -> Array[String]:
	var sites: Dictionary = OutWork.read_file(SITES_PATH)
	var out: Array[String] = [id]
	var before: String = _follows(sites, id)
	while before != "":
		out.push_front(before)
		before = _follows(sites, before)
	for one: Dictionary in _zeb["calls"]:
		if _follows(sites, str(one["id"])) == out[-1]:
			out.append(str(one["id"]))
	return out


static func _follows(sites: Dictionary, id: String) -> String:
	return str(((sites.get(id, {}) as Dictionary).get("follows", {}) as Dictionary).get("site", ""))
