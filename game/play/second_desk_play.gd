class_name SecondDeskPlay
extends GamePart
## The second place to work in our office, put together by hand: Gittan's table comes in four pieces and lies on its face until it holds together. Then it is turned over, and
## the computer, the screen and a chair go to it. The cable and the numbers are done as at every other computer. OfficePlay asks here, as it asks SpringDesk.
## Everything is worked out from the state, so that a game that is loaded in the middle looks the same. It shows, and sends commands.

const KIND := "table"
const HERE := "here"
const HIGH := 0.760
const THICK := 0.026
const BAR_AT := 0.300
const SIZE := Vector2(1.30, 0.68)
const REACH := 2.3
const CARRY := 0.36                 ## seconds from the hands to its place
const TURNS := 1.15
## Where each part belongs, seen from the middle of the underside of the top.
const FITS: Dictionary[String, Vector3] = {"top": Vector3.ZERO, "side_a": Vector3(-0.515, 0, 0), "side_b": Vector3(0.515, 0, 0), "bar": Vector3(0, BAR_AT + THICK - HIGH, 0)}
const MODELS: Dictionary[String, String] = {"top": "shop_table_top", "side_a": "shop_table_side", "side_b": "shop_table_side", "bar": "shop_table_bar", "pc": "pc_tower_b", "screen": "crt_monitor", "chair": "kitchen_chair"}
const SOUNDS: Dictionary[String, String] = {"top": "desk_leaf", "side_a": "desk_trestle", "side_b": "desk_trestle", "bar": "desk_nudge", "pc": "desk_thing", "screen": "desk_thing", "chair": "chair_stand"}
## Where the pieces wait, in the room: along the wall on the left, and the computer by the wall across from it.
const WAITS: Dictionary[String, Array] = {
	"top": [Vector3(-1.905, 0.0, -1.62), Vector3(0, 90, 0)], "side_a": [Vector3(-1.795, 0.0, -1.70), Vector3(0, 0, 0)], "side_b": [Vector3(-1.735, 0.0, -1.55), Vector3(0, 0, 0)],
	"bar": [Vector3(-1.600, 0.034, -1.62), Vector3(-90, 88, 0)], "pc": [Vector3(1.80, 0, 0.30), Vector3(0, -72, 0)], "screen": [Vector3(1.72, 0, -0.16), Vector3(0, -101, 0)],
	"chair": [Vector3(-1.10, 0, -2.42), Vector3(0, 28, 0)],
}
## Where they stand in the end, in the table's own metres: front +z, floor at 0.
const STANDS: Dictionary[String, Array] = {"pc": [Vector3(0.375, 0.0, 0.030), -4.0], "screen": [Vector3(-0.09, HIGH, -0.075), 4.0], "chair": [Vector3(-0.07, 0, 0.66), 186.0]}
const KEYBOARD := [Vector3(-0.075, HIGH, 0.215), 3.0]
## How the long ones are carried, seen from the eyes: under the right arm, with their length ahead. The others are held in front with both hands.
const UNDER_THE_ARM: Dictionary[String, Array] = {"top": [Vector3(0.50, -0.86, -0.62), Vector3(90, 0, 84)], "side_a": [Vector3(0.42, -0.42, -0.62), Vector3(0, 6, 0)], "side_b": [Vector3(0.42, -0.42, -0.62), Vector3(0, 6, 0)],
		"bar": [Vector3(0.30, -0.44, -0.52), Vector3(0, 84, 0)]}
const IN_FRONT: Dictionary[String, Vector3] = {"pc": Vector3(0, -0.62, -0.64), "screen": Vector3(0, -0.60, -0.66), "chair": Vector3(0.05, -0.98, -0.70)}
const LEAD_BLACK := Color("1b1b1d")
const LEAD_BEIGE := Color("b9b09b")

