class_name OfficePlay
extends PlacePlay
## The firm's own premises beside Gittan's shop: she shows the room, Jocke brings the computer, the player says
## where the desk goes and wires the place from nothing, tells Jocke a rule on the phone, writes the line for
## the window, and Micke comes in and sits down.
##
## Everything shown is worked out from the state in _show_room(), so that a game that is loaded looks the same.

const PLACE := OutWork.OFFICE
## The paper for Gittan's daughter, in its own metres: the writing begins and ends here, and is this wide.
const SIGN_TOP := -0.120
const SIGN_BOTTOM := 0.136
const SIGN_WIDE := 0.180
const SIGN_GAP := 0.010
const PC := OutWork.OFFICE_PC
const ROUTER := OutWork.OFFICE_ROUTER
const HOLD := Vector3(0.0, -0.36, -0.58)     ## what is carried, seen from the eyes
const DARK_STEPS := 1.6   ## metres in the dark before Jocke says where the switch is
const SHOP_BOX: PackedStringArray = ["r5", "r5g"]
## What Gittan says when it is looked at: the place in data/office_talk.json, and for what she can also be
## asked, the line that is ticked off by it.
const SHE_TELLS: Dictionary = {"hooks": "gittan/hooks", "ovals": "gittan/ovals", "basin": "gittan/sink", "mirrors": "say/mirrors", "hood": "say/hood", "o_fibre": "say/internet"}

var _words: Dictionary = {}
var _sign_sheet: SignSheet
var _tell_sheet: TellRuleSheet
var _held: Node3D                ## the router on its way to the counter
var _held_home: Transform3D
var _asked_seen: int = 0         ## how often Jocke had been rung when the page for a rule was last offered
var _asked_step: String = ""
var _leaving: Array[String] = [] ## who is on the way out of the door
var _jocke_by: String = ""       ## which desk Jocke has been put beside
var _told_it: Array[String] = [] ## what she has said about the room this evening
var _seated: Node3D              ## Micke under the hood
var _show: DeskShow              ## the desk is being put together, or null
var _building: bool = false      ## from the yes to a desk until it stands there
var _pictures: Dictionary = {}     ## of the papers on the wall, so that they are not drawn again every evening
var _letter_in_hand: bool = false ## it has been opened and is being read
var _dark_steps: float = 0.0      ## metres walked since the light went out, or since the door
var _answers_at: String = ""      ## where the desk stood when its computer was made to answer all over
var _says_back: bool = false      ## the desk is half built, and the player has just come in to it
var _coming_in: bool = true      ## the room is shown for the first time: nothing in it starts just now
var _by_the_door: bool = true    ## the player has just come in, or is on the way out
var _fix: FixPlay                ## the October update on the computer here, and the list on the wall
const StandardPlay := preload("res://game/play/standard_play.gd")
var how: StandardPlay             ## the paper with how we do it, on the desk
var lamp: LampPlay                ## the start lamp in the window, and the telephone on the desk
var second: SecondDeskPlay         ## the second place to work, on its way from the wall to where it stands
var spring: SpringDesk            ## the two letters of January, and the note for the window
var bill: BillPlay                      ## the two bills nobody has paid
var march: MarchPlay              ## two Mondays in March: the form, the post, Zeb, and the number that is sent out
var on_call: PhoneDesk             ## the letter about the street, and the paper with who has the phone at night
var _gavle: AuctionThings         ## what was bought at the auction
var console: ConsolePlay          ## the switch from there on the counter, its cable and what is typed to it
var _roof: RoofThings             ## the way up on the roof, and what comes down from it
var _copies: OfficeCopies         ## the program on our computer that sends a copy to the garage every night


func office() -> Dictionary:
	return _firm()["office"] as Dictionary


func _room() -> OfficeRoom:
	return room as OfficeRoom


func _say(key: String, values: Dictionary = {}) -> String:
	return str(_words[key]).format(values)


# ---------------------------------------------------------------------------
# Coming and going

func _on_build() -> void:
	_words = GarageGame._read_data("res://data/place_prompts.json")["office"]
	_fix = FixPlay.new(_game, self)
	lamp = LampPlay.new(_game, self)
	lamp.build()
	spring = SpringDesk.new(_game, self)
	spring.build()
	second = SecondDeskPlay.new(_game, self)
	bill = BillPlay.new(_game, self)
	bill.build()
	march = MarchPlay.new(_game, self)
	march.build()
	on_call = PhoneDesk.new(_game, self)
	on_call.build()
	_gavle = AuctionThings.new(_game, self)
	how = StandardPlay.new(_game, self)
	console = ConsolePlay.new(_game, self)
	_roof = RoofThings.new(_game, self)
	_sign_sheet = SignSheet.new()
	_sign_sheet.sign_requested.connect(_on_sign)
	_game._places.add_sheet(_sign_sheet)
	_tell_sheet = TellRuleSheet.new()
	_tell_sheet.rule_add_requested.connect(func(rule: Dictionary) -> void: _tell_jocke(rule, -1))
	_tell_sheet.rule_change_requested.connect(func(id: int, rule: Dictionary) -> void: _tell_jocke(rule, id))
	_tell_sheet.note_requested.connect(_game._desk._open_note)
	_game._places.add_sheet(_tell_sheet, true)
	_game._places.talks.ended.connect(_on_talk_ended)


