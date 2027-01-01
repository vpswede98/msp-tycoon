class_name Router5Sheet
extends "res://ui/sheets/sheet.gd"
## The new router, on two pages. "Inside" is the side the PCs are on: one address and a
## mask. "Internet" is the other side: where its address comes from, what it has right
## now, and the switch for address translation.
##
## set_features() adds two things: on "Inside" the range of addresses the router hands
## out, and a third page, "From outside", with the firewall's rules. One rule says who may
## come in, at which port, and which machine it goes to. A third thing, a second internet
## address, gets a field on "Internet". Once it is typed in, every rule says which of the two
## addresses it is for.
##
## A router that can keep networks apart has a last page, "Networks": every network with its
## address, its port and what it hands out, and for each which others it may start
## connections to.
##
## In the autumn of 2008 three things are added, each when the state or the game says that it is there: on "Inside" who can
## open this page and with which password, on "From outside" the way to the printed log, and on "Networks" which ports get
## through from one network to another.
##
## The sheet only asks. The host decides, and the game answers with show_result() and a
## fresh show_router().

signal lan_requested(ip: String, mask: String)
## `mode` is "auto" or "fixed". The three addresses are empty for "auto".
signal internet_requested(mode: String, ip: String, mask: String, gateway: String)
signal nat_requested(on: bool)
signal note_requested(note_id: String)
signal dhcp_requested(on: bool, first: String, last: String)
## The same with how long each address is lent for, on a router that counts that.
signal lending_requested(on: bool, first: String, last: String, minutes: int)
signal lent_list_requested
## `rule` is {"action": "allow"|"block", "from": "any" or an address, "outside": 1|2, "proto":
## "tcp"|"udp"|"any", "port": 0 for every port, "to_ip", "to_port": 0 for the same port}.
signal rule_add_requested(rule: Dictionary)
signal rule_change_requested(id: int, rule: Dictionary)
signal rule_remove_requested(id: int)
## `step` is -1 for up and 1 for down.
signal rule_move_requested(id: int, step: int)
## The second internet address. "" takes it away.
signal second_address_requested(ip: String)
## `net` is {"name", "ip", "mask", "port": "lan1".."lan4", "tag": 0 for the whole port, "dhcp":
## {"on", "first", "last"}}. `id` is 0 for a new one. A changed one has its "reach" with it.
signal net_requested(id: int, net: Dictionary)
signal net_remove_requested(id: int)
signal reach_requested(from_id: int, to_id: int, on: bool)
## The way to another network, through the router at `via`. `id` is 0 for a new one.
signal route_requested(id: int, to: String, mask: String, via: String, distance: int)
signal route_remove_requested(id: int)
## Keep the settings through a power cut. Only a router that forgets has the button.
signal save_requested
## Give the router a password of its own. The word is typed on the page and judged by password_fault(). It stays there: nobody else in the game needs to
## know it, and somebody may well type one they use themselves.
signal password_requested
## Only these ports from one network to another: [{"proto", "port"}]. [] takes it away, and the cross alone decides.
signal reach_ports_requested(from_id: int, to_id: int, ports: Array)
## Look at the log that has been printed.
signal log_requested

## Another page was opened. See page_name().
signal page_shown

const Filter := preload("res://ui/address_filter.gd")
const Dates := preload("res://ui/sheets/calendar_sheet.gd")
const Loose := preload("res://ui/sheets/loose_sheet.gd")
const RoutesPart := preload("res://ui/sheets/routes_part.gd")

const PAGES: PackedStringArray = ["Inside", "Internet"]
## The reality note that goes with each page, and the one beside the switch.
const PAGE_NOTES: PackedStringArray = ["public_private", "getting_online", "firewall"]
const NAT_NOTE := "nat"
const DHCP_NOTE := "dhcp"
const FORWARD_NOTE := "port_forward"
const SECOND_NOTE := "second_address"
const OUTSIDE_PAGE := "From outside"
const NETS_PAGE := "Networks"
const ROUTES_PAGE := "Routes"
const NETS_NOTE := "between_networks"
const SUBNET_NOTE := "subnet"
const PAGE_NOTE := "router_page"
const PORTS_NOTE := "access_list"
## The page is a web page.
const PAGE_PORT := 80
const MOST_NETS := 16
const NETS := Vector2(1390, 380)
const NETS_SHOWN := 6
## The network the router was born with. Its address is on the page Inside.
const FIRST_NET := 1
const NET_COLUMNS: Dictionary = {"name": 206.0, "ip": 206.0, "mask": 206.0, "port": 216.0, "dhcp": 290.0}
## What a step can point at, and the page each one is on.
const SHORTEST_PASSWORD := 8
const LONGEST_PASSWORD := 32
const WANTED: Dictionary = {"lan": 0, "internet": 1, "internet_fixed": 1, "nat": 1, "dhcp": 0, "rules": 2, "second": 1, "nets": 3, "reach": 3, "password": 0, "ports": 3, "routes": 3}
const LAN_PORTS: Dictionary = {"lan1": "LAN 1", "lan2": "LAN 2", "lan3": "LAN 3", "lan4": "LAN 4"}
## As high as its tallest usual page.
const ROOM_FOR := 860.0
const NARROW := Vector2(860, 380)
## The two first pages once there is a third.
const WIDE := Vector2(990, 380)
## The page with the rules, and the same with two addresses to tell apart.
const RULES := Vector2(1225, 380)
const RULES_TWO := Vector2(1390, 380)
## The two ports that have a name on this sheet.
const PORT_NAMES: Dictionary = {22: "SSH", 80: "web"}
const PROTO_WORDS: Dictionary = {"tcp": "TCP", "udp": "UDP", "any": "TCP+UDP"}
const STOPPED := "The router has stopped handing out addresses, because the range below does not fit the new address. Type a new range and switch it on again."
## A list longer than this many rules scrolls.
const LINES_SHOWN := 9
## The columns of the list. The form below it stands in the same ones.
const COLUMNS: Dictionary = {"number": 50.0, "from": 200.0, "outside": 172.0, "port": 206.0, "to": 304.0, "action": 88.0}
const COLUMN_GAP := 12
const EVERYBODY := "anyone"
const LINE_HEIGHT := 36.0
const UNDER_HEIGHT := 30.0            ## the red line under a rule that is never reached
## A second click this soon is the same click. When a line goes, the next one moves up
## under the mouse, and it must not go too.
const SAME_CLICK_MS := 450

var _sockets: Dictionary = LAN_PORTS  # port -> what stands beside it. See make_routed()
var _first: int = FIRST_NET       # the network whose values are on the page Inside, or -1 for a router without that page
var _state: Dictionary = {}
var _firm: Dictionary = {}
var _start: PanelContainer       # over the pages of a router that forgets: since when it is on, and Save
var _start_line: Label
var _start_settings: Label
var _save: Button
var _tabs: TabBar
var _pages: Array[VBoxContainer] = []
var _lan: Dictionary = {}        # "ip", "mask" -> {"edit": LineEdit, "mark": Control}
var _wan: Dictionary = {}        # "ip", "mask", "gateway" -> the same
var _lan_cables: Label
var _lan_problem: Label
var _now: Label
var _auto: CheckBox
var _fixed: CheckBox
var _fixed_fields: HBoxContainer
var _choice_slots: Array[Control] = []
var _wan_problem: Label
## What the player knows already of the numbers for the internet side: {"mask", "gateway"}. It stands in the fields of a router that has none.
var given: Dictionary = {}
var _nat: CheckBox
var _pointers: Dictionary = {}   # "lan", "internet", "nat" -> the drawn arrow
var _status: Label
var _wanted: String = ""
var _wanted_rule: int = -1       # the rule in the list that has to be changed, or -1 for a new one
var _asked: String = ""          # what the last request was about, until it is answered
var _keep_typed: Dictionary = {} # page -> true while a refused value is on show
var _filling: bool = false
var _lending_on: bool = false    # it is set and shown how long an address is lent
var _lent_field: Control
var _lent_words: Label
var _lent_button: Button
var _dhcp_on: bool = false       # the two features, as set_features() left them
var _outside_on: bool = false
var _dhcp_part: VBoxContainer
var _dhcp: Dictionary = {}       # "first", "last" -> the same as _lan
var _dhcp_now: Label
var _dhcp_problem: Label
var _dhcp_box: CheckBox
var _rule: Dictionary = {}       # "from", "port", "to_ip", "to_port" -> the same as _lan; "outside", "proto", "action" -> {"boxes": {word: CheckBox}, "mark"}
var _rule_list: VBoxContainer
var _pages_at: int = 0                ## the page the line at the bottom is about
var _rule_scroll: ScrollContainer
var _drawn_rules: Array = []  ## the ids of the rules in the list, to see which one is new
var _rule_heads: HBoxContainer
var _rule_rest: Label            # the last line: what no rule fits
var _rule_problem: Label
var _called: String = ""         # what the page calls itself when somebody has been there and changed it, or ""
var _rule_title: Label           # "New rule", what it is a copy of, or which one is being changed
var _rule_go: Button
var _rule_cancel: Button
var _rule_cells: Dictionary = {} # "outside": the form's cell; "to": what goes away with Block; "stops": what then stands there
var _wide_line: Label
var _editing: int = -1           # the id of the rule being changed
var _copied: bool = false        # the form holds a copy that is not added yet
var _second_on: bool = false
var _second_part: VBoxContainer
var _second: Dictionary = {}     # "ip" -> the same as _lan
var _second_now: Label
var _second_problem: Label
var _said: String = ""           # what the last add or remove was about, in words
var _last_click: int = -SAME_CLICK_MS
var _nets_on: bool = false
var _nets_page: VBoxContainer
var _net: Dictionary = {}        # "name", "ip", "mask", "tag", "first", "last" -> the same as _lan; "port", "how" as in _rule; "dhcp" -> {"box", "mark"}
var _net_scroll: ScrollContainer
var _net_list: VBoxContainer
var _net_title: Label
var _net_line: Label             # what is said of the first network while it is being renamed
var _net_values: Array[Control] = []  # all of the form but the name
var _net_range: HBoxContainer
var _net_problem: Label
var _net_go: Button
var _net_cancel: Button
var _net_full: Label
var _net_editing: int = 0
var _reach_part: VBoxContainer
var _reach_scroll: ScrollContainer
var _reach_list: VBoxContainer
var _wanted_between: PackedStringArray = PackedStringArray()
var _reach: Dictionary = {}      # from id -> {to id: CheckBox}
var _own_words: Dictionary = {}  # data/place_pages.json, "router"
var _page_part: VBoxContainer    # who can open this page
var _page_now: Label
var _page_password: Label
var _page_row: HBoxContainer
var _page_word: LineEdit
var _slip: String = ""               ## the word that was typed, for as long as the page stays open
var _page_go: Button
var _log_on: bool = false
var _log_row: HBoxContainer
var _log_line: Label
var _net_form: VBoxContainer
var _reach_line: Label
var _ports_note: Button
var _pair: Array = []            # [from id, to id] while what gets through between them is being changed
var _pair_part: VBoxContainer
var _pair_title: Label
var _pair_boxes: Dictionary = {} # "nothing", "some", "all" -> CheckBox
var _pair_ports: Dictionary = {} # "ports" -> the same as _lan
var _pair_problem: Label
var _pair_buttons: Dictionary = {}  # [from, to] -> the button that says what gets through
var _routes_room: int = 0        # how many routes it holds, or 0 for one that has no such part
var _routes_part: RoutesPart     # stands in the place of the page while it is open
var _routes_ways: Array[Control] = []  # where it is opened from: on Networks, and on Internet for a router without that page
var _todo: Array = []            # what is still to be asked of the host for one change


func _init() -> void:
	super()
	_own_words = Loose.page_words("router")
	sheet_size = NARROW
	tilt_degrees = -0.5
	set_title("Router")
	var note: Button = add_header_button("Reality note", "note")
	note.pressed.connect(func() -> void: note_requested.emit(RoutesPart.NOTE if _is_on_routes() else NETS_NOTE if _is_on_nets() else PAGE_NOTES[_tabs.current_tab]))

	_build_start()
	_tabs = TabBar.new()
	for page_name: String in PAGES:
		_tabs.add_tab(page_name)
	_tabs.tab_changed.connect(_show_page)
	_tabs.tab_clicked.connect(func(_index: int) -> void: _close_routes())
	content.add_child(_tabs)
	var card := PanelContainer.new()
	card.theme_type_variation = "Field"
	content.add_child(card)
	for index: int in PAGES.size():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 10)
		page.visible = index == 0
		card.add_child(page)
		_pages.append(page)
	_build_inside(_pages[0])
	_build_internet(_pages[1])
	# Esc first takes back a rule that is being changed. The Close control always closes.
	_close_button.pressed.disconnect(_cancel)
	_close_button.pressed.connect(close_sheet)

	_status = make_text("", "Small")
	_status.custom_minimum_size.y = 26.0
	content.add_child(_status)


## Open the sheet with the router as the host knows it, or bring an open sheet up to
## date. `device` is the router from the host's "devices".
## A router with "started" and "unsaved" keeps nothing by itself, and gets a strip about that at the top. `firm`
## is the host's "firm", for the date.
func show_router(device: Dictionary, firm: Dictionary = {}) -> void:
	var was_open: bool = is_open
	_state = device.duplicate(true)
	_firm = firm
	_fill_start()
	var title: String = _called if _called != "" else str(device.get("name", "Router"))
	set_title(title if _called != "" else Paper.fill(str(Loose.page_words("router")["title_wireless"]), {"device": title}) if device.has("wireless_name") else title)
	if not was_open:
		_slip = ""
		if _page_word != null:
			_page_word.text = ""
		_keep_typed.clear()
		_clear_problem(_lan, _lan_problem)
		_clear_problem(_wan, _wan_problem)
		_say("", false)
		_asked = ""
		_clear_added_problems()
		if _editing >= 0 or _copied:
			_empty_form()
		if _nets_page != null:
			_close_pair()
			_empty_net()
		if _routes_part != null:
			_routes_part.empty()
			_close_routes()
		_turn_to_wanted()
	if not _keep_typed.has(0):
		_fill_inside()
	if not _keep_typed.has(1):
		_fill_internet()
	_fill_now()
	_fill_added()
	_show_wanted()
	refit()
	open_sheet()


