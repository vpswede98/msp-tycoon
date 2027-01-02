class_name MailRound
extends GamePart
## The mail with the customers: what has come, what is answered, and what came of it when somebody
## was asked to try from where they are. The mails themselves are put together in FirmMail.


func _on_mail_action(mail_id: String, action_id: String) -> void:
	var who: String = FirmMail.sender(mail_id)
	if action_id.begins_with("reply:"):
		_send_reply(mail_id, action_id)
		return
	if action_id == "shop_names":
		_game._places.shop.open_page()
		return
	if action_id == "zeb_answer":
		_game._zeb.open_answers()
		return
	if mail_id != "micke_try" and _letters.has(who):
		if action_id == "answer":
			var answer: Dictionary = _host.submit(AnswerCustomerCommand.new(who))
			_hud.say("Sent. %s has written back." % str(_letters[who]["called"]) if answer["ok"] else str(answer["text"]), 5.0)
			if answer["ok"]:
				_sounds.play("paper", -6.0)
		elif action_id == "try":
			_ask_customer(who)
		elif action_id == "reach":
			_show_the_wall(who)
		elif action_id == "page":
			_open_page(who)
		elif action_id == "why" and _game._try_traces.has(who):
			_game._last_ping = _game._try_traces[who]
			_game._traces._note_trace(str(_game._last_ping["from"]))
			_game._desk._open_trace()
		elif action_id.begins_with("point:"):
			var sent: Dictionary = _host.submit(PointNameCommand.new(who, action_id.trim_prefix("point:")))
			_hud.say(str(_letters["words"]["sent"]).format({"name": str(_firm()["customers"][who]["host_name"]), "ip": action_id.trim_prefix("point:"), "who": str(_letters[who]["called"])}) if sent["ok"] else str(sent["text"]), 7.0)
		return
	match action_id:
		"try":
			_try_micke()
		"point":
			var reply: Dictionary = _host.submit(PointNameCommand.new())
			_hud.say("Sent. vrangbo.example leads to your current address now." if reply["ok"] else str(reply["text"]), 5.0)
		"why":
			_game._desk._open_trace()


## One of the answers under a mail from the clinic or from Gittan. What it leads to stands with it.
func _send_reply(mail_id: String, action_id: String) -> void:
	var inbox: Array = _inbox()
	for mail: Dictionary in inbox:
		if str(mail["id"]) != mail_id:
			continue
		for action: Dictionary in mail.get("actions", []) as Array:
			if str(action["id"]) != action_id:
				continue
			var reply: Dictionary = _host.submit(NetCommand.from_dict(action["command"] as Dictionary))
			if not bool(reply["ok"]):
				_hud.say(str(reply["text"]), 5.0)
				return
			_sounds.play("paper", -6.0)
			# Not everybody writes back.
			_hud.say("Sent. %s has written back." % str(mail["from"]).get_slice(" ", 0) if _inbox().size() > inbox.size() else "Sent.", 5.0)
			return


## The customer's page, from PC-1 straight to their machine. It only shows if that connection works.
func _open_page(who: String) -> void:
	var ip: String = str(Guide.machine_of(_state, who).get("ip", ""))
	var reply: Dictionary = _host.submit(ConnectCommand.new(_game._pc.pc_here(), ip, 80))
	var customer: Dictionary = _firm()["customers"][who]
	var days: int = int(_firm()["day"]) - int(customer["reached_day"])
	var answer: Dictionary = reply.get("connect", {})
	_game._monitors[_game._pc.pc_here()].screen.show_page({"words": GarageGame._read_data("res://data/heritage_page.json"), "ip": ip,
			"ok": bool(reply["ok"]) and str(answer.get("code", "")) == "OK", "why": str(answer.get("plain", reply.get("text", ""))),
			"fixed": days > 0, "count": 2 + days * 3})


