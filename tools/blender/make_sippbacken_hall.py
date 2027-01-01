"""Sippbacken: the entrance hall, the stair hall, the kitchen, and the garden outside the windows.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sippbacken_hall.py

The front faces -Y. sipp_outside is written in room coordinates with outside_kit.py.
Markers: sipp_board (Paper_1..4), sipp_visitors (Text), sipp_lift_door (Button, Label), sipp_gate (Text), sipp_kitchen_line (Text_Oven).
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_sippbacken as house  # noqa: E402
from make_sippbacken import HOME, OUT, anemone, cloth, fillet, letters, oval_face, paper_on, rod, rounded, save, scrawl, screw, scuffs, upright  # noqa: E402
from make_sippbacken_corridor import geranium  # noqa: E402
import kit  # noqa: E402
import outside_kit as wild  # noqa: E402

MAKERS = {}
kit.MATERIALS.update({
    "BootBlack": ("#222120", 0.0, 0.45, 0.0, 1.0),
    "BootBrown": ("#4E3627", 0.0, 0.55, 0.0, 1.0),
    "BootFelt": ("#6C6A66", 0.0, 0.97, 0.0, 1.0),
    "CoatNavy": ("#262F40", 0.0, 0.92, 0.0, 1.0),
    "CoatLoden": ("#4B5240", 0.0, 0.97, 0.0, 1.0),
    "CoatCamel": ("#A08058", 0.0, 0.97, 0.0, 1.0),
    "CoatNurse": ("#8C2F3A", 0.0, 0.7, 0.0, 1.0),
    "ScarfOchre": ("#B58A35", 0.0, 0.97, 0.0, 1.0),
    "HatGrey": ("#6D6E70", 0.0, 0.97, 0.0, 1.0),
    "RollatorRed": ("#7E2A26", 0.3, 0.4, 0.0, 1.0),
    "CorkBoard": ("#A98052", 0.0, 0.97, 0.0, 1.0),
    "TreadGrey": ("#4F524E", 0.0, 0.6, 0.0, 1.0),
    "LiftSteel": ("#8F9592", 0.6, 0.42, 0.0, 1.0),
    "ButtonLit": ("#FFB35C", 0.0, 0.3, 2.4, 1.0),
    "KitchenDoor": ("#CFC7AE", 0.0, 0.42, 0.0, 1.0),
    "KitchenTop": ("#8E9A8C", 0.0, 0.36, 0.0, 1.0),
    "KitchenTile": ("#D3CDBC", 0.0, 0.2, 0.0, 1.0),
    "OvenGlow": ("#FF9A3C", 0.0, 0.4, 1.6, 1.0),
    "OvenGlass": ("#1A1412", 0.0, 0.12, 0.0, 0.78),
    "Dough": ("#E2CFA2", 0.0, 0.7, 0.0, 1.0),
    "BunBrown": ("#A8672F", 0.0, 0.45, 0.0, 1.0),
    "BunPale": ("#CF9C58", 0.0, 0.5, 0.0, 1.0),
    "PearlSugar": ("#EFEBDF", 0.0, 0.5, 0.0, 1.0),
    "Flour": ("#E6E1D3", 0.0, 0.98, 0.0, 1.0),
    "FlourBag": ("#D9CDB0", 0.0, 0.85, 0.0, 1.0),
    "OilCloth": ("#B8574A", 0.0, 0.4, 0.0, 1.0),
    "OilClothPale": ("#D9CFB9", 0.0, 0.4, 0.0, 1.0),
    "SteelBowl": ("#B3B6B6", 0.9, 0.28, 0.0, 1.0),
    "FridgeWhite": ("#CFCEC5", 0.0, 0.34, 0.0, 1.0),
    "RubberPlant": ("#2F4A2E", 0.0, 0.3, 0.0, 1.0),
})


def model(function):
    MAKERS[function.__name__] = function
    return function


# ------------------------------------------------------------------------ on the walls, everywhere
@model
def sipp_mains():
    """Two sockets in the wall, from 1996. Origin on the wall, in the middle. Markers: Socket_1 and Socket_2, on their faces."""
    m = kit.Model("SippMains")
    b = m.root
    b.box((0.152, 0.008, 0.081), (0, -0.004, 0), "SippTrim", bevel=0.003, segs=2)
    for i, x in enumerate((-0.0355, 0.0355)):
        b.box((0.066, 0.004, 0.066), (x, -0.0100, 0), "SippTrim", bevel=0.0016)
        b.lathe([(0.0195, 0.0), (0.0225, 0.0), (0.0220, 0.0018), (0.0195, 0.0018), (0.0195, 0.0)], "SippTrim", loc=(x, -0.0120, 0), rot=(90, 0, 0), segs=22)
        b.cyl(0.0195, 0.0004, (x, -0.0120, 0), "SocketDark", rot=(90, 0, 0), segs=22)
        for dx in (-0.0095, 0.0095):
            b.cyl(0.0027, 0.0003, (x + dx, -0.0124, 0), "PortCavity", rot=(90, 0, 0), segs=8)
        for dz in (-0.0172, 0.0172):
            b.box((0.0045, 0.0012, 0.0032), (x, -0.0126, dz), "BareZinc", bevel=0.0)
        m.marker("Socket_%d" % (i + 1), (x, -0.0122, 0))
    save(m, "sipp_mains")


@model
def sipp_switch_wall():
    """A light switch, with the shadow of thirteen years of hands on it. Origin on the wall, in the middle."""
    m = kit.Model("SippSwitchWall")
    b = m.root
    b.box((0.081, 0.009, 0.081), (0, -0.0045, 0), "SippTrim", bevel=0.003, segs=2)
    b.box((0.056, 0.006, 0.056), (0, -0.0105, 0), "SippTrim", rot=(4, 0, 0), bevel=0.002, segs=2)
    save(m, "sipp_switch_wall")


@model
def sipp_hook():
    """An open hook for cables, white, screwed to a wall or a ceiling. Origin on the wall; a cable lies in it at Lies."""
    m = kit.Model("SippHook")
    b = m.root
    b.box((0.022, 0.0040, 0.060), (0, -0.0020, 0.010), "ConduitWhite", bevel=0.0015)
    b.tube(fillet([(0, -0.003, -0.008), (0, -0.012, -0.022), (0, -0.036, -0.022), (0, -0.044, -0.004), (0, -0.040, 0.010)], 0.010, 4), 0.0040, "ConduitWhite", segs=8, smooth=False)
    b.cyl(0.0042, 0.0012, (0, -0.0040, 0.024), "ScrewZinc", rot=(90, 0, 0), segs=10)
    m.marker("Lies", (0, -0.024, -0.012))
    save(m, "sipp_hook")


# ------------------------------------------------------------------------ the entrance hall
@model
def sipp_mat():
    """The mat inside the door, and the melted snow beside it that no mat has ever stopped."""
    m = kit.Model("SippMat")
    b = m.root
    b.box((1.60, 1.30, 0.010), (0, 0, 0.005), "MatRib", bevel=0.003)
    for i in range(39):
        b.box((1.54, 0.014, 0.0050), (0, -0.605 + i * 0.0318, 0.0122), "MatRib", bevel=0.0018)
    rng = random.Random(4)
    for _ in range(22):
        x, y = rng.uniform(-0.7, 0.7), rng.uniform(-0.6, 0.55)
        b.lathe([(rng.uniform(0.006, 0.022), 0.0), (0.004, 0.0024), (0, 0.0026)], "PaperGloss", loc=(x, y, 0.0140), segs=7, scale=(1, rng.uniform(0.5, 1.4), 1))
    for x, y, r in ((0.95, 0.10, 0.10), (1.02, 0.26, 0.06), (-0.62, -0.78, 0.09)):
        b.lathe([(r, 0.0), (r * 0.9, 0.0012), (0, 0.0014)], "PotGlass", loc=(x, y, 0.0), segs=14, side="up", scale=(1.5, 0.8, 1))
    save(m, "sipp_mat")


def coat(b, c, x, mat, long, wide, seed, collar="", belt=False):
    """A coat on its hook at x: shoulders, two hanging sleeves, a skirt in folds. The wall is at y = 0, hooks at z = 1.62."""
    top = 1.60
    rounded(b, (wide, 0.120, 0.090), (x, -0.105, top - 0.030), mat, r=0.040, crown=0.0)
    cloth(c, x - wide / 2, x + wide / 2, top - long, top - 0.030, -0.135, mat, 3, 0.018, seed, flare=0.16, cols=5, rows=4)
    cloth(c, x - wide / 2, x + wide / 2, top - long + 0.02, top - 0.030, -0.060, mat, 2, 0.012, seed + 1, flare=0.10, cols=5, rows=2)
    for s in (-1, 1):
        sx = x + s * (wide / 2 - 0.010)
        b.tube([(sx - s * 0.02, -0.110, top - 0.045), (sx + s * 0.030, -0.125, top - 0.150), (sx + s * 0.034, -0.140, top - 0.380), (sx + s * 0.022, -0.150, top - 0.600)], 0.047, mat, segs=9, step=0.09)
    if collar:
        rounded(b, (wide * 0.52, 0.110, 0.070), (x, -0.105, top + 0.016), collar, r=0.030)
    if belt:
        b.box((wide * 1.03, 0.004, 0.036), (x, -0.160, top - 0.500), mat, bevel=0.001)


def boot(b, x, y, turn, mat, high, wide=0.094, long=0.285, lean=0.0, lining=""):
    """A boot on the floor. Its toe points toward -Y before it is turned."""
    keep = b.xform.copy()
    b.xform = keep @ Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
    b.box((wide, long, 0.026), (0, 0, 0.013), "RubberBlack", bevel=0.010, segs=2)
    rounded(b, (wide, long * 0.98, 0.092), (0, 0, 0.066), mat, r=0.042, steps=3, cells=2)
    b.lathe([(wide * 0.50, 0.0), (wide * 0.46, 0.06), (wide * 0.50, high - 0.10), (wide * 0.52, high - 0.07), (wide * 0.44, high - 0.07), (wide * 0.42, 0.02)], mat, loc=(0, long * 0.20, 0.070), rot=(lean, 0, 0), segs=14, scale=(1, 1.18, 1))
    if lining:
        b.lathe([(wide * 0.53, high - 0.085), (wide * 0.55, high - 0.060), (wide * 0.46, high - 0.050), (wide * 0.42, high - 0.09)], lining, loc=(0, long * 0.20, 0.070), rot=(lean, 0, 0), segs=14, scale=(1, 1.18, 1))
    b.xform = keep


@model
def sipp_coats():
    """The coat rack: four who live here and two who work here. Under it a bench of slats and the boots. Origin at the foot of the wall."""
    m = kit.Model("SippCoats")
    b = m.root
    c = m.part("Cloth", weighted=False)
    w = 1.58
    b.box((w, 0.022, 0.120), (0, -0.011, 1.640), "SippBeechWorn", bevel=0.004)
    b.box((w, 0.250, 0.020), (0, -0.140, 1.800), "SippBeechWorn", bevel=0.004)
    for x in (-w / 2 + 0.04, w / 2 - 0.04):
        b.box((0.022, 0.230, 0.140), (x, -0.125, 1.735), "SippBeechWorn", bevel=0.004)
    hooks = [-0.70, -0.50, -0.27, -0.06, 0.17, 0.35, 0.56, 0.70]
    for x in hooks:
        b.tube(fillet([(x, -0.020, 1.640), (x, -0.075, 1.625), (x, -0.090, 1.665)], 0.02, 4), 0.0052, "BrassPin", segs=8, smooth=False)
        b.lathe([(0, -0.009), (0.009, 0), (0, 0.009)], "BrassPin", loc=(x, -0.091, 1.668), segs=10)
    coat(b, c, -0.60, "CoatLoden", 1.02, 0.42, 3, "HatGrey")
    coat(b, c, -0.27, "CoatNavy", 0.94, 0.40, 9)
    coat(b, c, 0.35, "CoatCamel", 1.00, 0.40, 14, belt=True)
    coat(b, c, 0.66, "CoatNurse", 0.70, 0.40, 21, "MatRib")
    # A stick on the empty hook, a scarf on the other. On top a hat with a brim, two caps, and a glove on its own.
    rod(b, [(-0.06, -0.110, 0.05), (-0.055, -0.090, 1.600), (-0.055, -0.060, 1.690), (-0.010, -0.045, 1.700), (0.030, -0.045, 1.660)], 0.0095, "ShopTeak", bend=0.05)
    b.cyl(0.014, 0.030, (-0.0602, -0.1106, 0.022), "RubberBlack", segs=10)
    cloth(c, 0.115, 0.205, 0.930, 1.660, -0.100, "ScarfOchre", 1, 0.012, 4, flare=0.12)
    cloth(c, 0.135, 0.225, 1.080, 1.660, -0.118, "ScarfOchre", 1, 0.012, 6, flare=0.12)
    b.lathe([(0.145, 0.0), (0.150, 0.004), (0.092, 0.010), (0.086, 0.080), (0.070, 0.105), (0.030, 0.092), (0, 0.092)], "HatGrey", loc=(-0.48, -0.140, 1.811), segs=22, scale=(1.0, 0.82, 1))
    b.lathe([(0.0935, 0.012), (0.0915, 0.034)], "BootBlack", loc=(-0.48, -0.140, 1.811), segs=22, scale=(1.0, 0.82, 1))
    b.lathe([(0.088, 0.0), (0.092, 0.030), (0.070, 0.078), (0, 0.094)], "SippAnemone", loc=(0.12, -0.130, 1.811), segs=16)
    b.lathe([(0, 0), (0.024, 0.012), (0.024, 0.030), (0, 0.044)], "PearlSugar", loc=(0.12, -0.130, 1.896), segs=9)
    rounded(b, (0.200, 0.160, 0.060), (0.46, -0.140, 1.841), "CoatNavy", rot=(0, 0, 14), r=0.028)
    # The bench, and the pairs. The felt boots are Evert's, and stand as he learned it in the army.
    for y in (-0.080, -0.165, -0.250, -0.335):
        b.box((w, 0.060, 0.020), (0, y, 0.400), "SippBeechPale", bevel=0.004)
    for x in (-w / 2 + 0.10, 0.02, w / 2 - 0.10):
        for y in (-0.080, -0.330):
            b.box((0.030, 0.030, 0.390), (x, y, 0.195), "SippSteel", bevel=0.002)
        b.box((0.030, 0.280, 0.022), (x, -0.205, 0.379), "SippSteel", bevel=0.002)
    boot(b, -0.640, -0.200, 0, "BootFelt", 0.270)
    boot(b, -0.535, -0.200, 0, "BootFelt", 0.270)
    boot(b, -0.330, -0.215, 9, "BootBlack", 0.200, lining="PearlSugar")
    boot(b, -0.205, -0.190, -4, "BootBlack", 0.200, lining="PearlSugar")
    boot(b, 0.150, -0.230, 16, "BootBrown", 0.180)
    boot(b, 0.268, -0.250, -22, "BootBrown", 0.180, lean=9)
    for x, t in ((0.480, 6), (0.585, 2)):
        rounded(b, (0.088, 0.255, 0.070), (x, -0.205, 0.038), "SippWine", rot=(0, 0, t), r=0.030)
    save(m, "sipp_coats")


@model
def sipp_rollator():
    """A walker with a basket. In the basket: gloves, a crossword and a bicycle bell that she had moved over from her bicycle."""
    m = kit.Model("SippRollator")
    b = m.root
    f = "RollatorRed"
    for s in (-1, 1):
        x = s * 0.255
        rod(b, [(x, 0.230, 0.120), (x, 0.120, 0.560), (x, 0.090, 0.820), (x, 0.190, 0.870)], 0.0135, f, bend=0.05)
        rod(b, [(x, -0.260, 0.120), (x, -0.060, 0.600), (x, 0.095, 0.720)], 0.0135, f, bend=0.05)
        b.cyl(0.0180, 0.105, (x, 0.150, 0.851), "RubberBlack", rot=(-64, 0, 0), segs=12, bevel=0.003)
        rod(b, [(x, 0.190, 0.852), (x, 0.140, 0.800), (x, 0.200, 0.790)], 0.0050, "SippSteel", bend=0.02, segs=8)
        for y in (0.240, -0.270):
            b.xform = Matrix.Translation((x, y, 0.092)) @ Matrix.Rotation(math.radians(90), 4, "Y")
            b.lathe([(0, -0.012), (0.060, -0.012), (0.088, -0.016), (0.092, 0.0), (0.088, 0.016), (0.060, 0.012), (0, 0.012)], "RubberBlack", segs=22)
            b.lathe([(0, -0.0165), (0.052, -0.0150), (0.052, 0.0150), (0, 0.0165)], "WheelGreyR", segs=14)
            b.xform = HOME
    for z, y in ((0.600, -0.060), (0.330, 0.020)):
        rod(b, [(-0.255, y, z), (0.255, y, z)], 0.0100, f)
    b.box((0.440, 0.220, 0.022), (0, 0.020, 0.612), "BlackPlastic", bevel=0.008, segs=2)
    # The basket of wire.
    for z in (0.330, 0.420, 0.510):
        rod(b, [(-0.190, -0.330, z), (0.190, -0.330, z), (0.190, -0.110, z), (-0.190, -0.110, z), (-0.190, -0.330, z)], 0.0028, "SippSteel", bend=0.03, segs=6)
    for i in range(9):
        x = -0.176 + 0.044 * i
        rod(b, [(x, -0.330, 0.510), (x, -0.330, 0.330), (x, -0.110, 0.330), (x, -0.110, 0.510)], 0.0018, "SippSteel", bend=0.01, segs=5)
    rounded(b, (0.110, 0.180, 0.034), (-0.090, -0.215, 0.352), "SippAnemone", rot=(6, 0, 24), r=0.016)
    rounded(b, (0.100, 0.170, 0.034), (-0.060, -0.225, 0.380), "SippAnemone", rot=(-4, 0, -12), r=0.016)
    b.box((0.150, 0.200, 0.006), (0.085, -0.215, 0.420), "Newsprint", rot=(0, 62, 6), bevel=0.0)
    b.lathe([(0, 0.030), (0.022, 0.024), (0.028, 0.008), (0.028, 0.0), (0, 0.0)], "Chrome", loc=(0.255, 0.105, 0.838), segs=18)
    save(m, "sipp_rollator")


@model
def sipp_hall_bench():
    """A bench to put on one's boots from, with the long shoehorn on its string. Origin at the foot of the wall."""
    m = kit.Model("SippHallBench")
    b = m.root
    w = 1.20
    rounded(b, (w, 0.400, 0.070), (0, -0.215, 0.440), "SippWine", r=0.028, sag=0.012, crown=0.006)
    b.box((w - 0.02, 0.380, 0.040), (0, -0.215, 0.390), "SippBeech", bevel=0.004)
    for x in (-w / 2 + 0.07, w / 2 - 0.07):
        for y in (-0.050, -0.375):
            upright(b, (0.040, 0.040, 0.375), (x, y, 0.1875), "SippBeech", bevel=0.004)
    b.box((w, 0.020, 0.130), (0, -0.012, 0.740), "SippBeech", bevel=0.005)
    screw(b, 0.44, -0.022, 0.740, 20)
    b.tube([(0.44, -0.028, 0.738), (0.446, -0.034, 0.700), (0.450, -0.034, 0.660)], 0.0016, "WovenPaleH", segs=5, step=0.02)
    b.box((0.036, 0.004, 0.330), (0.452, -0.034, 0.492), "SippSteel", bevel=0.0015)
    b.box((0.046, 0.005, 0.090), (0.452, -0.036, 0.350), "SippSteel", rot=(10, 0, 0), bevel=0.002)
    scuffs(b, 15, 14, -0.5, 0.5, 0.376, 0.405, -0.4056)
    save(m, "sipp_hall_bench")


