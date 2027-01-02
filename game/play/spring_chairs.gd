class_name SpringChairs
extends GamePart
## The evening those who have read the note come about it. They wait in Gittan's shop, where it is warm, and their letters lie on the desk. Whoever holds a letter can ask
## the one who wrote it to come in: they bring the chair they sat on, put something on the desk, and are gone when they have left. What they have answered is written on
## their letter by the player. The job is given to the one who sits there, and that no is said to the others too. SpringDesk asks here about everything that is theirs.
## Who sits there is not kept: a game that is loaded finds all of them at Gittan's, and what has been asked is on the letters.

const LETTER := "spring_who_"           ## with who wrote it
const A4 := Vector2(0.210, 0.297)
const PAPERS: Dictionary = {"malin": Color("f0eee6"), "kent_ove": Color("ebe5d3"), "dragan": Color("e6e8e2"), "marita": Color("eee6d2")}
## Where each letter lies, from the middle of the desk: [x, z, how it is turned, how many lie under it]. A strip of the lower ones is always seen.
const LIE: Dictionary = {"malin": [-0.472, -0.022, 0.11, 0], "kent_ove": [-0.334, -0.006, -0.06, 1], "dragan": [-0.192, -0.052, 0.08, 2], "marita": [-0.330, -0.020, -0.05, 0]}
const SITS: Dictionary = {"malin": ClinicPeople.Who.MALIN_SITS, "kent_ove": ClinicPeople.Who.KENT_OVE_SITS, "dragan": ClinicPeople.Who.DRAGAN_SITS, "marita": ClinicPeople.Who.MARITA_SITS}
const STANDS: Dictionary = {"malin": ClinicPeople.Who.MALIN, "kent_ove": ClinicPeople.Who.KENT_OVE, "dragan": ClinicPeople.Who.DRAGAN, "marita": ClinicPeople.Who.MARITA}
## The chair somebody has carried in, what hangs over it, and what is put on the desk, from the middle of the desk: [model, x, over the top, z, how it is turned].
const BRINGS: Dictionary = {
	"malin": {"chair": "school_chair_blue", "coat": "malin_coat", "thing": ["malin_phone", -0.800, 0.0, 0.335, 1.15]},
	"kent_ove": {"chair": "kitchen_chair", "coat": "kent_coat", "thing": ["kent_handset", -0.735, 0.0, 0.340, -0.10]},
	"dragan": {"chair": "waiting_chair_old", "coat": "", "thing": ["dragan_folder", -0.760, 0.0185, 0.170, 1.35]},
	"marita": {"chair": "school_chair", "coat": "marita_coat", "thing": ["marita_diary", -0.790, 0.0185, 0.215, 1.10]},
}
const SEAT := Vector3(-1.16, 0.0, 0.47)         ## at the end of the desk, past its corner
const SEAT_TURNED := 1.10                       ## the way they face: over the corner, to whoever stands behind the desk's chair
const PLAYER_AT := Vector3(-0.17, 0.0, 1.34)    ## and that is there
const APART := 1.15                             ## metres between the player and somebody who comes in to stand
const STAND_AT: PackedStringArray = ["StandMicke", "StandGittanHooks", "StandGittan", "StandJocke", "StandJockeDesk"]

var _desk: SpringDesk
var _play: OfficePlay
var _papers: Dictionary[String, Node3D] = {}
var _written: Dictionary[String, String] = {}   ## what stands on each letter, so that it is drawn again only when something is new
var _sitter: ApplicantView
var _who: String = ""                           ## who sits there
var _brought: Node3D                            ## the chair and all that came with it
var _next: Callable                             ## what comes when the talk is over
var _told: Array[String] = []                   ## those who are still to be told no
var _say_no: Dictionary = {}
var _standing: Dictionary[String, ApplicantView] = {}


func _init(game: GarageGame, desk: SpringDesk, play: OfficePlay) -> void:
	super(game)
	_desk = desk
	_play = play


func build() -> void:
	_game._places.talks.ended.connect(_on_talk_ended)


func enter() -> void:
	_who = ""
	_told.clear()


func leave() -> void:
	_papers.clear()
	_written.clear()
	_standing.clear()
	_sitter = null
	_brought = null
	_who = ""
	_next = Callable()
	_told.clear()


func change() -> void:
	if _desk.its().is_empty():
		return
	for who: String in SITS:
		_show_letter(who)
	_show_hired()


func is_on() -> bool:
	return str(_desk.its().get("stage", "")) == SpringJob.CHAIRS


func owns(who: String) -> bool:
	return SITS.has(who)


