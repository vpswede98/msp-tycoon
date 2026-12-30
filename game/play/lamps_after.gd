class_name LampsAfter
extends GamePart
## What is done about it that night: a computer is installed again, the coffee meanwhile, the light put out, and the way home
## in the morning. LampsPlay has the room. The update, the firewall and the copies are on the screens themselves: see FixPlay and CareWindow.

const REC := "k_rec"
const COFFEE := "night_coffee"
const LOOKED := "guest_look"
## Where the player stands with a cup in the hand, in front of her chair.
const BY_HER := Vector3(0.70, 0, 2.25)
const CARD_SECONDS := 1.6
## The first snow of the year lies on the road, whatever the calendar says of other years. A day in January has it.
const SNOW_DAY := 0

var _clinic: PlacePlay
var _lamps: LampsPlay
var _by_screen: Node3D           ## where the eyes go while a computer is chosen for
var _told_coffee: bool = false
var _told_still: bool = false


func _init(game: GarageGame, clinic: PlacePlay, lamps: LampsPlay) -> void:
	super(game)
	_clinic = clinic
	_lamps = lamps


func enter() -> void:
	_told_coffee = false
	_told_still = _lamps.has_seen(LOOKED)
	_by_screen = Node3D.new()
	_by_screen.name = "ByTheScreen"
	_clinic.room.add_child(_by_screen)
	if has_coffee():
		_lamps.dark().set_candle(true)


## The wall is looked at once more when all of it works, so the door stands as it did.
func change(before: Dictionary) -> void:
	if before.is_empty() or str(_lamps.now_state()["state"]) != NightGuest.OVER or str(before["firm"]["care"]["night"].get("state", "")) == NightGuest.OVER:
		return
	_clinic.room.call("set_door", "cupboard", false)
	_clinic.room.call("ajar", "cupboard", LampsPlay.AJAR)


func on_process() -> void:
	if _told_still or str(_lamps.now_state()["state"]) != NightGuest.OVER or _lamps.is_dawn:
		return
	if not _lamps.dark().has_room_lights() and _lamps.has_looked():
		_told_still = true
		_lamps.note(LOOKED)
		_lamps.tell("still")


## She has made coffee in Birgitta's machine, and sits.
func has_coffee() -> bool:
	return _lamps.has_seen(COFFEE)


# ---------------------------------------------------------------------------
# The computers

## What the dot says over a computer, or "" when it is only sat down at.
func prompt_pc(id: String) -> String:
	var outing: Outing = _game._places.outing
	if _lamps.is_off(id):
		return outing.prompt("power_on", {"device": _lamps.in_text(id)})
	if _lamps.sleeps(id):
		return outing.prompt("night_wake")
	return outing.prompt("night_pc", {"device": _lamps.in_text(id)}) if _lamps.has_it(id) else ""


func use_pc(id: String) -> bool:
	if _lamps.is_off(id):
		_lamps.set_power(id, true)
		return true
	if _lamps.sleeps(id):
		_sounds.play("mouse_click", -6.0)
		_lamps.wake()
		_game._pc._sit_down(id)
		return true
	if not _lamps.has_it(id):
		return false
	_choose(id)
	return true


## The choices lie on the same strip as a talk, and nobody speaks.
func _ask(id: String, lines: Array, choices: Callable) -> void:
	# The strip looks a little over a metre above what it is given.
	_by_screen.global_position = _game._monitors[id].centre() - Vector3(0, 1.2, 0)
	_game._places.talks.begin_lines("computer_" + id, _by_screen, str(_state["devices"][id]["name"]), "", lines, choices)


func _line(id: String, text: String, what: Callable) -> Dictionary:
	return {"id": id, "text": text, "then": func() -> void: _lamps.soon(what)}


func _choose(id: String) -> void:
	_ask(id, [_lamps.word("is_ill")], func() -> Array[Dictionary]:
		return [_line("wipe", _lamps.word("do_wipe"), _ask_before_wipe.bind(id)), _line("sit", _lamps.word("do_sit"), func() -> void: _game._pc._sit_down(id))] as Array[Dictionary])


## It takes most of an hour, and everything on it goes. That is said before, and so is where the hour is spent.
func _ask_before_wipe(id: String) -> void:
	if id == XrayAlone.machine():
		_refused(id, _host.submit(WipePcCommand.new(id)))
		return
	_ask(id, [_lamps.word("before_wipe")], func() -> Array[Dictionary]:
		return [_line("with_her", _lamps.word("wipe_with_her"), _wipe.bind(id, true)), _line("by_it", _lamps.word("wipe_by_it"), _wipe.bind(id, false))] as Array[Dictionary])


func _wipe(id: String, with_her: bool) -> void:
	var is_first: bool = not has_coffee()
	var reply: Dictionary = await _behind_a_card(WipePcCommand.new(id), "card_wipe", func() -> void:
		# What is not there any more can't be read later.
		for key: String in [COFFEE] + (["night_screen"] if id == REC else []):
			if not _lamps.has_seen(key):
				_host.submit(NoteSeenCommand.new(key))
		_lamps.dark().set_candle(true)
		_lamps.dark().set_bag(true)
		_lamps.move_marja()
		if with_her:
			_player.place_at(Transform3D(Basis.looking_at(_lamps.marja().global_position - BY_HER), BY_HER)))
	if not bool(reply["ok"]):
		_refused(id, reply)
		return
	if is_first:
		_clinic.mix.play("candle_counter")
		_clinic.mix.play("candle_light")
	if with_her:
		_lamps.soon(talk)


