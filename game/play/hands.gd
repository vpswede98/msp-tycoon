class_name Hands
extends GamePart
## What the player has in the hands: a cable, a box from the shop or the hockey puck. Taking it,
## holding it, putting it where it goes and putting it back.

const CABLE_COLOURS: Array[Color] = [Color("8a8f93"), Color("2f5d9a"), Color("c9a227"), Color("8a8f93"),
		Color("2f5d9a"), Color("a8322a"), Color("c9a227"), Color("8a8f93")]
const HAND_OFFSET := Vector3(0.17, -0.15, -0.46)
const PLUG_POINTS := Vector3(0.30, 0.42, -0.86)
const CARRY_OFFSET := Vector3(0.0, -0.39, -0.54)
## What is carried is said when it is picked up. After that it would only be in the way.
const CARRY_WORDS := 5.0

var _own_hand: DeskHands
var _hand_on: float = 0.0


func _take_puck() -> void:
	_game._puck_held = true
	_game._room._set_spot(_things["puck"], false)
	_game._puck_spot.enabled = true
	_sounds.play("cable_take", -8.0)
	_game._steps._refresh_guide()


## The puck goes under the corner that hangs, and the server comes down on it.
func _push_puck_in() -> void:
	_game._puck_held = false
	_game._puck_spot.enabled = false
	var level: Dictionary = _host.submit(LevelServerCommand.new())
	if not level["ok"]:
		_put_puck_back(false)
	_hud.say("The puck is under the low corner. The server stands level, near enough." if level["ok"] else str(level["text"]), 4.5)


func _put_puck_back(told: bool = true) -> void:
	var was_held: bool = _game._puck_held
	_game._puck_held = false
	_game._puck_spot.enabled = false
	var server: Dictionary = _state["devices"][GarageGame.SERVER]
	if not bool(server["level"]):
		(_things["puck"] as Node3D).global_transform = _game._puck_home
		_game._room._set_spot(_things["puck"], bool(server["present"]))
	if told and was_held:
		_sounds.play_at("cable_drop", _game._puck_home.origin, -8.0)
		_hud.say("The puck is back on the bench.", 2.5)
	_game._steps._refresh_guide()


func _pick_up_box(box_name: String) -> void:
	var order: Dictionary = {}
	for raw: Variant in _firm()["orders"] as Array:
		var entry: Dictionary = raw as Dictionary
		if str(entry["state"]) == "arrived" and not entry.has("site") and GarageGame.BOXES.has(str(entry["item"])) and str(GarageGame.BOXES[str(entry["item"])]["box"]) == box_name:
			order = entry
	if order.is_empty():
		return
	_game._carry = _game._boxes[box_name]
	_game._carry_order = int(order["id"])
	_game._carry_item = str(order["item"])
	_game._carry_words = CARRY_WORDS
	InArms.take(_game._carry)
	_player.carrying = true
	_player.heavy = _game._carry_item == "t140"
	var solid: CollisionShape3D = _game.get_node_or_null("Solid/" + box_name) as CollisionShape3D
	if solid != null:
		solid.set_deferred("disabled", true)
	(_game._place_spots[str(GarageGame.BOXES[_game._carry_item]["device"])] as Interactable).enabled = true
	_sounds.play("cable_take", -5.0)
	_game._steps._refresh_guide()


## Set the carried box down where it stood.
func _put_box_back(told: bool = true) -> void:
	if _game._carry == null:
		return
	var box: Node3D = _game._carry
	(_game._place_spots[str(GarageGame.BOXES[_game._carry_item]["device"])] as Interactable).enabled = false
	InArms.let_go(box)
	_game._carry = null
	_game._carry_order = -1
	_player.carrying = false
	_player.heavy = false
	box.global_transform = _game._box_homes[str(box.name)]
	if told:
		_sounds.play_at("cable_drop", box.global_position, -3.0)
		_hud.say("The server is back by the door." if str(box.name) == "ServerBox" else "The box is back by the door.", 2.5)
	_game._room._show_what_is_there(true)
	_game._steps._refresh_guide()


## Unpack the carried box at its place. The cardboard goes out with the rubbish.
func _put_device_down(device_id: String) -> void:
	var reply: Dictionary = _host.submit(PlaceDeviceCommand.new(_game._carry_order))
	if not reply["ok"]:
		_hud.say(str(reply["text"]))
		return
	_put_box_back(false)
	if device_id == GarageGame.SHELF:
		_screw_up_shelf()
		return
	if device_id == GarageGame.SERVER:
		_sounds.play_at("cable_drop", _devices[GarageGame.SERVER].global_position, 0.0)
		_hud.say("The server is on the summer tyres. It leans.", 4.5)
		return
	_sounds.play("paper", -4.0)
	if device_id == "switch8":
		_hud.say("The Tallnet S8 is on the bench. It has no settings: every cable you plug into it ends up on the same network.", 7.0)
		return
	_hud.say("%s is on the %s with its power lead in. The empty box went out with the rubbish." % [str(_state["devices"][device_id]["name"]),
			"shelf" if device_id == GarageGame.NEW_ROUTER else "bench"], 4.5)


