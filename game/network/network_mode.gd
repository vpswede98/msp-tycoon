class_name NetworkMode
extends Control
## Network mode: a big sheet of squared paper on the workbench, where any network can be drawn, set up and tried. NetworkMode.open(tree) goes there
## from anywhere, and "To the start" goes back.
##
## Everything that changes goes through a LabHost. This puts the papers on the bench, hears what the hand wants and shows what came of it.

const SCENE := "res://game/network/network_mode.tscn"
const WORDS := "res://data/network_words.json"
const EDGE := 14.0
const TOP := 66.0
const FOOT := 130.0
const MENDED := 0.35                     ## seconds after a change before what is not so any more is taken away
const MEETING := 25.0                    ## seconds the first two notes stay at least, however much is done meanwhile
const CALM := 2.6                       ## seconds without a change before Jocke and Zeb look at it by themselves
const BAD := 55                         ## from this weight on something they see is a fault
const WELL: Array[String] = ["ALL_WELL", "SOME_WELL"]
const HOP := 0.55                       ## seconds through one cable
const REST := 0.62                      ## seconds at one stop, when it goes by itself

static var _came_from: String = ""
## Where it is kept whether Jocke and Zeb are to be quiet. A test has a place of its own.
static var prefs_path: String = "user://network_mode.cfg"

var host: LabHost
var canvas: SheetCanvas
var windows: GearWindows
var shelf: ShelfSlip
var tries: TrySlip
var gear: GearSlip
var sockets: SocketSlip
var serve: ServeSlip
var give: GiveSlip
var vlans: VlanSlip
var ospf: OspfSlip
var lists: AclSlip
var tree: TreeSlip
var type: TypeSlip
var sheets: SheetsSlip
var table: TableSlip
var keys: KeysSlip
var helpers: HelperNotes
var drawer: SheetDrawer

var _words: Dictionary = {}
var _state: Dictionary = {}
var _sounds: SoundBank
var _facts: Dictionary = {}
var _top: HBoxContainer
var _tools: Dictionary = {}             ## id -> Button
var _undo: Button
var _redo: Button
var _foot: Label
var _roll: ToolRoll
var _foot_text: String = ""
var _name: LineEdit
var _empty: VBoxContainer
var _copied: Array[String] = []
var _copied_at: Vector2 = Vector2.ZERO
var _check: LabCheck                    ## everybody to everybody, while it goes on
var _calm: float = -1.0
var _known: Dictionary = {}             ## what was wrong the last time they looked: key -> true
var _was_well: bool = false
var _noted: Dictionary = {}             ## who has said something -> what it was about: {"key", "values", "about"}
var _mend: float = -1.0
var _is_meeting: bool = false           ## the notes out are the ones where they say who they are
var _met_for: float = 0.0
var _shown: Dictionary = {}             ## the answer on the paper Try it
var _quiet: CheckBox
var _by_itself: bool = false
var _cable_to: String = ""              ## the device whose sockets are being asked for
var _stops: Array = []                  ## where the message comes: {"name", "what", "ok", "back", "on": device on the sheet, "cable", "from"}
var _going: Tween
var _in_hand: ShelfSlip.Picture         ## what is being drawn over from the list
var _plays: bool = false
var _view_before: Dictionary = {}       ## how the sheet lay before it was moved clear of the paper Try it: {"zoom", "middle", "moved_to"}


## Go to network mode. The scene that is left is opened again afterwards.
static func open(tree: SceneTree) -> void:
	_came_from = tree.current_scene.scene_file_path if tree.current_scene != null else ""
	Pointer.let_go()
	tree.change_scene_to_file(SCENE)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_words = _read(WORDS)
	_facts = LabSim.facts()
	Pointer.let_go()
	host = LabHost.new()
	_sounds = SoundBank.new()
	add_child(_sounds)
	add_child(BenchTop.new())
	canvas = SheetCanvas.new()
	canvas.name = "Canvas"
	canvas.sheet = Vector2(float(_facts["sheet"]["wide"]), float(_facts["sheet"]["high"]))
	canvas.label_of = label_of
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(canvas)
	add_child(BenchTop.Lamp.new())
	_build_empty()
	_build_top()
	_build_foot()
	shelf = ShelfSlip.new(_facts["shelf"] as Array)
	shelf.name = "Shelf"
	add_child(shelf)
	tries = TrySlip.new()
	add_child(tries)
	sockets = SocketSlip.new()
	add_child(sockets)
	gear = GearSlip.new()
	add_child(gear)
	serve = ServeSlip.new(_words, _facts["services"] as Array)
	add_child(serve)
	give = GiveSlip.new(_words)
	add_child(give)
	vlans = VlanSlip.new(_words)
	add_child(vlans)
	ospf = OspfSlip.new(_words)
	add_child(ospf)
	lists = AclSlip.new(_words)
	lists.label_of = label_of
	add_child(lists)
	tree = TreeSlip.new(_words)
	add_child(tree)
	type = TypeSlip.new(_words)
	add_child(type)
	helpers = HelperNotes.new()
	add_child(helpers)
	table = TableSlip.new(_words, func(id: String) -> String: return host.sheet().device_name(id))
	add_child(table)
	sheets = SheetsSlip.new(_words)
	add_child(sheets)
	keys = KeysSlip.new(_words)
	add_child(keys)
	windows = GearWindows.new(host, _words, label_of)
	windows.name = "Windows"
	add_child(windows)
	drawer = SheetDrawer.new(host, _words)
	add_child(drawer)
	_wire()
	resized.connect(_lay)
	_lay()
	host.state_changed.connect(_on_state)
	_begin()


static func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


