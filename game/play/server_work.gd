class_name ServerWork
extends GamePart
## Work on the server that has to be off for it: planning the stop, fitting the parts and lifting
## it onto the shelf.


func _on_stop(what: Array, when: String, told: bool, by_hand: bool = false) -> void:
	if when == "now" or by_hand:
		# What was being said is over. The line for what comes after waits for the light.
		_hud.clear_speech()
		_game._pending_line = ""
		_game._next_line = ""
	var reply: Dictionary = _host.submit(PlanStopCommand.new(what, when, told, by_hand))
	_game._stop_sheet.call("show_result", reply)
	if not reply["ok"]:
		return
	var mail: String = str(_game._stop_sheet.call("mail_text", what, when)) if told else ""
	_game._desk._close_sheet()
	if by_hand:
		if mail != "":
			_sounds.play("paper", -6.0)
			_hud.say(mail, 12.0)
		if when == "tonight":
			await _game._evenings._behind_a_card(str(_game._day_words["stay"]), 2.6, [], _game._evenings._show_late_hour)
		_game._steps._refresh_guide()
		_game._save()
	elif when == "now":
		_work_on_server(what, mail)
	elif mail != "":
		_sounds.play("paper", -6.0)
		_hud.say(mail, 12.0)
	else:
		_hud.say("Tonight, after 23:00. Go home when you are done here.", 5.0)


func _on_stop_cancel() -> void:
	var reply: Dictionary = _host.submit(CancelStopCommand.new())
	_game._stop_sheet.call("show_result", reply)
	if reply["ok"]:
		_game._desk._close_sheet()
		_hud.say("Called off. The server is left as it is.", 4.0)
		_game._save()


## The server is off and open to the player: the parts go in, or up it goes.
func _do_the_work() -> void:
	var what: Array = (_firm()["stop"]["what"] as Array).duplicate()
	var tonight: bool = str(_firm()["stop"]["when"]) == "tonight"
	if what.has("move"):
		_lift_server()
		return
	var words: String = "work_disk" if what.has("disk146") else "work_memory"
	if tonight and what.has("disk146"):
		words = "work_both_tonight" if what.has("mem2") else "work_disk_tonight"
	var done: Array = []
	await _game._evenings._behind_a_card(str(_game._day_words[words]), 1.6, ["plug_out", "plug_in", "plug_in"], func() -> void: done.append(_host.submit(DoStopCommand.new())))
	if not bool(done[0]["ok"]):
		_hud.say(str(done[0]["text"]), 5.0)
	_game._save()


## Both of them lift. It is carried up where the player can see it: ServerView.place().
func _lift_server() -> void:
	_game._lifting = true  # the next step is not told while it hangs in the air
	_game._marks.visible = false
	var reply: Dictionary = _host.submit(DoStopCommand.new())
	if not reply["ok"]:
		_game._lifting = false
		_hud.say(str(reply["text"]), 5.0)
		_game._steps._refresh_guide()
		return
	_sounds.play_at("plug_out", _devices[GarageGame.SERVER].global_position, -4.0)
	_hud.say("One, two, lift.", 3.0)
	_game._save()
	await Signal(_devices[GarageGame.SERVER], "placed")
	_game._lifting = false
	_game._steps._refresh_guide()


## The step where a click on the server, or on the shelf, does the work and opens no paper.
func _is_time_to_work() -> bool:
	return _game._guide_step in ["fit_in", "move_lift"] and str(_firm()["stop"].get("hands", "")) == Upkeep.OPEN


