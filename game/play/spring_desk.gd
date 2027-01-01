class_name SpringDesk
extends GamePart
## January in our own office: the two letters on the desk, which are opened and read with the hands, and the note for the window. OfficePlay asks here first, as it asks
## LampPlay. Before the evening the letters come nothing of it is seen. Everything is worked out from the state, so that a game that is loaded looks the same.
## It shows, and sends commands.

const LETTER := "spring_letter_"        ## with whose it is, as GuideSpring.targets() names them
const NOTE := "spring_note"
const GLASS := "spring_glass"
const DESK_TOP := 0.7374
const LYING := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))      ## its face up, and its top away from the chair
const A4 := Vector2(0.210, 0.297)
const A5 := Vector2(0.148, 0.210)
## Where each of them lies, from the middle of the desk: [x, z, how it is turned]. Nobody lays two envelopes down in line. The smaller one is clear of the computer and of the lead
## of the mouse. tests/test_papers_lie.gd holds every paper here to what it lies on.
const ENVELOPES: Dictionary = {"homes": [0.855, 0.292, 0.13], "shop": [0.556, 0.045, -0.24]}
const SIZES: Dictionary = {"homes": Vector2(0.229, 0.162), "shop": Vector2(0.162, 0.114), "march": Vector2(0.162, 0.114), "street": Vector2(0.162, 0.114)}
const COLOURS: Dictionary = {"homes": Color("e8e4d9"), "shop": Color("d9c8a2")}
const PAPERS: Dictionary = {"homes": Color("eeebe1"), "shop": Color("ece2c8")}
const NOTE_ON_DESK := [-0.283, 0.052, -0.10]
const NOTE_COLOUR := Color("ece7d6")
## On the inside of the pane, with the writing towards the pavement. The glass begins at 3.597, a hand deeper than the wall.
const ON_GLASS := Transform3D(Basis(Vector3(0, 0, 1), 0.035), Vector3(-0.98, 1.36, 3.594))
const SPRINGS := 0.955                  ## a letter that has been unfolded never lies quite flat again
const TURN := 0.34                      ## seconds
const FLAP := 0.30
const SLIDE := 0.46
const UNFOLD := 0.36

const OUTSIDE := "outside"
const OPENING := "opening"
const READING := "reading"
const TO_HANG := "to_hang"

var hand: PaperHand
var note_sheet: SpringNoteSheet
var chairs: SpringChairs                ## those who have come about the note, and what they wrote
var _play: OfficePlay
var _words: Dictionary = {}
var _places: Dictionary[String, Node3D] = {}       ## one on the desk for each letter: it holds the envelope, the letter and what is clicked
var _envelopes: Dictionary[String, EnvelopeView] = {}
var _read_papers: Dictionary[String, DrawnPaper] = {}
var _others: Dictionary = {}            ## papers of MarchPlay's: [where it goes back to, how flat it lies there, what putting it back is called]
var _note: DrawnPaper
var _note_place: Node3D
var _note_says: String = ""
var _glass: Interactable
var _held: String = ""                  ## "homes", "shop" or NOTE
var _doing: String = ""
var _out: float = 0.0                   ## how far a letter has come out of its envelope
var _tween: Tween
var _after: Callable                    ## what comes when the paper has been laid down


func _init(game: GarageGame, play: OfficePlay) -> void:
	super(game)
	_play = play
	_words = GarageGame._read_data("res://data/place_prompts.json")["spring"]


func build() -> void:
	note_sheet = SpringNoteSheet.new()
	note_sheet.chosen.connect(_on_note)
	_game._places.add_sheet(note_sheet)
	chairs = SpringChairs.new(_game, self, _play)
	chairs.build()


func its() -> Dictionary:
	return GuideSpring.of(_state)


func _stage() -> String:
	return str(its().get("stage", SpringJob.NONE))


func _has_come_to(stage: String) -> bool:
	return SpringJob.STAGES.find(_stage()) >= SpringJob.STAGES.find(stage)


