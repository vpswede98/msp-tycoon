class_name ClinicPlay
extends PlacePlay
## The dentist's, Kvarnbackens Tandvård: the reception and its card machine, the treatment room
## behind its door, the cupboard with the router and the switch, and the three who are there.

const NEED_CARDS := "card_out"
const SEEN_IN_PASSING := "k_xray"            ## its label says the address
const OUT_OF_SIGHT := 0.25                   ## how often Eva looks for a moment to move, seconds
const HOLD_OFFSET := Vector3(0.0, -0.42, -0.56)
## What means the same as the picture on a screen: the casing, the keyboard and the computer. id -> [the screen, all of that, the furniture that can be
## in front of it]. What lies or sits on them comes first, and so do the plugs at the back.
const COMPUTERS: Dictionary = {
	"k_rec": ["Reception/RecMonitor", ["Reception/RecMonitor/Model", "Reception/RecKeyboard", "Reception/RecPc"], ["Reception/Desk"]],
	"k_treat": ["Treatment/TreatMonitor", ["Treatment/TreatMonitor/Model", "Treatment/TreatKeyboard", "Treatment/TreatPc"], ["Treatment/Worktop"]],
	"k_xray": ["Treatment/XrayMonitor", ["Treatment/XrayMonitor/Model", "Treatment/XrayKeyboard", "Treatment/XrayPc"], ["Treatment/Trolley"]],
}
const TREATMENT_REACH := 2.5                  ## to the screen in the treatment room, past the chair
const EVA_ROUND := 0.20    ## metres round her that nobody else can stand in
const NARROW := "StandEvaPictures"   ## between the stool and the worktop, on the only way to the X-ray computer
const LOOK_UP := 0.7        ## seconds from the floor to the shelf
## The boxes on the floor: what is ordered -> the node of its box.
const BOXES: Dictionary[String, String] = {"r8": "BoxRouter", "s24v": "BoxSwitch", "r5_attic": "OldRouter", "r5w": "BoxRouterR5"}
const R8_HIGH := 0.049
const R8_HIGHER := 0.007
## The routers that stand on each other in the cupboard, and the case of each kind: half its width, its height and half its depth.
const STACK: PackedStringArray = ["k_router", "k_r8", "k_r5"]
const R5_CASE := Vector3(0.1015, 0.040, 0.0715)
const R8_CASE := Vector3(0.104, 0.047, 0.0715)
const FRONT_ROUND := 0.014   ## metres beside the middle of a front that still are on it
const ALONE_AT := Vector3(0, 0.05, 0)
## The cables somebody else put there, by one of their sockets.
const COLOURS: Dictionary[String, String] = {"k_fibre/lan": "2f5d9a", "k_router/lan1": "c9a227", "k_panel/c1": "8a8f93", "k_panel/c2": "8a8f93", "k_panel/c3": "2f5d9a",
		"k_treat/eth0": "8a8f93", "k_xray/eth0": "9a9c98", "k_panel/r3": "8a8f93", "k_rec/eth0": "8a8f93", "k_card/eth0": "3b3d3f", "k_air/lan1": "c9a227", "k_air/wan": "2f5d9a", "k_panel/c4": "8a8f93"}

## Two computers stand with their back to the wall, and the one in the treatment room has the head of the X-ray in front of its back. Their socket is
## reached round the side of the case: 1.0 for the side its own +X points to, and -1.0 for the other one.
const ROUND_THE_SIDE: Dictionary[String, float] = {"k_rec": 1.0, "k_treat": 1.0, "k_xray": -1.0}
## The edge between that side and the back, where all the plugs are seen: how far out from the middle of the case, how far
## behind it, and from the lowest of the plugs to the highest. All of it means the one network plug.
const BACK_EDGE := Vector2(0.105, -0.235)
const PLUGS_HIGH := Vector2(0.17, 0.40)
const BACK_EDGE_ROUND := 0.05

