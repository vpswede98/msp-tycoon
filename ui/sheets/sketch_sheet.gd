class_name SketchSheet
extends "res://ui/sheets/loose_sheet.gd"
## The player's own drawing of somebody else's network, in pencil on a sheet that has been in a pocket.
## It holds what they have looked at closely and nothing else: how those things are joined, the address
## each had when it was looked at, and a question mark where a cable goes on to something they have not
## seen. An address that had changed the next time is struck out, with the new one under it.
## In the firm's own premises everything the player has put there is on it, with the addresses it has now.
##
## Where things stand on the paper is in data/sketch.json, one part for each place. How the cables run
## between them is worked out in SketchLines. The sheet shows, and asks for nothing.
##
## A customer whose machine stands in our server has a sheet too: how somebody outside gets to that machine. It has
## few things on it, so they are drawn larger. See _lay_out_card().

const Lines := preload("res://ui/sheets/sketch_lines.gd")
const DATA_PATH := "res://data/sketch.json"

const SIZE := Vector2(1408, 806)
const HAND := "pen"
const TEXT := 24
const ROOM_TEXT := 22
const ROW := 25.0
const SOCKET := 38.0
const NEEDS_ADDRESS: PackedStringArray = ["pc", "nat_router", "card", "server"]
const FAINT := Color("8f8b81")
const RING := Color("b08d62")
const CUSTOMERS_PATH := "res://data/customers.json"
const SERVER := "server"
const ROUTER := "router5"
## The second server stands under the first one, and the first one's list of machines is shorter then.
const SECOND_SERVER: Dictionary = {"look": "tower", "box": [860, 580, 60, 92], "label": [936, 602], "machines": [936, 632, 410, 135]}
const MACHINES_BESIDE: Array = [936, 400, 410, 160]
## How much larger things are on a sheet about one machine.
const CARD_ZOOM := 1.6
## The height of the strip such a sheet is on.
const STRIP_HIGH := 446.0

var _data: Dictionary = {}
var _board: Board
var _plan: Dictionary = {}       # what data/sketch.json says of the place
var _state: Dictionary = {}
var _looked: Array = []
## Where the cable between two houses goes through something, when it is drawn that way now.
var _way_box := Rect2()
var _notes: Dictionary = {}      # what the firm's part of the state holds for the place
var _texts: Array[Dictionary] = []   # {"text", "at", "size", "rect", "struck", "faint"}
var _marks: Array[Dictionary] = []   # the sockets that are drawn: {"id", "rect", "number"}
var _cables: Array[Dictionary] = []  # {"points", "wireless", "seed"}
var _only_ink: bool = false
var _bare_edge: bool = false         # the paper itself is somebody else's: only what is on it is drawn
var _no_room: int = 0                # how many lines there was no way for
var _zoom: float = 1.0
var _boxes: Array[Dictionary] = []   # what a customer's own sheet is drawn with: {"look", "box"}
var _heading: String = ""
static var _names: Dictionary = {}   # customer -> their whole name


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_paper)
	content.add_child(_board)


## Show the drawing of a place and open the sheet. `state` is the host's state. From firm.<place> it uses
## "looked": the ids of what has been looked at, "seen_ip": {id: the address it had then}, and "was_ip":
## {id: [the addresses it had the times before]}. The cables are those there are now.
func show_sketch(place: String, state: Dictionary) -> void:
	lay_out(place, state)
	refit()
	open_sheet()


## The drawing without the sheet of paper it is on, for a paper that lies in the room. See SketchPaper.
## `with_paper` for one that hangs by itself: the paper fills the picture, folds and all.
func board_alone(with_paper: bool = false) -> Control:
	_only_ink = not with_paper
	_bare_edge = with_paper
	_board.get_parent().remove_child(_board)
	return _board


## Work out what is on it, without opening anything.
func lay_out(place: String, state: Dictionary) -> void:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) as Dictionary
	_plan = (_data["places"] as Dictionary).get(place, {}) as Dictionary
	_state = state
	_zoom = 1.0
	_boxes.clear()
	if _plan.is_empty() and WallSheets.is_customer(state, place):
		_lay_out_card(place)
		_board.queue_redraw()
		return
	_notes = (state.get("firm", {}) as Dictionary).get(place, {}) as Dictionary
	var devices: Dictionary = state.get("devices", {}) as Dictionary
	if bool(_plan.get("own", false)):
		_plan = _own_plan(_plan)
		_notes = {"looked": (_plan["devices"] as Dictionary).keys()}
	_looked = (_notes.get("looked", []) as Array).filter(func(id: Variant) -> bool:
		return devices.has(id) and bool((devices[id] as Dictionary).get("present", true)) and (not _is_spare(str(id)) or _is_joined(str(id))))
	_give_way()
	_lay_out()
	_board.queue_redraw()


## A new box that has taken over is drawn where the old one was, and the old one, with nothing in it, not at all.
## While both have cables each has a place of its own.
func _give_way() -> void:
	var places: Dictionary = (_plan.get("devices", {}) as Dictionary).duplicate(true)
	var gone: Array = []
	for id: String in places:
		var old: String = str((places[id] as Dictionary).get("in_place_of", ""))
		if old == "" or not _is_joined(id) or _is_joined(old):
			continue
		for key: String in ["box", "label"]:
			if (places[old] as Dictionary).has(key):
				places[id][key] = places[old][key]
		gone.append(old)
	if gone.is_empty():
		return
	_plan = _plan.duplicate()
	_plan["devices"] = places
	_looked = _looked.filter(func(id: Variant) -> bool: return not gone.has(id))


