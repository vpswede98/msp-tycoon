class_name AdvertSheet
extends "res://ui/sheets/sheet.gd"
## A page torn out of the local paper: small ads in narrow columns, and a ring in pen
## round the one that matters, a used server. The ad is answered by phone: ringing up buys
## nothing, only saying yes to Birgit does. After that a line in pen says when it comes.
##
## The sheet only asks. The ads and the other words come from data/advert.json.

signal buy_requested
## Something is heard in the phone.
signal sounded(sound: String, volume_db: float)

const Dates := preload("res://ui/sheets/calendar_sheet.gd")

const PAGE_WIDTH := 880.0
const PAGE_LEFT := 34.0
const COLUMN_TOP := 78.0
## Room for the longest answer and everything there is to say, so the page never jumps.
const CALL_HEIGHT := 284.0
const COLUMN_GAP := 26.0
## Left, middle, right. The office had paid for the wide one.
const COLUMN_WIDTHS: PackedFloat32Array = [226.0, 318.0, 214.0]
const COLUMN_ADS: Array = [["shovel", "freezer"], ["server"], ["sled", "choir"]]
const NEWS_INK := Color("2b2a27")

static var _news_font: SystemFont
static var _news_bold: SystemFont

var _words: Dictionary = {}
var _page: NewsPage
var _pen: Label
var _private: Label
var _account: Label
var _status: Label
var _phone: Button
var _call: PhoneCall
var _is_bought: bool = false
var _shown_state: String = ""


func _init() -> void:
	super()
	sheet_size = Vector2(PAGE_WIDTH + 60.0, 400)
	content.add_theme_constant_override("separation", 6)
	_page = NewsPage.new()
	content.add_child(_page)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	content.add_child(foot)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(lines)
	_pen = make_text("", "Hand")
	_pen.add_theme_font_size_override("font_size", 28)
	lines.add_child(_pen)
	_private = make_text("", "Small")
	lines.add_child(_private)
	_account = make_text("", "HandSmall")
	_account.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	lines.add_child(_account)
	_status = make_text("", "Small")
	lines.add_child(_status)
	_phone = make_button("", "phone")
	_phone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_phone.pressed.connect(_on_phone)
	foot.add_child(_phone)

	_call = PhoneCall.new()
	_call.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_call.custom_minimum_size.y = CALL_HEIGHT
	_call.sounded.connect(func(sound: String, volume_db: float) -> void: sounded.emit(sound, volume_db))
	_call.said.connect(func(id: String) -> void:
		if id == "yes":
			buy_requested.emit())
	_call.ended.connect(_on_call_over)
	foot.add_child(_call)
	foot.move_child(_call, 0)


func _on_phone() -> void:
	if is_double_click():
		return
	if _call.is_on():
		_call.hang_up()
		return
	_say("", false)
	_call.start(_words.get("call", {}) as Dictionary)
	_show_foot()


func _on_call_over() -> void:
	_show_foot()
	if is_open and _phone.visible and _phone.is_inside_tree():
		_phone.grab_focus()


## During a call the foot of the page belongs to it.
func _show_foot() -> void:
	var calling: bool = _call.is_on()
	_pen.get_parent_control().visible = not calling
	_phone.text = _word("hang_up" if calling else "phone", {})
	_phone.visible = calling or not _is_bought
	_phone.size_flags_vertical = Control.SIZE_SHRINK_END if calling else Control.SIZE_SHRINK_CENTER
	refit()
	_settle()


## Whoever puts the page away has hung up.
func close_sheet() -> void:
	_call.hang_up()
	super()


