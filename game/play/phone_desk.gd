class_name PhoneDesk
extends GamePart
## What there is of the week with the phone in our own office: the letter about the street, between two bills on the desk, the paper with the seven days on the wall, and
## the strip under the lamp in the window when the garage found another way out that night. The hands that hold the letter are SpringDesk's. Nobody points at the letter.
## Everything is worked out from the state, so that a game that is loaded looks the same. It shows, and sends commands.

const LETTER := "phone_letter"
const PAPER := "phone_paper"            ## as GuidePhone.targets() names it
const WHICH := PhoneWeek.LETTER         ## as SpringDesk knows it, and as ReadLetterCommand does
const LIES := [0.552, -0.012, -0.19]    ## from the middle of the desk: [x, z, how it is turned]. Beside the computer, over the two leads that go to it
const OVER_THE_BILL := 0.0046           ## the leads are 4 mm thick, and the lower bill lies on them
## The two bills, from the letter: [x, z, how it is turned, how high, how it leans, whose]. The upper one leans on the letter, with its near edge on the desk.
const BILLS: Array[Array] = [[-0.034, -0.058, 0.11, -0.0010, 0.0, "sweep"], [0.026, 0.072, -0.12, 0.0033, 0.10, "parts"]]
const UNDER_IT := -0.0012               ## how high the upper one lies once the letter has been taken out from under it and laid on top
const COLOUR := Color("ebe9e3")
const BILL_COLOURS: Dictionary = {"sweep": Color("e6e0cf"), "parts": Color("edece8")}
const WHITE := RotaSheet.WHITE
## Over the letter about the line. Under the board with the hooks there is no room: the board is thicker than the paper is far from the wall.
const ON_WALL := Transform3D(MarchPlay.FACING * Basis(Vector3(0, 0, 1), -0.020), Vector3(2.0975, 1.792, 1.682))
## Taped to the lower edge of the lamp, under its four names, and hanging from it. The glass is a quarter of a metre behind. The lamp ends at 2.065.
const UNDER_LAMP := Transform3D(Basis(Vector3(0, 1, 0), PI) * Basis(Vector3(0, 0, 1), 0.016), Vector3(0.105, 2.004, 3.344))
const STRIP := Vector2(0.300, 0.140)
const STRIP_COLOUR := Color("e4d6aa")
const STRIP_DAYS := 7                   ## after the night. Then somebody has taken it down

var sheet: RotaSheet
var _play: OfficePlay
var _words: Dictionary = {}
var _letter: Node3D
var _letter_spot: Interactable
var _bills: Array[DrawnPaper] = []
var _paper: Node3D
var _paper_says: String = ""
var _strip: DrawnPaper


func _init(game: GarageGame, play: OfficePlay) -> void:
	super(game)
	_play = play
	_words = PhoneWeek.words()["desk"]


func build() -> void:
	sheet = RotaSheet.new()
	sheet.chosen.connect(_on_chosen)
	_game._places.add_sheet(sheet)


func its() -> Dictionary:
	return GuidePhone.of(_state)


func enter() -> void:
	_paper_says = ""


func leave() -> void:
	_letter = null
	_letter_spot = null
	_bills.clear()
	_paper = null
	_strip = null


func _desk() -> Node3D:
	return _play.room.get_node_or_null("Desk") as Node3D


func change() -> void:
	if its().is_empty() or _desk() == null or str(_play.office()["desk"]) == "":
		return
	_show_letter()
	_show_bills()
	_show_paper()
	_show_strip()


# ---------------------------------------------------------------------------
# The post

func _show_letter() -> void:
	if _letter == null:
		var size: Vector2 = SpringDesk.SIZES[WHICH]
		_letter = Node3D.new()
		_letter.name = "PhoneLetter"
		_desk().add_child(_letter)
		_letter.transform = SpringDesk._on_desk(LIES).translated(Vector3(0, OVER_THE_BILL, 0))
		var words: Dictionary = {"from": _network(), "to": _words["to_all"]}
		var envelope := EnvelopeView.make(size, PhoneDrawing.of("street_front", SpringDrawing.C6, words, COLOUR), PhoneDrawing.of("street_back", SpringDrawing.C6, words, COLOUR), COLOUR)
		envelope.name = "Envelope"
		_letter.add_child(envelope)
		envelope.transform = _play.spring._envelope_home()
		_letter_spot = _play.spring._add_spot(_letter, LETTER, AABB(Vector3(-size.x * 0.5, -0.005, -size.y * 0.5), Vector3(size.x, 0.03, size.y)))
		_play.spring.hold_envelope(WHICH, _letter, envelope)
	if bool(its()["opened"]) and not _play.spring._read_papers.has(WHICH):
		_write_letter()
	_letter.visible = _is_there()
	_letter_spot.enabled = _letter.visible


## It is thrown away when the shop's letter of April wants the place it lies in.
func _is_there() -> bool:
	var other: Dictionary = (_firm()["spring"] as Dictionary).get("other", {})
	return str(other.get("who", "")) != OtherOne.SHOP or _play.spring._held == WHICH


func _network() -> String:
	return str(_firm()["isp"]["name"]) if _firm().has("isp") else str(OutWork.read_file("res://data/isp.json")["name"])


