class_name CallSheet
extends "res://ui/sheets/sheet.gd"
## The desk while Zeb is on the phone: the drawing, what he says under it, and the pad beside it. The player asks by pointing at
## something on the drawing, and suggests by drawing on it with the coloured pencil. The sheet shows what the state says and sends on what
## was chosen. It works out nothing about the network.
##
## show_call() puts everything there. After a command, answer() lets him go and look first, and then say it while it is drawn.

signal asked(about: String, what: String, to: String)
signal suggested(kind: String, from: String, to: String, sure: bool)
signal ended(how: String)
signal gave_paper(slips: Array)  ## the ids of the lines on the paper that he takes with him, in their order
signal picked_notes(picks: Array)  ## the ids of what he is to write down after every job
signal spoke
signal sounded(sound: String, volume_db: float)
signal help_wanted              ## the player asks Jocke
signal note_requested           ## the reality note about what is done in this call
signal over                      ## his last words have been read, and there is no call any more

const Pen := preload("res://ui/pen.gd")
const CallNote := preload("res://ui/sheets/call/call_note.gd")
const WORDS_PATH := "res://data/zeb_sheet.json"
const EDGE := 8.0                ## how near the edge of the screen the papers lie
const GAP := 10.0
const WIDE_SCREEN := 2.05        ## wider than this, what he says lies beside the drawing, which then has the whole height
const COLUMN := 358.0            ## beside the drawing there is at least this much
const WIDE_COLUMN := 600.0
const STRIP_HIGH := 186.0
const FILE_TIME := 0.42          ## the finished drawing goes into the folder
const SLIPS := Rect2(1084, 84, 432, 764)   ## the paper with what he is to do, on the free part of the drawing
const NOTES := 2                 ## so many things he writes down after every job
const FOLDER_NOTE := 34.0        ## the yellow note is this much higher when there is a drawing in the folder
const BESIDE := 0.6              ## smaller than this two drawings do not lie beside each other, but one on the other
const PILED := 0.96              ## and then each has this share of the room, so that the one under it sticks out
const SLIDE := 0.24
const AGED := Color("ede7d5")
const FRESH := Color("f3efe3")    ## the paper in CallPaper
const LOOKS := 1.35              ## seconds he takes when he says what he is doing
const LOOKS_QUIET := 0.45        ## and when he does not
const ON_PAGE: PackedStringArray = ["new_numbers", "open_for"]   ## what is changed on a router's own page

static var _words: Dictionary = {}

## How fast everything goes. Tests make it quicker.
var pace: float = 1.0:
	set(value):
		pace = value
		paper.pace = value
		strip.pace = value

var paper: CallPaper
var strip: CallStrip
var pad: CallPad
var scrap: CallScrap
var note: CallNote
var slips: SlipPad               ## only where he goes to do something without a phone
var folder: Control              ## the drawing from the folder, with its stamp and its slip. It is only looked at
var folder_paper: CallPaper
var folder_tab: EdgeTab          ## sticks out from the one that lies under the other
var today_tab: EdgeTab
var go_rows: Array[CallRow] = []   ## on a paper where he has not been: send him there

var _call: Dictionary = {}
var _texts: Dictionary = {}      ## how the player puts things: "you" in data/zeb.json
var _place: Dictionary = {}      ## what data/zeb_calls.json says of the place
var _desk: Control
var _table: Control              ## the drawing and what is laid on it, larger on a larger screen
var _pencil: PencilPointer
var _picked: String = ""
var _pointing: Dictionary = {}   ## {"kind", "from", "to": [spots]}: one more has to be pointed out
var _wish: Dictionary = {}       ## the suggestion that has not been said yet: {"kind", "from", "to"}
var _left_it: String = ""        ## a question of his that was answered with no
var _coming: Dictionary = {}     ## what he says when he has looked
var _looks: float = -1.0
var _is_over: bool = false
var _away: Tween                 ## the finished drawing on its way to the folder
var _said_doing: Dictionary = {}
var _asked_about: String = ""    ## what was asked or suggested last is about this. It decides who has to go and look
var _slips: Array = []           ## the lines as they stand on the paper now. The rules get them when he takes it
var _slips_of: String = ""       ## and the call they belong to
var _picks: Array = []           ## what is ticked of the things he can write down
var _old_slip: CallLayout.OldSlip
var _stamp: FolderStamp
var _under: Control              ## over today's drawing while it lies under the other one: a click there takes it up
var _folder_out: bool = false
var _folder_first: bool = false  ## the one from the folder lies on top
var _slide: Tween
var _tells: bool = false         ## he says how it went, and the paper he had with him is only read
var _gave: bool = false          ## he has just been given it
var _keys: bool = false          ## the keyboard was used last
var _laid_for: String = ""       ## the suggestion that the slip was laid for last
var mouse_at := Vector2.INF      ## on the screen. Before it has moved nobody holds the pencil there


func _init() -> void:
	super()
	if _words.is_empty():
		_words = JSON.parse_string(FileAccess.get_file_as_string(WORDS_PATH)) as Dictionary
	_paper.self_modulate.a = 0.0
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.visible = false
	(_header.get_parent().get_child(1) as Control).visible = false
	for side: String in ["left", "right", "top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, 0)
	_desk = Control.new()
	_desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_desk)
	pad = CallPad.new()
	pad.words = _words["pad"]
	_desk.add_child(pad)
	note = CallNote.new()
	note.setup(_words["how"])
	_desk.add_child(note)
	strip = CallStrip.new()
	_desk.add_child(strip)
	strip.add_buttons(make_button(str(_words["strip"]["go_on"]), "arrow"), make_button(str(_words["strip"]["put_down"]), "phone"))
	_make_folder()
	_table = Control.new()
	_table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk.add_child(_table)
	paper = CallPaper.new()
	paper.layout.words = _words
	_table.add_child(paper)
	slips = SlipPad.new()
	slips.words = _words["slips"]
	slips.position = SLIPS.position
	slips.fit(SLIPS.size)
	slips.visible = false
	_table.add_child(slips)
	slips.confirmed.connect(_on_picked)
	scrap = CallScrap.new()
	_table.add_child(scrap)
	_pencil = PencilPointer.new()
	_pencil.sheet = self
	_table.add_child(_pencil)
	_under = Control.new()
	_under.size = CallPaper.SIZE
	_under.visible = false
	_under.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_under.gui_input.connect(_on_sheet_clicked.bind(false))
	_table.add_child(_under)
	folder_tab = EdgeTab.new(str(_words["folder"]["tab_folder"]), AGED)
	folder_tab.pressed.connect(_take_up.bind(true))
	_desk.add_child(folder_tab)
	today_tab = EdgeTab.new(str(_words["folder"]["tab_today"]), FRESH)
	today_tab.pressed.connect(_take_up.bind(false))
	_desk.add_child(today_tab)
	_first_focus = paper

	paper.clicked.connect(_on_clicked)
	paper.pulled.connect(_on_pulled)
	paper.carried.connect(_on_carried)
	paper.sounded.connect(func(sound: String, db: float) -> void: sounded.emit(sound, db))
	strip.spoke.connect(func() -> void: spoke.emit())
	strip.put_down_wanted.connect(close_sheet)
	strip.all_said.connect(_on_all_said)
	scrap.said.connect(_on_said)
	pad.asked.connect(func(what: String) -> void: _ask("customer", what, ""))
	pad.bag_taken.connect(_on_bag_taken)
	pad.bag_dropped.connect(_on_bag_dropped)
	pad.ended.connect(_on_ended)
	slips.changed.connect(_on_slips)
	note.asked.connect(_ask_jocke)
	note.note_wanted.connect(_ask_for_note)
	note.folder_wanted.connect(_on_folder_wanted)


static func words() -> Dictionary:
	if _words.is_empty():
		_words = JSON.parse_string(FileAccess.get_file_as_string(WORDS_PATH)) as Dictionary
	return _words


## The papers cover the desk from edge to edge. The drawing is as large as it can be, and the rest lies round it.
func _layout() -> void:
	if _paper == null or _desk == null or size.x <= 0.0 or (_tween != null and _tween.is_valid() and _tween.is_running()):
		return
	_paper.position = Vector2.ZERO
	_paper.size = size
	_paper.pivot_offset = size * 0.5
	_margin.position = Vector2.ZERO
	_margin.size = size
	var places: Dictionary = places_for(size, has_folder())
	_lay_papers(false)
	for one: Array in [[strip, "strip"], [pad, "pad"], [note, "note"]]:
		var rect: Rect2 = places[one[1]]
		(one[0] as Control).position = rect.position
		one[0].call("fit", rect.size)


## Where everything lies on a screen of this size, in its own measures. With `folder` there is a drawing of this customer in the folder: the
## note is higher, and on a wide screen the column keeps to the right, so that two drawings have room beside each other.
static func places_for(room: Vector2, folder_too: bool = false) -> Dictionary:
	var more: float = FOLDER_NOTE if folder_too else 0.0
	var wide: bool = room.x / room.y > WIDE_SCREEN
	var high: float = room.y - EDGE * 2.0 - (0.0 if wide else STRIP_HIGH + GAP)
	var large: float = minf(high / CallPaper.SIZE.y, (room.x - EDGE * 2.0 - GAP - (WIDE_COLUMN if wide else COLUMN)) / CallPaper.SIZE.x)
	var drawing := Rect2(Vector2(EDGE, EDGE), CallPaper.SIZE * large)
	var column: float = drawing.end.x + GAP
	var broad: float = minf(room.x - column - EDGE, 760.0)
	if wide and folder_too:
		broad = WIDE_COLUMN
		column = room.x - EDGE - broad
	if wide:
		var foot: float = room.y - EDGE
		var said := Rect2(column, foot - 300.0, broad, 300.0)
		var how := Rect2(column, said.position.y - GAP - 114.0 - more, broad, 114.0 + more)
		return {"scale": large, "paper": drawing, "strip": said, "note": how, "pad": Rect2(column, EDGE, broad, how.position.y - GAP - EDGE)}
	var low: float = drawing.end.y + GAP
	var card := Rect2(column, room.y - EDGE - 150.0 - more, broad, 150.0 + more)
	return {"scale": large, "paper": drawing, "strip": Rect2(EDGE, low, drawing.size.x, room.y - EDGE - low), "note": card, "pad": Rect2(column, EDGE, broad, card.position.y - GAP - EDGE)}


## The two drawings when both are on the desk: {"beside", "scale", "paper", "folder"}. Beside each other where each can still be read. Otherwise one
## on the other, a little aside, and what sticks out is what is taken hold of.
static func papers_for(room: Vector2) -> Dictionary:
	var places: Dictionary = places_for(room, true)
	var all: Rect2 = places["paper"]
	if room.x / room.y > WIDE_SCREEN:
		var end: float = (places["pad"] as Rect2).position.x - GAP
		var its: float = minf((end - EDGE - GAP) * 0.5 / CallPaper.SIZE.x, all.size.y / CallPaper.SIZE.y)
		if its >= BESIDE:
			var each: Vector2 = CallPaper.SIZE * its
			# Nobody lays two papers on one line.
			var top: float = EDGE + (all.size.y - each.y) * 0.42
			return {"beside": true, "scale": its, "folder": Rect2(Vector2(EDGE, top + 12.0), each), "paper": Rect2(Vector2(end - each.x, top), each)}
	return {"beside": false, "scale": float(places["scale"]) * PILED, "folder": Rect2(all.position, all.size * PILED), "paper": Rect2(all.position + all.size * (1.0 - PILED), all.size * PILED)}