@model
def sipp_board():
    """The notice board: what there is for dinner, who comes on Thursday, a card of thanks, a lost earring. Origin on the wall, in its middle."""
    m = kit.Model("SippBoard")
    b = m.root
    w, h = 1.10, 0.80
    b.box((w, 0.010, h), (0, -0.005, 0), "CorkBoard", bevel=0.0)
    for z in (-h / 2, h / 2):
        b.box((w + 0.030, 0.022, 0.030), (0, -0.011, z), "SippBeech", bevel=0.004)
    for x in (-w / 2, w / 2):
        b.box((0.030, 0.022, h - 0.026), (x, -0.011, 0), "SippBeech", bevel=0.004)

    def pinned(name, x, z, wide, high, mat, turn, pin="PrintRed"):
        keep = paper_on(b, wide, high, x, z, -0.0110, mat, turn, 0.008)
        b.lathe([(0, 0.0045), (0.0045, 0.0035), (0.0058, 0)], pin, loc=(0, -0.0022, high / 2 - 0.012), rot=(90, 0, 0), segs=10)
        m.marker(name, (0, -0.0075, 0), xform=b.xform)
        b.xform = keep
    pinned("Paper_1", -0.300, 0.080, 0.297, 0.420, "CopyPaper", -0.8)
    pinned("Paper_2", 0.100, 0.170, 0.210, 0.297, "CarbonYellow", 1.6, "SugarBlue")
    pinned("Paper_3", 0.090, -0.170, 0.148, 0.210, "CopyPaper", -2.4)
    pinned("Paper_4", 0.330, -0.200, 0.105, 0.105, "NotePaper", 5.0, "BrassPin")
    # The card of thanks: a bunch of flowers with too much gold on it.
    keep = paper_on(b, 0.120, 0.170, 0.370, 0.130, -0.0110, "PaperGloss", -4.0, 0.0)
    for i, (x, z) in enumerate(((-0.020, 0.020), (0.012, 0.036), (0.022, 0.004), (-0.004, -0.004), (-0.026, -0.012))):
        oval_face(b, x, z, 0.017, 0.016, -0.0030 - 0.0003 * i, ("PetalRed", "TowelRose", "SippTowelYellow", "PetalRed", "TowelRose")[i], 9)
    for x in (-0.010, 0.0, 0.010):
        b.box((0.0030, 0.0002, 0.050), (x, -0.0022, -0.042), "LeafGreen", rot=(0, x * 900, 0), bevel=0.0)
    b.lathe([(0, 0.0045), (0.0045, 0.0035), (0.0058, 0)], "PrintRed", loc=(0, -0.0010, 0.075), rot=(90, 0, 0), segs=10)
    b.xform = keep
    save(m, "sipp_board")


