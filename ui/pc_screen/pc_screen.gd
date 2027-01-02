class_name PcScreen
extends Control
## What a PC's monitor shows: a plain 2008 desktop with two windows, Network settings
## and Command prompt, later a third, Mail, and then a fourth, Server, which takes the
## whole desktop. From then on the task bar switches between them. It is drawn into a SubViewport and shown
## on the monitor in the room. It asks for things through signals and shows what it is told. It never changes
## the network itself.

## `dns` is "" until the PC has a DNS server field (see set_features).
## Something is being typed in Network settings.
signal typed(field: String)
signal apply_requested(ip: String, mask: String, gateway: String, dns: String)
## Let the network give this PC its address. Only a PC that has the choice asks for it.
signal auto_requested
## Ask the network for an address once more. In the command prompt: ipconfig /renew
signal renew_requested
## `target` is an address or a name, as it was typed.
signal ping_requested(target: String)
signal count_requested(target: String, count: int) ## ping with -c: see LongPing
## The player typed nslookup and a name. Answer with show_lookup().
signal lookup_requested(name: String)
## The answer the player wrote to the mail with this id was sent.
signal mail_reply_sent(mail_id: String)
signal why_requested
signal note_requested(note_id: String)
signal stand_up_requested
signal key_typed(heavy: bool)
signal mouse_clicked
signal window_used  ## another window may be in use now, or Mail another size
## The player opened a mail that was marked as unread.
signal mail_opened(mail_id: String)
## A button under an open mail: the mail's id and the button's.
signal mail_action(mail_id: String, action_id: String)
signal server_connect_requested(ip: String)
## The same from a PC that has a field for the port as well.
signal server_connect_to_requested(ip: String, port: int)
## `spec` is {"name", "memory", "disk", "system", "ip", "mask", "gateway"}, and "customer"
## once set_customers() has named somebody.
signal machine_create_requested(spec: Dictionary)
## `spec` is {"memory", "disk", "ip", "mask", "gateway"}, and "customer" the same way.
signal machine_change_requested(id: String, spec: Dictionary)
signal machine_power_requested(id: String, on: bool)
signal machine_delete_requested(id: String)
## What one of the lamps in the office is to ask for: see ServerWindow.watch_requested.
signal watch_requested(spec: Dictionary)
## This computer's own firewall: see GuardWindow. They are the same as the window's, for whoever was here before it was.
signal guard_requested(on: bool, open: Array)
signal guard_undo_requested
## Terminal, on a computer with the blue cable in it: see TerminalWindow. What is typed asks for `commands`, and TerminalWindow.show_replies() answers.
signal terminal_commands_wanted(commands: Array)
signal terminal_used

const Filter := preload("res://ui/address_filter.gd")
const ServerWindow := preload("res://ui/pc_screen/server_window.gd")
const Loose := preload("res://ui/sheets/loose_sheet.gd")
const PageWindow := preload("res://ui/pc_screen/page_window.gd")

const DESKTOP := Color("3b5c7e")
const FRAME := Color("d6d2c8")
const FRAME_DARK := Color("6f6b62")
const FRAME_LIGHT := Color("f4f1ea")
const SCROLL_TRACK := Color("a19c90")   ## darker than the handle, so it is plain which of them moves
const TITLE := Color("2f5fa3")
const TITLE_IDLE := Color("7d7a72")   ## the window that is not in use
const TITLE_CALL := Color("e08a2c")   ## the flash of a window that wants attention
const CALL_CYCLE := 2.6               ## seconds: two flashes, then a rest
const WINDOW_TITLES: Dictionary = {"settings": "Network settings", "console": "Command prompt", "mail": "Mail", "server": "Server", "orders": "Order list"}
const TASK_ORDER: PackedStringArray = ["settings", "console", "mail", "server"]
const FIELD_ORDER: PackedStringArray = ["ip", "mask", "gateway", "dns"]
## The programs that come with the clinic's autumn, by their buttons on the task bar from the left. Others come after them.
const SLOT_ORDER: PackedStringArray = ["copies", "patients", "sick", "updates", "firewall"]
const SLOT_GAP := 8.0
const SLOT_NARROW := 128.0            ## each of them when there are four or more
const SLOT_SHORT := 112.0             ## and beside the buttons that come with the Server window
const SLOTS_END := 74.0 + 150.0 + 16.0 ## what they leave free to the right, with the clock in it
const EDGE := 16.0                    ## desktop left free round the windows
const TASKBAR := 46.0
const SETTINGS_WIDTH := 452.0
const FIELD_STEP := 72.0              ## from one settings field to the next
const SHARED_HEIGHT := 572.0          ## the top windows when Mail has the bottom of the screen
const MAIL_TOP := 368.0               ## Mail while it is in use: just under the last settings field
const DOUBLE_CLICK := 450             ## ms: the second half of a double click
const MAIL_LIST_WIDTH := 562.0
const MAIL_ROW := Vector2(MAIL_LIST_WIDTH - 26.0, 54.0)  ## two lines, with room for the scroll bar
const MAIL_SENT_WIDTH := 200.0        ## the date, on the right of the first line
const MAIL_TEXT_TOP := 64.0           ## where the letter starts, under who it is from
const QUOTE_PAD := 8.0                ## round an answer's words
const LETTER_LINES := 5.0             ## of the letter that always show above an answer, when Mail is in use
const DAY_START := 970                ## 16:10, in minutes after midnight
const SELECTED := Color("2f5fa3")
const FIELD := Color("fbfaf6")
const INK := Color("1b1a18")
const BAD := Color("b3301e")
const GOOD := Color("17481f")
const CONSOLE_BACK := Color("0c0c0c")
const CONSOLE_TEXT := Color("c8c8c8")
const COUNT_SECONDS := 12.0 ## what a long count may take, so that fifty are no wait
const COUNT_STEP_MIN := 0.05
const PING_STEP := 0.9 ## seconds between reply lines, matched by the packets in the room

var host_name: String = "pc-1"
## What the button that leaves the screen says. Nobody sits at a computer on the sheet of network mode.
var leave_text: String = "Stand up"

var _ui_font: SystemFont
var _ui_bold: SystemFont
var _mono_font: SystemFont
var _fields: Dictionary[String, LineEdit] = {}
var _marks: Dictionary[String, Label] = {}
var _status: Label
## What is said when it was given no address and has taken one of its own, with {ip}. "" when it was given one.
var by_itself: String = ""
## What there is to say of an address it was lent and would not be given now, with a place for {ip}. "" for every other. Only on a sheet.
var lent: String = "":
	set(value):
		var is_other: bool = value != lent
		lent = value
		if is_other and _status != null and _is_auto() and _from_network.on and _current.has("seen"):
			_say_auto()
var _output: RichTextLabel
var _input: LineEdit
var _prompt_label: Label
var _why: Button
var _clock_label: Label
var _current: Dictionary = {"ip": "", "mask": "", "gateway": "", "dns": "", "link": false}
var _features: Dictionary = {"dns": false, "mail": false, "server": false, "auto": false}
var _ask_again: Button
var _from_network: Radio               ## the two ways to get an address, where a PC has both
var _typed_in: Radio
var _server_port: bool = false
var _server_door: Dictionary = {}
var _windows: Dictionary[String, Panel] = {}
var _note_buttons: Dictionary[String, Button] = {}
var _field_parts: Dictionary[String, Array] = {}
var _apply: Button
var _revert_button: Button
var _console_back: ColorRect
var _mails: Array = []
var _mail_at: int = 0
var _new_mail_waits: bool = false     ## Mail stays in front when the paper before the screen is gone
var _mail_picked: bool = false        ## the player chose the mail on show, so it stays
var _mail_list: Panel
var _mail_rows: VBoxContainer
var _mail_pane: Panel
var _mail_head: Label
var _mail_subject: Label
var _mail_body: RichTextLabel
var _mail_rule: ColorRect
var _mail_reply: Button               ## "Reply", and "Send" while an answer is open
var _mail_cancel: Button
var _mail_writing: bool = false
var _pressed_at: int = -DOUBLE_CLICK  ## when a button under a mail was last pressed, and where
var _pressed_rect := Rect2()
var _mail_grew_at: int = -DOUBLE_CLICK  ## when a click in its list last made the window taller
var _mail_scroll: ScrollContainer
var _mail_actions: Array[Button] = []
var _mail_places: Dictionary[Button, int] = {}  ## the buttons that point a name, and which place each has
var _mail_tried: Label                ## what came of the last try, over the buttons
var _mail_quotes: Dictionary[Button, Panel] = {}  ## the words a button sends, in a block above it
var _mail_shown: Array = []           ## what the reading pane holds now
var _away: bool = true                ## nobody has sat here since the last mail was read
var _server: ServerWindow
var _page: PageWindow                 ## a web page, over the other windows until it is closed
var _orders: OrderWindow              ## the sawmill's list, in the strip where Mail is elsewhere
var _tags: bool = false  # a machine can be given a VLAN tag
var _server_data: Dictionary = {}     ## {} reads data/server.json
var _server_device: Dictionary = {}
var _second_device: Dictionary = {}   ## the second server, {} while there is none
var _watch_on: bool = false
var _watches: Array = []
var _minimise: Button
var _task_bar: Panel
var _tasks: Dictionary[String, Button] = {}
var _slots: Dictionary = {}           ## key -> {"width", "button": null until there is one}. Those whose button is hidden take no room
var _guard: GuardWindow               ## this computer's own firewall, once it has one
var _terminal: TerminalWindow         ## while a blue cable is in this computer
var _customers: Array = []
var _before_server: String = "console"
var _history: PackedStringArray = PackedStringArray()
var _history_at: int = 0
var _busy: bool = false
var _counting: bool = false
var _stop: bool = false
var _waiting: PackedStringArray = []  # lines that were typed while an answer was still being written
var _lines: PackedStringArray = PackedStringArray()
var _bars: Dictionary[String, ColorRect] = {}
var _titles: Dictionary[String, Label] = {}
var _pointers: Dictionary[String, Control] = {}
var _active: String = "console"
var _wanted_window: String = ""
var _wanted_field: String = ""
var _guidance: bool = true
var _call_clock: float = 0.0


func _ready() -> void:
	_ui_font = SystemFont.new()
	_ui_font.font_names = PackedStringArray(["Tahoma", "Verdana"])
	_ui_bold = SystemFont.new()
	_ui_bold.font_names = PackedStringArray(["Tahoma", "Verdana"])
	_ui_bold.font_weight = 700
	_mono_font = SystemFont.new()
	_mono_font.font_names = PackedStringArray(["Lucida Console", "Consolas"])
	# A space is as wide as a letter only without the half pixels, and then columns stay in line.
	_mono_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_mono_font.keep_rounding_remainders = false
	_build()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_show_attention()
	_print_line("Type help to see the commands.")
	_print_line("")


# ---------------------------------------------------------------------------
# What the game tells the screen

## The PC's real settings changed, or were read for the first time.
func set_config(ip: String, mask: String, gateway: String, link: bool, dns: String = "", auto: bool = false) -> void:
	var first: bool = not _current.has("seen")
	var changed: bool = (ip != _current["ip"] or mask != _current["mask"] or gateway != _current["gateway"]
			or dns != _current["dns"] or auto != bool(_current.get("auto", false)))
	_current = {"ip": ip, "mask": mask, "gateway": gateway, "dns": dns, "link": link, "seen": true, "auto": auto}
	if first or changed:
		_revert()


