class_name AuctionPeople
extends ClinicPeople
## Somebody at the auction: AuctionPeople.new(AuctionPeople.Person.PO). Used like ClinicPeople, and faces +Z like everybody. Majvor, the man in the blue jacket,
## Ann-Christine and P-O stand. The clerk sits: the edge of his table is 0.27 in front of the node and its top at 0.72; his chair and his pad come with him.
## The eight of the crowd move little, and never in step.
##
##   look_at_point(p)     they look there until look_at_nobody()
##   raise_hand()         a bid. talk(seconds) or say_started() and say_ended()
##   lift_hammer(), strike()     Majvor. strike() says how many seconds it takes to the wood, and `struck` comes when it is there
##   write(seconds)       the clerk
##
## Whoever stands turns round on their feet when what they look at is behind them, and so turns the node, and goes back afterwards. The man in the blue jacket
## does not while he has the sack truck in his hand.

## The hammer has met the wood.
signal struck

enum Person { MAJVOR, CLERK, JACKET, HARBOUR, PO, CROWD_1, CROWD_2, CROWD_3, CROWD_4, CROWD_5, CROWD_6, CROWD_7, CROWD_8 }
enum Hammer { REST, UP, DRAWN, FALLS, BOUNCES }

const FILES: Dictionary[Person, String] = {
	Person.MAJVOR: "auction_majvor", Person.CLERK: "auction_clerk", Person.JACKET: "auction_jacket", Person.HARBOUR: "auction_harbour", Person.PO: "auction_po",
	Person.CROWD_1: "auction_crowd_1", Person.CROWD_2: "auction_crowd_2", Person.CROWD_3: "auction_crowd_3", Person.CROWD_4: "auction_crowd_4",
	Person.CROWD_5: "auction_crowd_5", Person.CROWD_6: "auction_crowd_6", Person.CROWD_7: "auction_crowd_7", Person.CROWD_8: "auction_crowd_8",
}
const TRUCK := "res://assets/models/auction_sack_truck.glb"
## Whose voice in PlaceMix.VOICES. The crowd have none.
const VOICE: Dictionary[Person, String] = {Person.MAJVOR: "majvor", Person.CLERK: "auction_clerk", Person.JACKET: "blue_jacket", Person.HARBOUR: "ann_christine", Person.PO: "p_o"}
## How the head is held in the model itself, as in ClinicPeople.HELD: yaw toward their left, and down.
const HOLDS: Dictionary[Person, Vector2] = {
	Person.MAJVOR: Vector2(0.09, -0.05), Person.CLERK: Vector2(-0.07, 0.16), Person.JACKET: Vector2(0.12, 0.03), Person.HARBOUR: Vector2(-0.10, -0.02), Person.PO: Vector2(0.07, 0.14),
	Person.CROWD_1: Vector2(0.10, -0.07), Person.CROWD_2: Vector2(-0.05, 0.26), Person.CROWD_3: Vector2(0.16, -0.03), Person.CROWD_4: Vector2(-0.10, 0.12),
	Person.CROWD_5: Vector2(0.14, 0.07), Person.CROWD_6: Vector2(0.17, 0.05), Person.CROWD_7: Vector2(-0.17, -0.05), Person.CROWD_8: Vector2(0.12, 0.17),
}
const PACE: Dictionary[Person, float] = {
	Person.MAJVOR: 1.2, Person.CLERK: 1.15, Person.JACKET: 0.78, Person.HARBOUR: 0.95, Person.PO: 0.68,
	Person.CROWD_1: 0.72, Person.CROWD_2: 0.80, Person.CROWD_3: 0.66, Person.CROWD_4: 1.15, Person.CROWD_5: 0.74, Person.CROWD_6: 1.05, Person.CROWD_7: 0.86, Person.CROWD_8: 0.92,
}
## Where they look when nothing is going on: yaw toward their left, and down.
const LOOKS: Dictionary[Person, Vector2] = {
	Person.MAJVOR: Vector2(0.10, 0.10), Person.CLERK: Vector2(-0.22, 0.50), Person.JACKET: Vector2(0.35, 0.12), Person.HARBOUR: Vector2(-0.15, 0.02), Person.PO: Vector2(0.30, 0.16),
	Person.CROWD_1: Vector2(0.12, 0.02), Person.CROWD_2: Vector2(0.0, 0.42), Person.CROWD_3: Vector2(0.15, -0.02), Person.CROWD_4: Vector2(-0.10, 0.22),
	Person.CROWD_5: Vector2(0.20, 0.04), Person.CROWD_6: Vector2(0.30, 0.24), Person.CROWD_7: Vector2(-0.25, 0.02), Person.CROWD_8: Vector2(0.05, 0.36),
}
const NOWHERE := Vector3.INF
## The render layer only they are on, for what the walls throw back at the five who are talked to. See "Characters" in docs/ART_DIRECTION.md.
const PEOPLE_LAYER := 1 << 12
const BOUNCE := 0.22
const TURN_AT := 1.10             ## further round than this they turn with their feet
const TURN_LEAVES := 0.30         ## and leave this much of it to the neck
const TURN_AFTER := 0.28          ## seconds before they know that it is worth it
const BACK_AFTER := 2.2
const INTO_THE_MUG := 0.62        ## how far down P-O's head goes
const STEP_TURN := 0.55           ## one step, radians
const STEP_LIFT := 0.026
const FALL_SECONDS := 0.095       ## the hammer, from up there to the wood
const DRAW_SECONDS := 0.16        ## it goes a little further up first
const LIFT_SECONDS := 0.55

