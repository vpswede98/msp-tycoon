class_name MarchPlay
extends GamePart
## The two Mondays of March in our own office: Zeb at the end of the desk with his computer, the form from his school, the post, the letter that hangs on the wall
## when it has been read, the slip beside the paper with what was changed, and the page where a new number is sent out. OfficePlay asks here before SpringDesk, whose
## hands hold the papers. Everything is worked out from the state, so that a game that is loaded looks the same. It shows, and sends commands.

const FORM := "march_form"
const ZEB := "march_zeb"
const HOW := "how"
const LETTER := March.LETTER            ## as SpringDesk knows it, and as ReadLetterCommand does
const BILL := "march_bill"
const TYRES := "march_tyres"
const CHANGES := "march_changes"
const PAPERS: PackedStringArray = [LETTER, BILL, TYRES, CHANGES]
## Where each lies, from the middle of the desk: [x, z, how it is turned, how high]. The post was put down in a heap in front of the computer, by somebody with
## a coat on: the letter on top, over a corner of each of the others.
const LIES: Dictionary = {LETTER: [0.842, 0.322, 0.17, 0.0028], BILL: [0.925, 0.230, -0.21, 0.0], TYRES: [0.753, 0.238, 0.09, 0.0], FORM: [0.548, 0.225, -0.09, 0.0]}
const COLOURS: Dictionary = {LETTER: Color("efece4"), BILL: Color("eceae4"), TYRES: Color("e3c648"), CHANGES: Color("ece9dd"), FORM: Color("e9e8e3")}
const FACING := Basis(Vector3(0, 1, 0), -PI / 2.0)
## On the wall beside the hooks and under the paper with how we do it. The wall is at 2.100.
const PINNED := Transform3D(FACING * Basis(Vector3(0, 0, 1), 0.030), Vector3(2.0975, 1.505, 3.185))
const SLIP := Transform3D(FACING * Basis(Vector3(0, 0, 1), -0.014), Vector3(2.0975, 1.230, 2.925))
const A5 := Vector2(0.148, 0.210)
const SEAT := Vector3(-1.16, 0.0, 0.47)         ## at the end of the desk, past its corner
const SEAT_TURNED := 1.10                       ## and facing over it, to whoever stands behind the desk's chair
const CHAIR := "res://assets/models/school_chair_blue.glb"
const BEEP := 2.6                       ## seconds, for the ear. In the home it is every other minute
const BEEP_DB := -21.0
const SIGNED := 1.1                     ## seconds the form is seen with the name on it

var sheet: MarchSheet
var form_sheet: MarchFormSheet
var _play: OfficePlay
var _words: Dictionary = {}
var _form: Node3D
var _form_says: String = ""
var _places: Dictionary[String, Node3D] = {}
var _slip_says: String = ""
var _is_pinned: bool = false
var _zeb: Node3D                        ## the chair with him on it
var _view: ClinicPeople
var _zeb_spot: Interactable
var _over: Sheet                        ## the page with the way they came, on top of ours
var _next_beep: float = 0.0


func _init(game: GarageGame, play: OfficePlay) -> void:
	super(game)
	_play = play
	_words = March.words("desk")


func build() -> void:
	form_sheet = MarchFormSheet.new()
	form_sheet.chosen.connect(_on_signed)
	_game._places.add_sheet(form_sheet)
	sheet = MarchSheet.new()
	sheet.rolled.connect(_on_rolled)
	sheet.why_written.connect(_on_why)
	sheet.trace_wanted.connect(_on_trace)
	sheet.whole_wanted.connect(func() -> void: _play.how.open(true))
	_game._places.add_sheet(sheet)
	_game._trace_sheet.closed.connect(_on_trace_closed)


func its() -> Dictionary:
	return GuideMarch.of(_state)


func _desk() -> Node3D:
	return _play.room.get_node_or_null("Desk") as Node3D


func leave() -> void:
	_form = null
	_places.clear()
	_zeb = null
	_view = null
	_zeb_spot = null
	_over = null


func enter() -> void:
	_form_says = ""
	_slip_says = ""
	_is_pinned = not its().is_empty() and bool(its()["letter_read"])