## Show the page for the firm as it is now and open the sheet. `advert` is the parsed
## data/advert.json, `firm` the host's "firm". Call it again when the firm has changed.
func show_advert(advert: Dictionary, firm: Dictionary) -> void:
	_words = advert.get("words", {}) as Dictionary
	set_title(_word("title", {}))
	_fill_page(advert)

	var order: Dictionary = {}
	for entry: Variant in firm.get("orders", []) as Array:
		if str((entry as Dictionary).get("item", "")) == str(advert.get("item", "t140")):
			order = entry as Dictionary
	var state: String = str(order.get("state", ""))
	var pen: String = ""
	if state != "":
		var comes: String = str(Dates.date_of(int(order.get("arrive_day", int(firm.get("day", 0)) + 1)), firm)["text"])
		pen = _word("ordered" if state == "ordered" else "arrived", {"date": comes})
	_set_line(_pen, pen)
	_set_line(_private, _word("ringing_is_free", {}) if state == "" else "")
	var loan: int = int(firm.get("loan", 0))
	_set_line(_account, _word("account_owed" if loan > 0 else "account", {"money": Paper.kr(int(firm.get("money", 0))), "loan": Paper.kr(loan)}) if state in ["", "ordered"] else "")
	_is_bought = state != ""
	var price: int = int(((advert.get("ads", {}) as Dictionary).get("server", {}) as Dictionary).get("price", 0))
	_call.values = {"price": Paper.kr(price), "arrives": _arrives(order, firm)}
	_first_focus = _phone if state == "" else null
	if _call.is_on():
		return  # the answer is being given, and the rest is shown when it is over
	_show_foot()
	if state != _shown_state or not is_open:
		_say("", false)
	_shown_state = state
	refit()
	open_sheet()
	_settle()


## When it comes, the way it is said: "tomorrow", or "on Monday 18 February".
func _arrives(order: Dictionary, firm: Dictionary) -> String:
	var tomorrow: int = int(firm.get("day", 0)) + 1
	var day: int = int(order.get("arrive_day", tomorrow))
	return "tomorrow" if day <= tomorrow else "on " + str(Dates.date_of(day, firm)["text"])


## The host's answer to the call: {"ok", "code", "text", "field"}.
func show_result(reply: Dictionary) -> void:
	if not bool(reply.get("ok", false)):
		_call.hang_up()
	_say(str(reply.get("text", "")), not bool(reply.get("ok", false)))
	refit()
	_settle()


func _fill_page(advert: Dictionary) -> void:
	for child: Node in _page.columns.get_children():
		_page.columns.remove_child(child)
		child.queue_free()
	var top: Array = [[str(advert.get("paper", "")), HORIZONTAL_ALIGNMENT_LEFT, 19, true],
			[str(advert.get("section", "")), HORIZONTAL_ALIGNMENT_CENTER, 24, true],
			[str(advert.get("folio", "")), HORIZONTAL_ALIGNMENT_RIGHT, 19, false]]
	for part: Array in top:
		var label: Label = _print(str(part[0]), int(part[2]), bool(part[3]))
		label.position = Vector2(PAGE_LEFT, 26.0 if int(part[2]) == 24 else 31.0)
		label.size = Vector2(PAGE_WIDTH - PAGE_LEFT * 2.0, 30)
		label.horizontal_alignment = int(part[1]) as HorizontalAlignment
		_page.columns.add_child(label)

	var ads: Dictionary = advert.get("ads", {}) as Dictionary
	var x: float = PAGE_LEFT
	_page.rules.clear()
	_page.stacks.clear()
	for index: int in COLUMN_ADS.size():
		var width: float = COLUMN_WIDTHS[index]
		var column := VBoxContainer.new()
		column.position = Vector2(x, COLUMN_TOP)
		column.add_theme_constant_override("separation", 0)
		_page.columns.add_child(column)
		_page.stacks.append(column)
		for ad_id: Variant in COLUMN_ADS[index] as Array:
			if not ads.has(ad_id):
				continue
			var ad: Control = _make_ad(ads[ad_id] as Dictionary, width, str(ad_id) == "server")
			if str(ad_id) == "server":
				_page.ringed = ad
			if str(ad_id) == "choir":
				# The page was torn across this one, so it has no end.
				ad.get_child(ad.get_child_count() - 1).free()
			column.add_child(ad)
		x += width + COLUMN_GAP
		if index < COLUMN_ADS.size() - 1:
			_page.rules.append(x - COLUMN_GAP * 0.5)
	_page.queue_redraw()


func _make_ad(ad: Dictionary, width: float, big: bool) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = width
	box.add_theme_constant_override("separation", 3)
	var values: Dictionary = {"price": Paper.kr(int(ad.get("price", 0)))}
	box.add_child(_wrapped(str(ad.get("head", "")), 25 if big else 20, true, width))
	for line: Variant in ad.get("lines", []) as Array:
		box.add_child(_wrapped(Paper.fill(str(line), values), 19 if big else 17, false, width))
	if str(ad.get("sign", "")) != "":
		box.add_child(_wrapped(str(ad["sign"]), 19 if big else 17, false, width))
	var end: String = str(values["price"]) + ". " if ad.has("price") and not big else ""
	end += str(ad.get("phone", ""))
	if end != "":
		box.add_child(_wrapped(end, 20 if big else 17, true, width))
	box.add_child(AdRule.new())
	return box


