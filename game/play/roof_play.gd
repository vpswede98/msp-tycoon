class_name RoofPlay
extends PlacePlay
## On the roof over our office: two steel bands, an antenna, a cable, and then the turning of it, with Jocke on a stepladder at the other end of the town
## and of the telephone. He reads out a number, and that is all there is to go by.
##
## What hangs there and which way it looks is the host's (Roofs). While it is turned only this knows where it is, and the host is told when it stands
## still. The light goes with the work: it is as late as what has been done.

const SCENE := "res://game/places/roof.tscn"
const SIGHT_FOV := 27.0
const TO_THE_SIGHT := 0.55             ## seconds
const HOLD := Vector3(0.0, -0.44, -0.60)
const READS_EVERY := Vector2(0.80, 1.05)  ## seconds between two numbers
const NOTHING_EVERY := 6.0             ## and while he hears nothing
const STANDS_FOR := 0.40               ## still for so long, and it has stopped
const KEEPS_SAYING := 3                ## that many of the last numbers stay in the box
const STAYS := 4.5                     ## seconds the last one stands there
const HELPS_AFTER := 14.0              ## seconds without a sound from the other one before he says where he is
const ECHO_AFTER := 9.0                ## and by a false one
const WAVES_EVERY := 11.0
const WAVES_WITHIN := 9.0              ## degrees from him, where he can be seen in the notch or beside it
## How late it looks after so many minutes of the Saturday, and at the most for as long as it is being turned.
const LIGHT: Array[Array] = [[0, 0.0], [25, 0.02], [34, 0.07], [40, 0.11], [50, 0.16], [55, 0.22], [85, 0.74], [100, 0.82], [160, 1.0]]
const LIGHT_AIMED := 0.66
const DEGREES_OF_WORK := 85.0          ## turned in all, when it has become that late
const LIGHT_SPEED := 0.030             ## a second
const STAND := {"band1": 0.10, "band2": 0.10, "dish": 0.30, "roof_cable": 0.14, "bolts": 0.16, "hatch": 0.40}
const GRIP := Vector3(0.095, 0.085, 0.09)   ## where it is held while it is turned, from the pipe
const GRIP_ROUND := 0.27
const WALK_KEYS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]

var dish: DishAim
var _sight: bool = false               ## the eyes are behind the antenna
var _there_at: float = 0.0             ## when they are there
var _carried: Node3D                   ## the antenna on its way to the pipe
var _moving: bool = false              ## on the stairs
var _light: float = 0.0
var _turned: float = 0.0               ## degrees, since the player came up
var _last: int = -1                    ## the number he said last
var _best: int = 999
var _said_text: PackedStringArray = []
var _box_text: String = ""
var _next_read: float = 0.0
var _still_since: float = 0.0
var _has_stopped: bool = true
var _silent_for: float = 0.0
var _echo_for: float = 0.0
var _wave_at: float = 0.0
var _said_echo: bool = false


func its() -> Dictionary:
	return _firm().get("roofs", {}) as Dictionary


static func say(key: String, values: Dictionary = {}) -> String:
	var found: Variant = Roofs.words()["play"]
	for part: String in key.split("."):
		found = (found as Dictionary)[part]
	return str(found).format(values)


func roof() -> RoofRoom:
	return room as RoofRoom


# ---------------------------------------------------------------------------
# Up and down

## True when nothing keeps the player from the stairs, on both ends of them.
func _can_climb() -> bool:
	return not (_moving or _game._day_busy or _game._on_phone or _game._lifting or _game._places.is_changing() or _game._night.is_on())


func climb_up() -> void:
	await _climb(GoUpCommand.new(), Roofs.SITE)


func climb_down() -> void:
	_leave_sight(true)
	await _climb(GoDownCommand.new(), OutWork.OFFICE)


