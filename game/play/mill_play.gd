class_name MillPlay
extends PlacePlay
## The sawmill, Grönåsens Såg: the office in the hut, the yard, the post by the shed and the corner of the saw house.
## It is one place and is walked through. `spot` is where the player is just now, and follows the feet.
##
## The cable over the yard is one cable to the host. Here it is a piece in each house and at the post, and a CableView at each
## end: out of the wall, and on to a port or to a plug that hangs there. The end nearest to the player, at `_side`, is the
## host's own cable and can be taken. The ones further off are pictures, in _far. Where a plug sits while the
## other end hangs loose is the host's to know in the two houses. By the post, and for the fibre, it is remembered here, in _ends.

const WHOLE := "whole"
const TO_OFFICE := "to_office"
const TO_SAW := "to_saw"
const FIBRE := "fibre"
const OFFICE := MillYard.OFFICE
const SHED := MillYard.SHED
const SAW := MillYard.SAW
const YARD := "yard"
## Indoors, in x and z. The shed is as far round its box as one still has to do with it.
const HUT_FLOOR := Rect2(-1.7, -3.0, 6.7, 3.2)
const SAW_FLOOR := Rect2(34.8, -49.4, 2.8, 2.6)
## The hall with the saw is a part of the yard to the story, and indoors to feet and ears.
const HALL := Rect2(8.6, -57.0, 29.0, 10.1)
const HALL_PACE := 1.35
const IN_SHED := Rect2(14.0, -22.0, 12.0, 8.0)     ## inside the red shed. For the job it is the yard
const TO_READ: PackedStringArray = ["old_lists", "cat_bowl"]
const CAT_SITS: PackedStringArray = ["sack", "saddle"]
const LEANS_FOR := 5.5        ## seconds he stays bent over her after he began to pet her
const DARK_BELOW := 0.35      ## of the summer light: under this the shed is dark in the evening
const SHED_ROUND := 3.6
## The middle of each place where a cable ends.
const SIDES: Dictionary[String, Vector2] = {OFFICE: Vector2(2.0, -1.5), SHED: Vector2(13.7, -18.0), SAW: Vector2(36.2, -47.6)}
const HUT_DOOR := Vector3(-0.80, 1.05, 0.10)
const SAW_DOOR := Vector3(35.80, 1.05, -46.85)
const SAW_INNER_DOOR := Vector3(35.95, 1.75, -49.30)
const SHED_WAY_OUT := Vector3(17.80, 1.55, -14.10)
const HALL_WAY_OUT := Vector3(16.50, 2.10, -46.90)
## What stands between the places in the yard and hides them: how much room it takes. See tools/godot/build_sawmill.gd.
const IN_THE_WAY: Array[AABB] = [
	AABB(Vector3(14.0, -0.5, -22.0), Vector3(12.0, 4.85, 8.0)),      # the red shed
	AABB(Vector3(-1.7, -0.5, -3.0), Vector3(6.7, 3.3, 2.9)),         # the office
	AABB(Vector3(8.4, -0.5, -57.3), Vector3(29.2, 5.4, 10.2)),       # the big hall
	# the stacks of planks
	AABB(Vector3(-6.3, -0.5, -16.5), Vector3(5.4, 1.9, 1.8)), AABB(Vector3(0.6, -0.5, -17.9), Vector3(5.0, 1.9, 1.8)),
	AABB(Vector3(-12.4, -0.5, -18.2), Vector3(5.2, 1.9, 2.0)), AABB(Vector3(-5.0, -0.5, -23.5), Vector3(5.6, 1.9, 1.4)),
	AABB(Vector3(0.4, -0.5, -27.0), Vector3(4.4, 1.9, 1.6)), AABB(Vector3(-11.7, -0.5, -26.3), Vector3(5.4, 1.9, 1.6)),
	AABB(Vector3(29.2, -0.5, -40.6), Vector3(1.6, 1.9, 5.2)), AABB(Vector3(31.4, -0.5, -32.5), Vector3(2.0, 1.9, 5.0)),
	AABB(Vector3(-7.2, -0.5, -37.6), Vector3(5.4, 2.2, 5.2)), AABB(Vector3(0.1, -0.5, -40.7), Vector3(3.4, 2.2, 4.4)),  # the logs
	AABB(Vector3(23.4, -0.5, -42.4), Vector3(4.4, 2.2, 4.0)),        # the sawdust
]
const YARD_PACE := 1.85          ## 3.1 m a second: from the hut to the saw house in less than half a minute
const REACHES := 7.0             ## metres that a cable in the hand can be taken from where its other end is

const FIBRE_PLUG := "res://assets/models/sawmill_fibre_plug.glb"
const FIBRE_RADIUS := 0.0014
const YARD_RADIUS := 0.0050
const BLACK := Color("232529")
const PLUG_ROOM := 0.30          ## so much of the black cable by its plug is not read but pulled, metres
const PLUG_LONG := 0.030          ## how far a plug sticks out of its socket, metres
const CABLE_ROUND := 0.09         ## how far beside the black cable a look still means it, metres
## From the hole in the wall to where the yellow tag points, on the cable.
const TAG_ON_CABLE: Dictionary = {"office": Vector3(-0.01, -0.13, -0.05), "saw": Vector3(-0.02, -0.18, -0.015)}
const YELLOW := Color("c9a63a")
## The cables that were there, by one of their sockets.
const COLOURS: Dictionary[String, String] = {"m_fibre/lan": "2f5d9a", "m_router/lan1": "c9a227", "m_pc/eth0": "8a8f93"}
## What is brought -> the node that shows it. What goes out to the post is carried there. The rest is put up from here.
const BOXES: Dictionary[String, String] = {"s8_rolf": "Bag", "s8": "BoxSwitch", "r5": "BoxRouter", "r5g": "BoxRouter", "fibre_set": "BoxFibre", "drum": "Drum"}
const CARRIED: PackedStringArray = ["s8_rolf", "s8", "r5", "r5g"]
const IN_THE_POST: Dictionary[String, String] = {"m_half": "Rolf", "m_new": "", "m_r5": ""}
const HOLD_OFFSET := Vector3(0.0, -0.38, -0.56)
const BAG_OFFSET := Vector3(0.29, -0.25, -0.62)   ## where the hand with the bag is
## Where the plug in the post box is, and where a box is put.
const POST_SOCKET := Vector3(13.90, 0.845, -17.882)
const POST_SHELF := Vector3(13.86, 0.80, -18.02)
const STRAPS: PackedVector3Array = [Vector3(13.985, 1.54, -17.423), Vector3(13.985, 1.85, -17.405), Vector3(13.985, 2.16, -17.26), Vector3(13.985, 1.20, -18.455), Vector3(13.985, 1.40, -18.525), Vector3(13.985, 1.75, -18.583), Vector3(13.985, 2.09, -18.63)]
const STAYS_SECONDS := 7.0       ## at the screen before one can say that the list stays
const POST_EDGE := 13.79         ## the open front of the box, out of which a plug is pulled
## The post's own things and the office's, that lightning can get into.
const CAN_DIE: PackedStringArray = ["m_office", "m_router", "m_half", "m_new", "m_r5"]
## How wet the yard is, by the days since it rained. After that it is dry.
const WET_DAYS: PackedFloat32Array = [1.0, 0.7, 0.4, 0.15]
const THUNDER_FIRST := Vector2(9.0, 18.0)
const THUNDER_AGAIN := Vector2(90.0, 200.0)
const THUNDER_BEHIND := Vector2(9.0, 13.0)   ## seconds from the light in the clouds until it is heard
## The office computer has its back to the wall. Its socket is reached round this side of the case.
const PC_SIDE := Vector3(1, 0, 0)
const SAW_REACH := 2.0
const LAST_LOG_AFTER := 1.5      ## seconds after Rolf has said the last of it
const LAST_LOG_UNTIL := 21 * 60   ## nobody starts a saw after nine

var spot: String = YARD                 ## where the player stands

var _side: String = OFFICE              ## the cable end that is nearest: the hut's, the post's or the saw house's
var _open: float = 1.0                  ## how far out in the open the player is, for the air and the sound
var _far: Dictionary[String, CableView] = {}         # "line/spot" -> the picture of an end that is not at _side
var _far_shown: Dictionary[String, String] = {}
var _words: Dictionary = {}
var _spot_of: Dictionary[String, String] = {}
var _ends: Dictionary[String, Dictionary] = {}      # cable -> {spot: the port its plug is in, or ""}
var _loose: Dictionary[String, CableView] = {}      # the pictures of those that are not joined
var _shown: Dictionary[String, String] = {}         # what each picture shows now, so that it is laid once
var _plug_spots: Dictionary[String, Interactable] = {}
var _in_hand: String = ""                           # which of them the player holds the plug of
var _held: Node3D                                   # the box in the player's arms
var _held_item: String = ""
var _held_home: Transform3D
var _put: Interactable
var _held_spot: Interactable
var _take: Interactable
var _sketch: Sheet
var _glass: MillGlassPlay                           # the fibre, its converters and the ladders
var _dirty: bool = false
var _cable_clock: float = 0.0
var _turn := Vector2i(-1, 0)                        # the turn the link is in and how many are left, and when they are over
var _turn_until: float = 0.0
var _rng := RandomNumberGenerator.new()
var _burnt: Dictionary[String, BurntMark] = {}      # by the device that has it
var _thunder: Array[float] = []                     # when the clouds light up, and when it is heard after that
var _straps: Array[Interactable] = []                # on the cable where it is fastened to the shed wall
var _has_heard_bill: bool = false                   # called after the player, who had left him in the middle of it
var _cat: BarnCat
var _bends: bool = false
var _leans_left: float = 0.0
var _under_a_roof: bool = false
var _leans_on_it: float = 0.0
var _reading: String = ""    ## what the line on the screen was read from, in the shed
var _squats: bool = false                            # down on the heels because of her, and up again after
var _last_log: LastLog                              # the saw, the one evening it runs
var _has_run_out: bool = false                      # the saw has been heard, and that is not written down yet
var _rolf_said_it: float = INF                      # when he had said what he had to say, or INF
var _fix: FixPlay                                   # the October update on the two computers here
var _has_smelt: bool = false                        # the one line about the weather has been said


