class_name Evenings
extends GamePart
## Going home and coming back: the black card between two evenings, the first one of a new game,
## and the late hour when the player stays.


const DARK := Color("0b0d10")
const FADE_SECONDS := 0.5   ## until the black card is black
const NIGHT_SECONDS := 1.4  ## of black without a word, before the phone from the clinic
const CARD_LETTERS := 44
const CARD_LEAST := 24
const CARD_SPACING := 14

var _card_put_away: bool = false
var _is_dark: bool = false  ## the lamp in the garage is out, and somebody calls from the clinic: see NightGuest


## The black card between two evenings, and what is written on it.
func _build_card() -> void:
	_game._day_card = ColorRect.new()
	_game._day_card.color = DARK
	_game._day_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game._day_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game._day_card.modulate.a = 0.0
	_game._day_card.visible = false
	_game._ui.add_child(_game._day_card)
	_game._day_label = Label.new()
	_game._day_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	# A line that runs from edge to edge is hard to read, most of all on a wide screen.
	_game._day_label.anchor_left = 0.2
	_game._day_label.anchor_right = 0.8
	_game._day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game._day_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_game._day_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_game._day_label.add_theme_font_override("font", _game._hand_font)
	_game._day_label.add_theme_font_size_override("font_size", CARD_LETTERS)
	_game._day_label.add_theme_color_override("font_color", Color("efe8d6"))
	_game._day_label.add_theme_constant_override("line_spacing", CARD_SPACING)
	_game._day_card.add_child(_game._day_label)


## The words on the card, as large as they may be and still have air above and below.
func _write_card(words: String) -> void:
	var label: Label = _game._day_label
	words = DayCard.kept_together(words)
	label.text = words
	var room: Vector2 = _game._day_card.size * Vector2(0.6, 0.84)
	for size: int in range(CARD_LETTERS, CARD_LEAST - 1, -2):
		label.add_theme_font_size_override("font_size", size)
		if _game._hand_font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, room.x, size).y \
				+ CARD_SPACING * label.get_line_count() <= room.y:
			return


## The card stays long enough to be read. A click or a key after the first second takes it away.
func _read_card(seconds: float) -> void:
	_card_put_away = false
	var left: float = seconds
	while left > 0.0 and not (_card_put_away and seconds - left > 1.0):
		await _game.get_tree().process_frame
		if not _game.get_tree().paused:
			left -= _game.get_process_delta_time()
	_card_put_away = false


func put_card_away() -> void:
	_card_put_away = true


## The first thing in a new game: the owner's own note, in the dark, before the light in
## the garage goes on. Closing it is what turns the light on.
func _show_intro() -> void:
	_game._intro_up = true
	_game._day_label.text = ""
	_game._day_card.modulate.a = 1.0
	_game._day_card.visible = true
	_game._ui.move_child(_game._paper_sheet, -1)
	_game._paper_sheet.call("show_paper", _game._papers.get("intro", {}), {})
	_game._desk._show_sheet(_game._paper_sheet)


func _end_intro() -> void:
	_game._intro_up = false
	_game._line_ready_at = _now() + 3.0
	_sounds.play("mouse_click", -4.0)
	var light: Tween = _game.create_tween()
	light.tween_property(_game._day_card, "modulate:a", 0.0, 1.4).set_trans(Tween.TRANS_SINE)
	light.tween_callback(_game._day_card.hide)


## A game that was saved while somebody rang from the school. It goes on there, in the dark.
func go_on_at_work() -> void:
	if _game._day_busy or not _game._errands.rings():
		return
	_game._day_card.modulate.a = 1.0
	await _behind_a_card("", 0.0, [], func() -> void:
		var said: PackedStringArray = await _game._errands.take_calls()
		_write_card("\n".join(PackedStringArray([str(_firm()["date"]["text"])]) + said))
		await _read_card(DayCard.reading_time(said)))
	_game._save()