## Three floors and an attic. Below, the player stands where the rope hangs.
func _climb(command: NetCommand, to: String) -> void:
	if not _can_climb():
		return
	_moving = true
	if _game._held != null:
		_game._hands._put_cable_away()
	var reply: Array[Dictionary] = [{"ok": false, "text": ""}]
	await _game._evenings._behind_a_card(say("card.on_the_way_up" if to == Roofs.SITE else "card.on_the_way_down"), 0.5, ["attic_stairs", "attic_hatch"] if to == Roofs.SITE else ["attic_hatch", "attic_stairs"], func() -> void:
		reply[0] = _host.submit(command)
		if bool(reply[0]["ok"]):
			await _game._places.show_place(to))
	_moving = false
	if not bool(reply[0]["ok"]):
		_hud.say(str(reply[0]["text"]), 6.0)
		return
	_game._save()


# ---------------------------------------------------------------------------
# Coming and going

func _on_enter() -> void:
	_sight = false
	_carried = null
	_turned = 0.0
	_forget_numbers()
	var date: Dictionary = _firm()["date"]
	var moon: Dictionary = Roofs.value("moon")
	var snow: bool = (Roofs.value("snow_months") as Array).any(func(month: Variant) -> bool: return int(month) == int(date["month"]))
	roof().set_snow(snow)
	mix.set_snow(snow)
	roof().set_moon(int(date["year"]) == int(moon["year"]) and int(date["month"]) == int(moon["month"]) and int(date["day"]) == int(moon["day"]))
	dish = DishAim.new(float(its()["aim"]["side"]), float(its()["aim"]["up"]))
	dish.creaked.connect(_on_creak)
	_show_work(true)
	_light = _how_late()
	roof().set_light(_light)
	_wave_at = _now() + 3.0


func _on_leave() -> void:
	if _carried != null:
		InArms.let_go(_carried)
		_carried.queue_free()
		_player.carrying = false
	_carried = null
	_sight = false
	dish = null


func _on_change(before: Dictionary) -> void:
	_show_work(before.is_empty())


func _show_work(at_once: bool) -> void:
	var now: Dictionary = its()
	var mounted: int = int(now["mounted"])
	var whole: bool = mounted == 3
	if roof().holder != mounted or at_once:
		roof().set_holder(mounted, at_once)
	roof().set_lifted(_carried != null)
	if not _sight or bool(now["clamped"]):
		dish.at = Vector2(float(now["aim"]["side"]), float(now["aim"]["up"]))
	roof().set_aim(dish.at.x, dish.at.y)
	if roof().cable != bool(now["cable_down"]) or at_once:
		roof().set_cable(bool(now["cable_down"]))
	if roof().clamped != bool(now["clamped"]) or at_once:
		roof().set_clamped(bool(now["clamped"]), at_once)
	# He stands on his ladder with the torch from when there is something to hear until it hangs as it should.
	roof().set_torch(1.0 if bool(now["cable_down"]) and not (bool(now["clamped"]) and bool(now["holds"])) else 0.0)
	_on("UseBand1", mounted == 0)
	_on("UseBand2", mounted == 1)
	(_spot("UseBand1") as Node3D).position.y = roof().band_height(1)
	(_spot("UseBand2") as Node3D).position.y = roof().band_height(2)
	_on("UseDish", whole or mounted == 2)
	_on("UseBolts", whole)
	_on("UseCable", whole and not bool(now["cable_down"]))
	_waiting_spots()


## The antenna leans on the chimney and the cable lies in its coil: they are clicked there.
func _waiting_spots() -> void:
	var dish_spot: Interactable = _spot("UseDish")
	var hangs: Transform3D = (roof().get_node("Work/DishSide") as Node3D).global_transform
	dish_spot.radius = 0.21
	if int(its()["mounted"]) == 3:
		# Held by its upper corner, away from the bolts in the middle of its back.
		dish_spot.global_position = hangs * GRIP
		dish_spot.radius = GRIP_ROUND
		_place_bolts()
	elif _carried == null:
		dish_spot.global_position = roof().get_node("Work/Leaning").global_position + Vector3(0, 0.17, -0.02)
	else:
		dish_spot.global_position = hangs * Vector3(0, 0, 0.09)
	if int(its()["mounted"]) == 3 and not bool(its()["cable_down"]):
		_spot("UseCable").global_position = (roof().get_node("Work/Coil") as Node3D).global_position + Vector3(0, 0.04, 0)
		_spot("UseCable").radius = 0.20
		_spot("UseCable").reach = 2.4