## The host's answer to the last thing the sheet asked for: {"ok", "code", "text",
## "field"}. `field` is "ip", "mask" or "gateway" when one value was wrong, or one of
## "first" and "last" for the range, or one of a rule's keys.
func show_result(reply: Dictionary) -> void:
	var text: String = str(reply.get("text", ""))
	var asked: String = _asked
	_asked = ""
	if asked == "save":
		_say(str(Loose.page_words("router")["saved_now"]) if bool(reply.get("ok", false)) else text, not bool(reply.get("ok", false)))
		refit()
		return
	if asked == "password":
		if bool(reply.get("ok", false)):
			_slip = _page_word.text.strip_edges()
			_page_word.text = ""
			_fill_page()
		_say(_own("password_done") if bool(reply.get("ok", false)) else text, not bool(reply.get("ok", false)))
		refit()
		return
	if asked == "pair":
		_answer_pair(bool(reply.get("ok", false)), text, str(reply.get("field", "")))
		refit()
		return
	if asked in ["net", "unnet", "reach"]:
		_answer_nets(asked, bool(reply.get("ok", false)), text, str(reply.get("field", "")))
		refit()
		return
	if asked in ["route", "unroute"]:
		_routes_part.answer(asked, bool(reply.get("ok", false)), text, str(reply.get("field", "")))
		refit()
		return
	if asked in ["dhcp", "second", "rule", "change", "unrule", "move"]:
		_answer_added(asked, bool(reply.get("ok", false)), text, str(reply.get("field", "")))
		refit()
		return
	if bool(reply.get("ok", false)):
		if asked == "lan":
			_keep_typed.erase(0)
			_clear_problem(_lan, _lan_problem)
		elif asked == "internet":
			_keep_typed.erase(1)
			_clear_problem(_wan, _wan_problem)
		if reply.has("taken_by"):
			_say("Set, but %s has %s too. Two devices can't share an address. Give the router another one." % [reply["taken_by"], _edit(_lan, "ip").text], true)
		else:
			_say(text if text != "" else _said_for(asked), false)
			if bool(reply.get("dhcp_stopped", false)):
				# Right over what it is about. The foot of a full page can be below the edge of the screen.
				_lan_problem.text = STOPPED
				_lan_problem.visible = true
				_lan_problem.modulate.a = 1.0
		refit()
		return
	if asked == "nat":
		# The switch goes back to what the router is really doing.
		_filling = true
		_nat.button_pressed = bool(_state.get("nat", true))
		_filling = false
		_write_nat()
		_say(text, true)
		refit()
		return
	var page: int = 0 if asked == "lan" else 1
	var fields: Dictionary = _lan if page == 0 else _wan
	var sentence: Label = _lan_problem if page == 0 else _wan_problem
	var field: String = str(reply.get("field", ""))
	_keep_typed[page] = true
	_tabs.current_tab = page
	for key: String in fields:
		var wrong: bool = key == field
		var entry: Dictionary = fields[key] as Dictionary
		(entry["mark"] as Control).visible = wrong
		if wrong:
			(entry["edit"] as LineEdit).add_theme_color_override("font_color", Paper.FAULT_RED)
			if is_open and (entry["edit"] as LineEdit).is_visible_in_tree():
				(entry["edit"] as LineEdit).grab_focus()
		else:
			(entry["edit"] as LineEdit).remove_theme_color_override("font_color")
	sentence.text = text
	sentence.visible = text != ""
	sentence.modulate.a = 1.0
	_say("Not set. Look for the cross." if fields.has(field) else "Not set.", true)
	refit()


## What the current step is about: "lan" (the inside address), "internet" (where the
## internet address comes from), "nat" (the switch), "dhcp" (the range to hand out),
## "rules" (a new firewall rule), "second" (the second
## internet address), "nets" (a new network), "reach" (who may start a connection to whom), or "" for nothing. The
## control gets a drawn arrow and its page is turned up.
## `between` names the two networks whose cross it is about, and that cross is ringed in.
func set_wanted(field: String, rule_id: int = -1, between: PackedStringArray = PackedStringArray()) -> void:
	_wanted_between = between
	_wanted = field if WANTED.has(field) else ""
	if _wanted_rule != rule_id:
		_wanted_rule = rule_id
		_fill_rules()
	_turn_to_wanted()
	_show_wanted()
	refit()


## Which of the later parts the router has: "dhcp", "outside", "second", "nets", "routes" (how many it holds) and "log" (it has been printed). A key that is left out
## stays as it was. All are off at first, and then nothing of them is on the sheet.
func set_features(features: Dictionary) -> void:
	_dhcp_on = bool(features.get("dhcp", _dhcp_on))
	_outside_on = bool(features.get("outside", _outside_on))
	_lending_on = bool(features.get("lending", false))
	_second_on = bool(features.get("second", _second_on))
	_log_on = bool(features.get("log", _log_on))
	_called = str(features.get("called", ""))
	var was_on_nets: bool = _is_on_nets()
	if _nets_on:
		# It is always the last page, so it steps aside while the others come and go.
		_tabs.remove_tab(_tabs.tab_count - 1)
	_nets_on = bool(features.get("nets", _nets_on))
	if _nets_on and _nets_page == null:
		_build_nets()
	_routes_room = int(features.get("routes", _routes_room))
	_place_routes()
	if _second_on and _second_part == null:
		_build_second(_pages[1])
	if _second_part != null:
		_second_part.visible = _second_on
	if _dhcp_on and _dhcp_part == null:
		_build_dhcp(_pages[0])
	if _dhcp_part != null:
		_dhcp_part.visible = _dhcp_on
	if _outside_on and _pages.size() == PAGES.size():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 8)
		page.visible = false
		_pages[0].get_parent().add_child(page)
		_pages.append(page)
		_build_outside(page)
	if _outside_on and _tabs.tab_count == PAGES.size():
		_tabs.add_tab(OUTSIDE_PAGE)
	elif not _outside_on and _tabs.tab_count > PAGES.size():
		if _tabs.current_tab == PAGES.size():
			_tabs.current_tab = 0
		_tabs.remove_tab(PAGES.size())
	if _nets_on:
		_tabs.add_tab(NETS_PAGE)
		if was_on_nets:
			_tabs.current_tab = _tabs.tab_count - 1
	_show_page(_tabs.current_tab)
	_fill_added()
	_turn_to_wanted()
	_show_wanted()
	refit()


## Other words for some of what is on it. Asked for before set_features().
func set_words(words: Dictionary) -> void:
	_own_words = _own_words.merged(words, true)


## This is for a router where each port is a network of its own, with no internet side: only the page Networks is left. `sockets` is
## {port: what stands beside it}. Asked for once, before set_features().
func make_routed(sockets: Dictionary) -> void:
	_sockets = sockets
	_first = -1
	for index: int in PAGES.size():
		_tabs.set_tab_hidden(index, true)


## Another router than the last one: its pages are not left open where somebody read about the first.
func begin_at_front() -> void:
	if not is_open:
		_tabs.current_tab = 0 if _first > 0 else _tabs.tab_count - 1


## Only before the sheet is opened. On an open one the player turns the pages, and the card says
## which one is next.
func _turn_to_wanted() -> void:
	if _wanted == "" or is_open:
		return
	var page: int = int(WANTED[_wanted])
	if _wanted == "routes" and _routes_room == 0:
		return
	if _wanted == "routes" and not _nets_on:
		_tabs.current_tab = 1
	elif page == 3:
		if _nets_on:
			_tabs.current_tab = _tabs.tab_count - 1
	elif page < PAGES.size() or _outside_on:
		_tabs.current_tab = page
	if _wanted == "routes":
		_open_routes()


func _is_on_routes() -> bool:
	return _routes_part != null and _routes_part.visible


func _is_on_nets() -> bool:
	return _nets_on and _tabs.tab_count > PAGES.size() and _tabs.current_tab == _tabs.tab_count - 1 and _tabs.get_tab_title(_tabs.current_tab) == NETS_PAGE


func _is_on_rules() -> bool:
	return _outside_on and _tabs.current_tab == PAGES.size() and not _is_on_nets()


## A sentence that has just come onto the sheet is measured as one very narrow column, and
## only finds its height when it has its width. The sheet is fitted again after that.
func refit() -> void:
	super()
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
	# While the sheet is still dropping in it keeps its size.
	while is_inside_tree() and _tween != null and _tween.is_running():
		await get_tree().process_frame
	if is_inside_tree():
		_layout()


# ---------------------------------------------------------------------------
# A router that forgets

func _build_start() -> void:
	_start = PanelContainer.new()
	_start.theme_type_variation = "Strip"
	_start.visible = false
	content.add_child(_start)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_start.add_child(row)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 2)
	row.add_child(lines)
	_start_line = make_text("")
	lines.add_child(_start_line)
	_start_settings = make_text("", "Small")
	lines.add_child(_start_settings)
	_save = make_button("", "tick")
	_save.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_save.pressed.connect(func() -> void:
		if is_double_click():
			return
		_asked = "save"
		save_requested.emit())
	row.add_child(_save)


func _fill_start() -> void:
	_start.visible = _state.has("started") and _state.has("unsaved")
	if not _start.visible:
		return
	var words: Dictionary = Loose.page_words("router")
	var started: Dictionary = _state["started"] as Dictionary
	var minutes: int = int(started.get("minutes", 0))
	var dhcp: Dictionary = _state.get("dhcp", {}) as Dictionary
	var facts := PackedStringArray()
	if _state.has("wireless_name"):
		facts.append(Paper.fill(str(words["wireless"]), {"name": str(_state["wireless_name"])}))
	@warning_ignore("integer_division")
	facts.append(Paper.fill(str(words["started"]), {"time": "%02d:%02d" % [minutes / 60, minutes % 60], "date": str(Dates.date_of(int(started.get("day", 0)), _firm)["text"])}))
	facts.append(Paper.fill(str(words["addresses"]), {"ip": str((_state.get("lan", {}) as Dictionary).get("ip", ""))}))
	facts.append(Paper.fill(str(words["hands_on" if bool(dhcp.get("on", false)) else "hands_off"]), {"first": str(dhcp.get("first", "")), "last": str(dhcp.get("last", ""))}))
	_start_line.text = "\n".join(facts)
	# In words and not by colour alone. The button says by itself whether there is anything to save.
	var unsaved: bool = bool(_state["unsaved"])
	_start_settings.text = str(words["settings_unsaved" if unsaved else "settings_saved"])
	_start_settings.theme_type_variation = "Problem" if unsaved else ""
	_save.text = str(words["save"])
	_save.disabled = not unsaved
	_save.focus_mode = Control.FOCUS_ALL if unsaved else Control.FOCUS_NONE
	_save.tooltip_text = "" if unsaved else str(words["nothing_to_save"])


# ---------------------------------------------------------------------------
# Building