func _say(key: String, values: Dictionary = {}) -> String:
	return str(_words[key]).format(values)


# ---------------------------------------------------------------------------
# Coming and going

func enter() -> void:
	hand = PaperHand.new()
	hand.name = "PaperHand"
	_play.room.add_child(hand)
	hand.setup(_player.camera())
	hand.put_down.connect(_on_put_down)
	_held = ""
	_doing = ""
	_after = Callable()
	chairs.enter()


func leave() -> void:
	if _tween != null:
		_tween.kill()
	_tween = null
	if _held != "":
		_player.carrying = false
	_held = ""
	_doing = ""
	hand = null
	_places.clear()
	_envelopes.clear()
	_read_papers.clear()
	_others.clear()
	_note = null
	_note_place = null
	_note_says = ""
	_glass = null
	_after = Callable()
	chairs.leave()
	_game._places.price.leave()


func change() -> void:
	if its().is_empty() or not _play.room.has_node("Desk"):
		return
	for which: String in SpringJob.BOTH:
		_show_letter(which)
	_show_note()
	chairs.change()
	_game._places.price.show_on(_play.room.get_node("Desk") as Node3D)


## They lie there until whoever wrote them has had an answer that ends it.
func _lies_there(which: String) -> bool:
	if _is_later(which):
		return str(its()["other"]["answer"]) == ""
	if which == "homes":
		return _has_come_to(SpringJob.LETTERS) and not _has_come_to(SpringJob.SHOP)
	return _has_come_to(SpringJob.LETTERS) and not _has_come_to(SpringJob.OVER)


## The letter that comes some weeks after the winter: see OtherOne.
func _is_later(which: String) -> bool:
	return its().has("other") and str(its()["other"]["who"]) == which


func _is_read(which: String) -> bool:
	return bool(its()["other"]["read"]) if _is_later(which) else bool(its()["letters"][which]["read"])


static func _on_desk(at: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(at[2])), Vector3(float(at[0]), DESK_TOP, float(at[1])))


func _show_letter(which: String) -> void:
	var there: bool = _lies_there(which)
	if _places.has(which) and bool(_places[which].get_meta("later")) != _is_later(which) and _held != which:
		_places[which].queue_free()      # the one from the winter, in a room that nobody has left since
		_places.erase(which)
		_envelopes.erase(which)
		_read_papers.erase(which)
	if there and not _places.has(which):
		_lay_down(which)
	if not _places.has(which):
		return
	_places[which].visible = there
	(_places[which].get_node("Use") as Interactable).enabled = there
	if there and _is_read(which) and not _read_papers.has(which):
		_write_letter(which)


func _lay_down(which: String) -> void:
	var place := Node3D.new()
	place.name = "Letter_" + which
	place.set_meta("later", _is_later(which))
	_play.room.get_node("Desk").add_child(place)
	place.transform = _on_desk(ENVELOPES[which])
	_places[which] = place
	var size: Vector2 = SIZES[which]
	var mm: Vector2 = SpringDrawing.C5 if which == "homes" else SpringDrawing.C6
	var words: Dictionary = {"to": str(_firm()["name"]), "posted": _posted(which)}
	var envelope := EnvelopeView.make(size, SpringDrawing.make(which + "_front", mm, words, COLOURS[which]), SpringDrawing.make(which + "_back", mm, words, COLOURS[which]), COLOURS[which])
	place.add_child(envelope)
	envelope.transform = _envelope_home()
	_envelopes[which] = envelope
	_play.room.get_node("Desk").set_meta("spring", true)
	_add_spot(place, LETTER + which, AABB(Vector3(-size.x * 0.5, -0.005, -size.y * 0.5), Vector3(size.x, 0.03, size.y)))


## The day it was posted: three working days before it lay here.
func _posted(which: String) -> String:
	var day: int = int(its()["other"]["day"] if _is_later(which) else its()["letters_day"])
	for i: int in 3 if which == "homes" else 2:
		day = GameDate.working_day_before(day)
	var date: Dictionary = GameDate.of(day)
	return "%d.%d.%02d" % [int(date["day"]), int(date["month"]), int(date["year"]) % 100]