func change() -> void:
	if its().is_empty() or _desk() == null or str(_play.office()["desk"]) == "":
		return
	_show_form()
	_show_post()
	_show_changes()
	_show_zeb()
	if sheet.is_open:
		sheet.show_march(its(), _called())


## What each of those who can go somewhere is called.
func _called() -> Dictionary:
	var out: Dictionary = {March.PLAYER: "you", Zeb.WHO: "Zeb"}
	for who: String in Staff.PEOPLE:
		out[who] = str(Staff.info(who)["called"])
	return out


# ---------------------------------------------------------------------------
# The papers

func _is_now() -> bool:
	return str(its()["stage"]) != March.OVER


func _on_desk(which: String) -> Transform3D:
	var at: Array = LIES[which]
	return Transform3D(Basis(Vector3.UP, float(at[2])), Vector3(float(at[0]), SpringDesk.DESK_TOP + float(at[3]), float(at[1])))


func _place(which: String, on: Node3D, size: Vector2) -> Node3D:
	var place := Node3D.new()
	place.name = which.to_pascal_case()
	on.add_child(place)
	_play.spring._add_spot(place, which, AABB(Vector3(-size.x * 0.5, -0.005, -size.y * 0.5), Vector3(size.x, 0.03, size.y)), 2.2)
	_places[which] = place
	return place


func _show_form() -> void:
	var there: bool = bool(its()["has_zeb"]) and (_is_now() or bool(its()["last_day"]))
	if there and _form == null:
		_form = _place(FORM, _desk(), SpringDesk.A4)
		_form.transform = _on_desk(FORM)
		var paper := DrawnPaper.make(SpringDesk.A4, MarchDrawing.of("form", MarchDrawing.FORM, _on_form(), COLOURS[FORM]), null, false, COLOURS[FORM])
		paper.name = "Paper"
		paper.transform = Transform3D(SpringDesk.LYING, Vector3(0, 0.0012, 0))
		_form.add_child(paper)
		_form_says = JSON.stringify(_on_form())
	if _form == null:
		return
	_form.visible = there
	(_form.get_node("Use") as Interactable).enabled = there
	if there and _form_says != JSON.stringify(_on_form()):
		_form_says = JSON.stringify(_on_form())
		var paper: DrawnPaper = _form.get_node("Paper") as DrawnPaper
		(paper.face as SpringDrawing).words = _on_form()
		paper.draw_again()


## What stands on it by now.
func _on_form() -> Dictionary:
	var out: Dictionary = (March.words("form") as Dictionary).duplicate()
	var who: String = str(its()["form"])
	out["name"] = who if who in ["", March.PLAYER] else str(Staff.info(who)["called"])
	out["rows"] = its()["friday"]
	out["last_weeks"] = its()["last_weeks"]
	out["weeks_signed"] = 3 if int(its()["signed"]) == March.ALL_SIGNED else int(its()["signed"])
	return out


func _show_post() -> void:
	var first_day: bool = str(its()["stage"]) == March.PRACTICE
	for which: String in [BILL, TYRES]:
		if first_day and not _places.has(which):
			_lay(which, "bill" if which == BILL else "tyres", _on_bill() if which == BILL else March.words("tyres"))
		_can_be_seen(which, first_day)
	var has_letter: bool = bool(its()["has_letter"]) and (bool(its()["letter_read"]) or _is_now())
	if has_letter and not _places.has(LETTER):
		_lay_letter()
	_can_be_seen(LETTER, has_letter)
	if has_letter and bool(its()["letter_read"]) and not _papers().has(LETTER):
		_write_letter()


## The papers that SpringDesk's hands can hold.
func _papers() -> Dictionary:
	return _play.spring.get("_read_papers")


func _can_be_seen(which: String, there: bool) -> void:
	if _places.has(which):
		_places[which].visible = there
		(_places[which].get_node("Use") as Interactable).enabled = there


