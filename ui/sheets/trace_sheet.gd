class_name TraceSheet
extends "res://ui/sheets/sheet.gd"
## The trace of one ping, or of one connection to a port: one line per hop, there and
## back. The hop where it stopped has a cross, the word "stopped" and a sentence. Never
## colour alone. A connection that crosses between the internet and the garage says where.

signal show_in_room(result: Dictionary)
signal note_requested(note_id: String)

const NOTE_ID := "ping"
## The reality note for a connection, by how it ended. Anything else is about ports.
const CONNECT_NOTE := "port_forward"
const CONNECT_NOTES: Dictionary = {
	"BLOCKED_BY_FIREWALL": "firewall", "MACHINE_OFF": "vps", "MACHINE_TOO_SMALL": "vps",
	"NAME_POINTS_ELSEWHERE": "dns_wrong", "NO_LEASE": "dhcp",
	"VLAN_MISMATCH": "vlan", "PORT_SHUT": "command_line", "LOOP": "spanning_tree", "BLOCKED_BETWEEN_NETWORKS": "between_networks", "BLOCKED_BY_THE_COMPUTER": "pc_firewall", "BLOCKED_BY_LIST": "sheet_lists"}
## The list of hops is at least this tall. It grows with the path as long as the screen has room.
const HOPS_SHORT := 200.0

## Which place each device is in, by its id.
static var _place_of: Dictionary = {}
var _result: Dictionary = {}
var _plain: Label
var _summary: Label
var _explanation: Label
var _hops: VBoxContainer
var _scroll: ScrollContainer
var _stopped_at: Control
var _foot: Control                 ## empty, under the last line, so that any line can be the first one that is seen
var _check_heading: Label
var _check: Label
var _show_button: Button


func _init() -> void:
	super()
	sheet_size = Vector2(1060, 520)
	tilt_degrees = 0.6
	set_title("Ping trace")
	var note: Button = add_header_button("Reality note", "note")
	note.pressed.connect(func() -> void: note_requested.emit(_note_id()))

	# First the one sentence a beginner needs: what went wrong, where, what to do.
	_plain = make_text("", "Title")
	_plain.add_theme_font_size_override("font_size", 26)
	_plain.add_theme_constant_override("line_spacing", 6)
	content.add_child(_plain)
	_check_heading = make_heading("What to check")
	content.add_child(_check_heading)
	_check = make_text("")
	content.add_child(_check)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	content.add_child(row)
	_show_button = make_button("Show in the room", "pin")
	_show_button.pressed.connect(_on_show_pressed)
	row.add_child(_show_button)
	_first_focus = _show_button

	# Then the technical account, for whoever wants it.
	content.add_child(HSeparator.new())
	content.add_child(make_heading("The details"))
	_summary = make_text("", "Small")
	content.add_child(_summary)
	_explanation = make_text("")
	content.add_child(_explanation)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.y = HOPS_SHORT
	content.add_child(_scroll)
	_hops = VBoxContainer.new()
	_hops.add_theme_constant_override("separation", 6)
	_hops.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_hops)


