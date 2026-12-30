extends Control
## The yellow note beside the drawing: how one asks and how one pulls a cable, for as long as the call goes on. Under it Jocke can
## be asked, and he says one thing at a time. Beside him is the reality note about what is done in this call.

signal asked
signal note_wanted
signal folder_wanted           ## the drawing from the folder should be taken out, or put back

const Pen := preload("res://ui/pen.gd")
const YELLOW := Color("e9d877")
const GLUED := Color("d6c45f")
const LETTERS := 27
const SMALL := 20
const ROW := 31.0

var row: CallRow
var folder: CallRow            ## take out the drawing that lies in the folder
var folder_back: CallRow       ## and put it back
var reality: CallRow           ## only while there is a note to open
var _words: Dictionary = {}
var _bag: bool = false
var _on_paper: bool = false
var on_road: bool = false
var is_done: bool = false      ## both of them work
var is_slips: bool = false     ## he can take a paper with him where he cannot call
var is_notes: bool = false     ## the player chooses what he writes down after every job
var is_telling: bool = false   ## he has come up again, and says how it went
var is_over: bool = false      ## he has nothing more to say
var is_going_down: bool = false   ## and has the paper with him
var has_pages: bool = false    ## a router has a page of its own that Zeb can change something on
var is_mended: bool = false    ## nothing is left to do where he is, and he can be sent on


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(words: Dictionary) -> void:
	_words = words
	row = CallRow.make(str(words["jocke"]), 330.0, false, false, LETTERS)
	row.pressed.connect(asked.emit)
	add_child(row)
	reality = CallRow.make(str(words["reality"]), 200.0, false, false, SMALL)
	reality.pressed.connect(note_wanted.emit)
	add_child(reality)
	folder = CallRow.make(str(words["folder"]), 330.0, false, false, LETTERS)
	folder_back = CallRow.make(str(words["folder_back"]), 330.0, false, false, LETTERS)
	for one: CallRow in [folder, folder_back]:
		one.pressed.connect(folder_wanted.emit)
		one.visible = false
		add_child(one)


## There is a drawing of this customer in the folder, and it lies on the desk now or not.
func set_folder(has_one: bool, is_out: bool) -> void:
	folder.visible = has_one and not is_out
	folder_back.visible = has_one and is_out


## Whether he has boxes with him, so that there is something to say about them.
func set_bag(bag: bool, on_paper: bool = false) -> void:
	_bag = bag
	_on_paper = on_paper
	queue_redraw()


func fit(room: Vector2) -> void:
	size = room
	# Beside the lines when it is wide enough, one over the other. Otherwise both are on one row under them.
	var is_wide: bool = room.x > 560.0
	row.size = row.custom_minimum_size
	reality.size = reality.custom_minimum_size
	row.position = Vector2(room.x - row.size.x - 6.0 if is_wide else 0.0, room.y - row.size.y - 4.0)
	reality.position = Vector2(row.position.x if is_wide else room.x - reality.size.x, row.position.y - reality.size.y if is_wide else row.position.y)
	# The folder is asked for under the lines, on the left. The note is made higher for it.
	for one: CallRow in [folder, folder_back]:
		one.size = one.custom_minimum_size
		one.position = Vector2(0.0, row.position.y if is_wide else row.position.y - one.size.y + 2.0)
	queue_redraw()


func lines() -> PackedStringArray:
	if is_over:
		return PackedStringArray(_words["goes_down" if is_going_down else "over"] as Array)
	if on_road:
		return PackedStringArray(_words["road"] as Array)
	if is_notes:
		return PackedStringArray(_words["notes"] as Array)
	if is_done:
		return PackedStringArray(_words["works"] as Array)
	if is_slips and is_telling:
		return PackedStringArray(_words["tells"] as Array)
	if is_slips:
		return PackedStringArray(_words["slips"] as Array)
	if is_mended:
		return PackedStringArray(_words["mended"] as Array)
	if _on_paper:
		return PackedStringArray(_words["on_paper"] as Array)
	var out := PackedStringArray([str(_words["ask_or_change" if has_pages else "ask"]), str(_words["pull"])])
	if _bag:
		out.append(str(_words["bag"]))
	return out


func _draw() -> void:
	draw_rect(Rect2(Vector2(4, 5), size), Color(0, 0, 0, 0.40), true)
	draw_rect(Rect2(Vector2.ZERO, size), YELLOW, true)
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 13)), GLUED, true)
	var y: float = 39.0
	for line: String in lines():
		Pen.write(self, Vector2(14, y), line, LETTERS, Pen.INK_BLACK)
		y += ROW