# ---------------------------------------------------------------------------
# The drawing from the folder

func _make_folder() -> void:
	folder = Control.new()
	folder.size = CallPaper.SIZE
	folder.visible = false
	folder.gui_input.connect(_on_sheet_clicked.bind(true))
	_desk.add_child(folder)
	folder_paper = CallPaper.new()
	folder_paper.layout.words = _words
	folder_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	folder_paper.focus_mode = Control.FOCUS_NONE
	folder_paper._ground.modulate = Color(AGED.r / FRESH.r, AGED.g / FRESH.g, AGED.b / FRESH.b)
	folder.add_child(folder_paper)
	_old_slip = CallLayout.OldSlip.new()
	folder.add_child(_old_slip)
	_stamp = FolderStamp.new()
	folder.add_child(_stamp)


func has_folder() -> bool:
	return not _is_over and not (_call.get("folder_drawing", {}) as Dictionary).is_empty()


func is_folder_out() -> bool:
	return _folder_out


## Both lie there, and the one from the folder is on top of today's.
func is_folder_first() -> bool:
	return _folder_out and _folder_first and not bool(papers_for(size)["beside"])


## The drawing as it was put into the folder. Nothing on it changes while he talks.
func _set_folder() -> void:
	if not has_folder():
		_folder_out = false
		note.set_folder(false, false)
		return
	var drawing: Dictionary = _call["folder_drawing"]
	var id: String = str(drawing["id"])
	folder_paper.layout.setup(Zeb.info(id)["things"] as Dictionary)
	folder_paper.layout.on_paper = bool(drawing.get("paper", false))
	folder_paper.show_drawing(drawing, true)
	_old_slip.show_job(drawing.get("september_job", {}) as Dictionary, folder_paper.layout)
	_stamp.show_date(str(_words["folder"]["stamp"]).format({"date": drawing["date"]}))
	note.set_folder(true, _folder_out)


func _on_folder_wanted() -> void:
	if not is_double_click():
		show_folder(not _folder_out)


## Take it out of the folder and lay it on the desk, or put it back. What is begun on today's drawing stays as it is.
func show_folder(on: bool) -> void:
	if on == _folder_out or on and not has_folder():
		return
	_folder_out = on
	_folder_first = on
	sounded.emit("paper", -8.0)
	note.set_folder(has_folder(), on)
	if on and not folder.visible:
		# It comes in from where the folder lies, over the left edge of the desk.
		var from: Dictionary = papers_for(size)
		folder.scale = Vector2.ONE * float(from["scale"])
		folder.position = Vector2(-(from["folder"] as Rect2).size.x - 40.0, (from["folder"] as Rect2).position.y + 30.0)
	_lay_papers(true)
	_give_focus()


## One of the two is laid on top. `old`: the one from the folder.
func _take_up(old: bool) -> void:
	if not _folder_out or _folder_first == old:
		return
	_folder_first = old
	if not bool(papers_for(size)["beside"]):
		sounded.emit("paper", -12.0)
		_lay_papers(true)
	_give_focus()


## The keyboard goes to what can be used: today's drawing, or the tab that takes it up again.
func _give_focus() -> void:
	if not is_inside_tree() or not is_open or covered:
		return
	if is_folder_first():
		today_tab.grab_focus()
	else:
		paper.grab_focus()


func _on_sheet_clicked(event: InputEvent, old: bool) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_take_up(old)


## Tab: out with it, and then from one to the other. Where they lie beside each other it is put back instead.
func _on_tab() -> void:
	if not _folder_out:
		show_folder(true)
	elif bool(papers_for(size)["beside"]):
		show_folder(false)
	else:
		_take_up(not _folder_first)


## Where the two drawings lie now. With `slides` they are moved there by hand.
func _lay_papers(slides: bool) -> void:
	if _slide != null:
		_slide.kill()
		_slide = null
	var both: Dictionary = papers_for(size)
	var alone: Dictionary = places_for(size, has_folder())
	var today: Rect2 = both["paper"] if _folder_out else alone["paper"]
	var today_scale: float = both["scale"] if _folder_out else alone["scale"]
	var old: Rect2 = both["folder"]
	var piled: bool = _folder_out and not bool(both["beside"])
	var is_old_first: bool = piled and _folder_first
	if is_old_first != (folder.get_index() > _table.get_index()):
		_desk.move_child(folder, _table.get_index())   # they change places
	_under.visible = is_old_first
	folder.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if piled and not is_old_first else Control.CURSOR_ARROW
	folder_tab.visible = piled and not is_old_first
	today_tab.visible = is_old_first
	folder_tab.lay(Rect2(old.position + Vector2(34, 1), Vector2(0, today.position.y - old.position.y - 1.0)), false)
	today_tab.lay(Rect2(Vector2(today.end.x - 60.0, old.end.y), Vector2(0, today.end.y - old.end.y - 1.0)), true)
	var gone := Vector2(-old.size.x - 40.0, old.position.y + 30.0)
	if not slides or not is_inside_tree():
		_table.position = today.position
		_table.scale = Vector2.ONE * today_scale
		folder.visible = _folder_out
		folder.scale = Vector2.ONE * float(both["scale"])
		folder.position = old.position if _folder_out else gone
		return
	folder.visible = true
	if piled and folder.position.x >= 0.0:
		# The one that is taken up is lifted a little, and laid down again.
		var up: Control = folder if is_old_first else _table
		up.position += Vector2(-10.0 if is_old_first else 10.0, -9.0)
	_slide = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_property(_table, "position", today.position, SLIDE)
	_slide.tween_property(_table, "scale", Vector2.ONE * today_scale, SLIDE)
	_slide.tween_property(folder, "scale", Vector2.ONE * float(both["scale"]), SLIDE)
	_slide.tween_property(folder, "position", old.position if _folder_out else gone, SLIDE)
	if not _folder_out:
		_slide.chain().tween_callback(func() -> void: folder.visible = false)


# ---------------------------------------------------------------------------
# Jocke

func _ask_jocke() -> void:
	if is_waiting() or _is_over or is_double_click():
		return
	paper.hurry()
	paper.grab_focus()
	help_wanted.emit()


## The note lies on top of this for as long as it is read, and he waits.
func _ask_for_note() -> void:
	if is_waiting() or _is_over or is_double_click():
		return
	paper.hurry()
	note_requested.emit()


## What Jocke says when he is asked. It stands where Zeb's words stand, with his own name over it.
func jocke_says(line: String) -> void:
	strip.say_as(str(_words["how"]["who"]), "", line)


# ---------------------------------------------------------------------------
# What is shown

## The phone has been picked up. `call` is firm.zeb.call. `lines` is what he says now, and `fresh` that he has just rung: then the
## drawing is made while he tells it. Otherwise it lies there as it was left. With `ticks_off` he has built what was drawn, and ticks it off.
func show_call(call: Dictionary, texts: Dictionary, place: Dictionary, lines: Array, fresh: bool, ticks_off: bool = false) -> void:
	_call = call
	_texts = texts
	_place = place
	_is_over = false
	note.reality.visible = true
	_said_doing = {}
	_asked_about = ""
	_left_it = ""
	_looks = -1.0
	_coming = {}
	paper.layout.setup(place["things"] as Dictionary)
	_drop_everything()
	paper.doodle(_doodle_share(), true)
	if fresh or _slips_of != str(call["id"]):
		_slips = []
		_picks = []
		_folder_out = false
	_slips_of = str(call["id"])
	_gave = false
	note.is_over = false
	note.is_going_down = false
	_tells = not lines.is_empty() and place.has("take") and _last_said_by_you(call) == str(place["take"])
	_set_paper(call)
	if fresh:
		paper.show_drawing({"id": call["id"], "title": call["title"], "rooms": [], "things": [], "lines": [], "tried": []}, true)
	elif ticks_off:
		# It lies there as it was when he took it with him, and then gets his ticks.
		paper.layout.ticks = false
		paper.show_drawing(call["drawing"], true)
		paper.layout.ticks = true
	paper.show_drawing(call["drawing"], not fresh and not ticks_off)
	pad.show_call(_for_pad(call))
	_set_folder()
	_layout()
	strip.say("", lines)
	open_sheet()


