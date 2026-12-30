class_name ServerView
extends DeviceView
## The server on the tyres. It stands crooked until something is under its low corner,
## and then level. Its lights and its little pull-out screen follow the power.
## It shows what the simulation says. It never decides anything.
##
## The two ways it can stand, and where the puck goes, are markers beside it in the room:
## ServerCrooked, ServerLevel and PuckSpot. The puck is the node Puck.
##
## Later it moves to the wall shelf: place("shelf", at_once). Its lead, what is plugged into
## it and what it is made of for the player's feet follow, and the puck goes back to the
## bench. On the shelf show_state() only follows the power.

signal set_down  ## its weight came down, on the tyres or on the shelf, for the sound
signal disks_worked  ## both disk lamps came on after a rest, for the sound
signal placed(where: String)  ## it has arrived where place() sent it

const SHELF_TO_WALL := 0.356   ## from the middle of the server to the wall, as in make_move.py
const REACH_ROUND := 0.155       ## from its middle to where a hand goes in behind it, on the shelf
const LIFT_SECONDS := 0.55
const DROP_SECONDS := 0.34
const SCREEN_OUT := 0.094
const SCREEN_TILT := deg_to_rad(52.0)
const SCREEN_TILT_HIGH := deg_to_rad(86.0)  ## on the shelf it is at eye height
const CARRY_SECONDS: Array[float] = [0.55, 0.75, 1.0, 0.8, 0.24, 0.10, 0.30]
const TEXT_AMBER := Color("ffb347")

@export var crooked_mark: NodePath
@export var level_mark: NodePath
@export var puck_mark: NodePath
@export var puck: NodePath
@export var cord: NodePath        ## the lead in its back, in once it stands level
@export var shelf_mark: NodePath  ## where it stands on the shelf
@export var shelf_cord: NodePath  ## the lead in its back when it is up there
@export var solid: NodePath       ## what the player walks into

var _where: String = "tyres"
var _solid_offset: Transform3D
var _level: bool = false
var _power: bool = false
var _known: bool = false
var _runs: bool = false   ## it is on and has the mains, as last shown
var _screen_out: bool = false
var _puck_home: Transform3D
var _move: Tween
var _slide: Tween
var _rng := RandomNumberGenerator.new()
var _disk_left: float = 0.0
var _disk_lit: Array[bool] = [false, false]
var _power_led: MeshInstance3D
var _disk_leds: Array[MeshInstance3D] = []
var _tray: Node3D
var _hinge: Node3D
var _text: Label3D
var _glass: MeshInstance3D
var _glass_lit: StandardMaterial3D
var _tray_in: Vector3
var _hinge_in: Vector3
var _boot_time: float = INF
var _boot_words: Dictionary = {}
var _boot_server: Dictionary = {}
var _screen_words: String = ""
var _fans: AudioStreamPlayer3D
var _hum: AudioStreamPlayer3D


func _ready() -> void:
	super()
	_fans = _voice("res://assets/sounds/server_start_1.wav", 0.0)
	_hum = RoomMix.voice("server_hum", RoomMix.looped("server_hum"), RoomMix.loop_db("server_hum"))
	_hum.position = Vector3(0, 0.25, 0)
	add_child(_hum)
	_rng.seed = 140
	_power_led = find_child("PowerLed", true, false) as MeshInstance3D
	for led_name: String in ["DiskLed", "DiskLed_2"]:
		_disk_leds.append(find_child(led_name, true, false) as MeshInstance3D)
	_tray = get_node("Screen") as Node3D
	_hinge = get_node("Screen/Hinge") as Node3D
	_text = get_node("Screen/Hinge/Text") as Label3D
	_glass = _hinge.find_child("Glass", true, false) as MeshInstance3D
	_tray_in = _tray.position
	_glass_lit = StandardMaterial3D.new()
	_glass_lit.albedo_color = Color("120b04")
	_glass_lit.roughness = 0.25
	_glass_lit.emission_enabled = true
	_glass_lit.emission = Color("3a2208")
	_glass_lit.emission_energy_multiplier = 0.6
	_puck_home = (get_node(puck) as Node3D).global_transform
	var body: Node3D = get_node_or_null(solid) as Node3D
	if body != null:
		_solid_offset = (get_node(level_mark) as Node3D).global_transform.affine_inverse() * body.global_transform
	show_state(false, false, true)


