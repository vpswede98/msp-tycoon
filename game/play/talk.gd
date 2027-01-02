class_name Talk
extends GamePart
## What Jocke and Micke say and when: the line for each step, what they add to it, the slips
## that explain a paper the first time, and the voices. The words are chosen in FriendLines.

## He does not correct somebody who is in the middle of clicking: this long after the last
## click, or until the sheet is closed.
const HOLDS_BACK := 7.0
## Steps that come of a click too few or too many on a page where several belong together.
const CORRECTIONS: PackedStringArray = ["net_open", "net_link", "net_own_pc", "net_customer", "net_untag", "net_tag"]

var _left: String = ""  ## what was left to do in the new office the last time he looked
var _says_key: String = "say"  ## which of his lines about the step it was the last time, and the mail he told of with it, or {}
var _says_mail: Dictionary = {}


## What he says when the wall stands, once.
func _note_net_done(before: Dictionary) -> void:
	var net: Dictionary = _firm()["net"]
	if before.is_empty() or str(net["state"]) != "done" or int(net["asked_day"]) < 0 or str(before["firm"]["net"]["state"]) in ["done", "none"]:
		return
	var remarks: Dictionary = _friend_data["remarks"]
	var beside: Array = net["beside"]
	# It is about what was just finished, so it comes before the line for the next step.
	_friend_say(str(remarks["net_done"]) if beside.is_empty()
			else str(remarks["net_beside"]).format({"machine": beside[0]["machine_name"], "pc": beside[0]["pc_name"]}), 0.5, true)


## The player started the server and the stop is over. What he says about it comes before the next step.
func _note_stop_done(before: Dictionary) -> void:
	if before.is_empty():
		return
	var stops: Array = _firm()["stops"]
	if stops.size() <= (before["firm"]["stops"] as Array).size() or not bool(stops[-1].get("by_hand", false)):
		return
	_friend_say(_how_it_went(stops[-1]["what"], "now"), 1.6, true)


func _micke_here() -> bool:
	return str(_firm()["visit"]["state"]) == "here"


func _micke_talked() -> bool:
	return str(_firm()["customers"]["micke"]["state"]) != "none"


func _micke_prompt() -> String:
	match _game._guide_step:
		"name_firm":
			return "Take the form from Micke"
		"micke_inside":
			return "Ask Micke to log in"
	return "Talk to Micke"


func _use_micke() -> void:
	if not _micke_talked():
		_micke_next()
		return
	match _game._guide_step:
		"name_firm":
			_micke_say(str(_game._micke_words["name"]), true)
			_game._name_sheet.call("show_form", _game._name_words, str(_firm()["name"]))
			_game._desk._show_sheet(_game._name_sheet)
		"cable_laptop":
			_micke_say(str(_game._micke_words["cable"]), true)
		"dhcp_on":
			_micke_say(str(_game._micke_words["no_address"]), true)
		"dhcp_overlap":
			_micke_say(str(_game._micke_words["duplicate"]), true)
		"start_machine":
			_micke_say(str(_game._micke_words["start"]), true)
		"micke_inside":
			_micke_say(str(_game._micke_words["inside_ok" if _game._mail._try_micke() else "inside_failed"]), true)
		"micke_home":
			_micke_say(str(_game._micke_words["done"]), true)
		_:
			_micke_say(str(_game._micke_words["machine"]), true)


## The next of the things he came to say. After the last one he has said it all.
func _micke_next() -> void:
	var lines: Array = _game._micke_words["talk"]
	if _game._micke_at >= lines.size():
		return
	_micke_say(str(lines[_game._micke_at]), true)
	_game._micke_at += 1
	_game._micke_ready_at = INF
	if _game._micke_at >= lines.size():
		_host.submit(NoteSeenCommand.new("micke_talked"))


func _micke_reacts() -> void:
	if _micke_here() and _game._guide_step == "micke_inside" and _game._open_sheet == null and _game._mode == GarageGame.Mode.WALK:
		_micke_say(str(_game._micke_words["machine"]))


func _micke_say(text: String, at_once: bool = false) -> void:
	_friend_say(text, 0.0, at_once, true)


func _say_lent(amount: int) -> void:
	if amount > 0:
		_friend_remark(_online_line("loan", "say", {"amount": PaperTheme.number(amount)}))