## They sit behind the middle of the antenna, where most people look first. As long as nobody has heard anything it is the antenna that is meant there,
## and only the bolt on the pipe is a bolt.
func _place_bolts() -> void:
	var on_the_pipe: Vector3 = (roof().get_node("Work/DishSide/BoltSide") as Node3D).global_position
	var behind: Vector3 = (roof().get_node("Work/DishSide/DishUp/BoltUp") as Node3D).global_position
	var spot: Interactable = _spot("UseBolts")
	var tight: bool = bool(its()["clamped"])
	var both: bool = tight or _heard() < int(Roofs.value("signal")["none"])
	spot.global_position = (on_the_pipe + behind) / 2.0 if both else on_the_pipe
	spot.radius = 0.085 if tight else 0.055 if both else 0.040


func _spot(spot_name: String) -> Interactable:
	return room.get_node("Interactables/" + spot_name) as Interactable


func _on(spot_name: String, on: bool) -> void:
	_spot(spot_name).enabled = on and not _sight


## There is no network up here, and nothing on the map.
func _facts() -> Dictionary:
	return {"devices": [], "line": {"box": ""}}


func has_drawing() -> bool:
	return false


func own_keys() -> Array:
	return Roofs.words()["play"]["keys"] as Array


func step_sound() -> String:
	return "roof_step_snow" if roof().snow else "roof_step"


func is_at_a_sight() -> bool:
	return _sight


func has_hands_full() -> bool:
	return _carried != null


# ---------------------------------------------------------------------------
# The light goes with the work

func _how_late() -> float:
	var now: Dictionary = its()
	var minutes: int = int(_firm()["clock"]) - GameDate.minutes_of(str(now["time"]))
	var late: float = 1.0
	for i: int in range(1, LIGHT.size()):
		if minutes <= int(LIGHT[i][0]):
			late = remap(maxf(float(minutes), 0.0), float(LIGHT[i - 1][0]), float(LIGHT[i][0]), float(LIGHT[i - 1][1]), float(LIGHT[i][1]))
			break
	if int(_firm()["day"]) == int(now["day"]) and bool(now["cable_down"]) and not bool(now["clamped"]) and late < LIGHT_AIMED:
		late = lerpf(late, LIGHT_AIMED, clampf(_turned / DEGREES_OF_WORK, 0.0, 1.0))
	return late


# ---------------------------------------------------------------------------
# What can be clicked

func _prompt(target: Interactable, free_hands: String) -> Array:
	var now: Dictionary = its()
	match target.kind:
		"hatch":
			return [say("down"), _carried == null and free_hands == "", say("hands_full") if _carried != null else free_hands]
		"band":
			return [say("band1" if target.target == "1" else "band2"), true, ""]
		"dish":
			if int(now["mounted"]) == 2:
				return [say("lift" if _carried == null else "hang"), true, "" if _carried == null else say("hang_back")]
			return [say("turn"), false, say("tight")] if bool(now["clamped"]) else [say("turn"), true, say("turn_how")]
		"bolts":
			return [say("bolts_off" if bool(now["clamped"]) else "bolts_on"), true, ""]
		"cable":
			return [say("cable"), true, ""]
	return []