## What this PC has got so far: {"dns": bool, "mail": bool, "server": bool, "vlan": bool}. With "dns" the Network
## settings have a fourth field, DNS server, and the command prompt knows nslookup. With
## "mail" there is a third window, Mail. With "server" there is a fourth, Server, and a
## button on the task bar for each window. With "auto" the PC can also get its address from the network, and with
## "server_port" the Server window has a field for the port and says which PC it is on. "server_door" is
## the way in that has worked from this PC, {"address", "port"}. With "vlan" its machines can have a tag. None is on the screen before that.
func set_features(features: Dictionary) -> void:
	_tags = bool(features.get("vlan", false))
	_server_port = bool(features.get("server_port", false))
	_server_door = features.get("server_door", {}) as Dictionary
	if _server != null:
		_server.set_features({"vlan": _tags, "port": _server_port, "door": _server_door})
	var wanted: Dictionary = {"dns": bool(features.get("dns", false)), "mail": bool(features.get("mail", false)),
			"server": bool(features.get("server", false)), "auto": bool(features.get("auto", false))}
	if bool(features.get("orders", false)):
		wanted["orders"] = true
	if features.has("guard") and not bool(features["guard"]):
		set_guard({}, "")
	if wanted == _features:
		return
	_features = wanted
	if _windows.is_empty():
		return
	_fit_features()


## The order list on this PC: does it have it itself, and does it get it from the one that does?
func show_orders(keeper: bool, contact: bool, day: int) -> void:
	if _orders != null:
		_orders.show_list(keeper, contact, day)


## Mail is the window in use, and as tall as it gets. Its buttons are in the lower right corner then.
func is_mail_in_use() -> bool:
	return _active == "mail" and _windows.has("mail") and _windows["mail"].visible


## The Server window is in use. It covers the others and has buttons all the way down.
func is_server_in_use() -> bool:
	return _active == "server" and _server != null


func window_in_use() -> String:
	return _active


## Mail lies on the screen with its list in sight, whether it is the window in use or not.
func is_mail_open() -> bool:
	return _windows.has("mail") and (_windows["mail"] as Control).visible


func has_order_list() -> bool:
	return _orders != null and _orders.has_list()


## The computer's own firewall. `device` is the computer from the state and `near` its network, as "192.168.1.0/24". It is there when the second update is in and the
## computer has been restarted, and goes when the update does.
func set_guard(device: Dictionary, near: String) -> void:
	if int(device.get("patch", 0)) < PcCare.safe() or bool(device.get("restart", false)):
		if _guard != null:
			_guard.detach()
			_guard = null
		return
	if _guard == null:
		_guard = GuardWindow.attach(self)
		_guard.guard_requested.connect(func(on: bool, open: Array) -> void: guard_requested.emit(on, open))
		_guard.undo_requested.connect(func() -> void: guard_undo_requested.emit())
		_guard.note_requested.connect(_on_note)
	_guard.show_state(device, near)


## The host's answer to what was asked in it.
func show_guard_result(reply: Dictionary) -> void:
	if _guard != null:
		_guard.show_result(reply)


## What is at the other end of the blue cable, if there is one in this computer. The program is here for as long as it is. A window that is open when the
## cable goes says so, and goes when it is closed.
func set_terminal(state: Dictionary, pc_id: String) -> void:
	if _terminal == null:
		if TerminalWindow.box_at(state, pc_id) == "":
			return
		_terminal = TerminalWindow.attach(self)
		_terminal.commands_wanted.connect(func(commands: Array) -> void: terminal_commands_wanted.emit(commands))
		_terminal.note_requested.connect(_on_note)
		_terminal.used.connect(_on_terminal_used)
	_terminal.set_state(state, pc_id)
	_on_terminal_used()


## The window, or null while this computer has no such program.
func terminal() -> TerminalWindow:
	return _terminal


func _on_terminal_used() -> void:
	if _terminal != null and not _terminal.visible and not _terminal.has_cable():
		_terminal.detach()
		_terminal = null
	_paint_tasks()
	terminal_used.emit()


## Whether Terminal is the window that lies over the others, and so the only one in use.
func _terminal_is_used() -> bool:
	return _terminal != null and _terminal.visible and is_in_front(_terminal)


func _paint_tasks() -> void:
	for key: String in _tasks:
		_paint_task(key, false)
	if _terminal != null:
		_terminal.paint_task()


## The window, or null while this computer has no firewall.
func guard_window() -> GuardWindow:
	return _guard


## The server as the game knows it: devices.server. It shows once the window is connected.
func show_server(device: Dictionary) -> void:
	_server_device = device.duplicate(true)
	if _server != null:
		_server.show_server(device)


## The second server, devices.server2, or {} without one. It has a page of its own in the same window.
func show_second_server(device: Dictionary) -> void:
	_second_device = device.duplicate(true)
	if _server != null:
		_server.show_second(_second_device)


## What the lamps in the office ask for, from the host's state of the firm. The page for them is there as soon as there are lamps.
func show_watches(firm: Dictionary) -> void:
	_watch_on = ServerWindow.WatchWindow.is_wanted(firm)
	_watches = ((firm.get("care", {}) as Dictionary).get("watches", []) as Array).duplicate(true)
	if _server != null:
		_server.show_watches(_watch_on, _watches)


func show_watch_result(id: int, reply: Dictionary) -> void:
	if _server != null:
		_server.show_watch_result(id, reply)


## Whom a machine can be for: [{"id", "name"}], the customers who have written. While
## it is empty the Server window says nothing about whose a machine is.
func set_customers(customers: Array) -> void:
	_customers = customers.duplicate(true)
	if _server != null:
		_server.set_customers(_customers)


## The answer to Connect: a connect result, bare or as {"connect": result}.
func show_server_connect(result: Dictionary) -> void:
	if _server != null:
		_server.show_connect(result)


## The host's answer to a new, changed, started, stopped or deleted machine.
func show_server_result(reply: Dictionary) -> void:
	if _server != null:
		_server.show_result(reply)


## What the Mail window holds: a list of {"id", "from", "subject", "date", "lines": [..]},
## with "reply" for an answer to write and "actions" [{"id", "text"}] for other buttons. An
## action with "words" is an answer that is sent as it stands: the words are shown above its
## button. "sent" {"text", "time"} is the answer that went, and stands under the letter. A
## mail with "unread": true has a closed envelope and is in bold until it has been opened.
## The list keeps the order it is given in, the newest last. The mail that is open stays
## open, whatever comes or goes round it.
func set_mail(mails: Array) -> void:
	if mails == _mails:
		return
	var had: Dictionary = {}
	for mail: Variant in _mails:
		had[_mail_key(mail as Dictionary)] = true
	var open: Dictionary = _mails[_mail_at] as Dictionary if not _mails.is_empty() else {}
	var newest: int = -1
	for index: int in mails.size():
		if not had.has(_mail_key(mails[index] as Dictionary)):
			newest = index
	if _mails.is_empty():
		_mail_picked = false
		_mail_at = _newest(mails)
		newest = _mail_at
	else:
		var found: int = mails.find_custom(func(mail: Dictionary) -> bool: return _mail_key(mail) == _mail_key(open))
		_mail_writing = _mail_writing and found >= 0
		_mail_at = found if found >= 0 else clampi(_mail_at, 0, maxi(mails.size() - 1, 0))
		if newest >= 0 and not _mail_picked and not _mail_writing and (_away or _active != "mail"):
			# Nobody is reading and nobody has chosen, so the list is at what has just come.
			_mail_at = _newest(mails)
			newest = _mail_at
		elif found < 0 and newest < 0:
			newest = _mail_at
	_mails = mails.duplicate(true)
	# An answer that is being written stays open as long as its mail can be answered.
	_mail_writing = _mail_writing and (_mails[_mail_at] as Dictionary).has("reply")
	if _mail_list != null:
		_fill_mail()
		if newest >= 0:
			_show_mail_row.call_deferred(newest)


func _mail_key(mail: Dictionary) -> String:
	return str(mail["id"]) if mail.has("id") else "%s|%s|%s" % [mail.get("from", ""), mail.get("subject", ""), mail.get("date", "")]


func _newest_unread(mails: Array) -> int:
	return mails.rfind_custom(func(mail: Dictionary) -> bool: return bool(mail.get("unread", false)))


## The newest mail nobody has read, or else the newest of them all.
func _newest(mails: Array) -> int:
	var unread: int = _newest_unread(mails)
	return unread if unread >= 0 else maxi(mails.size() - 1, 0)


## Open a web page over the other windows: see PageWindow.show_page().
func show_page(page: Dictionary) -> void:
	close_page()
	_page = PageWindow.new()
	_page.add_theme_stylebox_override("panel", _raised(FRAME))
	add_child(_page)
	_page.build(Rect2(EDGE, EDGE, size.x - EDGE * 2.0, size.y - TASKBAR - EDGE * 2.0))
	_style_scroll_bar(_page.scroll_bar())
	var bar := ColorRect.new()
	bar.color = TITLE
	bar.position = Vector2(6, 6)
	bar.size = Vector2(_page.size.x - 12.0, 38)
	_page.add_child(bar)
	bar.add_child(_label(str((page["words"] as Dictionary)["title"]), _ui_bold, 22, Color.WHITE, Vector2(10, 5)))
	var close: Button = _button("Close", Rect2(bar.size.x - 113.0, 3, 110, 32))
	close.pressed.connect(close_page)
	bar.add_child(close)
	_page.add_child(_label("Address", _ui_font, 20, INK, Vector2(14, 53)))
	var address := Panel.new()
	address.add_theme_stylebox_override("panel", _sunken(FIELD, FRAME_DARK))
	address.position = Vector2(100, 49)
	address.size = Vector2(_page.size.x - 112.0, 36)
	_page.add_child(address)
	address.add_child(_label("http://%s/" % str(page["ip"]), _ui_font, 20, INK, Vector2(10, 5)))
	_page.show_page(page)


func close_page() -> void:
	if _page != null:
		remove_child(_page)
		_page.queue_free()
		_page = null


## The player has got up. Whoever sits down next to read a new mail finds the list at that one,
## and not at the one that was left on the screen.
func leave() -> void:
	close_page()
	_away = true


## It lost its power. What was typed and not saved is gone, and it comes up as it does every
## time it is switched on. The settings and the mail are on its disk.
func restart() -> void:
	close_page()
	if _guard != null:
		_guard.close()
	if _terminal != null:
		_terminal.forget()
	if _windows.is_empty():
		return
	_lines.clear()
	_history.clear()
	_history_at = 0
	_input.clear()
	_waiting.clear()
	_why.visible = false
	_print_line("Type help to see the commands.")
	_print_line("")
	_active = "console"
	if _server != null:
		_server.forget()
		_bring_forward("console")
	_set_busy(false)
	_revert()
	_mail_writing = false
	_mail_picked = false
	_away = true
	if _windows.has("mail"):
		_fill_mail()
	_show_attention()