func _on_build() -> void:
	_fix = FixPlay.new(_game, self)
	_words = GarageGame._read_data("res://data/place_prompts.json")["mill"]
	for device: Dictionary in _facts()["devices"]:
		_spot_of[str(device["id"])] = str(device["spot"])


func _mill() -> Dictionary:
	return _firm()["mill"]


func _say(key: String, values: Dictionary = {}) -> String:
	return str(_words[key]).format(values)


# ---------------------------------------------------------------------------
# Coming and going

func _on_enter() -> void:
	_has_heard_bill = false
	_rng.randomize()
	_reach_round()
	_make_plug_spots()
	_make_glass()
	_begin_weather()
	_put = _spot("put", "post", POST_SHELF, 0.17, 2.3)
	for at: Vector3 in STRAPS:
		_straps.append(_spot("strap", "shed", at, 0.09, 2.3, 2))
	_take = _spot("take", "post", POST_SOCKET, 0.032, 2.0)
	# The end of the car that is nearest to the hut is as much the car as its middle.
	for way: Interactable in _spots("leave"):
		var car := room.find_child("Car", true, false) as Node3D
		# It stands askew in the yard. Turned the same way, the box round it is no wider than the car, and the firewood beside it is only firewood.
		way.global_rotation.y = car.global_rotation.y
		way.radius = 0.9
		way.answer_for([car] as Array[Node3D])
	var rolf := RolfView.new()
	rolf.name = "Rolf"
	rolf.stands_among = {"saw house": SAW_DOOR, "shed": POST_SOCKET, "yard": SHED_WAY_OUT, "office": HUT_DOOR}
	room.add_child(rolf)
	rolf.global_transform = _marker("StandOwner")
	add_person("rolf", rolf, SiteTalk.words("rolf/name"))
	_let_the_cat_in()
	if not _game._places.talks.ended.is_connected(_on_talk_ended):
		_game._places.talks.ended.connect(_on_talk_ended)
	_player.ground = Callable(room, "floor_at")
	_open = 1.0
	_find_where()
	if not _has_looked_at(MillWork.LAST_LOG):
		_sounds.have_ready(LastLog.SOUNDS)
	_game._places.errands.enter_mill()
	_fix.enter()


## Somebody who walks away in the middle of it still hears that he wants the bill.
func _on_talk_ended(who: String) -> void:
	if who == MillWork.ROLF and _game._places.play() == self:
		_rolf_said_it = _now()
		if _saw_may_run():
			_game._line_ready_at = maxf(_game._line_ready_at, _now() + LAST_LOG_AFTER + 0.5)    # the saw first, and Jocke after it
	if who != MillWork.ROLF or _game._places.play() != self or _has_heard_bill:
		return
	if str(_mill()["state"]) == MillJob.MENDED and bool(_mill()["mended"]) and int(_mill()["day"]) == int(_firm()["day"]) \
			and (_mill()["invoices"] as Array).is_empty() and not MillTalk.has_asked_for_bill(_state):
		_has_heard_bill = true
		say_aloud("rolf", str((SiteTalk.at(MillTalk.bill(_state)) as Array)[0]))


func _on_leave() -> void:
	_rolf_said_it = INF
	_last_log = null          # it hangs in the room, and goes with it
	_game._places.errands.leave_mill()
	_fix.leave()
	if _glass != null:
		_glass.leave()
		_glass = null
	_put_down(false)
	_in_hand = ""
	_loose.clear()
	_shown.clear()
	_plug_spots.clear()
	_burnt.clear()
	_thunder.clear()
	_put = null
	_take = null
	_straps.clear()
	_far.clear()
	_far_shown.clear()
	_player.ground = Callable()
	_player.pace = 1.0
	_squats = false
	if _cat != null:
		_cat.queue_free()
		_cat = null


func _spot(kind: String, target: String, at: Vector3, radius: float, reach: float, priority: int = 0) -> Interactable:
	var made := Interactable.new()
	made.kind = kind
	made.target = target
	made.radius = radius
	made.reach = reach
	made.priority = priority
	made.enabled = false
	room.add_child(made)
	made.global_position = at
	return made


func _marker(mark: String) -> Transform3D:
	return (room.get_node("Places/" + mark) as Node3D).global_transform


func _reach_round() -> void:
	var view: DeviceView = _devices["m_pc"]
	var side: Vector3 = view.global_basis.orthonormalized() * PC_SIDE
	var made: Interactable = _spot("port", "m_pc/eth0", Vector3.ZERO, 0.05, 2.1)
	made.faces_out = true
	made.enabled = true
	made.global_transform = Transform3D(Basis.looking_at(-side), _game._mouth(made.target).origin + side * 0.12)
	# In the saw house one stands at the end of the desk, a little further from the socket than usual.
	(_devices["m_saw"].get_node("Port_eth0") as Interactable).reach = SAW_REACH


## Where the feet are. Nobody is moved, and nobody notices when one place becomes another.
func _find_where() -> void:
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	spot = YARD
	if HUT_FLOOR.has_point(at):
		spot = OFFICE
	elif SAW_FLOOR.has_point(at):
		spot = SAW
	elif not IN_SHED.has_point(at) and at.distance_to(SIDES[SHED]) < SHED_ROUND:
		spot = SHED
	_player.pace = 1.0 if spot in [OFFICE, SAW] else (HALL_PACE if HALL.has_point(at) or IN_SHED.has_point(at) else YARD_PACE)
	var nearest: String = _side
	for side: String in SIDES:
		if at.distance_to(SIDES[side]) < at.distance_to(SIDES[nearest]):
			nearest = side
	if nearest != _side:
		_side = nearest
		_shown.clear()
		_dirty = true


func _follow_the_feet(delta: float) -> void:
	_drop_what_does_not_reach()
	var was: String = spot
	_find_where()
	var under_a_roof: bool = is_in_the_shed() or is_in_the_hall()
	if spot != was or under_a_roof != _under_a_roof:
		_under_a_roof = under_a_roof
		_game._steps._refresh_guide()
	var wanted: float = 1.0
	if spot == OFFICE:
		wanted = 0.25 if bool(room.call("is_door_open")) else 0.0
	elif spot == SAW:
		wanted = 0.4
	elif is_in_the_hall():
		wanted = 0.45
	elif is_in_the_shed():
		wanted = 0.45 if bool(room.call("is_shed_door_open")) else 0.3
	_open = move_toward(_open, wanted, delta * 1.6)
	room.call("set_open", _open)
	room.call("brush", _player.global_position, delta)
	mix.set_open(_open, _player.camera().global_position)


## No cable here is longer than a room, but for the one that is fastened to the walls. Its plug goes back to where it hung.
func _drop_what_does_not_reach() -> void:
	if _game._held == null:
		return
	var from: String = _side if _in_hand != "" else _spot_at(_game._held_fixed_port)
	if from == "":
		return
	var end: Vector3 = _anchor(_in_hand, _side).origin if _in_hand != "" else _game._mouth(_game._held_fixed_port).origin
	var feet := Vector2(_player.global_position.x, _player.global_position.z)
	if feet.distance_to(Vector2(end.x, end.z)) < REACHES and (from == SHED or spot != YARD or not _is_outside(from, feet)):
		return
	var words: String = "too_short_yard" if _in_hand != "" else "too_short"
	_game._hands._put_cable_away()
	_hud.say(_say(words), 6.0)


## A step over the threshold is still in the doorway.
func _is_outside(house: String, feet: Vector2) -> bool:
	return not (HUT_FLOOR if house == OFFICE else SAW_FLOOR).grow(0.9).has_point(feet)


func is_in_the_hall() -> bool:
	return spot == YARD and HALL.has_point(Vector2(_player.global_position.x, _player.global_position.z))


func is_in_the_shed() -> bool:
	return IN_SHED.has_point(Vector2(_player.global_position.x, _player.global_position.z))


func step_sound() -> String:
	if is_in_the_shed():
		# Planks where the table is, and trodden earth in the rest.
		return "step" if _player.global_position.x < 16.35 else yard_sound()
	if spot in [OFFICE, SAW] or is_in_the_hall() or _player.global_position.y > -0.42:
		return "step"
	return yard_sound()


