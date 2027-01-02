class_name SpringPad
extends GamePart
## The price for the three homes, wherever the player sits with it: on the bench in the garage, or on the desk in the office. The pad from Sippbacken lies there with an open
## envelope beside it. The price is written on the pad, and then the paper is put in the envelope with the hands, and the envelope is licked and shut. After that
## nobody opens it before Inger Stavling does. It shows the state and sends commands.

const PAD := "spring_pad"
const ENVELOPE := "spring_envelope"
const MODEL := "res://assets/models/reporter_pad.glb"
const C5 := Vector2(0.229, 0.162)
const A4 := Vector2(0.210, 0.297)
const WHITE := Color("ece9df")
const PAPER := Color("f3f1ea")
const PAGE := Vector2(0.127, 0.1985)
const PAD_HIGH := 0.0125
## Where they lie: [x, z, how it is turned, how high], in the garage as the room counts, and on the desk from the middle of that. On the bench the pad is on the paper
## with the coffee ring, beside the computer, and the envelope on the leads in front of the switch.
const ON_BENCH: Dictionary = {PAD: [0.172, -2.520, -0.40, 0.0135], ENVELOPE: [-0.485, -2.545, -0.10, 0.006]}
const BENCH_TOP := 0.90
const ON_DESK: Dictionary = {PAD: [-0.455, 0.040, 0.14, 0.0], ENVELOPE: [-0.250, 0.012, -0.09, 0.0]}
const HALF_OUT := 0.52                  ## of the letter that stands up out of the envelope before it is pushed down
const SLIDE := 0.55                     ## seconds
const TO_THE_MOUTH := 0.42
const LICK := 0.62
const FLAP := 0.30

enum Is { LYING, HELD, SHUTTING }

var sheet: PriceSheet
var _words: Dictionary = {}
var _garage: Papers
var _office: Papers
var _is: Is = Is.LYING
var _out: float = HALF_OUT
var _tween: Tween


## What lies on the one table or the other.
class Papers:
	extends Node3D

	var pad: Node3D
	var page: DrawnPaper
	var envelope: EnvelopeView
	var envelope_place: Node3D
	var letter: DrawnPaper
	var hand: PaperHand
	var spots: Dictionary[String, Interactable] = {}
	var says: String = ""              ## what is written on them now


func build() -> void:
	_words = GarageGame._read_data("res://data/place_prompts.json")["home"]["price"]
	sheet = PriceSheet.new()
	sheet.write_requested.connect(func(line: String, value: int) -> void: sheet.show_result(_host.submit(WritePadCommand.new(line, value))))
	sheet.offer_requested.connect(func(ids: Array) -> void: sheet.show_result(_host.submit(WriteOfferCommand.new(ids))))
	sheet.put_in.connect(_on_put_in)
	sheet.turned.connect(func() -> void: _sounds.play("page_turn", -9.0))
	sheet.written.connect(func(with_what: String) -> void: _sounds.play({"price": "pencil_write", "rubbed": "pencil_rub", "tick": "pencil_line"}[with_what], -10.0))
	_game._places.add_sheet(sheet)


func its() -> Dictionary:
	return GuideSpring.of(_state)


func _pad() -> Dictionary:
	return _later().get("pad", its().get("pad", {})) as Dictionary


## Whoever writes again some weeks after the winter: see OtherOne. That price is said on the telephone, so no envelope lies there.
func _later() -> Dictionary:
	return its().get("other", {}) as Dictionary


func _is_writing() -> bool:
	return str(its().get("stage", "")) == SpringJob.PAD or _later().has("pad")


## It lies there until the day she opens it.
func _is_shut() -> bool:
	return str(its().get("stage", "")) == SpringJob.SENT and bool(_pad().get("shut", false))


func _say(key: String, values: Dictionary = {}) -> String:
	return str(_words[key]).format(values)


func _has_figures() -> bool:
	return Array(SpringPrice.FIGURES).all(func(figure: String) -> bool: return int(_pad()[figure]) != SpringPrice.EMPTY)


# ---------------------------------------------------------------------------
# What lies there