var _play: OfficePlay
var _words: Dictionary = {}
var _root: Node3D                                   ## where the table stands
var _frame: Node3D                                  ## the underside of the top, with all that is fixed to it
var _pieces: Dictionary[String, Node3D] = {}
var _spots: Dictionary[String, Interactable] = {}
var _here: Interactable
var _turn: Interactable
var _view: DeviceView
var _monitor: MonitorScreen
var _keyboard: Node3D
var _leads: Array[Node3D] = []
var _body: StaticBody3D
var _tag: Label3D
var _thing: Node3D
var _held: String = ""
var _moving: String = ""                            ## what is on its way from the hands to its place, or TURN
var _tween: Tween
var _wrap: Node3D                                   ## what holds a thing that is carried under the arm
var _swing: float = 0.0


func _init(game: GarageGame, play: OfficePlay) -> void:
	super(game)
	_play = play
	_words = GarageGame._read_data("res://data/place_prompts.json")["second_desk"]


func its() -> Dictionary:
	return GuideSpring.of(_state).get("desk", {}) as Dictionary


func _left() -> Array:
	return its()["left"] as Array


func _where() -> String:
	return SecondDesk.where(str(_play.office()["desk"]))


func _there() -> String:
	return str(SpringJob.words("desk")["there"][_where()])


func is_held() -> bool:
	return _held != ""


# ---------------------------------------------------------------------------
# Coming and going

func enter() -> void:
	leave()


func leave() -> void:
	if _tween != null:
		_tween.kill()
	if _held != "":
		_player.carrying = false
	_tween = null
	_held = ""
	_moving = ""
	_root = null
	_frame = null
	_wrap = null
	_here = null
	_turn = null
	_view = null
	_monitor = null
	_keyboard = null
	_body = null
	_tag = null
	_thing = null
	_pieces.clear()
	_spots.clear()
	_leads.clear()


func change() -> void:
	if its().is_empty() or _play.room == null or not _play.room.has_node("Desk"):
		return
	if _root == null:
		_carry_in()
	if _held != "" and not _left().has(_held):
		_let_go()
	_show()


func _carry_in() -> void:
	_root = Node3D.new()
	_root.name = "SecondDesk"
	_play.room.add_child(_root)
	_root.transform = (_play.room as OfficeRoom).place_of("Desk" + OfficeRoom.DESK_PLACES[_where()])
	_frame = Node3D.new()
	_frame.name = "Table"
	_root.add_child(_frame)
	for part: String in MODELS:
		var piece: Node3D = Node3D.new()
		piece.name = part.capitalize().replace(" ", "")
		var model: Node3D = (load("res://assets/models/%s.glb" % MODELS[part]) as PackedScene).instantiate() as Node3D
		model.name = "Model"
		piece.add_child(model)
		_frame.add_child(piece)
		_pieces[part] = piece
		if part == "bar":
			for nut: String in ["NutA", "NutB"]:
				(model.find_child(nut, true, false) as Node3D).position = (model.find_child(nut + "_At", true, false) as Node3D).position
		if part == "screen":
			_keyboard = (load("res://assets/models/keyboard.glb") as PackedScene).instantiate() as Node3D
			_keyboard.name = "Keyboard"
			piece.add_child(_keyboard)
			_keyboard.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(78.0)), Vector3(0.0, 0.085, 0.262))
		var spot := Interactable.new()
		spot.name = "Take"
		spot.kind = KIND
		spot.target = "table_" + part
		spot.radius = 0.20
		spot.reach = REACH
		piece.add_child(spot)
		spot.position = {"top": Vector3(0, 0, 0), "side_a": Vector3(0, -0.36, 0), "side_b": Vector3(0, -0.36, 0), "bar": Vector3.ZERO, "pc": Vector3(0, 0.24, 0), "screen": Vector3(0, 0.22, 0), "chair": Vector3(0, 0.45, 0)}[part]
		spot.answer_for([model] as Array[Node3D])
		_spots[part] = spot
	_here = Interactable.new()
	_here.name = "PutHere"
	_here.kind = "put"
	_here.target = KIND + "_" + HERE
	_here.radius = 0.55
	_here.reach = 2.7
	_root.add_child(_here)
	_here.rest_box = AABB(Vector3(-SIZE.x * 0.5, -0.30, -SIZE.y * 0.5), Vector3(SIZE.x, 0.60, SIZE.y))
	_here.enabled = false
	_turn = Interactable.new()
	_turn.name = "Turn"
	_turn.kind = KIND
	_turn.target = "table_turn"
	_turn.radius = 0.35
	_turn.reach = REACH
	_root.add_child(_turn)
	_turn.position = Vector3(0, 0.40, 0)
	_turn.rest_box = AABB(Vector3(-SIZE.x * 0.5, -0.38, -SIZE.y * 0.5), Vector3(SIZE.x, 0.74, SIZE.y))
	_body = StaticBody3D.new()
	_body.name = "Solid"
	_root.add_child(_body)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(SIZE.x, HIGH, SIZE.y)
	shape.position = Vector3(0, HIGH * 0.5, 0)
	shape.disabled = true
	_body.add_child(shape)


