class_name BarnCat
extends Node3D
## Flisan, who lives in the sawmill's shed. She sleeps, hears somebody come, looks at him, and lets herself be stroked until she has
## had enough. She is stiff pieces that turn round their own ends, as the people are, and all her moves start, go a little too far
## and settle. She decides nothing about the game, and nothing of it is remembered.
##
##   var cat := BarnCat.new()
##   room.add_child(cat)
##   cat.lie("sack", sounds)       # where she is this evening
##   cat.player = player
##   if cat.lets(): cat.stroke()

const MODEL := "res://assets/models/barn_cat.glb"
const HAND := "res://assets/models/own_hand_pet.glb"

## Where she lies: [place, turned, leaning sideways, how far she turns her head to each side].
const PLACES: Dictionary[String, Array] = {
	"sack": [Vector3(20.55, -0.390, -17.99), -52.0, 0.0],
	"saddle": [Vector3(21.20, 0.202, -14.935), -90.0, 5.0],
	# Where the screen stood. It is warm under the lamp, and dry.
	"table": [Vector3(14.42, 0.242, -18.56), 78.0, 0.0],
}
const PARENTS: Dictionary[String, String] = {
	"Head": "Chest", "PawL": "Chest", "PawR": "Chest", "EarL": "Head", "EarR": "Head", "EyeL": "Head", "EyeR": "Head",
	"Tail1": "Rear", "Tail2": "Tail1", "Tail3": "Tail2", "Tail4": "Tail3",
}
const HEARS := 5.0           ## metres
const SEES := 3.4
const STROKE := 1.35         ## seconds from her head to her tail
const REACH_OUT := 0.38
const FORGETS := 100.0       ## seconds until she may be stroked again
const STIFF := 52.0
const DAMPING := 9.5

enum Mood { ASLEEP, LOOKING, DROWSY, STRETCHING, STROKED, ENOUGH }

var player: Player
var mood: Mood = Mood.ASLEEP
var strokes: int = 0

var _bank: SoundBank
var _rng := RandomNumberGenerator.new()
var _part: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Transform3D] = {}
var _now: Dictionary[String, float] = {}
var _speed: Dictionary[String, float] = {}
var _want: Dictionary[String, float] = {}
var _spot: Interactable
var _hand: Node3D
var _marks: Dictionary[String, Vector3] = {}
var _clock: float = 0.0
var _until: float = 0.0
var _blink_at: float = 3.0
var _ear_at: float = 2.0
var _tail_at: float = 4.0
var _hand_clock: float = -1.0
var _likes: int = 6
var _enough_at: float = -1000.0
var _purr: AudioStreamPlayer3D
var _purrs_until: float = 0.0
var _has_greeted: bool = false


func _init() -> void:
	name = "Cat"
	_rng.randomize()