func _use(target: Interactable) -> bool:
	match target.kind:
		"hatch":
			climb_down()
		"band":
			_mount("band" + target.target)
		"dish":
			if int(its()["mounted"]) < 3:
				if _carried == null:
					_lift()
				else:
					_hang()
			elif bool(its()["clamped"]):
				_hud.say(say("tight"), 3.0)
			else:
				_take_hold()
		"bolts":
			_turn_bolts()
		"cable":
			var reply: Dictionary = _host.submit(DropCableCommand.new())
			if not bool(reply["ok"]):
				_hud.say(str(reply["text"]), 5.0)
				return true
			_sounds.play_at("plug_in", (roof().get_node("Work/DishSide") as Node3D).global_position, -4.0)
			_sounds.play_at("cable_slide", (roof().get_node("Interactables/UseHatch") as Node3D).global_position, -4.0)
			_wave_at = _now() + 1.5
		_:
			return false
	return true


func _mount(part: String) -> bool:
	var reply: Dictionary = _host.submit(MountDishCommand.new(part))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return false
	_sounds.play_at("dish_hang" if part == "dish" else "band_tighten", (roof().get_node("Work/DishSide") as Node3D).global_position, -3.0)
	return true


## It weighs no more than two bags of sugar. It is only wide, and the wind has opinions about it.
func _lift() -> void:
	_carried = Node3D.new()
	_carried.name = "Carried"
	room.add_child(_carried)
	var leaning: Node3D = roof().get_node("Work/Leaning") as Node3D
	for part: Node in leaning.get_children():
		_carried.add_child(part.duplicate())
	_carried.global_transform = leaning.global_transform
	InArms.take(_carried)
	_player.carrying = true
	_sounds.play_at("dish_lift", leaning.global_position, -5.0)
	_show_work(false)
	_game._steps._refresh_guide()


func _hang() -> void:
	var node: Node3D = _carried
	_let_down()
	if not _mount("dish"):
		_show_work(false)
	node.queue_free()


func _let_down() -> void:
	InArms.let_go(_carried)
	_carried.visible = false
	_carried = null
	_player.carrying = false


func _put_back() -> bool:
	if _sight:
		_leave_sight()
		return true
	if _carried == null:
		return false
	var node: Node3D = _carried
	_let_down()
	node.queue_free()
	_sounds.play_at("dish_lift", (roof().get_node("Work/Leaning") as Node3D).global_position, -7.0)
	_show_work(false)
	_game._steps._refresh_guide()
	return true


func _turn_bolts() -> void:
	_tell_where()
	var on: bool = not bool(its()["clamped"])
	var reply: Dictionary = _host.submit(ClampDishCommand.new(on))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play_at("bolt_turn", (roof().get_node("Work/DishSide") as Node3D).global_position, -4.0)
	if on and str(reply["quality"]) != "":
		roof().set_torch(1.0)
		roof().wave()        # he has seen that it stopped, and says goodbye with the torch
		_player.get_tree().create_timer(6.0).timeout.connect(func() -> void:
			if is_here() and bool(its()["clamped"]) and bool(its()["holds"]):
				roof().set_torch(0.0))


# ---------------------------------------------------------------------------
# Turning it

func click() -> bool:
	if _sight:
		if _now() >= _there_at:
			dish.held = true
		return true
	return false


## The eyes go to the notch on its upper edge. The button that did it is still down, so the same pull turns it.
func _take_hold() -> void:
	_sight = true
	_there_at = _now() + TO_THE_SIGHT
	dish.held = true
	_forget_numbers()
	_player.lean_to((roof().get_node("Work/DishSide/DishUp/Sight") as Node3D).global_transform, SIGHT_FOV, TO_THE_SIGHT, false)
	_show_work(false)
	_hud.set_dot(false)
	_game._steps._refresh_guide()


func _leave_sight(at_once: bool = false) -> void:
	if not _sight:
		return
	_tell_where()
	_sight = false
	dish.let_go()
	_player.lean_back(0.0 if at_once else 0.45)
	_show_work(false)
	_game._steps._refresh_guide()


func moved(way: Vector2) -> void:
	if _sight and dish.held and not bool(its()["clamped"]):
		dish.pull(way, _player.sensitivity)


func button_up() -> void:
	if _sight and dish.held:
		dish.let_go()


## Whoever wants to walk has let go of it.
func key(code: Key) -> bool:
	if _sight and WALK_KEYS.has(code):
		_leave_sight()
		return false
	return code == KEY_TAB


