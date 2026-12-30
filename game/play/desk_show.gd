class_name DeskShow
extends Node
## The desk in the premises is put together by two people. Each of them carries a trestle over and sets it down, the
## player takes one end of the door while Jocke walks backwards with the other, and then they carry in what stood in
## the car. What the player has in the hands is seen there, has its weight, and is set down with a second click.
##
## The host keeps which parts are in place, one by one, so somebody who goes out or closes the game in the middle finds
## the rest where it was, and Jocke beside it. finish() can be called at any time: then he does what is left.
##
## Everything it moves are the desk's own parts, in the room's metres. When a part is home it is exactly where
## tools/godot/build_office.gd put it.

signal finished

enum Stage { TRESTLES, LEAF, CARRY, THINGS, LAST, DONE }

const REACH := 2.8
const LEAF_HOLDS := 0.715                   ## the middle of the door is this high on the trestles
const CARRY_HIGH := 0.875                   ## and this high in their hands
const JOCKE_AWAY := 1.49                    ## from the middle of the door to his feet
const PLAYER_AWAY := 1.46
const LIFT := 1.3                           ## seconds: they take hold of it
const WAY := 5.4                            ## seconds on the way
const DOWN := 0.42                          ## his end, then the player's
const LOOKS := 1.5                          ## he sees that it is crooked
const NUDGE := 0.38
const HURRIED := 7.0
const FLIGHT := 1.05                        ## seconds from the floor to its place
const LAND := 0.80                          ## the part of it that has gone when it lands
## Where the door leans when they come in: against the counter, on its long edge.
const LEANS_AT := Vector3(1.485, 0.412, 1.08)
const LEANS := 78.0
## Which end of the desk is Jocke's, in the desk's own x: there is a wall at the other one.
const HIS_END: Dictionary[String, float] = {"window": -1.0, "mirrors": 1.0, "sink": -1.0}
## The way there: the middle of the door in x and z, and which way it points from the player to him, in degrees.
const WAYS: Dictionary[String, Array] = {
	"window": [Vector3(0.66, 1.06, 0.0), Vector3(0.10, 1.25, 45.0), Vector3(-0.48, 1.95, 91.0)],
	"mirrors": [Vector3(0.66, 1.06, 180.0), Vector3(0.15, 0.85, 206.0), Vector3(-0.78, 0.22, 196.0)],
	"sink": [Vector3(0.66, 1.06, 180.0), Vector3(0.42, -0.35, 183.0), Vector3(0.52, -1.75, 246.0)],
}
## Where the things were put down: the middle of the row, and which way it goes.
const ROWS: Dictionary[String, Array] = {
	"window": [Vector2(-0.85, 0.20), Vector2(1, 0.12), 0.0], "mirrors": [Vector2(0.48, -0.78), Vector2(-0.10, 1), 200.0], "sink": [Vector2(-0.62, -0.95), Vector2(1, -0.14), 30.0],
}
## [the parts of it, along the row, across it, turned, what it sounds like, who screws up his face]
const THINGS: Dictionary[String, Array] = {
	"pc": [["Pc"], 0.62, 0.05, -24.0, "desk_thing"],
	"monitor": [["Monitor"], 0.14, -0.10, 16.0, "desk_thing"],
	"keyboard": [["Keyboard", "Mouse"], -0.33, 0.10, -9.0, "desk_small"],
	"lamp": [["Lamp"], -0.72, -0.06, 40.0, "desk_small"],
}
## Leads that show when the things at both their ends stand there.
const LEADS: Dictionary[String, Array] = {
	"VgaCable": ["pc", "monitor"], "KeyboardCable": ["pc", "keyboard"], "MouseCable": ["pc", "keyboard"],
	"PcPower": ["pc"], "MonitorPower": ["monitor"], "LampLead": ["lamp"],
}
## How things are held: how far in front of the eyes, how far below them, and whether they are heavy.
const HOLDS: Dictionary[String, Array] = {
	"trestle_a": [0.86, 1.10, true], "trestle_b": [0.86, 1.10, true], "pc": [0.60, 0.80, true], "monitor": [0.66, 0.72, false], "keyboard": [0.56, 0.46, false], "lamp": [0.52, 0.66, false],
	"small": [0.5, 0.5, false], "chair": [0.62, 0.0, true],
}
const TAKEN_UP := 0.70                      ## seconds from the floor into the hands, for something heavy
const HIS_PACE := 1.05
const LONGEST := 6.0                        ## seconds: whatever is in his way, he does not take longer over one part
const HERE := "here"
## Where Jocke waits while the player carries: by the wall where the mirrors were, or by the window when the desk is there.
const WAITS: Dictionary[String, Vector3] = {"window": Vector3(-1.45, 0, -0.75), "mirrors": Vector3(-1.35, 0, 2.25), "sink": Vector3(-1.45, 0, -0.10)}
const KEEPS_OFF := 0.95                     ## metres: he goes round the player
## Along the door from its end, and how far down the player looks while they carry it.
const LONGEST_LAST := 18.0                  ## seconds
const LAMP_LEANS := 0.115                   ## radians
const DOOR_GRIP := 0.24
const LOOKS_DOWN := -0.40
## What Jocke does by himself: the clipboard with the mug and the lid of plugs on it, which he put on the counter when they came
## in, and at last the chair. [the parts, where each of them is until then]
const SMALL: Dictionary[String, Transform3D] = {
	"Clipboard": Transform3D(Basis(Vector3(-0.139, 0, 0.990), Vector3.UP, Vector3(-0.990, 0, -0.139)), Vector3(1.80, 0.942, 1.36)),
	"Mug": Transform3D(Basis(Vector3(0.766, 0, 0.643), Vector3.UP, Vector3(-0.643, 0, 0.766)), Vector3(1.86, 0.9465, 1.38)),
	"Plugs": Transform3D(Basis.IDENTITY, Vector3(1.73, 0.9465, 1.33)),
}
const CHAIR_AHEAD := 0.62                   ## metres from him to the chair he rolls
## Where the player stands after having said where: with both trestles, the things and the place for the desk in front. [feet, looks at]
const BEGINS: Dictionary[String, Array] = {
	"window": [Vector3(0.62, 0, -1.55), Vector3(-0.30, 0.30, 1.30)], "mirrors": [Vector3(-0.55, 0, -1.95), Vector3(-0.35, 0.30, 0.60)],
	"sink": [Vector3(-0.95, 0, 2.35), Vector3(0.15, 0.30, 0.0)],
}


## One thing on its way from the floor to its place.
class Piece:
	var id: String
	var parts: Array[Node3D] = []
	var pivot: Vector3                 ## the point it is moved by, in its own metres
	var from: Array[Transform3D] = []  ## in the room
	var spot: Interactable
	var sound: String
	var clock: float = -1.0            ## below 0 it waits
	var landed: bool = false
	var home: bool = false
	var by_hand: Vector3               ## what it passes on the way down
	var floor: Array[Transform3D] = [] ## where it stood
	var taken: float = 0.0             ## 1 when it is all the way up in somebody's hands


