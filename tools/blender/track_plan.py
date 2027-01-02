"""The lie of the land at the race track: an old gravel pit in the woods, in numbers. No Blender in here.

make_track.py builds the ground from it, and writes where things stand to tools/track_plan.json for tools/godot/build_track.gd.

Metres, x east, z south, y up. The pit's floor is about y 0. Everything takes and gives arrays (numpy), and one number is an array too.

  The track     a closed line, driven from the finish at x 0 toward the west: the long first corner, the back straight with its bend,
                the second corner in the north-east, the third one by the caravan, and the finish again.
  The ditch     along the near side, between the track and where people are. It lies where the water comes out of the slope.
  The crossing  x 7: the only place where a car gets over it. There is a concrete pipe under.
  The road      from the crossing through where the cars stand, and out through the woods in the south-east.
"""
import numpy as np

CARAVAN = (26.0, 6.0, -168.0)       # x, z, which way it looks (degrees, 0 is toward +z)
HUT = (-56.0, 26.0)                 # its middle; the long side is along x and the door is toward the track
HUT_SIZE = (6.2, 4.2)
HUT_GROUND, HUT_FLOOR = 3.02, 3.36
CROSS_X = 7.0
PIPE = ((2.75, -0.56), (11.25, -0.54))    # x, y of its two ends. Its z is that of the ditch at the crossing
PIPE_INNER, PIPE_OUTER = 0.27, 0.335
WIDE = 4.6                          # from the middle of the track to where nobody drives any more
RIBBON = 6.6                        # as far out the track has ground of its own
DITCH_WIDE, DITCH_RIBBON, DITCH_DEEP = 1.45, 3.0, 0.86
WATER = -0.70
ROAD_RIBBON = 3.4

TRACK_POINTS = [(20, -15.6), (4, -15.0), (-14, -15.2), (-34, -16.4), (-52, -19.4), (-67, -27.5), (-74.5, -42), (-71, -58), (-56, -67.5), (-37, -65), (-19, -54), (1, -45.5),
                (20, -54), (35, -67), (50, -70), (61, -60), (59.5, -46), (49.5, -34.5), (40, -24.5), (31.5, -17.6)]
DITCH_POINTS = [(-84, 3.0), (-70, 0.5), (-52, -2.8), (-32, -4.6), (-12, -5.2), (2, -4.9), (7, -4.8), (12, -4.8), (24, -4.6), (38, -5.4), (52, -3.4), (66, 2.0), (82, 7.0)]
ROAD_POINTS = [(7.0, -11.6), (7.0, -4.8), (7.2, 1.0), (9.0, 8.5), (15.5, 16.5), (28.5, 21.6), (46, 23.4), (64, 27.0), (84, 36.0), (112, 47.0)]
# Where the pit's floor ends and its walls begin.
FOOT = [(-92, 22), (-85, 4), (-87, -20), (-86, -46), (-80, -69), (-58, -80), (-36, -78), (-14, -69), (6, -66), (28, -80), (54, -84), (72, -72), (75, -48), (71, -24), (70, -4), (76, 14),
        (120, 20), (120, 140), (-120, 140), (-120, 22)]


# ---------------------------------------------------------------- numbers

def ar(v):
    return np.atleast_1d(np.asarray(v, dtype=float))


def lerp(a, b, t):
    return a + (b - a) * t