@export var person: Person = Person.MAJVOR
## The sack truck belongs to the man in the blue jacket. Without it that hand hangs down.
@export var with_truck: bool = true:
	set(value):
		with_truck = value
		_show_truck()
## Somebody else who moves as `person` does, out of a model with the same parts: its name in assets/models. Empty is `person` as they are.
@export var looks_like: String = ""

var _point: Vector3 = NOWHERE
var _aside: float = 0.0           # seconds left of looking at something of their own although there is a point
var _raised: float = 0.0          # seconds left with a hand up
var _raised_side: String = "R"
var _bends: Dictionary[String, Vector3] = {}
var _talk_left: float = 0.0

var _turn_from: float = 0.0
var _turn_by: float = 0.0
var _turn_time: float = 0.0
var _turn_long: float = 0.0
var _stood: float = 0.0           # how they stood before something made them turn
var _away: bool = false
var _wait: float = 0.0
var _doing: bool = false          # their hands are busy with something, and have to be put back
var _breath_rate: float = 1.0

var _hammer: Hammer = Hammer.REST
var _hammer_time: float = 0.0
var _fall_from: Array[Vector3] = []
var _fall_to: Array[Vector3] = []

var _truck: Node3D
var _hanging: Node3D              # the keys, or the pass
var _hanging_from: String = "Torso"
var _swing: JockeStandingView.Spring
var _swing_side: JockeStandingView.Spring
var _mug_tilt: JockeStandingView.Spring
var _bounce: OmniLight3D


func _init(somebody: Person = Person.MAJVOR) -> void:
	person = somebody


## As ClinicPeople does it, with their own tables: the crowd have only a right arm.
func _ready() -> void:
	_rng.seed = 20081129 + int(person) * 1613
	_clock = _rng.randf_range(0.0, 200.0)          # nobody breathes with somebody else, nor as fast
	_breath_rate = _rng.randf_range(0.80, 1.25)
	var model: Node3D = (load("res://assets/models/%s.glb" % (looks_like if looks_like != "" else FILES[person])) as PackedScene).instantiate() as Node3D
	add_child(model)
	for node: Node in model.find_child("Torso", true, false).get_parent().get_children():
		if node is Node3D:
			_parts[node.name] = node as Node3D
			_rest[node.name] = (node as Node3D).position
	_eyes = _rest["Eyes"]
	var pace: float = PACE[person]
	_sway = _spring(0.65 * pace, 0.72)
	_lean = _spring(0.70 * pace, 0.78)
	_roll = _spring(0.70 * pace, 0.66)
	_twist = _spring(0.75 * pace, 0.82)
	_yaw = _spring(1.30 * pace, 0.80)
	_pitch = _spring(1.35 * pace, 0.76)
	_tilt = _spring(0.95 * pace, 0.70)
	_shrug = _spring(0.90 * pace, 0.70)
	_swing = _spring(1.9, 0.12)
	_swing_side = _spring(1.6, 0.15)
	_mug_tilt = _spring(1.1, 0.75)
	for side: String in SIDES:
		if _parts.has("UpperArm" + side):
			_arms[side] = _make_arm(side, pace)
			_bends[side] = _arms[side].bend
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers |= PEOPLE_LAYER
	_begin()
	_settle()


func _begin() -> void:
	_side = -1.0 if _rng.randf() < 0.5 else 1.0
	_look_away = LOOKS[person]
	_next_act = _rng.randf_range(0.4, 2.5) if is_named() else _rng.randf_range(1.0, 11.0)
	match person:
		Person.JACKET:
			_hanging = _parts["Keys"]
			_truck = (load(TRUCK) as PackedScene).instantiate() as Node3D
			_truck.name = "SackTruck"
			# Its right grip lies under his left hand, and it stands a little askew.
			_truck.transform = Transform3D(Basis(Vector3.UP, -0.10), Vector3(0.592, 0.0, 0.293))
			add_child(_truck)
			_show_truck()
		Person.PO:
			_hanging = _parts["Pass"]
	if is_named():
		_bounce = OmniLight3D.new()
		_bounce.name = "WallBounce"
		_bounce.light_color = Color("a9b4bd")
		_bounce.light_energy = BOUNCE
		_bounce.light_specular = 0.0
		_bounce.light_volumetric_fog_energy = 0.0
		_bounce.light_indirect_energy = 0.0
		_bounce.light_cull_mask = PEOPLE_LAYER
		_bounce.shadow_enabled = false
		_bounce.omni_range = 2.4
		_bounce.omni_attenuation = 0.8
		_bounce.position = Vector3(0.5, _eyes.y - 0.15, 1.35)
		add_child(_bounce)


# ---------------------------------------------------------------------------
# What the game uses

func is_named() -> bool:
	return int(person) <= int(Person.PO)