## The work in the night took longer than he said. He owns up to it before anything else.
func _say_late(events: Array) -> void:
	var remarks: Dictionary = _friend_data["remarks"]
	var missed: bool = events.any(func(event: Dictionary) -> bool: return str(event["type"]) == "minded" and str(event["customer"]) == "tomas")
	_say_first(str(remarks["move_late"]) + (" " + str(remarks["move_late_missed"]) if missed else ""))


## What he says about work that is done, the first time they are both in here after it.
func _how_it_went(what: Array, when: String, back_at: int = 0) -> String:
	var kind: String = "swapped" if what.has("network") else "moved" if what.has("move") else "parts"
	var stops: Array = _firm()["stops"]
	var minded: String = "_minded" if not stops.is_empty() and not (stops[-1]["minded"] as Array).is_empty() else ""
	var line: String = str(_friend_data["remarks"]["%s_%s%s" % [kind, when, minded]]).format({"back": FirmMail.clock_text(back_at)})
	# Whoever was told and wrote back is easily missed: the mail makes no fuss of itself.
	for raw: Variant in _game._mail._inbox():
		var mail: Dictionary = raw as Dictionary
		if str(mail["id"]).contains("_told_") and bool(mail.get("unread", false)):
			line += " " + str(_friend_data["remarks"]["thanked"]).format({"who": str(_letters[FirmMail.sender(str(mail["id"]))]["called"])})
			break
	return line


## Something that comes before what he was about to say, which is said after it.
func _say_first(text: String) -> void:
	if text == "":
		return
	var after: String = _game._next_line if _game._pending_at_once else _game._pending_line
	var by_micke: bool = _game._next_by_micke if _game._pending_at_once else _game._pending_by_micke
	_friend_say(text, 0.7, true)
	_game._next_line = after
	_game._next_by_micke = by_micke


## A remark about what the player has just done: said at once, and what there is to do next comes after it.
func _say_remark_first(id: String) -> void:
	if not SiteLines.remarks(_state).has(id):
		return
	_host.submit(NoteSeenCommand.new("remark_" + id))
	_friend_check()
	_say_first(SiteLines.remark(_state, _game._isp, id))


## Keep his PC on his own settings, and say the next step when the step changes.
func _friend_check() -> void:
	_game._friend_check_queued = false
	if _night.is_starting():
		return  # not before the engine has said how it went
	if _game._places.play() != null and not _game._places.play().in_the_middle_of().is_empty():
		# The last thing in a day changes the step, and nothing else may change after the drive home.
		_game._check_again_at = _now() + 0.5
		return
	if _game._counting:
		return  # what the count leads to is said when the last line of it stands on the screen
	# Once the garage has a way out, his PC uses it like everyone else's, on whatever network
	# that is.
	var wanted: Dictionary = Guide.pc2_settings(_state, _friend_data)
	var his_dns: String = str(_state["devices"]["pc1"].get("dns", ""))
	if not Guide.pc2_matches(_state, wanted) or str(_state["devices"]["pc2"].get("dns", "")) != his_dns:
		var set_his: Dictionary = _host.submit(SetPcAddressCommand.new("pc2", wanted["ip"], wanted["mask"], wanted["gateway"], his_dns))
		if set_his["ok"]:
			return  # that change comes back here
	var step: String = Guide.step(_state)
	if step != _game._guide_step and CORRECTIONS.has(step) and _game._open_sheet in [_game._router5_sheet, _game._switch_sheet] and _now() < _game._last_change_at + HOLDS_BACK:
		_game._check_again_at = _game._last_change_at + HOLDS_BACK
		return
	_game._check_again_at = INF
	if step != _game._guide_step:
		var first: bool = _game._guide_step == ""
		if first and not _has_begun():
			_game._evening_shape = _bench_shape()
		_game._guide_step = step
		if _game._places.play() == null or not _game._places.play().has_told(step):
			_say_step()
		if not first:
			_game._save()
	elif (GuideCare.owns(step) or step in ["address_moved", "address_stays", "gittan_second", "nat_off", "nat_on", "first_done"] or _game._said_key == "mail_first") and _lines().words_key(step) != _game._said_key:
		_say_step()
	elif step in ["mill_order", "home_mill_order", "errand_tomas"] and _step_line("ask") != _game._said_ask:
		_say_step()  # another way was agreed on with Rolf since, or another rule is in the way now
	else:
		_speak_of_part(step)
		# The router stands on the counter now, and the rest of the same job begins.
		if GuideSites.office_left(_state) == "both" and _left == "router":
			_friend_say(_step_line("say"), 0.5)
	_left = GuideSites.office_left(_state)
	_game._steps._refresh_guide()