func _build_inside(page: VBoxContainer) -> void:
	page.add_child(make_text("The side your PCs are on. They use this address as their gateway."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	page.add_child(row)
	row.add_child(_pointer_slot("lan", true))
	_lan["ip"] = _field(row, "IP address", "192.168.0.1", _apply_inside)
	_lan["mask"] = _field(row, "Subnet mask", "255.255.255.0", _apply_inside)
	_lan_problem = make_text("", "Problem")
	_lan_problem.visible = false
	page.add_child(_room_for(_lan_problem))
	_watch(_lan, _lan_problem)
	_lan_cables = make_text("", "Small")
	page.add_child(_lan_cables)
	page.add_child(_buttons(_revert_inside, _apply_inside))


## Two lines are kept free for what may be wrong, so nothing under them moves when it is said.
func _room_for(sentence: Label) -> Control:
	var room := VBoxContainer.new()
	room.custom_minimum_size.y = 58.0
	room.add_child(sentence)
	return room


func _build_internet(page: VBoxContainer) -> void:
	var strip := PanelContainer.new()
	strip.theme_type_variation = "Strip"
	page.add_child(strip)
	_now = make_text("")
	strip.add_child(_now)

	var choice := HBoxContainer.new()
	choice.add_theme_constant_override("separation", 14)
	page.add_child(choice)
	var arrows := VBoxContainer.new()
	arrows.add_theme_constant_override("separation", 2)
	choice.add_child(arrows)
	for key: String in ["internet", "internet_fixed"]:
		arrows.add_child(_pointer_slot(key, false))
		_choice_slots.append(arrows.get_child(-1))
	var modes := VBoxContainer.new()
	modes.add_theme_constant_override("separation", 2)
	choice.add_child(modes)
	var group := ButtonGroup.new()
	_auto = CheckBox.new()
	_auto.text = "Get the address from the ISP"
	_auto.button_group = group
	_auto.toggled.connect(_on_mode)
	modes.add_child(_auto)
	_fixed = CheckBox.new()
	_fixed.text = "Fixed address"
	_fixed.button_group = group
	_fixed.toggled.connect(_on_mode)
	modes.add_child(_fixed)
	# Each arrow stands beside its own box.
	for index: int in 2:
		var box: CheckBox = [_auto, _fixed][index]
		var slot: Control = _choice_slots[index]
		box.resized.connect(func() -> void: slot.custom_minimum_size.y = box.size.y)

	_fixed_fields = HBoxContainer.new()
	_fixed_fields.add_theme_constant_override("separation", 14)
	page.add_child(_fixed_fields)
	_fixed_fields.add_child(_pointer_slot("numbers", true))
	_wan["ip"] = _field(_fixed_fields, "IP address", "", _apply_internet)
	_wan["mask"] = _field(_fixed_fields, "Subnet mask", "", _apply_internet)
	_wan["gateway"] = _field(_fixed_fields, "Gateway", "", _apply_internet)
	_wan_problem = make_text("", "Problem")
	_wan_problem.visible = false
	page.add_child(_room_for(_wan_problem))
	_watch(_wan, _wan_problem)
	page.add_child(_buttons(_revert_internet, _apply_internet))
	page.add_child(HSeparator.new())

	var nat_row := HBoxContainer.new()
	nat_row.add_theme_constant_override("separation", 14)
	page.add_child(nat_row)
	nat_row.add_child(_pointer_slot("nat", false))
	_nat = CheckBox.new()
	_nat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nat.toggled.connect(_on_nat)
	nat_row.add_child(_nat)
	var about: Button = make_button("About NAT", "note")
	about.tooltip_text = "The reality note on address translation"
	about.pressed.connect(func() -> void: note_requested.emit(NAT_NOTE))
	nat_row.add_child(about)
	page.add_child(make_text("With it on, the router puts its own internet address on everything your PCs send out, "
			+ "so the answers find their way back here. It switches at once, without Apply.", "Small"))


## The place for the drawn arrow. It keeps its room when the arrow is not shown.
func _pointer_slot(key: String, beside_field: bool) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(24, 24)
	slot.size_flags_vertical = Control.SIZE_SHRINK_END if beside_field else Control.SIZE_SHRINK_BEGIN
	var pointer: Control = Icon.new("arrow", Paper.MARKER_BLACK, 24.0)
	pointer.position.y = -8.0 if beside_field else 6.0
	pointer.visible = false
	slot.add_child(pointer)
	_pointers[key] = pointer
	return slot


func _field(row: HBoxContainer, caption: String, hint: String, on_enter: Callable) -> Dictionary:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	row.add_child(cell)
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = "Small"
	cell.add_child(label)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	cell.add_child(line)
	var edit := LineEdit.new()
	# Enter must not end the typing: the next key belongs in the same place.
	edit.keep_editing_on_text_submit = true
	edit.custom_minimum_size.x = 210.0
	edit.placeholder_text = hint
	edit.tooltip_text = caption
	Filter.attach(edit)
	edit.text_submitted.connect(func(_text: String) -> void: on_enter.call())
	line.add_child(edit)
	# The cross keeps its room, so the fields do not jump when one is marked.
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(22, 22)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(slot)
	var mark: Control = Icon.new("cross", Paper.FAULT_RED, 22.0)
	mark.visible = false
	slot.add_child(mark)
	return {"edit": edit, "mark": mark}


func _buttons(on_revert: Callable, on_apply: Callable) -> HBoxContainer:
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 12)
	var revert: Button = make_button("Revert")
	revert.pressed.connect(on_revert)
	buttons.add_child(revert)
	var apply: Button = make_button("Apply", "tick")
	apply.pressed.connect(on_apply)
	buttons.add_child(apply)
	return buttons


# ---------------------------------------------------------------------------
# Showing what the router has

func _fill_inside() -> void:
	var lan: Dictionary = _state.get("lan", {}) as Dictionary
	_edit(_lan, "ip").text = str(lan.get("ip", ""))
	_edit(_lan, "mask").text = str(lan.get("mask", ""))


func _fill_internet() -> void:
	var wan: Dictionary = _state.get("wan", {}) as Dictionary
	var mode: String = str(wan.get("mode", "none"))
	_filling = true
	_auto.set_pressed_no_signal(mode == "auto")
	_fixed.set_pressed_no_signal(mode == "fixed")
	_filling = false
	for key: String in ["ip", "mask", "gateway"]:
		_edit(_wan, key).text = str(wan.get(key, "")) if mode == "fixed" else str(given.get(key, ""))
	_fixed_fields.visible = mode == "fixed"


## The lines that say what is true now, whatever is typed in the fields.
func _fill_now() -> void:
	var ports: Dictionary = _state.get("ports", {}) as Dictionary
	var cables := PackedStringArray()
	for port: String in _sockets:
		var plugged: bool = bool((ports.get(port, {}) as Dictionary).get("link", false))
		cables.append("%s %s" % [_sockets[port], "link" if plugged else "no cable"])
	_lan_cables.text = "Ports: " + ", ".join(cables) + "."

	var wan: Dictionary = _state.get("wan", {}) as Dictionary
	var mode: String = str(wan.get("mode", "none"))
	var ip: String = str(wan.get("ip", ""))
	var linked: bool = bool((ports.get("wan", {}) as Dictionary).get("link", false))
	var has: String = "%s, mask %s, gateway %s" % [ip, str(wan.get("mask", "")), str(wan.get("gateway", ""))]
	if mode == "none":
		_now.text = "Right now: no address yet. " + ("Fill in the three numbers below, then Apply." if _fixed.button_pressed
				else ("Press Apply to ask the ISP for one." if _auto.button_pressed else "Choose below where it comes from."))
	elif bool(wan.get("up", false)) and ip != "":
		_now.text = "Right now: %s. %s" % [has, "The ISP handed it out." if mode == "auto" else "You typed it in yourself."]
	elif not linked:
		_now.text = ("Right now: no address yet. There is no cable in the INTERNET port." if mode == "auto" or ip == ""
				else "Right now: set to %s, but there is no cable in the INTERNET port." % has)
	elif mode == "auto":
		_now.text = "Right now: no address yet. The INTERNET port has a link, but nothing at the other end hands out addresses."
	else:
		_now.text = "Right now: set to %s, but the internet side is not up." % has

	_filling = true
	_nat.button_pressed = bool(_state.get("nat", true))
	_filling = false
	_write_nat()


func _write_nat() -> void:
	_nat.text = "Address translation (NAT): on" if _nat.button_pressed else "Address translation (NAT): off"


func _show_page(index: int) -> void:
	if _pages_at != index:
		# What was said about one page means nothing under another.
		_pages_at = index
		_say("", false)
		if _routes_part != null:
			_routes_part.visible = false
	for page_index: int in _pages.size():
		_pages[page_index].visible = page_index == index and not _is_on_nets() and not _is_on_routes()
	if _nets_page != null:
		_nets_page.visible = _is_on_nets() and not _is_on_routes()
	_size_for_page()
	refit()
	page_shown.emit()


## The page that is open: "Inside", "Internet", "From outside", "Networks" or "Routes".
func page_name() -> String:
	return ROUTES_PAGE if _is_on_routes() else _tabs.get_tab_title(_tabs.current_tab)


func _size_for_page() -> void:
	corner_of = NARROW
	if _nets_on:
		corner_of = NETS
	elif _outside_on:
		corner_of = RULES_TWO if _is_told_apart() else RULES
	if _routes_room > 0 and corner_of.x < RULES.x:
		corner_of = RULES
	corner_of.y = ROOM_FOR
	if _is_on_nets():
		sheet_size = NETS
	elif _is_on_routes():
		sheet_size = RULES
	elif not _outside_on and not _nets_on:
		sheet_size = NARROW
	elif _tabs.current_tab < PAGES.size():
		sheet_size = WIDE
	else:
		sheet_size = RULES_TWO if _is_told_apart() else RULES


func _show_wanted() -> void:
	_ring_the_cross()
	for key: String in _pointers:
		var here: bool = key == _wanted
		if key == "numbers":
			here = _wanted == "internet_fixed" and _fixed.button_pressed
		elif key == "internet_fixed":
			here = here and not _fixed.button_pressed
		elif key == "routes_nets" or key == "routes_internet":
			here = _wanted == "routes"
		(_pointers[key] as Control).visible = here and (key != "rules" or _wanted_rule < 0 or _editing >= 0)
		if key in ["nets", "reach", "ports", "password", "routes", "routes_nets", "routes_internet"]:
			# These stand before a heading, which moves in when there is no arrow.
			(_pointers[key] as Control).get_parent_control().visible = here
	match _wanted:
		"internet":
			_first_focus = _auto
		"internet_fixed":
			_first_focus = _edit(_wan, "ip") if _fixed.button_pressed else _fixed as Control
		"nat":
			_first_focus = _nat
		"lan":
			_first_focus = _edit(_lan, "ip")
		"password" when _page_go != null and _page_go.is_visible_in_tree():
			_first_focus = _page_word
		_:
			if _is_on_routes():
				var held: Control = get_viewport().gui_get_focus_owner() if is_open and is_inside_tree() else null
				_first_focus = held if held != null and _routes_part.is_ancestor_of(held) and held.is_visible_in_tree() else _routes_part.first_field()
			elif _is_on_nets():
				var held: Control = get_viewport().gui_get_focus_owner() if is_open and is_inside_tree() else null
				_first_focus = held if held != null and _nets_page.is_ancestor_of(held) and held.is_visible_in_tree() else _edit(_pair_ports, "ports") if not _pair.is_empty() else _edit(_net, "name")
			elif _is_on_rules():
				# Fresh news from the router must not take the cursor out of the player's hands.
				var held: Control = get_viewport().gui_get_focus_owner() if is_open and is_inside_tree() else null
				_first_focus = held if held != null and _pages[2].is_ancestor_of(held) and held.is_visible_in_tree() else _edit(_rule, "from")
			elif _wanted == "second" and _second_on:
				_first_focus = _edit(_second, "ip")
			elif _wanted == "dhcp" and _dhcp_on:
				_first_focus = _dhcp_box
			else:
				_first_focus = _edit(_lan, "ip") if _tabs.current_tab == 0 else _auto


func _said_for(asked: String) -> String:
	var lan: Dictionary = _state.get("lan", {}) as Dictionary
	match asked:
		"lan":
			return "Set. Inside, the router is %s, mask %s." % [_edit(_lan, "ip").text, _edit(_lan, "mask").text] \
					if _edit(_lan, "ip").text != "" else "Set. Inside, the router is %s." % str(lan.get("ip", ""))
		"internet":
			return "Set. The router asks the ISP for its address." if _auto.button_pressed else "Set. The internet side is %s." % _edit(_wan, "ip").text
		"nat":
			return "Address translation is on." if _nat.button_pressed else "Address translation is off."
	return "Set."


func _edit(fields: Dictionary, key: String) -> LineEdit:
	return (fields[key] as Dictionary)["edit"] as LineEdit


## A refusal is about what was typed then. As soon as something else is typed or chosen it is taken off
## the page. The sentence keeps its room until the next answer, so nothing moves under the mouse.
func _watch(form: Dictionary, sentence: Label) -> void:
	for key: String in form:
		var entry: Dictionary = form[key] as Dictionary
		if entry.has("edit"):
			(entry["edit"] as LineEdit).text_changed.connect(func(_text: String) -> void: _take_back(form, sentence, key))
		for box: Variant in (entry.get("boxes", {"box": entry["box"]} if entry.has("box") else {}) as Dictionary).values():
			(box as CheckBox).toggled.connect(func(_on: bool) -> void: _take_back(form, sentence, key))


func _take_back(form: Dictionary, sentence: Label, key: String) -> void:
	if not sentence.visible or sentence.modulate.a == 0.0:
		return
	# The name has nothing to do with what is wrong with an address.
	if key == "name" and not ((form[key] as Dictionary)["mark"] as Control).visible:
		return
	for other: String in form:
		((form[other] as Dictionary)["mark"] as Control).visible = false
		if (form[other] as Dictionary).has("edit"):
			_edit(form, other).remove_theme_color_override("font_color")
	sentence.modulate.a = 0.0
	_say("", false)


func _clear_problem(fields: Dictionary, sentence: Label) -> void:
	for key: String in fields:
		((fields[key] as Dictionary)["mark"] as Control).visible = false
		_edit(fields, key).remove_theme_color_override("font_color")
	sentence.text = ""
	sentence.visible = false


func _say(text: String, problem: bool) -> void:
	_status.text = text
	_status.theme_type_variation = "Problem" if problem else "Small"


# ---------------------------------------------------------------------------
# What the player does

func _apply_inside() -> void:
	var lan: Dictionary = _state.get("lan", {}) as Dictionary
	var ip: String = _edit(_lan, "ip").text.strip_edges()
	var mask: String = _edit(_lan, "mask").text.strip_edges()
	_clear_problem(_lan, _lan_problem)
	_keep_typed.erase(0)
	if ip == str(lan.get("ip", "")) and mask == str(lan.get("mask", "")):
		_say("Nothing changed.", false)
		refit()
		return
	_say("", false)
	_asked = "lan"
	lan_requested.emit(ip, mask)
	refit()


func _revert_inside() -> void:
	_clear_problem(_lan, _lan_problem)
	_keep_typed.erase(0)
	_fill_inside()
	_say("Put back to what the router is using.", false)
	refit()


func _apply_internet() -> void:
	_clear_problem(_wan, _wan_problem)
	_keep_typed.erase(1)
	if not _auto.button_pressed and not _fixed.button_pressed:
		_say("Choose one of the two first.", true)
		refit()
		return
	_say("", false)
	_asked = "internet"
	if _auto.button_pressed:
		internet_requested.emit("auto", "", "", "")
	else:
		internet_requested.emit("fixed", _edit(_wan, "ip").text.strip_edges(), _edit(_wan, "mask").text.strip_edges(),
				_edit(_wan, "gateway").text.strip_edges())
	refit()


func _revert_internet() -> void:
	_clear_problem(_wan, _wan_problem)
	_keep_typed.erase(1)
	_fill_internet()
	_say("Put back to what the router is using.", false)
	refit()


func _on_mode(_on: bool) -> void:
	if _filling:
		return
	_fixed_fields.visible = _fixed.button_pressed
	_clear_problem(_wan, _wan_problem)
	_say("", false)
	_fill_now()
	_show_wanted()
	refit()


func _on_nat(on: bool) -> void:
	_write_nat()
	if _filling:
		return
	_say("", false)
	_asked = "nat"
	nat_requested.emit(on)


# ---------------------------------------------------------------------------
# Handing out addresses (on "Inside")

func _build_dhcp(page: VBoxContainer) -> void:
	_dhcp_part = VBoxContainer.new()
	_dhcp_part.add_theme_constant_override("separation", 10)
	page.add_child(_dhcp_part)
	_dhcp_part.add_child(HSeparator.new())
	_dhcp_part.add_child(_heading_row("Handing out addresses (DHCP)", "About DHCP", DHCP_NOTE))
	var strip := PanelContainer.new()
	strip.theme_type_variation = "Strip"
	_dhcp_part.add_child(strip)
	_dhcp_now = make_text("")
	var now := HBoxContainer.new()
	now.add_theme_constant_override("separation", 18)
	strip.add_child(now)
	now.add_child(_dhcp_now)
	_dhcp_now.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_lent_button = make_button("Lent addresses")
	_lent_button.visible = false
	_lent_button.pressed.connect(func() -> void: lent_list_requested.emit())
	now.add_child(_lent_button)
	_dhcp_box = CheckBox.new()
	_dhcp_box.text = "Hand out addresses to machines that ask"
	_dhcp_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_dhcp_part.add_child(_dhcp_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_dhcp_part.add_child(row)
	row.add_child(_pointer_slot("dhcp", true))
	_dhcp["first"] = _field(row, "First address", "", _apply_dhcp)
	_dhcp["last"] = _field(row, "Last address", "", _apply_dhcp)
	_dhcp["minutes"] = _field(row, "Each is lent for, minutes", "", _apply_dhcp)
	_lent_field = _edit(_dhcp, "minutes").get_parent().get_parent() as Control
	_edit(_dhcp, "minutes").custom_minimum_size.x = 150.0
	_edit(_dhcp, "minutes").max_length = 7
	_edit(_dhcp, "minutes").text_changed.connect(func(_text: String) -> void: _say_how_long())
	_lent_words = make_text("", "Small")
	_lent_words.custom_minimum_size.x = 0.0
	_lent_words.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(_lent_words)
	_dhcp_problem = make_text("", "Problem")
	_dhcp_problem.visible = false
	_dhcp_part.add_child(make_text("The router does not know which addresses you typed in by hand. Keep the range clear of them.", "Small"))
	_dhcp_part.add_child(_buttons(_revert_dhcp, _apply_dhcp))
	# Under the buttons, so they stay where the mouse is when something is wrong.
	_dhcp_part.add_child(_dhcp_problem)
	_watch(_dhcp, _dhcp_problem)
	_dhcp_box.toggled.connect(func(_on: bool) -> void: _take_back(_dhcp, _dhcp_problem, "first"))


## A minute count says little by itself.
func _say_how_long() -> void:
	var typed: String = _typed(_dhcp, "minutes")
	_lent_words.text = "= " + how_long(int(typed)) if typed.is_valid_int() and int(typed) > 0 else ""


static func how_long(minutes: int) -> String:
	var parts := PackedStringArray()
	@warning_ignore("integer_division")
	for part: Array in [[minutes / 1440, "day"], [minutes % 1440 / 60, "hour"], [minutes % 60, "minute"]]:
		if int(part[0]) > 0:
			parts.append("%d %s%s" % [part[0], part[1], "" if int(part[0]) == 1 else "s"])
	return " ".join(parts) if not parts.is_empty() else "less than a minute"


func _dhcp_state() -> Dictionary:
	return _state.get("dhcp", {}) as Dictionary


func _fill_dhcp() -> void:
	var dhcp: Dictionary = _dhcp_state()
	var on: bool = bool(dhcp.get("on", false))
	# No hints in the empty fields: an address there looks as if it had been filled in already.
	if not _keep_typed.has("dhcp"):
		_edit(_dhcp, "first").text = str(dhcp.get("first", ""))
		_edit(_dhcp, "last").text = str(dhcp.get("last", ""))
		_edit(_dhcp, "minutes").text = str(int(dhcp.get("minutes", 0)))
		_dhcp_box.set_pressed_no_signal(on)
	_lent_field.visible = _lending_on
	_lent_words.visible = _lending_on
	_say_how_long()
	_lent_button.visible = _lending_on and on
	if not on:
		_dhcp_now.text = "Right now: off. A machine that asks for an address gets no answer."
		return
	var leases: Array = dhcp.get("leases", []) as Array
	if leases.is_empty():
		_dhcp_now.text = "Right now: on. No machine has one of these addresses yet."
		return
	if _lending_on:
		# Fifty names are no answer to anything here. They have a list of their own.
		var first: int = Ip.parse(str(dhcp.get("first", "")))
		var room: int = Ip.parse(str(dhcp.get("last", ""))) - first + 1
		var taken: int = leases.size()
		_dhcp_now.text = "Right now: on. %d addresses to hand out, %d lent." % [room, taken]
		return
	var held := PackedStringArray()
	for raw: Variant in leases:
		var lease: Dictionary = raw as Dictionary
		held.append("%s has %s" % [str(lease.get("name", lease.get("device", "?"))), str(lease.get("ip", "?"))])
	_dhcp_now.text = "Right now: on. %s." % ", ".join(held)


func _apply_dhcp() -> void:
	var dhcp: Dictionary = _dhcp_state()
	var on: bool = _dhcp_box.button_pressed
	var first: String = _typed(_dhcp, "first")
	var last: String = _typed(_dhcp, "last")
	var time: String = _typed(_dhcp, "minutes")
	_clear_problem(_dhcp, _dhcp_problem)
	_keep_typed.erase("dhcp")
	if _lending_on and on and not time.is_valid_int():
		_mark_form(_dhcp, _dhcp_problem, "minutes", "Type a number of minutes. 60 is an hour, 1440 is a day.")
		_keep_typed["dhcp"] = true
		refit()
		return
	if not on and not bool(dhcp.get("on", false)):
		# The router takes a range only when it is told to use it.
		if first != str(dhcp.get("first", "")) or last != str(dhcp.get("last", "")):
			_keep_typed["dhcp"] = true
		_say("Nothing is handed out yet. Tick the box, then Apply.", false)
		refit()
		return
	if on and bool(dhcp.get("on", false)) and first == str(dhcp.get("first", "")) and last == str(dhcp.get("last", "")) \
			and (not _lending_on or int(time) == int(dhcp.get("minutes", 0))):
		_say("Nothing changed.", false)
		refit()
		return
	_say("", false)
	_asked = "dhcp"
	_said = "Set. The router hands out %s to %s." % [first, last] if on else "Set. The router hands out nothing."
	if _lending_on:
		if on:
			_said = "Set. The router hands out %s to %s, and lends each for %s." % [first, last, how_long(int(time))]
		lending_requested.emit(on, first, last, int(time) if on else -1)
	else:
		dhcp_requested.emit(on, first, last)
	refit()


func _revert_dhcp() -> void:
	_clear_problem(_dhcp, _dhcp_problem)
	_keep_typed.erase("dhcp")
	_fill_dhcp()
	_say("Put back to what the router is using.", false)
	refit()


# ---------------------------------------------------------------------------
# The second internet address (on "Internet")

func _build_second(page: VBoxContainer) -> void:
	_second_part = VBoxContainer.new()
	_second_part.add_theme_constant_override("separation", 8)
	page.add_child(_second_part)
	_second_part.add_child(HSeparator.new())
	_second_part.add_child(_heading_row("Second address", "About two addresses", SECOND_NOTE))
	_second_now = make_text("")
	_second_part.add_child(_second_now)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_second_part.add_child(row)
	row.add_child(_pointer_slot("second", true))
	_second["ip"] = _field(row, "Address", "none", _apply_second)
	var buttons: HBoxContainer = _buttons(_revert_second, _apply_second)
	buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(buttons)
	_second_problem = make_text("", "Problem")
	_second_problem.visible = false
	_second_part.add_child(_second_problem)
	_watch(_second, _second_problem)


func _second_ip() -> String:
	return str((_state.get("wan", {}) as Dictionary).get("extra_ip", "")) if _second_on else ""


func _fill_second() -> void:
	var ip: String = _second_ip()
	_second_now.text = "Right now: none. The router answers to its first address only." if ip == "" \
			else "Right now: %s. The router answers to that one as well as to its first." % ip
	if not _keep_typed.has("second"):
		_edit(_second, "ip").text = ip


func _apply_second() -> void:
	var ip: String = _typed(_second, "ip")
	_clear_problem(_second, _second_problem)
	_keep_typed.erase("second")
	if ip == _second_ip():
		_say("Nothing changed.", false)
		refit()
		return
	_say("", false)
	_asked = "second"
	_said = "Set. The router answers to %s too." % ip if ip != "" else "Set. The router has one internet address."
	second_address_requested.emit(ip)
	refit()


func _revert_second() -> void:
	_clear_problem(_second, _second_problem)
	_keep_typed.erase("second")
	_fill_second()
	_say("Put back to what the router is using.", false)
	refit()


# ---------------------------------------------------------------------------
# From outside: the firewall's rules

func _build_outside(page: VBoxContainer) -> void:
	page.add_theme_constant_override("separation", 6)
	page.add_child(_heading_row("The firewall", "About forwarding", FORWARD_NOTE))
	page.add_child(make_text("It reads the rules from the top. The first one that fits decides, and the ones below it are not read."))
	_build_log(page)
	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", 0)
	page.add_child(table)
	_rule_heads = _columns()
	table.add_child(_in_line(_rule_heads, 28.0, Paper.PENCIL))
	for head: Array in [["number", ""], ["from", "Source"], ["outside", "Came in at"], ["port", "Port"], ["to", "Destination"], ["action", "Action"]]:
		var label: Label = _cell(str(head[1]), float(COLUMNS[head[0]]), "Small")
		label.name = str(head[0])
		_rule_heads.add_child(label)
	_rule_scroll = _list_in(table)
	_rule_list = _rule_scroll.get_child(0) as VBoxContainer
	var rest: HBoxContainer = _columns()
	table.add_child(_in_line(rest, 34.0, Color.TRANSPARENT))
	var stop := Control.new()
	stop.custom_minimum_size = Vector2(COLUMNS["number"], 20.0)
	stop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cross: Control = Icon.new("cross", Paper.PENCIL, 18.0)
	cross.position = Vector2(22, 1)
	stop.add_child(cross)
	rest.add_child(stop)
	_rule_rest = _cell("", 300.0, "")
	rest.add_child(_rule_rest)
	_wide_line = make_text("", "Problem")
	_wide_line.visible = false
	page.add_child(_wide_line)
	page.add_child(HSeparator.new())

	_rule_title = make_heading("New rule")
	page.add_child(_rule_title)
	var form: HBoxContainer = _columns()
	page.add_child(_in_line(form, 0.0, Color.TRANSPARENT))
	var slot: Control = _pointer_slot("rules", false)
	slot.custom_minimum_size.x = COLUMNS["number"]
	(_pointers["rules"] as Control).position = Vector2(16, 31)
	form.add_child(slot)

	_rule["from"] = _slim_field(_form_cell(form, "from"), "Source", EVERYBODY, COLUMNS["from"], _send_rule)
	_attach_filter(_edit(_rule, "from"), _clean_source)
	_rule_cells["outside"] = _form_cell(form, "outside")
	_rule["outside"] = _choice(_rule_cells["outside"], "Came in at", [[1, ""], [2, ""]])
	var port: HBoxContainer = _form_cell(form, "port")
	_rule["port"] = _slim_field(port, "Port, or \"all\"", "", 106.0, _send_rule)
	_attach_filter(_edit(_rule, "port"), _clean_port.bind(true))
	_rule["proto"] = _choice(port, "", [["tcp", "TCP"], ["udp", "UDP"], ["any", "both"]])
	var to: HBoxContainer = _form_cell(form, "to")
	_rule_cells["to"] = HBoxContainer.new()
	(_rule_cells["to"] as Control).add_theme_constant_override("separation", 10)
	to.add_child(_rule_cells["to"])
	_rule["to_ip"] = _slim_field(_rule_cells["to"], "Destination", "", 200.0, _send_rule)
	Filter.attach(_edit(_rule, "to_ip"))
	_rule["to_port"] = _slim_field(_rule_cells["to"], "Port there", "same", 86.0, _send_rule)
	_attach_filter(_edit(_rule, "to_port"), _clean_port.bind(false))
	var stops: Label = _cell("Nowhere. It stops at the router.", COLUMNS["to"], "Small")
	stops.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	stops.custom_minimum_size.y = 84.0
	stops.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stops.visible = false
	to.add_child(stops)
	_rule_cells["stops"] = stops
	_rule["action"] = _choice(_form_cell(form, "action"), "Action", [["allow", "Allow"], ["block", "Block"]])
	for box: CheckBox in ((_rule["action"] as Dictionary)["boxes"] as Dictionary).values():
		box.toggled.connect(func(_on: bool) -> void: _follow_action())

	var ends := HBoxContainer.new()
	ends.add_theme_constant_override("separation", 10)
	ends.alignment = BoxContainer.ALIGNMENT_END
	ends.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ends.size_flags_vertical = Control.SIZE_SHRINK_END
	form.add_child(ends)
	_rule_cancel = _add_button("Cancel", _cancel_form)
	_rule_cancel.visible = false
	ends.add_child(_rule_cancel)
	_rule_go = _add_button("Add rule", _send_rule)
	ends.add_child(_rule_go)
	_rule_problem = make_text("", "Problem")
	_rule_problem.visible = false
	page.add_child(_rule_problem)
	_watch(_rule, _rule_problem)
	page.add_child(make_text("22 is SSH: logging in from far away to type commands. 80 is web: the pages people see in a browser. "
			+ "The port number says which program on the machine a visitor wants. TCP and UDP are two ways of sending. "
			+ "The customer or Jocke tells you which number and which way.", "Small"))


func _columns() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", COLUMN_GAP)
	return row


## A line of the list: a thin rule under it, and the same small margin as the others.
func _in_line(row: Control, height: float, under: Color, fill: Color = Paper.PAPER_LIGHT) -> PanelContainer:
	var line := PanelContainer.new()
	line.custom_minimum_size.y = height
	line.add_theme_stylebox_override("panel", Paper.flat(fill, under, Vector4i(0, 0, 0, 1 if height > 0.0 else 0), 2.0, 2.0, fill != Paper.PAPER_LIGHT))
	line.add_child(row)
	return line


func _form_cell(form: HBoxContainer, column: String) -> HBoxContainer:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 10)
	cell.custom_minimum_size.x = COLUMNS[column]
	cell.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	form.add_child(cell)
	return cell


## A heading with the button for its reality note.
func _heading_row(text: String, note_text: String, note_id: String) -> Control:
	var heading: Label = make_heading(text)
	var row := HBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heading)
	var about: Button = make_button(note_text, "note")
	about.pressed.connect(func() -> void: note_requested.emit(note_id))
	row.add_child(about)
	return row


