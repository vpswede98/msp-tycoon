class_name Player
extends CharacterBody3D
## First person. Walks at a working pace, with a little weight in starting and stopping.

signal stepped
## The player tried to stand up under something. Sent once for each try.
signal blocked_standing
## On a ladder: a foot has come to this rung. And both feet are on the ground again.
signal climbed(rung: int)
signal got_off

const WALK_SPEED := 1.75
const CROUCH_SPEED := 0.95
const ACCEL := 8.0
const BRAKE := 10.0
const STEP_SECONDS := 0.34        ## of walking, when a click takes a step
const STEP_LENGTH := 0.68
## How quickly the body follows the ground: a step up is taken in a few tenths.
const GROUND_SPEED := 11.0
const EYE_HEIGHT := 1.62
const CROUCH_EYE_HEIGHT := 0.95
const STAND_HEIGHT := 1.7
const CROUCH_HEIGHT := 1.1
const BENDS_MOST := 0.90      ## metres that the head can go while the feet stay
## The eyes ride a damped spring between the two heights: a slow start, a quick middle
## and a soft landing, the way knees work.
const EYE_SPRING := 110.0
const EYE_DAMPING := 19.0
const FOV := 68.0
## Looking closer, for as long as the right button is down.
const CLOSE_FOV := 27.0
const CLOSE_SPEED := 11.0
## So far the mouse has to move, in dots, before a turn of the head gives way to it. A hand that only lies on it
## moves less.
const GIVES_WAY := 9.0
const CLIMB_SPEED := 0.62         ## metres of ladder a second, in the middle of a step
const FROM_LADDER := 0.42         ## from the ladder to the middle of the body
## The edge of a doorway: so far to the side a body gives way, in metres, how quickly, how far past the edge it has to be free, and how wide
## a gap may be and still be a doorway.
const GIVES_SIDE := 0.42
const SIDE_SPEED := 0.8
const PAST_THE_EDGE := 0.32
const DOORWAY := 0.95
enum Turning { NO, THERE, BACK }
## A right click shorter than this puts away what is in the hands.
const TAP := 0.2

var sensitivity: float = 1.0
var can_look: bool = true
var can_walk: bool = true
## Both hands are full: slower, and no crouching.
var carrying: bool = false
## What is carried is as heavy as a server: slower still.
var heavy: bool = false
## How fast one walks here, times the pace of a room. Over open ground one strides out.
var pace: float = 1.0
## Where the ground is not flat: called with where the feet are, gives how high they should be.
var ground: Callable
## Something small is in the hand, and a short right click puts it away.
var holding: bool = false
## Where the hand is that holds it, or INF.
var hand_at := Vector3.INF

var _yaw: float = 0.0
var _pitch: float = 0.0
var _step_way := Vector3.ZERO
var _step_left: float = 0.0
var _step_given_up: bool = false    ## a key was pressed on the way: whoever walks by himself decides himself
var _step_look := Vector3.INF
var _walked: float = 0.0
var _bob: float = 0.0
var _camera: Camera3D
var _away: bool = false         # the camera has been borrowed, for sitting at a PC
var _is_sitting: bool = false
var _away_tween: Tween
var _body: CollisionShape3D
var _capsule: CapsuleShape3D
var _crouching: bool = false
var _crouch_toggle: bool = false   # C was pressed: stay down without holding a key
var _told_blocked: bool = false
var _eye: float = EYE_HEIGHT
var _eye_speed: float = 0.0
var _bends_to: Vector3 = Vector3.INF    # what he bends over
var _bends_near: float = 0.0
var _bend_looks: float = 0.0            # seconds left that his eyes stay on it, while his head goes down
var _bend: Vector3 = Vector3.ZERO       # how far his head is from where it is when he stands straight
var _bend_speed: Vector3 = Vector3.ZERO
## Which way he walks, whether anything stops him or not.
var wants: Vector3 = Vector3.ZERO
var _closer: float = 0.0   # 0 as usual, 1 all the way in
var _pressed_for: float = 0.0
var _looks_at: Callable              # something made him turn his head: where it is now
var _turning: Turning = Turning.NO
var _turn_clock: float = 0.0
var _turn_seconds: float = 0.0
var _turned_from: Vector2            # yaw and pitch when the turning began
var _looked_before: Vector2          # and what he was looking at when it happened
var _ladder: Dictionary = {}          # {"foot", "way", "out", "rung", "highest"} while he is on one
var _climbed: float = 0.0
var _climb_speed: float = 0.0
var _getting_on: float = 0.0
var _got_on_from := Vector3.ZERO
var _pushed: float = 0.0             # how far the mouse has moved against it


