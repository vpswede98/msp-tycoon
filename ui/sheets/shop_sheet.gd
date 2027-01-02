class_name ShopSheet
extends "res://ui/sheets/sheet.gd"
## The shop's price list: a photocopy with a staple through the corner. Each line has the
## name, a row of dots, the price and a sentence about the thing. Ordering is done by
## phone. What has happened to an order is written beside its line in pen: ordered and
## when it comes, on the bench and until when it can go back, sent back.
##
## The sheet only asks. The words on the list come from the "words" part of
## data/shop.json.

signal order_requested(item_id: String)
## The same to another place where there is work to do. `site` is its id.
signal order_to_requested(item_id: String, site: String)
signal return_requested(order_id: int)

const Dates := preload("res://ui/sheets/calendar_sheet.gd")
const Leaflet := preload("res://ui/sheets/isp_sheet.gd")

## An order in one of these states is a thing the firm has or is getting.
const LIVE: PackedStringArray = ["ordered", "arrived", "placed"]
## The list as it was, and the wider one with the parts and the shelf on it.
const NARROW := 860.0
const WIDE := 1120.0
## The sheet's margins, left and right together.
const MARGINS := 60.0
const GARAGE := "garage"
## The router that made way for a bigger one in the garage. It is ours, so it is not on the list, and it goes along for nothing.
const OLD_ROUTER := "r5_attic"
## The width of a button and the room beside it.
const BESIDE := 190.0

var _shop: Dictionary = {}
var _firm: Dictionary = {}
var _words: Dictionary = {}
var _long: bool = false
var _heading: Label
var _phone: Label
var _where: HBoxContainer    # which place it is driven to, while there is more than one
var _site: String = GARAGE
var wanted_site: String = GARAGE   ## where what Jocke has just asked for goes, ticked when the list is opened
var _list: VBoxContainer
var _window: ScrollContainer ## round the list, which rolls only when the screen is too low for all of it
var _copy: Photocopy
var _rolled: int = 0         # how far down it was, when the list is written again
var _tight: bool = false
var _own: HBoxContainer      # under the list, in pen: what we have ourselves
var _small_print: Label
var _account: Label
var _status: Label


func _init() -> void:
	super()
	sheet_size = Vector2(860, 400)
	tilt_degrees = 0.5

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	content.add_child(top)
	top.add_child(Staple.new())
	var top_text := VBoxContainer.new()
	top_text.add_theme_constant_override("separation", 2)
	top_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(top_text)
	_heading = make_text("", "Heading")
	top_text.add_child(_heading)
	_phone = make_text("", "Mono")
	top_text.add_child(_phone)

	_where = HBoxContainer.new()
	_where.add_theme_constant_override("separation", 18)
	content.add_child(_where)

	_window = ScrollContainer.new()
	_window.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_window.follow_focus = true
	content.add_child(_window)
	_copy = Photocopy.new()
	_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_window.add_child(_copy)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_copy.add_child(_list)

	_own = HBoxContainer.new()
	_own.add_theme_constant_override("separation", 14)
	content.add_child(_own)
	_small_print = make_text("", "Small")
	_small_print.add_theme_font_size_override("font_size", 15)
	content.add_child(_small_print)
	_account = make_text("", "HandSmall")
	_account.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	_account.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	content.add_child(_account)
	_status = make_text("", "Small")
	_status.custom_minimum_size.y = 26.0
	content.add_child(_status)