# ---------------------------------------------------------------------------
# Everything where the state says

func _show() -> void:
	var left: Array = _left()
	if _moving != SecondDesk.TURN:
		_frame.transform = _lies() if left.has(SecondDesk.TURN) else _upright()
	for part: String in _pieces:
		var spot: Interactable = _spots[part]
		spot.enabled = left.has(part) and _held == "" and _moving == "" and SecondDesk.why_not(left, part) == ""
		if part == _held or part == _moving:
			continue
		_pieces[part].global_transform = _waits(part) if left.has(part) else _home(part)
	_turn.enabled = SecondDesk.why_not(left, SecondDesk.TURN) == "" and _moving == "" and _held == ""
	_here.enabled = _held != ""
	var is_up: bool = not left.has(SecondDesk.TURN)
	(_body.get_child(0) as CollisionShape3D).set_deferred("disabled", left.has("side_a") and left.has("side_b"))
	var room := _play.room as OfficeRoom
	room.set_second_desk(_where() if is_up else "", _footprint(), HIGH)
	if not left.has("pc") and _moving != "pc":
		_plug_in_pc()
	if not left.has("screen") and _moving != "screen":
		_stand_screen()
	if _view != null and _monitor != null and _leads.is_empty():
		_lead_them()
		_monitor.set_powered(true, _moving == "")
	_show_whose()


func _footprint() -> Rect2:
	var turned: bool = _where() == "mirrors"
	var size: Vector2 = Vector2(SIZE.y, SIZE.x) if turned else SIZE
	return Rect2(Vector2(_root.position.x, _root.position.z) - size * 0.5, size)


func _upright() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, HIGH - THICK, 0))


## On its face, with its legs in the air.
func _lies() -> Transform3D:
	return _rolled(PI)


## Turned about its length and resting on whatever is lowest, as when two hands take it over an edge.
static func _rolled(angle: float) -> Transform3D:
	var turned := Basis(Vector3.RIGHT, angle)
	var low: float = INF
	for corner: Vector3 in [Vector3(0, THICK, -SIZE.y * 0.5), Vector3(0, THICK, SIZE.y * 0.5), Vector3(0, THICK - HIGH, -0.285), Vector3(0, THICK - HIGH, 0.285)] as Array[Vector3]:
		low = minf(low, (turned * corner).y)
	return Transform3D(turned, Vector3(0, -low, 0))


func _waits(part: String) -> Transform3D:
	var at: Array = WAITS[part]
	var turned := Basis.from_euler((at[1] as Vector3) * (PI / 180.0))
	var there := Transform3D(turned, at[0])
	match part:
		"top":      # on its long edge, leaning, with what one sees of a table towards the wall
			there = Transform3D(Basis(Vector3.BACK, deg_to_rad(9.0)) * Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)), at[0] + Vector3(0, SIZE.y * 0.5 + 0.002, 0))
		"side_a", "side_b":
			there = Transform3D(Basis(Vector3.BACK, deg_to_rad(8.0)), at[0] + Vector3(-0.045, HIGH - THICK - 0.001, 0))
	return _play.room.global_transform * there