## The answer to nslookup: a result in the shape of a ping result, or {"lookup": that}.
func show_lookup(result: Dictionary) -> void:
	var answer: Dictionary = result.get("lookup", result) as Dictionary
	if not answer.has("code"):
		# The command itself was refused, for example something that is not a name.
		_print_line(str(answer.get("text", "That did not work.")))
		_print_line("")
		_set_busy(false)
		return
	var asked: String = str(answer.get("name", ""))
	if asked == "":
		asked = str(answer.get("target", ""))
	_print_line("Asking %s for %s:" % [str(_current["dns"]) if _current["dns"] != "" else "the DNS server", asked])
	await get_tree().create_timer(PING_STEP).timeout
	if str(answer.get("resolved", "")) != "":
		_print_line("  Name . . . : " + asked)
		_print_line("  Address  . : " + str(answer.get("resolved", "")))
	else:
		_print_line("  " + str(answer.get("title", "No answer.")))
		_why.visible = true
	_print_line("")
	_set_busy(false)


## The answer to Apply: {"ok", "text", "field"}.
func show_apply_result(result: Dictionary) -> void:
	_clear_marks()
	if result.get("ok", false) and _is_auto():
		_say_auto()
	elif result.get("ok", false):
		_status.text = "There is no address now. Fill in IP address and Subnet mask, then Apply."
		if _current["ip"] != "":
			_status.text = "OK. This PC is %s." % _current["ip"]
			var span: String = _network_span()
			if span != "":
				_status.text += " With mask %s its network is %s." % [_current["mask"], span]
			var helpers := PackedStringArray()
			if str(_current.get("gateway", "")) != "":
				helpers.append("Gateway %s" % _current["gateway"])
			if _fields.has("dns") and str(_current.get("dns", "")) != "":
				helpers.append("DNS server %s" % _current["dns"])
			if not helpers.is_empty():
				_status.text += " %s." % ", ".join(helpers)
		_status.add_theme_color_override("font_color", GOOD if _current["ip"] != "" else BAD)
		if str(result.get("taken_by", "")) != "":
			_status.text = "Set, but %s has %s too. Two machines can't share an address." % [result["taken_by"], _current["ip"]]
			_status.add_theme_color_override("font_color", BAD)
	else:
		var field: String = result.get("field", "")
		if _marks.has(field):
			_marks[field].text = "X"
			_fields[field].grab_focus()
		_status.text = "Not set. " + str(result.get("text", ""))
		_status.add_theme_color_override("font_color", BAD)


## What came of asking for an address once more, in the settings and in the command prompt.
func show_renewed(result: Dictionary) -> void:
	if bool(result.get("ok", false)):
		_lock_fields()
		_say_auto()
		if str(_current["ip"]) != "":
			_print_settings()
		else:
			_print_line(str(Loose.page_words("pc")["none"]))
			_print_line("")
		return
	_print_line(str(result.get("text", "")))
	_print_line("")


## The answer to a ping. Prints it line by line, the way the real thing arrives.
func show_ping(result: Dictionary) -> void:
	if not result.has("code"):
		# The command itself was refused, for example a target that is not an address.
		_print_line(str(result.get("text", "That did not work.")))
		_print_line("")
		_set_busy(false)
		return
	_why.text = "Why? Show the trace"
	var target: String = result.get("target", "")
	var resolved: String = str(result.get("resolved", ""))
	if resolved != "":
		# A name was looked up first. The replies come from the address it led to.
		var asked: String = str(result.get("name", ""))
		_print_line("Pinging %s [%s]:" % [asked if asked != "" else target, resolved])
		target = resolved
	else:
		_print_line("Pinging %s:" % target)
	if result["code"] in ["NO_DNS_SERVER", "DNS_NO_ANSWER", "NAME_NOT_FOUND"]:
		# No number, so there was nowhere to send anything.
		await get_tree().create_timer(PING_STEP).timeout
		_print_line("  Could not find host %s." % str(result.get("name", target)))
		_print_line("  " + str(result.get("title", "")) + ".")
		_why.visible = true
	elif result["code"] == "OK":
		var times: Array = result.get("times_ms", [1, 1, 1, 1])
		for i: int in 4:
			await get_tree().create_timer(PING_STEP).timeout
			var ms: int = int(times[i]) if i < times.size() else 1
			_print_line("  Reply from %s: time%s" % [target, "<1ms" if ms < 1 else "=%dms" % ms])
		_print_line("  4 sent, 4 received.")
		# A reply from outside went through the router's address translation. The trace
		# shows where, so it is offered for a ping that worked too.
		if bool(result.get("internet", false)):
			_why.text = "Show the trace"
			_why.visible = true
	else:
		await get_tree().create_timer(PING_STEP).timeout
		_print_line("  " + str(result.get("title", "No reply.")))
		_print_line("  4 sent, 0 received.")
		_why.visible = true
	_print_line("")
	_set_busy(false)


## How long there is between two answers when so many were asked for.
static func count_step(count: int) -> float:
	return clampf(COUNT_SECONDS / maxi(count, 1), COUNT_STEP_MIN, PING_STEP)


## A ping with a count begins. Every answer comes by itself with show_one().
func begin_count(result: Dictionary) -> void:
	_counting = true
	_stop = false
	var asked: String = str(result.get("name", ""))
	var resolved: String = str(result.get("resolved", ""))
	_print_line("Pinging %s%s:" % [asked if asked != "" else str(result["target"]), " [%s]" % resolved if resolved != "" else ""])
	_print_line("Ctrl+C stops it.")


func show_one(result: Dictionary, number: int) -> void:
	if str(result["code"]) != "OK":
		_print_line("%5d  no reply" % number)
		return
	var target: String = str(result["resolved"]) if str(result.get("resolved", "")) != "" else str(result["target"])
	# The first one of a ping is slower than the others.
	var times: Array = result.get("times_ms", [])
	var ms: int = 1 if times.is_empty() else int(times[0 if number == 1 else 1 + number % maxi(times.size() - 1, 1)])
	_print_line("%5d  reply from %s: time%s" % [number, target, "<1ms" if ms < 1 else "=%dms" % ms])


## The lines at the end, as a real one has them. `last_lost` is what became of the last one that did not come back, or {}.
func end_count(sent: int, received: int, last_lost: Dictionary) -> void:
	if _stop:
		_print_line("^C")
	if received == 0 and not last_lost.is_empty():
		_print_line("  " + str(last_lost.get("title", "No reply.")))
	_print_line("  %d sent, %d received, %d%% lost." % [sent, received, lost_percent(sent, received)])
	_print_line("")
	_why.text = "Why? Show the trace"
	_why.visible = not last_lost.is_empty()
	_counting = false
	_set_busy(false)


## Never 0 when one was lost, and never 100 when one came back.
static func lost_percent(sent: int, received: int) -> int:
	if received >= sent:
		return 0
	return 100 if received == 0 else clampi(roundi(100.0 * (sent - received) / sent), 1, 99)


## A ping with a count is going on.
func is_counting() -> bool:
	return _counting


## The player has pressed Ctrl+C.
func is_stopped() -> bool:
	return _stop


func focus_console() -> void:
	_bring_forward("console")
	_input.grab_focus()


## Which window the player should be looking at now: "settings", "console" or "" for
## neither ("mail" and "server" too, once they exist). For "settings", `field` is the one to fill in:
## "ip", "mask", "gateway" or "dns".
## The window calls for attention until the player is in it.
func set_attention(window: String, field: String = "") -> void:
	var wanted_window: String = window if _bars.has(window) else ""
	var wanted_field: String = field if wanted_window == "settings" and (_fields.has(field) or (field == "auto" and _from_network != null)) else ""
	if wanted_window == _wanted_window and wanted_field == _wanted_field:
		return
	_wanted_window = wanted_window
	_wanted_field = wanted_field
	_show_attention()


## Put the cursor where the current step happens: the wanted field, or the command line.
func focus_wanted() -> void:
	if _terminal != null and _terminal.visible:
		if not _new_mail_waits and _wanted_window != "mail":
			# It lies over the others, and whoever sits down again goes on where they were.
			_terminal.open()
			_away = false
			return
		_terminal.close()
	if _new_mail_waits:
		# It came while a paper lay in front of the screen, which has just been put away.
		_new_mail_waits = false
		_use_mail()
		_show_mail_row(_mail_at)
		return
	if _away and _bars.has("mail"):
		_open_unread()  # what has come since goes before the old mail that was left open
	if _wanted_window == "settings":
		_focus_settings(_wanted_field)
	elif _wanted_window == "mail" and _bars.has("mail"):
		if _away or _active != "mail":
			_open_unread()
		_use_mail()
	elif _server != null and (_wanted_window == "server" or (_wanted_window == "" and _active == "server")):
		_use_server()
	else:
		focus_console()
	if _away and _mail_list != null and _mail_rows.get_child_count() > 0:
		# What came last is what is new, also when an old mail is still the open one.
		var last: int = _mail_rows.get_child_count() - 1
		_show_mail_rows(_mail_at if _newest_unread(_mails) == _mail_at else last, last)
	_away = false


## With guidance off the screen never points at anything.
func set_guidance(on: bool) -> void:
	_guidance = on
	_show_attention()


## The time on the task bar, in minutes after midnight: 970 is 16:10.
func set_clock(minutes: int) -> void:
	var of_day: int = posmod(minutes, 24 * 60)
	@warning_ignore("integer_division")
	_clock_label.text = "%02d:%02d" % [of_day / 60, of_day % 60]


# ---------------------------------------------------------------------------
# Building

func _build() -> void:
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.position = -position
	black.size = size + position * 2.0 + Vector2(0, 200)
	black.show_behind_parent = true
	add_child(black)
	var desktop := ColorRect.new()
	desktop.color = DESKTOP
	desktop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(desktop)
	var w: float = size.x
	var h: float = size.y

	# Network settings, on the left.
	var net: Panel = _window("settings", "static_address")
	_field_row(net, "ip", "IP address", 0)
	_field_row(net, "mask", "Subnet mask", 1)
	_field_row(net, "gateway", "Default gateway", 2)
	_status = _label("", _ui_font, 20, INK, Vector2(18, 276))
	_status.size = Vector2(416, 140)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	net.add_child(_status)
	_apply = _button("Apply", Rect2(18, 434, 150, 46))
	_apply.pressed.connect(_on_apply)
	net.add_child(_apply)
	_revert_button = _button("Revert", Rect2(182, 434, 150, 46))
	_revert_button.pressed.connect(_revert)
	net.add_child(_revert_button)
	_ask_again = _button("Ask again", Rect2(346, 434, 96, 46))
	_ask_again.pressed.connect(func() -> void: renew_requested.emit())
	_ask_again.visible = false
	net.add_child(_ask_again)

	# Command prompt, on the right.
	var prompt: Panel = _window("console", "ping")
	_console_back = ColorRect.new()
	_console_back.color = CONSOLE_BACK
	_console_back.mouse_filter = Control.MOUSE_FILTER_PASS  # a click anywhere in the window reaches it
	_console_back.position = Vector2(6, 50)
	prompt.add_child(_console_back)
	_output = RichTextLabel.new()
	_output.position = Vector2(12, 8)
	_output.scroll_following = true
	_output.bbcode_enabled = false
	_output.selection_enabled = false
	_output.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_output.add_theme_font_override("normal_font", _mono_font)
	_output.add_theme_font_size_override("normal_font_size", 24)
	_output.add_theme_color_override("default_color", CONSOLE_TEXT)
	_console_back.add_child(_output)
	_why = _button("Why? Show the trace", Rect2(12, 0, 290, 42))
	_why.visible = false
	_why.pressed.connect(_on_why)
	_console_back.add_child(_why)
	_prompt_label = _label(host_name + ">", _mono_font, 24, CONSOLE_TEXT, Vector2(12, 0))
	_console_back.add_child(_prompt_label)
	_input = LineEdit.new()
	# Enter must not end the typing: the next key belongs in the same place.
	_input.keep_editing_on_text_submit = true
	_input.add_theme_font_override("font", _mono_font)
	_input.add_theme_font_size_override("font_size", 24)
	_input.add_theme_color_override("font_color", CONSOLE_TEXT)
	# A block for a cursor, as a console has.
	_input.add_theme_color_override("caret_color", Color(CONSOLE_TEXT, 0.8))
	_input.add_theme_constant_override("caret_width", 13)
	_input.caret_blink_interval = 0.5
	var none := StyleBoxEmpty.new()
	_input.add_theme_stylebox_override("normal", none)
	_input.add_theme_stylebox_override("focus", none)
	_input.add_theme_stylebox_override("read_only", none)
	_input.caret_blink = true
	_input.context_menu_enabled = false
	_input.max_length = 60
	_input.text_submitted.connect(_on_command)
	_input.gui_input.connect(_on_console_key)
	_input.text_changed.connect(_on_typed)
	_console_back.add_child(_input)

	# Taskbar.
	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", _raised(FRAME))
	bar.position = Vector2(0, h - 46)
	bar.size = Vector2(w, 46)
	add_child(bar)
	_task_bar = bar
	bar.child_entered_tree.connect(func(_button_there: Node) -> void: fit_tasks.call_deferred())
	var stand: Button = _button(leave_text, Rect2(6, 5, 150, 36))
	stand.name = "Leave"
	stand.pressed.connect(_on_stand)
	bar.add_child(stand)
	bar.add_child(_label(host_name, _ui_font, 20, INK, Vector2(176, 10)))
	_clock_label = _label("", _ui_font, 20, INK, Vector2(w - 74, 10))
	bar.add_child(_clock_label)
	set_clock(DAY_START)
	_fit_features()