@model
def sipp_sign():
    """The home's own sign in cut letters, over the office. The flower has five petals. One fell off in 1993 and was swept up. Origin on the wall, in the middle."""
    m = kit.Model("SippSign")
    b = m.root
    wide = letters(b, "Sippbacken", 0.150, (-0.300, 0, -0.050), "SippBeechWorn", deep=0.012, bevel=0.001)
    b.xform = Matrix.Translation((-0.390, 0, 0.005))
    for i in range(6):
        if i == 2:
            continue
        a = math.radians(14 + 60 * i)
        for back in (0.0,):
            b.lathe([(0.026, 0.0), (0.028, 0.004), (0.026, 0.009), (0.016, 0.012), (0, 0.013)], "SippAnemone", loc=(0.040 * math.cos(a), -back, 0.040 * math.sin(a)), rot=(90, -math.degrees(a), 0), segs=14, scale=(1.0, 0.66, 1), side="up")
    b.lathe([(0.012, 0.0), (0.013, 0.012), (0.008, 0.017), (0, 0.018)], "SippStamen", rot=(90, 0, 0), segs=14, side="up")
    # The two holes where the sixth was screwed.
    a = math.radians(14 + 120)
    for r in (0.030, 0.050):
        b.cyl(0.0022, 0.0003, (r * math.cos(a), 0, r * math.sin(a)), "PortCavity", rot=(90, 0, 0), segs=8)
    b.xform = HOME
    save(m, "sipp_sign")
    return wide


@model
def sipp_visitors():
    """The paper for visitors, framed, by the door. Origin on the wall, in the middle."""
    m = kit.Model("SippVisitors")
    b = m.root
    w, h = 0.250, 0.340
    b.box((w - 0.016, 0.003, h - 0.016), (0, -0.0040, 0), "CopyPaper", bevel=0.0)
    for z in (-h / 2 + 0.008, h / 2 - 0.008):
        b.box((w, 0.014, 0.016), (0, -0.007, z), "SippBeech", bevel=0.003)
    for x in (-w / 2 + 0.008, w / 2 - 0.008):
        b.box((0.016, 0.014, h - 0.030), (x, -0.007, 0), "SippBeech", bevel=0.003)
    anemone(b, 0, 0.120, 0.020, -0.0060)
    m.marker("Text", (0, -0.0062, 0))
    save(m, "sipp_visitors")


