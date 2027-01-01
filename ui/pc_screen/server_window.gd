extends Control
## What the Server window holds: an address field, and once the server has answered, the
## server's own page. Two bars for memory and disk, the machines, and on the right the
## chosen machine, the form for a new one or a changed one, or the question before one is
## deleted.
##
## It asks through signals and shows what it is told. The words, the sizes' steps and the
## systems come from data/server.json.

signal connect_requested(ip: String)
## The same from a window that has a field for the port.
signal connect_to_requested(ip: String, port: int)
signal create_requested(spec: Dictionary)
signal change_requested(id: String, spec: Dictionary)
signal power_requested(id: String, on: bool)
signal delete_requested(id: String)
signal why_requested
signal note_requested(note_id: String)
## What one of the lamps is to ask for: {"id", "from", "to", "ask", "port", "label"}, with "to" empty to free it.
signal watch_requested(spec: Dictionary)

const Filter := preload("res://ui/address_filter.gd")
const Paper := preload("res://ui/paper_theme.gd")
const Loose := preload("res://ui/sheets/loose_sheet.gd")
const WatchWindow := preload("res://ui/pc_screen/watch_window.gd")
const DATA_PATH := "res://data/server.json"

const INK := Color("1b1a18")
const QUIET := Color("55524a")
const BAD := Color("a32a1c")
const GOOD := Color("17481f")
const PAGE := Color("fbfaf6")
const FRAME := Color("d6d2c8")
const FRAME_DARK := Color("6f6b62")
const FRAME_LIGHT := Color("f4f1ea")
const SELECTED := Color("2f5fa3")
const BERGFORS := Color("3d4a45")     ## the maker's own grey-green

const TOP := 56.0                     ## where the page starts under the address row
const LIST_WIDTH := 648.0
const ROW_HEIGHT := 36.0
const SYSTEM_HIGH := 38.0              ## a system in the form: its name, and what it is for under it
const SYSTEM_AT := 32.0
const SYSTEM_LETTERS := 15
const COLUMNS: Array = [["col_name", 226.0], ["col_state", 104.0], ["col_memory", 92.0], ["col_disk", 70.0], ["col_address", 150.0]]
## The same width with a column for whose machine it is.
const COLUMNS_FOR: Array = [["col_name", 168.0], ["col_for", 92.0], ["col_state", 100.0], ["col_memory", 84.0], ["col_disk", 62.0], ["col_address", 136.0]]
const ANSWER_TIME := 0.5              ## seconds before the answer to Connect is shown
const SPEC_FIELDS: PackedStringArray = ["name", "system", "memory", "disk", "ip", "mask", "gateway", "vlan", "nic"]
const ADDRESS_FIELDS: PackedStringArray = ["ip", "mask", "gateway"]
## The number of the VLAN a machine's frames are tagged with. It has a field only when the
## window is told that the network has VLANs.
const TAG_WORDS: Dictionary = {"vlan": "VLAN tag", "vlan_none": "none"}
## What Copy says. It is the settings that are copied, never what is on the disk.
const COPY_WORDS: Dictionary = {"copy": "Copy", "copy_about": "Start a new machine with the same settings. What is on the disk is not copied.",
	"form_copy": "New machine, set up like {name}", "copy_less": "{name} has {had}. Only {free} is free, so this one gets no more than that."}
## In place of "Type the server's address above" when it already stands there.
const KNOWN_WORDS: Dictionary = {"start_known": "The server has a page of its own, and new machines are made there. Press Connect to open it.\n\nThe address above is the one from last time. If the server has been given a new one since then, you can read it on the pull-out screen of the server."}
## What is only said once there is a second server, or something to watch with.
const TWO_WORDS: Dictionary = {"tab_machines": "Machines", "tab_watch": "Watch", "brand_watch": "The start lamp in our office", "nic": "Network port", "nic_eth0": "Port 1", "nic_eth1": "Port 2", "through": "Through {port}",
	"no_second_ip": "The page of {name} has no address yet. Leave the PC, click {name} on the floor, and give it one on its own screen.",
	"second_ready": "The page of {name} has an address now. It stands above. Press Connect to open it.",
	"second_here": "Type the address and the port that lead to {name} from here, and press Connect. It needs a way in of its own through the router in the garage.",
	"second_gone": "{name} is not here any more.", "note_two": "Reality note: two ports", "note_watch": "Reality note: watching"}
const FIRST := NetworkSim.SERVER
const SECOND := Hosting.SECOND
const TABS_AT := 420.0
const TAB_TOP := 12.0
const TAB_HEIGHT := 36.0
const TAB_DROP := 5.0                 ## how much lower the tab stands that is not chosen
const WHICH_AT := 684.0               ## the choice between the two servers
const SERVER_PORT := 443               ## where the server's own page answers
const DOUBLE_CLICK := 450             ## ms: a second click this soon is the same one

var connected: bool = false

var _pc: Control                      ## the PC's screen, for its fonts and its controls
var _data: Dictionary = {}
var _words: Dictionary = {}
var _systems: Array = []
var _memory_step: int = 64
var _memory_least: int = 64
var _disk_step: int = 1
var _disk_least: int = 2
var _name_most: int = 20
var _device: Dictionary = {}
var _all: Dictionary = {FIRST: {}, SECOND: {}}  ## both servers as they are now. _device is the one whose page this is
var _at: String = FIRST               ## which of them that is, or the one that was chosen and has no page to show yet
var _waits_for_ip: bool = false       ## the one that was chosen has no address, and the window says so
var _which: Picker
var _tabs: Dictionary[String, Button] = {}
var _watch: WatchWindow
var _watch_on: bool = false           ## there are lamps to choose for
var _on_watch: bool = false           ## that page is the one on show
var _watches: Array = []
var _nic: String = Hosting.PORT       ## the port of the new server that the machine in the open form hangs on
var _connected_ip: String = ""
var _address_used: bool = false       ## something has stood in the address field since the PC was started
var _asking: bool = false
var _ask_number: int = 0
var _customers: Array = []            ## [{"id", "name"}], everyone who has written
var _customer: String = ""            ## whose machine the open form is for
var _for: Picker
var _heads: ColorRect
var _port_on: bool = false            ## the window has a field for the port, and says which PC it is on
var _port: LineEdit
var _port_caption: Label
var _door: Dictionary = {}            ## the way in that has worked from a PC somewhere else
var _by_other_address: bool = false   ## connected through another address than the server's own
var _tags_on: bool = false            ## whether a machine can have a VLAN tag
var _warned_of: String = ""           ## the address in the form that the player has been told is in use
var _asked: String = ""               ## what the host was asked last: "new", "change", "power", "delete"

var _address: LineEdit
var _connect: Button
var _state_line: Label
var _outside: Panel                   ## the page while there is no server on it
var _outside_head: Label
var _outside_text: Label
var _why: Button
var _page: Panel
var _brand: Label
var _brand_line: Label              ## what the page under the name is about
var _bars: Dictionary[String, SizeBar] = {}
var _tools: HBoxContainer
var _tool_power: Button
var _tool_change: Button
var _tool_copy: Button
var _power_at: int = -DOUBLE_CLICK    ## when Start or Stop was last pressed
var _tool_delete: Button
var _list: Panel
var _list_scroll: ScrollContainer
var _rows: VBoxContainer
var _none_yet: Label
var _message: Label
var _side: Panel
var _side_box: VBoxContainer

var _chosen: String = ""
var _side_mode: String = "look"       ## "look", "new", "change" or "delete"
var _like: Dictionary = {}            ## the machine a new one is set up like, {} for none
var _wished: Dictionary[String, int] = {}  ## its sizes, until the player sets another
var _edits: Dictionary[String, LineEdit] = {}
var _captions: Dictionary[String, Label] = {}
var _errors: Dictionary[String, Label] = {}
var _sliders: Dictionary[String, HSlider] = {}
var _slider_values: Dictionary[String, Label] = {}
var _slider_limits: Dictionary[String, Label] = {}
var _slider_steps: Dictionary[String, Array] = {}
var _system: String = ""
var _system_rows: Dictionary[String, Button] = {}
var _locked: Label
var _send: Button


func setup(pc: Control) -> void:
	_pc = pc
	mouse_filter = Control.MOUSE_FILTER_PASS
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		use_data(parsed as Dictionary if parsed is Dictionary else {})
	_build()


## `data` is the parsed data/server.json.
func use_data(data: Dictionary) -> void:
	_data = data
	_words = (data.get("words", {}) as Dictionary).merged(TAG_WORDS).merged(COPY_WORDS).merged(KNOWN_WORDS).merged(TWO_WORDS)
	_systems = data.get("systems", []) as Array
	var memory: Dictionary = data.get("memory", {}) as Dictionary
	var disk: Dictionary = data.get("disk", {}) as Dictionary
	_memory_step = maxi(int(memory.get("step", 64)), 1)
	_memory_least = int(memory.get("least", 64))
	_disk_step = maxi(int(disk.get("step", 1)), 1)
	_disk_least = int(disk.get("least", 2))
	_name_most = int(data.get("machine_name_max", 20))


# ---------------------------------------------------------------------------
# What it is told

## The server as it is now. Nothing of it is shown before the page has been fetched.
func show_server(device: Dictionary) -> void:
	_all[FIRST] = device.duplicate(true)
	if _at != FIRST:
		return
	_show_device()


