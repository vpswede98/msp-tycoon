class_name MobileView
extends Node3D
## The owner's mobile phone, a Lärka 130 (tools/blender/make_mobile.py). It shows what it is told,
## decides nothing and makes no sound. It lies on whatever its own y = 0 is; only the model below
## this node moves, so the place it was put at stays what it was.
##
## set_screen("MICKE\n02:20", true)  a line that is a time goes up in the corner, the others in the
##                                   middle. Not lit, the display is dark.
## ring(true)                        it lights up and creeps over the wood, a second at a time.

const DOTS := Vector2i(96, 65)
const DOT := 8                              ## pixels of the picture for each dot of the display
const LCD_LIT := Color("95a76c")
const LCD_DARK := Color("272d27")
const INK_LIT := Color("20271c")
const INK_DARK := Color("1b201b")
const BACKLIGHT := 0.85
const KEYS_LIT := Color("b9c98e")

const BUZZ := 1.0
const PAUSE := 1.0
const REACH := 0.018                        ## how far its middle gets from where it was put, metres
const TURN := deg_to_rad(8.0)               ## with that no corner gets 3 cm away
const HALF := Vector2(0.023, 0.0525)

## Five columns for each letter, the lowest bit on top.
const LETTERS := {
	"0": [62, 81, 73, 69, 62], "1": [0, 66, 127, 64, 0], "2": [66, 97, 81, 73, 70], "3": [33, 65, 69, 75, 49],
	"4": [24, 20, 18, 127, 16], "5": [39, 69, 69, 69, 57], "6": [60, 74, 73, 73, 48], "7": [1, 113, 9, 5, 3],
	"8": [54, 73, 73, 73, 54], "9": [6, 73, 73, 41, 30], "A": [126, 17, 17, 17, 126], "B": [127, 73, 73, 73, 54],
	"C": [62, 65, 65, 65, 34], "D": [127, 65, 65, 34, 28], "E": [127, 73, 73, 73, 65], "F": [127, 9, 9, 9, 1],
	"G": [62, 65, 73, 73, 122], "H": [127, 8, 8, 8, 127], "I": [65, 127, 65], "J": [32, 64, 65, 63, 1],
	"K": [127, 8, 20, 34, 65], "L": [127, 64, 64, 64, 64], "M": [127, 2, 12, 2, 127], "N": [127, 4, 8, 16, 127],
	"O": [62, 65, 65, 65, 62], "P": [127, 9, 9, 9, 6], "Q": [62, 65, 81, 33, 94], "R": [127, 9, 25, 41, 70],
	"S": [70, 73, 73, 73, 49], "T": [1, 1, 127, 1, 1], "U": [63, 64, 64, 64, 63], "V": [31, 32, 64, 32, 31],
	"W": [63, 64, 56, 64, 63], "X": [99, 20, 8, 20, 99], "Y": [7, 8, 112, 8, 7], "Z": [97, 81, 73, 69, 67],
	"Å": [120, 22, 21, 22, 120], "Ä": [120, 21, 20, 21, 120], "Ö": [56, 69, 68, 69, 56], "É": [124, 84, 86, 85, 68],
	":": [54, 54], ".": [96, 96], ",": [80, 48], "-": [8, 8, 8, 8], "+": [8, 8, 62, 8, 8], "/": [32, 16, 8, 4, 2],
	"!": [95], "?": [2, 1, 81, 9, 6], "(": [28, 34, 65], ")": [65, 34, 28], "'": [7], "&": [54, 73, 85, 34, 80],
	"*": [20, 8, 62, 8, 20], "#": [20, 127, 20, 127, 20], " ": [0, 0, 0],
}

## Paint over a paler plastic. It goes first at the corners and then along the edge, in chips.
const PAINT := "shader_type spatial;
#include \"res://game/materials/shaders/noise.gdshaderinc\"
uniform vec3 paint : source_color;
uniform vec3 bare : source_color;
varying vec3 lpos;
void vertex() {
	lpos = VERTEX;
}
void fragment() {
	float edge = UV.x;
	float corner = UV.y;
	float broad = fbm3(lpos * 210.0 + 3.0);
	float fine = fbm3(lpos * 900.0);
	float wear = edge * (0.34 + 0.62 * corner) + (broad - 0.5) * 0.75 + (fine - 0.5) * 0.35;
	float aa = max(fwidth(wear), 0.02);
	float gone = smoothstep(0.66 - aa, 0.66 + aa, wear) * step(0.05, edge);
	float rim = smoothstep(0.56, 0.66, wear) * (1.0 - gone) * step(0.05, edge);
	float grease = fbm3(lpos * 60.0 + 9.0);
	vec3 col = paint * (0.93 + 0.14 * grease);
	col = mix(col, col * 1.35 + 0.015, rim);
	vec3 under = bare * (0.80 + 0.25 * fine) * (0.9 + 0.2 * grease);
	ALBEDO = mix(col, under, gone);
	METALLIC = mix(0.25, 0.0, gone);
	ROUGHNESS = mix(0.32 + 0.24 * grease, 0.62, gone);
	NORMAL = bump(-gone * 0.00006 + vnoise3(lpos * 2600.0) * 0.000012, NORMAL, VERTEX, 1.0);
}
"