func _ready() -> void:
	_camera = get_node("Camera") as Camera3D
	_yaw = rotation.y
	_camera.position = Vector3(0, EYE_HEIGHT, 0)
	_body = get_node_or_null("Body") as CollisionShape3D
	if _body != null and _body.shape is CapsuleShape3D:
		# Its own copy, so changing the height here never changes the saved scene.
		_capsule = (_body.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		_body.shape = _capsule
	add_child(OwnShadow.new())


func is_crouching() -> bool:
	return _crouching


func camera() -> Camera3D:
	return _camera


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and _turning != Turning.NO:
		_pushed += motion.relative.length()
		if _pushed < GIVES_WAY:
			return
		_turning = Turning.NO
	if motion != null and can_look and not _away and Pointer.is_held():
		_step_look = Vector3.INF
		# What is seen moves as far under the hand however close it is.
		var turn: float = 0.0022 * sensitivity * tan(deg_to_rad(_camera.fov * 0.5)) / tan(deg_to_rad(FOV * 0.5))
		_yaw -= motion.relative.x * turn
		_pitch = clampf(_pitch - motion.relative.y * turn, -1.35, 1.35)
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_C:
		toggle_crouch()


func _process(delta: float) -> void:
	_turn(delta)
	if _away:
		_closer = 0.0
		return
	var down: bool = can_look and not carrying and Pointer.is_held() and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	_pressed_for = _pressed_for + delta if down else 0.0
	var wanted: float = 1.0 if down and (not holding or _pressed_for >= TAP) else 0.0
	if _closer == wanted:
		return
	_closer = lerpf(_closer, wanted, 1.0 - exp(-CLOSE_SPEED * delta))
	if absf(_closer - wanted) < 0.002:
		_closer = wanted
	_camera.fov = lerpf(FOV, CLOSE_FOV, _closer)


## Something happens over there, and he looks before he has thought about it. `where` says where it is, for as
## long as he follows it. It ends with turn_back(), or at once when the mouse moves.
func turn_head(where: Callable, seconds: float) -> void:
	if _away or not can_look:
		return
	_looks_at = where
	_looked_before = Vector2(_yaw, _pitch)
	_pushed = 0.0
	_begin_turn(Turning.THERE, seconds)


## Back to what he was looking at, when nobody has taken over the view in the meantime.
func turn_back(seconds: float) -> void:
	if _turning != Turning.THERE:
		return
	if seconds <= 0.0:
		_turning = Turning.NO
		return
	_begin_turn(Turning.BACK, seconds)


func is_turning() -> bool:
	return _turning != Turning.NO


func _begin_turn(way: Turning, seconds: float) -> void:
	_turning = way
	_turn_clock = 0.0
	_turn_seconds = seconds
	_turned_from = Vector2(_yaw, _pitch)


## A head is heavy: it starts slowly, goes a little too far and settles.
func _turn(delta: float) -> void:
	if _turning == Turning.NO:
		return
	if _away or not can_look:
		_turning = Turning.NO
		return
	_turn_clock += delta
	var t: float = _turn_clock / _turn_seconds
	var part: float = smoothstep(0.0, 1.0, t)
	var to: Vector2 = _looked_before
	if _turning == Turning.THERE:
		part += 0.035 * sin(clampf(t - 0.75, 0.0, 1.0) * PI) * (1.0 if t > 0.75 else 0.0)
		var way: Vector3 = _looks_at.call() as Vector3 - _camera.global_position
		to = Vector2(atan2(-way.x, -way.z), clampf(atan2(way.y, Vector2(way.x, way.z).length()), -1.35, 1.35))
	_yaw = _turned_from.x + angle_difference(_turned_from.x, to.x) * part
	_pitch = lerpf(_turned_from.y, to.y, part)
	if _turning == Turning.BACK and t >= 1.0:
		_turning = Turning.NO


## Stand at a place and look along its -Z, as at the start of an evening.
func place_at(where: Transform3D) -> void:
	global_position = where.origin
	_yaw = where.basis.get_euler().y
	_pitch = 0.0
	rotation.y = _yaw
	velocity = Vector3.ZERO
	_crouch_toggle = false


## Somebody who carries the other end of something is led by it: put here, and turned this much further.
func led(to: Vector3, yaw_more: float, pitch_more: float = 0.0) -> void:
	global_position = to
	velocity = Vector3.ZERO
	_yaw += yaw_more
	_pitch = clampf(_pitch + pitch_more, -1.35, 1.35)


func looks() -> Vector2:
	return Vector2(_yaw, _pitch)


## A step toward something that is just out of reach.
func step_to(point: Vector3, reach: float = INF, look_at_it := Vector3.INF) -> void:
	if not _ladder.is_empty():
		return
	_step_given_up = false
	_step_way = Vector3(point.x - global_position.x, 0, point.z - global_position.z).normalized()
	# One click is enough: as far as it takes to have it within reach.
	_step_left = clampf((_camera.global_position.distance_to(point) - reach + 0.2) / WALK_SPEED + 0.1, STEP_SECONDS, STEP_SECONDS * 4.0)
	# What the eyes rested on stays in the middle of the view on the way there.
	var eye: Transform3D = _camera.global_transform
	_step_look = look_at_it if look_at_it != Vector3.INF else eye.origin - eye.basis.z * eye.origin.distance_to(point)


## Bend over something low: the head goes down to it and the feet stay. [near] is how close the eyes come. It ends when he walks.
func bend_over(point: Vector3, near: float) -> void:
	_bends_to = point
	_bends_near = near
	_bend_looks = 0.8


func straighten() -> void:
	_bends_to = Vector3.INF


## How far his head has gone, in metres.
func bent() -> float:
	return _bend.length()


func _update_bend(delta: float) -> void:
	var target := Vector3.ZERO
	if _bends_to != Vector3.INF:
		var head: Vector3 = global_position + Vector3(0, _eye, 0)
		var way: Vector3 = _bends_to - head
		target = way.normalized() * clampf(way.length() - _bends_near, 0.0, BENDS_MOST)
		var ask := PhysicsRayQueryParameters3D.create(head, head + target * 1.3, collision_mask, [get_rid()])
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ask)
		if not hit.is_empty():
			target = target.limit_length(maxf(head.distance_to(hit["position"] as Vector3) - 0.20, 0.0))
	_bend_speed += ((target - _bend) * EYE_SPRING - _bend_speed * EYE_DAMPING) * delta
	_bend += _bend_speed * delta
	if _bends_to == Vector3.INF or _bend_looks <= 0.0 or _away:
		return
	_bend_looks -= delta
	var to: Vector3 = _bends_to - (global_position + Vector3(0, _eye, 0) + _bend)
	var flat: float = Vector2(to.x, to.z).length()
	var eased: float = 1.0 - exp(-14.0 * delta)
	if flat > 0.15:
		_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), eased)
	_pitch = lerpf(_pitch, clampf(atan2(to.y, flat), -1.35, 1.35), eased)


