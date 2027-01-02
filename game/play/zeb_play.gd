class_name ZebPlay
extends GamePart
## Zeb rings from a customer: the telephone in the garage and at the office, the drawing on the desk while he talks, and the folder
## where the drawings lie afterwards. Everything is worked out from firm.zeb, so a loaded game looks the same.

const PHONE := "phone"
const FOLDER := "zeb_folder"
const NOTE := GuideZeb.NOTE
const LEAN_SECONDS := 0.55
## In the garage: over the bench where the telephone lies. The eyes, and what they look at.
const GARAGE_EYES := Vector3(-0.30, 1.50, -1.92)
const GARAGE_LOOKS := Vector3(-0.32, 0.90, -2.42)
const GARAGE_FOLDER := Transform3D(Basis(Vector3(0, 1, 0), 0.19), Vector3(-0.86, 0.302, -2.54))  ## on the shelf under the bench
## At the office, seen from the desk: x along it, z towards the chair.
const DESK_EYES := Vector3(0.0, 1.32, 0.62)
const DESK_LOOKS := Vector3(-0.04, 0.74, 0.02)
const DESK_PHONE := Transform3D(Basis(Vector3(0, 1, 0), PI + 0.35), Vector3(0.62, 0.736, 0.255))
## Behind the clipboard, where nothing else is put.
const DESK_FOLDER := Transform3D(Basis(Vector3(0, 1, 0), 0.16), Vector3(-0.868, 0.7354, -0.215))
## What a customer or Jocke has written down, until Zeb has been sent. It is left across the keys, where it cannot be missed.
const DESK_NOTE := Transform3D(Basis(Vector3(0, 1, 0), -0.14), Vector3(0.045, 0.7612, 0.190))
const GARAGE_NOTE := Transform3D(Basis(Vector3(0, 1, 0), 0.31), Vector3(-1.52, 0.9052, -2.47))  ## at the left end of the bench, by the mug
const PASSES_SECONDS := 1.4          ## how long the screen says that he is on his way
const CALLS_AFTER := 1.2             ## and how soon after that he rings
const COVER := Vector3(0.232, 0.004, 0.318)

var sheet: CallSheet
var drawings: DrawingsSheet
var _words: Dictionary = {}
var _has_heard: bool = false      ## he had said all he had to say when the phone was put down
var _ringing: bool = false
var _next_at: float = -1.0
var _office_phone: Node3D
var _folder: Node3D
var _note: Node3D
var _was_there: Dictionary = {}  ## the call as it was before he hung up
var _leans: bool = false
var _helped: Dictionary = {}     ## how often Jocke has been asked in each call
var _goes_down: bool = false     ## he has just taken a paper with him, and does it today
var _has_paper: bool = false     ## and the same whatever day he does it
var _with_mum: bool = false      ## his mother is on the phone, or somebody else who has not had an answer yet, so it does not ring
var _on_the_way: bool = false    ## he has just been sent, so he cannot ring yet


func build() -> void:
	_words = CallSheet.words()["play"]
	sheet = CallSheet.new()
	sheet.asked.connect(_on_asked)
	sheet.suggested.connect(_on_suggested)
	sheet.ended.connect(_on_ended)
	sheet.gave_paper.connect(_on_gave_paper)
	sheet.picked_notes.connect(_on_picked_notes)
	sheet.spoke.connect(func() -> void: _sounds.play(PlaceMix.voice_of("zeb", true), PlaceMix.PHONE_DB))
	sheet.sounded.connect(func(sound: String, db: float) -> void: _sounds.play(sound, db))
	sheet.over.connect(_on_over)
	sheet.help_wanted.connect(_on_help)
	sheet.note_requested.connect(_on_note)
	_game._places.add_sheet(sheet)
	sheet.closed.connect(_on_closed)
	drawings = DrawingsSheet.new()
	_game._places.add_sheet(drawings)
	_game._places.shown.connect(func(_place: String) -> void:
		_forget_props()
		on_state())


func _zeb() -> Dictionary:
	return _firm().get("zeb", {}) as Dictionary


func _call() -> Dictionary:
	return _zeb().get("call", {}) as Dictionary


func _rings() -> bool:
	return bool(_zeb().get("rings", false)) or bool(_wants().get("rings", false)) or _mum_rings() or _frid_rings() or _form_rings()


## His mother calls the firm. Whoever is on the line with Zeb already talks to him first.
func _mum_rings() -> bool:
	return str((_zeb().get("mum", {}) as Dictionary).get("state", "")) == "rings" and _call().is_empty()