var _notebook: NotebookSheet
var _card: CardMachineSheet
var _held: Node3D                 ## the box in the player's hands
var _held_item: String = ""
var _held_home: Transform3D
var _put_spots: Array[Interactable] = []   ## where it can be put, while it is held
var _eva_at: String = ""
var _eva_looks_at: float = 0.0
var _attic_home: Vector3
var _care: CarePlay               ## what the clinic's autumn adds to these rooms
var _router_read: String = ""     ## the router whose page is open
var _fix: FixPlay                 ## the update on the clinic's computers, and what it stops
var _lamps: LampsPlay             ## the night somebody calls from here


func _on_build() -> void:
	_notebook = NotebookSheet.new()
	_game._places.add_sheet(_notebook)
	_card = CardMachineSheet.new()
	_card.address_requested.connect(func(ip: String, mask: String, gateway: String) -> void: _set_card(SetCardMachineCommand.new(false, ip, mask, gateway)))
	_card.auto_requested.connect(func() -> void: _set_card(SetCardMachineCommand.new(true)))
	_game._places.add_sheet(_card, true)
	_care = CarePlay.new(_game)
	_care.build(self)
	_fix = FixPlay.new(_game, self)
	_lamps = LampsPlay.new(_game, self)


## A new router has a box like those from the shop at home. It comes in the autumn, on top of what may lie there from the spring.
func _lay_new_box() -> void:
	var here: Node3D = room.get_node("Cupboard") as Node3D
	var box: Node3D = (load("res://assets/models/shop_box_router.glb") as PackedScene).instantiate() as Node3D
	box.name = BOXES["r5w"]
	here.add_child(box)
	box.position = Vector3(1.40, 0, -2.66)
	box.rotation.y = deg_to_rad(16.0)
	box.visible = false
	var spot := Interactable.new()
	spot.name = "OpenBox"
	spot.kind = "box"
	spot.target = "r5w"
	spot.radius = 0.20
	spot.reach = 2.2
	spot.position = Vector3(0, 0.11, 0)
	box.add_child(spot)
	for label: Array in [["Label_Order", "2264", 0.011, true], ["Label_Model", "R5", 0.0098, false]]:
		var mark := box.find_child(str(label[0]), true, false) as Node3D
		if mark == null:
			continue
		var text := Label3D.new()
		text.text = str(label[1])
		text.font = PaperTheme.spaced_hand(true, 6) if bool(label[3]) else PaperTheme.ui_font()
		text.font_size = 96
		text.pixel_size = float(label[2]) / 96.0
		text.modulate = Color("1d1c1a")
		text.outline_size = 0
		text.shaded = true
		mark.add_child(text)
		text.position.z = 0.0006


func _on_enter() -> void:
	computer_answers(room)
	# The chair and the stool keep whoever wants to sit down there more than an arm away.
	(room.get_node("Treatment/TreatMonitor/UseScreen") as Interactable).reach = TREATMENT_REACH
	_lay_new_box()
	_reach_down()
	_attic_home = _devices["k_r5"].position
	# At night they are all at home.
	var is_night: bool = _lamps.is_on()
	var zeb_is_here: bool = not is_night and SiteTalk.present(_state).has("zeb")
	if not is_night:
		_add("birgitta", ClinicPeople.Who.BIRGITTA, "SeatBirgitta")
		_add("eva", ClinicPeople.Who.EVA, "StandEvaTreatment")
		people["eva"].set("beside", room.get_node("Reception/Clock"))
		make_solid("eva", EVA_ROUND)
	if zeb_is_here:
		_add("zeb", ClinicPeople.Who.ZEB, "SeatZeb")
	_care.enter()
	_fix.enter()
	_eva_at = _where_eva_is()
	if people.has("eva"):
		people["eva"].global_transform = _place_of(_eva_at)
		set_solid("eva", _eva_at != NARROW)
	room.call("set_door", "treatment", _is_open(), true)
	mix.set_treating(not is_night and not _is_open())
	mix.set_sitting("SeatZeb", zeb_is_here, false)
	room.call("show_receipt", false)
	for screen: String in ["k_rec", "k_treat"]:
		_game._monitors[screen].screen.typed.connect(_on_typed.bind(screen))
	_lamps.enter()


