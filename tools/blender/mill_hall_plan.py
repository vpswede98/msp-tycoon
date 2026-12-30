"""Where the hall of the saw house stands, for the two scripts that build one side each of it:
make_sawmill_outside.py what the yard sees, and make_sawmill_hall.py what is inside. Room coordinates, metres.

The same numbers are in tools/godot/build_sawmill.gd, where the floor and what stops the feet are.
"""
import random

FLOOR = -0.50
WEST, EAST = 8.5, 37.62             # the outer faces
FRONT, BACK = -46.76, -57.0
EAVE, RIDGE = 4.0, 6.6
MIDDLE = (FRONT + BACK) / 2
OPENING = (13.35, 19.65, 2.40)      # from, to, and how high
WINDOWS = ((22.8, 1.5, 1.3, 0.9), (29.5, 1.5, 1.3, 0.9))  # middle x, middle y, wide, high
PIPE = (24.5, 3.2)                  # where the pipe for the sawdust goes through the front wall: x, y


def back_boards():
    """The boards of the back wall, that have shrunk since they were nailed up: [from x, to x, from y, to y].

    What is not covered is a hole, and the evening sun comes in through it."""
    rng = random.Random(58)
    out, x = [], WEST
    while x < EAST - 0.05:
        w = rng.uniform(0.150, 0.205)
        end = min(x + w, EAST)
        low, high = FLOOR - 0.10, EAVE + 0.02
        k = rng.random()
        if k < 0.05:
            low = rng.uniform(1.75, 2.35)       # rotten at the foot, and sawn off: tin is nailed over most of it
            out.append((x, end, FLOOR - 0.10, low - rng.uniform(0.10, 0.24)))
        elif k < 0.12:
            high = rng.uniform(2.6, 3.35)       # a short one, with nothing over it
        out.append((x, end, low, high))
        gap = rng.uniform(0.002, 0.008)
        if rng.random() < 0.30:
            gap = rng.uniform(0.012, 0.030)
        if rng.random() < 0.055:
            gap = rng.uniform(0.045, 0.075)
        x = end + gap
    return out