func _on_enter() -> void:
	_coming_in = true
	_by_the_door = true
	var screen: PcScreen = _game._monitors[PC].screen
	screen.server_connect_requested.connect(_game._pc._on_server_connect.bind(PC))
	screen.server_connect_to_requested.connect(_game._pc._on_server_connect_to.bind(PC))
	screen.machine_create_requested.connect(_game._work._on_machine_create)
	screen.machine_change_requested.connect(_game._work._on_machine_change)
	screen.watch_requested.connect(_game._work._on_watch)
	screen.machine_power_requested.connect(_game._pc._on_machine_power)
	screen.machine_delete_requested.connect(_game._pc._on_machine_delete)
	screen.mail_reply_sent.connect(_game._mail._on_mail_reply_sent)
	screen.mail_action.connect(_game._mail._on_mail_action)
	screen.mail_opened.connect(_game._mail._on_mail_opened)
	_told_it.clear()
	_answers_at = ""
	_leaving.clear()
	_jocke_by = ""
	_asked_step = _game._asked_step
	_asked_seen = _game._asked
	_who_is_here()
	_fix.enter()
	lamp.enter()
	spring.enter()
	second.enter()
	bill.enter()
	march.enter()
	on_call.enter()
	_gavle.enter()
	how.enter()
	console.enter()
	_roof.enter()
	mix.play("glass_door_shut")


## Whoever comes in and puts out a hand for the switch need not be told where it is. He says it to somebody who has
## taken a few steps in the dark.
func walks_in_the_dark() -> bool:
	return _dark_steps > DARK_STEPS


func _process(delta: float) -> void:
	if room == null or not is_here() or bool(office()["light"]):
		_dark_steps = 0.0
	elif not _game._day_busy:
		_dark_steps += Vector2(_player.velocity.x, _player.velocity.z).length() * delta


## The casing, the keyboard and the computer mean the same as the picture on the screen.
func _computer_answers() -> void:
	(room.get_node("Desk/Monitor/UseScreen") as Interactable).answer_with(
			[room.get_node("Desk/Monitor/Model"), room.get_node("Desk/Keyboard"), room.get_node("Desk/Pc")] as Array[Node3D], [room.get_node("Desk/Top")] as Array[Node3D])


func _on_leave() -> void:
	_fix.leave()
	lamp.leave()
	spring.leave()
	second.leave()
	bill.leave()
	march.leave()
	on_call.leave()
	_gavle.leave()
	how.leave()
	console.leave()
	_roof.leave()
	_copies = null
	if _show != null:
		# What is done is kept by the host, and Jocke waits here with the rest.
		_show.stop()
		_show = null
	_building = false
	if bool((office().get("hood", {}) as Dictionary).get("on", false)):
		# It is still in the ear on the way to the car.
		_sounds.start_loop("hood_run", -17.0)
		_sounds.stop_loop("hood_run", 5.0)
	if _held != null:
		_player.carrying = false
	_held = null
	_seated = null


func _furnish() -> void:
	_room().set_desk(str(office()["desk"]))


func _on_change(before: Dictionary) -> void:
	_who_is_here()
	_show_room()
	_fix.change(before)
	lamp.change(before)
	spring.change()
	second.change()
	march.change()
	on_call.change()
	_gavle.change()
	how.change()
	console.change(before)
	bill.change()
	_roof.change()
	if _show == null and not _building and room != null and not (office()["desk_left"] as Array).is_empty() and jocke() != null:
		_go_on_building()
	_coming_in = false


