"""The two things evening 10 brings: Bergfors' server with two network ports, and the start lamp from the folkrace track.
Exports two models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_care_c3_things.py      (ONLY=g240: only that one)

g240.glb        Bergfors G240, a tower server, 220 wide, 440 high on its feet, 600 deep. Front faces -Y, origin at the bottom
                centre under the four feet. It is new: graphite front, slanted air slots, a door over the disks with a lock, and the
                key still in it on a loop of string. A corner of the protective film was never pulled off.
                Parts G240, PowerLed, DiskLed, DiskLed_2 (front), Led_01, Act_01, Led_02, Act_02 (rear, beside the ports).
                Markers Port_01 (left, seen from behind) and Port_02, Tab_01, Tab_02, Cable_Power, Power_Button.
start_lamp.glb  2 mm of steel, 620 x 240, that hung at the start of a folkrace track. Front faces -Y. Origin: the middle of the
                plate's lower edge, in its front face. Hoods reach 63 mm forward, the relay box 48 mm back.
                Red_1..4 and Green_1..3 are the glass when it burns. Dark glass lies right behind each of them in the plate's own
                mesh, so a lamp is put out by hiding its part. There is no Green_4: tape covers the hole.
                Chain_L and Chain_R are parts of their own, hanging straight. Hide them while the lamp stands on a counter.
                Markers Tape_1..4 (the middle of each strip of masking tape, where a name is written), Hook_L, Hook_R (what the
                chains hang on, both at one height), Cable_Out (under the relay box, the lead goes down).
"""
import math
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
IN_REPO = os.path.exists(os.path.join(HERE, "kit.py"))
sys.path.insert(0, HERE if IN_REPO else os.environ["MSP_KIT_DIR"])

import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

import kit  # noqa: E402
import marks  # noqa: E402

OUT = os.environ.get("MSP_OUT_DIR") or (kit.out_dir(sys.argv) if IN_REPO else os.path.join(HERE, "..", "models"))
kit.TEXT_STEPS = 3
for _name, _value in {
    "G240Shell": ("#8B8E8D", 0.2, 0.48, 0.0, 1.0),
    "G240Bezel": ("#3B3F42", 0.0, 0.55, 0.0, 1.0),
    "G240Door": ("#4A4F52", 0.0, 0.5, 0.0, 1.0),
    "G240Film": ("#BCD3DF", 0.0, 0.12, 0.0, 0.30),
    "TrackPaint": ("#3F4643", 0.1, 0.62, 0.0, 1.0),
    "TrackRust": ("#5B3322", 0.1, 0.92, 0.0, 1.0),
    "TrackRustMid": ("#683C28", 0.1, 0.92, 0.0, 1.0),
    "TrackRustPale": ("#7D4A30", 0.1, 0.88, 0.0, 1.0),
    "TrackTin": ("#8F9391", 0.6, 0.5, 0.0, 1.0),
    "TrackMud": ("#5F4E3B", 0.0, 0.97, 0.0, 1.0),
    "TrackMudDry": ("#8B7759", 0.0, 0.97, 0.0, 1.0),
    "RelayGrey": ("#9DA09C", 0.0, 0.55, 0.0, 1.0),
    "StartRedGlass": ("#66150F", 0.0, 0.1, 0.0, 1.0),
    "StartGreenGlass": ("#174C31", 0.0, 0.1, 0.0, 1.0),
    "StartRedRim": ("#B0120A", 0.0, 0.2, 0.7, 1.0),
    "StartRedLit": ("#DC1A0C", 0.0, 0.2, 1.4, 1.0),
    "StartRedCore": ("#FF4A20", 0.0, 0.2, 2.4, 1.0),
    "StartGreenRim": ("#07702E", 0.0, 0.2, 0.7, 1.0),
    "StartGreenLit": ("#0E9C3E", 0.0, 0.2, 1.3, 1.0),
    "StartGreenCore": ("#4FE07A", 0.0, 0.2, 1.9, 1.0),
}.items():
    kit.MATERIALS.setdefault(_name, _value)

HOME = Matrix.Identity(4)
FACE = (90, 0, 0)       # turns something that stands on Z so that it stands out of a front, along -Y


def rough(x, z, scale, seed=0.0):
    """Uneven, between about -1 and 1, and the same on every run."""
    return noise.noise(Vector((x * scale, z * scale, seed))) + 0.5 * noise.noise(Vector((x * scale * 2.3, z * scale * 2.3, seed + 7.0)))


def soft(x, z, scale, seed=0.0):
    """The same without the small waves, for lines that are drawn on a coarse sheet."""
    return noise.noise(Vector((x * scale, z * scale, seed)))


def smooth(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3.0 - 2.0 * t)


def steps(lo, hi, step):
    n = max(1, round((hi - lo) / step))
    return [lo + (hi - lo) * i / n for i in range(n + 1)]


# ---- Sheets whose edges and colours follow a line, not the squares they are built of ----

def flat_sheet(xs, zs):
    """Triangles in the plane y = 0, facing -Y."""
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    rows = [[tmp.verts.new((x, 0.0, z)) for x in xs] for z in zs]
    for j in range(len(zs) - 1):
        for i in range(len(xs) - 1):
            a, b, c, d = rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]
            for tri in (((a, b, c), (a, c, d)) if (i + j) % 2 else ((a, b, d), (b, c, d))):
                tmp.faces.new(tri)
    return tmp


def cut_along(tmp, field):
    """Cut every triangle where field(x, z) is zero. Says which faces lie on the positive side."""
    value = {}
    for v in tmp.verts:
        f = field(v.co.x, v.co.z)
        value[v] = f if abs(f) > 1e-7 else 1e-7
    for edge in tmp.edges[:]:
        a, b = edge.verts
        if (value[a] > 0.0) != (value[b] > 0.0):
            _edge, new = bmesh.utils.edge_split(edge, a, value[a] / (value[a] - value[b]))
            value[new] = 0.0
    for face in tmp.faces[:]:
        on_line = [v for v in face.verts if value[v] == 0.0]
        if len(on_line) == 2 and len(face.verts) > 3:
            bmesh.utils.face_split(face, on_line[0], on_line[1])
    inside = {f for f in tmp.faces if sum(value[v] for v in f.verts) > 0.0}
    bmesh.ops.triangulate(tmp, faces=[f for f in tmp.faces if len(f.verts) > 3])
    return inside


def keep(tmp, field):
    cut_along(tmp, field)
    # asked again: the cut may have made more triangles
    gone = [f for f in tmp.faces if field(f.calc_center_median().x, f.calc_center_median().z) < 0.0]
    bmesh.ops.delete(tmp, geom=gone, context="FACES")