## Whoever stands beside the reception desk sees only the edge of the screen. The casing, the keyboard and the
## computer mean the same as the picture, but not through the wood of the counter. So it is in the treatment room.
static func computer_answers(in_room: Node3D) -> void:
	for id: String in COMPUTERS:
		var parts: Array[Node3D] = []
		var covers: Array[Node3D] = []
		for path: String in COMPUTERS[id][1]:
			parts.append(in_room.get_node(path) as Node3D)
		for path: String in COMPUTERS[id][2]:
			covers.append(in_room.get_node(path) as Node3D)
		(in_room.get_node(str(COMPUTERS[id][0]) + "/UseScreen") as Interactable).answer_with(parts, covers)


func _on_leave() -> void:
	_lamps.leave()
	_fix.leave()
	_care.leave()
	_put_down(false)
	_put_spots.clear()


func _add(who: String, which: ClinicPeople.Who, spot: String) -> void:
	var person := ClinicPeople.new()
	person.name = who.capitalize()
	person.who = which
	room.add_child(person)
	person.global_transform = _place_of(spot)
	add_person(who, person, SiteTalk.words(who + "/name"))


## A seat's marker lies at the height of the seat, and somebody who sits stands on the floor with their node.
func _place_of(spot: String) -> Transform3D:
	var at: Transform3D = (room.get_node("Places/" + spot) as Node3D).global_transform
	at.origin.y = 0.0
	return at


func _clinic() -> Dictionary:
	return _firm()["clinic"]


## The treatment room. Nobody is in there at night.
func _is_open() -> bool:
	return bool(_clinic()["door_open"]) or _lamps.is_on()


func _features_of(id: String) -> Dictionary:
	return super(id).merged(_lamps.features_of(id), true)


# ---------------------------------------------------------------------------
# What the state shows

## The sockets by the floor are used by somebody who stands and bends down.
func _reach_down() -> void:
	for id: String in ["k_desk", "k_panel"]:
		for node: Node in _devices[id].find_children("Port_*", "", true, false):
			var spot := node as Interactable
			if spot != null and spot.global_position.y < 0.6:
				spot.reach = 2.1
	for id: String in ROUND_THE_SIDE:
		var view: DeviceView = _devices[id]
		var spot := Interactable.new()
		spot.kind = "port"
		spot.target = id + "/eth0"
		spot.radius = BACK_EDGE_ROUND
		spot.reach = 2.1
		spot.priority = 0
		spot.faces_out = true
		view.add_child(spot)
		spot.transform = back_edge(ROUND_THE_SIDE[id])
		var half: float = (PLUGS_HIGH.y - PLUGS_HIGH.x) * 0.5
		spot.along = PackedVector3Array([Vector3(0, -half, 0), Vector3(0, half, 0)])


## The middle of that edge as seen from the computer, with +Z out of the side.
static func back_edge(side: float) -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(-side, 0, 0)), Vector3(side * BACK_EDGE.x, (PLUGS_HIGH.x + PLUGS_HIGH.y) * 0.5, BACK_EDGE.y))


func _on_change(before: Dictionary) -> void:
	var clinic: Dictionary = _clinic()
	_show_brought()
	_show_card(before)
	_care.change(before)
	_fix.change(before)
	_lamps.change(before)
	if not before.is_empty():
		if _is_open() and not bool(before["firm"]["clinic"]["door_open"]):
			room.call("set_door", "treatment", true)
			mix.set_treating(false)
		_say_what_went(before["firm"]["clinic"], clinic)
	if _card.is_open:
		_card.show_machine((_state["devices"]["k_card"] as Dictionary).duplicate(true), OutWork.is_ok(clinic, NEED_CARDS))


func _show_card(before: Dictionary) -> void:
	var works: bool = OutWork.is_ok(_clinic(), NEED_CARDS)
	var words: Dictionary = TalkSheet.Loose.page_words("card")
	room.call("set_card_display", str(words["ready" if works else "no_contact"]))
	if works and not before.is_empty() and not OutWork.is_ok(before["firm"]["clinic"], NEED_CARDS):
		room.call("show_receipt", true)
		mix.play("card_print")