## The host is asked in the dark, and the card says what the clock is afterwards. `meanwhile` is what has changed when the light comes back.
func _behind_a_card(command: NetCommand, card: String, meanwhile: Callable = Callable()) -> Dictionary:
	var reply: Array[Dictionary] = [{"ok": false, "text": ""}]
	await _game._evenings._behind_a_card(_lamps.word(card), CARD_SECONDS, [], func() -> void:
		reply[0] = _host.submit(command)
		if not bool(reply[0]["ok"]):
			return
		_game._evenings._write_card("%s\n%s" % [_lamps.word(card), GameDate.time_text(int(_firm()["clock"]))])
		if meanwhile.is_valid():
			meanwhile.call())
	if bool(reply[0]["ok"]):
		_game._save()
	return reply[0]


func _refused(id: String, reply: Dictionary) -> void:
	_ask(id, [str(reply.get("text", ""))], func() -> Array[Dictionary]: return [] as Array[Dictionary])


# ---------------------------------------------------------------------------
# Marja-Leena

func talk() -> void:
	if _lamps.marja() == null:
		return
	if _lamps.is_dawn:
		_dawn_talk()
		return
	var state: String = str(_lamps.now_state()["state"])
	var lines: Array = []
	if state == NightGuest.THERE:
		lines = CareLines.marja(_state, "there_seen" if _lamps.is_wall_done() else "there")
	elif state == NightGuest.OVER and _told_still:
		lines = CareLines.marja(_state, "still")
	elif not has_coffee():
		lines = CareLines.marja(_state, "candles")
	elif _told_coffee:
		lines = CareLines.marja(_state, "candle_lit")
	else:
		_told_coffee = true
		lines = CareLines.marja(_state, "coffee") + CareLines.marja(_state, "candles")
	_begin(lines, func() -> Array[Dictionary]: return CareLines.choices(_state, LampsPlay.MARJA))


func _begin(lines: Array, choices: Callable) -> void:
	_game._places.talks.begin_lines(LampsPlay.MARJA, _lamps.marja(), _lamps.marja_name(), LampsPlay.MARJA, lines, choices)


# ---------------------------------------------------------------------------
# The way out

func leave_clinic() -> void:
	var now: Dictionary = _lamps.now_state()
	if _lamps.is_dawn:
		_dawn_talk()
	elif str(now["state"]) == NightGuest.OVER:
		_dawn()
	elif not bool(now["home"]["ok"]):
		_hud.say(str(now["home"]["text"]), 6.0)
	else:
		_begin_leave()


## Nothing gets any further, but there is work left. A click on the door by mistake does not end the evening.
func _begin_leave() -> void:
	_by_screen.global_position = _player.camera().global_position - _player.camera().global_basis.z - Vector3(0, 1.1, 0)
	_game._places.talks.begin_lines("the_door", _by_screen, _lamps.word("door"), "", [_lamps.word("before_home")], func() -> Array[Dictionary]:
		return [_line("home", _lamps.word("do_home"), _go_home)] as Array[Dictionary])


func _dawn() -> void:
	await _game._evenings._behind_a_card(_lamps.word("card_dawn"), CARD_SECONDS, [], func() -> void:
		_lamps.is_dawn = true
		_lamps.dark().set_room_lights(false)
		_lamps.dark().set_candle(false)
		_lamps.dark().set_night(true, 1.0)
		_lamps.show_hour()
		_clinic.mix.set_snow(true)
		_lamps.move_marja())
	_lamps.soon(_dawn_talk)


func _dawn_talk() -> void:
	_begin(CareLines.marja(_state, "dawn"), func() -> Array[Dictionary]:
		return [_line("drive", _lamps.word("do_drive"), _drive_her), _line("alone", _lamps.word("do_alone"), _say_goodbye)] as Array[Dictionary])


func _say_goodbye() -> void:
	_begin(CareLines.marja(_state, "goodbye_alone"), func() -> Array[Dictionary]: return [] as Array[Dictionary])
	_lamps.soon(_go_home)


func _go_home() -> void:
	_game._evenings._end_day(-1)


## The churchyard is a room and no place on the map, so the host is only told that they drive.
func _drive_her() -> void:
	if not _game._places.can_go(ChurchyardPlay.PLACE):
		return
	var reply: Array[Dictionary] = [{"ok": false, "text": ""}]
	var trip: CarTrip = CarTrip.begin(_sounds, OutWork.CLINIC, ChurchyardPlay.PLACE, SNOW_DAY)
	await _game._places.go(ChurchyardPlay.PLACE, _lamps.word("card_churchyard"), func() -> bool:
		reply[0] = _host.submit(NightDriveCommand.new(ChurchyardPlay.PLACE))
		return bool(reply[0]["ok"]), trip.arrive)
	if not bool(reply[0]["ok"]):
		trip.break_off()
		_hud.say(str(reply[0]["text"]), 6.0)
		return
	_game._save()
