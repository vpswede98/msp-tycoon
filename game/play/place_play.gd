class_name PlacePlay
extends GamePart
## What the player can do in one place outside the garage. This is the part that is the same in
## all of them: the devices and cables of the place as the host has them, the PCs, the pages, the people
## to talk to, the tags and the light and sound of the room. clinic_play.gd and office_play.gd add what is special.
##
## One is made for each place when the game starts, and lives as long as the game. Its room comes and goes:
## enter() is called when the scene has been put in the tree, and leave() before it is taken away.
##
## A place of its own overrides these, and need not call the ones here:
##   _on_build()                      its own sheets, with _game._places.add_sheet()
##   _on_enter(), _on_leave()         people with add_person(), what the room shows
##   _on_change(before)               a new state, while the room is shown
##   _on_process(delta)
##   _prompt(target, free_hands)      [text, usable, second line], or [] for the ones the base knows
##   _use(target)                     true when it was handled
##   _mark(target)                    {"text", "at", ...} for a step's target, or {} for the ones the base knows
##   _put_back()                      Esc or the right button with something in the hands

const DATA_PATH := "res://data/sites.json"
const LOOK_AFTER := 1.2          ## seconds at a screen before what stands on it has been read
const PERSON_REACH := 2.6
const LARGEST := 1.4           ## a thing larger than this is furniture that something lies on, metres
const LOOK_UP := 0.7            ## seconds from a box on the floor to the place it goes

var place: String = ""
var room: Node3D                 ## the scene while the player is there, otherwise null
var mix: PlaceMix
var people: Dictionary[String, Node3D] = {}
var _names: Dictionary[String, String] = {}
var _talk_spots: Dictionary[String, Interactable] = {}
var _bodies: Dictionary[String, StaticBody3D] = {}   ## those who can't be walked through
var _body_clock: float = 0.0
var _own_devices: Array[String] = []
var _own_screens: Array[String] = []
var _colours: Dictionary[int, Color] = {}  ## what colour each cable had when the player left
var _aloud: Array[Dictionary] = []     ## what somebody says out loud in the room, waiting: {"who", "text"}
var _aloud_until: float = 0.0
var _speaking: String = ""             ## who says what is in the speech box now: "" is Jocke
var _seated_since: float = INF
var _had_sheet: bool = false


func build() -> void:
	_on_build()


func is_here() -> bool:
	return room != null


func owns(device_id: String) -> bool:
	return _own_devices.has(device_id)


## The PCs that can be sat down at here.
func screens() -> Array[String]:
	return _own_screens.duplicate()


# ---------------------------------------------------------------------------
# Coming and going

func enter(scene: Node3D) -> void:
	room = scene
	for node: Node in scene.find_children("*", "", true, false):
		if node is DeviceView:
			var device := node as DeviceView
			_devices[device.device_id] = device
			_own_devices.append(device.device_id)
		elif node is MonitorScreen:
			_take_screen(node as MonitorScreen)
	if "environment" in scene:
		# The room changes its own light. It has to be the copy that is looked through.
		scene.set("environment", _player.camera().environment)
	mix = PlaceMix.new()
	mix.name = "PlaceMix"
	scene.add_child(mix)
	mix.setup(place, scene, _sounds)
	_show_time(true)
	_on_enter()
	_show_state({})


## Everything of the room that the rest of the game holds on to is let go of.
func leave() -> void:
	_on_leave()
	for id: int in _game._cables:
		_colours[id] = _game._cables[id].colour
	_aloud.clear()
	_speaking = ""
	_game._router_at = GarageGame.NEW_ROUTER
	_game._switch_at = "switch"
	for id: String in _own_devices:
		_devices.erase(id)
	for id: String in _own_screens:
		_game._monitors.erase(id)
	_own_devices.clear()
	_own_screens.clear()
	people.clear()
	_names.clear()
	for flag: Node3D in _game._flags:
		if is_instance_valid(flag):
			flag.queue_free()
	_game._flags.clear()
	mix.set_here(false)
	mix = null
	room = null
	_game._hands._show_cables()