## The second one, or {} while there is none.
func show_second(device: Dictionary) -> void:
	var had: Dictionary = _all[SECOND]
	_all[SECOND] = device.duplicate(true)
	if str(had.get("name", "")) != str(device.get("name", "")):
		_show_which()
	if device.is_empty() and _at == SECOND:
		_lose(_w("second_gone", {"name": str(had.get("name", ""))}))
	elif _at == SECOND:
		_show_device()


## What the lamps in the office ask for. The page is there while `on` is true.
func show_watches(on: bool, watches: Array) -> void:
	_watches = watches.duplicate(true)
	_watch_on = on
	_show_tab(_on_watch and on)
	_fill_watch()


## The host's answer to what was asked for one lamp.
func show_watch_result(id: int, reply: Dictionary) -> void:
	_watch.show_result(id, reply)


func _show_device() -> void:
	_device = _all[_at]
	if not connected:
		if _waits_for_ip:
			_fill_new_address()
		else:
			_fill_known_address()
		return
	if not bool(_device.get("power", true)):
		_lose(_w("lost_off"))
		return
	var ip: String = _page_ip()
	if ip != "" and ip != _connected_ip and not _by_other_address:
		_lose(_w("lost_moved", {"old": _connected_ip}))
		return
	_refresh()


## It said that there was no address. It has been given one since, on the server's own screen.
func _fill_new_address() -> void:
	var ip: String = _address_of(_at)
	if ip == "" or _asking:
		return
	_waits_for_ip = false
	if _address.text == "":
		_address.text = ip
		_show_outside(_w("start_head"), _w("second_ready", {"name": _name_of(_at)}), false)


## After a saved game has been loaded the field holds the address the player connected to.
## What has been typed since, also nothing at all, is left alone.
func _fill_known_address() -> void:
	if _address_used or _address.text != "":
		return
	var known: String = _known_address()
	if known == "":
		return
	_address_used = true
	_address.text = known
	if _port_on:
		_port.text = str(int(_door["port"]))
	_show_outside(_w("start_head"), _w("start_known"), false)


## Machines can only be made from the server's page, so with one on it the player has been
## connected. The machines that are not on a VLAN of their own share the server's network. When
## none of them does, the server has been moved and nobody has connected since to move them
## along: then it is the same number on the network they are still on. "" when it cannot be told.
## From a PC somewhere else that number leads nowhere: there it is the way in that has worked.
func _known_address() -> String:
	if _port_on:
		return str(_door.get("address", ""))
	var port: Dictionary = (_device.get("ports", {}) as Dictionary).get(_page_port(), _device) as Dictionary
	var ip: int = Ip.parse(str(port.get("ip", "")))
	var machines: Array = _device.get("machines", []) as Array
	if machines.is_empty() or ip < 0:
		return ""
	var taken: Array[int] = []
	var left: Dictionary = {}
	for raw: Variant in machines:
		var machine: Dictionary = raw as Dictionary
		var at: int = Ip.parse(str(machine.get("ip", "")))
		var mask: int = Ip.parse(str(machine.get("mask", "")))
		if at < 0 or mask < 0:
			continue
		taken.append_array([at, Ip.parse(str(machine.get("gateway", "")))])
		if int(machine.get("vlan", 0)) > 0:
			continue
		if Ip.same_network(ip, at, mask):
			return Ip.to_text(ip)
		left = {"ip": at, "mask": mask}
	if left.is_empty():
		return Ip.to_text(ip)
	var network: int = Ip.network_of(int(left["ip"]), int(left["mask"]))
	var last: int = Ip.broadcast_of(int(left["ip"]), int(left["mask"]))
	var before: int = network | (ip & (last ^ network))
	return "" if before == network or before == last or taken.has(before) else Ip.to_text(before)


## Whoever a machine can be made for: the customers who have written, and from the evening of the copies the clinic. It never writes as they do,
## so the game adds it here. `firm` is the host's state of the firm.
static func owners(customers: Array, firm: Dictionary) -> Array:
	var out: Array = customers.duplicate()
	var stage: int = Care.STAGES.find(str((firm.get("care", {}) as Dictionary).get("stage", "")))
	if stage >= Care.STAGES.find(Care.COPY):
		out.append({"id": OutWork.CLINIC, "name": str(OutWork.read_file("res://data/server.json")["words"]["clinic"])})
	var shop: Dictionary = (firm.get("spring", {}) as Dictionary).get("shop_day", {})
	if bool(shop.get("is_today", false)):
		for owner_id: String in ShopDay.OWNERS:
			out.append({"id": owner_id, "name": str(ShopDay.words("owners_long")[owner_id])})
	return out


## Who a machine can be for: [{"id", "name"}] in the order they came. With nobody on the
## list nothing in the window says whose a machine is.
func set_customers(customers: Array) -> void:
	if customers == _customers:
		return
	var had_any: bool = not _customers.is_empty()
	_customers = customers.duplicate(true)
	_fill_heads()
	if not connected:
		return
	var form: bool = _side_mode == "new" or _side_mode == "change"
	if form and had_any and not _customers.is_empty():
		_for.set_choices(_choices(), _customer)
	elif form:
		_fill_side_again()
	_refresh()


## What the network can do: {"vlan": true} gives every machine a field for a VLAN tag, and the
## spec it asks for a "vlan", 0 for none. {"port": true} adds a field for the port, for a PC that is somewhere
## else than the server, and "door" is the way in that has worked from there. A key that is left out stays as it was.
func set_features(features: Dictionary) -> void:
	var shown: String = _outside_text.text if _outside_text != null else ""
	var before: Array = ["start", "start_known"].filter(func(key: String) -> bool: return shown == _w(key))
	_port_on = bool(features.get("port", _port_on))
	_door = features.get("door", _door) as Dictionary
	if shown != "" and not before.is_empty():
		_outside_text.text = _w(str(before[0]))
	_place_port()
	var tags: bool = bool(features.get("vlan", _tags_on))
	if tags == _tags_on:
		return
	_tags_on = tags
	if not connected:
		return
	if _side_mode == "new" or _side_mode == "change":
		_fill_side_again()
	_refresh()


## The open form gets another line without losing what was typed.
func _fill_side_again() -> void:
	var typed: Dictionary = {}
	for key: String in _edits:
		typed[key] = _edits[key].text
	var sizes: Dictionary = {}
	for key: String in _sliders:
		if not _wished.has(key):
			sizes[key] = _sliders[key].value
	_fill_side()
	for key: String in typed:
		if _edits.has(key):
			_edits[key].text = typed[key]
	for key: String in sizes:
		_sliders[key].value = sizes[key]


## The answer to Connect: a result with a code, bare or as {"connect": result}. A refused
## command has a text.
func show_connect(result: Dictionary) -> void:
	var answer: Dictionary = result.get("connect", result) as Dictionary
	_ask_number += 1
	var mine: int = _ask_number
	if is_inside_tree():
		await get_tree().create_timer(ANSWER_TIME).timeout
		if mine != _ask_number:
			return
	_stop_asking()
	if str(answer.get("code", "")) != "OK":
		_no_answer(answer)
		return
	connected = true
	_connected_ip = _address.text
	# What answered says which of them it is. The number may have been typed.
	var way: Array = answer.get("forward", []) as Array
	_at = SECOND if not way.is_empty() and str((way[-1] as Dictionary).get("device", "")) == SECOND and not (_all[SECOND] as Dictionary).is_empty() else FIRST
	_device = _all[_at]
	_show_which()
	_by_other_address = _port_on and _connected_ip != _page_ip()
	_say_state(_w("connected", {"ip": _connected_ip}))
	_say("", false)
	_side_mode = "look"
	_refresh()
	_outside.visible = false
	_page.visible = true
	_address.release_focus()


## The host's answer to a change: {"ok", "code", "text", "field"}, with "machine_id" for a
## new machine and "connect" when the server could not be reached.
func show_result(reply: Dictionary) -> void:
	if reply.has("connect") and str((reply["connect"] as Dictionary).get("code", "")) != "OK":
		_stop_asking()
		_no_answer(reply["connect"] as Dictionary)
		return
	var text: String = str(reply.get("text", ""))
	if bool(reply.get("ok", false)):
		if reply.has("machine_id"):
			_chosen = str(reply["machine_id"])
		# Stopping a machine while its form is open is how its sizes come free. The form stays.
		if not _asked in ["started", "stopped"]:
			_side_mode = "look"
		_say(text if text != "" else _w("done_" + _asked), false)
		_refresh()
		return
	_clear_errors()
	var field: String = str(reply.get("field", ""))
	if str(reply.get("code", "")) == "ADDRESS_TAKEN":
		_warned_of = _edits["ip"].text.strip_edges()
	if (_side_mode == "new" or _side_mode == "change") and _set_error(field, text):
		_say("", false)
		if _edits.has(field):
			_edits[field].grab_focus()
	else:
		_say(text, true)


## Where the cursor belongs when this window is brought forward.
func focus_first() -> void:
	if connected and _on_watch:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		return
	if not connected:
		_address.grab_focus()
		_address.caret_column = _address.text.length()
		return
	for key: String in ["name", "ip"]:
		if _edits.has(key):
			_edits[key].grab_focus()
			return
	if focused != null:
		focused.release_focus()