var stage: Stage = Stage.TRESTLES
var _play: OfficePlay
var _room: OfficeRoom
var _where: String
var _words: Dictionary
var _desk: Node3D
var _homes: Dictionary[Node3D, Transform3D] = {}   ## as built, in the parent's metres
var _pieces: Dictionary[String, Piece] = {}
var _away: Array[Node3D] = []         ## not in the room yet
var _asleep: Array[Interactable] = [] ## what cannot be used before the desk is done
var _leaf: Node3D
var _leaf_spot: Interactable
var _clock: float = 0.0
var _hurry: bool = false
var _beat: Dictionary[String, bool] = {}
var _led_from: Vector3
var _yaw_was: float = 0.0
var _jocke_from: Transform3D
var _chair_from: Transform3D
var _growing: Dictionary[CableRun, float] = {}
var _whole: Dictionary[CableRun, PackedVector3Array] = {}
var _lamp_clock: float = -1.0
var _step_at: float = 0.0
var _in_hand: Piece                   ## what the player carries
var _here: Interactable               ## the place for it
var _swing: float = 0.0               ## it follows the player round a little late
var _pace: float = 0.0
var _steps: float = 0.0
var _hands: DeskHands                 ## the player's own
var _own: Dictionary[String, Piece] = {}   ## what nobody asks the player for: Jocke brings it
var _jobs: Array[String] = ["small", "chair"]
var _his: Piece                       ## what Jocke carries, or goes to fetch
var _his_part: int = 0
var _his_clock: float = 0.0


## In the dark, when the host has said yes and the room shows a finished desk.
## `left` is what is not in place yet, in OfficeStep.DESK_PARTS.
func begin(play: OfficePlay, where: String, words: Dictionary, left: Array) -> void:
	_play = play
	_room = play.room as OfficeRoom
	_where = where
	_words = words
	_desk = _room.get_node("Desk") as Node3D
	for node: Node in _desk.find_children("*", "", true, false):
		if node is Interactable and (node as Interactable).enabled:
			(node as Interactable).enabled = false
			_asleep.append(node as Interactable)
	var top: Node3D = _desk.get_node("Top") as Node3D
	_leaf = top.find_child("Leaf", true, false) as Node3D
	# The trestles: one stands where he let go of it, one lies on its side.
	_add_piece("trestle_a", [top.find_child("TrestleA", true, false) as Node3D], Vector3(-0.70, 0, 0), "desk_trestle", [Transform3D(Basis(Vector3.UP, deg_to_rad(34.0)), Vector3(-0.30, 0, 1.02))])
	_add_piece("trestle_b", [top.find_child("TrestleB", true, false) as Node3D], Vector3(0.715, 0, 0), "desk_trestle",
			[Transform3D(Basis(Vector3.UP, deg_to_rad(-52.0)) * Basis(Vector3.BACK, deg_to_rad(-103.0)), Vector3(0.12, 0.226, -0.10))])
	var row: Array = ROWS[where]
	var along: Vector2 = (row[1] as Vector2).normalized()
	for id: String in THINGS:
		var entry: Array = THINGS[id]
		var parts: Array[Node3D] = []
		var from: Array[Transform3D] = []
		for part: String in entry[0]:
			var node: Node3D = _desk.get_node(part) as Node3D
			parts.append(node)
			var at: Vector2 = (row[0] as Vector2) + along * float(entry[1]) + along.orthogonal() * float(entry[2])
			var on_the_floor := Transform3D(Basis(Vector3.UP, deg_to_rad(float(row[2]) + float(entry[3]))), Vector3(at.x, 0.0, at.y))
			if part == "Mouse":
				on_the_floor = on_the_floor * Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.10, 0.026, 0.02))  # on the keys
			elif part == "Lamp":
				on_the_floor = on_the_floor * _lying(node)
			from.append(on_the_floor)
		_add_piece(id, parts, Vector3.ZERO, str(entry[4]), from)
	_remember(_leaf)
	_leaf_spot = _new_spot("leaf", _leaf, Vector3(0, LEAF_HOLDS, 0), 0.46)
	_leaf_spot.enabled = false
	_leaf_spot.answer_for([_leaf])
	_here = Interactable.new()
	_here.name = "PutHere"
	_here.kind = "piece"
	_here.target = HERE
	_here.radius = 0.42
	_here.reach = REACH
	_here.enabled = false
	_room.add_child(_here)
	_hands = DeskHands.new()
	_hands.name = "OwnHands"
	_hands.visible = false
	_room.add_child(_hands)
	_put(_leaf, _leaning(), Vector3(0, LEAF_HOLDS, 0))
	_away.append(_desk.get_node("Strip") as Node3D)
	for part: String in LEADS:
		_away.append(_desk.get_node(part) as Node3D)
	for kind: String in ["Plug", "Run"]:
		_away.append(_room.get_node("Runs/" + kind + OfficeRoom.DESK_PLACES[where]) as Node3D)
	_already_there(left)
	(_desk.get_node("Monitor") as MonitorScreen).set_powered(_beat.has("wakes"), true)
	(_desk.get_node("Pc") as DeviceView).set_plugged_in(_pieces["pc"].landed)
	_chair_from = Transform3D(Basis(Vector3.UP, deg_to_rad(74.0)), Vector3(-1.24, 0, -2.02))
	var small: Array[Node3D] = []
	var stood: Array[Transform3D] = []
	for part: String in SMALL:
		small.append(_desk.get_node(part) as Node3D)
		stood.append(SMALL[part])
	_add_own("small", small, "desk_small", stood)
	var chair: Node3D = _room.get_node("Firm/Chair") as Node3D
	_add_own("chair", [chair] as Array[Node3D], "chair_stand", [_chair_from] as Array[Transform3D])
	_homes[chair] = _room.chair_at_desk()
	_room.set_desk_solid(false)
	var he: Node3D = _play.jocke()
	if he != null:
		he.transform = _waiting()
		_step_out_of(he.position)
	apply()


## What was put in place before the player went out stands there from the beginning, with its leads in.
func _already_there(left: Array) -> void:
	for piece: Piece in _pieces.values():
		if not left.has(piece.id):
			piece.landed = true
			piece.spot.enabled = false
			_bring_home(piece)
	if not left.has("leaf"):
		stage = Stage.THINGS
		_leaf.transform = _homes[_leaf]
		for node: Node in [_desk.get_node("Strip"), _room.get_node("Runs/Plug" + OfficeRoom.DESK_PLACES[_where]), _room.get_node("Runs/Run" + OfficeRoom.DESK_PLACES[_where])]:
			_away.erase(node as Node3D)
			(node as Node3D).visible = true
	elif not left.has("trestle_a") and not left.has("trestle_b"):
		stage = Stage.LEAF
		_leaf_spot.enabled = true
	for lead: String in LEADS:
		if (LEADS[lead] as Array).all(func(end: String) -> bool: return _pieces[end].landed):
			_away.erase(_desk.get_node(lead) as Node3D)
			(_desk.get_node(lead) as Node3D).visible = true
	if _pieces["pc"].landed and _pieces["monitor"].landed:
		_beat["wakes"] = true


