class_name ConsolePlay
extends GamePart
## The second-hand switch on the counter in our office, and what the hands do with it: its plug, the flat blue cable to the computer on the desk, the
## small button on its front, and what is typed in the window on the screen. OfficePlay asks here, as it asks LampPlay.
## Everything is worked out from the state, so that a game that is loaded looks the same. It shows, and sends commands.

const KIND := "k24"
const PLUG := "k24_plug"                 ## the three that GuideConsole names, and what else can be clicked
const CABLE := "blue_cable"
const BUTTON := "k24_button"
const BOX := "k24_box"
const SOCKET_END := "console_end"
const PC := GuideConsole.PC
const HOLD_FOR := 3.0                    ## seconds the button is held in
const ARM := 2.0                         ## metres from the eyes to the button, no further while it is held

## Its front looks at the door. The rubber mat of the till lies under one side of it, so it leans a little.
const AT := Vector3(1.85, 0.9483, 1.34)
const TURNED := -3.4
const LEANS := -2.2
const LID := 0.0474
const THERMOS := Vector3(2.022, 0.94, 1.618)
## The socket the till had, on the wall behind the counter.
const TILL_SOCKET := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(2.1, 1.130, 1.205))
const PLUG_FROM_WALL := 0.0102
## The plug on its lid while it is out: on its edge, with the lead away over the back.
const PLUG_ON_LID := Vector3(0.095, LID + 0.0186, -0.050)
const PLUG_TURNED := 17.0
const PLUG_GOES := 0.42                  ## seconds from the one to the other
const LEAD := Color("17181a")
const LEAD_THICK := 0.0036
## The cable while nobody uses it: wound up beside the switch, with the end that is taken nearest to the room.
const COIL := Vector3(1.702, 0.9412, 1.035)
const COIL_TURNED := 12.0
const LOOSE_END := Vector3(1.668, 0.9492, 0.928)
const LOOSE_TURNED := 33.0
## In use: along behind the switch, and over the edge of the counter.
const OVER_THE_EDGE: PackedVector3Array = [Vector3(1.772, 0.9425, 1.092), Vector3(1.716, 0.9422, 1.052), Vector3(1.655, 0.9422, 1.036), Vector3(1.606, 0.9432, 1.030)]
## From the socket of the screen to the one beside it on the back of the computer. Both stand on end.
const BESIDE_THE_SCREEN := 0.019

var _play: OfficePlay
var _words: Dictionary = {}
var _here: Node3D                        ## all of it, or null when it is not in the room
var _k24: K24View
var _plug: Node3D
var _lead: CableRun
var _lead_from: Node3D
var _plug_spot: Interactable
var _wall_spot: Interactable
var _plug_moves: Tween
var _coil: Node3D
var _cable: FlatCableView
var _cable_spot: Interactable
var _is_held: bool = false               ## the loose end is in the hand
var _hand: DeskHands
var _hand_on: float = 0.0
var _pressed: float = -1.0               ## how long the button has been held in, or below 0
var _pressed_at: int = 0                 ## when it went in. Whoever counts to three does it by a real clock, also when the picture is slow
var _started: Dictionary = {}            ## when the switch began the last time, as it is shown
var _is_in: bool = false                 ## whether the plug is shown in the wall
var _cable_shown: String = "?"
var _was_used: bool = false              ## something has happened in the window that the card may care about


func _init(game: GarageGame, play: OfficePlay) -> void:
	super(game)
	_play = play
	_words = GarageGame._read_data("res://data/place_prompts.json")["console"]


func _box() -> Dictionary:
	return GuideConsole.box(_state)


func _screen() -> PcScreen:
	return (_game._monitors[PC] as MonitorScreen).screen


## The loose end is in the hand, or a finger is on the button.
func has_hands_full() -> bool:
	return _is_held or _pressed >= 0.0


# ---------------------------------------------------------------------------
# Coming and going

func enter() -> void:
	_forget()
	var screen: PcScreen = _screen()
	screen.terminal_commands_wanted.connect(_on_commands)
	screen.terminal_used.connect(func() -> void: _was_used = true)
	if Console.is_open():
		_place("till_socket", _play.room, "TillSocket", TILL_SOCKET)
	if _is_wanted():
		_build()


func leave() -> void:
	_forget()