func is_stepping() -> bool:
	return _step_left > 0.0


func gave_up_stepping() -> bool:
	return _step_given_up


## Up on the lowest rung of a ladder. `out` is the side one stands on, `highest` how far along it the feet get, and `first` how far
## along it the lowest rung is.
func climb_on(foot: Vector3, top: Vector3, out: Vector3, rung: float, highest: float, first: float) -> void:
	_ladder = {"foot": foot, "way": (top - foot).normalized(), "out": out, "rung": rung, "highest": highest, "first": first}
	_climbed = rung
	_climb_speed = 0.0
	_getting_on = 1.0
	_got_on_from = global_position
	_step_left = 0.0
	_crouch_toggle = false
	velocity = Vector3.ZERO


## The ladder he is on, as climb_on() was told, with `way` for where it goes. Empty on the ground.
func ladder() -> Dictionary:
	return _ladder


func is_climbing() -> bool:
	return not _ladder.is_empty()


## Metres of ladder below the feet.
func climbed_so_far() -> float:
	return _climbed


## Off it, wherever on it he is.
func stop_climbing() -> void:
	if _ladder.is_empty():
		return
	var out: Vector3 = _ladder["out"]
	var foot: Vector3 = _ladder["foot"]
	_ladder = {}
	var stand: Vector3 = foot + out * 0.72
	global_position = Vector3(stand.x, float(ground.call(stand)) if ground.is_valid() else stand.y, stand.z)
	velocity = Vector3.ZERO
	got_off.emit()


