class_name BillPlay
extends GamePart
## The two bills nobody has paid, in our own office: the paper on the hook, the man who stands in the door with the money, and the evening he sits at the desk with his
## wife's post in a carrier bag. The envelopes are taken out of the bag one at a time, turned over, slit open, read and laid in one of three piles, all with the hands.
## OfficePlay asks here as it asks SpringDesk. What has been done is in the state, so that an evening that is loaded lies on the desk as it was left. It shows, and sends
## commands. See Bill and BillBag.

const TOMAS := "tomas"
const PAPER := "bill_paper"             ## as GuideBill.targets() names it
const BAG := "bill_bag"
const PILE := "bill_pile_"
const ENVELOPE := "bill_env_"
const FORM := "bill_form"
const TALK := "bill_tomas"
const LYING := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
## From the middle of the desk, as SpringChairs has it for whoever sits there.
const SEAT := Transform3D(Basis(Vector3(0, 1, 0), 1.10), Vector3(-1.20, 0.0, 0.47))
const TOP := 0.7374
const BAG_AT := Transform3D(Basis(Vector3(0, 1, 0), 0.30), Vector3(-0.855, TOP, -0.245))
const COLUMNS: Dictionary = {"week": -0.755, "wait": -0.512, "away": -0.290}
const COLUMN_AT := -0.005               ## the middle of the uppermost envelope
const LABEL_AT := -0.093
const WALLS_AT := Vector3(-2.15, 1.75, 0.15)  ## where what the wall and the window throw back at him comes from, on the side we stand
const LAMP := 0.5                       ## of its light, while there is white paper right under it
const STEP := 0.034                     ## metres from one to the next: as much as the name of the sender needs
const LONGEST := 0.262
const LOOSE := Vector3(-0.50, 0.0, 0.335)
const FORM_LIES := Vector3(-0.235, 0.0, -0.235)
const PAD_LIES := Vector3(-0.405, 0.0, -0.250)
const TURN := 0.34
const FLAP := 0.26
const SLIDE := 0.42
const UNFOLD := 0.34
const HE_WAITS := 0.9                   ## seconds that an envelope of the hospital's is held up before he puts out his hand
const NOTES: Array[Array] = [[500, "b7a6b8"], [100, "a9b79f"], [100, "a9b79f"], [50, "d3b48a"], [20, "a8b4c4"], [20, "a8b4c4"]]
const NOTE := Vector2(0.140, 0.072)

enum Is { NOTHING, OUTSIDE, HIS, OPENING, READING, CARRIED }

var paper_sheet: UnpaidSheet
var form_sheet: FirstInvoiceSheet
var hand: PaperHand
var _play: OfficePlay
var _table: Node3D                      ## everything of his on the desk, and the chair he sits on
var _tomas: TomasView
var _bag: Node3D
var _pieces: Dictionary[String, Node3D] = {}          ## each envelope that is out of the bag, with what lay in it
var _spots: Dictionary[String, Interactable] = {}
var _labels: Dictionary[String, DrawnPaper] = {}
var _hook: Node3D
var _hook_says: String = ""
var _held: String = ""
var _is: Is = Is.NOTHING
var _out: float = 0.0
var _waits: float = 0.0
var _turning: float = 0.0                 ## how far he has got into turning round, in the door
var _tween: Tween
var _has_sat: bool = false              ## something has been said to him since the player came in
var _next: Callable
var _goes: bool = false
var _is_on_his_way: bool = false        ## asked on the telephone in here, for tonight. He comes in when it has been put down
var _lamp_energy: float = -1.0


func _init(game: GarageGame, play: OfficePlay) -> void:
	super(game)
	_play = play


func build() -> void:
	paper_sheet = UnpaidSheet.new()
	paper_sheet.chosen.connect(_on_way)
	_game._places.add_sheet(paper_sheet)
	form_sheet = FirstInvoiceSheet.new()
	form_sheet.written.connect(_on_invoice)
	_game._places.add_sheet(form_sheet)
	_game._places.talks.ended.connect(_on_talk_ended)


func its() -> Dictionary:
	return GuideBill.of(_state)


func _bag_now() -> Dictionary:
	return its().get("bag", {}) as Dictionary


static func _words() -> Dictionary:
	return Bill.words()["bag"]


func _say(key: String, values: Dictionary = {}) -> String:
	return str(_words()["room"][key]).format(Bill.value("names")).format(values)


func _name() -> String:
	return str(Bill.value("names")["his_name"])


func _stage() -> String:
	return str(its().get("stage", ""))


## He sits there, or will as soon as he is spoken to.
func _is_bag_evening() -> bool:
	return _stage() in [Bill.COMES, Bill.HERE] and bool(its().get("today", false))


## The money lies there for the rest of the evening he was here.
func _has_paid_here() -> bool:
	return (_stage() == Bill.HERE and bool(its()["hat"])) or (str(its().get("way", "")) == Bill.BAG and int(its()["settled"]) == int(_firm()["day"]))


func owns(who: String) -> bool:
	return who == TOMAS


# ---------------------------------------------------------------------------
# Coming and going

func enter() -> void:
	hand = PaperHand.new()
	hand.name = "BillHand"
	_play.room.add_child(hand)
	hand.setup(_player.camera())
	hand.put_down.connect(_on_put_down)
	_held = ""
	_is = Is.NOTHING
	_has_sat = false