## How far somebody on this customer's machine gets when they try to reach PC-1.
func _show_the_wall(who: String) -> void:
	var reply: Dictionary = _host.submit(ReachFromMachineCommand.new(str(Guide.machine_of(_state, who).get("id", "")), "pc1"))
	if not reply["ok"]:
		_hud.say(str(reply["text"]), 5.0)
		return
	_game._last_ping = reply["trace"]
	var is_done: bool = str(_firm()["net"]["state"]) == "done"
	if is_done and str(_game._last_ping["code"]) == "BLOCKED_BETWEEN_NETWORKS":
		_game._last_ping["meant"] = str(_letters["words"]["wall_holds"])
	elif not is_done and str(_game._last_ping["code"]) == "OK":
		_game._last_ping["meant"] = str(_letters["words"]["no_wall"])
	_game._traces._note_trace(str(_game._last_ping["from"]))
	_game._desk._open_trace()
	var key: String = Guide.SAW_THE_WALL if is_done else Guide.SAW_NO_WALL
	if not (_firm()["seen"] as Dictionary).has(key):
		_host.submit(NoteSeenCommand.new(key))


## Ask a customer to try from where they are. What happened stays with their mail.
func _ask_customer(who: String) -> void:
	var before: String = str(_firm()["customers"][who]["state"])
	var reply: Dictionary = _host.submit(AskCustomerCommand.new(who))
	if not reply["ok"]:
		_hud.say(str(reply["text"]), 5.0)
		return
	var tries: Array = reply["tries"]
	_game._last_ping = tries[tries.size() - 1]
	var code: String = str(_game._last_ping["code"])
	_game._tries[who] = code
	_game._try_traces[who] = _game._last_ping
	_game._traces._show_ping_in_room(_game._last_ping)
	_game._traces._note_trace(str(_game._last_ping["from"]))
	var words: Dictionary = _letters["words"]
	var called: String = str(_letters[who]["called"])
	var told: String = {"OK": "in", "OPEN_TO_STRANGERS": "strangers", "WRONG_MACHINE": "elsewhere"}.get(code, "failed")
	var said: String = str(words[told]).format({"who": called, "title": str(_game._last_ping["title"])})
	_hud.say(said, 6.0)
	_keep_try(who, code, str(_game._last_ping["title"]), said)
	var remarks: Dictionary = _friend_data["remarks"]
	var lines: FriendLines = _game._talk._lines()
	var part: String = lines.part_of(Guide.step(_state)) if lines.customer_of(Guide.step(_state)) == who else ""
	var values: Dictionary = lines.customer_values(who).merged({"leads_to": Guide.name_leads_to(_state, who),
			"ours_are": _ours_are()})
	if code == "OK":
		pass
	elif code == "WRONG_MACHINE" and Guide.theirs(_state, who).is_empty():
		values["owner"] = _owner_of(str((_game._last_ping["forward"] as Array)[-1]["device"]))
		_game._talk._friend_remark(str(remarks["WRONG_MACHINE_none"]).format(values), true)
	elif FriendLines.KNOWN_WORK.has(Guide.step(_state)) and part != "" and part != "machine" and not lines.in_full:
		# The first time he only says where to look. The whole of it comes with F1, or after the next try.
		_game._said_part = part
		_game._talk._friend_remark(str(remarks["first_try_name" if code == "NAME_POINTS_ELSEWHERE" else "first_try"]).format(values), true)
	elif not part in ["", "ask", "ask_failed", "name_failed"]:
		# Something in here is not done yet, and that is what stopped them.
		_game._said_part = part
		_game._talk._friend_remark(lines.hint_of(who, part), true)
	elif remarks.has(code):
		_game._talk._friend_remark(str(remarks[code]).format(values), true)
	elif part != "":
		_game._talk._friend_remark(lines.hint_of(who, "ask_failed"), true)
	elif before == "reached":
		_game._talk._friend_remark(_game._talk._online_line("micke_failed", "say"), true)
	_game._on_state(_host.get_state())


func _ours_are() -> String:
	var ours: Array = Guide.own_addresses(_state).filter(func(ip: String) -> bool: return ip != "")
	return ("Ours is %s" if ours.size() < 2 else "Ours are %s") % " and ".join(ours)


## Whose machine this is, by the name he uses.
func _owner_of(machine_id: String) -> String:
	for machine: Dictionary in Guide.all_machines(_state):
		if str(machine["id"]) == machine_id and str(machine["customer"]) != "":
			return _game._talk._customer_name(str(machine["customer"]))
	return "somebody else"