func yard_sound() -> String:
	return "yard_step_snow" if mix.road() == "snow" else "yard_step"


# ---------------------------------------------------------------------------
# The door of the hut

func _swing_door() -> void:
	var is_open: bool = bool(room.call("is_door_open"))
	if bool(room.call("is_in_the_doors_way", _player.global_position)):
		if is_open:
			_hud.say(_say("door_way"), 3.0)
			return
		# It opens inward. Whoever stands behind it takes a step back.
		_player.step_to(Vector3(-0.72, 0, -2.0))
	room.call("set_door", not is_open)
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# The shed, and who lives there. Nothing in it is needed for the job, so no tag and no step says that it is there.

## In front of the leaf, or behind it, with the face towards it: how far along it, or -1.
func _along_the_shed_door(most: float) -> float:
	var leaf: Vector3 = (room.get_node("Shed/Door") as Node3D).global_position
	var feet: Vector3 = _player.global_position
	var along: float = feet.x - leaf.x
	return along if absf(feet.z - leaf.z) < most and along > -0.25 and along < 2.95 else -1.0


func close_by() -> Interactable:
	if bool(room.call("is_shed_door_open")) or _along_the_shed_door(1.1) == -1.0:
		return null
	var leaf: Interactable = room.get_node("Shed/Door/UseShed") as Interactable
	var way: Vector3 = -_player.camera().global_basis.z
	return leaf if way.z * (leaf.global_position.z - _player.global_position.z) > 0.0 and absf(way.z) > 0.35 else null


## Whoever walks into it leans on it, and it gives: nobody has to know that it can be clicked.
func _lean_on_the_door(delta: float) -> void:
	var to: float = signf((room.get_node("Shed/Door") as Node3D).global_position.z - _player.global_position.z)
	if bool(room.call("is_shed_door_open")) or _along_the_shed_door(0.62) == -1.0 or _player.wants.z * to < 0.5:
		_leans_on_it = 0.0
		return
	_leans_on_it += delta
	if _leans_on_it > 0.30:
		_leans_on_it = 0.0
		_roll_door()


func _roll_door() -> void:
	if bool(room.call("is_in_the_shed_doors_way", _player.global_position)):
		_hud.say(_say("door_way"), 3.0)
		return
	room.call("set_shed_door", not bool(room.call("is_shed_door_open")))
	_cat.hear()


## She has her places. On a wet evening the roof drips on the sack, so she lies on the table, under the lamp somebody has left on.
func _let_the_cat_in() -> void:
	# Rolf leaves the lamp on for her when it is dark or wet, and then she lies under it.
	var lamp_on: bool = bool(room.call("is_wet")) or SeasonLight.amount_for(int(_firm()["day"])) < DARK_BELOW
	room.call("set_shed_lamp", lamp_on, true)
	_cat = BarnCat.new()
	_cat.player = _player
	room.add_child(_cat)
	_cat.lie("table" if lamp_on else CAT_SITS[int(_firm()["day"]) % CAT_SITS.size()], _sounds)


func _stroke_the_cat() -> void:
	if _cat.is_stroking():
		return
	var at: Vector3 = _cat.over("PetBack")
	_player.step_to(at, 0.70, at)
	if at.y < 0.0 and _player.crouch_amount() < 0.5:
		_player.toggle_crouch()
		_squats = true
	_player.bend_over(at, 0.56)
	_leans_left = LEANS_FOR
	_bends = true
	_cat.stroke()


## Whoever went down for her gets up when he leaves her, or when she has had enough.
func _get_up_again() -> void:
	if _bends and not _cat.is_stroking() and (not _cat.lets() or _leans_left <= 0.0):
		_bends = false
		_player.straighten()
	if not _squats or _cat.is_stroking():
		return
	if _player.crouch_amount() < 0.1 and _cat.strokes > 1:
		_squats = false          # he got up by himself
	elif not _cat.lets() or _player.global_position.distance_to(_cat.global_position) > 1.5:
		_squats = false
		if _player.crouch_amount() > 0.5:
			_player.toggle_crouch()


func _has_looked_at(what: String) -> bool:
	return (_mill()["looked"] as Array).has(what)


func _read_in_the_shed(what: String) -> void:
	var reply: Dictionary = _host.submit(LookCommand.new(what))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play("paper", -14.0 if what != "cat_bowl" else -30.0)
	_hud.say(_say("read_" + what, {"metres": "%d m" % int(reply.get("metres", 0))}), 8.0)
	_reading = what


## What was read stays while one looks round, and goes when one turns to something else.
func _stop_reading(target: Interactable) -> void:
	if _reading != "" and target.target != _reading:
		_reading = ""
		_hud.clear_say()


# ---------------------------------------------------------------------------
# What the state shows

func _on_change(before: Dictionary) -> void:
	# The computer he put in himself gets its orders, and he has seen it.
	if not before.is_empty() and Errands.is_done_today(_state, "mill") and not Errands.is_done_today(before, "mill"):
		say_aloud("rolf", SiteTalk.words("rolf/mill/new_pc_works"))
	_show_brought()
	var is_cut: bool = str(_mill()["yard"]["copper"]) == MillJob.CUT
	room.call("set_cut", is_cut)
	for strap: Interactable in _straps:
		strap.enabled = not is_cut
	var in_post: String = _post_box()
	room.call("set_half_way", in_post)
	_take.enabled = in_post != ""
	_take.target = in_post
	mix.set_printing(OutWork.is_ok(_mill(), MillWork.INTERNET))
	CableMath.look_round(room)
	_sync_ends()
	_make_glass()
	_glass.refresh()
	_mark_the_plugs()
	_show_dead(before.is_empty())
	_refresh()
	_game._places.errands.show_mill()
	_fix.change(before)


## Whoever clicks a plug means its socket, wherever on the plug that is.
func _mark_the_plugs() -> void:
	for id: String in _own_devices:
		for port_name: String in _devices[id].port_names:
			var socket := _devices[id].get_node_or_null("Port_" + port_name) as Interactable
			if socket != null:
				socket.sticks_out = PLUG_LONG if _is_used(socket.target) or _line_in(socket.target) != "" else 0.0


func _is_dead(id: String) -> bool:
	return bool((_state["devices"].get(id, {}) as Dictionary).get("dead", false))


## No lamp is lit on it, and it is black round the socket where the cable from the yard sat.
func _show_dead(at_once: bool) -> void:
	for id: String in CAN_DIE:
		var view: DeviceView = _devices[id]
		view.set_powered(not _is_dead(id), at_once)
		if not _is_dead(id):
			if _burnt.has(id):
				_burnt[id].queue_free()
				_burnt.erase(id)
			continue
		if _burnt.has(id):
			continue
		var port: String = _yard_port(id)
		var mark := BurntMark.new()
		view.add_child(mark)
		mark.lie_round(view.mouth(port))
		_burnt[id] = mark


## The socket of it that the copper from the yard sits in, or usually sits in.
func _yard_port(id: String) -> String:
	for line: String in [TO_OFFICE, TO_SAW, WHOLE]:
		for port: String in (_ends.get(line, {}) as Dictionary).values():
			if port.get_slice("/", 0) == id:
				return port.get_slice("/", 1)
	return {"m_office": "5", "m_router": "lan2", "m_r5": "lan1"}.get(id, "1") as String


# ---------------------------------------------------------------------------
# The evening after the thunder

func _days_since_it_struck() -> int:
	return int(_firm()["day"]) - int(_mill()["storm_day"]) if int(_mill()["storm_day"]) >= 0 else 1000


func _begin_weather() -> void:
	var days: int = _days_since_it_struck()
	var wet: float = WET_DAYS[days] if days < WET_DAYS.size() else 0.0
	room.call("set_weather", wet, days > 1)
	mix.set_wet(wet)
	_thunder.clear()
	if days == 0:
		var first: float = _now() + _rng.randf_range(THUNDER_FIRST.x, THUNDER_FIRST.y)
		for light: float in [first, first + _rng.randf_range(THUNDER_AGAIN.x, THUNDER_AGAIN.y)]:
			_thunder.append_array([light, light + _rng.randf_range(THUNDER_BEHIND.x, THUNDER_BEHIND.y)])


func _watch_the_weather() -> void:
	if _thunder.size() > 0 and _now() >= _thunder[0]:
		_thunder.pop_front()
		if _thunder.size() % 2 == 1:
			room.call("flicker")
		else:
			mix.roll()
	if not _has_smelt and _days_since_it_struck() == 0 and spot == YARD and not _game._day_busy:
		_has_smelt = true
		_hud.say(_say("after_rain"), 5.0)