## The day Zeb is away: what Lars-Åke Frid has called about, or {}. See ZebAway.
func _boy() -> Dictionary:
	return (_zeb().get("away", {}) as Dictionary).get("boy", {}) as Dictionary


func _frid_rings() -> bool:
	return str(_boy().get("state", "")) == ZebAway.RINGS and _call().is_empty()


## He has been answered, and does not know yet what is wrong. He, and whoever else can be asked about it, is called from the phone here.
func _frid_waits() -> bool:
	return str(_boy().get("state", "")) == ZebAway.OPEN and _call().is_empty()


## What Zeb calls about when his practice weeks are over.
func _form() -> Dictionary:
	return (_zeb().get("away", {}) as Dictionary).get("form", {}) as Dictionary


func _form_rings() -> bool:
	return str(_form().get("state", "")) == ZebAway.RINGS and _call().is_empty()


## There is something to pick up the telephone for.
func _is_wanted() -> bool:
	return _rings() or _may_send() or _frid_waits() or not _call().is_empty()


## The customer who has been in touch and waits for Zeb, or {}.
func _wants() -> Dictionary:
	return _zeb().get("wants", {}) as Dictionary


## Zeb can be called now, and sent to a customer. Not while somebody else is calling us.
func _may_send() -> bool:
	return bool(_wants().get("heard", false)) and not _mum_rings() and not _frid_rings() and not _frid_waits() and not _form_rings()


func _at_a_desk() -> bool:
	return _game._places.is_garage() or _game._places.at == OutWork.OFFICE


# ---------------------------------------------------------------------------
# What lies there

func _forget_props() -> void:
	_ring(false)
	if _folder != null and is_instance_valid(_folder):
		_folder.queue_free()
	_folder = null
	if _note != null and is_instance_valid(_note):
		_note.queue_free()
	_note = null
	_office_phone = null
	_next_at = -1.0


func on_state() -> void:
	if _zeb().is_empty() or not _at_a_desk() or _night.is_on() or _night.is_starting():
		return
	var room: Node3D = _game._places.current()
	if _game._places.at == OutWork.OFFICE and (room == null or str(_firm()["office"]["desk"]) == ""):
		return
	var on_desk: Transform3D = (room.get_node("Desk") as Node3D).transform if room != null else Transform3D.IDENTITY
	if room != null and _office_phone == null and str(_zeb()["stage"]) == Zeb.WORKS:
		_office_phone = _make_phone(room)
	if _office_phone != null:
		_office_phone.transform = on_desk * DESK_PHONE
	var phone: Node3D = _phone()
	if phone != null and _is_wanted():
		phone.visible = true
		(phone.get_node("UsePhone") as Interactable).enabled = true
	elif _office_phone != null:
		(_office_phone.get_node("UsePhone") as Interactable).enabled = false
	if phone != null and not _ringing and _is_ours():
		phone.call("set_screen", str(_words["screen_waits"]) if not _call().is_empty() else "", not _call().is_empty())
	_lay_note(room, on_desk)
	var has_drawings: bool = not (_zeb()["drawings"] as Dictionary).is_empty() or not WallSheets.own_drawing(_zeb()).is_empty()
	if has_drawings and _folder == null:
		_folder = _make_folder(room if room != null else _game as Node)
	if _folder != null:
		_folder.transform = on_desk * DESK_FOLDER if room != null else GARAGE_FOLDER


func _phone() -> Node3D:
	return _game.get_node("Mobile") as Node3D if _game._places.is_garage() else _office_phone


## The telephone in the garage is Zeb's only when he rings or is on it.
func _is_ours() -> bool:
	return _is_wanted() or not _game._places.is_garage()


func _make_phone(room: Node3D) -> Node3D:
	var phone := MobileView.new()
	phone.name = "ZebPhone"
	phone.add_child((load("res://assets/models/mobile.glb") as PackedScene).instantiate())
	_spot(phone, "UsePhone", PHONE, Vector3(0, 0.02, 0), 0.10)
	room.add_child(phone)
	return phone


func _spot(on: Node3D, called: String, kind: String, at: Vector3, radius: float) -> void:
	var spot := Interactable.new()
	spot.name = called
	spot.kind = kind
	spot.radius = radius
	spot.reach = 2.1
	spot.priority = 0
	on.add_child(spot)
	spot.position = at


