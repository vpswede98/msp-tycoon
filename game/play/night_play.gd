class_name NightPlay
extends GamePart
## What the player does in the night the power is out. How it looks and sounds is in NightScene.

var _said_let_it_hang: bool = false


## The night begins, or a saved one goes on. What he said in another game does not count.
func enter() -> void:
	_said_let_it_hang = false
	_game._seen_light = false
	_game._said_stopped = false
	_night.enter(_firm()["night"])


## Whoever walks into something that cannot be seen is told why it goes no further.
func _tell_what_stops() -> void:
	if not _night.is_on() or _now() < _game._stop_told_at + 7.0 or not Input.is_physical_key_pressed(KEY_W) or _player.velocity.length() > 0.5:
		return
	var why: String = _night.what_stops(_player.global_position, -_player.global_basis.z)
	if why != "":
		_game._stop_told_at = _now()
		_hud.say(why, 4.5)


## Just inside the garage door, the bench ahead.
func _night_place() -> Transform3D:
	return (_game.get_node("NightStart") as Node3D).global_transform


## The device this spot belongs to, when it has no power, or "".
func _dark_device(target: Interactable) -> String:
	var id: String = str({"pc": target.target, "router": "router", "router5": GarageGame.NEW_ROUTER, "switch": "switch", "server": GarageGame.SERVER}.get(target.kind, ""))
	return id if id != "" and not bool(_state["devices"][id]["powered"]) else ""


## Where it is in the room. One that stands in no room only knows its own place.
func _place_of(target: Node3D) -> Vector3:
	return target.global_position if target.is_inside_tree() else target.position


func _use_in_the_night(target: Interactable) -> void:
	if _night.is_starting() or _game._on_phone:
		return
	var night: Dictionary = _firm()["night"]
	var reply: Dictionary = {"ok": true}
	match target.kind:
		"light":
			reply = _host.submit(NightLookCommand.new(NightCall.LIGHT_SWITCH))
			_night.press_the_switch()
			_hud.say(str(_night.words["light_dead"]), 4.0)
		"gate":
			reply = _host.submit(NightDoorCommand.new())
			if bool(reply["ok"]) and not bool(night["looked"]):
				_let_him_in()
		"trailer":
			_roll_it_down()
		"strip":
			_game._power_sheet.call("show_strip", _game._power_words, for_the_strip(), NightScene.plugs(night), int(night["capacity"]))
			_game._open_sheet = _game._power_sheet
		"phone":
			_phone_micke()
		"wall_plug":
			var in_again: bool = not bool(night["wall"])
			if in_again and bool(night["running"]) and int(night["outlet"]) > 0:
				_night.expect_the_engine()
			reply = _host.submit(WallPlugCommand.new(in_again))
			_feed_if(reply)
			if bool(reply["ok"]):
				_sounds.play_at("plug_strip_in" if in_again else "wall_plug_out", _place_of(target), 4.0)
				if not in_again and bool(night["surged"]) and not _said_let_it_hang:
					_said_let_it_hang = true
					_say_in_the_night("night_wall_out")
		"generator":
			if target.target == "outlet":
				if bool(night["running"]) and bool(night["wall"]) and int(night["outlet"]) == 0 and int(night["watts"]) <= int(night["capacity"]):
					_night.expect_the_engine()
				reply = _host.submit(GeneratorLeadCommand.new(1 if int(night["outlet"]) == 0 else 0))
				_feed_if(reply)
				if reply["ok"]:
					_sounds.play_at("plug_strip_in" if int(night["outlet"]) == 0 else "plug_strip_out", _place_of(target), 0.0)
					_see_the_light()
			elif bool(night["running"]):
				reply = _host.submit(StopGeneratorCommand.new())
				if (night["cut_off"] as Array).is_empty() and not _game._said_stopped:
					_game._said_stopped = true
					_say_in_the_night("night_stopped")
			else:
				_pull_the_cord()
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)


## The door went up before anybody had looked at anything. He is seen coming, and the dark street
## says the rest.
func _let_him_in() -> void:
	await _night.arrive(_firm()["night"])
	if _night.is_on():
		_host.submit(NightLookCommand.new(NightCall.STREET))


## It fought, and then its switch went over. He says what happened before he says what to do.
func _on_generator_gave_up() -> void:
	_game._talk._friend_check()
	_game._talk._say_first(str(_friend_data["remarks"]["night_tripped"]).format({"watts": int(_firm()["night"]["watts"])}))
	_game._steps._refresh_guide()


## Something was plugged in while the engine ran. When the strip was in the wall and on the generator at the
## same time, that is seen now. Else nothing waits for the engine.
func _feed_if(reply: Dictionary) -> void:
	if bool(reply.get("surge", false)):
		_night.feed_the_street(bool(reply["surge_again"]))
	elif _night.is_starting():
		_night.expect_the_engine(false)
		_night.show_state(_firm()["night"])


## It is quiet again out there. He says what it was, before he says what to do.
func _on_street_was_fed(again: bool) -> void:
	if again or not bool(_firm()["night"].get("put_it_back", false)):
		_say_in_the_night("night_surge_again" if again else "night_surge")
	else:
		_say_in_the_night("night_surge_back_told" if bool(_firm()["night"]["spared_told"]) else "night_surge_back")