## Everything in the room that follows from the state.
func _show_room() -> void:
	var now: Dictionary = office()
	var today: int = int(_firm()["day"])
	var it: OfficeRoom = _room()
	var painted: bool = str(now["sign"]) != "" and int(now["sign_day"]) >= 0 and int(now["sign_day"]) <= today
	var rented: bool = str(now["state"]) != "offered"
	var desk: String = str(now["desk"])
	it.set_paper(bool(now["paper"]) and not painted, _coming_in or painted)
	it.set_sign(str(_firm()["name"]) if painted else "", str(now["sign"]) if painted else "")
	it.set_to_let(not rented)
	it.set_open(painted)
	it.set_desk(desk)
	it.set_furniture(desk != "")
	it.set_globe_mended(desk != "")
	it.set_lights(bool(now["light"]))
	it.set_desk_lamp(desk != "" and bool(now["desk_lamp"]))
	it.set_bicycle(today % 3 != 0)
	(it.get_node("Salon/WallCalendar") as Node3D).visible = rented  # ours, on her nail
	for spot: Interactable in _spots("thing"):
		if spot.target == "calendar":
			spot.enabled = rented
	var hood: bool = bool((now.get("hood", {}) as Dictionary).get("on", false))
	it.set_hood(hood, _coming_in)
	mix.set_hood(hood, not _coming_in)
	if _seated != null:
		_seated.call("set_blown", hood, _coming_in)
	for spot: Interactable in _spots("hood"):
		spot.enabled = rented
	for spot: Interactable in _spots("paper"):
		spot.enabled = rented and bool(now["paper"])  # on its way down there is nothing more to click
	if desk != "" and desk != _answers_at and _show == null and (now["desk_left"] as Array).is_empty():
		_answers_at = desk
		_computer_answers()
	if desk != "":
		(it.get_node("Desk/Clipboard/Drawing") as SketchPaper).show_place(PLACE, _state)
	if _show != null:
		_show.apply()

	# The router stands on the counter when it has been put there, and its lead with it.
	var router: bool = bool((_state["devices"][ROUTER] as Dictionary)["present"])
	(it.get_node("Firm/Router") as Node3D).visible = router
	it.set_router(str((_state["devices"][ROUTER] as Dictionary).get("model", "")))
	var hers: bool = bool((_state["devices"][WalkIn.PC] as Dictionary)["present"])
	(it.get_node("Firm/BarbroPc") as Node3D).visible = hers
	(it.get_node("Firm/BarbroLid") as Node3D).visible = hers
	CableMath.look_round(room)
	for lead: String in ["RouterPower", "RouterPowerAdapter"]:
		(it.get_node("Firm/" + lead) as Node3D).visible = router
	var waiting: Dictionary = _brought()
	for box: String in ["OldRouter", "ShopBox"]:
		(it.get_node("Brought/" + box) as Node3D).visible = not waiting.is_empty() and str(waiting["item"]) != RoofThings.R8 and (box == "ShopBox") == SHOP_BOX.has(str(waiting["item"]))
	if not waiting.is_empty() and SHOP_BOX.has(str(waiting["item"])):
		(it.get_node("Brought/ShopBox/PickUp") as Interactable).target = str(waiting["item"])
	(it.get_node("Brought/PutRouter") as Interactable).enabled = _held != null
	if _held != null and waiting.is_empty():
		_put_down()

	(it.get_node("Papers/Terms") as Node3D).visible = desk == ""
	if desk == "":
		_write_the_slip(it.get_node("Papers/Terms/Slip") as Node3D)
	# On the floor inside the door until it has been opened, and then on the wall.
	var opened: bool = (_firm()["seen"] as Dictionary).has("read_isp_office") and not _letter_in_hand
	(it.get_node("Papers/IspEnvelope") as Node3D).visible = _has_letter("isp_office") and not (_firm()["seen"] as Dictionary).has("read_isp_office")
	(it.get_node("Papers/IspLetter") as Node3D).visible = _has_letter("isp_office") and opened
	if _has_letter("isp_office"):
		(it.get_node("Papers/IspLetter/Values") as Label3D).text = _printed_values()
	var sign_paper: Node3D = it.get_node("Papers/SignPaper") as Node3D
	sign_paper.visible = not painted and _has_mail("gittan_sign")
	write_sign_paper(sign_paper, str(_firm()["name"]), str(now["sign"]))
	for place_name: String in OfficeRoom.DESK_PLACES:
		(it.get_node("Papers/Tape" + OfficeRoom.DESK_PLACES[place_name]) as Node3D).visible = desk == "" and is_present("jocke")

	var wall: PaperWall = it.get_node("Papers/Wall") as PaperWall
	wall.pictures = _pictures
	wall.show_wall(_state, _game._desk.contracts())

	# What is only there to be looked at has somebody who tells about it, or is not offered.
	for spot: Interactable in _spots("look"):
		spot.enabled = is_present("gittan") and SHE_TELLS.has(spot.target) and str(now["state"]) == "offered" and not _told_it.has(spot.target)


## Gittan's mail about the window has been read. Before that the brown paper stays, whoever clicks it.
func _has_asked_about_the_window() -> bool:
	return _has_mail("gittan_sign") and (_firm()["seen"] as Dictionary).has("mail_gittan_sign") or str(office()["sign"]) != ""


## The three things on the paper in the window stand under each other, whatever the firm is called: the name gets as small as it
## takes to keep it on two lines, and what is under it moves down.
static func write_sign_paper(paper: Node3D, firm: String, line: String) -> void:
	var at: float = SIGN_TOP
	var left: float = SIGN_BOTTOM - SIGN_TOP
	var rows: Array[Array] = [["Firm", firm, 0.036, 2], ["Ask", (paper.get_node("Ask") as Label3D).text, 0.025, 3], ["Line", line, 0.028, 2]]
	# Two lines of the largest letters fit as they are. Only when all of it together is too high is all of it written smaller.
	for part: float in [1.0, 0.92, 0.85, 0.78] as Array[float]:
		var high: float = SIGN_GAP * 2.0
		for row: Array in rows:
			high += _write_row(paper.get_node(str(row[0])) as Label3D, str(row[1]), float(row[2]) * part, int(row[3]))
		if high <= left:
			break
	for row: Array in rows:
		var label: Label3D = paper.get_node(str(row[0])) as Label3D
		label.position.z = at
		at += _height_of(label) + SIGN_GAP


## Written as large as `em` metres, or smaller until it takes no more than `most` lines and no word is broken. Returns how high it is.
static func _write_row(label: Label3D, text: String, em: float, most: int) -> float:
	var column: float = SIGN_WIDE
	label.text = text
	for part: float in [1.0, 0.9, 0.8, 0.7, 0.6, 0.5, 0.42] as Array[float]:
		label.pixel_size = em * part / float(label.font_size)
		label.width = column / label.pixel_size
		var widest: float = 0.0
		for word: String in text.split(" "):
			widest = maxf(widest, label.font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x)
		if widest <= label.width and _lines_of(label) <= most:
			break
	return _height_of(label)


static func _lines_of(label: Label3D) -> int:
	return roundi(_size_of_text(label).y / label.font.get_height(label.font_size))


## As the label itself breaks it: between words, and inside one that is longer than the paper is wide.
static func _size_of_text(label: Label3D) -> Vector2:
	return label.font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, label.width, label.font_size, -1,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)


static func _height_of(label: Label3D) -> float:
	return 0.0 if label.text == "" else _size_of_text(label).y * label.pixel_size


func _has_letter(id: String) -> bool:
	return SiteMail.letters(_state).any(func(letter: Dictionary) -> bool: return str(letter["id"]) == id)


func _has_mail(id: String) -> bool:
	return (_firm()["clinic"]["mails"] as Array).any(func(mail: Dictionary) -> bool: return str(mail["id"]) == id)


## The router that stands by the door, or {}. It comes in with Jocke and the desk, when that is up.
func _brought() -> Dictionary:
	if _show != null or str(office()["desk"]) == "" or arrived().is_empty():
		return {}
	return arrived()[0]


