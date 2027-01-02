class_name DishAim
extends RefCounted
## How the antenna on the roof turns in somebody's hands. It is heavy and its two bolts sit half tight: there is a little slack before it comes along, it
## comes slower than the hands, it goes harder in some places than in others, and now and then it catches, and gives with a creak.
##
## Only the feel of it. What it hears where it looks is in Roofs.signal_at(), and what counts is what AimDishCommand was told.

signal creaked(hard: float)            ## it has come loose after a catch, 0 to 1

## Sideways and up, in degrees.
const PER_PIXEL := Vector2(0.040, 0.017)    ## of the mouse
const SLACK := Vector2(0.40, 0.18)          ## before it comes along
const AHEAD := Vector2(12.0, 4.0)           ## the hands get no further ahead of it than this
const FINISHES := Vector2(3.0, 1.2)         ## and whoever lets go in the middle of a pull has still pulled
const FASTEST := Vector2(7.5, 2.6)          ## degrees a second
const PULLS := 3.0                          ## how much faster it goes for each degree the hands are ahead
const GETS_GOING := Vector2(26.0, 9.0)      ## degrees a second, for each second
const CATCHES := Vector2(1.6, 3.8)          ## degrees between two places where it catches
const HOLDS_FOR := Vector2(0.06, 0.15)      ## seconds
const MOVES := 0.05                         ## slower than this it stands still

var at := Vector2.ZERO                      ## where it looks now: side, up
var speed := Vector2.ZERO
var held: bool = false

var _ahead := Vector2.ZERO                  # where the hands are, from where it is
var _caught: float = 0.0
var _to_catch: float = 2.4
var _most := Vector2(60.0, 8.0)
var _rng := RandomNumberGenerator.new()


func _init(side: float = 0.0, up: float = 0.0) -> void:
	at = Vector2(side, up)
	_most = Vector2(float(Roofs.value("most")["side"]), float(Roofs.value("most")["up"]))
	_rng.seed = 1974


## The mouse has gone this far, in pixels. To the right turns it to the right, and up tips it up.
func pull(way: Vector2, sensitivity: float = 1.0) -> void:
	held = true
	_ahead += Vector2(way.x * PER_PIXEL.x, -way.y * PER_PIXEL.y) * sensitivity
	_ahead = _ahead.clamp(-AHEAD - SLACK, AHEAD + SLACK)


## The slack that has been taken up stays taken up, so that many small pulls the same way turn it as far as a long one.
func let_go() -> void:
	held = false
	_ahead = _ahead.clamp(-FINISHES - SLACK, FINISHES + SLACK)


## True while it has turned.
func step(delta: float) -> bool:
	if _caught > 0.0:
		_caught -= delta
		speed = Vector2.ZERO
		if _caught <= 0.0:
			creaked.emit(clampf(maxf(absf(_ahead.x) / AHEAD.x, absf(_ahead.y) / AHEAD.y) * 2.0, 0.15, 1.0))
		return false
	var before: Vector2 = at
	for i: int in 2:
		var over: float = maxf(absf(_ahead[i]) - SLACK[i], 0.0)
		var wanted: float = signf(_ahead[i]) * minf(over * PULLS, FASTEST[i]) * _goes(i)
		speed[i] = move_toward(speed[i], wanted, GETS_GOING[i] * delta)
		if over <= 0.0 and absf(speed[i]) < MOVES * 4.0:
			speed[i] = 0.0
		var moved: float = speed[i] * delta
		# It never passes the hands.
		if absf(moved) > over:
			moved = signf(moved) * over
			speed[i] = moved / delta if delta > 0.0 else 0.0
		var to: float = clampf(at[i] + moved, -_most[i], _most[i])
		if to != at[i] + moved:
			_ahead[i] = 0.0
			speed[i] = 0.0
		else:
			_ahead[i] -= moved
		at[i] = to
	_to_catch -= before.distance_to(at)
	if _to_catch <= 0.0:
		_to_catch = _rng.randf_range(CATCHES.x, CATCHES.y)
		_caught = _rng.randf_range(HOLDS_FOR.x, HOLDS_FOR.y)
	return not before.is_equal_approx(at)


func is_still() -> bool:
	return _caught <= 0.0 and speed.length() < MOVES


## How easily it goes just here, 0.45 to 1. The same place is always as heavy.
func _goes(i: int) -> float:
	var where: float = at[i] * (1.9 if i == 0 else 4.7)
	return 0.725 + 0.275 * sin(where + 1.3 * sin(where * 0.37))