func leave() -> void:
	if _tween != null:
		_tween.kill()
	_tween = null
	if _held != "":
		_player.carrying = false
	_held = ""
	_is = Is.NOTHING
	hand = null
	_table = null
	_tomas = null
	_bag = null
	_hook = null
	_hook_says = ""
	_pieces.clear()
	_spots.clear()
	_labels.clear()
	_next = Callable()
	_goes = false
	_is_on_his_way = false
	_lamp_energy = -1.0


func change() -> void:
	if _play.room == null or its().is_empty() or not _play.room.has_node("Desk"):
		return
	_show_hook()
	if _is_bag_evening() and _table == null and _game._on_phone:
		_is_on_his_way = true
	if _is_on_his_way:
		return
	if _is_bag_evening() or _has_paid_here() or _goes:
		if _table == null:
			_lay_the_table()
		_show_table()
	if _stage() == Bill.DOOR and _tomas == null:
		_stands_in_the_door()
	if paper_sheet.is_open and Bill.OPEN == _stage():
		paper_sheet.show_paper(its())


# ---------------------------------------------------------------------------
# The paper on the hook

func _show_hook() -> void:
	var there: bool = _stage() in [Bill.OPEN, Bill.COMES, Bill.DOOR]
	if _hook == null:
		if not there:
			return
		_hang_it()
	_hook.visible = there
	(_hook.get_node("Use") as Interactable).enabled = there
	var says: String = JSON.stringify(its()["paper"])
	if there and says != _hook_says:
		_hook_says = says
		var paper := _hook.get_node("Paper") as DrawnPaper
		(paper.face as BillDrawing).words = its()["paper"]
		paper.draw_again()


## On a hook where nothing else hangs.
func _hang_it() -> void:
	var board: Node3D = _play.room.get_node("Salon/Hooks") as Node3D
	(board.get_node("Cape") as Node3D).visible = false
	var taken: Array = ((_firm().get("errands", {}) as Dictionary).get("papers", []) as Array).filter(func(one: Dictionary) -> bool: return str(one["state"]) == Errands.OPEN).map(func(one: Dictionary) -> int: return int(one["hook"]))
	var hook: Node3D = null
	for i: int in [2, 3, 1, 4, 5]:
		var one: Node3D = board.find_child("Hook_%d" % i, true, false) as Node3D
		if one != null and (hook == null or not taken.has(i)):
			hook = one
			if not taken.has(i):
				break
	_hook = Node3D.new()
	_hook.name = "BillPaper"
	_play.room.add_child(_hook)
	var face: Basis = board.global_basis.orthonormalized()
	_hook.global_transform = on_hook(face, hook.global_position)
	var paper := DrawnPaper.make(BillDrawing.PAD / 1000.0, BillDrawing.drawn("hook", BillDrawing.PAD, its()["paper"], Color("e9e5d6")), null, false, Color("e9e5d6"))
	paper.name = "Paper"
	_hook.add_child(paper)
	_hook_says = JSON.stringify(its()["paper"])
	_add_spot(_hook, PAPER, AABB(Vector3(-0.053, -0.075, -0.01), Vector3(0.106, 0.150, 0.03)), 0.10, 2.1)


## The hook goes through it a finger's width under its upper edge.
static func on_hook(face: Basis, hook: Vector3) -> Transform3D:
	return Transform3D(face * Basis(Vector3.BACK, 0.05), hook + face * Vector3(0.004, -0.056, 0.016))


func _open_paper() -> void:
	paper_sheet.show_paper(its())
	_sounds.play("paper", -6.0)
	_game._desk._show_sheet(paper_sheet)


func _on_way(way: String) -> void:
	match way:
		"call":
			_game._desk._close_sheet()
			_game._places.spring.call_up(TOMAS)
			return
		"off":
			_game._desk._close_sheet()
			_hud.say(_say("off_how"), 9.0)
			_game._pc._sit_down(OfficePlay.PC)
			return
	var reply: Dictionary = _host.submit(BillWayCommand.new(way))
	if not bool(reply["ok"]):
		paper_sheet.show_result(str(reply["text"]))
		return
	_game._save()
	match way:
		Bill.REMINDER:
			_sounds.play("pencil_write", -6.0)
			paper_sheet.show_result(str(reply["text"]))
		Bill.SLICES:
			_game._desk._close_sheet()
			_game._places.spring.say_no_more(TOMAS, _texts(reply))
		Bill.LET_GO:
			_sounds.play("pencil_line", -4.0)
			_sounds.play("paper_tear", -6.0)
			_game._desk._close_sheet()
			_hud.say(_say("crossed", {"sum": SchoolWork.kr(int(its()["sum"]))}), 8.0)
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# Who sits there

func _view(sits: bool) -> TomasView:
	var view := TomasView.new()
	view.who = ClinicPeople.Who.TOMAS_SITS if sits else ClinicPeople.Who.TOMAS
	view.name = "Tomas"
	view.player = _player.camera()
	return view


func _stands_in_the_door() -> void:
	_tomas = _view(false)
	var at: Vector3 = (_play.room as OfficeRoom).place_of("StandMicke").origin
	_tomas.transform = Transform3D(Basis(Vector3.UP, _towards_us(at)), at)
	_turning = 0.0
	_faces.call_deferred()
	_play.room.add_child(_tomas)
	_play.add_person(TOMAS, _tomas, _name())
	_play.make_solid(TOMAS, 0.34)


func _towards_us(from: Vector3) -> float:
	var to: Vector3 = _play.room.to_local(_player.global_position) - from
	return atan2(to.x, to.z)


## He has come to see whoever is there. The player is put in the room after he is.
func _faces() -> void:
	if is_instance_valid(_tomas) and _tomas.is_inside_tree():
		_tomas.rotation.y = _towards_us(_tomas.position)