func _asked(who: String) -> Array:
	return (_firm()["staff"]["met"] as Dictionary).get(who, []) as Array


func _has_met(who: String) -> bool:
	return (_firm()["staff"]["met"] as Dictionary).has(who)


func _called(who: String) -> String:
	return str(Staff.info(who)["called"])


## "Malin", "Malin and Dragan": whoever is at Gittan's.
static func names(who: Array) -> String:
	return GuideAuction._together(who.map(func(one: String) -> String: return str(Staff.info(one)["called"])))


# ---------------------------------------------------------------------------
# Their letters

func _show_letter(who: String) -> void:
	var there: bool = is_on() and (_desk.its()["applicants"] as Array).has(who)
	if there and not _papers.has(who):
		_lay_down(who)
	if not _papers.has(who):
		return
	_papers[who].visible = there
	(_papers[who].get_node("Use") as Interactable).enabled = there
	if there:
		_write(who)


func _lay_down(who: String) -> void:
	var place := Node3D.new()
	place.name = "From_" + who
	_play.room.get_node("Desk").add_child(place)
	place.transform = SpringDesk._on_desk(LIE[who])
	place.position.y += 0.0022 * float(LIE[who][3])
	_papers[who] = place
	var letter := DrawnPaper.make(A4, SpringLetters.from(who, _words_of(who), PAPERS[who]), null, true, PAPERS[who])
	letter.name = "Paper"
	place.add_child(letter)
	letter.transform = home(who)
	letter.fold = rest_of(who)
	_written[who] = JSON.stringify(_asked(who))
	# What is seen of it past the one on top of it.
	var narrow: float = 0.135 if not int(LIE[who][3]) == 2 and who != "marita" else A4.x
	_desk._add_spot(place, LETTER + who, AABB(Vector3(-A4.x * 0.5, -0.004, -A4.y * 0.5), Vector3(narrow, 0.024, A4.y)))
	_desk.hold_letter(who, place, letter)


## A mail has been printed and never folded. The others have come in envelopes.
static func rest_of(who: String) -> float:
	return 0.0 if who == "malin" else 0.045


static func home(_who_wrote: String) -> Transform3D:
	return Transform3D(SpringDesk.LYING, Vector3(0, 0.0012, 0))


func _words_of(who: String) -> Dictionary:
	var them: Dictionary = SpringJob.person(who)
	var answers: Array = _asked(who).map(func(id: String) -> String: return str(them["questions"][id]["answer"]))
	return {"lines": them["letter"], "name": them["name"], "to": str(_firm()["name"]), "answers": answers, "date": _written_on(who)}


## The evening before, for the one who wrote at night. The letters needed a day or two to come.
func _written_on(who: String) -> String:
	var day: int = int(_desk.its()["chairs_day"])
	for i: int in {"malin": 1, "dragan": 2, "marita": 1}.get(who, 3):
		day = GameDate.working_day_before(day)
	return str(GameDate.of(day)["text"])


func _write(who: String) -> void:
	var now: String = JSON.stringify(_asked(who))
	if now == _written[who]:
		return
	_written[who] = now
	var letter: DrawnPaper = _papers[who].get_node("Paper") as DrawnPaper
	(letter.face as SpringDrawing).words = _words_of(who)
	letter.draw_again()


# ---------------------------------------------------------------------------
# While one of them is read

## The words at the foot of the view, as Hud.set_prompt() takes them.
func foot(who: String) -> Array:
	if not is_on() or _sitter != null:
		return [_desk._say("lay_back"), true, ""]
	return [_desk._say("ask_in_again" if _has_met(who) else "ask_in", {"who": _called(who)}), true, _desk._say("lay_down")]


## The left button with a letter in the hands.
func click(who: String) -> void:
	if is_on() and _sitter == null:
		_desk.after_that(_ask_in.bind(who))
	_desk.put_back()


func _ask_in(who: String) -> void:
	if not is_on() or _sitter != null or _game._day_busy:
		return
	await _game._evenings._behind_a_card(_desk._say("comes_in_again" if _has_met(who) else "comes_in", {"who": _called(who)}), 1.5, ["glass_door_open", "glass_door_shut"], func() -> void:
		if _play.room != null:
			_seat(who)
			_player.global_position = _desk_to_world(PLAYER_AT))
	if _sitter == null or not is_instance_valid(_sitter):
		return
	_talk(who)


func _desk_to_world(at: Vector3) -> Vector3:
	return (_play.room.get_node("Desk") as Node3D).global_transform * at