## Whether anything can be pulled about and rubbed out at once, because all of it is only drawn.
func _set_paper(call: Dictionary) -> void:
	var at: String = str(call.get("at", ""))
	var place: String = str(call["place"])
	var eyes: Dictionary = eyes_of(call)
	if eyes.values().has(ZebSame.ZEB):
		# He stays in one of the two houses, and somebody else is in the other.
		at = str(eyes.find_key(ZebSame.ZEB))
	paper.layout.eyes = eyes
	paper.layout.zeb_at = at
	paper.layout.notes = _notes_of(call)
	for room: Dictionary in call["drawing"]["rooms"]:
		if str(room["id"]) == at:
			place = str(room["name"])
	note.on_road = _is_two(call) and at == ""
	strip.set_who(str(_words["strip"]["name"]), str(_words["strip"]["road"]) if note.on_road else str(_words["strip"]["at"]).format({"place": place}))
	_show_go_rows(call)
	note.is_done = bool(call["works"])
	note.has_pages = (call["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return str(one["kind"]) in ON_PAGE)
	paper.layout.signed = str(call["date"]) if bool(call["works"]) else ""
	note.is_mended = _is_two(call) and at != "" and (call["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return str(one["kind"]) == "go") \
			and not (call["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return str(one["kind"]) in ["cable", "address", "box"])
	paper.layout.on_paper = bool(call.get("paper", false))
	paper.cables_too = paper.layout.on_paper
	paper.can_carry = (call["can_suggest"] as Array).filter(func(one: Dictionary) -> bool: return str(one["kind"]) == "stand").map(func(one: Dictionary) -> String: return str(one["from"]))
	pad.on_paper = paper.layout.on_paper
	_show_slips(call)
	note.set_bag(not (call["bag"] as Array).is_empty(), paper.layout.on_paper)


## The paper lies there for as long as it can be written. What the player has on it stays while he answers something.
func _show_slips(call: Dictionary) -> void:
	var lines: Array = call.get("slips", [])
	var picks: bool = bool(call.get("notes_pick", false)) and not (call.get("notes_choices", []) as Array).is_empty() and not _is_over
	if picks != (slips.exact_picks > 0):
		slips.exact_picks = NOTES if picks else 0
		slips.words = _words["notes" if picks else "slips"]
		slips.show_slips([], true)
		slips.fit(SLIPS.size)
	note.is_notes = picks
	if picks:
		_slips = []
		slips.visible = true
		note.is_slips = false
		note.is_telling = false
		note.queue_redraw()
		slips.show_slips((call["notes_choices"] as Array).map(func(one: Dictionary) -> Dictionary: return {"id": str(one["id"]), "text": str(one["text"]), "picked": _picks.has(str(one["id"]))}), true)
		return
	_picks = []
	slips.visible = not lines.is_empty()
	note.is_slips = slips.visible
	note.is_telling = _tells
	note.queue_redraw()
	if not slips.visible:
		_slips = []
		return
	if _slips.is_empty():
		_slips = lines.duplicate(true)
	slips.show_slips(_slips, not _tells)


## The paper with what he is to do lies there. The list of what he writes down is another thing.
func _has_slips() -> bool:
	return slips.visible and slips.exact_picks == 0


## Two are ticked, and he is told.
func _on_picked(picks: Array) -> void:
	if is_waiting() or _is_over or is_double_click():
		return
	strip.go_further()
	paper.hurry()
	paper.grab_focus()
	picked_notes.emit(picks)


## What the player said last. When that was the paper, he has not told yet how it went.
static func _last_said_by_you(call: Dictionary) -> String:
	var said: String = ""
	for one: Dictionary in call.get("said", []):
		if str(one["who"]) == "you":
			said = str(one["text"])
	return said


## He has told it all, so now a new paper can be written.
func _stop_telling() -> void:
	if not _tells:
		return
	_tells = false
	if _is_over or not _has_slips():
		return
	_show_slips(_call)
	pad.show_call(_for_pad(_call))


func _on_slips(lines: Array) -> void:
	if slips.exact_picks > 0:
		var ticked: Array = slips.ids()
		sounded.emit("pencil_write" if ticked.size() > _picks.size() else "pencil_rub", -9.0)
		_picks = ticked
		return
	var more: bool = _written_on(lines) > _written_on(_slips)
	_slips = lines
	sounded.emit("pencil_write" if more else "pencil_rub", -9.0)
	pad.show_call(_for_pad(_call))


static func _written_on(lines: Array) -> int:
	return lines.filter(func(one: Dictionary) -> bool: return bool(one["picked"])).size()


## The call as the pad shows it: he can be given the paper as soon as something is on it, before the rules know what.
func _for_pad(call: Dictionary) -> Dictionary:
	if not _has_slips() or _is_over:
		return call
	var out: Dictionary = call.duplicate()
	var ways: Array = (call["can_end"] as Array).filter(func(one: Dictionary) -> bool: return str(one["how"]) != "take")
	if _written_on(_slips) > 0 and not _tells:
		ways.push_front({"how": "take", "text": _place["take"], "warns": ""})
	out["can_end"] = ways
	return out


## Who looks in each of the two houses of one customer: {room: who}, or {} where Zeb is alone.
static func eyes_of(call: Dictionary) -> Dictionary:
	return call.get("eyes", Zeb.info(str(call["id"])).get("eyes", {})) as Dictionary


## Two customers in one call, each with a paper of its own, and Zeb goes from one to the other. Two houses with somebody in each is another thing.
static func _is_two(call: Dictionary) -> bool:
	return eyes_of(call).is_empty() and (call["drawing"]["rooms"] as Array).any(func(room: Dictionary) -> bool: return room.has("sheet"))


## What has been asked about a place where he has not been yet, as one writes it down: {room: [lines]}.
func _notes_of(call: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if not _is_two(call):
		return out
	for room: Dictionary in call["drawing"]["rooms"]:
		out[str(room["id"])] = []
		for one: Dictionary in call["can_ask"]:
			if str(one["about"]) == "customer" and bool(one["asked"]) and str(one["what"]).begins_with(str(room["id"]) + "_"):
				(out[str(room["id"])] as Array).append(str(_place["customer_asks"][str(one["what"])]["answer"]))
	return out


func _show_go_rows(call: Dictionary) -> void:
	for row: CallRow in go_rows:
		_table.remove_child(row)
		row.queue_free()
	go_rows.clear()
	if not _is_two(call):
		return
	var drawing: Dictionary = call["drawing"]
	for one: Dictionary in call["can_suggest"]:
		var id: String = str(one["from"])
		if str(one["kind"]) != "go" or (drawing["things"] as Array).any(func(thing: Dictionary) -> bool: return str(thing["room"]) == id):
			continue
		for room: Dictionary in drawing["rooms"]:
			if str(room["id"]) != id:
				continue
			var row: CallRow = CallRow.make(str(_words["suggest"]["go_first" if str(call["at"]) == "" and (drawing["things"] as Array).is_empty() else "go"]).format({"room": room["name"]}), 400.0, true, false, 32)
			var walls: Rect2 = CallLayout.rect_of(room["box"])
			row.position = Vector2(walls.get_center().x - row.custom_minimum_size.x * 0.5, walls.end.y - 150.0)
			row.size = row.custom_minimum_size
			row.pressed.connect(_go.bind(id))
			_table.add_child(row)
			_table.move_child(row, scrap.get_index())
			go_rows.append(row)


func _go(room: String) -> void:
	if is_double_click() or _hurry_him():
		return
	_drop_everything()
	sounded.emit("pencil_line", -7.0)
	suggested.emit("go", room, "", false)


func is_on_paper() -> bool:
	return paper.layout.on_paper


## The state has changed while the paper lies there, by something else than what was said here.
func update_call(call: Dictionary) -> void:
	_call = call


## Something was said to him, and this is what came of it. `kind` is what he had to do for it: it decides what he says meanwhile.
func answer(call: Dictionary, you: String, lines: Array, kind: String) -> void:
	_tells = false
	_take_up(false)   # what comes of it is drawn on today's
	_drop_everything()
	_coming = {"call": call, "you": you, "lines": lines}
	if is_on_paper() and bool(call.get("paper", false)) and kind in ["cable", "take_out", "take_back", "box", "stand", "turn", "own_net", "one_net"]:
		# Nobody has to go anywhere for a line on a paper.
		_hear()
		return
	if bool(call.get("paper", false)) and bool(call.get("idea", false)) and kind == "reach":
		kind = "paper_reach"
	var doing: String = _doing(kind)
	_looks = LOOKS if doing != "" else LOOKS_QUIET
	strip.show_doing(you, doing)
	paper.doodle(_doodle_share(call))
	var sound: String = {"goes": "far_crawl", "all": "far_crawl", "cable": "far_plug", "take_out": "far_plug", "take_back": "far_plug", "restart": "far_plug", "stop_lending": "far_keys", "lend": "far_keys", "lends": "far_keys", "pool_below": "far_keys", "new_numbers": "far_keys", "open_for": "far_keys", "box": "far_plug",
			"address": "far_keys", "give_address": "far_keys", "reach": "far_keys", "around": "far_crawl", "stand": "far_plug", "go": "far_crawl"}.get(kind, "")
	if sound != "":
		sounded.emit(sound, -9.0)


## The host did not take it.
func refuse(text: String) -> void:
	_gave = false
	_take_up(false)
	_drop_everything()
	strip.show_wrong(text)


## His last words. The drawing is `drawing`, as he leaves it.
func last_words(drawing: Dictionary, you: String, lines: Array, kind: String = "") -> void:
	var last: Dictionary = _call.duplicate()
	last["drawing"] = drawing
	last["can_ask"] = []
	last["can_suggest"] = []
	last["can_end"] = []
	last["asks"] = {}
	last["customer_asks"] = []
	last["notes_pick"] = false
	# Before it is over, so that nothing jumps: it goes back into the folder, and today's comes after it.
	show_folder(false)
	note.set_folder(false, false)
	_is_over = true
	note.is_notes = false
	note.is_over = true
	note.is_going_down = _gave
	note.queue_redraw()
	note.reality.visible = false
	slips.visible = false
	_show_go_rows(last)
	answer(last, you, lines, kind)


## Who has to go and look at this: "" when it is Zeb himself.
func _who_looks(about: String) -> String:
	var thing: String = _thing_of(about)
	if _call.is_empty() or not paper.layout.things.has(thing):
		return ""
	var who: String = str(eyes_of(_call).get(str(paper.layout.things[thing]["room"]), ""))
	return "" if who == ZebSame.ZEB else who


## What he says while he goes and looks. Each of these he says once in a call. What somebody else does for him has words of its own.
func _doing(kind: String) -> String:
	var who: String = _who_looks(_asked_about) if kind != "customer" else ""
	var id: String = str(_call.get("id", ""))
	for part: String in [id, "any"] if who == "" else ["%s_%s" % [id, who]]:
		var its: Array = (((_words["doing"] as Dictionary).get(part, {}) as Dictionary).get(kind, []) as Array)
		var key: String = part + kind
		var used: int = int(_said_doing.get(key, 0))
		if used < its.size():
			_said_doing[key] = used + 1
			return str(its[used])
	return ""


func _doodle_share(call: Dictionary = _call) -> float:
	return float((call.get("said", []) as Array).size()) / 46.0


func is_waiting() -> bool:
	return _looks >= 0.0


## He has looked, and tells.
func _hear() -> void:
	_looks = -1.0
	var now: Dictionary = _coming
	_coming = {}
	paper.stop_doodling()
	_call = now["call"]
	if not _is_over:
		_set_paper(_call)
	pad.show_call(_for_pad(_call))
	paper.show_drawing(_call["drawing"])
	strip.say(str(now["you"]), now["lines"])


func _on_all_said() -> void:
	_stop_telling()
	if _is_over or is_waiting() or not is_open:
		return
	_show_his_question()


## He has asked whether he really should. It stays drawn as a suggestion until there is an answer.
func _show_his_question() -> void:
	var asks: Dictionary = _call.get("asks", {})
	if asks.is_empty() or str(asks["text"]) + str(asks["from"]) + str(asks["to"]) == _left_it:
		return
	_wish = {"kind": asks["kind"], "from": asks["from"], "to": asks["to"]}
	paper.show_wish(_marks_for(_wish))
	_show_wish_scrap(true)


func _drop_everything() -> void:
	_picked = ""
	_pointing = {}
	_wish = {}
	scrap.put_away()
	paper.hold({})
	paper.pick("")
	paper.choose_any()
	paper.show_wish([] as Array[PencilMark])


# ---------------------------------------------------------------------------
# Asking

## A click on the drawing. While he talks or looks, it only makes him come to the point.
func _on_clicked(spot: String) -> void:
	if _hurry_him():
		return
	if not _pointing.is_empty():
		if spot == "":
			_drop_everything()
		else:
			_point(spot)
		return
	if spot == "" and not _wish.is_empty():
		_knock()
		return
	if spot == "" or spot == _picked:
		_drop_everything()
		_show_his_question()
		return
	if not _wish.is_empty():
		_drop_everything()
	_picked = spot
	paper.pick(spot)
	sounded.emit("pencil_write", -13.0)
	_show_questions(spot)


## A click on nothing while a suggestion waits for an answer. What was drawn is not thrown away for that.
func _knock() -> void:
	sounded.emit("pencil_write", -13.0)
	scrap.knock()


## True when he was talking or looking, and now is not.
func _hurry_him() -> bool:
	if is_waiting():
		_looks = 0.0
		return true
	if strip.has_more():
		var next: bool = strip.has_next_page()
		strip.go_further()
		# What he says about a line on the paper is not waited for.
		if next or not is_on_paper():
			return true
	paper.hurry()
	return _is_over


func _can_ask(about: String) -> Array:
	return (_call["can_ask"] as Array).filter(func(one: Dictionary) -> bool: return str(one["about"]) == about)


## A computer has one cable. To the rules both are the computer, but its socket is where one asks about the cable.
func _thing_of(spot: String) -> String:
	return paper.layout.thing_with(spot) if spot.contains("/") else spot


func _is_alone(thing: String) -> bool:
	return paper.layout.things.has(thing) and CallLayout.ONE_CABLE.has(str(paper.layout.things[thing]["look"]))


## The name the rules have for what is pointed at: the computer for its only socket.
func _meant(spot: String) -> String:
	return _thing_of(spot) if spot.contains("/") and _is_alone(_thing_of(spot)) else spot


func _show_questions(spot: String) -> void:
	var choices: Array = []
	var ask: Dictionary = _words["ask"]
	var wish: Dictionary = _words["suggest"]
	var thing: String = _thing_of(spot)
	var is_end: bool = spot.contains("/")
	if spot.begins_with("line:"):
		var from: String = _loose_end(spot)
		if from != "":
			choices.append({"text": wish["rub_out_cable"], "wish": true, "suggests": {"kind": "take_out", "from": from, "to": ""}})
	elif spot.begins_with("room:"):
		for one: Dictionary in _can_ask("place"):
			choices.append(_question(one, str(ask["around"])))
		for one: Dictionary in _suggestions(spot.trim_prefix("room:")):
			if str(one["kind"]) == "go":
				choices.append({"text": str(wish["go"]).format({"room": _called(str(one["from"]))}), "wish": true, "suggests": {"kind": "go", "from": one["from"], "to": ""}})
	elif is_end:
		var end: Dictionary = paper.layout.end_named(spot)
		for one: Dictionary in _can_ask(_meant(spot)):
			if str(one["what"]) == "goes":
				choices.append(_question(one, str(ask["goes" if _is_alone(thing) else (("comes_out" if is_on_paper() else "goes_wall") if str(paper.layout.things[thing]["look"]) == "wall" else "goes_port")])))
			elif str(one["what"]) == "lamps":
				choices.append(_question(one, str(ask["lamps_one"])))
		var is_empty: bool = bool(end["known"]) and str(end["to"]) == ""
		for one: Dictionary in _suggestions(_meant(spot)):
			if str(one["kind"]) == "cable":
				choices.append({"text": wish["cable" if is_empty or not bool(end["known"]) else "cable_moved"], "wish": true, "points": one})
			elif str(one["kind"]) in ["own_net", "one_net"]:
				choices.append({"text": wish[str(one["kind"])], "wish": true, "suggests": {"kind": one["kind"], "from": one["from"], "to": ""}})
			elif str(one["kind"]) == "take_out" and not is_empty:
				choices.append({"text": wish["rub_out_cable" if is_on_paper() else "take_out"], "wish": true, "suggests": {"kind": "take_out", "from": one["from"], "to": ""}})
	else:
		var reaches: Array = []
		for one: Dictionary in _can_ask(thing):
			var what: String = str(one["what"])
			if what == "goes" or (what == "lamps" and _is_alone(thing)):
				continue
			if what == "reach" and str(one["to"]) != "internet":
				reaches.append(str(one["to"]))
			else:
				choices.append(_question(one, str(ask[("would_reach_internet" if is_on_paper() else "reach_internet") if what == "reach" else what])))
		if not reaches.is_empty():
			choices.append({"text": ask["would_reach" if is_on_paper() else "reach"], "points": {"kind": "reach", "from": thing, "to": reaches}})
		choices.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return _rank(one) < _rank(other))
		for one: Dictionary in _suggestions(thing):
			match str(one["kind"]):
				"address":
					var others: Array = (one["to"] as Array).filter(func(to: String) -> bool: return not to in ["itself", "outside"])
					if not others.is_empty():
						choices.append({"text": wish["address_like"], "wish": true, "points": {"kind": "address", "from": thing, "to": others}})
					choices.append({"text": wish["address_self"], "wish": true, "suggests": {"kind": "address", "from": thing, "to": "itself"}})
					if (one["to"] as Array).has("outside") and _knows_lent(thing):
						choices.append({"text": wish["address_outside"], "wish": true, "suggests": {"kind": "address", "from": thing, "to": "outside"}})
				"turn":
					for other: String in one["to"]:
						choices.append({"text": str(wish["turn"]).format({"to": _called(other)}), "wish": true, "suggests": {"kind": "turn", "from": thing, "to": other}})
				"stand":
					for room: String in one["to"]:
						choices.append({"text": str(wish["stand"]).format({"room": _called(room)}), "wish": true, "suggests": {"kind": "stand", "from": thing, "to": room}})
				"new_numbers":
					if not _knows_routers():
						continue
					for net: String in one["to"]:
						choices.append({"text": str(wish["new_numbers"]).format({"net": net}), "wish": true, "suggests": {"kind": "new_numbers", "from": thing, "to": net}})
				"open_for":
					if not _knows_routers() or not _is_in_front(thing, one["to"]):
						continue
					if (one["to"] as Array).size() == 1:
						choices.append({"text": str(wish["open_for"]).format({"to": _called(str(one["to"][0]))}), "wish": true, "suggests": {"kind": "open_for", "from": thing, "to": one["to"][0]}})
					else:
						choices.append({"text": wish["open_for_one"], "wish": true, "points": {"kind": "open_for", "from": thing, "to": one["to"]}})
				"restart", "stop_lending", "lend", "pool_below", "take_back":
					if str(one["kind"]) == "pool_below" and not _knows_lent(thing) or str(one["kind"]) == "stop_lending" and not _knows_a_router():
						continue
					choices.append({"text": wish["restart_host" if str(one["kind"]) == "restart" and _is_alone(thing) else str(one["kind"])], "wish": true, "suggests": {"kind": one["kind"], "from": thing, "to": ""}})
		choices.append_array(_apart_choices(thing))
	var known: String = (_known_of(spot) + " " + _shares_a_hole(spot)).strip_edges()
	if choices.is_empty() and bool((paper.layout.things.get(thing, {}) as Dictionary).get("gone", false)):
		known = str(_words["wrong"]["gone"])
		choices.append({"text": _words["point"]["never_mind"]})
	elif choices.is_empty() and _is_two(_call):
		# At one of the two he needs no help, and at the other he cannot look before he is there.
		var room: String = spot.trim_prefix("room:") if spot.begins_with("room:") else str(paper.layout.things[thing]["room"])
		known = str(_words["wrong"]["by_himself" if room == str(_call["at"]) or known_alone(room) else "not_here"])
		choices.append({"text": _words["point"]["never_mind"]})
	_lay_scrap(_name_of(spot), known, choices, _rect_of(spot), _about([spot]))


## The wireless can be kept apart with a network of its own, and that is a thing one does to a hole in another box. It is said here as well, where one
## looks for it: which box can do it, before that one is drawn, and then the hole that the wireless is plugged into.
func _apart_choices(thing: String) -> Array:
	var out: Array = []
	var air: String = str((_place.get("idea", {}) as Dictionary).get("air", ""))
	if air == "":
		return out
	var wish: Dictionary = _words["suggest"]
	for one: Dictionary in _call["can_suggest"]:
		var to: Array = one["to"]
		if str(one["kind"]) == "box" and (_words["pad"]["makes_networks"] as Dictionary).has(str(one["from"])) and to.size() == 1 and thing in [air, str(to[0])]:
			out.append({"text": str(wish["swap_apart"]).format({"box": _bag_name(str(one["from"])), "to": _called(str(to[0]))}), "wish": true, "suggests": {"kind": "box", "from": one["from"], "to": to[0]}})
	if thing == air:
		var hole: String = _hole_of(air)
		for one: Dictionary in _suggestions(hole) if hole != "" else []:
			if str(one["kind"]) in ["own_net", "one_net"]:
				out.append({"text": _with_brands(str(wish[str(one["kind"]) + "_at"]).format({"hole": _end_called(hole)})), "wish": true, "suggests": {"kind": one["kind"], "from": hole, "to": ""}})
	return out


## With the box that can do it drawn, and the wireless in a switch, there is no hole to give it. Then this says what comes first.
func _shares_a_hole(spot: String) -> String:
	var air: String = str((_place.get("idea", {}) as Dictionary).get("air", ""))
	if air == "" or spot != air:
		return ""
	var hole: String = _hole_of(air)
	if hole == "" or str((paper.layout.things.get(_thing_of(hole), {}) as Dictionary).get("look", "")) != "switch":
		return ""
	for item: String in _words["pad"]["makes_networks"]:
		var router: String = str((_place["brings"] as Dictionary).get(item, ""))
		if paper.layout.things.has(router):
			return _with_brands(str(_words["apart"]["shares" if _has_a_free_hole(router) else "shares_full"]).format({"switch": _called(_thing_of(hole)), "router": _called(router)}))
	return ""


## Whether a hole for the inside of this router is free, or may be: one that nobody has asked about counts as free.
func _has_a_free_hole(router: String) -> bool:
	return (paper.layout.things[router]["ends"] as Array).any(func(end: Dictionary) -> bool: return not str(end["id"]).ends_with("/" + NetworkSim.WAN) and str(end.get("to", "")) == "")


## What the cable in INTERNET on this router goes to, or "".
func _hole_of(router: String) -> String:
	return str(paper.layout.end_named(router + "/" + NetworkSim.WAN).get("to", ""))


## Zeb's names for the boxes have small letters. The player writes them as they are on the box.
func _with_brands(text: String) -> String:
	for one: Dictionary in _call["bag"]:
		text = text.replace(str(one["name"]).to_lower(), str(one["name"]))
	return text


## At the sewing machine shop both of these say what is wrong, so they are not on the slip before he has told what the router lends. At Bergs Mack
## it is enough too that two things on the drawing have the same address, and `about` is one of them.
func _knows_lent(about: String) -> bool:
	var things: Array = _call["drawing"]["things"]
	match str(_call["id"]):
		ZebAlone.ID:
			return things.any(func(thing: Dictionary) -> bool: return str(thing["id"]) == ZebAlone.BOX and _is_lending_known(thing))
		ZebSame.ID:
			return things.any(_is_lending_known) or _has_a_double(about)
	return true


static func _is_lending_known(thing: Dictionary) -> bool:
	return bool((thing.get("lends", {}) as Dictionary).get("known", false))


## Whether something else on the drawing has the address of this one.
func _has_a_double(about: String) -> bool:
	var own: Dictionary = paper.layout.things[about]["address"]
	return bool(own["known"]) and str(own["text"]) != "" and (_call["drawing"]["things"] as Array).any(func(thing: Dictionary) -> bool:
		return str(thing["id"]) != about and bool((thing["address"] as Dictionary)["known"]) and str(thing["address"]["text"]) == str(own["text"]))


## At Bergs Mack nobody has a reason to stop a router from lending before one of them has been looked at.
func _knows_a_router() -> bool:
	return str(_call["id"]) != ZebSame.ID or (_call["drawing"]["things"] as Array).any(func(thing: Dictionary) -> bool:
		return str(thing["look"]) == "router" and (bool((thing["address"] as Dictionary)["known"]) or _is_lending_known(thing)))


## New numbers, and letting somebody in, answer something nobody has asked yet before the address of every router is on the drawing.
func _knows_routers() -> bool:
	return (_call["drawing"]["things"] as Array).all(func(thing: Dictionary) -> bool:
		return str(thing["look"]) != "router" or bool(thing.get("gone", false)) or bool((thing["address"] as Dictionary)["known"]))


## Whether this router stands in the same house as something that can be let in to. The one in the other house has nothing behind it that anybody asks for.
func _is_in_front(router: String, to: Array) -> bool:
	return to.any(func(thing: String) -> bool: return str(paper.layout.things[thing]["room"]) == str(paper.layout.things[router]["room"]))


## Whether he has mended something there without being told.
func known_alone(room: String) -> bool:
	return (_call["drawing"]["lines"] as Array).any(func(line: Dictionary) -> bool: return bool(line.get("alone", false)) and str(paper.layout.things[_thing_of(str(line["a"]))]["room"]) == room)


## The order in which one asks.
static func _rank(choice: Dictionary) -> int:
	var what: String = str((choice.get("asks", {}) as Dictionary).get("what", "reach_other"))
	return ["who", "all", "address", "lends", "reach", "reach_other", "costs", "says", "lamps", "around", "goes"].find(what)


func _question(one: Dictionary, text: String) -> Dictionary:
	return {"text": text, "asks": one, "done": bool(one["asked"])}


func _suggestions(from: String) -> Array:
	return (_call["can_suggest"] as Array).filter(func(one: Dictionary) -> bool: return str(one["from"]) == from and str(one["kind"]) != "box")


## The end of a cable that can be taken out, whichever of the two the rules take it by.
func _loose_end(line: String) -> String:
	for end: String in line.trim_prefix("line:").split("|"):
		if _suggestions(_meant(end)).any(func(one: Dictionary) -> bool: return str(one["kind"]) == "take_out"):
			return _meant(end)
	return ""


func _name_of(spot: String) -> String:
	if spot.begins_with("line:"):
		return str(_words["ask"]["line"]).format({"from": _capital(_where_of(spot.trim_prefix("line:").get_slice("|", 0))), "to": _where_of(spot.get_slice("|", 1))})
	if spot.begins_with("room:"):
		for room: Dictionary in _call["drawing"]["rooms"]:
			if "room:" + str(room["id"]) == spot:
				return CallLayout.short_name(str(room["name"])).left(1).to_upper() + CallLayout.short_name(str(room["name"])).substr(1)
	if spot.contains("/") and not _is_alone(_thing_of(spot)):
		return _capital(str(paper.layout.end_named(spot)["name"]))
	return _capital(CallLayout.short_name(str((paper.layout.things.get(_thing_of(spot), {}) as Dictionary).get("name", ""))))


static func _capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## An end as one says it: the computer itself, or the number of the hole and whose it is.
func _where_of(end: String) -> String:
	var thing: String = _thing_of(end)
	return _called(thing) if _is_alone(thing) else _end_called(end)


## What he has read out of it, which has no room on the drawing.
func _known_of(spot: String) -> String:
	if spot.contains("/") or spot.begins_with("room:") or not paper.layout.things.has(spot):
		return ""
	var says: String = str(paper.layout.things[spot]["says"])
	return "“%s”" % says if says != "" else ""


func _rect_of(spot: String) -> Rect2:
	var one: Dictionary = paper.spot(spot)
	if one.is_empty():
		return Rect2(Vector2(600, 300), Vector2(40, 40))
	return one["rect"]


## `stays` when it comes from a choice on the slip that lies there already.
## `rather` is what it only covers when there is no other room so near.
func _lay_scrap(head: String, small: String, choices: Array, beside: Rect2, about: Array = [], stays: bool = false, rather: Array = []) -> void:
	var never: Array = about.duplicate()
	var room: String = paper.room_at(beside.get_center())
	if not stays:
		never.append(pencil_rect())
	var keep_off: Array = []
	var boxes: Array = []
	var its_sheet: Rect2 = paper.layout.sheet_of(room)
	for id: String in paper.layout.bodies:
		if its_sheet.intersects(paper.layout.bodies[id]):
			boxes.append(paper.layout.bodies[id])
		keep_off.append(paper.layout.bodies[id])
		keep_off.append(paper.layout.labels[id])
	# The box itself says more than its name or a bit of a cable.
	keep_off.append_array(boxes)
	keep_off.append_array(boxes)
	keep_off.append_array(paper.layout.cable_pieces())
	never.append_array(paper.room_names())
	for row: CallRow in go_rows:
		never.append(Rect2(row.position, row.size))
	_take_up(false)
	if slips.visible:
		var its_paper := Rect2(slips.position, slips.size)
		never.append(its_paper)
		about = about + [its_paper]
	keep_off.append_array(paper.layout.words_beside())
	for turn: int in 12:
		keep_off.append_array(rather)
	var home: Rect2 = paper.layout.rooms.get(room, Rect2())
	if stays:
		scrap.show_choices(head, small, choices, beside, about, keep_off, Rect2(Vector2.ZERO, CallLayout.SIZE).grow(-10.0), home, true)
	else:
		scrap.show_choices(head, small, choices, beside, never, keep_off, its_sheet.grow(-10.0), home)
	# On a small paper there is not always room beside everything. Then the slip lies over the edge, on the paper he is not at.
	if not stays and its_sheet.size != CallLayout.SIZE and scrap.lies_on(boxes + never):
		scrap.show_choices(head, small, choices, beside, never, keep_off, Rect2(Vector2.ZERO, CallLayout.SIZE).grow(-10.0), home)
	if _keys and scrap.first() != null:
		scrap.first().grab_focus()


func _on_said(choice: Dictionary) -> void:
	if is_double_click():
		return
	if choice.has("asks"):
		var one: Dictionary = choice["asks"]
		_ask(str(one["about"]), str(one["what"]), str(one["to"]))
	elif choice.has("points"):
		_start_pointing(choice["points"], true)
	elif choice.has("suggests"):
		_make_wish(choice["suggests"], false, true)
	elif choice.has("ends"):
		_drop_everything()
		ended.emit(str(choice["ends"]))
	else:
		match str(choice.get("does", "")):
			"tell":
				_tell_wish(false)
			"sure":
				_tell_wish(true)
			"leave":
				var asks: Dictionary = _call.get("asks", {})
				if not asks.is_empty():
					_left_it = str(asks["text"]) + str(asks["from"]) + str(asks["to"])
				sounded.emit("pencil_rub", -9.0)
				_drop_everything()
				paper.grab_focus()
			_:
				_drop_everything()
				paper.grab_focus()


func _ask(about: String, what: String, to: String) -> void:
	if is_waiting():
		return
	strip.go_further()
	paper.hurry()
	paper.grab_focus()
	_asked_about = about
	asked.emit(about, what, to)


# ---------------------------------------------------------------------------
# Pointing out one more, and pulling a line to it

## `stays`: it was a choice on the slip that lies there.
func _start_pointing(what: Dictionary, stays: bool = false) -> void:
	_take_up(false)
	_pointing = what
	var spots: Array = []
	for to: String in what["to"]:
		spots.append_array(_spots_for(to))
	var key: String = {"address": "address_like"}.get(str(what["kind"]), str(what["kind"]))
	var from: String = str(what["from"])
	var values: Dictionary = {"from": _bag_name(from) if str(what["kind"]) == "box" else CallLayout.short_name(_called(from))}
	paper.choose_among(spots)
	if key == "box":
		paper.hold(_box_held(from))
		key = "box_room" if spots.any(func(spot: String) -> bool: return spot.begins_with("room:")) else key
	var beside: Rect2 = _rect_of(_picked if _picked != "" else _end_of(from)) if str(what["kind"]) != "box" else Rect2(Vector2(SIZE_X_OF_BAG, 520), Vector2(20, 20))
	var small: Array = [{"text": _words["point"]["never_mind"]}]
	var on_paper: Array = spots.map(func(spot: String) -> Rect2: return _rect_of(spot).grow(12.0))
	_lay_scrap(str(_words["point"][key]).format(values), "", small, beside, on_paper, stays)
	if paper.is_inside_tree():
		paper.grab_focus()


const SIZE_X_OF_BAG := 1500.0


## Where on the drawing something can be pointed at: a computer is itself and its socket.
func _spots_for(what: String) -> Array:
	if paper.layout.rooms.has(what):
		return ["room:" + what]
	if not what.contains("/") and _is_alone(what):
		return [what, _end_of(what)]
	return [what]


func _end_of(thing: String) -> String:
	if thing.contains("/") or not paper.layout.things.has(thing):
		return thing
	return str((paper.layout.things[thing]["ends"] as Array)[0]["id"]) if _is_alone(thing) else thing


func _point(spot: String) -> void:
	var to: String = _meant(spot).trim_prefix("room:")
	var what: Dictionary = _pointing
	if not (what["to"] as Array).has(to):
		_say_wrong("not_there", spot, what)
		return
	if str(what["kind"]) == "reach":
		_drop_everything()
		_ask(str(what["from"]), "reach", to)
	else:
		_make_wish({"kind": what["kind"], "from": what["from"], "to": to})


func _on_pulled(from: String, to: String) -> void:
	if _hurry_him():
		return
	_drop_everything()
	var can: Dictionary = {}
	for one: Dictionary in _suggestions(_meant(from)):
		if str(one["kind"]) == "cable":
			can = one
	if _has_slips():
		_say_wrong("on_the_paper", from)
	elif to == "" or to.begins_with("room:") or can.is_empty():
		_say_wrong("nothing", from)
	elif not (can["to"] as Array).has(_meant(to)):
		_say_wrong("not_that", to)
	else:
		_make_wish({"kind": "cable", "from": _meant(from), "to": _meant(to)}, true)


## A thing has been pulled to another place. Inside its own room it stays where it is.
func _on_carried(id: String, at: Vector2) -> void:
	if _hurry_him():
		return
	_drop_everything()
	var room: String = paper.room_at(at)
	for one: Dictionary in _suggestions(id):
		if str(one["kind"]) == "stand" and (one["to"] as Array).has(room):
			_make_wish({"kind": "stand", "from": id, "to": room})
			return
	if room == "":
		_say_wrong("no_room", id, {"from": id})


## The box in his bag as it is carried over the drawing.
func _box_held(item: String) -> Dictionary:
	var facts: Dictionary = (_place["things"] as Dictionary).get(str((_place.get("brings", {}) as Dictionary).get(item, "")), {})
	if facts.is_empty():
		return {}
	return {"look": facts["look"], "size": Vector2(336, 62) if str(facts["look"]) == "switch" else Vector2(330, 100), "name": _bag_name(item)}


func _say_wrong(key: String, spot: String, values: Dictionary = {}) -> void:
	_lay_scrap(str(_words["wrong"][key]).format({"from": _bag_name(str(values.get("from", ""))) if key != "no_room" else _called(str(values["from"]))}), "", [{"text": _words["point"]["never_mind"]}], _rect_of(spot), _about([spot]))


func _on_bag_taken(item: String) -> void:
	if _hurry_him():
		return
	_drop_everything()
	if _has_slips():
		_say_wrong("bag_on_the_paper", "", {"from": item})
		return
	for one: Dictionary in _call["can_suggest"]:
		# The one in his bag comes out when it is clicked again. That stands first in the list.
		if str(one["kind"]) == "unpack" and str(one["from"]) == item:
			sounded.emit("pencil_rub", -13.0)
			suggested.emit("unpack", item, "", false)
			return
		if str(one["kind"]) == "pack" and str(one["from"]) == item:
			sounded.emit("pencil_write", -13.0)
			if str(_call["at"]) == "":
				suggested.emit("pack", item, "", false)
			else:
				# It lies at our place, and it takes him half an hour to get it.
				_make_wish({"kind": "pack", "from": item, "to": ""})
			return
		if str(one["kind"]) == "box" and str(one["from"]) == item:
			sounded.emit("pencil_write", -13.0)
			_start_pointing(one)


## Dragged from the pad and let go of over the drawing.
func _on_bag_dropped(item: String, where: Vector2) -> void:
	if str(_pointing.get("kind", "")) != "box" or str(_pointing["from"]) != item:
		return
	var at: Vector2 = paper.get_global_transform().affine_inverse() * where
	if not Rect2(Vector2.ZERO, CallPaper.SIZE).has_point(at):
		return
	paper.hold({})
	var spot: String = paper.spot_at(at)
	if spot != "":
		_point(spot)
	else:
		_say_wrong("no_room_box" if _pointing["to"].any(func(to: String) -> bool: return paper.layout.rooms.has(to)) else "box_there", "", _pointing)


func _bag_name(item: String) -> String:
	for box: Dictionary in _call.get("bag", []):
		if str(box["item"]) == item:
			return str(box["name"])
	return item


# ---------------------------------------------------------------------------
# The suggestion

func _make_wish(what: Dictionary, was_pulled: bool = false, stays: bool = false) -> void:
	_drop_everything()
	if is_on_paper():
		# It is only a drawing. It is drawn, and what is not right is rubbed out.
		if not is_waiting():
			sounded.emit("pencil_rub" if str(what["kind"]) == "take_out" else "pencil_line", -7.0)
			if paper.is_inside_tree():
				paper.grab_focus()
			suggested.emit(str(what["kind"]), str(what["from"]), str(what["to"]), false)
		return
	if str(what["kind"]) == "go":
		suggested.emit("go", str(what["from"]), "", false)
		return
	_wish = what
	paper.show_wish(_marks_for(what), was_pulled)
	sounded.emit("pencil_line", -7.0)
	_show_wish_scrap(false, stays)


func _show_wish_scrap(he_asks: bool, stays: bool = false) -> void:
	# When he asks whether he really should, that lies where he was told to.
	stays = stays or he_asks and str(_wish) == _laid_for
	_laid_for = str(_wish)
	var does: Array = [{"text": _words["suggest"]["sure"], "wish": true, "does": "sure"}, {"text": _words["suggest"]["not_sure"], "does": "leave"}] if he_asks \
			else [{"text": _words["suggest"]["do_it"], "wish": true, "does": "tell"}, {"text": _words["suggest"]["rub_out"], "does": "leave"}]
	var spot: String = str(_wish["to"]) if paper.spot(str(_wish["to"])).size() > 0 else str(_wish["from"])
	# Another box is fetched, and nothing is drawn for it: the slip lies beside the bag on the pad.
	var beside: Rect2 = _rect_of(_end_of(spot)) if str(_wish["kind"]) != "pack" else Rect2(Vector2(CallPaper.SIZE.x - 40.0, 560), Vector2(40, 40))
	var takes: String = str(_words["suggest"]["fetch_takes"]).format({"minutes": int(Zeb.file()["values"]["minutes"]["fetch"])}) if str(_wish["kind"]) == "pack" else ""
	_lay_scrap(wish_text(_wish), takes, does, beside, [] if stays else must_see(_wish), stays, about_wish(_wish))


## The two things a suggestion is about. They are never covered.
func must_see(what: Dictionary) -> Array:
	var out: Array = []
	for spot: String in [str(what["from"]), str(what["to"])]:
		if paper.layout.bodies.has(_thing_of(spot)):
			out.append((paper.layout.bodies[_thing_of(spot)] as Rect2).grow(5.0))
	return out


## What a suggestion is about: what is drawn for it, the things at both ends with what is written about them, and the cable that is
## moved or taken out.
func about_wish(what: Dictionary) -> Array:
	var out: Array = _about([str(what["from"]), str(what["to"])])
	for mark: PencilMark in _marks_for(what):
		out.append_array(mark.pieces())
	return out


func _about(spots: Array) -> Array:
	var out: Array = []
	for spot: String in spots:
		if spot.begins_with("room:"):
			out.append(_rect_of(spot))
		var thing: String = _thing_of(spot)
		if not paper.layout.bodies.has(thing):
			continue
		out.append((paper.layout.bodies[thing] as Rect2).grow(5.0))
		out.append_array(paper.layout.written_about(thing))
		if spot == thing and str(paper.layout.things[thing]["look"]) in ["pc", "printer"]:
			# There a suggestion about its address is written.
			out.append(Rect2(paper.layout.free_line(thing) + Vector2(0, -24), Vector2(170, 32)))
		var end: String = _end_of(spot)
		if end.contains("/"):
			out.append(paper.layout.holes[end])
			var other: String = str(paper.layout.end_named(end).get("to", ""))
			if other != "":
				out.append_array(PencilMark.pieces_of(paper.layout.way_of(end, other)))
				# What is in the other end belongs to the question.
				if paper.layout.bodies.has(_thing_of(other)):
					out.append(paper.layout.bodies[_thing_of(other)])
	return out


## The suggestion as the player says it, with the same words as in the rules.
func wish_text(what: Dictionary) -> String:
	var kind: String = what["kind"]
	var from: String = what["from"]
	var to: String = what["to"]
	var key: String = kind
	if kind == "cable" and from.contains("/") and to.contains("/") and from.get_slice("/", 0) == to.get_slice("/", 0):
		key = "cable_same"
		# What is said is the end that will be moved.
		if str(paper.layout.end_named(from).get("to", "")) == "" and str(paper.layout.end_named(to).get("to", "")) != "":
			from = to
			to = what["from"]
	elif kind == "stand" or kind == "box" and paper.layout.rooms.has(to):
		return _capital(str(_texts["stand" if kind == "stand" else "box_room"]).format({"from": _called(from) if kind == "stand" else _bag_name(from), "room": _called(to)}))
	elif kind in ["go", "pack"]:
		return _capital(str(_texts["go" if kind == "go" else ("fetch" if str(_call.get("at", "")) != "" else "pack")]).format({"from": _called(from) if kind == "go" else _bag_name(from)}))
	elif kind == "box" and not _is_alone(_thing_of(to)):
		key = "box_instead"
	elif kind == "address":
		key = str({"itself": "address_self", "outside": "address_outside"}.get(to, "address_like"))
	elif kind == "restart" and _is_alone(from):
		key = "restart_host"
	var text: String = str(_texts.get(key, _words["suggest"].get(key + "_said", ""))).format({"from": _bag_name(from) if kind == "box" else _called(from), "to": "" if to in ["", "itself", "outside"] else _called(to)})
	return _capital(_with_brands(text))


func _called(what: String) -> String:
	if paper.layout.rooms.has(what):
		return paper.layout._room_name(what)
	if what.contains("/"):
		return _end_called(what)
	return str((paper.layout.things.get(what, {}) as Dictionary).get("name", what))


## With the words the rules have for it: two boxes can both have a LAN 2.
func _end_called(end: String) -> String:
	var name: String = str(paper.layout.end_named(end).get("name", end))
	var thing: String = _thing_of(end)
	if not paper.layout.things.has(thing):
		return name
	if str(paper.layout.things[thing]["look"]) == "wall":
		return "the " + name
	for other: String in paper.layout.things:
		if other != thing and not _is_alone(other) and (paper.layout.things[other]["ends"] as Array).any(func(one: Dictionary) -> bool: return str(one["name"]) == name):
			return "%s on %s" % [name, paper.layout.things[thing]["name"]]
	return name


func _tell_wish(sure: bool) -> void:
	var what: Dictionary = _wish
	if what.is_empty() or is_waiting():
		return
	paper.hurry()
	paper.grab_focus()
	_left_it = ""
	_asked_about = str(what["from"])
	suggested.emit(str(what["kind"]), str(what["from"]), str(what["to"]), sure)


## One click does it, also while he is still talking or looking.
func _on_ended(how: String) -> void:
	if is_double_click() or _is_over:
		return
	if is_waiting():
		_hear()
	paper.hurry()
	if how == "take" and _has_slips():
		_drop_everything()
		_gave = true
		gave_paper.emit(slips.ids())
		return
	if not (_call["can_end"] as Array).any(func(one: Dictionary) -> bool: return str(one["how"]) == how):
		return
	for one: Dictionary in _call["can_end"]:
		if str(one["how"]) == how and str(one.get("warns", "")) != "":
			_warn(how, str(one["warns"]))
			return
	ended.emit(how)


## Jocke has looked over one's shoulder, and sees something that cannot work. The player can be of another mind.
func _warn(how: String, what: String) -> void:
	_drop_everything()
	sounded.emit("pencil_write", -13.0)
	_lay_scrap(str(_words["warn"]["head"]), what, [{"text": _words["warn"]["look"]}, {"text": _words["warn"]["take"], "ends": how}], Rect2(CallPaper.SIZE * Vector2(0.72, 0.8), Vector2(20, 20)))


## What is drawn with the coloured pencil for a suggestion.
func _marks_for(what: Dictionary) -> Array[PencilMark]:
	var out: Array[PencilMark] = []
	var from: String = what["from"]
	var to: String = what["to"]
	var its := PencilMark.new("wish")
	match str(what["kind"]):
		"cable":
			_mark_cable(its, from, to)
		"take_out":
			_cross_out(its, _end_of(from))
		"address":
			var at: Vector2 = paper.layout.address_at(from)
			var address: Dictionary = paper.layout.things[from]["address"]
			if bool(address["known"]):
				var old: String = str(address["text"])
				var wide: float = Pen.width_of(old, CallLayout.TEXT, "pen") if old != "" else 90.0
				its.stroke(PackedVector2Array([at + Vector2(-5, -7), at + Vector2(wide + 6.0, -10)]), 2.8, 7, CallLayout.COLOURED)
			at = paper.layout.free_line(from)
			its.words(str(_words["wish"]["by_itself" if to == "itself" else "outside"]) if to in ["itself", "outside"] else str(_words["wish"]["like"]).format({"to": paper.layout._short(to)}), at, CallLayout.TEXT, CallLayout.COLOURED)
		"pool_below":
			var lent: Rect2 = paper.layout.lends_at(from)
			if lent.size != Vector2.ZERO:
				its.stroke(PackedVector2Array([lent.position + Vector2(-3, 17), lent.end + Vector2(3, -15)]), 2.8, 7, CallLayout.COLOURED)
			var fewer: String = str(_words["wish"]["pool_below"])
			its.words(fewer, paper.layout.free_beside(from, Vector2(Pen.width_of(fewer, CallLayout.TEXT, "pen") + 8.0, 32.0)).position + Vector2(3, 24), CallLayout.TEXT, CallLayout.COLOURED)
		"new_numbers":
			_mark_numbers(its, from, to)
		"open_for":
			_mark_opening(its, from, to)
		"restart", "stop_lending", "lend", "take_back":
			var box: Rect2 = paper.layout.bodies[from]
			if str(what["kind"]) == "take_back":
				its.stroke(PackedVector2Array([box.position + Vector2(-9, -6), box.end + Vector2(10, 8)]), 3.0, 8, CallLayout.COLOURED)
				its.stroke(PackedVector2Array([Vector2(box.end.x + 8.0, box.position.y - 8.0), Vector2(box.position.x - 10.0, box.end.y + 7.0)]), 3.0, 9, CallLayout.COLOURED)
			elif str(what["kind"]) != "restart":
				var lines: PackedStringArray = str(_words["wish"][str(what["kind"])]).split("\n")
				for i: int in lines.size():
					its.words(lines[i], CallLayout.aside_of(box).position + Vector2(4, 22 + 28 * i), CallLayout.TEXT, CallLayout.COLOURED)
			else:
				var a: Vector2 = CallLayout.aside_of(box).position + Vector2(4, 2)
				its.stroke(PackedVector2Array([a + Vector2(12, 0), a + Vector2(2, 20), a + Vector2(13, 19), a + Vector2(5, 40)]), 3.2, 8, CallLayout.COLOURED)
				its.words(str(_words["wish"]["restart"]), a + Vector2(26, 30), CallLayout.TEXT, CallLayout.COLOURED)
		"box":
			if not paper.layout.rooms.has(to):
				_mark_box(its, from, to)
		"stand":
			_mark_stand(its, from, to)
		"turn":
			_mark_turn(its, from, to)
		"own_net", "one_net":
			var hole: Rect2 = paper.layout.holes[from]
			its.ring(hole.get_center(), hole.size * 0.78, 3.0, 8, CallLayout.COLOURED)
	out.append(its)
	return out


## The old network is crossed out, and the new one is written close to it.
func _mark_numbers(its: PencilMark, from: String, net: String) -> void:
	var address: Dictionary = paper.layout.things[from]["address"]
	if bool(address["known"]) and str(address["text"]) != "":
		var at: Vector2 = paper.layout.address_spot(from)
		its.stroke(PackedVector2Array([at + Vector2(-5, -7), at + Vector2(Pen.width_of(str(address["text"]), CallLayout.TEXT, "pen") + 6.0, -10)]), 2.8, 7, CallLayout.COLOURED)
	_write_by(its, from, str(_words["wish"]["new_numbers"]).format({"net": net}))


## An arrow in through the socket for the internet, and whom it is for.
func _mark_opening(its: PencilMark, from: String, to: String) -> void:
	var hole: Rect2 = paper.layout.holes[str((paper.layout.things[from]["ends"] as Array)[0]["id"])]
	its.ring(hole.get_center(), hole.size * 0.78, 3.0, 8, CallLayout.COLOURED)
	var tip := Vector2(hole.end.x + 46.0, hole.get_center().y)
	its.stroke(PackedVector2Array([Vector2(hole.end.x + 8.0, tip.y), tip]), 3.2, 9, CallLayout.COLOURED)
	its.stroke(PackedVector2Array([tip + Vector2(-11, -9), tip, tip + Vector2(-11, 9)]), 3.2, 10, CallLayout.COLOURED)
	_write_by(its, from, str(_words["wish"]["open_for"]).format({"to": paper.layout._short(_thing_of(to))}))


## A few words in the coloured pencil where there is room close to a box.
func _write_by(its: PencilMark, id: String, text: String) -> void:
	var room := Vector2(Pen.width_of(text, CallLayout.TEXT, "pen") + 8.0, 32.0)
	its.words(text, paper.layout.free_beside(id, room).position + Vector2(3, 24), CallLayout.TEXT, CallLayout.COLOURED)


## Two bows between them, one each way.
func _mark_turn(its: PencilMark, from: String, to: String) -> void:
	var a: Vector2 = (paper.layout.bodies[from] as Rect2).get_center()
	var b: Vector2 = (paper.layout.bodies[to] as Rect2).get_center()
	for way: Array in [[a, b], [b, a]]:
		var middle: Vector2 = (way[0] as Vector2).lerp(way[1], 0.5) + ((way[1] as Vector2) - (way[0] as Vector2)).orthogonal().normalized() * 46.0
		var points := PackedVector2Array()
		for i: int in 13:
			var t: float = 0.14 + 0.72 * float(i) / 12.0
			points.append((way[0] as Vector2).lerp(middle, t).lerp(middle.lerp(way[1], t), t))
		its.stroke(points, 3.2, 8, CallLayout.COLOURED)
		var tip: Vector2 = points[-1]
		var back: Vector2 = (points[-3] - tip).normalized() * 15.0
		its.stroke(PackedVector2Array([tip + back.rotated(0.5), tip, tip + back.rotated(-0.5)]), 3.2, 9, CallLayout.COLOURED)


func _mark_cable(its: PencilMark, from: String, to: String) -> void:
	var layout: CallLayout = paper.layout
	var a: String = _end_of(from)
	var b: String = _end_of(to)
	var from_known: Dictionary = layout.end_named(a)
	var moved: String = ""
	# The end that is moved leaves its hole, and the cable goes on to where it always went.
	if from.contains("/") and to.contains("/") and from.get_slice("/", 0) == to.get_slice("/", 0):
		moved = a if str(from_known.get("to", "")) != "" else ""
		if moved != "":
			a = str(from_known["to"])
	elif not from.contains("/") and str(from_known.get("to", "")) != "":
		moved = a
	elif not to.contains("/") and str(layout.end_named(b).get("to", "")) != "":
		moved = b
	if moved != "":
		var from_hole: String = moved if layout.holes.has(moved) and not _is_alone(layout.thing_with(moved)) else str(layout.end_named(moved)["to"])
		_cross_out(its, from_hole)
	var way: PackedVector2Array = _way(a, b)
	if way.size() >= 2:
		_mark_way(its, way, 11)
		its.ring(way[-1], Vector2(6, 6), 3.0, 12, CallLayout.COLOURED)


## From one to the other, also when one is a box and not one of its holes.
func _way(a: String, b: String) -> PackedVector2Array:
	return paper.layout.wish_way(paper.layout.ends_for(a), paper.layout.ends_for(b))


func _middle(what: String) -> Vector2:
	if paper.layout.holes.has(what):
		return (paper.layout.holes[what] as Rect2).get_center()
	return (paper.layout.bodies[what] as Rect2).get_center() if paper.layout.bodies.has(what) else Vector2.ZERO


## Two short strokes over the cable, close to where it goes in.
func _cross_out(its: PencilMark, end: String) -> void:
	var layout: CallLayout = paper.layout
	var at: Vector2 = _middle(end)
	var known: Dictionary = layout.end_named(end)
	if str(known.get("to", "")) != "":
		var way: PackedVector2Array = layout.way_of(end, str(known["to"]))
		if way.size() > 1:
			if way[0].distance_to(at) > way[-1].distance_to(at):
				way.reverse()
			at = way[mini(2, way.size() - 1)]
			if at.distance_to(way[0]) > 40.0 or at.distance_to(way[0]) < 12.0:
				at = way[0].move_toward(way[1], 22.0)
	its.stroke(PackedVector2Array([at + Vector2(-10, -9), at + Vector2(10, 9)]), 3.2, 21, CallLayout.COLOURED)
	its.stroke(PackedVector2Array([at + Vector2(10, -10), at + Vector2(-9, 10)]), 3.2, 22, CallLayout.COLOURED)


## The box where it will stand in the other room. Its cables do not come along.
func _mark_stand(its: PencilMark, id: String, room: String) -> void:
	var there: Dictionary = (((_place["things"] as Dictionary)[id] as Dictionary).get("at_in", {}) as Dictionary).get(room, {})
	if there.is_empty():
		return
	var look: String = str(paper.layout.things[id]["look"])
	var box: Rect2 = CallLayout.body_of(there, look, CallLayout._ends_of(look))
	CallLayout.sketch(its, look, box, hash(id), CallLayout.COLOURED)
	its.words(_called(id), box.position + Vector2(10, -12), CallLayout.TEXT, CallLayout.COLOURED)
	for end: Dictionary in paper.layout.things[id]["ends"]:
		if str(end["to"]) != "":
			_cross_out(its, str(end["id"]))


## The box where it will stand, on the cable to `to`.
func _mark_box(its: PencilMark, item: String, to: String) -> void:
	var id: String = str((_place.get("brings", {}) as Dictionary).get(item, ""))
	var facts: Dictionary = (_place["things"] as Dictionary).get(id, {})
	if facts.is_empty():
		return
	# It comes to stand in the room of what it is put before.
	var place: Dictionary = facts["at_in"][paper.layout.things[_thing_of(to)]["room"]] if facts.has("at_in") else facts["at"]
	var box: Rect2 = CallLayout.body_of(place, str(facts["look"]), CallLayout._ends_of(str(facts["look"])))
	var end: String = _end_of(to)
	var peer: String = str(paper.layout.end_named(end).get("to", ""))
	its.box(box, 3.0, hash(item), CallLayout.COLOURED)
	if not end.contains("/"):
		# Instead of a box: the old one is crossed out, and the cables go over to the new one.
		var old: Rect2 = paper.layout.bodies[to]
		# Its name beside the old one, where nothing is written yet, or above it when there is no room.
		var name_wide: float = Pen.width_of(_bag_name(item), CallLayout.TEXT, PencilMark.HAND)
		var edge: float = 0.0
		for room: Dictionary in _place["rooms"]:
			if str(room["id"]) == str(paper.layout.things[to]["room"]):
				edge = float(room["box"][0]) + float(room["box"][2])
		its.words(_bag_name(item), Vector2(box.end.x + 10.0, box.position.y + 14.0) if box.end.x + 14.0 + name_wide < edge else box.position + Vector2(0, -38), CallLayout.TEXT, CallLayout.COLOURED)
		if not bool(paper.layout.things[to].get("gone", false)):
			for way: PackedVector2Array in CallLayout.cross_over(old):
				its.stroke(way, 3.0, 8 + int(way[0].x), CallLayout.COLOURED)
		return
	its.words(_bag_name(item), box.position + Vector2(16, box.size.y * 0.5 + 10.0), CallLayout.TEXT, CallLayout.COLOURED)
	# The cable that goes to it now ends in the new box, and another one goes on from there.
	var holes: Array = [0.12, 0.32].map(func(share: float) -> Array:
		var x: float = box.position.x + box.size.x * share
		return [{"at": Vector2(x, box.position.y), "out": Vector2.UP}, {"at": Vector2(x, box.end.y), "out": Vector2.DOWN}])
	if peer != "" and paper.layout.holes.has(peer):
		_cross_out(its, end)
		_mark_way(its, paper.layout.wish_way(paper.layout.ends_for(peer), holes[0]), 12)
	_mark_way(its, paper.layout.wish_way(holes[1], paper.layout.ends_for(end)), 13)


func _mark_way(its: PencilMark, way: PackedVector2Array, line_seed: int) -> void:
	its.stroke(way, 3.6, line_seed, CallLayout.COLOURED, 0.9, true)


# ---------------------------------------------------------------------------
# The sheet itself

func _process(delta: float) -> void:
	if not is_open or covered or not is_waiting():
		return
	_looks -= delta * pace
	if _looks <= 0.0:
		_hear()


func _input(event: InputEvent) -> void:
	if not is_open or covered:
		return
	if event is InputEventMouse:
		_keys = false
		mouse_at = (event as InputEventMouse).position
		if paper.is_holding():
			paper.hold_at(paper.get_global_transform().affine_inverse() * mouse_at)
	elif event is InputEventKey:
		_keys = true
		if (event as InputEventKey).keycode == KEY_F1:
			get_viewport().set_input_as_handled()
			if event.is_pressed() and not event.is_echo():
				_ask_jocke()
			return
		# With Shift the keyboard still goes from one thing to the next.
		if (event as InputEventKey).keycode == KEY_TAB and has_folder() and not (event as InputEventKey).alt_pressed and not (event as InputEventKey).shift_pressed:
			get_viewport().set_input_as_handled()
			if event.is_pressed() and not event.is_echo():
				_on_tab()
			return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_step_back()
		return
	# The space bar always gets on with it, wherever the keyboard is.
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode in [KEY_SPACE, KEY_ENTER] and (is_waiting() or strip.has_more() or paper.is_busy()):
		get_viewport().set_input_as_handled()
		_hurry_him()


## Esc: first the drawing from the folder if it lies on top, then what has been begun on today's, and then the phone.
func _step_back() -> void:
	if is_folder_first():
		show_folder(false)
		return
	if scrap.visible or not _pointing.is_empty():
		var his: bool = not (_call.get("asks", {}) as Dictionary).is_empty() and not _wish.is_empty()
		if his:
			var asks: Dictionary = _call["asks"]
			_left_it = str(asks["text"]) + str(asks["from"]) + str(asks["to"])
		_drop_everything()
		paper.grab_focus()
		return
	if _folder_out:
		show_folder(false)
		return
	if _is_over and is_waiting():
		_hurry_him()
		return
	close_sheet()


func close_sheet() -> void:
	if is_waiting():
		_hear()
	paper.hurry()
	if _is_over and is_open and _away == null and paper.layout.signed != "" and is_inside_tree():
		_file_away()
		return
	super()


## The finished drawing goes off the desk before the rest does, down to where the folder lies.
func _file_away() -> void:
	if _slide != null:
		_slide.kill()
		_slide = null
		folder.visible = false
	sounded.emit("paper", -6.0)
	_away = create_tween().set_parallel()
	_away.tween_property(_table, "position", _table.position + Vector2(-60, size.y * 1.05), FILE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_away.tween_property(_table, "rotation", -0.06, FILE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_away.chain().tween_callback(close_sheet)


func _finish_close() -> void:
	if _away != null:
		_away.kill()
		_away = null
		_table.rotation = 0.0
	super()
	if _is_over:
		_is_over = false
		over.emit()


func is_last() -> bool:
	return _is_over


## Where the pencil lies on the drawing now: what is laid beside it should not come under it.
func pencil_rect() -> Rect2:
	var tip: Vector2 = Vector2(-500, -500)
	if _keys and not paper.spot(paper.pointed()).is_empty():
		tip = (paper.spot(paper.pointed())["rect"] as Rect2).end + Vector2(4, 2)
	elif mouse_at != Vector2.INF:
		tip = _table.get_global_transform().affine_inverse() * mouse_at
	return Rect2(tip - Vector2(6, 6), Vector2(86, 132))


## The bit of a sheet that sticks out from under another, with what it is on it. A click takes that sheet up.
class EdgeTab:
	extends Button

	const TALL := 26

	var _paper_colour: Color
	var _hangs: bool = false        ## under the edge, and not over it

	func _init(called: String, colour: Color) -> void:
		text = called
		_paper_colour = colour
		visible = false
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clip_text = true
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for ink: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			add_theme_color_override(ink, Color(0, 0, 0, 0))
		for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			change.connect(queue_redraw)

	## `at` is the corner of it and how high it is. With `from_right` that is its right corner.
	func lay(at: Rect2, from_right: bool) -> void:
		_hangs = from_right
		var wide: float = Pen.width_of(text, TALL, "pen") + 44.0
		position = at.position - Vector2(wide if from_right else 0.0, 0.0)
		size = Vector2(wide, maxf(at.size.y, 30.0))
		queue_redraw()

	func _draw() -> void:
		var lean: float = 9.0
		var page := PackedVector2Array([Vector2(lean, 1), Vector2(size.x - lean, 0), Vector2(size.x, size.y), Vector2(0, size.y)])
		if _hangs:
			page = PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x - lean, size.y), Vector2(lean, size.y - 1.0)])
		draw_colored_polygon(page, _paper_colour.lightened(0.35) if is_hovered() else _paper_colour)
		page.append(page[0])
		draw_polyline(page, Color("6f6858"), 1.4, true)
		var middle: float = size.y * 0.5 + 9.0
		Pen.write(self, Vector2(22, middle), text, TALL, Pen.INK_BLACK, "pen")
		if is_hovered() or has_focus():
			Pen.line(self, PackedVector2Array([Vector2(21, middle + 5.0), Vector2(size.x - 22.0, middle + 4.0)]), Pen.INK_BLACK, 2.0, 9)


## What is stamped on a drawing when it goes into the folder, at the upper right.
class FolderStamp:
	extends Control

	const TALL := 23
	const RIGHT := 1420.0            ## to the left of where the cup stood
	const INK := Color("8a3b30")

	var _text: String = ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_date(text: String) -> void:
		_text = text
		size = Vector2(PaperTheme.typewriter_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TALL).x + 28.0, 38.0)
		position = Vector2(RIGHT - size.x, 20.0)
		rotation = -0.016
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), Color(INK, 0.78), false, 2.4)
		draw_string(PaperTheme.typewriter_font(), Vector2(14, 27), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, TALL, Color(INK, 0.86))