func _wire() -> void:
	canvas.opened.connect(open_gear)
	canvas.used.connect(_on_used)
	canvas.moved.connect(_on_moved)
	canvas.menu_wanted.connect(show_gear)
	canvas.ring_drawn.connect(_on_ring)
	shelf.wanted.connect(func(model: String) -> void: put_out(model, canvas.to_mm(_free_room().get_center())))
	shelf.looked_at.connect(_hint)
	shelf.pulled.connect(_on_pulled)
	shelf.let_go.connect(_on_put_down)
	sockets.picked.connect(_on_socket)
	sockets.shut.connect(func() -> void: canvas.grab_focus())
	gear.name_wanted.connect(_on_name)
	gear.asked.connect(_on_asked)
	gear.shut.connect(func() -> void: canvas.grab_focus())
	tries.send_wanted.connect(_on_send)
	tries.step_shown.connect(_on_step)
	tries.play_wanted.connect(play)
	helpers.shut.connect(_forget_notes)
	tries.shut.connect(func() -> void:
		_forget_try()
		_lay()
		_put_view_back())
	tries.note_wanted.connect(show_limits)
	serve.shut.connect(func() -> void: canvas.grab_focus())
	serve.keep_wanted.connect(func(id: String, services: Array, names: Dictionary) -> void: _keep_serve(LabServeCommand.new(id, services, names)))
	serve.name_server_wanted.connect(func(id: String, ip: String) -> void: _keep_serve(LabNameServerCommand.new(id, ip)))
	give.shut.connect(func() -> void: canvas.grab_focus())
	vlans.shut.connect(func() -> void: canvas.grab_focus())
	ospf.shut.connect(func() -> void: canvas.grab_focus())
	lists.shut.connect(func() -> void: canvas.grab_focus())
	tree.shut.connect(func() -> void: canvas.grab_focus())
	give.act = func(command: NetCommand) -> Dictionary:
		var reply: Dictionary = host.submit(command)
		if bool(reply["ok"]):
			_sounds.play("pencil_write", -8.0)
		return reply
	vlans.act = give.act
	vlans.note_wanted.connect(func(id: String) -> void: windows.open_note(id))
	ospf.act = give.act
	ospf.note_wanted.connect(func(id: String) -> void: windows.open_note(id))
	lists.act = give.act
	lists.note_wanted.connect(func(id: String) -> void: windows.open_note(id))
	tree.act = give.act
	tree.note_wanted.connect(func(id: String) -> void: windows.open_note(id))
	type.shut.connect(func() -> void: canvas.grab_focus())
	type.carry_out = _all_or_none
	type.state_now = func() -> Dictionary: return _state
	type.note_wanted.connect(func(id: String) -> void: windows.open_note(id))
	type.sounded.connect(func(sound: String, db: float) -> void: _sounds.play(sound, db))
	table.look_wanted.connect(look_at_pair)
	table.again_wanted.connect(try_everybody)
	table.shut.connect(func() -> void:
		_check = null
		canvas.grab_focus())
	sheets.shut.connect(func() -> void: canvas.grab_focus())
	keys.shut.connect(func() -> void: canvas.grab_focus())
	sheets.new_wanted.connect(func() -> void:
		drawer.put_new()
		sheets.put_away())
	sheets.open_wanted.connect(func(id: String) -> void:
		drawer.open(id)
		if drawer.id == id:
			sheets.put_away())
	sheets.copy_wanted.connect(func(id: String) -> void: drawer.copy(id))
	sheets.throw_wanted.connect(func(id: String) -> void: drawer.throw_away(id))
	sheets.give_wanted.connect(func(id: String) -> void: drawer.give(id))
	sheets.take_wanted.connect(func() -> void: drawer.take())
	sheets.picture_wanted.connect(func() -> void: drawer.picture(label_of))
	drawer.put_on_bench.connect(_on_put_on_bench)
	drawer.listed.connect(func() -> void:
		if sheets.visible:
			sheets.show_all(LabFile.all(), drawer.id))
	drawer.told.connect(func(text: String) -> void:
		if sheets.visible:
			sheets.say(text)
			_say("")
		else:
			_say(text))
	windows.sounded.connect(func(sound: String, db: float) -> void: _sounds.play(sound, db))
	windows.emptied.connect(func() -> void: canvas.grab_focus())
	windows.more_wanted.connect(func(id: String, what: String) -> void:
		windows.close()
		gear.position = canvas.to_screen(canvas.place_of(id)) + Vector2(80, -60)  # beside the server, as when it is asked for there
		_on_asked("d:" + id, what))
	windows.why_wanted.connect(func(result: Dictionary) -> void:
		windows.close()
		_set_up_try(str(result["from"]), str(result["name"]) if str(result.get("name", "")) != "" else str(result["target"]))
		_show_result(result))


# ---------------------------------------------------------------------------
# The papers on the bench

func _build_top() -> void:
	_top = HBoxContainer.new()
	_top.theme = Slip.Paper.make()
	_top.add_theme_constant_override("separation", 10)
	add_child(_top)
	var leave: Button = Slip.button("To the start")
	leave.name = "Leave"
	leave.pressed.connect(leave_mode)
	_top.add_child(leave)
	_name = LineEdit.new()
	_name.name = "SheetName"
	_name.max_length = 34
	_name.custom_minimum_size.x = 300.0
	_name.expand_to_text_length = true  # the whole name is seen
	_name.tooltip_text = "What this sheet is called"
	_name.add_theme_font_override("font", Slip.Paper.hand_font())
	_name.add_theme_font_size_override("font_size", 24)
	_name.text_submitted.connect(func(_text: String) -> void: canvas.grab_focus())
	_name.focus_exited.connect(_on_sheet_named)
	_top.add_child(_name)
	_undo = Slip.button("Undo", "undo")
	_undo.name = "Undo"
	_undo.tooltip_text = "Ctrl+Z"
	_undo.pressed.connect(undo)
	_top.add_child(_undo)
	_redo = Slip.button("Redo", "redo")
	_redo.name = "Redo"
	_redo.tooltip_text = "Ctrl+Y"
	_redo.pressed.connect(redo)
	_top.add_child(_redo)
	var apart := Control.new()
	apart.custom_minimum_size.x = 18.0
	apart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(apart)
	var all_of_them: Button = Slip.button(str(_words["sheets_title"]), "pages")
	all_of_them.name = "ShowSheets"
	all_of_them.pressed.connect(show_sheets)
	_top.add_child(all_of_them)
	var show_keys: Button = Slip.button(str(_words["keys_title"]))
	show_keys.name = "ShowKeys"
	show_keys.pressed.connect(func() -> void:
		if keys.visible:
			keys.put_away()
			return
		sheets.visible = false
		keys.visible = true
		keys.lay_at(Vector2(show_keys.global_position.x, TOP + 6.0), _papers_room()))
	_top.add_child(show_keys)


func _build_foot() -> void:
	_roll = ToolRoll.new(_words)
	_roll.name = "Foot"
	add_child(_roll)
	_foot = _roll.line
	_tools = _roll.tools
	(_tools["hand"] as Button).set_pressed_no_signal(true)
	_roll.taken.connect(take_tool)
	_roll.everybody_wanted.connect(try_everybody)
	_roll.asked.connect(ask_helpers)
	var prefs := ConfigFile.new()
	_quiet = _roll.quiet
	_quiet.set_pressed_no_signal(prefs.load(prefs_path) == OK and bool(prefs.get_value("helpers", "quiet", false)))
	_roll.quieted.connect(func(on: bool) -> void: _keep_pref("quiet", on))
	# What the tape says may take a line more, and then everything there stands higher.
	_roll.minimum_size_changed.connect(func() -> void: _lay.call_deferred())


func _build_empty() -> void:
	_empty = VBoxContainer.new()
	_empty.name = "Empty"
	_empty.theme = Slip.Paper.make()
	_empty.add_theme_constant_override("separation", 10)
	_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_empty)
	var head := Label.new()
	head.theme_type_variation = "Hand"
	head.text = str(_words["empty_head"])
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 40)
	_empty.add_child(head)
	var line := Label.new()
	line.text = str(_words["empty"])
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.add_child(line)
	var show_one := Slip.button(str(_words["example"]))
	show_one.name = "Example"
	show_one.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	show_one.pressed.connect(func() -> void: drawer.put_example())
	_empty.add_child(show_one)