## Fill the sheet from the result of a ping or a connection and open it. `in_room` is false
## when nothing in the garage shows where it stopped.
func show_result(result: Dictionary, in_room: bool = true) -> void:
	_result = result
	var code: String = str(result.get("code", ""))
	var worked: bool = code == "OK"
	var connecting: bool = _is_connection()
	var sent: String = "connection" if connecting else "ping"
	set_title("Connection trace" if connecting else "Ping trace")
	var title: String = str(result.get("title", "%s from %s to %s" % [sent.capitalize(), result.get("from", "?"), result.get("target", "?")]))
	var plain: String = str(result.get("plain", ""))
	_plain.text = plain if plain != "" else title
	if connecting:
		_summary.text = _connection_words()
	else:
		_summary.text = "ping %s" % result.get("target", "?") if plain != "" else ""
	_summary.visible = _summary.text != ""
	_explanation.text = str(result.get("text", ""))
	_explanation.visible = _explanation.text != ""
	# Something that was to be stopped has been stopped. That is good news, and is told like it.
	var meant: String = str(result.get("meant", ""))
	if meant != "":
		_plain.text = meant
		_explanation.visible = false
	# Somebody gets in who shouldn't. What worked for them is no good news, and nobody is told how to help them in.
	var got_in: String = str(result.get("got_in", ""))
	if got_in != "":
		_plain.text = got_in
		_explanation.visible = false
	if worked and plain != "":
		# It worked, and the first sentence said so. What is left to read is the way it took.
		_summary.visible = false
		_explanation.visible = false

	_stopped_at = null
	for child: Node in _hops.get_children():
		_hops.remove_child(child)
		child.queue_free()
	var forward: Array = result.get("forward", []) as Array
	var back: Array = result.get("back", []) as Array
	_hops.add_child(make_heading("The way there"))
	if forward.is_empty():
		_hops.add_child(make_text("The %s never left the sender." % sent, "Small"))
	_add_hops(forward, connecting)
	_hops.add_child(make_heading("The way back"))
	if back.is_empty():
		var why: String = "The reply had nothing to cross." if worked else "No reply was sent, because the %s never got there." % sent
		_hops.add_child(make_text(why, "Small"))
	_add_hops(back, connecting)

	var times: Array = result.get("times_ms", []) as Array
	if worked and not times.is_empty():
		var parts := PackedStringArray()
		for time: Variant in times:
			parts.append("%s ms" % str(time))
		_hops.add_child(make_text("Replies: " + ", ".join(parts), "Mono"))

	_foot = Control.new()
	_hops.add_child(_foot)

	var check_text: String = str(result.get("check", "")) if meant == "" and got_in == "" else ""
	_check.text = check_text
	_check_heading.visible = check_text != ""
	_check.visible = check_text != ""
	# Nothing failed, so there is nothing to mark in the room.
	_show_button.visible = in_room and not worked and meant == "" and str(result.get("fail_device", "")) != ""
	_first_focus = _show_button if _show_button.visible else _close_button
	_scroll.custom_minimum_size.y = HOPS_SHORT
	_scroll.scroll_vertical = 0
	refit()
	# Before the sheet is opened, so the list has its height when the paper is measured.
	_fit_hops()
	open_sheet()
	_show_where_it_stopped()


## The whole way is seen at once when the screen has room for it.
func _fit_hops() -> void:
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
	if is_inside_tree():
		var rest: float = _margin.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
		_scroll.custom_minimum_size.y = clampf(_hops.get_combined_minimum_size().y, HOPS_SHORT, maxf(HOPS_SHORT, size.y - 60.0 - rest))
	while is_inside_tree() and _tween != null and _tween.is_running():
		await get_tree().process_frame
	if is_inside_tree():
		_layout()


## On a long path the hop that stopped can be below the edge. Turn the list to it.
func _show_where_it_stopped() -> void:
	if _stopped_at == null or not is_inside_tree():
		return
	var line: Control = _stopped_at
	for i: int in 4:
		await get_tree().process_frame
	if not is_instance_valid(line) or line != _stopped_at or not line.is_inside_tree():
		return
	_scroll.ensure_control_visible(line)
	await get_tree().process_frame
	if not is_instance_valid(line) or line != _stopped_at or _scroll.scroll_vertical <= 0:
		return
	# The list begins with a whole line, and never with the lower half of one.
	for child: Node in _hops.get_children():
		var top: int = int((child as Control).position.y)
		if top >= _scroll.scroll_vertical:
			_foot.custom_minimum_size.y = maxf(0.0, float(top) + _scroll.size.y - _foot.position.y)
			await get_tree().process_frame
			_scroll.scroll_vertical = top
			return


func _is_connection() -> bool:
	return int(_result.get("port", 0)) > 0


## "Connection to 192.168.1.30, port 22 (SSH)", with TCP or UDP said when it is known.
func _connection_words() -> String:
	var service: String = str(_result.get("service", ""))
	var proto: String = str(_result.get("proto", "")).to_upper()
	var name: String = str(_result.get("name", ""))
	var target: String = str(_result.get("target", "?"))
	var words: String = "Connection to %s, %sport %d" % [name if name != "" else target, proto + " " if proto != "" else "", int(_result["port"])]
	return words + " (%s)" % service if service != "" else words


func _note_id() -> String:
	if not _is_connection():
		return NOTE_ID
	return str(CONNECT_NOTES.get(str(_result.get("code", "")), CONNECT_NOTE))