## In the firm's own place the desk stands where the player chose, and so does what is on it.
func _own_plan(plan: Dictionary) -> Dictionary:
	var out: Dictionary = plan.duplicate(true)
	var desk: String = str((_notes as Dictionary).get("desk", ""))
	for id: String in out["devices"]:
		var at_desk: Dictionary = (out["devices"][id] as Dictionary).get("at_desk", {})
		if not at_desk.is_empty():
			(out["devices"][id] as Dictionary).merge(at_desk.get(desk, at_desk.values()[0]) as Dictionary)
	var second: Dictionary = (_state.get("devices", {}) as Dictionary).get(Hosting.SECOND, {}) as Dictionary
	if (out["devices"] as Dictionary).has(SERVER) and not second.is_empty() and bool(second.get("present", true)):
		out["devices"][SERVER]["machines"] = MACHINES_BESIDE
		out["devices"][Hosting.SECOND] = SECOND_SERVER.duplicate(true)
	return out


## What the sheet is about, as it stands at the top of it.
func heading() -> String:
	return _heading


## All that is drawn, as one number: the same number is the same drawing.
func looks_like() -> int:
	return hash([_heading, _zoom, _texts, _marks, _cables, _boxes, _looked, _way_box, _plan.get("ring", [])])


## A box that lies there unused is not a part of the network.
func _is_spare(id: String) -> bool:
	return bool(((_plan.get("devices", {}) as Dictionary).get(id, {}) as Dictionary).get("if_joined", false))


func _is_joined(id: String) -> bool:
	return (_state.get("cables", []) as Array).any(func(cable: Dictionary) -> bool:
		return str(cable["a"]).get_slice("/", 0) == id or str(cable["b"]).get_slice("/", 0) == id)


## Every word on the paper: [{"text", "rect", "struck"}]. And every line between two things, as points.
func words_on_it() -> Array[Dictionary]:
	return _texts


func lines_on_it() -> Array[Dictionary]:
	return _cables


# ---------------------------------------------------------------------------
# What goes where

func _lay_out() -> void:
	_texts.clear()
	_marks.clear()
	_cables.clear()
	_no_room = 0
	_heading = str(_plan.get("title", ""))
	if _plan.is_empty():
		return
	_put(_heading, Vector2(34, 46), 32)
	if _looked.is_empty():
		_put(_word("empty"), Vector2(36, 118), 26)
		return
	for room: Dictionary in _rooms_seen():
		_put(str(room["name"]), Vector2(float(room["box"][0]) + 14.0, float(room["box"][1]) + 27.0), ROOM_TEXT, false, true)
	for word: Array in _plan.get("words", []) as Array:
		_put(str(word[0]), Vector2(float(word[1]), float(word[2])), ROOM_TEXT, false, true)
	var places: Dictionary = _plan["devices"]
	for id: String in places:
		if _looked.has(id):
			_put_label(id, places[id] as Dictionary)
	for note: Dictionary in _plan.get("notes", []) as Array:
		if (_notes.get("looked", []) as Array).has(str(note["seen"])):
			_put(str(note["text"]), Vector2(float(note["at"][0]), float(note["at"][1])), TEXT)
	_put_sockets()
	_join()


func _put(text: String, at: Vector2, font_size: int, struck: bool = false, faint: bool = false) -> void:
	var wide: float = Pen.width_of(text, font_size, HAND)
	var high: float = float(font_size)
	_texts.append({"text": text, "at": at, "size": font_size, "rect": Rect2(at.x, at.y - high * 0.78, wide, high * 1.02), "struck": struck, "faint": faint})


func _put_label(id: String, info: Dictionary) -> void:
	var device: Dictionary = _state["devices"][id]
	var title: String = str(info.get("name", ""))
	if title == "":
		title = str((_data["models"] as Dictionary).get(str(device.get("model", "")), device.get("name", id)))
	if not info.has("label"):
		# A switch has nothing to say but its name, and that has room in it.
		var box: Rect2 = _rect(info["box"])
		_put(title, box.get_center() + Vector2(-Pen.width_of(title, TEXT, HAND) * 0.5, 8.0), TEXT)
		return
	var at := Vector2(float(info["label"][0]), float(info["label"][1]))
	_put(title, at, TEXT)
	if info.has("role"):
		at.y += ROW
		_put(str(info["role"]), at, TEXT)
	if not NEEDS_ADDRESS.has(str(device.get("kind", ""))):
		return
	if bool(_plan.get("own", false)):
		for line: String in _own_addresses(device):
			at.y += ROW
			_put(line, at, TEXT)
		if info.has("machines"):
			_put_machines(device.get("machines", []) as Array, _rect(info["machines"]))
		return
	var now: String = _address(str((_notes.get("seen_ip", {id: _address_of(device)}) as Dictionary).get(id, "")))
	var before: Array = ((_notes.get("was_ip", {}) as Dictionary).get(id, []) as Array).filter(func(ip: Variant) -> bool: return _address(str(ip)) != now)
	if not before.is_empty():
		at.y += ROW
		_put(_address(str(before[-1])), at, TEXT, true)
	at.y += ROW
	_put(now, at, TEXT)