func _lay() -> void:
	_top.position = Vector2(EDGE, EDGE)
	_top.size = Vector2(size.x - EDGE * 2.0, 40)
	tries.position = Vector2(size.x - TrySlip.WIDE - EDGE, TOP + 6.0)
	var left: float = ShelfSlip.WIDE + EDGE * 2.0
	# In the middle of the bench, and clear of the paper to the right, which then has the whole height.
	var foot: Control = _roll
	_roll.fit_in(tries.position.x - EDGE - left)
	foot.position = Vector2(maxf(left, minf((size.x - foot.size.x) * 0.5, tries.position.x - EDGE - foot.size.x)), size.y - foot.size.y - EDGE).round()
	shelf.position = Vector2(EDGE, TOP + 6.0)
	shelf.size = Vector2(ShelfSlip.WIDE, size.y - TOP - EDGE - 6.0)
	# All the way down, unless the tools reach over to it.
	var low: float = size.y - EDGE if foot.position.x + foot.size.x + EDGE <= tries.position.x else foot.position.y - 12.0
	tries.size = Vector2(TrySlip.WIDE, low - tries.position.y)
	var right: float = tries.position.x if tries.visible else size.x
	helpers.lay_in(Rect2(right - 560.0 - EDGE, foot.position.y - 432.0, 560.0, 420.0))
	for slip: Slip in [table, sheets, keys, gear, serve, give, vlans, ospf, lists, tree, type, sockets]:
		slip.keep_in(_papers_room())
	_empty.reset_size()
	_empty.position = (_free_room().get_center() - _empty.size * 0.5).round()


## The part of the sheet that no paper lies on.
func _free_room() -> Rect2:
	var left: float = ShelfSlip.WIDE + EDGE * 2.0
	var right: float = size.x - (TrySlip.WIDE + EDGE * 2.0 if tries != null and tries.visible else EDGE)
	return Rect2(left, TOP + 10.0, right - left, size.y - TOP - FOOT - 40.0)


## What the foot says now: a passing `text`, or what the tool in the hand does.
func _hint(text: String = "") -> void:
	if text == "":
		text = _foot_text if _foot_text != "" else _tool_line()
	_foot.text = text


func _say(text: String) -> void:
	_foot_text = text
	_hint()


func _tool_line() -> String:
	return str((_words["tools"] as Array)[canvas.tool]["line"])


func said() -> String:
	return _foot.text


# ---------------------------------------------------------------------------
# The state

func _on_state(state: Dictionary) -> void:
	_state = state
	canvas.show_state(state)
	windows.show_state(state)
	_undo.disabled = not host.can_undo()
	_redo.disabled = not host.can_redo()
	_empty.visible = (state["lab"]["places"] as Dictionary).is_empty() and (state["lab"]["texts"] as Array).is_empty()
	if gear.visible and not gear.key in ["", "new"] and not canvas.has(gear.key):
		gear.put_away()
	if sockets.visible and not canvas.has("d:" + sockets.device_id):
		sockets.put_away()
	if tries.visible and tries.from != "" and not canvas.has("d:" + thing_of(tries.from)):
		tries.put_away()
	if serve.visible and not host.sheet().has_device(serve.device_id):
		serve.put_away()
	if give.visible and not host.sheet().has_device(give.device_id):
		give.put_away()
	elif give.visible:
		give.follow(device(give.device_id))
	if vlans.visible and not host.sheet().has_device(vlans.device_id):
		vlans.put_away()
	elif vlans.visible:
		vlans.follow(device(vlans.device_id))
	if ospf.visible and not host.sheet().has_device(ospf.device_id):
		ospf.put_away()
	elif ospf.visible:
		ospf.follow(device(ospf.device_id))
	if lists.visible and not host.sheet().has_device(lists.device_id):
		lists.put_away()
	elif lists.visible:
		lists.follow(device(lists.device_id))
	if tree.visible and not host.sheet().has_device(tree.device_id):
		tree.put_away()
	elif tree.visible:
		tree.follow(device(tree.device_id))
	if type.visible and not host.sheet().has_device(type.device_id):
		type.put_away()
	elif type.visible:
		type.follow(state)
	_calm = CALM
	_mend = MENDED
	if table.visible:
		try_everybody()


func _process(delta: float) -> void:
	if _check != null:
		if _check.go_on(6000):
			var all: LabCheck = _check
			_check = null
			table.show_answers(LabCheck.hosts(host.sheet()), all.answers, _papers_room().size)
			table.lay_in_middle(_papers_room())
		else:
			table.show_going(_check.done())
	if _is_meeting:
		_met_for += delta
		# A whole sheet has been opened under them. Once they have been read they lie in the way.
		if _met_for >= MEETING and (_state["lab"]["places"] as Dictionary).size() > 2:
			_is_meeting = false
			helpers.put_away()
	if _mend > 0.0:
		_mend -= delta
		if _mend <= 0.0:
			_take_back_mended()
	if _calm > 0.0 and not windows.is_open():
		_calm -= delta
		if _calm <= 0.0:
			if canvas.is_busy():
				_calm = 0.5
			else:
				_look_around()


## One wish of the hand, whatever number of commands it takes. When one of them is refused none of them has happened, and the foot says why.
func act(commands: Array) -> Array[Dictionary]:
	var replies: Array[Dictionary] = _all_or_none(commands)
	if not replies.is_empty() and not bool(replies[-1]["ok"]):
		_say(str(replies[-1]["text"]))
		_sounds.play("pencil_rub", -12.0)
	return replies


func _all_or_none(commands: Array) -> Array[Dictionary]:
	var replies: Array[Dictionary] = []
	if commands.is_empty():
		return replies
	host.begin_step()
	for command: NetCommand in commands:
		replies.append(host.submit(command))
		if not bool(replies[-1]["ok"]):
			break
	host.end_step()
	if not bool(replies[-1]["ok"]) and replies.size() > 1:
		host.drop_step()
	return replies


static func went_well(replies: Array[Dictionary]) -> bool:
	return not replies.is_empty() and bool(replies[-1]["ok"])


func undo() -> void:
	_stop_everything()
	if host.undo():
		_sounds.play("pencil_rub", -8.0)
		_say(str(_words["taken_back"]))


func redo() -> void:
	_stop_everything()
	if host.redo():
		_sounds.play("pencil_line", -8.0)
		_say(str(_words["done_again"]))


func _stop_everything() -> void:
	canvas.let_be()
	sockets.visible = false
	_cable_to = ""


func device(id: String) -> Dictionary:
	return (_state.get("devices", {}) as Dictionary).get(id, {}) as Dictionary


func model_of(id: String) -> Dictionary:
	for group: Dictionary in _facts["shelf"]:
		for model: Dictionary in group["models"]:
			if str(model["id"]) == str(device(id).get("shelf", "")):
				return model
	return {}


## What stands beside a socket: "LAN 1", "port 7". A computer with one socket has a "network port".
func label_of(port_id: String) -> String:
	var port: String = port_id.get_slice("/", 1)
	var box: Dictionary = model_of(port_id.get_slice("/", 0)).get("box", {}) as Dictionary
	return str((box.get("labels", {}) as Dictionary).get(port, str(box.get("label_prefix", "")) + port))


# ---------------------------------------------------------------------------
# Putting out, moving, copying, taking away

func put_out(model: String, near: Vector2) -> String:
	var at: Vector2 = canvas.free_place(near)
	var replies: Array[Dictionary] = act([LabAddCommand.new(model, roundi(at.x), roundi(at.y))])
	if not went_well(replies):
		return ""
	var id: String = str(replies[0]["device"])
	_sounds.play("pencil_line", -6.0)
	canvas.choose(["d:" + id] as Array[String])
	_say("")
	return id


