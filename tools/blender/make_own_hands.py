"""The player's own hands, seen round what is carried. Exports nine models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_own_hands.py

own_hand_right.glb  Flat against the side of a box, the thumb over its edge. Origin: on the side of the box, under the
                    palm, and the edge is 0.045 above it. The box is on -X, and +Y is forward.
own_hand_left.glb   The other one, with the box on +X. It holds a little further forward.
own_hand_rung.glb   A right fist round the rung of a ladder, without a sleeve. Origin: the middle of the rung. For the left it is mirrored.
own_arm.glb         What belongs to it: the wrist, the cuff and the sleeve as far as the elbow, straight back along -Y. It bends to
                    +Z. Origin: the wrist.
own_arm_upper.glb   From the elbow to behind the shoulder, back along -Y, with the forearm on +Z. Origin: the elbow.
own_hand_beam.glb   A right hand over a beam that lies across, 7 cm wide, without a sleeve. Origin: the middle of its upper side.
own_hand_edge.glb   A right hand under the edge of something flat, palm up, without a sleeve. Origin: the lower corner of the edge,
                    and what is held is on +Y.
own_hand_plug.glb   A right hand with a plug between the thumb and the first finger, without a sleeve. Origin: the middle of the plug,
                    whose cable goes back along -Y.
own_hand_drum.glb   The same fist round the handle of a cable drum, with an arm that goes on behind the eyes.
own_hand_bag.glb    A fist round the handles of a plastic bag. Origin: in the fist, where the handles hang.

Mittens and flat facets, as everybody's hands: see "Characters" in docs/ART_DIRECTION.md. The sleeve is a blue work
jacket, the same whatever is held.
"""
import os
import sys

from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2 as people  # noqa: E402
from make_people_2 import CLOTH, SKIN, hand, loft  # noqa: E402
from make_friend import oval  # noqa: E402
kit.Model.export = _export

OWN = {
    "OwnSkin": ("#C4927A", 0.62, SKIN),
    "OwnKnuckle": ("#B57C68", 0.62, SKIN),
    # A blue work jacket that has been washed a hundred times, pale where it is rubbed.
    "OwnJacket": ("#465A70", 0.93, CLOTH),
    "OwnJacketWorn": ("#687C90", 0.95, CLOTH),
    "OwnJacketDark": ("#2C3946", 0.95, CLOTH),
}
for _name, (_colour, _rough, _extra) in OWN.items():
    kit.MATERIALS[_name] = (_colour, 0.0, _rough, 0.0, 1.0)
LOWER = 0.262    # metres from the wrist to the elbow: LadderHands has it too
WRIST = 0.010    # bare skin between the hand and the cuff
people.PEOPLE = OWN
people.write_materials()


def grip(model, part, *how, **more):
    """A hand as everybody has it, but its wrist stops short, or it would come out through the cuff where the wrist is bent."""
    frame = hand(model, part, *how, **more)
    back = frame.inverted()
    for v in part.bm.verts:
        at = back @ v.co
        if at.z < -0.045:
            v.co = frame @ Vector((at.x, at.y, -0.018))


def tube(part, start, along, up, rows, mat, caps=(None, None)):
    """Rings of cloth one after the other. A row is (metres along, half across, half deep, how much the ring leans, how far it
    swells on the side that is `up`). Leaning rings make folds that run across the arm on the slant and die out behind it."""
    along = Vector(along).normalized()
    up = Vector(up)
    up = (up - along * up.dot(along)).normalized()
    across = along.cross(up)
    rings = []
    for z, wide, deep, lean, swell in rows:
        ring = []
        for x, y in oval(8, 1.0, 1.0, 0.5):
            ring.append(start + across * (x * wide) + up * (y * deep + max(0.0, y) * swell) + along * (z + lean * y + lean * 0.45 * x))
        rings.append(ring)
    loft(part, rings, mat, caps)