# ---------------------------------------------------------------------------
# Connecting

func _on_connect() -> void:
	if _asking:
		return
	var ip: String = _address.text.strip_edges()
	if ip == "" and _at == SECOND and not connected:
		_on_which(SECOND)  # the new one is still the one that is meant
		return
	if ip == "":
		_drop_page()
		_show_outside(_w("start_head"), _w("address_empty"), false)
		_address.grab_focus()
		return
	_asking = true
	_address.editable = false
	_say_state(_w("asking", {"ip": ip}))
	if _port_on:
		_port.editable = false
		connect_to_requested.emit(ip, _port.text.to_int())
	else:
		connect_requested.emit(ip)


func _stop_asking() -> void:
	_asking = false
	_address.editable = true
	_port.editable = true
	_say_state("")


func _no_answer(answer: Dictionary) -> void:
	_drop_page()
	var why: String = str(answer.get("title", ""))
	var text: String = str(answer.get("text", ""))
	if why != "" and text != "":
		why += "\n\n" + text
	elif why == "":
		why = text
	var ip: String = _address.text if _address.text != "" else _connected_ip
	_mean(ip.strip_edges())
	# A command that was refused went nowhere, so there is no way to show.
	_show_outside(_w("no_page", {"ip": ip}), why, answer.has("code") and not answer.has("ok"))


## The page was there and is not any more.
func _lose(text: String) -> void:
	_drop_page()
	_show_outside(_w("lost_head"), text, false)


## The PC it runs on was switched off: connected to nothing, and no form left open.
func forget() -> void:
	_stop_asking()
	_drop_page()
	_outside_head.text = ""
	_outside_text.text = ""
	_state_line.text = ""
	_why.visible = false
	_refresh()


## The one that was chosen stays chosen, also when it does not answer, for as long as it is there.
func _drop_page() -> void:
	connected = false
	_waits_for_ip = false
	if (_all[_at] as Dictionary).is_empty():
		_at = FIRST
	_device = _all[_at]
	_show_which()
	_side_mode = "look"
	_say_state("")
	_say("", false)
	_clear_side()


## Beside Connect. Where there are several PCs in several places, it starts with the one the player sits at.
func _say_state(text: String) -> void:
	var from: String = str(Loose.page_words("server_window")["from"]).format({"pc": str(_pc.get("host_name"))}) if _port_on else ""
	_state_line.text = (from + "   " + text).strip_edges()


func _place_port() -> void:
	if _port == null:
		return
	_port.visible = _port_on
	_port_caption.visible = _port_on
	_address.size.x = 196.0 if _port_on else 240.0
	_connect.position.x = 548.0 if _port_on else 456.0
	_state_line.position.x = 712.0 if _port_on else 624.0
	_say_state(_w("connected", {"ip": _connected_ip}) if connected else "")


func _show_outside(head: String, text: String, traced: bool) -> void:
	_page.visible = false
	_outside.visible = true
	_outside_head.text = head
	_outside_text.text = text
	_why.visible = traced


# ---------------------------------------------------------------------------
# Two servers, and the page for the lamps

## The port of the server that its own page is on. The old one has only the one.
func _page_port() -> String:
	return str(_device.get("page_port", Hosting.PORT))


func _page_ip() -> String:
	return str(((_device.get("ports", {}) as Dictionary).get(_page_port(), {}) as Dictionary).get("ip", _connected_ip))


## The address of the page of one of them, or "".
func _address_of(id: String) -> String:
	var server: Dictionary = _all[id]
	return str(((server.get("ports", {}) as Dictionary).get(str(server.get("page_port", Hosting.PORT)), {}) as Dictionary).get("ip", ""))


func _name_of(id: String) -> String:
	return str((_all[id] as Dictionary).get("name", ""))


func _servers() -> Array:
	var out: Array = []
	for id: String in _all:
		if not (_all[id] as Dictionary).is_empty():
			out.append({"id": id, "name": _name_of(id)})
	return out


func _show_which() -> void:
	if _which == null:
		return
	_which.visible = not (_all[SECOND] as Dictionary).is_empty()
	_which.set_choices(_servers(), _at)


## Nobody answered at `ip`. When it is the address of the other one, that one was meant, whatever was chosen before.
func _mean(ip: String) -> void:
	if _port_on or ip == "" or ip == _address_of(_at):
		return
	for id: String in _all:
		if _address_of(id) == ip:
			_at = id
			_device = _all[id]
			_show_which()
			return


## The page of the other one is somewhere else on the network, so this is Connect with another number.
func _on_which(id: String) -> void:
	if _asking or (id == _at and connected):
		_show_which()
		return
	var ip: String = _address_of(id)
	if _port_on:
		# From another place its own number leads nowhere. The way in that has worked is known for the old one only.
		ip = str(_door.get("address", "")) if id == FIRST else ""
		if id == FIRST and _door.has("port"):
			_port.text = str(int(_door["port"]))
	# Chosen before anybody has answered: the list, the address and what is said below are about the same one.
	_drop_page()
	_at = id
	_device = _all[id]
	_show_which()
	if ip == "":
		_waits_for_ip = id == SECOND and not _port_on
		_address_used = true  # or the other one's address is filled in again
		_address.text = ""
		_show_outside(_w("start_head"), _w("start") if id == FIRST else _w("second_here" if _port_on else "no_second_ip", {"name": _name_of(id)}), false)
		_address.grab_focus()
		return
	_address_used = true
	_address.text = ip
	_show_outside("", "", false)  # the old page is gone while the new one is asked for
	_on_connect()


func _show_tab(watch: bool) -> void:
	_on_watch = watch
	if _watch == null:
		return
	for key: String in _tabs:
		_tabs[key].visible = _watch_on
		var chosen: bool = (key == "watch") == _on_watch
		_dress_tab(_tabs[key], chosen)
	for part: Control in [_tools, _list, _message, _side, _bars["memory"], _bars["disk"]]:
		part.visible = not _on_watch
	_watch.visible = _on_watch
	_brand_line.text = _w("brand_watch" if _on_watch else "brand_line")
	(_page.get_node("SpaceNote") as Button).text = _w("note_watch" if _on_watch else "note")


## The chosen one is white, in bold, and stands up with a blue edge along the top. The other one lies lower and is a button like the others in
## the window, in the same black: it is the way to the other page, and nothing about it is switched off.
func _dress_tab(tab: Button, chosen: bool) -> void:
	var face: StyleBoxFlat = _pc.call("_sunken", Color.WHITE, INK) if chosen else _pc.call("_raised", FRAME)
	if chosen:
		face.border_width_top = 0
	var over: StyleBoxFlat = face.duplicate() as StyleBoxFlat
	if not chosen:
		over.bg_color = FRAME_LIGHT
	for state: String in ["normal", "pressed"]:
		tab.add_theme_stylebox_override(state, face)
	tab.add_theme_stylebox_override("hover", over)
	tab.add_theme_font_override("font", _pc.get("_ui_bold" if chosen else "_ui_font") as Font)
	for colour: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		tab.add_theme_color_override(colour, INK)
	var drop: float = 0.0 if chosen else TAB_DROP
	tab.custom_minimum_size.y = TAB_HEIGHT - drop
	tab.position.y = TAB_TOP + drop
	tab.size.y = TAB_HEIGHT - drop
	(tab.get_node("Edge") as ColorRect).visible = chosen


func _fill_watch() -> void:
	if _watch != null:
		_watch.show_watches(_watches, _servers(), _at)


func new_picker() -> Picker:
	var picker := Picker.new()
	picker.setup(_pc.get("_ui_font") as Font, self)
	picker.pressed.connect(_clicked)
	return picker


func _nic_name(nic: String) -> String:
	return _w("nic_" + nic)


# ---------------------------------------------------------------------------
# Building