## What it runs, and whether that is too much, is decided at once. It is seen and said when the
## engine has caught.
func _pull_the_cord() -> void:
	_night.expect_the_engine()
	var reply: Dictionary = _host.submit(StartGeneratorCommand.new())
	if not bool(reply["ok"]):
		_night.expect_the_engine(false)
		_hud.say(str(reply["text"]), 5.0)
		return
	await _night.pull_the_cord(_firm()["night"], reply)
	if bool(reply["tripped"]) or bool(reply["surge"]):
		return
	_game._talk._friend_check()
	_see_the_light()


## The first time all of it is back: he sees it from where he stands. When the strip's plug was pulled in time
## he sees that as well, and what it was worth, once.
func _see_the_light() -> void:
	var night: Dictionary = _firm()["night"]
	if _game._seen_light or not bool(night["running"]) or not (night["cut_off"] as Array).is_empty():
		return
	_game._seen_light = true
	var spared: bool = NightCall.is_spared(night) and not bool(night["spared_told"])
	_game._talk._say_first(str(_friend_data["remarks"]["night_spared" if spared else "night_light"]))
	if spared:
		_host.submit(NightSparedCommand.new())


## The two of them roll it down, seen from beside the planks.
func _roll_it_down() -> void:
	_game._day_busy = true
	_player.can_walk = false
	_player.can_look = false
	_game._day_label.text = ""
	_hud.clear_speech()
	_hud.set_dot(false)
	_night.expect_to_roll()
	var reply: Dictionary = _host.submit(RollGeneratorCommand.new())
	if bool(reply["ok"]):
		_player.lean_to((_game.get_node("RollView") as Node3D).global_transform, 54.0, 0.9, false)
		_hud.visible = false
		await _night.roll_down()
	_game._day_card.visible = true
	var out: Tween = _game.create_tween()
	out.tween_property(_game._day_card, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	await out.finished
	_night.place_it(_firm()["night"])
	_player.lean_back(0.0)
	if bool(reply["ok"]):
		_player.place_at((_game.get_node("AfterRoll") as Node3D).global_transform)
	await _game.get_tree().create_timer(0.35).timeout
	_hud.visible = true
	_hud.set_dot(true)
	var back: Tween = _game.create_tween()
	back.tween_property(_game._day_card, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	await back.finished
	_game._day_card.visible = false
	_player.can_walk = true
	_player.can_look = true
	_game._day_busy = false
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
	_game._steps._refresh_guide()


func _on_plug(thing: String, on: bool) -> void:
	var reply: Dictionary = _host.submit(PlugCommand.new(thing, on))
	if bool(reply["ok"]):
		_sounds.play("plug_strip_in" if on else "plug_strip_out", -4.0)
		_see_the_light()
	_game._power_sheet.call("show_result", reply)


## The night as the sheet of the strip wants it. What is missing there is what the step card says is missing.
func for_the_strip() -> Dictionary:
	var values: Dictionary = Guide.night_values(_state)
	var facts := NightCall.new()
	return (_firm()["night"] as Dictionary).merged({
		"missing": str((_friend_data["night_things"] as Dictionary).get(str(values.get("needed", "")), "")),
		"take_out": " and ".join(PackedStringArray((values.get("take_out", []) as Array).map(func(thing: String) -> String: return facts.label(thing))))})


## Something he says about what has just happened, before he says what to do about it.
func _say_in_the_night(remark: String) -> void:
	_game._talk._friend_check()
	_game._talk._say_first(str(_friend_data["remarks"][remark]))
	_game._steps._refresh_guide()


## It worked, and now it has been down for a while. Nobody rings somebody who is on the phone.
func _on_micke_rings() -> void:
	if not _game._on_phone and not _game._day_busy and not _night.is_starting():
		_host.submit(NightRingCommand.new())


func _on_rang_out() -> void:
	if _game._day_busy or not bool(_host.submit(NightRingOutCommand.new())["ok"]):
		return
	var night: Dictionary = _firm()["night"]
	_say_in_the_night("night_rang_out_works" if (night["cut_off"] as Array).is_empty() else "night_rang_out" if bool(night["call_due"]) else "night_rang_out_last")


## The phone on the bench: take the call when it rings, and else phone Micke.
func _phone_micke() -> void:
	var it_rings: bool = bool(_firm()["night"]["ringing"])
	var reply: Dictionary = _host.submit(NightAnswerCommand.new() if it_rings else NightCallMickeCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	var lines: Array = _night.told_lines(int(reply["tells"])) if not it_rings \
			else _night.call_lines(reply["call"], str((_friend_data["night_things"] as Dictionary).get(reply["call"]["thing"], "")))
	_game._on_phone = true
	_night.on_the_line(true)
	_game._pending_line = ""
	_game._next_line = ""
	_hud.clear_speech()
	_hud.clear_say()
	_sounds.play("phone_pick_up", -6.0)
	await _game.get_tree().create_timer(1.2).timeout
	_game._voice = "voice_phone"
	for line: String in lines:
		if not _night.is_on():
			break
		var seconds: float = 2.6 + float(line.length()) * 0.07
		_hud.speak(str(_game._micke_words["called"]), line, seconds)
		await _game.get_tree().create_timer(seconds).timeout
	_sounds.play("phone_hang_up", -6.0)
	_game._on_phone = false
	_night.on_the_line(false)
	_game._line_ready_at = _now() + 0.6
	if _night.is_on():
		# That the night is over for the player is told once in full.
		_game._talk._friend_say(_game._talk._step_line("say" if _game._guide_step == "night_home" and int(_firm()["night"]["tells"]) == 1 else "ask"), 0.6)
