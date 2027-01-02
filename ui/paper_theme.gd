class_name PaperTheme
extends RefCounted
## The one shared look for everything that is not a computer screen: paper and tape.
## Colours, type and control styles come from docs/ART_DIRECTION.md. Panels are opaque
## paper with a 1-pixel dark edge and square corners. Nothing is blurred or see-through.
##
## Sizes are written for a 1080-pixel-high canvas. The project stretches the canvas, so
## the same numbers hold at 4K. Code that draws into an unstretched viewport uses
## font_px() to get the size for that viewport's height.

# Colours named in the art direction.
const PAPER := Color("efe8d6")
const MARKER_BLACK := Color("1b1a18")
const FAULT_RED := Color("d9412b")
const LINK_GREEN := Color("4fe06a")
const ACTIVITY_AMBER := Color("f2a93b")
const TAPE := Color("d8c79a")
const SNOW_DUSK := Color("27405c")
# Shades of the same paper and ink, for fields, strips and quiet text.
const PAPER_LIGHT := Color("f7f2e4")
const PAPER_SHADE := Color("e3dac4")
const PAPER_DARK := Color("d2c8ae")
const PENCIL := Color("3f3b33")
const TICK_GREEN := Color("2f5b3c")
const SHADOW := Color(0.06, 0.07, 0.08, 0.55)

const BASE_HEIGHT := 1080.0
const SIZE_SMALL := 17
const SIZE_BODY := 20
const SIZE_HEADING := 22
const SIZE_TITLE := 30
const SIZE_MONO := 20
const SIZE_HAND := 30
const SIZE_HAND_SMALL := 22
const SMALLEST_READABLE := 12
## More room between two handwritten words, in pixels.
const HAND_SPACE := 4

static var _theme: Theme
static var _ui_font: SystemFont
static var _mono_font: SystemFont
static var _hand_font: FontVariation
static var _typewriter_font: FontVariation


## Interface type: the screen type of 2008.
static func ui_font() -> SystemFont:
	if _ui_font == null:
		_ui_font = SystemFont.new()
		# Verdana first: its strokes are heavier than Tahoma's, which went thin on paper.
		_ui_font.font_names = PackedStringArray(["Verdana", "Tahoma"])
		_ui_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_ui_font.hinting = TextServer.HINTING_NORMAL
	return _ui_font


## Console type, for commands and addresses.
static func mono_font() -> SystemFont:
	if _mono_font == null:
		_mono_font = SystemFont.new()
		_mono_font.font_names = PackedStringArray(["Lucida Console", "Consolas"])
		# Without this a space is narrower than a letter, and columns drift apart.
		_mono_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_mono_font.keep_rounding_remainders = false
	return _mono_font


## What an electric typewriter with a tired ribbon leaves on paper.
static func typewriter_font() -> FontVariation:
	if _typewriter_font == null:
		var machine := SystemFont.new()
		machine.font_names = PackedStringArray(["Courier New", "Courier"])
		_typewriter_font = FontVariation.new()
		_typewriter_font.base_font = machine
		_typewriter_font.variation_embolden = 0.45
	return _typewriter_font


## Handwriting.
static func hand_font() -> FontVariation:
	if _hand_font == null:
		_hand_font = spaced_hand(false, HAND_SPACE)
	return _hand_font


## The handwriting with room between the words. Its own space is so narrow that "Tallnet R5"
## reads as one word. `room` is in pixels at the size it is written in.
static func spaced_hand(mipmaps: bool, room: int) -> FontVariation:
	var pen := SystemFont.new()
	pen.font_names = PackedStringArray(["Ink Free", "Segoe Print"])
	pen.generate_mipmaps = mipmaps
	var font := FontVariation.new()
	font.base_font = pen
	font.spacing_space = room
	return font


## How much bigger than the 1080p design a viewport of this height is.
static func scale_for_height(viewport_height: float) -> float:
	return clampf(viewport_height / BASE_HEIGHT, 0.75, 4.0)


