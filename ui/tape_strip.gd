class_name TapeStrip
extends Control
## The end of the tape measure as it is read: the last part of it before the mouth of the reel, with a figure at every decimetre. The figure stands to the left of the
## line it belongs to, so that the last one is whole where the tape goes into the reel. Measures are in millimetres of the real tape.

const Paper := preload("res://ui/paper_theme.gd")
const MM := 9.0
const LONG := 340.0
const HIGH := 19.0
const INK := Color("1f1d1b")
const RED := Color("a62f22")
const CLOTH := Color("e9e2ca")

## What it says at its right end, in metres.
var metres: float = 0.0


func _init(its_metres: float) -> void:
	metres = its_metres
	size = Vector2(LONG, HIGH) * MM
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), CLOTH)
	# The weave, and the brown that hands leave.
	var luck := RandomNumberGenerator.new()
	luck.seed = 58
	for i: int in 170:
		draw_rect(Rect2(luck.randf() * size.x, luck.randf() * size.y, luck.randf_range(8, 60), 1.0), Color(0.36, 0.30, 0.18, 0.10))
	for edge: float in [0.0, HIGH - 0.7]:
		draw_rect(Rect2(0, edge * MM, size.x, 0.7 * MM), Color(0.55, 0.47, 0.30, 0.35))
	var end: int = roundi(metres * 100.0)          # centimetres
	var font: Font = Paper.ui_font()
	for i: int in int(LONG / 10.0) + 1:
		var cm: int = end - i
		if cm < 0:
			break
		var x: float = LONG - float(i) * 10.0
		var tall: float = HIGH if cm % 10 == 0 else 6.5 if cm % 5 == 0 else 4.0
		var is_metre: bool = cm % 100 == 0
		draw_rect(Rect2((x - 0.9) * MM, 0, (0.9 if cm % 10 == 0 else 0.5) * MM, tall * MM), RED if is_metre else INK)
		if i > 0:
			draw_rect(Rect2((x + 4.8) * MM, 0, 0.35 * MM, 2.6 * MM), INK)
		if cm % 10 == 0 and cm > 0:
			var px: int = roundi(15.5 * MM)
			var text: String = "%d m" % (floori(cm / 100.0)) if is_metre else "%.1f" % (cm / 100.0)
			var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(font, Vector2((x - 3.0) * MM - wide, 16.6 * MM), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, RED if is_metre else INK)