## The work for a customer is one step, told once. When something in it gets in the way of the rest,
## such as a rule above theirs, he says so when it happens.
func _speak_of_part(step: String) -> void:
	var lines: FriendLines = _lines()
	var part: String = lines.part_of(step)
	if part == _game._said_part:
		return
	_game._said_part = part
	_drop_part_remark()
	if part in ["small", "same", "same_pc", "same_server", "door_change", "door_remove", "door_open", "door_move"]:
		_friend_remark(lines.hint_of(lines.customer_of(step), part), true)
	else:
		# The rule and the name are explained when it is their turn, not all at once at the start.
		var first: String = lines.explained(step, part)
		if first != "" and not _game._told.has(step + "/" + part):
			_game._told[step + "/" + part] = true
			_friend_remark(first, true)


## What he was about to say of the step, or of a try that failed, is not worth saying once it is over.
func _drop_part_remark() -> void:
	if _game._part_remark != "" and _game._remark == _game._part_remark:
		_game._remark = ""
	_game._part_remark = ""


## He explains a step once. When it comes back he only says what to do. His greeting is for
## the very first evening: not for somebody who has begun, or has heard it before a break.
func _say_step() -> void:
	_game._said_key = _lines().words_key(_game._guide_step)
	_game._said_part = _lines().part_of(_game._guide_step)
	_game._said_ask = _step_line("ask")
	_drop_part_remark()
	_game._repeated = ""
	if _game._guide_step == GuideRoofs.CALL:
		# It is he who calls, so there is nobody in the garage to say it.
		_game._step_said = ""
		_game._explained = ""
		if _step_line("say") != "":
			_hud.say(_step_line("say"), 7.0)
		return
	var line: String = _step_line("say")
	if _game._places.play() != null and _game._step_said != "" and _hud.spoken_text() == _game._step_said:
		# It is done, so nobody needs the rest of how to do it.
		_hud.clear_speech()
		_game._line_shown_at = -INF
		_game._line_ready_at = 0.0
		_game._line_ends_at = _now()
	var short: bool = (_game._told.has(line) and _game._guide_step != GuideConsole.FOUND_OUT) or (_game._guide_step == "cable_pc1" and _has_begun())
	_says_key = "ask" if short else "say"
	# A mail that has come is told once, whatever he was going to say.
	_says_mail = _waiting_mail()
	if not _says_mail.is_empty() and _game._told.has("mail/" + str(_says_mail["id"])):
		_says_mail = {}
	if not _says_mail.is_empty():
		_game._told["mail/" + str(_says_mail["id"])] = true
	_game._step_said = _step_words()
	_friend_say(_game._step_said, 0.5)
	_game._explained = "" if short or line == _step_line("ask") or SiteLines.GREETINGS.has(_game._guide_step) else _game._step_said
	_game._told[line] = true


func _bench_shape() -> String:
	return var_to_str([_state["devices"], _state["cables"], _state["jobs"], (_firm()["seen"] as Dictionary).keys()])


func _has_begun() -> bool:
	var devices: Dictionary = _state["devices"]
	return (_firm()["seen"] as Dictionary).has("look_jocke") or (_state["jobs"] as Array).has(true) or not (_state["cables"] as Array).is_empty() \
			or str(devices["pc1"]["ports"]["eth0"]["ip"]) != "" or str(devices["router"]["ports"]["eth0"]["ip"]) != "" or str(devices["router"]["ports"]["eth1"]["ip"]) != ""