func _ready() -> void:
	var body: Node3D = (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(body)
	for part: String in ["Rear", "Chest", "Head", "EarL", "EarR", "EyeL", "EyeR", "PawL", "PawR", "Tail1", "Tail2", "Tail3", "Tail4"]:
		_part[part] = body.find_child(part, true, false) as Node3D
	for mark: String in ["PetHead", "PetNeck", "PetBack", "PetRump", "Mouth"]:
		_marks[mark] = (body.find_child(mark, true, false) as Node3D).position
	# All of them hang on the body in the file. Here each hangs on the piece it is grown on.
	for part: String in PARENTS:
		var piece: Node3D = _part[part]
		var from: Vector3 = piece.position
		var up: String = PARENTS[part]
		piece.get_parent().remove_child(piece)
		_part[up].add_child(piece)
		var above := Vector3.ZERO
		var on: String = up
		while on != "":
			above += (_rest[on] as Transform3D).origin if _rest.has(on) else _part[on].position
			on = PARENTS.get(on, "")
		piece.position = from - above
	for part: String in _part:
		_rest[part] = _part[part].transform
	for node: Node in body.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		(node as MeshInstance3D).layers |= SawmillRoom.SHED_LAYER
	_hand = (load(HAND) as PackedScene).instantiate() as Node3D
	_hand.top_level = true
	_hand.visible = false
	add_child(_hand)
	JoinedShadow.none(_hand)
	add_to_group(OwnShadow.GROUP)
	for node: Node in _hand.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers |= SawmillRoom.SHED_LAYER
	_spot = Interactable.new()
	_spot.kind = "cat"
	_spot.target = "cat"
	_spot.radius = 0.17
	_spot.reach = 2.4
	_spot.position = Vector3(0, 0.11, 0.02)
	add_child(_spot)
	_purr = AudioStreamPlayer3D.new()
	_purr.unit_size = 1.1
	_purr.max_distance = 6.0
	_purr.position = Vector3(0, 0.09, 0.05)
	add_child(_purr)
	_fall_asleep(true)


func lie(where: String, bank: SoundBank) -> void:
	_bank = bank
	var at: Array = PLACES[where]
	position = at[0] as Vector3
	rotation_degrees = Vector3(0, float(at[1]), float(at[2]))
	_likes = _rng.randi_range(5, 8)


## A point on her, where she is.
func over(mark: String) -> Vector3:
	return to_global(_marks[mark])


## False when she has had enough of it, and for a while after that.
func lets() -> bool:
	return mood != Mood.ENOUGH and _clock > _enough_at + FORGETS


func is_stroking() -> bool:
	return _hand_clock >= 0.0


## One stroke, from her head to her tail.
func stroke() -> void:
	if is_stroking() or not lets():
		return
	if mood == Mood.ASLEEP:
		_wake()
	mood = Mood.STROKED
	strokes += 1
	_hand_clock = 0.0
	_place_hand(0.0)
	_hand.visible = true


## Something was heard: the door, or a lamp switch.
func hear() -> void:
	if mood == Mood.ASLEEP:
		_wake()


# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_clock += delta
	if player == null or not is_visible_in_tree():
		return
	var eyes: Vector3 = player.camera().global_position
	var away: float = global_position.distance_to(eyes)
	if away > 9.0 and not is_stroking():
		return
	match mood:
		Mood.ASLEEP:
			_want["breath"] = sin(_clock * 1.75)
			if away < SEES and _clock > _until:
				_wake()
		Mood.LOOKING:
			_look_at(eyes)
			if _clock > _until:
				# He is still standing there. That is his affair.
				if away > 2.2 or _rng.randf() < 0.5:
					_doze()
				else:
					_until = _clock + _rng.randf_range(6.0, 14.0)
		Mood.DROWSY:
			if away < 1.5 and _clock > _until - 6.0:
				_look_up()
			elif _clock > _until:
				_fall_asleep()
		Mood.STRETCHING:
			if _clock > _until:
				_look_up()
		Mood.STROKED:
			if not is_stroking() and _clock > _until:
				_stretch() if strokes > 1 else _look_up()
		Mood.ENOUGH:
			if _clock > _until:
				_doze()
	if is_stroking():
		_stroke_on(delta)
	_small_things()
	_sound_of_her()
	_settle(delta)


func _wants(all: Dictionary) -> void:
	for key: String in all:
		_want[key] = float(all[key])


func _fall_asleep(at_once: bool = false) -> void:
	mood = Mood.ASLEEP
	_until = _clock + (1.2 if at_once else 9.0)
	_wants({"yaw": -0.34, "pitch": 0.62, "roll": 0.10, "chest": 0.10, "eyes": 0.0, "ears": 0.0, "ear_l": 0.0, "ear_r": 0.0, "paws": 0.0, "rear": 0.0, "tail": 0.0, "tip": 0.0})
	if at_once:
		for key: String in _want:
			_now[key] = _want[key]
			_speed[key] = 0.0


func _wake() -> void:
	if not _has_greeted:
		_has_greeted = true
		_say("cat_chirr", -7.0)
	_look_up()


func _look_up() -> void:
	mood = Mood.LOOKING
	_until = _clock + _rng.randf_range(9.0, 18.0)
	_wants({"roll": 0.0, "chest": 0.0, "eyes": 1.0, "ears": 0.0, "paws": 0.0, "rear": 0.0, "tail": 0.0})


func _doze() -> void:
	mood = Mood.DROWSY
	_until = _clock + _rng.randf_range(8.0, 14.0)
	_wants({"yaw": -0.20, "pitch": 0.26, "roll": 0.05, "chest": 0.05, "eyes": 0.30, "ears": 0.0, "paws": 0.0, "rear": 0.0, "tail": 0.0})


## Forelegs out, shoulders down, and the back end up as far as it can be without standing.
func _stretch() -> void:
	mood = Mood.STRETCHING
	_until = _clock + 1.9
	_wants({"yaw": 0.10, "pitch": -0.38, "roll": 0.0, "chest": 0.17, "eyes": 0.0, "ears": 0.35, "paws": 1.0, "rear": 1.0, "tail": 0.5})
	if _rng.randf() < 0.6:
		_say("cat_mew", -10.0)


func _had_enough() -> void:
	mood = Mood.ENOUGH
	_enough_at = _clock
	_until = _clock + 7.0
	strokes = 0
	_likes = _rng.randi_range(5, 8)
	_purrs_until = 0.0
	_wants({"yaw": -0.95, "pitch": 0.10, "roll": -0.08, "chest": 0.0, "eyes": 0.75, "ears": 0.75, "paws": -0.5, "rear": 0.0, "tail": 0.0})
	_tail_at = _clock
	_say("cat_mew", -8.0)


func _look_at(point: Vector3) -> void:
	var to: Vector3 = _part["Chest"].global_transform.affine_inverse() * point - _rest["Head"].origin - Vector3(0, 0.05, 0.08)
	var yaw: float = atan2(to.x, to.z)
	# Behind her she does not look: she has heard who it is.
	if absf(yaw) > 2.3:
		yaw = 0.5 * signf(yaw)
	_want["yaw"] = clampf(yaw, -1.10, 1.10)
	_want["pitch"] = clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.72, 0.5)