# ------------------------------------------------------------------------ the stair hall
@model
def sipp_lift_door():
    """The lift's door from 1971, steel with a narrow pane, and its button. Behind the pane it is dark until the lift comes. Origin on the floor, the wall at y = 0, 0.10 deep."""
    m = kit.Model("SippLiftDoor")
    b = m.root
    w, h = 0.90, 2.06
    for x in (-w / 2 + 0.020, w / 2 - 0.020):
        b.box((0.040, 0.115, h), (x, 0.048, h / 2), "LiftSteel", bevel=0.003)
        b.box((0.055, 0.010, h + 0.05), (x + (0.040 if x > 0 else -0.040), -0.005, (h + 0.05) / 2), "LiftSteel", bevel=0.002)
    b.box((w, 0.115, 0.040), (0, 0.048, h - 0.020), "LiftSteel", bevel=0.003)
    b.box((w + 0.135, 0.0104, 0.055), (0, -0.005, h + 0.024), "LiftSteel", bevel=0.002)
    y, x0, x1, z0, z1 = 0.040, 0.105, 0.245, 0.98, 1.72
    paint = "LiftSteel"
    lo, hi = -w / 2 + 0.043, w / 2 - 0.043
    b.box((x0 - lo, 0.036, h - 0.055), ((lo + x0) / 2, y, 0.010 + (h - 0.055) / 2), paint, bevel=0.002)
    b.box((hi - x1, 0.036, h - 0.055), ((hi + x1) / 2, y, 0.010 + (h - 0.055) / 2), paint, bevel=0.002)
    b.box((x1 - x0, 0.036, z0 - 0.010), ((x0 + x1) / 2, y, (z0 + 0.010) / 2), paint, bevel=0.0)
    b.box((x1 - x0, 0.036, h - 0.045 - z1), ((x0 + x1) / 2, y, (z1 + h - 0.045) / 2), paint, bevel=0.0)
    b.box((x1 - x0 + 0.01, 0.004, z1 - z0 + 0.01), ((x0 + x1) / 2, y + 0.012, (z0 + z1) / 2), "PortCavity", bevel=0.0)
    p = m.part("Pane", weighted=False)
    p.box((x1 - x0, 0.005, z1 - z0), ((x0 + x1) / 2, y - 0.004, (z0 + z1) / 2), "SippWired", bevel=0.0)
    b.tube(fillet([(-0.320, y - 0.016, 0.92), (-0.320, y - 0.062, 0.92), (-0.320, y - 0.062, 1.24), (-0.320, y - 0.016, 1.24)], 0.02, 4), 0.0100, "Chrome", segs=12, smooth=False)
    b.box((w - 0.10, 0.0014, 0.24), (0, y - 0.0188, 0.150), "SippKick", bevel=0.0004)
    scuffs(b, 71, 14, -0.36, 0.36, 0.04, 0.26, y - 0.0198)
    # The call button beside it, brass worn bright, with its light.
    x = w / 2 + 0.180
    b.box((0.080, 0.006, 0.160), (x, -0.003, 1.08), "SippSteel", bevel=0.002, segs=2)
    b.lathe([(0.018, 0.0), (0.018, 0.006), (0.015, 0.008)], "BrassPin", loc=(x, -0.006, 1.060), rot=(90, 0, 0), segs=20, side="up")
    b.lathe([(0.015, 0.004), (0.014, 0.009), (0, 0.010)], "ButtonLit", loc=(x, -0.006, 1.060), rot=(90, 0, 0), segs=18, side="up")
    b.text("HISS", 0.016, (x, -0.0066, 1.128), "PrintDark", bold=True)
    m.marker("Button", (x, -0.016, 1.060))
    b.box((0.210, 0.0010, 0.090), (-0.155, y - 0.0188, 1.46), "StickerWhite", rot=(0, -0.7, 0), bevel=0.0)
    m.marker("Label", (-0.155, y - 0.0198, 1.46), rot=(0, -0.7, 0))
    save(m, "sipp_lift_door")


@model
def sipp_stairs():
    """The stairs up to the laundry and the staff's rooms. Fifteen steps, seen to the ninth. Origin at the foot of the first, in the middle; they go up toward +Y."""
    m = kit.Model("SippStairs")
    b = m.root
    w, rise, tread, count = 1.05, 0.172, 0.250, 13
    for i in range(count):
        b.box((w, tread + 0.030, 0.034), (0, tread * (i + 0.5) - 0.015, rise * (i + 1) - 0.017), "SippSill", bevel=0.006, segs=2)
        b.box((w, 0.016, rise - 0.034), (0, tread * i + 0.010, rise * i + (rise - 0.034) / 2), "SippTrim", bevel=0.0)
        b.box((w - 0.02, 0.040, 0.003), (0, tread * i - 0.005, rise * (i + 1) + 0.0012), "TreadGrey", bevel=0.0008)
    # The rail on the outer wall, and the banister toward the shaft.
    for x, r, mat in ((w / 2 - 0.060, 0.019, "SippRail"), (-w / 2 + 0.050, 0.019, "SippRail")):
        b.tube([(x, 0.05, 0.90), (x, 0.10, 0.93), (x, tread * count, 0.93 + rise * count - 0.10)], r, mat, segs=12, smooth=False)
    for i in range(count):
        b.cyl(0.0070, 0.860, (-w / 2 + 0.050, tread * (i + 0.5), rise * (i + 1)), "SippTrim", segs=6)
    save(m, "sipp_stairs")


@model
def sipp_gate():
    """The gate at the foot of the stairs, so that nobody climbs in the night. The catch is on the far side and takes two hands. Hinge at x = 0."""
    m = kit.Model("SippGate")
    b = m.root
    w, z0, z1 = 0.97, 0.10, 0.98
    for x in (0.020, w - 0.020):
        upright(b, (0.040, 0.026, z1 - z0), (x, 0, (z0 + z1) / 2), "SippBeech", bevel=0.005, segs=2)
    for z in (z0 + 0.022, z1 - 0.022):
        b.box((w, 0.026, 0.044), (w / 2, 0, z), "SippBeech", bevel=0.006, segs=2)
    for i in range(9):
        b.cyl(0.0095, z1 - z0 - 0.080, (0.112 + 0.0935 * i, 0, z0 + 0.040), "SippBeechPale", segs=10)
    b.box((0.050, 0.050, 0.030), (w - 0.022, 0.030, z1 - 0.030), "SippSteel", bevel=0.004)
    b.cyl(0.0100, 0.030, (w - 0.022, 0.030, z1 - 0.014), "PrintRed", segs=12, bevel=0.002)
    for z in (0.24, 0.84):
        b.box((0.030, 0.030, 0.050), (-0.008, 0, z), "SippSteel", bevel=0.002)
    b.box((0.260, 0.0016, 0.110), (w / 2, -0.0150, 0.640), "PaperGloss", bevel=0.0)
    m.marker("Text", (w / 2, -0.0164, 0.640))
    save(m, "sipp_gate")


@model
def sipp_plant_tall():
    """A rubber plant that came with the first matron and has been cut back from the ceiling twice."""
    m = kit.Model("SippPlantTall")
    b = m.root
    b.lathe([(0, 0), (0.130, 0), (0.165, 0.260), (0.172, 0.262), (0.172, 0.290), (0.156, 0.290), (0.150, 0.262), (0, 0.258)], "MugStone", segs=24)
    b.cyl(0.150, 0.002, (0, 0, 0.256), "PotSoil", segs=20)
    rng = random.Random(23)
    for k, (dx, dy, high) in enumerate(((0.02, 0.0, 1.72), (-0.05, 0.03, 1.36), (0.04, -0.05, 1.02))):
        points = [(dx * 0.4, dy * 0.4, 0.25), (dx * 1.5, dy * 1.4, 0.25 + high * 0.35), (dx * 2.6, dy * 1.0, 0.25 + high * 0.68), (dx * 3.6, dy * 2.0, high)]
        b.tube(points, 0.0105 - 0.002 * k, "BootBrown", segs=7, step=0.12)
        n = 11 - 2 * k
        for i in range(n):
            t = 0.30 + 0.70 * i / (n - 1)
            j = min(int(t * 3), 2)
            f = t * 3 - j
            p = Vector(points[j]).lerp(Vector(points[j + 1]), f)
            a = i * 2.4 + k + rng.uniform(-0.3, 0.3)
            size, droop = rng.uniform(0.17, 0.25) * (0.75 if i == n - 1 else 1.0), rng.uniform(0.1, 0.55) - 0.7 * (i == n - 1)
            out = Vector((math.cos(a), math.sin(a), 0))
            side = Vector((-math.sin(a), math.cos(a), 0))
            rows = []
            for s, wide in ((0.0, 0.004), (0.14, 0.012), (0.30, 0.080), (0.55, 0.112), (0.80, 0.072), (1.0, 0.002)):
                q = p + out * size * s + Vector((0, 0, size * (0.30 * s - (0.30 + droop) * s * s)))
                rows.append((q - side * wide * 0.5 + Vector((0, 0, wide * 0.10)), q, q + side * wide * 0.5 + Vector((0, 0, wide * 0.10))))
            mat = "RubberPlant" if (i + k) % 4 else "LeafDark"
            for (a0, a1, a2), (c0, c1, c2) in zip(rows[:-1], rows[1:]):
                for quad in ((a0, a1, c1, c0), (a1, a2, c2, c1)):
                    pts = [tuple(v) for v in quad]
                    b.poly(pts, mat)
                    b.poly(pts[::-1], "LeafGreen")
    save(m, "sipp_plant_tall")