## Birgitta says when something she used is gone, and when it is back.
func _say_what_went(before: Dictionary, now: Dictionary) -> void:
	if not people.has("birgitta"):
		return
	var was: Array = before["cut"]
	var cut: Array = now["cut"]
	var gone: Array = []
	var back: Array = []
	for i: int in cut.size():
		if i >= was.size():
			gone.append(cut[i]["thing"])
		elif bool(cut[i].get("back", false)) and not bool(was[i].get("back", false)):
			back.append(cut[i]["thing"])
	if not gone.is_empty():
		say_aloud("birgitta", PlaceTalk.cut_line(_state, {"cut": gone}))
	elif not back.is_empty():
		say_aloud("birgitta", PlaceTalk.cut_line(_state, {"back": back}))


## The boxes on the floor, and what stands on the shelf.
func _show_brought() -> void:
	var here: Array[String] = []
	for order: Dictionary in arrived():
		here.append(str(order["item"]))
	for item: String in BOXES:
		var box: Node3D = _box(item)
		var there: bool = here.has(item)
		box.visible = there
		if not there and _held == box:
			_put_down(false)
	# The router's box stands on the long one when both have come.
	var small: Node3D = _box("r8")
	if _held != small:
		small.position.y = 0.106 if here.has("s24v") else 0.0
	var new_router: Node3D = _box("r5w")
	new_router.position.y = (0.106 if here.has("s24v") else 0.0) + (0.136 if here.has("r8") else 0.0)
	for id: String in ["k_router", "k_switch"]:
		_devices[id].show_model(str(_state["devices"][id].get("model", "")))
	_stack_attic_router()
	_part_the_routers()
	CableMath.look_round(room)


## One router alone is clicked anywhere near it. When they stand on each other a click means the one it hits, and nothing of the other.
func _part_the_routers() -> void:
	var here: Array = Array(STACK).filter(func(id: String) -> bool: return bool((_state["devices"][id] as Dictionary).get("present", true)))
	for spot: Interactable in _spots("router5"):
		if not STACK.has(spot.target):
			continue
		if here.size() > 1:
			on_its_own_case(spot, str(_state["devices"][spot.target].get("model", "")) == "r8" or spot.target == "k_r8")
		elif spot.half != Vector2.ZERO:
			spot.position = ALONE_AT
			spot.half = Vector2.ZERO
			spot.radius = 0.11 if spot.target == "k_router" else 0.10
			spot.rest_box = AABB()  # it is measured again with the others


## The front of its case, and then the rest of the case, exactly as large as it is.
static func on_its_own_case(spot: Interactable, is_r8: bool) -> void:
	var size: Vector3 = R8_CASE if is_r8 else R5_CASE
	spot.position = Vector3(0, size.y * 0.5, size.z)
	spot.half = Vector2(size.x - FRONT_ROUND, size.y * 0.5 - FRONT_ROUND)
	spot.radius = FRONT_ROUND
	spot.rest_box = AABB(Vector3(-size.x, -size.y * 0.5, -size.z * 2.0), Vector3(size.x * 2.0, size.y, size.z * 2.0))


## On top of the clinic's router, and of the new one when that is there too.
func _stack_attic_router() -> void:
	var view: DeviceView = _devices["k_r5"]
	var up: float = R8_HIGH if bool(_state["devices"]["k_r8"]["present"]) else 0.0
	# The R8 is a little higher than the one it takes the place of.
	if str(_state["devices"]["k_router"].get("model", "")) == "r8":
		up += R8_HIGHER
	var wanted: Vector3 = _attic_home + Vector3(0, up, 0)
	if view.position.is_equal_approx(wanted):
		return
	view.position = wanted
	for cable: CableView in _game._cables.values():
		for end: int in 2:
			var port: String = cable.port_a if end == 0 else cable.port_b
			if port.begins_with("k_r5/"):
				cable.seat(end, _game._mouth(port), false)


