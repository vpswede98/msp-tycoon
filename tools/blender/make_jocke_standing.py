"""Jocke on his feet, outside the garage in the night. Exports one model.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_jocke_standing.py

jocke_indoors.glb    The same without what he only wears outside at night: the coat, the gloves and the head torch.
                     He stands like that in the new office in May.
jocke_standing.glb   Root object: JockeStanding (no mesh of its own). Front faces -Y. The origin
                     is on the ground between his feet.

The same man as in make_friend.py: his head, hat, glasses and beard are not made again here but
taken out of that script as it runs, so a change to them shows in both. The jacket, the fleece,
the jeans and the boots are the ones he always wears.

Over them he has thrown an army surplus winter coat: grey canvas with the sheepskin on the inside,
bought cheap when the stores were emptied, and never once closed over his belly. Work gloves,
because diesel does not wash off. A head torch on a strap over the hat. One trouser leg went into
the boot and one did not.

There is no skeleton. These objects turn round their own origins, and
game/friend/jocke_standing_view.gd puts them together again:
  Torso                   coat, jacket, fleece, neck. Origin at the hips.
  Head, LampGlass         origin at the base of the skull, both.
  UpperArmL, UpperArmR    origin at the shoulder.
  ForearmL, ForearmR      origin at the elbow.
  HandL, HandR            gloves, half closed. Origin at the wrist.
  ThighL, ThighR          origin at the hip.
  ShinL, ShinR            origin at the knee.
  BootL, BootR            origin at the ankle.
Markers: Eyes, Speech, LampLight, GripL and GripR (the middle of what a hand is closed round).

His left is +X, because he faces -Y.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

# make_friend.py builds the sitting man when it is loaded. Keep him, and do not write his file.
_seated = []
_export = kit.Model.export
kit.Model.export = lambda self, path: _seated.append(self)
import make_friend as friend  # noqa: E402
kit.Model.export = _export
from make_friend import at, loft, orient, oval, prism, ring, slab, solid  # noqa: E402

CANVAS = {"dust": 0.0, "speckle": 0.34, "rough_var": 0.12, "grain_depth": 0.0002, "grain_scale": 900.0}
WOOL = {"dust": 0.0, "speckle": 0.5, "grain_depth": 0.0004, "grain_scale": 420.0}
# name: (colour, roughness, extra parameters for surface.gdshader)
CLOTH = {
    "JockeCoat": ("#7C7A69", 0.93, CANVAS),
    "JockeCoatWorn": ("#969380", 0.95, CANVAS),
    "JockeCoatOil": ("#4B4639", 0.75, CANVAS),
    "JockeCoatWool": ("#B4A88C", 0.97, WOOL),
    "JockeGlove": ("#94794F", 0.9, {"dust": 0.0, "speckle": 0.25, "rough_var": 0.25, "grain_depth": 0.00018, "grain_scale": 600.0}),
    "JockeGloveCuff": ("#3F4A52", 0.9, CANVAS),
}
for _name, (_colour, _rough, _extra) in CLOTH.items():
    kit.MATERIALS[_name] = (_colour, 0.0, _rough, 0.0, 1.0)
kit.MATERIALS["JockeLampGlass"] = ("#DDE6E4", 0.0, 0.2, 0.0, 1.0)

OUT = kit.out_dir(sys.argv)
MATERIAL_OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "materials"))


def write_materials():
    """The same .tres files tools/godot/make_materials.py writes for everything else."""
    for name, (colour, rough, extra) in CLOTH.items():
        rgb = tuple(int(colour[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
        params = {"roughness": rough, "metallic": 0.0}
        params.update(extra)
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
                 '[ext_resource type="Shader" path="res://game/materials/shaders/surface.gdshader" id="1"]', "",
                 "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")',
                 "shader_parameter/albedo = Color(%.4f, %.4f, %.4f, 1)" % rgb]
        lines += ["shader_parameter/%s = %r" % (k, float(v)) for k, v in params.items()]
        with open(os.path.join(MATERIAL_OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")


# What the coat's parts are when he has left it in the garage: the green jacket, and his own hands.
INDOORS = {"JockeCoat": "FriendJacket", "JockeCoatWorn": "FriendJacket", "JockeCoatOil": "FriendJacket", "JockeCoatWool": "FriendJacketTrim",
           "JockeGlove": "FriendSkin", "JockeGloveCuff": "FriendJacketTrim"}

HIP = 0.93          # where the body turns over the legs
NECK = 0.612        # above that, as when he sits


def coat_ring(z, belly, jacket_l, jacket_r, front, side, back, spine, lip=0.030, **how):
    """Fourteen corners seen from above, starting at his right end of what the coat does not cover.
    Side 0 is the fleece (or the jeans), 1 and 13 the green jacket, 2 and 12 the coat's thick
    edge, 3 to 11 the coat with 7 straight behind."""
    (bx, bf), (lx, lf), (rx, rf) = belly, jacket_l, jacket_r
    shape = [(-bx, -bf), (bx, -bf), (lx, -lf), (lx + 0.014, -lf - lip), front, side, back, spine,
             (-spine[0], spine[1]), (-back[0], back[1]), (-side[0], side[1]), (-front[0], front[1]),
             (-rx - 0.014, -rf - lip), (-rx, -rf)]
    return ring(shape, z, **how)


def make_jocke(indoors=False):
    m = kit.Model("JockeStanding")

    def part(name, pivot):
        p = m.part(name, weighted=False)
        p.pivot = tuple(pivot)
        return p

    # --- Body. Upright he carries the belly in front of him and leans back to balance it.
    hips = Vector((0.0, 0.0, HIP))
    torso = part("Torso", hips)
    # what the coat covers, from its hem at mid-thigh to the top of the collar
    frame = Matrix.Translation(hips) @ kit._matrix((0, 0, 0), (-2.0, -1.8, 0.0))
    torso.xform = frame
    rings = [
        coat_ring(-0.268, (0.100, 0.118), (0.138, 0.128), (0.150, 0.126), (0.258, -0.182), (0.332, 0.006), (0.262, 0.150), (0.115, 0.190), roll=0.05),
        coat_ring(-0.244, (0.102, 0.122), (0.142, 0.132), (0.154, 0.130), (0.268, -0.190), (0.340, 0.006), (0.268, 0.152), (0.117, 0.192), roll=0.05),
        coat_ring(-0.046, (0.120, 0.168), (0.168, 0.176), (0.186, 0.172), (0.284, -0.208), (0.344, 0.004), (0.264, 0.146), (0.112, 0.178)),
        coat_ring(-0.040, (0.134, 0.276), (0.176, 0.246), (0.196, 0.238), (0.286, -0.212), (0.344, 0.004), (0.264, 0.146), (0.112, 0.178)),
        coat_ring(0.076, (0.142, 0.330), (0.190, 0.292), (0.212, 0.282), (0.300, -0.226), (0.348, 0.002), (0.264, 0.146), (0.112, 0.174)),
        coat_ring(0.205, (0.138, 0.322), (0.182, 0.286), (0.204, 0.276), (0.292, -0.216), (0.338, 0.004), (0.262, 0.154), (0.112, 0.184)),
        coat_ring(0.335, (0.112, 0.256), (0.150, 0.228), (0.166, 0.222), (0.258, -0.170), (0.312, 0.010), (0.246, 0.162), (0.106, 0.196)),
        coat_ring(0.430, (0.078, 0.186), (0.114, 0.168), (0.126, 0.166), (0.232, -0.112), (0.296, 0.014), (0.232, 0.152), (0.100, 0.192)),
        coat_ring(0.505, (0.056, 0.124), (0.086, 0.112), (0.094, 0.110), (0.206, -0.072), (0.276, 0.018), (0.210, 0.126), (0.082, 0.168)),
        coat_ring(0.545, (0.046, 0.082), (0.072, 0.080), (0.078, 0.080), (0.120, -0.062), (0.140, 0.016), (0.112, 0.092), (0.056, 0.118), lip=0.022),
        coat_ring(0.600, (0.048, 0.078), (0.080, 0.082), (0.090, 0.080), (0.140, -0.070), (0.160, 0.018), (0.128, 0.110), (0.062, 0.138), lip=0.034, tilt=0.20, roll=-0.08),
    ]

    if indoors:
        # The jacket is thinner than the coat, and ends at the hips.
        for level, corners in enumerate(rings):
            for k in range(3, 13):
                corners[k].x *= 0.94
                # Behind it needs room for the seat of the jeans, which moves when he shifts his weight.
                corners[k].y *= 0.93 if corners[k].y < 0.05 or level > 5 else 1.10
                if level < 2:
                    corners[k].z += 0.146 - 0.010 * level
    # Under the belly the jeans end where the legs begin. The coat hangs on to mid-thigh.
    for k in (0, 1, 2, 13):
        rings[0][k].z += 0.150
        rings[1][k].z += 0.140

    def cloth(band, side):
        if side == 0:
            return "FriendJeans" if band <= 2 else "FriendFleece"
        if side in (1, 13):
            return "FriendJeans" if band <= 1 else "FriendJacketTrim" if band in (2, 3) or band >= 8 else "FriendJacket"
        if side in (2, 12) or band == 0 or band >= 9:
            return "JockeCoatWool"
        if band == 1 and side == 10:
            return "JockeCoatOil"                      # where he wipes his hands
        if band == 8 or (band == 4 and side == 4):
            return "JockeCoatWorn"                     # shoulders, and where the car door rubs
        return "JockeCoat"

    loft(torso, rings, cloth, caps=("JockeCoatWool", "JockeCoatWool"))
    # the Tallnet patch on the fleece, where it always is, and the pockets of the coat
    a, b, c, d = rings[6][0], rings[6][1], rings[7][1], rings[7][0]
    torso.xform = frame @ friend.on_quad(a, b, c, d, 0.71, 0.50, spin=-4.0, lift=0.0015)
    torso.box((0.058, 0.004, 0.030), (0, 0, 0), "FriendPatch", bevel=0.0)
    for x, tall in ((-0.0195, 0.015), (-0.0135, 0.019)):
        torso.box((0.0034, 0.0044, tall), (x, -0.0004, -0.009 + tall / 2), "FriendPatchPrint", bevel=0.0)
    torso.box((0.026, 0.0044, 0.0052), (0.0085, -0.0004, -0.0064), "FriendPatchPrint", bevel=0.0)
    for side, spin, w in ((3, 4.0, 0.082), (11, -7.0, 0.078)):
        k = (side + 1) % 14
        torso.xform = frame @ friend.on_quad(rings[1][side], rings[1][k], rings[2][k], rings[2][side], 0.56, 0.70, spin=spin)
        torso.box((w, 0.014, 0.046), (0, 0.003, 0), "JockeCoatWorn" if side == 3 else "JockeCoat", bevel=0.0)
    # the half belt across the back, with one of its two buttons left
    if not indoors:
        torso.xform = frame @ kit._matrix((0.010, 0.174, 0.085), (0, -1.5, 0))
        torso.box((0.216, 0.020, 0.050), (0, 0, 0), "JockeCoat", bevel=0.0)
        torso.box((0.020, 0.006, 0.020), (0.084, 0.011, 0), "FriendBootSole", bevel=0.0)
    torso.xform = Matrix.Identity(4)

    # --- Head: the one from the sitting man, moved up to where he has it now.
    old = next(p for p in _seated[0].parts if p.name == "Head")
    neck = at(frame, (0.0, -0.004, NECK))
    shift = neck - Vector(old.pivot)
    head = part("Head", neck)
    head.bm.free()
    head.bm, head.mats = old.bm, list(old.mats)
    for v in head.bm.verts:
        v.co += shift
    prism(torso, at(frame, (0, 0.000, 0.52)), neck + Vector((0, -0.004, 0.030)), (0.080, 0.076), (0.074, 0.072), "FriendSkin")

    skull = Matrix.Translation(neck + Vector((0.0, -0.016, 0.106))) @ kit._matrix((0, 0, 0), (5.0, 4.0, -7.0))
    hat = skull @ kit._matrix((0, 0.006, 0.031), (-23.0, 0, 3.0))
    # the head torch: a strap round the fold, slack on one side, and the lamp tipped down
    low = [hat @ v for v in ring(oval(8, 0.1075, 0.1185), 0.036, roll=0.05)]
    high = [hat @ v for v in ring(oval(8, 0.1070, 0.1180), 0.057, roll=0.05)]
    if not indoors:
        for i in range(8):
            k = (i + 1) % 8
            head.poly([low[i], low[k], high[k], high[i]], "FriendBootSole")
    # Without the torch its glass is a speck inside the hat: the view moves it with the head all the same.
    lamp = hat @ kit._matrix((-0.012, -0.122 if not indoors else 0.0, 0.050), (36.0, 0, -4.0))
    head.xform = lamp
    if not indoors:
        head.box((0.058, 0.030, 0.040), (0, -0.004, 0), "FriendHatFold", bevel=0.0)
    head.xform = Matrix.Identity(4)
    glass = part("LampGlass", neck)
    glass.xform = lamp
    glass.box((0.036, 0.006, 0.026) if not indoors else (0.004, 0.004, 0.004), (0, -0.0205, 0), "JockeLampGlass", bevel=0.0)

    # --- Arms. They cannot hang straight down past that belly, so they stand out from it.
    for side, sx, elbow, wrist in (("L", 1.0, (0.425, 0.030, 1.115), (0.436, -0.055, 0.862)),
                                   ("R", -1.0, (-0.418, 0.044, 1.105), (-0.420, -0.020, 0.848))):
        shoulder = at(frame, (sx * 0.244, 0.012, 0.450))
        elbow, wrist = Vector(elbow), Vector(wrist)
        thin = 0.90 if indoors else 1.0
        upper = part("UpperArm" + side, shoulder)
        # from the elbow up, so that the blunt end is the shoulder, sunk into the coat
        prism(upper, elbow, shoulder, (0.090 * thin, 0.092 * thin), (0.100 * thin, 0.112 * thin), "JockeCoat", side=(0, 1, 0), extend=(0.045, -0.040),
              blunt=(0.085, 0.66), caps=("JockeCoat", "JockeCoatWorn"))
        fore = part("Forearm" + side, elbow)
        along = (wrist - elbow).normalized()
        prism(fore, elbow, wrist - along * 0.050, (0.079 * thin, 0.079 * thin), (0.076 * thin, 0.076 * thin), extend=(0.030, 0.0), side=(0, 1, 0),
              mat=lambda band, s: "JockeCoatWorn" if s == 2 else "JockeCoat")
        prism(fore, wrist - along * 0.052, wrist - along * 0.018, (0.084 * thin, 0.084 * thin), (0.080 * thin, 0.080 * thin), "JockeCoatWool", side=(0, 1, 0))
        # The glove: down along the arm, palm toward his leg, half closed. X of the frame is the
        # way he faces, Y is into the palm, Z along the fingers.
        hand = part("Hand" + side, wrist)
        out = Vector((0.0, 0.0, -1.0))
        palm = Vector((-sx, 0.0, 0.0))
        across = Vector((0.0, -1.0, 0.0))
        f = Matrix.Translation(wrist) @ Matrix((across, palm, out)).transposed().to_4x4()
        slab(hand, f, [(-0.034, 0.040, 0.036, 0.0, 0.0), (0.020, 0.043, 0.034, 0.0, 0.0)], "JockeGloveCuff")
        slab(hand, f, [(0.012, 0.045, 0.024, 0.0, -0.006), (0.058, 0.056, 0.025, 0.002, -0.010), (0.092, 0.055, 0.020, 0.003, -0.004)], "JockeGlove")
        # fingers: one block bent in under
        bent = f @ Matrix.Translation((0.003, -0.006, 0.088)) @ kit._matrix((0, 0, 0), (-62.0, 0, 0))
        slab(hand, bent, [(-0.012, 0.054, 0.019, 0.0, 0.0), (0.040, 0.050, 0.015, 0.0, 0.002), (0.062, 0.044, 0.011, 0.0, 0.010)], "JockeGlove")
        thumb_a, thumb_b = f @ Vector((0.046, 0.008, 0.022)), f @ Vector((0.050, 0.050, 0.064))
        prism(hand, thumb_a, thumb_b, (0.020, 0.018), (0.015, 0.013), "JockeGlove", n=4, side=across, phase=0.5, extend=(0.010, 0.004))
        m.marker("Grip" + side, tuple(f @ Vector((0.0, 0.035, 0.070))))

    # --- Legs. Thigh and shin are stiff bars that meet at a blunt pale knee.
    for side, sx, knee_x, foot_x, foot_y, yaw in (("L", 1.0, 0.150, 0.168, -0.020, 17.0), ("R", -1.0, -0.146, -0.158, 0.028, -10.0)):
        hip = Vector((sx * 0.126, 0.012, 0.880))
        knee = Vector((knee_x, -0.030 + foot_y * 0.5, 0.500))
        ankle = Vector((foot_x, foot_y, 0.1125))
        thigh = part("Thigh" + side, hip)
        prism(thigh, hip, knee, (0.126, 0.124), (0.098, 0.096), extend=(0.010, 0.020), blunt=(0.050, 0.62), phase=0.5,
              mat=lambda band, s: "FriendJeansWorn" if band == 1 and s in (3, 4, 5) else "FriendJeans", caps=("FriendJeans", "FriendJeansWorn"))
        shin = part("Shin" + side, knee)
        d = (ankle - knee).normalized()
        if side == "L":     # stuffed into the boot
            prism(shin, knee, ankle - d * 0.076, (0.092, 0.092), (0.050, 0.050), "FriendJeans", phase=0.5, extend=(0.012, 0.0))
        else:               # over it, and wet at the bottom
            prism(shin, knee, ankle - d * 0.040, (0.092, 0.092), (0.092, 0.096), "FriendJeans", phase=0.5, extend=(0.012, 0.0))
            prism(shin, ankle - d * 0.044, ankle + d * 0.016, (0.093, 0.097), (0.096, 0.102), "FriendHatFold", phase=0.5)
        boot(part("Boot" + side, ankle), ankle, yaw, 1 if side == "R" else 0, side == "R")

    eyes = at(skull, (0.0, -0.0945, 0.0160))
    m.marker("Eyes", tuple(eyes))
    m.marker("Speech", (eyes.x, eyes.y + 0.06, eyes.z + 0.33))
    m.marker("LampLight", tuple(lamp @ Vector((0, -0.030, 0))))

    # --- Checks, printed so a bad edit shows up at once.
    every = [v.co for p in m.parts for v in p.bm.verts]
    print("JOCKE tris=%d x=%.3f..%.3f y=%.3f..%.3f z=%.4f..%.3f eyes=%.3f" % (
        sum(len(f.verts) - 2 for p in m.parts for f in p.bm.faces), min(v.x for v in every), max(v.x for v in every),
        min(v.y for v in every), max(v.y for v in every), min(v.z for v in every), max(v.z for v in every), eyes.z))
    print("JOCKE parts", {p.name: sum(len(f.verts) - 2 for f in p.bm.faces) for p in m.parts})
    if indoors:
        for p in m.parts:
            p.mats = [INDOORS.get(name, name) for name in p.mats]
    m.export(os.path.join(OUT, "jocke_indoors.glb" if indoors else "jocke_standing.glb"))


def boot(part, ankle, yaw, scuffed, covered):
    """The boots from make_friend.py: three side outlines, full in the middle, pinched at the sides."""
    part.xform = Matrix.Translation(ankle) @ kit._matrix((0, 0, 0), (0, 0, yaw))
    part.box((0.116, 0.300, 0.030), (0, -0.068, -0.0975), "FriendBootSole", bevel=0.0)
    # The shaft is narrower than the foot. Under a trouser leg it is lower too, so that nothing of it comes through.
    top, heel, front, narrow = (0.050, 0.050, -0.040, 0.66) if covered else (0.092, 0.062, -0.050, 0.80)
    side = [(0.078, -0.0825), (heel, top), (front, top), (-0.062, 0.004), (-0.168, -0.030), (-0.212, -0.054), (-0.212, -0.0825)]
    rings = []
    for x, grow, drop in ((-0.056, 0.90, 0.010), (0.0, 1.0, 0.0), (0.056, 0.90, 0.010)):
        rings.append([Vector((x * (narrow if z == top else 1.0), (y + 0.068) * grow - 0.068, -0.0825 + (z + 0.0825) * (1.0 - drop * 4.0))) for y, z in side])
    loft(part, rings, lambda band, s: "FriendBootScuff" if s == 4 or (s == 5 and band == scuffed) else "FriendBoot",
         caps=("FriendBoot", "FriendBoot"))
    if not covered:
        loft(part, [ring(oval(6, 0.078, 0.082), 0.080, shift=(0, 0.006)), ring(oval(6, 0.081, 0.085), 0.104, shift=(0, 0.006))], "FriendBootSole")
    part.xform = Matrix.Identity(4)


write_materials()
# The head is taken out of the sitting man and used up, so the second one gets a copy.
_heads = [next(p for p in _seated[0].parts if p.name == "Head")]
_spare = _heads[0].bm.copy()
make_jocke()
_heads[0].bm = _spare
make_jocke(indoors=True)