## His head follows on its own. When that is not enough he turns round, and not for every step somebody takes.
func _turns(delta: float) -> void:
	if not is_instance_valid(_tomas):
		return
	var off: float = angle_difference(_tomas.rotation.y, _towards_us(_tomas.position))
	if absf(off) > 0.75:
		_turning = minf(_turning + delta * 3.0, 1.0)
	elif absf(off) < 0.08:
		_turning = 0.0
	_tomas.rotation.y += off * (1.0 - exp(-3.2 * _turning * delta))


## The desk is cleared for it, and the chair from under the hood is his.
func _lay_the_table() -> void:
	var desk: Node3D = _play.room.get_node("Desk") as Node3D
	_table = Node3D.new()
	_table.name = "BillTable"
	desk.add_child(_table)
	if _is_bag_evening():
		var seat := Node3D.new()
		seat.name = "Seat"
		seat.transform = SEAT
		_table.add_child(seat)
		seat.add_child((load("res://assets/models/hood_chair.glb") as PackedScene).instantiate())
		_tomas = _view(true)
		seat.add_child(_tomas)
		_light_him()
		_play.add_person(TOMAS, _tomas, _name())
		_play.make_solid(TOMAS, 0.40)
		_bag = (load("res://assets/models/tomas_bag.glb") as PackedScene).instantiate() as Node3D
		_bag.name = "Bag"
		_bag.transform = BAG_AT
		_table.add_child(_bag)
		_spots[BAG] = _add_spot(_bag, BAG, AABB(Vector3(-0.16, 0.0, -0.09), Vector3(0.32, 0.26, 0.18)), 0.10)
		for pile: String in BillBag.PILES:
			_lay_label(pile)
	CableMath.look_round(_table)


## The lamp is in front of him and the ceiling light far behind, so from where we stand he was a black shape. This is what the wall beside him
## throws back: weak, without shadow or shine, and seen by nothing in the room but him.
func _light_him() -> void:
	for mesh: Node in _tomas.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers |= VisitorView.OWN_LAYER
	var light := OmniLight3D.new()
	light.name = "WallBounce"
	light.light_color = Color("e6d3b4")
	light.light_energy = 0.9
	light.light_specular = 0.0
	light.light_volumetric_fog_energy = 0.0
	light.light_indirect_energy = 0.0
	light.light_cull_mask = VisitorView.OWN_LAYER
	light.shadow_enabled = false
	light.omni_range = 3.2
	light.omni_attenuation = 0.8
	light.position = WALLS_AT
	_table.add_child(light)


func _lay_label(pile: String) -> void:
	var label := DrawnPaper.make(BillDrawing.NOTE / 1000.0, BillDrawing.drawn("pile", BillDrawing.NOTE, {"id": pile, "text": ""}, Color("efe9d2")), null, false, Color("efe9d2"))
	label.name = "Label_" + pile
	_table.add_child(label)
	label.transform = Transform3D(Basis(Vector3.UP, {"week": 0.03, "wait": -0.05, "away": 0.02}[pile]) * LYING, Vector3(float(COLUMNS[pile]) - 0.012, TOP + 0.0014, LABEL_AT))
	_labels[pile] = label
	var place := Node3D.new()
	place.name = "Pile_" + pile
	_table.add_child(place)
	place.position = Vector3(float(COLUMNS[pile]), TOP, 0.0)
	_spots[PILE + pile] = _add_spot(place, PILE + pile, AABB(Vector3(-0.118, -0.01, -0.11), Vector3(0.236, 0.05, 0.46)), 0.11)


## What is always on the desk has been moved out of the way while he sits there.
func _clear_the_desk(cleared: bool) -> void:
	var desk: Node3D = _play.room.get_node("Desk") as Node3D
	for thing: String in ["Clipboard", "Mug", "Plugs"]:
		if desk.has_node(thing):
			(desk.get_node(thing) as Node3D).visible = not cleared
	if _play.room.has_node("ZebFolder"):
		(_play.room.get_node("ZebFolder") as Node3D).visible = not cleared
	var lamp := desk.get_node_or_null("DeskLight") as OmniLight3D
	if lamp != null:
		if _lamp_energy < 0.0:
			_lamp_energy = lamp.light_energy
		lamp.light_energy = _lamp_energy * (LAMP if cleared else 1.0)
	if not cleared:
		return
	for paper: Node in _play.room.get_children() + desk.get_children():
		if str(paper.name) in ["Errand_letters", "Errand_paper", "Errand_how"]:
			(paper as Node3D).visible = false


func _show_table() -> void:
	var now: Dictionary = _bag_now()
	_clear_the_desk(true)
	if _is_bag_evening():
		if _tomas != null:
			_tomas.has_cap_on = bool(its()["hat"])
		_show_bag(now)
		_write_labels(now)
		_show_letters(now)
		_show_form(now)
	if _has_paid_here():
		_lay_down_money()
	_answer_to()


func _show_bag(now: Dictionary) -> void:
	var left: int = int(now.get("left", 13)) if _stage() == Bill.HERE else 13
	var post: Node3D = _bag.find_child("Post", true, false) as Node3D
	if post != null:
		post.visible = left > 0
		post.position.y = -0.055 * (1.0 - clampf(float(left) / 13.0, 0.0, 1.0))