## F1, or a click on him: the whole line once more, and after that the short of it.
func _say_again() -> void:
	var middle: Dictionary = _game._places.play().in_the_middle_of() if _game._places.play() != null else {}
	if not middle.is_empty():
		_friend_say(str(middle["say"]), 0.0, true)
		return
	if _game._guide_step == GuideRoofs.CALL:
		_hud.say(_step_line("ask"), 7.0)
		return
	if GuideCare.owns(_game._guide_step):
		_care_hint()
		return
	if _game._explained != "" and _hud.spoken_text() == _game._explained:
		_game._explained = ""  # it still stands there, so whoever asks wants more than that
		_game._repeated = _step_line("say")
	if GuideSites.owns(_game._guide_step) and _game._explained != "" and not GuideSites.offers_help(_state) and not GuideSites.can_dictate(_state):
		# What he explained last goes away after a while, so it is what he says first. After that he goes on from there.
		var explained: String = _game._explained
		_game._explained = ""
		_game._repeated = _step_line("say")
		_friend_say(explained, 0.0, true)
		_game._steps._refresh_guide()
		return
	if GuideSites.owns(_game._guide_step) and not _game._places.is_garage():
		_hint()
		return
	var line: String = _step_line("say")
	var part: String = _lines().part_of(_game._guide_step)
	if FriendLines.KNOWN_WORK.has(_game._guide_step) and _lines().words_key(_game._guide_step) != "mail_first":
		# The card has only said what is wanted. Now it says every click, and so does he.
		_game._shown_in_full = "%s/%s" % [_game._guide_step, part]
		_friend_say(_step_line("ask"), 0.0, true)
		_game._steps._refresh_guide()
		return
	if not part in ["", "machine"]:
		# The whole story was told before the machine was made. What helps now is what is left.
		_friend_say(_step_line("ask"), 0.0, true)
		return
	var said: String = _step_line("ask") if _game._repeated == line else line
	_friend_say(SiteLines.with_mail(_state, _game._guide_step, "ask", said, sender_of(_waiting_mail())) if GuideSites.is_idle(_game._guide_step) else said, 0.0, true)
	_game._repeated = line


## On the phone from somewhere else: one step further each time he is asked about the same thing.
func _hint() -> void:
	# What is left of the step is part of it: he begins again when something of it has been done.
	var about: String = "%s/%s" % [_game._guide_step, GuideSites.office_left(_state)]
	if _game._asked_step != about:
		_game._asked_step = about
		_game._asked = 0
	if GuideSites.offers_help(_state) and _game._asked > 0:
		_friend_say(SiteLines.step(_state, _game._isp, GuideSites.his_way(_state), "say"), 0.0, true)
	else:
		var line: String = SiteLines.hint(_state, _game._isp, _game._guide_step, _game._asked)
		# The card knows more than the step about what comes next. Every other time he says something about the whole of it.
		if _game._asked % 2 == 0 and _game._places.play() != null and _game._places.play().card_line() != "":
			line = _game._places.play().card_line()
		if GuideSites.is_idle(_game._guide_step):
			line = SiteLines.with_mail(_state, _game._guide_step, "ask", line, sender_of(_waiting_mail()))
		_friend_say(line, 0.0, true)
	_game._asked += 1
	_game._steps._refresh_guide()


## The same for an evening of the clinic's autumn. In the garage he says it once more first, as he always does there.
func _care_hint() -> void:
	var about: String = _lines().words_key(_game._guide_step)
	if _game._asked_step != about:
		_game._asked_step = about
		_game._asked = 0
	var now: String = str(_game._steps.at_an_update().get("ask", ""))
	if now != "":
		_friend_say(now, 0.0, true)
		_game._steps._refresh_guide()
		return
	var texts: Dictionary = GuideCare.texts(_state, _game._guide_step)
	var said: Array = ([texts["say"]] if _game._places.is_garage() else []) + (texts["hints"] as Array)
	said = said.filter(func(one: String) -> bool: return one != "")
	if said.is_empty():
		return
	_friend_say(str(said[mini(_game._asked, said.size() - 1)]), 0.0, true)
	_game._asked += 1
	_game._steps._refresh_guide()


## Somebody is calling. What he has noticed by himself can wait until they have been answered.
func _is_somebody_calling() -> bool:
	return _game._zeb.is_calling() or _game._places.outing.is_calling()