func _list_in(part: VBoxContainer) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	part.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return scroll


## A field with its cross up beside the caption, where it takes no room from the line.
func _slim_field(row: Container, caption: String, hint: String, width: float, on_enter: Callable) -> Dictionary:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	cell.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(cell)
	var mark: Control = _caption(cell, caption)
	var edit := LineEdit.new()
	edit.keep_editing_on_text_submit = true
	edit.custom_minimum_size.x = width
	edit.placeholder_text = hint
	edit.tooltip_text = caption
	edit.text_submitted.connect(func(_text: String) -> void: on_enter.call())
	cell.add_child(edit)
	return {"edit": edit, "mark": mark}


## The words above a field or a choice, and beside them the place for its cross.
func _caption(cell: VBoxContainer, text: String) -> Control:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	cell.add_child(top)
	var label := Label.new()
	label.text = text
	label.theme_type_variation = "Small"
	top.add_child(label)
	var mark: Control = Icon.new("cross", Paper.FAULT_RED, 18.0)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.visible = false
	top.add_child(mark)
	return mark


## One of a few, under each other. The first is chosen. `options` are [value, words].
func _choice(row: Container, caption: String, options: Array) -> Dictionary:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	row.add_child(cell)
	var mark: Control = _caption(cell, caption)
	var group := ButtonGroup.new()
	var boxes: Dictionary = {}
	for option: Array in options:
		var box := CheckBox.new()
		box.text = str(option[1])
		box.button_group = group
		box.button_pressed = boxes.is_empty()
		cell.add_child(box)
		boxes[option[0]] = box
	return {"boxes": boxes, "mark": mark}


func _add_button(text: String, on_press: Callable) -> Button:
	var button: Button = make_button(text)
	button.size_flags_vertical = Control.SIZE_SHRINK_END
	button.pressed.connect(func() -> void:
		if not _same_click():
			on_press.call())
	return button


## Drop what does not belong in a field as it arrives. `clean` is given the text and
## returns what may stay.
func _attach_filter(edit: LineEdit, clean: Callable) -> void:
	edit.text_changed.connect(func(text: String) -> void:
		var kept: String = str(clean.call(text))
		if kept == text:
			return
		var caret: int = str(clean.call(text.substr(0, edit.caret_column))).length()
		edit.text = kept
		edit.caret_column = mini(caret, kept.length()))


## A source is an address, or the word "anyone" or the beginning of it.
static func _clean_source(text: String) -> String:
	var low: String = text.strip_edges().to_lower().left(EVERYBODY.length())
	return low if low != "" and EVERYBODY.begins_with(low) else Filter.clean(text)


## A port is up to five digits. Where every port can be meant, it can also be the word
## "all", or the beginning of it.
static func _clean_port(text: String, takes_all: bool) -> String:
	var low: String = text.strip_edges().to_lower()
	if takes_all and low != "" and "all".begins_with(low.left(3)):
		return low.left(3)
	var kept: String = ""
	for i: int in low.length():
		if low[i] >= "0" and low[i] <= "9" and kept.length() < 5:
			kept += low[i]
	return kept


# The lists

func _fill_added() -> void:
	_fill_page()
	if _dhcp_part != null:
		_fill_dhcp()
	if _second_part != null:
		_fill_second()
	if _pages.size() > PAGES.size():
		_fill_rules()
		_fill_log()
	if _nets_page != null:
		_fill_nets()
	if _routes_part != null:
		_routes_part.fill(_state, _routes_room)
	_size_for_page()


## The router's first or second internet address, or a word for it while it has none.
func _address_of(outside: int) -> String:
	var ip: String = _second_ip() if outside == 2 else str((_state.get("wan", {}) as Dictionary).get("ip", ""))
	return ip if ip != "" else ("second, not set" if outside == 2 else "first address")


## Whether the page says which address each rule is for: while there are two, and while a
## rule is left from when there were.
func _is_told_apart() -> bool:
	return _second_ip() != "" or _rules().any(func(rule: Dictionary) -> bool: return int(rule.get("outside", 1)) == 2)


func _rules() -> Array:
	return _state.get("rules", []) as Array


## Where a rule stands in the list, from 1. 0 when it is not there.
func _number_of(id: int) -> int:
	var rules: Array = _rules()
	for index: int in rules.size():
		if int((rules[index] as Dictionary).get("id", -1)) == id:
			return index + 1
	return 0


## The line of a rule, or null. Its buttons are called Up, Down, Copy, Edit and Remove.
func row_of(id: int) -> Control:
	for row: Node in _rule_list.get_children():
		if int(row.get_meta("rule_id", -1)) == id:
			return row as Control
	return null


## One of the buttons on a rule's line, by its name.
func row_button(id: int, button_name: String) -> Button:
	var row: Control = row_of(id)
	return row.find_child(button_name, true, false) as Button if row != null else null