## A device that has come into the room after the room was made. From now on it is one of the place's own.
func add_device(view: DeviceView) -> void:
	_devices[view.device_id] = view
	if not _own_devices.has(view.device_id):
		_own_devices.append(view.device_id)


func _take_screen(monitor: MonitorScreen) -> void:
	var id: String = monitor.device_id
	_game._monitors[id] = monitor
	_own_screens.append(id)
	var screen: PcScreen = monitor.screen
	screen.apply_requested.connect(_on_apply.bind(id))
	screen.auto_requested.connect(_on_auto.bind(id))
	screen.renew_requested.connect(_on_renew.bind(id))
	screen.ping_requested.connect(_on_ping.bind(id))
	screen.count_requested.connect(_on_count.bind(id))
	screen.lookup_requested.connect(_game._pc._on_pc_lookup.bind(id))
	screen.why_requested.connect(_game._desk._open_trace)
	screen.note_requested.connect(_game._desk._open_note)
	screen.stand_up_requested.connect(_game._pc._stand_up)
	screen.key_typed.connect(_game._pc._on_key_typed.bind(id))
	screen.mouse_clicked.connect(_game._pc._on_screen_click.bind(id))


# ---------------------------------------------------------------------------
# What the host says

func on_state(before: Dictionary) -> void:
	if is_here():
		_show_state(before)


func _show_state(before: Dictionary) -> void:
	for id: String in _own_devices:
		if not (_state["devices"] as Dictionary).has(id):
			continue
		var device: Dictionary = _state["devices"][id]
		var view: DeviceView = _devices[id]
		view.visible = bool(device.get("present", true))
		for port: String in device["ports"]:
			if view.has_port(port):
				view.show_port(port, device["ports"][port])
	for id: String in _own_screens:
		if (_state["devices"] as Dictionary).has(id):
			show_on_screen(id, before.is_empty())
	if before.is_empty():
		_furnish()
		_game._hands._show_cables()
		_colour_cables()
	_show_time(false)
	_on_change(before)


## What the sockets of the place stand on is put where it belongs, before the cables are laid to them.
func _furnish() -> void:
	pass


## Another evening in the same room. Behind the black card.
func next_evening() -> void:
	_show_time(true)
	var start: Node3D = room.get_node_or_null("Start") as Node3D
	if start != null:
		_player.place_at(start.global_transform)


## A cable has the colour it had the last time, or the one it has in the place's own drawing of itself.
func _colour_cables() -> void:
	for id: int in _game._cables:
		var cable: CableView = _game._cables[id]
		if _colours.has(id):
			cable.colour = _colours[id]
		elif _colour_of(cable.port_a, cable.port_b) != Color.TRANSPARENT:
			cable.colour = _colour_of(cable.port_a, cable.port_b)


## The colour of a cable that was there before the player came. Transparent: any will do.
func _colour_of(_port_a: String, _port_b: String) -> Color:
	return Color.TRANSPARENT


func _show_time(at_once: bool) -> void:
	var clock: int = int(_firm()["clock"])
	if room.has_method("set_clock"):
		@warning_ignore("integer_division")
		room.call("set_clock", (clock / 60) % 24, clock % 60)  # the night at the clinic goes on past midnight
	mix.set_hour(float(clock) / 60.0)
	if at_once:
		if room.has_method("set_day"):
			room.call("set_day", int(_firm()["day"]))
		mix.set_day(int(_firm()["day"]))
		var date: Dictionary = _firm()["date"]
		for node: Node in room.find_children("*", "", true, false):
			if node is WallCalendar:
				(node as WallCalendar).show_month(int(date["year"]), int(date["month"]),
						int(date["day"]) if _game._places.at == OutWork.OFFICE else 0)  # ours is crossed, theirs is not


