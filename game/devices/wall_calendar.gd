class_name WallCalendar
extends Node3D
## The calendar from the tyre workshop. The model has a blank page. This prints the month
## on it: the days, the week numbers, the red days, and the next month small underneath.
## The words and numbers are meshes in calendar_type.glb, joined to one mesh per colour.
##
## Call show_month(year, month) when the day changes. The scene starts at January 2008.

const TYPE_SCENE := "res://assets/models/calendar_type.glb"
const COLUMN_LEFT := -0.078
const COLUMN_STEP := 0.0318
const WEEK_X := -0.116
const FIRST_ROW := -0.0850
const ROW_STEP := 0.0300
const ROW_STEP_SIX := 0.0252     ## some months touch six weeks
const SMALL_LEFT := -0.004
const SMALL_STEP := 0.0185
const SMALL_TOP := -0.2400
const LAST_YEAR := 2020          ## as far as the type goes

enum Ink { DARK, RED, FAINT }

@export var year: int = 2008
@export var month: int = 1
## Another firm's calendar has its own words in the corner, and not the tyre workshop's.
@export var own_words: bool = false

var today: int = 0
var _type: Node3D
var _page: MeshInstance3D
var _inks: Array[Material] = []
var _tools: Array[SurfaceTool] = []
var _used: Array[bool] = [false, false, false]


func _ready() -> void:
	show_month(year, month)


## Turn to a month, 1 to 12. Does nothing when it already hangs there.
## `for_day` is today: the days before it are crossed out, the way they are on its page. 0 for a calendar that nobody crosses.
func show_month(for_year: int, for_month: int, for_day: int = 0) -> void:
	if _page != null and for_year == year and for_month == month and for_day == today:
		return
	today = for_day
	year = clampi(for_year, 2008, LAST_YEAR)
	month = clampi(for_month, 1, 12)
	if _page == null:
		var marker: Node3D = find_child("Page", true, false) as Node3D
		_type = (load(TYPE_SCENE) as PackedScene).instantiate() as Node3D
		var scraps: MeshInstance3D = _mesh_of("CalendarType")
		for i: int in scraps.mesh.get_surface_count():
			_inks.append(scraps.mesh.surface_get_material(i))
		_page = MeshInstance3D.new()
		_page.name = "Print"
		_page.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(_page)
	_print()



func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_type):
		_type.free()


func _print() -> void:
	_tools.clear()
	_used = [false, false, false]
	for i: int in 3:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools.append(tool)
	_put("Month_%d" % month, -0.120, -0.0330)
	_put("Year_%d" % year, 0.120, -0.0330)

	var red: Dictionary[int, PackedStringArray] = holidays(year, month)
	var first: int = weekday(year, month, 1)
	var days: int = GameDate.days_in_month(year, month)
	var rows: int = ceili(float(first + days) / 7.0)
	var step: float = ROW_STEP if rows < 6 else ROW_STEP_SIX
	for day: int in range(1, days + 1):
		var slot: int = first + day - 1
		var column: int = slot % 7
		var x: float = COLUMN_LEFT + COLUMN_STEP * float(column)
		var y: float = FIRST_ROW - step * float(floori(float(slot) / 7.0))
		_put("Day_%d" % day, x, y, Ink.RED if column == 6 or red.has(day) else Ink.DARK)
		if red.has(day):
			# Two feasts can fall on one day: in 2008 the first of May was Ascension Day too.
			var names: PackedStringArray = red[day]
			for i: int in names.size():
				var under: float = 0.0100 if names.size() == 1 else 0.0090 + 0.0034 * float(i)
				_put("Holiday_" + names[i], x - (0.002 if column == 6 else 0.0), y - under, Ink.RED)
	for row: int in rows:
		var y: float = FIRST_ROW - step * float(row)
		_put("Week_%d" % week_of(year, month, clampi(row * 7 - first + 1, 1, days)), WEEK_X, y - 0.002)
		_put("Line", 0.0, y - step * 0.467, Ink.FAINT)

	# The next month, small, and what the workshop wants its customers to remember.
	var next_month: int = month % 12 + 1
	var next_year: int = year if month < 12 else year + 1
	_put("Next_%d" % next_month, -0.120, -0.2415)
	var season: String = _season()
	if not own_words:
		_put("Season_%s_1" % season, -0.120, -0.2560)
		_put("Season_%s_2" % season, -0.120, -0.2640)
	var next_first: int = weekday(next_year, next_month, 1)
	var next_days: int = GameDate.days_in_month(next_year, next_month)
	var small_step: float = 0.0112 if next_first + next_days <= 35 else 0.0098
	var next_red: Dictionary[int, PackedStringArray] = holidays(next_year, next_month)
	for day: int in range(1, next_days + 1):
		var slot: int = next_first + day - 1
		_put("Small_%d" % day, SMALL_LEFT + SMALL_STEP * float(slot % 7), SMALL_TOP - small_step * float(floori(float(slot) / 7.0)),
				Ink.RED if slot % 7 == 6 or next_red.has(day) else Ink.DARK)

	var mesh := ArrayMesh.new()
	_cross_out(mesh, first, step)
	for i: int in 3:
		if _used[i]:
			_tools[i].commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, _inks[i])
	_page.mesh = mesh