func _write_labels(now: Dictionary) -> void:
	for pile: String in _labels:
		var text: String = str(now.get("slip", _words()["piles"][pile])) if pile == BillBag.WEEK else str(_words()["piles"][pile])
		var label: DrawnPaper = _labels[pile]
		if str((label.face as BillDrawing).words["text"]) != text:
			if str((label.face as BillDrawing).words["text"]) != "" and pile == BillBag.WEEK:
				_sounds.play("pencil_write", -9.0)
			(label.face as BillDrawing).words = {"id": pile, "text": text}
			label.draw_again()
		label.visible = _stage() == Bill.HERE


# ---------------------------------------------------------------------------
# The envelopes

## What is out of the bag lies where it has been laid, and what has just been taken out is in the hands.
func _show_letters(now: Dictionary) -> void:
	if _stage() != Bill.HERE:
		return
	var letters: Dictionary = now["letters"]
	for id: String in its()["read"]:
		if _is_his(id):
			if _pieces.has(id) and _held != id:
				_pieces[id].visible = false
			continue
		var piece: Node3D = _piece(id, str(letters[id]["front"]))
		_write_letter(piece, id, letters[id])
	for pile: String in BillBag.PILES:
		var here: Array = _in_pile(pile)
		var step: float = STEP if here.size() < 2 else minf(STEP, LONGEST / float(here.size() - 1))
		for i: int in here.size():
			_lies(here[i], Vector3(float(COLUMNS[pile]) + _aside(here[i]), 0.0022 * float(i), COLUMN_AT + step * float(i)), step)
	var ours: int = 0
	for id: String in its()["read"]:
		if BillBag.OURS.has(id) and id != "remind" and bool(its()["hat"]):
			_lies(id, LOOSE + Vector3(0.02 * float(ours), 0.0022 * float(ours), -0.012 * float(ours)), STEP)
			ours += 1
		elif _is_loose(id):
			_lies(id, LOOSE, STEP)


static func _is_his(id: String) -> bool:
	return (Bill.value("his_own") as Array).has(id)


func _in_pile(pile: String) -> Array:
	return (its()["read"] as Array).filter(func(id: String) -> bool: return str((its()["piles"] as Dictionary).get(id, "")) == pile and not (bool(its()["hat"]) and BillBag.OURS.has(id) and id != "remind"))


func _is_loose(id: String) -> bool:
	return not _is_his(id) and not (its()["piles"] as Dictionary).has(id)


## Nobody lays two of them down in line.
static func _aside(id: String) -> float:
	return (float(hash(id) % 100) / 100.0 - 0.5) * 0.012


static func _askew(id: String) -> float:
	return (float(hash(id + "x") % 100) / 100.0 - 0.5) * 0.085


## One envelope and its letter, as one thing that is moved together. It is made when it comes out of the bag.
func _piece(id: String, front: String) -> Node3D:
	if _pieces.has(id):
		return _pieces[id]
	var piece := Node3D.new()
	piece.name = "Piece_" + id
	_table.add_child(piece)
	var mm: Vector2 = BillDrawing.envelope_mm(id)
	var colour: Color = BillDrawing.LOOKS[BillDrawing.look_of(id)][1]
	var words: Dictionary = {"id": id, "from": front, "to": str(Bill.value("names")["his_firm"])}
	var envelope := EnvelopeView.make(mm / 1000.0, BillDrawing.drawn("front", mm, words, colour), BillDrawing.drawn("back", mm, words, colour), colour)
	envelope.name = "Envelope"
	piece.add_child(envelope)
	envelope.transform = _envelope_home()
	var spot: Interactable = _add_spot(piece, ENVELOPE + id, AABB(Vector3(-mm.x * 0.0005, -0.004, -mm.y * 0.0005), Vector3(mm.x, 24.0, mm.y) * 0.001), 0.016)
	_spots[ENVELOPE + id] = spot
	_pieces[id] = piece
	return piece


static func _envelope_home() -> Transform3D:
	return Transform3D(LYING, Vector3(0, 0.0018, 0))


func _envelope(id: String) -> EnvelopeView:
	return _pieces[id].get_node("Envelope") as EnvelopeView


func _letter(id: String) -> DrawnPaper:
	return _pieces[id].get_node_or_null("Letter") as DrawnPaper


func _write_letter(piece: Node3D, id: String, says: Dictionary) -> void:
	if piece.has_node("Letter"):
		return
	var mm: Vector2 = BillDrawing.letter_mm(id)
	var colour: Color = BillDrawing.LOOKS[BillDrawing.look_of(id)][2]
	var letter := DrawnPaper.make(mm / 1000.0, BillDrawing.drawn("letter", mm, {"id": id, "from": says["front"], "date": says["date"], "lines": says["lines"]}, colour), null, true, colour)
	letter.name = "Letter"
	piece.add_child(letter)
	letter.fold = 1.0
	letter.transform = _envelope_home()
	letter.visible = false           # in its envelope


func _lies(id: String, at: Vector3, step: float) -> void:
	var piece: Node3D = _pieces[id]
	piece.visible = true
	var there := Transform3D(Basis(Vector3.UP, _askew(id)), at + Vector3(0, TOP, 0))
	if _held == id:
		piece.transform = there      # where it goes back to
		return
	if piece.get_meta("moves", false):
		return
	piece.transform = there
	# Only what is seen of it past the next one, along its upper edge.
	var size: Vector2 = BillDrawing.envelope_mm(id) / 1000.0
	var spot: Interactable = _spots[ENVELOPE + id]
	spot.position = Vector3(0, 0.004, -size.y * 0.5 + step * 0.5)
	spot.rest_box = AABB(Vector3(-size.x * 0.5, -0.006, -step * 0.5), Vector3(size.x, 0.014, step))