func _build() -> void:
	add_child(_label("address", 20, INK, Vector2(12, 11)))
	var scheme: Label = _label("scheme", 20, QUIET, Vector2(100, 16))
	scheme.add_theme_font_override("font", _pc.get("_mono_font") as Font)
	add_child(scheme)
	_address = _edit(22)
	_address.position = Vector2(204, 7)
	_address.size = Vector2(240, 38)
	Filter.attach(_address)
	_address.text_changed.connect(func(_text: String) -> void: _address_used = true)
	_address.text_submitted.connect(func(_text: String) -> void: _on_connect())
	add_child(_address)
	_connect = _button(_w("connect"), Vector2(150, 38))
	_connect.position = Vector2(456, 7)
	_connect.pressed.connect(_on_connect)
	add_child(_connect)
	_state_line = _label("", 18, QUIET, Vector2(624, 13))
	add_child(_state_line)
	_port_caption = _label("", 20, INK, Vector2(412, 11))
	_port_caption.text = str(Loose.page_words("server_window")["port"])
	add_child(_port_caption)
	_port = _edit(22)
	_port.position = Vector2(456, 7)
	_port.size = Vector2(80, 38)
	_port.max_length = 5
	_port.text = str(SERVER_PORT)
	_port.text_changed.connect(func(text: String) -> void:
		var caret: int = _port.caret_column
		var digits: String = ""
		for letter: String in text:
			digits += letter if letter >= "0" and letter <= "9" else ""
		if digits != text:
			_port.text = digits
			_port.caret_column = caret - 1)
	_port.text_submitted.connect(func(_text: String) -> void: _on_connect())
	add_child(_port)
	_place_port()

	_outside = _panel(PAGE)
	add_child(_outside)
	_outside_head = _label("", 26, INK, Vector2(48, 60))
	_outside_head.add_theme_font_override("font", _pc.get("_ui_bold") as Font)
	_outside.add_child(_outside_head)
	_outside_text = _label("", 21, INK, Vector2(48, 112))
	_outside_text.size = Vector2(760, 220)
	_outside_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outside_text.add_theme_constant_override("line_spacing", 6)
	_outside.add_child(_outside_text)
	_why = _button(_w("why"), Vector2(290, 42))
	_why.position = Vector2(48, 350)
	_why.pressed.connect(func() -> void: why_requested.emit())
	_outside.add_child(_why)

	_page = _panel(PAGE)
	add_child(_page)
	var mark := BrandMark.new()
	mark.position = Vector2(16, 12)
	_page.add_child(mark)
	_brand = _label("", 24, BERGFORS, Vector2(70, 9))
	_brand.add_theme_font_override("font", _pc.get("_ui_bold") as Font)
	_page.add_child(_brand)
	_brand_line = _label("brand_line", 17, QUIET, Vector2(70, 39))
	_brand_line.name = "BrandLine"
	_page.add_child(_brand_line)
	for key: String in ["memory", "disk"]:
		var bar := SizeBar.new()
		bar.font = _pc.get("_ui_font") as Font
		bar.bold = _pc.get("_ui_bold") as Font
		bar.words = _words
		bar.kind = key
		_page.add_child(bar)
		_bars[key] = bar
	var note: Button = _button(_w("note"), Vector2(300, 32))
	note.add_theme_font_size_override("font_size", 18)
	note.name = "SpaceNote"
	note.pressed.connect(func() -> void: note_requested.emit("watching" if _on_watch else "server_space"))
	_page.add_child(note)
	for made: Array in [["machines", TABS_AT, 132.0], ["watch", TABS_AT + 138.0, 110.0]]:
		var tab: Button = _button(_w("tab_" + str(made[0])), Vector2(float(made[2]), TAB_HEIGHT))
		tab.name = "Tab" + str(made[0]).capitalize()
		tab.position = Vector2(float(made[1]), TAB_TOP)
		var edge := ColorRect.new()
		edge.name = "Edge"
		edge.color = SELECTED
		edge.size = Vector2(float(made[2]), 4)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_child(edge)
		tab.pressed.connect(_show_tab.bind(str(made[0]) == "watch"))
		_page.add_child(tab)
		_tabs[str(made[0])] = tab

	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 8)
	_page.add_child(_tools)
	var make: Button = _button(_w("new"), Vector2(166, 40))
	make.pressed.connect(_on_new)
	_tools.add_child(make)
	_tool_power = _button("", Vector2(104, 40))
	_tool_power.pressed.connect(_on_power)
	_tools.add_child(_tool_power)
	_tool_change = _button(_w("change"), Vector2(114, 40))
	_tool_change.pressed.connect(_on_change)
	_tools.add_child(_tool_change)
	_tool_copy = _button(_w("copy"), Vector2(100, 40))
	_tool_copy.tooltip_text = _w("copy_about")
	_tool_copy.pressed.connect(_on_copy)
	_tools.add_child(_tool_copy)
	_tool_delete = _button(_w("delete"), Vector2(104, 40))
	_tool_delete.pressed.connect(_on_delete)
	_tools.add_child(_tool_delete)

	_list = _panel(Color.WHITE)
	_page.add_child(_list)
	var heads := ColorRect.new()
	heads.color = FRAME
	heads.position = Vector2(2, 2)
	heads.size = Vector2(LIST_WIDTH - 4.0, 28)
	heads.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(heads)
	_heads = heads
	_fill_heads()
	_list_scroll = ScrollContainer.new()
	_list_scroll.position = Vector2(2, 31)
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pc.call("_style_scroll_bar", _list_scroll.get_v_scroll_bar())
	_list.add_child(_list_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 0)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.add_child(_rows)
	_none_yet = _label("none_yet", 20, QUIET, Vector2(22, 50))
	_none_yet.size = Vector2(LIST_WIDTH - 60.0, 80)
	_none_yet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(_none_yet)
	_message = _label("", 19, INK, Vector2.ZERO)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_page.add_child(_message)

	_side = _panel(FRAME_LIGHT)
	_page.add_child(_side)
	_side_box = VBoxContainer.new()
	_side_box.position = Vector2(18, 12)
	_side_box.add_theme_constant_override("separation", 5)
	_side.add_child(_side_box)
	_watch = WatchWindow.new()
	_page.add_child(_watch)
	_watch.setup(self)
	_watch.watch_requested.connect(func(spec: Dictionary) -> void: watch_requested.emit(spec))
	_which = new_picker()
	_which.name = "Which"
	_which.picked.connect(_on_which)
	add_child(_which)
	_show_which()
	_show_tab(false)
	_show_outside(_w("start_head"), _w("start"), false)


func _columns() -> Array:
	return COLUMNS if _customers.is_empty() else COLUMNS_FOR


func _fill_heads() -> void:
	if _heads == null:
		return
	for child: Node in _heads.get_children():
		_heads.remove_child(child)
		child.queue_free()
	var x: float = 8.0
	for column: Array in _columns():
		_heads.add_child(_label(str(column[0]), 17, INK, Vector2(x, 3)))
		x += float(column[1])


## Give everything its place in a window of this size.
func place(room: Vector2) -> void:
	size = room
	var page := Rect2(0, TOP, room.x, room.y - TOP)
	for panel: Panel in [_outside, _page]:
		panel.position = page.position
		panel.size = page.size
	_state_line.size.x = room.x - _state_line.position.x - 10.0
	var bar_width: float = (page.size.x - 16.0 * 3.0) / 2.0
	_bars["memory"].position = Vector2(16, 72)
	_bars["disk"].position = Vector2(32.0 + bar_width, 72)
	for bar: SizeBar in _bars.values():
		bar.size = Vector2(bar_width, 68)
	(_page.get_node("SpaceNote") as Control).position = Vector2(page.size.x - 316.0, 14)
	var top: float = 158.0
	_tools.position = Vector2(16, top)
	var list_top: float = top + 48.0
	_message.position = Vector2(18, page.size.y - 68.0)
	_message.size = Vector2(LIST_WIDTH - 4.0, 60)
	_list.position = Vector2(16, list_top)
	_list.size = Vector2(LIST_WIDTH, page.size.y - 74.0 - list_top)
	_list_scroll.size = Vector2(LIST_WIDTH - 4.0, _list.size.y - 33.0)
	_side.position = Vector2(LIST_WIDTH + 32.0, top)
	_side.size = Vector2(page.size.x - LIST_WIDTH - 48.0, page.size.y - top - 14.0)
	_side_box.size = _side.size - Vector2(36, 24)
	_which.position = Vector2(WHICH_AT, TOP + 12.0)
	_which.size = Vector2(page.size.x - 316.0 - WHICH_AT - 8.0, 36)
	_watch.place(Rect2(0, 66, page.size.x, page.size.y - 66.0))


# ---------------------------------------------------------------------------
# The page

func _refresh() -> void:
	_brand.text = str(_device.get("name", ""))
	var machines: Array = _machines()
	if _chosen != "" and _machine(_chosen).is_empty():
		_chosen = ""
		if _side_mode == "change" or _side_mode == "delete":
			_side_mode = "look"
	if _chosen == "" and not machines.is_empty() and _side_mode == "look":
		_chosen = str((machines[0] as Dictionary).get("id", ""))
	_fill_rows()
	var one: Dictionary = _machine(_chosen)
	for tool: Button in [_tool_power, _tool_change, _tool_copy, _tool_delete]:
		tool.visible = not one.is_empty() and _side_mode != "new"
	_tool_power.text = _w("stop") if bool(one.get("on", false)) else _w("start_machine")
	# What has been typed in an open form stays when the server changes behind it.
	if (_side_mode == "new" or _side_mode == "change") and _send != null:
		_set_limits()
	else:
		_fill_side()
	_fill_bars()
	_fill_watch()


