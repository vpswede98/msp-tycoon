"""The eight cars of the spring race: four bodies, and no two of the eight alike. Exports race_car_1.glb to race_car_8.glb,
and race_car_far_1.glb to race_car_far_8.glb: the same cars for whoever stands on the other side of the track, in one piece (FarCar).

Run from the project root:
blender -b --factory-startup --python tools/blender/make_race_cars.py      (ONLY=race_car_2,race_car_5: only those)

A folkrace car is bought for less than a television and may be bought from its owner after any race, so nobody puts money in it.
The glass, the lamps, the bumpers and the seats are out. A net sits where the windscreen was, there is a cage of tubes, one seat,
and a number that somebody painted at home. All of them have been driven into something, and each into something else.

Front faces -Y, the origin is on the ground in the middle of the car. Left is +X (the driver sits on the left, looking to -Y).
Parts   RaceCar (all that is fixed), WheelFL, WheelFR, WheelRL, WheelRR (their origin is the hub: turn round X to roll, a front wheel
        round Y in Godot to steer), Driver (hide it while the car stands), BrakeLight (two lamps in the rear window: `glow`).
Markers Exhaust (the smoke leaves along its -Y), Tow_Front, Tow_Rear, DriverDoor (where one bends down to talk to the driver).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from race_kit import blot, both, brush, catmull, face, grid, moving, rough, run, save, written_width  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

lerp = lambda a, b, t: a + (b - a) * t  # noqa: E731
LEVELS = (0.0, 0.16, 0.36, 0.58, 0.80, 0.94, 1.0)      # up the side of a car
clamp = lambda t: min(1.0, max(0.0, t))  # noqa: E731

# front and rear end, axles, half width, sill, belt line, roof, where the windscreen and the rear window begin and end
BODIES = {
    # the square saloon, long nose and long tail
    "saloon": dict(ends=(-2.28, 2.24), axles=(-1.38, 1.24), half=0.845, sill=0.235, belt=0.880, roof=1.395, screen=(-0.86, -0.36), rear=(1.36, 0.98), top=0.620, nose=0.055, drop=0.085, tail=0.035,
                   posts=[(-0.02, 0.03), (0.86, 0.80)], crown=0.028, tuck=(0.055, 0.050), bulge=0.0, arch=0.365),
    # the same thirty years of family holidays, with a room behind
    "estate": dict(ends=(-2.24, 2.32), axles=(-1.36, 1.26), half=0.850, sill=0.240, belt=0.900, roof=1.430, screen=(-0.84, -0.34), rear=(2.26, 2.02), top=0.640, nose=0.040, drop=0.070, tail=0.0,
                   posts=[(0.02, 0.05), (0.92, 0.90), (1.86, 1.72)], crown=0.024, tuck=(0.055, 0.045), bulge=0.0, arch=0.370),
    # the little one that somebody's grandmother had
    "hatch": dict(ends=(-1.84, 1.80), axles=(-1.18, 1.16), half=0.775, sill=0.225, belt=0.870, roof=1.370, screen=(-0.78, -0.22), rear=(1.72, 1.22), top=0.560, nose=0.060, drop=0.150, tail=0.0,
                  posts=[(0.30, 0.28), (1.18, 0.98)], crown=0.034, tuck=(0.070, 0.060), bulge=0.010, arch=0.335),
    # from the sixties, round all over
    "round": dict(ends=(-2.14, 2.16), axles=(-1.28, 1.22), half=0.800, sill=0.250, belt=0.930, roof=1.440, screen=(-0.70, -0.30), rear=(1.24, 0.72), top=0.540, nose=0.150, drop=0.165, tail=0.210,
                  posts=[(0.30, 0.27)], crown=0.070, tuck=(0.110, 0.095), bulge=0.030, arch=0.360),
}

# Each car, by hand. A dent is (x, y, z, how wide, [push x, y, z], how crumpled). `doors`: other colours from y to y on one side.
CARS = {
    1: dict(body="saloon", no="4", paint="Blue", roof="White", bonnet="Blue", field="BrushWhite", ink="BrushBlack", rims=("RimWhite", "RimWhite", "RimWhite", "Rim"), cage="Cage", helmet="HelmetWhite", suit="Overall",
            doors=[], plate=[1], words=[("GRÖNÅSENS SÅG", "quarter", "BrushWhite", 0.115)], front="bars", name="MICKE",
            dents=[(0.84, -1.95, 0.62, 0.42, (-0.10, 0.05, 0), 0.5), (-0.5, -2.3, 0.60, 0.40, (0, 0.085, 0.01), 0.6), (-0.84, 0.55, 0.50, 0.34, (0.055, 0, 0), 0.3), (0.35, 2.25, 0.66, 0.45, (0, -0.07, 0), 0.6)]),
    2: dict(body="estate", no="7", paint="Orange", roof="Orange", bonnet="Primer", field="BrushWhite", ink="BrushBlack", rims=("RimRust", "Rim", "RimGreen", "RimRust"), cage="CageRust", helmet="HelmetYellow", suit="OverallGreen",
            doors=[(1, -0.80, 0.02, "GreenPale"), (-1, 0.04, 0.92, "White")], plate=[1, 2], words=[("LÖVBACKENS DÄCK", "plate", "BrushRed", 0.120)], front="gone", name="BENGAN",
            dents=[(0.0, -2.26, 0.62, 0.75, (0.02, 0.17, 0.03), 0.9), (0.85, 1.75, 0.68, 0.55, (-0.15, -0.03, 0), 0.9), (-0.85, -1.80, 0.66, 0.50, (0.13, 0.05, -0.02), 0.8), (0.10, 0.5, 1.45, 0.72, (0.03, 0, -0.085), 0.7), (-0.62, 1.4, 1.40, 0.45, (0.06, 0, -0.07), 0.6),
                   (-0.45, 2.33, 0.70, 0.50, (0, -0.14, 0), 0.9), (-0.85, 0.35, 0.46, 0.40, (0.07, 0, 0), 0.5)]),
    3: dict(body="hatch", no="11", paint="Yellow", roof="Yellow", bonnet="Yellow", field="BrushBlack", ink="BrushYellow", rims=("RimWhite", "RimWhite", "RimWhite", "RimWhite"), cage="CageBlue", helmet="HelmetRed", suit="OverallRed",
            doors=[], plate=[1, 2], words=[("LUNDINS BAGERI", "plate", "BrushBlue", 0.095)], front="bars", name="ANKI",
            dents=[(-0.77, 1.45, 0.62, 0.40, (0.09, -0.02, 0), 0.6), (0.4, -1.86, 0.58, 0.36, (0, 0.08, 0), 0.6), (0.77, 0.1, 0.52, 0.32, (-0.05, 0, 0), 0.3)]),
    4: dict(body="round", no="23", paint="MattBlack", roof="MattBlack", bonnet="MattBlack", field="BrushWhite", ink="BrushRed", rims=("RimRust", "RimRust", "RimWhite", "RimRust"), cage="Cage", helmet="HelmetBlack", suit="Overall",
            doors=[], plate=[1], words=[("HÄGGS BLOMMOR", "quarter", "BrushWhite", 0.080)], front="mouth", name="TOMPA", flowers=True,
            dents=[(-0.55, -2.10, 0.62, 0.45, (0.03, 0.10, 0), 0.6), (0.80, 1.60, 0.66, 0.42, (-0.09, -0.03, 0), 0.6), (0.3, 0.25, 1.50, 0.40, (0, 0, -0.045), 0.3)]),
    5: dict(body="saloon", no="38", paint="Beige", roof="Beige", bonnet="Brown", field="BrushYellow", ink="BrushBlack", rims=("Rim", "RimRust", "Rim", "RimWhite"), cage="CageRust", helmet="HelmetBlue", suit="OverallGrey",
            doors=[(-1, -0.84, -0.03, "Brown")], plate=[1], words=[("TILL SALU 6500:-", "quarter", "BrushRed", 0.105)], front="gone", name="",
            dents=[(0.55, 2.24, 0.66, 0.62, (-0.03, -0.20, 0.03), 0.9), (-0.84, 1.75, 0.60, 0.45, (0.10, -0.03, 0), 0.7), (0.84, -0.4, 0.58, 0.45, (-0.09, 0, 0), 0.5), (0.5, -2.28, 0.66, 0.40, (-0.02, 0.10, 0), 0.7)]),
    6: dict(body="estate", no="52", paint="White", roof="White", bonnet="White", field="BrushOrange", ink="BrushWhite", rims=("RimGreen", "RimGreen", "Rim", "RimGreen"), cage="CageBlue", helmet="HelmetRed", suit="Overall",
            doors=[(1, 0.04, 0.92, "BlueLight")], plate=[1, 2], words=[("TOLVANS RÖR", "plate", "BrushBlue", 0.140)], front="bars", name="ROFFE",
            dents=[(0.85, -1.85, 0.60, 0.40, (-0.08, 0.04, 0), 0.6), (-0.4, 2.33, 0.62, 0.42, (0, -0.09, 0), 0.6), (-0.85, 1.80, 0.62, 0.34, (0.07, 0, 0), 0.4)]),
    7: dict(body="hatch", no="61", paint="Wine", roof="White", bonnet="RedDull", field="BrushWhite", ink="BrushBlue", rims=("Rim", "Rim", "RimRust", "RimWhite"), cage="Cage", helmet="HelmetWhite", suit="OverallGreen",
            doors=[(1, -0.76, 0.28, "RedDull")], plate=[1], words=[("HEJ MAMMA", "rear", "BrushWhite", 0.150)], front="gone", name="LILLEN",
            dents=[(0.0, -1.88, 0.56, 0.60, (0, 0.13, 0.02), 0.8), (0.77, 1.40, 0.60, 0.40, (-0.08, -0.03, 0), 0.6), (-0.77, -0.1, 0.50, 0.40, (0.075, 0, 0), 0.5), (-0.3, 0.6, 1.40, 0.45, (0.02, 0, -0.06), 0.5)]),
    8: dict(body="round", no="86", paint="GreenPale", roof="GreenPale", bonnet="Green", field="BrushWhite", ink="BrushGreen", rims=("RimWhite", "Rim", "RimRust", "RimRust"), cage="CageRust", helmet="HelmetBlue", suit="OverallGrey",
            doors=[(-1, -0.68, 0.30, "PrimerGrey")], plate=[], words=[("JIMMY + LINDA", "quarter", "BrushRed", 0.090)], front="mouth", name="", struck="LINDA",
            dents=[(0.80, -1.75, 0.66, 0.46, (-0.11, 0.05, 0), 0.7), (-0.4, 2.18, 0.60, 0.45, (0.02, -0.12, 0), 0.7), (-0.80, 1.55, 0.58, 0.36, (0.06, 0, 0), 0.4)]),
}


class Car:
    def __init__(self, number):
        self.c = CARS[number]
        self.s = BODIES[self.c["body"]]
        self.number = number
        self.m = kit.Model("RaceCar")
        self.b = self.m.root
        self.b.sharp = 33.0
        self.front, self.back = self.s["ends"]
        self.rolled = self.c["body"] == "round"

    # ---- the shape
    def dented(self, p):
        """Where a place on the sheet has got to."""
        p = Vector(p)
        out = Vector(p)
        for x, y, z, wide, push, crumple in self.c["dents"]:
            d = (p - Vector((x, y, z))).length / wide
            if d < 1.0:
                a = (1.0 - d * d) ** 2
                out += Vector(push) * a * (1.0 + crumple * 0.9 * rough(p.x + p.y, p.z, self.number, 9.0))
                out += Vector((rough(p.y, p.z, p.x, 13.0), rough(p.x, p.z + 5, p.y, 13.0), rough(p.x + 9, p.y, p.z, 13.0))) * a * crumple * 0.050
        # Never quite flat again anywhere.
        out += Vector((rough(p.y, p.z, 3.0 + self.number, 3.2), rough(p.x, p.z, 7.0 + self.number, 3.0), 0)) * 0.007
        return out

    def edge(self, y):
        """How high the lower edge of the side is there."""
        s = self.s
        for a in s["axles"]:
            if abs(y - a) < s["arch"]:
                return max(s["sill"], 0.285 + math.sqrt(s["arch"] ** 2 - (y - a) ** 2))
        if y < s["axles"][0]:
            return s["sill"] + 0.10 * clamp((s["axles"][0] - s["arch"] - y) / 0.35)
        if y > s["axles"][1]:
            return s["sill"] + 0.15 * clamp((y - s["axles"][1] - s["arch"]) / 0.45)
        return s["sill"]

    def belt(self, y):
        """The upper edge: falling over the bonnet, level along the windows, falling again over the boot."""
        s = self.s
        if y < s["screen"][0]:
            return s["belt"] - s["drop"] * ((s["screen"][0] - y) / (s["screen"][0] - self.front)) ** (2.0 if self.rolled else 1.3)
        if y > s["rear"][0]:
            return s["belt"] - s["tail"] * ((y - s["rear"][0]) / max(self.back - s["rear"][0], 0.05)) ** 1.8
        return s["belt"]

    def half(self, y, z):
        s = self.s
        w = s["half"]
        long = 0.55 if self.rolled else 0.34
        for end, way in ((self.front, 1), (self.back, -1)):
            d = (end + way * long - y) * way
            if d > 0:
                w -= (0.17 if self.rolled else 0.060) * (d / long) ** 2.2
        w += s["bulge"] * max(0.0, max(math.cos(clamp(abs(y - a) / 0.62) * math.pi / 2) for a in s["axles"]))      # wings that stand out over the wheels
        mid = 0.56
        if z < mid:
            return w - s["tuck"][0] * ((mid - z) / (mid - s["sill"])) ** 1.8
        return w - s["tuck"][1] * clamp((z - mid) / (s["belt"] - mid)) ** (2.4 if self.rolled else 1.4)

    def side(self, sx, y, z):
        return self.dented((sx * self.half(y, z), y, z))

    def on_side(self, sx, y, z):
        """The same place on the sheet as it was cut in pieces: paint lies there, and not a finger's breadth inside a dent."""
        j = max(0, min(len(self.ys) - 2, sum(q <= y for q in self.ys) - 1))
        levels = self.levels
        ends = []
        for k in (j, j + 1):
            low, high = self.edge(self.ys[k]), self.belt(self.ys[k])
            t = clamp((z - low) / (high - low))
            i = max(i for i in range(len(levels) - 1) if levels[i] <= t)
            ends.append(self.sheet_rows[sx][k][i].lerp(self.sheet_rows[sx][k][i + 1], (t - levels[i]) / (levels[i + 1] - levels[i])))
        return ends[0].lerp(ends[1], clamp((y - self.ys[j]) / (self.ys[j + 1] - self.ys[j])))

    def on_rear(self, u, t):
        us, ts, rows = self.rear_grid
        i = max(0, min(len(us) - 2, sum(q <= u for q in us) - 1))
        j = max(0, min(len(ts) - 2, sum(q <= t for q in ts) - 1))
        a, b = clamp((u - us[i]) / (us[i + 1] - us[i])), clamp((t - ts[j]) / (ts[j + 1] - ts[j]))
        return rows[j][i].lerp(rows[j][i + 1], a).lerp(rows[j + 1][i].lerp(rows[j + 1][i + 1], a), b)

    def pane(self, sx, y, z, inn=0.0):
        """A place on the side of the cabin, which leans in upwards."""
        s = self.s
        t = (z - s["belt"]) / (s["roof"] - s["belt"])
        low = self.half(min(max(y, s["screen"][0]), s["rear"][0]), s["belt"]) - 0.030
        wide = lerp(low, s["top"], t ** (1.5 if self.rolled else 1.1))
        return self.dented((sx * (wide - inn), y, z))

    def slope(self, z, which):
        low, high = self.s[which]
        return lerp(low, high, (z - self.s["belt"]) / (self.s["roof"] - self.s["belt"]))

    def count(self):
        return sum(len(f.verts) - 2 for part in self.m.parts for f in part.bm.faces)

    # ---- the sheet metal
    def sides(self, ys, levels):
        c = self.c
        self.ys, self.levels, self.sheet_rows = ys, levels, {}
        for sx in (-1, 1):
            def colour(j, i, sx=sx):
                mid = (ys[j] + ys[j + 1]) / 2
                for side, y0, y1, paint in c["doors"]:
                    if side == sx and y0 < mid < y1:
                        return paint
                return c["paint"]
            rows = []
            for y in ys:
                low, high = self.edge(y), self.belt(y)
                rows.append([self.side(sx, y, lerp(low, high, t)) for t in levels])
            grid(self.b, rows, colour, (sx, 0, 0))
            self.sheet_rows[sx] = rows

    def build(self):
        s, c, b = self.s, self.c, self.b
        ys = {self.front, self.back, s["screen"][0], s["rear"][0]}
        for a in s["axles"]:
            ys |= {a + s["arch"] * math.sin(math.radians(k * 15)) * 0.9999 for k in range(-6, 7)}
        ys |= {y for _s, y0, y1, _p in c["doors"] for y in (y0, y1)}
        y = self.front
        while y < self.back:
            if min(abs(y - q) for q in ys) > 0.07:
                ys.add(y)
            y += 0.155
        self.sides(sorted(ys), LEVELS)
        for sx in (-1, 1):
            self.arches(sx)
            # The gaps round the doors, which are welded shut: a line, with a bead every hand's breadth.
            gaps = [s["screen"][0] + 0.06] + [p[0] for p in s["posts"][:2 if c["body"] != "hatch" else 1]]
            for y in gaps:
                zs = [lerp(self.edge(y) + 0.05, self.belt(y) - 0.005, k / 5) for k in range(6)]
                for z0, z1 in zip(zs[:-1], zs[1:]):
                    q = [self.side(sx, y - 0.005, z0), self.side(sx, y + 0.005, z0), self.side(sx, y + 0.005, z1), self.side(sx, y - 0.005, z1)]
                    face(b, [p + Vector((sx * 0.0025, 0, 0)) for p in q], "Dark", (sx, 0, 0))
                for z in (0.44, 0.62, 0.78):
                    p = self.side(sx, y, z)
                    b.box((0.010, 0.060, 0.018), (p.x + sx * 0.001, p.y, p.z), "SteelDark", rot=(8 * sx, 0, 0), bevel=0.0)
        said = ["sides %d" % self.count()]
        for step in (self.ends, self.bonnet, self.cabin, self.inside, self.written, self.wheels, self.driver):
            step()
            said.append("%s %d" % (step.__name__, self.count()))
        print("COUNT", self.number, ", ".join(said))
        self.m.marker("DriverDoor", (s["half"] + 0.45, -0.1, 0.0), rot=(0, 0, 90))
        save(self.m, "race_car_%d" % self.number)

    def arches(self, sx):
        s, b = self.s, self.b
        for a in s["axles"]:
            ring = [a + (s["arch"] - 0.002) * math.sin(math.radians(k * 15)) for k in range(-6, 7)]
            lip = [self.side(sx, y, self.edge(y)) for y in ring]
            b.tube([(p.x - sx * 0.004, p.y, p.z + 0.004) for p in lip], 0.012, self.c["paint"], segs=5, smooth=False)
            rim = [(ring[0], 0.16)] + [(y, self.edge(y) + 0.01) for y in ring] + [(ring[-1], 0.16)]
            rows = [[self.dented((sx * (self.half(y, max(z, s["sill"])) - 0.05), y, z)) for y, z in rim], [(sx * 0.50, y, z) for y, z in rim]]
            grid(b, rows, "Undercoat", lambda q, a=a: Vector((0, a - q.y, 0.285 - q.z)))
            face(b, [(sx * 0.50, y, z) for y, z in rim], "Dark", (sx, 0, 0))

    def ends(self):
        s, c, b = self.s, self.c, self.b
        us = [-1, -0.90, -0.66, -0.50, -0.22, 0.22, 0.50, 0.66, 0.90, 1]
        # --- the front. Lamps and grille are holes: behind them the sheet that was riveted there, or nothing.
        low, high = self.edge(self.front) + 0.02, self.belt(self.front)
        levels = [0.0, 0.26, 0.42, 0.62, 0.86, 1.0]
        at = lambda u, t: self.dented((u * self.half(self.front, lerp(low, high, t)), self.front - s["nose"] * (1 - abs(u) ** 2.2) * (0.5 + 0.5 * math.sin(math.pi * clamp(t * 0.9 + 0.1))), lerp(low, high, t)))  # noqa: E731
        self.front_at = at
        rows = [[self.side(-1, self.front, lerp(low, high, t))] + [at(u, t) for u in us[1:-1]] + [self.side(1, self.front, lerp(low, high, t))] for t in levels]

        def front(j, i):
            grille = 3 <= i <= 5 and j in (2, 3) if c["front"] != "mouth" else (i == 4 and j in (1, 2, 3)) or (3 <= i <= 5 and j == 2)
            lamp = i in (1, 7) and j in (2, 3)
            if c["front"] == "gone" and 1 <= i <= 7 and j in (2, 3):
                return None         # the whole front panel is somewhere in the woods
            return None if grille or lamp else c["paint"]
        grid(b, rows, front, (0, -1, 0))
        inn = 0.12
        wide = self.half(self.front, 0.6) - 0.05
        back = [[self.dented((x, self.front + inn, z)) + Vector((0, 0.10, 0)) for x in (-wide, 0, wide)] for z in (low, high - 0.02)]
        grid(b, back, "Dark", (0, -1, 0))
        for z, way in ((lerp(low, high, 0.26), 1), (lerp(low, high, 0.90), -1)):
            grid(b, [[self.dented((x, self.front + d, z)) + Vector((0, d * 0.5, 0)) for x in (-wide, 0, wide)] for d in (-0.02, inn + 0.05)], "Undercoat", (0, 0, way))
        # The cooler with its bent fins, and the beam that stays when the bumper has gone.
        z = lerp(low, high, 0.60)
        push = self.dented((0, self.front, z)).y - self.front
        b.box((0.60, 0.045, 0.24), (0.03, self.front + 0.10 + push * 0.5, z), "SteelDark", rot=(-4, 0, 2), bevel=0.006)
        for k in range(9):
            b.box((0.012, 0.012, 0.21), (-0.24 + 0.066 * k, self.front + 0.074 + push * 0.5, z), "Steel", rot=(0, 5 * math.sin(k * 2.1), 0), bevel=0.0)
        beam = [self.dented((u * wide * 0.98, self.front - s["nose"] * (1 - abs(u) ** 2.2) - 0.022, lerp(low, high, 0.22))) for u in (-1, -0.55, 0, 0.55, 1)]
        b.tube(beam, 0.030, "Rust", segs=6, smooth=False)
        p = beam[3]
        b.tube([p + Vector((-0.05, 0, 0)), p + Vector((-0.05, -0.08, -0.01)), p + Vector((0.0, -0.115, -0.015)), p + Vector((0.05, -0.08, -0.01)), p + Vector((0.05, 0, 0))], 0.011, "TowRed", segs=5, step=0.05)
        self.m.marker("Tow_Front", tuple(p + Vector((0, -0.11, 0))))
        if c["front"] == "bars":
            for j in (0.48, 0.60, 0.72):
                b.box((0.80 * self.half(self.front, 0.6), 0.012, 0.020), tuple(at(0.0, j) + Vector((0, 0.012, 0))), "PlasticDark", bevel=0.0)
        if c["front"] != "gone":
            for u, tape in ((-0.78, "TapeSilver"), (0.78, "TapeSilver" if self.number % 2 else "Zinc")):
                p = at(u, 0.64)
                size = 0.23 * self.half(self.front, 0.6), 0.44 * (high - low)
                if self.rolled:
                    b.cyl(0.105, 0.030, (p.x, p.y + 0.012, p.z), "Chrome", rot=(90, 0, 0), segs=16)
                    b.cyl(0.092, 0.034, (p.x, p.y + 0.010, p.z), "Zinc" if u > 0 else "TapeSilver", rot=(90, 0, 0), segs=16)
                else:
                    b.box((size[0], 0.008, size[1]), (p.x, p.y + 0.035, p.z), "Zinc", bevel=0.0)
                    b.box((size[0] * 1.25, 0.002, 0.048), (p.x, p.y + 0.028, p.z + 0.01), tape, rot=(0, 34, 0), bevel=0.0)
                    b.box((size[0] * 1.25, 0.002, 0.048), (p.x, p.y + 0.026, p.z - 0.01), tape, rot=(0, -31, 0), bevel=0.0)
        # --- the rear
        low, high = self.edge(self.back) + 0.02, self.belt(self.back)
        bend = 0.13 if self.rolled else 0.030
        ra = lambda u, t: self.dented((u * self.half(self.back, lerp(low, high, t)), self.back + bend * (1 - abs(u) ** 2.2) * (0.6 + 0.4 * math.sin(math.pi * clamp(t))), lerp(low, high, t)))  # noqa: E731
        self.rear_at = ra
        rows = [[self.side(-1, self.back, lerp(low, high, t))] + [ra(u, t) for u in us[1:-1]] + [self.side(1, self.back, lerp(low, high, t))] for t in levels]
        self.rear_grid = (us, levels, rows)
        grid(b, rows, lambda j, i: None if i in (0, 8) and j in (2, 3) and not self.rolled else c["paint"], (0, 1, 0))
        for sx in (-1, 1):
            p = ra(sx * 0.945, 0.64)
            if self.rolled:
                b.cyl(0.050, 0.012, tuple(ra(sx * 0.80, 0.55) - Vector((0, 0.004, 0))), "Zinc", rot=(-90, 0, 0), segs=12)
            else:
                b.box((0.14, 0.012, 0.42 * (high - low)), (p.x - sx * 0.015, p.y - 0.045, p.z), "Zinc" if sx > 0 else "TapeSilver", rot=(0, 0, 4 * sx), bevel=0.0)
        p = ra(-0.35, 0.0) + Vector((0, 0.0, -0.01))
        b.tube([p + Vector((-0.05, -0.05, 0)), p + Vector((-0.05, 0.06, -0.01)), p + Vector((0.0, 0.095, -0.012)), p + Vector((0.05, 0.06, -0.01)), p + Vector((0.05, -0.05, 0))], 0.011, "TowRed", segs=5, step=0.05)
        self.m.marker("Tow_Rear", tuple(p + Vector((0, 0.10, 0))), rot=(0, 0, 180))
        for sx, long in ((-1, 0.17), (1, 0.12 + 0.05 * (self.number % 2))):         # what is left of the mud flaps
            b.box((0.19, 0.008, long), (sx * (s["half"] - 0.14), s["axles"][1] + s["arch"] + 0.02, 0.285 - long / 2), "Black", rot=(10, 0, 5 * sx), bevel=0.0)
        # underneath, and the pipe, which comes out where it was cut
        face(b, [(-0.74, self.front + 0.1, 0.27), (0.74, self.front + 0.1, 0.27), (0.74, self.back - 0.1, 0.30), (-0.74, self.back - 0.1, 0.30)], "Undercoat", (0, 0, -1))
        y = s["axles"][1] - s["arch"] - 0.16
        b.tube([(-0.25, -0.5, 0.235), (-0.30, y - 0.25, 0.225), (-0.55, y - 0.04, 0.215), (-s["half"] - 0.035, y, 0.205)], 0.027, "Rust", segs=6, step=0.15)
        b.cyl(0.022, 0.0015, (-s["half"] - 0.036, y, 0.205), "Dark", rot=(0, -90, 0), segs=8)
        self.m.marker("Exhaust", (-s["half"] - 0.05, y, 0.205), rot=(0, 0, -90))

    def bonnet(self):
        s, c, b = self.s, self.c, self.b
        us = (-1, -0.90, -0.55, -0.22, 0.22, 0.55, 0.90, 1)
        crown = s["crown"]

        def lid(y0, y1, n, paint, first, last, nose):
            rows = []
            for k in range(n + 1):
                y = lerp(y0, y1, k / n)
                z = self.belt(y)
                row = []
                for u in us:
                    e = 1 - abs(u) ** (2.0 if self.rolled else 5.0)
                    fade = 1.0
                    if first and k == 0 or last and k == n:
                        fade = 0.25
                    dy = 0.0
                    if k == 0 and first:
                        dy = -nose(u)
                    if k == n and last:
                        dy = nose(u)
                    row.append(self.dented((u * self.half(y, z), y + dy, z + (crown + 0.030) * e * fade)) if abs(u) < 1 else self.side(1 if u > 0 else -1, y, z))
                rows.append(row)
            grid(b, rows, lambda j, i: paint if 1 <= i <= 5 else c["paint"], (0, 0, 1))
            return rows
        front = lambda u: s["nose"] * (1 - abs(u) ** 2.2) * 0.5  # noqa: E731
        rows = lid(self.front, s["screen"][0], 7, c["bonnet"], True, False, front)
        self.lid_rows = rows
        # The front edge is closed down to the sheet below it.
        under = [self.dented((u * self.half(self.front, self.belt(self.front)), self.front - front(u), self.belt(self.front) - 0.004)) for u in us]
        grid(b, [under, rows[0]], c["paint"], (0, -1, 0.1))
        for sx in (2, 5):       # pins through the lid, with a loop of wire each
            for j in (1,):
                p = rows[j][sx]
                b.cyl(0.020, 0.004, (p.x, p.y, p.z), "Steel", segs=10)
                b.cyl(0.006, 0.034, (p.x, p.y, p.z), "Steel", segs=6)
        strap = [rows[4][i] + Vector((0, 0, 0.006)) for i in range(8)]
        if self.number in (2, 5, 7):        # a lashing strap, since the lock is gone
            grid(b, [[p + Vector((0, -0.022, 0)) for p in strap], [p + Vector((0, 0.022, 0)) for p in strap]], "Orange2", (0, 0, 1))
            b.box((0.075, 0.060, 0.022), tuple(strap[2] + Vector((0.08, 0, 0.006))), "Steel", rot=(0, 2, 4), bevel=0.003)
        if s["rear"][0] < self.back - 0.3:
            bend = 0.13 if self.rolled else 0.030
            tail = lambda u: bend * (1 - abs(u) ** 2.2) * 0.6  # noqa: E731
            self.boot_rows = lid(s["rear"][0], self.back, 5, c["paint"], False, True, tail)
            under = [self.dented((u * self.half(self.back, self.belt(self.back)), self.back + tail(u), self.belt(self.back) - 0.004)) for u in us]
            grid(b, [self.boot_rows[-1], under], c["paint"], (0, 1, 0.1))
        else:
            z = s["belt"]
            grid(b, [[self.pane(sx, s["rear"][0], z) for sx in (-1, 1)], [self.side(sx, self.back, z) for sx in (-1, 1)]], c["paint"], (0, 0.2, 1))

    def cabin(self):
        s, c, b = self.s, self.c, self.b
        belt, roof = s["belt"], s["roof"]
        low, high = belt + 0.030, roof - 0.055
        windows = []
        fronts = [None] + s["posts"]
        for k, post in enumerate(fronts):
            nxt = s["posts"][k] if k < len(s["posts"]) else None
            thick = 0.042
            y0 = (self.slope(low, "screen") + 0.075, self.slope(high, "screen") + 0.070) if post is None else (post[0] + thick, post[1] + thick)
            y1 = (self.slope(low, "rear") - 0.110, self.slope(high, "rear") - 0.100) if nxt is None else (nxt[0] - thick, nxt[1] - thick)
            windows.append((y0, y1))
        self.windows, self.low, self.high, self.sheets = windows, low, high, {}
        for sx in (-1, 1):
            out = Vector((sx, 0, 0.3))
            # the ledge under the windows, the strip over it, the strip under the roof
            ys = [lerp(s["screen"][0], s["rear"][0], k / 8) for k in range(9)]
            grid(b, [[self.side(sx, y, belt), self.pane(sx, y, belt)] for y in ys], c["paint"], (0, 0, 1))
            for z0, z1 in ((belt, low), (high, roof)):
                rows = [[self.pane(sx, lerp(self.slope(z, "screen"), self.slope(z, "rear"), k / 8), z) for z in (z0, z1)] for k in range(9)]
                grid(b, rows, c["roof"] if z0 == high else c["paint"], out)
            posts = [((self.slope(low, "screen"), self.slope(high, "screen")), windows[0][0])] + [(windows[k][1], windows[k + 1][0]) for k in range(len(windows) - 1)] + [(windows[-1][1], (self.slope(low, "rear"), self.slope(high, "rear")))]
            for k, (a, d) in enumerate(posts):
                hidden = k - 1 in c["plate"] and k in c["plate"]
                for inn, mat, way in ((0.0, c["roof"] if self.number != 1 else c["paint"], out), (0.030, "Undercoat", -out)):
                    if hidden:
                        continue
                    grid(b, [[self.pane(sx, lerp(a[0], a[1], t), lerp(low, high, t), inn), self.pane(sx, lerp(d[0], d[1], t), lerp(low, high, t), inn)] for t in (0, 0.5, 1)], mat, way)
            for k, (y0, y1) in enumerate(windows):
                corners = [(y0[0], low), (y1[0], low), (y1[1], high), (y0[1], high)]
                my, mz = sum(p[0] for p in corners) / 4, (low + high) / 2
                for (ya, za), (yb, zb) in zip(corners, corners[1:] + corners[:1]):
                    face(b, [self.pane(sx, ya, za), self.pane(sx, yb, zb), self.pane(sx, yb, zb, 0.030), self.pane(sx, ya, za, 0.030)], "Undercoat", (0, my - (ya + yb) / 2, mz - (za + zb) / 2))
            if c["plate"]:      # one sheet of zinc, or of somebody's old garage door, riveted over the holes
                y0, y1 = windows[c["plate"][0]][0], windows[c["plate"][-1]][1]
                zl, zh = low - 0.018, high + 0.016
                q = [self.pane(sx, y0[0] - 0.024, zl), self.pane(sx, y1[0] + 0.024, zl), self.pane(sx, y1[1] + 0.024, zh), self.pane(sx, y0[1] - 0.024, zh)]
                off = Vector((sx * 0.016, 0, 0.002))
                self.sheets[sx] = (lambda u, v, q=q, off=off: q[0].lerp(q[1], u).lerp(q[3].lerp(q[2], u), v) + off)
                at = self.sheets[sx]
                self.sheet_size = ((q[1] - q[0]).length, (q[3] - q[0]).length)
                grid(b, [[at(i / 3, j / 2) for i in range(4)] for j in range(3)], "Zinc" if self.number % 2 else "BrushWhite", out)
                for i in range(5):
                    for v in (0.05, 0.95):
                        p = at(0.03 + 0.94 * i / 4, v)
                        face(b, [p + Vector((sx * 0.002, dy, dz)) for dy, dz in ((-0.006, -0.006), (0.006, -0.006), (0.006, 0.006), (-0.006, 0.006))], "SteelDark", out)
            # the net the driver takes down to get out
            if sx > 0:
                (y0, y1) = windows[0]
                for k in range(1, 6):
                    t = k / 6
                    a, d = self.pane(sx, lerp(y0[0], y1[0], t), low, 0.012), self.pane(sx, lerp(y0[1], y1[1], t), high, 0.012)
                    self.strip(a, d, 0.010, "BeltBlue" if self.number % 2 else "Black", (sx, 0, 0), Vector((0, 1, 0)))
                for t in (0.10, 0.38, 0.66, 0.93):
                    a, d = self.pane(sx, lerp(y0[0], y0[1], t), lerp(low, high, t), 0.010), self.pane(sx, lerp(y1[0], y1[1], t), lerp(low, high, t), 0.010)
                    self.strip(a, d, 0.010, "BeltBlue" if self.number % 2 else "Black", (sx, 0, 0), Vector((0, 0, 1)))
        # --- the roof, with a hatch cut in it to get out through
        us = (-1, -0.93, -0.55, 0, 0.55, 0.93, 1)
        n = 7
        rows = []
        for k in range(n + 1):
            y = lerp(s["screen"][1], s["rear"][1], k / n)
            rise = math.sin(math.pi * lerp(0.12, 0.88, k / n)) ** 0.6 if 0 < k < n else 0.15
            if k in (0, n):
                rows.append([self.rim("screen" if k == 0 else "rear", u, roof) for u in us])
                continue
            rows.append([self.pane(1 if u > 0 else -1, y, roof) if abs(u) == 1 else self.dented((u * s["top"], y, roof + (s["crown"] + 0.022) * (1 - abs(u) ** (2.2 if self.rolled else 4)) * rise + 0.006)) for u in us])
        grid(b, rows, c["roof"], (0, 0, 1))
        grid(b, [[p - Vector((0, 0, 0.014)) for p in row] for row in rows], "Undercoat", (0, 0, -1))
        self.roof_rows = rows
        # --- the frames in front and behind, and the net where the glass was
        for which, way in (("screen", -1), ("rear", 1)):
            at = lambda u, z, d=0.0, which=which: self.rim(which, u, z, d)  # noqa: E731
            z0, z1 = belt + 0.028, roof - 0.030
            outer = [at(u, belt) for u in us] + [at(1, (belt + roof) / 2)] + [at(u, roof) for u in us[::-1]] + [at(-1, (belt + roof) / 2)]
            inner = [at(u * 0.93, z0) for u in us] + [at(0.925, (belt + roof) / 2)] + [at(u * 0.92, z1) for u in us[::-1]] + [at(-0.925, (belt + roof) / 2)]
            lids = self.lid_rows[-1] if way < 0 else getattr(self, "boot_rows", [None])[0]
            if lids:        # and down to the lid in front of it
                across = (-1, -0.90, -0.55, -0.22, 0.22, 0.55, 0.90, 1)
                grid(b, [[p - Vector((0, 0, 0.001)) for p in lids], [at(u, belt) for u in across]], "Undercoat", (0, 0, 1))
            grid(b, [outer, inner], c["roof"], (0, way, 0.4), close=True)
            grid(b, [[p + Vector((0, -way * 0.025, 0)) for p in outer], [p + Vector((0, -way * 0.025, 0)) for p in inner]], "Undercoat", (0, -way, 0), close=True)
            if which == "screen":
                for k in range(1, 20):
                    u = -0.94 + 1.88 * k / 20
                    self.strip(at(u, z0 - 0.01), at(u, z1 + 0.01), 0.0040, "Net", (0, -1, 0.5), Vector((1, 0, 0)))
                for k in range(1, 9):
                    z = lerp(z0, z1, k / 9)
                    self.strip(at(-0.94, z, 0.002), at(0, z, 0.002), 0.0040, "Net", (0, -1, 0.5), Vector((0, 0.4, 1)))
                    self.strip(at(0, z, 0.002), at(0.94, z, 0.002), 0.0040, "Net", (0, -1, 0.5), Vector((0, 0.4, 1)))
        # what is left of the scuttle: the hole where the wipers sat
        b.box((0.40, 0.06, 0.006), tuple(self.lid_rows[-1][3] + Vector((0.1, -0.05, -0.002))), "Dark", bevel=0.0)
        self.lamp = moving(self.m, "BrakeLight")
        z = roof - 0.085
        for x in (-0.13, 0.13):
            y = self.slope(z, "rear") - 0.02
            self.lamp.box((0.13, 0.05, 0.052), (x, y, z), "Black", bevel=0.0)
            self.lamp.box((0.112, 0.012, 0.038), (x, y + 0.026, z), "LampRed", bevel=0.0)

    def rim(self, which, u, z, d=0.0):
        """A place in the frame of the windscreen or of the rear window, which bow a little."""
        way = -1 if which == "screen" else 1
        p = self.pane(1 if u > 0 else -1, self.slope(z, which), z)
        q = self.pane(-1 if u > 0 else 1, self.slope(z, which), z)
        return p.lerp(q, (1 - abs(u)) / 2) + Vector((0, way * (d + (0.045 if self.rolled else 0.018) * (1 - u * u)), 0))

    def strip(self, a, d, wide, mat, out, across):
        """A flat wire, seen from both sides."""
        w = across.normalized() * wide / 2
        both(self.b, [Vector(a) - w, Vector(a) + w, Vector(d) + w, Vector(d) - w], mat, out)

    def inside(self):
        s, b, c = self.s, self.b, self.c
        floor = 0.30
        y0, y1 = s["screen"][0] - 0.02, self.back - 0.16
        w = s["half"] - 0.085
        ys = [lerp(y0, y1, k / 7) for k in range(8)]
        wall = lambda sx, y, z: self.side(sx, y, z) - Vector((sx * 0.080, 0, 0))  # noqa: E731
        grid(b, [[wall(-1, y, floor), wall(1, y, floor)] for y in ys], "Undercoat", (0, 0, 1))
        for sx in (-1, 1):
            grid(b, [[wall(sx, y, lerp(floor, self.belt(y) - 0.004, t)) for t in (0, 0.5, 1)] for y in ys], lambda j, i: "Undercoat" if j else c["paint"], (-sx, 0, 0))
            inner = [y for y in ys if y < s["rear"][0]]
            grid(b, [[wall(sx, y, s["belt"] - 0.004), self.pane(sx, y, s["belt"] + 0.012, 0.025)] for y in inner], "Undercoat", (0, 0, 1))
        for y, way in ((y0, 1), (y1, -1)):
            grid(b, [[wall(-1, y, z), self.dented((0, y, z)), wall(1, y, z)] for z in (floor, lerp(floor, self.belt(y), 0.5), self.belt(y) - 0.012)], "Undercoat", (0, way, 0))
        # the cage: a hoop behind the seat, two bent tubes along the roof, stays back, and three over the door
        roof, top, cage = s["roof"] - 0.055, s["top"] - 0.050, c["cage"]
        hoop = 0.34 if c["body"] != "hatch" else 0.40
        lean = 0.10
        r = 0.021
        b.tube([(-w + 0.02, hoop, floor), (-w + 0.03, hoop + lean * 0.6, s["belt"]), (-top - 0.02, hoop + lean, roof - 0.07), (-top + 0.07, hoop + lean, roof), (top - 0.07, hoop + lean, roof), (top + 0.02, hoop + lean, roof - 0.07), (w - 0.03, hoop + lean * 0.6, s["belt"]), (w - 0.02, hoop, floor)], r, cage, segs=6, smooth=False)
        b.tube([(-top + 0.03, hoop + lean, roof - 0.05), (w - 0.06, hoop + 0.02, floor + 0.08)], r * 0.9, cage, segs=6, smooth=False)
        for sx in (-1, 1):
            knee = self.slope(s["belt"] + 0.02, "screen") + 0.10
            b.tube([(sx * (top - 0.01), hoop + lean, roof - 0.02), (sx * (top - 0.01), self.slope(roof, "screen") + 0.08, roof - 0.01), (sx * (w - 0.05), knee, s["belt"]), (sx * (w - 0.04), knee - 0.04, floor)], r, cage, segs=6, smooth=False)
            b.tube([(sx * (top - 0.05), hoop + lean, roof - 0.04), (sx * (w - 0.14), min(s["axles"][1] + 0.12, y1 - 0.1), floor + 0.30)], r, cage, segs=6, smooth=False)
            for za, zb in ((0.44, 0.52), (0.62, 0.66)):
                b.tube([(sx * (w - 0.03), knee - 0.02, za), (sx * (w - 0.02), hoop, zb)], r * 0.9, cage, segs=6, smooth=False)
        b.tube([(-top, self.slope(roof, "screen") + 0.085, roof - 0.01), (top, self.slope(roof, "screen") + 0.085, roof - 0.01)], r * 0.9, cage, segs=6, smooth=False)
        b.tube([(-w + 0.05, y0 + 0.13, s["belt"] - 0.10), (w - 0.05, y0 + 0.13, s["belt"] - 0.10)], r, cage, segs=6, smooth=False)
        # one seat, on the left, with its belts, and the wheel
        x = 0.355 * s["half"] / 0.845
        self.seat = (x, hoop - 0.26)
        seat = "Seat" if self.number % 3 else "SeatRed"
        y = hoop - 0.26
        rows = []
        for yy, z, wide, lip in ((y - 0.27, 0.46, 0.21, 0.05), (y - 0.02, 0.42, 0.22, 0.09), (y + 0.14, 0.46, 0.22, 0.11), (y + 0.21, 0.72, 0.23, 0.12), (y + 0.27, 0.98, 0.21, 0.08), (y + 0.30, 1.16, 0.14, 0.04)):
            fwd = -lip if z > 0.6 else 0
            up = lip if z <= 0.6 else 0
            rows.append([(x - wide - 0.015, yy + fwd, z + up), (x - wide, yy + fwd * 0.2, z + up * 0.2), (x, yy, z), (x + wide, yy + fwd * 0.2, z + up * 0.2), (x + wide + 0.015, yy + fwd, z + up)])
        grid(b, rows, seat, (0, -0.8, 0.6))
        grid(b, [[(p[0], p[1] + 0.012, p[2] - 0.012) for p in row] for row in rows], "Black", (0, 0.8, -0.6))
        for dx in (-0.075, 0.075):
            self.strip((x + dx, y + 0.215, 1.02), (x + dx * 0.7, y + 0.06, 0.53), 0.045, "Belt" if self.number % 2 else "BeltBlue", (0, -1, 0.4), Vector((1, 0, 0)))
        old = b.xform
        b.xform = Matrix.Translation((x, y - 0.40, s["belt"] - 0.045)) @ Matrix.Rotation(math.radians(-66), 4, "X")
        b.tube([(0.165 * math.cos(math.radians(k * 24)), 0.165 * math.sin(math.radians(k * 24)), 0) for k in range(16)], 0.013, "Black", segs=5, smooth=False)
        for turn in (0, 120, 240):
            b.box((0.150, 0.022, 0.006), (0.078 * math.cos(math.radians(turn + 90)), 0.078 * math.sin(math.radians(turn + 90)), -0.004), "Steel", rot=(0, 0, turn + 90), bevel=0.0)
        b.cyl(0.020, 0.34, (0, 0, -0.34), "SteelDark", segs=6)
        b.xform = old
        b.tube([(0.02, y - 0.24, floor), (0.03, y - 0.27, 0.62)], 0.009, "Steel", segs=5, smooth=False)
        b.cyl(0.022, 0.035, (0.03, y - 0.27, 0.615), "Orange2" if self.number == 2 else "Black", segs=8)
        b.cyl(0.050, 0.30, (-0.32, hoop + 0.05, floor), "TowRed", segs=10, bevel=0.01)      # the extinguisher, where he can reach it
        b.box((0.24, 0.17, 0.19), (-0.42, y0 + 0.22, floor + 0.10), "PlasticDark", bevel=0.006)      # the battery has moved in

    def written(self):
        s, c, b = self.s, self.c, self.b
        # The number: on both sides over the doors, on a board on the roof, and small behind.
        y = (s["screen"][0] + 0.06 + s["posts"][0][0]) / 2
        door = s["posts"][0][0] - s["screen"][0] - 0.06
        z = lerp(s["sill"], s["belt"], 0.56)
        for sx in (-1, 1):
            away = Vector((sx, 0, 0))
            put = lambda u, v, sx=sx, away=away: self.on_side(sx, y + (u if sx > 0 else -u) + 0.02 * sx, z + v) + away * 0.006  # noqa: E731
            tall = 0.47 if c["body"] != "hatch" else 0.44
            wide = min(door - 0.10, 0.54 if len(c["no"]) == 2 else 0.46)
            blot(b, wide, tall, put, c["field"], (sx, 0, 0), seed=self.number * 10 + sx, ragged=0.022, nx=6, ny=6)
            on = lambda u, v, put=put, away=away: put(u, v - tall * 0.34) + away * 0.006  # noqa: E731
            brush(b, c["no"], tall * 0.70, on, c["ink"], (sx, 0, 0), wide=0.20, seed=self.number + sx, piece=0.075, runs=2 if self.number in (2, 5, 7) else 0)
        # the board
        x, y0 = 0.0, lerp(s["screen"][1], s["rear"][1], 0.42 if c["body"] != "estate" else 0.24)
        foot = self.roof_rows[3][3].z - 0.012
        old = b.xform
        b.xform = Matrix.Translation((x, y0, foot)) @ Matrix.Rotation(math.radians((-1) ** self.number * (2 + self.number % 3)), 4, "Y") @ Matrix.Rotation(math.radians(2.0 * math.sin(self.number)), 4, "Z")
        b.box((0.006, 0.48, 0.30), (0, 0, 0.165), c["field"], bevel=0.0)
        for yy in (-0.17, 0.17):
            b.box((0.10, 0.030, 0.004), (0.045, yy, 0.012), "Zinc", bevel=0.0)
            b.box((0.004, 0.030, 0.10), (0.006, yy, 0.060), "Zinc", bevel=0.0)
        b.xform = old
        frame = Matrix.Translation((x, y0, foot)) @ Matrix.Rotation(math.radians((-1) ** self.number * (2 + self.number % 3)), 4, "Y") @ Matrix.Rotation(math.radians(2.0 * math.sin(self.number)), 4, "Z")
        for sx in (-1, 1):
            brush(b, c["no"], 0.225, lambda u, v, sx=sx: frame @ Vector((sx * 0.0042, u * sx, 0.052 + v)), c["ink"], (sx, 0, 0), wide=0.20, seed=self.number + 3, piece=0.06)
        rear = lambda u, v: self.on_rear(clamp((-u + 0.42 + 1.0) / 2.0) * 2 - 1, 0.42 + v / (self.belt(self.back) - self.edge(self.back))) + Vector((0, 0.007, 0))  # noqa: E731
        if not any(w[1] == "rear" for w in c["words"]):
            brush(b, c["no"], 0.21, rear, c["ink"] if c["ink"] != c["paint"] else "BrushWhite", (0, 1, 0), wide=0.19, seed=self.number + 5, piece=0.06)
        # what was painted for whoever paid for the petrol
        for text, where, ink, size in c["words"]:
            for sx in (-1, 1):
                away = Vector((sx, 0, 0))
                if where == "plate":
                    long, tall = self.sheet_size
                    size = min(size, 0.84 * long / written_width(text, 1.0))
                    put = lambda u, v, sx=sx, long=long, tall=tall, size=size: self.sheets[sx](0.49 + u * sx / long, 0.5 + (v - size * 0.5) / tall) + Vector((sx * 0.003, 0, 0))  # noqa: E731
                elif where == "quarter":
                    start = s["posts"][0][0] + 0.10
                    room = self.back - 0.10 - start
                    size = min(size, room / written_width(text, 1.0))
                    base = s["belt"] - 0.045 - size
                    put = lambda u, v, sx=sx, mid=start + room / 2, base=base: self.on_side(sx, mid + u * sx, base + v - (0.05 if self.rolled else 0.0) * clamp(((mid + u * sx) - 1.3) / 0.8)) + Vector((sx * 0.008, 0, 0))  # noqa: E731
                else:
                    put = lambda u, v: self.on_rear(-u / 0.72, 0.40 + v / (self.belt(self.back) - self.edge(self.back))) + Vector((0, 0.007, 0))  # noqa: E731
                    away = Vector((0, 1, 0))
                brush(b, text, size, put, ink, away, wide=0.18, seed=self.number + sx, piece=size * 0.34)
                if c.get("struck"):         # it did not last
                    whole, part = written_width(text, size), written_width(c["struck"], size)
                    u0, u1 = whole / 2 - part - 0.02, whole / 2 + 0.02
                    for v0, v1 in ((0.30, 0.62), (0.66, 0.36)):
                        last = None
                        for k in range(9):
                            u, v = lerp(u0, u1, k / 8), lerp(v0, v1, k / 8) * size + 0.004 * math.sin(k * 2.0)
                            here = (put(u, v - size * 0.075) + away * 0.003, put(u, v + size * 0.075) + away * 0.003)
                            if last:
                                face(b, [last[0], here[0], here[1], last[1]], "BrushBlack", away)
                            last = here
                if where == "rear":
                    break
        if c["name"]:       # over the driver's window, on the side where he gets in
            z = self.high + 0.004
            y = (self.windows[0][0][1] + self.windows[0][1][1]) / 2 + 0.02
            brush(b, c["name"], 0.046, lambda u, v: self.pane(1, y + u, z + v, -0.004), "BrushBlack" if c["roof"] in ("White", "Yellow", "Orange") else "BrushWhite", (1, 0, 0), wide=0.17, seed=self.number, piece=0.03)
        if c.get("flowers"):        # his mother has the shop, and did these herself
            rng = random.Random(23)
            for sx in (-1, 1):
                for yy, zz, r in ((-1.02, 0.80, 0.075), (-0.86, 0.66, 0.055), (1.72, 0.52, 0.070), (1.90, 0.66, 0.050), (0.62, 0.46, 0.065), (0.86, 0.58, 0.045), (-1.78, 0.66, 0.060)):
                    turn = rng.uniform(0, 1)
                    for k in range(5):
                        a = math.tau * (k + turn) / 5
                        leaf = [(0.25 * r * math.cos(a - 0.5), 0.25 * r * math.sin(a - 0.5)), (r * 0.95 * math.cos(a - 0.42), r * 0.95 * math.sin(a - 0.42)), (r * 1.12 * math.cos(a), r * 1.12 * math.sin(a)), (r * 0.95 * math.cos(a + 0.42), r * 0.95 * math.sin(a + 0.42)), (0.25 * r * math.cos(a + 0.5), 0.25 * r * math.sin(a + 0.5))]
                        face(b, [self.on_side(sx, yy + q[0], zz + q[1]) + Vector((sx * 0.005, 0, 0)) for q in leaf], "BrushWhite" if r > 0.055 else "BrushYellow", (sx, 0, 0))
                    face(b, [self.on_side(sx, yy + 0.3 * r * math.cos(k), zz + 0.3 * r * math.sin(k)) + Vector((sx * 0.007, 0, 0)) for k in range(6)], "BrushYellow" if r > 0.055 else "BrushRed", (sx, 0, 0))

    def wheels(self):
        s = self.s
        hub = 0.300 if self.c["body"] != "hatch" else 0.278
        for k, (name, sx, a) in enumerate((("WheelFL", 1, 0), ("WheelFR", -1, 0), ("WheelRL", 1, 1), ("WheelRR", -1, 1))):
            at = (sx * (s["half"] - 0.095), s["axles"][a], hub)
            w = moving(self.m, name, at)
            w.sharp = 35.0
            w.xform = Matrix.Translation(at) @ Matrix.Rotation(math.radians(90 * sx), 4, "Y") @ Matrix.Rotation(k * 0.7, 4, "Z")
            r, h = hub, 0.086
            inner = r * 0.62
            w.lathe([(inner, -h * 0.80), (inner + 0.012, -h), (r * 0.86, -h * 1.05), (r - 0.012, -h * 0.86), (r - 0.012, h * 0.86), (r * 0.86, h * 1.05), (inner + 0.012, h), (inner, h * 0.80)], "Tyre", segs=22)
            n = 22       # blocks of a winter tyre, two rows that do not meet
            for i in range(n):
                for row, z0, z1, off in ((0, -h * 0.90, -h * 0.06, 0.0), (1, h * 0.06, h * 0.90, 0.5)):
                    a0, a1 = math.tau * (i + off + 0.16) / n, math.tau * (i + off + 0.78) / n
                    lo, hi = r - 0.013, r + 0.004
                    q = [(R * math.cos(t), R * math.sin(t), z) for z in (z0, z1) for R, t in ((lo, a0), (hi, a0), (hi, a1), (lo, a1))]
                    mid = Vector((math.cos((a0 + a1) / 2), math.sin((a0 + a1) / 2), 0))
                    face(w, [q[1], q[2], q[6], q[5]], "Tyre", mid)
                    face(w, [q[0], q[1], q[5], q[4]], "Tyre", Vector((math.sin(a0), -math.cos(a0), 0)))
                    face(w, [q[3], q[2], q[6], q[7]], "Tyre", Vector((-math.sin(a1), math.cos(a1), 0)))
                    end, zz = (0, z0) if row == 0 else (4, z1)
                    face(w, [q[end + j] for j in range(4)], "Tyre", (0, 0, zz))
            rim = self.c["rims"][k]
            w.lathe([(inner + 0.004, h * 0.90), (inner - 0.006, h * 0.94), (inner - 0.016, h * 0.42), (inner * 0.72, h * 0.30), (inner * 0.52, h * 0.50), (inner * 0.26, h * 0.54), (inner * 0.24, h * 0.72), (0, h * 0.72)], rim, segs=16, side="up")
            w.lathe([(inner, -h * 0.8), (0, -h * 0.3)], "Undercoat", segs=10, side="down")
            for i in range(8):
                t = math.tau * i / 8
                face(w, [(inner * 0.80 * math.cos(t) + 0.018 * math.cos(q), inner * 0.80 * math.sin(t) + 0.018 * math.sin(q), h * 0.42) for q in (0, 1.05, 2.1, 3.14, 4.19, 5.24)], "Dark", (0, 0, 1))
            for i in range(5 if k != 2 else 4):         # one is missing
                t = math.tau * i / 5 + 0.3
                w.box((0.020, 0.020, 0.018), (inner * 0.38 * math.cos(t), inner * 0.38 * math.sin(t), h * 0.60), "Steel", rot=(0, 0, 40 * i), bevel=0.0)

    def driver(self):
        """Somebody in a helmet: as crude as the people, and seen through a net."""
        x, y = self.seat
        d = moving(self.m, "Driver", clean=True)
        d.sharp = 1.0
        suit, helmet = self.c["suit"], self.c["helmet"]
        ring = lambda z, w, t, cy, n=8: [(x + w * math.cos(math.tau * (k + 0.5) / n), cy + t * math.sin(math.tau * (k + 0.5) / n), z) for k in range(n)]  # noqa: E731
        away = lambda q: Vector((q.x - x, q.y - y - 0.05, 0.01))  # noqa: E731
        grid(d, [ring(0.50, 0.19, 0.14, y + 0.03), ring(0.70, 0.20, 0.13, y + 0.07), ring(0.92, 0.23, 0.115, y + 0.12), ring(0.99, 0.13, 0.09, y + 0.13), ring(1.04, 0.07, 0.07, y + 0.12)], suit, away, close=True)
        cz = self.s["roof"] - 0.265
        rows = [ring(cz + dz, w, t, y + 0.095 + dy, 8) for dz, w, t, dy in ((-0.115, 0.085, 0.100, 0.0), (-0.06, 0.118, 0.135, -0.005), (0.02, 0.128, 0.148, 0.0), (0.085, 0.108, 0.125, 0.005), (0.128, 0.050, 0.060, 0.01))]
        grid(d, rows, lambda j, i: "Visor" if j == 1 and i in (4, 5, 6, 7) else helmet, lambda q: Vector((q.x - x, q.y - y - 0.095, q.z - cz)), close=True)
        face(d, rows[-1], helmet, (0, 0, 1))
        for sx in (-1, 1):
            d.tube([(x + sx * 0.215, y + 0.10, 0.90), (x + sx * 0.265, y - 0.06, 0.70), (x + sx * 0.15, y - 0.34, self.s["belt"] - 0.05)], 0.048, suit, segs=6, smooth=False)
            d.box((0.075, 0.085, 0.085), (x + sx * 0.15, y - 0.365, self.s["belt"] - 0.035), "Glove", rot=(20, 0, 10 * sx), bevel=0.0)
            d.tube([(x + sx * 0.10, y - 0.02, 0.52), (x + sx * 0.13, y - 0.40, 0.60), (x + sx * 0.12, y - 0.66, 0.36)], 0.065, suit, segs=6, smooth=False)

    # ---- from the other side of the track
    def far(self):
        """The same car from sixty metres: the same outline, dents, colours and numbers. No net, no cage and no driver, since the windows are
        dark from there, and wheels that do not turn. Comes after build(), which has worked out where the windows are."""
        s, c = self.s, self.c
        belt, roof = s["belt"], s["roof"]
        self.m = kit.Model("FarCar")
        b = self.b = self.m.root
        b.sharp = 33.0
        ys = {self.front, self.back, s["screen"][0], s["rear"][0]} | {y for _s, y0, y1, _p in c["doors"] for y in (y0, y1)}
        ys |= {a + s["arch"] * k * 0.9999 for a in s["axles"] for k in (-1, -0.6, 0, 0.6, 1)}
        self.sides(sorted(ys), (0.0, 0.36, 0.80, 1.0))
        for sx in (-1, 1):          # what one sees through the wheel arches
            x = sx * (s["half"] - 0.20)
            face(b, [(x, self.front + 0.15, 0.26), (x, self.back - 0.15, 0.26), (x, self.back - 0.15, belt - 0.24), (x, self.front + 0.15, belt - 0.24)], "Dark", (sx, 0, 0))
        # --- the two ends
        us, ts = (-1, -0.5, 0.5, 1), (0.0, 0.42, 0.86, 1.0)
        for y, at, way in ((self.front, self.front_at, -1), (self.back, self.rear_at, 1)):
            low, high = self.edge(y) + 0.02, self.belt(y)
            rows = [[self.side(u, y, lerp(low, high, t)) if abs(u) == 1 else at(u, t) for u in us] for t in ts]
            hole = lambda j, i, way=way: way < 0 and j == 1 and (i == 1 or c["front"] == "gone")  # noqa: E731
            grid(b, rows, lambda j, i, way=way, hole=hole: "Dark" if hole(j, i) else "Zinc" if way < 0 and j == 1 else c["paint"], (0, way, 0))
        # --- bonnet and boot
        us = (-1, -0.90, 0, 0.90, 1)

        def lid(y0, y1, paint, end, bow):
            rows = []
            for k in range(3):
                y = lerp(y0, y1, k / 2)
                z = self.belt(y)
                outer = k == end
                rows.append([self.side(u, y, z) if abs(u) == 1 else self.dented((u * self.half(y, z), y + (bow(u) if outer else 0.0), z + (s["crown"] + 0.030) * (1 - abs(u) ** (2.0 if self.rolled else 5.0)) * (0.25 if outer else 1.0))) for u in us])
            grid(b, rows, lambda j, i: paint if i in (1, 2) else c["paint"], (0, 0, 1))
        lid(self.front, s["screen"][0], c["bonnet"], 0, lambda u: -s["nose"] * (1 - abs(u) ** 2.2) * 0.5)
        if s["rear"][0] < self.back - 0.3:
            lid(s["rear"][0], self.back, c["paint"], 2, lambda u: (0.13 if self.rolled else 0.030) * (1 - abs(u) ** 2.2) * 0.6)
        else:
            grid(b, [[self.pane(sx, s["rear"][0], belt) for sx in (-1, 1)], [self.side(sx, self.back, belt) for sx in (-1, 1)]], c["paint"], (0, 0.2, 1))
        # --- the cabin: posts, and between them the dark, or the sheet that somebody riveted there
        low, high = self.low, self.high
        plate = "Zinc" if self.number % 2 else "BrushWhite"
        posts = [((self.slope(low, "screen"), self.slope(high, "screen")))] + [y for window in self.windows for y in window] + [((self.slope(low, "rear"), self.slope(high, "rear")))]

        def along(k, z):
            if k in (0, len(posts) - 1):
                return self.slope(z, "rear" if k else "screen")
            return lerp(posts[k][0], posts[k][1], clamp((z - low) / (high - low)))

        def side(j, i):
            if j != 1:
                return c["roof"] if j else c["paint"]
            if i % 2:
                return plate if i // 2 in c["plate"] else "Black"
            if i // 2 - 1 in c["plate"] and i // 2 in c["plate"]:
                return plate
            return c["paint"] if self.number == 1 else c["roof"]
        for sx in (-1, 1):
            grid(b, [[self.side(sx, y, belt), self.pane(sx, y, belt)] for y in (s["screen"][0], (s["screen"][0] + s["rear"][0]) / 2, s["rear"][0])], c["paint"], (0, 0, 1))
            grid(b, [[self.pane(sx, along(k, z), z) for k in range(len(posts))] for z in (belt, low, high, roof)], side, (sx, 0, 0.3))
        for which, way in (("screen", -1), ("rear", 1)):
            grid(b, [[self.rim(which, u, z) for u in (-1, -0.93, 0.93, 1)] for z in (belt, belt + 0.028, roof - 0.030, roof)], lambda j, i: "Black" if j == 1 and i == 1 else c["roof"], (0, way, 0.4))
        us = (-1, -0.93, 0, 0.93, 1)
        y = (s["screen"][1] + s["rear"][1]) / 2
        ridge = [self.pane(u, y, roof) if abs(u) == 1 else self.dented((u * s["top"], y, roof + (s["crown"] + 0.022) * (1 - abs(u) ** (2.2 if self.rolled else 4)) + 0.006)) for u in us]
        grid(b, [[self.rim("screen", u, roof) for u in us], ridge, [self.rim("rear", u, roof) for u in us]], c["roof"], (0, 0, 1))
        # --- the numbers. They are what one looks for
        y = (s["screen"][0] + 0.06 + s["posts"][0][0]) / 2
        door = s["posts"][0][0] - s["screen"][0] - 0.06
        z = lerp(s["sill"], belt, 0.56)
        tall = 0.47 if c["body"] != "hatch" else 0.44
        wide = min(door - 0.10, 0.54 if len(c["no"]) == 2 else 0.46)
        for sx in (-1, 1):
            put = lambda u, v, sx=sx: self.on_side(sx, y + (u if sx > 0 else -u) + 0.02 * sx, z + v) + Vector((sx * 0.012, 0, 0))  # noqa: E731
            grid(b, [[put(u * wide / 2, v * tall / 2) for u in (-1, 0, 1)] for v in (-1, 0, 1)], c["field"], (sx, 0, 0))
            brush(b, c["no"], tall * 0.70, lambda u, v, put=put, sx=sx: put(u, v - tall * 0.34) + Vector((sx * 0.018, 0, 0)), c["ink"], (sx, 0, 0), wide=0.22, seed=self.number + sx, piece=0.30)
        y = lerp(s["screen"][1], s["rear"][1], 0.42 if c["body"] != "estate" else 0.24)
        frame = Matrix.Translation((0.0, y, self.roof_rows[3][3].z - 0.012)) @ Matrix.Rotation(math.radians((-1) ** self.number * (2 + self.number % 3)), 4, "Y") @ Matrix.Rotation(math.radians(2.0 * math.sin(self.number)), 4, "Z")
        for sx in (-1, 1):
            face(b, [frame @ Vector((sx * 0.003, yy, zz)) for yy, zz in ((-0.24, 0.0), (0.24, 0.0), (0.24, 0.315), (-0.24, 0.315))], c["field"], (sx, 0, 0))
            brush(b, c["no"], 0.225, lambda u, v, sx=sx: frame @ Vector((sx * 0.020, u * sx, 0.052 + v)), c["ink"], (sx, 0, 0), wide=0.22, seed=self.number + 3, piece=0.20)
        # --- the wheels, which belong to the rest from here
        hub = 0.300 if c["body"] != "hatch" else 0.278
        for k, (sx, a) in enumerate(((1, 0), (-1, 0), (1, 1), (-1, 1))):
            b.xform = Matrix.Translation((sx * (s["half"] - 0.095), s["axles"][a], hub)) @ Matrix.Rotation(math.radians(90 * sx), 4, "Y")
            corners = [(math.cos(math.tau * q / 10), math.sin(math.tau * q / 10)) for q in range(10)]
            for p, q in zip(corners, corners[1:] + corners[:1]):
                face(b, [(p[0] * hub, p[1] * hub, -0.086), (q[0] * hub, q[1] * hub, -0.086), (q[0] * hub, q[1] * hub, 0.086), (p[0] * hub, p[1] * hub, 0.086)], "Tyre", (p[0] + q[0], p[1] + q[1], 0))
                face(b, [(p[0] * hub, p[1] * hub, 0.086), (q[0] * hub, q[1] * hub, 0.086), (q[0] * hub * 0.62, q[1] * hub * 0.62, 0.080), (p[0] * hub * 0.62, p[1] * hub * 0.62, 0.080)], "Tyre", (0, 0, 1))
            face(b, [(p[0] * hub * 0.62, p[1] * hub * 0.62, 0.080) for p in corners], c["rims"][k], (0, 0, 1))
        b.xform = Matrix.Identity(4)
        save(self.m, "race_car_far_%d" % self.number)


def maker(number):
    def make():
        car = Car(number)
        car.build()
        car.far()
    make.__name__ = "race_car_%d" % number
    return make


run([maker(n) for n in CARS])