## Where nobody has written down what an address was, the one it has now is drawn.
func _address_of(device: Dictionary) -> String:
	if device.has("nets"):
		return str((device["nets"] as Array)[0]["ip"])
	return str(((device["ports"] as Dictionary).values()[0] as Dictionary).get("ip", ""))


## What a device of the firm's own has for addresses now. A router has one on each side.
func _own_addresses(device: Dictionary) -> Array[String]:
	var ports: Dictionary = device["ports"]
	if device.has("page_port"):
		return [_address(str((ports[str(device["page_port"])] as Dictionary)["ip"]))]
	if str(device["kind"]) != "nat_router":
		return [_address(str((ports.values()[0] as Dictionary)["ip"]))]
	var out: Array[String] = [_word("internet") + "  " + _address(str((ports["wan"] as Dictionary)["ip"]))]
	var second: String = str((device["wan"] as Dictionary).get("extra_ip", ""))
	if second != "":
		out.append(_word("second") + "  " + second)
	out.append(_word("lan") + "  " + _address(str((ports["lan1"] as Dictionary)["ip"])))
	# One it has made besides the first is called what the player called it.
	for net: Dictionary in (device.get("nets", []) as Array).slice(1):
		out.append(_fitted(str(net["called"]), TEXT, 190.0) + "  " + _address(str(net["ip"])))
	return out


## The machines inside the server, one on each line, as many as there is room for.
func _put_machines(machines: Array, room: Rect2) -> void:
	@warning_ignore("integer_division")
	var most: int = int(room.size.y / ROW)
	var shown: int = machines.size() if machines.size() <= most else most - 1
	for i: int in shown:
		var at: Vector2 = room.position + Vector2(0, ROW * float(i + 1))
		_put(_fitted(str(machines[i]["name"]), TEXT, room.size.x * 0.56), at, TEXT)
		_put(_address(str(machines[i]["ip"])), at + Vector2(room.size.x * 0.60, 0), TEXT)
	if shown < machines.size():
		_put(_word("more").format({"count": machines.size() - shown}), room.position + Vector2(0, ROW * float(shown + 1)), TEXT)


## As much of a name as there is room for. Players call things what they like.
static func _fitted(text: String, font_size: int, wide: float) -> String:
	if Pen.width_of(text, font_size, HAND) <= wide:
		return text
	while text.length() > 1 and Pen.width_of(text + "...", font_size, HAND) > wide:
		text = text.left(-1)
	return text.strip_edges() + "..."


# ---------------------------------------------------------------------------
# One customer's machine

## The way in to the machine of a customer who has it with us: what they type in, the address it leads to, our
## router with the ports that are let through, and the machine in the server. The boxes between the router and
## the server are those the cables go through now. When there is no such way, there is no line.
func _lay_out_card(customer: String) -> void:
	_plan = {"rooms": [], "devices": {}}
	_looked = [customer]
	_texts.clear()
	_marks.clear()
	_cables.clear()
	_no_room = 0
	_way_box = Rect2()
	_zoom = CARD_ZOOM
	if _names.is_empty():
		var everybody: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(CUSTOMERS_PATH)) as Dictionary)["customers"]
		for id: String in everybody:
			_names[id] = str(everybody[id]["name"])
	var about: Dictionary = _state["firm"]["customers"][customer]
	var devices: Dictionary = _state["devices"]
	var router: Dictionary = devices[ROUTER]
	var machine: Dictionary = {}
	var inside_of: String = SERVER
	for id: String in [SERVER, Hosting.SECOND]:
		for one: Dictionary in (devices.get(id, {}) as Dictionary).get("machines", []) as Array:
			if str(one["customer"]) == customer:
				machine = one
				inside_of = id
	_heading = str(_names.get(customer, about["called"]))
	_put(_heading, Vector2(34, 46), 32)

	# From the left: whoever is outside, our router, what is between, and the server.
	var across: float = 214.0
	var left: float = 34.0
	var at := Vector2(left, 128)
	_put(_word("outside"), at, ROOM_TEXT, false, true)
	at.y += 30.0
	_put(str(about["host_name"]), at, TEXT)
	for line: String in _ways_in(router, str(machine.get("ip", ""))):
		at.y += ROW
		_put(line, at, TEXT)
	var way: Array[String] = _way_to_server(inside_of, str(machine.get("nic", "")))
	var between: Array = way.slice(1, -1) if way.size() > 2 else []
	var server_box := Rect2(640, 124, 214, 104)
	var x: float = left + across + 34.0
	var router_box := Rect2(x, 148, 130, 48)
	_boxes.append({"look": "router", "box": router_box})
	_put(_model(ROUTER), Vector2(x, 222), TEXT)
	_draw_way(Vector2(left + across - 6.0, 172), Vector2(x, 172), 11)
	var from: float = router_box.end.x
	# Two boxes have room. More than that is one line with the rest left out, which nobody has built yet.
	var room: float = server_box.position.x - from
	for i: int in mini(between.size(), 2):
		var wide: float = 74.0
		var middle: float = from + room * float(i + 1) / float(mini(between.size(), 2) + 1)
		var box := Rect2(middle - wide * 0.5, 158, wide, 30)
		_boxes.append({"look": "switch", "box": box, "ports": 8})
		var called: String = _model(between[i])
		_put(called, Vector2(middle - Pen.width_of(called, TEXT, HAND) * 0.5, 222.0 if i == 0 else 146.0), TEXT)
	if not way.is_empty():
		var stops: Array[float] = [from]
		for box: Dictionary in _boxes.slice(1):
			stops.append_array([(box["box"] as Rect2).position.x, (box["box"] as Rect2).end.x])
		stops.append(server_box.position.x)
		for i: int in range(0, stops.size(), 2):
			_draw_way(Vector2(stops[i], 173), Vector2(stops[i + 1], 173), 20 + i)
	_boxes.append({"look": "plain", "box": server_box})
	_put(_word("our_server"), Vector2(server_box.position.x, server_box.end.y + 28.0), ROOM_TEXT, false, true)
	if machine.is_empty():
		_put(_word("no_machine"), server_box.position + Vector2(14, 58), TEXT)
		return
	var inside: Rect2 = server_box.grow(-12.0)
	_boxes.append({"look": "plain", "box": inside})
	_put(_fitted(str(machine["name"]), TEXT, inside.size.x - 20.0), inside.position + Vector2(10, 33), TEXT)
	_put(_address(str(machine["ip"])), inside.position + Vector2(10, 33 + ROW), TEXT)


