class_name PencilMark
extends RefCounted
## One thing on a drawing that is drawn in one go: strokes and words, in the order the hand makes them. It can be shown half
## done, and it can say where the point of the pencil is then.

const Pen := preload("res://ui/pen.gd")

const SPEED := 1150.0            ## of the point over the paper, pixels a second
const LEAST := 0.045             ## for the shortest stroke
const LETTER := 0.034
const HAND := "pen"
const GRAPHITE := Color("33312d")

var key: String = ""
## {"points", "wide", "ink", "dashed"} or {"text", "at", "size", "ink"}, one after the other.
var parts: Array[Dictionary] = []
var coloured: bool = false        ## drawn with the coloured pencil: a suggestion
var _seconds: float = -1.0


func _init(its_key: String = "") -> void:
	key = its_key


func stroke(points: PackedVector2Array, wide: float, line_seed: int, ink: Color = GRAPHITE, shake: float = 0.9, dashed: bool = false) -> void:
	parts.append({"points": Pen.shaky(points, line_seed, shake), "wide": wide, "ink": ink, "dashed": dashed})
	_seconds = -1.0


## A stroke whose points are the hand's own already.
func raw(points: PackedVector2Array, wide: float, ink: Color = GRAPHITE) -> void:
	parts.append({"points": points, "wide": wide, "ink": ink, "dashed": false})
	_seconds = -1.0


## A box in four strokes that do not quite meet.
func box(rect: Rect2, wide: float, line_seed: int, ink: Color = GRAPHITE, dashed: bool = false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i: int in 4:
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % 4]
		var along: Vector2 = (to - from).normalized()
		stroke(PackedVector2Array([from - along * rng.randf_range(0.0, 2.5), to + along * rng.randf_range(0.0, 4.0)]), wide, line_seed + i * 31, ink, 0.9, dashed)


func ring(middle: Vector2, half: Vector2, wide: float, line_seed: int, ink: Color = GRAPHITE, over: float = 0.45) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed
	var lean: float = rng.randf_range(-0.09, 0.09)
	var starts: float = -2.2 + rng.randf_range(-0.4, 0.4)
	var points := PackedVector2Array()
	for i: int in 37:
		var t: float = float(i) / 36.0
		var angle: float = starts + (TAU + over) * t
		var out: float = 0.97 + 0.07 * t
		points.append(middle + (Vector2(cos(angle), sin(angle)) * half * out).rotated(lean))
	raw(points, wide, ink)


func words(text: String, at: Vector2, size: int, ink: Color = GRAPHITE) -> void:
	parts.append({"text": text, "at": at, "size": size, "ink": ink})
	_seconds = -1.0


## How long the hand takes for all of it.
func seconds() -> float:
	if _seconds < 0.0:
		_seconds = 0.0
		for part: Dictionary in parts:
			_seconds += _time_of(part)
	return _seconds


static func _time_of(part: Dictionary) -> float:
	if part.has("text"):
		return maxf(0.08, LETTER * str(part["text"]).length())
	return maxf(LEAST, _length(part["points"] as PackedVector2Array) / SPEED)