func _fill_rows() -> void:
	var scrolled: int = _list_scroll.scroll_vertical
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var machines: Array = _machines()
	_none_yet.visible = machines.is_empty()
	for entry: Variant in machines:
		var machine: Dictionary = entry as Dictionary
		var id: String = str(machine.get("id", ""))
		var chosen: bool = id == _chosen and _side_mode != "new"
		var on: bool = bool(machine.get("on", false))
		var row := Button.new()
		row.custom_minimum_size = Vector2(LIST_WIDTH - 26.0, ROW_HEIGHT)
		row.focus_mode = Control.FOCUS_NONE
		row.set_meta("machine", id)
		row.tooltip_text = str(machine.get("name", ""))
		for state: String in ["normal", "pressed", "hover"]:
			var fill := StyleBoxFlat.new()
			fill.bg_color = SELECTED if chosen else (FRAME_LIGHT if state == "hover" else Color.WHITE)
			fill.border_color = FRAME
			fill.border_width_bottom = 1
			row.add_theme_stylebox_override(state, fill)
		var ink: Color = Color.WHITE if chosen else INK
		var x: float = 8.0
		# The chosen one also has a mark in front of it, so it is not told by colour alone.
		var cells: PackedStringArray = [("> " if chosen else "   ") + str(machine.get("name", id)), _w("running" if on else "off"),
				_w("mb", {"n": Paper.number(int(machine.get("memory", 0)))}), _w("gb", {"n": Paper.number(int(machine.get("disk", 0)))}),
				str(machine.get("ip", ""))]
		var columns: Array = _columns()
		var state_at: int = 1
		if not _customers.is_empty():
			cells.insert(1, _customer_name(str(machine.get("customer", ""))))
			state_at = 2
		for index: int in cells.size():
			var width: float = float((columns[index] as Array)[1])
			var indent: float = 22.0 if index == state_at else 0.0
			var cell: Label = _label("", 18, ink, Vector2(x + indent, 6))
			cell.text = cells[index]
			cell.clip_text = true
			cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			cell.set_deferred("size", Vector2(width - 8.0 - indent, 24))
			row.add_child(cell)
			if index == state_at:
				var mark := StateMark.new()
				mark.on = on
				mark.ink = ink
				mark.position = Vector2(x, 10)
				row.add_child(mark)
			x += width
		row.pressed.connect(_on_row.bind(id))
		row.pressed.connect(_clicked)
		_rows.add_child(row)
	_list_scroll.set_deferred("scroll_vertical", scrolled)


func _fill_bars() -> void:
	for key: String in _bars:
		var bar: SizeBar = _bars[key]
		var space: Dictionary = _device.get(key, {}) as Dictionary
		bar.total = int(space.get("total", 0))
		bar.own = int(space.get("own", 0))
		bar.free = int(space.get("free", 0))
		var asked: int = 0
		if _sliders.has(key) and _sliders[key].editable:
			asked = int(_sliders[key].value) - (int(_machine(_chosen).get(key, 0)) if _side_mode == "change" else 0)
		bar.wanted = asked
		var parts: Array[Dictionary] = []
		for entry: Variant in _machines():
			var machine: Dictionary = entry as Dictionary
			var id: String = str(machine.get("id", ""))
			var owner_name: String = _customer_name(str(machine.get("customer", "")))
			parts.append({"name": owner_name if owner_name != "" else str(machine.get("name", id)), "owned": owner_name != "", "size": int(machine.get(key, 0)), "chosen": id == _chosen and _side_mode != "new"})
		bar.parts = parts
		bar.queue_redraw()


func _on_row(id: String) -> void:
	_chosen = id
	_side_mode = "look"
	_say("", false)
	_refresh()


## An open empty form stays as it is. One that was filled in by Copy becomes an empty one.
func _on_new() -> void:
	if _side_mode != "new" or not _like.is_empty():
		_open_new({})
	_edits["name"].grab_focus()


## A new machine with the chosen one's settings. The name, the address and whose it is are
## its own, so those are empty.
func _on_copy() -> void:
	var machine: Dictionary = _machine(_chosen)
	if machine.is_empty():
		return
	_open_new(machine.duplicate(true))
	_edits["name"].grab_focus()


func _open_new(like: Dictionary) -> void:
	_side_mode = "new"
	_customer = ""
	_nic = str(like.get("nic", Hosting.PORT))
	_like = like
	_wished.clear()
	for key: String in ["memory", "disk"]:
		if like.has(key):
			_wished[key] = int(like[key])
	_system = str((_systems[0] as Dictionary).get("id", "")) if not _systems.is_empty() else ""
	if not _system_of(str(like.get("system", ""))).is_empty():
		_system = str(like["system"])
	_say("", false)
	_fill_side()
	_refresh()


func _on_power() -> void:
	var machine: Dictionary = _machine(_chosen)
	# Stop comes where Start was. A double click on the one must not press the other.
	var second: bool = Time.get_ticks_msec() - _power_at < DOUBLE_CLICK
	_power_at = Time.get_ticks_msec()
	if machine.is_empty() or second:
		return
	_say("", false)
	_asked = "stopped" if bool(machine.get("on", false)) else "started"
	power_requested.emit(_chosen, not bool(machine.get("on", false)))


func _on_change() -> void:
	if _machine(_chosen).is_empty():
		return
	if _side_mode != "change":
		_side_mode = "change"
		_wished.clear()
		_customer = str(_machine(_chosen).get("customer", ""))
		_nic = str(_machine(_chosen).get("nic", Hosting.PORT))
		_say("", false)
		_fill_side()
		_refresh()
	_edits["ip"].grab_focus()
	_edits["ip"].caret_column = _edits["ip"].text.length()


func _on_delete() -> void:
	var machine: Dictionary = _machine(_chosen)
	if machine.is_empty():
		return
	if bool(machine.get("on", false)):
		_say(_w("delete_running", {"name": str(machine.get("name", ""))}), true)
		return
	_side_mode = "delete"
	_say("", false)
	_refresh()


func _on_back() -> void:
	_side_mode = "look"
	_say("", false)
	_refresh()


# ---------------------------------------------------------------------------
# The right-hand side

func _clear_side() -> void:
	_warned_of = ""
	for child: Node in _side_box.get_children():
		_side_box.remove_child(child)
		child.queue_free()
	for book: Dictionary in [_edits, _captions, _errors, _sliders, _slider_values, _slider_limits, _slider_steps, _system_rows]:
		book.clear()
	_for = null
	_locked = null
	_send = null


func _fill_side() -> void:
	_clear_side()
	match _side_mode:
		"new", "change":
			_fill_form()
		"delete":
			_fill_question()
		_:
			_fill_look()


func _fill_look() -> void:
	var machine: Dictionary = _machine(_chosen)
	if machine.is_empty():
		_side_box.add_child(_text(_w("look_none"), 20, QUIET))
		_add_two_note()
		return
	_side_box.add_child(_head(str(machine.get("name", ""))))
	var system: Dictionary = _system_of(str(machine.get("system", "")))
	_side_box.add_child(_text(_w("look_running" if bool(machine.get("on", false)) else "look_off"), 19, INK))
	_side_box.add_child(_gap(8))
	var pairs: Array = [["system", str(system.get("name", machine.get("system", "")))],
			["memory", _w("mb", {"n": Paper.number(int(machine.get("memory", 0)))})],
			["disk", _w("gb", {"n": Paper.number(int(machine.get("disk", 0)))})],
			["ip", _or_not_set(machine, "ip")], ["mask", _or_not_set(machine, "mask")], ["gateway", _or_not_set(machine, "gateway")]]
	if _tags_on:
		var tag: int = int(machine.get("vlan", 0))
		pairs.append(["vlan", str(tag) if tag > 0 else _w("vlan_none")])
	if _at == SECOND:
		pairs.append(["nic", _nic_name(str(machine.get("nic", Hosting.PORT)))])
	if not _customers.is_empty():
		var whose: String = _customer_name(str(machine.get("customer", "")))
		pairs.push_front(["for", whose if whose != "" else _w("for_nobody")])
	for pair: Array in pairs:
		var line := HBoxContainer.new()
		var caption: Label = _label(str(pair[0]), 19, QUIET, Vector2.ZERO)
		caption.custom_minimum_size = Vector2(170, 30)
		line.add_child(caption)
		var value: Label = _label("", 19, INK, Vector2.ZERO)
		value.text = str(pair[1])
		if ADDRESS_FIELDS.has(str(pair[0])):
			value.add_theme_font_override("font", _pc.get("_mono_font") as Font)
		line.add_child(value)
		_side_box.add_child(line)
	if bool(machine.get("web", false)) and bool(machine.get("on", false)):
		_side_box.add_child(_gap(8))
		_side_box.add_child(_text(_w("look_web"), 19, INK))
	_add_two_note()


## Why the new one has two of them.
func _add_two_note() -> void:
	if _at != SECOND:
		return
	_side_box.add_child(_gap(8))
	var note: Button = _button(_w("note_two"), Vector2(270, 34))
	note.name = "TwoNote"
	note.add_theme_font_size_override("font_size", 18)
	note.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	note.pressed.connect(func() -> void: note_requested.emit("own_network"))
	_side_box.add_child(note)


func _fill_question() -> void:
	var machine: Dictionary = _machine(_chosen)
	_side_box.add_child(_head(_w("delete_head", {"name": str(machine.get("name", ""))})))
	_side_box.add_child(_text(_w("delete_text", {"disk": _w("gb", {"n": Paper.number(int(machine.get("disk", 0)))})}), 20, INK))
	if str(machine.get("customer", "")) == OutWork.CLINIC:
		_side_box.add_child(_gap(6))
		_side_box.add_child(_text(_w("delete_clinic"), 20, INK))
	_side_box.add_child(_gap(14))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	_side_box.add_child(foot)
	var keep: Button = _button(_w("delete_no"), Vector2(150, 42))
	keep.pressed.connect(_on_back)
	foot.add_child(keep)
	var go: Button = _button(_w("delete_yes"), Vector2(190, 42))
	go.pressed.connect(func() -> void:
		_asked = "delete"
		delete_requested.emit(_chosen))
	foot.add_child(go)