## What a PC here knows: its address, and whether the network gave it that. A customer's has no mail of ours.
func show_on_screen(id: String, _at_start: bool) -> void:
	var device: Dictionary = _state["devices"][id]
	var port: Dictionary = device["ports"]["eth0"]
	var screen: PcScreen = _game._monitors[id].screen
	screen.set_features(_features_of(id))
	screen.set_clock(int(_firm()["clock"]))
	screen.set_config(port["ip"], port["mask"], str(device.get("gateway", "")), bool(port["link"]), str(device.get("dns", "")), bool(device.get("auto", false)))


func _features_of(id: String) -> Dictionary:
	return {"dns": true, "auto": bool((_state["devices"][id] as Dictionary).get("chooses", false))}


## What stands beside a socket here, or "" when the device has only the one.
func port_label(port_id: String) -> String:
	for device: Dictionary in _facts()["devices"]:
		if str(device["id"]) != port_id.get_slice("/", 0):
			continue
		var port: String = port_id.get_slice("/", 1)
		var label: String = str((device.get("labels", {}) as Dictionary).get(port, str(device.get("label_prefix", "")) + port))
		if str(device["kind"]) == "panel":
			return label
		var device_name: String = DeviceNames.in_text(str(_state["devices"][device["id"]]["name"]))
		return "%s, %s" % [device_name, label] if str(device["kind"]) in ["switch", "nat_router"] else device_name
	return port_id


func _facts() -> Dictionary:
	return OutWork.read_file(DATA_PATH)[place] as Dictionary


## The box the internet comes in through.
func fibre_box() -> String:
	return str((_facts()["line"] as Dictionary)["box"])


# ---------------------------------------------------------------------------
# The PCs

func _on_apply(ip: String, mask: String, gateway: String, dns: String, id: String) -> void:
	var reply: Dictionary = _host.submit(SetPcAddressCommand.new(id, ip, mask, gateway, dns))
	if bool(reply["ok"]) and ip != "":
		for other: String in _own_screens:
			if other != id and str(_state["devices"][other]["ports"]["eth0"]["ip"]) == ip:
				reply["taken_by"] = str(_state["devices"][other]["name"])
	_game._monitors[id].screen.show_apply_result(reply)
	_game._wrong_field = "" if bool(reply["ok"]) else str(reply.get("field", ""))
	_game._steps._refresh_guide()


func _on_auto(id: String) -> void:
	if bool(_state["devices"][id].get("auto", false)):
		_on_renew(id)  # it gets its address from the network already, so Apply lets it ask again
		return
	_game._monitors[id].screen.show_apply_result(_host.submit(SetPcAutoCommand.new(id)))
	_game._wrong_field = ""
	_game._steps._refresh_guide()


func _on_renew(id: String) -> void:
	var reply: Dictionary = _host.submit(RenewAddressCommand.new(id))
	_game._monitors[id].screen.show_renewed(reply)
	_game._wrong_field = ""
	_game._steps._refresh_guide()
	_after_renew(id, reply)


## What a place does when a computer has asked for its address again: see RenewAddressCommand.
func _after_renew(_id: String, _reply: Dictionary) -> void:
	return


func _on_ping(address: String, id: String) -> void:
	var reply: Dictionary = _host.submit(PingCommand.new(id, address))
	if not reply.has("ping"):
		_game._monitors[id].screen.show_ping({"text": reply.get("text", "")})
		return
	_game._last_ping = reply["ping"]
	_game._monitors[id].screen.show_ping(_game._last_ping)
	_game._traces._show_ping_in_room(_game._last_ping)
	_game._traces._note_trace(id)


func _on_count(address: String, count: int, id: String) -> void:
	LongPing.run(_game, id, address, count, func(_result: Dictionary, _seconds: float) -> void: return, _second_passed)


## A ping with a count sends one a second, and the game shows them faster than that. `seconds` is what was left out.
func _second_passed(_seconds: float) -> void:
	return