# ---------------------------------------------------------------------------
# People

func _who_is_here() -> void:
	var here: Array[String] = SiteTalk.present(_state)
	for who: String in people.keys():
		if spring.chairs.owns(who):
			continue         # they come and go with the chair they sit on
		# Whoever is in the middle of saying something finishes it first.
		if not here.has(who) and not bill.owns(who) and _game._places.talks.who != who and not _leaving.has(who):
			if _coming_in or _game._day_busy:
				_gone(who)  # nobody sees it
			else:
				_goes(who)
	for who: String in here:
		if not people.has(who) and not spring.chairs.owns(who):
			_come(who)
	# He is put beside the desk once. After that he turns by himself, to whoever he talks to.
	if people.has("jocke") and str(office()["desk"]) != _jocke_by and _show == null and not _building:
		_jocke_by = str(office()["desk"])
		people["jocke"].transform = _beside_desk()


func _gone(who: String) -> void:
	if people[who] == _seated:
		_seated = null
		mix.set_sitting("SeatMicke", false, false)
	people[who].queue_free()
	people.erase(who)


func _come(who: String) -> void:
	var node: Node3D
	var where: String
	match who:
		"gittan":
			node = GittanView.new()
			where = "StandGittan"
		"jocke":
			node = _view("jocke_indoors", JockeStandingView)
			(node as JockeStandingView).indoors = true
			where = "StandJocke"
		WalkIn.WHO:
			node = BarbroView.new()
			(node as BarbroView).computer = _room().get_node("Firm/BarbroPc") as Node3D
			where = "StandMicke"
		"rolf":
			node = RolfView.new()
			(node as RolfView).has_bag = true
			where = "StandMicke"
		_:
			if SiteTalk.has_heard(_state, "micke/first"):
				_sit_micke(false)
				return
			node = _view("micke", VisitorView)
			where = "StandMicke"
	node.name = who.capitalize()
	node.transform = _room().place_of(where)
	room.add_child(node)
	add_person(who, node, str(SiteTalk.at(who + "/name")))
	if who == WalkIn.WHO:
		make_solid(who, 0.34)  # the hood stands out in front of her face


## A model with the script that moves it, as in the garage.
func _view(model: String, script: GDScript) -> Node3D:
	var node: Node3D = script.new() as Node3D
	var body: Node3D = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate() as Node3D
	node.add_child(body)
	return node


## Micke in the chair under the hood.
func _sit_micke(heard: bool) -> void:
	if people.has("micke"):
		_gone("micke")
	_seated = _view("micke", VisitorSeatedView)
	_seated.name = "MickeSeated"
	var seat: Transform3D = _room().place_of("SeatMicke")
	seat.origin.y = 0.0
	_seated.transform = seat
	room.add_child(_seated)
	_seated.call("set_blown", bool((office().get("hood", {}) as Dictionary).get("on", false)), true)
	add_person("micke", _seated, str(SiteTalk.at("micke/name")))
	(_seated.get_node("Talk") as Node3D).position = Vector3(0, 0.95, 0.05)
	mix.set_sitting("SeatMicke", true, heard)


## Whoever has nothing more to do here goes. It is dark for a moment, the door is heard, and nobody has seen them
## vanish. Until it is dark they stand where they stood, whatever else happens meanwhile.
func _goes(who: String) -> void:
	_leaving.append(who)
	while _game._day_busy:
		await _game.get_tree().process_frame
	if is_here() and people.has(who):
		await _game._evenings._behind_a_card("", 0.4, ["glass_door_open", "glass_door_shut"], func() -> void:
			if people.has(who):
				_gone(who))
	_leaving.erase(who)


## Jocke stands where he sees the screen and is in nobody's way: beside the chair, whichever place was chosen.
func _beside_desk() -> Transform3D:
	return _room().place_of({"window": "StandJockeDesk" if _room().second_place == "" else "StandJocke", "mirrors": "StandJockeMirrors", "sink": "StandJockeSink"}.get(str(office()["desk"]), "StandJocke"))


## He has asked where to sit. He finds it himself, and goes on from there.
func _on_talk_ended(who: String) -> void:
	if is_here() and not SiteTalk.present(_state).has(who) and people.has(who) and not spring.chairs.owns(who):
		if not _leaving.has(who):
			_goes(who)
		return
	if not is_here() or who != "micke" or bool(office()["micke"]) or not SiteTalk.has_heard(_state, "micke/first") or _seated != null:
		return
	await _game._evenings._behind_a_card("", 0.5, [], func() -> void: _sit_micke(true))
	if is_here():
		talk_to("micke")


# ---------------------------------------------------------------------------
# What can be clicked