## The pencil in the player's hand: where the mouse is, or where the drawing grows.
class PencilPointer:
	extends Control

	var sheet: CallSheet
	var _at := Vector2(760, 860)
	var _lean: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 5

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var mouse: Vector2 = _at
		if sheet._keys and not sheet.paper.spot(sheet.paper.pointed()).is_empty():
			mouse = (sheet.paper.spot(sheet.paper.pointed())["rect"] as Rect2).end + Vector2(4, 2)
		elif sheet.mouse_at != Vector2.INF:
			mouse = (get_parent() as Control).get_global_transform().affine_inverse() * sheet.mouse_at
		var goal: Vector2 = mouse
		var draws: bool = sheet.paper.pencil_at != Vector2.INF
		if draws:
			goal = sheet.paper.pencil_at
		# The hand gets to the paper fast, and follows the mouse without any delay.
		_at = _at.lerp(goal, 1.0 - exp(-delta * 38.0)) if draws or _at.distance_to(goal) > 60.0 and _was_drawing else goal
		if not draws and _at.distance_to(goal) < 60.0:
			_was_drawing = false
		if draws:
			_was_drawing = true
		_lean = lerpf(_lean, sin(Time.get_ticks_msec() * 0.021) * 0.05 if draws else 0.0, 0.2)
		queue_redraw()

	var _was_drawing: bool = false

	func _over_words() -> bool:
		if sheet._keys or sheet.mouse_at == Vector2.INF or sheet.paper.pencil_at != Vector2.INF:
			return false
		for one: Control in [sheet.scrap, sheet.slips, sheet.pad, sheet.strip, sheet.note, sheet.folder]:
			if one.visible and one.get_global_rect().has_point(sheet.mouse_at):
				return true
		return false

	func _draw() -> void:
		var coloured: bool = sheet.paper.is_pulling() or sheet.paper.has_wish() and sheet.paper.pencil_at == Vector2.INF
		var way: Vector2 = Vector2(0.5, 0.866).rotated(_lean)
		var side: Vector2 = way.orthogonal() * 4.9
		var wood := Color("d9b483")
		var body := CallLayout.COLOURED if coloured else Color("a8862f")
		var dark := body.darkened(0.32)
		var lead := CallLayout.COLOURED.darkened(0.1) if coloured else Color("38352f")
		var cone: float = 22.0
		# Over something that is read and clicked only the point of it is seen.
		var far: float = 118.0 if not _over_words() else 40.0
		var shade := Vector2(7, 5)
		draw_colored_polygon(PackedVector2Array([_at + shade * 0.2, _at + way * cone + side + shade, _at + way * far + side + shade * 1.8, _at + way * far - side + shade * 1.8, _at + way * cone - side + shade]), Color(0, 0, 0, 0.16))
		draw_colored_polygon(PackedVector2Array([_at, _at + way * cone + side, _at + way * cone - side]), wood)
		draw_colored_polygon(PackedVector2Array([_at, _at + way * 8.5 + side * 0.34, _at + way * 8.5 - side * 0.34]), lead)
		# Three of its six sides are seen, and each catches the light in its own way. The cut wood goes up in small bows.
		for face: Array in [[1.0, 0.36, body.lightened(0.16)], [0.36, -0.34, body], [-0.34, -1.0, dark]]:
			var a: Vector2 = side * float(face[0])
			var b: Vector2 = side * float(face[1])
			draw_colored_polygon(PackedVector2Array([_at + way * cone + a, _at + way * (cone + 4.5) + (a + b) * 0.5, _at + way * cone + b, _at + way * far + b, _at + way * far + a]), face[2])
		var end: Vector2 = _at + way * far
		if coloured:
			draw_colored_polygon(PackedVector2Array([end + side, end + way * 3.0 + side * 0.8, end + way * 3.0 - side * 0.8, end - side]), Color("e0d9c8"))
		else:
			draw_colored_polygon(PackedVector2Array([end + side * 1.08, end + way * 9.0 + side * 1.08, end + way * 9.0 - side * 1.08, end - side * 1.08]), Color("9c9a92"))
			draw_line(end + way * 4.0 + side * 1.08, end + way * 4.0 - side * 1.08, Color("6f6d66"), 1.4, true)
			draw_colored_polygon(PackedVector2Array([end + way * 9.0 + side * 0.95, end + way * 18.0 + side * 0.8, end + way * 20.0 - side * 0.2, end + way * 17.0 - side * 0.9, end + way * 9.0 - side * 0.95]), Color("c98a7c"))