## W up and S down, one rung after the other: the body rises quickest in the middle of a step, and leans over to the foot that carries it.
func _climb(delta: float) -> void:
	var wish: float = 0.0
	if can_walk and not _away and _getting_on <= 0.0:
		wish = (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)
	var rung: float = _ladder["rung"]
	var part: float = _climbed / rung
	_climb_speed = move_toward(_climb_speed, wish * CLIMB_SPEED, 3.0 * delta)
	var was: int = floori(part + 0.5)
	_climbed = minf(_climbed + _climb_speed * (0.45 + 0.85 * absf(sin(part * PI))) * delta, float(_ladder["highest"]))
	if _climbed <= 0.02:
		stop_climbing()
		return
	if floori(_climbed / rung + 0.5) != was:
		climbed.emit(floori(_climbed / rung + 0.5))
	_getting_on = maxf(0.0, _getting_on - delta * 1.9)
	var stand: Vector3 = (_ladder["foot"] as Vector3) + (_ladder["way"] as Vector3) * _climbed + (_ladder["out"] as Vector3) * FROM_LADDER
	global_position = stand.lerp(_got_on_from, smoothstep(0.0, 1.0, _getting_on))
	if _away:
		return
	rotation.y = _yaw
	var lean: float = sin(_climbed / rung * PI)
	_camera.position = Vector3(0, _eye, 0) + global_basis.inverse() * ((_ladder["out"] as Vector3).cross(Vector3.UP) * lean * 0.022)
	_camera.rotation = Vector3(_pitch, 0, lean * 0.010)


func _physics_process(delta: float) -> void:
	if not _ladder.is_empty():
		_update_crouch(delta)
		_climb(delta)
		return
	var wish := Vector3.ZERO
	if can_walk and not _away:
		if Input.is_physical_key_pressed(KEY_W):
			wish.z -= 1.0
		if Input.is_physical_key_pressed(KEY_S):
			wish.z += 1.0
		if Input.is_physical_key_pressed(KEY_A):
			wish.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D):
			wish.x += 1.0
	if wish != Vector3.ZERO:
		straighten()
	if _step_left > 0.0 and wish != Vector3.ZERO:
		_step_left = 0.0
		_step_given_up = true
	if _step_left > 0.0:
		_step_left -= delta
		if wish == Vector3.ZERO and can_walk and not _away:
			if _step_look != Vector3.INF:
				var to: Vector3 = _step_look - _camera.global_position
				if Vector2(to.x, to.z).length() > 0.3:
					_yaw = atan2(-to.x, -to.z)
					_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.35, 1.35)
			wish = _step_way * Basis(Vector3.UP, _yaw)
	_update_crouch(delta)
	_update_bend(delta)
	wants = (Basis(Vector3.UP, _yaw) * wish).normalized()
	wish = wants * lerpf(WALK_SPEED, CROUCH_SPEED, crouch_amount()) * pace * ((0.5 if heavy else 0.72) if carrying else 1.0)
	var rate: float = ACCEL if wish.length() > 0.01 else BRAKE
	velocity.x = move_toward(velocity.x, wish.x, rate * delta)
	velocity.z = move_toward(velocity.z, wish.z, rate * delta)
	velocity.y = 0.0
	move_and_slide()
	_turn_the_shoulder(delta, wish.length())
	if ground.is_valid():
		global_position.y = lerpf(global_position.y, float(ground.call(global_position)), 1.0 - exp(-GROUND_SPEED * delta))
	var moved: float = Vector2(velocity.x, velocity.z).length() * delta
	_walked += moved
	if _walked >= STEP_LENGTH * sqrt(pace):
		_walked = 0.0
		stepped.emit()
	if not _away:
		rotation.y = _yaw
		_bob = lerpf(_bob, sin(_walked / (STEP_LENGTH * sqrt(pace)) * PI) * 0.018 * clampf(Vector2(velocity.x, velocity.z).length(), 0.0, 1.0), 0.3)
		_camera.position = Vector3(0, _eye - _bob, 0) + Basis(Vector3.UP, -_yaw) * _bend
		_camera.rotation = Vector3(_pitch, 0, 0)