## The host is told where it looks, when that is not what it knows.
func _tell_where() -> void:
	if dish == null or bool(its()["clamped"]) or int(its()["mounted"]) < 3:
		return
	var side: float = snappedf(dish.at.x, 0.1)
	var up: float = snappedf(dish.at.y, 0.1)
	if is_equal_approx(side, float(its()["aim"]["side"])) and is_equal_approx(up, float(its()["aim"]["up"])):
		return
	_host.submit(AimDishCommand.new(side, up))


func _on_creak(hard: float) -> void:
	_sounds.play_at("dish_creak", (roof().get_node("Work/DishSide") as Node3D).global_position, lerpf(-16.0, -6.0, hard), 0.92 + 0.16 * hard)


# ---------------------------------------------------------------------------
# While the player is there

func _on_process(delta: float) -> void:
	_light = move_toward(_light, maxf(_how_late(), _light if _same_day() else 0.0), LIGHT_SPEED * delta)
	roof().set_light(_light)
	if _carried != null:
		var wanted: Transform3D = _player.camera().global_transform * Transform3D(Basis(Vector3.UP, PI), HOLD)
		_carried.global_transform = _carried.global_transform.interpolate_with(wanted, clampf(delta * 13.0, 0.0, 1.0))
	_let_him_wave()
	if not _sight:
		_waiting_spots()        # it may still be on its way to its place
		return
	if _game._open_sheet != null:
		dish.let_go()
	var before: Vector2 = dish.at
	var turned: bool = dish.step(delta)
	if turned:
		roof().set_aim(dish.at.x, dish.at.y)
		_turned += before.distance_to(dish.at)
	if _now() >= _there_at:
		var eye := roof().get_node("Work/DishSide/DishUp/Sight") as Node3D
		_player.camera().global_transform = eye.global_transform
	_read_out(delta, turned)


func _same_day() -> bool:
	return int(_firm()["day"]) == int(its()["day"])


## Now and then he lifts the torch, so that it is known from all the other lights in the town.
func _let_him_wave() -> void:
	if _now() < _wave_at or not bool(its()["cable_down"]) or bool(its()["clamped"]):
		return
	_wave_at = _now() + WAVES_EVERY
	if not _sight or absf(dish.at.x) < WAVES_WITHIN:
		roof().wave()


# ---------------------------------------------------------------------------
# What he reads out

func _forget_numbers() -> void:
	_last = -1
	_best = 999
	_said_text = []
	_box_text = ""
	_silent_for = 0.0
	_echo_for = 0.0
	_has_stopped = true
	_said_echo = false
	_next_read = 0.0


## The strength where it looks just now, as the host will find it.
func _heard() -> int:
	return Roofs.signal_at(snappedf(dish.at.x, 0.1), snappedf(dish.at.y, 0.1)) if bool(its()["cable_down"]) else int(Roofs.value("signal")["none"])


func _read_out(delta: float, turned: bool) -> void:
	var now: float = _now()
	if turned:
		_still_since = now
		_has_stopped = false
	var nothing: int = int(Roofs.value("signal")["none"])
	var heard: int = _heard()
	if turned:
		_silent_for = _silent_for + delta if heard >= nothing else 0.0
		_echo_for = _echo_for + delta if _side_of_echo(heard) != "" else _echo_for
	if not turned and not _has_stopped and now > _still_since + STANDS_FOR and dish.is_still():
		_has_stopped = true
		_tell_where()
		_stopped_at(heard, nothing)
		return
	if not turned or now < _next_read or _is_he_speaking():
		return
	if heard >= nothing and _last >= nothing and now < _next_read + NOTHING_EVERY:
		return
	_next_read = now + randf_range(READS_EVERY.x, READS_EVERY.y)
	_number(RoofTalk.reading(heard, _last, _best), heard)