## It hangs askew on the first screw, and is turned level before the others go in.
func _screw_up_shelf() -> void:
	_game._lifting = true
	_game._marks.visible = false
	var shelf: Node3D = _things["shelf"]
	var home: Transform3D = shelf.transform
	var out: Vector3 = home.basis.z.normalized()
	shelf.transform = Transform3D(Basis(out, deg_to_rad(5.0)) * home.basis, home.origin + out * 0.03)
	_sounds.play_at("cable_drop", shelf.global_position, 0.0)
	_hud.say("You hold it up, and Jocke has the drill.", 3.0)
	var hang: Tween = _game.create_tween()
	hang.tween_property(shelf, "transform", Transform3D(Basis(out, deg_to_rad(4.0)) * home.basis, home.origin), 0.35).set_trans(Tween.TRANS_SINE)
	for screw: int in 4:
		await _game.get_tree().create_timer([0.7, 0.9, 0.35, 0.5][screw]).timeout
		_sounds.play_at("drill", shelf.global_position, -3.0)
		await _game.get_tree().create_timer(1.35).timeout
		if screw == 0:
			var level: Tween = _game.create_tween()
			level.tween_property(shelf, "transform", home, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	shelf.transform = home
	_game._lifting = false
	_hud.say("The shelf is up. One screw was missing, so you used one of your own.", 4.5)
	_game._steps._refresh_guide()


## The cables the state has, for those that are not in the room yet.
func _show_cables() -> void:
	if _game._places != null and _game._places.is_garage():
		CableMath.look_round(_game)
	# Cables the host has that the room does not show yet (after a reset there are none).
	var alive: Dictionary[int, bool] = {}
	for cable: Dictionary in _state["cables"]:
		# Only those of a place that is shown. What goes through the air has no socket, and no cable.
		if not _game._has_socket(cable["a"]) or not _game._has_socket(cable["b"]):
			continue
		if _game._places.play() != null and _game._places.play().draws(cable):
			continue
		var id: int = cable["id"]
		alive[id] = true
		if not _game._cables.has(id):
			var view: CableView = _new_cable_view(_game._places.cable_home_of(str(cable["a"]).get_slice("/", 0)))
			view.cable_id = id
			view.port_a = cable["a"]
			view.port_b = cable["b"]
			_game._cables[id] = view
			view.seat(0, _game._mouth(cable["a"]), false)
			view.seat(1, _game._mouth(cable["b"]), false)
	for id: int in _game._cables.keys():
		if not alive.has(id):
			_game._cables[id].queue_free()
			_game._cables.erase(id)


## What is in the hands goes along with the eyes.
func _hold(delta: float) -> void:
	var camera: Camera3D = _player.camera()
	_player.hand_at = camera.global_transform * HAND_OFFSET if _game._held != null or _game._puck_held else Vector3.INF
	if _game._held != null:
		# The contacts point away from the player, and the cable comes back toward them, down past the hand.
		var hand := Transform3D(camera.global_basis * Basis.looking_at(PLUG_POINTS, Vector3.UP), camera.global_transform * HAND_OFFSET)
		_game._held.hold(_game._held_end, hand)
	_show_own_hand(camera, delta)
	if _game._carry != null:
		# In both arms, level, a little behind the turn of the head.
		var level := Basis(Vector3.UP, camera.global_basis.get_euler().y)
		var turned := level * Basis(Vector3.UP, float(_game._carry.get_meta(InArms.TURNED, 0.0)))
		var wanted := Transform3D(turned, camera.global_position + level * (_game._carry.get_meta("carry_offset", CARRY_OFFSET) as Vector3))
		_game._carry.global_transform = _game._carry.global_transform.interpolate_with(wanted, clampf(delta * 14.0, 0.0, 1.0))
	if _game._puck_held:
		var palm := camera.global_transform * Transform3D(Basis.from_euler(Vector3(0.5, 0.3, 0.12)), Vector3(0.17, -0.17, -0.42))
		var puck: Node3D = _things["puck"]
		puck.global_transform = puck.global_transform.interpolate_with(palm, clampf(delta * 14.0, 0.0, 1.0))


## The player's own hand round the plug, in the same sleeve as everywhere else.
func _show_own_hand(camera: Camera3D, delta: float) -> void:
	if _own_hand == null:
		_own_hand = DeskHands.new()
		_own_hand.name = "OwnHand"
		_own_hand.visible = false
		_game.add_child(_own_hand)
	if _game._held == null:
		if _own_hand.is_holding():
			_own_hand.leave()
		if _own_hand.visible and not _own_hand.can_process():
			_own_hand.drop()
		_hand_on = 0.0
		return
	if not _own_hand.is_holding():
		_own_hand.hold_with(DeskHands.PLUG, [Transform3D.IDENTITY] as Array[Transform3D])
	_hand_on = minf(_hand_on + delta / 0.25, 1.0)
	_own_hand.follow(Transform3D(camera.global_basis, _game._held.plug_middle(_game._held_end)), _hand_on, camera)


func _new_cable_view(home: Node = null) -> CableView:
	var view := CableView.new()
	view.colour = CABLE_COLOURS[_game._next_colour % CABLE_COLOURS.size()]
	_game._next_colour += 1
	(home if home != null else _game._places.cable_home()).add_child(view)
	return view


func _click_port(port_id: String) -> void:
	if _game._places.play() != null and _game._places.play().click_port(port_id):
		return
	var info: Dictionary = _game._port_info(port_id)
	var used: bool = info.get("cable_id", -1) != -1
	var where: Vector3 = _game._mouth(port_id).origin
	if _game._held == null:
		if used:
			# Pull this end out. The other end stays where it is.
			var id: int = info["cable_id"]
			var view: CableView = _game._cables[id]
			# Taken out of the list first: the picture stays, in the player's hand.
			_game._cables.erase(id)
			var result: Dictionary = _host.submit(DisconnectCableCommand.new(id))
			if not result["ok"]:
				_game._cables[id] = view
				_hud.say(str(result["text"]))
				return
			view.cable_id = -1
			_game._held = view
			_game._held_end = 0 if view.port_a == port_id else 1
			_game._held_fixed_port = view.port_b if _game._held_end == 0 else view.port_a
			_game._held_was_in = port_id
			_sounds.play_at("plug_out", where)
		else:
			_game._held = _new_cable_view()
			_game._held.seat(0, _game._mouth(port_id), true)
			_game._held.port_a = port_id
			_game._held_end = 1
			_game._held_fixed_port = port_id
			_game._held_was_in = ""
			_sounds.play("cable_take", -6.0)
			_sounds.play_at("plug_in", where)
		_game._steps._refresh_guide()
		return
	if port_id == _game._held_fixed_port:
		_sounds.play_at("plug_out", where)
		_put_cable_away()
		return
	if used:
		_hud.say("That port is in use. Pull its plug first, or pick a free port.")
		return
	var asked: Dictionary = Guide.targets(_state)
	var goes: Dictionary = Guide.held_target(_state, _game._held_fixed_port)
	var ahead: bool = not goes.is_empty() and goes != asked and str(asked.get("device", "")) != Hosting.SECOND and not Guide.is_spare_cable(_state, goes) and ((goes["to"] as Array).has(port_id) or (goes["from"] as Array).has(port_id))
	var answer: Dictionary = _host.submit(ConnectCableCommand.new(_game._held_fixed_port, port_id))
	if not answer["ok"]:
		_hud.say(str(answer["text"]), 6.0)
		return
	# The host made the cable. Its picture is the one already in the player's hand.
	var id: int = answer["cable_id"]
	if _game._cables.has(id) and _game._cables[id] != _game._held:
		_game._cables[id].queue_free()
	_game._held.cable_id = id
	if _game._held_end == 1:
		_game._held.port_a = _game._held_fixed_port
		_game._held.port_b = port_id
	else:
		_game._held.port_a = port_id
		_game._held.port_b = _game._held_fixed_port
	_game._held.seat(_game._held_end, _game._mouth(port_id), true)
	_game._held.settle()
	_game._cables[id] = _game._held
	_game._held = null
	_game._held_fixed_port = ""
	_sounds.play_at("plug_in", where)
	if ahead and not _game._told.has("ahead"):
		_game._told["ahead"] = true
		_game._talk._friend_remark(str(_friend_data["remarks"]["ahead"]))
	_game._steps._refresh_guide()


## Somebody takes it out of the player's hand.
func _give_cable_away() -> void:
	_game._held.queue_free()
	_game._held = null
	_game._held_fixed_port = ""
	_game._steps._refresh_guide()


func _put_cable_away() -> void:
	if _game._held == null:
		return
	if _game._places.play() != null and _game._places.play().let_go():
		return
	_game._held.queue_free()
	_game._held = null
	_game._held_fixed_port = ""
	_sounds.play("cable_drop", -6.0)
	_hud.say("Cable put away.", 1.8)
	_game._steps._refresh_guide()