func _prompt(target: Interactable, free_hands: String) -> Array:
	if second.is_held():
		return second.prompt(target, free_hands)
	var about_bills: Array = bill.prompt(target, free_hands)
	if not about_bills.is_empty():
		return about_bills
	if how.is_held():
		return how.prompt(target, free_hands)
	var own: Array = spring.prompt(target, free_hands) if spring.is_held() else second.prompt(target, free_hands) + lamp.prompt(target, free_hands) + how.prompt(target, free_hands) + march.prompt(target, free_hands) + on_call.prompt(target, free_hands) + spring.prompt(target, free_hands)
	if own.is_empty():
		own = console.prompt(target, free_hands)
	if not own.is_empty():
		return own
	if _held != null:
		if target.kind == "put":
			return [RoofThings.say("put") if _is_r8(_held) else _say("put"), true, ""]
		return [_say("hands"), false, ""] if target.kind != "port" else []
	if _show != null and _show.is_carrying() and target.kind != "piece":
		return [_show.blocked(), false, ""]
	if _show != null and target.kind in ["person", "port", "router5"]:
		return [_say("desk_first"), false, ""]
	match target.kind:
		RoofThings.KIND:
			return _roof.prompt(target, free_hands)
		"piece":
			return _show.prompt(target.target, free_hands) if _show != null else []
		"hood":
			return [_say("hood_out" if _room().hood else "hood_in"), free_hands == "", free_hands]
		"thing":
			if _game._desk.wall_prompt(target.target) != "":
				return [_game._desk.wall_prompt(target.target), free_hands == "", free_hands]
			var key: String = "sign_change" if target.target == "sign" and str(office()["sign"]) != "" else target.target
			return [_say(key), free_hands == "", free_hands] if _words.has(key) else []
		"light":
			if target.target == "desk_lamp":
				return [_say("lamp_off" if bool(office()["desk_lamp"]) else "lamp_on"), free_hands == "", free_hands]
			return [_say("light_off" if bool(office()["light"]) else "light_on"), free_hands == "", free_hands]
		"paper":
			if not _has_asked_about_the_window():
				return [_say("paper_wait" if str(office()["state"]) != "rented" and not _has_mail("gittan_sign") else "paper_later"), false, ""]
			return [_say("paper_down"), free_hands == "", free_hands]
		"look":
			return [_say("look_" + target.target), free_hands == "", free_hands]
		AuctionThings.KIND:
			return _gavle.prompt(target, free_hands)
		"desk":
			return [_say("desk_" + target.target), free_hands == "", free_hands]
		"box":
			return [_say("pick_up", {"thing": str(_state["devices"][ROUTER]["name"]) if target.target == "r5_attic" else str(order_of(target).get("name", ""))}), free_hands == "", free_hands]
	return []


func _use(target: Interactable) -> bool:
	if not second.is_held() and bill.use(target) or how.is_held() and how.use(target):
		return true
	if second.use(target) or spring.is_held() and spring.use(target) or lamp.use(target) or how.use(target) or march.use(target) or on_call.use(target) or spring.use(target) or console.use(target):
		return true
	if _held != null:
		if target.kind == "put":
			_place_router()
		else:
			_hud.nudge_prompt()
		return true
	if _show != null and (target.kind in ["person", "port", "router5"] or _show.is_carrying() and target.kind != "piece"):
		_hud.nudge_prompt()
		return true
	match target.kind:
		RoofThings.KIND:
			_roof.use(target)
		"piece":
			if _show != null:
				_show.use(target.target)
		"hood":
			_plug_hood()
		"thing":
			_open(target.target)
		"light":
			if target.target == "desk_lamp":
				_host.submit(SetLightCommand.new(not bool(office()["desk_lamp"]), SetLightCommand.DESK))
				_sounds.play_at("bed_lamp_click", target.global_position, -4.0)
				return true
			_host.submit(SetLightCommand.new(not bool(office()["light"])))
			_sounds.play_at("wall_switch", target.global_position, -4.0)
		"paper" when not _has_asked_about_the_window():
			_hud.nudge_prompt()
		"paper":
			_host.submit(TakePaperCommand.new())
		"look":
			_she_tells(target.target)
		AuctionThings.KIND:
			_gavle.use(target)
		"desk":
			_choose_desk(target.target)
		"box":
			_pick_up(target)
		"person" when target.target == "jocke" and SiteTalk.topic(_state, "jocke") == "":
			_game._talk._say_again()
		_:
			return false
	return true


func _open(thing: String) -> void:
	if _game._desk.use_wall(_room().get_node("Papers/Wall") as PaperWall, thing):
		return
	match thing:
		"calendar":
			_game._desk._open_thing(thing)  # the same page as in the garage
		"terms":
			var terms: Dictionary = SiteMail.letter(_state, _game._isp, "gittan_terms")
			_show_page(terms, "hand", terms["lines"] as Array, terms["own"] as Array)
			_note("paper_gittan")
		"letter_isp", "letter_isp_new":
			if thing == "letter_isp_new":
				_letter_in_hand = true
				_game._paper_sheet.closed.connect(_tape_it_up, CONNECT_ONE_SHOT)
			var letter: Dictionary = SiteMail.letter(_state, _game._isp, "isp_office")
			_show_page(letter, "letter", letter["lines"] as Array)
			_note("read_isp_office")
		"drawing":
			show_drawing()
		"sign":
			_sign_sheet.show_sign(_state)
			_game._desk._show_sheet(_sign_sheet)


## Our own figures lie with Gittan's paper once somebody has read it. The same rows as on the page.
func _write_the_slip(slip: Node3D) -> void:
	slip.visible = (_firm()["seen"] as Dictionary).has("paper_gittan")
	if not slip.visible:
		return
	var rows := PackedStringArray()
	var sums := PackedStringArray()
	for row: String in SiteMail.letter(_state, _game._isp, "gittan_terms")["own"] as Array:
		var parts: PackedStringArray = row.split("\t")
		if parts.size() > 1 or rows.is_empty():
			rows.append(parts[0])
			sums.append(parts[1] if parts.size() > 1 else "")
	(slip.get_node("Rows") as Label3D).text = "\n".join(rows)
	(slip.get_node("Sums") as Label3D).text = "\n".join(sums)


## The letter has been read, and goes up on the wall beside the fibre box.
func _tape_it_up() -> void:
	_letter_in_hand = false
	_show_room()
	_sounds.play_at("paper", (_room().get_node("Papers/IspLetter") as Node3D).global_position, -3.0)
	_hud.say(_say("letter_taped"), 5.0)