func _fill_form() -> void:
	var fresh: bool = _side_mode == "new"
	var machine: Dictionary = _like if fresh else _machine(_chosen)
	var title: String = "form_change" if not fresh else ("form_new" if _like.is_empty() else "form_copy")
	_side_box.add_child(_head(_w(title, {"name": str(machine.get("name", ""))})))
	if fresh:
		var top: BoxContainer = _side_box
		var beside: VBoxContainer
		if not _customers.is_empty():
			# Name and whose it is stand on one line. The form is as high as the window.
			var pair := HBoxContainer.new()
			pair.add_theme_constant_override("separation", 14)
			_side_box.add_child(pair)
			top = VBoxContainer.new()
			top.add_theme_constant_override("separation", 5)
			pair.add_child(top)
			beside = VBoxContainer.new()
			beside.add_theme_constant_override("separation", 5)
			beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pair.add_child(beside)
		top.add_child(_caption("name"))
		var name_edit: LineEdit = _edit(20)
		name_edit.placeholder_text = ""
		name_edit.max_length = _name_most
		name_edit.custom_minimum_size = Vector2(330 if _customers.is_empty() else 280, 36)
		name_edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		name_edit.add_theme_font_override("font", _pc.get("_ui_font") as Font)
		name_edit.text_submitted.connect(func(_text: String) -> void: _on_send())
		_edits["name"] = name_edit
		top.add_child(name_edit)
		if beside != null:
			_add_picker(beside)
		_add_error("name")

		_side_box.add_child(_caption("system"))
		for entry: Variant in _systems:
			_add_system_row(entry as Dictionary)
		_add_error("system")
	else:
		_system = str(machine.get("system", ""))
		if not _customers.is_empty():
			_add_picker(_side_box)
			_side_box.add_child(_gap(6))

	for key: String in ["memory", "disk"]:
		_add_slider(key)
	_locked = _text(_w("sizes_locked"), 18, INK)
	_side_box.add_child(_locked)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_side_box.add_child(row)
	for key: String in ADDRESS_FIELDS:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 4)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(column)
		column.add_child(_caption(key))
		# With a tag beside them there is less room, and a whole mask still has to be seen.
		var edit: LineEdit = _edit(14 if _tags_on else 16)
		edit.custom_minimum_size.y = 36.0
		edit.text = "" if fresh and key == "ip" else str(machine.get(key, ""))
		Filter.attach(edit)
		edit.text_submitted.connect(func(_text: String) -> void: _on_send())
		column.add_child(edit)
		_edits[key] = edit
	if _tags_on:
		_add_tag(row, int(machine.get("vlan", 0)))
		if _like.is_empty():  # a copy already has the right tag
			_side_box.add_child(_text("Leave the tag empty, unless the server's cable carries several networks.", 16, INK))
	_add_error("address")

	_side_box.add_child(_gap(4))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	_side_box.add_child(foot)
	_send = _button(_w("form_make") if fresh else _w("form_save"), Vector2(190, 42))
	_send.pressed.connect(_on_send)
	foot.add_child(_send)
	var back: Button = _button(_w("form_cancel"), Vector2(120, 42))
	back.pressed.connect(_on_back)
	foot.add_child(back)
	if _at == SECOND:
		var port: Picker = new_picker()
		port.name = "Nic"
		port.custom_minimum_size = Vector2(174, 42)
		port.set_choices([Hosting.PORT, "eth1"].map(func(nic: String) -> Dictionary: return {"id": nic, "name": _w("through", {"port": _nic_name(nic).to_lower()})}), _nic)
		port.picked.connect(func(nic: String) -> void: _nic = nic)
		foot.add_child(port)
	_set_limits()


func _add_tag(row: HBoxContainer, tag: int) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	row.add_child(column)
	column.add_child(_caption("vlan"))
	var edit: LineEdit = _edit(16)
	edit.custom_minimum_size = Vector2(84, 36)
	edit.placeholder_text = _w("vlan_none")
	edit.text = str(tag) if tag > 0 else ""
	edit.text_changed.connect(func(text: String) -> void:
		var kept: String = ""
		for i: int in text.length():
			if text[i] >= "0" and text[i] <= "9" and kept.length() < 4:
				kept += text[i]
		if kept != text:
			edit.text = kept
			edit.caret_column = kept.length())
	edit.text_submitted.connect(func(_text: String) -> void: _on_send())
	column.add_child(edit)
	_edits["vlan"] = edit


func _add_picker(into: Container) -> void:
	into.add_child(_caption("for"))
	_for = Picker.new()
	_for.setup(_pc.get("_ui_font") as Font, self)
	_for.custom_minimum_size = Vector2(204, 36)
	_for.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_for.set_choices(_choices(), _customer)
	_for.picked.connect(func(id: String) -> void: _customer = id)
	_for.pressed.connect(_clicked)
	into.add_child(_for)


## A machine that is somebody's can be given to another, but not back to nobody.
func _choices() -> Array:
	var choices: Array = _customers.duplicate()
	if _side_mode != "change" or str(_machine(_chosen).get("customer", "")) == "":
		choices.push_front({"id": "", "name": _w("for_nobody")})
	return choices


func _customer_name(id: String) -> String:
	if id != "":
		for entry: Variant in _customers:
			if str((entry as Dictionary).get("id", "")) == id:
				return str((entry as Dictionary).get("name", id))
	return ""


## What each system is for stands under its name, so that all of them can be compared at once.
func _add_system_row(system: Dictionary) -> void:
	var id: String = str(system.get("id", ""))
	var row := Button.new()
	row.custom_minimum_size.y = SYSTEM_HIGH
	row.focus_mode = Control.FOCUS_NONE
	row.set_meta("system", id)
	for state: String in ["normal", "pressed", "hover"]:
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color.WHITE if state == "hover" else FRAME_LIGHT
		row.add_theme_stylebox_override(state, fill)
	var ring := RadioMark.new()
	ring.name = "Ring"
	ring.position = Vector2(4, 5)
	row.add_child(ring)
	var title: Label = _label("", 18, INK, Vector2(SYSTEM_AT, 0))
	title.text = str(system.get("name", id))
	row.add_child(title)
	var needs: Label = _label("", 17, QUIET, Vector2(256, 1))
	needs.text = _w("needs", {"memory": _w("mb", {"n": Paper.number(int(system.get("min_memory", 0)))}),
			"disk": _w("gb", {"n": Paper.number(int(system.get("min_disk", 0)))})})
	row.add_child(needs)
	var line: Label = _label("", SYSTEM_LETTERS, QUIET, Vector2(SYSTEM_AT, 19))
	line.text = str(system.get("line", ""))
	row.add_child(line)
	row.pressed.connect(func() -> void:
		_system = id
		_clear_errors()
		_set_limits()
		_fill_bars())
	row.pressed.connect(_clicked)
	_system_rows[id] = row
	_side_box.add_child(row)


func _add_slider(key: String) -> void:
	var line := HBoxContainer.new()
	_side_box.add_child(line)
	var caption: Label = _caption(key)
	caption.custom_minimum_size.x = 104.0
	line.add_child(caption)
	var value: Label = _label("", 20, INK, Vector2.ZERO)
	value.add_theme_font_override("font", _pc.get("_ui_bold") as Font)
	value.custom_minimum_size.x = 118.0
	line.add_child(value)
	_slider_values[key] = value
	var limits: Label = _label("", 17, QUIET, Vector2.ZERO)
	limits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	limits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(limits)
	_slider_limits[key] = limits

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_side_box.add_child(row)
	var less: Button = _button("-", Vector2(38, 32))
	row.add_child(less)
	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.y = 30.0
	slider.scrollable = false
	_style_slider(slider)
	row.add_child(slider)
	var more: Button = _button("+", Vector2(38, 32))
	row.add_child(more)
	_sliders[key] = slider
	_slider_steps[key] = [less, more]
	less.pressed.connect(func() -> void: slider.value -= slider.step)
	more.pressed.connect(func() -> void: slider.value += slider.step)
	slider.drag_started.connect(_clicked)
	slider.value_changed.connect(func(_value: float) -> void:
		if _wished.erase(key) and not _errors[key].has_meta("no_room"):
			_set_error(key, "")
		_show_size(key)
		_fill_bars())
	_add_error(key)