## What the state changed in the room is hidden again, as long as it has not been carried in.
func apply() -> void:
	if stage == Stage.DONE:
		return
	for node: Node3D in _away:
		node.visible = false
	(_desk.get_node("DeskLight") as OmniLight3D).visible = _pieces["lamp"].landed and _lamp_clock < 0.0 and _room.desk_lamp
	_show_own()
	_room.set_desk_solid(stage >= Stage.THINGS)
	(_room.get_node("Solid/Chair") as CollisionShape3D).disabled = not _own["chair"].home


func _remember(node: Node3D) -> void:
	_homes[node] = node.transform


## An arm lamp does not stand by itself: it lies on its side, on the shade and the clamp.
func _lying(lamp: Node3D) -> Transform3D:
	var side := Basis(Vector3.BACK, PI * 0.5)
	var body := lamp.find_child("ArmLamp", true, false) as MeshInstance3D
	var points: PackedVector3Array = body.mesh.get_faces()
	# The shade is wider than the clamp, so it leans a little toward the clamp.
	var toward: Vector3 = side * Vector3(0, 0.24, 0.45)
	var leans: Basis = Basis(Vector3.UP.cross(toward).normalized(), -LAMP_LEANS) * side
	var low: float = INF
	for point: Vector3 in points:
		low = minf(low, (leans * point).y)
	return Transform3D(leans, Vector3(0, -low, 0))


func _add_own(id: String, parts: Array[Node3D], sound: String, from: Array[Transform3D]) -> void:
	var piece := Piece.new()
	piece.id = id
	piece.parts = parts
	piece.pivot = Vector3.ZERO
	piece.from = from
	piece.floor = from.duplicate()
	piece.sound = sound
	_own[id] = piece
	for i: int in parts.size():
		_remember(parts[i])
		_put(parts[i], from[i], piece.pivot)


## The room puts them where they are in the end. Until Jocke has brought them they are where they were.
func _show_own() -> void:
	for piece: Piece in _own.values():
		if piece.home:
			_bring_home(piece)
		elif piece != _his and piece.clock < 0.0:
			for i: int in piece.parts.size():
				_put(piece.parts[i], piece.floor[i], piece.pivot)


func _new_spot(id: String, on: Node3D, at: Vector3, radius: float) -> Interactable:
	var spot := Interactable.new()
	spot.name = "Take"
	spot.kind = "piece"
	spot.target = id
	spot.radius = radius
	spot.reach = REACH
	spot.position = at
	on.add_child(spot)
	return spot


func _add_piece(id: String, parts: Array[Node3D], pivot: Vector3, sound: String, from: Array[Transform3D]) -> void:
	var piece := Piece.new()
	piece.id = id
	piece.parts = parts
	piece.pivot = pivot
	piece.from = from
	piece.floor = from.duplicate()
	piece.sound = sound
	var trestle: bool = id.begins_with("trestle")
	var high: float = 0.38 if trestle else {"pc": 0.22, "monitor": 0.22, "keyboard": 0.02, "lamp": 0.16}[id]
	piece.spot = _new_spot(id, parts[0], pivot + Vector3(0, high, 0), 0.30 if trestle else 0.21)
	_pieces[id] = piece
	for i: int in parts.size():
		_remember(parts[i])
		_put(parts[i], from[i], pivot)
	piece.spot.answer_for(parts)


## Put a part so that its pivot is there, in the room's metres.
func _put(node: Node3D, there: Transform3D, pivot: Vector3) -> void:
	node.transform = _parent_of(node).affine_inverse() * there * Transform3D(Basis.IDENTITY, -pivot)


## The parent of a part, seen from the room.
func _parent_of(node: Node3D) -> Transform3D:
	return _room.global_transform.affine_inverse() * (node.get_parent() as Node3D).global_transform


func _home_of(node: Node3D, pivot: Vector3) -> Transform3D:
	return _parent_of(node) * _homes[node] * Transform3D(Basis.IDENTITY, pivot)


# ---------------------------------------------------------------------------
# What the player does

func is_on() -> bool:
	return stage != Stage.DONE


## What the card says, and what Jocke says when he is asked again.
func card() -> Dictionary:
	var key: String = {Stage.TRESTLES: "trestles", Stage.LEAF: "leaf", Stage.CARRY: "carry"}.get(stage, "things")
	if _in_hand != null:
		key = "trestle_down" if _is_trestle(_in_hand) else "thing_down"
	elif stage == Stage.TRESTLES and _his != null and not (_pieces["trestle_a"].spot.enabled or _pieces["trestle_b"].spot.enabled):
		key = "his_trestle"
	if key == "things":
		return _card_of_things()
	return {"task": str(_words["task"]), "where": str(_words["where_" + key]), "say": str(_words["ask_" + key])}


## Only what still is on the floor. What Jocke has in his hands is nothing for the player any more.
func _card_of_things() -> Dictionary:
	var left: Array[String] = []
	for id: String in THINGS:
		if _pieces[id].spot.enabled:
			left.append(str(_words["the_" + id]))
	if left.is_empty():
		return {"task": str(_words["task"]), "where": str(_words["where_last"]), "say": str(_words["ask_last"])}
	var all: String = left[0] if left.size() == 1 else ", ".join(left.slice(0, -1)) + " and " + left[-1]
	var key: String = "things" if left.size() > 1 and not _beat.has("he_took") else "things_left"
	return {"task": str(_words["task"]), "where": str(_words["where_" + key]).format({"things": all}), "say": str(_words["ask_" + key]).format({"things": all.left(1).to_upper() + all.substr(1)})}


## [what a click does, whether it does it, why not].
func prompt(id: String, free_hands: String) -> Array:
	if id == HERE:
		return [_say_to("put_"), true, ""]
	if _in_hand != null:
		return [_say_to("first_"), false, ""]
	if not _can_take(id):
		return [str(_words["not_yet_leaf" if stage == Stage.LEAF else "not_yet"]), false, ""]
	return [str(_words["take_" + ("trestle" if id.begins_with("trestle") else id)]), free_hands == "", free_hands]


func _say_to(what: String) -> String:
	return str(_words[what + ("trestle" if _is_trestle(_in_hand) else _in_hand.id)])


func _is_trestle(piece: Piece) -> bool:
	return piece.id.begins_with("trestle")


func _can_take(id: String) -> bool:
	if id == "leaf":
		return stage == Stage.LEAF
	if _pieces[id] == _his:
		return false
	return stage == (Stage.TRESTLES if id.begins_with("trestle") else Stage.THINGS)


func is_carrying() -> bool:
	return _in_hand != null


func blocked() -> String:
	return _say_to("first_")


func marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _in_hand != null:
		return [{"text": str(_words["mark_here"]), "at": _here.global_position + Vector3(0, 0.10 if _is_trestle(_in_hand) else 0.0, 0), "kind": "piece", "targets": [HERE]}]
	for piece: Piece in _pieces.values():
		if piece.spot.enabled and _can_take(piece.id):
			out.append(_mark(piece.id, piece.spot))
	if _leaf_spot != null and _leaf_spot.enabled:
		out.append(_mark("leaf", _leaf_spot))
	return out


func _mark(id: String, spot: Interactable) -> Dictionary:
	return {"text": str(_words["mark_" + ("trestle" if id.begins_with("trestle") else id)]), "at": spot.global_position + Vector3(0, 0.24, 0), "kind": "piece", "targets": [id]}