func _lay_note(room: Node3D, on_desk: Transform3D) -> void:
	var is_there: bool = str(_wants().get("how", "")) == "note"
	if is_there and _note == null:
		_note = _game._errands._new_paper("zeb", room if room != null else _game as Node)
		var spot: Interactable = _note.get_node("Use")
		spot.kind = NOTE
		(_note.get_node("Heading") as Label3D).text = str((_wants()["lines"] as Array)[0]).get_slice(",", 0)
		(_note.get_node("Text") as Label3D).text = "\n".join(PackedStringArray((_wants()["lines"] as Array).slice(1)))
	if _note != null:
		_note.visible = is_there
		(_note.get_node("Use") as Interactable).enabled = is_there
		_note.transform = on_desk * DESK_NOTE if room != null else GARAGE_NOTE


## Picking it up is reading it: from then on it is known where to send him.
func _read_note() -> void:
	var wants: Dictionary = _wants()
	_sounds.play("paper", -6.0)
	if not bool(wants["heard"]):
		_host.submit(NoteSeenCommand.new(Zeb.read_key(str(wants["id"]))))
		_game._save()
	_game._errands.ask({"title": str(wants["title"]), "hand": true, "lines": wants["lines"], "buttons": [{"id": "ok", "text": str(_words["put_back"])}]}, func(_id: String) -> void: _game._desk._close_sheet())
	_game._errands.page.closed.connect(_put_back, CONNECT_ONE_SHOT)


func _put_back() -> void:
	on_state()
	_game._steps._refresh_guide()