## Show the list for the firm as it is now and open the sheet. `shop` is the parsed
## data/shop.json, `firm` the host's "firm". Call it again when the firm has changed.
func show_list(shop: Dictionary, firm: Dictionary) -> void:
	_shop = shop
	_firm = firm.duplicate(true)
	_words = shop.get("words", {}) as Dictionary
	set_title(_word("title", {}))
	_set_line(_heading, _word("heading_winter" if _is_after_new_year() else "heading_autumn" if _care_stage() != "" else "heading", {}))
	_set_line(_phone, _word("phone", {}))
	_set_line(_small_print, _word("small_print", {}))
	_set_line(_account, _word("account" if int(firm.get("loan", 0)) > 0 else "account_free", {"money": Paper.kr(int(firm.get("money", 0))), "loan": Paper.kr(int(firm.get("loan", 0)))}))

	if not is_open:
		# What Jocke has just asked for goes first. Without that, the list opens on the job that is going on.
		_site = OutWork.CLINIC if wanted_site == GARAGE and _is_for_clinic() else wanted_site
	_rolled = _window.scroll_vertical if is_open else 0
	_fill_where()
	var had_focus: String = ""
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null and (_list.is_ancestor_of(focused) or _own.is_ancestor_of(focused)):
		had_focus = str(focused.get_meta("item", ""))
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_first_focus = null
	# The firm knows what is on the list today. Some things turn up when there is a use for them.
	var on_list: Array = firm.get("price_list", []) as Array
	var items: Array = (shop.get("items", []) as Array).filter(func(item: Dictionary) -> bool: return on_list.has(str(item["id"])) and _has_use(item) and not _is_fitted(item) and not _is_outgrown(item))
	_long = items.any(func(item: Dictionary) -> bool: return item.has("from")) or _where.visible
	sheet_size.x = WIDE if _long else NARROW
	_tight = _site == OutWork.CLINIC and _care_stage() != ""
	if _tight:
		# What Eva asks about comes first.
		var asked: Array = items.filter(func(item: Dictionary) -> bool: return str(item.get("from", "")) == Care.PART)
		items = asked + items.filter(func(item: Dictionary) -> bool: return not asked.has(item))
	for index: int in items.size():
		_add_item(items[index] as Dictionary, index == items.size() - 1, had_focus)
	_fill_own(had_focus)
	if not is_open:
		_say("", false)
	refit()
	open_sheet()
	_settle()


## The places it can be driven to: the garage, a customer we have agreed on a job with, and premises of our own.
func _places() -> PackedStringArray:
	var out := PackedStringArray([GARAGE])
	if str((_firm.get("clinic", {}) as Dictionary).get("state", "")) == ClinicJob.AGREED or _care_stage() in [Care.COPY, Care.ALONE]:
		out.append(OutWork.CLINIC)
	if (_firm.get("price_list", []) as Array).has("fibre_set"):
		out.append(MillWork.MILL)
	if not str((_firm.get("office", {}) as Dictionary).get("state", "none")) in ["none", "offered"]:
		out.append(OutWork.OFFICE)
	return out


func _fill_where() -> void:
	var places: PackedStringArray = _places()
	if not places.has(_site):
		_site = GARAGE
	for child: Node in _where.get_children():
		_where.remove_child(child)
		child.queue_free()
	_where.visible = places.size() > 1
	if not _where.visible:
		return
	var caption := Label.new()
	caption.text = _word("where", {})
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_where.add_child(caption)
	var group := ButtonGroup.new()
	for site: String in places:
		var box := Leaflet.SlipBox.new()
		box.text = _word("to_" + site, {})
		box.set_meta("site", site)
		box.button_group = group
		box.button_pressed = site == _site
		box.pressed.connect(_on_where.bind(site))
		_where.add_child(box)


func _on_where(site: String) -> void:
	if site == _site:
		return
	_site = site
	_say("", false)
	show_list(_shop, _firm)
	_rolled = 0
	for box: Node in _where.get_children():
		if str(box.get_meta("site", "")) == site:
			(box as Control).grab_focus()


## They print a new one after New Year, with what a roof can need on it.
func _is_after_new_year() -> bool:
	return not (_firm.get("roofs", {}) as Dictionary).is_empty() and int((_firm["date"] as Dictionary)["year"]) > 2008


func _care_stage() -> String:
	return str((_firm.get("care", {}) as Dictionary).get("stage", ""))


## While the job at the clinic is the one that is going on, the list is about that.
func _is_for_clinic() -> bool:
	return _care_stage() in [Care.COPY, Care.ALONE] and not ((_firm["care"] as Dictionary)["done"] as Dictionary).has(_care_stage())


## In another place only what can stand there is worth reading about. What is only sold for the clinic is not on the garage's list.
func _has_use(item: Dictionary) -> bool:
	if _site == GARAGE:
		return str(item.get("from", "")) != Care.PART
	return not Sites.use_of(OutWork.read_file(Firm.SITES_PATH)[_site] as Dictionary, str(item["id"])).is_empty()


