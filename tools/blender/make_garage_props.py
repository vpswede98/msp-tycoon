"""Small things in the garage. Each one is exported as its own GLB in assets/models/.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_garage_props.py

Front faces -Y, Z is up, metres. The origin is at the bottom centre unless noted.

File                    Parts                       Markers
mug.glb                 Mug                         -
thermos.glb             Thermos                     -
arm_lamp.glb            ArmLamp                     Light (shade mouth), Cable_Out
                        origin: on the bench top at the edge the clamp grips
cable_box.glb           CableBox                    Cable_Out (the pull hole)
tyre.glb                Tyre                        Label_Tread (for the chalk mark)
moving_box.glb          MovingBox                   Label_Side, Label_Top
power_strip.glb         PowerStrip, Led_Rocker      Cable_1, Cable_2, Cable_In
                        origin: centre of the back face, sockets face -Y
tube_fixture.glb        TubeFixture, Tube_A, Tube_B -
                        origin: top centre, where it meets the ceiling. Tubes along X
window.glb              Window, Glass               Sill
                        origin: centre of the bottom of a 1.0 x 0.6 m opening, on the
                        inner wall face. The room is on the -Y side. Wall is 0.2 m
advent_candlestick.glb  AdventCandlestick, Bulbs    Light, Cable_Out
radiator.glb            Radiator, Led_Heat          Cable_Out
jar_lid_plugs.glb       JarLidPlugs                 -
paint_tin.glb           PaintTin                    -
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "TinLabel": ("#56707F", 0.0, 0.6, 0.0, 1.0),
    "CopperPrint": ("#B5713A", 0.6, 0.45, 0.0, 1.0),
    "CardboardDark": ("#6F5234", 0.0, 0.95, 0.0, 1.0),
    "SteelRimDark": ("#5D6064", 0.8, 0.5, 0.0, 1.0),
})

OUT = kit.out_dir(sys.argv)
# After the output folder: the names of the ones to make. None means all of them.
ONLY = sys.argv[sys.argv.index("--") + 2:] if "--" in sys.argv else []


def save(model, filename):
    model.export(os.path.join(OUT, filename))


def sphere_profile(radius, steps=8):
    return [(radius * math.sin(math.pi * i / steps), -radius * math.cos(math.pi * i / steps))
            for i in range(steps + 1)]


def local(part, loc, rot):
    """Work in a local frame: everything added to the part afterwards is placed by loc and rot."""
    part.xform = kit._matrix(loc, rot)


def world(part):
    part.xform = kit._matrix((0, 0, 0), (0, 0, 0))


# --------------------------------------------------------------------------- mug
def mug():
    m = kit.Model("Mug")
    p = m.root
    p.lathe([(0, 0), (0.037, 0), (0.041, 0.004), (0.041, 0.084)], "MugEnamel", segs=28)
    p.lathe([(0.0386, 0.084), (0.0386, 0.052)], "MugEnamel", segs=28, side="in")
    p.lathe([(0.0380, 0.0835), (0.0418, 0.0835), (0.0421, 0.0856), (0.0378, 0.0856), (0.0380, 0.0835)],
            "MugRim", segs=28)
    p.lathe([(0.0386, 0.052), (0, 0.052)], "Coffee", segs=28, side="up")
    # Handle: a flat strap, as on enamel mugs.
    p.box((0.007, 0.013, 0.046), (0.0635, 0, 0.045), "MugEnamel", bevel=0.002)
    p.box((0.026, 0.013, 0.007), (0.052, 0, 0.066), "MugEnamel", bevel=0.002)
    p.box((0.026, 0.013, 0.007), (0.052, 0, 0.024), "MugEnamel", bevel=0.002)
    save(m, "mug.glb")


# ----------------------------------------------------------------------- thermos
def thermos():
    m = kit.Model("Thermos")
    p = m.root
    p.lathe([(0, 0), (0.0455, 0), (0.0455, 0.012), (0.045, 0.013)], "BlackPlastic", segs=28)
    p.lathe([(0.045, 0.013), (0.045, 0.200), (0.042, 0.206)], "ThermosSteel", segs=28)
    p.lathe([(0.042, 0.206), (0.044, 0.208), (0.044, 0.270), (0.040, 0.279), (0, 0.280)], "BlackPlastic", segs=28)
    # The seam where the cup screws on, and a dent-free but scuffed look comes from the material.
    p.lathe([(0.0443, 0.222), (0.0446, 0.223), (0.0446, 0.226), (0.0443, 0.227)], "BlackPlastic", segs=28)
    save(m, "thermos.glb")


# ---------------------------------------------------------------------- arm lamp
def arm_lamp():
    m = kit.Model("ArmLamp")
    p = m.root
    black = "LampEnamel"
    # Clamp: upper jaw on the bench top, spine behind the edge, lower jaw and screw under a 38 mm top.
    p.box((0.036, 0.050, 0.014), (0, -0.010, 0.007), black, bevel=0.002)
    p.box((0.036, 0.012, 0.094), (0, 0.021, -0.026), black, bevel=0.002)
    p.box((0.036, 0.050, 0.010), (0, -0.010, -0.068), black, bevel=0.002)
    p.cyl(0.004, 0.026, (0, -0.014, -0.064), "BareZinc", segs=10)
    p.cyl(0.011, 0.003, (0, -0.014, -0.041), "BareZinc", segs=12)
    p.cyl(0.010, 0.006, (0, -0.014, -0.080), black, segs=12)
    p.cyl(0.0065, 0.066, (0, 0.0, 0.014), black, segs=12)

    a = (0.0, 0.0, 0.080)
    d1 = (0.0, -math.sin(math.radians(25)), math.cos(math.radians(25)))
    b = tuple(a[i] + d1[i] * 0.40 for i in range(3))
    d2 = (0.0, -math.sin(math.radians(110)), math.cos(math.radians(110)))
    c = tuple(b[i] + d2[i] * 0.26 for i in range(3))
    for x in (-0.012, 0.012):
        p.box((0.006, 0.006, 0.40), (x, a[1] + d1[1] * 0.20, a[2] + d1[2] * 0.20), black, rot=(25, 0, 0), bevel=0.001)
        p.box((0.006, 0.006, 0.26), (x, b[1] + d2[1] * 0.13, b[2] + d2[2] * 0.13), black, rot=(110, 0, 0), bevel=0.001)
    for joint in (a, b, c):
        p.cyl(0.009, 0.036, (-0.018, joint[1], joint[2]), black, rot=(0, 90, 0), segs=12, bevel=0.001)
        p.cyl(0.006, 0.044, (-0.022, joint[1], joint[2]), "BareZinc", rot=(0, 90, 0), segs=8)
    # Two tension springs along the lower arm.
    for x in (-0.012, 0.012):
        p.cyl(0.0028, 0.11, (x, a[1] + d1[1] * 0.03 + 0.009, a[2] + d1[2] * 0.03 + 0.004), "BareZinc",
              rot=(25, 0, 0), segs=8)

    # Shade, pointing down and a little forward.
    local(p, c, (160, 0, 0))
    p.lathe([(0, -0.012), (0.019, -0.010), (0.020, 0.0)], black, segs=24)
    p.lathe([(0.020, 0.0), (0.026, 0.035), (0.078, 0.140), (0.0775, 0.141)], black, segs=24)
    p.lathe([(0.0768, 0.141), (0.0252, 0.036), (0.0192, 0.001)], "LampInner", segs=24, side="in")
    p.lathe([(0.0192, 0.001), (0, 0.001)], "LampInner", segs=24, side="up")
    p.cyl(0.014, 0.040, (0, 0, 0.001), "LampInner", segs=12)
    p.lathe(sphere_profile(0.027), "BulbGlow", loc=(0, 0, 0.066), segs=16)
    world(p)
    dz = (0.0, -math.sin(math.radians(160)), math.cos(math.radians(160)))
    m.marker("Light", tuple(c[i] + dz[i] * 0.120 for i in range(3)), rot=(160, 0, 0))
    m.marker("Cable_Out", (0.0, 0.028, 0.0))
    save(m, "arm_lamp.glb")


# --------------------------------------------------------------------- cable box
def cable_box():
    m = kit.Model("CableBox")
    p = m.root
    w, d, h = 0.350, 0.200, 0.350
    front = -d / 2
    p.box((w, d, h), (0, 0, h / 2), "KopparboOrange", bevel=0.003)
    # A band of bare cardboard round the bottom, and the top flap seam.
    p.box((w + 0.0006, d + 0.0006, 0.045), (0, 0, 0.0245), "Cardboard", bevel=0.003)
    p.box((w - 0.02, 0.003, 0.0004), (0, 0.004, h + 0.0001), "CardboardDark", bevel=0.0)
    p.text("KOPPARBO", 0.044, (0.0, front - 0.0004, 0.292), "StickerWhite", bold=True)
    p.text("Cat5e U/UTP 305 m", 0.0185, (0.0, front - 0.0004, 0.246), "StickerWhite")
    p.text("4x2xAWG24  PVC  grå", 0.0105, (0.0, front - 0.0004, 0.224), "StickerWhite")
    # The copper circle of the brand, and the pull hole with its plastic ring.
    p.cyl(0.050, 0.0004, (-0.085, front - 0.0001, 0.125), "CopperPrint", rot=(90, 0, 0), segs=32)
    p.cyl(0.034, 0.0003, (-0.085, front - 0.0004, 0.125), "KopparboOrange", rot=(90, 0, 0), segs=32)
    p.cyl(0.018, 0.0004, (-0.085, front - 0.0006, 0.125), "CopperPrint", rot=(90, 0, 0), segs=24)
    hole = (0.092, front, 0.120)
    p.lathe([(0.0165, 0.0), (0.0235, 0.0), (0.0235, 0.0022), (0.0165, 0.0022), (0.0165, 0.0)], "StickerWhite",
            loc=hole, rot=(90, 0, 0), segs=24)
    p.cyl(0.0166, 0.0004, (hole[0], front - 0.0001, hole[2]), "PortCavity", rot=(90, 0, 0), segs=24)
    p.text("DRA HÄR", 0.0095, (hole[0], front - 0.0004, hole[2] + 0.036), "StickerWhite")
    # Hand slot on the top.
    p.box((0.090, 0.026, 0.0004), (0.0, -0.040, h + 0.0001), "PortCavity", bevel=0.0)
    m.marker("Cable_Out", (hole[0], front - 0.001, hole[2]))
    save(m, "cable_box.glb")


# -------------------------------------------------------------------------- tyre
def tyre():
    m = kit.Model("Tyre")
    p = m.root
    width = 0.205
    prof = [(0.205, 0.020), (0.265, 0.002), (0.300, 0.010), (0.316, 0.034)]
    for z in (0.062, 0.1025, 0.143):
        prof += [(0.316, z - 0.006), (0.3085, z - 0.004), (0.3085, z + 0.004), (0.316, z + 0.006)]
    prof += [(0.316, 0.171), (0.300, 0.195), (0.265, 0.203), (0.205, 0.185)]
    p.lathe(prof, "TyreRubber", segs=48)
    rim = [(0, 0.140), (0.056, 0.140), (0.072, 0.128), (0.168, 0.128), (0.190, 0.160), (0.200, 0.186), (0.207, 0.188)]
    p.lathe(rim, "RimSteel", segs=40, side="up")
    p.lathe([(r, width - z) for r, z in rim], "SteelRimDark", segs=40, side="down")
    p.cyl(0.029, 0.007, (0, 0, 0.140), "BlackPlastic", segs=20, bevel=0.002)
    for i in range(5):
        ang = math.radians(72 * i + 11)
        p.cyl(0.0085, 0.009, (0.054 * math.cos(ang), 0.054 * math.sin(ang), 0.139), "BareZinc", segs=6)
    for i in range(10):
        ang = math.radians(36 * i)
        p.lathe([(0, 0), (0.013, 0), (0.013, 0.0004), (0, 0.0004)], "PortCavity",
                loc=(0.128 * math.cos(ang), 0.128 * math.sin(ang), 0.1281), rot=(0, 0, math.degrees(ang)),
                segs=12, scale=(1.0, 1.5, 1.0))
    m.marker("Label_Tread", (0.0, -0.3165, 0.1025))
    save(m, "tyre.glb")


# -------------------------------------------------------------------- moving box
def moving_box():
    m = kit.Model("MovingBox")
    p = m.root
    w, d, h = 0.595, 0.320, 0.340
    p.box((w, d, h), (0, 0, h / 2), "Cardboard", bevel=0.003)
    # Flap seam under the tape, tape over the top and down both ends.
    p.box((w - 0.01, 0.004, 0.0003), (0, 0.003, h + 0.0001), "CardboardDark", bevel=0.0)
    p.box((w + 0.0012, 0.050, 0.0006), (0, 0.004, h + 0.0002), "PackingTape", bevel=0.0)
    for side, drop in ((-1, 0.062), (1, 0.048)):
        p.box((0.0006, 0.050, drop), (side * (w / 2 + 0.0003), 0.004, h - drop / 2), "PackingTape", bevel=0.0)
    # Hand holes in the short ends.
    for side in (-1, 1):
        p.box((0.0006, 0.090, 0.028), (side * (w / 2 + 0.0002), 0.0, 0.232), "PortCavity", bevel=0.0)
    # The printed lines every Swedish moving box has for writing the room on.
    for z in (0.118, 0.096):
        p.box((0.150, 0.0003, 0.0012), (-0.190, -d / 2 - 0.0001, z), "CardboardDark", bevel=0.0)
    p.text("RUM:", 0.011, (-0.248, -d / 2 - 0.0004, 0.132), "CardboardDark")
    m.marker("Label_Side", (0.060, -d / 2 - 0.0006, 0.200))
    m.marker("Label_Top", (-0.150, -0.085, h + 0.0006), rot=(-90, 0, 0))
    save(m, "moving_box.glb")


# ------------------------------------------------------------------- power strip
def power_strip():
    m = kit.Model("PowerStrip")
    p = m.root
    # Ten sockets. The origin is where the middle of the first six is, so what is plugged in
    # there stays where it was.
    length, depth, height, ways = 0.420, 0.040, 0.058, 10
    more = (ways - 6) * 0.058
    face = -depth
    p.box((length + more, depth, height), (more / 2, -depth / 2, 0), "StripWhite", bevel=0.004, segs=2)
    xs = [-0.150 + i * 0.058 for i in range(ways)]
    for i, x in enumerate(xs):
        # Schuko (type F): round recess, two pin holes 19 mm apart, earth clips top and bottom.
        p.lathe([(0.0195, 0.0), (0.0222, 0.0), (0.0222, 0.0022), (0.0195, 0.0022), (0.0195, 0.0)], "StripWhite",
                loc=(x, face, 0), rot=(90, 0, 0), segs=24)
        p.cyl(0.0195, 0.0004, (x, face, 0), "SocketDark", rot=(90, 0, 0), segs=24)
        for dx in (-0.0095, 0.0095):
            p.cyl(0.0027, 0.0003, (x + dx, face - 0.0004, 0), "PortCavity", rot=(90, 0, 0), segs=10)
        for dz in (-0.0172, 0.0172):
            p.box((0.0045, 0.0012, 0.0032), (x, face - 0.0006, dz), "BareZinc", bevel=0.0)
        m.marker("Socket_%d" % (i + 1), (x, face - 0.0002, 0))
    # Two plugs, for PC-1 and its screen. One is the old round kind, one is a moulded angled one.
    # Each is a part of its own, because the game pulls them out (game/devices/strip_plugs.gd).
    strip = p
    p = m.part("Plug_1")
    p.cyl(0.0186, 0.034, (xs[0], face - 0.0012, 0), "BlackPlastic", rot=(90, 0, 0), segs=20, bevel=0.004)
    p.cyl(0.0055, 0.018, (xs[0], face - 0.034, 0), "BlackPlastic", rot=(90, 0, 0), segs=10)
    m.marker("Cable_1", (xs[0], face - 0.052, 0.0))
    p = m.part("Plug_2")
    p.cyl(0.0186, 0.016, (xs[1], face - 0.0012, 0), "RubberBlack", rot=(90, 0, 0), segs=20, bevel=0.003)
    p.box((0.024, 0.014, 0.040), (xs[1], face - 0.011, -0.012), "RubberBlack", bevel=0.004, segs=2)
    p.cyl(0.0045, 0.014, (xs[1], face - 0.011, -0.046), "RubberBlack", segs=10)
    p = strip
    m.marker("Cable_2", (xs[1], face - 0.011, -0.046))
    # Lit rocker switch at the cord end.
    p.box((0.026, 0.002, 0.019), (-0.192, face - 0.001, 0), "SocketDark", bevel=0.0005)
    led = m.part("Led_Rocker", weighted=False)
    led.box((0.019, 0.004, 0.012), (-0.192, face - 0.003, 0), "RockerGlow", rot=(-7, 0, 0), bevel=0.0008)
    # Its own cord goes in at the top, toward the outlet, where it is seen. Two screw heads hold it to the wall.
    p.cyl(0.0075, 0.016, (-0.196, -depth / 2, height / 2), "CordBrown", segs=12, bevel=0.002)
    m.marker("Cable_In", (-0.196, -depth / 2, height / 2 + 0.016))
    # Where Jocke has put the second one in, for a night: at the bottom.
    m.marker("Second_In", (-0.196, -depth / 2, -height / 2))
    for x, z in ((-0.171, 0.021), (0.196 + more, -0.0195)):
        p.cyl(0.0035, 0.0008, (x, face, z), "ScrewZinc", rot=(90, 0, 0), segs=8)
    save(m, "power_strip.glb")


# ------------------------------------------------------------------ tube fixture
def tube_fixture():
    m = kit.Model("TubeFixture")
    p = m.root
    p.box((1.270, 0.100, 0.045), (0, 0, -0.0225), "FixtureWhite", bevel=0.003)
    # The batten is a little narrower below, where the tube holders sit.
    p.box((1.250, 0.078, 0.012), (0, 0, -0.050), "FixtureWhite", bevel=0.002)
    for name, y, mat in (("Tube_A", -0.028, "TubeGlowA"), ("Tube_B", 0.028, "TubeGlowB")):
        for side in (-1, 1):
            p.box((0.016, 0.032, 0.036), (side * 0.618, y, -0.062), "FixtureWhite", bevel=0.002)
            p.cyl(0.0132, 0.011, (side * 0.610 - (0.011 if side > 0 else 0.0), y, -0.070), "BareZinc",
                  rot=(0, 90, 0), segs=14)
        tube = m.part(name)
        tube.cyl(0.013, 1.198, (-0.599, y, -0.070), mat, rot=(0, 90, 0), segs=14)
    # Starters, and the cable entry on top at one end.
    for x, y in ((-0.540, -0.046), (0.552, 0.046)):
        p.cyl(0.0105, 0.020, (x, y, -0.072), "StripWhite", segs=10)
    save(m, "tube_fixture.glb")


# ------------------------------------------------------------------------ window
def window():
    m = kit.Model("Window")
    p = m.root
    wood = "WhitePaintWood"
    y = 0.095
    p.box((1.000, 0.070, 0.045), (0, y, 0.0225), wood, bevel=0.003)
    p.box((1.000, 0.070, 0.045), (0, y, 0.5775), wood, bevel=0.003)
    for side in (-1, 1):
        p.box((0.045, 0.070, 0.600), (side * 0.4775, y, 0.300), wood, bevel=0.003)
    p.box((0.040, 0.060, 0.512), (0, y, 0.300), wood, bevel=0.003)
    # Glazing beads on the room side of each pane.
    for cx in (-0.2375, 0.2375):
        for dz in (-0.2495, 0.2495):
            p.box((0.435, 0.010, 0.011), (cx, y - 0.012, 0.300 + dz), wood, bevel=0.002)
        for dx in (-0.212, 0.212):
            p.box((0.011, 0.010, 0.510), (cx + dx, y - 0.012, 0.300), wood, bevel=0.002)
    # Inner sill: fills the bottom of the reveal and sticks out into the room with a rounded nose.
    p.box((0.998, 0.064, 0.022), (0, 0.030, 0.011), wood, bevel=0.002)
    p.box((1.080, 0.046, 0.022), (0, -0.022, 0.011), wood, bevel=0.005, segs=2)
    # Casement stay on the mullion. It has not been opened this winter.
    p.box((0.012, 0.006, 0.070), (0.0, y - 0.033, 0.290), "BareZinc", bevel=0.001)
    p.box((0.060, 0.008, 0.010), (0.024, y - 0.040, 0.318), "BareZinc", bevel=0.002)
    glass = m.part("Glass", weighted=False)
    for cx in (-0.2375, 0.2375):
        glass.box((0.435, 0.004, 0.512), (cx, y, 0.300), "WindowGlass", bevel=0.0)
    m.marker("Sill", (0.0, -0.005, 0.022))
    save(m, "window.glb")


# ------------------------------------------------------------ advent candlestick
def advent_candlestick():
    m = kit.Model("AdventCandlestick")
    p = m.root
    bulbs = m.part("Bulbs")
    flame = [(0, 0), (0.0058, 0.004), (0.0074, 0.012), (0.0042, 0.026), (0, 0.033)]
    lean = (1.5, -2.0, 0.0, 2.5, -1.0, 0.5, -2.5)
    for i in range(7):
        x = (i - 3) * 0.060
        height = 0.045 + (3 - abs(i - 3)) * 0.032
        p.box((0.0596, 0.050, height), (x, 0, height / 2), "FaluRed", bevel=0.002)
        # Candles are plastic tubes pushed into holes. None of them stands quite straight.
        p.cyl(0.0105, 0.004, (x, 0, height), "CandleWhite", segs=12)
        p.cyl(0.0085, 0.076, (x, 0, height), "CandleWhite", rot=(0, lean[i], 0), segs=12)
        top = (x + math.sin(math.radians(lean[i])) * 0.076, 0, height + math.cos(math.radians(lean[i])) * 0.076)
        bulbs.lathe(flame, "BulbGlow", loc=top, rot=(0, lean[i], 0), segs=10)
    p.box((0.428, 0.058, 0.008), (0, 0, 0.004), "FaluRed", bevel=0.002)
    m.marker("Light", (0.0, 0.0, 0.230))
    m.marker("Cable_Out", (0.205, 0.022, 0.006))
    save(m, "advent_candlestick.glb")


# ---------------------------------------------------------------------- radiator
def radiator():
    m = kit.Model("Radiator")
    p = m.root
    white = "RadiatorWhite"
    z0, fin_h = 0.060, 0.560
    mid = z0 + fin_h / 2
    for i in range(7):
        x = -0.135 + i * 0.045
        p.box((0.028, 0.130, fin_h), (x, 0, mid), white, bevel=0.012, segs=2)
        p.box((0.006, 0.060, fin_h - 0.14), (x, 0, mid), white, bevel=0.002)
    for z in (z0 + 0.055, z0 + fin_h - 0.055):
        p.cyl(0.021, 0.300, (-0.150, 0, z), white, rot=(0, 90, 0), segs=14)
    # Control box.
    front = -0.0675
    p.box((0.075, 0.135, fin_h), (0.190, 0, mid), white, bevel=0.008, segs=2)
    p.box((0.058, 0.002, 0.200), (0.190, front - 0.001, z0 + fin_h - 0.125), "StripWhite", bevel=0.0005)
    for z, r in ((z0 + fin_h - 0.055, 0.019), (z0 + fin_h - 0.115, 0.015)):
        p.cyl(r, 0.012, (0.190, front - 0.002, z), "BlackPlastic", rot=(90, 0, 0), segs=16, bevel=0.002)
        p.box((0.003, 0.002, r * 0.8), (0.190, front - 0.0145, z + r * 0.5), "StickerWhite", bevel=0.0)
    led = m.part("Led_Heat", weighted=False)
    led.box((0.013, 0.003, 0.008), (0.190, front - 0.0025, z0 + fin_h - 0.175), "RockerGlow", bevel=0.0008)
    # Cord wrap hooks on the end, feet and wheels.
    for z in (z0 + 0.13, z0 + 0.30):
        p.box((0.012, 0.050, 0.008), (0.2335, 0, z), "BlackPlastic", bevel=0.002)
    for x in (-0.112, 0.168):
        p.box((0.030, 0.250, 0.018), (x, 0, z0 - 0.009), "BlackPlastic", bevel=0.003)
        for y in (-0.105, 0.105):
            p.cyl(0.021, 0.018, (x - 0.009, y, 0.021), "BlackPlastic", rot=(0, 90, 0), segs=16, bevel=0.003)
    m.marker("Cable_Out", (0.2275, 0.035, z0 + 0.060))
    save(m, "radiator.glb")


# ----------------------------------------------------------------- jar lid plugs
def jar_lid_plugs():
    m = kit.Model("JarLidPlugs")
    p = m.root
    p.lathe([(0, 0), (0.041, 0), (0.042, 0.002), (0.042, 0.013), (0.0408, 0.013), (0.0408, 0.0016), (0, 0.0016)],
            "Gold", segs=32)
    # (x, y, z, rot x, rot y, rot z). Five in the lid, one that missed and lies on the bench.
    plugs = ((-0.014, 0.010, 0.0058, 0, 0, 24),
             (0.012, 0.016, 0.0058, 0, 0, -63),
             (0.016, -0.011, 0.0058, 0, 0, 118),
             (-0.012, -0.016, 0.0058, 180, 0, -15),
             (0.001, 0.001, 0.0118, 14, 6, 71),
             (0.066, -0.031, 0.0042, 0, 0, -37))
    for x, y, z, rx, ry, rz in plugs:
        local(p, (x, y, z), (rx, ry, rz))
        p.box((0.0116, 0.0215, 0.0080), (0, 0, 0), "ClearPlastic", bevel=0.0008)
        p.box((0.0090, 0.0062, 0.0005), (0, -0.0072, 0.0040), "Gold", bevel=0.0)
        p.box((0.0060, 0.0130, 0.0012), (0, 0.0030, -0.0050), "ClearPlastic", rot=(-9, 0, 0), bevel=0.0003)
        world(p)
    save(m, "jar_lid_plugs.glb")


# --------------------------------------------------------------------- paint tin
def paint_tin():
    m = kit.Model("PaintTin")
    p = m.root
    r, h = 0.080, 0.170
    p.lathe([(0, 0), (r - 0.001, 0), (r, 0.002), (r, h - 0.002), (r + 0.001, h), (r - 0.004, h),
             (r - 0.004, h - 0.005), (0, h - 0.005)], "PaintTin", segs=32)
    p.cyl(0.066, 0.003, (0, 0, h - 0.005), "PaintTin", segs=28, bevel=0.001)
    p.lathe([(r + 0.0003, 0.028), (r + 0.0003, 0.132)], "TinLabel", segs=32)
    # Dried drips from the rim, and what was wiped off on the lid. Wall paint, the same white as the walls.
    for ang, width, length in ((-108, 0.011, 0.062), (-96, 0.006, 0.118), (-83, 0.014, 0.041), (-61, 0.005, 0.083),
                               (35, 0.009, 0.050)):
        a = math.radians(ang)
        p.box((0.0012, width, length), ((r + 0.0006) * math.cos(a), (r + 0.0006) * math.sin(a), h - length / 2),
              "PaintDrip", rot=(0, 0, ang), bevel=0.0005)
        p.lathe(sphere_profile(width * 0.62, 6), "PaintDrip",
                loc=((r + 0.0008) * math.cos(a), (r + 0.0008) * math.sin(a), h - length), segs=8,
                scale=(0.45, 1.0, 1.2), rot=(0, 0, ang))
    p.lathe([(0, 0), (0.030, 0), (0.028, 0.0012), (0, 0.0016)], "PaintDrip", loc=(0.020, -0.046, h - 0.002),
            segs=14, scale=(1.0, 0.6, 1.0))
    p.lathe([(0, 0), (0.014, 0), (0.012, 0.001), (0, 0.0014)], "PaintDrip", loc=(-0.034, 0.012, h - 0.002), segs=10)
    # Wire handle lugs.
    for side in (-1, 1):
        p.cyl(0.006, 0.005, (side * (r - 0.001), 0, h - 0.040), "PaintTin", rot=(0, 90 * side, 0), segs=10)
    save(m, "paint_tin.glb")


for build in (mug, thermos, arm_lamp, cable_box, tyre, moving_box, power_strip, tube_fixture, window,
              advent_candlestick, radiator, jar_lid_plugs, paint_tin):
    if not ONLY or build.__name__ in ONLY:
        build()
print("PROPS_DONE")