## A design font size turned into pixels for a viewport of this height.
static func font_px(base_size: int, viewport_height: float) -> int:
	return maxi(SMALLEST_READABLE, roundi(float(base_size) * scale_for_height(viewport_height)))


## A design length (stroke, margin) turned into pixels for a viewport of this height.
static func length_px(base_length: float, viewport_height: float) -> float:
	return maxf(1.0, base_length * scale_for_height(viewport_height))


## Money the way it is written here: "8 000 kr". The gaps are no-break spaces, so a sum is
## never split over two lines.
static func kr(amount: int) -> String:
	return number(amount) + "\u00a0kr"


## A whole number with a gap between the thousands: "12 495".
static func number(amount: int) -> String:
	var digits: String = str(absi(amount))
	var grouped: String = ""
	while digits.length() > 3:
		grouped = "\u00a0" + digits.right(3) + grouped
		digits = digits.left(digits.length() - 3)
	return ("-" if amount < 0 else "") + digits + grouped


## `text` with every {key} replaced by the value of that key.
static func fill(text: String, values: Dictionary) -> String:
	var filled: String = text
	for key: Variant in values:
		filled = filled.replace("{%s}" % str(key), str(values[key]))
	return filled


## An opaque, square-cornered box. `borders` is left, top, right, bottom in pixels.
static func flat(fill: Color, edge: Color, borders: Vector4i, margin_x: float = 0.0, margin_y: float = 0.0,
		draw_fill: bool = true) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.draw_center = draw_fill
	box.border_color = edge
	box.border_width_left = borders.x
	box.border_width_top = borders.y
	box.border_width_right = borders.z
	box.border_width_bottom = borders.w
	box.set_corner_radius_all(0)
	box.anti_aliasing = false
	box.content_margin_left = margin_x
	box.content_margin_right = margin_x
	box.content_margin_top = margin_y
	box.content_margin_bottom = margin_y
	return box