func _fill_rules() -> void:
	var rules: Array = _rules()
	var told_apart: bool = _is_told_apart()
	(_rule_heads.get_node("outside") as Control).visible = told_apart
	(_rule_cells["outside"] as Control).visible = told_apart
	var which: Dictionary = (_rule["outside"] as Dictionary)["boxes"] as Dictionary
	for outside: int in which:
		(which[outside] as CheckBox).text = _address_of(outside)
	var second: CheckBox = which[2] as CheckBox
	second.disabled = _second_ip() == ""
	if second.disabled:
		second.text = "not set"  # it stands beside "first address", and a longer word pushes the row away from the ones above
	second.tooltip_text = "The router has one internet address. A second one is set on the Internet page." if second.disabled else ""
	if not told_apart:
		_choose("outside", 1)
	if _editing >= 0 and _number_of(_editing) == 0:
		_empty_form()

	# The lines are made anew. The list stays where it was, and so does the cursor.
	var at: int = _rule_scroll.scroll_vertical
	var held: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var held_id: int = -1
	var held_name: String = ""
	if held != null and _rule_list.is_ancestor_of(held):
		held_id = int(held.get_meta("rule_id", -1))
		held_name = str(held.name)
	for child: Node in _rule_list.get_children():
		_rule_list.remove_child(child)
		child.queue_free()
	var wide_to: String = ""
	var unreached: int = 0
	var ids: Array = rules.map(func(rule: Dictionary) -> int: return int(rule.get("id", -1)))
	var added: Array = ids.filter(func(id: int) -> bool: return not _drawn_rules.has(id))
	# One more than before, and all the others still there: the player has just added it.
	var new_id: int = int(added[0]) if added.size() == 1 and ids.size() == _drawn_rules.size() + 1 else -1
	_drawn_rules = ids
	for index: int in rules.size():
		var rule: Dictionary = rules[index] as Dictionary
		var open: bool = bool(_state.get("wide_open", false)) and wide_to == "" and str(rule.get("action", "allow")) == "allow" \
				and str(rule.get("from", "any")) == "any" and int(rule.get("port", 0)) == 0
		if open:
			wide_to = str(rule.get("to_ip", ""))
		_rule_list.add_child(_rule_line(rule, index, rules.size(), told_apart, open))
		var above: int = rules.find(FirewallRule.hidden_by(rules, index)) + 1
		if above > 0:
			unreached += 1
			_rule_list.add_child(_never_reached_line(rules, index, above))
	_rule_rest.text = "Everything is stopped." if rules.is_empty() else "Everything else is stopped."
	if rules.is_empty():
		var nothing: HBoxContainer = _columns()
		nothing.add_child(_cell("", COLUMNS["number"], ""))
		nothing.add_child(_cell("No rules yet.", 400.0, ""))
		_rule_list.add_child(_in_line(nothing, LINE_HEIGHT, Paper.PAPER_DARK))
	var high: float = LINE_HEIGHT * float(maxi(rules.size(), 1)) + UNDER_HEIGHT * float(unreached)
	_rule_scroll.custom_minimum_size.y = minf(high, LINE_HEIGHT * float(LINES_SHOWN))
	_wide_line.visible = wide_to != ""
	_wide_line.text = "Every port on %s can be reached from the internet, including the ones nobody asked for." % wide_to
	_write_form()
	if held_id >= 0:
		var again: Button = row_button(held_id, held_name)
		if again != null and again.disabled:
			again = row_button(held_id, "Down" if held_name == "Up" else "Up")
		if again != null and not again.disabled:
			again.grab_focus()
	_stay_at.call_deferred(at, new_id)


## Under a rule that no connection gets as far as: which one takes them.
func _never_reached_line(rules: Array, index: int, above: int) -> Control:
	var blocks: bool = str((rules[above - 1] as Dictionary)["action"]) == "block"
	var label := make_text("Rule %d is never reached: rule %d above it %s the same connections first." % [index + 1, above, "stops" if blocks else "takes"], "Problem")
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	var gap := Control.new()
	gap.custom_minimum_size.x = COLUMNS["number"] + COLUMN_GAP
	row.add_child(gap)
	row.add_child(label)
	return _in_line(row, UNDER_HEIGHT, Paper.PAPER_DARK)


## Where the list was before it was made anew, or down to the rule that has just been added.
func _stay_at(at: int, new_id: int) -> void:
	if is_inside_tree():
		await get_tree().process_frame
	_rule_scroll.scroll_vertical = at
	var row: Control = row_of(new_id) if new_id >= 0 else null
	if row != null:
		_rule_scroll.ensure_control_visible(row)


func _rule_line(rule: Dictionary, index: int, count: int, told_apart: bool, wide_open: bool) -> Control:
	var id: int = int(rule.get("id", -1))
	var allows: bool = str(rule.get("action", "allow")) == "allow"
	var port: int = int(rule.get("port", 0))
	var to_port: int = int(rule.get("to_port", 0))
	var changing: bool = id == _editing
	var row: HBoxContainer = _columns()
	var line: PanelContainer = _in_line(row, LINE_HEIGHT, Paper.PAPER_DARK, Paper.PAPER_SHADE if changing else Paper.PAPER_LIGHT)
	line.set_meta("rule_id", id)

	var place := HBoxContainer.new()
	place.custom_minimum_size.x = COLUMNS["number"]
	place.add_theme_constant_override("separation", 4)
	var hand := Control.new()
	hand.custom_minimum_size = Vector2(18, 18)
	hand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if changing or (id == _wanted_rule and _editing < 0):
		hand.add_child(Icon.new("arrow", Paper.MARKER_BLACK, 18.0))
	place.add_child(hand)
	place.add_child(_cell(str(index + 1), 27.0, ""))
	row.add_child(place)

	var from: String = str(rule.get("from", "any"))
	row.add_child(_cell(EVERYBODY if from == "any" else from, COLUMNS["from"], ""))
	if told_apart:
		row.add_child(_cell(_address_of(int(rule.get("outside", 1))), COLUMNS["outside"], "Small"))

	var what := HBoxContainer.new()
	what.custom_minimum_size.x = COLUMNS["port"]
	what.add_theme_constant_override("separation", 6)
	# A rule that ends at a port with a name is for that, whatever the number outside.
	var service: String = str(PORT_NAMES.get(to_port if to_port > 0 else port, ""))
	what.add_child(_cell("every port" if port == 0 else str(port), 64.0 if service != "" else 114.0, ""))
	if service != "":
		what.add_child(_cell(service, 44.0, "Small"))
	what.add_child(_cell(str(PROTO_WORDS.get(str(rule.get("proto", "tcp")), "TCP")), 84.0, "Small"))
	row.add_child(what)

	var to := HBoxContainer.new()
	to.custom_minimum_size.x = COLUMNS["to"]
	to.add_theme_constant_override("separation", 6)
	row.add_child(to)
	if not allows:
		to.add_child(_cell("nowhere", COLUMNS["to"], "Small"))
	elif wide_open:
		to.add_child(_cell(str(rule.get("to_ip", "")), 0.0, ""))
		(to.get_child(0) as Label).text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		to.add_child(WideOpen.new())
	else:
		to.add_child(_cell(str(rule.get("to_ip", "")) + (", port %d" % to_port if to_port > 0 else ""), COLUMNS["to"], ""))

	var action := HBoxContainer.new()
	action.custom_minimum_size.x = COLUMNS["action"]
	action.add_theme_constant_override("separation", 6)
	var mark: Control = Icon.new("tick" if allows else "cross", Paper.TICK_GREEN if allows else Paper.FAULT_RED, 18.0)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action.add_child(mark)
	action.add_child(_cell("Allow" if allows else "Block", 58.0, ""))
	row.add_child(action)

	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	row.add_child(buttons)
	var up: Button = _row_button(buttons, id, "Up", _move_rule.bind(id, -1))
	up.disabled = index == 0
	up.tooltip_text = "This one is already read first." if up.disabled else "Move it up, to be read earlier"
	var down: Button = _row_button(buttons, id, "Down", _move_rule.bind(id, 1))
	down.disabled = index == count - 1
	down.tooltip_text = "This one is already read last." if down.disabled else "Move it down, to be read later"
	_row_button(buttons, id, "Copy", _copy_rule.bind(id)).tooltip_text = "Start a new rule with the same values"
	_row_button(buttons, id, "Edit", _edit_rule.bind(id)).tooltip_text = "Change this rule where it stands"
	_row_button(buttons, id, "Remove", _remove_rule.bind(id)).tooltip_text = "Take this rule off the list"
	return line