func _model(id: String) -> String:
	var device: Dictionary = _state["devices"][id]
	return str((_data["models"] as Dictionary).get(str(device.get("model", "")), device.get("name", id)))


func _draw_way(from: Vector2, to: Vector2, line_seed: int) -> void:
	_cables.append({"points": PackedVector2Array([from, to]), "wireless": false, "seed": line_seed})


## The outside addresses with a rule that leads to the machine, and the ports of each.
func _ways_in(router: Dictionary, ip: String) -> Array[String]:
	var ports: Dictionary = {}
	var only: Array[String] = []
	for rule: Dictionary in router.get("rules", []) as Array:
		if ip == "" or str(rule.get("to_ip", "")) != ip or str(rule.get("action", "allow")) != "allow":
			continue
		var outside: String = str((router["wan"] as Dictionary)["extra_ip" if int(rule.get("outside", 1)) == 2 else "ip"])
		var port: String = str(int(rule["port"]))
		var inner: int = int(rule.get("to_port", 0))
		if inner != 0 and inner != int(rule["port"]):
			port = _word("port_to").format({"port": port, "inner": inner})
		(ports.get_or_add(_address(outside), []) as Array).append(port)
		if not str(rule.get("from", "any")) in ["any", ""] and not only.has(str(rule["from"])):
			only.append(str(rule["from"]))
	var out: Array[String] = []
	for outside: String in ports:
		out.append(outside)
		out.append(_word("port").format({"port": ", ".join(PackedStringArray((ports[outside] as Array).slice(0, 4)))}))
	for from: String in only.slice(0, 2):
		out.append(_word("only_from").format({"ip": from}))
	return out.slice(0, 9)


## The things a cable from our router goes through on its way to a server, with both of them, or []. With `nic` it has to
## come in by that port.
func _way_to_server(server: String, nic: String = "") -> Array[String]:
	var from: Dictionary = {ROUTER: ""}
	var next: Array[String] = [ROUTER]
	while not next.is_empty():
		var here: String = next.pop_front()
		if here == server:
			var way: Array[String] = []
			while here != "":
				way.push_front(here)
				here = str(from[here])
			return way
		for cable: Dictionary in _state.get("cables", []) as Array:
			for ends: Array in [[cable["a"], cable["b"]], [cable["b"], cable["a"]]]:
				var other: String = str(ends[1]).get_slice("/", 0)
				# Only a switch lets it through.
				if str(ends[0]).get_slice("/", 0) == here and not from.has(other) and (_is_way_in(str(ends[1]), server, nic) or str((_state["devices"][other] as Dictionary)["kind"]) == "switch"):
					from[other] = here
					next.append(other)
	return []


static func _is_way_in(port_id: String, server: String, nic: String) -> bool:
	return port_id.get_slice("/", 0) == server and (nic == "" or port_id.get_slice("/", 1) == nic)


func _address(ip: String) -> String:
	return ip if ip != "" else _word("no_address")


func _rooms_seen() -> Array:
	return (_plan["rooms"] as Array).filter(func(room: Dictionary) -> bool:
		if room.has("seen_with") and _has_seen_way():
			return true
		var box: Rect2 = _rect(room["box"])
		for id: String in _looked:
			var info: Dictionary = (_plan["devices"] as Dictionary).get(id, {})
			if not info.is_empty() and box.encloses(_rect(info["box"])):
				return true
		return _looked.has(_sockets_id()) and box.has_point(_socket_rect("c1").get_center()))


## A cable between two houses goes by something, such as a box on a post. Whoever has read what is printed there,
## or at both of its ends, knows about it.
func _has_seen_way() -> bool:
	var way: Dictionary = _plan.get("way", {}) as Dictionary
	var read: Array = _notes.get("looked", []) as Array
	return not way.is_empty() and (way["seen_with"] as Array).any(func(all: Array) -> bool: return all.all(func(mark: String) -> bool: return read.has(mark)))


## The box the whole cable goes through, or no box when this one does not.
func _on_the_way(cable: Dictionary) -> Rect2:
	if not _has_seen_way():
		return Rect2()
	var way: Dictionary = _plan["way"]
	var here: Array = []
	for end: String in [str(cable["a"]), str(cable["b"])]:
		for room: String in way["between"] as Dictionary:
			if ((way["between"] as Dictionary)[room] as Array).has(end.get_slice("/", 0)):
				here.append(room)
	return _rect(way["box"]) if here.size() == 2 and here[0] != here[1] else Rect2()


