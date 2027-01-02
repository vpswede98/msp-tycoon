class_name SheetDrawer
extends Node
## The drawer the sheets lie in. It saves the one on the bench a moment after something on it has changed, puts another one there, and hands them
## out to files and pictures. The files themselves are LabFile's.

signal put_on_bench                     ## another sheet lies there now
signal told(text: String)               ## something for whoever sits there to know
signal listed                           ## there are other sheets than before

const QUIET := 1.2                      ## seconds without a change before it is saved
const ENDING := "sheet"
const EXAMPLE := "res://data/network_example.json"
const PICTURE_ZOOM := 4.0
const PICTURE_MOST := 7680.0            ## pixels along the longest side
const PICTURE_EDGE := 16.0              ## millimetres of paper round what is drawn

var id: String = ""                     ## "" until there has been something to save
var called: String = ""
var _host: LabHost
var _words: Dictionary
var _unsaved: float = -1.0
var _is_putting: bool = false


func _init(host: LabHost, words: Dictionary) -> void:
	name = "Drawer"
	_host = host
	_words = words
	_host.state_changed.connect(func(_state: Dictionary) -> void:
		if not _is_putting:
			_unsaved = QUIET)


func _process(delta: float) -> void:
	if _unsaved < 0.0:
		return
	_unsaved -= delta
	if _unsaved < 0.0:
		save_now()


func is_saved() -> bool:
	return _unsaved < 0.0


func save_now() -> bool:
	_unsaved = -1.0
	if id == "" and _is_blank():
		return true
	var reply: Dictionary = LabFile.write(_host, called, id)
	if not bool(reply["ok"]):
		told.emit(str(_words["not_saved"]).format({"why": reply["text"]}))
		return false
	var is_new: bool = id == ""
	id = str(reply["id"])
	if is_new:
		listed.emit()
	return true


## Save what is waiting for it, and nothing when nothing is.
func finish() -> bool:
	return true if is_saved() else save_now()


func _is_blank() -> bool:
	var lab: Dictionary = _host.get_state()["lab"]
	return (lab["places"] as Dictionary).is_empty() and (lab["texts"] as Array).is_empty() and (lab["frames"] as Array).is_empty()


# ---------------------------------------------------------------------------
# Which one lies on the bench

## The one that was drawn on last, or an empty one.
func begin() -> void:
	for one: Dictionary in LabFile.all():
		if bool(one["whole"]) and bool(_read(str(one["id"]))["ok"]):
			return
	put_new()


func put_new(name_of_it: String = "") -> void:
	finish()
	_is_putting = true
	_host.load_save(LabSim.new(1).to_save())
	_is_putting = false
	id = ""
	called = name_of_it if name_of_it != "" else _free_name()
	_unsaved = -1.0
	put_on_bench.emit()


func _free_name() -> String:
	var there: Array = LabFile.all().map(func(one: Dictionary) -> String: return str(one["name"]))
	var number: int = 1
	while there.has(str(_words["new_name"]).format({"number": number})):
		number += 1
	return str(_words["new_name"]).format({"number": number})


func open(which: String) -> bool:
	if which == id and id != "":
		put_on_bench.emit()
		return true
	finish()
	var reply: Dictionary = _read(which)
	if not bool(reply["ok"]):
		told.emit(str(reply["text"]))
	return bool(reply["ok"])


func _read(which: String) -> Dictionary:
	_is_putting = true
	var reply: Dictionary = LabFile.read(which, _host)
	_is_putting = false
	if bool(reply["ok"]):
		id = which
		called = str(reply["name"])
		_unsaved = -1.0
		put_on_bench.emit()
	return reply


## Another name for the one on the bench. Returns what it is called afterwards.
func rename(to: String) -> String:
	to = LabFile.tidy_name(to)
	if to == "" or to == called:
		return called
	called = to
	if id != "":
		var reply: Dictionary = LabFile.rename(id, to)
		if not bool(reply["ok"]):
			told.emit(str(reply["text"]))
		listed.emit()
	return called


func copy(which: String) -> void:
	if which == id:
		finish()
	var reply: Dictionary = LabFile.copy(which)
	listed.emit()
	told.emit(str(_words["copied_sheet"]) if bool(reply["ok"]) else str(reply["text"]))


