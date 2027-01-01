class_name LampPlay
extends GamePart
## The start lamp from Micke's track, in our own office: the note on it, the way from the counter to the two hooks in the window, what its
## four lamps show, and the telephone on the desk beside it. OfficePlay asks here first, as it asks FixPlay.
##
## Before the evening Care.LAMP nothing here is seen. Everything is worked out from the state, so that a game that is loaded looks the same.
## It shows, and sends commands.

const LAMP := "start_lamp"              ## what it is called as a thing, in GuideCareC3 too
const NOTE := "lamp_note"
const PHONE := "phone"
const HOLD := Vector3(0.0, -0.40, -0.62)     ## seen from the eyes: its lower edge
## Micke's note lies on the counter at the left end of the start lamp, clear of it, so that both can be seen and picked up.
const NOTE_ON_COUNTER := Transform3D(Basis(Vector3(0, 1, 0), -PI / 2.0 + 0.14), Vector3(1.72, 0.9425, 0.915))
const TURN_AFTER := 0.9                 ## seconds in the room before the relays are heard
const HEARD_FOR := 1.2                  ## her question hangs in the air before she says the next thing
const PLUG_AFTER := 0.5                 ## from the end of what she says to the plug
const GREEN_AFTER := 1.1                ## and from the plug to the relay here: the router has to start. The player looks at the lamp by then
const RINGS_OFF_AFTER := 1.2            ## from the relay until she has hung up
const CARD_AFTER := 2.8                 ## the lamp is looked at before the evening is summed up
const LAMP_ASIDE := 0.47                ## radians: whoever comes in has the red lamp in view, and the room too
const LAMP_UP := 0.10

var _play: OfficePlay
var _words: Dictionary = {}
var _note: Node3D
var _own_phone: MobileView              ## when nobody else has laid a telephone on the desk
var _is_held: bool = false
var _turn_in: float = -1.0              ## until the relays, or below 0
var _turned_on: int = -1                ## the day they were heard as the player came in
var _wants_light: bool = false
var _calling: bool = false              ## the clinic is being called, and the lamps wait for what is heard there
var _beat: int = 0                      ## how much of what is heard behind her has been played
var _beat_in: float = 0.0
var _silence: float = 0.0               ## how long ago the sentence was written out
var _looks_out: bool = false            ## the player is to be turned to the window, behind the black card
var _went_dark: bool = false            ## their own cable was pulled out on this visit
var _is_back: bool = false              ## and it is in again, which is to be noted


func _init(game: GarageGame, play: OfficePlay) -> void:
	super(game)
	_play = play
	_words = GarageGame._read_data("res://data/place_prompts.json")["lamp"]


func build() -> void:
	_game._places.talks.ended.connect(_on_talk_ended)


func _room() -> OfficeRoom:
	return _play.room as OfficeRoom


func _lamp() -> Dictionary:
	return GuideCareC3.lamp(_state)


func _stage() -> String:
	return str((_firm().get("care", {}) as Dictionary).get("stage", ""))


## The room was made before there was a lamp in it, or the evening has not come.
func _is_there() -> bool:
	return not _lamp().is_empty() and _room() != null and _room().has_node("Firm/StartLamp")


func is_held() -> bool:
	return _is_held


# ---------------------------------------------------------------------------
# Coming and going

func enter() -> void:
	_is_held = false
	_calling = false
	_turn_in = TURN_AFTER if _is_there() and _turned_on != int(_firm()["day"]) else -1.0
	# Jocke was here first, and it is dark outside.
	_went_dark = false
	_is_back = false
	_wants_light = _is_there() and _stage() == Care.WATCHED and GuideCareC3.is_seen(_state) and bool(_lamp().get("rings_out", false))
	_looks_out = _wants_light


func leave() -> void:
	if _is_held:
		_player.carrying = false
	_is_held = false
	_calling = false
	_note = null
	_own_phone = null
	_turn_in = -1.0


func change(before: Dictionary) -> void:
	_show_phone()
	if not _is_there():
		return
	if not _is_held:
		_room().set_start_lamp("" if RaceErrand.is_lamp_out(_state) else "window" if bool(_lamp()["hangs"]) else "counter")
	_all_of_it_answers()
	_show_note()
	_see_a_try(before)
	if _calling:
		return
	if _turn_in > 0.0:
		_room().start_lamp().show_lamps(_lamps(true), true)
	elif _game._day_busy and not before.is_empty():
		_turn_in = TURN_AFTER  # it is black in here. They are heard when it is not
	else:
		_room().start_lamp().show_lamps(_lamps(), before.is_empty())