## Add or take away what set_features() names, then put every window where it belongs.
func _fit_features() -> void:
	var net: Panel = _windows["settings"]
	if _features["auto"] and _from_network == null:
		_build_choice(net)
	elif not _features["auto"] and _from_network != null:
		for part: Control in [_from_network, _typed_in, _pointers["auto"]]:
			net.remove_child(part)
			part.queue_free()
		_from_network = null
		_typed_in = null
		_pointers.erase("auto")
		_lock_fields()
	if _features["dns"] and not _fields.has("dns"):
		_field_row(net, "dns", "DNS server", 3)
		_fields["dns"].text = str(_current["dns"])
	elif not _features["dns"] and _fields.has("dns"):
		for part: Variant in _field_parts["dns"]:
			net.remove_child(part as Node)
			(part as Node).queue_free()
		_field_parts.erase("dns")
		_fields.erase("dns")
		_marks.erase("dns")
		_pointers.erase("dns")
		if _wanted_field == "dns":
			_wanted_field = ""
	if _features["mail"] and not _windows.has("mail"):
		_build_mail()
	elif not _features["mail"] and _windows.has("mail"):
		remove_child(_windows["mail"])
		_windows["mail"].queue_free()
		_windows.erase("mail")
		_bars.erase("mail")
		_titles.erase("mail")
		_mail_list = null
		_mail_actions.clear()
		_mail_quotes.clear()
		_mail_shown = []
		if _active == "mail":
			_active = "console"
		if _wanted_window == "mail":
			_wanted_window = ""
	if _features.has("orders") and _orders == null:
		var window: Panel = _window("orders", "")
		_orders = OrderWindow.new()
		_orders.setup(_ui_font, _ui_bold)
		window.add_child(_orders)
	if _features["server"] and _server == null:
		_build_server()
	elif not _features["server"] and _server != null:
		_remove_server()
	_place_windows()
	_show_attention()


## Network settings top left, the command prompt beside it. Mail, when it is there, lies
## across the bottom and the two above give it the room. While it is in use it reaches up
## over their lower half (see _place_mail). Server covers all three.
func _place_windows() -> void:
	var w: float = size.x
	var bottom: float = size.y - TASKBAR - EDGE
	var mail: bool = _windows.has("mail")
	var settings_height: float = 500.0 + (FIELD_STEP if _fields.has("dns") else 0.0)
	var top_height: float = SHARED_HEIGHT if mail or _orders != null else bottom - EDGE
	_place_window("settings", Rect2(EDGE, EDGE, SETTINGS_WIDTH, settings_height))
	var below_fields: float = 64.0 + FIELD_STEP * float(_fields.size())
	_apply.position.y = below_fields + 154.0
	_revert_button.position.y = below_fields + 154.0
	_ask_again.position.y = below_fields + 154.0
	# With the choice above them the fields stand closer, and the window keeps its size.
	var first: float = 126.0 if _features["auto"] else 64.0
	var step: float = 64.0 if _features["auto"] else FIELD_STEP
	var at_row: int = 0
	for key: String in FIELD_ORDER:
		if _fields.has(key):
			var y: float = first + step * float(at_row)
			for index: int in 4:
				(_field_parts[key][index] as Control).position.y = y + (0.0 if index == 0 else (26.0 if _features["auto"] else 28.0))
			at_row += 1
	_status.position.y = first + step * float(at_row) + (7.0 if _features["auto"] else -4.0)
	_status.size.y = _apply.position.y - _status.position.y - 10.0 if _features["auto"] else 140.0
	_status.add_theme_font_size_override("font_size", 18 if _features["auto"] else 20)

	var console := Rect2(EDGE * 2.0 + SETTINGS_WIDTH, EDGE, w - EDGE * 3.0 - SETTINGS_WIDTH, top_height)
	_place_window("console", console)
	var back: Vector2 = console.size - Vector2(12, 56)
	_console_back.size = back
	_output.size = back - Vector2(24, 112)
	_why.position.y = back.y - 100.0
	_prompt_label.position.y = back.y - 44.0
	var prompt_width: float = 15.0 * float(host_name.length() + 2)
	_input.position = Vector2(12.0 + prompt_width, back.y - 50.0)
	_input.size = Vector2(back.x - 40.0 - prompt_width, 40)

	if mail:
		_place_mail()
	if _orders != null:
		var strip := Rect2(EDGE, EDGE * 2.0 + SHARED_HEIGHT, w - EDGE * 2.0, bottom - EDGE * 2.0 - SHARED_HEIGHT)
		_place_window("orders", strip)
		_orders.position = Vector2(6, 48)
		_orders.size = strip.size - Vector2(12, 54)
	if _server != null:
		var whole := Rect2(EDGE, EDGE, w - EDGE * 2.0, bottom - EDGE)
		_place_window("server", whole)
		_note_buttons["server"].position.x -= 42.0
		_minimise.position = Vector2(whole.size.x - 12.0 - 40.0, 3)
		_server.position = Vector2(6, 46)
		_server.place(whole.size - Vector2(12, 52))
	fit_tasks()


# ---------------------------------------------------------------------------
# The task bar

## The place of this program's button on the task bar. They stand from left to right in the order of SLOT_ORDER, never over each other and never as far as the
## clock. Asked again it is the same place, as long as nothing has come or gone.
func task_slot(key: String, width: float) -> Rect2:
	if not _slots.has(key):
		_slots[key] = {"button": null}
	_slots[key]["width"] = width
	return _slot_places()[key]


## Put a program's button there. Hide or show it with show_task(), and take it away with drop_task().
func hang_task(key: String, button: Button, width: float) -> void:
	task_slot(key, width)
	_slots[key]["button"] = button
	_task_bar.add_child(button)
	fit_tasks()


func show_task(key: String, is_shown: bool) -> void:
	var button: Button = _button_of(key)
	if button != null and button.visible != is_shown:
		button.visible = is_shown
		fit_tasks()


## Nothing else lies over any part of this window.
func is_in_front(window: Control) -> bool:
	for other: Node in get_children().slice(window.get_index() + 1):
		if other is Control and (other as Control).visible and (other as Control).get_rect().intersects(window.get_rect()):
			return false
	return true


func drop_task(key: String) -> void:
	var button: Button = _button_of(key)
	_slots.erase(key)
	if button != null:
		_task_bar.remove_child(button)
		button.queue_free()
	fit_tasks()


func _button_of(key: String) -> Button:
	return _slots[key]["button"] as Button if _slots.has(key) and is_instance_valid(_slots[key]["button"]) else null


func _is_slot_shown(key: String) -> bool:
	return _button_of(key) == null or _button_of(key).visible


func _slot_keys() -> Array:
	var out: Array = Array(SLOT_ORDER).filter(func(key: String) -> bool: return _slots.has(key))
	return out + _slots.keys().filter(func(key: String) -> bool: return not SLOT_ORDER.has(key))