func use(id: String) -> void:
	if id == "leaf":
		if _can_take(id) and _in_hand == null:
			_take_the_door()
		return
	if id == HERE:
		if _in_hand != null:
			_set_it_down(_in_hand)
			_empty_hands()
			_play._game._steps._refresh_guide()
		return
	if _in_hand != null or not _can_take(id):
		_play._hud.nudge_prompt()
		return
	var piece: Piece = _pieces[id]
	_in_hand = piece
	piece.spot.enabled = false
	piece.taken = 0.0
	_swing = _play._player.looks().x
	_play._player.carrying = true
	_play._player.heavy = bool(HOLDS[id][2])
	_here.position = _home_of(piece.parts[0], piece.pivot).origin + Vector3(0, 0.40 if _is_trestle(piece) else 0.05, 0)
	# The tag says where on the desk, but anywhere on it will do.
	var counts: Array[Node3D] = []
	if not _is_trestle(piece):
		counts.append(_leaf)
	_here.answer_with(counts, [] as Array[Node3D])
	_here.enabled = true
	_sound_of_taking(piece)
	_grip(piece)
	if _his == null:
		_send_him(id)
	_play._game._steps._refresh_guide()


func _sound_of_taking(piece: Piece) -> void:
	var heavy: bool = bool(HOLDS[piece.id][2])
	_play._sounds.play_at("desk_nudge" if heavy else "cable_take", _room.to_global(piece.from[0].origin), -9.0 if heavy else -6.0)


## Out of the hands, over its place and down.
func _set_it_down(piece: Piece) -> void:
	piece.taken = 1.0
	piece.clock = 0.0
	for i: int in piece.parts.size():
		piece.from[i] = _parent_of(piece.parts[i]) * piece.parts[i].transform * Transform3D(Basis.IDENTITY, piece.pivot)
	if _own.has(piece.id):
		piece.by_hand = piece.from[0].origin
		return
	piece.by_hand = piece.from[0].origin.lerp(_home_of(piece.parts[0], piece.pivot).origin, 0.65) + Vector3(0, 0.10, 0)
	_is_in_place(piece.id)


## The host writes it down, and the game is saved: this is not done over again.
func _is_in_place(part: String) -> void:
	var reply: Dictionary = _play._host.submit(BuildDeskCommand.new(part))
	if bool(reply["ok"]):
		_play._game._save()


func _empty_hands() -> void:
	_in_hand = null
	_hands.leave()
	_here.enabled = false
	_play._player.carrying = false
	_play._player.heavy = false


## The right button: back on the floor where it stood.
func put_back() -> bool:
	if _in_hand == null:
		return false
	var piece: Piece = _in_hand
	_empty_hands()
	for i: int in piece.parts.size():
		piece.from[i] = piece.floor[i]
		_put(piece.parts[i], piece.floor[i], piece.pivot)
	piece.spot.enabled = true
	_play._sounds.play_at("desk_small", _room.to_global(piece.floor[0].origin), -5.0)
	_play._game._steps._refresh_guide()
	return true


## The mouse again while something is on its way: it is there at once. Esc: all of it is.
func _input(event: InputEvent) -> void:
	if not is_on() or _play._game._open_sheet != null or _play._game._day_busy or _play._game._mode != GarageGame.Mode.WALK or not _play._hud.visible:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE and Engine.get_process_frames() != _play._game._sheet_closed_frame:
		get_viewport().set_input_as_handled()
		finish()
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if stage == Stage.CARRY:
		if _clock > 0.3:
			_hurry = true
		get_viewport().set_input_as_handled()
		return
	for piece: Piece in _pieces.values():
		if piece.clock > 0.15 and not piece.home:
			piece.clock = maxf(piece.clock, FLIGHT * LAND)


func _process(delta: float) -> void:
	if not is_on() or _room == null or not is_instance_valid(_room):
		return
	for piece: Piece in _pieces.values() + _own.values():
		if piece.clock >= 0.0 and not piece.home:
			_fly(piece, delta)
	if _in_hand != null:
		_hold(delta)
	if _his == null and _his_part in [0, 5]:
		_next_job()
	if _his != null or _his_part > 0:
		_he_works(delta)
	_grow(delta)
	_flicker(delta)
	if stage == Stage.CARRY:
		_carry(delta)
	elif stage == Stage.LAST:
		_last(delta)


# ---------------------------------------------------------------------------
# In the hands

## Up from the floor, and then in front of the player: it swings a little late, and goes up and down with the steps.
func _hold(delta: float) -> void:
	var player: Player = _play._player
	var eye: Vector3 = player.camera().global_position
	var how: Array = HOLDS[_in_hand.id]
	var heavy: bool = bool(how[2])
	_in_hand.taken = minf(_in_hand.taken + delta / (TAKEN_UP if heavy else TAKEN_UP * 0.65), 1.0)
	_swing = lerp_angle(_swing, player.looks().x, 1.0 - exp(-delta * (5.5 if heavy else 9.0)))
	var fast: float = Vector2(player.velocity.x, player.velocity.z).length()
	_pace = lerpf(_pace, clampf(fast / 0.9, 0.0, 1.0), 1.0 - exp(-delta * 6.0))
	_steps += fast * delta
	var level := Basis(Vector3.UP, _swing)
	var lag: float = angle_difference(_swing, player.looks().x)
	var held := Transform3D(level * Basis(Vector3.BACK, clampf(lag * 0.25, -0.12, 0.12) + sin(_steps * 4.6) * 0.012 * _pace) * Basis(Vector3.RIGHT, -0.07 if heavy else -0.03),
			eye + level * Vector3(sin(_steps * 2.3) * 0.012 * _pace, -float(how[1]) - absf(sin(_steps * 4.6)) * (0.026 if heavy else 0.012) * _pace, -float(how[0])))
	_carry_along(_in_hand, _room.global_transform.affine_inverse() * held)
	_hands.follow(held, smoothstep(0.45, 1.0, _in_hand.taken), player.camera())


## How the hands go round it. Its size is taken as it is held: straight in front of the player.
func _grip(piece: Piece) -> void:
	if _is_trestle(piece):
		var top: float = 0.695  # as high as its beam is, in make_office.py
		_hands.hold_with(DeskHands.BEAM, [Transform3D(Basis.IDENTITY, Vector3(0.19, top, 0)), Transform3D(Basis.IDENTITY, Vector3(-0.19, top, 0))])
		return
	if piece.id == "lamp":
		# One hand round the lower arm of it, with the thumb up.
		_hands.hold_with(DeskHands.POLE, [Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.0, 0.17, 0.04))])
		return
	var size := AABB()
	for i: int in piece.parts.size():
		var own: AABB = Transform3D(_as_held(piece), Vector3.ZERO) * (piece.floor[0].affine_inverse() * piece.floor[i]) * InArms._size_of(piece.parts[i])
		size = own if i == 0 else size.merge(own)
	_hands.hold_between(size)


