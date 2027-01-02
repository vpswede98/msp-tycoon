"""Tomas Hedlund, 60, who does the pipes in half of Sandviken.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_tomas.py

tomas_sitting.glb  On a chair 0.45 high, forward on it, with his cap on his knee and one hand over it. The origin is on the floor under the middle of the seat.
tomas.glb          On his feet, as he stands in a door, with the cap on and an envelope in his left hand.

Lean and long, big hands, a work jacket that has been washed too often, a folding rule in the pocket on his leg. His forehead is pale down to where the cap sits.
What does not fit: a round yellow visitor's sticker from the hospital on his chest. He has forgotten that it is there.

The cap is two pieces: "Cap" on the knee and "CapOn" round the neck's own point, which the game hangs under the head. They stand with the origin on the floor between the
shoes, face -Y, their left is +X. Built as make_applicants.py builds the four.
"""
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2  # noqa: E402
import make_applicants as others  # noqa: E402
from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, Person, body_ring, cap_of_hair, chip, loft, prism, side_quad, slab, vee  # noqa: E402
from make_friend import at, on_quad, outline, ring  # noqa: E402
kit.Model.export = _export

COLOURS = {
    "TomasSkin": ("#BE8A70", 0.66, SKIN), "TomasSkinRed": ("#AC735C", 0.66, SKIN), "TomasPale": ("#D8B49E", 0.66, SKIN), "TomasLips": ("#97604F", 0.66, SKIN), "TomasHair": ("#8A8276", 0.92, HAIR),
    "TomasJacket": ("#4C5648", 0.95, CLOTH), "TomasJacketDark": ("#394136", 0.95, CLOTH), "TomasJacketWorn": ("#666F5F", 0.95, CLOTH), "TomasShirt": ("#7C3F36", 0.93, CLOTH),
    "TomasTrousers": ("#3C4048", 0.94, CLOTH), "TomasTrousersWorn": ("#555A62", 0.94, CLOTH), "TomasShoe": ("#4A3B2C", 0.8, PLAIN), "TomasSole": ("#25231F", 0.88, PLAIN),
    "TomasCap": ("#2F3B4A", 0.95, CLOTH), "TomasCapWorn": ("#4A5664", 0.95, CLOTH), "TomasRule": ("#C49A3E", 0.65, PLAIN), "TomasSticker": ("#D9B53A", 0.75, PLAIN),
    "TomasStickerInk": ("#3A3A3C", 0.8, PLAIN), "TomasSteel": ("#8C8D8A", 0.4, {"dust": 0.0, "metallic": 0.8}), "TomasEnvelope": ("#E2DCCB", 0.9, PLAIN),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
DARK = "PeopleDark"


def cap(part, frame):
    """A cloth cap with a short peak, `frame` is the middle of the head it would sit on."""
    lid = outline(0.044, 0.098, (0.076, -0.066), (0.091, 0.010), (0.085, 0.078), 0.049, 0.104)
    part.xform = frame
    loft(part, [ring(lid, z, grow=g, shift=(0, 0.004), tilt=0.06) for z, g in ((0.042, 0.99), (0.064, 1.04), (0.098, 1.00), (0.120, 0.70))], lambda band, side: "TomasCapWorn" if band == 1 and side in (0, 1) else "TomasCap", (DARK, "TomasCap"))
    slab(part, kit._matrix((0, -0.112, 0.042), (76, 0, 0)), [(-0.030, 0.046, 0.004, 0, 0), (0.026, 0.064, 0.004, 0, 0)], "TomasCap", ("TomasCapWorn", "TomasCap"))
    part.xform = Matrix.Identity(4)


def tomas(sits):
    m = Person("TomasSitting" if sits else "Tomas")
    s = 1.06
    if not sits:
        others.legs(m, s, (("L", 1.0, 0.118, -0.020, 14.0), ("R", -1.0, -0.112, 0.012, -7.0)), 0.96, "TomasTrousers", "TomasTrousersWorn", "TomasShoe", "TomasSole", 1.10)
    torso = m.piece("Torso", (0.0, 0.006, 0.985))
    rows = [
        (0.862, (0.092, 0.142, (0.178, -0.100), (0.206, 0.004), (0.172, 0.112), 0.086, 0.144), 0.000, 0.0),
        (0.915, (0.092, 0.144, (0.180, -0.100), (0.206, 0.004), (0.172, 0.112), 0.086, 0.140), 0.000, 0.0),
        (1.090, (0.090, 0.138, (0.172, -0.098), (0.196, 0.006), (0.164, 0.108), 0.082, 0.134), 0.002, 0.0),
        (1.310, (0.088, 0.134, (0.170, -0.094), (0.202, 0.010), (0.174, 0.110), 0.084, 0.142), 0.010, 0.012),
        (1.415, (0.068, 0.104, (0.156, -0.068), (0.200, 0.012), (0.174, 0.102), 0.084, 0.138), 0.010, 0.012),
        (1.482, (0.050, 0.080, (0.110, -0.052), (0.150, 0.016), (0.132, 0.086), 0.070, 0.114), 0.002, 0.0),
        (1.520, (0.045, 0.070, (0.068, -0.048), (0.080, 0.010), (0.072, 0.062), 0.044, 0.082), -0.008, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "TomasJacketDark" if band == 0 or band >= 5 else "TomasJacketWorn" if band == 4 and side in (2, 8) else "TomasJacket", (DARK, "TomasJacketDark"))
    # open half way down over a checked shirt that has gone one colour
    vee(torso, tr, [(6, 0.038), (5, 0.046), (4, 0.040), (3, 0.030), (3, 0.35)], "TomasShirt", lift=0.004)
    for band, up in ((1, 0.35), (2, 0.20), (2, 0.70)):
        chip(torso, on_quad(*side_quad(tr, band, 0), 0.54, up), 0.012, 0.012, 0.004, "TomasSteel")
    for side, spin in ((1, 2.0), (8, -2.0)):
        pocket = on_quad(*side_quad(tr, 3, side), 0.50, 0.24, spin=spin)
        chip(torso, pocket, 0.082, 0.084, 0.008, "TomasJacketDark")
        chip(torso, pocket @ Matrix.Translation((0, 0, 0.026)), 0.086, 0.026, 0.012, "TomasJacket")
    # the pad with his hours is in this one, and only its edge is seen
    chip(torso, on_quad(*side_quad(tr, 3, 8), 0.42, 0.62, spin=-4.0), 0.052, 0.040, 0.007, "TomasEnvelope")
    # the visitor's sticker, put on askew by somebody else
    sticker = on_quad(*side_quad(tr, 3, 1), 0.46, 0.86, spin=9.0)
    chip(torso, sticker, 0.050, 0.050, 0.0022, "TomasSticker")
    for z, w in ((0.010, 0.030), (0.000, 0.034), (-0.010, 0.022)):
        chip(torso, sticker @ Matrix.Translation((0, 0, z)), w, 0.0040, 0.0034, "TomasStickerInk")
    neck = Vector((0.0, -0.044, 1.580))
    prism(torso, (0, -0.012, 1.485), neck + Vector((0, -0.004, 0.030)), (0.054, 0.055), (0.050, 0.054), "TomasSkin")
    if not sits:
        left = others.arm(m, "L", (0.176, 0.014, 1.436), (0.254, 0.020, 1.166), (0.168, -0.196, 1.076), (-0.50, -0.80, -0.10), (0.46, -0.40, 0.80), (-0.4, 0.2, 0.9), (30, 44), "TomasJacket", "TomasJacketDark", "TomasSkin", "TomasSkinRed", 1.02, 1.20)
        others.arm(m, "R", (-0.176, 0.014, 1.434), (-0.246, 0.050, 1.146), (-0.250, -0.004, 0.872), (0.02, -0.08, -1.0), (-1.0, -0.1, 0.0), (0, -1, 0), (24, 34), "TomasJacket", "TomasJacketDark", "TomasSkin", "TomasSkinRed", 1.02, 1.20)
        held = [p for p in m.parts if p.name == "HandL"][0]
        slab(held, kit._matrix((0.074, -0.300, 1.078), (62, 0, 26)), [(-0.057, 0.081, 0.0022, 0, 0), (0.057, 0.081, 0.0022, 0, 0)], "TomasEnvelope", ("TomasEnvelope", "TomasEnvelope"))
        del left
    h, skull, face = others.head(m, neck, (3.0 if sits else -4.0, -5.0 if sits else 0.0, -3.0), "TomasSkin", "TomasSkinRed", "TomasLips", "TomasHair", (0.96, 1.04), 0.94, 0.0068, (0.0380, -0.0620, 1))
    face.nose((0.001, 0.003, 0.016), (-0.001, 0.036, -0.026), (0.018, 0.0, -0.036), (-0.018, 0.0, -0.036), "TomasSkin", "TomasSkinRed")
    # pale where the cap sits, and the marks from having looked up under sinks for forty years
    face.put(0.0860, 0.0170, 0.0, 0.0510, "TomasPale", out=0.0024)
    for sx in (1, -1):
        face.put(0.0250, 0.0050, sx * 0.0300, 0.0145, "TomasSkin", spin=sx * -11, out=0.0044)
        face.line(0.0220, 0.0018, sx * 0.0310, -0.0080, "TomasSkinRed", spin=sx * 12, out=0.0024)
        face.line(0.0300, 0.0018, sx * 0.0300, -0.0420, "TomasSkinRed", spin=sx * 58, out=0.0022)
    cut = outline(0.038, 0.090, (0.068, -0.058), (0.082, 0.010), (0.077, 0.072), 0.046, 0.096)
    cap_of_hair(h, cut, (0.062, 0.062, 0.046, 0.004, -0.030, -0.052, -0.052, -0.028, 0.008, 0.046), [ring(cut, 0.084, grow=0.96, shift=(0, 0.004)), ring(cut, 0.106, grow=0.72, shift=(0, 0.006))], "TomasHair", "TomasHair")
    cap(m.piece("CapOn", neck), skull)
    face_at = at(skull, (0.0, -0.090, 0.008))
    if not sits:
        m.finish(face_at, (0, -0.18, 1.27), 1.825, "tomas.glb")
        return
    # Forward on the seat, his back not on the chair: he sits as somebody who has not been asked to stay. One foot is under him.
    by = 0.418
    others.down(m, by)
    low = others.seat(m, 0.98, (("L", 1.0, (0.150, -0.436, 0.536), (0.166, -0.470), 9.0), ("R", -1.0, (-0.142, -0.420, 0.530), (-0.150, -0.330), -12.0)), "TomasTrousers", "TomasTrousersWorn", "TomasShoe", "TomasSole", 1.10)
    # the folding rule, in the pocket on his right leg
    slab(low, kit._matrix((-0.206, -0.215, 0.540), (0, 0, 4)), [(-0.040, 0.007, 0.016, 0, 0), (0.036, 0.007, 0.016, 0, 0)], "TomasRule", ("TomasRule", "TomasRule"))
    cap(m.piece("Cap", (0.150, -0.400, 0.620)), kit._matrix((0.146, -0.392, 0.548), (-6, 0, 24)))
    others.arm(m, "L", (0.176, 0.014, 1.018), (0.262, -0.070, 0.770), (0.196, -0.284, 0.716), (-0.26, -0.92, -0.18), (0.20, -0.20, 0.95), (-1, 0, 0), (26, 40), "TomasJacket", "TomasJacketDark", "TomasSkin", "TomasSkinRed", 1.02, 1.20)
    others.arm(m, "R", (-0.176, 0.014, 1.016), (-0.258, -0.050, 0.758), (-0.158, -0.264, 0.666), (0.26, -0.92, -0.28), (-0.12, -0.28, 0.95), (1, 0, 0), (20, 30), "TomasJacket", "TomasJacketDark", "TomasSkin", "TomasSkinRed", 1.02, 1.20)
    m.finish(face_at - Vector((0, 0, by)), (0, -0.18, 1.27 - by), 1.825 - by, "tomas_sitting.glb")


make_people_2.PEOPLE = COLOURS
make_people_2.write_materials()
for on_a_chair in (False, True):
    tomas(on_a_chair)
print("TOMAS_OK")