func _lay(which: String, drawn: String, words: Dictionary) -> void:
	var place: Node3D = _place(which, _desk(), A5)
	place.transform = _on_desk(which)
	var paper := DrawnPaper.make(A5, MarchDrawing.of(drawn, SpringDrawing.A5, words, COLOURS[which]), null, true, COLOURS[which])
	paper.name = "Paper"
	place.add_child(paper)
	_play.spring.hold_paper(which, place, paper, Transform3D(SpringDesk.LYING, Vector3(0, 0.0012, 0)), 0.03, str(_words["back_desk"]))


## What the line cost last month, as it stands in the book.
func _on_bill() -> Dictionary:
	var words: Dictionary = March.words("bill")
	var isp: String = str(_firm()["isp"]["name"]) if _firm().has("isp") else str(OutWork.read_file("res://data/isp.json")["name"])
	var rows: Array = []
	var sum: int = 0
	var day: int = -1
	var book: Array = _firm()["book"]
	for i: int in range(book.size() - 1, -1, -1):
		var one: Dictionary = book[i]
		if not str(one["text"]).begins_with(isp) or int(one["amount"]) >= 0:
			continue
		if day < 0:
			day = int(one["day"])
		if int(one["day"]) != day:
			break
		rows.push_front([str(one["text"]).trim_prefix(isp + ", ").left(1).to_upper() + str(one["text"]).trim_prefix(isp + ", ").substr(1), MarchDrawing.Paper.kr(-int(one["amount"]))])
		sum -= int(one["amount"])
	return {"from": isp, "to": str(_firm()["name"]), "heading": words["heading"], "rows": rows, "sum": MarchDrawing.Paper.kr(sum), "foot": words["foot"],
			"lines": words["lines"].map(func(line: String) -> String: return line.format({"date": GameDate.short_text(day)})) if day >= 0 else [words["none"]]}


func _lay_letter() -> void:
	var size: Vector2 = SpringDesk.SIZES[LETTER]
	var place: Node3D = _place(LETTER, _desk(), size)
	place.transform = _on_desk(LETTER)
	var words: Dictionary = {"to": str(_firm()["name"])}
	var envelope := EnvelopeView.make(size, MarchDrawing.of("alarm_front", SpringDrawing.C6, words, COLOURS[LETTER]), MarchDrawing.of("alarm_back", SpringDrawing.C6, words, COLOURS[LETTER]), COLOURS[LETTER])
	envelope.name = "Envelope"
	place.add_child(envelope)
	envelope.transform = _play.spring._envelope_home()
	_play.spring.hold_envelope(LETTER, place, envelope)
	if _is_pinned:
		_hang_up(false)


func _write_letter() -> void:
	var words: Dictionary = (its()["letter"] as Dictionary).duplicate()
	words["date"] = GameDate.short_text(GameDate.working_day_before(GameDate.working_day_before(int(its()["day"]))))
	var letter := DrawnPaper.make(A5, MarchDrawing.of("alarm_letter", SpringDrawing.A5, words, COLOURS[LETTER]), null, true, COLOURS[LETTER])
	letter.name = "Paper"
	_places[LETTER].add_child(letter)
	_play.spring.hold_paper(LETTER, _places[LETTER], letter, _play.spring._letter_home(LETTER), SpringDesk.SPRINGS, str(_words["hang"]))
	letter.visible = not _play.spring.is_held()        # it is still in its envelope
	if _is_pinned:
		_hang_up(false)


## Read once, it goes up on the wall beside the hooks, where it can be read again.
func _hang_up(is_new: bool) -> void:
	_is_pinned = true
	var place: Node3D = _places[LETTER]
	if place.has_node("Envelope"):
		(place.get_node("Envelope") as Node3D).visible = false
	if not _papers().has(LETTER):
		return
	var letter: DrawnPaper = _papers()[LETTER]
	var from: Transform3D = letter.global_transform
	place.reparent(_play.room, false)
	place.transform = PINNED
	_play.spring.hold_paper(LETTER, place, letter, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.002)), 0.02, str(_words["back_wall"]))
	letter.visible = true
	var spot := place.get_node("Use") as Interactable
	spot.position = Vector3.ZERO
	spot.rest_box = AABB(Vector3(-A5.x * 0.5, -A5.y * 0.5, -0.02), Vector3(A5.x, A5.y, 0.04))
	_pin(place, Vector2(0.004, A5.y * 0.5 - 0.012))
	if not is_new:
		return
	var to: Transform3D = letter.global_transform
	var home: Transform3D = letter.transform
	var tween: Tween = letter.create_tween()
	tween.tween_method(func(at: float) -> void: letter.global_transform = from.orthonormalized().interpolate_with(to, at) if at < 1.0 else place.global_transform * home, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void: _sounds.play_at("paper", to.origin, -5.0))
	_hud.say(str(_words["pinned"]), 5.0)