## It stands still. What he says then is what there is to steer by.
func _stopped_at(heard: int, nothing: int) -> void:
	var words: Dictionary = Roofs.words()["aim"]
	var text: String = ""
	if not bool(its()["cable_down"]):
		text = str(words["no_cable"])
	elif heard >= nothing:
		if _silent_for > HELPS_AFTER:
			text = str(words["where" if dish.at.x < 0.0 else "where_past"])
			_silent_for = 0.0
		elif _last < 0:
			text = str(words["nothing"])
		elif _best < nothing:
			text = str(words["was_before"]).format({"best": _best})
		else:
			text = str(words["still_nothing"])
	elif _side_of_echo(heard) != "" and _echo_for > ECHO_AFTER and not _said_echo:
		_said_echo = true
		text = str(words["echo_" + _side_of_echo(heard)]).format({"now": heard})
	elif heard <= _best:
		text = str(words["lowest"]).format({"now": heard})
	elif heard >= _best + 2:
		text = str(words["was"]).format({"now": heard, "best": _best})
	elif heard != _last:
		text = str(words["number"]).format({"now": heard})
	if text != "":
		_number(text, heard)
	_next_read = _now() + READS_EVERY.y


## "left" or "right" when what he hears comes by way of something else in the town, and it is on that side of him.
func _side_of_echo(heard: int) -> String:
	if heard > int(Roofs.value("signal")["works"]):
		return ""
	for top: Dictionary in (Roofs.value("signal")["tops"] as Array).slice(1):
		if absf(dish.at.x - float(top["side"])) <= float(top["side_wide"]):
			return "left" if float(top["side"]) < 0.0 else "right"
	return ""


## Longer than a number: he finishes that first.
func _is_he_speaking() -> bool:
	return _hud.is_writing()


func _number(text: String, heard: int) -> void:
	_last = heard
	_best = mini(_best, heard)
	var there: String = _box_text if _hud.spoken_text() == _box_text else ""
	if there == "":
		_said_text = []
	_said_text.append(text)
	if _said_text.size() > KEEPS_SAYING:
		_said_text = _said_text.slice(-KEEPS_SAYING)
		there = " ".join(_said_text.slice(0, -1))
	_box_text = (there + " " + text).strip_edges()
	_speaking = ""
	_hud.speak_on(str(_friend_data["name_on_phone"]), there, text, STAYS + 0.05 * float(text.length()))
	mix.hush(1.2)
	_game._line_ready_at = maxf(_game._line_ready_at, _now() + 1.6)


# ---------------------------------------------------------------------------
# The card and the tags

func card_line() -> String:
	return say("card.carried") if _carried != null else ""


func in_the_middle_of() -> Dictionary:
	if not _sight:
		return {}
	var where: String = say("card.turning_where")
	return {"task": say("card.turning"), "where": where, "say": say("card.turning_say")}


## Whatever else there is to do, the way to it goes down through the hatch.
func step_where(step: String) -> String:
	return "" if step in ["roofs_band1", "roofs_band2", "roofs_hang", "roofs_plug", "roofs_aim", "roofs_loosen", "roofs_down"] else say("card.first_down")


func marks_for(target: Dictionary) -> Array[Dictionary]:
	if _sight:
		return []
	if _carried != null:
		return [_tag("hang", _spot("UseDish"), "dish")]
	var thing: String = str(target.get("thing", ""))
	var spots: Dictionary[String, String] = {"band1": "UseBand1", "band2": "UseBand2", "dish": "UseDish", "roof_cable": "UseCable", "bolts": "UseBolts"}
	if not spots.has(thing):
		return [_tag("hatch", _spot("UseHatch"), "hatch")]
	return [_tag("lift" if thing == "dish" and int(its()["mounted"]) == 2 else thing, _spot(spots[thing]), thing)]


func _tag(word: String, spot: Interactable, thing: String) -> Dictionary:
	return {"text": say("marks." + word), "at": spot.global_position + Vector3(0, float(STAND.get(thing, 0.3)), 0), "kind": spot.kind, "targets": [spot.target]}