func _home(part: String) -> Transform3D:
	if FITS.has(part):
		return _frame.global_transform * Transform3D(Basis.IDENTITY, FITS[part])
	return _root.global_transform * _at(STANDS[part])


static func _at(where: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(where[1]))), where[0])


## From now on it is a device like the others: a port that takes a cable, and lights that blink.
func _plug_in_pc() -> void:
	if _view != null:
		return
	_view = DeviceView.new()
	_view.name = "Pc2"
	_view.device_id = SecondDesk.PC
	_view.port_names = PackedStringArray(["eth0"])
	_view.flag_offset = Vector3(0, 0.45, 0)
	var model: Node3D = _pieces["pc"].get_node("Model") as Node3D
	model.reparent(_view, false)
	_root.add_child(_view)
	_view.transform = _at(STANDS["pc"])
	_view.add_to_group("device")
	_play.add_device(_view)


func _stand_screen() -> void:
	if _monitor != null:
		return
	_monitor = MonitorScreen.new()
	_monitor.name = "Monitor2"
	_monitor.device_id = SecondDesk.PC
	_monitor.screen_pixels = Vector2i(1280, 960)
	_monitor.border = Vector4(26, 22, 26, 44)          # a tube never fills its glass, and the frame hides the lowest of it
	_pieces["screen"].get_node("Model").reparent(_monitor, false)
	_root.add_child(_monitor)
	_monitor.transform = _at(STANDS["screen"])
	_monitor.add_to_group("monitor")
	_keyboard.reparent(_root, false)
	_keyboard.transform = _at(KEYBOARD)
	# What the room throws back at whoever sits here: the lamp is behind it, and without this the beige plastic is brown.
	var back := OmniLight3D.new()
	back.name = "FromTheRoom"
	back.light_color = Color(1.0, 0.90, 0.76)
	back.light_energy = 0.55
	back.light_specular = 0.0
	back.omni_range = 1.1
	back.omni_attenuation = 0.7
	back.shadow_enabled = false
	_monitor.add_child(back)
	back.position = Vector3(0.10, 0.42, 0.72)
	_monitor.set_powered(false, true)
	_play._take_screen(_monitor)
	if (_state["devices"] as Dictionary).has(SecondDesk.PC):
		_play.show_on_screen(SecondDesk.PC, true)
	(_monitor.get_node("UseScreen") as Interactable).answer_with([_monitor.get_node("Model"), _keyboard] as Array[Node3D], [_pieces["top"]] as Array[Node3D])


func _mark(on: Node3D, marker: String) -> Vector3:
	return _root.global_transform.affine_inverse() * (on.find_child(marker, true, false) as Node3D).global_position