## A strip of tape across its upper edge, as on everything else that hangs here.
func _pin(place: Node3D, at: Vector2) -> void:
	if place.has_node("Tape"):
		return
	var tape := MeshInstance3D.new()
	tape.name = "Tape"
	var strip := QuadMesh.new()
	strip.size = Vector2(0.052, 0.017)
	tape.mesh = strip
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.86, 0.80, 0.62, 0.78)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.45
	tape.material_override = material
	tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	place.add_child(tape)
	tape.transform = Transform3D(Basis(Vector3.BACK, 0.05), Vector3(at.x, at.y, 0.0036))


func _show_changes() -> void:
	var rows: Array = its()["changes"]
	if rows.is_empty():
		return
	var words: Dictionary = {"heading": March.words("wall")["heading"], "rows": rows.map(_row)}
	var says: String = JSON.stringify(words)
	if not _places.has(CHANGES):
		var place: Node3D = _place(CHANGES, _play.room as Node3D, A5)
		place.transform = SLIP
		var paper := DrawnPaper.make(A5, MarchDrawing.of("changes", MarchDrawing.SLIP, words, COLOURS[CHANGES]), null, false, COLOURS[CHANGES])
		paper.name = "Paper"
		place.add_child(paper)
		_play.spring.hold_paper(CHANGES, place, paper, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.002)), 0.0, str(_words["back_wall"]))
		var spot := place.get_node("Use") as Interactable
		spot.position = Vector3.ZERO
		spot.rest_box = AABB(Vector3(-A5.x * 0.5, -A5.y * 0.5, -0.02), Vector3(A5.x, A5.y, 0.04))
		_pin(place, Vector2(-0.010, A5.y * 0.5 - 0.004))
	elif says != _slip_says:
		var paper: DrawnPaper = _papers()[CHANGES]
		(paper.face as SpringDrawing).words = words
		paper.draw_again()
	_slip_says = says


func _row(one: Dictionary) -> Dictionary:
	var words: Dictionary = March.words("wall")
	var head: String = str(words["row"]).format({"version": one["version"], "date": one["date"], "n": one["line"]})
	var by: String = str(one["by"])
	if by != "":
		head += ", " + str(words["by"]).format({"who": "Zeb" if by == "zeb" else by})
	return {"head": head, "text": str(one["text"]) if str(one["text"]) != "" else str(words["no_why"]), "hand": "pen" if by == "zeb" else "player"}


# ---------------------------------------------------------------------------
# Zeb

## He is out with the paper, or on the bus to one of them.
func _is_out() -> bool:
	var zeb: Dictionary = its()["zeb"]
	return str(zeb["place"]) != "" and str(zeb["answer"]) == "" or (its()["jobs"] as Array).any(func(job: Dictionary) -> bool: return str(job["who"]) == Zeb.WHO)


func _show_zeb() -> void:
	var here: bool = bool(its()["has_zeb"]) and (_is_now() or bool(its()["last_day"])) and not _is_out()
	if not here and _zeb != null and _view != null and not _game._places.talks.is_on():
		_zeb.queue_free()
		_zeb = null
		_view = null
		_zeb_spot = null
	if here and _zeb == null:
		_seat()
	if _zeb_spot != null:
		_zeb_spot.enabled = here and _line_of_zeb() != ""