## The sizes stop at what is really free and at what the system needs. A disk that has
## files on it cannot shrink, and a running machine keeps what it has.
func _set_limits() -> void:
	var changing: bool = _side_mode == "change"
	var machine: Dictionary = _machine(_chosen) if changing else {}
	var running: bool = bool(machine.get("on", false))
	var system: Dictionary = _system_of(_system)
	var fits: bool = true
	for id: String in _system_rows:
		(_system_rows[id].get_node("Ring") as RadioMark).chosen = id == _system
	_locked.visible = running
	for key: String in _sliders:
		var step: int = _memory_step if key == "memory" else _disk_step
		var unit: String = "mb" if key == "memory" else "gb"
		var least: int = maxi(_memory_least if key == "memory" else _disk_least, int(system.get("min_" + key, 0)))
		var free: int = int((_device.get(key, {}) as Dictionary).get("free", 0))
		var now: int = int(machine.get(key, 0))
		if changing and key == "disk":
			least = maxi(least, now)
		least = ceili(float(least) / float(step)) * step
		var most: int = floori(float(free + now) / float(step)) * step
		var room: bool = most >= least
		var slider: HSlider = _sliders[key]
		var had: float = slider.value if slider.has_meta("set") else float(maxi(now, least))
		if _wished.has(key):
			had = float(_wished[key])
		slider.set_meta("set", true)
		slider.set_block_signals(true)
		slider.step = float(step)
		slider.min_value = float(least)
		slider.max_value = float(maxi(most, least))
		slider.value = clampf(had, float(least), float(maxi(most, least)))
		slider.set_block_signals(false)
		slider.editable = not running and room
		slider.modulate.a = 1.0 if slider.editable and most > least else 0.45
		for button: Variant in _slider_steps[key]:
			(button as Button).visible = slider.editable and most > least
		_slider_limits[key].text = "" if running or not room else _w("limits_disk" if changing and key == "disk" else "limits",
				{"least": _w(unit, {"n": Paper.number(least)}), "most": _w(unit, {"n": Paper.number(most)})})
		if not room and not running:
			fits = false
			_errors[key].set_meta("no_room", true)
			_set_error(key, _w("no_room", {"least": _w(unit, {"n": Paper.number(least)}), "free": _w(unit, {"n": Paper.number(free + now)})}))
		elif _errors[key].has_meta("no_room"):
			_errors[key].remove_meta("no_room")
			_set_error(key, "")
		if room and _wished.has(key):
			_set_error(key, _w("copy_less", {"name": str(_like.get("name", "")), "had": _w(unit, {"n": Paper.number(_wished[key])}),
					"free": _w(unit, {"n": Paper.number(free)})}) if _wished[key] > most else "")
		_show_size(key)
	# With a size that cannot be had there is nothing to send. The line beside it says why.
	_send.visible = fits


func _show_size(key: String) -> void:
	_slider_values[key].text = _w("mb" if key == "memory" else "gb", {"n": Paper.number(int(_sliders[key].value))})


func _on_send() -> void:
	if _send == null or not _send.visible:
		return
	_clear_errors()
	_say("", false)
	var spec: Dictionary = {
		"memory": int(_sliders["memory"].value), "disk": int(_sliders["disk"].value),
		"ip": _edits["ip"].text.strip_edges(), "mask": _edits["mask"].text.strip_edges(), "gateway": _edits["gateway"].text.strip_edges()}
	if not _customers.is_empty():
		spec["customer"] = _customer
	if _tags_on:
		spec["vlan"] = int(_edits["vlan"].text)
	if _at == SECOND:
		spec["host"] = SECOND
		spec["nic"] = _nic
	# The same address once more, after the window has said whose it is: then it is meant.
	if _warned_of != "" and _warned_of == str(spec["ip"]):
		spec["anyway"] = true
	_warned_of = ""
	_asked = _side_mode
	if _side_mode == "change":
		change_requested.emit(_chosen, spec)
		return
	spec["name"] = _edits["name"].text.strip_edges()
	spec["system"] = _system
	if str(spec["name"]) == "":
		_set_error("name", _w("name_empty"))
		_edits["name"].grab_focus()
		return
	create_requested.emit(spec)


# ---------------------------------------------------------------------------
# What was refused, beside the field it is about

func _add_error(key: String) -> void:
	var label: Label = _text("", 17, BAD)
	label.visible = false
	_errors[key] = label
	_side_box.add_child(label)


## The addresses and the tag stand on one line and share the sentence under it.
func _error_place(field: String) -> String:
	return "address" if ADDRESS_FIELDS.has(field) or field in ["vlan", "nic"] else field


## False when the form has no such field.
func _set_error(field: String, text: String) -> bool:
	var place_key: String = _error_place(field)
	if not _errors.has(place_key):
		return false
	_errors[place_key].text = text
	_errors[place_key].visible = text != ""
	_errors[place_key].modulate.a = 1.0
	if _captions.has(field):
		_captions[field].text = ("X  " if text != "" else "") + _w(field)
		_captions[field].add_theme_color_override("font_color", BAD if text != "" else INK)
	return true


## What was wrong with a field is about what stood there then, so it goes when something else is typed.
## The addresses and the tag belong together. The sentence keeps its room, so the buttons stay put.
func _take_back(edit: LineEdit) -> void:
	for key: String in _edits:
		if _edits[key] != edit or not _errors.has(_error_place(key)) or _errors[_error_place(key)].text == "":
			continue
		var place_key: String = _error_place(key)
		_errors[place_key].modulate.a = 0.0
		for other: String in _captions:
			if _error_place(other) == place_key:
				_captions[other].text = _w(other)
				_captions[other].add_theme_color_override("font_color", INK)
		_say("", false)
		return


func _clear_errors() -> void:
	for key: String in SPEC_FIELDS:
		var place_key: String = _error_place(key)
		if _errors.has(place_key) and not _errors[place_key].has_meta("no_room"):
			_set_error(key, "")


func _say(text: String, problem: bool) -> void:
	_message.text = ("X  " if problem and text != "" else "") + text
	_message.add_theme_color_override("font_color", BAD if problem else GOOD)


# ---------------------------------------------------------------------------
# Small helpers

func _machines() -> Array:
	return _device.get("machines", []) as Array


func _machine(id: String) -> Dictionary:
	for entry: Variant in _machines():
		if str((entry as Dictionary).get("id", "")) == id:
			return entry as Dictionary
	return {}


func _system_of(id: String) -> Dictionary:
	for entry: Variant in _systems:
		if str((entry as Dictionary).get("id", "")) == id:
			return entry as Dictionary
	return {}


func _or_not_set(machine: Dictionary, key: String) -> String:
	var value: String = str(machine.get(key, ""))
	return value if value != "" else _w("not_set")


func _w(key: String, values: Dictionary = {}) -> String:
	# From the desk in another place it does not say where the server's own screen is to be read.
	var here: Dictionary = Loose.page_words("server_window") if _port_on else {}
	return Paper.fill(str(here.get(key, _words.get(key, ""))), values)


## `key` is a word's key, or "" for a label that gets its text later.
func _label(key: String, font_size: int, colour: Color, at: Vector2) -> Label:
	var label: Label = _pc.call("_label", _w(key) if key != "" else "", _pc.get("_ui_font"), font_size, colour, at) as Label
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _caption(key: String) -> Label:
	var label: Label = _label(key, 18, INK, Vector2.ZERO)
	_captions[key] = label
	return label


func _text(text: String, font_size: int, colour: Color) -> Label:
	var label: Label = _label("", font_size, colour, Vector2.ZERO)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = maxf(_side.size.x - 36.0, 200.0)
	return label


func _head(text: String) -> Label:
	var label: Label = _text(text, 22, INK)
	label.add_theme_font_override("font", _pc.get("_ui_bold") as Font)
	return label


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _button(text: String, least: Vector2) -> Button:
	var button: Button = _pc.call("_button", text, Rect2(Vector2.ZERO, least)) as Button
	button.custom_minimum_size = least
	return button


func _panel(fill: Color) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _pc.call("_sunken", fill, FRAME_DARK) as StyleBox)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	return panel


func _edit(font_size: int) -> LineEdit:
	var edit := LineEdit.new()
	# Enter must not end the typing: the next key belongs in the same place.
	edit.keep_editing_on_text_submit = true
	edit.placeholder_text = _w("not_set")
	edit.caret_blink = true
	edit.caret_blink_interval = 0.5
	edit.add_theme_constant_override("caret_width", 2)
	edit.context_menu_enabled = false
	edit.add_theme_font_override("font", _pc.get("_mono_font") as Font)
	edit.add_theme_font_size_override("font_size", font_size)
	edit.add_theme_color_override("font_color", INK)
	edit.add_theme_color_override("font_uneditable_color", QUIET)
	edit.add_theme_color_override("font_placeholder_color", Color("8c887e"))
	edit.add_theme_color_override("caret_color", INK)
	edit.add_theme_stylebox_override("normal", _pc.call("_sunken", PAGE, FRAME_DARK) as StyleBox)
	edit.add_theme_stylebox_override("read_only", _pc.call("_sunken", FRAME_LIGHT, FRAME_DARK) as StyleBox)
	edit.add_theme_stylebox_override("focus", _pc.call("_sunken", PAGE, SELECTED) as StyleBox)
	edit.text_changed.connect(func(_text: String) -> void:
		_pc.emit_signal("key_typed", false)
		_take_back(edit))
	edit.text_submitted.connect(func(_text: String) -> void: _pc.emit_signal("key_typed", true))
	return edit


func _clicked() -> void:
	_pc.emit_signal("mouse_clicked")


func _style_slider(slider: HSlider) -> void:
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color.WHITE
	groove.border_color = FRAME_DARK
	groove.set_border_width_all(1)
	groove.border_width_top = 2
	groove.content_margin_top = 4.0
	groove.content_margin_bottom = 4.0
	slider.add_theme_stylebox_override("slider", groove)
	for state: String in ["grabber_area", "grabber_area_highlight"]:
		slider.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var tab: ImageTexture = _tab_texture(FRAME)
	slider.add_theme_icon_override("grabber", tab)
	slider.add_theme_icon_override("grabber_highlight", _tab_texture(FRAME_LIGHT))
	slider.add_theme_icon_override("grabber_disabled", tab)