func _forget() -> void:
	_here = null
	_k24 = null
	_is_held = false
	_pressed = -1.0
	_hand = null
	_plug_moves = null
	_cable_shown = "?"
	_was_used = false


## It is ours, it has been carried in, and nothing else has the counter.
func _is_wanted() -> bool:
	return Console.is_open() and bool(_box().get("present", false)) and _play.room != null


func _counter_is_free() -> bool:
	return (_play.room as OfficeRoom).start_lamp_at != "counter" and not bool((_state["devices"][WalkIn.PC] as Dictionary)["present"])


func change(before: Dictionary) -> void:
	if not _is_wanted():
		return
	var is_new: bool = before.is_empty() or _here == null
	if _here == null:
		_build()
	var at_once: bool = is_new or _game._day_busy
	_here.visible = _counter_is_free()
	if not _here.visible and _is_held:
		put_back()
	if _here.visible:
		(_play.room.get_node("Salon/LookTill") as Interactable).enabled = false  # it stands on what would be looked at
	var its: Dictionary = _box()
	_show_plug(bool(its["plugged"]), at_once)
	var again: bool = its["started"] != _started and not is_new
	_started = (its["started"] as Dictionary).duplicate()
	var was_on: bool = _k24.is_powered()
	_k24.set_powered(bool(its["powered"]), at_once)
	if again and was_on and bool(its["powered"]) and not at_once:
		_k24.restart()
	_show_cable(str(its["console_to"]), at_once)


## The computer on the desk has its state. The program comes with the cable, and goes with it.
func show_on_screen(screen: PcScreen) -> void:
	screen.set_terminal(_state, PC)


# ---------------------------------------------------------------------------
# What stands there

func _place(model: String, parent: Node3D, called: String, at: Transform3D) -> Node3D:
	var thing: Node3D = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate() as Node3D
	thing.name = called
	parent.add_child(thing)
	thing.transform = at
	return thing


func _spot(parent: Node3D, target: String, at: Vector3, radius: float, reach: float) -> Interactable:
	var spot := Interactable.new()
	spot.name = "Use" + target.to_pascal_case()
	spot.kind = KIND
	spot.target = target
	spot.radius = radius
	spot.reach = reach
	parent.add_child(spot)
	spot.position = at
	return spot


static func _marker(model: Node3D, called: String) -> Transform3D:
	return (model.find_child(called, true, false) as Node3D).global_transform.orthonormalized()


func _build() -> void:
	var room: Node3D = _play.room
	_here = Node3D.new()
	_here.name = "Console"
	room.add_child(_here)
	(room.get_node("Firm/Thermos") as Node3D).position = THERMOS
	_k24 = K24View.new()
	_k24.name = "K24"
	_k24.device_id = Auction.K24
	for port: int in range(1, 25):
		_k24.port_names.append(str(port))
	_k24.flag_offset = Vector3(0, 0.12, 0)
	var model: Node3D = (load("res://assets/models/k24.glb") as PackedScene).instantiate() as Node3D
	model.name = "Model"
	model.set_meta(CableMath.CASE_META, AABB(Vector3(-0.22, 0, -0.185), Vector3(0.44, LID, 0.285)))
	_k24.add_child(model)
	_k24.transform = Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(TURNED), deg_to_rad(LEANS))), AT)
	_here.add_child(_k24)
	_devices[Auction.K24] = _k24
	if not _play._own_devices.has(Auction.K24):
		_play._own_devices.append(Auction.K24)
	_k24.set_powered(false, true)
	var body: Interactable = _spot(_k24, BOX, Vector3(-0.05, LID, -0.04), 0.05, 1.9)
	body.answer_for([model] as Array[Node3D])
	body.rest_box = body.rest_box.grow(-0.025)
	# All of the front round it is meant: from where one stands the front is a narrow strip under the edge of the lid.
	var button: Interactable = _spot(_k24, BUTTON, _k24.to_local(_k24.button_at()), 0.016, 1.7)
	button.half = Vector2(0.018, 0.014)
	button.priority = 0
	_spot(_k24, SOCKET_END, _k24.to_local(_marker(model, "Port_Console").origin) + Vector3(0, 0, -0.012), 0.020, 1.7).priority = 0
	_build_the_lead(model)
	_build_the_cable()
	CableMath.look_round(room)