## The list has got through, and Rolf has said what he had to say. Then the saw is started once more: see LastLog.
func _hear_the_saw() -> void:
	# Jocke on the phone counts as well. What he has not begun waits until the blade stands still, unless he is asked.
	var somebody_talks: bool = _game._places.talks.is_on() or _speaking != "" or not _aloud.is_empty() or _game._day_busy or _now() < _game._line_ends_at
	if _has_run_out and (_game._day_busy or _game._places.talks.is_on()):
		# Everything is shown again after a command, which takes a moment. That is not for the middle of a walk.
		_has_run_out = false
		_host.submit(LookCommand.new(MillWork.LAST_LOG))
	if somebody_talks and _rolf_said_it != INF:
		_rolf_said_it = _now()
	elif is_instance_valid(_last_log) or (_rolf_said_it != INF and _saw_may_run()):
		_game._line_ready_at = maxf(_game._line_ready_at, _now() + 0.5)
	if is_instance_valid(_last_log) and not _last_log.is_queued_for_deletion():
		if somebody_talks:
			_last_log.hush()
			_rolf_said_it = _now()      # and when it is quiet it is tried again, unless it was heard running out
			return
		_last_log.follow(_open, not spot in [OFFICE, SAW], _to_the_hall())
	elif not somebody_talks and _now() >= _rolf_said_it + LAST_LOG_AFTER:
		_rolf_said_it = INF
		if _to_the_hall() > LastLog.NEAREST and int(_firm()["clock"]) < LAST_LOG_UNTIL and _saw_may_run():
			_last_log = LastLog.begin(room, _sounds)
			_last_log.switched_off.connect(func() -> void: _has_run_out = true)
			_last_log.follow(_open, spot != OFFICE, _to_the_hall())


func _saw_may_run() -> bool:
	return not _has_run_out and MillGuide.saw_may_run(_state)


func _to_the_hall() -> float:
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	return at.distance_to(at.clamp(HALL.position, HALL.end))


func _post_box() -> String:
	for id: String in IN_THE_POST:
		if bool(_state["devices"][id]["present"]):
			return id
	return ""


func _show_brought() -> void:
	var here: Dictionary[String, String] = {}
	for order: Dictionary in arrived():
		here[str(BOXES[str(order["item"])])] = str(order["item"])
	for node_name: String in BOXES.values():
		var box: Node3D = room.get_node("Brought/" + node_name) as Node3D
		box.visible = here.has(node_name)
		if here.has(node_name):
			(box.get_node("Unpack") as Interactable).target = here[node_name]
		elif _held == box:
			_put_down(false)


func _colour_of(port_a: String, port_b: String) -> Color:
	for port: String in [port_a, port_b]:
		if COLOURS.has(port) and _spot_at(port_a) == _spot_at(port_b):
			return Color(COLOURS[port])
	return Color.TRANSPARENT


func _features_of(id: String) -> Dictionary:
	var out: Dictionary = super(id)
	out["orders"] = true
	return out


func show_on_screen(id: String, at_start: bool) -> void:
	super(id, at_start)
	_show_list(id)


func _show_list(id: String) -> void:
	_game._monitors[id].screen.show_orders(id == "m_pc", bool(_mill().get("list_now", true)), int(_firm()["day"]))


## A cable that is too long has contact, and then it has not. The host says when it turns, and the list, the lamps and a
## ping all follow from that. It waits while an answer is still being written on a screen, or a page is open. A ping with a count
## asks the host again for every answer, so there it goes on.
func _watch_the_link() -> void:
	if int(_mill().get("turns_left", 0)) == 0:
		_turn = Vector2i(-1, 0)
		return
	var turn := Vector2i(int(_mill()["turn"]), int(_mill()["turns_left"]))
	if turn != _turn:
		# What it was late by is taken off the next one, or the hurry of a ping with a count would be lost at every turn.
		var late: float = clampf(_now() - _turn_until, 0.0, 1.0) if _turn.x >= 0 else 0.0
		_turn = turn
		_turn_until = _now() - late + float(_mill()["seconds_left"])
	if _now() < _turn_until or _game._day_busy or (_game._open_sheet != null and _game._open_sheet.is_open):
		return
	for id: String in _own_screens:
		if _game._monitors[id].screen.is_busy() and not _game._monitors[id].screen.is_counting():
			return
	_host.submit(LineTurnCommand.new())


func _second_passed(seconds: float) -> void:
	_turn_until -= seconds


## Whoever says that the list stays has sat there for a while.
func _look_after(id: String) -> float:
	return STAYS_SECONDS if id == MillWork.SAW_PC and bool(_mill()["mended"]) else super(id)


## They sit there when the list goes away.
func _see_it_go() -> void:
	if _game._mode == GarageGame.Mode.SEATED and _game._seated_at == MillWork.SAW_PC and not bool(_mill()["list_now"]) \
			and not (_mill()["looked"] as Array).has(MillWork.SEEN_GO) and _seated_since != INF and (_seated_since == 0.0 or _now() > _seated_since + LOOK_AFTER):
		_look_at(MillWork.SAW_PC)


func _on_process(delta: float) -> void:
	_game._places.errands.in_the_mill()
	_fix.on_process(delta)
	if _in_hand != "" and _game._held == null:
		# Somebody else took it out of the hand, such as the night.
		_in_hand = ""
		_loose.clear()
		_dirty = true
	_follow_the_feet(delta)
	if _dirty:
		_refresh()
	_cable_clock -= delta
	if _cable_clock <= 0.0:
		_cable_clock = 0.25
		_follow_the_cable()
	_watch_the_link()
	_see_it_go()
	_watch_the_weather()
	_hear_the_saw()
	# With a cable in the hand the black one is not there to be read. What is behind it is what is meant.
	var may_read: bool = _in_hand == "" and _game._held == null
	for pair: Array in _may_be_read:
		if is_instance_valid(pair[0]):
			(pair[0] as Interactable).enabled = may_read and bool(pair[1])
	_glass.tick(delta)
	if _held != null:
		_hold(delta)
	_leans_left -= delta
	_lean_on_the_door(delta)
	_get_up_again()


func _hold(delta: float) -> void:
	var camera: Camera3D = _player.camera()
	var level := Basis(Vector3.UP, camera.global_basis.get_euler().y)
	var wanted := Transform3D(level, camera.global_position + level * (BAG_OFFSET if _held_item == "s8_rolf" else HOLD_OFFSET))
	InArms.of(_held).set_sky(room.call("sky_light"), _open)
	# When it is far off it is in the arms at once.
	var far: bool = _held.global_position.distance_to(wanted.origin) > 3.0
	_held.global_transform = wanted if far else _held.global_transform.interpolate_with(wanted, clampf(delta * 14.0, 0.0, 1.0))


# ---------------------------------------------------------------------------
# The cables that go over the yard

func _spot_at(port_id: String) -> String:
	return str(_spot_of.get(port_id.get_slice("/", 0), ""))


func _is_fibre(port_id: String) -> bool:
	return port_id.ends_with("/fibre")


## Those there are now: which two spots each of them lies between.
func _lines() -> Dictionary:
	var out: Dictionary = {}
	if str(_mill()["yard"]["copper"]) == MillJob.CUT:
		out[TO_OFFICE] = [OFFICE, SHED]
		out[TO_SAW] = [SHED, SAW]
	else:
		out[WHOLE] = [OFFICE, SAW]
	if bool(_mill()["glass"]["open"]):
		out[FIBRE] = [OFFICE, SAW]
	return out


## The host's cable for one of them, or {} when it is not plugged in at both ends.
func _joined(line: String) -> Dictionary:
	var pair: Array = _lines().get(line, [])
	for cable: Dictionary in _state["cables"]:
		var a: String = str(cable["a"])
		var b: String = str(cable["b"])
		if _is_fibre(a) == (line == FIBRE) and pair.has(_spot_at(a)) and pair.has(_spot_at(b)) and _spot_at(a) != _spot_at(b):
			return cable
	return {}


func _is_used(port_id: String) -> bool:
	return _game._port_info(port_id).get("cable_id", -1) != -1


## The plug that sits in a port here while its other end hangs loose somewhere: which cable, or "".
func _line_in(port_id: String) -> String:
	for line: String in _ends:
		if (_ends[line] as Dictionary).values().has(port_id) and _joined(line).is_empty():
			return line
	return ""


func _sync_ends() -> void:
	var lines: Dictionary = _lines()
	for line: String in _ends.keys():
		if not lines.has(line):
			_ends.erase(line)
	for line: String in lines:
		if not _ends.has(line):
			_ends[line] = {}
			for at: String in lines[line]:
				_ends[line][at] = ""
		var cable: Dictionary = _joined(line)
		for at: String in lines[line]:
			if not cable.is_empty():
				_ends[line][at] = str(cable["a"]) if _spot_at(str(cable["a"])) == at else str(cable["b"])
			elif _is_the_hosts(line, at):
				_ends[line][at] = _the_hosts_end(line, at)
			elif _ends[line][at] != "" and (_is_used(_ends[line][at]) or not bool(_state["devices"][str(_ends[line][at]).get_slice("/", 0)]["present"])):
				_ends[line][at] = ""


## The host knows where the plugs are in the two houses.
func _is_the_hosts(_line: String, at: String) -> bool:
	return at != SHED


func _the_hosts_end(line: String, at: String) -> String:
	if line == FIBRE:
		return str(_mill()["glass"]["ends"][at]).trim_prefix(MillGlass.IN)
	return str(_mill()["yard"][at])


