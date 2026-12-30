class_name Server2View
extends DeviceView
## The new server, the one with two network ports. It stands on the floor by the wall, on two bits of chipboard, and is
## never moved. Its lights and its fans follow the power, and its lead comes and goes with it.
## It shows what the simulation says. It never decides anything.
##
## Port 1 is eth0 and port 2 is eth1, as "1" and "2" are pressed in the metal beside them.

signal disks_worked  ## both disk lamps came on after a rest, for the sound

## It is on the floor, and looked at from above: a hand goes further down than it does over a bench. The two sockets
## are 38 mm apart. Between them both can be meant, and then the nearer one is.
const PORT_REACH := 2.8
const PORT_ROUND := 0.020
const FANS_AT := Vector3(0, 0.22, 0)
## The old one's fans are the lower ones. Two of the same tone would sound like one machine.
const HUM_PITCH := 1.12
const HUM_UNDER := -3.0       ## it is new, and has less dust in it

@export var lead: NodePath    ## the lead in its back, all the way to the socket on the floor
@export var solid: NodePath   ## what the player walks into

var _power: bool = false
var _runs: bool = false       ## it is on and has the mains, as last shown
var _known: bool = false
var _rng := RandomNumberGenerator.new()
var _disk_left: float = 0.0
var _disk_lit: Array[bool] = [false, false]
var _power_led: MeshInstance3D
var _disk_leds: Array[MeshInstance3D] = []
var _fans: AudioStreamPlayer3D
var _hum: AudioStreamPlayer3D


func _ready() -> void:
	super()
	_rng.seed = 240
	_power_led = find_child("PowerLed", true, false) as MeshInstance3D
	for led_name: String in ["DiskLed", "DiskLed_2"]:
		_disk_leds.append(find_child(led_name, true, false) as MeshInstance3D)
	for port_name: String in port_names:
		var spot: Interactable = get_node("Port_" + port_name) as Interactable
		spot.reach = PORT_REACH
		spot.radius = PORT_ROUND
	# It is opened where it is seen, and nowhere beside it: the floor under it and the wall behind it are not the server.
	var use: Interactable = get_node_or_null("UseServer") as Interactable
	if use != null:
		use.radius = 0.0
		use.rest_box = use.transform.affine_inverse() * case_box()
	_fans = AudioStreamPlayer3D.new()
	_fans.stream = load("res://assets/sounds/server_start_1.wav") as AudioStream
	_fans.pitch_scale = HUM_PITCH
	_fans.volume_db = HUM_UNDER
	_fans.unit_size = 1.6
	_fans.max_distance = 7.0
	_hum = RoomMix.voice("server_hum", RoomMix.looped("server_hum"), RoomMix.loop_db("server_hum") + HUM_UNDER)
	_hum.pitch_scale = HUM_PITCH
	for player: AudioStreamPlayer3D in [_fans, _hum] as Array[AudioStreamPlayer3D]:
		add_child(player)
		player.position = FANS_AT
	visibility_changed.connect(_follow)
	_follow()
	_show_power(false, true)


## The look meets the back of the case, where the sockets are.
func is_on_the_back(origin: Vector3, direction: Vector3) -> bool:
	var into: Transform3D = global_transform.affine_inverse()
	var eye: Vector3 = into * origin
	var box: AABB = case_box()
	if eye.z >= box.position.z:
		return false
	var hit: Variant = box.intersects_ray(eye, into.basis * direction)
	return hit != null and (hit as Vector3).z < box.position.z + 0.004


## The upper edge of the back, for a tag that points at what is under it on that side.
func back_edge() -> Vector3:
	var box: AABB = case_box()
	return global_transform * Vector3(box.get_center().x, box.end.y, box.position.z)


## The case itself, without what it stands on. It is measured while it is still in the shop, too.
func case_box() -> AABB:
	if not _case.has_volume():
		for node: Node in find_children("*", "MeshInstance3D", true, false):
			var part := node as MeshInstance3D
			if part.mesh == null or part is CableRun or part.name == &"Spill" or str(part.name).begins_with("Offcut"):
				continue
			var here: AABB = (global_transform.affine_inverse() * part.global_transform) * part.mesh.get_aabb()
			_case = here if not _case.has_volume() else _case.merge(here)
	return _case


## Started in the meantime, while nobody was in the room: it is heard from now on.
func _notification(what: int) -> void:
	if what == NOTIFICATION_ENABLED and _hum != null:
		_hum.stream_paused = false


## It has been bought and stands there, or it has not.
func set_present(on: bool) -> void:
	visible = on
	_follow()


## Its own button. The first time it is simply so, and after that the fans are heard running up.
func set_power(on: bool) -> void:
	var at_once: bool = not _known
	_known = true
	_power = on
	_show_power(on and is_powered(), at_once)


## The mains, not its own button: with them it goes back to how it was.
func set_powered(on: bool, at_once: bool = false) -> void:
	if on == is_powered():
		return
	super(on, at_once)
	_show_power(_power and on, at_once)


## What belongs to it is there when it is, whoever has shown or hidden it.
func _follow() -> void:
	var cord: Node3D = get_node_or_null(lead) as Node3D
	if cord != null:
		cord.visible = visible
	var body: CollisionShape3D = get_node_or_null(solid) as CollisionShape3D
	if body != null:
		body.set_deferred("disabled", not visible)
	if _hum != null:
		_show_power(_power and is_powered(), true)


func _show_power(on: bool, at_once: bool) -> void:
	on = on and visible
	# Asked of a flag and not of the sound: a paused sound says that it does not play.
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
	if _power_led != null:
		_power_led.material_override = _lit_green if on else null
	if not on:
		_disk_lit = [false, false]
		for led: MeshInstance3D in _disk_leds:
			if led != null:
				led.material_override = null


func _process(delta: float) -> void:
	super(delta)
	if not _runs or not is_visible_in_tree():
		return
	# Two disks in a mirror write together and read apart.
	_disk_left -= delta
	if _disk_left > 0.0:
		return
	var burst: bool = _rng.randf() < 0.5
	var both: bool = _rng.randf() < 0.55
	var rested: bool = not _disk_lit[0] and not _disk_lit[1]
	for i: int in 2:
		_disk_lit[i] = burst and (both or _rng.randf() < 0.4)
		if _disk_leds[i] != null:
			_disk_leds[i].material_override = _lit_amber if _disk_lit[i] else null
	if rested and _disk_lit[0] and _disk_lit[1]:
		disks_worked.emit()
	_disk_left = _rng.randf_range(0.03, 0.10) if burst else _rng.randf_range(0.12, 1.8)