## How much the walls throw back at their faces. More, and they are no longer dark against the windows.
func set_bounce(energy: float) -> void:
	if _bounce != null:
		_bounce.light_energy = energy


## A place in the room, in its own coordinates. It holds until look_at_nobody(), but now and then they look at something of their own.
func look_at_point(p: Vector3) -> void:
	if p == NOWHERE:
		look_at_nobody()
		return
	if _point == NOWHERE or _point.distance_to(p) > 0.5:
		_aside = 0.0
	_point = p


## Back to their own, and to how they stood.
func look_at_nobody() -> void:
	if _point != NOWHERE:
		_point = NOWHERE
		_look_away = LOOKS[person]


## They speak for so long, or until say_ended().
func talk(seconds: float = 0.0) -> void:
	say_started()
	_talk_left = seconds


func say_ended() -> void:
	super()
	_talk_left = 0.0


## A bid. It goes up at once and stays up long enough to be counted, and comes down when nobody looks at it any more.
func raise_hand(seconds: float = 1.5) -> void:
	if person == Person.MAJVOR:
		lift_hammer()
		return
	_raised_side = "L" if person == Person.PO else "R"
	_raised = seconds
	var arm: Arm = _arms[_raised_side]
	_swift(arm, {Person.JACKET: 0.90, Person.HARBOUR: 1.30}.get(person, 0.45 + 0.65 * PACE[person]) as float, 0.70)
	match person:
		Person.JACKET:
			# Wide, flat and beside his ear, with both watches out of the sleeve. He does not hurry.
			_reach(arm, Vector3(-0.430, 1.730, 0.120), Vector3(-0.06, 1.0, 0.12), Vector3(-0.10, 0.10, -1.0), Vector3(-1.0, -0.55, 0.15))
			_roll.goal = 0.045
			_lean.goal = -0.035
			_swing.push(1.6)
		Person.HARBOUR:
			# Straight up as at a ferry, and the catalogue above that
			_reach(arm, Vector3(-0.235, 1.985, 0.085), Vector3(0.06, 1.0, 0.06), Vector3(-0.25, 0.0, -1.0), Vector3(-1.0, 0.0, 0.3))
			_shrug.push(0.25)
			_roll.goal = 0.05
		Person.CLERK:
			_reach(arm, Vector3(-0.300, 1.230, 0.180), Vector3(0.0, 1.0, 0.25), Vector3(-0.5, 0.2, -0.8), Vector3(-1.0, -0.6, 0.0))
		Person.PO:
			_reach(arm, Vector3(0.300, 1.360, 0.200), Vector3(0.0, 1.0, 0.25), Vector3(0.4, 0.2, -0.9), Vector3(1.0, -0.7, 0.0))
		_:
			var long: float = (arm.elbow - arm.shoulder).length() + (arm.wrist - arm.elbow).length()
			_reach(arm, arm.shoulder + Vector3(-0.30, 0.88, 0.20) * long, Vector3(0.0, 1.0, 0.10), Vector3(-0.15, 0.05, -1.0), Vector3(-1.0, -0.4, 0.2))
	_pitch.push(-0.5)


func has_hand_up() -> bool:
	return _raised > 0.0


## Majvor: it goes up and stays there. People stop talking.
func lift_hammer() -> void:
	if person != Person.MAJVOR or _hammer == Hammer.UP:
		return
	_hammer = Hammer.UP
	_hammer_time = 0.0
	_swift(_arms["R"], 1.7, 0.72)
	_reach(_arms["R"], Vector3(-0.285, 1.520, 0.100), Vector3(0.10, 0.62, 0.78), _across(Vector3(0.10, 0.62, 0.78), Vector3(-0.22, 0.86, -0.46)), Vector3(-1.0, -0.35, -0.25))
	_arms["L"].go(Vector3(0.105, 1.035, 0.262), _arms["L"].fingers, _arms["L"].back)
	_lean.goal = -0.03


## Majvor: down on the wood. Lifts it first when it is not up. How many seconds there are until it is heard.
func strike() -> float:
	if person != Person.MAJVOR or _hammer in [Hammer.DRAWN, Hammer.FALLS]:
		return 0.0
	var first: float = DRAW_SECONDS
	if _hammer != Hammer.UP:
		lift_hammer()
		first = LIFT_SECONDS
	elif _hammer_time < LIFT_SECONDS:
		first = maxf(LIFT_SECONDS - _hammer_time, DRAW_SECONDS)
	else:
		_arms["R"].push(Vector3(-0.1, 0.7, -0.35))
	_hammer = Hammer.DRAWN
	_hammer_time = first
	return first + FALL_SECONDS


## The clerk: a line on the pad, and then the next.
func write(seconds: float = 2.6) -> void:
	if person != Person.CLERK:
		return
	_busy = seconds
	_doing = true
	_next_stroke = 0.25
	_along_line = _rng.randf_range(0.0, 0.02)
	_look_aside(seconds, Vector2(-0.24, 0.58), true)
	_lean.goal = 0.05


# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var step: float = minf(delta, 0.1)
	_clock += step * (_breath_rate - 1.0)
	if _aside > 0.0:
		_aside -= step
		if _aside <= 0.0:
			_look_away = LOOKS[person] + Vector2(_rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.04, 0.04))
	if _talk_left > 0.0:
		_talk_left -= step
		if _talk_left <= 0.0:
			say_ended()
	if _raised > 0.0:
		_raised -= step
		if _raised <= 0.0:
			_put_down()
	_mind_the_feet(step)
	_go_round(step)
	if _hammer != Hammer.REST:
		_hammer_goes(step)
	for side: String in _arms:
		_arms[side].bend_now = _arms[side].bend_now.lerp(_bends[side], 1.0 - exp(-7.0 * step)).normalized()
	super(delta)


func _put_down() -> void:
	var arm: Arm = _arms[_raised_side]
	_swift(arm, 0.95 * PACE[person] + 0.25, 0.80)
	arm.rest()
	_bends[_raised_side] = arm.bend
	_roll.goal = 0.0
	_swing.push(-0.9)
	_next_act = maxf(_next_act, 0.8)


## The same arm with other springs: a bid is quicker than a shrug.
func _swift(arm: Arm, rate: float, damping: float) -> void:
	for i: int in arm.springs.size():
		var was: JockeStandingView.Spring = arm.springs[i]
		var now := JockeStandingView.Spring.new(rate, damping, was.value)
		now.goal = was.goal
		now.push(was._speed)
		_springs[_springs.find(was)] = now
		arm.springs[i] = now


func _reach(arm: Arm, wrist: Vector3, fingers: Vector3, back: Vector3, elbow_way: Vector3) -> void:
	arm.go(wrist, fingers.normalized(), back.normalized())
	_bends["L" if arm.out > 0.0 else "R"] = elbow_way.normalized()


## Which way the back of the right hand faces when what it holds points along `held`, out past the thumb.
func _across(fingers: Vector3, held: Vector3) -> Vector3:
	return fingers.cross(held).normalized()


func _hands_back() -> void:
	for side: String in _arms:
		if side == "R" and _hammer != Hammer.REST or side == _raised_side and _raised > 0.0:
			continue
		_arms[side].rest()
		_bends[side] = _arms[side].bend
	if person == Person.JACKET and not with_truck:
		_let_go()


func _show_truck() -> void:
	if _truck == null:
		return
	_truck.visible = with_truck
	_hands_back()
	if is_node_ready():
		_settle()


## Without the truck the left hand hangs as the right one does.
func _let_go() -> void:
	var right: Arm = _arms["R"]
	var other := Vector3(-1, 1, 1)
	_reach(_arms["L"], right.wrist * other + Vector3(0.0, 0.01, 0.03), right.fingers * other, right.back * other, right.bend * other)


# ---------------------------------------------------------------------------
# The hammer

func _hammer_goes(delta: float) -> void:
	var arm: Arm = _arms["R"]
	match _hammer:
		Hammer.UP:
			_hammer_time += delta
		Hammer.DRAWN:
			_hammer_time -= delta
			if _hammer_time <= 0.0:
				_hammer = Hammer.FALLS
				_hammer_time = -_hammer_time
				_fall_from = [arm.now(0), arm.now(3), arm.now(6)]
				_fall_to = _on_the_wood()
				_bends["R"] = Vector3(-1.0, -0.45, -0.35).normalized()
				_lean.goal = 0.05
				_pitch.push(1.2)
		Hammer.FALLS:
			_hammer_time += delta
			var t: float = clampf(_hammer_time / FALL_SECONDS, 0.0, 1.0)
			t = t * t * (1.6 - 0.6 * t)          # it falls faster and faster
			for k: int in 3:
				var now: Vector3 = _fall_from[k].lerp(_fall_to[k], t)
				for i: int in 3:
					arm.springs[k * 3 + i].value = now[i]
					arm.springs[k * 3 + i].goal = now[i]
			for spring: JockeStandingView.Spring in arm.springs:
				spring._speed = 0.0
			if _hammer_time >= FALL_SECONDS:
				_hammer = Hammer.BOUNCES
				_hammer_time = 0.0
				struck.emit()
		Hammer.BOUNCES:
			if _hammer_time == 0.0:
				# One picture with the wood against the wood, and then both hands give way.
				_swift(arm, 2.6, 0.42)
				arm.go(_fall_to[0] + Vector3(-0.012, 0.030, 0.0), _fall_to[1], _fall_to[2])
				arm.push(Vector3(0.0, 0.75, 0.0))
				_arms["L"].push(Vector3(0.0, -0.70, 0.0))
			_hammer_time += delta
			if _hammer_time > 0.70:
				_hammer = Hammer.REST
				_swift(arm, 1.0 * PACE[person], 0.80)
				_lean.goal = 0.0
				_hands_back()


## Where the right hand has to be for the side of the leg to lie on the piece of the seat, wherever the left hand has that now.
func _on_the_wood() -> Array[Vector3]:
	var left: Arm = _arms["L"]
	var holds: Basis = _frame(left.now(3), left.now(6)) * _frame(left.fingers, left.back).inverse()
	var wood: Vector3 = left.now(0) + holds * (_rest["BlockTop"] - left.wrist)
	var arm: Arm = _arms["R"]
	var held := Vector3(0.93, -0.06, 0.36).normalized()
	var fingers := Vector3(-0.30, -0.62, 0.72)
	fingers = (fingers - held * fingers.dot(held)).normalized()
	var back: Vector3 = _across(fingers, held)
	var turn: Basis = _frame(fingers, back) * _frame(arm.fingers, arm.back).inverse()
	return [wood + Vector3(0, 0.024, 0) - turn * (_rest["HammerHead"] - arm.wrist), fingers, back]