func on_state() -> void:
	if sheet.is_open:
		if _is_writing():
			sheet.refresh(_pad())
		else:
			sheet.close_sheet()
	if _game._places.is_garage():
		if _garage == null and (_is_writing() or _is_shut()):
			_garage = _lay_out(_game.get_node("Firm") as Node3D, ON_BENCH, BENCH_TOP)
		_show(_garage)


## The office has been entered, or something has changed there. `desk` is what stands in it.
func show_on(desk: Node3D) -> void:
	if not is_instance_valid(_office) and (_is_writing() or _is_shut()):
		_office = _lay_out(desk, ON_DESK, SpringDesk.DESK_TOP)
		desk.set_meta("spring", true)
	_show(_office)


## The player goes, with whatever was in their hands left where it lay.
func leave() -> void:
	if _tween != null:
		_tween.kill()
	_tween = null
	var there: Papers = _here()
	if _is != Is.LYING and there != null:
		there.hand.drop()
		_lies(there)
		_player.carrying = false
	_is = Is.LYING


func _here() -> Papers:
	var there: Papers = _garage if _game._places.is_garage() else _office
	return there if is_instance_valid(there) else null


func _lay_out(on: Node3D, where: Dictionary, high: float) -> Papers:
	var papers := Papers.new()
	papers.name = "SpringPrice"
	on.add_child(papers)
	papers.pad = Node3D.new()
	papers.pad.name = "Pad"
	papers.add_child(papers.pad)
	papers.pad.transform = _at(where[PAD], high)
	var model := (load(MODEL) as PackedScene).instantiate() as Node3D
	papers.pad.add_child(model)
	model.transform = Transform3D(SpringDesk.LYING, Vector3(0, PAD_HIGH, 0))
	papers.page = DrawnPaper.make(PAGE, SpringDrawing.make("price_page", PAGE * 1000.0, _on_the_page(), PriceSheet.PAPER), null, false, PriceSheet.PAPER)
	papers.page.name = "Page"
	model.add_child(papers.page)
	papers.page.position = Vector3(0, HomePad.PAGE_AT.y - PAGE.y * 0.5, 0.0006)
	papers.spots[PAD] = _add_spot(papers.pad, PAD, AABB(Vector3(-0.0635, -0.004, -0.10), Vector3(0.127, 0.03, 0.20)))
	papers.envelope_place = Node3D.new()
	papers.envelope_place.name = "Envelope"
	papers.add_child(papers.envelope_place)
	papers.envelope_place.transform = _at(where[ENVELOPE], high)
	var address: Dictionary = {"from": str(_firm()["name"])}
	papers.envelope = EnvelopeView.make(C5, SpringDrawing.make("our_front", SpringDrawing.C5, address, WHITE), SpringDrawing.make("our_back", SpringDrawing.C5, address, WHITE), WHITE)
	papers.envelope_place.add_child(papers.envelope)
	papers.spots[ENVELOPE] = _add_spot(papers.envelope_place, ENVELOPE, AABB(Vector3(-C5.x * 0.5, -0.005, -C5.y * 0.5), Vector3(C5.x, 0.03, C5.y)))
	papers.hand = PaperHand.new()
	papers.hand.name = "PaperHand"
	papers.add_child(papers.hand)
	papers.hand.setup(_player.camera())
	papers.hand.put_down.connect(_on_put_down)
	_lies(papers)
	return papers


static func _at(where: Array, high: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(where[2])), Vector3(float(where[0]), high + float(where[3]), float(where[1])))


func _add_spot(on: Node3D, target: String, box: AABB) -> Interactable:
	var spot := Interactable.new()
	spot.name = "Use"
	spot.kind = "thing"
	spot.target = target
	spot.radius = 0.055
	spot.reach = 2.2
	on.add_child(spot)
	spot.position = box.get_center()
	spot.rest_box = AABB(box.position - box.get_center(), box.size)
	return spot


## Open it lies on its face, with the flap up on the table. Shut it lies with the address up.
func _envelope_home() -> Transform3D:
	return Transform3D(SpringDesk.LYING * (Basis.IDENTITY if _is_shut() else Basis(Vector3.UP, PI)), Vector3(0, 0.0036, 0))


