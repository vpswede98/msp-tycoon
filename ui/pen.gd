class_name Pen
extends RefCounted
## Lines and writing the way a hand makes them: a straight line that is nearly straight, words
## that do not all stand on the same level. The same seed always gives the same line, so nothing
## shimmers when a paper is drawn again.

const Paper := preload("res://ui/paper_theme.gd")

const INK_BLACK := Color("24221f")
const INK_BLUE := Color("2b437c")
const GRAPHITE := Color("4b4945")
const RED_PEN := Color("a8301f")

static var _hands: Dictionary[String, Font] = {}


## Whose handwriting: "player" writes as the font does, "birgitta" small, upright and evenly
## spaced, "malin" leaning and close together, "pen" as the player with a ballpoint that leaves more ink than the pencil. "dragan" and
## "marita" are those who wrote about the note.
static func hand(whose: String = "player") -> Font:
	if _hands.has(whose):
		return _hands[whose]
	var font: Font = Paper.hand_font()
	if whose != "player":
		var varied := FontVariation.new()
		varied.base_font = Paper.hand_font()
		if whose == "birgitta":
			varied.variation_transform = Transform2D(Vector2(0.94, 0.0), Vector2(-0.10, 1.0), Vector2.ZERO)
			varied.spacing_glyph = 1
			varied.variation_embolden = 0.35
		elif whose == "malin":
			varied.variation_transform = Transform2D(Vector2(0.97, 0.0), Vector2(0.16, 1.0), Vector2.ZERO)
			varied.variation_embolden = 0.5
		elif whose == "dragan":     # learnt with other letters first, and careful with these
			varied.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.17, 1.0), Vector2.ZERO)
			varied.spacing_glyph = 2
			varied.variation_embolden = 0.30
		elif whose == "marita":     # in a hurry, and forward
			varied.variation_transform = Transform2D(Vector2(1.05, 0.0), Vector2(0.20, 0.94), Vector2.ZERO)
			varied.spacing_glyph = -1
			varied.variation_embolden = 0.55
		else:
			varied.variation_embolden = 0.42
		font = varied
	_hands[whose] = font
	return font


static func width_of(text: String, font_size: int, whose: String = "player") -> float:
	var wide: float = 0.0
	var space: float = _word_width(" ", font_size, whose)
	for word: String in text.split(" "):
		wide += _word_width(word, font_size, whose) + space
	return wide - space


static func _word_width(word: String, font_size: int, whose: String) -> float:
	return hand(whose).get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## The text broken into lines no wider than `wide`. A word that is too long by itself is cut.
static func broken(text: String, font_size: int, wide: float, whose: String = "player") -> PackedStringArray:
	var out := PackedStringArray()
	var line: String = ""
	for word: String in text.split(" ", false):
		while width_of(word, font_size, whose) > wide and word.length() > 1:
			var fits: int = word.length() - 1
			while fits > 1 and width_of(word.left(fits), font_size, whose) > wide:
				fits -= 1
			if line != "":
				out.append(line)
				line = ""
			out.append(word.left(fits))
			word = word.substr(fits)
		var longer: String = word if line == "" else line + " " + word
		if width_of(longer, font_size, whose) > wide and line != "":
			out.append(line)
			line = word
		else:
			line = longer
	if line != "":
		out.append(line)
	return out


