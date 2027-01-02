class_name Conversation
extends GamePart
## Talking to somebody, on the phone or face to face. What they say and what the player can answer
## comes from PlaceTalk, and every answer is a command. This shows it, turns the player to whoever talks and
## gives them their voice.

const TURN_SECONDS := 0.45
const TALK_PITCH := deg_to_rad(25.0)   ## as far up or down as one looks at somebody, however close they are
const BELOW_A_FACE := 0.30             ## metres: the eyes rest on the hands of somebody who sits right in front
const WAIT_SECONDS := 1.6         ## of dark, while they are away to look at it
const WALK_SECONDS := 2.2         ## as long as it takes to read where he went, after his steps have gone
const WALK_STEPS := 3

signal begun(who: String)
signal ended(who: String)

var sheet: TalkSheet
var who: String = ""             ## who is being talked to: "birgitta", or PlaceTalk.PHONE
var _person: Node3D              ## where they are, or null on the phone
var _name: String = ""
var _voice: String = ""          ## whose voice it is: on the phone that is not the name of the topic
var _choices: Array[Dictionary] = []
var _trace: Dictionary = {}      ## the way what they tried went, for Why
var _over: bool = false          ## the call has been ended by what was said
var _goodbye: bool = false       ## there is a goodbye to say, or the other one hangs up, so leaving before that is cutting somebody off
var _leave: String = ""          ## what the button that ends it says on the phone, when it is not hanging up
var _own: Callable               ## gives the lines there are now, when they are not PlaceTalk's: see begin_lines()
var _phone: bool = false         ## on a telephone, whoever it is
var answer: Dictionary = {}      ## what the host said to the line that was chosen last


func build() -> void:
	sheet = TalkSheet.new()
	sheet.line_chosen.connect(_on_line)
	sheet.spoke.connect(_on_spoke)
	sheet.why_requested.connect(_on_why)
	sheet.closed.connect(_on_closed)
	_game._places.add_sheet(sheet)


func is_on() -> bool:
	return who != ""


## Somebody who stands or sits in the room. False when they do not want to talk now.
func begin(person_id: String, person: Node3D, person_name: String) -> bool:
	if is_on():
		return false
	var reply: Dictionary = _host.submit(TalkCommand.new(person_id))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return false
	_start(person_id, person, person_name, person_id)
	var care: Dictionary = CareLines.opening(_state, person_id, str(reply["topic"]))
	_show(PlaceTalk.lines(_state, person_id, str(reply["topic"])) if care.is_empty() else care["lines"] as Array, "")
	if not care.is_empty():
		_note_heard(person_id, str(care["topic"]))
	return true


func _note_heard(person_id: String, topic: String) -> void:
	if not CareLines.has_heard(_state, person_id, topic):
		_host.submit(NoteSeenCommand.new(CareLines.heard_key(person_id, topic)))


## Somebody at the other end of a telephone that the player picks up: Stellan in the reception, or Micke, who is rung.
func begin_far(person_id: String, called: String, where: Vector3 = Vector3.INF) -> void:
	_start(person_id, null, called, person_id)
	_phone = true
	_show(CareLines.call_opening(_state, person_id), "")
	_note_heard(person_id, "opening")
	if where != Vector3.INF:
		_turn_to(where)


## Somebody whose lines are not PlaceTalk's: at the school, about the note in the window, or a customer on a paper on the hooks. `choices`
## gives what can be said now, [{"id", "text", "command"}], and the reply to each command has their answer as "text".
## "after" gives more lines to say after it, and "then" is done instead of a command. "ends" is what is answered to a goodbye: then it is
## over, and nothing is asked of the host. On the phone `with_goodbye` says that somebody is cut off by whoever leaves before the end.
## `person` is null on the phone.
func begin_lines(person_id: String, person: Node3D, person_name: String, voice: String, opening: Array, choices: Callable, with_goodbye: bool = false, leave: String = "") -> bool:
	if is_on():
		return false
	_start(person_id, person, person_name, voice)
	_own = choices
	_goodbye = with_goodbye
	_leave = leave
	_phone = person == null
	_show(opening, "")
	return true