def lay(part, tmp, colours, place, both=False, thin=0.0):
    """Colour a flat sheet, bend it into shape and add it. colours: (material, field), the last one with no field.
    `place(x, z)` gives the point in the part's own frame. `thin`: triangles that turn less than so many degrees become one."""
    for _mat, field in colours:
        if field is not None:
            cut_along(tmp, field)
    for face in tmp.faces:
        c = face.calc_center_median()
        face.smooth = True
        face.material_index = part._mat_index(next(mat for mat, field in colours if field is None or field(c.x, c.z) > 0.0))
    uv = tmp.loops.layers.uv.active
    for face in tmp.faces:
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co.x, loop.vert.co.z)
    for v in tmp.verts:
        v.co = part.xform @ Vector(place(v.co.x, v.co.z))
    if thin:
        bmesh.ops.dissolve_limit(tmp, angle_limit=math.radians(thin), use_dissolve_boundaries=False, verts=tmp.verts[:], edges=tmp.edges[:], delimit={"MATERIAL"})
        bmesh.ops.triangulate(tmp, faces=tmp.faces[:])
    mesh = bpy.data.meshes.new("tmp")
    tmp.to_mesh(mesh)
    part.bm.from_mesh(mesh)
    if both:
        bmesh.ops.reverse_faces(tmp, faces=tmp.faces[:])
        tmp.to_mesh(mesh)
        part.bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    tmp.free()


def grid(part, rows, mat, flip=False):
    """A surface through rows of points."""
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    verts = [[tmp.verts.new(p) for p in row] for row in rows]
    for lo, hi in zip(verts[:-1], verts[1:]):
        for i in range(len(lo) - 1):
            quad = (lo[i], lo[i + 1], hi[i + 1], hi[i])
            tmp.faces.new(quad[::-1] if flip else quad)
    part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


# ---- Bergfors G240 ----

W, D, H, FOOT = 0.220, 0.600, 0.440, 0.016
FY = -D / 2
BEZEL, REAR = 0.034, 0.0175
DOOR_LO, DOOR_HI = 0.142, 0.346