## The same pen as on its page (calendar_sheet.gd): most days get one stroke, some of them two.
func _cross_out(mesh: ArrayMesh, first: int, step: float) -> void:
	if today < 2:
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for day: int in range(1, today):
		var slot: int = first + day - 1
		var middle := Vector2(COLUMN_LEFT + COLUMN_STEP * float(slot % 7), FIRST_ROW - step * float(floori(float(slot) / 7.0)))
		var pen := RandomNumberGenerator.new()
		pen.seed = hash((year * 100 + month) * 100 + day)
		var half := Vector2(COLUMN_STEP, step) * 0.36
		var off: Callable = func() -> Vector2: return Vector2(pen.randf_range(-0.0018, 0.0018), pen.randf_range(-0.0014, 0.0014))
		var bend: Vector2 = off.call()
		_stroke(tool, middle + Vector2(-half.x, half.y) + off.call(), middle + bend, middle + Vector2(half.x, -half.y) + off.call())
		if pen.randf() < 0.3:
			_stroke(tool, middle + half + off.call(), middle - bend, middle - half + off.call())
	tool.commit(mesh)
	var pencil := StandardMaterial3D.new()
	pencil.albedo_color = Color("3f3b33")
	pencil.roughness = 0.8
	pencil.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(mesh.get_surface_count() - 1, pencil)


func _stroke(tool: SurfaceTool, from: Vector2, by: Vector2, to: Vector2) -> void:
	for piece: Array in [[from, by], [by, to]]:
		var a: Vector2 = piece[0]
		var b: Vector2 = piece[1]
		var side: Vector2 = (b - a).normalized().orthogonal() * 0.00045
		for point: Vector2 in [a + side, b + side, b - side, a + side, b - side, a - side]:
			tool.set_normal(Vector3.BACK)
			tool.add_vertex(Vector3(point.x, point.y, 0.0004))


func _mesh_of(piece: String) -> MeshInstance3D:
	if _type.name == piece:
		return _type as MeshInstance3D
	return _type.find_child(piece, true, false) as MeshInstance3D


func _put(piece: String, x: float, y: float, ink: Ink = Ink.DARK) -> void:
	var from: MeshInstance3D = _mesh_of(piece)
	if from == null:
		push_error("The calendar has no type for " + piece)
		return
	_tools[ink].append_from(from.mesh, 0, Transform3D(Basis.IDENTITY, Vector3(x, y, 0)))
	_used[ink] = true


func _season() -> String:
	match month:
		1, 2, 3:
			return "Winter"
		4, 5:
			return "Spring"
		6, 7, 8:
			return "Summer"
		12:
			return "December"
		_:
			return "Autumn"


## 0 for Monday to 6 for Sunday.
static func weekday(in_year: int, in_month: int, day: int) -> int:
	var unix: int = Time.get_unix_time_from_datetime_dict({"year": in_year, "month": in_month, "day": day, "hour": 0, "minute": 0, "second": 0})
	return posmod(floori(float(unix) / 86400.0) + 3, 7)  # 1 January 1970 was a Thursday


## The week number as Sweden counts: week 1 is the one with the first Thursday of the year.
static func week_of(in_year: int, in_month: int, day: int) -> int:
	var in_the_year: int = day
	for earlier: int in range(1, in_month):
		in_the_year += GameDate.days_in_month(in_year, earlier)
	var week: int = floori(float(in_the_year - weekday(in_year, in_month, day) + 9) / 7.0)
	if week < 1:
		return week_of(in_year - 1, 12, 31)
	if week == 53 and weekday(in_year, 12, 31) < 3:
		return 1
	return week


## The red days that are not just Sundays: {day: [names]}. Names as in calendar_type.glb.
static func holidays(in_year: int, in_month: int) -> Dictionary[int, PackedStringArray]:
	var out: Dictionary[int, PackedStringArray] = {}
	var fixed: Array[Array] = [[1, 1, "Nyarsdagen"], [1, 6, "Trettondedagen"], [5, 1, "Forstamaj"], [6, 6, "Nationaldagen"],
			[12, 25, "Juldagen"], [12, 26, "Annandagjul"]]
	# Saturdays that move inside a week: Midsummer Day and All Saints' Day.
	for entry: Array in [[6, 20, "Midsommar"], [10, 31, "Allahelgon"]]:
		var day: int = int(entry[1]) + posmod(5 - weekday(in_year, int(entry[0]), int(entry[1])), 7)
		var last: int = GameDate.days_in_month(in_year, int(entry[0]))
		fixed.append([int(entry[0]) + (1 if day > last else 0), day - last if day > last else day, entry[2]])
	var easter: Array[int] = easter_of(in_year)
	for entry: Array in [[-2, "Langfredagen"], [0, "Paskdagen"], [1, "Annandagpask"], [39, "Himmelsfard"], [49, "Pingstdagen"]]:
		var on_month: int = easter[0]
		var day: int = easter[1] + int(entry[0])
		if day < 1:
			on_month -= 1
			day += GameDate.days_in_month(in_year, on_month)
		while day > GameDate.days_in_month(in_year, on_month):
			day -= GameDate.days_in_month(in_year, on_month)
			on_month += 1
		fixed.append([on_month, day, entry[1]])
	for entry: Array in fixed:
		if int(entry[0]) == in_month:
			var names: PackedStringArray = out.get(int(entry[1]), PackedStringArray())
			names.append(str(entry[2]))
			out[int(entry[1])] = names
	return out


## Easter Sunday as [month, day], by the Gregorian rule.
static func easter_of(in_year: int) -> Array[int]:
	var a: int = in_year % 19
	var b: int = floori(in_year / 100.0)
	var c: int = in_year % 100
	var d: int = floori(b / 4.0)
	var e: int = b % 4
	var g: int = floori((8 * b + 13) / 25.0)
	var h: int = (19 * a + b - d - g + 15) % 30
	var i: int = floori(c / 4.0)
	var k: int = c % 4
	var l: int = (32 + 2 * e + 2 * i - h - k) % 7
	var m: int = floori((a + 11 * h + 22 * l) / 451.0)
	var n: int = h + l - 7 * m + 114
	return [floori(n / 31.0), n % 31 + 1]