## What he notices by himself, each thing once.
func _note_site_remark() -> void:
	if _is_somebody_calling():
		return  # it is noted as said when it is his turn, so it is not lost
	if _game._places.play() != null and not _game._places.play().in_the_middle_of().is_empty():
		return
	if _now() < _game._remarks_at or _game._remark != "" or _game._pending_line != "":
		return
	_game._remarks_at = _now() + 0.5
	var due: Array[String] = SiteLines.remarks(_state)
	if _game._places.play() is OfficePlay and not (_game._places.play() as OfficePlay).walks_in_the_dark():
		due.erase("room_dark")
	if due.is_empty():
		_note_care_remark()
		return
	_friend_remark(SiteLines.remark(_state, _game._isp, due[0]))
	_host.submit(NoteSeenCommand.new("remark_" + due[0]))


func _note_care_remark() -> void:
	var due: Array[String] = CareLines.remarks(_state)
	if due.is_empty():
		return
	_friend_remark(CareLines.remark(_state, due[0]))
	_host.submit(NoteSeenCommand.new("remark_" + due[0]))


## The mail that has come and waits to be read, in chapter 2, or {}.
func _waiting_mail() -> Dictionary:
	return FirmMail.waiting(_game._mail._inbox(), int(_state["firm"]["day"])) if GuideSites.owns(_game._guide_step) and GuideSites.has_mail_here(_state) else {}


## The first name of whoever wrote it.
static func sender_of(mail: Dictionary) -> String:
	return str(mail.get("from", "")).get_slice(" ", 0)


## One of his lines for the current step.
func _step_line(key: String) -> String:
	if key in ["say", "ask"] and _game._mode == GarageGame.Mode.SEATED and _lines().step(_game._guide_step, key + "_seated") != "":
		key += "_seated"
	if key in ["say", "ask"] and _lines().step(_game._guide_step, "unread") != "" and _game._mail._has_unread() and not _morning_after():
		key = "unread"
	var line: String = _lines().step(_game._guide_step, key)
	if line.contains("{mail_from}"):
		line = line.format({"mail_from": sender_of(FirmMail.waiting(_game._mail._inbox(), int(_state["firm"]["day"])))})
	if not GuideSites.owns(_game._guide_step) and bool((_state["devices"].get(OutWork.OFFICE_ROUTER, {}) as Dictionary).get("present", false)):
		line = line.replace(" the new router", " the router")  # the newest one stands in the office now
	return line


func _morning_after() -> bool:
	return _game._guide_step == "keep_on" and Guide.is_morning_after(_state)


func _online_line(key: String, part: String, values: Dictionary = {}) -> String:
	return _lines().online(key, part, values)


func _isp_values() -> Dictionary:
	return _lines().isp_values()


func _customer_name(id: String) -> String:
	return FriendLines.customer_name(_letters, id)


func _lines() -> FriendLines:
	var lines := FriendLines.new(_state, _friend_data, _game._isp, _letters, _game._mail._failed_now())
	var who: String = lines.customer_of(_game._guide_step) if Guide.is_online(_game._guide_step) else ""
	lines.in_full = int(_game._fails.get(who, 0)) >= 2 or (_game._shown_in_full != "" and _game._shown_in_full == "%s/%s" % [_game._guide_step, lines.part_of(_game._guide_step)])
	return lines


## Queue a line. Only the newest waiting line is kept: he does not recite a backlog.
func _friend_say(text: String, delay: float, at_once: bool = false, by_micke: bool = false) -> void:
	if text == "":
		return
	_game._next_line = ""
	if _game._pending_line != "" and _game._pending_at_once and not at_once:
		# Somebody is about to answer the player. That comes first.
		_game._next_line = text
		_game._next_by_micke = by_micke
		return
	_game._pending_line = text
	_game._pending_by_micke = by_micke
	_game._pending_at_once = at_once
	var earliest: float = _now() + delay
	_game._line_ready_at = earliest if at_once else maxf(maxf(earliest, _game._line_ready_at), _game._line_shown_at + 1.6)


## What he says about the step now, with the mail that has come if this is where he tells of it.
func _step_words() -> String:
	var line: String = _step_line(_says_key)
	return line if _says_mail.is_empty() else SiteLines.with_mail(_state, _game._guide_step, "say", line, sender_of(_says_mail))