def forearm(part, wrist, elbow, bare, inside):
    """A centimetre or so of wrist, a cuff with an edge, and the sleeve of a work jacket out to the elbow. `inside` is the
    side the arm bends to, where the cloth is pushed together in three folds."""
    along = (elbow - wrist).normalized()
    tube(part, wrist, along, inside, [(-0.012, 0.0265, 0.0215, 0, 0), (bare + 0.030, 0.0300, 0.0255, 0, 0)], "OwnSkin")
    c = bare
    # Into the cuff and out over its edge.
    tube(part, wrist, along, inside, [(c + 0.030, 0.0310, 0.0270, 0, 0), (c + 0.004, 0.0440, 0.0390, 0, 0), (c, 0.0465, 0.0412, 0, 0)], "OwnJacketDark")
    tube(part, wrist, along, inside, [(c, 0.0465, 0.0412, 0, 0), (c + 0.005, 0.0482, 0.0430, 0, 0), (c + 0.050, 0.0490, 0.0440, 0, 0), (c + 0.053, 0.0465, 0.0415, 0, 0)],
         lambda band, s: "OwnJacketWorn" if band == 0 else "OwnJacket")
    e = (elbow - wrist).length
    tube(part, wrist, along, inside, [
        (c + 0.051, 0.0450, 0.0400, 0, 0), (c + 0.066, 0.0515, 0.0465, 0.004, 0.002), (c + 0.105, 0.0520, 0.0475, -0.005, 0),
        (e - 0.112, 0.0540, 0.0495, 0.012, 0.000), (e - 0.090, 0.0555, 0.0510, 0.022, 0.017), (e - 0.074, 0.0545, 0.0500, 0.016, -0.005),
        (e - 0.044, 0.0590, 0.0545, 0.026, 0.020), (e - 0.026, 0.0580, 0.0540, 0.018, -0.006), (e + 0.002, 0.0615, 0.0590, 0.006, 0.004),
        (e + 0.030, 0.0595, 0.0575, 0, 0), (e + 0.056, 0.0420, 0.0410, 0, 0)],
         # The elbow is worn on the outside.
         lambda band, s: "OwnJacketWorn" if band >= 7 and s in (4, 5, 6) else "OwnJacket", (None, "OwnJacketWorn"))


def upper(part, elbow, shoulder, inside):
    """From the elbow back to where nobody sees it. It lies over the end of the forearm, or that shows as a black slit."""
    along = (shoulder - elbow).normalized()
    e = (shoulder - elbow).length
    tube(part, elbow, along, inside, [
        (-0.058, 0.0500, 0.0480, 0, 0), (-0.036, 0.0630, 0.0610, 0, 0.003), (0.004, 0.0655, 0.0635, -0.004, 0.006), (0.036, 0.0620, 0.0600, -0.014, 0.000),
        (0.062, 0.0615, 0.0590, -0.018, 0.012), (0.088, 0.0585, 0.0560, -0.008, -0.002), (0.165, 0.0590, 0.0570, 0.012, 0.000), (0.190, 0.0605, 0.0585, 0.022, 0.007),
        (0.215, 0.0590, 0.0570, 0.014, -0.002), (e, 0.0640, 0.0620, 0, 0)], "OwnJacket", (None, "OwnJacket"))


def sleeve(part, wrist, elbow, bare, seed, far=1.0, shoulder=(-0.05, -0.27, 0.27)):
    """Both, for a hand that always holds the same way. `elbow` is only where it lies from the wrist. `far` makes the upper arm longer,
    for a hand that is reached out so far that a wide screen would show where it ends. `shoulder` is where the upper arm goes from the
    elbow: outwards, ahead, up. What is held between two hands is held low, and an arm that went up past the eyes would stand
    in the corners of the picture for whoever looks down at it."""
    side = 1.0 if elbow.x >= wrist.x else -1.0
    bend = wrist + (elbow - wrist).normalized() * LOWER
    back = bend + Vector((side * shoulder[0], shoulder[1], shoulder[2])) * far
    forearm(part, wrist, bend, bare, Vector((0, 0, 1)))
    upper(part, bend, back, (wrist - bend).normalized())