func _wrapped(text: String, font_size: int, bold: bool, width: float) -> Label:
	var label: Label = _print(text, font_size, bold)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	# The width is known, so the height is right before the first frame.
	label.size.x = width
	return label


func _print(text: String, font_size: int, bold: bool) -> Label:
	if _news_font == null:
		# A newspaper is set in a book face. Nothing else on the bench is.
		_news_font = SystemFont.new()
		_news_font.font_names = PackedStringArray(["Georgia", "Times New Roman"])
		_news_bold = _news_font.duplicate() as SystemFont
		_news_bold.font_weight = 700
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _news_bold if bold else _news_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", NEWS_INK)
	label.add_theme_constant_override("line_spacing", 1)
	return label


func _settle() -> void:
	if not is_inside_tree():
		return
	for i: int in 3:
		await get_tree().process_frame
		if not is_open:
			return
		_page.fit()
		_layout()


func _say(text: String, problem: bool) -> void:
	_set_line(_status, text)
	_status.theme_type_variation = "Problem" if problem else "Small"


func _word(key: String, values: Dictionary) -> String:
	return Paper.fill(str(_words.get(key, "")), values)


func _set_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = text != ""


## The thin line under an ad.
class AdRule:
	extends Control

	func _init() -> void:
		custom_minimum_size.y = 19.0

	func _draw() -> void:
		draw_line(Vector2(0, 9.5), Vector2(size.x, 9.5), Color("77736a"), 1.0)