func _lies(papers: Papers) -> void:
	papers.envelope.transform = _envelope_home()
	papers.envelope.opened = 0.0 if _is_shut() else 1.0
	if papers.letter != null:
		papers.letter.visible = false


func _show(papers: Papers) -> void:
	if papers == null or not is_instance_valid(papers):
		return
	var there: bool = _is_writing() or _is_shut()
	papers.visible = there
	papers.pad.visible = _is_writing()
	papers.spots[PAD].enabled = _is_writing()
	papers.envelope_place.visible = not _later().has("pad")
	papers.spots[ENVELOPE].enabled = papers.envelope_place.visible and there and _is == Is.LYING
	if there and _is == Is.LYING:
		_lies(papers)
	var says: String = str(_on_the_page())
	if _is_writing() and papers.says != says:
		papers.says = says
		(papers.page.face as SpringDrawing).words = _on_the_page()
		papers.page.draw_again()
	if _game._places.is_garage():
		_things[PAD] = papers.pad
		_things[ENVELOPE] = papers.envelope_place


## What the pad shows from a distance: the four things that cost, and what has been written beside them.
func _on_the_page() -> Dictionary:
	var rows: Array = []
	for one: Dictionary in _pad().get("lines", []) as Array:
		rows.append([str(one["name"]), int(one["value"]), str(one["unit"])])
	return {"rows": rows}


# ---------------------------------------------------------------------------
# What can be clicked

func prompt_for(target: Interactable, free_hands: String) -> Array:
	if target.kind != "thing" or its().is_empty():
		return []
	match target.target:
		PAD:
			return [str(SpringMoney.words("other")["pad"]["prompt"]) if _later().has("pad") else _say("pad"), free_hands == "", free_hands]
		ENVELOPE:
			if _is_shut():
				return [_say("envelope_shut"), true, ""]
			return [_say("envelope"), free_hands == "", free_hands] if _has_figures() else [_say("envelope_open"), false, _say("envelope_first")]
	return []


func use(target: Interactable) -> bool:
	if target.kind != "thing" or not target.target in [PAD, ENVELOPE] or its().is_empty():
		return false
	if target.target == PAD:
		open()
	elif _is_shut():
		_hud.say(_shut_words(), 6.0)
	elif _has_figures():
		_take()
	else:
		_hud.nudge_prompt()
	return true


func _shut_words() -> String:
	return str(SpringPrice.value("pad")["shut_done"]).format({"date": str(its()["dates"]["open"])})


func open() -> void:
	_sounds.play("paper", -8.0)
	sheet.show_price(_pad(), str(_firm()["name"]), str(GameDate.of(int(_firm()["day"]))["text"]), _words)
	_game._desk._show_sheet(sheet)


## The button on the sheet: it is put in with the hands.
func _on_put_in() -> void:
	if _later().has("pad"):
		_game._desk._close_sheet()      # it is only laid down
		_game._steps._refresh_guide()
		return
	if not _has_figures():
		sheet.show_result(_host.submit(ShutEnvelopeCommand.new()))   # it says what is missing
		return
	_game._desk._close_sheet()
	_take()


# ---------------------------------------------------------------------------
# Into the envelope

func is_held() -> bool:
	return _is != Is.LYING


func _take() -> void:
	var here: Papers = _here()
	if here == null or _is != Is.LYING:
		return
	if here.letter != null:
		here.letter.queue_free()
	here.letter = DrawnPaper.make(A4, SpringDrawing.make("offer", SpringDrawing.A4, _on_the_paper(), PAPER), null, true, PAPER)
	here.letter.name = "Letter"
	here.letter.fold = 1.0
	here.add_child(here.letter)
	_is = Is.HELD
	_out = HALF_OUT
	here.spots[ENVELOPE].enabled = false
	here.hand.take(here.envelope, C5, _envelope_home(), 0.52, -0.05)
	here.hand.turned = PI
	_sounds.play("paper", -5.0)
	_hud.hold_speech(true)
	_game._steps._refresh_guide()