## The phone was picked up. `voice` is whose voice it is.
func begin_call(caller: String, voice: String, opening: Array) -> void:
	_start(PlaceTalk.PHONE, null, caller, voice)
	_show(opening, "")


func _start(person_id: String, person: Node3D, person_name: String, voice: String) -> void:
	who = person_id
	_person = person
	_name = person_name
	_voice = voice
	_trace = {}
	_over = false
	_own = Callable()
	_goodbye = false
	_leave = ""
	_phone = person_id == PlaceTalk.PHONE
	if person != null:
		if person.has_method("look_at_player"):
			person.call("look_at_player", true)
		if person.has_method("sits_near") and bool(person.call("sits_near")):     # so near and so low that the sheet with the words would hide all but the face
			_turn_to(_mouth() + Vector3.DOWN * BELOW_A_FACE)
		else:
			_turn_to(_mouth(), TALK_PITCH)
	begun.emit(who)


func _show(lines: Array, you: String) -> void:
	_choices = [] as Array[Dictionary] if _over else (_own.call() if _own.is_valid() else PlaceTalk.choices(_state, who))
	if _person != null and _person.has_method("say_started") and not lines.is_empty():
		if _person.has_method("goes_with"):
			_person.call("goes_with", lines)
		_person.call("say_started")
	sheet.show_talk({"who": _name, "lines": lines, "choices": _choices, "you": you, "phone": _phone, "early": _goodbye and not _choices.is_empty(), "why": not _trace.is_empty(),
			"leave": _leave if _phone or _game._places.play() == null else _game._places.play().leave_word(who)})


func _on_line(id: String) -> void:
	var chosen: Dictionary = {}
	for choice: Dictionary in _choices:
		if str(choice["id"]) == id:
			chosen = choice
	if chosen.is_empty():
		return
	if chosen.has("then"):  # it is said on another page
		(chosen["then"] as Callable).call()
		sheet.close_sheet()
		return
	if chosen.has("ends"):  # goodbye has been said, and nothing is decided by it
		_over = true
		_show(chosen["ends"] as Array, str(chosen["text"]))
		return
	var talking_to: String = who
	var reply: Dictionary = _host.submit(NetCommand.from_dict(chosen["command"] as Dictionary))
	if who != talking_to:
		return  # it was over before the answer came
	answer = reply
	var is_rolf_off: bool = who == MillWork.ROLF and id == "finished"
	if not bool(reply["ok"]):
		if is_rolf_off and (reply.get("things", []) as Array).has(MillWork.ORDERS) and not (reply["things"] as Array).has(MillWork.INTERNET):
			await _let_it_pass("walks_short")
			if who != talking_to:
				return
		_keep_trace(reply.get("connect", {}) as Dictionary)
		sheet.show_result(reply)
		return
	_trace = {}
	if int(reply.get("waited", 0)) > 0:
		await _let_it_pass("walks" if is_rolf_off else "")
		if who != talking_to:
			return
	var lines: Array = []
	if _own.is_valid() and not reply.get("text", "") is Array:
		lines = Array(str(reply.get("text", "")).split("\n", false))
		if chosen.has("after"):
			lines.append_array((chosen["after"] as Callable).call() as Array)
	elif reply.has("said"):
		_keep_trace(_telling_try(reply["tries"] as Array))
		if bool(reply.get("same", false)):
			lines.append(SiteTalk.words(who + "/evening_3/same_as_before"))
		lines.append_array(reply["said"] as Array)
	elif reply.has("text") and reply["text"] is Array:
		# The evenings of the clinic's autumn answer with the words themselves.
		_keep_trace(reply.get("connect", {}) as Dictionary)
		if str(reply.get("tried", "")) in ["in", "in_first_time"]:
			_trace = {}
		_over = bool(reply.get("ends", false))
		lines = reply["text"]
	elif who == PlaceTalk.PHONE:
		_over = bool(reply.get("ends", false))
		lines = PlaceTalk.lines(_state, who, "say/" + id)
	else:
		lines = PlaceTalk.lines(_state, who, str(reply.get("topic", "")))
		if lines.is_empty():  # there is nothing to say to that, and so it is over
			sheet.close_sheet()
			return
	_show(lines, str(chosen["text"]))