func _sockets_id() -> String:
	return str((_plan.get("sockets", {}) as Dictionary).get("device", ""))


func _socket_rect(port: String) -> Rect2:
	var at: Array = ((_plan["sockets"] as Dictionary)["at"] as Dictionary)[port]
	return Rect2(float(at[0]), float(at[1]), SOCKET, SOCKET)


## Whoever has looked in the cupboard has seen all the sockets there. One in a room is drawn when a cable
## leads to it from something that has been looked at.
func _put_sockets() -> void:
	var sockets: Dictionary = _plan.get("sockets", {}) as Dictionary
	if sockets.is_empty():
		return
	var seen: bool = _looked.has(_sockets_id())
	for port: String in sockets["at"] as Dictionary:
		if (port.begins_with("c") and seen) or (port.begins_with("r") and _is_joined_to_seen(port)):
			var rect: Rect2 = _socket_rect(port)
			_marks.append({"id": port, "rect": rect, "number": port.substr(1)})
			_put(port.substr(1), rect.get_center() + Vector2(-Pen.width_of(port.substr(1), TEXT, HAND) * 0.5, 9.0), TEXT)
	if seen:
		var at: Array = sockets["label"]
		_put(str(sockets["name"]), Vector2(float(at[0]), float(at[1])), TEXT)


func _is_joined_to_seen(port: String) -> bool:
	for cable: Dictionary in _state.get("cables", []) as Array:
		for ends: Array in [[cable["a"], cable["b"]], [cable["b"], cable["a"]]]:
			if str(ends[0]) == _sockets_id() + "/" + port and _is_drawn(str(ends[1]).get_slice("/", 0)):
				return true
	return false


func _is_drawn(id: String) -> bool:
	return _looked.has(id) and (_plan["devices"] as Dictionary).has(id)


# ---------------------------------------------------------------------------
# Cables

func _join() -> void:
	var lines := Lines.new(SIZE)
	for text: Dictionary in _texts:
		lines.keep_clear((text["rect"] as Rect2).grow(3.0))
	for id: String in _plan["devices"] as Dictionary:
		if _is_drawn(id):
			lines.keep_clear(_body(id))
	for mark: Dictionary in _marks:
		lines.keep_clear(mark["rect"] as Rect2)
	_way_box = Rect2()
	for cable: Dictionary in _state.get("cables", []) as Array:
		if _way_box.size == Vector2.ZERO:
			_way_box = _on_the_way(cable)
	if _way_box.size != Vector2.ZERO:
		lines.keep_clear(_way_box)
	for room: Dictionary in _rooms_seen():
		var walls: Rect2 = _rect(room["box"])
		var corners: Array[Vector2] = [walls.position, Vector2(walls.end.x, walls.position.y), walls.end, Vector2(walls.position.x, walls.end.y)]
		for i: int in 4:
			lines.beside_wall(corners[i], corners[(i + 1) % 4])
	var whole: Array[Dictionary] = []
	var loose: Array[Dictionary] = []
	for cable: Dictionary in _state.get("cables", []) as Array:
		var a: Array[Dictionary] = _ends_of(str(cable["a"]))
		var b: Array[Dictionary] = _ends_of(str(cable["b"]))
		var entry: Dictionary = {"a": a, "b": b, "wireless": bool(cable.get("wireless", false)), "seed": hash(str(cable["a"]) + str(cable["b"]))}
		if _on_the_way(cable).size != Vector2.ZERO:
			# In on one side of it and out on the other. An end nobody has seen yet gets its question mark there.
			for end: Array in [a, b]:
				if end.is_empty():
					continue
				whole.append({"a": end, "b": _round(_way_box), "wireless": false, "seed": hash(end[0])})
				for open: Dictionary in end:
					lines.keep_open(open)
			if a.is_empty() or b.is_empty():
				loose.append({"a": _round(_way_box), "wireless": false, "seed": entry["seed"]})
		elif not a.is_empty() and not b.is_empty():
			whole.append(entry)
			for end: Dictionary in a + b:
				lines.keep_open(end)
		elif not a.is_empty() or not b.is_empty():
			entry["a"] = a if not a.is_empty() else b
			loose.append(entry)
	# Behind the wall there is something too, as long as nobody has seen where the socket leads.
	if not _looked.has(_sockets_id()):
		for mark: Dictionary in _marks:
			loose.append({"a": _round(mark["rect"] as Rect2), "wireless": false, "seed": hash(mark["id"])})
	# A question mark takes its place first, so that no cable is drawn through it.
	for entry: Dictionary in loose:
		var spot: Rect2 = lines.free_spot(entry["a"] as Array, Vector2(20, 30))
		if spot.size == Vector2.ZERO:
			_no_room += 1
			continue
		_put("?", spot.position + Vector2(4.0, 25.0), 32)
		_texts[-1]["rect"] = spot.grow(-3.0)
		lines.keep_clear(spot)
		entry["b"] = _round(spot)
		whole.append(entry)
	# The short ones first: they have the least choice.
	whole.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return _span(one) < _span(other))
	for entry: Dictionary in whole:
		var points: PackedVector2Array = lines.join(entry["a"] as Array, entry["b"] as Array)
		if points.size() >= 2:
			_cables.append({"points": points, "wireless": entry["wireless"], "seed": entry["seed"]})
		else:
			_no_room += 1