func _build_the_lead(model: Node3D) -> void:
	_lead_from = _place("iec_plug", _here, "InSwitch", Transform3D.IDENTITY)
	_lead_from.global_transform = _marker(model, "Cable_Power")
	_plug = _place("power_plug", _here, "Plug", Transform3D.IDENTITY)
	_lead = CableRun.new()
	_lead.name = "Lead"
	_here.add_child(_lead)
	_lead.radius = LEAD_THICK
	_lead.colour = LEAD
	_plug_spot = _spot(_plug, PLUG, Vector3(0, -0.012, 0.008), 0.040, 1.9)
	_plug_spot.priority = 0
	_wall_spot = _spot(_here, PLUG, TILL_SOCKET * Vector3(0, 0, 0.012), 0.045, 1.9)
	_is_in = bool(_box()["plugged"])
	_put_plug(_plug_place(_is_in))


func _build_the_cable() -> void:
	_coil = _place("console_coil", _here, "Coil", Transform3D(Basis(Vector3.UP, deg_to_rad(COIL_TURNED)), COIL))
	_cable = FlatCableView.new()
	_cable.name = "BlueCable"
	_here.add_child(_cable)
	_cable.seat(0, _marker(_k24, "Port_Console"), false)
	var by := PackedVector3Array([_marker(_k24, "Port_Console") * Vector3(0, -0.002, 0.036)])
	for at: Vector3 in OVER_THE_EDGE:
		by.append(_play.room.global_transform * at)
	_cable.goes_by = by
	_cable_spot = _spot(_here, CABLE, LOOSE_END, 0.040, 1.8)
	_cable_spot.priority = 0


# ---------------------------------------------------------------------------
# The plug

## Where the plug is, in the room's own metres.
func _plug_place(in_the_wall: bool) -> Transform3D:
	if in_the_wall:
		return TILL_SOCKET * Transform3D(Basis.IDENTITY, Vector3(0, 0, PLUG_FROM_WALL))
	var on_edge := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
	return _k24.transform * Transform3D(Basis(Vector3.UP, deg_to_rad(PLUG_TURNED)) * on_edge, PLUG_ON_LID)


func _show_plug(in_the_wall: bool, at_once: bool) -> void:
	_wall_spot.enabled = not in_the_wall
	if in_the_wall == _is_in and not at_once:
		return
	_is_in = in_the_wall
	if _plug_moves != null:
		_plug_moves.kill()
	if at_once:
		_put_plug(_plug_place(in_the_wall))
		return
	var from: Transform3D = _plug.transform
	var to: Transform3D = _plug_place(in_the_wall)
	var out: Vector3 = TILL_SOCKET.basis.z
	_plug_moves = _plug.create_tween()
	_plug_moves.tween_method(func(share: float) -> void:
		# Straight out of the wall for the last bit of the way in, and the first of the way out.
		var way: float = smoothstep(0.0, 0.82, share) if in_the_wall else smoothstep(0.18, 1.0, share)
		var there: Transform3D = from.interpolate_with(to, way)
		there.origin += out * 0.034 * (smoothstep(0.0, 0.5, share) * smoothstep(1.0, 0.86, share) if in_the_wall else smoothstep(0.0, 0.14, share) * smoothstep(1.0, 0.5, share))
		there.origin.y += sin(way * PI) * 0.03
		_put_plug(there), 0.0, 1.0, PLUG_GOES).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _put_plug(at: Transform3D) -> void:
	_plug.transform = at
	var from: Vector3 = _here.to_local(_marker(_lead_from, "Cable_Out").origin)
	var back: Vector3 = _here.global_basis.inverse() * -_k24.global_basis.z
	var end: Vector3 = _here.to_local((_plug.find_child("Cable_Out", true, false) as Node3D).global_position)
	var away: Vector3 = -(_plug.transform.basis.y).normalized()
	_lead.points = PackedVector3Array([from, from + back * 0.016, from + back * 0.044 + Vector3(0, 0.028, 0), end + away * 0.050, end + away * 0.012, end])


func _move_plug() -> void:
	if _plug_moves != null and _plug_moves.is_running():
		return
	var on: bool = not bool(_box()["plugged"])
	var reply: Dictionary = _host.submit(PowerPlugCommand.new(Auction.K24, on))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_hud.clear_say()  # what was said of it was about how it was before
	_sounds.play_at("plug_strip_in" if on else "plug_strip_out", _play.room.to_global(TILL_SOCKET.origin), -2.0)
	_done()