func _seat() -> void:
	_zeb = Node3D.new()
	_zeb.name = "MarchZeb"
	_desk().add_child(_zeb)
	_zeb.transform = Transform3D(Basis(Vector3.UP, SEAT_TURNED), SEAT)
	_zeb.add_child((load(CHAIR) as PackedScene).instantiate())
	_view = ClinicPeople.new()
	_view.who = ClinicPeople.Who.ZEB
	_view.name = "Zeb"
	_view.player = _player.camera()
	_zeb.add_child(_view)
	_zeb_spot = Interactable.new()
	_zeb_spot.name = "Use"
	_zeb_spot.kind = "thing"
	_zeb_spot.target = ZEB
	_zeb_spot.radius = 0.26
	_zeb_spot.reach = 2.4
	_zeb.add_child(_zeb_spot)
	_zeb_spot.position = Vector3(0, 0.95, 0.10)
	CableMath.look_round(_zeb)


## What he has to say now, or "" when he sits with his computer and wants nothing.
func _line_of_zeb() -> String:
	if not (its()["along"] as Array).is_empty():
		return "form" if bool(its()["to_sign"]) else "send"
	if bool(its()["to_sign"]):
		return "last" if bool(its()["last_day"]) else "form" if str(its()["stage"]) == March.PRACTICE else "week"
	if not (its()["off_since"] as Dictionary).is_empty() and (its()["can_go"] as Dictionary).has(Zeb.WHO) and not bool(its()["late"]):
		return "mend"
	return ""


func _talk() -> void:
	var line: String = _line_of_zeb()
	if line == "":
		return
	_game._places.talks.begin_lines("march_in_the_room", _view, "Zeb", "zeb", [str(March.words("zeb")["here"][line])], _choices, true)


func _choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var say: Dictionary = March.words("say")
	for with: String in its()["along"] as Array:
		var text: String = str(say["send_with" if with != "" else "send_been" if bool(its()["been"]) else "send"]).format({"place": its()["goes_to"], "who": _called().get(with, "")})
		out.append({"id": "send_" + with, "text": text, "command": SendPaperCommand.new(with).to_dict()})
	return out


# ---------------------------------------------------------------------------
# What can be clicked

func prompt(target: Interactable, free_hands: String) -> Array:
	if target.kind != "thing" or its().is_empty():
		return []
	var key: String = {FORM: "form", ZEB: "zeb", LETTER: "letter" if bool(its()["letter_read"]) else "take_letter", BILL: "bill", TYRES: "tyres", CHANGES: "changes"}.get(target.target, "")
	return [str(_words[key]), free_hands == "", free_hands] if key != "" else []


func use(target: Interactable) -> bool:
	if target.kind != "thing" or its().is_empty():
		return false
	if PAPERS.has(target.target):
		_play.spring._take(target.target)
	elif target.target == FORM:
		_open_form()
	elif target.target == ZEB:
		_talk()
	else:
		return false
	return true


## As in PlacePlay._mark(): {} when it is not about this.
func mark(target: Dictionary) -> Dictionary:
	if its().is_empty() or str(target.get("kind", "")) != "thing":
		return {}
	match str(target.get("thing", "")):
		FORM:
			if _form != null and _form.visible:
				return {"text": str(_words["mark_form"]), "at": _form.global_position + Vector3(0, 0.07, 0), "around": _game._steps._around(_form), "kind": "thing", "targets": [FORM]}
		LETTER:
			if _places.has(LETTER) and _places[LETTER].visible:
				return {"text": str(_words["mark_letter"]), "at": _places[LETTER].global_position + Vector3(0, 0.07, 0), "around": _game._steps._around(_places[LETTER]), "kind": "thing", "targets": [LETTER]}
		ZEB:
			if _zeb_spot != null:
				return {"text": str(_words["mark_zeb"]), "at": _zeb.global_position + Vector3(0, 1.42, 0), "kind": "thing", "targets": [ZEB]}
		HOW:
			# On the desk, or on the wall when it hangs there.
			for spot: Interactable in _play._spots(_play.how.KIND):
				if spot.enabled and spot.is_visible_in_tree():
					return {"text": str(_words["mark_how"]), "at": spot.global_position + Vector3(0, 0.10, 0), "kind": _play.how.KIND, "targets": [spot.target]}
	return {}


# ---------------------------------------------------------------------------
# The form

func _open_form() -> void:
	form_sheet.show_form(its(), _on_form(), _slips())
	_game._desk._show_sheet(form_sheet)
	_sounds.play("paper", -6.0)