func throw_away(which: String) -> void:
	var its_name: String = which
	for one: Dictionary in LabFile.all():
		if str(one["id"]) == which:
			its_name = str(one["name"])
	var was_here: bool = which == id
	if was_here:
		finish()
	var reply: Dictionary = LabFile.throw_away(which)
	if bool(reply["ok"]) and was_here:
		id = ""
		_unsaved = -1.0
		put_new()
	listed.emit()
	told.emit(str(_words["thrown"]).format({"name": its_name, "where": reply["where"]}) if bool(reply["ok"]) else str(reply["text"]))


# ---------------------------------------------------------------------------
# Out to files, and in from them

func give(which: String) -> void:
	if which == id:
		finish()
	var its_name: String = called
	for one: Dictionary in LabFile.all():
		if str(one["id"]) == which:
			its_name = str(one["name"])
	_ask(str(_words["give_title"]), true, FilePick.file_name(its_name, ENDING), "*.%s;%s" % [ENDING, _words["file_kind"]], func(path: String) -> void:
		path = _with_ending(path, ENDING)
		var reply: Dictionary = LabFile.export_to(which, path)
		told.emit(str(_words["given"]).format({"path": path}) if bool(reply["ok"]) else str(reply["text"])))


func take() -> void:
	_ask(str(_words["take_title"]), false, "", "*.%s;%s" % [ENDING, _words["file_kind"]], func(path: String) -> void:
		var reply: Dictionary = LabFile.import_from(path)
		if not bool(reply["ok"]):
			told.emit(str(reply["text"]))
			return
		listed.emit()
		if open(str(reply["id"])):
			told.emit(str(_words["taken"]).format({"name": called})))


func _ask(title: String, is_saving: bool, suggested: String, filter: String, done: Callable) -> void:
	if not FilePick.ask(title, is_saving, suggested, PackedStringArray([filter]), done):
		told.emit(str(_words["no_window"]))


static func _with_ending(path: String, ending: String) -> String:
	return path if path.get_extension().to_lower() == ending else "%s.%s" % [path, ending]


## All that is drawn, as a PNG. It is drawn once more for it, so that neither the bench nor what is chosen comes with it.
func picture(label_of: Callable) -> void:
	if _is_blank():
		told.emit(str(_words["picture_empty"]))
		return
	_ask(str(_words["picture_title"]), true, FilePick.file_name(called, "png"), "*.png;%s" % _words["picture_kind"], func(path: String) -> void:
		path = _with_ending(path, "png")
		var image: Image = await draw_picture(label_of)
		var is_there: bool = image != null and not image.is_empty() and image.save_png(path) == OK
		told.emit(str(_words["given"]).format({"path": path}) if is_there else str(_words["picture_failed"])))


func draw_picture(label_of: Callable) -> Image:
	var canvas := SheetCanvas.new()
	canvas.label_of = label_of
	canvas.sheet_name = called
	var facts: Dictionary = LabSim.facts()["sheet"]
	canvas.sheet = Vector2(float(facts["wide"]), float(facts["high"]))
	canvas.show_state(_host.get_state())
	var area: Rect2 = canvas.everything().grow(PICTURE_EDGE).intersection(Rect2(Vector2.ZERO, canvas.sheet))
	var zoom: float = minf(PICTURE_ZOOM, PICTURE_MOST / maxf(area.size.x, area.size.y))
	var view := SubViewport.new()
	view.size = Vector2i((area.size * zoom).ceil())
	view.msaa_2d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	view.add_child(canvas)
	canvas.size = Vector2(view.size)
	canvas.show_part(area, zoom)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	view.queue_free()
	return image


# ---------------------------------------------------------------------------

## The one that was made by hand to be looked at. It is a list of commands, so it is put together the way anybody would have done it.
func put_example() -> void:
	put_new(str(_words["example_name"]))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXAMPLE)) as Dictionary
	_host.begin_step()
	for step: Dictionary in data["steps"]:
		var reply: Dictionary = _host.submit(LabHost.command_from(step))
		if not bool(reply["ok"]):
			push_error("The example sheet: %s: %s" % [step, reply["text"]])
			break
	_host.end_step()
	put_on_bench.emit()
