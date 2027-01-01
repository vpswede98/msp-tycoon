class_name PhoneNightPlay
extends GamePart
## The night to 21 March between two evenings: a word on the black card about who has the phone, the night itself (PhoneNightRoom), and the way on to the Monday after
## it. A game that was saved in the middle of the night goes on in the middle of it.

const UNDER := Vector3(0, -60, 0)

var room: PhoneNightRoom            ## only while the night goes on


func is_on() -> bool:
	return room != null


## A saved game from that night. It goes on there, in the dark.
func on_state() -> void:
	if GuidePhone.is_night(_state) and not is_on() and not _game._day_busy and not _game._intro_up:
		_go_on.call_deferred()


func _go_on() -> void:
	if not GuidePhone.is_night(_state) or is_on() or _game._day_busy:
		return
	_game._day_card.modulate.a = 1.0
	await _game._evenings._behind_a_card("", 0.0, [], func() -> void:
		var reply: Dictionary = await play({})
		var lines := PackedStringArray(DayCard.lines(_state, reply, _game._day_words, _letters))
		_game._evenings._write_card("\n".join(lines))
		var place: String = str(_state["place"]["at"])
		if place != _game._places.at:
			await _game._places.show_place(place)
		if _game._places.is_garage():
			_player.place_at(_game._start_place)
		else:
			_game._places.play().next_evening()
		_game._season.call("set_day", int(_firm()["day"]))
		_game._ambience.set_day(int(_firm()["day"]))
		await _game._evenings._read_card(DayCard.reading_time(lines)))
	Pointer.hold()
	_game._evening_shape = _game._talk._bench_shape()
	_game._book_lines = (_firm()["book"] as Array).size()   # the card has said what was paid
	_game._save()


## Behind the black card. `before` is the reply that led here, or {} for a saved game. Comes back with the reply that leads to the Monday, or with one that says nothing
## when the player began another game in the meantime.
func play(before: Dictionary) -> Dictionary:
	if not before.is_empty():
		var lines := PackedStringArray()
		if int(before.get("days", 0)) > 0:
			lines.append_array(DayCard.lines(_state, before, _game._day_words, _letters))
		lines.append(str(GuidePhone.of(_state)["night"]["intro"]))
		_game._evenings._write_card("\n".join(lines))
		await _game._evenings._read_card(DayCard.reading_time(lines))
	if not await _through_the_night():
		return {"ok": true}
	return _host.submit(EndDayCommand.new())


func _through_the_night() -> bool:
	var outside: Node3D = _game.get_node_or_null("Outside") as Node3D
	var was_seen: bool = outside != null and outside.visible
	_game._season.call("set_night", true)  # no sun, wherever it is
	if outside != null:
		outside.visible = false            # whoever looks up from the street under it sees only the sky
	room = PhoneNightRoom.new()
	room.position = UNDER
	room.season = _game._season.call("outside_materials") as Array
	room.sensitivity = GameSettings.mouse_sensitivity
	room.ask = func(command: NetCommand) -> Dictionary: return _host.submit(command)
	room.read = func() -> Dictionary: return GuidePhone.of(_state)
	_game.add_child(room)
	room.changed.connect(func() -> void: _game._save())
	room.pause_wanted.connect(func() -> void:
		room.hold(true)
		_game._desk._show_sheet(_game._pause))
	var back: Callable = func() -> void:
		_hud.visible = false
		room.sensitivity = GameSettings.mouse_sensitivity
		room.hold(false)
		if not GuidePhone.is_night(_state):
			room.stop()
	_game._pause.closed.connect(back)
	_hud.visible = false
	_game._day_card.visible = false
	var is_morning: bool = await room.play()
	_game._day_card.visible = true
	_hud.visible = true
	_game._pause.closed.disconnect(back)
	_player.camera().make_current()
	room.queue_free()
	room = null
	if outside != null:
		outside.visible = was_seen
	_game._season.call("set_night", false)
	return is_morning