## Started in the meantime, while nobody was in the room: it is heard from now on.
func _notification(what: int) -> void:
	if what == NOTIFICATION_ENABLED and _hum != null:
		_hum.stream_paused = false


func _exit_tree() -> void:
	CableMath.drops.erase(device_id)


## Stand crooked or level, off or on. With `at_once` it is simply so. Otherwise a pair of
## hands lifts the low corner, the puck goes in, and the weight comes down on it.
func show_state(level: bool, power: bool, at_once: bool) -> void:
	if not _known or level != _level:
		_known = true
		_level = level
		_stand(at_once or not level)
	_set_power(power, at_once)


## Put the server where it belongs: "tyres" or "shelf". With `at_once` it is simply there.
## Otherwise it is lifted off the tyres, carried up and pushed in on the shelf, and `placed`
## says when it stands. Going back to the tyres is always at once: nobody does that by hand.
func place(where: String, at_once: bool) -> void:
	if where == _where:
		return
	_where = where
	if _move != null:
		_move.kill()
	_show_cords(false)
	if where != "shelf":
		CableMath.drops.erase(device_id)
		_stand(true)
		_arrive()
		return
	_cable_goes_behind()
	var the_puck: Node3D = get_node(puck) as Node3D
	var stand: Transform3D = (get_node(shelf_mark) as Node3D).global_transform
	if at_once:
		global_transform = stand
		the_puck.global_transform = _puck_home
		_arrive()
		return
	if _screen_out:
		show_screen(false)
	# Straight up, out from under the shelf, up past it, in over the edge, and down.
	var from: Transform3D = global_transform
	var into: Vector3 = stand.basis.z
	var ways: Array[Transform3D] = [
		Transform3D(from.basis, from.origin + Vector3(0, 0.020, 0)),
		Transform3D(from.basis.slerp(stand.basis, 0.25), from.origin + Vector3(0.70, 0.03, 0.06)),
		Transform3D(Basis(into, deg_to_rad(2.2)) * stand.basis, stand.origin + into * 0.62 + Vector3(0, 0.085, 0)),
		Transform3D(stand.basis, stand.origin + into * 0.004 + Vector3(0, 0.030, 0)),
		stand,
		Transform3D(stand.basis, stand.origin - Vector3(0, 0.0035, 0)),  # 27 kilos: the brackets give a little
		stand,
	]
	_move = create_tween()
	for i: int in ways.size():
		var last: Transform3D = from if i == 0 else ways[i - 1]
		var easing: Tween.EaseType = Tween.EASE_IN if i == 4 else Tween.EASE_IN_OUT
		_move.tween_method(_between.bind(last, ways[i]), 0.0, 1.0, CARRY_SECONDS[i]).set_trans(Tween.TRANS_SINE).set_ease(easing)
		if i == 4:
			_move.tween_callback(set_down.emit)
	# The puck is picked up afterwards and put where it came from.
	var under: Transform3D = the_puck.global_transform
	var above := Transform3D(_puck_home.basis, _puck_home.origin + Vector3(0, 0.10, 0.10))
	var high: Vector3 = under.origin.lerp(above.origin, 0.5) + Vector3(0, 0.35, 0)
	_move.tween_method(func(t: float) -> void:
			the_puck.global_transform = Transform3D(under.basis.slerp(above.basis, t),
					under.origin.lerp(high, t).lerp(high.lerp(above.origin, t), t)), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_move.tween_property(the_puck, "global_transform", _puck_home, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_move.tween_callback(_arrive)


## The mains, not its own button: without it nothing on the server lives, and with it the
## server goes back to how it was, fans first.
func set_powered(on: bool, at_once: bool = false) -> void:
	if on == is_powered():
		return
	super(on, at_once)
	_show_power(_power and on, at_once)


## In a silent room the same fans are heard clearly, and from further away.
func set_quiet_room(quiet: bool, seconds: float = 0.0) -> void:
	_hum.max_distance = RoomMix.GONE["server_hum"] * (1.5 if quiet else 1.0)
	var wanted: float = RoomMix.loop_db("server_hum") + (RoomMix.NIGHT_SERVER if quiet else 0.0)
	if seconds <= 0.0 or not is_inside_tree():
		_hum.volume_db = wanted
		return
	create_tween().tween_property(_hum, "volume_db", wanted, seconds)


## Everything that belongs to where it stands now.
func _arrive() -> void:
	_show_cords(true)
	var body: Node3D = get_node_or_null(solid) as Node3D
	if body != null:
		body.global_transform = (get_node(shelf_mark if _where == "shelf" else level_mark) as Node3D).global_transform * _solid_offset
	_seat_plugs(true)
	var spot: Interactable = get_node("Port_" + port_names[0]) as Interactable
	spot.global_transform = hand(port_names[0])
	spot.faces_out = _where != "shelf"
	if _screen_out:
		show_screen(true, true)
	placed.emit(_where)


## On the shelf its back is a hand's breadth from the wall, so a hand goes in behind it from
## the window's side.
func hand(port_name: String) -> Transform3D:
	var socket: Transform3D = mouth(port_name)
	if _where != "shelf":
		return socket
	var side: Vector3 = global_basis.x.normalized()
	socket.origin += side * (REACH_ROUND - (socket.origin - global_position).dot(side))
	return Transform3D(Basis(side.cross(Vector3.UP) * -1.0, Vector3.UP, side), socket.origin)


func _show_cords(there: bool) -> void:
	var low: Node3D = get_node_or_null(cord) as Node3D
	var high: Node3D = get_node_or_null(shelf_cord) as Node3D
	if low != null:
		low.visible = there and _where == "tyres" and _level
	if high != null:
		high.visible = there and _where == "shelf"


## What is plugged into it stays plugged in while it moves.
func _seat_plugs(settle: bool) -> void:
	var cables: Node = get_node_or_null("../../Cables")
	if cables == null:
		return
	for node: Node in cables.get_children():
		var view: CableView = node as CableView
		if view == null:
			continue
		var ends: PackedStringArray = [view.port_a, view.port_b]
		for end: int in 2:
			var parts: PackedStringArray = ends[end].split("/")
			if parts.size() == 2 and parts[0] == device_id and view.is_seated(end) and has_port(parts[1]):
				view.seat(end, mouth(parts[1]), false)
				if settle:
					view.settle()


## Up on the shelf the network cable goes down the gap between the sheet and the wall.
func _cable_goes_behind() -> void:
	var stand: Transform3D = (get_node(shelf_mark) as Node3D).global_transform
	var port: Vector3 = stand * (global_transform.affine_inverse() * mouth(port_names[0]).origin)
	var back: Vector3 = -stand.basis.z
	var wall: Vector3 = stand.origin + back * SHELF_TO_WALL
	var gap: Vector3 = port + back * ((wall - port).dot(back) - 0.020)
	gap.y = stand.origin.y - 0.06
	var foot: Vector3 = gap - back * 0.045 + stand.basis.x * 0.10
	foot.y = 0.0
	CableMath.drops[device_id] = [AABB(port - Vector3.ONE * 0.09, Vector3.ONE * 0.18), gap, foot]


## Pull the screen out and turn it up, or push it back in.
func show_screen(out: bool, at_once: bool = false) -> void:
	if out == _screen_out and not at_once:
		return
	_screen_out = out
	if _slide != null:
		_slide.kill()
	var away: Vector3 = _tray_in + Vector3(0, 0, SCREEN_OUT if out else 0.0)
	var tilt: float = (SCREEN_TILT_HIGH if _where == "shelf" else SCREEN_TILT) if out else 0.0
	if at_once:
		_tray.position = away
		_hinge.rotation.x = tilt
		return
	_slide = create_tween()
	if out:
		_slide.tween_property(_tray, "position", away, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide.tween_property(_hinge, "rotation:x", tilt, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_slide.tween_property(_hinge, "rotation:x", tilt, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_slide.tween_property(_tray, "position", away, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## What the little screen says while the server is on. Four short lines fit.
func set_screen_text(words: String) -> void:
	_screen_words = words
	if _boot_time >= ServerBoot.SECONDS:
		_text.text = words


## It was switched on just now: count the memory, find the disks, then show the text.
func start_up(server: Dictionary, words: Dictionary) -> void:
	_boot_server = server
	_boot_words = words
	_boot_time = 0.0
	show_screen(true)


func skip_start() -> void:
	_boot_time = INF
	_text.text = _screen_words


## The fans run up when it is switched on and are only just heard after that.
func _voice(path: String, volume_db: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = load(path) as AudioStream
	player.volume_db = volume_db
	player.unit_size = 1.6
	player.max_distance = 7.0
	add_child(player)
	player.position = Vector3(0, 0.25, 0)
	return player


func is_moving() -> bool:
	return _move != null and _move.is_running()


func _stand(at_once: bool) -> void:
	if _where == "shelf":
		return
	if _move != null:
		_move.kill()
	var stand: Transform3D = (get_node(level_mark if _level else crooked_mark) as Node3D).global_transform
	var under: Transform3D = (get_node(puck_mark) as Node3D).global_transform if _level else _puck_home
	var the_puck: Node3D = get_node(puck) as Node3D
	var lead: Node3D = get_node_or_null(cord) as Node3D
	if at_once:
		global_transform = stand
		the_puck.global_transform = under
		if lead != null:
			lead.visible = _level
		return
	# Tip it past level about the foot that stays down, so there is room under the corner.
	var from: Transform3D = global_transform
	var axis: Vector3 = (from.basis.y.cross(Vector3.UP)).normalized()
	var over := Transform3D(Basis(axis, deg_to_rad(2.6)) * stand.basis, stand.origin + Vector3(0, 0.012, 0))
	# The puck comes in from the room, low, and is pushed the last bit.
	var out: Vector3 = (under.origin - stand.origin) * Vector3(1, 0, 1)
	var ready := Transform3D(under.basis, under.origin + out.normalized() * 0.13 + Vector3(0, 0.012, 0))
	_move = create_tween()
	_move.tween_method(_between.bind(from, over), 0.0, 1.0, LIFT_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# It comes from the player's hand, while the other hand lifts.
	_move.parallel().tween_property(the_puck, "global_transform", ready, LIFT_SECONDS + 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_move.tween_property(the_puck, "global_transform", under, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_move.tween_interval(0.10)
	_move.tween_method(_between.bind(over, stand), 0.0, 1.0, DROP_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_move.tween_callback(set_down.emit)
	# 27 kilos on rubber: it sinks in, comes back once, and stands.
	var low := Transform3D(Basis(axis, deg_to_rad(-0.7)) * stand.basis, stand.origin - Vector3(0, 0.0045, 0))
	_move.tween_method(_between.bind(stand, low), 0.0, 1.0, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_move.tween_method(_between.bind(low, stand), 0.0, 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if lead != null:
		_move.tween_interval(0.25)
		_move.tween_callback(lead.show)


func _between(t: float, from: Transform3D, to: Transform3D) -> void:
	global_transform = from.interpolate_with(to, t)
	_seat_plugs(false)


func _set_power(on: bool, at_once: bool) -> void:
	_power = on
	_show_power(on and is_powered(), at_once)


func _show_power(on: bool, at_once: bool) -> void:
	# Asked of a flag and not of the sound: while the player is somewhere else the sound is paused, and a
	# paused sound says that it does not play.
	if on and not _runs:
		_runs = true
		_hum.play()
		_hum.stream_paused = not can_process()
		if not at_once and can_process():
			_fans.play()
	elif not on and _runs:
		_runs = false
		_hum.stop()
		_fans.stop()
		_boot_time = INF
	if _power_led != null:
		_power_led.material_override = _lit_green if on else null
	_glass.material_override = _glass_lit if on else null
	_text.visible = on
	if not on:
		for led: MeshInstance3D in _disk_leds:
			if led != null:
				led.material_override = null


func _process(delta: float) -> void:
	super(delta)
	if not _power or not is_powered() or not is_visible_in_tree():
		return
	if _boot_time < ServerBoot.SECONDS:
		_boot_time += delta
		_text.text = ServerBoot.small(_boot_time, _boot_server, _boot_words) if _boot_time < ServerBoot.SECONDS else _screen_words
	# Two disks in a mirror write together and read apart.
	_disk_left -= delta
	if _disk_left > 0.0:
		return
	var burst: bool = _rng.randf() < 0.6
	var both: bool = _rng.randf() < 0.55
	var rested: bool = not _disk_lit[0] and not _disk_lit[1]
	for i: int in 2:
		_disk_lit[i] = burst and (both or _rng.randf() < 0.4)
		if _disk_leds[i] != null:
			_disk_leds[i].material_override = _lit_amber if _disk_lit[i] else null
	if rested and _disk_lit[0] and _disk_lit[1]:
		disks_worked.emit()
	_disk_left = _rng.randf_range(0.03, 0.12) if burst else _rng.randf_range(0.08, 1.4)