# ------------------------------------------------------------------------ the kitchen
@model
def sipp_kitchen_line():
    """The worktop along the wall, 3.7 m: cupboards from 1971, a sink, a cooker from 1998 with buns in it. Origin at the foot of the wall, in the middle."""
    m = kit.Model("SippKitchenLine")
    b = m.root
    w, d, top = 3.70, 0.60, 0.90
    cooker = (-0.60, 0.60)      # its middle and its width
    left, right = cooker[0] - cooker[1] / 2, cooker[0] + cooker[1] / 2
    for a, c in ((-w / 2, left), (right, w / 2)):
        b.box((c - a, d, 0.030), ((a + c) / 2, -d / 2, top - 0.015), "KitchenTop", bevel=0.004, segs=2)
        b.box((c - a - 0.004, d - 0.040, top - 0.130), ((a + c) / 2, -(d - 0.040) / 2, 0.100 + (top - 0.130) / 2), "KitchenDoor", bevel=0.0)
        b.box((c - a, d - 0.090, 0.100), ((a + c) / 2, -(d - 0.090) / 2, 0.050), "PlinthDark", bevel=0.0)
    n = 0
    for a, c, count in ((-w / 2, left, 2), (right, w / 2, 5)):
        for i in range(count):
            x0, x1 = a + (c - a) * i / count, a + (c - a) * (i + 1) / count
            drawers = n in (0, 3)
            n += 1
            for z0, z1 in (((0.110, 0.380), (0.386, 0.620), (0.626, 0.862)) if drawers else ((0.110, 0.862),)):
                b.box((x1 - x0 - 0.006, 0.018, z1 - z0), ((x0 + x1) / 2, -d + 0.030, (z0 + z1) / 2), "KitchenDoor", bevel=0.003)
                hx = (x0 + x1) / 2 if drawers else (x1 - 0.045 if i % 2 == 0 else x0 + 0.045)
                hz = z1 - 0.040 if drawers else z1 - 0.075
                b.box((0.095 if drawers else 0.014, 0.020, 0.014 if drawers else 0.095), (hx, -d + 0.012, hz), "SippBeechWorn", bevel=0.004, segs=2)
    # The tiles, in two rows and a bit, with one that has a flower where another broke.
    rng = random.Random(7)
    step = 0.1515
    for j in range(3):
        for i in range(int(w / step)):
            x = -w / 2 + step * (i + 0.5) + 0.03
            b.box((0.149, 0.006, 0.149 if j < 2 else 0.112), (x, -0.003, top + 0.077 + step * j - (0.018 if j == 2 else 0)), "KitchenTile", bevel=0.0012)
            if (i, j) == (15, 1):
                anemone(b, x, top + 0.077 + step * j, 0.040, -0.0064)
    b.box((w, 0.002, 0.420), (0, -0.0010, top + 0.21), "Grout", bevel=0.0)
    # The sink, with a tap that has to be shut harder than it looks.
    sx = 0.62
    b.box((0.780, 0.480, 0.004), (sx, -0.300, top + 0.0015), "SinkSteel", bevel=0.001)
    b.box((0.340, 0.360, 0.002), (sx - 0.170, -0.300, top + 0.0042), "SinkShade", bevel=0.0)
    b.cavity((0.330, 0.140, 0.350), (sx - 0.170, -0.300, top - 0.066), "SinkSteel", rot=(-90, 0, 0))
    for i in range(7):
        b.box((0.300, 0.006, 0.003), (sx + 0.190, -0.420 + i * 0.040, top + 0.0045), "SinkSteel", bevel=0.001)
    rod(b, [(sx - 0.17, -0.060, top), (sx - 0.17, -0.060, top + 0.230), (sx - 0.17, -0.240, top + 0.250), (sx - 0.17, -0.250, top + 0.205)], 0.0110, "Chrome", bend=0.05)
    b.box((0.120, 0.034, 0.034), (sx - 0.17, -0.055, top + 0.060), "Chrome", bevel=0.010, segs=2)
    for s in (-1, 1):
        b.lathe([(0, 0), (0.018, 0), (0.021, 0.018), (0.014, 0.030), (0, 0.032)], "Chrome", loc=(sx - 0.17 + s * 0.060, -0.055, top + 0.060), rot=(0, 90 * s, 0), segs=10)
    # Cups that dry, a brush, a bowl with a cloth over the next dough.
    for i, mat in enumerate(("MugStone", "SippTowelBlue", "EnamelWhite", "MugStone")):
        b.lathe([(0.034, 0), (0.037, 0.002), (0.030, 0.078), (0, 0.080)], mat, loc=(sx + 0.090 + 0.085 * (i % 3), -0.200 - 0.110 * (i // 3) - 0.02 * i, top + 0.006), segs=16)
    b.lathe([(0, 0), (0.090, 0), (0.165, 0.120), (0.170, 0.122), (0.170, 0.128), (0.160, 0.124)], "SteelBowl", loc=(1.38, -0.310, top), segs=26)
    b.lathe([(0.174, 0.118), (0.172, 0.128), (0.120, 0.156), (0, 0.170)], "SippTowelBlue", loc=(1.38, -0.310, top), segs=22)
    b.box((0.030, 0.0010, 0.300), (1.38, -0.310, top + 0.171), "PearlSugar", rot=(90, 0, 14), bevel=0.0)
    # The cooker: four plates, a kettle, and a glass door with the light on.
    cx = cooker[0]
    white = "FridgeWhite"
    b.box((0.590, 0.580, 0.020), (cx, -0.295, top - 0.006), white, bevel=0.004)
    for x in (-0.279, 0.279):
        b.box((0.032, 0.560, 0.880), (cx + x, -0.300, 0.445), white, bevel=0.002)
    b.box((0.590, 0.030, 0.105), (cx, -0.590, 0.835), white, bevel=0.004)
    b.box((0.590, 0.030, 0.230), (cx, -0.590, 0.125), white, bevel=0.004)
    b.box((0.530, 0.020, 0.560), (cx, -0.050, 0.500), "PortCavity", bevel=0.0)
    for z, s in ((0.245, 1), (0.775, -1)):
        b.box((0.530, 0.520, 0.010), (cx, -0.310, z), "PortCavity", bevel=0.0)
    frame_z0, frame_z1 = 0.250, 0.770
    for x in (-0.255, 0.255):
        b.box((0.080, 0.030, frame_z1 - frame_z0), (cx + x, -0.592, (frame_z0 + frame_z1) / 2), white, bevel=0.003)
    for z in (frame_z0 + 0.045, frame_z1 - 0.050):
        b.box((0.590, 0.0302, 0.100), (cx, -0.592, z), white, bevel=0.003)
    b.tube(fillet([(cx - 0.230, -0.606, 0.728), (cx - 0.230, -0.645, 0.728), (cx + 0.230, -0.645, 0.728), (cx + 0.230, -0.606, 0.728)], 0.02, 4), 0.0095, "Chrome", segs=10, smooth=False)
    b.box((0.420, 0.440, 0.006), (cx, -0.330, 0.470), "PlinthDark", bevel=0.001)
    b.box((0.110, 0.006, 0.050), (cx + 0.10, -0.062, 0.690), "OvenGlow", bevel=0.002)
    _buns(b, cx, -0.330, 0.474, 4, 3, 0.105, 0.125, 5, "BunPale")
    p = m.part("Glass", weighted=False)
    p.box((0.430, 0.004, 0.330), (cx, -0.598, 0.505), "OvenGlass", bevel=0.0)
    for i in range(6):
        x = cx - 0.225 + 0.075 * i + (0.075 if i > 3 else 0)
        b.lathe([(0, 0.022), (0.014, 0.022), (0.018, 0.0)], "PlinthDark", loc=(x, -0.605, 0.835), rot=(90, 0, 0), segs=14)
        b.box((0.003, 0.004, 0.012), (x, -0.628, 0.842), "PearlSugar", rot=(0, 40 * i, 0), bevel=0.0)
    for x, y, r in ((-0.140, -0.160, 0.074), (0.140, -0.160, 0.092), (-0.140, -0.430, 0.092), (0.140, -0.430, 0.074)):
        b.lathe([(r + 0.006, 0.0), (r + 0.004, 0.006), (r, 0.009), (0, 0.009)], "PlinthDark", loc=(cx + x, y, top + 0.003), segs=24)
    b.lathe([(0, 0), (0.090, 0), (0.098, 0.020), (0.086, 0.110), (0.050, 0.150), (0.046, 0.154), (0.010, 0.162), (0.012, 0.176), (0, 0.180)], "SteelBowl", loc=(cx + 0.140, -0.160, top + 0.012), segs=24)
    rod(b, [(cx + 0.065, -0.160, top + 0.150), (cx + 0.070, -0.160, top + 0.255), (cx + 0.210, -0.160, top + 0.255), (cx + 0.215, -0.160, top + 0.150)], 0.0080, "BlackPlastic", bend=0.04)
    b.tube([(cx + 0.225, -0.170, top + 0.075), (cx + 0.262, -0.176, top + 0.110), (cx + 0.288, -0.180, top + 0.150)], 0.0125, "SteelBowl", segs=8, step=0.02)
    # The mitt on its hook, and the egg timer.
    rounded(b, (0.130, 0.030, 0.200), (left - 0.110, -d + 0.004, 0.560), "OilCloth", r=0.014)
    m.marker("Text_Oven", (cx, -0.607, 0.300))
    save(m, "sipp_kitchen_line")


def _buns(b, x, y, z, nx, ny, dx, dy, seed, mat, r=0.042):
    rng = random.Random(seed)
    for i in range(nx):
        for j in range(ny):
            px, py = x + (i - (nx - 1) / 2) * dx + rng.uniform(-0.007, 0.007), y + (j - (ny - 1) / 2) * dy + rng.uniform(-0.007, 0.007)
            k = r * rng.uniform(0.90, 1.12)
            b.lathe([(k * 0.86, 0), (k, 0.010), (k * 0.80, 0.030), (k * 0.52, 0.034), (k * 0.50, 0.030), (k * 0.26, 0.036), (0, 0.040)], mat, loc=(px, py, z), segs=12)
            for _ in range(5):
                a, q = rng.uniform(0, 6.28), k * rng.uniform(0.15, 0.62)
                b.box((0.0036, 0.0036, 0.0030), (px + q * math.cos(a), py + q * math.sin(a), z + 0.0350), "PearlSugar", rot=(20, 30, rng.uniform(0, 90)), bevel=0.0)


@model
def sipp_kitchen_upper():
    """The cupboards over it and the fan. On the one nearest the door, a list of who may not have milk. Origin on the wall, at their lower edge."""
    m = kit.Model("SippKitchenUpper")
    b = m.root
    w, h, d = 3.70, 0.72, 0.33
    hood = (-0.90, -0.30)
    for a, c, count in ((-w / 2, hood[0], 2), (hood[1], w / 2, 5)):
        b.box((c - a, d - 0.018, h), ((a + c) / 2, -(d - 0.018) / 2, h / 2), "KitchenDoor", bevel=0.001)
        for i in range(count):
            x0, x1 = a + (c - a) * i / count, a + (c - a) * (i + 1) / count
            b.box((x1 - x0 - 0.006, 0.018, h - 0.006), ((x0 + x1) / 2, -d + 0.009, h / 2), "KitchenDoor", bevel=0.003)
            b.box((0.014, 0.020, 0.095), (x1 - 0.045 if i % 2 == 0 else x0 + 0.045, -d - 0.010, 0.085), "SippBeechWorn", bevel=0.004, segs=2)
    b.box((hood[1] - hood[0] - 0.004, 0.440, 0.075), ((hood[0] + hood[1]) / 2, -0.220, 0.160), "FridgeWhite", bevel=0.006, segs=2)
    b.box((hood[1] - hood[0] - 0.060, 0.300, 0.004), ((hood[0] + hood[1]) / 2, -0.220, 0.1210), "SippSteel", bevel=0.0)
    b.box((0.150, 0.060, 0.006), ((hood[0] + hood[1]) / 2, -0.370, 0.1200), "OpalWarm", bevel=0.001)
    b.box((hood[1] - hood[0] - 0.006, d - 0.018, h - 0.205), ((hood[0] + hood[1]) / 2, -(d - 0.018) / 2, 0.202 + (h - 0.205) / 2), "KitchenDoor", bevel=0.002)
    # On top: the big pot, the crispbread's tin, the iron for waffles.
    b.lathe([(0, 0), (0.150, 0), (0.156, 0.010), (0.156, 0.200), (0.150, 0.205), (0, 0.215)], "SteelBowl", loc=(1.10, -0.170, h), segs=24)
    b.lathe([(0, 0), (0.120, 0), (0.120, 0.230), (0.124, 0.232), (0.124, 0.262), (0, 0.262)], "SippWine", loc=(-1.40, -0.170, h), segs=24)
    b.box((0.210, 0.0008, 0.297), (1.480, -d - 0.0008, 0.400), "CopyPaper", rot=(0, 1.2, 0), bevel=0.0)
    m.marker("Text", (1.480, -d - 0.0018, 0.400), rot=(0, 1.2, 0))
    b.text("FL\u00c4KT", 0.012, (hood[0] + 0.070, -0.4406, 0.160), "PrintDark", bold=True)
    save(m, "sipp_kitchen_upper")


@model
def sipp_fridge():
    """The refrigerator, with a magnet from every place somebody has been."""
    m = kit.Model("SippFridge")
    b = m.root
    w, d, h = 0.60, 0.60, 1.85
    white = "FridgeWhite"
    b.box((w, d - 0.055, h - 0.05), (0, 0.0275, 0.05 + (h - 0.05) / 2), white, bevel=0.004)
    b.box((w - 0.04, d - 0.10, 0.05), (0, 0.03, 0.025), "PlinthDark", bevel=0.0)
    for z0, z1 in ((0.060, 0.640), (0.650, h - 0.004)):
        b.box((w, 0.050, z1 - z0), (0, -d / 2 + 0.025, (z0 + z1) / 2), white, bevel=0.012, segs=3)
    for z0, z1 in ((0.420, 0.600), (0.690, 1.020)):
        b.tube(fillet([(w / 2 - 0.055, -d / 2 + 0.002, z0), (w / 2 - 0.055, -d / 2 - 0.040, z0), (w / 2 - 0.055, -d / 2 - 0.040, z1), (w / 2 - 0.055, -d / 2 + 0.002, z1)], 0.02, 4), 0.0095, "SippSteel", segs=10, smooth=False)
    y = -d / 2 - 0.0006
    b.box((0.210, 0.0010, 0.297), (-0.090, y, 1.420), "CopyPaper", rot=(0, -1.4, 0), bevel=0.0)
    b.box((0.148, 0.0010, 0.105), (-0.120, y, 1.180), "CardSunsetH", rot=(0, 3.0, 0), bevel=0.0)
    b.box((0.100, 0.0010, 0.150), (0.080, y, 1.620), "SippTowelYellow", rot=(0, -5, 0), bevel=0.0)
    m.marker("Text", (-0.090, y - 0.0012, 1.420), rot=(0, -1.4, 0))
    for i, (x, z, mat) in enumerate(((-0.090, 1.548, "PrintRed"), (-0.120, 1.222, "SugarBlue"), (0.080, 1.682, "SippExit"), (0.120, 1.300, "TeamYellow"), (0.030, 1.080, "SippAnemone"), (0.160, 1.470, "PetalRed"))):
        b.box((0.026 + 0.004 * (i % 3), 0.006, 0.020 + 0.006 * (i % 2)), (x, y - 0.003, z), mat if mat != "SippExit" else "FormGreen", rot=(0, 13 * i - 30, 0), bevel=0.002)
    save(m, "sipp_fridge")


@model
def sipp_kitchen_table():
    """The table where the baking is done, with an oilcloth. Dough that has been rolled out and cut half way, a tray that is full, flour on more than the table."""
    m = kit.Model("SippKitchenTable")
    b = m.root
    w, d, h = 1.40, 0.80, 0.74
    b.box((w, d, 0.030), (0, 0, h - 0.017), "SippBeechPale", bevel=0.004)
    b.box((w + 0.006, d + 0.006, 0.002), (0, 0, h - 0.001), "OilClothPale", bevel=0.0)
    for x in (-w / 2 - 0.004, w / 2 + 0.004):
        b.box((0.002, d + 0.006, 0.120), (x, 0, h - 0.060), "OilClothPale", bevel=0.0)
    for y in (-d / 2 - 0.004, d / 2 + 0.004):
        b.box((w + 0.006, 0.002, 0.120), (0, y, h - 0.060), "OilClothPale", bevel=0.0)
    for i in range(12):
        b.box((0.012, d + 0.012, 0.0008), (-w / 2 + 0.058 + i * 0.1167, 0, h + 0.0002), "OilCloth", bevel=0.0)
        b.box((0.012, 0.0008, 0.118), (-w / 2 + 0.058 + i * 0.1167, -d / 2 - 0.0054, h - 0.060), "OilCloth", bevel=0.0)
    for i in range(7):
        b.box((w + 0.012, 0.012, 0.0008), (0, -d / 2 + 0.056 + i * 0.1147, h + 0.0004), "OilCloth", bevel=0.0)
    for x in (-w / 2 + 0.06, w / 2 - 0.06):
        for y in (-d / 2 + 0.06, d / 2 - 0.06):
            b.lathe([(0.020, 0), (0.026, 0.60), (0.026, h - 0.03)], "SippBeechPale", loc=(x, y, 0), segs=12)
    rng = random.Random(11)
    # Flour where the pin has been, thin at its edge.
    for r, dz in ((0.300, 0.0009), (0.240, 0.0012)):
        ring = [(0.12 + (r + rng.uniform(-0.03, 0.03)) * 1.15 * math.cos(a), -0.05 + (r * 0.80 + rng.uniform(-0.02, 0.02)) * math.sin(a), h + dz) for a in [2 * math.pi * k / 26 for k in range(26)]]
        b.poly(ring, "Flour")
    # The dough, folded, cut in strips, five of them already twisted.
    b.box((0.300, 0.260, 0.010), (0.16, -0.05, h + 0.0060), "Dough", rot=(0, 0, 3), bevel=0.004, segs=2)
    for i in range(9):
        b.box((0.0016, 0.256, 0.0006), (0.036 + i * 0.030, -0.045 - 0.0016 * i, h + 0.0113), "BunBrown", rot=(0, 0, 3), bevel=0.0)
    for i in range(3):
        b.tube([(-0.075 + 0.036 * i, -0.170, h + 0.010), (-0.080 + 0.036 * i, -0.100, h + 0.013), (-0.072 + 0.036 * i, -0.030, h + 0.009)], 0.0085, "Dough", segs=7, step=0.03)
    # The pin, across the corner. The bag, open. Cinnamon and sugar in a cup. A tray of what is done.
    b.xform = Matrix.Translation((0.36, 0.215, h + 0.030)) @ Matrix.Rotation(math.radians(-16), 4, "Z")
    b.cyl(0.0285, 0.250, (-0.125, 0, 0), "SippBeechPale", rot=(0, 90, 0), segs=16, bevel=0.004)
    for s in (-1, 1):
        b.cyl(0.0120, 0.085, (s * 0.125 + (0 if s > 0 else -0.085), 0, 0), "SippBeechWorn", rot=(0, 90, 0), segs=10, bevel=0.004)
    b.xform = Matrix.Translation((0.560, -0.180, h)) @ Matrix.Rotation(math.radians(12), 4, "Z")
    b.box((0.125, 0.085, 0.190), (0, 0, 0.095), "FlourBag", bevel=0.010, segs=2)
    b.box((0.110, 0.070, 0.004), (0, 0, 0.1915), "Flour", bevel=0.0)
    b.text("VETEMJ\u00d6L", 0.0165, (0, -0.0430, 0.120), "SippWine", bold=True)
    b.text("2 kg", 0.0140, (0, -0.0430, 0.090), "SippWine")
    b.xform = HOME
    b.lathe([(0, 0), (0.040, 0), (0.046, 0.060), (0.042, 0.060), (0.038, 0.046), (0, 0.046)], "SippTowelBlue", loc=(0.430, -0.060, h), segs=18)
    b.cyl(0.0385, 0.002, (0.430, -0.060, h + 0.046), "BunBrown", segs=14)
    b.box((0.420, 0.330, 0.004), (-0.440, 0.080, h + 0.004), "PlinthDark", bevel=0.001)
    for sx, sy, x, y in ((0.420, 0.004, 0, 0.163), (0.420, 0.004, 0, -0.163), (0.004, 0.330, 0.208, 0), (0.004, 0.330, -0.208, 0)):
        b.box((sx, sy, 0.018), (-0.440 + x, 0.080 + y, h + 0.012), "PlinthDark", bevel=0.001)
    _buns(b, -0.440, 0.080, h + 0.006, 4, 3, 0.098, 0.104, 3, "BunBrown")
    # Two cups with the coffee gone cold, and a plate with half a bun.
    for x, y in ((-0.300, -0.285), (-0.560, -0.300)):
        b.lathe([(0, 0), (0.060, 0.002), (0.074, 0.010), (0.072, 0.012), (0, 0.006)], "EnamelWhite", loc=(x, y, h), segs=20)
        b.lathe([(0, 0), (0.026, 0), (0.040, 0.054), (0.037, 0.054), (0.030, 0.034), (0, 0.034)], "EnamelWhite", loc=(x, y, h + 0.008), segs=18)
        b.cyl(0.0315, 0.0006, (x, y, h + 0.044), "Coffee", segs=14)
    save(m, "sipp_kitchen_table")


@model
def sipp_kitchen_things():
    """On the window sill: herbs in tins and a radio. In room coordinates of the window: origin on the sill, in the middle, the glass at +Y."""
    m = kit.Model("SippKitchenThings")
    b = m.root
    geranium(b, -0.420, 0.02, 0, 31, 0.9, flowers=(2,))
    rng = random.Random(9)
    for x, mat in ((-0.150, "SteelBowl"), (0.020, "SippTowelYellow")):
        b.cyl(0.044, 0.095, (x, 0.02, 0), mat, segs=18)
        for i in range(34):
            a, r = rng.uniform(0, 6.28), rng.uniform(0.0, 0.042)
            px, py, high = x + r * math.cos(a), 0.02 + r * math.sin(a), rng.uniform(0.05, 0.13)
            lean = rng.uniform(0.0, 0.03)
            tip = (px + lean * math.cos(a), py + lean * math.sin(a), 0.095 + high)
            pts = [(px - 0.003, py, 0.094), (px + 0.003, py, 0.094), (tip[0] + 0.006, tip[1], tip[2] - 0.015), tip, (tip[0] - 0.006, tip[1], tip[2] - 0.015)]
            b.poly(pts, "LeafGreen" if i % 3 else "LeafPale")
            b.poly(pts[::-1], "LeafGreen")
    b.box((0.210, 0.070, 0.130), (0.350, 0.02, 0.067), "SippWine", bevel=0.010, segs=2)
    b.box((0.110, 0.004, 0.090), (0.310, -0.0160, 0.070), "PlinthDark", bevel=0.002)
    b.box((0.056, 0.003, 0.030), (0.410, -0.0160, 0.090), "SippStamen", bevel=0.001)
    b.lathe([(0, 0.014), (0.013, 0.013), (0.015, 0.0)], "SippTrim", loc=(0.410, -0.0150, 0.045), rot=(90, 0, 0), segs=14)
    rod(b, [(0.440, 0.040, 0.128), (0.300, 0.050, 0.420)], 0.0018, "Chrome", segs=6)
    save(m, "sipp_kitchen_things")


# ------------------------------------------------------------------------ outside
@model
def sipp_outside():
    """The garden in January: birches, a bird table by the end window, a hedge, the slope down to the town and the wood behind it.
    The ground is 0.55 m under the floor and falls away to the south-east. In room coordinates."""
    m = wild.Mesh("Outside", 71)
    c = wild.C
    snow = c["snow"]

    def ground(x, z):
        far = max(0.0, -z - 20.0)
        fall = 0.055 * far + 0.0010 * far * far if far < 60 else 0.055 * 60 + 3.6 + 0.02 * (far - 60)
        rise = 0.25 * max(0.0, -x - 14.0) ** 0.9 * 0.12
        return -0.55 - fall + rise + 0.22 * (wild.noise(x * 0.35, z * 0.35, 5) - 0.5) + 0.05 * (wild.noise(x * 1.7, z * 1.7, 9) - 0.5)
    xs = [-70, -52, -40, -30, -23, -18, -15, -12.5, -10.5, -9, -7.55, -5.55, -4, -2.6, -1.4, 0, 1.4, 2.6, 4, 5.52, 7, 9, 11, 14, 18, 24, 32, 44, 60]
    zs = [30, 22, 17, 13, 10.5, 8.42, 7, 5, 3, 1, -1.5, -4, -6.5, -9, -11.5, -14.32, -15.4, -16.6, -18, -19.6, -21.5, -24, -27, -31, -36, -43, -52, -64, -82]

    for j in range(len(zs) - 1):
        for i in range(len(xs) - 1):
            x0, x1, z0, z1 = xs[i], xs[i + 1], zs[j], zs[j + 1]
            mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
            if -14.32 < mz < 8.42 and -5.5 < mx < 5.5:
                continue
            corners = [(x0, ground(x0, z0), z0), (x1, ground(x1, z0), z0), (x1, ground(x1, z1), z1), (x0, ground(x0, z1), z1)]
            tint = [wild.shade(snow, 0.93 + 0.10 * wild.noise(px * 0.6, pz * 0.6, 3)) for px, _, pz in corners]
            m.face(corners, tint, hold=0.6, smooth=True)
    # The path somebody has shovelled from the front door, with its two banks.
    for k in range(8):
        z = 7.2 + k * 1.1
        m.box((0.05 * math.sin(k), ground(0, z) + 0.05, z + 0.5), (1.3, 0.10, 1.12), wild.shade(c["grit"], 1.5), hold=0.0)
        for s in (-1, 1):
            m.box((s * (0.95 + 0.06 * math.sin(k * 2 + s)), ground(0, z) + 0.14, z + 0.5), (0.55, 0.32, 1.16), snow, yaw=4 * math.sin(k * 3), lean=(s * 0.02, 0), hold=0.9, foot=0.85)
    # Birches: three together to the left of the window's middle and one alone on the right.
    for k, (x, z, high, lean) in enumerate(((-3.4, -21.5, 7.4, 0.10), (-4.4, -23.0, 8.2, -0.05), (-2.9, -24.4, 6.6, 0.16), (4.6, -24.5, 7.8, -0.10))):
        y = ground(x, z)
        top = (x + lean * high * 0.35, y + high * 0.42, z)
        m.stick((x, y - 0.1, z), top, 0.105, 0.075, c["birch"], sides=7)
        for q in range(7):
            t = 0.08 + 0.12 * q
            m.box((x + (top[0] - x) * t + 0.07 * math.cos(q * 2.2), y + (top[1] - y) * t, z + 0.085), (0.085, 0.035, 0.02), wild.shade(c["bark"], 0.7), yaw=20 * math.sin(q))
        wild.bare_tree(m, top, (lean, 1.0, 0.0), high * 0.20, 0.072, 5, 80 + k, bend=0.42, least=0.009)
    # The bird table, on a post, with a roof and seed, five metres out from the glass.
    x, z = 1.15, -18.6
    y = ground(x, z)
    m.box((x, y + 0.70, z), (0.075, 1.45, 0.075), c["wood_old"])
    m.box((x, y + 1.43, z), (0.62, 0.030, 0.46), c["wood"])
    for sx in (-0.27, 0.27):
        for sz in (-0.19, 0.19):
            m.box((x + sx, y + 1.58, z + sz), (0.03, 0.28, 0.03), c["wood_old"])
    for s in (-1, 1):
        m.face([(x - 0.40, y + 1.70, z + s * 0.33), (x + 0.40, y + 1.70, z + s * 0.33), (x + 0.40, y + 1.90, z), (x - 0.40, y + 1.90, z)], snow, 0.8)
    m.face([(x - 0.40, y + 1.70, z + 0.33), (x - 0.40, y + 1.90, z), (x - 0.40, y + 1.70, z - 0.33)], c["wood_old"])
    m.face([(x + 0.40, y + 1.70, z + 0.33), (x + 0.40, y + 1.90, z), (x + 0.40, y + 1.70, z - 0.33)], c["wood_old"])
    m.box((x + 0.05, y + 1.455, z + 0.05), (0.30, 0.02, 0.20), c["straw"])
    # A bench nobody has sat on since October, under its own height of snow.
    x, z = -1.7, -19.4
    y = ground(x, z)
    for s in (-0.6, 0.6):
        m.box((x + s, y + 0.21, z), (0.06, 0.42, 0.40), c["wood_old"], yaw=12)
    m.box((x, y + 0.45, z), (1.5, 0.05, 0.42), c["wood"], yaw=12)
    m.box((x, y + 0.56, z), (1.44, 0.20, 0.40), snow, yaw=12, hold=0.9, foot=0.85)
    m.box((x - 0.05, y + 0.80, z - 0.24), (1.5, 0.12, 0.04), c["wood"], yaw=12)
    # The hedge on the west side, that the day room and the kitchen look at, and a flagpole's foot.
    wild.hedge(m, [(-14.5, ground(-14.5, -6), -6.0), (-14.2, ground(-14.2, 0), 0.0), (-14.4, ground(-14.4, 6), 6.0), (-14.0, ground(-14.0, 12), 12.0)], 1.35, 0.9, 5, dense=36, snow=0.7)
    for k, (px, pz, high) in enumerate(((-17.5, 3.0, 8.5), (-19.5, 8.5, 9.5), (-18.0, -4.5, 7.8), (12.5, -2.5, 8.6), (14.0, -6.5, 9.4), (11.0, 1.5, 7.2))):
        wild.spruce(m, px, ground(px, pz) - 0.1, pz, high, high * 0.23, 40 + k, snow=0.75)
    # South, where the day room's third window looks: the road behind a wall of ploughed snow, a hedge, a lamp post, and the neighbours.
    for k in range(17):
        x = -26 + k * 2.6
        if abs(x) > 2.2:
            m.box((x, ground(x, 19.6) + 0.30, 19.6 + 0.3 * math.sin(k * 1.7)), (2.9, 0.75 + 0.22 * math.sin(k * 2.3), 1.5), snow, yaw=7 * math.sin(k * 2.9), hold=0.9, foot=0.72)
    wild.hedge(m, [(-22.0, ground(-22, 25), 25.0), (-12.0, ground(-12, 25.4), 25.4), (-3.5, ground(-3.5, 25), 25.0)], 1.5, 1.0, 9, dense=26, snow=0.8)
    x, z = -8.6, 18.2
    m.stick((x, ground(x, z) - 0.1, z), (x, ground(x, z) + 6.0, z), 0.075, 0.05, c["wood_old"], 8)
    m.stick((x, ground(x, z) + 5.9, z), (x + 0.2, ground(x, z) + 6.15, z + 1.3), 0.032, 0.028, c["wood_old"], 6)
    m.box((x + 0.22, ground(x, z) + 6.12, z + 1.5), (0.22, 0.12, 0.55), c["white"], lean=(0.0, 0.0))
    for k, (px, pz, high) in enumerate(((-16.5, 21.5, 7.6), (-2.2, 28.5, 9.2), (4.5, 27.0, 7.8), (-25.0, 30.0, 10.5))):
        wild.spruce(m, px, ground(px, pz) - 0.1, pz, high, high * 0.23, 60 + k, snow=0.75)
    # The house on the other side of the hedge, and the town below: roofs with snow, smoke from none of them.
    for px, pz, yaw, wide, deep, wall in ((-27, 3, 82, 9, 7, "ochre"), (-13, -46, 12, 9, 7, "red"), (6, -50, -8, 10, 7, "white"), (17, -44, 24, 9, 7, "ochre"), (-3, -60, 4, 11, 7, "red_old"), (24, -58, -14, 10, 7, "red"), (24, -4, -86, 10, 7, "red_old"),
                                            (-19, 37, 184, 10, 7, "red"), (-7, 39, 176, 9, 7, "ochre"), (6, 36, 190, 9, 7, "white")):
        start = len(m.verts)
        wild.far_house(m, px, pz, yaw, wide, deep, wall)
        y = ground(px, pz) - 0.1
        m.verts[start:] = [(a, b + y, d) for a, b, d in m.verts[start:]]
    # And the wood on the far side of the river.
    wood = wild.shade(c["far"], 1.0)
    rng = random.Random(3)
    for row, (dist, high, shade) in enumerate(((78, 9.0, 1.25), (92, 16.0, 1.6))):
        previous = None
        for i in range(90):
            a = math.radians(-78 + 156 * i / 89)
            px, pz = dist * math.sin(a), -dist * math.cos(a)
            foot = ground(px * 0.4, max(pz, -82)) - 2.0
            top = foot + high * (0.72 + 0.34 * wild.noise(i * 0.31, row * 7.0, 4) + 0.10 * rng.random())
            if previous:
                (qx, qz, qf, qt) = previous
                mid = ((px + qx) / 2, max(top, qt) + rng.uniform(0.4, 1.6), (pz + qz) / 2)
                m.face([(qx, qf, qz), (px, foot, pz), (px, top, pz), mid, (qx, qt, qz)], wild.shade(wood, shade), 0.25)
            previous = (px, pz, foot, top)
    # A darker line of wood behind the neighbours, so that the sky does not begin at their fence.
    previous = None
    for i in range(40):
        a = math.radians(108 + 144 * i / 39)
        px, pz = 62 * math.sin(a), -62 * math.cos(a) + 6
        top = 7.5 + 4.0 * wild.noise(i * 0.43, 2.0, 11) + 1.2 * rng.random()
        if previous:
            (qx, qz, qt) = previous
            m.face([(qx, -2, qz), (px, -2, pz), (px, top, pz), ((px + qx) / 2, max(top, qt) + rng.uniform(0.4, 1.5), (pz + qz) / 2), (qx, qt, qz)][::-1], wild.shade(wood, 1.2), 0.25)
        previous = (px, pz, top)
    wild.save([(m, "Outside")], "SippOutside", os.path.join(OUT, "sipp_outside.glb"))


kit.MATERIALS.update({
    "WheelGreyR": ("#8D8F90", 0.0, 0.6, 0.0, 1.0),
    "WovenPaleH": ("#CDBF9C", 0.0, 0.97, 0.0, 1.0),
    "CardSunsetH": ("#C98A5A", 0.0, 0.35, 0.0, 1.0),
})

if __name__ == "__main__":
    house.run(MAKERS)