## Whether a plug of it is in this house at all. The fibre has to be brought in first.
func _has_come(line: String, at: String) -> bool:
	return line != FIBRE or str(_mill()["glass"]["ends"][at]) != ""


## What the host is told about a plug whose other end is not joined to anything.
func _end_command(line: String, port: String) -> NetCommand:
	return YardPlugCommand.new(_side, port) if line != FIBRE else FibreEndCommand.new(_side, port if port != "" else MillGlass.IN)


func _make_glass() -> void:
	if _glass != null:
		return
	_glass = MillGlassPlay.new()
	_glass.setup(self)
	room.add_child(_glass)


## The converters hang where the player put them, before a cable is laid to them.
func _furnish() -> void:
	_make_glass()
	_glass.place_boxes()


func _anchor(line: String, at: String) -> Transform3D:
	if line == FIBRE:
		return _marker("Fibre" + at.capitalize())
	return _marker("YardShed" + ("Office" if line == TO_OFFICE else "Saw") if at == SHED else "Yard" + at.capitalize())


func _hangs_at(line: String, at: String) -> Transform3D:
	if line == FIBRE:
		return _marker("LooseFibre" + at.capitalize())
	return _marker("LooseShed" + ("Office" if line == TO_OFFICE else "Saw") if at == SHED else "Loose" + at.capitalize())


func _other_end(line: String) -> String:
	for at: String in _lines().get(line, []):
		if at != _side:
			return at
	return ""


## Lays the end of each that is nearest, and hides the ones that have none there. The other ends have pictures of their own.
func _refresh() -> void:
	_dirty = false
	var lines: Dictionary = _lines()
	for line: String in _loose.keys():
		if not lines.has(line) or (not _joined(line).is_empty() and _in_hand != line):
			if is_instance_valid(_loose[line]):
				_loose[line].queue_free()
			_loose.erase(line)
			_shown.erase(line)
	for line: String in lines:
		_lay(line, (lines[line] as Array).has(_side) and _has_come(line, _side))
	_show_far(lines)
	for key: String in _plug_spots:
		var line: String = key.get_slice("/", 0)
		var at: String = key.get_slice("/", 1)
		_plug_spots[key].enabled = lines.has(line) and _has_come(line, at) and _in_hand != line and _joined(line).is_empty() and str(_ends[line][at]) == ""


func _lay(line: String, is_here: bool) -> void:
	if _in_hand == line:
		return
	var cable: Dictionary = _joined(line)
	var view: CableView = _game._cables.get(int(cable["id"])) as CableView if not cable.is_empty() else _loose.get(line) as CableView
	if view == null:
		if not cable.is_empty():
			return
		view = _new_view(line)
		_loose[line] = view
	_dress(view, line)
	view.visible = is_here
	if not is_here:
		return
	var port: String = str(_ends[line][_side])
	var now: String = "%d %s %s" % [view.get_instance_id(), _side, port]
	if _shown.get(line, "") == now:
		return
	_shown[line] = now
	view.port_a = port
	view.port_b = str(_ends[line][_other_end(line)])
	view.seat(0, _game._mouth(port) if port != "" else _hangs_at(line, _side), false)
	view.run_out_of(1, _anchor(line, _side))


## The ends that are not at _side, as they are seen through a door or from the yard.
func _show_far(lines: Dictionary) -> void:
	var there: Dictionary[String, bool] = {}
	for line: String in lines:
		for at: String in lines[line]:
			if at == _side or not _has_come(line, at):
				continue
			var key: String = line + "/" + at
			there[key] = true
			if not _far.has(key):
				_far[key] = _new_view(line)
				_far_shown.erase(key)
			var port: String = str(_ends[line][at])
			if _far_shown.get(key, "-") == port:
				continue
			_far_shown[key] = port
			_far[key].seat(0, _game._mouth(port) if port != "" else _hangs_at(line, at), false)
			_far[key].run_out_of(1, _anchor(line, at))
	for key: String in _far.keys():
		if not there.has(key):
			_far[key].queue_free()
			_far.erase(key)
			_far_shown.erase(key)


func _new_view(line: String) -> CableView:
	var view := CableView.new()
	_dress(view, line)
	_game._places.cable_home().add_child(view)
	return view


var _may_be_read: Array[Array] = []               # what is printed on it, and whether it is there to be read


## The black cable can be read anywhere on it, from the hole in the wall to the plug. On the shed wall it is the knife
## that is meant, once there is something in the box to plug the ends into.
func _follow_the_cable() -> void:
	var is_cutting: bool = _game._guide_step == "mill_cut" and _post_box() != ""
	_may_be_read.clear()
	for read: Interactable in _spots("mark"):
		var at: String = read.target.trim_prefix("mark_")
		var pieces: Array = {OFFICE: ["InOffice"], SAW: ["InSaw"], SHED: ["DownThePost", "AtPost"]}[at]
		var seen: Array[Node3D] = []
		var points := PackedVector3Array()
		for piece: String in pieces:
			var run := room.get_node("Line/" + piece) as CableRun
			seen.append(run)
			points.append_array(run.global_transform * CableRun.smooth_path(run.points, 0.05))
		if at != SHED:
			# It comes out of the wall behind the first point.
			points = points.slice(1)
			for line: String in [WHOLE, TO_OFFICE if at == OFFICE else TO_SAW]:
				var view: CableView = _picture_of(line, at)
				if view != null and view.is_visible_in_tree():
					seen.append(view)
					var rest: PackedVector3Array = CableRun.smooth_path(view.path(), 0.05)
					rest.reverse()
					points.append_array(_up_to_the_plug(rest) if str((_ends[line] as Dictionary).get(at, "")) != "" else rest)
		read.along = read.global_transform.affine_inverse() * points
		read.radius = CABLE_ROUND
		read.set_meta("seen", seen)
		_may_be_read.append([read, at != SHED or not is_cutting])
		if at == SHED:
			for cut: Interactable in _spots("cut"):
				cut.along = cut.global_transform.affine_inverse() * (points + PackedVector3Array([cut.global_position])) if is_cutting else PackedVector3Array()
				if is_cutting:
					cut.set_meta("seen", seen)


## The way of a cable without its last bit: whoever looks at a plug means the plug.
func _up_to_the_plug(way: PackedVector3Array) -> PackedVector3Array:
	var left: int = way.size()
	var gone: float = 0.0
	while left > 1 and gone < PLUG_ROOM:
		gone += way[left - 1].distance_to(way[left - 2])
		left -= 1
	return way.slice(0, left)


## The picture of the end of a line that is in this house, or null when there is none, or it is in the hand.
func _picture_of(line: String, at: String) -> CableView:
	if not (_lines().get(line, []) as Array).has(at) or _in_hand == line:
		return null
	if at != _side:
		return _far.get(line + "/" + at) as CableView
	var cable: Dictionary = _joined(line)
	return _loose.get(line) as CableView if cable.is_empty() else _game._cables.get(int(cable["id"])) as CableView


func _dress(view: CableView, line: String) -> void:
	var is_glass: bool = line == FIBRE
	view.radius = FIBRE_RADIUS if is_glass else YARD_RADIUS
	view.use_plug(FIBRE_PLUG if is_glass else CableView.PLUG_SCENE)
	view.colour = YELLOW if is_glass else BLACK
	view.falls = is_glass


func _make_plug_spots() -> void:
	for pair: Array in [[WHOLE, OFFICE], [WHOLE, SAW], [TO_OFFICE, OFFICE], [TO_OFFICE, SHED], [TO_SAW, SHED], [TO_SAW, SAW], [FIBRE, OFFICE], [FIBRE, SAW]]:
		var hangs: Transform3D = _hangs_at(pair[0], pair[1])
		_plug_spots["%s/%s" % pair] = _spot("loose", "%s/%s" % pair, hangs.origin + hangs.basis.z * 0.02, 0.070 if pair[0] == FIBRE else 0.040, 2.0)


## A socket was clicked, and a cable that goes over the yard has something to do with it.
func click_port(port_id: String) -> bool:
	var sits: String = _line_in(port_id)
	if _in_hand == "":
		if _game._held != null:
			if sits != "":
				_hud.say(_say("in_use"), 4.0)
			return sits != ""
		if sits != "":
			_in_hand = sits
			if _is_the_hosts(sits, _side):
				var out: Dictionary = _host.submit(_end_command(sits, ""))
				if not bool(out["ok"]):
					_in_hand = ""
					_hud.say(str(out["text"]), 6.0)
					return true
			_ends[sits][_side] = ""
			_grab(sits, port_id)
			return true
		for line: String in _lines():
			var cable: Dictionary = _joined(line)
			if not cable.is_empty() and [str(cable["a"]), str(cable["b"])].has(port_id):
				_pull(line, cable, port_id)
				return true
		if _is_fibre(port_id):
			# Only one thing fits in there.
			if not _has_come(FIBRE, _side) or _ends[FIBRE][_side] != "":
				_hud.say(_say("glass_not_here"), 5.0)
				return true
			_grab(FIBRE)
			_plug_in(port_id)
			return true
		return false
	_plug_in(port_id)
	return true