## Held in the hand, from the list to its place on the sheet.
func _on_pulled(model: String, at: Vector2) -> void:
	if _in_hand == null:
		_in_hand = ShelfSlip.Picture.new(str(GearDrawing.SHELF[model]))
		add_child(_in_hand)
	var share: float = canvas.zoom * GearDrawing.SIZE.x / _in_hand.size.x
	_in_hand.scale = Vector2.ONE * share
	_in_hand.position = at - _in_hand.size * share * 0.5
	_in_hand.modulate.a = 1.0 if _is_on_sheet(at) else 0.45


func _on_put_down(model: String, at: Vector2) -> void:
	_in_hand.queue_free()
	_in_hand = null
	if _is_on_sheet(at):
		put_out(model, canvas.to_mm(at))


## Whether the sheet lies open here, with no paper over it.
func _is_on_sheet(at: Vector2) -> bool:
	for each: Control in [_top, shelf, get_node("Foot") as Control, tries, table, sheets, keys, gear, serve, give, vlans, ospf, lists, tree, type]:
		if each.is_visible_in_tree() and each.get_global_rect().has_point(at):
			return false
	return Rect2(Vector2.ZERO, size).has_point(at) and Rect2(Vector2.ZERO, canvas.sheet).has_point(canvas.to_mm(at))


func _on_moved(places: Dictionary) -> void:
	var commands: Array = []
	for key: String in places:
		var at: Vector2i = Vector2i((places[key] as Vector2).round())
		var id: String = key.substr(2)
		match key.left(2):
			"d:":
				commands.append(LabMoveCommand.new(id, at.x, at.y))
			"t:":
				commands.append(LabTextCommand.new(int(id), str(canvas.text_of(int(id))["text"]), at.x, at.y))
			"f:":
				var frame: Dictionary = canvas.frame_of(int(id))
				commands.append(LabFrameCommand.new(int(id), str(frame["name"]), at.x, at.y, int(frame["w"]), int(frame["h"])))
	act(commands)


func remove_chosen() -> void:
	if canvas.chosen.is_empty():
		_say(str(_words["nothing_chosen"]))
		return
	var commands: Array = []
	var gone: Array[String] = canvas.chosen_devices()
	for key: String in canvas.chosen:
		var id: String = key.substr(2)
		match key.left(2):
			"c:":
				# The cables of what is removed go with it.
				var way: Dictionary = canvas._cables[int(id)]
				if not gone.has(str(way["a"]).get_slice("/", 0)) and not gone.has(str(way["b"]).get_slice("/", 0)):
					commands.append(DisconnectCableCommand.new(int(id)))
			"d:":
				commands.append(LabRemoveCommand.new(id))
			"t:":
				commands.append(LabTextCommand.new(int(id), "", 0, 0))
			"f:":
				commands.append(LabFrameCommand.new(int(id), "", 0, 0, 0, 0))
	var only_cables: bool = canvas.chosen.all(func(key: String) -> bool: return key.begins_with("c:"))
	if went_well(act(commands)):
		_sounds.play("plug_out" if only_cables else "pencil_rub", -6.0)
		_say("")


func copy_chosen() -> void:
	var devices: Array[String] = canvas.chosen_devices()
	if devices.is_empty():
		_say(str(_words["nothing_chosen"]))
		return
	_copied = devices
	_say(str(_words["copied_one"]) if devices.size() == 1 else str(_words["copied"]).format({"count": devices.size()}))


func paste() -> void:
	var there: Array = _copied.filter(func(id: String) -> bool: return canvas.has("d:" + id))
	if there.is_empty():
		_say(str(_words["nothing_chosen"]))
		return
	var area := Rect2()
	for id: String in there:
		var its: Rect2 = canvas.area_of("d:" + id).grow_side(SIDE_BOTTOM, 14.0)
		area = its if area.size == Vector2.ZERO else area.merge(its)
	var by: Vector2 = _room_for_copy(area)
	var replies: Array[Dictionary] = act([LabCopyCommand.new(there, roundi(by.x), roundi(by.y))])
	if not went_well(replies):
		return
	var new_ones: Array[String] = []
	for id: String in (replies[0]["devices"] as Dictionary).values():
		new_ones.append("d:" + id)
	canvas.choose(new_ones)
	canvas.bring_in(new_ones[0])
	_sounds.play("pencil_line", -6.0)
	_say("")


## How far from what was copied the copies go: below it, or beside it, wherever there is nothing yet.
func _room_for_copy(area: Rect2) -> Vector2:
	var step: Vector2 = ((area.size + Vector2(20, 14)) / 5.0).ceil() * 5.0
	var paper := Rect2(Vector2.ZERO, canvas.sheet)
	for go: int in 40:
		for way: Vector2 in [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]:
			var by: Vector2 = way * (step + Vector2(25, 25) * float(go))
			var there := Rect2(area.position + by, area.size)
			if paper.encloses(there) and not canvas.all_keys().any(func(key: String) -> bool:
					return key.begins_with("d:") and there.intersects(canvas.area_of(key).grow_side(SIDE_BOTTOM, 14.0))):
				return by
	return Vector2(5, 5)


# ---------------------------------------------------------------------------
# Tools

func take_tool(id: String) -> void:
	_stop_everything()
	for at: int in (_words["tools"] as Array).size():
		if str(_words["tools"][at]["id"]) == id:
			canvas.tool = at as SheetCanvas.Tool
	(_tools[id] as Button).set_pressed_no_signal(true)
	for other: String in _tools:
		if other != id:
			(_tools[other] as Button).set_pressed_no_signal(false)
	gear.visible = false
	serve.visible = false
	give.visible = false
	vlans.visible = false
	ospf.visible = false
	lists.visible = false
	tree.visible = false
	type.visible = false
	if id == "ping":
		tries.put_away()  # the last answer would lie over the next one to click
	_say("")
	canvas.grab_focus()


func _on_used(key: String, at: Vector2, mm: Vector2) -> void:
	match canvas.tool:
		SheetCanvas.Tool.CABLE:
			if key.begins_with("d:"):
				_ask_socket(key.substr(2), at)
			elif canvas.loose_from == "" and key.begins_with("c:"):
				canvas.choose([key] as Array[String])
				show_gear(key, at)
			elif key == "" and canvas.loose_from != "":
				canvas.let_be()
				_say("")
		SheetCanvas.Tool.PING:
			if key.begins_with("d:"):
				_ping_click(key.substr(2))
		SheetCanvas.Tool.WORDS:
			if key.begins_with("t:"):
				show_gear(key, at)
			else:
				_new_mm = mm
				gear.show_thing("new", {"title": _words["words_title"], "name": "", "long": true})
				gear.lay_at(at + Vector2(10, 10), _papers_room())
		SheetCanvas.Tool.RING:
			if key.begins_with("f:"):
				show_gear(key, at)


var _new_mm: Vector2 = Vector2.ZERO


func _papers_room() -> Rect2:
	return Rect2(EDGE, TOP, size.x - EDGE * 2.0, size.y - TOP - EDGE)


## The sockets of a device as a list to choose from. One with a single free socket and nothing else is not asked about.
func _ask_socket(id: String, at: Vector2) -> void:
	if canvas.loose_from.get_slice("/", 0) == id:
		return
	var list: Array = []
	for port: String in device(id)["ports"]:
		var peer: String = str(device(id)["ports"][port]["peer"])
		list.append({"id": id + "/" + port, "label": label_of(id + "/" + port), "is": _set_on(id, port), "to": windows.said_socket(peer) if peer != "" else ""})
	_cable_to = id
	if list.size() == 1 and str(list[0]["to"]) == "":
		_on_socket(str(list[0]["id"]))
		return
	sockets.ask(id, str(device(id)["name"]), list, _first_socket(id))
	sockets.lay_at(at + Vector2(26, -40), _papers_room())