def g240():
    m = kit.Model("G240")
    b = m.root
    dark = "PortCavity"
    mid = (BEZEL - REAR) / 2
    b.box((W - 0.004, D - BEZEL - REAR + 0.002, H - FOOT), (0, mid, (H + FOOT) / 2), "G240Shell", bevel=0.0012)
    for side in (-1, 1):
        # the cover is one sheet with a folded edge, held by two thumb screws at the back
        b.box((0.0016, D - BEZEL - 0.030, H - FOOT - 0.022), (side * (W / 2 - 0.0014), mid - 0.003, (H + FOOT) / 2), "G240Shell", bevel=0.0007)
        b.box((0.0010, 0.420, 0.0040), (side * (W / 2 - 0.0005), 0.015, 0.392), "G240Shell", bevel=0.0009)
        b.box((0.0010, 0.420, 0.0040), (side * (W / 2 - 0.0005), 0.015, 0.060), "G240Shell", bevel=0.0009)
        for k in range(12):     # air for the cards, low down behind the front
            b.box((0.0006, 0.0050, 0.0500), (side * (W / 2 - 0.0004), -0.205 + k * 0.0112, 0.108), dark, rot=(14, 0, 0), bevel=0.0)
        for fy in (-0.245, 0.245):
            b.lathe([(0, 0), (0.0165, 0), (0.0185, 0.0020), (0.0170, FOOT + 0.001), (0, FOOT + 0.001)], "RubberBlack", (side * 0.082, fy, 0), segs=18)
    # the handle of the right-hand cover, in the maker's brown
    b.box((0.0008, 0.092, 0.026), (W / 2 - 0.0002, 0.176, 0.356), dark, bevel=0.0)
    b.box((0.0034, 0.076, 0.012), (W / 2 - 0.0004, 0.176, 0.361), "ServerTouch", bevel=0.0012)

    # Front: a block above the door, one below it, two posts between them.
    by = FY + BEZEL / 2
    b.box((W, BEZEL, H - DOOR_HI), (0, by, (H + DOOR_HI) / 2), "G240Bezel", bevel=0.0055, segs=2)
    b.box((W, BEZEL, DOOR_LO - FOOT + 0.004), (0, by, (DOOR_LO + FOOT - 0.004) / 2), "G240Bezel", bevel=0.0055, segs=2)
    door_w = 0.198
    post = (W - door_w - 0.003) / 2
    for side in (-1, 1):
        b.box((post, BEZEL - 0.002, DOOR_HI - DOOR_LO + 0.014), (side * (W - post) / 2, by + 0.001, (DOOR_LO + DOOR_HI) / 2), "G240Bezel", bevel=0.0012)
    b.box((door_w + 0.006, 0.004, DOOR_HI - DOOR_LO + 0.006), (0, FY + 0.018, (DOOR_LO + DOOR_HI) / 2), dark, bevel=0.0)

    # The door over the disks: hinges on the left, a strip of smoked plastic for their lights, six long slots.
    dz, dh = (DOOR_LO + DOOR_HI) / 2, DOOR_HI - DOOR_LO - 0.003
    dy = FY - 0.0040
    b.box((door_w, 0.014, dh), (0, dy + 0.007, dz), "G240Door", bevel=0.0030, segs=2)
    for z in (dz - 0.070, dz + 0.070):
        b.cyl(0.0036, 0.026, (-W / 2 + 0.0085, FY - 0.0006, z - 0.013), "BlackPlastic", segs=12, bevel=0.0006)
    b.box((0.1500, 0.0006, 0.0120), (-0.013, dy - 0.0001, dz + 0.0800), "ScreenGlass", bevel=0.0)
    for k, name in enumerate(("DiskLed", "DiskLed_2")):
        led = m.part(name, weighted=False)
        led.box((0.0052, 0.0014, 0.0030), (-0.072 + k * 0.0125, dy - 0.0005, dz + 0.0800), "LedOff", bevel=0.0)
    for k in range(6):
        z = dz + 0.054 - k * 0.0215
        b.box((0.1240, 0.0006, 0.0085), (-0.025, dy - 0.0001, z), dark, bevel=0.0)
        b.box((0.1240, 0.0040, 0.0011), (-0.025, dy + 0.0004, z + 0.0050), "G240Door", rot=(-24, 0, 0), bevel=0.0004)
    b.box((0.0340, 0.0006, 0.0460), (0.0690, dy - 0.0001, dz - 0.056), dark, bevel=0.0)          # where the fingers go in
    b.box((0.0300, 0.0044, 0.0110), (0.0690, dy - 0.0010, dz - 0.040), "ServerTouch", bevel=0.0016)

    # The lock, and the key nobody has put away. The string went through a hole in the paper bag it came in.
    kx, kz = 0.0700, dz + 0.030
    b.cyl(0.0098, 0.0022, (kx, dy, kz), "BareZinc", rot=FACE, segs=22, bevel=0.0007)
    b.cyl(0.0066, 0.0030, (kx, dy, kz), "SilverPlastic", rot=FACE, segs=18, bevel=0.0005)
    b.xform = kit._matrix((kx, dy - 0.0030, kz), (0, 24, 0))
    b.box((0.0018, 0.0100, 0.0056), (0, -0.0045, 0), "BareZinc", bevel=0.0003)
    b.lathe([(0.0032, 0), (0.0098, 0), (0.0098, 0.0017), (0.0032, 0.0017), (0.0032, 0)], "BareZinc", (-0.00085, -0.0180, 0), rot=(0, 90, 0), segs=18)
    hole = b.xform @ Vector((0, -0.0205, 0))
    b.xform = HOME
    away = dy - 0.0011
    b.tube([hole + Vector((0.0022, 0, 0.0004)), hole + Vector((0.0046, 0.0016, -0.0090)), (kx + 0.0105, away - 0.0060, kz - 0.026), (kx + 0.0125, away - 0.0008, kz - 0.046),
            (kx + 0.0070, away - 0.0040, kz - 0.063), (kx - 0.0010, away - 0.0040, kz - 0.066), (kx - 0.0080, away - 0.0008, kz - 0.056), (kx - 0.0068, away - 0.0050, kz - 0.032),
            hole + Vector((-0.0046, 0.0014, -0.0100)), hole + Vector((-0.0022, 0, 0.0004)), hole + Vector((0.0022, 0, 0.0004))], 0.00085, "PaperShade", segs=6, step=0.004)
    b.box((0.0042, 0.0032, 0.0036), (kx - 0.0010, away - 0.0040, kz - 0.0665), "PaperShade", rot=(0, 20, 0), bevel=0.0010)      # the knot
    for turn, x in ((18, -0.0035), (-10, 0.0012)):
        b.tube([(kx - 0.0010, away - 0.0040, kz - 0.0670), (kx + x, away - 0.0025, kz - 0.0780)], 0.0007, "PaperShade", segs=5, smooth=False)

    # Above the door: a thin DVD drive, two USB sockets, the button.
    oz = 0.3700
    b.box((0.1330, 0.0008, 0.0165), (-0.0290, FY - 0.0001, oz), dark, bevel=0.0)
    b.box((0.1290, 0.0030, 0.0128), (-0.0290, FY - 0.0011, oz), "BlackPlastic", bevel=0.0008)
    b.box((0.1210, 0.0004, 0.0007), (-0.0290, FY - 0.0027, oz + 0.0026), dark, bevel=0.0)
    b.box((0.0120, 0.0014, 0.0032), (0.0220, FY - 0.0030, oz - 0.0024), "ServerBlank", bevel=0.0005)
    b.text("DVD", 0.0040, (-0.0800, FY - 0.0028, oz - 0.0024), "PrintLight", bold=True)
    for k in range(2):
        b.box((0.0068, 0.0006, 0.0142), (0.0525 + k * 0.0125, FY - 0.0002, oz), "BareZinc", bevel=0.0)
        b.box((0.0048, 0.0006, 0.0122), (0.0525 + k * 0.0125, FY - 0.0004, oz), dark, bevel=0.0)
    px, pz = 0.0790, 0.4080
    b.cyl(0.0132, 0.0012, (px, FY + 0.0002, pz), dark, rot=FACE, segs=26)
    b.cyl(0.0115, 0.0034, (px, FY, pz), "SilverPlastic", rot=FACE, segs=26, bevel=0.0012)
    b.box((0.0011, 0.0004, 0.0056), (px, FY - 0.0035, pz + 0.0024), "PrintDark", bevel=0.0)
    m.marker("Power_Button", (px, FY - 0.0034, pz))
    led = m.part("PowerLed", weighted=False)
    led.box((0.0030, 0.0016, 0.0085), (px - 0.0205, FY - 0.0005, pz), "LedOff", bevel=0.0)

    # Below the door: the name, and air slots that lean, in two rows of different height.
    marks.bergfors(b, -0.0900, 0.1220, 0.0110, "PrintLight", FY - 0.0004, light="SilverPlastic")
    b.text("G240", 0.0130, (0.0740, FY - 0.0004, 0.1218), "PrintLight", bold=True)
    for z, high, lean in ((0.0830, 0.0360, 20), (0.0430, 0.0260, 20)):
        for k in range(17):
            b.box((0.0056, 0.0006, high), (-0.0880 + k * 0.0110, FY - 0.0001, z), dark, rot=(0, lean, 0), bevel=0.0)

    # A corner of the film it was packed in. Somebody pulled, it tore, and they had other things to do.
    left, top = -W / 2 + 0.0055, H - 0.0055

    def across(x, z):
        return (x - left) / 0.098 + (top - z) / 0.054

    def film_edge(x, z):
        return 1.0 + 0.11 * rough(x, z, 60, 3) + 0.05 * rough(x, z, 210, 5) - across(x, z)

    def film(x, z):
        nx, nz = 0.482, -0.876       # the way it was pulled
        s = (across(x, z) - 0.60) * 0.0475
        wave = 0.0003 * rough(x, z, 90, 9)
        if s <= 0.0:
            return (x, FY - 0.0006 - abs(wave), z)
        r = 0.0100 + 0.05 * (x - left) * 0.5
        back = r * math.sin(s / r) - s
        return (x + nx * back, FY - 0.0006 - abs(wave) - r * (1.0 - math.cos(s / r)), z + nz * back)
    tmp = flat_sheet(steps(left, left + 0.108, 0.0045), steps(top - 0.060, top, 0.0040))
    keep(tmp, film_edge)
    lay(b, tmp, (("G240Film", None),), film, both=True)

    # ---- Rear, written as if it faced -Y, then turned round. ----
    turned = Matrix.Rotation(math.pi, 4, "Z")
    b.xform = turned
    RY = FY
    PX = W / 2 - 0.004
    Z0, Z1 = FOOT + 0.003, H - 0.003

    def plate(x0, x1, z0, z1, mat="BareZinc"):
        b.box((x1 - x0, REAR, z1 - z0), ((x0 + x1) / 2, RY + REAR / 2, (z0 + z1) / 2), mat, bevel=0.0)

    for side in (-1, 1):
        b.box((0.004, REAR + 0.002, H - FOOT), (side * (W / 2 - 0.004), RY + REAR / 2, (H + FOOT) / 2), "G240Shell", bevel=0.0008)
    for z in (H - 0.002, FOOT + 0.002):
        b.box((W - 0.004, REAR + 0.002, 0.004), (0, RY + REAR / 2, z), "G240Shell", bevel=0.0008)

    # The two network ports, side by side and upright. Each is a hole in the shield, with its lights left of it and its
    # number, stamped in the metal, right of it.
    SX0, SX1, SZ0, SZ1 = -0.1000, -0.0180, 0.1880, 0.3240
    ports, lz, hz = (-0.0770, -0.0390), 0.2120, 0.0120
    plate(-PX, SX0, Z0, Z1)
    plate(SX1, PX, Z0, Z1)
    plate(SX0, SX1, SZ1, Z1)
    plate(SX0, SX1, Z0, SZ0)
    plate(SX0, SX1, lz + hz, SZ1, "PortShield")
    plate(SX0, SX1, SZ0, lz - hz, "PortShield")
    kit.socket_frame(b, list(ports), [lz], RY, "PortShield", SX0, SX1, lz - hz, lz + hz, REAR)
    for i, x in enumerate(ports):
        before = len(m.parts)
        kit.rj45_socket(m, b, i + 1, x, lz, RY, tab_up=True)
        for lamp, rel, z in zip(m.parts[before:], (-0.0036, 0.0036), (0.0030, -0.0030)):       # from above the opening to beside it
            bmesh.ops.translate(lamp.bm, verts=lamp.bm.verts[:], vec=turned.to_3x3() @ Vector((-0.0102 - rel, 0, z - kit_lamp_height())))
        # a pressed digit catches light along its lower right edge and is dark in the bottom
        b.text(str(i + 1), 0.0125, (x + 0.01265, RY - 0.0002, lz - 0.00025), "StickerWhite", bold=True)
        b.text(str(i + 1), 0.0125, (x + 0.0123, RY - 0.0004, lz), "PrintDark", bold=True)
        if i == 0:      # the typeface has a bare stroke for a one, which could be anything
            b.box((0.0034, 0.0001, 0.0014), (x + 0.0110, RY - 0.0004, lz + 0.0034), "PrintDark", rot=(0, -38, 0), bevel=0.0)
    b.box((0.0740, 0.0003, 0.0004), (-0.0590, RY - 0.0002, lz + 0.0135), "PrintDark", bevel=0.0)
    b.text("NETWORK", 0.0046, (-0.0590, RY - 0.0003, lz + 0.0175), "PrintDark", bold=True)

    # Screen, serial, four USB.
    for x, mat in ((-0.0790, "ConnBlue"), (-0.0400, "BlackPlastic")):
        b.box((0.0312, 0.0050, 0.0135), (x, RY - 0.0025, 0.2960), "BareZinc", bevel=0.001)
        b.box((0.0190, 0.0052, 0.0090), (x, RY - 0.0027, 0.2960), mat, bevel=0.0008)
        for dx in (-0.0125, 0.0125):
            b.cyl(0.0024, 0.0058, (x + dx, RY, 0.2960), "BareZinc", rot=FACE, segs=6)
    for k in range(4):
        x, z = -0.0850 + (k % 2) * 0.0175, 0.2540 + (k // 2) * 0.0105
        b.box((0.0142, 0.0006, 0.0068), (x, RY - 0.0002, z), "BareZinc", bevel=0.0)
        b.box((0.0124, 0.0006, 0.0050), (x, RY - 0.0004, z), dark, bevel=0.0)

    def fan(x, z, radius, rings, spokes):
        b.cyl(radius, 0.0004, (x, RY - 0.0012, z), dark, rot=FACE, segs=32)
        for a in range(spokes):
            b.box((radius * 2, 0.0010, 0.0017), (x, RY - 0.0021, z), "BareZinc", rot=(0, 180 / spokes * a + 12, 0), bevel=0.0)
        for f in rings:
            r = radius * f
            b.lathe([(r - 0.0009, 0), (r + 0.0009, 0), (r + 0.0009, 0.0011), (r - 0.0009, 0.0011), (r - 0.0009, 0)], "BareZinc", (x, RY - 0.0016, z), rot=FACE, segs=32)
        b.cyl(radius * 0.24, 0.0016, (x, RY - 0.0014, z), "BareZinc", rot=FACE, segs=16)

    # The power supply, across the top. Its handle folds down over nothing: the lead comes out beside it.
    sz = 0.3840
    b.box((0.1260, 0.0014, 0.0860), (-0.0390, RY - 0.0004, sz), "PortShield", bevel=0.0003)
    fan(-0.0620, sz, 0.0340, (0.98, 0.72, 0.46), 4)
    ix, iz = -0.0020, sz + 0.0120
    b.box((0.0310, 0.0024, 0.0250), (ix, RY - 0.0018, iz), "BlackPlastic", bevel=0.0008)
    b.box((0.0235, 0.0006, 0.0175), (ix, RY - 0.0030, iz), dark, bevel=0.0)
    for dx, dz2 in ((-0.0062, -0.0020), (0.0062, -0.0020), (0.0, 0.0030)):
        b.box((0.0020, 0.0008, 0.0052), (ix + dx, RY - 0.0032, iz + dz2), "BareZinc", bevel=0.0)
    m.marker("Cable_Power", (ix, RY - 0.0031, iz), xform=turned)
    b.tube([(ix - 0.014, RY - 0.001, sz - 0.022), (ix - 0.014, RY - 0.013, sz - 0.024), (ix + 0.014, RY - 0.013, sz - 0.024), (ix + 0.014, RY - 0.001, sz - 0.022)],
           0.0028, "ServerTouch", segs=8, smooth=False)
    b.box((0.0720, 0.0012, 0.0860), (0.0630, RY - 0.0003, sz), "BareZinc", bevel=0.0003)
    b.box((0.0560, 0.0002, 0.0380), (0.0630, RY - 0.0010, sz + 0.0120), "StickerWhite", rot=(0, 0.8, 0), bevel=0.0)
    b.xform = turned @ kit._matrix((0.0630, RY - 0.0012, sz + 0.0120), (0, 0.8, 0))
    b.text("230 V ~ 50 Hz   550 W", 0.0036, (-0.0250, 0, 0.0135), "PrintDark", align="LEFT")
    b.text("G240", 0.0070, (-0.0250, 0, 0.0055), "PrintDark", align="LEFT", bold=True)
    b.text("S/N 2408-31177", 0.0036, (-0.0250, 0, -0.0015), "PrintDark", align="LEFT")
    marks.barcode(b, -0.0250, -0.0110, 0.0090, "PrintDark", y=0.0, seed=4, bars=24, unit=0.0006)
    b.xform = turned
    for x, z in ((-0.0965, sz + 0.0375), (0.0180, sz + 0.0375), (-0.0965, sz - 0.0380), (0.0935, sz + 0.0375), (0.0325, sz - 0.0380)):
        b.cyl(0.0030, 0.0014, (x, RY - 0.0010, z), "ScrewZinc", rot=FACE, segs=8)

    # The case fan behind a pressed grille, six slots with their covers, thumb screws.
    b.box((0.1130, 0.0010, 0.1130), (0.0440, RY - 0.0005, 0.2560), "BareZinc", bevel=0.0006)
    fan(0.0440, 0.2560, 0.0530, (0.98, 0.80, 0.61, 0.42), 3)
    for i in range(6):
        z = 0.1560 - i * 0.02032
        b.box((0.1240, 0.0008, 0.0186), (-0.0300, RY - 0.0001, z), dark, bevel=0.0)
        b.box((0.1210, 0.0010, 0.0166), (-0.0300, RY - 0.0004, z), "PortShield", bevel=0.0004)
        for k in range(9):
            b.box((0.0085, 0.0002, 0.0050), (-0.0740 + k * 0.0112, RY - 0.0010, z), dark, bevel=0.0)
        b.cyl(0.0028, 0.0012, (0.0390, RY - 0.0004, z + 0.004), "ScrewZinc", rot=FACE, segs=8)
    for x, z in ((PX - 0.007, 0.110), (PX - 0.007, 0.052), (-PX + 0.004, 0.110), (-PX + 0.004, 0.330)):
        b.cyl(0.0044, 0.0060, (x, RY, z), "ScrewZinc", rot=FACE, segs=12, bevel=0.0008)
    b.xform = HOME
    m.export(os.path.join(OUT, "g240.glb"))


def kit_lamp_height():
    """How high above the middle of the opening kit.rj45_socket puts its lights."""
    return 0.0105 / 2 + 0.0020


# ---- The start lamp ----

PW, PH, PT = 0.620, 0.240, 0.002
LAMPS = (-0.2325, -0.0775, 0.0775, 0.2325)
RED_Z, GREEN_Z, LENS = 0.1780, 0.0920, 0.0340
BOLT = 0.0055
OLD_BOLTS = ((-0.1560, 0.2020), (0.1545, 0.2045))
CHAIN_X, CHAIN_Z, CHAIN_HOLE = 0.2850, 0.2250, 0.0045
# The strips of masking tape: x, z, length and lean. Broad tape, 30 mm: it fills what is free between the lamps and the lower edge.
TAPES = ((-0.2235, 0.0278, 0.1040, 1.1), (-0.0790, 0.0268, 0.1080, -0.8), (0.0765, 0.0278, 0.1040, 0.6), (0.2250, 0.0270, 0.1060, -1.7))
TAPE_HIGH = 0.0300
TAPE_INK = (0.0460, 0.0105)      # half of where start_lamp_view.gd writes, without the outermost corners


def struck(x, z):
    """How hard the plate was hit there. 1 where the bumper met it."""
    return math.exp(-((x - 0.318) / 0.064) ** 2 - ((z - 0.082) / 0.078) ** 2)


def steel(x, z, lift=0.0):
    """Where a point of the plate has ended up. `lift` is how far in front of it."""
    a = struck(x, z)
    y = 0.0225 * a
    d = math.hypot(x - 0.318, z - 0.082)
    y += 0.0020 * math.sin(d * 115.0) * math.exp(-(d / 0.085) ** 2)                 # the steel folds before it gives
    y += 0.0007 * math.sin(x * 9.0 + 1.0)                                            # and was never quite flat
    y -= 0.0100 * max(0.0, (-x - 0.272 + 0.036 - z) / 0.060) ** 1.5                  # a corner it was dropped on
    return (x - 0.0100 * a, y - lift, z + 0.0020 * a)


def seat(x, z):
    """The frame of something fixed to the plate: its -Y is straight out from the steel there."""
    e = 0.004
    p = Vector(steel(x, z))
    right = (Vector(steel(x + e, z)) - Vector(steel(x - e, z))).normalized()
    up = Vector(steel(x, z + e)) - Vector(steel(x, z - e))
    up = (up - right * up.dot(right)).normalized()
    back = up.cross(right)
    return Matrix(((right.x, back.x, up.x, p.x), (right.y, back.y, up.y, p.y), (right.z, back.z, up.z, p.z), (0, 0, 0, 1)))


def rust(x, z, reach):
    """Above zero where the paint has let go: in from the edges, round the bolts and down from them, and where it was bent."""
    edge = min(x + PW / 2, PW / 2 - x, z, PH - z)
    f = reach * (0.0120 + 0.0150 * soft(x, z, 24, 1) + 0.0060 * soft(x, z, 52, 2)) - edge
    for bx, bz in OLD_BOLTS:
        f = max(f, reach * (0.0110 + 0.0030 * soft(x, z, 50, 4)) - math.hypot(x - bx, z - bz))
        if z < bz:       # what the rain took with it
            long = bz - z
            f = max(f, reach * 0.0062 - 0.050 * long - abs(x - bx - 0.0015 * math.sin(long * 50)))
    f = max(f, 0.050 * (struck(x, z) - 0.80) + 0.0110 * soft(x, z, 40, 6) + 0.012 * (reach - 1.0))
    return f


def plate(b):
    fine_x = [s * c + k * 0.0022 for s, c in ((-1, CHAIN_X), (1, CHAIN_X)) for k in range(-3, 4)] + [bx + k * 0.0026 for bx, _z in OLD_BOLTS for k in range(-3, 4)]
    fine_z = [CHAIN_Z + k * 0.0022 for k in range(-3, 4)] + [0.2033 + k * 0.0026 for k in range(-3, 3)]

    def lines(lo, hi, step, fine):
        return sorted([v for v in steps(lo, hi, step) if all(abs(v - f) > step * 0.35 for f in fine) or v in (lo, hi)] + fine)
    xs, zs = lines(-PW / 2, PW / 2, 0.0100, fine_x), lines(0.0, PH, 0.0095, fine_z)
    holes = [(bx, bz, BOLT) for bx, bz in OLD_BOLTS] + [(s * CHAIN_X, CHAIN_Z, CHAIN_HOLE) for s in (-1, 1)]

    def solid(x, z):
        return min(math.hypot(x - hx, z - hz) - r for hx, hz, r in holes)
    front = flat_sheet(xs, zs)
    keep(front, solid)
    lay(b, front, (("TrackRust", lambda x, z: rust(x, z, 0.45)), ("TrackRustPale", lambda x, z: rust(x, z, 1.0)), ("TrackPaint", None)), steel, thin=1.6)
    # nobody ever painted the back
    rear = flat_sheet(lines(-PW / 2, PW / 2, 0.0200, fine_x), lines(0.0, PH, 0.0200, fine_z))
    keep(rear, solid)
    bmesh.ops.reverse_faces(rear, faces=rear.faces[:])
    lay(b, rear, (("TrackRustMid", lambda x, z: soft(x, z, 13, 11) - 0.04), ("TrackRust", None)), lambda x, z: steel(x, z, -PT), thin=1.6)
    for along, at in ((xs, lambda t: (t, 0.0)), (zs, lambda t: (PW / 2, t)), (xs[::-1], lambda t: (t, PH)), (zs[::-1], lambda t: (-PW / 2, t))):
        grid(b, [[steel(*at(t), lift) for t in along] for lift in (-PT, 0.0)], "TrackRust")
    for hx, hz, r in holes:
        b.xform = seat(hx, hz)
        b.lathe([(r + 0.0002, 0.0001), (r + 0.0002, PT + 0.0002)], "TrackRust", rot=(-90, 0, 0), segs=20, side="in")
        wide = r + (0.0036 if r == BOLT else 0.0012)
        for y, turn in ((-0.00025, 90), (PT + 0.00025, -90)):
            b.lathe([(r - 0.0001, 0), (wide, 0)], "TrackRust" if r == BOLT else "BareZinc", (0, y, 0), rot=(turn, 0, 0), segs=20, side="up")
    b.xform = HOME


LENS_RINGS, LENS_SEGS = 5, 24


def lens(part, colour, lit):
    """Pressed glass with rings in it, 13 mm high. Lit, it is brightest where the bulb is, and the flank of every ring is darker."""
    high, lift = 0.0130, 0.0007 if lit else 0.0
    step = LENS / LENS_RINGS

    def dome(r):
        return high * (1.0 - (r / LENS) ** 2) + lift
    profile = [(0.0, dome(0.0))]
    for k in range(1, LENS_RINGS + 1):
        profile += [(step * (k - 0.28), dome(step * (k - 0.28)) + 0.0016), (step * k, dome(step * k))]
    for k, piece in enumerate(zip(profile[:-1], profile[1:])):
        mat = "Glass" if not lit else ("Core" if k < 2 else ("Lit" if k % 2 == 0 else "Rim"))
        part.lathe(list(piece), "Start%s%s" % (colour, mat), (0, -0.0010, 0), rot=FACE, segs=LENS_SEGS, side="up")


def hood(b, frame, length, crush, tin, lip, seed):
    """A strip of tin bent round a lamp: long above, short at the sides, open below, with the edge rolled over a wire.
    `crush` is how far the right side was pushed in."""
    r0, spread, n, rings = 0.0398, math.radians(126), 28 if crush else 18, 8 if crush else 2

    def at(turn, along, r):
        a = spread * turn
        far = length * (0.34 + 0.66 * max(0.0, (math.cos(a) + 0.60) / 1.60) ** 0.85)
        out = far * along
        x, z = r * math.sin(a), r * math.cos(a)
        z -= 0.05 * out                 # they all look a little down
        if crush:
            s = smooth((out - 0.004) / 0.042)
            if x > -0.020:
                x -= crush * (x + 0.020) * s * (1.0 + 0.10 * math.sin(z * 130 + 0.8))
            z += crush * s * (0.0040 * math.sin(turn * 7.0 + 0.7) - 0.0060 * max(0.0, z / r0))
            out -= crush * 0.0120 * s * smooth((turn + 0.1) / 0.6)
        else:
            x += 0.0006 * math.sin(turn * 5 + seed) * along
        return frame @ Vector((x, -0.0008 - out, z))
    turns = [-1.0 + 2.0 * i / n for i in range(n + 1)]
    outer = [[at(t, k / rings, r0) for t in turns] for k in range(rings + 1)]
    inner = [[at(t, k / rings, r0 - 0.0009) for t in turns] for k in range(rings + 1)]
    grid(b, outer, tin)
    grid(b, inner, "TrackTin" if crush else "PaintTin", flip=True)
    b.tube([at(t, 1.0, r0 - 0.0004) for t in turns], 0.0014, lip, segs=6 if crush else 5, smooth=False)
    for i in (0, n):
        b.tube([row[i] for row in outer], 0.0009, lip, segs=4, smooth=False)


def ring(b, centre, long, wide, wire, across, mat, lean=0.0):
    """One link of a chain, standing up. `across` True: seen from the front as an oval, False: edge on."""
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    half, r, n, segs = long / 2 - wide / 2, wide / 2 - wire, 5, 5
    path = []
    for end in (1, -1):
        for i in range(n):
            a = math.pi * i / (n - 1) + (0.0 if end == 1 else math.pi)
            path.append((Vector((r * math.cos(a), 0, r * math.sin(a) + end * half)), Vector((math.cos(a), 0, math.sin(a)))))
    rows = [[tmp.verts.new(p + wire * (math.cos(2 * math.pi * j / segs) * out + math.sin(2 * math.pi * j / segs) * Vector((0, 1, 0)))) for j in range(segs)] for p, out in path]
    for i in range(len(rows)):
        lo, hi = rows[i], rows[(i + 1) % len(rows)]
        for j in range(segs):
            tmp.faces.new((lo[j], lo[(j + 1) % segs], hi[(j + 1) % segs], hi[j]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    b._merge(tmp, mat, centre, (0, lean, 0 if across else 90))


def start_lamp():
    m = kit.Model("StartLamp")
    b = m.root
    plate(b)

    for i, x in enumerate(LAMPS):
        for colour, z in (("Red", RED_Z), ("Green", GREEN_Z)):
            last = i == 3
            frame = seat(x, z) @ kit._matrix((0, 0, 0), (0, (1.2, -1.8, 0.6, 5.0)[i] + (1.0 if colour == "Red" else -0.7), 0))
            crush = 0.0 if not last else (0.42 if colour == "Red" else 0.74)
            skirt = 0.0012 if not last else (0.0005 if colour == "Red" else 0.0065)
            b.xform = frame
            # a ring of rubber cut from an inner tube, and the tin foot of the hood
            b.lathe([(0.0405, -skirt), (0.0432, -skirt), (0.0432, 0.0008), (0.0405, 0.0012)], "TrackTin", rot=FACE, segs=24)
            b.lathe([(0.0325, 0.0), (0.0332, 0.0022), (0.0362, 0.0026), (0.0402, 0.0010), (0.0408, 0.0)], "RubberBlack", rot=FACE, segs=24, side="up")
            for a in (-62, 58):
                b.cyl(0.0019, 0.0011, (0.0418 * math.sin(math.radians(a)), -0.0006, 0.0418 * math.cos(math.radians(a))), "ScrewZinc", rot=FACE, segs=6, bevel=0.0004)
            if colour == "Red" or not last:
                lens(b, colour, False)
                lit = m.part("%s_%d" % (colour, i + 1), weighted=False)
                lit.xform = frame
                lens(lit, colour, True)
            else:
                broken(b, frame)
            b.xform = HOME
            hood(b, frame, (0.0600, 0.0585, 0.0610, 0.0600)[i], crush, "TrackTin", "TrackRustPale" if i in (0, 3) else "PaintTin", i * 1.7 + z)
            # behind: the tin the bulb sits in, once for paint, once for something to eat
            b.xform = frame
            deep = PT + (0.030 if colour == "Red" else 0.027)
            if last and colour == "Green":
                b.cyl(0.0455, 0.0070, (0, PT - 0.0015, 0), "TrackTin", rot=(-90, 0, 0), segs=26, bevel=0.0010)
                deep = 0.022
            b.lathe([(0.0262, PT - 0.0015), (0.0262, deep - 0.0014), (0.0267, deep - 0.0002), (0.0240, deep), (0.0236, deep - 0.0012), (0.0, deep - 0.0012)],
                    "PaintTin" if (i + (colour == "Red")) % 2 else "TrackTin", rot=(-90, 0, 0), segs=20)
            b.xform = HOME

    number(m, b)
    mud(b)
    names(m)
    relays(m, b)
    chains(m)
    m.export(os.path.join(OUT, "start_lamp.glb"))


def broken(b, frame):
    """Where the fourth green glass was: the hole, two splinters that stayed in the rubber, and Micke's tape over it."""
    b.cyl(0.0334, 0.0003, (0, 0.0002, 0), "PortCavity", rot=FACE, segs=24)
    for a, size in ((-72, 0.0120), (-104, 0.0090)):
        s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
        rim, side = Vector((0.0338 * s, -0.0022, 0.0338 * c)), Vector((c, 0, -s)) * size * 0.62
        tip = Vector(((0.0338 - size) * s, -0.0005, (0.0338 - size) * c))
        b.poly([rim - side, tip, rim + side], "StartGreenGlass")
        b.poly([rim + side, tip, rim - side], "StartGreenGlass")

    def strip(cx, cz, wide, long, turn, lift, seed):
        """Broad masking tape, gone brown: over the rubber, a little down into the hole, and pressed on to the steel below."""
        t = math.radians(turn)

        def place(u, v):
            x, z = cx + u * math.cos(t) + v * math.sin(t), cz - u * math.sin(t) + v * math.cos(t)
            r = math.hypot(x, z)
            y = 0.0032 - 0.0024 * smooth(1.0 - r / 0.030) - 0.0026 * smooth((r - 0.0405) / 0.006)
            return (x, -(y + lift + 0.0005 * rough(u, v, 75, seed)), z)
        tmp = flat_sheet(steps(-wide / 2, wide / 2, 0.0080), steps(-long / 2, long / 2, 0.0070))
        keep(tmp, lambda u, v: long / 2 - 0.0016 + 0.0016 * rough(u, v, 330, seed) - abs(v))
        lay(b, tmp, (("TapeOld", None),), place, both=True)
    strip(0.0060, -0.0075, 0.0400, 0.0740, 3, 0.0, 21)
    strip(-0.0060, -0.0060, 0.0400, 0.0680, -6, 0.0006, 22)
    strip(0.0060, 0.0020, 0.0240, 0.0560, 74, 0.0013, 23)


def number(m, b):
    """What is left of a start number. Somebody began to pull it off in the middle."""
    x0, z0, z1 = -0.0335, 0.0600, 0.1740

    def torn(x, z):
        return 0.0060 + 0.0270 * (z - z0) / (z1 - z0) + 0.0045 * rough(0.0, z, 42, 31) + 0.0016 * rough(0.0, z, 210, 32) - x

    def left(x, z):      # the thin layer of paper that stayed in the glue
        return min(torn(x, z) + 0.0090 + 0.0130 * rough(x, z, 48, 33), 0.0330 - x)
    glue = flat_sheet(steps(x0 + 0.030, 0.0335, 0.0060), steps(z0, z1, 0.0060))
    keep(glue, left)
    lay(b, glue, (("PaperShade", None),), lambda x, z: steel(x, z, 0.0003))
    paper = flat_sheet(steps(x0, 0.0335, 0.0065), steps(z0, z1, 0.0060))
    keep(paper, torn)

    def lifted(x, z):    # along the tear and at the lower left corner it has let go
        up = 0.0030 * smooth(1.0 - torn(x, z) / 0.010) * (0.55 + 0.45 * rough(0, z, 35, 36))
        return 0.0006 + max(0.0, up) + 0.0070 * smooth(((x0 - x) + (z0 - z) + 0.020) / 0.020) ** 1.5
    lay(b, paper, (("StickerWhite", None),), lambda x, z: steel(x, z, lifted(x, z)), both=True)
    ink = kit.Part(m, "ink")
    ink.text("47", 0.1060, (x0 + 0.0010, 0, (z0 + z1) / 2 + 0.002), "PrintDark", align="LEFT", bold=True)
    bmesh.ops.triangulate(ink.bm, faces=ink.bm.faces[:])
    for _pass in range(2):       # small triangles, so that the ink follows the paper
        bmesh.ops.subdivide_edges(ink.bm, edges=[e for e in ink.bm.edges if e.calc_length() > 0.016], cuts=1)
        bmesh.ops.triangulate(ink.bm, faces=[f for f in ink.bm.faces if len(f.verts) > 3])
    keep(ink.bm, lambda x, z: torn(x, z) - 0.0002)
    lay(b, ink.bm, (("PrintDark", None),), lambda x, z: steel(x, z, lifted(x, z) + 0.0005))


def beside_tape(x, z):
    """How far it is from there to the nearest strip of tape. Below 0 under one."""
    least = 1.0
    for tx, tz, long, turn in TAPES:
        t = math.radians(turn)
        dx, dz = x - tx, z - tz
        u, v = dx * math.cos(t) - dz * math.sin(t), dx * math.sin(t) + dz * math.cos(t)
        least = min(least, max(abs(u) - long / 2, abs(v) - TAPE_HIGH / 2))
    return least


def mud(b):
    """It never came off along the lower edge, and it has dried. Where the tape was to go it was scraped off, or nothing would stick."""
    def high(x, z):
        return 0.0125 + 0.0110 * rough(x, 0.0, 16, 41) + 0.0040 * soft(x, z, 70, 42) + 0.006 * smooth((-x - 0.12) / 0.10) - z

    def lies(x, z):      # a little of it is left in under the edge of the tape
        return min(high(x, z), beside_tape(x, z) + 0.0020)

    def thick(x, z):
        f = lies(x, z)
        return 0.0003 + 0.0026 * smooth(f / 0.011) * (0.8 + 0.45 * soft(x, z, 90, 43))
    tmp = flat_sheet(steps(-PW / 2, PW / 2, 0.0072), steps(-0.0014, 0.0346, 0.0045))
    keep(tmp, lies)
    lay(b, tmp, (("TrackMud", lambda x, z: 0.35 * soft(x, z, 45, 44) + 0.5 - high(x, z) / 0.013), ("TrackMudDry", None)), lambda x, z: steel(x, max(z, 0.0), thick(x, z)) if z > 0 else steel(x, z, -0.0010))
    rng = b.model.rng
    for _k in range(26):         # what the wheels threw up: thickest low down
        x, z = rng.uniform(-0.300, 0.290), 0.020 + 0.090 * rng.random() ** 2.2
        if any(abs(x - lx) < 0.049 for lx in LAMPS) or abs(x) < 0.036 or beside_tape(x, z) < 0.004:
            continue
        r = rng.uniform(0.0012, 0.0036)
        b.xform = seat(x, z)
        b.lathe([(r, 0.0), (r * 0.7, r * 0.22), (0.0, r * 0.30)], rng.choice(("TrackMud", "TrackMudDry")), (0, 0, 0), rot=(90, rng.uniform(0, 90), 0), segs=7,
                scale=(1.0, rng.uniform(0.6, 1.5), 1.0), side="up")
    b.xform = HOME


def names(m):
    """Four strips of masking tape. What is written on them is the player's, so it is not here."""
    part = m.part("TapeStrips")
    for i, (x, z, long, turn) in enumerate(TAPES):
        t = math.radians(turn)

        def there(u, v):
            return x + u * math.cos(t) + v * math.sin(t), z - u * math.sin(t) + v * math.cos(t)

        def on(u, v):    # over what is left of the mud, so it stands off a little more low down
            return steel(*there(u, v), 0.0006 + 0.0010 * smooth(-v / (TAPE_HIGH / 2)))
        tmp = flat_sheet(steps(-long / 2, long / 2, 0.0110), steps(-TAPE_HIGH / 2, TAPE_HIGH / 2, 0.0075))
        keep(tmp, lambda u, v: long / 2 - 0.0018 + 0.0018 * rough(0.0, v, 420, 50 + i + (3 if u > 0 else 0)) - abs(u))
        lay(part, tmp, (("MaskingTape", None),), on, both=True)
        # The words are flat and the steel is not: they lie just over the highest place there is under them.
        flat = seat(x, z).inverted()
        wide, tall = TAPE_INK
        out = max(-(flat @ Vector(on(wide * a / 8, tall * c / 4))).y for a in range(-8, 9) for c in range(-4, 5))
        print("Tape_%d: the highest place is %.1f mm out" % (i + 1, out * 1000))
        m.marker("Tape_%d" % (i + 1), (0, -out - 0.0002, 0), xform=seat(x, z) @ kit._matrix((0, 0, 0), (0, turn, 0)))


def relays(m, b):
    """The grey box on the back, with a wire from every bulb. Three screws came with it."""
    w, d, h = 0.0920, 0.0440, 0.1180
    y0, cz = PT + 0.0012, 0.1240
    b.box((w, d - 0.012, h), (0, y0 + (d - 0.012) / 2, cz), "RelayGrey", rot=(0, -0.9, 0), bevel=0.0025, segs=2)
    b.box((w + 0.003, 0.0125, h + 0.003), (0, y0 + d - 0.0065, cz), "RelayGrey", rot=(0, -0.9, 0), bevel=0.0028, segs=2)
    b.box((w + 0.001, 0.0010, h + 0.001), (0, y0 + d - 0.0127, cz), "PortCavity", rot=(0, -0.9, 0), bevel=0.0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * 0.0300, cz + sz * (h / 2 + 0.0060)
            b.box((0.0170, 0.0036, 0.0170), (x, y0 + 0.0016, z - sz * 0.0020), "RelayGrey", bevel=0.0012)
            if (sx, sz) == (1, 1):      # from Micke's own box: a hexagon head, twice the size, with a washer
                b.cyl(0.0080, 0.0012, (x, y0 + 0.0033, z), "TrackRustPale", rot=(-90, 0, 0), segs=18)
                b.cyl(0.0056, 0.0044, (x, y0 + 0.0044, z), "GraveIron", rot=(-90, 0, 0), segs=6, bevel=0.0006)
            else:
                b.cyl(0.0038, 0.0020, (x, y0 + 0.0033, z), "ScrewZinc", rot=(-90, 0, 0), segs=12, bevel=0.0008)
                for turn in (20 + 31 * sz + 12 * sx, 110 + 31 * sz + 12 * sx):
                    b.box((0.0046, 0.0003, 0.0009), (x, y0 + 0.0054, z), "PrintDark", rot=(0, turn, 0), bevel=0.0)
            # the lid's own
            b.cyl(0.0034, 0.0010, (sx * (w / 2 - 0.008), y0 + d - 0.0006, cz + sz * (h / 2 - 0.008)), "PrintDark", rot=(-90, 0, 0), segs=12)
    b.xform = Matrix.Rotation(math.pi, 4, "Z") @ kit._matrix((0.004, -(y0 + d + 0.0001), cz + 0.014), (0, 1.8, 0))
    b.box((0.0560, 0.0002, 0.0300), (0, 0, 0), "StickerWhite", bevel=0.0)
    b.text("RELÄLÅDA", 0.0070, (-0.0250, -0.0003, 0.0085), "PrintDark", align="LEFT", bold=True)
    b.text("8 x 12 V", 0.0060, (-0.0250, -0.0003, 0.0), "PrintDark", align="LEFT")
    b.box((0.0500, 0.0001, 0.0004), (0, -0.0003, -0.0050), "PrintDark", bevel=0.0)
    b.text("1  2  3  4  5  6  7  8", 0.0046, (-0.0250, -0.0003, -0.0095), "PrintDark", align="LEFT")
    b.xform = HOME
    gx, gy, gz = 0.0140, y0 + 0.0170, cz - h / 2
    b.cyl(0.0088, 0.0060, (gx, gy, gz - 0.0052), "PhoneDark", segs=6, bevel=0.0008)
    b.lathe([(0, -0.0200), (0.0050, -0.0200), (0.0072, -0.0150), (0.0072, -0.0050), (0, -0.0050)], "PhoneDark", (gx, gy, gz), segs=14)
    m.marker("Cable_Out", (gx, gy, gz - 0.0200))

    # Eight wires. They keep to the middle of the plate, each on its own level, and never cross.
    wy, inn = PT + 0.0100, w / 2 - 0.002
    for i, x in enumerate(LAMPS):
        side = -1 if x < 0 else 1
        near = abs(x) < 0.1
        for colour, z in (("Red", RED_Z), ("Green", GREEN_Z)):
            up = 1 if colour == "Red" else -1
            level = 0.1350 + up * (0.0105 if near else 0.0040)
            mat = "PencilRed" if colour == "Red" else ("ConnGreen" if i != 2 else "TeamYellow")     # the green ran out
            name = "LampWire%s%d" % (colour, i + 1)
            if near:
                fx, fz = x - side * 0.0170, z - up * 0.0190
                way = [(fx, wy, fz), (fx - side * 0.0040, wy + 0.0010, fz - up * 0.0060), (side * 0.0510, wy, level), (side * inn, wy, level)]
            else:
                y = seat(x, z).translation.y + wy
                way = [(x - side * 0.0235, y, z - up * 0.0080), (x - side * 0.0330, y, z - up * 0.0160), (x - side * 0.0520, wy + 0.001, level + up * 0.0030), (side * 0.1400, wy, level),
                       (side * 0.0900, wy - 0.0008, level - 0.0008), (side * 0.0540, wy, level), (side * inn, wy, level)]
            if (i, colour) == (3, "Green"):       # nothing left to light: cut, and a bit of tape round the end
                way = [(0.1560, wy + 0.0060, level - 0.0100), (0.1420, wy + 0.0020, level - 0.0020)] + way[4:]
                b.tube([(0.1610, wy + 0.0075, level - 0.0130), way[0], (0.1500, wy + 0.0042, level - 0.0062)], 0.0021, "BlackPlastic", segs=7, step=0.004)
                b.tube(way, 0.0011, mat, segs=5, step=0.018, lead=name, ends=("cut off, with tape round it", "the relay box"))
            else:
                b.tube(way, 0.0011, mat, segs=5, step=0.018, lead=name, ends=("the tin of its bulb", "the relay box"))
    held = m.part("TapeWires")
    for x, turn in ((-0.1500, 6), (0.1210, -9)):       # keeps them from hanging out in the room
        t = math.radians(turn)

        def over(u, v):
            zz = 0.1350 + v * math.cos(t)
            return steel(x + u + v * math.sin(t), zz, -(PT + 0.0004 + 0.0118 * smooth((0.0190 - abs(zz - 0.1350)) / 0.0085)))
        tmp = flat_sheet(steps(-0.0095, 0.0095, 0.0060), steps(-0.0280, 0.0280, 0.0028))
        lay(held, tmp, (("SilverTape", None),), over, both=True)


def chains(m):
    """One was bought for it. The other is from a dog, and too long, so what is over hangs from the same hook."""
    top = 0.4060
    for name, side, wire, wide, count, mat in (("L", -1, 0.0015, 0.0165, 9, "ScrewZinc"), ("R", 1, 0.0011, 0.0110, 6, "TrackRust")):
        part = m.part("Chain_" + name)
        x, y, _z = steel(side * CHAIN_X, CHAIN_Z)
        y += PT / 2
        low = CHAIN_Z + CHAIN_HOLE       # it bears against the top of the hole
        pitch = (top - low) / count
        for k in range(count):
            ring(part, (x, y, low + pitch * (k + 0.5)), pitch + 4 * wire, wide, wire, k % 2 == 1, mat)
        if name == "R":
            for k, aside in enumerate((0.0048, 0.0092, 0.0132)):       # over the shoulder of the last link and down beside it
                ring(part, (x + aside, y, top + 0.0005 - pitch * (k + 0.5)), pitch + 4 * wire, wide, wire, k % 2 == 1, mat, lean=-6.0)
        m.marker("Hook_" + name, (x, y, top))


only = os.environ.get("ONLY", "").split(",")
for name, make in (("g240", g240), ("start_lamp", start_lamp)):
    if only == [""] or name in only:
        make()
print("CARE_C3_THINGS_OK")