static func _length(points: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in range(1, points.size()):
		sum += points[i].distance_to(points[i - 1])
	return sum


## True when the hand writes at this time, and does not draw.
func is_writing(time: float) -> bool:
	for part: Dictionary in parts:
		time -= _time_of(part)
		if time < 0.0:
			return part.has("text")
	return false


## Draw what is there after `time` seconds. Returns where the point of the pencil is.
func draw_on(canvas: CanvasItem, time: float = INF, strength: float = 1.0) -> Vector2:
	var tip := Vector2.INF
	for part: Dictionary in parts:
		if time <= 0.0:
			break
		var takes: float = _time_of(part)
		tip = _draw_part(canvas, part, minf(time / takes, 1.0), strength)
		time -= takes
	return tip


func _draw_part(canvas: CanvasItem, part: Dictionary, share: float, strength: float) -> Vector2:
	var ink: Color = part["ink"]
	ink.a *= strength
	if part.has("text"):
		return _write(canvas, part, share, ink)
	var points: PackedVector2Array = part["points"] if share >= 1.0 else _cut(part["points"] as PackedVector2Array, share)
	var wide: float = part["wide"]
	if points.size() < 2:
		return points[0] if points.size() == 1 else Vector2.INF
	if bool(part["dashed"]):
		_dashes(canvas, points, ink, wide)
	else:
		canvas.draw_polyline(points, ink, wide, true)
		# The hand goes over most lines a little, not all the way and not in the same place.
		if points.size() > 4 and wide > 1.7:
			var over := PackedVector2Array()
			@warning_ignore("integer_division")
			for i: int in range(points.size() / 7, points.size() - points.size() / 5):
				over.append(points[i] + Vector2(0.7, 0.55))
			if over.size() > 1:
				canvas.draw_polyline(over, Color(ink, ink.a * 0.55), wide * 0.6, true)
	return points[-1]


static func _dashes(canvas: CanvasItem, points: PackedVector2Array, ink: Color, wide: float) -> void:
	var along: float = 0.0
	var dash := PackedVector2Array()
	for i: int in points.size() - 1:
		var from: Vector2 = points[i]
		var far: float = from.distance_to(points[i + 1])
		var steps: int = maxi(1, ceili(far / 4.0))
		for s: int in steps:
			var at: Vector2 = from.lerp(points[i + 1], float(s) / float(steps))
			if fmod(along, 25.0) < 16.0:
				dash.append(at)
			elif dash.size() > 1:
				canvas.draw_polyline(dash, ink, wide, true)
				dash = PackedVector2Array()
			else:
				dash.clear()
			along += far / float(steps)
	if dash.size() > 1:
		canvas.draw_polyline(dash, ink, wide, true)


static func _cut(points: PackedVector2Array, share: float) -> PackedVector2Array:
	var left: float = _length(points) * share
	var out := PackedVector2Array([points[0]])
	for i: int in range(1, points.size()):
		var far: float = points[i].distance_to(points[i - 1])
		if far >= left:
			out.append(points[i - 1].lerp(points[i], left / maxf(far, 0.001)))
			break
		out.append(points[i])
		left -= far
	return out


## Words as Pen.write() puts them, up to the letter the hand has come to.
static func _write(canvas: CanvasItem, part: Dictionary, share: float, ink: Color) -> Vector2:
	var text: String = part["text"]
	var size: int = part["size"]
	var at: Vector2 = part["at"]
	var shown: int = text.length() if share >= 1.0 else int(ceilf(share * float(text.length())))
	if shown >= text.length():
		Pen.write(canvas, at, text, size, ink, HAND, 0.8)
		return at + Vector2(Pen.width_of(text, size, HAND), -4.0)
	var cut: String = text.left(shown)
	# The word that is being written stands on the level it will have when it is done.
	var place: int = cut.count(" ")
	var x: float = at.x
	var all: PackedStringArray = text.split(" ")
	var now: PackedStringArray = cut.split(" ")
	for i: int in place + 1:
		var off: float = sin(float(hash(all[i]) % 97) + float(i) * 1.7) * 0.8
		canvas.draw_string(Pen.hand(HAND), Vector2(x, at.y + off), now[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
		x += Pen.width_of(all[i] if i < place else now[i], size, HAND) + (Pen.width_of(" ", size, HAND) if i < place else 0.0)
	return Vector2(x, at.y - 4.0 - 7.0 * absf(sin(share * 40.0)))


## Where its words stand.
func written() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for part: Dictionary in parts:
		if part.has("text"):
			var size: float = float(part["size"])
			out.append(Rect2((part["at"] as Vector2) - Vector2(0, size * 0.72), Vector2(Pen.width_of(str(part["text"]), int(part["size"]), HAND), size * 0.94)))
	return out


## All of it in small pieces, so that a long line does not count as the whole field it goes across.
func pieces() -> Array[Rect2]:
	var out: Array[Rect2] = written()
	for part: Dictionary in parts:
		if part.has("points"):
			out.append_array(pieces_of(part["points"] as PackedVector2Array))
	return out


static func pieces_of(points: PackedVector2Array) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var last: Vector2 = Vector2.INF
	for i: int in points.size() - 1:
		var steps: int = maxi(1, ceili(points[i].distance_to(points[i + 1]) / 20.0))
		for s: int in steps + 1:
			var at: Vector2 = points[i].lerp(points[i + 1], float(s) / float(steps))
			if last == Vector2.INF or at.distance_to(last) >= 16.0 or (i == points.size() - 2 and s == steps):
				out.append(Rect2(at - Vector2(9, 9), Vector2(18, 18)))
				last = at
	return out


## Everything it covers.
func bounds() -> Rect2:
	var out := Rect2()
	var first: bool = true
	for part: Dictionary in parts:
		var its: Rect2
		if part.has("text"):
			var size: float = float(part["size"])
			its = Rect2((part["at"] as Vector2) - Vector2(0, size * 0.78), Vector2(Pen.width_of(str(part["text"]), int(part["size"]), HAND), size))
		else:
			var points: PackedVector2Array = part["points"]
			its = Rect2(points[0], Vector2.ZERO)
			for point: Vector2 in points:
				its = its.expand(point)
		out = its if first else out.merge(its)
		first = false
	return out
