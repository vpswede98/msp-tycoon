class_name PaperLooks
extends RefCounted
## What the papers look like that lie or hang in the rooms, so that each is the same paper when it is
## picked up and read. The colours are those of the models (tools/blender/kit.py) and the marks are drawn from
## tools/blender/marks.py. tests/test_paper_looks.gd holds the two together.

const STADSNAT_GREEN := Color("245b52")
const FORM_GREEN := Color("3e6652")
const TYRE_BLUE := Color("2b3f55")
const PRINT_RED := Color("a8392b")
const PEN_BLUE := Color("27324f")
const PAPER := Color("efe8d6")
const COPY_YELLOW := Color("d6c992")
const COPIED := Color("e4dfd0")
## Our own printer has whiter paper than anybody who writes to us.
const SLIP := Color("f7f2e4")
const GLOSS := Color("e9e6dc")

## Every paper that can be clicked in the garage and at the office, by what its Interactable is called:
## the model that lies there, the material of its paper, and the material of its print, or "" for handwriting.
## An envelope is opened, and a book is opened, so what one reads is not what one saw: "inside".
const PAPERS: Dictionary = {
	"leaflet": {"model": "leaflet", "paper": "PaperGloss", "ink": "StadsnatGreen", "colours": [GLOSS, STADSNAT_GREEN]},
	"letter": {"model": "isp_letter", "paper": "Paper", "ink": "StadsnatGreen", "colours": [PAPER, STADSNAT_GREEN]},
	"letter_isp": {"model": "isp_letter", "paper": "Paper", "ink": "StadsnatGreen", "colours": [PAPER, STADSNAT_GREEN]},
	"pricelist": {"model": "price_list", "paper": "CopyPaper", "ink": "PrintDark", "colours": [COPIED, PaperTheme.MARKER_BLACK]},
	"mail": {"model": "micke_mail", "paper": "Paper", "ink": "PrintDark", "colours": [PAPER, PaperTheme.MARKER_BLACK]},
	"advert": {"model": "advert", "paper": "Paper", "ink": "NewsInk", "colours": [PAPER, PaperTheme.MARKER_BLACK]},
	"invoicepad": {"model": "invoice_pad", "paper": "Paper", "ink": "FormGreen", "colours": [PAPER, FORM_GREEN]},
	"invoicecopy": {"model": "invoice_copy", "paper": "CarbonYellow", "ink": "FormGreen", "colours": [COPY_YELLOW, FORM_GREEN]},
	"calendar": {"model": "wall_calendar", "paper": "Paper", "ink": "CalendarBlue", "colours": [PAPER, TYRE_BLUE]},
	"office_calendar": {"model": "office_calendar", "paper": "Paper", "ink": "LakeSpruce", "colours": [PAPER, LAKE["LakeSpruce"]]},
	"terms": {"model": "paper_sheet", "paper": "Paper", "ink": "", "colours": [PAPER, PEN_BLUE]},
	"sign": {"model": "paper_sheet", "paper": "Paper", "ink": "", "colours": [PAPER, PEN_BLUE]},
	"offer": {"model": "paper_sheet", "paper": "Paper", "ink": "", "colours": [PAPER, PaperTheme.MARKER_BLACK]},
	"tyrenote": {"model": "tyre_note", "paper": "", "ink": "", "colours": [PAPER, PaperTheme.MARKER_BLACK]},
	"cashbook": {"inside": "the pages of a book"}, "ingegerd": {"inside": "the letter in the envelope"},
	"letter_eva": {"inside": "the letter in the envelope"}, "drawing": {"inside": "the drawing is shown on it as it is"},
}

## The boat on the calendar at the office. The colours, and the shapes in the order they are printed: the same
## as office_calendar() in tools/blender/make_office.py, 0 to 1 from the left and from below.
const LAKE: Dictionary = {
	"LakeSky": Color("8fa3a6"),
	"LakeGlow": Color("d9a878"),
	"LakeFar": Color("6b7f83"),
	"LakeSpruce": Color("263633"),
	"LakeWater": Color("5d7478"),
	"LakeShore": Color("4b4433"),
	"LakeBoat": Color("7a5334"),
	"PrintRed": Color("a8392b"),
}


## Gästrike Stadsnät's mark and name. `at` is the left edge at half the height, `size` the height of a letter.
static func stadsnat(on: CanvasItem, at: Vector2, size: float, colour: Color) -> void:
	var r: float = size * 0.92
	var middle := at + Vector2(r, -size * 0.12)
	var bar: float = r * 0.32
	on.draw_arc(middle, r - bar * 0.5, -deg_to_rad(38.0), -TAU, 40, colour, bar, true)
	on.draw_rect(Rect2(middle.x + r * 0.06, middle.y, r * 0.94, bar), colour, true)
	on.draw_circle(middle + Vector2(r * 0.06, bar * 0.5), bar * 0.86, colour, true, -1.0, true)
	var letters: int = roundi(size * 1.32)
	var bold: Font = _bold()
	on.draw_string(bold, at + Vector2(r * 2.75, -size * 0.24), "gästrike", HORIZONTAL_ALIGNMENT_LEFT, -1, letters, colour)
	on.draw_string(PaperTheme.ui_font(), at + Vector2(r * 2.75, size * 1.0), "stadsnät", HORIZONTAL_ALIGNMENT_LEFT, -1, letters, colour)


