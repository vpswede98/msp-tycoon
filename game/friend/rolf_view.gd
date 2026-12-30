class_name RolfView
extends ClinicPeople
## Rolf Westin, who owns the sawmill. He stands with a thumb behind his braces and does not move more than he
## has to: 45 years beside a saw teach one to keep still. Used like ClinicPeople.
##
## On Storgatan he has the plastic bag with the old switch in his right hand. It hangs from there, and swings a
## little after when he shifts his weight.
##
## His hands go with the words: he points at what he speaks of, and holds the hand out for what it costs, how far it
## is and what he wants to know. In between the thumb is back behind the strap.

const BAG := "res://assets/models/sawmill_bag.glb"
const BAG_HANGS := 0.30          ## metres from the hand to what is heavy in it

var has_bag: bool = false        ## set before he enters the tree

## What he can point at -> where it is in the room he stands in.
var stands_among: Dictionary[String, Vector3] = {}

## Words that ask for the open hand: money, measures and what he does not know.
const HELD_OUT: PackedStringArray = ["kronor", "metre", "hour", "?", "how", "don't know", "nothing", "bill", "pay", "cost", "bought"]
const ARM_OUT := 0.43            ## metres from the shoulder to the wrist when he points
const LEFT_HANGS: Array[Vector3] = [Vector3(0.286, 0.846, 0.050), Vector3(-0.06, -1.0, 0.22), Vector3(1.0, 0.0, 0.12)]

var _hands: Dictionary[String, Node3D] = {}   ## "LOpen" and so on
var _seen_in: Dictionary[String, int] = {}
var _to_show: Array[String] = []              ## for each sentence that is left: what he points at, "out", or nothing
var _hangs: bool = false

var _bag: Node3D
var _hand_was: Vector3
var _swing := Vector2.ZERO
var _swing_speed := Vector2.ZERO


func _init() -> void:
	who = Who.ROLF


func _begin() -> void:
	_look_away = Vector2(0.22, 0.04)
	for side: String in SIDES:
		for held: String in ["Open", "Point"]:
			var other: Node3D = _parts["Hand" + side + held]
			_parts.erase("Hand" + side + held)
			other.get_parent().remove_child(other)
			other.owner = null
			_parts["Hand" + side].add_child(other)
			other.transform = Transform3D.IDENTITY
			_hands[side + held] = other
		_hold(side, "")
	if has_bag:
		_bag = (load(BAG) as PackedScene).instantiate() as Node3D
		_bag.name = "Bag"
		add_child(_bag)


func _process(delta: float) -> void:
	super(delta)
	if _bag == null or not is_visible_in_tree():
		return
	# Half way down the fingers, where the handles lie.
	var hand: Vector3 = (_parts["HandR"] as Node3D).transform * ((_rest["FingersR"] - _rest["HandR"]) * 0.75)
	delta = minf(delta, 0.05)
	if delta > 0.0 and _hand_was != Vector3.ZERO:
		# A pendulum that is pulled along by the hand.
		var moved := Vector2(hand.x - _hand_was.x, hand.z - _hand_was.z) / BAG_HANGS
		_swing -= moved
		_swing_speed += (-_swing * (9.81 / BAG_HANGS) - _swing_speed * 1.9) * delta
		_swing += _swing_speed * delta
		_swing = _swing.limit_length(0.35)
	_hand_was = hand
	_bag.transform = Transform3D(Basis.from_euler(Vector3(-_swing.y, 0.38, _swing.x)), hand)


## What he does while nobody asks him anything.
func _act() -> void:
	var pick: float = _rng.randf()
	if pick < 0.34:
		_shift(0.008, 0.020)
		_next_act = _rng.randf_range(4.0, 10.0)
	elif pick < 0.62:
		# up at a corner, or down at whatever stands on the floor: is that how you have it
		_look(null, Vector2(_rng.randf_range(-0.7, 0.7), [-0.26, 0.06, 0.34][_rng.randi_range(0, 2)] as float))
		_next_act = _rng.randf_range(2.6, 6.5)
	elif pick < 0.88:
		_look(player, Vector2(0.0, 0.03))
		_next_act = _rng.randf_range(2.4, 5.0)
	else:
		# The thumb goes a little further down behind the strap.
		var left: Arm = _arms["L"]
		left.rest()
		_hangs = not _hangs
		if _hangs:   # or it has been there long enough, and hangs
			_hold("L", "Open")
			left.go(LEFT_HANGS[0], LEFT_HANGS[1], LEFT_HANGS[2])
		else:
			_hold("L", "")
			left.push(Vector3(0.03, -0.16, 0.05))
		_next_act = _rng.randf_range(4.0, 9.0)