## The numbers as they stand on the letter, in the words of the letter in the garage.
func _printed_values() -> String:
	var out := PackedStringArray()
	for line: String in SiteMail.letter(_state, _game._isp, "isp_office")["lines"] as Array:
		for pair: Array in [["IP address:", "IP-adress"], ["Second IP address:", "Extra IP-adress"], ["Subnet mask:", "Nätmask"], ["Gateway:", "Gateway"], ["Name server:", "Namnserver"]]:
			if line.begins_with(pair[0]):
				out.append(str(pair[1]).rpad(17) + line.trim_prefix(pair[0]).strip_edges())
	return "\n".join(out)


func _show_page(page: Dictionary, kind: String, lines: Array, own: Array = []) -> void:
	_game._paper_sheet.call("show_paper", {"title": page["heading"], "kind": kind, "pen": "blue", "lines": lines, "own": own}, {})
	_game._desk._show_sheet(_game._paper_sheet)


func _note(key: String) -> void:
	if not (_firm()["seen"] as Dictionary).has(key):
		_host.submit(NoteSeenCommand.new(key))


## Gittan tells about what the player looks at. What she could be asked about too is ticked off by it.
func _she_tells(what: String) -> void:
	_told_it.append(what)
	var path: String = str(SHE_TELLS[what])
	if path.begins_with("say/"):
		var line: String = path.trim_prefix("say/")
		if SiteTalk.says(_state, "gittan").has(line):
			_host.submit(TalkCommand.new("gittan", line))
		say_aloud("gittan", " ".join(PlaceTalk.lines(_state, "gittan", path)))
	else:
		say_aloud("gittan", SiteTalk.words(path))
	_show_room()


# ---------------------------------------------------------------------------
# The desk and the router

## Jocke fetches what is in the car, in the dark. The desk is there from now on, as far as the host knows. What is
## seen after it is how the two of them put it up.
func _choose_desk(where: String) -> void:
	if _game._day_busy:
		return
	var reply: Array[Dictionary] = [{}]
	_building = true
	await _game._evenings._behind_a_card("", 0.3, ["glass_door_open", "desk_leaf", "glass_door_shut"], func() -> void:
		reply[0] = _host.submit(SetDeskCommand.new(where, true))
		if bool(reply[0]["ok"]) and is_here():
			_begin_show(_show_words())
			_face_the_parts(where)
			_game._save())
	if not bool(reply[0]["ok"]):
		_building = false
		_hud.say(str(reply[0]["text"]), 6.0)
	elif _show != null:
		_show.say_first()
		_game._steps._refresh_guide()


## The card goes up, and the player has the two trestles in front of them and the place for the desk behind those.
func _face_the_parts(where: String) -> void:
	var feet: Vector3 = room.to_global(DeskShow.BEGINS[where][0])
	var to: Vector3 = room.to_global(DeskShow.BEGINS[where][1]) - feet
	_player.place_at(Transform3D(Basis.looking_at(Vector3(to.x, 0, to.z), Vector3.UP), feet))
	var eye: float = _player.camera().global_position.y - feet.y
	_player.led(feet, 0.0, atan2(to.y - eye, Vector2(to.x, to.z).length()))


func _begin_show(words: Dictionary) -> void:
	var where: String = str(office()["desk"])
	_show = DeskShow.new()
	_show.name = "DeskShow"
	room.add_child(_show)
	_show.finished.connect(_desk_is_up.bind(where))
	_show.begin(self, where, words, office()["desk_left"] as Array)


## Somebody comes back to a desk that is half built, or opens a game that was closed there.
func _go_on_building() -> void:
	_building = true
	_says_back = true
	_begin_show(_words["show"] as Dictionary)
	_show_room()


## What is said while the desk is put up. In the dark he begins with the light, unless he has mentioned it already.
func _show_words() -> Dictionary:
	var words: Dictionary = (_words["show"] as Dictionary).duplicate()
	if SiteLines.remarks(_state).has("room_dark"):
		_note("remark_room_dark")
		words["say_trestles"] = words["say_trestles_dark"]
	return words


## It stands there. What he thinks of the place, and only then what there is to do.
func _desk_is_up(where: String) -> void:
	_show.queue_free()
	_show = null
	_building = false
	_jocke_by = str(office()["desk"])
	if room == null or not room.is_inside_tree():
		return
	_show_room()
	_step_aside()
	_game._talk._say_remark_first("desk_" + where)
	_game._talk._friend_check()
	_game._steps._refresh_guide()


func in_the_middle_of() -> Dictionary:
	if not lamp.quiet_card().is_empty():
		return lamp.quiet_card()
	if _show != null:
		return _show.card()
	if not how.card().is_empty():
		return how.card()
	# Between the host's yes and the first look at it nothing is said about the next step either.
	return {"task": _words["show"]["task"], "where": "", "say": ""} if _building and str(office()["desk"]) != "" else {}


func _plug_hood() -> void:
	var on: bool = not _room().hood
	var reply: Dictionary = _host.submit(PlugHoodCommand.new(on))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play_at("plug_strip_in" if on else "plug_strip_out", (room.get_node("Places/SocketHood") as Node3D).global_position, -2.0)
	if _seated != null:
		say_aloud("micke", str(SiteTalk.at("micke/hood_on" if on else "micke/hood_off")))


## Whoever comes to the door with the hood running hears its bell.
func _listen_at_the_door() -> void:
	var away: float = _player.global_position.distance_to((room.get_node("Room/UseDoor") as Node3D).global_position)
	if away > 2.4:
		_by_the_door = false
	elif away < 1.75 and not _by_the_door:
		_by_the_door = true
		mix.ring_hood()