## Out of a port, with the other end still in its own.
func _pull(line: String, cable: Dictionary, port_id: String) -> void:
	var id: int = int(cable["id"])
	var view: CableView = _game._cables[id]
	var far: String = _other_end(line)
	var other: String = str(_ends[line][far])
	_in_hand = line
	_game._cables.erase(id)
	var reply: Dictionary = _host.submit(DisconnectCableCommand.new(id, port_id))
	if not bool(reply["ok"]):
		_in_hand = ""
		_game._cables[id] = view
		_hud.say(str(reply["text"]))
		return
	_ends[line] = {_side: "", far: other}
	_loose[line] = view
	view.cable_id = -1
	_grab(line, port_id)


## Its plug here is in the player's hand.
func _grab(line: String, from_port: String = "") -> void:
	var view: CableView = _loose.get(line) as CableView
	if view == null:
		return
	_in_hand = line
	_shown.erase(line)
	_game._held = view
	_game._held_end = 0
	if _side == SHED:
		view.goes_over(Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(POST_EDGE, POST_SHELF.y + 0.07, _anchor(line, _side).origin.z)))
	_game._held_fixed_port = str(_ends[line][_other_end(line)])
	if from_port != "":
		_sounds.play_at("plug_out", _game._mouth(from_port).origin)
	else:
		_sounds.play("cable_take", -6.0)
	_dirty = true
	_game._steps._refresh_guide()


func _plug_in(port_id: String) -> void:
	var line: String = _in_hand
	var view: CableView = _game._held
	var where: Vector3 = _game._mouth(port_id).origin
	if _is_used(port_id) or _line_in(port_id) != "":
		_hud.say(_say("in_use"), 4.0)
		return
	if _is_fibre(port_id) != (line == FIBRE):
		_hud.say(_say("fits_not_fibre" if line == FIBRE else "fits_not_copper"), 6.0)
		return
	var other: String = str(_ends[line][_other_end(line)])
	if other != "":
		var reply: Dictionary = _host.submit(ConnectCableCommand.new(other, port_id))
		if not bool(reply["ok"]):
			_hud.say(str(reply["text"]), 8.0)
			return
		# The host made the cable. Its picture is the one in the player's hand.
		var id: int = int(reply["cable_id"])
		if _game._cables.has(id) and _game._cables[id] != view:
			_game._cables[id].queue_free()
		view.cable_id = id
		_game._cables[id] = view
		_loose.erase(line)
	elif _is_the_hosts(line, _side):
		var left: Dictionary = _host.submit(_end_command(line, port_id))
		if not bool(left["ok"]):
			_hud.say(str(left["text"]), 8.0)
			return
	_ends[line][_side] = port_id
	_empty_hand()
	view.seat(0, _game._mouth(port_id), true)
	view.settle()
	view.port_a = port_id
	view.port_b = other
	_shown[line] = "%d %s %s" % [view.get_instance_id(), _side, port_id]
	_sounds.play_at("plug_in", where)
	if other == "":
		_hud.say(_say("other_end_loose", {"where": _say("at_" + _other_end(line))}), 6.0)
	_dirty = true
	_game._steps._refresh_guide()


func _empty_hand() -> void:
	_in_hand = ""
	_game._held = null
	_game._held_fixed_port = ""


## It is not put away: nobody has another one. It hangs where it comes out of the wall.
func let_go() -> bool:
	if _in_hand == "":
		return false
	var line: String = _in_hand
	_ends[line][_side] = ""
	_empty_hand()
	_shown.erase(line)
	_refresh()
	if _loose.has(line):
		_loose[line].settle()
	_sounds.play("cable_drop", -8.0)
	_hud.say(_say("hangs"), 2.5)
	_game._steps._refresh_guide()
	return true


func holding() -> Array:
	if _in_hand == "":
		return []
	return [_say("hold_fibre" if _in_hand == FIBRE else "hold_cable", {"where": _say("at_" + _other_end(_in_hand))}), _say("hold_old_how" if _in_hand != FIBRE and _game._guide_step == "mill_fibre_join" else "hold_cable_how")]


## Nobody cuts a customer's cable by looking at it: what it means comes first, and then it is asked.
func _look_at_the_coil() -> void:
	_game._errands.ask({"title": _say("cut_title"), "lines": [_say("cut_is"), _say("cut_means")], "buttons": [{"id": "leave", "text": _say("cut_leave")}, {"id": "cut", "text": _say("cut_do")}]}, func(answer: String) -> void:
		_game._desk._close_sheet()
		if answer == "cut":
			_cut())


func _cut() -> void:
	var cable: Dictionary = _joined(WHOLE)
	var reply: Dictionary = _host.submit(CutCableCommand.new(int(cable["id"]) if not cable.is_empty() else -1))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 6.0)
		return
	_sounds.play_at("plug_strip_out", POST_SOCKET, -2.0)
	# Jocke says over the phone what the two halves are for. What was said about cutting it is over.
	_hud.clear_say()


# ---------------------------------------------------------------------------
# Looking and clicking

func _prompt(target: Interactable, free_hands: String) -> Array:
	_stop_reading(target)
	var socket: Interactable = _socket_meant(target)
	if socket != null:
		return _game._prompt_for(socket)
	if _is_glass(target):
		return _glass.prompt(target, free_hands)
	if _held != null and target.kind != "door":
		return _prompt_holding(target)
	if target.kind == "door" and target.target == "shed":
		return [_say("shed_shut" if bool(room.call("is_shed_door_open")) else "shed_open"), true, ""]
	if target.kind == "door":
		return [_say("door_shut" if bool(room.call("is_door_open")) else "door_open"), true, ""]
	match target.kind:
		"port":
			return _prompt_port(target.target)
		"loose":
			var line: String = target.target.get_slice("/", 0)
			return [_say("pick_fibre" if line == FIBRE else "pick_plug", {"where": _say("at_" + _other_end(line))}), free_hands == "", free_hands]
		"cut":
			return [_say("cut" if _game._guide_step == "mill_cut" else "cut_look"), free_hands == "", free_hands]
		"strap":
			return [_say("strap"), free_hands == "", free_hands]
		"leave":
			return [_game._places.outing.prompt("car"), free_hands == "", free_hands]
		"mark":
			return [_say("mark"), free_hands == "", free_hands]
		"router5":
			if _is_dead(target.target):
				return [_game._places.outing.prompt("look", {"device": _the(_called(target.target))}), free_hands == "", free_hands]
		"take":
			return [_say("take", {"thing": _the(_thing_in(target.target))}), free_hands == "", free_hands]
		"old_cable":
			return [_say("read_mark"), free_hands == "", free_hands]
		"shed_lamp":
			return [_say("lamp_off" if bool(room.call("is_shed_lamp_on")) else "lamp_on"), true, ""]
		"cat":
			if _cat.is_stroking():
				return ["", false, ""]
			if not _cat.lets():
				return [_say("cat_enough"), false, ""]
			return [_say("cat_stroke_name" if _has_looked_at("cat_bowl") else "cat_stroke"), free_hands == "", free_hands]
		"look":
			if target.target == "scale" or TO_READ.has(target.target):
				return [_say("look_" + target.target), free_hands == "", free_hands]
			return [_game._places.outing.prompt("look", {"device": _the(_called(target.target))}), free_hands == "", free_hands]
		"box":
			if CARRIED.has(target.target):
				return [_say("pick_up", {"thing": _the(_name_of(target.target))}), free_hands == "", free_hands]
			return [_game._places.outing.prompt("box", {"thing": _the(_name_of(target.target))}), free_hands == "", free_hands]
	return []


func _prompt_port(port_id: String) -> Array:
	var label: String = port_label(port_id)
	var sits: String = _line_in(port_id)
	if _in_hand != "":
		if _is_used(port_id) or sits != "":
			return ["In use: " + label, false, "Needs a free port."]
		return ["Plug in: " + label, true, ""]
	if sits != "":
		return ["Pull the plug: " + label, true, ""] if _game._held == null else ["In use: " + label, false, "Needs a free port."]
	if _game._held == null and _is_fibre(port_id) and not _is_used(port_id):
		return [_say("plug_fibre", {"port": label}), true, ""]
	return []


## What the fibre and its ladders answer for: their own things, and everything while the drum is carried, but not the doors.
func _is_glass(target: Interactable) -> bool:
	return target.kind.begins_with("glass_") or target.kind == "ladder" or (_glass.is_carrying() and target.kind != "door")