## The spot in the middle of it is small, so that the note beside it is not in its way. The ends of the plate answer after everything else.
func _all_of_it_answers() -> void:
	var lamp: StartLampView = _room().start_lamp()
	var spot: Interactable = lamp.get_node("LampPickUp") as Interactable
	if spot.rest_box.size == Vector3.ZERO and _room().start_lamp_at == "counter":
		spot.answer_for([lamp.get_node("Model") as Node3D] as Array[Node3D])


## The player pulls out our cable, and puts it back: GuideCareC3 speaks of it as done from then on.
func _see_a_try(before: Dictionary) -> void:
	if _stage() != Care.LAMP or before.is_empty():
		return
	if GuideCareC3.is_trying(_state):
		_went_dark = true
	elif _went_dark and _lamps().any(func(one: Dictionary) -> bool: return str(one["state"]) == Watch.OK):
		_went_dark = false
		_is_back = true


## What each lamp shows, for StartLampView. With `as_before`, what it showed when this day began.
func _lamps(as_before: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = _lamp().get("seen", {}) as Dictionary
	for one: Dictionary in GuideCareC3.watches(_state):
		var state: String = str(one.get("state", Watch.DARK))
		out.append({"id": int(one["id"]), "state": str(seen.get(str(int(one["id"])), state)) if as_before else state, "label": str(one["label"])})
	return out


func _turn_the_lamps() -> void:
	if _is_there():
		_room().start_lamp().show_lamps(_lamps(), false)


func on_process(delta: float) -> void:
	if not _play.is_here():
		return
	if _wants_light:
		_wants_light = false
		var office: Dictionary = _play.office()
		if str(office["desk"]) != "" and not bool(office["desk_lamp"]):
			_host.submit(SetLightCommand.new(true, SetLightCommand.DESK))
	if _looks_out:
		_looks_out = false
		_look_toward_the_window()
	if _is_back:
		_is_back = false
		_host.submit(NoteSeenCommand.new(GuideCareC3.TRIED))
	if _own_phone != null and _zebs_phone() != null:
		_own_phone.queue_free()
		_own_phone = null
	if _is_held:
		var camera: Camera3D = _player.camera()
		var level := Basis(Vector3.UP, camera.global_basis.get_euler().y)
		var lamp: Node3D = _room().start_lamp()
		lamp.global_transform = lamp.global_transform.interpolate_with(Transform3D(level, camera.global_position + level * HOLD), clampf(delta * 14.0, 0.0, 1.0))
	if _turn_in > 0.0 and not _game._day_busy:
		_turn_in -= delta
		if _turn_in <= 0.0:
			_turned_on = int(_firm()["day"])
			_turn_the_lamps()
	if _calling:
		_hear_the_plug(delta)


## Behind the black card, so that the lamp is seen as it turns red.
func _look_toward_the_window() -> void:
	var way: Vector3 = _room().start_lamp().global_position - _player.camera().global_position
	var looks: Vector2 = _player.looks()
	_player.led(_player.global_position, angle_difference(looks.x, atan2(-way.x, -way.z) - LAMP_ASIDE), LAMP_UP - looks.y)


# ---------------------------------------------------------------------------
# From the counter to the window

## Micke's note, for as long as the evening is about the lamp.
func _show_note() -> void:
	var is_out: bool = _stage() == Care.LAMP
	if is_out and _note == null:
		_note = _game._errands._new_paper(NOTE, _play.room)
		var page: Dictionary = CareLines.words()["pages"]["lamp_note"]
		(_note.get_node("Heading") as Label3D).text = ""
		(_note.get_node("Text") as Label3D).text = "\n\n".join(PackedStringArray(page["lines"] as Array))
		(_note.get_node("Text") as Label3D).position.z = -0.090
		var spot: Interactable = _note.get_node("Use") as Interactable
		spot.kind = NOTE
		spot.target = NOTE
	if _note == null:
		return
	_note.visible = is_out
	(_note.get_node("Use") as Interactable).enabled = is_out
	(_note.get_node("Use") as Interactable).radius = 0.085
	_note.transform = NOTE_ON_COUNTER


func _read_note() -> void:
	var page: Dictionary = CareLines.words()["pages"]["lamp_note"]
	_game._paper_sheet.call("show_paper", {"title": page["title"], "kind": "hand", "lines": page["lines"]}, {})
	_game._desk._show_sheet(_game._paper_sheet)


func _pick_up() -> void:
	var lamp: StartLampView = _room().start_lamp()
	_is_held = true
	_room().set_start_lamp_carried(true)
	InArms.take(lamp)
	_player.carrying = true
	_sounds.play_at("cable_take", lamp.global_position, -6.0)
	_show_note()
	_game._steps._refresh_guide()


func _let_go() -> void:
	InArms.let_go(_room().start_lamp())
	_is_held = false
	_player.carrying = false


## Back on the counter. True when it was in the arms.
func put_back() -> bool:
	if not _is_held:
		return false
	_let_go()
	_room().set_start_lamp("counter")
	_show_note()
	_sounds.play_at("cable_drop", _room().start_lamp().global_position, -6.0)
	_game._steps._refresh_guide()
	return true


func _hang() -> void:
	var reply: Dictionary = _host.submit(HangLampCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_let_go()
	_room().set_start_lamp("window")
	_room().start_lamp().set_hanging(true, false)
	_show_note()
	_turn_the_lamps()
	_game._save()
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# The telephone on the desk

func _spot() -> Interactable:
	return _room().get_node_or_null("Desk/DeskPhone") as Interactable if _room() != null else null


## The one that Zeb calls on, when he works here.
func _zebs_phone() -> Node3D:
	return _game._zeb._office_phone if is_instance_valid(_game._zeb._office_phone) else null


## The telephone that lies on the desk, or null. Outing lets it ring.
func phone() -> Node3D:
	return _zebs_phone() if _zebs_phone() != null else _own_phone


func _can_call() -> bool:
	return CareLines.can_call_clinic(_state) and not _calling


## Somebody calls here in the morning, or somebody is to be called from here.
func _show_phone() -> void:
	var spot: Interactable = _spot()
	if spot == null:
		return
	var wanted: bool = str(_play.office()["desk"]) != "" and (_can_call() or CareLines.is_morning_call(_state) or _game._places.spring.is_wanted())
	spot.enabled = wanted
	if wanted and phone() == null:
		_own_phone = MobileView.new()
		_own_phone.name = "DeskMobile"
		_own_phone.add_child((load("res://assets/models/mobile.glb") as PackedScene).instantiate())
		_play.room.get_node("Desk").add_child(_own_phone)
		_own_phone.transform = _game._zeb.DESK_PHONE


## It takes a while before she hears it over the vacuum cleaner.
func _call_clinic() -> void:
	var call: Dictionary = CareLines.clinic_call()
	var reply: Dictionary = _host.submit(CallClinicCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_calling = true
	_beat = 0
	_beat_in = 0.0
	_silence = 0.0
	_game._on_phone = true
	_sounds.play("phone_pick_up", -4.0)
	await _game._evenings._behind_a_card(str(call["calling"]), DayCard.reading_time([call["calling"]]), [], func() -> void: return)
	if not _play.is_here():
		_calling = false
		_game._on_phone = false
		return
	_play.mix.start_vacuum()
	_game._places.talks.answer = {}
	_game._places.talks.begin_lines(str(call["id"]), null, str(call["who"]), LampsPlay.MARJA, call["opening"] as Array,
			func() -> Array[Dictionary]: return CareLines.clinic_choices(_state))


## The vacuum cleaner stops when she is asked about the plug. The plug goes back when she has said what she says. The player looks at the lamp
## here before it turns, and then she hangs up.
func _hear_the_plug(delta: float) -> void:
	var talks: Conversation = _game._places.talks
	if talks.who != CareTalk.ON_CLINIC_PHONE:
		return
	_silence = 0.0 if talks.sheet.is_writing() else _silence + delta
	match _beat:
		0:
			if talks.answer.has("before"):
				_beat_in = _play.mix.stop_vacuum()
				_beat = 1
		1:
			_beat_in -= delta
			if talks.sheet.has_more():
				if _beat_in <= 0.0 and _silence >= HEARD_FOR:
					talks.sheet._on_go_on()
					_silence = 0.0
			elif _beat_in <= -PLUG_AFTER and _silence >= PLUG_AFTER:
				_play.mix.plug_back()
				_look_at_the_lamp()
				_beat_in = GREEN_AFTER
				_beat = 2
		2:
			_beat_in -= delta
			if _beat_in <= 0.0:
				_beat = 3
				_beat_in = RINGS_OFF_AFTER
				_turn_the_lamps()
		3:
			_beat_in -= delta
			if _beat_in <= 0.0:
				_beat = 4
				talks.sheet.close_sheet()


func _look_at_the_lamp() -> void:
	_game._places.talks._turn_to(_room().start_lamp().global_position)


func _on_talk_ended(who: String) -> void:
	if who == PlaceTalk.PHONE and _play.is_here():
		_show_phone()
		return
	if who != CareTalk.ON_CLINIC_PHONE:
		return
	_sounds.play("phone_hang_up", -4.0)
	_game._on_phone = false
	_game._line_ready_at = maxf(_game._line_ready_at, _now() + GREEN_AFTER + CARD_AFTER + 0.5)
	if not _play.is_here():
		_calling = false
		return
	_play.mix.end_vacuum()
	# What Jocke says about it comes after the card, and before whatever is next. It is noted now, so that he does not say it by himself meanwhile.
	var id: String = CareLines._lamp_remark(_state) if bool(_lamp().get("called", false)) else ""
	var remark: String = CareLines.remark(_state, id) if id != "" else ""
	if id != "":
		_host.submit(NoteSeenCommand.new("remark_" + id))
	if bool(_lamp().get("called", false)) and _beat < 3:
		# The player hung up before she had put it back. The lamp is looked at all the same.
		if _beat < 2:
			_look_at_the_lamp()
		await _game.get_tree().create_timer(GREEN_AFTER).timeout
		if not _play.is_here():
			_calling = false
			return
	_calling = false
	_turn_the_lamps()
	_show_phone()
	_game._steps._refresh_guide()
	if not bool(_lamp().get("called", false)):
		return
	_game._save()
	await _game.get_tree().create_timer(CARD_AFTER).timeout
	if not _play.is_here():
		return
	if not _game._day_busy and _game._open_sheet == null:
		var card: String = CareLines.clinic_card(_state)
		await _game._evenings._behind_a_card(card, DayCard.reading_time([card]), [], func() -> void: return)
	if _play.is_here():
		_game._talk._say_first(remark)


# ---------------------------------------------------------------------------
# What can be clicked

## As in PlacePlay._prompt(): [] for what is not about this.
func prompt(target: Interactable, free_hands: String) -> Array:
	if _is_held:
		return [str(_words["hang"]), true, ""] if target.kind == "put" and target.target == LAMP else [str(_words["hands"]), false, ""]
	match target.kind:
		"lamp":
			return [str(_words["pick_up"]), free_hands == "", free_hands]
		NOTE:
			return [str(_words["note"]), free_hands == "", free_hands]
		PHONE:
			if CareLines.is_morning_call(_state):
				return [_game._places.outing.prompt("phone_back" if _game._places.outing.has_rung_off() else "phone"), free_hands == "", free_hands]
			return [str(_words["call_clinic"]), free_hands == "", free_hands] if _can_call() else []
	return []


func use(target: Interactable) -> bool:
	if _is_held:
		if target.kind == "put" and target.target == LAMP:
			_hang()
		else:
			_hud.nudge_prompt()
		return true
	match target.kind:
		"lamp":
			_pick_up()
		NOTE:
			_read_note()
		PHONE when CareLines.is_morning_call(_state):
			_game._places.outing._pick_up()
		PHONE when _can_call():
			_call_clinic()
		_:
			return false
	return true


func card_line() -> String:
	return str(_words["carried"]) if _is_held else ""


## Whoever called in the morning has hung up. The card says how to get them back.
func quiet_card() -> Dictionary:
	if not (CareLines.is_morning_call(_state) or _game._places.spring.rings()) or not _game._places.outing.has_rung_off():
		return {}
	return {"task": str(_words["quiet_task"]), "where": str(_words["quiet_where"])}


# ---------------------------------------------------------------------------
# The yellow tags

func hook_mark() -> Dictionary:
	return {"text": str(_words["mark_hang"]), "at": (_room().get_node("Firm/LampHooks") as Node3D).global_position + Vector3(0, 0.16, 0), "kind": "put", "targets": [LAMP]}


## As in PlacePlay._mark(): {} when it is not about this.
func mark(target: Dictionary) -> Dictionary:
	if str(target["kind"]) != "thing" or not _is_there():
		return {}
	match str(target.get("thing", "")):
		LAMP when not bool(_lamp()["hangs"]):
			var lamp: Node3D = _room().start_lamp()
			return {"text": str(_words["mark_pick_up"]), "at": (lamp.get_node("LampPickUp") as Node3D).global_position + Vector3(0, 0.10, 0), "around": _game._steps._around(lamp),
					"kind": "lamp", "targets": [LAMP]}
		PHONE when _spot() != null and _spot().enabled and phone() != null:
			var is_ours: bool = not CareLines.is_morning_call(_state)
			return {"text": str(_words["mark_call"]) if is_ours else _game._places.outing.mark("phone_back" if _game._places.outing.has_rung_off() else "phone"),
					"at": phone().global_position + Vector3(0, 0.06, 0), "around": _game._steps._around(phone()), "kind": PHONE, "targets": [""]}
	return {}