## Dark for a moment, with a few words on it, while something takes its time. What is done in the
## dark may take its own time too.
func _behind_a_card(words: String, seconds: float, sounds: Array, in_the_dark: Callable, fade_seconds: float = FADE_SECONDS) -> void:
	_game._day_busy = true
	_player.can_walk = false
	_player.can_look = false
	_game._day_label.text = ""
	_game._day_card.visible = true
	_game._steps._refresh_guide()
	var out: Tween = _game.create_tween()
	out.tween_property(_game._day_card, "modulate:a", 1.0, fade_seconds).set_trans(Tween.TRANS_SINE)
	await out.finished
	_write_card(words)
	await in_the_dark.call()
	for sound: String in sounds:
		_sounds.play(sound, -6.0)
		await _game.get_tree().create_timer(0.7).timeout
	await _game.get_tree().create_timer(seconds).timeout
	var back: Tween = _game.create_tween()
	back.tween_property(_game._day_card, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	await back.finished
	_game._day_card.visible = false
	_player.can_walk = true
	_player.can_look = true
	_game._day_busy = false
	_game._line_ready_at = maxf(_game._line_ready_at, _now() + 0.4)
	_game._steps._refresh_guide()


## Dark outside from 23:00, when the player has stayed for the work on the server.
func _show_late_hour() -> void:
	if _night.is_on():
		return
	var stop: Dictionary = _firm()["stop"]
	_game._season.call("set_late", str(stop.get("hands", "")) != "" and str(stop["when"]) == "tonight")
	var is_dark: bool = _game._places.outing.night_state() == NightGuest.RANG
	if is_dark != _is_dark:
		_is_dark = is_dark
		_game._season.call("set_night", is_dark)


## Go home. `to_day` is -1 for tomorrow, or the day the next waiting thing happens.
func _end_day(to_day: int) -> void:
	if _game._day_busy or _game._on_phone or _night.is_starting():
		return
	var reply: Dictionary = {}
	if str(_firm()["stop"].get("hands", "")) in [Upkeep.OPEN, Upkeep.IN]:
		# Nobody goes home from a server that lies open.
		var stays: Dictionary = _host.submit(EndDayCommand.new(to_day))
		_game._desk._close_sheet()
		_hud.say(str(stays["text"]), 6.0)
		return
	var home: Dictionary = CareLines.care_night(_state).get("home", {}) if CareLines.is_on(_state) else {}
	if not bool(home.get("ok", true)):
		# At the clinic something still gets from one computer to the next, or somebody waits there.
		_game._desk._close_sheet()
		_hud.say(str(home["text"]), 6.0)
		return
	if _night.is_on():
		# The night is only over when the customers get in and Micke knows it.
		reply = _host.submit(EndDayCommand.new(to_day))
		if not bool(reply["ok"]):
			_game._desk._close_sheet()
			_hud.say(str(reply["text"]), 6.0)
			return
	_game._day_busy = true
	var day_before: int = int(_firm()["day"])
	var zeb_owes: bool = str(_firm()["customers"]["zeb"]["state"]) == "invoiced"
	# Only before anything has been ordered: after that there are evenings with nothing to do.
	var idle: bool = _game._evening_shape == _game._talk._bench_shape() and str(_firm()["fibre"]["state"]) == "none"
	_game._desk._close_sheet()
	if _game._held != null:
		_game._hands._put_cable_away()
	_game._hands._put_box_back(false)
	if _game._puck_held:
		_game._hands._put_puck_back(false)
	_player.can_walk = false
	_player.can_look = false
	_game._day_label.text = ""
	_game._day_card.visible = true
	var out: Tween = _game.create_tween()
	out.tween_property(_game._day_card, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	_sounds.play("step", -6.0)
	await out.finished
	# Whatever was being said yesterday is not still hanging in the air today.
	_hud.clear_speech()
	_game._pending_line = ""
	_game._next_line = ""
	_game._micke_at = 0
	_game._last_try = {}
	if _night.is_on():
		_night.leave()
		_game._talk._friend_say(_game._talk._step_line("say"), 0.5)
	else:
		reply = _host.submit(EndDayCommand.new(to_day))
	var called := PackedStringArray()
	if _game._errands.rings():
		called = await _game._errands.take_calls()
	_show_late_hour()
	var is_call: bool = Guide.is_night(_state)
	var is_from_clinic: bool = (reply.get("events", []) as Array).any(func(event: Dictionary) -> bool: return str(event["type"]) == "night_phone")
	var lines := PackedStringArray(DayCard.lines(_state, reply, _game._day_words, _letters))
	lines.append_array(called)
	var lent: int = DayCard.lent(reply)
	# What went wrong last night he says himself. Older than that, the card has said it.
	var late: bool = (reply.get("events", []) as Array).any(func(event: Dictionary) -> bool:
		return DayCard.is_late(event) and int(_firm()["day"]) - int(event["day"]) <= 1)
	if is_call:
		# No day has passed. The phone rings that same night.
		is_call = await _wake_in_bed()
		if not is_call:
			reply = {"ok": true}
			lines.clear()
	var is_same_night: bool = is_from_clinic and int(reply.get("days", 0)) == 0
	if is_same_night:
		# No day has passed here either. The lamp is out, and the phone on the bench is about to ring.
		lines.clear()
	if is_call:
		_game._in_the_night.enter()
	else:
		_write_card("\n".join(lines))
	# The evening begins where the state says that the player is.
	var place: String = str(_state["place"]["at"])
	if place != _game._places.at:
		await _game._places.show_place(place)
	if not _game._places.is_garage():
		_game._places.play().next_evening()
	else:
		_player.place_at(_game._in_the_night._night_place() if is_call else _game._start_place)
	if int(_firm()["day"]) != day_before:
		_clear_trace()
	_game._season.call("set_day", int(_firm()["day"]))
	_game._ambience.set_day(int(_firm()["day"]))
	if is_from_clinic:
		if not is_same_night:
			await _read_card(DayCard.reading_time(lines))
		await _game.get_tree().create_timer(NIGHT_SECONDS).timeout
	elif not is_call:
		_sounds.play("chair_stand", -10.0)
		await _read_card(DayCard.reading_time(lines))
	var back: Tween = _game.create_tween()
	back.tween_property(_game._day_card, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	await back.finished
	_game._day_card.visible = false
	_player.can_walk = true
	_player.can_look = true
	Pointer.hold()
	_game._day_busy = false
	_hud.set_dot(_game._mode == GarageGame.Mode.WALK)
	_game._line_ready_at = maxf(_game._line_ready_at, _now() + 0.7)
	_game._evening_shape = _game._talk._bench_shape()
	_game._book_lines = (_firm()["book"] as Array).size()
	if not _game._after_day.is_empty():
		_hud.say(". ".join(_game._after_day) + ".", 5.0)
		_sounds.play("paper", -8.0)
		_game._after_day.clear()
	_game._talk._say_lent(lent)
	if idle and not is_call and not is_from_clinic:
		_game._talk._say_first(str(_friend_data["remarks"]["skipped"]))
	if not is_from_clinic:
		_game._talk._say_first(_game._talk._lines().after_days(reply, zeb_owes))
	_game._errands.after_day(reply)
	# When everybody was told, his line for the step says it. Otherwise he owns up first.
	if late and Guide.step(_state) != "late_read":
		_game._talk._say_late(reply["events"] as Array)
	for event: Dictionary in reply.get("events", []):
		if str(event["type"]) == "stop_done" and not DayCard.is_late(event) and int(_firm()["day"]) - int(event["day"]) <= 1:
			_game._talk._say_first(_game._talk._how_it_went(event["what"], "tonight", int(event["back_at"])))
	_game._steps._refresh_guide()
	_game._save()


## Micke rings, and the owner is asleep. Everything that is seen of it is in BedroomRoom, far below
## the garage. Behind the black card. False when the player began a new game in the meantime.
func _wake_in_bed() -> bool:
	_game._season.call("set_night", true)  # no sun, wherever it is
	var bed: BedroomRoom = (load("res://game/places/bedroom.tscn") as PackedScene).instantiate() as BedroomRoom
	_game._bed = bed
	bed.position = Vector3(0, -60, 0)
	_game.add_child(bed)
	bed.pause_wanted.connect(func() -> void:
		bed.hold(true)
		_game._desk._show_sheet(_game._pause))
	var back_to_bed: Callable = func() -> void:
		_hud.visible = false
		bed.sensitivity = GameSettings.mouse_sensitivity
		bed.hold(false)
		if not Guide.is_night(_state):
			bed.stop()
	_game._pause.closed.connect(back_to_bed)
	_hud.visible = false
	_game._day_card.visible = false
	var heard: bool = await bed.play(_night.words["call"] as Array, str(_game._micke_words["called"]), str(_night.words["time"]), GameSettings.mouse_sensitivity)
	_game._day_card.visible = true
	_hud.visible = true
	_game._pause.closed.disconnect(back_to_bed)
	_player.camera().make_current()
	bed.queue_free()
	_game._bed = null
	if not heard:
		_game._season.call("set_night", false)
	return heard


## The last trace is about how it was then. It does not lie on the bench on another day.
func _clear_trace() -> void:
	_game._last_ping = {}
	_game._trace_paper.visible = false


func _start_over() -> void:
	if _game._held != null:
		_game._held.queue_free()
		_game._held = null
		_game._held_fixed_port = ""
	_game._hands._put_box_back(false)
	if _game._puck_held:
		_game._hands._put_puck_back(false)
	if not _game._places.is_garage():
		_game._pc._stand_up()
		await _game._places.show_place(Places.GARAGE)
	for flag: Node3D in _game._flags:
		if is_instance_valid(flag):
			flag.queue_free()
	_game._flags.clear()
	_clear_trace()
	_game._jobs_done = [false, false, false]
	_game._online_done = [false, false, false, false]
	_game._first_done = [false, false, false, false]
	_game._micke_at = 0
	_game._last_try = {}
	_game._tries = {}
	_game._tried = {}
	_game._fails = {}
	_game._try_traces = {}
	_game._guide_step = "cable_pc1"
	_game._told.clear()
	_game._remark = ""
	_game._next_line = ""
	_game._reached = 0
	_game._book_lines = -1
	_night.leave()
	_hud.set_note(GarageGame.KEYS_NOTE)
	GarageGame.SaveFileScript.erase(GarageGame.save_path)
	_host.submit(ResetCommand.new())
	_game._room._show_what_is_there(true)
	_game._season.call("set_day", 0, 1.5)
	_show_late_hour()
	_game._ambience.set_day(0)
	_game._talk._friend_say(str(_friend_data["start_over"]), 0.6, true)
	_game._desk._close_sheet()
	_hud.say("Everything is unplugged, every address is cleared, and it is the first evening again.", 5.0)
	# The new game takes the old one's place at once. When it cannot, that is what the player has to know.
	_game._save()