func _tab_texture(fill: Color) -> ImageTexture:
	var image: Image = Image.create(14, 28, false, Image.FORMAT_RGBA8)
	image.fill(FRAME_DARK)
	image.fill_rect(Rect2i(1, 1, 11, 25), fill)
	image.fill_rect(Rect2i(1, 1, 11, 1), Color.WHITE)
	image.fill_rect(Rect2i(1, 1, 1, 25), Color.WHITE)
	return ImageTexture.create_from_image(image)


## A drop-down of the plain kind: the choice and a wedge, and a list that opens over what is
## below it. A click beside it or Esc shuts it.
class Picker:
	extends Button

	signal picked(id: String)

	const LINE := 32.0

	var _font: Font
	var _over: Control
	var _choices: Array = []
	var _id: String = ""
	var _shade: Control
	var _rows: Array[Button] = []

	func setup(font: Font, over: Control) -> void:
		_font = font
		_over = over
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		clip_text = true
		focus_mode = Control.FOCUS_NONE
		add_theme_font_override("font", font)
		add_theme_font_size_override("font_size", 18)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			add_theme_color_override(state, INK)
		var field: StyleBoxFlat = _box(PAGE)
		field.content_margin_left = 8.0
		field.content_margin_right = 36.0
		for state: String in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(state, field)
		pressed.connect(_toggle)
		tree_exiting.connect(shut)

	func set_choices(choices: Array, chosen_id: String) -> void:
		shut()
		_choices = choices
		_id = chosen_id
		for entry: Variant in _choices:
			if str((entry as Dictionary)["id"]) == chosen_id:
				text = str((entry as Dictionary)["name"])

	func is_down() -> bool:
		return _shade != null

	func shut() -> void:
		if _shade != null:
			_shade.queue_free()
			_shade = null
			_rows.clear()

	func _box(fill: Color) -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color = fill
		box.border_color = FRAME_DARK
		box.set_border_width_all(2)
		return box

	func _toggle() -> void:
		if _shade != null:
			shut()
			return
		_shade = Control.new()
		_shade.size = _over.size
		_shade.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
				shut())
		_over.add_child(_shade)
		var list := Panel.new()
		list.add_theme_stylebox_override("panel", _box(Color.WHITE))
		list.position = _over.get_global_transform().affine_inverse() * global_position + Vector2(0, size.y - 2.0)
		list.size = Vector2(size.x, LINE * float(_choices.size()) + 4.0)
		if list.position.y + list.size.y > _over.size.y:
			list.position.y -= size.y + list.size.y - 4.0  # at the foot of the window it opens upward
		_shade.add_child(list)
		for index: int in _choices.size():
			var entry: Dictionary = _choices[index] as Dictionary
			var id: String = str(entry["id"])
			var row := Button.new()
			row.text = ("> " if id == _id else "   ") + str(entry["name"])
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.clip_text = true
			row.focus_mode = Control.FOCUS_NONE
			row.position = Vector2(2, 2.0 + LINE * float(index))
			row.size = Vector2(size.x - 4.0, LINE)
			row.add_theme_font_override("font", _font)
			row.add_theme_font_size_override("font_size", 18)
			for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
				row.add_theme_color_override(state, Color.WHITE if state != "font_color" else INK)
			for state: String in ["normal", "hover", "pressed"]:
				var fill := StyleBoxFlat.new()
				fill.bg_color = Color.WHITE if state == "normal" else SELECTED
				fill.content_margin_left = 6.0
				row.add_theme_stylebox_override(state, fill)
			row.pressed.connect(_pick.bind(id, str(entry["name"])))
			list.add_child(row)
			_rows.append(row)

	func _pick(id: String, shown: String) -> void:
		_id = id
		text = shown
		shut()
		picked.emit(id)

	func _input(event: InputEvent) -> void:
		if _shade != null and event.is_action_pressed("ui_cancel"):
			shut()
			get_viewport().set_input_as_handled()

	func _draw() -> void:
		var tab := Rect2(size.x - 30.0, 2.0, 28.0, size.y - 4.0)
		draw_rect(tab, FRAME, true)
		draw_line(tab.position, Vector2(tab.position.x, tab.end.y), FRAME_DARK, 1.0)
		var middle: Vector2 = tab.get_center()
		draw_colored_polygon(PackedVector2Array([middle + Vector2(-6, -3), middle + Vector2(6, -3), middle + Vector2(0, 4)]), INK)


## The maker's mark: a hill with the rapids below it.
class BrandMark:
	extends Control

	func _init() -> void:
		size = Vector2(44, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 44, 44), BERGFORS, true)
		draw_colored_polygon(PackedVector2Array([Vector2(6, 27), Vector2(19, 8), Vector2(26, 17), Vector2(30, 13), Vector2(38, 27)]), PAGE)
		for row: int in 2:
			var y: float = 32.0 + 6.0 * float(row)
			draw_polyline(PackedVector2Array([Vector2(6, y), Vector2(14, y - 2), Vector2(22, y + 1), Vector2(30, y - 2), Vector2(38, y)]), PAGE, 2.0, true)


## A running machine has a wedge, one that is off a square. The word stands beside it.
class StateMark:
	extends Control

	var on: bool = false
	var ink: Color = INK

	func _init() -> void:
		size = Vector2(16, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if on:
			draw_colored_polygon(PackedVector2Array([Vector2(2, 1), Vector2(14, 8), Vector2(2, 15)]), ink)
		else:
			draw_rect(Rect2(3, 3, 10, 10), ink, false, 2.0)


class RadioMark:
	extends Control

	var chosen: bool = false:
		set(value):
			chosen = value
			queue_redraw()

	func _init() -> void:
		size = Vector2(18, 18)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_circle(Vector2(9, 9), 8.0, FRAME_DARK, true, -1.0, true)
		draw_circle(Vector2(9, 9), 6.5, Color.WHITE, true, -1.0, true)
		if chosen:
			draw_circle(Vector2(9, 9), 3.6, INK, true, -1.0, true)


## One bar: the server's own part, a piece for every machine, what the open form asks for
## in stripes, and the rest free.
class SizeBar:
	extends Control

	const Words := preload("res://ui/paper_theme.gd")
	const BAR_TOP := 30.0
	const BAR_HEIGHT := 34.0

	var kind: String = "memory"
	var words: Dictionary = {}
	var font: Font
	var bold: Font
	var total: int = 0
	var own: int = 0
	var free: int = 0
	var parts: Array[Dictionary] = []
	## What the open form asks for on top of what is given out. Below zero it gives back.
	var wanted: int = 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func line() -> String:
		var unit: String = str(words.get("mb" if kind == "memory" else "gb", ""))
		var values: Dictionary = {"free": Words.fill(unit, {"n": Words.number(free)}), "total": Words.fill(unit, {"n": Words.number(total)}),
				"left": Words.fill(unit, {"n": Words.number(free - wanted)})}
		return Words.fill(str(words.get("bar" if wanted == 0 else "bar_wanted", "")), values)

	func _draw() -> void:
		if total <= 0:
			return
		draw_string(bold, Vector2(0, 21), str(words.get(kind, "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
		draw_string(font, Vector2(0, 21), line(), HORIZONTAL_ALIGNMENT_RIGHT, size.x, 18, INK)
		var scale_x: float = size.x / float(total)
		draw_rect(Rect2(0, BAR_TOP, size.x, BAR_HEIGHT), Color.WHITE, true)
		_piece(0.0, float(own) * scale_x, FRAME_DARK, Color.WHITE, str(words.get("bar_own", "")))
		var at: float = float(own) * scale_x
		var shade: bool = false
		for part: Dictionary in parts:
			var width: float = float(int(part["size"])) * scale_x
			var chosen: bool = bool(part["chosen"])
			_piece(at, width, SELECTED if chosen else (Color("b7c3cf") if shade else Color("c9d2da")),
					Color.WHITE if chosen else INK, str(part["name"]), bool(part.get("owned", false)))
			at += width
			shade = not shade
		if wanted > 0:
			var width: float = minf(float(wanted) * scale_x, size.x - at)
			var x: float = at - BAR_HEIGHT
			while x < at + width:
				var from: float = maxf(x, at)
				var to: float = minf(x + BAR_HEIGHT, at + width)
				if to > from:
					draw_line(Vector2(from, BAR_TOP + BAR_HEIGHT - (from - x)), Vector2(to, BAR_TOP + BAR_HEIGHT - (to - x)), SELECTED, 2.0)
				x += 9.0
			draw_rect(Rect2(at, BAR_TOP, width, BAR_HEIGHT), SELECTED, false, 2.0)
		draw_rect(Rect2(0, BAR_TOP, size.x, BAR_HEIGHT), FRAME_DARK, false, 2.0)

	func _piece(at: float, width: float, fill: Color, ink: Color, text: String, initial: bool = false) -> void:
		draw_rect(Rect2(at, BAR_TOP, width, BAR_HEIGHT), fill, true)
		draw_line(Vector2(at + width, BAR_TOP), Vector2(at + width, BAR_TOP + BAR_HEIGHT), PAGE, 2.0)
		var needs: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		if needs + 12.0 > width and initial:
			# Too narrow for the name. The first letter still says whose it is.
			text = text.left(1)
			needs = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		if needs + 12.0 <= width:
			draw_string(font, Vector2(at + 6.0, BAR_TOP + 23.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