# ---------------------------------------------------------------------------
# What each of them does of their own accord

## `must`: their hands are there. Otherwise somebody who has been told where to look mostly stays with it.
func _look_aside(seconds: float, where: Vector2, must: bool = false) -> void:
	if not must and _point != NOWHERE and _rng.randf() < 0.75:
		return
	_look(null, where)
	_aside = seconds


func _act() -> void:
	var pick: float = _rng.randf()
	var arm: Arm = _arms["R"]
	match person:
		Person.MAJVOR:
			# She counts the room. Never still, and never moves more than her eyes need
			if pick < 0.62:
				_look_aside(_rng.randf_range(0.5, 1.3), Vector2(_rng.randf_range(-0.85, 0.85), _rng.randf_range(0.04, 0.18)))
				_next_act = _rng.randf_range(0.6, 1.8)
			elif pick < 0.84:
				_shift(0.008, 0.018)
				_next_act = _rng.randf_range(1.4, 3.2)
			elif _hammer == Hammer.REST:
				# the leg turns once in her hand
				arm.go(arm.wrist + Vector3(0.0, 0.012, 0.01), arm.fingers + Vector3(_rng.randf_range(-0.35, 0.35), 0.0, 0.0), arm.back)
				_next_act = _rng.randf_range(0.8, 1.6)
				_look_aside(0.6, Vector2(-0.30, 0.40))
			if pick < 0.62:
				_hands_back()
		Person.CLERK:
			if pick < 0.40:
				write(_rng.randf_range(1.6, 3.8))
				_next_act = _busy + _rng.randf_range(0.8, 3.0)
			elif pick < 0.68:
				_look_aside(_rng.randf_range(0.8, 2.2), Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0.0, 0.16)))
				_next_act = _rng.randf_range(1.6, 3.6)
			elif pick < 0.86:
				# straightens a back that is too long for the table
				_lean.goal = _rng.randf_range(-0.09, -0.04)
				_shrug.push(0.20)
				_next_act = _rng.randf_range(1.2, 2.4)
			else:
				_lean.goal = _rng.randf_range(0.0, 0.05)
				_arms["L"].go(_arms["L"].wrist + Vector3(0.03, 0.0, _rng.randf_range(-0.02, 0.03)), _arms["L"].fingers, _arms["L"].back)
				_next_act = _rng.randf_range(1.5, 3.5)
		Person.JACKET:
			if pick < 0.34:
				_shift(0.012, 0.030)
				_swing.push(_rng.randf_range(0.5, 1.4))
				_swing_side.push(_rng.randf_range(-1.0, 1.0))
				_next_act = _rng.randf_range(1.8, 4.4)
			elif pick < 0.66:
				# what is iron, and what is only painted like it
				_look_aside(_rng.randf_range(1.0, 2.4), Vector2(_rng.randf_range(-0.9, 0.9), _rng.randf_range(0.16, 0.40)))
				_next_act = _rng.randf_range(1.6, 3.8)
			elif pick < 0.84 and _raised <= 0.0:
				# The one watch, and then the other
				_reach(arm, Vector3(-0.110, 1.165, 0.330), Vector3(0.95, 0.10, 0.12), Vector3(-0.10, 0.50, 0.85), Vector3(-1.0, -0.5, 0.0))
				_look_aside(1.9, Vector2(-0.30, 0.62), true)
				_busy = 1.7
				_doing = true
				_next_act = _rng.randf_range(3.0, 5.0)
			else:
				_roll.goal = _rng.randf_range(-0.02, 0.03)
				_tilt.goal = _rng.randf_range(-0.07, 0.07)
				_next_act = _rng.randf_range(1.5, 3.0)
		Person.HARBOUR:
			if pick < 0.36:
				# taps the catalogue on her leg, twice
				arm.push(Vector3(0.45, 0.0, 0.0))
				_busy = 0.42
				_next_act = _rng.randf_range(1.8, 4.5)
			elif pick < 0.62:
				_look_aside(_rng.randf_range(1.2, 2.8), Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.16, 0.24)))
				_next_act = _rng.randf_range(2.2, 4.8)
			elif pick < 0.88:
				_shift(0.010, 0.024)
				_next_act = _rng.randf_range(2.4, 5.0)
			else:
				_lean.goal = _rng.randf_range(-0.03, 0.01)
				_next_act = _rng.randf_range(1.6, 3.4)
		Person.PO:
			if pick < 0.34:
				_into_the_mug(_rng.randf_range(2.2, 4.0))
				_next_act = _busy + _rng.randf_range(4.0, 9.0)
			elif pick < 0.60:
				# out through the window, for a while
				_look_aside(_rng.randf_range(2.4, 5.0), Vector2(_rng.randf_range(0.6, 1.0), 0.04))
				_next_act = _rng.randf_range(3.6, 7.0)
			elif pick < 0.82:
				_shift(0.006, 0.014)
				_swing.push(_rng.randf_range(0.3, 0.7))
				_next_act = _rng.randf_range(4.0, 8.0)
			else:
				_look_aside(_rng.randf_range(1.6, 3.2), Vector2(_rng.randf_range(-0.6, 0.2), _rng.randf_range(0.18, 0.34)))
				_next_act = _rng.randf_range(3.0, 6.0)
		_:
			_act_in_crowd(pick, arm)