func _slips() -> Array:
	var words: Dictionary = March.words("form")
	if str(its()["stage"]) != March.PRACTICE:
		return [{"who": March.PLAYER, "text": words["sign" if not bool(its()["last_day"]) else "sign_last" if int(its()["signed"]) > 0 else "sign_all"], "means": ""}]
	return (its()["can_sign"] as Array).map(func(who: String) -> Dictionary:
		var is_me: bool = who == March.PLAYER
		var with: Dictionary = {"who": _called()[who], "hours": int(March.value("hours_less")["form"])}
		return {"who": who, "text": str(words["player" if is_me else "ours"]).format(with), "means": str(words["player_means" if is_me else "ours_means"]).format(with)})


func _on_signed(who: String) -> void:
	var reply: Dictionary = _host.submit(SignFormCommand.new(who))
	if not bool(reply["ok"]):
		form_sheet.show_result(reply)
		return
	_sounds.play("pencil_write", -6.0)
	form_sheet.show_form(its(), _on_form(), [])
	_game._save()
	_game._steps._refresh_guide()
	await _game.get_tree().create_timer(SIGNED).timeout
	if form_sheet.is_open:
		form_sheet.close_sheet()


# ---------------------------------------------------------------------------
# The number that is sent out

## Whoever takes the paper out finds this line on top, from the day the letter has been read, or the day it beeps. While somebody waits on the phone for a line to be
## changed it is the whole paper.
func wants_paper() -> bool:
	if its().is_empty() or not bool(its()["open"]) or bool(its()["asked"]):
		return false
	return bool(its()["letter_read"]) or str(its()["stage"]) == March.CHANGE or not (its()["off_since"] as Dictionary).is_empty()


func open() -> void:
	sheet.show_march(its(), _called(), true)
	_game._desk._show_sheet(sheet)
	_sounds.play("paper", -6.0)


func _on_rolled(way: String, sites: Array, numbers: Array, who: String) -> void:
	var reply: Dictionary = _host.submit(RollOutCommand.new(way, sites, numbers, who))
	if bool(reply["ok"]):
		_sounds.play("clock_second" if way == MarchRoll.WAIT else "car_door" if way == MarchRoll.HAND else "pencil_write", -8.0)
		_game._save()
		_game._steps._refresh_guide()
	sheet.show_march(its(), _called())
	sheet.show_result(reply)


func _on_why(text: String) -> void:
	var reply: Dictionary = _host.submit(WriteWhyCommand.new(text))
	if bool(reply["ok"]):
		_sounds.play("pencil_write", -6.0)
		_game._save()
		_game._steps._refresh_guide()
		reply = reply.merged({"says": [{"text": March.words("sheet")["written"]}]})
	sheet.show_march(its(), _called())
	sheet.show_result(reply)


func _on_trace(result: Dictionary) -> void:
	_over = _game._trace_sheet
	_game._trace_sheet.show_result(result, false)
	_game._desk._show_sheet(_game._trace_sheet)


func _on_trace_closed() -> void:
	if _over == null:
		return
	_over = null
	_come_back.call_deferred()


func _come_back() -> void:
	if not its().is_empty() and (_game._open_sheet == null or not _game._open_sheet.is_open):
		sheet.show_march(its(), _called())
		_game._desk._show_sheet(sheet)


# ---------------------------------------------------------------------------

func on_process(delta: float) -> void:
	if its().is_empty():
		return
	if not _is_pinned and bool(its()["letter_read"]) and _papers().has(LETTER) and not _play.spring.is_held():
		_hang_up(true)
	if _zeb != null and _is_out() and not _game._places.talks.is_on():
		_show_zeb()
	_beep(delta)


## Whoever calls from a home where it beeps stands beside it. When it has stopped there is nothing to hear, and that is how it is heard.
func _beep(delta: float) -> void:
	var who: String = _game._places.spring._who
	if not (its()["off_since"] as Dictionary).has(who):
		_next_beep = 0.9
		return
	_next_beep -= delta
	if _next_beep <= 0.0:
		_next_beep = BEEP
		_sounds.play("phone_tone", BEEP_DB)