## A customer who calls the firm. What they want is all that is said, and then it is somebody's job.
func _hear_customer() -> void:
	var wants: Dictionary = _wants()
	var reply: Dictionary = _host.submit(HearCustomerCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_ring(false)
	_sounds.play("phone_pick_up", -4.0)
	_game._save()
	_game._errands.ask({"title": "%s, %s" % [wants["who"], wants["title"]], "lines": _spoken(str(wants["who"]).get_slice(" ", 0), wants["lines"]), "buttons": [{"id": "ok", "text": str(wants["answer"])}]}, func(_id: String) -> void: _put_down())


func _put_down() -> void:
	_game._desk._close_sheet()
	_sounds.play("phone_hang_up", -6.0)
	on_state()
	_game._steps._refresh_guide()


## Karin, his mother, asks how much he is to work. Whoever puts the phone down without an answer has her on it again in a while.
func _hear_mum() -> void:
	var mum: Dictionary = _zeb()["mum"]
	var about: Dictionary = Zeb.file()["mum"]["choices"]
	_with_mum = true
	_ring(false)
	_sounds.play("phone_pick_up", -4.0)
	var buttons: Array = (mum["choices"] as Array).map(func(one: Dictionary) -> Dictionary:
		return {"id": str(one["id"]), "text": str(one["text"]), "small": str((about.get(str(one["id"]), {}) as Dictionary).get("month", ""))})
	_game._errands.ask({"title": str(mum["who"]), "lines": _spoken(str(mum["who"]).get_slice(",", 0), mum["lines"]), "buttons": buttons}, _answer_mum.bind(str(mum["who"]), buttons))
	# Also when the sheet is closed with Escape.
	_game._errands.page.closed.connect(_put_mum_down, CONNECT_ONE_SHOT)


func _answer_mum(choice: String, who: String, buttons: Array) -> void:
	if not _mum_rings():
		# She has had her answer, and this is the phone that is put down.
		_game._desk._close_sheet()
		return
	var reply: Dictionary = _host.submit(AnswerMumCommand.new(choice))
	if not bool(reply["ok"]):
		_game._errands.page.show_result(reply)
		return
	_game._save()
	var said: String = ""
	for one: Dictionary in buttons:
		if str(one["id"]) == choice:
			said = str(one["text"])
	_game._errands.ask({"title": who, "lines": _said(said, reply, who.get_slice(",", 0)),
			"buttons": [{"id": "ok", "text": str(_words["hang_up"])}]}, _answer_mum.bind(who, []))


func _put_mum_down() -> void:
	_with_mum = false
	_next_at = -1.0
	_sounds.play("phone_hang_up", -6.0)
	if _mum_rings():
		_hud.say(str(_words["mum_put_down"]), 5.0)
	on_state()
	_game._steps._refresh_guide()


## Lars-Åke Frid calls, and wants Zeb. Whoever puts the phone down without an answer has him on it again in a while.
func _hear_frid() -> void:
	_hear(_boy(), _answer_frid, _put_frid_down)


## Zeb calls when his practice weeks are over.
func _hear_form() -> void:
	_hear(_form(), _answer_form, _put_form_down)


## Somebody says what it is about, and there is one answer to it.
func _hear(who: Dictionary, answer: Callable, put_down: Callable) -> void:
	_with_mum = true
	_ring(false)
	_sounds.play("phone_pick_up", -4.0)
	_game._errands.ask({"title": str(who["title"]), "lines": _spoken(_called(who), who["lines"]), "buttons": [{"id": "ok", "text": str(who["answer"])}]}, answer)
	# Also when the sheet is closed with Escape.
	_until_closed(put_down)


func _until_closed(put_down: Callable) -> void:
	if not _game._errands.page.closed.is_connected(put_down):
		_game._errands.page.closed.connect(put_down, CONNECT_ONE_SHOT)


func _answer_frid(_id: String) -> void:
	var you: String = str(_boy()["answer"])
	var reply: Dictionary = _host.submit(BoyAnswerCommand.new())
	if not bool(reply["ok"]):
		_game._errands.page.show_result(reply)
		return
	_game._save()
	_ask_frid(_said(you, reply, _called(_boy())))


## What was said, and what came of it.
func _said(you: String, reply: Dictionary, who: String) -> Array:
	return ([{"who": str(_words["you"]), "text": you, "you": true}] if you != "" else []) + _spoken(who, Array(str(reply["text"]).split("\n", false)))


## What somebody says on the telephone, with their name in front of it.
static func _spoken(who: String, lines: Array) -> Array:
	return lines.map(func(line: Variant) -> Dictionary: return {"who": who, "text": str(line)})


## Their first name, or "who" when they have nothing shorter.
static func _called(who: Dictionary) -> String:
	return str(who.get("called", who["who"]))


## The phone is picked up again.
func _call_frid() -> void:
	_with_mum = true
	_sounds.play("phone_pick_up", -4.0)
	_ask_frid(_spoken(_called(_boy()), _boy()["lines"]))
	_until_closed(_put_frid_down)


## Everything that can be said to him now, and whom else one can call about it. The page can be put away between two questions: what has to be looked up is on the
## computer and in the folder.
func _ask_frid(lines: Array) -> void:
	var boy: Dictionary = _boy()
	var buttons: Array = []
	for one: Dictionary in boy["asks"]:
		buttons.append({"id": "ask:" + str(one["id"]), "text": str(one["text"])})
	for one: Dictionary in boy["city"]:
		buttons.append({"id": "city:" + str(one["box"]), "text": str(one["button"]), "you": str(one["text"])})
	for what: String in ["tell", "send"]:
		if str(boy[what]) != "":
			buttons.append({"id": what, "text": str(boy["send_button" if what == "send" else what]), "you": str(boy[what])})
	buttons.append({"id": "wait", "text": str(boy["call_back"])})
	_game._errands.ask({"title": str(boy["title"]), "lines": lines, "buttons": buttons}, _on_frid.bind(buttons))


func _on_frid(id: String, buttons: Array) -> void:
	var command: NetCommand = null
	match id.get_slice(":", 0):
		"ask":
			command = BoyAskCommand.new(id.trim_prefix("ask:"))
		"city":
			command = BoyCityCommand.new(id.trim_prefix("city:"))
		"tell":
			command = BoyTellCommand.new()
		"send":
			command = BoySendCommand.new()
		"call":
			_ask_frid(_spoken(_called(_boy()), _boy()["lines"]))
			return
	if command == null or not _frid_waits():
		_game._desk._close_sheet()
		return
	var you: String = ""
	for one: Dictionary in buttons:
		if str(one["id"]) == id:
			you = str(one.get("you", one["text"]))
	var reply: Dictionary = _host.submit(command)
	if not bool(reply["ok"]):
		_game._errands.page.show_result(reply)
		return
	_game._save()
	if id.begins_with("ask:"):
		_ask_frid(_said(you, reply, _called(_boy())))
		return
	# These three are calls of their own. The last one ends it, and after the others he still waits.
	var title: String = str(_boy()["title"])
	var speaks: String = _called(_boy())
	if id.begins_with("city:"):
		title = str(reply.get("who", title))
		speaks = str(reply["called"])
	elif id == "send":
		title = str(_words["screen"]).get_slice("\n", 0)
		speaks = title
	var lines: Array = _said(str(reply.get("you", you)), reply, speaks)
	if str(reply.get("jocke", "")) != "":
		lines.append_array(_spoken("Jocke", [reply["jocke"]]))
	var next: Array = [{"id": "wait", "text": str(_words["hang_up"])}]
	if _frid_waits():
		# With nothing new to ask him or to tell him he would only say the same thing again. Then the computer is where to go on.
		var is_known: bool = str(_boy()["tell"]) != ""
		if not is_known:
			next[0]["text"] = str(_boy()["call_back"])
		if is_known or not (_boy()["asks"] as Array).is_empty():
			next.push_front({"id": "call", "text": str(_words["frid_call"])})
	_game._errands.ask({"title": title, "lines": lines, "buttons": next}, _on_frid.bind(next))


func _put_frid_down() -> void:
	_after_talk("frid_no_answer" if _frid_rings() else ("frid_put_down" if _frid_waits() else ""))


func _answer_form(_id: String) -> void:
	if not _form_rings():
		_game._desk._close_sheet()
		return
	var you: String = str(_form()["answer"])
	var title: String = str(_form()["title"])
	var reply: Dictionary = _host.submit(BoyFormCommand.new())
	if not bool(reply["ok"]):
		_game._errands.page.show_result(reply)
		return
	_game._save()
	_game._errands.ask({"title": title, "lines": _said(you, reply, title), "buttons": [{"id": "ok", "text": str(_words["hang_up"])}]}, _answer_form)


func _put_form_down() -> void:
	_after_talk("form_put_down" if _form_rings() else "kept")


func _after_talk(says: String) -> void:
	_with_mum = false
	_next_at = -1.0
	_sounds.play("phone_hang_up", -6.0)
	if says != "":
		_hud.say(str(_words[says]), 6.0)
	on_state()
	_game._steps._refresh_guide()


## Zeb is told where to go, in a few words on the phone. He rings from there when he has ridden over.
func _send() -> void:
	var reply: Dictionary = _host.submit(SendZebCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play("phone_pick_up", -4.0)
	_game._save()
	_on_the_way = true
	_game._errands.ask({"title": str(_words["screen"]).get_slice("\n", 0), "lines": _said(str(reply["you"]), reply, str(_words["screen"]).get_slice("\n", 0)),
			"buttons": [{"id": "ok", "text": str(_words["hang_up"])}]}, func(_id: String) -> void: _game._desk._close_sheet())
	# Also when the sheet is closed with Escape.
	_game._errands.page.closed.connect(_hung_up.bind(bool(reply["today"])), CONNECT_ONE_SHOT)


## The phone is down. When he goes today, the ride takes a while, and the screen says so before he can ring.
func _hung_up(today: bool) -> void:
	_sounds.play("phone_hang_up", -6.0)
	if today:
		await _game._evenings._behind_a_card(str(_words["later"]), PASSES_SECONDS, [], on_state)
		_next_at = _now() + CALLS_AFTER
	_on_the_way = false
	on_state()
	_game._steps._refresh_guide()


## A thin red folder that is a little too small for what is in it.
func _make_folder(where: Node) -> Node3D:
	var folder := Node3D.new()
	folder.name = "ZebFolder"
	where.add_child(folder)
	var card := StandardMaterial3D.new()
	card.albedo_color = Color("7d3a32")
	card.roughness = 0.94
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("e6e1d3")
	white.roughness = 0.95
	for part: Array in [[Vector3(COVER.x, 0.0012, COVER.z), Vector3(0, 0.0006, 0), 0.0, card],
			[Vector3(0.222, 0.0012, 0.300), Vector3(0.011, 0.0019, 0.004), 0.035, white], [Vector3(0.222, 0.0008, 0.300), Vector3(0.006, 0.0029, -0.006), -0.02, white],
			[Vector3(COVER.x, 0.0010, COVER.z), Vector3(-0.002, 0.0040, 0.001), 0.012, card], [Vector3(0.0035, 0.0046, COVER.z), Vector3(-COVER.x * 0.5, 0.0023, 0), 0.0, card],
			[Vector3(0.105, 0.0004, 0.036), Vector3(0.030, 0.0047, -0.105), 0.03, white]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mesh.mesh = box
		mesh.material_override = part[3]
		mesh.transform = Transform3D(Basis(Vector3.UP, float(part[2])), part[1])
		folder.add_child(mesh)
	var tag := Label3D.new()
	tag.font = PaperTheme.spaced_hand(true, 9)
	tag.text = str(_words["folder_tag"])
	tag.font_size = 80
	tag.pixel_size = 0.00026
	tag.modulate = Color("27324d")
	tag.outline_size = 0
	tag.shaded = true
	tag.double_sided = false
	tag.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	tag.transform = Transform3D(Basis(Vector3.UP, 0.03) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.030, 0.0052, -0.105))
	folder.add_child(tag)
	_spot(folder, "UseFolder", FOLDER, Vector3(0, 0.01, 0), 0.13)
	return folder


# ---------------------------------------------------------------------------
# The phone

## Somebody is calling about Zeb and it can be heard here: it rings, or it will in a moment.
func is_calling() -> bool:
	var outing: Outing = _game._places.outing
	return not _state.is_empty() and _rings() and _at_a_desk() and _phone() != null and not _game._day_busy and not _game._intro_up and not _game._on_phone \
			and not _game._places.is_changing() and _game._places.talks.who == "" and not outing._is_wanted() and not _night.is_on() and not _night.is_starting() and not _on_the_way and not _with_mum


func is_ringing() -> bool:
	return _ringing


func process() -> void:
	if not is_calling():
		_ring(false)
		_next_at = -1.0
		return
	if _next_at < 0.0:
		_next_at = _now() + Outing.FIRST_RING
	if _now() < _next_at:
		return
	_ring(not _ringing)
	_game._steps._refresh_guide()  # the tag at the phone comes and goes with the sound
	_next_at = _now() + (Outing.RING_SECONDS if _ringing else Outing.QUIET_SECONDS)
	if not _ringing:
		_hud.say(str(_words[_by_caller("mum_quiet", "frid_quiet", "not_answered", "customer_quiet")]), 5.0)


## One of these, for whoever is calling now.
func _by_caller(mum: String, frid: String, zeb: String, customer: String) -> String:
	if _mum_rings():
		return mum
	if _frid_rings():
		return frid
	return zeb if _form_rings() or _wants().is_empty() else customer


func _ring(on: bool) -> void:
	if on == _ringing:
		return
	_ringing = on
	var phone: Node3D = _phone()
	if phone != null and is_instance_valid(phone):
		phone.call("set_screen", str(_words[_by_caller("mum_screen", "frid_screen", "screen", "customer_screen")]), on)
		phone.call("ring", on)
	if on:
		_sounds.start_loop("phone_ring", Outing.RING_DB)
	else:
		_sounds.stop_loop("phone_ring", 0.05)


func prompt_for(target: Interactable, free_hands: String) -> Array:
	if target.kind == FOLDER:
		return [str(_words["folder"]), free_hands == "", free_hands]
	if target.kind == NOTE:
		return [str(_words["note"]), free_hands == "", free_hands]
	if target.kind != PHONE or not _is_wanted():
		return []
	if _mum_rings() or _frid_rings():
		return [str(_words["prompt" if _ringing else "mum_back"]), free_hands == "", free_hands]
	if _form_rings():
		return [str(_words["prompt" if _ringing else "prompt_back"]), free_hands == "", free_hands]
	if _frid_waits():
		return [str(_words["frid_open"]), free_hands == "", free_hands]
	if _may_send():
		return [str(_words["call_zeb"]).format({"place": _wants()["place"]}), free_hands == "", free_hands]
	if not _wants().is_empty():
		return [str(_words["prompt"]), free_hands == "", free_hands]
	if not _call().is_empty():
		return [str(_words["prompt_go_on"]), free_hands == "", free_hands]
	# It is quiet between two rounds, but he is still there: he can be rung back.
	return [str(_words["prompt"] if _ringing else _words["prompt_back"]), free_hands == "", free_hands]


func use(target: Interactable) -> bool:
	if target.kind == FOLDER:
		_open_folder()
		return true
	if target.kind == NOTE:
		_read_note()
		return true
	if target.kind != PHONE or not _is_wanted():
		return false
	if _mum_rings():
		_hear_mum()
	elif _frid_rings():
		_hear_frid()
	elif _form_rings():
		_hear_form()
	elif _frid_waits():
		_call_frid()
	elif _may_send():
		_send()
	elif not _wants().is_empty():
		_hear_customer()
	else:
		pick_up()
	return true


## Somebody is trying to get hold of us, but just now the phone is quiet. Then nothing may say that it rings.
func is_quiet(target: Dictionary) -> bool:
	return str(target.get("thing", "")) == PHONE and _rings() and not _ringing and _call().is_empty() and not _may_send() and not _frid_waits() and _at_a_desk()


func mark(target: Dictionary) -> Dictionary:
	if str(target.get("thing", "")) == NOTE:
		if _note == null or not _note.visible or not _at_a_desk():
			return {}
		return {"text": str(_words["mark_note"]), "at": _note.global_position + Vector3(0, 0.06, 0), "around": _game._steps._around(_note), "kind": NOTE, "targets": [""]}
	if str(target.get("thing", "")) != PHONE or not _is_wanted() or _phone() == null or not _at_a_desk():
		return {}
	return {"text": str(_words["mark_send" if _may_send() else "mark_frid" if _frid_waits() else ("mark" if _call().is_empty() else "mark_go_on")]), "at": _phone().global_position + Vector3(0, 0.06, 0), "around": _game._steps._around(_phone()), "kind": PHONE, "targets": [""]}


## Answer, or go on where the telephone was put down.
func pick_up() -> void:
	var fresh: bool = _call().is_empty()
	_ring(false)
	var lines: Array = _last_lines(_call()) if not fresh else []
	if not fresh and _has_heard and _last_you(_call()) == "":
		# He has told what it is about, and does not begin from the start because the phone lay on the desk.
		lines = [str(Zeb.file()["home"]["still_here"])]
	if fresh:
		var reply: Dictionary = _host.submit(AnswerZebCommand.new())
		if not bool(reply["ok"]):
			_hud.say(str(reply["text"]), 5.0)
			return
		lines = Array(str(reply["text"]).split("\n"))
		_game._save()
	_sounds.play("phone_pick_up", -4.0)
	_game._on_phone = true
	_phone().call("set_screen", str(_words["screen_waits"]), true)
	_lean()
	var call: Dictionary = _call()
	sheet.show_call(call, Zeb.file()["you"], Zeb.info(str(call["id"])), lines, fresh and (call["said"] as Array).all(func(one: Dictionary) -> bool: return str(one["who"]) == "zeb"),
			fresh and not bool(call["paper"]) and int(call["tries"]) == 0 and (call["drawing"]["lines"] as Array).any(func(line: Dictionary) -> bool: return bool(line.get("planned", false))))
	_game._desk._show_sheet(sheet)
	Pointer.hide_arrow()


## Down on the chair, over the paper.
func _lean() -> void:
	var from: Vector3 = GARAGE_EYES
	var to: Vector3 = GARAGE_LOOKS
	if not _game._places.is_garage():
		var desk: Transform3D = (_game._places.current().get_node("Desk") as Node3D).global_transform
		from = desk * DESK_EYES
		to = desk * DESK_LOOKS
		_sounds.play("chair_sit", -8.0)
	_leans = true
	_player.lean_to(Transform3D(Basis.IDENTITY, from).looking_at(to, Vector3.UP), Player.FOV, LEAN_SECONDS)


## What he has said since the player last said something.
static func _last_lines(call: Dictionary) -> Array:
	var out: Array = []
	for one: Dictionary in call["said"]:
		if str(one["who"]) == "you":
			out.clear()
		else:
			out.append(str(one["text"]))
	return out


static func _last_you(call: Dictionary) -> String:
	var said: String = ""
	for one: Dictionary in call["said"]:
		if str(one["who"]) == "you":
			said = str(one["text"])
	return said


# ---------------------------------------------------------------------------
# What the player says

func _on_asked(about: String, what: String, to: String) -> void:
	_was_there = _call()
	_heard(_host.submit(AskZebCommand.new(about, what, to)), "customer" if about == "customer" else what)


func _on_suggested(kind: String, from: String, to: String, sure: bool) -> void:
	_was_there = _call()
	# Typing in an address is another thing than reading one out.
	_heard(_host.submit(SuggestZebCommand.new(kind, from, to, sure)), "give_address" if kind == "address" else kind)


func _heard(reply: Dictionary, kind: String) -> void:
	if not bool(reply["ok"]):
		sheet.refuse(str(reply["text"]))
		return
	if _call().is_empty():
		# It got so late that he went home by himself.
		_say_last(str(reply["text"]), "", kind)
		return
	sheet.answer(_call(), _last_you(_call()), _last_lines(_call()), kind)
	_game._save()


func _on_ended(how: String) -> void:
	_was_there = _call()
	var reply: Dictionary = _host.submit(HangUpZebCommand.new(how))
	if not bool(reply["ok"]):
		sheet.refuse(str(reply["text"]))
		return
	_say_last(str(reply["text"]), str(Zeb.file()["you"][how]), "")


## The two things he writes down after every job.
func _on_picked_notes(picks: Array) -> void:
	_was_there = _call()
	var reply: Dictionary = _host.submit(PickNotesCommand.new(picks))
	if not bool(reply["ok"]):
		sheet.refuse(str(reply["text"]))
		return
	if _call().is_empty():
		_say_last(str(reply["text"]), str(_words["picked"]), "notes")
		return
	# What was picked is on the list. He has only heard that it is those two.
	sheet.answer(_call(), str(_words["picked"]), _last_lines(_call()), "notes")
	_game._save()


## He takes the paper down with him, and there is nobody to talk to until he has come up again.
func _on_gave_paper(slips: Array) -> void:
	_was_there = _call()
	var reply: Dictionary = _host.submit(WriteSlipsCommand.new(slips))
	if bool(reply["ok"]):
		reply = _host.submit(HangUpZebCommand.new("take"))
	if not bool(reply["ok"]):
		sheet.refuse(str(reply["text"]))
		return
	_has_paper = true
	_goes_down = bool(reply["today"])
	_on_the_way = _goes_down
	_say_last(str(reply["text"]), str(Zeb.info(str(_was_there["id"]))["take"]), "")


func _say_last(text: String, you: String, kind: String) -> void:
	var id: String = str(_was_there["id"])
	sheet.last_words((_zeb()["drawings"] as Dictionary).get(id, _was_there["drawing"]), you, Array(text.split("\n")), kind)
	_game._save()


## Put on the desk, with him still on the line. Or he has said good bye.
func _on_closed() -> void:
	if not _game._on_phone:
		return
	_game._on_phone = false
	_has_heard = not sheet.strip.has_more()
	if _leans:
		_leans = false
		_player.lean_back(0.45)
	_game._line_ready_at = maxf(_game._line_ready_at, _now() + 0.8)
	if not _call().is_empty():
		_sounds.play("phone_pick_up", -10.0)
		_hud.say(str(_words["put_down"]), 5.0)
	_game._save()
	on_state()
	_game._steps._refresh_guide()


func _on_over() -> void:
	_sounds.play("phone_hang_up", -4.0)
	if _has_paper:
		_has_paper = false
		_wait_for_him()
		return
	if _call().is_empty() and (_zeb()["calls"] as Array).size() == 1:
		# Before he says to go home: whoever does that at once has heard what the folder is.
		_game._talk._say_first(str(_words["folder_first" if _game._places.is_garage() else "folder_first_office"]))
	else:
		_hud.say(str(_words["kept"]), 6.0)


## The screen says that he is down there, and then he calls. When it is too late for it today he calls another day.
func _wait_for_him() -> void:
	if _goes_down:
		_goes_down = false
		await _game._evenings._behind_a_card(str(_words["later_slips"]), PASSES_SECONDS, [], on_state)
		_next_at = _now() + CALLS_AFTER
	_on_the_way = false
	on_state()
	_game._steps._refresh_guide()


## Jocke is asked with the drawing in front of one: one thing at a time, and never what to do before what to look for.
func _on_help() -> void:
	if _call().is_empty():
		return
	var id: String = str(_call()["id"])
	var step: String = GuideZeb.step(_state)
	var times: int = int(_helped.get(id, 0))
	if step in ["zeb_on_phone", "zeb_his_drawing"]:
		# What was skipped because he has told it already counts as said, so the next time Jocke goes on from there.
		_helped[id] = maxi(times, int((_call()["hint"] as Dictionary)["skip"])) + 1
	sheet.jocke_says(SiteLines.hint(_state, _game._isp, step, times))


## The note about what is done in this call. It lies over the drawing, and he is still on the line when it is put away.
func _on_note() -> void:
	var id: String = GuideSites.note_of(_state, GuideZeb.step(_state))
	if id != "":
		_game._desk._open_note(id)


# ---------------------------------------------------------------------------
# The folder, and his mail

func _open_folder() -> void:
	drawings.show_drawings(_zeb())
	_game._desk._show_sheet(drawings)


## His question about work, with every answer and what it costs.
func open_answers() -> void:
	var lines: Array = [str(_words["answers_say"]).format(Zeb.sums()), str(_words["answers_month"])]
	var buttons: Array = []
	for offer: Dictionary in _zeb()["offers"]:
		buttons.append({"id": str(offer["id"]), "text": str(offer["text"]), "small": str(offer["month"])})
	_game._errands.ask({"title": str(_words["answers"]), "lines": lines, "buttons": buttons}, func(deal: String) -> void:
		var reply: Dictionary = _host.submit(SettleZebCommand.new(deal))
		if not bool(reply["ok"]):
			_game._errands.page.show_result(reply)
			return
		_game._desk._close_sheet()
		_sounds.play("paper", -6.0)
		_hud.say(str(_words["sent"]), 5.0)
		if _game._mode == GarageGame.Mode.SEATED:
			# He has answered, so his answer is what the screen shows.
			_game._monitors[_game._seated_at].screen.show_new_mail()
		_game._save())
