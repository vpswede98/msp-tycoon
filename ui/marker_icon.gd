class_name MarkerIcon
extends Control
## One icon from the hand-drawn set: marker line, one colour, a little uneven on purpose.
## The stroke is 2 pixels at 1080p for a 24-pixel icon and grows with the icon.
##
## Icons: note, close, tick, cross, dash, arrow, cable, pin, scissors, phone, letter, and for the sheet in network mode hand, pen, ring, undo,
## redo, table, pages.

const Paper := preload("res://ui/paper_theme.gd")
const NAMES: PackedStringArray = ["note", "close", "tick", "cross", "dash", "arrow", "cable", "pin",
		"scissors", "phone", "letter",
		"hand", "pen", "ring", "undo", "redo", "table", "pages"]

var icon: String = "note":
	set(value):
		icon = value
		queue_redraw()
var colour: Color = Paper.MARKER_BLACK:
	set(value):
		colour = value
		queue_redraw()
## Stroke width in pixels. 0 picks it from the icon's size.
var stroke: float = 0.0:
	set(value):
		stroke = value
		queue_redraw()


func _init(icon_name: String = "note", ink: Color = Paper.MARKER_BLACK, side: float = 24.0) -> void:
	icon = icon_name
	colour = ink
	custom_minimum_size = Vector2(side, side)
	size = Vector2(side, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func has_icon(icon_name: String) -> bool:
	return NAMES.has(icon_name)


## The strokes of an icon as lists of points in a 0 to 1 square, y down.
static func strokes_for(icon_name: String) -> Array[PackedVector2Array]:
	var strokes: Array[PackedVector2Array] = []
	match icon_name:
		"note":
			strokes.append(PackedVector2Array([Vector2(0.20, 0.10), Vector2(0.64, 0.09), Vector2(0.82, 0.28),
					Vector2(0.80, 0.91), Vector2(0.19, 0.90), Vector2(0.20, 0.10)]))
			strokes.append(PackedVector2Array([Vector2(0.64, 0.09), Vector2(0.63, 0.30), Vector2(0.82, 0.28)]))
			strokes.append(PackedVector2Array([Vector2(0.32, 0.50), Vector2(0.68, 0.49)]))
			strokes.append(PackedVector2Array([Vector2(0.32, 0.68), Vector2(0.59, 0.69)]))
		"close":
			strokes.append(PackedVector2Array([Vector2(0.12, 0.13), Vector2(0.88, 0.11), Vector2(0.89, 0.88),
					Vector2(0.11, 0.89), Vector2(0.12, 0.13)]))
			strokes.append(PackedVector2Array([Vector2(0.31, 0.30), Vector2(0.70, 0.71)]))
			strokes.append(PackedVector2Array([Vector2(0.71, 0.29), Vector2(0.30, 0.70)]))
		"tick":
			strokes.append(PackedVector2Array([Vector2(0.14, 0.54), Vector2(0.39, 0.83), Vector2(0.88, 0.16)]))
		"cross":
			strokes.append(PackedVector2Array([Vector2(0.16, 0.15), Vector2(0.52, 0.52), Vector2(0.85, 0.87)]))
			strokes.append(PackedVector2Array([Vector2(0.86, 0.17), Vector2(0.49, 0.50), Vector2(0.14, 0.84)]))
		"dash":
			strokes.append(PackedVector2Array([Vector2(0.18, 0.50), Vector2(0.52, 0.53), Vector2(0.82, 0.51)]))
		"arrow":
			strokes.append(PackedVector2Array([Vector2(0.12, 0.51), Vector2(0.50, 0.49), Vector2(0.86, 0.50)]))
			strokes.append(PackedVector2Array([Vector2(0.60, 0.25), Vector2(0.88, 0.50), Vector2(0.62, 0.76)]))
		"cable":
			strokes.append(PackedVector2Array([Vector2(0.23, 0.24), Vector2(0.44, 0.26), Vector2(0.56, 0.40),
					Vector2(0.45, 0.58), Vector2(0.56, 0.74), Vector2(0.77, 0.76)]))
			strokes.append(PackedVector2Array([Vector2(0.06, 0.14), Vector2(0.23, 0.15), Vector2(0.23, 0.34),
					Vector2(0.06, 0.33), Vector2(0.06, 0.14)]))
			strokes.append(PackedVector2Array([Vector2(0.77, 0.66), Vector2(0.94, 0.67), Vector2(0.94, 0.86),
					Vector2(0.77, 0.85), Vector2(0.77, 0.66)]))
		"pin":
			var head := PackedVector2Array()
			for i: int in 13:
				var angle: float = TAU * float(i) / 12.0
				head.append(Vector2(0.50 + 0.21 * cos(angle), 0.31 + 0.20 * sin(angle)))
			strokes.append(head)
			strokes.append(PackedVector2Array([Vector2(0.35, 0.46), Vector2(0.50, 0.93), Vector2(0.65, 0.45)]))
		"scissors":
			strokes.append(_ring(Vector2(0.22, 0.27), 0.13))
			strokes.append(_ring(Vector2(0.23, 0.74), 0.13))
			strokes.append(PackedVector2Array([Vector2(0.33, 0.34), Vector2(0.60, 0.52), Vector2(0.93, 0.76)]))
			strokes.append(PackedVector2Array([Vector2(0.34, 0.67), Vector2(0.61, 0.49), Vector2(0.92, 0.24)]))
		"phone":
			# A handset lying on its back.
			strokes.append(PackedVector2Array([Vector2(0.10, 0.38), Vector2(0.14, 0.24), Vector2(0.33, 0.20),
					Vector2(0.38, 0.36), Vector2(0.62, 0.37), Vector2(0.68, 0.20), Vector2(0.87, 0.25),
					Vector2(0.90, 0.39)]))
			strokes.append(PackedVector2Array([Vector2(0.30, 0.52), Vector2(0.23, 0.82), Vector2(0.78, 0.83),
					Vector2(0.70, 0.51), Vector2(0.30, 0.52)]))
			strokes.append(PackedVector2Array([Vector2(0.43, 0.67), Vector2(0.57, 0.67)]))
		"letter":
			strokes.append(PackedVector2Array([Vector2(0.09, 0.24), Vector2(0.91, 0.22), Vector2(0.92, 0.79),
					Vector2(0.10, 0.80), Vector2(0.09, 0.24)]))
			strokes.append(PackedVector2Array([Vector2(0.09, 0.24), Vector2(0.50, 0.56), Vector2(0.91, 0.22)]))
		"hand":
			strokes.append(PackedVector2Array([Vector2(0.24, 0.10), Vector2(0.25, 0.76), Vector2(0.42, 0.61), Vector2(0.55, 0.90),
					Vector2(0.67, 0.84), Vector2(0.54, 0.57), Vector2(0.77, 0.56), Vector2(0.24, 0.10)]))
		"pen":
			strokes.append(PackedVector2Array([Vector2(0.13, 0.88), Vector2(0.19, 0.66), Vector2(0.71, 0.12), Vector2(0.88, 0.29),
					Vector2(0.35, 0.82), Vector2(0.13, 0.88)]))
			strokes.append(PackedVector2Array([Vector2(0.60, 0.24), Vector2(0.77, 0.41)]))
		"ring":
			strokes.append(PackedVector2Array([Vector2(0.30, 0.16), Vector2(0.72, 0.14), Vector2(0.90, 0.38), Vector2(0.87, 0.72),
					Vector2(0.64, 0.88), Vector2(0.26, 0.86), Vector2(0.09, 0.62), Vector2(0.12, 0.30), Vector2(0.38, 0.11)]))
		"undo":
			strokes.append(PackedVector2Array([Vector2(0.30, 0.16), Vector2(0.11, 0.36), Vector2(0.33, 0.54)]))
			strokes.append(PackedVector2Array([Vector2(0.11, 0.36), Vector2(0.58, 0.34), Vector2(0.84, 0.48), Vector2(0.83, 0.72), Vector2(0.62, 0.86), Vector2(0.34, 0.85)]))
		"redo":
			strokes.append(PackedVector2Array([Vector2(0.70, 0.16), Vector2(0.89, 0.36), Vector2(0.67, 0.54)]))
			strokes.append(PackedVector2Array([Vector2(0.89, 0.36), Vector2(0.42, 0.34), Vector2(0.16, 0.48), Vector2(0.17, 0.72), Vector2(0.38, 0.86), Vector2(0.66, 0.85)]))
		"table":
			strokes.append(PackedVector2Array([Vector2(0.10, 0.14), Vector2(0.90, 0.12), Vector2(0.91, 0.87), Vector2(0.11, 0.88), Vector2(0.10, 0.14)]))
			strokes.append(PackedVector2Array([Vector2(0.10, 0.37), Vector2(0.90, 0.36)]))
			strokes.append(PackedVector2Array([Vector2(0.11, 0.62), Vector2(0.91, 0.61)]))
			strokes.append(PackedVector2Array([Vector2(0.37, 0.13), Vector2(0.38, 0.88)]))
		"pages":
			strokes.append(PackedVector2Array([Vector2(0.12, 0.26), Vector2(0.66, 0.25), Vector2(0.67, 0.90), Vector2(0.13, 0.91), Vector2(0.12, 0.26)]))
			strokes.append(PackedVector2Array([Vector2(0.31, 0.24), Vector2(0.31, 0.10), Vector2(0.87, 0.09), Vector2(0.88, 0.74), Vector2(0.68, 0.75)]))
	return strokes


static func _ring(middle: Vector2, radius: float) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i: int in 11:
		var angle: float = TAU * float(i) / 10.0
		ring.append(middle + Vector2(cos(angle), sin(angle) * 0.94) * radius)
	return ring


func _draw() -> void:
	var name_to_draw: String = icon
	if not has_icon(name_to_draw):
		push_warning("MarkerIcon: there is no icon called '%s'. Drawing a dash." % icon)
		name_to_draw = "dash"
	var side: float = minf(size.x, size.y)
	var origin: Vector2 = (size - Vector2(side, side)) / 2.0
	var width: float = stroke if stroke > 0.0 else maxf(2.0, side / 12.0)
	# The same icon always wobbles the same way, so it does not shimmer when redrawn.
	var wobble := RandomNumberGenerator.new()
	wobble.seed = hash(name_to_draw)
	for points: PackedVector2Array in strokes_for(name_to_draw):
		var line := PackedVector2Array()
		for point: Vector2 in points:
			var shake := Vector2(wobble.randf_range(-0.018, 0.018), wobble.randf_range(-0.018, 0.018))
			line.append(origin + (point + shake) * side)
		draw_polyline(line, colour, width, true)
		draw_circle(line[0], width * 0.5, colour)
		draw_circle(line[line.size() - 1], width * 0.5, colour)