# ---------------------------------------------------------------------------
# The hand

func _stroke_on(delta: float) -> void:
	_hand_clock += delta
	if _hand_clock > REACH_OUT and _hand_clock - delta <= REACH_OUT:
		if _bank != null:
			_bank.play_at("cat_pet", over("PetNeck"), -8.0)
		_purrs_until = _clock + 5.5
	var on: float = clampf((_hand_clock - REACH_OUT) / STROKE, 0.0, 1.0)
	if _hand_clock > REACH_OUT and on < 1.0:
		# She pushes against it: the head first, and the back end when it gets there.
		var side: float = 1.0 if to_local(player.camera().global_position).x > 0.0 else -1.0
		var uneasy: bool = strokes >= _likes - 1
		_wants({"yaw": side * 0.28 * (1.0 - on), "pitch": lerpf(-0.42, -0.06, on), "roll": -side * 0.24 * (1.0 - on), "eyes": 0.45 if uneasy else 0.10, "ears": 0.65 if uneasy else 0.22 * (1.0 - on),
				"chest": -0.05 * (1.0 - on), "rear": smoothstep(0.55, 1.0, on) * (0.2 if uneasy else 0.9), "paws": 0.25})
		if uneasy:
			_want["tail"] = sin(_clock * 9.0) * 0.8
	_place_hand(on)
	if _hand_clock < REACH_OUT * 2.0 + STROKE:
		return
	_hand_clock = -1.0
	_hand.visible = false
	_until = _clock + 4.5
	_wants({"rear": 0.0, "yaw": 0.10, "pitch": -0.05, "roll": 0.06, "tail": 0.0, "chest": 0.0})
	if strokes >= _likes:
		_had_enough()


## `on` is how far along her it is. The arm comes from the player's right shoulder, wherever he stands.
func _place_hand(on: float) -> void:
	var path: Array[Vector3] = [over("PetHead"), over("PetNeck"), over("PetBack"), over("PetRump")]
	path[0] = _part["Head"].to_global(_marks["PetHead"] - _rest["Head"].origin - _rest["Chest"].origin)
	var eased: float = on * on * (3.0 - 2.0 * on) * 3.0
	var k: int = mini(int(eased), 2)
	var at: Vector3 = path[k].cubic_interpolate(path[k + 1], path[maxi(k - 1, 0)], path[mini(k + 2, 3)], eased - k)
	var camera: Transform3D = player.camera().global_transform
	var level := Basis(Vector3.UP, camera.basis.get_euler().y)
	var shoulder: Vector3 = camera.origin + level * Vector3(0.24, -0.34, 0.06)
	# It comes in from below the picture and goes out the same way.
	var here: float = minf(smoothstep(0.0, REACH_OUT, _hand_clock), 1.0 - smoothstep(REACH_OUT + STROKE, REACH_OUT * 2.0 + STROKE, _hand_clock))
	var gone: Vector3 = shoulder + level * Vector3(0.05, -0.30, -0.05)
	at = gone.lerp(at, here) + Vector3(0, 0.05 * sin(PI * here), 0)
	var to: Vector3 = at - shoulder
	var flat: float = Vector2(to.x, to.z).length()
	var down: float = atan2(-to.y, maxf(flat, 0.05))
	var turn := Basis(Vector3.UP, atan2(-to.x, -to.z) + 0.15)
	_hand.global_transform = Transform3D(turn * Basis(Vector3.RIGHT, -clampf(down - 0.24, -0.3, 0.62)), at)