## A small button on a rule's line. Up and Down are the drawn arrow, turned.
func _row_button(row: HBoxContainer, id: int, button_name: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.name = button_name
	button.set_meta("rule_id", id)
	button.add_theme_font_size_override("font_size", Paper.SIZE_SMALL)
	for state_name: String in ["normal", "hover", "pressed", "disabled"]:
		var tight: StyleBoxFlat = theme.get_stylebox(state_name, "Button").duplicate() as StyleBoxFlat
		tight.content_margin_top = 3.0
		tight.content_margin_bottom = 4.0
		tight.content_margin_left = 9.0
		tight.content_margin_right = 9.0
		button.add_theme_stylebox_override(state_name, tight)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if button_name in ["Up", "Down"]:
		button.custom_minimum_size = Vector2(30, 28)
		var arrow: Control = Icon.new("arrow", Paper.MARKER_BLACK, 18.0)
		arrow.position = Vector2(6, 4)
		arrow.pivot_offset = Vector2(9, 9)
		arrow.rotation = -PI / 2.0 if button_name == "Up" else PI / 2.0
		button.draw.connect(func() -> void: arrow.modulate.a = 0.3 if button.disabled else 1.0)
		button.add_child(arrow)
	else:
		button.text = button_name
	button.pressed.connect(on_press)
	row.add_child(button)
	return button


func _cell(text: String, width: float, variation: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = width
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if variation != "":
		label.theme_type_variation = variation
	return label


# What the player does with them

func _typed(fields: Dictionary, key: String) -> String:
	return _edit(fields, key).text.strip_edges()


## The value chosen in one of the form's choices.
func _chosen(key: String) -> Variant:
	var boxes: Dictionary = (_rule[key] as Dictionary)["boxes"] as Dictionary
	for value: Variant in boxes:
		if (boxes[value] as CheckBox).button_pressed:
			return value
	return boxes.keys()[0]


func _choose(key: String, value: Variant) -> void:
	var boxes: Dictionary = (_rule[key] as Dictionary)["boxes"] as Dictionary
	for other: Variant in boxes:
		(boxes[other] as CheckBox).set_pressed_no_signal(other == value)


## A rule that blocks sends nothing on, so it has no destination.
func _follow_action() -> void:
	var allows: bool = str(_chosen("action")) == "allow"
	(_rule_cells["to"] as Control).visible = allows
	(_rule_cells["stops"] as Control).visible = not allows


func _write_form() -> void:
	if _editing >= 0:
		_rule_title.text = "Change rule %d" % _number_of(_editing)
	elif not _copied:
		_rule_title.text = "New rule"
	_rule_go.text = "Save" if _editing >= 0 else "Add rule"
	_rule_cancel.visible = _editing >= 0 or _copied


func _fill_form(rule: Dictionary) -> void:
	_clear_added_problems()
	_say("", false)
	var from: String = str(rule.get("from", "any"))
	_edit(_rule, "from").text = "" if from == "any" else from
	var port: int = int(rule.get("port", -1))
	_edit(_rule, "port").text = "" if port < 0 else "all" if port == 0 else str(port)
	_edit(_rule, "to_ip").text = str(rule.get("to_ip", ""))
	var to_port: int = int(rule.get("to_port", 0))
	_edit(_rule, "to_port").text = str(to_port) if to_port > 0 else ""
	_choose("outside", int(rule.get("outside", 1)))
	_choose("proto", str(rule.get("proto", "tcp")))
	_choose("action", str(rule.get("action", "allow")))
	_follow_action()


func _empty_form() -> void:
	_editing = -1
	_copied = false
	_fill_form({})
	_write_form()


func _rule_with(id: int) -> Dictionary:
	var number: int = _number_of(id)
	return _rules()[number - 1] as Dictionary if number > 0 else {}


func _copy_rule(id: int) -> void:
	_editing = -1
	_copied = true
	_fill_form(_rule_with(id))
	_rule_title.text = "New rule, a copy of rule %d" % _number_of(id)
	_fill_rules()
	_to_port_field()


func _edit_rule(id: int) -> void:
	_editing = id
	_copied = false
	_fill_form(_rule_with(id))
	_fill_rules()
	# The job is about where this one leads, so that is what gets typed over.
	_to_field("to_ip" if id == _wanted_rule else "port")


func _to_port_field() -> void:
	_to_field("port")


func _to_field(key: String) -> void:
	var edit: LineEdit = _edit(_rule, key)
	if edit.is_visible_in_tree():
		edit.grab_focus()
		edit.select_all()
	refit()


func _cancel_form() -> void:
	var was_editing: bool = _editing >= 0
	_empty_form()
	_fill_rules()
	_say("Nothing changed." if was_editing else "", false)
	if _edit(_rule, "from").is_visible_in_tree():
		_edit(_rule, "from").grab_focus()
	refit()


func _cancel() -> void:
	if _is_on_routes():
		if _routes_part.is_changing():
			_routes_part.cancel()
		else:
			_close_routes()
		return
	if _is_on_rules() and (_editing >= 0 or _copied):
		_cancel_form()
		return
	if _is_on_nets() and not _pair.is_empty():
		_cancel_pair()
		return
	if _is_on_nets() and _net_editing > 0:
		_cancel_net()
		return
	close_sheet()


## What is in the form as a rule, or {} when something in it cannot be sent, and then the
## form says what.
func _typed_rule() -> Dictionary:
	var typed: String = _typed(_rule, "port")
	if typed != "all" and not typed.is_valid_int():
		_mark_form(_rule, _rule_problem, "port", "Type a port number, for example 22. For every port, type \"all\".")
		return {}
	var port: int = 0 if typed == "all" else int(typed)
	if typed != "all" and port == 0:
		_mark_form(_rule, _rule_problem, "port", "There is no port 0. The lowest is 1. For every port, type \"all\".")
		return {}
	var from: String = _typed(_rule, "from")
	var rule: Dictionary = {"action": str(_chosen("action")), "from": "any" if from == "" or EVERYBODY.begins_with(from) else from,
			"outside": int(_chosen("outside")), "proto": str(_chosen("proto")), "port": port, "to_ip": "", "to_port": 0}
	if rule["action"] == "block":
		return rule
	var there: String = _typed(_rule, "to_port")
	if there != "" and int(there) == 0:
		_mark_form(_rule, _rule_problem, "to_port", "There is no port 0. Leave it empty for the same port as outside.")
		return {}
	if there != "" and port == 0:
		_mark_form(_rule, _rule_problem, "to_port", "When every port is let in, each keeps its own number. Leave this empty.")
		return {}
	rule["to_ip"] = _typed(_rule, "to_ip")
	rule["to_port"] = int(there)
	return rule


func _send_rule() -> void:
	_clear_added_problems()
	var rule: Dictionary = _typed_rule()
	if rule.is_empty():
		refit()
		return
	_say("", false)
	if _editing < 0:
		_said = "Rule %d is added: %s." % [_rules().size() + 1, _rule_words(rule)]
		_asked = "rule"
		rule_add_requested.emit(rule)
	elif _is_same(rule, _rule_with(_editing)):
		_cancel_form()
	else:
		_said = "Rule %d is changed: %s." % [_number_of(_editing), _rule_words(rule)]
		_asked = "change"
		rule_change_requested.emit(_editing, rule)
	refit()


static func _is_same(rule: Dictionary, other: Dictionary) -> bool:
	for key: String in rule:
		if str(rule[key]) != str(int(other.get(key, 0)) if rule[key] is int else other.get(key, "")):
			return false
	return true


func _rule_words(rule: Dictionary) -> String:
	var port: int = int(rule["port"])
	var ports: String = "every port" if port == 0 else "port %d (%s)" % [port, PORT_NAMES[port]] if PORT_NAMES.has(port) else "port %d" % port
	var words: String = "%s from %s" % [ports, EVERYBODY if rule["from"] == "any" else str(rule["from"])]
	if _is_told_apart():
		words += " at " + _address_of(int(rule["outside"]))
	if rule["action"] == "block":
		return words + " is stopped"
	return words + " goes to " + str(rule["to_ip"]) + (", port %d" % int(rule["to_port"]) if int(rule["to_port"]) > 0 else "")


func _remove_rule(id: int) -> void:
	if _same_click():
		return
	# The numbers under it have moved, so it is called by what it did.
	var words: String = _rule_words(_rule_with(id))
	_said = "Removed: %s." % words
	if _number_of(id) < _rules().size():
		_said += " The rules below it have moved up one number."
	_asked = "unrule"
	rule_remove_requested.emit(id)


func _move_rule(id: int, step: int) -> void:
	if _same_click():
		return
	var number: int = _number_of(id)
	_said = "Rule %d is now rule %d." % [number, number + step]
	_asked = "move"
	rule_move_requested.emit(id, step)


func _same_click() -> bool:
	var now: int = Time.get_ticks_msec()
	if now - _last_click < SAME_CLICK_MS:
		return true
	_last_click = now
	return false


func _answer_added(asked: String, ok: bool, text: String, field: String) -> void:
	if ok:
		# The host only has something to add about a rule when one is never reached.
		var warns: bool = text != "" and asked in ["rule", "change", "unrule", "move"]
		_say(text if text != "" else _said, warns)
		match asked:
			"dhcp":
				_keep_typed.erase("dhcp")
				_clear_problem(_dhcp, _dhcp_problem)
				if _lan_problem.text == STOPPED:
					_clear_problem(_lan, _lan_problem)
			"second":
				_keep_typed.erase("second")
				_clear_problem(_second, _second_problem)
			"rule", "change":
				_empty_form()
				_fill_rules()
				_say(text if text != "" else _said, warns)
				if _edit(_rule, "from").is_visible_in_tree():
					_edit(_rule, "from").grab_focus()
		return
	match asked:
		"dhcp":
			_keep_typed["dhcp"] = true
			_tabs.current_tab = 0
			_mark_form(_dhcp, _dhcp_problem, field, text)
		"second":
			_keep_typed["second"] = true
			_tabs.current_tab = 1
			_mark_form(_second, _second_problem, "ip" if field != "" else "", text)
		"rule", "change":
			_tabs.current_tab = 2
			_mark_form(_rule, _rule_problem, field, text)
		_:
			_say(text, true)


## Put the cross at one field, the sentence under the line, and the cursor in the field.
func _mark_form(form: Dictionary, sentence: Label, field: String, text: String) -> void:
	var known: bool = form.has(field)
	if known:
		((form[field] as Dictionary)["mark"] as Control).visible = true
	if known and (form[field] as Dictionary).has("edit"):
		var edit: LineEdit = _edit(form, field)
		edit.add_theme_color_override("font_color", Paper.FAULT_RED)
		if is_open and edit.is_visible_in_tree():
			edit.grab_focus()
	sentence.text = text
	sentence.visible = text != ""
	sentence.modulate.a = 1.0
	_say("Not set. Look for the cross." if known else "Not set.", true)


func _clear_form(form: Dictionary, sentence: Label) -> void:
	for key: String in form:
		((form[key] as Dictionary)["mark"] as Control).visible = false
		if (form[key] as Dictionary).has("edit"):
			_edit(form, key).remove_theme_color_override("font_color")
	sentence.text = ""
	sentence.visible = false


func _clear_added_problems() -> void:
	if _dhcp_part != null:
		_clear_problem(_dhcp, _dhcp_problem)
	if _second_part != null:
		_clear_problem(_second, _second_problem)
	if _pages.size() > PAGES.size():
		_clear_form(_rule, _rule_problem)


# ---------------------------------------------------------------------------
# Networks: each with its own addresses, and what the router lets through between them

## "192.168.10.100 to .150": the column has no room for the same numbers twice.
static func _range_text(first: String, last: String) -> String:
	var same: String = first.get_basename() + "."
	return "%s to %s" % [first, last.trim_prefix(same.trim_suffix(".")) if last.begins_with(same) else last]


func _build_nets() -> void:
	_nets_page = VBoxContainer.new()
	_nets_page.add_theme_constant_override("separation", 6)
	_nets_page.visible = false
	_pages[0].get_parent().add_child(_nets_page)
	_nets_page.add_child(_heading_row("Networks", "About subnets", SUBNET_NOTE))
	_nets_page.add_child(make_text("Each network has addresses of its own, and the router has one in each. Machines use that one as their gateway."))
	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", 0)
	_nets_page.add_child(table)
	var heads: HBoxContainer = _columns()
	table.add_child(_in_line(heads, 28.0, Paper.PENCIL))
	for head: Array in [["name", "Name"], ["ip", "Router's address"], ["mask", "Mask"], ["port", "LAN port" if _first > 0 else "Port"], ["dhcp", "Hands out"]]:
		heads.add_child(_cell(str(head[1]), float(NET_COLUMNS[head[0]]), "Small"))
	_net_scroll = _list_in(table)
	_net_list = _net_scroll.get_child(0) as VBoxContainer
	_build_reach()
	_nets_page.add_child(HSeparator.new())
	_net_form = VBoxContainer.new()
	_net_form.add_theme_constant_override("separation", 6)
	_nets_page.add_child(_net_form)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	_net_form.add_child(top)
	_net_title = make_heading("New network")
	_net_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_pointer_slot("nets", false))
	(_pointers["nets"] as Control).position.y = 2.0
	top.add_child(_net_title)
	var form: HBoxContainer = _columns()
	_net_form.add_child(form)
	for field: Array in [["name", "Name"], ["ip", "Router's address"], ["mask", "Mask"]]:
		_net[field[0]] = _slim_field(form, str(field[1]), "", float(NET_COLUMNS[field[0]]) - 2.0, _send_net)
	_edit(_net, "name").add_theme_font_override("font", Paper.ui_font())
	_edit(_net, "name").max_length = 20
	for key: String in ["name", "ip", "mask"]:
		_edit(_net, key).custom_minimum_size.y = 36.0
	Filter.attach(_edit(_net, "ip"))
	Filter.attach(_edit(_net, "mask"))
	_net["port"] = _port_choice(form)
	var how := HBoxContainer.new()
	how.add_theme_constant_override("separation", 12)
	form.add_child(how)
	_net["how"] = _choice(how, "This cable carries", [["whole", "only this network"], ["shared", str(_own_words.get("cable_shared", "several networks"))]])
	for box: CheckBox in ((_net["how"] as Dictionary)["boxes"] as Dictionary).values():
		box.toggled.connect(func(_on: bool) -> void: _follow_net())
	_net["tag"] = _slim_field(how, "VLAN tag", "", 90.0, _send_net)
	_attach_filter(_edit(_net, "tag"), func(text: String) -> String: return _clean_port(text, false).left(4))
	_net_values = [(_edit(_net, "ip").get_parent() as Control), (_edit(_net, "mask").get_parent() as Control), (_net["port"] as Dictionary)["cell"] as Control, how]
	_net_line = make_text("Its address, and what it hands out, are on the Inside page.", "Small")
	_net_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_net_line.visible = false
	form.add_child(_net_line)

	var second := HBoxContainer.new()
	second.add_theme_constant_override("separation", COLUMN_GAP)
	_net_form.add_child(second)
	var box := CheckBox.new()
	box.text = "Hand out addresses (DHCP)"
	box.custom_minimum_size.x = float(NET_COLUMNS["name"]) + float(NET_COLUMNS["ip"]) + COLUMN_GAP
	box.custom_minimum_size.y = 60.0
	box.toggled.connect(func(_on: bool) -> void: _follow_net())
	second.add_child(box)
	_net["dhcp"] = {"box": box, "mark": Control.new()}
	box.add_child((_net["dhcp"] as Dictionary)["mark"])
	_net_range = HBoxContainer.new()
	_net_range.add_theme_constant_override("separation", COLUMN_GAP)
	second.add_child(_net_range)
	for field: Array in [["first", "First address"], ["last", "Last address"]]:
		_net[field[0]] = _slim_field(_net_range, str(field[1]), "", 200.0, _send_net)
		Filter.attach(_edit(_net, str(field[0])))
	_net_values.append(box)
	_net_full = make_text("", "Small")
	_net_full.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_net_full.custom_minimum_size.x = 0.0
	second.add_child(_net_full)
	var ends := HBoxContainer.new()
	ends.add_theme_constant_override("separation", 10)
	ends.size_flags_vertical = Control.SIZE_SHRINK_END
	second.add_child(ends)
	_net_cancel = _add_button("Cancel", _cancel_net)
	ends.add_child(_net_cancel)
	_net_go = _add_button("Add network", _send_net)
	ends.add_child(_net_go)
	_net_problem = make_text("", "Problem")
	_net_problem.visible = false
	_net_form.add_child(_net_problem)
	_watch(_net, _net_problem)
	_empty_net()
	_build_pair()


func _build_reach() -> void:
	_reach_part = VBoxContainer.new()
	_reach_part.add_theme_constant_override("separation", 4)
	_nets_page.add_child(_reach_part)
	_reach_part.add_child(HSeparator.new())
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	_reach_part.add_child(top)
	top.add_child(_pointer_slot("reach", false))
	(_pointers["reach"] as Control).position.y = 2.0
	top.add_child(_pointer_slot("ports", false))
	(_pointers["ports"] as Control).position.y = 2.0
	var heading: Label = make_heading("Who may start a connection to whom")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	_ports_note = make_button(_own("about_ports"), "note")
	_ports_note.pressed.connect(func() -> void: note_requested.emit(PORTS_NOTE))
	_ports_note.visible = false
	top.add_child(_ports_note)
	_reach_line = make_text("", "Small")
	_reach_part.add_child(_reach_line)
	_reach_scroll = _list_in(_reach_part)
	_reach_list = _reach_scroll.get_child(0) as VBoxContainer


## The four sockets, two and two, as they sit on the back.
func _port_choice(row: Container) -> Dictionary:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	cell.custom_minimum_size.x = NET_COLUMNS["port"]
	row.add_child(cell)
	var mark: Control = _caption(cell, "LAN port" if _first > 0 else "Port")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 0)
	cell.add_child(grid)
	var group := ButtonGroup.new()
	var boxes: Dictionary = {}
	for port: String in _sockets:
		var box := CheckBox.new()
		box.text = str(_sockets[port])
		box.button_group = group
		grid.add_child(box)
		boxes[port] = box
	return {"boxes": boxes, "mark": mark, "cell": cell}


func _nets() -> Array:
	return _state.get("nets", []) as Array


func _net_with(id: int) -> Dictionary:
	for raw: Variant in _nets():
		if int((raw as Dictionary).get("id", 0)) == id:
			return raw as Dictionary
	return {}


func _net_name(id: int) -> String:
	var called: String = str(_net_with(id).get("name", ""))
	return called if called != "" else "Inside" if id == _first else "Network %d" % id


## What the first network has is also on the page Inside, and that is the one that counts.
func _net_value(net: Dictionary, key: String) -> Variant:
	if int(net.get("id", 0)) == _first:
		if key == "dhcp":
			return _state.get("dhcp", {})
		return (_state.get("lan", {}) as Dictionary).get(key, net.get(key, ""))
	return net.get(key, {} if key == "dhcp" else "")


## The line of a network, or null. Its buttons are called Edit and Remove.
func net_row(id: int) -> Control:
	for row: Node in _net_list.get_children():
		if int(row.get_meta("net_id", 0)) == id:
			return row as Control
	return null


func net_button(id: int, button_name: String) -> Button:
	var row: Control = net_row(id)
	return row.find_child(button_name, true, false) as Button if row != null else null


## The tick that lets one network start connections to another.
func reach_box(from_id: int, to_id: int) -> CheckBox:
	return (_reach.get(from_id, {}) as Dictionary).get(to_id) as CheckBox


func _fill_nets() -> void:
	if _net_editing > 0 and _net_with(_net_editing).is_empty():
		_empty_net()
	var held: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var held_net: int = int(held.get_meta("rule_id", 0)) if held != null and _net_list.is_ancestor_of(held) else 0
	var held_name: String = str(held.name) if held_net > 0 else ""
	var held_reach: Array = held.get_meta("reach", []) as Array if held != null and _reach_list.is_ancestor_of(held) else []
	var held_pair: Array = held.get_meta("pair", []) as Array if held != null and _reach_list.is_ancestor_of(held) else []
	var at: int = _net_scroll.scroll_vertical
	var reach_at: int = _reach_scroll.scroll_vertical
	for list: VBoxContainer in [_net_list, _reach_list]:
		for child: Node in list.get_children():
			list.remove_child(child)
			child.queue_free()
	_reach.clear()
	_pair_buttons.clear()
	_ports_note.visible = _has_ports()
	_reach_line.text = "If a box has no cross, the router stops it. Answers always come back, whoever asked."
	if _has_ports():
		_reach_line.text += " " + _own("ports_line")
	if not _pair.is_empty() and (_net_with(_pair[0]).is_empty() or _net_with(_pair[1]).is_empty()):
		_close_pair()
	var nets: Array = _nets()
	for raw: Variant in nets:
		_net_list.add_child(_net_row(raw as Dictionary))
	_net_scroll.custom_minimum_size.y = LINE_HEIGHT * float(clampi(nets.size(), 1, NETS_SHOWN))
	_reach_part.visible = nets.size() > 1
	if nets.size() > 1:
		for raw: Variant in nets:
			_reach_list.add_child(_reach_row(raw as Dictionary))
	_write_net_form()
	if held_net > 0 and net_button(held_net, held_name) != null:
		net_button(held_net, held_name).grab_focus()
	if held_reach.size() == 2 and reach_box(held_reach[0], held_reach[1]) != null:
		reach_box(held_reach[0], held_reach[1]).grab_focus()
	if held_pair.size() == 2:
		_focus_pair(held_pair)
	_stay_nets_at.call_deferred(at, reach_at)


func _stay_nets_at(at: int, reach_at: int) -> void:
	# The lines wrap when they have their width, and only then is their height known.
	for i: int in 2:
		if is_inside_tree():
			await get_tree().process_frame
	_reach_scroll.custom_minimum_size.y = minf(_reach_list.get_combined_minimum_size().y, 180.0)
	_net_scroll.scroll_vertical = at
	_reach_scroll.scroll_vertical = reach_at
	refit()