## Something has been done by hand, and the host has said yes to it.
func _done() -> void:
	_game._save()
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# The blue cable

func _serial() -> Transform3D:
	return _marker(_play.room.get_node("Desk/Pc") as Node3D, "Cable_Vga") * Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(BESIDE_THE_SCREEN, 0, 0))


func _loose() -> Transform3D:
	return _play.room.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(LOOSE_TURNED)), LOOSE_END)


func _show_cable(goes_to: String, at_once: bool) -> void:
	if goes_to == _cable_shown and not at_once:
		return
	if goes_to == "" and _is_held:
		return  # it has just been pulled out, and goes along with the hand
	_cable_shown = goes_to
	if goes_to == "":
		_lay_down()
		return
	var was_held: bool = _is_held
	_let_go()
	_coil.visible = false
	_cable.lies = PackedVector3Array()
	_cable.seat(1, _serial(), was_held)
	if was_held:
		_cable.settle()
	_cable_spot.global_transform = _serial().translated_local(Vector3(0, 0, 0.02))
	_cable_spot.along = PackedVector3Array()
	_cable_spot.rest_box = AABB()


## Wound up beside the switch. The cable goes from its socket over the turns, and the last bit of it ends in the plug.
func _lay_down() -> void:
	_coil.visible = true
	_cable.seat(1, _loose(), false)
	var room: Transform3D = _play.room.global_transform
	var from: Transform3D = _marker(_k24, "Port_Console")
	var out: Vector3 = from * Vector3(0, 0, 0.0138)
	var points := PackedVector3Array([out, from * Vector3(0, -0.002, 0.030)])
	var top: float = COIL.y + 0.0135
	for angle: float in [18.0, 58.0, 98.0, 138.0, 172.0]:
		var turn: Vector3 = Basis(Vector3.UP, deg_to_rad(COIL_TURNED)) * Vector3(0.058 * cos(deg_to_rad(angle)), 0, 0.045 * sin(deg_to_rad(angle)) * -1.0)
		points.append(room * Vector3(COIL.x + turn.x, top, COIL.z + turn.z))
	var end: Vector3 = _loose() * Vector3(0, 0, 0.0368)
	points.append(_loose() * Vector3(0.012, -0.002, 0.066))
	points.append(end)
	_cable.lies = points
	_cable_spot.global_transform = _loose().translated_local(Vector3(0, 0, 0.012))
	_cable_spot.along = PackedVector3Array()
	_cable_spot.answer_for([_coil] as Array[Node3D])
	_cable_spot.rest_box = _cable_spot.rest_box.grow(-0.018)


func _take_cable() -> void:
	var was_in: String = str(_box()["console_to"])
	_is_held = true
	if was_in != "":
		var at: Vector3 = _serial().origin
		var reply: Dictionary = _host.submit(PlugConsoleCommand.new(Auction.K24, ""))
		if not bool(reply["ok"]):
			_is_held = false
			_hud.say(str(reply["text"]), 5.0)
			return
		_sounds.play_at("plug_out", at)
		_game._save()
	else:
		_sounds.play("cable_take", -6.0)
	_cable_shown = ""
	_coil.visible = false
	_cable.lies = PackedVector3Array()
	_cable_spot.enabled = false
	_hand = DeskHands.new()
	_hand.name = "OwnHand"
	_here.add_child(_hand)
	_hand.hold_with(DeskHands.PLUG, [Transform3D.IDENTITY] as Array[Transform3D])
	_hand_on = 0.0
	_game._steps._refresh_guide()


func _let_go() -> void:
	_is_held = false
	_cable_spot.enabled = true
	_drop_hand()


func _drop_hand() -> void:
	if _hand != null:
		_hand.queue_free()
	_hand = null


func _plug_in_cable() -> void:
	var reply: Dictionary = _host.submit(PlugConsoleCommand.new(Auction.K24, PC))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play_at("plug_in", _serial().origin)
	_done()


## Esc or the right button. True when something was in the hands.
func put_back() -> bool:
	if _pressed >= 0.0:
		_release()
		return true
	if not _is_held:
		return false
	_let_go()
	_cable_shown = ""
	_lay_down()
	_sounds.play_at("cable_drop", _loose().origin, -7.0)
	_game._steps._refresh_guide()
	return true