func _talk(who: String) -> void:
	var reply: Dictionary = _host.submit(TalkCommand.new(who))
	var lines: Array = SpringTalk.lines(_state, who, str(reply.get("topic", "before")))
	if not _has_met(who):
		_host.submit(MeetCommand.new(who))
	_game._places.talks.begin_lines("chair_" + who, _sitter, str(Staff.info(who)["name"]), who, lines, _choices.bind(who))


## What can be asked, two of them, and the job.
func _choices(who: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_on():
		return out
	var all: Dictionary = SpringJob.person(who)["questions"]
	for id: String in (_firm()["staff"]["questions"] as Dictionary).get(who, []) as Array:
		out.append({"id": id, "text": str(all[id]["say"]), "command": SayCommand.new(who, id).to_dict()})
	out.append({"id": "job", "text": _desk._say("job"), "then": func() -> void: _next = _offer.bind(who)})
	return out


## Said once more, so that nobody is employed by a slip of the hand.
func _offer(who: String) -> void:
	var words: Dictionary = _desk._words["sure"]
	_game._places.talks.begin_lines("chair_" + who, _sitter, str(Staff.info(who)["name"]), who, [str(words[who])], func() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		if is_on():
			out.append({"id": "yes", "text": _desk._say("job_yes"), "command": HireCommand.new(who).to_dict()})
			out.append({"id": "wait", "text": _desk._say("job_wait"), "then": func() -> void: _next = _talk.bind(who)})
		return out)


## What the button says that ends a talk with one of them.
func leave_word(id: String) -> String:
	if not id.begins_with("chair_"):
		return ""
	if is_on():
		return _desk._say("answer_tonight")
	var others: Dictionary = _game._places.talks.answer.get("others", {})
	return "" if others.is_empty() else _desk._say("tell_others", {"who": names(others.keys())})


func _on_talk_ended(id: String) -> void:
	if not _play.is_here():
		return
	if id.begins_with("told_"):
		_tell_next()
		return
	if not id.begins_with("chair_"):
		return
	if _next.is_valid():
		var next: Callable = _next
		_next = Callable()
		next.call_deferred()
		return
	if is_on():
		await _game._evenings._behind_a_card("", 0.4, ["glass_door_open", "glass_door_shut"], _stand_up)
		return
	# It is said to the others too, to their faces.
	_game._save()
	tell(_game._places.talks.answer.get("others", {}) as Dictionary)


# ---------------------------------------------------------------------------
# On the chair

func _seat(who: String) -> void:
	_stand_up()
	var its: Dictionary = BRINGS[who]
	var desk: Node3D = _play.room.get_node("Desk") as Node3D
	_who = who
	_brought = Node3D.new()
	_brought.name = "Visitor"
	desk.add_child(_brought)
	var seat := Node3D.new()
	seat.name = "Seat"
	seat.transform = Transform3D(Basis(Vector3.UP, SEAT_TURNED), SEAT)
	_brought.add_child(seat)
	for model: String in [its["chair"], its["coat"]] as Array[String]:
		if model != "":
			seat.add_child((load("res://assets/models/%s.glb" % model) as PackedScene).instantiate())
	var on_top: Array = its["thing"]
	var thing: Node3D = (load("res://assets/models/%s.glb" % on_top[0]) as PackedScene).instantiate() as Node3D
	thing.transform = Transform3D(Basis(Vector3.UP, float(on_top[4])), Vector3(float(on_top[1]), SpringDesk.DESK_TOP + float(on_top[2]), float(on_top[3])))
	_brought.add_child(thing)
	_sitter = ApplicantView.new()
	_sitter.who = SITS[who]
	_sitter.name = "Sitter"
	_sitter.player = _player.camera()
	seat.add_child(_sitter)
	CableMath.look_round(_brought)


## The chair is carried out again by whoever sat on it.
func _stand_up() -> void:
	if _play.people.has(_who):
		_play._gone(_who)
	if is_instance_valid(_brought):
		_brought.queue_free()
	_brought = null
	_sitter = null
	_who = ""


## Whoever got the job stays until the player goes home, and can be spoken to.
func _show_hired() -> void:
	var here: Array[String] = SpringTalk.in_the_chairs(_state)
	if is_on() or here.is_empty():
		if not is_on() and _sitter != null and not _game._places.talks.is_on():
			_stand_up()
		return
	if _sitter == null:
		_seat(here[0])
	if not _play.people.has(_who):
		_play.add_person(_who, _sitter, str(Staff.info(_who)["name"]))
		_play.make_solid(_who, 0.36)


# ---------------------------------------------------------------------------
# Those who did not get it

## They come in and stand there, and each says something. `others` is what the host's reply has: {who: line}.
func tell(others: Dictionary) -> void:
	if others.is_empty() or _play.room == null:
		_is_told()
		return
	_say_no = others
	_told.assign(others.keys())
	await _game._evenings._behind_a_card(_desk._say("ask_them_in", {"who": names(others.keys())}), 1.3, ["glass_door_open", "glass_door_shut"], _stand_there)
	_tell_next()


## Where nobody else is, and never where the player stands.
func _stand_there() -> void:
	if _play.room == null:
		return
	if _sitter != null and not SpringTalk.in_the_chairs(_state).has(_who):
		_stand_up()
	var free: Array[Transform3D] = []
	for place_name: String in STAND_AT:
		var at: Transform3D = (_play.room as OfficeRoom).place_of(place_name)
		var is_taken: bool = _sitter != null and at.origin.distance_to(_sitter.global_position) < APART
		if not is_taken and Vector2(at.origin.x - _player.global_position.x, at.origin.z - _player.global_position.z).length() > APART:
			free.append(at)
	for who: String in _told:
		if free.is_empty():
			break
		var node := ApplicantView.new()
		node.who = STANDS[who]
		node.name = "Standing_" + who
		node.player = _player.camera()
		var at: Transform3D = free.pop_front()
		var to: Vector3 = _player.global_position - at.origin
		node.transform = Transform3D(Basis(Vector3.UP, atan2(to.x, to.z)), at.origin)
		_play.room.add_child(node)
		_standing[who] = node


func _tell_next() -> void:
	if _told.is_empty():
		if not _standing.is_empty():
			await _game._evenings._behind_a_card("", 0.4, ["glass_door_open", "glass_door_shut"], func() -> void:
				for node: ApplicantView in _standing.values():
					if is_instance_valid(node):
						node.queue_free()
				_standing.clear())
		_is_told()
		return
	var who: String = _told.pop_front()
	_game._places.talks.begin_lines.call_deferred("told_" + who, _standing.get(who), str(Staff.info(who)["name"]), who, [str(_say_no[who])], func() -> Array[Dictionary]: return [])


## What comes of it, once everybody has been told.
func _is_told() -> void:
	_say_no = {}
	var its: Dictionary = _desk.its()
	if str(its["stage"]) == SpringJob.NOTE:
		_hud.say(_desk._say("nobody_yet", {"chairs_date": its["dates"]["chairs"]}), 7.0)
	elif str(its["hired"]) == SpringJob.NOBODY:
		_hud.say(_desk._say("myself"), 6.0)
	_game._steps._refresh_guide()


## There is an evening left for one more: as SpringDays.can_marita_come().
func can_wait() -> bool:
	var its: Dictionary = _desk.its()
	return is_on() and int(its["turn"]) == 1 and GameDate.add_working_days(int(_firm()["day"]), int(SpringJob.value("marita_after"))) < int(its["visit_day"])


## "None of them, and the note hangs where it is."
func nobody() -> Dictionary:
	var reply: Dictionary = _host.submit(HireCommand.new(SpringJob.NOBODY))
	if bool(reply["ok"]):
		_game._save()
	return reply


# ---------------------------------------------------------------------------
# What can be clicked, and the card

func prompt(target: Interactable, free_hands: String) -> Array:
	if target.target.begins_with(LETTER):
		return [_desk._say("letter_of", {"who": _called(target.target.trim_prefix(LETTER))}), free_hands == "", free_hands]
	return []


func mark(target: Dictionary) -> Dictionary:
	if not is_on() or str(target["kind"]) != "person" or not owns(str(target["who"])) or _sitter != null:
		return {}
	var left: Array = (_desk.its()["applicants"] as Array).filter(func(who: String) -> bool: return not _has_met(who))
	if left.is_empty() or not _papers.has(left[0]):
		return {}
	# All of them lie together, so there is one tag for them.
	return {"text": _desk._say("mark_who" if left.size() > 1 else "mark_who_one"), "at": _papers[left[0]].global_position + Vector3(0, 0.07, 0), "around": _game._steps._around(_papers[left[0]]), "kind": "thing",
			"targets": left.map(func(who: String) -> String: return LETTER + who)}


func step_where(step: String) -> String:
	if step != "spring_meet" or not is_on():
		return ""
	var met: Array = (_desk.its()["applicants"] as Array).filter(func(who: String) -> bool: return _has_met(who))
	if (_desk.its()["applicants"] as Array).size() == 1:
		return _desk._say("meet_one" if met.is_empty() else "meet_one_met")
	return _desk._say("meet_first" if met.is_empty() else "meet_more")