# ---------------------------------------------------------------------------

func _small_things() -> void:
	if _clock > _blink_at:
		_blink_at = _clock + _rng.randf_range(2.5, 8.0)
		if mood in [Mood.LOOKING, Mood.ENOUGH]:
			_now["eyes"] = 0.0
	if _clock > _ear_at:
		_ear_at = _clock + _rng.randf_range(1.5, 7.0)
		_speed["ear_l" if _rng.randf() < 0.5 else "ear_r"] = _rng.randf_range(3.0, 6.0)
	if _clock > _tail_at:
		var cross: bool = mood == Mood.ENOUGH
		_tail_at = _clock + (_rng.randf_range(0.6, 1.4) if cross else _rng.randf_range(4.0, 15.0))
		_speed["tip"] = _rng.randf_range(5.0, 9.0) * (1.0 if _rng.randf() < 0.5 else -1.0) * (1.5 if cross else 1.0)


func _sound_of_her() -> void:
	if _bank == null or _clock > _purrs_until:
		if _purr.playing:
			_purr.volume_db -= 0.6
			if _purr.volume_db < -40.0:
				_purr.stop()
		return
	_purr.volume_db = move_toward(_purr.volume_db, 3.0, 0.5)
	if not _purr.playing:
		_purr.stream = _bank.take("cat_purr")
		_purr.volume_db = -14.0
		_purr.play()


func _say(sound: String, loud: float) -> void:
	if _bank != null and is_inside_tree():
		_bank.play_at(sound, over("Mouth"), loud)


## Every part goes to where it is wanted as something with weight does.
func _settle(delta: float) -> void:
	if mood != Mood.ASLEEP:
		_want["breath"] = sin(_clock * 2.4)
	for key: String in _want:
		var stiff: float = {"eyes": 160.0, "ear_l": 130.0, "ear_r": 130.0, "tip": 60.0}.get(key, STIFF)
		var damping: float = {"eyes": 24.0, "ear_l": 13.0, "ear_r": 13.0, "tip": 6.5}.get(key, DAMPING)
		_speed[key] = float(_speed.get(key, 0.0)) + ((_want[key] - float(_now.get(key, 0.0))) * stiff - float(_speed.get(key, 0.0)) * damping) * delta
		_now[key] = float(_now.get(key, 0.0)) + _speed[key] * delta
	var purring: float = 0.0008 * sin(_clock * 155.0) if _purr.playing else 0.0
	_turn("Chest", Vector3(_now["chest"], 0, 0), Vector3(0, purring - 0.012 * maxf(_now["chest"], 0.0) * 5.0, 0), 1.0 + 0.012 * _now["breath"])
	_turn("Rear", Vector3(0.22 * _now["rear"], 0, 0), Vector3(0, 0.012 * _now["rear"], 0), 1.0 + 0.016 * _now["breath"])
	_turn("Head", Vector3(_now["pitch"], _now["yaw"], _now["roll"]), Vector3(0, purring, 0))
	for side: float in [1.0, -1.0]:
		var name_of: String = "L" if side > 0.0 else "R"
		var back: float = _now["ears"]
		_turn("Ear" + name_of, Vector3(-0.42 * back, side * 0.55 * back - side * 0.5 * float(_now["ear_" + name_of.to_lower()]), -side * 0.42 * back))
		_turn("Paw" + name_of, Vector3(-0.03 * _now["paws"], 0, 0), Vector3(0, 0, 0.034 * _now["paws"]))
		_part["Eye" + name_of].scale = Vector3(1, clampf(_now["eyes"], 0.05, 1.1), 1)
	_turn("Tail1", Vector3(0, 0.16 * _now["tail"], 0))
	_turn("Tail2", Vector3(0, 0.22 * _now["tail"] + 0.10 * _now["tip"], 0))
	_turn("Tail3", Vector3(0, 0.26 * _now["tail"] + 0.30 * _now["tip"], 0))
	_turn("Tail4", Vector3(-0.10 * absf(_now["tip"]), 0.30 * _now["tail"] + 0.60 * _now["tip"], 0))


func _turn(part: String, by: Vector3, moved := Vector3.ZERO, wide: float = 1.0) -> void:
	var rest: Transform3D = _rest[part]
	_part[part].transform = Transform3D(Basis.from_euler(by).scaled(Vector3(wide, wide, 1.0)), rest.origin + moved)


## The hand that pets her, for the shadow of whose it is.
func own_hands() -> Array:
	return [_hand.global_position if _hand.visible else Vector3.INF, Vector3.INF]