func _span(entry: Dictionary) -> float:
	return ((entry["a"] as Array)[0]["at"] as Vector2).distance_to((entry["b"] as Array)[0]["at"])


## Where a cable can leave a port that is on the paper: [{"at", "out"}]. Empty when it is not on it.
func _ends_of(port_id: String) -> Array[Dictionary]:
	var id: String = port_id.get_slice("/", 0)
	var port: String = port_id.get_slice("/", 1)
	if id == _sockets_id():
		for mark: Dictionary in _marks:
			if str(mark["id"]) == port:
				return _round(mark["rect"] as Rect2)
		return []
	if not _is_drawn(id):
		return []
	var info: Dictionary = (_plan["devices"] as Dictionary)[id]
	var box: Rect2 = _rect(info["box"])
	match str(info["look"]):
		"switch":
			var x: float = _switch_port_x(info, port.to_int())
			return [{"at": Vector2(x, box.end.y), "out": Vector2.DOWN}, {"at": Vector2(x, box.position.y), "out": Vector2.UP}]
		"router", "aerial":
			if port == "wan":
				return [{"at": Vector2(box.position.x, box.position.y + 18.0), "out": Vector2.LEFT}]
			if port == "air":
				return [{"at": Vector2(box.end.x - 16.0, box.position.y - 26.0), "out": Vector2.UP}]
			var lan: float = box.end.x - 20.0 - 23.0 * float(4 - port.trim_prefix("lan").to_int())
			return [{"at": Vector2(lan, box.end.y), "out": Vector2.DOWN}, {"at": Vector2(lan, box.position.y), "out": Vector2.UP}]
	return _round(_body(id))


func _switch_port_x(info: Dictionary, number: int) -> float:
	var box: Rect2 = _rect(info["box"])
	var count: int = int(info["ports"])
	return box.position.x + 14.0 + (box.size.x - 28.0) * float(clampi(number, 1, count) - 1) / float(count - 1)


## Any side but the right one, where the name is.
func _round(rect: Rect2) -> Array[Dictionary]:
	var middle: Vector2 = rect.get_center()
	return [
		{"at": Vector2(middle.x, rect.end.y), "out": Vector2.DOWN}, {"at": Vector2(rect.position.x, middle.y), "out": Vector2.LEFT},
		{"at": Vector2(middle.x, rect.position.y), "out": Vector2.UP}, {"at": Vector2(rect.end.x, middle.y), "out": Vector2.RIGHT},
	]


## What a thing takes on the paper, with its foot or its aerials.
func _body(id: String) -> Rect2:
	var info: Dictionary = (_plan["devices"] as Dictionary)[id]
	var box: Rect2 = _rect(info["box"])
	match str(info["look"]):
		"pc":
			return box.grow_individual(0, 0, 0, 12)
		"laptop":
			return box.grow_individual(8, 0, 8, 12)
		"aerial":
			return box.grow_individual(0, 24, 0, 0)
	return box


static func _rect(from: Variant) -> Rect2:
	var numbers: Array = from as Array
	return Rect2(float(numbers[0]), float(numbers[1]), float(numbers[2]), float(numbers[3]))


func _word(key: String) -> String:
	return str((_data["words"] as Dictionary)[key])


# ---------------------------------------------------------------------------
# Drawing

func _draw_paper() -> void:
	if not _only_ink:
		_draw_sheet()
	if _plan.is_empty():
		return
	if _plan.has("ring"):
		_draw_ring(Vector2(float(_plan["ring"][0]), float(_plan["ring"][1])), float(_plan["ring"][2]))
	_board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _zoom)
	var title: Rect2 = _texts[0]["rect"]
	Pen.line(_board, PackedVector2Array([Vector2(title.position.x - 4.0, title.end.y + 5.0), Vector2(title.end.x + 14.0, title.end.y + 2.0)]), Pen.GRAPHITE, 2.2, 3)
	if not _looked.is_empty():
		for room: Dictionary in _rooms_seen():
			_draw_room(room)
	for cable: Dictionary in _cables:
		if bool(cable["wireless"]):
			_draw_waves(cable["points"] as PackedVector2Array)
		else:
			Pen.line(_board, cable["points"] as PackedVector2Array, Pen.GRAPHITE, 2.4, int(cable["seed"]), 0.8)
	for id: String in _plan["devices"] as Dictionary:
		if _is_drawn(id):
			_draw_device(id)
	for thing: Dictionary in _boxes:
		_draw_box(thing)
	if _way_box.size != Vector2.ZERO:
		Pen.box(_board, _way_box, Pen.GRAPHITE, 2.0, 83)
	for mark: Dictionary in _marks:
		var rect: Rect2 = mark["rect"]
		Pen.box(_board, rect, Pen.GRAPHITE, 2.0, hash(mark["id"]))
	for text: Dictionary in _texts:
		Pen.write(_board, text["at"] as Vector2, str(text["text"]), int(text["size"]), FAINT if bool(text["faint"]) else Pen.GRAPHITE, HAND, 0.8)
		if bool(text["struck"]):
			Pen.strike(_board, text["rect"] as Rect2, Pen.GRAPHITE, 2.4, hash(text["text"]))


