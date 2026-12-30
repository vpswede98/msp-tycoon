extends Control
## A still picture for a screen nobody sits at, drawn once: see school_room.gd. What the class is doing this
## morning, or trying to.

const SIZE := Vector2i(640, 480)
const DESK := Color("3f6f73")
const FRAME := Color("d6d2c8")
const DARK := Color("6f6b62")
const TITLE := Color("2f5fa3")
const PAGE := Color("f4f2ea")
const INK := Color("22211e")
const LINK := Color("28479a")

var page: String = "desktop"
var _font: Font
var _bold: Font


func _init() -> void:
	size = Vector2(SIZE)
	var plain := SystemFont.new()
	plain.font_names = PackedStringArray(["Tahoma", "Verdana", "Arial"])
	_font = plain
	var heavy := SystemFont.new()
	heavy.font_names = plain.font_names
	heavy.font_weight = 700
	_bold = heavy


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DESK)
	if page == "login":
		_login()
		return
	_icons()
	draw_rect(Rect2(0, 452, 640, 28), FRAME)
	draw_rect(Rect2(4, 456, 66, 20), DARK, false, 1.0)
	_say(Vector2(14, 471), "Start", 14, _bold)
	_say(Vector2(590, 471), "10:12", 13)
	match page:
		"words": _words()
		"web": _web()
		"none": _no_page()


func _say(at: Vector2, text: String, big: int, font: Font = null, colour: Color = INK) -> void:
	draw_string(font if font != null else _font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, colour)


func _icons() -> void:
	var y: float = 18.0
	for text: String in ["Dator", "Min mapp", "Skriva", "Papper"]:
		draw_rect(Rect2(26, y, 30, 24), Color("d9cfa4"))
		draw_rect(Rect2(26, y, 30, 24), INK, false, 1.0)
		_say(Vector2(18, y + 40), text, 12, null, Color("eceadf"))
		y += 62.0


func _window(at: Rect2, title: String) -> Rect2:
	draw_rect(at.grow(3), FRAME)
	draw_rect(at.grow(3), DARK, false, 1.0)
	draw_rect(Rect2(at.position, Vector2(at.size.x, 22)), TITLE)
	_say(at.position + Vector2(8, 16), title, 13, _bold, Color("f4f2ea"))
	draw_rect(Rect2(at.end.x - 19, at.position.y + 3, 16, 16), FRAME)
	_say(Vector2(at.end.x - 15, at.position.y + 15), "x", 12, _bold)
	return Rect2(at.position + Vector2(0, 22), at.size - Vector2(0, 22))


func _words() -> void:
	var inside: Rect2 = _window(Rect2(92, 14, 530, 424), "Torne älv - Skriva")
	draw_rect(inside, Color("8f8c84"))
	var sheet := Rect2(inside.position + Vector2(48, 16), Vector2(430, 386))
	draw_rect(sheet, PAGE)
	_say(sheet.position + Vector2(36, 48), "Torne älv", 26, _bold)
	var y: float = 82.0
	for line: String in ["Torne älv är en älv. Den är 52 mil lång. Den börjar", "i Torneträsk och den slutar i havet. I älven finns", "det fisk. Min morfar har fiskat där en gång men då", "fick han ingen."]:
		_say(sheet.position + Vector2(36, y), line, 15)
		y += 22.0
	draw_rect(Rect2(sheet.position + Vector2(142, y - 36), Vector2(1.5, 17)), INK)


func _web() -> void:
	var inside: Rect2 = _window(Rect2(76, 8, 550, 436), "Floder i Europa")
	draw_rect(Rect2(inside.position, Vector2(inside.size.x, 28)), FRAME)
	draw_rect(Rect2(inside.position + Vector2(70, 5), Vector2(440, 18)), PAGE)
	_say(inside.position + Vector2(8, 19), "Bakåt", 12)
	var body := Rect2(inside.position + Vector2(0, 28), inside.size - Vector2(0, 28))
	draw_rect(body, PAGE)
	_say(body.position + Vector2(18, 36), "Donau", 25, _bold)
	draw_rect(Rect2(body.position + Vector2(330, 18), Vector2(196, 132)), Color("8fa3a0"))
	draw_colored_polygon(PackedVector2Array([body.position + Vector2(330, 110), body.position + Vector2(390, 84), body.position + Vector2(450, 104), body.position + Vector2(526, 78), body.position + Vector2(526, 150), body.position + Vector2(330, 150)]), Color("5e7350"))
	draw_colored_polygon(PackedVector2Array([body.position + Vector2(396, 150), body.position + Vector2(430, 112), body.position + Vector2(444, 112), body.position + Vector2(470, 150)]), Color("a9bcc4"))
	var y: float = 66.0
	for line: String in ["Donau är Europas näst längsta", "flod. Den rinner upp i Tyskland", "och mynnar i Svarta havet.", "Fyra huvudstäder ligger vid den."]:
		_say(body.position + Vector2(18, y), line, 15)
		y += 21.0
	y += 26.0
	for line: String in ["Wien", "Bratislava", "Budapest", "Belgrad"]:
		_say(body.position + Vector2(30, y), line, 15, null, LINK)
		draw_line(body.position + Vector2(30, y + 2), body.position + Vector2(30 + _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, y + 2), LINK, 1.0)
		y += 24.0


func _no_page() -> void:
	var inside: Rect2 = _window(Rect2(76, 8, 550, 436), "Sidan kan inte visas")
	draw_rect(Rect2(inside.position, Vector2(inside.size.x, 28)), FRAME)
	draw_rect(Rect2(inside.position + Vector2(70, 5), Vector2(440, 18)), PAGE)
	var body := Rect2(inside.position + Vector2(0, 28), inside.size - Vector2(0, 28))
	draw_rect(body, PAGE)
	_say(body.position + Vector2(36, 60), "Sidan kan inte visas", 24, _bold)
	draw_line(body.position + Vector2(36, 76), body.position + Vector2(500, 76), DARK, 1.0)
	_say(body.position + Vector2(36, 108), "Datorn har ingen kontakt med nätet.", 16)


func _login() -> void:
	var box := Rect2(150, 130, 340, 200)
	var inside: Rect2 = _window(box, "Fallåsskolan")
	draw_rect(inside, FRAME)
	_say(inside.position + Vector2(24, 44), "Namn", 15)
	_say(inside.position + Vector2(24, 84), "Lösenord", 15)
	for y: float in [26.0, 66.0]:
		draw_rect(Rect2(inside.position + Vector2(120, y), Vector2(190, 26)), PAGE)
		draw_rect(Rect2(inside.position + Vector2(120, y), Vector2(190, 26)), DARK, false, 1.0)
	_say(inside.position + Vector2(126, 45), "7b", 15)
	draw_rect(Rect2(inside.position + Vector2(210, 122), Vector2(100, 28)), Color("c5c1b6"))
	draw_rect(Rect2(inside.position + Vector2(210, 122), Vector2(100, 28)), DARK, false, 1.0)
	_say(inside.position + Vector2(230, 141), "Logga in", 14)