def flat(name, side, ahead, bare, seed):
    """`side` is +1 for the right hand: the box is on its left."""
    m = kit.Model(name)
    p = m.part("Hand", weighted=False)
    wrist = Vector((side * 0.021, -0.052 + ahead, -0.012))
    fingers = Vector((-side * 0.10, 1.0, -0.10 if side > 0 else -0.02))
    grip(m, p, "R" if side > 0 else "L", wrist, fingers, (side, 0.10, 0.10), (0, 0, 1), "OwnSkin", wide=1.11, long=1.02, thick=1.05,
         curl=(6.0, 9.0), spread=1.25, knuckle="OwnKnuckle", thumb_curl=2.5)
    sleeve(m.part("Sleeve", weighted=False), wrist, wrist + Vector((side * 0.085, -0.250, -0.135)), bare, seed, shoulder=(0.03, -0.27, 0.05))
    m.export(os.path.join(people.OUT, name.lower() + ".glb"))


def fist(name="Own_Hand_Bag", **arm):
    m = kit.Model(name)
    p = m.part("Hand", weighted=False)
    # The handles lie in the bend of the fingers, below the knuckles.
    wrist = Vector((0.012, -0.070, 0.030))
    grip(m, p, "R", wrist, Vector((-0.12, 1.0, -0.16)), (0.22, 0.10, 1.0), (-1, 0, 0), "OwnSkin", wide=1.11, long=0.98, thick=1.15,
         curl=(92.0, 104.0), spread=0.85, knuckle="OwnKnuckle", thumb_curl=9.0)
    sleeve(m.part("Sleeve", weighted=False), wrist, wrist + Vector((0.075, -0.270, -0.105)), WRIST, 2, **arm)
    m.export(os.path.join(people.OUT, name.lower() + ".glb"))


def rung():
    m = kit.Model("Own_Hand_Rung")
    grip(m, m.part("Hand", weighted=False), "R", Vector((0.012, -0.076, 0.026)), Vector((-0.10, 1.0, -0.10)), (0.16, 0.10, 1.0), (-1, 0, 0), "OwnSkin", wide=1.11, long=1.0,
         thick=1.12, curl=(80.0, 92.0), spread=0.9, knuckle="OwnKnuckle", thumb_curl=7.0)
    m.export(os.path.join(people.OUT, "own_hand_rung.glb"))
    m = kit.Model("Own_Arm")
    forearm(m.part("Sleeve", weighted=False), Vector((0, 0, 0)), Vector((0, -LOWER, 0)), WRIST, Vector((0, 0, 1)))
    m.export(os.path.join(people.OUT, "own_arm.glb"))
    m = kit.Model("Own_Arm_Upper")
    upper(m.part("Sleeve", weighted=False), Vector((0, 0, 0)), Vector((0, -0.75, 0)), Vector((0, 0, 1)))
    m.export(os.path.join(people.OUT, "own_arm_upper.glb"))


def holds(name, wrist, fingers, back, thumb, curl, thumb_curl):
    """A hand that belongs on own_arm.glb: its wrist is where DeskHands has it."""
    m = kit.Model(name)
    grip(m, m.part("Hand", weighted=False), "R", Vector(wrist), Vector(fingers), back, thumb, "OwnSkin", wide=1.11, long=1.02, thick=1.08,
         curl=curl, spread=1.05, knuckle="OwnKnuckle", thumb_curl=thumb_curl)
    m.export(os.path.join(people.OUT, name.lower() + ".glb"))


flat("Own_Hand_Right", 1.0, 0.0, WRIST, 1)
flat("Own_Hand_Left", -1.0, 0.018, WRIST, 3)
fist()
# The drum is carried low, and whoever looks down at it on a wide screen saw where the other sleeve ends. This one goes on past the eyes.
fist("Own_Hand_Drum", shoulder=(0.06, -0.62, 0.10))
rung()
holds("Own_Hand_Beam", (0.010, -0.066, 0.024), (-0.10, 1.0, -0.05), (0.10, 0.0, 1.0), (-1, 0, 0), (76.0, 38.0), 6.0)
holds("Own_Hand_Edge", (-0.006, -0.058, -0.024), (0.06, 1.0, 0.03), (0.0, 0.0, -1.0), (1, 0, 0), (8.0, 14.0), 4.0)
holds("Own_Hand_Plug", (0.050, -0.102, -0.006), (-0.06, 1.0, 0.04), (0.7, 0.0, 0.7), (-0.7, 0, 0.7), (66.0, 78.0), 7.0)
print("OWN_HANDS_OK")