func _on_the_paper() -> Dictionary:
	var lines: Array = (_pad()["offer"] as Array).filter(func(one: Dictionary) -> bool: return bool(one["on"])).map(func(one: Dictionary) -> String: return str(one["text"]))
	var names: Dictionary = SpringPrice.value("pad")
	return {"from": str(_firm()["name"]), "date": str(GameDate.of(int(_firm()["day"]))["text"]), "head": _say("letter_head"), "lines": lines,
			"figures": Array(SpringPrice.FIGURES).map(func(figure: String) -> Array: return [str(names[figure]["name"]), Paper.kr(int(_pad()[figure]))])}


const Paper := preload("res://ui/paper_theme.gd")


## Down with the letter, along the tongue with the flap, and shut.
func _shut() -> void:
	var here: Papers = _here()
	_is = Is.SHUTTING
	_tween = here.create_tween()
	_tween.tween_callback(func() -> void: _sounds.play("paper", -6.0))
	_tween.tween_property(self, "_out", 0.0, SLIDE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void: here.letter.visible = false)
	_tween.tween_property(here.hand, "nearer", 1.0, TO_THE_MOUTH).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void: _sounds.play("envelope_lick", -12.0))
	_tween.tween_property(here.hand, "along", 1.0, LICK).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(here.hand, "nearer", 0.0, TO_THE_MOUTH).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(here.envelope, "opened", 0.0, FLAP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_is_closed)


func _is_closed() -> void:
	_sounds.play("envelope_press", -5.0)
	var here: Papers = _here()
	here.hand.along = 0.0
	var reply: Dictionary = _host.submit(ShutEnvelopeCommand.new())
	if not bool(reply["ok"]):
		here.envelope.opened = 1.0
		here.hand.put_back()
		_hud.say(str(reply["text"]), 6.0)
		return
	_game._save()
	_tween = here.create_tween()
	_tween.tween_interval(0.35)
	# Over with it, so that the address is up when it lies there.
	_tween.tween_property(here.hand, "turned", 0.0, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_interval(0.5)
	_tween.tween_callback(func() -> void:
		here.hand.goes_to(_envelope_home())
		here.hand.put_back()
		_sounds.play("paper", -7.0))


func _on_put_down() -> void:
	_is = Is.LYING
	_hud.hold_speech(false)
	_show(_here())
	if _is_shut():
		_hud.say(_shut_words(), 7.0)
	_game._steps._refresh_guide()


## The left button, before what is under the dot. True while the envelope is in the hands.
func click() -> bool:
	if _is == Is.HELD and _here().hand.is_up():
		_shut()
	return _is != Is.LYING


## The right button, and Escape. True when something was in the hands.
func put_back() -> bool:
	if _is == Is.LYING:
		return false
	var hand: PaperHand = _here().hand
	if _is == Is.HELD and not hand.is_on_its_way_down():
		hand.put_back()
		_sounds.play("paper", -7.0)
	return true


## As in PlacePlay.paper_prompt().
func paper_prompt() -> Array:
	if _is == Is.HELD and not _here().hand.is_on_its_way_down():
		return [_say("lick"), true, _say("lay_down")]
	return ["", false, ""] if _is != Is.LYING else []


func process(delta: float) -> void:
	var here: Papers = _here()
	if _is == Is.LYING or here == null:
		return
	here.hand.process(delta)
	if here.letter != null and here.letter.visible and is_instance_valid(here.letter):
		if here.hand.is_on_its_way_down():
			_out = maxf(_out - delta * 2.2, 0.0)     # it slips down in the envelope while that is laid down
		var high: float = A4.y * 0.5
		here.letter.global_transform = here.hand.frame() * Transform3D(Basis.IDENTITY, Vector3(0, -high * 0.5 + _out * high, 0.0024))


## As in PlacePlay._mark(): {} when it is not about this.
func mark(target: Dictionary) -> Dictionary:
	var here: Papers = _here()
	var thing: String = str(target.get("thing", ""))
	if str(target["kind"]) != "thing" or not thing in [PAD, ENVELOPE] or here == null or _is != Is.LYING:
		return {}
	var node: Node3D = here.pad if thing == PAD else here.envelope_place
	return {"text": _say("mark_pad" if thing == PAD else "mark_envelope"), "at": node.global_position + Vector3(0, 0.07, 0), "around": _game._steps._around(node), "kind": "thing", "targets": [thing]}