def step(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _hash(i, j, seed):
    n = (i.astype(np.int64) * 374761393 + j.astype(np.int64) * 668265263 + int(seed) * 1442695040) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def noise(x, y, seed=0):
    x, y = np.broadcast_arrays(ar(x), ar(y))
    i, j = np.floor(x), np.floor(y)
    u, v = x - i, y - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return lerp(lerp(_hash(i, j, seed), _hash(i + 1, j, seed), u), lerp(_hash(i, j + 1, seed), _hash(i + 1, j + 1, seed), u), v)


def fbm(x, y, seed=0):
    return (noise(x, y, seed) * 0.5 + noise(x * 2.03 + 17.1, y * 2.03 + 9.2, seed + 1) * 0.25 + noise(x * 4.12 + 5.8, y * 4.12 + 2.9, seed + 2) * 0.125) / 0.875


# ---------------------------------------------------------------- lines on the ground

class Line:
    """A curve through points, walked in equal steps, that says how far beside it and how far along it a place is."""

    def __init__(self, points, closed=False, pace=0.5):
        p = np.array(points, dtype=float)
        n = len(p)
        fine = []
        for i in range(n if closed else n - 1):
            a, b, c, d = (p[(i + k) % n] if closed else p[min(max(i + k, 0), n - 1)] for k in (-1, 0, 1, 2))
            t = np.linspace(0, 1, 40, endpoint=False)[:, None]
            fine.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        fine = np.concatenate(fine + [p[:1] if closed else p[-1:]])
        walked = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(fine, axis=0).T))])
        self.closed, self.long = closed, float(walked[-1])
        count = int(round(self.long / pace))
        self.pace = self.long / count
        s = np.arange(count if closed else count + 1) * self.pace
        self.at = np.stack([np.interp(s, walked, fine[:, k]) for k in (0, 1)], axis=1)
        self.s = s
        if closed:
            way = np.roll(self.at, -1, axis=0) - np.roll(self.at, 1, axis=0)
        else:
            way = np.gradient(self.at, axis=0)
        self.way = way / np.hypot(way[:, 0], way[:, 1])[:, None]
        # To the right of whoever goes along it: seen from above with z down, that is (-wz, wx).
        self.right = np.stack([-self.way[:, 1], self.way[:, 0]], axis=1)
        turn = np.unwrap(np.arctan2(self.way[:, 1], self.way[:, 0]))
        if closed:
            ahead = np.concatenate([turn, turn[:1] + (turn[-1] - turn[0] + self._wrap(turn[0] - turn[-1]))])
            bend = np.diff(ahead) / self.pace
            self.bend = self._soft(bend, 14)
        else:
            self.bend = np.gradient(turn) / self.pace

    @staticmethod
    def _wrap(a):
        return (a + np.pi) % (2 * np.pi) - np.pi

    @staticmethod
    def _soft(v, reach):
        """The middle of what is round about, on a line that closes."""
        k = np.exp(-(np.arange(-reach * 2, reach * 2 + 1) / reach) ** 2)
        return np.convolve(np.concatenate([v[-reach * 2:], v, v[:reach * 2]]), k / k.sum(), mode="valid")

    def beside(self, x, z):
        """(how far to the right of it, how far along it) for each place."""
        x, z = ar(x).ravel(), ar(z).ravel()
        off, along = np.empty(len(x)), np.empty(len(x))
        # First which of every eighth step is nearest, then which of those round it.
        rough = self.at[::8]
        for a in range(0, len(x), 20000):
            px, pz = x[a:a + 20000], z[a:a + 20000]
            k0 = np.argmin((px[:, None] - rough[None, :, 0]) ** 2 + (pz[:, None] - rough[None, :, 1]) ** 2, axis=1) * 8
            near = k0[:, None] + np.arange(-8, 9)[None]
            near = near % len(self.at) if self.closed else np.clip(near, 0, len(self.at) - 1)
            dx, dz = px[:, None] - self.at[near, 0], pz[:, None] - self.at[near, 1]
            pick = np.argmin(dx * dx + dz * dz, axis=1)
            k = near[np.arange(len(pick)), pick]
            r = np.arange(len(k))
            ddx, ddz = dx[r, pick], dz[r, pick]
            t = ddx * self.way[k, 0] + ddz * self.way[k, 1]
            o = ddx * self.right[k, 0] + ddz * self.right[k, 1]
            if not self.closed:
                past = ((k == 0) & (t < 0)) | ((k == len(self.at) - 1) & (t > 0))
                o = np.where(past, np.copysign(np.hypot(o, t), o), o)
            off[a:a + 20000], along[a:a + 20000] = o, self.s[k] + t
        return off, along

    def of(self, values, s):
        """A value that is known at each step of the line, at `s` along it."""
        s = ar(s)
        if self.closed:
            return np.interp(np.mod(s, self.long), np.append(self.s, self.long), np.append(values, values[0]))
        return np.interp(s, self.s, values)

    def place(self, s, off=0.0):
        s = ar(s)
        x, z = self.of(self.at[:, 0], s), self.of(self.at[:, 1], s)
        rx, rz = self.of(self.right[:, 0], s), self.of(self.right[:, 1], s)
        n = np.hypot(rx, rz)
        return x + rx / n * off, z + rz / n * off