## Written under the list by hand: the old router from the garage lies in the attic, and can go along to the clinic. It is told from the
## garage's router being another model, as the host does it.
func _fill_own(had_focus: String) -> void:
	for child: Node in _own.get_children():
		_own.remove_child(child)
		child.queue_free()
	var brought: Dictionary = {}
	for order: Dictionary in _orders():
		if str(order["item"]) == OLD_ROUTER and str(order.get("state", "")) != "returned":
			brought = order
	var is_free: bool = str((_firm.get("net", {}) as Dictionary).get("state", "")) in ["fitted", "done"] and brought.is_empty()
	var is_here: bool = str(brought.get("site", "")) == OutWork.CLINIC and str(brought.get("state", "")) == "arrived"
	_own.visible = _site == OutWork.CLINIC and _care_stage() in [Care.COPY, Care.ALONE] and (is_free or is_here)
	if not _own.visible:
		return
	var pen: Label = make_text(_word("old_router_there" if is_here else "old_router", {}), "HandSmall")
	pen.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	pen.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_own.add_child(pen)
	# Only one router more has a place there.
	if is_here or LIVE.has(str(_latest_order("r5w").get("state", ""))):
		return
	var button: Button = make_button(_word("old_router_take", {}), "arrow")
	button.set_meta("item", OLD_ROUTER)
	button.pressed.connect(func() -> void:
		if not is_double_click():
			order_to_requested.emit(OLD_ROUTER, _site))
	_own.add_child(button)
	if _first_focus == null or had_focus == OLD_ROUTER:
		_first_focus = button


## Memory, disks and the shelf stay where they are once they are in. There is nothing left to
## ask about them, so they leave the list and it keeps to one page.
func _is_fitted(item: Dictionary) -> bool:
	return item.has("from") and str(_latest_order(str(item["id"])).get("state", "")) == "placed"


## The plain switch does nothing that the one with VLANs doesn't. Once that hangs there it is only
## on the list for whoever has one, and may want to send it back.
func _is_outgrown(item: Dictionary) -> bool:
	return _site == GARAGE and str(item["id"]) == "s8" and str(_latest_order("s8").get("state", "returned")) == "returned" \
			and str((_firm.get("net", {}) as Dictionary).get("state", "")) in ["fitted", "done"]


## The host's answer to an order or a return: {"ok", "code", "text", "field"}.
func show_result(reply: Dictionary) -> void:
	_say(str(reply.get("text", "")), not bool(reply.get("ok", false)))
	refit()
	_settle()


## New lines only know how tall they are once they have their width. The paper is
## measured again when they do.
func _settle() -> void:
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
		if not is_open:
			return
		_layout()
		_window.scroll_vertical = _rolled


## The list takes what the rest of the paper leaves of the screen.
func _layout() -> void:
	if _window != null and size.y > 0.0:
		_window.custom_minimum_size.y = 0.0
		var rest: float = _margin.get_combined_minimum_size().y
		_window.custom_minimum_size.y = minf(_copy.get_combined_minimum_size().y, maxf(size.y - 50.0 - rest, 120.0))
	super()