func _colour_of(port_a: String, port_b: String) -> Color:
	for port: String in [port_a, port_b]:
		if COLOURS.has(port):
			return Color(COLOURS[port])
	return Color.TRANSPARENT


func _box(item: String) -> Node3D:
	return room.get_node("Cupboard/" + BOXES[item]) as Node3D


# ---------------------------------------------------------------------------
# Eva does not sit still, and nobody sees her go

func _where_eva_is() -> String:
	return eva_stands(_clinic(), int(_firm()["day"]), _is_open(), _care.where_eva_is())


## By the chair, in sight through her open door, unless something calls her elsewhere. Never in the passage: it is a metre wide, and whoever
## stands there is in front of the cupboard. `asked` is where the evening's own work wants her, or "".
static func eva_stands(clinic: Dictionary, day: int, is_open: bool, asked: String) -> String:
	if not is_open:
		return "StandEvaTreatment"
	if asked != "":
		return asked
	return "StandEvaReception" if str(clinic["state"]) in ["mended", "apart"] and int(clinic["day"]) == day else "StandEvaTreatment"


func _on_process(delta: float) -> void:
	# What the router has lent can change while its page is open. It is read once more when the page is put away.
	if _game._open_sheet == _game._router5_sheet:
		_router_read = _game._router_at
	elif _router_read != "":
		_look_at(_router_read)
		_router_read = ""
	# She sits where whoever uses her computer has to sit.
	if people.has("birgitta"):
		people["birgitta"].visible = _game._seated_at != "k_rec"
	if _held != null:
		_hold(delta)
	if _card.is_open and str(_card.get("_page")) in ["ip", "mask", "gateway"]:
		_note_typing("k_card")
	_care.on_process()
	_fix.on_process(delta)
	_lamps.on_process(delta)
	if not people.has("eva") or _now() < _eva_looks_at:
		return
	_eva_looks_at = _now() + OUT_OF_SIGHT
	var wanted: String = _where_eva_is()
	if wanted == _eva_at or _game._places.talks.who == "eva" or _speaking == "eva":
		return
	if _can_be_seen(people["eva"].global_position) or _can_be_seen(_place_of(wanted).origin):
		return
	_eva_at = wanted
	people["eva"].global_transform = _place_of(wanted)
	set_solid("eva", wanted != NARROW)


## Somebody who stands there would be in the picture, or be walked into.
func _can_be_seen(feet: Vector3) -> bool:
	var camera: Camera3D = _player.camera()
	if Vector2(feet.x - camera.global_position.x, feet.z - camera.global_position.z).length() < 0.6:
		return true
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	for high: float in [0.3, 1.0, 1.6]:
		var point: Vector3 = feet + Vector3(0, high, 0)
		if not camera.is_position_in_frustum(point):
			continue
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, point)
		ray.exclude = _bodies_there()
		if space.intersect_ray(ray).is_empty():
			return true
	return false


# ---------------------------------------------------------------------------
# Looking and clicking

func _prompt(target: Interactable, free_hands: String) -> Array:
	var outing: Outing = _game._places.outing
	if _held != null:
		return _prompt_holding(target)
	for own: Array in [_lamps.prompt(target, free_hands), _fix.prompt(target, free_hands), _care.prompt(target, free_hands)]:
		if not own.is_empty():
			return own
	match target.kind:
		"door":
			if target.target == "treatment" and not _is_open():
				return [outing.prompt("knock"), free_hands == "", free_hands]
			return [outing.prompt("door_shut" if bool(room.call("is_door_open", target.target)) else "door_open"), true, ""]
		"look":
			if _has_settings(target.target):
				return [outing.prompt("settings", {"device": _called(target.target)}), free_hands == "", free_hands]
			return [outing.prompt("look", {"device": _the(target.target)}), free_hands == "", free_hands]
		"card":
			return [outing.prompt("card"), free_hands == "", free_hands]
		"paper":
			return [outing.prompt(target.target), free_hands == "", free_hands]
	return []


