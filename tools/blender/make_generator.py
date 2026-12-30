"""Jocke's generator and what goes with it, and the torch. Exports three models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_generator.py

generator.glb      Tordyn D6, a small old 650 W air-cooled diesel in an open tube frame, 0.72 x 0.50 m,
                   bought second hand and looked after by somebody who counts on needing it. Two
                   wheels at one end, two rubber feet and two handles at the other. The panel is
                   on the front (-Y), the exhaust leaves at the back. Origin on the ground, centre.
                   Objects: Generator, PullHandle (the cord starts it), Needle (the voltmeter),
                   Led_Run, Flap_1, Flap_2 (the lids of the outlets, hinged at the top).
                   Markers: Outlet_1, Outlet_2 (Schuko, +Y of the marker is up), Start, Handle_L,
                   Handle_R, Exhaust, Cord_Exit, Needle_Pivot, Flap_Pivot_1, Flap_Pivot_2,
                   Label_Tape, Label_Fuel.
rubber_coupling.glb The far end of the outdoor lead: a rubber socket with the plug of the power
                   strip pushed into it. Along X. Markers: Lead_In (-X), Cable_Out (+X).
hand_torch.glb     A household torch for two D cells. It shines toward -Y. Origin where the hand
                   holds it. Objects: HandTorch, Bulb. Markers: Light, Label_Tape.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "GenGreen": ("#475443", 0.0, 0.45, 0.0, 1.0),
    "GenFrame": ("#232524", 0.2, 0.5, 0.0, 1.0),
    "GenCast": ("#7D7F7B", 0.6, 0.55, 0.0, 1.0),
    "GenRust": ("#573524", 0.1, 0.9, 0.0, 1.0),
    "GenSoot": ("#2B2623", 0.1, 0.85, 0.0, 1.0),
    "FuelStain": ("#1E1A12", 0.0, 0.18, 0.0, 0.55),
    "GenStencil": ("#D8D3C0", 0.0, 0.7, 0.0, 1.0),
    "GenLed": ("#39403A", 0.0, 0.25, 0.0, 1.0),
    "TorchRed": ("#8E2B22", 0.0, 0.42, 0.0, 1.0),
    "TorchMirror": ("#C9CBCB", 1.0, 0.12, 0.0, 1.0),
    "TorchBulb": ("#FFD9A0", 0.0, 0.3, 4.0, 1.0),
})
OUT = kit.out_dir(sys.argv)


def bends(points, radius=0.05, steps=4):
    """Round the corners of a path, the way a tube is bent."""
    out = [points[0]]
    for a, c, b in zip(points[:-2], points[1:-1], points[2:]):
        ca = [a[k] - c[k] for k in range(3)]
        cb = [b[k] - c[k] for k in range(3)]
        la, lb = math.dist(a, c), math.dist(b, c)
        r = min(radius, la * 0.45, lb * 0.45)
        p, q = [c[k] + ca[k] / la * r for k in range(3)], [c[k] + cb[k] / lb * r for k in range(3)]
        for i in range(steps + 1):
            t = i / steps
            out.append(tuple((1 - t) ** 2 * p[k] + 2 * t * (1 - t) * c[k] + t * t * q[k] for k in range(3)))
    out.append(points[-1])
    return out


def rust(part, rng, a, b, radius):
    """A patch where the paint has gone from a tube: round a part of it, with a torn edge."""
    along = [(b[k] - a[k]) / math.dist(a, b) for k in range(3)]
    side = (0.0, 0.0, 1.0) if abs(along[2]) < 0.5 else (0.0, -1.0, 0.0)
    out = (along[1] * side[2] - along[2] * side[1], along[2] * side[0] - along[0] * side[2], along[0] * side[1] - along[1] * side[0])
    length, turn, strips = math.dist(a, b), rng.uniform(0, 6.28), 9
    ends = []
    for i in range(strips + 1):
        lean = math.sin(math.pi * i / strips) ** 0.6
        ends.append((length * (0.5 - 0.5 * lean * rng.uniform(0.45, 1.0)), length * (0.5 + 0.5 * lean * rng.uniform(0.45, 1.0))))

    def at(i, s):
        w = turn + math.radians(24) * i
        return tuple(a[k] + along[k] * s + radius * (math.cos(w) * side[k] + math.sin(w) * out[k]) for k in range(3))
    for i in range(strips):
        corners = [at(i, ends[i][0]), at(i + 1, ends[i + 1][0]), at(i + 1, ends[i + 1][1]), at(i, ends[i][1])]
        part.poly(corners, "GenRust")
        part.poly(corners[::-1], "GenRust")


def generator():
    m = kit.Model("Generator")
    g = m.root
    R = 0.0135
    LOW, HIGH, HX, HY = 0.135, 0.610, 0.345, 0.235

    def pipe(points, mat="GenFrame", r=R, radius=0.055):
        g.tube(bends(points, radius), r, mat, segs=10, smooth=False)

    # The frame: one hoop on each long side, joined by four cross tubes.
    for y in (-HY, HY):
        pipe([(0.02, y, LOW), (HX, y, LOW), (HX, y, HIGH), (-HX, y, HIGH), (-HX, y, LOW), (0.02, y, LOW)])
    for x, z in ((HX, HIGH - 0.10), (-HX, HIGH - 0.10), (HX - 0.10, LOW), (-HX + 0.09, LOW)):
        g.tube([(x, -HY, z), (x, HY, z)], R, "GenFrame", segs=10, smooth=False)
    for y in (-0.10, 0.10):  # what the engine is bolted to
        g.box((0.56, 0.040, 0.006), (0, y, LOW + 0.016), "GenFrame", bevel=0.001)
    # Rust where the paint has been knocked off: at the welds, underneath, and one corner that hit something.
    for a, b in (((-HX, -HY, 0.215), (-HX, -HY, 0.262)), ((HX, -HY, 0.485), (HX, -HY, 0.532)), ((0.05, -HY, LOW), (0.17, -HY, LOW)),
                 ((-0.22, -HY, LOW), (-0.17, -HY, LOW)), ((-0.12, HY, HIGH), (0.02, HY, HIGH)), ((-0.26, -HY, HIGH), (-0.225, -HY, HIGH)),
                 ((HX - 0.10, -0.20, LOW), (HX - 0.10, -0.11, LOW)), ((-HX, HY, 0.30), (-HX, HY, 0.42))):
        rust(g, m.rng, a, b, R + 0.0005)

    # Wheels at one end, feet at the other.
    ax, az, wr = HX - 0.045, 0.118, 0.118
    g.cyl(0.008, 2 * HY + 0.150, (ax, HY + 0.075, az), "BareZinc", rot=(90, 0, 0), segs=10)
    for side in (-1, 1):
        y = side * (HY + 0.045)
        g.lathe([(0.074, -0.021), (0.080, -0.022), (wr - 0.012, -0.024), (wr, -0.014), (wr, 0.014), (wr - 0.012, 0.024), (0.080, 0.022), (0.074, 0.021), (0.074, -0.021)],
                "TyreRubber", loc=(ax, y, az), rot=(90, 0, 0), segs=26)
        g.lathe([(0, -0.012), (0.074, -0.012), (0.076, 0.0), (0.074, 0.012), (0, 0.012)], "GenRust" if side > 0 else "RimSteel",
                loc=(ax, y, az), rot=(90, 0, 0), segs=22)
        g.cyl(0.015, 0.058, (ax, y + 0.029, az), "BareZinc", rot=(90, 0, 0), segs=12)
        g.box((0.040, 0.006, 0.060), (ax, side * (HY - 0.010), az + 0.010), "GenFrame", bevel=0.001)
        g.box((0.030, 0.026, 0.110), (-HX + 0.055, side * (HY - 0.004), 0.080), "GenFrame", bevel=0.002)
        g.cyl(0.024, 0.026, (-HX + 0.055, side * (HY - 0.004), 0.0), "RubberBlack", segs=14, bevel=0.004)
        # The handles fold down on a bolt. One grip is worn through and wound with tape.
        hy = side * (HY - 0.045)
        g.tube(bends([(-HX + 0.02, hy, 0.455), (-HX - 0.05, hy, 0.455), (-HX - 0.27, hy, 0.440)], 0.03), 0.011, "GenFrame", segs=10, smooth=False)
        g.tube([(-HX - 0.150, hy, 0.4482), (-HX - 0.280, hy, 0.4394)], 0.0165, "RubberBlack" if side < 0 else "MaskingTape", segs=12, smooth=False)
        g.box((0.040, 0.014, 0.040), (-HX + 0.004, hy, 0.462), "GenFrame", bevel=0.002)
        g.box((0.010, 0.014, 0.064), (-HX, hy, 0.482), "GenFrame", bevel=0.001)  # it hangs from the cross tube
        g.cyl(0.008, 0.030, (-HX + 0.004, hy + 0.015, 0.462), "ScrewZinc", rot=(90, 0, 0), segs=6)
        m.marker("Handle_" + ("L" if side < 0 else "R"), (-HX - 0.21, hy, 0.444))

    # Engine: crankcase, one leaning cylinder with fins, the rocker cover, the air filter.
    g.box((0.190, 0.220, 0.190), (-0.085, 0.0, 0.245), "GenCast", bevel=0.022, segs=2)
    g.box((0.150, 0.170, 0.020), (-0.085, 0.0, 0.160), "GenCast", bevel=0.004)
    for i in range(8):
        g.box((0.150 - 0.004 * (i % 2), 0.156, 0.0045), (-0.085, 0.012 + i * 0.0008, 0.346 + i * 0.0112), "GenCast", bevel=0.0008)
    g.box((0.092, 0.100, 0.100), (-0.085, 0.012, 0.385), "GenCast", bevel=0.006)
    g.box((0.118, 0.120, 0.034), (-0.085, 0.018, 0.446), "GenFrame", bevel=0.008, segs=2)
    g.cyl(0.015, 0.024, (-0.115, -0.112, 0.215), "BlackPlastic", rot=(90, 0, 0), segs=12, bevel=0.003)  # oil
    g.cyl(0.050, 0.095, (-0.215, -0.085, 0.395), "GenFrame", rot=(0, 90, 0), segs=20, bevel=0.006)
    g.cyl(0.006, 0.010, (-0.226, -0.085, 0.395), "ScrewZinc", rot=(0, 90, 0), segs=6)
    # The fuel line, and the injector pipe that sweats.
    g.tube([(-0.14, -0.10, 0.475), (-0.165, -0.125, 0.40), (-0.150, -0.120, 0.31), (-0.11, -0.112, 0.27)], 0.0042, "BlackPlastic", segs=7)
    g.tube([(-0.06, -0.110, 0.29), (-0.045, -0.128, 0.36), (-0.060, -0.090, 0.430)], 0.0030, "BareZinc", segs=7)
    # Recoil starter: a drum with slots at the engine's end.
    g.lathe([(0.0, 0.0), (0.050, 0.0), (0.060, 0.006), (0.104, 0.012), (0.110, 0.022), (0.110, 0.055), (0.0, 0.055)], "GenGreen",
            loc=(-0.236, 0.010, 0.255), rot=(0, 90, 0), segs=28)
    for i in range(9):
        a = math.radians(20 + i * 40)
        g.box((0.0012, 0.009, 0.034), (-0.2286, 0.010 + 0.078 * math.sin(a), 0.255 + 0.078 * math.cos(a)), "PortCavity",
              rot=(math.degrees(-a), 0, 0), bevel=0.0)
    g.cyl(0.012, 0.016, (-0.232, -0.078, 0.325), "BlackPlastic", rot=(55, 0, 0), segs=12)
    m.marker("Cord_Exit", (-0.232, -0.090, 0.333))
    pull = m.part("PullHandle")
    pull.box((0.105, 0.022, 0.018), (-0.232, -0.100, 0.341), "BlackPlastic", bevel=0.007, segs=2)
    pull.cyl(0.0075, 0.016, (-0.232, -0.090, 0.333), "BlackPlastic", rot=(55, 0, 0), segs=10)

    # Alternator: a ribbed drum with a louvred end.
    g.lathe([(0.0, 0.0), (0.108, 0.0), (0.112, 0.006), (0.112, 0.205), (0.100, 0.232), (0.0, 0.236)], "GenCast",
            loc=(0.010, 0, 0.255), rot=(0, 90, 0), segs=30)
    for i in range(14):
        a = 2 * math.pi * i / 14
        if abs(math.sin(a)) < 0.2 and math.cos(a) < 0:
            continue
        g.box((0.170, 0.005, 0.009), (0.105, 0.114 * math.sin(a), 0.255 + 0.114 * math.cos(a)), "GenCast", rot=(math.degrees(-a), 0, 0), bevel=0.001)
    for i in range(7):
        g.box((0.004, 0.130 - abs(i - 3) * 0.016, 0.007), (0.2465, 0, 0.255 + (i - 3) * 0.020), "PortCavity", bevel=0.0)

    # Silencer at the back, burnt brown, with the pipe turned away from whoever stands at the panel.
    g.lathe([(0, 0), (0.046, 0), (0.054, 0.010), (0.054, 0.190), (0.046, 0.200), (0, 0.200)], "GenRust", loc=(-0.120, 0.150, 0.405), rot=(0, 90, 0), segs=20)
    g.tube([(-0.075, 0.070, 0.385), (-0.075, 0.115, 0.392), (-0.075, 0.140, 0.402)], 0.015, "GenSoot", segs=10)
    g.tube([(0.070, 0.150, 0.405), (0.115, 0.158, 0.405), (0.140, 0.205, 0.405), (0.142, 0.262, 0.402)], 0.0135, "GenSoot", segs=10)
    for i in range(5):  # the guard over it
        g.box((0.190, 0.0025, 0.007), (-0.020, 0.213, 0.366 + i * 0.019), "GenFrame", bevel=0.0)
    for x in (-0.108, 0.068):
        g.box((0.010, 0.003, 0.094), (x, 0.2145, 0.404), "GenFrame", bevel=0.0)
        g.cyl(0.004, 0.018, (x, 0.2145, 0.404), "GenFrame", rot=(90, 0, 0), segs=8)
    m.marker("Exhaust", (0.142, 0.268, 0.402))

    # Tank: pressed steel in two halves with the seam standing out, and a cap that never quite closed.
    g.box((0.500, 0.370, 0.066), (0.010, 0.0, 0.510), "GenGreen", bevel=0.024, segs=3)
    g.box((0.500, 0.370, 0.080), (0.010, 0.0, 0.556), "GenGreen", bevel=0.034, segs=4)
    g.box((0.522, 0.392, 0.004), (0.010, 0.0, 0.527), "GenGreen", bevel=0.001)
    for x, y in ((-0.235, -0.16), (0.255, -0.16), (-0.235, 0.16), (0.255, 0.16)):
        g.cyl(0.008, 0.006, (x, y, 0.529), "ScrewZinc", segs=6)
        g.box((0.040, 0.026, 0.004), (x + (0.018 if x > 0 else -0.018), y, 0.5235), "GenFrame", bevel=0.001)
    g.cyl(0.034, 0.024, (-0.100, 0.030, 0.592), "BlackPlastic", segs=22, bevel=0.005)
    for i in range(6):
        a = math.pi * 2 * i / 6
        g.box((0.010, 0.005, 0.018), (-0.100 + 0.034 * math.cos(a), 0.030 + 0.034 * math.sin(a), 0.605), "BlackPlastic", rot=(0, 0, math.degrees(a)), bevel=0.001)
    # Diesel does not dry. It ran from the cap to the edge and down the front, more than once.
    top = 0.5965
    g.poly([(-0.150, 0.000, top), (-0.128, -0.050, top), (-0.137, -0.150, top), (-0.092, -0.150, top), (-0.082, -0.060, top), (-0.052, -0.010, top), (-0.058, 0.060, top), (-0.130, 0.072, top)], "FuelStain")
    front = -0.1856
    g.poly([(-0.140, front, 0.500), (-0.121, front, 0.488), (-0.106, front, 0.497), (-0.090, front, 0.552), (-0.132, front, 0.552)], "FuelStain")
    # Scratches to bare rust on the edge the straps go over.
    for x, w in ((0.120, 0.050), (0.205, 0.022), (-0.205, 0.030)):
        g.box((w, 0.0040, 0.0044), (x, -0.1945, 0.5272), "GenRust", bevel=0.0)
    # Name on the front of the tank.
    g.text("TORDYN", 0.040, (0.115, front - 0.0004, 0.558), "GenStencil", bold=True)
    g.text("D6", 0.024, (0.200, front - 0.0004, 0.512), "GenStencil", bold=True)
    g.text("DIESEL", 0.013, (0.052, front - 0.0004, 0.511), "GenStencil")
    m.marker("Label_Fuel", (-0.100, -0.030, 0.6185), rot=(-90, 0, 0))

    # The panel, on the front under the tank, on two brackets.
    px, pz, pw, ph, py = 0.150, 0.335, 0.300, 0.190, -0.195
    g.box((pw, 0.070, ph), (px, py + 0.035, pz), "GenFrame", bevel=0.004)
    g.box((pw - 0.014, 0.002, ph - 0.014), (px, py - 0.0006, pz), "BareZinc", bevel=0.0005)
    for x in (px - 0.105, px + 0.090):
        g.box((0.026, 0.034, 0.066), (x, -0.148, 0.457), "GenFrame", bevel=0.002)
    for sx in (-1, 1):
        for sz in (-1, 1):
            g.cyl(0.0035, 0.0016, (px + sx * (pw / 2 - 0.013), py - 0.0014, pz + sz * (ph / 2 - 0.013)), "ScrewZinc", rot=(90, 0, 0), segs=8)
    face = py - 0.0016
    # Voltmeter.
    vx, vz = px - 0.098, pz + 0.045
    g.box((0.064, 0.010, 0.058), (vx, face - 0.004, vz), "BlackPlastic", bevel=0.003)
    g.box((0.054, 0.001, 0.040), (vx, face - 0.0094, vz + 0.005), "Paper", bevel=0.0)
    for i in range(7):
        a = math.radians(-48 + 16 * i)
        g.box((0.0009, 0.0004, 0.0052), (vx + 0.029 * math.sin(a), face - 0.0101, vz - 0.014 + 0.032 * math.cos(a)), "PrintDark", rot=(0, math.degrees(a), 0), bevel=0.0)
    g.text("V", 0.008, (vx + 0.018, face - 0.0102, vz - 0.007), "PrintDark")
    needle = m.part("Needle", weighted=False)
    needle.box((0.0010, 0.0004, 0.029), (vx, face - 0.0106, vz - 0.0005), "FaultRed" if "FaultRed" in kit.MATERIALS else "FaluRed", bevel=0.0)
    m.marker("Needle_Pivot", (vx, face - 0.0106, vz - 0.015))
    # Breaker, lamp, hour counter.
    g.box((0.034, 0.012, 0.050), (px - 0.036, face - 0.005, pz + 0.045), "BlackPlastic", bevel=0.002)
    g.box((0.014, 0.012, 0.016), (px - 0.036, face - 0.013, pz + 0.050), "GenStencil", rot=(-18, 0, 0), bevel=0.002)
    g.cyl(0.0075, 0.004, (px + 0.010, face, pz + 0.058), "BareZinc", rot=(90, 0, 0), segs=14)
    led = m.part("Led_Run", weighted=False)
    led.cyl(0.0052, 0.005, (px + 0.010, face - 0.0025, pz + 0.058), "GenLed", rot=(90, 0, 0), segs=12, bevel=0.0015)
    g.box((0.044, 0.004, 0.018), (px + 0.020, face - 0.001, pz + 0.026), "BlackPlastic", bevel=0.001)
    g.text("0417.3", 0.0095, (px + 0.020, face - 0.0034, pz + 0.026), "GenStencil")
    # The choke-like lever that lets the pressure out while the cord is pulled is on the engine.
    g.box((0.010, 0.040, 0.006), (-0.052, -0.050, 0.468), "FaluRed", rot=(0, 0, 25), bevel=0.002)
    # Two outlets with spring lids. +Y of the marker is up.
    for n, x in ((1, px - 0.075), (2, px + 0.050)):
        z = pz - 0.043
        g.box((0.072, 0.012, 0.072), (x, face - 0.005, z), "BlackPlastic", bevel=0.004, segs=2)
        g.lathe([(0.0195, 0.0), (0.0250, 0.0), (0.0250, 0.010), (0.0195, 0.010), (0.0195, 0.0)], "BlackPlastic", loc=(x, face - 0.010, z), rot=(90, 0, 0), segs=24)
        g.cyl(0.0195, 0.0006, (x, face - 0.0106, z), "SocketDark", rot=(90, 0, 0), segs=24)
        for dx in (-0.0095, 0.0095):
            g.cyl(0.0027, 0.0003, (x + dx, face - 0.0114, z), "PortCavity", rot=(90, 0, 0), segs=10)
        for dz in (-0.0172, 0.0172):
            g.box((0.0045, 0.0030, 0.0032), (x, face - 0.0124, z + dz), "BareZinc", bevel=0.0)
        flap = m.part("Flap_%d" % n)
        flap.cyl(0.0285, 0.005, (x, face - 0.0205, z), "BlackPlastic", rot=(90, 0, 0), segs=24, bevel=0.0015)
        flap.box((0.026, 0.005, 0.016), (x, face - 0.0230, z + 0.030), "BlackPlastic", bevel=0.0015)
        flap.box((0.020, 0.008, 0.006), (x, face - 0.0245, z - 0.029), "BlackPlastic", bevel=0.0015)
        m.marker("Flap_Pivot_%d" % n, (x, face - 0.018, z + 0.036))
        m.marker("Outlet_%d" % n, (x, face - 0.0110, z))
        g.text(str(n), 0.012, (x + 0.043, face - 0.0006, z + 0.026), "PrintDark", bold=True)
    g.text("230 V  50 Hz", 0.0085, (px + 0.095, face - 0.0006, pz + 0.070), "PrintDark")
    g.text("MAX 650 W", 0.0085, (px + 0.095, face - 0.0006, pz + 0.057), "PrintDark")
    m.marker("Start", (-0.232, -0.100, 0.341))
    # Jocke's masking tape along the top edge of the panel's bracket plate, one end coming loose.
    g.box((0.190, 0.0004, 0.022), (-0.105, -0.1866, 0.5745), "MaskingTape", rot=(0, 1.2, 0), bevel=0.0)
    m.marker("Label_Tape", (-0.196, -0.1872, 0.5745), rot=(0, 1.2, 0))
    m.export(os.path.join(OUT, "generator.glb"))


def coupling():
    m = kit.Model("RubberCoupling")
    c = m.root
    c.lathe([(0, 0), (0.0085, 0), (0.0095, 0.004), (0.0095, 0.030), (0.021, 0.042), (0.0245, 0.048), (0.0245, 0.086), (0.0225, 0.089), (0, 0.089)],
            "RubberBlack", loc=(-0.089, 0, 0), rot=(0, 90, 0), segs=20)
    for i in range(5):
        c.lathe([(0.0092, 0), (0.0108, 0.002), (0.0092, 0.004)], "RubberBlack", loc=(-0.086 + i * 0.0055, 0, 0), rot=(0, 90, 0), segs=16)
    c.lathe([(0, 0), (0.0190, 0), (0.0192, 0.012), (0.0165, 0.020), (0.0085, 0.034), (0.0065, 0.048), (0, 0.048)], "BlackPlastic", loc=(0, 0, 0), rot=(0, 90, 0), segs=20)
    m.marker("Lead_In", (-0.089, 0, 0))
    m.marker("Cable_Out", (0.048, 0, 0))
    m.export(os.path.join(OUT, "rubber_coupling.glb"))


def torch():
    m = kit.Model("HandTorch")
    t = m.root
    # Profile from the back end to the front. It lies along -Y, so the lathe is tipped over.
    along = {"loc": (0, 0.085, 0), "rot": (90, 0, 0)}
    t.lathe([(0, 0), (0.0175, 0), (0.0195, 0.003), (0.0195, 0.016), (0.0185, 0.018), (0.0185, 0.120), (0.0210, 0.130), (0.0300, 0.150), (0.0320, 0.154),
             (0.0320, 0.158)], "TorchRed", segs=24, **along)
    t.lathe([(0.0320, 0.158), (0.0335, 0.159), (0.0335, 0.173), (0.0315, 0.176), (0.0285, 0.176)], "BlackPlastic", segs=28, **along)
    for i in range(12):  # ribs for the grip
        a = 2 * math.pi * i / 12
        if i in (2, 3, 4):
            continue
        t.box((0.0040, 0.078, 0.0022), (0.0186 * math.cos(a), 0.028, 0.0186 * math.sin(a)), "TorchRed", rot=(0, math.degrees(-a) + 90, 0), bevel=0.0008)
    t.lathe([(0.0285, 0.172), (0.0205, 0.160), (0.0080, 0.150), (0.0040, 0.149)], "TorchMirror", segs=24, side="in", **along)
    t.cyl(0.0285, 0.0010, (0, -0.0885, 0), "ClearPlastic", rot=(90, 0, 0), segs=24)
    bulb = m.part("Bulb", weighted=False)
    bulb.lathe([(0, 0), (0.0034, 0.001), (0.0042, 0.006), (0.0030, 0.011), (0, 0.0125)], "TorchBulb", segs=12, loc=(0, -0.066, 0), rot=(90, 0, 0))
    # Slide switch on top, and the tape that says where it belongs.
    t.box((0.013, 0.034, 0.004), (0, -0.014, 0.0190), "BlackPlastic", bevel=0.0012)
    t.box((0.008, 0.012, 0.005), (0, -0.021, 0.0222), "StripWhite", bevel=0.0012)
    t.box((0.013, 0.060, 0.0006), (0, 0.040, 0.01885), "MaskingTape", rot=(0, 0, 1.5), bevel=0.0)
    m.marker("Label_Tape", (0, 0.040, 0.0193), rot=(-90, 0, 0))
    m.marker("Light", (0, -0.094, 0))
    m.export(os.path.join(OUT, "hand_torch.glb"))


generator()
coupling()
torch()
