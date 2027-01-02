class_name BenchTop
extends Control
## The workbench under the sheet, seen from above, with the arm lamp over its left half. Beech boards, glued side by side, and what years of
## screwdrivers have done to them.

const BEECH := Color("a87b4a")
const DARK := Color("6d4a28")
const BOARD := 118.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BEECH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1973
	var y: float = -40.0
	while y < size.y:
		var high: float = BOARD + rng.randf_range(-22.0, 26.0)
		draw_rect(Rect2(0, y, size.x, high), Color(DARK, rng.randf_range(0.02, 0.17)))
		for grain: int in 13:
			var at: float = y + rng.randf() * high
			var line := PackedVector2Array()
			var bend: float = rng.randf_range(1.0, 5.0)
			var phase: float = rng.randf() * TAU
			for i: int in 13:
				line.append(Vector2(size.x * float(i) / 12.0, at + sin(phase + float(i) * 0.6) * bend))
			draw_polyline(line, Color(DARK, rng.randf_range(0.05, 0.20)), rng.randf_range(0.8, 2.2), true)
		y += high
		draw_rect(Rect2(0, y - 1.0, size.x, 1.5), Color(DARK, 0.55))
	for scratch: int in 24:
		var from := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		draw_line(from, from + Vector2.from_angle(rng.randf_range(-0.9, 0.5)) * rng.randf_range(14, 90), Color("d9b58a", 0.35), 1.0, true)


## The light of the lamp on everything that lies there: warm in its middle, and the cold of the garage at the edges.
class Lamp:
	extends TextureRect

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var colours := Gradient.new()
		colours.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
		colours.colors = PackedColorArray([Color(1.0, 0.80, 0.50, 0.10), Color(0.62, 0.45, 0.28, 0.05), Color(0.10, 0.17, 0.25, 0.44)])
		var light := GradientTexture2D.new()
		light.gradient = colours
		light.fill = GradientTexture2D.FILL_RADIAL
		light.fill_from = Vector2(0.42, 0.38)
		light.fill_to = Vector2(1.12, 1.02)
		light.width = 256
		light.height = 256
		texture = light
		stretch_mode = TextureRect.STRETCH_SCALE
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