# ---------------------------------------------------------------------------
# The button

func _press() -> void:
	_hud.clear_say()
	_pressed = 0.0
	_pressed_at = Time.get_ticks_msec()
	_k24.hold_button(true)
	_sounds.play_at("k24_button_in", _k24.button_at(), -4.0)
	_hand = DeskHands.new()
	_hand.name = "Finger"
	_here.add_child(_hand)
	_hand.hold_with(DeskHands.PLUG, [Transform3D.IDENTITY] as Array[Transform3D])
	_hand_on = 0.0


func _is_still_pressing() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _game._open_sheet == null and _game._mode == GarageGame.Mode.WALK \
			and _player.camera().global_position.distance_to(_k24.button_at()) < ARM


func _hold_the_button() -> void:
	_pressed = float(Time.get_ticks_msec() - _pressed_at) / 1000.0
	if not _is_still_pressing():
		_release()
		return
	if _pressed < HOLD_FOR:
		return
	_pressed = -1.0
	_k24.hold_button(false)
	_drop_hand()
	var reply: Dictionary = _host.submit(EmptyDeviceCommand.new(Auction.K24))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play_at("k24_button_out", _k24.button_at(), -6.0)
	_done()


## Let go too soon, and nothing has happened to it.
func _release() -> void:
	_pressed = -1.0
	_k24.hold_button(false)
	_drop_hand()
	_sounds.play_at("k24_button_out", _k24.button_at(), -6.0)
	_hud.say(str(_words["too_soon"]), 4.0)


# ---------------------------------------------------------------------------
# Every picture

func on_process(delta: float) -> void:
	if not _play.is_here():
		return
	if _was_used:
		_was_used = false
		var terminal: TerminalWindow = _screen().terminal()
		if terminal != null and terminal.is_asking_for_password() and not (_state["firm"]["seen"] as Dictionary).has(Console.ASKED):
			_host.submit(NoteSeenCommand.new(Console.ASKED))
			_done()
		if terminal != null and terminal.is_at_the_door() and _box().has("secret") and str(_box()["console"]) == "":
			# The game was left while somebody was in, and the window begins from the outside.
			_host.submit(CloseConsoleCommand.new(Auction.K24))
			_done()
		_game._steps._refresh_guide()
	if _here == null:
		return
	var camera: Camera3D = _player.camera()
	_hand_on = minf(_hand_on + delta / 0.25, 1.0)
	if _is_held:
		_cable.hold(1, Transform3D(camera.global_basis * Basis.looking_at(Hands.PLUG_POINTS, Vector3.UP), camera.global_transform * Hands.HAND_OFFSET))
		_hand.follow(Transform3D(camera.global_basis, _cable.plug_middle(1)), _hand_on, camera)
	elif _cable_shown != "" and _cable_spot.along.is_empty():
		_follow_the_cable()
	if _pressed >= 0.0:
		_hand.follow(Transform3D(camera.global_basis, _k24.button_at() + _k24.global_basis.z * 0.010), _hand_on, camera)
		_hold_the_button()
	var terminal: TerminalWindow = _screen().terminal()
	if terminal != null:
		terminal.set_wanted(GameSettings.guidance and str(Guide.targets(_state).get("device", "")) == PC and GuideConsole.owns(_game._guide_step))


## The plug sits behind the computer, where nobody sees it from in front. The first bit of the cable is meant as well.
func _follow_the_cable() -> void:
	var seen: PackedVector3Array = _cable.from_plug(1, 0.40)
	if seen.size() < 4:
		return
	var into: Transform3D = _cable_spot.global_transform.affine_inverse()
	var line := PackedVector3Array([Vector3.ZERO])
	for at: Vector3 in seen:
		line.append(into * at)
	_cable_spot.along = line


# ---------------------------------------------------------------------------
# The window on the screen

func _on_commands(commands: Array) -> void:
	carry_out(_host, _screen(), commands)
	_done()


## What was typed goes to the host in the order it was typed, up to the first thing that is refused, and the answers go to the window.
static func carry_out(host: GameHost, screen: PcScreen, commands: Array) -> void:
	var replies: Array[Dictionary] = []
	var has_restarted: bool = false
	for command: NetCommand in commands:
		var reply: Dictionary = host.submit(command)
		replies.append(reply)
		if not bool(reply["ok"]):
			break
		has_restarted = has_restarted or command is RestartDeviceCommand
	screen.terminal().show_replies(replies, host.get_state(), has_restarted)