## A thing on a customer's own sheet.
func _draw_box(thing: Dictionary) -> void:
	var box: Rect2 = thing["box"]
	Pen.box(_board, box, Pen.GRAPHITE, 2.0, hash(box))
	match str(thing["look"]):
		"router":
			_board.draw_rect(Rect2(box.position + Vector2(0, 18), Vector2(8, 11)), Pen.GRAPHITE, false, 1.6)
			for i: int in 4:
				_board.draw_rect(Rect2(box.end.x - 70.0 + 16.0 * float(i), box.end.y - 8.0, 9.0, 8.0), Pen.GRAPHITE, false, 1.4)
		"switch":
			for i: int in 8:
				var x: float = box.position.x + 9.0 + 8.0 * float(i)
				_board.draw_line(Vector2(x, box.end.y - 6.0), Vector2(x, box.end.y), Pen.GRAPHITE, 1.3, true)


## Where a mug has stood. Most of it dried at one side.
func _draw_ring(at: Vector2, radius: float) -> void:
	for turn: int in 44:
		var angle: float = TAU * float(turn) / 44.0
		var wet: float = 0.5 + 0.5 * sin(angle * 1.0 + 0.8) * cos(angle * 2.0 + 0.3)
		_board.draw_arc(at, radius + sin(angle * 3.0) * 1.2, angle, angle + TAU / 44.0 + 0.02, 5, Color(RING, 0.10 + 0.32 * wet), 2.0 + 5.0 * wet, true)
	_board.draw_arc(at, radius + 3.0, 0.4, 4.6, 40, Color(RING, 0.35), 1.2, true)


## A sheet from the printer, folded twice and carried in a back pocket.
func _draw_sheet() -> void:
	var white: Color = Color.WHITE if _bare_edge else Color("f1ede1")  # on the wall the paper has its own colour
	var ear: float = 30.0
	# One machine needs no whole sheet: what is torn off is as large as the strip on the wall.
	var is_strip: bool = not _boxes.is_empty()
	var high: float = STRIP_HIGH + 9.0 if is_strip and not _bare_edge else SIZE.y
	var outline := PackedVector2Array([Vector2(1, 3), Vector2(SIZE.x * 0.5, 0), Vector2(SIZE.x - 3.0, 2), Vector2(SIZE.x - 1.0, high * 0.5),
			Vector2(SIZE.x - 3.0, high - 12.0 - ear), Vector2(SIZE.x - 6.0 - ear, high - 9.0), Vector2(SIZE.x * 0.5, high - 7.0), Vector2(2, high - 9.0), Vector2(0, high * 0.5)])
	var shade: PackedVector2Array = outline.duplicate()
	for i: int in shade.size():
		shade[i] += Vector2(5, 6)
	if _bare_edge:
		_board.draw_rect(Rect2(Vector2.ZERO, SIZE), white)
	else:
		_board.draw_colored_polygon(shade, Paper.SHADOW)
		_board.draw_colored_polygon(outline, white)
	# The folds: one side of each catches the light.
	var dark := Color("dcd5c3")
	var light := Color("fbf8ef")
	var across: float = high * 0.5 - 4.0
	if not is_strip:
		_board.draw_polyline(PackedVector2Array([Vector2(0, across + 2.0), Vector2(SIZE.x * 0.52, across), Vector2(SIZE.x - 1.0, across + 3.0)]), dark, 2.0, true)
		_board.draw_polyline(PackedVector2Array([Vector2(0, across + 4.0), Vector2(SIZE.x * 0.52, across + 2.0), Vector2(SIZE.x - 1.0, across + 5.0)]), light, 1.5, true)
	var down: float = 531.0
	_board.draw_polyline(PackedVector2Array([Vector2(down, 2), Vector2(down - 2.0, high - 9.0)]), dark, 2.0, true)
	_board.draw_polyline(PackedVector2Array([Vector2(down + 2.0, 2), Vector2(down, high - 9.0)]), light, 1.5, true)
	if _bare_edge:
		return
	outline.append(outline[0])
	_board.draw_polyline(outline, Paper.PENCIL, 1.0, true)
	var corner := Vector2(SIZE.x - 3.0, high - 12.0 - ear)
	var foot := Vector2(SIZE.x - 6.0 - ear, high - 9.0)
	var tip := Vector2(corner.x - ear + 3.0, corner.y - 1.0)
	_board.draw_colored_polygon(PackedVector2Array([corner, foot, tip]), Color("dfd8c6"))
	_board.draw_polyline(PackedVector2Array([corner, tip, foot]), Paper.PENCIL, 1.0, true)


## The walls, drawn once and lightly, with a gap where one goes in.
func _draw_room(room: Dictionary) -> void:
	var box: Rect2 = _rect(room["box"])
	var gap: Rect2 = Rect2(Vector2(float(room["door"][0]), float(room["door"][1])), Vector2.ZERO).expand(Vector2(float(room["door"][2]), float(room["door"][3])))
	var corners: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i: int in 4:
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % 4]
		var wall_seed: int = hash(room["name"]) + i
		var along: Vector2 = (to - from).normalized()
		var near: float = minf((gap.position - from).dot(along), (gap.end - from).dot(along))
		var far: float = maxf((gap.position - from).dot(along), (gap.end - from).dot(along))
		if absf((gap.position - from).cross(along)) < 1.0 and near > 0.0 and far < from.distance_to(to):
			Pen.line(_board, PackedVector2Array([from, from + along * near]), FAINT, 1.8, wall_seed)
			Pen.line(_board, PackedVector2Array([from + along * far, to]), FAINT, 1.8, wall_seed + 9)
		else:
			Pen.line(_board, PackedVector2Array([from, to]), FAINT, 1.8, wall_seed)