## The tyre of Lövbackens Däck.
static func tyre(on: CanvasItem, middle: Vector2, r: float, colour: Color) -> void:
	on.draw_arc(middle, r * 0.85, 0.0, TAU, 48, colour, r * 0.30, true)
	on.draw_arc(middle, r * 0.565, 0.0, TAU, 40, colour, r * 0.09, true)
	on.draw_circle(middle, r * 0.17, colour, true, -1.0, true)
	for i: int in 5:
		var way: Vector2 = Vector2.from_angle(-deg_to_rad(72.0 * float(i) + 18.0))
		on.draw_line(middle + way * r * 0.14, middle + way * r * 0.54, colour, r * 0.085, true)


## The boat somebody has pulled up for the evening, as it is printed on the calendar at the office.
static func lake(on: CanvasItem, into: Rect2) -> void:
	for shape: Array in LAKE_SHAPES:
		var points := PackedVector2Array()
		for i: int in range(1, shape.size(), 2):
			points.append(into.position + Vector2(float(shape[i]) * into.size.x, (1.0 - float(shape[i + 1])) * into.size.y))
		on.draw_colored_polygon(points, LAKE[shape[0]])


static func _bold() -> Font:
	var font := FontVariation.new()
	font.base_font = PaperTheme.ui_font()
	font.variation_embolden = 0.7
	return font


const LAKE_SHAPES: Array = [
	["LakeSky", 0.000, 0.000, 1.000, 0.000, 1.000, 1.000, 0.000, 1.000],
	["LakeGlow", 0.000, 0.440, 1.000, 0.440, 1.000, 0.700, 0.550, 0.735, 0.000, 0.690],
	["LakeFar", 0.000, 0.440, 1.000, 0.440, 1.000, 0.565, 0.800, 0.585, 0.620, 0.550, 0.380, 0.570, 0.160, 0.600, 0.000, 0.580],
	["LakeSpruce", 0.000, 0.440, 0.035, 0.440, 0.022, 0.564, 0.017, 0.750, 0.013, 0.564],
	["LakeSpruce", 0.035, 0.440, 0.072, 0.440, 0.058, 0.553, 0.054, 0.724, 0.049, 0.553],
	["LakeSpruce", 0.072, 0.440, 0.099, 0.440, 0.089, 0.580, 0.086, 0.790, 0.083, 0.580],
	["LakeSpruce", 0.099, 0.440, 0.140, 0.440, 0.125, 0.538, 0.120, 0.684, 0.115, 0.538],
	["LakeSpruce", 0.140, 0.440, 0.188, 0.440, 0.170, 0.532, 0.164, 0.669, 0.158, 0.532],
	["LakeSpruce", 0.188, 0.440, 0.227, 0.440, 0.212, 0.516, 0.207, 0.630, 0.203, 0.516],
	["LakeSpruce", 0.227, 0.440, 0.259, 0.440, 0.247, 0.502, 0.243, 0.595, 0.239, 0.502],
	["LakeSpruce", 0.259, 0.440, 0.293, 0.440, 0.280, 0.508, 0.276, 0.610, 0.272, 0.508],
	["LakeSpruce", 0.293, 0.440, 0.317, 0.440, 0.308, 0.504, 0.305, 0.599, 0.302, 0.504],
	["LakeSpruce", 0.317, 0.440, 0.354, 0.440, 0.340, 0.536, 0.336, 0.681, 0.331, 0.536],
	["LakeSpruce", 0.354, 0.440, 0.386, 0.440, 0.374, 0.527, 0.370, 0.657, 0.366, 0.527],
	["LakeSpruce", 0.000, 0.415, 0.420, 0.440, 0.420, 0.455, 0.000, 0.470],
	["LakeWater", 0.000, 0.000, 1.000, 0.000, 1.000, 0.440, 0.000, 0.440],
	["LakeGlow", 0.520, 0.395, 0.860, 0.399, 0.846, 0.409, 0.540, 0.406],
	["LakeGlow", 0.600, 0.350, 0.820, 0.354, 0.811, 0.364, 0.620, 0.361],
	["LakeGlow", 0.470, 0.310, 0.770, 0.314, 0.758, 0.324, 0.490, 0.321],
	["LakeGlow", 0.660, 0.268, 0.910, 0.272, 0.900, 0.282, 0.680, 0.279],
	["LakeGlow", 0.050, 0.360, 0.180, 0.364, 0.175, 0.374, 0.070, 0.371],
	["LakeShore", 0.000, 0.000, 1.000, 0.000, 1.000, 0.095, 0.740, 0.150, 0.420, 0.120, 0.160, 0.190, 0.000, 0.170],
	["LakeBoat", 0.300, 0.215, 0.370, 0.110, 0.730, 0.128, 0.845, 0.330, 0.780, 0.290, 0.560, 0.240, 0.400, 0.235],
	["LakeGlow", 0.300, 0.215, 0.400, 0.235, 0.560, 0.240, 0.780, 0.290, 0.845, 0.330, 0.838, 0.352, 0.770, 0.312, 0.555, 0.263, 0.395, 0.258, 0.296, 0.238],
	["PrintRed", 0.330, 0.172, 0.350, 0.142, 0.752, 0.160, 0.775, 0.200],
	["LakeSpruce", 0.470, 0.262, 0.490, 0.262, 0.520, 0.246, 0.500, 0.244],
	["LakeSpruce", 0.285, 0.240, 0.318, 0.246, 0.312, 0.345, 0.262, 0.360, 0.244, 0.318, 0.282, 0.300],
	["PrintRed", 0.262, 0.360, 0.312, 0.345, 0.309, 0.325, 0.254, 0.341],
	["LakeSpruce", 0.244, 0.318, 0.262, 0.311, 0.222, 0.190, 0.206, 0.196],
	["LakeBoat", 0.835, 0.322, 0.905, 0.180, 0.990, 0.140, 0.990, 0.146, 0.909, 0.188, 0.841, 0.330],
]