## What is set on a port, for whoever chooses one: its VLAN on a switch that has them, and its address on a router.
func _set_on(id: String, port_name: String) -> String:
	var its: Dictionary = device(id)
	var port: Dictionary = its["ports"][port_name]
	if str(its["kind"]) == "nat_router" and (not its.has("core") or int(port["vlan"]) == 0):
		return ", ".join(SheetCanvas.addresses_on(its, port_name))
	if not its.has("vlans") or not bool(its.get("managed", false)):
		return ""
	var ids: Array = [int(port["vlan"])]
	if str(port.get("mode", "access")) == "trunk":
		for other: Variant in port.get("allowed", []):
			if not ids.has(int(other)):
				ids.append(int(other))
		ids.sort()
		return str(_words["port_trunk"]).format({"ids": ", ".join(ids.map(func(one: int) -> String: return str(one)))})
	for vlan: Dictionary in its["vlans"]:
		if int(vlan["id"]) == ids[0] and str(vlan["name"]) != "":
			return "%s %s" % [str(_words["port_vlan"]).format({"id": ids[0]}), vlan["name"]]
	return str(_words["port_vlan"]).format({"id": ids[0]})


## The first free socket that suits what is in the hand. The one for the internet is only for the internet, and for the small router behind another one.
func _first_socket(id: String) -> String:
	var its: Dictionary = device(id)
	var free: Array = (its["ports"] as Dictionary).keys().filter(func(port: String) -> bool: return str(its["ports"][port]["peer"]) == "")
	if (its["ports"] as Dictionary).has(NetworkSim.WAN) and not bool(its.get("routed", false)):
		var other: String = canvas.loose_from.get_slice("/", 0)
		var kind: String = str(device(other).get("kind", ""))
		var is_out: bool = device(other).has("public") or (kind == "nat_router" and str(its["shelf"]) == "r5")
		if is_out and free.has(NetworkSim.WAN):
			return id + "/" + NetworkSim.WAN
		free.erase(NetworkSim.WAN)
	return id + "/" + str(free[0]) if not free.is_empty() else ""


func _on_socket(port_id: String) -> void:
	canvas.grab_focus()
	if canvas.loose_from == "":
		canvas.loose_from = port_id
		canvas.again()
		_sounds.play("cable_take", -8.0)
		_say(str(_words["cable_second"]).format({"from": windows.said_socket(port_id)}))
		return
	var from: String = canvas.loose_from
	var replies: Array[Dictionary] = act([ConnectCableCommand.new(from, port_id)])
	if not went_well(replies):
		return
	canvas.loose_from = ""
	canvas.again()
	_sounds.play("plug_in", -4.0)
	_say(str(_words["cable_done"]).format({"a": windows.said_socket(from), "b": windows.said_socket(port_id)}))


func _on_ring(area: Rect2) -> void:
	var its := Rect2i(area)
	var replies: Array[Dictionary] = act([LabFrameCommand.new(0, str(_words["ring_name"]), its.position.x, its.position.y, its.size.x, its.size.y)])
	if went_well(replies):
		_sounds.play("pencil_line", -4.0)
		var key: String = "f:%d" % int(replies[0]["frame_id"])
		canvas.choose([key] as Array[String])
		show_gear(key, canvas.to_screen(area.position))


# ---------------------------------------------------------------------------
# One thing at a time

## A click with the hand: the window it is set up in, or what there is to say of something without one.
func open_gear(id: String) -> void:
	gear.visible = false
	if not GearWindows.has_window(device(id)):
		show_gear("d:" + id, canvas.to_screen(canvas.place_of(id)) + Vector2(80, -40))
		return
	windows.show_state(_state)
	var missing: String = windows.open(id)
	if missing != "":
		_say(missing)


func show_gear(key: String, at: Vector2) -> void:
	var what: Dictionary = {}
	var id: String = key.substr(2)
	match key.left(2):
		"d:":
			var its: Dictionary = device(id)
			var model: Dictionary = model_of(id)
			var does: Array = []
			if GearWindows.has_window(its):
				does.append("open")
			if str(its["kind"]) == "nat_router":
				does.append("type")
			if its.has("serves"):
				does.append("serve")
			if its.has("name_server"):
				does.append("names")
			if its.has("gives"):
				does.append("gives")
			if (its.has("own") and not its.has("console_to")) or its.has("core"):
				does.append("own")
			if its.has("ospf"):
				does.append("ospf")
			if its.has("lists"):
				does.append("lists")
			if its.has("grouped"):
				does.append("tree")
			does.append("cable")
			if host.sheet().is_sender(id):
				does.append("ping")
			does.append_array(["copy", "remove"])
			var line: String = str(model.get("line", ""))
			if its.has("public"):
				line = str(_words["public_line"]).format(its["public"])
			what = {"title": str(model.get("name", its["name"])), "name": str(its["name"]), "line": line, "does": does}
		"c:":
			var way: Dictionary = canvas._cables[int(id)]
			var lit: bool = bool(canvas.port(str(way["a"])).get("lit", false)) and bool(canvas.port(str(way["b"])).get("lit", false))
			what = {"title": _words["cable_title"], "does": ["pull"], "line": "%s %s" % [str(_words["cable_line"]).format({"a": windows.said_socket(str(way["a"])),
					"b": windows.said_socket(str(way["b"]))}), _words["cable_up" if lit else "cable_down"]]}
		"t:":
			what = {"title": _words["words_title"], "name": str(canvas.text_of(int(id))["text"]), "long": true, "does": ["remove"]}
		"f:":
			what = {"title": _words["ring_title"], "name": str(canvas.frame_of(int(id))["name"]), "does": ["remove"]}
		_:
			_new_mm = canvas.to_mm(at)
			what = {"title": _words["paper_title"], "does": (["paste"] if not _copied.is_empty() else []) + ["words", "all"]}
	sockets.visible = false
	gear.show_thing(key, what)
	gear.lay_at(at + Vector2(16, 0), _papers_room())


func _on_name(key: String, text: String) -> void:
	var id: String = key.substr(2)
	var command: NetCommand
	match key.left(2):
		"d:":
			command = SetNameCommand.new(id, text)
		"t:":
			var old: Dictionary = canvas.text_of(int(id))
			command = LabTextCommand.new(int(id), text, int(old["x"]), int(old["y"]))
		"f:":
			var frame: Dictionary = canvas.frame_of(int(id))
			command = LabFrameCommand.new(int(id), text, int(frame["x"]), int(frame["y"]), int(frame["w"]), int(frame["h"]))
		_:
			if text == "":
				gear.put_away()
				return
			command = LabTextCommand.new(0, text, roundi(_new_mm.x), roundi(_new_mm.y))
	var reply: Dictionary = host.submit(command)
	if not bool(reply["ok"]):
		gear.show_problem(str(reply["text"]))
		return
	_sounds.play("pencil_write", -8.0)
	gear.put_away()


