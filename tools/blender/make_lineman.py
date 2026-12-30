"""The man from the power company, up at the pole across the street in the night of the power cut.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_lineman.py

lineman.glb         Stands straight with his arms down. Front faces -Y, his left is +X, origin on the
                    ground between his boots. Nobody ever comes nearer to him than fifteen metres.
lineman_ladder.glb  Two sections of aluminium, 6.25 metres. Origin at its foot, it stands along +Z and is
                    climbed from -Y.

The style is the one under "Characters" in docs/ART_DIRECTION.md. There is no skeleton. Each object turns
round its own origin, and game/devices/lineman.gd puts one on the other and moves them:
  Pelvis    at the hips.        Torso   at the waist, with neck and collar.   Head   at the neck.
  Helmet    on the head, until it comes off.
  UpperArm, Forearm (with the glove), Thigh, Shin (with the boot), each with L or R.
Marker: Lamp, the glass of the lamp on the helmet.
"""
import os
import sys

from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

# make_friend.py builds Jocke when it is loaded. Only its building blocks are wanted here.
_export = kit.Model.export
kit.Model.export = lambda self, path: None
from make_friend import loft, oval, outline, prism, ring  # noqa: E402
kit.Model.export = _export

CLOTH = {"dust": 0.0, "speckle": 0.24, "rough_var": 0.1, "grain_depth": 0.00015, "grain_scale": 1200.0}
PLAIN = {"dust": 0.0}
COLOURS = {
    "LinemanSkin": ("#C2937C", 0.62, {"dust": 0.0, "rough_var": 0.2}),
    "LinemanHair": ("#6A5A48", 0.9, CLOTH),
    "LinemanDark": ("#211D1A", 0.5, PLAIN),
    "LinemanJacket": ("#B4532A", 0.85, CLOTH),        # work orange, washed for years
    "LinemanYoke": ("#2E3843", 0.88, CLOTH),
    "LinemanBand": ("#C9CCC6", 0.35, PLAIN),          # the reflecting band
    "LinemanTrousers": ("#333C48", 0.88, CLOTH),
    "LinemanKnee": ("#4C5661", 0.9, CLOTH),
    "LinemanGlove": ("#8A6A3E", 0.8, CLOTH),
    "LinemanBoot": ("#2B2622", 0.7, PLAIN),
    "LinemanHelmet": ("#D3CFC2", 0.4, PLAIN),
    "LinemanBelt": ("#5A3B26", 0.7, PLAIN),
    "LadderAlu": ("#9DA1A3", 0.45, {"dust": 0.1, "metallic": 0.6}),
    "LadderFoot": ("#1F1F20", 0.9, PLAIN),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
OUT = kit.out_dir(sys.argv)
MATERIAL_OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "materials"))


def write_materials():
    """The same .tres files tools/godot/make_materials.py writes for everything else."""
    for name, (colour, rough, extra) in COLOURS.items():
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