func _add_spot(on: Node3D, target: String, box: AABB, radius: float, reach: float = 2.1) -> Interactable:
	var spot := Interactable.new()
	spot.name = "Use"
	spot.kind = "thing"
	spot.target = target
	spot.radius = radius
	spot.reach = reach
	spot.priority = 0
	on.add_child(spot)
	spot.position = box.get_center()
	spot.rest_box = AABB(box.position - box.get_center(), box.size)
	return spot


## What answers to a click now: a pile only while there is something to lay in it, and what lies there only when the hands are free.
func _answer_to() -> void:
	var here: bool = _stage() == Bill.HERE and not bool(its()["hat"])
	for target: String in _spots:
		var spot: Interactable = _spots[target]
		if not is_instance_valid(spot):
			continue
		if target.begins_with(PILE):
			spot.enabled = here and _is == Is.CARRIED
		elif target.begins_with(ENVELOPE):
			spot.enabled = here and _held == "" and spot.is_visible_in_tree()
		elif target == BAG:
			spot.enabled = here and _held == ""
		elif target == FORM:
			spot.enabled = here and _held == "" and bool(_bag_now()["can_invoice"])


# ---------------------------------------------------------------------------
# His pad and the first invoice he writes himself

func _show_form(now: Dictionary) -> void:
	var there: bool = _stage() == Bill.HERE and not (now["pad_lines"] as Array).is_empty()
	if there and not _table.has_node("Pad"):
		var pad := DrawnPaper.make(BillDrawing.PAD / 1000.0, BillDrawing.drawn("pad", BillDrawing.PAD, {"lines": now["pad_lines"]}, Color("e8e2cf")), null, false, Color("e8e2cf"))
		pad.name = "Pad"
		_table.add_child(pad)
		pad.transform = Transform3D(Basis(Vector3.UP, 0.12) * LYING, PAD_LIES + Vector3(0, TOP + 0.009, 0))
		var pages := MeshInstance3D.new()
		var block := BoxMesh.new()
		block.size = Vector3(0.104, 0.147, 0.008)
		pages.mesh = block
		var white := StandardMaterial3D.new()
		white.albedo_color = Color("d9d3c0")
		white.roughness = 0.95
		pages.material_override = white
		pages.position.z = -0.0046
		pad.add_child(pages)
		var labels: Dictionary = _words()["invoice"]["labels"]
		var form := DrawnPaper.make(BillDrawing.A5 / 1000.0, BillDrawing.drawn("blank", BillDrawing.A5, {"title": _words()["invoice"]["title"], "labels": labels.values()}, Color("f0ede2")), null, false, Color("f0ede2"))
		form.name = "Form"
		_table.add_child(form)
		form.transform = Transform3D(Basis(Vector3.UP, -0.10) * LYING, FORM_LIES + Vector3(0, TOP + 0.0014, 0))
		var place := Node3D.new()
		_table.add_child(place)
		place.position = (PAD_LIES + FORM_LIES) * 0.5 + Vector3(0, TOP + 0.01, 0)
		_spots[FORM] = _add_spot(place, FORM, AABB(Vector3(-0.15, -0.01, -0.10), Vector3(0.30, 0.03, 0.20)), 0.07)
		if _has_sat:
			_sounds.play_at("paper", pad.global_position, -4.0)
	if _table.has_node("Form"):
		(_table.get_node("Form") as Node3D).visible = bool(now["can_invoice"])


func _open_form() -> void:
	form_sheet.show_form(_bag_now()["pad_lines"] as Array)
	_game._desk._show_sheet(form_sheet)


func _on_invoice(to: String, what: String, hours: int, each: int, days: int) -> void:
	var reply: Dictionary = _host.submit(BillInvoiceCommand.new(to, what, hours, each, days))
	if not bool(reply["ok"]):
		form_sheet.show_result(reply)
		return
	_sounds.play("pencil_write", -5.0)
	_game._desk._close_sheet()
	_game._save()
	_says(reply)
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# What he says

static func _texts(reply: Dictionary) -> Array:
	return (reply.get("says", []) as Array).map(func(one: Dictionary) -> String: return str(one["text"]))


## Without having been asked, over what is on the table.
func _says(reply: Dictionary) -> void:
	var texts: Array = _texts(reply)
	if not texts.is_empty():
		_play.say_aloud(TOMAS, " ".join(PackedStringArray(texts)))


func talk() -> void:
	if _stage() == Bill.DOOR:
		var heard: bool = bool(its()["on_phone"])
		var opening: Array = []
		if heard:
			for text: String in Bill.words()["door"][TOMAS]:
				opening.append(text.format({"sum": SchoolWork.kr(int(its()["sum"]))}))
		else:
			opening = _texts(_host.submit(BillDoorCommand.new("")))
		_game._places.talks.begin_lines(TALK, _tomas, _name(), TOMAS, opening, _door_choices)
		return
	var opening: Array = []
	if _stage() == Bill.COMES or not _has_sat and _stage() == Bill.HERE and not bool(its()["hat"]):
		var reply: Dictionary = _host.submit(BillBagCommand.new("sit"))
		if not bool(reply["ok"]):
			_hud.say(str(reply["text"]), 6.0)
			return
		opening = _texts(reply)
		_game._save()
	elif bool(its()["hat"]):
		opening = [str(_words()["owe"])]
	else:
		var now: Dictionary = _bag_now()
		opening = [str(_words()["asks"]["lay" if not (now["in_hand"] as Array).is_empty() else "more" if str(now["next"]) != "" else "done"])]
	_has_sat = true
	_game._places.talks.begin_lines(TALK, _tomas, _name(), TOMAS, opening, _bag_choices)


