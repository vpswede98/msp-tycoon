"""Where the red shed in the sawmill's yard stands, for the two scripts that build one side each of it:
make_sawmill_outside.py what the yard sees, and make_sawmill_shed_inside.py what is inside. Room coordinates, metres.

The same numbers are in tools/godot/build_sawmill.gd, where the floor, the door and what stops the feet are.
"""
import random

FLOOR = -0.50
WEST, EAST = 14.0, 26.0             # the outer faces
FRONT, BACK = -14.0, -22.0
EAVE, RIDGE = 2.45, 4.35
MIDDLE = (FRONT + BACK) / 2
DOOR = (16.50, 19.10, 1.98)         # from, to, and how high
LEAF = (2.80, -0.53, 2.08)          # the sliding door itself: how wide, its foot and its top
RAIL = (16.10, 21.75, 2.12)         # what it hangs in: from, to, and how high


def roof(z):
    """The underside of the roof at this place."""
    return RIDGE - 0.02 - 0.4835 * abs(z - MIDDLE)


def back_boards():
    """The boards of the back wall: [from x, to x, whether a lath is left over the joint after it].

    Where the lath has come off there is a gap, and the evening sun comes in through it. They come off in rows: it is the
    same nail in the same rail that has rusted."""
    rng = random.Random(71)
    out, x, bare = [], WEST, False
    while x < EAST - 0.02:
        end = min(x + rng.uniform(0.150, 0.205), EAST)
        if rng.random() < 0.42:
            bare = not bare
        gone = bare and WEST + 0.5 < end < EAST - 0.4
        out.append((x, end, not gone))
        x = end + (rng.uniform(0.010, 0.028) if gone else 0.004)
    return out