var _body: Node3D
var _rest: Transform3D
var _lcd: StandardMaterial3D
var _figures: StandardMaterial3D
var _bare: StandardMaterial3D
var _glow: OmniLight3D
var _text: String = ""
var _lit: bool = false
var _ringing: bool = false
var _drawn: String = "-"
var _time: float = 0.0
var _off := Vector2.ZERO                    # where it has crept to, and how it lies there
var _yaw: float = 0.0
var _way := Vector2.ZERO
var _spin: float = 0.0
var _round: int = -1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 130
	_body = find_child("MobileBody", true, false) as Node3D
	_rest = _body.transform
	var shader := Shader.new()
	shader.code = PAINT
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("paint", Color("34434f"))
	paint.set_shader_parameter("bare", Color("aaa695"))
	_part("Paint").material_override = paint

	_lcd = StandardMaterial3D.new()
	_lcd.roughness = 0.2
	_lcd.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_part("Screen").material_override = _lcd
	_figures = _own_material(_part("KeyPrint"))
	_bare = _own_material(_part("KeyWorn"))

	var glow_at: Node3D = find_child("Glow", true, false) as Node3D
	_glow = OmniLight3D.new()
	_glow.light_color = Color("c3dc98")
	_glow.light_energy = 0.026
	_glow.light_specular = 0.0
	_glow.omni_range = 0.36
	_glow.shadow_enabled = false
	glow_at.add_child(_glow)

	var hand: FontVariation = PaperTheme.spaced_hand(true, 14)
	var label := Label3D.new()
	label.text = "FIRMANS"
	label.font = hand
	label.font_size = 96
	label.pixel_size = 0.0056 / 96.0
	label.modulate = Color("1b1a18")
	label.outline_modulate = Color("1b1a18")
	label.outline_size = 8
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Lying down, its top toward the top end of the phone, which is +Z.
	label.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
	(find_child("Label", true, false) as Node3D).add_child(label)
	_show_screen()
	set_process(_ringing)


func _part(part: String) -> MeshInstance3D:
	return find_child(part, true, false) as MeshInstance3D


func _own_material(of: MeshInstance3D) -> StandardMaterial3D:
	var own: StandardMaterial3D = of.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	own.emission_enabled = true
	own.emission = KEYS_LIT
	own.emission_energy_multiplier = 0.0
	of.material_override = own
	return own


func set_screen(text: String, lit: bool) -> void:
	_text = text
	_lit = lit
	if is_node_ready():
		_show_screen()


func ring(on: bool) -> void:
	if on == _ringing:
		return
	_ringing = on
	_time = 0.0
	_round = -1
	if not is_node_ready():
		return
	set_process(on)
	_show_screen()
	# It stays where it has crept to, flat on the wood.
	_lay(_off, _yaw, 0.0, 0.0)


func is_ringing() -> bool:
	return _ringing


# --- The display ------------------------------------------------------------------------

func _show_screen() -> void:
	var on: bool = _lit or _ringing
	var key: String = "%s|%s" % [on, _text]
	if key == _drawn:
		return
	_drawn = key
	var picture: ImageTexture = _draw_screen(on)
	_lcd.albedo_texture = picture
	_lcd.albedo_color = Color(0.35, 0.35, 0.35) if on else Color.WHITE
	_lcd.emission_enabled = on
	_lcd.emission_texture = picture if on else null
	_lcd.emission_energy_multiplier = BACKLIGHT
	_figures.emission_energy_multiplier = 0.2 if on else 0.0
	_bare.emission_energy_multiplier = 0.22 if on else 0.0
	_glow.visible = on


