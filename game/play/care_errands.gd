class_name CareErrands
extends GamePart
## The evenings of the clinic's autumn away from the clinic: the router's log, printed on forty-one pages through the garage, and the red pen,
## and the yellow box in the saw house. What the school's rooms ask for is here too.
## Desk opens the paper as it opens the garage's other things. It shows the state and sends commands.

const PAPER_MODEL := "res://assets/models/log_paper.glb"
const PRINT := "res://game/materials/shaders/fan_fold.gdshader"
const THING := "log"
const SCHOOL_BOX := "s_box"
## On the inside of the computer room's door, over Agneta's own note, and under the words on the cabinet. Neither hangs straight.
const SIGN_AT := Transform3D(Basis(Vector3(0.9985, 0.0540, 0), Vector3(-0.0540, 0.9985, 0), Vector3(0, 0, 1)), Vector3(0.452, 1.43, 0.0230))
const LABEL_AT := Transform3D(Basis(Vector3(0.9998, -0.0200, 0), Vector3(0.0200, 0.9998, 0), Vector3(0, 0, 1)), Vector3(0.075, -0.034, 0.0005))
## Where it can be picked up: on the bench, along the floor, and where the rest lies in a heap. The first one is what the mark points at.
const SPOTS: Array[Array] = [[Vector3(-0.135, 0.93, -2.50), 0.13], [Vector3(-0.09, 0.03, -1.75), 0.20], [Vector3(0.10, 0.03, -0.70), 0.24], [Vector3(-0.10, 0.03, 0.55), 0.24], [Vector3(-0.12, 0.10, 1.80), 0.22]]

var _sheet: LogSheet
var _paper: Node3D
var _was_there: bool = false
var _updates: UpdateWindow            ## the yellow box on the computer in the saw house
var _sat: bool = false
var updates: FixPlay                  ## the October update: the garage's computers, the list in our office, and the paper somebody takes along


func build() -> void:
	_sheet = LogSheet.new()
	_sheet.mark_requested.connect(_on_mark)
	_sheet.note_requested.connect(_game._desk._open_note)
	_sheet.turned.connect(func() -> void: _sounds.play("paper", -14.0))
	_game._places.add_sheet(_sheet, true)
	updates = FixPlay.new(_game, null)
	updates.build_sheets()
	_game._router5_sheet.connect("log_requested", func() -> void: show_log())


func _care() -> Dictionary:
	return _firm().get("care", {}) as Dictionary


## It is printed when the evening comes. Once it has been read it is folded up, and the router's page leads to it.
func has_log() -> bool:
	return Care.STAGES.find(str(_care().get("stage", ""))) >= Care.STAGES.find(Care.LOG)


func _lies_there() -> bool:
	return has_log() and int((_care()["done"] as Dictionary).get(Care.LOG, _firm()["day"])) == int(_firm()["day"])


func on_state() -> void:
	updates.change({})
	var there: bool = _lies_there()
	if there and _paper == null:
		_lay_out()
	if _paper != null and there != _was_there:
		_paper.visible = there
		for spot: Node in _paper.find_children("Use*", "", true, false):
			(spot as Interactable).enabled = there
		_was_there = there
	if _sheet.is_open:
		_sheet.show_log(_state)
		_put_card_on_it()


## The page is where the step is done, so what the card says about reading it stays beside it.
func _put_card_on_it() -> void:
	if Guide.step(_state) == "log_read":
		_sheet.set_meta("card", str(GuideCare.texts(_state, "log_read")["where"]))
	else:
		_sheet.remove_meta("card")


func _lay_out() -> void:
	_paper = (load(PAPER_MODEL) as PackedScene).instantiate() as Node3D
	_paper.name = "LogPaper"
	_game.get_node("Firm").add_child(_paper)
	_paper.global_transform = Transform3D.IDENTITY
	var print_on := ShaderMaterial.new()
	print_on.shader = load(PRINT) as Shader
	(_paper.find_child("Print", true, false) as MeshInstance3D).material_override = print_on
	for i: int in SPOTS.size():
		var spot := Interactable.new()
		spot.name = "Use%d" % (i + 1)
		spot.kind = "thing"
		spot.target = THING
		spot.radius = float(SPOTS[i][1])
		spot.reach = 2.6
		spot.priority = 2
		_paper.add_child(spot)
		spot.position = SPOTS[i][0] as Vector3
	_things[THING] = _paper.get_node("Use1")


func show_log() -> void:
	_put_card_on_it()
	_sheet.show_log(_state)
	_game._desk._show_sheet(_sheet)


# ---------------------------------------------------------------------------
# The three papers

## MillPlay asks for these. The yellow box is there from the day the paper hangs until the update is in and the computer restarted.
func enter_mill() -> void:
	show_mill()


func leave_mill() -> void:
	if _updates != null and is_instance_valid(_updates):
		_updates.detach()
	_updates = null
	_sat = false


func show_mill() -> void:
	if not _firm().has("care"):
		return
	var there: bool = bool(_care()["yellow_box"])
	if _updates == null:
		if not there:
			return
		_updates = UpdateWindow.attach(_game._monitors[_saw()].screen)
		_updates.install_requested.connect(_on_install)
		_updates.restart_requested.connect(_on_restart)
		_updates.moment_changed.connect(_game._steps._refresh_guide, CONNECT_DEFERRED)
		_updates.why_requested.connect(func(way: Dictionary) -> void:
			_game._last_ping = way
			_game._traces._note_trace(_saw())
			_game._desk._open_trace())
	_updates.show_state(there, bool(_state["devices"][_saw()].get("restart", false)))