func _use(target: Interactable) -> bool:
	var socket: Interactable = _socket_meant(target)
	if socket != null:
		_game._hands._click_port(socket.target)
		return true
	if _is_glass(target):
		_glass.use(target)
		return true
	if target.kind == "door":
		_roll_door() if target.target == "shed" else _swing_door()
		return true
	if _held != null:
		_use_holding(target)
		return true
	if _game._held != null:
		match target.kind:
			"port":
				_game._hands._click_port(target.target)
			_:
				_hud.nudge_prompt()
		return true
	match target.kind:
		"loose":
			_grab(target.target.get_slice("/", 0))
		"cut":
			_look_at_the_coil()
		"strap":
			_hud.say(_say("strap_said"), 5.0)
		"mark":
			_read_mark(target.target)
		"old_cable":
			_read_in_the_shed("old_cable")
		"shed_lamp":
			room.call("set_shed_lamp", not bool(room.call("is_shed_lamp_on")))
			mix.play("old_switch")
			_cat.hear()
		"cat":
			_stroke_the_cat()
		"router5":
			if not _is_dead(target.target):
				return false
			_look_closely(target.target)
		"take":
			_take_out(target.target)
		"look":
			if TO_READ.has(target.target):
				_read_in_the_shed(target.target)
			else:
				_look_closely(target.target)
		"box":
			if CARRIED.has(target.target):
				_pick_up(target)
			else:
				_put_up(target.target)
		_:
			return false
	return true


func _read_mark(mark: String) -> void:
	var is_first: bool = MillGuide.marks_read(_state).is_empty()
	var reply: Dictionary = _host.submit(LookCommand.new(mark))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play("paper", -14.0)
	_hud.say(_say("mark_read_first" if is_first else "mark_read", {"metres": "%03d" % int(reply["metres"])}), 6.0)


func _look_closely(id: String) -> void:
	if id == "scale":
		_hud.say(_say("scale"), 5.0)
		return
	_look_at(id)
	_sounds.play("paper", -12.0)
	if _is_dead(id):
		_hud.say(_say("looked_dead", {"device": _capital(_the(_called(id)))}), 6.0)
		return
	var device: Dictionary = _state["devices"].get(id, {})
	var is_lit: bool = bool(device.get("powered", false)) and str(device.get("kind", "")) in ["switch", "router"]
	_hud.say(_say("looked_lit" if is_lit else "looked", {"device": DeviceNames.first(_called(id))}), 6.0 if is_lit else 5.0)


func _look_at(id: String) -> void:
	_host.submit(LookCommand.new(id))


func _called(id: String) -> String:
	return str((_state["devices"].get(id, {}) as Dictionary).get("name", ""))


func _name_of(item: String) -> String:
	return str(order_of_item(item).get("name", ""))


func _capital(words: String) -> String:
	return words.left(1).to_upper() + words.substr(1)


## Its name inside a sentence.
func _the(called: String) -> String:
	if called.begins_with("Sawmill's"):
		return "the s" + called.substr(1)
	return called if called.contains("'s ") or called.begins_with("the ") else "the " + called


## Tab: the drawing.
func key(code: Key) -> bool:
	if code != KEY_TAB:
		return false
	if _sketch == null:
		_sketch = _game.get("_sketch_sheet") as Sheet
		if _sketch == null:
			_sketch = SketchSheet.new()
			_game._places.add_sheet(_sketch)
	_sketch.call("show_sketch", place, _state)
	return true


# ---------------------------------------------------------------------------
# What was brought along, and the box on the post

func in_the_middle_of() -> Dictionary:
	return _glass.in_the_middle_of() if _glass != null else {}


func is_beside(device_id: String) -> bool:
	return str(_spot_of.get(device_id, "")) == spot


func card_line() -> String:
	return _glass.card_line() if _glass != null else ""


func held_words() -> String:
	return _glass.held_words() if _glass != null else ""


func too_far_words() -> String:
	return _say("ladder_how") if _glass != null and _glass.is_on_ladder() else super.too_far_words()


func has_told(step: String) -> bool:
	return _glass != null and _glass.has_told(step)


## A converter is small, and so are its sockets. Whoever clicks the box itself means the one that is next, and with a plug in the hand the one it fits in: that socket, or null.
func _socket_meant(target: Interactable) -> Interactable:
	var box: String = target.target.get_slice("/", 0)
	if not target.kind in ["look", "port"] or not MillGlass.BOX_OF.values().has(box) or _held != null or _glass.is_carrying():
		return null
	if target.kind == "port" and _game._held == null and _in_hand == "":
		return null
	var side: String = MillGlass.side_of(box)
	var port: String = ""
	if _in_hand == FIBRE or (_game._held == null and str(_mill()["glass"]["ends"][side]) == MillGlass.IN):
		port = box + "/fibre"
	elif _game._held == null or _in_hand != "" or _game._held_fixed_port.get_slice("/", 0) != box:
		port = box + "/lan"
	if port == "" or port == target.target or _is_used(port) or _line_in(port) != "":
		return null
	for node: Node in room.get_tree().get_nodes_in_group("interactable"):
		if (node as Interactable).kind == "port" and (node as Interactable).target == port:
			return node as Interactable
	return null


func has_hands_full() -> bool:
	return _held != null or _game._held != null or _glass.is_carrying()


func _pick_up(target: Interactable) -> void:
	_held = target.get_parent() as Node3D
	_held_item = target.target
	_held_home = _held.transform
	_put.enabled = true
	# What is in the arms is not in the way of what is looked at.
	target.enabled = false
	_held_spot = target
	_leave_the_drift(true)
	InArms.take(_held, _held_item == "s8_rolf")
	_player.carrying = true
	_sounds.play("cable_take", -5.0)
	_game._steps._refresh_guide()


## The broken one that what is in the arms can take the place of, or "".
func _swaps_with() -> String:
	return str((_mill()["swaps"] as Dictionary).get(_held_item, ""))


func _is_for_swap(target: Interactable) -> bool:
	var old: String = _swaps_with()
	if old == "":
		return false
	return target.target == old and target.kind in ["look", "router5", "take"] or target.kind == "put" and IN_THE_POST.has(old)


## The new one where the broken one was. Every cable goes back in its port, so it keeps its colour as well.
func _swap() -> void:
	var old: String = _swaps_with()
	var values: Dictionary = {"thing": _capital(_the(_name_of(_held_item))), "dead": _the(_called(old))}
	var words: String = "swapped_router" if _held_item == "r5" else "swapped"
	var colours: Dictionary[String, Color] = {}
	for id: int in _game._cables:
		for port: String in [_game._cables[id].port_a, _game._cables[id].port_b]:
			colours[port] = _game._cables[id].colour
	if not bool(unpack_item(_held_item, true)["ok"]):
		return
	for id: int in _game._cables:
		for port: String in [_game._cables[id].port_a, _game._cables[id].port_b]:
			if colours.has(port):
				_game._cables[id].colour = colours[port]
	_put_down(false)
	_sounds.play("cable_drop", -8.0)
	_shown.clear()
	_dirty = true
	_hud.say(_say(words, values), 7.0)


## The sawdust it stood in is not picked up.
func _leave_the_drift(lifted: bool) -> void:
	var drift: Node3D = _held.find_child("Drift", true, false) as Node3D
	if drift != null:
		drift.visible = not lifted


## The number at both ends has been read. Until then nothing here says what is the matter.
func _knows_the_length() -> bool:
	var looked: Array = _mill()["looked"]
	return looked.has("mark_office") and looked.has("mark_saw")


func _prompt_holding(target: Interactable) -> Array:
	if _is_for_swap(target):
		return [_say("swap", {"thing": _the(_name_of(_held_item)), "dead": _the(_called(_swaps_with()))}), true, ""]
	match target.kind:
		"put":
			return [_say("put", {"thing": _the(_name_of(_held_item))}), true, ""]
		"leave":
			return [_game._places.outing.prompt("car"), false, _say("hold_box_car", {"thing": _the(_name_of(_held_item))})]
	return [_say("hold_box", {"thing": _the(_name_of(_held_item))}), false, _say("hold_box_swap", {"dead": _the(_called(_swaps_with())), "where": _say("at_" + str(_spot_of[_swaps_with()]))}) if _swaps_with() != "" else _say("hold_box_where" if _knows_the_length() else "hold_box_back")]


func _use_holding(target: Interactable) -> void:
	if _is_for_swap(target):
		_swap()
		return
	match target.kind:
		"put":
			var thing: String = _the(_name_of(_held_item))
			var reply: Dictionary = unpack_item(_held_item)
			if bool(reply["ok"]):
				_put_down(false)
				_hud.say(_say("placed_post", {"thing": _capital(thing)}), 5.0)
		_:
			_hud.nudge_prompt()


func _put_up(item: String) -> void:
	if bool(unpack_item(item)["ok"]):
		_hud.say(_say("placed_" + item), 7.0)


## Back in the office, where it lay. In the arms it goes along, so there is nothing to fetch.
func _put_down(told: bool) -> void:
	if _held == null:
		return
	InArms.let_go(_held)
	_held.transform = _held_home
	_leave_the_drift(false)
	_held_spot.enabled = true
	_held = null
	_held_item = ""
	_player.carrying = false
	if _put != null and is_instance_valid(_put):
		_put.enabled = false
	if told:
		_sounds.play("cable_drop", -6.0)
		_hud.say(_say("back_down"), 3.0)
	_game._steps._refresh_guide()


func _put_back() -> bool:
	if _glass.put_back():
		return true
	if _held == null:
		return false
	_put_down(true)
	return true


func _order_in(device_id: String) -> Dictionary:
	for order: Dictionary in _firm()["orders"]:
		if str(order.get("site", "")) == place and str(order["state"]) == "placed" and str(order.get("device", "")) == device_id:
			return order
	return {}