func _heard() -> Array:
	return _texts(_game._places.talks.answer)


func _door_choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _stage() == Bill.DOOR:
		out.append({"id": "take", "text": str(Bill.words()["door"]["take"]["say"]), "command": BillDoorCommand.new("take").to_dict(), "after": _heard})
	return out


func _bag_choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _stage() != Bill.HERE:
		return out
	var now: Dictionary = _bag_now()
	for line: String in now["lines"]:
		out.append({"id": line, "text": str(now["say"][line]), "command": BillBagCommand.new("owe" if bool(its()["hat"]) else "say", line).to_dict(), "after": _heard})
	if bool(now["can_invoice"]):
		out.append({"id": "form", "text": str(_words()["write_one"]), "then": func() -> void: _next = _open_form})
	return out


## What the button says that ends a talk with him.
func leave_word(id: String) -> String:
	return _say("leaves") if id == TALK and _stage() == Bill.OVER else ""


func _on_talk_ended(id: String) -> void:
	if _is_on_his_way:
		_comes_in.call_deferred()
		return
	if id != TALK or not _play.is_here():
		return
	_game._save()
	if _next.is_valid():
		var next: Callable = _next
		_next = Callable()
		next.call_deferred()
		return
	if _stage() == Bill.OVER and _tomas != null:
		_he_goes()
	_game._steps._refresh_guide()


## He was called from this room and comes the same evening. The time until half past six passes while it is dark.
func _comes_in() -> void:
	while _game._day_busy:
		await _game.get_tree().process_frame
	if _play.room == null or not _is_on_his_way:
		return
	await _game._evenings._behind_a_card(_say("comes_in"), 1.6, ["glass_door_open", "glass_door_shut"], func() -> void:
		_is_on_his_way = false
		change())
	_game._steps._refresh_guide()


## With the bag and what was in it. The money he laid down stays.
func _he_goes() -> void:
	_goes = true
	await _game._evenings._behind_a_card("", 0.5, ["glass_door_open", "glass_door_shut"], func() -> void:
		if _play.room == null:
			return
		if _play.people.has(TOMAS):
			_play._gone(TOMAS)
		_tomas = null
		_bag = null
		_pieces.clear()
		_spots.clear()
		_labels.clear()
		if _table != null:
			_table.queue_free()
			_table = null
		_goes = false
		_clear_the_desk(false)
		if _has_paid_here():
			_lay_the_table()
			_lay_down_money())
	_goes = false
	_game._steps._refresh_guide()


func _lay_down_money() -> void:
	if _table == null or _table.has_node("Money"):
		return
	var money := Node3D.new()
	money.name = "Money"
	_table.add_child(money)
	money.position = LOOSE + Vector3(0.03, TOP + 0.010 if _bag != null else TOP + 0.001, -0.004)
	var luck := RandomNumberGenerator.new()
	luck.seed = 798
	for i: int in NOTES.size():
		var colour := Color(str(NOTES[i][1]))
		var note := DrawnPaper.make(NOTE, BillDrawing.drawn("money", BillDrawing.MONEY, {"value": NOTES[i][0]}, colour), null, false, colour)
		money.add_child(note)
		note.transform = Transform3D(Basis(Vector3.UP, luck.randf_range(-0.22, 0.22)) * LYING, Vector3(0.017 * float(i) - 0.04, 0.0013 * float(i), luck.randf_range(-0.008, 0.008)))
	if _bag != null:
		_sounds.play_at("paper", money.global_position, -3.0)


# ---------------------------------------------------------------------------
# With the hands

func is_held() -> bool:
	return _held != ""


## Out of the bag and up before the eyes, with the side that has the sender on it.
func _take_out() -> void:
	var now: Dictionary = _bag_now()
	var id: String = str(now["next"])
	if id == "":
		return
	var piece: Node3D = _piece(id, str(now["front"]))
	piece.visible = true
	piece.transform = BAG_AT * Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.1), Vector3(0.0, 0.18, 0.0))
	var size: Vector2 = BillDrawing.envelope_mm(id) / 1000.0
	_held = id
	_is = Is.HIS if bool(now["his_next"]) else Is.OUTSIDE
	_waits = HE_WAITS
	hand.take(_envelope(id), size, _envelope_home(), 0.34, 0.03)
	_sounds.play("kraft_fold", -8.0)
	_sounds.play("paper", -6.0)
	_hud.hold_speech(false)
	_answer_to()
	_game._steps._refresh_guide()


## It is from the hospital. He lays his hand on it, and it goes into his jacket.
func _he_keeps() -> void:
	var id: String = _held
	_is = Is.OPENING
	var reply: Dictionary = _host.submit(BillBagCommand.new("keep", id))
	if not bool(reply["ok"]):
		_is = Is.OUTSIDE
		return
	var envelope: EnvelopeView = _envelope(id)
	_tomas.look_at_player(false)
	_tomas.hold_at(envelope.global_position)
	await _game.get_tree().create_timer(0.55).timeout
	if _tomas == null or not is_instance_valid(envelope):
		return
	_says(reply)
	hand.let_go()
	var from: Transform3D = envelope.global_transform
	var tween: Tween = envelope.create_tween()
	tween.tween_method(func(at: float) -> void:
		var chest := Transform3D(_tomas.global_basis * Basis(Vector3.RIGHT, -0.3), _tomas.click_spot().global_position)
		envelope.global_transform = from.orthonormalized().interpolate_with(chest, at)
		_tomas.hold_at(envelope.global_position), 0.0, 1.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		_pieces[id].visible = false
		envelope.transform = _envelope_home()
		_tomas.hold_at(Vector3.INF)
		_sounds.play_at("paper", _tomas.global_position + Vector3.UP, -8.0)
		_is_free())