## The switch can be given one name after another while he waits for his turn. He reads the one that stands there when he speaks.
func _read_the_name_again() -> void:
	if not GuideConsole.owns(_game._guide_step) or _game._pending_line != _game._step_said:
		return
	var line: String = _step_words()
	if _game._explained == _game._step_said:
		_game._explained = line
	_game._step_said = line
	_game._pending_line = line


## In a new game each of the three papers on the screen is explained the first time it is
## there: first what Jocke says, then the step, then the note with what to type in. Whoever
## has a ping through has understood them. True when a slip was put up.
func _show_first_look() -> bool:
	if _now() < _game._look_ready_at or _game._open_sheet != null or _state.is_empty() or bool((_state["jobs"] as Array)[0]):
		return false
	if _game._mode == GarageGame.Mode.WALK and not _player.can_walk:
		return false
	var seen: Dictionary = _firm()["seen"]
	for which: String in ["jocke", "step", "marks", "note"]:
		if seen.has("look_" + which) or (which == "marks" and not GameSettings.guidance):
			continue
		var about: Control = _mark_on_screen() if which == "marks" else _hud.paper(which)
		if about == null or _hud.is_writing() or (which == "note" and _game._pending_line != ""):
			if which == "marks" and _hud.paper("note") != null:
				continue  # not looking at one just now
			return false
		var words: Dictionary = _game._looks[which]
		_player.can_walk = false
		_player.can_look = false
		_game._look_from = _now()
		_hud.hold_speech(true)
		_game._first_look.open(about, str(words["title"]), str(words["text"]), str(_game._looks["go_on"]))
		_game._first_look.set_meta("which", which)
		_sounds.play("paper", -8.0)
		return true
	return false


## A frame round the yellow tags in the room, when they are well inside the view.
func _mark_on_screen() -> Control:
	if _game._mode != GarageGame.Mode.WALK or not _game._marks.is_visible_in_tree():
		return null
	var room: float = _hud.unit()
	var frame: Rect2 = _game._marks.on_screen(_player.camera())
	if not frame.has_area():
		return null
	frame = frame.grow(8.0 * room)
	if not _game.get_viewport().get_visible_rect().grow_individual(-370.0 * room, -90.0 * room, -90.0 * room, -200.0 * room).encloses(frame):
		return null
	_game._mark_frame.position = frame.position
	_game._mark_frame.size = frame.size
	return _game._mark_frame


func _on_look_closed() -> void:
	var held: float = _now() - _game._look_from
	_game._line_ends_at += held
	_game._line_ready_at += held
	_game._look_ready_at = _now() + 0.5
	_hud.hold_speech(false)
	if _game._mode == GarageGame.Mode.WALK:
		_player.can_walk = true
		_player.can_look = true
	_sounds.play("paper", -12.0)
	_host.submit(NoteSeenCommand.new("look_" + str(_game._first_look.get_meta("which"))))


## Something he adds that is not the step, such as a loan. It is said after the step's
## own line has had its time, never instead of it.
func _friend_remark(text: String, about_step: bool = false) -> void:
	if text == "":
		return
	_game._remark = text
	_game._part_remark = text if about_step else ""
	_game._remark_ready_at = _now() + 1.2


