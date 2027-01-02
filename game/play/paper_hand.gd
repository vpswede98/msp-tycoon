class_name PaperHand
extends Node3D
## One paper in the player's hands, held up to be read: it comes up from where it lay, follows the eyes a little after them, and goes back to where it lay. The two
## hands hold it by its lower corners. It decides nothing; whoever takes a paper says how large it is and where it goes back to.

const SHARE := 0.84                 ## of the height of the view, for the paper that is read
const ENVELOPE_AWAY := 0.34         ## metres at least, for what is only looked at: closer, the hands fill the picture and the sleeves go past the eyes
const LIFTED := 0.050               ## and that far over the middle of the view, so that the words at the foot of the screen have room
const PINCH := "res://assets/models/own_hand_plug.glb"
const UP_SECONDS := 0.46
const DOWN_SECONDS := 0.40
const FOLLOWS := 16.0
const LEAN := deg_to_rad(-5.0)      ## the upper edge is a little further away than the lower
const BOW := 0.05                   ## metres it is lifted before it comes towards the eyes

signal put_down

var paper: Node3D
## Turned round its upright middle, in radians: the back of an envelope.
var turned: float = 0.0
## Held up to the mouth, 0 to 1, with its upper edge first, and how far it has been drawn past that, from one end of the edge to the other.
var nearer: float = 0.0
var along: float = 0.0
var _size := Vector2.ONE
var _share: float = SHARE
var _lifted: float = LIFTED
var _aside: float = 0.0
var _home := Transform3D.IDENTITY   ## in what it lies on
var _home_in: Node3D
var _hands: DeskHands
var _eye: Camera3D
var _up: float = 0.0
var _goes_up: bool = false
var _view := Transform3D.IDENTITY   ## where it is now, seen from the eyes
var _from := Transform3D.IDENTITY   ## where it was when it began to move, seen from the eyes


func setup(eye: Camera3D) -> void:
	_eye = eye
	_hands = DeskHands.new()
	_hands.name = "PaperHands"
	add_child(_hands)


## `size` is the paper as it is held, in metres, with its face along +Z and its top along +Y. It goes back to `home`, in what it hangs under.
## `aside` is in heights of the view, to the right.
func take(what: Node3D, size: Vector2, home: Transform3D, share: float = SHARE, lifted: float = LIFTED, aside: float = 0.0) -> void:
	drop()
	paper = what
	turned = 0.0
	nearer = 0.0
	along = 0.0
	_home_in = what.get_parent() as Node3D
	_home = home
	_goes_up = true
	_up = 0.0
	_from = _eye.global_transform.affine_inverse() * what.global_transform
	_view = _from
	InArms.light(what)
	_hold(size, share, lifted, aside)


func _hold(size: Vector2, share: float, lifted: float, aside: float) -> void:
	_size = size
	_share = share
	_lifted = lifted
	_aside = aside
	var out: float = size.x * 0.5 - 0.008
	var low: float = -size.y * 0.5 + minf(0.034, size.y * 0.22)
	var grips: Array[Transform3D] = []
	for side: float in [1.0, -1.0]:
		grips.append(Transform3D(Basis(Vector3.BACK, side * 0.30) * Basis(Vector3.RIGHT, deg_to_rad(78.0)), Vector3(out * side, low, 0.0)))
	_hands.hold_with(PINCH, grips)


func is_holding() -> bool:
	return paper != null and is_instance_valid(paper)


## It is up, and can be read.
func is_up() -> bool:
	return is_holding() and _goes_up and _up >= 1.0


func is_on_its_way_down() -> bool:
	return is_holding() and not _goes_up


## Back to where it lay.
func put_back() -> void:
	if not is_holding() or not _goes_up:
		return
	_goes_up = false
	_from = _view * Transform3D(Basis(Vector3.UP, turned), Vector3.ZERO)
	turned = 0.0
	_up = 1.0
	_hands.leave()


## It is laid somewhere else: `there` is in what it hangs under.
func goes_to(there: Transform3D) -> void:
	_home = there


## At once, when the room goes, or when something else is taken.
func drop() -> void:
	if is_holding():
		InArms.let_go(paper)
		paper.transform = _home
	paper = null
	_up = 0.0
	if _hands != null:
		_hands.drop()


## It is handed over to something else that moves it: it stays where it is.
func let_go() -> void:
	if is_holding():
		InArms.let_go(paper)
	paper = null
	_up = 0.0
	_hands.leave()


## Where a paper of this size is held, seen from the eyes: it fills its share of the height of the view on every screen.
func _held_at() -> Transform3D:
	var half: float = tan(deg_to_rad(_eye.fov) * 0.5)
	var away: float = maxf(_size.y / (_share * 2.0 * half), ENVELOPE_AWAY if _share < 0.6 else 0.16)
	var high: float = 2.0 * half * away
	var there := Transform3D(Basis(Vector3.RIGHT, LEAN), Vector3(_aside * high, _lifted * high, -away))
	if nearer <= 0.0:
		return there
	var mouth := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(58.0)), Vector3(lerpf(0.055, -0.055, along), -0.112 - _size.y * 0.20, -0.105 - _size.y * 0.30))
	return there.interpolate_with(mouth, nearer)


## Where it is now in the world, without how it is turned.
func frame() -> Transform3D:
	return _eye.global_transform * _view


func process(delta: float) -> void:
	if not is_holding():
		return
	var eye: Transform3D = _eye.global_transform
	_up = clampf(_up + delta / (UP_SECONDS if _goes_up else -DOWN_SECONDS), 0.0, 1.0)
	var way: float = smoothstep(0.0, 1.0, _up)
	var over: Vector3 = eye.basis.inverse() * Vector3.UP * sin(PI * way) * BOW
	if not _goes_up:
		var lies: Transform3D = eye.affine_inverse() * (_home_in.global_transform * _home)
		_view = lies.orthonormalized().interpolate_with(_from.orthonormalized(), way)
		_view.origin += over
	elif _up < 1.0:
		_view = _from.orthonormalized().interpolate_with(_held_at(), way)
		_view.origin += over
	else:
		_view = _view.interpolate_with(_held_at(), clampf(delta * FOLLOWS, 0.0, 1.0))
	paper.global_transform = eye * _view * Transform3D(Basis(Vector3.UP, turned), Vector3.ZERO)
	if _goes_up:
		_hands.follow(eye * _view, clampf(_up * 1.5 - 0.5, 0.0, 1.0), _eye)
	elif _up <= 0.0:
		InArms.let_go(paper)
		paper.transform = _home
		paper = null
		put_down.emit()