func _act_in_crowd(pick: float, arm: Arm) -> void:
	_next_act = _rng.randf_range(4.5, 13.0)
	if pick < 0.24:
		_shift(0.006, 0.020)
		return
	if pick < 0.48:
		_look_aside(_rng.randf_range(1.4, 3.6), Vector2(_rng.randf_range(-0.75, 0.75), _rng.randf_range(-0.05, 0.26)))
		return
	if _raised > 0.0:
		return
	match person:
		Person.CROWD_1:
			if pick < 0.76:
				# the roll knocks on his other hand
				arm.push(Vector3(0.0, 0.30, -0.10))
				_next_act = _rng.randf_range(2.5, 7.0)
			else:
				_lean.goal = _rng.randf_range(-0.035, 0.015)       # up on the heels and down
		Person.CROWD_2:
			if pick < 0.74:
				# lower, further away, and then he gives up and brings it back
				arm.go(arm.wrist + Vector3(0.0, -0.030, 0.020), arm.fingers, arm.back)
				_busy = _rng.randf_range(1.4, 2.6)
				_doing = true
			else:
				_look_aside(_rng.randf_range(1.2, 2.4), Vector2(_rng.randf_range(-0.3, 0.3), 0.05))
		Person.CROWD_3:
			_shrug.push(0.16)
			_tilt.goal = _rng.randf_range(-0.05, 0.05)
		Person.CROWD_4:
			if pick < 0.76:
				# the bag has slid again
				_shrug.push(0.55)
				arm.push(Vector3(0.0, 0.35, 0.0))
				_roll.goal = _rng.randf_range(-0.03, 0.02)
				_next_act = _rng.randf_range(4.0, 8.0)
			else:
				_look_aside(_rng.randf_range(2.0, 4.0), Vector2(_rng.randf_range(-0.2, 0.2), 0.48))
		Person.CROWD_5:
			if pick < 0.68:
				# out of the pocket, over his nose, and back
				_reach(arm, Vector3(-0.040, 1.640, 0.220), Vector3(0.30, 0.92, 0.10), Vector3(-0.35, -0.10, 0.93), Vector3(-1.0, -0.7, 0.2))
				_pitch.goal += 0.06
				_busy = 0.9
				_doing = true
			else:
				_look_aside(_rng.randf_range(2.0, 4.5), Vector2(_rng.randf_range(-1.0, 1.0), 0.10))
		Person.CROWD_6:
			_next_act = _rng.randf_range(2.0, 6.0)
			if pick < 0.74:
				_pitch.push(_rng.randf_range(0.4, 0.9))             # yes. yes.
			else:
				_look_aside(_rng.randf_range(2.0, 4.0), Vector2(_rng.randf_range(0.3, 0.9), 0.36))
				_twist.push(0.2)
		Person.CROWD_7:
			if pick < 0.72:
				_shrug.push(0.20)                                   # it is heavier than it was at nine
				_roll.goal = _rng.randf_range(-0.03, 0.03)
			else:
				_tilt.goal = -0.12                                  # there is a leaf in her eye
		Person.CROWD_8:
			if pick < 0.76:
				_look_aside(_rng.randf_range(1.4, 2.8), Vector2(_rng.randf_range(-0.3, 0.4), 0.02))
				arm.go(arm.wrist + Vector3(0.0, -0.045, 0.01), arm.fingers, arm.back)
				_busy = 1.8
				_doing = true
			else:
				_pitch.goal += 0.05


## P-O: he lifts it as if he were going to, sees what is in it, and lowers it again.
func _into_the_mug(seconds: float) -> void:
	_busy = seconds
	_doing = true
	_next_stroke = 0.9
	_look_aside(seconds + 0.5, Vector2(-0.18, 0.86), true)
	var arm: Arm = _arms["R"]
	_reach(arm, Vector3(-0.128, 1.268, 0.186), arm.fingers + Vector3(0.0, -0.10, 0.0), arm.back, arm.bend)
	_mug_tilt.goal = 0.16
	_lean.goal = 0.05


func _work(delta: float) -> void:
	_next_stroke -= delta
	if _busy <= 0.0:
		if _doing:
			_put_back()
		return
	if _next_stroke > 0.0 or _raised > 0.0:
		return
	match person:
		Person.CLERK:
			# Figures: short, one at a time, and then a while before the next line
			_next_stroke = _rng.randf_range(0.08, 0.20)
			_along_line += _rng.randf_range(0.004, 0.010)
			if _along_line > 0.050:
				_along_line = 0.0
				_next_stroke = _rng.randf_range(0.30, 0.80)
			var right: Arm = _arms["R"]
			right.go(right.wrist + Vector3(-_along_line + 0.022, _rng.randf_range(0.0, 0.004), _rng.randf_range(-0.006, 0.006)), right.fingers, right.back)
		Person.PO:
			# round once, slowly. It has been cold since ten
			_next_stroke = _rng.randf_range(0.7, 1.2)
			_mug_tilt.goal = _rng.randf_range(0.05, 0.20)
		Person.HARBOUR:
			if _busy < 0.20:
				_next_stroke = 0.5
				_arms["R"].push(Vector3(0.35, 0.0, 0.0))