# ---------------------------------------------------------------------------
# People

## Somebody in the room. `node` is one of the views in game/friend/, already in the tree, and can be clicked.
func add_person(who: String, node: Node3D, person_name: String) -> void:
	people[who] = node
	_names[who] = person_name
	for listener: String in ["listener", "player"]:
		if listener in node:
			node.set(listener, _player.camera())
	var spot := Interactable.new()
	spot.name = "Talk"
	spot.kind = "person"
	spot.target = who
	spot.radius = Interactable.CHEST
	spot.reach = PERSON_REACH
	spot.priority = 2            # what lies on the desk in front of them comes first
	var chest: Node3D = node.call("click_spot") as Node3D if node.has_method("click_spot") else null
	if chest != null:
		chest.add_child(spot)
	else:
		node.add_child(spot)
		spot.position = Vector3(0, 1.2, 0)
	_talk_spots[who] = spot
	_body_clock = 0.0


## Nobody can stand where this one stands, or look out through their face.
func make_solid(who: String, radius: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	body.add_child(shape)
	people[who].add_child(body)
	_bodies[who] = body


## Where the way past somebody is too narrow the player can go through them.
func set_solid(who: String, on: bool) -> void:
	if _bodies.has(who) and is_instance_valid(_bodies[who]):
		_bodies[who].collision_layer = 1 if on else 0


## What a look between two places in the room goes through: the player, and those who stand there.
func _bodies_there() -> Array[RID]:
	var out: Array[RID] = [_player.get_rid()]
	for who: String in _bodies:
		if is_instance_valid(_bodies[who]):
			out.append(_bodies[who].get_rid())
	return out


## Somebody is clicked anywhere from the hair to the shoes, and follows when they turn or sit down.
func _follow_the_people(delta: float) -> void:
	_body_clock -= delta
	if _body_clock > 0.0:
		return
	_body_clock = 0.7
	_answer_all_over()
	for who: String in _talk_spots.keys():
		var spot: Interactable = _talk_spots[who]
		if not is_instance_valid(spot) or not people.has(who):
			_talk_spots.erase(who)
			continue
		var node: Node3D = people[who]
		if not node.is_visible_in_tree():
			continue
		spot.answer_as_somebody(node)


## A box, a paper or a device answers all over, and not only round its middle.
func _answer_all_over() -> void:
	for kind: String in ["box", "look", "take", "thing", "paper", "instead", "router5", "switch"]:
		for spot: Interactable in _spots(kind):
			if spot.rest_box.size != Vector3.ZERO or not spot.along.is_empty() or not spot.is_visible_in_tree():
				continue
			var top: Node = spot.get_parent()
			while top != room and _box_of(top).size == Vector3.ZERO:
				top = top.get_parent()
			if top != room and top is Node3D and _box_of(top).size.length() < LARGEST:
				spot.answer_for([top as Node3D])


## What a click on a device is called: some have a page, others are only looked at.
func _kind_of_device(id: String) -> String:
	for kind: String in ["router5", "switch", "look"]:
		for spot: Interactable in _spots(kind):
			if spot.target == id and spot.enabled:
				return kind
	return "router5"


func _box_of(top: Node) -> AABB:
	var box := AABB()
	for node: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh != null and mesh.mesh != null and mesh.is_visible_in_tree():
			var own: AABB = mesh.global_transform * mesh.get_aabb()
			box = box.merge(own) if box.has_volume() else own
	return box


func is_present(who: String) -> bool:
	return people.has(who) and SiteTalk.present(_state).has(who)


func talk_to(who: String) -> void:
	if people.has(who):
		_game._places.talks.begin(who, people[who], _names[who])


func mouth_of(who: String) -> Vector3:
	var person: Node3D = people.get(who) as Node3D
	if person == null:
		return _player.camera().global_position
	return person.call("mouth") as Vector3 if person.has_method("mouth") else person.global_position + Vector3(0, 1.3, 0)


## Somebody says something without having been asked. It is said when no paper hides it.
func say_aloud(who: String, text: String) -> void:
	if text != "":
		_aloud.append({"who": who, "text": text})


## Jocke himself, when he is here and not at the other end of the phone.
func jocke() -> Node3D:
	return people.get("jocke") as Node3D


## Jocke begins a line, on the phone or in the room.
func jocke_speaks(seconds: float) -> void:
	_speaking = ""
	mix.hush(seconds)
	if jocke() != null and jocke().has_method("speak"):
		jocke().call("speak", seconds)


## A syllable of what stands in the speech box.
func syllable() -> void:
	if _speaking != "":
		mix.say(_speaking, mouth_of(_speaking))
	elif jocke() != null:
		mix.say("jocke", mouth_of("jocke"))
	else:
		mix.say("jocke", Vector3.ZERO, true)


func process(delta: float) -> void:
	if not is_here():
		return
	# A strip about what was just looked at would stick out from behind the page.
	if _game._open_sheet != null and not _had_sheet:
		_hud.clear_say()
	_had_sheet = _game._open_sheet != null
	_follow_the_people(delta)
	_say_next()
	_read_the_screen()
	_on_process(delta)
	for mark: Dictionary in _game._steps._now_marked:
		if str(mark.get("kind", "")) == "person" and people.has(str(mark["targets"][0])):
			_game._marks.call("carry", "person", str(mark["targets"][0]), over_head(str(mark["targets"][0])))


func _say_next() -> void:
	if _speaking != "" and _now() >= _aloud_until:
		var person: Node3D = people.get(_speaking) as Node3D
		if person != null and person.has_method("say_ended"):
			person.call("say_ended")
		_speaking = ""
	if _aloud.is_empty() or _now() < _aloud_until or not _hud.visible or _game._day_busy or _game._places.talks.is_on():
		return
	var next: Dictionary = _aloud.pop_front()
	var seconds: float = Hud.reading_time(str(next["text"]))
	_speaking = str(next["who"])
	_hud.speak(_names.get(_speaking, ""), str(next["text"]), seconds)
	_aloud_until = _now() + seconds
	# Jocke on the phone waits until it has been said.
	_game._line_ready_at = maxf(_game._line_ready_at, _aloud_until)
	_game._line_ends_at = maxf(_game._line_ends_at, _aloud_until)
	if people.has(_speaking) and people[_speaking].has_method("say_started"):
		if people[_speaking].has_method("goes_with"):
			people[_speaking].call("goes_with", [str(next["text"])])
		people[_speaking].call("say_started")


## Whoever has sat at a screen for a moment has seen its address.
func _read_the_screen() -> void:
	if _game._mode != GarageGame.Mode.SEATED or not _own_screens.has(_game._seated_at):
		_seated_since = INF
		return
	if _seated_since == INF:
		_seated_since = _now()
	elif _seated_since > 0.0 and _now() > _seated_since + _look_after(_game._seated_at):
		_seated_since = 0.0
		_look_at(_game._seated_at)


func _look_after(_id: String) -> float:
	return LOOK_AFTER


## Is there a wall or a shut door between the eye and a thing? Doors are clicked from both sides.
func is_behind_a_wall(item: Interactable, eye: Vector3) -> bool:
	if room == null or not room.is_ancestor_of(item):
		return false
	var walls: PackedStringArray = room.get_meta("walls", PackedStringArray())
	if walls.is_empty():
		return false
	# A door is not in its own way.
	var own: String = item.target.capitalize() + "Door" if item.kind == "door" else ""
	# A socket lies in the wall, so the last bit is not looked at. Of what is wide it is the point that is looked at that counts.
	var there: Vector3 = item.global_position if item.along.is_empty() and item.half == Vector2.ZERO else item.point_for(eye, -_player.camera().global_basis.z)
	var ray := PhysicsRayQueryParameters3D.create(eye, there.move_toward(eye, 0.10))
	ray.exclude = [_player.get_rid()]
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	for i: int in 4:
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			return false
		var body := hit["collider"] as CollisionObject3D
		var part := body.shape_owner_get_owner(body.shape_find_owner(int(hit["shape"]))) as Node
		if part != null and str(part.name) != own and walls.has(str(part.name)):
			return true
		# The furniture before the wall does not count. The one shape cannot be left out, so it goes on behind the hit.
		ray.from = (hit["position"] as Vector3).move_toward(ray.to, 0.02)
		ray.hit_from_inside = false
	return false


## True for a cable that the place draws itself, so that it is not made here.
func draws(_cable: Dictionary) -> bool:
	return false


## What it means to have looked at something here. A place says so itself.
func _look_at(_id: String) -> void:
	return


# ---------------------------------------------------------------------------
# What can be clicked

func prompt_for(target: Interactable, free_hands: String) -> Array:
	var own: Array = _prompt(target, free_hands)
	if not own.is_empty():
		return own
	var outing: Outing = _game._places.outing
	match target.kind:
		"person":
			return [outing.talk_prompt(target.target, _names.get(target.target, "")), free_hands == "", free_hands]
		"leave":
			return [outing.prompt("out"), free_hands == "", free_hands]
		"router5", "switch":
			var box: Dictionary = _state["devices"][target.target]
			return [outing.settings(str(box["name"]), box.has("wireless_name")), free_hands == "", free_hands]
		"box":
			return [outing.prompt("box", {"thing": str(order_of(target).get("name", ""))}), free_hands == "", free_hands]
	return []


## True when it was something here. The rest, such as sockets and PCs, is done as in the garage.
func use(target: Interactable) -> bool:
	if _use(target):
		return true
	match target.kind:
		"person":
			talk_to(target.target)
		"leave":
			_game._places.outing.show_map()
		"router5":
			open_router(target.target)
		"switch":
			open_switch(target.target)
		"box":
			unpack(target)
		_:
			return false
	return true


func open_router(id: String) -> void:
	if _game._router_at != id:
		_game._router5_sheet.call("begin_at_front")
	_game._router_at = id
	_game._router5_sheet.call("set_features", _game._router_features())
	_game._router5_sheet.call("show_router", (_state["devices"][id] as Dictionary).duplicate(true), _firm())
	_game._desk._show_sheet(_game._router5_sheet)
	_look_at(id)


func open_switch(id: String) -> void:
	_game._switch_at = id
	_game._switch_sheet.call("show_switch", (_state["devices"][id] as Dictionary).duplicate(true), _game._desk._plugged_in_switch())
	_game._desk._show_sheet(_game._switch_sheet)
	_look_at(id)


# ---------------------------------------------------------------------------
# What has been brought along

## The orders for this place that have come and stand there in their boxes.
func arrived() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for order: Dictionary in _firm()["orders"]:
		if str(order.get("site", "")) == place and str(order["state"]) == "arrived":
			out.append(order)
	return out


## The order a box stands for: its spot has the item's name as its target.
func order_of(target: Interactable) -> Dictionary:
	return order_of_item(target.target)


func order_of_item(item: String) -> Dictionary:
	for order: Dictionary in arrived():
		if str(order["item"]) == item:
			return order
	return {}


## Put what is in the box in its place. With `instead` it takes the place of the old one, with every cable and setting.
func unpack(target: Interactable, instead: bool = false) -> Dictionary:
	return unpack_item(target.target, instead)


func unpack_item(item: String, instead: bool = false) -> Dictionary:
	var order: Dictionary = order_of_item(item)
	if order.is_empty():
		return {"ok": false, "text": ""}
	var id: int = int(order["id"])
	var reply: Dictionary = _host.submit(SwapDeviceCommand.new(id) if instead else PlaceDeviceCommand.new(id))
	if bool(reply["ok"]):
		_sounds.play("paper", -4.0)
	else:
		_hud.say(str(reply["text"]), 6.0)
	return reply


# ---------------------------------------------------------------------------
# The yellow tags

## Where the tag of somebody here belongs now.
func over_head(who: String) -> Vector3:
	return people[who].call("over_head") if people[who].has_method("over_head") else mouth_of(who) + Vector3(0, 0.3, 0)


## The marks for what a step is about here, in the shape StepView gives them to GuideMarks.
func marks_for(target: Dictionary) -> Array[Dictionary]:
	var own: Dictionary = _mark(target)
	if not own.is_empty():
		return [own]
	var outing: Outing = _game._places.outing
	match str(target["kind"]):
		"person":
			var who: String = str(target["who"])
			if people.has(who):
				return [{"text": outing.person_mark(who, _names.get(who, "")), "at": over_head(who), "kind": "person", "targets": [who]}]
		"map":
			for spot: Interactable in _spots("leave").filter(func(way: Interactable) -> bool: return way.enabled):
				return [{"text": outing.mark("out"), "at": spot.global_position + Vector3(0, 0.4, 0), "kind": "leave", "targets": [spot.target]}]
		"device":
			var id: String = str(target["device"])
			if _game._monitors.has(id):
				return [{"text": outing.mark("device"), "at": _game._monitors[id].top_edge(), "kind": "pc", "targets": [id]}]
			if _devices.has(id):
				return [{"text": outing.mark("device"), "at": _devices[id].flag_position(), "around": _game._steps._around(_devices[id]), "kind": _kind_of_device(id), "targets": [id]}]
		"thing":
			if str(target["thing"]) == "calendar":
				for spot: Interactable in _spots("thing").filter(func(one: Interactable) -> bool: return one.target == "calendar" and one.enabled and one.is_visible_in_tree()):
					return [{"text": StepView.THING_MARKS["calendar"], "at": spot.global_position + Vector3(0, 0.24, 0), "kind": "thing", "targets": ["calendar"]}]
			if str(target["thing"]) == "box":
				# Boxes that stand together share one tag: two would lie on top of each other.
				var boxes: Array = _spots("box").filter(func(spot: Interactable) -> bool: return spot.enabled and spot.is_visible_in_tree())
				if boxes.is_empty():
					return []
				var middle := Vector3.ZERO
				for spot: Interactable in boxes:
					middle += spot.global_position / float(boxes.size())
				return [{"text": outing.mark("box" if boxes.size() == 1 else "boxes"), "at": middle + Vector3(0, 0.2, 0), "kind": "box",
						"targets": boxes.map(func(spot: Interactable) -> String: return spot.target)}]
	return []


func _spots(kind: String) -> Array[Interactable]:
	var out: Array[Interactable] = []
	# They are all in one group. To look through everything in the room instead takes 2 ms at the track, and this is asked all the time.
	for node: Node in room.get_tree().get_nodes_in_group("interactable") if room.is_inside_tree() else room.find_children("*", "", true, false):
		if node is Interactable and (node as Interactable).kind == kind and room.is_ancestor_of(node):
			out.append(node as Interactable)
	return out


## What a shoe sounds like where the player walks now.
func step_sound() -> String:
	return "step"


## A key that means something away from the garage: Tab is the drawing. True when it did.
func key(code: Key) -> bool:
	if code != KEY_TAB:
		return false
	show_drawing()
	return true


## A click that belongs to nothing that is looked at. Asked before what is under the dot. True when the place has taken it.
func click() -> bool:
	return false


## The mouse has been moved this far, in pixels, by somebody who walks about here. The view has its own way of following it.
func moved(_way: Vector2) -> void:
	return


## The left button has been let go of.
func button_up() -> void:
	return


## What stands at the foot of the view while a paper is held up before the eyes: as Hud.set_prompt() takes it, or [] when there is none. Nothing else is
## looked at meanwhile.
func paper_prompt() -> Array:
	return []


## Something is in the hands that the right button is for, as it is for a cable: then it does not look closer.
func is_holding() -> bool:
	return false


## Whether the place says for itself what these new lines in the cash book mean, so that they are not read out one by one.
func tells_money(_rows: Array) -> bool:
	return false


## Whether the player has a drawing of this place to look at.
func has_drawing() -> bool:
	return true


## The keys that do something only in this place, for the list in the menu: [[key, what it does]].
func own_keys() -> Array:
	return []


## The player's drawing of this place. All the places share one sheet.
func show_drawing() -> void:
	_game._sketch_sheet.show_sketch(place, _state)


## What the card says instead of the step's own line, or "".
func card_line() -> String:
	return ""


## Where this step is done as the room is now, when the step's own line does not fit it, or "". Unlike card_line() it is a part of that line, so
## whoever sits is told to stand up first.
func step_where(_step: String) -> String:
	return ""


## The same for whoever sits at a computer here, when it is something that is done from the chair, or "". Nobody is told to stand up first then.
func seated_where(_step: String) -> String:
	return ""


## What stands on the button that ends a talk with somebody here, when it leads to something else than away from them, or "".
func leave_word(_who: String) -> String:
	return ""


## Whether the player has come to where this computer stands, in a place where the card first has to lead there.
func is_beside(_device_id: String) -> bool:
	return false


## What the card says while a new cable is in the hands, or "".
func held_words() -> String:
	return ""


## What is said about something that is out of reach here.
func too_far_words() -> String:
	return "Step closer"


## True when he has already said what this step is about, before it was the next one.
func has_told(_step: String) -> bool:
	return false


## Something the player is in the middle of here, that comes before the next step: {"task", "where", "say"}, or {}. With "note" the yellow note
## is about it as well, in blocks with an empty line between them.
## Until it is done nothing is said about what comes after it.
func in_the_middle_of() -> Dictionary:
	return {}


## Something of the place's own is in the hands, so nothing else can be taken.
func has_hands_full() -> bool:
	return false


## The end of a cable is in the hand and the dot is on a box, where nothing but a free socket can be meant: not the plug that sits there, and not the
## cable that hangs in front of it. `seen` is what would have been meant with empty hands. Then free_socket() is what a click does, null when it is too far off.
func means_a_socket(_seen: Interactable, _origin: Vector3, _direction: Vector3) -> bool:
	return false


## The first bit of a cable that the place draws itself, from the plug in this port on.
func cable_out_of(_port: String) -> PackedVector3Array:
	return PackedVector3Array()


func free_socket(_origin: Vector3, _direction: Vector3, _further: float) -> Interactable:
	return null


## A socket was clicked. True when the place has done what it means: a cable that reaches further than the room.
func click_port(_port_id: String) -> bool:
	return false


## The cable in the hand is let go of. True when it is not one that is put away.
func let_go() -> bool:
	return false


## What is said about a cable in the hand that is not an ordinary one: [what it is, what can be done], or [].
func holding() -> Array:
	return []


## Esc or the right button. True when something was put back.
func put_back() -> bool:
	return _put_back()


# ---------------------------------------------------------------------------
# For the places

func _on_build() -> void:
	return


func _on_enter() -> void:
	return


func _on_leave() -> void:
	return


func _on_change(_before: Dictionary) -> void:
	return


func _on_process(_delta: float) -> void:
	return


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


## The eyes are at something that is looked through, and nothing may lie in the middle of the picture.
func is_at_a_sight() -> bool:
	return false


## Something so large and so near that it is meant although the middle of the view is not on it.
func close_by() -> Interactable:
	return null


func _prompt(_target: Interactable, _free_hands: String) -> Array:
	return []


func _use(_target: Interactable) -> bool:
	return false


func _mark(_target: Dictionary) -> Dictionary:
	return {}


func _put_back() -> bool:
	return false