func _draw_device(id: String) -> void:
	var info: Dictionary = (_plan["devices"] as Dictionary)[id]
	var box: Rect2 = _rect(info["box"])
	var ink: Color = Pen.GRAPHITE
	var drawn: int = hash(id)
	Pen.box(_board, box, ink, 2.4, drawn)
	var a: Vector2 = box.position
	match str(info["look"]):
		"two_ports":
			for i: int in 2:
				_board.draw_rect(Rect2(box.end.x - 26.0 - 24.0 * float(i), box.end.y - 14.0, 14.0, 12.0), ink, false, 1.6)
		"box":
			for i: int in 3:
				_board.draw_circle(a + Vector2(18.0 + 15.0 * float(i), 21.0 + float(i % 2)), 3.0, ink, false, 1.6, true)
		"router", "aerial":
			_draw_router(box, str(info["look"]) == "aerial")
		"switch":
			for number: int in range(1, int(info["ports"]) + 1):
				var x: float = _switch_port_x(info, number)
				_board.draw_line(Vector2(x, box.end.y - 6.0), Vector2(x, box.end.y), ink, 1.4, true)
				_board.draw_line(Vector2(x, a.y), Vector2(x, a.y + 6.0), ink, 1.4, true)
		"pc":
			Pen.box(_board, box.grow(-7.0), ink, 1.5, drawn + 5)
			var middle: float = box.get_center().x
			Pen.line(_board, PackedVector2Array([Vector2(middle - 5.0, box.end.y), Vector2(middle - 6.0, box.end.y + 9.0)]), ink, 1.8, drawn + 6)
			Pen.line(_board, PackedVector2Array([Vector2(middle + 5.0, box.end.y), Vector2(middle + 6.0, box.end.y + 9.0)]), ink, 1.8, drawn + 7)
			Pen.line(_board, PackedVector2Array([Vector2(middle - 20.0, box.end.y + 10.0), Vector2(middle + 21.0, box.end.y + 9.0)]), ink, 2.2, drawn + 8)
		"laptop":
			Pen.box(_board, box.grow(-6.0), ink, 1.5, drawn + 5)
			Pen.line(_board, PackedVector2Array([Vector2(a.x, box.end.y), Vector2(a.x - 8.0, box.end.y + 11.0), Vector2(box.end.x + 8.0, box.end.y + 10.0), Vector2(box.end.x, box.end.y)]), ink, 2.2, drawn + 6)
		"card":
			Pen.box(_board, Rect2(a + Vector2(8, 8), Vector2(28, 14)), ink, 1.5, drawn + 5)
			for i: int in 9:
				_board.draw_circle(a + Vector2(12.0 + 10.0 * float(i % 3), 32.0 + 9.0 * floorf(float(i) / 3.0)), 1.9, ink)
		"tower":
			Pen.line(_board, PackedVector2Array([a + Vector2(9, 12), a + Vector2(37, 11)]), ink, 1.8, drawn + 5)
			Pen.line(_board, PackedVector2Array([a + Vector2(9, 20), a + Vector2(37, 20)]), ink, 1.8, drawn + 6)
			_board.draw_circle(a + Vector2(23, 48), 5.0, ink, false, 1.8, true)


## The one port that is not like the others stands by itself, at the left, with its name.
func _draw_router(box: Rect2, aerials: bool) -> void:
	var ink: Color = Pen.GRAPHITE
	var a: Vector2 = box.position
	_board.draw_rect(Rect2(a.x, a.y + 12.0, 9.0, 12.0), ink, false, 1.8)
	Pen.write(_board, a + Vector2(14, 25), _word("internet"), 17, ink, HAND, 0.0)
	for i: int in 4:
		var x: float = box.end.x - 20.0 - 23.0 * float(3 - i)
		for y: float in [box.end.y - 8.0, a.y]:
			_board.draw_rect(Rect2(x - 5.0, y, 10.0, 8.0), ink, false, 1.6)
	Pen.write(_board, Vector2(box.end.x - 70.0, a.y + box.size.y * 0.5 + 13.0), _word("lan"), 17, ink, HAND, 0.0)
	if aerials:
		Pen.line(_board, PackedVector2Array([Vector2(box.end.x - 16.0, a.y), Vector2(box.end.x - 13.0, a.y - 24.0)]), ink, 2.4, 61)
		Pen.line(_board, PackedVector2Array([Vector2(a.x + 18.0, a.y), Vector2(a.x + 12.0, a.y - 23.0)]), ink, 2.4, 62)


## Without a cable: small bows all the way, each across the direction it travels.
func _draw_waves(points: PackedVector2Array) -> void:
	var walked: float = 0.0
	var next: float = 10.0
	for i: int in points.size() - 1:
		var far: float = points[i].distance_to(points[i + 1])
		var along: Vector2 = (points[i + 1] - points[i]).normalized()
		while next < walked + far:
			var at: Vector2 = points[i] + along * (next - walked)
			_board.draw_arc(at - along * 9.0, 11.0, along.angle() - 0.75, along.angle() + 0.75, 9, Pen.GRAPHITE, 2.0, true)
			next += 15.0
		walked += far