## The theme. Put it on the top control of a paper interface.
static func make() -> Theme:
	if _theme != null:
		return _theme
	var theme := Theme.new()
	theme.default_font = ui_font()
	theme.default_font_size = SIZE_BODY

	# Text.
	theme.set_color("font_color", "Label", MARKER_BLACK)
	theme.set_constant("line_spacing", "Label", 4)
	_label_variation(theme, "Small", ui_font(), SIZE_SMALL, PENCIL)
	_label_variation(theme, "Heading", ui_font(), SIZE_HEADING, MARKER_BLACK)
	_label_variation(theme, "Title", ui_font(), SIZE_TITLE, MARKER_BLACK)
	_label_variation(theme, "Mono", mono_font(), SIZE_MONO, MARKER_BLACK)
	_label_variation(theme, "Problem", ui_font(), SIZE_BODY, FAULT_RED)
	_label_variation(theme, "Hand", hand_font(), SIZE_HAND, MARKER_BLACK)
	_label_variation(theme, "HandSmall", hand_font(), SIZE_HAND_SMALL, PENCIL)
	theme.set_color("default_color", "RichTextLabel", MARKER_BLACK)

	# Buttons: stamped paper labels. The bottom and right edges are heavier, and a
	# pressed button sits down into the page.
	var one := Vector4i(1, 1, 1, 1)
	theme.set_stylebox("normal", "Button", _raised(PAPER_SHADE, MARKER_BLACK))
	theme.set_stylebox("hover", "Button", _raised(PAPER_LIGHT, MARKER_BLACK))
	theme.set_stylebox("pressed", "Button", _sunk(PAPER_DARK, MARKER_BLACK))
	theme.set_stylebox("disabled", "Button", _raised(PAPER, PENCIL))
	theme.set_stylebox("focus", "Button", flat(PAPER, MARKER_BLACK, Vector4i(2, 2, 2, 2), 0.0, 0.0, false))
	for colour_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		theme.set_color(colour_name, "Button", MARKER_BLACK)
	theme.set_color("font_disabled_color", "Button", PENCIL)
	theme.set_constant("h_separation", "Button", 8)
	# A button with a marker icon drawn at its left edge.
	theme.set_type_variation("IconButton", "Button")
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var with_room: StyleBoxFlat = theme.get_stylebox(state, "Button").duplicate() as StyleBoxFlat
		with_room.content_margin_left = 42.0
		theme.set_stylebox(state, "IconButton", with_room)

	# Fields: a lighter patch of paper with a heavier line under it, like a form.
	theme.set_stylebox("normal", "LineEdit", flat(PAPER_LIGHT, MARKER_BLACK, Vector4i(1, 1, 1, 2), 8.0, 5.0))
	theme.set_stylebox("focus", "LineEdit", flat(PAPER_LIGHT, MARKER_BLACK, Vector4i(2, 2, 2, 3), 7.0, 4.0, false))
	theme.set_stylebox("read_only", "LineEdit", flat(PAPER_SHADE, PENCIL, Vector4i(1, 1, 1, 2), 8.0, 5.0))
	theme.set_color("font_color", "LineEdit", MARKER_BLACK)
	theme.set_color("font_selected_color", "LineEdit", PAPER)
	theme.set_color("selection_color", "LineEdit", SNOW_DUSK)
	theme.set_color("caret_color", "LineEdit", MARKER_BLACK)
	theme.set_color("font_placeholder_color", "LineEdit", PENCIL)
	theme.set_color("font_uneditable_color", "LineEdit", PENCIL)
	theme.set_font("font", "LineEdit", mono_font())
	theme.set_font_size("font_size", "LineEdit", SIZE_MONO)

	# A field with a list: written in like a form, and the list is a slip of the same paper with the line under the mouse in shade.
	theme.set_stylebox("normal", "OptionButton", flat(PAPER_LIGHT, MARKER_BLACK, Vector4i(1, 1, 1, 2), 8.0, 5.0))
	theme.set_stylebox("hover", "OptionButton", flat(PAPER, MARKER_BLACK, Vector4i(1, 1, 1, 2), 8.0, 5.0))
	theme.set_stylebox("pressed", "OptionButton", flat(PAPER_SHADE, MARKER_BLACK, Vector4i(1, 1, 1, 2), 8.0, 5.0))
	theme.set_stylebox("disabled", "OptionButton", flat(PAPER_SHADE, PENCIL, Vector4i(1, 1, 1, 2), 8.0, 5.0))
	theme.set_stylebox("focus", "OptionButton", flat(PAPER, MARKER_BLACK, Vector4i(2, 2, 2, 3), 0.0, 0.0, false))
	theme.set_icon("arrow", "OptionButton", _down_texture(MARKER_BLACK))
	theme.set_constant("arrow_margin", "OptionButton", 12)
	theme.set_stylebox("panel", "PopupMenu", flat(PAPER_LIGHT, MARKER_BLACK, Vector4i(1, 1, 2, 3), 6.0, 6.0))
	theme.set_stylebox("hover", "PopupMenu", flat(PAPER_DARK, PAPER_DARK, Vector4i(0, 0, 0, 0)))
	theme.set_color("font_color", "PopupMenu", MARKER_BLACK)
	theme.set_color("font_hover_color", "PopupMenu", MARKER_BLACK)
	theme.set_color("font_disabled_color", "PopupMenu", PENCIL)
	theme.set_icon("radio_unchecked", "PopupMenu", _ring_texture(false, MARKER_BLACK))
	theme.set_icon("radio_checked", "PopupMenu", _ring_texture(true, MARKER_BLACK))
	theme.set_constant("v_separation", "PopupMenu", 10)
	theme.set_constant("h_separation", "PopupMenu", 10)
	theme.set_constant("item_start_padding", "PopupMenu", 6)
	theme.set_constant("item_end_padding", "PopupMenu", 6)

	# Sliders: a ruled line and a paper tab to drag.
	theme.set_stylebox("slider", "HSlider", flat(MARKER_BLACK, MARKER_BLACK, Vector4i(0, 0, 0, 0), 0.0, 1.5))
	theme.set_stylebox("grabber_area", "HSlider", flat(MARKER_BLACK, MARKER_BLACK, Vector4i(0, 0, 0, 0), 0.0, 1.5))
	theme.set_stylebox("grabber_area_highlight", "HSlider", flat(MARKER_BLACK, MARKER_BLACK, Vector4i(0, 0, 0, 0), 0.0, 1.5))
	theme.set_icon("grabber", "HSlider", _grabber_texture(PAPER_SHADE))
	theme.set_icon("grabber_highlight", "HSlider", _grabber_texture(PAPER_LIGHT))
	theme.set_icon("grabber_disabled", "HSlider", _grabber_texture(PAPER))
	theme.set_icon("tick", "HSlider", _tick_texture())

	# Check boxes: a drawn square, with a cross in it when on.
	theme.set_icon("unchecked", "CheckBox", _box_texture(false, MARKER_BLACK))
	theme.set_icon("checked", "CheckBox", _box_texture(true, MARKER_BLACK))
	theme.set_icon("unchecked_disabled", "CheckBox", _box_texture(false, PENCIL))
	theme.set_icon("checked_disabled", "CheckBox", _box_texture(true, PENCIL))
	# One of several: a drawn ring, filled in when it is the one chosen.
	theme.set_icon("radio_unchecked", "CheckBox", _ring_texture(false, MARKER_BLACK))
	theme.set_icon("radio_checked", "CheckBox", _ring_texture(true, MARKER_BLACK))
	theme.set_icon("radio_unchecked_disabled", "CheckBox", _ring_texture(false, PENCIL))
	theme.set_icon("radio_checked_disabled", "CheckBox", _ring_texture(true, PENCIL))
	var bare := StyleBoxEmpty.new()
	bare.content_margin_left = 2.0
	bare.content_margin_top = 4.0
	bare.content_margin_bottom = 4.0
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		theme.set_stylebox(state, "CheckBox", bare)
	theme.set_stylebox("focus", "CheckBox", flat(PAPER, MARKER_BLACK, Vector4i(0, 0, 0, 2), 0.0, 0.0, false))
	for colour_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		theme.set_color(colour_name, "CheckBox", MARKER_BLACK)
	theme.set_constant("h_separation", "CheckBox", 10)

	# Tabs: index tabs along the top of a card. The chosen one joins the page below.
	theme.set_stylebox("tab_selected", "TabBar", flat(PAPER_LIGHT, MARKER_BLACK, Vector4i(1, 3, 1, 0), 16.0, 7.0))
	theme.set_stylebox("tab_unselected", "TabBar", flat(PAPER_DARK, MARKER_BLACK, Vector4i(1, 1, 1, 1), 16.0, 7.0))
	theme.set_stylebox("tab_hovered", "TabBar", flat(PAPER_SHADE, MARKER_BLACK, Vector4i(1, 1, 1, 1), 16.0, 7.0))
	theme.set_stylebox("tab_disabled", "TabBar", flat(PAPER, PENCIL, Vector4i(1, 1, 1, 1), 16.0, 7.0))
	theme.set_stylebox("tab_focus", "TabBar", flat(PAPER, MARKER_BLACK, Vector4i(2, 3, 2, 0), 0.0, 0.0, false))
	theme.set_color("font_selected_color", "TabBar", MARKER_BLACK)
	theme.set_color("font_unselected_color", "TabBar", PENCIL)
	theme.set_color("font_hovered_color", "TabBar", MARKER_BLACK)
	theme.set_color("font_disabled_color", "TabBar", PENCIL)
	theme.set_constant("h_separation", "TabBar", 0)

	# Panels, rules and scroll bars.
	theme.set_stylebox("panel", "PanelContainer", flat(PAPER, MARKER_BLACK, one, 12.0, 10.0))
	theme.set_stylebox("panel", "Panel", flat(PAPER, MARKER_BLACK, one))
	theme.set_type_variation("Strip", "PanelContainer")
	theme.set_stylebox("panel", "Strip", flat(PAPER_DARK, MARKER_BLACK, Vector4i(3, 0, 0, 0), 12.0, 7.0))
	theme.set_type_variation("Field", "PanelContainer")
	theme.set_stylebox("panel", "Field", flat(PAPER_LIGHT, MARKER_BLACK, one, 14.0, 12.0))
	var rule := StyleBoxLine.new()
	rule.color = MARKER_BLACK
	rule.thickness = 1
	theme.set_stylebox("separator", "HSeparator", rule)
	theme.set_constant("separation", "HSeparator", 12)
	theme.set_stylebox("scroll", "VScrollBar", flat(PAPER_SHADE, PENCIL, Vector4i(1, 0, 0, 0), 4.0, 0.0))
	theme.set_stylebox("grabber", "VScrollBar", flat(PENCIL, PENCIL, Vector4i(0, 0, 0, 0)))
	theme.set_stylebox("grabber_highlight", "VScrollBar", flat(MARKER_BLACK, MARKER_BLACK, Vector4i(0, 0, 0, 0)))
	theme.set_stylebox("grabber_pressed", "VScrollBar", flat(MARKER_BLACK, MARKER_BLACK, Vector4i(0, 0, 0, 0)))
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	_theme = theme
	return _theme