## Whatever they did with their hands is over, or somebody spoke to them in the middle of it.
func _put_back() -> void:
	_doing = false
	_mug_tilt.goal = 0.0
	_lean.goal = 0.0
	_hands_back()


## While they talk: what goes with the words.
func _beat() -> void:
	var pick: float = _rng.randf()
	var arm: Arm = _arms["R"]
	match person:
		Person.MAJVOR:
			_next_beat = _rng.randf_range(0.35, 0.95)
			if _hammer != Hammer.REST:
				_pitch.push(_rng.randf_range(0.3, 0.7))
			elif pick < 0.42:
				# the leg points at whoever it is about
				var way := Vector3(sin(_yaw.goal + _twist.goal), 0.0, cos(_yaw.goal + _twist.goal))
				_reach(arm, Vector3(-0.170, 1.120, 0.0) + way * 0.265, way + Vector3(0.0, 0.10, 0.0), _across(way + Vector3(0.0, 0.10, 0.0), Vector3(way.x * 0.5, 0.85, way.z * 0.5)), arm.bend)
			elif pick < 0.70:
				_pitch.push(_rng.randf_range(0.6, 1.2))
				_hands_back()
			else:
				_hands_back()
		Person.CLERK:
			_next_beat = _rng.randf_range(0.6, 1.4)
			if pick < 0.45:
				_look_aside(0.7, Vector2(-0.24, 0.56))           # what does it say
			else:
				_pitch.push(_rng.randf_range(0.3, 0.7))
		Person.JACKET:
			_next_beat = _rng.randf_range(0.8, 1.7)
			if _raised > 0.0 or pick > 0.72:
				_hands_back()
				_tilt.goal = _rng.randf_range(-0.09, 0.09)
			else:
				# weighs it, whatever it is, in an open hand
				_reach(arm, Vector3(-0.285, 1.075 + _rng.randf_range(-0.03, 0.04), 0.275), Vector3(0.10, 0.16, 1.0), Vector3(-0.15, -1.0, 0.14), Vector3(-0.8, -0.6, -0.4))
				arm.push(Vector3(0.0, -0.3, 0.0))
				_swing.push(0.4)
		Person.HARBOUR:
			_next_beat = _rng.randf_range(0.8, 1.6)
			if _raised > 0.0 or pick > 0.62:
				_hands_back()
				_pitch.push(_rng.randf_range(0.3, 0.8))
			else:
				# puts it down in the air in front of her: first this, then that
				_reach(arm, Vector3(-0.205 + _rng.randf_range(-0.05, 0.08), 1.150, 0.275), Vector3(0.18, 0.28, 1.0), Vector3(-0.95, 0.15, 0.10), arm.bend)
		Person.PO:
			# He says it to the floor, and looks up when it is over.
			_next_beat = _rng.randf_range(1.2, 2.6)
			if pick < 0.40:
				_look_aside(_rng.randf_range(0.8, 1.6), Vector2(_rng.randf_range(-0.2, 0.3), 0.42))
			elif pick < 0.70:
				_shrug.push(_rng.randf_range(0.10, 0.22))
			else:
				_tilt.goal = _rng.randf_range(-0.05, 0.05)
		_:
			_next_beat = _rng.randf_range(0.8, 2.2)
			_pitch.push(_rng.randf_range(0.2, 0.7))


# ---------------------------------------------------------------------------
# Where they look, and how they turn round

func _where() -> Vector3:
	if speaker != null and is_instance_valid(speaker) and speaker.is_inside_tree() and not _talking:
		return speaker.global_position
	var has_player: bool = player != null and is_instance_valid(player) and player.is_inside_tree()
	if _to_player and has_player and (_aside <= 0.0 or person != Person.PO):
		return player.global_position
	if _aside > 0.0:
		return NOWHERE
	if _point != NOWHERE:
		return _point
	if _talking and has_player:
		return player.global_position
	if _look_target != null and is_instance_valid(_look_target) and _look_target.is_inside_tree():
		return _look_target.global_position
	return NOWHERE


func _aim() -> void:
	var want: Vector2 = _look_away
	var at: Vector3 = _where()
	if at != NOWHERE:
		var to: Vector3 = global_transform.affine_inverse() * at - _eyes
		var angle: float = atan2(to.x, to.z)
		if absf(angle) > deg_to_rad(140.0) and _turned != 0.0:
			angle = absf(angle) * _turned
		else:
			_turned = signf(angle)
		want = Vector2(angle, -atan2(to.y, Vector2(to.x, to.z).length()))
	_twist.goal = clampf(want.x * (0.26 if _parts.has("Legs") else 0.20), -0.30, 0.30)
	_yaw.goal = clampf(want.x - _twist.goal - HOLDS[person].x, -HEAD_LIMIT, HEAD_LIMIT)
	_pitch.goal = clampf(want.y - _lean.goal - HOLDS[person].y, -UP_LIMIT, INTO_THE_MUG if person == Person.PO else DOWN_LIMIT)