def make_lineman():
    man = kit.Model("Lineman")
    man.part("Lineman", weighted=False)  # the root has no shape of its own

    def piece(name, pivot):
        part = man.part(name, weighted=False)
        part.pivot = tuple(pivot)
        return part

    # Hips, with the belt and what hangs from it: a coil of rope and a pouch.
    hips = piece("Pelvis", (0, 0, 0.93))
    seat = outline(0.085, 0.105, (0.150, -0.070), (0.175, 0.005), (0.140, 0.085), 0.070, 0.115)
    loft(hips, [ring(seat, 0.80, grow=0.84), ring(seat, 0.90), ring(seat, 1.00, grow=0.97)], "LinemanTrousers")
    belt = outline(0.088, 0.120, (0.158, -0.080), (0.186, 0.005), (0.150, 0.095), 0.074, 0.130)
    loft(hips, [ring(belt, 0.975), ring(belt, 1.030)], "LinemanBelt")
    prism(hips, (0.20, 0.03, 0.98), (0.205, 0.035, 0.72), (0.055, 0.045), (0.070, 0.055), "LinemanGlove")
    prism(hips, (-0.205, 0.01, 1.00), (-0.21, 0.02, 0.83), (0.05, 0.065), (0.045, 0.06), "LinemanBelt", n=4)

    # The jacket: wide over the shoulders, a band round the chest and one round the belly.
    body = piece("Torso", (0, 0, 1.02))
    shape = outline(0.090, 0.130, (0.170, -0.090), (0.205, 0.005), (0.165, 0.105), 0.085, 0.135)
    rows = [(0.96, 0.98), (1.09, 1.0), (1.15, 1.01), (1.27, 1.04), (1.33, 1.05), (1.45, 1.02), (1.535, 0.60)]
    colours = ["LinemanJacket", "LinemanBand", "LinemanJacket", "LinemanBand", "LinemanYoke", "LinemanYoke"]
    loft(body, [ring(shape, z, grow=g, shift=(0, -0.008 * i)) for i, (z, g) in enumerate(rows)], lambda band, side: colours[band])
    prism(body, (0, -0.030, 1.50), (0, -0.050, 1.60), (0.066, 0.066), (0.060, 0.060), "LinemanSkin")

    # The head: a big jaw under a helmet that sits a little back.
    head = piece("Head", (0, -0.045, 1.585))
    face = outline(0.040, 0.105, (0.074, -0.070), (0.082, 0.005), (0.066, 0.070), 0.036, 0.092)
    loft(head, [ring(face, 1.565, grow=0.72, shift=(0, -0.058)), ring(face, 1.620, grow=0.98, shift=(0, -0.054)),
                ring(face, 1.720, grow=1.02, shift=(0, -0.045)), ring(face, 1.770, grow=0.95, shift=(0, -0.040))], "LinemanSkin")
    prism(head, (0, -0.150, 1.715), (0, -0.178, 1.668), (0.012, 0.012), (0.020, 0.016), "LinemanSkin", n=4)
    for x in (-0.032, 0.032):
        head.box((0.020, 0.012, 0.011), (x, -0.150, 1.716), "LinemanDark", bevel=0.0)
    head.box((0.052, 0.012, 0.013), (0.004, -0.156, 1.632), "LinemanDark", bevel=0.0)
    # What is under the helmet is thin and combed over. It comes to light when he lands.
    loft(head, [ring(face, 1.735, grow=1.05, shift=(0, -0.040)), ring(face, 1.790, grow=0.90, shift=(0, -0.036)), ring(face, 1.812, grow=0.50, shift=(0, -0.034))], "LinemanHair")
    helmet = piece("Helmet", (0, -0.040, 1.790))
    shell = [(x, y) for x, y in oval(8, 0.122, 0.142)]
    loft(helmet, [ring(shell, 1.742, grow=1.22, shift=(0, -0.050), tilt=0.10), ring(shell, 1.756, grow=1.02, shift=(0, -0.040), tilt=0.10),
                ring(shell, 1.835, grow=0.88, shift=(0, -0.034), tilt=0.06), ring(shell, 1.880, grow=0.46, shift=(0, -0.030))], "LinemanHelmet")
    helmet.box((0.050, 0.034, 0.040), (0, -0.176, 1.800), "LinemanDark", bevel=0.0)
    man.marker("Lamp", (0, -0.196, 1.800))

    for side, s in (("L", 1.0), ("R", -1.0)):
        shoulder, elbow, wrist = Vector((s * 0.215, 0.0, 1.455)), Vector((s * 0.235, 0.0, 1.165)), Vector((s * 0.235, 0.0, 0.915))
        arm = piece("UpperArm" + side, shoulder)
        prism(arm, shoulder, elbow, (0.074, 0.078), (0.056, 0.060), "LinemanJacket", side=(0, 1, 0), extend=(0.012, 0.02))
        fore = piece("Forearm" + side, elbow)
        prism(fore, elbow, wrist, (0.060, 0.062), (0.050, 0.052), "LinemanJacket", side=(0, 1, 0), extend=(0.03, 0.0))
        prism(fore, wrist + Vector((0, 0, 0.055)), wrist + Vector((0, 0, 0.020)), (0.056, 0.058), (0.055, 0.057), "LinemanBand", side=(0, 1, 0))
        # The glove: a mitten with its thumb forward.
        prism(fore, wrist, wrist + Vector((0, -0.010, -0.105)), (0.052, 0.034), (0.056, 0.032), "LinemanGlove", side=(0, 1, 0), n=6)
        prism(fore, wrist + Vector((0, -0.012, -0.095)), wrist + Vector((-s * 0.030, -0.018, -0.175)), (0.054, 0.030), (0.040, 0.022), "LinemanGlove", side=(0, 1, 0), n=6)
        prism(fore, wrist + Vector((-s * 0.01, -0.035, -0.030)), wrist + Vector((-s * 0.020, -0.080, -0.095)), (0.020, 0.018), (0.016, 0.014), "LinemanGlove", n=4)

        hip, knee, ankle = Vector((s * 0.095, 0.005, 0.905)), Vector((s * 0.105, -0.005, 0.505)), Vector((s * 0.105, 0.015, 0.110))
        thigh = piece("Thigh" + side, hip)
        prism(thigh, hip, knee, (0.092, 0.098), (0.066, 0.070), "LinemanTrousers", side=(1, 0, 0), extend=(0.04, 0.03))
        shin = piece("Shin" + side, knee)
        prism(shin, knee, ankle, (0.070, 0.074), (0.058, 0.066), "LinemanTrousers", side=(1, 0, 0), extend=(0.03, 0.0))
        prism(shin, knee + Vector((0, -0.050, 0.055)), knee + Vector((0, -0.055, -0.100)), (0.046, 0.030), (0.042, 0.028), "LinemanKnee", n=6)
        prism(shin, ankle + Vector((0, 0, 0.055)), ankle + Vector((0, 0.005, -0.075)), (0.060, 0.068), (0.062, 0.074), "LinemanBoot")
        shin.box((0.112, 0.300, 0.085), (s * 0.108, -0.055, 0.0425), "LinemanBoot", bevel=0.0)

    tris = sum(len(f.verts) - 2 for p in man.parts for f in p.bm.faces)
    print("LINEMAN tris=%d" % tris)
    man.export(os.path.join(OUT, "lineman.glb"))


def make_ladder():
    ladder = kit.Model("LinemanLadder")
    rails = ladder.part("Ladder", weighted=False)
    # The upper section slides in the lower one, so it is narrower and sits in front.
    for x0, low, high, y in ((0.215, 0.0, 3.55, 0.0), (0.180, 2.75, 6.25, -0.055)):
        for s in (-1, 1):
            rails.box((0.026, 0.066, high - low), (s * x0, y, (low + high) / 2), "LadderAlu", bevel=0.0)
        z = low + 0.27
        while z < high - 0.10:
            rails.box((2 * x0, 0.034, 0.034), (0, y, z), "LadderAlu", bevel=0.0, rot=(45, 0, 0))
            z += 0.28
    for s in (-1, 1):
        rails.box((0.050, 0.100, 0.050), (s * 0.215, 0.0, 0.020), "LadderFoot", bevel=0.0)
    ladder.export(os.path.join(OUT, "lineman_ladder.glb"))


write_materials()
make_lineman()
make_ladder()