## Turned as it will stand on the desk for whoever sits there, but quite straight. A trestle is carried crosswise, with
## its beam in both hands.
func _as_held(piece: Piece) -> Basis:
	var turned: Basis = _desk.transform.basis.inverse() * _home_of(piece.parts[0], piece.pivot).basis
	return Basis(Vector3.UP, snappedf(turned.get_euler().y, PI * 0.5) + (PI * 0.5 if _is_trestle(piece) else 0.0))


## The piece where the hands are.
func _carry_along(piece: Piece, hands: Transform3D) -> void:
	var u: float = piece.taken
	# It does not come off the floor at once. Then it comes quickly, and settles.
	var on: float = smoothstep(0.0, 1.0, clampf((u - 0.12) / 0.88, 0.0, 1.0))
	var first := Transform3D(hands.basis * _as_held(piece), hands.origin)
	for i: int in piece.parts.size():
		var there: Transform3D = first * (piece.floor[0].affine_inverse() * piece.floor[i])
		var now: Transform3D = piece.from[i].interpolate_with(there, on)
		if piece.id != "chair":
			now.origin.y -= sin(u * PI) * 0.03
		_put(piece.parts[i], now, piece.pivot)


## While the player has one thing, Jocke takes another: the other trestle, or the screen.
func _send_him(id: String) -> void:
	if _play.jocke() == null:
		return
	var other: String = ""
	if id.begins_with("trestle"):
		other = "trestle_b" if id == "trestle_a" else "trestle_a"
	elif not _beat.has("he_took"):
		other = "monitor" if id != "monitor" else "pc"
	if other == "" or _pieces[other].home or not _pieces[other].spot.enabled or _pieces[other].clock >= 0.0:
		return
	if not id.begins_with("trestle"):
		_beat["he_took"] = true
	_his = _pieces[other]
	_his.spot.enabled = false
	_his.taken = 0.0
	_his_part = 1
	_his_clock = 0.0
	_at_work(true)
	_he_says("say_mine_trestle" if id.begins_with("trestle") else "say_mine_" + other)


## What nobody else thinks of: first the small things from the counter, and the chair when one of the four is left
## on the floor, so that nobody has to wait for him.
## Not before he has taken his share of the four: that is what he waits for, and he has only two hands.
func _next_job() -> void:
	if _jobs.is_empty() or _play.jocke() == null or not stage in [Stage.THINGS, Stage.LAST] or (stage == Stage.THINGS and not _beat.has("he_took")):
		return
	if _jobs[0] == "chair" and THINGS.keys().filter(func(id: String) -> bool: return _pieces[id].spot.enabled).size() > 1:
		return
	_his = _own[_jobs.pop_front()]
	_his.taken = 0.0
	_his_part = 1
	_his_clock = 0.0
	_at_work(true)


## He goes to it, takes it up, goes to the desk with it, sets it down, and goes back to his end.
func _he_works(delta: float) -> void:
	var he: Node3D = _play.jocke()
	if he == null or stage == Stage.CARRY:
		_his_part = 0
		return
	_his_clock += delta
	match _his_part:
		1:
			var lies: Vector3 = _his.floor[0].origin * Vector3(1, 0, 1)
			var from: Vector3 = he.position - lies
			from.y = 0.0
			if _his_clock > 0.45 and (_he_goes(he, lies + from.normalized() * (CHAIR_AHEAD if _his.id == "chair" else 0.55), lies, delta) or _his_clock > LONGEST):
				_next_part()
				if he.has_method("set_carrying"):
					he.call("set_carrying", true, 0.80)
				_sound_of_taking(_his)
		2:
			_his.taken = minf(_his.taken + delta / 0.8, 1.0)
			_in_his_hands(he)
			if _his.taken >= 1.0:
				_next_part()
		3:
			var home: Vector3 = _desk.transform.affine_inverse() * _home_of(_his.parts[0], _his.pivot).origin
			var there: bool = _he_goes(he, _desk.transform * Vector3(home.x, 0, home.z + CHAIR_AHEAD if _his.id == "chair" else 0.82), _desk.transform * Vector3(home.x, 0, 0), delta)
			_in_his_hands(he)
			if there or _his_clock > LONGEST:
				_next_part()
				_set_it_down(_his)
		4:
			if _his_clock > FLIGHT * LAND:
				if he.has_method("set_carrying"):
					he.call("set_carrying", false)
				if _his == null or _his.home:
					_his = null
					_next_part()
		5:
			var place: Transform3D = _waiting()
			if _he_goes(he, place.origin, place.origin + place.basis.z, delta) or _his_clock > LONGEST:
				_his_part = 0
				_at_work(false)


func _at_work(on: bool) -> void:
	if _play.jocke() != null and "at_work" in _play.jocke():
		_play.jocke().set("at_work", on)


func _next_part() -> void:
	_his_part += 1
	_his_clock = 0.0


func _in_his_hands(he: Node3D) -> void:
	var trestle: bool = _is_trestle(_his)
	var chair: bool = _his.id == "chair"
	var high: float = 0.0 if chair else (0.14 if trestle else 0.78)
	var step: float = sin(_his_clock * 6.0) * 0.010 if _his_part == 3 and not chair else 0.0
	_carry_along(_his, he.transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, high + step, CHAIR_AHEAD if chair else (0.60 if trestle else 0.52))))


## Where he stands when there is nothing for him to do: by the end of the door that he will take, and after that out of the way.
func _waiting() -> Transform3D:
	if stage < Stage.CARRY:
		return _his_place(_way_at(0.0))
	var at: Vector3 = WAITS[_where]
	var to: Vector3 = _desk.transform.origin - at
	return Transform3D(Basis(Vector3.UP, atan2(to.x, to.z)), at)


## Nobody walks through anybody: he goes round the player, and stands still when the player is where he wants to be.
static func round_somebody(from: Vector3, step: Vector3, to: Vector3, own: Vector3) -> Vector3:
	own.y = from.y
	if (from + step).distance_to(own) >= minf(KEEPS_OFF, from.distance_to(own)):
		return step
	if to.distance_to(own) < KEEPS_OFF:
		return Vector3.ZERO
	var aside: Vector3 = (own - from).cross(Vector3.UP).normalized()
	if aside.dot(step) < 0.0 or (absf(aside.dot(step.normalized())) < 0.05 and aside.dot(-from) < 0.0):
		aside = -aside
	return aside * step.length()


## One step nearer. True when he is there and has turned to what he looks at.
func _he_goes(he: Node3D, to: Vector3, facing: Vector3, delta: float) -> bool:
	var way: Vector3 = to - he.position
	way.y = 0.0
	var look: Vector3 = way if way.length() > 0.25 else facing - he.position
	he.rotation.y = lerp_angle(he.rotation.y, atan2(look.x, look.z), 1.0 - exp(-delta * 7.0))
	if way.length() > 0.03:
		var step: Vector3 = round_somebody(he.position, way.normalized() * minf(HIS_PACE * minf(1.0, 0.35 + way.length() * 1.5) * delta, way.length()), to,
				_room.to_local(_play._player.global_position))
		if step == Vector3.ZERO:
			return false
		he.position += step
		_step_at += delta
		if _step_at > 0.52:
			_step_at = 0.0
			_play._sounds.play_at("step", he.global_position, -7.0)
		return false
	return absf(angle_difference(he.rotation.y, atan2(look.x, look.z))) < 0.12