## Whoever clicked it away finds it there again the next time they sit down.
func in_the_mill() -> void:
	var sits: bool = _game._seated_at == _saw()
	if sits and not _sat and _updates != null:
		_updates.come_back()
	_sat = sits


static func _saw() -> String:
	return str(Care.value("updates")["machine"])


func _on_install() -> void:
	_updates.show_result(_host.submit(InstallUpdateCommand.new(_saw())))
	_game._steps._refresh_guide()


## Black for a moment, as when anything is restarted, and the last order can be read.
func _on_restart() -> void:
	var reply: Dictionary = _host.submit(RestartPcCommand.new(_saw()))
	if not bool(reply["ok"]):
		_updates.show_result(reply)
		return
	var monitor: MonitorScreen = _game._monitors[_saw()]
	monitor.is_restarting = true
	monitor.set_powered(false)
	_game._steps._refresh_guide()
	await _game.get_tree().create_timer(1.6).timeout
	if is_instance_valid(monitor):
		monitor.is_restarting = false
		monitor.set_powered(true)
	_game._steps._refresh_guide()


## Tomas's paper has the button for this, and shows it while can_ring_tomas() is true. Whoever opens that paper puts it away first.
func can_ring_tomas() -> bool:
	return CareLines.can_ring_tomas(_state)


func ring_tomas() -> void:
	if not can_ring_tomas() or _game._places.talks.is_on():
		return
	_sounds.play("phone_pick_up", -4.0)
	_game._on_phone = true
	_game._places.talks.begin_far(CareLines.TOMAS, str(CareLines.words()["phone_tomas"]["who"]))


# ---------------------------------------------------------------------------
# The school. SchoolPlay asks for these.

## What a router's page has been renamed to by the pupil, or "". It is gone when the paper is done.
func called(router_id: String) -> String:
	var prank: Dictionary = _care().get("school", {}) as Dictionary
	var where: String = str(prank.get("router", ""))
	return str(prank.get("title", "")) if router_id == (where if where != "" else SCHOOL_BOX) else ""


func _is_agnetas_evening() -> bool:
	return CareLines.is_on(_state) and not ((_care()["school"]) as Dictionary).is_empty()


## The sign that somebody has put up, and the label with the box's address, which is how it began. `room` is the school's scene.
func enter_school(room: Node3D) -> void:
	if not _is_agnetas_evening():
		return
	var door: Node3D = room.get_node_or_null("Room/Door") as Node3D
	if door != null and door.get_node_or_null("PrisonSign") == null:
		_put_up_sign(door, "PrisonSign", "MATTE-\nFÄNGELSE", SIGN_AT, Vector2(0.21, 0.148), 0.036, Color("e8e6da"))
	var rack: Node = room.get_node_or_null("Cabinet/Rack")
	var top: Node3D = rack.find_child("Label_Top", true, false) as Node3D if rack != null else null
	var box: Dictionary = _state["devices"][SCHOOL_BOX]
	if top != null and top.get_node_or_null("BoxAddress") == null:
		_put_up_sign(top, "BoxAddress", str((box.get("lan", {}) as Dictionary).get("ip", "")), LABEL_AT, Vector2(0.108, 0.018), 0.0115, Color("efece0"))


func _put_up_sign(on: Node3D, sign_name: String, text: String, at: Transform3D, paper: Vector2, high: float, colour: Color) -> void:
	var sheet := MeshInstance3D.new()
	sheet.name = sign_name
	var mesh := BoxMesh.new()
	mesh.size = Vector3(paper.x, paper.y, 0.0006)
	sheet.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.92
	sheet.material_override = material
	on.add_child(sheet)
	sheet.transform = at
	var words := Label3D.new()
	words.font = PaperTheme.spaced_hand(true, 6)
	words.font_size = 96
	words.pixel_size = high / 96.0
	words.modulate = Color("1b1d25")
	words.outline_size = 0
	words.shaded = true
	words.double_sided = false
	words.text = text
	sheet.add_child(words)
	words.position.z = 0.0007


## What Agneta says when somebody comes in, or "" for what she always says.
func agneta_hello() -> String:
	return str(CareLines.words()["agneta"]["prison"]["hello"]) if _is_agnetas_evening() and not (_care()["done"] as Dictionary).has(Care.PAPERS) and str(CareLines.opening(_state, "agneta", "").get("topic", "")) == Care.PAPERS + "_first" else ""


## How she begins when she is talked to, and what can be said to her then, for begin_lines(). [] is for what she always says.
func agneta_says() -> Array:
	var found: Dictionary = CareLines.opening(_state, "agneta", "")
	if found.is_empty():
		# She has said what she had to say, and can still be asked.
		return CareLines.words()["agneta"]["rest"]["again"] as Array if str(_care().get("stage", "")) == Care.REST and not agneta_lines().is_empty() else []
	_game._places.talks._note_heard("agneta", str(found["topic"]))
	return found["lines"]


func agneta_lines() -> Array[Dictionary]:
	return CareLines.choices(_state, "agneta")


# ---------------------------------------------------------------------------
# The red pen

func _on_mark(line_id: String) -> void:
	var reply: Dictionary = _host.submit(MarkLogCommand.new(line_id))
	# The answer stands on the slip, so nothing he has said stands above it as well.
	_hud.clear_speech()
	_game._line_shown_at = -INF
	_game._line_ends_at = minf(_game._line_ends_at, _now())
	_sheet.show_result(reply)
	if bool(reply["ok"]) and bool(reply.get("on", false)):
		_sounds.play("pen_ring", -6.0)