func _on_asked(key: String, what: String) -> void:
	var at: Vector2 = gear.position
	gear.put_away()
	var id: String = key.substr(2)
	match what:
		"open":
			open_gear(id)
		"serve":
			show_serve(id, at)
		"type":
			show_type(id)
		"names":
			gear.visible = false
			serve.show_router(id, str(device(id)["name"]), str(device(id)["name_server"]))
			serve.lay_at(at, _papers_room())
		"gives":
			show_give(id, at)
		"own":
			show_vlans(id, at)
		"ospf":
			show_ospf(id, at)
		"lists":
			show_lists(id, at)
		"tree":
			show_tree(id, at)
		"cable":
			take_tool("cable")
			_ask_socket(id, at)
		"ping":
			take_tool("ping")
			_ping_click(id)
		"copy":
			copy_chosen()
		"remove", "pull":
			if not canvas.chosen.has(key):
				canvas.choose([key] as Array[String])
			remove_chosen()
		"paste":
			paste()
		"words":
			gear.show_thing("new", {"title": _words["words_title"], "name": "", "long": true})
			gear.lay_at(at, _papers_room())
		"all":
			canvas.see_all(_free_room())


# ---------------------------------------------------------------------------
# Trying it

func _ping_click(id: String) -> void:
	var its: Dictionary = device(id)
	if canvas.loose_from == "":
		if not host.sheet().is_sender(id):
			_say(str(_words["ping_not_from"]).format({"name": its["name"]}))
			return
		canvas.loose_from = id
		canvas.again()
		_say(str(_words["ping_second"]).format({"from": its["name"]}))
		return
	var from: String = canvas.loose_from
	if from == id:
		return
	var target: String = address_to(from, id)
	if target == "":
		_say(str(_words["ping_no_own" if str(its["kind"]) == "switch" else "ping_no_address"]).format({"name": its["name"]}))
		return
	canvas.loose_from = ""
	canvas.again()
	_say("")
	_set_up_try(from, tries.typed() if _is_called(tries.typed(), id) else target)
	tries.send()


## Whether some name server on the sheet says that this name is that device. Then it can stay as it was typed.
func _is_called(text: String, id: String) -> bool:
	var sim: LabSim = host.sheet()
	for server: String in sim.serves:
		var address: int = int((sim.serves[server]["names"] as Dictionary).get(text.to_lower(), -1))
		if address >= 0 and (device(id)["ports"] as Dictionary).values().any(func(port: Dictionary) -> bool: return Ip.parse(str(port["ip"])) == address):
			return true
	return false


## The address one would write to reach this device: the one on the asker's own network when it has one there, and else the first it has.
## A switch has its addresses on its VLANs and not on its sockets.
func address_to(from: String, id: String) -> String:
	var its: Dictionary = device(id)
	if its.has("public"):
		return str(_facts["internet"].get("try", "198.51.100.10"))
	var first: String = ""
	var places: Array = (its["ports"] as Dictionary).values() + (its.get("nets", []) as Array)
	if not (its.get("own", {}) as Dictionary).is_empty():
		places.append(its["own"])
	for port: Dictionary in places:
		var ip: int = Ip.parse(str(port["ip"]))
		if ip < 0:
			continue
		if first == "" or first == str((its.get("wan", {}) as Dictionary).get("ip", "")):
			first = str(port["ip"])
		for own: Dictionary in (device(from)["ports"] as Dictionary).values():
			if Ip.parse(str(own["ip"])) >= 0 and Ip.same_network(ip, Ip.parse(str(own["ip"])), Ip.parse(str(own["mask"]))):
				return str(port["ip"])
	return first


func _set_up_try(from: String, target: String) -> void:
	_forget_try()
	if _is_meeting and (_state["lab"]["places"] as Dictionary).size() > 2:
		_is_meeting = false
		helpers.put_away()
	gear.visible = false
	tries.set_up(from, host.sheet().device_name(from), target)
	_lay()
	# Nothing the message may pass lies under the paper with the answer.
	var free := Rect2(canvas.to_mm(_free_room().position), _free_room().size / canvas.zoom)
	if canvas.all_keys().any(func(key: String) -> bool: return key.begins_with("d:") and not free.encloses(canvas.area_of(key))):
		var was: Dictionary = {"zoom": canvas.zoom, "middle": canvas.to_mm(canvas.size * 0.5)}
		canvas.see_all(_free_room())
		_view_before = was.merged({"moved_to": [canvas.zoom, canvas.to_screen(Vector2.ZERO)]})


## The paper Try it is gone. The sheet lies as it did before, unless somebody has moved it since.
func _put_view_back() -> void:
	if not _view_before.is_empty() and _view_before["moved_to"] == [canvas.zoom, canvas.to_screen(Vector2.ZERO)]:
		canvas.zoom = _view_before["zoom"]
		canvas.look_at(_view_before["middle"])
		canvas.redraw()
	_view_before = {}


func _on_send(from: String, target: String, what: Dictionary) -> void:
	if from == "" or not canvas.has("d:" + thing_of(from)):
		tries.show_refused(str(_words["not_from"]))
		return
	_forget_try()
	var command: NetCommand = PingCommand.new(from, target) if str(what["kind"]) == "ping" else ConnectCommand.new(from, target, int(what["port"]), str(what["proto"]))
	var reply: Dictionary = host.submit(command)
	var result: Dictionary = reply.get("ping", reply.get("connect", {})) as Dictionary
	if result.is_empty():
		tries.show_refused(str(reply["text"]))
		return
	_show_result(result)


func _show_result(result: Dictionary) -> void:
	_stops = stops_of(result)
	_shown = result
	tries.show_result(result, _stops, LabAnswer.of(host.sheet(), result))
	if _stops.is_empty():
		tries.show_refused(str(result["plain"]) if str(result["plain"]) != "" else str(result["text"]))
		return
	_sounds.play("paper", -10.0)
	play()


## Where the message comes, in order. What is not on the sheet, such as a computer out on the internet, is shown where the line goes out.
func stops_of(result: Dictionary) -> Array:
	var out: Array = []
	var looked_up: String = LabNames.looked_up(host.sheet(), result)
	if looked_up != "":
		var asker: String = thing_of(str(result["from"]))
		out.append({"name": host.sheet().device_name(result["from"]), "what": looked_up, "ok": true, "back": false, "cable": -1, "from": "", "on": asker if canvas.has("d:" + asker) else ""})
	for way: String in ["forward", "back"]:
		var before: String = ""
		for hop: Dictionary in result[way]:
			var id: String = thing_of(str(hop["device"]))
			var stop: Dictionary = {"name": str(hop["name"]), "what": str(hop["what"]), "ok": bool(hop["ok"]), "back": way == "back", "cable": -1, "from": before}
			stop["on"] = id if canvas.has("d:" + id) else before if before != "" else str(out[-1]["on"]) if not out.is_empty() else ""
			if before != "" and stop["on"] != before:
				stop["cable"] = _cable_between(before, str(stop["on"]), str(hop["in"]))
			before = str(stop["on"])
			out.append(stop)
	return out


## The thing on the sheet that this is, or that it runs on: a machine is on its server.
func thing_of(id: String) -> String:
	if canvas.has("d:" + id):
		return id
	for box: String in _state["devices"]:
		for machine: Dictionary in (_state["devices"][box] as Dictionary).get("machines", []) as Array:
			if str(machine["id"]) == id:
				return box
	return id