# ---------------------------------------------------------------------------
# One thing

## Out of the hands, over its place and down on it. It lands, comes up a little and lies.
func _fly(piece: Piece, delta: float) -> void:
	piece.clock += delta
	var part: float = clampf(piece.clock / FLIGHT, 0.0, 1.0)
	var trestle: bool = piece.id.begins_with("trestle")
	var drop: float = 0.10
	for i: int in piece.parts.size():
		var home: Transform3D = _home_of(piece.parts[i], piece.pivot)
		var from: Transform3D = piece.from[i]
		if part >= LAND and not piece.landed and i == 0:
			piece.landed = true
			_play._sounds.play_at(piece.sound, _room.to_global(home.origin), -1.0)
			_when_landed(piece.id)
		var now := Transform3D.IDENTITY
		if piece.id == "chair":
			now = from.interpolate_with(home, 1.0 - pow(1.0 - part, 3.0))  # it rolls the last bit
		elif part < LAND:
			var on: float = part / LAND
			var over: Vector3 = home.origin + Vector3(0, drop, 0)
			var hand: Vector3 = piece.by_hand + (from.origin - piece.from[0].origin)
			hand.y = maxf(hand.y, home.origin.y + 0.12)
			# Heavy at first, quick over the floor, and let down at the end.
			var u: float = smoothstep(0.0, 1.0, on)
			var fall: float = clampf((on - 0.82) / 0.18, 0.0, 1.0)
			now.origin = from.origin.bezier_interpolate(from.origin + Vector3(0, 0.06, 0), hand, over, u) - Vector3(0, drop * fall * fall, 0)
			now.basis = Basis(from.basis.get_rotation_quaternion().slerp(home.basis.get_rotation_quaternion(), smoothstep(0.05, 0.9, on)))
			now.basis = now.basis * Basis(Vector3.RIGHT, sin(on * PI) * (0.10 if trestle else 0.16)) * Basis(Vector3.BACK, 0.045 * smoothstep(0.7, 1.0, on))
		else:
			var after: float = (part - LAND) / (1.0 - LAND)
			var up: float = absf(sin(after * PI * 1.5)) * pow(1.0 - after, 2.0)
			now = Transform3D(home.basis * Basis(Vector3.BACK, 0.045 * pow(1.0 - after, 2.0) * cos(after * 9.0)), home.origin + Vector3(0, 0.020 * up, 0))
		_put(piece.parts[i], now, piece.pivot)
	if part >= 1.0:
		_bring_home(piece)
		_go_on()


func _bring_home(piece: Piece) -> void:
	piece.home = true
	piece.clock = FLIGHT
	for node: Node3D in piece.parts:
		node.transform = _homes[node]


func _when_landed(id: String) -> void:
	if not THINGS.has(id):
		return
	var plugged: bool = false
	for lead: String in LEADS:
		var ends: Array = LEADS[lead]
		if ends.has(id) and ends.all(func(end: String) -> bool: return _pieces[end].landed):
			_show_lead(_desk.get_node(lead) as CableRun)
			plugged = true
	if id == "pc":
		(_desk.get_node("Pc") as DeviceView).set_plugged_in(true)
	if plugged:
		_play._sounds.play_at("plug_strip_in", (_desk.get_node("Strip") as Node3D).global_position, -5.0)
	if id == "lamp":
		_lamp_clock = 0.0
	if _pieces["pc"].landed and _pieces["monitor"].landed and not _beat.has("wakes"):
		_beat["wakes"] = true
		(_desk.get_node("Monitor") as MonitorScreen).set_powered(true)
	if id == "pc":
		_he_says("say_pc")


## A lead runs out from one end to the other.
func _show_lead(lead: CableRun) -> void:
	_away.erase(lead)
	_whole[lead] = lead.points
	_growing[lead] = 0.0
	lead.visible = true


func _grow(delta: float) -> void:
	for lead: CableRun in _growing.keys():
		_growing[lead] += delta / 0.45
		var all: PackedVector3Array = _whole[lead]
		if _growing[lead] >= 1.0:
			lead.points = all
			_growing.erase(lead)
			continue
		var reach: float = float(all.size() - 1) * smoothstep(0.0, 1.0, _growing[lead])
		var out: PackedVector3Array = all.slice(0, floori(reach) + 1)
		out.append(all[floori(reach)].lerp(all[mini(floori(reach) + 1, all.size() - 1)], fposmod(reach, 1.0)) + Vector3(0, 0.0001, 0))
		lead.points = out


## It is an old lamp, and does not begin at once.
func _flicker(delta: float) -> void:
	if _lamp_clock < 0.0:
		return
	var before: float = _lamp_clock
	_lamp_clock += delta
	var lit: bool = false
	for span: Vector2 in [Vector2(0.42, 0.49), Vector2(0.61, 0.66), Vector2(0.88, 9.0)] as Array[Vector2]:
		lit = lit or (_lamp_clock >= span.x and _lamp_clock < span.y)
	if before < 0.40 and _lamp_clock >= 0.40:
		_play._sounds.play_at("bed_lamp_click", (_desk.get_node("Lamp") as Node3D).global_position, -4.0)
	(_desk.get_node("DeskLight") as OmniLight3D).visible = lit
	if _lamp_clock > 1.0:
		_lamp_clock = -1.0


## Whether it is somebody else's turn.
func _go_on() -> void:
	if stage == Stage.TRESTLES and _pieces["trestle_a"].home and _pieces["trestle_b"].home:
		stage = Stage.LEAF
		_leaf_spot.enabled = true
		_he_says("say_leaf")
	elif stage == Stage.THINGS and THINGS.keys().all(func(id: String) -> bool: return _pieces[id].home):
		stage = Stage.LAST
		_clock = 0.0
	_play._game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# The door between them

func _leaning() -> Transform3D:
	var yaw: float = _leaf_yaw((WAYS[_where][0] as Vector3).z)
	return Transform3D(Basis(Vector3.BACK, deg_to_rad(LEANS)) * Basis(Vector3.UP, yaw), LEANS_AT)


## Which way the door is turned when it points `degrees` from the player to him.
func _leaf_yaw(degrees: float) -> float:
	var end: float = HIS_END[_where]
	return atan2(-end * cos(deg_to_rad(degrees)), end * sin(deg_to_rad(degrees)))


## The middle of the door and its direction, `u` from 0 to 1 on the way: x, z, degrees.
func _way_at(u: float) -> Vector3:
	var points: Array = (WAYS[_where] as Array).duplicate()
	var home: Transform3D = _home_of(_leaf, Vector3(0, LEAF_HOLDS, 0))
	var his: Vector3 = home.basis.x * HIS_END[_where]
	var last: float = rad_to_deg(atan2(his.x, his.z))
	var before: float = (points[-1] as Vector3).z
	points.append(Vector3(home.origin.x, home.origin.z, before + wrapf(last - before, -180.0, 180.0)))
	var at: float = clampf(u, 0.0, 1.0) * float(points.size() - 1)
	var i: int = mini(floori(at), points.size() - 2)
	var a: Vector3 = points[i]
	var b: Vector3 = points[i + 1]
	return a.cubic_interpolate(b, points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], at - float(i))