## Where the first button after the computer's name can stand.
func _after_name() -> float:
	return 176.0 + _ui_font.get_string_size(host_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x


## The same, past a button that a program has hung there by itself, as Pictures does.
func _after_others() -> float:
	var at: float = _after_name() + 24.0
	for child: Node in _task_bar.get_children():
		var button := child as Button
		if button == null or not button.visible or button.position.x < _after_name() or _tasks.values().has(button) \
				or _slots.values().any(func(slot: Dictionary) -> bool: return is_same(slot["button"], button)):
			continue
		at = maxf(at, button.position.x + button.size.x + SLOT_GAP)
	return at


## The room the programs' buttons take beside those that come with the Server window.
func _slots_beside() -> float:
	return (SLOT_SHORT + SLOT_GAP) * float(_slot_keys().filter(_is_slot_shown).size()) if _server != null else 0.0


func _slot_places() -> Dictionary:
	var keys: Array = _slot_keys()
	var shown: Array = keys.filter(_is_slot_shown)
	var at: float = _after_others()
	var most: float = INF
	if _server != null:
		at = size.x - 88.0 - _slots_beside()
		most = SLOT_SHORT
	elif not shown.is_empty():
		if shown.size() >= 4:
			most = SLOT_NARROW
		var wanted: float = 0.0
		for key: String in shown:
			wanted += minf(float(_slots[key]["width"]), most) + SLOT_GAP
		if at + wanted - SLOT_GAP > size.x - SLOTS_END:
			most = minf(most, (size.x - SLOTS_END - at + SLOT_GAP) / float(shown.size()) - SLOT_GAP)
	var out: Dictionary = {}
	for key: String in keys:
		var wide: float = SLOT_SHORT if _server != null else minf(float(_slots[key]["width"]), most)
		out[key] = Rect2(at, 5, wide, 36)
		if shown.has(key):
			at += wide + SLOT_GAP
	return out


## Every button on the task bar where it belongs, after something has come or gone.
func fit_tasks() -> void:
	if _server != null:
		# A longer name than the garage's PCs have pushes the buttons along.
		var at: float = maxf(246.0, _after_name() + 16.0)
		var beside: float = _slots_beside()
		var each: float = (size.x - 88.0 - at - beside) / float(TASK_ORDER.size())
		for key: String in TASK_ORDER:
			_tasks[key].visible = _windows.has(key)
			_tasks[key].position = Vector2(at, 5)
			_tasks[key].size = Vector2(each - 6.0, 36)
			_tasks[key].add_theme_font_size_override("font_size", 20 if beside <= 0.0 else 16)
			at += each if _windows.has(key) else 0.0
	var places: Dictionary = _slot_places()
	for key: String in places:
		var button: Button = _button_of(key)
		if button != null:
			button.position = places[key].position
			button.size = places[key].size


## In use, Mail is tall enough to read a letter in. The title bars, the settings fields and
## the top of the prompt stay in sight above it, and a click on one of them brings that
## window back whole: Mail then keeps to the strip below the two.
func _place_mail() -> void:
	var top: float = MAIL_TOP if _active == "mail" else EDGE * 2.0 + SHARED_HEIGHT
	var rect := Rect2(EDGE, top, size.x - EDGE * 2.0, size.y - TASKBAR - EDGE - top)
	if _windows["mail"].get_rect() == rect:
		return
	_place_window("mail", rect)
	_mail_list.position = Vector2(6, 50)
	_mail_list.size = Vector2(MAIL_LIST_WIDTH, rect.size.y - 56.0)
	_mail_pane.position = Vector2(MAIL_LIST_WIDTH + 12.0, 50)
	_mail_pane.size = Vector2(rect.size.x - MAIL_LIST_WIDTH - 18.0, rect.size.y - 56.0)
	_mail_scroll.size = Vector2(MAIL_LIST_WIDTH - 4.0, _mail_list.size.y - 34.0)
	_mail_head.size.x = _mail_pane.size.x - 24.0
	_mail_subject.size.x = _mail_pane.size.x - 24.0
	_mail_rule.size = Vector2(_mail_pane.size.x - 24.0, 1)
	_mail_reply.position.x = 12.0
	_mail_cancel.position.x = 174.0
	_size_mail_body()
	_show_open_and_newest.call_deferred()


func _place_window(key: String, rect: Rect2) -> void:
	var window: Panel = _windows[key]
	window.position = rect.position
	window.size = rect.size
	_bars[key].size = Vector2(rect.size.x - 12.0, 38)
	if _note_buttons.has(key):
		_note_buttons[key].position = Vector2(rect.size.x - 12.0 - 152.0, 3)


## `key` is "settings", "console" or "mail". A click anywhere in the window that no
## control takes makes it the window in use. `note_id` is "" for a window with no note.
## _place_window() gives it its place and size.
func _window(key: String, note_id: String) -> Panel:
	var window := Panel.new()
	window.add_theme_stylebox_override("panel", _raised(FRAME))
	window.gui_input.connect(_on_window_input.bind(key))
	add_child(window)
	_windows[key] = window
	var bar := ColorRect.new()
	bar.color = TITLE
	bar.position = Vector2(6, 6)
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	window.add_child(bar)
	var title: Label = _label(str(WINDOW_TITLES[key]), _ui_bold, 22, Color.WHITE, Vector2(10, 5))
	bar.add_child(title)
	_bars[key] = bar
	_titles[key] = title
	if note_id != "":
		var note: Button = _button("Reality note", Rect2(0, 3, 148, 32))
		note.add_theme_font_size_override("font_size", 18)
		note.pressed.connect(_on_note.bind(note_id))
		bar.add_child(note)
		_note_buttons[key] = note
	return window


func _field_row(window: Panel, key: String, caption: String, row: int) -> void:
	var y: float = 64.0 + FIELD_STEP * float(row)
	var caption_label: Label = _label(caption, _ui_font, 20, INK, Vector2(18, y))
	window.add_child(caption_label)
	var edit := LineEdit.new()
	# Enter must not end the typing: the next key belongs in the same place.
	edit.keep_editing_on_text_submit = true
	edit.position = Vector2(18, y + 28)
	edit.size = Vector2(300, 38)
	edit.placeholder_text = "not set"
	edit.caret_blink = true
	edit.caret_blink_interval = 0.5
	edit.add_theme_constant_override("caret_width", 2)
	edit.context_menu_enabled = false
	edit.add_theme_font_override("font", _mono_font)
	edit.add_theme_font_size_override("font_size", 22)
	edit.add_theme_color_override("font_color", INK)
	edit.add_theme_color_override("font_placeholder_color", Color("8c887e"))
	edit.add_theme_color_override("caret_color", INK)
	edit.add_theme_stylebox_override("normal", _sunken(FIELD, FRAME_DARK))
	edit.add_theme_stylebox_override("focus", _sunken(FIELD, TITLE))
	Filter.attach(edit)
	edit.text_changed.connect(_on_typed)
	edit.text_changed.connect(func(_text: String) -> void: _take_back())
	edit.text_changed.connect(func(_text: String) -> void: typed.emit(key))
	edit.text_submitted.connect(_on_field_enter)
	window.add_child(edit)
	_fields[key] = edit
	var pointer := FieldPointer.new()
	pointer.font = _ui_bold
	pointer.position = Vector2(354, y + 28)
	pointer.visible = false
	window.add_child(pointer)
	_pointers[key] = pointer
	var mark: Label = _label("", _ui_bold, 26, BAD, Vector2(330, y + 28))
	window.add_child(mark)
	_marks[key] = mark
	_field_parts[key] = [caption_label, edit, pointer, mark]


func _label(text: String, font: Font, font_size: int, colour: Color, at: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	return label


func _button(text: String, rect: Rect2) -> Button:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", _ui_font)
	button.add_theme_font_size_override("font_size", 20)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_stylebox_override("normal", _raised(FRAME))
	button.add_theme_stylebox_override("hover", _raised(FRAME_LIGHT))
	button.add_theme_stylebox_override("pressed", _sunken(FRAME, FRAME_DARK))
	button.pressed.connect(_on_any_click)
	return button


func _raised(fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = FRAME_DARK
	box.set_border_width_all(2)
	box.border_width_top = 1
	box.border_width_left = 1
	return box


func _sunken(fill: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(2)
	box.content_margin_left = 8
	box.content_margin_right = 8
	return box


# ---------------------------------------------------------------------------
# Network settings

## Above the fields: from the network, or what is typed in below.
func _build_choice(net: Panel) -> void:
	var words: Dictionary = Loose.page_words("pc")
	_from_network = Radio.new(str(words["auto"]), _ui_font)
	_from_network.position = Vector2(18, 54)
	_typed_in = Radio.new(str(words["typed"]), _ui_font)
	_typed_in.position = Vector2(18, 86)
	var pointer := FieldPointer.new()
	pointer.font = _ui_bold
	pointer.position = Vector2(364, 51)
	pointer.visible = false
	net.add_child(pointer)
	_pointers["auto"] = pointer
	for radio: Radio in [_from_network, _typed_in]:
		net.add_child(radio)
		radio.pressed.connect(_on_choice.bind(radio == _from_network))
	_from_network.on = bool(_current.get("auto", false))
	_typed_in.on = not _from_network.on
	_lock_fields()
	if _is_auto():
		_say_auto()


func _on_choice(from_network: bool) -> void:
	_on_any_click()
	_bring_forward("settings")
	_from_network.on = from_network
	_typed_in.on = not from_network
	_clear_marks()
	_status.text = ""
	_lock_fields()
	if not from_network:
		_fields["ip"].grab_focus()
		_fields["ip"].caret_column = _fields["ip"].text.length()


func _is_auto() -> bool:
	return _from_network != null and bool(_current.get("auto", false))


## What the network gave cannot be typed over. What was typed stays in the fields.
func _lock_fields() -> void:
	var locked: bool = _from_network != null and _from_network.on
	_ask_again.visible = locked and _is_auto()
	for key: String in _fields:
		_fields[key].editable = not locked
		_fields[key].add_theme_stylebox_override("read_only", _sunken(FRAME, FRAME_DARK))
		_fields[key].add_theme_stylebox_override("focus", _sunken(FRAME, FRAME_DARK) if locked else _sunken(FIELD, TITLE))
		_fields[key].add_theme_color_override("font_uneditable_color", Color("4a473f"))


func _say_auto() -> void:
	var has: bool = str(_current["ip"]) != ""
	_status.text = str(Loose.page_words("pc")["got" if has else "none"]).format({"ip": _current["ip"]})
	if has and by_itself != "":
		_status.text = by_itself.format({"ip": _current["ip"]})
	elif has and lent != "":
		_status.text = lent.format({"ip": _current["ip"]})
	_status.add_theme_color_override("font_color", GOOD if has and by_itself == "" and lent == "" else BAD)


func _on_apply() -> void:
	_clear_marks()
	_status.text = ""
	if _from_network != null and _from_network.on:
		auto_requested.emit()
		return
	apply_requested.emit(_fields["ip"].text.strip_edges(), _fields["mask"].text.strip_edges(),
			_fields["gateway"].text.strip_edges(), _fields["dns"].text.strip_edges() if _fields.has("dns") else "")


func _on_field_enter(_text: String) -> void:
	key_typed.emit(true)
	_on_apply()


func _revert() -> void:
	if _fields.is_empty():
		return
	for key: String in _fields:
		_fields[key].text = _current[key]
	_clear_marks()
	_status.text = ""
	if _from_network != null:
		_from_network.on = _is_auto()
		_typed_in.on = not _from_network.on
		_lock_fields()
		if _is_auto() and _current.has("seen"):
			_say_auto()


## What was said about the old numbers goes when others are typed.
func _take_back() -> void:
	_clear_marks()
	_status.text = ""


func _clear_marks() -> void:
	for mark: Label in _marks.values():
		mark.text = ""


# ---------------------------------------------------------------------------
# Command prompt

func _on_command(text: String) -> void:
	key_typed.emit(true)
	if _busy:
		_waiting.append(text)
		_input.clear()
		return
	var line: String = text.strip_edges()
	_input.clear()
	_why.visible = false
	_print_line("%s> %s" % [host_name, line])
	if line == "":
		return
	_history.append(line)
	_history_at = _history.size()
	var words: PackedStringArray = line.split(" ", false)
	var command: String = words[0].to_lower()
	match command:
		"ping":
			var ask: Dictionary = read_ping(words)
			if ask.is_empty():
				_print_line("Use it like this: ping 192.168.1.20")
				_print_line("Or, to ask 50 times: ping -c 50 192.168.1.20")
				_print_line("")
			else:
				_set_busy(true)
				if int(ask["count"]) < 0:
					ping_requested.emit(str(ask["target"]))
				else:
					count_requested.emit(str(ask["target"]), int(ask["count"]))
		"nslookup" when _features["dns"]:
			if words.size() != 2:
				_print_line("Use it like this: nslookup stadsnat.example")
				_print_line("")
			else:
				_set_busy(true)
				lookup_requested.emit(words[1])
		"ipconfig":
			if words.size() == 1 or words[1].to_lower() == "/all":
				_print_settings()
			elif words[1].to_lower() == "/renew":
				renew_requested.emit()
			else:
				_print_line("Use it like this: ipconfig")
				_print_line("Or, to ask the network for an address again: ipconfig /renew")
				_print_line("")
		"help":
			_print_line("")
			if _features["dns"]:
				_print_line("   ping <address>   ask another device to answer")
				_print_line("   ping -c 50 <ip>  ask 50 times, and count")
				_print_line("   ping <name>      look the name up, then ask")
				_print_line("   nslookup <name>  ask which address a name has")
				_print_line("   ipconfig         show this PC's settings")
				_print_line("   ipconfig /renew  ask for an address again")
				_print_line("   cls              clear this window")
				_print_line("   help             show this list")
			else:
				_print_line("   ping <address>   ask another device to answer")
				_print_line("   ping -c 50 <ip>  ask 50 times, and count")
				_print_line("   ipconfig         show this PC's address")
				_print_line("   ipconfig /renew  ask for an address again")
				_print_line("   cls              clear this window")
				_print_line("   help             show this list")
			_print_line("")
		"cls":
			_lines.clear()
			_output.text = ""
		_:
			_print_line("'%s' is not a command here. Type help." % words[0])
			_print_line("")


func _print_settings() -> void:
	_print_line("")
	_print_line((" Address . . . . : " if by_itself == "" else " Own address . . : ") + _or_not_set(_current["ip"]))
	_print_line(" Subnet mask . . : " + _or_not_set(_current["mask"]))
	_print_line(" Gateway . . . . : " + _or_not_set(_current["gateway"]))
	if _features["dns"]:
		_print_line(" DNS server  . . : " + _or_not_set(_current["dns"]))
	if _network_span() != "":
		_print_line(" Network . . . . : " + _network_span())
	_print_line(" Cable . . . . . : " + ("link" if _current["link"] else "no link"))
	_print_line("")


## What was asked for: {"target", "count"}, where count is -1 when nothing was said about it, or {} when it cannot be read.
## The count may stand before the address or after it, and close to its letter, as on Linux.
static func read_ping(words: PackedStringArray) -> Dictionary:
	var target: String = ""
	var count: int = -1
	var at: int = 1
	while at < words.size():
		var word: String = words[at]
		if word.begins_with("-c"):
			var number: String = word.substr(2)
			if number == "" and at + 1 < words.size():
				at += 1
				number = words[at]
			if not number.is_valid_int():
				return {}
			count = clampi(number.to_int(), 0, 1000000)
		elif word.begins_with("-") or target != "":
			return {}
		else:
			target = word
		at += 1
	return {} if target == "" else {"target": target, "count": count}


func _or_not_set(value: String) -> String:
	return value if value != "" else "not set"


func _on_console_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_C and key.ctrl_pressed and _counting:
		_stop = true
		_input.accept_event()
	elif key.keycode == KEY_UP and _history.size() > 0:
		_history_at = maxi(_history_at - 1, 0)
		_input.text = _history[_history_at]
		_input.caret_column = _input.text.length()
		_input.accept_event()
	elif key.keycode == KEY_DOWN and _history.size() > 0:
		_history_at = mini(_history_at + 1, _history.size())
		_input.text = _history[_history_at] if _history_at < _history.size() else ""
		_input.caret_column = _input.text.length()
		_input.accept_event()


## A command is running and its answer is still being written.
func is_busy() -> bool:
	return _busy


func _set_busy(busy: bool) -> void:
	_busy = busy
	_prompt_label.text = "" if busy else host_name + ">"
	# An answer that arrives while another window is in use does not pull the prompt back.
	if not busy and _active == "console":
		_input.grab_focus()
	if not busy:
		_go_on_typed.call_deferred()


## What was typed ahead is done as soon as there is a prompt again, one line at a time. What has no Enter yet stays where it is.
func _go_on_typed() -> void:
	if _busy or _waiting.is_empty():
		return
	var line: String = _waiting[0]
	_waiting.remove_at(0)
	var half: String = _input.text
	_on_command(line)
	_input.text = half
	_input.caret_column = half.length()
	_go_on_typed.call_deferred()


func _print_line(text: String) -> void:
	_lines.append(text)
	if _lines.size() > 200:
		_lines = _lines.slice(_lines.size() - 200)
	_output.text = "\n".join(_lines)


func _on_why() -> void:
	why_requested.emit()


func _on_note(note_id: String) -> void:
	note_requested.emit(note_id)


func _on_stand() -> void:
	leave()
	stand_up_requested.emit()


func _on_typed(_text: String) -> void:
	key_typed.emit(false)


func _on_any_click() -> void:
	mouse_clicked.emit()


# ---------------------------------------------------------------------------
# Which window is in use, and which one is asking for attention

func _on_window_input(event: InputEvent, key: String) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if key == "console":
		_input.grab_focus()
		_input.edit()
	elif key == "server":
		_use_server()
	elif key == "mail":
		_use_mail()
		_windows["mail"].move_to_front()
	elif key == "orders":
		return  # there is nothing to do in it but read
	else:
		_focus_settings("")
	mouse_clicked.emit()


## The named field, or else the first one still empty, or else the address.
func _focus_settings(field: String) -> void:
	_bring_forward("settings")
	var chosen: String = field
	if not _fields.has(chosen):
		chosen = "ip"
		for key: String in FIELD_ORDER:
			if _fields.has(key) and _fields[key].text == "":
				chosen = key
				break
	_fields[chosen].grab_focus()
	_fields[chosen].caret_column = _fields[chosen].text.length()


func _on_focus_changed(control: Control) -> void:
	if control == _input:
		_active = "console"
	elif control is LineEdit and _fields.values().has(control):
		_active = "settings"
	elif _server != null and _server.is_ancestor_of(control):
		_active = "server"
	else:
		return
	_show_attention()


# ---------------------------------------------------------------------------
# Mail

func _build_mail() -> void:
	var window: Panel = _window("mail", "")
	_mail_list = Panel.new()
	_mail_list.add_theme_stylebox_override("panel", _sunken(FIELD, FRAME_DARK))
	_mail_list.mouse_filter = Control.MOUSE_FILTER_PASS
	window.add_child(_mail_list)
	var heads := ColorRect.new()
	heads.color = FRAME
	heads.position = Vector2(2, 2)
	heads.size = Vector2(MAIL_LIST_WIDTH - 4.0, 28)
	heads.mouse_filter = Control.MOUSE_FILTER_PASS
	_mail_list.add_child(heads)
	heads.add_child(_label("From and subject", _ui_font, 18, INK, Vector2(28, 2)))
	var sent: Label = _label("Sent", _ui_font, 18, INK, Vector2(MAIL_ROW.x - MAIL_SENT_WIDTH - 8.0, 2))
	sent.size = Vector2(MAIL_SENT_WIDTH, 24)
	sent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heads.add_child(sent)
	_mail_rows = VBoxContainer.new()
	_mail_rows.add_theme_constant_override("separation", 0)
	_mail_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mail_scroll = ScrollContainer.new()
	_mail_scroll.position = Vector2(2, 32)
	_mail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_scroll_bar(_mail_scroll.get_v_scroll_bar())
	_mail_list.add_child(_mail_scroll)
	_mail_scroll.add_child(_mail_rows)

	_mail_pane = Panel.new()
	_mail_pane.add_theme_stylebox_override("panel", _sunken(FIELD, FRAME_DARK))
	_mail_pane.mouse_filter = Control.MOUSE_FILTER_PASS
	window.add_child(_mail_pane)
	_mail_head = _label("", _ui_font, 18, FRAME_DARK, Vector2(12, 4))
	_mail_head.clip_text = true
	_mail_pane.add_child(_mail_head)
	_mail_subject = _label("", _ui_bold, 20, INK, Vector2(12, 28))
	_mail_subject.clip_text = true
	_mail_pane.add_child(_mail_subject)
	_mail_rule = ColorRect.new()
	_mail_rule.color = FRAME_DARK
	_mail_rule.position = Vector2(12, 58)
	_mail_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mail_pane.add_child(_mail_rule)
	_mail_body = RichTextLabel.new()
	_mail_body.position = Vector2(12, MAIL_TEXT_TOP)
	_mail_body.bbcode_enabled = false
	_mail_body.selection_enabled = false
	_mail_body.scroll_active = true
	_mail_body.focus_mode = Control.FOCUS_NONE
	_mail_body.add_theme_font_override("normal_font", _ui_font)
	_mail_body.add_theme_font_size_override("normal_font_size", 20)
	_mail_body.add_theme_color_override("default_color", INK)
	_mail_body.add_theme_constant_override("line_separation", 4)
	_mail_body.gui_input.connect(_on_window_input.bind("mail"))
	_style_scroll_bar(_mail_body.get_v_scroll_bar())
	_mail_pane.add_child(_mail_body)
	_mail_tried = _label("", _ui_bold, 18, BAD, Vector2(12, 0))
	_mail_tried.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mail_tried.visible = false
	_mail_pane.add_child(_mail_tried)
	_mail_reply = _button("Reply", Rect2(12, 0, 150, 40))
	_mail_reply.pressed.connect(_on_mail_reply)
	_mail_pane.add_child(_mail_reply)
	_mail_cancel = _button("Cancel", Rect2(174, 0, 150, 40))
	_mail_cancel.pressed.connect(_on_mail_cancel)
	_mail_pane.add_child(_mail_cancel)
	_fill_mail()


func _style_scroll_bar(scroll_bar: VScrollBar) -> void:
	scroll_bar.custom_minimum_size.x = 20.0
	scroll_bar.add_theme_stylebox_override("scroll", _sunken(SCROLL_TRACK, FRAME_DARK))
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		scroll_bar.add_theme_stylebox_override(state, _raised(FRAME_LIGHT))


## The other buttons of the open mail stand after Reply, and on a second row when they
## need it. "Why?" comes and goes with each try, so it stands last and its place is kept:
## no other button moves. An answer that is ready to go has its words in a block above its
## own button.
## While an answer is being written only Send and Cancel are there.
func _fill_mail_actions(mail: Dictionary) -> void:
	for button: Button in _mail_actions:
		_mail_pane.remove_child(button)
		button.queue_free()
	for quote: Panel in _mail_quotes.values():
		_mail_pane.remove_child(quote)
		quote.queue_free()
	_mail_actions.clear()
	_mail_quotes.clear()
	_mail_places.clear()
	_mail_tried.visible = false
	if _mail_writing or bool(mail.get("unread", false)):
		return
	_mail_tried.text = str(mail.get("tried", ""))
	_mail_tried.visible = _mail_tried.text != ""
	for entry: Variant in mail.get("actions", []) as Array:
		var action: Dictionary = entry as Dictionary
		var button: Button = _button(str(action.get("text", "")), Rect2(0, 0, 150, 40))
		button.pressed.connect(_on_mail_action.bind(str(mail.get("id", "")), str(action.get("id", "")), button))
		_mail_pane.add_child(button)
		_mail_actions.append(button)
		if str(action.get("id", "")).begins_with("point"):
			_mail_places[button] = int(action.get("place", _mail_places.size()))
		var words: String = _paragraphs(action.get("words", ""))
		if words != "":
			_mail_quotes[button] = _quote(words)


## The block with an answer that has not gone yet.
func _quote(words: String) -> Panel:
	var quote := Panel.new()
	var paper: StyleBoxFlat = _sunken(FRAME_LIGHT, FRAME_DARK)
	paper.border_width_left = 5
	quote.add_theme_stylebox_override("panel", paper)
	quote.mouse_filter = Control.MOUSE_FILTER_PASS
	var text := RichTextLabel.new()
	text.name = "Words"
	text.position = Vector2(14, QUOTE_PAD - 2.0)
	text.bbcode_enabled = false
	text.focus_mode = Control.FOCUS_NONE
	text.add_theme_font_override("normal_font", _ui_font)
	text.add_theme_font_size_override("normal_font_size", 19)
	text.add_theme_color_override("default_color", INK)
	text.add_theme_constant_override("line_separation", 0)  # closer than the letter, which needs the room
	_style_scroll_bar(text.get_v_scroll_bar())
	text.text = words
	text.gui_input.connect(_on_window_input.bind("mail"))
	quote.add_child(text)
	_mail_pane.add_child(quote)
	return quote


## A text, or a list of paragraphs, as one text with air between them.
func _paragraphs(text: Variant) -> String:
	var kept := PackedStringArray()
	for line: Variant in (text as Array if text is Array else [text]):
		if str(line).strip_edges() != "":
			kept.append(str(line))
	return "\n\n".join(kept)


## Sending changes which buttons there are. The second half of a double click must not press
## the one that has come to stand in the same place.
func _is_second_click(button: Button) -> bool:
	var rect: Rect2 = button.get_global_rect()
	var now: int = Time.get_ticks_msec()
	var second: bool = now - _pressed_at < DOUBLE_CLICK and rect.intersects(_pressed_rect)
	_pressed_at = now
	_pressed_rect = rect
	return second


func _on_mail_action(mail_id: String, action_id: String, button: Button) -> void:
	if _is_second_click(button):
		return
	_mail_picked = true
	_use_mail()
	mail_action.emit(mail_id, action_id)


## The text ends above the buttons when there are any. Every button has a place of its own that
## it keeps: to ask is at the bottom, with "Why?" after it, and what points a name is in the row
## over them. So nothing lands under the mouse when one of them comes or goes.
func _size_mail_body() -> void:
	var widest: float = _mail_pane.size.x - 24.0
	var plain: Array[Button] = []
	var foot: float = _mail_pane.size.y - 10.0
	for button: Button in _mail_actions:
		var text_width: float = _ui_font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		button.clip_text = true
		button.size = Vector2(clampf(text_width + 36.0, 150.0, maxf(widest, 150.0)), 40)
		if not _mail_quotes.has(button) and not _mail_places.has(button):
			plain.append(button)
	if _mail_reply.visible or not plain.is_empty():
		var spots: Array[Vector2] = []
		var x: float = 174.0 if _mail_reply.visible else 12.0
		var row: int = 0
		for button: Button in plain:
			if x > 12.0 and x + button.size.x > widest + 12.0:
				x = 12.0
				row += 1
			spots.append(Vector2(x, float(row) * 44.0))
			x += button.size.x + 12.0
		foot -= 40.0
		for index: int in plain.size():
			plain[index].position = Vector2(spots[index].x, foot - spots[index].y)
		foot -= 44.0 * float(row)
		_mail_reply.position.y = foot + 44.0 * float(row)
		_mail_cancel.position.y = foot + 44.0 * float(row)
		foot -= 4.0
	if not _mail_places.is_empty():
		var rows: int = 1
		for button: Button in _mail_places:
			var beside: float = 12.0 + float(_mail_places[button]) * (button.size.x + 12.0)
			var fits: bool = beside + button.size.x <= widest + 12.0
			button.position = Vector2(beside if fits else 12.0, foot - 40.0 - (0.0 if fits else 44.0 * float(_mail_places[button])))
			rows = maxi(rows, 1 if fits else _mail_places[button] + 1)
		foot -= 44.0 * float(rows)
	if _mail_tried.visible:
		_mail_tried.size = Vector2(widest, 0)
		_mail_tried.size.y = _mail_tried.get_minimum_size().y
		foot -= _mail_tried.size.y + 4.0
		_mail_tried.position.y = foot
		foot -= 4.0
	# In the low window the letter gives way to the answer, but never goes altogether.
	var line: float = _ui_font.get_height(20) + 4.0
	var letter: float = line * LETTER_LINES if _active == "mail" else 40.0
	for button: Button in _mail_quotes:
		foot -= 40.0
		button.position = Vector2(12, foot)
		var quote: Panel = _mail_quotes[button]
		var words: RichTextLabel = quote.get_node("Words") as RichTextLabel
		# Measured without a scroll bar, which would take some of the width.
		words.scroll_active = false
		words.size = Vector2(widest - 24.0, 40)
		var needs: float = float(words.get_content_height()) + QUOTE_PAD * 2.0
		var high: float = minf(needs, maxf(foot - 10.0 - MAIL_TEXT_TOP - letter, 48.0))
		words.scroll_active = high < needs
		words.size.y = high - QUOTE_PAD * 2.0 + 4.0
		quote.size = Vector2(widest, high)
		foot -= high + 4.0
		quote.position = Vector2(12, foot)
		foot -= 2.0
	# Whole lines only, so none of them is cut through at the bottom.
	_mail_body.size = Vector2(_mail_pane.size.x - 18.0, maxf(floorf((foot + 2.0 - MAIL_TEXT_TOP) / line), 1.0) * line)


## Open the answer to this mail. Nothing is sent before Send.
func _on_mail_reply() -> void:
	if _is_second_click(_mail_reply):
		return
	_mail_picked = true
	_use_mail()
	if not _mail_writing:
		_mail_writing = true
		_fill_mail()
		return
	_mail_writing = false
	mail_reply_sent.emit(str((_mails[_mail_at] as Dictionary).get("id", "")))
	# If nobody took the answer, its mail is on show again with Reply under it.
	_fill_mail()


func _on_mail_cancel() -> void:
	if _is_second_click(_mail_cancel):
		return
	_mail_writing = false
	_fill_mail()
	_use_mail()


func _fill_mail() -> void:
	_titles["mail"].text = _title_of("mail")
	if _tasks.has("mail"):
		_tasks["mail"].text = _title_of("mail")
	var scrolled: int = _mail_scroll.scroll_vertical
	for child: Node in _mail_rows.get_children():
		_mail_rows.remove_child(child)
		child.queue_free()
	for index: int in _mails.size():
		var mail: Dictionary = _mails[index] as Dictionary
		var row := Button.new()
		row.custom_minimum_size = MAIL_ROW
		row.focus_mode = Control.FOCUS_NONE
		row.tooltip_text = str(mail.get("subject", ""))
		var chosen: bool = index == _mail_at
		var fill := StyleBoxFlat.new()
		fill.bg_color = SELECTED if chosen else FIELD
		var lit := StyleBoxFlat.new()
		lit.bg_color = SELECTED if chosen else FRAME_LIGHT
		for box: StyleBoxFlat in [fill, lit]:
			box.border_width_bottom = 1
			box.border_color = FRAME
		row.add_theme_stylebox_override("normal", fill)
		row.add_theme_stylebox_override("pressed", fill)
		row.add_theme_stylebox_override("hover", lit)
		var ink: Color = Color.WHITE if chosen else INK
		var unread: bool = bool(mail.get("unread", false))
		var cells: PackedStringArray = [("> " if chosen else "") + str(mail.get("from", "")), str(mail.get("subject", "")), str(mail.get("date", ""))]
		# The mail on show also has a mark in front of it, so it is not told by colour alone.
		# Who and when on the first line, and the whole width of the second for the subject.
		var sent_at: float = MAIL_ROW.x - MAIL_SENT_WIDTH - 8.0
		var places: Array[Rect2] = [Rect2(26, 4, sent_at - 34.0, 24), Rect2(26, 28, MAIL_ROW.x - 34.0, 24), Rect2(sent_at, 4, MAIL_SENT_WIDTH, 24)]
		for column: int in cells.size():
			var cell: Label = _label(cells[column], _ui_font, 18, ink, places[column].position)
			if unread:
				cell.add_theme_font_override("font", _ui_bold)
			cell.clip_text = true
			cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			# Outside the tree a label still refuses to be narrower than its text.
			cell.set_deferred("size", places[column].size)
			if column == 2:
				cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(cell)
		if unread:
			var mark := Envelope.new()
			mark.name = "Unread"
			mark.ink = ink
			mark.paper = SELECTED if chosen else FIELD
			mark.position = Vector2(4, 9)
			row.add_child(mark)
		row.pressed.connect(_on_mail_row.bind(index))
		_mail_rows.add_child(row)
	_mail_scroll.set_deferred("scroll_vertical", scrolled)
	if _mails.is_empty():
		_mail_head.text = ""
		_mail_subject.text = "The inbox is empty."
		_mail_body.text = ""
		_mail_shown = []
		_mail_reply.visible = false
		_mail_cancel.visible = false
		_fill_mail_actions({})
		_size_mail_body()
		return
	var open: Dictionary = _mails[_mail_at] as Dictionary
	_mail_head.text = "From: %s     Sent: %s" % [str(open.get("from", "")), str(open.get("date", ""))]
	_mail_subject.text = str(open.get("subject", ""))
	var closed: bool = bool(open.get("unread", false)) and not _mail_writing
	_mail_reply.visible = open.has("reply") and not closed
	_mail_reply.text = "Send" if _mail_writing else "Reply"
	_mail_cancel.visible = _mail_writing
	if _mail_writing:
		_mail_head.text = "To: %s     Not sent yet" % str(open.get("from", ""))
		_mail_subject.text = "Re: " + str(open.get("subject", ""))
	_fill_mail_actions(open)
	_size_mail_body()
	if closed:
		_mail_body.text = "You have not read this mail yet. Click it in the list to open it."
		_mail_shown = []
		return
	var sent: Dictionary = {} if _mail_writing else open.get("sent", {}) as Dictionary
	var shown: Array = [_mail_key(open), _mail_writing, _paragraphs(open.get("reply" if _mail_writing else "lines", [])), sent.duplicate()]
	if shown == _mail_shown:
		# Nothing in the letter is different, so whoever is reading keeps their place in it.
		return
	var just_sent: bool = not sent.is_empty() and _mail_shown.size() == 4 and _mail_shown[0] == shown[0] and (_mail_shown[3] as Dictionary).is_empty()
	_mail_shown = shown
	_mail_body.text = str(shown[2])
	if not sent.is_empty():
		_add_sent(sent)
	_mail_body.scroll_to_line(0)
	if just_sent:
		_show_sent.call_deferred()


## The player's own answer, in a box of its own under the letter it answered.
func _add_sent(sent: Dictionary) -> void:
	_mail_body.add_text("\n\n")
	_mail_body.push_table(1)
	_mail_body.set_table_column_expand(0, true)
	_mail_body.push_cell()
	_mail_body.set_cell_row_background_color(FRAME_LIGHT, FRAME_LIGHT)
	_mail_body.set_cell_border_color(FRAME_DARK)
	_mail_body.set_cell_padding(Rect2(14, 8, 14, 8))
	_mail_body.push_font(_ui_bold, 18)
	var time: String = str(sent.get("time", ""))
	_mail_body.add_text("You answered" + (", " + time if time != "" else ""))
	_mail_body.pop()
	_mail_body.add_text("\n" + _paragraphs(sent.get("text", "")))
	_mail_body.pop()
	_mail_body.pop()


## What has just been sent is what the player wants to see, also under a long letter.
func _show_sent() -> void:
	await get_tree().process_frame
	if _mail_list != null:
		_mail_body.get_v_scroll_bar().value = _mail_body.get_v_scroll_bar().max_value


## With more mails than the list has room for, this one is scrolled into view.
func _show_mail_row(index: int) -> void:
	_show_mail_rows(index, index)


## The list has got another height. The open mail and the newest one stay in sight, also when the newest lies below the open one and has been read.
## Without room for both it is the open one, but not while another window is in use and the newest has not been read.
func _show_open_and_newest() -> void:
	var last: int = _mails.size() - 1
	var is_new: bool = last >= 0 and _active != "mail" and bool((_mails[last] as Dictionary).get("unread", false))
	_show_mail_rows(last if is_new else _mail_at, last)


## `first` is in sight afterwards, and `also` as well when there is room for both. The list moves no further than it has to.
func _show_mail_rows(first: int, also: int) -> void:
	# The rows have no place of their own until the list has been laid out.
	await get_tree().process_frame
	if _mail_list == null:
		return
	var at: float = _mail_scroll.scroll_vertical
	for index: int in [also, first]:
		if index >= 0 and index < _mail_rows.get_child_count():
			var row: Rect2 = (_mail_rows.get_child(index) as Control).get_rect()
			at = clampf(at, row.end.y - _mail_scroll.size.y, maxf(row.position.y, row.end.y - _mail_scroll.size.y))
	_mail_scroll.scroll_vertical = ceili(at)


## The list goes to the newest mail nobody has read. An answer that is being written stays.
func _open_unread() -> void:
	var unread: int = _newest_unread(_mails)
	if unread < 0 or _mail_writing or bool((_mails[_mail_at] as Dictionary).get("unread", false)):
		return
	_mail_at = unread
	_mail_picked = false
	_fill_mail()
	_show_mail_row.call_deferred(_mail_at)


## Something has come that the player waits for: the newest one is chosen, in sight in the list, with Mail in front.
func show_new_mail() -> void:
	if not _bars.has("mail") or _mails.is_empty():
		return
	_mail_writing = false
	_mail_at = _newest(_mails)
	_mail_picked = true
	_fill_mail()
	_show_mail_row.call_deferred(_mail_at)
	_use_mail()
	_new_mail_waits = true


func _on_mail_row(index: int) -> void:
	# The first click of a double click may have moved the list. The second is not meant
	# for the row that is under the mouse now.
	if Time.get_ticks_msec() - _mail_grew_at < DOUBLE_CLICK:
		return
	if _active != "mail":
		_mail_grew_at = Time.get_ticks_msec()
	_mail_at = index
	_mail_picked = true
	_mail_writing = false
	_fill_mail()
	_show_mail_row.call_deferred(_mail_at)
	_use_mail()
	_mark_read()
	mouse_clicked.emit()


## Mail becomes the window in use. It has nowhere to type, so the cursor leaves the others.
func _use_mail() -> void:
	_bring_forward("mail")
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	_active = "mail"
	_away = false
	_show_attention()


## A mail is opened by a click on it in the list, never by itself: then the player knows that it has come.
func _mark_read() -> void:
	if _mail_at >= _mails.size() or not bool((_mails[_mail_at] as Dictionary).get("unread", false)):
		return
	(_mails[_mail_at] as Dictionary)["unread"] = false
	_fill_mail()
	mail_opened.emit(str((_mails[_mail_at] as Dictionary).get("id", "")))


# ---------------------------------------------------------------------------
# Server, and the task bar that comes with it

func _build_server() -> void:
	var window: Panel = _window("server", "vps")
	_server = ServerWindow.new()
	_server.set_features({"vlan": _tags, "port": _server_port, "door": _server_door})
	if not _server_data.is_empty():
		_server.use_data(_server_data)
	window.add_child(_server)
	_server.setup(self)
	_server.connect_requested.connect(func(ip: String) -> void: server_connect_requested.emit(ip))
	_server.connect_to_requested.connect(func(ip: String, port: int) -> void: server_connect_to_requested.emit(ip, port))
	_server.create_requested.connect(func(spec: Dictionary) -> void: machine_create_requested.emit(spec))
	_server.change_requested.connect(func(id: String, spec: Dictionary) -> void: machine_change_requested.emit(id, spec))
	_server.power_requested.connect(func(id: String, on: bool) -> void: machine_power_requested.emit(id, on))
	_server.delete_requested.connect(func(id: String) -> void: machine_delete_requested.emit(id))
	_server.why_requested.connect(_on_why)
	_server.note_requested.connect(_on_note)
	_server.watch_requested.connect(func(spec: Dictionary) -> void: watch_requested.emit(spec))
	_minimise = _button("_", Rect2(0, 3, 36, 32))
	_minimise.pressed.connect(func() -> void: _use_window(_before_server))
	_bars["server"].add_child(_minimise)
	for key: String in TASK_ORDER:
		var task: Button = _button(_title_of(key), Rect2(0, 5, 100, 36))
		task.alignment = HORIZONTAL_ALIGNMENT_LEFT
		task.clip_text = true
		task.pressed.connect(_on_task.bind(key))
		_task_bar.add_child(task)
		_tasks[key] = task
	_server.set_customers(_customers)
	if not _server_device.is_empty():
		_server.show_server(_server_device)
	_server.show_second(_second_device)
	_server.show_watches(_watch_on, _watches)
	_bring_forward(_active)


func _remove_server() -> void:
	_bring_forward("console")
	remove_child(_windows["server"])
	_windows["server"].queue_free()
	_windows.erase("server")
	_bars.erase("server")
	_titles.erase("server")
	_note_buttons.erase("server")
	for task: Button in _tasks.values():
		_task_bar.remove_child(task)
		task.queue_free()
	_tasks.clear()
	_server = null
	_server_device = {}
	if _active == "server":
		_active = "console"
	if _wanted_window == "server":
		_wanted_window = ""


## Server covers the desktop while it is in front. The other three share it.
func _bring_forward(key: String) -> void:
	close_page()
	if _server == null:
		return
	if key != "server":
		_before_server = key
	for other: String in _windows:
		_windows[other].visible = (other == "server") == (key == "server")


func _use_server() -> void:
	_bring_forward("server")
	_active = "server"
	_server.focus_first()
	_show_attention()


func _use_window(key: String) -> void:
	match key:
		"server":
			_use_server()
		"mail" when _windows.has("mail"):
			_use_mail()
		"settings":
			_focus_settings("")
		_:
			focus_console()


## A task button brings its window forward. Server is put away with the button in its own corner:
## it is often open already when somebody sits down and presses it here.
func _on_task(key: String) -> void:
	if key == "mail" and _wanted_window == "mail" and _active != "mail":
		_open_unread()
	_use_window(key)
	if _windows.has(key):
		_windows[key].move_to_front()
	_paint_tasks()


func _paint_task(key: String, calling: bool) -> void:
	var task: Button = _tasks[key]
	var used: bool = key == _active and not _terminal_is_used()
	var box: StyleBoxFlat = _sunken(TITLE_CALL if calling else FRAME_LIGHT, FRAME_DARK) if used or calling else _raised(FRAME)
	box.content_margin_left = 12.0
	var lit: StyleBoxFlat = box.duplicate() as StyleBoxFlat
	if not calling:
		lit.bg_color = FRAME_LIGHT
	task.add_theme_stylebox_override("normal", box)
	task.add_theme_stylebox_override("hover", lit)
	task.add_theme_stylebox_override("pressed", box)
	# The window in use is told by its sunken button and its heavier name.
	task.add_theme_font_override("font", _ui_bold if used else _ui_font)


## The first and last address of this PC's network, "" when it has no valid address.
func _network_span() -> String:
	var ip: int = Ip.parse(str(_current["ip"]))
	var mask: int = Ip.parse(str(_current["mask"]))
	if ip < 0 or mask < 0:
		return ""
	return "%s to %s" % [Ip.to_text(Ip.network_of(ip, mask)), Ip.to_text(Ip.broadcast_of(ip, mask))]


## The window's name. Mail also says how many have not been read.
func _title_of(key: String) -> String:
	var unread: int = 0
	if key == "mail":
		for mail: Variant in _mails:
			unread += 1 if bool((mail as Dictionary).get("unread", false)) else 0
	return str(WINDOW_TITLES[key]) + (", %d unread" % unread if unread > 0 else "")


func _calling() -> String:
	return _wanted_window if _guidance and _wanted_window != _active else ""


func _show_attention() -> void:
	if _bars.is_empty():
		return
	if _windows.has("mail"):
		_place_mail()
	window_used.emit()
	for key: String in _bars:
		_bars[key].color = TITLE if key == _active else TITLE_IDLE
		_titles[key].add_theme_color_override("font_color", Color.WHITE if key == _active else Color("e4e1d8"))
		_titles[key].text = _title_of(key)
	if _guidance and _wanted_window == "console":
		_titles["console"].text = "Command prompt  -  " + ("type here" if _active == "console" or not _windows.has("mail") else "click here to type")
	for key: String in _pointers:
		_pointers[key].visible = _guidance and _wanted_window == "settings" and key == _wanted_field
	for key: String in _tasks:
		_paint_task(key, false)
		_tasks[key].set_meta("lit", false)
	_call_clock = 0.0
	set_process(_calling() != "")


## The wanted window's title bar flashes twice and rests, the way a 2008 desktop asks
## for you. It stops as soon as the cursor is in that window.
func _process(delta: float) -> void:
	var calling: String = _calling()
	if calling == "":
		set_process(false)
		return
	_call_clock = fmod(_call_clock + delta, CALL_CYCLE)
	var lit: bool = _call_clock < 0.38 or (_call_clock > 0.62 and _call_clock < 1.0)
	_bars[calling].color = TITLE_CALL if lit else TITLE_IDLE
	# Its title bar may be covered. Its button on the task bar never is.
	if _tasks.has(calling) and lit != bool(_tasks[calling].get_meta("lit", false)):
		_tasks[calling].set_meta("lit", lit)
		_paint_task(calling, lit)
	_titles[calling].add_theme_color_override("font_color", INK if lit else Color("e4e1d8"))


## One of two choices, with the round mark such windows had.
class Radio:
	extends Button

	var on: bool = false:
		set(value):
			on = value
			queue_redraw()

	func _init(words: String, font: Font) -> void:
		text = "       " + words
		size = Vector2(340, 30)
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		focus_mode = Control.FOCUS_NONE
		add_theme_font_override("font", font)
		add_theme_font_size_override("font_size", 20)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			add_theme_color_override(state, INK)
		for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func _draw() -> void:
		var middle := Vector2(11, size.y * 0.5 + 1.0)
		draw_circle(middle, 10.0, FIELD, true, -1.0, true)
		draw_arc(middle, 10.0, PI * 0.75, PI * 1.75, 20, FRAME_DARK, 2.5, true)
		draw_arc(middle, 10.0, -PI * 0.25, PI * 0.75, 20, Color("a5a196"), 1.5, true)
		if on:
			draw_circle(middle, 5.0, INK, true, -1.0, true)


## A pointer beside the field to fill in: an arrowhead and the word.
class FieldPointer:
	extends Control

	var font: Font

	func _init() -> void:
		size = Vector2(90, 38)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ink := Color("1b1a18")
		var mid: float = size.y * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(0, mid), Vector2(13, mid - 8), Vector2(13, mid + 8)]), ink)
		draw_line(Vector2(12, mid), Vector2(26, mid), ink, 3.0)
		if font != null:
			draw_string(font, Vector2(32, mid + 7), "here", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)


## A closed envelope: this mail has not been read.
class Envelope:
	extends Control

	var ink: Color = INK
	var paper: Color = FIELD

	func _init() -> void:
		size = Vector2(19, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 19, 14), ink, true)
		draw_rect(Rect2(2, 2, 15, 10), paper, true)
		draw_polyline(PackedVector2Array([Vector2(1, 2), Vector2(9.5, 8.5), Vector2(18, 2)]), ink, 2.0)