## Whoever walks straight into the edge of a doorway turns a shoulder and goes through, instead of standing there with the nose against the wood.
## Only at a doorway: right beside him the way is free, and there is another edge on its far side. At the end of a desk he stands where he stopped.
func _turn_the_shoulder(delta: float, speed: float) -> void:
	if speed < 0.1 or not is_on_wall() or Vector2(velocity.x, velocity.z).length() > speed * 0.35:
		return
	for step: int in range(1, 8):
		var off: float = GIVES_SIDE * step / 7.0
		for side: Vector3 in [wants.cross(Vector3.UP), Vector3.UP.cross(wants)] as Array[Vector3]:
			if test_move(global_transform, side * off):
				continue
			var there: Transform3D = global_transform.translated(side * off)
			if test_move(there, wants * PAST_THE_EDGE) or not test_move(there.translated(wants * PAST_THE_EDGE * 0.5), side * DOORWAY):
				continue
			move_and_collide(side * minf(SIDE_SPEED * delta, off))
			return


## Move the view to a fixed place, for example in front of a monitor. `sits` when he sits down there. Otherwise only the eyes go,
## and nobody is there to throw a shadow.
func lean_to(view: Transform3D, fov: float, seconds: float, sits: bool = true) -> void:
	_away = true
	_is_sitting = sits
	velocity = Vector3.ZERO
	if _away_tween != null:
		_away_tween.kill()
	var from: Transform3D = _camera.global_transform
	_camera.top_level = true
	_camera.global_transform = from
	_away_tween = create_tween().set_parallel(true)
	_away_tween.tween_method(_blend_camera.bind(from, view), 0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_away_tween.tween_property(_camera, "fov", fov, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Give the view back to the body.
func lean_back(seconds: float) -> void:
	if not _away:
		return
	if _away_tween != null:
		_away_tween.kill()
	var from: Transform3D = _camera.global_transform
	var home: Transform3D = global_transform * Transform3D(Basis(Vector3.RIGHT, _pitch), Vector3(0, _eye, 0))
	_away_tween = create_tween().set_parallel(true)
	_away_tween.tween_method(_blend_camera.bind(from, home), 0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_away_tween.tween_property(_camera, "fov", FOV, seconds)
	_away_tween.chain().tween_callback(_camera_home)


## 0 standing, 1 fully down. Follows the eyes, so it is smooth.
func crouch_amount() -> float:
	return clampf((EYE_HEIGHT - _eye) / (EYE_HEIGHT - CROUCH_EYE_HEIGHT), 0.0, 1.0)


## What the C key does: stay down without holding anything, or come back up.
## Ignored while seated or while a sheet is open.
func toggle_crouch() -> void:
	if not can_walk or _away or carrying or not _ladder.is_empty():
		return
	if _crouch_toggle and not can_stand():
		blocked_standing.emit()
		return
	_crouch_toggle = not _crouch_toggle


## Go down or come up. Returns true if the state changed. Standing up is refused while
## something is in the way; blocked_standing is sent once for that try.
func set_crouch_wanted(wanted: bool) -> bool:
	if wanted == _crouching:
		if wanted:
			_told_blocked = false
		return false
	if not wanted and not can_stand():
		if not _told_blocked:
			_told_blocked = true
			blocked_standing.emit()
		return false
	_crouching = wanted
	_told_blocked = false
	if _capsule != null:
		_capsule.height = CROUCH_HEIGHT if wanted else STAND_HEIGHT
		_body.position.y = _capsule.height * 0.5
	return true


## True when there is room for the standing body where the player is now.
func can_stand() -> bool:
	if not _crouching or not is_inside_tree() or _capsule == null:
		return true
	# Only the part of the body that would be new: from crouching height to full height.
	var probe := CapsuleShape3D.new()
	probe.radius = _capsule.radius - 0.02
	probe.height = maxf(STAND_HEIGHT - CROUCH_HEIGHT + probe.radius * 2.0, probe.radius * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, STAND_HEIGHT - probe.height * 0.5, 0))
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _update_crouch(delta: float) -> void:
	if can_walk and not _away:
		set_crouch_wanted(not carrying and _ladder.is_empty() and (_crouch_toggle or Input.is_physical_key_pressed(KEY_CTRL)))
	var target: float = CROUCH_EYE_HEIGHT if _crouching else EYE_HEIGHT
	_eye_speed += ((target - _eye) * EYE_SPRING - _eye_speed * EYE_DAMPING) * delta
	_eye += _eye_speed * delta


func is_away() -> bool:
	return _away


func is_sitting() -> bool:
	return _away and _is_sitting


func _camera_home() -> void:
	_camera.top_level = false
	_away = false


func _blend_camera(t: float, from: Transform3D, to: Transform3D) -> void:
	_camera.global_transform = from.interpolate_with(to, t)