func _net_row(net: Dictionary) -> Control:
	var id: int = int(net.get("id", 0))
	var changing: bool = id == _net_editing
	var row: HBoxContainer = _columns()
	var line: PanelContainer = _in_line(row, LINE_HEIGHT, Paper.PAPER_DARK, Paper.PAPER_SHADE if changing else Paper.PAPER_LIGHT)
	line.set_meta("net_id", id)
	var called: String = _net_name(id)
	row.add_child(_cell(("> " if changing else "") + called, NET_COLUMNS["name"], ""))
	row.add_child(_cell(str(_net_value(net, "ip")), NET_COLUMNS["ip"], ""))
	row.add_child(_cell(str(_net_value(net, "mask")), NET_COLUMNS["mask"], ""))
	row.add_child(_cell(_port_words(net), NET_COLUMNS["port"], "Small"))
	var dhcp: Dictionary = _net_value(net, "dhcp") as Dictionary
	row.add_child(_cell(_range_text(str(dhcp.get("first", "")), str(dhcp.get("last", ""))) if bool(dhcp.get("on", false)) else "nothing", NET_COLUMNS["dhcp"], "Small"))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	_row_button(row, id, "Edit", _edit_net.bind(id)).tooltip_text = "Change %s" % called
	if id != FIRST_NET:
		_row_button(row, id, "Remove", _remove_net.bind(id)).tooltip_text = "Take %s off the router" % called
	return line


## Where its cable goes. The first network has every port that no other took whole.
func _port_words(net: Dictionary) -> String:
	if int(net.get("id", 0)) == _first:
		var free := PackedStringArray()
		for port: String in _sockets:
			if not _nets().any(func(other: Dictionary) -> bool: return int(other.get("id", 0)) != FIRST_NET and str(other.get("port", "")) == port and int(other.get("tag", 0)) == 0):
				free.append(str(_sockets.keys().find(port) + 1))
		return "LAN " + ", ".join(free) if not free.is_empty() else "no port left"
	var port_id: String = _port_of(net)
	var words: String = str(_sockets.get(port_id, port_id))
	if int(net.get("tag", 0)) > 0:
		words += ", tag %d" % int(net["tag"])
	var linked: bool = bool(((_state.get("ports", {}) as Dictionary).get(port_id, {}) as Dictionary).get("link", false))
	return words if linked else words + ", no cable"


## The first network of a router without the page Inside is in its first port, and stays there.
func _port_of(net: Dictionary) -> String:
	return str(_sockets.keys()[0]) if _first < 0 and int(net.get("id", 0)) == FIRST_NET else str(net.get("port", ""))


## The one cross the job is about, so that it is not mistaken for the one beside it.
func _ring_the_cross() -> void:
	for from: int in _reach:
		for to: int in _reach[from] as Dictionary:
			var box: CheckBox = (_reach[from] as Dictionary)[to] as CheckBox
			if not is_instance_valid(box):
				continue
			var wanted: bool = _wanted == "reach" and _wanted_between == PackedStringArray([_net_name(from), _net_name(to)])
			var ring: Node = box.get_node_or_null("Ring")
			if wanted and ring == null:
				ring = CrossRing.new()
				ring.name = "Ring"
				box.add_child(ring)
			elif not wanted and ring != null:
				box.remove_child(ring)
				ring.queue_free()


func _reach_row(net: Dictionary) -> Control:
	var from: int = int(net.get("id", 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", COLUMN_GAP)
	var words: Label = _cell("%s may reach:" % _net_name(from), 330.0, "")
	words.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	words.custom_minimum_size.y = 34.0
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(words)
	var ticks := HFlowContainer.new()
	ticks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ticks.add_theme_constant_override("h_separation", 26)
	ticks.add_theme_constant_override("v_separation", 0)
	row.add_child(ticks)
	var allowed: Array = (net.get("reach", []) as Array).map(func(id: Variant) -> int: return int(id))
	_reach[from] = {}
	for raw: Variant in _nets():
		var to: int = int((raw as Dictionary).get("id", 0))
		if to == from:
			continue
		var box := CheckBox.new()
		box.text = _net_name(to)
		box.set_meta("reach", [from, to])
		box.set_pressed_no_signal(allowed.has(to) or not _only(from, to).is_empty())
		box.toggled.connect(_on_reach.bind(from, to))
		if _has_ports():
			ticks.add_child(_with_ports(box, from, to))
		else:
			ticks.add_child(box)
		(_reach[from] as Dictionary)[to] = box
	return row


func _on_reach(on: bool, from: int, to: int) -> void:
	if not _only(from, to).is_empty():
		_ask_pair(from, to, "all" if on else "nothing", [])
		return
	_asked = "reach"
	_said = "%s may %s to %s." % [_net_name(from), "start connections" if on else "no longer start a connection", _net_name(to)]
	_say("", false)
	reach_requested.emit(from, to, on)


# The form

func _pick_net(key: String, value: String) -> void:
	var boxes: Dictionary = (_net[key] as Dictionary)["boxes"] as Dictionary
	for other: String in boxes:
		(boxes[other] as CheckBox).set_pressed_no_signal(other == value)


func _picked_net(key: String) -> String:
	var boxes: Dictionary = (_net[key] as Dictionary)["boxes"] as Dictionary
	for value: String in boxes:
		if (boxes[value] as CheckBox).button_pressed:
			return value
	return ""


func _net_box() -> CheckBox:
	return (_net["dhcp"] as Dictionary)["box"] as CheckBox


## The tag has a field only when the port is shared, and the range only when it is used.
func _follow_net() -> void:
	(_edit(_net, "tag").get_parent() as Control).visible = _picked_net("how") == "shared"
	_net_range.visible = _net_box().button_pressed and _net_editing != _first


func _write_net_form() -> void:
	var full: bool = _nets().size() >= MOST_NETS and _net_editing == 0
	_net_title.text = "Change %s" % _net_name(_net_editing) if _net_editing > 0 else "New network"
	_net_go.text = "Save" if _net_editing > 0 else "Add network"
	_net_go.disabled = full
	_net_full.text = "The router holds %d networks. Remove one to make room." % MOST_NETS if full else ""
	_net_cancel.visible = _net_editing > 0
	for part: Control in _net_values:
		part.visible = _net_editing != _first
	_net_line.visible = _net_editing == _first
	if _first < 0 and _net_editing == FIRST_NET:
		for part: Control in [(_net["port"] as Dictionary)["cell"] as Control, _net_values[3]]:
			part.visible = false
	_follow_net()


func _fill_net_form(net: Dictionary) -> void:
	_clear_form(_net, _net_problem)
	_say("", false)
	for key: String in ["name", "ip", "mask"]:
		_edit(_net, key).text = str(net.get(key, ""))
	var dhcp: Dictionary = net.get("dhcp", {}) as Dictionary
	_net_box().set_pressed_no_signal(bool(dhcp.get("on", false)))
	for key: String in ["first", "last"]:
		_edit(_net, key).text = str(dhcp.get(key, ""))
	var tag: int = int(net.get("tag", 0))
	_edit(_net, "tag").text = str(tag) if tag > 0 else ""
	_pick_net("how", "shared" if tag > 0 else "whole")
	_pick_net("port", _port_of(net))
	_write_net_form()


func _empty_net() -> void:
	_net_editing = 0
	_fill_net_form({})


func _edit_net(id: int) -> void:
	_close_pair()
	_net_editing = id
	var net: Dictionary = _net_with(id).duplicate()
	net["name"] = _net_name(id)
	_fill_net_form(net)
	_fill_nets()
	var edit: LineEdit = _edit(_net, "name")
	if edit.is_visible_in_tree():
		edit.grab_focus()
		edit.caret_column = edit.text.length()
	refit()


func _cancel_net() -> void:
	_empty_net()
	_fill_nets()
	_say("Nothing changed.", false)
	if _edit(_net, "name").is_visible_in_tree():
		_edit(_net, "name").grab_focus()
	refit()


func _remove_net(id: int) -> void:
	if _same_click():
		return
	_said = "%s is gone from the router." % _net_name(id)
	_asked = "unnet"
	net_remove_requested.emit(id)


## What is in the form, or {} when something in it cannot be sent, and then the form says what.
func _typed_net() -> Dictionary:
	var called: String = _typed(_net, "name")
	if called == "":
		_mark_form(_net, _net_problem, "name", "Give it a name. It is only for you, any name will do.")
		return {}
	if _net_editing == _first:
		var first: Dictionary = _net_with(FIRST_NET).duplicate(true)
		first.erase("id")
		first["name"] = called
		return first
	for key: String in ["ip", "mask"]:
		if _typed(_net, key) == "":
			_mark_form(_net, _net_problem, key, "The router needs an address in this network, one that is not in any other network." if key == "ip"
					else "The mask says how big the network is. 255.255.255.0 leaves room for 254 addresses, 255.255.255.240 for 14.")
			return {}
	var port: String = _picked_net("port")
	if port == "":
		_mark_form(_net, _net_problem, "port", "Which LAN port does its cable go in?" if _first > 0 else "Which port does its cable go in?")
		return {}
	var tag: int = 0
	if _picked_net("how") == "shared":
		tag = int(_typed(_net, "tag"))
		if tag < 1 or tag > 4094:
			_mark_form(_net, _net_problem, "tag", "When one cable carries several networks, a tag says which of them something belongs to. It is the VLAN's number on the switch, from 1 to 4094.")
			return {}
	var on: bool = _net_box().button_pressed
	for key: String in ["first", "last"]:
		if on and _typed(_net, key) == "":
			_mark_form(_net, _net_problem, key, "To hand out addresses the router needs the first and the last of them.")
			return {}
	var net: Dictionary = {"name": called, "ip": _typed(_net, "ip"), "mask": _typed(_net, "mask"), "port": port if port != "" and str(_net_with(_net_editing).get("port", port)) != "" else "", "tag": tag,
			"dhcp": {"on": on, "first": _typed(_net, "first"), "last": _typed(_net, "last")}}
	if _net_editing > 0:
		net["reach"] = (_net_with(_net_editing).get("reach", []) as Array).duplicate()
	return net


func _send_net() -> void:
	if _net_go.disabled:
		return
	_clear_form(_net, _net_problem)
	var net: Dictionary = _typed_net()
	if net.is_empty():
		refit()
		return
	if _net_editing > 0 and _is_same_net(net, _net_with(_net_editing)):
		_cancel_net()
		return
	_say("", false)
	_asked = "net"
	_said = "The network %s has been changed." % str(net["name"]) if _net_editing > 0 else "The network %s is added. On it, the router has the address %s." % [net["name"], net["ip"]]
	net_requested.emit(_net_editing, net)
	refit()


static func _is_same_net(net: Dictionary, other: Dictionary) -> bool:
	var there: Dictionary = other.get("dhcp", {}) as Dictionary
	var here: Dictionary = net.get("dhcp", {}) as Dictionary
	return ["name", "ip", "mask", "port"].all(func(key: String) -> bool: return str(net.get(key, "")) == str(other.get(key, ""))) \
			and int(net.get("tag", 0)) == int(other.get("tag", 0)) and bool(here.get("on", false)) == bool(there.get("on", false)) \
			and str(here.get("first", "")) == str(there.get("first", "")) and str(here.get("last", "")) == str(there.get("last", ""))


func _answer_nets(asked: String, ok: bool, text: String, field: String) -> void:
	if ok:
		if asked == "net":
			_empty_net()
			_fill_nets()
			if _edit(_net, "name").is_visible_in_tree():
				_edit(_net, "name").grab_focus()
		_say(text if text != "" else _said, false)
	elif asked == "net":
		if _nets_on:
			_tabs.current_tab = _tabs.tab_count - 1
		_mark_form(_net, _net_problem, field, text)
	else:
		# A tick goes back to what the router is really doing.
		_fill_nets()
		_say(text, true)


# ---------------------------------------------------------------------------
# Routes: the networks it is not on itself. See routes_part.gd.

## Build what is needed for it, and show the way in where it belongs: on Networks, or last on Internet for a router without that page.
func _place_routes() -> void:
	if _routes_room > 0 and _routes_part == null:
		_routes_part = RoutesPart.new(self)
		_pages[0].get_parent().add_child(_routes_part)
		_routes_part.back_requested.connect(_close_routes)
		_routes_part.set_requested.connect(func(id: int, to: String, mask: String, via: String, distance: int) -> void:
			_asked = "route"
			route_requested.emit(id, to, mask, via, distance))
		_routes_part.remove_requested.connect(func(id: int) -> void:
			_asked = "unroute"
			route_remove_requested.emit(id))
		_routes_ways = [_way_to_routes("routes_internet"), null]
		_pages[1].add_child(_routes_ways[0])
	if _routes_room > 0 and _nets_page != null and _routes_ways[1] == null:
		_routes_ways[1] = _way_to_routes("routes_nets")
		_nets_page.add_child(_routes_ways[1])
	if _routes_part == null:
		return
	_routes_ways[0].visible = _routes_room > 0 and not _nets_on
	if _routes_ways[1] != null:
		_routes_ways[1].visible = _routes_room > 0 and _nets_on
	if _routes_room == 0:
		_close_routes()


## A line with the button that opens it.
func _way_to_routes(pointer: String) -> Control:
	var part := VBoxContainer.new()
	part.add_theme_constant_override("separation", 6)
	part.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	part.add_child(row)
	row.add_child(_pointer_slot(pointer, false))
	var line: Label = make_text(_own("routes_way"), "Small")
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	var open: Button = make_button(_own("routes_open"))
	open.name = "OpenRoutes"
	open.pressed.connect(func() -> void:
		_open_routes()
		_routes_part.first_field().grab_focus())
	row.add_child(open)
	return part


func _open_routes() -> void:
	if _routes_room == 0 or _is_on_routes():
		return
	_say("", false)
	_routes_part.visible = true
	_show_page(_tabs.current_tab)
	_show_wanted()


func _close_routes() -> void:
	if not _is_on_routes():
		return
	_say("", false)
	_routes_part.visible = false
	_show_page(_tabs.current_tab)
	_show_wanted()


# ---------------------------------------------------------------------------
# Who can open this page, and with which password

func _own(key: String, values: Dictionary = {}) -> String:
	return Paper.fill(str(_own_words.get(key, "")), values)


func _build_page_part(page: VBoxContainer) -> void:
	_page_part = VBoxContainer.new()
	_page_part.add_theme_constant_override("separation", 8)
	page.add_child(_page_part)
	_page_part.add_child(HSeparator.new())
	_page_part.add_child(_heading_row(_own("page_head"), _own("about_page"), PAGE_NOTE))
	_page_now = make_text("")
	_page_part.add_child(_page_now)
	_page_password = make_text("")
	_page_part.add_child(_page_password)
	_page_row = HBoxContainer.new()
	_page_row.add_theme_constant_override("separation", 14)
	_page_part.add_child(_page_row)
	_page_row.add_child(_pointer_slot("password", false))
	var caption: Label = make_text(_own("password_new"))
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_page_row.add_child(caption)
	_page_word = LineEdit.new()
	_page_word.keep_editing_on_text_submit = true
	_page_word.custom_minimum_size.x = 260.0
	_page_word.max_length = LONGEST_PASSWORD
	_page_word.tooltip_text = _own("password_new")
	_page_word.text_submitted.connect(func(_text: String) -> void: _change_password())
	# What was wrong with the last one is not said about the next.
	_page_word.text_changed.connect(func(_text: String) -> void: _say("", false))
	_page_row.add_child(_page_word)
	_page_go = _add_button(_own("password_go"), _change_password)
	_page_go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_page_row.add_child(_page_go)


func _change_password() -> void:
	var fault: String = password_fault(_page_word.text)
	if fault != "":
		_say(_own(fault, {"least": SHORTEST_PASSWORD}), true)
		_page_word.grab_focus()
		refit()
		return
	_say("", false)
	_asked = "password"
	password_requested.emit()


## Why this one will not do, as a key in the words of the page, or "".
static func password_fault(word: String) -> String:
	var plain: String = word.strip_edges().to_lower()
	if plain.length() < SHORTEST_PASSWORD:
		return "password_short"
	var is_known: bool = (Loose.page_words("router")["password_known_words"] as Array).any(func(known: String) -> bool: return plain == known or plain.trim_prefix(known).is_valid_int() and plain.begins_with(known))
	return "password_known" if is_known or plain.replace(plain[0], "") == "" or "01234567890123456789".contains(plain) or "98765432109876543210".contains(plain) else ""


## The state speaks of a password from the day somebody may want another one.
func _fill_page() -> void:
	var on: bool = _state.has("password")
	if on and _page_part == null:
		_build_page_part(_pages[0])
	if _page_part == null:
		return
	_page_part.visible = on
	if not on:
		return
	var first: String = _net_name(FIRST_NET)
	var others: Array = _nets().map(func(net: Dictionary) -> int: return int(net["id"])).filter(func(id: int) -> bool: return id != FIRST_NET)
	var can: Array = others.filter(_gets_to_page).map(_net_name)
	var where: String = _own("page_where" if not others.is_empty() else "page_where_one", {"ip": str((_state.get("lan", {}) as Dictionary).get("ip", "")), "net": first})
	if not can.is_empty():
		where += " " + _own("page_others" if can.size() > 1 else "page_other", {"who": _rule_ids(can), "net": first})
	elif not others.is_empty():
		where += " " + _own("page_nobody_else")
	_page_now.text = where
	var is_own: bool = str(_state["password"]) != ""
	var kept: String = "_school" if str(_state.get("site", "")) == SchoolDay.SITE else ""
	_page_password.text = _own("password_own") + " " + _own(("password_slip" if _slip != "" else "password_kept") + kept, {"word": _slip.replace(" ", "\u00a0")}) if is_own else _own("password_came")
	var held: bool = _page_go.has_focus() or _page_word.has_focus()
	_page_row.visible = not is_own
	if held and is_own:
		_edit(_lan, "ip").grab_focus()


func _gets_to_page(id: int) -> bool:
	var ports: Array = _only(id, FIRST_NET)
	if not ports.is_empty():
		return ports.any(func(one: Dictionary) -> bool: return str(one["proto"]) == "tcp" and int(one["port"]) == PAGE_PORT)
	return _may_reach(id, FIRST_NET)


static func _rule_ids(names: Array) -> String:
	return str(names[0]) if names.size() == 1 else ", ".join(PackedStringArray(names.slice(0, -1))) + " and " + str(names[-1])


# ---------------------------------------------------------------------------
# The log, on "From outside"

func _build_log(page: VBoxContainer) -> void:
	_log_row = HBoxContainer.new()
	_log_row.add_theme_constant_override("separation", 14)
	_log_row.visible = false
	page.add_child(_log_row)
	_log_line = make_text("", "Small")
	_log_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_log_row.add_child(_log_line)
	_log_row.add_child(_add_button(_own("log_go"), func() -> void: log_requested.emit()))


func _fill_log() -> void:
	var log: Dictionary = (_firm.get("care", {}) as Dictionary).get("log", {}) as Dictionary
	_log_row.visible = _log_on and log.has("printed") and int(log.get("from_day", -1)) >= 0
	if _log_row.visible:
		_log_line.text = _own("log_line", {"from": GameDate.of(int(log["from_day"]))["text"], "printed": GameDate.of(int((log["printed"] as Dictionary)["day"]))["text"]})


# ---------------------------------------------------------------------------
# Which ports get through between two networks

func _has_ports() -> bool:
	return _state.has("password")


## The ports that are let through from one network to another, or [] when it is all or nothing.
func _only(from: int, to: int) -> Array:
	var only: Dictionary = _net_with(from).get("only", {}) as Dictionary
	return only.get(to, only.get(str(to), [])) as Array


func _may_reach(from: int, to: int) -> bool:
	return (_net_with(from).get("reach", []) as Array).any(func(id: Variant) -> bool: return int(id) == to)


## "TCP 104, UDP 53"
static func _ports_text(ports: Array) -> String:
	return ", ".join(PackedStringArray(ports.map(func(one: Dictionary) -> String: return "%s %d" % [str(one["proto"]).to_upper(), int(one["port"])])))


func _through(from: int, to: int) -> String:
	var ports: Array = _only(from, to)
	if ports.is_empty():
		return _own("through_all" if _may_reach(from, to) else "through_nothing")
	var more: int = ports.size() - 3
	return _own("through_some", {"ports": _ports_text(ports)}) if more <= 0 else _own("through_more", {"ports": _ports_text(ports.slice(0, 3)), "more": more})


## The button that says what gets through from one to the other. Pressing it is the way to change that.
func pair_button(from: int, to: int) -> Button:
	return _pair_buttons.get([from, to]) as Button


func _with_ports(box: CheckBox, from: int, to: int) -> Control:
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 12)
	both.add_child(box)
	var button: Button = _row_button(both, 0, "Ports", _open_pair.bind(from, to))
	button.text = _through(from, to)
	button.tooltip_text = _own("ports_tip", {"from": _net_name(from), "to": _net_name(to)})
	button.set_meta("pair", [from, to])
	if _pair == [from, to]:
		button.add_theme_stylebox_override("normal", button.get_theme_stylebox("pressed"))
	_pair_buttons[[from, to]] = button
	return both


func _focus_pair(pair: Array) -> void:
	var button: Button = pair_button(pair[0], pair[1])
	if button != null and button.is_visible_in_tree():
		button.grab_focus()


## It stands in the place of the form for a new network, so the sheet keeps its height.
func _build_pair() -> void:
	_pair_part = VBoxContainer.new()
	_pair_part.add_theme_constant_override("separation", 6)
	_pair_part.visible = false
	_nets_page.add_child(_pair_part)
	_pair_title = make_heading("")
	_pair_part.add_child(_pair_title)
	var group := ButtonGroup.new()
	for key: String in ["nothing", "some", "all"]:
		var box := CheckBox.new()
		box.text = _own("pair_" + key)
		box.button_group = group
		box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_pair_boxes[key] = box
		if key != "some":
			_pair_part.add_child(box)
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_pair_part.add_child(row)
		row.add_child(box)
		var edit := LineEdit.new()
		edit.keep_editing_on_text_submit = true
		edit.custom_minimum_size.x = 420.0
		edit.max_length = 90
		edit.text_submitted.connect(func(_text: String) -> void: _send_pair())
		_attach_filter(edit, _clean_ports)
		edit.text_changed.connect(func(_text: String) -> void: (_pair_boxes["some"] as CheckBox).button_pressed = true)
		row.add_child(edit)
		var mark: Control = Icon.new("cross", Paper.FAULT_RED, 22.0)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.visible = false
		row.add_child(mark)
		var hint: Label = make_text(_own("ports_hint"), "Small")
		hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(hint)
		_pair_ports["ports"] = {"edit": edit, "mark": mark}
		box.pressed.connect(func() -> void: edit.grab_focus())
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 10)
	_pair_part.add_child(last)
	_pair_problem = make_text("", "Problem")
	_pair_problem.visible = false
	var room: Control = _room_for(_pair_problem)
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	last.add_child(room)
	last.add_child(_add_button("Cancel", _cancel_pair))
	last.add_child(_add_button("Save", _send_pair))
	_watch(_pair_ports, _pair_problem)
	for box: CheckBox in _pair_boxes.values():
		box.toggled.connect(func(_on: bool) -> void: _take_back(_pair_ports, _pair_problem, "ports"))