## The desk may have been put down where the player stood, or the chair rolled there. Whoever stands beside it stays there.
func _step_aside() -> void:
	var desk: Transform3D = (room.get_node("Desk") as Node3D).global_transform
	var at: Vector3 = desk.affine_inverse() * _player.global_position
	var chair: Vector3 = desk.affine_inverse() * (room.global_transform * _room().chair_at_desk()).origin
	if absf(at.x) < OfficeRoom.DESK_SIZE.x / 2.0 + 0.25 and absf(at.z) < OfficeRoom.DESK_SIZE.y / 2.0 + 0.25 or Vector2(at.x - chair.x, at.z - chair.z).length() < 0.50:
		_player.global_position = desk * Vector3(clampf(at.x, -0.7, 0.7), 0.0, 1.5)


func _pick_up(target: Interactable) -> void:
	_held = target.get_parent() as Node3D
	_held_home = _held.global_transform
	InArms.take(_held)
	target.enabled = false
	_player.carrying = true
	var spot := room.get_node("Brought/PutRouter") as Interactable
	spot.enabled = true
	# With the new one in the arms the old one means its place, its sockets too.
	spot.goes_first = 1 if _is_r8(_held) else 0
	var over: Array[Node3D] = []
	if _is_r8(_held):
		over.append(_devices[ROUTER])
		_look_up_at(_devices[ROUTER].global_position + Vector3(0, 0.05, 0))
	spot.answer_for(over)
	_sounds.play_at("cable_drop", _held.global_position, -8.0)
	_game._steps._refresh_guide()


func _put_down() -> void:
	(_held.get_node("PickUp") as Interactable).enabled = true
	InArms.let_go(_held)
	_held.global_transform = _held_home
	_held = null
	_player.carrying = false
	(room.get_node("Brought/PutRouter") as Interactable).enabled = false


func _place_router() -> void:
	var spot: Interactable = _held.get_node("PickUp") as Interactable
	var is_new: bool = _is_r8(_held)
	var reply: Dictionary = unpack(spot, is_new)
	if bool(reply["ok"]) and _held != null:
		_put_down()
	if bool(reply["ok"]) and is_new:
		_hud.say(str(_game._places.outing.words["swapped"]).format({"thing": "R8"}), 6.0)
	_game._steps._refresh_guide()


## The one that goes in where another router stands, with all its settings and cables.
static func _is_r8(box: Node3D) -> bool:
	return (box.get_node("PickUp") as Interactable).target == RoofThings.R8


func has_hands_full() -> bool:
	return second.is_held() or lamp.is_held() or spring.is_held() or bill.is_held() or how.is_held() or console.has_hands_full()


func click() -> bool:
	return spring.click() or bill.click()


func paper_prompt() -> Array:
	return spring.paper_prompt() + bill.paper_prompt()


func _put_back() -> bool:
	if second.put_back() or lamp.put_back() or spring.put_back() or bill.put_back() or how.put_back() or console.put_back():
		return true
	if _show != null:
		return _show.put_back()
	if _held == null:
		return false
	_put_down()
	_sounds.play_at("cable_drop", _held_home.origin, -5.0)
	_game._steps._refresh_guide()
	return true


# ---------------------------------------------------------------------------
# The computer, and Jocke on the phone

func _features_of(id: String) -> Dictionary:
	if id in [WalkIn.PC, SecondDesk.PC]:
		return {"dns": true, "auto": true}  # somebody else's: nothing of ours is on it
	var firm: Dictionary = _firm()
	# The mail and the server are somewhere else, so they come when the computer gets out, and stay after that.
	var online: bool = OutWork.OFFICE_PC == id and (bool(office()["online"]) or not str(office()["state"]) in ["offered", "rented"])
	return {"dns": true, "auto": true, "mail": online, "server": online and _game._pc._server_window_wanted(firm), "server_port": true,
			"server_door": office().get("door", {}) if bool(office()["reached"]) else {}, "vlan": _game._room._has_managed_switch()}


func show_on_screen(id: String, at_start: bool) -> void:
	super(id, at_start)
	var screen: PcScreen = _game._monitors[id].screen
	screen.set_mail(_game._mail._inbox())
	screen.show_server(_state["devices"][GarageGame.SERVER])
	_game._work._show_on_screen(screen)
	screen.set_customers(_game._pc._customer_names())
	if id == PC:
		console.show_on_screen(screen)
	if id == PC and str(_roof.its().get("state", "")) == Roofs.OVER:
		if _copies == null:
			_copies = OfficeCopies.attach(screen)
		_copies.show_state(_roof.its(), str(_state["devices"][GarageGame.SERVER]["name"]))


func _on_process(delta: float) -> void:
	_fix.on_process(delta)
	lamp.on_process(delta)
	spring.on_process(delta)
	second.on_process(delta)
	bill.on_process(delta)
	how.on_process(delta)
	march.on_process(delta)
	_gavle.process(delta)
	console.on_process(delta)
	if _held != null:
		var camera: Camera3D = _player.camera()
		var level := Basis(Vector3.UP, camera.global_basis.get_euler().y)
		var wanted := Transform3D(level, camera.global_position + level * HOLD)
		_held.global_transform = _held.global_transform.interpolate_with(wanted, clampf(delta * 14.0, 0.0, 1.0))
	if _says_back and not _game._day_busy:
		_says_back = false
		if _show != null:
			_show.say_back()
			_game._steps._refresh_guide()
	_offer_a_rule()
	_listen_at_the_door()