## The work itself, behind a dark card: the time it takes, and then the server starting.
func _work_on_server(what: Array, mail: String = "") -> void:
	_game._day_busy = true
	_player.can_walk = false
	_player.can_look = false
	_game._day_label.text = ""
	_game._day_card.visible = true
	var out: Tween = _game.create_tween()
	out.tween_property(_game._day_card, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	_sounds.play_at("switch_relay", _devices["switch" if what == ["network"] else GarageGame.SERVER].global_position, 0.0)
	await out.finished
	_game._day_label.text = str(_game._day_words["work_network" if what.has("network") else "work_move" if what.has("move") else ("work_disk" if what.has("disk146") else "work_memory")])
	if mail != "":
		_game._day_label.text = mail + "\n\n" + _game._day_label.text
		await _game.get_tree().create_timer(3.0).timeout
	for i: int in 3:
		_sounds.play("plug_out" if i == 0 else "plug_in", -6.0)
		await _game.get_tree().create_timer(0.9).timeout
	var back: Tween = _game.create_tween()
	back.tween_property(_game._day_card, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	await back.finished
	_game._day_card.visible = false
	_player.can_walk = true
	_player.can_look = true
	_game._day_busy = false
	if what != ["network"]:
		_game._server_on_at = _now()
		_devices[GarageGame.SERVER].call("start_up", _game._desk._server_for_sheet(), _game._server_words)
	_game._line_ready_at = maxf(_game._line_ready_at, _now() + 0.7)
	_game._talk._say_first(_game._talk._how_it_went(what, "now"))
	_game._note_money(_firm(), false)
	_game._steps._refresh_guide()
	_game._save()


# ---------------------------------------------------------------------------
# The second server, and what the servers watch

## It stands on the floor and is never moved, and it starts without anybody having to look at it.
func _power_second(on: bool) -> Dictionary:
	var reply: Dictionary = _host.submit(SetPowerCommand.new(on, Hosting.SECOND))
	if reply["ok"] and _devices.has(Hosting.SECOND):
		_sounds.play_at("switch_relay", _devices[Hosting.SECOND].global_position, -2.0)
	return reply


func _put_second_down() -> void:
	var reply: Dictionary = _host.submit(PlaceDeviceCommand.new(_game._carry_order))
	if not reply["ok"]:
		_hud.say(str(reply["text"]))
		return
	_game._hands._put_box_back(false)
	_sounds.play_at("cable_drop", _devices[Hosting.SECOND].global_position, 0.0)
	_hud.say("The %s is on the floor by the wall, on two bits of chipboard, with its power lead in." % str(_state["devices"][Hosting.SECOND]["name"]), 5.0)


## What the Server window on this computer shows beside the first server.
func _show_on_screen(screen: PcScreen) -> void:
	screen.show_second_server((_state["devices"] as Dictionary).get(Hosting.SECOND, {}) as Dictionary)
	screen.show_watches(_firm())


## A new machine on the second server, or one of its own that is changed. The rest goes the way it always has.
func _on_machine_create(spec: Dictionary) -> void:
	if not spec.has("host"):
		_game._pc._on_machine_create(spec)
		return
	if _game._pc._is_address_taken(spec, ""):
		return
	_game._pc._machine_reply(_host.submit(CreateMachineCommand.new(str(spec["name"]), int(spec["memory"]), int(spec["disk"]), str(spec["system"]), str(spec["ip"]), str(spec["mask"]),
			str(spec["gateway"]), str(spec.get("customer", "")), int(spec.get("vlan", 0)), _game._pc.pc_here(), str(spec["host"]), str(spec["nic"]))))


func _on_machine_change(machine_id: String, spec: Dictionary) -> void:
	if not spec.has("nic"):
		_game._pc._on_machine_change(machine_id, spec)
		return
	if _game._pc._is_address_taken(spec, machine_id):
		return
	_game._pc._machine_reply(_host.submit(SetMachineCommand.new(machine_id, int(spec["memory"]), int(spec["disk"]), str(spec["ip"]), str(spec["mask"]), str(spec["gateway"]),
			str(spec.get("customer", "")), int(spec.get("vlan", -1)), _game._pc.pc_here(), str(spec["nic"]))))


## One of the lamps in the office is to ask for something, or for nothing.
func _on_watch(spec: Dictionary) -> void:
	var here: String = _game._pc.pc_here()
	var reply: Dictionary = _host.submit(SetWatchCommand.new(int(spec["id"]), str(spec["from"]), str(spec["to"]), str(spec["ask"]), int(spec["port"]), str(spec["label"]), here))
	_game._traces._keep_trace(reply, here)
	(_game._monitors[here].screen as PcScreen).show_watch_result(int(spec["id"]), reply)
	if reply["ok"]:
		_game._save()