## The leads that nobody asks about: over the back edge and down to the computer, and to a strip on the floor under the table.
func _lead_them() -> void:
	var strip: Node3D = (load("res://assets/models/power_strip.glb") as PackedScene).instantiate() as Node3D
	strip.name = "Strip"
	_root.add_child(strip)
	strip.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-90.0), deg_to_rad(7.0), 0)), Vector3(0.21, 0.001, -0.20))
	_leads.append(strip)
	var edge: float = -SIZE.y * 0.5 - 0.010
	var video: Vector3 = _mark(_monitor, "Cable_Vga")
	var video_in: Vector3 = _mark(_view, "Cable_Vga")
	_run("Vga", [video, video + Vector3(0, -0.010, -0.050), Vector3(-0.030, HIGH + 0.004, -0.315), Vector3(-0.020, HIGH + 0.002, edge), Vector3(0.020, 0.640, edge - 0.012), Vector3(0.220, 0.440, edge - 0.008), video_in + Vector3(0.0, 0.004, -0.060), video_in], 0.0035, LEAD_BLACK)
	var keys: Vector3 = _mark(_keyboard, "Cable_Out")
	var keys_in: Vector3 = _mark(_view, "Cable_Kbd")
	_run("Keys", [keys, keys + Vector3(0.010, -0.006, -0.040), Vector3(0.170, HIGH + 0.003, -0.030), Vector3(0.235, HIGH + 0.003, -0.220), Vector3(0.250, HIGH + 0.002, edge), Vector3(0.265, 0.660, edge - 0.012), Vector3(0.330, 0.450, edge - 0.006), keys_in + Vector3(0.0, 0.010, -0.050), keys_in], 0.0022, LEAD_BEIGE)
	var power: Vector3 = _mark(_view, "Cable_Power")
	_run("PcPower", [power, power + Vector3(-0.004, -0.006, -0.050), power + Vector3(-0.030, -0.160, -0.060), Vector3(0.210, 0.090, -0.285), Vector3(0.120, 0.070, -0.240), _mark(strip, "Socket_2") + Vector3(0, 0.030, 0), _mark(strip, "Socket_2")], 0.0034, LEAD_BLACK)
	var mains: Vector3 = _mark(_monitor, "Cable_Power")
	_run("ScreenPower", [mains, mains + Vector3(0, -0.010, -0.050), Vector3(-0.120, HIGH + 0.004, -0.312), Vector3(-0.130, HIGH + 0.002, edge), Vector3(-0.120, 0.600, edge - 0.012), Vector3(-0.040, 0.240, edge + 0.020), Vector3(0.050, 0.080, -0.245), _mark(strip, "Socket_1") + Vector3(0, 0.030, 0), _mark(strip, "Socket_1")], 0.0032, LEAD_BLACK)


func _run(called: String, points: Array[Vector3], radius: float, colour: Color) -> void:
	var run := CableRun.new()
	run.name = called
	_root.add_child(run)
	run.radius = radius
	run.colour = colour
	run.points = PackedVector3Array(points)
	_leads.append(run)


## Whoever works here has their name on a strip of tape at the edge of it, and something of their own on it.
func _show_whose() -> void:
	var who: String = str(its()["whose"])
	if who == "" or _tag != null or not SecondDesk.is_built(its()):
		return
	var tape := MeshInstance3D.new()
	tape.name = "Tape"
	tape.mesh = BoxMesh.new()
	(tape.mesh as BoxMesh).size = Vector3(0.105, 0.019, 0.0006)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("d9cfae")
	skin.roughness = 0.85
	tape.material_override = skin
	_root.add_child(tape)
	tape.position = Vector3(-0.470, HIGH - THICK * 0.5, SIZE.y * 0.5 + 0.0008)
	tape.rotation.z = deg_to_rad(-1.4)
	_tag = Label3D.new()
	_tag.name = "Name"
	_tag.text = str(Staff.info(who)["called"])
	_tag.font = _hand_font()
	_tag.font_size = 64
	_tag.pixel_size = 0.016 / 64.0
	_tag.modulate = Color("22242c")
	_tag.outline_size = 0
	_tag.shaded = true
	tape.add_child(_tag)
	_tag.position = Vector3(0, 0, 0.0006)
	if SpringChairs.BRINGS.has(who):
		_thing = (load("res://assets/models/%s.glb" % str(SpringChairs.BRINGS[who]["thing"][0])) as PackedScene).instantiate() as Node3D
		_thing.name = "Own"
		_root.add_child(_thing)
		_thing.transform = Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.480, HIGH + float(SpringChairs.BRINGS[who]["thing"][2]), 0.120))


## The one our own drawing on the clipboard is written with.
func _hand_font() -> Font:
	var paper: Label3D = _play.room.find_child("CardText", true, false) as Label3D
	return paper.font if paper != null else ThemeDB.fallback_font


# ---------------------------------------------------------------------------
# With the hands

func _take(part: String) -> void:
	_held = part
	_player.carrying = true
	var piece: Node3D = _pieces[part]
	if IN_FRONT.has(part):
		InArms.take(piece)
	else:
		_hold_under_the_arm(piece)
	_sounds.play_at("desk_small" if part != "chair" else "chair_scrape", piece.global_position, -5.0)
	_show()
	_game._steps._refresh_guide()