func _add_item(item: Dictionary, is_last: bool, had_focus: String) -> void:
	var item_id: String = str(item.get("id", ""))
	var order: Dictionary = _latest_order(item_id)
	var state: String = str(order.get("state", ""))
	var today: int = int(_firm.get("day", 0))

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	_list.add_child(line)
	var name_label := Label.new()
	name_label.text = str(item.get("name", item_id))
	name_label.theme_type_variation = "Heading"
	line.add_child(name_label)
	line.add_child(Leader.new())
	var price := Label.new()
	price.text = Paper.kr(int(item.get("price", 0)))
	price.theme_type_variation = "Mono"
	line.add_child(price)
	var sentence: String = str((_words.get("items", {}) as Dictionary).get(item_id, ""))
	if _tight:
		sentence = str((_words.get("items_short", {}) as Dictionary).get(item_id, sentence))
	# On the long list, what there is nothing more to do about keeps its line and no more.
	var settled: bool = _long and not _can_ask(item, state, today > int(order.get("return_until", today)) or bool(order.get("billed", false)))
	# With five things on the list the button stands beside the sentence, and what is in pen under it.
	var said := VBoxContainer.new()
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if sentence != "" and not settled:
		var words: Label = make_text(sentence)
		# Its real width from the start, so its height is right from the start.
		words.custom_minimum_size.x = sheet_size.x - MARGINS - 38.0 - (BESIDE if _tight else 0.0)
		if _tight:
			said.add_child(words)
		else:
			_list.add_child(words)

	# In pen beside the line: what has happened to it. Then the one thing to do about it.
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 14)
	under.custom_minimum_size.y = 30.0 if settled else 44.0
	_list.add_child(under)
	var pen: Label = make_text("", "HandSmall")
	pen.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	pen.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	under.add_child(said if _tight else pen)
	if _tight:
		said.add_child(pen)
	else:
		said.free()
	var button: Button = null
	match state:
		"ordered":
			pen.text = _word("state_ordered", {"date": _date(int(order.get("arrive_day", today + 1)))})
		"arrived", "placed":
			var until: int = int(order.get("return_until", today))
			var values: Dictionary = {"date": _date(until)}
			pen.text = _word("state_" + state + ("" if _site == GARAGE or state == "placed" else "_there"), values)
			if state == "placed" and item.has("from"):
				# Screwed in or screwed up, so it stays.
				pen.text = _word("state_fitted", values, "in use")
			elif bool(order.get("billed", false)):
				pen.text = _word("state_billed", values)
			elif today <= until:
				button = make_button(_word("return", {}, "Send it back"), "arrow")
				button.pressed.connect(func() -> void:
					if not is_double_click():
						return_requested.emit(int(order.get("id", 0))))
			else:
				pen.text = _word("replaced" if _is_replaced(item) else "return_over", values)
		_:
			var other: Dictionary = _other_of_kind(item)
			if not other.is_empty() and _words.has("only_one"):
				# One of a kind is enough, and the list says which one is in the way.
				pen.text = _word("only_one_ordered" if str(other.get("state", "")) == "ordered" else "only_one", {"name": str(other.get("name", ""))})
				if _is_replaced(item):
					pen.text = _word("replaced", {})
			else:
				pen.text = _word("state_returned", {}) if state == "returned" else ""
				button = make_button(_word("order", {}, "Phone it in"), "phone")
				button.pressed.connect(func() -> void:
					if not is_double_click():
						if _site == GARAGE:
							order_requested.emit(item_id)
						else:
							order_to_requested.emit(item_id, _site))
	pen.visible = not _tight or pen.text != ""
	if button != null:
		button.set_meta("item", item_id)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		under.add_child(button)
		if _first_focus == null or item_id == had_focus:
			_first_focus = button
	if not is_last:
		var rule := HSeparator.new()
		var thin := StyleBoxLine.new()
		thin.color = Paper.PAPER_DARK
		thin.thickness = 1
		rule.add_theme_stylebox_override("separator", thin)
		rule.add_theme_constant_override("separation", 10)
		_list.add_child(rule)


## Whether there is a button beside the item, or something of it still on the way.
func _can_ask(item: Dictionary, state: String, too_late: bool) -> bool:
	match state:
		"ordered":
			return true
		"arrived":
			return not too_late
		"placed":
			return not too_late and not item.has("from")
	return _other_of_kind(item).is_empty()


## The newest order of an item, {} when it was never ordered.
## Every order but those for something that is broken. A new one can be bought in its place.
func _orders() -> Array:
	return (_firm.get("orders", []) as Array).filter(func(order: Dictionary) -> bool: return str(order.get("state", "")) != "broken" and not bool(order.get("dead", false)))


func _latest_order(item_id: String) -> Dictionary:
	var latest: Dictionary = {}
	for entry: Variant in _orders():
		var order: Dictionary = entry as Dictionary
		if str(order.get("item", "")) == item_id and str(order.get("site", GARAGE)) == _site and int(order.get("id", 0)) >= int(latest.get("id", -1)):
			latest = order
	return latest