TRACK = Line(TRACK_POINTS, closed=True)
DITCH = Line(DITCH_POINTS)
ROAD = Line(ROAD_POINTS)
CORNER = np.clip(np.abs(TRACK.bend) / 0.055, 0.0, 1.0)            # 0 on the straights, 1 where it turns the most
RACING = np.clip(TRACK.bend * 46.0, -2.3, 2.3)                    # they all cut the corner: how far to the right the ruts lie
PIPE_Z = float(np.interp(CROSS_X, DITCH.at[:, 0], DITCH.at[:, 1]))


def ragged(s, seed, scale=0.11):
    return noise(s * scale, 3.7 + seed, seed)


# ---------------------------------------------------------------- the pit without what people have dug and driven

def outside_foot(x, z):
    """How far outside the pit's floor, in metres. Below nought on it."""
    p = np.array(FOOT, dtype=float)
    x, z = ar(x), ar(z)
    best, inside = np.full(x.shape, 1e9), np.zeros(x.shape, dtype=bool)
    for (ax, az), (bx, bz) in zip(p, np.roll(p, -1, axis=0)):
        dx, dz = bx - ax, bz - az
        t = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
        best = np.minimum(best, np.hypot(x - ax - dx * t, z - az - dz * t))
        cross = (az > z) != (bz > z)
        with np.errstate(divide="ignore", invalid="ignore"):
            inside ^= cross & (x < (bx - ax) * (z - az) / (bz - az if bz != az else 1e-9) + ax)
    return np.where(inside, -best, best)


def wall_high(x, z):
    """How high the pit's wall is here. In the west the wood is felled and the edge is low: that is where the evening sun comes in."""
    north = 10.6 * step(-44, -66, z) * lerp(0.30, 1.0, step(-88, -52, x))
    east = 8.2 * step(52, 68, x) * step(14, -22, z)
    west = 2.1 * step(-70, -84, x) * step(18, 0, z)
    return np.maximum(np.maximum(north, east), west) * (0.90 + 0.22 * noise(x * 0.045, z * 0.045, 31))


def slope(x, z):
    """The side where nobody ever dug: up to the hut and the woods."""
    high = lerp(1.5, 4.9, step(26, -48, x))
    up = high * step(11.0, 37.0, z - 2.0 * (noise(x * 0.06, 2.2, 33) - 0.5))
    return up + 0.055 * np.maximum(z - 37.0, 0.0) + 1.6 * step(40, 90, z) * noise(x * 0.03, z * 0.03, 34)


def pit(x, z):
    x, z = ar(x), ar(z)
    y = 0.34 * (fbm(x * 0.055, z * 0.055, 41) - 0.5) + 0.10 * (noise(x * 0.33, z * 0.33, 44) - 0.5) + 0.045 * (noise(x * 0.9, z * 0.9, 45) - 0.5)
    # The infield is as they left it: heaps of what was not worth driving away, grown over.
    middle = step(-24, -31, z) * step(-42, -36, z) * step(-58, -48, x) * step(42, 28, x)
    y = y + middle * (1.5 * np.maximum(fbm(x * 0.085, z * 0.10, 47) - 0.50, 0) * 3.0)
    y = y + slope(x, z)
    d = outside_foot(x, z)
    h = wall_high(x, z)
    out = np.maximum(d + 2.4 * (noise(x * 0.10, z * 0.10, 51) - 0.5) + 1.2 * (noise(x * 0.31, z * 0.31, 52) - 0.5), 0.0)
    # First what has slid down, at the slope that gravel lies at, then the face that is still steep, and the turf at the edge.
    slid = np.minimum(out * 0.60, 0.46 * h)
    begin = 0.46 * h / 0.60
    gully = 0.8 * (noise((x + z) * 0.42, (x - z) * 0.11, 53) - 0.5)
    face = np.clip(out - begin + gully, 0.0, None) * 1.75
    y = y + np.minimum(slid + face, h) + np.where(d > 0, 0.030 * np.maximum(out - begin - h * 0.31, 0), 0) * step(0.5, 2.0, h)
    # The hut has a flat place of its own.
    near = np.hypot((x - HUT[0]) / 1.25, z - HUT[1] + 0.4)
    return lerp(y, HUT_GROUND + 0.05 * (noise(x * 0.8, z * 0.8, 55) - 0.5), 1.0 - step(3.4, 6.6, near))