## A long thing is seen from the end, and one hand has it by its upper edge.
func _hold_under_the_arm(piece: Node3D) -> void:
	InArms.light(piece)
	_wrap = (load(InArms.FIST) as PackedScene).instantiate() as Node3D
	_wrap.name = "Fist"
	_play.room.add_child(_wrap)


func _let_go() -> void:
	if _held == "":
		return
	InArms.let_go(_pieces[_held])
	if _wrap != null:
		_wrap.queue_free()
		_wrap = null
	_held = ""
	_player.carrying = false


func _in_hand(part: String) -> Transform3D:
	var camera: Camera3D = _player.camera()
	var level := Basis(Vector3.UP, camera.global_basis.get_euler().y)
	if IN_FRONT.has(part):
		return Transform3D(level * Basis(Vector3.UP, PI if part == "chair" else 0.0), camera.global_position + level * IN_FRONT[part])
	var how: Array = UNDER_THE_ARM[part]
	return Transform3D(level * Basis.from_euler((how[1] as Vector3) * (PI / 180.0)), camera.global_position + level * (how[0] as Vector3))


## Where the fist is: the upper edge of what hangs under it, an arm's length ahead.
func _fist() -> Transform3D:
	var camera: Camera3D = _player.camera()
	var level := Basis(Vector3.UP, camera.global_basis.get_euler().y)
	var top: float = {"top": -0.52, "side_a": -0.42, "side_b": -0.42, "bar": -0.41}[_held]
	# The elbow is out to the side, clear of the edge of the big one.
	var out: float = {"top": 20.0, "side_a": 6.0, "side_b": 6.0, "bar": 0.0}[_held]
	return Transform3D(level * Basis(Vector3.UP, deg_to_rad(out)), camera.global_position + level * Vector3((UNDER_THE_ARM[_held][0] as Vector3).x, top, -0.50))


func put_back() -> bool:
	if _held == "":
		return _moving != ""
	var part: String = _held
	_let_go()
	_sounds.play_at(SOUNDS[part], _pieces[part].global_position, -8.0)
	_fly(part, _waits(part), "")
	_game._steps._refresh_guide()
	return true


func _put_here() -> void:
	var part: String = _held
	var reply: Dictionary = {}
	_moving = part          # what the host says next is not shown before it has come there
	reply = _host.submit(BuildTableCommand.new(part))
	if not bool(reply["ok"]):
		_moving = ""
		_hud.say(str(reply["text"]), 6.0)
		return
	if _held == part:
		_let_go()
	_fly(part, _home(part), SOUNDS[part])
	_game._save()
	_game._steps._refresh_guide()


func _fly(part: String, to: Transform3D, sound: String) -> void:
	_moving = part
	var piece: Node3D = _pieces[part]
	var from: Transform3D = piece.global_transform
	_tween = _root.create_tween()
	_tween.tween_method(func(share: float) -> void:
		var at: Transform3D = from.interpolate_with(to, share)
		at.origin.y += sin(share * PI) * 0.06
		piece.global_transform = at, 0.0, 1.0, CARRY).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if sound != "":
		_tween.tween_callback(func() -> void: _sounds.play_at(sound, to.origin, -2.0))
	if part == "bar" and sound != "":
		_tween.tween_callback(func() -> void: _sounds.play_at("screw", to.origin, -5.0))
		for nut: String in ["NutA", "NutB"]:
			_tween.parallel().tween_property(piece.find_child(nut, true, false), "rotation:x", TAU * 2.0, 0.9).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_is_there)


func _is_there() -> void:
	_moving = ""
	_tween = null
	_show()
	_keep_clear()
	_game._steps._refresh_guide()