## The torn page. The last ad in the right column goes on under the tear.
class NewsPage:
	extends Control

	const NEWSPRINT := PaperLooks.PAPER
	const RagPaper := preload("res://ui/paper_theme.gd")

	var columns: Control
	var ringed: Control
	var rules: PackedFloat32Array = PackedFloat32Array()
	var stacks: Array[Control] = []
	var _over: Control

	func _init() -> void:
		custom_minimum_size = Vector2(880, 470)
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		columns = Control.new()
		columns.set_anchors_preset(Control.PRESET_FULL_RECT)
		columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(columns)
		_over = Control.new()
		_over.set_anchors_preset(Control.PRESET_FULL_RECT)
		_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_over.draw.connect(_draw_over)
		add_child(_over)

	## As long as the ringed ad needs, with the pen's ring and the tear under it.
	func fit() -> void:
		if ringed == null:
			return
		custom_minimum_size.y = ringed.get_parent_control().position.y + ringed.size.y + 34.0
		queue_redraw()
		_over.queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), NEWSPRINT, true)
		# Cheap paper: short grey fibres lying every way.
		var pulp := RandomNumberGenerator.new()
		pulp.seed = 14
		for i: int in 420:
			var at := Vector2(pulp.randf_range(6.0, size.x - 6.0), pulp.randf_range(8.0, size.y - 8.0))
			var lie: Vector2 = Vector2.from_angle(pulp.randf_range(0.0, PI)) * pulp.randf_range(2.0, 6.0)
			draw_line(at, at + lie, NEWSPRINT.darkened(0.07) if i % 3 != 0 else NEWSPRINT.lightened(0.3), 1.0, true)
		draw_line(Vector2(34, 66), Vector2(size.x - 34, 66), NEWS_INK, 3.0)
		draw_line(Vector2(34, 70.5), Vector2(size.x - 34, 70.5), NEWS_INK, 1.0)
		for x: float in rules:
			draw_line(Vector2(x, 82), Vector2(x, size.y), Color("77736a"), 1.0)
		# It was folded to fit through a letter box.
		draw_line(Vector2(size.x * 0.5 - 3.0, 0), Vector2(size.x * 0.5 + 2.0, size.y), NEWSPRINT.darkened(0.1), 2.0, true)
		draw_line(Vector2(size.x * 0.5 - 1.0, 0), Vector2(size.x * 0.5 + 4.0, size.y), NEWSPRINT.lightened(0.35), 1.0, true)

	func _draw_over() -> void:
		_tear()
		if ringed == null:
			return
		# Once round with a ballpoint, begun at the top left and past where it began. A hand
		# goes flat along the top, wide round the bottom and cuts the last corner.
		var spot := Rect2(ringed.get_parent_control().position + ringed.position, ringed.size)
		var corners: Array[Vector2] = [Vector2(0.20, -0.035), Vector2(0.62, -0.045), Vector2(0.98, -0.01), Vector2(1.075, 0.16), Vector2(1.06, 0.48),
				Vector2(1.085, 0.80), Vector2(0.95, 0.985), Vector2(0.58, 1.012), Vector2(0.18, 1.0), Vector2(-0.045, 0.90), Vector2(-0.085, 0.60),
				Vector2(-0.06, 0.24), Vector2(-0.035, 0.045), Vector2(0.10, -0.012), Vector2(0.34, -0.024), Vector2(0.49, -0.031)]
		var ring := Curve2D.new()
		for index: int in corners.size():
			var before: Vector2 = corners[maxi(index - 1, 0)]
			var after: Vector2 = corners[mini(index + 1, corners.size() - 1)]
			var pull: Vector2 = (after - before) * spot.size * 0.17
			ring.add_point(spot.position + corners[index] * spot.size, -pull, pull)
		_over.draw_polyline(ring.get_baked_points(), Color("2a4275"), 3.0, true)

	## The edges as a hand tears them: nearly straight along the fold, ragged across it.
	func _tear() -> void:
		var rip := RandomNumberGenerator.new()
		rip.seed = 1631
		var w: float = size.x
		var h: float = size.y
		_edge(rip, Vector2(0, 0), Vector2(w, 0), Vector2(0, -1), 6.0, 7.0)
		_edge(rip, Vector2(w, 0), Vector2(w, h), Vector2(1, 0), 4.0, 3.0)
		_edge(rip, Vector2(0, 0), Vector2(0, h), Vector2(-1, 0), 3.0, 2.0)
		# The bottom went its own way: just under the freezer, clear of the server, and then
		# up through the choir.
		var under := PackedVector2Array([Vector2(-4, h - 30.0), Vector2(w * 0.3, h - 8.0), Vector2(w * 0.66, h - 4.0), Vector2(w + 4.0, h - 60.0)])
		if stacks.size() == 3:
			under[0].y = minf(stacks[0].position.y + stacks[0].size.y + 30.0, h - 8.0)
			var cut: float = stacks[2].position.y + stacks[2].size.y - 6.0
			under[3].y = minf(cut - 26.0, h - 8.0)
			under.insert(3, Vector2(w * 0.78, minf(cut + 10.0, h - 6.0)))
		_rip_along(rip, under)

	func _rip_along(rip: RandomNumberGenerator, path: PackedVector2Array) -> void:
		var line := PackedVector2Array()
		for index: int in path.size() - 1:
			var steps: int = maxi(int(path[index].distance_to(path[index + 1]) / 11.0), 1)
			for i: int in steps:
				var t: float = (float(i) + rip.randf_range(0.0, 0.6)) / float(steps)
				line.append(path[index].lerp(path[index + 1], t) + Vector2(0, rip.randf_range(-4.5, 4.5) - 7.0 * sin(PI * t)))
		line.append(path[path.size() - 1])
		_cover(line, Vector2(0, 1), Vector2(size.x + 4.0, size.y + 40.0), Vector2(-4.0, size.y + 40.0))

	func _edge(rip: RandomNumberGenerator, from: Vector2, to: Vector2, out: Vector2, inward: float, rough: float) -> void:
		var line := PackedVector2Array()
		var steps: int = int(from.distance_to(to) / 13.0)
		var bow: float = rip.randf_range(0.0, TAU)
		for i: int in steps + 1:
			var t: float = clampf((float(i) + rip.randf_range(-0.35, 0.35)) / float(steps), 0.0, 1.0)
			line.append(from.lerp(to, t) - out * (inward + rough * 0.3 * (1.0 + sin(bow + t * 7.0)) + rip.randf_range(0.0, rough * 0.5)))
		_cover(line, out, to + out * 40.0, from + out * 40.0)

	## What lies outside a torn edge is the sheet the page is taped to.
	func _cover(line: PackedVector2Array, out: Vector2, far: Vector2, near: Vector2) -> void:
		var beyond: PackedVector2Array = line.duplicate()
		beyond.append(far)
		beyond.append(near)
		_over.draw_colored_polygon(beyond, RagPaper.PAPER)
		# Torn fibres are paler than the printed side.
		_over.draw_polyline(line, Color("f4f1e8"), 3.0, true)
		var shade := PackedVector2Array()
		for point: Vector2 in line:
			shade.append(point + out * 2.0)
		_over.draw_polyline(shade, RagPaper.PAPER_DARK, 1.5, true)