func _cable_between(from: String, to: String, in_port: String) -> int:
	var port: Dictionary = (device(to)["ports"] as Dictionary).get(in_port, {}) as Dictionary
	if str(port.get("peer", "")).get_slice("/", 0) == from:
		return int(port["cable_id"])
	for other: Dictionary in (device(to)["ports"] as Dictionary).values():
		if str(other["peer"]).get_slice("/", 0) == from:
			return int(other["cable_id"])
	return -1


## From the first stop to the last by itself.
func play() -> void:
	if _stops.is_empty():
		return
	_plays = true
	_by_itself = true
	tries.show_step(0)


func _on_step(number: int) -> void:
	if number < 0 or number >= _stops.size():
		return
	if _going != null and _going.is_valid():
		_going.kill()
	# Somebody who goes on by hand, or back, wants to go through it at their own pace.
	_plays = _plays and _by_itself
	_by_itself = false
	var stop: Dictionary = _stops[number]
	canvas.trail = []
	for i: int in number:
		if int(_stops[i]["cable"]) >= 0:
			canvas.trail.append({"cable": _stops[i]["cable"], "from": _stops[i]["from"], "back": _stops[i]["back"]})
	canvas.pointed = []
	_going = create_tween()
	if int(stop["cable"]) >= 0:
		_going.tween_method(_travel.bind(stop), 0.0, 1.0, HOP).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_going.tween_callback(_arrive.bind(number))
	if _plays and number < _stops.size() - 1:
		_going.tween_interval(REST)
		_going.tween_callback(func() -> void:
			if _plays and tries.visible:
				_by_itself = true
				tries.show_step(number + 1))
	elif number == _stops.size() - 1:
		_plays = false


func _travel(share: float, stop: Dictionary) -> void:
	canvas.message = {"cable": stop["cable"], "from": stop["from"], "t": share, "back": stop["back"]}
	canvas.again()


func _arrive(number: int) -> void:
	var stop: Dictionary = _stops[number]
	if int(stop["cable"]) >= 0:
		canvas.trail.append({"cable": stop["cable"], "from": stop["from"], "back": stop["back"]})
	canvas.message = {"device": stop["on"], "stopped": not bool(stop["ok"]), "back": stop["back"]} if str(stop["on"]) != "" else {}
	if not bool(stop["ok"]):
		canvas.pointed = [stop["on"]]
	canvas.again()
	_sounds.play("flag_tick" if bool(stop["ok"]) else "pencil_line", -14.0 if bool(stop["ok"]) else -6.0)


func _forget_try() -> void:
	if _going != null and _going.is_valid():
		_going.kill()
	_stops = []
	_shown = {}
	_plays = false
	canvas.trail = []
	canvas.message = {}
	canvas.pointed = []
	canvas.again()


func show_limits() -> void:
	windows.open_note("sheet_limits")


# ---------------------------------------------------------------------------
# Everybody, and what the two of them say

func try_everybody() -> void:
	sheets.visible = false
	keys.visible = false
	_check = LabCheck.begin(host.sheet())
	if not table.visible:
		table.show_going(0.0)
		table.lay_in_middle(_papers_room())
		(table.find_child("Again", true, false) as Button).grab_focus()


## One of the pairs in the table: the same question once more, and this time the way is shown.
func look_at_pair(from: String, to: String) -> void:
	table.visible = false
	_check = null
	var address: int = LabCheck.address_of(host.sheet(), to)
	if address < 0:
		_set_up_try(from, "")
		canvas.choose(["d:" + thing_of(to)] as Array[String])
		canvas.bring_in("d:" + thing_of(to))
		tries.show_refused(str(_words["pair_no_address"]).format({"name": host.sheet().device_name(to)}))
		canvas.grab_focus()
		return
	_set_up_try(from, Ip.to_text(address))
	tries.send()


## "What do you think?" Asked again, they go on to where to look, and then to why.
func ask_helpers() -> void:
	var said: Array[Dictionary] = LabCheck.answer(host.sheet())
	_noted = {}
	for line: Dictionary in said:
		_noted[str(line["who"])] = line
	_put_down(said)


## The very first time, each of them says in one line who he is and what he can be asked.
func _meet_helpers() -> void:
	var prefs := ConfigFile.new()
	if prefs.load(prefs_path) == OK and bool(prefs.get_value("helpers", "met", false)):
		return
	_keep_pref("met", true)
	_is_meeting = true
	_met_for = 0.0
	helpers.show_lines(_words["meet"] as Array)


func _keep_pref(key: String, value: Variant) -> void:
	var kept := ConfigFile.new()
	kept.load(prefs_path)
	kept.set_value("helpers", key, value)
	kept.save(prefs_path)


func _put_down(lines: Array) -> void:
	_is_meeting = false
	helpers.show_lines(lines)
	canvas.pointed = (lines[0]["about"] as Array).duplicate() if not lines.is_empty() else []
	canvas.again()
	_sounds.play("paper", -9.0)


func _forget_notes() -> void:
	_is_meeting = false
	_noted = {}
	canvas.pointed = _pointed_by_try()
	canvas.again()


## The ring round the place where the last try stopped.
func _pointed_by_try() -> Array:
	return [_stops[-1]["on"]] if not _stops.is_empty() and tries.at_step() == _stops.size() - 1 and not bool(_stops[-1]["ok"]) else []


## After a change: a note about something that has been mended is taken away, and so is a try that would go another way now, with its ring.
func _take_back_mended() -> void:
	if tries.visible and not _shown.is_empty() and _is_other_now():
		_forget_try()
		tries.show_old(str(_words["try_old"]))
	if not helpers.is_out():
		return
	if _is_meeting:
		# They have said who they are, and the work has begun.
		if _met_for >= MEETING:
			_is_meeting = false
			helpers.put_away()
		return
	var found: Array[Dictionary] = LabCheck.findings(host.sheet())
	for who: String in _noted.keys():
		if not found.any(func(one: Dictionary) -> bool: return one["key"] == _noted[who]["key"] and one["values"] == _noted[who]["values"]):
			_noted.erase(who)
			helpers.take_back(who)
	canvas.pointed = (_noted.values()[0]["about"] as Array).duplicate() if not _noted.is_empty() else _pointed_by_try()
	canvas.again()


## Whether the same question would end in another way than the one that is shown.
func _is_other_now() -> bool:
	var now: Dictionary = host.sheet().again(_shown)
	return now.is_empty() or now["code"] != _shown["code"] or now["plain"] != _shown["plain"] or LabCheck.where(now) != LabCheck.where(_shown)


## When nothing has changed for a moment: something that worked and does not any more is said, once.
func _look_around() -> void:
	var found: Array[Dictionary] = LabCheck.findings(host.sheet(), false)
	var now: Dictionary = {}
	for one: Dictionary in found:
		now[str(one["key"])] = true
	var bad: Array = found.filter(func(one: Dictionary) -> bool: return int(one["weight"]) >= BAD)
	var news: Array = bad.filter(func(one: Dictionary) -> bool: return not _known.has(str(one["key"])))
	if _was_well and not news.is_empty() and not _quiet.button_pressed:
		var line: Dictionary = LabCheck.first_line(host.sheet(), news[0] as Dictionary)
		_noted = {str(line["who"]): news[0]}
		_put_down([line])
	if not news.is_empty():
		_was_well = false
	elif found.any(func(one: Dictionary) -> bool: return WELL.has(str(one["what"]))):
		_was_well = true
	_known = now