func _turn_over() -> void:
	_moving = SecondDesk.TURN
	var reply: Dictionary = _host.submit(BuildTableCommand.new(SecondDesk.TURN))
	if not bool(reply["ok"]):
		_moving = ""
		_hud.say(str(reply["text"]), 6.0)
		return
	_sounds.play_at("chair_scrape", _root.global_position, -3.0)
	_tween = _root.create_tween()
	_tween.tween_method(func(angle: float) -> void:
		_frame.transform = _rolled(angle)
		for part: String in FITS:
			_pieces[part].global_transform = _home(part), PI, 0.0, TURNS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void: _sounds.play_at("desk_trestle", _root.global_position, -1.0))
	_tween.tween_callback(_is_there)
	_game._save()
	_game._steps._refresh_guide()


## Nobody is left standing in the middle of a table.
func _keep_clear() -> void:
	if _left().has("side_a") and _left().has("side_b"):
		return
	var at: Vector3 = _root.global_transform.affine_inverse() * _player.global_position
	if absf(at.x) < SIZE.x * 0.5 + 0.25 and absf(at.z) < SIZE.y * 0.5 + 0.25:
		_player.global_position = _root.global_transform * Vector3(clampf(at.x, -0.5, 0.5), 0.0, SIZE.y * 0.5 + 0.62)


func on_process(delta: float) -> void:
	if _held == "" or _root == null:
		return
	var piece: Node3D = _pieces[_held]
	piece.global_transform = piece.global_transform.interpolate_with(_in_hand(_held), clampf(delta * 14.0, 0.0, 1.0))
	if _wrap != null:
		_wrap.global_transform = _fist()


# ---------------------------------------------------------------------------
# What can be clicked

func prompt(target: Interactable, free_hands: String) -> Array:
	if _held != "":
		var back: String = str(_words["back"])
		return [str(_words["put"][_held]), true, back] if target == _here else [str(_words["holding"]).format({"thing": _words["carried"][_held]}), false, back]
	if target.kind != KIND:
		return []
	if target == _turn:
		return [str(_words["turn"]), free_hands == "", free_hands]
	return [str(_words["take"][target.target.trim_prefix("table_")]), free_hands == "", free_hands]


func use(target: Interactable) -> bool:
	if _held != "":
		if target == _here:
			_put_here()
		else:
			_hud.nudge_prompt()
		return true
	if target.kind != KIND:
		return false
	if target == _turn:
		_turn_over()
	else:
		_take(target.target.trim_prefix("table_"))
	return true


func card_line() -> String:
	return str(_words["card"]).format({"there": _there()}) if _held != "" else ""


func held_marks() -> Array[Dictionary]:
	return [{"text": str(_words["mark_put"]), "at": _root.global_position + Vector3(0, 0.12 if _left().has("top") else 0.86, 0), "kind": "put", "targets": [_here.target]}] as Array[Dictionary]


## As in PlacePlay._mark(): {} when it is not about this.
func mark(target: Dictionary) -> Dictionary:
	if _root == null or str(target["kind"]) != "thing" or not str(target["thing"]).begins_with("table_"):
		return {}
	if _moving != "":
		return {}
	if str(target["thing"]) == "table_turn":
		return {"text": str(_words["mark_turn"]), "at": _root.global_position + Vector3(0, 0.84, 0), "kind": KIND, "targets": ["table_turn"]}
	var part: String = str(target["thing"]).trim_prefix("table_")
	var ready: Array = Array(SecondDesk.PARTS).filter(func(one: String) -> bool: return _spots.has(one) and _spots[one].enabled)
	if not ready.has(part):
		return {}
	var around: PackedVector3Array = _game._steps._around(_pieces[part])
	var high: float = _pieces[part].global_position.y
	for point: Vector3 in around:
		high = maxf(high, point.y)
	return {"text": str(_words["mark_these" if ready.size() > 1 else "mark_take"]), "at": Vector3(_pieces[part].global_position.x, high + 0.06, _pieces[part].global_position.z), "around": around, "kind": KIND, "targets": ready.map(func(one: String) -> String: return "table_" + one)}