func _add_spot(on: Node3D, target: String, box: AABB, reach: float = 2.0) -> Interactable:
	var spot := Interactable.new()
	spot.name = "Use"
	spot.kind = "thing"
	spot.target = target
	spot.radius = 0.055
	spot.reach = reach
	spot.priority = 0
	on.add_child(spot)
	spot.position = box.get_center()
	spot.rest_box = AABB(box.position - box.get_center(), box.size)
	return spot


func _envelope_home() -> Transform3D:
	return Transform3D(LYING, Vector3(0, 0.0024, 0))


## Folded, on its envelope, and a little askew on it.
func _letter_home(which: String) -> Transform3D:
	if _others.has(which):
		return _others[which][0]
	var size: Vector2 = A4 if which == "homes" else A5
	return Transform3D(Basis(Vector3.UP, -0.07 if which == "homes" else 0.05) * LYING, Vector3(0.004, 0.0085, size.y * 0.25))


func _write_letter(which: String) -> void:
	var size: Vector2 = A4 if which == "homes" else A5
	var mm: Vector2 = SpringDrawing.A4 if which == "homes" else SpringDrawing.A5
	var words: Dictionary = {"lines": (its()["other"]["letter"] if _is_later(which) else its()["letter"][which])["lines"], "date": _letter_date(which)}
	var back: Control = SpringDrawing.make("shop_form", mm, {}, PAPERS[which]) if which == "shop" else null
	var letter := DrawnPaper.make(size, SpringDrawing.make(which + "_letter", mm, words, PAPERS[which]), back, true, PAPERS[which])
	letter.name = "Paper"
	_places[which].add_child(letter)
	letter.transform = _letter_home(which)
	letter.fold = SPRINGS
	letter.visible = _held != which      # it is still in its envelope
	_read_papers[which] = letter


func _letter_date(which: String) -> String:
	var day: int = int(its()["other"]["day"] if _is_later(which) else its()["letters_day"])
	for i: int in 3 if which == "homes" else 2:
		day = GameDate.working_day_before(day)
	return str(GameDate.of(day)["text"])


# ---------------------------------------------------------------------------
# The note

func _note_is_up() -> bool:
	return str(its()["note"]) == SpringJob.UP and _stage() in [SpringJob.LETTERS, SpringJob.NOTE, SpringJob.CHAIRS]


func _show_note() -> void:
	var on_desk: bool = bool(its().get("can_hang", false)) and str(its()["note"]) == ""
	var there: bool = on_desk or _note_is_up()
	if _held == NOTE and not there:
		hand.drop()
		_on_put_down()
	if there and _note == null:
		_note_place = Node3D.new()
		_note_place.name = "SpringNote"
		_play.room.add_child(_note_place)
		_note_says = str(its()["note_text"])
		var face: Control = SpringDrawing.make("note", SpringDrawing.A5, {"text": _note_says}, NOTE_COLOUR)
		var through: Control = SpringDrawing.make("note_through", SpringDrawing.A5, {"text": _note_says}, NOTE_COLOUR)
		_note = DrawnPaper.make(A5, face, through, false, NOTE_COLOUR)
		_note.name = "Paper"
		_note_place.add_child(_note)
		_add_spot(_note_place, NOTE, AABB(Vector3(-A5.x * 0.5, -0.005, -A5.y * 0.5), Vector3(A5.x, 0.02, A5.y)), 2.3)
	if _note == null:
		return
	if _note_says != str(its()["note_text"]):
		_note_says = str(its()["note_text"])
		for drawing: Control in [_note.face, _note.reverse]:
			(drawing as SpringDrawing).words = {"text": _note_says}
		_note.draw_again()
	_note_place.visible = there
	var spot: Interactable = _note_place.get_node("Use") as Interactable
	spot.enabled = there and _held != NOTE
	if not there or _held == NOTE:
		return
	if _note_is_up():
		_note_place.transform = ON_GLASS
		_note.transform = Transform3D.IDENTITY
		spot.position = Vector3.ZERO
		spot.rest_box = AABB(Vector3(-A5.x * 0.5, -A5.y * 0.5, -0.02), Vector3(A5.x, A5.y, 0.04))
	else:
		_note_place.transform = (_play.room.get_node("Desk") as Node3D).transform * _on_desk(NOTE_ON_DESK)
		_note.transform = Transform3D(LYING, Vector3(0, 0.0012, 0))


