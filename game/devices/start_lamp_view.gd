class_name StartLampView
extends Node3D
## The start lamp from the folkrace track: four pairs of a red glass over a green one, a strip of tape under each pair, and
## a box with relays on its back. It shows what it is told and decides nothing. Where it is: OfficeRoom.set_start_lamp().
##
## The glass that burns is a part of its own in the model, and right behind it lies the dark one. A lamp is put out by
## hiding its part. The green glass of the fourth is gone: when that one is well, nothing burns.

const LAMPS := 4
const OK := "ok"
const NO := "no"
const DARK := "dark"
const APART := Vector2(0.06, 0.12)       ## seconds between two relays
const PEN := Color("0c0b0a")
## The letters on the tape, in metres, and how small they get. The tape is 30 mm high, and what has nothing below the line can fill it.
const PEN_HIGH := 0.0350
const PEN_HIGH_BELOW := 0.0265
const PEN_LEAST := 0.0108
const BELOW := "gjpqyQÅÄ,;()[]{}/\\|_@$"   ## what goes below the line, or higher than the others
const INK_MIDDLE := 0.335                ## how far over the line the middle of the letters is, in letter heights
const INK_MIDDLE_BELOW := 0.215
const TAPE_WIDE := 0.098                 ## the shortest strip is 104 mm
const PEN_PIXELS := 144
const PEN_EDGE := 14                     ## a marker is thicker than a pen
const PEN_SPACE := 21                    ## more between two words, in the same pixels
const LEANS: Array[float] = [0.8, -1.1, 0.4, 1.6]    ## degrees: nobody writes four labels alike

## What the glass throws round it. It is little, and is seen when the lamps in the room are out.
const GLOW_RED := Color("ff3a1c")
const GLOW_GREEN := Color("2fd062")
const GLOW_EACH := 0.055
const GLOW_REACH := 1.3

## Hung on its hooks it swings, and comes to rest. It is let go from the room's side, and the glass is close behind it.
const SWING := deg_to_rad(2.6)
const SWING_SECONDS := 1.12
const SWING_FALLS := 2.0
const SWING_ENDS := 2.8

var _model: Node3D
var _red: Array[Node3D] = []
var _green: Array[Node3D] = []           ## the last one is null
var _pens: Array[Label3D] = []
var _wanted: PackedStringArray = [DARK, DARK, DARK, DARK]
var _shown: PackedStringArray = [DARK, DARK, DARK, DARK]
var _run: int = 0                        ## which call the relays that click now belong to
var _hanging: bool = false
var _hung_for: float = SWING_ENDS
var _hook_high: float = 0.406
var _glow: OmniLight3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_model = get_node("Model") as Node3D
	_hook_high = (_part("Hook_L") as Node3D).position.y
	for i: int in LAMPS:
		_red.append(_part("Red_%d" % (i + 1)))
		_green.append(_part("Green_%d" % (i + 1)) if i < LAMPS - 1 else null)
		_pens.append(_pen_on(_part("Tape_%d" % (i + 1)), i))
	_glow = OmniLight3D.new()
	_glow.omni_range = GLOW_REACH
	_glow.omni_attenuation = 1.4
	_glow.light_specular = 0.0
	_glow.shadow_enabled = false
	_model.add_child(_glow)
	_show_glass()
	_hang_chains()
	set_process(false)


## One entry for each lamp: {"id": 1 to 4, "state": "ok", "no" or "dark", "label"}. A lamp that is not named is dark, and
## its tape is empty. Not `at_once`, each lamp that changes does so with its relay, one after another.
func show_lamps(lamps: Array[Dictionary], at_once: bool) -> void:
	var states: PackedStringArray = [DARK, DARK, DARK, DARK]
	var labels: PackedStringArray = ["", "", "", ""]
	for lamp: Dictionary in lamps:
		var i: int = int(lamp.get("id", 0)) - 1
		if i < 0 or i >= LAMPS:
			push_error("The start lamp has no lamp %s." % lamp.get("id", "without a number"))
			continue
		var state: String = str(lamp.get("state", DARK))
		states[i] = state if state in [OK, NO] else DARK
		labels[i] = str(lamp.get("label", "")).strip_edges()
	for i: int in LAMPS:
		_write(_pens[i], labels[i])
	if at_once:
		_run += 1
		_wanted = states
		_shown = states.duplicate()
		_show_glass()
		return
	if states == _wanted:
		return  # those that are on their way go on
	_run += 1
	_wanted = states
	_click_over(_run)


## On its hooks, or in somebody's hands or on a table. Hung by hand, not `at_once`, the chains are heard and it swings.
func set_hanging(on: bool, at_once: bool) -> void:
	_hanging = on
	_hang_chains()
	if on and not at_once and is_inside_tree():
		_hung_for = 0.0
		set_process(true)
		var mix: PlaceMix = _mix()
		if mix != null:
			mix.play("lamp_hang")
	else:
		_hung_for = SWING_ENDS
		_swing(0.0)
		set_process(false)