## The hops of one way. A connection that goes from one side to the other gets a line
## where it does, so a path that begins far away is not read as one in the garage.
func _add_hops(hops: Array, say_side: bool) -> void:
	var crosses: bool = false
	for raw: Variant in hops:
		crosses = crosses or _side(raw as Dictionary) != _side(hops[0] as Dictionary)
	# One that stopped out there is worth saying too.
	var worth_it: bool = say_side and not hops.is_empty() and (crosses or _is_far(hops[0] as Dictionary))
	for i: int in hops.size():
		var hop: Dictionary = hops[i] as Dictionary
		if worth_it and (i == 0 or _side(hop) != _side(hops[i - 1] as Dictionary)):
			_hops.add_child(make_text(_side(hop), "Small"))
		_hops.add_child(_hop_line(hop))


## Where a hop is, as the line over it.
static func _side(hop: Dictionary) -> String:
	if _is_far(hop):
		return "Out on the internet"
	if _place_of.is_empty():
		var places: Dictionary = Sites.read_all()
		for site: String in places:
			for device: Dictionary in (places[site] as Dictionary).get("devices", []) as Array:
				_place_of[str(device["id"])] = str((places[site] as Dictionary)["name"])
		_place_of[""] = "the garage"
	return ("In %s" if str(_place_of.get(str(hop.get("device", "")), "the garage")) == "the garage" else "At %s") % str(_place_of.get(str(hop.get("device", "")), "the garage"))


static func _is_far(hop: Dictionary) -> bool:
	var device: String = str(hop.get("device", ""))
	return device == "isp" or device.begins_with("net:")


func _hop_line(hop: Dictionary) -> Control:
	var ok: bool = bool(hop.get("ok", true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var meant: bool = str(_result.get("meant", "")) != "" or str(_result.get("got_in", "")) != ""
	var ink: Color = Paper.MARKER_BLACK if ok or meant else Paper.FAULT_RED
	var mark: Control = Icon.new("tick" if ok else "cross", ink, 22.0)
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(mark)

	var word := Label.new()
	word.text = "ok" if ok else "stopped"
	word.custom_minimum_size.x = 76.0
	word.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if not ok and not meant:
		word.theme_type_variation = "Problem"
	row.add_child(word)

	var where := Label.new()
	var device_name: String = str(hop.get("name", hop.get("device", "?")))
	# Machines on the server and hosts on the internet have no socket to point at.
	var device: String = str(hop.get("device", ""))
	# A way through the wall has its socket's number in the words beside it. What its two ends are called there is
	# printed on nothing.
	var has_sockets: bool = not _is_far(hop) and not device.begins_with("vm") and str(hop.get("key", "")) != "wall"
	var port_in: String = str(hop.get("in", "")) if has_sockets else ""
	var port_out: String = str(hop.get("out", "")) if has_sockets else ""
	var ports := PackedStringArray()
	if port_in != "":
		ports.append("in at " + _port_words(port_in, device))
	if port_out != "":
		ports.append("out at " + _port_words(port_out, device))
	where.text = device_name if ports.is_empty() else "%s, %s" % [device_name, ", ".join(ports)]
	where.custom_minimum_size.x = 350.0
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	where.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(where)

	var what: Label = make_text(str(hop.get("what", "")), "" if ok or meant else "Problem")
	what.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(what)
	if ok:
		return row
	# The hop where it stopped stands in its own box with a heavy red edge on the left,
	# so it is found at a glance, by shape as well as colour.
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Paper.flat(Paper.PAPER_LIGHT, ink, Vector4i(7, 2, 2, 2), 16.0, 7.0))
	box.add_child(row)
	_stopped_at = box
	return box


func _on_show_pressed() -> void:
	var result: Dictionary = _result
	close_sheet()
	show_in_room.emit(result)


## The name printed next to the socket, not the name the engine uses.
func _port_words(port_name: String, device: String) -> String:
	if port_name.is_valid_int():
		return "port " + port_name
	if port_name.begins_with("eth") and port_name.length() == 4:
		return "ETH " + port_name.substr(3) if device == "router" else "its network port"
	if port_name == "wan":
		return "INTERNET"
	if port_name.begins_with("lan") and port_name.substr(3).is_valid_int():
		return "LAN " + port_name.substr(3)
	if port_name == "lan":
		return "its network port"
	return port_name