## One line of writing. `at` is the left end of the line it stands on.
static func write(on: CanvasItem, at: Vector2, text: String, font_size: int, ink: Color, whose: String = "player", lift: float = 1.0) -> void:
	var font: Font = hand(whose)
	var x: float = at.x
	var space: float = _word_width(" ", font_size, whose)
	var place: int = 0
	for word: String in text.split(" "):
		var off: float = sin(float(hash(word) % 97) + float(place) * 1.7) * lift
		on.draw_string(font, Vector2(x, at.y + off), word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
		x += _word_width(word, font_size, whose) + space
		place += 1


## The points of a hand-drawn line through `points`.
static func shaky(points: PackedVector2Array, line_seed: int, shake: float = 1.1) -> PackedVector2Array:
	if points.size() < 2:
		return points
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed
	var out := PackedVector2Array([points[0]])
	for i: int in range(1, points.size()):
		var from: Vector2 = points[i - 1]
		var to: Vector2 = points[i]
		var far: float = from.distance_to(to)
		if far < 0.5:
			continue
		var aside: Vector2 = (to - from).orthogonal() / far
		var steps: int = maxi(1, roundi(far / 24.0))
		# A long stroke bends a little as a whole, and trembles a little on the way.
		var bow: float = rng.randf_range(-1.0, 1.0) * minf(far * 0.008, 2.4) * shake
		for s: int in range(1, steps + 1):
			var t: float = float(s) / float(steps)
			var off: float = bow * sin(t * PI) + (rng.randf_range(-0.5, 0.5) * shake if s < steps else 0.0)
			out.append(from.lerp(to, t) + aside * off)
	return out


## The points of a stroke that goes through all of `points` without a corner, and wavers a little.
static func curve(points: PackedVector2Array, line_seed: int, shake: float = 1.1) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed
	var phase: float = rng.randf_range(0.0, TAU)
	var out := PackedVector2Array()
	var walked: float = 0.0
	for i: int in points.size() - 1:
		var before: Vector2 = points[maxi(i - 1, 0)]
		var after: Vector2 = points[mini(i + 2, points.size() - 1)]
		var steps: int = maxi(2, roundi(points[i].distance_to(points[i + 1]) / 9.0))
		for s: int in steps + (1 if i == points.size() - 2 else 0):
			var t: float = float(s) / float(steps)
			var at: Vector2 = points[i].cubic_interpolate(points[i + 1], before, after, t)
			if not out.is_empty():
				walked += at.distance_to(out[-1])
			var aside: Vector2 = (points[i + 1] - points[i]).orthogonal().normalized()
			out.append(at + aside * shake * (0.7 * sin(walked * 0.043 + phase) + 0.4 * sin(walked * 0.13 + phase * 2.0)))
	return out


static func line(on: CanvasItem, points: PackedVector2Array, ink: Color, width: float, line_seed: int, shake: float = 1.1) -> void:
	var drawn: PackedVector2Array = shaky(points, line_seed, shake)
	if drawn.size() < 2:
		return
	on.draw_polyline(drawn, ink, width, true)
	on.draw_circle(drawn[0], width * 0.5, ink)
	on.draw_circle(drawn[drawn.size() - 1], width * 0.5, ink)


## A box in four strokes that do not quite meet.
static func box(on: CanvasItem, rect: Rect2, ink: Color, width: float, line_seed: int) -> void:
	var a: Vector2 = rect.position
	var c: Vector2 = rect.end
	var b := Vector2(c.x, a.y)
	var d := Vector2(a.x, c.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed
	var side: int = 0
	for pair: Array in [[a, b], [b, c], [c, d], [d, a]]:
		var from: Vector2 = pair[0]
		var to: Vector2 = pair[1]
		var along: Vector2 = (to - from).normalized()
		line(on, PackedVector2Array([from - along * rng.randf_range(0.0, 2.5), to + along * rng.randf_range(0.0, 4.0)]), ink, width, line_seed + side * 31, 0.9)
		side += 1


## A ring drawn in one go: it goes a little past where it began.
static func ring(on: CanvasItem, rect: Rect2, ink: Color, width: float, line_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed
	var lean: float = rng.randf_range(-0.06, 0.06)
	var points := PackedVector2Array()
	for i: int in 41:
		var angle: float = -2.2 + (TAU + 0.45) * float(i) / 40.0
		var out: float = 1.0 + 0.05 * float(i) / 40.0
		points.append(rect.get_center() + (Vector2(cos(angle) * rect.size.x, sin(angle) * rect.size.y) * 0.5 * out).rotated(lean))
	on.draw_polyline(points, ink, width, true)


## One stroke through a word that is not so any more.
static func strike(on: CanvasItem, rect: Rect2, ink: Color, width: float, line_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed
	var y: float = rect.position.y + rect.size.y * 0.55
	line(on, PackedVector2Array([Vector2(rect.position.x - 5.0, y + rng.randf_range(0.0, 3.0)), Vector2(rect.end.x + 6.0, y - rng.randf_range(2.0, 6.0))]), ink, width, line_seed, 1.0)


static func cross(on: CanvasItem, middle: Vector2, half: float, ink: Color, width: float, line_seed: int) -> void:
	line(on, PackedVector2Array([middle + Vector2(-half, -half * 0.9), middle + Vector2(half * 1.05, half)]), ink, width, line_seed)
	line(on, PackedVector2Array([middle + Vector2(half * 0.95, -half), middle + Vector2(-half, half * 0.85)]), ink, width, line_seed + 7)


static func tick(on: CanvasItem, at: Vector2, side: float, ink: Color, width: float) -> void:
	on.draw_polyline(PackedVector2Array([at + Vector2(0.10, 0.52) * side, at + Vector2(0.22, 0.66) * side, at + Vector2(0.37, 0.86) * side,
			at + Vector2(0.58, 0.46) * side, at + Vector2(0.94, 0.04) * side]), ink, width, true)


## The points of an edge that has been torn, from `from` to `to`.
static func torn(from: Vector2, to: Vector2, depth: float, line_seed: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed
	var far: float = from.distance_to(to)
	var along: Vector2 = (to - from) / far
	var out := PackedVector2Array([from])
	var at: float = rng.randf_range(5.0, 18.0)
	while at < far - 6.0:
		out.append(from + along * at + along.orthogonal() * rng.randf_range(-depth, depth))
		at += rng.randf_range(6.0, 26.0)
	out.append(to)
	return out