## Another thing of the same kind that the firm has or is getting, {} when there is none.
func _other_of_kind(item: Dictionary) -> Dictionary:
	var kinds: Dictionary = {}
	for entry: Variant in _shop.get("items", []) as Array:
		kinds[str((entry as Dictionary).get("id", ""))] = _kind(entry as Dictionary)
	var kind: String = _kind(item)
	var place: String = _place_of(str(item.get("id", "")))
	for entry: Variant in _orders():
		var order: Dictionary = entry as Dictionary
		var other_id: String = str(order.get("item", ""))
		if kind != "" and str(order.get("site", GARAGE)) == _site and other_id != str(item.get("id", "")) and LIVE.has(str(order.get("state", ""))) \
				and (str(kinds.get(other_id, "")) == kind or (place != "" and _place_of(other_id) == place)):
			return order
	return {}


## At a customer's, what a thing becomes when it is put up. Two that become the same cannot both be there.
func _place_of(item_id: String) -> String:
	if _site != OutWork.CLINIC:
		return ""
	return str(Sites.use_of(OutWork.read_file(Firm.SITES_PATH)[_site] as Dictionary, item_id).get("device", ""))


## True for the small routers once the one with several networks stands in their place.
func _is_replaced(item: Dictionary) -> bool:
	return _site == GARAGE and _kind(item) == "router" and str((_firm.get("net", {}) as Dictionary).get("state", "")) in ["fitted", "done"]


## Which things an item counts as one of: "router", "switch".
func _kind(item: Dictionary) -> String:
	return str(item.get("group", item.get("kind", "")))


func _date(day: int) -> String:
	return str(Dates.date_of(day, _firm)["text"])


func _say(text: String, problem: bool) -> void:
	_status.text = text
	_status.theme_type_variation = "Problem" if problem else "Small"


func _word(key: String, values: Dictionary, fallback: String = "") -> String:
	return Paper.fill(str(_words.get(key, fallback)), values)


func _set_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = text != ""


## The row of dots between a name and its price.
class Leader:
	extends Control

	const DotPaper := preload("res://ui/paper_theme.gd")

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(40, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var x: float = 4.0
		while x < size.x - 2.0:
			draw_rect(Rect2(x, size.y - 9.0, 2.0, 2.0), DotPaper.PENCIL, true)
			x += 9.0


## The staple through the corner of the list, put in at a slant.
class Staple:
	extends Control

	const StaplePaper := preload("res://ui/paper_theme.gd")

	func _init() -> void:
		custom_minimum_size = Vector2(34, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# A flat wire, pressed into the paper at both ends.
		var a := Vector2(5, 21)
		var b := Vector2(29, 10)
		var along: Vector2 = (b - a).normalized()
		var across := Vector2(-along.y, along.x)
		draw_line(a + Vector2(1.5, 2.5), b + Vector2(1.5, 2.5), StaplePaper.PAPER_DARK, 4.0, true)
		draw_line(a, b, StaplePaper.PENCIL, 4.0, true)
		draw_line(a + along * 3.0 - across * 1.2, b - along * 3.0 - across * 1.2, StaplePaper.PAPER_DARK, 1.0, true)
		for end: Vector2 in [a, b]:
			draw_line(end - across * 3.5, end + across * 3.5, StaplePaper.MARKER_BLACK, 2.0, true)


## The copied page the lines stand on: the copier left a dark edge down one side and a
## few specks of toner.
class Photocopy:
	extends MarginContainer

	const CopyPaper := preload("res://ui/paper_theme.gd")

	func _init() -> void:
		add_theme_constant_override("margin_left", 22)
		add_theme_constant_override("margin_right", 16)
		add_theme_constant_override("margin_top", 12)
		add_theme_constant_override("margin_bottom", 10)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), PaperLooks.COPIED, true)
		# The lid was not quite shut.
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(7, 0), Vector2(3, size.y), Vector2(0, size.y)]), CopyPaper.PAPER_DARK)
		draw_line(Vector2(0, 0.5), Vector2(size.x, 0.5), CopyPaper.PAPER_DARK, 1.0)
		var toner := RandomNumberGenerator.new()
		toner.seed = 1195
		# Toner specks, kept to the edges where they do not pass for full stops.
		for i: int in 14:
			var down: float = toner.randf_range(4.0, size.y - 4.0)
			var at := Vector2(toner.randf_range(5.0, 11.0) if i % 2 == 0 else size.x - toner.randf_range(3.0, 7.0), down)
			var speck: float = toner.randf_range(1.0, 2.4)
			draw_rect(Rect2(at, Vector2(speck, speck)), CopyPaper.PAPER_DARK, true)