func _use(target: Interactable) -> bool:
	if _held != null:
		_use_holding(target)
		return true
	if _lamps.use(target) or _fix.use(target) or _care.use(target):
		return true
	match target.kind:
		"door":
			if target.target == "treatment" and not _is_open():
				talk_to("eva")
			else:
				_move_door(target.target)
		"look":
			if _has_settings(target.target):
				open_switch(target.target)
			else:
				_look_closely(target.target)
		"card":
			_card.show_machine((_state["devices"]["k_card"] as Dictionary).duplicate(true), OutWork.is_ok(_clinic(), NEED_CARDS))
			_look_at("k_card")
		"paper":
			if target.target == "notebook":
				_notebook.show_notebook(_state)
			else:
				_game._paper_sheet.call("show_paper", _game._places.outing.words["papers"][target.target], {})
				_game._desk._show_sheet(_game._paper_sheet)
				_look_at("k_panel")
		"box":
			_pick_up(target.target)
		_:
			return false
	return true


## The clinic's own switch has no page. The one that takes its place does.
func _has_settings(id: String) -> bool:
	return id == "k_switch" and str(_state["devices"][id].get("model", "")) == "s24v"


## Its name inside a sentence.
func _the(id: String) -> String:
	var called: String = _called(id)
	var inside: String = DeviceNames.in_text(called)
	return inside if inside != called or called.contains("'s ") else "the " + called


func _called(id: String) -> String:
	return str(_state["devices"][id]["name"]) if (_state["devices"] as Dictionary).has(id) else ""


func _look_at(id: String) -> void:
	_host.submit(LookCommand.new(id))


func _look_closely(id: String) -> void:
	var reply: Dictionary = _host.submit(LookCommand.new(id))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play("paper", -12.0)
	var words: Dictionary = _game._places.outing.words
	_hud.say(str(words["looked_ip" if id == SEEN_IN_PASSING else "looked"]).format({"device": DeviceNames.first(_called(id)), "ip": str(reply.get("ip", ""))}), 5.0)


# ---------------------------------------------------------------------------
# The card machine and the PCs

func _set_card(command: NetCommand) -> void:
	_card.show_result(_host.submit(command))


func _on_typed(field: String, id: String) -> void:
	if field in ["ip", "mask", "gateway", "dns"]:
		_note_typing(id)


## Jocke has the numbers ready for somebody who types them in.
func _note_typing(id: String) -> void:
	if id in ["k_rec", "k_card"] and not (_firm()["seen"] as Dictionary).has("typing_" + id):
		_host.submit(NoteSeenCommand.new("typing_" + id))


# ---------------------------------------------------------------------------
# What was brought along

func _pick_up(item: String) -> void:
	var takes: Dictionary = _takes(item)
	if str(takes.get("instead_of", "")) == "":
		_unpack(item, false)
		return
	_held = _box(item)
	_held_item = item
	_held_home = _held.transform
	InArms.take(_held)
	_player.carrying = true
	_sounds.play("cable_take", -5.0)
	_make_spots(str(takes["instead_of"]))
	_look_up_at(_devices[str(takes["instead_of"])].global_position + Vector3(0, 0.05, 0))
	_game._steps._refresh_guide()


func _takes(item: String) -> Dictionary:
	return (_facts()["takes"] as Dictionary)[item] as Dictionary


## Two places: the old one itself, and on top of it.
## Whoever stands up with a box looks where it goes. Moving the mouse takes over at once.
func _look_up_at(there: Vector3) -> void:
	var to: Vector3 = there - _player.camera().global_position
	var from := Vector2(float(_player.get("_yaw")), float(_player.get("_pitch")))
	var wanted := Vector2(from.x + wrapf(atan2(-to.x, -to.z) - from.x, -PI, PI), atan2(to.y, Vector2(to.x, to.z).length()))
	var last: Array[Vector2] = [from]
	var turn: Tween = _game.create_tween()
	turn.tween_method(func(at: Vector2) -> void:
		if not last[0].is_equal_approx(Vector2(float(_player.get("_yaw")), float(_player.get("_pitch")))):
			turn.kill()
			return
		_player.set("_yaw", at.x)
		_player.set("_pitch", at.y)
		last[0] = at, from, wanted, LOOK_UP).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _make_spots(old: String) -> void:
	for pair: Array in [["instead", Vector3(0.0, 0.02, 0.05), 0.085], ["beside", Vector3(0.0, 0.17, 0.05), 0.085]]:
		var spot := Interactable.new()
		spot.kind = str(pair[0])
		spot.target = old
		spot.radius = float(pair[2])
		spot.reach = 2.0
		# With a box in the arms the whole device means this, its sockets too. The free place above it is not a part of it.
		spot.priority = 0
		spot.goes_first = 1 if spot.kind == "instead" else 2
		_devices[old].add_child(spot)
		spot.position = pair[1] as Vector3
		if spot.kind == "instead":
			spot.answer_for([_devices[old]])
		_put_spots.append(spot)