## Do they have to turn round to see it? And when there is nothing left to see, back to how they stood.
func _mind_the_feet(delta: float) -> void:
	if not _parts.has("Legs") or _turn_time < _turn_long or person == Person.JACKET and with_truck:
		return
	var at: Vector3 = _where()
	if at == NOWHERE:
		_wait = _wait + delta if _away and _point == NOWHERE and not _talking else 0.0
		if _wait > BACK_AFTER:
			_away = false
			_turn(wrapf(_stood - rotation.y, -PI, PI))
		return
	var to: Vector3 = global_transform.affine_inverse() * at
	var angle: float = atan2(to.x, to.z)
	_wait = _wait + delta if absf(angle) > TURN_AT else 0.0
	if _wait > TURN_AFTER:
		if not _away:
			_stood = rotation.y
		_away = true
		_turn(angle - signf(angle) * TURN_LEAVES)


func _turn(by: float) -> void:
	_wait = 0.0
	_turn_from = rotation.y
	_turn_by = by
	_turn_time = 0.0
	_turn_long = (0.35 + 0.42 * ceilf(absf(by) / STEP_TURN)) / clampf(PACE[person], 0.75, 1.2)
	_swing.push(0.8)
	_swing_side.push(-signf(by))


## Round on their own feet, one after the other, and the hips over whichever is on the floor.
func _go_round(delta: float) -> void:
	if _turn_time >= _turn_long:
		return
	_turn_time = minf(_turn_time + delta, _turn_long)
	var t: float = _turn_time / _turn_long
	var steps: float = ceilf(absf(_turn_by) / STEP_TURN) + 1.0
	var way: float = t * steps
	# each step turns them a piece, and between two steps they stand
	var done: float = (floorf(way) + smoothstep(0.15, 0.95, way - floorf(way))) / steps
	rotation.y = _turn_from + _turn_by * done
	var lift: float = sin(clampf((way - floorf(way) - 0.10) / 0.80, 0.0, 1.0) * PI) * STEP_LIFT
	var left_first: bool = _turn_by > 0.0
	var left: bool = (int(way) % 2 == 0) == left_first
	_parts["ShoeL"].position.y = _rest["ShoeL"].y + (lift if left else 0.0)
	_parts["ShoeR"].position.y = _rest["ShoeR"].y + (0.0 if left else lift)
	_sway.goal = (-0.020 if left else 0.020)
	if t >= 1.0:
		rotation.y = wrapf(_turn_from + _turn_by, -PI, PI)
		_parts["ShoeL"].position = _rest["ShoeL"]
		_parts["ShoeR"].position = _rest["ShoeR"]
		_sway.goal = 0.0


# ---------------------------------------------------------------------------
# How the parts follow

func _pose() -> void:
	super()
	var torso: Transform3D = _parts["Torso"].transform * Transform3D(Basis.IDENTITY, -_rest["Torso"])
	if _hanging != null:
		# It hangs straight down from where it is hooked on, whatever he does, and swings.
		_hanging.transform = Transform3D(Basis(Vector3.UP, _twist.value) * Basis(Vector3.RIGHT, _swing.value * 0.35 + _lean.value * 0.3) * Basis(Vector3.BACK, _swing_side.value * 0.25),
				torso * _rest[_hanging.name])
	if _parts.has("Mug"):
		var held: Transform3D = _parts["HandR"].transform
		var off: Vector3 = _rest["Mug"] - _rest["HandR"]
		_parts["Mug"].transform = Transform3D(Basis(Vector3.UP, _twist.value) * Basis(Vector3.RIGHT, -_mug_tilt.value), held * off)


## As ClinicPeople does it. The crowd have one arm, and a hand on a sack truck stays there when the rest of him turns.
func _pose_arm(side: String, from_rest: Transform3D, breath: float) -> void:
	if not _arms.has(side):
		return
	var arm: Arm = _arms[side]
	if side == "L" and person == Person.JACKET and with_truck:
		var into: Transform3D = from_rest.affine_inverse()
		var shoulder: Vector3 = arm.shoulder + Vector3(0, _shrug.value, 0)
		var wrist: Vector3 = into * arm.now(0)
		var turn: Basis = into.basis * _frame(arm.now(3), arm.now(6)) * _frame(arm.fingers, arm.back).inverse()
		var fore: float = (arm.wrist - arm.elbow).length()
		var elbow: Vector3 = _bend(shoulder, wrist, (arm.elbow - arm.shoulder).length(), fore, arm.bend_now)
		var reach: Vector3 = elbow + (wrist - elbow).normalized() * fore
		_parts["UpperArmL"].transform = from_rest * Transform3D(_along(arm.elbow - arm.shoulder, elbow - shoulder, arm.bend, arm.bend_now), shoulder)
		_parts["ForearmL"].transform = from_rest * Transform3D(_along(arm.wrist - arm.elbow, reach - elbow, arm.bend, arm.bend_now), elbow)
		_parts["HandL"].transform = from_rest * Transform3D(turn, reach)
		return
	super(side, from_rest, breath)