func _is_free() -> void:
	_held = ""
	_is = Is.NOTHING
	_hud.hold_speech(false)
	_game._save()
	change()
	_game._steps._refresh_guide()


## It is turned over, slit open, and what is in it is drawn out and unfolded. The envelope goes to the table by itself.
func _open() -> void:
	var id: String = _held
	var reply: Dictionary = _host.submit(BillBagCommand.new("open", id))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_is = Is.OPENING
	var envelope: EnvelopeView = _envelope(id)
	var letter: DrawnPaper = _letter(id)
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
	_tween.tween_callback(func() -> void:
		_is_out(id)
		_says(reply))


func _is_out(id: String) -> void:
	hand.let_go()
	_back_to_the_table(_envelope(id), _pieces[id], _envelope_home(), 0.5)
	_envelope(id).create_tween().tween_property(_envelope(id), "opened", 0.0, 0.5)
	_reads(id)


func _reads(id: String) -> void:
	var letter: DrawnPaper = _letter(id)
	letter.visible = true
	hand.take(letter, letter.paper_size, _envelope_home())
	letter.create_tween().tween_property(letter, "fold", 0.0, UNFOLD).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_is = Is.READING
	_answer_to()
	_game._save()
	_game._steps._refresh_guide()


func _back_to_the_table(what: Node3D, on: Node3D, home: Transform3D, seconds: float) -> void:
	var from: Transform3D = what.global_transform
	what.create_tween().tween_method(func(at: float) -> void: what.global_transform = from.orthonormalized().interpolate_with(on.global_transform * home, at), 0.0, 1.0, seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The letter as it comes out of the envelope that is held up.
func _draw_out() -> void:
	if _is != Is.OPENING or _held == "" or not _pieces.has(_held) or _letter(_held) == null or not _letter(_held).visible or not hand.is_holding():
		return
	var letter: DrawnPaper = _letter(_held)
	var high: float = letter.paper_size.y * 0.5
	letter.global_transform = hand.frame() * Transform3D(Basis.IDENTITY, Vector3(0, -high * 0.5 + _out * high * 0.96, 0.0024))


## Held low, so that the table is seen over it.
func _carry_it() -> void:
	var letter: DrawnPaper = _letter(_held)
	_is = Is.CARRIED
	hand.take(letter, letter.paper_size, _envelope_home(), 0.30, -0.30, 0.44)
	_sounds.play("paper", -9.0)
	_answer_to()
	_game._steps._refresh_guide()


func _lay(pile: String) -> void:
	var id: String = _held
	var letter: DrawnPaper = _letter(id)
	var from: Transform3D = letter.global_transform
	var reply: Dictionary = _host.submit(BillBagCommand.new("lay", id, pile))     # the table is laid out again by it, and _lies() knows that this one is held
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	hand.let_go()
	letter.global_transform = from
	_into_its_envelope(id)
	_says(reply)
	_is_free()


func _into_its_envelope(id: String) -> void:
	var letter: DrawnPaper = _letter(id)
	_back_to_the_table(letter, _pieces[id], _envelope_home(), 0.42)
	var tween: Tween = letter.create_tween()
	tween.tween_property(letter, "fold", 1.0, 0.30)
	tween.tween_interval(0.12)
	tween.tween_callback(func() -> void:
		letter.visible = false
		_sounds.play_at("paper", _pieces[id].global_position, -6.0))


## The hospital's two are his. When they have been read they are given back to him.
func _give_back() -> void:
	var id: String = _held
	var letter: DrawnPaper = _letter(id)
	hand.let_go()
	_is = Is.OPENING
	var from: Transform3D = letter.global_transform
	letter.create_tween().tween_property(letter, "fold", 1.0, 0.3)
	var tween: Tween = letter.create_tween()
	tween.tween_method(func(at: float) -> void:
		if _tomas != null:
			letter.global_transform = from.orthonormalized().interpolate_with(Transform3D(_tomas.global_basis, _tomas.click_spot().global_position), at), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		letter.visible = false
		_pieces[id].visible = false
		_is_free())


## True when something was in the hands. What has been opened and has no pile is laid at the edge of the table, and the rest goes back to where it came from.
func put_back() -> bool:
	if _held == "":
		return false
	match _is:
		Is.OPENING, Is.HIS:
			return true
		Is.OUTSIDE:
			hand.put_back()
			_sounds.play("paper", -7.0)
		Is.READING, Is.CARRIED:
			if _is_his(_held):
				_give_back()
				return true
			var letter: DrawnPaper = _letter(_held)
			var id: String = _held
			var from: Transform3D = letter.global_transform
			hand.let_go()
			letter.global_transform = from
			_into_its_envelope(id)
			_is_free()
	return true


## An envelope that nobody opened is in the bag again.
func _on_put_down() -> void:
	if _held != "" and _pieces.has(_held) and not (its()["read"] as Array).has(_held):
		_pieces[_held].visible = false
	_is_free()


func click() -> bool:
	match _is:
		Is.OUTSIDE:
			if hand.is_up():
				_open()
			return true
		Is.OPENING, Is.HIS:
			return true
		Is.READING:
			if hand.is_up():
				if _is_his(_held):
					_give_back()
				else:
					_carry_it()
			return true
	return false


func paper_prompt() -> Array:
	match _is:
		Is.OUTSIDE:
			return [_say("open"), true, _say("back_in")] if not hand.is_on_its_way_down() else ["", false, ""]
		Is.OPENING, Is.HIS:
			return ["", false, ""]
		Is.READING:
			return [_say("to_him" if _is_his(_held) else "to_table"), true, "" if _is_his(_held) else _say("back")]
	return []


func on_process(delta: float) -> void:
	if _stage() == Bill.DOOR:
		_turns(delta)
	if _table != null and (_is_bag_evening() or _goes):
		_clear_the_desk(true)       # others lay their papers out again when something changes
	if hand == null or _held == "" and not hand.is_holding():
		return
	hand.process(delta)
	_draw_out()
	if _is == Is.HIS and hand.is_up():
		_waits -= delta
		if _waits <= 0.0:
			_he_keeps()


# ---------------------------------------------------------------------------
# What can be clicked, and the card

func prompt(target: Interactable, free_hands: String) -> Array:
	if its().is_empty():
		return []
	if _is == Is.CARRIED:
		var front: String = str(_bag_now()["letters"][_held]["front"])
		if target.kind == "thing" and target.target.begins_with(PILE):
			return [str(_words()["room"]["lay"][target.target.trim_prefix(PILE)]), true, _say("back")]
		return [_say("hold", {"front": front}), false, _say("back")]
	if target.kind != "thing":
		return []
	if target.target == PAPER:
		return [_say("paper"), free_hands == "", free_hands]
	var now: Dictionary = _bag_now()
	if target.target == BAG:
		if str(now["next"]) == "":
			return [_say("empty"), false, ""]
		if not (now["in_hand"] as Array).is_empty():
			return [_say("lay_first"), false, ""]
		return [_say("take" if int(now["left"]) > 1 else "take_last"), free_hands == "", free_hands]
	if target.target == FORM:
		return [_say("form"), free_hands == "", free_hands]
	if target.target.begins_with(ENVELOPE):
		var id: String = target.target.trim_prefix(ENVELOPE)
		return [_say("unlaid") if _is_loose(id) else _say("read", {"front": str(now["letters"][id]["front"])}), free_hands == "", free_hands]
	return []


func use(target: Interactable) -> bool:
	if its().is_empty():
		return false
	if _is == Is.CARRIED:
		if target.kind == "thing" and target.target.begins_with(PILE):
			_lay(target.target.trim_prefix(PILE))
		else:
			_hud.nudge_prompt()
		return true
	if target.kind == "person" and target.target == TOMAS:
		talk()
		return true
	if target.kind != "thing":
		return false
	if target.target == PAPER:
		_open_paper()
	elif target.target == BAG:
		if str(_bag_now()["next"]) == "" or not (_bag_now()["in_hand"] as Array).is_empty():
			_hud.nudge_prompt()
		else:
			_take_out()
	elif target.target == FORM:
		_open_form()
	elif target.target.begins_with(ENVELOPE):
		_held = target.target.trim_prefix(ENVELOPE)
		_sounds.play("paper", -5.0)
		_reads(_held)
	else:
		return false
	return true


## The bag is on the table and he has said why he came. The card and the tags follow what is in the hands then.
func _is_busy() -> bool:
	return _stage() == Bill.HERE and not bool(its()["hat"]) and _has_sat


func step_where(step: String) -> String:
	if step != "bill_bag" or not _is_busy():
		return ""
	match _is:
		Is.OUTSIDE:
			return _say("card_open")
		Is.READING, Is.OPENING, Is.HIS:
			return _say("card_read")
		Is.CARRIED:
			return _say("card_lay")
	var now: Dictionary = _bag_now()
	if not (now["in_hand"] as Array).is_empty():
		return _say("card_unlaid")
	var so_far: String = str(now["so_far"])
	return _say("card_take", {"left": now["left"], "so_far": so_far}) if str(now["next"]) != "" else _say("card_done", {"so_far": so_far})


## As in PlacePlay.marks_for(), or [] when it is not about this.
func marks(target: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if str(target.get("who", "")) != TOMAS or not _is_busy():
		return out
	if _is == Is.CARRIED:
		for pile: String in BillBag.PILES:
			out.append({"text": str(_bag_now()["slip"]) if pile == BillBag.WEEK else str(_words()["piles"][pile]), "at": _labels[pile].global_position + Vector3(0, 0.05, 0), "kind": "thing", "targets": [PILE + pile]})
		return out
	if _held != "":
		return out
	var now: Dictionary = _bag_now()
	if not (now["in_hand"] as Array).is_empty() and _pieces.has(str(now["in_hand"][0])):
		var id: String = str(now["in_hand"][0])
		out.append({"text": _say_mark("letter"), "at": _pieces[id].global_position + Vector3(0, 0.05, 0), "kind": "thing", "targets": [ENVELOPE + id]})
	elif str(now["next"]) != "":
		out.append({"text": _say_mark("bag"), "at": _bag.global_position + Vector3(0, 0.34, 0), "around": _game._steps._around(_bag), "kind": "thing", "targets": [BAG]})
	return out


func _say_mark(key: String) -> String:
	return str(_words()["room"]["marks"][key]).format(Bill.value("names"))


func mark(target: Dictionary) -> Dictionary:
	if str(target.get("kind", "")) != "thing" or str(target.get("thing", "")) != PAPER or _hook == null or not _hook.visible:
		return {}
	return {"text": _say_mark("paper"), "at": _hook.global_position + Vector3(0, 0.10, 0), "around": _game._steps._around(_hook), "kind": "thing", "targets": [PAPER]}