func is_hanging() -> bool:
	return _hanging


## What a lamp shows now, 1 to 4: "ok", "no" or "dark".
func shown(id: int) -> String:
	return _shown[id - 1]


func _process(delta: float) -> void:
	_hung_for += delta
	if _hung_for >= SWING_ENDS:
		_swing(0.0)
		set_process(false)
		return
	var left: float = 1.0 - _hung_for / SWING_ENDS
	_swing(SWING * exp(-SWING_FALLS * _hung_for) * cos(TAU * _hung_for / SWING_SECONDS) * smoothstep(0.0, 0.3, left))


## About the line between the two hooks. Forward is into the room.
func _swing(angle: float) -> void:
	var turn := Basis(Vector3.RIGHT, -angle)
	var hook := Vector3(0, _hook_high, 0)
	_model.transform = Transform3D(turn, hook - turn * hook)


## Hanging they are straight. Lying down they are folded in over the front, along the ends of the plate.
func _hang_chains() -> void:
	for side: String in ["L", "R"]:
		var chain: Node3D = _part("Chain_" + side)
		var hole: float = 0.227
		chain.transform = Transform3D.IDENTITY if _hanging else Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, hole * 2.0, 0.0105))


func _click_over(run: int) -> void:
	var first: bool = true
	for i: int in LAMPS:
		if _shown[i] == _wanted[i]:
			continue
		if not first:
			await get_tree().create_timer(_rng.randf_range(APART.x, APART.y)).timeout
			if run != _run or not is_inside_tree():
				return
		first = false
		_shown[i] = _wanted[i]
		_show_glass()
		var mix: PlaceMix = _mix()
		if mix != null and is_visible_in_tree():
			mix.click_relays(1)


func _show_glass() -> void:
	var red: int = 0
	var green: int = 0
	var middle: float = 0.0
	for i: int in LAMPS:
		_red[i].visible = _shown[i] == NO
		if _green[i] != null:
			_green[i].visible = _shown[i] == OK
		red += int(_shown[i] == NO)
		green += int(_shown[i] == OK and _green[i] != null)
	# It has the colour of what is wrong, when something is.
	for i: int in LAMPS:
		if _shown[i] == (NO if red > 0 else OK) and (red > 0 or _green[i] != null):
			middle += (_part("Tape_%d" % (i + 1)) as Node3D).position.x
	var lit: int = red if red > 0 else green
	_glow.visible = lit > 0
	if lit > 0:
		_glow.light_color = GLOW_RED if red > 0 else GLOW_GREEN
		_glow.light_energy = GLOW_EACH * float(lit)
		_glow.position = Vector3(middle / float(lit), 0.178 if red > 0 else 0.092, 0.11)


## A marker on tape, as wide as the tape at the most.
func _write(pen: Label3D, words: String) -> void:
	if pen.text == words and pen.visible == (words != ""):
		return
	pen.text = words
	pen.visible = words != ""
	if words == "":
		return
	var is_below: bool = false
	for letter: String in words:
		is_below = is_below or BELOW.contains(letter)
	var wide: float = (pen.font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, PEN_PIXELS).x + float(PEN_EDGE)) / float(PEN_PIXELS)
	var high: float = clampf(TAPE_WIDE / wide, PEN_LEAST, PEN_HIGH_BELOW if is_below else PEN_HIGH)
	pen.pixel_size = high / float(PEN_PIXELS)
	# The label is centred on its line, and the letters are not in the middle of that.
	var line_middle: float = (pen.font.get_ascent(PEN_PIXELS) - pen.font.get_descent(PEN_PIXELS)) * 0.5 / float(PEN_PIXELS)
	pen.position.y = (line_middle - (INK_MIDDLE_BELOW if is_below else INK_MIDDLE)) * high
	# What does not fit even in small letters is written closer together.
	pen.scale = Vector3(minf(1.0, TAPE_WIDE / (wide * high)), 1.0, 1.0)


func _pen_on(tape: Node3D, i: int) -> Label3D:
	var pen := Label3D.new()
	pen.name = "Words"
	pen.font = PaperTheme.spaced_hand(true, PEN_SPACE)
	pen.font_size = PEN_PIXELS
	pen.modulate = PEN
	pen.outline_size = PEN_EDGE
	pen.outline_modulate = PEN
	pen.shaded = true
	pen.double_sided = false
	pen.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	pen.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	pen.visible = false
	tape.add_child(pen)
	pen.position = Vector3(0, 0, 0.0009)
	pen.rotation_degrees = Vector3(0, 0, LEANS[i])
	return pen


func _part(part_name: String) -> Node3D:
	var part: Node3D = _model.find_child(part_name, true, false) as Node3D
	if part == null:
		push_error("The start lamp has no part %s." % part_name)
	return part


## The sounds of the place it is in, or null where nobody has given it any.
func _mix() -> PlaceMix:
	var up: Node = get_parent()
	while up != null:
		for child: Node in up.get_children():
			if child is PlaceMix:
				return child as PlaceMix
		up = up.get_parent()
	return null
