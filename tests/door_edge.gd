extends SceneTree
## Walks into the edges of a doorway, and into the end of a desk, with the real player and the W key. Without a window:
##   godot --headless --audio-driver Dummy --path . --script res://tests/door_edge.gd
## A doorway of 0.84 m in a wall of 0.10, as the one to the treatment room. The last line says how many were wrong, and that is the exit code.

const SECONDS := 2.6

var _player: Player
var _cases: Array = []
var _at: int = -1
var _clock: float = 0.0
var _wrong: int = 0


func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	_wall(world, Vector3(-1.42, 1.25, 0), Vector3(2.0, 2.5, 0.10))
	_wall(world, Vector3(1.42, 1.25, 0), Vector3(2.0, 2.5, 0.10))
	_wall(world, Vector3(10.0, 0.4, 0), Vector3(1.6, 0.8, 0.7))
	_player = Player.new()
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.24
	capsule.height = 1.7
	body.shape = capsule
	body.position = Vector3(0, 0.85, 0)
	body.name = "Body"
	_player.add_child(body)
	var camera := Camera3D.new()
	camera.name = "Camera"
	_player.add_child(camera)
	_player.collision_layer = 2
	_player.collision_mask = 1
	world.add_child(_player)
	# From where, does he get through?
	for x: float in [0.0, 0.15, -0.20, 0.30, -0.34, 0.42, -0.50, 0.55]:
		_cases.append([Vector3(x, 0, 1.2), true, "%.2f m beside the middle of the door" % x])
	for x: float in [0.95, -1.3]:
		_cases.append([Vector3(x, 0, 1.2), false, "%.2f m beside it, at the wall" % x])
	_cases.append([Vector3(10.65, 0, 1.2), false, "at the end of a desk"])
	_press(true)


func _wall(world: Node3D, at: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	wall.position = at
	world.add_child(wall)


func _press(on: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = on
	Input.parse_input_event(key)


func _physics_process(delta: float) -> bool:
	_clock -= delta
	if _clock > 0.0:
		return false
	if _at >= 0:
		var through: bool = _player.global_position.z < -0.2
		var moved: float = absf(_player.global_position.x - (_cases[_at][0] as Vector3).x)
		var ok: bool = through == bool(_cases[_at][1]) and (through or moved < 0.02)
		_wrong += 0 if ok else 1
		print("%s  %s: %s, %.2f m to the side" % ["ok   " if ok else "WRONG", _cases[_at][2], "through" if through else "stands", moved])
	_at += 1
	if _at >= _cases.size():
		_press(false)
		print("%d wrong of %d" % [_wrong, _cases.size()])
		quit(1 if _wrong > 0 else 0)
		return true
	_player.global_position = _cases[_at][0] as Vector3
	_player.velocity = Vector3.ZERO
	_clock = SECONDS
	return false