func _prompt_holding(target: Interactable) -> Array:
	var outing: Outing = _game._places.outing
	if target.kind in ["instead", "beside"]:
		return [outing.prompt(target.kind, {"device": _the(target.target)}), true, ""]
	if target.kind == "door":
		return [outing.prompt("door_shut" if bool(room.call("is_door_open", target.target)) else "door_open"), true, ""]
	return [outing.prompt("hold_box", {"thing": str(order_of_item(_held_item).get("name", ""))}), false, outing.prompt("hold_where")]


func _move_door(which: String) -> void:
	room.call("set_door", which, not bool(room.call("is_door_open", which)))
	_game._steps._refresh_guide()   # the tag was on the door, and now it belongs on what is behind it


func _use_holding(target: Interactable) -> void:
	match target.kind:
		"instead", "beside":
			_unpack(_held_item, target.kind == "instead")
		"door":
			_move_door(target.target)
		_:
			_hud.nudge_prompt()


func _unpack(item: String, instead: bool) -> void:
	var thing: String = str(order_of_item(item).get("name", ""))
	var reply: Dictionary = unpack_item(item, instead)
	_put_down(false)
	if bool(reply["ok"]):
		_hud.say(str(_game._places.outing.words["swapped" if instead else "placed"]).format({"thing": thing}), 5.0)
	_game._steps._refresh_guide()


## What is held is out of the hands again: on the floor, if it is still in its box.
func _put_down(told: bool) -> void:
	if _held == null:
		return
	InArms.let_go(_held)
	_held.transform = _held_home
	_held = null
	_held_item = ""
	_player.carrying = false
	for spot: Interactable in _put_spots:
		if is_instance_valid(spot):
			spot.queue_free()
	_put_spots.clear()
	if told:
		_sounds.play("cable_drop", -6.0)
		_hud.say(str(_game._places.outing.words["back_down"]), 2.5)
	_game._steps._refresh_guide()


func _put_back() -> bool:
	if _held == null:
		return false
	_put_down(true)
	return true


func has_hands_full() -> bool:
	return _held != null


func _hold(delta: float) -> void:
	var camera: Camera3D = _player.camera()
	var level := Basis(Vector3.UP, camera.global_basis.get_euler().y)
	var wanted := Transform3D(level, camera.global_position + level * HOLD_OFFSET)
	_held.global_transform = _held.global_transform.interpolate_with(wanted, clampf(delta * 14.0, 0.0, 1.0))


# ---------------------------------------------------------------------------
# The tags

func _marks_held() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spot: Interactable in _put_spots:
		out.append({"text": _game._places.outing.mark(spot.kind), "at": spot.global_position + Vector3(0, 0.02, 0), "kind": spot.kind, "targets": [spot.target]})
	return out


func marks_for(target: Dictionary) -> Array[Dictionary]:
	if _held != null:
		return _marks_held()
	if str(target["kind"]) == "device" and str(target["device"]) == "k_treat" and not _is_open():
		return []
	return super(target)


func step_where(step: String) -> String:
	return _lamps.step_where(step)


func _mark(target: Dictionary) -> Dictionary:
	for own: Dictionary in [_lamps.mark(target), _fix.mark(target)]:
		if not own.is_empty():
			return own
	return _care.mark(target)