## What came of a try stands under the mail for the rest of the evening, and on the step card until
## something has been changed.
func _keep_try(who: String, code: String, title: String, said: String) -> void:
	_game._tried.erase(who)
	_game._fails.erase(who) if code == "OK" else _game._fails.set(who, int(_game._fails.get(who, 0)) + 1)
	if code != "OK":
		_game._state = _host.get_state()
		_game._tried[who] = {"title": title, "text": "%s  %s" % [FirmMail.clock_text(int(_firm()["clock"])), said], "seal": _seal(who)}


## The same as long as nothing that a customer meets on the way in has been changed.
func _seal(who: String) -> int:
	return hash([_state["devices"], str(_firm()["customers"][who]["name_ip"])])


## What stopped each customer the last time, for as long as nothing has been changed since.
func _failed_now() -> Dictionary:
	var out: Dictionary = {}
	for who: String in _game._tried:
		if int(_game._tried[who]["seal"]) == _seal(who):
			out[who] = str(_game._tried[who]["title"])
	return out


func _on_mail_opened(mail_id: String) -> void:
	if not (_firm()["seen"] as Dictionary).has("mail_" + mail_id):
		_host.submit(NoteSeenCommand.new("mail_" + mail_id))
	if mail_id == "zeb_net" and not (_firm()["seen"] as Dictionary).has("mail_net"):
		_host.submit(NoteSeenCommand.new("mail_net"))
	if _hud.spoken_text().contains("on your PC that you haven't read"):
		_hud.clear_speech()
		_game._explained = ""


## Ask Micke to try, from wherever he is.
func _try_micke() -> bool:
	var reply: Dictionary = _host.submit(AskMickeCommand.new())
	if not reply["ok"]:
		_hud.say(str(reply["text"]), 5.0)
		return false
	var tries: Array = reply["tries"]
	_game._last_ping = tries[tries.size() - 1]
	_game._last_try = _game._last_ping
	_game._traces._show_ping_in_room(_game._last_ping)
	_game._traces._note_trace(str(_game._last_ping["from"]))
	var ok: bool = str(_game._last_ping["code"]) == "OK"
	_keep_try("micke", str(_game._last_ping["code"]), str(_game._last_ping["title"]), "Micke could not get in: %s" % str(_game._last_ping["title"]))
	if str(_firm()["visit"]["state"]) == "gone":
		if ok:
			_hud.say("Micke is in, on port 22 and on port 80. There is a new mail from him.", 6.0)
		else:
			_hud.say("Micke could not get in: %s" % str(_game._last_ping["title"]), 6.0)
			_game._talk._friend_remark(_game._talk._online_line("micke_failed", "say"), true)
	_game._on_state(_host.get_state())
	return ok


## The PC says it when a mail comes in while the player is here, like any PC with a loudspeaker.
func _hear_new_mail(at_start: bool) -> void:
	var known: Dictionary = _game._mails_known
	_game._mails_known = {}
	var came: bool = false
	for mail: Variant in _inbox():
		var id: String = str((mail as Dictionary)["id"])
		_game._mails_known[id] = true
		came = came or (bool((mail as Dictionary).get("unread", false)) and not known.has(id))
	if came and not at_start and not _game._day_busy:
		_sounds.play_at("new_mail", _game._monitors["pc1"].global_position, -7.0)


func _has_unread() -> bool:
	return not FirmMail.waiting(_inbox(), int(_state["firm"]["day"])).is_empty()


## The mails that have come. A mail that has been answered cannot be answered again, and
## Micke's own answer comes the same evening.
func _inbox() -> Array:
	var mails: Array = FirmMail.inbox(_state, _game._papers, _letters, _game._tries, str(_game._last_try.get("code", "OK")))
	for mail: Dictionary in mails:
		var who: String = FirmMail.sender(str(mail["id"]))
		if _game._tried.has(who) and (mail.get("actions", []) as Array).any(func(action: Dictionary) -> bool: return str(action["id"]) == "try"):
			mail["tried"] = _game._tried[who]["text"]
	return mails


func _on_mail_reply_sent(_mail_id: String) -> void:
	if Guide.reply_day(_state) >= 0:
		return
	_host.submit(NoteSeenCommand.new(Guide.REPLY_KEY + str(int(_firm()["day"]))))
	_hud.say("Sent. Micke has written back.", 4.0)