func _write_letter() -> void:
	var words: Dictionary = {"from": _network(), "date": GameDate.short_text(GameDate.working_day_before(int(its()["letter_day"]))), "lines": its()["letter"]["lines"]}
	var letter := DrawnPaper.make(SpringDesk.A5, PhoneDrawing.of("street_letter", SpringDrawing.A5, words, COLOUR), null, true, COLOUR)
	letter.name = "Paper"
	_letter.add_child(letter)
	_play.spring.hold_paper(WHICH, _letter, letter, _play.spring._letter_home(WHICH), SpringDesk.SPRINGS, str(_words["lay_back"]))
	letter.visible = not _play.spring.is_held()        # it is still in its envelope


## They are paid before the month is over, and then only the letter is left.
func _show_bills() -> void:
	var there: bool = str(its()["stage"]) == PhoneWeek.WAITS
	if there and _bills.is_empty():
		for one: Array in BILLS:
			var whose: String = str(one[5])
			var words: Dictionary = (_words["bills"][whose] as Dictionary).duplicate()
			words["from"] = str(words["from"]).format({"shop": str(_game._shop.get("name", ""))})
			words["to"] = [str(_firm()["name"]), "Gävle"]
			var colour: Color = BILL_COLOURS[whose]
			var bill := DrawnPaper.make(SpringDesk.SIZES[WHICH], PhoneDrawing.of("bill_front", SpringDrawing.C6, words, colour), null, false, colour)
			bill.name = "Bill_" + whose
			_letter.add_child(bill)
			_bills.append(bill)
	for i: int in _bills.size():
		var one: Array = BILLS[i]
		var is_under: bool = bool(its()["opened"]) and float(one[4]) != 0.0
		_bills[i].transform = Transform3D(Basis(Vector3.UP, float(one[2])) * Basis(Vector3.RIGHT, 0.0 if is_under else float(one[4])) * SpringDesk.LYING,
				Vector3(float(one[0]), UNDER_IT if is_under else float(one[3]), float(one[1])))
		_bills[i].visible = there


# ---------------------------------------------------------------------------
# Who has the phone

func _show_paper() -> void:
	if not its().has("paper"):
		return
	var words: Dictionary = its()["paper"]
	var says: String = JSON.stringify([words["days"], words["struck"]])
	if _paper == null:
		var size: Vector2 = SpringDesk.A4
		_paper = Node3D.new()
		_paper.name = "PhonePaper"
		_play.room.add_child(_paper)
		_paper.transform = ON_WALL
		var paper := DrawnPaper.make(size, PhoneDrawing.of("rota", PhoneDrawing.ROTA, words, WHITE), null, false, WHITE)
		paper.name = "Paper"
		paper.position.z = 0.002
		_paper.add_child(paper)
		var spot: Interactable = _play.spring._add_spot(_paper, PAPER, AABB(Vector3(-size.x * 0.5, -size.y * 0.5, -0.02), Vector3(size.x, size.y, 0.04)), 2.2)
		spot.radius = 0.09
		_play.march._pin(_paper, Vector2(0.012, size.y * 0.5 - 0.004))
	elif says != _paper_says:
		var paper: DrawnPaper = _paper.get_node("Paper") as DrawnPaper
		(paper.face as PhoneDrawing).words = words
		paper.draw_again()
	_paper_says = says


func _open() -> void:
	sheet.show_rota(its()["paper"] as Dictionary)
	_game._desk._show_sheet(sheet)
	_sounds.play("paper", -6.0)


func _on_chosen(who: String) -> void:
	var reply: Dictionary = _host.submit(PhoneRotaCommand.new(who))
	if bool(reply["ok"]):
		_sounds.play("phone_pick_up" if who == PhoneRota.NOBODY else "pencil_write", -6.0)
		_game._save()
		_game._steps._refresh_guide()
		sheet.show_rota(its()["paper"] as Dictionary)
	sheet.show_result(reply)


# ---------------------------------------------------------------------------
# Under the lamp

func _show_strip() -> void:
	var line: String = str(its().get("lamp_line", ""))
	var there: bool = line != "" and (_play.room as OfficeRoom).start_lamp_at == "window" and int(_firm()["day"]) <= int(its()["night_day"]) + STRIP_DAYS
	if there and _strip == null:
		_strip = DrawnPaper.make(STRIP, PhoneDrawing.of("lamp_line", PhoneDrawing.STRIP, {"text": line}, STRIP_COLOUR), null, false, STRIP_COLOUR)
		_strip.name = "UnderTheLamp"
		_play.room.add_child(_strip)
		_strip.transform = UNDER_LAMP
	if _strip != null:
		_strip.visible = there


# ---------------------------------------------------------------------------
# What can be clicked

func prompt(target: Interactable, free_hands: String) -> Array:
	if target.kind != "thing" or its().is_empty():
		return []
	match target.target:
		LETTER:
			return [str(_words["read" if bool(its()["opened"]) else "take"]), free_hands == "", free_hands]
		PAPER:
			return [str(_words["decide" if bool(its()["paper"]["asks"]) else "paper"]), free_hands == "", free_hands]
	return []


func use(target: Interactable) -> bool:
	if target.kind != "thing" or its().is_empty() or not target.target in [LETTER, PAPER]:
		return false
	if target.target == LETTER:
		_play.spring._take(WHICH)
	else:
		_open()
	return true


## As in PlacePlay._mark(): {} when it is not about this.
func mark(target: Dictionary) -> Dictionary:
	if str(target.get("kind", "")) != "thing" or str(target.get("thing", "")) != PAPER or _paper == null:
		return {}
	return {"text": str(_words["mark_paper"]), "at": _paper.global_position + Vector3(0, SpringDesk.A4.y * 0.5 + 0.05, 0), "around": _game._steps._around(_paper), "kind": "thing", "targets": [PAPER]}