func _toward_him(way: Vector3) -> Vector3:
	return Vector3(sin(deg_to_rad(way.z)), 0, cos(deg_to_rad(way.z)))


func _his_place(way: Vector3) -> Transform3D:
	var to: Vector3 = _toward_him(way)
	var at: Vector3 = Vector3(way.x, 0, way.y) + to * JOCKE_AWAY
	return Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), Vector3(clampf(at.x, -1.66, 1.66), 0, clampf(at.z, -2.98, 2.90)))


## Where the player's feet are. At the end the wall is in the way at that end, so they go round to the front of the desk.
func _own_place(u: float) -> Vector3:
	var way: Vector3 = _way_at(u)
	var at: Vector3 = Vector3(way.x, 0, way.y) - _toward_him(way) * PLAYER_AWAY
	at = Vector3(clampf(at.x, -1.70, 1.62), 0, clampf(at.z, -2.90, 2.95))
	var front: Vector3 = _desk.transform * Vector3(-HIS_END[_where] * 0.62, 0, 1.18)
	return at.lerp(front, smoothstep(0.62, 0.97, u))


func _take_the_door() -> void:
	stage = Stage.CARRY
	_clock = 0.0
	_hurry = false
	_his_part = 0
	_at_work(false)
	_leaf_spot.enabled = false
	var game: GarageGame = _play._game
	game._steps._refresh_guide()
	game._lifting = true
	game._marks.visible = false
	_play._player.can_walk = false
	_led_from = _room.to_local(_play._player.global_position)
	_yaw_was = _play._player.looks().x
	_hands.hold_with(DeskHands.EDGE, [Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.40, -0.02, -DOOR_GRIP)), Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.40, -0.02, -DOOR_GRIP))])
	var he: Node3D = _play.jocke()
	if he != null:
		_jocke_from = he.transform
		if he.has_method("set_carrying"):
			he.call("set_carrying", true, CARRY_HIGH)


func _once(what: String, from: float) -> bool:
	if _clock < from or _beat.has(what):
		return false
	_beat[what] = true
	return true


func _carry(delta: float) -> void:
	_clock += delta * (HURRIED if _hurry else 1.0)
	var on_the_way: float = clampf((_clock - LIFT) / WAY, 0.0, 1.0)
	# They start slowly, and slow down again before the trestles.
	var u: float = on_the_way * on_the_way * (3.0 - 2.0 * on_the_way) * 0.6 + on_the_way * 0.4
	var way: Vector3 = _way_at(u)
	var taken: float = smoothstep(0.15, 1.0, _clock / LIFT)
	var stepping: float = sin(PI * clampf(on_the_way * 1.02, 0.0, 1.0))
	var held := Transform3D(Basis(Vector3.UP, _leaf_yaw(way.z)), Vector3(way.x, CARRY_HIGH, way.y))
	# Two people of different height who do not walk in step.
	held.origin.y += (sin(_clock * 5.6) * 0.010 + sin(_clock * 4.3 + 1.0) * 0.006) * stepping
	held.basis = held.basis * Basis(Vector3.BACK, (0.016 + 0.010 * sin(_clock * 4.9)) * HIS_END[_where] * stepping) * Basis(Vector3.RIGHT, 0.012 * sin(_clock * 3.7) * stepping)
	var leaf: Transform3D = held
	if taken < 1.0:
		leaf = _leaning().interpolate_with(held, taken)
		leaf.origin.x -= 0.16 * sin(taken * PI)
	leaf = _set_down(leaf)
	_put(_leaf, leaf, Vector3(0, LEAF_HOLDS, 0))
	_hold_the_door(leaf, taken)

	var he: Node3D = _play.jocke()
	if he != null and _clock < LIFT + WAY + DOWN * 2.0 + LOOKS:
		var there: Transform3D = _his_place(way)
		he.transform = there if taken >= 1.0 else Transform3D(Basis(_jocke_from.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), taken)), _jocke_from.origin.lerp(there.origin, taken))

	# The player is led by the door, and can look about.
	var player: Player = _play._player
	var own: Vector3 = _led_from.lerp(_own_place(u), taken)
	own.y = _led_from.y
	var wanted: float = deg_to_rad(way.z + 180.0)
	var more: float = 0.0
	var tip: float = 0.0
	if taken < 1.0:
		var left: float = maxf(LIFT - _clock, 0.02)
		more = angle_difference(player.looks().x, wanted) * minf(delta * (HURRIED if _hurry else 1.0) / left, 1.0)
		tip = (LOOKS_DOWN - player.looks().y) * minf(delta * 3.0, 1.0)
	else:
		more = angle_difference(_yaw_was, wanted) * (1.0 - smoothstep(0.62, 0.97, u))
		if u > 0.62:
			# Round to the front: what is looked at is the desk.
			var to: Vector3 = _home_of(_leaf, Vector3(HIS_END[_where] * 0.25, LEAF_HOLDS, 0)).origin - own
			more += angle_difference(player.looks().x, atan2(-to.x, -to.z)) * minf(delta * 3.0 * (HURRIED if _hurry else 1.0), 1.0)
			tip = (-0.42 - player.looks().y) * minf(delta * 2.0, 1.0)
	_yaw_was = wanted
	player.led(_room.to_global(own), more, tip)
	_step_at += delta
	if on_the_way > 0.02 and on_the_way < 0.98 and _step_at > (0.52 if not _hurry else 0.16):
		_step_at = 0.0
		_play._sounds.play("step", -9.0)
	if _once("walks", LIFT + 0.9):
		_he_says("say_carry")
	if _clock >= LIFT + WAY + DOWN * 2.0 + LOOKS + NUDGE + 0.45:
		_the_door_lies()


## The hands are at the player's end, one on each side of it, until it lies.
func _hold_the_door(leaf: Transform3D, taken: float) -> void:
	if _clock > LIFT + WAY + DOWN * 2.0:
		_hands.leave()
		return
	var away: Vector3 = leaf.basis.x * HIS_END[_where]
	var frame := Transform3D(Basis(away.cross(leaf.basis.y), leaf.basis.y, -away).orthonormalized(), leaf.origin - away * 1.02)
	_hands.follow(_room.global_transform * frame, smoothstep(0.5, 1.0, taken), _play._player.camera())