## Jocke has been rung about the server. He says what the rule is about, and the page to tell him it on comes up.
func _offer_a_rule() -> void:
	if _game._asked_step != _asked_step:
		_asked_step = _game._asked_step
		_asked_seen = 0
	if _game._asked == _asked_seen:
		return
	_asked_seen = _game._asked
	if GuideSites.can_dictate(_state) and str(Guide.targets(_state).get("thing", "")) == "phone" and not _tell_sheet.is_open:
		_show_rules()


func _show_rules() -> void:
	var rule: Dictionary = GuideSites.server_rule(_state)
	_tell_sheet.set_features(features_told(_firm()))
	_tell_sheet.show_rules((_state["devices"][DictateRuleCommand.ROUTER] as Dictionary).duplicate(true), _firm(), int(rule.get("id", -1)))
	_game._desk._show_sheet(_tell_sheet)


## What the page on the phone shows is about the router in the garage, whichever router the player looked at last.
static func features_told(firm: Dictionary) -> Dictionary:
	return {"dhcp": bool(firm["first"][0]), "outside": true, "second": str(firm["fibre"]["extra"]["state"]) == "active", "nets": false}


## He types in exactly that, and reads it back.
func _tell_jocke(rule: Dictionary, rule_id: int) -> void:
	var reply: Dictionary = _host.submit(DictateRuleCommand.new(rule, rule_id))
	_tell_sheet.show_result(reply)
	if not bool(reply["ok"]):
		return
	_game._desk._close_sheet()
	if SiteLines.lets_in_everybody(_state, SiteLines.rule_number(_state, int(reply["rule_id"]))):
		_note("remark_office_open_everybody")  # he says it now, and not once more
	_game._talk._friend_say(SiteLines.read_back(_state, reply), 0.4, true)


func _on_sign(text: String) -> void:
	var reply: Dictionary = _host.submit(SetSignCommand.new(text))
	_sign_sheet.show_result(reply)
	if bool(reply["ok"]):
		_sounds.play("paper", -6.0)


## With the router in the hands the card is about where to put it down.
func card_line() -> String:
	if console.is_held():
		return console.card_line()
	return (RoofThings.say("carried") if _is_r8(_held) else _say("carried")) if _held != null else lamp.card_line() + spring.card_line() + second.card_line()


func step_where(step: String) -> String:
	return bill.step_where(step) + how.step_where(step) + spring.chairs.step_where(step)


func leave_word(who: String) -> String:
	var word: String = bill.leave_word(who)
	return word if word != "" else spring.chairs.leave_word(who)


func seated_where(step: String) -> String:
	return console.seated_where(step)


func own_keys() -> Array:
	return console.own_keys()


# ---------------------------------------------------------------------------
# The yellow tags

func marks_for(target: Dictionary) -> Array[Dictionary]:
	var bills: Array[Dictionary] = bill.marks(target)
	if not bills.is_empty() or bill.is_held():
		return bills
	if _show != null:
		return _show.marks()
	if lamp.is_held():
		return [lamp.hook_mark()]
	if console.is_held():
		return [console.computer_mark()]
	if spring.is_held():
		return spring.held_marks()
	if second.is_held():
		return second.held_marks()
	if _held != null:
		var spot: Node3D = room.get_node("Brought/PutRouter") as Node3D
		return [{"text": _say("mark_put"), "at": spot.global_position + Vector3(0, 0.06, 0), "kind": "put", "targets": [ROUTER]}]
	if str(target.get("thing", "")) == "desk":
		var out: Array[Dictionary] = []
		for spot: Interactable in _spots("desk"):
			if spot.is_visible_in_tree():
				# Between the corners taped on the floor, and on the tape.
				spot.rest_box = AABB(Vector3(-1.06, -0.10, -0.54), Vector3(2.12, 0.08, 1.0))
				out.append({"text": _say("mark_desk"), "at": spot.global_position + Vector3(0, 0.30, 0), "kind": "desk", "targets": [spot.target]})
		return out
	return super(target)


func _mark(target: Dictionary) -> Dictionary:
	var list: Dictionary = _fix.mark(target)
	if not list.is_empty():
		return list
	for own: Dictionary in [lamp.mark(target), second.mark(target), march.mark(target), on_call.mark(target), spring.mark(target), bill.mark(target), how.mark(target), console.mark(target), _roof.mark(target)] as Array[Dictionary]:
		if not own.is_empty():
			return own
	match str(target["kind"]):
		"thing":
			match str(target["thing"]):
				"terms":
					if (_firm()["seen"] as Dictionary).has("paper_gittan"):
						return _mark_person("gittan")
					return _mark_paper("Papers/Terms", "mark_read", "terms")
				"sign":
					return _mark_paper("Papers/SignPaper", "mark_sign", "sign", 0.22)
				"box":
					for spot: Interactable in _spots("box"):
						if spot.is_visible_in_tree():
							return {"text": _say("mark_pick_up"), "at": spot.global_position + Vector3(0, 0.12, 0), "kind": "box", "targets": [spot.target]}
		"person":
			return _mark_person(str(target["who"]))
	return {}


func _mark_paper(path: String, key: String, thing: String, up: float = 0.08) -> Dictionary:
	return {"text": _say(key), "at": (room.get_node(path) as Node3D).global_position + Vector3(0, up, 0), "around": _game._steps._around(room.get_node(path) as Node3D), "kind": "thing", "targets": [thing]}


func _mark_person(who: String) -> Dictionary:
	if not people.has(who):
		return {}
	return {"text": _game._places.outing.person_mark(who, _names.get(who, "")), "at": over_head(who), "kind": "person", "targets": [who]}