func _open_pair(from: int, to: int) -> void:
	if _net_editing > 0:
		_empty_net()
	_pair = [from, to]
	_clear_form(_pair_ports, _pair_problem)
	_say("", false)
	var ports: Array = _only(from, to)
	_edit(_pair_ports, "ports").text = _ports_text(ports)
	_choose_pair("some" if not ports.is_empty() else "all" if _may_reach(from, to) else "nothing")
	_pair_title.text = _own("pair_title", {"from": _net_name(from), "to": _net_name(to)})
	_net_form.visible = false
	_pair_part.visible = true
	_fill_nets()
	_edit(_pair_ports, "ports").grab_focus()
	_edit(_pair_ports, "ports").caret_column = _edit(_pair_ports, "ports").text.length()
	refit()


func _choose_pair(wanted: String) -> void:
	for key: String in _pair_boxes:
		(_pair_boxes[key] as CheckBox).set_pressed_no_signal(key == wanted)


func _close_pair() -> void:
	_pair = []
	_todo = []
	if _pair_part != null:
		_clear_form(_pair_ports, _pair_problem)
		_pair_part.visible = false
		_net_form.visible = true


func _cancel_pair() -> void:
	var pair: Array = _pair
	_close_pair()
	_fill_nets()
	_focus_pair(pair)
	_say("Nothing changed.", false)
	refit()


static func _clean_ports(text: String) -> String:
	var kept: String = ""
	for letter: String in text.to_upper().split(""):
		if "0123456789TCPUD, ".contains(letter):
			kept += letter
	return kept


## "104, UDP 53" as ports. One without a word in front of it is TCP. Returns {"ports"} or {"problem": a key in the words, "word"}.
static func read_ports(text: String) -> Dictionary:
	var ports: Array = []
	var form := RegEx.create_from_string("^(TCP|UDP)?\\s*(\\d+)$")
	# A space between two numbers says the same as a comma.
	var tidy: String = RegEx.create_from_string("(\\d)\\s+").sub(text.to_upper(), "$1,", true)
	for part: String in tidy.split(",", false):
		var word: String = part.strip_edges()
		if word == "":
			continue
		var found: RegExMatch = form.search(word)
		if found == null:
			return {"problem": "ports_word", "word": word}
		var port: int = found.get_string(2).left(6).to_int()
		if port < 1 or port > 65535:
			return {"problem": "ports_range", "word": found.get_string(2)}
		var one: Dictionary = {"proto": "udp" if found.get_string(1) == "UDP" else "tcp", "port": port}
		if not ports.has(one):
			ports.append(one)
	return {"ports": ports} if not ports.is_empty() else {"problem": "ports_none", "word": ""}


func _send_pair() -> void:
	if _pair.is_empty():
		return
	_clear_form(_pair_ports, _pair_problem)
	var wanted: String = "nothing"
	for key: String in _pair_boxes:
		if (_pair_boxes[key] as CheckBox).button_pressed:
			wanted = key
	var ports: Array = []
	if wanted == "some":
		var read: Dictionary = read_ports(_edit(_pair_ports, "ports").text)
		if read.has("problem"):
			_mark_form(_pair_ports, _pair_problem, "ports", _own(str(read["problem"]), {"word": read["word"]}))
			refit()
			return
		ports = read["ports"]
	_ask_pair(_pair[0], _pair[1], wanted, ports)


## One change can be two questions to the host. They are asked in the order that never opens more than was wanted.
func _ask_pair(from: int, to: int, wanted: String, ports: Array) -> void:
	var had: Array = _only(from, to)
	_todo = []
	match wanted:
		"nothing":
			if _may_reach(from, to):
				_todo.append([from, to, false])
			if not had.is_empty():
				_todo.append([from, to, []])
		"some":
			if _ports_text(had) != _ports_text(ports):
				_todo.append([from, to, ports])
		"all":
			if not had.is_empty():
				_todo.append([from, to, []])
			if not _may_reach(from, to):
				_todo.append([from, to, true])
	if _todo.is_empty():
		_cancel_pair()
		return
	_said = _own("done_" + wanted, {"from": _net_name(from), "to": _net_name(to), "ports": _ports_text(ports)})
	_say("", false)
	_ask_next()


func _ask_next() -> void:
	var next: Array = _todo.pop_front()
	_asked = "pair"
	if next[2] is bool:
		reach_requested.emit(next[0], next[1], next[2])
	else:
		reach_ports_requested.emit(next[0], next[1], next[2])


func _answer_pair(ok: bool, text: String, field: String) -> void:
	if ok and not _todo.is_empty():
		_ask_next()
		return
	_todo = []
	if ok:
		var pair: Array = _pair
		_close_pair()
		_fill_nets()
		if not pair.is_empty():
			_focus_pair(pair)
		_say(_said, false)
	elif not _pair.is_empty():
		_mark_form(_pair_ports, _pair_problem, field, text)
	else:
		_fill_nets()
		_say(text, true)


## "wide open", written on the line by hand with a ring round it.
class WideOpen:
	extends Control

	const Colours := preload("res://ui/paper_theme.gd")

	func _init() -> void:
		custom_minimum_size = Vector2(132.0, 30.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var words := Label.new()
		words.text = "wide open"
		words.theme_type_variation = "Hand"
		words.add_theme_color_override("font_color", Colours.FAULT_RED)
		words.add_theme_font_size_override("font_size", 23)
		words.position = Vector2(22.0, 2.0)
		words.rotation = deg_to_rad(-3.5)
		add_child(words)

	func _draw() -> void:
		# Gone round once and a bit, the way a ring is drawn in a hurry.
		var ring := PackedVector2Array()
		for i: int in 40:
			var part: float = float(i) / 39.0
			var turn: float = -2.2 + TAU * 1.1 * part
			# Flatter on top, fuller at the lower left, and it misses where it began.
			var across: float = 57.0 + 2.0 * sin(turn + 0.8) + 7.0 * part
			var down: float = 13.0 + 1.2 * sin(turn * 2.0 + 1.0) + 2.0 * part
			ring.append(Vector2(66.0, 15.0) + Vector2(cos(turn) * across, sin(turn + 0.06) * down))
		draw_polyline(ring, Colours.FAULT_RED, 2.0, true)


## Gone over with a yellow pen, and a ring in black round the cross itself.
class CrossRing:
	extends Control

	const RingPaper := preload("res://ui/paper_theme.gd")
	const HIGHLIGHTER := Color("ffd83d")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_behind_parent = true
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var middle: float = size.y * 0.5
		draw_polyline(PackedVector2Array([Vector2(-8, middle + 1.0), Vector2(size.x * 0.5, middle - 1.0), Vector2(size.x + 10.0, middle)]), HIGHLIGHTER, minf(size.y, 32.0) - 4.0, true)
		var ring := PackedVector2Array()
		for i: int in 27:
			var angle: float = -2.2 + TAU * float(i) / 24.0
			ring.append(Vector2(12.0, middle) + Vector2(cos(angle) * 20.0, sin(angle) * 14.5) * (1.0 + 0.004 * float(i)))
		draw_polyline(ring, RingPaper.MARKER_BLACK, 2.5, true)