## His end comes down first, then the other. Then he sees that it is crooked.
func _set_down(leaf: Transform3D) -> Transform3D:
	var since: float = _clock - LIFT - WAY
	if since <= 0.0:
		return leaf
	var end: float = HIS_END[_where]
	var home: Transform3D = _home_of(_leaf, Vector3(0, LEAF_HOLDS, 0))
	var crooked := Transform3D(home.basis * Basis(Vector3.UP, deg_to_rad(-4.2 * end)), home.origin + home.basis * Vector3(0.028 * end, 0, 0.035))
	var his: float = pow(clampf(since / DOWN, 0.0, 1.0), 2.0)
	var own: float = pow(clampf((since - DOWN) / DOWN, 0.0, 1.0), 2.0)
	var gone: float = (his + own) * 0.5
	var out: Transform3D = leaf.interpolate_with(crooked, clampf(since / DOWN, 0.0, 1.0))
	out.origin = Vector3(out.origin.x, lerpf(CARRY_HIGH, crooked.origin.y, gone), out.origin.z)
	out.basis = out.basis * Basis(Vector3.BACK, (own - his) * end * (CARRY_HIGH - LEAF_HOLDS) * 0.5)
	if _once("his_end", LIFT + WAY + DOWN):
		_play._sounds.play_at("desk_leaf", _room.to_global(home.origin), 0.0)
	if _once("own_end", LIFT + WAY + DOWN * 2.0):
		_play._sounds.play_at("desk_trestle", _room.to_global(home.origin), -2.0)
	if _once("crooked", LIFT + WAY + DOWN * 2.0 + 0.25):
		_he_says("say_crooked")
		if _play.jocke() != null and _play.jocke().has_method("set_carrying"):
			_play.jocke().call("set_carrying", false)
	var pushed: float = (since - DOWN * 2.0 - LOOKS) / NUDGE
	if pushed <= 0.0:
		return out
	if _once("nudge", 0.0):
		_play._sounds.play_at("desk_nudge", _room.to_global(home.origin), 0.0)
		if _play.jocke() != null and _play.jocke().has_method("shove"):
			_play.jocke().call("shove")
	# It sticks, gives way, and goes a hair too far.
	var t: float = clampf(pushed, 0.0, 1.0)
	var part: float = 1.0 - pow(1.0 - t, 3.0) + 0.10 * sin(t * PI) * t
	return crooked.interpolate_with(home, part)


func _the_door_lies() -> void:
	_leaf.transform = _homes[_leaf]
	stage = Stage.THINGS
	_let_go()
	_is_in_place("leaf")
	# He gets the strip under it into the wall himself.
	for node: Node3D in [_desk.get_node("Strip") as Node3D, _room.get_node("Runs/Plug" + OfficeRoom.DESK_PLACES[_where]) as Node3D]:
		_away.erase(node)
		node.visible = true
	_show_lead(_room.get_node("Runs/Run" + OfficeRoom.DESK_PLACES[_where]) as CableRun)
	_play._sounds.play_at("plug_strip_in", (_room.get_node("Runs/Plug" + OfficeRoom.DESK_PLACES[_where]) as Node3D).global_position, -2.0)
	# He goes and stands out of the way of whoever carries.
	_his_part = 5
	_his_clock = 0.0
	_at_work(true)
	_he_says("say_things")
	apply()
	_play._game._steps._refresh_guide()


## The player has the hands free and walks by themself.
func _let_go() -> void:
	_play._game._lifting = false
	_play._player.can_walk = true


## Jocke goes from the end of the desk to where he sees the screen, and turns to the player there.
func _he_steps_aside() -> void:
	var he: Node3D = _play.jocke()
	if he == null:
		return
	var to: Transform3D = _play._beside_desk()
	var from: Vector3 = he.position
	var way: Vector3 = to.origin - from
	var seconds: float = maxf(way.length() / 0.75, 0.3)
	var walk: Tween = he.create_tween()
	walk.tween_method(func(yaw: float) -> void: he.rotation.y = yaw, he.rotation.y, he.rotation.y + angle_difference(he.rotation.y, atan2(way.x, way.z)), 0.55).set_trans(Tween.TRANS_SINE)
	walk.tween_property(he, "position", to.origin, seconds).set_trans(Tween.TRANS_SINE)
	var end: float = to.basis.get_euler().y
	walk.tween_method(func(part: float) -> void: he.rotation.y = lerp_angle(atan2(way.x, way.z), end, part), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)


# ---------------------------------------------------------------------------
# The end of it

## Nothing is left on the floor. It is done when Jocke has brought what he brings, or when that takes too long.
func _last(delta: float) -> void:
	_clock += delta
	if (_jobs.is_empty() and _own.values().all(func(piece: Piece) -> bool: return piece.home)) or _play.jocke() == null or _clock > LONGEST_LAST:
		finish()


## The player goes out. What is on its way to its place gets there, and the rest stays where it stood.
func stop() -> void:
	if _in_hand != null:
		_empty_hands()
	if stage == Stage.CARRY:
		_let_go()
	stage = Stage.DONE
	_hands.queue_free()
	(_desk.get_node("Pc") as DeviceView).set_plugged_in(true)
	# What he was saying was said in there.
	_play._hud.clear_speech()
	_play._game._line_ready_at = _play._now()
	_play._game._line_ends_at = _play._now()


## The desk stands there as if it always had. Whatever was going on is over.
func finish() -> void:
	if stage == Stage.DONE:
		return
	var carried: bool = stage == Stage.CARRY
	if _in_hand != null:
		_empty_hands()
	_his = null
	_his_part = 0
	_at_work(false)
	var cut_short: bool = stage != Stage.LAST
	stage = Stage.DONE
	if _room != null and is_instance_valid(_room) and _room.is_inside_tree():
		for node: Node3D in _homes:
			node.transform = _homes[node]
		for lead: CableRun in _growing:
			lead.points = _whole[lead]
		for node: Node3D in _away:
			node.visible = true
		for piece: Piece in _pieces.values():
			piece.spot.queue_free()
		_leaf_spot.queue_free()
		_here.queue_free()
		_hands.queue_free()
		(_desk.get_node("Pc") as DeviceView).set_plugged_in(true)
		for spot: Interactable in _asleep:
			if is_instance_valid(spot):
				spot.enabled = true
		(_desk.get_node("Monitor") as MonitorScreen).set_powered(true, _beat.has("wakes"))
		_room.set_desk_solid(true)
		_room.show_all()
		var he: Node3D = _play.jocke()
		if he != null and he.has_method("set_carrying"):
			he.call("set_carrying", false)
			_he_steps_aside()
	if carried:
		_let_go()
	if not (_play.office()["desk_left"] as Array).is_empty():
		_is_in_place(BuildDeskCommand.ALL)
	if cut_short:
		# What he was saying was about something that is done now.
		_play._game._line_ready_at = _play._now()
		_play._game._line_ends_at = _play._now()
	finished.emit()


## In the player's way he would stand on their feet.
func _step_out_of(at: Vector3) -> void:
	var player: Player = _play._player
	var own: Vector3 = _room.to_local(player.global_position)
	if Vector2(own.x - at.x, own.z - at.z).length() < 0.8:
		player.global_position = _room.to_global(Vector3(0.15, own.y, 1.9))


## A line of his in the middle of it, said at once: it is about what is in his hands.
func _he_says(key: String) -> void:
	var text: String = str(_words[key])
	var seconds: float = Hud.reading_time(text)
	_play._hud.speak(str(SiteTalk.at("jocke/name")), text, seconds)
	_play.jocke_speaks(seconds)
	_play._game._line_ready_at = maxf(_play._game._line_ready_at, _play._now() + seconds)
	_play._game._line_ends_at = maxf(_play._game._line_ends_at, _play._now() + seconds)


func say_back() -> void:
	_he_says("say_back")


func say_first() -> void:
	_he_says("say_trestles")