func _open_note() -> void:
	note_sheet.show_note(its(), _firm()["staff"]["costs"] as Dictionary, _note_is_up(), chairs.can_wait())
	_game._desk._show_sheet(note_sheet)


func _on_note(what: String) -> void:
	if what == "hang":
		_game._desk._close_sheet()
		_take_note()
		return
	var reply: Dictionary = chairs.nobody() if what == "nobody" else _host.submit(SkipNoteCommand.new())
	if not bool(reply["ok"]):
		note_sheet.show_result(reply)
		return
	if what != "nobody":
		_sounds.play("paper_tear", -7.0)
	_game._desk._close_sheet()
	_game._save()
	if (reply.get("others", {}) as Dictionary).is_empty():
		_hud.say(_say("myself"), 6.0)
		_game._steps._refresh_guide()
	else:
		chairs.tell(reply["others"] as Dictionary)      # they are here, and it is said to their faces


## It is taken from the desk and carried to the window, low in the one hand and where the way ahead is seen over it.
func _take_note() -> void:
	_held = NOTE
	_doing = TO_HANG
	(_note_place.get_node("Use") as Interactable).enabled = false
	hand.take(_note, A5, _note.transform, 0.40, -0.27, 0.0)
	_sounds.play("paper", -5.0)
	_glass_spot().enabled = true
	_game._steps._refresh_guide()


func _glass_spot() -> Interactable:
	if _glass == null:
		_glass = Interactable.new()
		_glass.name = "NoteGlass"
		_glass.kind = "put"
		_glass.target = GLASS
		_glass.radius = 0.30
		_glass.reach = 2.4
		_play.room.add_child(_glass)
		_glass.position = ON_GLASS.origin
		_glass.rest_box = AABB(Vector3(-0.45, -0.5, -0.04), Vector3(0.95, 0.95, 0.08))
	return _glass