static func _label_variation(theme: Theme, variation: String, font: Font, font_size: int, colour: Color) -> void:
	theme.set_type_variation(variation, "Label")
	theme.set_font("font", variation, font)
	theme.set_font_size("font_size", variation, font_size)
	theme.set_color("font_color", variation, colour)


static func _raised(fill: Color, edge: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = flat(fill, edge, Vector4i(1, 1, 2, 3), 16.0, 7.0)
	box.content_margin_bottom = 9.0
	return box


static func _sunk(fill: Color, edge: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = flat(fill, edge, Vector4i(2, 3, 1, 1), 16.0, 7.0)
	box.content_margin_top = 9.0
	return box


static func _grabber_texture(fill: Color) -> ImageTexture:
	var image: Image = Image.create(14, 26, false, Image.FORMAT_RGBA8)
	image.fill(MARKER_BLACK)
	image.fill_rect(Rect2i(1, 1, 11, 23), fill)
	image.fill_rect(Rect2i(6, 6, 1, 13), MARKER_BLACK)
	return ImageTexture.create_from_image(image)


## The tip that says there is a list under it.
static func _down_texture(ink: Color) -> ImageTexture:
	var image: Image = Image.create(18, 12, false, Image.FORMAT_RGBA8)
	image.fill(Color(ink, 0.0))
	for i: int in 9:
		for thick: int in 3:
			for x: int in [i, 17 - i]:
				image.set_pixel(x, i + thick, ink)
	return ImageTexture.create_from_image(image)


static func _tick_texture() -> ImageTexture:
	var image: Image = Image.create(1, 6, false, Image.FORMAT_RGBA8)
	image.fill(PENCIL)
	return ImageTexture.create_from_image(image)


static func _ring_texture(chosen: bool, ink: Color) -> ImageTexture:
	var side: int = 22
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	image.fill(Color(PAPER_LIGHT, 0.0))
	var middle := Vector2(float(side - 1) / 2.0, float(side - 1) / 2.0)
	for y: int in side:
		for x: int in side:
			var far: float = Vector2(float(x), float(y)).distance_to(middle)
			if far <= 10.6 and far >= 8.4:
				image.set_pixel(x, y, ink)
			elif far < 8.4:
				image.set_pixel(x, y, ink if chosen and far <= 4.6 else PAPER_LIGHT)
	return ImageTexture.create_from_image(image)


static func _box_texture(crossed: bool, ink: Color) -> ImageTexture:
	var side: int = 22
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	image.fill(PAPER_LIGHT)
	for i: int in side:
		for t: int in 2:
			image.set_pixel(i, t, ink)
			image.set_pixel(i, side - 1 - t, ink)
			image.set_pixel(t, i, ink)
			image.set_pixel(side - 1 - t, i, ink)
	if crossed:
		for i: int in range(5, side - 5):
			for t: int in 2:
				image.set_pixel(i, mini(i + t, side - 1), ink)
				image.set_pixel(side - 1 - i, mini(i + t, side - 1), ink)
	return ImageTexture.create_from_image(image)