func _friend_process() -> void:
	if _now() >= _game._check_again_at:
		_friend_check()
	# Nobody starts a sentence before the evening does, or while the player reads a slip.
	if _game._intro_up or _game._day_busy or _game._lifting or _game._on_phone or _game._first_look.is_open or _night.is_starting():
		return
	# Nor while a paper hides what he says.
	if not _hud.visible:
		return
	# Nor while the log lies open: what he says about a ring stands on the slip beside it. The rest he says when it is closed, unless he is asked.
	var log_sheet: LogSheet = _game._open_sheet as LogSheet
	if log_sheet != null and not (_game._pending_line != "" and _game._pending_at_once):
		_game._line_ready_at = maxf(_game._line_ready_at, _now() + 0.4)
		return
	# Nor while there is something the player has to read, unless he was asked.
	if _hud.shows_kept() and not (_game._pending_line != "" and _game._pending_at_once):
		_game._line_ready_at = maxf(_game._line_ready_at, _now() + 0.4)
		return
	if _show_first_look():
		return
	_note_site_remark()
	if _game._micke_at > 0 and not _micke_talked() and _now() > _game._micke_ready_at and _micke_here() and _game._pending_line == "":
		_micke_next()
	if _game._pending_line == "" and _game._next_line != "":
		_friend_say(_game._next_line, 0.0, false, _game._next_by_micke)
		# What he said first has to be read before the next line takes its place.
		_game._line_ready_at = maxf(_game._line_ready_at, _game._line_ends_at - 1.0)
	if _game._pending_line == "":
		if _game._remark == "" or _game._day_busy or _now() < maxf(_game._remark_ready_at, _game._line_ends_at + 0.4):
			return
		# About what the player has just tried he waits for the sound to stop. Everything else waits for the call.
		var is_about_step: bool = _game._part_remark != "" and _game._part_remark == _game._remark
		if (_game._zeb.is_ringing() or _game._places.outing.is_ringing()) if is_about_step else _is_somebody_calling():
			return
		_game._pending_line = _game._remark
		if GuideSites.owns(_game._guide_step):
			_game._explained = _game._remark
		_game._pending_by_micke = false
		_game._pending_at_once = false
		_game._remark = ""
		_game._line_ready_at = _now()
	# He finishes a sentence before he starts the next, and leaves time to read its end, unless he was asked something.
	if _hud.is_writing() and not _game._pending_at_once:
		_game._line_ready_at = maxf(_game._line_ready_at, _now() + clampf(float(_hud.spoken_text().length()) * 0.022, 1.2, 4.0))
	if _now() < _game._line_ready_at:
		return
	# He lets the server finish starting before he has an opinion on it.
	if not _game._pending_at_once and not _night.is_on() and _now() < _game._server_on_at + ServerBoot.SECONDS + 0.4:
		return
	_read_the_name_again()
	# Long enough to read twice. The step card keeps the instruction after he stops.
	var seconds: float = Hud.reading_time(_game._pending_line)
	_game._speaker = _game._micke if _game._pending_by_micke else _night.jocke()
	_game._voice = "voice_high" if _game._pending_by_micke else "voice_low"
	if log_sheet != null:
		log_sheet.hush()
	_hud.speak(str(_game._micke_words["called"] if _game._pending_by_micke else _friend_data["name"] if _is_beside() else _friend_data["name_on_phone"]), _game._pending_line, seconds)
	var play: PlacePlay = _game._places.play()
	if play != null:
		play.jocke_speaks(seconds)
	else:
		_game._speaker.call("speak", seconds)
	if _game._pending_by_micke:
		if not _micke_talked():
			_game._micke_ready_at = _now() + seconds + 0.5
	elif not _night.is_on() and play == null and _is_beside():
		_sounds.play_at("chair_stand", _game._friend.global_position + Vector3(0, 0.45, 0), -16.0)
	_game._line_shown_at = _now()
	_game._line_ends_at = _now() + seconds
	_game._ambience.hush(seconds + 0.5)
	_game._pending_line = ""


## Is Jocke in the same place as the player? Otherwise he is heard on the phone.
func _is_beside() -> bool:
	return SiteTalk.is_jocke_beside(_state)


## A syllable of the line being written out: the speaker's voice, from where he sits.
func _on_spoke() -> void:
	if _game._places.shop.syllable():
		return
	if _game._places.play() != null:
		_game._places.play().syllable()
		return
	if _game._on_phone or (_night.is_on() and not _game._speaker.visible):
		_sounds.play(_game._voice, -9.0)  # in the phone at the ear
		return
	if _night.is_on():
		_sounds.play_at(_game._voice, _game._speaker.call("mouth") as Vector3, -3.0)
		return
	if _game._speaker != _game._micke and not _is_beside():
		_sounds.play(_game._voice, -9.0)  # he is not in his chair, so he is on the phone
		return
	_sounds.play_at(_game._voice, (_game._micke.call("mouth") as Vector3) if _game._speaker == _game._micke else _game._friend.global_position + Vector3(0, 1.1, 0), -5.0)


func _on_friend_key() -> void:
	if _now() - _game._last_key_sound < 0.09:
		return
	_game._last_key_sound = _now()
	_sounds.play_at("key", _game._monitors["pc2"].global_position, -13.0)