func _hang() -> void:
	var reply: Dictionary = _host.submit(HangNoteCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_glass_spot().enabled = false
	# From the hand to the pane, and pressed on to it.
	var from: Transform3D = _note.global_transform
	_held = ""
	_doing = ""
	hand.let_go()
	_show_note()
	var to: Transform3D = _note.global_transform
	var tween: Tween = _play.room.create_tween()
	tween.tween_method(func(at: float) -> void:
		if is_instance_valid(_note):
			_note.global_transform = from.orthonormalized().interpolate_with(to, at), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void: _sounds.play_at("paper", to.origin, -3.0))
	_hud.say(_say("hung", {"chairs_date": its()["dates"]["chairs"]}), 6.5)
	_game._save()
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# A letter in the hands

func is_held() -> bool:
	return _held != ""


## These hands hold what is somebody else's too: a paper in its place in the room, or an envelope with one in it. See MarchPlay.
func hold_paper(which: String, place: Node3D, letter: DrawnPaper, home: Transform3D, rest: float, back: String) -> void:
	_places[which] = place
	_read_papers[which] = letter
	_others[which] = [home, rest, back]
	letter.transform = home
	letter.fold = rest


func hold_envelope(which: String, place: Node3D, envelope: EnvelopeView) -> void:
	_places[which] = place
	_envelopes[which] = envelope


func _take(which: String) -> void:
	_held = which
	_sounds.play("paper", -5.0)
	if _read_papers.has(which):
		_doing = READING
		var letter: DrawnPaper = _read_papers[which]
		hand.take(letter, letter.paper_size, _rests_at(which))
		_fold(letter, 0.0, UNFOLD)
	else:
		_doing = OUTSIDE
		hand.take(_envelopes[which], SIZES[which], _envelope_home(), 0.46, 0.02)
	_hud.hold_speech(true)
	_game._steps._refresh_guide()


func _fold(letter: DrawnPaper, to: float, seconds: float, after: float = 0.16) -> void:
	var tween: Tween = letter.create_tween()
	tween.tween_interval(after)
	tween.tween_property(letter, "fold", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## It is turned over, the flap is torn up, and the letter is drawn out of it and unfolded. The envelope goes back to the desk by itself.
func _open() -> void:
	var which: String = _held
	var reply: Dictionary = _host.submit(ReadLetterCommand.new(which))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_doing = OPENING
	var envelope: EnvelopeView = _envelopes[which]
	var letter: DrawnPaper = _read_papers[which]
	_out = 0.0
	letter.fold = 1.0
	_tween = _play.room.create_tween()
	_tween.tween_property(hand, "turned", PI, TURN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void: _sounds.play("paper_tear", -4.0))
	_tween.tween_property(envelope, "opened", 1.0, FLAP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void:
		letter.visible = true
		_sounds.play("paper", -6.0))
	_tween.tween_property(self, "_out", 1.0, SLIDE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void: _is_out(which))


func _is_out(which: String) -> void:
	var envelope: EnvelopeView = _envelopes[which]
	var letter: DrawnPaper = _read_papers[which]
	hand.let_go()
	var from: Transform3D = envelope.global_transform
	var tween: Tween = envelope.create_tween()
	tween.set_parallel(true)
	tween.tween_method(func(at: float) -> void:
		var to: Transform3D = _places[which].global_transform * _envelope_home()
		envelope.global_transform = from.orthonormalized().interpolate_with(to, at), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(envelope, "opened", 0.0, 0.5)
	hand.take(letter, letter.paper_size, _letter_home(which))
	_fold(letter, 0.0, UNFOLD, 0.05)
	_doing = READING
	_game._save()
	_game._steps._refresh_guide()


## The letter as it comes out of the envelope that is held up: folded, with the fold downwards.
func _draw_out() -> void:
	if _doing != OPENING or not _read_papers.has(_held) or not _read_papers[_held].visible:
		return
	var letter: DrawnPaper = _read_papers[_held]
	var high: float = letter.paper_size.y * 0.5
	letter.global_transform = hand.frame() * Transform3D(Basis.IDENTITY, Vector3(0, -high * 0.5 + _out * high * 0.96, 0.0024))


## True when something was in the hands.
func put_back() -> bool:
	if _held == "":
		return false
	if _doing == OPENING:
		return true         # it is out of the envelope in a moment
	if hand.is_on_its_way_down():
		return true
	hand.put_back()
	_sounds.play("paper", -7.0)
	if _doing == READING:
		var rest: float = SpringChairs.rest_of(_held) if chairs.owns(_held) else float(_others[_held][1]) if _others.has(_held) else SPRINGS
		_fold(_read_papers[_held], rest, 0.30, 0.0)
	if _glass != null:
		_glass.enabled = false
	return true


func _on_put_down() -> void:
	_held = ""
	_doing = ""
	_hud.hold_speech(false)
	_show_note()
	_game._steps._refresh_guide()
	if _after.is_valid():
		var next: Callable = _after
		_after = Callable()
		next.call_deferred()


## What happens when the paper in the hands lies on the desk again.
func after_that(what: Callable) -> void:
	_after = what


## A letter that has come without an envelope, or out of it already: it is taken up and read like the two others.
func hold_letter(who: String, on: Node3D, letter: DrawnPaper) -> void:
	_places[who] = on
	_read_papers[who] = letter


func _rests_at(which: String) -> Transform3D:
	return SpringChairs.home(which) if chairs.owns(which) else _letter_home(which)


## The left button, before what is under the dot. True when a paper is held up before the eyes.
func click() -> bool:
	match _doing:
		OUTSIDE:
			if hand.is_up():
				_open()
			return true
		OPENING:
			return true
		READING:
			if hand.is_up() and chairs.owns(_held):
				chairs.click(_held)
			elif hand.is_up():
				put_back()
			return true
	return false


## What stands at the foot of the view while a paper is held up: as Hud.set_prompt() takes it, or [].
func paper_prompt() -> Array:
	match _doing:
		OUTSIDE:
			return [_say("open_it"), true, _say("lay_down")]
		OPENING:
			return ["", false, ""]
		READING:
			if hand.is_on_its_way_down():
				return ["", false, ""]
			return chairs.foot(_held) if chairs.owns(_held) else [str(_others[_held][2]) if _others.has(_held) else _say("lay_back"), true, ""]
	return []


func on_process(delta: float) -> void:
	if hand == null or _held == "" and not hand.is_holding():
		return
	hand.process(delta)
	_draw_out()


# ---------------------------------------------------------------------------
# What can be clicked

## As in PlacePlay._prompt(): [] for what is not about this.
func prompt(target: Interactable, free_hands: String) -> Array:
	if _held == NOTE:
		return [_say("hang"), true, _say("hang_back")] if target.kind == "put" and target.target == GLASS else [_say("hang_first"), false, _say("hang_back")]
	if target.kind != "thing" or its().is_empty():
		return []
	if target.target.begins_with(SpringChairs.LETTER):
		return chairs.prompt(target, free_hands)
	if target.target.begins_with(LETTER):
		var which: String = target.target.trim_prefix(LETTER)
		return [_say("read_" + which if _is_read(which) else "take_" + which), free_hands == "", free_hands]
	if target.target == NOTE:
		return [_say("note_up" if _note_is_up() else "note"), free_hands == "", free_hands]
	return []


func use(target: Interactable) -> bool:
	if _held == NOTE:
		if target.kind == "put" and target.target == GLASS:
			_hang()
		else:
			_hud.nudge_prompt()
		return true
	if target.kind != "thing" or its().is_empty():
		return false
	if target.target.begins_with(SpringChairs.LETTER):
		_take(target.target.trim_prefix(SpringChairs.LETTER))
	elif target.target.begins_with(LETTER):
		_take(target.target.trim_prefix(LETTER))
	elif target.target == NOTE:
		_open_note()
	else:
		return false
	return true


func card_line() -> String:
	return _say("carried_note") if _held == NOTE else ""


## As in PlacePlay.marks_for(), while something of ours is held.
func held_marks() -> Array[Dictionary]:
	if _held != NOTE:
		return [] as Array[Dictionary]
	return [{"text": _say("mark_hang"), "at": ON_GLASS.origin + Vector3(0, 0.16, -0.05), "kind": "put", "targets": [GLASS]}] as Array[Dictionary]


## As in PlacePlay._mark(): {} when it is not about this.
func mark(target: Dictionary) -> Dictionary:
	if not its().is_empty() and not chairs.mark(target).is_empty():
		return chairs.mark(target)
	if str(target["kind"]) != "thing" or its().is_empty():
		return {}
	var thing: String = str(target.get("thing", ""))
	if thing in [SpringPad.PAD, SpringPad.ENVELOPE]:
		return _game._places.price.mark(target)
	if thing.begins_with(LETTER) and _places.has(thing.trim_prefix(LETTER)):
		# Both of them, while neither has been read: which comes first does not matter.
		var unread: Array = Array(SpringJob.BOTH).filter(func(which: String) -> bool: return not _is_read(which))
		var node: Node3D = _places[thing.trim_prefix(LETTER)]
		return {"text": _say("mark_letters" if unread.size() > 1 else "mark_letter"), "at": node.global_position + Vector3(0, 0.07, 0), "around": _game._steps._around(node), "kind": "thing", "targets": [thing]}
	if thing == NOTE and _note_place != null and _note_place.visible:
		return {"text": _say("mark_note"), "at": _note_place.global_position + Vector3(0, 0.07, 0), "around": _game._steps._around(_note), "kind": "thing", "targets": [NOTE]}
	return {}