## They go and look for a while, and it is dark meanwhile. The page is put aside so that nothing can be said in the dark.
## `words` is the line of Rolf's that says where he went.
func _let_it_pass(words: String) -> void:
	sheet.visible = false
	if words == "":
		await _game._evenings._behind_a_card("", WAIT_SECONDS, [], func() -> void: return)
	else:
		var steps: Array = []
		steps.resize(WALK_STEPS)
		steps.fill(_game._places.play().call("yard_sound"))
		await _game._evenings._behind_a_card(SiteTalk.words("rolf/mill/" + words), WALK_SECONDS, steps, func() -> void: return)
	sheet.visible = true
	_player.can_walk = false
	_player.can_look = false


## Of what somebody tried, the one worth looking at: what got through and should not have, or what should have.
func _telling_try(tries: Array) -> Dictionary:
	for one: Dictionary in tries:
		if str(one["thing"]) != "guest_out":
			return one
	for one: Dictionary in tries:
		if str(one["code"]) != "OK":
			return one
	return {}


func _keep_trace(way: Dictionary) -> void:
	_trace = way
	if not way.is_empty():
		_game._last_ping = way
		_game._traces._note_trace(str(way.get("from", "")))


func _on_why() -> void:
	# Whoever has seen where Stellan's try stops is told what to do about it, and not to press Why again.
	if who == CareLines.STELLAN and GuideCare.step(_state) == "xray_no_way_back":
		_host.submit(NoteSeenCommand.new(GuideCare.WHY_READ))
	_game._last_ping = _trace
	_game._desk._open_trace()


func _on_spoke(_who: String) -> void:
	if _voice == "":
		return  # nobody talks
	if _phone:
		_sounds.play(PlaceMix.voice_of(_voice, true), PlaceMix.PHONE_DB)
		return
	var play: PlacePlay = _game._places.play()
	if play != null and play.mix != null:
		play.mix.say(_voice, _mouth())


func _mouth() -> Vector3:
	if _person != null and _person.has_method("mouth"):
		return _person.call("mouth") as Vector3
	return _person.global_position + Vector3(0, 1.2, 0) if _person != null else _player.camera().global_position


## The hands stop when the sentence is written out.
func process() -> void:
	if is_on() and _person != null and not sheet.is_writing() and _person.has_method("is_talking") and bool(_person.call("is_talking")) and _person.has_method("say_ended"):
		_person.call("say_ended")


func _on_closed() -> void:
	if who == "":
		return
	var was: String = who
	if is_instance_valid(_person):
		if _person.has_method("say_ended"):
			_person.call("say_ended")
		if _person.has_method("look_at_player"):
			_person.call("look_at_player", false)
	who = ""
	_person = null
	_choices = []
	_own = Callable()
	ended.emit(was)


## How far up or down one looks at a place. Whoever stands right in front of somebody shorter looks over their head rather than down at
## their shoulders: `most` is as far as the head goes.
static func pitch_to(to: Vector3, most: float) -> float:
	return clampf(atan2(to.y, Vector2(to.x, to.z).length()) - 0.10, -most, most)


## The eyes go to whoever is talking, as they do by themselves.
func _turn_to(there: Vector3, most: float = PI / 2.0) -> void:
	var to: Vector3 = there - _player.camera().global_position
	var from := Vector2(float(_player.get("_yaw")), float(_player.get("_pitch")))
	var wanted := Vector2(from.x + wrapf(atan2(-to.x, -to.z) - from.x, -PI, PI), pitch_to(to, most))
	var turn: Tween = _game.create_tween()
	turn.tween_method(func(at: Vector2) -> void:
		_player.set("_yaw", at.x)
		_player.set("_pitch", at.y), from, wanted, TURN_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