func _draw_screen(on: bool) -> ImageTexture:
	var image := Image.create(DOTS.x * DOT, DOTS.y * DOT, false, Image.FORMAT_RGB8)
	image.fill(LCD_LIT if on else LCD_DARK)
	var ink: Color = INK_LIT if on else INK_DARK
	# How well it hears the mast, on the left, and what is left in the battery, on the right.
	for i: int in 4:
		if i < 3:
			_dots(image, 1, 46 - i * 9, 2 + i, 7, ink)
		if i < 2:
			_dots(image, DOTS.x - 3 - i, 46 - i * 9, 2 + i, 7, ink)
	_dots(image, 1, 55, 5, 1, ink)
	_dots(image, 3, 56, 1, 6, ink)
	_dots(image, DOTS.x - 5, 56, 4, 6, ink)
	_dots(image, DOTS.x - 4, 55, 2, 1, ink)

	var lines: Array[String] = []
	for raw: String in _text.to_upper().split("\n", false):
		var line: String = raw.strip_edges()
		if _is_time(line):
			_write(image, line, DOTS.x - 8 - _width(line), 2, 1, ink)
		elif line != "":
			lines.append_array(_fold(line))
	var high: int = 0
	for line: String in lines:
		high += 8 * _size_of(line) + 3
	var y: int = 11 + maxi(0, (DOTS.y - 11 - high) / 2)
	for line: String in lines:
		var by: int = _size_of(line)
		if y + 7 * by > DOTS.y:
			break
		_write(image, line, (DOTS.x - _width(line) * by) / 2, y, by, ink)
		y += 8 * by + 3
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _is_time(line: String) -> bool:
	return line.length() == 5 and line[2] == ":" and (line.left(2) + line.right(2)).is_valid_int()


func _size_of(line: String) -> int:
	return 2 if _width(line) * 2 <= 80 else 1


## Words that do not fit beside each other go under each other.
func _fold(line: String) -> Array[String]:
	var out: Array[String] = []
	var row: String = ""
	for word: String in line.split(" ", false):
		var more: String = word if row == "" else row + " " + word
		if row != "" and _width(more) > 80:
			out.append(row)
			row = word
		else:
			row = more
	out.append(row)
	return out


func _width(line: String) -> int:
	var wide: int = 0
	for i: int in line.length():
		wide += (LETTERS.get(line[i], LETTERS["?"]) as Array).size() + 1
	return maxi(wide - 1, 0)


func _write(image: Image, line: String, x: int, y: int, by: int, ink: Color) -> void:
	for i: int in line.length():
		var columns: Array = LETTERS.get(line[i], LETTERS["?"])
		for column: int in columns:
			for row: int in 7:
				if column & (1 << row):
					_dots(image, x, y + row * by, by, by, ink)
			x += by
		x += by


## Dots with the hair of light between them that such a display has.
func _dots(image: Image, x: int, y: int, wide: int, high: int, ink: Color) -> void:
	for i: int in wide:
		for j: int in high:
			image.fill_rect(Rect2i((x + i) * DOT, (y + j) * DOT, DOT - 1, DOT - 1), ink)


# --- The buzzing ------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	var now: int = int(_time / (BUZZ + PAUSE))
	var at: float = fmod(_time, BUZZ + PAUSE)
	if now != _round:
		_round = now
		_choose_way()
	# The motor needs a moment to get going and another to stop.
	var power: float = smoothstep(0.0, 0.07, at) * (1.0 - smoothstep(BUZZ - 0.10, BUZZ, at))
	if power <= 0.0:
		_lay(_off, _yaw, 0.0, 0.0)
		return
	# It slides in small slips, not evenly.
	var slip: float = maxf(0.0, 0.55 + 0.9 * sin(_time * 19.0) * sin(_time * 7.3 + 1.0))
	_off = (_off + _way * slip * power * delta).limit_length(REACH)
	_yaw = clampf(_yaw + _spin * slip * power * delta, -TURN, TURN)
	var shake := Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * 0.00045 * power
	var twist: float = _rng.randf_range(-1.0, 1.0) * deg_to_rad(0.55) * power
	var tip: float = _rng.randf_range(-1.0, 1.0) * deg_to_rad(0.35) * power
	var roll: float = _rng.randf_range(-1.0, 1.0) * deg_to_rad(0.6) * power
	_lay(_off + shake, _yaw + twist, tip, roll)


## Each buzz takes it a few millimetres some way, and back toward its place when it has got far.
func _choose_way() -> void:
	var angle: float = _rng.randf_range(-PI, PI)
	if _off.length() > REACH * 0.55:
		angle = (-_off).angle() + _rng.randf_range(-0.7, 0.7)
	_way = Vector2.from_angle(angle) * _rng.randf_range(0.006, 0.012)
	_spin = deg_to_rad(_rng.randf_range(2.5, 6.0)) * (1.0 if _rng.randf() < 0.5 else -1.0)
	if absf(_yaw) > TURN * 0.6:
		_spin = -signf(_yaw) * absf(_spin)


## Tipped by a hair it stands on the lowest edge, so that no corner goes into the wood.
func _lay(off: Vector2, yaw: float, tip: float, roll: float) -> void:
	var up: float = HALF.y * absf(sin(tip)) + HALF.x * absf(sin(roll))
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, roll)
	_body.transform = Transform3D(turn, Vector3(off.x, up, off.y)) * _rest