## Which of the hands is at the end of the arm: "Open", "Point", or "" for the one that rests.
func _hold(side: String, held: String) -> void:
	# Not hidden with `visible`: the others hang on it.
	var own := _parts["Hand" + side] as MeshInstance3D
	if not _seen_in.has(side):
		_seen_in[side] = own.layers
	own.layers = _seen_in[side] if held == "" else 0
	for other: String in ["Open", "Point"]:
		_hands[side + other].visible = held == other


## What he is about to say. Called before say_started.
func goes_with(lines: Array) -> void:
	_to_show.clear()
	for line: Variant in lines:
		for sentence: String in _sentences(str(line)):
			_to_show.append(hand_for(sentence, stands_among.keys()))


static func _sentences(text: String) -> PackedStringArray:
	return text.replace("? ", "?|").replace(". ", ".|").split("|", false)


## What the hand does with a sentence: the place it points at, "out" for the open hand, or nothing.
static func hand_for(sentence: String, places: Array) -> String:
	var low: String = sentence.to_lower()
	var first: String = ""
	var at: int = low.length()
	for place: String in places:
		var found: int = low.find(place)
		if found >= 0 and found < at:
			at = found
			first = place
	if first != "":
		return first
	for word: String in HELD_OUT:
		if low.contains(word):
			return "out"
	return ""


## The arm goes out toward it as far as it can be turned, the right one for what is on his right.
func _point_at(place: String) -> void:
	var to: Vector3 = transform.affine_inverse() * stands_among[place]
	var angle: float = clampf(atan2(to.x, to.z), deg_to_rad(-100.0), deg_to_rad(100.0))
	var side: String = "R" if angle < 0.0 and not has_bag else "L"
	var arm: Arm = _arms[side]
	angle = maxf(angle, deg_to_rad(-25.0)) if side == "L" else angle
	var way := Vector3(sin(angle), 0.0, cos(angle))
	_hold(side, "Point")
	arm.go(arm.shoulder + way * ARM_OUT + Vector3(0, -0.13, 0), way + Vector3(0, 0.10, 0), Vector3(way.z * arm.out * 0.35, 1.0, -way.x * arm.out * 0.35))


func _both_rest() -> void:
	_hangs = false
	for side: String in SIDES:
		_hold(side, "")
		_arms[side].rest()


func say_ended() -> void:
	super()
	_to_show.clear()
	_both_rest()


## While he talks: one hand for a sentence, and otherwise the head.
func _beat() -> void:
	if not _to_show.is_empty():
		var shown: String = _to_show.pop_front()
		_both_rest()
		if stands_among.has(shown):
			_point_at(shown)
		elif shown == "out":
			_hold_out()
		else:
			_pitch.push(_rng.randf_range(0.4, 0.9))
		_next_beat = _rng.randf_range(1.9, 2.8)
		return
	var left: Arm = _arms["L"]
	var pick: float = _rng.randf()
	_next_beat = _rng.randf_range(1.3, 3.0)
	if left.springs[0].goal != left.wrist.x or _arms["R"].springs[0].goal != _arms["R"].wrist.x:
		_both_rest()
	elif pick < 0.24:
		_hold_out()
		_next_beat = _rng.randf_range(0.8, 1.5)
	elif pick < 0.70:
		_pitch.push(_rng.randf_range(0.4, 0.9))
	else:
		_tilt.goal = _rng.randf_range(-0.05, 0.05)


## The flat of the hand, a short way out: that is how much it cost.
func _hold_out() -> void:
	var left: Arm = _arms["L"]
	_hold("L", "Open")
	left.go(left.wrist + Vector3(0.09, -0.06, 0.15), Vector3(-0.12, 0.10, 1.0), Vector3(0.45, -0.85, 0.05))