func _thing_in(device_id: String) -> String:
	return str(_order_in(device_id).get("name", _called(device_id)))


func _take_out(device_id: String) -> void:
	if (_lines().keys() as Array).any(func(line: String) -> bool: return str((_ends[line] as Dictionary).get(SHED, "")) != ""):
		_hud.say(_say("take_has_cable", {"thing": _the(_thing_in(device_id))}), 5.0)
		return
	var thing: String = _the(_thing_in(device_id))
	var reply: Dictionary = _host.submit(UnplaceDeviceCommand.new(int(_order_in(device_id).get("id", -1))))
	if bool(reply["ok"]):
		_sounds.play("cable_take", -5.0)
	_hud.say(_say("thrown_away" if bool(reply.get("broken", false)) else "taken_out", {"thing": _capital(thing)}) if bool(reply["ok"]) else str(reply["text"]), 5.0)


# ---------------------------------------------------------------------------
# The yellow tags

## Out of doors a tag stands over what hides the place. Whoever is in the shed or in the hall is shown the way out first.
func marks_for(target: Dictionary) -> Array[Dictionary]:
	if _glass != null and not _glass.in_the_middle_of().is_empty():
		return _glass.marks("")
	if _glass != null and _held == null and (_game._guide_step == "mill_fibre_join" or _glass.has_place_for_it()):
		return _say_where(_glass.marks("mill_fibre_join"))
	return _say_where(_marks_in_sight(target))


func _say_where(marks: Array[Dictionary]) -> Array[Dictionary]:
	# From a ladder it is only what the hand reaches that is marked, and there is nothing in between.
	if not spot in [YARD, SHED] or _glass.is_on_ladder():
		return marks
	for mark: Dictionary in marks:
		if not mark.has("at") or mark.has("mouths"):
			continue
		var at: Vector3 = mark["at"]
		var there := Vector2(at.x, at.z)
		if is_in_the_shed() and not IN_SHED.has_point(there):
			var out: Dictionary = {"text": _say("way_yard"), "at": SHED_WAY_OUT}
			if not bool(room.call("is_shed_door_open")):
				out.merge({"kind": "door", "targets": ["shed"]})
			return [out]
		if is_in_the_hall() and not HALL.has_point(there):
			if there.distance_to(Vector2(SAW_DOOR.x, SAW_DOOR.z)) < 0.5:
				return [{"text": _say("way_saw"), "at": SAW_INNER_DOOR}]
			return [{"text": _say("way_yard"), "at": HALL_WAY_OUT}]
		# What is done there is said when one sees it. From behind a house it is called by its name.
		if str(mark.get("kind", "")) in ["ladder", "glass_drum"]:
			mark["far"] = _say("far_" + str(mark["kind"]))
		mark["past"] = IN_THE_WAY
	return marks


func _marks_in_sight(target: Dictionary) -> Array[Dictionary]:
	if _held != null:
		var old: String = _swaps_with()
		if old != "" and _spot_of[old] != SHED:
			for there: Interactable in _spots("look") + _spots("router5"):
				if there.target == old:
					return _tag("put", there) if spot == _spot_of[old] else _way(_spot_of[old])
		# Where it can stand is said when it has been told what it is for. Until then the card's own errand is marked.
		if _knows_the_length() or old != "" or str(target["kind"]) == "post":
			return _tag("put", _put) if spot == SHED else _way(SHED)
	match str(target["kind"]):
		"map":
			if not spot in [YARD, SHED]:
				return _way(YARD)
			var car: Array[Dictionary] = super.marks_for(target)
			for one: Dictionary in car:
				one["text"] = _game._places.outing.mark("car")
			return car
		"person":
			return super.marks_for(target) if spot == OFFICE else _way(OFFICE)
		"device":
			return super.marks_for(target) if spot == _spot_of.get(str(target["device"]), "") else _way(str(_spot_of.get(str(target["device"]), "")))
		"mark":
			var where: String = str(target["mark"]).trim_prefix("mark_")
			# Whoever is in the other house already reads the one there first.
			if spot in [OFFICE, SAW] and not (_mill()["looked"] as Array).has("mark_" + spot):
				where = spot
			for read: Interactable in _spots("mark"):
				if read.target == "mark_" + where:
					# On the cable itself, a little below where it comes through the wall.
					if spot != where:
						return _way(where)
					if not TAG_ON_CABLE.has(where):
						return _tag("mark", read)
					return [{"text": _say("mark_mark"), "at": _marker("Hole" + where.capitalize()).origin + (TAG_ON_CABLE[where] as Vector3), "kind": "mark", "targets": [read.target]}]
		"post":
			return _marks_at_post()
		"thing":
			if spot != OFFICE:
				return _way(OFFICE)
			var unpacked: Array[Dictionary] = _tag_boxes("mark_unpack", func(item: String) -> bool: return not CARRIED.has(item))
			return unpacked if not unpacked.is_empty() else _marks_to_carry(_mill()["swaps"] as Dictionary)
		"cable":
			return _marks_for_join()
		"black":
			return _marks_for_black(target["in"])
		"glass":
			return _glass.marks(str(target["step"]))
	return super.marks_for(target)


func _marks_at_post() -> Array[Dictionary]:
	if _post_box() != "":
		for cut: Interactable in _spots("cut"):
			_follow_the_cable()
			return _tag("cut", cut) if spot == SHED else _way(SHED)
	if spot != OFFICE:
		return _way(OFFICE)
	return _marks_to_carry({})


## What was bought for it comes before the one that was in the bag. With `of`, only what is in that.
func _marks_to_carry(of: Dictionary) -> Array[Dictionary]:
	var fits: Callable = func(item: String) -> bool: return CARRIED.has(item) and (of.is_empty() or of.has(item))
	var bought: bool = arrived().any(func(order: Dictionary) -> bool: return fits.call(str(order["item"])) and str(order["item"]) != "s8_rolf")
	return _tag_boxes("mark_pick_up", func(item: String) -> bool: return fits.call(item) and (item != "s8_rolf" or not bought))


func _tag_boxes(words: String, which: Callable) -> Array[Dictionary]:
	for box: Interactable in _spots("box"):
		if box.is_visible_in_tree() and which.call(box.target):
			return [{"text": _say(words), "at": box.global_position + Vector3(0, 0.20, 0), "kind": "box", "targets": [box.target]}]
	return []


## The plugs of the old cable that are still in: the one in this room, or the way to the next.
func _marks_for_black(left: Array) -> Array[Dictionary]:
	for one: Dictionary in left:
		if str(one["spot"]) == spot:
			var port: Array = [one["port"]]
			return [{"text": _say("mark_black"), "mouths": _game._steps._mouths(port), "around": _game._steps._around_port(port), "kind": "port", "targets": port}]
	return _way(str(left[0]["spot"])) if not left.is_empty() else [] as Array[Dictionary]


## The two halves have to meet: the plugs by the post first, and then whichever end hangs loose in a house.
func _marks_for_join() -> Array[Dictionary]:
	if _in_hand in [TO_OFFICE, TO_SAW] and spot == SHED:
		var free: Array = Guide.free_ports(_state, _post_box(), NetworkSim.WAN).filter(func(port: String) -> bool: return _line_in(port) == "")
		return [{"text": _say("mark_port"), "mouths": _game._steps._mouths(free), "around": _game._steps._around_port(free), "kind": "port", "targets": free, "free": true}]
	if _in_hand != "":
		return []
	for at: String in [SHED, OFFICE, SAW]:
		for line: String in [TO_OFFICE, TO_SAW]:
			if _ends.has(line) and (_ends[line] as Dictionary).has(at) and str(_ends[line][at]) == "":
				return _tag("mark_plug", _plug_spots["%s/%s" % [line, at]]) if spot == at else _way(at)
	return []


func _tag(words: String, at: Interactable) -> Array[Dictionary]:
	var key: String = words if words.begins_with("mark_") else "mark_" + words
	return [{"text": _say(key), "at": at.global_position + Vector3(0, 0.03 if key == "mark_plug" else 0.10, 0), "kind": at.kind, "targets": [at.target]}]


## The way to another spot: out through the door first, when one is indoors.
func _way(to: String) -> Array[Dictionary]:
	if spot == OFFICE or to == OFFICE:
		var words: String = _say("way_yard" if spot == OFFICE else "way_office")
		if bool(room.call("is_door_open")):
			return [{"text": words, "at": HUT_DOOR + Vector3(0, 0.75, 0)}]
		return [{"text": words, "at": HUT_DOOR + Vector3(0, 0.45, 0), "kind": "door", "targets": ["entrance"]}]
	if spot == SAW:
		return [{"text": _say("way_yard"), "at": SAW_DOOR + Vector3(0, 0.75, 0)}]
	if to == SAW:
		# From the car the red shed hides it, and the tag stands over the shed's roof. It says then that the shed is not the place.
		return [{"text": _say("way_saw"), "at": SAW_DOOR + Vector3(0, 0.75, 0), "far": _say("far_saw")}]
	if to == SHED:
		return [{"text": _say("way_shed"), "at": POST_SHELF + Vector3(0, 0.5, 0)}]
	return []