# ---------------------------------------------------------------- what wheels and spades have done to it. All of it is added to the pit

def track_cut(off, s):
    corner, line = TRACK.of(CORNER, s), TRACK.of(RACING, s)
    a = np.abs(off)
    y = -0.10 * (1 - step(4.2, 5.2, a))
    # What is thrown out lies along the edge, and most of it outside a corner.
    outside = np.where(np.sign(off) == -np.sign(TRACK.of(TRACK.bend, s)), 1.0, 0.0) * corner
    y = y + (0.10 + 0.26 * outside) * (0.5 + noise(s * 0.33, 1.0 + np.sign(off), 61)) * np.exp(-((a - 5.15) / 0.52) ** 2)
    q = np.abs(off - line)
    deep = (0.050 + 0.135 * corner) * (0.55 + 0.9 * ragged(s, 62))
    y = y - deep * np.exp(-((q - 0.74) / 0.21) ** 2) + 0.36 * deep * (np.exp(-((q - 0.30) / 0.24) ** 2) + np.exp(-((q - 1.16) / 0.22) ** 2))
    # The others, that are not as deep, a car's width beside.
    q2 = np.abs(off - line * 0.35 - 1.9 * np.sign(0.2 - line) - 0.7 * (ragged(s, 63, 0.05) - 0.5))
    y = y - 0.035 * np.exp(-((q2 - 0.74) / 0.26) ** 2)
    y = y + 0.05 * (noise(s * 0.45, off * 0.8, 64) - 0.5) * (1 - step(4.4, 5.6, a))
    return y * (1 - step(5.7, 6.2, a))


def ditch_cut(off, x):
    """Dug by a machine in 1996 and never since. It stops at the crossing, where the pipe goes on."""
    a = np.abs(off + 0.16 * (noise(x * 0.5, 4.4, 71) - 0.5))
    deep = DITCH_DEEP * (0.92 + 0.16 * noise(x * 0.21, 8.8, 72))
    y = -deep * (1 - step(0.30, DITCH_WIDE, a) * 1.0)
    y = np.where(a < 0.30, -deep, y)
    y = y + 0.16 * np.exp(-((off - 1.95) / 0.5) ** 2) * (0.4 + noise(x * 0.4, 1.1, 73))       # what was dug up lies on the people's side
    fill = 1 - step(3.05, 4.15, np.abs(x - CROSS_X))
    crown = 0.10 * (1 - step(0.8, 2.9, a))
    return lerp(y, crown, fill) * (1 - step(2.4, 2.85, np.abs(off)))


def road_cut(off, s):
    a = np.abs(off)
    q = np.abs(a - 0.78 - 0.12 * (ragged(s, 81, 0.2) - 0.5))
    deep = 0.055 + 0.06 * ragged(s, 82, 0.09)
    y = -deep * np.exp(-(q / 0.22) ** 2) + 0.03 * np.exp(-(a / 0.35) ** 2)
    out = 1 - step(2.5, 3.1, a)
    return y * out * step(-0.2, 1.5, s) * (1 - step(ROAD.long - 8, ROAD.long, s))


def ground(x, z):
    """The ground as it is, with everything."""
    x, z = np.broadcast_arrays(ar(x), ar(z))
    shape = x.shape
    x, z = x.ravel(), z.ravel()
    y = pit(x, z)
    off, s = TRACK.beside(x, z)
    y = y + track_cut(off, s) * (np.abs(off) < 6.3)
    off, _s = DITCH.beside(x, z)
    y = y + ditch_cut(off, x) * (np.abs(off) < 2.9)
    off, s = ROAD.beside(x, z)
    y = y + road_cut(off, s) * (np.abs(off) < 3.2)
    return y.reshape(shape)


def one(x, z):
    return float(ground(x, z).ravel()[0])


def normals(f, x, z, reach=0.12):
    """Which way a height looks, for arrays of places."""
    dx = (f(x + reach, z) - f(x - reach, z)) / (2 * reach)
    dz = (f(x, z + reach) - f(x, z - reach)) / (2 * reach)
    n = np.stack([-dx, np.ones_like(dx), -dz], axis=-1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)