## The card for whoever already sits at the computer: how to open the window, or only what is wanted once it is open. "" when the usual words do.
func seated_where(step: String) -> String:
	if _game._seated_at != PC:
		return ""
	var terminal: TerminalWindow = _screen().terminal()
	return GuideConsole.where_sitting(_state, step, terminal != null and terminal.is_talking())


func own_keys() -> Array:
	return _words["keys"] as Array if _here != null and _here.visible else []


# ---------------------------------------------------------------------------
# What can be clicked

func _is_the_computer(target: Interactable) -> bool:
	return target.kind == "pc" and target.target == PC or target.kind == "port" and target.target.get_slice("/", 0) == PC


## As in PlacePlay._prompt(): [] for what is not about this.
func prompt(target: Interactable, free_hands: String) -> Array:
	if _pressed >= 0.0:
		return [str(_words["button"]), true, str(_words["button_held"])]
	if _is_held:
		if _is_the_computer(target):
			return [str(_words["cable_in"]), true, ""]
		return [str(_words["cable_back"]), true, ""] if target.kind == KIND else [str(_words["hands"]), false, ""]
	if target.kind != KIND:
		return []
	match target.target:
		PLUG:
			return [str(_words["plug_out" if bool(_box()["plugged"]) else "plug_in"]), free_hands == "", free_hands]
		CABLE:
			return [str(_words["cable_take" if str(_box()["console_to"]) == "" else "cable_out"]), free_hands == "", free_hands]
		SOCKET_END:
			if str(_box()["console_to"]) == "":
				return [str(_words["cable_take"]), free_hands == "", free_hands]
			return [str(_words["cable_there"]), false, str(_words["cable_there_how"])]
		BUTTON:
			if not bool(_box()["powered"]):
				return [str(_words["button"]), false, str(_words["button_dead"])]
			return [str(_words["button"]), free_hands == "", free_hands if free_hands != "" else str(_words["button_how"])]
		BOX:
			return [str(_words["box"]), free_hands == "", free_hands]
	return []


func use(target: Interactable) -> bool:
	if _pressed >= 0.0:
		return true
	if _is_held:
		if _is_the_computer(target):
			_plug_in_cable()
		elif target.kind == KIND:
			put_back()
		else:
			_hud.nudge_prompt()
		return true
	if target.kind != KIND:
		return false
	match target.target:
		PLUG:
			_move_plug()
		CABLE:
			_take_cable()
		SOCKET_END when str(_box()["console_to"]) == "":
			_take_cable()
		BUTTON when bool(_box()["powered"]):
			_press()
		BOX:
			_hud.say(str(_words["box_say" if bool(_box()["powered"]) else "box_off"]), 6.0)
		_:
			_hud.nudge_prompt()
	return true


func card_line() -> String:
	return str(_words["carried"]) if _is_held else ""


# ---------------------------------------------------------------------------
# The yellow tags

func is_held() -> bool:
	return _is_held


func computer_mark() -> Dictionary:
	var tower: Node3D = _play.room.get_node("Desk/Pc") as Node3D
	return {"text": str(_words["mark_in"]), "at": tower.global_position + Vector3(0, 0.47, 0), "kind": "pc", "targets": [PC]}


## As in PlacePlay._mark(): {} when it is not about this.
func mark(target: Dictionary) -> Dictionary:
	if str(target["kind"]) != "thing" or _here == null or not _here.visible:
		return {}
	match str(target.get("thing", "")):
		PLUG:
			var is_in: bool = bool(_box()["plugged"])
			return {"text": str(_words["mark_out" if is_in else "mark_plug"]), "at": _plug_spot.global_position + Vector3(0, 0.045, 0), "around": _game._steps._around(_plug), "kind": KIND, "targets": [PLUG]}
		CABLE:
			return {"text": str(_words["mark_cable"]), "at": _loose().origin + Vector3(0, 0.06, 0), "around": _game._steps._around(_coil), "kind": KIND, "targets": [CABLE]}
		BUTTON:
			return {"text": str(_words["mark_button"]), "at": _k24.button_at() + _k24.global_basis.z * 0.020 + Vector3(0, 0.022, 0), "kind": KIND, "targets": [BUTTON]}
	return {}