# ---------------------------------------------------------------------------
# Programs on servers, and name servers

func show_serve(id: String, at: Vector2) -> void:
	gear.visible = false
	serve.show_server(id, str(device(id)["name"]), device(id)["serves"] as Dictionary)
	serve.lay_at(at, _papers_room())


func _keep_serve(command: NetCommand) -> void:
	var reply: Dictionary = host.submit(command)
	if not bool(reply["ok"]):
		serve.show_problem(str(reply["text"]))
		return
	_sounds.play("pencil_write", -8.0)
	var id: String = serve.device_id
	var at: Vector2 = serve.position
	serve.put_away()
	# Ticked without a range it gives nothing to anybody, so that is asked for next.
	if command is LabServeCommand and (command as LabServeCommand).services.has(LabDhcp.SERVICE) and (device(id)["gives"] as Array).is_empty():
		show_give(id, at)


func show_give(id: String, at: Vector2) -> void:
	gear.visible = false
	give.show_device(id, device(id))
	give.lay_at(at, _papers_room())


func show_vlans(id: String, at: Vector2) -> void:
	gear.visible = false
	vlans.show_device(id, device(id))
	vlans.lay_at(at, _papers_room())


func show_ospf(id: String, at: Vector2) -> void:
	gear.visible = false
	ospf.show_device(id, device(id))
	ospf.lay_at(at, _papers_room())


func show_lists(id: String, at: Vector2) -> void:
	gear.visible = false
	lists.show_device(id, device(id))
	lists.lay_at(at, _papers_room())


func show_tree(id: String, at: Vector2) -> void:
	gear.visible = false
	tree.show_device(id, device(id))
	tree.lay_at(at, _papers_room())


func show_type(id: String) -> void:
	gear.visible = false
	type.show_device(id, _state)
	type.lay_in_middle(_papers_room())


# ---------------------------------------------------------------------------
# The sheet itself

func _begin() -> void:
	drawer.begin()
	_say("")
	_meet_helpers()
	canvas.grab_focus()


## Another sheet lies there: nothing of what was going on with the last one goes on.
func _on_put_on_bench() -> void:
	_stop_everything()
	for slip: Slip in [gear, serve, give, vlans, ospf, lists, tree, tries, table]:
		slip.visible = false
	type.forget()
	_forget_try()
	_check = null
	if not _is_meeting:
		helpers.put_away()
	_noted = {}
	_known = {}
	_was_well = false
	_copied = []
	canvas.choose([] as Array[String])
	_call_it(drawer.called)
	_on_state(host.get_state())
	_say("")
	canvas.see_all(_free_room())
	if sheets.visible:
		sheets.show_all(LabFile.all(), drawer.id)


func _call_it(called: String) -> void:
	_name.text = called
	canvas.sheet_name = called
	canvas.redraw()


func _on_sheet_named() -> void:
	_call_it(drawer.rename(_name.text))


func show_sheets() -> void:
	if sheets.visible:
		sheets.put_away()
		return
	keys.visible = false
	table.visible = false
	drawer.finish()
	sheets.marked = ""
	sheets.visible = true
	sheets.show_all(LabFile.all(), drawer.id)
	sheets.lay_at(Vector2(ShelfSlip.WIDE + EDGE * 2.0, TOP + 6.0), _papers_room())
	(sheets.find_child("New", true, false) as Button).grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and drawer != null:
		drawer.finish()


func leave_mode() -> void:
	if get_viewport().gui_get_focus_owner() == _name:
		_on_sheet_named()
	drawer.finish()
	var to: String = _came_from if _came_from != "" and _came_from != SCENE else str(ProjectSettings.get_setting("application/run/main_scene"))
	get_tree().change_scene_to_file(to)


# ---------------------------------------------------------------------------
# Keys

func _shortcut_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or windows.is_open():
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if key.ctrl_pressed or key.meta_pressed:
		match key.keycode:
			KEY_Z:
				if key.shift_pressed:
					redo()
				else:
					undo()
			KEY_Y:
				redo()
			KEY_C:
				if not key.echo:
					copy_chosen()
			KEY_V:
				if not key.echo:
					paste()
			KEY_A:
				canvas.choose(canvas.all_keys())
			_:
				return
		get_viewport().set_input_as_handled()
		return
	if key.echo:
		return
	match key.keycode:
		KEY_DELETE, KEY_BACKSPACE:
			remove_chosen()
		KEY_ESCAPE:
			_let_go()
		KEY_F2:
			if canvas.chosen.size() == 1 and not canvas.chosen[0].begins_with("c:"):
				show_gear(canvas.chosen[0], canvas.to_screen(canvas.area_of(canvas.chosen[0]).end))
				if gear._name.visible:
					gear._name.grab_focus.call_deferred()
		KEY_HOME:
			canvas.see_all(_free_room())
		KEY_E:
			try_everybody()
		KEY_H:
			ask_helpers()
		KEY_F6:
			_go_round(-1 if key.shift_pressed else 1)
		_:
			for tool: Dictionary in _words["tools"]:
				if key.keycode == OS.find_keycode_from_string(str(tool["key"])):
					take_tool(str(tool["id"]))
					get_viewport().set_input_as_handled()
			return
	get_viewport().set_input_as_handled()


## From the sheet to the papers round it, one after the other, and back to the sheet.
func _go_round(way: int) -> void:
	var places: Array[Control] = []
	for each: Control in [canvas, _top, shelf, get_node("Foot") as Control, tries, table, sheets, keys, gear, serve, give, vlans, ospf, lists, tree, type, helpers]:
		if each.visible and (each != helpers or helpers.is_out()):
			places.append(each)
	var focus: Control = get_viewport().gui_get_focus_owner()
	var at: int = 0
	for i: int in places.size():
		if focus != null and (places[i] == focus or places[i].is_ancestor_of(focus)):
			at = i
	var to: Control = places[posmod(at + way, places.size())]
	if to == canvas:
		canvas.grab_focus()
		return
	for child: Node in to.find_children("*", "Control", true, false):
		var control := child as Control
		if control.focus_mode == Control.FOCUS_ALL and control.is_visible_in_tree() and not (control is BaseButton and (control as BaseButton).disabled):
			control.grab_focus()
			return


## Esc: first the paper on top, then what the hand is doing, then the tool, then what is chosen.
func _let_go() -> void:
	if sockets.visible:
		sockets.put_away()
	elif sheets.visible:
		sheets.put_away()
	elif keys.visible:
		keys.put_away()
	elif table.visible:
		table.put_away()
	elif serve.visible:
		serve.put_away()
	elif give.visible:
		give.put_away()
	elif vlans.visible:
		vlans.put_away()
	elif ospf.visible:
		ospf.put_away()
	elif lists.visible:
		lists.put_away()
	elif tree.visible:
		tree.put_away()
	elif type.visible:
		type.put_away()
	elif gear.visible:
		gear.put_away()
	elif canvas.let_be():
		_say("")
	elif canvas.tool != SheetCanvas.Tool.HAND:
		take_tool("hand")
	elif not canvas.chosen.is_empty():
		canvas.choose([] as Array[String])
	elif tries.visible:
		tries.put_away()
	elif helpers.is_out():
		helpers.put_away()
		_forget_notes()
